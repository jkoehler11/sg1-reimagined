"""The control console of the Asgard ships in missions 1 and 3, as the show has it: a dark stand, and on it a sheet of brushed bronze that sweeps up to two points
at the back. Egg shapes joined by lines are cut into it, and the Asgard work the ship by moving stones on them; those in use shine.

The disc has a rough block of the same thing (as_control, m01_console) without a picture. The shape here was made by eye after pictures of the show, the size of the stones
after a set that was auctioned. The show also has letters on it; they are left out on purpose, as is all writing on these ships.

    stand(m, at, heading, which)     puts one into a map of tools/newmap.py; whoever works at it looks along the heading (0 is north, 90 east)

tools/shipskin.py draws the sheet's picture (M03_lite_console) from EGGS, LINKS and DOWN, so that the stones lie on the shapes. Lengths are metres.
"""
import array
import math

SHEET = 1.15                                                        # how much of the sheet the picture covers, both ways
DEEP, FRONT, RISE = 0.82, 0.84, 0.60                                # from front to back; how high the front edge is, and how much higher the points are
EGG = (0.040, 0.052)                                                # half as wide and half as long as a stone
# Rows of egg shapes: how far from the front edge along the sheet, and where across it.
EGGS = [(0.62, (-0.33, -0.21, -0.07, 0.08, 0.20, 0.33)), (0.48, (-0.14, -0.015, 0.14, 0.27)), (0.34, (-0.15, -0.01, 0.14))]
KEYS = {(0, 0), (0, 5), (1, 0), (1, 2), (2, 1)}                     # those with a mark inside
LINKS = [((0, 0), (0, 1)), ((0, 2), (0, 3)), ((0, 4), (0, 5)), ((1, 1), (1, 2)), ((2, 0), (2, 1)), ((2, 1), (2, 2))]
DOWN = [((0, 1), 0.20), ((0, 3), 0.17), ((0, 4), 0.20), ((1, 3), 0.17), ((2, 1), 0.17), ((2, 2), 0.20)]      # lines towards the front edge, and where they end
# Which stones lie where: (shining, resting). No two consoles side by side are the same.
STONES = [(((0, 2), (1, 1), (2, 0)), ((0, 4),)), (((0, 1), (1, 2)), ((2, 2), (0, 5))), (((0, 3), (2, 1), (1, 3)), ((1, 0),))]


def half(t):
    """Half the width of the sheet, from the front edge (0) to the points (1)."""
    return 0.43 + 0.13 * t ** 1.6


def high(t):
    return FRONT + RISE * t ** 2.1


def slope(t):
    return RISE * 2.1 * t ** 1.1 / DEEP


STEPS = 400
WALK = [0.0]                                                        # the way along the sheet at each step of its depth
for _i in range(STEPS):
    WALK.append(WALK[-1] + math.hypot(DEEP / STEPS, high((_i + 1) / STEPS) - high(_i / STEPS)))


def along(t):
    f = min(max(t, 0.0), 1.0) * STEPS
    i = min(int(f), STEPS - 1)
    return WALK[i] + (WALK[i + 1] - WALK[i]) * (f - i)


def depth_at(s):
    i = next(i for i in range(STEPS) if WALK[i + 1] >= s)
    return (i + (s - WALK[i]) / (WALK[i + 1] - WALK[i])) / STEPS


def egg(turn):
    """The outline of a stone: blunt towards whoever uses it, narrow away from them."""
    return EGG[0] * math.sin(turn) * (1 - 0.24 * math.cos(turn)), EGG[1] * math.cos(turn)


class Part:
    def __init__(self):
        self.pos, self.nor, self.uv, self.idx = array.array("f"), array.array("f"), array.array("f"), array.array("H")

    def corner(self, p, n, uv):
        size = math.sqrt(sum(c * c for c in n))
        self.pos.extend(p)
        self.nor.extend(c / size for c in n)
        self.uv.extend(uv)
        return len(self.pos) // 3 - 1

    def three(self, a, b, c):
        """Whichever way round makes it seen from where its corners look."""
        p, n = [self.pos[i * 3:i * 3 + 3] for i in (a, b, c)], [sum(self.nor[i * 3 + k] for i in (a, b, c)) for k in range(3)]
        u, v = [p[1][k] - p[0][k] for k in range(3)], [p[2][k] - p[0][k] for k in range(3)]
        cross = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
        if sum(c * c for c in cross) > 1e-16:
            self.idx.extend((a, b, c) if sum(x * y for x, y in zip(cross, n)) > 0 else (a, c, b))

    def net(self, rows):
        """Joins rows of corners to a surface."""
        for r, s in zip(rows, rows[1:]):
            for i in range(len(r) - 1):
                self.three(r[i], r[i + 1], s[i + 1])
                self.three(r[i], s[i + 1], s[i])


