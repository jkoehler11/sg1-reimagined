#!/usr/bin/env python3
"""The talks between the missions, the end of the last mission and the farewell: the original recorded them and no map of it plays them.

    python3 tools/talks.py --decomp REPO --dump GAME_DIR [--content content]

Puts the recordings that tools/talks.json names into content/speech and loudness.json, and writes the two people who are only
seen here, Shifu and Jonas Quinn, to content/characters. Then tools/enhance.py for their pictures and tools/export_faces.py for the lips;
prototype/talks.gd plays them and prototype/talk_scenes.gd says who stands where.
The original has no text for them: tools/hear.py listens and writes the captions.
"""
import argparse
import json
import os
import struct
import subprocess
import sys

from prologue import HERE, lines

MOVES = "p90_com_idle,P90_passive_idle,P90_passive_walk,passive_idle,passive_walk,com_run,cr_idle,cr_walk,hack_idle,hack_think"
PEOPLE = {"shifu": "Haresis_anim.Harsesis", "jonas": "sg1_anim.sg1_crew_jonas"}


def mend(path):
    """The place for a weapon has no direction in some of Jonas's clips, and the engine can't turn by nothing: none is taken for no turn."""
    data = bytearray(open(path, "rb").read())
    size = struct.unpack_from("<I", data, 12)[0]
    g = json.loads(data[20:20 + size])
    for a in g["animations"]:
        for c in a["channels"]:
            if c["target"]["path"] == "rotation":
                keys = g["accessors"][a["samplers"][c["sampler"]]["output"]]
                at = 28 + size + g["bufferViews"][keys["bufferView"]].get("byteOffset", 0) + keys.get("byteOffset", 0)
                for i in range(keys["count"]):
                    if struct.unpack_from("<4f", data, at + i * 16) == (0, 0, 0, 0):
                        struct.pack_into("<4f", data, at + i * 16, 0, 0, 0, 1)
    open(path + ".new", "wb").write(data)
    os.replace(path + ".new", path)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--decomp", required=True)
    ap.add_argument("--dump", required=True)
    ap.add_argument("--content", default=os.path.join(os.path.dirname(HERE), "content"))
    args = ap.parse_args()
    for name, mesh in PEOPLE.items():
        subprocess.run([sys.executable, os.path.join(HERE, "export_character.py"), "--decomp", args.decomp, "--dump", args.dump, "--mesh", mesh, "--set", "sg1_anim.sg1_p90_anim_default",
                        "--moves", MOVES, "--out", os.path.join(args.content, "characters", name + ".glb")], check=True)
        mend(os.path.join(args.content, "characters", name + ".glb"))
    subprocess.run([sys.executable, os.path.join(HERE, "shifu.py"), os.path.join(args.content, "characters", "shifu.glb")], check=True)      # his pictures are not on the disc
    lines(args.dump, args.content, json.load(open(os.path.join(HERE, "talks.json"), encoding="utf-8")))
