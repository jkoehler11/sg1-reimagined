"""The pictures of the new heads: called by newhead.py. The skin is that of a scan (kitskin.py), in the colour of the person; brows, lips, lashes, the lines of
age and what shows of hair are painted. The game reads them as content/people/new_NAME_head_c.png (colour, and how bare the skin is) and _n.png (relief, shine)."""
import base64
import json
import os

import numpy as np
from PIL import Image, ImageDraw

import hair
import kitskin as K
import newhead as N
from faces import FACE, OUT, Front, bumps, emblem, value_noise
from groom import CUTS
from people import blur, linear, screen, unit
from shape import bell, soft

SIZE = int(os.environ.get("FACE_SIZE", 2048))
M = N.MARKS
TINY = base64.b64decode("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==")

# light, tint, how much of the scan's differences in colour, how red; stubble; age; fine relief; lips: colour against the skin; brows: colour, thickness (m), hairs, how far from the eye (m)
SHIRT = ("oneill", "carter", "jackson", "tealc", "grey", "soldier")          # the other collars are pieces of their own
LOOK = {
    "oneill": dict(light=0.165, tint=(1.60, 0.875, 0.54), vary=0.95, red=1.15, stubble=0.7, age=1.15, relief=1.0, lips=(0.88, 0.63, 0.64), brow=((0.060, 0.043, 0.030), 0.0066, 900, 0.0), grey=0.12),
    "carter": dict(light=0.180, tint=(1.60, 0.88, 0.55), vary=0.85, red=1.35, stubble=0.0, age=0.4, relief=0.55, lips=(0.66, 0.25, 0.33), brow=((0.036, 0.023, 0.014), 0.0060, 1200, 0.0008), lash=1.0, lids=0.30, blood=0.7, spots=0.3),
    "jackson": dict(light=0.176, tint=(1.53, 0.905, 0.61), vary=0.9, red=1.0, stubble=0.55, age=0.55, relief=0.75, lips=(0.86, 0.60, 0.61), brow=((0.021, 0.0125, 0.0072), 0.0084, 1300, 0.0)),
    "tealc": dict(light=0.088, tint=(1.82, 0.80, 0.40), vary=0.75, red=0.5, stubble=0.04, age=0.45, relief=0.95, fore=0.3, lids=0.45, gloss=0.10, lips=(0.86, 0.60, 0.70), brow=((0.006, 0.0045, 0.004), 0.0066, 1500, 0.0006), slant=0.0030),
    "grey": dict(light=0.18, tint=(1.5, 0.905, 0.61), vary=0.95, red=0.9, stubble=0.7, age=0.4, relief=0.9, lips=(0.88, 0.62, 0.64), brow=((0.06, 0.034, 0.018), 0.0070, 870, -0.0010), whiskers=(0.055, 0.03, 0.016)),
    "soldier": dict(light=0.175, tint=(1.5, 0.905, 0.62), vary=0.95, red=0.9, stubble=0.65, age=0.25, relief=0.8, lips=(0.88, 0.62, 0.64), brow=((0.035, 0.021, 0.013), 0.0068, 870, 0.0)),
    "hammond": dict(light=0.140, tint=(1.78, 0.835, 0.455), vary=1.4, red=1.55, stubble=0.18, age=2.1, fore=0.8, frown=0.7, relief=1.3, lips=(0.92, 0.60, 0.57), brow=((0.165, 0.092, 0.057), 0.0072, 400, -0.0012), grey=0.3),
    "doctor": dict(light=0.192, tint=(1.55, 0.895, 0.58), vary=1.0, red=1.05, stubble=0.0, age=1.15, fore=0.45, lids=0.25, relief=1.15, lips=(0.76, 0.29, 0.31), brow=((0.024, 0.013, 0.007), 0.0060, 1200, 0.0004), slant=0.0012, lash=1.0),
    "walter": dict(light=0.190, tint=(1.56, 0.89, 0.60), vary=0.95, red=1.05, stubble=0.45, age=0.7, relief=0.95, lips=(0.88, 0.63, 0.65), brow=((0.052, 0.037, 0.027), 0.0070, 820, 0.0), grey=0.15),
    "siler": dict(light=0.150, tint=(1.68, 0.86, 0.50), vary=1.2, red=1.45, stubble=0.30, age=1.5, frown=0.5, relief=1.15, lips=(0.90, 0.60, 0.58), brow=((0.050, 0.033, 0.021), 0.0068, 800, 0.0), grey=0.15),
    "engineer": dict(light=0.19, tint=(1.49, 0.905, 0.63), vary=0.9, red=0.85, stubble=0.65, age=0.2, relief=0.75, lips=(0.88, 0.62, 0.64), brow=((0.025, 0.016, 0.011), 0.0064, 812, 0.0), whiskers=(0.018, 0.012, 0.009)),
    "shifu": dict(light=0.185, tint=(1.60, 0.885, 0.54), vary=0.45, red=0.9, stubble=0.0, age=0.0, relief=0.3, blood=0.9, lips=(0.86, 0.55, 0.57), brow=((0.040, 0.025, 0.016), 0.0058, 800, 0.0004)),
    "selmak": dict(light=0.136, tint=(1.70, 0.835, 0.465), vary=1.25, red=1.5, stubble=0.55, age=1.9, fore=2.1, lids=0.3, relief=1.3, lips=(0.90, 0.64, 0.63), brow=((0.030, 0.022, 0.017), 0.0092, 1350, 0.0), grey=0.22),
    "jaffa": dict(light=0.12, tint=(1.57, 0.875, 0.56), vary=0.6, red=0.4, stubble=0.2, age=0.35, relief=0.9, lips=(0.92, 0.66, 0.70), brow=((0.012, 0.009, 0.007), 0.0070, 812, 0.0)),
}


def save(name, a):
    a = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGBA" if a.shape[2] == 4 else "RGB").save(os.path.join(OUT, name + ".png"), compress_level=1)


