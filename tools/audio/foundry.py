"""The station's sounds, synthesized offline into assets/audio/sfx/ (docs/PONTOS_CEGOS.md §2).

Procedural, so there is nothing to license: every sound is built from physics-shaped parts
(modal resonances of struck metal, stick-slip friction, bubble resonance for water, a diesel's
firing pulses) at 44.1 kHz. Seeded, so a run always makes the same files.

  * Whatever repeats gets several takes (<name>_1.wav ...); AudioDirector never plays the same one
    twice in a row.
  * Loops are made circular (noise shaped in the frequency domain, tones with whole cycles), so
    they join without a click; their loop points go in a smpl chunk, which Godot reads on import.
  * Levels: each sound is matched to the loudness of the in-code synthesis it replaces (measured
    with tools/audio/report.py on 14/10, see LEVELS), so the volumes the game passes stay right.
    Peaks are limited to -1 dBTP.

Usage: uv run --with numpy --with scipy python3 tools/audio/foundry.py [name ...]
Then:  tools/audio/report.py assets/audio/sfx --png=dev/out/audio/png   (and look at the PNGs)
"""
import os
import struct
import sys

import numpy as np
from scipy import signal

import report  # tools/audio/report.py: the same loudness and peak measures

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "sfx")

# Loudness each sound is matched to (K-weighted, LUFS scale): "hit" = its loudest 50 ms (short
# sounds), "lufs" = integrated (loops). Measured on the old synthesis, 14/10/2026.
LEVELS = {
    "click": ("hit", -16.9), "button": ("hit", -23.1), "relay": ("hit", -20.8), "breaker": ("hit", -19.6),
    "thunk": ("hit", -23.2), "beep": ("hit", -13.9), "blip": ("hit", -17.0), "chair": ("hit", -18.1),
    "page": ("hit", -18.1), "drawer": ("hit", -18.1), "door_creak": ("hit", -18.1), "shelf_slide": ("hit", -18.1),
    "step_concrete": ("hit", -21.3), "step_wet": ("hit", -21.3), "step_puddle": ("hit", -20.0), "step_metal": ("hit", -20.6),
    "drip": ("hit", -12.5), "eco": ("hit", -7.0),
    "hum": ("lufs", -16.4), "hum_load": ("lufs", -16.4), "lift": ("lufs", -18.0), "motor": ("lufs", -21.7),
    "vent": ("lufs", -20.6), "drone": ("lufs", -28.2), "static": ("lufs", -8.2), "babble": ("lufs", -30.8),
    "tape": ("lufs", -27.7), "torch": ("lufs", -18.9),
}
CEILING_DBTP = -1.0


# ---------------------------------------------------------------- building blocks

def t_of(n):
    return np.arange(n) / SR


def n_of(secs):
    return int(round(secs * SR))


def sos(kind, freq, order=2):
    return signal.butter(order, freq, kind, fs=SR, output="sos")


def filt(x, kind, freq, order=2):
    return signal.sosfilt(sos(kind, freq, order), x)


def resonator(x, freq, tau, gain=1.0):
    """A struck mode: a two-pole resonance at `freq` ringing down with time constant `tau` (s)."""
    r = np.exp(-1.0 / (tau * SR))
    w = 2 * np.pi * freq / SR
    b = [(1 - r * r) * 0.5 * gain]
    a = [1.0, -2 * r * np.cos(w), r * r]
    return signal.lfilter(b, a, x)


def modes(x, freqs, taus, gains):
    return sum(resonator(x, f, t, g) for f, t, g in zip(freqs, taus, gains))


def contact(n, at, width, amp=1.0):
    """The force of an impact: a half-sine pulse `width` seconds long (shorter = harder = brighter)."""
    x = np.zeros(n)
    w = max(2, n_of(width))
    i = n_of(at)
    if i < n:
        pulse = np.sin(np.pi * np.arange(w) / w) * amp
        x[i:i + w] += pulse[:max(0, min(w, n - i))]
    return x


def burst(n, at, length, rng, amp=1.0, lo=None, hi=None):
    """A short noise burst (grit, a scrape), exponentially decaying over `length` seconds."""
    x = np.zeros(n)
    i = n_of(at)
    if i >= n:
        return x
    m = min(n - i, n_of(length * 5))
    b = rng.standard_normal(m) * np.exp(-np.arange(m) / max(1, n_of(length)))
    if lo and hi:
        b = filt(b, "bandpass", [lo, hi])
    elif lo:
        b = filt(b, "highpass", lo)
    elif hi:
        b = filt(b, "lowpass", hi)
    x[i:i + m] += b * amp
    return x


def bubble(n, at, f0, rng, amp=1.0):
    """A water bubble's ring (van den Doel 2005): a sine whose pitch rises as it decays."""
    x = np.zeros(n)
    i = n_of(at)
    if i >= n:
        return x
    radius = 3.0 / f0                               # Minnaert: f0 ~ 3 / r (m)
    damp = 0.13 / radius + 0.0072 * radius ** -1.5  # 1/s
    rise = 0.1 * damp * rng.uniform(0.8, 1.3)
    m = min(n - i, n_of(6.0 / damp))
    t = t_of(m)
    phase = 2 * np.pi * f0 * (t + 0.5 * rise * t * t)
    x[i:i + m] += np.sin(phase) * np.exp(-damp * t) * amp
    return x


