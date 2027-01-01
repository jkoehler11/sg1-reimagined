#!/usr/bin/env python3
"""Anubis as in the series: no skull in his hood but dark, moving energy, and a cloak of crinkled, shiny cloth.

    .venv/bin/python tools/anubis.py        # after prologue.py; then prototype/pack-pictures.sh

Reads content/characters/anubis.glb (kept as anubis_first.glb in content/people/before) and writes it anew: the skull and its jaw go, hood, robe and hands are
rounded and get folds, and a dome fills the hood for the shader of prototype/anubis.gd. Draws content/hd/anubis_crinkle_n.png, 4096 wide: relief, and in its alpha the height.
"""
import os
import shutil
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "tools"))
import hair
import people
from enhance import blur
from faces import put

CONTENT = os.path.join(HERE, "content")
TIMES = 3                                                  # each time makes four triangles of one


def finer(v, corners, f, soft):
    """One round of Loop's scheme. v: places, f: triangles of them; corners: what each corner of a triangle carries (F, 3, n), which is only halved."""
    e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1)
    far = np.concatenate([f[:, 2], f[:, 0], f[:, 1]])
    edges, of, many = np.unique(e, axis=0, return_inverse=True, return_counts=True)
    of = of.reshape(-1)
    across = np.zeros((len(edges), v.shape[1]))
    np.add.at(across, of, v[far])
    middle = (v[edges[:, 0]] + v[edges[:, 1]]) / 2
    inner = (many == 2)[:, None]
    new = np.where(inner & soft, middle * 0.75 + across / 8, middle)
    ends = np.zeros(len(v), int)
    around, count = np.zeros_like(v), np.zeros(len(v))
    rim, rims = np.zeros_like(v), np.zeros(len(v))
    for a, b in ((0, 1), (1, 0)):
        np.add.at(around, edges[:, a], v[edges[:, b]])
        np.add.at(count, edges[:, a], 1)
        at = many != 2
        np.add.at(rim, edges[at, a], v[edges[at, b]])
        np.add.at(rims, edges[at, a], 1)
    n = np.maximum(count, 3)
    beta = (0.625 - (0.375 + 0.25 * np.cos(2 * np.pi / n)) ** 2) / n
    old = v * (1 - n * beta)[:, None] + around * beta[:, None]
    old = np.where((rims == 2)[:, None], v * 0.75 + rim / 8, np.where((rims > 0)[:, None], v, old))
    old = old if soft else v
    k = len(f)
    m = len(v) + of.reshape(3, k).T                         # the middles of the edges 01, 12, 20
    c = corners
    h = np.stack([(c[:, 0] + c[:, 1]) / 2, (c[:, 1] + c[:, 2]) / 2, (c[:, 2] + c[:, 0]) / 2], 1)
    faces = np.concatenate([np.stack([f[:, 0], m[:, 0], m[:, 2]], 1), np.stack([m[:, 0], f[:, 1], m[:, 1]], 1), np.stack([m[:, 2], m[:, 1], f[:, 2]], 1), m])
    carried = np.concatenate([np.stack([c[:, 0], h[:, 0], h[:, 2]], 1), np.stack([h[:, 0], c[:, 1], h[:, 1]], 1), np.stack([h[:, 2], h[:, 1], c[:, 2]], 1), h])
    return np.concatenate([old, new]), carried, faces


