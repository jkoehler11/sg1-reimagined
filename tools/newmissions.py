#!/usr/bin/env python3
"""Maps for missions 1, 3, 6, 8, 9 and 11, of which the disc has no map at all: content/M01A, M03A, M06A, M08A, M09A and M11A. Mission 1 is in tools/thors_ship.py,
mission 3 in tools/silent_ship.py.

    .venv/bin/python tools/newmissions.py --decomp REPO --dump GAME_DIR [--out content] [MAP ...]

They are set in the world of the show, but their stories, rooms, fights and words are a design of our own. What stands in them is from the
disc: the Asgard pieces, those of the base, a city that no map of the game uses (M08Meshes), the desert camp, and the Goa'uld ship.
tools/newmap.py has the shapes and the script; tools/kit_list.py says what pieces there are. Places are metres as in Godot, north is -z.
"""
import argparse
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import silent_ship
import thors_ship
from newmap import Map


class Plan(Map):
    def piece(self, name, at, turn=0.0, size=(1, 1, 1), firm=False, cls="StaticMeshActor", **more):
        """PACKAGE:piece takes it from another package than the mission's own."""
        package, _, short = name.rpartition(":")
        kit = self.kit
        if package:
            self.kit = self.scene.game.package(self.scene.game.places[package.lower()][0])
        if short not in self.made:                                     # some lie in groups of their package
            e = next(e for k, e in self.kit.by_path.items() if k[0] == "staticmesh" and k[1].split(".")[-1] == short.lower())
            self.made[short] = self.scene.mesh(self.kit, e)
        try:
            super().piece(short, at, turn, size, firm, cls, **more)
        finally:
            self.kit = kit

    def yard(self, name, x, z, high, doors, stuff, deck):
        """A place under the open sky: walls and ground without a ceiling."""
        meshes, nodes = len(self.scene.meshes), len(self.scene.nodes)
        self.room(name, x, z, high, doors, stuff=stuff, deck=deck, top=stuff)
        top = next(i for i in range(nodes, len(self.scene.nodes)) if self.scene.nodes[i]["name"] == name + "_top")
        assert self.scene.nodes[top]["mesh"] >= meshes
        self.scene.nodes[top]["scale"] = [0.0001, 0.0001, 0.0001]       # its mesh stays, so that the others keep their numbers
        self.scene.nodes[top]["translation"] = [0, -300, 0]
        for a, b in (((x[0], z[0]), (x[1], z[0])), ((x[0], z[1]), (x[1], z[1])), ((x[0], z[0]), (x[0], z[1])), ((x[1], z[0]), (x[1], z[1]))):
            side = "n" if a[1] == b[1] == z[0] else "s" if a[1] == b[1] else "w" if a[0] == x[0] else "e"
            if side not in doors:
                self.block(a, b, high + 12)                                # nobody climbs out over what stands at the wall

    def sky(self, name, sun, hue, pale, fog, near, far, low=0):
        """The dome stands far below; the game draws it round the eye. The sun is (pitch, yaw) in degrees."""
        at = (0, -600, 0)
        self.piece(name, (0, at[1] - low, 0))
        self.more["sky"].append(self.scene.nodes[-1]["name"])
        self.more["eye"] = list(at)
        self.actor("Sunlight", at=(0, 80, 0), LightHue=hue, LightSaturation=pale, LightBrightness=90.0, Rotation=[round(-sun[0] * 65536 / 360), round(sun[1] * 65536 / 360), 0])
        self.actor("ZoneInfo", at=(0, 10, 0), bDistanceFog=True, DistanceFogColor=[*fog, 0], DistanceFogStart=near * 100.0, DistanceFogEnd=far * 100.0)

    def start(self, z, x=0.0):
        for i, (dx, dz) in enumerate(((0, 0), (-1.6, 1.5), (1.6, 1.5), (0, 3.0))):
            self.actor("PlayerStart", at=(x + dx, 0.9, z + dz), yaw=-90, RosterNumber=i)

    def foes(self, tag, done, where):
        """Who comes at an event: (x, z, kind, how many). When the last of them has fallen, `done` happens."""
        for x, z, kind, n in where:
            self.swarm(tag, (x, 0.3, z), n, dead=done + "Part", cls=kind)
        self.actor("Counter", at=(0, 0, 0), Tag=done + "Part", Event=done, NumToCount=len(where))

    def friends(self, tag, x, z, n):
        squad = self.actor("SQUAD_SGC", Members=[self.actor("Roster_SGC") for _ in range(n)])
        self.actor("IntelligentSpawner", at=(x, 0.3, z), yaw=-90, Tag=tag, Squad=squad, TeamIndex=0, bSpawnOnceOnly=True)

    def goal(self, tag, words, at, on=False):
        self.actor("MissionObjective", at=at, Tag=tag, ObjectiveName=words, bIsActive=on)

    def use(self, tag, event, at, on=False):
        self.actor("SGUseTrigger", at=at, Tag=tag, Event=event, bTriggerOnceOnly=True, bInitiallyActive=on, bWaitsForEvent=not on, CollisionRadius=170, CollisionHeight=100)

    def supply(self, *places):
        """Magazines and a box of bandages at each place."""
        for x, z in places:
            for k, cls in enumerate(SUPPLY):
                self.actor(cls, at=(x + k * 0.7, 0.3, z), Tag=cls)

    def dress(self):
        """Pictures for the materials that came without one."""
        for i, mat in enumerate(self.scene.materials):
            if mat["name"].startswith("asgaardtex."):              # the disc has only pink cards for them; the ship of mission 1 lends its surfaces
                self.asgard(mat)
                continue
            if "baseColorTexture" in mat["pbrMetallicRoughness"] or mat["name"].startswith("M01Tex."):
                continue
            short = mat["name"].split(".")[-1]
            to = SKINS.get(short) or "M05Tex." + short.removesuffix("_S")
            package, name = to.split(".")
            try:
                other = self.scene.materials[self.disc_stuff(package, name)]
            except StopIteration:
                print("  no picture for", mat["name"])
                continue
            mat["pbrMetallicRoughness"]["baseColorTexture"] = other["pbrMetallicRoughness"]["baseColorTexture"]

    def asgard(self, mat):
        short = mat["name"].split(".")[-1].split(" ")[0].lower()
        if getattr(self, "skins", None):                               # a ship with surfaces of its own (tools/silent_ship.py)
            mat["name"] = "M01Tex." + next(b for a, b in self.skins if a in short)
            mat["pbrMetallicRoughness"] = {"metallicFactor": 0, "roughnessFactor": 0.6}
            mat.pop("normalTexture", None)
            return
        to = "M01_" + next(b for a, b in ASGARD if a in short)
        name = "M01Tex.utx." + to
        at = next((i for i, x in enumerate(self.scene.images) if x["name"] == name), None)
        if at is None:
            os.makedirs(os.path.join(self.folder, "textures"), exist_ok=True)
            around = os.path.dirname(self.folder.rstrip("/"))
            large = os.path.join(around, "hd", name + "_c.png")               # tools/shipskin.py drew it; the map only holds a small one, as tools/newmap.py does it
            Image.open(large).convert("RGB").resize((64, 64)).save(os.path.join(self.folder, "textures", name + ".png"))
            at = len(self.scene.images)
            self.scene.images.append({"name": name, "uri": "textures/%s.png" % name})
        mat["name"] = "M01Tex." + to
        mat["pbrMetallicRoughness"] = {"metallicFactor": 0, "roughnessFactor": 0.6, "baseColorTexture": {"index": at}}
        mat.pop("normalTexture", None)

    # ---- short words for the script
    def fire(self, *events):
        return [self.act("TriggerEvent", Event=e) for e in events]

    def wait(self, event):
        return [self.act("WaitForEvent", ExternalEvent=event, bCheckRecentEvents=True)]

    def rest(self, seconds):
        return [self.act("WaitForTimer", PauseTime=float(seconds))]

    def say(self, who, words, seconds=5.0):
        """There is no recording of these, so they are only read."""
        return [self.act("DisplaySGText", SubTitleText="%s: %s" % (who, words), SubtitleDuration=seconds), *self.rest(seconds + 0.4)]

    def mood(self, tense):
        return [self.act("SetIMusicState", NewState=3 if tense else 1)]

    def story(self, *parts):
        begin = [self.act("SetIMusic", SetActor=True, iMusicActorTag="IMusicActorA", SetState=True, NewState=1)]
        self.script("Story", begin + [a for p in parts for a in p])