def fade(x, fade_in=0.002, fade_out=0.01):
    x = x.copy()
    a, b = n_of(fade_in), n_of(fade_out)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def dc_block(x, cut=25.0):
    return filt(x, "highpass", cut, 2)


# ---------------------------------------------------------------- circular (loopable) parts

def circ_noise(n, rng, slope_db_oct=0.0, lo=None, hi=None, peaks=()):
    """Noise of length n that wraps onto itself (shaped in the frequency domain): slope 0 = white,
    -3 = pink, -6 = brown; optional band edges and resonant peaks [(freq, q, gain_db)]."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    shape = (f / 1000.0) ** (slope_db_oct / 6.02)
    if lo:
        shape *= 1 / np.sqrt(1 + (lo / f) ** 4)
    if hi:
        shape *= 1 / np.sqrt(1 + (f / hi) ** 4)
    for fc, q, g in peaks:
        shape *= 1 + (10 ** (g / 20) - 1) / (1 + ((f - fc) / (fc / q)) ** 2)
    spec *= shape
    spec[0] = 0
    y = np.fft.irfft(spec, n)
    return y / (np.std(y) + 1e-12)


def circ_filter(x, lo=None, hi=None, peaks=()):
    """Filters a loop circularly (the result still wraps without a seam)."""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = f[1]
    shape = np.ones_like(f)
    if lo:
        shape *= 1 / np.sqrt(1 + (lo / f) ** 4)
    if hi:
        shape *= 1 / np.sqrt(1 + (f / hi) ** 4)
    for fc, q, g in peaks:
        shape *= 1 + (10 ** (g / 20) - 1) / (1 + ((f - fc) / (fc / q)) ** 2)
    spec *= shape
    spec[0] = 0
    return np.fft.irfft(spec, n)


def circ_lfo(n, rng, top_hz):
    """A slow random wobble (0-mean, unit std) that wraps: noise with nothing above `top_hz`."""
    return circ_noise(n, rng, 0.0, None, top_hz)


def tone(n, freq, amp=1.0, phase=0.0):
    return amp * np.sin(2 * np.pi * freq * t_of(n) + phase)


def whole(freq, secs):
    """The frequency nearest `freq` that fits a whole number of cycles in a loop of `secs`."""
    return max(1, round(freq * secs)) / secs


def circ_add(buf, at, event):
    """Adds `event` into the loop `buf` at sample `at`, its tail wrapping round to the start."""
    n = len(buf)
    at %= n
    first = min(len(event), n - at)
    buf[at:at + first] += event[:first]
    if len(event) > first:
        buf[:len(event) - first] += event[first:]


# ---------------------------------------------------------------- loudness and files

def loudness(x, kind):
    """The same measures as tools/audio/report.py: 'hit' = loudest 50 ms, 'lufs' = gated integrated."""
    col = x.reshape(-1, 1)
    return report.loudest(col, SR) if kind == "hit" else report.integrated_lufs(col, SR)


def true_peak_db(x):
    return report.true_peak(x.reshape(-1, 1))


def limit(x, ceiling_db=CEILING_DBTP, loop=False):
    """A look-ahead peak limiter (1.5 ms look-ahead, 60 ms release); a loop is limited by its gain
    curve's own wrap so it still joins."""
    ceiling = 10 ** ((ceiling_db - 0.3) / 20)
    up = np.abs(signal.resample_poly(x, 4, 1))[:4 * len(x)]
    env = up.reshape(-1, 4).max(axis=1)
    need = np.minimum(1.0, ceiling / np.maximum(env, 1e-9))
    if need.min() >= 1.0:
        return x
    look = n_of(0.0015)
    padded = np.concatenate([need, need[:look]]) if loop else np.concatenate([need, np.ones(look)])
    g = np.lib.stride_tricks.sliding_window_view(padded, look + 1).min(axis=1)[:len(x)]
    rel = np.exp(-1 / (0.06 * SR))
    out = np.empty_like(g)
    cur = 1.0
    for _ in range(2 if loop else 1):   # a loop goes round twice so its start knows its end
        for i in range(len(g)):
            cur = g[i] if g[i] < cur else min(g[i], cur * rel + (1 - rel))
            out[i] = cur
    return x * out


def level(x, name, loop=False, spread_db=0.0, rng=None):
    kind, target = LEVELS[name]
    if rng is not None and spread_db:
        target += rng.uniform(-spread_db, spread_db)
    x = x * 10 ** ((target - loudness(x, kind)) / 20)
    if true_peak_db(x) > CEILING_DBTP:
        x = limit(x, CEILING_DBTP, loop)
    return x


