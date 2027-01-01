#!/usr/bin/env python3
"""Which pictures of the later maps are worth 4096 on their longer side: for each map those that show most of it close up. One name on each line, the most useful first.

    .venv/bin/python tools/pick4k.py content/M??/level.gltf [--count 20]

tools/rebuild.sh gives the list to larger.py. Run it after enhance.py. All pictures at 4096 would take several times the room and gain little.
"""
import argparse
import os

from PIL import Image

from larger import HERE, SIDE, spread

ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
ap.add_argument("files", nargs="+")
ap.add_argument("--count", type=int, default=20, help="of each map")
ap.add_argument("--see", type=float, default=2400, help="as in larger.py")
args = ap.parse_args()


def size(name):
    path = os.path.join(HERE, "content", "hd", name + "_c.png")
    return max(Image.open(path).size) if os.path.exists(path) else SIDE


wide, best, maps = {}, {}, {f: spread(f) for f in args.files}
for of in maps.values():
    for n, (often, _) in of.items():
        wide[n] = min(often, wide.get(n, often))
for of in maps.values():
    ranked = sorted(((min(max(args.see / (o * 2048) - 1, 0), 1) * float(a) ** 0.5, n) for n, (o, a) in of.items() if size(n) < SIDE and args.see / wide[n] > SIDE / 2), reverse=True)
    for gain, n in ranked[:args.count]:
        if gain > 0:
            best[n] = max(best.get(n, 0), gain)
print("\n".join(sorted(best, key=best.get, reverse=True)))
