#!/usr/bin/env python3
"""The base's plate, grating, stripes and rivets, drawn anew: content/hd/NAME_c.png and NAME_n.png.

    .venv/bin/python tools/metal.py [--from content/hd] [--out content/hd]

Enlarging makes knitting of a tread plate and squiggles of rivets, because the original has two or three points for each. Where everything lies is
counted on the original; colour and dirt come from the enlarged picture. Run it once after enhance.py: it wants the pictures enhance.py makes.
"""
import argparse
import os

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "M17_18coreTex.utx."


def soft(a, r):
    """Blurred, and what leaves on one side comes in on the other."""
    p = min(int(r * 3) + 2, min(a.shape[:2]))
    b = np.pad(a, [(p, p), (p, p)] + [(0, 0)] * (a.ndim - 2), "wrap").astype(np.float32)
    k = np.exp(-0.5 * (np.arange(-p, p + 1) / r) ** 2)
    k /= k.sum()
    n = b.shape
    for ax in (0, 1):
        f = np.fft.rfft(k, n[ax])
        shape = [1] * b.ndim
        shape[ax] = -1
        b = np.roll(np.fft.irfft(np.fft.rfft(b, axis=ax) * f.reshape(shape), n[ax], axis=ax), -p, ax)
    return b[p:-p, p:-p].astype(np.float32)


def larger(a, w, h):
    return np.stack([np.asarray(Image.fromarray(a[:, :, i].astype(np.float32)).resize((w, h), Image.BICUBIC)) for i in range(a.shape[2])], 2)


def noise(w, h, seed, sizes):
    r = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    for s, share in sizes:
        n = soft(r.standard_normal((h, w)).astype(np.float32), s)
        out += n / n.std() * share
    return out


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bumps(height, smooth):
    """Height in points of the picture; smooth is 0 to 1."""
    x = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) / 2
    y = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) / 2
    l = np.sqrt(x * x + y * y + 1)
    return np.dstack([x / l * 127.5 + 127.5, y / l * 127.5 + 127.5, 127.5 / l + 127.5, np.clip(smooth, 0.05, 0.85) * 255])


def plate(old):
    """Tread plate: raised bars, one to a cell, every other one turned. The original has 28 cells across."""
    s, n = 2048, 28
    base = larger(soft(old, 24), s, s)
    y, x = np.mgrid[0:s, 0:s].astype(np.float32) * n / s
    i, j = np.floor(x), np.floor(y)
    u, v = x - i - 0.5, y - j - 0.5
    turn = np.where((i + j) % 2 == 0, 1.0, -1.0)
    along, across = (u + v * turn) * 0.7071, (u - v * turn) * 0.7071
    far = np.sqrt((along / 0.50) ** 2 + (across / 0.125) ** 2)
    bar = step(1.08, 0.72, far)
    dirt = noise(s, s, 3, ((2, 0.4), (9, 0.5), (60, 0.8)))
    foot = step(1.9, 1.0, far) * (1 - bar)                    # dirt gathers round a bar
    c = base[:, :, :3] * (0.93 + 0.13 * bar - 0.2 * foot + 0.028 * dirt)[:, :, None]
    c += (step(0.75, 0.2, far) * np.clip(0.6 + 0.4 * dirt, 0, 1.4) * 16)[:, :, None]      # shoes have rubbed the tops
    return np.dstack([c, base[:, :, 3]]), bumps(bar * 7 + dirt * 0.12, 0.34 + 0.22 * bar - 0.12 * foot + 0.03 * dirt)


