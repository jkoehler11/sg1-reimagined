#!/usr/bin/env python3
"""New heads, from scans of real people: lips, lids, teeth, a tongue and a jaw that opens.

    .venv/bin/python tools/scanhead.py            once: reads engine/facekit (ICT FaceKit, USC Institute for Creative Technologies, MIT licence)
    .venv/bin/python tools/newhead.py [NAME ...]  after faces.py

What 100 scans differ by (content/facekit.npz) is mixed until the head has the proportions that shape.py wants for that person and follows the head that
the original had; it stays a human face, since no share may go far from what is usual. The head becomes a mesh of its own in content/people/NAME.glb, with one
blend shape for each of the 19 faces of the original's lip-sync files (tools/export_faces.py), so that the lines which were recorded move a real mouth.
"""
import json
import os
import shutil
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hair
import people
import shape
from faces import FACE, OUT, nearest
from people import HERE, unit
from shape import bell, soft

KIT = np.load(os.path.join(HERE, "content/facekit.npz"))
MEAN, UV, QUADS, STUFF = KIT["v"] / 100, KIT["t"], KIT["f"], KIT["mats"]
SCANS, DOES = KIT["who"] / 100, KIT["does"] / 100
DOES_NAME = {str(n): i for i, n in enumerate(KIT["names"])}
MARKS = [1225, 1888, 1052, 367, 1719, 1722, 2199, 1447, 966, 3661, 4390, 3927, 3924, 2608, 3272, 4088, 3443, 268, 493, 1914, 2044, 1401, 3615, 4240, 4114, 2734, 2509, 978, 4527, 4942,
         4857, 1140, 2075, 1147, 4269, 3360, 1507, 1542, 1537, 1528, 1518, 1511, 3742, 3751, 3756, 3721, 3725, 3732, 5708, 5695, 2081, 0, 4275, 6200, 6213, 6346, 6461, 5518, 5957, 5841, 5702,
         5711, 5533, 6216, 6207, 6470, 5517, 59]          # the 68 points of Multi-PIE
FACE_END, SKIN_END = 9409, 14062                          # corners up to here are the face; the head with its sockets


def of(name):
    return np.unique(QUADS[STUFF == name][:, :, 0])


BALLS = [of("M_ScleraLeft"), of("M_ScleraRight")]
FRONT = 0.0122                                            # from the middle of the corners of the kit's eyeballs to their front; the ball itself is 15.4 mm round a place 5.3 mm behind


def triangles(quads):
    f = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
    return f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]


SKIN = triangles(QUADS[np.isin(STUFF, ["M_Face", "M_BackHead"])][:, :, 0])


def normals(v, f):
    n = np.zeros_like(v)
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], c)
    return unit(n)


def expression(**much):
    """name=share; a name without _L or _R that has two sides moves both."""
    out = np.zeros_like(MEAN)
    for n, w in much.items():
        for k in ([n] if n in DOES_NAME else [n + "_L", n + "_R"]):
            out = out + DOES[DOES_NAME[k]] * w
    return out


# what the numbers of shape.py do not say: lips above and below their line (mm), how wide the wings of the nose, and what the face does at rest
MORE = {
    "oneill": dict(lips=(6.0, 8.2), rest=dict(browDown=0.18, eyeSquint=0.25, mouthPress=0.1)),
    "carter": dict(lips=(8.8, 11.6), rest=dict(mouthSmile=0.05)),
    "jackson": dict(lips=(7.2, 9.4), rest=dict(browDown=0.06)),
    "tealc": dict(lips=(10.5, 12.5), rest=dict(browDown=0.15, eyeSquint=0.12)),
    "grey": dict(lips=(7.0, 9.4)),
    "soldier": dict(lips=(7.2, 9.4)),
    "hammond": dict(lips=(5.6, 7.6), rest=dict(browDown=0.1)),
    "doctor": dict(lips=(8.0, 10.2), rest=dict(mouthSmile=0.08)),
    "walter": dict(lips=(6.0, 8.2)),
    "engineer": dict(lips=(7.0, 9.2)),
    "siler": dict(lips=(4.8, 7.2), rest=dict(browDown=0.16)),
    "jaffa": dict(lips=(9.5, 11.5), rest=dict(browDown=0.2)),
    "shifu": dict(lips=(7.4, 9.0), rest=dict(mouthSmile=0.06)),
    "selmak": dict(lips=(5.6, 8.4), rest=dict(browDown=0.06)),
}
FACE["shifu"] = dict(head="shifu_head")                   # boy.py prepares him; faces.py has nothing to do with him
FACE["selmak"] = dict(head="jacob_head")                  # and jacob.py prepares Jacob
FACE["siler"] = dict(head="sgc_engineer_generic_face")    # siler.py makes him of the engineer
APART = ("shifu", "selmak", "siler")


# whom likeness.py has measured in pictures: the shares of the scans, the face at rest, the brows
LIKE = dict(np.load(os.path.join(HERE, "content/likeness.npz"))) if os.path.exists(os.path.join(HERE, "content/likeness.npz")) and not os.environ.get("NO_LIKENESS") else {}


def old_head(g, name):
    """The head as faces.py left it: its skin, what covers it, and where its eyes are."""
    look = FACE[name]
    prims = g.doc["meshes"][0]["primitives"]
    names = [hair.what(g, k) for k in range(len(prims))]
    if "whole" in look:
        k = next(i for i, n in enumerate(names) if n.startswith("slot31"))
    else:
        k = next(i for i, n in enumerate(names) if look["head"].lower() in n.lower() and "hair" not in n.lower() and "fur" not in n and "brow" not in n)
    ball = [i for i, n in enumerate(names) if shape.is_eye(n) and len(hair.part(g, i)["f"]) > 1000]
    e = hair.part(g, ball[0])["v"]
    d = g.doc
    s = d["skins"][0]
    pos = np.linalg.inv(g.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))[:, :3, 3]
    joints = [d["nodes"][j]["name"].lower() for j in s["joints"]]
    middle = np.array([(e[e[:, 0] > 0][:, 0].min() + e[e[:, 0] > 0][:, 0].max() + e[e[:, 0] < 0][:, 0].min() + e[e[:, 0] < 0][:, 0].max()) / 4, (e[:, 1].min() + e[:, 1].max()) / 2, e[:, 2].max()])
    return k, names, ball, middle, joints, pos


