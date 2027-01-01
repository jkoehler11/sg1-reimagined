#!/usr/bin/env python3
"""Sergeant Siler, who comes into the briefing before mission 6. The disc gives him the face of any engineer, so he gets a figure of his own that newhead.py can
give a head to; the engineers of the tutorial keep theirs.

    .venv/bin/python tools/siler.py        after faces.py, cloth.py, larger.py and newhead.py walter; then newhead.py siler

The coveralls are the engineer's. Below them he wears a black shirt with a round neck in place of the green roll-neck, on the chest his own name, and he has bare
hands (Walter's, laid on his own bones) in place of blue gloves. Writes content/people/siler.glb and siler_walter_legs.
"""
import os
import shutil

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.spatial import cKDTree

import boy
import cloth
import hair
import people
from faces import OUT, put, value_noise
from newskin import material
from people import blur, linear, screen
from shape import soft

SUIT, OWN = "Engineer_Tex.utx.sg_command_walter_legs", "siler_walter_legs"
SHIRT = np.array([0.0050, 0.0050, 0.0056], np.float32)
FIELD = np.array([0.020, 0.030, 0.082], np.float32)          # of the tag
FONT = os.path.join(people.HERE, "assets/fonts/DejaVuSans-Bold.ttf")


def shirt_of(q):
    """The corners of the roll-neck, by where they lie on the picture."""
    t = np.mod(q["t"], 1)
    return (t[:, 0] > 0.36) & (t[:, 0] < 0.445) & (t[:, 1] > 0.79) & (t[:, 1] < 0.95) & (q["v"][:, 1] > 1.4)


def rim_of(q, shirt):
    """Points along the upper edge of the shirt."""
    same = np.unique(q["v"].round(4), axis=0, return_inverse=True)[1].reshape(-1)
    f = q["f"][shirt[q["f"]].all(1)]
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    k = np.sort(same[e], 1)
    _, i, n = np.unique(k, axis=0, return_index=True, return_counts=True)
    e = e[i[n == 1]]
    a, b = q["v"][e[:, 0]], q["v"][e[:, 1]]
    neck = np.array([0.0, np.median(q["v"][shirt][:, 2])])
    near = np.hypot(*((a + b)[:, [0, 2]] / 2 - neck).T)
    inner = near < np.median(near) if near.max() > near.min() * 1.25 else np.ones(len(a), bool)
    a, b = a[inner], b[inner]
    return np.concatenate([a + (b - a) * s for s in np.linspace(0, 1, 12)])


def tag(c, n):
    """His name on the tag: the badge above it stays."""
    size = c.shape[0]
    x0, y0, x1, y1 = (int(k * size) for k in (0.5775, 0.9075, 0.7170, 0.9765))
    top = int(0.9527 * size)                               # below the badge
    badge = c[y0:top, x0:x1].copy()
    over = 4
    im = Image.new("L", ((x1 - x0) * over, (y1 - top) * over))
    d = ImageDraw.Draw(im)
    high = int((y1 - top) * over * 0.46)
    font = ImageFont.truetype(FONT, high)
    for row, words in enumerate((("SLY", "SILER"), ("MSGT", "USAF"))):
        y = int(row * high * 0.98)
        d.text((im.width * 0.17, y), words[0], font=font, fill=255)
        d.text((im.width * 0.83, y), words[1], font=font, fill=255, anchor="ra")
    word = np.asarray(im.resize((x1 - x0, y1 - top), Image.LANCZOS)).astype(np.float32) / 255
    rng = np.random.default_rng(5)
    thread = 1 + 0.13 * np.sin((np.arange(y1 - y0)[:, None] * 1.9 + np.arange(x1 - x0)[None] * 0.7) * 2048 / size) + rng.normal(0, 0.04, (y1 - y0, x1 - x0))
    field = np.median(badge[:, : int((x1 - x0) * 0.12)].reshape(-1, 3), 0) * 0.35 + FIELD * 0.65
    was = c[top:y1, x0:x1]
    edge = blur((was[..., 0] > was[..., 2] * 1.6).astype(np.float32), 1)[..., None]      # the yellow border has round corners
    c[top:y1, x0:x1] = was * edge + (field * (1 - word[..., None]) + 0.72 * word[..., None]) * thread[top - y0:, :, None] * (1 - edge)
    dark = soft(0.16 - badge.mean(-1), 0.0, 0.09)[..., None]      # the field round the badge gets the same blue
    c[y0:top, x0:x1] = badge * (1 - dark) + field * dark * thread[:top - y0, :, None]
    up = blur(word, 1)
    gy, gx = np.gradient(up)
    n[top:y1, x0:x1, 0], n[top:y1, x0:x1, 1], n[top:y1, x0:x1, 2] = 0.5 - gx * 0.8, 0.5 + gy * 0.8, 1.0
    n[top:y1, x0:x1, 3] = 0.25