def grating(old):
    """The gate ramp: a frame, and flat bars three points of the original apart."""
    s = 2048
    u = s / 128
    y, x = (np.mgrid[0:s, 0:s].astype(np.float32) + 0.5) / u
    base = larger(soft(old, 14), s, s)
    dirt = noise(s, s, 8, ((2, 0.4), (12, 0.6), (70, 0.7)))

    def bars(t, wide):
        d = np.abs((t - 2.0) / 3 - np.round((t - 2.0) / 3)) * 3
        return step(wide + 0.10, wide - 0.10, d)
    edge = np.minimum(np.minimum(x, 128 - x), np.minimum(y, 128 - y))
    corner = np.minimum(x, 128 - x) + np.minimum(y, 128 - y)
    frame = np.maximum(step(1.95, 1.75, edge), step(5.4, 5.2, corner))
    cross, long = bars(x, 0.22) * (1 - frame), bars(y, 0.32) * (1 - frame)
    top = np.maximum(cross * 0.72, long)
    grid = np.maximum(top, frame)
    gap = step(0.0, 0.5, edge)                                 # the joint to the next piece
    tint = base[:, :, :3] / np.maximum(base[:, :, :3].mean(2, keepdims=True), 1)
    much = base[:, :, :3].mean(2)
    c = tint * (6 + (np.maximum(top * 72, frame * 92) * (0.75 + 0.35 * much / much.mean()) * (1 + 0.10 * dirt)) * gap)[:, :, None]
    return np.dstack([c, base[:, :, 3]]), bumps(grid * gap * 5 + dirt * 0.08 * grid, (0.12 + 0.42 * grid + 0.05 * dirt * grid) * gap)


def doors(old):
    """Blast doors: the squiggles go, and every rivet of the original gets a round head."""
    s = 2048
    u = s / 256
    c = larger(old, s, s)[:, :, :3]
    left, middle, right = 10 + 6.1 * np.arange(5), 47 + 6.08 * np.arange(27), 217 + 6.2 * np.arange(6)
    full, sides = np.concatenate([left, middle, right]), np.concatenate([left, right])
    rows = [(6.7, full), (38.6, full), (46.8, sides), (122.6, sides), (130.1, sides), (210.7, sides), (218.8, full), (249.4, full)]
    # above and below a row the paint is clean: that is laid over it
    for y, xs in rows:
        for a, b in ((7, 38), (44, 209), (214, 251)):
            if not ((xs >= a) & (xs <= b)).any():
                continue
            y0, y1, x0, x1 = int((y - 2.3) * u), int((y + 2.3) * u), int(a * u), int(b * u)
            t = np.linspace(0, 1, y1 - y0)[:, None, None]
            row = lambda k: soft(np.repeat(c[k - 3:k + 3, x0:x1].mean(0)[None], 24, 0), 5)[0]
            c[y0:y1, x0:x1] = row(y0) * (1 - t) + row(y1) * t
    grey = c.mean(2)
    fine = grey - soft(grey, 40)
    height = np.clip(fine, -30, 30) * 0.10
    r = 1.15 * u
    k = int(r * 2.2)
    b, a = np.mgrid[-k:k + 1, -k:k + 1].astype(np.float32)
    d = np.sqrt(a * a + b * b) / r
    head, ring = np.sqrt(np.clip(1 - d * d, 0, 1)), step(1.75, 1.0, d) * step(0.86, 1.02, d)
    light = head * (-(a + b) / r * 0.10)
    dirt = noise(s, s, 11, ((1.5, 0.35), (10, 0.5), (90, 0.6)))
    shade = 1 + 0.018 * dirt
    for y, xs in rows:
        for x in xs:
            i, j = int(round(y * u)), int(round(x * u))
            q = slice(i - k, i + k + 1), slice(j - k, j + k + 1)
            shade[q] *= 1 - 0.38 * ring + light + 0.05 * (head > 0)
            height[q] += head * r * 0.55
    return c * shade[:, :, None], bumps(height + dirt * 0.10, 0.36 + fine / 255 + 0.03 * dirt)