def rows(name):
    """What the mix of scans has to fulfil: weights on the corners (sparse), how much, how sure (m). All against the front of the eyes."""
    w = {k: x / 1000 for k, x in shape.WANT[name].items() if not isinstance(x, (tuple, list))}
    m = MARKS
    out = []

    def say(parts, value, sure):
        out.append((parts, value, sure))
    balls = [(i, 1, 0.5 / len(b)) for b in BALLS for i in b]
    front = [(i, 2, 0.5 / len(b)) for b in BALLS for i in b]
    if "pupils" in w:
        say([(i, 0, 1 / len(BALLS[0])) for i in BALLS[0]] + [(i, 0, -1 / len(BALLS[1])) for i in BALLS[1]], w["pupils"], 0.0007)

    def below(i, value, sure):
        say(balls + [(j, 1, -s) for j, s in i], value, sure)
    if "nose" in w:
        below([(m[33], 1)], w["nose"] + 0.003, 0.0012)
    if "mouth" in w:
        below([(m[62], 0.5), (m[66], 0.5)], w["mouth"], 0.0012)
    if "chin" in w:
        below([(m[8], 1)], w["chin"] - 0.001, 0.0015)
    if "nosez" in w:
        say([(m[30], 2, 1)] + [(i, k, -s) for i, k, s in front], w["nosez"] - 0.0125 + 0.0122, 0.0015)
    if "mouthw" in w:
        say([(m[54], 0, 1), (m[48], 0, -1)], w["mouthw"] - 0.001, 0.0012)
    high, low = shape.WANT[name].get("lips", MORE[name]["lips"])
    say([(m[51], 1, 1), (m[62], 1, -1)], high / 1000, 0.0006)
    say([(m[66], 1, 1), (m[57], 1, -1)], low / 1000, 0.0007)

    def wide(y, back, value, sure, front_=9.0):
        """The widest corners of the mean head at that height, left and right."""
        eye = MEAN[np.concatenate(BALLS)].mean(0)
        v = MEAN[:FACE_END] - eye
        near = np.nonzero((np.abs(v[:, 1] - y) < 0.004) & (v[:, 2] > back) & (v[:, 2] < front_))[0]
        a, b = near[v[near, 0].argsort()[-3:]], near[v[near, 0].argsort()[:3]]
        say([(i, 0, 1 / 3) for i in a] + [(i, 0, -1 / 3) for i in b], value, sure)
    if "cheek" in w:
        wide(-0.025, -0.045, w["cheek"], 0.002)
    if "jaw" in w:
        wide(-(w.get("mouth", 0.066) + 0.004), -0.07, w["jaw"], 0.002)
        s = shape.WANT[name].get("square", 1.0)
        say([(m[10], 0, 0.5), (m[11], 0, 0.5), (m[6], 0, -0.5), (m[5], 0, -0.5)], 0.0735 * s * w["jaw"] / 0.119, 0.002)
    if "under" in w:
        wide(-0.090, -0.07, w["under"], 0.002)
    if "ears" in w:
        eye = MEAN[np.concatenate(BALLS)].mean(0)
        v = MEAN[:FACE_END + 1839] - eye
        near = np.nonzero(np.abs(v[:, 1] + 0.015) < 0.035)[0]
        a, b = near[v[near, 0].argsort()[-12:]], near[v[near, 0].argsort()[:12]]
        say([(i, 0, 1 / 12) for i in a] + [(i, 0, -1 / 12) for i in b], w["ears"], 0.003)
    if "nosew" in w:
        wide(-0.041, 0.022, w["nosew"], 0.001)
    return out


def matrix(want):
    """The same as a sum over the shares of the scans: A w = b."""
    A, b = np.zeros((len(want), len(SCANS))), np.zeros(len(want))
    for r, (parts, value, sure) in enumerate(want):
        i, k, s = np.array([p[0] for p in parts]), np.array([p[1] for p in parts]), np.array([p[2] for p in parts])
        A[r] = (SCANS[:, i, k] * s).sum(1) / sure
        b[r] = (value - (MEAN[i, k] * s).sum()) / sure
    return A, b


def half_shut(v, name):
    """The lids as far apart as they are in the pictures of that person: that much of a blink belongs to the face at rest."""
    gap = lambda x: ((x[MARKS[37], 1] + x[MARKS[38], 1] - x[MARKS[40], 1] - x[MARKS[41], 1]) + (x[MARKS[43], 1] + x[MARKS[44], 1] - x[MARKS[46], 1] - x[MARKS[47], 1])) / 4
    want = BUILD.get(name, {}).get("open", shape.WANT[name].get("open"))
    if want is None:
        return 0.0
    now, shut = gap(v), gap(expression(eyeBlink=1.0))
    much = float(np.clip((want / 1000 * 0.9 - now) / shut, 0.0, 0.5))      # the marks are not at the highest place of the lid
    print("%s: the lids are %.1f mm apart, wanted %.1f: %.2f of a blink" % (name, now * 1000 / 0.9, want, much))
    return much


def closed(v):
    """The lips touch at rest."""
    a, b = MEAN[MARKS[60]], MEAN[MARKS[64]]
    xs = [a[0], MEAN[MARKS[61], 0], 0.0, MEAN[MARKS[63], 0], b[0]]
    ys = [a[1], (MEAN[MARKS[61], 1] + MEAN[MARKS[65], 1]) / 2, (MEAN[MARKS[62], 1] + MEAN[MARKS[66], 1]) / 2, (MEAN[MARKS[63], 1] + MEAN[MARKS[65], 1]) / 2, b[1]]
    gap = np.array([0, v[MARKS[61], 1] - v[MARKS[66], 1], v[MARKS[62], 1] - v[MARKS[66], 1], v[MARKS[63], 1] - v[MARKS[65], 1], 0])
    gap = np.maximum(np.minimum(gap, gap[2] * 1.05) + 0.0007, 0) * [0, 1, 1, 1, 0]
    lips = np.r_[0:FACE_END, 11248:13294]                   # and the lining behind them
    m = MEAN[lips]
    off = m[:, 1] - np.interp(m[:, 0], xs, ys)
    much = np.interp(m[:, 0], xs, gap) / 2 * bell(off, 0.0065) * soft(m[:, 2], 0.095, 0.103)
    out = v.copy()
    out[lips, 1] -= np.sign(off) * much
    return out


def calm(w):
    """The shares measured in pictures, no wilder than those of real heads: the fit to a few pictures overdoes them, and the face becomes a caricature."""
    w = w.copy()
    for a, b, most in ((0, 20, 1.15), (20, 50, 1.0), (50, 100, 0.75)):
        w[a:b] *= min(1.0, most / max(np.sqrt((w[a:b] ** 2).mean()), 1e-9))
    return w


def even(v, much=0.75):
    """Both halves alike, but for a little: a lamp on one side of a picture reads as a crooked mouth."""
    from scipy.spatial import cKDTree
    m = MEAN - [(MEAN[BALLS[0]].mean(0)[0] + MEAN[BALLS[1]].mean(0)[0]) / 2, 0, 0]
    out = v.copy()
    for part in (np.arange(SKIN_END), np.arange(SKIN_END, len(v))):
        d = (v - MEAN)[part]
        far, i = cKDTree(m[part]).query(m[part] * [-1, 1, 1], k=3)
        s = 1 / (far + 1e-5) ** 2
        other = (d[i] * (s / s.sum(1, keepdims=True))[..., None]).sum(1)
        mid = d.mean(0) * [1, 0, 0]                        # a shift of the whole head is no unevenness
        out[part] = MEAN[part] + d * (1 - much / 2) + ((other - mid) * [-1, 1, 1] + mid) * much / 2
    return out


def ears_in(v):
    """Ears that stand off more than usual come closer."""
    eye = MEAN[np.concatenate(BALLS)].mean(0)
    m = MEAN[:SKIN_END] - eye
    at = soft(np.abs(m[:, 0]), 0.068, 0.082) * bell(m[:, 1] + 0.02, 0.045) * soft(-m[:, 2], 0.03, 0.05)
    x = v[:SKIN_END, 0] - v[np.concatenate(BALLS), 0].mean()
    out = v.copy()
    out[:SKIN_END, 0] -= np.sign(x) * at * np.maximum(np.abs(x) - 0.074, 0) * 0.35
    return out


