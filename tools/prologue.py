#!/usr/bin/env python3
"""What plays before the tutorial: the original recorded a prologue (Speech/prologue_Final), but no map of it is on the disc.

    python3 tools/prologue.py --decomp REPO --dump GAME_DIR [--content content]

Writes the throne room of Anubis (the map M20D, where the original has him at the end of the game), Anubis, his First Prime and a Kull warrior
(content/characters), the small ships (content/prologue; the mothership in it is what mission 8 shows, the prologue has its own from tools/fleet.py), and the ten lines of the scenes before the infirmary
(content/speech, loudness.json; their words come with tools/hear.py). The lines of the infirmary belong to M00, which export_sounds.py serves.
Then tools/enhance.py for the pictures and tools/export_faces.py for the lips; prototype/prologue.gd plays it.
"""
import argparse
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import export_level

LINES = ["prol_02_a_anubis", "prol_08_a_firstprimeofanubis", "prol_08_b_anubis", "prol_08_c_firstprimeofanubis",
    "prol_08_d_anubis", "prol_08_e_firstprimeofanubis", "prol_09_a_carter", "prol_09_b_oneill", "prol_09_c_carter", "prol_09_d_oneill"]
STILL = "staff_passive_idle,staff_passive_walk,staff_com_idle"
PRIME = STILL + ",staff_cr_idle,staff_cr_walk,staff_com_walk,staff_com_run,staff_com_run_bk,staff_com_run_strafe_L,staff_com_run_strafe_R,staff_com_fire,staff_cr_fire,staff_passive_fidget1,staff_passive_fidget3,staff_com_turn_l,staff_com_turn_r"
PEOPLE = [
    ("anubis", "Anubis_anim.anubis", "jaffa_anim.jaffa_anims", STILL),
    ("prime", "jaffa_anim.Jaffa_Captain", "jaffa_anim.jaffa_anims", PRIME),
    ("kull", "super_soldier_anim.super_soldier", "super_soldier_anim.super_anim", ""),
]
SHIPS = {"mothership": ("veh_anubismothership", "anubis_mothership"), "glider": ("veh_deathglider", "deathglider"), "alkesh": ("veh_alkesh_cm", "veh_alkesh_cm")}


def ships(game, out):
    scene = export_level.Scene(game, os.path.join(out, "prologue"))
    for name, (package, mesh) in SHIPS.items():
        pkg = game.package(next(p for p in game.places[package] if p.lower().endswith(".usx")))
        number = scene.mesh(pkg, pkg.by_path[("staticmesh", mesh)])
        scene.nodes.append({"name": name, "mesh": number})
        print("  %s: %d parts" % (name, len(scene.meshes[number]["primitives"])))
    scene.write("prologue")


def lines(dump, out, some=None):
    """`some` are files below Speech; without it the lines of the prologue. What is said in them is heard later (tools/hear.py)."""
    from export_sounds import loudest
    files = {n: json.load(open(os.path.join(out, n + ".json"))) for n in ("captions", "loudness")}
    for file in some or ["prologue_Final/" + n for n in LINES]:
        name = file.split("/")[-1].lower()
        to = os.path.join(out, "speech", name + ".wav")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(dump, "Speech", file + ".wav"), "-c:a", "pcm_s16le", to], check=True, stdin=subprocess.DEVNULL)
        files["captions"].setdefault(name, "")
        files["loudness"]["speech/" + name] = loudest(to)
    for n, indent in (("captions", 1), ("loudness", 0)):
        path = os.path.join(out, n + ".json")                # beside it first: the game may be reading
        with open(path + ".new", "w", encoding="utf-8") as fh:
            json.dump(files[n], fh, indent=indent, sort_keys=True, ensure_ascii=False)
        os.replace(path + ".new", path)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--decomp", required=True)
    ap.add_argument("--dump", required=True)
    ap.add_argument("--content", default=os.path.join(os.path.dirname(HERE), "content"))
    args = ap.parse_args()
    jobs = [subprocess.Popen([sys.executable, os.path.join(HERE, "export_character.py"), "--decomp", args.decomp, "--dump", args.dump, "--mesh", mesh]
                             + (["--set", moves, "--moves", which] if which else []) + ["--out", os.path.join(args.content, "characters", name + ".glb")])
            for name, mesh, moves, which in PEOPLE]
    game = export_level.Game(os.path.expanduser(args.decomp), args.dump)
    export_level.export(game, "M20D", args.content)
    ships(game, args.content)
    lines(args.dump, args.content)
    if any([j.wait() for j in jobs]):
        sys.exit("a character was not written")


if __name__ == "__main__":
    main()
