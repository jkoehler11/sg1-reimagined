#!/usr/bin/env python3
"""The world that falls in the Prologue, its moon and the nebula behind them, painted from nothing: no picture of it is on the disc. And the Earth, from a photo.

    .venv/bin/python tools/planet.py [--out content/hd] [--side 8192] [--photo content/source/earth.png] [planet moon nebula war earth]

The planet is only ever seen from one side, so one picture covers that side (75 degrees round its middle, evenly spaced along each ray) and is as sharp
as 20,000 points round the whole globe would be. For each of planet and moon:
  Prologue.NAME_c   colour of the ground (sRGB)
  Prologue.NAME_d   red, green: slope of the ground, blue: height
  Prologue.NAME_k   red: cloud, green: how much of the ground is water (the moon has neither)
  Prologue.planet_w  what war brings, red: fires, green: smoke, blue: the towns there were, alpha: where the fires are all at once or late
prototype/space.gd lights them. Then prototype/pack-pictures.sh.

The Earth is the photo that the crew of Apollo 17 took from 29,000 km (NASA, free for all; enlarged four times with the model of enhance.py). It is laid on
the ball and taken apart into ground, water and clouds, so that the sun can stand elsewhere and the clouds throw their shadows. Thor's ship in mission 1 and Jacob's at the end
of mission 4 see it.
"""
import argparse
import multiprocessing as mp
import os

import numpy as np
from PIL import Image
from scipy import ndimage

import room

REACH = np.radians(75.0)
f32 = np.float32


def rnd(i, seed):
    """An even number, 0 to 4294967295, for whole numbers."""
    h = (i.astype(np.uint32) * np.uint32(374761393)) ^ np.uint32(seed * 668265263 & 0xffffffff)
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h ^= h >> np.uint32(16)
    h *= np.uint32(2246822519)
    return (h ^ (h >> np.uint32(15)))


def cell(ix, iy, iz):
    return (ix.astype(np.int64) * 73856093 ^ iy.astype(np.int64) * 19349663 ^ iz.astype(np.int64) * 83492791) & 0xffffffff


EDGES = np.array([[1, 1, 0], [-1, 1, 0], [1, -1, 0], [-1, -1, 0], [1, 0, 1], [-1, 0, 1], [1, 0, -1], [-1, 0, -1],
                  [0, 1, 1], [0, -1, 1], [0, 1, -1], [0, -1, -1], [1, 1, 0], [-1, 1, 0], [0, -1, 1], [0, -1, -1]], f32)


def noise(p, seed):
    """Smooth noise in space, about -1 to 1."""
    i = np.floor(p).astype(np.int32)
    q = (p - i).astype(f32)
    w = q * q * q * (q * (q * 6 - 15) + 10)
    out = 0
    for x in (0, 1):
        wx = w[..., 0] if x else 1 - w[..., 0]
        for y in (0, 1):
            wy = wx * (w[..., 1] if y else 1 - w[..., 1])
            for z in (0, 1):
                g = EDGES[rnd(cell(i[..., 0] + x, i[..., 1] + y, i[..., 2] + z), seed) & np.uint32(15)]
                d = g[..., 0] * (q[..., 0] - x) + g[..., 1] * (q[..., 1] - y) + g[..., 2] * (q[..., 2] - z)
                out = out + wy * (w[..., 2] if z else 1 - w[..., 2]) * d
    return out.astype(f32)


def fbm(p, seed, octaves, rough=0.5, first=1.0):
    s, a, f, all_ = 0, 1.0, first, 0.0
    for o in range(octaves):
        s = s + a * noise(p * f + 17.3 * o, seed + o)
        all_ += a
        a *= rough
        f *= 2.03
    return s / all_ * 1.6


def ridges(p, seed, octaves, rough=0.5, first=1.0):
    """Sharp crests: mountain chains, and upside down the valleys between."""
    s, a, f, all_, last = 0, 1.0, first, 0.0, 1.0
    for o in range(octaves):
        r = 1 - np.abs(noise(p * f + 31.7 * o, seed + o)) * 1.7
        r = np.clip(r, 0, 1) ** 2
        s = s + a * r * last
        last = np.clip(r * 1.6, 0, 1)
        all_ += a
        a *= rough
        f *= 2.07
    return s / all_


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t[..., None]


