#!/usr/bin/env python3
"""Colours for Shifu, whose figure is on the disc but whose pictures are not.

    .venv/bin/python tools/shifu.py content/characters/shifu.glb

Paints two pictures by where each point of the surface lies on the body: a dark red robe over a tan tunic with a
buttoned collar, as James chose, a brown sash, skin, hair cropped very short, brows, brown eyes and lips. The face is painted, not taken from anybody's picture.
Writes them into the file. tools/talks.py calls it.
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageFilter

SIZE = 2048
EYES = [(0.384, 0.243), (0.506, 0.243)]                    # on the picture of the face, as the figure's own layout has them
MOUTH = (0.445, 0.332)
MIDDLE = 1.866                                             # where the figure stands, from side to side
BALL = (0.606, 0.051)                                      # the eyeballs share a disc of their own


def noise(rng, step, size=SIZE):
    n = size // step + 2
    return np.asarray(Image.fromarray((rng.random((n, n)) * 255).astype("u1")).resize((size, size), Image.BICUBIC), float) / 255 - 0.5


def main(path):
    with open(path, "rb") as fh:
        b = fh.read()
    n = struct.unpack("<I", b[12:16])[0]
    g, blob = json.loads(b[20:20 + n]), bytearray(b[28 + n:])

    def values(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        kind = {5126: "f4", 5123: "u2", 5125: "u4"}[a["componentType"]]
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        return np.frombuffer(bytes(blob), "<" + kind, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)

    rng = np.random.default_rng(7)
    weave = rng.random((SIZE, SIZE)) - 0.5
    folds = noise(rng, 180) * 0.6 + noise(rng, 68) * 0.4
    yy, xx = np.mgrid[0:SIZE, 0:SIZE] / SIZE
    g["images"], g["textures"] = [], []
    for part in g["meshes"][0]["primitives"]:
        name = g["materials"][part["material"]]["name"]
        at, uv = values(part["attributes"]["POSITION"]), values(part["attributes"]["TEXCOORD_0"])
        place = np.full((SIZE, SIZE, 3), np.nan)
        for t in values(part["indices"]).reshape(-1, 3):
            q = (uv[t] - np.floor(uv[t].mean(0))) * SIZE
            lo, hi = np.floor(q.min(0)).astype(int) - 1, np.ceil(q.max(0)).astype(int) + 2
            lo, hi = np.clip(lo, 0, SIZE), np.clip(hi, 0, SIZE)
            if (hi <= lo).any():
                continue
            y, x = np.mgrid[lo[1]:hi[1], lo[0]:hi[0]] + 0.5
            m = np.array([[q[1, 0] - q[0, 0], q[2, 0] - q[0, 0]], [q[1, 1] - q[0, 1], q[2, 1] - q[0, 1]]])
            if abs(np.linalg.det(m)) < 1e-6:
                continue
            w = np.einsum("ij,j...->i...", np.linalg.inv(m), np.stack([x - q[0, 0], y - q[0, 1]]))
            on = (w[0] > -0.03) & (w[1] > -0.03) & (w.sum(0) < 1.03)
            p = at[t[0]] + w[0][..., None] * (at[t[1]] - at[t[0]]) + w[1][..., None] * (at[t[2]] - at[t[0]])
            place[lo[1]:hi[1], lo[0]:hi[0]][on] = p[on]
        high = np.nan_to_num(place[..., 1], nan=0.8)
        side, front = np.nan_to_num(place[..., 0], nan=9.0) - MIDDLE, np.nan_to_num(place[..., 2])
        robe = np.array([112, 56, 46.0]) * (1 + folds * 0.35 + weave * 0.16)[..., None]
        tunic = np.array([158, 116, 80.0]) * (1 + folds * 0.22 + weave * 0.12)[..., None]
        edge = 0.035 + np.clip(1.32 - high, 0, 0.4) * 0.16             # how far the robe is open: narrower at the neck
        opened = np.clip((edge - abs(side)) / 0.006, 0, 1) * (front > 0)
        collar = np.clip((high - 1.308) / 0.006, 0, 1) * (abs(side) < 0.11)
        inner = np.maximum(opened, collar)[..., None]
        hem = np.exp(-((abs(side) - edge) / 0.006) ** 2)[..., None] * (front > 0)[..., None] * (1 - collar[..., None])
        cloth = (robe * (1 - inner) + tunic * inner) * (1 - 0.45 * hem)
        seam = np.exp(-((high - 1.311) / 0.003) ** 2) * (abs(side) < 0.11) + np.exp(-(side / 0.0022) ** 2) * (front > 0) * inner[..., 0] * 0.8
        cloth = cloth * (1 - 0.4 * np.clip(seam, 0, 1))[..., None]
        button = np.clip((0.0085 - np.hypot(side - 0.004, high - 1.322)) / 0.0015, 0, 1) * (front > 0)
        cloth = cloth * (1 - button[..., None]) + np.array([92, 60, 40.0]) * button[..., None]
        if "torso" in name:
            sash = np.clip(1 - abs(high - 0.93) / 0.035, 0, 1)[..., None] ** 0.5
            cloth = cloth * (1 - sash) + np.array([98, 66, 42.0]) * (1 + folds * 0.3 + weave * 0.1)[..., None] * sash
            shoe = (high < 0.12)[..., None]
            cloth = np.where(shoe, np.array([84, 60, 42.0]) * (1 + weave * 0.15)[..., None], cloth)
            out = cloth
        else:
            skin = np.array([201, 152, 122.0]) * (1 + noise(rng, 40) * 0.08 + weave * 0.035)[..., None]
            hand = (xx > 0.76) & (yy > 0.60)
            head = high > 1.30
            out = np.where((hand | head)[..., None], skin, cloth)
            z = np.nan_to_num(place[..., 2])
            top = 1.503 - np.clip(abs(side) - 0.035, 0, 1) * 0.35       # the hair begins above the forehead, and lower behind the ears
            line = np.where(z > 0.03, top, 1.505 - (0.03 - z) * 1.5)
            hair = np.clip((high - np.maximum(line, 1.40) + noise(rng, 20) * 0.010) / 0.030, 0, 1) * head
            stubble = np.clip(hair * (0.92 + (weave + noise(rng, 4)) * 0.45), 0, 0.96)[..., None]      # so short that the skin shines through
            out = out * (1 - stubble) + np.array([80, 60, 46.0]) * (1 + weave * 0.3)[..., None] * stubble

            def spot(cx, cy, rx, ry, colour, power=1.0, soft=0.35):
                nonlocal out
                r = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)
                k = np.clip((1 - r) / soft, 0, 1)[..., None] * power
                out = out * (1 - k) + np.array(colour, float) * k

            for cx, cy in EYES:
                spot(cx, cy, 0.032, 0.022, (150, 104, 84), 0.55, 0.8)
                spot(cx, cy, 0.021, 0.0105, (205, 188, 174), 1.0, 0.25)
                spot(cx, cy - 0.010, 0.022, 0.0032, (60, 40, 32), 0.8, 0.5)
                spot(cx, cy - 0.0255, 0.036, 0.0050, (84, 58, 42), 0.72, 0.8)
            spot(*BALL, 0.046, 0.046, (212, 202, 192), 1.0, 0.1)
            spot(*BALL, 0.0172, 0.0172, (92, 58, 36), 1.0, 0.2)
            spot(*BALL, 0.0075, 0.0075, (12, 10, 10), 1.0, 0.25)
            for side in (-1, 1):
                spot(MOUTH[0] + side * 0.075, MOUTH[1] - 0.035, 0.05, 0.04, (206, 128, 104), 0.28, 1.0)
            for side in (-1, 1):                               # the figure is folded in at the corners of the mouth, and the shadow there is too dark
                spot(MOUTH[0] + side * 0.053, MOUTH[1], 0.016, 0.014, (232, 184, 156), 0.8, 0.9)
            spot(MOUTH[0], 0.3285, 0.047, 0.0070, (178, 104, 90), 0.75, 0.6)       # the lips, as wide as the figure's own mouth
            spot(MOUTH[0], 0.3395, 0.042, 0.0085, (196, 116, 100), 0.75, 0.6)
            spot(MOUTH[0], 0.3325, 0.043, 0.0016, (120, 66, 58), 0.8, 0.5)
        out = 255 * (out / 255) ** 1.35                       # the game's light is bright
        bare = np.isnan(place[..., 0])
        img = Image.fromarray(np.clip(out, 0, 255).astype("u1"))
        soft = np.asarray(img.filter(ImageFilter.GaussianBlur(6)))
        img = Image.fromarray(np.where(bare[..., None], soft, np.asarray(img)))
        png = io.BytesIO()
        img.save(png, "PNG")
        blob += b"\0" * (-len(blob) % 4)
        g["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": png.tell()})
        blob += png.getvalue()
        i = len(g["images"])
        g["images"].append({"name": "Shifu." + ("torso" if "torso" in name else "face"), "bufferView": len(g["bufferViews"]) - 1, "mimeType": "image/png"})
        g["textures"].append({"source": i})
        g["materials"][part["material"]]["pbrMetallicRoughness"] = {"baseColorTexture": {"index": i}, "metallicFactor": 0.0, "roughnessFactor": 0.8}
    blob += b"\0" * (-len(blob) % 4)
    g["buffers"][0]["byteLength"] = len(blob)
    text = json.dumps(g).encode()
    text += b" " * (-len(text) % 4)
    with open(path + ".new", "wb") as fh:
        fh.write(struct.pack("<4s2I", b"glTF", 2, 28 + len(text) + len(blob)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + bytes(blob))
    os.replace(path + ".new", path)


if __name__ == "__main__":
    main(sys.argv[1])