ASGARD = (("lit", "lite_on"), ("light", "lite_on"), ("glass", "glass_A_S2"), ("dam_", "bridge_DAM_SS"), ("control", "console_S"), ("stargate", "corridor_frame_B_S"), ("shev", "lite_neutrino"), ("floor", "deck"),
          ("roof", "wall_cladding_dark_S"), ("door", "door_01_S"), ("wall_02", "wall_plates_SS"), ("wall_03", "wall_clad_SS"), ("panel", "wall_cladding"), ("vent", "wall_groves_SS"), ("tube", "tube_dark"),
          ("repgen", "neutrino_generator_SS"), ("pod", "wall_ribs_SS"), ("chair", "table_S"), ("", "wall_cladding"))
# The pictures of the city (M08Tex) and of a few pieces of the base are not on the disc. Mission 14 has the same houses years later, so they lend theirs.
SKINS = {"M08_buildingtall_copper": "M14Tex.m14_buildingtall_copper", "M08_buildingtall_lower": "M14Tex.m14_buildingtall_lower", "M08_buildingtall_inner": "M14Tex.m14_houses_wall_01",
         "M08_buildingtall_middle": "M14Tex.m14_tallbuilding_01", "M08_buildingtall_top": "M14Tex.m14_buildingtall_top", "M08_tall_building_windows_S": "M14Tex.m14_tallbuilding_01",
         "M08_buildingthin_01": "M14Tex.m14_tallbuilding_01", "M08_buildingthin_02_S": "M14Tex.m14_tallbuilding_01", "M08_marble_yellow": "M14Tex.m14_marble_pattern_03", "M08_marble_01": "M14Tex.m14_marble",
         "M08_columns_01": "M14Tex.m14_marble_trim_02", "M08_marble_pillars": "M14Tex.m14_marble_trim_02", "M08_flooring_01": "M14Tex.m14_flooring_01", "M08_rooftiles_02": "M14Tex.m14_rooftile_01",
         "M08_rooftile_01": "M14Tex.m14_rooftile_01", "M08_trim01": "M14Tex.m14_tiles_trim", "M08_houses_wall_01": "M14Tex.m14_houses_wall_01", "M08_defensive_gate_S": "M14Tex.m14_08_defensive_gate",
         "M08_defensive_gate": "M14Tex.m14_08_defensive_gate", "M08_door_S": "M14Tex.m14_door", "M08_T_grass_01": "M14Tex.m14_t_moss_01", "M08_coms_tower_glass_S": "M14Tex.m14_copper",
         "M08_crate_main_S": "M14Tex.m14_08_spaceport_metal", "M08_crate_slum_S": "M14Tex.m14_08_spaceport_grill", "M10B_propeller_ROT": "M10Tex.m10_propeller_ps2", "M10B_plane_S": "M10Tex.m10_plane_ps2",
         "M12_floor_01_S": "M12Tex.m12_floor_01_ps2", "M08_flowerbed_pink": "M14Tex.m14_t_moss_01", "M17_crate_04": "M17_18coreTex.m17_crate_04"}