def places(rows, side, reach=REACH):
    """Where on the ball (radius 1, seen along z) the points of some rows of the picture are."""
    y, x = np.meshgrid((rows + 0.5) / side * 2 - 1, (np.arange(side) + 0.5) / side * 2 - 1, indexing="ij")
    r = np.hypot(x, y)
    a = r * reach
    s = np.where(r > 1e-9, np.sin(a) / np.maximum(r, 1e-9), reach)
    return np.stack([x * s, -y * s, np.cos(a)], -1).astype(f32)


# ---- the planet

STORMS = [((-0.30, 0.42, 0.86), 0.34, 2.9), ((0.42, 0.10, 0.90), 0.26, -2.6), ((0.12, -0.34, 0.93), 0.20, 2.4), ((-0.62, -0.05, 0.78), 0.22, -2.2), ((0.66, 0.50, 0.55), 0.24, 2.4),
          ((-0.10, 0.12, 0.99), 0.13, 2.0), ((0.30, 0.55, 0.78), 0.12, -1.9), ((-0.45, -0.45, 0.77), 0.16, 2.0)]


def drift(p):
    """Where the air of a place came from: winds that cross and curl, and storms that wind it up."""
    q = p.copy()
    for c, wide, turn in STORMS:
        c = np.array(c, f32) / np.linalg.norm(c)
        d = np.sqrt(np.maximum(((q - c) ** 2).sum(-1), 1e-12))
        a = turn * np.exp(-(d / wide) ** 2 * 2.2)
        k, s = np.cos(a)[..., None], np.sin(a)[..., None]
        q = q * k + np.cross(np.broadcast_to(c, q.shape), q) * s + c * (q @ c)[..., None] * (1 - k)
    for f, much, seed in ((1.7, 0.16, 40), (4.1, 0.055, 44), (9.7, 0.022, 48)):
        w = np.stack([fbm(q * f + 5.1 * i, seed + i, 3) for i in range(3)], -1)
        q = q + much * np.cross(w, p)                        # along the ground, never up
    return q.astype(f32)


def ground(p):
    w = np.stack([fbm(p * 1.6 + 9.0 * i, 3 + i, 4) for i in range(3)], -1)
    q = p + 0.16 * w
    big = fbm(q * 1.55 + 2.2, 11, 6, 0.52)
    chains = ridges(q * 3.1 + 4.0, 20, 9, 0.55)
    rubble = fbm(q * 14.0, 30, 7, 0.58)
    valleys = ridges(q * 7.5 + 1.0, 70, 7, 0.52)             # dry rivers
    land = step(-0.10, 0.30, big)
    high = 0.50 * big + 0.62 * chains * (0.25 + 0.75 * land) + 0.07 * rubble - 0.16 * valleys * (0.3 + 0.7 * land)
    return high.astype(f32), chains.astype(f32), rubble.astype(f32), valleys.astype(f32), big


SHORE = -0.17                                              # how high the water stands: only lakes and narrow seas


