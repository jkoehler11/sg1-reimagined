#!/usr/bin/env python3
"""The death glider and the Al'kesh, built anew after the show. The disc has both, but with 3,000 and 1,300 triangles they are made to be seen from afar.

    .venv/bin/python tools/craft.py [--out content/prologue] [glider alkesh]

Writes glider.glb and alkesh.glb. They keep the size and the outline of the disc's, so that they fit wherever those flew: in the Prologue and behind the menu
(prototype/space.gd) and in the missions (prototype/flyer.gd). Hulls are smooth surfaces between curves (patch), the golden fittings are plates of tools/fleet.py,
whose plating their material shares. The bow is towards -z, a unit is a metre.
Vertex colour as in tools/fleet.py: red: how light, green: windows, blue: gold, alpha: glow. Red 0 is black glass.
"""
import argparse
import math
import os

import numpy as np

from fleet import TAU, Hull

STEEL, DARK, GLASS = (0.95, 0, 0, 0), (0.45, 0, 0, 0), (0.0, 0, 0, 0)


def curve(points, smooth=True):
    """A way through points, asked for with numbers from 0 to 1; the first column says where on it each of them is, if there is one more than three."""
    p = np.array(points, float)
    if p.shape[1] == 4:
        at, p = p[:, 0], p[:, 1:]
    else:
        at = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        at /= at[-1]
    return lambda s: np.stack([follow(at, p[:, k], s, smooth) for k in range(p.shape[1])], -1)


def follow(x, y, at, smooth=True):
    """Through given values without overshooting (a monotone cubic)."""
    x, y, at = np.asarray(x, float), np.asarray(y, float), np.clip(np.asarray(at, float), x[0], x[-1])
    if not smooth or len(x) < 3:
        return np.interp(at, x, y)
    h = np.diff(x)
    d = np.diff(y) / h
    m = np.concatenate([[d[0]], np.where(d[:-1] * d[1:] > 0, 2 * d[:-1] * d[1:] / np.where(d[:-1] + d[1:] == 0, 1, d[:-1] + d[1:]), 0), [d[-1]]])
    i = np.clip(np.searchsorted(x, at, side="right") - 1, 0, len(h) - 1)
    t = (at - x[i]) / h[i]
    return y[i] * (2 * t ** 3 - 3 * t ** 2 + 1) + m[i] * h[i] * (t ** 3 - 2 * t ** 2 + t) + y[i + 1] * (3 * t ** 2 - 2 * t ** 3) + m[i + 1] * h[i] * (t ** 3 - t ** 2)


class Craft(Hull):
    def smooth(self, f, nu, nv, colour=STEEL, back=False, us=(0, 1), vs=(0, 1), sharp=False):
        """A round surface f(u, v), both from 0 to 1. `back`: seen from the other side. `colour`: one, or a function of u and v."""
        u, v = np.meshgrid(np.linspace(*us, nu + 1), np.linspace(*vs, nv + 1), indexing="ij")
        p = f(u, v)
        e = 1e-3
        du, dv = f(np.minimum(u + e, 1), v) - f(np.maximum(u - e, 0), v), f(u, np.minimum(v + e, 1)) - f(u, np.maximum(v - e, 0))
        n = np.cross(du, dv)
        l = np.linalg.norm(n, axis=-1, keepdims=True)
        if (l < 1e-9).any():                                 # at a point where a side has no length, the normal of its neighbours
            e2 = 0.02
            u2, v2 = np.clip(u, e2, 1 - e2), np.clip(v, e2, 1 - e2)
            n2 = np.cross(f(u2 + e2 / 2, v2) - f(u2 - e2 / 2, v2), f(u2, v2 + e2 / 2) - f(u2, v2 - e2 / 2))
            n = np.where(l < 1e-9, n2, n)
            l = np.linalg.norm(n, axis=-1, keepdims=True)
        n = n / np.maximum(l, 1e-12) * (-1 if back else 1)
        wide = np.linalg.norm(np.diff(p, axis=0), axis=-1).sum(0).max()
        high = np.linalg.norm(np.diff(p, axis=1), axis=-1).sum(1).max()
        uv = np.stack([(u - us[0]) / (us[1] - us[0]) * wide, (v - vs[0]) / (vs[1] - vs[0]) * high], -1) + self.r.uniform(0, 30, 2)
        c = colour(u, v) if callable(colour) else np.broadcast_to(np.array(colour, float), u.shape + (4,))
        pick = lambda a: np.stack([a[:-1, :-1], a[1:, :-1], a[1:, 1:], a[:-1, 1:]], 2).reshape(-1, 4, a.shape[-1])      # noqa: E731
        P, N, U, C = pick(p), pick(n), pick(uv), pick(c)
        if back:
            P, N, U, C = (a[:, ::-1] for a in (P, N, U, C))
        self.p.append(P.reshape(-1, 3)); self.n.append(N.reshape(-1, 3)); self.u.append(U.reshape(-1, 2)); self.c.append(C.reshape(-1, 4))
        self.count += len(P)

    def both(self, make):
        """Makes something on the left side and its likeness on the right."""
        keep = [len(a) for a in (self.p, self.n, self.u, self.c)]
        make()
        for a, k in zip((self.p, self.n, self.u, self.c), keep):
            for b in list(a[k:]):
                b = b.reshape(-1, 4, b.shape[-1])[:, ::-1].reshape(-1, b.shape[-1]).copy()      # a mirror turns every piece round
                if a is self.p or a is self.n:
                    b[:, 0] *= -1
                a.append(b)
        self.count = sum(len(b) for b in self.p) // 4

    def tube(self, way, size, colour=STEEL, n=40, m=10, flat=1.0, up=(0, 1, 0)):
        """A round bar along a way; `size`: how thick, or a function."""
        up = np.array(up, float)

        def f(u, v):
            p, q = way(u), way(np.clip(u + 1e-3, 0, 1)) - way(np.clip(u - 1e-3, 0, 1))
            q /= np.linalg.norm(q, axis=-1, keepdims=True)
            s = np.cross(q, up)
            s /= np.linalg.norm(s, axis=-1, keepdims=True)
            t = np.cross(s, q)
            r = (size(u) if callable(size) else size * np.ones_like(u))[..., None]
            return p + r * (s * np.cos(v * TAU)[..., None] + t * np.sin(v * TAU)[..., None] * flat)
        self.smooth(f, n, m, colour)

    def fittings(self, f, size, large, small, heights, **how):
        """Plates on a surface f(u, v) from 0 to 1, whose sides are about `size` long."""
        side = how.pop("side", 1)
        turn = side < 0                            # seen from the other side it is laid out the other way round

        def g(u, v, z):
            a, b, e = (1 - u / size[0] if turn else u / size[0]), v / size[1], 2e-3
            n = np.cross(f(a + e, b) - f(a - e, b), f(a, b + e) - f(a, b - e))
            n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
            return f(a, b) + n * z[..., None] * side
        self.plates(g, self.cut(size, large, small, how.pop("wild", 0.25), how.pop("shape", 2.4)), heights, **how)