SUPPLY = ("P90Pickup", "HealthPickup")


def alpha(m):
    """Mission 6, The Alpha Site: the refuge is under attack while half of its people are still inside."""
    look = {"stuff": ("M05Tex", "M05_concrete_base_02"), "deck": ("M05Tex", "M05_concrete_base_01"), "top": ("M05Tex", "M05_metal_base_02")}
    door = (0, 2.45, 4.4)
    warm = lambda x, y, z, b=120, r=46: m.lamp((x, y, z), b, r, 30, 200)          # noqa: E731

    def way(z, n):
        for i in range(n):
            m.piece("M05Meshes:M05_corridor_square_straight", (0, 0, z - 5.12 - i * 10.24), firm=True)
            warm(0, 3.6, z - 5.12 - i * 10.24, 75, 30)
        return z - n * 10.24

    def gate(z, tag):
        m.piece("M05Meshes:M05_corridor_square_plug", (0, 0, z), firm=True)
        m.piece("M05Meshes:M05_door_02", (0, 0, z), size=(1.45, 1, 1), cls="Mover", firm=True, Tag=tag, MoveTime=1.2, **{"KeyPos[1]": [0, 0, 430]})

    m.room("GateHall", (-13, 13), (-13, 13), 11.0, {"n": door}, **look)
    m.start(3)
    for part in ("stargate_outside", "stargate_middle", "stargate_runes"):
        m.piece("AsgaardStatic:" + part, (0, 3.2, 11.4), size=(1.7, 1.7, 1.7))
    for x, z, t in ((-7, -4, 0), (7, -5, 0), (-10, 4, 90), (10, 5, 90)):
        m.piece("M17_warehouse_crate_04", (x, 0, z), t, firm=True)
    warm(-7, 8, 0, 180, 70)
    warm(7, 8, 0, 180, 70)
    z = way(-13, 2)
    # the stores, where the soldiers are pinned down
    a, mid = z - 34, z - 17
    m.room("Stores", (-17, 17), (a, z), 8.0, {"n": door, "s": door}, **look)
    for x, dz, t in ((-7, 9, 0), (8, 6, 90), (-12, 0, 90), (1, -1, 0), (11, -6, 0), (-6, -9, 0), (6, -12, 90)):
        m.piece("M17_warehouse_crate_04", (x, 0, mid + dz), t, firm=True)
    for x, dz in ((-14, 12), (14, 12), (14, -13)):
        m.piece("M17_warehouse_rack_small", (x, 0, mid + dz), firm=True)
    for x in (-9, 9):
        for dz in (-9, 8):
            warm(x, 6, mid + dz, 120, 52)
    z = way(a, 1)
    gate(a - 5.12, "Door1")
    # the command room
    stores = mid
    a, mid = z - 26, z - 13
    m.room("Command", (-14, 14), (a, z), 6.0, {"n": door, "s": door}, **look)
    m.piece("M05_desk_main", (0, 0, mid + 2), 0, firm=True)
    for i in range(6):
        m.piece("M05_databank_0%d" % (2 + i % 3), (-13.3, 0, mid + 8 - i * 2.4), 90, firm=True)
        m.piece("M05_databank_0%d" % (2 + i % 3), (13.3, 0, mid + 8 - i * 2.4), -90, firm=True)
    for x, dz in ((-7, -5), (7, -5)):
        m.piece("M05_desk_02", (x, 0, mid + dz), firm=True)
        m.piece("M05_computer_01", (x, 0.8, mid + dz))
    m.lamp((-6, 5, mid), 120, 46, 150, 160)
    m.lamp((6, 5, mid), 120, 46, 150, 160)
    command = mid
    z = way(a, 1)
    gate(a - 5.12, "Door2")
    # the reactor
    a, mid = z - 36, z - 18
    m.room("Reactor", (-18, 18), (a, z), 12.0, {"s": door}, **look)
    for x, dz in ((-10, 9), (10, 9), (-10, -9), (10, -9)):
        m.piece("M05_databank", (x, 0, mid + dz), firm=True, size=(1.6, 1.6, 1.6))
        m.lamp((x, 7, mid + dz), 130, 52, 10, 110)
    m.piece("Naquadria_Crate_Meshes:GEN_naq_projector", (0, 0, mid), firm=True, size=(1.8, 1.8, 1.8))
    m.lamp((0, 4, mid), 210, 50, 170, 60)
    for x, dz, t in ((-5, 6, 90), (5, 6, 90), (-5, -7, 0), (5, -7, 0)):
        m.piece("M17_warehouse_crate_01", (x, 0, mid + dz), t, firm=True)
    m.supply((-11, 2), (-15, stores + 14), (11, command + 9), (15, mid + 14))
    # what happens
    m.friends("Begin", -4, stores + 13, 3)
    m.zone("AtStores", (0, 1, stores + 21), 4)
    m.foes("AtStores", "StoresHalf", [(-12, stores - 11, "JaffaJackalL", 3), (12, stores - 9, "JaffaJackalL", 2)])
    m.foes("StoresMore", "StoresClear", [(-3, stores - 14, "JaffaJackalM", 2), (12, stores - 2, "JaffaJackalM", 2)])
    m.foes("Rush", "RushOver", [(-10, command - 9, "JaffaJackalM", 2), (10, command - 9, "JaffaJackalM", 2)])
    m.foes("Rush2", "Rush2Over", [(-10, command + 9, "JaffaJackalL", 3), (10, command - 9, "JaffaJackalH", 1)])
    m.zone("AtReactor", (0, 1, mid + 14), 4)
    m.foes("AtReactor", "ReactorClear", [(-13, mid - 13, "JaffaJackalH", 1), (13, mid - 13, "JaffaJackalH", 1), (0, mid - 14, "Jaffa_Captain", 1), (0, mid - 10, "JaffaJackalM", 2)])
    m.use("Switch", "Called", (0, 1, command + 4.0))
    m.use("Core", "CoreSet", (0, 1, mid + 2.2))
    m.goal("MO_Stores", "Help the soldiers in the stores", (0, 1, stores), True)
    m.goal("MO_Call", "Open the gate for the evacuation from the command desk", (0, 1, command + 3.6))
    m.goal("MO_Hold", "Hold the command room while the others leave", (0, 1, command))
    m.goal("MO_Clear", "Clear the reactor room", (0, 1, mid))
    m.goal("MO_Core", "Set the reactor to overload", (0, 1, mid + 2))
    m.goal("MO_Out", "Get back to the Stargate", (0, 1, 8))
    m.actor("Trigger", at=(0, 1, 8), Tag="Leaving", Event="AtGate", bTriggerOnceOnly=True, bInitiallyActive=False, InitialState="OtherTriggerTurnsOn", CollisionRadius=300, CollisionHeight=200)
    m.music("M05", "05", 27)
    m.story(m.rest(1.5), m.fire("Begin"), m.say("Carter", "The Alpha Site was a secret, sir. Somebody has told them where it is."), m.say("O'Neill", "Later. Our people first."),
            m.wait("StoresHalf"), m.mood(True), m.rest(2), m.fire("StoresMore"), m.wait("StoresClear"), m.fire("MO_Stores", "Door1", "MO_Call", "Switch"), m.mood(False),
            m.say("Teal'c", "The way to the command room is open."), m.wait("Called"), m.fire("MO_Call", "MO_Hold", "Rush"), m.mood(True), m.wait("RushOver"), m.rest(3),
            m.fire("Rush2"), m.wait("Rush2Over"), m.fire("MO_Hold", "Door2", "MO_Clear"),
            m.say("Carter", "The last of them are through. We can't leave the reactor to the Jaffa."), m.wait("ReactorClear"), m.fire("MO_Clear", "MO_Core", "Core"),
            m.wait("CoreSet"), m.fire("MO_Core", "MO_Out", "Leaving"), m.say("Carter", "That gives us a few minutes. Run!"), m.wait("AtGate"), m.fire("MO_Out"), [m.act("ChangeLevel", URL="M07A")])


