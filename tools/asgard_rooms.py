#!/usr/bin/env python3
"""The rooms of the Asgard ships in mission 1 (tools/thors_ship.py) and mission 3 (tools/silent_ship.py), after how the show builds them: ways under arches of metal tiles, dark red walls in fine flutes
with thin tubes of light in them, a black floor like a mirror, round rooms with ribs that meet above, and in each room what it is there for: the platform of the
beam, the pod of copper under a blue window, the column of the core with its discs, generators, cargo in order, the throne before a great round window.

All shapes were made by eye after pictures of the show; nothing here is from the disc, and no surface has writing on it (the show has some).

    Draw            collects smooth surfaces by material in the place of a station ((x, z), heading) and hands them to a Yard (tools/shipyard.py)
    way, gate       a corridor and a door in it
    rotunda, hall   a round room and a long one; both are cut into bays, and a bay is one of the kinds in BAYS
    the rest        furniture

Places before a station are (to its right, up, along its way), in metres. Surfaces are M01b_... of tools/shipskin.py.
"""
import math

from asgard_console import Part
from shipyard import TILE, ahead, right

RED, FLUTES, DECK, TILES, TRIM, STEEL, COPPER = ("M01b_%s_S" % n for n in ("red", "flutes", "deck", "tiles", "trim", "steel", "copper"))
TUBE, NICHE, BAND, CORE, RIM, DISC, DUSK, EARTH, SCONCE, SEAM = ("M01b_lite_" + n for n in ("tube", "niche", "band", "core", "rim", "disc", "dome", "earth", "sconce", "seam"))
HULL = "M03_hull_SS"                                                # what the ship is like from outside
WIDE, HIGH = 3.84, 5.0                                              # a way: half its width, and its height


