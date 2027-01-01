#!/usr/bin/env python3
"""Makes content/ from the player's own copy of the 2005 game: every tool in the right order, as many at once as memory allows.

    .venv/bin/python tools/build.py --game GAME_DIR --estimate          # how long each level of textures takes on this computer, and what it needs
    .venv/bin/python tools/build.py --game GAME_DIR --level high        # quick, high or full; the same again goes on where it stopped
    .venv/bin/python tools/build.py --level full                        # later: only what a higher level adds (the game's folder is remembered)
    .venv/bin/python tools/build.py --missions 7,12                     # beside the start of the story only these, or these as well when others are there; "all", "none"
    .venv/bin/python tools/build.py --list                              # what would run now, and why

content/build.json holds a fingerprint of each finished step: its command, its tool with what that imports, and the steps before it. A step runs again when that has
changed, and so does what follows from it. Each step writes logs to content/build/NAME.log. --decomp is the folder with the decompilation's readers (default: decomp/).
quick enlarges without the graphics card; high paints with Real-ESRGAN; full makes what is seen close up 4096 wide. When all is packed, the source pictures of
the maps go, unless --keep says otherwise: empty files stay in their place, for the game only looks whether they are there. A step that needs them again makes them again.
The maps of all missions are exported in any case, which takes minutes. What takes hours are their textures: those of missions that nobody asked for are left out, and
the game does not offer them until they are built (prototype/chosen.gd). A mission that is added later has a step of its own (tools/more.py).
What the heads are measured by and the Earth come from assets/, unless content/ has files of its own. hear.py writes the captions that the original lacks.
"""
import _thread
import argparse
import copy
import glob
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tarfile
import threading
import time
from pathlib import Path

import fetch
import room


HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CONTENT = os.path.join(HERE, "content")
WORK = os.path.join(CONTENT, "build")
BOOK = os.path.join(CONTENT, "build.json")
P = (os.path.relpath(sys.executable, HERE) if sys.executable.startswith(HERE) else sys.executable).replace(" ", "\x1f")
LEVELS = ["quick", "high", "full"]
EARLY = "content/DM-Subterranean/level.gltf content/M00/level.gltf content/M02?/level.gltf content/MainMenu/level.gltf"
LATER = " ".join("content/M%s?/level.gltf" % k for k in ("03", "04", "06", "07", "08", "09", "1?", "2?"))
# The start is always made: the crystal cave, the prologue, the tutorial, missions 1, 2 and 5, and the rooms that the talks between them borrow (main.gd, STAGED). The others can be chosen.
START = "DM-Subterranean M00 MainMenu prologue M01A M02A M02B M02C M02D M05A M07A M16A M20D".split()
START_BUT = "m16_mount_perimeter"                           # the land outside, which no talk shows; a twentieth of all pictures
ALSO = {4: ["M12A"], 7: ["M14C"]}                           # rooms that the talks of a mission borrow
# What each adds: its share of all pictures and of those that become 4096 wide, the GB it takes (high, full) and what its source pictures take meanwhile (high, full).
CHOICE = {
    3: (0.001, 0.001, 0.04, 0.04, 0.06, 0.06), 4: (0.075, 0.134, 0.54, 1.60, 0.56, 1.57), 6: (0.023, 0.034, 0.09, 0.33, 0.11, 0.41), 7: (0.066, 0.180, 0.45, 1.87, 0.53, 2.38),
    8: (0.010, 0.029, 0.13, 0.39, 0.15, 0.40), 9: (0.006, 0.010, 0.04, 0.11, 0.04, 0.11), 10: (0.037, 0.092, 0.32, 0.93, 0.35, 0.97), 11: (0.008, 0.015, 0.06, 0.17, 0.06, 0.16),
    12: (0.074, 0.148, 0.56, 1.69, 0.56, 1.59), 13: (0.011, 0.069, 0.12, 0.69, 0.12, 0.77), 14: (0.026, 0.086, 0.29, 0.95, 0.33, 1.05), 15: (0.054, 0.142, 0.36, 1.30, 0.36, 1.38),
    16: (0.081, 0.096, 0.27, 0.98, 0.30, 1.12), 17: (0.009, 0.050, 0.05, 0.39, 0.06, 0.54), 18: (0.046, 0.063, 0.12, 0.54, 0.13, 0.70), 19: (0.094, 0.102, 0.38, 1.16, 0.43, 1.29),
    20: (0.082, 0.075, 0.37, 0.92, 0.40, 0.95), 21: (0.029, 0.061, 0.18, 0.59, 0.18, 0.56)}
SHARED = 0.75                                               # missions share pictures: several together take about this much of the sum
cover = set(CHOICE)                                         # the missions whose pictures the steps make; main() sets it
ALL = "content/*/level.gltf"
LAND = "M02A M02B M02C M02D"
METAL = "M05_elevator_floor,M05_walkway,M17_blastdoors_1_a,M05_elevator_wall"      # metal.py draws these from the picture before its second enlarging
PROLOGUE_BUT = "m15_,m19_door,m19_rail,m19_scap,m19_sec,m19_shield,balcony,base_panel,corridor_light,patternfloor,pilar_02,pillar_02,security,tent,threelights"
GB = {"quick": 23, "high": 24, "full": 36}                  # what a finished level takes; quick is measured on Windows, the others reckoned from what each kind of file takes
PEAK = {"quick": 26, "high": 32, "full": 53}                # and at its largest, before the source pictures go
MAKERS = ["hd_levels", "hd_effects", "metal", "hd_again", "drawn", "skies", "relief", "large1", "large2", "large3"]      # they make or change the pictures of the maps
READERS = MAKERS + ["fleet", "sharpest"]
# Hours hang on enhance.py and larger.py, so a change of their text alone asks for nothing. If it alters most pictures, raise the number: all are made again.
# If it alters a few, add these to tools/redo.txt instead.
NUMBER = {"enhance": 1, "larger": 1, "room": 1, "fetch": 1}
REDO = os.path.join(HERE, "tools/redo.txt")
UNPACKED = re.compile(r"Gate_chev_dark_")                   # gate.gd reads these itself
# Seconds on the computer these were measured on: 12 cores with 24 threads, a Radeon RX 6600. SPEED holds what measure() said there.
SPEED = {"cpu": 0.32, "card": 3.2}