# what the measured shape still misses beside pictures of the show: how much wider (a share) at the cheekbones, the jaw and below it, and how much lower the chin (m); skull: how much wider from the eyes up;
# thick: how much wider (a share) the neck is than the original's, throat: from the jaw to the collar in one slope, and how far it swells (m), snub: how much shorter the nose (m), bags: how far they stand out below the eyes (m), frown: how deep the furrows between the brows are (m)
BUILD = {
    "oneill": dict(cheek=-0.015, jaw=-0.055, under=-0.085, chin=-0.002),
    "carter": dict(cheek=0.03, jaw=0.02, under=0.01, chin=0.002, bone=0.0012, open=10.6),
    "jackson": dict(cheek=0.0, jaw=-0.02, under=-0.04, chin=0.0),
    "tealc": dict(cheek=0.012, jaw=0.0, under=-0.05, chin=-0.003, bone=0.0030, hollow=0.0032, nose=0.05, mood=dict(browDown=0.04)),
    "doctor": dict(cheek=0.035, jaw=0.085, under=0.075, chin=0.001, ears=1.0, open=8.7, jowl=0.0036, nose=0.07, folds=0.0019, mood=dict(mouthFrown=0.12, eyeSquint=0.12, mouthPress=0.12, mouthRollUpper=0.14, mouthRollLower=0.10)),
    "selmak": dict(cheek=-0.012, jaw=0.015, under=0.0, chin=-0.003, folds=0.0026, jowl=0.0032, ears=-0.35, bone=0.0022, hollow=0.0026, nose=0.06, open=7.6, vault=0.09,
        mood=dict(browDown=0.10, eyeSquint=0.15, mouthRollUpper=0.30, mouthRollLower=0.18, mouthPress=0.10)),
    "siler": dict(cheek=0.0, jaw=0.02, under=-0.02, chin=-0.002, ears=-0.30, open=6.0, folds=0.0012, bags=0.0011, frown=0.0013, jowl=0.0010,
        mood=dict(browDown=0.22, eyeSquint=0.10, mouthPress=0.12, mouthRollUpper=0.16, mouthRollLower=0.08)),
    "hammond": dict(cheek=0.12, jaw=0.10, under=0.15, skull=0.045, vault=0.135, chin=0.001, neck=0.20, thick=0.40, throat=0.037, mouth=0.12, ears=-0.15, open=5.7, jowl=0.0045, folds=0.0013, bags=0.0016, frown=0.0019, nose=0.24, snub=0.0022,
        mood=dict(browDown=0.30, eyeSquint=0.18, mouthPucker=0.14, mouthFrown=0.04)),
}


def built(name, v):
    """Leaner or fuller, by BUILD: evenly over the height, and nothing at the eyes, the nose and the mouth."""
    b = BUILD.get(name)
    if b is None:
        return v
    eye = MEAN[np.concatenate(BALLS)].mean(0)
    m = MEAN[:SKIN_END] - eye
    much = np.interp(m[:, 1], [-0.125, -0.088, -0.062, -0.022, 0.022, 0.05], [b.get("neck", b["under"] * 0.6), b["under"], b["jaw"], b["cheek"], b["cheek"] * 0.4, 0])
    side = soft(np.abs(m[:, 0]), 0.024, 0.058)
    out = v.copy()
    x = v[:SKIN_END, 0] - v[np.concatenate(BALLS), 0].mean()
    out[:SKIN_END, 0] += x * much * side
    aside = np.sign(x)
    if "nose" in b:                                       # broader wings and tip
        out[:SKIN_END, 0] += x * b["nose"] * bell(np.abs(m[:, 0]), 0.020) * bell(m[:, 1] + 0.038, 0.013) * soft(m[:, 2], -0.005, 0.012)
    if "snub" in b:                                       # a shorter nose: its tip goes up and back
        at = soft(0.026 - np.abs(m[:, 0]), 0, 0.010) * bell(m[:, 1] + 0.036, 0.013) * soft(m[:, 2], 0.0, 0.022)
        out[:SKIN_END] += at[:, None] * np.array([0, 1.0, -0.55]) * b["snub"]
    if "mouth" in b:                                      # a narrower mouth
        out[:SKIN_END, 0] -= x * b["mouth"] * bell(np.abs(m[:, 0]) - 0.012, 0.018) * bell(m[:, 1] + 0.068, 0.014) * soft(m[:, 2], -0.02, 0.0)
    if "bone" in b:                                       # high cheekbones, and hollows below them
        push = b["bone"] * bell(np.hypot((np.abs(m[:, 0]) - 0.055) / 1.3, m[:, 1] + 0.022), 0.012) - b.get("hollow", 0.0) * bell(np.hypot(np.abs(m[:, 0]) - 0.054, (m[:, 1] + 0.056) / 1.2), 0.014)
        out[:SKIN_END, 0] += aside * push * 0.75
        out[:SKIN_END, 2] += push * 0.65 * soft(m[:, 2], -0.06, -0.03)
    if "folds" in b:                                      # from the nose to the corners of the mouth, and below the eyes: in soft light the picture of a line is not seen, its shape is
        for (x0, y0), (x1, y1), much_, wide in (((0.0175, -0.036), (0.0300, -0.068), 1.0, 0.0034), ((0.0150, -0.010), (0.0360, -0.0215), 0.6, 0.0036)):
            a, b_ = np.array([x0, y0]), np.array([x1, y1])
            q = np.c_[np.abs(m[:, 0]), m[:, 1]] - a
            t = np.clip(q @ (b_ - a) / ((b_ - a) @ (b_ - a)), 0, 1)
            d = q - t[:, None] * (b_ - a)
            out_ = d @ (np.array([a[1] - b_[1], b_[0] - a[0]]) / np.linalg.norm(b_ - a))      # over the line, on the side of the cheek
            r = np.linalg.norm(d, axis=1)
            out[:SKIN_END, 2] += b["folds"] * much_ * (0.6 * bell(r - 0.007, 0.0045) * (out_ > 0) - bell(r, wide)) * soft(m[:, 2], -0.03, -0.01)
    if "bags" in b:                                       # below the eyes the skin hangs, with an edge under it
        r = np.hypot((np.abs(m[:, 0]) - 0.0315) / 1.7, m[:, 1] + 0.0135)
        out[:SKIN_END, 2] += b["bags"] * (bell(r, 0.0050) - 0.55 * bell(r - 0.0088, 0.0022) * (m[:, 1] < -0.0135)) * soft(m[:, 2], -0.03, -0.01)
    if "jowl" in b:                                       # with the years the cheeks sink towards the jaw, and it is softer below the chin
        low = bell(np.hypot((np.abs(m[:, 0]) - 0.043) / 1.2, m[:, 1] + 0.082), 0.014) * soft(m[:, 2], -0.07, -0.035)
        out[:SKIN_END, 0] += aside * low * b["jowl"] * 0.6
        out[:SKIN_END, 1] -= b["jowl"] * (low + 1.3 * bell(m[:, 1] + 0.118, 0.014) * soft(m[:, 2], -0.075, -0.045) * soft(0.05 - np.abs(m[:, 0]), 0, 0.03))
    if "frown" in b:                                      # two furrows, and the flesh that is pushed together beside them
        tall = bell(m[:, 1] - 0.026 - 0.18 * np.abs(m[:, 0]), 0.0085) * soft(m[:, 2], -0.02, -0.005)
        out[:SKIN_END, 2] += b["frown"] * tall * (0.8 * bell(m[:, 0], 0.0035) - bell(np.abs(m[:, 0]) - 0.0082, 0.0020) + 0.7 * bell(np.abs(m[:, 0]) - 0.0145, 0.0045))
    if "ears" in b:                                       # below a bob they lie flat, or they look out of it; less than nothing: they stand off
        flat = b["ears"] > 0
        at = soft(np.abs(m[:, 0]), 0.066, 0.076) * bell(m[:, 1] + (0.03 if flat else 0.01), 0.075 if flat else 0.03) * soft(-m[:, 2], 0.03, 0.05)
        out[:SKIN_END, 0] -= aside * at * np.maximum(np.abs(x) - (0.069 if flat else 0.071), 0) * b["ears"]
    out[:SKIN_END, 1] += b["chin"] * soft(-m[:, 1], 0.075, 0.105) * soft(m[:, 2], -0.07, -0.02)
    return out


