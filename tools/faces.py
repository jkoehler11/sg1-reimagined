#!/usr/bin/env python3
"""New faces: skin, brows, lids, lashes, lips and nostrils made from the shape of each head. Run last, after people.py, costumes.py and hair.py.

    .venv/bin/python tools/faces.py [NAME ...]

The original's pictures are photographs with their light and shadow painted in. Only their fine lines are kept. Every point of the picture is
looked up on the head (where it is, which way it faces), and is painted for what lies there: the bones that move the face say where the brows,
lids and lips are. What is higher than two millimetres goes into the shape, the rest into the bumps. Reads content/people/before, where it puts
what it found the first time, so it can be run again.
"""
import json
import os
import shutil
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import room
import hair
import people
import shape
from people import HERE, blur, linear, screen, unit

SIZE = int(os.environ.get("FACE_SIZE", 2048))
OUT = os.path.join(HERE, "content/people")
# skin: how light, its colour; how red cheeks and nose are; beard; age; lips: height above and below (m), how light, colour; brows: root colour, width (m), how many, arch (m)
FACE = {
    "oneill": dict(head="oneill_head", light=0.185, tint=(1.51, 0.905, 0.585), red=1.25, beard=0.55, age=1.0, lips=(0.0046, 0.0068, 0.74, (1.06, 0.86, 0.9)), brow=((0.05, 0.031, 0.019), 0.0062, 420, 0.003), white=0.35),
    "carter": dict(head="carter_head", light=0.235, tint=(1.45, 0.92, 0.655), red=1.05, beard=0.0, age=0.15, full=1.35, lips=(0.0068, 0.0088, 0.74, (1.2, 0.76, 0.76)), brow=((0.055, 0.03, 0.015), 0.0046, 380, 0.0042), lash=1.3),
    "jackson": dict(head="jackson_head", light=0.21, tint=(1.48, 0.915, 0.625), red=1.1, beard=0.4, age=0.35, lips=(0.0056, 0.0078, 0.72, (1.1, 0.83, 0.87)), brow=((0.028, 0.014, 0.007), 0.0066, 460, 0.0028)),
    "tealc": dict(head="tealc_head", light=0.088, tint=(1.58, 0.88, 0.55), red=0.45, beard=0.06, age=0.45, full=0.8, lips=(0.0076, 0.0098, 0.78, (1.08, 0.84, 0.86)), brow=((0.008, 0.006, 0.005), 0.0052, 420, 0.0036)),
    # The others keep the colour of their painted skin. browat: from the middle of the eyes to where the brows begin and end; whole: the face, the eyes and more share one
    # picture, of which this box is the face; fringe: what the painting has as hair stays
    "grey": dict(head="Grey_Face", red=0.8, beard=0.2, age=0.4, lips=(0.0058, 0.0078, 0.78, (1.12, 0.8, 0.82)), brow=((0.045, 0.024, 0.012), 0.0064, 430, 0.003), browat=(0.0195, 0.0150, 0.054, 0.0145), whiskers=(0.05, 0.026, 0.013), fringe=0.0, gain=1.0),
    "soldier": dict(head="SGC_soldier_thomas", red=0.9, beard=0.3, age=0.3, lips=(0.0055, 0.0075, 0.8, (1.12, 0.8, 0.82)), brow=((0.022, 0.012, 0.007), 0.0062, 430, 0.0028), browat=(0.0125, 0.0125, 0.045, 0.0125), mouth=(0.027, -0.0655, -0.0668), gain=0.92),
    "hammond": dict(head="General_Hammond_Face", red=1.0, beard=0.12, age=1.2, lips=(0.0042, 0.006, 0.82, (1.1, 0.82, 0.84)), brow=((0.2, 0.15, 0.11), 0.005, 300, 0.002), browat=(0.0165, 0.0135, 0.048, 0.0095), whole=(0.0, 0.0, 1.0, 1.0), fringe=1.0, iris=(0.066, 0.063), tone=(0.31, 0.175, 0.125)),
    "doctor": dict(head="sg_command_doctor_face", red=0.85, beard=0.0, age=0.45, lips=(0.006, 0.0078, 0.74, (1.2, 0.74, 0.78)), brow=((0.10, 0.052, 0.023), 0.0036, 280, 0.0036), browat=(0.0145, 0.0185, 0.05, 0.0185), whole=(0.545, 0.265, 1.0, 0.80), fringe=1.0, iris=(0.919, 0.911), gain=0.95, lash=1.25, ear=(0.072, -0.014, -0.067)),
    "walter": dict(head="sg_command_walter_face", red=0.9, beard=0.2, age=0.8, lips=(0.0044, 0.0062, 0.8, (1.1, 0.82, 0.84)), brow=((0.05, 0.036, 0.026), 0.0056, 380, 0.0025), browat=(0.0165, 0.0195, 0.052, 0.0185), fringe=1.0, tone=(0.3, 0.19, 0.14)),
    "engineer": dict(head="sgc_engineer_generic_face", red=0.8, beard=0.22, age=0.25, lips=(0.0052, 0.0072, 0.8, (1.12, 0.8, 0.82)), brow=((0.016, 0.01, 0.007), 0.0056, 400, 0.003), browat=(0.0185, 0.0195, 0.055, 0.0175), whiskers=(0.014, 0.01, 0.008), gain=0.95, fringe=1.0, hair=2.4),
    "jaffa": dict(head="light_serpent_head_S", red=0.45, beard=0.1, age=0.4, lips=(0.0075, 0.01, 0.8, (1.08, 0.84, 0.86)), brow=((0.008, 0.006, 0.005), 0.0058, 420, 0.0034), browat=(0.0175, 0.0150, 0.056, 0.0135), whole=(0.06, 0.335, 0.745, 0.70), skinned=True, iris=(0.906, 0.098), lash=0, tone=(0.115, 0.058, 0.034)),
}


def soft(a, low, high):
    a = np.clip((a - low) / (high - low), 0, 1)
    return a * a * (3 - 2 * a)


def bell(x, wide):
    return np.exp(-(x / wide) ** 2)


def paint(t, f, values, size):
    """Lays the values of the corners over the picture. Returns them, and where there is a triangle."""
    out = np.zeros((size, size, values.shape[1]), np.float32)
    on = np.zeros((size, size), bool)
    p = t * size - 0.5
    for a, b, c in f:
        x, y = p[[a, b, c], 0], p[[a, b, c], 1]
        x0, x1 = int(max(np.floor(x.min()), 0)), int(min(np.ceil(x.max()) + 1, size))
        y0, y1 = int(max(np.floor(y.min()), 0)), int(min(np.ceil(y.max()) + 1, size))
        det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if x1 <= x0 or y1 <= y0 or abs(det) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        u = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / det
        v = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / det
        w = 1 - u - v
        inside = (u >= -1e-3) & (v >= -1e-3) & (w >= -1e-3)
        if inside.any():
            out[y0:y1, x0:x1][inside] = (u[inside, None] * values[a] + v[inside, None] * values[b] + w[inside, None] * values[c])
            on[y0:y1, x0:x1] |= inside
    return out, on


def spread(a, on):
    """What lies beside a triangle gets what is near it, so that no seam shows when it is seen small."""
    if a.shape[0] <= 4 or on.all():
        return a
    w = on.astype(np.float32)
    full = a * w[..., None]
    half = sum(full[y::2, x::2] for y in (0, 1) for x in (0, 1))
    many = sum(w[y::2, x::2] for y in (0, 1) for x in (0, 1))
    less = spread(half / np.maximum(many, 1)[..., None], many > 0)
    return np.where(on[..., None], a, np.repeat(np.repeat(less, 2, 0), 2, 1))


def value_noise(p, seed=0, half=False):
    """Smooth noise in space, about -1 to 1."""
    if half:                                               # large blotches need not be worked out for every dot
        a = value_noise(p[::2, ::2], seed)
        return np.asarray(Image.fromarray(a, "F").resize((p.shape[1], p.shape[0]), Image.BILINEAR))
    low = np.floor(p)
    i = low.astype(np.int32).astype(np.uint32)
    f = (p - low).astype(np.float32)
    f = f * f * (3 - 2 * f)
    k = [np.uint32(374761393), np.uint32(668265263), np.uint32(2246822519)]
    sides = [[(i[..., a] + np.uint32(d)) * k[a] for d in (0, 1)] for a in range(3)]
    part = [[1 - f[..., a], f[..., a]] for a in range(3)]
    out = np.zeros(p.shape[:-1], np.float32)
    for x in (0, 1):
        for y in (0, 1):
            xy, w = sides[0][x] + sides[1][y] + np.uint32(seed * 144269), part[0][x] * part[1][y]
            for z in (0, 1):
                h = xy + sides[2][z]
                h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
                h ^= h >> np.uint32(16)
                out += (h & np.uint32(0xFFFF)).astype(np.float32) * w * part[2][z]
    return out / 32767.5 - 1


class Front:
    """A drawing of the face as seen from before it, 0.1 mm to a dot, to be looked up by place."""
    def __init__(self, middle, half=0.085, fine=10000.0):
        self.middle, self.half, self.fine = middle, half, fine
        n = int(half * 2 * fine)
        self.i = Image.new("F", (n, n), 0.0)
        self.d = ImageDraw.Draw(self.i)

    def dot(self, x, y):
        return (x - self.middle[0] + self.half) * self.fine, (self.half - (y - self.middle[1])) * self.fine

    def line(self, points, width, value):
        self.d.line([self.dot(*p) for p in points], fill=value, width=max(int(round(width * self.fine)), 1))

    def look(self, p, soften=0.0):
        a = np.asarray(self.i, np.float32)
        if soften:
            a = blur(a, max(int(soften * self.fine / 2), 1)).astype(np.float32)
        x, y = self.dot(p[..., 0], p[..., 1])
        x, y = np.clip(x - 0.5, 0, a.shape[1] - 1.01), np.clip(y - 0.5, 0, a.shape[0] - 1.01)
        i, j = x.astype(int), y.astype(int)
        u, v = x - i, y - j
        return (a[j, i] * (1 - u) + a[j, i + 1] * u) * (1 - v) + (a[j + 1, i] * (1 - u) + a[j + 1, i + 1] * u) * v


