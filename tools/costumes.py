#!/usr/bin/env python3
"""Cloth, armour and hair for the people, into content/people: run after people.py.

    .venv/bin/python tools/costumes.py

Uniforms: matte olive ripstop, black nylon vests, stitched seams, real metal at the buckles. Jaffa: silver plates with gold edges over dark mail,
as the armour of the series was painted. Carter's hair becomes strands. The alpha of a picture says what it is made of:
uniforms 1 ripstop, 0.5 nylon and leather, 0 metal and patches; Jaffa 1 metal, 0.5 mail, 0 cloth, leather and skin.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import room
import people
from people import HERE, blur, linear, screen

OUT = os.path.join(HERE, "content/people")
LIGHT = [0.2126, 0.7152, 0.0722]
OLIVE = np.array([0.058, 0.064, 0.034])                    # linear, faded olive drab
BLACK = np.array([0.019, 0.019, 0.020])


def load(name, end="_c"):
    return np.asarray(Image.open(os.path.join(HERE, "content/hd", name + end + ".png")).convert("RGB" if end == "_c" else "RGBA")).astype(np.float64) / 255


def save(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), compress_level=1)


def soft(a, low, high):
    return np.clip((a - low) / (high - low), 0, 1)


def tile_normal(h, strong):
    x = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strong
    y = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strong
    n = np.dstack([-x, y, np.ones_like(h)])                # green up, as in the other pictures
    return n / np.linalg.norm(n, axis=2, keepdims=True)


def tile(name, h, strong, rough, dark=0.5):
    n = tile_normal(h, strong)
    shade = 1 - dark * (1 - (h - h.min()) / (h.max() - h.min()))
    save(name, np.dstack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, rough * np.ones_like(h), shade]))


def weaves():
    n = 1024
    y, x = np.mgrid[0:n, 0:n] / n
    rng = np.random.default_rng(5)
    uneven = np.asarray(Image.fromarray(rng.random((64, 64)).astype(np.float32), "F").resize((n, n), Image.BICUBIC))
    # ripstop: a plain weave with a thicker thread at every twelfth
    many = 96
    over = (np.floor(x * many) + np.floor(y * many)) % 2
    up, across = np.abs(np.sin(np.pi * x * many)), np.abs(np.sin(np.pi * y * many))
    h = np.where(over > 0, up ** 0.6 * (0.55 + 0.45 * across), across ** 0.6 * (0.55 + 0.45 * up))
    rib = np.maximum(np.exp(-((np.floor(x * many) % 12) - 0.5) ** 2 / 0.4), np.exp(-((np.floor(y * many) % 12) - 0.5) ** 2 / 0.4))
    tile("ripstop", h * 0.6 + rib * h * 0.2 + uneven * 0.15, 2.6, 0.86, 0.32)
    # nylon of a vest: coarse, two threads over two
    many = 56
    a, b = np.floor(x * many), np.floor(y * many)
    over = ((a + b) % 4) < 2
    up, across = np.abs(np.sin(np.pi * x * many)), np.abs(np.sin(np.pi * y * many))
    h = np.where(over, up ** 0.5 * (0.5 + 0.5 * across), across ** 0.5 * (0.5 + 0.5 * up))
    tile("nylon", h + uneven * 0.2, 3.4, 0.7, 0.5)
    # mail: rings that hang in each other
    many, h = 12, np.full((n, n), -1.0)                    # every ring through four others, the rows leaning against each other in turn
    for row in range(-1, 3):
        for col in range(-1, 3):
            cy = (y * many) % 1 * 2 - row - 0.5            # two rows to a step
            cx = (x * many) % 1 - col - (0.5 if row % 2 else 0.0)
            cy = cy * 0.5
            r = np.hypot(cx, cy * 1.12)
            wire = np.sqrt(np.clip(1 - ((r - 0.45) / 0.098) ** 2, 0, 1))
            lean = 1.05 * cy * (1 if row % 2 else -1) + 0.30 * cx
            h = np.where(wire > 0, np.maximum(h, 0.62 * lean + 0.42 * wire), h)
    h = np.clip((h + 0.45) / 1.25, 0, 1)
    tile("mail", blur(h, 1), 11.0, 0.34, 0.93)
    # steel from near: pits and the finest scratches, in no direction
    def cloud(r):
        a = blur(np.tile(rng.random((n, n)), (3, 3))[n - 64:2 * n + 64, n - 64:2 * n + 64], r)[64:-64, 64:-64]
        return (a - a.mean()) / a.std()
    im = Image.new("L", (n * 2, n * 2), 0)
    d = ImageDraw.Draw(im)
    for _ in range(420):
        a, b, turn, long = rng.random() * 2 * n, rng.random() * 2 * n, rng.random() * np.pi, rng.gamma(1.5, 60)
        for ox in (-2 * n, 0, 2 * n):
            for oy in (-2 * n, 0, 2 * n):
                d.line([(a + ox, b + oy), (a + ox + np.cos(turn) * long, b + oy + np.sin(turn) * long)], fill=int(rng.integers(60, 220)), width=2)
    cuts = np.asarray(im.resize((n, n), Image.BOX)).astype(float) / 255
    tile("plate", 0.045 * cloud(3) + 0.05 * cloud(9) - 0.12 * soft(cloud(2), 1.6, 2.6) - 0.16 * cuts, 1.7, 0.34, 0.12)


def pieces(mask, steps):
    """How far inside a piece each point is, up to `steps` pixels."""
    m, far = Image.fromarray((mask * 255).astype(np.uint8)), np.zeros(mask.shape)
    for _ in range(steps):
        far += np.asarray(m) > 127
        m = m.filter(ImageFilter.MinFilter(3))
    return far


def stitches(far, at, h, w):
    """A dashed thread along the edge, as light and height."""
    line = np.exp(-((far - at) / 1.3) ** 2)
    y, x = np.mgrid[0:h, 0:w]
    dash = np.sin((x + y) * 0.42) * np.sin((x - y) * 0.42)
    return line * (0.55 + 0.45 * np.sign(dash + 0.15)), np.exp(-((far - at) / 4.0) ** 2)


def uniform(name, seams):
    s = load(name)
    c = linear(s)
    light = c @ LIGHT
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    green = soft(g / np.maximum(b, 1e-4), 1.25, 1.7) * soft(g / np.maximum(r, 1e-4), 0.93, 1.02) * soft(light, 0.004, 0.009)
    hue = [blur(c[..., k], 4) for k in range(3)]             # of a neighbourhood, so that dark folds count to their cloth
    tinted = soft(hue[1] / np.maximum(hue[2], 1e-4), 1.07, 1.2) * soft(hue[1] / np.maximum(hue[0], 1e-4), 0.9, 1.0) * soft(blur(light, 4), 0.0025, 0.005)
    green = np.maximum(green, tinted)
    hy, hx = np.mgrid[0:light.shape[0], 0:light.shape[1]] / np.array(light.shape)[:, None, None]
    if "legs" in name:                                     # all of the trousers but the straps, which have no colour
        green = np.maximum(green, (hx > 0.335) * soft(np.maximum(hue[0], hue[1]) / np.maximum(hue[2], 1e-5), 1.12, 1.3) * soft(blur(light, 4), 0.0006, 0.0015))
        green = np.maximum(green, (hx > 0.35) * (hy > 0.46) * 1.0)
    if "sleeve" in name:                                   # sleeve and cuff are one plain cloth: the original's cuff is camouflage
        green = np.maximum(green, soft(blur(light, 6), 0.0008, 0.002))
    olive = np.clip(blur(green, 5) * 2 - 0.5, 0, 1)
    olive = np.maximum(olive, np.clip(blur(olive, 14) * 3 - 1.6, 0, 1) * (1 - soft(light, 0.1, 0.2)))        # and small holes
    bright = soft(light, 0.12, 0.3) * (1 - olive)
    metal = np.clip(blur(bright, 1) * 1.5, 0, 1)
    patch = np.zeros_like(light)
    h, w = light.shape
    y, x = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    if "torso" in name:
        spots = [(0.449, 0.166, 0.044), (0.267, 0.55, 0.045)] if "oneill" in name else [(0.401, 0.172, 0.044), (0.255, 0.556, 0.045)]
        for px, py, pr in spots:
            patch = np.maximum(patch, 1 - soft(np.hypot(x - px, y - py), pr * 0.96, pr * 1.04))
    olive, metal = olive * (1 - patch), metal * (1 - patch)
    dark = (1 - olive) * (1 - metal) * (1 - patch)
    out = c.copy()
    # olive: the folds stay as a hint, the painted light and the streaks of the enlarging go
    slow = blur(light * olive, 40) / (blur(olive, 40) + 1e-3)
    folds = np.clip(blur(light, 4) / np.maximum(slow, 1e-4), 0.35, 1.9) ** 0.42
    fade = np.clip(slow / np.median(slow[olive > 0.8]), 0.5, 1.6) ** 0.22
    out = out * (1 - olive[..., None]) + (OLIVE * (folds * fade)[..., None]) * olive[..., None]
    # black: neutral, a little worn where it is painted lighter
    wear = np.clip(light / max(np.median(light[dark > 0.8]), 2e-3), 0.3, 4.0) ** 0.45
    brown = soft(r / np.maximum(b, 1e-4), 1.5, 2.6)[..., None]
    base = BLACK * (1 + 0.5 * brown)                      # belt and loops too: the original paints them brown
    out = out * (1 - dark[..., None]) + base * wear[..., None] * dark[..., None]
    # buckles, snaps and eyelets are black in the series, nothing on this kit shines
    out = np.where(metal[..., None] > 0, out * (1 - metal[..., None]) + np.clip(c * 0.07 + 0.012, 0, 0.07) * metal[..., None], out)
    n = load(name, "_n")
    if seams:
        far = pieces(blur((light > 0.0035).astype(float), 2) > 0.5, 26)
        thread, dip = stitches(far, 11, h, w)
        second, dip2 = stitches(far, 18, h, w)
        thread, dip = np.maximum(thread, second) * olive, np.maximum(dip, dip2) * olive
        out *= (1 - 0.25 * dip)[..., None]
        out += OLIVE * (thread * 0.6)[..., None]
        rise = thread * 1.2 - dip
        n[..., 0] += -(np.roll(rise, -1, 1) - np.roll(rise, 1, 1)) * 0.35
        n[..., 1] += (np.roll(rise, -1, 0) - np.roll(rise, 1, 0)) * 0.35
    if "packs" in name:                                    # the caps: rows of stitches round the peak
        for box in [(0.0, 0.875, 0.17, 1.0), (0.315, 0.705, 0.47, 0.85)]:
            x0, y0, x1, y1 = (int(v * w) for v in box)
            cut = slice(y0, y1), slice(x0, x1)
            far = pieces(olive[cut] > 0.5, 110)
            rows = np.zeros_like(far)
            for at in range(8, 110, 13):
                rows = np.maximum(rows, stitches(far, at, *far.shape)[0])
            out[cut] = out[cut] * (1 - 0.18 * rows[..., None]) + OLIVE * 0.35 * rows[..., None]
            n[cut][..., 1] += (np.roll(rows, -1, 0) - np.roll(rows, 1, 0)) * 0.3
    streaks = np.dstack([blur(n[..., k], 3) for k in range(3)])
    for k in range(3):                                     # fine streaks in the bump map too
        n[..., k] = n[..., k] * (1 - olive * 0.75) + streaks[..., k] * olive * 0.75 if not seams else n[..., k]
    if name.endswith("oneill_torso"):
        # the collar of some runs over the edge of its piece: cloth there too
        from scipy.ndimage import binary_opening, distance_transform_edt, label
        cloth = olive > 0.6
        other = binary_opening((light > 0.0042) & ~cloth, iterations=max(w // 700, 1)) | (patch > 0.5)
        parts, _ = label(other)
        other &= np.bincount(parts.ravel())[parts] > 0.004 * w * h        # specks of the painting are no cloth
        near, far = distance_transform_edt(~cloth) / w, distance_transform_edt(~other) / w
        gap = ((near < 0.075) & (near < far) & (y < 0.60) & ((x < 0.31) | (x > 0.74)) | (x > 0.075) & (x < 0.31) & (y < 0.168)) & ~other
        gap = np.clip(blur(gap.astype(float), 1), 0, 1) * (1 - olive)
        weave = 0.94 + 0.08 * blur(np.random.default_rng(5).random(light.shape), 9)
        out = out * (1 - gap[..., None]) + OLIVE * weave[..., None] * gap[..., None]
        for k, v in enumerate((0.5, 0.5, 1.0)):
            n[..., k] = n[..., k] * (1 - gap) + v * gap
        olive, dark = np.maximum(olive, gap), dark * (1 - gap)
        # buckles: the photo of one becomes plain plastic with rounded edges and two slots
        x0, x1, y0, y1 = 0.757, 0.876, 0.794, 0.864
        at = (x > x0) & (x < x1) & (y > y0) & (y < y1)
        u, v = (x - x0) / (x1 - x0), (y - y0) / (y1 - y0)
        rim = np.minimum(np.minimum(u, 1 - u) * (x1 - x0), np.minimum(v, 1 - v) * (y1 - y0)) / 0.007
        high = soft(rim, 0, 1) - 0.8 * sum(soft(0.13 - np.abs(u - a), 0, 0.04) * soft(0.3 - np.abs(v - 0.5), 0, 0.06) for a in (0.28, 0.72))
        high = blur(np.where(at, high, 0), 2)
        flat = np.dstack([(np.roll(high, 1, 1) - np.roll(high, -1, 1)) * 0.9 + 0.5, (np.roll(high, -1, 0) - np.roll(high, 1, 0)) * 0.9 + 0.5, np.ones_like(high)])
        n[..., :3] = np.where(at[..., None], flat, n[..., :3])
        out = np.where(at[..., None], 0.02 + 0.012 * high[..., None], out)
        olive, dark, patch = np.where(at, 0, olive), np.where(at, 0, dark), np.where(at, 0, patch)
    save(name + "_c", np.dstack([screen(out), olive + 0.5 * dark + 0.25 * patch]))
    save(name + "_n", n)
    print("%s: %.0f%% olive, %.0f%% black, %.1f%% metal" % (name, olive.mean() * 100, dark.mean() * 100, metal.mean() * 100))


def glove(name):
    """The skin in the glove's cut-out gets the tone of the fingers."""
    c = linear(load(name))
    light = c @ LIGHT
    bare = blur(soft(c[..., 0] / np.maximum(c[..., 2], 1e-4), 1.25, 1.6) * soft(light, 0.05, 0.12), 2)
    level = np.clip(light / max(np.median(light[bare > 0.8]), 1e-3), 0.4, 1.8) ** 0.6
    tone = np.array([1.52, 0.91, 0.58]) * 0.165
    save(name + "_c", screen(np.clip(c * 1.3 + 0.006, 0, 1) * (1 - bare[..., None]) + tone * (level * bare)[..., None]))