def human(name, skull, middle):
    """The head of this person: corners in metres where the old one stood, and the shares of the scans."""
    want = rows(name)
    n = len(SCANS)
    A, b = matrix(want)
    w = np.linalg.solve(A.T @ A + np.eye(n), A.T @ b)

    def stand(w):
        v = MEAN + np.tensordot(w, SCANS, 1)
        e = (v[BALLS[0]].mean(0) + v[BALLS[1]].mean(0)) / 2
        return v + (middle - [0, 0, FRONT] - e)
    if name in LIKE:
        from likeness import MOVES
        w = calm(LIKE[name])
        print("%s: as in the pictures; largest share %.1f, together %.1f" % (name, np.abs(w).max(), np.linalg.norm(w)))
        left = (A @ w - b) * [x[2] for x in want] * 1000
        print("%s: beside the measures by (mm) %s" % (name, " ".join("%.1f" % x for x in left)))
        v = stand(w)
        v = built(name, ears_in(even(v - v.mean(0) + MEAN.mean(0)) - MEAN.mean(0) + v.mean(0))) + expression(**{m: x * 0.6 for m, x in zip(MOVES, LIKE["rest_" + name]) if x > 0 and m not in ("eyeBlink", "eyeWide")})
        v = v + expression(**BUILD.get(name, {}).get("mood", {}))
        return closed(v + expression(eyeBlink=half_shut(v, name))), w
    v = stand(w)
    # then towards the surface that the original had: the skull, the cheekbones, the bridge of the nose
    sv, sn = skull
    rng = np.random.default_rng(5)
    pick = rng.choice(np.nonzero(MEAN[:FACE_END + 1839, 1] > -0.075)[0], 2600, replace=False)
    for step in range(7):
        f = v[pick]
        i, d = nearest(f, sv, 1)
        i, d = i[:, 0], d[:, 0]
        n1 = normals(v[:SKIN_END], SKIN[(SKIN < SKIN_END).all(1)])[pick]
        ear = (np.abs(f[:, 0] - middle[0]) > 0.066) & (np.abs(f[:, 1] - middle[1] + 0.02) < 0.045)
        good = (d < 0.016) & ((n1 * sn[i]).sum(1) > 0.55) & ~ear
        no, off = sn[i][good], ((sv[i] - f) * sn[i])[good].sum(1)
        sure = 0.0035 * (1 + (off / 0.004) ** 2) * (len(no) / 260) ** 0.5
        C = np.einsum("nvk,vk->vn", SCANS[:, pick[good]] - SCANS[:, np.concatenate(BALLS)].mean(1)[:, None], no) / sure[:, None]
        c = off / sure + C @ w
        w = np.linalg.solve(A.T @ A + C.T @ C + np.eye(n), A.T @ b + C.T @ c)
        v = stand(w)
    left = A @ w - b
    print("%s: %d scans mixed, the largest share %.1f, together %.1f (10 is usual); misses what is wanted by at most %.1f mm; %.1f mm from the old surface" % (
        name, n, np.abs(w).max(), np.linalg.norm(w), np.abs(left * [x[2] for x in want]).max() * 1000, np.abs(off).mean() * 1000))
    v = ears_in(even(v - v.mean(0) + MEAN.mean(0)) - MEAN.mean(0) + v.mean(0))
    return closed(v + expression(**MORE[name].get("rest", {}))), w


TOOTH = QUADS[STUFF == "M_Teeth"]


# what the 19 faces of the original's lip-sync are on the new heads: Eat Earth If Ox Oat Wet Size Church Fave Though Told Bump New Roar Cage, the brows, the lids;
# then four of our own: lids that follow the eyes up and down, a smile, and strain
FACES = [
    dict(jawOpen=0.12, mouthSmile=0.34, mouthStretch=0.25, mouthLowerDown=0.28, mouthUpperUp=0.22),
    dict(jawOpen=0.16, mouthFunnel=0.36, mouthPucker=0.25, mouthLowerDown=0.12),
    dict(jawOpen=0.22, mouthSmile=0.14, mouthStretch=0.14, mouthLowerDown=0.2, mouthUpperUp=0.14),
    dict(jawOpen=0.5, mouthLowerDown=0.18, mouthUpperUp=0.1),
    dict(jawOpen=0.3, mouthFunnel=0.5, mouthPucker=0.42),
    dict(jawOpen=0.1, mouthPucker=0.8, mouthFunnel=0.3),
    dict(jawOpen=0.05, mouthStretch=0.22, mouthLowerDown=0.36, mouthUpperUp=0.24, mouthSmile=0.1),
    dict(jawOpen=0.09, mouthFunnel=0.62, mouthLowerDown=0.2, mouthUpperUp=0.18, mouthPucker=0.12),
    dict(jawOpen=0.06, mouthRollLower=0.55, mouthUpperUp=0.34),
    dict(jawOpen=0.17, mouthLowerDown=0.16, mouthUpperUp=0.15),
    dict(jawOpen=0.15, mouthLowerDown=0.2, mouthUpperUp=0.12, mouthStretch=0.1),
    dict(mouthRollLower=0.3, mouthRollUpper=0.3, mouthPress=0.4),
    dict(jawOpen=0.13, mouthLowerDown=0.16, mouthUpperUp=0.1),
    dict(jawOpen=0.13, mouthFunnel=0.42, mouthPucker=0.22),
    dict(jawOpen=0.24, mouthLowerDown=0.15, mouthUpperUp=0.12),
    dict(browInnerUp_L=0.7, browOuterUp_L=0.5, browInnerUp_R=0.35),
    dict(browInnerUp_R=0.7, browOuterUp_R=0.5, browInnerUp_L=0.35),
    dict(eyeBlink_L=1.0), dict(eyeBlink_R=1.0),
    dict(eyeLookUp=0.8), dict(eyeLookDown=0.8), dict(mouthSmile=0.5, cheekSquint=0.35), dict(browDown=0.6, eyeSquint=0.5, noseSneer=0.25, mouthStretch=0.2, jawOpen=0.08)]