class Head:
    """Where everything is on this head."""
    def __init__(self, g, name, q, eyes, look):
        d = g.doc
        s = d["skins"][0]
        pos = np.linalg.inv(g.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))[:, :3, 3]
        names = [d["nodes"][j]["name"].lower() for j in s["joints"]]
        self.bones = dict(zip(names, pos))
        self.numbers = {n: i for i, n in enumerate(names)}
        v = q["v"]
        self.eyes = []
        for side in (1, -1):
            e = eyes[eyes[:, 0] * side > 0.004]
            low, high = e.min(0), e.max(0)
            r = (high[0] - low[0]) / 2
            self.eyes.append((np.array([(low[0] + high[0]) / 2, (low[1] + high[1]) / 2, high[2] - r]), r))
        self.eye = (self.eyes[0][0] + self.eyes[1][0]) / 2
        self.apart = self.eyes[0][0][0] - self.eyes[1][0][0]
        self.x = self.eye[0]
        lips = {k: b for k, b in self.bones.items() if "lips" in k} if "browat" not in look else {}
        corner = [b for k, b in lips.items() if "corner" in k]
        top = next((b for k, b in lips.items() if "upper-center" in k), self.eye + [0, -0.068, 0.03])
        # the open edge between the lips
        at = hair.welded(v)
        e, uses = hair.edges(q["f"], at)
        middle = np.zeros((at.max() + 1, 3))
        middle[at] = v
        rim = middle[np.unique(e[uses == 1])]
        mouth = rim[(np.abs(rim[:, 0] - self.x) < 0.036) & (np.abs(rim[:, 1] - top[1]) < (0.024 if lips else 0.016)) & (rim[:, 2] > top[2] - 0.045)]
        if len(mouth) < 4:
            a, b, c = look.get("mouth", (0.024, -0.069, -0.068))      # it is closed: half as wide, how low its corners and its middle
            mouth = np.array(corner + [top - [0, 0.004, 0]]) if corner else self.eye + [[-a, b, 0.008], [0, c, 0.03], [a, b, 0.008]]
        if not lips:
            top = np.array([self.x, np.median(mouth[:, 1]) + 0.004, mouth[:, 2].max()])
        self.corners = mouth[mouth[:, 0].argmin()], mouth[mouth[:, 0].argmax()]
        self.half = (self.corners[1][0] - self.corners[0][0]) / 2
        self.mouth = (self.corners[0] + self.corners[1]) / 2
        xs = np.linspace(-1, 1, 25)
        line = []
        for u in xs:
            near = np.abs(mouth[:, 0] - self.mouth[0] - u * self.half) < self.half * 0.3
            c = mouth[near] if near.any() else mouth
            w = bell(c[:, 0] - self.mouth[0] - u * self.half, self.half * 0.16) + 1e-6
            line.append((c[:, 1] * w).sum() / w.sum())
        even = np.c_[np.ones(25), xs, xs ** 2, xs ** 4]       # a mouth is a smooth line, whatever its rim is
        self.line = xs, even @ np.linalg.lstsq(even, np.array(line), rcond=None)[0]
        nose = (v[:, 2] > self.eye[2]) & (np.abs(v[:, 0] - self.x) < 0.012) & (v[:, 1] < self.eye[1] - 0.012) & (v[:, 1] > top[1] + 0.006)
        self.nose = v[nose][v[nose][:, 2].argmax()]
        self.top = top
        self.ear = np.abs(v[np.abs(v[:, 0] - self.x) > np.quantile(np.abs(v[:, 0] - self.x), 0.985)]) * [1, 1, 0]
        self.ear = np.r_[self.ear.mean(0)[:2], v[np.abs(v[:, 0] - self.x) > np.quantile(np.abs(v[:, 0] - self.x), 0.985)][:, 2].mean()]
        if "ear" in look:                                  # hair stands out further than the ears do
            self.ear = self.eye + look["ear"]
        self.brows = []
        if lips:
            for side in (1, -1):
                b = sorted([b for k, b in self.bones.items() if "eyebrow" in k and (b[0] - self.x) * side > 0], key=lambda b: abs(b[0]))
                self.brows.append((b[0], b[-1]))
            self.jaw = next(b for k, b in self.bones.items() if k == "bn-jaw")
            self.cheeks = [b for k, b in self.bones.items() if "cheek" in k]
        else:
            a, b, c, d = look["browat"]
            self.brows = [(self.eye + [a * side, b, 0], self.eye + [c * side, d, -0.02]) for side in (1, -1)]
            low = v[(np.abs(v[:, 0] - self.x) < 0.012) & (np.abs(v[:, 1] - self.mouth[1] + 0.036) < 0.008)]
            self.jaw = low[low[:, 2].argmax()]
            self.cheeks = [v[np.linalg.norm(v[:, :2] - self.eye[:2] - [0.036 * side, -0.031], axis=1).argmin()] for side in (1, -1)]

    def lip(self, x):
        return np.interp((x - self.mouth[0]) / self.half, *self.line)

    def lid(self, p):
        """Metres from the ball of the nearer eye, and which eye it is."""
        d = np.stack([np.linalg.norm(p - c, axis=-1) - r for c, r in self.eyes])
        k = d.argmin(0)
        return np.take_along_axis(d, k[None], 0)[0], k


def coarse(h, p, look):
    """The larger forms, metres outwards."""
    x, y, z = p[..., 0] - h.x, p[..., 1], p[..., 2]
    front = soft(z, h.eye[2] - 0.03, h.eye[2])
    age = look["age"]
    out = np.zeros(x.shape, np.float32)
    hu, hl = look["lips"][:2]
    s = np.abs(p[..., 0] - h.mouth[0]) / (h.half + 0.002)
    line = h.lip(p[..., 0])
    full = np.sqrt(np.clip(1 - s ** 2, 0, 1))
    out += look.get("full", 1.0) * 0.0013 * full * bell(y - line - hu * 0.55, hu * 0.6) * front          # lips
    out += look.get("full", 1.0) * 0.0017 * full * (1 - 0.22 * bell(p[..., 0] - h.mouth[0], 0.004)) * bell(y - line + hl * 0.5, hl * 0.6) * front
    out -= 0.0013 * full * bell(y - line + hl * 1.45, hl * 0.45) * front          # below the lower lip
    foot = h.nose[1] - 0.009
    middle = (foot + h.top[1] + hu) / 2
    out -= 0.0008 * bell(x - h.mouth[0] + h.x, 0.0028) * bell(y - middle, 0.006) * front      # the groove above the upper
    # from the wing of the nose past the corner of the mouth
    a, b = np.array([0.0175, h.nose[1] - 0.001]), np.array([h.half + 0.0105, h.mouth[1] - 0.004])
    t = np.clip(((np.abs(x) - a[0]) * (b - a)[0] + (y - a[1]) * (b - a)[1]) / ((b - a) @ (b - a)), 0, 1)
    d = np.hypot(np.abs(x) - a[0] - t * (b - a)[0] - 0.002 * np.sin(np.pi * t), y - a[1] - t * (b - a)[1])
    out -= (0.0003 + 0.0004 * age) * bell(d, 0.0052) * front
    for c in h.cheeks:                                     # cheekbones
        out += 0.0011 * bell(np.linalg.norm(p - c - [np.sign(c[0]) * 0.008, 0.009, -0.004], axis=-1), 0.014)
    if look["beard"] > 0 or age > 0.4:                     # the brow of a man
        for inner, outer in h.brows:
            mid = (inner + outer) / 2 - [0, 0.003, 0]
            out += 0.0009 * bell((p[..., 0] - mid[0]) / 1.9, 0.011) * bell(y - mid[1], 0.006) * front
    d, k = h.lid(p)
    below = np.stack([y - c[1] for c, _ in h.eyes])
    low = np.take_along_axis(below, k[None], 0)[0]
    out -= (0.0003 + 0.0005 * age) * bell(d - 0.0095, 0.003) * soft(-low, 0.004, 0.009) * front      # the bag under an eye ends in a groove
    out += 0.0004 * age * bell(d - 0.0045, 0.003) * soft(-low, 0.004, 0.009) * front
    return out


def nostrils(h, p, n):
    """1 where a nostril is."""
    out = np.zeros(p.shape[:-1], np.float32)
    for side in (1, -1):
        c = h.nose + [side * 0.0068, -0.0072, -0.0088]
        q = (p - c) @ np.array([[np.cos(0.5 * side), 0, -np.sin(0.5 * side)], [0, 1, 0], [np.sin(0.5 * side), 0, np.cos(0.5 * side)]]).T
        out = np.maximum(out, soft(1.25 - np.sqrt((q[..., 0] / 0.0031) ** 2 + (q[..., 2] / 0.0052) ** 2 + (q[..., 1] / 0.006) ** 2), 0, 0.5) * soft(-n[..., 1], 0.15, 0.5))
    return out


def draw_brows(h, look, rng):
    root, wide, many, arch = look["brow"]
    f = Front(h.eye)
    bump = []
    for (inner, outer), side in zip(h.brows, (1, -1)):
        a = np.array([h.x + side * max(abs(inner[0] - h.x), 0.0125), inner[1] - 0.001])
        c = np.array([h.x + side * max(abs(outer[0] - h.x), 0.046), outer[1] - 0.0015])
        for i in range(many):
            t = rng.random() ** 0.85
            m = a + (c - a) * t + [0, arch * np.sin(np.pi * min(t / 0.68, 1) * 0.5) * (1 if t < 0.68 else 1 - 1.15 * ((t - 0.68) / 0.32) ** 1.4)]
            body = wide * (0.72 + 0.4 * np.sin(np.pi * min(t * 1.4, 1))) * (1 - 0.72 * max(t - 0.45, 0) / 0.55)
            across = (rng.random() - 0.5) + (rng.random() - 0.5) * 0.5
            m = m + [0, across * body]
            # upright at the nose, then lying outwards; those above bend down, those below up
            lean = np.radians(np.interp(t, [0, 0.12, 0.35, 1], [78, 58, 24, -14]) - across * 26 + rng.normal() * 7)
            long = np.interp(t, [0, 0.3, 1], [0.0058, 0.0078, 0.0056]) * (0.75 + 0.5 * rng.random())
            w = np.array([side * np.cos(lean), np.sin(lean)])
            bend = np.array([side * 0.25, -0.35]) * long
            points = [m + w * long * k + bend * k * k for k in (0, 0.34, 0.67, 1)]
            dark = 0.55 + 0.45 * rng.random()
            for k in range(3):
                f.line(points[k:k + 2], [0.0003, 0.00024, 0.00014][k], dark)
    return f


