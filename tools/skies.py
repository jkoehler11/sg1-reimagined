#!/usr/bin/env python3
"""Smooth skies for missions 4 to 21: skies.py CONTENT [part of a name ...]
The disc has 256 points for a whole sky, packed in blocks of 4 x 4 that show as steps once they are drawn that large. An enlarging net keeps the steps, since it takes them for drawing.
Here the steps are smoothed away, the picture is enlarged eight times, and fine cloud is laid over it where there is cloud. Writes content/hd/NAME_c.png; the sky needs no bump map.
Run it after enhance.py, which would replace them."""
import glob
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

NAMES = ("M04_sky", "M07_Clouds", "M07_Skyband", "M10_skydome", "M12_skybox2", "M13_sky_clouds", "M14_07_skyband", "M16_blue_sky", "M19_Dark_Clouds", "M19_sky")
TIMES = 8


def cloud(h, w, seed):
    """Noise of several sizes that closes on itself at the edges, about -1 to 1."""
    rng, out = np.random.default_rng(seed), np.zeros((h, w))
    for size, part in ((96, 0.5), (48, 0.3), (24, 0.17), (12, 0.1), (6, 0.06)):
        n = ndimage.gaussian_filter(rng.standard_normal((h, w)), size / 2.5, mode="wrap")
        out += part * n / n.std()
    return np.clip(out / 1.6, -1, 1)


def sky(path, to):
    raw = Image.open(path)
    a = np.asarray(raw.convert("RGBA")).astype(float) / 255
    soft = np.stack([ndimage.gaussian_filter(a[..., k], 1.5, mode="nearest") for k in range(4)], -1)
    h, w = a.shape[0] * TIMES, a.shape[1] * TIMES
    big = np.stack([np.asarray(Image.fromarray(soft[..., k].astype(np.float32)).resize((w, h), Image.BICUBIC)) for k in range(4)], -1)
    grey = big[..., :3].mean(-1)
    rough = ndimage.gaussian_filter(np.hypot(ndimage.sobel(grey, 0), ndimage.sobel(grey, 1)), 24)      # clear sky stays clear
    amount = np.clip(rough / 0.02, 0, 1) * 0.11
    big[..., :3] *= (1 + cloud(h, w, len(path)) * amount)[..., None]
    big[..., :3] += np.random.default_rng(1).uniform(-0.5, 0.5, big[..., :3].shape) / 255              # no bands in slow gradients
    out = Image.fromarray((np.clip(big, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    if raw.mode != "RGBA":
        out = out.convert("RGB")
    out.save(to + ".new", "PNG")
    os.replace(to + ".new", to)


def main():
    folder, done = sys.argv[1], set()
    wanted = [n.lower() for n in sys.argv[2:] or NAMES]
    for f in sorted(glob.glob(os.path.join(folder, "M*", "textures", "*.png"))):
        name = os.path.basename(f)[:-4]
        if name in done or not any(n in name.lower() for n in wanted):
            continue
        done.add(name)
        sky(f, os.path.join(folder, "hd", name + "_c.png"))
        print(name, flush=True)


main()