def wall(old):
    """The lift's wall: only its stripes, which the floor's cable covers draw out to twice their size, get a clean edge."""
    w, h = 2048, 4096
    c = larger(old, w, h)
    x0, x1 = int(w * 0.503), int(w * 0.642)
    part = c[:, x0:x1, :3]
    yellow = part[:, :, 0] - part[:, :, 2]                     # blue is what the paint lacks
    # the stripes are straight: along the slope that tells them apart best, all points have one say
    y, x = np.arange(h)[:, None], np.arange(x1 - x0)[None]
    inner = slice(30, x1 - x0 - 30)

    def profile(slope):
        c_ = np.round(y + slope * x).astype(int) % h
        return np.bincount(c_[:, inner].ravel(), yellow[:, inner].ravel(), h) / np.maximum(np.bincount(c_[:, inner].ravel(), minlength=h), 1)
    slope = max(np.arange(0.4, 2.4, 0.02), key=lambda k: profile(k).std())
    line = soft(profile(slope)[:, None].repeat(8, 1).astype(np.float32), 10)[:, 0]
    lo, hi = np.percentile(line, 12), np.percentile(line, 88)
    m = np.interp((y + slope * x) % h, np.arange(h), (line - lo) / (hi - lo)).astype(np.float32)
    chip = noise(x1 - x0, h, 5, ((2.2, 0.5), (7, 0.6), (30, 0.5)))
    paint = step(0.47, 0.53, m + chip * 0.012)
    core = lambda mask: (soft(part * mask[:, :, None], 40) / np.maximum(soft(mask, 40), 0.02)[:, :, None])
    old_y, old_b = core((m > 0.75).astype(np.float32)), core((m < 0.25).astype(np.float32))
    worn = step(1.75, 2.3, chip)                               # a few chips down to the metal
    fresh = old_y * paint[:, :, None] + old_b * (1 - paint)[:, :, None]
    detail = part.mean(2) - soft(part.mean(2), 5)
    fresh = fresh * (1 + 0.035 * chip)[:, :, None] + detail[:, :, None] * 0.5
    fresh = fresh * (1 - worn[:, :, None]) + np.array([104, 108, 112]) * worn[:, :, None]
    side = np.minimum(np.arange(x1 - x0), np.arange(x1 - x0)[::-1])
    k = step(3, 14, side.astype(np.float32))[None, :, None]
    c[:, x0:x1, :3] = part * (1 - k) + fresh * k
    grey = c[:, :, :3].mean(2)
    flat = grey - soft(grey, 40)
    flat[:, x0:x1] *= 0.25                                     # paint is no step
    rough = noise(w, h, 6, ((1.5, 0.5), (8, 0.5)))
    return c, bumps(np.clip(flat, -60, 60) * 0.12 + rough * 0.10, 0.25 + 0.5 * (grey / 255 - 0.25) + 0.7 * flat / 255)


WORK = {"M05_elevator_floor": (plate, 512), "M05_walkway": (grating, 512), "M17_blastdoors_1_a": (doors, 1024), "M05_elevator_wall": (wall, 1024)}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--from", dest="source", default=os.path.join(HERE, "content", "hd"))
    ap.add_argument("--out", default=os.path.join(HERE, "content", "hd"))
    ap.add_argument("--only", default="")
    args = ap.parse_args()
    for name, (draw, size) in WORK.items():
        if args.only and name not in args.only.split(","):
            continue
        old = Image.open(os.path.join(args.source, NAME + name + "_c.png"))
        assert old.width == size, name + " is already drawn anew: run enhance.py first"
        colour, bump = draw(np.asarray(old.convert("RGBA"), np.float32))
        if old.mode == "RGB":
            colour = colour[:, :, :3]
        for a, end in ((colour, "_c.png"), (bump, "_n.png")):
            to = os.path.join(args.out, NAME + name + end)
            Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(to + ".part", "PNG")
            os.replace(to + ".part", to)
        print(name, colour.shape[1], colour.shape[0], "mean", np.asarray(old.convert("RGB")).mean((0, 1)).round(), colour[:, :, :3].mean((0, 1)).round())


if __name__ == "__main__":
    main()
