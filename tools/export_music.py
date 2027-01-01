#!/usr/bin/env python3
"""The music an exported map asks for: content/music/DIR/NAME.f32, stereo floats at 44100 a second without a header.

    python3 tools/export_music.py --dump GAME_DIR content/MAP/actors.json ... [--whole M20]

--whole takes a folder of the disc as it is: no map plays the score of mission 20, the prologue does (prototype/music.gd).

The original's music is made of pieces of a bar or two that follow each other without a gap; the game reads them bit by bit. Needs ffmpeg.
Files that are there already are kept.
"""
import argparse
import json
import os
import subprocess
from concurrent.futures import ThreadPoolExecutor

ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
ap.add_argument("maps", nargs="*")
ap.add_argument("--whole", nargs="*", default=[])
ap.add_argument("--dump", required=True)
ap.add_argument("--out", default="content/music")
args = ap.parse_args()
root = os.path.join(args.dump, "Music")
folders = {d.lower(): d for d in os.listdir(root)}
jobs, missing = {}, []
for path in args.maps:
    for a in json.load(open(path, encoding="utf-8"))["actors"]:
        if a["class"] != "IMusicActor":
            continue
        folder = a["properties"].get("myDirectory", "").lower()
        files = {f.lower(): f for f in os.listdir(os.path.join(root, folders[folder]))} if folder in folders else {}
        for s in a["properties"].get("segments", []):
            name = next(x["value"] for x in s if x["name"] == "SegmentName").lower()
            if name + ".wav" in files:
                jobs[os.path.join(args.out, folder, name + ".f32")] = os.path.join(root, folders[folder], files[name + ".wav"])
            else:
                missing.append(folder + "/" + name)

for folder in args.whole:
    for f in os.listdir(os.path.join(root, folders[folder.lower()])):
        if f.lower().endswith(".wav"):
            jobs[os.path.join(args.out, folder.lower(), f.lower()[:-4] + ".f32")] = os.path.join(root, folders[folder.lower()], f)


def make(job):
    to, path = job
    if os.path.exists(to):
        return 0
    os.makedirs(os.path.dirname(to), exist_ok=True)
    code = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-f", "f32le", "-ac", "2", "-ar", "44100", to + ".part"], stdin=subprocess.DEVNULL).returncode
    if not code:
        os.replace(to + ".part", to)
    return code


with ThreadPoolExecutor(6) as pool:
    bad = sum(map(bool, pool.map(make, jobs.items())))
print("%d pieces of music, %d that ffmpeg refused, %d not to be found: %s" % (len(jobs), bad, len(missing), ", ".join(missing[:8])))
