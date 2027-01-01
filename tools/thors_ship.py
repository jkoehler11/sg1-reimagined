#!/usr/bin/env python3
"""Mission 1, Replicator Attack: content/M01A, Thor's ship, made by tools/newmissions.py (which names the map and writes it).

The disc names this mission but has no map for it, only single pieces of the ship, the Replicators, sounds and music. Rooms, fights and words are a design of our own:
the hall with the platform of the beam, a bending way to the round stasis chamber with its pod, the core in the west (a shaft with a column of golden light), the
hold in the east, a gallery of glass, the engine room with four generators, where the queen has her nest, and the bridge with its throne and its great round window.
How it is built and lit follows the show. The hall must stay where it is: three later talks stand in it (prototype/talk_scenes.gd, SHIP). tools/asgard_rooms.py has
the rooms and what stands in them, tools/shipskin.py the surfaces, tools/replicators.py what lives here. North is -z.
"""
import json
import math
import os

import asgard_console
import asgard_rooms as rooms
from asgard_rooms import HIGH, WIDE, hull, round_hull
from shipyard import Turtle, Yard, ahead, join
from silent_ship import SKINS, VIEWS, at_, lamps, view

def plan(m):
    y = Yard(m)
    m.skins = SKINS
    m.more["ambient"] = [0.60, 0.56, 0.66, 0.92]                    # dark, with a little violet in it: the rooms light themselves
    y.space((-420, 440), (-660, 230), -170, 260, world="", pictures={"w": "M01b_lite_space", "n": "M01b_lite_moon"})      # what the windows look out on: the Earth in the west
    say, fire, wait, rest = m.say, m.fire, m.wait, m.rest
    save = lambda words: [m.act("SaveGame", SaveDescription=words)]      # noqa: E731
    console = lambda x, z, h, which: asgard_console.stand(m, (x, 0, z), h, which % 3)      # noqa: E731
    P = lambda st, x=0.0, along=0.0: (lambda q: (q[0], q[2]))(y.spot(st, x, 0, along))      # noqa: E731
    # ---- the hall where they arrive
    r = math.hypot(10.59, WIDE)                                     # so that the way begins 10.24 m north of the middle
    doors = rooms.rotunda(y, "Hall", (0, 0), r, 6.4, 9.6, [0, 180], lambda h: "ship" if abs(h - 270) < 12 else "chart" if abs(h - 90) < 12 else "niche" if 100 < h < 260 else "tubes", wide=4.4, eye=0.2)
    m.start(5)
    t = Turtle(*doors[180])
    tunnel = t.go(5.12)
    rooms.way(y, "Tunnel", tunnel, light=False)
    rooms.bulkhead(d := rooms.Draw(y, "TunnelEnd").at(tunnel[-1]), (WIDE, HIGH), None, rooms.STEEL, base=rooms.TRIM)
    d.done()
    rooms.beam_platform(y, tunnel[0])
    for x, h in ((-6.6, 285), (6.6, 75)):
        console(x, -3.4, h, int(x > 0))
    lamps(m, (0, 0), 6.5, 4.6, 5, 210, power=False, hue=14, pale=175)
    m.lamp((0, 6.8, 0), 240, 56, 165, 190)
    # ---- the first way
    t = Turtle((0, -10.24), 0)
    way = t.go(15.36)
    way_bend = join(t.turn(40, 24), t.turn(-40, 24))
    way_end = t.go(20.48)
    rooms.way(y, "WayA", join(way, way_bend, way_end), ("tubes", "tubes", "left", "tubes", "plain"))
    # ---- the crossing is the stasis chamber: a pod in its middle, a blue window behind it, panels of warm light round it
    mid = Yard.middle(way_end[-1], 15.0, WIDE)
    doors = rooms.rotunda(y, "Stasis", mid, 15.0, 6.6, 12.0, [180, 270, 90], lambda h: "niche" if 110 < h < 250 else "tubes", windows=[(-46, 46, 6.0)], eye=0.14)
    round_hull(y, mid, 15.0, 12.0, [180, 270, 90])
    rooms.pod(y, (mid, 90), size=1.25)
    for x, z, h in ((-7.4, -7.6, 60), (7.4, -7.6, 120)):              # two more, open and empty
        rooms.pod(y, ((mid[0] + x, mid[1] + z), h), open_=True)
    console(mid[0] - 0.2, mid[1] + 2.5, 0, 0)
    console(mid[0] + 1.9, mid[1] - 2.3, 200, 1)
    console(mid[0] - 9.6, mid[1] + 6.2, 235, 2)
    console(mid[0] + 9.6, mid[1] + 6.2, 125, 0)
    m.lamp((mid[0], 4.6, mid[1] + 1.5), 330, 48, 22, 185)
    lamps(m, mid, 10.5, 3.6, 6, 170, power=False, hue=18, pale=140)
    m.lamp((mid[0], 4.4, mid[1] - 10.5), 330, 58, 172, 40)
    # ---- west: the core, round which they have to go
    t = Turtle(*doors[270])
    west = t.go(15.36)
    west_bend = t.turn(90, 14)
    west_end = t.go(20.48)
    rooms.way(y, "WayW", join(west, west_bend, west_end), ("tubes", "left", "tubes"))
    px, gen = Yard.middle(west_end[-1], 21.0, WIDE)
    rooms.rotunda(y, "Core", (px, gen), 21.0, 10.0, 24.0, [180], lambda h: "ship" if abs(h - 90) < 9 or abs(h - 270) < 9 else "chart" if h < 9 or h > 351 else "tubes" if int(h / 13) % 2 else "red", wide=5.0, hole=11.0, eye=0.2, eye_stuff=rooms.CORE, rib=0.8)
    round_hull(y, (px, gen), 21.0, 24.0, [180], pit=(11.0, 14.0))
    rooms.shaft(y, (px, gen), 11.0, 14.0)
    rooms.rail(y, (px, gen), 11.35)
    rooms.core(y, (px, gen), -14.0, 23.9, 1.5, 21.0)
    for h, up, bright, reach in ((45, 5, 230, 64), (135, 5, 230, 64), (225, 5, 230, 64), (315, 5, 230, 64), (0, 13, 230, 64), (180, 13, 230, 64)):      # the glow of the column on everything round it
        at = at_((px, gen), h, 6.5)
        m.lamp((at[0], up, at[1]), bright, reach, 28, 120)
    for h in (90, 270):
        at = at_((px, gen), h, 17.0)
        m.lamp((at[0], 3.4, at[1]), 230, 46, 8, 150)
    m.lamp((px, -5, gen + 5), 220, 56, 120, 90)
    for n, x in enumerate((-18.6, 18.6)):                             # one works the core from two consoles, which face each other across the shaft
        console(px + x, gen, 90 if x < 0 else 270, n)
        console(px + x, gen - 3.0, 100 if x < 0 else 260, n + 1)
        m.actor("SGUseTrigger", at=(px + x * 0.96, 1, gen), Tag="Use%d" % n, Event="Power%d" % n, bTriggerOnceOnly=True, CollisionRadius=170, CollisionHeight=100)
    # ---- east: the hold
    t = Turtle(*doors[90])
    east = t.go(12.8)
    east_bend = join(t.turn(50, 18), t.turn(-50, 18), t.turn(-90, 14))
    east_end = t.go(12.8)
    rooms.way(y, "WayE", join(east, east_bend, east_end), ("tubes", "tubes", "right", "plain"))
    rooms.gate(y, east[3], "DoorHold")
    (hx, hz), high = t.at, 17.92
    hold = hz - 32.0
    rooms.hall(y, "Hold", (t.at, 0), 64.0, 28.16, high, 6)
    hull(y, (hx - 28.16, hx + 28.16), (hz - 64.0, hz), high, [("s", hx), ("n", hx)])
    rooms.crane(y, (t.at, 0), 28.16, high, 26.0)
    for i in range(1, 5):                                           # shelves between the arches, on both sides
        for s in (-1, 1):
            rooms.rack(y, ((hx + s * 23.6, hz - (i + 0.5) * 64.0 / 6), 0 if s > 0 else 180))
    lanes = (("cases", "low", "tall"), ("capsules", "low", "cases"), ("tall", "low", "capsules"), ("cases", "low", "tall"))
    for row, stacks in zip((21.0, 7.5, -6.0, -17.5), lanes):           # three rows of stacks with lanes between them; the middle one is low
        for x, what in zip((-11.5, 0.0, 11.5), stacks):
            if x or row not in (21.0,):
                rooms.cargo(y, ((hx + x, hold + row), 0), what)
    for x in (-3.0, 0, 3.0):
        console(hx + x, hold - 24.4 + abs(x) * 0.2, x * 6, int(x + 4))
    for dz in (-24, -8, 8, 24):
        m.lamp((hx, 7.5, hold + dz), 420, 70, 165, 200)
        for x in (-18.0, 18.0):
            m.lamp((hx + x, 6.5, hold + dz), 260, 56, 6 if dz in (-8, 24) else 24, 170)
    # ---- the gallery: a long bow with glass on both sides
    t = Turtle((hx, hz - 64.0), 0)
    out = t.go(12.8)
    bow = t.turn(-70, 55)
    low = t.turn(70, 20)
    in_ = t.go(12.8)
    rooms.way(y, "Gallery", join(out, bow, low, in_), ("sky",))
    rooms.gate(y, out[3], "DoorGallery")
    # ---- the engine room: four generators round an open middle. This is where the queen has settled
    (nx, nz), high = t.at, 21.76
    nest = nz - 33.28
    rooms.hall(y, "Engines", (t.at, 0), 66.56, 33.28, high, 6, side="red", stripes=False)
    hull(y, (nx - 33.28, nx + 33.28), (nz - 66.56, nz), high, [("s", nx), ("n", nx)])
    d = rooms.Draw(y, "Engines")
    for x in (-19, 19):
        for dz in (-17.5, 17.5):
            at = (nx + x, nest + dz)
            rooms.generator(y, (at, 0))
            m.lamp((nx + x * 0.60, 5.0, nest + dz * 0.60), 330, 62, 125, 160)
            s, e = math.copysign(1, x), math.copysign(1, dz)
            d.at((at, 0))                                           # a pipe from each to the coupler before it, along the floor
            d.tube(rooms.STEEL, [(-s * 6.6, 0.35, e * 3.6), (-s * 8.4, 0.35, e * 5.4), (-s * 10.4, 0.35, e * 8.0)], 0.30, 10, solid=True)
            rooms.coupler(y, ((nx + s * 8.0, nest + e * 9.0), 0))
            console(at[0] - s * 8.2, at[1] - e * 1.0, 90 * s, int(x + dz) % 3)
    d.at(((nx, nest), 0))
    d.lathe(rooms.DISC, [(4.6, 0.015), (0.0, 0.015)], sides=60, whole=True)
    d.lathe(rooms.STEEL, [(4.9, 0.0), (4.9, 0.03), (4.6, 0.03), (4.6, 0.015)], sides=60)
    d.done()
    for x, dz in ((0, 24), (-25.5, 0), (25.5, 0), (0, -23)):
        rooms.coupler(y, ((nx + x, nest + dz), 0))
    for dz in (-24, 0, 24):
        m.lamp((nx, 7.5, nest + dz), 430, 72, 165, 200)
    for x in (-28, 28):
        for dz in (-27, 0, 27):
            m.lamp((nx + x, 6, nest + dz), 270, 58, 6, 140)
    # ---- to the bridge
    t = Turtle((nx, nz - 66.56), 0)
    first = t.go(12.8)
    last_bend = join(t.turn(-30, 30), t.turn(30, 30))
    last = t.go(10.24)
    rooms.way(y, "WayB", join(first, last_bend, last), ("tubes", "window"))
    rooms.gate(y, first[3], "DoorBridge")
    bridge = Yard.middle(last[-1], 18.0, WIDE)
    rooms.rotunda(y, "Bridge", bridge, 18.0, 12.2, 17.0, [180], lambda h: "ship" if abs(h - 270) < 9 else "chart" if abs(h - 90) < 9 else "steel", wide=5.4, eye=0.12, rib=0.6)
    round_hull(y, bridge, 18.0, 17.0, [180])
    rooms.great_window(y, ((bridge[0], bridge[1] - 16.5), 0), 5.3, 5.7)
    rooms.throne(y, (bridge, 0))
    for x, dz, h in ((-2.7, -2.4, 40), (2.7, -2.4, 320), (-9.8, -7.2, 315), (9.8, -7.2, 45)):      # two that the one in the throne can reach, two at the walls
        console(bridge[0] + x, bridge[1] + dz, h, int(x + 10))
    lamps(m, bridge, 12.5, 5.6, 6, 230, power=False, hue=12, pale=160)
    m.lamp((bridge[0], 7.5, bridge[1] + 3), 300, 62, 165, 175)
    helm = (bridge[0] - 2.4, 1, bridge[1] - 1.9)
    # ---- who waits where: small ones come in swarms, and the last of all swarms of a place calls the next step
    R = "Replicator"
    swarm = lambda tag, done, *where: m.foes(tag, done, [(*at, R, n) for at, n in where])      # noqa: E731
    m.zone("SwarmA", y.spot(way[4], 0, 1), 4)
    swarm("SwarmA", "WayClear", (P(way_bend[6]), 9))
    m.zone("AtWayEnd", y.spot(way_bend[-3], 0, 1), 4)
    swarm("AtWayEnd", "WayEndClear", (P(way_end[-2]), 8))
    m.zone("AtCross", y.spot(way_end[-1], 0, 1), 4)
    swarm("AtCross", "CrossClear", (at_(mid, 300, 11), 8), (at_(mid, 60, 11), 8))
    m.zone("AtWest", y.spot(west[3], 0, 1), 4)
    swarm("AtWest", "WestClear", (P(west_end[2]), 9))
    m.zone("SwarmB", y.spot(west_end[-1], 0, 1), 5)
    swarm("SwarmB", "PowerClear", ((px - 11, gen - 12), 8), ((px + 11, gen - 12), 8))
    swarm("Power0", "Power0Clear", ((px + 11.5, gen + 11.5), 9))
    swarm("Power1", "Power1Clear", ((px - 11.5, gen + 11.5), 9))
    m.actor("Counter", at=(0, 0, 0), Tag="PowerCount", Event="PowerDone", NumToCount=2)
    swarm("PowerDone", "BackClear", (at_(mid, 330, 11), 10))         # they come for him at the crossing
    m.zone("AtEast", y.spot(east_bend[4], 0, 1), 4)
    swarm("AtEast", "EastClear", (P(east_bend[-4]), 10))
    m.zone("AtHold", y.spot(east_end[-1], 0, 1), 5)
    swarm("AtHold", "HoldClear", ((hx - 17.5, hold - 8), 8), ((hx + 17.5, hold - 9), 8))
    swarm("HoldWave1", "Hold1Clear", ((hx - 18, hold + 26), 9), ((hx + 18, hold + 26), 9))
    swarm("HoldWave2", "Hold2Clear", ((hx - 18, hold - 27), 8), ((hx + 18, hold - 27), 8), ((hx, hold + 27), 8))
    m.zone("AtGallery", y.spot(bow[3], 0, 1), 4)
    swarm("AtGallery", "GalleryHalf", (P(bow[14]), 10))
    m.zone("AtGalleryMid", y.spot(bow[15], 0, 1), 4)
    swarm("AtGalleryMid", "GalleryClear", (P(in_[1]), 10))
    m.zone("QueenComes", y.spot(in_[-1], 0, 1, 3), 5)
    m.swarm("QueenComes", (nx, 0.3, nest - 14), 1, dead="QueenDead", cls="ReplicatorQueen")
    swarm("QueenComes", "NestHalf", ((nx - 21, nest + 4), 8), ((nx + 21, nest + 4), 8))
    swarm("QueenMore", "NestClear", ((nx - 8, nest - 28), 9), ((nx + 8, nest - 28), 9))
    swarm("QueenLast", "NestOver", ((nx - 28.5, nest + 6), 8), ((nx + 28.5, nest + 6), 8))
    m.zone("AtBridge", y.spot(last[-1], 0, 1), 4)
    swarm("AtBridge", "BridgeClear", (at_(bridge, 300, 13), 8), (at_(bridge, 60, 13), 8))
    m.supply(at_(mid, 205, 11), P(west_end[-2], 2.2), (px + 9, gen + 14.5), P(east_end[1], -2.2), (hx - 5, hold + 28), (hx + 5, hold - 27), P(in_[2], 2.2), (nx - 6, nest + 30), (nx + 6, nest - 30), P(last[1], 2.2))
    m.actor("ShotgunPickup", at=(at_(mid, 155, 11)[0], 0.3, at_(mid, 155, 11)[1]), Tag="ShotgunPickup")      # what helps best against them
    # ---- what is to be done
    lock = (hx, 1, hold - 22.8)
    for tag, words, at, on in (("Power0", "Wake the core from the console on its left side", (px - 18, 1, gen), True), ("Power1", "Wake the core from the console on its right side", (px + 18, 1, gen), True)):
        m.actor("MissionObjective", at=at, Tag=tag, ObjectiveName=words, bIsActive=on, ObjectiveCompleteEvent="PowerCount")
    m.goal("MO_Lock", "Open the way north from the console in the hold", lock)
    m.goal("MO_Hold", "Hold out until the way is open", lock)
    m.goal("MO_Nest", "Follow the gallery to the engine room", y.spot(in_[-1], 0, 1))
    m.goal("MO_Queen", "Destroy the Replicator queen", (nx, 1, nest))
    m.goal("MO_Controls", "Reach the ship's controls", helm)
    m.use("Lock_", "LockAsked", lock)
    m.use("UseControls", "Controls", helm)
    m.music("M01", "1", 28)
    # What is only said or heard has scripts of its own: the story must not wait for a small one that hangs somewhere.
    m.script("Moods", wait("SwarmA") + m.mood(True) + wait("CrossClear") + m.mood(False) + wait("SwarmB") + m.mood(True) + wait("BackClear") + m.mood(False))
    m.script("AtTheCrossing", wait("AtCross") + rest(7) + say("Carter", "The doors to the east have no power. The core is to the west.") + save("The crossing"))
    m.script("AtTheGallery", wait("AtGallery") + m.mood(True))
    m.script("Reserves", wait("QueenComes") + rest(16) + fire("QueenMore") + rest(24) + fire("QueenLast"))
    m.story(rest(2), say("Carter", "They have been eating this ship from the inside, sir. Every plate they take becomes more of them."), wait("PowerDone"), fire("DoorHold", "MO_Lock", "Lock_"),
            say("Teal'c", "The way to the hold is open. And they have heard it."), save("Power for the ship"), wait("LockAsked"), m.mood(True), fire("MO_Lock", "MO_Hold", "HoldWave1"),
            say("Carter", "It needs a minute, sir. Keep them off me!"), rest(13), fire("HoldWave2"), rest(24), fire("MO_Hold", "DoorGallery", "MO_Nest"), m.mood(False),
            say("Carter", "That's it. The gallery runs round to the engine room."), save("The hold"), wait("QueenComes"), m.mood(True), fire("MO_Nest", "MO_Queen"),
            say("Daniel", "That is where they all come from."), say("Teal'c", "Her armour is weakest in front, O'Neill."), wait("QueenDead"), m.mood(False),
            fire("MO_Queen", "DoorBridge", "MO_Controls", "UseControls"), save("The queen is dead"), wait("AtBridge"), m.mood(True), wait("Controls"), fire("MO_Controls"), [m.act("ChangeLevel", URL="M02A")])
    print("  crossing %s, core %s, hold %s, nest %s, bridge %s" % tuple("(%.1f, %.1f)" % p for p in (mid, (px, gen), (hx, hold), (nx, nest), bridge)))
    if os.environ.get("SG1_SPOTS"):
        VIEWS.clear()
        view(((0, 0), 0), along=-6)
        view(((0, 0), 200), along=-6)
        view(way[2])
        view(way_bend[3])
        view((mid, 0), along=-10, y=2.2)
        view((mid, 215), along=-7, x=2, y=2.0, pitch=-4)
        view(west_bend[2])
        view(((px, gen), 0), along=-17.5, y=2.2, pitch=6)
        view(((px, gen), 300), along=-15, y=2.0, pitch=-8)
        view(east[1])
        view(((hx, hold), 0), along=-29, y=2.2)
        view(((hx - 6, hold + 14), 30), y=1.7)
        view(((hx + 17, hold - 24), 320), y=5.5, pitch=-10)
        view(bow[4])
        view(bow[14], turn=35)
        view(((nx, nest), 0), along=-30, y=2.4)
        view(((nx + 24, nest + 2), 300), y=5, pitch=-8)
        view(first[1])
        view((bridge, 0), along=-14, y=2.2, pitch=4)
        view((bridge, 210), along=-8, y=2.0)
        with open(os.environ["SG1_SPOTS"], "w", encoding="utf-8") as fh:
            json.dump([[round(v, 3) for v in s] for s in VIEWS], fh)
