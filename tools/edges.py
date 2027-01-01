#!/usr/bin/env python3
"""Rounded edges for what people have made: walls, blocks, machines, weapons and vehicles.

    .venv/bin/python tools/edges.py --check              # the tool's own test
    .venv/bin/python tools/edges.py [MAP ...]            # content/MAP/level.gltf -> content/MAP/edges.glb
    .venv/bin/python tools/edges.py --things [NAME ...]  # content/characters and content/first -> content/people

The original's shapes have edges as sharp as a knife, which nothing real has, and which never catch the light. Here every sharp edge gets a
narrow rounded face, uneven and chipped on stone. Coarse curves (a barrel, a wheel) become round as those of people do (people.divide).
Only what is drawn changes; one still walks on and shoots at the shapes of the original, so nothing moves further than an edge is wide.
A floor gets no chips: its corners would sink, and what lies under it would show.
"""
import json
import os
import sys

import numpy as np

import room
import people
from people import HERE, unit
from rocks import Level, NATURAL, WALLS, matrix, noise

STONE = ["rockwall", "stone", "tomb", "wall_01", "step", "wall_mine_0", "concrete", "chest", "sarcophagus"]
LEAVE = ["palm", "plant", "grass", "fern", "tree_trunk", "terrain", "sky", "water", "volume", "glass", "clouds", "fx_", "shadow", "none", "blacktexture", "tent", "net", "cable", "wire", "caps",
         "crystalwalls", "crystal_floor", "gr_mud", "nest", "egg", "light_shaft", "standin", "invisible", "unlit", "monitor_", "screen", "sign", "decal", "gate_"] + NATURAL + WALLS
MOST = 420000                                              # triangles a map may have after it


def places(v, fine=4000.0):
    return np.unique(np.round(v * fine).astype(np.int64), axis=0, return_inverse=True)[1].ravel()


def faces_of(v, f):
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return c, np.linalg.norm(c, axis=1)


def topology(at, f):
    """The edges of the shape: for each half edge (triangle * 3 + corner) its number, and for each number how many use it and its first two."""
    g = at[f]
    a, b = g.ravel(), g[:, [1, 2, 0]].ravel()
    low, high = np.minimum(a, b), np.maximum(a, b)
    pair, which, uses = np.unique(np.stack([low, high], 1), axis=0, return_inverse=True, return_counts=True)
    which = which.ravel()
    order = np.argsort(which, kind="stable")
    start = np.concatenate([[0], np.cumsum(uses)[:-1]])
    one = order[start]
    two = np.where(uses > 1, order[np.minimum(start + 1, len(order) - 1)], -1)
    return pair, which, uses, one, two, a


def groups(n, a, b):
    """Numbers of what hangs together, over the pairs a, b."""
    label = np.arange(n)
    while len(a):
        low = np.minimum(label[a], label[b])
        before = label.copy()
        np.minimum.at(label, a, low)
        np.minimum.at(label, b, low)
        label = label[label]
        if (label == before).all():
            break
    return label


def clean(p):
    """Without triangles that have no area and without doubles."""
    at = places(p["v"])
    g = at[p["f"]]
    ok = (g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 2] != g[:, 0])
    _, size = faces_of(p["v"], p["f"])
    ok &= size > 1e-10
    key = np.sort(g, 1)
    first = np.zeros(len(g), bool)
    # the two sides of a thin sheet stay: they have another turn
    turn = ((g[:, 0] < g[:, 1]).astype(int) + (g[:, 1] < g[:, 2]) + (g[:, 2] < g[:, 0])) == 2
    first[np.unique(np.c_[key, turn], axis=0, return_index=True)[1]] = True
    p = dict(p)
    p["f"], p["m"] = p["f"][ok & first], p["m"][ok & first]
    return p


def hard(p, at, sharp_from=24.0):
    """Which edges are sharp, and all that is known about the edges."""
    v, f = p["v"].astype(float), p["f"]
    c, size = faces_of(v, f)
    face = c / np.maximum(size, 1e-12)[:, None]
    pair, which, uses, one, two, start = topology(at, f)
    good = (uses == 2) & (start[one] != start[np.maximum(two, 0)])       # both triangles go along it in opposite ways
    fa, fb = one // 3, np.maximum(two, 0) // 3
    cos = np.where(good, np.sum(face[fa] * face[fb], 1), 1.0)
    angle = np.degrees(np.arccos(np.clip(cos, -1, 1)))
    own = unit(p["n"].astype(float))
    ka, kb = one % 3, np.maximum(two, 0) % 3
    # did the maker of the shape want it hard? then the two sides have normals of their own
    na, nb = own[f[fa, ka]], own[f[fb, (kb + 1) % 3]]
    apart = np.degrees(np.arccos(np.clip(np.sum(na * nb, 1), -1, 1)))
    sharp = good & (angle < 172) & ((angle > 68) | ((angle > sharp_from) & (apart > 8)))
    return size, face, pair, which, uses, one, two, good, fa, fb, ka, kb, sharp