def write_wav(path, x, loop=False):
    """16-bit mono WAV with TPDF dither; a loop gets a smpl chunk (Godot: loop forward, end exclusive)."""
    rng = np.random.default_rng(0)
    q = np.clip(np.round(x * 32767 + rng.uniform(-0.5, 0.5, len(x)) + rng.uniform(-0.5, 0.5, len(x))), -32768, 32767)
    data = q.astype("<i2").tobytes()
    chunks = struct.pack("<4sIHHIIHH", b"fmt ", 16, 1, 1, SR, SR * 2, 2, 16)
    chunks += struct.pack("<4sI", b"data", len(data)) + data
    if loop:
        smpl = struct.pack("<9I", 0, 0, int(1e9 / SR), 60, 0, 0, 0, 1, 0)
        smpl += struct.pack("<6I", 0, 0, 0, len(x), 0, 0)
        chunks += struct.pack("<4sI", b"smpl", len(smpl)) + smpl
    with open(path, "wb") as f:
        f.write(struct.pack("<4sI4s", b"RIFF", 4 + len(chunks), b"WAVE") + chunks)


# ---------------------------------------------------------------- mechanisms

def click(rng):
    """A toggle switch: the lever snaps over centre, then seats; tiny plastic and spring modes."""
    n = n_of(0.08)
    seat = rng.uniform(0.004, 0.009)
    x = contact(n, 0.0005, 0.00015, 1.0) + contact(n, seat, 0.0002, rng.uniform(0.35, 0.55))
    x += burst(n, 0.0005, 0.0008, rng, 0.3, lo=2500)
    k = rng.uniform(0.92, 1.08)
    y = modes(x, [2300 * k, 3700 * k, 5200 * k, 7600 * k, 9800 * k], [0.012, 0.009, 0.007, 0.005, 0.004], [1.0, 0.8, 0.6, 0.45, 0.3])
    y += resonator(x, 650 * k, 0.008, 0.6)
    return fade(dc_block(y, 120), 0.0005, 0.02)


def button(rng):
    """A console push-button: a dome collapses under the finger, soft plastic body."""
    n = n_of(0.05)
    x = contact(n, 0.0005, 0.0003) + burst(n, 0.0005, 0.0005, rng, 0.15, lo=3000)
    k = rng.uniform(0.92, 1.08)
    y = modes(x, [1800 * k, 3200 * k, 4600 * k, 6900 * k], [0.005, 0.004, 0.003, 0.002], [1.0, 0.7, 0.5, 0.3])
    y += resonator(x, 420 * k, 0.01, 0.7)
    return fade(dc_block(y, 120), 0.0005, 0.015)


def relay(rng):
    """An industrial relay pulling in: the armature hits, bounces on its contacts, the case rings."""
    n = n_of(0.22)
    x = contact(n, 0.001, 0.0001, 1.0)
    t = 0.001
    for amp in (0.45, 0.2, 0.08):
        t += rng.uniform(0.0011, 0.0019)
        x += contact(n, t, 0.0001, amp)
    k = rng.uniform(0.94, 1.06)
    y = modes(x, [1150 * k, 2380 * k, 3950 * k, 6100 * k, 8400 * k], [0.045, 0.032, 0.022, 0.016, 0.012], [1.0, 0.8, 0.6, 0.4, 0.25])
    y += modes(filt(x, "lowpass", 2000), [180, 410, 620], [0.07, 0.05, 0.04], [0.9, 0.6, 0.4])
    return fade(dc_block(y, 60), 0.0005, 0.03)


def breaker(rng):
    """The main breaker: a heavy spring snaps the contacts apart, the handle slams its stop, the
    sheet-steel cabinet booms."""
    n = n_of(0.9)
    hit = contact(n, 0.001, 0.00008, 1.0) + burst(n, 0.001, 0.004, rng, 0.25, lo=1500)
    stop_at = rng.uniform(0.045, 0.07)
    stop = contact(n, stop_at, 0.0004, 0.55)
    k = rng.uniform(0.95, 1.05)
    y = modes(hit, [640 * k, 1380 * k, 2750 * k, 4100 * k], [0.06, 0.045, 0.03, 0.02], [1.0, 0.8, 0.5, 0.3])
    y += modes(stop, [880 * k, 1900 * k], [0.04, 0.025], [0.8, 0.5])
    panel = filt(hit + stop, "lowpass", 900)
    y += modes(panel, [92, 141, 207, 318, 455], [0.3, 0.25, 0.2, 0.15, 0.12], [1.6, 1.3, 1.1, 0.8, 0.6])
    return fade(dc_block(y, 40), 0.0005, 0.1)


def thunk(rng):
    """A heavy steel part landing: a dull contact into low plate modes, a little clank on top."""
    n = n_of(0.9)
    x = contact(n, 0.001, rng.uniform(0.002, 0.003), 1.0)
    k = rng.uniform(0.93, 1.07)
    body = modes(x, [58 * k, 87 * k, 131 * k, 196 * k, 274 * k, 389 * k, 560 * k],
                 [0.35, 0.3, 0.22, 0.16, 0.12, 0.08, 0.05], [1.0, 1.0, 0.9, 0.8, 0.7, 0.55, 0.4])
    clank = modes(contact(n, 0.0015, 0.0003), [930 * k, 1640 * k, 2480 * k], [0.06, 0.045, 0.03], [0.9, 0.6, 0.4])
    # A low mode answers a strike far louder than a high one: balanced by ear-less measure (report:
    # under half the energy below 120 Hz), so a laptop still hears the steel and not only a puff.
    y = body / np.std(body) + clank / np.std(clank) * 0.7 + burst(n, 0.001, 0.012, rng, 0.5, hi=1500)
    return fade(dc_block(y, 30), 0.001, 0.12)


