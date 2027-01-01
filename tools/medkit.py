#!/usr/bin/env python3
"""The medkit that lies in the maps: a red field case with a white cross, dark corners, steel latches and a handle.

    .venv/bin/python tools/medkit.py [--content content] [--side 2048]

Writes content/characters/medkit.glb and content/hd/Kit.Medkit_c.png and _n.png; after it prototype/pack-pictures.sh.
The original has the pickup, but no model for it on the disc: this one is our own. It stands on y = 0, looks along +z and is 36 cm wide.
"""
import argparse
import io
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import people

NAME = "Kit.Medkit"
W, H, D = 0.36, 0.25, 0.135
FACE = (0.0, 0.0, 1.0, 0.68)                                # where on the picture: the front, then what the other parts are made of
RED, TOP, DARK, STEEL = (0.01, 0.70, 0.24, 0.99), (0.26, 0.70, 0.58, 0.93), (0.61, 0.70, 0.79, 0.99), (0.81, 0.70, 0.99, 0.99)
FONT = os.path.join(people.HERE, "assets/fonts/NotoSans-CondensedBold.ttf")


class Shape:
    def __init__(self):
        self.v, self.n, self.t, self.f, self.count = [], [], [], [], 0

    def put(self, v, n, t, f):
        self.v.append(v), self.n.append(n), self.t.append(t), self.f.append(f + self.count)
        self.count += len(v)

    def box(self, middle, size, r, where, front=None, top=None, steps=5):
        """A box with round edges. where, front, top: the parts of the picture for all sides, for the front and back, and for the top."""
        half = np.array(size) / 2
        r = min(r, half.min() * 0.999)
        # close steps on the round part, one wide step between
        for axis in range(3):
            for s in (-1, 1):
                a, b = (axis + 1) % 3, (axis + 2) % 3
                line = lambda h: np.concatenate([-h + r - r * np.tan(np.linspace(np.pi / 4, 0, steps)), h - r + r * np.tan(np.linspace(0, np.pi / 4, steps))])      # noqa: E731
                x, y = np.meshgrid(line(half[a]), line(half[b]), indexing="ij")
                p = np.zeros(x.shape + (3,))
                p[..., axis], p[..., a], p[..., b] = s * half[axis], x, y
                core = np.clip(p, -(half - r), half - r)
                n = people.unit((p - core).reshape(-1, 3))
                v = core.reshape(-1, 3) + n * r
                k = len(line(half[b]))
                i, j = np.meshgrid(np.arange(x.shape[0] - 1), np.arange(k - 1), indexing="ij")
                q = (i * k + j).ravel()
                f = np.concatenate([np.stack([q, q + k, q + k + 1], 1), np.stack([q, q + k + 1, q + 1], 1)])
                if s < 0:
                    f = f[:, ::-1]
                part = front if axis == 2 and front else top if axis == 1 and s > 0 and top else where
                across, up = (0, 1) if axis == 2 else (0, 2) if axis == 1 else (2, 1)
                u = v[:, across] / size[across] + 0.5
                w = 0.5 - v[:, up] / size[up] if axis != 1 else 0.5 + v[:, up] / size[up]
                if axis == 2 and s < 0:
                    u = 1 - u                                    # the back can be read too
                if part is where:                              # no stretching: 20 cm of stuff on its part of the picture
                    u, w = v[:, across] / 0.42 + 0.5, v[:, up] / 0.42 + 0.5
                u, w = np.clip(u, 0.002, 0.998), np.clip(w, 0.002, 0.998)
                self.put(v + middle, n, np.stack([part[0] + u * (part[2] - part[0]), part[1] + w * (part[3] - part[1])], 1), f)

    def tube(self, line, r, where, flat=1.0, sides=16):
        """A round bar along a line in the plane z = 0; flat makes it deeper than high."""
        line = np.array(line, float)
        along = people.unit(np.gradient(line, axis=0))
        up = np.stack([-along[:, 1], along[:, 0], np.zeros(len(line))], 1)
        out = np.array([0, 0, 1.0])
        a = np.linspace(0, 2 * np.pi, sides + 1)
        v = line[:, None] + r * (np.cos(a)[None, :, None] * up[:, None] + flat * np.sin(a)[None, :, None] * out)
        n = np.cos(a)[None, :, None] * up[:, None] * flat + np.sin(a)[None, :, None] * out
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        t = np.stack(np.broadcast_arrays(where[0] + (where[2] - where[0]) * (a[None] / 2 / np.pi * 0.5 + 0.2), where[1] + (where[3] - where[1]) * (far[:, None] / 0.42 + 0.05)), 2)
        i, j = np.meshgrid(np.arange(len(line) - 1), np.arange(sides), indexing="ij")
        q, k = (i * (sides + 1) + j).ravel(), sides + 1
        f = np.concatenate([np.stack([q, q + 1, q + k + 1], 1), np.stack([q, q + k + 1, q + k], 1)])
        c = np.cross(v.reshape(-1, 3)[f[:, 1]] - v.reshape(-1, 3)[f[:, 0]], v.reshape(-1, 3)[f[:, 2]] - v.reshape(-1, 3)[f[:, 0]])
        if np.sum(c * n.reshape(-1, 3)[f[:, 0]]) < 0:
            f = f[:, ::-1]
        self.put(v.reshape(-1, 3), people.unit(n.reshape(-1, 3)), t.reshape(-1, 2), f)

    def save(self, path):
        g = people.File.__new__(people.File)
        g.blob = bytearray()
        g.doc = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "medkit", "mesh": 0}], "meshes": [], "accessors": [], "bufferViews": [],
                 "materials": [{"name": NAME, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.5, "baseColorTexture": {"index": 0}}}], "textures": [{"source": 0}]}
        v, n, t = (np.concatenate(x).astype(np.float32) for x in (self.v, self.n, self.t))
        f = np.concatenate(self.f).astype(np.uint32)
        g.doc["meshes"].append({"name": "medkit", "primitives": [{"material": 0, "attributes": {"POSITION": g.add(v, "VEC3", 34962), "NORMAL": g.add(n, "VEC3", 34962), "TEXCOORD_0": g.add(t, "VEC2", 34962)},
                                                                  "indices": g.add(f.reshape(-1, 1), "SCALAR", 34963)}]})
        small = io.BytesIO()                                  # the game goes by its name and takes the large one from hd
        Image.new("RGB", (8, 8), (150, 40, 38)).save(small, "PNG")
        g.blob.extend(bytes(-len(g.blob) % 4))
        g.doc["bufferViews"].append({"buffer": 0, "byteOffset": len(g.blob), "byteLength": len(small.getvalue())})
        g.blob.extend(small.getvalue())
        g.doc["images"] = [{"name": NAME, "bufferView": len(g.doc["bufferViews"]) - 1, "mimeType": "image/png"}]
        g.write(path + ".new")
        os.replace(path + ".new", path)
        print("%s: %d triangles, %s m" % (path, len(f), np.round(np.ptp(v, axis=0), 3)))