def armour(name, head):
    c = linear(load(name))
    light = c @ LIGHT
    h, w = light.shape
    y, x = np.mgrid[0:h, 0:w] / np.array([h, w])[:, None, None]
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    teal = soft(np.minimum(g, b * 1.6) / np.maximum(r, 1e-4), 1.15, 1.5) * soft(light, 0.05, 0.16)
    skin = np.zeros_like(light)
    if head:
        skin = np.asarray(Image.open(os.path.join(OUT, name + "_c.png")).getchannel("A").resize((w, h))).astype(float) / 255
        c0 = linear(np.asarray(Image.open(os.path.join(OUT, name + "_c.png")).convert("RGB")).astype(float) / 255)
        warm = soft(r / np.maximum(b, 1e-4), 1.4, 1.75) * soft(r / np.maximum(g, 1e-4), 1.1, 1.25) * soft(light, 0.002, 0.006)
        close = np.clip(blur(np.maximum(warm, skin), 5) * 2.2 - 0.6, 0, 1)
        face = 1 - soft(np.hypot((x - 0.56) / 0.17, (y - 0.475) / 0.125), 0.92, 1.04)
        skin = np.maximum(np.maximum(skin, close), face)
        whole = np.clip(blur(skin, 3), 0, 1)                # one even tone, without the panels of painted light
        l0 = c0 @ LIGHT
        slow = blur(l0 * whole, 45) / (blur(whole, 45) + 1e-3)
        near = blur(l0 * whole, 12) / (blur(whole, 12) + 1e-3)
        even = np.clip(np.median(slow[skin > 0.9]) / np.maximum(near, 1e-3), 0.5, 1.8) ** 0.6
        c0 = c0 * (1 + (even - 1) * whole)[..., None]
        soft_part = np.maximum(skin, (x < 0.56) * (y > 0.17) * (y < 0.43) * 1.0)       # the cap
        soft_part = np.maximum(soft_part, (x >= 0.56) * (x < 0.75) * (y > 0.31) * (y < 0.43) * 1.0)
        soft_part = np.maximum(soft_part, (x > 0.68) * (y < 0.2) * 1.0)                 # the eye
        mail = np.zeros_like(light)
    else:
        c0 = c
        soft_part = soft(r - np.maximum(g, b) * 1.35, 0.0, 0.05) * ((x > 0.67) * (x < 0.82) * (y > 0.5) * (y < 0.68))
        soft_part = np.maximum(soft_part, blur(((x > 0.72) * (y > 0.45) * (y < 0.82) * (light < 0.02)).astype(float), 2) * 0)
        mail = (x < 0.47) * (y < 0.5) * soft(1 - blur(soft(light, 0.12, 0.3), 5), 0.55, 0.8)
        mail = blur(mail * 1.0, 1)
    plate = np.clip(1 - soft_part - mail, 0, 1)
    slow = blur(light, 24)
    form = np.clip(light / np.maximum(slow, 1e-4), 0.25, 2.2) ** 0.55
    level = np.clip(slow / 0.09, 0.35, 1.7) ** 0.35
    silver = np.array([0.47, 0.475, 0.485]) * (form * level)[..., None]
    gold = np.array([0.78, 0.5, 0.17]) * np.clip(form, 0.6, 1.4)[..., None]
    edge = np.clip(blur(teal, 1) * 1.3, 0, 1)[..., None]
    metal = np.clip(silver * (1 - edge) + gold * edge, 0.02, 0.9)
    grime = soft(slow - light, 0.0, 0.05)[..., None]
    metal *= 1 - 0.45 * grime
    links = np.array([0.13, 0.133, 0.14]) * level[..., None]
    out = c0 * soft_part[..., None] + metal * plate[..., None] + links * mail[..., None]
    save(name + "_c", np.dstack([screen(out), plate + 0.5 * mail]))
    print("%s: %.0f%% plate, %.0f%% mail, %.0f%% gold" % (name, plate.mean() * 100, mail.mean() * 100, (edge[..., 0] * plate).mean() * 100))


