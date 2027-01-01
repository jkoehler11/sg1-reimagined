#!/usr/bin/env python3
"""The coat of Dr. Fraiser closed behind her neck: content/people/doctor.glb.

    .venv/bin/python tools/collar.py            # on the model there is; newhead.py does it by itself for a new one

The original left out half of the collar and a strip of the coat below it, because her ponytail hung over them. Her hair is short now.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hair
import people

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
COAT = "sg_command_doctor_torso"


def rim(p):
    """Corners on the edge of the hole, as places."""
    key = np.unique(np.round(p["v"], 4), axis=0, return_inverse=True)[1].reshape(-1)
    e = np.sort(np.concatenate([p["f"][:, [0, 1]], p["f"][:, [1, 2]], p["f"][:, [2, 0]]]), 1)
    pair, count = np.unique(np.sort(key[e], 1), axis=0, return_counts=True)
    on = np.unique(pair[count == 1])
    v = p["v"][[np.nonzero(key == i)[0][0] for i in on]]
    # y above 0.5 and behind the neck; the inner edge of the collar, nearer to the neck, is no hole
    return v[(np.abs(v[:, 0]) < 0.055) & (v[:, 1] > 0.515) & (v[:, 2] < -0.130)]


def sew(g):
    k = next(i for i in range(len(g.doc["meshes"][0]["primitives"])) if COAT in hair.what(g, i))
    old = g.doc["meshes"][0]["primitives"][k]
    p = hair.part(g, k)
    v, f = p["v"], p["f"]
    edge = rim(p)
    second = g.read(old["attributes"]["TEXCOORD_1"]).astype(float) if "TEXCOORD_1" in old["attributes"] else None

    def near(a, b):
        d = np.linalg.norm(a[:, None] - b[None], axis=2)
        return d.min(1), d.argmin(1)
    # the good half of the collar, turned over to the other side
    c = v[f].mean(1)
    normal = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    good = f[(c[:, 0] < 0.0006) & (c[:, 0] > -0.056) & (c[:, 1] > 0.556) & (c[:, 2] < -0.118)]
    turned = v[good].mean(1) * [-1, 1, 1] + [0.0015, 0, 0]
    beside = f[c[:, 0] > 0.0006]
    away = near(turned, v[beside].mean(1))[0]
    way = lambda t: people.unit(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]))
    outer = way(good)[:, 2] < 0.25                           # what looks back or up; the inner side is there
    good = good[(away > 0.0015) & (outer | (away > 0.004))]
    if len(good) < 20:
        print("collar: closed already")
        return False
    used, at = np.unique(good, return_inverse=True)
    m = v[used] * [-1, 1, 1] + [0.0015, 0, 0]
    far, to = near(m, edge)
    m = np.where((far < 0.0045)[:, None], edge[to], m)       # its edge lies on the edge that is there
    parts = [(m, at.reshape(-1, 3)[:, ::-1], p["t"][used], second[used] if second is not None else None)]
    # the strip between the collar and the back
    low = edge[np.abs(edge[:, 1] - 0.518) < 0.002]
    low = low[np.argsort(low[:, 0])]
    wide = np.linspace(low[0, 0], low[-1, 0], 17)
    bottom = np.stack([np.interp(wide, low[:, 0], low[:, i]) for i in range(3)], 1)
    a, b = edge[np.linalg.norm(edge - [-0.049, 0.557, -0.144], axis=1).argmin()], edge[np.linalg.norm(edge - [0.051, 0.557, -0.145], axis=1).argmin()]
    s = np.linspace(0, 1, 17)[:, None]
    top = a * (1 - s) + b * s
    top[:, 2] -= 0.004 * np.sin(np.pi * s[:, 0])               # round the neck, and under the fold of the collar
    top[1:-1, 1] += 0.004
    rows = 9
    t = np.linspace(0, 1, rows)[:, None, None]
    grid = bottom[None] * (1 - t) + top[None] * t
    for column, x in ((0, -0.05), (16, 0.0515)):            # its sides go exactly through the corners of the coat
        side = edge[(np.abs(edge[:, 0] - x) < 0.0025) & (edge[:, 1] < 0.558)]
        side = side[np.argsort(side[:, 1])]
        by = np.linspace(0, len(side) - 1, rows)
        grid[:, column] = np.stack([np.interp(by, np.arange(len(side)), side[:, i]) for i in range(3)], 1)
        print("collar: %d corners at the side" % len(side))
    grid[..., 2] -= 0.002 * np.sin(np.pi * t[..., 0]) * np.sin(np.pi * s.T)
    n = np.arange(rows * 17).reshape(rows, 17)
    q = np.concatenate([np.stack([n[:-1, :-1], n[1:, :-1], n[1:, 1:]], -1).reshape(-1, 3), np.stack([n[:-1, :-1], n[1:, 1:], n[:-1, 1:]], -1).reshape(-1, 3)])
    strip = grid.reshape(-1, 3)
    if np.cross(strip[q[0, 1]] - strip[q[0, 0]], strip[q[0, 2]] - strip[q[0, 0]])[2] > 0:
        q = q[:, ::-1]
    # its cloth is that of the back, turned over at the seam, so that nothing jumps there
    back = np.unique(f[(c[:, 1] < 0.52) & (c[:, 1] > 0.40) & (c[:, 2] < -0.15) & (np.abs(c[:, 0]) < 0.08)])
    mirrored = np.stack([strip[:, 0], 2 * 0.518 - strip[:, 1], np.zeros(len(strip))], 1)
    flat = v[back] * [1, 1, 0]
    d = np.linalg.norm(mirrored[:, None] - flat[None], axis=2)
    first = np.argsort(d, 1)[:, :4]
    w = 1 / (np.take_along_axis(d, first, 1) + 1e-5) ** 2
    w /= w.sum(1, keepdims=True)
    blend = lambda x: (x[back][first] * w[..., None]).sum(1)
    parts.append((strip, q, blend(p["t"]), blend(second) if second is not None else None))
    # all of it moves with the cloth beside it
    base, V, F, T, U, J, W = len(v), [v], [f], [p["t"]], [second], [p["j"]], [p["w"]]
    have = np.unique(f)
    for pv, pf, pt, pu in parts:
        by = have[near(pv, v[have])[1]]
        V.append(pv), F.append(pf + base), T.append(pt), U.append(pu), J.append(p["j"][by]), W.append(p["w"][by])
        base += len(pv)
    # weights change evenly from one side of the strip to the other
    size = int(max(x.max() for x in J)) + 1
    full = np.zeros((len(strip), size))
    for i in range(4):
        np.add.at(full, (np.arange(len(strip)), J[-1][:, i]), W[-1][:, i])
    # a corner on an edge of the coat moves as that edge does, or the seam opens when she bends
    key = np.unique(np.round(v, 4), axis=0, return_inverse=True)[1].reshape(-1)
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    _, which, count = np.unique(np.sort(key[e], 1), axis=0, return_inverse=True, return_counts=True)
    e = e[count[which.reshape(-1)] == 1]
    e = e[(v[e][:, :, 2] < -0.13).all(1) & (v[e][:, :, 1] > 0.50).all(1) & (np.abs(v[e][:, :, 0]) < 0.06).all(1)]
    coat = np.zeros((len(v), size))
    for i in range(4):
        np.add.at(coat, (np.arange(len(v)), p["j"][:, i].astype(int)), p["w"][:, i])
    rim_ = np.unique(np.r_[n[0], n[-1], n[:, 0], n[:, -1]])
    p0, along = v[e[:, 0]].astype(float), (v[e[:, 1]] - v[e[:, 0]]).astype(float)
    for i in rim_:
        s_ = np.clip(((strip[i] - p0) * along).sum(1) / np.maximum((along ** 2).sum(1), 1e-12), 0, 1)
        far_ = np.linalg.norm(p0 + along * s_[:, None] - strip[i], axis=1)
        b_ = far_.argmin()
        if far_[b_] < 0.004:
            full[i] = coat[e[b_, 0]] * (1 - s_[b_]) + coat[e[b_, 1]] * s_[b_]
    full = full.reshape(rows, 17, size)
    for step in range(40):
        full[1:-1, 1:-1] = (full[:-2, 1:-1] + full[2:, 1:-1] + full[1:-1, :-2] + full[1:-1, 2:]) / 4
    full = full.reshape(-1, size)
    J[-1] = np.argsort(-full, 1)[:, :4]
    W[-1] = np.take_along_axis(full, J[-1], 1)
    W[-1] /= W[-1].sum(1, keepdims=True)
    V, F = np.concatenate(V), np.concatenate(F)
    N = np.concatenate([p["n"]] + [np.zeros_like(x[0]) for x in parts])
    face = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    key = np.unique(np.round(V, 4), axis=0, return_inverse=True)[1].reshape(-1)
    total = np.zeros((key.max() + 1, 3))
    for i in range(3):
        np.add.at(total, key[F[:, i]], face)
    new = np.arange(len(V)) >= len(v)
    N[new] = people.unit(total[key[new]])
    seam = np.isin(key, key[new]) & ~new & (V[:, 2] < -0.13)      # cloth that ended here goes on now
    smooth = people.unit(total[key[seam]])
    N[seam] = np.where((smooth * N[seam]).sum(1, keepdims=True) > 0.3, smooth, N[seam])
    acc = g.doc["accessors"][old["attributes"]["JOINTS_0"]]["componentType"]
    J = np.concatenate(J).astype(np.uint8 if acc == 5121 else np.uint16)
    old["attributes"] = {**old["attributes"], "POSITION": g.add(V.astype(np.float32), "VEC3", 34962), "NORMAL": g.add(N.astype(np.float32), "VEC3", 34962),
                         "TEXCOORD_0": g.add(np.concatenate(T).astype(np.float32), "VEC2", 34962), "JOINTS_0": g.add(J, "VEC4", 34962),
                         "WEIGHTS_0": g.add(np.concatenate(W).astype(np.float32), "VEC4", 34962)}
    if second is not None:
        old["attributes"]["TEXCOORD_1"] = g.add(np.concatenate(U).astype(np.float32), "VEC2", 34962)
    old["indices"] = g.add(F.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)
    print("collar: %d triangles of the collar, %d of the coat" % (len(parts[0][1]), len(q)))
    return True


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "content", "people", "doctor.glb")
    g = people.File(path)
    if sew(g):
        to = sys.argv[2] if len(sys.argv) > 2 else path
        g.write(to + ".part")
        os.replace(to + ".part", to)


if __name__ == "__main__":
    main()