# GB that a step takes at least, when its tools do one thing after another (room.py); the table in steps() says what it takes with all their jobs.
LEAST = {"costumes": 8, "planet": 4, "shifu": 8, "jacob": 8, "exports": 3, "later": 3}
LOW = 1.5                                                  # GB: with less free, the youngest step is stopped and comes again when it is alone


class Step:
    def __init__(self, name, after, cpu, card, ram, commands, have=None, levels=LEVELS, tools="", title=""):
        self.name, self.after, self.cpu, self.card, self.ram = name, after.split(), cpu, card, ram
        self.commands, self.have, self.levels, self.tools, self.title = commands, have, levels, tools.split(), title
        self.least, self.got = min(LEAST.get(name, ram), ram), ram      # GB: with one job at a time, and what it was given


def steps(level, game, decomp):
    """In the order of the README, with what was wrong in it put right. Wildcards are opened when a step starts, since earlier ones make the files."""
    game, decomp = (x.replace(" ", "\x1f") for x in (game, decomp))      # expand() cuts at spaces and then puts these back
    p, d = P + " tools/", " --decomp %s --dump %s" % (decomp, game)
    three = d + " --bank content/build/sounds"
    how = " --plain" if level == "quick" else " --single"
    slow = level != "quick"
    card = lambda high: high if slow else 0
    cpu = lambda quick, high=0: high if slow else quick
    S = Step
    return [
        S("sounds", "", 20, 0, 1, [P + " %s/tools/sound-export.py --dump %s/Sounds --out content/build/sounds" % (decomp, game)], title="Unpacking the sounds"),
        S("scripts", "", 45, 0, 1, [P + " %s/tools/defaults-emit.py %s/System --emit content/build/defaults" % (decomp, game), "classes"], title="Reading the original's scripts"),
        S("free", "", 40, 0, 1, [p + "fetch_free.py", p + "fetch_free.py --fine"], title="Fetching free scans of ground and plants (2.6 GB)"),
        S("heads", "", 30, 0, 1, ["heads"], title="Fetching what the heads are made of (400 MB)"),
        S("exports", "sounds scripts free", 156, 0, 5, [p + "exports.py all" + three + " --defaults content/build/defaults --source content/build/classes"], tools="export_character export_cast export_level export_menu export_sounds export_music export_faces prologue volumes zat briefing", title="Exporting maps, people and music"),
        S("missions", "exports", 122, 0, 3, [p + "exports.py missions" + three], tools="export_character export_sounds export_music replicators newmap newmissions shipskin", title="Building missions 1 and 5"),
        S("later", "missions", 125, 0, 6, [p + "exports.py later" + three], tools="export_character export_level export_sounds export_music export_faces volumes newmissions", title="Exporting the other missions"),
        S("talks", "later", 46, 0, 2, [p + "sos.py --dump " + game, p + "talks.py" + d, p + "export_faces.py --dump " + game], title="Speech and lips"),
        S("hear", "talks", 420, 0, 2, [p + "hear.py"], tools="briefing", title="Listening to the recordings for captions"),
        # pictures
        S("hd_people", "talks", cpu(110, 300), card(800), 3, [p + "enhance.py content/characters/*.glb content/first/*.glb" + how], title="Textures of people and weapons"),
        S("hd_levels", "hd_people", cpu(490, 800), card(2380), 3, [p + "enhance.py content/*/level.gltf" + how], title="Textures of all maps"),
        S("hd_effects", "hd_levels", 6, card(14), 3, [p + "enhance.py " + EARLY + " --effects" + how], title="Smoke, dust and water"),
        S("metal", "hd_effects", 40, card(20), 3, [p + "enhance.py content/DM-Subterranean/level.gltf content/M00/level.gltf content/MainMenu/level.gltf content/M17?/level.gltf --only " + METAL + how + " --out content/build/metal", p + "metal.py --from content/build/metal"], title="Metal of the base"),
        S("hd_again", "metal", 120, 360, 3, [p + "enhance.py " + EARLY + " content/characters/*.glb --again content/hd --out content/hd_new --single", p + "enhance.py content/first/p90.glb --largest 4096 --only wep_P90 --out content/hd_new --single", "adopt"], levels=LEVELS[1:], title="Small textures once more"),
        S("drawn", "hd_again metal", 210, 0, 3, [p + "sky.py --out content/hd", p + "fronds.py --out content/hd", p + "signs.py"], title="Sky, plants and signs"),
        S("skies", "drawn", 122, 0, 3, [p + "skies.py content"], title="The other skies"),
        S("relief", "skies", 2, 0, 2, [p + "relief.py"], title="Depth of walls"),
        S("large1", "relief", 500, 1100, 3, [p + "larger.py content/M20D/level.gltf content/prologue/level.gltf content/characters/anubis.glb content/characters/prime.glb content/characters/kull.glb --but " + PROLOGUE_BUT], levels=["full"], title="4K textures of the prologue"),
        S("large2", "large1", 1200, 3200, 3, [p + "larger.py content/M00/level.gltf content/M02?/level.gltf --see 2400 --relief 2048"], levels=["full"], title="4K textures of the tutorial and mission 2"),
        S("large3", "large2", 4200, 10000, 4, ["pick4k", p + "larger.py " + LATER + " --see 2400 --relief 2048 --only @content/build/want4k.txt --but M01Tex,sky,clouds"], levels=["full"], tools="pick4k", title="4K textures of the other missions"),
        # land and space
        S("land", "free exports", 28, 0, 3, ["ENGINE bake_free.gd", p + "trees.py"], title="Plants and trees"),
        S("ground", "land relief", 62, 0, 3, [p + "ground.py " + LAND], title="Ground of mission 2"),
        S("rocks", "ground", 29, 0, 3, [p + "rocks.py DM-Subterranean " + LAND], title="Rocks"),
        S("edges", "rocks", 80, 0, 3, [p + "edges.py DM-Subterranean M00 " + LAND + " MainMenu"], title="Rounded edges"),
        S("fleet", "relief", 18, 0, 2, [p + "fleet.py", p + "craft.py"], title="Ships"),
        S("planet", "relief", 379, 0, 7, [p + "planet.py"], title="The planet of the prologue"),
        S("earth", "planet", 284, 0, 4, [p + "planet.py earth"], have="content/source/earth.png", title="The Earth"),
        # people
        S("scans", "heads", 20, 0, 3, [P + " -I tools/scanhead.py", P + " -I tools/scanskin.py"], title="Head scans"),
        S("costumes", "relief", 178, 0, 22, [p + "people.py", p + "costumes.py", p + "hair.py"], tools="cloth kit plate", title="Clothes and armour"),
        S("faces", "costumes", 147, 0, 3, [p + "faces.py", p + "medkit.py", p + "badge.py"], title="Faces"),
        S("newheads", "faces scans", 484, 0, 5, [p + "newhead.py"], tools="collar kit shape", title="Heads"),
        S("shifu", "newheads", 198, 0, 15, [p + "boy.py", p + "newhead.py shifu"], title="Shifu"),
        S("thor", "newheads large1", 14, 0, 3, [p + "thor.py", p + "anubis.py"], title="Thor and Anubis"),
        S("jacob", "shifu", 280, 0, 15, [p + "jacob.py", p + "newhead.py selmak"], title="Jacob"),
        S("large_people", "jacob thor", 520, 1360, 3, [p + "larger.py content/characters/oneill.glb content/characters/carter.glb content/characters/jackson.glb content/characters/tealc.glb content/characters/grey.glb content/characters/soldier.glb content/characters/hammond.glb content/characters/doctor.glb content/characters/walter.glb content/characters/engineer.glb content/characters/jaffa.glb content/characters/thor.glb content/first/hands_*.glb content/people/*.glb --hd content/people --only @tools/people4k.txt"], levels=["full"], title="4K textures of people"),
        S("siler", "large_people jacob thor", 62, 0, 4, [p + "siler.py", p + "newhead.py siler"], title="Sergeant Siler"),
        S("things", "siler", 16, 0, 2, [p + "edges.py --things", p + "zatside.py content/people/zat.glb content/build/zat.glb", "zat", p + "lids.py"], title="Weapons and eyelids"),
        # the end
        S("sharpest", "relief large3 exports later", 69, 0, 3, [p + "sharpest.py MAPS"], title="Which textures matter most"),
        S("pack", "sharpest things edges fleet earth planet", {"quick": 200, "high": 500, "full": 1860}[level], 0, 5, ["ENGINE bake_pictures.gd"], tools="", title="Packing the textures for the graphics card"),
    ]