def planet_rows(job):
    rows, side = job
    p = places(rows, side)
    high, chains, rubble, valleys, big = ground(p)
    sea = 1 - step(SHORE - 0.012, SHORE + 0.004, high)
    n1, n2, n3 = fbm(p * 2.6 + 3.0, 80, 6), fbm(p * 6.5 + 8.0, 86, 6, 0.6), fbm(p * 45.0, 92, 4, 0.6)
    rust, sand, dark, ash, red = [np.array(c, f32) for c in ((0.30, 0.135, 0.070), (0.52, 0.335, 0.205), (0.085, 0.056, 0.048), (0.235, 0.205, 0.190), (0.40, 0.115, 0.050))]
    c = mix(np.broadcast_to(rust, p.shape), sand, step(-0.15, 0.45, n1 + 0.35 * n2))
    c = mix(c, red, step(0.10, 0.50, n2 - 0.4 * n1) * 0.75)
    c = mix(c, dark, step(0.25, 0.62, chains + 0.25 * n2) * 0.8)
    c = mix(c, ash, step(0.42, 0.75, high + 0.12 * n2) * 0.85)
    c = mix(c, dark * 0.8, step(0.35, 0.8, valleys) * 0.55)
    c = c * (1 + 0.45 * rubble + 0.30 * n3)[..., None]
    white = step(0.80, 0.97, np.abs(p[..., 1]) * 0.86 + 0.20 * high + 0.05 * n2)
    c = mix(c, np.array((0.62, 0.60, 0.60), f32), white)
    deep = step(0.0, 0.35, SHORE - high)
    c = mix(c, mix(np.broadcast_to(np.array((0.050, 0.075, 0.080), f32), p.shape), np.array((0.012, 0.022, 0.034), f32), deep), sea)
    # clouds: sheets drawn out by the winds, heaps in them, and thin veils over all
    q = drift(p)
    flat = q * np.array((1.0, 1.75, 1.0), f32)
    sheet = fbm(flat * 2.3 + 6.0, 101, 11, 0.56)
    heap = fbm(q * 17.0, 120, 7, 0.60)
    veil = fbm(flat * 5.0 + 1.0, 130, 9, 0.62)
    lanes = ridges(flat * 3.6 + 2.0, 140, 9, 0.60)
    cover = step(-0.08, 0.55, sheet + 0.16 * heap) + 0.60 * step(0.35, 0.95, lanes + 0.35 * sheet) + 0.30 * step(0.05, 0.75, veil + 0.2 * sheet)
    cloud = np.clip(cover * (0.80 + 0.45 * heap), 0, 1.3) / 1.3
    return rows, np.clip(c, 0, 1), sea.astype(f32), np.maximum(high, SHORE - 0.004).astype(f32), cloud.astype(f32)


# ---- its moon

def craters(p, seed, size, many):
    """Round holes with a rim, one in every cell of a grid at most."""
    q = p / size
    i = np.floor(q).astype(np.int32)
    out = np.zeros(p.shape[:-1], f32)
    for x in (-1, 0, 1):
        for y in (-1, 0, 1):
            for z in (-1, 0, 1):
                c = cell(i[..., 0] + x, i[..., 1] + y, i[..., 2] + z)
                r = [rnd(c, seed + k).astype(np.float64) / 4294967295.0 for k in range(5)]
                mid = np.stack([i[..., 0] + x + r[0], i[..., 1] + y + r[1], i[..., 2] + z + r[2]], -1)
                wide = (0.18 + 0.62 * r[3] ** 3)
                d = np.sqrt(((q - mid) ** 2).sum(-1)) / wide
                hole = np.where(d < 1, (d * d - 1) * 0.9, 0) + 0.42 * np.exp(-((d - 1.0) / 0.20) ** 2) + 0.10 * np.exp(-(d / 0.16) ** 2) * (r[3] > 0.7)
                out += np.where(r[4] < many, hole * wide * size, 0).astype(f32)
    return out


def moon_rows(job):
    rows, side = job
    p = places(rows, side)
    q = p + 0.02 * np.stack([fbm(p * 7 + 3 * i, 200 + i, 3) for i in range(3)], -1)
    high = 0.045 * fbm(p * 2.0, 210, 8, 0.55) + 0.012 * fbm(p * 22.0, 230, 6, 0.6)
    for size, many, seed in ((0.62, 0.65, 301), (0.30, 0.6, 311), (0.14, 0.6, 321), (0.065, 0.6, 331), (0.030, 0.6, 341), (0.014, 0.6, 351)):
        high = high + 0.42 * craters(q, seed, size, many)
    seas = step(0.05, 0.40, fbm(p * 1.3 + 7.0, 240, 6))
    c = mix(np.broadcast_to(np.array((0.30, 0.275, 0.255), f32), p.shape), np.array((0.125, 0.112, 0.108), f32), seas * 0.85)
    c = c * (1 + 0.5 * fbm(p * 11, 250, 7, 0.6) + 2.2 * high)[..., None]
    return rows, np.clip(c, 0, 1), np.zeros(high.shape, f32), high.astype(f32), np.zeros(high.shape, f32)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(np.maximum(c, 1e-6), 1 / 2.4) - 0.055)


