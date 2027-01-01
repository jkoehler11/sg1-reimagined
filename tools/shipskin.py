#!/usr/bin/env python3
"""Surfaces for the Asgard ship of mission 1: content/hd/M01Tex.utx.NAME_c.png and _n.png.

    .venv/bin/python tools/shipskin.py [--side 2048] [--out content/hd] [NAME ...]

The disc has the shapes of the ship, but the package with its pictures is empty. These are a design of our own, made only from what the names of the
materials say (plates, ribs, grooves, tubes, glass): brushed metal in wide smooth panels, each with a frame set into it, warm copper inlays and cold strips of light.
Each repeats without a seam. `_lite_` in a name makes the game let it glow. The M03_ ones are for the ship of mission 3 (tools/newmissions.py):
smooth pearl panels, graphite, dark floors that mirror, and what its windows look out on. The M01b_ ones are for Thor's ship (tools/thors_ship.py), after how
the show lights and builds it: a black floor like a mirror, dark red walls in fine flutes, arches of metal tiles, brushed steel with red bands, copper, and light
in thin tubes, in niches and in the column of the core. No surface has writing on it: runes looked wrong here.
What is cut into the consoles is laid out in tools/asgard_console.py.
"""
import argparse
import os
import zlib
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import room
import asgard_console as console

PALE, STEEL, DARK, BLUE = (0.50, 0.56, 0.62), (0.34, 0.39, 0.45), (0.11, 0.13, 0.16), (0.16, 0.27, 0.40)
# The ship of mission 3 (tools/newmissions.py): pearl panels, graphite, and light that is violet, white, amber or cyan.
PEARL, GRAPHITE, SLATE = (0.47, 0.49, 0.58), (0.085, 0.09, 0.125), (0.17, 0.18, 0.235)
VIOLET, WHITE, AMBER, CYAN = (0.55, 0.34, 1.0), (0.72, 0.84, 1.0), (1.0, 0.50, 0.12), (0.25, 0.85, 1.0)
M03 = """M03_hull_SS M03_hull_dark_S M03_rib_S M03_deck_S M03_deck_dark_S M03_ceil_S M03_glass_S M03_lite_violet M03_lite_white M03_lite_amber M03_lite_cyan
 M03_lite_crystal M03_lite_space M03_lite_stars M03_lite_holo M03_lite_pod M03_lite_ring M03_lite_console M03_lite_stone M03_stone_S M03_lite_world""".split()

M01B = """M01b_flutes_S M01b_red_S M01b_deck_S M01b_tiles_S M01b_trim_S M01b_steel_S M01b_copper_S M01b_glass_violet_S M01b_case_yellow_S M01b_case_dark_S M01b_lite_tube
 M01b_lite_niche M01b_lite_band M01b_lite_core M01b_lite_rim M01b_lite_disc M01b_lite_dome M01b_lite_earth M01b_lite_schema M01b_lite_chart M01b_lite_sconce M01b_lite_seam M01b_lite_space M01b_lite_moon""".split()
RED = (0.235, 0.020, 0.026)


def noise(n, seed, power, stretch=(1, 1)):
    """Cloudy noise that repeats, from -1 to 1. A stretch makes it brushed."""
    rng = np.random.default_rng(seed)
    y, x = np.fft.fftfreq(n)[:, None] * n, np.fft.rfftfreq(n)[None] * n
    f = np.sqrt((x * stretch[0]) ** 2 + (y * stretch[1]) ** 2)
    f[0, 0] = 1
    a = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((n, n)).astype(np.float32)) / f ** power, (n, n))
    return np.clip(a / (3 * a.std()), -1, 1).astype(np.float32)


def seam(d, wide):
    """How deep a seam is at a distance from its middle."""
    return np.clip(1 - np.abs(d) / wide, 0, 1)


def grid(n):
    a = (np.arange(n, dtype=np.float32) + 0.5) / n
    return np.meshgrid(a, a)


def near(a, step):
    """Distance to the nearest multiple of a step."""
    return np.abs((a / step + 0.5) % 1 - 0.5) * step


def plates(n, seed, across, up, wave=0.0):
    x, y = grid(n)
    x2 = x + wave * np.sin(2 * np.pi * y)
    row = np.floor(y * up)
    x2 = x2 + (row % 2) * 0.5 / across
    gap = np.maximum(seam(near(x2, 1 / across), 0.004), seam(near(y, 1 / up), 0.004))
    which = (np.floor(x2 * across) % across + across * (row % up)).astype(int)
    tone = np.random.default_rng(seed).uniform(-1, 1, across * up + 1)[which]
    return gap, tone.astype(np.float32)


