#!/usr/bin/env python3
"""Which mix of scans looks like the people in a set of pictures (newhead.py takes it from content/likeness.npz).

    .venv/bin/python -I tools/likeness.py draw DIR             heads that are known, drawn from several sides, for the finder of points
    engine/measure/env/bin/python -I tools/facepoints.py DIR   finds 478 points in every picture DIR/NAME/NN (MediaPipe, Apache 2.0) -> DIR/points.npz
    .venv/bin/python -I tools/likeness.py link DIR             which place of the scans each point means -> content/facelinks.npz
    .venv/bin/python -I tools/likeness.py learn DIR            close pictures of the finished heads (people.gd: front 00, face 01, side 04): how far the finder is off -> facelinks.npz
    .venv/bin/python -I tools/likeness.py fit DIR NAME=00,03,...   one shape for all pictures of a person; where the camera stood and what the face did, for each (LIKENESS=FILE)
    .venv/bin/python -I tools/likeness.py join FILE ...        all people -> content/likeness.npz
    .venv/bin/python -I tools/likeness.py closer DIR RENDERS NAME=00,03,...   the same on pictures of the finished head (RENDERS/NAME/00, 01, 04), and the head goes by the difference
    .venv/bin/python -I tools/likeness.py take FILE ... [0.5]  the outcome of closer -> content/likeness.npz. newhead.py, new pictures, and again: three rounds were enough

The pictures are only measured: nothing of them goes into the game, and they do not belong in the repository. The numbers are in assets/.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import newhead as N
from people import HERE, unit

LINKS = os.path.join(HERE, "content/facelinks.npz")
OUT = os.path.join(HERE, "content/likeness.npz")
SEEN = N.triangles(N.QUADS[np.isin(N.STUFF, ["M_Face", "M_BackHead", "M_ScleraLeft", "M_ScleraRight"])][:, :, 0])
OVAL = [10, 338, 297, 332, 284, 251, 389, 356, 454, 323, 361, 288, 397, 365, 379, 378, 400, 377, 152, 148, 176, 149, 150, 136, 172, 58, 132, 93, 234, 127, 162, 21, 54, 103, 67, 109]
BROW = [70, 63, 105, 66, 107, 55, 65, 52, 53, 46, 300, 293, 334, 296, 336, 285, 295, 282, 283, 276]
MOVES = ["jawOpen", "mouthSmile", "mouthPress", "mouthPucker", "mouthStretch", "mouthFrown", "mouthUpperUp", "mouthLowerDown", "browDown", "browInnerUp", "eyeBlink", "eyeSquint", "eyeWide", "cheekSquint", "noseSneer"]


def heads():
    """The heads to draw: the mean and some made up ones, each from seven sides."""
    rng = np.random.default_rng(11)
    for i in range(4):
        w = rng.normal(size=len(N.SCANS)) * (0 if i == 0 else 0.8)
        v = N.MEAN + np.tensordot(w, N.SCANS, 1)
        for turn in (-0.6, -0.35, -0.15, 0.0, 0.15, 0.35, 0.6):
            yield i, v, turn


SIZE, TALL = 640, 0.30


def draw(folder):
    from PIL import Image
    colour = np.ones(len(N.MEAN))
    for marks, wide, dark in ((N.MARKS[17:27], 0.0045, 0.4), (N.MARKS[48:68], 0.0035, 0.7)):
        d = np.linalg.norm(N.MEAN[:, None] - N.MEAN[marks][None], axis=2).min(1)
        colour[d < wide] = dark
    for b in N.BALLS:
        front = N.MEAN[b] - [N.MEAN[b][:, 0].mean(), N.MEAN[b][:, 1].mean(), 0]
        colour[b] = 1.5
        colour[b[np.hypot(front[:, 0], front[:, 1]) < 0.0062]] = 0.25
    os.makedirs(os.path.join(folder, "k"), exist_ok=True)
    for n, (i, v, turn) in enumerate(heads()):
        a = N.drawing(v, SEEN, turn, SIZE, TALL, v[np.concatenate(N.BALLS)].mean(0) - [0, 0.02, 0.06], colour)
        Image.fromarray(np.repeat(a[..., None], 3, 2)).save(os.path.join(folder, "k", "%02d" % n), "PNG")


def link(folder):
    points = np.load(os.path.join(folder, "points.npz"))
    found = [[] for _ in range(478)]
    for n, (i, v, turn) in enumerate(heads()):
        if "k_%02d" % n not in points:
            continue
        p = points["k_%02d" % n]
        middle = v[np.concatenate(N.BALLS)].mean(0) - [0, 0.02, 0.06]
        c, s = np.cos(turn), np.sin(turn)
        q = (v - middle) @ np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
        n_ = N.normals(q, SEEN)
        x, y = q[:, 0] * SIZE / TALL + SIZE / 2, SIZE * 0.45 - q[:, 1] * SIZE / TALL
        X, Y, Z = x[SEEN], y[SEEN], q[SEEN][:, :, 2]
        det = (Y[:, 1] - Y[:, 2]) * (X[:, 0] - X[:, 2]) + (X[:, 2] - X[:, 1]) * (Y[:, 0] - Y[:, 2])
        ok = det < -1e-9
        for m in range(478):
            a = ((Y[ok, 1] - Y[ok, 2]) * (p[m, 0] - X[ok, 2]) + (X[ok, 2] - X[ok, 1]) * (p[m, 1] - Y[ok, 2])) / det[ok]
            b = ((Y[ok, 2] - Y[ok, 0]) * (p[m, 0] - X[ok, 2]) + (X[ok, 0] - X[ok, 2]) * (p[m, 1] - Y[ok, 2])) / det[ok]
            on = np.nonzero((a >= 0) & (b >= 0) & (a + b <= 1))[0]
            if not len(on):
                continue
            z = a[on] * Z[ok][on, 0] + b[on] * Z[ok][on, 1] + (1 - a[on] - b[on]) * Z[ok][on, 2]
            k = on[z.argmax()]
            t = SEEN[ok][k]
            bary = np.array([a[k], b[k], 1 - a[k] - b[k]])
            faces = float(unit((n_[t] * bary[:, None]).sum(0)[None])[0, 2])
            if faces > 0.3:
                found[m].append((t, bary, bary @ N.MEAN[t], faces))
    T, B, spread = np.zeros((478, 3), int), np.zeros((478, 3)), np.full(478, 9.0)
    for m, l in enumerate(found):
        if len(l) < 4:
            continue
        at = np.array([x[2] for x in l])
        best = np.linalg.norm(at - np.median(at, 0), axis=1)
        T[m], B[m], spread[m] = l[best.argmin()][0], l[best.argmin()][1], np.median(best) * 1000
    np.savez(LINKS, t=T, b=B, spread=spread)
    print("%d drawings; points without a place %d; they differ by %.1f mm (middle), %.1f mm (worst tenth)" % (len(points.files), (spread > 8).sum(), np.median(spread), np.percentile(spread[spread < 8], 90)))


def turned(r):
    a = np.linalg.norm(r)
    if a < 1e-9:
        return np.eye(3)
    x, y, z = r / a
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def learn(folder):
    """The finder means places a little beside those of the drawings: its points on pictures of heads whose shape is known say how far."""
    import hair
    import people
    from scipy.optimize import least_squares
    l = dict(np.load(LINKS))
    T, B = l["t"], l["b"]
    points = np.load(os.path.join(folder, "points.npz"))
    use = l["spread"] < 8
    twin = np.array([np.linalg.norm((N.MEAN[T] * B[..., None]).sum(1) - q, axis=1).argmin() for q in (N.MEAN[T] * B[..., None]).sum(1) * [-1, 1, 1]])
    shots, now = [], {}
    middle_ = N.MEAN[np.concatenate(N.BALLS)].mean(0) - [0, 0.02, 0.03]
    for name in sorted({k[:-3] for k in points.files}):
        g = people.File(os.path.join(N.OUT, "faces", name + ".glb"))
        k, names, ball, middle, joints, pos = N.old_head(g, name)
        q = hair.part(g, k)
        v, now["now_" + name] = N.human(name, (q["v"].astype(float), unit(q["n"].astype(float))), middle)
        v = v - middle + [0, 0.02, 0.03]
        n = N.normals(v, SEEN)
        for i in ("00", "01", "04"):
            if name + "_" + i in points:
                shots.append(((v[T] * B[..., None]).sum(1), unit((n[T] * B[..., None]).sum(1)), points[name + "_" + i][:, :2] * [1, -1]))
    off = np.zeros((478, 3))
    for step in range(4):
        A, b, left = np.zeros((478, 3, 3)) + np.eye(3) * (1 / 0.004) ** 2, np.zeros((478, 3)), []
        for v, n, p in shots:
            size = np.ptp(p[:, 1]) / np.ptp(v[use, 1])
            p = p / size

            def place(c):
                q = (v + off) @ turned(c[:3]).T
                return q[:, :2] / (1 - q[:, 2:] / (np.exp(c[6]) * 0.9)) * np.exp(c[5]) + c[3:5]
            much = use
            miss = lambda c: np.r_[((lambda d: d / np.sqrt(1 + (d / 1.5) ** 2) ** 0.5)((place(c) - p) * (much / 0.003)[:, None])).ravel(), (c[6] - 0.9) / 0.6]
            c = least_squares(miss, np.r_[0, 0, 0, p[use].mean(0), 0, 0.9], max_nfev=30).x
            R = turned(c[:3])
            seen = (n @ R.T)[:, 2] > 0.05
            d = (p - place(c)) / np.exp(c[5]) + (off @ R.T)[:, :2]
            left.append(np.median(np.linalg.norm(p - place(c), axis=1)[use & seen]) * 1000)
            sure = (seen * use / 0.0015 ** 2)[:, None]
            A += np.einsum("ka,kb->ab", R[:2], R[:2]) * sure[..., None]
            b += (d @ R[:2]) * sure
        off = np.linalg.solve(A, b[..., None])[..., 0]
        off = (off + off[twin] * [-1, 1, 1]) / 2
        at = ((N.MEAN[T] - middle_) * B[..., None]).sum(1)[use]                # what a camera elsewhere would do as well is no fault of the finder
        x, y, z = at.T
        o, i = np.zeros(len(at)), np.ones(len(at))
        same = np.stack([np.r_[x, y, z], np.r_[o, z, -y], np.r_[i, o, o], np.r_[o, i, o], np.r_[o, o, i], np.r_[x * z, y * z, z * z] * 10], 1)
        off[use] -= (same @ np.linalg.lstsq(same, off[use].T.ravel(), rcond=None)[0]).reshape(3, -1).T
        print("%d pictures: %.2f mm from the points; the finder is %.1f mm off (middle), %.1f mm (worst tenth)" % (len(shots), np.mean(left), np.median(np.linalg.norm(off[use], axis=1)) * 1000, np.percentile(np.linalg.norm(off[use], axis=1), 90) * 1000))
    np.savez(LINKS, **{**l, **now, "off": off})


def fit(folder, names):
    from scipy.optimize import least_squares
    l = np.load(LINKS)
    T, B, spread = l["t"], l["b"], l["spread"]
    points = np.load(os.path.join(folder, "points.npz"))
    use = spread < 8
    use[BROW] = False
    middle = N.MEAN[np.concatenate(N.BALLS)].mean(0) - [0, 0.02, 0.03]
    base = ((N.MEAN[T] - middle) * B[..., None]).sum(1)[use] + l["off"][use]
    apart = N.SCANS[:, N.BALLS[0], 0].mean(1) - N.SCANS[:, N.BALLS[1], 0].mean(1), N.MEAN[N.BALLS[0], 0].mean() - N.MEAN[N.BALLS[1], 0].mean()
    who = np.einsum("smkc,mk->smc", N.SCANS[:, T[use]], B[use])
    does = np.stack([np.einsum("mkc,mk->mc", N.expression(**{m: 1.0})[T[use]], B[use]) for m in MOVES])
    weight = 1 / (float(os.environ.get("SURE", 0.0034)) * np.maximum(spread[use] / 1.5, 1))
    number = np.nonzero(use)[0]
    weight[np.isin(number, OVAL)] *= 0.6
    weight[np.isin(number, [10, 338, 297, 332, 284, 251, 21, 54, 103, 67, 109, 162, 389, 151, 108, 69, 104, 68, 337, 299, 333, 298, 71, 301, 9, 8])] *= 0.25
    weight[number >= 468] *= 1.6
    kept = {}
    n, k = len(who), len(MOVES)
    for name, which in names:
        eyes = N.shape.WANT[name]["pupils"] / 1000
        P = [points["%s_%s" % (name, i)][use, :2] * [1, -1] for i in which]

        def place(w, c):
            v = base + np.tensordot(w, who, 1) + np.tensordot(c[7:], does, 1)
            q = v @ turned(c[:3]).T
            far = np.exp(c[6]) * 0.9                       # how far the camera stood (m)
            return q[:, :2] / (1 - q[:, 2:] / far) * np.exp(c[5]) + c[3:5]

        def cameras(p):
            size = np.ptp(p[:, 1]) / np.ptp(base[:, 1])
            return np.r_[0, 0, 0, p.mean(0) / size, 0, 0.6, np.zeros(k)], size
        starts, sizes = zip(*[cameras(p) for p in P])
        P = [p / s for p, s in zip(P, sizes)]               # about metres now

        def miss(x, w=None, one=None):
            w = x[:n] if w is None else w
            r = [w, [(apart[0] @ w + apart[1] - eyes) / 0.0003]] if one is None else []      # a picture does not say how large a head is
            cs = x[n:].reshape(-1, 7 + k) if one is None else x.reshape(-1, 7 + k)
            for c, p in zip(cs, P if one is None else [P[one]]):
                d = (place(w, c) - p) / np.exp(c[5]) * weight[:, None]
                r += [(d / np.sqrt(1 + (d / 1.5) ** 2) ** 0.5).ravel(), c[7:] / 0.35, np.minimum(c[7:], 0) / 0.05, [(c[6] - 0.6) / 0.6]]
            return np.concatenate(r)
        cs = [least_squares(miss, c, args=(np.zeros(n), i), max_nfev=40).x for i, c in enumerate(starts)]
        x = least_squares(miss, np.r_[np.zeros(n), np.concatenate(cs)], max_nfev=25, x_scale="jac").x
        w, cs = x[:n], x[n:].reshape(-1, 7 + k)
        off = [np.linalg.norm(place(w, c) - p, axis=1) / np.exp(c[5]) * 1000 for c, p in zip(cs, P)]
        zero = [np.linalg.norm(place(np.zeros(n), least_squares(miss, c, args=(np.zeros(n), i), max_nfev=30).x) - p, axis=1) * 1000 for i, (c, p) in enumerate(zip(cs, P))]
        print("%-8s %2d pictures: %.2f mm from the points (the mean head %.2f); largest share %.1f, together %.1f; each %s" % (
            name, len(P), np.mean([np.median(o) for o in off]), np.mean([np.median(o) for o in zero]), np.abs(w).max(), np.linalg.norm(w), " ".join("%s:%.1f" % (i, np.median(o)) for i, o in zip(which, off))), flush=True)
        kept[name] = w
        # what the face does at rest: the middle of what it does in the pictures; and how the brows lie against those of the finished heads
        kept["rest_" + name] = np.median(cs[:, 7:], 0)
        v = N.MEAN + np.tensordot(w, N.SCANS, 1) - middle
        d = []
        for c, p, i in zip(cs, P, which):
            q = points["%s_%s" % (name, i)][BROW, :2] * [1, -1] / sizes[list(which).index(i)]
            b = ((v + N.expression(**{m: x for m, x in zip(MOVES, c[7:])}))[T[BROW]] * B[BROW][..., None]).sum(1) + l["off"][BROW]
            R = turned(c[:3])
            z = b @ R.T
            now = z[:, :2] / (1 - z[:, 2:] / (np.exp(c[6]) * 0.9)) * np.exp(c[5]) + c[3:5]
            d.append((q - now) / np.exp(c[5]) @ R[:2, :2] * 1000)
        d = np.median(d, 0)
        kept["brow_" + name] = d
        print("   at rest: " + " ".join("%s %.2f" % (m, x) for m, x in zip(MOVES, kept["rest_" + name]) if abs(x) > 0.04))
        print("   brows higher by (mm), from the nose outwards, lower edge / upper edge: " + " / ".join(" ".join("%.1f" % (d[[BROW.index(k), BROW.index(m)], 1].mean()) for k, m in e) for e in (((55, 285), (65, 295), (52, 282), (53, 283), (46, 276)), ((107, 336), (66, 296), (105, 334), (63, 293), (70, 300)))), flush=True)
    np.savez(os.environ.get("LIKENESS", OUT), **{k: v for k, v in kept.items()})


def calm(x):
    """Of what the faces did in the pictures only what a face does when it does nothing."""
    x = dict(zip(MOVES, x))
    mouth = x["mouthSmile"] - x["mouthFrown"]
    keep = dict(browDown=min(x["browDown"], 0.45), eyeSquint=min(x["eyeSquint"], 0.3), cheekSquint=min(x["cheekSquint"], 0.12), mouthPress=min(x["mouthPress"], 0.05), mouthSmile=min(mouth, 0.15), mouthFrown=min(-mouth, 0.2))
    return np.array([max(keep.get(m, 0), 0) for m in MOVES])


def closer(folder, renders, names):
    """One round of the loop: what the finder sees on pictures of a person and on close pictures of their head as it is now (people.gd), whose shape is known.
    The head goes by the difference, which neither the faults of the finder nor its liking for the usual face can flatten for long."""
    import hair
    import people
    from scipy.optimize import least_squares
    l = np.load(LINKS)
    T, B = l["t"], l["b"]
    use = l["spread"] < 8
    twin = np.array([np.linalg.norm((N.MEAN[T] * B[..., None]).sum(1) - q, axis=1).argmin() for q in (N.MEAN[T] * B[..., None]).sum(1) * [-1, 1, 1]])
    photos, mine = np.load(os.path.join(folder, "points.npz")), np.load(os.path.join(renders, "points.npz"))
    k, n_ = len(MOVES), len(N.SCANS)
    full = np.stack([N.expression(**{m: 1.0}) for m in MOVES])
    does = np.einsum("smkc,mk->smc", full[:, T], B)
    who = np.einsum("smkc,mk->smc", N.SCANS[:, T] - N.SCANS[:, np.concatenate(N.BALLS)].mean(1)[:, None, None], B)
    apart = N.SCANS[:, N.BALLS[0], 0].mean(1) - N.SCANS[:, N.BALLS[1], 0].mean(1)
    weak = np.ones(478)
    weak[OVAL] = 0.6
    weak[[10, 338, 297, 332, 284, 251, 21, 54, 103, 67, 109, 162, 389, 151, 108, 69, 104, 68, 337, 299, 333, 298, 71, 301, 9, 8]] = 0.3
    weak[468:] = 1.6
    weak[BROW] = 0
    weight = weak * use / (float(os.environ.get("SURE", 0.0016)) * np.maximum(l["spread"] / 1.5, 1))
    out = {}
    for name, which in names:
        g = people.File(os.path.join(N.OUT, "faces", name + ".glb"))
        j, titles, ball, middle, joints, pos = N.old_head(g, name)
        q = hair.part(g, j)
        v, w0 = N.human(name, (q["v"].astype(float), unit(q["n"].astype(float))), middle)
        v = v - middle + [0, 0.02, 0.03]
        n = N.normals(v, SEEN)
        at, na = (v[T] * B[..., None]).sum(1), unit((n[T] * B[..., None]).sum(1))
        rest = N.LIKE["rest_" + name] if name in N.LIKE else np.array([N.MORE[name].get("rest", {}).get(m, 0) for m in MOVES])
        brow = N.LIKE["brow_" + name] if name in N.LIKE else np.zeros((20, 2))

        def place(c, x):
            z = x @ turned(c[:3]).T
            return z[:, :2] / (1 - z[:, 2:] / (np.exp(c[6]) * 0.9)) * np.exp(c[5]) + c[3:5]
        bent = lambda d: d / np.sqrt(1 + (d / 1.5) ** 2) ** 0.5
        # where the finder puts its points on this very head
        off = l["off"].copy()
        A_, b_ = N.matrix(N.rows(name))                    # and the measures of shape.py, for what the finder has no points on
        shots = [mine["%s_%s" % (name, i)][:, :2] * [1, -1] for i in ("00", "01", "04") if "%s_%s" % (name, i) in mine]
        for step in range(3):
            A, b = np.zeros((478, 3, 3)) + np.eye(3) / 0.004 ** 2, l["off"] / 0.004 ** 2
            for p in shots:
                p = p / (np.ptp(p[:, 1]) / np.ptp(at[use, 1]))
                c = least_squares(lambda c: np.r_[bent((place(c, at + off) - p) * (use * weak / 0.003)[:, None]).ravel(), (c[6] - 0.9) / 0.6], np.r_[0, 0, 0, p.mean(0), 0, 0.9], max_nfev=30).x
                R = turned(c[:3])
                sure = (((na @ R.T)[:, 2] > 0.05) * use / 0.0012 ** 2)[:, None]
                A += np.einsum("ka,kb->ab", R[:2], R[:2]) * sure[..., None]
                b = b + (((p - place(c, at + off)) / np.exp(c[5]) + (off @ R.T)[:, :2]) @ R[:2]) * sure
            off = np.linalg.solve(A, b[..., None])[..., 0]
            off = (off + off[twin] * [-1, 1, 1]) / 2
        base = at + off
        P = [photos["%s_%s" % (name, i)][:, :2] * [1, -1] for i in which]
        P = [p / (np.ptp(p[:, 1]) / np.ptp(at[use, 1])) for p in P]
        head = lambda dw, c: base + np.tensordot(dw, who, 1) + np.tensordot(c[7:], does, 1)

        def miss(x, one=None):
            dw = x[:n_] if one is None else np.zeros(n_)
            cs = (x[n_:] if one is None else x).reshape(-1, 7 + k)
            r = [dw * 0.6, (w0 + dw) * 0.6, (A_ @ (w0 + dw) - b_) * 2.0] if one is None else []
            for c, p in zip(cs, P if one is None else [P[one]]):
                r += [bent((place(c, head(dw, c)) - p) / np.exp(c[5]) * weight[:, None]).ravel(), c[7:] / 0.3, np.minimum(c[7:] + rest, 0) / 0.05, [(c[6] - 0.6) / 0.6]]
            return np.concatenate(r)
        cs = [least_squares(miss, np.r_[0, 0, 0, p.mean(0), 0, 0.6, np.zeros(k)], args=(i,), max_nfev=30).x for i, p in enumerate(P)]
        gap = lambda dw, cs: np.mean([np.median(np.linalg.norm(place(c, head(dw, c)) - p, axis=1)[weight > 0]) for c, p in zip(cs, P)]) * 1000
        before = gap(np.zeros(n_), cs)
        x = least_squares(miss, np.r_[np.zeros(n_), np.concatenate(cs)], max_nfev=15, x_scale="jac").x
        dw, cs = x[:n_], x[n_:].reshape(-1, 7 + k)
        moved = np.linalg.norm(np.tensordot(dw, N.SCANS, 1)[:N.FACE_END][N.MEAN[:N.FACE_END, 2] > 0.06], axis=1)
        more = np.median(cs[:, 7:], 0)
        d = []
        for c, p in zip(cs, P):
            R = turned(c[:3])
            d.append((p - place(c, head(dw, c)))[BROW] / np.exp(c[5]) @ R[:2, :2] * 1000)
        d = np.median(d, 0)
        out[name], out["rest_" + name], out["brow_" + name] = w0 + dw, calm(rest + more), brow + d
        print("%-8s from the pictures %.2f mm, then %.2f; the face goes %.1f mm (middle), %.1f (most); together %.1f, largest %.1f; brows %.1f mm; %s" % (
            name, before, gap(dw, cs), np.median(moved) * 1000, np.percentile(moved, 98) * 1000, np.linalg.norm(w0 + dw), np.abs(w0 + dw).max(), d[:, 1].mean(), " ".join("%s %+.2f" % (m, y) for m, y in zip(MOVES, more) if abs(y) > 0.05)), flush=True)
    np.savez(os.environ["LIKENESS"], **out)


def join(files):
    """All people together. What the pictures say of every one of them alike is still the finder's fault: only how each differs from the others counts, and a
    little of what the head had before, which came from the sculptor of 2005."""
    l, all_ = np.load(LINKS), {}
    for f in files:
        all_.update(dict(np.load(f)))
    names = [k for k in all_ if "_" not in k]
    mean, group = np.mean([all_[k] for k in names], 0), np.mean([l["now_" + k] for k in names], 0)
    out = {k: x for k, x in all_.items() if k.startswith("brow_")}
    for k in names:
        out[k] = group + 1.15 * (all_[k] - mean) + 0.4 * (l["now_" + k] - group)
        r = dict(zip(MOVES, all_["rest_" + k]))
        mouth = r["mouthSmile"] - r["mouthFrown"]
        rest = dict(browDown=1.4 * r["browDown"], eyeSquint=1.6 * r["eyeSquint"], eyeBlink=r["eyeBlink"], mouthPress=r["mouthPress"], mouthSmile=max(mouth, 0), mouthFrown=max(-mouth, 0))
        out["rest_" + k] = np.array([max(rest.get(m, 0), 0) for m in MOVES])
        print(k, "together %.1f;" % np.linalg.norm(out[k]), " ".join("%s %.2f" % (m, x) for m, x in zip(MOVES, out["rest_" + k]) if x > 0.02))
    np.savez(OUT, **out)


if __name__ == "__main__":
    if sys.argv[1] == "draw":
        draw(sys.argv[2])
    elif sys.argv[1] == "link":
        link(sys.argv[2])
    elif sys.argv[1] == "learn":
        learn(sys.argv[2])
    elif sys.argv[1] == "closer":
        closer(sys.argv[2], sys.argv[3], [(a.split("=")[0], a.split("=")[1].split(",")) for a in sys.argv[4:]])
    elif sys.argv[1] == "take":                            # FILE ... [HALF]: the outcome of closer; how much of the step to go
        files, much = [a for a in sys.argv[2:] if a.endswith(".npz")], float(([a for a in sys.argv[2:] if not a.endswith(".npz")] or [1])[0])
        out = dict(np.load(OUT)) if os.path.exists(OUT) else {}
        for f in files:
            for k, x in np.load(f).items():
                out[k] = out[k] + much * (x - out[k]) if k in out else x
        np.savez(OUT, **out)
    elif sys.argv[1] == "join":
        join(sys.argv[2:])
    else:
        fit(sys.argv[2], [(a.split("=")[0], a.split("=")[1].split(",")) for a in sys.argv[3:]])
