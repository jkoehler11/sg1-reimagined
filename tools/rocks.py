#!/usr/bin/env python3
"""Rounder, rougher rocks: reads content/MAP/level.gltf, writes content/MAP/rocks.glb with finer shapes for what is natural stone.

    .venv/bin/python tools/rocks.py [MAP ...]

Only what is drawn changes. The game still walks on, hides behind and shoots at the shapes of the original, so nothing here may be further from
them than a hand's breadth, and what one stands on only a few centimetres. Open edges stay where they are, so that pieces still meet.
Where the hills are worn (tools/ground.py, run that first), the big stones out there are made by tools/boulders.py.
"""
import json
import os
import struct
import sys

import numpy as np

import room
import people
import boulders
from people import HERE, TYPES, WIDE, unit

NATURAL = ["gr_rock", "m13_overhang"]
WALLS = ["wall_mine_02", "crystalwalls_ps2"]               # around tunnels: only roughened
FINEST, MOST = 0.3, 420000                                 # metres an edge should have, and triangles a map may get


class Level(people.File):
    def __init__(self, path):
        self.doc = json.load(open(path))
        self.blob = bytearray(open(os.path.join(os.path.dirname(path), self.doc["buffers"][0]["uri"]), "rb").read())


def matrix(n):
    if "matrix" in n:
        return np.array(n["matrix"]).reshape(4, 4).T
    x, y, z, w = n.get("rotation", [0, 0, 0, 1])
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = np.eye(4)
    m[:3, :3] = r * np.array(n.get("scale", [1, 1, 1]))
    m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


def rnd(i):
    i = i.astype(np.int64)
    h = (i[:, 0] * 374761393 + i[:, 1] * 668265263 + i[:, 2] * 2147483647) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise(p):
    i = np.floor(p)
    f = p - i
    f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + w * rnd(i + np.array([dx, dy, dz]))
    return out * 2 - 1


def rough(p):
    """Ledges and cracks: ridged noise in three sizes, flatter upwards, as layers lie."""
    q = p * np.array([1.0, 1.7, 1.0])
    out = 0.55 * noise(q * 0.7) + 0.35 * (1 - 2 * np.abs(noise(q * 1.7 + 11.3))) + 0.2 * (1 - 2 * np.abs(noise(q * 4.1 + 5.7)))
    return np.clip(out, -1, 1)


def free(p):
    """How far each corner is from an open edge, 0 on it and 1 a few triangles away."""
    v, f = p["v"], p["f"]
    _, at = np.unique(np.round(v * 2000).astype(np.int64), axis=0, return_inverse=True)
    at = at.ravel()
    g = at[f]
    e = np.sort(np.concatenate([g[:, [0, 1]], g[:, [1, 2]], g[:, [2, 0]]]), 1)
    pair, uses = np.unique(e, axis=0, return_counts=True)
    level = np.full(at.max() + 1, 4.0)
    level[pair[uses == 1].ravel()] = 0
    for _ in range(4):
        low = np.minimum(level[pair[:, 0]], level[pair[:, 1]]) + 1
        np.minimum.at(level, pair[:, 0], low)
        np.minimum.at(level, pair[:, 1], low)
    return (level / 4)[at], at


def finer(p, steps, wall):
    first = p
    for _ in range(steps):
        n = people.smooth_normals([p])[0]
        q = dict(p)
        if wall:
            q["n"] = n
        new = people.divide(q, n * (0.0 if wall else 1.0))
        k = len(p["v"])
        a = new["v"][k:]                                   # no corner goes further than a hand from the flat triangle
        flat = people.divide(q, n * 0.0)["v"][k:]
        d = a - flat
        long = np.linalg.norm(d, axis=1, keepdims=True)
        most = np.where(new["n"][k:, 1:2] > 0.6, 0.03, 0.12)
        new["v"][k:] = flat + d * np.minimum(1, most / np.maximum(long, 1e-9))
        p = new
    p["n"] = people.smooth_normals([p])[0]
    inner, at = free(p)
    n = np.zeros((at.max() + 1, 3))                        # one way for all corners at a place
    np.add.at(n, at, p["n"])
    n = unit(n)[at]
    high = np.where(n[:, 1] > 0.6, 0.03, 0.07 if wall else 0.12)
    p["v"] = p["v"] + n * (rough(p["v"]) * high * inner)[:, None]
    p["n"] = people.smooth_normals([p])[0]
    return p


