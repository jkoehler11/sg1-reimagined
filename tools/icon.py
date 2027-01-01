#!/usr/bin/env python3
"""The game's own icon: a gate of stone and bronze, its seven lights on, and the water of light standing in it. Drawn from nothing.

    .venv/bin/python tools/icon.py                         # prototype/icon.png (256) and prototype/icon.ico (16 to 256)

project.godot names the .png, which the window, the task bar and the AppImage show; tools/release.py puts the .ico into the program for Windows.
Small sizes are drawn for themselves, with fewer and thicker parts: a large picture made small would be a grey ring.
"""
import io
import os
import struct

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIZES = [16, 24, 32, 48, 64, 128, 256]


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(n, cells, seed):
    """Smooth spots, 0 to 1."""
    r = np.random.default_rng(seed).random((cells + 1, cells + 1)).astype(np.float32)
    return np.asarray(Image.fromarray(r).resize((n, n), Image.BICUBIC))


def draw(size):
    many = max(1024 // size, 4)                            # so many points across for each point of the icon
    n = size * many
    y, x = np.meshgrid((np.arange(n) + 0.5) / n * 2 - 1, (np.arange(n) + 0.5) / n * 2 - 1, indexing="ij")
    r, a = np.hypot(x, y), np.arctan2(x, -y)               # a: from the top, as a clock goes
    dot = 2.0 / n
    small = size < 48
    outer, inner = 0.965, 0.60 if small else 0.635
    inside = lambda lo, hi: np.clip((r - lo) / dot + 0.5, 0, 1) * np.clip((hi - r) / dot + 0.5, 0, 1)      # noqa: E731
    light = np.clip(0.62 - 0.42 * y - 0.30 * x, 0, 1.4)      # from above, on the left
    c, alpha = np.zeros((n, n, 3)), np.zeros((n, n))

    def lay(colour, much):
        nonlocal c, alpha
        c = c * (1 - much[..., None]) + np.asarray(colour) * much[..., None]
        alpha = alpha + (1 - alpha) * much

    # the water of light: bright in its middle, with rings that run outwards
    waves = 0.5 + 0.5 * np.sin(r * (15 if small else 34) + 1.7 * noise(n, 5, 3) * 3 + 0.6 * np.sin(3 * a + 1))
    flecks = noise(n, 9, 5) * noise(n, 21, 6)
    glow = np.exp(-(r / 0.36) ** 2)
    pool = np.stack([0.02 + 0.55 * glow + 0.12 * waves * (1 - glow) + 0.5 * flecks ** 2, 0.16 + 0.66 * glow + 0.24 * waves * (1 - glow) + 0.6 * flecks ** 2, 0.42 + 0.56 * glow + 0.26 * waves * (1 - glow) + 0.5 * flecks ** 2], -1)
    lay(pool * (1.05 - 0.35 * soft(0.35, inner, r))[..., None], inside(-1, inner + 0.02))
    # the ring: a rounded band, a groove, and the inner band with its fields
    band = lambda lo, hi: np.sqrt(np.clip(1 - ((r - (lo + hi) / 2) / ((hi - lo) / 2)) ** 2, 0, 1))      # noqa: E731
    stone = 0.82 + 0.36 * noise(n, 40, 8) * (0 if small else 1) + 0.18 * (1 if small else 0)
    metal = lambda lo, hi, base: (np.asarray(base) * ((0.28 + 0.95 * light * (0.35 + 0.65 * band(lo, hi))) * stone)[..., None])      # noqa: E731
    lay((0.02, 0.025, 0.035), inside(inner, outer))
    lay(metal(inner + 0.015, outer, (0.46, 0.50, 0.57)), inside(inner + 0.015, outer - 0.012))
    if not small:
        lo, hi = inner + 0.045, inner + 0.155
        lay(metal(lo, hi, (0.27, 0.30, 0.36)), inside(lo, hi))
        marks = 39                                         # as many fields as a gate has signs
        edge = np.abs((a / (2 * np.pi) * marks) % 1 - 0.5) * 2 * np.pi * r / marks
        lay((0.05, 0.06, 0.08), inside(lo, hi) * np.clip((0.0085 - edge) / dot + 0.5, 0, 1))
        for q in (lo, hi):
            lay((0.04, 0.045, 0.06), inside(q - 0.006, q + 0.006))
    # seven lights in bronze
    for k in range(7):
        t = 2 * np.pi * k / 7
        u = x * np.cos(t) + y * np.sin(t)                  # beside the light
        v = x * np.sin(t) - y * np.cos(t)                  # outwards
        wide = 0.155 if small else 0.112
        def wedge(lo, hi, w0, w1):                         # noqa: E306
            w = w0 + (w1 - w0) * np.clip((v - lo) / (hi - lo), 0, 1)
            return np.clip((w - np.abs(u)) / dot + 0.5, 0, 1) * np.clip((v - lo) / dot + 0.5, 0, 1) * np.clip((hi - v) / dot + 0.5, 0, 1)
        if not small:
            lay((0.03, 0.03, 0.04), wedge(0.735, 0.995, wide * 0.62 + 0.012, wide + 0.016))
            lay(np.array((0.55, 0.40, 0.22)) * (0.35 + 0.85 * light)[..., None], wedge(0.748, 0.985, wide * 0.62, wide))
        lo, hi = (0.70, 1.0) if small else (0.782, 0.955)
        w0, w1 = (wide * 0.42, wide) if small else (0.022, 0.075)
        heart = np.exp(-(u / (w1 * 0.7)) ** 2)
        lay(np.stack([1.0 * heart + 0.95 * (1 - heart), 0.62 * heart + 0.24 * (1 - heart), 0.22 * heart + 0.03 * (1 - heart)], -1), wedge(lo, hi, w0, w1))
        halo = np.exp(-((u / 0.085) ** 2 + ((v - 0.87) / 0.12) ** 2)) * 0.30
        c = c + halo[..., None] * np.array((1.0, 0.42, 0.10)) * (alpha > 0)[..., None]
    # the water shines on the inner edge of the ring
    c = c + (np.exp(-np.clip(r - inner, 0, 1) / 0.035) * (r > inner) * 0.40)[..., None] * np.array((0.25, 0.62, 1.0))
    picture = np.dstack([np.clip(c, 0, 1) * alpha[..., None], alpha]).reshape(size, many, size, many, 4).mean((1, 3))      # made small with its edge already paid for
    picture[..., :3] /= np.maximum(picture[..., 3:], 1e-6)
    return Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")


if __name__ == "__main__":
    pictures = [draw(s) for s in SIZES]
    pictures[-1].save(os.path.join(HERE, "prototype/icon.png"), optimize=True)
    data = []
    for p in pictures:
        b = io.BytesIO()
        p.save(b, "PNG", optimize=True)
        data.append(b.getvalue())
    at = 6 + 16 * len(data)
    head = struct.pack("<HHH", 0, 1, len(data))
    for s, d in zip(SIZES, data):
        head += struct.pack("<BBBBHHII", s % 256, s % 256, 0, 0, 1, 32, len(d), at)
        at += len(d)
    with open(os.path.join(HERE, "prototype/icon.ico"), "wb") as f:
        f.write(head + b"".join(data))
    print("icon.png and icon.ico: %s, %d KB" % (SIZES, at // 1024))
