#!/usr/bin/env python3
"""The pictures of the original's main menu, its music, and the pieces of the loading screen (the quiet ones of several missions).

    python3 tools/export_menu.py --decomp REPO --dump GAME_DIR --out DIR [--music]      # --music: only the pieces of the loading screen

A picture that has a mask gets it as its alpha. The menu's scene itself is the map `MainMenu` (export_level.py).
"""
import argparse
import glob
import os
import subprocess

from PIL import Image, ImageChops
from export_level import Game, Scene

PICTURES = {"MM_main_menu": "MM_main_menu_Mask", "MM_main_menu_window": "MM_main_menu_window_mask", "MM_main_menu_window_full": "MM_main_menu_window_full_Mask",
            "MM_highlight": None, "MM_high_select": None, "MM_high_mouseover": None, "MM_main_menu_fx": None}

ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
ap.add_argument("--decomp", required=True)
ap.add_argument("--dump", required=True)
ap.add_argument("--out", default="content/menu")
ap.add_argument("--music", action="store_true")
args = ap.parse_args()

# What the loading screen may play besides loading.wav: whole pieces, or the calm bars of a mission one after the other, as the game plays them there.
QUIET = {"loading2": "M02A/M02_amb1.wav", "loading3": "M04/M04_amb1.wav", "loading4": "M13/13_amb.wav", "loading5": "M12/12a_*_n.wav", "loading6": "M05/05_*_n.wav"}


def loudness(source):
    """How loud it is to an ear, in LUFS."""
    said = subprocess.run(["ffmpeg", "-nostats", *source, "-af", "ebur128", "-f", "null", "-"], capture_output=True, text=True, check=True, stdin=subprocess.DEVNULL).stderr
    return float(said.rsplit("I:", 1)[1].split("LUFS")[0])


def quiet_pieces():
    """All of them as loud as the first."""
    goal = loudness(["-i", os.path.join(args.out, "loading.wav")])
    for name, files in QUIET.items():
        parts = sorted(glob.glob(os.path.join(args.dump, "Music", files)))
        source = [x for f in parts for x in ("-i", f)]
        join = "".join("[%d:a]" % i for i in range(len(parts))) + "concat=n=%d:v=0:a=1" % len(parts)
        raw = os.path.join(args.out, name + ".new.wav")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", *source, "-filter_complex", join, "-c:a", "pcm_s16le", raw], check=True, stdin=subprocess.DEVNULL)
        gain = goal - loudness(["-i", raw])
        new = os.path.join(args.out, name + ".new.ogg")
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", raw, "-af", "volume=%.2fdB,alimiter=limit=0.95:level=false" % gain, "-c:a", "libvorbis", "-q:a", "6", new], check=True, stdin=subprocess.DEVNULL)
        os.remove(raw)
        os.replace(new, os.path.join(args.out, name + ".ogg"))
        print("%s: %d files, %+.1f dB" % (name, len(parts), gain), flush=True)


if args.music:
    quiet_pieces()
    raise SystemExit
game = Game(os.path.expanduser(args.decomp), args.dump)
pkg = game.package(game.places["sg1_mainmenutex"][0])
scene = Scene(game, args.out)


def picture(name):
    number = scene.image(pkg, pkg.by_path[("texture", name.lower())])[0]
    return Image.open(os.path.join(args.out, scene.images[number]["uri"]))


for name, mask in PICTURES.items():
    im = picture(name).convert("RGBA")
    if mask:
        m = picture(mask).convert("RGBA")
        alpha = m.getchannel("A") if m.getchannel("A").getextrema()[0] < 255 else m.convert("L")
        im.putalpha(alpha.resize(im.size))
    im.save(os.path.join(args.out, name + ".png"))
    print(name, im.size, "alpha", im.getchannel("A").getextrema())
water = game.package(game.places["stargate_gate_tex"][0])
number = scene.image(water, water.by_path[("texture", "gate_water")])[0]
Image.open(os.path.join(args.out, scene.images[number]["uri"])).convert("RGB").save(os.path.join(args.out, "gate_water.png"))
chev = {}
for state in ("dark", "Lit"):
    number = scene.image(water, water.by_path[("texture", "gate_chev_" + state.lower())])[0]
    chev[state] = Image.open(os.path.join(args.out, scene.images[number]["uri"])).convert("RGB")
seen = ImageChops.subtract(chev["Lit"], chev["dark"]).convert("L").point(lambda v: min(v * 4, 255))      # only what the lit one adds
glow = Image.composite(chev["Lit"], Image.new("RGB", chev["Lit"].size), seen)
glow.resize((1024, 1024), Image.LANCZOS).save(os.path.join(args.out, "chevron_glow.png"))
big = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../engine/upscaler/realesrgan-ncnn-vulkan")
for name in ("MM_main_menu", "MM_main_menu_window") if os.path.exists(big) else ():
    file = os.path.abspath(os.path.join(args.out, name + ".png"))
    subprocess.run([big, "-i", file, "-o", file.replace(".png", "_hd.png"), "-n", "realesrgan-x4plus"], cwd=os.path.dirname(big), capture_output=True, check=True)
for folder, piece, name in (("entry", "10_17_nc", "music"), ("M02A", "M02_amb2", "loading")):
    music = glob.glob(os.path.join(args.dump, "Music", folder, piece + ".wav"))[0]
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", music, "-c:a", "pcm_s16le", os.path.join(args.out, name + ".wav")], check=True)
quiet_pieces()
