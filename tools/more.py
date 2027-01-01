#!/usr/bin/env python3
"""The pictures that some maps need beside those that are there: one mission more in a game that is built already. tools/build.py calls it.

    .venv/bin/python tools/more.py M07A M07B ... --level quick|high|full

The source pictures of what is built may be gone by now (empty files, see thin() in build.py). So these are made in a folder of their own, by the tools that made the others,
and move to content/hd when all of them are done. bake_pictures.gd then packs what is new. Stopped halfway, it goes on with the next that is not made.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys

from enhance import pictures
from larger import HERE, spread

SEE, COUNT = 2400, 20                                       # as pick4k.py
BUT = ("m01tex", "sky", "clouds")                           # as build.py for the other missions
CONTENT = os.path.join(HERE, "content")
HD = os.path.join(CONTENT, "hd")


def run(tool, *more):
    print("$", tool, *[m[:200] for m in more], flush=True)
    subprocess.run([sys.executable, "tools/%s.py" % tool, *more], cwd=HERE, check=True)


def sharp():
    """What sharpest.py found, for each map, and from it how much detail each picture has at 4096: that is not measured again, as the picture may be gone."""
    out = {}
    for m in os.listdir(CONTENT):
        file = os.path.join(CONTENT, m, "sharp.json")
        if os.path.exists(file) and os.path.exists(os.path.join(CONTENT, m, "level.gltf")):
            with open(file) as f:
                gain = json.load(f)
            seen = spread(os.path.join(CONTENT, m, "level.gltf")) if gain else {}
            for n, v in gain.items():
                often, area = seen.get(n, (0, 0))
                k = min(max(SEE / (often * 2048) - 1, 0), 1) * float(area) ** 0.5 if often else 0
                if v and k:
                    out[n] = max(out.get(n, 0), v / k)
                else:
                    out.setdefault(n, 0)
    return out


def worth(maps, large):
    """The pictures of these maps that gain most from 4096, as pick4k.py finds them. Its sizes come from files that may be empty now, so what is large already is told from sharp.json."""
    of, wide, best = [spread(f) for f in maps], {}, set()
    for found in of:
        for n, (often, _) in found.items():
            wide[n] = min(often, wide.get(n, often))
    for found in of:
        ranked = sorted(((min(max(SEE / (o * 2048) - 1, 0), 1) * float(a) ** 0.5, n) for n, (o, a) in found.items() if n and n not in large and SEE / wide[n] > 2048), reverse=True)
        best |= {n for gain, n in ranked[:COUNT] if gain > 0}
    return {n for n in best if not any(k in n.lower() for k in BUT)}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("maps", nargs="+")
    ap.add_argument("--level", choices=["quick", "high", "full"], required=True)
    args = ap.parse_args()
    maps = ["content/%s/level.gltf" % m for m in args.maps]
    os.chdir(HERE)
    own = "content/build/more-" + args.maps[0]
    os.makedirs(own, exist_ok=True)
    has = sharp() if args.level == "full" else {}
    every = set().union(*[pictures(f)[2] for f in maps])
    there = {n for n in every if os.path.exists(os.path.join(HD, n + "_c.png")) or os.path.exists(os.path.join(CONTENT, "people", n + "_c.png"))}
    large = worth(maps, has) if args.level == "full" else set()
    names = sorted((every - there) | (large & every))
    print("%d pictures of %d, %d of them 4096 wide" % (len(names), len(every), len(large & every)), flush=True)
    if names:
        run("enhance", *maps, "--plain" if args.level == "quick" else "--single", "--only", ",".join(names), "--out", own)
        run("relief", own)
        if large & every:
            run("larger", *maps, "--see", str(SEE), "--relief", "2048", "--hd", own, "--only", ",".join(sorted(large & every)))
    made = [f for f in sorted(os.listdir(own)) if f.endswith(".png") and f[:-6] in names]
    lacking = set(names) - {f[:-6] for f in made}
    if lacking:
        raise SystemExit("not made: " + ", ".join(sorted(lacking)))
    for f in made:
        os.utime(os.path.join(own, f))                      # newer than what is packed
        os.replace(os.path.join(own, f), os.path.join(HD, f))
    shutil.rmtree(own)
    if args.level == "full":
        import sharpest
        gains(args.maps, has, {f[:-6] for f in made if f.endswith("_c.png")}, sharpest.fine)


def gains(maps, has, new, fine):
    """sharp.json of these maps, as sharpest.py writes it."""
    has = dict(has, **{n: fine(n) for n in new})
    for m in maps:
        found = spread(os.path.join(CONTENT, m, "level.gltf"))
        out = {n: round(has[n] * min(max(SEE / (often * 2048) - 1, 0), 1) * float(area) ** 0.5, 3) for n, (often, area) in found.items() if n and has.get(n)}
        with open(os.path.join(CONTENT, m, "sharp.json"), "w") as f:
            json.dump(dict(sorted(out.items(), key=lambda x: -x[1])), f, indent=0)


if __name__ == "__main__":
    main()