def bytes_(a):
    return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)


def keep(im, path):
    im.save(path + ".new", "PNG", compress_level=4)          # beside it first: the game may be reading
    os.replace(path + ".new", path)
    print(path, im.size)


def three(colour, data, path):
    """The pictures of a world. Clouds and water have one of their own: packed for the graphics card together with colour or slope, four things that have nothing to do with
    each other, all of them came out in squares."""
    keep(Image.fromarray(colour[..., :3]), path + "c.png")
    keep(Image.fromarray(data[..., [0, 1, 3]]), path + "d.png")
    if data[..., 2].any() or colour[..., 3].any():
        keep(Image.fromarray(np.dstack([data[..., 2], colour[..., 3], np.zeros_like(data[..., 2])])), path + "k.png")


def strips_of(side):
    """The picture in strips of four rows: what fits into the processor's own memory is painted four times as fast."""
    return [(np.arange(a, min(a + 4, side)), side) for a in range(0, side, 4)]


def world(name, work, side, out, steep):
    strips = strips_of(side)
    colour, sea, high, cloud = np.zeros((side, side, 3), f32), *[np.zeros((side, side), f32) for _ in range(3)]
    with mp.Pool(room.workers(12, 0.4, 3)) as pool:
        for rows, c, s, h, k in pool.imap_unordered(work, strips):
            colour[rows], sea[rows], high[rows], cloud[rows] = c, s, h, k
    # hollows are darker: what lies under its surroundings gets less of the sky
    for r, much in ((side / 1024, 2.2), (side / 256, 1.0)):
        colour *= np.clip(1 + much * (high - ndimage.gaussian_filter(high, r)), 0.45, 1.5)[..., None]
    per = 2 * REACH / side                                   # how far apart two points are, in radii
    gy, gx = np.gradient(high)
    slope = np.clip(np.stack([gx, -gy], -1) / per * steep, -4, 4)
    slope = slope / np.sqrt(1 + (slope ** 2).sum(-1))[..., None]
    top = (high - high.min()) / (high.max() - high.min())
    three(np.dstack([bytes_(srgb(colour)), bytes_(sea)]), np.dstack([bytes_(slope * 0.5 + 0.5), bytes_(cloud), bytes_(top)]), os.path.join(out, "Prologue.%s_" % name))


# ---- the war

def war_rows(job):
    rows, side = job
    p = places(rows, side)
    high = ground(p)[0]
    land = step(SHORE - 0.004, SHORE + 0.01, high)
    where = step(0.02, 0.42, fbm(p * 2.6 + 21.0, 500, 5))
    warp = p + 0.03 * np.stack([fbm(p * 9 + 3 * i, 510 + i, 3) for i in range(3)], -1)
    fine = step(0.10, 0.85, fbm(p * 160.0, 520, 4, 0.7) + 0.25)
    front = np.zeros(high.shape, f32)                        # lines of fire that eat through the land, each thin and broken
    for k, (f, w) in enumerate(((7.0, 0.020), (13.0, 0.026), (24.0, 0.034))):
        front = np.maximum(front, step(w, 0.0, np.abs(fbm(warp * f + 3.0 * k, 530 + 7 * k, 6, 0.55))) * (0.9 - 0.2 * k))
    spots = step(0.42, 0.80, fbm(p * 60.0, 560, 5, 0.6)) ** 2
    fire = where * land * np.clip(front * (0.25 + fine) + spots * (0.4 + fine), 0, 1)
    blown = p.copy()                                         # smoke is what the wind has drawn out of the fires
    blown = blown + 0.05 * np.stack([fbm(p * 5 + 4 * i, 570 + i, 4) for i in range(3)], -1)
    smoke = step(-0.12, 0.62, fbm(blown * np.array((9.0, 21.0, 9.0), f32), 580, 9, 0.6)) * step(-0.08, 0.36, fbm((p + np.array((0.035, 0.0, 0.0), f32)) * 2.6 + 21.0, 500, 5))
    town = step(0.30, 0.75, fbm(p * 30.0 + 40.0, 590, 4)) * step(0.25, 0.7, fbm(p * 420.0, 600, 3, 0.8)) * land * step(-0.25, 0.2, fbm(p * 2.2 + 11.0, 610, 4))
    late = np.clip(0.5 + 0.9 * fbm(p * 3.4 + 5.0, 620, 4), 0, 1)
    return rows, fire.astype(f32), smoke.astype(f32), town.astype(f32), late.astype(f32)