def skin_of(h, look, p, n, old, was_hair, rng):
    """The colour of every point of the skin, as light, and how high it lies."""
    x, y, z = p[..., 0] - h.x, p[..., 1], p[..., 2]
    light, tint = look["light"], np.array(look["tint"], np.float32)
    up, age, beard = y - h.eye[1], look["age"], look["beard"]
    d, k = h.lid(p)
    low = np.where(k == 0, y - h.eyes[0][0][1], y - h.eyes[1][0][1])
    side = np.where(k == 0, p[..., 0] - h.eyes[0][0][0], h.eyes[1][0][0] - p[..., 0])      # outwards
    front = soft(z, h.eye[2] - 0.045, h.eye[2] - 0.005)
    # the fine lines of the photograph
    small = SIZE // 256
    lum = (old[..., :3] @ np.array([0.2126, 0.7152, 0.0722], np.float32)).astype(np.float32)
    slow, fast = blur(lum, 2 * small).astype(np.float32), blur(lum, max(small // 5, 1)).astype(np.float32)
    lines = np.where(slow > 0.012, fast / np.maximum(slow, 0.012), 1.0)
    ear = soft(np.abs(x), 0.066, 0.074) * soft(z, h.eye[2] - 0.17, h.eye[2] - 0.16) * (1 - soft(z, h.eye[2] - 0.07, h.eye[2] - 0.055)) * bell(up + 0.02, 0.045)
    lines = np.clip(lines, 0.82 - 0.35 * ear, 1.07) ** (0.22 + 0.2 * age + 0.6 * ear)
    colour = np.ones(x.shape + (3,), np.float32) * light * tint
    blotch = value_noise(p * 55, 1, True) * 0.6 + value_noise(p * 130, 2, True) * 0.4
    grain = value_noise(p * 420, 3, True) * 0.55 + value_noise(p * 900, 4) * 0.45
    warm = 0.0
    for c in h.cheeks:
        warm = warm + 0.75 * bell(np.linalg.norm(p - c - [np.sign(c[0]) * 0.012, 0.004, 0], axis=-1), 0.021)
    warm = warm + 0.95 * bell(np.linalg.norm(p - h.nose, axis=-1), 0.0135) + 0.9 * ear + 0.35 * bell(np.linalg.norm(p - h.jaw - [0, 0.006, 0.004], axis=-1), 0.013)
    warm = np.clip(warm + blotch * 0.16 + 0.25 * bell(d, 0.004), 0, 1.4) * look["red"]
    colour *= 1 + warm[..., None] * np.array([0.05, -0.13, -0.13], np.float32)
    brow = soft(up, 0.02, 0.045)[..., None]                # the forehead is yellower
    colour *= 1 + brow * np.array([0.02, 0.025, -0.04], np.float32)
    if beard:
        zone = soft(h.nose[1] - 0.004 - y, 0, 0.012) * soft(z, h.eye[2] - 0.12, h.eye[2] - 0.07) * (1 - soft(h.jaw[1] - 0.022 - y, 0, 0.022))
        line = h.lip(p[..., 0])
        off = np.hypot(np.maximum(np.abs(p[..., 0] - h.mouth[0]) - h.half, 0), np.maximum(np.abs(y - line) - 0.007, 0))
        cheek = soft(y - (h.mouth[1] + 0.012 + 0.012 * soft(np.abs(x), 0.03, 0.06)), 0, 0.012) * soft(np.abs(x), 0.024, 0.034)
        zone = zone * soft(off, 0.0, 0.004) * (1 - cheek)
        stub = np.clip(0.78 + 0.5 * grain, 0.3, 1.2)
        colour *= 1 - (zone * beard * stub)[..., None] * np.array([0.42, 0.33, 0.24], np.float32)
    under = bell(d - 0.007, 0.005) * soft(-low, 0.002, 0.008) * front      # thin skin under the eyes
    colour *= 1 - under[..., None] * np.array([0.10, 0.16, 0.11], np.float32) * (0.5 + 0.6 * age)
    colour *= (1 + 0.035 * blotch + 0.03 * grain)[..., None] * lines[..., None]
    height = 0.00007 * np.log(np.maximum(lines, 0.3)) / 0.1 + 0.000012 * grain
    if "whiskers" in look:                                 # the beard is where the painting has it
        usual = np.median(slow[(front > 0.9) & (up > -0.05) & (up < 0.05)])
        near = soft(h.nose[1] + 0.001 - y, 0, 0.006) * soft(z, h.eye[2] - 0.05, h.eye[2] - 0.02) * (1 - soft(np.abs(x), 0.034, 0.045))
        full = soft(1 - slow / usual, 0.16, 0.5) * near
        hairs = value_noise(np.stack([p[..., 0] * 1900, p[..., 1] * 260, p[..., 2] * 700], -1), 21) * 0.6 + value_noise(np.stack([p[..., 0] * 1100 + p[..., 1] * 300, p[..., 1] * 170, p[..., 2] * 400], -1), 22) * 0.4
        there = np.clip(full * 1.5 - 0.35 + 0.55 * hairs, 0, 1) * soft(full, 0.02, 0.25)
        tone = np.array(look["whiskers"], np.float32) * (1 + 0.7 * hairs[..., None])
        colour = colour * (1 - there[..., None]) + tone * there[..., None]
        height += 0.00025 * there * (1 + hairs)
    # lids: a fold above, a rim of lashes, the wet edge below
    fold = bell(d - 0.0052, 0.0007) * soft(low, 0.001, 0.005) * front
    height -= 0.0007 * fold
    height += 0.0003 * bell(d - 0.0028, 0.0018) * soft(low, 0.001, 0.005) * front
    colour *= 1 - 0.34 * fold[..., None] * np.array([0.8, 1.0, 1.05], np.float32)
    lid = bell(d - 0.0025, 0.003) * soft(low, 0.0, 0.004) * front
    colour *= 1 - (0.1 if beard or age > 0.4 else 0.2) * lid[..., None] * np.array([0.8, 1.1, 1.1], np.float32)
    upper = (1 - soft(d, 0.0004, 0.0013)) * soft(low, -0.001, 0.002)
    lower = (1 - soft(d, 0.0002, 0.0010)) * soft(-low, 0.0, 0.003)
    colour = colour * (1 - 0.86 * upper[..., None]) * (1 - lower[..., None] * np.array([0.22, 0.42, 0.4], np.float32) * (1.3 if look.get("lash", 0) > 1 else 1))
    if age > 0.3:                                          # lines beside the eyes and over the brow
        for a in (-0.32, 0.0, 0.3):
            away = np.maximum(side - 0.0175, 0)
            crow = bell(low - a * away - 0.001 + 0.03 * a * 0.05, 0.00045) * soft(side, 0.0175, 0.021) * (1 - soft(side, 0.026, 0.032)) * front
            height -= 0.00035 * age * crow
            colour *= 1 - 0.1 * age * crow[..., None]
        for q in (0.030, 0.038, 0.0465):
            wave = q + 0.0016 * np.sin(p[..., 0] * 95 + q * 900) + 0.0025 * bell(x, 0.02)
            fore = bell(up - wave, 0.0008) * soft(0.043 - np.abs(x), 0, 0.016) * front
            height -= 0.0004 * age * fore
            colour *= 1 - 0.07 * age * fore[..., None]
    # lips
    hu, hl, pale, tone = look["lips"]
    s = np.abs(p[..., 0] - h.mouth[0]) / (h.half + 0.0028)
    line = h.lip(p[..., 0])
    shape = np.clip(1 - s ** 2.3, 0, 1) ** 0.75
    bow = 1 - 0.3 * bell(p[..., 0] - h.mouth[0], 0.0036) + 0.12 * bell(np.abs(p[..., 0] - h.mouth[0]) - 0.0062, 0.0042)
    e = 0.0009
    on = np.where(y > line, soft(line + hu * shape * bow - y, -e, e), soft(y - line + hl * shape, -e * 1.5, e * 1.5)) * soft(1.02 - s, 0, 0.1) * front
    creases = value_noise(np.stack([p[..., 0] * 900, p[..., 1] * 130, p[..., 2] * 130], -1), 7)
    lipped = light * pale * tint * np.array(tone, np.float32) * (1 + 0.07 * creases + 0.05 * blotch)[..., None]
    colour = colour * (1 - on[..., None] * 0.92) + lipped * on[..., None] * 0.92
    height += on * (0.00009 * creases + 0.00012)
    seam = bell(y - line, 0.0009) * soft(1.06 - s, 0, 0.08) * front
    colour *= 1 - 0.6 * seam[..., None]
    height -= 0.0005 * seam
    corner = sum(bell(np.hypot(p[..., 0] - c[0], y - c[1]), 0.0022) for c in h.corners) * front
    colour *= 1 - 0.3 * np.clip(corner, 0, 1)[..., None]
    # nostrils, and the fold round the wing of the nose
    hole = nostrils(h, p, n)
    colour = colour * (1 - hole[..., None]) + np.array([0.012, 0.005, 0.004], np.float32) * hole[..., None]
    wing = bell(np.hypot((np.abs(p[..., 0] - h.nose[0]) - 0.0165), (y - h.nose[1] + 0.001) * 0.7) , 0.0016) * soft(z, h.eye[2] - 0.01, h.eye[2] + 0.004)
    colour *= 1 - 0.2 * wing[..., None]
    height -= 0.0004 * wing
    # brows, hair by hair
    f = draw_brows(h, look, rng)
    hairs = f.look(p, 0.00016) * front
    ground = f.look(p, 0.0032) * front
    root = np.array(look["brow"][0], np.float32)
    colour = colour * (1 - np.clip(ground * 0.55, 0, 0.4)[..., None]) + root * 1.6 * np.clip(ground * 0.55, 0, 0.4)[..., None]
    most = np.clip(hairs * 1.15, 0, 1)
    if look.get("white"):
        root = root * (1 + 2.2 * look["white"] * (value_noise(p * 1500, 9) > 0.45))[..., None]
    colour = colour * (1 - most[..., None]) + root * most[..., None]
    height += 0.00022 * most
    # hair on the head stands in its own layers: the skin below is darker
    colour = colour * (1 - was_hair[..., None]) + (old[..., :3] if look.get("fringe") else np.minimum(colour, old[..., :3] * 1.1)) * was_hair[..., None]
    shine = 0.36 + 0.14 * bell(np.linalg.norm(p - h.nose, axis=-1), 0.02) + 0.12 * brow[..., 0] * soft(0.045 - np.abs(x), 0, 0.02) + 0.2 * on + 0.35 * lower - 0.1 * most
    whole = np.clip(1 - most * 0.42 - was_hair - upper * 0.6, 0, 1)
    return colour, height, shine, whole


def emblem(h, p, colour, height, shine):
    """The mark of Apophis in gold: a serpent within two rings, raised, with skin between."""
    v = np.array([0.0, 0.0])
    c = np.array([h.x, h.eye[1] + 0.047]) + v
    X, Y = (p[..., 0] - c[0]) / 0.0212, (p[..., 1] - c[1]) / 0.0163
    r = np.hypot(X, Y)
    front = soft(p[..., 2], h.eye[2] - 0.02, h.eye[2])
    a = np.degrees(np.arctan2(Y, X))
    outer = bell(r - 0.95, 0.066) * (1 - soft(np.abs(((a - 90 + 180) % 360) - 180), 34, 28))
    inner = bell(r - 0.71, 0.060)
    # the serpent: two heads that look outwards and a body that sinks between them
    way = np.array([(-0.50, 0.02), (-0.47, 0.20), (-0.34, 0.32), (-0.23, 0.22), (-0.17, 0.0), (-0.12, -0.2), (0.0, -0.27), (0.12, -0.2), (0.17, 0.0), (0.23, 0.22), (0.34, 0.32), (0.47, 0.20), (0.50, 0.02)])
    u = np.linspace(0, len(way) - 1, 90)
    way = np.c_[np.interp(u, range(len(way)), way[:, 0]), np.interp(u, range(len(way)), way[:, 1])]
    for _ in range(3):
        way[1:-1] = (way[:-2] + way[1:-1] * 2 + way[2:]) / 4
    near = (np.abs(X) < 0.75) & (np.abs(Y) < 0.6) & (front > 0)
    q = np.stack([X[near], Y[near]], -1)
    dist = np.full(len(q), 9.0)
    for i, (m, k) in enumerate(zip(way, u)):
        end = min(k, u[-1] - k)
        wide = 0.100 + 0.06 * np.exp(-(end / 0.9) ** 2)     # thicker at its heads
        dist = np.minimum(dist, np.hypot(q[:, 0] - m[0], q[:, 1] - m[1]) / wide)
    snake = np.zeros(X.shape, np.float32)
    snake[near] = np.clip(1 - dist, 0, 1) ** 0.5
    ring = np.maximum(outer, inner) * front
    on = np.maximum(soft(ring, 0.25, 0.5), soft(snake, 0.05, 0.4))
    high = np.maximum(np.sqrt(np.clip(ring, 0, 1)), snake) * on
    gold = np.array([0.95, 0.60, 0.20], np.float32)
    red = bell(np.minimum(np.abs(r - 0.95), np.abs(r - 0.71)), 0.12) * front * (1 - on) * 0.6      # the skin beside it is a little drawn
    colour = colour * (1 - red[..., None] * np.array([0.1, 0.4, 0.4], np.float32))
    return colour * (1 - on[..., None]) + gold * on[..., None], height + 0.0011 * high, shine * (1 - on) + 0.8 * on, on


def bumps(p, height, on):
    """The bumps as the game reads them, from metres of height on metres of skin."""
    k = 1
    along, down = (np.roll(p, -k, 1) - np.roll(p, k, 1)) / (2 * k), (np.roll(p, -k, 0) - np.roll(p, k, 0)) / (2 * k)
    hx, hy = (np.roll(height, -k, 1) - np.roll(height, k, 1)) / (2 * k), (np.roll(height, -k, 0) - np.roll(height, k, 0)) / (2 * k)
    good = on & np.roll(on, -k, 0) & np.roll(on, k, 0) & np.roll(on, -k, 1) & np.roll(on, k, 1)
    lx, ly = np.linalg.norm(along, axis=-1), np.linalg.norm(down, axis=-1)
    good &= (lx > 1e-6) & (ly > 1e-6) & (lx < 0.004) & (ly < 0.004)
    nx, ny = np.where(good, -hx / np.maximum(lx, 1e-6), 0), np.where(good, hy / np.maximum(ly, 1e-6), 0)
    return unit(np.stack([np.clip(nx, -1.6, 1.6), np.clip(ny, -1.6, 1.6), np.ones_like(nx)], -1).astype(np.float32))


def lashes(h, q, look, rng, dark):
    """Single lashes along the upper lids, and shorter ones below."""
    v, t = q["v"], q["t"]
    if look.get("lash") == 0:
        return q, 0
    d, k = h.lid(v)
    V, N, J, W, F = [], [], [], [], []
    for side, (c, r) in enumerate(h.eyes):
        out = 1 if side == 0 else -1
        for upper, many, long in ((True, 170, 0.0054 * look.get("lash", 1.0)), (False, 70, 0.0026)):
            rim = np.nonzero((k == side) & (np.abs(d) < 0.0022) & (v[:, 2] > c[2]) & (np.abs(v[:, 1] - c[1]) < 0.0085) & ((v[:, 1] > c[1] + 0.0005) if upper else (v[:, 1] < c[1] - 0.0015)))[0]
            if len(rim) < 5:
                continue
            xs = np.linspace(v[rim, 0].min(), v[rim, 0].max(), many)
            for x in xs + rng.normal(size=many) * 0.0002:
                u = (x - c[0]) * out / r                     # -1 at the nose, 1 outside
                if u < -0.72:
                    continue
                w = bell(v[rim, 0] - x, 0.0016) * bell(d[rim], 0.0012) + 1e-9
                m = (v[rim] * w[:, None]).sum(0) / w.sum()
                off = m - c
                m = c + off / np.linalg.norm(off) * (r + 0.0004)
                near = rim[np.linalg.norm(v[rim] - m, axis=1).argmin()]
                way = unit(np.array([out * (0.25 + 0.55 * max(u, 0)) + rng.normal() * 0.08, (-0.1 if upper else -0.45), 0.9]))
                lift = np.array([0, 1.0 if upper else -0.55, 0])
                size = long * (0.7 + 0.35 * bell(u - 0.35, 0.6)) * (0.8 + 0.35 * rng.random())
                across = unit(np.cross(way, [0, 1, 0])) * 0.00014
                points = [m + way * size * s + lift * size * 0.5 * s * s for s in (0, 0.35, 0.7, 1)]
                i = len(V)
                for s, m_ in enumerate(points):
                    for e in ((-1, 1) if s < 3 else (0,)):
                        V.append(m_ + across * e * (1 - s * 0.28)), N.append(unit(way + [0, 0.6, 0])), J.append(q["j"][near]), W.append(q["w"][near])
                for a, b, c_ in ((0, 1, 2), (1, 3, 2), (2, 3, 4), (3, 5, 4), (4, 5, 6)):
                    F += [(i + a, i + b, i + c_), (i + a, i + c_, i + b)]
    if not V:
        return q, 0
    at = len(v)
    return {"v": np.concatenate([v, V]), "n": np.concatenate([q["n"], N]), "t": np.concatenate([t, np.tile(dark, (len(V), 1))]), "j": np.concatenate([q["j"], J]),
            "w": np.concatenate([q["w"], W]), "f": np.concatenate([q["f"], np.array(F) + at])}, len(F)


def nearest(p, v, many=6):
    """The numbers of the nearest points of v, and how far they are."""
    out, far = np.zeros((len(p), many), int), np.zeros((len(p), many))
    for i in range(0, len(p), 512):
        d = np.linalg.norm(p[i:i + 512, None] - v[None], axis=2)
        k = np.argpartition(d, many, axis=1)[:, :many]
        e = np.take_along_axis(d, k, 1)
        o = e.argsort(1)
        out[i:i + 512], far[i:i + 512] = np.take_along_axis(k, o, 1), np.take_along_axis(e, o, 1)
    return out, far


def put(g, q, material, colours=None):
    joint = np.uint8 if q["j"].max() < 256 else np.uint16
    a = {"POSITION": g.add(q["v"].astype(np.float32), "VEC3", 34962), "NORMAL": g.add(unit(q["n"]).astype(np.float32), "VEC3", 34962), "TEXCOORD_0": g.add(q["t"].astype(np.float32), "VEC2", 34962),
         "JOINTS_0": g.add(q["j"].astype(joint), "VEC4", 34962), "WEIGHTS_0": g.add(q["w"].astype(np.float32), "VEC4", 34962)}
    if colours is not None:
        a["COLOR_0"] = g.add(colours.astype(np.float32), "VEC4", 34962)
    return {"attributes": a, "indices": g.add(q["f"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963), "material": material}


def new_material(g, name, picture, **more):
    """A material whose picture is content/people/PICTURE_c.png."""
    d = g.doc
    with open(os.path.join(OUT, picture + "_c.png"), "rb") as f:
        data = f.read()
    g.blob.extend(bytes(-len(g.blob) % 4))
    d["bufferViews"].append({"buffer": 0, "byteOffset": len(g.blob), "byteLength": len(data)})
    g.blob.extend(data)
    d["images"].append({"name": picture, "bufferView": len(d["bufferViews"]) - 1, "mimeType": "image/png"})
    d["textures"].append({"source": len(d["images"]) - 1})
    d["materials"].append({"name": name, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.5, "baseColorTexture": {"index": len(d["textures"]) - 1}}, **more})
    return len(d["materials"]) - 1


def save(name, a):
    a = (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    Image.fromarray(a, "RGBA" if a.shape[2] == 4 else "RGB").save(os.path.join(OUT, name + ".png"), compress_level=1, pnginfo=mark())


ROOT = {"carter": (0.33, 0.22, 0.1), "jackson": (0.05, 0.029, 0.016)}
# how long at the neck, the ears, above them, on top and at the crown (m); where the parting is; how far over the brow; colour
LOCKS = {"carter": dict(long=(0.02, 0.028, 0.045, 0.066, 0.072), part=-0.038, brow=0.036, across=1.0, tone=(0.43, 0.285, 0.12), full=1.0, mix=0.24),
         "jackson": dict(long=(0.014, 0.018, 0.024, 0.038, 0.044), part=0.024, brow=0.052, across=0.9, tone=(0.1, 0.06, 0.034), full=0.9)}


def forehead(g, h, name, look, head, prims, names, rng):
    """The brow above the face of those two was one plain colour: it gets the same skin as the face, and lies on it without a step."""
    k = next(i for i, n in enumerate(names) if "slot21 head fur" in n)
    q = hair.part(g, k)
    c = g.read(prims[k]["attributes"]["COLOR_0"]).astype(float)
    if c.max() > 1.5:
        c /= 255 if c.max() < 256 else 65535
    f = q["f"]
    ground = (c[f][:, :, 0] < 0.005).all(1)
    front = ground & (c[f][:, :, 1] < 0.92).any(1) & (q["v"][f][:, :, 2] > 0.0).all(1)
    hair.put_faces(g, k, f[~front])
    used, f = np.unique(f[front], return_inverse=True)
    s = {"v": q["v"][used], "n": unit(q["n"][used]), "j": q["j"][used], "w": q["w"][used], "f": f.reshape(-1, 3)}
    thick = c[used, 1]
    at = hair.welded(head["v"])
    e, uses = hair.edges(head["f"], at)
    first = np.zeros(at.max() + 1, int)
    first[at] = np.arange(len(at))
    rim = np.unique(e[uses == 1])
    rim = head["v"][first[rim]]
    rim = rim[(rim[:, 1] > h.eye[1] + 0.02) & (rim[:, 2] > 0)]
    n = unit(head["n"])
    i, d = nearest(s["v"], head["v"])
    w = 1 / (d + 1e-4) ** 2
    w /= w.sum(1, keepdims=True)
    their = unit((n[i] * w[..., None]).sum(1))
    off = ((s["v"][:, None] - head["v"][i]) * n[i]).sum(2)
    off = (off * w).sum(1)
    j, away = nearest(s["v"], rim, 4)
    above = ((s["v"] - rim[j].mean(1)) @ [0, 1, 0]) > 0
    away = np.where(above, away[:, 0], 0)
    lay = 1 - soft(away, 0.001, 0.022)
    s["v"] = s["v"] - their * (off * lay + np.where(above, 0.0001, 0.0014))[:, None]
    s["n"] = people.smooth_normals([s])[0]
    s["n"] = unit(s["n"] * (1 - lay)[:, None] + their * lay[:, None])
    turn = np.arctan2(s["v"][:, 0], s["v"][:, 2] + 0.03)
    low, high = s["v"][:, 1].min() - 0.002, s["v"][:, 1].max() + 0.002
    s["t"] = np.c_[0.5 + turn / 2.9, (high - s["v"][:, 1]) / (high - low)]
    size = SIZE // 2
    a, on = paint(s["t"], s["f"], np.concatenate([s["v"], s["n"], thick[:, None]], 1), size)
    p, no, thick = a[..., :3], unit(a[..., 3:6]), a[..., 6]
    plain = np.full((size, size, 4), 0.2, np.float32)
    colour, height, shine, whole = skin_of(h, look, p, no, plain, np.zeros((size, size), np.float32), rng)
    hairs = value_noise(np.stack([p[..., 0] * 1500, p[..., 1] * 330, p[..., 2] * 900], -1), 12) * 0.6 + value_noise(np.stack([p[..., 0] * 700, p[..., 1] * 200, p[..., 2] * 450], -1), 13) * 0.4
    under = (soft(thick + 0.55 * hairs, 0.35, 0.75) * soft(thick, 0.05, 0.3))[..., None]      # it grows thinner towards the brow, hair by hair
    colour = colour * (1 - under) + np.array(LOCKS[name]["tone"], np.float32) * (0.72 + 0.4 * hairs[..., None]) * under
    both = spread(np.concatenate([colour, (whole * (1 - under[..., 0]))[..., None], bumps(p, height, on), shine[..., None]], -1).astype(np.float32), on)
    title = "sg1_%s_head_brow" % name
    save(title + "_c", np.dstack([screen(both[..., :3]), both[..., 3]]))
    save(title + "_n", np.dstack([both[..., 4:7] * 0.5 + 0.5, both[..., 7]]))
    prims.append(put(g, s, new_material(g, "slot22 " + title, title)))
    return len(f) // 3


def strands(name, tone_):
    """The picture of the hair: eight locks side by side, roots at the top."""
    n = 1024
    rng = np.random.default_rng(11)
    colour, cover, high = np.zeros((n, n, 3)), np.zeros((n, n)), np.full((n, n), -1.0)
    y = np.arange(n) / n
    rows = np.arange(n)
    for lock in range(8):
        left, wide = lock * n // 8 + 7, n // 8 - 14
        tufts = rng.random(7), rng.uniform(0.62, 1.0, 7), rng.uniform(0.84, 1.14, 7)      # hairs that keep together, and end together
        for _ in range(230):
            root = rng.random()
            k = np.abs(tufts[0] - root).argmin()
            tip = tufts[0][k] * 0.55 + 0.5 * 0.2 + root * 0.25 + rng.normal(0, 0.035)
            long = min(tufts[1][k] * rng.uniform(0.82, 1.06), 0.99)
            wave = 0.02 * np.sin(y * 4 + k) + rng.normal(0, 0.012) * np.sin(y * rng.uniform(3, 6) + rng.uniform(0, 6))
            at = left + wide * np.clip(root + (tip - root) * y ** 1.6 + wave, 0, 1)
            tone = np.array(tone_) * tufts[2][k] * rng.uniform(0.72, 1.22) * (1 + rng.normal(0, 0.025, 3))
            up = rng.random()
            for dx in (-1, 0, 1):
                xs = np.clip((at + dx).astype(int), 0, n - 1)
                part = np.clip((long - y) / 0.16, 0, 1) * (1.0 if dx == 0 else 0.7)
                win = (up * (0.4 + 0.6 * part) > high[rows, xs]) & (part > 0.05)
                shade = (0.6 + 0.4 * soft(y, 0.0, 0.32) + 0.12 * y)[:, None] * (0.75 + 0.35 * up)
                colour[rows[win], xs[win]] = (tone * shade)[win] * (1.0 if dx == 0 else 0.86)
                high[rows[win], xs[win]] = (up * (0.4 + 0.6 * part))[win]
                cover[rows, xs] = np.maximum(cover[rows, xs], part)
    known = cover > 0.02                                   # colour under the clear parts, so that edges are not dark
    weight = blur(known.astype(float), 6) + 1e-4
    around = np.dstack([blur(colour[..., k] * known, 6) / weight for k in range(3)])
    colour = np.where(known[..., None], colour, around)
    up = blur(np.maximum(high, 0), 1)
    bump = unit(np.dstack([(np.roll(up, 1, 1) - np.roll(up, -1, 1)) * 0.9, (np.roll(up, -1, 0) - np.roll(up, 1, 0)) * 0.2, np.ones((n, n))]))
    save(name + "_strands_c", np.dstack([screen(colour), cover]))
    save(name + "_strands_n", np.dstack([bump * 0.5 + 0.5, np.full((n, n), 0.45)]))


def locks(g, h, name, head, painted, prims, names, rng):
    """Short hair in layers, parted at the side: some fifteen hundred locks that lie on the head and over each other."""
    cut = LOCKS[name]
    k = next(i for i, n in enumerate(names) if "slot21 head fur" in n)
    q = hair.part(g, k)
    c = g.read(prims[k]["attributes"]["COLOR_0"]).astype(float)
    first = c[:, 0] < 0.005
    f = q["f"]
    for i, n in enumerate(names):
        if "slot20 head fur" in n:
            hair.put_faces(g, i, hair.part(g, i)["f"][:1] * 0)
    f = f[first[f].all(1)]
    hair.put_faces(g, k, f)                                # only the ground of the old stays
    used, f = np.unique(f, return_inverse=True)
    v = np.concatenate([q["v"][used], head["v"]])
    n = np.concatenate([unit(q["n"][used]), unit(head["n"])])
    f = np.concatenate([f.reshape(-1, 3), head["f"] + len(used)])
    eye = h.eye
    grows = np.concatenate([c[used, 1], painted])
    ear = ((np.abs(v[:, 0]) > 0.064) & (v[:, 1] < eye[1] + 0.012) & (np.abs(v[:, 2] - h.ear[2]) < 0.028)) | ((np.abs(v[:, 0]) > 0.05) & (v[:, 1] < eye[1] - 0.012) & (v[:, 2] > h.ear[2] - 0.024))
    grows = np.where(ear | (v[:, 1] < eye[1] - 0.062) | ((np.abs(v[:, 0]) > 0.05) & (v[:, 1] < eye[1] - 0.04)), 0, grows)
    mid = v[f].mean(1)
    size = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) * soft(grows[f].mean(1), 0.25, 0.6)
    middle = np.array([0.0, eye[1] + 0.02, -0.02])
    top = np.array([cut["part"], 0.0])                     # the parting, in metres from the crown
    many, fine = 1700, 420
    way = unit(mid - middle)
    flat = way[:, [0, 2]] / np.maximum(np.linalg.norm(way[:, [0, 2]], axis=1, keepdims=True), 1e-6) * np.arccos(np.clip(way[:, 1], -1, 1))[:, None] * 0.095
    size *= 1 + 2 * bell(flat[:, 0] - top[0], 0.012) * soft(flat[:, 1], -0.05, -0.02) + 4 * soft(grows[f].mean(1), 0.97, 0.6)      # closer at the parting and along the hairline
    pick = rng.choice(len(f), many + fine, p=size / size.sum())
    u = rng.random((many + fine, 2))
    u = np.where(u.sum(1, keepdims=True) > 1, 1 - u, u)
    brim = 520                                             # short ones along the edge at the temples, over the ground of the others
    thick = grows[f].mean(1)
    size = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) * soft(thick, 0.1, 0.4) * soft(np.abs(mid[:, 0]), 0.036, 0.05) * soft(mid[:, 2], -0.02, 0.005) * soft(mid[:, 1], eye[1] + 0.006, eye[1] + 0.02)
    pick = np.r_[pick, rng.choice(len(f), brim, p=size / size.sum())]
    u = np.r_[u, rng.dirichlet([1, 1, 1], brim)[:, :2]]
    root = v[f[pick, 0]] * (1 - u.sum(1, keepdims=True)) + v[f[pick, 1]] * u[:, :1] + v[f[pick, 2]] * u[:, 1:]
    del mid

    def on_head(p):
        way = unit(p - middle)
        angle = np.arccos(np.clip(way[:, 1], -1, 1))
        flat = way[:, [0, 2]] / np.maximum(np.linalg.norm(way[:, [0, 2]], axis=1, keepdims=True), 1e-6)
        return flat * angle[:, None] * 0.095

    def back(uv):
        r = np.linalg.norm(uv, axis=1)
        a = r / 0.095
        flat = uv / np.maximum(r, 1e-6)[:, None]
        return np.c_[flat[:, 0] * np.sin(a), np.cos(a), flat[:, 1] * np.sin(a)]

    def ground(p):
        i, d = nearest(p, v, 6)
        w = 1 / (d + 0.002) ** 2
        w /= w.sum(1, keepdims=True)
        no = unit((n[i] * w[..., None]).sum(1))
        return p - no * (((p[:, None] - v[i]) * n[i]).sum(2) * w).sum(1)[:, None], no
    uv = on_head(root)
    a, b = np.array([top[0], -0.035]), np.array([top[0] * 0.6, 0.2])
    s = np.clip(((uv - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)[:, None]
    away = unit(np.c_[uv - (a + (b - a) * s) + rng.normal(0, 0.002, uv.shape), np.zeros(len(uv))])[:, :2]
    front = soft(uv[:, 1], 0.035, 0.085) * (1 - soft(np.abs(uv[:, 0]), 0.042, 0.062))
    temple = soft(np.abs(uv[:, 0]), 0.05, 0.07) * soft(uv[:, 1], -0.02, 0.02)      # there it is combed back
    want = unit(np.c_[away + np.c_[np.zeros(len(uv)), cut["across"] * front - 0.5 * temple], np.zeros(len(uv))])[:, :2]      # the fringe goes across the brow
    spin = rng.normal(0, 0.17, len(uv))
    want = np.c_[want[:, 0] * np.cos(spin) - want[:, 1] * np.sin(spin), want[:, 0] * np.sin(spin) + want[:, 1] * np.cos(spin)]
    height = root[:, 1] - eye[1]
    long = np.interp(height, [-0.06, -0.02, 0.03, 0.08, 0.13], cut["long"]) * rng.uniform(0.78, 1.16, len(uv)) * (1 - 0.12 * front)
    long[many + fine:] = rng.uniform(0.013, 0.024, brim)
    steps = 8

    def grow(long):
        p, no = ground(root)
        line, out = [p + no * 0.0006], [no]
        way = unit(back(uv + want * 0.006) - back(uv))
        for k in range(1, steps):
            t = k / (steps - 1)
            way = unit(way + np.array([0, -0.10 - 0.16 * t, 0]))
            way = unit(way - no * (way * no).sum(1, keepdims=True))
            p, no = ground(p + way * (long / (steps - 1))[:, None])
            crown = 0.0055 * soft(p[:, 1], eye[1] + 0.04, eye[1] + 0.1)
            rise = (0.0012 + lift * 0.0022 + ((0.0045 + crown) * cut["full"] + stray * 0.004) * np.sin(np.pi * min(t * 0.62, 0.5)))
            line.append(p + no * rise[:, None])
            out.append(no)
        return np.stack(line, 1), np.stack(out, 1)
    lift = rng.random(len(uv))
    stray = np.r_[np.zeros(many), rng.random(fine), np.zeros(brim)]
    lift[many + fine:] *= 0.5
    line, out = grow(long)
    x, y, z = np.abs(line[..., 0]), line[..., 1] - eye[1], line[..., 2]
    bad = ((x > 0.068) & (y < 0.003) & (np.abs(z - h.ear[2]) < 0.026)) | ((z > 0.045) & (y < cut["brow"] + 0.012 * lift[:, None]) & (x < 0.066)) | ((z >= 0.0) & (y < -0.012 - 0.01 * lift[:, None])) | (y < -0.074 - 0.008 * lift[:, None])
    bad[:, 0] = False
    stop = np.where(bad.any(1), bad.argmax(1), steps - 1)
    good = stop >= 2
    long = long * np.where(stop < steps - 1, (stop - 0.4) / (steps - 1), 1.0)
    line, out = grow(long)
    line, out = line[good], out[good]
    thin = np.arange(len(uv))[good] >= many
    short = np.arange(len(uv))[good] >= many + fine
    joint = q["j"][np.arange(len(q["v"])), q["w"].argmax(1)]
    return ribbons(g, name, cut, line, out, lift[good], thin, short, np.bincount(joint).argmax(), None, prims, rng)


def ribbons(g, name, cut, line, out, lift, thin, short, joint, held, prims, rng):
    """Locks along these lines: flat ribbons with the picture of hair on them."""
    steps = line.shape[1]
    m = len(line)
    along = unit(np.gradient(line, axis=1))
    side = unit(np.cross(along, out))
    tilt = rng.normal(0, 0.22, m)[:, None, None]
    side = unit(side * np.cos(tilt) + out * np.sin(tilt))
    t = np.linspace(0, 1, steps)
    thin = thin & ~short
    half = np.where(thin, rng.uniform(0.0014, 0.0026, m), rng.uniform(0.0042, 0.0064, m) * np.where(short, 0.62, 1))[:, None] * np.interp(t, [0, 0.25, 0.7, 1], [0.25 if cut.get("loose") else 0.8, 1.0, 0.95, 0.62])[None]
    V = np.stack([line - side * half[..., None], line + side * half[..., None]], 2).reshape(-1, 3)
    N = unit(np.stack([out - side * 0.35, out + side * 0.35], 2)).reshape(-1, 3)
    lock = rng.integers(0, 8, m)
    a, b = np.where(thin, rng.uniform(0.02, 0.07, m), 0.004), 0.0
    b = np.where(thin, a + 0.04, 0.121)
    T = np.stack([np.stack([np.repeat((lock / 8 + e)[:, None], steps, 1), np.repeat((0.24 + 0.745 * t if cut.get("loose") else 0.015 + 0.97 * t)[None], m, 0)], -1) for e in (a, b)], 2).reshape(-1, 2)
    deep = (0.62 + 0.38 * soft(t, 0.0, 0.45))[None] * (0.74 + 0.26 * lift[:, None])
    if cut.get("loose"):
        deep = 0.8 + 0.2 * lift[:, None] + 0 * deep
    C = np.repeat(deep.reshape(-1), 2)
    hue = np.repeat(rng.normal(0, 1, (m, 1)) * cut.get("mix", 0.16) + rng.normal(0, 0.05, (m, 1)), steps * 2, 0)      # some locks darker, those warmer
    i = (np.arange(m)[:, None] * steps * 2 + np.arange(steps - 1)[None] * 2).reshape(-1)
    F = np.concatenate([np.stack([i, i + 1, i + 2], 1), np.stack([i + 1, i + 3, i + 2], 1)])
    J, W = np.zeros((len(V), 4), int), np.zeros((len(V), 4))
    J[:, 0], W[:, 0] = joint, 1
    if held is not None:
        J, W = np.repeat(held[0], steps * 2, 0), np.repeat(held[1], steps * 2, 0)
    strands(name, cut["tone"])
    m_ = new_material(g, "slot23 %s_strands" % name, name + "_strands", alphaMode="MASK", alphaCutoff=0.4, doubleSided=True)
    prims.append(put(g, {"v": V, "n": N, "t": T, "j": J, "w": W, "f": F}, m_, np.c_[np.clip(C[:, None] * np.exp(hue * [0.8, 1.0, 1.25]), 0, 1), C]))
    return len(F)


# how the caps differ: turned back, the place of the middle of the seam, how wide and long, and how far to the side
CAPS = {"oneill": (0.0, (0.7465, 0.054), 1.0, 1.0, 0.006), "soldier": (0.27, (0.7485, 0.03), 1.09, 0.9, -0.0007)}


def peak(g, name, prims, names):
    """The cap gets a new peak: arched, three millimetres thick, with its rows of stitches."""
    k = next(i for i, n in enumerate(names) if "packs" in n)
    q = hair.part(g, k)
    turned, seam, wide, far, beside = CAPS[name]
    c_, s_ = np.cos(turned), np.sin(turned)
    piece = people.loose_parts(q)
    v = q["v"].copy()                                      # as if it were O'Neill's
    y, z = v[:, 1] - seam[0], v[:, 2] - seam[1]
    v[:, 1], v[:, 2] = 0.7465 + y * c_ - z * s_, 0.054 + (z * c_ + y * s_) / far
    cap = max(np.unique(piece), key=lambda p: v[piece == p][:, 1].max())
    mine = piece == cap
    old = mine & (v[:, 2] > 0.0735) & (v[:, 1] < 0.7475)
    a, b, c = (v[q["f"][:, i]] for i in range(3))
    flat = np.abs(unit(np.cross(b - a, c - a))[:, 1]) > 0.55
    of = np.where(flat, old[q["f"]].any(1), old[q["f"]].all(1)) & (v[q["f"]][:, :, 1] < 0.7485).all(1)
    t0 = np.array([0.712, 0.895])                         # a plain piece of the cloth
    # how much of the picture goes on a metre
    f = q["f"][mine[q["f"]].all(1)]
    scale = np.median(np.linalg.norm(q["t"][f[:, 0]] - q["t"][f[:, 1]], axis=1) / np.maximum(np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1), 1e-5))
    m, rows = 65, 34
    a = np.linspace(-1, 1, m) * np.pi / 2
    x = 0.0585 * np.sin(a)
    inner = np.stack([x * 0.99, 0.7465 - 0.036 * np.abs(x / 0.0585) ** 6, 0.054 - 0.01 * np.abs(x / 0.0585) ** 4], 1)
    outer = np.stack([x, 0.7345 - 0.0290 * (x / 0.0585) ** 2, 0.071 + 0.0735 * np.cos(a) ** 0.95], 1)
    t = np.r_[np.linspace(0, 0.9, rows - 7), 0.93, 0.955, 0.975, 0.99, 0.998, 1.0, 1.0]
    p = inner[:, None] * (1 - t[None, :, None]) + outer[:, None] * t[None, :, None]
    p[..., 1] += 0.0022 * np.sin(np.pi * t)[None]
    thick = 0.0016 * np.sqrt(np.clip(1 - ((t - 0.94) / 0.06).clip(0) ** 2, 0, 1))
    seams = sum(bell(t - s, 0.012) for s in (0.36, 0.5, 0.64, 0.78, 0.9))
    along, across = np.gradient(p, axis=1) + 1e-9, np.gradient(p, axis=0)
    no = unit(np.cross(along, across))
    no *= np.sign(no[..., 1:2])
    up, down = p + no * (thick - 0.00035 * seams)[None, :, None], p - no * (thick - 0.00025 * seams)[None, :, None]
    V = np.concatenate([up.reshape(-1, 3), down.reshape(-1, 3)]) * [wide, 1, 1] + [beside, 0, 0]
    i = (np.arange(m - 1)[:, None] * rows + np.arange(rows - 1)[None]).reshape(-1)
    F = np.concatenate([np.stack([i, i + rows, i + 1], 1), np.stack([i + 1, i + rows, i + rows + 1], 1)])
    a, b, c = (V[F[:, e]] for e in range(3))
    if np.cross(b - a, c - a)[:, 1].mean() < 0:
        F = F[:, ::-1]
    F = np.concatenate([F, F[:, ::-1] + m * rows])
    new = {"v": V, "f": F, "n": np.concatenate([no.reshape(-1, 3), -no.reshape(-1, 3)])}
    new["n"] = people.smooth_normals([new])[0]
    new["t"] = t0 + np.c_[V[:, 0], V[:, 2] - 0.1] * scale
    y, z = V[:, 1] - 0.7465, (V[:, 2] - 0.054) * far
    V[:, 1], V[:, 2] = seam[0] + y * c_ + z * s_, seam[1] + z * c_ - y * s_
    y, z = new["n"][:, 1].copy(), new["n"][:, 2].copy()
    new["n"][:, 1], new["n"][:, 2] = y * c_ + z * s_, z * c_ - y * s_
    v = q["v"]
    near = nearest(V, v[mine], 1)[0][:, 0]
    new["j"], new["w"] = q["j"][mine][near], q["w"][mine][near]
    q["f"] = q["f"][~of]
    q = {c: np.concatenate([q[c], new[c]]) for c in "vntjw"} | {"f": np.concatenate([q["f"], F + len(v)])}
    old = prims[k]
    prims[k] = put(g, q, old["material"])
    if "TEXCOORD_1" in old["attributes"]:
        u = g.read(old["attributes"]["TEXCOORD_1"]).astype(np.float32)
        prims[k]["attributes"]["TEXCOORD_1"] = g.add(np.concatenate([u, np.zeros((len(V), 2), np.float32)]), "VEC2", 34962)
    print("   its cloth is at", t0.round(3), "of the picture, %.2f of it on a metre" % scale)
    print("the cap: %d triangles of the old peak gone, %d new" % (of.sum(), len(F)))


# the lining of the collar, and its outside, as boxes of the picture
COLLAR = {"oneill": ("sg1_tex.utx.sg1_oneill_torso", [(0.015, 0.0, 0.31, 0.3), (0.75, 0.18, 1.0, 0.47)]), "tealc": ("sg1_tex.utx.sg1_tealc_torso", [(0.03, 0.0, 0.33, 0.17), (0.645, 0.16, 0.9, 0.44)])}


def collar(name):
    """The lining of the collars was left black in the painting: it is of the cloth of the jacket."""
    title, boxes = COLLAR[name]
    g = people.File(keep_first(os.path.join(OUT, name + ".glb")))
    old = keep_first(os.path.join(OUT, title + "_c.png"))
    a = np.asarray(Image.open(old).convert("RGBA")).astype(np.float32) / 255
    size = a.shape[0]
    n = len(g.doc["meshes"][0]["primitives"])
    q = hair.part(g, next(i for i in range(n) if "torso" in hair.what(g, i)))
    mid, at = q["v"][q["f"]].mean(1), q["t"][q["f"]]
    near = (mid[:, 1] > 0.44) & (np.abs(mid[:, 0]) < 0.15)
    light = linear(a[..., :3])
    green = (light[..., 1] > light[..., 2] * 1.6) & (light[..., 1] > 0.02)
    done = 0
    for left, top, right, low in boxes:
        inside = near & (at[..., 0] > left).all(1) & (at[..., 0] < right).all(1) & (at[..., 1] > top).all(1) & (at[..., 1] < low).all(1)
        if left > 0.5:                                     # outside, the strap of the vest lies beside it
            c = at.mean(1)
            some = green[np.clip((c[:, 1] * size).astype(int), 0, size - 1), np.clip((c[:, 0] * size).astype(int), 0, size - 1)]
            inside &= some
        _, on = paint(q["t"], q["f"][inside], np.zeros((len(q["v"]), 1)), size)
        on = blur(on.astype(np.float32), size // 340) > 0.02
        box = np.zeros_like(on)
        box[int(top * size):int(low * size), int(left * size):int(right * size)] = True
        cloth = np.median(light[green & box], 0)
        w = blur((green & box).astype(np.float32), size // 170)
        w[green] = 1
        fill = on & ~green
        shade = 0.92 + 0.1 * blur(np.random.default_rng(3).random((size, size)).astype(np.float32), size // 100)
        light[fill] = (cloth * shade[..., None])[fill]
        a[..., 3][fill] = 1
        done += fill.sum()
    save(title + "_c", np.dstack([screen(light), a[..., 3]]))
    print("%s's collar: %d dots of lining" % (name, done))


def keep_first(path):
    """The first time what is there is put aside; later that is what is worked on."""
    old = os.path.join(OUT, "before", os.path.basename(path))
    if not os.path.exists(old):
        os.makedirs(os.path.dirname(old), exist_ok=True)
        shutil.copy2(path, old)
    return old


def parted(g, name, look, k, prims, names):
    """Takes the face and the eyes out of a part that has more in it. Returns the number of the face, and its picture."""
    q = hair.part(g, k)
    f = q["f"]
    t = q["t"][f] - np.floor(q["t"][f].min(1, keepdims=True) + 1e-4)
    piece = people.loose_parts(q)
    of = piece[f[:, 0]]
    m = g.doc["materials"][prims[k]["material"]]
    title = g.doc["images"][g.doc["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["name"]
    path = os.path.join(OUT, title + "_c.png")
    picture = Image.open(path)
    balls = []
    for e in np.unique(of):
        v = q["v"][piece == e]
        size, mid = np.ptp(v, axis=0), (v.max(0) + v.min(0)) / 2
        if 0.025 < size[0] < 0.05 and 0.025 < size[1] < 0.055 and 0.02 < abs(mid[0]) < 0.045 and mid[1] > 0.55:
            balls.append((e, mid))
    assert len(balls) == 2, (name, balls)
    ball = np.isin(of, [e for e, _ in balls])
    s = people.take_faces(q, ball)
    for side in (1, -1):
        mine = s["v"][:, 0] * side > 0
        away = np.linalg.norm(np.mod(s["t"][mine], 1) - look["iris"], axis=1)
        mid = (s["v"][mine] * bell(away, 0.012)[:, None]).sum(0) / bell(away, 0.012).sum()      # where the painting has the pupil
        s["t"][mine] = np.c_[0.5 + (s["v"][mine, 0] - mid[0]) * 36, 0.49 - (s["v"][mine, 1] - mid[1]) * 36]
    save("sg1_%s_eye_c" % name, np.full((8, 8, 4), 0.5))
    save("sg1_%s_eye_n" % name, np.tile([0.5, 0.5, 1.0, 0.5], (8, 8, 1)))
    prims.append(put(g, s, new_material(g, "slot30 sg1_%s_eye" % name, "sg1_%s_eye" % name)))
    left, top, right, low = look["whole"]
    inside = ~ball & ((t > [left - 0.002, top - 0.002]) & (t < [right + 0.002, low + 0.002])).all((1, 2)) & (q["v"][f][:, :, 1] > min(c[1] for _, c in balls) - 0.24).all(1)
    main = max(np.unique(of[inside]), key=lambda e: (of[inside] == e).sum())
    inside &= of == main
    a = linear(np.asarray(picture.convert("RGB")).astype(np.float32) / 255)
    if look.get("skinned"):                                # the hood lies in the same box
        c = t.mean(1)
        c = blur3(a)[np.clip((c[:, 1] * a.shape[0]).astype(int), 0, a.shape[0] - 1), np.clip((c[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1)]
        mid = q["v"][f].mean(1)
        inside &= (c[:, 0] > c[:, 2] * 1.5) | ((mid[:, 1] < balls[0][1][1] - 0.02) & (mid[:, 2] > 0.0))      # and the shadow under the chin is skin
    if look.get("skinned"):                                # what is left of the skin above the face is under the hair: it gets the colour of that
        mid = q["v"][f].mean(1)
        c = t.mean(1)
        c = blur3(a)[np.clip((c[:, 1] * a.shape[0]).astype(int), 0, a.shape[0] - 1), np.clip((c[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1)]
        eye = balls[0][1][1]
        scalp = ~inside & ~ball & (of == main) & (mid[:, 1] > eye + 0.002) & (mid[:, 2] > -0.12) & ~((np.abs(mid[:, 0]) > 0.066) & (mid[:, 1] < eye + 0.025))
        low_ = blur3(a).sum(2)
        low_[:20], low_[-20:], low_[:, :20], low_[:, -20:] = 9, 9, 9, 9
        dark = np.unravel_index(low_.argmin(), low_.shape)
        spot = np.array([(dark[1] + 0.5) / a.shape[1], (dark[0] + 0.5) / a.shape[0]])
        each = blur3(a)[np.clip((t[..., 1] * a.shape[0]).astype(int), 0, a.shape[0] - 1), np.clip((t[..., 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1)]
        light = scalp & (each.sum(2).max(1) > 0.03)         # by its lightest corner: the rim ran round the hair as a pale line
        new_t = q["t"].copy()
        new_t[np.unique(f[light])] = spot
        prims[k]["attributes"]["TEXCOORD_0"] = g.add(new_t.astype(np.float32), "VEC2", 34962)
        print("%s: %d triangles of scalp made dark, colour there %s" % (name, light.sum(), a[dark].round(4)))
        for i, n in enumerate(names):                      # the painted hair is another part, and has a rim of skin round the forehead
            if i == k or "head_SS" not in n:
                continue
            o = hair.part(g, i)
            u = np.mod(o["t"], 1)
            c = blur3(a)[np.clip((u[:, 1] * a.shape[0]).astype(int), 0, a.shape[0] - 1), np.clip((u[:, 0] * a.shape[1]).astype(int), 0, a.shape[1] - 1)]
            rim = (o["v"][:, 1] > eye + 0.004) & (o["v"][:, 2] > 0.05) & (np.abs(o["v"][:, 0]) < 0.085) & (c[:, 0] > c[:, 2] * 1.4) & (c.sum(1) > 0.03)
            o["t"][rim] = spot
            prims[i]["attributes"]["TEXCOORD_0"] = g.add(o["t"].astype(np.float32), "VEC2", 34962)
            print("%s: %d corners at the rim of %s made dark" % (name, rim.sum(), n))
    # each corner has one place in the picture here, though the original goes round it
    used, new = np.unique(np.c_[f[inside].reshape(-1), np.round(t[inside].reshape(-1, 2) - q["t"][f[inside]].reshape(-1, 2)).astype(int)], axis=0, return_inverse=True)
    s = {c: q[c][used[:, 0]] for c in "vnjw"}
    s["t"] = (q["t"][used[:, 0]] + used[:, 1:] - [left, top]) / [right - left, low - top]
    s["t"] = np.clip(s["t"], 0.0005, 0.9995)
    s["f"] = new.reshape(-1, 3)
    hair.put_faces(g, k, f[~inside & ~ball])
    w, h = picture.size
    crop = picture.crop((int(left * w), int(top * h), int(right * w), int(low * h)))
    face = "sg1_%s_head_face" % name
    crop.convert("RGBA").resize((64, 64)).save(os.path.join(OUT, face + "_c.png"))
    prims.append(put(g, s, new_material(g, "slot31 " + face, face)))
    names[:] = [hair.what(g, i) for i in range(len(prims))]
    print("%s: %d triangles of face taken out of %s" % (name, inside.sum(), title))
    a = np.asarray(crop.convert("RGBA")).copy()            # what the alpha says there is about something else
    a[..., 3] = 255
    return len(prims) - 1, Image.fromarray(a, "RGBA")


def blur3(a):
    return np.dstack([blur(a[..., i], 3) for i in range(3)])


def skin_tile():
    """45 mm of skin, which repeats: pores a good millimetre apart, the fine creases between them, and slow clouds that say how rough it is."""
    n, cells = 1024, 40
    rng = np.random.default_rng(3)
    y, x = np.mgrid[0:n, 0:n] / n * cells
    i, j = y.astype(int), x.astype(int)
    at, big = rng.random((cells, cells, 2)) * 0.8 + 0.1, rng.random((cells, cells))
    one_, two, size = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n))
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            a, b = (i + di) % cells, (j + dj) % cells
            d = np.hypot(y - i - di - at[a, b, 0], x - j - dj - at[a, b, 1])
            nearer = d < one_
            two = np.where(nearer, one_, np.minimum(two, d))
            size = np.where(nearer, big[a, b], size)
            one_ = np.where(nearer, d, one_)

    def cloud(many, seed):
        r = np.random.default_rng(seed).random((many, many)).astype(np.float32)
        r = np.pad(r, 4, mode="wrap")
        k = n // many
        return np.asarray(Image.fromarray(r, "F").resize((r.shape[0] * k,) * 2, Image.BICUBIC))[4 * k:4 * k + n, 4 * k:4 * k + n]
    pit = np.exp(-(one_ / (0.17 + 0.13 * size)) ** 2) * (0.35 + 0.65 * size)
    crease = np.exp(-((two - one_) / 0.1) ** 2) * (0.3 + 0.7 * cloud(16, 4))
    height = -1.0 * pit - 0.42 * crease + 0.35 * (cloud(256, 5) - 0.5) + 0.5 * (cloud(32, 6) - 0.5)
    height = blur(np.pad(height, 8, mode="wrap"), 1)[8:-8, 8:-8]
    gx, gy = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 3.6, (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 3.6
    m = unit(np.dstack([-gx, gy, np.ones((n, n))]))
    rough = np.clip(0.5 + 0.55 * (cloud(8, 7) * 0.55 + cloud(32, 8) * 0.45 - 0.5) + 0.2 * pit, 0, 1)
    shade = np.clip(1 - 0.3 * pit - 0.07 * crease, 0, 1)
    save("skin", np.dstack([m[..., 0] * 0.5 + 0.5, m[..., 1] * 0.5 + 0.5, rough, shade]))


def fit(title, q):
    """How often 45 mm go on a picture: kept for the game."""
    f = q["f"]
    room = np.linalg.norm(np.cross(q["v"][f[:, 1]] - q["v"][f[:, 0]], q["v"][f[:, 2]] - q["v"][f[:, 0]]), axis=1)
    a, b = q["t"][f[:, 1]] - q["t"][f[:, 0]], q["t"][f[:, 2]] - q["t"][f[:, 0]]
    flat = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])
    good = flat > 1e-10
    return title, float(np.median(np.sqrt(room[good] / flat[good])) / 0.045)


def one(name):
    look = FACE[name]
    path = os.path.join(OUT, name + ".glb")
    g = people.File(path)
    if g.doc["asset"].get("extras", {}).get("face"):
        g = people.File(keep_first(path))
    else:                                                  # made anew by the tools before this one
        os.makedirs(os.path.join(OUT, "before"), exist_ok=True)
        shutil.copy2(path, os.path.join(OUT, "before", name + ".glb"))
    rng = np.random.default_rng(len(name) * 7 + 1)
    prims = g.doc["meshes"][0]["primitives"]
    names = [hair.what(g, k) for k in range(len(prims))]
    k = next(i for i, n in enumerate(names) if (n.endswith(look["head"]) if look.get("skinned") else look["head"].lower() in n.lower()) and "hair" not in n.lower() and "fur" not in n)
    rest = k
    if "whole" in look:
        k, crop = parted(g, name, look, k, prims, names)
    if name == "doctor":                                    # the painted ponytail of the original goes: her hair is grown anew
        q = hair.part(g, rest)                              # her hands are in the same piece, and stay
        hair.put_faces(g, rest, q["f"][q["v"][q["f"]].mean(1)[:, 1] < q["v"][:, 1].max() - 0.4])
    eyes = [i for i, n in enumerate(names) if "eye" in n.lower()]
    q = hair.part(g, k)
    h = Head(g, name, q, np.concatenate([hair.part(g, i)["v"] for i in eyes]), look)
    q["v"] = shape.settle(h, q, *shape.WANT[name].get("calm", ()))
    q["n"] = people.smooth_normals([q])[0]
    prims[k] = put(g, q, prims[k]["material"])
    h = Head(g, name, q, np.concatenate([hair.part(g, i)["v"] for i in eyes]), look)
    balls, old_eyes, centres = shape.reshape(g, name, h, q["v"], prims)
    prims[old_eyes[0]] = put(g, balls, prims[old_eyes[0]]["material"], balls["c"])
    for i in old_eyes[1:]:
        hair.put_faces(g, i, np.zeros((1, 3), int))
    q = hair.part(g, k)
    h = Head(g, name, q, balls["v"], look)
    h.eyes = centres
    print("%s: eyes %s apart %.1f mm radius %.1f, nose %s, mouth %s half %.1f mm" % (name, h.eye.round(3), h.apart * 1000, h.eyes[0][1] * 1000, (h.nose - h.eye).round(3), (h.mouth - h.eye).round(3), h.half * 1000))
    m = g.doc["materials"][prims[k]["material"]]
    title = g.doc["images"][g.doc["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["name"]
    file = os.path.join(OUT, title + "_c.png")
    if "whole" in look:
        old = crop
    else:
        if not os.path.exists(os.path.join(OUT, "before", title + "_c.png")) or not Image.open(file).info.get("face"):
            shutil.copy2(file, os.path.join(OUT, "before", title + "_c.png"))
        old = Image.open(os.path.join(OUT, "before", title + "_c.png"))
    old = old.convert("RGBA")                              # colour and alpha each by itself: where the alpha is 0 there is colour too
    old = np.dstack([np.asarray(c.resize((SIZE, SIZE), Image.LANCZOS)) for c in old.split()]).astype(np.float32) / 255
    alpha = old[..., 3]
    old = np.concatenate([linear(old[..., :3]).astype(np.float32), alpha[..., None]], -1)
    # the shape
    q["v"] = q["v"] + unit(q["n"]) * coarse(h, q["v"], look)[:, None]
    short = name == "carter"                               # a shorter neck: the nape goes back when the head does
    neck = ("browat" not in look) * soft(h.eye[1] - (0.055 if short else 0.112) - q["v"][:, 1], 0, 0.04 if short else 0.02) * soft(-q["v"][:, 2], 0.03, 0.05) * (0.27 if short else 0.1)      # what came through the collar behind
    q["v"][:, [0, 2]] += (np.array([h.x, -0.045]) - q["v"][:, [0, 2]]) * neck[:, None]
    q["n"] = people.smooth_normals([q])[0]
    # the picture
    t = q["t"] - np.floor(q["t"].min(0) + 1e-6)
    a, on = paint(t, q["f"], np.concatenate([q["v"], q["n"]], 1), SIZE)
    p, n = a[..., :3], unit(a[..., 3:])
    lum = old[..., :3] @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    face_ = on & (alpha > 0.9) & (p[..., 2] > h.eye[2] - 0.05)
    usual = np.median(lum[face_])
    if "light" not in look:                                # the colour that the painting has where it is neither in shadow nor hair
        some = old[..., :3][face_ & (lum > np.quantile(lum[face_], 0.55)) & (lum < np.quantile(lum[face_], 0.9))]
        tone = np.median(some, 0)
        print("%s: the painted skin is %s" % (name, tone.round(3)))
        want = np.array(look.get("tone", tone * look.get("gain", 1.0)))
        old[..., :3] *= (want / tone).astype(np.float32)
        lum, usual = old[..., :3] @ np.array([0.2126, 0.7152, 0.0722], np.float32), usual * (want @ [0.2126, 0.7152, 0.0722]) / (tone @ [0.2126, 0.7152, 0.0722])
        look = {**look, "light": want @ [0.2126, 0.7152, 0.0722], "tint": want / (want @ [0.2126, 0.7152, 0.0722])}
    dark = 1 - soft(blur(lum, 3).astype(np.float32), usual * 0.18, usual * 0.55)
    x, y, z = np.abs(p[..., 0] - h.x), p[..., 1] - h.eye[1], p[..., 2] - h.eye[2]
    place = np.maximum(soft(-z, 0.05, 0.075), soft(y, 0.055, 0.07)) * soft(y + 0.55 * np.minimum(z + 0.08, 0), -0.075, -0.045)
    was_hair = dark * place * (1 - soft(x, 0.0795, 0.083) * (np.abs(y + 0.01) < 0.035))
    was_hair = was_hair * soft(np.hypot((p[..., 1] - h.ear[1]) / 0.034, (p[..., 2] - h.ear[2]) / 0.021) + 9 * (x < 0.055), 0.9, 1.15)      # none in the ears
    if name in ROOT:
        old[..., :3] = old[..., :3] * (1 - was_hair[..., None]) + np.array(ROOT[name], np.float32) * 0.4 * was_hair[..., None]
    if "fringe" in look:
        old[..., :3] *= 1 + (look.get("hair", 1.0) - 1) * dark[..., None]
        was_hair = np.maximum(was_hair, look["fringe"] * np.maximum(soft(-z, 0.045, 0.07), soft(y, 0.058, 0.075)))
    if name == "doctor":
        was_hair = was_hair * soft(-np.hypot((p[..., 1] - h.ear[1]) / 0.026, (p[..., 2] - h.ear[2]) / 0.022) - 9 * (x < 0.055) - 9 * (y > 0.0075), -1.1, -0.9)      # only what is painted in the ears
    # cloth at the neck: from below, until skin begins
    warm = blur((alpha > 0.5).astype(np.float32), 4) > 0.6
    row = np.arange(SIZE)[:, None]
    foot = np.where(warm & (row > SIZE * 0.55), row, 0).max(0)
    few = foot[::8]                                        # a shadow under the chin is no cloth: what most of the neighbours say
    wide = len(few) // 9
    few = np.sort(np.lib.stride_tricks.sliding_window_view(np.pad(few, wide, mode="edge"), 2 * wide + 1), 1)[:, int(wide * 1.5)]
    foot = np.interp(np.arange(SIZE), np.arange(len(few)) * 8 + 4, np.convolve(np.pad(few, 5, mode="edge"), np.ones(11) / 11, "valid"))
    # the hem of the shirt is a plane round the neck, not the edge of a painting
    cols = np.arange(SIZE // 40, SIZE, SIZE // 40)
    rows = np.clip(foot[cols].astype(int) - 3, 0, SIZE - 1)
    good = on[rows, cols] & (p[rows, cols, 1] < h.eye[1] - 0.09)
    b = p[rows, cols][good]
    tilt = np.polyfit(b[:, 2], b[:, 1], 1) if len(b) > 8 else [0, h.eye[1] - 0.16]
    tilt[0] = np.clip(tilt[0], -0.9, 0.1)
    off = np.median(b[:, 1] - tilt[0] * b[:, 2]) if len(b) > 8 else tilt[1]
    print("%s: the shirt begins %.0f mm below the eyes in front, slope %.2f, from %d places" % (name, (h.eye[1] - off - tilt[0] * 0.04) * 1000, tilt[0], len(b)))
    deep = off + tilt[0] * p[..., 2] - p[..., 1]
    cloth = (soft(deep, -0.0004, 0.0004) * (p[..., 1] < h.eye[1] - 0.08)).astype(np.float32)
    if name == "tealc":                                    # a shaved head: what the picture painted as hair is skin
        was_hair = was_hair * 0
    colour, height, shine, whole = skin_of(h, look, p, n, old, was_hair.astype(np.float32), rng)
    if name == "soldier":                                  # what the cap throws on the brow is no hair
        i = next(i for i, n in enumerate(names) if "slot20 head fur" in n)
        a, b = hair.part(g, i), hair.part(g, i)["v"]
        hair.put_faces(g, i, a["f"][(b[a["f"]][:, :, 2] < h.eye[2] - 0.05).all(1)])
    if name == "tealc":                                    # the mark of Apophis; sideburns, where there is hair to thin
        i = next((i for i, n in enumerate(names) if "slot20 head fur" in n), None)
        if i is not None:
            a = hair.part(g, i)["v"]
            c = g.read(prims[i]["attributes"]["COLOR_0"]).astype(np.float32)
            c /= 65535 if c.max() > 256 else 255 if c.max() > 1.5 else 1
            burn = soft(np.abs(a[:, 0]), 0.055, 0.062) * soft(a[:, 2], h.eye[2] - 0.095, h.eye[2] - 0.085)
            c[:, 1] *= 1 - burn * soft(h.eye[1] + 0.004 - a[:, 1], -0.012, 0.012)
            prims[i]["attributes"]["COLOR_0"] = g.add(c, "VEC4", 34962)
        colour, height, shine, _ = emblem(h, p, colour, height, shine)
    if look.get("skinned"):                                # his hair is a cap with a straight edge: before it, it thins out hair by hair
        at = hair.welded(q["v"])
        e, uses = hair.edges(q["f"], at)
        first = np.zeros(at.max() + 1, int)
        first[at] = np.arange(len(at))
        rim = q["v"][first[np.unique(e[uses == 1])]]
        rim = rim[(rim[:, 1] > h.eye[1] + 0.004) & ((np.abs(rim[:, 0] - h.x) > 0.05) | (rim[:, 1] > h.eye[1] + 0.045))]
        near = np.zeros(on.shape, np.float32) + 1
        mine = on & ((y > 0.03) | (x > 0.045)) & (y > -0.02)
        near[mine] = nearest(p[mine], rim, 1)[1][:, 0]
        hairs = value_noise(np.stack([p[..., 0] * 1300, p[..., 1] * 500, p[..., 2] * 1300], -1), 31)
        there = (soft(1 - near / 0.011 + 0.45 * hairs, 0.35, 0.75) * soft(-near, -0.013, -0.009))[..., None]
        colour = colour * (1 - there) + np.array([0.012, 0.009, 0.008], np.float32) * there
        whole = whole * (1 - there[..., 0])
    if "browat" in look:                                   # they wear nothing there that the painting has
        cloth, deep = cloth * 0, deep * 0 - 1
    knit = 0.012 * (1 + 0.25 * np.sin(np.arctan2(p[..., 0], p[..., 2] + 0.045) * 420) * (deep < 0.016))      # black, with a ribbed collar
    old[..., :3] = knit[..., None] * np.array([1.0, 1.0, 1.05], np.float32)
    colour = colour * (1 - cloth[..., None]) + old[..., :3] * cloth[..., None]
    whole = whole * (1 - cloth)
    height = height * (1 - cloth) + cloth * (0.0011 * soft(deep, 0, 0.0012) - 0.0005 * bell(deep - 0.0165, 0.0008) + 0.00012 * np.sin(np.arctan2(p[..., 0], p[..., 2] + 0.045) * 420) * (deep < 0.016))
    if name in ROOT:
        many = forehead(g, h, name, look, q, prims, names, rng)
        print("%s: a brow of %d triangles" % (name, many))
    if name in LOCKS:
        at = np.clip((t * SIZE).astype(int), 0, SIZE - 1)
        print("%s: %d triangles of locks" % (name, locks(g, h, name, q, was_hair[at[:, 1], at[:, 0]], prims, names, rng)))
    if name in CAPS:
        peak(g, name, prims, names)
    under = off + tilt[0] * q["v"][:, 2] - q["v"][:, 1] - ("browat" in look)      # what the collar covers behind need not be there
    q["f"] = q["f"][~((under > -0.007) & (q["v"][:, 2] < -0.03))[q["f"]].all(1)]
    b = bumps(p, height, on)
    both = spread(np.concatenate([colour, whole[..., None], b, shine[..., None]], -1).astype(np.float32), on)
    corner = np.array([0.006, 0.006]) if not on[:24, :24].any() else np.array([0.994, 0.006])       # a dark place for the lashes
    i = slice(0, 26) if corner[0] < 0.5 else slice(SIZE - 26, SIZE)
    both[0:26, i] = [0.012, 0.008, 0.006, 0, 0, 0, 1, 0.3]
    q, many = lashes(h, q, look, rng, corner + np.floor(q["t"].min(0) + 1e-6))
    Image.fromarray((np.dstack([screen(both[..., :3]), np.clip(both[..., 3], 0, 1)]) * 255 + 0.5).astype(np.uint8), "RGBA").save(file, compress_level=1, pnginfo=mark())
    Image.fromarray((np.dstack([both[..., 4:7] * 0.5 + 0.5, np.clip(both[..., 7], 0, 1)]) * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(OUT, title + "_n.png"), compress_level=1)
    fits = [fit(title, q)]
    for i, n in enumerate(names):
        if "hands" in n and "glove" not in n.lower():
            fits.append(fit(g.doc["images"][g.doc["textures"][g.doc["materials"][prims[i]["material"]]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]["name"], hair.part(g, i)))
    prims[k] = put(g, q, prims[k]["material"])
    if name == "carter":                                   # the shells the original had for hair
        gone = [prims[i] for i, n in enumerate(names) if "head_hair" in n or "strands" in n]
        prims[:] = [p for p in prims if not any(p is q for q in gone)]
    mend(g, prims, [hair.what(g, i) for i in range(len(prims))])
    g.doc["asset"].setdefault("extras", {})["face"] = True
    g.write(path)
    print("%s: a new face, %d triangles, %d of them lashes; %d%% of the picture hair, neck ends at %d-%d" % (name, len(q["f"]), many, was_hair[on].mean() * 100, foot.min(), foot.max()), flush=True)
    return fits


def mend(g, prims, names):
    """Closes a small hole that the original left in a jacket (Carter's collar)."""
    for k, n in enumerate(names):
        if "torso" not in n:
            continue
        q = hair.part(g, k)
        same = np.unique(q["v"].round(4), axis=0, return_inverse=True)[1].reshape(-1)
        f = q["f"]
        f = f[(same[f[:, 0]] != same[f[:, 1]]) & (same[f[:, 1]] != same[f[:, 2]]) & (same[f[:, 0]] != same[f[:, 2]])]
        e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
        there = {(same[a], same[b]) for a, b in e}
        after = {same[a]: (a, b) for a, b in e if (same[b], same[a]) not in there}
        while after:
            ring = [after.pop(next(iter(after)))]
            while same[ring[-1][1]] in after:
                ring.append(after.pop(same[ring[-1][1]]))
            ring = [a for a, _ in ring]
            wide = np.ptp(q["v"][ring], axis=0).max()
            if wide < 0.06 and q["v"][ring][:, 1].min() > 0.4:
                m = len(ring) // 2                          # from both sides to the middle, so that no triangle is a needle
                new = []
                a, b = 0, len(ring) - 1
                while b - a > 1:
                    new.append([ring[a], ring[b], ring[a + 1]])
                    a += 1
                    if b - a > 1:
                        new.append([ring[a], ring[b], ring[b - 1]])
                        b -= 1
                f_ = np.concatenate([q["f"], np.array(new)])
                prims[k]["indices"] = g.add(f_.astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)
                print("a hole of %.0f mm in %s closed with %d triangles" % (wide * 1000, n, len(new)))


def mark():
    from PIL.PngImagePlugin import PngInfo
    i = PngInfo()
    i.add_text("face", "tools/faces.py")
    return i


if __name__ == "__main__":
    skin_tile()
    with ProcessPoolExecutor(room.workers(2, 2.5)) as pool:                   # a head takes up to 2 GB
        who = sys.argv[1:] or list(FACE)
        jobs = [pool.submit(one, n) for n in who]
        file = os.path.join(OUT, "skin.json")
        fits = json.load(open(file)) if os.path.exists(file) else {}
        for j in jobs:
            fits.update(j.result())
        json.dump(fits, open(file, "w"), indent=1)
        for j in [pool.submit(collar, n) for n in who if n in COLLAR]:
            j.result()