# name: (kind, colour, more). What is not named here is taken by the part of the name that fits.
KINDS = [("m01b_flutes", "flutes", RED), ("m01b_red", "lacquer", RED), ("m01b_deck", "mirror", (0.105, 0.108, 0.128)), ("m01b_tiles", "tiles", (0.47, 0.47, 0.50)), ("m01b_trim", "lacquer", (0.125, 0.130, 0.155)),
         ("m01b_steel", "steel", (0.44, 0.46, 0.53)), ("m01b_copper", "lacquer", (0.52, 0.20, 0.10)), ("m01b_glass_violet", "glass", (0.34, 0.26, 0.85)), ("case_yellow", "case", (0.60, 0.37, 0.055)),
         ("case_dark", "case", (0.115, 0.125, 0.150)), ("lite_tube", "lamp", (1.0, 0.76, 0.72)), ("lite_niche", "niche", (1.0, 0.70, 0.44)), ("lite_band", "band", (0.95, 0.075, 0.06)), ("lite_core", "core", (1.0, 0.78, 0.42)),
         ("lite_rim", "dashes", (1.0, 0.86, 0.36)), ("m01b_lite_space", "space", WHITE), ("lite_moon", "space", WHITE), ("lite_disc", "circuit", (0.16, 0.78, 0.66)), ("lite_dome", "dusk", (0.13, 0.14, 0.95)), ("lite_earth", "earth", WHITE), ("lite_schema", "screen", WHITE), ("lite_chart", "screen", WHITE),
         ("lite_sconce", "lamp", (1.0, 0.62, 0.26)), ("lite_seam", "lamp", (0.50, 0.68, 1.0)),
         ("m03_glass", "glass", (0.20, 0.22, 0.42)), ("m03_hull_dark", "panel", GRAPHITE), ("m03_hull", "panel", PEARL), ("m03_rib", "rib", SLATE), ("m03_deck_dark", "floor", GRAPHITE),
         ("m03_deck", "floor", SLATE), ("m03_ceil", "ceiling", GRAPHITE), ("lite_violet", "lamp", VIOLET), ("lite_white", "lamp", WHITE), ("lite_amber", "lamp", AMBER), ("lite_cyan", "lamp", CYAN),
         ("lite_crystal", "crystal", WHITE), ("lite_space", "space", WHITE), ("lite_world", "space", WHITE), ("lite_stars", "space", WHITE), ("lite_holo", "holo", CYAN), ("lite_pod", "pod", CYAN),
         ("lite_ring", "ring", WHITE), ("m03_lite_console", "console", (0.33, 0.30, 0.22)), ("lite_stone", "stone", (0.42, 0.44, 1.0)), ("m03_stone", "resin", (0.95, 0.86, 0.74)), ("glass", "glass", BLUE), ("forcefield", "field", BLUE), ("lite", "light", BLUE), ("deck", "floor", STEEL), ("cables", "cables", DARK), ("wall_groves", "ribs", STEEL),
         ("wall_ribs", "ribs", STEEL), ("vents", "ribs", DARK), ("tube_dark", "smooth", DARK), ("tube_blue", "smooth", BLUE), ("tube_ducts", "bands", STEEL), ("tube_end", "bands", STEEL),
         ("tube", "bands", PALE), ("cladding_dark", "smooth", DARK), ("wall_silver", "smooth", PALE), ("rockwall", "rock", STEEL), ("console", "smooth", STEEL), ("table", "smooth", STEEL),
         ("throne", "smooth", STEEL), ("bed", "smooth", PALE), ("bridge", "panel", STEEL), ("frame", "panel", STEEL), ("asgard_wall", "inlay", PALE), ("door", "inlay", STEEL), ("", "panel", PALE)]


