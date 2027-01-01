#!/usr/bin/env python3
"""Trees: palms in place of the original's (four-sided poles with a few strips on top), and a tall tree for the hills.

    .venv/bin/python tools/trees.py              writes content/palms.glb, content/palm_leaf.png and content/free/canopy.glb
    .venv/bin/python tools/trees.py look DIR     drawings of them, without the graphics card

A palm stands and leans as the original's does, whose trunk still stops people and shots: only what is drawn is new. Each comes in three kinds, and each of them
from near (every leaflet is there) and from afar (a leaf is a bent strip with a picture of itself). The tall tree is the jacaranda of Poly Haven (CC0, 3.8 million
triangles) with a leaf in the place of several: the further away, the fewer and larger. Colours of the corners, for the shaders in prototype/plants.gd:
leaves: which leaf it is, how far out on the leaflet, how far out on the leaf, how old; trunks: how much is in the shade.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import people
from people import HERE, unit
from rocks import Level, matrix

UP = np.array([0.0, 1.0, 0.0])
MAPS = ("M02A", "M02B", "M02C", "M02D")


def soft(a, low, high):
    a = np.clip((a - low) / (high - low), 0, 1)
    return a * a * (3 - 2 * a)


class Heap:
    """Corners and triangles that grow."""

    def __init__(self):
        self.v, self.n, self.t, self.c, self.f, self.base = [], [], [], [], [], 0

    def add(self, v, n, t, c, f):
        v = np.asarray(v, float).reshape(-1, 3)
        self.v.append(v), self.n.append(np.asarray(n, float).reshape(-1, 3)), self.t.append(np.asarray(t, float).reshape(-1, 2))
        self.c.append(np.asarray(c, float).reshape(-1, 4)), self.f.append(np.asarray(f, int).reshape(-1, 3) + self.base)
        self.base += len(v)

    def done(self):
        return [np.concatenate(x) for x in (self.v, self.n, self.t, self.c, self.f)]


def trunks(level):
    """The lines of the three trunks of the original's group: from foot to top [place, how thick]."""
    d = level.doc
    for node in d["nodes"]:
        for p in d["meshes"][node["mesh"]]["primitives"] if "mesh" in node else []:
            if "tree_palm" not in d["materials"][p["material"]]["name"].lower():
                continue
            v, t = level.read(p["attributes"]["POSITION"]).astype(float), level.read(p["attributes"]["TEXCOORD_0"])
            f = level.read(p["indices"]).reshape(-1, 3).astype(int)
            f = f[t[f][:, :, 1].min(1) < 0.48]
            u, w = np.unique(np.round(v, 3), axis=0, return_inverse=True)
            g = w.reshape(-1)[f]
            of = np.arange(len(u))
            for _ in range(40):                            # what hangs together
                for a, b in ((0, 1), (1, 2), (2, 0)):
                    low = np.minimum(of[g[:, a]], of[g[:, b]])
                    np.minimum.at(of, g[:, a], low), np.minimum.at(of, g[:, b], low)
            out = []
            for k in np.unique(of[g[:, 0]]):
                q = u[(of == k) & np.isin(np.arange(len(u)), g)]
                # four corners a ring; the rings are tilted, so they are told apart along the trunk
                along = unit(q[q[:, 1].argmax()] - q[q[:, 1].argmin()])
                q = q[np.argsort(q @ along)].reshape(-1, 4, 3)
                mid = q.mean(1)
                out.append((mid, np.linalg.norm(q - mid[:, None], axis=2).mean(1)))
            return out
    raise SystemExit("no palm in this map")


def line(points, values, many):
    """A round line through a few points; values go along evenly."""
    p = np.concatenate([2 * points[:1] - points[1:2], points, 2 * points[-1:] - points[-2:-1]])
    t = np.linspace(0, len(points) - 1, many)
    i = np.clip(t.astype(int), 0, len(points) - 2)
    s = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return 0.5 * (2 * b + (c - a) * s + (2 * a - 5 * b + 4 * c - d) * s ** 2 + (3 * b - a - 3 * c + d) * s ** 3), np.interp(t, np.arange(len(values)), values)


