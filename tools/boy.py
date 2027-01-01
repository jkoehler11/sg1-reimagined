#!/usr/bin/env python3
"""Shifu, made as fine as the others: rounder clothes with folds, hands with fingers, and a figure that newhead.py can give a head to.

    .venv/bin/python tools/boy.py        after shifu.py, enhance.py and people.py; then newhead.py shifu

His figure on the disc has 2000 triangles and no pictures. The clothes keep its shape, divided twice, and get colours by what each piece is, then the folds and
seams of cloth.py. The hands are Carter's, smaller, laid on his own bones. The head is only prepared here (its skin, and eyes where his are); newhead.py mixes
a child's from the scans: it is nobody's likeness. Writes content/people/shifu.glb and shifu_robe, shifu_sleeves.
"""
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import room
import cloth
import hair
import people
import shape
from faces import OUT, put, value_noise
from newskin import material
from people import HERE, screen, unit

SIZE = 4096
MIDDLE = np.array([1.866, 0, 0])                          # he stands beside the middle of his own file; the tools count from the middle
# linear colours: robe, tunic below it, trousers, cord, shoe, sole
ROBE, TUNIC, TROUSERS, CORD, SHOE, SOLE = ((0.105, 0.017, 0.013), (0.27, 0.165, 0.085), (0.060, 0.020, 0.015), (0.20, 0.125, 0.062), (0.075, 0.042, 0.022), (0.03, 0.02, 0.014))
HAND = 0.86                                               # of Carter's


def islands(q):
    """The pieces that the picture is cut into: a number for each corner."""
    low = np.arange(len(q["v"]))
    while True:
        least, new = low[q["f"]].min(1), low.copy()
        for k in range(3):
            np.minimum.at(new, q["f"][:, k], least)
        if (new == low).all():
            return low
        low = new


def rest(g):
    s = g.doc["skins"][0]
    return [g.doc["nodes"][j]["name"].lower() for j in s["joints"]], np.linalg.inv(g.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))