def war(side, out):
    strips = strips_of(side)
    all_ = np.zeros((side, side, 4), np.uint8)
    with mp.Pool(room.workers(12, 0.4, 3)) as pool:
        for rows, *parts in pool.imap_unordered(war_rows, strips):
            all_[rows] = np.dstack([bytes_(a) for a in parts])
    keep(Image.fromarray(all_), os.path.join(out, "Prologue.planet_w.png"))


# ---- what is behind

def nebula_rows(job):
    rows, side = job
    p = places(rows, side)
    w = np.stack([fbm(p * 1.4 + 4.0 * i, 400 + i, 5) for i in range(3)], -1)
    q = p + 0.42 * w
    band = np.exp(-((p @ np.array((0.42, 0.80, 0.0), f32) - 0.16 + 0.22 * w[..., 0]) / 0.34) ** 2)      # where most stars are: slantwise across
    gas = step(-0.25, 0.75, fbm(q * 2.1, 410, 9, 0.55)) * (0.18 + 0.82 * band)
    wisps = ridges(q * 2.7 + 3.0, 420, 9, 0.58) * band
    dust = step(0.05, 0.55, fbm(q * 3.4 + 8.0, 430, 9, 0.60)) * band
    hue = step(-0.35, 0.40, p[..., 0] + 0.5 * w[..., 1])
    c = mix(np.broadcast_to(np.array((0.20, 0.10, 0.34), f32), p.shape), np.array((0.52, 0.22, 0.09), f32), hue)
    c = c * (0.55 * gas + 0.75 * wisps)[..., None] + np.array((0.30, 0.30, 0.36), f32) * (band * 0.10)[..., None]
    c = c * (1 - 0.85 * dust)[..., None]
    return rows, c * 0.55, dust.astype(f32), dust, dust


def nebula(side, out):
    strips = strips_of(side)
    colour, dust = np.zeros((side, side, 3), f32), np.zeros((side, side), f32)
    with mp.Pool(room.workers(12, 0.4, 3)) as pool:
        for rows, c, d, _, _ in pool.imap_unordered(nebula_rows, strips):
            colour[rows], dust[rows] = c, d
    c = srgb(colour) * 255 + np.random.default_rng(1).random((side, side, 1)) - 0.5       # so that no steps show in the dark
    keep(Image.fromarray(np.dstack([np.clip(c + 0.5, 0, 255).astype(np.uint8), bytes_(1 - dust)])), os.path.join(out, "Prologue.nebula_c.png"))


# ---- the Earth

AWAY = 5.6                                                 # radii from its middle to the camera of Apollo 17
WHITE = np.array((1.04, 1.05, 1.10), f32)                  # a cloud nothing shines through, in the light of the photo


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(f32)


