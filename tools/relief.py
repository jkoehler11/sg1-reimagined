#!/usr/bin/env python3
"""How deep the joints and carvings of painted walls are: content/hd/NAME_c.png -> content/hd/NAME_h.png, white is the face of the stone.

    .venv/bin/python tools/relief.py [FOLDER]

The original painted its joints dark, or green with moss. In the red of the picture both are dark, and what is darker than its surroundings lies deeper.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image

import room

HD = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content/hd")
WALLS = ["M02_rockwall_", "M02_wall_01", "M02_wall_mine_0", "M02_step", "M13b_crystalwalls_flat", "concrete_tile", "M05_concrete_floor", "M17_concrete_base_0"]
MOSSY = ["M02_wall_mine_06", "M02_rockwall_design"]            # what is green there grows on the stone, and is no hole
PLAIN = ["M02_rockwall_09", "M02_wall_mine_02"]            # nothing but grain


def soft(a, r):
    """Gaussian of r pixels; the picture goes on at its other side."""
    fy, fx = np.fft.fftfreq(a.shape[0])[:, None], np.fft.rfftfreq(a.shape[1])[None]
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (np.pi * r) ** 2 * (fx ** 2 + fy ** 2)), a.shape)


def relief(name, hd=HD):
    p = Image.open(os.path.join(hd, name + "_c.png")).convert("RGB")
    k = 512 / max(p.size)
    p = p.resize((max(int(p.width * k), 8), max(int(p.height * k), 8)), Image.LANCZOS)
    c = np.asarray(p, float) / 255
    red = c[..., 0] * 0.8 + c[..., 2] * 0.2
    fine = soft(red, 1.6)
    around = soft(red, 34)
    stone = np.maximum(around, np.percentile(red, 55) * 0.75)
    face = np.clip((fine / np.maximum(stone, 1e-3) - 0.42) / 0.42, 0, 1)
    face = face * face * (3 - 2 * face)
    grain = np.clip(0.5 + (soft(red, 1.0) - soft(red, 9)) / np.maximum(stone, 1e-3) * 1.1, 0, 1)
    if any(k in name for k in MOSSY):
        green = soft(np.clip((c[..., 1] / np.maximum(c[..., 0], 0.02) - 1.12) * 5, 0, 1), 2.0)
        face = np.maximum(face, green * 0.85)
    h = soft(face, 1.1) * (0.74 + 0.26 * grain)
    h = np.clip((h - h.min()) / max(np.percentile(h, 97) - h.min(), 1e-3), 0, 1)
    out = os.path.join(hd, name + "_h.png")
    Image.fromarray((h * 255).astype(np.uint8)).save(out + ".part", "PNG")
    os.replace(out + ".part", out)                         # the game may be reading, and in a copy of the project it may be a link
    return "%s: %d%% lies deep" % (name, (h < 0.4).mean() * 100)


if __name__ == "__main__":
    if len(sys.argv) > 1:                                  # another folder, for tools/build.py
        HD = os.path.abspath(sys.argv[1])
    names = sorted(f[:-6] for f in os.listdir(HD) if f.endswith("_c.png") and any(w.lower() in f.lower() for w in WALLS) and not any(w.lower() in f.lower() for w in PLAIN) and "spec" not in f.lower())
    with ProcessPoolExecutor(room.workers(6, 0.4)) as pool:
        for line in pool.map(relief, names, [HD] * len(names)):
            print(line)