def bevel(p, width, sharp_from=24.0):
    """p: v, n, t (and whatever goes with a corner), j, w, f, m (a number for each triangle). width: metres, one for each corner or for all."""
    p = clean(p)
    v, f = p["v"].astype(float), p["f"]
    if not len(f):
        return p, {}
    at = places(v)
    count = at.max() + 1
    size, face, pair, which, uses, one, two, good, fa, fb, ka, kb, sharp = hard(p, at, sharp_from)
    # triangle corners that share a smooth surface at a place
    soft = good & ~sharp
    corner = np.arange(len(f) * 3)
    s = np.nonzero(soft)[0]
    a1, a2 = one[s], fa[s] * 3 + (ka[s] + 1) % 3
    b1, b2 = two[s], fb[s] * 3 + (kb[s] + 1) % 3
    sector = groups(len(corner), np.concatenate([a1, a2]), np.concatenate([b2, b1]))
    _, sector = np.unique(sector, return_inverse=True)
    sector = sector.ravel()
    many = sector.max() + 1
    home = np.zeros(many, np.int64)
    home[sector] = at[f.ravel()]
    middle = np.zeros((count, 3))
    middle[at] = v
    # normals of the smooth surfaces, by the angle of each corner
    x, y = v[f[:, [1, 2, 0]]] - v[f], v[f[:, [2, 0, 1]]] - v[f]
    wide = np.arccos(np.clip(np.sum(unit(x) * unit(y), 2), -1, 1)).ravel()
    normal = np.zeros((many, 3))
    np.add.at(normal, sector, np.repeat(face, 3, 0) * wide[:, None])
    normal = unit(normal)
    # how far in: away from every sharp edge by the width, along an open edge not at all
    e = np.nonzero(sharp)[0]
    sides = []
    for tri, k in ((fa[e], ka[e]), (fb[e], kb[e])):
        p0, p1 = v[f[tri, k]], v[f[tri, (k + 1) % 3]]
        inward = unit(np.cross(face[tri], unit(p1 - p0)))
        sides.append((sector[tri * 3 + k], sector[tri * 3 + (k + 1) % 3], inward))
    room = np.full(count, np.inf)                          # no more than a part of what the triangles have
    high = size[:, None] / np.maximum(np.linalg.norm(v[f[:, [1, 2, 0]]] - v[f], axis=2), 1e-9)      # heights over each edge
    for k in range(3):
        np.minimum.at(room, at[f[:, k]], np.linalg.norm(v[f[:, (k + 1) % 3]] - v[f[:, k]], axis=1) * 0.3)
    for tri, k in ((fa[e], ka[e]), (fb[e], kb[e])):
        for q in (k, (k + 1) % 3):
            np.minimum.at(room, at[f[tri, q]], high[tri, k] * 0.42)
    want = np.zeros(count)
    np.maximum.at(want, at, np.broadcast_to(width, len(v)))
    w = np.minimum(want, room)
    A = np.zeros((many, 3, 3))
    B = np.zeros((many, 3))
    for a, b, inward in sides:
        for q in (a, b):
            np.add.at(A, q, inward[:, :, None] * inward[:, None, :])
            np.add.at(B, q, inward)
    touched = np.zeros(many, bool)
    for a, b, _ in sides:
        touched[a] = touched[b] = True
    o = np.nonzero(uses == 1)[0]
    p0, p1 = v[f[fa[o], ka[o]]], v[f[fa[o], (ka[o] + 1) % 3]]
    inward = unit(np.cross(face[fa[o]], unit(p1 - p0)))
    for q in (sector[fa[o] * 3 + ka[o]], sector[fa[o] * 3 + (ka[o] + 1) % 3]):
        np.add.at(A, q, 4000 * inward[:, :, None] * inward[:, None, :])
    A += normal[:, :, None] * normal[:, None, :] * 2 + np.eye(3) * 0.02
    step = np.linalg.solve(A, B[..., None])[..., 0]
    long = np.linalg.norm(step, axis=1, keepdims=True)
    step *= np.minimum(1, 2.2 / np.maximum(long, 1e-9))
    step[~touched] = 0
    odd = np.zeros(count, bool)                            # where three sheets meet, or two go the same way: left alone
    bad = np.nonzero(~good & (uses > 1))[0]
    odd[pair[bad].ravel()] = True
    w[odd] = 0
    for _ in range(12):                                    # no triangle may turn over or vanish
        new = v[f] + step[sector].reshape(-1, 3, 3) * w[at[f]][..., None]
        c2 = np.cross(new[:, 1] - new[:, 0], new[:, 2] - new[:, 0])
        worse = np.sum(c2 * face, 1) < size * 0.12
        if not worse.any():
            break
        w[np.unique(at[f[worse]])] *= 0.5
    else:
        w[np.unique(at[f[worse]])] = 0
    # what hangs on a corner (place in the picture, light) follows the plane of its triangle
    extra = p["t"].astype(float)
    e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]
    t1, t2 = extra[f[:, 1]] - extra[f[:, 0]], extra[f[:, 2]] - extra[f[:, 0]]
    d11, d12, d22 = np.sum(e1 * e1, 1), np.sum(e1 * e2, 1), np.sum(e2 * e2, 1)
    det = np.maximum(d11 * d22 - d12 * d12, 1e-16)
    g1, g2 = (e1 * d22[:, None] - e2 * d12[:, None]) / det[:, None], (e2 * d11[:, None] - e1 * d12[:, None]) / det[:, None]
    slope = t1[:, :, None] * g1[:, None, :] + t2[:, :, None] * g2[:, None, :]      # triangle, what, way
    key, back = np.unique(np.stack([sector, f.ravel()], 1), axis=0, return_inverse=True)
    back = back.ravel()
    total, area = np.zeros((len(key), extra.shape[1], 3)), np.zeros(len(key))
    np.add.at(total, back, np.repeat(slope * size[:, None, None], 3, 0))
    np.add.at(area, back, np.repeat(size, 3))
    slope = total / np.maximum(area, 1e-16)[:, None, None]
    move = step[key[:, 0]] * w[home[key[:, 0]]][:, None]
    low, top = extra.min(0), extra.max(0)
    V = [middle[home[key[:, 0]]] + move]
    N = [normal[key[:, 0]]]
    T = [np.clip(extra[key[:, 1]] + np.einsum("nij,nj->ni", slope, move), low, top)]
    J, W = [p["j"][key[:, 1]]], [p["w"][key[:, 1]]]
    F, M = [back.reshape(-1, 3)], [p["m"]]
    size_now = len(key)
    if not len(e):
        return {"v": V[0], "n": N[0], "t": T[0], "j": J[0], "w": W[0], "f": F[0], "m": M[0]}, {"sharp": 0, "edge": np.zeros(size_now, bool)}

    def more(v_, n_, old):
        nonlocal size_now
        V.append(v_), N.append(n_), T.append(extra[old]), J.append(p["j"][old]), W.append(p["w"][old])
        i = np.arange(len(v_)) + size_now
        size_now += len(v_)
        return i

    pos, nor = V[0], N[0]
    # each sharp edge: a strip from the one side over the middle to the other
    A0, A1 = back[fa[e] * 3 + ka[e]], back[fa[e] * 3 + (ka[e] + 1) % 3]              # goes A0 -> A1 on this side
    B1, B0 = back[fb[e] * 3 + kb[e]], back[fb[e] * 3 + (kb[e] + 1) % 3]              # and B1 -> B0 on that
    old = [f[fa[e], ka[e]], f[fa[e], (ka[e] + 1) % 3], f[fb[e], (kb[e] + 1) % 3], f[fb[e], kb[e]]]
    halves = []
    for a, b, place in ((A0, B0, at[old[0]]), (A1, B1, at[old[1]])):
        n = unit(nor[a] + nor[b])
        flat = (pos[a] + pos[b]) / 2
        out = middle[place] - flat                         # a round edge lies between the flat cut and the old corner
        halves.append((flat + out * 0.36, n))
    m0a, m1a = more(halves[0][0], halves[0][1], old[0]), more(halves[1][0], halves[1][1], old[1])
    m0b, m1b = more(halves[0][0], halves[0][1], old[2]), more(halves[1][0], halves[1][1], old[3])
    for quad, tri in (((A1, A0, m0a, m1a), fa[e]), ((m1b, m0b, B0, B1), fb[e])):
        F.append(np.stack([quad[0], quad[1], quad[2]], 1)), M.append(p["m"][tri])
        F.append(np.stack([quad[0], quad[2], quad[3]], 1)), M.append(p["m"][tri])
    # and each corner where strips meet: a small cap
    ends = np.concatenate([at[old[0]], at[old[1]]])
    meet = np.bincount(ends, minlength=count)
    border = np.zeros(count, bool)
    border[pair[uses == 1].ravel()] = True
    cap = (meet > 2) | (border & (meet > 0)) | odd
    sums, tops = np.zeros((count, 3)), np.zeros((count, 3))
    for (h, n), (a, b), place in zip(halves, ((A0, B0), (A1, B1)), (at[old[0]], at[old[1]])):
        np.add.at(sums, place, h + (pos[a] + pos[b]) / 2)
        np.add.at(tops, place, n)
    centre = sums / np.maximum(meet, 1)[:, None] / 2
    centre = centre + (middle - centre) * 0.22
    centre[border | odd] = middle[border | odd]            # an open edge ends where it did
    tops = unit(tops)
    for i, (a, b, ma, mb, oa, ob, turn) in enumerate(((A0, B0, m0a, m0b, old[0], old[2], False), (A1, B1, m1a, m1b, old[1], old[3], True))):
        place = at[oa]
        k = np.nonzero(cap[place])[0]
        if not len(k):
            continue
        ca, cb = more(centre[place[k]], tops[place[k]], oa[k]), more(centre[place[k]], tops[place[k]], ob[k])
        for q, tri in (((ca, a[k], ma[k]), fa[e][k]), ((cb, mb[k], b[k]), fb[e][k])):
            F.append(np.stack([q[0], q[2], q[1]] if not turn else [q[0], q[1], q[2]], 1)), M.append(p["m"][tri])
    out = {"v": np.concatenate(V), "n": np.concatenate(N), "t": np.concatenate(T), "j": np.concatenate(J), "w": np.concatenate(W), "f": np.concatenate(F), "m": np.concatenate(M)}
    _, area = faces_of(out["v"], out["f"])
    keep = area > 1e-13
    out["f"], out["m"] = out["f"][keep], out["m"][keep]
    edge = np.ones(len(out["v"]), bool)                    # which corners belong to an edge
    edge[:len(key)] = False
    return out, {"sharp": len(e), "edge": edge, "width": w}