def shape():
    s = Shape()
    foot, y = 0.012, 0.012 + H / 2
    half = (D - 0.012) / 2
    for z in (-1, 1):                                        # two shells, and a dark seal between them
        s.box((0, y, z * (half / 2 + 0.006)), (W, H, half), 0.016, RED, front=FACE, top=TOP)
    s.box((0, y, 0), (W - 0.014, H - 0.014, 0.03), 0.008, DARK)
    for x in (-1, 1):
        for up in (-1, 1):                                    # rubber on the corners
            for z in (-1, 1):
                s.box((x * (W / 2 - 0.021), y + up * (H / 2 - 0.021), z * (half / 2 + 0.006)), (0.052, 0.052, half + 0.009), 0.013, DARK)
        s.box((x * 0.105, y + H / 2 + 0.002, 0), (0.044, 0.012, 0.052), 0.003, STEEL)       # latches over the seam
        s.box((x * 0.105, y + H / 2 + 0.009, 0.006), (0.028, 0.008, 0.030), 0.003, STEEL)
        s.box((x * 0.062, y + H / 2 + 0.006, 0), (0.024, 0.022, 0.030), 0.005, DARK)       # what holds the handle
        s.box((x * 0.12, foot / 2 + 0.002, 0), (0.05, foot + 0.004, D * 0.72), 0.004, DARK)       # feet
    bend = [(-0.062 + 0.018 * (1 - np.cos(a)), 0.040 + 0.018 * np.sin(a) - 0.018, 0) for a in np.linspace(0, np.pi / 2, 9)]
    line = [(-0.062, 0.0, 0)] + bend + [(-x, h, 0) for x, h, _ in bend[::-1]] + [(0.062, 0.0, 0)]
    s.tube([(x, h + y + H / 2 + 0.006, z) for x, h, z in line], 0.0075, DARK, flat=1.45)
    for z in (-1, 1):                                        # the cross stands out a little
        for size in ((0.108, 0.036, 0.004), (0.036, 0.108, 0.004)):
            s.box((0, y + 0.014, z * (D / 2 + 0.0002)), size, 0.0017, (0.30, 0.955, 0.34, 0.985))
    return s


def noise(rng, side, *many):
    return sum(np.asarray(Image.fromarray((rng.random((m, m)) * 255).astype(np.uint8)).resize((side, side), Image.BICUBIC), np.float32) / 255 - 0.5 for m in many) / len(many)


