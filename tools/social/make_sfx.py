"""The punch line's sounds for the social cut: a hard punch (a slap of noise on a low thump), a body
dropping on concrete (a dull, short thump with a little rattle), and a cartoon "boing" (a sine
wobbling as it falls) for the potato on the floor.
    uv run --with numpy --with soundfile python3 tools/social/make_sfx.py tools/social/sfx
"""
import os
import sys

import numpy as np
import soundfile as sf

SR = 48000
rng = np.random.default_rng(3)


def save(name, x):
    x = x / (np.max(np.abs(x)) * 1.05)
    sf.write(os.path.join(sys.argv[1], name), np.stack([x, x], axis=1), SR, subtype="PCM_16")


def t_(sec):
    return np.arange(int(SR * sec)) / SR


def band(x, lo, hi):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    s[(f < lo) | (f > hi)] = 0
    return np.fft.irfft(s, len(x))


t = t_(0.5)   # the punch
slap = band(rng.standard_normal(len(t)), 900, 7000) * np.exp(-t * 55)
thump = np.sin(2 * np.pi * (95 - 50 * t) * t) * np.exp(-t * 14)
save("punch.wav", np.tanh(3 * (0.9 * slap / np.max(np.abs(slap)) + 1.0 * thump)))

t = t_(0.7)   # the body on the floor
body = np.sin(2 * np.pi * (70 - 25 * t) * t) * np.exp(-t * 9)
rattle = band(rng.standard_normal(len(t)), 200, 1800) * np.exp(-t * 20) * 0.35
save("thud.wav", np.tanh(2 * (body + rattle / np.max(np.abs(rattle)) * 0.4)))

t = t_(0.9)   # boing
f = (420 - 220 * t) * (1 + 0.18 * np.sin(2 * np.pi * 14 * t))
boing = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 3.2) * np.minimum(t / 0.005, 1)
save("boing.wav", boing)
