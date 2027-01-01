#!/usr/bin/env python3
"""Real skin for the new heads, read once into content/scanskin.npz.

"Infinite, 3D Head Scan" by Lee Perry-Smith (www.triplegangers.com, now ir-ltd.net), Creative Commons Attribution 3.0, in engine/facescan. The head of the kit
(tools/scanhead.py) is laid over the scan; then every dot of the kit's picture knows its place on the scan: how the colour of skin differs from its mean there
(without the beard, the brows and the moles, which belong to that one man), how far the beard darkens it, and how the fine relief leans.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import newhead as N
import people
from people import HERE, blur, linear, unit
from shape import bell, soft

FROM = os.path.join(HERE, "engine/facescan")
SIZE = 2048
# where the scan's picture (1024 wide) shows some of the 68 marks
SEEN = {39: (464, 303), 42: (560, 303), 36: (408, 302), 45: (614, 302), 48: (458, 478), 54: (568, 478), 30: (512, 400), 33: (512, 430), 51: (512, 463), 57: (512, 497), 27: (512, 290), 8: (508, 608)}


def raster(t, f, values, size):
    """Values of corners over a picture; the first row of the picture is at the top."""
    out, on = np.zeros((size, size, values.shape[1]), np.float32), np.zeros((size, size), bool)
    p = np.c_[t[:, 0], 1 - t[:, 1]] * size - 0.5
    for tri in range(len(f[0])):
        a, x, y = f[1][tri], p[f[0][tri], 0], p[f[0][tri], 1]
        x0, x1, y0, y1 = max(int(np.floor(x.min())), 0), min(int(np.ceil(x.max())) + 1, size), max(int(np.floor(y.min())), 0), min(int(np.ceil(y.max())) + 1, size)
        det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if x1 <= x0 or y1 <= y0 or abs(det) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        u = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / det
        v = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / det
        ok = (u >= -1e-3) & (v >= -1e-3) & (u + v <= 1.001)
        if ok.any():
            out[y0:y1, x0:x1][ok] = u[ok, None] * values[a[0]] + v[ok, None] * values[a[1]] + (1 - u - v)[ok, None] * values[a[2]]
            on[y0:y1, x0:x1] |= ok
    return out, on


def sample(a, t):
    """Smoothly from a picture at places 0..1 (v down)."""
    h, w = a.shape[:2]
    x, y = np.clip(t[:, 0] * w - 0.5, 0, w - 1.01), np.clip(t[:, 1] * h - 0.5, 0, h - 1.01)
    i, j = x.astype(int), y.astype(int)
    u, v = (x - i)[:, None], (y - j)[:, None]
    return (a[j, i] * (1 - u) + a[j, i + 1] * u) * (1 - v) + (a[j + 1, i] * (1 - u) + a[j + 1, i + 1] * u) * v


def fill(a, bad, wide):
    """What is bad gets what is round it."""
    w = (~bad).astype(np.float32)
    out = np.zeros_like(a)
    done = np.zeros(a.shape[:2], np.float32)
    for r in (wide, wide * 3, wide * 9):
        b = blur(w, r)
        for c in range(a.shape[2]):
            one = blur(a[..., c] * w, r) / np.maximum(b, 1e-4)
            out[..., c] += one * (1 - done) * np.clip(b * 6, 0, 1)
        done += (1 - done) * np.clip(b * 6, 0, 1)
    return np.where(bad[..., None], out / np.maximum(done, 1e-3)[..., None], a)


def main():
    g = people.File(os.path.join(FROM, "LeePerrySmith.glb"))
    a = g.doc["meshes"][0]["primitives"][0]
    v, t = g.read(a["attributes"]["POSITION"]).astype(float), g.read(a["attributes"]["TEXCOORD_0"]).astype(float)
    f = g.read(a["indices"]).astype(int).reshape(-1, 3)
    if t[:, 1].min() < 0:
        t[:, 1] += 1
    col = linear(np.asarray(Image.open(os.path.join(FROM, "Map-COL.jpg")).convert("RGB")).astype(np.float32) / 255)
    rel = np.asarray(Image.open(os.path.join(FROM, "Infinite-Level_02_Tangent_SmoothUV.jpg")).convert("RGB")).astype(np.float32) / 127.5 - 1
    # which way up its picture is: skin of the nose must be near the middle and high in the relief
    marks = {}
    for flip in (False, True):
        tt = np.c_[t[:, 0], 1 - t[:, 1]] if flip else t
        marks[flip] = {m: v[np.hypot(*(tt - np.array(p) / 1024).T).argmin()] for m, p in SEEN.items()}
    flip = max(marks, key=lambda k: marks[k][30][2] - marks[k][8][2] + (marks[k][39][1] - marks[k][8][1]))
    t = np.c_[t[:, 0], 1 - t[:, 1]] if flip else t
    P = np.array([marks[flip][m] for m in SEEN])
    I = np.array([N.MARKS[m] for m in SEEN])
    # turn, move and scale the scan to the kit, while the kit takes its shape
    sn = N.normals(v, f)
    w = np.zeros(len(N.SCANS))
    fine = []                                              # the scan, dense
    for i in range(5):
        for j in range(5 - i):
            fine.append(np.array([i, j, 4 - i - j]) / 4)
    fine = np.array(fine)
    rng = np.random.default_rng(1)
    pick = rng.choice(np.nonzero((N.MEAN[:N.SKIN_END, 1] > -0.09) & (np.arange(N.SKIN_END) < N.FACE_END + 1839))[0], 4000, replace=False)
    A = P
    B = N.MEAN[I]
    for step in range(28):
        ca, cb = A.mean(0), B.mean(0)
        U, S, Vt = np.linalg.svd((A - ca).T @ (B - cb))
        R = (U @ np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))]) @ Vt)
        s = np.trace(((A - ca) @ R).T @ (B - cb)) / ((A - ca) ** 2).sum()
        sv, snn = ((v - ca) @ R) * s + cb, unit(sn @ R)
        dense = np.einsum("kc,ncd->nkd", fine, sv[f]).reshape(-1, 3)
        dn = unit(np.einsum("kc,ncd->nkd", fine, snn[f]).reshape(-1, 3))
        dt = np.einsum("kc,ncd->nkd", fine, t[f]).reshape(-1, 2)
        tree = cKDTree(dense)
        k = N.MEAN + np.tensordot(w, N.SCANS, 1)
        n = N.normals(k[:N.SKIN_END], N.SKIN)
        d, i = tree.query(k[pick])
        good = (d < (0.02 if step < 8 else 0.008)) & ((n[pick] * dn[i]).sum(1) > 0.5)
        p, q, no = pick[good], dense[i[good]], dn[i[good]]
        C = np.einsum("nvk,vk->vn", N.SCANS[:, p], no) / 0.0012
        c = ((q - N.MEAN[p]) * no).sum(1) / 0.0012
        M = N.SCANS[:, I].transpose(1, 2, 0).reshape(-1, len(w)) / 0.003
        m = ((P - ca) @ R * s + cb - N.MEAN[I]).reshape(-1) / 0.003
        w = np.linalg.solve(C.T @ C * 0.2 + M.T @ M + np.eye(len(w)) * 3, C.T @ c * 0.2 + M.T @ m)
        k = N.MEAN + np.tensordot(w, N.SCANS, 1)
        back = (q - cb) / s @ R.T + ca                    # the pairs, in the scan's own measure
        A, B = np.concatenate([np.repeat(P, 40, 0), back]), np.concatenate([np.repeat(k[I], 40, 0), q - no * ((q - k[p]) * no).sum(1, keepdims=True)])
    print("the kit lies on the scan: %.2f mm away in the middle, %.2f mm for nine of ten; one unit of the scan is %.4f m" % (np.median(d[good]) * 1000, np.quantile(d[good], 0.9) * 1000, s))
    # over the two pictures of the kit
    kn = N.normals(k[:N.SKIN_END], N.SKIN)
    out = {}
    for part, stuff in (("face", "M_Face"), ("back", "M_BackHead")):
        q = N.QUADS[N.STUFF == stuff]
        q = q[(q[:, :, 0] < N.FACE_END + 1839).all(1)]
        tri = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        size = SIZE if part == "face" else SIZE // 2
        a, on = raster(N.UV - [N.UV[tri[0, 0, 1], 0] // 1, 0], (tri[:, :, 1], tri[:, :, 0]), np.concatenate([k[:N.SKIN_END], kn], 1).astype(np.float32), size)
        place, no = a[on][:, :3], unit(a[on][:, 3:])
        d, i = tree.query(place + no * 0.0004)
        tri_ = f[i // len(fine)]                           # exactly where on that triangle
        a_, b_, c_ = sv[tri_[:, 0]], sv[tri_[:, 1]], sv[tri_[:, 2]]
        e0, e1, e2 = b_ - a_, c_ - a_, place - a_
        d00, d01, d11, d20, d21 = (e0 * e0).sum(1), (e0 * e1).sum(1), (e1 * e1).sum(1), (e2 * e0).sum(1), (e2 * e1).sum(1)
        det = np.maximum(d00 * d11 - d01 * d01, 1e-18)
        y_, z_ = np.clip((d11 * d20 - d01 * d21) / det, 0, 1), np.clip((d00 * d21 - d01 * d20) / det, 0, 1)
        more = np.maximum(y_ + z_, 1)
        y_, z_ = y_ / more, z_ / more
        uv = t[tri_[:, 0]] * (1 - y_ - z_)[:, None] + t[tri_[:, 1]] * y_[:, None] + t[tri_[:, 2]] * z_[:, None]
        c = np.zeros((size, size, 3), np.float32)
        c[on] = sample(col, uv)
        far = np.zeros((size, size), np.float32) + 1
        far[on] = d
        r = np.zeros((size, size, 3), np.float32)
        r[on] = sample(rel, uv)
        x = np.zeros((size, size, 3), np.float32)
        x[on] = place
        out[part] = (c, r, x, on, far)
        print(part, "%.0f%% of the picture, %.1f%% of it further than 3 mm from the scan" % (on.mean() * 100, (far[on] > 0.003).mean() * 100))
    np.savez(os.path.join(HERE, "content/scanskin.npz"), **{p + "_" + n: a for p, o in out.items() for n, a in zip(("colour", "relief", "place", "on", "far"), o)}, kit=k.astype(np.float32))


if __name__ == "__main__":
    main()