def material(g, name, picture, **more):
    """The picture itself is read from content/packed by its name; here is only a dot."""
    d = g.doc
    g.blob.extend(bytes(-len(g.blob) % 4))
    d["bufferViews"].append({"buffer": 0, "byteOffset": len(g.blob), "byteLength": len(TINY)})
    g.blob.extend(TINY)
    d["images"].append({"name": picture, "bufferView": len(d["bufferViews"]) - 1, "mimeType": "image/png"})
    d["textures"].append({"source": len(d["images"]) - 1})
    d["materials"].append({"name": name, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.5, "baseColorTexture": {"index": len(d["textures"]) - 1}}, **more})
    return len(d["materials"]) - 1


def set_bone(g, joints, bone, place):
    d = g.doc
    s = d["skins"][0]
    rest = np.linalg.inv(g.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
    i = joints.index(bone)
    rest[i, :3, 3] = place
    node = s["joints"][i]
    up = next(k for k, j in enumerate(s["joints"]) if node in d["nodes"][j].get("children", []))
    d["nodes"][node]["translation"] = [float(x) for x in (np.linalg.inv(rest[up]) @ rest[i])[:3, 3]]
    s["inverseBindMatrices"] = g.add(np.linalg.inv(rest).transpose(0, 2, 1).reshape(-1, 16).astype(np.float32), "MAT4", 0)
    del d["bufferViews"][-1]["target"]


def old_paint(g, prim, q, region):
    """What the old head has there: its colour, and how bare it is. region: places (n, 3)."""
    from scipy.spatial import cKDTree
    d = g.doc
    title = d["images"][d["textures"][d["materials"][prim["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["name"]
    path = os.path.join(OUT, title + "_c.png")
    i = Image.open(path if os.path.exists(path) else os.path.join(N.HERE, "content/hd", title + "_c.png")).convert("RGBA").resize((2048, 2048), Image.BOX)
    a = np.asarray(i).astype(np.float32) / 255
    a = np.dstack([linear(a[..., :3]), a[..., 3]])
    f, v, t = q["f"], q["v"], np.mod(q["t"], 1.0000001)
    keep = (np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1) > 1e-6)
    f = f[keep]
    places, colours = [], []
    for w in [(i / 6, j / 6, (6 - i - j) / 6) for i in range(7) for j in range(7 - i)]:
        places.append(v[f[:, 0]] * w[0] + v[f[:, 1]] * w[1] + v[f[:, 2]] * w[2])
        c = t[f[:, 0]] * w[0] + t[f[:, 1]] * w[1] + t[f[:, 2]] * w[2]
        colours.append(a[np.clip((c[:, 1] * 2048).astype(int), 0, 2047), np.clip((c[:, 0] * 2048).astype(int), 0, 2047)])
    places, colours = np.concatenate(places), np.concatenate(colours)
    dist, i = cKDTree(places).query(region, k=3, workers=6)
    w = 1 / (dist + 0.0003) ** 2
    return (colours[i] * (w / w.sum(1, keepdims=True))[..., None]).sum(1), dist[:, 0]


def occlusion(v, n, f):
    """How much of the sky each corner sees, 0 to 1: from 96 sides, by the depth of points strewn over the skin."""
    k = np.arange(96) + 0.5
    up = 1 - 2 * k / 96
    round_ = k * np.pi * (1 + 5 ** 0.5)
    ways = np.c_[np.sqrt(1 - up ** 2) * np.cos(round_), up, np.sqrt(1 - up ** 2) * np.sin(round_)]
    w = np.array([(i / 5, j / 5, (5 - i - j) / 5) for i in range(6) for j in range(6 - i)])
    dots = np.concatenate([v[f[:, 0]] * a + v[f[:, 1]] * b + v[f[:, 2]] * c for a, b, c in w])
    seen, all_ = np.zeros(len(v)), np.full(len(v), 1e-6)
    p, cell, low = v + n * 0.0012, 0.0011, v.min(0) - 0.4
    for d in ways:
        a = unit(np.cross(d, [0.3, 1, 0.2] if abs(d[1]) < 0.9 else [1, 0, 0]))
        b = np.cross(d, a)
        at = lambda q: (((q - low) @ a / cell).astype(int) + 1500) * 4000 + ((q - low) @ b / cell).astype(int) + 1500
        far = np.full(4000 * 4000, -9.0, np.float32)
        order = np.argsort(dots @ d)
        far[at(dots[order])] = (dots @ d)[order]            # the last one written is the nearest
        c = np.maximum(n @ d, 0)
        seen += c * (p @ d > far[at(p)] - 0.0016)
        all_ += c
    return seen / all_


def hem(places, bare, dark, middle):
    """Where the shirt ends on the neck: height over the way round it, smooth."""
    x, y, z = places[:, 0], places[:, 1] - middle[1], places[:, 2] - middle[2] + 0.085
    low = (y < -0.085)
    cloth = low & (bare < 0.4) & dark
    if cloth.sum() < 40:
        return None
    turn = np.arctan2(x, z)
    waves = lambda t: np.stack([np.ones_like(t), np.cos(t), np.cos(2 * t), np.sin(t) * 0.2], -1)
    t, h = [], []
    for a in np.linspace(-np.pi, np.pi, 41)[:-1]:
        here = cloth & (np.abs(np.angle(np.exp(1j * (turn - a)))) < 0.12)
        if here.sum() > 6:
            t.append(a), h.append(np.percentile(y[here], 97))
    t, h = np.array(t), np.array(h)
    if len(t) < 8:
        return None
    w = np.ones(len(t))
    for _ in range(6):
        c = np.linalg.lstsq(waves(t) * w[:, None], h * w, rcond=None)[0]
        w = 1 / (1 + (np.abs(h - waves(t) @ c) / 0.004) ** 2)
    return lambda turn: waves(turn) @ c


def grown(a, size):
    a = np.asarray(a, np.float32)
    if a.shape[0] == size:
        return a
    if a.ndim == 2:
        return np.asarray(Image.fromarray(a, "F").resize((size, size), Image.BICUBIC))
    return np.dstack([np.asarray(Image.fromarray(a[..., k], "F").resize((size, size), Image.BICUBIC)) for k in range(a.shape[2])])


def brow_line(name):
    """How far the brow lies from the marks of the scans (m), from the nose outwards, and how much thicker it is: as in the pictures, or as with those who were measured."""
    of = lambda n: N.LIKE["brow_" + n][:, 1] / 1000
    if "brow_" + name in N.LIKE:
        d = of(name)
    elif N.LIKE:
        d = 0.85 * np.mean([of(k[5:]) for k in N.LIKE if k.startswith("brow_")], 0)
    else:
        return np.full(5, -0.0025), 0.0
    from likeness import BROW
    at = lambda *k: np.mean([d[BROW.index(i)] for i in k])
    low = np.array([at(55, 285), at(65, 295), at(52, 282), at(53, 283), at(46, 276)])
    top = np.array([at(107, 336), at(66, 296), at(105, 334), at(63, 293), at(70, 300)])
    return (low + top) / 2, float(np.clip((top - low).mean(), -0.001, 0.0015))


def brows(v, look, rng, middle, name=""):
    """Hair by hair, along the brow of this face."""
    root, wide, many, high = look["brow"]
    many = int(many * 0.8)
    lower, thicker = brow_line(name)
    wide += thicker
    f = Front(middle)
    for side, ids in ((1, M[22:27]), (-1, M[21:16:-1])):
        line = K.curve(v[ids][:, :2] + [0, -0.0018 + high], 24)
        # the marks sit on a plucked arch: less of it, least for men, and the end falls less
        chord = line[:1] + (line[-1:] - line[:1]) * np.linspace(0, 1, len(line))[:, None] * [1, 0.55]
        line[:, 1] = chord[:, 1] + (line[:, 1] - chord[:, 1]) * (0.8 if look.get("lash") else 0.5)
        long_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
        long_ /= long_[-1]
        line = line + np.c_[np.zeros(len(line)), np.interp(long_, [0, 0.25, 0.5, 0.75, 1], lower)]
        line[:, 1] += look.get("slant", 0.0) * np.interp(long_, [0, 0.65, 1], [-0.5, 1.0, 0.45])      # low at the nose, high outside
        for i in range(many):
            t = rng.random() ** 0.8
            m = np.array([np.interp(t, long_, line[:, 0]), np.interp(t, long_, line[:, 1])])
            ahead = np.array([np.interp(min(t + 0.05, 1), long_, line[:, 0]), np.interp(min(t + 0.05, 1), long_, line[:, 1])]) - m if t < 0.95 else line[-1] - line[-3]
            along = np.degrees(np.arctan2(ahead[1], abs(ahead[0]) + 1e-6))
            body = wide * (0.62 + 0.5 * np.sin(np.pi * min(t * 1.5, 1))) * (1 - (0.7 if look.get("lash") else 0.5) * max(t - 0.5, 0) / 0.5)
            across = (rng.random() - 0.5) + (rng.random() - 0.5) * 0.4
            m = m + [0, across * body]
            lean = np.radians(np.interp(t, [0, 0.1, 0.3, 1], [80, 60, 24, 4]) + along * min(t * 3, 1) - across * 28 + rng.normal() * 8)
            size = np.interp(t, [0, 0.3, 1], [0.0052, 0.0076, 0.0052]) * (0.7 + 0.55 * rng.random())
            w = np.array([side * np.cos(lean), np.sin(lean)])
            bend = np.array([side * 0.22, -0.3]) * size
            points = [m + w * size * k + bend * k * k for k in (0, 0.34, 0.67, 1)]
            dark = 0.5 + 0.5 * rng.random()
            for k in range(3):
                f.line(points[k:k + 2], [0.00024, 0.0002, 0.0001][k], dark)
    return f


def ear():
    """How much a corner belongs to an ear: no gloss there, for light from behind comes through what is so thin."""
    eyes = N.MEAN[np.concatenate(N.BALLS)].mean(0)
    m = N.MEAN[:N.SKIN_END] - eyes
    return (soft(np.abs(m[:, 0]), 0.0705, 0.0765) * soft(m[:, 1], -0.074, -0.062) * soft(-m[:, 1], -0.012, 0.004) * soft(m[:, 2], -0.122, -0.104) * soft(-m[:, 2], 0.044, 0.050)).astype(np.float32)


def shaded():
    """What lies inside an ear and looks up: the lamp behind one must not light it (the shadows of the game are too coarse for that)."""
    eyes = N.MEAN[np.concatenate(N.BALLS)].mean(0)
    m = N.MEAN[:N.SKIN_END] - eyes
    f = N.SKIN[(N.SKIN < N.SKIN_END).all(1)]
    f = np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]]) if f.shape[1] == 4 else f
    side = np.cross(m[f[:, 1]] - m[f[:, 0]], m[f[:, 2]] - m[f[:, 0]])
    n = np.zeros_like(m)
    for k in range(3):
        np.add.at(n, f[:, k], side)
    n = unit(n)
    return (ear() * soft(n[:, 1], 0.1, 0.4) * soft(-m[:, 1], 0.018, 0.026)).astype(np.float32)


TURNS = [np.linalg.qr(np.random.default_rng(k).normal(size=(3, 3)))[0].astype(np.float32) for k in (5, 6)]


def even(p, often, seed):
    """Fine noise that runs along no axis: on skin a grid looks like cloth."""
    return (value_noise((p @ TURNS[0]) * often, seed) + value_noise((p @ TURNS[1]) * often * 1.07, seed + 50)) * 0.7


def beside(a, on):
    """What no triangle covers gets the colour of the nearest skin, a little blurred: averages of large blocks were seen as squares behind the ears."""
    if on.all():
        return a
    from scipy.ndimage import distance_transform_edt
    small = on[::2, ::2] & on[1::2, ::2] & on[::2, 1::2] & on[1::2, 1::2]
    i, j = distance_transform_edt(~small, return_distances=False, return_indices=True)
    less = a[::2, ::2][i, j]
    less = np.dstack([blur(less[..., k], 4) for k in range(a.shape[2])]).astype(a.dtype)
    return np.where(on[..., None], a, np.repeat(np.repeat(less, 2, 0), 2, 1))


def paint(name, v, n, middle, cover, q, g, prim, part, sky):
    """One of the two pictures: "M_Face" or "M_BackHead"."""
    from scipy.spatial import cKDTree
    look, front = LOOK[name], part == "M_Face"
    size = SIZE if front else SIZE // 2
    rng = np.random.default_rng(len(name) * 11 + 3)
    G = K.grid(size, part)
    on = G[2]
    p = K.over(v[:N.SKIN_END], G)
    outer = (G[0].max(-1) < N.FACE_END + 1839) & on
    x, y, z = p[..., 0] - middle[0], p[..., 1] - middle[1], p[..., 2] - middle[2] + N.FRONT
    light, tint = look["light"], np.array(look["tint"], np.float32)
    mean = N.MEAN[:N.SKIN_END]
    border = np.intersect1d(np.unique(N.QUADS[N.STUFF == "M_Face"][:, :, 0]), np.unique(N.QUADS[N.STUFF == "M_BackHead"][(N.QUADS[N.STUFF == "M_BackHead"][:, :, 0] < N.FACE_END + 1839).all(1)][:, :, 0]))
    fade = K.over(soft(cKDTree(mean[border]).query(mean)[0], 0.0, 0.016).astype(np.float32), G)      # both pictures are alike where they meet
    pp = p * on[..., None]
    grain = even(pp, 1100, 4) * 0.5 + even(pp, 430, 3) * 0.5
    dots = np.zeros((size, size), np.float32)               # short hairs, where they come out of the skin
    many, long = 90000, max(size // 380, 2)
    at = rng.random((many, 2)) * size
    lean = rng.normal(0, 0.35, many)
    dark = rng.uniform(0.45, 1.0, many)
    for k in range(long):
        np.maximum.at(dots, (np.clip(at[:, 0] + k, 0, size - 1).astype(int), np.clip(at[:, 1] + k * lean, 0, size - 1).astype(int)), dark)
    dots = np.clip(blur(dots, 1) * 1.7, 0, 1)
    blotch = value_noise(pp * 60, 1, True) * 0.6 + value_noise(pp * 140, 2, True) * 0.4
    base = light * tint
    colour = np.broadcast_to(base, p.shape).astype(np.float32).copy()
    height = 0.000010 * grain
    relief = np.zeros(p.shape[:2] + (2,), np.float32)
    whole = np.ones(p.shape[:2], np.float32)
    shine = np.full(p.shape[:2], 0.38, np.float32)
    lips = np.zeros(p.shape[:2], np.float32)
    if front:
        Z = K.zones(2048)
        get = lambda k: grown(Z[k], size)
        wide, fine = get("wide"), get("fine")
        much = (look["vary"] * fade)[..., None]
        yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) / size
        # beside the nostrils the scan is olive and torn, and where its beard was cut out its colour stops at a line: there it goes over into plain skin
        fold = np.maximum.reduce([1 - soft(np.hypot(xx - x_, (yy - 0.437) * 0.8), 0.018, 0.044) for x_ in (0.391, 0.609)]).astype(np.float32)
        plain = np.maximum(soft(blur(get("beard").astype(np.float32), max(size // 70, 1)), 0.0, 0.3), fold)
        # what is left of the scan's own brows, between lid and brow
        his = (soft(y, 0.0095, 0.013) * (1 - soft(y, 0.029, 0.036)) * soft(z, -0.045, -0.03) * soft(np.abs(x), 0.008, 0.013)).astype(np.float32)
        plain = np.maximum(plain, his)[..., None]
        middle_ = fine.mean(2, keepdims=True)
        fine = 1 + (middle_ + (fine - middle_) * 0.6 - 1) * (1 - plain) + 0.03 * plain * even(pp, 700, 61)[..., None]
        grey = wide @ np.array([0.2126, 0.7152, 0.0722], np.float32)
        hue = wide / np.maximum(grey, 0.05)[..., None]
        hue = np.clip(hue, np.array([0.985, 0.85, 0.75], np.float32), np.array([1.5, 1.012, 1.15], np.float32))      # nobody is green beside the nose
        hue = 1 + (hue - 1) * (1 - 0.85 * fold[..., None])
        colour *= np.maximum(1 + (grey[..., None] - 1) * 0.75 * much, 0.2) * np.maximum(1 + (hue - 1) * much * np.array([look["red"]] * 3, np.float32), 0.2)
        fore_ = soft(y, 0.028, 0.036) * (1 - min(look["age"] / 1.1, 1.0)) * 0.75
        colour *= np.clip(1 + (fine - 1) * 2.7 * (1 - fore_ * 0.7)[..., None] * np.minimum(much * 1.3, 1), 0.3, 1.7)
        hairy_scan = soft(z, -0.034, -0.012) * soft(y, -0.112, -0.09)      # the scan has hair at the temples, and a beard on the neck
        relief = get("relief") * (look["relief"] * 2.4 * fade * hairy_scan)[..., None]
        relief = relief * (1 - 0.8 * his)[..., None]
        relief = relief * (1 - fore_)[..., None]
        # the scan is torn at one nostril: there the other side is taken, the other way round
        torn = (1 - soft(np.hypot(xx - 0.424, (yy - 0.425) * 0.75), 0.026, 0.042)).astype(np.float32)[..., None]
        relief = relief * (1 - torn) + relief[:, ::-1] * np.array([-1, 1], np.float32) * torn
        lid, seam, lips = get("lid"), get("seam"), np.clip(get("lips"), 0, 1)
        beard, stubble = get("beard"), np.clip(get("stubble"), 0, 1)
        stubble = blur(stubble.astype(np.float32), max(size // 90, 1))    # where it is thick; the scan's own tufts and gaps look like dirt on somebody else
        stubble = np.minimum((stubble + stubble[:, ::-1]) / 2, 0.45)
        for x_ in (0.392, 0.608):
            stubble = stubble * soft(np.hypot(xx - x_, yy - 0.442), 0.012, 0.045)
    else:
        colour *= (1 + 0.03 * blotch)[..., None]
    colour *= (1 + 0.03 * blotch + 0.028 * grain)[..., None]
    if look.get("spots") and front:
        s = value_noise(pp * 330, 41)
        colour *= 1 - (soft(s, 0.62, 0.8) * look["spots"] * soft(z, -0.02, 0.0) * (1 - lips))[..., None] * np.array([0.12, 0.25, 0.3], np.float32)
    if front:
        age = look["age"]
        c_ = [v[b].mean(0) for b in N.BALLS]
        aside = np.abs(x)
        cheek = bell(np.hypot((aside - 0.040) / 1.25, y + 0.034), 0.019) * soft(z, -0.045, -0.015)
        tip = bell(np.linalg.norm(p - v[M[30]], axis=-1), 0.014)
        chin_ = bell(np.linalg.norm(p - v[M[8]], axis=-1), 0.016)
        much_ = (cheek * 0.85 + tip * 0.8 + chin_ * 0.35) * (0.75 + 0.5 * blotch) * look.get("blood", 1.0) * (1 - lips)
        colour *= 1 + much_[..., None] * np.array([0.05, -0.17, -0.15], np.float32)
        brow_ = soft(y, 0.028, 0.042) * soft(z, -0.045, -0.02)
        colour *= 1 + brow_[..., None] * np.array([0.0, 0.015, -0.05], np.float32)
        # stubble: where that of the scan is, hair by hair
        if look["stubble"]:
            hairs = np.clip(stubble * 2.1 + beard * 0.34, 0, 0.9) * (0.42 + 0.95 * dots) * look["stubble"]
            colour *= 1 - hairs[..., None] * np.array([0.95, 0.85, 0.72], np.float32)
        # thin skin under the eyes, warm lids, and their wet rims
        w = v - (middle - [0, 0, N.FRONT])
        c = [v[b].mean(0) for b in N.BALLS]
        side = np.where(x > 0, p[..., 0] - c[0][0], c[1][0] - p[..., 0])
        low = np.where(x > 0, p[..., 1] - c[0][1], p[..., 1] - c[1][1])
        ahead = soft(z, -0.01, 0.002)
        under = bell(np.hypot((side + 0.004) / 1.7, low + 0.0135), 0.0062) * ahead
        colour *= 1 - under[..., None] * np.array([0.08, 0.15, 0.09], np.float32) * (0.45 + 0.75 * age)
        above = bell(np.hypot(side / 2.2, low - 0.0075), 0.0045) * ahead
        colour *= 1 - above[..., None] * np.array([0.05, 0.13, 0.13], np.float32)
        if "lids" in look:                                 # darker from the lashes to the brow, most outwards
            shade = bell(np.hypot((side - 0.006) / 2.4, (low - 0.0095) / 1.1), 0.0062) * soft(low, 0.001, 0.005) * ahead
            colour *= 1 - look["lids"] * shade[..., None] * np.array([0.85, 1.0, 1.0], np.float32)
        shine = shine + look.get("gloss", 0.0) * ahead
        rim = 1 - soft(lid, 0.0003, 0.0012)
        upper = rim * soft(low, -0.001, 0.0018)
        colour *= 1 - (0.62 if "lash" in look else 0.45) * upper[..., None]
        colour *= 1 - (rim * (1 - soft(low, -0.001, 0.0018)))[..., None] * np.array([0.24, 0.42, 0.40], np.float32)
        shine = shine + 0.3 * rim + 0.14 * bell(np.linalg.norm(p - v[M[30]], axis=-1), 0.02) + 0.10 * soft(y, 0.03, 0.045) * soft(0.045 - np.abs(x), 0, 0.02)
        # lines
        if age > 0.15:
            for a in (-0.42, -0.1, 0.22, 0.5):
                away = np.maximum(side - 0.0185, 0)
                crow = bell(low - 0.0006 - a * away - 6 * a * away ** 2, 0.0005) * soft(side, 0.0185, 0.022) * (1 - soft(side, 0.028, 0.036)) * ahead
                height -= 0.00042 * age * crow
                colour *= 1 - 0.09 * age * crow[..., None]
            for k, h_ in enumerate((0.034, 0.0425, 0.0515)):
                wave = h_ + 0.0014 * np.sin(x * 88 + k * 2.1) + 0.0026 * bell(x, 0.022)
                fore = bell(y - wave, 0.0009) * soft(0.046 - np.abs(x), 0, 0.02) * ahead * (0.7 + 0.3 * np.sin(x * 210 + k))
                fore = fore * look.get("fore", 1.0)
                height -= 0.0005 * age * fore
                colour *= 1 - 0.06 * age * fore[..., None]
            if "frown" in look:                             # between the brows
                for s_ in (-1, 1):
                    line = bell(x - s_ * (0.0082 - 0.05 * (y - 0.026) + 0.0005 * np.sin(y * 420 + s_)), 0.0008) * soft(y, 0.012, 0.020) * (1 - soft(y, 0.028, 0.038)) * ahead * look["frown"]
                    height -= 0.0009 * age * line
                    colour *= 1 - 0.11 * age * line[..., None]
            for s_ in (-1, 1):                              # from the wings of the nose to the corners of the mouth
                a, b = v[M[35 if s_ > 0 else 31]] + [s_ * 0.0062, 0.006, 0], v[M[54 if s_ > 0 else 48]] + [s_ * 0.0085, -0.001, 0]
                t = np.clip((a[1] - p[..., 1]) / (a[1] - b[1]), -0.2, 1.25)
                mid = a[0] + (b[0] - a[0]) * t + s_ * 0.0036 * np.sin(np.clip(t, 0, 1) * np.pi)
                fold = soft(t, -0.12, 0.12) * (1 - soft(t, 0.85, 1.2)) * (x * s_ > 0)
                height -= 0.0011 * age * bell(p[..., 0] - mid, 0.0016) * fold
                height += 0.0005 * age * bell(p[..., 0] - mid - s_ * 0.0042, 0.003) * fold
                colour *= 1 - 0.07 * age * (bell(p[..., 0] - mid, 0.0012) * fold)[..., None]
            for r_ in (0.0165, 0.0205):                    # bags
                bag = bell(np.hypot((side + 0.001) * 0.82, low - 0.001) - r_, 0.0007) * soft(-low, 0.006, 0.012) * ahead
                height -= 0.00035 * age * bag
        # the mouth
        creases = value_noise(np.stack([pp[..., 0] * 1000, pp[..., 1] * 150, pp[..., 2] * 150], -1), 7)
        red = np.array(look["lips"], np.float32)
        lipped = base * red * (1 + 0.09 * creases + 0.05 * blotch)[..., None]
        soft_lips = lips ** 1.2
        colour = colour * (1 - soft_lips[..., None] * 0.93) + lipped * soft_lips[..., None] * 0.93
        inner = 1 - soft(seam, 0.0008, 0.0045)
        colour *= 1 - inner[..., None] * np.array([0.28, 0.42, 0.4], np.float32)
        height += soft_lips * (0.00010 * creases)
        shine = shine + 0.16 * soft_lips + 0.12 * inner
        # nostrils
        for i in (31, 35):
            hole = v[M[i]] * 0.55 + v[M[33]] * 0.45 + [0, 0.0025, -0.002]
        up = unit(K.over(n[:N.SKIN_END], G))
        nose = v[M[33]]
        hole = soft(-up[..., 1], 0.35, 0.8) * bell((np.abs(p[..., 0] - nose[0]) - 0.0072), 0.0048) * bell(p[..., 1] - nose[1] - 0.003, 0.0055) * soft(z, 0.018, 0.022)
        colour *= 1 - 0.55 * hole[..., None]
        if "whiskers" in look:
            m = (v[M[48]] + v[M[54]]) / 2
            dx, dy = np.abs(p[..., 0] - m[0]), p[..., 1] - m[1]
            ring = np.maximum(soft(0.0075 - np.abs(dy - 0.0125 + dx * 0.22), 0, 0.004) * soft(0.034 - dx, 0, 0.006) * soft(v[M[33]][1] - 0.001 - p[..., 1], 0, 0.003),
                              np.maximum(soft(0.0065 - np.abs(dx - 0.0315), 0, 0.004) * soft(0.013 - dy, 0, 0.006) * soft(dy + 0.045, 0, 0.008), soft(0.028 - dx, 0, 0.008) * soft(-dy - 0.0165, 0, 0.005) * soft(dy + 0.052, 0, 0.012)))
            far_ = np.hypot(np.maximum(dx - 0.012, 0) / 0.0255, np.maximum(-dy + 0.004, 0) / 0.050) if True else 0      # no corners: an oval round mouth and chin
            ring = blur(ring.astype(np.float32), max(int(size / 2048 * 5), 1)) * (1 - soft(far_, 0.80, 1.06))
            ring = np.clip(ring * (0.75 + 0.45 * value_noise(pp * 260, 77)), 0, 1)
            ring = ring * ahead * (1 - np.clip(lips * 2, 0, 1))
            spots = np.argwhere(ring > 0.12)                   # hair by hair, a few millimetres long
            spots = spots[rng.random(len(spots)) < 0.030 * (2048 / size) * ring[spots[:, 0], spots[:, 1]]]
            mm = size / 2048 * 7.6
            long = mm * rng.uniform(2.2, 5.0, len(spots))
            lean = rng.normal(0, 0.16, len(spots)) + 0.10 * np.sign(spots[:, 1] - size / 2)
            bow, dark = rng.normal(0, 0.10, len(spots)), rng.uniform(0.5, 1.0, len(spots))
            hairs = np.zeros((size, size), np.float32)
            for k in range(int(mm * 5) + 1):
                on_ = k < long
                t = k / long[on_]
                a, b = (spots[on_, 0] + k).astype(int), (spots[on_, 1] + 0.5 + k * lean[on_] + k * t * bow[on_]).astype(int)
                np.maximum.at(hairs, (np.clip(a, 0, size - 1), np.clip(b, 0, size - 1)), (dark[on_] * (1 - 0.6 * t ** 2)).astype(np.float32))
            hairs = np.clip(hairs * 0.55 + blur(hairs, 1) * 0.9, 0, 1) * (1 - np.clip(lips * 2, 0, 1))
            there = np.clip(hairs * 0.95 + ring * 0.22, 0, 0.92) * ahead
            hairs = hairs - 0.5
            colour = colour * (1 - there[..., None]) + np.array(look["whiskers"], np.float32) * (1 + 0.6 * hairs[..., None]) * there[..., None]
            height += 0.00025 * there * (1 + hairs)
            whole = whole * (1 - 0.6 * there)
        # brows
        f = brows(v, look, rng, middle, name)
        hairs, ground = f.look(p, 0.0001) * ahead, f.look(p, 0.0022) * ahead
        root = np.array(look["brow"][0], np.float32)
        ground = np.clip(ground * 0.6, 0, 0.42)[..., None]
        colour = colour * (1 - ground) + (root * 1.3 + base * 0.12) * ground
        most = np.clip(hairs * 1.1, 0, 1)
        if look.get("grey"):
            root = root * (1 + 1.6 * look["grey"] * soft(value_noise(pp * 420, 9), 0.0, 0.6))[..., None]
        colour = colour * (1 - most[..., None]) + root * most[..., None]
        height += 0.0002 * most
        whole = np.clip(whole - most * 0.5 - upper * 0.5, 0, 1)
        shine = shine - 0.1 * most
        if name == "tealc":
            h = type("h", (), dict(x=middle[0], eye=middle - [0, 0, N.FRONT]))
            colour, height, shine, _ = emblem(h, p, colour, height, shine)
    # hair and cloth, from what the old head has there
    away = (z < -0.052) | (y > 0.045) | (y < -0.10) if front else outer
    region = on & outer & away
    if region.any():
        small = region[::2, ::2] if front else region
        where = p[::2, ::2][small] if front else p[small]
        old, dist = old_paint(g, prim, q, where)
        turn = np.arctan2(where[:, 0], where[:, 2] - middle[2] + 0.085)
        edge = hem(where, old[:, 3], old[:, :3].sum(1) < 0.2, middle) if name in SHIRT else None
        put_ = np.zeros(small.shape + (5,), np.float32)
        put_[small] = np.c_[old, (dist < 0.012).astype(np.float32)]
        if name in SHIRT and edge is not None:              # below its hem the shirt, everywhere; above it skin
            under = soft(edge(turn) - (where[:, 1] - middle[1]), -0.0004, 0.0008)
            plain_ = np.median(old[(old[:, 3] < 0.4) & (old[:, :3].sum(1) < 0.2)], 0)[:3]
            cloth = np.where((old[:, 3:4] < 0.4) & (old[:, :3].sum(1, keepdims=True) < 0.2), old[:, :3], plain_)
            put_[small] = np.c_[np.where((under > 0)[:, None], cloth, old[:, :3]), 1 - under, np.ones(len(where))]
        put_ = grown(put_, size)
        close = soft(1 - z / -0.052, -0.35, 0.0) if False else np.clip(np.maximum(np.maximum(soft(-z, 0.05, 0.06), soft(y, 0.045, 0.052)), soft(-y, 0.10, 0.106)), 0, 1)
        hairy = np.clip(1 - put_[..., 3] * 1.15, 0, 1) * np.clip(put_[..., 4], 0, 1) * close * on
        neck = (y < -0.10)
        dark = put_[..., :3].sum(-1) < 0.09
        hairy = np.where(neck, soft(hairy, 0.35, 0.65) if name in SHIRT else 0, 0 if name in CUTS or name == "tealc" else hairy)
        colour = colour * (1 - hairy[..., None]) + np.maximum(put_[..., :3], 0.002) * hairy[..., None]
        whole = whole * (1 - hairy)
        relief = relief * (1 - hairy)[..., None]
        shine = shine * (1 - 0.6 * hairy)
    if len(cover):
        d_ = cKDTree(cover[::3]).query(v[:N.SKIN_END])[0]
        near = K.over(d_.astype(np.float32), G)
        if name in CUTS and CUTS[name].get("alone", True):
            from groom import region
            grows = K.over(region(name).astype(np.float32), G)
            there = soft(grows, 0.35, 0.97) * (0.9 if "bald" not in CUTS[name] else 0.6)
            there = there * CUTS[name].get("shadow", 1.0)
            there = there * (1 - (1 - dots) * CUTS.get(name, {}).get("dots", 0.75) * (1 - soft(grows, 0.75, 1.0)))      # at its edge single hairs in bare skin (softer where least drops the stubs)
        else:
            there = soft(1 - near / 0.0085 + 0.3 * grain, 0.0, 0.7) * np.maximum(soft(-z, 0.035, 0.05), soft(y, 0.04, 0.052)) * soft(y, -0.075, -0.055) * (1 - np.clip(K.over(ear(), G) * 1.5, 0, 1))
        from faces import LOCKS, ROOT
        root = np.array(CUTS[name].get("scalp", np.array(CUTS[name]["root"]) * 1.2), np.float32) if name in CUTS else np.array(ROOT.get(name, (0.02, 0.014, 0.01) if name in ("tealc", "jaffa") else LOCKS.get(name, {}).get("tone", (0.05, 0.034, 0.022))), np.float32) * (0.5 if name in ROOT or name in LOCKS else 1)
        most = 0.97 if name in ("jaffa", "tealc") else 0.9 if name == "grey" else 0.85 if "scalp" in CUTS.get(name, {}) else 0.8               # cropped black hair shows no skin
        if "scalp" in CUTS.get(name, {}) and CUTS[name]["top"] > 0.003:      # it shows at the temples, and is dark below the hair on top
            root = root * (1 - 0.85 * np.maximum(soft(y, 0.075, 0.095), soft(-z, 0.075, 0.105) * soft(y, -0.02, 0.01)) * (0.6 if name == "carter" else 1))[..., None]
            there = there * (0.7 + 0.3 * soft(y, 0.06, 0.085))
        colour = colour * (1 - most * there[..., None]) + root * most * there[..., None]
        whole = whole * (1 - there)
    dim = K.over(sky[:N.SKIN_END].astype(np.float32), G)
    dim = soft(dim, 0.04, 0.42)
    colour *= (0.16 + 0.84 * dim)[..., None] ** np.array([0.8, 1.05, 1.1], np.float32)
    whole = whole * soft(dim, 0.1, 0.5)
    in_ear = K.over(ear(), G)
    shine = shine * (0.4 + 0.6 * dim) * (1 - in_ear) + 0.09 * in_ear * (1 - K.over(shaded(), G))
    if "shadow" in CUTS.get(name, {}):                     # shaved: smooth skin over the skull, and less oily: its pores glittered like frost against the light
        top_ = np.maximum(soft(y, 0.050, 0.075), soft(-z, 0.075, 0.10) * soft(y, -0.05, -0.02)) if front else soft(y, -0.03, 0.0)
        relief, shine = relief * (1 - 0.75 * top_)[..., None], shine * (1 - 0.55 * top_)
    b = bumps(p, height, on)
    b[..., :2] += relief
    b = unit(b)
    both = np.concatenate([colour, whole[..., None], b, shine[..., None]], -1).astype(np.float32)
    both = beside(both, on)
    rows_ = both.shape[0] // 64                            # the picture goes round: what lies below its last row is its first, and no black cloth may shine through at the top
    both[-rows_:] = both[:1]
    title = "new_%s_head%s" % (name, "" if front else "_back")
    save(title + "_c", np.dstack([screen(np.clip(both[..., :3], 0, 1)), both[..., 3]]))
    relief_ = np.dstack([both[..., 4:7] * 0.5 + 0.5, np.clip(both[..., 7], 0, 1)])
    if front and size > 2048:                              # the pores are in a tile of their own: half as fine is enough here
        relief_ = np.dstack([np.asarray(Image.fromarray(relief_[..., k].astype(np.float32), "F").resize((2048, 2048), Image.BOX)) for k in range(4)])
    save(title + "_n", relief_)
    return title


def insides(name, v):
    """Gums, teeth, the hollow of the mouth and round the eyes: small pictures, darker to the back."""
    look = LOOK[name]
    base = look["light"] * np.array(look["tint"], np.float32)
    lip = v[M[62]]
    out = {}
    for stuff, title in (("M_BackHead", "new_%s_mouth" % name), ("M_GumsTongue", "new_%s_gums" % name), ("M_Teeth", "new_%s_teeth" % name)):
        G = K.grid(512, stuff)
        on, first = G[2], G[0][..., 0]
        p = K.over(v, G)
        deep = np.clip((lip[2] - p[..., 2]) / 0.05, 0, 1)
        grain = value_noise(p * 900, 5)
        if stuff == "M_Teeth":
            c = np.array([0.56, 0.5, 0.4], np.float32) * (1 + 0.05 * grain)[..., None] * (1 - 0.93 * soft(deep, 0.08, 0.6))[..., None]
        elif stuff == "M_GumsTongue":
            c = np.array([0.36, 0.115, 0.11], np.float32) * (1 + 0.12 * grain)[..., None] * (1 - 0.8 * soft(deep, 0.2, 0.9))[..., None]
        else:
            c = np.array([0.3, 0.08, 0.075], np.float32) * (1 + 0.08 * grain)[..., None] * (1 - 0.88 * soft(deep, 0.2, 0.8))[..., None]
            edge = (1 - soft(deep, 0.05, 0.22))[..., None]
            c = c * (1 - edge) + base * np.array(look["lips"], np.float32) * np.array([0.72, 0.58, 0.6], np.float32) * edge
            eye = first >= 13294
            c[eye] = base * [0.95, 0.62, 0.62]
        from faces import spread
        c = spread(np.where(on[..., None], c, 0).astype(np.float32), on)
        save(title + "_c", np.dstack([screen(np.clip(c, 0, 1)), np.ones(on.shape)]))
        save(title + "_n", np.dstack([np.full(on.shape, 0.5), np.full(on.shape, 0.5), np.ones(on.shape), np.full(on.shape, 0.75 if stuff == "M_Teeth" else 0.6)]))
        out[stuff] = title
    return out


def lash_picture(long):
    """The strips of the kit's lashes: hairs that stand in small groups."""
    title = "kit_lash_%s_strands" % ("long" if long else "short")
    size, rng = 2048, np.random.default_rng(4)
    q = N.QUADS[N.STUFF == "M_EyeLashes"]
    t = N.UV - [6, 0]
    i = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(i)
    for half in (0.0, 0.5):
        for k, low in enumerate((0.85, 0.68, 0.515, 0.345, 0.18, 0.01)):
            high, upper = low + 0.14, k < 3
            if not (upper or long):
                continue                                     # a man's lower lashes are hardly seen
            mine = q[(t[q[:, 0, 1], 0] >= half) & (t[q[:, 0, 1], 0] < half + 0.5) & (t[q[:, 0, 1], 1] > low - 0.01) & (t[q[:, 0, 1], 1] < high + 0.01)].reshape(-1, 2)
            c = N.MEAN[N.BALLS[0 if N.MEAN[mine[0, 0], 0] > 0 else 1]].mean(0)
            far = np.linalg.norm(N.MEAN[mine[:, 0]] - c, axis=1)
            tv = t[mine[:, 1], 1]
            root_high = far[tv > (low + high) / 2 + 0.05].mean() < far[tv < (low + high) / 2 - 0.05].mean()
            a, b = (high - 0.004, low + 0.004) if root_high else (low + 0.004, high - 0.004)
            many = (80 if upper else 34) if long else (44 if upper else 13)
            for u in np.linspace(0.015, 0.485, many) + rng.normal(0, 0.002, many):
                part = (u - 0.015) / 0.47
                reach = (0.62 + 0.38 * rng.random()) * (0.95 if long else 0.62) * (1 if upper else 0.8 if long else 0.5) * (0.55 + 0.45 * np.sin(np.pi * np.clip(part, 0.05, 0.95)))
                lean = rng.normal(0, 0.006) + 0.006 * np.sin(u * 190)
                points = [((half + u + lean * s ** 1.5) * size, (1 - (a + (b - a) * reach * s)) * size) for s in np.linspace(0, 1, 8)]
                for s in range(7):
                    d.line(points[s:s + 2], fill=255, width=max(int(round((4.2 if long else 3.2) * (1 - s / 7.5))), 1))
    a = np.asarray(i, np.float32) / 255
    save(title + "_c", np.dstack([np.full(a.shape, x) for x in screen(np.array([0.012, 0.009, 0.007]))] + [a]))
    save(title + "_n", np.dstack([np.full(a.shape, 0.5), np.full(a.shape, 0.5), np.ones(a.shape), np.full(a.shape, 0.3)]))
    return title


def make(name, v, n, middle, cover, q, g, prim):
    if os.environ.get("KEEP_SKIN") and os.path.exists(os.path.join(OUT, "new_%s_head_n.png" % name)):
        titles = ["new_%s_head" % name, "new_%s_head_back" % name]
        paint_ = lambda *a: titles.pop(0)
    else:
        paint_ = paint
    sky = None if paint_ is not paint else occlusion(v, n, np.concatenate([N.SKIN, N.triangles(N.QUADS[np.isin(N.STUFF, ["M_ScleraLeft", "M_ScleraRight"])][:, :, 0])]))
    face, back = (paint_(name, v, n, middle, cover, q, g, prim, part, sky) for part in ("M_Face", "M_BackHead"))
    small = insides(name, v)
    lash = lash_picture("lash" in LOOK[name])
    path = os.path.join(OUT, "skin.json")
    fits = json.load(open(path)) if os.path.exists(path) else {}
    fits["new"] = 5.6                                      # 45 mm of pores on 25 cm of picture
    json.dump(fits, open(path, "w"), indent=1)
    return {"face": material(g, "slot40 %s head face" % name, face), "back": material(g, "slot41 %s head back" % name, back), "mouth": material(g, "slot42 %s head mouth" % name, small["M_BackHead"]),
            "gums": material(g, "slot43 %s head gums" % name, small["M_GumsTongue"]), "teeth": material(g, "slot44 %s head teeth" % name, small["M_Teeth"]),
            "lashes": material(g, "slot45 %s head lash strands" % name, lash, alphaMode="MASK", alphaCutoff=0.4, doubleSided=True), "lash_colour": np.ones((len(v), 4))}
