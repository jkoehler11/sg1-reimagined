#!/usr/bin/env python3
"""Jacob Carter, who carries the Tok'ra Selmak, made as fine as the others: rounder clothes, each stuff with its own relief, hands with fingers, and a figure that
newhead.py can give a head to.

    .venv/bin/python tools/jacob.py        after enhance.py and people.py; then newhead.py selmak

His face on the disc has no bones, so his mouth never moved, and his head is one of 720 triangles. The clothes keep their shape, divided twice, and the colours of
the original; what the original only paints (the cracks of the leather, the braid, the quilting, the wrapped collar) gets a height, and cloth.py adds the folds.
The hands are Jackson's, laid on his own bones. Writes content/people/selmak.glb and jacob_dress, jacob_limbs.
"""
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, label
from scipy.spatial import cKDTree

import room
import boy
import cloth
import hair
import people
import shape
from faces import OUT, bumps, put, value_noise
from newskin import material
from people import HERE, blur, linear, screen
from shape import bell, soft

SIZE = boy.SIZE
LIGHT = np.array([0.2126, 0.7152, 0.0722], np.float32)
COLLAR = np.array([0.150, 0.150, 0.112], np.float32)      # grey-green, wound round the neck
HAND = 1.0


def picture(name):
    a = Image.open(os.path.join(HERE, "content/hd", name + "_c.png")).convert("RGB")
    return linear(np.asarray(a.resize((SIZE, SIZE), Image.LANCZOS)).astype(np.float32) / 255).astype(np.float32)


def cracks(p, cell, seed):
    """Old leather: plates of about cell metres, 0 in the cracks between them and 1 on them; and how much each plate differs."""
    rng = np.random.default_rng(seed)
    low = p.min(0) - 2 * cell
    here = np.unique(((p[::3] - low) / cell).astype(np.int64), axis=0)      # only the cells that the hide passes through, and those beside them
    near = np.stack(np.meshgrid(*[[-1, 0, 1]] * 3, indexing="ij"), -1).reshape(-1, 3)
    grid = np.unique((here[:, None] + near[None]).reshape(-1, 3), axis=0)
    seeds = low + (grid + 0.5 + rng.uniform(-0.48, 0.48, grid.shape)) * cell
    bent = p + 0.16 * cell * np.stack([value_noise(p / cell * 2.6, seed + i) for i in range(3)], -1)
    d, i = cKDTree(seeds).query(bent.astype(np.float32), k=2, workers=6)
    edge = (d[..., 1] - d[..., 0]) / cell
    return soft(edge, 0.03, 0.17).astype(np.float32), rng.random(len(seeds))[i[..., 0]].astype(np.float32)


def even(c, where, much):
    """Takes out slow light and shadow that the original painted in; the game lights cloth itself."""
    w = where.astype(np.float32)
    light = c @ LIGHT
    slow = blur(light * w, SIZE // 70) / (blur(w, SIZE // 70) + 1e-3)
    usual = np.median(light[where])
    return c * np.where(where, np.clip(usual / np.maximum(slow, 1e-3), 0.35, 4.5) ** much, 1.0)[..., None].astype(np.float32)


def write(title, c, h, p, on, stiff, shine):
    """Colour with the kind of stuff in its alpha (1 cloth that folds, 0.5 leather, 0 what is hard), and bumps with the shine in theirs."""
    near = distance_transform_edt(~on, return_distances=False, return_indices=True)
    n = bumps(p, h, on)
    pick = lambda a: a[near[0], near[1]]
    os.makedirs(cloth.PLAIN, exist_ok=True)
    for end, a in (("_c", np.dstack([screen(np.clip(pick(c), 0, 1)), pick(stiff)])), ("_n", np.dstack([pick(n) * 0.5 + 0.5, pick(shine)]))):
        for d in (OUT, cloth.PLAIN):
            Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(d, title + end + ".png"), compress_level=1)


