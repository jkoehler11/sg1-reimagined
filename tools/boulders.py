"""The big natural stones of a map: broken into blocks along layers and cracks, instead of a hundred flat faces. tools/rocks.py calls it.

What is drawn may leave the original's shape by most of a metre where nobody gets to. Where one walks, climbs, takes cover or where something is
built against the stone it stays within a hand's breadth, and what one can stand on within a few centimetres: the game still walks on the old shape.
"""
import json
import os
import struct

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

from people import unit

BUDGET = 400000                                            # triangles for all of them in a map
FINE, COARSE = 0.24, 3.2                                   # metres an edge has beside a way, and far from any
SUN = None                                                 # from ground.py, as the hills are lit


def soft(a, low, high):
    t = np.clip((a - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def dice(i, seed):
    h = (i[:, 0] * 374761393 + i[:, 1] * 668265263 + i[:, 2] * 1440662683 + seed * 982451653) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFFF) / 1048575.0


def blocks(p, seed):
    """The block each place belongs to: how far off its neighbour begins, a step in or out, and the tilt of its face."""
    i = np.floor(p).astype(np.int64)
    first, second = np.full(len(p), 9.0), np.full(len(p), 9.0)
    whose, middle = np.zeros((len(p), 3), np.int64), np.zeros((len(p), 3))
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                c = i + np.array([dx, dy, dz])
                m = c + 0.12 + 0.76 * np.c_[dice(c, seed), dice(c, seed + 1), dice(c, seed + 2)]
                d = np.linalg.norm(p - m, axis=1)
                near = d < first
                second = np.where(near, first, np.minimum(second, d))
                first = np.where(near, d, first)
                whose[near], middle[near] = c[near], m[near]
    lean = np.c_[dice(whose, seed + 3), dice(whose, seed + 4), dice(whose, seed + 5)] * 2 - 1
    return second - first, dice(whose, seed + 6) * 2 - 1, np.sum((p - middle) * lean, 1)


class Place:
    """What a stone has to know about its map: the ground, where one gets to, what is built, and how the ground is lit."""

    def __init__(self, folder, built):
        b = open(os.path.join(folder, "ground.bin"), "rb").read()
        self.wide, self.deep, self.x0, self.z0, self.cell = struct.unpack_from("<iifff", b)
        k = self.wide * self.deep
        self.high = np.frombuffer(b, "<f4", k, 20).reshape(self.deep, self.wide).astype(float)
        mask = np.frombuffer(b, np.uint8, k * 4, 20 + k * 4).reshape(self.deep, self.wide, 4)
        void = self.high < -5e3
        h = np.where(void, self.high[~void].mean(), self.high)
        dz, dx = np.gradient(ndimage.gaussian_filter(h, 0.7 / self.cell), self.cell)
        part, _ = ndimage.label((np.hypot(dx, dz) < 0.7) & ~void)
        seen = np.unique(part[mask[:, :, 1] > 150])
        reached = np.isin(part, seen[seen > 0])
        self.far, near = ndimage.distance_transform_edt(~reached, return_indices=True)
        self.far = self.far * self.cell
        self.floor = h[near[0], near[1]]                   # how high the nearest place is that one gets to
        self.h = h
        lane = ndimage.distance_transform_edt(mask[:, :, 1] < 150) * self.cell
        self.lane = lane
        self.built = cKDTree(built) if len(built) else None
        self.light = None

    def at(self, a, p):
        i = np.clip(((p[:, 2] - self.z0) / self.cell).astype(int), 0, self.deep - 1)
        j = np.clip(((p[:, 0] - self.x0) / self.cell).astype(int), 0, self.wide - 1)
        return a[i, j]

    def room(self, p):
        """0 where somebody can touch the stone, 1 well out of reach."""
        away, up = self.at(self.far, p) - 0.8, p[:, 1] - self.at(self.floor, p) - 2.7
        return soft(np.maximum(away, up), 0.0, 3.5)

    def wanted(self, p):
        """How long an edge may be here."""
        d = np.hypot(self.at(self.lane, p), np.maximum(p[:, 1] - self.at(self.floor, p), 0) * 0.8)
        w = np.clip(FINE + np.maximum(d - 7, 0) * 0.026, FINE, COARSE)
        return np.where(p[:, 1] < self.at(self.h, p) - 0.9, COARSE * 1.6, w)      # nobody sees what lies in the earth


def normals(v, f):
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    n = np.stack([np.bincount(f.ravel(), np.repeat(c[:, k], 3), len(v)) for k in range(3)], 1)
    return unit(n)


def split(v, f, extra, place, stretch, bend):
    """One round of halving what is too long. Both sides of an edge see the same middle, so no gap opens. False when nothing was too long."""
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    key, back = np.unique(e[:, 0] * len(v) + e[:, 1], return_inverse=True)
    pair = np.c_[key // len(v), key % len(v)]
    mine = back.reshape(3, -1).T
    a, b = pair[:, 0], pair[:, 1]
    long = np.linalg.norm(v[b] - v[a], axis=1)
    cut = long > 1.45 * stretch * place.wanted((v[a] + v[b]) / 2)
    if not cut.any():
        return None
    longest = mine[np.arange(len(f)), long[mine].argmax(1)]
    while True:                                            # the longest side goes first, or splinters come out
        more = np.unique(longest[cut[mine].any(1)])
        if cut[more].all():
            break
        cut[more] = True
    new = np.full(len(pair), -1)
    new[cut] = len(v) + np.arange(cut.sum())
    a, b = a[cut], b[cut]
    n, d, mid = normals(v, f), v[b] - v[a], (v[a] + v[b]) / 2
    if bend:
        s = (np.sum(-d * n[b], 1)[:, None] * n[b] + np.sum(d * n[a], 1)[:, None] * n[a]) / -8
        size = np.linalg.norm(s, axis=1)
        flat = np.maximum(n[a, 1], n[b, 1]) > 0.6
        most = np.where(flat, 0.03, 0.1) + place.room(mid) * 0.8
        if place.built is not None:
            most = np.minimum(most, 0.05 + 0.4 * np.maximum(place.built.query(mid, distance_upper_bound=4.0)[0].clip(0, 4) - 0.3, 0))
        mid = mid + s * np.minimum(1, np.minimum(most, long[cut] * 0.12) / np.maximum(size, 1e-9))[:, None]
    v = np.concatenate([v, mid])
    extra = np.concatenate([extra, (extra[a] + extra[b]) / 2])
    m, on = new[mine], cut[mine]
    kinds = on.sum(1)
    out = [f[kinds == 0]]
    k = kinds == 3
    p, q = f[k], m[k]
    out += [np.c_[p[:, 0], q[:, 0], q[:, 2]], np.c_[q[:, 0], p[:, 1], q[:, 1]], np.c_[q[:, 2], q[:, 1], p[:, 2]], q]
    for r in range(3):                                     # turned so that the side in question comes first
        p, q, o = f[:, [r, (r + 1) % 3, (r + 2) % 3]], m[:, [r, (r + 1) % 3, (r + 2) % 3]], on[:, [r, (r + 1) % 3, (r + 2) % 3]]
        k = (kinds == 1) & o[:, 0]
        out += [np.c_[p[k, 0], q[k, 0], p[k, 2]], np.c_[q[k, 0], p[k, 1], p[k, 2]]]
        k = (kinds == 2) & o[:, 0] & o[:, 1]
        x, y = p[k], q[k]
        out.append(np.c_[y[:, 0], x[:, 1], y[:, 1]])
        short = np.linalg.norm(v[x[:, 0]] - v[y[:, 1]], axis=1) < np.linalg.norm(v[y[:, 0]] - v[x[:, 2]], axis=1)
        out += [np.c_[x[short, 0], y[short, 0], y[short, 1]], np.c_[x[short, 0], y[short, 1], x[short, 2]],
                np.c_[x[~short, 0], y[~short, 0], x[~short, 2]], np.c_[y[~short, 0], y[~short, 1], x[~short, 2]]]
    return v, np.concatenate(out), extra


def even(f, a, rounds):
    """The mean with one's neighbours, a few times."""
    i, j = f.ravel(), f[:, [1, 2, 0]].ravel()
    many = np.bincount(i, minlength=len(a)) + np.bincount(j, minlength=len(a)) + 1.0
    for _ in range(rounds):
        a = (a + np.bincount(i, a[j], len(a)) + np.bincount(j, a[i], len(a))) / many
    return a


def broken(v, f, place, big, noise, rough):
    """Layers, blocks and cracks, with the way each place moves."""
    n = normals(v, f)
    q = v + 0.55 * np.c_[noise(v / 6.1), noise(v / 6.1 + 31.7), noise(v / 6.1 + 67.1)]      # no crack is a straight line
    lie = q @ unit(np.array([[0.16, 1.0, 0.1]]))[0]
    steep = soft(1 - np.abs(n[:, 1]), 0.12, 0.45)
    layer = lie / 2.6 + 0.35 * noise(v / 13.0)
    k = np.floor(layer).astype(np.int64)
    part = layer - k
    step = lambda k: dice(np.c_[k, k * 0 + 7, k * 0 + 3], 5) * 2 - 1
    ledge = step(k) + (step(k + 1) - step(k)) * soft(part, 0.88, 1.0)      # each layer stands out or back as a whole
    gap1, off1, lean1 = blocks(q / np.array([5.6, 2.7, 5.6]), 11)
    gap2, off2, lean2 = blocks(q / np.array([2.1, 0.95, 2.1]) + 5.3, 29)
    open1, open2 = soft(noise(v / 5.0 + 17.0), -0.35, 0.35), soft(noise(v / 2.6 + 43.0), 0.0, 0.5)      # most joints are closed, only here and there one gapes
    d = steep * 0.42 * ledge + 0.36 * off1 + 0.75 * lean1 - 0.4 * open1 * (1 - soft(gap1, 0.0, 0.07))
    d = big * d + min(big * 1.4, 1) * (0.09 * off2 + 0.24 * lean2 - 0.12 * open2 * (1 - soft(gap2, 0.0, 0.09))) + 0.045 * rough(v)
    room = place.room(v)
    stand = soft(n[:, 1], 0.5, 0.65)
    most = (0.13 - 0.09 * stand) + room * (0.75 - 0.35 * stand)
    if place.built is not None:
        near = place.built.query(v, distance_upper_bound=4.0)[0].clip(0, 4)
        most = np.minimum(most, 0.05 + 0.4 * np.maximum(near - 0.25, 0))
    d = most * np.tanh(d / np.maximum(most, 1e-6) * 0.9)
    return v + even_way(n, f) * d[:, None], d


def closest(p, t):
    """The nearest place on some triangles."""
    best, out = np.full(len(p), 1e9), p.copy()
    for a, b, c in t:
        n = np.cross(b - a, c - a)
        size = np.linalg.norm(n)
        if size < 1e-9:
            continue
        n = n / size
        flat = p - ((p - a) @ n)[:, None] * n
        inside = np.ones(len(p), bool)
        rim, d = p.copy(), np.full(len(p), 1e9)
        for u, w in ((a, b), (b, c), (c, a)):
            inside &= np.cross(w - u, flat - u) @ n >= 0
            q = u + np.clip((p - u) @ (w - u) / max((w - u) @ (w - u), 1e-12), 0, 1)[:, None] * (w - u)
            e = np.linalg.norm(p - q, axis=1)
            k = e < d
            rim[k], d[k] = q[k], e[k]
        q = np.where(inside[:, None], flat, rim)
        e = np.linalg.norm(p - q, axis=1)
        k = e < best
        out[k], best[k] = q[k], e[k]
    return out, best


def held(v, f, old, place):
    """Nothing further from the shape one walks on than it may be."""
    for _ in range(2):
        q, d = closest(v, old)
        most = 0.11 - 0.07 * soft(normals(v, f)[:, 1], 0.45, 0.62) + 1.1 * place.room(v)
        v = q + (v - q) * np.minimum(1, most / np.maximum(d, 1e-9))[:, None]
    return v


def even_way(n, f):
    return unit(np.stack([even(f, n[:, k], 3) for k in range(3)], 1))


def one(v, f, light, place, stretch, noise, rough, shape=True):
    """A stone from its corners, triangles and light. With `shape` False only how many triangles it would have."""
    _, first, at = np.unique(np.round(v * 500).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    at = at.ravel()
    many = np.bincount(at)
    light = np.bincount(at, light) / many
    v, f = v[first], at[f]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 2] != f[:, 0])]
    big = float(np.clip(np.sort(np.ptp(v, axis=0))[1] / 16.0, 0.12, 1.0))
    old = v[f]
    for _ in range(14):
        new = split(v, f, light, place, stretch, shape)
        if new is None or len(new[1]) > BUDGET * 2:
            break
        v, f, light = new
    if not shape:
        return len(f)
    w, d = broken(v, f, place, big, noise, rough)
    w = held(w, f, old, place)
    n = normals(w, f)
    hollow = np.clip(0.5 + (d - even(f, d, 10)) * 2.6, 0, 1)
    # the light: a little of its own, smoothed, and for the rest that of the ground around it, by where each face looks
    own = even(f, light, 14)
    if place.light is not None:
        tree, shine = place.light
        far, k = tree.query(w[:, [0, 2]], k=6)
        s = 1 / (far + 2.0)
        around = even(f, (shine[k] * s).sum(1) / s.sum(1), 8)
        sun = np.maximum(n @ SUN, 0) * 0.75 + 0.25 * (0.5 + 0.5 * n[:, 1])
        level = max(SUN[1], 0) * 0.75 + 0.25
        own = 0.25 * own + 0.75 * around * np.clip(0.3 + 0.7 * sun / level, 0.3, 1.35)
    own = own * (0.84 + 0.2 * hollow)
    return w, n, f, own, hollow, d