def split(p, longest, most=6):
    """Long sharp edges get corners in between, so that chips have where to be. The shape stays."""
    p = clean(p)
    for _ in range(most):
        v, f = p["v"], p["f"]
        at = places(v)
        pair_, sharp = (lambda h: (h[2], h[12]))(hard(p, at))
        middle = np.zeros((at.max() + 1, 3))
        middle[at] = v
        long = np.linalg.norm(middle[pair_[:, 0]] - middle[pair_[:, 1]], axis=1)
        cut = pair_[sharp & (long > longest)]
        if not len(cut):
            break
        g = np.sort(np.stack([at[f], at[f[:, [1, 2, 0]]]], 2), 2)
        code = g[..., 0].astype(np.int64) * (at.max() + 1) + g[..., 1]
        codes = cut[:, 0].astype(np.int64) * (at.max() + 1) + cut[:, 1]
        hit = np.isin(code, codes)
        pair, where = np.unique(np.sort(np.stack([f.ravel(), f[:, [1, 2, 0]].ravel()], 1), 1), axis=0, return_inverse=True)
        where = where.ravel().reshape(-1, 3)
        used = np.zeros(len(pair), bool)
        used[where[hit]] = True
        number = np.full(len(pair), -1)
        number[used] = np.arange(used.sum()) + len(v)
        a, b = pair[used, 0], pair[used, 1]
        q = {"v": np.concatenate([v, (v[a] + v[b]) / 2]), "n": np.concatenate([p["n"], unit(p["n"][a] + p["n"][b])]), "t": np.concatenate([p["t"], (p["t"][a] + p["t"][b]) / 2]),
             "j": np.concatenate([p["j"], p["j"][a]]), "w": np.concatenate([p["w"], p["w"][a]])}
        F, M = [], []
        n = hit.sum(1)
        F.append(f[n == 0]), M.append(p["m"][n == 0])
        for r in range(3):                                 # one cut: two triangles
            s = (n == 1) & hit[:, r]
            x, y, z, m = f[s, r], f[s, (r + 1) % 3], f[s, (r + 2) % 3], number[where[s, r]]
            F += [np.stack([x, m, z], 1), np.stack([m, y, z], 1)]
            M += [p["m"][s]] * 2
            s = (n == 2) & ~hit[:, r]                      # two cuts: three
            x, y, z = f[s, r], f[s, (r + 1) % 3], f[s, (r + 2) % 3]
            m1, m2 = number[where[s, (r + 1) % 3]], number[where[s, (r + 2) % 3]]
            F += [np.stack([m1, z, m2], 1), np.stack([x, y, m1], 1), np.stack([x, m1, m2], 1)]
            M += [p["m"][s]] * 3
        s = n == 3
        x, y, z = f[s].T
        m0, m1, m2 = number[where[s]].T
        F += [np.stack([x, m0, m2], 1), np.stack([m0, y, m1], 1), np.stack([m2, m1, z], 1), np.stack([m0, m1, m2], 1)]
        M += [p["m"][s]] * 4
        q["f"], q["m"] = np.concatenate(F), np.concatenate(M)
        p = q
    return p


