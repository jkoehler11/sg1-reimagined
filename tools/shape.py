"""Gives a head the proportions of a person: called by faces.py before it paints.

The original's heads are narrow at the eyes, wide at the jaw, and look out of slits six millimetres high. WANT says in millimetres how each one should
be: what surveys give for men and women, bent towards how that character looks in the series. One smooth movement of space takes everything on the
head along: skin, hair, cap, glasses, and the bones that move the face. Eyeballs are made anew, round and with a cornea.
"""
import json
import os

import numpy as np

import hair

# under: how wide the jaw is 90 below the eyes; ears: from one to the other; open: between the lids
# pupils: apart; slit: width of an eye; up, low: from the pupil to its lids; cheek, jaw, neck: widths; nosew, mouthw; nose, mouth, chin: below the eyes
WANT = {
    "oneill": dict(pupils=63, slit=30.5, up=3.5, low=-4.7, cheek=140, jaw=118, square=1.02, neck=113, nosew=36, mouthw=54, nose=43, mouth=67, chin=114, nosez=48, smile=0.0),
    "carter": dict(pupils=63.5, slit=31.5, up=4.2, low=-4.9, cheek=133, jaw=109, neck=98, nosew=32, mouthw=51.5, nose=40, mouth=62.5, chin=106, nosez=46, smile=1.3),
    "jackson": dict(pupils=63, slit=30.5, up=4.0, low=-4.9, cheek=138, jaw=119, square=1.13, neck=112, nosew=34, mouthw=52, nose=41, mouth=65, chin=113, nosez=48, smile=0.3),
    "tealc": dict(pupils=66, slit=32, up=3.4, low=-4.8, cheek=146, jaw=125, neck=120, nosew=43, mouthw=57, nose=41, mouth=66, chin=113, nosez=45, smile=-0.2),
    "grey": dict(pupils=64, slit=30.5, up=4.2, low=-4.8, cheek=141, jaw=120, neck=112, nosew=36, mouthw=52, nose=43, mouth=67, chin=115, nosez=48),
    "soldier": dict(pupils=62.5, slit=30, up=4.1, low=-4.7, cheek=141, jaw=119, neck=108, nosew=34, mouthw=52, nose=42, mouth=65, chin=114, nosez=47),
    "hammond": dict(pupils=63, slit=29.5, up=3.7, low=-4.7, cheek=147, jaw=130, neck=122, nosew=37, mouthw=53, nose=42, mouth=67, chin=114, nosez=46, calm=(34, 0.8)),
    "doctor": dict(pupils=62.5, slit=30.5, up=4.7, low=-4.9, cheek=134, jaw=108, neck=98, mouthw=50, nose=41, mouth=63, chin=106, nosez=45, smile=0.8),
    "walter": dict(pupils=62.5, slit=30, up=3.9, low=-4.9, cheek=140, jaw=121, nosew=35, mouthw=52, nose=42, mouth=65, chin=111, nosez=47, calm=(44, 1.0)),
    "engineer": dict(pupils=62.5, slit=30, up=4.1, low=-4.9, cheek=140, jaw=115, nosew=35, nose=42, chin=112, nosez=47, calm=(30, 0.5)),
    "siler": dict(pupils=63, slit=29.5, up=3.7, low=-4.6, cheek=137, jaw=116, neck=114, nosew=35, mouthw=54, nose=45, mouth=70, chin=119, nosez=49),      # Sergeant Siler: a long, lean face
    "shifu": dict(pupils=59, slit=30, up=4.9, low=-5.0, cheek=130, jaw=106, neck=90, nosew=31, mouthw=45, nose=37, mouth=58, chin=98, nosez=42, smile=0.4),      # a boy of twelve
    "selmak": dict(pupils=63, slit=29.5, up=3.6, low=-4.6, cheek=139, jaw=119, neck=114, nosew=39, mouthw=54, nose=45, mouth=69, chin=117, nosez=50),      # Jacob Carter, who carries the Tok'ra Selmak
    "jaffa": dict(up=5.0, low=-5.8, mouthw=56, jaw=122),
}
# what was read off pictures of the people themselves (likeness.py; ours are in assets/, tools/build.py puts them there): {"oneill": {"jaw": 118}, ...}
MEASURES = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "content/measures.json")
if os.path.exists(MEASURES) and "NO_LIKENESS" not in os.environ:
    with open(MEASURES) as f:
        for who, more in json.load(f).items():
            WANT[who].update(more)