def tube(heap, mid, wide, sides, rng, rough=0.0, colour=None, flat=1.0):
    """A pipe along a line. t: round it in metres, along it in metres."""
    along = unit(np.gradient(mid, axis=0))
    side = unit(np.cross(along, [0.31, 0.02, 0.95]))
    up = np.cross(side, along)
    a = np.arange(sides + 1) / sides * 2 * np.pi
    r = wide[:, None] * (1 + rough * rng.normal(size=(len(mid), sides + 1)))
    r[:, -1] = r[:, 0]
    way = side[:, None] * np.cos(a)[None, :, None] + up[:, None] * np.sin(a)[None, :, None] * flat
    v = mid[:, None] + way * r[..., None]
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]
    t = np.stack(np.broadcast_arrays(a[None] / (2 * np.pi), long[:, None]), -1)
    i, j = np.meshgrid(np.arange(len(mid) - 1), np.arange(sides), indexing="ij")
    k, w = (i * (sides + 1) + j).ravel(), sides + 1
    c = np.ones((len(mid), sides + 1, 4)) if colour is None else np.broadcast_to(np.asarray(colour, float).reshape(-1, 1, 4), (len(mid), sides + 1, 4))
    heap.add(v, unit(way), t, c, np.concatenate([np.c_[k, k + w, k + 1], np.c_[k + 1, k + w, k + w + 1]]))


def rib(foot, turn, rise, sink, long, many, rng):
    """The middle of a leaf: it leaves the crown at an angle and bends down under its weight."""
    s = np.linspace(0, 1, many)
    way = rise - sink * s ** 1.35
    turn = turn + rng.normal(0, 0.10) * s ** 2
    step = np.c_[np.cos(way) * np.cos(turn), np.sin(way), np.cos(way) * np.sin(turn)] * (long / (many - 1))
    return foot + np.r_[np.zeros((1, 3)), np.cumsum(step[:-1], 0)]


def leaf(heap, mid, own, age, rng, pairs, dead=False):
    """Every leaflet, each with a fold along its middle that the shader draws, bent and hanging a little."""
    many = len(mid)
    long = np.linalg.norm(np.diff(mid, axis=0), axis=1).sum()
    along = unit(np.gradient(mid, axis=0))
    side = unit(np.cross(along, UP) + 1e-6)
    up = unit(np.cross(side, along))
    s = np.linspace(0, 1, many)
    wide = np.interp(s, [0, 0.12, 1], [0.045, 0.026, 0.004]) * (0.75 if dead else 1)
    tube(heap, mid, wide, 3, rng, colour=np.c_[np.full(many, own), np.zeros(many), s, np.full(many, age)], flat=0.6)
    at = 0.13 + 0.87 * (np.arange(pairs) + 0.5) / pairs
    # torn by the wind: some are missing, more on old leaves
    for e in (-1, 1):
        k = at + rng.normal(0, 0.25 / pairs, pairs)
        k = k[rng.random(pairs) > (0.45 if dead else 0.02 + 0.10 * age ** 3)]
        k = np.clip(k, 0.12, 0.995)
        n = len(k)
        pick = lambda a: np.stack([np.interp(k, s, a[:, x]) for x in range(3)], 1)
        p, w, q, u = pick(mid), unit(pick(along)), unit(pick(side)) * e, unit(pick(up))
        size = long * 0.185 * (0.42 + 0.58 * np.sin(np.pi * np.clip(k * 0.86 + 0.13, 0, 1)) ** 0.8) * rng.uniform(0.86, 1.1, n)
        lean = np.radians(np.interp(k, [0.12, 0.5, 1.0], [72, 52, 20])) + rng.normal(0, 0.07, n)
        lift = np.radians(np.interp(age, [0, 0.4, 1.0], [34, 20, -8])) + rng.normal(0, 0.09, n)
        fall = np.interp(age, [0, 0.5, 1], [0.16, 0.34, 0.62]) * rng.uniform(0.7, 1.35, n) + (0.5 if dead else 0)
        out = unit(w * np.cos(lean)[:, None] + (q * np.cos(lift)[:, None] + u * np.sin(lift)[:, None]) * np.sin(lean)[:, None])
        broad = 0.0225 * (long / 5.2) * rng.uniform(0.85, 1.15, n) * (0.55 if dead else 1) * np.interp(k, [0.12, 0.3, 1], [0.8, 1.05, 0.6])
        over = unit(np.cross(out, np.cross(w, out) + 1e-9))      # across the leaflet: along the rib as far as may be
        twist = rng.normal(0, 0.28, n)[:, None]
        nn = unit(np.cross(over, out)) * e
        nn = np.where((nn * u).sum(1, keepdims=True) < 0, -nn, nn)
        over = unit(over * np.cos(twist) + nn * np.sin(twist))
        V, N, T, C = [], [], [], []
        for t, b in ((0.0, 0.55), (0.34, 1.0), (0.72, 0.72), (1.0, 0.0)):
            c = p + out * (size * t)[:, None] - UP * (size * fall * t * t)[:, None]
            bent = unit(nn + out * (fall * t * 0.9)[:, None])
            for x in (-1, 1) if b else (0,):
                V.append(c + over * (broad * b * x)[:, None])
                N.append(unit(bent + over * 0.32 * x))
                T.append(np.c_[np.full(n, x * 0.5 + 0.5), np.full(n, t)])
                C.append(np.c_[np.full(n, (own + e * 0.013) % 1), np.full(n, t), k, np.full(n, age)])
        V, N, T, C = (np.stack(a, 1) for a in (V, N, T, C))
        i = (np.arange(n) * 7)[:, None]
        f = np.concatenate([i + np.array(q_) for q_ in ([0, 1, 2], [1, 3, 2], [2, 3, 4], [3, 5, 4], [4, 5, 6])])
        heap.add(V, N, T, C, f)