def round_off(p, times):
    """Coarse curves become round, as with people; p has one normal at each place by now."""
    for _ in range(times):
        n = unit(p["n"])
        q = {k: p[k] for k in ("v", "n", "t", "j", "w", "f")}
        q = people.divide(q, n)
        q["m"] = np.tile(p["m"], 4)                        # divide() keeps the order: four blocks of the triangles
        p = q
    return p


def open_edges(p):
    """Both ends of each edge that not two triangles share."""
    at = places(p["v"], 20000.0)
    g = at[p["f"]]
    g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 2] != g[:, 0])]
    e, uses = np.unique(np.sort(np.concatenate([g[:, [0, 1]], g[:, [1, 2]], g[:, [2, 0]]]), 1), axis=0, return_counts=True)
    middle = np.zeros((at.max() + 1, 3))
    middle[at] = p["v"]
    e = e[uses % 2 == 1]
    return middle[e[:, 0]], middle[e[:, 1]]


def holes(p):
    return len(open_edges(p)[0])


def tears(p, q, near):
    """Both ends of the open edges of q that are neither where p had one nor closed by another that runs along them."""
    a, b = open_edges(q)
    c, d = open_edges(p)
    bad = np.zeros(len(a), bool)
    for i in range(0, len(a), 256):
        m = ((a[i:i + 256] + b[i:i + 256]) / 2)[:, None]
        best = np.full(len(m), np.inf)
        for x, y, same in ((c, d, False), (a, b, True)):
            if not len(x):
                continue
            along = (y - x)[None]
            t = np.clip(np.sum((m - x[None]) * along, 2) / np.maximum(np.sum(along * along, 2), 1e-16), 0, 1)
            far = np.linalg.norm(x[None] + along * t[..., None] - m, axis=2)
            if same:
                far[np.arange(len(m)), np.arange(len(m)) + i] = np.inf
            best = np.minimum(best, far.min(1))
        bad[i:i + 256] = best > near
    return np.concatenate([a[bad], b[bad]])