def soft(a, low, high):
    a = np.clip((a - low) / (high - low), 0, 1)
    return a * a * (3 - 2 * a)


def bell(x, wide):
    return np.exp(-(x / wide) ** 2)


def smooth_line(x, xs, ys):
    """A curve through the points without a kink and without a wave (Fritsch and Carlson)."""
    xs, ys = np.array(xs, float), np.array(ys, float)
    order = np.argsort(xs)
    xs, ys = xs[order], ys[order]
    h, s = np.diff(xs), np.diff(ys) / np.diff(xs)
    m = np.r_[s[0], np.where(s[:-1] * s[1:] > 0, 2 * s[:-1] * s[1:] / np.where(s[:-1] + s[1:] == 0, 1, s[:-1] + s[1:]), 0), s[-1]]
    i = np.clip(np.searchsorted(xs, x) - 1, 0, len(h) - 1)
    t = np.clip((x - xs[i]) / h[i], 0, 1)
    return (2 * t ** 3 - 3 * t ** 2 + 1) * ys[i] + (t ** 3 - 2 * t ** 2 + t) * h[i] * m[i] + (3 * t ** 2 - 2 * t ** 3) * ys[i + 1] + (t ** 3 - t ** 2) * h[i] * m[i + 1]


def settle(h, q, many_=16, w_=0.0):
    """The original's faces are lopsided and creased beside the mouth. Both halves become alike, and the creases are smoothed out; faces.py puts in finer ones."""
    v, f = q["v"].copy(), q["f"]
    n = 340                                                # half a millimetre to a dot, seen from before
    def dots(p):
        return (p[:, 0] - h.x) * 2000 + n / 2, (h.eye[1] - 0.03 - p[:, 1]) * 2000 + n / 2
    far = np.full((n, n), -1.0)
    X, Y = dots(v)
    for a, b, c in f[(v[f][:, :, 2] > h.eye[2] - 0.075).all(1)]:
        x, y = X[[a, b, c]], Y[[a, b, c]]
        x0, x1, y0, y1 = int(max(np.ceil(x.min()), 0)), int(min(x.max() + 1, n)), int(max(np.ceil(y.min()), 0)), int(min(y.max() + 1, n))
        det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if x1 <= x0 or y1 <= y0 or abs(det) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        u = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / det
        w = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / det
        z = np.where((u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6), u * v[a, 2] + w * v[b, 2] + (1 - u - w) * v[c, 2], -1)
        far[y0:y1, x0:x1] = np.maximum(far[y0:y1, x0:x1], z)

    def at(x, y):
        x, y = np.clip(x, 0, n - 1.01), np.clip(y, 0, n - 1.01)
        i, j = x.astype(int), y.astype(int)
        s, t = x - i, y - j
        four = np.stack([far[j, i], far[j, i + 1], far[j + 1, i], far[j + 1, i + 1]])
        return np.where(four.min(0) < -0.9, np.nan, (four[0] * (1 - s) + four[1] * s) * (1 - t) + (four[2] * (1 - s) + four[3] * s) * t)
    d, _ = h.lid(v)
    here, there = at(X, Y), at(n - X, Y)
    by = np.nan_to_num((there - here) / 2)
    seen = np.abs(np.nan_to_num(here, nan=9.0) - v[:, 2]) < 0.0015
    beside = np.maximum(np.maximum(np.abs(v[:, 0] - h.x) - 0.019, v[:, 1] - h.eye[1] - 0.004), h.nose[1] - 0.0185 - v[:, 1])      # not the nose: that is only set straight
    v[:, 2] += np.clip(by, -0.005, 0.005) * seen * soft(beside, 0.0, 0.007) * soft(d, 0.003, 0.009) * soft(np.abs(q["n"][:, 2]), 0.25, 0.5)
    # the line of the mouth
    xs, line = h.line
    u = (q["v"][:, 0] - h.mouth[0]) / h.half
    odd = np.interp(u, xs, (line - line[::-1]) / 2) * np.where(np.abs(u) > 1, bell((np.abs(u) - 1) * h.half, 0.014), 1)
    v[:, 1] -= odd * bell(q["v"][:, 1] - h.lip(q["v"][:, 0]), 0.012) * soft(q["v"][:, 2] - h.eye[2], -0.035, -0.012)
    # beside it
    same = hair.welded(q["v"])
    many = same.max() + 1
    e, _ = hair.edges(f, same)
    x, y = np.abs(v[:, 0] - h.x), v[:, 1]
    lips = np.hypot(np.maximum(np.abs(v[:, 0] - h.mouth[0]) - h.half, 0), np.maximum(np.abs(y - h.lip(v[:, 0])) - 0.008, 0))
    where = soft(lips, 0.0015, 0.007) * (1 - soft(x, 0.052, 0.064)) * soft(np.maximum(x - 0.02, h.nose[1] - 0.0185 - y), 0.0, 0.006) * soft(h.nose[1] + 0.012 - y, 0, 0.012) * soft(y - h.mouth[1] + 0.05, 0, 0.012) * soft(v[:, 2] - h.eye[2], -0.05, -0.03)
    p, w = np.zeros((many, 3)), np.zeros(many)
    count = np.bincount(same, minlength=many)[:, None]
    np.add.at(p, same, v)
    p /= count
    np.maximum.at(w, same, where)
    brows = w_ * bell(v[:, 0] - h.x, 0.014) * bell(y - h.eye[1] - 0.022, 0.017) * soft(v[:, 2] - h.eye[2], -0.01, 0.0)
    np.maximum.at(w, same, brows)
    where = np.maximum(where, brows)
    for _ in range(many_):
        total, near = np.zeros((many, 3)), np.zeros(many)
        np.add.at(total, e[:, 0], p[e[:, 1]]), np.add.at(total, e[:, 1], p[e[:, 0]])
        np.add.at(near, e[:, 0], 1), np.add.at(near, e[:, 1], 1)
        p += (total / np.maximum(near, 1)[:, None] - p) * (w * 0.6)[:, None]
    return np.where((where > 0)[:, None], p[same], v)