def normals(v, f):
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    out = np.zeros_like(v)
    for i in range(3):
        np.add.at(out, f[:, i], n)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def crinkle(size, seed=4):
    """Cloth that was crushed: creases between flat places, in four sizes, each bent by the one before. It tiles."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    out, bend = np.zeros((size, size), np.float32), np.zeros((size, size), np.float32)
    for many, much in ((26, 1.0), (110, 0.55), (520, 0.26), (3200, 0.10)):
        tree = cKDTree(rng.random((many, 2)), boxsize=1.0)
        q = np.stack([(x * 1.0 + bend * 0.05) % 1.0, (y + np.roll(bend, size // 3, 0) * 0.05) % 1.0], -1).reshape(-1, 2)
        far, who = tree.query(np.minimum(q, 0.9999999), k=2, workers=8)
        lean = rng.normal(0, 1, many)[who[:, 0]]
        h = ((far[:, 1] - far[:, 0]) * np.sqrt(many)).astype(np.float32).reshape(size, size)      # 0 in the crease
        h = np.minimum(h, 0.8) + 0.10 * lean.reshape(size, size).astype(np.float32) * np.minimum(h * 3, 1)
        out += much * h
        bend = h - h.mean()
    return out


def folds(p):
    """How far the cloth stands out (m): what hangs is drawn down in long folds, the hood is crushed."""
    rng = np.random.default_rng(11)
    out = np.zeros(len(p))
    for k, much in ((9, 0.0050), (19, 0.0032), (41, 0.0016)):
        for _ in range(6):
            d = rng.normal(0, 1, 3) * [1, 0.22, 1]
            d = d / np.linalg.norm(d) * k
            w = np.sin(p @ d * 2 + rng.random() * 6.28 + 1.3 * np.sin(p @ np.roll(d, 1) * 0.7))
            out += much * (1 - 2 * np.abs(w)) / 2.2
    return out


def rounded(q, keep, fold):
    """That piece, without the triangles that are not kept."""
    f = q["f"][keep]
    _, first, same = np.unique(np.round(q["v"], 5), axis=0, return_index=True, return_inverse=True)
    same = same.reshape(-1)
    bones = int(q["j"].max()) + 1
    w = np.zeros((len(q["v"]), bones))
    for i in range(4):
        np.add.at(w, (np.arange(len(w)), q["j"][:, i]), q["w"][:, i])
    v, c, g = np.hstack([q["v"][first], w[first]]), q["t"][f], same[f]
    g_ok = (g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 2] != g[:, 0])
    c, g = c[g_ok], g[g_ok]
    # rounding pulls all inwards, so that robe and hood came apart: first out by as much
    a, b, h = v, c, g
    for _ in range(TIMES):
        a, b, h = finer(a, b, h, True)
    v = np.hstack([v[:, :3] + 0.9 * (v - a[:len(v)])[:, :3], v[:, 3:]])
    for _ in range(TIMES):
        v, c, g = finer(v, c, g, True)
    place, w = v[:, :3], v[:, 3:].clip(0)
    if fold:
        place = place + normals(place, g) * (folds(place) * fold)[:, None]
    if fold and place[:, 1].max() > 0.8:                    # the hood's lower edge lies on his shoulders
        low, side = np.clip((0.56 - place[:, 1]) / 0.12, 0, 1), np.clip((np.abs(place[:, 0]) - 0.06) / 0.05, 0, 1)
        place[:, 1] -= 0.05 * low * low * (3 - 2 * low) * side
    n = normals(place, g)
    key = np.hstack([g.reshape(-1, 1), np.round(c.reshape(-1, 2) * 1e5)])      # a corner for each place and each spot on the picture
    _, pick, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    at = g.reshape(-1)[pick]
    best = np.argsort(-w[at], 1)[:, :4]
    share = np.take_along_axis(w[at], best, 1)
    return {"v": place[at], "n": n[at], "t": c.reshape(-1, 2)[pick], "j": np.where(share > 0, best, 0), "w": share / share.sum(1, keepdims=True), "f": back.reshape(-1, 3)}


def dome(bone):
    """What fills the hood, from ear to ear: its spot on the picture is where it stands as seen from before him."""
    a, b = np.meshgrid(np.linspace(-1.35, 1.35, 33), np.linspace(-1.45, 1.45, 41))
    d = np.stack([np.sin(a) * np.cos(b), np.sin(b), np.cos(a) * np.cos(b)], -1).reshape(-1, 3)
    r = np.array([0.104, 0.195, 0.07])
    i = np.arange(41 * 33).reshape(41, 33)
    f = np.concatenate([np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 3)])
    n = d / r
    j, w = np.zeros((len(d), 4), int), np.zeros((len(d), 4))
    j[:, 0], w[:, 0] = bone, 1
    return {"v": d * r + [0, 0.655, 0.03], "n": n / np.linalg.norm(n, axis=1, keepdims=True), "t": d[:, :2] * 0.5 + 0.5, "j": j, "w": w, "f": f}


def main():
    path, first = os.path.join(CONTENT, "characters", "anubis.glb"), os.path.join(CONTENT, "people", "before", "anubis_first.glb")
    if not people.File(path).doc["asset"].get("extras", {}).get("energy"):
        shutil.copy2(path, first)
    g = people.File(first)
    prims, nodes = g.doc["meshes"][0]["primitives"], g.doc["nodes"]
    head = next(i for i, b in enumerate(g.doc["skins"][0]["joints"]) if nodes[b]["name"].lower() == "bip01 head")
    made = []
    for i, p in enumerate(prims):
        q = hair.part(g, i)
        c = q["v"][q["f"]].mean(1)
        of = people.loose_parts(q)
        of = of if len(of) == len(q["f"]) else of[q["f"][:, 0]]
        keep = np.ones(len(of), bool)
        for k in np.unique(of):
            box = q["v"][q["f"][of == k]].reshape(-1, 3)
            if box[:, 1].min() > 0.55 and np.abs(box[:, 0]).max() < 0.1:      # the skull, and its jaw
                keep[of == k] = False
        hands = np.abs(c[:, 0]) > 0.43
        for part, fold in ((keep & ~(hands & ("Face" in g.doc["materials"][p["material"]]["name"])), 1.0), (keep & hands & ("Face" in g.doc["materials"][p["material"]]["name"]), 0.0)):
            if part.any():
                made.append(put(g, rounded(q, part, fold), p["material"]))
        print("%s: %d of %d triangles stay" % (g.doc["materials"][p["material"]]["name"], keep.sum(), len(keep)))
    g.doc["materials"].append({"name": "energy", "pbrMetallicRoughness": {"baseColorFactor": [0, 0, 0, 1], "metallicFactor": 0, "roughnessFactor": 1}})
    made.append(put(g, dome(head), len(g.doc["materials"]) - 1))
    g.doc["meshes"][0]["primitives"] = made
    g.doc["asset"].setdefault("extras", {})["energy"] = True
    g.write(path + ".part")
    os.replace(path + ".part", path)
    to = os.path.join(CONTENT, "hd", "anubis_crinkle_n.png")
    if not os.path.exists(to):
        h = crinkle(4096)
        h = h - blur(blur(h, 500), 500)
        x, y = (np.roll(h, 1, 1) - np.roll(h, -1, 1)) * 26, (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * 26
        n = np.sqrt(x * x + y * y + 1)
        a = np.dstack([x / n * 0.5 + 0.5, y / n * 0.5 + 0.5, 0.5 / n + 0.5, (h - h.min()) / (h.max() - h.min())])
        Image.fromarray((a.clip(0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(to + ".part", "PNG", compress_level=4)
        os.replace(to + ".part", to)
    print("%d triangles, %.1f MB" % (sum(g.doc["accessors"][p["indices"]]["count"] // 3 for p in made), os.path.getsize(path) / 1e6))


if __name__ == "__main__":
    main()
