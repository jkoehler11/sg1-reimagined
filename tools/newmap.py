#!/usr/bin/env python3
"""The map for mission 5, which the original announces but has none for: content/M05A; and the shapes and the script that the other new maps are made with.

    .venv/bin/python tools/newmap.py --decomp REPO --dump GAME_DIR [--out content] [MAP ...]

Only the single pieces of the ship are on the disc. Rooms, fights and objectives are a design of our own: plain walls and floors that one
walks on, and the disc's pieces set in front of them. The controls look out on a world, and the broken frames of the corridors on the stars (tools/shipyard.py). Run tools/shipskin.py after it, which draws the surfaces, and then this once more
for the small pictures. Places here are metres as in Godot; actors.json gets the original's centimetres with Z up.
"""
import argparse
import array
import json
import math
import os

GLOW = {"M01_glass_ON_S": "M01_lite_on", "M01_neutrino_lights_M": "M01_lite_neutrino", "M01_console_light_FX": "M01_lite_console", "M01_console_light_FX_S": "M01_lite_console"}
SHIP = sorted({GLOW.get(n, n) for n in """M01_asgard_glass_DS1 M01_asgard_glass_DS2 M01_asgard_glass_DS2double M01_asgard_glass_DS3 M01_asgard_glass_DS6 M01_asgard_wall_SS
 M01_bridge_DAM_SS M01_bridge_pipes_DAM_S M01_cables M01_cables_B_SS M01_cables_SS M01_cables_mess_S M01_console_03_S M01_console_S M01_console_light_FX M01_console_light_FX_S
 M01_console_long_S M01_corridor_frame_A_S M01_corridor_frame_B_S M01_corridor_frame_C_S M01_corridor_frame_C_trim_01_S M01_corridor_frame_D M01_door_01_S M01_forcefield_SS
 M01_glass_A_S2 M01_glass_ON_S M01_neutrino_generator_SS M01_neutrino_lights_M M01_rockwall_01 M01_switch_S M01_table_S M01_thors_bed_S M01_throne_S M01_tube_SS M01_tube_big_B_SS
 M01_tube_big_DAM_S M01_tube_big_SS M01_tube_blue M01_tube_dark M01_tube_ducts_S M01_tube_ducts_SS M01_tube_ducts_plate M01_tube_ducts_plate_S M01_tube_ducts_plate_blank
 M01_tube_ducts_plate_t_S M01_tube_end_DAM M01_tube_end_SS M01_vents_SS M01_wall_clad M01_wall_clad_B M01_wall_clad_B_SS M01_wall_clad_SS M01_wall_cladding M01_wall_cladding_S
 M01_wall_cladding_dark M01_wall_cladding_dark_S M01_wall_groves_SS M01_wall_plates M01_wall_plates_SS M01_wall_ribs_SS M01_wall_silver_SS M01_deck""".split()})
TILE = 5.12


def turned(x, y, z):
    """The quaternion that lays a piece's own three directions on these."""
    m = [[x[i], y[i], z[i]] for i in range(3)]
    t = m[0][0] + m[1][1] + m[2][2]
    if t > 0:
        s = 2 * math.sqrt(t + 1)
        q = [(m[2][1] - m[1][2]) / s, (m[0][2] - m[2][0]) / s, (m[1][0] - m[0][1]) / s, s / 4]
    else:
        i = max(range(3), key=lambda k: m[k][k])
        j, k = (i + 1) % 3, (i + 2) % 3
        s = 2 * math.sqrt(1 + m[i][i] - m[j][j] - m[k][k])
        q = [0.0] * 4
        q[i], q[j], q[k], q[3] = s / 4, (m[j][i] + m[i][j]) / s, (m[k][i] + m[i][k]) / s, (m[k][j] - m[j][k]) / s
    return q


