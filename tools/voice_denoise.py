"""Adaptive noise reduction for the dubbing takes (tools/import_server_voices.py runs it through uv:
uv run --with noisereduce --with soundfile --with numpy python3 tools/voice_denoise.py <in.wav> <out.wav> ...).

Stationary spectral gating, the room's noise profile measured on each take itself, gentle (75 %,
2 deviations: at 90 %/1.5 it thinned the voice of the quiet takes along with the hiss). Pairs of
paths; a take with no voice over its room (under NO_VOICE dB between its quietest and loudest
fifth of a second) is reported as such and not written."""
import sys
import numpy as np
import noisereduce as nr
import soundfile as sf

NO_VOICE = 6.0


def voice_over_room(x: np.ndarray, sr: int) -> float:
    w = int(sr * 0.2)
    if len(x) < w * 3:
        return 99.0
    rms = np.array([np.sqrt(np.mean(x[i:i + w] ** 2)) + 1e-9 for i in range(0, len(x) - w, w)])
    db = 20 * np.log10(np.sort(rms))
    return float(db[-1] - db[len(db) // 10])


def voice_span(x: np.ndarray, sr: int) -> tuple:
    """Where the voice is (start, end samples): the first and last sustained stretch (120 ms and more)
    15 dB over the room. The clicks of a mouse or a key that start and stop a recording (Allan, 20/10:
    "no final ficava o som do mouse dele") are a few ms long: they never count as voice, and the cut
    falls before any of them that comes after the last word (or before the first)."""
    w = max(1, int(sr * 0.01))
    db = 20 * np.log10(np.array([np.sqrt(np.mean(x[i:i + w] ** 2)) + 1e-9 for i in range(0, len(x) - w, w)]))
    if len(db) < 20:
        return 0, len(x)
    loud = db > np.percentile(db, 10) + 15
    runs, s0 = [], None
    for i, v in enumerate(list(loud) + [False]):
        if v and s0 is None:
            s0 = i
        if not v and s0 is not None:
            runs.append((s0, i))
            s0 = None
    voiced = [r for r in runs if r[1] - r[0] >= 12]
    if not voiced:
        return 0, len(x)
    first, last = voiced[0][0], voiced[-1][1]
    end = last + 15                                        # 150 ms of the word's tail and breath
    for a, b in runs:
        if a >= last + 3 and b - a < 6 and a < end:        # a click before that: cut just before it
            end = a - 1
    start = first - 8                                      # 80 ms before the first word
    for a, b in runs:
        if b <= first - 3 and b - a < 6 and b > start:     # a click (the record key) just before it
            start = b + 1
    return max(0, start * w), min(len(x), end * w)


args = sys.argv[1:]
for src, dst in zip(args[0::2], args[1::2]):
    x, sr = sf.read(src, always_2d=False)
    if x.ndim > 1:
        x = x.mean(axis=1)
    if voice_over_room(x, sr) < NO_VOICE:
        print("NO_VOICE", src)
        continue
    y = nr.reduce_noise(y=x, sr=sr, stationary=True, prop_decrease=0.75, n_std_thresh_stationary=2.0)
    a, b = voice_span(x, sr)   # (measured on the take as it came: the clicks are cut off with the room)
    sf.write(dst, y[a:b], sr, subtype="PCM_24")
    print("OK", dst)