def strip(heap, mid, own, age, rng, dead=False):
    """The same leaf from afar: two bent bands, one on each side of the rib. t: along it, and across it on its picture."""
    many = 6
    s0 = np.linspace(0, 1, len(mid))
    s = np.linspace(0, 1, many)
    m = np.stack([np.interp(s, s0, mid[:, k]) for k in range(3)], 1)
    long = np.linalg.norm(np.diff(mid, axis=0), axis=1).sum()
    along = unit(np.gradient(m, axis=0))
    side = unit(np.cross(along, UP) + 1e-6)
    up = unit(np.cross(side, along))
    lift = np.radians(np.interp(age, [0, 0.4, 1.0], [30, 14, -14]))
    fall = np.interp(age, [0, 0.5, 1], [0.10, 0.22, 0.42]) + (0.4 if dead else 0)
    wide = long * 0.185
    for e in (-1, 1):
        V, N, T, C = [], [], [], []
        for x in (0.0, 0.55, 1.0):
            out = side * e * np.cos(lift) + up * np.sin(lift)
            V.append(m + out * wide * x - UP * wide * fall * x * x)
            N.append(unit(up + side * e * (fall * x - np.sin(lift)) * 0.8))
            T.append(np.c_[s, np.full(many, 0.5 + 0.5 * x * e)])
            C.append(np.c_[np.full(many, own), np.full(many, x), s, np.full(many, age)])
        i, j = np.meshgrid(np.arange(2), np.arange(many - 1), indexing="ij")
        a = (i * many + j).ravel()
        heap.add(np.concatenate(V), np.concatenate(N), np.concatenate(T), np.concatenate(C), np.concatenate([np.c_[a, a + 1, a + many], np.c_[a + 1, a + many + 1, a + many]]))


def ball(heap, at, r, colour):
    a, b = np.meshgrid(np.linspace(0, 2 * np.pi, 7), np.linspace(0, np.pi, 5), indexing="ij")
    n = np.stack([np.cos(a) * np.sin(b), np.cos(b) * 1.15, np.sin(a) * np.sin(b)], -1).reshape(-1, 3)
    i, j = np.meshgrid(np.arange(6), np.arange(4), indexing="ij")
    k = (i * 5 + j).ravel()
    heap.add(at + n * r, unit(n), np.zeros((len(n), 2)), np.tile(colour, (len(n), 1)), np.concatenate([np.c_[k, k + 1, k + 5], np.c_[k + 1, k + 6, k + 5]]))