def paint(folder, side):
    rng = np.random.default_rng(7)
    k = side / 2048
    box = lambda r: [int(x * side) for x in r]              # noqa: E731
    white, dark, steel, line = (Image.new("L", (side, side), 0) for _ in range(4))
    x0, y0, x1, y1 = box(FACE)
    d = ImageDraw.Draw(white)
    mid, high = (x0 + x1) / 2, y1 - y0
    dot = (x1 - x0) / W                                       # dots for a metre
    text = ImageFont.truetype(FONT, int(0.021 * dot))
    d.text((mid, y0 + high * 0.80), "FIRST AID", fill=255, font=text, anchor="mm")
    for end in (-1, 1):
        d.rectangle(sorted([mid + end * 0.066 * dot, mid + end * 0.112 * dot])[0:1] + [y0 + high * 0.80 - 0.0016 * dot] + sorted([mid + end * 0.066 * dot, mid + end * 0.112 * dot])[1:] + [y0 + high * 0.80 + 0.0016 * dot], fill=255)
    d.rectangle([0.27 * side, 0.94 * side, 0.36 * side, side], fill=255)      # what the raised cross is made of
    ImageDraw.Draw(dark).rectangle(box((0.60, 0.69, 0.80, 1.0)), fill=255)
    ImageDraw.Draw(steel).rectangle(box((0.80, 0.69, 1.0, 1.0)), fill=255)
    rib = ImageDraw.Draw(line)                                # a raised frame pressed into each shell
    m = 0.030 * dot
    rib.rounded_rectangle([x0 + m, y0 + m, x1 - m, y1 - m], radius=0.022 * dot, outline=255, width=max(2, int(0.0042 * dot)))
    soft = lambda im, r: np.asarray(im.filter(ImageFilter.GaussianBlur(r * k)), np.float32) / 255      # noqa: E731
    white, dark, steel, high_ = soft(white, 0.8), soft(dark, 0.8), soft(steel, 0.8), soft(line, 5)
    cloud, fine, grain = noise(rng, side, 5, 13, 37), noise(rng, side, 90, 210), noise(rng, side, 700)
    scratch = Image.new("L", (side, side), 0)
    d = ImageDraw.Draw(scratch)
    for _ in range(420):
        x, y, a, l = rng.random() * side, rng.random() * side, rng.normal(0.4, 0.7), rng.exponential(46) * k + 6
        d.line([(x, y), (x + np.cos(a) * l, y + np.sin(a) * l)], fill=int(rng.uniform(40, 220)), width=max(1, int(rng.choice([1, 1, 1, 2]) * k)))
    scratch = soft(scratch, 0.7) * np.clip(0.5 + cloud * 2.5, 0, 1)
    yy, xx = np.mgrid[0:side, 0:side].astype(np.float32) / side
    rim = np.minimum.reduce([xx - FACE[0], FACE[2] - xx, (yy - FACE[1]), (FACE[3] - yy)]) * W
    worn = np.clip(1 - np.abs(rim) / 0.009, 0, 1) ** 1.5 * np.clip(0.2 + grain * 1.6 + fine * 1.4 + cloud, 0, 1) * (yy < FACE[3])
    colour = np.empty((side, side, 3), np.float32)
    colour[:] = (0.36, 0.020, 0.018)
    colour *= (1 + 0.30 * cloud + 0.10 * fine)[..., None]
    mix = lambda a, b, w: a * (1 - w[..., None]) + np.asarray(b, np.float32) * w[..., None]      # noqa: E731
    colour = mix(colour, (0.62, 0.30, 0.27), np.clip(scratch * 0.5 + worn * 0.35, 0, 1))
    colour = mix(colour, (0.74, 0.73, 0.69), white * np.clip(0.97 - 0.5 * np.clip(fine + cloud - 0.05, 0, 1) - scratch * 0.5, 0, 1))
    colour = mix(colour, (0.030, 0.031, 0.033), dark) * (1 + 0.5 * fine * dark)[..., None]
    colour = mix(colour, (0.34, 0.35, 0.36), steel) * (1 + (0.4 * fine + 0.3 * cloud) * steel)[..., None]
    dirt = np.clip((yy / FACE[3] - 0.80) * 3, 0, 1) * np.clip(0.5 + cloud * 2, 0, 1) * (yy < FACE[3])      # dust where it stands
    colour = mix(colour, (0.20, 0.16, 0.11), dirt * 0.35)
    height = high_ * 3.0 + grain * (0.10 + 0.25 * dark) + white * 0.25 - scratch * 0.5
    gy, gx = np.gradient(height)
    n = np.dstack([-gx * 1.6, gy * 1.6, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    gloss = np.clip(0.56 + 0.10 * cloud - 0.30 * dirt - 0.22 * scratch - 0.26 * dark + 0.14 * steel - 0.10 * white, 0, 1)
    for a, end in ((np.clip(colour, 0, 1) ** (1 / 2.2), "_c"), (np.dstack([n * 0.5 + 0.5, gloss]), "_n")):
        path = os.path.join(folder, NAME + end + ".png")
        Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(path + ".new", "PNG")
        os.replace(path + ".new", path)
        print(path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--content", default=os.path.join(people.HERE, "content"))
    ap.add_argument("--side", type=int, default=2048)
    a = ap.parse_args()
    shape().save(os.path.join(a.content, "characters/medkit.glb"))
    paint(os.path.join(a.content, "hd"), a.side)