def picture(q, shirt, rim):
    """The engineer's finished coveralls, with their folds, and another shirt and tag on them."""
    c4 = np.asarray(Image.open(os.path.join(OUT, SUIT + "_c.png")).convert("RGBA")).astype(np.float32) / 255
    size = c4.shape[0]
    n4 = np.asarray(Image.open(os.path.join(OUT, SUIT + "_n.png")).convert("RGBA").resize((size, size), Image.BICUBIC)).astype(np.float32) / 255
    c = linear(c4[..., :3]).astype(np.float32)
    # where each dot of the shirt lies
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    box = (x > 0.355) & (x < 0.448) & (y > 0.785) & (y < 0.955)
    t = np.mod(q["t"], 1)
    on, p = np.zeros((size, size), bool), np.zeros((size, size, 3), np.float32)
    for f in q["f"][shirt[q["f"]].all(1)]:
        u = t[f] * size
        x0, x1, y0, y1 = max(int(u[:, 0].min()) - 2, 0), int(u[:, 0].max()) + 3, max(int(u[:, 1].min()) - 2, 0), int(u[:, 1].max()) + 3
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        det = (u[1, 1] - u[2, 1]) * (u[0, 0] - u[2, 0]) + (u[2, 0] - u[1, 0]) * (u[0, 1] - u[2, 1])
        if abs(det) < 1e-6:
            continue
        a = ((u[1, 1] - u[2, 1]) * (gx - u[2, 0]) + (u[2, 0] - u[1, 0]) * (gy - u[2, 1])) / det
        b = ((u[2, 1] - u[0, 1]) * (gx - u[2, 0]) + (u[0, 0] - u[2, 0]) * (gy - u[2, 1])) / det
        inside = (a > -0.06) & (b > -0.06) & (a + b < 1.06)
        on[y0:y1, x0:x1] |= inside
        p[y0:y1, x0:x1][inside] = (a[..., None] * q["v"][f[0]] + b[..., None] * q["v"][f[1]] + (1 - a - b)[..., None] * q["v"][f[2]])[inside]
    on &= box
    far = np.full((size, size), 1.0, np.float32)
    far[on] = cKDTree(rim).query(p[on])[0]
    band = soft(0.0165 - far, 0.0, 0.0015)
    round_ = np.arctan2(p[..., 0], p[..., 2] + 0.05)
    rib = np.sin(round_ * 330)
    seam = np.exp(-((far - 0.0165) / 0.0011) ** 2)
    m = blur(on.astype(np.float32), size // 1024)[..., None]
    jersey = SHIRT * (1 + 0.14 * value_noise(p * 45, 3) + 0.05 * rib * band - 0.45 * seam)[..., None]
    c = c * (1 - m) + jersey * m
    high = (0.00022 * rib * band + 0.0009 * band - 0.0007 * seam + 0.00025 * value_noise(p * 30, 9)).astype(np.float32)
    dot = 0.6 / size                                       # how much of the body a dot covers there, about
    gy, gx = np.gradient(blur(high, 1))
    bump = np.dstack([-gx / dot, gy / dot, np.ones_like(gx)])
    bump /= np.linalg.norm(bump, axis=-1, keepdims=True)
    n4[..., :3] = n4[..., :3] * (1 - m) + (bump * 0.5 + 0.5) * m
    n4[..., 3:] = n4[..., 3:] * (1 - m) + 0.10 * m
    tag(c, n4)
    c4[..., :3] = screen(np.clip(c, 0, 1))
    for end, a in (("_c", c4), ("_n", n4)):
        cloth.write(OWN + end, a)
    shutil.copy2(os.path.join(cloth.PLAIN, SUIT + "_h.npy"), os.path.join(cloth.PLAIN, OWN + "_h.npy"))      # the shape follows the same folds (cloth.shape)


def dull(g, i):
    """As rough as the other clothes of the disc: otherwise the lamps lie on them like a veil."""
    g.doc["materials"][i]["pbrMetallicRoughness"]["roughnessFactor"] = 0.85
    return i


def main():
    g = people.File(os.path.join(OUT, "faces", "engineer.glb"))
    d = g.doc
    prims = d["meshes"][0]["primitives"]
    names = [hair.what(g, i) for i in range(len(prims))]
    k = next(i for i, n in enumerate(names) if "walter_legs" in n)
    paw = next(i for i, n in enumerate(names) if n.strip().endswith("None") or "hand" in n.lower())
    q = hair.part(g, k)
    q["v"] = q["v"].astype(float)
    shirt = shirt_of(q)
    v = q["v"][shirt]
    v[:, 1] -= 0.010 + 0.010 * soft(v[:, 2], -0.09, -0.01)      # a round neck lies lower than a rolled one, most of all in front
    q["v"][shirt] = v
    picture(q, shirt, rim_of(q, shirt))
    prims[k] = put(g, q, dull(g, material(g, "slot1 " + OWN, OWN)))
    ball = next(i for i, n in enumerate(names) if "walter_eye" in n)
    prims[ball] = dict(prims[ball], material=material(g, "slot0 siler_eye", "siler_eye"))      # looks.gd gives it his colour
    hands, title = boy.hands(g, "walter", 1.0)
    prims[paw] = put(g, hands, dull(g, material(g, "slot3 siler_hands", title)))
    os.makedirs(os.path.join(OUT, "faces"), exist_ok=True)
    path = os.path.join(OUT, "siler.glb")
    g.write(path + ".new")
    shutil.copy2(path + ".new", os.path.join(OUT, "faces", "siler.glb"))
    os.replace(path + ".new", path)
    print("siler: %d corners of the shirt, hands of %d triangles" % (shirt.sum(), len(hands["f"])), flush=True)


if __name__ == "__main__":
    main()