def palm(rings, kind):
    """One group: its trunks, its leaves from near and from afar."""
    rng = np.random.default_rng(40 + kind)
    trunk, near, far = Heap(), Heap(), Heap()
    for n, (mid, wide) in enumerate(rings):
        long = np.linalg.norm(np.diff(mid, axis=0), axis=1).sum()
        m, w = line(mid, wide, 34)
        s = np.linspace(0, 1, len(m))
        up = s * long
        w = w * 0.74 * (1 + 0.42 * np.exp(-np.maximum(up - 0.5, 0) / 0.55)) + 0.02 * np.sin(up * 1.7 + n + kind)      # as thick as the sides of the old one, a foot of roots
        w[-3:] *= [1.12, 1.35, 1.2]                         # old stumps of leaves below the crown
        # it does not stand like a pole: a slow bend, nought at both ends
        bend = np.sin(np.pi * s)[:, None] * np.c_[np.sin(3.1 * s + kind + n), np.zeros(len(s)), np.cos(2.3 * s + 2 * kind + n)] * 0.18
        shade = np.interp(s, [0, 0.05, 0.8, 0.97, 1], [0.55, 1, 1, 0.55, 0.35])
        tube(trunk, m + bend, w, 12, rng, 0.018, np.c_[shade, np.full(len(s), wide[-1]), s, np.ones(len(s))])
        top, tall = m[-1], long / 20.5
        size = 5.6 * (0.80 + 0.25 * tall) * rng.uniform(0.94, 1.06)
        count, first = int(23 + rng.integers(0, 5)), rng.random() * 7
        for k in range(count):
            age = (k + 0.5) / count
            turn = first + k * 2.39996 + rng.normal(0, 0.12)
            rise = np.radians(np.interp(age, [0, 0.25, 0.6, 1], [82, 58, 24, -22]) + rng.normal(0, 5))
            sink = np.radians(np.interp(age, [0, 0.3, 1], [22, 52, 68]) * rng.uniform(0.8, 1.25))
            reach = size * np.interp(age, [0, 0.12, 0.3, 1], [0.5, 0.8, 1.0, 0.95]) * rng.uniform(0.9, 1.08)
            foot = top + np.array([np.cos(turn), 0, np.sin(turn)]) * w[-1] * 0.6 + UP * (0.38 - 0.5 * age)
            mid_ = rib(foot, turn, rise, sink, reach, 14, rng)
            own = rng.random()
            leaf(near, mid_, own, age * 0.86, rng, 58)
            strip(far, mid_, own, age * 0.86, rng)
        for k in range(int(rng.integers(3, 7))):           # dead ones hang down along the trunk
            turn = rng.random() * 7
            foot = top + np.array([np.cos(turn), 0, np.sin(turn)]) * w[-1] * 0.9 - UP * rng.uniform(0.25, 0.6)
            mid_ = rib(foot, turn, np.radians(rng.uniform(-48, -25)), np.radians(rng.uniform(35, 55)), size * rng.uniform(0.55, 0.85), 10, rng)
            leaf(near, mid_, rng.random(), 1.0, rng, 34, True)
            strip(far, mid_, rng.random(), 1.0, rng, True)
        for k in range(int(rng.integers(5, 10))):           # nuts
            turn = rng.random() * 7
            ball(near, top + np.array([np.cos(turn), 0, np.sin(turn)]) * rng.uniform(0.24, 0.42) - UP * rng.uniform(0.25, 0.65), rng.uniform(0.09, 0.13), [rng.random() * 0.2, 0.0, 0.0, 0.55 + 0.35 * rng.random()])
    return trunk.done(), near.done(), far.done()