FACES_NAME = ["eat", "earth", "if", "ox", "oat", "wet", "size", "church", "fave", "though", "told", "bump", "new", "roar", "cage", "brow_l", "brow_r", "blink_l", "blink_r", "up", "down", "smile", "strain"]


BARE = ("oneill",)


def under_hair(v, n, shell, cap, middle):
    """The skull follows the one that the hair was made on, and stays under the cap. The face keeps its shape; between them it runs out."""
    from scipy.spatial import cKDTree
    move = np.zeros_like(v)
    held = np.zeros(len(v), bool)
    if shell is not None:
        d, i = cKDTree(shell[0]).query(v)
        off = ((shell[0][i] - v) * shell[1][i]).sum(1) - 0.0009
        at = (d < 0.022) & ((n * shell[1][i]).sum(1) > 0.3)
        move[at] = (shell[1][i] * off[:, None])[at]
        held |= at
    if cap is not None:
        d, i = cKDTree(cap[0]).query(v)
        inside = -((v - cap[0][i]) * cap[1][i]).sum(1)      # how far below the cloth
        at = (d < 0.03) & (inside < 0.0045) & (v[:, 1] > middle[1] + 0.012)
        move[at] = (cap[1][i] * (inside - 0.0045)[:, None])[at]
        held |= at
    face = (v[:, 2] > middle[2] - 0.055) & (v[:, 1] < middle[1] + 0.022) | (v[:, 1] < middle[1] - 0.05)
    held |= face
    move[face] = 0
    e = np.unique(np.sort(np.concatenate([SKIN[:, [0, 1]], SKIN[:, [1, 2]], SKIN[:, [2, 0]]]), 1), axis=0)
    e = e[(e < len(v)).all(1)]
    near = np.bincount(e.reshape(-1), minlength=len(v))
    want = move.copy()
    for step in range(320):
        s = np.zeros_like(move)
        np.add.at(s, e[:, 0], move[e[:, 1]]), np.add.at(s, e[:, 1], move[e[:, 0]])
        s /= np.maximum(near, 1)[:, None]
        move = np.where(held[:, None], want, s) if step < 300 else np.where(face[:, None], 0, s * 0.6 + move * 0.4)
    return v + move, held & ~face


def into_collar(v, old, middle, open_=False, thick=0.0, deep=0.03):
    """Below the chin the new neck becomes the old one, which fits the clothes. Returns the corners, and which are below its end (with an open collar that much lower, m)."""
    y0 = middle[1]
    below = old[(old[:, 1] < y0 - 0.085)]
    a, b = below[below[:, 1] < y0 - 0.12], below
    mid = np.array([0.0, (np.quantile(a[:, 2], 0.02) + np.quantile(a[:, 2], 0.98)) / 2])
    out, gone = v.copy(), np.zeros(len(v), bool)
    back = soft(middle[2] - v[:, 2], 0.05, 0.11)
    w = soft(y0 - v[:, 1], 0.119 - 0.045 * back, 0.146 - 0.03 * back)
    some = np.nonzero((w > 0) & (np.arange(len(v)) < FACE_END + 1839))[0]
    ang, rad = np.arctan2(b[:, 0] - mid[0], b[:, 1 + 1] - mid[1]), np.hypot(b[:, 0] - mid[0], b[:, 2] - mid[1])
    for i in some:
        p = v[i]
        t, r = np.arctan2(p[0] - mid[0], p[2] - mid[1]), np.hypot(p[0] - mid[0], p[2] - mid[1])
        da = np.abs((ang - t + np.pi) % (2 * np.pi) - np.pi)
        low = b[da < 0.25][:, 1].min() if (da < 0.25).any() else y0 - 0.17
        gone[i] = p[1] < low - (deep if open_ else 0.004)
        g = bell(da, 0.12) * bell(b[:, 1] - max(p[1], low + 0.002), 0.007) + 1e-9
        to = ((rad * g).sum() / g.sum() if g.sum() > 0.05 else min(r, 0.06)) * (1 + thick * (1 - soft(abs(t), 1.45, 2.2)) * (1 - soft(y0 - p[1], 0.135, 0.160)))      # at the nape and inside the shirt the cloth already lies close
        k = (r + (to - r) * w[i]) / r
        out[i, 0], out[i, 2] = mid[0] + (p[0] - mid[0]) * k, mid[1] + (p[2] - mid[1]) * k
    if open_:                                              # a throat to be seen: no folds, and it goes on below the shirt
        e = np.unique(np.sort(np.concatenate([SKIN[:, [0, 1]], SKIN[:, [1, 2]], SKIN[:, [2, 0]]]), 1), axis=0)
        near, move = np.maximum(np.bincount(e.reshape(-1), minlength=len(v)), 1)[:, None], out - v
        for step in range(60):
            s = np.zeros_like(move)
            np.add.at(s, e[:, 0], move[e[:, 1]]), np.add.at(s, e[:, 1], move[e[:, 0]])
            move[some] = (0.4 * move + 0.6 * s / near)[some]
        out = v + move
    return out, gone


def fleshy(v, middle, much):
    """A heavy man's neck: from the edge of the jaw to the collar the skin runs straight, without the corner below the chin and without cords, and swells a little (much, in metres)."""
    eye = MEAN[np.concatenate(BALLS)].mean(0)
    m, jaw = MEAN[:SKIN_END] - eye, MEAN[MARKS[:17]] - eye
    o = np.argsort(np.abs(jaw[:, 0]))
    edge = np.minimum(np.interp(np.abs(m[:, 0]), np.abs(jaw[o, 0]), jaw[o, 1]), -0.066)      # not the ears
    chin = 1 - soft(np.abs(m[:, 0]), 0.022, 0.044)         # which stays a chin
    edge -= 0.006 * chin
    w = soft(edge - m[:, 1], -0.002, 0.022) * soft(v[:, 1] - middle[1], -0.168, -0.146)
    w[(np.abs(m[:, 0]) < 0.055) & (m[:, 2] < -0.13)] = 0      # the nape stays
    e = np.unique(np.sort(np.concatenate([SKIN[:, [0, 1]], SKIN[:, [1, 2]], SKIN[:, [2, 0]]]), 1), axis=0)
    e = e[(e < SKIN_END).all(1)]
    near, out = np.maximum(np.bincount(e.reshape(-1), minlength=len(v)), 1)[:, None], v.copy()
    for step in range(260):
        s = np.zeros_like(out)
        np.add.at(s, e[:, 0], out[e[:, 1]]), np.add.at(s, e[:, 1], out[e[:, 0]])
        out += (s / near - out) * w[:, None]
    n = normals(out, SKIN[(SKIN < SKIN_END).all(1)])
    down = middle[1] - out[:, 1]
    swell = soft(edge - m[:, 1], -0.004, 0.026) * soft(-down, -0.158, -0.132) * soft(m[:, 2], -0.125, -0.075)
    for step in range(30):
        s = np.zeros(len(v))
        np.add.at(s, e[:, 0], swell[e[:, 1]]), np.add.at(s, e[:, 1], swell[e[:, 0]])
        swell += (s / near[:, 0] - swell) * (w > 0)
    out = out + n * (swell * much)[:, None]
    band = 0.6 * soft(edge - m[:, 1], -0.012, 0.002) * soft(v[:, 1] - middle[1], -0.150, -0.135) * soft(0.072 - np.abs(m[:, 0]), 0, 0.006) * (1 - 0.8 * chin * soft(m[:, 1] - edge, -0.012, -0.004))
    band = np.maximum(band, 0.6 * soft(middle[1] - v[:, 1], 0.132, 0.146) * soft(m[:, 2], -0.11, -0.08) * soft(v[:, 1] - middle[1], -0.200, -0.170))      # nor cords in the open collar
    for step in range(16):                                 # no crease where it begins: in soft light it was seen as a scar along the jaw
        s = np.zeros_like(out)
        np.add.at(s, e[:, 0], out[e[:, 1]]), np.add.at(s, e[:, 1], out[e[:, 0]])
        out += (s / near - out) * band[:, None]
    return out