def maps_of(mission):
    """The maps that a mission needs, those of its talks too."""
    return sorted({os.path.basename(os.path.dirname(f)) for f in glob.glob(os.path.join(CONTENT, "M%02d?" % mission, "level.gltf"))} | set(ALSO.get(mission, [])))


def share(missions, k):
    """How much of all pictures (k 0) or of the large ones (1) the start and these missions have. Some share pictures, so together they have a little less than the sum."""
    some, all_ = sum(CHOICE[m][k] for m in missions), sum(c[k] for c in CHOICE.values())
    start = 0.43 if k == 0 else 0.0
    return start + (1 - start) * some / all_


def lighter(whole):
    """The steps as long as they are with the missions of `cover` alone."""
    if cover != set(CHOICE):
        for s in whole:
            if s.name in ("hd_levels", "large3", "pack"):
                f = share(cover, s.name == "large3")
                f = 0.4 + 0.6 * f if s.name == "pack" else f      # the scans of the ground are packed in any case
                s.cpu, s.card = s.cpu * f, s.card * f
    return whole


def room_of(level, missions):
    """The GB that a level takes with these missions beside the start, finished and at its largest."""
    lack = [room_for(level, m) for m in CHOICE if m not in missions]
    return GB[level] - sum(a for a, b in lack), PEAK[level] - sum(b for a, b in lack)


def room_for(level, mission):
    """The same for what one mission adds."""
    f, c, less = level == "full", CHOICE[mission], SHARED * (0.5 if level == "quick" else 1)
    return c[2 + f] * less, (c[2 + f] + c[4 + f]) * less


def extra(mission, level, game, decomp):
    """The step that adds one mission to what is there."""
    of = {s.name: s for s in steps(level, game, decomp)}
    at = lambda name, k: [CHOICE[mission][k] * x for x in (of[name].cpu, of[name].card)]
    small, large = at("hd_levels", 0), at("large3", 1) if level == "full" else [0, 0]
    command = P + " tools/more.py %s --level %s" % (" ".join(maps_of(mission)) or "M%02dA" % mission, level)
    return Step("mission%d" % mission, "pack", 25 + small[0] + large[0], small[1] + large[1], 4, [command, "ENGINE bake_pictures.gd"], title="Mission %d" % mission)


def digest(*parts):
    h = hashlib.sha256()
    for x in parts:
        h.update(x if isinstance(x, bytes) else str(x).encode())
        h.update(b"\0")
    return h.hexdigest()[:20]


def source(name, seen):
    """A tool and whatever of tools/ it imports."""
    path = os.path.join(HERE, "tools", name + ".py")
    if name in seen or not os.path.exists(path):
        return
    if name in NUMBER:
        seen[name] = b"%d" % NUMBER[name]
        return
    text = seen[name] = open(path, "rb").read()
    for line in re.findall(rb"^[ \t]*(?:from[ \t]+(\w+)[ \t]+import|import[ \t]+([\w, \t]+))", text, re.M):
        for k in (line[0] or line[1]).decode().split(","):
            source(k.split()[0] if k.split() else "", seen)


def prints(todo, game, decomp):
    """The fingerprint of each step. The names of the folders do not count, so the game may be moved. A space in one is \\x1f here, which \\S does not take."""
    out, on = {}, {s.name for s in todo}
    game, decomp = (x.replace(" ", "\x1f") for x in (game, decomp))
    for s in todo:
        seen, files = {}, b""
        for t in s.tools + re.findall(r"tools/(\w+)\.py", " ".join(c for c in s.commands if "sound-export" not in c and "defaults-emit" not in c)):
            source(t, seen)
        text = " ".join(s.commands)
        for f in ["tools/later_people.txt"] * ("exports.py later" in text) + ["prototype/" + x for x in re.findall(r"\w+\.gd", text)] + re.findall(r"@(tools/[\w.]+)", text):
            files += open(os.path.join(HERE, f), "rb").read()
        for f in ("likeness.npz", "measures.json") if s.name == "newheads" else ("words.json",) if s.name == "hear" else ():
            if os.path.exists(os.path.join(CONTENT, f)):
                files += open(os.path.join(CONTENT, f), "rb").read()
        have = os.path.join(HERE, s.have) if s.have else ""
        size = os.path.getsize(have) if have and os.path.exists(have) else 0
        out[s.name] = digest([re.sub(r"[^ ]*/(?=tools/|System|Sounds)", "", c).replace(game, "GAME").replace(decomp, "DECOMP").replace(P, "python") for c in s.commands], sorted(seen.items()), files, size, [out[a] for a in s.after if a in on])
    return out


