"""Finishes gen_sfx.py's takes into the game's sounds: picks the best take of each, then
- one-shots: starts at the hit (no leading silence), cut to its length with a short fade, levelled;
- loops: the steadiest stretch of the take, its end crossfaded into its start (no click on the seam);
and writes assets/audio/sfx/<name>.ogg (AudioDirector plays it in place of its synthesis). Loops get
loop=true in their .import.

    uv run --with numpy --with soundfile python3 tools/sfx/finish_sfx.py TAKES_DIR
"""
import glob
import os
import subprocess
import sys

import numpy as np
import soundfile as sf

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SFX = os.path.join(ROOT, "assets", "audio", "sfx")
# name: (kind, seconds, peak dBFS)
SPEC = {
    "eco": ("oneshot", 6.5, -1.0),
    "click": ("oneshot", 0.25, -3.0),
    "button": ("oneshot", 0.3, -3.0),
    "beep": ("oneshot", 0.35, -6.0),
    "blip": ("oneshot", 0.2, -6.0),
    "cloth": ("oneshot", 1.2, -3.0),
    "cork": ("oneshot", 0.4, -3.0),
    "torch": ("loop", 4.0, -3.0),
    "tape": ("loop", 4.0, -6.0),
    "creak_loop": ("loop", 4.0, -3.0),
    "airless": ("loop", 5.0, -6.0),
    "babble": ("loop", 5.0, -6.0),
}


def mono(x):
    return x.mean(axis=1) if x.ndim > 1 else x


def env(x, sr, win=0.02):
    n = max(1, int(sr * win))
    m = mono(x) ** 2
    return np.sqrt(np.convolve(m, np.ones(n) / n, mode="same"))


def score(name, x, sr):
    kind, secs, _ = SPEC[name]
    e = env(x, sr)
    if e.max() <= 1e-6:
        return -1e9
    if kind == "loop":   # steady: little swing of its loudness, and not silent
        seg = e[int(sr * 0.5): -int(sr * 0.5) or None]
        return -np.std(seg) / (np.mean(seg) + 1e-6) + 0.1 * np.log10(np.mean(seg) + 1e-6)
    if name == "eco":    # a swell that lands hard: dynamic range of the take
        return np.percentile(e, 99) / (np.percentile(e, 20) + 1e-4)
    peak = int(np.argmax(e))   # one-shots: one clean hit, quiet after it
    after = e[peak + int(sr * secs):]
    tail = after.mean() if after.size else 0.0
    return e[peak] / (tail + e[peak] * 0.02) - peak / sr


def finish_oneshot(x, sr, secs, peak_db):
    e = env(x, sr, 0.005)
    start = int(np.argmax(e > e.max() * 0.08))
    start = max(0, start - int(sr * 0.01))
    y = x[start: start + int(sr * secs)].copy()
    fade = min(len(y) // 3, int(sr * 0.08))
    ramp = np.linspace(1.0, 0.0, fade) ** 2
    y[-fade:] *= ramp[:, None] if y.ndim > 1 else ramp
    y[: int(sr * 0.003)] *= np.linspace(0, 1, int(sr * 0.003))[:, None] if y.ndim > 1 else np.linspace(0, 1, int(sr * 0.003))
    return level(y, peak_db)


def finish_loop(x, sr, secs, peak_db):
    n = int(sr * secs)
    cross = int(sr * 0.5)
    e = env(x, sr, 0.1)
    best, best_s = 0, 1e9
    for s in range(0, max(1, len(x) - n - cross), int(sr * 0.1)):
        seg = e[s: s + n + cross]
        v = np.std(seg) / (np.mean(seg) + 1e-6)
        if v < best_s:
            best, best_s = s, v
    y = x[best: best + n + cross].copy()
    head, tail = y[:cross], y[n: n + cross]
    a = np.linspace(0, 1, cross)
    a = a[:, None] if y.ndim > 1 else a
    y = y[:n]
    y[:cross] = head * np.sqrt(a) + tail * np.sqrt(1 - a)   # equal-power: the end runs into the start
    return level(y, peak_db)


def level(y, peak_db):
    return y * (10 ** (peak_db / 20) / (np.max(np.abs(y)) + 1e-9))


def main():
    takes = sys.argv[1]
    for name, (kind, secs, peak_db) in SPEC.items():
        files = sorted(glob.glob(os.path.join(takes, f"{name}_*.wav")))
        if not files:
            print("missing", name)
            continue
        best = max(files, key=lambda f: score(name, *sf.read(f)))
        x, sr = sf.read(best)
        y = finish_oneshot(x, sr, secs, peak_db) if kind == "oneshot" else finish_loop(x, sr, secs, peak_db)
        wav = os.path.join(takes, f"_{name}.wav")
        sf.write(wav, y, sr)
        ogg = os.path.join(SFX, f"{name}.ogg")
        sf.write(ogg, y, sr, format="OGG", subtype="VORBIS")   # (this Mac's ffmpeg has no vorbis encoder)
        print(name, kind, "from", os.path.basename(best), "->", os.path.relpath(ogg, ROOT))
        imp = ogg + ".import"
        if kind == "loop" and os.path.exists(imp):
            s = open(imp).read().replace("loop=false", "loop=true")
            open(imp, "w").write(s)


if __name__ == "__main__":
    main()
