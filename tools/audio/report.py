"""Measures sound files, because the AI cannot hear them (docs/PONTOS_CEGOS.md §2).

For every WAV given (files or folders), one line with:
  dur      length in seconds
  peak     sample peak, dBFS                 (rule: below -1)
  tpeak    true peak (4x oversampled), dBTP
  lufs     integrated loudness, ITU-R BS.1770 with gating (sounds of 0.4 s or more)
  loud50   loudest 50 ms, K-weighted (LUFS scale): how loud a short sound hits
  dc       DC offset, % of full scale        (rule: below 0.5)
  seam     loop files (smpl chunk): the jump where the loop wraps, as a multiple of the sound's
           own typical step (99th percentile of |difference|)   (rule: at most 1)
  low      share of energy below 120 Hz: what a laptop or Steam Deck speaker loses
  cent     spectral centroid in Hz (brightness)
With --rt60 it also prints the reverberation time of an impulse capture (Schroeder T20, x3).
With --png=<folder> it writes a spectrogram (log frequency, 40 Hz-16 kHz) per file, to look at.
With --json=<file> it writes everything as JSON.

Usage: uv run --with numpy --with scipy --with pillow python3 tools/audio/report.py <wav|folder>...
       [--png=dev/out/audio/png] [--json=dev/out/audio/report.json] [--rt60]
"""
import glob
import json
import os
import struct
import sys

import numpy as np
from scipy import signal


def read_wav(path):
    """Samples as float (frames x channels), the rate, and the smpl loop (start, end) or None."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:4] != b"RIFF" or data[8:12] != b"WAVE":
        raise ValueError("not a WAV file")
    pos, fmt, frames, loop = 12, None, None, None
    while pos + 8 <= len(data):
        cid, size = data[pos:pos + 4], struct.unpack("<I", data[pos + 4:pos + 8])[0]
        body = data[pos + 8:pos + 8 + size]
        if cid == b"fmt ":
            code, channels, rate = struct.unpack("<HHI", body[:8])
            bits = struct.unpack("<H", body[14:16])[0]
            fmt = (code, channels, rate, bits)
        elif cid == b"data":
            frames = body
        elif cid == b"smpl" and len(body) >= 36 + 24:
            if struct.unpack("<I", body[28:32])[0] > 0:
                start, end = struct.unpack("<II", body[36 + 8:36 + 16])
                loop = (start, end)
        pos += 8 + size + (size & 1)
    code, channels, rate, bits = fmt
    if code == 1 and bits == 16:
        x = np.frombuffer(frames, dtype="<i2").astype(np.float64) / 32768.0
    elif code == 1 and bits == 8:
        x = (np.frombuffer(frames, dtype=np.uint8).astype(np.float64) - 128.0) / 128.0
    elif code == 3 and bits == 32:
        x = np.frombuffer(frames, dtype="<f4").astype(np.float64)
    elif code == 1 and bits == 24:
        b = np.frombuffer(frames, dtype=np.uint8).reshape(-1, 3)
        v = (b[:, 0].astype(np.int32) | (b[:, 1].astype(np.int32) << 8) | (b[:, 2].astype(np.int32) << 16))
        v = np.where(v & 0x800000, v - 0x1000000, v)
        x = v.astype(np.float64) / 8388608.0
    else:
        raise ValueError("unsupported WAV format %s" % (fmt,))
    return x.reshape(-1, channels), rate, loop


def _biquad_high_shelf(gain_db, q, fc, rate):
    a = 10 ** (gain_db / 40.0)
    w0 = 2 * np.pi * fc / rate
    alpha = np.sin(w0) / (2 * q)
    c, sa = np.cos(w0), 2 * np.sqrt(a) * alpha
    b = [a * ((a + 1) + (a - 1) * c + sa), -2 * a * ((a - 1) + (a + 1) * c), a * ((a + 1) + (a - 1) * c - sa)]
    den = [(a + 1) - (a - 1) * c + sa, 2 * ((a - 1) - (a + 1) * c), (a + 1) - (a - 1) * c - sa]
    return np.array(b) / den[0], np.array(den) / den[0]


def _biquad_high_pass(q, fc, rate):
    w0 = 2 * np.pi * fc / rate
    alpha = np.sin(w0) / (2 * q)
    c = np.cos(w0)
    b = [(1 + c) / 2, -(1 + c), (1 + c) / 2]
    den = [1 + alpha, -2 * c, 1 - alpha]
    return np.array(b) / den[0], np.array(den) / den[0]


def k_weight(x, rate):
    """BS.1770 K-weighting (the shelf and the high-pass, as pyloudnorm builds them for any rate)."""
    b1, a1 = _biquad_high_shelf(4.0, 1 / np.sqrt(2), 1500.0, rate)
    b2, a2 = _biquad_high_pass(0.5, 38.0, rate)
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x, axis=0), axis=0)


def _block_loudness(y, rate, block_s, step_s):
    n, hop = int(block_s * rate), int(step_s * rate)
    if len(y) < n:
        return np.array([])
    starts = range(0, len(y) - n + 1, hop)
    ms = np.array([[np.mean(y[s:s + n, ch] ** 2) for ch in range(y.shape[1])] for s in starts])
    return -0.691 + 10 * np.log10(np.sum(ms, axis=1) + 1e-20)


def integrated_lufs(x, rate):
    y = k_weight(x, rate)
    blocks = _block_loudness(y, rate, 0.4, 0.1)
    if blocks.size == 0:
        return None
    n, hop = int(0.4 * rate), int(0.1 * rate)
    gated = blocks > -70.0
    if not gated.any():
        return -70.0
    ms_all = []
    for i, s in enumerate(range(0, len(y) - n + 1, hop)):
        ms_all.append(np.sum(np.mean(y[s:s + n] ** 2, axis=0)))
    ms_all = np.array(ms_all)
    rel = -0.691 + 10 * np.log10(np.mean(ms_all[gated])) - 10.0
    keep = gated & (blocks > rel)
    return float(-0.691 + 10 * np.log10(np.mean(ms_all[keep]) + 1e-20))


def loudest(x, rate, window_s=0.05):
    y = k_weight(x, rate)
    blocks = _block_loudness(y, rate, window_s, window_s / 4)
    if blocks.size == 0:
        blocks = _block_loudness(np.pad(y, ((0, int(window_s * rate)), (0, 0))), rate, window_s, window_s / 4)
    return float(np.max(blocks))


def true_peak(x):
    up = signal.resample_poly(x, 4, 1, axis=0)
    return 20 * np.log10(np.max(np.abs(up)) + 1e-12)


def seam(mono, loop):
    """The jump where the loop wraps, against the sound's own 99th-percentile step."""
    start, end = loop
    end = min(end, len(mono))
    if end - start < 4:
        return None
    body = mono[start:end]
    typical = np.percentile(np.abs(np.diff(body)), 99) + 1e-9
    return float(abs(body[0] - body[-1]) / typical)