def parents(s, by):
    """The steps to wait for; one that this level leaves out hands on its own."""
    out = set()
    for a in s.after:
        out |= {a} if a in by["on"] else parents(by["all"][a], by)
    return out


def engine():
    """Godot, whichever is in engine/."""
    found = sorted(glob.glob(os.path.join(HERE, "engine", "Godot*win64_console.exe" if os.name == "nt" else "Godot*linux.x86_64")) or glob.glob(os.path.join(HERE, "engine", "Godot*win64.exe")))
    if not found:
        raise SystemExit("there is no Godot in engine/")
    return found[-1]


def heads(log):
    """What the heads are made of (CREDITS.md): the ICT FaceKit and a head scan with its skin, into engine/."""
    kit, scan = os.path.join(HERE, "engine/facekit"), os.path.join(HERE, "engine/facescan")
    if not os.path.exists(os.path.join(kit, "FaceXModel")):
        packed = os.path.join(WORK, "facekit.tar.gz")
        fetch.file("https://codeload.github.com/USC-ICT/ICT-FaceKit/tar.gz/refs/heads/master", packed)
        with tarfile.open(packed) as t:
            top = t.getnames()[0].split("/")[0]
            t.extractall(kit + ".part", filter="data")
        os.rename(os.path.join(kit + ".part", top), kit)
        os.rmdir(kit + ".part")
        os.remove(packed)
    os.makedirs(scan, exist_ok=True)
    for f in ("LeePerrySmith.glb", "Map-COL.jpg", "Map-SPEC.jpg", "Infinite-Level_02_Tangent_SmoothUV.jpg", "LeePerrySmith_License.txt"):
        to = os.path.join(scan, f)
        if not os.path.exists(to):
            fetch.file("https://raw.githubusercontent.com/mrdoob/three.js/r160/examples/models/gltf/LeePerrySmith/" + f, to)


def threads_of():
    return os.cpu_count() or 4


def expand(command):
    """Wildcards, lists in files (@FILE: names with commas between) and MAPS, without a shell."""
    out = []
    for w in command.split(" "):
        if w == "ENGINE":
            out += [engine(), "--headless", "--path", "prototype", "--script"]
        elif w == "MAPS":
            out += sorted(os.path.basename(os.path.dirname(f)) for f in glob.glob(os.path.join(CONTENT, "*/level.gltf")))
        elif w.startswith("@"):
            out.append(",".join(open(os.path.join(HERE, w[1:])).read().split()))
        elif cover != set(CHOICE) and (w == ALL or w in LATER.split(" ")):      # only the maps that were chosen; the text of the command stays, or all would count as changed
            want = {m for k in cover for m in maps_of(k)} | (set(START) if w == ALL else set())
            out += sorted(os.path.relpath(f, HERE) for f in glob.glob(os.path.join(HERE, w)) if os.path.basename(os.path.dirname(f)) in want)
            out += ["--but", START_BUT] if w == ALL and 16 not in cover else []
        elif "*" in w or "?" in w:
            out += sorted(os.path.relpath(f, HERE) for f in glob.glob(os.path.join(HERE, w)))
        else:
            out.append(w.replace("\x1f", " "))
    return out


def own(name, game, decomp, log):
    """The few things that are not a tool."""
    if name == "classes":                                   # all scripts of the original in one folder
        tree, to = os.path.join(WORK, "source"), os.path.join(WORK, "classes")
        subprocess.run([sys.executable, os.path.join(decomp, "tools/pkg-script-text.py"), os.path.join(game, "System"), "--tree", "--write", tree, "-o", os.path.join(WORK, "lists")], check=True, stdout=log, stderr=log, stdin=subprocess.DEVNULL)
        os.makedirs(to, exist_ok=True)
        for f in sorted(glob.glob(tree + "/**/*.uc", recursive=True)):
            shutil.copy(f, to)
    elif name == "heads":
        heads(log)
    elif name == "adopt":
        for f in glob.glob(os.path.join(CONTENT, "hd_new/*.png")):
            os.replace(f, os.path.join(CONTENT, "hd", os.path.basename(f)))
    elif name == "zat":
        os.replace(os.path.join(WORK, "zat.glb"), os.path.join(CONTENT, "people/zat.glb"))
    elif name == "pick4k":
        with open(os.path.join(WORK, "want4k.txt"), "w") as f:
            some = expand(LATER)
            if some:
                subprocess.run([sys.executable, "tools/pick4k.py"] + some, check=True, cwd=HERE, stdout=f, stderr=log, stdin=subprocess.DEVNULL)


def characters():
    """Pictures that people and weapons use: later steps read them, so they stay."""
    sys.path.insert(0, os.path.join(HERE, "tools"))
    from enhance import pictures
    return set().union(*[pictures(f)[2] for d in ("characters", "first") for f in glob.glob(os.path.join(CONTENT, d, "*.glb"))])


def thin(others):
    """Empties the pictures of the maps that are packed. Their time stays, or the packed ones would look older. `others` were there before enhance.py. Says how many GB that gave."""
    stay, won, hd = characters() | {os.path.splitext(n)[0][:-2] for n in others}, 0, os.path.join(CONTENT, "hd")
    for f in os.scandir(hd):
        n, end = os.path.splitext(f.name)
        if end != ".png" or n.startswith("Prologue.") or n[:-2] in stay or UNPACKED.search(n) or not f.stat().st_size or not os.path.exists(os.path.join(CONTENT, "packed", n + ".res")):
            continue
        was = f.stat()
        if os.path.getmtime(os.path.join(CONTENT, "packed", n + ".res")) < was.st_mtime:
            continue
        won += was.st_size
        open(f.path, "w").close()
        os.utime(f.path, ns=(was.st_atime_ns, was.st_mtime_ns))
    return won / 1e9