def between(a, b, rise=None):
    """The surface between two ways: u along them, v from the first to the second; rise(u, v) is added to its height."""
    def f(u, v):
        p = a(u) * (1 - v[..., None]) + b(u) * v[..., None]
        if rise:
            p = p + np.stack([np.zeros_like(u), rise(u, v), np.zeros_like(u)], -1)
        return p
    return f


# ---- the death glider

def glider():
    h = Craft(3)
    # the wing as seen from above: where it begins and ends at each distance from the middle, how high it is and how thick
    lead = lambda x: follow([1.5, 4, 6.5, 8.6, 9.3, 10.1, 11.0], [-2.35, -2.5, -2.58, -2.72, -3.0, -3.3, -3.9], x)      # noqa: E731
    trail = lambda x: follow([1.5, 2.2, 5.7, 7.9, 9.4, 10.3, 10.75, 11.0], [5.3, 5.15, 3.8, 1.9, 0.5, -0.9, -2.5, -3.8], x)      # noqa: E731
    middle = lambda x: follow([1.0, 2.0, 4.0, 6.0, 8.0, 9.5, 11.0], [0.85, 0.72, 0.22, -0.68, -1.90, -3.00, -4.18], x)      # noqa: E731
    thick = lambda x: follow([1.0, 3.0, 8.0, 11.0], [0.62, 0.46, 0.20, 0.05], x)      # noqa: E731

    def over(p, side=1.0):
        x, z = p[..., 0], p[..., 1]
        c = np.clip((z - lead(x)) / np.maximum(trail(x) - lead(x), 0.05), 0, 1)
        y = middle(x) + thick(x) * side * (np.sqrt(c) * (1 - c) * 2.3 + 0.10 * c)
        return np.stack([x, y, z], -1)

    def plan(points):
        return curve([(x, z) for x, z in points])
    root = 1.6
    A = plan([(root, lead(root)), (4, lead(4)), (6.5, lead(6.5)), (8.65, lead(8.65))])
    B = plan([(root, 0.75), (4.2, 0.35), (6.7, -0.35), (7.75, -1.05), (8.65, -2.70)])
    C = plan([(root, 4.5), (4.3, 3.05), (6.5, 1.45), (8.1, -0.55), (9.10, -2.85)])
    D = plan([(root, 5.3), (4.0, 4.55), (5.9, 3.65), (7.9, 1.95), (9.35, 0.45), (10.25, -0.95), (10.72, -2.4), (10.95, -3.85)])
    on = lambda a, b, lift=None, side=1.0: (lambda u, v: over(a(u) * (1 - v[..., None]) + b(u) * v[..., None], side) + (0 if lift is None else np.stack([0 * u, lift(u, v), 0 * u], -1)))      # noqa: E731

    def wing():
        h.smooth(on(A, B), 48, 20, (0.80, 0, 0, 0), back=True)            # the bare plate in front
        # three steps of armour over its root, each shorter than the one under it
        for i, (to, deep, lift) in enumerate(((0.62, 0.62, 0.07), (0.48, 0.46, 0.14), (0.35, 0.32, 0.21))):
            f = lambda u, v, to=to, deep=deep, lift=lift: on(A, B, lambda a, b: lift * np.minimum(1, np.minimum(v, 1 - v) * 9) * np.minimum(1, (1 - u) * 9))(u * to, v * deep * (1 - 0.55 * u))      # noqa: E731
            h.smooth(f, 40, 26, (0.86 + 0.06 * i, 0, 0, 0), back=True)
        h.smooth(on(B, C), 50, 14, (0.24, 0, 0.35, 0), back=True)          # a dark bed, and the golden fittings in it
        bed = on(B, C)
        h.fittings(lambda u, v: bed(0.985 * u + 0.005, 0.03 + 0.94 * v), (11.0, 3.0), 0.62, 0.15, (0.05, 0.09, 0.14, 0.20), skip=0.05, gold=1.0, seam=0.022, bevel=0.018, light=(0.35, 1.05), side=-1, wild=0.3, shape=3.4)
        h.fittings(lambda u, v: bed(0.985 * u + 0.005, 0.03 + 0.94 * v), (11.0, 3.0), 0.34, 0.09, (0.19, 0.25), skip=0.72, gold=1.0, seam=0.02, bevel=0.015, light=(0.6, 1.25), side=-1)
        for way, lift, r in ((B, 0.03, 0.05), (C, 0.05, 0.065)):
            h.tube(lambda u, way=way, lift=lift: over(way(u)) + [0, lift, 0], r, (0.75, 0, 0, 0), 60, 8)
        # feathers: each begins with a rib and rises towards the next
        n = 15
        for k in range(n):
            a, b = (k / n) ** 0.94, ((k + 1) / n) ** 0.94
            end = 0.10 + 0.12 * (k / n)

            def feather(u, v, a=a, b=b, end=end):
                s = a + (b - a) * u
                v = np.clip(v, 0, 1)
                p = C(s) * (1 - v[..., None]) + D(s) * v[..., None]
                out = D(s) - C(s)
                out /= np.linalg.norm(out, axis=-1, keepdims=True)
                p = p + out * (v * (end * np.sin(np.clip(u, 0, 1) * math.pi) ** 0.6))[..., None]      # its end is round
                rib = 0.15 * np.exp(-((u - 0.10) / 0.075) ** 2)
                q = over(p)
                q[..., 1] += (rib + 0.02 + 0.11 * u ** 1.4) * np.minimum(1, v * 14 + 0.15) * (1 - 0.35 * v)
                return q
            h.smooth(feather, 18, 14, lambda u, v: np.stack([np.where(u < 0.05, 0.3, 0.78 + 0.22 * u - 0.10 * np.exp(-((u - 0.26) / 0.06) ** 2) * 3), 0 * u, 0 * u, 0 * u], -1), back=True)
            # the step down to the next one, and the end
            h.smooth(lambda u, v, f=feather, deep=0.16 if k < n - 1 else 0.30: f(np.ones_like(u), v) + np.stack([0 * u, -deep * u, 0 * u], -1), 1, 10, (0.35, 0, 0, 0), back=True)
            h.smooth(lambda u, v, f=feather: f(np.zeros_like(u), v) + np.stack([0 * u, -0.10 * u, 0 * u], -1), 1, 10, (0.35, 0, 0, 0))
            h.smooth(lambda u, v, f=feather: f(u, np.ones_like(u)) * (1 - v[..., None]) + over(D(a + (b - a) * u), -1.0) * v[..., None], 12, 2, (0.5, 0, 0, 0), back=True)
        # from below: smooth and dark, with a few raised plates
        whole = lambda u, v: over(np.stack([root + (10.95 - root) * u, lead(root + (10.95 - root) * u) * (1 - v) + trail(root + (10.95 - root) * u) * v], -1), -1.0)      # noqa: E731
        h.smooth(whole, 70, 18, (0.55, 0, 0, 0))
        h.fittings(lambda u, v: whole(0.04 + 0.62 * u, 0.2 + 0.55 * v), (6.0, 3.2), 1.5, 0.3, (0.04, 0.08), skip=0.35, light=(0.5, 0.8), side=1)
        # the staff cannon under it
        x, y = 4.64, -0.95
        bar = lambda z0, z1: (lambda u: np.stack([x + 0 * u, y + 0 * u, z0 + (z1 - z0) * u], -1))      # noqa: E731
        h.tube(bar(-3.72, 0.55), 0.105, (0.6, 0, 0, 0), 2, 14)
        h.tube(bar(-5.28, -3.60), lambda u: 0.02 + 0.29 * np.sin(np.clip(u, 0, 1) * math.pi) ** 0.55, (0.95, 0, 0, 0), 28, 20)
        for z in np.linspace(-4.95, -3.95, 8):                  # rings round its head
            h.tube(lambda u, z=z: np.stack([x + 0.30 * np.cos(u * TAU), y + 0.30 * np.sin(u * TAU), z + 0 * u], -1), 0.028, (0.7, 0, 0, 0), 24, 6, up=(0, 0, 1))
        h.tube(bar(-3.3, -2.5), 0.17, (0.8, 0, 0.9, 0), 1, 16)
        h.tube(bar(-0.9, 0.5), lambda u: 0.10 + 0.13 * np.sin(u * math.pi) ** 0.5, (0.75, 0, 0, 0), 16, 16)
        h.tube(lambda u: np.stack([x + 0 * u, y + 1.1 * u, -0.3 + 0.25 * u], -1), lambda u: 0.13 + 0.10 * u, (0.7, 0, 0, 0), 4, 12, flat=2.4, up=(0, 0, 1))
    h.both(wing)

    # the body: a shell like a boat, closed on top
    zs = [-4.08, -4.0, -3.75, -3.3, -2.5, -1.2, 0.5, 2.2, 3.6, 4.6, 5.1, 5.3]
    wide = [0.0, 0.62, 1.05, 1.42, 1.78, 2.05, 2.24, 2.34, 2.22, 1.85, 1.3, 0.0]
    top_ = [0.0, 0.16, 0.28, 0.38, 0.48, 0.60, 0.66, 0.62, 0.50, 0.32, 0.18, 0.0]
    low = [0.0, 0.34, 0.60, 0.86, 1.12, 1.36, 1.50, 1.46, 1.18, 0.74, 0.36, 0.0]
    mid = [0.62, 0.62, 0.62, 0.64, 0.66, 0.70, 0.74, 0.78, 0.82, 0.84, 0.86, 0.86]

    def shell(u, v):
        t = 0.5 - 0.5 * np.cos(u * math.pi)                    # closer together at both ends
        z = zs[0] + (zs[-1] - zs[0]) * t
        a = v * TAU
        c, s = np.cos(a), np.sin(a)
        w, t_, l, m = (follow(zs, k, z) for k in (wide, top_, low, mid))
        k = np.sign(c) * np.abs(c) ** 0.82
        return np.stack([w * k, m + np.where(s > 0, t_ * np.abs(s) ** 0.75, -l * np.abs(s) ** 1.1), z], -1)
    h.smooth(shell, 90, 72, lambda u, v: np.stack([np.where(v < 0.5, 0.88, 0.72), 0 * u, 0 * u, 0 * u], -1), back=True)
    h.tube(lambda u: np.stack([np.sin((u - 0.5) * 4.0) / math.sin(2.0) * follow([0, 0.5, 1], [1.95, 1.9, 1.95], u), 0.80 + 0 * u, -1.9 - 2.25 * np.cos((u - 0.5) * 4.0) * 0.96], -1), 0.05, (0.45, 0, 0, 0), 60, 8)      # a seam round the bow
    h.fittings(lambda u, v: shell(0.25 + 0.5 * u, 0.60 + 0.30 * v), (6, 3.4), 1.6, 0.4, (0.04, 0.07), skip=0.3, light=(0.55, 0.9), side=-1)

    # the cockpit: panes between bars, in front of a broad hoop
    def arch(z, w, top, foot, n=6):
        a = np.linspace(0, math.pi, n + 1)
        return [np.array([w * np.sign(math.cos(k)) * abs(math.cos(k)) ** 0.85, foot + (top - foot) * abs(math.sin(k)) ** 0.9, z]) for k in a]
    rings = [arch(-3.35, 0.62, 1.16, 0.98), arch(-1.75, 1.12, 2.14, 1.06), arch(0.35, 1.42, 2.62, 1.16)]
    for p, q in zip(rings, rings[1:]):
        for i in range(6):
            m = (p[i] + p[i + 1] + q[i] + q[i + 1]) / 4
            h.face_glass([p[i], q[i], q[i + 1], p[i + 1]], m)
    bars = [(r[i], r[i + 1]) for r in rings for i in range(6)] + [(p[i], q[i]) for p, q in zip(rings, rings[1:]) for i in range(7)]
    for a, b in bars:
        h.tube(lambda u, a=a, b=b: a + (b - a) * u[..., None], 0.052, (0.8, 0, 0, 0), 1, 8, up=(0.3, 1, 0.2))
    h.face_glass([rings[0][0], rings[0][2], rings[0][4], rings[0][6]], np.array([0, 1.0, -3.3]))

    def hoop(u, v, grow=0.0):                                  # u from side to side, v from front to back
        a = u * math.pi
        bump = np.sin(np.clip(v, 0, 1) * math.pi) ** 0.5
        return np.stack([(1.50 + 0.28 * bump) * np.cos(a), 0.95 + (1.72 + 0.20 * bump) * np.sin(a), 0.22 + 0.78 * v], -1)
    h.smooth(hoop, 60, 16, (0.92, 0, 0, 0))
    h.tube(lambda u: np.stack([1.53 * np.cos(u * math.pi), 0.95 + 1.76 * np.sin(u * math.pi), 0.2 + 0 * u], -1), 0.07, (0.5, 0, 0, 0), 48, 8, up=(0, 0, 1))
    for s in (-1, 1):                                          # golden fittings at its foot
        for k in range(7):
            h.box([s * (1.50 + 0.09 * (k % 2)), 1.20, -2.35 + k * 0.44], (0.13, 0, 0), (0, 0.07 + 0.03 * (k % 3), 0), (0, 0, 0.17), 1, 0.1, (0.0, 0.02), gold=1.0, light=(0.6, 1.1))

    def dome(u, v):                                            # u round its crown, v from the hoop to the back
        a, b = u * math.pi, v * math.pi / 2
        r = np.cos(b)
        return np.stack([1.72 * r * np.cos(a), 0.92 + 1.94 * r * np.sin(a), 0.85 + 3.35 * np.sin(b)], -1)
    h.smooth(dome, 64, 32, (1.0, 0, 0, 0))

    def cowl():                                                # an engine beside it: pointed in front, open behind
        zc = [0.15, 0.6, 1.4, 2.6, 3.8, 4.55]
        half, tall = [0.03, 0.26, 0.55, 0.80, 0.84, 0.70], [0.02, 0.20, 0.44, 0.62, 0.58, 0.40]
        cx, cy = [1.95, 2.0, 2.12, 2.18, 2.06, 1.94], [1.02, 1.05, 1.12, 1.17, 1.16, 1.12]

        def f(u, v, k=1.0):
            z = zc[0] + (zc[-1] - zc[0]) * u
            a = v * TAU
            return np.stack([follow(zc, cx, z) + k * follow(zc, half, z) * np.cos(a), follow(zc, cy, z) + k * follow(zc, tall, z) * np.sin(a), z], -1)
        h.smooth(f, 50, 32, (0.95, 0, 0, 0), back=True)
        end = lambda v, k, z: f(np.ones_like(v), v, k) + np.stack([0 * v, 0 * v, 0 * v + z], -1)      # noqa: E731
        for k0, z0, k1, z1, c in ((1.0, 0.0, 0.94, 0.07, STEEL), (0.94, 0.07, 0.84, 0.05, STEEL), (0.84, 0.05, 0.80, -0.16, DARK), (0.80, -0.16, 0.001, -0.10, (1.0, 0, 0, 0.72))):
            h.smooth(lambda u, v, k0=k0, z0=z0, k1=k1, z1=z1: end(v, k0, z0) * (1 - u[..., None]) + end(v, k1, z1) * u[..., None], 4 if c[3] else 1, 32, c, back=True)
        for s in (-0.5, 0.0, 0.5):                              # bars before the light
            h.tube(lambda u, s=s: np.stack([1.94 + 0.70 * 0.8 * s + 0 * u, 1.12 + 0.40 * 0.8 * math.sqrt(1 - s * s) * (2 * u - 1), 4.49 + 0 * u], -1), 0.022, (0.4, 0, 0, 0), 1, 6, up=(0, 0, 1))
    h.both(cowl)
    return h