def disc(photo):
    """Middle and radius of the bright disc before the black, in points of the photo."""
    grey = np.asarray(photo.convert("L").resize((1280, 1280 * photo.height // photo.width), Image.BOX), f32)
    k, h, w = photo.width / 1280, *grey.shape
    p = []
    for t in np.arange(0, 2 * np.pi, 0.01):
        r = np.arange(min(w, h) * 0.49, 200, -0.5)
        x, y = w / 2 + np.cos(t) * r, h / 2 + np.sin(t) * r
        hit = np.nonzero(grey[y.astype(int), x.astype(int)] > 30)[0]
        if len(hit):
            p.append((x[hit[0]], y[hit[0]]))
    p = np.array(p)
    for _ in range(6):                                     # a circle through them; what is far off it is left out
        s = np.linalg.lstsq(np.c_[2 * p, np.ones(len(p))], (p ** 2).sum(1), rcond=None)[0]
        c, r = s[:2], np.sqrt(s[2] + (s[:2] ** 2).sum())
        off = np.abs(np.hypot(*(p - c).T) - r)
        p = p[off < max(2.5 * np.median(off), 1)]
    return (c + 0.5) * k, r * k


def filled(c, much, first=2.0, last=256.0):
    """The colour of the places that are sure (much: how sure), spread over the others: from near where there is something near."""
    out, left = np.zeros_like(c), np.ones(c.shape[:2], f32)
    r = first
    while r <= last:
        n = max(int(r / 4), 1)                             # wide blurs are made on a smaller picture
        w = ndimage.gaussian_filter(much[::n, ::n], r / n)
        k = np.dstack([ndimage.gaussian_filter(c[::n, ::n, i] * much[::n, ::n], r / n) for i in range(3)]) / np.maximum(w, 1e-6)[..., None]
        if n > 1:
            size = c.shape[1], c.shape[0]
            up = lambda a: np.asarray(Image.fromarray(a.astype(f32)).resize(size, Image.BILINEAR), f32)      # noqa: E731
            w, k = up(w), np.dstack([up(k[..., i]) for i in range(3)])
        take = left * step(0.02, 0.25, w)
        out += k * take[..., None]
        left -= take
        r *= 2
    return out + c * left[..., None]


def seen(rows, side):
    """What the photo shows of some rows of the picture, as light, without the blue of the air."""
    y, x = np.meshgrid((rows + 0.5) / side * 2 - 1, (np.arange(side) + 0.5) / side * 2 - 1, indexing="ij")
    r = np.hypot(x, y)
    a = np.minimum(r, 1.0) * REACH                         # beyond the reach nothing is ever seen
    raw, mid, radius = PHOTO
    far = np.sin(a) / (AWAY - np.cos(a)) * np.sqrt(AWAY ** 2 - 1) * radius * 0.995 / np.maximum(r, 1e-9)
    at = [mid[1] + y * far - 0.5, mid[0] + x * far - 0.5]
    p = linear(np.dstack([ndimage.map_coordinates(raw[..., i], at, order=1, mode="nearest", output=f32) for i in range(3)]) / 255)
    # the camera looked through ever more air towards the edge: that blue comes off, space.gd lays its own over it
    return np.maximum(p - np.array((0.03, 0.085, 0.22), f32) * (np.minimum(r, 1.0) ** 6 * 0.55)[..., None], 0.002).astype(f32)


def whiteness(p, floor):
    """Clouds: what is white, more than the ground round it."""
    return np.clip((p.min(-1) - floor * 1.12) / (1.04 - floor), 0, 1.25).astype(f32)


PHOTO, WIDE_ = None, None                                  # what every process needs: the photo; and floor and ground under the clouds, at a quarter of the size


def larger(a, rows, side):
    n = a.shape[0]
    y, x = np.meshgrid((rows + 0.5) / side * n - 0.5, (np.arange(side) + 0.5) / side * n - 0.5, indexing="ij")
    return ndimage.map_coordinates(a, [y, x], order=1, mode="nearest", output=f32)


def earth_rows(job):
    first, last, side = job
    rows = np.arange(max(first - 24, 0), min(last + 24, side))      # some more, for what looks at its neighbours
    k = side / 4096
    p = seen(rows, side)
    floor, under = larger(WIDE_[0], rows, side), np.dstack([larger(WIDE_[1][..., i], rows, side) for i in range(3)])
    white = whiteness(p, floor)
    thin = np.clip(white, 0, 0.9)[..., None]
    c = mix(np.clip((p - thin * WHITE) / (1 - thin), 0.0015, 1), under, step(0.05, 0.24, white))
    blue = (c[..., 2] - c[..., 0]) / (c[..., 2] + c[..., 0] + 1e-4)
    sea = step(0.12, 0.42, ndimage.gaussian_filter(blue, 1.5 * k))
    # fine grain below what the photo shows
    q = places(rows, side)
    rubble, chains, puffs = fbm(q * 70.0, 30, 5, 0.6), ridges(q * 26.0 + 4.0, 20, 5, 0.55), fbm(q * 95.0 + 3.0, 120, 5, 0.62)
    c = c * (1 + (0.16 * rubble + 0.10 * chains) * (1 - sea))[..., None]
    soft = np.clip(white, 0, 1)
    white = np.clip(white + 0.20 * puffs * np.sqrt(soft * np.clip(1.15 - soft, 0, 1)), 0, 1.25)
    high = chains + 0.4 * rubble
    # space.gd lays clouds on by smoothstep(0.03, 0.62): turned round, so that they come out as thick as they are; what is brighter than full stands higher
    t = 0.5 - np.sin(np.arcsin(np.clip(1 - 2 * np.clip(white / 0.93, 0, 1), -1, 1)) / 3)
    cloud = np.where(white < 0.006, 0, 0.03 + 0.59 * t + 0.36 * np.clip(white - 0.70, 0, 0.3) / 0.3)
    gy, gx = np.gradient(high)
    slope = np.clip(np.stack([gx, -gy], -1) / (2 * REACH / side) * 0.005, -4, 4) * (1 - sea)[..., None]
    slope = slope / np.sqrt(1 + (slope ** 2).sum(-1))[..., None]
    c = c * (LAND + (SEA - LAND) * sea)[..., None]
    grey = (c @ np.array((0.3, 0.5, 0.2), f32))[..., None]
    c = np.maximum(grey + (c - grey) * (1 + RICH), 0) * (1 - (0.42 + 0.24 * sea) * RICH)[..., None]
    cut = slice(first - rows[0], first - rows[0] + last - first)
    return first, np.dstack([bytes_(srgb(c)), bytes_(sea)])[cut], np.dstack([bytes_(slope * 0.5 + 0.5), bytes_(cloud), bytes_(0.4 + 0.3 * high)])[cut]


def given(photo, wide):
    """What every process needs: Windows cannot start one that shares it."""
    global PHOTO, WIDE_
    PHOTO, WIDE_ = photo, wide


def earth(photo, side, out):
    global PHOTO, WIDE_
    im = Image.open(photo).convert("RGB")
    PHOTO = (np.asarray(im), *disc(im))
    n = side // 4
    k = n / 4096
    p = seen(np.arange(n), n)
    warm = ndimage.gaussian_filter(p[..., 0] - p[..., 2], 6 * k)
    small = p.min(-1)[::2, ::2]
    floor = ndimage.gaussian_filter(ndimage.percentile_filter(small, 12, size=int(45 * k) | 1), 20 * k)
    floor = np.minimum(larger(floor, np.arange(n), n), 0.085 + 0.75 * np.clip(warm, 0, 0.30))      # sand is bright, too
    WIDE_ = floor, filled(p, 1 - step(0.03, 0.14, whiteness(p, floor)), 2.0 * k)      # the ground is seen between the clouds, and guessed under them
    colour, data = np.zeros((side, side, 4), np.uint8), np.zeros((side, side, 4), np.uint8)
    with mp.Pool(room.workers(5, 2, 3), given, (PHOTO, WIDE_)) as pool:
        for first, c, d in pool.imap_unordered(earth_rows, [(a, min(a + 128, side), side) for a in range(0, side, 128)]):
            colour[first:first + len(c)], data[first:first + len(d)] = c, d
    three(colour, data, os.path.join(out, "Prologue.earth_"))


LAND, SEA = 0.66, 1.05                                     # space.gd shows ground 1.55 times and water 0.8 times as bright as its picture
RICH = 0.75                                                # how much deeper the colours are than in the photo. Done here: in the shader it made the blocks of the packed picture show


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", nargs="*", default=["planet", "moon", "nebula", "war"])
    a.add_argument("--out", default="content/hd")
    a.add_argument("--side", type=int, default=8192)
    a.add_argument("--photo", default="content/source/earth.png")
    a = a.parse_args()
    if "planet" in a.what:
        world("planet", planet_rows, a.side, a.out, 0.055)
    if "moon" in a.what:
        world("moon", moon_rows, a.side // 4, a.out, 1.0)
    if "nebula" in a.what:
        nebula(a.side // 2, a.out)
    if "war" in a.what:
        war(a.side // 2, a.out)
    if "earth" in a.what:
        earth(a.photo, a.side, a.out)