def refill(everything=False, others=()):
    """The empty files go before the pictures are made again, or the tools would think they are there; with `everything` the full ones too, but for `others`."""
    for f in os.scandir(os.path.join(CONTENT, "hd")):
        if f.name.endswith(".png") and (not f.stat().st_size or everything and f.name not in others):
            os.remove(f.path)


def corrections():
    """The lines of redo.txt, each the names of some pictures."""
    with open(REDO) as f:
        return [l.split() for l in f if l.strip() and not l.startswith("#")]


def redo(names, level, game, decomp, live):
    """Makes only these pictures of maps again, in a folder of their own: the others may be empty by now. pack then sees that they are newer."""
    own_, hd = "content/build/redo", os.path.join(CONTENT, "hd")
    shutil.rmtree(os.path.join(HERE, own_), ignore_errors=True)
    os.makedirs(os.path.join(HERE, own_))
    only, all_, commands = " --only " + ",".join(names), {s.name: s for s in steps(level, game, decomp)}, []
    for k in ("hd_levels", "hd_effects"):
        commands.append(all_[k].commands[0] + only + " --out " + own_)
    if level != "quick":
        commands.append(all_["hd_again"].commands[0].replace("content/hd_new", own_).replace("--again content/hd", "--again " + own_) + only)
    commands.append(P + " tools/relief.py " + own_)
    if level == "full":
        want = open(os.path.join(WORK, "want4k.txt")).read().lower()
        for k in ("large1", "large2", "large3"):
            some = [n for n in names if k != "large3" or n.lower() in want]
            if some:
                commands.append(re.sub(r" --only \S+", "", all_[k].commands[-1]) + " --hd %s --only %s" % (own_, ",".join(some)))
    run(Step("redo", "", 0, 0, 0, commands), game, decomp, live)
    made = [f for f in sorted(os.listdir(os.path.join(HERE, own_))) if f.endswith(".png") and f[:-6] in names]
    lacking = set(names) - {f[:-6] for f in made}
    if lacking:
        raise RuntimeError("not made: " + ", ".join(sorted(lacking)))
    for f in made:
        os.utime(os.path.join(HERE, own_, f))
        os.replace(os.path.join(HERE, own_, f), os.path.join(hd, f))
    shutil.rmtree(os.path.join(HERE, own_))


BROKE = re.compile(r"URLError|HTTPException|IncompleteRead|RemoteDisconnected|Connection\w*Error|TimeoutError|timed out|HTTP Error (?:5\d\d|429)")


def broke_off(log):
    """Whether a tool that fetches ended for the connection: the last words of its log."""
    with open(log, errors="replace") as f:
        return bool(BROKE.search(f.read()[-3000:].rsplit("\n$ ", 1)[-1]))


def run(s, game, decomp, live):
    env = dict(os.environ, TMPDIR=os.path.join(WORK, "tmp"), PYTHONUNBUFFERED="1", SG1_ROOM="%.1f" % s.got)
    with open(os.path.join(WORK, s.name + ".log"), "w") as log:
        for c in s.commands:
            if " " not in c and "/" not in c:
                own(c, game, decomp, log)
                continue
            words = expand(c)
            if "tools/larger.py" in c and not any(w.endswith((".gltf", ".glb")) for w in words):
                continue                                    # none of these maps was chosen
            for pause in fetch.WAITS + [None]:
                log.write("$ " + " ".join(words)[:400] + "\n")
                log.flush()
                if ending.is_set():
                    raise RuntimeError("stopped")
                live[s.name] = q = subprocess.Popen(words, cwd=HERE, env=env, stdout=log, stderr=log, stdin=subprocess.DEVNULL, start_new_session=True)
                try:
                    q.wait()
                except KeyboardInterrupt:
                    stop(q)
                    raise
                if not q.returncode or s.name != "free" or pause is None or not broke_off(log.name):
                    break
                ending.wait(pause)                          # what is there already is not fetched again. Here and not in fetch_free.py: with another text all that comes after it would be due
            if q.returncode and s.name in FETCHERS and broke_off(log.name):
                raise RuntimeError("the connection kept breaking. Build again when it is back; it goes on from here")
            if q.returncode:
                raise RuntimeError("%s stopped with %d" % (" ".join(c.split(" ")[:3]), q.returncode))


def measure():
    """How fast this computer is, beside the one the times were taken on: a few seconds of what the tools do most. 2.0 means twice as fast; card 0: there is none that can do it."""
    import numpy as np
    from PIL import Image
    a = np.random.default_rng(1).random((1024, 1024, 3)).astype(np.float32)
    best = 9e9
    for _ in range(3):
        t = time.monotonic()
        for _ in range(3):
            np.sort(np.cumsum(a, 0) - np.roll(a, 9, 1), axis=1)
            Image.fromarray((a * 255).astype(np.uint8)).resize((2048, 2048), Image.LANCZOS)
        best = min(best, time.monotonic() - t)
    out = {"cpu": best, "card": 0}
    tool = os.path.join(HERE, "engine/upscaler/realesrgan-ncnn-vulkan" + (".exe" if os.name == "nt" else ""))
    if os.path.exists(tool):
        os.makedirs(WORK, exist_ok=True)
        small, large, took = os.path.join(WORK, "try.png"), os.path.join(WORK, "try4.png"), []
        for side in (64, 64, 576):                          # the second tells what a start alone costs; the very first also makes the card ready
            Image.fromarray((np.linspace(0, 255, side * side * 3).reshape(side, side, 3)).astype(np.uint8)).save(small)
            if os.path.exists(large):
                os.remove(large)
            t = time.monotonic()
            try:
                subprocess.run([tool, "-i", small, "-o", large, "-n", "realesrgan-x4plus", "-t", "256", "-f", "png"], cwd=os.path.dirname(tool), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=300, stdin=subprocess.DEVNULL)
            except subprocess.TimeoutExpired:
                return out
            if not os.path.exists(large):
                return out
            took.append(time.monotonic() - t)
        out["card"] = max(took[2] - took[1], 0.05)
    return out


FETCHERS = {"free", "heads", "hear"}                        # hang on the connection: they say nothing of how fast the computer is