def beep(freq, secs):
    """A piezo beeper: a square-ish tone (odd harmonics, band-limited) through a small transducer."""
    n = n_of(secs)
    y = sum(tone(n, freq * h, 1.0 / h) for h in (1, 3, 5, 7, 9) if freq * h < 16000)
    y = filt(y, "highpass", 500)
    return fade(y, 0.002, 0.004)


def wobble(n, rng, hz):
    """A slow random wander, zero mean and unit spread (not circular: for one-shots)."""
    w = signal.sosfiltfilt(sos("lowpass", hz, 2), rng.standard_normal(n))
    return (w - w.mean()) / (w.std() + 1e-12)


def friction(n, rng, rate_lo, rate_hi, wander_hz, jitter=0.25):
    """Stick-slip: the impulse train of a surface catching and letting go, at a wandering rate."""
    t = 0.0
    out = np.zeros(n)
    lfo = wobble(n, rng, wander_hz)
    lfo = (lfo - lfo.min()) / (np.ptp(lfo) + 1e-9)
    while True:
        i = n_of(t)
        if i >= n:
            break
        out[i] = rng.uniform(0.4, 1.0)
        rate = rate_lo + (rate_hi - rate_lo) * lfo[i]
        t += (1.0 / rate) * rng.uniform(1 - jitter, 1 + jitter)
    return out


def chair(rng):
    """A worn chair's swivel creaking: stick-slip through the seat's steel and plywood."""
    n = n_of(0.42)
    x = friction(n, rng, 60, 180, 6.0)
    env = np.minimum(1, t_of(n) / 0.05) * np.clip((0.38 - t_of(n)) / 0.1, 0, 1)
    k = rng.uniform(0.9, 1.1)
    y = modes(x * env, [310 * k, 760 * k, 1290 * k, 2140 * k, 3300 * k], [0.02, 0.015, 0.012, 0.009, 0.006], [1.0, 0.9, 0.7, 0.5, 0.3])
    return fade(dc_block(y, 80), 0.003, 0.03)


def page(rng):
    """A page turning: the sheet lifts with a crinkle (sparse ticks in its stiff modes), then flaps."""
    n = n_of(0.5)
    t = t_of(n)
    lift = filt(rng.standard_normal(n), "bandpass", [2000, 8000]) * np.clip(t / 0.12, 0, 1) * np.exp(-np.clip(t - 0.12, 0, None) / 0.08)
    ticks = (rng.random(n) < 250 / SR) * rng.uniform(-1, 1, n)
    crinkle = modes(ticks, list(rng.uniform(2000, 6500, 6)), [0.003] * 6, [0.6] * 6) * np.exp(-t / 0.25)
    flap_at = rng.uniform(0.24, 0.3)
    flap = burst(n, flap_at, 0.03, rng, 0.9, 300, 1500)
    y = lift * 0.35 + crinkle * 1.5 + flap
    return fade(dc_block(y, 150), 0.01, 0.05)


def drawer(rng):
    """A steel filing drawer on ball-bearing slides: it rolls out (balls rumbling, folders shifting
    inside the box) and hits its stop."""
    n = n_of(1.0)
    t = t_of(n)
    roll = 0.56
    speed = np.where(t < roll, np.sin(np.pi * np.clip(t / roll, 0, 1)), 0.0)
    rumble = rng.standard_normal(n) * (0.4 + 0.6 * (np.sin(2 * np.pi * np.cumsum(30 + 40 * speed) / SR) > 0.6))
    rumble = filt(rumble, "bandpass", [150, 2500]) * speed
    box = [240, 520, 870, 1420, 2300]
    y = modes(rumble, box, [0.05, 0.04, 0.03, 0.02, 0.015], [1.0, 0.8, 0.6, 0.4, 0.25]) * 0.6
    for at in rng.uniform(0.08, roll - 0.05, 4):   # folders sliding against each other
        y += burst(n, at, 0.012, rng, rng.uniform(0.1, 0.25), hi=1200)
    stop = contact(n, roll + 0.01, 0.0006, 2.0) + contact(n, roll + 0.025, 0.0003, 0.6)
    y += modes(stop, box + [3400], [0.09, 0.07, 0.05, 0.04, 0.03, 0.02], [1.0, 0.9, 0.7, 0.5, 0.35, 0.2])
    return fade(dc_block(y, 70), 0.01, 0.12)