def lit(folder):
    """How bright the ground is, from its corners, and where."""
    g = people.File(os.path.join(folder, "ground.glb"))
    at, shine = [], []
    for m in g.doc["meshes"]:
        a = m["primitives"][0]["attributes"]
        if "COLOR_0" in a:
            at.append(g.read(a["POSITION"])[:, [0, 2]].astype(float))
            shine.append((g.read(a["COLOR_0"])[:, :3].astype(float).mean(1) * 1.25 + 0.06) ** 2.2)
    at, shine = np.concatenate(at)[::5], np.concatenate(shine)[::5]
    return boulders.cKDTree(at), shine


def built(g, skip):
    """Points all over what is not natural stone, about 0.7 m apart."""
    out, dice = [], np.random.default_rng(3)
    for node in g.doc["nodes"]:
        if "mesh" not in node or node.get("name") in skip:
            continue
        m = matrix(node)
        for p in g.doc["meshes"][node["mesh"]]["primitives"]:
            title = g.doc["materials"][p["material"]]["name"].lower() if "material" in p else ""
            if any(k in title for k in NATURAL + ["palm", "plant", "leaf", "fern", "water", "sky"]):
                continue
            v = g.read(p["attributes"]["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3]
            f = g.read(p["indices"]).reshape(-1, 3).astype(np.int64)
            area = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) / 2
            f = np.repeat(f, np.clip(np.ceil(area / 0.5), 1, 4000).astype(int), 0)
            a, b = dice.random((2, len(f), 1))
            over = a + b > 1
            a, b = np.where(over, 1 - a, a), np.where(over, 1 - b, b)
            out.append(v[f[:, 0]] + a * (v[f[:, 1]] - v[f[:, 0]]) + b * (v[f[:, 2]] - v[f[:, 0]]))
    return np.concatenate(out) if out else np.zeros((0, 3))


def one(name):
    boulders.SUN = np.array([0.0, 0.86, -0.51])            # as in tools/ground.py
    folder = os.path.join(HERE, "content", name)
    path = os.path.join(folder, "level.gltf")
    g = Level(path)
    place, stones = None, []
    if os.path.exists(os.path.join(folder, "woods.json")):
        more = json.load(open(os.path.join(folder, "more.json")))
        place = boulders.Place(folder, built(g, {t["name"] for t in more["terrain"]} | set(more["sky"]) | {"Sky"}))
        place.light = lit(folder)
    out = people.File.__new__(people.File)
    out.blob = bytearray()
    out.doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": []}
    jobs, before, total = [], 0, 0
    for node in g.doc["nodes"]:
        if "mesh" not in node:
            continue
        prims = g.doc["meshes"][node["mesh"]]["primitives"]
        names = [g.doc["materials"][p["material"]]["name"].lower() if "material" in p else "" for p in prims]
        if not any(k in n for n in names for k in NATURAL + WALLS):
            continue
        m = matrix(node)
        for k, p in enumerate(prims):
            wall = any(w in names[k] for w in WALLS)
            if not wall and not any(w in names[k] for w in NATURAL):
                continue
            a = p["attributes"]
            v = g.read(a["POSITION"]).astype(float) @ m[:3, :3].T + m[:3, 3]
            f = g.read(p["indices"]).reshape(-1, 3).astype(np.int64)
            if np.linalg.det(m[:3, :3]) < 0:
                f = f[:, [0, 2, 1]]
            n = unit(g.read(a["NORMAL"]).astype(float) @ np.linalg.inv(m[:3, :3]))
            t = [g.read(a["TEXCOORD_0"]).astype(float)]
            if "COLOR_0" in a:
                c = g.read(a["COLOR_0"]).astype(float)
                kind = g.doc["accessors"][a["COLOR_0"]]["componentType"]
                t.append(c / {5121: 255.0, 5123: 65535.0}.get(kind, 1.0))
            if place and "gr_rock" in names[k]:
                before += len(f)
                stones.append([node["name"], k, v, f, t[1][:, :3].mean(1) if len(t) > 1 else np.full(len(v), 0.2)])
                continue
            long = np.linalg.norm(v[f] - v[f[:, [1, 2, 0]]], axis=2)
            area = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
            edge = float((long.mean(1) * area).sum() / max(area.sum(), 1e-9))
            steps = int(np.clip(np.ceil(np.log2(edge / FINEST)), 0, 4))
            before += len(f)
            jobs.append([node["name"], k, wall, {"v": v, "n": n, "t": np.concatenate(t, 1), "f": f, "j": np.zeros((len(v), 4), np.int64),
                                                 "w": np.tile([1.0, 0, 0, 0], (len(v), 1))}, steps])
    while sum(len(j[3]["f"]) * 4 ** j[4] for j in jobs) > (60000 if stones else MOST):      # the big stones have a budget of their own
        big = max(jobs, key=lambda j: len(j[3]["f"]) * 4 ** j[4])
        big[4] -= 1
    if stones:
        stretch = 1.0
        for _ in range(4):
            many = sum(boulders.one(v, f, l, place, stretch, noise, rough, False) for _, _, v, f, l in stones)
            if many <= boulders.BUDGET * 1.03:
                break
            stretch *= (many / boulders.BUDGET) ** 0.6
        off = []
        for name_, k, v, f, l in stones:
            v, n, f, l, hollow, d = boulders.one(v, f, l, place, stretch, noise, rough)
            total += len(f)
            off.append([np.abs(d).max(), np.abs(d[place.room(v) < 0.02]).max(initial=0)])
            colour = np.c_[np.repeat(np.clip(l, 0, 1.8)[:, None] ** (1 / 2.2) / 1.31, 3, 1), hollow]      # the fourth: 0 in a crack, 1 where it stands out
            out.doc["meshes"].append({"name": "%s_%d" % (name_, k), "primitives": [{"attributes": {
                "POSITION": out.add(v.astype(np.float32), "VEC3", 34962), "NORMAL": out.add(n.astype(np.float32), "VEC3", 34962),
                "COLOR_0": out.add(np.clip(colour, 0, 1).astype(np.float32), "VEC4", 34962)}, "indices": out.add(f.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)}]})
            out.doc["nodes"].append({"name": "%s__%d" % (name_, k), "mesh": len(out.doc["meshes"]) - 1})
            out.doc["scenes"][0]["nodes"].append(len(out.doc["nodes"]) - 1)
        off = np.array(off)
        print("  %s: %d big stones, edges %.2f m near the ways, moved by %.2f m at most, %.2f where one gets to" % (name, len(stones), boulders.FINE * stretch, off[:, 0].max(), off[:, 1].max()))
    for name_, k, wall, p, steps in jobs:
        if not steps:
            continue
        p = finer(p, steps, wall)
        total += len(p["f"])
        attributes = {"POSITION": out.add(p["v"].astype(np.float32), "VEC3", 34962), "NORMAL": out.add(p["n"].astype(np.float32), "VEC3", 34962),
                      "TEXCOORD_0": out.add(p["t"][:, :2].astype(np.float32), "VEC2", 34962)}
        if p["t"].shape[1] > 2:
            attributes["COLOR_0"] = out.add(p["t"][:, 2:].astype(np.float32), "VEC4" if p["t"].shape[1] == 6 else "VEC3", 34962)
        out.doc["meshes"].append({"name": "%s_%d" % (name_, k), "primitives": [{"attributes": attributes, "indices": out.add(p["f"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)}]})
        out.doc["nodes"].append({"name": "%s__%d" % (name_, k), "mesh": len(out.doc["meshes"]) - 1})
        out.doc["scenes"][0]["nodes"].append(len(out.doc["nodes"]) - 1)
    target = os.path.join(HERE, "content", name, "rocks.glb")
    if out.doc["nodes"]:
        out.write(target + ".new")                         # never through a link into another folder
        os.replace(target + ".new", target)
    print("%s: %d triangles of stone, now %d in %d pieces" % (name, before, total, len(out.doc["nodes"])))


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    maps = sys.argv[1:] or sorted(d for d in os.listdir(os.path.join(HERE, "content")) if os.path.exists(os.path.join(HERE, "content", d, "level.gltf")))
    with ProcessPoolExecutor(room.workers(3, 1)) as pool:
        list(pool.map(one, maps))