def strands():
    """The picture of the hair: eight locks side by side, roots at the top."""
    n = 1024
    rng = np.random.default_rng(11)
    colour, cover, high = np.zeros((n, n, 3)), np.zeros((n, n)), np.zeros((n, n))
    y = np.arange(n) / n
    for lock in range(8):
        left = lock * n // 8 + 6
        wide = n // 8 - 12
        for _ in range(150):
            root = rng.random()
            tip = np.clip(0.5 + (root - 0.5) * rng.uniform(0.35, 1.0) + rng.normal(0, 0.06), 0, 1)
            long = rng.uniform(0.5, 1.0)
            wave = rng.normal(0, 0.03) * np.sin(y * rng.uniform(3, 7) + rng.uniform(0, 6))
            at = left + wide * np.clip(root + (tip - root) * y ** 1.4 + wave, 0, 1)
            tone = np.array([0.47, 0.345, 0.185]) * rng.uniform(0.4, 1.4) * (1 + rng.normal(0, 0.05, 3))
            up = rng.random()
            for dx in (-1, 0, 1):
                xs = np.clip((at + dx).astype(int), 0, n - 1)
                part = np.clip((long - y) / 0.12, 0, 1) * (1.0 if dx == 0 else 0.55)
                rows = np.arange(n)
                win = (up * part > high[rows, xs]) & (part > 0.05)
                shade = (0.5 + 0.5 * np.clip(y / 0.25, 0, 1))[:, None]
                colour[rows[win], xs[win]] = (tone * shade)[win] * (1.0 if dx == 0 else 0.8)
                high[rows[win], xs[win]] = up * part[win]
                cover[rows, xs] = np.maximum(cover[rows, xs], part)
    known = cover > 0.02                                   # colour under the clear parts, so that edges are not dark
    weight = blur(known.astype(float), 6) + 1e-4
    spread = np.dstack([blur(colour[..., k] * known, 6) / weight for k in range(3)])
    colour = np.where(known[..., None], colour, spread)
    n_ = tile_normal(high, 1.2)
    save("carter_strands_c", np.dstack([screen(colour), cover]))
    save("carter_strands_n", np.dstack([n_ * 0.5 + 0.5, np.full((n, n), 0.45)]))