def dress(q):
    p, on = boy.lay(q)
    print("dress: laid out", flush=True)
    c = picture("TokraTex.utx.Selmak_Torso")
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
    box = lambda x0, y0, x1, y1: (x > x0) & (x < x1) & (y > y0) & (y < y1)
    light = c @ LIGHT
    red = blur(c[..., 0], 3) / (blur(c[..., 1], 3) + 1e-4)
    # which stuff lies where
    braid = blur(((red > 1.75) & (light < 0.13) & box(0.0, 0.03, 0.70, 0.47)).astype(np.float32), 6) > 0.42
    piece, _ = label(braid)
    big = np.bincount(piece.ravel()) > (SIZE // 32) ** 2      # shadows in the folds have its colour as well, but are small
    braid &= big[piece]
    belt = box(0.0, 0.465, 0.70, 0.52) & (red > 1.3)
    collar = box(0.02, 0.0, 0.33, 0.21) & (p[..., 1] > 0.592 - 0.10 * soft(p[..., 2], 0.03, 0.12)) & (red < 1.45) | box(0.45, 0.0, 0.62, 0.125) & (red < 1.45)
    collar = (blur(collar.astype(np.float32), 8) > 0.5) & ~braid
    quilt = blur((box(0.795, 0.09, 0.955, 0.65) & (red < 1.22)).astype(np.float32), 8) > 0.5
    boots = box(0.28, 0.76, 1.0, 1.0) & (p[..., 1] < -0.5)
    yellow = ((box(0.0, 0.05, 0.70, 0.46) | box(0.70, 0.0, 1.0, 0.72)) & ~braid & ~belt & ~collar & ~quilt)
    worn = (y > 0.47) & ~belt & ~boots & (x < 0.72)
    left = soft(p[..., 0], 0.015, 0.035) * soft(p[..., 1], 0.36, 0.42)      # his left breast and shoulder: old hide, cracked like dry ground
    for one, much in ((yellow & on, 0.55), (quilt & on, 0.6), (worn & on, 0.45), (boots & on, 0.35), (braid & on, 0.25)):
        if one.any():
            c = even(c, one, much)
    light = c @ LIGHT
    fine = light - blur(light, 10)
    h = np.zeros((SIZE, SIZE), np.float32)
    grain = value_noise(p * 700, 3) * 0.5 + value_noise(p * 1500, 4) * 0.5
    # hide: small wrinkles from the picture, and the cracks
    hide = (yellow & on).astype(np.float32)
    plate, differs, small, differs2 = (np.ones((SIZE, SIZE), np.float32) * k for k in (1, 0.5, 1, 0.5))
    where = yellow & on
    small[where], differs2[where] = cracks(p[where], 0.0042, 9)
    where &= left > 0.01
    plate[where], differs[where] = cracks(p[where], 0.0125, 5)
    c = c * (1 + hide[..., None] * (left[..., None] * ((plate - 1) * 0.55 + (differs - 0.5) * 0.30)[..., None] + ((small - 1) * 0.16 * (1 - left) + (differs2 - 0.5) * 0.10)[..., None]))
    h += hide * (left * (plate - 1) * 0.0011 + (small - 1) * 0.00028 + np.clip(fine * 5, -1, 1) * 0.0003 + grain * 0.00004)
    print("dress: hide", flush=True)
    # the braid: each strand is round
    m = braid.astype(np.float32)
    inside = np.clip(distance_transform_edt(braid) / (SIZE * 0.010), 0, 1)
    c = c * (1 - m[..., None]) + np.array([0.205, 0.080, 0.043], np.float32) * np.clip(light / 0.052, 0.12, 2.1)[..., None] ** 0.85 * m[..., None]
    h += m * (0.0042 * np.sqrt(inside) + np.clip((light - 0.05) * 14, -1, 1) * 0.0010 + grain * 0.00005)
    # the belt
    m = belt.astype(np.float32)
    h += m * (0.0020 + np.clip(fine * 9, -1, 1) * 0.0006)
    # the quilt on his right shoulder: the painted lines are the stitching
    m = quilt.astype(np.float32)
    line = np.clip((blur(light, 26) - blur(light, 2)) / 0.055, 0, 1)
    puff = blur(1 - line, 14)
    c = c * (1 - m[..., None]) + (np.array([0.205, 0.172, 0.108], np.float32) * (0.86 + 0.25 * puff + 0.05 * grain - 0.55 * line)[..., None]) * m[..., None]
    h += m * (0.0030 * puff - 0.0012 * line + 0.00006 * np.sin(p[..., 1] * 5200) * np.sin(p[..., 2] * 5200))
    # the collar: a strip of cloth wound round the neck
    m = collar.astype(np.float32)
    around = np.arctan2(p[..., 0], p[..., 2] + 0.02)
    turn = (p[..., 1] + 0.010 * np.sin(around + 0.6) + 0.004 * value_noise(p * 24, 6)) / 0.0165
    wound = np.abs(np.mod(turn, 1) - 0.35)
    over = soft(np.mod(turn, 1), 0.0, 0.16) * (1 - 0.35 * np.mod(turn, 1))
    weave = np.sin(p[..., 1] * 4200) * np.sin(around * 260)
    c = c * (1 - m[..., None]) + (COLLAR * (0.70 + 0.42 * over + 0.05 * weave + 0.10 * value_noise(p * 60, 8))[..., None]) * m[..., None]
    h += m * (0.0030 * over + 0.0008 * value_noise(p * [30, 160, 30], 7) + 0.00006 * weave)
    # the tunic below, torn and washed; and the boots
    m = (worn | boots).astype(np.float32)
    thread = np.sin(p[..., 0] * 3600) * np.sin(p[..., 1] * 3600)
    c = c * (1 + m[..., None] * (0.07 * value_noise(p * 35, 11) + 0.05 * value_noise(p * 160, 12) + 0.03 * thread)[..., None])
    h += m * (np.clip(fine * 6, -1, 1) * 0.0006 + 0.00007 * thread + 0.00025 * value_noise(p * 160, 12))
    dust = np.clip((-0.70 - p[..., 1]) / 0.2, 0, 1)[..., None] * 0.35 * boots[..., None]
    c = c * (1 - dust) + np.array([0.17, 0.125, 0.08], np.float32) * dust
    stiff = np.where(braid | belt, 0.0, np.where(yellow | quilt | boots, 0.5, 1.0)).astype(np.float32)
    shine = np.where(braid | belt, 0.50, np.where(yellow | boots, 0.30, 0.14)).astype(np.float32) + 0.05 * grain
    print("shares of the picture:", {k: round(float((a & on).sum() / on.sum()), 3) for k, a in dict(braid=braid, belt=belt, collar=collar, quilt=quilt, hide=yellow, tunic=worn, boots=boots).items()})
    write("jacob_dress", c, h.astype(np.float32), p, on, blur(stiff, 2), blur(shine.astype(np.float32), 1))


def limbs(q):
    p, on = boy.lay(q)
    c = picture("TokraTex.utx.Selmak_Face")
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) / SIZE
    light = c @ LIGHT
    red = blur(c[..., 0], 3) / (blur(c[..., 1], 3) + 1e-4)
    cuff = (y > 0.405) & (y < 0.515) & (red > 1.32)
    cuff = blur(cuff.astype(np.float32), 8) > 0.5
    cord = blur(((y > 0.78) & (red > 1.62)).astype(np.float32), 4) > 0.5
    plain = ~cuff & ~cord
    c = even(even(c, plain & (y < 0.52) & on, 0.75), plain & (y >= 0.52) & on, 0.75)
    light = c @ LIGHT
    fine = light - blur(light, 10)
    thread = np.sin(p[..., 0] * 3600 + p[..., 2] * 3600) * np.sin(p[..., 1] * 3600)
    m = plain.astype(np.float32)
    c = c * (1 + m[..., None] * (0.09 * value_noise(p * 30, 21) + 0.05 * value_noise(p * 170, 22) + 0.04 * thread)[..., None])
    h = m * (0.00007 * thread + 0.00022 * value_noise(p * 170, 22) + np.clip(fine * 6, -1, 1) * 0.0004)
    h += cuff * (0.0022 + np.clip(fine * 9, -1, 1) * 0.0008) + cord * 0.0028 * np.sqrt(np.clip(distance_transform_edt(cord) / (SIZE * 0.006), 0, 1))
    stiff = np.where(cuff | cord, 0.0, 1.0).astype(np.float32)
    shine = np.where(cuff | cord, 0.45, 0.13).astype(np.float32)
    write("jacob_limbs", c, h.astype(np.float32), p, on, blur(stiff, 2), blur(shine, 1))