def city(m):
    """Mission 8, Siege of Hebridan: a city of towers under a mothership, and a transport that has to get off the ground."""
    wall, ground = ("M14Tex", "m14_houses_wall_01"), ("M14Tex", "m14_groundbricks")
    door, wide = (0, 2.45, 4.95), (0, 4.9, 11.0)
    look = {"stuff": wall, "deck": ground, "top": ("M14Tex", "m14_08_marble_pattern")}

    def gate(z, tag):
        m.piece("m08_door", (0, 0, z), cls="Mover", firm=True, Tag=tag, MoveTime=1.6, **{"KeyPos[1]": [0, 0, 480]})

    m.sky("M10Meshes:M10_skydome", (38, 60), 28, 120, (150, 140, 132), 90, 2200)
    m.piece("veh_anubismothership:anubis_mothership", (60, 190, -420), 30, size=(0.2, 0.2, 0.2))
    m.piece("m08_temple", (95, -2, -130), 90)
    m.piece("m08_coms_tower", (-90, -1, -150))
    # the square at the gate
    m.yard("Square", (-32, 32), (-34, 26), 9.0, {"n": wide}, wall, ground)
    m.start(16)
    for x, z, t in ((-41, -20, 90), (-41, 6, 90), (41, -22, -90), (41, 4, -90)):
        m.piece("m08_tallbuilding_01", (x, 0, z), t)
    m.piece("m08_court_building", (0, 0, 36), 180)
    for part in ("stargate_outside", "stargate_middle", "stargate_runes"):
        m.piece("AsgaardStatic:" + part, (0, 3.2, 23), size=(1.7, 1.7, 1.7))
    for x, z in ((-14, 4), (14, 2), (-15, -14), (15, -16)):
        m.piece("m08_flowerbed", (x, 0, z), 0, firm=True)
        m.piece("M14Meshes:m14_fern_01", (x, 0.6, z - 1.5))
        m.piece("M14Meshes:m14_fern_01", (x, 0.6, z + 1.5), 90)
    for x, z, t in ((-6, -10, 0), (7, -7, 25), (0, -22, 0), (-21, -5, 90), (22, -8, 90)):
        m.piece("m08_wall", (x, 0, z), t, firm=True)
    for x, z in ((-26, 14), (26, 14), (-26, -27), (26, -27)):
        m.piece("M14Meshes:m14_16_plant_01", (x, 0, z), firm=True)
    m.piece("m08_defence_gate", (0, 0, -34), cls="Mover", firm=True, Tag="Gate1", MoveTime=3.0, bHoldsPeople=True, **{"KeyPos[1]": [0, 0, 1080]})
    # the street between the towers
    m.yard("Street", (-13, 13), (-104, -34), 9.0, {"n": door, "s": wide}, wall, ground)
    for i, z in enumerate((-44, -62, -80, -97)):
        for s in (-1, 1):
            m.piece("m08_tallbuilding_0%d" % (1 + (i + (s > 0)) % 2), (s * 22, 0, z), 90 * s)
    m.piece("m08_tallbuilding_arch_04", (0, 0, -70), 90)
    for x, z, t in ((-5, -48, 0), (6, -56, 0), (-7, -66, 20), (4, -76, 0), (-4, -86, 0), (8, -92, 90)):
        m.piece("m08_wall", (x, 0, z), t, firm=True)
    for x, z in ((-11, -52), (11, -64), (-11, -78), (11, -88)):
        m.piece("m08_plantpot", (x, 0, z), firm=True)
    # the hangar
    m.room("Hangar", (-22, 22), (-150, -104), 14.0, {"s": door, "n": door}, **look)
    gate(-104, "Door1")
    m.piece("M10BMeshes:M10b_plane", (0, 1.1, -130), 180, firm=True, size=(1.2, 1.2, 1.2))
    for x, z in ((-14, -114), (14, -116), (-15, -138), (15, -136), (-8, -121), (9, -141)):
        m.piece("m08_crate", (x, 0.8, z), 10 * x, firm=True)
        m.piece("m08_crate", (x + 1.7, 0.8, z + 0.4), 5 * x, firm=True)
    for x in (-15, 15):
        for z in (-114, -140):
            m.lamp((x, 11, z), 190, 74, 32, 180)
    m.lamp((0, 11, -127), 170, 74, 150, 190)
    # the platform behind it
    m.yard("Port", (-26, 26), (-206, -150), 5.0, {"s": door}, wall, ground)
    gate(-150, "Door2")
    for x, z in ((-18, -196), (18, -196)):
        m.piece("m08_defence_tower", (x * 2.1, 0, z), 90)
    for x, z, t in ((-10, -160, 0), (10, -163, 0), (0, -172, 0), (-14, -178, 30), (14, -182, -30), (0, -190, 0)):
        m.piece("m08_wall", (x, 0, z), t, firm=True)
    m.supply((-24, 10), (10, -46), (-19, -108), (22, -154))
    # what happens
    m.zone("AtSquare", (0, 1, 8), 5)
    m.foes("AtSquare", "SquareClear", [(-22, -24, "JaffaHorusL", 3), (22, -24, "JaffaHorusL", 3)])
    m.zone("AtStreet", (0, 1, -42), 6)
    m.foes("AtStreet", "StreetHalf", [(-8, -72, "JaffaHorusL", 2), (8, -78, "JaffaHorusM", 2)])
    m.foes("StreetMore", "StreetClear", [(0, -98, "JaffaHorusM", 2), (-9, -94, "JaffaHorusL", 2)])
    m.zone("AtHangar", (0, 1, -109), 4)
    m.foes("AtHangar", "HangarClear", [(-16, -144, "JaffaHorusM", 2), (16, -144, "JaffaHorusM", 2), (0, -146, "JaffaHorusH", 1)])
    m.foes("Rush", "RushOver", [(-18, -108, "JaffaHorusM", 2), (18, -146, "JaffaHorusL", 3)])
    m.foes("AtPort", "PortClear", [(-18, -198, "JaffaHorusH", 1), (18, -198, "JaffaHorusH", 1), (0, -201, "Jaffa_Captain", 1), (0, -186, "JaffaHorusM", 2)])
    m.zone("AtPort", (0, 1, -155), 4)
    m.use("Clamps", "Freed", (0, 1, -117.5))
    m.use("Beacon", "Lit", (0, 1, -187.5))
    m.goal("MO_Square", "Clear the square around the Stargate", (0, 1, -12), True)
    m.goal("MO_Street", "Fight your way through the street to the hangar", (0, 1, -98))
    m.goal("MO_Hangar", "Clear the hangar", (0, 1, -124))
    m.goal("MO_Clamps", "Free the transport from its clamps", (0, 1, -118))
    m.goal("MO_Hold", "Protect the transport until its engines are warm", (0, 1, -124))
    m.goal("MO_Port", "Clear the landing platform", (0, 1, -176))
    m.goal("MO_Beacon", "Switch on the beacon for the transport", (0, 1, -187.5))
    m.actor("AmbientSound", at=(0, 6, -60), AmbientSound="Sound'M08_sounds.M08_wind'", SoundRadius=2200.0)
    m.actor("AmbientSound", at=(30, 40, -150), AmbientSound="Sound'M08_sounds.M08_mothership_idle'", SoundRadius=3000.0)
    m.music("M10_17", "10_17", 27)
    m.story(m.rest(2), m.say("Daniel", "Hebridan. Humans and Serrakin built this together. And now there is a mothership above it."),
            m.say("O'Neill", "There is a transport full of people in the hangar. It leaves today."), m.wait("AtSquare"), m.mood(True), m.wait("SquareClear"), m.fire("MO_Square", "Gate1", "MO_Street"),
            m.mood(False), m.wait("StreetHalf"), m.mood(True), m.fire("StreetMore"), m.wait("StreetClear"), m.fire("MO_Street", "Door1", "MO_Hangar"), m.wait("HangarClear"),
            m.fire("MO_Hangar", "MO_Clamps", "Clamps"), m.mood(False), m.say("Carter", "The transport is clamped to the floor. I can release it from under the nose."),
            m.wait("Freed"), m.fire("MO_Clamps", "MO_Hold", "Rush"), m.mood(True), m.wait("RushOver"), m.fire("MO_Hold", "Door2", "MO_Port"), m.wait("PortClear"),
            m.fire("MO_Port", "MO_Beacon", "Beacon"), m.mood(False), m.wait("Lit"), m.fire("MO_Beacon"), m.say("Teal'c", "They are away. We should follow their example."),
            [m.act("ChangeLevel", URL="M09A")])


