#!/usr/bin/env python3
"""The unseen boxes of a map: content/MAP/volumes.json. Most set something off when somebody walks into them; others are ladders, water, or hurt.

    python3 tools/volumes.py --decomp REPO --dump GAME_DIR --map MAP ...

Each has the tag of what it sets off, or its class as `kind`, and its planes in metres (Godot's axes): inside is where a point is behind all of them.
"""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export_level as ex                                                         # noqa: E402


KINDS = ("LadderVolume", "WaterVolume", "PhysicsVolume", "TriggerablePhysicsVolume", "ElectrifiedObject")


def cross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def planes(flat):
    corners = [flat[i:i + 3] for i in range(0, len(flat), 3)]
    middle = [sum(c[k] for c in corners) / len(corners) for k in range(3)]
    out = []
    for i in range(0, len(corners) - 2, 3):
        a, b, c = corners[i:i + 3]
        n = cross([b[k] - a[k] for k in range(3)], [c[k] - a[k] for k in range(3)])
        long = sum(x * x for x in n) ** 0.5
        if long < 1e-6:
            continue
        n = [x / long for x in n]
        d = sum(n[k] * a[k] for k in range(3))
        if sum(n[k] * middle[k] for k in range(3)) > d:            # outwards
            n, d = [-x for x in n], -d
        new = [round(x, 4) for x in n] + [round(d, 3)]
        if not any(all(abs(new[k] - o[k]) < 0.01 for k in range(4)) for o in out):
            out.append(new)
    # only a body without dents can be told by its planes
    dents = sum(any(sum(p[k] * c[k] for k in range(3)) > p[3] + 0.05 for p in out) for c in corners)
    return out, dents


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--decomp", required=True)
    ap.add_argument("--dump", required=True)
    ap.add_argument("--map", required=True, nargs="+")
    ap.add_argument("--out", default="content")
    args = ap.parse_args()
    game = ex.Game(os.path.expanduser(args.decomp), args.dump)
    for name in args.map:
        path = next(p for p in game.places[name.lower()] if p.lower().endswith(".unr"))
        pkg, folder = game.package(path), os.path.join(args.out, name)
        scene, found = ex.Scene(game, folder), []
        for e in pkg.exports:
            kind = pkg.class_name_of(e)
            if kind != "Volume" and kind not in KINDS or not e["size"]:
                continue
            values = game.properties(pkg, e)
            tag = values.get("AssociatedActorTag")
            flat = scene.block(pkg, values) if tag or kind in KINDS else []
            if not flat:
                continue
            sides, dents = planes(flat)
            low, high = [min(flat[k::3]) for k in range(3)], [max(flat[k::3]) for k in range(3)]
            found.append({"name": pkg.name(e["name"]), "tag": tag, "kind": kind, "planes": sides, "low": low, "high": high})
            print("%s %s is %s: %d sides, %s to %s%s" % (name, found[-1]["name"], "a " + kind if kind in KINDS else "for " + tag, len(sides), low, high, ", DENTS %d" % dents if dents else ""))
        with open(os.path.join(folder, "volumes.json"), "w", encoding="utf-8") as fh:
            json.dump(found, fh)


if __name__ == "__main__":
    main()