def door_creak(rng):
    """A heavy steel door on dry hinges: slow stick-slip groaning through the leaf's low modes, and
    now and then the hinge pin squeals."""
    n = n_of(1.6)
    t = t_of(n)
    env = np.clip(t / 0.15, 0, 1) * np.clip((1.55 - t) / 0.3, 0, 1)
    slips = friction(n, rng, 9, 40, 1.5, 0.35) * env
    k = rng.uniform(0.92, 1.08)
    leaf = [96, 150, 233, 340, 492, 710, 1050, 1530]
    y = modes(slips, [f * k for f in leaf], [0.2, 0.17, 0.14, 0.11, 0.09, 0.07, 0.05, 0.035], [1.0, 0.9, 0.85, 0.75, 0.6, 0.45, 0.3, 0.2])
    squeal_f = rng.uniform(620, 880) * (1 + 0.02 * wobble(n, rng, 3))
    phase = 2 * np.pi * np.cumsum(squeal_f) / SR
    gate = np.clip(wobble(n, rng, 2) - 0.6, 0, 1)   # the pin squeals now and then
    squeal = (np.sin(phase) + 0.4 * np.sin(2 * phase) + 0.2 * np.sin(3 * phase)) * gate * env
    y = y / (np.std(y) + 1e-9) + squeal * 0.25
    return fade(dc_block(y, 50), 0.02, 0.1)


def shelf_slide(rng):
    """A loaded steel shelf dragged over concrete: grinding grit, judder, the frame's ring, things on
    it rattling, and a stop."""
    n = n_of(2.3)
    t = t_of(n)
    env = np.clip(t / 0.25, 0, 1) * np.clip((2.1 - t) / 0.5, 0, 1)
    judder = 0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(18 + 4 * wobble(n, rng, 1)) / SR)
    scrape = filt(rng.standard_normal(n), "bandpass", [300, 3000]) * judder * env
    grit = (rng.random(n) < 80 / SR) * rng.uniform(-1, 1, n) * env
    y = scrape + filt(grit, "highpass", 2000) * 3
    y += modes(scrape, [130, 280, 470, 820], [0.08, 0.06, 0.05, 0.04], [0.5, 0.4, 0.3, 0.2])
    for at in rng.uniform(0.2, 1.9, 9):   # boxes and tins shifting on the shelves
        y += modes(contact(n, at, 0.0004, rng.uniform(0.2, 0.6)), list(rng.uniform(600, 2200, 3)), [0.02] * 3, [0.6] * 3)
    y += modes(contact(n, 2.12, 0.002, 2.0), [95, 140, 280, 470], [0.2, 0.15, 0.1, 0.06], [1.0, 0.8, 0.6, 0.4])
    return fade(dc_block(y, 50), 0.02, 0.1)


# ---------------------------------------------------------------- footsteps and water

def _boot(n, at, rng, amp, k):
    """A work boot's rubber sole meeting the floor: a soft thump (body and floor) and a grit tick."""
    x = contact(n, at, rng.uniform(0.002, 0.0035), amp)
    y = modes(x, [rng.uniform(140, 190) * k, 320 * k, 600 * k], [0.018, 0.012, 0.008], [0.8, 0.7, 0.5])
    y += burst(n, at, 0.005, rng, amp * 0.4, 1200, 6000)   # the heel's edge biting
    return y


def step(surface, rng):
    """One step (heel, then the ball of the foot) on concrete, wet concrete, a puddle or steel plate."""
    n = n_of(0.45)
    k = rng.uniform(0.9, 1.1)
    heel = 0.004
    ball = heel + rng.uniform(0.07, 0.11)
    y = _boot(n, heel, rng, 1.0, k) + _boot(n, ball, rng, rng.uniform(0.45, 0.65), k * 1.1)
    if surface in ("concrete", "wet"):
        y += burst(n, heel + 0.003, 0.02, rng, rng.uniform(0.05, 0.1), 2500, 8000)   # grit under the sole
        y += burst(n, ball + 0.002, 0.03, rng, rng.uniform(0.04, 0.08), 2500, 8000)  # the scuff as it rolls
    if surface == "wet":
        y += burst(n, heel + 0.005, 0.012, rng, 0.18, 900, 3000)                    # the sole's squelch
        for _ in range(rng.integers(2, 4)):
            y += bubble(n, heel + rng.uniform(0.01, 0.08), rng.uniform(1500, 3500), rng, rng.uniform(0.05, 0.12))
    if surface == "puddle":
        y *= 0.6
        y += burst(n, heel + 0.003, 0.05, rng, 0.9, 500, 5000)                      # the splash
        y += burst(n, heel + 0.01, 0.06, rng, 0.25, None, 600)                      # water sloshing
        for _ in range(rng.integers(6, 11)):
            y += bubble(n, heel + rng.uniform(0.02, 0.2), rng.uniform(900, 3500), rng, rng.uniform(0.15, 0.4))
    if surface == "metal":
        plate = [143, 231, 352, 497, 688, 941, 1290, 1770, 2430]
        for at, amp in ((heel, 1.0), (heel + rng.uniform(0.012, 0.02), 0.25), (ball, 0.5)):   # the plate rattles once on its seat
            y += modes(contact(n, at, 0.002, amp), [f * k for f in plate],
                       [0.18, 0.15, 0.12, 0.1, 0.08, 0.06, 0.05, 0.04, 0.03], [0.5, 0.5, 0.45, 0.4, 0.35, 0.3, 0.22, 0.15, 0.1])
    return fade(dc_block(y, 60), 0.001, 0.06)


