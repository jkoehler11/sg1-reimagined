#!/usr/bin/env python3
"""Pictures of an exported level, to see whether it is right without Unreal.

    .venv/bin/python tools/preview.py content/NAME --out DIR [--eye X,Y,Z --look X,Y,Z]      # places in the game's units
    .venv/bin/python tools/preview.py content/NAME --out DIR                                 # from the player starts

A plain rasteriser with base pictures and one light at the eye. Needs numpy and Pillow.
"""
import argparse
import json
import math
import os

import numpy as np
from PIL import Image

W, H, NEAR = 960, 600, 0.05
TYPES = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def matrix(node):
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                  [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    return r * np.array(node.get("scale", [1, 1, 1])), np.array(node.get("translation", [0, 0, 0]))


def triangles(folder):
    """(corners n,3,3; coordinates n,3,2; picture number n), and the pictures."""
    with open(os.path.join(folder, "level.gltf"), encoding="utf-8") as fh:
        doc = json.load(fh)
    blob = open(os.path.join(folder, "level.bin"), "rb").read()

    def values(i):
        a = doc["accessors"][i]
        v = doc["bufferViews"][a["bufferView"]]
        return np.frombuffer(blob, TYPES[a["componentType"]], a["count"] * WIDTH[a["type"]], v["byteOffset"]).reshape(a["count"], -1)
    pictures = [np.asarray(Image.open(os.path.join(folder, i["uri"])).convert("RGBA").resize((128, 128))) for i in doc.get("images", ())]
    pictures.append(np.full((128, 128, 4), (255, 0, 255, 255), np.uint8))
    corners, places, numbers = [], [], []
    for node in doc["nodes"]:
        turn, move = matrix(node)
        for p in doc["meshes"][node["mesh"]]["primitives"]:
            at = p["attributes"]
            order = values(p["indices"]).ravel().astype(int).reshape(-1, 3)
            points = values(at["POSITION"]) @ turn.T + move
            if np.linalg.det(turn) < 0:
                order = order[:, ::-1]
            uv = values(at["TEXCOORD_0"]) if "TEXCOORD_0" in at else np.zeros((len(points), 2))
            base = doc["materials"][p["material"]]["pbrMetallicRoughness"].get("baseColorTexture")
            corners.append(points[order])
            places.append(uv[order])
            numbers.append(np.full(len(order), base["index"] if base else len(pictures) - 1))
    return np.concatenate(corners), np.concatenate(places), np.concatenate(numbers), np.stack(pictures)


def draw(level, eye, look):
    corners, places, numbers, pictures = level
    ahead = look - eye
    ahead = ahead / np.linalg.norm(ahead)
    right = np.cross(ahead, [0, 1, 0])
    right /= np.linalg.norm(right)
    view = np.stack([right, np.cross(right, ahead), ahead])
    normal = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    front = np.einsum("ij,ij->i", normal, corners[:, 0] - eye) < 0
    seen = (corners - eye) @ view.T
    shade = np.abs(normal @ ahead) / (np.linalg.norm(normal, axis=1) + 1e-12)
    keep = front & (seen[:, :, 2].max(1) > NEAR)
    picture, depth, focus = np.zeros((H, W, 3), np.uint8), np.full((H, W), np.inf), W / 2 / math.tan(math.radians(42))
    for i in np.nonzero(keep)[0]:
        poly = [(*seen[i, k], *places[i, k]) for k in range(3)]
        if seen[i, :, 2].min() <= NEAR:                # cut at the near plane
            cut = []
            for a, b in zip(poly, poly[1:] + poly[:1]):
                if a[2] > NEAR:
                    cut.append(a)
                if (a[2] > NEAR) != (b[2] > NEAR):
                    t = (NEAR - a[2]) / (b[2] - a[2])
                    cut.append(tuple(p + t * (q - p) for p, q in zip(a, b)))
            poly = cut
        for k in range(1, len(poly) - 1):
            t = np.array([poly[0], poly[k], poly[k + 1]])
            x, y, inv = W / 2 + focus * t[:, 0] / t[:, 2], H / 2 - focus * t[:, 1] / t[:, 2], 1 / t[:, 2]
            x0, x1, y0, y1 = max(int(x.min()), 0), min(int(x.max()) + 1, W), max(int(y.min()), 0), min(int(y.max()) + 1, H)
            size = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
            if x0 >= x1 or y0 >= y1 or abs(size) < 1e-9:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
            b1 = ((gx - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (gy - y[0])) / size
            b2 = ((x[1] - x[0]) * (gy - y[0]) - (gx - x[0]) * (y[1] - y[0])) / size
            b0 = 1 - b1 - b2
            z = 1 / np.maximum(b0 * inv[0] + b1 * inv[1] + b2 * inv[2], 1e-9)
            here = (b0 >= 0) & (b1 >= 0) & (b2 >= 0) & (z < depth[y0:y1, x0:x1])
            if not here.any():
                continue
            u, v = ((b0 * t[0, j] * inv[0] + b1 * t[1, j] * inv[1] + b2 * t[2, j] * inv[2]) * z for j in (3, 4))
            colour = pictures[numbers[i]][(v[here] * 128).astype(int) % 128, (u[here] * 128).astype(int) % 128]
            solid = colour[:, 3] > 100
            rows, cols = (a[solid] for a in np.nonzero(here))
            light = (0.45 + 0.75 * shade[i]) / (1 + 0.03 * z[here][solid])
            depth[y0 + rows, x0 + cols] = z[here][solid]
            picture[y0 + rows, x0 + cols] = np.clip(colour[solid, :3] * light[:, None] * 1.5, 0, 255)
    return Image.fromarray(picture), float(np.isinf(depth).mean())


def game(text):
    x, y, z = (float(v) / 100 for v in text.split(","))
    return np.array([x, z, y])


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("folder")
    ap.add_argument("--out", required=True)
    ap.add_argument("--eye")
    ap.add_argument("--look")
    args = ap.parse_args()
    level, views = triangles(args.folder), []
    print("%d triangles" % len(level[0]))
    if args.eye and args.look:
        views.append(("view", game(args.eye), game(args.look)))
    else:
        with open(os.path.join(args.folder, "actors.json"), encoding="utf-8") as fh:
            for a in json.load(fh)["actors"]:
                if a["class"] == "PlayerStart":
                    x, y, z = (v / 100 for v in a["properties"]["Location"])
                    yaw = a["properties"].get("Rotation", [0, 0, 0])[1] * math.pi / 32768
                    eye = np.array([x, z + 0.4, y])
                    views.append((a["name"], eye, eye + [math.cos(yaw), -0.05, math.sin(yaw)]))
    os.makedirs(args.out, exist_ok=True)
    for name, eye, look in views[:6]:
        picture, empty = draw(level, eye, look)
        picture.save(os.path.join(args.out, name + ".png"))
        print("%s.png, %.0f%% of it empty" % (name, 100 * empty))


if __name__ == "__main__":
    main()