def shape(which):
    """The parts of one console by material. It stands on the ground round the origin; its back is at -z, whoever uses it at +z."""
    sheet, stand_, lit, dull = Part(), Part(), Part(), Part()
    z = lambda t: DEEP / 2 - DEEP * t                               # noqa: E731
    far = lambda u: 1 - 0.23 * (1 - abs(u) ** 2.2)                  # noqa: E731    the back edge is cut out round, which leaves the two points
    across, rows = [i / 14 - 1 for i in range(29)], 18
    # the sheet, its thin edge, and its dark back
    top = [[(half(j / rows * far(u)) * u, j / rows * far(u)) for u in across] for j in range(rows + 1)]
    sheet.net([[sheet.corner((x, high(t), z(t)), (0, 1, slope(t)), (x / SHEET + 0.5, 1 - along(t) / SHEET)) for x, t in row] for row in top])
    ring = [(top[j][-1], (1, 0, 0)) for j in range(rows + 1)] + [(p, (0, 0.3, -1)) for p in reversed(top[-1])] + [(top[j][0], (-1, 0, 0)) for j in range(rows, -1, -1)] + [(p, (0, 0, 1)) for p in top[0]]
    sheet.net([[sheet.corner((x, high(t) - d, z(t)), n, (0.02, 0.98)) for (x, t), n in ring] for d in (0, 0.014)])
    # the stand under it goes straight down from the sheet's outline, a finger's width inside
    r = 0.012
    side = [(half(j / rows) - r, j / rows) for j in range(rows + 1)]
    for s in (-1, 1):
        stand_.net([[stand_.corner((s * x, y if y == 0 else high(t) - 0.013, min(max(z(t), -DEEP / 2 + r), DEEP / 2 - r)), (s, 0, 0), (t * 0.16, -(0 if y == 0 else high(t)) / 5.12)) for x, t in side] for y in (0, 1)])
    for line, n in ((top[-1], (0, 0, -1)), (top[0], (0, 0, 1))):
        stand_.net([[stand_.corner((x * (1 - r / 0.5), y if y == 0 else high(t) - 0.013, z(t) - n[2] * r), n, (x / 5.12, -(0 if y == 0 else high(t)) / 5.12)) for x, t in line] for y in (0, 1)])
    # the low box at the front that carries a shelf for the hands
    w, y1, z0, z1 = 0.40, FRONT - 0.035, DEEP / 2 - r, DEEP / 2 + 0.10
    for pts, n in ((((-w, y1, z0), (w, y1, z0), (w, y1, z1), (-w, y1, z1)), (0, 1, 0)), (((-w, 0, z1), (w, 0, z1), (w, y1, z1), (-w, y1, z1)), (0, 0, 1)),
                   (((w, 0, z0), (w, 0, z1), (w, y1, z1), (w, y1, z0)), (1, 0, 0)), (((-w, 0, z0), (-w, 0, z1), (-w, y1, z1), (-w, y1, z0)), (-1, 0, 0))):
        a, b, c, d = [stand_.corner(p, n, ((p[0] + p[2]) / 5.12, -p[1] / 5.12)) for p in pts]
        stand_.net([[a, b], [d, c]])
    # the stones: half an egg each, upright on the sheet
    for part, places in ((lit, STONES[which][0]), (dull, STONES[which][1])):
        for row, k in places:
            s, x0 = EGGS[row][0], EGGS[row][1][k]
            t = depth_at(s)
            size = math.hypot(1, slope(t))
            up, back = (0, 1 / size, slope(t) / size), (0, slope(t) / size, -1 / size)
            rings = []
            for i in range(7):
                a = math.pi / 2 * i / 6
                wide, tall = math.cos(a), math.sin(a) * 0.046 + 0.001
                ring_ = []
                for q in range(21):
                    turn = 2 * math.pi * q / 20
                    ex, ey = egg(turn)
                    p = [x0 * (c == 0) + (ex * wide if c == 0 else 0) + back[c] * ey * wide + up[c] * tall + (0, high(t), z(t))[c] for c in range(3)]
                    n = [(math.sin(turn) * math.cos(a) if c == 0 else 0) + back[c] * math.cos(turn) * math.cos(a) * 0.8 + up[c] * math.sin(a) * 1.1 for c in range(3)]
                    ring_.append(part.corner(p, n, (0.5 + ex * wide / 0.11, 0.5 - ey * wide / 0.11)))
                rings.append(ring_)
            part.net(rings)
    return (("M03_lite_console", sheet), ("M03_hull_dark_S", stand_), ("M03_lite_stone", lit), ("M03_stone_S", dull))


def stand(m, at, heading, which=0):
    name = "asgard_console_%d" % (which % len(STONES))
    if name not in m.made:
        parts = [m.scene.primitive({"POSITION": p.pos, "NORMAL": p.nor, "TEXCOORD_0": p.uv}, p.idx, m.stuff(stuff)) for stuff, p in shape(which % len(STONES))]
        m.scene.meshes.append({"name": name, "primitives": parts})
        m.made[name] = len(m.scene.meshes) - 1
    m.piece(name, at, -heading, firm=True)
