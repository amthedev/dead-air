"""Smart noise removal for the narration (Allan, 19/10: "remover o ruído inteligentemente e mandar um
som pra anular o outro"). The room's own noise, recorded at calibration, is its fingerprint: for every
frequency, moment by moment, what matches it is taken out and the voice is left (spectral gating with
the room's profile: the recording's version of noise cancelling, since the room's hiss is random and a
plain inverted copy would not line up with it). A second, gentler pass takes what drifts (a fan
speeding up).

    uv run --with noisereduce --with soundfile python3 tools/voz/denoise.py <in.wav> <noise.wav> <out.wav>
"""
import sys

import noisereduce as nr
import numpy as np
import soundfile as sf

src, noise_path, dst = sys.argv[1], sys.argv[2], sys.argv[3]
voice, sr = sf.read(src, dtype="float32")
if voice.ndim > 1:
    voice = voice.mean(axis=1)
noise, nsr = sf.read(noise_path, dtype="float32")
if noise.ndim > 1:
    noise = noise.mean(axis=1)
# 1) the room's fingerprint subtracted (stationary: the calibration's profile)
clean = nr.reduce_noise(y=voice, sr=sr, y_noise=noise, stationary=True, prop_decrease=0.95,
                        n_std_thresh_stationary=1.3, freq_mask_smooth_hz=300, time_mask_smooth_ms=60)
# 2) what changes over time (non-stationary), lightly, so the voice keeps its breath
clean = nr.reduce_noise(y=clean, sr=sr, stationary=False, prop_decrease=0.55, time_constant_s=1.5)
peak = float(np.max(np.abs(clean))) or 1.0
sf.write(dst, clean / max(peak, 1.0), sr, subtype="PCM_16")
