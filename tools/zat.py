#!/usr/bin/env python3
"""The Zat that folds: the original's first-person model, which has the joints, brought to the size, place and
direction of the one others see. zat.py HUD.glb THIRD.glb OUT.glb

The barrel points along +X and up is +Y, as with the other weapons in the hand. "fold" closes it while the grip stays."""
import json, struct, sys
import numpy as np

FAR = 1.45                                   # the original's own fold goes only part of the way


def turn(a):
    x, y, z, w = a
    return np.array([[1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)], [2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w)], [2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)]])


def quat(m):
    k = np.array([[m[0,0]-m[1,1]-m[2,2], 0, 0, 0], [m[0,1]+m[1,0], m[1,1]-m[0,0]-m[2,2], 0, 0], [m[0,2]+m[2,0], m[1,2]+m[2,1], m[2,2]-m[0,0]-m[1,1], 0],
                  [m[2,1]-m[1,2], m[0,2]-m[2,0], m[1,0]-m[0,1], m[0,0]+m[1,1]+m[2,2]]]) / 3
    v = np.linalg.eigh(k)[1][:, -1]
    return v if v[3] >= 0 else -v


def slerp(a, b, t):
    if a @ b < 0:
        b = -b
    o = np.arccos(np.clip(a @ b, -1, 1))
    return a if o < 1e-5 else (np.sin((1-t)*o)*a + np.sin(t*o)*b) / np.sin(o)