def hair():
    """Locks on the shells that the original has for Carter's hair; those stay under them, darker."""
    path = os.path.join(OUT, "carter.glb")
    g = people.File(path)
    rng = np.random.default_rng(2)
    prims = g.doc["meshes"][0]["primitives"]
    p = next(p for p in prims if "head_hair" in g.doc["materials"][p["material"]]["name"])
    raw = people.File(os.path.join(HERE, "content/characters/carter.glb"))
    q = next(q for q in raw.doc["meshes"][0]["primitives"] if "head_hair" in raw.doc["materials"][q["material"]]["name"])
    v, t, f = raw.read(q["attributes"]["POSITION"]).astype(float), raw.read(q["attributes"]["TEXCOORD_0"]).astype(float), raw.read(q["indices"]).reshape(-1, 3)
    joint = int(raw.read(q["attributes"]["JOINTS_0"])[0][np.argmax(raw.read(q["attributes"]["WEIGHTS_0"])[0])])
    middle = np.array([0.0, 0.62, -0.03])
    label = np.arange(len(v))
    for _ in range(40):
        for k in range(3):
            np.minimum.at(label, f[:, k], label[f].min(1))
    V, N, T, F = [], [], [], []
    for root in np.unique(label[f[:, 0]]):
        tri = f[label[f[:, 0]] == root]
        a, b, c = t[tri[:, 0]], t[tri[:, 1]], t[tri[:, 2]]
        det = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        top_u = t[tri].reshape(-1, 2)[:, 0].max()

        def place(u, w):
            l1 = ((u - a[:, 0]) * (c[:, 1] - a[:, 1]) - (w - a[:, 1]) * (c[:, 0] - a[:, 0])) / det
            l2 = ((b[:, 0] - a[:, 0]) * (w - a[:, 1]) - (b[:, 1] - a[:, 1]) * (u - a[:, 0])) / det
            worst = np.minimum(np.minimum(l1, l2), 1 - l1 - l2)
            i = int(np.nanargmax(np.where(np.abs(det) < 1e-9, -9, worst)))
            m1, m2 = np.clip(l1[i], 0, 1), np.clip(l2[i], 0, 1)
            return v[tri[i, 0]] * (1 - m1 - m2) + v[tri[i, 1]] * m1 + v[tri[i, 2]] * m2

        for layer in range(4):
            for u0 in np.arange(0.03, top_u, 0.085):
                u0 = min(u0 + rng.uniform(-0.03, 0.03), top_u)
                u1 = np.clip(u0 + rng.normal(0, 0.05), 0.01, top_u)
                long, off = rng.uniform(0.84, 1.16) - layer * 0.04, 0.0012 + layer * 0.0016 + rng.uniform(0, 0.0012)
                half, lock = rng.uniform(0.0055, 0.0085), rng.integers(8)
                line = np.array([place(u0 + (u1 - u0) * k / 7, min(k / 7 * long, 1.0)) for k in range(8)])
                line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4
                line[:, 1] -= max(long - 1.0, 0) * 0.11 * np.linspace(0, 1, 8)
                along = people.unit(np.gradient(line, axis=0))
                out = line - middle
                out = people.unit(out - along * np.sum(out * along, 1)[:, None])
                line = line + out * (off + 0.003 * np.linspace(0, 1, 8)[:, None] ** 2 * rng.uniform(-0.4, 1.0))
                side = np.cross(along, out)
                turn = rng.normal(0, 0.25)
                side = side * np.cos(turn) + out * np.sin(turn)
                start = sum(len(x) for x in V)
                V.append(np.concatenate([line - side * half, line + side * half]))
                N.append(np.concatenate([people.unit(out - side * 0.45), people.unit(out + side * 0.45)]))
                vs = np.linspace(0.02, 0.98, 8)
                T.append(np.concatenate([np.stack([np.full(8, lock / 8 + 0.004), vs], 1), np.stack([np.full(8, lock / 8 + 0.121), vs], 1)]))
                k = np.arange(7) + start
                F.append(np.concatenate([np.stack([k, k + 8, k + 1], 1), np.stack([k + 1, k + 8, k + 9], 1)]))
    V, N, T, F = np.concatenate(V), np.concatenate(N), np.concatenate(T), np.concatenate(F)
    J, W = np.zeros((len(V), 4), np.uint8), np.zeros((len(V), 4), np.float32)
    J[:, 0], W[:, 0] = joint, 1
    doc = g.doc
    with open(os.path.join(OUT, "carter_strands_c.png"), "rb") as fh:
        data = fh.read()
    g.blob.extend(bytes(-len(g.blob) % 4))
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(g.blob), "byteLength": len(data)})
    g.blob.extend(data)
    doc["images"].append({"name": "carter_strands", "bufferView": len(doc["bufferViews"]) - 1, "mimeType": "image/png"})
    doc["textures"].append({"source": len(doc["images"]) - 1})
    doc["materials"].append({"name": "slot8 carter_strands", "alphaMode": "MASK", "alphaCutoff": 0.4, "doubleSided": True,
                             "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.5, "baseColorTexture": {"index": len(doc["textures"]) - 1}}})
    prims.append({"attributes": {"POSITION": g.add(V.astype(np.float32), "VEC3", 34962), "NORMAL": g.add(N.astype(np.float32), "VEC3", 34962),
                                 "TEXCOORD_0": g.add(T.astype(np.float32), "VEC2", 34962), "JOINTS_0": g.add(J, "VEC4", 34962), "WEIGHTS_0": g.add(W, "VEC4", 34962)},
                  "indices": g.add(F.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963), "material": len(doc["materials"]) - 1})
    g.write(path)
    base = linear(load("sg1_tex.utx.sg1_carter_head_hair"))
    even = np.clip((base @ LIGHT) / 0.2, 0.3, 1.5) ** 0.4
    save("sg1_tex.utx.sg1_carter_head_hair_c", np.dstack([screen(np.array([0.16, 0.1, 0.045]) * even[..., None])]))
    print("Carter's hair: %d triangles" % len(F))


def main():
    old = os.path.join(HERE, "content/people/Jaffa_serpent_Tex.utx.light_serpent_head_n.png")
    if os.path.exists(old):                                 # plate.py would lay its relief on what it made the last time
        os.remove(old)
    people.skin("Jaffa_serpent_Tex.utx.light_serpent_head")        # armour() reads it, and writes over it
    with ProcessPoolExecutor(room.workers(4, 2.5)) as pool:
        jobs = [pool.submit(weaves), pool.submit(strands), pool.submit(armour, "Jaffa_serpent_Tex.utx.light_serpent_torso", False),
                pool.submit(armour, "Jaffa_serpent_Tex.utx.light_serpent_head", True)]
        jobs += [pool.submit(uniform, "sg1_tex.utx.sg1_" + n, n == "packs") for n in ["oneill_torso", "oneill_legs", "tealc_torso", "packs"]]
        jobs.append(pool.submit(uniform, "sg1_wep_tex.utx.sg1_hud_sleeve", False))
        jobs.append(pool.submit(glove, "sg1_wep_tex.utx.sg1_hud_hands_Glove"))
        for j in jobs:
            j.result()
    import cloth                                                   # folds and seams go on what was just painted
    for n in cloth.CLOTHES:
        for end in ("_c", "_n"):
            kept = os.path.join(cloth.PLAIN, n + end + ".png")
            if n.startswith("sg1_") and os.path.exists(kept):
                os.remove(kept)
    cloth.main()
    for end in ("_c", "_n"):
        kept = os.path.join(cloth.PLAIN, "Jaffa_serpent_Tex.utx.light_serpent_head" + end + ".png")
        if os.path.exists(kept):
            os.remove(kept)
    import plate                                                   # the armour of the Jaffa, whole
    plate.main()
    if len(sys.argv) < 2:                                          # "pictures" leaves the shapes alone
        hair()


if __name__ == "__main__":
    main()
