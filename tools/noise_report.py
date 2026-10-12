"""Measures visual noise in frames dumped by dev/noise_audit.tscn.

For every <tag>__<view>__NN.png set:
  flicker  mean per-pixel standard deviation of luma across the frames (0-255), and the share of
           pixels above 3 (what visibly crawls or flickers on a still image);
  grain    mean |luma - blurred luma| over flat areas (fine noise on surfaces that should be smooth).
Writes a heatmap per set (<tag>__<view>__heat.png: flicker in red, grain in green) and prints a
table. Usage: uv run --with numpy --with pillow python3 tools/noise_report.py dev/out/noise [tag...]
"""
import glob
import os
import re
import sys

import numpy as np
from PIL import Image, ImageFilter


def luma(img):
    a = np.asarray(img.convert("RGB"), dtype=np.float32)
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]


def main():
    folder = sys.argv[1]
    tags = set(sys.argv[2:])
    sets = {}
    for f in sorted(glob.glob(os.path.join(folder, "*__*__[0-9][0-9].png"))):
        m = re.match(r"(.+)__(.+)__\d\d\.png", os.path.basename(f))
        if m and (not tags or m.group(1) in tags):
            sets.setdefault((m.group(1), m.group(2)), []).append(f)
    print(f"{'tag':<14} {'view':<14} {'flicker':>8} {'>3 (%)':>8} {'grain':>7} {'motion':>7}")
    for (tag, view), files in sorted(sets.items(), key=lambda kv: (kv[0][1], kv[0][0])):
        imgs = [Image.open(f) for f in files]
        stack = np.stack([luma(i) for i in imgs])
        std = stack.std(axis=0)
        grains = []
        for img, l in zip(imgs, stack):
            blur = luma(img.filter(ImageFilter.GaussianBlur(1.5)))
            smooth = luma(img.filter(ImageFilter.GaussianBlur(4)))
            gy, gx = np.gradient(smooth)
            flat = np.hypot(gx, gy) < 1.0
            grains.append(float(np.abs(l - blur)[flat].mean()) if flat.any() else 0.0)
        heat = np.zeros(std.shape + (3,), dtype=np.uint8)
        heat[..., 0] = np.clip(std * 40, 0, 255)
        g = np.abs(stack[0] - luma(imgs[0].filter(ImageFilter.GaussianBlur(1.5))))
        heat[..., 1] = np.clip(g * 25, 0, 255)
        base = np.clip(stack[0] * 0.35, 0, 255).astype(np.uint8)
        heat[..., 2] = base
        Image.fromarray(heat).save(os.path.join(folder, f"{tag}__{view}__heat.png"))
        # Motion shimmer (frames taken while panning): how much consecutive frames change where
        # the picture has fine detail, after removing the shift of the whole image (a smooth pan
        # moves everything by the same few pixels; shimmer is what changes beyond that).
        motion = []
        for a, b in zip(stack[:-1], stack[1:]):
            best = None
            for dx in range(-6, 7):
                d = np.abs(np.roll(a, dx, axis=1)[:, 8:-8] - b[:, 8:-8])
                m = float(d.mean())
                best = m if best is None or m < best else best
            motion.append(best)
        print(f"{tag:<14} {view:<14} {std.mean():8.2f} {100 * (std > 3).mean():8.2f} {np.mean(grains):7.2f} {np.mean(motion):7.2f}")


if __name__ == "__main__":
    main()