def lining(g, i, middle):
    """The collar gets an inner side: the original has none, and from above one looked through it."""
    from faces import put
    d = g.doc
    prims = d["meshes"][0]["primitives"]
    q, second = hair.part(g, i), prims[i]["attributes"].get("TEXCOORD_1")
    second = None if second is None else g.read(second)
    c = q["v"][q["f"]].mean(1) - middle
    f = q["f"][(c[:, 1] > -0.172) & (np.abs(c[:, 0]) < 0.085) & (c[:, 2] < -0.01)]
    use, new = np.unique(f, return_inverse=True)
    f = new.reshape(-1, 3)[:, ::-1] + len(q["v"])
    more = {x: np.concatenate([q[x], q[x][use] * (-1 if x == "n" else 1)]) for x in "vntjw"}
    prims[i] = put(g, {**more, "f": np.concatenate([q["f"], f])}, prims[i]["material"])
    if second is not None:
        prims[i]["attributes"]["TEXCOORD_1"] = g.add(np.concatenate([second, second[use]]).astype(np.float32), "VEC2", 34962)
    print("the collar has %d triangles of lining" % len(f), flush=True)


def split(quads):
    """Corners that have two places on the picture become two. Returns which corner each is, its place, and triangles."""
    t = quads.reshape(-1, 2)
    pair, new = np.unique(t, axis=0, return_inverse=True)
    f = new.reshape(-1, 4)
    uv = UV[pair[:, 1]].astype(float)
    return pair[:, 0], np.c_[np.mod(uv[:, 0], 1.0000001), 1 - uv[:, 1]], triangles(f)


def add_mesh(g, name, parts, shapes=0):
    """A mesh of its own on the same bones."""
    d = g.doc
    d["meshes"].append({"name": name, "primitives": parts, **({"weights": [0.0] * shapes, "extras": {"targetNames": FACES_NAME[:shapes]}} if shapes else {})})
    first = next(i for i, n in enumerate(d["nodes"]) if n.get("mesh") == 0)
    d["nodes"].append({"name": name, "mesh": len(d["meshes"]) - 1, "skin": d["nodes"][first].get("skin", 0)})
    up = next((n for n in d["nodes"] if first in n.get("children", [])), None)
    (up["children"] if up else d["scenes"][0]["nodes"]).append(len(d["nodes"]) - 1)