def drip(rng):
    """A drop falling into a puddle: the tick of impact, then the bubble it traps ringing upward."""
    n = n_of(0.25)
    f0 = rng.uniform(800, 2500)
    y = burst(n, 0.001, 0.0005, rng, 0.15, 3000) + bubble(n, 0.002, f0, rng, 1.0)
    if rng.random() < 0.5:
        y += bubble(n, rng.uniform(0.01, 0.04), f0 * rng.uniform(1.3, 2.0), rng, 0.3)
    y += burst(n, 0.001, 0.008, rng, 0.08, None, 400)
    return fade(dc_block(y, 80), 0.0005, 0.03)


# ---------------------------------------------------------------- loops (circular)

def diesel(rng, load):
    """The station's diesel generator set, 6 cylinders, four-stroke, 1800 rpm for 60 Hz (Brazil): a
    cylinder fires 90 times a second, the whole cycle repeats 15 times a second. Exhaust chug through
    the stack, combustion clatter, valve ticks, the cooling fan (6 blades on the 30 Hz shaft) and the
    alternator's 120 Hz magnetostriction hum. `load` 0..1 makes the combustion heavier, not faster
    (the governor holds the speed; the station dips the pitch on a load step)."""
    secs = 6.0
    n = n_of(secs)
    cyl = rng.uniform(0.88, 1.12, 6)
    pulse_len = n_of(0.012)
    tp = t_of(pulse_len)
    shape = (1 - np.exp(-tp / 0.0008)) * np.exp(-tp / (0.004 + 0.002 * load))
    chug = np.zeros(n)
    clatter = np.zeros(n)
    for k in range(int(90 * secs)):
        at = n_of(k / 90.0)
        a = cyl[k % 6] * rng.uniform(0.95, 1.05) * (1 + 0.5 * load)
        circ_add(chug, at, shape * a)
        knock = rng.standard_normal(n_of(0.004)) * np.exp(-t_of(n_of(0.004)) / 0.0012) * a * (0.5 + 0.8 * load)
        circ_add(clatter, at + n_of(0.0015), knock)
    for k in range(int(15 * secs * 12)):   # 12 valves a cycle closing on their seats
        tick = rng.standard_normal(n_of(0.002)) * np.exp(-t_of(n_of(0.002)) / 0.0005) * rng.uniform(0.2, 0.35)
        circ_add(clatter, n_of(k / (15 * 12.0)) + n_of(0.004), tick)
    chug = circ_filter(chug, 25, 300 + 400 * load, [(68, 3, 8), (190, 4, 5)])
    clatter = circ_filter(clatter, 1500, 6000)
    fan = circ_noise(n, rng, -3, 60, 2500) * 0.25 + tone(n, whole(180, secs), 0.08) + tone(n, whole(360, secs), 0.03)
    alt = tone(n, 120, 0.12) + tone(n, 240, 0.05) + tone(n, 360, 0.03) + tone(n, whole(1080, secs), 0.006)
    y = chug / (np.std(chug) + 1e-9) * 1.0 + clatter / (np.std(clatter) + 1e-9) * (0.18 + 0.2 * load) + fan + alt
    return y


def lift():
    """The workshop's cargo lift: an induction hoist motor (120 Hz hum, slot whine), its worm gear
    and the cables paying out over the sheave."""
    rng = np.random.default_rng(11)
    secs = 2.0
    n = n_of(secs)
    motor = tone(n, 120, 0.25) + tone(n, 240, 0.1) + tone(n, whole(1730, secs), 0.05) + tone(n, whole(1850, secs), 0.03)
    gear = tone(n, whole(480, secs), 0.18) * (1 + 0.3 * tone(n, whole(29.5, secs)))
    cables = circ_noise(n, rng, -6, 30, 400) * (1 + 0.4 * tone(n, whole(3.5, secs)))
    hiss = circ_noise(n, rng, 0, 1500, 6000) * 0.04
    return motor + gear + cables * 0.35 + hiss


def motor():
    """The robot's joint servos: a brushed DC motor (commutation tone, brush noise turning with it),
    its gear train's mesh whine and the PWM drive's faint whistle."""
    rng = np.random.default_rng(12)
    secs = 2.0
    n = n_of(secs)
    rot = whole(60, secs)
    y = tone(n, whole(360, secs), 0.3) + tone(n, whole(720, secs), 0.12) + tone(n, whole(1080, secs), 0.06)
    y += tone(n, whole(1260, secs), 0.12) * (1 + 0.5 * tone(n, rot))
    y += circ_noise(n, rng, 0, 2000, 6000) * 0.12 * (1 + 0.6 * tone(n, rot))
    y += tone(n, whole(3900, secs), 0.015)
    return y


