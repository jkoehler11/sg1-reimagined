#!/usr/bin/env python3
"""Mission 3, The Silent Ship: content/M03A, made by tools/newmissions.py (which names the map and writes it).

The disc has no map, no words and no pictures for this mission. The ship, its rooms and what happens in them are a design of our own, after what
the show tells of Asgard ships: a hall where the crew sleeps in pods of copper, a crossing with the ship in light on its table, a generator over a shaft with
three conduits, an archive in tiers round a column of crystal, a gallery of glass, and a bridge with a throne before a great round window. It is built with the
same kit as Thor's ship in mission 1 (tools/asgard_rooms.py). The generator, the conduits, the sleeping Asgard, the Jaffa, sounds and music are the disc's.
tools/shipskin.py has the surfaces. North is -z; the ship's bow looks north.
"""
import json
import math
import os

import asgard_console
import asgard_rooms as rooms
from asgard_rooms import HIGH, WIDE, hull, round_hull
from shipyard import Turtle, Yard, ahead, join

VIEWS = []                                                          # for looking at it: SG1_SPOTS=file writes places for the test SG1_HILLS


def view(st, x=0.0, y=1.7, along=0.0, turn=0.0, pitch=0.0):
    at = Yard.spot(st, x, y, along)
    VIEWS.append([at[0], at[1], at[2], math.radians(st[1] + turn - 90), math.radians(pitch)])


SKINS = (("cone", "M03_glass_S"), ("blue_lite", "M03_lite_cyan"), ("orange_lite", "M03_lite_amber"), ("lite", "M03_lite_white"), ("light", "M03_lite_white"), ("glass", "M03_glass_S"), ("control", "M03_hull_SS"),
         ("pod", "M03_hull_SS"), ("chair", "M03_hull_SS"), ("switch", "M03_lite_white"), ("metal", "M03_rib_S"), ("repgen", "M03_rib_S"), ("vent", "M03_rib_S"), ("wall", "M03_hull_SS"), ("", "M03_hull_dark_S"))


def lamps(m, c, r, y, n, bright, power=True, hue=180, pale=150):
    """Lamps in a ring. With power the bright ones wait for the event Power."""
    for k in range(n):
        d = ahead(360.0 * k / n + 30)
        at = (c[0] + d[0] * r, y, c[1] + d[1] * r)
        m.lamp(at, bright * (0.55 if power else 1.0), 44, hue, pale)
        if power:
            m.actor("TriggerLight", at=at, Tag="Power", LightBrightness=float(bright), LightRadius=48.0, LightHue=170, LightSaturation=160)


def at_(c, heading, far):
    d = ahead(heading)
    return c[0] + d[0] * far, c[1] + d[1] * far