def arch(w, h, n=14, p=2.6, q=1.7):
    """The outline of a way from the floor on the left over the top to the floor on the right, with the direction that looks inwards at each place."""
    half = []
    for i in range(n + 1):
        t = math.pi / 2 * i / n
        half.append((w * math.cos(t) ** (2 / q) if i < n else 0.0, h * math.sin(t) ** (2 / p)))
    pts = [(-x, y) for x, y in half] + [(x, y) for x, y in reversed(half[:-1])]
    out = []
    for i, (x, y) in enumerate(pts):
        a, b = pts[max(i - 1, 0)], pts[min(i + 1, len(pts) - 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        size = math.hypot(dx, dy)
        out.append(((x, y), (dy / size, -dx / size)))
    return out


def top_at(x, w, h, p=2.6, q=1.7):
    """How high an arch is at a distance from its middle."""
    return h * (1 - min(abs(x) / w, 1.0) ** q) ** (1 / p)


def side_at(y, w, h, p=2.6, q=1.7):
    return w * (1 - min(y / h, 1.0) ** p) ** (1 / q)


class Draw:
    def __init__(self, y, word):
        self.y, self.word, self.by, self.st = y, word, {}, ((0, 0), 0)

    def at(self, st, x=0.0, along=0.0, turn=0.0):
        p = self.y.spot(st, x, 0, along)
        self.st = ((p[0], p[2]), st[1] + turn)
        return self

    def net(self, stuff, rows, solid=False):
        """Rows of corners (place, where it looks, where on the picture)."""
        list_ = self.by.setdefault((stuff, solid), [Part()])
        part = list_[-1]
        if len(part.pos) // 3 + sum(map(len, rows)) > 60000:
            part = Part()
            list_.append(part)
        r, d = right(self.st[1]), ahead(self.st[1])
        part.net([[part.corner(self.y.spot(self.st, p[0], p[1], p[2]), (n[0] * r[0] + n[2] * d[0], n[1], n[0] * r[1] + n[2] * d[1]), uv) for p, n, uv in row] for row in rows])

    def quad(self, stuff, a, b, c, d, n, uv=None, solid=False):
        """a and b below, c and d above them; without uv the picture lies in its own size."""
        if uv is None:
            u, v = math.dist(a, b) / TILE, math.dist(a, d) / TILE
            uv = ((0, 0), (u, 0), (u, -v), (0, -v))
        self.net(stuff, [[(a, n, uv[0]), (b, n, uv[1])], [(d, n, uv[3]), (c, n, uv[2])]], solid)

    def box(self, stuff, x, y, z, solid=False, whole=False, lid=None, chamfer=0.0):
        """From and to on each side. whole: each side shows the whole picture. chamfer cuts the upper edges."""
        k = chamfer
        uv = ((0, 1), (1, 1), (1, 0), (0, 0)) if whole else None
        for s, e in ((-1, x[0]), (1, x[1])):
            self.quad(stuff, (e, y[0], z[0]), (e, y[0], z[1]), (e, y[1] - k, z[1]), (e, y[1] - k, z[0]), (s, 0, 0), uv, solid)
        for s, e in ((-1, z[0]), (1, z[1])):
            self.quad(stuff, (x[0], y[0], e), (x[1], y[0], e), (x[1], y[1] - k, e), (x[0], y[1] - k, e), (0, 0, s), uv, solid)
        if k:
            i, j = (x[0] + k, x[1] - k), (z[0] + k, z[1] - k)
            for s, e, f in ((-1, x[0], i[0]), (1, x[1], i[1])):
                self.quad(stuff, (e, y[1] - k, z[0]), (e, y[1] - k, z[1]), (f, y[1], j[1]), (f, y[1], j[0]), (s, 1, 0), None, solid)
            for s, e, f in ((-1, z[0], j[0]), (1, z[1], j[1])):
                self.quad(stuff, (x[0], y[1] - k, e), (x[1], y[1] - k, e), (i[1], y[1], f), (i[0], y[1], f), (0, 1, s), None, solid)
            x, z = i, j
        self.quad(lid or stuff, (x[0], y[1], z[0]), (x[1], y[1], z[0]), (x[1], y[1], z[1]), (x[0], y[1], z[1]), (0, 1, 0), uv, solid)
        if y[0] > 0.02:
            self.quad(lid or stuff, (x[0], y[0], z[0]), (x[1], y[0], z[0]), (x[1], y[0], z[1]), (x[0], y[0], z[1]), (0, -1, 0), uv, solid)

    def lathe(self, stuff, line, c=(0.0, 0.0), sides=32, inside=False, solid=False, start=0.0, sweep=360.0, whole=False, round_=(1.0, 1.0)):
        """Turns a line of (radius, height) round an upright axis. whole lays the picture once over all of it from above. round_ squeezes it across and along."""
        rows, far = [], 0.0
        for i, (r, y) in enumerate(line):
            a, b = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
            dr, dy = b[0] - a[0], b[1] - a[1]
            size = math.hypot(dr, dy) or 1.0
            n = (dy / size, -dr / size) if not inside else (-dy / size, dr / size)
            far += math.dist(line[i], line[i - 1]) if i else 0.0
            row = []
            for k in range(sides + 1):
                t = math.radians(start + sweep * k / sides)
                x, z = math.sin(t) * round_[0], math.cos(t) * round_[1]
                uv = (0.5 + x * r / (2 * max(p[0] for p in line)), 0.5 - z * r / (2 * max(p[0] for p in line))) if whole else (math.radians(sweep * k / sides) * max(p[0] for p in line) / TILE, -far / TILE)
                row.append(((c[0] + x * r, y, c[1] + z * r), (math.sin(t) * n[0], n[1], math.cos(t) * n[0]), uv))
            rows.append(row)
        self.net(stuff, rows, solid)

    def tube(self, stuff, line, r, sides=8, solid=False):
        """A pipe along places (right, up, along)."""
        rows, far = [], 0.0
        up = (0.0, 1.0, 0.0)
        for i, p in enumerate(line):
            a, b = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
            d = [b[k] - a[k] for k in range(3)]
            size = math.sqrt(sum(c * c for c in d))
            d = [c / size for c in d]
            side = (d[1] * up[2] - d[2] * up[1], d[2] * up[0] - d[0] * up[2], d[0] * up[1] - d[1] * up[0])
            if sum(c * c for c in side) < 0.02:
                side = (d[1] * 0 - d[2] * 0 + 1.0, 0.0, 0.0) if i == 0 else side0
            size = math.sqrt(sum(c * c for c in side))
            side = side0 = tuple(c / size for c in side)
            other = (side[1] * d[2] - side[2] * d[1], side[2] * d[0] - side[0] * d[2], side[0] * d[1] - side[1] * d[0])
            far += math.dist(p, line[i - 1]) if i else 0.0
            wide = r[i] if isinstance(r, (list, tuple)) else r
            row = []
            for k in range(sides + 1):
                t = 2 * math.pi * k / sides
                n = tuple(side[j] * math.cos(t) + other[j] * math.sin(t) for j in range(3))
                row.append((tuple(p[j] + n[j] * wide for j in range(3)), n, (k / sides * 0.5, -far / TILE)))
            rows.append(row)
        self.net(stuff, rows, solid)

    def done(self, **how):
        """Hands over what was collected: solid parts stop people and shots, the others are only seen."""
        for (stuff, solid), parts in self.by.items():
            for p in parts:
                if p.idx:
                    self.y.mesh(self.word, stuff, p.pos, p.nor, p.uv, p.idx, solid=solid, **how)
        self.by = {}


# ---- arches and ways

def ring(d, line, section):
    """An arch: a section of (along, how far inwards, stuff of the side that begins there) drawn round an outline."""
    lengths = [0.0]
    for (a, _), (b, _) in zip(line, line[1:]):
        lengths.append(lengths[-1] + math.dist(a, b))
    for (a0, i0, stuff), (a1, i1, _) in zip(section, section[1:]):
        size = math.hypot(a1 - a0, i1 - i0)
        na, ni = -(i1 - i0) / size, (a1 - a0) / size               # across the side, away from the wall
        rows = []
        for a, i, u in ((a0, i0, 0.0), (a1, i1, size)):
            rows.append([((p[0] + n[0] * i, max(p[1] + n[1] * i, 0.0), a), (n[0] * ni, n[1] * ni, na), (u / TILE, -l / TILE)) for (p, n), l in zip(line, lengths)])
        d.net(stuff, rows, solid=True)


def section(half, deep, edge=0.12):
    return [(-half, 0.0, TRIM), (-half, deep - edge, TRIM), (-half + edge, deep, TILES), (half - edge, deep, TRIM), (half, deep - edge, TRIM), (half, 0.0, None)]


def portal(d, st, w=WIDE, h=HIGH, back=1.15):
    """Where a way opens into a round room: the way's first arch stands out into it. The station looks out of the room."""
    d.at(st)
    ring(d, arch(w, h), [(back, -0.58, TRIM), (-0.50, -0.58, TRIM), (-0.66, -0.42, STEEL), (-0.66, 0.18, TRIM), (-0.50, 0.34, TILES), (0.38, 0.34, TRIM), (0.5, 0.0, None)])


def sconce(d, x, y, side):
    """A small flame of light on a wall."""
    d.lathe(SCONCE, [(0.0, y - 0.09), (0.05, y - 0.05), (0.062, y), (0.04, y + 0.07), (0.0, y + 0.13)], (x, 0.0), 10)
    d.lathe(TRIM, [(0.0, y - 0.16), (0.075, y - 0.11), (0.075, y - 0.07), (0.05, y - 0.05)], (x, 0.0), 10)


def lights(d, side, w, h, mid, low=1.45, high=3.35, wide=0.62, count=5, leaning=0.10, bent=0.0):
    """Thin tubes of light in a dark frame on the wall of a way, a little closer together at the foot, over a sill that slants. bent: how much the way turns, in radians a metre."""
    wall = lambda y, off, a: side * (side_at(y, w, h) - off) + bent * a * a / 2      # noqa: E731
    levels = [low + (high - low) * i / 5 for i in range(6)]
    d.net(TRIM, [[((wall(y, 0.05, mid + a), y, mid + a), (-side, 0.1, 0), (a / TILE, -y / TILE)) for a in (-wide, 0.0, wide)] for y in levels])
    for a in (-wide, wide):                                         # the frame
        d.tube(TRIM, [(wall(y, 0.06, mid + a), y, mid + a) for y in levels], 0.055, 6)
    for i in range(count):
        a = (i - (count - 1) / 2) * (2 * wide - 0.28) / count
        d.tube(TUBE, [(wall(y, 0.12, mid + a), y, mid + a * (1 - leaning * 2.4 * (1 - k / 5))) for k, y in enumerate(levels)], 0.022, 6)
    a, b = mid - wide - 0.05, mid + wide + 0.05
    for y0, o0, y1, o1, up in ((low - 0.34, 0.30, low, 0.05, 0.7), (low - 0.5, -0.05, low - 0.34, 0.30, -0.7)):
        d.quad(TRIM, (wall(y0, o0, a), y0, a), (wall(y0, o0, b), y0, b), (wall(y1, o1, b), y1, b), (wall(y1, o1, a), y1, a), (-side * 0.7, up, 0))


def way(y, word, stations, bays=("tubes", "tubes"), light=True):
    """A corridor from room to room. An arch stands at every second station (the first and the last are the rooms' own); `bays` go round from arch to arch: tubes, plain, window (both sides), left, right (a window there, tubes opposite), sky
    (nothing but glass and struts over a low wall)."""
    d, m = Draw(y, word), y.m
    line = arch(WIDE, HIGH)
    n, far = len(stations), [0.0]
    for a, b in zip(stations, stations[1:]):
        far.append(far[-1] + math.dist(a[0], b[0]))
    kinds = [bays[(i // 2) % len(bays)] for i in range(n)]
    if n < 4:
        kinds = ["plain"] * n
    flat = ((0, 0), 0)
    for i in range(n - 1):                                          # what is between two stations, in the places of the world
        a, b, kind = stations[i], stations[i + 1], kinds[i]
        whole = i // 2 * 2 + 2 < n                                  # a last half bay has no window
        d.st = flat
        rows = {}
        for st, f in ((a, far[i]), (b, far[i + 1])):
            r = right(st[1])
            for k, ((px, py), (nx, ny)) in enumerate(line):
                p = y.spot(st, px, py)
                rows.setdefault(k, []).append(((p[0], p[1], -p[2]), (nx * r[0], ny, -nx * r[1]), (f / TILE, -py / TILE if py < 3.4 else -(3.4 + abs(WIDE - abs(px))) / TILE)))
        shell = {}
        for st, f in ((a, far[i]), (b, far[i + 1])):                # the outside, for whoever looks at it through a window
            r = right(st[1])
            for k, ((px, py), (nx, ny)) in enumerate(line):
                p = y.spot(st, px - nx * 0.45, max(py - ny * 0.45, -0.3 if py < 0.01 else 0.0))
                shell.setdefault(k, []).append(((p[0], p[1], -p[2]), (-nx * r[0], -ny, nx * r[1]), (f / TILE, -py / TILE)))
        for k in range(len(line) - 1):
            mid = (line[k][0][1] + line[k + 1][0][1]) / 2
            left = line[k][0][0] + line[k + 1][0][0] < 0
            open_ = whole and (kind == "sky" or kind == "window" or kind == ("left" if left else "right"))
            stuff = RED if mid < 1.05 else TRIM if mid > 3.75 else FLUTES
            if open_ and (0.5 if kind == "sky" else 1.05) < mid < (9 if kind == "sky" else 3.75):
                stuff = "M03_glass_S"
            else:
                d.net(HULL, [shell[k], shell[k + 1]])
            d.net(stuff, [rows[k], rows[k + 1]], solid=True)
        p = [y.spot(a, -WIDE, 0), y.spot(a, WIDE, 0), y.spot(b, WIDE, 0), y.spot(b, -WIDE, 0)]
        d.net(DECK, [[((c[0], 0, -c[2]), (0, 1, 0), (c[0] / TILE, c[2] / TILE)) for c in (p[0], p[1])], [((c[0], 0, -c[2]), (0, 1, 0), (c[0] / TILE, c[2] / TILE)) for c in (p[3], p[2])]], solid=True)
    for i, st in enumerate(stations):
        if i % 2 == 0:
            if i in (0, n - 1):
                continue
            d.at(st)
            ring(d, line, section(0.55, 0.38))
            for s in (-1, 1):
                sconce(d, s * (side_at(1.95, WIDE, HIGH) - 0.40), 1.95, s)
        elif i + 1 < n:                                             # the middle of a bay
            d.at(st)
            kind, bent = kinds[i], math.radians(stations[i + 1][1] - stations[i - 1][1]) / max(far[i + 1] - far[i - 1], 0.01)
            for s, name in ((-1, "left"), (1, "right")):
                if kind == "tubes" or kind in ("left", "right") and kind != name:
                    lights(d, s, WIDE, HIGH, -0.95, bent=bent)
                    lights(d, s, WIDE, HIGH, 0.95, bent=bent)
                elif kind == "window" or kind == name:              # struts like a web
                    for q, p2 in ((-0.9, -1.6), (0.9, 1.6)):
                        d.tube(TRIM, [(s * (side_at(h, WIDE, HIGH) - 0.03) + bent * q * q / 2, h, q + (p2 - q) * k / 6) for k, h in enumerate(1.05 + (3.75 - 1.05) * j / 6 for j in range(7))], 0.05, 6)
                    for h in (1.05, 2.5, 3.75):
                        d.tube(TRIM, [(s * (side_at(h, WIDE, HIGH) - 0.03) + bent * a * a / 2, h, a) for a in (-2.5, 0.0, 2.5)], 0.06 if h != 2.5 else 0.045, 6)
            if kind == "sky":                                       # one bow in the middle, two rails along, and struts from the arches to it
                ring(d, line, [(-0.07, 0.0, TRIM), (-0.07, 0.13, TRIM), (0.07, 0.13, TRIM), (0.07, 0.0, None)])
                for s in (-1, 1):
                    for h in (0.5, 2.7):
                        d.tube(TRIM, [(s * (side_at(h, WIDE, HIGH) - 0.05) + bent * a * a / 2, h, a) for a in (-2.6, 0.0, 2.6)], 0.06, 6)
                    for a in (-2.4, 2.4):
                        d.tube(TRIM, [(s * (side_at(h, WIDE, HIGH) - 0.05), h, a * (1 - k / 5)) for k, h in enumerate((2.7, 3.1, 3.5, 3.9, 4.25, 4.55))], 0.05, 6)
        if light and i % 4 == 1:
            m.lamp(y.spot(st, 0, 3.7), 190, 40, 250, 200)
        elif light and i % 4 == 3:
            m.lamp(y.spot(st, 0, 3.4), 170, 38, 20, 185)
    d.done()


def bulkhead(d, outer, hole, stuff, along=0.0, look=-1, solid=True, base=RED, over=None):
    """A wall across a way or a hall with an arched door in it. outer and hole are (half the width, height); look -1 is seen by who comes, 1 by who has passed."""
    w, h = outer
    xs = sorted({round(s * x, 4) for s in (-1, 1) for x in [w * i / 28 for i in range(29)] + [w * (1 - 0.5 ** k * 0.03) for k in range(1, 5)] + ([hole[0] * i / 12 for i in range(13)] + [hole[0] * 0.99, hole[0] * 0.965] if hole else [])})
    foot = lambda x, e=0.0: top_at(x, *hole) if hole and abs(x) < hole[0] - 1e-6 else e      # noqa: E731
    levels = [(0.0, 1.05, base), (1.05, over[0] if over else 99.0, stuff)] + ([(over[0], over[1], over[2]), (over[1], 99.0, stuff)] if over else [])
    for low, high, what in levels:
        for a, b in zip(xs, xs[1:]):
            mid = (a + b) / 2
            col = []
            for x in (a, b):
                y0 = foot(x) if hole and abs(mid) < hole[0] else 0.0
                y1 = top_at(x, w, h)
                col.append((x, min(max(y0, low), max(y1, low)), min(high, max(y1, low))))
            (x0, l0, t0), (x1, l1, t1) = col
            if max(t0 - l0, t1 - l1) > 0.004:
                d.net(what, [[((x0, l0, along), (0, 0, look), (x0 / TILE, -l0 / TILE)), ((x1, l1, along), (0, 0, look), (x1 / TILE, -l1 / TILE))],
                             [((x0, max(t0, l0), along), (0, 0, look), (x0 / TILE, -max(t0, l0) / TILE)), ((x1, max(t1, l1), along), (0, 0, look), (x1 / TILE, -max(t1, l1) / TILE))]], solid)


def gate(y, st, tag):
    """A door in a way: a wall with an arch in it, and in that a plate of silver tiles which goes up when its event comes."""
    d = Draw(y, "Gate").at(st)
    w, h = 2.45, 3.75
    for a, look in ((-0.32, -1), (0.32, 1)):
        bulkhead(d, (WIDE, HIGH), (w + 0.12, h + 0.12), FLUTES, a, look)
    ring(d, arch(w, h), [(-0.5, -0.26, TRIM), (-0.5, 0.0, TILES), (0.5, 0.0, TRIM), (0.5, -0.26, None)])
    ring(d, arch(w, h), [(-0.33, -0.30, TRIM), (-0.5, -0.26, None)])
    ring(d, arch(w, h), [(0.5, -0.26, TRIM), (0.33, -0.30, None)])
    for s in (-1, 1):
        for a in (-0.42, 0.42):
            sconce(d.at(st, s * (w + 0.62), a), 0.0, 1.75, s)
    d.done()
    d.at(st)
    for a, look in ((-0.07, -1), (0.07, 1)):                        # the plate itself, and dark lines on it that part it like a leaf
        bulkhead(d, (w + 0.06, h + 0.06), None, TILES, a, look, base=TILES)
        for x in (-1.0, 0.0, 1.0):
            d.tube(TRIM, [(x * (1 - 0.10 * k), k * top_at(x * 0.7, w, h) / 4, a * 1.15) for k in range(5)], 0.03, 5, solid=True)
    d.done(tag=tag, cls="Mover", MoveTime=1.5, **{"KeyPos[1]": [0, 0, 390]})


# ---- round rooms

def bay(d, kind, r, a, b, wall):
    """A part of a round wall between two headings, seen from the middle. The Draw stands in the middle of the room, looking north."""
    n = max(2, math.ceil((b - a) / 3))
    mid, half = (a + b) / 2, math.radians(b - a) / 2 * r             # half its width in metres
    at = lambda t, y, off=0.0: (ahead(t)[0] * (r - off), y, -ahead(t)[1] * (r - off))      # noqa: E731
    look = lambda t, up=0.0: (-ahead(t)[0], up, ahead(t)[1])      # noqa: E731
    turn = lambda x: mid + math.degrees(x / r)      # noqa: E731    metres along the wall from the middle of the bay

    def sheet(stuff, y0, y1, off=0.0, solid=True, x0=None, x1=None, whole=False):
        lo, hi = a if x0 is None else turn(x0), b if x1 is None else turn(x1)
        ts = [lo + (hi - lo) * i / n for i in range(n + 1)]
        u = lambda t: (t - lo) / (hi - lo) if whole else math.radians(t) * r / TILE      # noqa: E731
        d.net(stuff, [[(at(t, y, off), look(t), (u(t), v)) for t in ts] for y, v in ((y0, 1.0 if whole else -y0 / TILE), (y1, 0.0 if whole else -y1 / TILE))], solid)

    def ledge(y, off0, off1, up, stuff=TRIM):
        ts = [a + (b - a) * i / n for i in range(n + 1)]
        d.net(stuff, [[(at(t, y, o), (0, up, 0), (math.radians(t) * r / TILE, o / TILE)) for t in ts] for o in (off0, off1)])

    if kind == "steel":                                             # brushed steel in three courses, and between them bands of red light that stand out a little
        high = [0.0, 0.55, wall * 0.36, wall * 0.36 + 0.42, wall * 0.70, wall * 0.70 + 0.42, wall]
        for i, (y0, y1) in enumerate(zip(high, high[1:])):
            lit = i in (2, 4)
            sheet(TRIM if i == 0 else BAND if lit else STEEL, y0, y1, 0.10 if lit or i == 0 else 0.0)
            if lit or i == 0:
                ledge(y1, 0.0, 0.10, 1)
                if lit:
                    ledge(y0, 0.0, 0.10, -1)
        return
    if kind == "blue":
        return                                                      # window() stands there
    sheet(RED, 0.0, 1.05)
    sheet(FLUTES, 1.05, wall)
    if kind == "tubes":
        low, high = 1.55, min(wall - 0.9, 4.3)
        for x in (-half * 0.42, half * 0.42):
            w = min(half * 0.34, 0.72)
            sheet(TRIM, low, high, 0.05, False, x - w, x + w)
            for s in (-w, w):
                d.tube(TRIM, [at(turn(x + s), y, 0.06) for y in (low, high)], 0.06, 6)
            for i in range(5):
                q = (i - 2) * 2 * (w - 0.12) / 5
                d.tube(TUBE, [at(turn(x + q * 0.72), low + 0.03, 0.12), at(turn(x + q), high - 0.03, 0.12)], 0.024, 6)
            e = [turn(x - w - 0.05), turn(x + w + 0.05)]
            d.net(TRIM, [[(at(t, low - 0.42, 0.0), look(t, -0.7), (0, 0)) for t in e], [(at(t, low - 0.26, 0.34), look(t, -0.7), (0, 0)) for t in e]])
            d.net(TRIM, [[(at(t, low - 0.26, 0.34), look(t, 1), (0, 0)) for t in e], [(at(t, low, 0.05), look(t, 1), (0, 0)) for t in e]])
    elif kind == "niche":                                           # tall panels of warm light with round tops
        for x in ((-half * 0.5, 0.0, half * 0.5) if half > 2.3 else (-half * 0.36, half * 0.36)):
            w, low, high = 0.42, 0.95, 3.45
            line = [(-w, low)] + [(-w * math.cos(math.pi * k / 12), high - 0.55 + 0.55 * math.sin(math.pi * k / 12)) for k in range(13)] + [(w, low)]
            foot = at(turn(x), low, 0.05)
            d.net(NICHE, [[(at(turn(x + px), py, 0.05), look(turn(x)), (0.5 + px / (2 * w), 1 - (py - low) / (high - low))) for px, py in line], [(foot, look(turn(x)), (0.5, 1.0))] * len(line)])
            d.tube(TRIM, [at(turn(x + px), py, 0.07) for px, py in line + line[:1]], 0.055, 6)
    elif kind in ("ship", "chart"):                                 # a picture of light on the wall, in a frame of its own
        w = min(half * 0.86, 2.3)
        sheet("M01b_lite_" + ("schema" if kind == "ship" else "chart"), 1.25, 1.25 + 1.55 * w, 0.06, False, -w, w, whole=True)
        for y0 in (1.25, 1.25 + 1.55 * w):
            d.tube(STEEL, [at(turn(-w + 2 * w * i / 8), y0, 0.07) for i in range(9)], 0.05, 6)
        for x in (-w, w):
            d.tube(STEEL, [at(turn(x), y, 0.07) for y in (1.25, 1.25 + 1.55 * w)], 0.05, 6)


def rotunda(y, word, c, r, wall, high, doors, kind, wide=4.6, windows=(), hole=0.0, eye=0.16, eye_stuff=SEAM, rib=0.46, dome=TRIM):
    """A round room. doors: headings; ways of the usual size begin there. kind: heading -> what the bay there is. windows: (from, to, how high) of blue light behind a web of struts.
    Returns the stations where the ways begin."""
    d, out, spans = Draw(y, word), {}, []
    reach = math.degrees(math.asin((WIDE + 0.62) / r))
    chord = math.degrees(math.asin(WIDE / r))
    for h in doors:
        spans.append((h - reach, h + reach, "door"))
    spans += [(a, b, "blue") for a, b, _ in windows]
    spans = sorted(((a % 360, a % 360 + (b - a), k) for a, b, k in spans))
    d.at((c, 0))
    marks = []
    for i, (a, b, k) in enumerate(spans or [(0.0, 0.0, "")]):
        if k == "door" or k == "blue":
            marks += [a, b]
        after = spans[(i + 1) % len(spans)][0] + (360 if i + 1 >= len(spans) else 0) if spans else 360.0
        n = max(1, round(math.radians(after - b) * r / wide))
        for j in range(n):
            f, t = b + (after - b) * j / n, b + (after - b) * (j + 1) / n
            bay(d, kind(((f + t) / 2) % 360), r, f, t, wall)
            marks.append(t)
    # the floor: straight before a door, round elsewhere
    edge = []
    for a, b, k in spans or [(0.0, 0.0, "")]:
        if k == "door":
            m_ = (a + b) / 2
            edge += [a, m_ - chord, m_ + chord, b]
        else:
            edge += [a, b]
    fine = sorted({round(e % 360, 3) for e in edge} | {t * 3.0 for t in range(120) if not any(k == "door" and (t * 3.0 - (a + b) / 2 + chord) % 360 < 2 * chord for a, b, k in spans)})
    fine.append(fine[0] + 360)
    flat = lambda t, q: (ahead(t)[0] * q, 0.0, -ahead(t)[1] * q)      # noqa: E731
    uv = lambda p: ((c[0] + p[0]) / TILE, (c[1] - p[2]) / TILE)      # noqa: E731
    rows = [[(flat(t, q), (0, 1, 0), uv(flat(t, q))) for t in fine] for q in ([hole, r] if hole else [0.0, r])]
    d.net(DECK, rows, solid=True)
    # the wall round each door, cut to the outline of the arch that stands in it
    for h in doors:
        d.at((c, h))
        w, top = WIDE + 0.3, HIGH + 0.3
        xs = sorted({round(s * x, 4) for s in (-1, 1) for x in [w * i / 10 for i in range(11)] + [w * 0.985, w * 0.95, WIDE + 0.62 - 1e-3]})
        depth = lambda x: math.sqrt(r * r - x * x)      # noqa: E731
        low = lambda x: top_at(x, w, top) if abs(x) < w else 0.0      # noqa: E731
        d.net(FLUTES, [[((x, low(x), depth(x)), (-x / r, 0, -depth(x) / r), (x / TILE, -low(x) / TILE)) for x in xs], [((x, wall, depth(x)), (-x / r, 0, -depth(x) / r), (x / TILE, -wall / TILE)) for x in xs]], solid=True)
        st = ((c[0] + ahead(h)[0] * (depth(WIDE) - 0.35), c[1] + ahead(h)[1] * (depth(WIDE) - 0.35)), h)
        portal(d, st, back=r - depth(WIDE) + 0.40)
        out[h] = st
        d.at((c, 0))
    # above the wall: a dome, and ribs that go up between the bays and meet in a ring
    top_r = r * eye
    curve = [(top_r + (r - top_r) * math.cos(math.pi / 2 * i / 10), wall + (high - wall) * math.sin(math.pi / 2 * i / 10)) for i in range(11)]
    d.lathe(dome, curve, sides=60, inside=True, solid=True)
    d.lathe(eye_stuff, [(0.0, high - 0.05), (top_r, high - 0.05)], sides=40, inside=False, whole=True)
    d.lathe(STEEL, [(top_r - 0.10, high), (top_r - 0.10, high - 0.35), (top_r + 0.35, high - 0.35), (top_r + 0.55, high + 0.1)], sides=40, inside=False)
    d.lathe(TRIM, [(r - 0.22, wall - 0.18), (r - 0.22, wall + 0.12), (r, wall + 0.2)], sides=60, inside=True)      # the ledge under it
    d.lathe(TRIM, [(r, wall - 0.3), (r - 0.22, wall - 0.18)], sides=60, inside=True)
    d.lathe(SCONCE, [(r - 0.20, wall + 0.125), (r - 0.06, wall + 0.16)], sides=60, inside=True)      # a line of warm light lies on it
    for i in (2, 4, 7):                                             # rings that hold the ribs together
        q, h = curve[i]
        d.lathe(STEEL if i == 4 else TRIM, [(q + 0.02, h - 0.16), (q - 0.16, h - 0.10), (q - 0.16, h + 0.08), (q - 0.04, h + 0.16)], sides=60, inside=True)
    for i, (n_, big) in enumerate(((24, 0.42), (16, 0.34))):         # small lamps sunk into the dome between the rings
        q, h = [(curve[3 + 2 * i][k] + curve[4 + 2 * i][k]) / 2 for k in (0, 1)]
        dq, dh = curve[4 + 2 * i][0] - curve[3 + 2 * i][0], curve[4 + 2 * i][1] - curve[3 + 2 * i][1]
        size = math.hypot(dq, dh)
        for k in range(n_):
            t = 360.0 * (k + 0.5) / n_
            e, f = ahead(t), right(t)
            p = lambda a, b: (e[0] * (q - 0.03 * dh / size + dq / size * b) + f[0] * a, h - 0.03 * abs(dq) / size + dh / size * b, -(e[1] * (q - 0.03 * dh / size + dq / size * b) + f[1] * a))      # noqa: E731, B023
            d.quad(SEAM, p(-0.05, -big), p(0.05, -big), p(0.05, big), p(-0.05, big), (-e[0] * dh / size, -abs(dq) / size, e[1] * dh / size))
    path = [(r, 0.0, (1, 0)), (r, wall * 0.5, (1, 0))] + [(q, h, None) for q, h in curve]
    for t in {round(m_ % 360, 2) for m_ in marks}:
        across = right(t)
        lines = []
        for x, off in ((-rib / 2, 0.0), (-rib / 2, 0.26), (-rib / 2 + 0.10, 0.42), (rib / 2 - 0.10, 0.42), (rib / 2, 0.26), (rib / 2, 0.0)):
            row = []
            for i, (q, h, _) in enumerate(path):
                e, f = path[max(i - 1, 0)], path[min(i + 1, len(path) - 1)]
                dq, dh = f[0] - e[0], f[1] - e[1]
                size = math.hypot(dq, dh)
                n = (-dh / size, dq / size)                         # inwards and down
                q2, h2 = q + n[0] * off, h + n[1] * off
                row.append((q2, h2, n, x * (0.45 + 0.55 * q / r)))
            lines.append(row)
        for k, stuff in enumerate((TRIM, TRIM, TILES, TRIM, TRIM)):
            nx = (-1, -0.6, 0, 0.6, 1)[k]
            rows = []
            for row in (lines[k], lines[k + 1]):
                far, out_ = 0.0, []
                for i, (q, h, n, x) in enumerate(row):
                    far += math.dist(row[i][:2], row[i - 1][:2]) if i else 0
                    s = 1 - abs(nx)
                    p = (ahead(t)[0] * q + across[0] * x, h, -(ahead(t)[1] * q + across[1] * x))
                    out_.append((p, (ahead(t)[0] * n[0] * s + across[0] * nx, n[1] * s, -(ahead(t)[1] * n[0] * s + across[1] * nx)), (x / TILE + 0.12, -far / TILE)))
                rows.append(out_)
            d.net(stuff, rows, solid=True)
    for a, b, tall in windows:
        window(d, r, a, b, tall, wall)
    d.done()
    return out


def window(d, r, a, b, tall, wall):
    """A great window of blue dusk in a round wall, shaped like a half moon, behind a web of dark struts."""
    mid, half = (a + b) / 2, math.radians(b - a) / 2 * r
    low = 0.75
    turn = lambda x: mid + math.degrees(x / r)      # noqa: E731
    at = lambda x, y, off=0.0: (ahead(turn(x))[0] * (r - off), y, -ahead(turn(x))[1] * (r - off))      # noqa: E731
    look = lambda x: (-ahead(turn(x))[0], 0, ahead(turn(x))[1])      # noqa: E731
    bow = lambda x, f=1.0: low + (tall - low) * f * math.sqrt(max(0.0, 1 - (x / (half * f)) ** 2)) if abs(x) < half * f else low      # noqa: E731
    xs = [-half * math.cos(math.pi * i / 36) for i in range(37)]
    skin = lambda y0, y1, stuff, off, solid: d.net(stuff, [[(at(x, y0(x), off), look(x), (0.5 + x / (2 * half) if stuff == DUSK else x / TILE, 1 - (y0(x) - low) / (tall - low) if stuff == DUSK else -y0(x) / TILE)) for x in xs],      # noqa: E731
                                                         [(at(x, y1(x), off), look(x), (0.5 + x / (2 * half) if stuff == DUSK else x / TILE, 1 - (y1(x) - low) / (tall - low) if stuff == DUSK else -y1(x) / TILE)) for x in xs]], solid)
    skin(lambda x: 0.0, lambda x: low, RED, 0.0, True)
    skin(lambda x: low, bow, DUSK, -0.02, True)
    skin(bow, lambda x: wall, TRIM, 0.0, True)
    d.tube(TRIM, [at(x, bow(x), 0.02) for x in xs], 0.20, 8)
    d.tube(TRIM, [at(x, low, 0.02) for x in xs], 0.16, 8)
    for f in (0.42, 0.72):
        ys = [-half * f * math.cos(math.pi * i / 24) for i in range(25)]
        d.tube(TRIM, [at(x, bow(x, f), 0.02) for x in ys], 0.085, 6)
    for k in range(1, 8):                                           # the spokes
        t = math.pi * k / 8
        d.tube(TRIM, [at(-half * f * math.cos(t), low + (tall - low) * f * math.sin(t), 0.02) for f in (0.42 if k % 2 else 0.0, 0.6, 0.8, 1.0)], 0.075, 6)


# ---- long rooms

def hall(y, word, st, long_, w, h, count, side="steel", doors=(True, True), stripes=True):
    """A long hall under a vault of `count` great arches, from the station on. side: steel (with red bands) or red (with tall tubes of light)."""
    d, line, f = Draw(y, word), arch(w, h, 20), long_ / count
    lengths = [0.0]
    for (a, _), (b, _) in zip(line, line[1:]):
        lengths.append(lengths[-1] + math.dist(a, b))
    d.at(st)
    steps = [long_ * i / (count * 2) for i in range(count * 2 + 1)]
    for k in range(len(line) - 1):
        (p, n), (q, o) = line[k], line[k + 1]
        d.net(STEEL if side == "steel" and max(p[1], q[1]) < h * 0.62 else FLUTES if side != "steel" and max(p[1], q[1]) < h * 0.62 else TRIM,
              [[((c[0], c[1], a), (e[0], e[1], 0), (a / TILE, -c[1] / TILE)) for a in steps] for c, e in ((p, n), (q, o))], solid=True)
    corner = [d.y.spot(st, x, 0, a) for x, a in ((-w, 0), (w, 0), (w, long_), (-w, long_))]
    flat = [((x, 0, a), (0, 1, 0), (c[0] / TILE, c[2] / TILE)) for (x, a), c in zip(((-w, 0), (w, 0), (w, long_), (-w, long_)), corner)]
    d.net(DECK, [[flat[0], flat[1]], [flat[3], flat[2]]], solid=True)
    big = 0.9
    for i in range(count + 1):                                      # the arches
        d.at(st, 0, min(max(i * f, big), long_ - big))
        ring(d, line, section(big, 0.85, 0.2))
    d.at(st)
    for s in (-1, 1):                                               # between them
        for i in range(count):
            a0, a1 = i * f + (2 * big if i == 0 else big), (i + 1) * f - (2 * big if i == count - 1 else big)
            strip = lambda y0, y1, off, stuff: d.net(stuff, [[((s * (side_at(v, w, h) - off), v, a), (-s, 0, 0), (a / TILE, -v / TILE)) for a in (a0, a1)] for v in (y0, y1)])      # noqa: E731, B023
            edge = lambda v, off, up: d.net(TRIM, [[((s * (side_at(v, w, h) - o), v, a), (0, up, 0), (a / TILE, o)) for a in (a0, a1)] for o in (0.0, off)])      # noqa: E731, B023
            strip(0.0, 0.9, 0.22, TRIM), edge(0.9, 0.22, 1)
            for v in ((3.4, 7.2) if side == "steel" else ()):
                strip(v, v + 0.7, 0.14, BAND), edge(v, 0.14, -1), edge(v + 0.7, 0.14, 1)
            if side != "steel":
                for a in (a0 + (a1 - a0) * 0.28, a0 + (a1 - a0) * 0.72):
                    lights(d, s, w, h, a, 2.2, 7.6, 1.25, 7, 0.06)
    for end, there in ((0.0, doors[0]), (long_, doors[1])):         # the walls at both ends
        hole = (WIDE + 0.3, HIGH + 0.3) if there else None
        d.at(st)
        bulkhead(d, (w, h), hole, STEEL if side == "steel" else FLUTES, end, 1 if end == 0 else -1, over=(7.2, 7.9, BAND) if side == "steel" else (HIGH + 3.0, HIGH + 3.7, STEEL))
        if there:
            e = (d.y.spot(st, 0, 0, end)[0], d.y.spot(st, 0, 0, end)[2])
            portal(d, (e, st[1] + (180 if end == 0 else 0)), back=0.05)
    for x in (-0.34, -0.12, 0.12, 0.34):                            # pipes under the vault, all the way
        top = top_at(x * w, w, h) - 1.25
        d.at(st)
        d.tube(STEEL if abs(x) > 0.2 else TRIM, [(x * w, top, a) for a in (0.0, long_ / 2, long_)], 0.30 if abs(x) > 0.2 else 0.20, 10)
    if stripes:                                                     # lines of light in the floor show the lanes
        for x in (-0.24, 0.24):
            d.net(SEAM, [[((x * w + q, 0.012, a), (0, 1, 0), (0.5 + q, a)) for q in (-0.035, 0.035)] for a in (3.0, long_ - 3.0)])
    d.done()


def far_from(c, heading, far):
    d = ahead(heading)
    return c[0] + d[0] * far, c[1] + d[1] * far


def hull(y, x, z, high, doors):
    """The outside of a square room, for whoever looks at it through a window: without it one would see into it through its walls. doors: (n or s, middle)."""
    e, m = 0.35, y.m
    x, z = (x[0] - e, x[1] + e), (z[0] - e, z[1] + e)
    for side, a, b, n in (("n", (x[0], z[0]), (x[1], z[0]), (0, -1)), ("s", (x[0], z[1]), (x[1], z[1]), (0, 1)), ("w", (x[0], z[0]), (x[0], z[1]), (-1, 0)), ("e", (x[1], z[0]), (x[1], z[1]), (1, 0))):
        mid = next((c for s, c in doors if s == side), None)
        m.wall("Hull%d" % len(m.scene.nodes), HULL, a, b, -9, high + 1, n, mid is not None and (mid - (WIDE + 0.6) - a[0], mid + (WIDE + 0.6) - a[0], 9 + (HIGH + 0.6)))
        long_ = math.dist(a, b)
        for low in (high * 0.62, high * 0.86):                      # rows of small lit windows
            y.shape("HullLights", RIM, [([(a[0] + n[0] * 0.03, low, a[1] + n[1] * 0.03), (b[0] + n[0] * 0.03, low, b[1] + n[1] * 0.03), (b[0] + n[0] * 0.03, low + 0.3, b[1] + n[1] * 0.03), (a[0] + n[0] * 0.03, low + 0.3, a[1] + n[1] * 0.03)],
                                         (n[0], 0, n[1]), [(0, 1), (long_ / 3.2, 1), (long_ / 3.2, 0), (0, 0)])], solid=False)
    m.face("HullTop%d" % len(m.scene.nodes), HULL, (x[0], high + 1, z[0]), (x[1] - x[0], 0, 0), (0, 0, z[1] - z[0]), (0, 1, 0))


def round_hull(y, c, r, high, doors, windows=(), pit=None):
    """The same for a round room, with a low roof. doors: headings (or from, to round one), where the hull leaves just the room a way needs. windows: (from, to) that stay open. pit: (radius, how deep) of a shaft under its floor."""
    q = r + 0.35
    reach = math.degrees(math.asin((WIDE + 0.40) / q))
    gaps = [((sum(d) / 2 if isinstance(d, tuple) else d) - reach, (sum(d) / 2 if isinstance(d, tuple) else d) + reach) for d in doors] + list(windows)
    ways = gaps[:len(doors)]
    marks = sorted({round(k * 5.0, 3) for k in range(72)} | {round(e % 360, 3) for g in gaps for e in g} | {round((f + (t - f) * k / 14) % 360, 3) for f, t in ways for k in range(15)})

    def foot(a):                                                    # the hull ends on the back of a way
        for f, t in ways:
            off = (a - (f + t) / 2 + 180) % 360 - 180
            if abs(off) <= reach + 1e-3:
                return top_at(q * math.sin(math.radians(off)), WIDE + 0.40, HIGH + 0.40)
        return -1.0
    quads, lights_, roof = [], [], []
    for a, b in zip(marks, marks[1:] + [marks[0] + 360]):
        p0, p1, d = far_from(c, a, q), far_from(c, b, q), ahead((a + b) / 2)
        way_, open_ = (any(((a + b) / 2 - f) % 360 < (t - f) % 360 for f, t in some) for some in (ways, gaps[len(doors):]))
        low, low1 = (foot(a), foot(b)) if way_ else (HIGH + 0.35,) * 2 if open_ else (-1.0, -1.0)
        u0, u1 = math.radians(a) * q, math.radians(b) * q
        quads.append(([(p0[0], low, p0[1]), (p1[0], low1, p1[1]), (p1[0], high, p1[1]), (p0[0], high, p0[1])], (d[0], 0, d[1]), [(u0 / 5, -low / 5), (u1 / 5, -low1 / 5), (u1 / 5, -high / 5), (u0 / 5, -high / 5)]))
        o0, o1 = far_from(c, a, q + 0.03), far_from(c, b, q + 0.03)
        for at in (max(high * 0.62, HIGH + 1.0), high - 0.8):
            lights_.append(([(o0[0], at, o0[1]), (o1[0], at, o1[1]), (o1[0], at + 0.28, o1[1]), (o0[0], at + 0.28, o0[1])], (d[0], 0, d[1]), [(u0 / 3.2, 1), (u1 / 3.2, 1), (u1 / 3.2, 0), (u0 / 3.2, 0)]))
        for (r0, h0), (r1, h1) in (((q, high), (q * 0.72, high + r * 0.10)), ((q * 0.72, high + r * 0.10), (q * 0.30, high + r * 0.16)), ((q * 0.30, high + r * 0.16), (0.0, high + r * 0.17))):
            e0, e1, f0, f1 = far_from(c, a, r0), far_from(c, b, r0), far_from(c, a, r1), far_from(c, b, r1)
            corners = [(e0[0], h0, e0[1]), (e1[0], h0, e1[1]), (f1[0], h1, f1[1])] + ([(f0[0], h1, f0[1])] if r1 else [])
            roof.append((corners, (d[0] * 0.3, 1, d[1] * 0.3), [(u0 / 5, r0 / 5), (u1 / 5, r0 / 5), (u1 / 5, r1 / 5), (u0 / 5, r1 / 5)][:len(corners)]))
    if pit:
        for k in range(36):
            p0, p1, d = far_from(c, k * 10.0, pit[0] + 0.35), far_from(c, k * 10.0 + 10, pit[0] + 0.35), ahead(k * 10.0 + 5)
            f0, f1 = far_from(c, k * 10.0, q), far_from(c, k * 10.0 + 10, q)
            quads.append(([(p0[0], -pit[1] - 0.5, p0[1]), (p1[0], -pit[1] - 0.5, p1[1]), (p1[0], -1.0, p1[1]), (p0[0], -1.0, p0[1])], (d[0], 0, d[1]), None))
            quads.append(([(p0[0], -1.0, p0[1]), (p1[0], -1.0, p1[1]), (f1[0], -1.0, f1[1]), (f0[0], -1.0, f0[1])], (0, -1, 0), None))
            quads.append(([(c[0], -pit[1] - 0.5, c[1]), (p1[0], -pit[1] - 0.5, p1[1]), (p0[0], -pit[1] - 0.5, p0[1])], (0, -1, 0), None))
    y.shape("Hull", HULL, quads, solid=False)
    y.shape("HullRoof", HULL, roof, solid=False)
    y.shape("HullLights", RIM, lights_, solid=False)


# ---- what stands in the rooms

def beam_platform(y, st):
    """The end of a short round tunnel: a low platform of slats, lit from below, and rings of light above it. Whoever is beamed aboard stands here."""
    d = Draw(y, "Beam").at(st)
    n = 13
    for i in range(n):                                              # the slats
        a = 0.5 + i * 0.27
        d.box(STEEL if i % 3 == 0 else TRIM, (-1.9, 1.9), (0.0, 0.26), (a, a + 0.20), solid=True)
    d.quad(SEAM, (-1.86, 0.17, 0.5), (1.86, 0.17, 0.5), (1.86, 0.17, 4.0), (-1.86, 0.17, 4.0), (0, 1, 0))
    d.box(TRIM, (-2.15, -1.9), (0.0, 0.32), (0.4, 4.1), solid=True)
    d.box(TRIM, (1.9, 2.15), (0.0, 0.32), (0.4, 4.1), solid=True)
    for a in (1.0, 2.3, 3.6):
        ring(d.at(st, 0, a), arch(WIDE - 0.42, HIGH - 0.42), [(-0.07, 0.0, SEAM), (0.07, 0.0, None)])
    d.at(st)
    d.done()
    y.m.lamp(y.spot(st, 0, 3.7, 2.2), 230, 40, 165, 170)


def pod(y, st, open_=False, size=1.0):
    """A stasis pod: a boat of copper on a foot like a fin, dark red inside, under a shell of violet glass."""
    d = Draw(y, "Pod").at(st)
    k, n, rows, inner, rim = size, 20, [], [], []
    for i in range(n + 1):
        t = -1 + 2 * i / n                                          # from the feet to the head
        wide = 0.62 * k * (1 - abs(t) ** 2.4) ** 0.5
        edge = (1.02 + 0.30 * max(t, 0) ** 2 + 0.10 * min(t, 0) ** 2) * k
        deep = (0.44 * (1 - abs(t) ** 2.2) + 0.03) * k
        ring_, in_ = [], []
        for j in range(13):
            u = math.pi * j / 12
            x, dy = -wide * math.cos(u), -deep * math.sin(u)
            nx, ny = -math.cos(u), -math.sin(u) * 1.2
            ring_.append(((x, edge + dy, t * 1.45 * k), (nx, ny, t * 0.6), (j / 12 * 0.4, t * 0.3)))
            in_.append(((x * 0.93, edge + dy * 0.72 + 0.004, t * 1.38 * k), (-nx, -ny, -t * 0.4), (j / 12 * 0.4, t * 0.3)))
        rows.append(ring_), inner.append(in_)
        rim.append(((wide + 0.015) , edge + 0.01, t * 1.45 * k))
    d.net(COPPER, rows, solid=True)
    d.net(RED, inner)
    for s in (-1, 1):
        d.tube(TRIM, [(s * p[0], p[1], p[2]) for p in rim], 0.032 * k, 8)
    for a in (0.62, 0.86):                                          # rolls for the neck and the head
        d.tube(TRIM, [(x, (0.86 + 0.16 * a) * k, a * k) for x in (-0.24 * k, 0.0, 0.24 * k)], 0.09 * k, 10)
    if not open_:
        glass = []
        for i in range(n + 1):
            t = -1 + 2 * i / n
            wide = 0.60 * k * (1 - abs(t) ** 2.4) ** 0.5
            edge = (1.02 + 0.30 * max(t, 0) ** 2 + 0.10 * min(t, 0) ** 2) * k
            glass.append([((-wide * math.cos(math.pi * j / 12), edge + 0.46 * k * (1 - abs(t) ** 2.2) * math.sin(math.pi * j / 12), t * 1.42 * k), (-math.cos(math.pi * j / 12), math.sin(math.pi * j / 12) * 1.2, t * 0.5), (j / 12, i / n)) for j in range(13)])
        d.net("M01b_glass_violet_S", glass)
    # the foot: a fin that sweeps up to the head, on a round plate
    for s in (-1, 1):
        d.net(TRIM, [[((s * 0.09 * k, h * k, a * k), (s, 0, 0), (a / TILE, -h / TILE)) for h, a in line] for line in (((0.12, -0.55), (0.40, -0.42), (0.68, -0.62)), ((0.12, 0.35), (0.40, 0.55), (0.70, 1.05)))], solid=True)
    for line, na in (((0.12, -0.55), (0.40, -0.42), (0.68, -0.62)), -1), (((0.12, 0.35), (0.40, 0.55), (0.70, 1.05)), 1):
        d.net(STEEL, [[((x * k, h * k, a * k), (0, 0, na), (x, h)) for x in (-0.09, 0.09)] for h, a in line])
    d.lathe(TRIM, [(1.02 * k, 0.0), (1.02 * k, 0.09), (0.94 * k, 0.13), (0.0, 0.13)], sides=36, solid=True)
    d.lathe(SEAM, [(1.035 * k, 0.03), (1.035 * k, 0.06)], sides=36)
    d.done()


def core(y, c, low, high, r, wall_r):
    """The core of the ship: a column of golden fire, discs of turquoise glass round it at several heights, and thin bridges from them to the walls."""
    d = Draw(y, "Core").at((c, 0))
    d.lathe(CORE, [(r * 0.62, low), (r * 0.55, (low + high) / 2), (r * 0.62, high)], sides=28, solid=True)
    for i in range(6):                                              # strands that stand round it
        t = math.radians(60 * i + 20)
        d.tube(CORE, [(math.sin(t + 0.3 * math.sin(k)) * r * (0.92 + 0.10 * math.sin(k * 1.7 + i)), low + (high - low) * k / 12, math.cos(t + 0.3 * math.sin(k)) * r * (0.92 + 0.10 * math.sin(k * 1.7 + i))) for k in range(13)], 0.07, 6)
    for level, wide, arms, turn in ((-4.2, 6.2, 0, 0), (6.4, 5.4, 4, 45), (13.0, 4.6, 4, 0), (18.6, 3.6, 0, 0)):
        d.lathe(DISC, [(wide, level + 0.05), (r + 0.25, level + 0.14)], sides=48, whole=True)
        d.lathe(DISC, [(r + 0.25, level - 0.16), (wide, level - 0.05)], sides=48, whole=True)
        d.lathe(RIM, [(wide + 0.03, level - 0.12), (wide + 0.03, level + 0.16)], sides=48)
        d.lathe(STEEL, [(r + 0.26, level - 0.30), (r + 0.42, level - 0.05), (r + 0.42, level + 0.2), (r + 0.22, level + 0.34)], sides=28)
        for k in range(arms):
            d.at((c, turn + k * 360 / arms))
            steps = [wide * 0.985 + (wall_r - wide) * i / 8 for i in range(9)]
            bend = lambda a: level + 0.9 * ((a - wide) / (wall_r - wide)) ** 2      # noqa: E731, B023
            half = lambda a: 0.75 + 0.9 * ((a - wide) / (wall_r - wide)) ** 2      # noqa: E731, B023
            for up, off in ((1, 0.06), (-1, -0.06)):
                d.net(DISC, [[((s * half(a), bend(a) + off, a), (0, up, 0), (0.62 + s * 0.08, 0.1 + 0.3 * (i % 3))) for s in (-1, 1)] for i, a in enumerate(steps)])
            for s in (-1, 1):
                d.net(RIM, [[((s * (half(a) + 0.01), bend(a) + o, a), (s, 0, 0), (a / 2.6, v)) for a in steps] for o, v in ((-0.11, 1.0), (0.13, 0.0))])
                d.tube(STEEL, [(s * (half(a) + 0.02), bend(a) - 0.14, a) for a in steps], 0.05, 6)
            d.at((c, 0))
    for i in range(6):                                              # horns round its foot
        t = math.radians(60 * i)
        line = [(2.5, -4.1), (2.9, -3.3), (2.8, -2.2), (2.2, -1.2), (1.9, -0.4)]
        d.tube(STEEL, [(math.sin(t) * a, h, math.cos(t) * a) for a, h in line], [0.16, 0.14, 0.11, 0.07, 0.02], 8)
    d.done()


def rail(y, c, r, high=1.0):
    """A rail round a shaft: two pipes on thin posts. An unseen wall behind it holds people back."""
    d = Draw(y, "Rail").at((c, 0))
    circle = lambda q, h: [(math.sin(math.radians(t)) * q, h, math.cos(math.radians(t)) * q) for t in range(0, 361, 6)]      # noqa: E731
    d.tube(STEEL, circle(r, high), 0.05, 8)
    d.tube(TRIM, circle(r, high * 0.55), 0.03, 6)
    d.lathe(TRIM, [(r + 0.16, 0.0), (r + 0.16, 0.10), (r - 0.35, 0.10), (r - 0.35, 0.0)], sides=60)
    d.lathe(SEAM, [(r + 0.17, 0.03), (r + 0.17, 0.07)], sides=60)
    for t in range(0, 360, 15):
        x, z = math.sin(math.radians(t)) * r, math.cos(math.radians(t)) * r
        d.tube(TRIM, [(x, 0.08, z), (x, high, z)], 0.035, 6)
    d.done()
    for t in range(0, 360, 12):
        a, b = ((c[0] + ahead(q)[0] * (r + 0.12), c[1] + ahead(q)[1] * (r + 0.12)) for q in (t, t + 12))
        y.m.block(a, b, 1.6)


def shaft(y, c, r, deep):
    d = Draw(y, "Shaft").at((c, 0))
    d.lathe(FLUTES, [(r, -deep), (r, -1.2)], sides=60, inside=True, solid=True)
    d.lathe(STEEL, [(r, -1.2), (r, 0.0)], sides=60, inside=True, solid=True)
    for h in (-4.0, -8.0):
        d.lathe(BAND, [(r - 0.12, h), (r - 0.12, h + 0.5)], sides=60, inside=True)
    d.lathe(TRIM, [(r, -deep), (0.0, -deep)], sides=40)
    d.done()


def generator(y, st, size=0.60, top=17.0):
    """One of the disc's neutrino generators, held in a ring on a round base, with pipes that go up from it."""
    d = Draw(y, "Generator").at(st)
    r = 9.55 * size
    d.lathe(STEEL, [(r + 1.0, 0.0), (r + 1.0, 0.22), (r + 0.85, 0.34), (r * 0.5, 0.34)], sides=48, solid=True)
    d.lathe(SEAM, [(r + 1.02, 0.07), (r + 1.02, 0.14)], sides=48)
    d.lathe(TRIM, [(r * 0.62, 0.34), (r * 0.50, 1.1), (r * 0.30, 1.6)], sides=36, solid=True)
    mid = 9.69 * size + 0.75
    for i in range(4):                                              # claws that hold it
        t = math.radians(45 + 90 * i)
        line = [(r + 0.6, 0.3), (r + 0.95, mid * 0.45), (r + 0.9, mid), (r + 0.55, mid * 1.35), (r * 0.72, mid * 1.72)]
        d.tube(TILES, [(math.sin(t) * a, h, math.cos(t) * a) for a, h in line], [0.42, 0.36, 0.32, 0.26, 0.12], 10, solid=True)
    d.tube(STEEL, [(0, mid * 1.85, 0), (0, mid * 2.05, 0), (0, top, 0)], 0.8, 14)
    d.lathe(BAND, [(0.84, mid * 2.0), (0.84, mid * 2.07)], sides=24)
    d.done()
    y.m.piece("M01Meshes:m01_neutrino_generator", y.spot(st, 0, mid), -st[1], (size,) * 3, firm=True)


def coupler(y, st, r=1.15, high=1.35):
    """A low drum in which lines of the generators meet. Good to hide behind."""
    d = Draw(y, "Coupler").at(st)
    d.lathe(TRIM, [(r + 0.2, 0.0), (r + 0.2, 0.12), (r, 0.2), (r, high - 0.3), (r - 0.18, high - 0.06), (r - 0.4, high), (0.0, high)], sides=28, solid=True)
    d.lathe(DISC, [(r - 0.42, high + 0.012), (0.0, high + 0.012)], sides=28, whole=True)
    d.lathe(RIM, [(r + 0.012, high * 0.5 - 0.09), (r + 0.012, high * 0.5 + 0.09)], sides=28)
    for i in range(4):
        t = math.radians(45 + 90 * i)
        d.tube(STEEL, [(math.sin(t) * q, h, math.cos(t) * q) for q, h in ((r + 0.05, high - 0.25), (r + 0.16, high * 0.5), (r + 0.14, 0.05))], 0.07, 8)
    d.done()


def case(d, stuff, x, y0, z, w, h, l):
    """A case with short feet. x and z are its middle."""
    d.box(stuff, (x - w / 2, x + w / 2), (y0 + 0.05, y0 + h), (z - l / 2, z + l / 2), solid=True, whole=True, chamfer=0.04)
    for a in (-1, 1):
        for b in (-1, 1):
            d.box(TRIM, (x + a * w * 0.36 - 0.07, x + a * w * 0.36 + 0.07), (y0, y0 + 0.06), (z + b * l * 0.36 - 0.07, z + b * l * 0.36 + 0.07))


def capsule(d, x, y0, z, r, l):
    """A silver capsule that lies in a cradle, along the way."""
    line, mid = [], y0 + r + 0.10
    for k in range(7):
        t = math.pi / 2 * k / 6
        line.append((-l / 2 + r * 0.7 * (1 - math.sin(t)), r * math.sin(t) if k else 0.001))
    line += [(-l / 6, r), (-l / 6 + 0.02, r * 1.05), (l / 6 - 0.02, r * 1.05), (l / 6, r)] + [(-a, q) for a, q in reversed(line)]
    rows = []
    for i, (a, q) in enumerate(line):
        e, f = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
        size = math.hypot(f[0] - e[0], f[1] - e[1])
        na, nr = -(f[1] - e[1]) / size, (f[0] - e[0]) / size
        rows.append([((x + math.sin(t) * q, mid + math.cos(t) * q, z + a), (math.sin(t) * nr, math.cos(t) * nr, na), (t / 6.3, a / TILE)) for t in (2 * math.pi * k / 18 for k in range(19))])
    d.net(STEEL, rows, solid=True)
    for a in (-l * 0.3, l * 0.3):
        d.box(TRIM, (x - r * 0.9, x + r * 0.9), (y0, y0 + r * 0.55), (z + a - 0.08, z + a + 0.08))


def pallet(d, w, l):
    d.box(TRIM, (-w / 2, w / 2), (0.0, 0.16), (-l / 2, l / 2), solid=True)
    for s in (-1, 1):
        d.quad(SEAM, (s * (w / 2 + 0.004), 0.06, -l / 2 + 0.1), (s * (w / 2 + 0.004), 0.06, l / 2 - 0.1), (s * (w / 2 + 0.004), 0.11, l / 2 - 0.1), (s * (w / 2 + 0.004), 0.11, -l / 2 + 0.1), (s, 0, 0))


def cargo(y, st, what):
    """A stack that somebody put there with care, on a plate with a line of light. what: tall, cases, capsules, low."""
    d = Draw(y, "Cargo").at(st)
    dark, gold = "M01b_case_dark_S", "M01b_case_yellow_S"
    if what == "tall":
        pallet(d, 4.6, 5.2)
        for x in (-1.12, 1.12):
            case(d, dark, x, 0.16, 0.0, 2.1, 1.9, 4.8)
        case(d, dark, -1.12, 2.06, 0.0, 2.1, 1.6, 4.8)
        case(d, gold, 1.12, 2.06, -1.2, 1.7, 1.0, 1.9)
        case(d, gold, 1.12, 2.06, 1.0, 1.7, 1.0, 1.9)
    elif what == "cases":
        pallet(d, 3.8, 4.6)
        for x in (-0.92, 0.92):
            for z in (-1.45, 0.0, 1.45):
                case(d, gold if (x > 0) == (z == 0) else dark, x, 0.16, z, 1.7, 0.95, 1.36)
        for x, z in ((-0.92, -0.72), (0.92, 0.72)):
            case(d, gold if x < 0 else dark, x, 1.11, z, 1.6, 0.9, 1.3)
    elif what == "capsules":
        pallet(d, 4.4, 5.0)
        for x in (-1.4, 0.0, 1.4):
            capsule(d, x, 0.16, 0.0, 0.62, 4.5)
        for x in (-0.7, 0.7):
            capsule(d, x, 1.24, 0.0, 0.62, 4.5)
    else:
        pallet(d, 3.4, 3.4)
        for x in (-0.8, 0.8):
            for z in (-0.8, 0.8):
                case(d, dark if x * z > 0 else gold, x, 0.16, z, 1.5, 1.05, 1.5)
    d.done()


def rack(y, st, long_=8.4):
    """Shelves against a wall on the right of the station: capsules below, cases above."""
    d = Draw(y, "Rack").at(st)
    deep, levels = 2.0, (0.25, 2.35, 4.25)
    for a in (-long_ / 2, 0.0, long_ / 2):
        for x in (0.0, deep):
            d.box(TRIM, (x - 0.09, x + 0.09), (0.0, 6.1), (a - 0.09, a + 0.09), solid=True)
    for h in levels:
        d.box(STEEL, (-0.1, deep + 0.1), (h - 0.12, h), (-long_ / 2, long_ / 2), solid=True)
        d.quad(SEAM, (-0.105, h - 0.085, -long_ / 2 + 0.1), (-0.105, h - 0.085, long_ / 2 - 0.1), (-0.105, h - 0.035, long_ / 2 - 0.1), (-0.105, h - 0.035, -long_ / 2 + 0.1), (-1, 0, 0))
    q = long_ / 4
    for a in (-q, q):
        capsule(d, 0.55, levels[0], a, 0.50, 3.4)
        capsule(d, 1.62, levels[0], a, 0.50, 3.4)
    for i, a in enumerate((-1.55 * q, -0.5 * q, 0.5 * q, 1.55 * q)):
        case(d, "M01b_case_yellow_S" if i in (1, 2) else "M01b_case_dark_S", 1.0, levels[1], a, 1.5, 1.15 if i % 2 else 0.95, 1.5)
        if i != 2:
            case(d, "M01b_case_dark_S" if i else "M01b_case_yellow_S", 1.0, levels[2], a, 1.5, 1.0, 1.5)
    d.done()


def crane(y, st, w, h, along):
    """A beam across the hall with a hook that carries one more case."""
    d = Draw(y, "Crane").at(st)
    top = h - 3.4
    x = side_at(top, w, h) - 0.9
    d.box(STEEL, (-x, x), (top, top + 0.7), (along - 0.35, along + 0.35))
    d.quad(SEAM, (-x, top - 0.004, along - 0.05), (x, top - 0.004, along - 0.05), (x, top - 0.004, along + 0.05), (-x, top - 0.004, along + 0.05), (0, -1, 0))
    d.box(TRIM, (3.6, 5.6), (top - 0.5, top + 0.9), (along - 0.7, along + 0.7))
    for a in (4.0, 5.2):
        d.tube(TRIM, [(a, top - 0.4, along), (a, top - 4.0, along)], 0.04, 6)
    case(d, "M01b_case_dark_S", 4.6, top - 5.6, along, 2.2, 1.6, 3.0)
    d.done()


def throne(y, st):
    """Thor's seat: a round step, slabs of pale blocks that lean outwards on both sides, and rolls of dark metal between them. Who sits there looks along the station."""
    d = Draw(y, "Throne").at(st)
    d.lathe(TRIM, [(2.6, 0.0), (2.6, 0.16), (2.45, 0.24), (0.0, 0.24)], sides=48, solid=True)
    d.lathe(SEAM, [(2.615, 0.05), (2.615, 0.10)], sides=48)
    for s in (-1, 1):                                               # the slabs: each narrows and leans as it goes up
        low = [(0.50, -0.74), (0.96, -0.82), (1.02, 0.52), (0.58, 0.56)]
        high = [(0.84, -1.12), (1.26, -1.20), (1.30, -0.44), (0.92, -0.40)]
        level = lambda t: [(s * (a[0] + (b[0] - a[0]) * t), 0.24 + 2.55 * t, a[1] + (b[1] - a[1]) * t) for a, b in zip(low, high)]      # noqa: E731, B023
        for k in range(4):
            a, b = level(k / 4), level((k + 1) / 4)
            for i, n in enumerate(((0, 0, -1), (s, 0, 0), (0, 0, 1), (-s, 0, 0))):
                j = (i + 1) % 4
                d.quad(TILES if n[2] == 0 else STEEL, a[i], a[j], b[j], b[i], n, solid=True)
        d.quad(STEEL, *level(1.0), (0, 1, 0))
    d.box(TRIM, (-0.52, 0.52), (0.24, 0.58), (-0.45, 0.40), solid=True, chamfer=0.05)
    for h, a in ((0.80, -0.42), (1.05, -0.50), (1.30, -0.58), (1.55, -0.66)):
        d.tube(TRIM, [(-0.52 - 0.05 * h, h, a), (0.0, h, a), (0.52 + 0.05 * h, h, a)], 0.13, 12, solid=True)
    d.done()


def great_window(y, st, r=4.3, mid=4.75, what=EARTH):
    """The round window of the bridge: a carved ring as tall as a house, and in it what lies outside: the sea of the Earth with the sun on it, or another surface. The station looks at it from its middle."""
    d = Draw(y, "Window").at(st)
    circle = lambda q, a, n, t0=0: [((math.sin(2 * math.pi * k / 72) * q, mid + math.cos(2 * math.pi * k / 72) * q, a), n(2 * math.pi * k / 72), (k / 72 * 5, q / TILE)) for k in range(73)]      # noqa: E731
    flat, out_, in_ = (lambda t: (0, 0, -1)), (lambda t: (math.sin(t), math.cos(t), 0)), (lambda t: (-math.sin(t), -math.cos(t), 0))
    d.net(what, [[(p, (0, 0, -1), (0.5 + p[0] / (2 * r), 0.5 - (p[1] - mid) / (2 * r))) for p, _, _ in circle(q, 0.0, flat)] for q in (0.001, r)], solid=True)
    for stuff, q0, a0, q1, a1, n in ((TRIM, r, 0.0, r, -0.45, in_), (TILES, r, -0.45, r + 0.34, -0.62, flat), (STEEL, r + 0.34, -0.62, r + 0.78, -0.62, flat), (TRIM, r + 0.78, -0.62, r + 0.98, -0.40, flat), (TRIM, r + 0.98, -0.40, r + 0.98, 0.6, out_)):
        d.net(stuff, [circle(q0, a0, n), circle(q1, a1, n)], solid=True)
    for k in range(24):                                             # blocks set into the ring
        t = 2 * math.pi * k / 24
        c, s = math.cos(t), math.sin(t)
        p = lambda q, x, a: (s * q + c * x, mid + c * q - s * x, a)      # noqa: E731, B023
        w, q0, q1 = 0.34 if k % 3 else 0.20, r + 0.40, r + 0.74
        d.quad(TRIM if k % 3 else COPPER, p(q0, -w, -0.70), p(q0, w, -0.70), p(q1, w, -0.70), p(q1, -w, -0.70), (0, 0, -1))
        for a, b, n in (((q0, -w), (q0, w), (-s, -c, 0)), ((q1, -w), (q1, w), (s, c, 0)), ((q0, -w), (q1, -w), (-c, s, 0)), ((q0, w), (q1, w), (c, -s, 0))):
            d.quad(TRIM, p(*a, -0.62), p(*b, -0.62), p(*b, -0.70), p(*a, -0.70), n)
    d.done()
    y.m.lamp(y.spot(st, 0, mid + 0.6, -3.2), 330, 64, 160, 120)


def sleeper(y, st, size=1.0):
    """The disc's Asgard on his back in a pod, seen through its glass. The disc has only what a standing pod shows of him, from the chest up."""
    from newmap import turned
    up, along = (0.0, 1.0, 0.0), ahead(st[1])
    along = (along[0], 0.0, along[1])
    side = (up[1] * along[2] - up[2] * along[1], up[2] * along[0] - up[0] * along[2], up[0] * along[1] - up[1] * along[0])
    k, mid = 1.12 * size, (0.67, 1.27, 0.02)                        # the middle of the piece as it is on the disc: he looks along x
    at = y.spot(st, 0, 1.06 * size, 0.42 * size)
    at = tuple(at[i] - k * (up[i] * mid[0] + along[i] * mid[1] + side[i] * mid[2]) for i in range(3))
    y.m.piece("as_pod_man", at, size=(k, k, k))
    y.m.scene.nodes[-1]["rotation"] = turned(up, along, side)


def hologram(y, c, r=2.1):
    """A round table, and over it the ship drawn in lines of light: a slim neck, a broad head and a stern with two arms."""
    d = Draw(y, "Hologram").at((c, 0))
    d.lathe(TRIM, [(r + 0.35, 0.0), (r + 0.35, 0.10), (r + 0.15, 0.18), (r * 0.62, 0.30), (r * 0.52, 0.62), (r * 0.80, 0.86), (r + 0.10, 0.94), (r + 0.10, 1.04), (r - 0.06, 1.08)], sides=48, solid=True)
    d.lathe(SEAM, [(r + 0.365, 0.03), (r + 0.365, 0.07)], sides=48)
    d.lathe(RIM, [(r + 0.11, 0.955), (r + 0.11, 1.025)], sides=48)
    d.lathe(DISC, [(r - 0.06, 1.08), (0.0, 1.08)], sides=48, whole=True)
    light, mid, long_ = "M03_lite_cyan", 1.95, 2 * r * 0.86
    #        along  half the width, height, how high its middle lies
    ribs = ((0.00, 0.06, 0.04, 0.02), (0.06, 0.30, 0.10, 0.02), (0.15, 0.46, 0.15, 0.03), (0.25, 0.40, 0.15, 0.03), (0.33, 0.17, 0.11, 0.00), (0.46, 0.13, 0.10, -0.01), (0.58, 0.16, 0.13, 0.00),
            (0.68, 0.34, 0.20, 0.02), (0.80, 0.42, 0.24, 0.03), (0.92, 0.36, 0.20, 0.02), (1.00, 0.20, 0.10, 0.02))
    at = lambda t, w, h, up, a, side=0.0: (side + w * math.copysign(abs(math.cos(a)) ** 0.7, math.cos(a)), mid + up + h * math.copysign(abs(math.sin(a)) ** 0.7, math.sin(a)), (0.5 - t) * long_)      # noqa: E731
    for t, w, h, up in ribs:
        d.tube(light, [at(t, w, h, up, math.pi * k / 9) for k in range(19)], 0.0075, 5)
    for k in range(12):
        d.tube(light, [at(t, w, h, up, math.pi * k / 6) for t, w, h, up in ribs], 0.0065, 5)
    for s in (-1, 1):                                               # the arms of the stern
        arm = ((0.60, 0.03, 0.02), (0.68, 0.09, 0.07), (0.82, 0.11, 0.09), (0.95, 0.08, 0.06), (1.02, 0.02, 0.02))
        for t, w, h in arm:
            d.tube(light, [at(t, w, h, 0.0, math.pi * k / 6, s * 0.72) for k in range(13)], 0.006, 5)
        for k in range(6):
            d.tube(light, [at(t, w, h, 0.0, math.pi * k / 3, s * 0.72) for t, w, h in arm], 0.0055, 5)
        for t in (0.76, 0.88):
            d.tube(light, [(s * 0.38, mid + 0.02, (0.5 - t) * long_), (s * 0.62, mid, (0.5 - t) * long_)], 0.012, 5)
    d.done()
    y.m.lamp((c[0], 2.7, c[1]), 170, 34, 140, 110)


def tiers(y, c, r, middle, foot, headings):
    """The archive's floor: two rings of steps down to the foot of the crystal, their edges lit, with ramps that take turns."""
    d = Draw(y, "Tiers").at((c, 0))
    step = foot / 2
    for a, b, high, low in ((r, middle, 0.0, step), (middle, 0.0, step, foot)):
        d.lathe(FLUTES, [(a, high - 0.16), (a, low)], sides=72, solid=True)
        d.lathe(STEEL, [(a + 0.02, high + 0.012), (a - 0.05, high - 0.02), (a - 0.05, high - 0.16)], sides=72)
        d.lathe(SEAM, [(a - 0.055, high - 0.07), (a - 0.055, high - 0.11)], sides=72)
        d.lathe(DECK, [(a, low), (b, low)], sides=72, solid=True)
    d.done()
    quads, sides = [], []
    for turn, top, end, high, low in [(h, r + 0.05, r - 3.6, 0.0, step) for h in headings] + [(h + 45, middle + 0.05, middle - 3.5, step, foot) for h in headings]:
        st, across = (c, turn), right(turn)
        quads.append(([y.spot(st, -1.6, high, top), y.spot(st, 1.6, high, top), y.spot(st, 1.6, low, end), y.spot(st, -1.6, low, end)], (0, 1, 0), None))
        for s in (-1, 1):
            sides.append(([y.spot(st, s * 1.6, high, top), y.spot(st, s * 1.6, low, top), y.spot(st, s * 1.6, low, end)], (s * across[0], 0, s * across[1]), [(0, 0), (0, 0.3), (0.7, 0.3)]))
    y.shape("Ramp", DECK, quads)
    y.shape("RampSide", STEEL, sides)


def crystal(y, c, low, high, r):
    """The memory of the ship: a column of crystal held by horns, with rings of glass round it."""
    d = Draw(y, "Crystal").at((c, 0))
    d.lathe("M03_lite_crystal", [(r, low), (r * 0.86, (low + high) / 2), (r, high)], sides=14, solid=True)
    d.lathe(STEEL, [(r + 0.95, low), (r + 0.95, low + 0.22), (r + 0.55, low + 0.36), (r + 0.10, low + 0.42)], sides=48, solid=True)
    d.lathe(SEAM, [(r + 0.965, low + 0.07), (r + 0.965, low + 0.13)], sides=48)
    for level, wide in ((3.6, 4.4), (6.4, 5.4), (9.4, 4.6)):
        d.lathe(DISC, [(wide, level + 0.05), (r + 0.2, level + 0.12)], sides=48, whole=True)
        d.lathe(DISC, [(r + 0.2, level - 0.14), (wide, level - 0.05)], sides=48, whole=True)
        d.lathe(RIM, [(wide + 0.03, level - 0.11), (wide + 0.03, level + 0.14)], sides=48)
        d.lathe(STEEL, [(r + 0.22, level - 0.28), (r + 0.38, level - 0.05), (r + 0.38, level + 0.2), (r + 0.18, level + 0.32)], sides=28)
    for i in range(6):
        t = math.radians(60 * i)
        d.tube(STEEL, [(math.sin(t) * a, low + h, math.cos(t) * a) for a, h in ((r + 0.85, 0.1), (r + 1.10, 0.9), (r + 0.95, 1.9), (r + 0.45, 2.7), (r + 0.12, 3.2))], [0.13, 0.12, 0.09, 0.06, 0.02], 8)
    d.done()