def measure(h, v):
    """How it is now, in metres."""
    e = h.eye

    def wide(y, back, most=0.082):
        s = v[(np.abs(v[:, 1] - y) < 0.004) & (v[:, 2] > back) & (np.abs(v[:, 0] - h.x) < most), 0]
        return s.max() - s.min() if len(s) > 3 else None
    out = dict(pupils=h.apart, cheek=wide(e[1] - 0.025, e[2] - 0.075, 0.077), jaw=wide(h.mouth[1] - 0.004, e[2] - 0.09), neck=wide(e[1] - 0.135, -0.2, 0.09), mouthw=h.half * 2,
               nose=e[1] - h.nose[1] + 0.009, mouth=e[1] - h.mouth[1])
    n = v[(np.abs(v[:, 1] - h.nose[1] + 0.003) < 0.006) & (v[:, 2] > h.nose[2] - 0.024) & (np.abs(v[:, 0] - h.nose[0]) < 0.026), 0]
    out["nosew"] = n.max() - n.min()
    f = v[(np.abs(v[:, 0] - h.x) < 0.01) & (v[:, 2] > h.jaw[2] - 0.02) & (v[:, 1] < h.mouth[1] - 0.02) & (v[:, 1] > h.mouth[1] - 0.065)]
    out["chin"] = e[1] - f[f[:, 2] > f[:, 2].max() - 0.012][:, 1].min()
    d, k = h.lid(v)
    out["eyes"] = []
    for i, (c, r) in enumerate(h.eyes):
        side = 1 if i == 0 else -1
        rim = v[(np.abs(d) < 0.0018) & (k == i) & (v[:, 2] > e[2] - 0.006) & (np.abs(v[:, 1] - c[1]) < 0.0095)]
        u = (rim[:, 0] - c[0]) * side
        mid = np.abs(u) < 0.005
        above, below = rim[mid & (rim[:, 1] > c[1] + 0.0003), 1], rim[mid & (rim[:, 1] < c[1] - 0.0003), 1]
        out["eyes"].append(dict(c=c, r=r, side=side, near=u.min() if len(u) else -0.0145, far=u.max() if len(u) else 0.0145, up=above.min() - c[1] if len(above) else 0.0028, low=below.max() - c[1] if len(below) else -0.004))
    return out