def build(name):
    import cloth
    import groom
    import newskin
    path = os.path.join(OUT, name + ".glb")
    keep = os.path.join(OUT, "faces", name + ".glb")
    os.makedirs(os.path.dirname(keep), exist_ok=True)
    if not people.File(path).doc["asset"].get("extras", {}).get("head"):
        shutil.copy2(path, keep)                            # as faces.py left it
    g = people.File(keep)
    d = g.doc
    k, names, ball, middle, joints, pos = old_head(g, name)
    prims = d["meshes"][0]["primitives"]
    q = hair.part(g, k)
    q["v"], q["n"] = q["v"].astype(float), unit(q["n"].astype(float))
    v, share = human(name, (q["v"], q["n"]), middle)
    n = np.zeros_like(v)
    n[:SKIN_END] = normals(v[:SKIN_END], SKIN)
    # what lies over the skull
    shells, caps, covers = [], [], []
    grown = name in groom.CUTS                             # the hair of the old head goes, new grows
    for i, t in enumerate(names):
        low = t.lower()
        if grown and groom.old(low) and groom.CUTS[name].get("alone", True):
            continue
        if len(hair.part(g, i)["f"]) < 2:
            continue
        p = hair.part(g, i)
        p["n"] = unit(p["n"].astype(float))
        if " fur " in low:
            c = g.read(prims[i]["attributes"]["COLOR_0"]).astype(float)
            c /= 65535 if c.max() > 256 else 255 if c.max() > 1.5 else 1
            root = c[:, 0] <= c[:, 0].min() + 0.02            # the lowest layer
            shells.append((p["v"][root], p["n"][root]))
            covers.append(p["v"][c[:, 1] > 0.25])
        elif "strands" in low or "scalp" in low:
            covers.append(p["v"])
        elif "_brow" in low:
            shells.append((p["v"], p["n"]))
        elif "walter_glasses" in low:                               # the thick rims go, main.gd has thinner ones; the headset stays
            of = people.loose_parts(p)
            rims = np.unique(of)[np.argmax([(of == c).sum() for c in np.unique(of)])]
            hair.put_faces(g, i, p["f"][of != rims] if len(of) == len(p["f"]) else p["f"][of[p["f"][:, 0]] != rims])
        elif "packs" in low and name in BARE:                       # as he mostly is in the series: the cap goes
            high = p["v"][p["f"]][:, :, 1].min(1) > middle[1] - 0.02
            hair.put_faces(g, i, p["f"][~high])
            print("%s: %d triangles of the cap went" % (name, high.sum()), flush=True)
        elif "packs" in low and name in ("oneill", "soldier"):      # the cap
            up = (p["v"][:, 1] > middle[1] + 0.01) & np.isin(np.arange(len(p["v"])), p["f"])
            if up.sum() > 50:
                caps.append((p["v"][up], p["n"][up]))
    if name in ("walter", "doctor", "engineer", "siler", "grey", "tealc", "jaffa", "selmak"):      # their skin goes on over the top. Not General Hammond's: his old skull is narrow, long and pointed, which nothing hides on a bald man; he keeps the new one's
        top = (q["v"][:, 1] > middle[1] + 0.03) | (q["v"][:, 2] < middle[2] - 0.08) & (q["v"][:, 1] > middle[1] - 0.05)
        if name == "selmak":                               # the forehead of his old head stands out over the brow: there the new one keeps its own
            top &= (q["v"][:, 2] < middle[2] - 0.075) | (q["v"][:, 1] > middle[1] + 0.082)
        shells.append((q["v"][top], q["n"][top]))
    join = lambda l: (np.concatenate([a[0] for a in l]).astype(float), np.concatenate([a[1] for a in l])) if l else None
    skin, held = under_hair(v[:SKIN_END], n[:SKIN_END], join(shells), join(caps), middle)
    v[:SKIN_END] = skin
    low = BUILD.get(name, {}).get("vault", 0)               # the original's skull may be too high: from the brow up it is that much lower
    v[:SKIN_END, 1] -= low * np.maximum(v[:SKIN_END, 1] - middle[1] - 0.026, 0) * soft(v[:SKIN_END, 1] - middle[1], 0.026, 0.060)
    more, up = BUILD.get(name, {}).get("skull", 0), v[:SKIN_END, 1] - middle[1]      # and as much (a share) wider, from the eyes up
    v[:SKIN_END, 0] = middle[0] + (v[:SKIN_END, 0] - middle[0]) * (1 + more * soft(up, 0.0, 0.055))
    v[:SKIN_END], gone = into_collar(v[:SKIN_END], q["v"], middle, name in ("hammond", "shifu", "siler"), BUILD.get(name, {}).get("thick", 0.0), 0.06 if name == "siler" else 0.03)
    if "throat" in BUILD.get(name, {}):
        v[:SKIN_END] = fleshy(v[:SKIN_END], middle, BUILD[name]["throat"])
    if name == "jaffa":
        gone = gone & (v[:SKIN_END, 1] < middle[1] - 0.17)
    n[:SKIN_END] = normals(v[:SKIN_END], SKIN)
    rest = triangles(QUADS[~np.isin(STUFF, ["M_Face", "M_BackHead"])][:, :, 0])
    n[SKIN_END:] = normals(v, rest)[SKIN_END:]
    # the bones: the head carries all but the neck
    turn = np.array([joints.index("bip01 head") if j.startswith("bn") or "eye" in j else i for i, j in enumerate(joints)])
    J, W = np.zeros((len(v), 4), int), np.zeros((len(v), 4))
    J[:, 0], W[:, 0] = joints.index("bip01 head"), 1
    neck = np.nonzero((v[:, 1] < middle[1] - 0.06) & (np.arange(len(v)) < FACE_END + 1839))[0]
    near, far = nearest(v[neck], q["v"], 5)
    full = np.zeros((len(neck), len(joints)))
    for a in range(5):
        for b in range(4):
            np.add.at(full, (np.arange(len(neck)), turn[q["j"][near[:, a], b].astype(int)]), q["w"][near[:, a], b] / (far[:, a] + 0.002) ** 2)
    full /= full.sum(1, keepdims=True)
    much = soft(middle[1] - v[neck, 1], 0.07, 0.12)[:, None]
    full = full * much + (np.arange(len(joints)) == joints.index("bip01 head")) * (1 - much)
    best = np.argsort(-full, 1)[:, :4]
    J[neck], W[neck] = best, np.take_along_axis(full, best, 1)
    W /= W.sum(1, keepdims=True)
    # the pictures
    if grown:
        lock, roots = groom.grow(g, name, v[:SKIN_END], n[:SKIN_END], middle, joints.index("bip01 head"), join(caps), np.concatenate(covers) if covers else None)
        covers = covers + [roots]
    cover = np.concatenate(covers) if covers else np.zeros((0, 3))
    pics = newskin.make(name, v, n, middle, cover, q, g, prims[k])
    for i, t in enumerate(names):                          # glasses sit on the nose, not in it
        if name == "jackson" and "sg1_packs" in t or "glasses" in t:
            from faces import put as put_
            p = hair.part(g, i)
            near = (np.abs(p["v"][:, 0]) < 0.024) & (np.abs(p["v"][:, 1] - middle[1]) < 0.03) & (p["v"][:, 2] > middle[2] - 0.02)
            if near.any():
                far, a = nearest(p["v"][near], v[:FACE_END], 1)[::-1]
                a = a.reshape(-1)
                deep = -((p["v"][near] - v[a]) * n[a]).sum(1) + 0.0008
                need = max((deep / np.maximum(n[a][:, 2], 0.35)).max(), 0)
                p["v"] = p["v"] + np.c_[np.zeros((len(p["v"]), 2)), need * soft(p["v"][:, 2], middle[2] - 0.10, middle[2] - 0.01)]
                prims[i] = put_(g, p, prims[i]["material"])
                print("%s: glasses %.1f mm forwards" % (name, need * 1000), flush=True)
    if name == "jaffa":                                    # bits of his old face are in the pieces of the armour
        from scipy.spatial import cKDTree
        tree = cKDTree(v[:FACE_END + 1839])
        for i, t in enumerate(names):
            if "light_serpent" not in t or i == k:
                continue
            p = hair.part(g, i)
            c = p["v"][p["f"]].astype(float).mean(1)
            far, a = tree.query(c)
            out_ = ((c - v[a]) * n[a]).sum(1)
            x, y, z = np.abs(c[:, 0]), c[:, 1] - middle[1], c[:, 2] - middle[2]
            inside = (y > -0.16) & (z > -0.09) & (far < 0.03) & (out_ < 0.001) & (x < 0.07)
            front_ = (y > np.where(z > -0.10, -0.098, -0.05)) & (x < 0.11)      # his old face and ears, and the metal cap below his hair
            nodes_, bones_ = g.doc["nodes"], g.doc["skins"][0]["joints"]
            on_head = np.isin(p["j"], [b for b, q in enumerate(bones_) if "head" in nodes_[q]["name"].lower()])
            front_ |= ((p["w"] * on_head).sum(1)[p["f"]].mean(1) > 0.3) & (y > -0.2)      # and what else hung on his head
            hair.put_faces(g, i, p["f"][~(inside | front_)])
            print("jaffa: %d of %d triangles of %s went" % ((inside | front_).sum(), len(c), t), flush=True)
    # the eyes: round, where the new head has them
    centres = [v[b].mean(0) for b in BALLS]
    r = 0.0153
    parts = []
    old = hair.part(g, ball[0])
    for side, c in ((1, centres[0]), (-1, centres[1])):
        marks = v[MARKS[42:48] if side > 0 else MARKS[36:42]] - c
        x = marks[:, 0] * side
        lids = marks[:, 1].max() + 0.0002, marks[:, 1].min() - 0.0002, x.min(), x.max(), side
        i = np.nonzero(old["v"][:, 0] * side > 0)[0][0]
        lids = lids[0] + 0.0002, lids[1] + 0.0002, lids[2] + 0.0008, lids[3] + 0.0008, side
        c = c + [-0.0008 * side, -0.0002, -0.0053]
        parts.append(shape.ball(c, r, lids, 0.002) + (old["j"][i], old["w"][i]))
        bone = "bn_left_eye" if side > 0 else "bn_right_eye"
        if bone in joints:
            newskin.set_bone(g, joints, bone, c)
    base = 0
    e = {x: [] for x in "vntfcjw"}
    for bv, bn, bt, bf, light, bj, bw in parts:
        for x, a in zip("vntfcjw", (bv, bn, bt, bf + base, np.repeat(light[:, None], 4, 1) * [1, 1, 1, 0] + [0, 0, 0, 1], np.repeat(bj[None], len(bv), 0), np.repeat(bw[None], len(bv), 0))):
            e[x].append(a)
        base += len(bv)
    e = {x: np.concatenate(a) for x, a in e.items()}
    from faces import put
    prims[ball[0]] = put(g, e, prims[ball[0]]["material"], e["c"])
    # what goes: the old skin, brow and teeth
    drop = {k} | {i for i, t in enumerate(names) if "_brow" in t.lower() and "_brown" not in t.lower() and "fur" not in t or "teeth" in t.lower()} | set(ball[1:])
    if grown:
        drop |= {i for i, t in enumerate(names) if groom.old(t.lower())} if groom.CUTS[name].get("alone", True) else set()
    keep_ = [p for i, p in enumerate(prims) if i not in drop] + ([lock] if grown else [])
    d["meshes"][0]["primitives"] = keep_
    # the front, with its blend shapes, and the back without
    kinds = [("M_Face", pics["face"], FACE_END), ("M_BackHead", pics["mouth"], None), ("M_GumsTongue", pics["gums"], None), ("M_Teeth", pics["teeth"], None), ("M_EyeLashes", pics["lashes"], None)]
    moves, rest_lids = [], 0.0
    if name in LIKE:
        x = LIKE["rest_" + name]
        from likeness import MOVES
        u = MEAN + np.tensordot(share, SCANS, 1) + expression(**{m: y * 0.6 for m, y in zip(MOVES, x) if y > 0 and m not in ("eyeBlink", "eyeWide")})
        rest_lids = half_shut(u, name)
    base_n = n.copy()
    # the back of the head has no faces to make: where the two meet the front keeps still, or a gap opens on a bald head when the brows go up
    from scipy.spatial import cKDTree
    behind = QUADS[STUFF == "M_BackHead"][:, :, 0]
    join = np.intersect1d(QUADS[STUFF == "M_Face"][:, :, 0], behind[(behind < FACE_END + 1839).all(1)])
    calm_ = soft(cKDTree(MEAN[join]).query(MEAN)[0], 0.0, 0.022)[:, None]
    calm_[FACE_END + 1839:] = 1                            # teeth, tongue and lashes
    for face in FACES:
        by = expression(**{m: x * (1 - max(rest_lids, 0)) if m.startswith("eyeBlink") else x for m, x in face.items()}) * calm_      # half shut is half the way
        m = v + by
        mn = np.zeros_like(n)
        mn[:SKIN_END] = normals(m[:SKIN_END], SKIN)
        mn[SKIN_END:] = normals(m, rest)[SKIN_END:]
        still = np.linalg.norm(by, axis=1) < 1e-6
        dn = np.where(still[:, None], 0, mn - base_n)
        moves.append((by, dn))
    front, count = [], 0
    for stuff, material, _ in kinds:
        quads = QUADS[STUFF == stuff]
        if stuff == "M_BackHead":
            quads = quads[(quads[:, :, 0] >= FACE_END + 1839).any(1)]      # the insides of the mouth and round the eyes
        c, t, f = split(quads)
        f = f[~gone[c[f]].any(1)] if stuff == "M_Face" else f
        colour = pics["lash_colour"][c] if stuff == "M_EyeLashes" else None
        p = put(g, {"v": v[c], "n": n[c], "t": t, "j": J[c], "w": W[c], "f": f}, material, colour)
        p["targets"] = [{"POSITION": g.add(by[c].astype(np.float32), "VEC3", 34962), "NORMAL": g.add(dn[c].astype(np.float32), "VEC3", 34962)} for by, dn in moves]
        front.append(p)
        count += len(f)
    add_mesh(g, "%s_front" % name, front, len(FACES))
    quads = QUADS[STUFF == "M_BackHead"]
    quads = quads[(quads[:, :, 0] < FACE_END + 1839).all(1)]
    c, t, f = split(quads)
    f = f[~gone[c[f]].any(1)]
    add_mesh(g, "%s_back" % name, [put(g, {"v": v[c], "n": n[c], "t": t, "j": J[c], "w": W[c], "f": f}, pics["back"])])
    groom.split(g, name)
    import kit
    print("%s: %d triangles of cloth, %d dots of boots" % (name, cloth.shape(g), kit.shape(g)), flush=True)
    if name == "hammond":
        lining(g, next(i for i, p in enumerate(d["meshes"][0]["primitives"]) if "torso" in d["materials"][p["material"]]["name"]), middle)
    if name == "doctor":                                   # her ponytail hid a hole in the coat
        import collar
        collar.sew(g)
    d["asset"].setdefault("extras", {})["head"] = True
    g.write(path)
    print("%s: %d triangles before, %d behind, %.1f MB; %d corners of the skull follow the hair" % (name, count, len(f), os.path.getsize(path) / 1e6, held.sum()), flush=True)


