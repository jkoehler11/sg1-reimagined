#!/usr/bin/env python3
"""Who is in the game: content/cast.json, from the default values of the classes.

    python3 tools/export_cast.py --defaults DIR [--out content/cast.json]

DIR is what `defaults-emit.py GAME/System --emit DIR` of the decompilation writes, and SOURCE the classes' reconstructed text, for who
extends whom. `pawns` has mesh, health, speeds and so on of every person and creature; `rosters` which pawn a roster entry is; `squads` the
rosters of a squad that a map does not list itself.
"""
import argparse
import glob
import json
import os
import re

KEEP = {"mesh", "health", "groundspeed", "collisionheight", "collisionradius", "sightradius", "voicetype", "drawscale", "requiredequipment", "defaultweapon",
        "favoriteweapon", "walkingpct", "jumpz", "skins", "pawnclass", "controllerclass", "firstequipment", "regularmovementanims", "standingautofireanim",
        "headshotradius", "sgvoicepackclass", "additionalequipment", "weaponclass", "maxhealth", "superhealthmax", "healthmax", "accuracy", "skill"}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--defaults", required=True)
    ap.add_argument("--source", required=True)
    ap.add_argument("--out", default="content/cast.json")
    args = ap.parse_args()
    parent, own, names = {}, {}, {}
    for path in glob.glob(os.path.join(args.source, "*.uc")):
        found = re.search(r"^\s*class\s+(\w+)\s+(?:extends|expands)\s+(\w+)", open(path, errors="replace").read(), re.I | re.M)
        if found:
            parent[found[1].lower()], names[found[1].lower()] = found[2].lower(), found[1]
    for path in glob.glob(os.path.join(args.defaults, "*", "*.uc")):
        name, text = os.path.basename(path).split(".")[0].lower(), open(path, errors="replace").read()
        objects = {b: a for a, b in re.findall(r"Begin Object Class=(\w+) Name=(\w+)", text)}
        plain = re.sub(r"Begin Object.*?End Object", "", text, flags=re.S)
        values = {k.lower(): v.strip() for k, v in re.findall(r"^\s*(\w+(?:\(\d+\))?)=(.*)$", plain, re.M)}
        values["members"] = [objects.get(v.split("'")[1], v.split("'")[0]) for k, v in sorted(values.items()) if k.startswith("members(") and "'" in v]
        own[name] = values

    def line(c):
        while c:
            yield c
            c = parent.get(c)

    def full(c):
        out = {}
        for x in reversed(list(line(c))):
            out.update({k: v for k, v in own.get(x, {}).items() if v != []})
        return out

    cast = {"pawns": {}, "rosters": {}, "squads": {}}
    for c in names:
        kin = set(line(c))
        if "pawn" in kin:
            v = full(c)
            if "mesh" in v:
                cast["pawns"][names[c]] = {k: x for k, x in v.items() if k.split("(")[0] in KEEP}
                cast["pawns"][names[c]]["kin"] = [names.get(x, x) for x in line(c)]
        elif "rosterentry" in kin:
            cast["rosters"][names[c]] = {k: x for k, x in full(c).items() if k.split("(")[0] in KEEP}
        elif "squadroster" in kin:
            cast["squads"][names[c]] = full(c).get("members", [])
    json.dump(cast, open(args.out, "w"), indent=1)
    print({k: len(v) for k, v in cast.items()})


if __name__ == "__main__":
    main()