RT60_BAND = (355.0, 1414.0)   # the 500 Hz and 1 kHz octaves, where Sabine's absorption figures are


def rt60(mono, rate):
    """Reverberation time in the 500 Hz-1 kHz octaves (Schroeder T20 x3): a room's decay depends on
    pitch, and the absorption figures (and tools/audio/reverb_fit.py) are for that band."""
    onset = int(np.argmax(np.abs(mono) > 0.5 * np.max(np.abs(mono))))
    band = signal.sosfilt(signal.butter(4, RT60_BAND, "bandpass", fs=rate, output="sos"), mono)
    e = band[onset:] ** 2
    sch = np.cumsum(e[::-1])[::-1]
    db = 10 * np.log10(sch / sch[0] + 1e-30)
    if db.min() > -25:
        return None
    i5, i25 = np.argmax(db <= -5), np.argmax(db <= -25)
    return (i25 - i5) / rate * 3.0


def spectrogram_png(mono, rate, path, title=""):
    from PIL import Image, ImageDraw
    nfft = 2048 if len(mono) > rate else 512   # short sounds: finer in time
    hop = nfft // 8
    mono = np.pad(mono, (0, max(0, nfft - len(mono))))
    f, t, z = signal.stft(mono, rate, nperseg=nfft, noverlap=nfft - hop, boundary=None)
    mag = 20 * np.log10(np.abs(z) + 1e-9)
    mag -= mag.max()
    h, w = 300, 800
    rows = np.geomspace(40, min(16000, rate / 2 - 1), h)[::-1]
    idx = np.clip(np.searchsorted(f, rows), 0, len(f) - 1)
    cols = np.linspace(0, z.shape[1] - 1, w).astype(int)
    img = np.clip((mag[idx][:, cols] + 80) / 80, 0, 1)
    rgb = np.stack([img ** 0.6, img ** 1.2, img ** 3.0 * 0.6 + 0.15 * img], axis=-1)
    wave_h = 80
    canvas = Image.new("RGB", (w, h + wave_h + 18), (12, 12, 14))
    canvas.paste(Image.fromarray((rgb * 255).astype(np.uint8)), (0, wave_h + 18))
    d = ImageDraw.Draw(canvas)
    seg = np.array_split(mono, w)
    for i, s in enumerate(seg):
        a = float(np.max(np.abs(s))) if len(s) else 0.0
        d.line([(i, wave_h / 2 + 18 - a * wave_h / 2), (i, wave_h / 2 + 18 + a * wave_h / 2)], fill=(120, 200, 140))
    for hz in (100, 120, 1000, 3400, 10000):
        if hz < rows[0]:
            y = wave_h + 18 + int(np.argmin(np.abs(rows - hz)))
            d.line([(0, y), (12, y)], fill=(255, 255, 255))
            d.text((14, y - 6), "%g Hz" % hz if hz < 1000 else "%g kHz" % (hz / 1000), fill=(220, 220, 220))
    d.text((4, 2), "%s  %.2f s" % (title, len(mono) / rate), fill=(230, 230, 230))
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    canvas.save(path)