def goauld_door(m, z, tag, stuff, hole, size=(1, 1, 1), rise=3.6, time=1.2):
    """The Goa'uld's door across a way along z: the frame, both leaves, and wall between the slanted frame and the square hole or corridor it stands in, or one would walk past it. hole: (half its width, height)."""
    m.piece("Goauld_Global:goa_p_doorframe_01", (0, 0, z), size=size)
    m.piece("Goauld_Global:goa_p_door2_top", (0, 0, z), cls="Mover", firm=True, Tag=tag, MoveTime=time, size=size, **{"KeyPos[1]": [0, 0, rise * 100]})
    m.piece("Goauld_Global:goa_p_door2_bottom", (0, 0, z), cls="Mover", firm=True, Tag=tag, MoveTime=time, size=size, **{"KeyPos[1]": [0, 0, -230 * size[1]]})
    (w, high), n = hole, 6
    inside = lambda y: (1.95 - 0.16 * y / size[1]) * size[0]      # noqa: E731    hidden in the frame, a little outside of where one goes through
    for s in (-1, 1):
        for look in (-1, 1):
            for i in range(n):                                      # upright strips; the face of the last one ends at the frame's slant
                y0, y1 = high * i / n, high * (i + 1) / n
                x = inside(y0)
                m.face("Beside_%s_%d_%d_%d" % (tag, s, look, i), stuff, (s * x, y0, z + look * 0.03), (s * (w - x), 0, 0), (0, y1 - y0, 0), (0, 0, look))
    if high > 3.8 * size[1]:                                        # and over the frame
        for look in (-1, 1):
            m.face("Over_%s_%d" % (tag, look), stuff, (-1.6 * size[0], 3.65 * size[1], z + look * 0.03), (3.2 * size[0], 0, 0), (0, high - 3.65 * size[1], 0), (0, 0, look))