def plan(m):
    y = Yard(m)
    m.skins = SKINS
    m.more["ambient"] = [0.58, 0.56, 0.68, 0.86]                   # between its lamps a ship without power is dim, and a little violet
    y.space((-260, 260), (-360, 150), -110, 180, world="w")
    say, fire, wait, rest = m.say, m.fire, m.wait, m.rest
    save = lambda words: [m.act("SaveGame", SaveDescription=words)]      # noqa: E731
    console = lambda x, z, h, which, low=0.0: asgard_console.stand(m, (x, low, z), h, which % 3)      # noqa: E731
    P = lambda st, x=0.0, along=0.0: (lambda q: (q[0], q[2]))(y.spot(st, x, 0, along))      # noqa: E731
    # ---- the room of the beam, where they arrive
    doors = rooms.rotunda(y, "Beam", (0, 0), 9.0, 5.9, 8.8, [0, 180], lambda h: "chart" if abs(h - 90) < 16 else "ship" if abs(h - 270) < 16 else "tubes", wide=4.2, eye=0.2)
    round_hull(y, (0, 0), 9.0, 8.8, [0, 180])
    tunnel = Turtle(*doors[180]).go(5.12)
    rooms.way(y, "Tunnel", tunnel, light=False)
    d = rooms.Draw(y, "TunnelEnd").at(tunnel[-1])
    rooms.bulkhead(d, (WIDE, HIGH), None, rooms.STEEL, base=rooms.TRIM)
    d.done()
    rooms.beam_platform(y, tunnel[0])
    m.start(4.5)
    for x, h in ((-5.6, 280), (5.6, 80)):
        console(x, -2.0, h, int(x > 0))
    lamps(m, (0, 0), 5.2, 4.2, 4, 150, power=False, hue=14, pale=170)
    # ---- the first way: a long S past windows, the world below on its left
    t = Turtle(*doors[0])
    a, b, c_, e = t.go(7.68), t.turn(50, 22), t.turn(-50, 22), t.go(5.12)
    way = join(a, b, c_, e)
    rooms.way(y, "WayA", way, ("tubes", "tubes", "left", "left", "left", "right", "right", "right", "tubes", "tubes"))
    # ---- the stasis hall: the crew sleeps in two rows, their feet to the lane
    long_, w, high = 43.52, 13.44, 12.8
    (sx, sz) = t.at
    rooms.hall(y, "Stasis", (t.at, 0), long_, w, high, 5, side="red")
    hull(y, (sx - w, sx + w), (sz - long_, sz), high, [("s", sx), ("n", sx)])
    for i in range(8):
        dz = 5.0 + i * (long_ - 10.0) / 7
        for s in (-1, 1):
            st = ((sx + s * 8.0, sz - dz), 90 * s)
            awake = (i, s) == (5, 1)                                # one pod was opened, by whom is part of the story
            rooms.pod(y, st, open_=awake, size=1.2)
            if not awake:
                rooms.sleeper(y, st, 1.2)
        if i % 2:
            m.lamp((sx, 4.8, sz - dz), 230, 46, 172, 110)
            for s in (-1, 1):
                m.lamp((sx + s * 10.6, 3.6, sz - dz + 2.2), 150, 40, 8, 160)
    mid = ((sx, sz - long_ / 2), 0)
    for dz in (-8.4, 8.4):                                          # what watches over the sleepers stands in the middle of the lane
        rooms.coupler(y, ((sx, mid[0][1] + dz), 0))
    console(sx, mid[0][1] + 1.3, 180, 0)
    console(sx, mid[0][1] - 1.3, 0, 1)
    # ---- to the crossing: the ship in light on a table
    t = Turtle((sx, sz - long_), 0)
    link = t.go(12.8)
    rooms.way(y, "WayB", link, ("tubes", "plain"))
    rooms.gate(y, link[3], "DoorHub")
    hub = Yard.middle(link[-1], 13.0, WIDE)
    doors = rooms.rotunda(y, "Hub", hub, 13.0, 6.6, 11.2, [180, 270, 90, 0], lambda h: "niche" if h % 90 < 30 or h % 90 > 60 else "schema", wide=4.4, eye=0.24)
    round_hull(y, hub, 13.0, 11.2, [180, 270, 90, 0])
    rooms.hologram(y, hub)
    for h in (45, 135, 225, 315):
        at = at_(hub, h, 9.4)
        console(*at, h, h // 90)
    lamps(m, hub, 7.5, 5.2, 6, 210, hue=18, pale=150)
    # ---- west: the generator over its shaft, with a walk round it
    t = Turtle(*doors[270])
    west = join(t.go(7.68), t.turn(55, 18), t.turn(-55, 18), t.go(7.68))
    rooms.way(y, "WayW", west, ("tubes", "tubes", "left", "left", "right", "tubes"))
    gen = Yard.middle(west[-1], 21.0, WIDE)
    rooms.rotunda(y, "Gen", gen, 21.0, 9.4, 19.0, [90], lambda h: "steel" if min(abs(h - q) for q in (0, 360, 180, 270)) < 11 else "red" if int(h / 13) % 2 else "tubes", wide=5.0, hole=8.5, eye=0.2, eye_stuff=rooms.SEAM)
    round_hull(y, gen, 21.0, 19.0, [90], pit=(8.5, 14.0))
    rooms.shaft(y, gen, 8.5, 14.0)
    rooms.rail(y, gen, 8.85)
    rooms.generator(y, (gen, 0), size=0.62, top=18.8)                # it hangs over the shaft on four beams
    d = rooms.Draw(y, "GenFoot").at((gen, 0))
    d.lathe(rooms.TRIM, [(1.15, -14.0), (1.15, -2.8), (2.2, -2.4), (5.4, -1.1), (6.95, 0.0)], sides=48, solid=True)
    for h in (45, 135, 225, 315):
        d.at((gen, h))
        d.box(rooms.STEEL, (-0.75, 0.75), (-0.42, -0.02), (6.6, 8.7), solid=True)
    d.done()
    y.strip("GenBeam", gen, -0.98, 13.4, 18.6, rooms.CORE, solid=False, tag="PowerOn", hidden=True)      # with power light runs through it
    y.strip("GenBeamLow", gen, -1.35, -14, -2.9, rooms.CORE, solid=False, tag="PowerOn", hidden=True)
    y.strip("GenRim", gen, -6.98, 0.04, 0.17, rooms.RIM, solid=False, tag="PowerOn", hidden=True)
    for h in (45, 135, 225, 315):                                   # the lines of the conduits meet in four drums, one can hide behind them
        rooms.coupler(y, (at_(gen, h, 17.0), h))
    d = rooms.Draw(y, "GenPipes").at((gen, 0))
    for h in (0, 180, 270):                                         # from each conduit two pipes run to the drums beside it, along the wall
        for s in (-1, 1):
            d.tube(rooms.STEEL, [(math.sin(math.radians(q)) * f, 0.34, math.cos(math.radians(q)) * f) for q, f in ((h + s * 7, 20.2), (h + s * 18, 19.9), (h + s * 32, 19.2), (h + s * 41, 18.0))], 0.26, 10, solid=True)
    d.done()
    lamps(m, gen, 14.8, 5.2, 8, 330, hue=20, pale=120)
    m.lamp((gen[0], -6, gen[1]), 200, 60, 135, 60)
    m.actor("TriggerLight", at=(gen[0], 4, gen[1]), Tag="Power", LightBrightness=255.0, LightRadius=90.0, LightHue=28, LightSaturation=120)
    conduits = (("north", 0), ("west", 270), ("south", 180))
    for name, h in conduits:
        for x in (-1.4, 1.4):
            for stuff, tag, hide in (("as_plasmaduct_yellw", "Dead_" + name, False), ("as_plasmaduct_blue", "Live_" + name, True)):
                y.put(stuff, (gen, h), x=x, along=20.3, Tag=tag)
                if hide:
                    m.more["hidden"].append(m.scene.nodes[-1]["name"])
        console(*at_(gen, h, 18.9), h, h // 90)
        spot = y.spot((gen, h), 0, 1, 18.0)
        m.use("Conduit", "Cond_" + name, spot, True)
        m.goal("MO_" + name, "Engage the %s conduit of the generator" % name, spot)
        m.script("Cond_%s_" % name, wait("Cond_" + name) + fire("MO_" + name, "CondPart") + [m.act("DestroyActor", DestroyTag="Dead_" + name), m.act("SetHidden", HideActorTag="Live_" + name, bHidden=False)])
        m.actor("TriggerLight", at=y.spot((gen, h), 0, 3, 19), Tag="Cond_" + name, LightBrightness=200.0, LightRadius=40.0, LightHue=140, LightSaturation=60)
    for count, event in ((1, "GenWave1"), (2, "GenWave2"), (3, "PowerOn")):
        m.actor("Counter", at=(0, 0, 0), Tag="CondPart", Event=event, NumToCount=count)
    # ---- east: the archive, in tiers round a column of crystal
    t = Turtle(*doors[90])
    east = join(t.go(7.68), t.turn(-55, 18), t.turn(55, 18), t.go(7.68))
    rooms.way(y, "WayE", east, ("tubes", "tubes", "right", "right", "left", "tubes"))
    rooms.gate(y, east[3], "DoorCore")
    core = Yard.middle(east[-1], 17.0, WIDE)
    rooms.rotunda(y, "Core", core, 17.0, 7.4, 14.0, [270], lambda h: "niche" if int(h / 14) % 2 else "tubes", wide=4.4, hole=12.0, eye=0.16)
    round_hull(y, core, 17.0, 14.0, [270], pit=(12.0, 2.4))
    rooms.tiers(y, core, 12.0, 7.4, -2.4, (270, 0, 90, 180))
    rooms.crystal(y, core, -2.4, 13.9, 1.3)
    for h in (315, 225, 45, 135):
        console(*at_(core, h, 10.0), h, h // 90, -1.2)
    console(*at_(core, 270, 2.9), 90, 0, -2.4)                        # the archive itself: who asks it looks at the column over it
    lamps(m, core, 11.0, 5.0, 6, 220, power=False, hue=14, pale=150)
    for h in (30, 150, 270):
        at = at_(core, h, 4.0)
        m.lamp((at[0], 1.6, at[1]), 200, 46, 140, 80)
    # ---- north: the gallery of glass and the bridge
    t = Turtle(*doors[0])
    a, b, c_ = t.go(10.24), t.go(30.72), t.go(5.12)
    north = join(a, b, c_)
    rooms.way(y, "WayN", north, ("tubes", "tubes", "sky", "sky", "sky", "sky", "sky", "sky", "tubes"))
    rooms.gate(y, north[3], "DoorBridge")
    bridge = Yard.middle(north[-1], 17.0, WIDE)
    rooms.rotunda(y, "Bridge", bridge, 17.0, 11.8, 16.4, [180], lambda h: "schema" if abs(h - 270) < 9 else "chart" if abs(h - 90) < 9 else "steel", wide=5.2, eye=0.12, rib=0.6)
    round_hull(y, bridge, 17.0, 16.4, [180])
    rooms.great_window(y, ((bridge[0], bridge[1] - 15.5), 0), 5.0, 5.5, "M03_lite_world")
    rooms.throne(y, ((bridge[0], bridge[1] + 3.0), 0))
    for x, dz, h in ((-9.4, -6.6, 305), (9.4, -6.6, 55), (-11.6, 4.0, 250), (11.6, 4.0, 110), (-3.4, -5.6, 330), (3.4, -5.6, 30)):
        console(bridge[0] + x, bridge[1] + dz, h, int(x + 12))
    console(bridge[0], bridge[1] - 7.6, 0, 0)                          # the helm, before the window
    lamps(m, bridge, 11.5, 5.4, 6, 230, power=False, hue=12, pale=160)
    m.lamp((bridge[0], 7.2, bridge[1] + 2), 290, 60, 170, 165)
    # ---- who waits where
    P = lambda st, x=0.0, along=0.0: (lambda q: (q[0], q[2]))(y.spot(st, x, 0, along))      # noqa: E731
    m.zone("AtWay", y.spot(way[4], 0, 1), 4)
    m.foes("AtWay", "WayClear", [(*P(way[13], -1.5), "JaffaSerpentL", 2), (*P(way[15], 1.5), "JaffaSerpentL", 1)])
    m.zone("AtStasis", (sx, 1, sz + 2.5), 4)
    m.foes("AtStasis", "StasisClear", [(sx - 4, sz - 17, "JaffaSerpentL", 2), (sx + 4, sz - 25, "JaffaSerpentM", 2), (sx, sz - 34, "JaffaSerpentH", 1)])
    m.zone("AtHub", y.spot(link[4], 0, 1), 4)
    m.foes("AtHub", "HubClear", [(*P(west[2], 0), "JaffaSerpentM", 2), (*at_(hub, 315, 6), "JaffaSerpentL", 2)])
    m.zone("AtGen", y.spot(west[-2], 0, 1), 4)
    m.foes("AtGen", "GenClear", [(*at_(gen, 300, 15), "JaffaSerpentL", 2), (*at_(gen, 240, 15), "JaffaSerpentM", 1)])
    m.foes("GenWave1", "Gen1Clear", [(*at_(gen, 110, 16), "JaffaSerpentM", 2), (*at_(gen, 70, 16), "JaffaSerpentL", 2)])
    m.foes("GenWave2", "Gen2Clear", [(*at_(gen, 100, 15), "JaffaSerpentH", 1), (*at_(gen, 80, 15), "JaffaSerpentM", 2), (*at_(gen, 200, 15), "JaffaSerpentL", 2)])
    m.foes("HubWave", "HubWaveClear", [(*at_(hub, 40, 6.5), "JaffaSerpentM", 2), (*at_(hub, 140, 6.5), "JaffaSerpentL", 2)])
    m.foes("Ambush", "FirstWave", [(*P(east[-2], -1.5), "JaffaSerpentM", 2), (*P(east[-3], 1.5), "JaffaSerpentL", 2)])
    m.foes("Second", "CoreClear", [(*P(east[-2], 1.5), "JaffaSerpentH", 1), (*P(east[-3], -1.5), "JaffaSerpentM", 2), (*P(east[-4], 0), "JaffaSerpentL", 2)])
    m.zone("AtGallery", y.spot(north[5], 0, 1), 4)
    m.foes("AtGallery", "GalleryClear", [(*P(north[12], -1.5), "JaffaSerpentM", 2), (*P(north[14], 1.5), "JaffaSerpentH", 1)])
    m.zone("AtBridge", y.spot(north[-1], 0, 1), 4)
    m.foes("AtBridge", "BridgeClear", [(*at_(bridge, 0, 4), "Jaffa_Captain", 1), (*at_(bridge, 300, 9), "JaffaSerpentH", 1), (*at_(bridge, 60, 9), "JaffaSerpentH", 1), (*at_(bridge, 250, 8), "JaffaSerpentM", 2)])
    m.supply((sx + 11, sz - long_ + 3), P(west[-1], 2.4, 4), P(east[-1], -2.4, 3), P(north[4], 2.2))
    # ---- what is to be done
    crew, ask, helm = (sx, 1, mid[0][1] + 2.2), y.spot((core, 270), 0, -1.4, 3.8), y.spot((bridge, 0), 0, 1, 6.7)
    m.goal("MO_Crew", "Find the crew of the Sleipnir", crew, True)
    m.goal("MO_Archive", "Ask the archive in the computer core", ask)
    m.goal("MO_Hold", "Hold the core until the archive has answered", ask)
    m.goal("MO_Bridge", "Take back the bridge", helm)
    m.goal("MO_Helm", "Wake the crew from the helm", helm)
    m.use("Archive_", "Asked", ask)
    m.use("Helm_", "Helmed", helm)
    m.music("M01", "1", 28)
    m.story(rest(2), say("Carter", "The Sleipnir has not answered Thor in nine days, sir. Its archive should know where the other pieces went."),
            say("Teal'c", "This ship runs on its reserve. And we are not the first to board it."), wait("AtWay"), m.mood(True), wait("WayClear"), m.mood(False),
            say("Daniel", "Anubis' Jaffa. He wants what the archive knows, the same as we do."), wait("AtStasis"), m.mood(True), wait("StasisClear"), m.mood(False), fire("MO_Crew"),
            say("Carter", "The crew is alive, sir, in stasis. But the pods feed on what is left of the reserve. Without the generator they have hours."),
            say("Daniel", "And the archive is as dark as the rest."), fire("DoorHub", *("MO_" + name for name, _ in conduits)), save("The sleeping crew"),
            wait("AtGen"), say("Teal'c", "Three conduits feed the generator. The Jaffa have pulled them all."), wait("PowerOn"), fire("Power"), [m.act("SetHidden", HideActorTag="PowerOn", bHidden=False)],
            m.mood(True), say("Carter", "Main power! The pods draw from the generator again."), fire("DoorCore", "MO_Archive", "Archive_", "HubWave"), save("Main power"),
            wait("Asked"), fire("MO_Archive", "MO_Hold", "Ambush"), say("Daniel", "It is searching. This will take a moment."), wait("FirstWave"), rest(3), fire("Second"),
            say("Teal'c", "More of them come!"), wait("CoreClear"), fire("MO_Hold"), m.mood(False),
            say("Daniel", "Here it is: a frozen world, and a temple of the Ancients in its mountains. The second piece is there."),
            say("Carter", "Sir, someone is working at the helm. If the Jaffa break its lock, this ship and its crew belong to Anubis."), fire("DoorBridge", "MO_Bridge"), save("The archive's answer"),
            wait("AtBridge"), m.mood(True), wait("BridgeClear"), m.mood(False), fire("MO_Bridge", "MO_Helm", "Helm_"), wait("Helmed"), fire("MO_Helm"),
            say("Carter", "The ship is waking its crew. Thor will hear from them within the hour."), say("Daniel", "Then we have a temple to find."), rest(2), [m.act("ChangeLevel", URL="M04A")])
    print("  hub %s, generator %s, core %s, bridge %s" % tuple("(%.1f, %.1f)" % p for p in (hub, gen, core, bridge)))
    if os.environ.get("SG1_SPOTS"):
        VIEWS.clear()
        view(((0, 0), 0), along=-6)
        view(((0, 0), 200), along=-5)
        view(way[1])
        view(way[6], turn=-35)
        view(way[14], turn=30)
        view(((sx, sz), 0), along=2, y=2.2)
        view(((sx + 4.6, sz - 16), 60), y=2.0, pitch=-12)
        view(((sx - 11, sz - long_ + 5), 140), y=4.5, pitch=-10)
        view((hub, 0), along=-10, y=2.4, pitch=-4)
        view((hub, 30), along=-4.6, y=2.3, pitch=-6)
        view((hub, 140), along=-9, y=2.6, pitch=-6)
        view(west[6])
        view((gen, 270), along=-18, y=2.4, pitch=4)
        view((gen, 200), along=-17, y=3.5, pitch=-14)
        view((gen, 300), along=9.8, y=1.8)
        view((core, 90), along=-15, y=2.4, pitch=2)
        view((core, 20), along=-13, y=3.2, pitch=-14)
        view(north[5])
        view(north[9], turn=-60)
        view((bridge, 0), along=-13, y=2.4, pitch=4)
        view((bridge, 205), along=-9, y=2.2, pitch=2)
    if os.environ.get("SG1_SPOTS"):
        with open(os.environ["SG1_SPOTS"], "w", encoding="utf-8") as fh:
            json.dump([[round(v, 3) for v in q] for q in VIEWS], fh)