class Map:
    def __init__(self, X, game, folder, kit):
        self.scene, self.actors, self.count = X.Scene(game, folder), [], {}
        self.kit, self.folder, self.made = game.package(game.places[kit.lower()][0]), folder, {}
        self.more = {"terrain": [], "blocks": [], "sky": [], "effects": {}, "hidden": []}

    # ---- shapes
    def stuff(self, name):
        for i, m in enumerate(self.scene.materials):
            if m["name"] == "M01Tex." + name:
                return i
        self.scene.materials.append({"name": "M01Tex." + name, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.6}})
        return len(self.scene.materials) - 1

    def disc_stuff(self, package, name):
        """A material with a picture from the disc."""
        full = package + "." + name
        for i, m in enumerate(self.scene.materials):
            if m["name"] == full + " wall":
                return i
        pkg = self.scene.game.package(self.scene.game.places[package.lower()][0])
        e = next(e for k, e in pkg.by_path.items() if k[0] == "texture" and k[1].split(".")[-1] == name.lower())
        self.scene.materials.append({"name": full + " wall", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.9, "baseColorTexture": {"index": self.scene.image(pkg, e)[0]}}})
        return len(self.scene.materials) - 1

    def face(self, name, stuff, corner, u, v, inward):
        """A flat piece from a corner along two edges, seen from the side that `inward` points to."""
        cross = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
        points = [[corner[k] + a * u[k] + b * v[k] for k in range(3)] for a, b in ((0, 0), (1, 0), (1, 1), (0, 1))]
        long_, tall = math.dist((0, 0, 0), u) / TILE, math.dist((0, 0, 0), v) / TILE
        order = [0, 1, 2, 0, 2, 3] if sum(a * b for a, b in zip(cross, inward)) > 0 else [0, 2, 1, 0, 3, 2]
        streams = {"POSITION": array.array("f", sum(points, [])), "NORMAL": array.array("f", list(map(float, inward)) * 4),
                   "TEXCOORD_0": array.array("f", [0, tall, long_, tall, long_, 0, 0, 0])}
        self.scene.meshes.append({"name": name, "primitives": [self.scene.primitive(streams, array.array("H", order), self.disc_stuff(*stuff) if isinstance(stuff, tuple) else self.stuff(stuff))]})
        self.scene.nodes.append({"name": name, "mesh": len(self.scene.meshes) - 1})

    def wall(self, name, stuff, a, b, low, high, inward, hole=None):
        """An upright wall between two places on the ground; the hole is (from, to, height) along it."""
        long_ = math.dist(a, b)
        along = [(b[0] - a[0]) / long_, (b[1] - a[1]) / long_]
        parts = [(0, long_, low, high)] if not hole else [(0, hole[0], low, high), (hole[1], long_, low, high), (hole[0], hole[1], low + hole[2], high)]
        for i, (f, t, l, h) in enumerate(parts):
            if t - f > 0.01 and h - l > 0.01:
                self.face("%s_%d" % (name, i), stuff, (a[0] + along[0] * f, l, a[1] + along[1] * f), (along[0] * (t - f), 0, along[1] * (t - f)), (0, h - l, 0), (inward[0], 0, inward[1]))

    def room(self, name, x, z, high, doors, pit=None, stuff="M01_wall_plates_SS", deck="M01_deck", top="M01_wall_cladding_dark_S"):
        """Four walls, floor and ceiling. Doors: side n, s, w or e to (middle, half its width, height)."""
        sides = {"n": ((x[0], z[0]), (x[1], z[0]), (0, 1)), "s": ((x[0], z[1]), (x[1], z[1]), (0, -1)), "w": ((x[0], z[0]), (x[0], z[1]), (1, 0)), "e": ((x[1], z[0]), (x[1], z[1]), (-1, 0))}
        for s, (a, b, inward) in sides.items():
            d = doors.get(s)
            from_ = a[0] if s in "ns" else a[1]
            self.wall("%s_%s" % (name, s), stuff, a, b, 0, high, inward, d and (d[0] - d[1] - from_, d[0] + d[1] - from_, d[2]))
        self.face(name + "_top", top, (x[0], high, z[0]), (x[1] - x[0], 0, 0), (0, 0, z[1] - z[0]), (0, -1, 0))
        rects = [(x, z)] if not pit else [(x, (z[0], pit[1][0])), (x, (pit[1][1], z[1])), ((x[0], pit[0][0]), pit[1]), ((pit[0][1], x[1]), pit[1])]
        for i, (p, q) in enumerate(rects):
            self.face("%s_deck_%d" % (name, i), deck, (p[0], 0, q[0]), (p[1] - p[0], 0, 0), (0, 0, q[1] - q[0]), (0, 1, 0))
        if pit:
            (l, r), (n, s), deep = pit
            for i, (a, b, inward) in enumerate((((l, n), (r, n), (0, 1)), ((l, s), (r, s), (0, -1)), ((l, n), (l, s), (1, 0)), ((r, n), (r, s), (-1, 0)))):
                self.wall("%s_shaft_%d" % (name, i), "M01_wall_ribs_SS", a, b, deep, 0, inward)
                self.block(a, b, 1.3)                              # nobody steps over the edge
            self.face(name + "_below", "M01_wall_cladding_dark_S", (l, deep, n), (r - l, 0, 0), (0, 0, s - n), (0, 1, 0))

    def block(self, a, b, high):
        self.more["blocks"].append([a[0], 0, a[1], b[0], 0, b[1], b[0], high, b[1], a[0], 0, a[1], b[0], high, b[1], a[0], high, a[1]])

    def piece(self, name, at, turn=0.0, size=(1, 1, 1), firm=False, cls="StaticMeshActor", **more):
        """One of the disc's pieces, turned by degrees. Firm ones stop people and shots."""
        if name not in self.made:
            e = self.kit.by_path.get(("staticmesh", ("M01_" + name).lower())) or self.kit.by_path[("staticmesh", name.lower())]
            self.made[name] = self.scene.mesh(self.kit, e)
        half = math.radians(turn) / 2
        self.scene.nodes.append({"name": self.actor(cls, at=at, bCollideActors=firm, StaticMesh="StaticMesh'kit.%s'" % name, **more).split("'")[1], "mesh": self.made[name],
                                 "translation": list(map(float, at)), "rotation": [0.0, math.sin(half), 0.0, math.cos(half)], "scale": list(map(float, size))})

    def both(self, name, at, turn=0.0, **more):
        """A half piece and its mirror image."""
        self.piece(name, at, turn, **more)
        self.piece(name, at, turn, (-1, 1, 1), **more)

    # ---- the script
    def actor(self, cls, at=None, yaw=None, **p):
        n = self.count[cls] = self.count.get(cls, -1) + 1
        name = "%s%d" % (cls, n)
        if at is not None:
            p["Location"] = [round(at[0] * 100, 2), round(at[2] * 100, 2), round(at[1] * 100, 2)]
        if yaw is not None:                                        # degrees; 0 looks along x, 90 along z
            p["Rotation"] = [0, round(yaw * 65536 / 360), 0]
        p.setdefault("Tag", cls)
        self.actors.append({"name": name, "class": cls, "properties": p})
        return "%s'%s'" % (cls, name)

    def act(self, what, **p):
        return self.actor("ACTION_" + what, **p)

    def script(self, tag, actions, at=(0, 0, 0)):
        return self.actor("ScriptedTrigger", at=at, Tag=tag, Actions=actions)

    def zone(self, event, at, wide, tall=2.0):
        self.actor("Trigger", at=at, Event=event, bTriggerOnceOnly=True, CollisionRadius=wide * 100, CollisionHeight=tall * 100)

    def swarm(self, tag, at, count, yaw=90, dead="", cls="Replicator"):
        squad = self.actor("SQUAD_" + cls, DeathEvent=dead, Members=[self.actor("Roster_" + cls) for _ in range(count)])
        self.actor("IntelligentSpawner", at=at, yaw=yaw, Tag=tag, Squad=squad, bSpawnOnceOnly=True)

    def lamp(self, at, bright=150, radius=48, hue=28, pale=190):
        self.actor("Light", at=at, LightBrightness=bright, LightRadius=radius, LightHue=hue, LightSaturation=pale)

    def music(self, folder, number, bars):
        def bar(kind, i, state, next_, start=False):
            return [{"name": k, "value": v} for k, v in (("SegmentName", "%s_%02d_%s" % (number, i, kind)), ("State", state), ("TypeStart", start), ("TypeEnd", False), ("TypeLoop", False),
                    ("Transition", [[{"name": "Filename", "value": "%s_%02d_%s" % (number, i % bars + 1, k)}] for k in next_]))]
        list_ = [bar(k, i, s, n, k in ("n", "nc") and i == 1) for k, s, n in (("n", 1, ("n", "nc")), ("c", 3, ("c", "cn")), ("nc", 1, ("c",)), ("cn", 3, ("n",))) for i in range(1, bars + 1)]
        self.actor("IMusicActor", at=(0, 0, 0), Tag="IMusicActorA", myDirectory=folder, segments=list_)

    def write(self, name, out):
        from PIL import Image
        os.makedirs(os.path.join(self.folder, "textures"), exist_ok=True)
        number = {}
        for m in self.scene.materials:
            if not m["name"].startswith("M01Tex."):
                continue
            short = m["name"].split(".", 1)[1]
            picture = "M01Tex.utx." + GLOW.get(short, short)
            if picture not in number:
                number[picture] = len(self.scene.images)
                self.scene.images.append({"name": picture, "uri": "textures/%s.png" % picture})
                large = os.path.join(out, "hd", picture + "_c.png")
                small = Image.open(large).resize((64, 64)) if os.path.exists(large) else Image.new("RGB", (4, 4), (120, 130, 140))
                small.save(os.path.join(self.folder, "textures", picture + ".png"))
            m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": number[picture]}
            if "glass" in picture or "forcefield" in picture:
                m["alphaMode"], m["doubleSided"] = "BLEND", True
        self.scene.write(name)
        for file, what in (("actors.json", {"map": name, "actors": self.actors}), ("more.json", self.more), ("volumes.json", [])):
            with open(os.path.join(self.folder, file + ".new"), "w", encoding="utf-8") as fh:
                json.dump(what, fh, indent=1)
            os.replace(os.path.join(self.folder, file + ".new"), os.path.join(self.folder, file))
        print("%s: %d pieces, %d actors, %d surfaces" % (name, len(self.scene.nodes), len(self.actors), len(number)))


