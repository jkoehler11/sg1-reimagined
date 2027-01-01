#!/usr/bin/env python3
"""The other side of the Zat. The original's first-person model has no faces where the player never looks, so that from his right it was a hollow
half and seemed to hang beside the hand. The side that is there is mirrored over its middle. zatside.py IN.glb OUT.glb (after people.py)"""
import json, struct, sys
import numpy as np
from scipy.optimize import minimize
from scipy.spatial import cKDTree

KIND = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
NEAR = 0.003                                 # a mirrored face this close to one that is there is not needed


def main():
    b = open(sys.argv[1], "rb").read()
    n = struct.unpack_from("<I", b, 12)[0]
    d, data = json.loads(b[20:20+n]), bytearray(b[28+n:])
    if d["asset"].get("extras", {}).get("both_sides"):
        sys.exit("it has both sides already")

    def read(i):
        a = d["accessors"][i]
        v, t, k = d["bufferViews"][a["bufferView"]], np.dtype(KIND[a["componentType"]]), WIDE[a["type"]]
        return np.array(np.ndarray((a["count"], k), t, bytes(data), v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride") or t.itemsize*k, t.itemsize)))

    def put(i, x):                           # the same accessor with other numbers
        while len(data) % 4:
            data.append(0)
        a = d["accessors"][i]
        d["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": x.nbytes})
        data.extend(np.ascontiguousarray(x).tobytes())
        a.update(bufferView=len(d["bufferViews"])-1, byteOffset=0, count=len(x))
        if "min" in a:
            a.update(min=x.min(0).tolist(), max=x.max(0).tolist())

    p = max((p for m in d["meshes"] for p in m["primitives"]), key=lambda p: d["accessors"][p["indices"]]["count"])
    at = {k: read(i) for k, i in p["attributes"].items()}
    tri = read(p["indices"]).reshape(-1, 3)
    v = at["POSITION"].astype(float)
    names = [d["nodes"][j]["name"] for j in d["skins"][0]["joints"]]
    neck = np.array(["Sheath" not in x for x in names])      # the two wings of its mouth are both there
    share = (neck[at["JOINTS_0"].astype(int)] * at["WEIGHTS_0"]).sum(1)
    mine = tri[(share[tri] > 0.5).all(1)]

    # points all over what is there, with the way each faces
    r = np.random.default_rng(1)
    def cover(t, many):
        n = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
        size = np.linalg.norm(n, axis=1)
        i = r.choice(len(t), many, p=size/size.sum())
        w = r.dirichlet([1, 1, 1], many)
        return (t[i] * w[:, :, None]).sum(1), n[i] / size[i, None]
    here, faces = cover(v[mine], 60000)
    tree = cKDTree(np.c_[here, faces*0.01])

    # its middle: where the mirrored one falls upon itself; the neck leans and bends a little, so it is no plane
    scale = np.abs(v[mine]).max()
    terms = lambda q: np.stack([np.ones(len(q)), q[:, 0], q[:, 1], q[:, 0]*q[:, 1]/scale, q[:, 0]**2/scale, q[:, 1]**2/scale], 1)
    some, way = here[::20], faces[::20]
    def off(c):
        q, w = some.copy(), way * [1, 1, -1]
        q[:, 2] = 2*terms(some) @ c - some[:, 2]
        far = np.sort(tree.query(np.c_[q, w*0.01])[0])
        return far[:len(far)*6//10].mean()                       # what has no other side yet does not count
    c = np.array([(here[:, 2].min()+here[:, 2].max())/2, 0, 0, 0, 0, 0])
    c = min((minimize(off, c + [x, 0, 0, 0, 0, 0], method="Nelder-Mead", options={"maxiter": 3000, "initial_simplex": c + [x, 0, 0, 0, 0, 0] + np.r_[np.zeros((1, 6)), np.diag([0.006, 0.1, 0.1, 0.1, 0.1, 0.1])]}) for x in (-0.01, 0, 0.01)), key=lambda f: f.fun)
    print("mirrored it falls within %.2f mm of itself" % (c.fun*1000))
    m = v.copy()
    m[:, 2] = 2*terms(v) @ c.x - v[:, 2]
    turned = mine[:, ::-1]
    t = m[turned]
    n = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-15
    there = np.stack([tree.query(np.c_[q, n*0.01])[0] < NEAR for q in (t[:, 0], t[:, 1], t[:, 2], t.mean(1))]).all(0)
    _, one = np.unique((v / 2e-5).round().astype(int), axis=0, return_inverse=True)      # corners that only their pictures part are the same
    one = one.ravel()
    touch = np.zeros(one.max()+1, bool)
    touch[one[turned[~there]]] = True
    turned = turned[~there | touch[one[turned]].any(1)]            # and one row more: rather a little twice than a slit
    used, back = np.unique(turned, return_inverse=True)
    print("%d faces, %d of them mirrored" % (len(tri)+len(turned), len(turned)))
    for k, x in at.items():
        y = x[used].copy()
        if k == "POSITION":
            y = m[used].astype(x.dtype)
        elif k == "NORMAL":
            y[:, 2] *= -1
        put(p["attributes"][k], np.r_[x, y])
    d["accessors"][p["indices"]]["componentType"] = 5125
    put(p["indices"], np.r_[tri, len(v)+back.reshape(-1, 3)].astype("<u4").reshape(-1, 1))
    d["asset"].setdefault("extras", {})["both_sides"] = True
    while len(data) % 4:
        data.append(0)
    d["buffers"][0]["byteLength"] = len(data)
    j = json.dumps(d).encode()
    j += b" " * (-len(j) % 4)
    with open(sys.argv[2], "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28+len(j)+len(data), len(j), 0x4E4F534A) + j + struct.pack("<II", len(data), 0x004E4942) + data)


main()