class Glb:
    def __init__(s, path):
        b = open(path, "rb").read()
        n = struct.unpack_from("<I", b, 12)[0]
        s.d = json.loads(b[20:20+n])
        s.bin = bytearray(b[28+n:])
        s.nodes = s.d["nodes"]
        s.up = {c: i for i, x in enumerate(s.nodes) for c in x.get("children", [])}
        s.joints = s.d["skins"][0]["joints"]

    def read(s, i):
        a = s.d["accessors"][i]
        v = s.d["bufferViews"][a["bufferView"]]
        t = {5126: "f4", 5125: "u4", 5123: "u2", 5121: "u1"}[a["componentType"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        return np.frombuffer(bytes(s.bin), t, a["count"]*k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)

    def add(s, x, kind):
        x = np.ascontiguousarray(x, "f4")
        while len(s.bin) % 4:
            s.bin.append(0)
        s.d["bufferViews"].append({"buffer": 0, "byteOffset": len(s.bin), "byteLength": x.nbytes})
        s.bin += x.tobytes()
        f = x.reshape(len(x), -1)
        s.d["accessors"].append({"bufferView": len(s.d["bufferViews"])-1, "componentType": 5126, "count": len(x), "type": kind, "min": f.min(0).tolist(), "max": f.max(0).tolist()})
        return len(s.d["accessors"]) - 1

    def places(s, name=None, last=False):
        loc = [[np.array(x.get("translation", [0, 0, 0]), float), np.array(x.get("rotation", [0, 0, 0, 1]), float)] for x in s.nodes]
        for a in s.d.get("animations", []):
            if a["name"] == name:
                for c in a["channels"]:
                    if c["target"]["path"] in ("translation", "rotation"):
                        loc[c["target"]["node"]][c["target"]["path"] == "rotation"] = np.array(s.read(a["samplers"][c["sampler"]]["output"])[-1 if last else 0], float)
        return loc

    def whole(s, loc):
        out = {}
        def g(i):
            if i not in out:
                m = np.eye(4)
                m[:3, :3] = turn(loc[i][1])
                m[:3, 3] = loc[i][0]
                out[i] = g(s.up[i]) @ m if i in s.up else m
            return out[i]
        for i in range(len(s.nodes)):
            g(i)
        return out

    def skinned(s, g):
        ib = s.read(s.d["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        m = np.stack([g[j] @ ib[k] for k, j in enumerate(s.joints)])
        for me in s.d["meshes"]:
            for p in me["primitives"]:
                a = p["attributes"]
                b = np.einsum("nk,nkij->nij", s.read(a["WEIGHTS_0"]), m[s.read(a["JOINTS_0"])])
                yield p, np.einsum("nij,nj->ni", b[:, :3, :3], s.read(a["POSITION"])) + b[:, :3, 3], np.einsum("nij,nj->ni", b[:, :3, :3], s.read(a["NORMAL"]))


def seen(s, p):
    return "Invisible" not in s.d["materials"][p["material"]]["name"]


def likeness(a, b):                          # a -> b: turn, size, place
    ma, mb = a.mean(0), b.mean(0)
    u, d, vt = np.linalg.svd((b-mb).T @ (a-ma))
    f = np.diag([1, 1, np.sign(np.linalg.det(u @ vt))])
    r = u @ f @ vt
    k = (d * np.diag(f)).sum() / ((a-ma)**2).sum()
    return r, k, mb - k * r @ ma


def main():
    hud, third = Glb(sys.argv[1]), Glb(sys.argv[2])
    open_ = hud.places("Idle")
    g = hud.whole(open_)
    away = np.linalg.inv(g[hud.joints[4]])                          # as the head has it: x to the muzzle, -z up
    mine = np.concatenate([p[1] for p in hud.skinned(g) if seen(hud, p[0])]) @ away[:3, :3].T + away[:3, 3]
    other = np.concatenate([p[1] for p in third.skinned(third.whole(third.places())) if seen(third, p[0])])
    other = np.c_[other[:, 2], other[:, 1], -other[:, 0]]            # z was ahead: a quarter turn, so that it is x

    def marks(v, up):                                                # tail, muzzle, and the two bends
        h = v @ up
        lo, hi = h.min(), h.max()
        low, high = h < lo + (hi-lo)*0.5, h > lo + (hi-lo)*0.6
        return np.array([v[low][v[low][:, 0].argmin()], v[high][v[high][:, 0].argmax()], v[~high][v[~high][:, 0].argmax()], v[high][v[high][:, 0].argmin()]])
    a, b = marks(mine, np.array([0, 0, -1.0])), marks(other, np.array([0, 1.0, 0]))
    side = np.array([[0, 0.1, 0]]), np.array([[0, 0, 0.1*np.ptp(other[:, 0])/np.ptp(mine[:, 0])]])
    r, k, t = likeness(np.r_[a, a[:1]+side[0]], np.r_[b, b[:1]+side[1]])
    for _ in range(40):
        w = k * mine @ r.T + t
        near = ((w[:, None]-other[None])**2).sum(2).argmin(1)
        r, k, t = likeness(mine, other[near])
    left = np.sqrt(((k * mine @ r.T + t - other[near])**2).sum(1))
    print("size %.3f, off by %.1f mm on the average, %.1f mm at most" % (k, left.mean()*1000, left.max()*1000))
    to = np.eye(4)
    to[:3, :3] = r
    to[:3, 3] = t
    to = to @ np.diag([k, k, k, 1]) @ away
    rigid = lambda m: np.block([[m[:3, :3] / np.cbrt(np.linalg.det(m[:3, :3])), m[:3, 3:]], [np.zeros((1, 3)), np.ones((1, 1))]])
    placed = {i: rigid(to @ m) for i, m in g.items()}
    shut = hud.places("Holster", True)
    keep = []
    for me in hud.d["meshes"]:
        me["primitives"] = [p for p in me["primitives"] if seen(hud, p)]
    for p, v, n in list(hud.skinned(g)):
        n = n @ r.T if False else n @ (to[:3, :3] / np.cbrt(np.linalg.det(to[:3, :3]))).T
        p["attributes"]["POSITION"] = hud.add(v @ to[:3, :3].T + to[:3, 3], "VEC3")
        p["attributes"]["NORMAL"] = hud.add(n / np.linalg.norm(n, axis=1, keepdims=True), "VEC3")
        p["attributes"].pop("TANGENT", None)
        keep.append(v @ to[:3, :3].T + to[:3, 3])
    hud.d["skins"][0]["inverseBindMatrices"] = hud.add(np.stack([np.linalg.inv(placed[j]).T.reshape(16) for j in hud.joints]), "MAT4")
    times = np.linspace(0, 1, 13)
    ti = hud.add(times[:, None], "SCALAR")
    anim = {"name": "fold", "samplers": [], "channels": []}
    for i, x in enumerate(hud.nodes):
        if i not in hud.joints:
            continue
        m = np.linalg.inv(placed[hud.up[i]]) @ placed[i] if i in hud.up else placed[i]
        x["translation"], x["rotation"] = m[:3, 3].tolist(), quat(m[:3, :3]).tolist()
        x.pop("scale", None)
        if i not in hud.up:
            continue                                                 # the grip stays in the hand
        turned = [slerp(open_[i][1], shut[i][1], f*(FAR if hud.nodes[i]["name"].startswith("MBone") else 1.0)) for f in times]
        moved = [k * (open_[i][0] + (shut[i][0]-open_[i][0]) * f) for f in times]
        for path, out, kind in (("rotation", turned, "VEC4"), ("translation", moved, "VEC3")):
            anim["samplers"].append({"input": ti, "output": hud.add(np.array(out), kind), "interpolation": "LINEAR"})
            anim["channels"].append({"sampler": len(anim["samplers"])-1, "target": {"node": i, "path": path}})
    hud.d["animations"] = [anim]
    all_ = np.concatenate(keep)
    tip = all_[all_[:, 0].argmax()]
    head = hud.joints[5]
    hud.nodes.append({"name": "Muzzle_Flash", "translation": (np.linalg.inv(placed[head]) @ np.r_[tip, 1])[:3].tolist()})
    hud.nodes[head].setdefault("children", []).append(len(hud.nodes)-1)
    hud.joints.append(len(hud.nodes)-1)
    m = placed[head].copy()
    m[:3, 3] = tip
    ib = hud.read(hud.d["skins"][0]["inverseBindMatrices"])
    hud.d["skins"][0]["inverseBindMatrices"] = hud.add(np.r_[ib, np.linalg.inv(m).T.reshape(1, 16)], "MAT4")
    hud.d["buffers"][0]["byteLength"] = len(hud.bin)
    while len(hud.bin) % 4:
        hud.bin.append(0)
    j = json.dumps(hud.d).encode()
    j += b" " * (-len(j) % 4)
    with open(sys.argv[3], "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(j) + len(hud.bin), len(j), 0x4E4F534A) + j + struct.pack("<II", len(hud.bin), 0x004E4942) + hud.bin)
    print("muzzle at", tip.round(3), "from", all_.min(0).round(3), "to", all_.max(0).round(3))


main()