def vent():
    """The ventilation: an axial fan (8 blades at 1450 rpm: blade pass 193.3 Hz) pushing air down
    the duct, its broadband rush wavering slowly, and the duct's own resonances."""
    rng = np.random.default_rng(13)
    secs = 12.0
    n = n_of(secs)
    bpf = 1450 / 60 * 8
    tonal = tone(n, bpf, 0.12) + tone(n, 2 * bpf, 0.05) + tone(n, 3 * bpf, 0.02) + tone(n, 1450 / 60, 0.03)
    tonal *= 1 + 0.15 * tone(n, 1 / secs) + 0.1 * tone(n, 2 / secs, 1, 1.0)
    rush = circ_noise(n, rng, -3, 40, 2200, [(340, 4, 4), (680, 5, 3)])
    rush *= 1 + 0.2 * circ_lfo(n, rng, 0.8)
    rumble = circ_noise(n, rng, -6, 20, 150) * 0.5
    return rush * 0.6 + rumble + tonal


def drone():
    """The station's room tone: the ground's deep rumble, a far transformer's 120 Hz family, and still
    air. Its harmonics (240-480 Hz) keep it present on small speakers that lose the rumble."""
    rng = np.random.default_rng(14)
    secs = 20.0
    n = n_of(secs)
    rumble = circ_noise(n, rng, -6, 15, 90) * (1 + 0.25 * circ_lfo(n, rng, 0.15))
    hum = (tone(n, 120, 0.14) + tone(n, 240, 0.1) + tone(n, 360, 0.06) + tone(n, 480, 0.04)) * (1 + 0.3 * tone(n, 3 / secs))
    air = circ_noise(n, rng, -3, 60, 800) * 0.12
    return rumble + hum + air


def static():
    """Receiver noise on an empty channel: hiss that fades and swells, crackle, and a faint
    heterodyne whistle drifting."""
    rng = np.random.default_rng(15)
    secs = 8.0
    n = n_of(secs)
    hiss = circ_noise(n, rng, 0) * (1 + 0.3 * circ_lfo(n, rng, 1.5))
    crackle = np.zeros(n)
    for at in rng.integers(0, n, int(5 * secs)):
        m = n_of(rng.uniform(0.001, 0.004))
        circ_add(crackle, int(at), rng.standard_normal(m) * np.exp(-np.arange(m) / (m / 3)) * rng.uniform(1, 5))
    whistle = tone(n, whole(1100, secs), 0.04) * (0.5 + 0.5 * tone(n, 1 / secs))
    return hiss + crackle + whistle


def babble():
    """A voice buried in a radio channel: a band-limited glottal pulse with a falling phrase
    intonation, three moving formants per syllable, fricatives and stops between them, and pauses.
    It starts and ends in a pause, so it loops without a join."""
    rng = np.random.default_rng(16)
    secs = 6.0
    n = n_of(secs)
    t = t_of(n)
    # Syllable plan: (start, length, F1, F2, F3, consonant) with pauses between phrases.
    plan, at = [], 0.25
    while at < secs - 0.5:
        words = rng.integers(3, 7)
        for _ in range(words):
            length = rng.uniform(0.12, 0.24)
            if at + length > secs - 0.3:
                break
            vowel = [(730, 1090, 2440), (270, 2290, 3010), (530, 1840, 2480), (570, 840, 2410), (300, 870, 2240)][rng.integers(0, 5)]
            plan.append((at, length, *[v * rng.uniform(0.95, 1.08) for v in vowel], rng.choice(["s", "t", "", "", "f"])))
            at += length + rng.uniform(0.0, 0.05)
        at += rng.uniform(0.18, 0.4)
    f0 = np.full(n, 185.0)
    voiced = np.zeros(n)
    formants = np.zeros((n, 3))
    formants[:] = (500, 1500, 2500)
    noise_gate = np.zeros(n)
    for start, length, f1, f2, f3, cons in plan:
        a, b = n_of(start), n_of(start + length)
        u = np.linspace(0, 1, b - a)
        voiced[a:b] = np.sin(np.pi * u) ** 0.6
        formants[a:b] = (f1, f2, f3)
        f0[a:b] = 185 * (1.12 - 0.2 * (start % 1.6) / 1.6) * (1 + 0.04 * np.sin(np.pi * u))
        if cons:
            c = n_of(0.05 if cons != "t" else 0.012)
            s0 = max(0, a - c)
            noise_gate[s0:a] = np.linspace(0, 1, a - s0) if cons != "t" else 1.0
    formants = signal.sosfiltfilt(sos("lowpass", 30), formants, axis=0)
    f0 = signal.sosfiltfilt(sos("lowpass", 8), f0)
    phase = 2 * np.pi * np.cumsum(f0) / SR
    src = sum(np.sin(h * phase) / h ** 1.2 for h in range(1, 26)) * voiced
    out = np.zeros(n)
    # Time-varying formant resonators, one sample at a time (6 s of it takes a few seconds).
    bw = (80.0, 100.0, 140.0)
    for j in range(3):
        y1 = y2 = 0.0
        r = np.exp(-np.pi * bw[j] / SR)
        cos_w = np.cos(2 * np.pi * formants[:, j] / SR)
        col = np.empty(n)
        g = (1 - r) * (1.0, 0.6, 0.35)[j]
        for i in range(n):
            y = src[i] * g + 2 * r * cos_w[i] * y1 - r * r * y2
            y2, y1 = y1, y
            col[i] = y
        out += col
    fric = filt(rng.standard_normal(n), "bandpass", [3000, 7000]) * noise_gate * 0.4
    out = out / (np.std(out[voiced > 0.1]) + 1e-9) + fric
    edge = n_of(0.1)
    out[:edge] *= np.linspace(0, 1, edge)
    out[-edge:] *= np.linspace(1, 0, edge)
    return out