def picture():
    """A leaf from above, for the strips: how much of a dot it covers, its fold and shade. 1024 along, 512 across, twice as fine and then evened out."""
    rng = np.random.default_rng(9)
    wide, high = 2048, 1024
    cover, light = np.zeros((high, wide), np.float32), np.zeros((high, wide), np.float32)
    y, x = np.mgrid[0:high, 0:wide].astype(np.float32)
    rows = np.abs(y - high / 2)
    stalk = rows < np.interp(x[0], [0, wide * 0.12, wide], [9, 6, 1.5])[None]
    cover[stalk], light[stalk] = 1, 0.95
    pairs = 58
    for e in (-1, 1):
        for k in range(pairs):
            t = 0.13 + 0.87 * (k + 0.5) / pairs + rng.normal(0, 0.25 / pairs)
            size = (0.42 + 0.58 * np.sin(np.pi * np.clip(t * 0.86 + 0.13, 0, 1)) ** 0.8) * rng.uniform(0.86, 1.1) * high * 0.49
            lean = np.radians(np.interp(t, [0.12, 0.5, 1.0], [72, 52, 20])) + rng.normal(0, 0.07)
            # along the leaf a dot is 5.4 mm of 5.6 m, across it 2.0 mm of 1.04 m on either side
            sx, sy = 1.0 * 0.185 / 0.5 * wide / high, 1.0
            a = np.array([t * wide, high / 2])
            b = a + np.array([np.cos(lean) * size * sx * 0.5, np.sin(lean) * size * sy * e])
            d = b - a
            x0, x1 = int(max(min(a[0], b[0]) - 14, 0)), int(min(max(a[0], b[0]) + 14, wide))
            y0, y1 = int(max(min(a[1], b[1]) - 14, 0)), int(min(max(a[1], b[1]) + 14, high))
            px, py = x[y0:y1, x0:x1] - a[0], y[y0:y1, x0:x1] - a[1]
            u = (px * d[0] + py * d[1]) / (d @ d)
            off = np.abs(px * d[1] - py * d[0]) / np.sqrt(d @ d)
            broad = 11.5 * np.interp(u, [0, 0.34, 0.72, 1.0], [0.55, 1, 0.72, 0.0]) * np.interp(t, [0.12, 0.3, 1], [0.8, 1.05, 0.6])
            on = (off < broad) & (u >= 0) & (u <= 1)
            cover[y0:y1, x0:x1][on] = 1
            light[y0:y1, x0:x1][on] = ((0.62 + 0.3 * np.clip(off / np.maximum(broad, 1), 0, 1)) * rng.uniform(0.82, 1.12) * (0.75 + 0.35 * u))[on]
    half = lambda a: a.reshape(high // 2, 2, wide // 2, 2).mean((1, 3))
    c = half(cover)
    l = half(light) / np.maximum(c, 1e-3)
    for _ in range(12):                                    # nothing dark at the rims
        empty = c < 0.02
        if not empty.any():
            break
        s = sum(np.roll(l * ~empty, k, a) for a in (0, 1) for k in (1, -1))
        m = sum(np.roll((~empty).astype(np.float32), k, a) for a in (0, 1) for k in (1, -1))
        l = np.where(empty & (m > 0), s / np.maximum(m, 1), l)
        c = np.where(empty & (m > 0), 0.021, c)
    c = np.where(c < 0.022, 0, c)
    g = np.clip(l, 0, 1)
    return Image.fromarray((np.dstack([g, g, g, np.clip(c, 0, 1)]) * 255 + 0.5).astype(np.uint8), "RGBA")


def write(path, parts):
    """parts: name -> (v, n, t, c, f)."""
    out = people.File.__new__(people.File)
    out.blob = bytearray()
    out.doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": []}
    for name, (v, n, t, c, f) in parts.items():
        a = {"POSITION": out.add(v.astype(np.float32), "VEC3", 34962), "NORMAL": out.add(n.astype(np.float32), "VEC3", 34962), "TEXCOORD_0": out.add(t.astype(np.float32), "VEC2", 34962),
             "COLOR_0": out.add(np.clip(c, 0, 1).astype(np.float32), "VEC4", 34962)}
        out.doc["meshes"].append({"name": name, "primitives": [{"attributes": a, "indices": out.add(f.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)}]})
        out.doc["nodes"].append({"name": name, "mesh": len(out.doc["meshes"]) - 1})
        out.doc["scenes"][0]["nodes"].append(len(out.doc["nodes"]) - 1)
    out.write(path)


def palms():
    rings = trunks(Level(os.path.join(HERE, "content", MAPS[0], "level.gltf")))
    parts = {}
    for kind in range(3):
        for title, p in zip(("trunk", "near", "far"), palm(rings, kind)):
            parts["palm%d_%s" % (kind, title)] = p
    return parts


def fewer(v, f, cell):
    """Corners in the same box become one; what is flat then goes."""
    key = np.floor(v / cell).astype(np.int64)
    _, i = np.unique(key, axis=0, return_inverse=True)
    i = i.reshape(-1)
    many = np.bincount(i)
    p = np.stack([np.bincount(i, v[:, k]) for k in range(3)], 1) / many[:, None]
    g = i[f]
    g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]
    _, first = np.unique(np.sort(g, 1), axis=0, return_index=True)
    g = g[first]
    n = np.zeros_like(p)
    c = np.cross(p[g[:, 1]] - p[g[:, 0]], p[g[:, 2]] - p[g[:, 0]])
    for k in range(3):
        np.add.at(n, g[:, k], c)
    used, g = np.unique(g, return_inverse=True)
    return p[used], unit(n[used]), g.reshape(-1, 3)