def furnish(m, x, z, high, hue, pale, pillars=True):
    """Upright ribs along the walls, a strip of light between two of them, and warm lamps low down with cool ones above."""
    beams(m, x, z, high)
    n = int((z[1] - z[0]) // 5.12)
    for i in range(n + 1):
        at = z[0] + (z[1] - z[0]) * i / n
        for side in (-1, 1):
            edge = x[1] if side > 0 else x[0]
            a, b = (edge - side * 0.5, at - 0.3), (edge - side * 0.5, at + 0.3)
            if 0 < i < n and pillars:
                m.wall("Rib%d_%d" % (len(m.scene.nodes), i), "M01_wall_ribs_SS", a, b, 0, high, (-side, 0))
                for z_, facing in ((at - 0.3, -1), (at + 0.3, 1)):
                    m.wall("RibSide%d" % len(m.scene.nodes), "M01_tube_dark", (edge, z_), (edge - side * 0.5, z_), 0, high, (0, facing))
            if i < n:
                mid = at + (z[1] - z[0]) / n / 2
                m.wall("Strip%d" % len(m.scene.nodes), "M01_lite_on", (edge - side * 0.04, mid - 0.12), (edge - side * 0.04, mid + 0.12), 0.6, min(high - 1, 5.0), (-side, 0))
                if i % 2 == 0:
                    m.lamp((edge - side * 1.4, 2.2, mid), 110, 34, hue, pale)


def beams(m, x, z, high):
    """Under the ceiling, across the room, with a line of light on the lower side of each."""
    n = int((z[1] - z[0]) // 5.12)
    for i in range(1, n):
        at = z[0] + (z[1] - z[0]) * i / n
        for side in (-1, 1):
            m.face("Beam%d" % len(m.scene.nodes), "M01_wall_plates_SS", (x[0], high - 0.8, at + side * 0.3), (x[1] - x[0], 0, 0), (0, 0.8, 0), (0, 0, side))
        m.face("BeamLow%d" % len(m.scene.nodes), "M01_tube_dark", (x[0], high - 0.8, at - 0.3), (x[1] - x[0], 0, 0), (0, 0, 0.6), (0, -1, 0))
        m.face("BeamLight%d" % len(m.scene.nodes), "M01_lite_on", (x[0], high - 0.81, at - 0.06), (x[1] - x[0], 0, 0), (0, 0, 0.12), (0, -1, 0))


def trim(m, x, z, high, view=False):
    """What makes a hall Asgard: warm light along the floor and slanted shoulders under the ceiling. With `view` the north wall is a window."""
    lean = min(3.0, high * 0.2)
    sides = [((x[0], z[0]), (x[0], z[1]), (1, 0)), ((x[1], z[0]), (x[1], z[1]), (-1, 0)), ((x[0], z[1]), (x[1], z[1]), (0, -1)), ((x[0], z[0]), (x[1], z[0]), (0, 1))]
    for i, (a, b, n) in enumerate(sides[:3] if view else sides):
        in_ = lambda p, d: (p[0] + n[0] * d, p[1] + n[1] * d)      # noqa: E731, B023
        name = "Trim%d" % len(m.scene.nodes)
        half = (x[1] - x[0]) / 2
        door = (half - 3.9, half + 3.9, 1.0) if n[1] else None      # the light stops where one walks through
        m.wall(name + "Foot", "M03_lite_amber", in_(a, 0.05), in_(b, 0.05), 0.06, 0.2, n, door)
        if n[0]:
            m.face(name + "Lean", "M01_wall_ribs_SS", (a[0], high - lean, a[1]), (0, 0, b[1] - a[1]), (n[0] * lean, lean, 0), (n[0], -1, 0))
    if view:
        m.wall("View", "M03_glass_S", (x[0] + 2, z[0]), (x[1] - 2, z[0]), 0, 5.5, (0, 1))
        m.block((x[0] + 2, z[0]), (x[1] - 2, z[0]), 5.5)


def base(m):
    """Mission 5, Reetou Infiltration: four rooms of the base in a row, and what hides in them."""
    concrete, floor, metal = ("M05Tex", "M05_concrete_base_02"), ("M05Tex", "M05_concrete_base_01"), ("M05Tex", "M05_metal_base_02")
    door = (0, 2.45, 4.4)
    look = {"stuff": concrete, "deck": floor, "top": metal}
    lamp = lambda x, y, z, b=110, r=44, hue=30, pale=205: m.lamp((x, y, z), b, r, hue, pale)          # noqa: E731

    def way(z, count):
        for i in range(count):
            m.piece("M05_corridor_square_straight", (0, 0, z - 5.12 - i * 10.24), firm=True)
            lamp(0, 3.6, z - 5.12 - i * 10.24, 70, 30)
        return z - count * 10.24

    def gate(z, tag):
        m.piece("M05_corridor_square_plug", (0, 0, z), firm=True)
        m.piece("M05_door_02", (0, 0, z), size=(1.45, 1, 1), cls="Mover", firm=True, Tag=tag, MoveTime=1.2, **{"KeyPos[1]": [0, 0, 430]})

    # where they meet
    m.room("Stores", (-7.68, 7.68), (-7.68, 7.68), 5.12, {"n": door}, **look)
    for i, (x, z) in enumerate(((0, 4), (-1.6, 5.5), (1.6, 5.5), (0, 6.6))):
        m.actor("PlayerStart", at=(x, 0.9, z), yaw=-90, RosterNumber=i)
    for x, z, t in ((-6.2, -3, 90), (6.2, 1, -90)):
        m.piece("M17_warehouse_crateset_01", (x, 0, z), t, firm=True)
    lamp(0, 4.4, 0, 130)
    z = way(-7.68, 2)
    # the storage hall, a maze of crates with few lamps
    hall = z - 15.36
    m.room("Storage", (-15.36, 15.36), (z - 30.72, z), 7.68, {"n": door, "s": door}, **look)
    for x, dz, t in ((-6, 9, 0), (6.5, 7, 90), (-11, 2, 90), (0, 1, 0), (9.5, -2, 0), (-5, -7, 90), (5, -9, 0), (12.5, 11, 90)):
        m.piece("M17_warehouse_crateset_01", (x, 0, hall + dz), t, firm=True)
    for x, dz in ((-12.5, 12), (12, -11), (-12, -12), (2, 6)):
        m.piece("M17_warehouse_crate_08", (x, 0, hall + dz), 15 * x, firm=True)
    for x, dz in ((-13, 6), (13, -6), (0, -13)):
        m.piece("M05_light_01", (x, 0, hall + dz), firm=True)
        lamp(x * 0.95, 3.2, hall + dz * 0.95, 95, 34)
    z = way(z - 30.72, 2)
    gate(z + 20.48, "Door1")
    # the laboratory
    lab = z - 10.24
    m.room("Lab", (-10.24, 10.24), (z - 20.48, z), 5.12, {"n": door, "s": door}, **look)
    for x, dz in ((-6, 5), (6, 5), (-6, -1), (6, -1), (-6, -7), (6, -7)):
        m.piece("M05_steel_table", (x, 0, lab + dz), firm=True)
    for i in range(6):
        m.piece("M05_barracks_locker", (-9.9, 0, lab - 5 + i * 0.7), 90, firm=True)
    lamp(-6, 4.2, lab + 4, 90, 36, 140, 190)
    lamp(6, 4.2, lab - 5, 90, 36, 140, 190)
    z = way(z - 20.48, 1)
    gate(z + 10.24, "Door2")
    # where the power comes in
    power = z - 12.8
    m.room("PowerRoom", (-12.8, 12.8), (z - 25.6, z), 7.68, {"s": door}, **look)
    for x, dz in ((-6, 4), (6, 4), (-6, -5), (6, -5)):
        m.piece("M17_warehouse_crate_08", (x, 0, power + dz), firm=True)
    lamp(0, 6, power, 120, 50, 0, 90)
    # what happens
    use = lambda tag, event, at: m.actor("SGUseTrigger", at=at, Tag=tag, Event=event, bTriggerOnceOnly=True, bInitiallyActive=False, bWaitsForEvent=True, CollisionRadius=160, CollisionHeight=100)      # noqa: E731
    m.swarm("InHall", (-9, 0.3, hall - 3), 2, dead="HallPart", cls="Reetou")
    m.swarm("InHall", (9, 0.3, hall - 6), 1, dead="HallPart", cls="Reetou")
    m.actor("Counter", at=(0, 0, 0), Tag="HallPart", Event="HallClear", NumToCount=2)
    m.swarm("InLab", (0, 0.3, lab - 7), 2, dead="LabClear", cls="Reetou")
    m.swarm("InPower", (-9, 0.3, power - 8), 2, dead="PowerPart", cls="Reetou")
    m.swarm("InPower", (9, 0.3, power - 8), 2, dead="PowerPart", cls="Reetou")
    m.actor("Counter", at=(0, 0, 0), Tag="PowerPart", Event="PowerClear", NumToCount=2)
    m.zone("InHall", (0, 1, hall + 13), 4)
    m.zone("InLab", (0, 1, lab + 8), 3)
    m.zone("InPower", (0, 1, power + 10), 3)
    m.piece("M05_steel_table", (0, 0, power - 11), firm=True)
    goals = [("MO_Hall", "Clear the storage hall: only the torch shows them", (0, 1, hall), True), ("MO_Lab", "Clear the laboratory", (0, 1, lab), False),
             ("MO_Last", "Find the last of them in the power room", (0, 1, power), False), ("MO_Report", "Report from the desk in the power room", (0, 1, power - 9.8), False)]
    for tag, words, at, on in goals:
        m.actor("MissionObjective", at=at, Tag=tag, ObjectiveName=words, bIsActive=on)
    use("Desk", "Reported", (0, 1, power - 10.2))
    fire, wait = (lambda e: m.act("TriggerEvent", Event=e)), (lambda e: m.act("WaitForEvent", ExternalEvent=e))
    m.music("M05", "05", 27)
    calm, tense = m.act("SetIMusic", SetActor=True, iMusicActorTag="IMusicActorA", SetState=True, NewState=1), m.act("SetIMusicState", NewState=3)
    m.script("Story", [calm, wait("InHall"), tense, wait("HallClear"), m.act("SetIMusicState", NewState=1), fire("MO_Hall"), fire("Door1"), fire("MO_Lab"), wait("LabClear"), fire("MO_Lab"), fire("Door2"), fire("MO_Last"),
                       wait("PowerClear"), fire("MO_Last"), fire("MO_Report"), fire("Desk"), wait("Reported"), fire("MO_Report"), m.act("ChangeLevel", URL="")])


MAPS = {"M05A": ("M05Meshes", base)}                             # mission 1 is in tools/thors_ship.py, made by tools/newmissions.py


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("maps", nargs="*", help="default: all")
    ap.add_argument("--decomp", required=True)
    ap.add_argument("--dump", required=True)
    ap.add_argument("--out", default="content")
    args = ap.parse_args()
    import export_level as X
    game = X.Game(args.decomp, args.dump)
    for name in args.maps or MAPS:
        kit, plan = MAPS[name]
        m = Map(X, game, os.path.join(args.out, name), kit)
        plan(m)
        m.write(name, args.out)


if __name__ == "__main__":
    main()
