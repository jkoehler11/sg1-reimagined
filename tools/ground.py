#!/usr/bin/env python3
"""A finer ground: reads content/MAP/level.gltf, writes content/MAP/ground.glb and ground.bin.

    .venv/bin/python tools/ground.py [MAP ...]

The original's terrain is a net of corners five to thirteen metres apart. Here it is laid through the same corners as a round surface with humps, and
with rough banks where it is steep. Hills that nobody walks on are worn by rain: gullies, ridges, ledges of rock, and earth where it can lie. Near what stands on it, it stays where it was, so that nothing floats or sinks. The game walks on a net of the same
shape, only coarser. ground.bin is the ground seen from above, for the shaders: how high it is, what touches it and where people walk.
woods.json says where trees and bushes stand on the hills.
"""
import json
import os
import struct
import sys

import numpy as np
from scipy import ndimage

import room
import people
from people import HERE, unit
from rocks import Level, matrix, noise

FINE, WALK = 0.62, 1.6                                       # metres between corners: drawn near where people go, and walked on
CELL, MOST = 0.35, 2048                                      # metres a pixel of the map covers, and its longest side
GRID = 0.8                                                   # metres between the places where rain is followed
SUN = np.array([0.0, 0.86, -0.51])                            # where the light comes from in all of these maps
WAYS = ("PathNode", "PlayerStart", "IntelligentSpawner", "SGUseTrigger", "SVehicleFactory", "Trigger")


def wave(x, z, long, seed):
    return noise(np.c_[x / long + seed * 17.3, z / long - seed * 9.1, np.full(len(x), seed * 3.7)])


def soft(a, low, high):
    a = np.clip((a - low) / (high - low), 0, 1)
    return a * a * (3 - 2 * a)


def worn(h, free, seed, rounds=36):
    """What rain does to a hill: water runs to lower neighbours, gathers, and cuts the deeper the more of it there is and the steeper it runs.
    free: 0 where the ground has to stay. The hill keeps its bulk: ridges rise by what the gullies lose."""
    n, m = h.shape
    z, x = np.mgrid[0:n, 0:m] * GRID
    x, z = x.ravel() + seed * 31.0, z.ravel()
    first = h.copy()
    ridge = lambda long, k: (1 - 2 * np.abs(wave(x, z, long, k))).reshape(n, m)
    h = h + free * (1.5 * ridge(31.0, 21) + 1.0 * ridge(14.0, 22) + 0.4 * ridge(6.5, 24) + 0.12 * wave(x, z, 2.8, 23).reshape(n, m))
    tough = soft(wave(x, z, 19.0, 25).reshape(n, m) + 0.4 * wave(x, z, 7.0, 26).reshape(n, m), -0.45, 0.4)      # some of it gives way sooner
    steps = [(a, b, np.hypot(a, b) * GRID) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]
    move = lambda q, a, b: np.roll(q, (a, b), (0, 1))
    rim = np.zeros((n, m))
    rim[1:-1, 1:-1] = 1
    water = np.full((n, m), GRID * GRID)
    for turn in range(rounds):
        fall = np.stack([np.maximum(h - move(h, -a, -b), 0) / d for a, b, d in steps]) * rim
        most = fall.max(0)
        part = fall ** 2
        part /= np.maximum(part.sum(0), 1e-9)
        for _ in range(24 if turn else 90):                  # it runs on from where it was the last time
            water = GRID * GRID + sum(move(water * part[k], a, b) for k, (a, b, d) in enumerate(steps))
        cut = 0.05 * (0.25 + 1.1 * tough) * np.sqrt(np.clip(water - 7.0, 0, 260.0)) * np.minimum(most, 1.6)      # a little water does not cut: it needs a gully
        h = h - np.minimum(cut, most * GRID * 0.45) * free
        even = sum(move(h, a, b) for a, b in ((0, 1), (0, -1), (1, 0), (-1, 0))) / 4 - h
        h = h + even * free * rim * np.where(most > 1.3, 0.09, 0.17)      # earth creeps, rock stays
    off = h - first
    bulk = ndimage.gaussian_filter(off, 7.0 / GRID) / np.maximum(ndimage.gaussian_filter(free, 7.0 / GRID), 0.05)
    off = off - bulk * free * 0.9
    return 2.6 * np.tanh(off / 2.6), water


def ledges(h, x, z, hard):
    """Layers of harder rock stand out of a steep slope as steps."""
    long = 1.9 + 0.5 * wave(x, z, 26.0, 31)
    q = (h + 0.9 * wave(x, z, 9.0, 32) + 0.06 * x + 0.09 * z) / long
    f = q - np.floor(q)
    return hard * long * (soft(f, 0.30, 0.86) - f) * 0.62