def pieces(v, f):
    """Which loose part each triangle belongs to."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    u, w = np.unique(np.round(v, 4), axis=0, return_inverse=True)
    g = w.reshape(-1)[f]
    many, of = connected_components(coo_matrix((np.ones(len(g) * 2, np.int8), (np.r_[g[:, 0], g[:, 1]], np.r_[g[:, 1], g[:, 2]])), shape=(len(u), len(u))), directed=False)
    return np.unique(of[g[:, 0]], return_inverse=True)[1].reshape(-1)


STEPS = [(12000, 1.85, 0.19, 300), (3400, 2.85, 0.34, 60), (950, 4.7, 0.6, 14), (240, 8.6, 1.1, 3)]      # leaves, how much larger, boxes of the wood (m), how many loose branches


def canopy():
    """The tall tree at four distances."""
    g = Level(os.path.join(HERE, "content/free/raw/jacaranda_tree/jacaranda_tree.gltf"))
    d, got = g.doc, {}
    for node in d["nodes"]:
        for p in d["meshes"][node["mesh"]]["primitives"] if "mesh" in node else []:
            m = matrix(node)
            got[d["materials"][p["material"]]["name"].rsplit("_", 1)[1]] = (g.read(p["attributes"]["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3], g.read(p["attributes"]["TEXCOORD_0"]).astype(float), g.read(p["indices"]).reshape(-1, 3).astype(int))
    # each leaf as a flat card: where the corners of its box on the picture lie in the world
    v, t, f = got["leaves"]
    of = pieces(v, f)
    many = of.max() + 1
    part = np.zeros(len(v), int)
    part[f.reshape(-1)] = np.repeat(of, 3)
    used = np.zeros(len(v), bool)
    used[f.reshape(-1)] = True
    v, t, part = v[used], t[used], part[used]
    count = np.bincount(part, minlength=many)[:, None]
    mean = lambda a: np.stack([np.bincount(part, a[:, k], many) for k in range(a.shape[1])], 1) / count
    vm, tm = mean(v), mean(t)
    dv, dt = v - vm[part], t - tm[part]
    A = np.stack([np.bincount(part, dt[:, a] * dt[:, b], many) for a in range(2) for b in range(2)], 1).reshape(-1, 2, 2) + np.eye(2) * 1e-9
    B = np.stack([np.bincount(part, dt[:, a] * dv[:, b], many) for a in range(2) for b in range(3)], 1).reshape(-1, 2, 3)
    M = np.linalg.solve(A, B)                              # metres for a step on the picture
    lo, hi = np.full((many, 2), 9.0), np.full((many, 2), -9.0)
    np.minimum.at(lo, part, t), np.maximum.at(hi, part, t)
    middle = np.array([0.0, np.median(vm[:, 1]) - 1.5, 0.0])
    rng = np.random.default_rng(3)
    order = rng.permutation(many)
    parts = {}
    bv, _, bf = got["branches"]
    bof = pieces(bv, bf)
    size = np.bincount(bof)
    large = np.argsort(-size)
    for step, (leaves, more, cell, boughs) in enumerate(STEPS):
        k = order[:leaves]
        heap = Heap()
        c = np.stack([np.c_[lo[k, 0], lo[k, 1]], np.c_[hi[k, 0], lo[k, 1]], np.c_[lo[k, 0], hi[k, 1]], np.c_[hi[k, 0], hi[k, 1]]], 1)
        p = vm[k][:, None] + np.einsum("nca,nab->ncb", c - tm[k][:, None], M[k]) * more
        flat = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))
        way = unit(vm[k] - middle)
        flat = np.where((flat * way).sum(1, keepdims=True) < 0, -flat, flat)
        n = unit(flat * 0.45 + way)                          # a crown is lit as a whole, not each leaf for itself
        inner = np.linalg.norm((vm[k] - middle) / np.array([11.0, 8.0, 9.5]), axis=1)
        col = np.c_[rng.random(leaves), np.clip(inner, 0, 1), np.clip((vm[k][:, 1] - 3) / 16, 0, 1), np.full(leaves, 0.4)]
        i = np.arange(leaves)[:, None] * 4
        heap.add(p, np.repeat(n[:, None], 4, 1), c, np.repeat(col[:, None], 4, 1), np.concatenate([i + [0, 1, 2], i + [1, 3, 2]]))
        parts["canopy%d_leaves" % step] = heap.done()
        wood = Heap()
        for (wv, _, wf), box in ((got["trunk"], cell), ((bv, None, bf[np.isin(bof, large[:boughs])]), cell * 0.6)):
            a, b, e = fewer(wv, wf, box)
            up = np.clip(a[:, 1] / 4, 0, 1)
            wood.add(a, b, np.c_[np.arctan2(b[:, 0], b[:, 2]) / 6.2832, a[:, 1]], np.c_[0.55 + 0.45 * up, up, up, np.ones(len(a))], e)
        parts["canopy%d_wood" % step] = wood.done()
    return parts


def draw(parts, size=900, tall=30.0, at=(0, 12, 0), turn=0.4, tilt=0.0, fill=None):
    """Drawings by dots: every triangle is strewn with points, the nearest one counts. parts: [(v, n, colour (3), f, t or None, picture or None)]."""
    far, out = np.full(size * size, -1e9), np.tile(np.array([0.10, 0.12, 0.17]), (size * size, 1))
    c, s = np.cos(turn), np.sin(turn)
    r = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
    ct, st = np.cos(tilt), np.sin(tilt)
    r = np.array([[1, 0, 0], [0, ct, -st], [0, st, ct]]) @ r
    rng = np.random.default_rng(1)
    sun = unit(np.array([0.5, 0.75, 0.55]))
    for v, n, colour, f, t, pic in parts:
        p, m = (v - np.array(at)) @ r.T, n @ r.T
        k = size / tall
        area = np.linalg.norm(np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]]), axis=1) * k * k / 2
        many = np.clip(np.ceil(area * 1.6 + 1.5), 1, 60000).astype(int)
        i = np.repeat(np.arange(len(f)), many)
        for part in np.array_split(i, len(i) // 3000000 + 1):
            a, b = rng.random((2, len(part)))
            turn_ = a + b > 1
            a, b = np.where(turn_, 1 - a, a)[:, None], np.where(turn_, 1 - b, b)[:, None]
            mix = lambda x: x[f[part, 0]] * (1 - a - b) + x[f[part, 1]] * a + x[f[part, 2]] * b
            q, nn, col = mix(p), unit(mix(m)), mix(colour)
            if pic is not None:
                uv = mix(t)
                px = pic[np.clip((uv[:, 1] * pic.shape[0]).astype(int), 0, pic.shape[0] - 1), np.clip((uv[:, 0] * pic.shape[1]).astype(int), 0, pic.shape[1] - 1)]
                on = px[:, 3] > 0.4
                q, nn, col = q[on], nn[on], (col * px[:, :3])[on]
            x, y = (q[:, 0] * k + size / 2).astype(int), (size / 2 - q[:, 1] * k).astype(int)
            on = (x >= 0) & (x < size) & (y >= 0) & (y < size)
            to, z = (y * size + x)[on], q[on, 2]
            order = np.argsort(z)
            to, z, nn, col = to[order], z[order], nn[on][order], col[on][order]
            last = np.r_[to[1:] != to[:-1], True] if len(to) else np.zeros(0, bool)
            best = np.full(size * size, -1e9)
            np.maximum.at(best, to, z)
            win = (z >= best[to]) & (z > far[to])
            facing = np.where(nn[:, 2:] < 0, -nn, nn)
            l = 0.30 + 0.55 * np.clip(facing @ sun, 0, 1) + 0.25 * np.clip(facing[:, 1], 0, 1) * 0.6 + 0.12 * np.clip(-(facing @ sun), 0, 1)
            out[to[win]] = np.clip(col[win] * l[win, None] * 2.4, 0, 1)
            far[to[win]] = z[win]
    return Image.fromarray((np.clip(out, 0, 1).reshape(size, size, 3) ** 0.45 * 255).astype(np.uint8))


def leaf_colour(c):
    """As the shader has it, for the drawings."""
    own, tip, out, age = c.T
    g = np.array([0.075, 0.125, 0.032]) * (1 - soft(age, 0.05, 0.4))[:, None] + np.array([0.035, 0.075, 0.022]) * soft(age, 0.05, 0.4)[:, None]
    old = soft(age, 0.72, 0.86)[:, None]
    g = g * (1 - old * 0.6) + np.array([0.10, 0.095, 0.03]) * old * 0.6
    dead = (age > 0.93)[:, None]
    return np.where(dead, np.array([0.115, 0.075, 0.04]), g) * (0.8 + 0.4 * ((own * 7.3) % 1))[:, None]


if __name__ == "__main__":
    look = sys.argv[2] if sys.argv[1:2] == ["look"] else None
    if look and "canopy" in sys.argv:
        from PIL import ImageFilter
        parts = canopy()
        raw = os.path.join(HERE, "content/free/raw/jacaranda_tree")
        pic = np.dstack([(np.asarray(Image.open(raw + "/textures/jacaranda_tree_leaves_diff_1k.jpg").convert("RGB")) / 255.0) ** 2.2, np.asarray(Image.open(raw + "/alpha_leaves_alpha.png").convert("L").resize((1024, 1024))) / 255.0])
        sheet = Image.new("RGB", (2700, 900))
        for i in range(3):
            a, b = parts["canopy%d_wood" % i], parts["canopy%d_leaves" % i]
            sheet.paste(draw([(a[0], a[1], np.array([0.13, 0.11, 0.085]) * a[3][:, :1], a[4], None, None), (b[0], b[1], np.repeat(0.35 + 0.45 * b[3][:, 1:2] ** 2, 3, 1), b[4], b[2], pic)], tall=25, at=(0, 9.5, 0)), (900 * i, 0))
        sheet.save(os.path.join(look, "canopy.jpg"), quality=90)
        print({k: len(p[4]) for k, p in parts.items()})
        raise SystemExit
    parts = palms()
    if look:
        pic = np.asarray(picture()).astype(float) / 255
        bark = lambda c: np.array([0.16, 0.135, 0.105]) * c[:, :1]
        rows = []
        for kind in (0, 1):
            a, b, c = (parts["palm%d_%s" % (kind, k)] for k in ("trunk", "near", "far"))
            trunk = (a[0], a[1], bark(a[3]), a[4], None, None)
            rows.append(draw([trunk, (b[0], b[1], leaf_colour(b[3]), b[4], None, None)], at=(3, 11, 5)))
            rows.append(draw([trunk, (c[0], c[1], leaf_colour(c[3]), c[4], c[2], pic)], at=(3, 11, 5)))
        b = parts["palm0_near"]
        a = parts["palm0_trunk"]
        rows.append(draw([(a[0], a[1], bark(a[3]), a[4], None, None), (b[0], b[1], leaf_colour(b[3]), b[4], None, None)], tall=9, at=(-0.4, 20, 0), tilt=-0.25))
        rows.append(picture().convert("RGBA").resize((900, 450)).convert("RGB").resize((900, 900)))
        sheet = Image.new("RGB", (2700, 1800))
        for i, r in enumerate(rows):
            sheet.paste(r, (900 * (i % 3), 900 * (i // 3)))
        sheet.save(os.path.join(look, "palms.jpg"), quality=90)
    else:
        write(os.path.join(HERE, "content/palms.glb"), parts)
        picture().save(os.path.join(HERE, "content/palm_leaf.png"))
        if os.path.exists(os.path.join(HERE, "content/free/raw/jacaranda_tree")):
            tall = canopy()
            write(os.path.join(HERE, "content/free/canopy.glb"), tall)
            parts.update(tall)
    print({k: len(p[4]) for k, p in parts.items()})