def screen(what, n):
    """A picture of light on the wall: dark red with fine upright lines, a frame, and in it the ship from the side or the worlds it passes. Marks are the stones' egg shapes, never letters."""
    s = n / 1000.0
    big = Image.new("RGB", (n, n), (0, 0, 0))
    d = ImageDraw.Draw(big)
    p = lambda *pts: [(x * s, y * s) for x, y in pts]      # noqa: E731
    w = max(1, round(2.2 * s))
    pale, green, hot = (150, 160, 165), (40, 215, 190), (255, 60, 48)
    if what == "ship":                                        # long hull, blunt bow on the left, tall engines on the right
        hull = [((60, 520), (120, 462), (330, 440), (560, 452), (700, 470), (930, 500), (770, 540), (560, 566), (300, 580), (120, 566), (60, 520)),
                ((120, 462), (180, 520), (120, 566)), ((330, 440), (360, 510), (300, 580)), ((560, 452), (580, 510), (560, 566)), ((180, 520), (360, 510), (580, 510), (770, 505)),
                ((590, 452), (600, 250), (690, 235), (705, 470)), ((720, 470), (735, 262), (815, 252), (825, 484)), ((600, 250), (735, 262)), ((690, 235), (815, 252)),
                ((600, 566), (615, 690), (690, 700), (700, 552)), ((600, 330), (705, 320), (825, 330)), ((598, 400), (705, 395), (825, 402)), ((200, 456), (230, 420), (420, 408), (470, 446))]
        for line in hull:
            d.line(p(*line), fill=pale, width=w)
        for x in range(150, 760, 24):                         # frames of the hull
            d.line(p((x, 470 + abs(x - 420) * 0.02), (x, 560 - abs(x - 420) * 0.03)), fill=(62, 68, 74), width=max(1, w // 2))
        d.line(p((190, 514), (700, 508)), fill=hot, width=round(9 * s))
        for x in (230, 350, 470, 600):
            d.ellipse(p((x - 42, 492), (x + 42, 532)), fill=green)
    else:                                                     # a sun, the ways round it, and where the ship is
        for r in (90, 165, 250, 345):
            d.ellipse(p((500 - r * 1.25, 510 - r * 0.62), (500 + r * 1.25, 510 + r * 0.62)), outline=(118, 126, 132), width=w)
        d.ellipse(p((472, 482), (528, 538)), fill=(255, 210, 130))
        for r, a, size, c in ((90, 40, 9, pale), (165, 200, 14, green), (250, 310, 20, (90, 130, 235)), (345, 130, 16, hot)):
            x, y = 500 + r * 1.25 * np.cos(np.radians(a)), 510 + r * 0.62 * np.sin(np.radians(a))
            d.ellipse(p((x - size, y - size), (x + size, y + size)), fill=c)
        d.line(p((500 + 250 * 1.25 * np.cos(np.radians(310)), 510 + 250 * 0.62 * np.sin(np.radians(310))), (800, 250), (930, 190)), fill=green, width=w)
    for y in (150, 850):                                      # the frame, and a row of eggs above and below
        d.line(p((20, y), (980, y)), fill=(215, 170, 170), width=w)
        for k in range(9):
            x, up = 90 + k * 103, 78 if y < 500 else 918
            d.ellipse(p((x - 15, up - 21), (x + 15, up + 21)), outline=(205, 175, 175), width=w)
            if k % 4 == 1:
                d.ellipse(p((x - 11, up - 16), (x + 11, up + 16)), fill=(190, 225, 235))
            if k < 8:
                d.line(p((x + 22, up), (x + 81, up)), fill=(120, 62, 64), width=w)
    a = np.asarray(big, np.float32) / 255
    soft = np.asarray(big.resize((n // 8, n // 8)).filter(ImageFilter.GaussianBlur(3)).resize((n, n), Image.BICUBIC), np.float32) / 255
    x, y = grid(n)
    base = np.where((np.abs(y - 0.5) < 0.35), 0.07 + 0.09 * (np.abs(near(x, 1 / 90)) < 0.0022), 0.30)
    return a * 0.95 + soft * 0.5 + base[..., None] * np.asarray((1.0, 0.07, 0.10), np.float32)


def make(job):
    name, n, out = job
    seed = zlib.crc32(name.encode())
    kind, colour = next((k, c) for word, k, c in KINDS if word in name.lower())
    x, y = grid(n)
    cloud, fine, brushed = noise(n, seed, 1.6), noise(n, seed + 1, 0.4), noise(n, seed + 2, 0.8, (0.06, 1.0))
    height, light, gloss = np.zeros((n, n), np.float32), 1 + 0.10 * cloud + 0.05 * brushed, 0.62 + 0.10 * cloud + 0.06 * brushed
    alpha = inlay = None
    if kind in ("plates", "inlay", "deck"):
        gap, tone = plates(n, seed, 2, 4 if kind == "plates" else 1 if kind == "inlay" else 2, 0)      # wide and straight: small bent plates looked like masonry
        height -= gap * 0.006
        light = light * (1 + 0.07 * tone) * (1 - 0.65 * gap)
        gloss += 0.05 * tone - 0.35 * gap
        if kind == "deck":                                    # small studs, so that feet have a hold
            stud = np.clip(1 - np.hypot(near(x, 1 / 32), near(y, 1 / 32)) * 32 / 0.28, 0, 1) ** 0.6
            height += stud * 0.0012
            light *= 1 + 0.10 * stud
            gloss -= 0.12
    if kind == "inlay":                                       # long copper lines that step from one height to the next, no writing
        step = 0.5 + 0.06 * np.sign(np.sin(2 * np.pi * x)) + 0.03 * np.sign(np.sin(6 * np.pi * x))
        line = np.maximum(seam(near(y - step, 1.0), 0.006), seam(near(y - step - 0.03, 1.0), 0.0025))
        height -= line * 0.003
        inlay = line
    elif kind == "panel":                                     # wide smooth panels, each with a frame set into it and one fine line across
        px, py = near(x, 0.5), near(y - 0.5, 1.0)
        gap = np.maximum(seam(px, 0.0022), seam(near(y, 1.0), 0.0022))
        frame = np.maximum(seam(np.abs(px) - 0.045, 0.0016) * (np.abs(py) < 0.455), seam(np.abs(py) - 0.455, 0.0016) * (px > 0.045))
        line = seam(near(y - 0.62, 1.0), 0.0012) * (px > 0.045)
        height -= gap * 0.006 + frame * 0.0015 + line * 0.001
        inner = (px > 0.045) & (np.abs(py) < 0.455)
        tone = np.random.default_rng(seed).uniform(-1, 1, 2)[(x * 2).astype(int) % 2]
        light = light * (1 + 0.035 * tone + 0.03 * inner - 0.05 * (0.5 - y)) * (1 - 0.7 * gap) * (1 - 0.35 * frame) * (1 - 0.3 * line)
        gloss = 0.74 + 0.05 * cloud + 0.04 * brushed - 0.4 * gap
    elif kind == "rib":                                       # the upright ribs of a ship that is grown more than built
        wave = np.abs(np.sin(np.pi * 8 * x)) ** 0.35
        band = seam(near(y, 0.25), 0.004)
        height += wave * 0.012 - band * 0.002
        light *= (0.30 + 0.70 * wave) * (1 - 0.3 * band)
        gloss = 0.66 + 0.08 * cloud
    elif kind == "floor":                                     # dark tiles that mirror the light, with a fine net and a line of six-sided studs
        gap = np.maximum(seam(near(x, 0.25), 0.0018), seam(near(y, 0.25), 0.0018))
        net = np.maximum(seam(near(x, 1 / 32), 0.0006), seam(near(y, 1 / 32), 0.0006)) * (np.abs(near(x - 0.125, 0.25)) < 0.03)
        height -= gap * 0.004 + net * 0.0008
        tone = np.random.default_rng(seed).uniform(-1, 1, 16)[((x * 4).astype(int) % 4) * 4 + (y * 4).astype(int) % 4]
        light = light * (1 + 0.05 * tone) * (1 - 0.6 * gap) * (1 - 0.25 * net)
        gloss = 0.80 + 0.05 * cloud - 0.35 * gap - 0.1 * net
    elif kind == "ceiling":
        wave = np.abs(np.sin(np.pi * 4 * y)) ** 0.25
        gap = seam(near(x, 0.5), 0.003)
        height += wave * 0.02 - gap * 0.004
        light *= (0.45 + 0.55 * wave) * (1 - 0.5 * gap)
        gloss = 0.5 + 0.1 * cloud
    elif kind == "lamp":                                      # light behind milky glass: even, a little brighter in the middle
        light, gloss = 1.05 + 0.25 * np.cos(2 * np.pi * (x - 0.5)) + 0.05 * cloud, 0.85 + 0 * x
    elif kind == "crystal":                                   # long facets that shine from within
        facet = np.abs(((x * 16) % 1) - 0.5) * 2
        flow = 0.5 + 0.5 * np.sin(2 * np.pi * (y * 3 + np.floor(x * 16) * 0.37))
        light, gloss = 0.22 + 0.75 * (1 - facet) ** 2 + 0.45 * flow * (1 - facet) + 0.1 * cloud, 0.9 + 0 * x
        height += (1 - facet) * 0.004
    elif kind == "pod":                                       # the still light of a stasis pod
        light, gloss = 0.35 + 0.8 * np.exp(-((y - 0.5) / 0.3) ** 2) + 0.1 * cloud, 0.9 + 0 * x
    elif kind == "ring":                                      # the rings of light on the floor of a transporter
        r = np.hypot(x - 0.5, y - 0.5) * 2
        light = 0.03 + 1.3 * (seam(r - 0.92, 0.02) + seam(r - 0.7, 0.012) + seam(r - 0.4, 0.008)) + 0.5 * np.exp(-(r / 0.25) ** 2)
        gloss = 0.85 + 0 * x
    elif kind == "holo":                                      # the ship from above, drawn in lines of light
        d = np.abs(x - 0.5)
        hull = (y > 0.08) & (y < 0.92) & (d < np.where(y < 0.3, 0.30, np.where(y < 0.42, 0.30 - (y - 0.3) * 1.9, 0.07 + 0.10 * (y > 0.7))))
        edge = np.clip(np.abs(np.gradient(hull.astype(np.float32), axis=0)) + np.abs(np.gradient(hull.astype(np.float32), axis=1)), 0, 1)
        for _ in range(3):
            edge = np.maximum(edge, np.roll(edge, 1, 0)); edge = np.maximum(edge, np.roll(edge, 1, 1))
        net = np.maximum(seam(near(x, 1 / 16), 0.0012), seam(near(y, 1 / 16), 0.0012))
        light, gloss = 0.03 + 1.3 * edge + 0.3 * net + 0.4 * hull * (0.6 + 0.4 * np.sin(2 * np.pi * y * 24)), 0.8 + 0 * x
    elif kind == "console":                                   # the sheet of a console: brushed bronze, and cut into it egg shapes, the lines between them and small dots
        sx, sy, cut = (x - 0.5) * console.SHEET, (1 - y) * console.SHEET, np.zeros((n, n), np.float32)
        place = lambda e: (console.EGGS[e[0]][1][e[1]], console.EGGS[e[0]][0])      # noqa: E731
        shapes = np.zeros((n, n), bool)

        def line(a, b, wide=0.0016):
            t = np.clip(((sx - a[0]) * (b[0] - a[0]) + (sy - a[1]) * (b[1] - a[1])) / ((b[0] - a[0]) ** 2 + (b[1] - a[1]) ** 2), 0, 1)
            return np.clip(1.5 - np.hypot(sx - a[0] - t * (b[0] - a[0]), sy - a[1] - t * (b[1] - a[1])) / wide, 0, 1)

        dot = lambda at, r: np.clip((r - np.hypot(sx - at[0], sy - at[1])) / 0.0008 + 0.5, 0, 1)      # noqa: E731
        for a, b in console.LINKS:
            cut = np.maximum(cut, line(place(a), place(b)))
        ends = []
        for a, low in console.DOWN:
            ends.append((place(a)[0], low))
            cut = np.maximum(cut, np.maximum(line(place(a), ends[-1]), dot(ends[-1], 0.007)))
        ends.sort()
        for (a, b), low in zip(zip(ends[::2], ends[1::2]), (0.11, 0.09, 0.11)):      # the lines meet in pairs near the front edge
            cut = np.maximum(cut, np.maximum(line((a[0], low), (b[0], low)), np.maximum(dot((a[0], low), 0.005), dot((b[0], low), 0.005))))
            cut = np.maximum(cut, np.maximum(line(a, (a[0], low)), line(b, (b[0], low))))
        for r, (_, places) in enumerate(console.EGGS):
            for k in range(len(places)):
                at = place((r, k))
                dx, dy = sx - at[0], sy - at[1]
                c = np.clip(dy / console.EGG[1], -1, 1)
                wide = console.EGG[0] * (1 - 0.24 * c)
                far = (np.hypot(dx / wide, dy / console.EGG[1]) - 1) * 0.042      # about the distance from the outline
                shapes |= far < 0
                cut = np.where(far < 0, 0, cut)
                cut = np.maximum(cut, np.clip(1.5 - np.abs(far) / 0.0026, 0, 1))
                if (r, k) in console.KEYS:
                    cut = np.maximum(cut, np.maximum(dot((at[0], at[1] - 0.017), 0.011), np.maximum(dot((at[0], at[1] + 0.017), 0.006), line((at[0], at[1] - 0.017), (at[0], at[1] + 0.017)))))
        brushed = noise(n, seed + 2, 0.35, (1.0, 0.02))                # fine and even: broad streaks look like wood
        height -= cut * 0.0012
        light = ((0.66 + 0.04 * cloud + 0.09 * brushed) * (0.75 + 0.45 * np.exp(-(((sy - 0.45) / 0.35) ** 2 + (sx / 0.42) ** 2))))[..., None] * (1 - cut[..., None]) * np.ones(3, np.float32)
        light = light + cut[..., None] * np.asarray((2.2, 2.35, 2.75), np.float32)
        gloss = 0.66 + 0.08 * brushed - 0.25 * cut
    elif kind == "stone":                                     # a stone in use: white within, blue-violet towards its edge
        r = np.hypot((x - 0.5) * 1.25, y - 0.55) / 0.5
        core = np.exp(-(r / 0.42) ** 2)
        light = np.asarray(colour, np.float32) * (0.55 + 0.12 * cloud)[..., None] + core[..., None] * np.asarray((0.75, 0.80, 0.55), np.float32)
        gloss, colour = 0.85 + 0 * x, (1.0, 1.0, 1.0)
    elif kind == "resin":                                     # a stone at rest: cream, polished, a little cloudy
        light, gloss = 0.95 + 0.12 * cloud, 0.80 + 0.04 * cloud
    elif kind == "flutes":                                    # fine upright flutes, a hand's breadth for two of them
        wave = np.abs(np.sin(np.pi * 64 * x)) ** 0.6
        height += wave * 0.0045
        light *= 0.34 + 0.66 * wave
        gloss = 0.60 + 0.08 * cloud + 0.12 * wave
    elif kind == "lacquer":                                   # smooth and polished, a seam every few steps
        gap = np.maximum(seam(near(x, 0.5), 0.0012), seam(near(y, 0.5), 0.0012))
        height -= gap * 0.003
        light = (1 + 0.16 * cloud) * (1 - 0.5 * gap)
        gloss = 0.84 + 0.05 * cloud - 0.3 * gap
    elif kind == "mirror":                                    # black and polished; one sees the lamps in it, and that people walk here
        gap = np.maximum(seam(near(x, 0.5), 0.0010), seam(near(y, 0.5), 0.0010))
        worn = np.clip(noise(n, seed + 3, 1.8, (1.0, 0.35)) * 1.4 - 0.1, 0, 1)
        height -= gap * 0.002
        light = (1 + 0.20 * cloud + 0.22 * worn) * (1 - 0.5 * gap)
        gloss = 0.93 - 0.10 * worn - 0.35 * gap
    elif kind == "tiles":                                     # long flat metal tiles in courses, each a little different
        gap = np.maximum(seam(near(y, 1 / 16), 0.0016), seam(near(x, 0.25), 0.0014))
        which = (np.floor(x * 4) % 4 + 4 * (np.floor(y * 16) % 16)).astype(int)
        tone = np.random.default_rng(seed).uniform(-1, 1, 64)[which]
        lie = (y * 16) % 1                                       # each lies a little over the next
        height -= gap * 0.004 - lie * 0.0012
        light = light * (1 + 0.10 * tone + 0.06 * (lie - 0.5)) * (1 - 0.82 * gap)
        gloss = 0.70 + 0.05 * tone + 0.05 * brushed - 0.45 * gap
    elif kind == "steel":                                     # brushed from top to bottom, with the broad soft streaks that light leaves on it
        up = noise(n, seed + 2, 0.5, (0.02, 1.0))
        broad = noise(n, seed + 4, 1.5, (0.12, 1.0))
        gap = seam(near(x, 0.5), 0.0014)
        height -= gap * 0.004
        light = (1 + 0.10 * up + 0.26 * broad) * (1 - 0.7 * gap)
        gloss = 0.74 + 0.05 * up + 0.10 * broad - 0.3 * gap
    elif kind == "case":                                      # one side of a case: a frame, ribs pressed into it, two latches
        ex, ey = np.minimum(x, 1 - x), np.minimum(y, 1 - y)
        edge = np.minimum(ex, ey)
        rim = (edge < 0.055).astype(np.float32)
        gap = seam(edge - 0.055, 0.006)
        ribs = np.clip(1 - np.abs(near(x - 0.0625, 0.125)) / 0.022, 0, 1) ** 0.5 * (ey > 0.13) * (ey < 0.40) * (ex > 0.09)
        lid = seam(y - 0.24, 0.006) * (ex > 0.02)
        latch = ((np.abs(np.abs(x - 0.5) - 0.25) < 0.035) & (np.abs(y - 0.24) < 0.055)).astype(np.float32)
        scratch = np.clip(noise(n, seed + 3, 0.9, (0.25, 1.0)) * 2.4 - 1.35, 0, 1)
        height += rim * 0.010 + ribs * 0.008 - gap * 0.006 - lid * 0.006 + latch * 0.012
        light = (0.82 + 0.12 * cloud + 0.20 * rim + 0.12 * ribs) * (1 - 0.6 * gap) * (1 - 0.7 * lid) * (1 - 0.55 * latch) * (1 + 0.5 * scratch * rim)
        gloss = 0.50 + 0.10 * cloud + 0.25 * latch - 0.2 * gap
    elif kind == "niche":                                     # a lit panel behind grained glass, brightest near its foot
        grain = noise(n, seed + 3, 0.25)
        lines = seam(near(x, 1 / 12), 0.0016)
        light, gloss = (0.40 + 0.42 * np.exp(-((y - 0.78) / 0.42) ** 2) - 0.10 * np.abs(x - 0.5)) * (1 + 0.09 * grain) * (1 - 0.35 * lines), 0.6 + 0 * x
    elif kind == "band":                                      # a red band, fluted, with light in it
        wave = np.abs(np.sin(np.pi * 64 * x)) ** 0.6
        light, gloss = 0.24 + 0.26 * wave + 0.05 * cloud, 0.7 + 0 * x
        height += wave * 0.004
    elif kind == "core":                                      # fire that stands: strands of it from the foot to the top
        strand = noise(n, seed + 3, 1.0, (0.10, 1.0))
        fine2 = noise(n, seed + 4, 0.6, (0.05, 1.0))
        heat = np.clip(0.72 + 0.42 * strand + 0.18 * fine2, 0, 1.4)
        light = np.asarray(colour, np.float32) * heat[..., None] + np.clip(heat - 0.62, 0, 1)[..., None] * np.asarray((0.5, 0.75, 0.95), np.float32)
        gloss, colour = 0.6 + 0 * x, (1.0, 1.0, 1.0)
    elif kind == "dashes":                                    # lamps in a row along an edge
        light, gloss = 0.10 + 1.0 * (np.abs(near(x, 0.125)) < 0.047) * (np.abs(y - 0.5) < 0.36), 0.7 + 0 * x
    elif kind == "circuit":                                   # a disc of the core from above: rings, and paths that step outwards
        r, a = np.hypot(x - 0.5, y - 0.5) * 2, np.arctan2(y - 0.5, x - 0.5) / (2 * np.pi) + 0.5
        cut = np.maximum(seam(r - 0.90, 0.010), np.maximum(seam(r - 0.62, 0.007), seam(r - 0.36, 0.008)))
        rng = np.random.default_rng(seed)
        for _ in range(46):
            a0, r0, r1, w = rng.random(), rng.uniform(0.36, 0.7), rng.uniform(0.6, 0.9), rng.choice((0.006, 0.01))
            far = np.abs((a - a0 + 0.5) % 1 - 0.5) * 2 * np.pi * np.maximum(r, 0.05)
            cut = np.maximum(cut, np.clip(1.4 - far / w, 0, 1) * (r > min(r0, r1)) * (r < max(r0, r1)))
            cut = np.maximum(cut, np.clip(1.4 - np.abs(np.hypot(far, r - max(r0, r1)) - 0.012) / 0.006, 0, 1))
        light, gloss = (0.30 + 0.55 * np.exp(-(r / 0.45) ** 2) + 0.08 * cloud) * (1 - 0.45 * cut) + 0.35 * cut * (r < 0.62), 0.9 + 0 * x
    elif kind == "dusk":                                      # the blue behind the windows of the stasis room
        light, gloss = 0.36 + 0.34 * y + 0.05 * cloud, 0.8 + 0 * x
    elif kind == "earth":                                     # the sea far below, the sun in it, and clouds
        far = np.hypot((x - 0.52) * 1.15, y - 0.24)
        swell, fleck = noise(n, seed + 3, 0.9, (0.55, 1.0)), noise(n, seed + 4, 0.62, (0.7, 1.0))
        cloud2 = np.clip(noise(n, seed + 5, 1.45, (0.8, 1.0)) * 2.0 - 0.25, 0, 1) ** 1.3 * np.clip(far * 2.4 - 0.35, 0, 1)
        shine = np.exp(-(far / 0.30) ** 2)
        glint = np.clip(fleck * 2.6 - 1.75 + 2.1 * shine, 0, 1) ** 1.5 * np.clip(shine * 1.7, 0, 1)
        sea = np.asarray((0.030, 0.095, 0.34), np.float32) * (0.75 + 0.35 * swell + 1.2 * shine)[..., None]
        light = sea + glint[..., None] * np.asarray((1.0, 1.05, 1.1), np.float32) + cloud2[..., None] * np.asarray((0.42, 0.50, 0.66), np.float32) * (0.5 + 0.9 * shine)[..., None]
        light *= np.clip(1.25 - 0.9 * np.hypot(x - 0.5, y - 0.5), 0.3, 1)[..., None]
        gloss, colour = 0.6 + 0 * x, (1.0, 1.0, 1.0)
    elif kind == "screen":
        light, gloss, colour = screen("chart" if "chart" in name else "ship", n), 0.8 + 0 * x, (1.0, 1.0, 1.0)
    elif kind == "space":                                     # what the windows look out on: stars, and a cold world lit from one side
        rng = np.random.default_rng(seed)
        stars = np.zeros((n, n), np.float32)
        for _ in range(2600):
            sx, sy, b = rng.integers(n), rng.integers(n), rng.random() ** 6
            stars[sy, sx] = 0.25 + 3.0 * b
            if b > 0.35:
                stars[sy - 1:sy + 2, sx - 1:sx + 2] = np.maximum(stars[sy - 1:sy + 2, sx - 1:sx + 2], 1.2 * b)
        mist = np.clip(noise(n, seed + 5, 1.9) * 0.9 + 0.1, 0, 1) ** 2 * 0.10
        cx, cy, rad = (0.40, 1.06, 0.76) if "world" in name else (0.50, 0.86, 0.44) if name.startswith("M03") else (0.70, 0.30, 0.045) if "moon" in name else (0.50, 0.92, 0.44)      # all of it within one side of the sky
        r = np.hypot(x - cx, y - cy) / rad
        z = np.sqrt(np.clip(1 - r * r, 0, 1))
        sun = np.clip(((x - cx) / rad) * -0.72 + ((y - cy) / rad) * -0.42 + z * 0.55, 0, 1)
        bands = 0.5 + 0.5 * np.sin(2 * np.pi * (((y - cy) / rad) * 3.2 + 0.25 * noise(n, seed + 6, 1.7)))
        swirl = noise(n, seed + 7, 1.3)
        world = (0.30 + 0.35 * bands + 0.25 * swirl)[..., None] * np.asarray((0.62, 0.74, 1.0), np.float32) + (0.25 * np.clip(swirl, 0, 1) ** 2)[..., None]
        rim = np.clip(1 - np.abs(r - 1.0) / 0.035, 0, 1) * (r > 0.93) * (0.25 + sun)
        space = (stars + mist)[..., None] * np.asarray((0.85, 0.88, 1.0), np.float32) + mist[..., None] * np.asarray((0.5, 0.2, 1.0), np.float32)
        if "stars" in name:                                   # the other sides of the sky have no world in them
            r, rim = r + 9, rim * 0
        if "moon" in name:
            world = (0.42 + 0.22 * noise(n, seed + 8, 0.9))[..., None] * np.ones(3, np.float32)
            rim = rim * 0
        full = np.where((r < 1)[..., None], world * (0.015 + 1.5 * sun ** 0.8)[..., None], space) + rim[..., None] * np.asarray((0.5, 0.7, 1.0), np.float32)
        light, gloss, colour = full, 0.5 + 0 * x, (1.0, 1.0, 1.0)
    elif kind == "ribs":
        wave = np.abs(np.sin(np.pi * 16 * x)) ** 0.5
        height += wave * 0.010
        light *= 0.35 + 0.65 * wave
        gloss *= 0.6 + 0.4 * wave
    elif kind == "bands":
        band = np.maximum(seam(near(y, 0.25), 0.012), seam(near(y - 0.03, 0.25), 0.004))
        height += band * 0.006
        light *= 1 - 0.35 * seam(near(y - 0.03, 0.25), 0.006)
    elif kind == "cables":
        wave = np.abs(np.sin(np.pi * 24 * (x + 0.01 * np.sin(2 * np.pi * y * 2))))
        height += np.sqrt(wave) * 0.012
        light *= (0.25 + 0.75 * wave) * (1 + 0.5 * np.random.default_rng(seed).uniform(-1, 1, 24)[(x * 24).astype(int) % 24])
        gloss *= 0.7
    elif kind == "rock":
        height += cloud * 0.05 + fine * 0.004
        light, gloss = 0.75 + 0.35 * cloud + 0.2 * fine, 0.15 + 0.1 * cloud
    elif kind == "light":
        core = np.clip(1.15 - 2.0 * near(x + 0.5, 1.0) - 0.25 * seam(near(y, 0.25), 0.02), 0, 1)
        light, gloss = 0.4 + 3.4 * core, 0.8 + 0 * core
    elif kind in ("glass", "field"):
        light = 1.0 + 0.25 * cloud
        gloss = 0.93 + 0.03 * cloud
        alpha = 0.20 + 0.06 * cloud
        if kind == "field":
            net = np.maximum(seam(near(x + y, 0.0625), 0.006), seam(near(x - y, 0.0625), 0.006))
            light, alpha = 2.6 + net, 0.16 + 0.10 * cloud + 0.3 * net
    height += 0.0004 * brushed + 0.0002 * fine
    if "DAM" in name:                                         # burnt and eaten: Replicators take the metal itself
        burnt, bitten = np.clip(cloud * 2.2 + 0.4, 0, 1), np.clip(noise(n, seed + 3, 1.1) * 3 - 1.0, 0, 1)
        light *= (1 - 0.72 * burnt) * (1 - 0.5 * bitten)
        gloss *= 1 - 0.7 * np.maximum(burnt, bitten)
        height -= bitten * 0.012
    rgb = np.asarray(colour, np.float32)[None, None] * (light if light.ndim == 3 else light[..., None])
    if inlay is not None:
        rgb = rgb * (1 - inlay[..., None]) + np.asarray((0.62, 0.36, 0.18), np.float32) * light[..., None] * inlay[..., None]
    if kind not in ("space", "console", "stone", "holo", "ring", "core", "earth", "screen", "flutes", "lacquer", "band", "niche"):
        rgb[..., 2] += 0.012 * cloud
    picture = np.clip(rgb, 0, 1) ** (1 / 1.25)
    if alpha is not None:
        picture = np.dstack([picture, np.clip(alpha, 0.03, 1)])
    dx, dy = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * n / 2, (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * n / 2
    size = np.sqrt(dx * dx + dy * dy + 1)
    bumps = np.dstack([-dx / size * 0.5 + 0.5, dy / size * 0.5 + 0.5, 1 / size * 0.5 + 0.5, np.clip(gloss, 0.02, 0.97)])
    for end, a in (("_c", picture), ("_n", bumps)):
        to = os.path.join(out, "M01Tex.utx.%s%s.png" % (name, end))
        Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(to + ".new", "PNG", compress_level=6)      # beside it first: the game may be reading
        os.replace(to + ".new", to)
    return name


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("names", nargs="*", help="default: all that tools/newmap.py asks for")
    ap.add_argument("--side", type=int, default=2048)
    ap.add_argument("--out", default="content/hd")
    args = ap.parse_args()
    from newmap import SHIP
    names = args.names or SHIP + M03 + M01B
    with ProcessPoolExecutor(room.workers(4, 1)) as pool:
        print("%d surfaces of %d pixels" % (len(list(pool.map(make, [(n, args.side, args.out) for n in names]))), args.side))


if __name__ == "__main__":
    main()