def mover(h, now, want):
    """The movement of space, as a function of places (n, 3)."""
    w = {k: x / 1000 for k, x in want.items() if k not in ("calm", "lips")}
    apart = (w.get("pupils", now["pupils"]) - now["pupils"]) / 2
    ys, to = [0.3, 0.05, 0.012, -now["nose"], -now["mouth"], -now["chin"], -0.165, -0.4], [0.3, 0.05, 0.012]
    to += [-w.get("nose", now["nose"]), -w.get("mouth", now["mouth"]), -w.get("chin", now["chin"]), -0.165, -0.4]
    share = [1.0, 1.0, 1 + 0.5 * (w.get("cheek", 0) / now["cheek"] - 1) if "cheek" in w else 1.0]
    at = [0.3, 0.06, 0.0]
    for y, name in ((0.025, "cheek"), (now["mouth"] + 0.004, "jaw"), (now["chin"] - 0.008, "square"), (0.14, "neck")):
        at.append(-y)
        share.append(want["square"] if name == "square" and name in want else w[name] / now[name] if name != "square" and name in w and now[name] else share[-1])
    at.append(-0.2)
    share.append(share[-1])
    half, mouth = now["mouthw"] / 2, h.mouth
    lean = h.nose[0] - h.x

    def move(p):
        q = p.copy()
        x, y, z = p[:, 0] - h.x, p[:, 1] - h.eye[1], p[:, 2] - h.eye[2]
        front = soft(z, -0.13, -0.055)
        before = soft(z, -0.035, -0.012)
        q[:, 1] += (smooth_line(y, ys, to) - y) * front
        q[:, 0] += x * (smooth_line(y, at, share) - 1) * soft(np.abs(x), 0.012, 0.05)
        shrunk = 1 + (smooth_line(np.array([-now["mouth"]]), at, share)[0] - 1) * soft(half, 0.012, 0.05)
        # the mouth
        more = (w.get("mouthw", 2 * half) / 2 - half * shrunk)
        u = np.abs(p[:, 0] - mouth[0])
        q[:, 0] += np.sign(p[:, 0] - mouth[0]) * more * np.where(u < half, u / half, np.exp(-np.maximum(u - half, 0) / 0.017)) * bell(p[:, 1] - mouth[1], 0.016) * before
        q[:, 1] += w.get("smile", 0) * np.where(u < half, (u / half) ** 2.5, np.exp(-np.maximum(u - half, 0) / 0.012)) * bell(p[:, 1] - mouth[1], 0.012) * before
        # the nose
        if "nosez" in w:                                    # how far it stands out
            tip = h.nose[2] - h.eye[2]
            q[:, 2] += (w["nosez"] - tip) * soft(z, tip - 0.036, tip) * bell(p[:, 0] - h.nose[0], 0.02) * soft(-y, 0.0, 0.018) * soft(y + now["nose"] + 0.008, 0.0, 0.008)
        hn = now["nosew"] / 2
        more = w.get("nosew", 2 * hn) / 2 - hn
        u = np.abs(p[:, 0] - h.nose[0])
        q[:, 0] += np.sign(p[:, 0] - h.nose[0]) * more * np.where(u < hn, u / hn, np.exp(-(np.maximum(u - hn, 0) / 0.009) ** 2)) * bell(p[:, 1] - h.nose[1] + 0.002, 0.0125) * soft(z, -0.012, 0.004)
        q[:, 0] -= lean * bell(p[:, 0] - h.nose[0], 0.017) * bell(p[:, 1] - h.nose[1], 0.02) * soft(z, 0.0, 0.012)      # it stands straight
        # the eyes
        for eye in now["eyes"]:
            c, r, side = eye["c"], eye["r"], eye["side"]
            o = p - c
            d = np.linalg.norm(o, axis=1) - r
            u = o[:, 0] * side
            by = bell(np.maximum(np.abs(u) - 0.012, 0), 0.014) * bell(np.maximum(np.abs(o[:, 1]) - 0.008, 0), 0.016) * soft(o[:, 2], -0.004, 0.006)
            q[:, 0] += apart * side * by
            wider = w.get("slit", eye["far"] - eye["near"]) - (eye["far"] - eye["near"])
            t = np.interp(u, [eye["near"], eye["far"]], [-0.38, 0.62]) * np.where(u > eye["far"], bell(u - eye["far"], 0.011), np.where(u < eye["near"], bell(u - eye["near"], 0.0075), 1))
            q[:, 0] += side * wider * t * bell(o[:, 1], 0.013) * soft(o[:, 2], 0.0, 0.006)
            middle, reach = (eye["near"] + eye["far"]) / 2, (eye["far"] - eye["near"]) / 2
            open_ = np.clip(1 - np.abs((u - middle) / reach) ** 2.2, 0, 1) ** 0.8
            for name, s, fade in (("up", 1, 0.0085), ("low", -1, 0.0085)):
                if name not in w:
                    continue
                edge, more = eye[name] * s, w[name] * s - eye[name] * s
                b = o[:, 1] * s
                rim = np.maximum(edge * open_, 0.0004)
                part = np.where(b < rim, np.clip(b / rim, 0, 1), bell(np.maximum(b - rim, 0), fade))
                q[:, 1] += s * more * open_ * part * soft(o[:, 2], 0.0, 0.005) * (b > 0)
            # the lids lie on the ball, a third of a millimetre before it
            new = q - (c + [apart * side, 0, 0])
            long = np.linalg.norm(new, axis=1)
            on = (1 - soft(d, 0.0025, 0.0065)) * (d > -0.004) * soft(o[:, 2], 0.0, 0.005) * (np.abs(u) < reach + 0.004)
            q += new / np.maximum(long, 1e-6)[:, None] * ((r + np.maximum(d, 0.00035) - long) * on)[:, None]
        return q
    return move


