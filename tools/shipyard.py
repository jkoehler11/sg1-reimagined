#!/usr/bin/env python3
"""Shapes for a ship that is grown more than built, for tools/newmissions.py: corridors that bend, round rooms under domes, ribs, strips of light
and windows. Nothing here is from the disc. Places are metres as in Godot; a heading is in degrees, 0 to the north (-z), 90 to the east.

A corridor is a cross-section drawn along stations, which a Turtle leaves behind as it walks and turns. A drum is a round room with doors.
"""
import array
import math

TILE = 5.12
STEP = 2.56


def ahead(h):
    return math.sin(math.radians(h)), -math.cos(math.radians(h))


def right(h):
    return math.cos(math.radians(h)), math.sin(math.radians(h))


class Turtle:
    def __init__(self, at, heading):
        self.at, self.h = at, heading

    def go(self, long_):
        """Stations along a straight piece, the first where it stands."""
        n = max(1, round(long_ / STEP))
        d, a = ahead(self.h), self.at
        out = [((a[0] + d[0] * long_ * i / n, a[1] + d[1] * long_ * i / n), self.h) for i in range(n + 1)]
        self.at = out[-1][0]
        return out

    def turn(self, degrees, radius):
        """Stations along a bend, to the right if the angle is positive."""
        side = 1 if degrees > 0 else -1
        r, d = right(self.h), ahead(self.h)
        c = (self.at[0] + side * r[0] * radius, self.at[1] + side * r[1] * radius)
        n = max(2, round(abs(math.radians(degrees)) * radius / STEP))
        out = []
        for i in range(n + 1):
            f = math.radians(abs(degrees)) * i / n
            out.append(((c[0] + radius * (-side * r[0] * math.cos(f) + d[0] * math.sin(f)), c[1] + radius * (-side * r[1] * math.cos(f) + d[1] * math.sin(f))), self.h + degrees * i / n))
        self.at, self.h = out[-1][0], self.h + degrees
        return out


def join(*parts):
    out = list(parts[0])
    for p in parts[1:]:
        out += p[1:]
    return out