def measure(path, want_rt60=False):
    x, rate, loop = read_wav(path)
    mono = x.mean(axis=1)
    # No window: a window over the whole file would weigh a sound's attack (at its start) near zero.
    spec = np.abs(np.fft.rfft(mono)) ** 2 if len(mono) > 16 else np.zeros(2)
    freqs = np.fft.rfftfreq(len(mono), 1 / rate) if len(mono) > 16 else np.zeros(2)
    total = spec.sum() + 1e-20
    r = {
        "file": path, "rate": rate, "channels": x.shape[1], "dur": len(x) / rate,
        "peak": 20 * np.log10(np.max(np.abs(x)) + 1e-12), "tpeak": true_peak(x),
        "lufs": integrated_lufs(x, rate), "loud50": loudest(x, rate),
        "dc": float(abs(np.mean(mono)) * 100), "low": float(spec[freqs < 120].sum() / total),
        "cent": float((spec * freqs).sum() / total), "loop": loop,
        "seam": seam(mono, loop) if loop else None, "clipped": int(np.sum(np.abs(x) >= 0.999)),
    }
    if want_rt60:
        r["rt60"] = rt60(mono, rate)
    return r


def main():
    paths, png, out_json, want_rt60 = [], None, None, False
    for a in sys.argv[1:]:
        if a.startswith("--png="):
            png = a[6:]
        elif a.startswith("--json="):
            out_json = a[7:]
        elif a == "--rt60":
            want_rt60 = True
        elif os.path.isdir(a):
            paths += sorted(glob.glob(os.path.join(a, "*.wav")))
        else:
            paths.append(a)
    rows = []
    print("%-28s %6s %6s %6s %7s %7s %5s %6s %5s %6s%s" % (
        "file", "dur", "peak", "tpeak", "lufs", "loud50", "dc%", "seam", "low", "cent", "  rt60" if want_rt60 else ""))
    for p in paths:
        try:
            r = measure(p, want_rt60)
        except Exception as e:  # noqa: BLE001 - one bad file should not hide the others
            print("%-28s error: %s" % (os.path.basename(p), e))
            continue
        rows.append(r)
        print("%-28s %6.2f %6.1f %6.1f %7s %7.1f %5.2f %6s %5.2f %6.0f%s" % (
            os.path.basename(p)[:28], r["dur"], r["peak"], r["tpeak"],
            "%.1f" % r["lufs"] if r["lufs"] is not None else "-", r["loud50"], r["dc"],
            "%.2f" % r["seam"] if r["seam"] is not None else "-", r["low"], r["cent"],
            ("  %.2f" % r["rt60"] if r.get("rt60") else "  -") if want_rt60 else ""))
        if png:
            x, rate, _ = read_wav(p)
            spectrogram_png(x.mean(axis=1), rate, os.path.join(png, os.path.basename(p)[:-4] + ".png"), os.path.basename(p))
    if out_json:
        os.makedirs(os.path.dirname(out_json) or ".", exist_ok=True)
        with open(out_json, "w") as f:
            json.dump(rows, f, indent=1)


if __name__ == "__main__":
    main()