def is_eye(title):
    return "eye" in title.lower() and "eyebrow" not in title.lower()


def headed(g, k, names, h):
    """How much each corner of a part belongs to the head."""
    a = g.doc["meshes"][0]["primitives"][k]["attributes"]
    j, w = g.read(a["JOINTS_0"]).astype(int), g.read(a["WEIGHTS_0"]).astype(float)
    w = w / np.maximum(w.sum(1), 1e-9)[:, None]
    mine = np.array([1.0 if n.startswith("bn-") or n.endswith("head") or "eye" in n else 0.9 if "neck" in n else 0.0 for n in names])
    v = g.read(a["POSITION"]).astype(float)
    return (mine[j] * w).sum(1) * soft(v[:, 1], h.eye[1] - 0.185, h.eye[1] - 0.14), v


def ball(c, r, lids, high=0.0006):
    """An eyeball: v, n, t, f, and how much light reaches it under its lids. The iris is 6.1 mm, on its picture 0.215."""
    rings, many = 34, 48
    s = np.r_[np.linspace(0, 0.0072, 16), np.linspace(0.0072, r * 1.75, rings - 15)[1:]]
    a = np.arange(many) / many * 2 * np.pi
    S, A = np.meshgrid(s, a, indexing="ij")
    bulge = high * np.clip(1 - (S / 0.0068) ** 2, 0, 1) ** 1.6
    out = np.stack([np.sin(S / r) * np.cos(A), np.sin(S / r) * np.sin(A), np.cos(S / r)], -1)
    v = (c + out * (r + bulge)[..., None]).reshape(-1, 3)
    t = np.stack([0.5 + S / 0.0061 * 0.215 * np.cos(A), 0.49 - S / 0.0061 * 0.215 * np.sin(A)], -1).reshape(-1, 2)
    i, j = np.meshgrid(np.arange(rings - 1), np.arange(many), indexing="ij")
    a0, a1, b0, b1 = i * many + j, i * many + (j + 1) % many, (i + 1) * many + j, (i + 1) * many + (j + 1) % many
    f = np.concatenate([np.stack([a0, b0, b1], -1).reshape(-1, 3), np.stack([a0, b1, a1], -1).reshape(-1, 3)])
    f = f[np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) > 1e-12]
    n = np.zeros_like(v)
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], face)
    n[:many] = [0, 0, 1]
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    up, low, near, far, side = lids
    u = (v[:, 0] - c[0]) * side
    middle, reach = (near + far) / 2, (far - near) / 2
    open_ = np.clip(1 - np.abs((u - middle) / reach) ** 2.2, 0, 1) ** 0.8
    y = v[:, 1] - c[1]
    light = 0.28 + 0.72 * soft(up * open_ - y, -0.0004, 0.0048) * (0.55 + 0.45 * soft(y - low * open_, -0.0004, 0.0024))
    return v, n, t, f, light