def hands(g, whose="carter", size=HAND):
    """Carter's hands on his bones: each corner goes where its bones have gone. (jacob.py takes Jackson's.)"""
    c = people.File(os.path.join(OUT, whose + ".glb"))
    k = next(i for i in range(len(c.doc["meshes"][0]["primitives"])) if "hands" in hair.what(c, i))
    q = hair.part(c, k)
    names, stand = rest(c)
    mine, his = rest(g)
    to = np.array([mine.index(n) if n in mine else mine.index(n.replace("nub", "")) if n.replace("nub", "") in mine else -1 for n in names])
    v, n = np.zeros_like(q["v"]), np.zeros_like(q["n"])
    total = np.zeros(len(v))
    for j in np.unique(q["j"][q["w"] > 0]):
        if to[j] < 0:
            print("no bone for", names[j])
            continue
        m = his[to[j]] @ np.diag([size, size, size, 1]) @ np.linalg.inv(stand[j])
        w = (q["w"] * (q["j"] == j)).sum(1)
        v += w[:, None] * (q["v"] @ m[:3, :3].T + m[:3, 3])
        n += w[:, None] * (q["n"] @ m[:3, :3].T)
        total += w
    q["v"], q["n"], q["j"] = v / total[:, None], unit(n), np.maximum(to[q["j"]], 0)
    i = c.doc["meshes"][0]["primitives"][k]["material"]
    title = c.doc["images"][c.doc["textures"][c.doc["materials"][i]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["name"]
    return q, title


def paint(title, pieces):
    """pieces: (part, colour, kind) in the order they are laid on."""
    c, on = np.zeros((SIZE, SIZE, 3), np.float32), np.zeros((SIZE, SIZE), bool)
    for q, colour, kind in pieces:
        p, here = lay(q)
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        one = np.broadcast_to(np.array(colour, np.float32), c.shape).copy()
        if kind == "vest":                                # the tunic shows at the collar and where the robe is open
            open_ = 0.052 - np.maximum(1.300 - y, 0) * 0.36 - np.abs(x)
            soft = lambda a, w: np.clip(a / w + 0.5, 0, 1)
            inside = np.maximum(soft(y - 1.300, 0.0012), soft(open_, 0.0012) * (z > 0.02))
            band = np.exp(-(y - 0.915) ** 2 / 0.030 ** 2) > 0.75
            one = one * (1 - inside[..., None]) + np.array(TUNIC, np.float32) * inside[..., None]
            edge = np.exp(-((y - 1.300) / 0.0018) ** 2) + 0.7 * np.exp(-((y - 1.355) / 0.002) ** 2)
            edge = edge + (np.exp(-(open_ / 0.0015) ** 2) + 0.6 * np.exp(-((open_ + 0.012) / 0.0010) ** 2)) * (z > 0.02) * (y < 1.300) * (y > 1.14)
            one *= (1 - 0.45 * np.clip(edge, 0, 1))[..., None]
            one = np.where(band[..., None], np.array(CORD, np.float32) * 0.55, one)
            far = np.linalg.norm(p - self_button, axis=-1)
            brass = np.clip((0.0075 - far) / 0.0010, 0, 1)[..., None]
            one = one * (1 - brass) + np.array([0.09, 0.05, 0.025], np.float32) * brass
        if kind == "sleeve":                              # a border at the wide end
            border = (y < 0.765) & (y > 0.742)
            one = np.where(border[..., None], np.array(TUNIC, np.float32) * 0.55, one)
        if kind == "cord":
            twist = np.sin((y * 900 + x * 700))
            one *= (0.85 + 0.25 * twist)[..., None]
        worn = 1 + 0.10 * value_noise(p * 7, 3) + 0.10 * value_noise(p * 45, 5) + 0.10 * value_noise(p * [900, 260, 900], 6) + 0.08 * value_noise(p * [260, 900, 260], 8)
        one *= np.clip(worn, 0.5, 1.5)[..., None].astype(np.float32)
        if kind in ("trousers", "robe"):                 # dust from the ground
            dust = np.clip((0.36 - y) / 0.35, 0, 1)[..., None] * 0.35
            one = one * (1 - dust) + np.array([0.19, 0.13, 0.08], np.float32) * dust
        c[here] = one[here]
        on |= here
    from scipy.ndimage import distance_transform_edt
    near = distance_transform_edt(~on, return_distances=False, return_indices=True)
    c = c[near[0], near[1]]
    for d in (OUT, cloth.PLAIN):
        os.makedirs(d, exist_ok=True)
    flat = np.dstack([np.full(on.shape, x, np.float32) for x in (0.5, 0.5, 1.0, 0.25)])
    for end, a in (("_c", np.dstack([screen(c), np.ones(on.shape, np.float32)])), ("_n", flat)):
        from PIL import Image
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(cloth.PLAIN, title + end + ".png"), compress_level=1)


def lay(q):
    """Where on the body each dot of the picture lies."""
    p, on = np.zeros((SIZE, SIZE, 3), np.float32), np.zeros((SIZE, SIZE), bool)
    t = q["t"][q["f"]]
    t = (t - np.floor(t.mean(1, keepdims=True))) * SIZE - 0.5
    for one, uv in zip(q["f"], t):
        x, y = uv[:, 0], uv[:, 1]
        x0, x1, y0, y1 = max(int(np.floor(x.min())) - 1, 0), min(int(np.ceil(x.max())) + 2, SIZE), max(int(np.floor(y.min())) - 1, 0), min(int(np.ceil(y.max())) + 2, SIZE)
        det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if x1 <= x0 or y1 <= y0 or abs(det) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        a = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / det
        b = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / det
        ok = (a >= -0.01) & (b >= -0.01) & (a + b <= 1.01)
        v = q["v"][one]
        p[y0:y1, x0:x1][ok] = (a[..., None] * v[0] + b[..., None] * v[1] + (1 - a - b)[..., None] * v[2])[ok]
        on[y0:y1, x0:x1][ok] = True
    return p, on


def finer(q, times=2):
    for _ in range(times):
        q = people.divide(q, people.smooth_normals([q])[0])
    q["n"] = people.smooth_normals([q])[0]
    return q


def take(q, at, which):
    return people.take_faces(q, np.isin(at[q["f"][:, 0]], which))


def together(parts):
    base, out = 0, {k: [] for k in "vntjwf"}
    for p in parts:
        for k in "vntjw":
            out[k].append(p[k])
        out["f"].append(p["f"] + base)
        base += len(p["v"])
    return {k: np.concatenate(a) for k, a in out.items()}


def main():
    global self_button
    g = people.File(os.path.join(HERE, "content/characters/shifu.glb"))
    d, s = g.doc, g.doc["skins"][0]
    names, stand = rest(g)
    stand[:, :3, 3] -= MIDDLE
    s["inverseBindMatrices"] = g.add(np.linalg.inv(stand).transpose(0, 2, 1).reshape(-1, 16).astype(np.float32), "MAT4", 0)
    del d["bufferViews"][-1]["target"]
    root = d["nodes"][s["joints"][0]]                      # and he stands there when no move is played
    root["translation"] = [root["translation"][0] - float(MIDDLE[0])] + root["translation"][1:]
    body, more = hair.part(g, 0), hair.part(g, 1)
    for q in (body, more):
        q["v"] = q["v"] - MIDDLE
    a, b = islands(body), islands(more)
    mid = lambda q, at, i: q["v"][at == i].mean(0)
    size = lambda q, at, i: np.ptp(q["v"][at == i], axis=0)
    cut = {}
    for i in np.unique(a):
        m, w = mid(body, a, i), size(body, a, i)
        kind = "vest" if m[1] > 1.0 else "sole" if w[1] < 0.03 else "shoe" if m[1] < 0.12 else "cord" if abs(m[0]) < 0.03 and w[0] < 0.27 else "robe" if abs(m[0]) < 0.1 else "trousers"
        cut.setdefault(kind, []).append(take(body, a, [i]))
    for i in np.unique(b):
        m, w = mid(more, b, i), size(more, b, i)
        kind = "sleeve" if w[1] > 0.4 and m[1] > 0.9 else "leg" if m[1] < 0.65 and w[1] > 0.4 else "hands" if m[1] < 0.8 else "balls" if len(more["f"][b[more["f"][:, 0]] == i]) == 8 else "head"
        cut.setdefault(kind, []).append(take(more, b, [i]))
    print({k: len(x) for k, x in cut.items()})
    cut = {k: together(x) for k, x in cut.items()}
    # welded before they are divided, so that the light goes over the borders of the pictures and from the shoulders to the sleeves
    first, second = together([cut[k] for k in ("vest", "robe", "trousers", "cord", "shoe", "sole")]), together([cut["sleeve"], cut["leg"]])
    clothes = finer(together([first, second]))
    of = np.tile(np.arange(len(first["f"]) + len(second["f"])) >= len(first["f"]), 16)      # divide() keeps the order, four times over
    robe, sleeves = people.take_faces(clothes, ~of), people.take_faces(clothes, of)
    head = finer(cut["head"])
    n = cut["vest"]["v"]
    front = n[(np.abs(n[:, 0]) < 0.03) & (n[:, 1] > 1.29)]
    self_button = np.array([0.004, 1.322, front[:, 2].max()])
    paint("shifu_robe", [(cut[k], c, k) for k, c in (("robe", ROBE), ("trousers", TROUSERS), ("vest", ROBE), ("cord", CORD), ("shoe", SHOE), ("sole", SOLE))])
    paint("shifu_sleeves", [(cut["sleeve"], np.array(ROBE) * 1.08, "sleeve"), (cut["leg"], TROUSERS, "trousers")])
    paws, title = hands(g)
    d["materials"][0]["name"], d["materials"][1]["name"] = "slot0 shifu_old", "slot1 shifu_head"
    prims = [put(g, robe, material(g, "slot2 shifu_robe", "shifu_robe")), put(g, sleeves, material(g, "slot3 shifu_sleeves", "shifu_sleeves")),
             put(g, paws, material(g, "slot4 shifu_hands", title)), put(g, head, 1)]
    one = [cut["balls"]["v"][cut["balls"]["v"][:, 0] * side > 0].mean(0) for side in (1, -1)]
    bones = names.index("bip01 head")
    eyes = []
    for side, c in zip((1, -1), one):
        v, no, t, f, light = shape.ball(np.array([c[0], c[1], cut["balls"]["v"][:, 2].max() - 0.0153]), 0.0153, (0.005, -0.005, -0.0145, 0.0145, side))
        eyes.append({"v": v, "n": no, "t": t, "f": f, "j": np.repeat([[bones, 0, 0, 0]], len(v), 0), "w": np.repeat([[1.0, 0, 0, 0]], len(v), 0)})
    e = together(eyes)
    front_ = e["v"][:, 2] > e["v"][:, 2].max() - 0.02      # what newhead.py looks at is the front of the eyes
    e = people.take_faces(e, front_[e["f"]].all(1))
    prims.append(put(g, e, material(g, "slot5 shifu_eye", "shifu_eye"), np.ones((len(e["v"]), 4))))
    d["meshes"][0]["primitives"] = prims
    d["images"][0]["name"], d["images"][1]["name"] = [i["name"] for i in d["images"][:2]]
    path = os.path.join(OUT, "shifu.glb")
    g.write(path + ".new")
    os.replace(path + ".new", path)
    print("shifu: eyes at", np.round(one, 4).tolist(), "; triangles", [len(q["f"]) for q in (robe, sleeves, paws, head, e)])
    with ProcessPoolExecutor(room.workers(2, 7.5)) as pool:
        list(pool.map(cloth.dress, ("shifu_robe", "shifu_sleeves")))


if __name__ == "__main__":
    main()