def drawing(v, f, turn=0.0, size=640, tall=0.31, middle=None, colour=None):
    """A grey sculpture, to judge the shape by."""
    c, s = np.cos(turn), np.sin(turn)
    p = (v - middle) @ np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
    n = normals(p, f)
    k = size / tall
    x, y = p[:, 0] * k + size / 2, size * 0.45 - p[:, 1] * k
    far, out = np.full((size, size), -9.0), np.full((size, size), 0.09)
    l = np.array([[-0.45, 0.5, 0.74], [0.85, 0.15, 0.5], [0.0, 1.0, 0.1]])
    for t in f:
        X, Y = x[t], y[t]
        x0, x1, y0, y1 = max(int(X.min()), 0), min(int(X.max()) + 2, size), max(int(Y.min()), 0), min(int(Y.max()) + 2, size)
        det = (Y[1] - Y[2]) * (X[0] - X[2]) + (X[2] - X[1]) * (Y[0] - Y[2])
        if x1 <= x0 or y1 <= y0 or det >= -1e-9:           # what looks away is not drawn
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        a = ((Y[1] - Y[2]) * (gx - X[2]) + (X[2] - X[1]) * (gy - Y[2])) / det
        b = ((Y[2] - Y[0]) * (gx - X[2]) + (X[0] - X[2]) * (gy - Y[2])) / det
        z = a * p[t[0], 2] + b * p[t[1], 2] + (1 - a - b) * p[t[2], 2]
        on = (a > -1e-6) & (b > -1e-6) & (a + b < 1 + 1e-6) & (z > far[y0:y1, x0:x1])
        if on.any():
            m = unit(a[on, None] * n[t[0]] + b[on, None] * n[t[1]] + (1 - a - b)[on, None] * n[t[2]])
            far[y0:y1, x0:x1][on] = z[on]
            out[y0:y1, x0:x1][on] = (np.clip(m @ unit(l).T, 0, 1) @ [0.62, 0.22, 0.12] + 0.04) * (1 if colour is None else colour[t[0]])
    return (np.clip(out, 0, 1) ** 0.45 * 255).astype(np.uint8)


def look_at(name):
    """Old and new beside each other, for tests."""
    g = people.File(os.path.join(OUT, name + ".glb"))
    k, names, ball, middle, joints, pos = old_head(g, name)
    q = hair.part(g, k)
    v, w = human(name, (q["v"].astype(float), unit(q["n"].astype(float))), middle)
    f = triangles(QUADS[np.isin(STUFF, ["M_Face", "M_BackHead", "M_ScleraLeft", "M_ScleraRight", "M_Teeth", "M_GumsTongue"])][:, :, 0])
    m = middle - [0, 0.02, 0.06]
    return np.vstack([np.hstack([drawing(q["v"].astype(float), q["f"], a, middle=m) for a in (0, -0.6, -1.5)]), np.hstack([drawing(v, f, a, middle=m) for a in (0, -0.6, -1.5)])])


if __name__ == "__main__":
    for one in sys.argv[1:] or [n for n in FACE if n not in APART or os.path.exists(os.path.join(OUT, n + ".glb"))]:
        build(one)