def reshape(g, name, h, v, prims):
    """Moves everything on the head. v: the skin as Head saw it. Returns a function that says where a place went."""
    want, d = WANT[name], g.doc
    now = measure(h, v)
    move = mover(h, now, want)
    skin = d["skins"][0]
    names = [d["nodes"][j]["name"].lower() for j in skin["joints"]]
    done = {}
    for k, p in enumerate(prims):
        a = p["attributes"]
        title = hair.what(g, k).lower()
        if is_eye(title):
            continue
        if a["POSITION"] not in done:
            much, w = headed(g, k, names, h)
            if much.max() < 0.01:
                done[a["POSITION"]] = None
            else:
                to = w + (move(w) - w) * much[:, None]
                n = g.read(a["NORMAL"]).astype(float)
                step = 2e-4                                 # how the movement turns the surface
                J = np.stack([(w + step * e + (move(w + step * e) - w - step * e) * much[:, None] - to) / step for e in np.eye(3)], -1)
                n2 = np.linalg.solve(J.transpose(0, 2, 1) + 1e-6 * np.eye(3), n[..., None])[..., 0]
                n2 /= np.maximum(np.linalg.norm(n2, axis=1), 1e-9)[:, None]
                done[a["POSITION"]] = g.add(to.astype(np.float32), "VEC3", 34962), g.add(n2.astype(np.float32), "VEC3", 34962)
        if done[a["POSITION"]]:
            a["NORMAL"] = done[a["POSITION"]][1]
            a["POSITION"] = done[a["POSITION"]][0]
    # the bones that move the face go along
    inverse = g.read(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float).copy()
    rest = np.linalg.inv(inverse)
    parent = {c: i for i, n in enumerate(d["nodes"]) for c in n.get("children", [])}
    number = {j: i for i, j in enumerate(skin["joints"])}
    face = [i for i, n in enumerate(names) if (n.startswith("bn-") and n not in ("bn-root", "bn-head")) or "eye" in n]
    to = rest.copy()
    if face:
        to[face, :3, 3] = move(rest[face, :3, 3])
        for i, n in enumerate(names):
            if n in ("bn_left_eye", "bn_right_eye", "bn-blink_l", "bn-blink_r"):
                side = 1 if rest[i, 0, 3] > h.x else -1
                to[i, :3, 3] = rest[i, :3, 3] + [side * (want.get("pupils", now["pupils"] * 1000) / 1000 - now["pupils"]) / 2, 0, 0]
        for i in face:
            j = skin["joints"][i]
            up = to[number[parent[j]]] if parent.get(j) in number else None
            if up is not None:
                d["nodes"][j]["translation"] = [float(x) for x in (np.linalg.inv(up) @ to[i])[:3, 3]]
        inverse = np.linalg.inv(to)
        skin["inverseBindMatrices"] = g.add(inverse.transpose(0, 2, 1).reshape(-1, 16).astype(np.float32), "MAT4", 0)
        del d["bufferViews"][-1]["target"]
    # new eyeballs
    eyes = [k for k in range(len(prims)) if is_eye(hair.what(g, k))]
    q = hair.part(g, eyes[0])
    parts = []
    for eye in now["eyes"]:
        side = eye["side"]
        mine = np.nonzero((q["v"][:, 0] - h.x) * side > 0)[0]
        c = eye["c"] + [side * (want.get("pupils", now["pupils"] * 1000) / 1000 - now["pupils"]) / 2, 0, 0]
        wider = (want.get("slit", (eye["far"] - eye["near"]) * 1000) / 1000 - eye["far"] + eye["near"])
        lids = want.get("up", eye["up"] * 1000) / 1000, want.get("low", eye["low"] * 1000) / 1000, eye["near"] - 0.38 * wider, eye["far"] + 0.62 * wider, side
        parts.append(ball(c, eye["r"], lids) + (q["j"][mine[0]], q["w"][mine[0]]))
    base, out = 0, dict(v=[], n=[], t=[], f=[], c=[], j=[], w=[])
    for v_, n_, t_, f_, light, j_, w_ in parts:
        out["v"].append(v_), out["n"].append(n_), out["t"].append(t_), out["f"].append(f_ + base), out["c"].append(np.repeat(light[:, None], 4, 1) * [1, 1, 1, 0] + [0, 0, 0, 1])
        out["j"].append(np.repeat(j_[None], len(v_), 0)), out["w"].append(np.repeat(w_[None], len(v_), 0))
        base += len(v_)
    centres = [(eye["c"] + [eye["side"] * (want.get("pupils", now["pupils"] * 1000) / 1000 - now["pupils"]) / 2, 0, 0], eye["r"]) for eye in now["eyes"]]
    return {k: np.concatenate(x) for k, x in out.items()}, eyes, centres
