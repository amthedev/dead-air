"""The social cut's jump-scare sound: a screech (detuned saws sliding up, a fast warble, torn by a
hard clip) over band-passed noise and a sub thump, in 10 ms, then falling away over a second.
    uv run --with numpy --with soundfile python3 tools/social/make_scream.py tools/social/sfx/scream.wav
"""
import sys

import numpy as np
import soundfile as sf

SR = 48000
t = np.arange(int(SR * 1.6)) / SR
env = np.minimum(t / 0.01, 1.0) * np.exp(-t * 2.6)
rng = np.random.default_rng(7)
out = np.zeros_like(t)
for base, det in [(620, 0.0), (655, 0.3), (930, 0.7), (1240, 1.1), (470, 1.9)]:
    f = base * (1 + 0.35 * np.minimum(t / 0.25, 1.0)) * (1 + 0.04 * np.sin(2 * np.pi * 23 * t + det))
    ph = 2 * np.pi * np.cumsum(f) / SR
    out += 2 * ((ph / (2 * np.pi)) % 1.0) - 1   # (saw)
noise = rng.standard_normal(len(t))
spec = np.fft.rfft(noise)
fr = np.fft.rfftfreq(len(t), 1 / SR)
spec *= np.exp(-((fr - 2600) / 1400) ** 2)
noise = np.fft.irfft(spec, len(t))
noise /= np.max(np.abs(noise))
scream = np.tanh(2.8 * (out / 5 + 0.8 * noise)) * env
thump = np.sin(2 * np.pi * (52 - 20 * t) * t) * np.exp(-t * 5.0) * np.minimum(t / 0.004, 1.0)
mix = 0.75 * scream + 0.9 * thump
mix /= np.max(np.abs(mix)) * 1.02
sf.write(sys.argv[1], np.stack([mix, np.roll(mix, 37)], axis=1), SR, subtype="PCM_16")