class Sheet:
    """One terrain: a regular net, which quads of it are there, and how each is folded."""

    def __init__(self, g, node):
        p = g.doc["meshes"][node["mesh"]]["primitives"][0]
        m, a = matrix(node), p["attributes"]
        v = g.read(a["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3]
        n = self.n = int(round(len(v) ** 0.5))
        self.name = node["name"]
        self.p = v.reshape(n, n, 3)
        kind = g.doc["accessors"][a["COLOR_0"]]["componentType"]
        self.c = (g.read(a["COLOR_0"]).astype(float) / {5121: 255.0, 5123: 65535.0}.get(kind, 1.0)).reshape(n, n, -1)
        self.t = g.read(a["TEXCOORD_0"]).astype(float).reshape(n, n, 2)
        # rows and columns run along the axes: find out which way
        self.along = abs(self.p[0, 1, 0] - self.p[0, 0, 0]) > abs(self.p[0, 1, 2] - self.p[0, 0, 2])      # columns go along x
        if not self.along:
            self.p, self.c, self.t = (k.transpose(1, 0, 2) for k in (self.p, self.c, self.t))
        self.x0, self.z0 = self.p[0, 0, 0], self.p[0, 0, 2]
        self.dx, self.dz = self.p[0, 1, 0] - self.x0, self.p[1, 0, 2] - self.z0
        flat = np.stack(np.meshgrid(self.x0 + self.dx * np.arange(n), self.z0 + self.dz * np.arange(n)), 2)
        if np.abs(flat - self.p[..., [0, 2]]).max() > 0.02:
            raise SystemExit("%s is not a regular net" % self.name)
        f = g.read(p["indices"]).reshape(-1, 3).astype(int)
        row, col = f // n, f % n
        if not self.along:
            row, col = col, row
        i, j = row.min(1), col.min(1)
        self.there = np.zeros((n - 1, n - 1), int)
        self.there[i, j] += 1
        np.add.at(self.there, (i, j), 1)
        self.there = self.there > 0
        on = np.zeros((n - 1, n - 1, 2, 2), int)
        for k in range(3):
            np.add.at(on, (i, j, row[:, k] - i, col[:, k] - j), 1)
        self.main = on[..., 0, 0] + on[..., 1, 1] >= on[..., 0, 1] + on[..., 1, 0]            # folded from the first corner to the last
        first = f[0]
        q = v[first]
        self.up = np.cross(q[1] - q[0], q[2] - q[0])[1] > 0        # which way round its triangles go

    def at(self, x, z):
        u, w = (x - self.x0) / self.dx, (z - self.z0) / self.dz
        j, i = np.clip(np.floor(u).astype(int), 0, self.n - 2), np.clip(np.floor(w).astype(int), 0, self.n - 2)
        return i, j, u - j, w - i

    def inside(self, x, z):
        i, j, s, t = self.at(x, z)
        return (s >= -1e-6) & (s <= 1 + 1e-6) & (t >= -1e-6) & (t <= 1 + 1e-6) & self.there[i, j]

    def flat(self, x, z):
        i, j, s, t = self.at(x, z)
        a, b, c, d = (self.p[i + k, j + l, 1] for k, l in ((0, 0), (0, 1), (1, 0), (1, 1)))
        main = np.where(s > t, a + (b - a) * s + (d - b) * t, a + (d - c) * s + (c - a) * t)
        other = np.where(s + t < 1, a + (b - a) * s + (c - a) * t, d + (c - d) * (1 - s) + (b - d) * (1 - t))
        return np.where(self.main[i, j], main, other)

    def round(self, x, z):
        i, j, s, t = self.at(x, z)

        def weights(s):
            return np.stack([-0.5 * s + s * s - 0.5 * s ** 3, 1 - 2.5 * s * s + 1.5 * s ** 3, 0.5 * s + 2 * s * s - 1.5 * s ** 3, -0.5 * s * s + 0.5 * s ** 3])
        ws, wt, out = weights(s), weights(t), 0
        for k in range(4):
            for l in range(4):
                out = out + wt[k] * ws[l] * self.p[np.clip(i + k - 1, 0, self.n - 1), np.clip(j + l - 1, 0, self.n - 1), 1]
        return out

    def bent(self, grid, x, z):
        i, j, s, t = self.at(x, z)
        s, t = s[:, None], t[:, None]
        return (grid[i, j] * (1 - s) + grid[i, j + 1] * s) * (1 - t) + (grid[i + 1, j] * (1 - s) + grid[i + 1, j + 1] * s) * t

    def weather(self, free, loose, seed):
        """free(x, z): how freely the ground may change there; loose: where its folds may at least be rounded."""
        x0, x1 = sorted((self.x0, self.x0 + self.dx * (self.n - 1)))
        z0, z1 = sorted((self.z0, self.z0 + self.dz * (self.n - 1)))
        zz, xx = np.mgrid[z0:z1 + GRID:GRID, x0:x1 + GRID:GRID]
        x, z = np.clip(xx, x0, x1).ravel(), np.clip(zz, z0, z1).ravel()
        h = self.round(x, z).reshape(xx.shape)
        even = ndimage.gaussian_filter(h, 2.5 / GRID)
        steep = np.hypot(*np.gradient(even, GRID))
        there = ndimage.distance_transform_edt(np.pad(self.inside(x, z).reshape(xx.shape), 1))[1:-1, 1:-1] * GRID
        wild = free(x, z).reshape(xx.shape) * soft(there, 1.0, 9.0) * (0.22 + 0.78 * soft(steep, 0.22, 0.62))
        wild = ndimage.gaussian_filter(wild, 1.0 / GRID)
        off, water = worn(h, wild, seed)
        x, z = x.reshape(xx.shape), z.reshape(xx.shape)
        slope = np.hypot(*np.gradient(ndimage.gaussian_filter(h + off, 0.9), GRID))
        hard = wild * soft(slope + 0.22 * wave(x.ravel(), z.ravel(), 12.0, 33).reshape(slope.shape), 0.72, 1.15)
        self.at0, self.hard, self.water = (x0, z0), hard, water
        self.off = ndimage.spline_filter(off, order=3)
        self.wild = wild
        self.loose = loose(x.ravel(), z.ravel()).reshape(xx.shape)

    def grid(self, picture, x, z, order=1):
        return ndimage.map_coordinates(picture, [(z - self.at0[1]) / GRID, (x - self.at0[0]) / GRID], order=order, mode="nearest", prefilter=False)

    def high(self, x, z, touch):
        """The finished ground. touch: 1 where something stands on it."""
        flat, away = self.flat(x, z), 1 - touch
        e = 0.8
        steep = np.hypot(self.round(x + e, z) - self.round(x - e, z), self.round(x, z + e) - self.round(x, z - e)) / (2 * e)
        bank = np.clip((steep - 0.95) / 0.5, 0, 1)            # steeper than anybody can walk
        most = 0.16 + 0.34 * bank + 0.55 * self.grid(self.loose, x, z)      # away from where somebody stands it need not keep its folds
        off = self.round(x, z) - flat
        off = most * np.tanh(off / most)
        hump = 0.075 * wave(x, z, 3.4, 1) + 0.045 * wave(x, z, 1.5, 2)
        ledge = 0.24 * (1 - 2 * np.abs(wave(x, z, 4.6, 3))) + 0.14 * (1 - 2 * np.abs(wave(x, z, 1.9, 4)))
        off = off + hump * (1 - bank) + ledge * bank
        wild = self.grid(self.wild, x, z)
        k = np.nonzero(wild > 0.004)[0]
        if len(k):
            a, b = x[k], z[k]
            hill = self.round(a, b) - flat[k] + self.grid(self.off, a, b, 3)
            hill = hill + ledges(flat[k] + hill, a, b, self.grid(self.hard, a, b)) + 0.5 * hump[k] + 0.16 * wave(a, b, 0.85, 34) * self.grid(self.hard, a, b)
            hill = 3.2 * np.tanh(hill / 3.2)                  # by a cliff the round surface swings far out
            off[k] += (hill - off[k]) * soft(wild[k], 0.0, 0.3)
        edge = np.minimum(np.minimum((x - self.x0) / self.dx, (z - self.z0) / self.dz), np.minimum(self.n - 1 - (x - self.x0) / self.dx, self.n - 1 - (z - self.z0) / self.dz))
        return flat + off * away * np.clip(edge * 2, 0, 1)


def above(g, skip, sheets, x0, z0, wide, deep, cell, only=None, near_by=0.3):
    """Which pixels have something that stands on the ground or in it. only: nothing but what is made of that."""
    out = np.zeros((deep, wide), bool)
    for node in g.doc["nodes"]:
        if "mesh" not in node or node["name"] in skip:
            continue
        m = matrix(node)
        for p in g.doc["meshes"][node["mesh"]]["primitives"]:
            what = g.doc["materials"][p["material"]]["name"].lower() if "material" in p else ""
            if any(k in what for k in ("deco_plant", "water", "sky", "leaf")) if only is None else only not in what:
                continue
            v = g.read(p["attributes"]["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3]
            f = g.read(p["indices"]).reshape(-1, 3).astype(int)
            a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
            size = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
            long = np.maximum(np.linalg.norm(b - a, axis=1), np.maximum(np.linalg.norm(c - a, axis=1), np.linalg.norm(c - b, axis=1)))
            # only what is near the ground at all
            low, top = np.minimum(np.minimum(a, b), c), np.maximum(np.maximum(a, b), c)
            near = np.zeros(len(f), bool)
            mid = (a + b + c) / 3
            for s in sheets:
                for q in (a, b, c, mid):
                    y = s.flat(q[:, 0], q[:, 2])
                    near |= s.inside(q[:, 0], q[:, 2]) & (low[:, 1] - 1 - long * 0.5 < y) & (top[:, 1] + 1 + long * 0.5 > y)
            a, b, c, size, long = a[near], b[near], c[near], size[near], long[near]
            if not len(a):
                continue
            many = np.clip(np.ceil(size / 0.03 + long / 0.12), 1, 20000).astype(int)
            which = np.repeat(np.arange(len(a)), many)
            for part in np.array_split(which, len(which) // 1500000 + 1):
                r, s_ = np.random.default_rng(len(part)).random((2, len(part)))
                turn = r + s_ > 1
                r, s_ = np.where(turn, 1 - r, r), np.where(turn, 1 - s_, s_)
                q = a[part] + (b[part] - a[part]) * r[:, None] + (c[part] - a[part]) * s_[:, None]
                for s in sheets:
                    ok = s.inside(q[:, 0], q[:, 2])
                    k = q[ok]
                    k = k[np.abs(k[:, 1] - s.flat(k[:, 0], k[:, 2])) < near_by]
                    out[np.clip(((k[:, 2] - z0) / cell).astype(int), 0, deep - 1), np.clip(((k[:, 0] - x0) / cell).astype(int), 0, wide - 1)] = True
    return out


def distance(on, reach):
    """Pixels to the nearest one that is on, up to reach."""
    out = np.where(on, 0.0, reach)
    for dy in range(-reach, reach + 1):
        for dx in range(-reach, reach + 1):
            d = np.hypot(dx, dy)
            if 0 < d < reach:
                a = on[max(dy, 0):on.shape[0] + min(dy, 0), max(dx, 0):on.shape[1] + min(dx, 0)]
                b = out[max(-dy, 0):on.shape[0] + min(-dy, 0), max(-dx, 0):on.shape[1] + min(-dx, 0)]
                np.minimum(b, np.where(a, d, reach), out=b)
    return out


def look(picture, x, z, x0, z0, cell):
    """A picture of the map at places in the world, evened out between pixels."""
    u, w = (x - x0) / cell - 0.5, (z - z0) / cell - 0.5
    j, i = np.clip(np.floor(u).astype(int), 0, picture.shape[1] - 2), np.clip(np.floor(w).astype(int), 0, picture.shape[0] - 2)
    s, t = np.clip(u - j, 0, 1), np.clip(w - i, 0, 1)
    return (picture[i, j] * (1 - s) + picture[i, j + 1] * s) * (1 - t) + (picture[i + 1, j] * (1 - s) + picture[i + 1, j + 1] * s) * t


def woods(folder, name, sheets, x0, z0, cell, height, hill, slope, turf, lane, body, thing, everybody, deep_in):
    """Trees and bushes for the hills: [x, y, z, how large, turned, leaning along x, along z], with room between them, in groups, and more in the hollows."""
    rng = np.random.default_rng(sum(map(ord, name)))
    deep, wide = height.shape
    near = lambda picture, i, j: picture[i, j]
    out = {}
    for kind, room, count, least in (("tree", 7.5, 16000, 0.35), ("bush", 1.9, 60000, 0.22)):
        i, j = rng.integers(3, deep - 3, count), rng.integers(3, wide - 3, count)
        px, pz = x0 + (j + 0.5) * cell, z0 + (i + 0.5) * cell
        group = 0.5 + 0.8 * wave(px, pz, 34.0, 51 if kind == "tree" else 52) + 0.35 * wave(px, pz, 9.0, 53) + np.clip(deep_in[i, j], -0.6, 0.8) * 0.3
        size = np.clip(0.42 + 0.34 * rng.random(count) + 0.25 * (group - 0.5), 0.34, 0.85) if kind == "tree" else rng.uniform(0.75, 1.7, count)
        ok = (height[i, j] > -5e3) & (turf[i, j] > least) & (hill[i, j] > least) & (group > (0.42 if kind == "tree" else 0.36))
        if kind == "tree":
            ok &= (slope[i, j] < 0.95) & (lane[i, j] > 5 + 11 * size) & (thing[i, j] > 1.2 + 4 * size)
            # nobody's place, and no camera of the story, inside a crown
            for part in np.array_split(np.nonzero(ok)[0], 40):
                d = np.hypot(px[part, None] - everybody[None, :, 0], pz[part, None] - everybody[None, :, 2])
                up = everybody[None, :, 1] - height[i[part], j[part]][:, None]
                ok[part] &= ~((d < 11.5 * size[part, None] + 1.5) & (up > -2) & (up < 21 * size[part, None])).any(1)
        else:
            ok &= (slope[i, j] < 1.05) & (lane[i, j] > 4.0) & (body[i, j] > 3.0) & (thing[i, j] > 0.8)
        kept, cells = [], {}
        for k in np.nonzero(ok)[0]:
            r = room * (0.6 + size[k]) if kind == "tree" else room * size[k] * 0.62
            c = (int(px[k] // 12), int(pz[k] // 12))
            if any((px[k] - a) ** 2 + (pz[k] - b) ** 2 < max(r, e) ** 2 for u in (-1, 0, 1) for w in (-1, 0, 1) for a, b, e in cells.get((c[0] + u, c[1] + w), ())):
                continue
            cells.setdefault(c, []).append((px[k], pz[k], r))
            gx, gz = height[i[k], j[k] - 2] - height[i[k], j[k] + 2], height[i[k] - 2, j[k]] - height[i[k] + 2, j[k]]
            lean = 0.12 if kind == "tree" else 0.45
            low = height[i[k] - 1:i[k] + 2, j[k] - 1:j[k] + 2].min()
            kept.append([round(float(q), 3) for q in (px[k], low - (0.12 if kind == "tree" else 0.04), pz[k], size[k], rng.random() * 6.283, np.clip(gx / (4 * cell), -1, 1) * lean, np.clip(gz / (4 * cell), -1, 1) * lean)])
        out[kind] = kept
    with open(os.path.join(folder, "woods.json"), "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    print("  %s: %d trees and %d bushes on the hills" % (name, len(out["tree"]), len(out["bush"])))


def one(name):
    folder = os.path.join(HERE, "content", name)
    more = json.load(open(os.path.join(folder, "more.json")))
    names = {t["name"] for t in more["terrain"]}
    if not names:
        return
    g = Level(os.path.join(folder, "level.gltf"))
    sheets = [Sheet(g, n) for n in g.doc["nodes"] if n.get("name") in names and "mesh" in n]
    low = np.min([s.p.reshape(-1, 3).min(0) for s in sheets], 0)
    top = np.max([s.p.reshape(-1, 3).max(0) for s in sheets], 0)
    x0, z0 = low[0], low[2]
    cell = max(CELL, (top[0] - x0) / MOST, (top[2] - z0) / MOST)
    wide, deep = int(np.ceil((top[0] - x0) / cell)), int(np.ceil((top[2] - z0) / cell))
    skip = names | set(more["sky"]) | {"Sky"}
    on = above(g, skip, sheets, x0, z0, wide, deep, cell)
    reach = int(np.ceil(2.4 / cell))
    far = distance(on, reach) * cell
    touch = np.clip(1.25 - far / 1.9, 0, 1)
    touch = touch * touch * (3 - 2 * touch)
    # where people walk: from each place of the map's ways to the next ones
    actors = json.load(open(os.path.join(folder, "actors.json")))
    actors = actors.get("actors", actors) if isinstance(actors, dict) else actors
    at = np.array([[p[0] / 100, p[2] / 100, p[1] / 100] for p in (a["properties"].get("Location") for a in actors if a["class"].startswith(WAYS)) if p] or [[0, 0, 0]])
    nodes = np.array([[p[0] / 100, p[2] / 100, p[1] / 100] for p in (a["properties"].get("Location") for a in actors if a["class"] == "PathNode") if p] or [[1e6, 0, 0]])
    way = np.full((deep, wide), 9.0)
    for i, a in enumerate(nodes):
        d = np.linalg.norm(nodes - a, axis=1)
        for k in np.argsort(d)[1:5]:
            b = nodes[k]
            if d[k] > 14 or abs(b[1] - a[1]) > 2.5:
                continue
            c0, c1 = np.minimum(a, b), np.maximum(a, b)
            r = [int(max((c0[2] - z0 - 3) / cell, 0)), int(min((c1[2] - z0 + 3) / cell, deep)), int(max((c0[0] - x0 - 3) / cell, 0)), int(min((c1[0] - x0 + 3) / cell, wide))]
            if r[1] <= r[0] or r[3] <= r[2]:
                continue
            zz, xx = np.mgrid[r[0]:r[1], r[2]:r[3]]
            px, pz = x0 + (xx + 0.5) * cell, z0 + (zz + 0.5) * cell
            t = np.clip(((px - a[0]) * (b[0] - a[0]) + (pz - a[2]) * (b[2] - a[2])) / max((b[0] - a[0]) ** 2 + (b[2] - a[2]) ** 2, 1e-6), 0, 1)
            here = np.hypot(px - a[0] - t * (b[0] - a[0]), pz - a[2] - t * (b[2] - a[2]))
            way[r[0]:r[1], r[2]:r[3]] = np.minimum(way[r[0]:r[1], r[2]:r[3]], here)
    # how freely a hill may change: not by a way, not by what stands there, not by water, and not where the story puts somebody
    wet = above(g, skip, sheets, x0, z0, wide, deep, cell, "water", 1.6)
    spots = np.zeros((deep, wide), bool)
    everybody = np.array([[p[0] / 100, p[2] / 100, p[1] / 100] for p in (a["properties"].get("Location") for a in actors if not a["class"].startswith(("Light", "Sun", "Spot", "Zone", "StaticMesh", "Terrain", "Brush", "Block"))) if p] or [[0, 0, 0]])
    for s in sheets:
        k = everybody[s.inside(everybody[:, 0], everybody[:, 2])]
        k = k[np.abs(k[:, 1] - s.flat(k[:, 0], k[:, 2]) - 0.9) < 2.6]
        spots[np.clip(((k[:, 2] - z0) / cell).astype(int), 0, deep - 1), np.clip(((k[:, 0] - x0) / cell).astype(int), 0, wide - 1)] = True
    to = lambda a: (ndimage.distance_transform_edt(~a) * cell if a.any() else np.full(a.shape, 1e3)).astype(np.float32)
    lane, body, thing = to(way < 1.0), to(spots), to(on | wet)
    free = soft(lane, 4.5, 13.0) * soft(body, 3.0, 9.0) * soft(thing, 0.8, 4.5)
    # wherever one can get to on foot or in the car without climbing, it stays as well: what is gentle and hangs together with the ways
    zz, xx = np.mgrid[0:deep, 0:wide]
    x, z = (x0 + (xx.ravel() + 0.5) * cell), (z0 + (zz.ravel() + 0.5) * cell)
    plain = np.full(len(x), -1e4)
    for s in sheets:
        ok = s.inside(x, z)
        plain[ok] = np.maximum(plain[ok], s.flat(x[ok], z[ok]))
    plain = plain.reshape(deep, wide)
    void = plain < -5e3
    dz_, dx_ = np.gradient(ndimage.gaussian_filter(np.where(void, plain[~void].mean(), plain), 0.7 / cell), cell)
    part, _ = ndimage.label((np.hypot(dx_, dz_) < 0.62) & ~void)
    seen = np.unique(part[(way < 1.0) | spots])
    open_ = ndimage.gaussian_filter(ndimage.binary_dilation(np.isin(part, seen[seen > 0]), iterations=int(2.0 / cell)).astype(np.float32), 1.2 / cell)
    free = free * (1 - 0.94 * soft(open_, 0.05, 0.6))
    print("  %s: %.0f%% can be walked or driven on and stays" % (name, 100 * (open_ > 0.5).mean()))
    fold = soft(body, 1.0, 4.0) * soft(thing, 0.8, 4.0)
    for i, s in enumerate(sheets):
        s.weather(lambda px, pz: look(free, px, pz, x0, z0, cell), lambda px, pz: look(fold, px, pz, x0, z0, cell), i + 1)
    zz, xx = np.mgrid[0:deep, 0:wide]
    x, z = (x0 + (xx.ravel() + 0.5) * cell), (z0 + (zz.ravel() + 0.5) * cell)
    height, hill = np.full(len(x), -1e4), np.zeros(len(x))
    for s in sheets:
        ok = np.nonzero(s.inside(x, z))[0]
        for part in np.array_split(ok, len(ok) // 400000 + 1):
            y = s.high(x[part], z[part], touch.ravel()[part])
            up = y >= height[part]
            height[part[up]], hill[part[up]] = y[up], s.grid(s.wild, x[part[up]], z[part[up]])
    height = height.reshape(deep, wide)
    trod = np.clip(1.3 - way / 1.7 + 0.35 * wave(x, z, 2.6, 7).reshape(deep, wide), 0, 1)
    close = np.clip(1.15 - far / 1.1, 0, 1)
    slow = height.copy()
    for ax in (0, 1):
        slow = (np.roll(slow, 3, ax) + np.roll(slow, -3, ax) + slow) / 3
    hollow = np.clip(0.5 + (slow - height) * 3.5, 0, 1)
    bare = 0.6 * wave(x, z, 9.0, 8) + 0.3 * wave(x, z, 3.7, 9) + 0.22 * wave(x, z, 1.3, 10)       # patches where nothing grows
    mask = np.stack([close, trod, hollow, np.clip(0.5 + 0.9 * bare.reshape(deep, wide), 0, 1)], 2)
    # how steep it is, how deep in a gully, and how the light falls on it now
    gone = height < -5e3
    h = np.where(gone, height[~gone].mean(), height)
    hill = hill.reshape(deep, wide)
    dz_, dx_ = np.gradient(ndimage.gaussian_filter(h, 0.35 / cell), cell)
    slope = np.hypot(dx_, dz_)
    wide_by = ndimage.gaussian_filter(h, 2.6 / cell)
    deep_in = wide_by - h
    old_z, old_x = np.gradient(ndimage.gaussian_filter(h, 5.0 / cell), cell)
    shine = lambda a, b: np.maximum((SUN[1] - a * SUN[0] - b * SUN[2]) / np.sqrt(1 + a * a + b * b), 0) * 0.75 + 0.25 * (0.5 + 0.5 / np.sqrt(1 + a * a + b * b))
    lit = np.clip(shine(dx_, dz_) / np.maximum(shine(old_x, old_z), 0.2), 0.35, 1.5) * np.clip(1 - deep_in * 0.42, 0.5, 1.22)
    lit = 1 + (lit - 1) * soft(hill, 0.0, 0.35)
    patch = (0.55 * wave(x, z, 11.0, 41) + 0.35 * wave(x, z, 3.1, 42)).reshape(deep, wide)
    turf = soft(hill, 0.02, 0.25) * (1 - soft(slope + 0.3 * patch - np.clip(deep_in, -0.5, 0.8) * 0.25, 0.72, 1.12))
    woods(folder, name, sheets, x0, z0, cell, height, hill, slope, turf, lane, body, thing, everybody, deep_in)
    with open(os.path.join(folder, "ground.bin"), "wb") as fh:
        fh.write(struct.pack("<iifff", wide, deep, x0, z0, cell))
        fh.write(height.astype("<f4").tobytes())
        fh.write((mask * 255 + 0.5).astype(np.uint8).tobytes())
        fh.write((turf * 255 + 0.5).astype(np.uint8).tobytes())
    # the shapes
    out = people.File.__new__(people.File)
    out.blob = bytearray()
    out.doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": []}
    drawn = walked = 0

    def put(title, v, n, t, c, f):
        a = {"POSITION": out.add(v.astype(np.float32), "VEC3", 34962)}
        if n is not None:
            a.update({"NORMAL": out.add(n.astype(np.float32), "VEC3", 34962), "TEXCOORD_0": out.add(t.astype(np.float32), "VEC2", 34962),
                      "COLOR_0": out.add(c.astype(np.float32), "VEC4", 34962)})
        out.doc["meshes"].append({"name": title, "primitives": [{"attributes": a, "indices": out.add(f.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)}]})
        out.doc["nodes"].append({"name": title, "mesh": len(out.doc["meshes"]) - 1})
        out.doc["scenes"][0]["nodes"].append(len(out.doc["nodes"]) - 1)

    for s in sheets:
        def final(px, pz):
            return s.high(px, pz, look(touch, px, pz, x0, z0, cell))
        step = max(abs(s.dx), abs(s.dz))
        qi, qj = np.nonzero(s.there)
        mid = np.c_[s.x0 + (qj + 0.5) * s.dx, s.z0 + (qi + 0.5) * s.dz]
        d = np.full(len(mid), 1e9)
        for part in np.array_split(at, len(at) // 200 + 1):
            d = np.minimum(d, np.hypot(mid[:, None, 0] - part[None, :, 0], mid[:, None, 1] - part[None, :, 2]).min(1))
        edge = np.select([d < 24 + step, d < 55 + step, d < 100 + step], [FINE, FINE * 1.7, FINE * 2.6], FINE * 4.5)
        cuts = np.clip(np.round(step / edge), 1, 24).astype(int)
        side = max(int(round(38 / step)), 1)                 # pieces of about 38 m, so that what is behind one is not drawn
        for ci in range(0, s.n - 1, side):
            for cj in range(0, s.n - 1, side):
                V, N, T, C, F, base = [], [], [], [], [], 0
                for q in np.nonzero((qi // side == ci // side) & (qj // side == cj // side))[0]:
                    k = cuts[q]
                    u = np.r_[-1e-9, np.arange(k + 1) / k, 1 + 1e-9]      # the outer row hangs down and hides the gap to a coarser neighbour
                    w, u_ = np.meshgrid(u, u, indexing="ij")
                    px, pz = s.x0 + (qj[q] + np.clip(u_, 0, 1).ravel()) * s.dx, s.z0 + (qi[q] + np.clip(w, 0, 1).ravel()) * s.dz
                    skirt = ((u_ < 0) | (u_ > 1) | (w < 0) | (w > 1)).ravel()
                    V.append(np.c_[px, skirt * -0.45, pz])
                    m = k + 3
                    r, c = np.mgrid[0:m - 1, 0:m - 1]
                    a = (r * m + c).ravel()
                    F.append(np.concatenate([np.c_[a, a + m, a + 1], np.c_[a + 1, a + m, a + m + 1]]) + base)
                    base += m * m
                if not base:
                    continue
                v, f = np.concatenate(V), np.concatenate(F)
                y = final(v[:, 0], v[:, 2])
                e = 0.3
                n = unit(np.c_[(final(v[:, 0] - e, v[:, 2]) - final(v[:, 0] + e, v[:, 2])) / (2 * e), np.ones(len(v)), (final(v[:, 0], v[:, 2] - e) - final(v[:, 0], v[:, 2] + e)) / (2 * e)])
                t, c = s.bent(s.t, v[:, 0], v[:, 2]), s.bent(s.c, v[:, 0], v[:, 2])
                k = np.clip(look(lit, v[:, 0], v[:, 2], x0, z0, cell), 0.2, 2.0) ** (1 / 2.2)
                c = np.c_[np.clip((c[:, :3] * 1.25 + 0.06) * k[:, None] - 0.06, 0, 1.25) / 1.25, look(turf, v[:, 0], v[:, 2], x0, z0, cell)]      # as the shader reads it; the fourth: earth and grass on the hill
                v[:, 1] += y
                q = v[f[0]]
                if (s.dx > 0) != (s.dz > 0):
                    f = f[:, [0, 2, 1]]
                if not s.up:
                    f = f[:, [0, 2, 1]]
                put("%s__%d_%d" % (s.name, ci, cj), v, n, t, c, f)
                drawn += len(f)
        k = max(int(round(step / WALK)), 1)
        m = (s.n - 1) * k + 1
        px, pz = np.meshgrid(s.x0 + s.dx * np.arange(m) / k, s.z0 + s.dz * np.arange(m) / k)
        v = np.c_[px.ravel(), final(px.ravel(), pz.ravel()), pz.ravel()]
        r, c = np.nonzero(np.repeat(np.repeat(s.there, k, 0), k, 1))
        a = r * m + c
        f = np.concatenate([np.c_[a, a + m, a + 1], np.c_[a + 1, a + m, a + m + 1]])
        used, f = np.unique(f, return_inverse=True)
        put("%s__walk" % s.name, v[used], None, None, None, f.reshape(-1, 3))
        walked += len(f.reshape(-1, 3))
        off = v[:, 1] - s.flat(v[:, 0], v[:, 2])
        print("  %s %s: off by %.2f m usually, at most %.2f" % (name, s.name, np.abs(off).mean(), np.abs(off).max()))
    out.write(os.path.join(folder, "ground.glb"))
    print("%s: ground of %d triangles, %d to walk on, map %d x %d at %.2f m, %.0f%% touched" % (name, drawn, walked, wide, deep, cell, 100 * on.mean()))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    maps = sys.argv[1:] or sorted(d for d in os.listdir(os.path.join(HERE, "content")) if os.path.exists(os.path.join(HERE, "content", d, "more.json")))
    with ProcessPoolExecutor(room.workers(min(3, len(maps)), 2)) as pool:
        list(pool.map(one, maps))