def face_glass(self, corners, mid):
    c = np.array([np.asarray(q, float) for q in corners])
    if np.cross(c[2] - c[0], c[3] - c[1]) @ (mid - np.array([0, 0.9, -0.6])) < 0:
        c = c[::-1]
    self.quads(c[None], np.zeros((1, 4, 2)), np.array([GLASS], float))


Craft.face_glass = face_glass


# ---- the Al'kesh

def alkesh():
    h = Craft(8)
    peak = np.array([0, 9.42, 0.05])
    M = curve([(0, 0, 0.75, -19.55), (0.12, 0, 1.75, -17.4), (1, *peak)], False)      # the ridge from the bow to the top
    K = curve([(0, 0.95, 0.62, -19.45), (0.14, 2.15, 1.95, -16.4), (0.36, 3.15, 3.55, -11.4), (0.56, 4.35, 4.40, -6.8), (0.74, 6.0, 4.35, -3.0), (0.88, 8.2, 3.25, 0.1), (1, 10.3, 1.75, 2.5)])      # the arch over the flank
    O = curve([(0, 1.25, 0.10, -19.85), (0.14, 5.4, -0.10, -17.1), (0.30, 8.6, -0.18, -14.2), (0.52, 11.3, -0.25, -9.0), (0.70, 12.35, -0.28, -4.8), (0.86, 12.75, -0.28, -1.2), (1, 12.95, -0.25, 3.4)])      # the outline

    def flank():
        side = between(M, K, lambda u, v: -0.55 * np.sin(v * math.pi) * np.sin(np.clip(u, 0, 1) * math.pi) ** 0.5)
        h.smooth(side, 110, 30, lambda u, v: np.stack([0.80 + 0.12 * np.cos(v * 2), 0 * u, 0 * u, 0 * u], -1))
        # broad plates on it, and small ones about the bow
        h.fittings(lambda u, v: side(0.05 + 0.93 * u, 0.06 + 0.60 * v), (20, 4.2), 3.2, 0.9, (0.035, 0.06), skip=0.25, light=(0.72, 1.02), seam=0.04, bevel=0.03, bend=0.7, windows=0.03)
        h.fittings(lambda u, v: side(0.03 + 0.20 * u, 0.12 + 0.72 * v), (4.2, 1.5), 0.55, 0.12, (0.06, 0.11, 0.18), skip=0.25, light=(0.55, 1.1), windows=0.15)
        # the band of fittings along the arch, between two rails
        band = lambda u, v: side(u, 0.78 + 0.20 * v)      # noqa: E731
        h.fittings(lambda u, v: band(0.02 + 0.965 * u, v), (25, 1.15), 0.75, 0.14, (0.08, 0.14, 0.22), skip=0.06, gold=0.45, light=(0.40, 0.95), seam=0.02, bevel=0.02, shape=3.2)
        h.fittings(lambda u, v: band(0.02 + 0.965 * u, v), (25, 1.15), 0.42, 0.10, (0.24, 0.30), skip=0.75, gold=0.7, light=(0.6, 1.15), seam=0.02, bevel=0.02)
        for way, r, c in ((lambda u: side(u, 0 * u + 0.77), 0.10, 0.9), (lambda u: K(u) + [0, 0.10, 0], 0.21, 1.2)):
            h.tube(way, r, (c, 0, 0, 0), 120, 12)
        h.smooth(lambda u, v: K(u) + np.stack([0 * u, 0.05 - 0.75 * v, 0 * u], -1), 90, 2, DARK)
        # the dark oval under it, polished
        inner = between(lambda u: K(u) - [0, 0.55, 0], lambda u: O(u) + [0, 0.05, 0], lambda u, v: 1.05 * np.sin(v * math.pi) ** 0.8 * np.sin(np.clip(u, 0, 1) * math.pi) ** 0.6)
        h.smooth(inner, 110, 30, (0.30, 0, 0, 0))
        for t in (0.20, 0.36, 0.52, 0.68, 0.83):                  # ribs across it
            h.tube(lambda u, t=t: inner(t + 0.045 * np.sin(u * math.pi), u) + [0, 0.02, 0], 0.075, (0.55, 0, 0, 0), 24, 8, up=(0, 0, 1))
        h.tube(lambda u: O(u) + [0, 0.0, 0], 0.20, (1.0, 0, 0, 0), 120, 12)      # the rim of the hull
        # plates that stand off the rim before the engines, each over the next
        for z, out, long_ in ((-2.9, 0.35, 2.6), (-0.5, 0.45, 2.6), (1.9, 0.5, 2.6)):
            x = 12.6 + 0.10 * (z + 3)
            h.box([x + out * 0.3, -0.10, z + 1.0], (0.34, -0.09, 0), (0.03, 0.13, 0), (0.12, 0, long_ / 2), 1.4, 0.3, (0.02, 0.05), taper=(0.7, 0.8), light=(0.7, 1.05))
        # the roof over the engines
        rim = curve([(0, 12.95, -0.05, 3.4), (0.18, 11.9, 0.35, 6.0), (0.42, 9.5, 0.95, 8.7), (0.62, 7.1, 1.45, 10.3), (0.80, 4.4, 1.50, 11.2), (1, 0, 1.55, 11.9)])
        # its front edge is the crease from the top to the end of the arch
        back = lambda u, v: peak * (1 - v[..., None]) + rim(u) * v[..., None] + np.stack([0 * u, -0.9 * np.sin(v * math.pi) * np.sin(np.clip(u, 0, 1) * math.pi) ** 0.5, 0 * u], -1)      # noqa: E731
        h.smooth(back, 60, 50, (0.84, 0, 0, 0))
        h.fittings(lambda u, v: back(0.06 + 0.90 * u, 0.22 + 0.72 * v), (13, 8.5), 3.0, 0.8, (0.035, 0.07), skip=0.25, light=(0.70, 1.02), seam=0.04, bevel=0.03, bend=0.7, windows=0.03)
        h.fittings(lambda u, v: back(0.02 + 0.96 * u, 0.93 + 0.06 * v), (15, 0.8), 0.9, 0.15, (0.07, 0.13), skip=0.1, gold=0.45, light=(0.45, 0.95))
        h.tube(lambda u: back(0 * u, u) + [0, 0.05, 0], 0.15, (1.0, 0, 0, 0), 50, 10)
        h.tube(rim, 0.17, (1.0, 0, 0, 0), 70, 10)
        # under the roof: a wall set back, and the lower lip
        wall = lambda u: rim(u) * [0.91, 1, 0.91] + [0, -0.15, 0]      # noqa: E731
        lip = lambda u: np.stack([rim(u)[..., 0] * 0.97, -1.95 - 0.5 * u, rim(u)[..., 2] * 0.985], -1)      # noqa: E731
        foot = lambda u: np.stack([rim(u)[..., 0] * 0.91, -1.85 - 0.5 * u, rim(u)[..., 2] * 0.91], -1)      # noqa: E731
        h.smooth(between(rim, wall), 50, 1, DARK)
        h.smooth(between(wall, foot), 60, 4, (0.35, 0, 0, 0))
        h.fittings(lambda u, v: between(wall, foot)(0.03 + 0.95 * u, 0.06 + 0.88 * v), (14, 2.3), 0.9, 0.2, (0.06, 0.14, 0.24), skip=0.15, light=(0.35, 0.8), windows=0.45)
        h.smooth(between(foot, lip), 50, 1, (0.6, 0, 0, 0))
        h.tube(lip, 0.14, (0.95, 0, 0, 0), 70, 10)
        # its end on the side
        h.smooth(lambda u, v: (O(np.ones_like(u)) + [-0.1, 0, 0]) * (1 - u[..., None]) + wall(0 * u) * u[..., None] + np.stack([0 * u, -1.9 * v, 0 * u], -1), 2, 2, (0.5, 0, 0, 0))
        # the long bar between the engines
        bar = lambda u, v: np.stack([6.9 * (1 - u), -0.45 + 0.85 * np.cos(v * math.pi), (rim(0.64 + 0.36 * u)[..., 2] * 0.91 + 0.95 * np.sin(v * math.pi) ** 0.7)], -1)      # noqa: E731
        h.smooth(bar, 40, 18, (0.9, 0, 0, 0))
        h.fittings(lambda u, v: bar(0.02 + 0.97 * u, 0.28 + 0.44 * v), (6.8, 1.2), 0.9, 0.12, (0.04, 0.08), skip=0.1, light=(0.5, 1.0), windows=0.7)
        # two engines
        for x, z in ((8.35, 9.35), (10.45, 7.35)):
            way = np.array([0.42, 0, 0.91]) if x < 9 else np.array([0.62, 0, 0.78])
            at = np.array([x, -0.62, z])
            across, up = np.cross([0, 1.0, 0], way), np.array([0, 1.0, 0])

            def turned(r0, d0, r1, d1, c, n=1, at=at, way=way, across=across, up=up):
                f = lambda u, v: at + way * (d0 + (d1 - d0) * u)[..., None] + (r0 + (r1 - r0) * u)[..., None] * (across * np.cos(v * TAU)[..., None] + up * np.sin(v * TAU)[..., None])      # noqa: E731
                h.smooth(f, n, 40, c, back=True)
            for r0, d0, r1, d1, c in ((0.72, -1.9, 0.98, -0.9, STEEL), (0.98, -0.9, 0.98, -0.55, STEEL), (0.98, -0.55, 0.86, -0.50, DARK), (0.86, -0.50, 0.86, -0.25, (0.6, 0, 0.9, 0)), (0.86, -0.25, 0.95, -0.2, STEEL), (0.95, -0.2, 0.92, 0.42, STEEL),
                                      (0.92, 0.42, 0.80, 0.46, STEEL), (0.80, 0.46, 0.66, -0.05, DARK), (0.66, -0.05, 0.60, -0.05, (0.8, 0, 0, 0)), (0.60, -0.05, 0.001, 0.02, (1.0, 0, 0, 1.0))):
                turned(r0, d0, r1, d1, c, 4 if c[3] else 1)
            for k in range(14):                                     # fins round it
                a = TAU * k / 14
                o = across * math.cos(a) + up * math.sin(a)
                h.box(at + o * 0.99 + way * 0.1, np.cross(way, o) * 0.05, o * 0.05, way * 0.27, 1, 0.1, (0.0,), light=(0.7, 0.9))
    h.both(flank)
    for way in (lambda u: M(u) + [0, 0.05, 0], lambda u: peak * (1 - u[..., None]) + np.array([0, 1.55, 11.9]) * u[..., None] + np.stack([0 * u, 0.04 - 0.0 * u, 0 * u], -1)):
        h.tube(way, 0.16, (1.05, 0, 0, 0), 60, 10)
    # from below: a shallow bowl, plates all over it, and the shaft of the rings
    edge = np.array([O(s) for s in np.linspace(0, 1, 60)] + [[12.5, -1.95, 4.4], [11.5, -2.0, 5.9], [9.2, -2.1, 8.55], [6.9, -2.2, 10.15], [4.3, -2.35, 11.0], [0, -2.45, 11.7]])
    half = curve(edge)
    first = np.array([0, 0.05, -19.95])

    def outline(u):
        s = np.abs(2 * u - 1)                                   # from the stern round the left side to the bow and back on the right
        p = half(s)
        p = np.where((s < 0.01)[..., None], first * (1 - s[..., None] / 0.01) + half(0 * s + 0.01) * (s[..., None] / 0.01), p)
        p[..., 0] *= np.where(u < 0.5, 1, -1)
        return p
    heart = np.array([0, -3.95, -3.5])

    def bowl(u, v):
        p = outline(u)
        q = heart * (1 - v[..., None]) + p * v[..., None]
        q[..., 1] = p[..., 1] + (heart[1] - p[..., 1]) * np.clip(1 - v ** 2.6, 0, 1)
        return q
    h.smooth(bowl, 160, 40, (0.5, 0, 0, 0))
    h.fittings(lambda u, v: bowl(u, 0.24 + 0.72 * v), (64, 10), 2.2, 0.35, (0.05, 0.10, 0.18), skip=0.12, light=(0.38, 0.85), seam=0.035, bevel=0.035, windows=0.04, bend=0.9, side=1)
    for r0, y0, r1, y1, c in ((2.7, -3.82, 2.5, -4.15, STEEL), (2.5, -4.15, 1.9, -4.15, STEEL), (1.9, -4.15, 1.75, -3.7, DARK), (1.75, -3.7, 1.55, -3.66, (1.0, 0, 0, 0.55)), (1.55, -3.66, 0.001, -3.5, (0.15, 0, 0, 0))):
        h.smooth(lambda u, v, r0=r0, y0=y0, r1=r1, y1=y1: np.stack([(r0 + (r1 - r0) * u) * np.cos(v * TAU), y0 + (y1 - y0) * u, -3.5 + (r0 + (r1 - r0) * u) * np.sin(v * TAU)], -1), 1, 48, c, back=True)
    # two hatches for bombs, and the turrets
    for s in (-1, 1):
        h.box([s * 3.9, -3.72, 0.9], (1.25, 0, 0), (0, 0.28, 0), (0, 0, 0.75), 0.9, 0.2, (0.03, 0.07), light=(0.5, 0.9), faces="xXyzZ")
    for p, up in (((0, 3.9, -12.6), 1), ((0, -3.45, -11.6), -1)):
        for r0, y0, r1, y1, c in ((0.95, 0, 0.85, 0.35, DARK), (0.85, 0.35, 0.62, 0.72, STEEL), (0.62, 0.72, 0.001, 0.86, STEEL)):
            h.smooth(lambda u, v, r0=r0, y0=y0, r1=r1, y1=y1, p=p, up=up: np.stack([p[0] + (r0 + (r1 - r0) * u) * np.cos(v * TAU), p[1] + up * (y0 + (y1 - y0) * u), p[2] + (r0 + (r1 - r0) * u) * np.sin(v * TAU)], -1), 4, 32, c, back=up < 0)
        for s in (-1, 1):
            h.tube(lambda u, s=s: np.stack([0 * u + s * 0.26, 0 * u + p[1] + up * 0.5, p[2] - 0.5 - 1.5 * u], -1), lambda u: 0.085 + 0.05 * (u > 0.8), (0.8, 0, 0.6, 0), 10, 10)
    # the snout, in which the arches and the rim meet
    h.smooth(lambda u, v: np.stack([1.75 * np.sin(u * math.pi) * np.cos(v * TAU), 0.22 + 0.62 * np.sin(u * math.pi) * np.sin(v * TAU), -18.9 - 1.15 * np.cos(u * math.pi)], -1), 32, 32, (0.95, 0, 0, 0), back=True)
    # the windows of the bridge, in a housing on the bow
    h.box([0, 1.95, -17.35], (0.95, 0, 0), (0, 0.30, 0.05), (0, 0.55, 1.15), 0.8, 0.2, (0.03, 0.06), taper=(0.72, 0.7), light=(0.75, 1.1))
    h.quads(np.array([[[-0.72, 1.48, -18.50], [-0.55, 1.90, -18.42], [0.55, 1.90, -18.42], [0.72, 1.48, -18.50]]]), np.zeros((1, 4, 2)), np.array([GLASS], float))
    return h


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("what", nargs="*", default=["glider", "alkesh"])
    a.add_argument("--out", default="content/prologue")
    a = a.parse_args()
    for w in a.what:
        {"glider": glider, "alkesh": alkesh}[w]().write(os.path.join(a.out, w + ".glb"))
