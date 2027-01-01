#!/usr/bin/env python3
"""Which pictures of a map gain most from being 4096 wide: content/MAP/sharp.json, for prototype/looks.gd (sharpen), as not all of them fit on a graphics card.

  tools/sharpest.py M00 M02A ...     again after pictures were made larger

The gain is what a picture has at 4096 that it does not have at 2048, times how much of that a screen can show close up, times how much of the map shows it.
"""
import json
import os
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image

from larger import HERE, spread

SEE = 2400                                                 # points on a metre, as larger.py --see


def fine(name):
    path = os.path.join(HERE, "content", "hd", name + "_c.png")
    if not os.path.exists(path):
        return 0
    im = Image.open(path)
    if max(im.size) <= 2048:
        return 0
    im = im.convert("L")
    small = im.resize((im.width // 2, im.height // 2), Image.BOX).resize(im.size, Image.BICUBIC)
    return float(np.abs(np.asarray(im, np.int16) - np.asarray(small, np.int16)).mean())


def main():
    maps = {m: spread(os.path.join(HERE, "content", m, "level.gltf")) for m in sys.argv[1:]}
    names = sorted(set().union(*maps.values()))
    with ThreadPoolExecutor(6) as pool:
        has = dict(zip(names, pool.map(fine, names)))
    for m, found in maps.items():
        out = {n: round(has[n] * min(max(SEE / (often * 2048) - 1, 0), 1) * float(area) ** 0.5, 3) for n, (often, area) in found.items() if n and has[n]}
        out = dict(sorted(out.items(), key=lambda x: -x[1]))
        json.dump(out, open(os.path.join(HERE, "content", m, "sharp.json"), "w"), indent=0)
        print(m, len(out), "first:", ", ".join(n.split(".")[-1] for n in list(out)[:6]))


if __name__ == "__main__":
    main()
