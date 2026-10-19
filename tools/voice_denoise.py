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


args = sys.argv[1:]
for src, dst in zip(args[0::2], args[1::2]):
    x, sr = sf.read(src, always_2d=False)
    if x.ndim > 1:
        x = x.mean(axis=1)
    if voice_over_room(x, sr) < NO_VOICE:
        print("NO_VOICE", src)
        continue
    y = nr.reduce_noise(y=x, sr=sr, stationary=True, prop_decrease=0.75, n_std_thresh_stationary=2.0)
    sf.write(dst, y, sr, subtype="PCM_24")
    print("OK", dst)