def camp(m):
    """Mission 9, The Free Jaffa: a hidden camp in a canyon has been found, and those who were taken are held in the old mine."""
    rock, sand = ("M02tex", "m02_rockwall_04"), ("M02tex", "m02_gr_rocks")
    mine = {"stuff": ("M02tex", "m02_wall_mine_02"), "deck": ("M02tex", "m02_wall_mine_06"), "top": ("M02tex", "m02_wall_mine_04")}
    wide, door = (0, 6.0, 8.0), (0, 3.0, 4.5)
    m.sky("M13Meshes:M13_sky_dome", (24, 200), 20, 90, (120, 88, 70), 40, 260, 10)

    def cliffs(x, z, step=11):
        """Rocks in front of the walls, turned so that no two look alike."""
        n = int((z[1] - z[0]) // step)
        for i in range(n):
            at = z[0] + (i + 0.5) * (z[1] - z[0]) / n
            for s, edge in ((-1, x[0]), (1, x[1])):
                m.piece("m02_rockwall_0%d" % (1 + (i + (s > 0)) % 2), (edge - s * 0.6, 0, at), -90 * s, size=(1.0, 1.7 + 0.35 * (i * 7 % 3), 1.0))

    m.yard("Pass", (-14, 14), (-50, 18), 12.0, {"n": wide}, rock, sand)
    cliffs((-14, 14), (-50, 18))
    m.start(9)
    for x, z in ((-7, -8), (6, -16), (-5, -28), (8, -36)):
        m.piece("m02_rock_block_single", (x, -0.6, z), 23 * x, firm=True, size=(0.6, 0.6, 0.6))
    for x, z in ((-10, 4), (10, -24), (-10, -40)):
        m.piece("m02_deco_plant_01", (x, 0, z), 40 * x)
    # the camp
    m.yard("Camp", (-34, 34), (-118, -50), 12.0, {"n": door, "s": wide}, rock, sand)
    cliffs((-34, 34), (-118, -50))
    m.piece("m02_jaffa_tent_main", (0, 0, -84), 180, firm=True)
    for x, z, t in ((-20, -66, 40), (21, -68, -40), (-23, -86, 90), (23, -90, -90), (-18, -104, 130), (17, -106, -130)):
        m.piece("m02_jaffa_tent_big", (x, 0, z), t, firm=True)
        m.piece("m02_jaffa_torch", (x * 0.76, 0, z + 3))
        m.lamp((x * 0.76, 2, z + 3), 170, 34, 22, 60)
    for x, z in ((-9, -72), (10, -76), (-8, -98), (10, -96)):
        m.piece("m02_jaffa_table", (x, 0, z), 30 * x, firm=True)
        m.piece("m02_jaffa_banner", (x * 1.4, 0, z - 2), firm=True)
    for x, z in ((-28, -58), (28, -112)):
        m.piece("m02_tree_palm", (x, 0, z), 50 * x)
    # into the mine
    m.room("Shaft", (-5, 5), (-150, -118), 6.0, {"n": door, "s": door}, **mine)
    goauld_door(m, -118, "Door1", mine["stuff"], door[1:], (1.15, 1.2, 1), 4.3, 1.5)
    for z in (-126, -138, -147):
        m.lamp((0, 4.5, z), 150, 36, 25, 80)
        m.piece("m02_cobra_light", (-4.2, 0, z), 90)
    a, mid = -190, -170
    m.room("Mine", (-22, 22), (a, -150), 11.0, {"s": door}, **mine)
    for x, z in ((-10, -160), (10, -160), (-10, -180), (10, -180)):
        m.piece("m02_column_01", (x, 0, z), firm=True, size=(1.2, 2.2, 1.2))
        m.lamp((x * 1.4, 6, z), 170, 60, 25, 90)
    for x, z, t in ((-4, -158, 0), (5, -166, 0), (-14, -170, 90), (15, -172, 90), (0, -177, 0)):
        m.piece("m02_rock_block_single", (x, -0.5, z), t, firm=True, size=(0.6, 0.55, 0.6))
    m.piece("m02_alarm_console", (0, 0, -187), 0, firm=True)
    m.supply((-11, 6), (27, -56), (-4, -122), (18, -154))
    # what happens
    m.zone("AtPass", (0, 1, 0), 5)
    m.foes("AtPass", "PassClear", [(-6, -34, "JaffaHorusL", 2), (6, -40, "JaffaHorusL", 2)])
    m.zone("AtCamp", (0, 1, -54), 7)
    m.foes("AtCamp", "CampHalf", [(-20, -92, "JaffaHorusL", 3), (20, -80, "JaffaHorusM", 2), (0, -104, "JaffaHorusM", 2)])
    m.foes("CampMore", "CampClear", [(-26, -110, "JaffaHorusM", 2), (26, -60, "JaffaHorusM", 2), (0, -112, "JaffaHorusH", 1)])
    m.foes("Guards", "ShaftClear", [(0, -142, "JaffaHorusM", 2)])
    m.zone("AtMine", (0, 1, -154), 4)
    m.foes("AtMine", "MineClear", [(-15, -182, "JaffaHorusM", 2), (15, -182, "JaffaHorusM", 2), (0, -181, "JaffaHorusH", 1), (6, -176, "Jaffa_Captain", 1)])
    for i, (x, z) in enumerate(((-20, -70), (20, -94), (0, -91.5))):
        m.use("Stores", "Store%d" % i, (x * 0.8, 1, z), False)
        m.piece("Naquadria_Crate_Meshes:GEN_naquadria_crate", (x * 0.8, 0, z - 0.4), 20 * i, firm=True)
        m.goal("MO_Store%d" % i, "Set a charge at the weapons store %d of 3" % (i + 1), (x * 0.8, 1, z))
        m.script("Store%d_" % i, m.wait("Store%d" % i) + m.fire("MO_Store%d" % i, "StorePart"))
    m.actor("Counter", at=(0, 0, 0), Tag="StorePart", Event="StoresDone", NumToCount=3)
    m.use("Bars", "Freed", (0, 1, -185.6))
    m.goal("MO_Pass", "Get through the pass to the camp", (0, 1, -48), True)
    m.goal("MO_Camp", "Drive the Jaffa of Horus out of the camp", (0, 1, -78))
    m.goal("MO_Mine", "Reach the captives in the mine", (0, 1, -165))
    m.goal("MO_Free", "Open the cells from the console", (0, 1, -185.6))
    m.music("M02A", "2a", 27)
    m.story(m.rest(2), m.say("Teal'c", "Those who live here serve no god. Horus guards have found them."), m.say("O'Neill", "Then let's help them pack."),
            m.wait("AtPass"), m.mood(True), m.wait("PassClear"), m.mood(False), m.wait("AtCamp"), m.fire("MO_Pass", "MO_Camp"), m.mood(True), m.wait("CampHalf"), m.rest(3),
            m.fire("CampMore"), m.wait("CampClear"), m.fire("MO_Camp", "Stores", "MO_Store0", "MO_Store1", "MO_Store2"), m.mood(False),
            m.say("Carter", "They have stacked their weapons here, sir. Nobody should get these back."), m.wait("StoresDone"), m.fire("Guards", "Door1", "MO_Mine"), m.mood(True),
            m.wait("MineClear"), m.fire("MO_Mine", "MO_Free", "Bars"), m.mood(False), m.wait("Freed"), m.fire("MO_Free"),
            m.say("Teal'c", "They are free. They will not forget who came."), [m.act("ChangeLevel", URL="M10A")])


def hatak(m):
    """Mission 11, Aboard the Ha'tak: a mothership on its way to the shipyard, and four crystals that keep it flying."""
    look = {"stuff": ("veh_teltak_tex", "tel_wall"), "deck": ("M12Tex", "m12_floor_02_ps2"), "top": ("Goauld_Global_Tex", "goa_framework")}
    door = (0, 2.6, 3.65)
    gold = lambda x, y, z, b=140, r=46: m.lamp((x, y, z), min(255, b * 1.8), r * 1.5, 28, 90)          # noqa: E731

    def gate(z, tag):
        goauld_door(m, z, tag, look["stuff"], (3.4, 4.1))           # it stands in the corridor, not in the wall

    def way(z, n, tag=None):
        m.room("Way%d" % -z, (-3.4, 3.4), (z - n * 11, z), 4.1, {"n": door, "s": door}, **look)
        for i in range(n):
            mid = z - 5.5 - i * 11
            m.piece("goa_corridors_side", (-3.1, 0, mid), 0)
            m.piece("goa_corridors_side", (3.1, 0, mid), 180)
            m.piece("goa_p_corridor_frame", (0, 0, mid))
            gold(0, 3.2, mid, 110, 32)
        if tag:
            gate(z - n * 11 + 1.6, tag)
        return z - n * 11

    m.room("Rings", (-9, 9), (-9, 9), 6.5, {"n": door}, **look)
    m.piece("goa_ring", (0, 0, 3))
    m.start(3)
    for x in (-7, 7):
        for z in (-6, 6):
            m.piece("goa_p_alarm", (x, 0, z), firm=True)
            gold(x * 0.8, 4, z, 130, 40)
    z = way(-9, 2)
    # the guard room
    a, guard = z - 26, z - 13
    m.room("Guard", (-15, 15), (a, z), 7.5, {"n": door, "s": door}, **look)
    for x, dz in ((-9, 7), (9, 7), (-9, -7), (9, -7)):
        m.piece("M02Meshes:m02_column_01", (x, 0, guard + dz), firm=True, size=(1, 1.47, 1))
        gold(x * 1.2, 5, guard + dz, 130, 46)
    for x, dz in ((-3, 3), (4, -3), (-12, 0), (12, 0)):
        m.piece("M02Meshes:m02_jaffa_table", (x, 0, guard + dz), 40 * x, firm=True)
    z = way(a, 1, "Door1")
    # the engine
    a, mid = z - 44, z - 22
    m.room("Engine", (-22, 22), (a, z), 13.0, {"n": door, "s": door}, **look)
    m.piece("Haaken_Objects_Meshes:haaken_crystal_base", (0, 0, mid), firm=True, size=(1.4, 1.4, 1.4))
    m.lamp((0, 6, mid), 240, 64, 150, 50)
    spots = ((-14, 12), (14, 12), (-14, -12), (14, -12))
    for i, (x, dz) in enumerate(spots):
        m.piece("Crystal_Tunnel_Meshes:Crystal_tunnel_clamp", (x, 0, mid + dz), firm=True)
        m.lamp((x, 4, mid + dz), 150, 36, 150, 70)
        m.use("Crystals", "Crystal%d" % i, (x * 0.88, 1, mid + dz), False)
        m.goal("MO_Crystal%d" % i, "Pull crystal %d of 4 out of the engine" % (i + 1), (x * 0.88, 1, mid + dz))
        m.script("Crystal%d_" % i, m.wait("Crystal%d" % i) + m.fire("MO_Crystal%d" % i, "CrystalPart"))
    m.actor("Counter", at=(0, 0, 0), Tag="CrystalPart", Event="CrystalsOut", NumToCount=4)
    for x, dz in ((-7, 15), (7, 15), (-18, 0), (18, 0), (-7, -15), (7, -15)):
        m.piece("M02Meshes:m02_column_01", (x, 0, mid + dz), firm=True, size=(1, 2.5, 1))
    engine = mid
    z = way(a, 2, "Door2")
    # the bay with the gliders
    a, mid = z - 48, z - 24
    m.room("Bay", (-24, 24), (a, z), 14.0, {"s": door}, **look)
    for x, dz in ((-13, 8), (13, -10)):
        m.piece("M02Meshes:m02_deathglider_platform", (x, 0, mid + dz), firm=True)
        m.piece("veh_deathglider:deathglider", (x, 2.6, mid + dz), 180)
        gold(x, 9, mid + dz, 190, 64)
    gold(12, 9, mid + 12, 170, 60)
    gold(-12, 9, mid - 12, 170, 60)
    m.piece("goa_ring", (0, 0, a + 6))
    m.piece("goa_p_alarm", (3.6, 0, a + 6), firm=True)
    m.supply((-7, -2), (-13, guard + 10), (19, engine + 18), (20, mid + 18))
    # what happens
    m.zone("AtGuard", (0, 1, guard + 17), 3.4)
    m.foes("AtGuard", "GuardClear", [(-10, guard - 9, "JaffaHorusM", 2), (10, guard - 9, "JaffaHorusM", 2)])
    m.zone("AtEngine", (0, 1, engine + 19), 4)
    m.foes("AtEngine", "EngineClear", [(-16, engine - 16, "JaffaHorusM", 2), (16, engine - 16, "JaffaHorusH", 1), (0, engine - 18, "JaffaHorusM", 2)])
    m.foes("Alarm", "AlarmOver", [(-17, engine + 17, "JaffaHorusH", 1), (17, engine + 17, "JaffaHorusH", 1), (0, engine - 18, "JaffaHorusM", 3)])
    m.zone("AtBay", (0, 1, mid + 19), 4)
    m.foes("AtBay", "BayClear", [(-18, mid - 16, "JaffaHorusH", 2), (18, mid - 16, "JaffaHorusH", 1), (0, mid - 12, "Jaffa_Captain", 1), (10, mid + 4, "JaffaHorusM", 2)])
    m.use("Panel", "Away", (2.6, 1, a + 6))
    m.goal("MO_Guard", "Get past the guard room", (0, 1, guard), True)
    m.goal("MO_Engine", "Reach the engine", (0, 1, engine + 10))
    m.goal("MO_Hold", "Beat back the guards in the engine room", (0, 1, engine + 8))
    m.goal("MO_Bay", "Fight your way through the glider bay", (0, 1, mid))
    m.goal("MO_Out", "Leave by the rings at the end of the bay", (2.6, 1, a + 6))
    m.music("M12", "12a", 27)
    m.story(m.rest(2), m.say("Carter", "This ship is carrying parts to the shipyard. Without its crystals it won't get there."), m.say("O'Neill", "And we get out how?"),
            m.say("Carter", "There are rings in the glider bay, sir."), m.wait("AtGuard"), m.mood(True), m.wait("GuardClear"), m.fire("MO_Guard", "Door1", "MO_Engine"), m.mood(False),
            m.wait("AtEngine"), m.mood(True), m.wait("EngineClear"), m.fire("MO_Engine", "Crystals", "MO_Crystal0", "MO_Crystal1", "MO_Crystal2", "MO_Crystal3"), m.mood(False),
            m.wait("CrystalsOut"), m.fire("MO_Hold", "Alarm"), m.mood(True), m.say("Teal'c", "The ship has dropped out of hyperspace. They know that we are here."),
            m.wait("AlarmOver"), m.fire("MO_Hold", "Door2", "MO_Bay"), m.wait("BayClear"), m.fire("MO_Bay", "MO_Out", "Panel"), m.mood(False), m.wait("Away"), m.fire("MO_Out"),
            [m.act("ChangeLevel", URL="M12A")])


MAPS = {"M01A": ("M01Meshes", thors_ship.plan), "M03A": ("AsgaardStatic", silent_ship.plan), "M06A": ("M05Dmeshes", alpha), "M08A": ("M08Meshes", city), "M09A": ("M02Meshes", camp), "M11A": ("Goauld_Global", hatak)}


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
        m = Plan(X, game, os.path.join(args.out, name), kit)
        plan(m)
        m.dress()
        m.write(name, args.out)


if __name__ == "__main__":
    main()