def volume(p):
    a, b, c = (p["v"][p["f"][:, k]] for k in range(3))
    return float(np.sum(a * np.cross(b, c)) / 6)


def cube(size=1.0):
    V, N, T, F = [], [], [], []
    for axis in range(3):
        for s in (-1, 1):
            n = np.zeros(3)
            n[axis] = s
            a, b = np.roll(n, 1) * 1.0, np.cross(n, np.roll(n, 1))
            start = len(V)
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                V.append((n + a * x + b * y) * size / 2), N.append(n), T.append([x, y])
            F += [[start, start + 1, start + 2], [start, start + 2, start + 3]]
    n = len(V)
    return {"v": np.array(V), "n": np.array(N), "t": np.array(T, float), "j": np.zeros((n, 4), np.int64), "w": np.tile([1.0, 0, 0, 0], (n, 1)), "f": np.array(F), "m": np.zeros(len(F), np.int64)}


def check():
    p = cube()
    assert abs(volume(p) - 1) < 1e-9 and holes(p) == 0
    q, about = bevel(p, 0.05)
    c, size = faces_of(q["v"], q["f"])
    turned = np.sum(c * q["n"][q["f"]].mean(1), 1)
    print("cube: %d sharp edges, %d triangles, %d holes, volume %.4f, %d turned over, widest %.3f" % (about["sharp"], len(q["f"]), holes(q), volume(q), (turned <= 0).sum(), about["width"].max()))
    assert about["sharp"] == 12 and holes(q) == 0 and (turned > 0).all() and 0.96 < volume(q) < 1.0
    r = round_off(q, 1)
    print("rounded: %d triangles, %d holes, volume %.4f" % (len(r["f"]), holes(r), volume(r)))
    assert holes(r) == 0 and volume(r) > volume(q)
    s = split(cube(2.0), 0.4)
    assert holes(s) == 0 and abs(volume(s) - 8) < 1e-9
    s, _ = bevel(s, 0.03 * (0.4 + 1.2 * np.abs(noise(s["v"] * 5))))
    print("chipped: %d triangles, %d holes, volume %.4f of 8" % (len(s["f"]), holes(s), volume(s)))
    assert holes(s) == 0 and 7.8 < volume(s) < 8