def tape():
    """A tape transport: hiss off the tape, the capstan's 6 Hz flutter, motor hum and rumble."""
    rng = np.random.default_rng(17)
    secs = 4.0
    n = n_of(secs)
    hiss = circ_noise(n, rng, -1, 2500, 14000) * (1 + 0.06 * tone(n, 6.0))
    motor_ = tone(n, 120, 0.08) + tone(n, whole(900, secs), 0.02) * (1 + 0.3 * tone(n, 6.0))
    rumble = circ_noise(n, rng, -6, 20, 80) * 0.25
    return hiss + motor_ + rumble


def torch():
    """An oxy-fuel cutting torch: a turbulent jet's roar (broad, peaking near 1-2 kHz) fluttering at
    10-25 Hz, with hiss above."""
    rng = np.random.default_rng(18)
    secs = 4.0
    n = n_of(secs)
    roar = circ_noise(n, rng, -2, 250, 6000, [(1400, 1.2, 5)])
    flutter = 1 + 0.25 * circ_noise(n, rng, 0, 10, 25)
    hiss = circ_noise(n, rng, 0, 6000, 12000) * 0.15
    low = circ_noise(n, rng, -6, 80, 200) * 0.2
    return roar * flutter + hiss + low


def eco():
    """The Eco (5 s, the same timing as before): a sub sweep from 90 to 28 Hz under a swelling wall
    of static and a metallic shimmer, cut to nothing at 4.1-4.3 s. The sweep carries harmonics, so
    laptops and the Deck hear it too (their speakers lose almost everything under 120 Hz)."""
    rng = np.random.default_rng(19)
    secs = 5.0
    n = n_of(secs)
    u = t_of(n) / secs

    def smooth(a, b, v):
        s = np.clip((v - a) / (b - a), 0, 1)
        return s * s * (3 - 2 * s)

    swell = smooth(0.0, 0.7, u) * (1 - smooth(0.82, 0.86, u))
    phase = 2 * np.pi * np.cumsum(90 + (28 - 90) * u) / SR
    sweep = sum(a * np.sin(h * phase) for h, a in ((1, 0.7), (2, 0.45), (3, 0.3), (4, 0.2), (5, 0.12)))
    wall = filt(rng.standard_normal(n), "bandpass", [200, 7000]) * (1 + 0.5 * np.sin(2 * np.pi * np.cumsum(30 + 30 * u) / SR))
    shimmer = sum(np.sin(2 * np.pi * f * t_of(n) + rng.uniform(0, 6)) for f in (1173, 1847, 2711, 3389)) * 0.06 * u
    return (sweep * swell + wall * 0.45 * swell ** 1.5 + shimmer * swell)


# ---------------------------------------------------------------- the catalogue

def build(only=()):
    os.makedirs(OUT, exist_ok=True)
    made = []

    def take(name, maker, takes, seed, spread=0.0):
        if only and name not in only:
            return
        rng = np.random.default_rng(seed)
        for k in range(takes):
            x = level(maker(rng), name, False, spread, rng)
            path = os.path.join(OUT, "%s_%d.wav" % (name, k + 1) if takes > 1 else "%s.wav" % name)
            write_wav(path, x)
            made.append(path)

    def loop(name, maker):
        if only and name not in only:
            return
        x = level(maker(), name, True)
        path = os.path.join(OUT, name + ".wav")
        write_wav(path, x, loop=True)
        made.append(path)

    take("click", click, 4, 101, 0.8)
    take("button", button, 4, 102, 0.8)
    take("relay", relay, 4, 103, 0.8)
    take("breaker", breaker, 3, 104, 0.5)
    take("thunk", thunk, 3, 105, 0.8)
    take("beep", lambda rng: beep(1046.5, 0.12), 1, 106)
    take("blip", lambda rng: beep(1568.0, 0.055), 1, 107)
    take("chair", chair, 3, 108, 1.0)
    take("page", page, 3, 109, 1.0)
    take("drawer", drawer, 2, 110, 0.5)
    take("door_creak", door_creak, 2, 111, 0.5)
    take("shelf_slide", shelf_slide, 1, 112)
    for i, surface in enumerate(("concrete", "wet", "puddle", "metal")):
        take("step_" + surface, lambda rng, s=surface: step(s, rng), 6, 120 + i, 1.5)
    take("drip", drip, 5, 130, 2.0)
    take("eco", lambda rng: eco(), 1, 131)
    loop("hum", lambda: diesel(np.random.default_rng(140), 0.0))
    loop("hum_load", lambda: diesel(np.random.default_rng(140), 1.0))
    loop("lift", lift)
    loop("motor", motor)
    loop("vent", vent)
    loop("drone", drone)
    loop("static", static)
    loop("babble", babble)
    loop("tape", tape)
    loop("torch", torch)
    for p in made:
        print("foundry:", os.path.relpath(p))


if __name__ == "__main__":
    build(set(sys.argv[1:]))
