#!/usr/bin/env python3
"""Thor for the talk before mission 2: from content/characters/thor.glb and content/hd into content/people/thor.glb.

    .venv/bin/python tools/thor.py

The original's shapes are divided and rounded as those of the others (people.py), the eyes become a part of their own, and as the model has
no bone for the mouth, it gets a shape "talk" that opens it. The skin turns from brown to the pale grey the Asgard have in the series.
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import people

EYE = ((0.764, 0.086), 0.09)                                # where the picture of the face has the balls of the eyes
MOUTH = (0.6585, 0.527)                                     # and the middle of the mouth
TONE = {"ThorTex.utx.Thor_Face": 0.21, "ThorTex.utx.Thor_Torso": 0.2}
GREY = np.array([1.05, 0.985, 0.95])


def place_of(v, t, f, uv):
    """The point of the shape that shows this point of the picture."""
    a, b, c = t[f[:, 0]], t[f[:, 1]], t[f[:, 2]]
    d = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
    d = np.where(np.abs(d) < 1e-12, 1e-12, d)
    p = np.array(uv) - a
    y = (p[:, 0] * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * p[:, 1]) / d
    z = ((b[:, 0] - a[:, 0]) * p[:, 1] - p[:, 0] * (b[:, 1] - a[:, 1])) / d
    i = np.minimum(np.minimum(y, z), 1 - y - z).argmax()
    return v[f[i, 0]] * (1 - y[i] - z[i]) + v[f[i, 1]] * y[i] + v[f[i, 2]] * z[i]


WIDER = [1.09, 1.11, 1.06]                                  # much more, and they come through the lids
AHEAD = 0.0015

def shape():
    people.shape("thor")
    path = os.path.join(people.HERE, "content/people/thor.glb")
    g = people.File(path)
    m = g.doc["meshes"][0]
    names = [x["name"].lower() for x in g.doc["materials"]]
    face = next(p for p in m["primitives"] if "face" in names[p["material"]])
    at = {k: g.read(face["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0")}
    f = g.read(face["indices"]).reshape(-1, 3).astype(np.int64)
    v, t = at["POSITION"].astype(float), at["TEXCOORD_0"].astype(float)
    ball = (np.hypot(*(t[f].mean(1) - EYE[0]).T) < EYE[1])
    mouth = place_of(v, t, f[~ball], MOUTH)
    print("mouth at", mouth.round(3), "; %d triangles of the eyes" % ball.sum())
    d = v - mouth
    side, up, deep = np.abs(d[:, 0]), d[:, 1], np.abs(d[:, 2])
    near = np.clip(1 - np.hypot(side / 0.021, deep / 0.03), 0, 1) ** 0.7
    lower = np.where(up < 0, np.exp(-np.clip(-up - 0.004, 0, None) / 0.017), np.exp(-(up / 0.0011) ** 2))
    upper = np.where(up > 0.0009, np.exp(-(up - 0.0009) / 0.008), 0)
    move = np.zeros_like(v)
    move[:, 1] = near * (upper * 0.0012 - lower * 0.0062)
    move[:, 2] -= near * lower * 0.0016
    for p in m["primitives"]:
        n = g.doc["accessors"][p["attributes"]["POSITION"]]["count"]
        p["targets"] = [{"POSITION": g.add((move if p is face else np.zeros((n, 3))).astype(np.float32), "VEC3", 34962)}]
    m["weights"] = [0.0]
    m["extras"] = {"targetNames": ["talk"]}
    balls = np.unique(f[ball])
    for left in (True, False):                              # the series has them larger, and they fill the lids
        one = balls[(v[balls, 0] > 0) == left]
        middle = (v[one].min(0) + v[one].max(0)) / 2
        v[one] = middle + (v[one] - middle) * WIDER + [0, 0, AHEAD]
        print("an eye at", middle.round(3), "wide", np.ptp(v[one], axis=0).round(3))
    face["attributes"]["POSITION"] = g.add(v.astype(np.float32), "VEC3", 34962)
    eye = dict(face, attributes=dict(face["attributes"]), indices=g.add(f[ball].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963), material=len(names))
    face["indices"] = g.add(f[~ball].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)
    g.doc["materials"].append({"name": "thor ball", "pbrMetallicRoughness": {"baseColorFactor": [0.004, 0.004, 0.006, 1], "metallicFactor": 0, "roughnessFactor": 0.06}})
    m["primitives"].append(eye)
    g.write(path)


def skin(name, light):
    file = os.path.join(people.HERE, "content/hd", name + "_c.png")
    c = people.linear(np.asarray(Image.open(file).convert("RGB")).astype(np.float32) / 255)
    l = c @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    body = l > 0.012
    usual = np.median(l[body])
    hue = c / np.maximum(l, 1e-4)[..., None]
    grey = 1 + (hue - 1) * 0.3
    new = light * np.minimum((l / usual) ** 0.85, 2.4)
    out = people.screen(new[..., None] * grey * GREY)
    alpha = np.asarray(Image.fromarray((body * 255).astype(np.uint8)).resize((512, 512), Image.BOX).resize(l.shape[::-1], Image.BILINEAR)) / 255.0
    Image.fromarray((np.dstack([out, np.clip(alpha * 1.4, 0, 1)]) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(people.HERE, "content/people", name + "_c.png"), compress_level=1)
    print("%s: usual light %.3f, now %.3f" % (name, usual, light))


if __name__ == "__main__":
    shape()
    for name, light in TONE.items():
        skin(name, light)
