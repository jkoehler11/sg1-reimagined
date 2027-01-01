#!/usr/bin/env python3
"""Short hair for the people: run after costumes.py, once. Adds to content/people/NAME.glb.

    .venv/bin/python tools/hair.py [NAME ...]

The original paints hair on a smooth head. Here thin layers stand above it, and the shader (FUR in prototype/looks.gd) cuts strands out of them.
Daniel's bandana and Carter's cap have the shape of a head: they become the scalp, with the forehead below the hairline as skin.
Where a head has been given its hair already it is made anew.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

import people
from people import HERE, unit

EYE = {"oneill": 0.704, "carter": 0.6335, "jackson": 0.716, "tealc": 0.704, "grey": 0.708, "soldier": 0.709, "jaffa": 0.775}
EAR = {"oneill": (-0.015, -0.057), "jackson": (-0.017, -0.026), "tealc": (-0.012, -0.034), "grey": (-0.01, -0.068)}      # above the eyes, behind the middle
# metres long, layers
LOOK = {"oneill": (0.0055, 9), "carter": (0.017, 18), "jackson": (0.014, 16), "tealc": (0.0032, 8), "grey": (0.0022, 6), "soldier": (0.004, 8), "jaffa": (0.004, 8)}
HEAD = {"oneill": "oneill_head", "jackson": "jackson_head", "tealc": "tealc_head", "grey": "Grey_Face", "soldier": "thomas", "jaffa": "light_serpent_head_SS"}


def part(g, k):
    p = g.doc["meshes"][0]["primitives"][k]
    a = p["attributes"]
    w = g.read(a["WEIGHTS_0"]).astype(float)
    if g.doc["accessors"][a["WEIGHTS_0"]]["componentType"] == 5121:
        w /= 255
    return {"v": g.read(a["POSITION"]).astype(float), "n": g.read(a["NORMAL"]).astype(float), "t": g.read(a["TEXCOORD_0"]).astype(float),
            "j": g.read(a["JOINTS_0"]).astype(np.int64), "w": w, "f": g.read(p["indices"]).reshape(-1, 3).astype(np.int64)}


def what(g, k):
    return g.doc["materials"][g.doc["meshes"][0]["primitives"][k]["material"]]["name"]


def welded(v):
    _, at = np.unique(np.round(v * 4000).astype(np.int64), axis=0, return_inverse=True)
    return at.ravel()


def edges(f, at):
    e = np.sort(np.concatenate([at[f][:, [0, 1]], at[f][:, [1, 2]], at[f][:, [2, 0]]]), 1)
    return np.unique(e, axis=0, return_counts=True)


def smooth(q, times, rim=True):
    """Evens the shape out; the open rim stays where it is."""
    at = welded(q["v"])
    n = at.max() + 1
    p = np.zeros((n, 3))
    p[at] = q["v"]
    e, uses = edges(q["f"], at)
    hold = np.zeros(n, bool)
    if rim:
        hold[e[uses == 1].ravel()] = True
    many = np.bincount(e.ravel(), minlength=n)[:, None]
    for _ in range(times):
        s = np.zeros_like(p)
        np.add.at(s, e[:, 0], p[e[:, 1]])
        np.add.at(s, e[:, 1], p[e[:, 0]])
        p = np.where(hold[:, None], p, p * 0.4 + 0.6 * s / np.maximum(many, 1))
    q["v"] = p[at]
    q["n"] = people.smooth_normals([q])[0]
    return q


def picture(g, k):
    m = g.doc["materials"][g.doc["meshes"][0]["primitives"][k]["material"]]
    name = g.doc["images"][g.doc["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["name"]
    path = os.path.join(HERE, "content/people", name + "_c.png")
    return np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255


def seen(pic, t):
    h, w = pic.shape[:2]
    u = np.mod(t, 1.0)
    return pic[np.clip((u[:, 1] * h).astype(int), 0, h - 1), np.clip((u[:, 0] * w).astype(int), 0, w - 1)]


def soft(a, low, high):
    a = np.clip((a - low) / (high - low), 0, 1)
    return a * a * (3 - 2 * a)


def layers(q, dense, bare, long, count, middle, side, droop, scalp=False):
    """The part of q that has hair, count times above itself."""
    keep = (dense[q["f"]] > 0.02).any(1) | bare
    used, f = np.unique(q["f"][keep], return_inverse=True)
    f = f.reshape(-1, 3)
    v, n, d = q["v"][used], unit(q["n"][used]), dense[used]
    way = unit(v - middle)
    angle = np.arccos(np.clip(way[:, 1], -1, 1))
    flat = way[:, [0, 2]] / np.maximum(np.linalg.norm(way[:, [0, 2]], axis=1, keepdims=True), 1e-6)
    uv = flat * angle[:, None] * 0.095                       # metres along the head from its top: no seams
    a, b = np.array([side * 0.4, -0.05]), np.array([side, 0.05])      # the parting: hair lies away from it
    s = np.clip(((uv - a) @ (b - a)) / max((b - a) @ (b - a), 1e-9), 0, 1)[:, None]
    flow = uv - (a + (b - a) * s)
    flow = unit(np.c_[flow + unit(np.c_[flow, np.zeros(len(uv))])[:, :2] * 0.004 + [0, -0.012], np.zeros(len(uv))])[:, :2]      # and a little back
    V, C, F = [], [], []
    for i, k in enumerate(range(0 if scalp else 1, count)):
        h = k / (count - 1)
        lift = n * (h * long * (0.25 + 0.75 * d))[:, None]
        lift[:, 1] -= h * h * long * droop * d
        V.append(v + lift + n * 0.0004)
        C.append(np.c_[np.full(len(v), h), d, flow * 0.5 + 0.5])
        F.append((f if k or scalp is True else f[(d[f] > 0.55).all(1)]) + i * len(v))      # "thick": a dark ground only well inside the hair
    count = len(V)
    return {"v": np.concatenate(V), "n": np.tile(n, (count, 1)), "t": np.tile(uv, (count, 1)), "c": np.concatenate(C), "f": np.concatenate(F),
            "j": np.tile(q["j"][used], (count, 1)), "w": np.tile(q["w"][used], (count, 1))}


def add(g, q, title, colour=(0.2, 0.12, 0.08)):
    doc = g.doc
    doc["materials"].append({"name": title, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6, "baseColorFactor": [float(x) for x in colour] + [1.0]}})
    joint = np.uint8 if q["j"].max() < 256 else np.uint16
    doc["meshes"][0]["primitives"].append({"attributes": {
        "POSITION": g.add(q["v"].astype(np.float32), "VEC3", 34962), "NORMAL": g.add(q["n"].astype(np.float32), "VEC3", 34962), "TEXCOORD_0": g.add(q["t"].astype(np.float32), "VEC2", 34962),
        "COLOR_0": g.add(np.clip(q["c"], 0, 1).astype(np.float32), "VEC4", 34962), "JOINTS_0": g.add(q["j"].astype(joint), "VEC4", 34962), "WEIGHTS_0": g.add(q["w"].astype(np.float32), "VEC4", 34962)},
        "indices": g.add(q["f"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963), "material": len(doc["materials"]) - 1})


def put_faces(g, k, f):
    g.doc["meshes"][0]["primitives"][k]["indices"] = g.add(f.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)


def one(name):
    path = os.path.join(HERE, "content/people", name + ".glb")
    g = people.File(path)
    prims = g.doc["meshes"][0]["primitives"]
    g.doc["meshes"][0]["primitives"] = prims = [p for p in prims if " fur" not in g.doc["materials"][p["material"]]["name"]]
    long, count = LOOK[name]
    eye = EYE[name]
    middle = np.array([0.0, eye + 0.02, -0.02])
    names = [what(g, k) for k in range(len(prims))]
    made = 0
    if name in ("jackson", "carter") and not any("packs" in n and part(g, k)["v"][np.unique(part(g, k)["f"])][:, 1].max() > 0.6 for k, n in enumerate(names)):
        raise SystemExit("%s has no cap any more: run people.py and costumes.py first" % name)
    if name in HEAD and name != "tealc":                  # his head is shaved: no hair stands on it
        k = next(i for i, n in enumerate(names) if HEAD[name] in n)
        q = part(g, k)
        v = q["v"]
        if name == "jaffa":
            piece = people.loose_parts(q)
            big = piece[v[:, 1].argmax()]
            dense = (piece == big) * 1.0
            q = smooth(q, 2)
            rim = v[:, 1]
            dense *= soft(rim, 0.722, 0.73)
        else:
            c = seen(picture(g, k), q["t"])
            light = people.linear(c[:, :3]) @ [0.2126, 0.7152, 0.0722]
            usual = np.median(light[(c[:, 3] > 0.9) & (v[:, 2] > 0.02)])
            dark = 1 - soft(light, usual * 0.18, usual * 0.55)
            place = np.maximum(soft(-v[:, 2], -0.045, -0.02), soft(v[:, 1], eye + 0.055, eye + 0.07)) * soft(v[:, 1] - 0.55 * np.minimum(v[:, 2] + 0.03, 0) * -1, eye - 0.07, eye - 0.045)
            if name in ("oneill", "soldier", "carter"):       # the cap has the rest
                place *= soft(-v[:, 2], -0.03, -0.01)
            dark = soft(dark, 0.25, 0.8)
            if name in EAR:                                      # none in the ears nor on them
                up, back = EAR[name]
                place *= soft(((v[:, 1] - eye - up) / 0.037) ** 2 + ((v[:, 2] - back) / 0.0235) ** 2, 0.85, 1.2)
            place *= 1 - soft(np.abs(v[:, 0]), 0.0795, 0.083) * (np.abs(v[:, 1] - eye + 0.01) < 0.035)      # not on the ears
            dense = dark * place
            if name == "grey":
                # the painting is blotchy: the hairline goes from the forehead over the temple before the ear and round it to the neck
                line = eye + np.interp(v[:, 2], [-0.14, -0.1, -0.055, -0.045, 0.0, 0.03, 0.06, 0.09], [-0.06, -0.045, 0.02, 0.012, 0.02, 0.046, 0.062, 0.07])
                line += 0.004 * np.sin(v[:, 0] * 160) + 0.012 * soft(np.abs(np.abs(v[:, 0]) - 0.045), 0.02, 0.0) * soft(v[:, 2], 0.02, 0.05)      # a little higher at the temples
                up, back = EAR[name]
                dense = soft(v[:, 1] - line, -0.004, 0.012) * soft(((v[:, 1] - eye - up) / 0.037) ** 2 + ((v[:, 2] - back) / 0.0235) ** 2, 0.85, 1.2)
            # even it out over the corners
            at = welded(v)
            e, _ = edges(q["f"], at)
            d = np.zeros(at.max() + 1)
            np.maximum.at(d, at, dense)
            many = np.maximum(np.bincount(e.ravel(), minlength=len(d)), 1)
            for _ in range(2):
                s = np.zeros_like(d)
                np.add.at(s, e[:, 0], d[e[:, 1]])
                np.add.at(s, e[:, 1], d[e[:, 0]])
                d = 0.5 * d + 0.5 * s / many
            dense = d[at]
        r = layers(q, dense, np.zeros(len(q["f"]), bool), long if name != "jackson" else 0.007, count, middle, 0.0, 0.3, "thick" if name == "grey" else False)      # the skin painted under it is pale
        add(g, r, "slot20 head fur %s" % name)
        made += len(r["f"])
    if name in ("jackson", "carter"):
        k = next(i for i, n in enumerate(names) if "packs" in n)
        q = part(g, k)
        piece = people.loose_parts(q)
        head = [p for p in np.unique(piece) if q["v"][piece == p][:, 1].max() > 0.6]
        cap = max(head, key=lambda p: (piece == p).sum())
        of = piece[q["f"][:, 0]]
        s = people.take_faces(q, of == cap)
        put_faces(g, k, q["f"][~np.isin(of, head)])
        mid = s["v"][s["f"]].mean(1)
        if name == "carter":                                 # without the peak
            s = people.take_faces(s, (mid[:, 2] < 0.098) & ~((mid[:, 2] > 0.07) & (mid[:, 1] < 0.668)))
        a, b, c = (s["v"][s["f"][:, i]] for i in range(3))
        out = np.sum(unit(np.cross(b - a, c - a)) * unit((a + b + c) / 3 - middle), axis=1)
        s = people.take_faces(s, out * np.sign(np.median(out)) > 0.12)      # not what is turned in under the rim
        at = welded(s["v"])
        e, uses = edges(s["f"], at)
        rim = np.zeros(at.max() + 1, bool)
        rim[e[uses == 1].ravel()] = True
        low = rim[at] & (s["v"][:, 2] > 0.02)
        s["v"][low] += [0, -0.007, -0.002]                   # down over the edge of the face
        # the front of a cap stands off: lay it on the forehead that the face begins with
        k = next(i for i, n in enumerate(names) if n.lower().endswith(("jackson_head_s", "carter_head_s")))
        b = part(g, k)["v"]
        top = b[(b[:, 1] > b[b[:, 2] > 0.04][:, 1].max() - 0.014) & (b[:, 2] > 0.0)]
        x = np.abs(s["v"][:, 0])
        reach = np.array([top[np.abs(np.abs(top[:, 0]) - a).argsort()[:6], 2].max() for a in x])
        front = soft(s["v"][:, 2], 0.0, 0.02) * (1 - soft(s["v"][:, 1], eye + 0.05, eye + 0.1))
        s["v"][:, 2] = np.where(front > 0, s["v"][:, 2] * (1 - front) + np.minimum(s["v"][:, 2], reach + 0.0015) * front, s["v"][:, 2])
        wide = np.abs(top[:, 0]).max()
        s["v"][:, 0] = np.where((front > 0.5) & (x > wide), np.sign(s["v"][:, 0]) * (wide + 0.001), s["v"][:, 0])
        s = smooth(s, 24 if name == "carter" else 14)
        s["n"] = people.smooth_normals([s])[0]
        line = eye + 0.066 + 0.006 * np.cos(s["v"][:, 0] * 70) + 0.003 * np.sin(s["v"][:, 0] * 210)      # the hairline over the forehead
        face = soft(s["v"][:, 2], 0.03, 0.055) * (1 - soft(s["v"][:, 1], line - 0.006, line + 0.012))
        r = layers(s, 1 - face, np.ones(len(s["f"]), bool), long, count, middle, 0.022 if name == "jackson" else -0.026, 0.35, True)
        k = next(i for i, n in enumerate(names) if n.lower().endswith(("jackson_head_s", "carter_head_s")))      # its skin is that of the brow below it
        b = part(g, k)
        near = (b["v"][:, 2] > 0.05) & (b["v"][:, 1] > eye + 0.02) & (np.abs(b["v"][:, 0]) < 0.04)
        c = people.linear(seen(picture(g, k), b["t"][near])[:, :3])
        print("   brow", len(c), np.median(c, 0).round(3))
        add(g, r, "slot21 head fur %s" % name, np.median(c, 0))
        made += len(r["f"])
    g.write(path)
    print("%s: %d triangles of hair" % (name, made))


if __name__ == "__main__":
    for n in sys.argv[1:] or LOOK:
        one(n)
