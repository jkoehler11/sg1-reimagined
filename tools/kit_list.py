#!/usr/bin/env python3
"""What single pieces a package of the disc has, with how far each reaches from its own middle in metres (x, up, z as in Godot): kit_list.py --decomp REPO --dump GAME_DIR PACKAGE ...
For designing a new mission (tools/newmap.py)."""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export_level as X

ap = argparse.ArgumentParser()
ap.add_argument("--decomp", required=True)
ap.add_argument("--dump", required=True)
ap.add_argument("packages", nargs="+")
a = ap.parse_args()
game = X.Game(a.decomp, a.dump)
for name in a.packages:
    pkg = game.package(game.places[name.lower()][0])
    print("==", name)
    for k, e in sorted(pkg.by_path.items()):
        if k[0] != "staticmesh":
            continue
        try:
            m = game.data.read(pkg, e)
            low, high = [1e9] * 3, [-1e9] * 3
            for _slot, streams, _i in game.meshes.primitives(m):
                p = streams["POSITION"]
                for i in range(3):
                    low[i], high[i] = min(low[i], min(p[i::3])), max(high[i], max(p[i::3]))
            s = X.SCALE
            print("%s %s" % (k[1].split(".")[-1], " ".join("%.1f..%.1f" % (low[i] * s, high[i] * s) for i in range(3))))
        except Exception as bad:
            print(k[1], "-", bad)
