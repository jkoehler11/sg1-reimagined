#!/usr/bin/env python3
"""How far the upper lids of each head have to go until its eyes are shut: content/people/lids.json, for face.gd. Run after faces.py."""
import json
import os
import sys

import numpy as np

import hair
import people
import shape

OUT = people.OUT if hasattr(people, "OUT") else os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content/people")


def turn(q, w):
    q = np.array(q, float) / np.linalg.norm(q)
    if q[3] < 0:
        q = -q
    a = 2 * np.arctan2(np.linalg.norm(q[:3]), q[3]) * w
    axis = q[:3] / max(np.linalg.norm(q[:3]), 1e-9)
    K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def one(name):
    g = people.File(os.path.join(OUT, name + ".glb"))
    d = g.doc
    skin = d["skins"][0]
    names = [d["nodes"][j]["name"] for j in skin["joints"]]
    book = os.path.join(OUT, "../faces/%s.json" % name)
    book = json.load(open(book if os.path.exists(book) else os.path.join(OUT, "../faces/grey.json")))
    rest = np.linalg.inv(g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
    prims = d["meshes"][0]["primitives"]
    parts = [hair.part(g, k) for k in range(len(prims))]
    ball = np.concatenate([p["v"] for k, p in enumerate(parts) if shape.is_eye(hair.what(g, k))])
    out = {}
    for b, f in (("BN-Blink_L", 17), ("BN-Blink_R", 18), ("BN-Blink_L", 18), ("BN-Blink_R", 17)):
        if b not in names or b not in book["bones"]:
            continue
        move = book["faces"][f][book["bones"].index(b)]
        if abs(move[6]) > 0.9999 and np.abs(move[:3]).max() < 1e-4:
            continue
        j = names.index(b)
        for p in parts:
            w = np.where(p["j"] == j, p["w"], 0).sum(1)
            if w.max() < 0.6:
                continue
            side = np.sign(p["v"][w > 0.6][:, 0].mean())
            mine = ball[ball[:, 0] * side > 0]
            c = (mine.max(0) + mine.min(0)) / 2
            v, t = p["v"], np.mod(p["t"], 1)
            lash = (t[:, 1] < 0.014) & ((t[:, 0] < 0.014) | (t[:, 0] > 0.986))
            near = ~lash & (np.abs(v[:, 0] - c[0]) < 0.006) & (np.abs(v[:, 1] - c[1]) < 0.02) & (v[:, 2] > c[2])
            lid = near & (w > 0.6)
            if not lid.any():
                continue
            want = shape.WANT[name]                        # where shape.py put the edges of the lids
            edge, low = c[1] + want.get("up", 4.0) / 1000, c[1] + want.get("low", -4.8) / 1000
            pick = lid & (np.abs(v[:, 1] - edge) < 0.0013)
            if not pick.any():
                continue
            def at(much):
                m = rest[j].copy()
                m[:3, 3] = m[:3, 3] + rest[names.index("BN-Head")][:3, :3] @ np.array(move[:3]) * much
                m[:3, :3] = m[:3, :3] @ turn(move[3:7], much)
                m = m @ np.linalg.inv(rest[j])
                there = v[pick] @ m[:3, :3].T + m[:3, 3]
                return (v[pick] + (there - v[pick]) * w[pick][:, None])[:, 1].max()
            a, z = 0.0, 5.0
            for _ in range(30):
                half = (a + z) / 2
                a, z = (half, z) if at(half) > low - 0.0002 else (a, half)
            out[str(f)] = round(float(np.clip(max(z, out.get(str(f), 0)), 0.8, 4.0)), 3)
            print("%-9s %s face %d: open %.1f mm, shut at %.2f (at 1.0 there are still %.1f mm)" % (name, b, f, (edge - low) * 1000, z, (at(1.0) - low) * 1000))
    return out


if __name__ == "__main__":
    all_ = {n: one(n) for n in ["oneill", "carter", "jackson", "tealc", "grey", "soldier", "hammond", "doctor", "walter", "engineer", "jaffa"]}
    json.dump(all_, open(os.path.join(OUT, "lids.json"), "w"), indent=1)
    print(all_)