class Yard:
    """Draws into a map of tools/newmap.py."""

    def __init__(self, m):
        self.m, self.n = m, 0

    def shape(self, word, stuff, quads, tag=None, solid=True, hidden=False, cls="StaticMeshActor", **more):
        """One piece from flat parts (three or four corners, the way it is seen from, where on the picture or None). With a tag a script can show or hide it."""
        if not quads:
            return None
        pos, nor, uv, idx = array.array("f"), array.array("f"), array.array("f"), array.array("H")
        for pts, normal, uvs in quads:
            base = len(pos) // 3
            if uvs is None:
                uvs = [(p[0] / TILE, p[2] / TILE) for p in pts]
            for p, t in zip(pts, uvs):
                pos.extend(p)
                nor.extend(normal)
                uv.extend(t)
            u, v = [pts[1][k] - pts[0][k] for k in range(3)], [pts[2][k] - pts[0][k] for k in range(3)]
            cross = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
            front = sum(a * b for a, b in zip(cross, normal)) > 0
            for t in ((0, 1, 2), (0, 2, 3))[:len(pts) - 2]:
                idx.extend(base + i for i in (t if front else (t[0], t[2], t[1])))
        return self.mesh(word, stuff, pos, nor, uv, idx, tag, solid, hidden, cls, **more)

    def mesh(self, word, stuff, pos, nor, uv, idx, tag=None, solid=True, hidden=False, cls="StaticMeshActor", **more):
        """One piece from corners that are ready."""
        m = self.m
        self.n += 1
        name = "%s%d" % (word, self.n)
        if tag or not solid or cls != "StaticMeshActor":
            name = m.actor(cls, at=(0, 0, 0), Tag=tag or cls, bCollideActors=solid, bBlockActors=solid, bBlockPlayers=solid, **more).split("'")[1]
            if hidden:
                m.more["hidden"].append(name)
        material = m.disc_stuff(*stuff) if isinstance(stuff, tuple) else m.stuff(stuff)
        m.scene.meshes.append({"name": name, "primitives": [m.scene.primitive({"POSITION": pos, "NORMAL": nor, "TEXCOORD_0": uv}, idx, material)]})
        m.scene.nodes.append({"name": name, "mesh": len(m.scene.meshes) - 1})
        return name

    @staticmethod
    def spot(st, x, y=0.0, along=0.0):
        """A place beside a station: x to its right, y up, along its way."""
        (px, pz), h = st[0], st[1]
        r, d = right(h), ahead(h)
        return (px + x * r[0] + along * d[0], y, pz + x * r[1] + along * d[1])

    def loft(self, word, stations, edges, **how):
        """Draws a cross-section along stations. An edge is (x0, y0, x1, y1, stuff), x to the right; `edges` may also be a function of the step's number.
        Each side is seen from the middle of the way."""
        by_stuff, far = {}, 0.0
        for i in range(len(stations) - 1):
            a, b = stations[i], stations[i + 1]
            long_ = math.dist(a[0], b[0])
            for x0, y0, x1, y1, stuff in (edges(i) if callable(edges) else edges):
                dx, dy = x1 - x0, y1 - y0
                size = math.hypot(dx, dy)
                n2 = (-dy / size, dx / size)
                if n2[0] * (0 - (x0 + x1) / 2) + n2[1] * (1.6 - (y0 + y1) / 2) < 0:
                    n2 = (-n2[0], -n2[1])
                r = right((a[1] + b[1]) / 2)
                normal = (n2[0] * r[0], n2[1], n2[0] * r[1])
                pts = [self.spot(a, x0, y0), self.spot(a, x1, y1), self.spot(b, x1, y1), self.spot(b, x0, y0)]
                if abs(dy) < abs(dx) * 0.3:
                    uvs = None                                      # floors and ceilings lie as the world does, so that they go on from room to room
                else:
                    v0, v1 = -y0 / TILE, -y1 / TILE
                    if abs(dx) > 0.01:                              # a slanted side: along its own length
                        v1 = v0 - size / TILE * (1 if y1 > y0 else -1)
                    uvs = [(far / TILE, v0), (far / TILE, v1), ((far + long_) / TILE, v1), ((far + long_) / TILE, v0)]
                by_stuff.setdefault(stuff, []).append((pts, normal, uvs))
            far += long_
        return [self.shape(word, stuff, quads, **how) for stuff, quads in by_stuff.items()]

    def cap(self, word, st, wide, high, stuff, door=None, back=False, **how):
        """A wall across the way at a station, with a door (half its width, its height) in the middle. It is seen from behind the station, or from ahead of it with `back`."""
        d = ahead(st[1])
        normal = (d[0], 0, d[1]) if back else (-d[0], 0, -d[1])
        parts = [(-wide / 2, wide / 2, 0, high)] if not door else [(-wide / 2, -door[0], 0, high), (door[0], wide / 2, 0, high), (-door[0], door[0], door[1], high)]
        quads = []
        for x0, x1, y0, y1 in parts:
            if x1 - x0 > 0.01 and y1 - y0 > 0.01:
                uvs = [(x0 / TILE, -y0 / TILE), (x1 / TILE, -y0 / TILE), (x1 / TILE, -y1 / TILE), (x0 / TILE, -y1 / TILE)]
                quads.append(([self.spot(st, x0, y0), self.spot(st, x1, y0), self.spot(st, x1, y1), self.spot(st, x0, y1)], normal, uvs))
        return self.shape(word, stuff, quads, **how)

    def rib(self, word, st, outline, deep, thick, stuff):
        """A rib round the cross-section at a station: `outline` are the corners from the floor on the left over the top to the floor on the right."""
        mid_x, mid_y = 0.0, sum(p[1] for p in outline) / len(outline)
        inner = []
        for k, (x, y) in enumerate(outline):                       # each corner goes towards the middle
            pull = math.hypot(mid_x - x, mid_y - y)
            inner.append((x + (mid_x - x) / pull * deep * (1.4 if 0 < k < len(outline) - 1 else 1.0), y + (mid_y - y) / pull * deep * (1.4 if 0 < k < len(outline) - 1 else 0.0)))
        inner[0], inner[-1] = (outline[0][0] + deep, 0.0), (outline[-1][0] - deep, 0.0)
        quads, d = [], ahead(st[1])
        for k in range(len(outline) - 1):
            (x0, y0), (x1, y1), (i0, j0), (i1, j1) = outline[k], outline[k + 1], inner[k], inner[k + 1]
            size = math.hypot(i1 - i0, j1 - j0)
            n2 = (-(j1 - j0) / size, (i1 - i0) / size)
            if n2[0] * (mid_x - (i0 + i1) / 2) + n2[1] * (mid_y - (j0 + j1) / 2) < 0:
                n2 = (-n2[0], -n2[1])
            r = right(st[1])
            uv = [(0, 0), (0, size / TILE), (thick / TILE, size / TILE), (thick / TILE, 0)]
            quads.append(([self.spot(st, i0, j0, -thick / 2), self.spot(st, i1, j1, -thick / 2), self.spot(st, i1, j1, thick / 2), self.spot(st, i0, j0, thick / 2)], (n2[0] * r[0], n2[1], n2[0] * r[1]), uv))
            for end, way in ((-thick / 2, -1), (thick / 2, 1)):
                uv = [(0, 0), (size / TILE, 0), (size / TILE, deep / TILE), (0, deep / TILE)]
                quads.append(([self.spot(st, x0, y0, end), self.spot(st, x1, y1, end), self.spot(st, i1, j1, end), self.spot(st, i0, j0, end)], (way * d[0], 0, way * d[1]), uv))
        return self.shape(word, stuff, quads)

    def tube(self, word, stations, look, windows=(), ribs=1, lamps=3, power=True, close=()):
        """A corridor. look: wide, wall (height of the upright part), high, slant (how far the ceiling is narrower on each side), and the surfaces.
        windows: (side, first step, last step). power: its bright strips and lamps come on with the event Power; without, they are always on.
        close: "from" and "to" for a wall at that end."""
        w, hw, high, c = look["wide"] / 2, look["wall"], look["high"], look["slant"]
        glass = {(s, i) for s, a, b in windows for i in range(a, b + 1)}

        def edges(i):
            out = [(-w, 0, w, 0, look["deck"]), (-w + c, high, w - c, high, look["top"])]
            for s in (-1, 1):
                out.append((s * w, hw, s * (w - c), high, look["slant_stuff"]))
                if (s, i) in glass:
                    out += [(s * w, 0, s * w, 0.9, look["stuff"]), (s * w, 0.9, s * w, hw - 0.25, "M03_glass_S"), (s * w, hw - 0.25, s * w, hw, look["stuff"])]
                else:
                    out.append((s * w, 0, s * w, hw, look["stuff"]))
            return out

        self.loft(word, stations, edges)
        low = [(s * (w - 0.03), 0.10, s * (w - 0.03), 0.20, "M03_lite_amber") for s in (-1, 1)]
        self.loft(word + "Low", stations, low, solid=False)
        top = [(s * (w - 0.04), hw - 0.02, s * (w - 0.14), hw + 0.14, look.get("strip", "M03_lite_violet")) for s in (-1, 1)] + [(-0.18, high - 0.03, 0.18, high - 0.03, "M03_lite_white")]
        self.loft(word + "Lit", stations, top, solid=False, **({"tag": "PowerOn", "hidden": True} if power else {}))
        outline = [(-w, 0), (-w, hw), (-w + c, high), (w - c, high), (w, hw), (w, 0)]
        for i, st in enumerate(stations):
            if ribs and i % ribs == 0:
                self.rib(word + "Rib", st, outline, 0.32, 0.5, look["rib"])
            if lamps and i % lamps == 1:
                at = self.spot(st, 0, high - 0.7)
                self.m.lamp(at, 85 if power else 150, 34, 180, 150)
                if power:
                    self.m.actor("TriggerLight", at=at, Tag="Power", LightBrightness=115.0, LightRadius=36.0, LightHue=170, LightSaturation=150)
        for end in close:
            self.cap(word + "End", stations[0] if end == "from" else stations[-1], look["wide"], high, look["stuff"], back=end == "from")

    def space(self, x, z, low, high, world="n", pictures=None):
        """The stars round the whole ship, far outside every room, and on one side the world below. pictures: what else is on a side."""
        for side, a, b, n in (("n", (x[0], z[0]), (x[1], z[0]), (0, 0, 1)), ("s", (x[1], z[1]), (x[0], z[1]), (0, 0, -1)), ("w", (x[0], z[1]), (x[0], z[0]), (1, 0, 0)), ("e", (x[1], z[0]), (x[1], z[1]), (-1, 0, 0))):
            pts = [(a[0], low, a[1]), (b[0], low, b[1]), (b[0], high, b[1]), (a[0], high, a[1])]
            self.shape("Space", (pictures or {}).get(side) or ("M03_lite_space" if side in world else "M03_lite_stars"), [(pts, n, [(0, 1), (1, 1), (1, 0), (0, 0)])], solid=False)
        self.shape("SpaceTop", "M03_lite_stars", [([(x[0], high, z[0]), (x[1], high, z[0]), (x[1], high, z[1]), (x[0], high, z[1])], (0, -1, 0), [(0, 0), (1, 0), (1, 1), (0, 1)])], solid=False)

    def drum(self, word, c, r, wall, high, doors, look, sides=40, hole=0.0, low=0.0, top="M03_lite_white", windows=()):
        """A round room: upright wall, a dome in two steps and a round light in its top. doors: (heading from the middle, half the width, height).
        hole: the floor is a ring round a hole of this radius. windows: (from, to) headings where the wall is glass. Returns where a way begins behind each door."""
        marks = sorted({round(360.0 * i / sides, 4) for i in range(sides)})
        spans = []
        for h, half, _ in doors:
            d = math.degrees(math.asin(half / r))
            spans.append(((h - d) % 360, (h + d) % 360))

        def within(a, span, loose=1e-6):
            lo, hi = span
            return (lo + loose < a < hi - loose) if lo < hi else (a > lo + loose or a < hi - loose)

        marks = sorted({a for a in marks if not any(within(a, s) for s in spans)} | {round(e, 4) for s in spans for e in s})
        quads, glass, deck, far, out = [], [], [], 0.0, {}
        ring = lambda a, rad, y: (c[0] + ahead(a)[0] * rad, y, c[1] + ahead(a)[1] * rad)      # noqa: E731
        for k, a in enumerate(marks):
            b = marks[(k + 1) % len(marks)]
            mid = (a + ((b - a) % 360) / 2) % 360
            long_ = math.dist(ring(a, r, 0), ring(b, r, 0))
            n = (-ahead(mid)[0], 0, -ahead(mid)[1])
            door = next((d for d, s in zip(doors, spans) if abs(((a - s[0] + 180) % 360) - 180) < 0.01), None)
            seen = any(within(mid, w, -1e-6) for w in windows)
            for y0, y1, into in ((door[2] if door else low, wall, quads),) if not seen else ((low, 1.0, quads), (1.0, wall - 0.5, glass), (wall - 0.5, wall, quads)):
                uvs = [(far / TILE, -y0 / TILE), ((far + long_) / TILE, -y0 / TILE), ((far + long_) / TILE, -y1 / TILE), (far / TILE, -y1 / TILE)]
                into.append(([ring(a, r, y0), ring(b, r, y0), ring(b, r, y1), ring(a, r, y1)], n, uvs))
            if hole:
                deck.append(([ring(a, hole, 0), ring(a, r, 0), ring(b, r, 0), ring(b, hole, 0)], (0, 1, 0), None))
            else:
                deck.append(([(c[0], 0, c[1]), ring(a, r, 0), ring(b, r, 0)], (0, 1, 0), None))
            far += long_
        self.shape(word + "Wall", look["stuff"], quads)
        self.shape(word + "Glass", "M03_glass_S", glass)
        self.shape(word + "Deck", look["deck"], deck)
        rings = [(r, wall), (r * 0.82, wall + (high - wall) * 0.62), (r * 0.42, high)]
        dome, fine = [], 48
        for (r0, y0), (r1, y1), stuff in ((rings[0], rings[1], look["slant_stuff"]), (rings[1], rings[2], look["top"])):
            part, slope = [], math.hypot(r0 - r1, y1 - y0)
            for k in range(fine):
                a, b = 360.0 * k / fine, 360.0 * (k + 1) / fine
                d = ahead((a + b) / 2)
                n = (-d[0] * (y1 - y0) / slope, -(r0 - r1) / slope, -d[1] * (y1 - y0) / slope)
                u0, u1 = r * math.radians(a) / TILE, r * math.radians(b) / TILE
                part.append(([ring(a, r0, y0), ring(b, r0, y0), ring(b, r1, y1), ring(a, r1, y1)], n, [(u0, 0), (u1, 0), (u1, slope / TILE), (u0, slope / TILE)]))
            self.shape(word + "Dome", stuff, part)
        eye = []
        for k in range(fine):
            a, b = 360.0 * k / fine, 360.0 * (k + 1) / fine
            uv = lambda p: (0.5 + (p[0] - c[0]) / (r * 0.84), 0.5 + (p[2] - c[1]) / (r * 0.84))      # noqa: E731
            pts = [(c[0], high, c[1]), ring(a, r * 0.42, high), ring(b, r * 0.42, high)]
            eye.append((pts, (0, -1, 0), [uv(p) for p in pts]))
        self.shape(word + "Eye", top, eye, solid=False)
        for (h, half, tall), s in zip(doors, spans):
            reach = r * math.cos(math.radians(math.degrees(math.asin(half / r)))) - 0.35
            d = ahead(h)
            out[h] = ((c[0] + d[0] * reach, c[1] + d[1] * reach), h)
        return out

    @staticmethod
    def middle(st, r, half):
        """Where the middle of a drum lies whose door a way ends in."""
        d = ahead(st[1])
        reach = r * math.cos(math.asin(half / r)) - 0.35
        return (st[0][0] + d[0] * reach, st[0][1] + d[1] * reach)

    def strip(self, word, c, r, y0, y1, stuff, sides=48, lean=0.0, **how):
        """A band round a middle, seen from inside (or from outside with a negative radius)."""
        quads, rad = [], abs(r)
        for k in range(sides):
            a, b = 360.0 * k / sides, 360.0 * (k + 1) / sides
            d = ahead((a + b) / 2)
            n = (-d[0], 0, -d[1]) if r > 0 else (d[0], 0, d[1])
            p = lambda ang, rr, y: (c[0] + ahead(ang)[0] * rr, y, c[1] + ahead(ang)[1] * rr)      # noqa: E731
            u0, u1 = rad * math.radians(a) / TILE, rad * math.radians(b) / TILE
            quads.append(([p(a, rad, y0), p(b, rad, y0), p(b, rad + lean, y1), p(a, rad + lean, y1)], n, [(u0, -y0 / TILE), (u1, -y0 / TILE), (u1, -y1 / TILE), (u0, -y1 / TILE)]))
        return self.shape(word, stuff, quads, **how)

    def disc(self, word, c, r0, r1, y, stuff, up=True, sides=48, whole=False, **how):
        """A flat ring (or a disc from the middle) at a height, seen from above or below. `whole` lays the picture once over all of it."""
        quads = []
        p = lambda ang, rr: (c[0] + ahead(ang)[0] * rr, y, c[1] + ahead(ang)[1] * rr)      # noqa: E731
        uv = (lambda q: (0.5 + (q[0] - c[0]) / (2 * r1), 0.5 + (q[2] - c[1]) / (2 * r1))) if whole else None
        for k in range(sides):
            a, b = 360.0 * k / sides, 360.0 * (k + 1) / sides
            pts = [p(a, r0), p(a, r1), p(b, r1), p(b, r0)] if r0 > 0 else [(c[0], y, c[1]), p(a, r1), p(b, r1)]
            quads.append((pts, (0, 1 if up else -1, 0), [uv(q) for q in pts] if uv else None))
        return self.shape(word, stuff, quads, **how)

    def put(self, name, st, x=0.0, y=0.0, along=0.0, turn=0.0, **more):
        """One of the disc's pieces beside a station, made for a way to the north and turned with it."""
        self.m.piece(name, self.spot(st, x, y, along), -(st[1] + turn), **more)
