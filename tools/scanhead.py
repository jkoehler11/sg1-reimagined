#!/usr/bin/env python3
"""Reads the ICT FaceKit (USC Institute for Creative Technologies, MIT licence; engine/facekit) once into content/facekit.npz:
the mean head, how 100 scans differ from it, and 53 expressions. Metres, y up, z ahead, as in the game."""
import glob
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(HERE, "tools"))              # python -I leaves this folder out
import room

KIT = os.path.join(HERE, "engine/facekit/FaceXModel")
OUT = os.path.join(HERE, "content/facekit.npz")


def places(path):
    with open(path, "rb") as f:
        rows = [r[2:] for r in f if r.startswith(b"v ")]
    return np.array(b" ".join(rows).split(), np.float32).reshape(-1, 3)


def whole(path):
    v, t, f, mats, now = [], [], [], [], ""
    for r in open(path):
        p = r.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            t.append([float(x) for x in p[1:3]])
        elif p[0] == "usemtl":
            now = p[1]
        elif p[0] == "f":
            c = [[int(y) - 1 if y else -1 for y in (x.split("/") + ["", ""])[:2]] for x in p[1:]]
            f.append(c if len(c) == 4 else c + [c[-1]])
            mats.append(now)
    return np.array(v, np.float32), np.array(t, np.float32), np.array(f, np.int32), np.array(mats)


def main():
    v, t, f, mats = whole(os.path.join(KIT, "generic_neutral_mesh.obj"))
    ids = sorted(glob.glob(os.path.join(KIT, "identity*.obj")))
    names = json.load(open(os.path.join(KIT, "vertex_indices.json")))["expressions"]
    known = {os.path.splitext(os.path.basename(p))[0] for p in glob.glob(os.path.join(KIT, "*.obj"))}
    shapes = sorted(n for n in known if not n.startswith("identity") and n != "generic_neutral_mesh")
    with ProcessPoolExecutor(room.workers(8, 0.4)) as pool:
        who = np.stack(list(pool.map(places, ids)))
        does = np.stack(list(pool.map(places, [os.path.join(KIT, n + ".obj") for n in shapes])))
    assert who.shape[1:] == v.shape and does.shape[1:] == v.shape
    np.savez(OUT, v=v, t=t, f=f, mats=mats, who=(who - v).astype(np.float32), does=(does - v).astype(np.float32), names=np.array(shapes))
    print("head", v.shape, "uv", t.shape, "faces", f.shape, "scans", who.shape, "expressions", len(shapes))
    print("size", np.ptp(v, axis=0), "low", v.min(0), "high", v.max(0), sorted(set(mats)))
    print("how much the scans differ:", np.linalg.norm(who - v, axis=2).mean(1)[:12].round(2), "listed but missing:", set(names) - known)


if __name__ == "__main__":
    main()