def main():
    g = people.File(os.path.join(HERE, "content/characters/selmak.glb"))
    d = g.doc
    names, _ = boy.rest(g)
    arms, trunk, top = (hair.part(g, k) for k in range(3))
    # hands go, by the bones that carry them and by where they lie on the picture
    skin = (arms["t"][:, 0] % 1 < 0.47) & (arms["t"][:, 1] % 1 > 0.5)
    sleeves = people.take_faces(arms, ~skin[arms["f"]].all(1))
    at = parts_of(top)
    b = np.bincount(at[top["f"][:, 0]], minlength=len(top["v"]))      # how many triangles each piece has: the eyes have few
    balls = people.take_faces(top, b[at[top["f"][:, 0]]] < 60)
    head = people.take_faces(top, b[at[top["f"][:, 0]]] >= 60)
    first, second = trunk, sleeves
    clothes = boy.finer(boy.together([first, second]))
    of = np.tile(np.arange(len(first["f"]) + len(second["f"])) >= len(first["f"]), 16)
    coat, rest = people.take_faces(clothes, ~of), people.take_faces(clothes, of)
    head = boy.finer(head)
    paws, title = boy.hands(g, "jackson", HAND)
    d["materials"][0]["name"], d["materials"][1]["name"], d["materials"][2]["name"] = "slot0 jacob_old", "slot1 jacob_old", "slot2 jacob_head"
    prims = [put(g, coat, material(g, "slot3 jacob_dress", "jacob_dress")), put(g, rest, material(g, "slot4 jacob_limbs", "jacob_limbs")),
             put(g, paws, material(g, "slot5 jacob_hands", title)), put(g, head, 2)]
    bone, eyes, one = names.index("bip01 head"), [], []
    for side in (1, -1):
        v = balls["v"][balls["f"]].reshape(-1, 3)
        v = v[v[:, 0] * side > 0]
        m = [(v[:, 0].min() + v[:, 0].max()) / 2, (v[:, 1].min() + v[:, 1].max()) / 2, v[:, 2].max()]
        one.append(m)
    # both eyes as high and as far from the middle
    wide, high, front = (one[0][0] - one[1][0]) / 2, (one[0][1] + one[1][1]) / 2, max(one[0][2], one[1][2])
    middle = (one[0][0] + one[1][0]) / 2
    for side in (1, -1):
        v, n, t, f, light = shape.ball(np.array([middle + side * wide, high, front - 0.0153]), 0.0153, (0.005, -0.005, -0.0145, 0.0145, side))
        eyes.append({"v": v, "n": n, "t": t, "f": f, "j": np.repeat([[bone, 0, 0, 0]], len(v), 0), "w": np.repeat([[1.0, 0, 0, 0]], len(v), 0)})
    e = boy.together(eyes)
    e = people.take_faces(e, (e["v"][:, 2] > e["v"][:, 2].max() - 0.02)[e["f"]].all(1))
    prims.append(put(g, e, material(g, "slot6 jacob_eye", "jacob_eye"), np.ones((len(e["v"]), 4))))
    d["meshes"][0]["primitives"] = prims
    with ProcessPoolExecutor(room.workers(2, 3.5)) as pool:                  # up to three gigabytes each
        for one_ in [pool.submit(dress, coat), pool.submit(limbs, rest)]:
            one_.result()
    path = os.path.join(OUT, "selmak.glb")
    g.write(path + ".new")
    os.replace(path + ".new", path)
    print("jacob: eyes at", np.round(one, 4).tolist(), "; triangles", [len(k["f"]) for k in (coat, rest, paws, head, e)])
    with ProcessPoolExecutor(room.workers(2, 7.5)) as pool:
        list(pool.map(cloth.dress, ("jacob_dress", "jacob_limbs")))


def parts_of(q):
    """Which piece each corner belongs to, whatever the picture is cut into."""
    key = np.unique(np.round(q["v"] * 20000).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    f, low = key[q["f"]], np.arange(key.max() + 1)
    while True:
        least, new = low[f].min(1), low.copy()
        for k in range(3):
            np.minimum.at(new, f[:, k], least)
        if (new == low).all():
            return low[key]
        low = new


if __name__ == "__main__":
    main()