class Clock:
    """What is left, by the measure of this computer and by how long the steps before have really taken."""

    def __init__(self, on, by, here):
        self.on, self.by, self.speed = on, by, {k: SPEED[k] / here[k] for k in SPEED}
        self.whole = sum(s.cpu + s.card for s in on) or 1
        self.began, self.thought, self.took, self.most = {}, 600.0, 600.0, 0.0      # as if ten minutes had gone as thought: one odd step does not turn it over

    def takes(self, s):
        return s.cpu / self.speed["cpu"] + (s.card / self.speed["card"] if s.card else 0)

    def slow(self):
        return self.took / self.thought

    def begin(self, s):
        self.began[s.name] = time.monotonic()

    def end(self, s, good):
        t = time.monotonic() - self.began.pop(s.name)
        if good and s.name not in FETCHERS:
            self.thought += self.takes(s)
            self.took += t

    def rest(self, s):
        """The part of a running step that is still to do. One that takes longer than thought comes ever slower to its end."""
        x = (time.monotonic() - self.began[s.name]) / max(self.takes(s) * self.slow(), 0.1)
        return 1 - x if x < 0.8 else 0.2 * 0.5 ** ((x - 0.8) / 0.2)

    def left(self, waiting, busy, ram):
        """The share that is done, and the seconds to the end."""
        now = []
        for s in busy:
            c, r = copy.copy(s), self.rest(s)
            c.cpu, c.card = s.cpu * r, s.card * r
            now.append(c)
        self.most = max(self.most, 1 - sum(s.cpu + s.card for s in now + waiting) / self.whole)
        return round(self.most, 3), round(schedule((self.on, self.by, now + waiting), self.speed, ram) * self.slow())


def schedule(todo, speed, ram):
    """How long these steps take together, by going through them as work() does."""
    by = {"on": {s.name for s in todo[0]}, "all": todo[1]}
    left, busy, done, now = [copy.copy(s) for s in todo[2]], [], by["on"] - {s.name for s in todo[2]}, 0.0
    while left or busy:
        for s in list(left):
            if parents(s, by) <= done and fits(s, [b[1] for b in busy], ram):
                left.remove(s)
                busy.append((now + s.cpu / speed["cpu"] + (s.card / speed["card"] if s.card else 0), s))
        busy.sort(key=lambda b: b[0])
        now, s = busy.pop(0)
        done.add(s.name)
    return now