def gather(g, prims, use):
    """The parts of a mesh as one, with the number of its part on each triangle."""
    out, at = {k: [] for k in "vntjwfm"}, 0
    for k in use:
        a = prims[k]["attributes"]
        v = g.read(a["POSITION"]).astype(float)
        t = [g.read(a["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in a else np.zeros((len(v), 2))]
        if "COLOR_0" in a:
            c = g.read(a["COLOR_0"]).astype(float)
            t.append(c / {5121: 255.0, 5123: 65535.0}.get(g.doc["accessors"][a["COLOR_0"]]["componentType"], 1.0))
        if "JOINTS_0" in a:
            j, w = g.read(a["JOINTS_0"]).astype(np.int64), g.read(a["WEIGHTS_0"]).astype(float)
            w = w / 255 if g.doc["accessors"][a["WEIGHTS_0"]]["componentType"] == 5121 else w
        else:
            j, w = np.zeros((len(v), 4), np.int64), np.tile([1.0, 0, 0, 0], (len(v), 1))
        f = g.read(prims[k]["indices"]).reshape(-1, 3).astype(np.int64)
        for name, x in zip("vntjwfm", (v, unit(g.read(a["NORMAL"]).astype(float)), np.concatenate(t, 1), j, w, f + at, np.full(len(f), k))):
            out[name].append(x)
        at += len(v)
    wide = max(x.shape[1] for x in out["t"])
    out["t"] = [np.pad(x, ((0, 0), (0, wide - x.shape[1])), constant_values=1.0) for x in out["t"]]
    return {k: np.concatenate(x) for k, x in out.items()}


def only(p, k):
    """One part of a mesh again."""
    f = p["f"][p["m"] == k]
    used, f = np.unique(f, return_inverse=True)
    return {**{n: p[n][used] for n in "vntjw"}, "f": f.reshape(-1, 3)}


def safe(base, p, width, sharp_from=24.0):
    """bevel(), but where that would tear the shape open the edge stays sharp. base: the shape before it was split."""
    width = np.array(np.broadcast_to(width, len(p["v"])), float)
    p, base = clean(p), clean(base)
    most = max(float(width.max()), 1e-4)
    for turn in range(9):
        q, about = bevel(p, width, sharp_from)
        gone = np.concatenate([tears(base, q, max(most * 0.12, 0.0002)), q["v"][((q["v"] < p["v"].min(0) - most) | (q["v"] > p["v"].max(0) + most)).any(1)]])
        broken = not all(np.isfinite(q[k]).all() for k in "vnt")
        if not about.get("sharp") or broken or (not len(gone)):
            break
        reach = most * (1.5 + turn)
        for x in np.unique(np.round(gone, 5), axis=0):
            far = np.linalg.norm(p["v"] - x, axis=1)
            width[far < max(reach, far.min() + 1e-6)] = 0
    ok = not broken and not len(gone) and bool(about.get("sharp")) and bool((width > 0).any())
    return ok, q, about, float((width > 0).mean())


def edged(ready, fine):
    parts, total, torn = [], 0, 0
    for i, nodes, prims, use, big, p, size, stone, chips, floor in ready:
        base = p
        if chips:
            p = split(p, max(fine, size.max() / 40))
            at = p["v"] + (i % 97) * 3.7
            large = np.clip(np.sort(size)[1] / 1.6, 0.35, 1)       # a large block has lost more
            width = large * np.clip(0.034 + 0.065 * np.abs(noise(at * 1.9)) + 0.24 * np.clip(noise(at * 4.3 + 7.7) - 0.15, 0, 1) ** 1.2, 0.025, 0.17)
            if floor:
                spot = places(p["v"])
                low = np.zeros(spot.max() + 1, bool)
                low[spot[p["f"][np.isin(p["m"], floor)].ravel()]] = True
                width[low[spot]] = 0.02
        else:
            width = min(0.012 if not stone else 0.02, np.sort(size)[1] * 0.08)
        ok, q, about, share = safe(base, p, width)
        if not ok:
            torn += bool(about.get("sharp"))
            continue
        if q["t"].shape[1] >= 5:                           # the light on it, and how whole its skin is
            q["t"] = np.concatenate([q["t"][:, :5], np.where(about["edge"] & stone, 0.0, 1.0)[:, None]], 1)
        parts.append((i, nodes, prims, use, big, q))
        total += len(q["f"])
        if total > MOST * 2.2:                             # far too many already
            break
    return parts, total, torn


def one(name):
    path = os.path.join(HERE, "content", name, "level.gltf")
    g = Level(path)
    doc = g.doc
    names = [m["name"].lower() for m in doc["materials"]]
    clear = [m.get("alphaMode", "OPAQUE") != "OPAQUE" for m in doc["materials"]]
    out = people.File.__new__(people.File)
    out.blob = bytearray()
    out.doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": []}], "nodes": [], "meshes": [], "accessors": [], "bufferViews": []}
    users = {}
    for n in doc["nodes"]:
        if "mesh" in n:
            users.setdefault(n["mesh"], []).append(n)
    jobs = []
    for i, nodes in users.items():
        prims = doc["meshes"][i]["primitives"]
        if any("material" not in p or "indices" not in p or "NORMAL" not in p["attributes"] for p in prims) or len({"COLOR_0" in p["attributes"] for p in prims}) > 1:
            continue
        use = [k for k, p in enumerate(prims) if not clear[p["material"]] and not any(x in names[p["material"]] for x in LEAVE)]
        if use:
            m = matrix(nodes[0])[:3, :3]
            big = np.linalg.norm(m, axis=0)
            jobs.append([i, nodes, prims, use, big])
    before = made = 0
    ready = []
    for i, nodes, prims, use, big in jobs:
        p = gather(g, prims, use)
        p["v"], p["n"] = p["v"] * big, unit(p["n"] / big)               # in metres
        p = clean(p)
        size = np.ptp(p["v"], axis=0)
        stone = any(k in names[prims[q]["material"]] for q in use for k in STONE)
        chips = stone and np.sort(size)[1] > 0.5 and size.max() < 60
        floor = [q for q in use if "floor" in names[prims[q]["material"]]]
        ready.append((i, nodes, prims, use, big, p, size, stone, chips, floor))
    # how far apart the chips may be, for the map to stay within what it may have
    fine = 0.3
    for attempt in range(7):
        parts, total, torn = edged(ready, fine)
        if total <= MOST * 1.05:
            break
        fine *= 1.0 + 0.9 * min(total / MOST - 1, 1)
    for i, nodes, prims, use, big, q in parts:
        rows = []
        for k, p in enumerate(prims):
            if k in use:
                one_ = only(q, k)
                one_["v"], one_["n"] = one_["v"] / big, unit(one_["n"] * big)
            else:
                one_ = gather(g, prims, [k])
                if one_["t"].shape[1] == 5:
                    one_["t"] = np.concatenate([one_["t"], np.ones((len(one_["t"]), 1))], 1)
            before += doc["accessors"][p["indices"]]["count"] // 3
            attributes = {"POSITION": out.add(one_["v"].astype(np.float32), "VEC3", 34962), "NORMAL": out.add(one_["n"].astype(np.float32), "VEC3", 34962),
                          "TEXCOORD_0": out.add(one_["t"][:, :2].astype(np.float32), "VEC2", 34962)}
            if "COLOR_0" in p["attributes"]:
                attributes["COLOR_0"] = out.add(np.clip(one_["t"][:, 2:], 0, 1).astype(np.float32), "VEC4", 34962)
            rows.append({"attributes": attributes, "indices": out.add(one_["f"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)})
        out.doc["meshes"].append({"name": "edges_%d" % i, "primitives": rows})
        for n in nodes:
            out.doc["nodes"].append({"name": n["name"], "mesh": len(out.doc["meshes"]) - 1})
            out.doc["scenes"][0]["nodes"].append(len(out.doc["nodes"]) - 1)
            made += 1
    if out.doc["nodes"]:
        to = os.path.join(HERE, "content", name, "edges.glb")
        out.write(to + ".new")                               # the game may be reading the old one
        os.replace(to + ".new", to)
    print("%s: %d shapes in %d places have rounded edges, %d triangles, were %d; %d left as they were; stone cut every %.2f m" % (name, len(parts), made, total, before, torn, fine), flush=True)


# metres an edge is wide, how often curves are divided, from which angle on it is an edge and not a coarse curve
THINGS = {"p90": (0.0009, 1, 20), "pistol": (0.0008, 1, 20), "spas12": (0.0009, 1, 20), "staff": (0.0016, 1, 20), "zat": (0.0011, 1, 20), "hummer": (0.013, 1, 38), "semektet": (0.014, 1, 38), "chevrons": (0.012, 0, 24), "iris": (0.006, 1, 24)}
ROUND = ["wheel"]                                          # these are round and nothing else


def thing(job):
    folder, name = job
    path = os.path.join(HERE, "content", folder, name + ".glb")
    g = people.File(path)
    width, times, sharp_from = THINGS[name]
    if folder == "first":
        times = 2 if name in ("staff", "pistol") else 1
    before = after = 0
    notes = []
    for m in g.doc["meshes"]:
        prims = m["primitives"]
        names = [g.doc["materials"][p["material"]]["name"].lower() for p in prims]
        use = [k for k, n in enumerate(names) if "invisible" not in n and "camo_net" not in n]
        wheels = [k for k in use if any(r in names[k] for r in ROUND)]
        done = {}
        for some, angle, often in (([k for k in use if k not in wheels], sharp_from, times), (wheels, 52, 2)):
            if not some:
                continue
            p = gather(g, prims, some)
            ok, q, about, share = safe(p, p, width, angle)
            notes.append("%d sharp edges, %d%% of the corners rounded%s" % (about.get("sharp", 0), share * 100, "" if ok else ", NOT SOUND"))
            q = round_off(q, often)
            done.update({k: only(q, k) for k in some})
        for k in use:
            x = done[k]
            before += g.doc["accessors"][prims[k]["indices"]]["count"] // 3
            after += len(x["f"])
            joint = np.uint8 if x["j"].max() < 256 else np.uint16
            a = {"POSITION": g.add(x["v"].astype(np.float32), "VEC3", 34962), "NORMAL": g.add(unit(x["n"]).astype(np.float32), "VEC3", 34962), "TEXCOORD_0": g.add(x["t"][:, :2].astype(np.float32), "VEC2", 34962)}
            if "JOINTS_0" in prims[k]["attributes"]:
                a["JOINTS_0"], a["WEIGHTS_0"] = g.add(x["j"].astype(joint), "VEC4", 34962), g.add(x["w"].astype(np.float32), "VEC4", 34962)
            prims[k]["attributes"] = a
            prims[k]["indices"] = g.add(x["f"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)
    # those of the view through his own eyes have a name of their own: the other view has another shape
    g.write(os.path.join(HERE, "content/people", ("own_" if folder == "first" else "") + name + ".glb"))
    print("%s/%s: %d triangles, were %d; %s" % (folder, name, after, before, "; ".join(notes)), flush=True)


if __name__ == "__main__":
    from concurrent.futures import ProcessPoolExecutor
    if sys.argv[1:2] == ["--check"]:
        check()
    elif sys.argv[1:2] == ["--things"]:
        check()
        jobs = [(d, n) for d in ("characters", "first") for n in sys.argv[2:] or THINGS if n in THINGS and os.path.exists(os.path.join(HERE, "content", d, n + ".glb"))]
        with ProcessPoolExecutor(room.workers(4, 1)) as pool:
            list(pool.map(thing, jobs))
    else:
        check()
        maps = sys.argv[1:] or sorted(d for d in os.listdir(os.path.join(HERE, "content")) if os.path.exists(os.path.join(HERE, "content", d, "level.gltf")))
        with ProcessPoolExecutor(room.workers(3, 1)) as pool:
            list(pool.map(one, maps))
