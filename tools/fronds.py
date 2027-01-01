"""The two plants of the crystal cave again, four times as large: smooth edges where the enlarging left a saw, and fibres along the leaves.

    .venv/bin/python tools/fronds.py [--out content/hd_new]      # reads content/hd as enhance.py made it, 512 x 1024"""
import argparse, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

import before

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# where the leaves come from, as a part of width and height
PLANTS = {"M13tex.utx.M13_fern_PS2": (0.46, 1.04), "M13tex.utx.M13_plant01_PS2": (0.45, 1.05)}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=os.path.join(HERE, "content/hd_new"))
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    chance = np.random.default_rng(3)
    for name, base in PLANTS.items():
        i = Image.open(before.first(os.path.join(HERE, "content/hd", name + "_c.png"), (512, 1024))).convert("RGBA")
        a = np.asarray(i, np.float32) / 255
        whole = a[..., 3] > 0.5
        near = nd.distance_transform_edt(~nd.binary_erosion(whole, iterations=6), return_distances=False, return_indices=True)
        colour = a[..., :3][near[0], near[1]]                    # the rim is dark or white: colour from further in, also around the leaf
        colour = np.stack([nd.zoom(nd.gaussian_filter(colour[..., c], 1.2), 4, order=3) for c in range(3)], -1)
        h, w = colour.shape[:2]
        y, x = np.mgrid[:h, :w].astype(np.float32)
        way = np.arctan2(x - base[0] * w, base[1] * h - y)       # the leaves spread from one place, and so do their fibres
        far = np.hypot(x - base[0] * w, base[1] * h - y)
        rim, total = nd.gaussian_filter(a[..., 3], 2.0), 0       # the steps of the rim go when it is smoothed along the leaf; across it stays as wide
        edge = 0
        for t in np.linspace(-1, 1, 13):
            share = np.exp(-3 * t * t)
            at = [y / 4 - np.cos(way) * t * 34, x / 4 + np.sin(way) * t * 34]
            edge = edge + share * nd.map_coordinates(rim, at, order=1, mode="nearest")
            total += share
        alpha = np.clip((edge / total - 0.42) / 0.05 + 0.5, 0, 1)
        fibre = 0
        for lines, long_, much in ((260, 1400, 0.5), (620, 700, 0.35), (1300, 260, 0.25)):
            grid = chance.normal(0, 1, (int(h / long_ * 1.5) + 4, lines * 3)).astype(np.float32)
            fibre = fibre + much * nd.map_coordinates(grid, [far / long_ + 1, (way + 1.5) * lines / 1.5 % (lines * 3 - 1)], order=1, mode="nearest")
        spots = nd.zoom(chance.normal(0, 1, (h // 16, w // 16)).astype(np.float32), 16, order=3)
        colour = colour * (1 + 0.10 * fibre + 0.03 * spots)[..., None]
        out = np.dstack([np.clip(colour, 0, 1), alpha])
        before.save(Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA"), os.path.join(args.out, name + "_c.png"))
        print(name, w, h, "leaf %.3f of the picture, before %.3f" % (alpha.mean(), a[..., 3].mean()))


main()
