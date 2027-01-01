#!/usr/bin/env python3
"""The fleet of the Prologue, built plate by plate: the mothership of Anubis and a Ha'tak. The disc has only a small model of the first (2,000 triangles),
made to hang far away, and none of the second.

    .venv/bin/python tools/fleet.py [--out content/prologue] [flagship hatak plating]

Writes flagship.glb and hatak.glb, and the plating their hulls share (content/hd/Prologue.plating_d.png: red, green: slope, blue: how light, alpha: windows).
A hull is a few simple surfaces. Each is a function from two lengths along it and a height above it to a place; cut() divides it into plates of all sizes and
plates() raises every plate a little differently. What shape a ship has is after the show; plates, sizes and marks are our own.
Vertex colour: red: how light the plate is, green: how many of its windows are lit, blue: gold instead of steel, alpha: glow. A unit is a metre of the
Prologue's space, where everything is a tenth of its size.
"""
import argparse
import json
import math
import os
import struct

import numpy as np
from PIL import Image
from scipy import ndimage

TAU = math.tau


class Hull:
    def __init__(self, seed):
        self.r = np.random.default_rng(seed)
        self.p, self.n, self.u, self.c, self.count = [], [], [], [], 0

    def quads(self, corners, uv, colour):
        """Flat pieces: corners (n, 4, 3) seen from where they turn left, uv (n, 4, 2), colour (n, 4)."""
        a, b = corners[:, 2] - corners[:, 0], corners[:, 3] - corners[:, 1]
        n = np.cross(a, b)
        l = np.linalg.norm(n, axis=1, keepdims=True)
        good = l[:, 0] > 1e-7
        corners, uv, n, colour = corners[good], uv[good], (n / np.maximum(l, 1e-9))[good], colour[good]
        self.p.append(corners.reshape(-1, 3))
        self.n.append(np.repeat(n, 4, 0))
        self.u.append(uv.reshape(-1, 2))
        self.c.append(np.repeat(colour, 4, 0))
        self.count += len(corners)

    # ---- plates on a surface

    def cut(self, size, large, small, wild=0.25, shape=2.4):
        """Divides a rectangle again and again until no piece is wider than `large`; some stop earlier, none gets narrower than `small`. (n, 4): from, to."""
        todo, done = [(0.0, 0.0, size[0], size[1])], []
        while todo:
            x0, y0, x1, y1 = todo.pop()
            w, h = x1 - x0, y1 - y0
            limit = large * (1.0 + wild * self.r.uniform(-1, 3))
            if max(w, h) < limit and max(w, h) / max(min(w, h), 1e-6) < shape * 1.6 or max(w, h) < 2 * small:
                done.append((x0, y0, x1, y1))
                continue
            t = self.r.choice([0.5, 0.5, 1 / 3, 2 / 3, 0.25, 0.75])
            across = w > h if max(w, h) / max(min(w, h), 1e-6) > 1.25 else self.r.random() < 0.5
            if across:
                m = x0 + max(small, min(w - small, w * t)) if w > 2 * small else x0 + w / 2
                todo += [(x0, y0, m, y1), (m, y0, x1, y1)]
            else:
                m = y0 + max(small, min(h - small, h * t)) if h > 2 * small else y0 + h / 2
                todo += [(x0, y0, x1, m), (x0, m, x1, y1)]
        return np.array(done)

    def plates(self, f, cells, heights, seam=0.03, bevel=0.03, light=(0.55, 1.0), windows=0.0, gold=0.0, glow=0.0, bend=0.0, skip=0.0, sides=True, base=0.0):
        """f(u, v, h) gives places. Each cell becomes a plate with slanted edges, its height one of `heights`. `bend`: the longest straight piece along u."""
        cells = np.asarray(cells, float)
        if skip:
            cells = cells[self.r.random(len(cells)) >= skip]
        if bend:
            out = []
            for x0, y0, x1, y1 in cells:
                n = max(1, int(math.ceil((x1 - x0) / bend)))
                out += [(x0 + (x1 - x0) * i / n, y0, x0 + (x1 - x0) * (i + 1) / n, y1, i == 0, i == n - 1) for i in range(n)]
            group = np.concatenate([[k] * max(1, int(math.ceil((c[2] - c[0]) / bend))) for k, c in enumerate(cells)]) if len(cells) else np.zeros(0, int)
            parts = np.array(out)
        else:
            parts, group = np.hstack([cells, np.ones((len(cells), 2))]), np.arange(len(cells))
        if not len(parts):
            return
        n = len(cells)
        h = self.r.choice(np.asarray(heights, float), n) * self.r.uniform(0.85, 1.15, n)
        shade = self.r.uniform(light[0], light[1], n) * np.where(self.r.random(n) < 0.12, 0.62, 1.0)
        lit = np.where(self.r.random(n) < windows, self.r.uniform(0.35, 1.0, n), 0.0)
        move, turned = self.r.uniform(0, 64, (n, 2)), self.r.random(n) < 0.5
        h, shade, lit, move, turned = h[group], shade[group], lit[group], move[group], turned[group]
        x0, y0, x1, y1 = parts[:, 0], parts[:, 1], parts[:, 2], parts[:, 3]
        first, last = parts[:, 4] > 0.5, parts[:, 5] > 0.5
        s = np.minimum(seam, np.minimum(x1 - x0, y1 - y0) * 0.2)
        b = np.minimum(np.minimum(bevel, h * 0.8), np.minimum(x1 - x0, y1 - y0) * 0.2)
        lo = [x0 + s * first, y0 + s, x1 - s * last, y1 - s]
        hi = [lo[0] + b * first, lo[1] + b, lo[2] - b * last, lo[3] - b]
        colour = np.stack([shade, lit, np.full(len(h), gold), np.full(len(h), glow)], 1)

        def ring(q, z):
            us, vs = np.stack([q[0], q[2], q[2], q[0]], 1), np.stack([q[1], q[1], q[3], q[3]], 1)
            uv = np.stack([us, vs], -1) + move[:, None]
            uv = np.where(turned[:, None, None], uv[..., ::-1], uv)
            return f(us, vs, np.repeat(z[:, None], 4, 1)), uv
        top, uvt = ring(hi, h + base)
        mid, uvm = ring(lo, h - b + base)
        low, uvl = ring(lo, np.full(len(h), base) - 0.01)
        self.quads(top, uvt, colour)
        edge = colour * np.array([1.12, 0, 1, 1])
        side = colour * np.array([0.8, 0, 1, 1])
        for i, on in ((0, None), (1, last), (2, None), (3, first)):
            j = (i + 1) % 4
            k = np.arange(len(h)) if on is None else np.nonzero(on)[0]
            self.quads(np.stack([mid[k, i], mid[k, j], top[k, j], top[k, i]], 1), np.stack([uvm[k, i], uvm[k, j], uvt[k, j], uvt[k, i]], 1), edge[k])
            if sides:
                self.quads(np.stack([low[k, i], low[k, j], mid[k, j], mid[k, i]], 1), np.stack([uvl[k, i], uvl[k, j], uvm[k, j], uvm[k, i]], 1), side[k])

    def sheet(self, f, size, bend=0.0, colour=(0.45, 0.0, 0.0, 0.0), steps=None):
        """The bare surface under the plates."""
        nu = steps[0] if steps else max(1, int(math.ceil(size[0] / bend))) if bend else 1
        nv = steps[1] if steps else 1
        us, vs = np.meshgrid(np.linspace(0, size[0], nu + 1), np.linspace(0, size[1], nv + 1), indexing="ij")
        p, uv = f(us, vs, np.zeros_like(us)), np.stack([us, vs], -1)
        pick = lambda a: np.stack([a[:-1, :-1], a[1:, :-1], a[1:, 1:], a[:-1, 1:]], 2).reshape(-1, 4, a.shape[-1])
        self.quads(pick(p), pick(uv), np.tile(np.array(colour, float), (nu * nv, 1)))

    def skin(self, f, size, large, small, heights, bend=0.0, steps=None, wild=0.25, **how):
        self.sheet(f, size, bend, steps=steps, colour=(0.42, 0.0, how.get("gold", 0.0), 0.0))
        self.plates(f, self.cut(size, large, small, wild), heights, bend=bend, **how)

    # ---- simple bodies

    def box(self, at, x, y, z, large=0.8, small=0.18, heights=(0.02, 0.05, 0.09), faces="xXyYzZ", taper=(1.0, 1.0), **how):
        """A box round `at`; x, y, z are half its sides as vectors (right-handed). `taper`: how wide and high its far end (+z) is against the near one."""
        at, x, y, z = [np.asarray(a, float) for a in (at, x, y, z)]
        if np.cross(x, y) @ z < 0:                           # else it would be inside out
            x, faces = -x, faces.translate(str.maketrans("xX", "Xx"))
        k = lambda i, j, l: at + x * i * (taper[0] if l > 0 else 1) + y * j * (taper[1] if l > 0 else 1) + z * l
        sides = {"X": [k(1, -1, 1), k(1, -1, -1), k(1, 1, -1), k(1, 1, 1)], "x": [k(-1, -1, -1), k(-1, -1, 1), k(-1, 1, 1), k(-1, 1, -1)],
                 "Y": [k(-1, 1, 1), k(1, 1, 1), k(1, 1, -1), k(-1, 1, -1)], "y": [k(-1, -1, -1), k(1, -1, -1), k(1, -1, 1), k(-1, -1, 1)],
                 "Z": [k(-1, -1, 1), k(1, -1, 1), k(1, 1, 1), k(-1, 1, 1)], "z": [k(1, -1, -1), k(-1, -1, -1), k(-1, 1, -1), k(1, 1, -1)]}
        for s in faces:
            self.face(sides[s], large, small, heights, **how)

    def face(self, corners, large=0.8, small=0.18, heights=(0.02, 0.05, 0.09), away=None, **how):
        """Plates on a piece with four corners, seen from where they turn left; or from the side that is not towards the place `away`."""
        f, size = flat(facing(corners, away))
        self.skin(f, size, large, small, heights, **how)

    def strip(self, a, b, up, wide, lamps, glow=1.0, size=0.10, gold=0.0):
        """A row of small lights from a to b."""
        a, b, up = [np.asarray(q, float) for q in (a, b, up)]
        way = (b - a) / np.linalg.norm(b - a)
        out = np.cross(way, up / np.linalg.norm(up))
        n = int(np.linalg.norm(b - a) / lamps)
        t = (np.arange(n) + self.r.uniform(0.2, 0.8, n)) * lamps
        t, s = t[self.r.random(n) < 0.72], None
        n = len(t)
        s = self.r.uniform(0.4, 1.3, n) * size
        rows = self.r.integers(0, max(1, int(wide / size / 1.5)), n) * size * 1.5
        mid = a + way * t[:, None] + out * (rows - wide / 2)[:, None] + up / np.linalg.norm(up) * 0.03
        e, g = way * s[:, None] * 0.5, np.broadcast_to(out * size * 0.32, (n, 3))
        self.quads(np.stack([mid - e - g, mid + e - g, mid + e + g, mid - e + g], 1), np.zeros((n, 4, 2)), np.stack([np.ones(n), np.zeros(n), np.full(n, gold), glow * self.r.uniform(0.35, 1.0, n)], 1))

    def write(self, path):
        p, n, u, c = [np.concatenate(a).astype(np.float32) for a in (self.p, self.n, self.u, self.c)]
        c = (np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8)
        i = (np.arange(self.count, dtype=np.uint32)[:, None] * 4 + np.array([0, 1, 2, 0, 2, 3], np.uint32)).ravel()
        blobs, views, at = [], [], 0
        for a, target in ((p, 34962), (n, 34962), (u, 34962), (c, 34962), (i, 34963)):
            b = a.tobytes()
            views.append({"buffer": 0, "byteOffset": at, "byteLength": len(b), "target": target})
            blobs.append(b)
            at += len(b)
        g = {"asset": {"version": "2.0", "generator": "tools/fleet.py"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "hull", "mesh": 0}], "materials": [{"name": "hull"}],
             "meshes": [{"name": "hull", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3}, "indices": 4, "material": 0}]}], "buffers": [{"byteLength": at}], "bufferViews": views,
             "accessors": [{"bufferView": 0, "componentType": 5126, "count": len(p), "type": "VEC3", "min": p.min(0).tolist(), "max": p.max(0).tolist()}, {"bufferView": 1, "componentType": 5126, "count": len(p), "type": "VEC3"},
                           {"bufferView": 2, "componentType": 5126, "count": len(p), "type": "VEC2"}, {"bufferView": 3, "componentType": 5121, "normalized": True, "count": len(p), "type": "VEC4"}, {"bufferView": 4, "componentType": 5125, "count": len(i), "type": "SCALAR"}]}
        j = json.dumps(g).encode()
        j += b" " * (-len(j) % 4)
        with open(path + ".new", "wb") as fh:
            fh.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + at) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", at, 0x004E4942) + b"".join(blobs))
        os.replace(path + ".new", path)
        print("%s: %d triangles, %.1f MB, %s to %s" % (path, len(i) // 3, os.path.getsize(path) / 1e6, p.min(0).round(1), p.max(0).round(1)))


def facing(corners, away):
    c = [np.asarray(q, float) for q in corners]
    if away is not None and np.cross(c[2] - c[0], c[3] - c[1]) @ (sum(c) / 4 - np.asarray(away, float)) < 0:
        c = [c[1], c[0], c[3], c[2]]
    return c


def flat(corners):
    """The surface of four corners (from the first, to the second is u, to the last is v), and how large it is."""
    a, b, c, d = [np.asarray(q, float) for q in corners]
    n = np.cross(c - a, d - b)
    n /= np.linalg.norm(n)
    w, h = (np.linalg.norm(b - a) + np.linalg.norm(c - d)) / 2, (np.linalg.norm(d - a) + np.linalg.norm(c - b)) / 2

    def f(u, v, z):
        s, t = (u / w)[..., None], (v / h)[..., None]
        return a * (1 - s) * (1 - t) + b * s * (1 - t) + c * s * t + d * (1 - s) * t + n * z[..., None]
    return f, (w, h)


def round_(r0, y0, r1, y1, a0=0.0, a1=TAU):
    """A piece of a cone round the middle, u along the turn, v from (r0, y0) to (r1, y1); seen from the side that is up, or outside, if r goes down or y up."""
    long_ = math.hypot(r1 - r0, y1 - y0)
    nr, ny = (y1 - y0) / long_, -(r1 - r0) / long_
    mid = max(r0, r1)

    def f(u, v, z):
        a, t = a0 + u / mid, v / long_
        r, y = r0 + (r1 - r0) * t + nr * z, y0 + (y1 - y0) * t + ny * z
        return np.stack([r * np.cos(a), y, -r * np.sin(a)], -1)
    return f, ((a1 - a0) * mid, long_)


def polar(r, a, y=0.0):
    return np.array([r * math.cos(a), y, -r * math.sin(a)])


# ---- the mothership of Anubis

def flagship():
    h = Hull(7)
    fine = (0.02, 0.05, 0.09, 0.14)
    sectors = 40
    # the great disc, a low cone: forty sectors, their plates between raised ribs
    for i in range(sectors):
        a0, a1 = TAU * i / sectors, TAU * (i + 1) / sectors
        gap = 0.011
        for r0, y0, r1, y1, large, more in ((29.0, 2.55, 24.6, 3.25, 1.5, fine), (24.4, 3.35, 17.2, 4.45, 1.7, (0.03, 0.07, 0.12, 0.2, 0.3)), (17.0, 4.6, 10.2, 5.7, 1.3, fine)):
            f, size = round_(r0, y0, r1, y1, a0 + gap, a1 - gap)
            h.skin(f, size, large, 0.24, more, bend=1.6, windows=0.05, light=(0.5, 1.0), seam=0.025, bevel=0.035)
        c, s = math.cos(a0), math.sin(a0)
        rib = np.array([c, 0, -s])
        h.box(polar(19.6, a0, 4.12), (0.17 * -s, 0, 0.17 * -c), (0.02, 0.22, 0), rib * 9.4 + np.array([0, -1.55, 0]), 1.6, 0.15, (0.02, 0.05), faces="xXYZ", light=(0.75, 1.1))
        if i % 5 == 2:                                       # some sectors have a raised block across them, as fortifications
            f, size = round_(22.6, 3.62, 19.2, 4.15, a0 + 0.03, a1 - 0.03)
            h.plates(f, h.cut(size, 1.1, 0.3), (0.35, 0.5, 0.7), bend=1.6, windows=0.3)
    f, size = round_(29.1, 2.40, 10.0, 5.58)                 # under the plates, so that nothing shows through between them
    h.sheet(f, size, 1.2, colour=(0.25, 0, 0, 0))
    f, size = round_(12.8, -3.5, 28.2, -0.95)
    h.sheet(f, size, 1.2, colour=(0.25, 0, 0, 0))
    # its edge: a wall with many windows, a step under it, and the wide skirt below
    f, size = round_(29.0, 0.95, 29.15, 2.55)
    h.skin(f, size, 1.3, 0.3, (0.03, 0.08, 0.14), bend=1.2, windows=0.75, light=(0.5, 0.85))
    f, size = round_(29.9, 0.55, 28.9, 0.98)
    h.skin(f, size, 1.4, 0.25, fine, bend=1.2, windows=0.1)
    for k in range(8):                                       # between two arms the skirt has steps, deepest beside the arms
        mid = TAU * (k + 0.5) / 8
        for j, (a, r) in enumerate(((-0.315, 35.0), (-0.225, 33.4), (-0.135, 34.4), (-0.045, 32.6), (0.045, 32.6), (0.135, 34.4), (0.225, 33.4), (0.315, 35.0))):
            a0, a1 = mid + a - 0.043, mid + a + 0.043
            top, low = (0.36, -0.95) if j % 2 == 0 else (0.16, -0.75)
            f, size = round_(r, top, 28.6, top + 0.35, a0, a1)
            h.skin(f, size, 1.2, 0.25, fine, bend=1.6, windows=0.08)
            f, size = round_(r, low, r, top, a0, a1)
            h.skin(f, size, 0.9, 0.2, (0.03, 0.08), bend=1.6, windows=0.55, light=(0.45, 0.8))
            f, size = round_(27.5, low - 0.25, r, low, a0, a1)
            h.skin(f, size, 1.4, 0.3, fine, bend=1.6)
            for e in (a0, a1):                               # the sides of a step
                q = [polar(28.0, e, low), polar(r, e, low), polar(r, e, top), polar(28.0, e, top + 0.35)]
                h.face(q, 1.0, 0.25, (0.03, 0.06), windows=0.2, away=polar(31.0, mid + a))
    # below: sectors again, a ring of lights, a bowl, and the mouth of the great weapon in the middle
    for i in range(sectors):
        a0, a1 = TAU * i / sectors, TAU * (i + 1) / sectors
        for r0, y0, r1, y1 in ((13.2, -3.6, 27.8, -1.1),):
            f, size = round_(r0, y0, r1, y1, a0 + 0.012, a1 - 0.012)
            h.skin(f, size, 1.9, 0.35, (0.03, 0.08, 0.16, 0.3), bend=1.8, windows=0.05)
    f, size = round_(12.4, -4.5, 13.2, -3.6)
    h.skin(f, size, 1.0, 0.25, fine, bend=1.0, windows=0.9)
    f, size = round_(4.6, -5.3, 12.4, -4.5)
    h.skin(f, size, 1.5, 0.3, (0.03, 0.1, 0.22), bend=1.2, windows=0.08)
    f, size = round_(4.4, -4.4, 4.6, -5.3)
    h.sheet(f, size, 0.7)
    f, size = round_(0.01, -4.4, 4.4, -4.4)
    h.sheet(f, size, 0.7, colour=(1.0, 0.0, 1.0, 0.55))
    # the citadel: a drum with windows, a ring of blocks, and four great slopes that lean together
    f, size = round_(10.4, 5.6, 9.9, 6.6)
    h.skin(f, size, 1.0, 0.25, (0.04, 0.09, 0.16), bend=1.0, windows=0.8, light=(0.45, 0.8))
    f, size = round_(9.9, 6.6, 7.0, 7.0)
    h.skin(f, size, 1.0, 0.25, fine, bend=1.0, windows=0.1)
    f, size = round_(8.3, 6.8, 8.1, 7.9)
    h.skin(f, size, 0.8, 0.2, (0.04, 0.1), bend=0.9, windows=0.95, light=(0.4, 0.7))
    f, size = round_(8.0, 7.6, 1.2, 13.2)                    # what is behind them
    h.skin(f, size, 1.0, 0.25, fine, bend=1.0, windows=0.35, light=(0.35, 0.7))
    for k in range(4):
        a = TAU * k / 4 + TAU / 8
        out, side, up = polar(1, a), polar(1, a + TAU / 4), np.array([0, 1.0, 0])
        at = lambda r, s, y: out * r + side * s + up * y
        low, high = 7.75, 13.3
        # one slope: wide below, narrow above, with a raised edge on both sides and a hollow between
        q = [at(9.7, -7.1, low), at(9.7, 7.1, low), at(1.7, 1.45, high), at(1.7, -1.45, high)]
        h.face(q, 1.1, 0.2, fine, windows=0.04, light=(0.5, 1.0))
        for s in (-1, 1):
            b0, b1, t0, t1 = at(9.85, s * 7.15, low), at(9.85, s * 6.1, low), at(1.75, s * 1.5, high + 0.1), at(1.75, s * 0.95, high + 0.1)
            n = np.cross(q[1] - q[0], q[3] - q[0])
            n = n / np.linalg.norm(n) * 0.62
            top = [b1 + n, b0 + n, t0 + n * 0.7, t1 + n * 0.7]
            wall = [b1, b1 + n, t1 + n * 0.7, t1]
            back = [b0 + n, b0, t0, t0 + n * 0.7]
            foot = [b1, b0, b0 + n, b1 + n]
            for piece in (top, wall, back, foot):
                h.face(piece, 0.8, 0.16, (0.02, 0.05), windows=0.0, light=(0.7, 1.1), away=(b0 + b1 + t0 + t1) / 4 + n * 0.4)
            deep = -n / 0.62 * 2.2                           # how thick a slope is: a wall with windows down into the cleft
            h.face([b0 + deep, b0, t0, t0 + deep * 0.5], 0.8, 0.18, (0.03, 0.07), windows=0.5, light=(0.5, 0.85), away=at(4.0, 0, 9.0))
            h.strip(b1 + n * 1.05 + side * s * 0.25, t1 + n * 0.75 + side * s * 0.12, n, 0.30, 0.17, size=0.10)
        # under a slope: its foot, and the wall that leans inward
        h.face([at(8.4, -6.2, low - 0.9), at(8.4, 6.2, low - 0.9), at(9.7, 7.1, low), at(9.7, -7.1, low)], 1.0, 0.2, fine, windows=0.35, away=(0, low + 1, 0))
        # between two slopes a cleft with ledges
        a2 = a + TAU / 8
        for j, (r, y, w) in enumerate(((10.4, 8.0, 2.0), (8.6, 9.2, 1.6), (6.7, 10.4, 1.25), (4.6, 11.6, 0.9))):
            o, s = polar(1, a2), polar(1, a2 + TAU / 4)
            h.box(o * (r - 1.4) + up * (y - 0.6), s * w, up * 0.7, -o * 1.6, 0.8, 0.18, (0.03, 0.08), faces="xXYz", windows=0.6)
    h.box((0, 13.3, 0), (1.5, 0, 0), (0, 0.35, 0), (0, 0, 1.5), 0.6, 0.15, (0.03, 0.08), faces="xXYzZ")
    f, size = round_(0.75, 13.6, 0.08, 15.6)
    h.sheet(f, size, 0.5, colour=(0.9, 0, 0, 0))
    # the eye of the weapon in one slope: a round grille, red behind
    eye(h, polar(1, TAU / 8), 6.0, 10.62)
    for k in range(8):
        arm(h, TAU * k / 8, k)
    return h


def eye(h, out, r, y):
    slope = np.array([out[0] * (13.3 - 7.75), 10.6 - 1.7, out[2] * (13.3 - 7.75)])
    n = slope / np.linalg.norm(slope)
    s = np.cross([0, 1.0, 0], out)
    s /= np.linalg.norm(s)
    t = np.cross(n, s)
    mid = out * r + np.array([0, y, 0]) + n * 0.12

    def disc(r0, r1, z0, z1, colour):
        a = np.linspace(0, TAU, 49)
        ring = lambda q, z: mid + n * z + q * (np.cos(a)[:, None] * s + np.sin(a)[:, None] * t)
        p, q = ring(r0, z0), ring(r1, z1)
        h.quads(np.stack([p[:-1], q[:-1], q[1:], p[1:]], 1), np.zeros((48, 4, 2)), np.tile(np.array(colour, float), (48, 1)))
    disc(0.0, 1.62, 0.02, 0.02, (1.0, 0, 1.0, 0.8))
    disc(1.62, 1.72, 0.02, 0.42, (0.9, 0, 0, 0))
    disc(1.72, 2.05, 0.42, 0.42, (1.0, 0, 0, 0))
    disc(2.05, 2.15, 0.42, -0.2, (0.8, 0, 0, 0))
    for i in range(-4, 5):
        l = math.sqrt(max(0.0, 1.66 ** 2 - (i * 0.34) ** 2))
        for x, z in ((s, t), (t, s)):
            h.box(mid + x * i * 0.34 + n * 0.2, x * 0.055, n * 0.06, np.cross(x, n) * l, 9, 1, (0.0,), faces="xXY")


def arm(h, a, k):
    """One of eight: a long hall that comes out from under the disc, a lower one before it, and a blade."""
    out, side, up = polar(1, a), polar(1, a - TAU / 4), np.array([0, 1.0, 0])      # side, up, out turn the right way round
    fine = (0.02, 0.05, 0.10)

    def hall(r0, r1, wide, low, high, large=1.0, far=1.0, faces="xXyYZ", **how):
        h.box(out * (r0 + r1) / 2 + up * (low + high) / 2, side * wide / 2, up * (high - low) / 2, out * (r1 - r0) / 2, large, 0.2, fine, faces=faces, taper=(far, 1.0), **how)
    hall(24.0, 40.2, 3.9, -0.55, 2.55, 1.2, windows=0.35)
    hall(25.0, 39.4, 2.3, 2.55, 3.1, 1.0, faces="xXYZ", windows=0.25)                 # a second storey
    hall(26.0, 37.8, 0.8, 3.1, 3.45, 0.7, faces="xXYZ", light=(0.8, 1.1))
    for s in (-1, 1):                                        # buttresses down its sides
        for i in range(9):
            r = 26.2 + i * 1.62
            h.box(out * r + side * s * 2.08 + up * 0.75, side * 0.16, up * 1.35, out * 0.24, 0.8, 0.15, (0.02, 0.04), faces="xXYyzZ", light=(0.7, 1.05))
        h.strip(out * 25 + side * s * 1.98 + up * 2.2, out * 39.8 + side * s * 1.98 + up * 2.2, side * s, 0.3, 0.2, size=0.11)
    hall(40.2, 41.0, 4.3, -1.5, 2.9, 0.9, windows=0.3)       # the head of it, taller than the rest
    h.box(out * 40.6 + up * -1.75, side * 1.7, up * 0.3, out * 0.7, 0.7, 0.15, fine, faces="xXyzZ")
    hall(41.0, 45.6, 3.0, -1.45, 0.75, 0.9, windows=0.3)
    hall(41.0, 44.6, 1.7, 0.75, 1.25, 0.8, faces="xXYZ", windows=0.3)
    for s in (-1, 1):
        h.strip(out * 41.2 + side * s * 1.53 + up * 0.3, out * 45.4 + side * s * 1.53 + up * 0.3, side * s, 0.3, 0.2, size=0.11)
        hall_at = out * 43.2 + side * s * 1.7 + up * -0.6
        h.box(hall_at, side * 0.22, up * 0.55, out * 1.5, 0.8, 0.15, (0.02, 0.05), light=(0.7, 1.0))
    hall(45.6, 46.3, 2.3, -1.3, 0.35, 0.8, windows=0.2)
    hall(46.3, 53.6, 1.05, -1.0, -0.35, 0.9, far=0.42, windows=0.12)
    hall(46.3, 51.0, 0.42, -0.35, -0.08, 0.7, far=0.6, faces="xXYZ")


# ---- a Ha'tak

def sweep(h, line, section, large, small, heights, ends=True, **how):
    """A body along a line. `line`: (place, width, top, low) for each station; `section`: corners round it as (across, up) in parts of those, turning left as it comes towards one."""
    line = [(np.asarray(p, float), w, t, l) for p, w, t, l in line]
    rings = []
    for i, (p, w, t, l) in enumerate(line):
        way = line[min(i + 1, len(line) - 1)][0] - line[max(i - 1, 0)][0]
        way = np.array([way[0], 0, way[2]]) / math.hypot(way[0], way[2])
        side = np.cross(way, [0, 1.0, 0])
        rings.append([p + side * w / 2 * x + np.array([0, t * y if y > 0 else l * -y, 0]) for x, y in section])
    n = len(section)
    for i in range(len(rings) - 1):
        for j in range(n):
            k = (j + 1) % n
            q = [rings[i][j], rings[i][k], rings[i + 1][k], rings[i + 1][j]]
            if np.linalg.norm(np.cross(q[2] - q[0], q[3] - q[1])) > 1e-4:
                h.face(q, large, small, heights, away=sum(rings[i] + rings[i + 1]) / (2 * n), **{**how, **({"windows": 0.0} if section[j][1] > 0.8 and section[k][1] > 0.8 else {})})
    if ends:
        for ring, inner in ((rings[0], rings[1]), (rings[-1], rings[-2])):
            m = sum(ring) / n
            for j in range(n):
                a, b = ring[j], ring[(j + 1) % n]
                q = [a, b, (b + m) / 2, (a + m) / 2]
                q2 = [(a + m) / 2, (b + m) / 2, m, m]
                for z in (q, q2):
                    if np.linalg.norm(np.cross(z[2] - z[0], z[3] - z[1])) > 1e-4:
                        h.sheet(*flat(facing(z, sum(inner) / n)))


# corners as one looks back along the way: from lower right, up and over to the left; straight flanks and a flat back
CLAW = [(0.70, -1.0), (1.0, -0.35), (1.0, 0.45), (0.66, 1.0), (-0.66, 1.0), (-1.0, 0.45), (-1.0, -0.35), (-0.70, -1.0)]


def hatak():
    """Three broad shoulders round a golden pyramid, each split into two blunt claws; the way from one shoulder to the next is a low arch."""
    h = Hull(21)
    steel = {"windows": 0.08, "light": (0.42, 1.0), "seam": 0.02, "bevel": 0.035}
    fine = (0.03, 0.07, 0.13, 0.22)
    up = np.array([0, 1.0, 0])
    n = 24
    for i in range(n):                                       # the ring they grow out of, and a dark deck in it
        a0, a1 = TAU * i / n, TAU * (i + 1) / n
        for r0, y0, r1, y1, w in ((11.2, 0.4, 9.2, 2.9, 0.1), (9.2, 2.9, 6.9, 3.2, 0.05), (6.9, 3.2, 6.6, 0.9, 0.7), (10.4, -1.9, 11.2, 0.4, 0.7), (5.0, -2.3, 10.4, -1.9, 0.1), (6.6, 0.9, 3.0, 0.7, 0.4)):
            f, size = round_(r0, y0, r1, y1, a0, a1)
            h.skin(f, size, 1.1, 0.22, fine, bend=1.6, **{**steel, "windows": w})
    for k in range(3):
        a = TAU * k / 3 + TAU / 12
        out, side = polar(1, a), polar(1, a - TAU / 4)
        at = lambda r, x, y=0.0: out * r + side * x + up * y
        # the body of a shoulder, one piece as far as the slot between its claws
        sweep(h, [(at(7.2, 0, 0.5), 11.0, 3.0, -2.6), (at(10.0, 0, 0.5), 14.4, 3.1, -2.7), (at(13.6, 0, 0.35), 15.6, 2.7, -2.4), (at(15.8, 0, 0.2), 15.6, 2.3, -2.1)], CLAW, 1.3, 0.24, fine, **steel)
        h.box(at(10.6, 0, 3.75), side * 2.4, up * 0.45, out * 3.4 - up * 0.45, 1.0, 0.2, fine, taper=(0.55, 0.6), **steel)      # its spine
        h.box(at(10.0, 0, 4.3), side * 1.0, up * 0.35, out * 2.2 - up * 0.3, 0.8, 0.2, fine, taper=(0.5, 0.6), light=(0.8, 1.15))
        for s in (-1, 1):
            # a claw: broad at the root, bent a little outward, its end cut off like a chisel
            line = [(at(14.6, s * 4.9, 0.25), 6.2, 2.45, -2.2), (at(17.4, s * 5.25, 0.05), 5.9, 2.15, -1.95), (at(20.4, s * 5.6, -0.25), 5.2, 1.8, -1.6), (at(23.4, s * 5.75, -0.6), 4.3, 1.4, -1.25), (at(26.0, s * 5.7, -0.95), 3.3, 1.0, -0.9), (at(27.4, s * 5.6, -1.15), 2.5, 0.62, -0.62)]
            sweep(h, line, CLAW, 1.2, 0.22, fine, **steel)
            # armour in long scales over it, each over the root of the next
            for r, x, w, l, t in ((9.4, 4.7, 5.0, 4.6, 3.95), (13.2, 5.0, 5.0, 4.4, 3.45), (16.8, 5.25, 4.5, 4.2, 2.80), (20.2, 5.6, 3.8, 3.8, 2.02), (23.2, 5.75, 3.0, 3.2, 1.22)):
                lean = out * l * 0.5 + side * s * 0.12 - up * 0.42
                h.box(at(r, s * x, t), side * w / 2, up * 0.20, lean, 1.1, 0.2, (0.02, 0.05, 0.09), taper=(0.62, 0.7), light=(0.75, 1.2), bevel=0.04)
                h.box(at(r - 0.3, s * x, t + 0.42), side * w * 0.13, up * 0.20, lean * 0.78, 0.9, 0.15, (0.02, 0.05), taper=(0.5, 0.6), light=(0.55, 0.85))
                for z in (-1, 1):                               # a rib on either side of a scale
                    h.box(at(r, s * x + z * w * 0.36, t + 0.26), side * w * 0.05, up * 0.12, lean * 0.86 - side * z * w * 0.10, 0.9, 0.15, (0.0,), taper=(0.7, 0.7), light=(0.85, 1.2))
            # plates that stand off its flank, a slot between them
            for r, y in ((11.4, 0.9), (15.0, 0.7), (18.4, 0.4), (21.4, 0.05)):
                w = 7.95 if r < 14 else {15.0: 8.15, 18.4: 8.15, 21.4: 8.0}[r]
                h.box(at(r, s * w, y), side * 0.22, up * (0.95 if r < 20 else 0.7), out * 1.35, 0.9, 0.18, (0.03, 0.06), taper=(1.0, 0.75), light=(0.6, 1.05))
            # the end: two short blades with a slot
            for z in (-0.62, 0.62):
                h.box(at(28.0, s * 5.6 + z, -1.2), side * 0.42, up * 0.42, out * 1.3 - up * 0.12, 0.7, 0.15, (0.02, 0.05), taper=(0.6, 0.45), light=(0.6, 1.0))
            for r, x, y in ((12.0, 7.0, 2.75), (18.9, 7.3, 1.55)):
                dome(h, at(r, s * x, y), 0.70)
            for (p, w, t, l), (q, w1, t1, l1) in zip(line[:-1], line[1:]):       # lights along both flanks
                for z in (-1, 1):
                    h.strip(p + side * z * (w / 2 + 0.06), q + side * z * (w1 / 2 + 0.06), side * z, 0.5, 0.26, size=0.11)
        sweep(h, [(at(15.2, 0, 0.1), 4.2, 1.7, -1.6), (at(17.2, 0, 0.0), 3.2, 1.2, -1.2)], CLAW, 0.9, 0.2, fine, **{**steel, "windows": 0.5})      # the bottom of the slot
        # the low arch to the next shoulder
        b = a + TAU / 6
        o, w = polar(1, b), polar(1, b - TAU / 4)
        h.box(o * 10.6 + up * 0.55, w * 4.6, up * 1.45, o * 1.5, 1.0, 0.2, fine, taper=(0.72, 0.6), **{**steel, "windows": 0.3})
        h.box(o * 9.4 + up * 3.1, w * 2.0, up * 0.5, o * 1.9 - up * 0.3, 0.9, 0.2, fine, taper=(0.7, 0.5), **steel)
        for s in (-1, 1):
            h.box(o * 9.8 + w * s * 2.9 + up * 2.75, w * 0.5, up * 0.4, o * 1.7 - up * 0.3, 0.7, 0.18, fine, taper=(0.7, 0.5), light=(0.7, 1.1))
        h.strip(o * 12.15 - w * 3.2 + up * 0.5, o * 12.15 + w * 3.2 + up * 0.5, o, 0.7, 0.2, size=0.12)
    # the pyramid: three sides, golden, in steps; its lower part hangs through the ring
    top, foot = np.array([0, 10.2, 0]), 0.75
    for k in range(3):
        a0, a1 = TAU * k / 3 + TAU / 12 - TAU / 6, TAU * k / 3 + TAU / 12 + TAU / 6
        p, q = polar(7.9, a0, foot), polar(7.9, a1, foot)
        for t0, t1, much, tall in ((0.0, 0.24, (0.05, 0.12), 0.9), (0.24, 0.262, (0.02,), 0.4), (0.262, 0.56, (0.03, 0.08), 1.0), (0.56, 0.58, (0.02,), 0.4), (0.58, 0.93, (0.02, 0.05), 0.7)):
            c = [p + (top - p) * t0, q + (top - q) * t0, q + (top - q) * t1, p + (top - p) * t1]
            thin = len(much) == 1
            h.face(c, tall, 0.13, much, gold=0.45 if thin else 1.0, windows=0.9 if thin else 0.12 if t0 == 0 else 0.03, light=(0.35, 0.5) if thin else (0.62, 1.0), seam=0.025, bevel=0.025)
        h.sheet(*flat([p + (top - p) * 0.93, q + (top - q) * 0.93, top, top]), colour=(1.0, 0, 1.0, 0.0))
        way = top - p                                        # a rail along the edge
        out, side = polar(1, a0), polar(1, a0 - TAU / 4)
        nose = np.cross(way / np.linalg.norm(way), side)
        h.box(p + way * 0.47 + nose * 0.02, side * 0.16, nose * 0.13, way * 0.46, 1.2, 0.12, (0.0, 0.03), taper=(0.5, 0.6), gold=1.0, light=(0.8, 1.15))
        low = np.array([0, -7.0, 0])
        h.face([low * 0.55 + polar(2.6, a0), low * 0.55 + polar(2.6, a1), polar(6.4, a1, -1.4), polar(6.4, a0, -1.4)], 1.0, 0.2, (0.03, 0.08), gold=0.8, windows=0.2, away=(0, 0, 0))
        h.sheet(*flat(facing([low * 0.55, low * 0.55, low * 0.55 + polar(2.6, a1), low * 0.55 + polar(2.6, a0)], (0, 0, 0))), colour=(0.8, 0, 1.0, 0.0))
    return h


def dome(h, at, r):
    for y0, y1 in ((0.0, 0.45), (0.45, 0.8), (0.8, 1.0)):
        r0, r1 = r * math.sqrt(1 - y0 * y0), r * math.sqrt(max(0.0, 1 - y1 * y1))
        f, size = round_(max(r0, 0.02), y0 * r, max(r1, 0.02), y1 * r)
        h.sheet(lambda u, v, z, f=f: f(u, v, z) + at, size, 0.35, colour=(0.5, 0, 0, 0))
    f, size = round_(r * 1.35, 0.0, r * 1.0, 0.18)
    h.sheet(lambda u, v, z: f(u, v, z) + at, size, 0.35, colour=(1.0, 0, 0, 0))


# ---- the plating

def plating(path, side=2048):
    """What is too small to be built: seams, pipes, hatches and rows of windows. It repeats."""
    r = np.random.default_rng(5)
    high, tone, lamps = np.zeros((side, side), np.float32), np.full((side, side), 0.8, np.float32), np.zeros((side, side), np.float32)

    def put(a, x, y, w, h, value, add=False):
        for ox in (0, -side):
            for oy in (0, -side):
                x0, y0, x1, y1 = max(0, x + ox), max(0, y + oy), min(side, x + ox + w), min(side, y + oy + h)
                if x0 < x1 and y0 < y1:
                    if add:
                        a[y0:y1, x0:x1] += value
                    else:
                        a[y0:y1, x0:x1] = value
    for large, many in ((256, 90), (128, 420), (64, 1500), (32, 3600)):
        for _ in range(many):
            w, h = (int(large * r.uniform(0.35, 1.5)) // 8 * 8 + 8 for _ in range(2))
            x, y = (int(v) // 8 * 8 for v in r.integers(0, side, 2))
            put(high, x, y, w, h, r.uniform(-0.5, 0.7) * (large / 256) ** 0.5, True)
            put(tone, x, y, w, h, r.uniform(-0.10, 0.10), True)
            put(high, x, y, w, 2, -1.2, True)
            put(high, x, y, 2, h, -1.2, True)
    for _ in range(150):                                     # bundles of pipes
        long_, n = int(r.uniform(60, 420)), int(r.integers(3, 9))
        x, y = r.integers(0, side, 2)
        for i in range(n):
            if r.random() < 0.5:
                put(high, x, y + i * 7, long_, 4, 0.8, True)
            else:
                put(high, x, y + i * 7, long_, 4, 0.5, True)
        put(tone, x, y, long_, n * 7, -0.10, True)
    for _ in range(620):                                     # rows of windows
        x, y, n = int(r.integers(0, side)), int(r.integers(0, side)), int(r.integers(4, 40))
        wide = int(r.choice([5, 6, 9, 14]))
        for i in range(n):
            if r.random() < 0.7:
                put(lamps, x + i * (wide + 5), y, wide, 5, r.uniform(0.35, 1.0))
        put(high, x - 3, y - 3, n * (wide + 5) + 3, 11, -0.4, True)
    grain = ndimage.gaussian_filter(r.standard_normal((side, side)).astype(np.float32), (1.2, 9), mode="wrap")
    stain = sum(ndimage.gaussian_filter(r.standard_normal((side, side)).astype(np.float32), q, mode="wrap") * q for q in (18, 60, 140))
    tone = np.clip(tone + grain * 0.22 + stain * 0.12, 0.25, 1.0)
    high = ndimage.gaussian_filter(high, 0.8, mode="wrap")
    gx, gy = np.roll(high, -1, 1) - np.roll(high, 1, 1), np.roll(high, -1, 0) - np.roll(high, 1, 0)
    n = np.stack([-gx, gy], -1) * 0.8
    n = n / np.sqrt(1 + (n ** 2).sum(-1))[..., None]
    b = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(np.dstack([b(n * 0.5 + 0.5), b(tone), b(ndimage.gaussian_filter(lamps, 0.5, mode="wrap"))])).save(path + ".new", "PNG")
    os.replace(path + ".new", path)
    print(path)


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", nargs="*", default=["flagship", "hatak", "plating"])
    a.add_argument("--out", default="content/prologue")
    a = a.parse_args()
    for w in a.what:
        if w == "plating":
            plating(os.path.join(a.out, "../hd/Prologue.plating_d.png"))
        else:
            {"flagship": flagship, "hatak": hatak}[w]().write(os.path.join(a.out, w + ".glb"))
