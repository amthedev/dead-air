"""Turns the station's rooms into Godot reverb settings (data/acoustics.json -> its "godot" block).

Physics first: Sabine's RT60 = 0.161 V / A for each room, and the critical distance
r_c = 0.057 sqrt(V / RT60), where the room's tail is as loud as the direct sound. Then a model of
Godot 4.6's own reverb (servers/audio/effects/reverb_filter.cpp: 8 damped combs, 4 allpasses,
feedback = 0.7 + 0.28 * room_size, the damping filter from 2.5 kHz at damping 0 to 10 kHz at 1;
note: higher "damping" is BRIGHTER) is driven with an impulse to find:
  * room_size: the one whose decay (Schroeder T20 x3) matches the room's RT60;
  * wet: the level at which the tail's energy sits at the target ratio to the direct sound,
    (reference_distance / r_c)^2 lowered by mix_offset_db.
predelay and highpass stay the same in every room (moving them while sound plays glitches).

Usage: uv run --with numpy --with scipy python3 tools/audio/reverb_fit.py
Check in the engine: dev/audio_capture.tscn --impulse in each room, then report.py --rt60.
"""
import json
import os

import numpy as np
from scipy import signal

SR = 44100
COMBS = [0.025306122448979593, 0.026938775510204082, 0.028956916099773241, 0.03074829931972789,
         0.032244897959183672, 0.03380952380952381, 0.035306122448979592, 0.036666666666666667]
ALLPASSES = [0.0051020408163265302, 0.007732426303854875, 0.01, 0.012607709750566893]
PREDELAY_MS = 12.0
HPF = 0.02            # Godot's units: x 6000 Hz -> 120 Hz, keeps the rumble out of the tail
DATA = os.path.join(os.path.dirname(__file__), "..", "..", "data", "acoustics.json")


def godot_reverb_ir(room_size, damping, hpf=HPF, secs=6.0):
    """The wet impulse response (wet = 1, before Godot's 0.6 wet scale) of one channel."""
    n = int(secs * SR)
    x = np.zeros(n)
    x[max(10, int(round(PREDELAY_MS / 1000 * SR)))] = 1.0
    if hpf > 0:
        p = np.exp(-2 * np.pi * hpf * 6000 / SR)
        x = signal.lfilter([(1 + p) / 2, -(1 + p) / 2], [1, -p], x)
    fb = min(max(0.7 + room_size * 0.28, 0.7), 0.98)
    aux = (damping / 2 + 0.5) ** 2
    d = np.exp(-2 * np.pi * aux * 10000 / SR)
    out = np.zeros(n)
    for tuning in COMBS:
        size = int(round(tuning * SR))
        y = np.zeros(n)
        zi = np.zeros(1)
        for start in range(size, n, size):   # each block reads what was written one comb length ago
            end = min(n, start + size)
            prev = slice(start - size, end - size)
            v = fb * (x[prev] + y[prev])
            y[start:end], zi = signal.lfilter([1 - d], [1, -d], v, zi=zi)
        out += y
    for tuning in ALLPASSES:
        size = int(round(tuning * SR))
        buf = np.zeros(n)
        res = np.zeros(n)
        for start in range(0, n, size):
            end = min(n, start + size)
            back = buf[start - size:end - size] if start >= size else np.zeros(end - start)
            buf[start:end] = 0.7 * back + out[start:end]
            res[start:end] = back - 0.7 * buf[start:end]
        out = res
    return out


def t60(ir):
    """Schroeder T20 x3 in the 500 Hz-1 kHz octaves, as tools/audio/report.py --rt60 measures."""
    ir = signal.sosfilt(signal.butter(4, (355.0, 1414.0), "bandpass", fs=SR, output="sos"), ir)
    e = ir ** 2
    sch = np.cumsum(e[::-1])[::-1]
    db = 10 * np.log10(sch / sch[0] + 1e-30)
    return (np.argmax(db <= -25) - np.argmax(db <= -5)) / SR * 3.0


def sabine(size, height, room, absorption):
    w, d = size
    volume = w * d * height
    area = (absorption[room["floor"]] + absorption[room["ceiling"]]) * w * d \
        + absorption[room["walls"]] * 2 * (w + d) * height + room["furnishing"]
    rt60 = 0.161 * volume / area
    return volume, rt60, 0.057 * np.sqrt(volume / rt60)


def fit_room_size(rt60, damping):
    lo, hi = 0.0, 0.92
    if t60(godot_reverb_ir(lo, damping)) >= rt60:
        return lo
    for _ in range(14):
        mid = (lo + hi) / 2
        if t60(godot_reverb_ir(mid, damping, secs=max(4.0, rt60 * 2.5))) < rt60:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def main():
    with open(DATA) as f:
        data = json.load(f)
    out = {}
    print("%-9s %7s %6s %6s | %9s %7s %6s %8s" % ("room", "V m3", "RT60", "r_c", "room_size", "damping", "wet", "achieved"))
    for name, room in data["rooms"].items():
        volume, rt60, rc = sabine(data["sizes"][name], data["height"], room, data["absorption"])
        damping = room["brightness"]
        size = fit_room_size(rt60, damping)
        ir = godot_reverb_ir(size, damping, secs=max(4.0, rt60 * 2.5))
        energy = float(np.sum((0.6 * ir) ** 2))
        ratio_db = 20 * np.log10(data["reference_distance_m"] / rc) + data["mix_offset_db"]
        wet = float(np.sqrt(10 ** (ratio_db / 10) / energy))
        out[name] = {"room_size": round(size, 4), "damping": damping, "wet": round(min(wet, 1.0), 4),
                     "predelay_ms": PREDELAY_MS, "hipass": HPF, "rt60": round(rt60, 2), "tail_vs_direct_db": round(ratio_db, 1)}
        print("%-9s %7.1f %6.2f %6.2f | %9.3f %7.2f %6.3f %8.2f" % (name, volume, rt60, rc, size, damping, wet, t60(ir)))
    data["godot"] = out
    with open(DATA, "w") as f:
        json.dump(data, f, indent="\t", ensure_ascii=False)
        f.write("\n")


if __name__ == "__main__":
    main()