def fits(s, busy, ram):
    """Whether a step can start beside the others, and what memory it gets. At least one step always runs, on a small computer one after another."""
    left = ram - sum(b.got for b in busy)
    if busy and (left < s.least or s.card and any(b.card for b in busy) or len(busy) >= max(2, threads_of() // 6)):
        return False
    s.got = max(s.least, min(s.ram, left))
    return True


def stop(q):
    """A program and all that it started."""
    if q.poll() is None:
        if os.name == "nt":
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(q.pid)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
        else:
            os.killpg(q.pid, 15)


ending = threading.Event()


def alone_here():
    """One build at a time: whoever starts asks the one before to stop, and waits until it has. The file TURN holds whose turn it is; the window writes "stop" into it."""
    mine, file = "%d %f" % (os.getpid(), time.time()), os.path.join(WORK, "turn")

    def ours():
        with open(file + ".%d" % os.getpid(), "w") as f:
            f.write(mine)
        os.replace(file + ".%d" % os.getpid(), file)

    def listen():
        while not ending.wait(0.3):
            try:
                with open(file) as f:
                    if f.read() == mine:
                        continue
            except OSError:                                 # just being written
                continue
            _thread.interrupt_main()
            return

    ours()
    lock = open(os.path.join(WORK, "lock"), "a+")
    for k in range(120):
        try:
            if os.name == "nt":
                import msvcrt
                lock.seek(0)
                msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
            else:
                import fcntl
                fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            break
        except OSError:
            time.sleep(0.5)
    else:
        raise SystemExit("another build is still running in this folder")
    threading.Thread(target=listen, daemon=True).start()
    return lock


def said(seconds):
    m = max(1, round(seconds / 60))
    return "%d min" % m if m < 90 else "%.1f h" % (m / 60)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--game", help="the folder of the 2005 game, with Maps, System and Textures in it")
    ap.add_argument("--decomp", default=os.path.join(HERE, "decomp"))
    ap.add_argument("--level", choices=LEVELS)
    ap.add_argument("--estimate", action="store_true")
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--json", action="store_true", help="for the installer: what is said comes as one JSON object a line")
    ap.add_argument("--say", help="a file to say it into as well")
    ap.add_argument("--keep", action="store_true", help="keep the source pictures: later changes are quicker, for 4 to 18 GB")
    ap.add_argument("--missions", help="which there shall be beside the start: numbers from 3 to 21 with commas between, \"none\" or \"all\". Those that are there stay. Without it, what was asked for last")
    ap.add_argument("--until", help="stop after this step")
    os.environ["PATH"] = os.path.join(HERE, "engine") + os.pathsep + os.environ.get("PATH", "")      # the FFmpeg of the download; Windows looks for it in this program's own
    os.environ["PYTHONUTF8"] = "1"                              # for all that it starts: Windows would write another alphabet
    args = ap.parse_args()
    book = json.load(open(BOOK)) if os.path.exists(BOOK) else {"steps": {}}
    into = open(args.say, "a") if args.say else sys.stdout
    say = lambda kind, text, **more: print(json.dumps(dict(kind=kind, text=text, **more)) if args.json else text, file=into, flush=True)
    signal.signal(signal.SIGTERM, lambda *_: (_ for _ in ()).throw(KeyboardInterrupt()))
    signal.signal(signal.SIGINT, signal.default_int_handler)    # a shell that starts it in the background would have it ignored
    if os.environ.pop("SG1_BOUND", ""):                         # the setup without its window: when that is gone nobody wants the build any more (installer/src-tauri/src/tools.rs). sys.stdin would be locked at the end
        threading.Thread(target=lambda: (os.read(0, 1), _thread.interrupt_main()), daemon=True).start()      # so nothing may be started without a stdin of its own: on Windows it would wait for this one before its first line
    game = os.path.abspath(args.game or book.get("game") or ap.error("where is the 2005 game? --game FOLDER"))
    for k in ("Maps", "System", "Textures", "Sounds", "Speech"):
        if not os.path.isdir(os.path.join(game, k)):
            raise SystemExit("%s has no folder %s: is this the 2005 game?" % (game, k))
    decomp = os.path.abspath(args.decomp)
    os.makedirs(os.path.join(WORK, "tmp"), exist_ok=True)
    level = args.level or book.get("level") or "high"
    ram = max(4, room.memory()[1] - room.SPARE)
    global cover
    every = set(CHOICE)
    if args.missions is None:
        want = set(book.get("want", every))
    elif args.missions in ("all", "none"):
        want = every if args.missions == "all" else set()
    else:
        want = {int(k) for k in args.missions.split(",") if k} & every

    def there_already():
        """The missions that are finished. Before missions could be chosen, all were made."""
        return set(book.get("missions", every if "pack" in book["steps"] else ()))

    def plan(level):
        whole = lighter(steps(level, game, decomp))
        on = [s for s in whole if level in s.levels and (not s.have or os.path.exists(os.path.join(HERE, s.have)))]
        marks, by, stale = prints(on, game, decomp), {s.name: s for s in whole}, []
        for s in on:
            if book["steps"].get(s.name, {}).get("print") != marks[s.name] or parents(s, {"on": {x.name for x in on}, "all": by}) & {x.name for x in stale}:
                stale.append(s)
        if book.get("thin") and any(s.name in READERS for s in stale):
            names = {s.name for s in stale} | set(MAKERS)
            stale = [s for s in on if s.name in names]
        return on, by, stale, marks

    def wanted(level):
        """The same with the missions that were asked for. Those of `cover` have their pictures made together; what is wanted beside them comes one by one."""
        global cover
        cover = there_already() | (set(book.get("cover", every)) if "hd_levels" in book["steps"] else set())
        if any(s.name == "hd_levels" for s in plan(level)[2]):      # they are due anyway: all in one go
            cover = there_already() | want
        on, by, stale, marks = plan(level)
        for m in sorted(want - cover):
            s = extra(m, level, game, decomp)
            if on[-1].name.startswith("mission") and on[-1].name != "missions":
                s.after = [on[-1].name]                     # one after another: both would pack the same pictures
            on.append(s)
            stale.append(s)
            by[s.name], marks[s.name] = s, "of its own"
        return on, by, stale, marks

    for f in ("source/earth.png", "likeness.npz", "measures.json"):      # what the tools read there, unless there is one of this computer's own
        own_, ours = os.path.join(CONTENT, f), os.path.join(HERE, "assets", os.path.basename(f))
        if not os.path.exists(own_) and os.path.exists(ours):
            os.makedirs(os.path.dirname(own_), exist_ok=True)
            shutil.copy(ours, own_)
    if args.estimate:
        here = book["speed"] = measure()
        json.dump(book, open(BOOK, "w"), indent=1)
        cover = there_already() | (set(book.get("cover", every)) if "hd_levels" in book["steps"] else set())
        for l in LEVELS:
            on, by, stale, _ = plan(l)
            speed = {k: SPEED[k] / here[k] if here[k] else 0 for k in here}
            if not speed["card"] and any(s.card for s in stale):
                say("level", "%-6s needs a graphics card with Vulkan" % l, level=l, seconds=None, gb=GB[l], have=sorted(there_already()))
                continue
            t = schedule((on, by, stale), speed, ram) * 1.15      # steps that run beside each other slow each other down
            costs = {}
            for m in sorted(every - cover):                     # what each would add
                x = extra(m, l, game, decomp)
                gb, peak = room_for(l, m)
                costs[m] = dict(seconds=round((x.cpu / speed["cpu"] + (x.card / speed["card"] if x.card else 0)) * 1.15 * SHARED), gb=round(gb, 2), peak=round(peak, 2))
            gb, peak = room_of(l, cover)
            say("level", "%-6s about %s, %d GB (%d GB while it is made)%s" % (l, said(t), gb, peak, "; each mission more: " + ", ".join("%d %s" % (m, said(c["seconds"])) for m, c in costs.items()) if costs else ""),
                level=l, seconds=round(t), gb=round(gb), peak=round(peak), missions=costs, have=sorted(there_already()))
        say("speed", "measured: processor %.2f s, card %.2f s" % (here["cpu"], here["card"]), **here)
        return
    on, by, stale, marks = wanted(level)
    if args.list:
        for s in on:
            say("step", "%-13s %s" % (s.name, "to do" if s in stale else "done"), name=s.name, title=s.title, todo=s in stale)
        return
    for d in ("hd", "hd_new", "people", "source"):
        os.makedirs(os.path.join(CONTENT, d), exist_ok=True)
    lock = alone_here()                                        # noqa: held until the end
    if os.path.exists(BOOK):
        book.update({k: v for k, v in json.load(open(BOOK)).items() if k in ("steps", "missions", "cover")})      # the one before may have finished something meanwhile
        on, by, stale, marks = wanted(level)
    book.update(game=game, level=level, want=sorted(want), missions=sorted(there_already()), cover=sorted(cover))

    def note():
        json.dump(book, open(BOOK + ".part", "w"), indent=1)
        os.replace(BOOK + ".part", BOOK)

    there = sum(f.stat().st_size for d, _, names in os.walk(CONTENT) for f in [Path(d, n) for n in names] if f.exists()) / 1e9
    need, free = room_of(level, cover | want)[1] - there, shutil.disk_usage(CONTENT).free / 1e9
    if stale and free < need + 2:
        say("space", "%d GB more have to be free on this disk: %d GB are" % (need + 2, free), need=round(need + 2), free=round(free))
        raise SystemExit(2)
    if book.get("thin") and any(s.name in READERS for s in stale):
        refill()
        for k in MAKERS:
            book["steps"].pop(k, None)
        book["thin"] = False
    fixes, begun_before = corrections(), "hd_levels" in book["steps"]
    if book.get("number", NUMBER) != NUMBER and begun_before:      # most pictures are made another way now
        refill(True, set(book.get("others", [])))
        for k in MAKERS:
            book["steps"].pop(k, None)
        on, by, stale, marks = wanted(level)
        book["cover"] = sorted(cover)
        begun_before = False
    book["number"] = NUMBER
    names = sorted({n for l in fixes[book.get("redo", len(fixes)):] for n in l if os.path.exists(os.path.join(CONTENT, "hd", n + "_c.png"))}) if begun_before else []
    if names:
        say("begin", "%d corrected textures" % len(names), name="redo", share=0.0, left=20 + 4 * len(names))
        if any(s.name == "hd_levels" for s in stale):          # it runs anyway, and makes what is not there
            for f in [os.path.join(CONTENT, "hd", n + e) for n in names for e in ("_c.png", "_n.png", "_h.png")]:
                if os.path.exists(f):
                    os.remove(f)
        else:
            redo(names, level, game, decomp, {})
            pack = [s for s in on if s.name == "pack" and s not in stale]
            stale += pack
    book["redo"] = len(fixes)
    for s in stale:                                         # all that is due, now: stopped after the clothes, the heads would count as done the next time
        book["steps"].pop(s.name, None)
    note()
    look = {"on": {s.name for s in on}, "all": by}
    left, busy, done, failed, live = list(stale), {}, look["on"] - {s.name for s in stale}, [], {}
    turn, begun, here = threading.Condition(), time.monotonic(), {k: v or 1.0 for k, v in (book.get("speed") or SPEED).items()}
    clock = Clock(on, by, here)

    def progress(kind, s):
        """What is going on, the share that is done and what is left. For a bar that moves meanwhile: the share when all that runs is done, and how long this step takes."""
        share, seconds = clock.left(left, list(busy.values()), ram)
        say(kind, s.title, name=s.name, share=share, then=round(max(share, 1 - sum(x.cpu + x.card for x in left) / clock.whole), 3), takes=round(clock.takes(s) * clock.slow()), left=seconds)

    def one(s):
        t = time.monotonic()
        try:
            run(s, game, decomp, live)
            wrong = None
            stopped.discard(s.name)                         # it was over before that
        except Exception as e:                              # the others finish what they are at
            wrong = str(e)
        with turn:
            busy.pop(s.name)
            live.pop(s.name, None)
            clock.end(s, not wrong)
            if wrong and ending.is_set():
                return turn.notify()
            if wrong and s.name in stopped and alone.count(s.name) < 2:
                stopped.discard(s.name)
                alone.append(s.name)
                left.insert(0, s)
                say("again", "Memory ran short: %s comes again, by itself" % s.title, name=s.name)
            elif wrong:
                if s.name in stopped:
                    wrong = "there is too little free memory for it. Close other programs and build again; it goes on from here"
                failed.append(s.name)
                say("failed", "%s failed: %s (content/build/%s.log)" % (s.title, wrong, s.name), name=s.name)
            else:
                done.add(s.name)
                if s.name == "talks":
                    book["others"] = sorted(n for n in os.listdir(os.path.join(CONTENT, "hd")) if n.endswith(".png"))
                if s.name == "pack":
                    book["missions"] = sorted(there_already() | cover)
                if s.name.startswith("mission") and s.name != "missions":
                    book["missions"], book["cover"] = (sorted(set(book[k]) | {int(s.name[7:])}) for k in ("missions", "cover"))
                    cover.add(int(s.name[7:]))
                book["steps"][s.name] = {"print": marks[s.name], "seconds": round(time.monotonic() - t), "gb": round(most.get(s.name, 0), 1)}
                note()
                say("done", "%d of %d: %s, %s" % (len(done), len(on), s.title, said(time.monotonic() - t)), name=s.name, done=len(done), of=len(on))
            turn.notify()

    stopped, alone, most, over = set(), [], {}, threading.Event()

    def watch():
        """Other programs want memory too, and a step may take more than the table says: before the computer has none left, the youngest step gives way."""
        k = 0
        while not over.wait(0.25):
            if room.memory()[1] < LOW:
                with turn:
                    some = [n for n in busy if n in live and n not in stopped]
                    if some:
                        stopped.add(some[-1])
                        stop(live[some[-1]])
                over.wait(3)                                # it takes a moment until the memory is back
            k += 1
            if k % 8 == 0:
                for n, q in list(live.items()):
                    most[n] = max(most.get(n, 0), room.used(q.pid))

    threading.Thread(target=watch, daemon=True).start()
    waits, told = 0, time.monotonic()
    on_ = bool(os.environ.get("SG1_GO_ON"))                    # for tests: one step that fails does not stop those that can do without it

    def lost(s):
        up = parents(s, look) - done
        return bool(up & set(failed)) or any(lost(q) for q in left if q.name in up)

    try:
        with turn:
            while busy or left and (not failed or on_ and any(not lost(s) for s in left)):
                ram = room.memory()[1] - room.SPARE + sum(room.used(q.pid) for q in list(live.values()))      # as it is now: somebody may play meanwhile
                for s in list(left):
                    if s.name in alone and busy or any(n in alone for n in busy):
                        continue
                    if (not failed or on_) and parents(s, look) <= done and fits(s, list(busy.values()), ram):
                        if not busy and s.least > ram + room.SPARE - LOW:
                            waits += 1
                            if waits % 60 == 1:
                                say("wait", "%s needs %.0f GB of free memory, %.0f are: please close other programs" % (s.title, s.least + LOW, ram + room.SPARE), name=s.name)
                            continue
                        left.remove(s)
                        busy[s.name] = s
                        book["steps"].pop(s.name, None)     # half done is not done
                        note()
                        clock.begin(s)
                        progress("begin", s)
                        told = time.monotonic()
                        threading.Thread(target=one, args=(s,), daemon=True).start()
                turn.wait(1)
                if args.json and busy and not failed and time.monotonic() - told > 5:
                    told = time.monotonic()
                    progress("left", list(busy.values())[-1])
                if args.until in done:
                    left = []
    except KeyboardInterrupt:
        ending.set()
        for q in list(live.values()):
            stop(q)
        for q in list(live.values()):
            q.wait()
        raise SystemExit("stopped; the same command goes on from here")
    over.set()
    if failed:
        raise SystemExit(1)
    if not args.keep and not args.until and not left:
        won = thin(book.get("others", []))
        book["thin"] = book.get("thin", False) or won > 0
        note()
        if won:
            say("thin", "source pictures of the maps removed: %.1f GB" % won)
    if args.until:
        say("until", "stopped after " + args.until)
        return
    try:
        with open(os.path.join(HERE, "VERSION")) as f:       # an installed copy: the game then knows that this version is built (setup.gd)
            book["version"] = f.read().strip()
    except OSError:
        pass
    json.dump(book, open(BOOK, "w"), indent=1)
    say("finished", "finished: %s, %s" % (level, said(time.monotonic() - begun)), level=level)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        sys.exit("stopped; the same command goes on from here")
    finally:
        ending.set()
