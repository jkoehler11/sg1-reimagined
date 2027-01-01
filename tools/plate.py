#!/usr/bin/env python3
"""The armour of the Jaffa, painted anew into content/people: run after costumes.py (which calls it).

    .venv/bin/python tools/plate.py

The original has it in 256 dots, with dirt and light painted in; enlarged that became blotches. Here only its lines are used, traced by hand (thousandths of
the picture): plates with rolled edges, grooves between them, gilded frames, ribs over blackened steel with the scales of a serpent cut in. Dents, scratches and
wear lie where they are on the body, so nothing is stretched. Skin on the second picture stays as it was.
"""
import os
import shutil

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

from cloth import OUT, PLAIN, places
from faces import bell, bumps, soft, value_noise
from people import HERE, blur, linear, screen, unit

SIZE = 2048
TORSO, HEAD = "Jaffa_serpent_Tex.utx.light_serpent_torso", "Jaffa_serpent_Tex.utx.light_serpent_head"
STEEL, BLACKENED, GOLD = np.array([0.335, 0.338, 0.35]), np.array([0.085, 0.088, 0.095]), np.array([0.74, 0.47, 0.17])

# ---- the collar: eleven plates in front, eleven behind
FRONT = [[(515, 592), (675, 665), (668, 692), (517, 664)], [(524, 672), (600, 681), (668, 700), (660, 728), (556, 725), (538, 700)],
         [(558, 733), (600, 731), (661, 737), (661, 767), (630, 769), (587, 783)], [(585, 790), (615, 779), (661, 775), (670, 794), (606, 824)],
         [(602, 836), (673, 799), (702, 834), (648, 889), (625, 868)], [(658, 889), (706, 836), (739, 861), (714, 905), (690, 902)],
         [(724, 909), (744, 863), (784, 879), (766, 917)], [(772, 919), (788, 881), (820, 884), (819, 923)], [(824, 925), (827, 884), (861, 882), (869, 928)],
         [(876, 932), (865, 882), (896, 869), (923, 927)], [(930, 924), (902, 865), (920, 850), (966, 905)]]
SPOKES = [[(480, 665), (518, 667)], [(498, 728), (554, 729)], [(560, 798), (586, 787)], [(574, 848), (604, 833)], [(634, 914), (655, 893)], [(700, 928), (722, 910)],
          [(762, 940), (769, 921)], [(819, 954), (821, 926)], [(876, 960), (872, 932)], [(944, 966), (927, 929)]]
TOPS = [(28, 893), (75, 908), (118, 920), (180, 922), (240, 921), (300, 920), (350, 918), (390, 912), (420, 902), (452, 892), (488, 887)]
FEET = [(14, 977), (56, 988), (108, 993), (146, 993), (176, 992), (240, 990), (310, 993), (354, 994), (399, 993), (445, 983), (494, 963), (526, 942)]
COLUMNS = [(28, 893, 14, 977), (71, 907, 57, 988), (119, 920, 109, 993), (155, 922, 147, 993), (178, 922, 176, 992), (241, 921, 240, 990), (313, 920, 310, 993),
           (353, 917, 354, 994), (386, 913, 400, 993), (420, 902, 444, 983), (456, 890, 494, 963), (488, 887, 526, 942)]
# ---- the breast: a strip with slanting bars, and the grooves of the cuirass
BARS = [[(611, 14), (557, 75)], [(650, 20), (592, 79)], [(690, 27), (632, 88)], [(728, 36), (672, 96)], [(766, 46), (705, 105)], [(800, 57), (742, 114)]]
STRIP = [(530, 6), (583, 9), (650, 18), (728, 34), (802, 56), (770, 122), (742, 115), (672, 98), (592, 81), (520, 72)]
BAND = [(536, 79), (592, 82), (672, 98), (742, 115), (800, 134), (795, 152), (740, 131), (670, 115), (600, 103), (530, 97)]
CUIRASS = [[(619, 106), (624, 160), (627, 220), (632, 280), (637, 325), (633, 370), (634, 400), (645, 440), (660, 480), (675, 515), (688, 545)],
           [(640, 118), (642, 160), (645, 200), (653, 240), (663, 270), (667, 290), (658, 307), (637, 330)], [(685, 122), (687, 180), (693, 215), (697, 240), (688, 282)],
           [(688, 505), (712, 488), (740, 478), (760, 476)], [(430, 300), (480, 285), (540, 292), (590, 300), (633, 304)], [(470, 470), (520, 440), (580, 425), (637, 418)]]
SKIRT = [[(790, 139), (862, 140), (900, 144), (985, 168)], [(826, 48), (890, 48), (956, 48)], [(826, 63), (890, 63), (956, 62)], [(760, 430), (800, 446), (856, 459), (1000, 461)]]
FLUTES = [[(812, 142), (796, 250), (793, 340), (802, 478)], [(866, 142), (865, 300), (868, 482)], [(921, 152), (921, 300), (924, 482)]]
# ---- the greaves: what lies between the ribs
BETWEEN = [[(8, 527), (45, 536), (100, 542), (150, 542), (200, 532), (245, 507), (288, 466), (292, 503), (255, 545), (215, 570), (160, 585), (100, 591), (60, 588), (18, 566)],
           [(26, 598), (80, 620), (130, 620), (190, 609), (235, 588), (270, 560), (296, 538), (297, 578), (258, 612), (215, 638), (165, 654), (110, 664), (65, 656), (36, 640)],
           [(44, 672), (80, 690), (120, 700), (160, 694), (205, 672), (250, 648), (298, 617), (298, 652), (250, 675), (205, 702), (165, 722), (120, 732), (80, 726), (42, 708)],
           [(334, 462), (380, 481), (420, 502), (450, 520), (450, 572), (425, 566), (390, 540), (360, 515), (335, 500)],
           [(338, 540), (365, 555), (390, 580), (420, 592), (450, 604), (450, 652), (425, 636), (390, 615), (360, 598), (341, 584)],
           [(342, 622), (375, 634), (400, 652), (425, 676), (450, 684), (450, 712), (420, 708), (395, 688), (372, 662), (342, 654)]]
GREAVE = [(-5, 480), (18, 490), (38, 515), (105, 519), (180, 513), (220, 492), (255, 460), (283, 425), (302, 423), (324, 408), (352, 418), (385, 434), (420, 460), (455, 476), (455, 830), (-5, 830)]
# ---- second picture: belt, foot, shoulder, bracer
INLAY = [(35, 64), (100, 60), (180, 50), (262, 42), (320, 48), (370, 62), (415, 86), (455, 114), (489, 134), (489, 172), (430, 153), (390, 141), (340, 127), (260, 117), (200, 123),
         (150, 134), (110, 154), (70, 181), (36, 199)]
BELT = [[(6, 50), (100, 44), (180, 32), (262, 17), (300, 20), (340, 32), (380, 52), (420, 75), (450, 102), (478, 124)],
        [(4, 226), (42, 225), (70, 206), (100, 186), (130, 167), (170, 154), (210, 149), (260, 147), (310, 149), (350, 157), (390, 166), (430, 178), (495, 192)]]
PLAQUE = [(492, 86), (596, 88), (596, 112), (694, 117), (704, 194), (668, 196), (640, 222), (610, 246), (590, 250), (550, 236), (520, 208), (492, 194)]
# the plaque: bands plaited across each other, and the ribs at its ends
PLAIT = [[(536, 140), (560, 152), (585, 172)], [(533, 160), (556, 172), (577, 190)], [(530, 181), (560, 199), (588, 222), (606, 242)], [(552, 124), (580, 142), (603, 160)],
         [(654, 128), (622, 145), (596, 168), (577, 194)], [(658, 146), (630, 163), (606, 186), (588, 218)], [(658, 166), (636, 182), (616, 204), (602, 236)], [(656, 188), (640, 202), (626, 226)]]
RIBS = [[(505, 124), (501, 196)], [(516, 124), (512, 200)], [(527, 124), (523, 206)], [(664, 122), (668, 198)], [(676, 122), (681, 197)], [(688, 122), (694, 197)]]
LAMES = [[(700, 132), (740, 132), (757, 119), (775, 125), (800, 134)], [(755, 118), (758, 150), (758, 180), (757, 200), (750, 222), (738, 243), (715, 255), (695, 270), (684, 279)],
         [(808, 160), (803, 190), (797, 225), (783, 252), (765, 268), (750, 282), (735, 296), (724, 312)], [(830, 190), (815, 230), (805, 250), (795, 265), (782, 282), (770, 300), (765, 322)],
         [(870, 222), (858, 240), (848, 272), (835, 298), (815, 326)], [(560, 288), (610, 262), (652, 262), (668, 273), (684, 279), (735, 296), (770, 306), (850, 316)]]
SHOULDER = [(566, 722), (578, 716), (600, 727), (620, 732), (636, 725), (642, 706), (662, 690), (695, 667), (732, 653), (778, 650), (830, 656), (861, 660), (868, 675), (882, 684), (897, 683),
            (906, 666), (940, 674), (990, 690), (990, 852), (968, 838), (940, 812), (920, 787), (900, 778), (893, 764), (880, 764), (875, 784), (866, 808), (853, 825), (838, 832),
            (800, 838), (768, 838), (740, 834), (705, 837), (660, 841), (625, 842), (604, 862), (566, 862)]
WRAPS = [[(585, 772), (640, 762), (670, 745), (708, 729), (760, 716), (820, 706), (878, 698), (930, 706), (975, 726)],
         [(585, 830), (630, 818), (690, 804), (760, 798), (830, 788), (880, 760), (920, 764), (965, 790)]]
OVAL = [(106, 712), (125, 714), (140, 728), (147, 750), (146, 778), (140, 804), (133, 832), (121, 858), (106, 872), (88, 870), (70, 856), (60, 836), (57, 814), (60, 788), (65, 760), (74, 738), (88, 720)]
LENS = [(104, 731), (118, 731), (128, 740), (127, 762), (120, 800), (113, 832), (103, 850), (90, 852), (79, 843), (75, 828), (77, 808), (82, 778), (90, 748)]
BRACER = [[(101, 690), (70, 730), (48, 765), (43, 800), (45, 840), (52, 880), (58, 915), (50, 960), (44, 990)], [(4, 815), (27, 850), (33, 878), (45, 900), (43, 935), (33, 955), (20, 975)],
          [(140, 840), (133, 865), (122, 895), (106, 915), (92, 950), (78, 990)], [(118, 625), (108, 692)], [(150, 640), (146, 690), (152, 730), (158, 765), (152, 805), (140, 840)]]
SLOTS = [[(124, 628), (147, 632), (141, 702), (111, 696)], [(71, 888), (99, 898), (88, 940), (70, 990), (46, 984), (60, 930)]]


def curve(points, closed):
    """A soft line through the points; corners stay corners."""
    p = np.array(points, float)
    n, out = len(p), []
    for i in range(n if closed else n - 1):
        a, b = p[i], p[(i + 1) % n]
        before, after = p[i - 1] if closed or i else a, p[(i + 2) % n] if closed or i + 2 < n else b
        def bend(u, v, w):                                  # 1 where the line goes straight on, 0 at a corner
            s, t = v - u, w - v
            if not s.any() or not t.any():
                return 0
            return np.clip((s @ t / np.linalg.norm(s) / np.linalg.norm(t) - 0.55) * 3.3, 0, 1)
        long = np.linalg.norm(b - a)
        ta = (b - before) / max(np.linalg.norm(b - before), 1e-6) * long * bend(before, a, b) + (b - a) * (1 - bend(before, a, b))
        tb = (after - a) / max(np.linalg.norm(after - a), 1e-6) * long * bend(a, b, after) + (b - a) * (1 - bend(a, b, after))
        for t in np.linspace(0, 1, 13)[:-1]:
            out.append((2 * t ** 3 - 3 * t ** 2 + 1) * a + (t ** 3 - 2 * t ** 2 + t) * ta + (3 * t ** 2 - 2 * t ** 3) * b + (t ** 3 - t ** 2) * tb)
    if not closed:
        out.append(p[-1])
    return np.array(out)


class Sheet:
    """A picture to work on: height in metres and what is gilded, blackened, worn."""
    def __init__(self, name, mesh, who="jaffa"):
        self.name = name
        self.p, self.on, _ = places(who, mesh, SIZE)
        near = distance_transform_edt(~self.on, return_distances=False, return_indices=True)
        self.near = near
        self.p = self.p[near[0], near[1]].astype(np.float32)
        self.p[..., 0] = np.abs(self.p[..., 0])
        step = (np.linalg.norm(np.diff(self.p, axis=0, append=self.p[-1:]), axis=-1) + np.linalg.norm(np.diff(self.p, axis=1, append=self.p[:, -1:]), axis=-1)) / 2
        good = ((step > 5e-5) & (step < 0.002) & self.on).astype(np.float32)
        self.dot = np.clip(blur(step * good, 12) / (blur(good, 12) + 1e-4), 0.0003, 0.0012).astype(np.float32)      # metres of a dot
        self.h, self.gold, self.black = (np.zeros((SIZE, SIZE), np.float32) for _ in range(3))

    def far(self, points, closed=False, fill=False, room=80):
        """Around a line: where, and how far (m) each dot is from it; of a filled shape more than 0 within."""
        q = curve(points, closed or fill) * SIZE / 1000
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int) - room, 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + room, SIZE)
        w, h, k = x1 - x0, y1 - y0, 3
        im = Image.new("L", (w * k, h * k))
        d = ImageDraw.Draw(im)
        at = [tuple((v - [x0, y0]) * k) for v in q]
        cut = np.s_[y0:y1, x0:x1]
        small = lambda a: np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((w, h), Image.BOX))
        if fill:
            d.polygon(at, fill=255)
            a = np.asarray(im) > 0
            out = small(distance_transform_edt(a) - distance_transform_edt(~a)) / k
        else:
            d.line(at + ([at[0]] if closed else []), fill=255, width=1)
            out = small(distance_transform_edt(np.asarray(im) == 0)) / k
        return cut, out * self.dot[cut]

    def groove(self, points, wide=0.0013, deep=0.0013, rim=0.0005, closed=False):
        cut, d = self.far(points, closed)
        self.h[cut] += rim * bell(d - 2.6 * wide, 1.3 * wide) - deep * bell(d, wide)

    def lame(self, points, high=0.0016, closed=False):
        """The rolled edge of a plate that lies over the next."""
        cut, d = self.far(points, closed)
        self.h[cut] += high * np.sqrt(np.clip(1 - (d / 0.0026) ** 2, 0, 1)) - 0.0011 * bell(d - 0.0040, 0.0011)

    def frame(self, points, wide=0.0030, high=0.0011, deep=0.0005):
        """A gilded rim round a plate, a groove outside it."""
        cut, d = self.far(points, fill=True)
        rim = soft(d, 0, 0.0005) * (1 - soft(d, wide, wide + 0.0005))
        self.h[cut] += high * rim * np.sqrt(np.clip(1.05 - ((d - wide / 2) / (wide / 2 + 0.0004)) ** 2, 0, 1)) - deep * soft(d, wide, wide + 0.0012) - 0.0012 * bell(d + 0.0014, 0.0011)
        self.gold[cut] = np.maximum(self.gold[cut], rim)

    def recess(self, points, deep=0.0026, scales=0.0085):
        """Sunk and blackened, with scales cut in."""
        cut, d = self.far(points, fill=True)
        inside = soft(d, -0.0006, 0.0010)
        plain, scales = float(scales > 0), scales or 0.01
        dot = float(np.median(self.dot[cut]))
        y, x = np.mgrid[0:d.shape[0], 0:d.shape[1]].astype(np.float32) * dot / scales
        cut_in, high = np.zeros_like(d), np.zeros_like(d)
        free = np.ones_like(d, bool)
        for back in (1, 0, -1):                             # the lowest row that covers a dot is seen
            row = np.floor(y * 2) + back
            dx = np.mod(x + 0.5 * np.mod(row, 2), 1) - 0.5
            r = np.hypot(dx, y - row * 0.5)
            here = free & (r < 0.56)
            high[here] = (0.35 + 0.65 * soft(0.56 - r, 0, 0.13) - 0.5 * r)[here]
            free &= ~here
        clear = soft(d, 0.0016, 0.0030) * plain
        self.h[cut] += -deep * inside + 0.00075 * high * clear + 0.0008 * bell(d + 0.0016, 0.0013)
        self.black[cut] = np.maximum(self.black[cut], inside)

    def wear(self, seed):
        """Dents, pits and scratches, on the body and not on the picture."""
        p = self.p
        dents = value_noise(p / 0.021, seed)
        self.h += 0.00050 * value_noise(p / 0.075, seed + 1) + 0.00026 * np.minimum(dents, 0.25) - 0.00022 * soft(value_noise(p / 0.0036, seed + 2), 0.55, 0.9)
        rng = np.random.default_rng(seed)
        im = Image.new("L", (SIZE * 2, SIZE * 2))
        d = ImageDraw.Draw(im)
        for _ in range(3600):
            x, y = rng.integers(0, SIZE, 2)
            if not self.on[y, x]:
                continue
            long, turn = min(rng.gamma(1.6, 0.007), 0.06) / self.dot[y, x], rng.normal(0.6, 0.8)
            dx, dy = np.cos(turn) * long, np.sin(turn) * long
            d.line([(2 * x, 2 * y), (2 * x + dx + rng.normal(0, 1.5), 2 * y + dy), (2 * (x + dx), 2 * (y + dy))], fill=int(rng.integers(40, 230)), width=int(rng.integers(1, 3)))
        self.cuts = np.asarray(im.resize((SIZE, SIZE), Image.BOX)).astype(np.float32) / 255
        self.h -= 0.00016 * self.cuts

    def paint(self, seed):
        """Colour and how smooth it is, from the height: rubbed bright on edges, dark and dull where nobody reaches."""
        p, h = self.p, self.h
        k = [max(int(round(m / np.median(self.dot[self.on]))), 1) for m in (0.0022, 0.0060)]
        near, wide = blur(h, k[0]), blur(h, k[1])
        rough = value_noise(p / 0.011, seed + 5)
        edge = np.clip((h - near) / 0.00042, 0, 1) * soft(rough, -0.75, 0.35)
        edge = np.maximum(edge, 0.55 * np.clip((h - wide) / 0.0011, 0, 1) * soft(rough, -0.3, 0.6))
        deep = np.clip(np.maximum((near - h) / 0.00050, (wide - h) / 0.0013), 0, 1)
        broad = 1 + 0.16 * value_noise(p / 0.09, seed + 6) + 0.08 * value_noise(p / 0.030, seed + 7, True) + 0.05 * rough
        gold, black = self.gold * (1 - 0.8 * soft(value_noise(p / 0.007, seed + 8), 0.45, 0.75) * (1 - 0.4 * deep)), self.black * (1 - 0.85 * edge)
        c = STEEL * (1 - black[..., None]) + BLACKENED * black[..., None]
        c = c * (1 - gold[..., None]) + GOLD * gold[..., None]
        c = c * broad[..., None]
        shine = np.array([0.60, 0.60, 0.61]) * (1 - gold[..., None]) + np.array([0.95, 0.68, 0.32]) * gold[..., None]
        c = c + (shine - c) * (0.62 * edge)[..., None]
        grime = deep * (0.75 + 0.25 * rough)
        c = c * (1 - 0.80 * grime[..., None]) + np.array([0.020, 0.016, 0.011]) * (0.55 * grime)[..., None]
        c = c * (1 + 0.45 * self.cuts * (1 - deep))[..., None]
        smooth = 0.60 + 0.06 * rough + 0.07 * value_noise(p / 0.05, seed + 9) + 0.17 * edge + 0.10 * gold - 0.42 * grime - 0.16 * black - 0.15 * self.cuts
        return np.clip(c, 0.004, 0.95).astype(np.float32), np.clip(smooth, 0.08, 0.95).astype(np.float32)

    def bumps(self):
        b = bumps(self.p, self.h, self.on)
        return b[self.near[0], self.near[1]]


def write(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), compress_level=1)


def torso():
    s = Sheet(TORSO, "light_serpent_torso")
    for q in FRONT:
        s.frame(q)
    for q in SPOKES:
        s.groove(q, 0.0012, 0.0014, 0.0003)
    for a, b in zip(COLUMNS[:-1], COLUMNS[1:]):            # behind: a gilded band above, plates with a rim below
        at = lambda c, t: (c[0] + (c[2] - c[0]) * t, c[1] + (c[3] - c[1]) * t)
        inner = lambda u, v, t: (u[0] + (v[0] - u[0]) * t, u[1] + (v[1] - u[1]) * t)
        gap = 2.2 / max(b[0] - a[0], 1)
        a0, a1, b0, b1 = at(a, 0), at(a, 0.98), at(b, 0), at(b, 0.98)
        s.frame([inner(a0, b0, gap), inner(a0, b0, 1 - gap), inner(a1, b1, 1 - gap), inner(a1, b1, gap)], 0.0028)
    s.lame([(14, 906), (60, 921), (113, 935), (180, 938), (240, 937), (300, 936), (350, 933), (392, 926), (425, 915), (460, 904), (494, 899)], 0.0012)
    s.recess(STRIP, 0.0012, 0.0)
    for q in BARS:
        cut, d = s.far(q)
        bar = 1 - soft(d, 0.0018, 0.0024)
        s.h[cut] += 0.0017 * np.sqrt(np.clip(1 - (d / 0.0024) ** 2, 0, 1))
        s.gold[cut] = np.maximum(s.gold[cut], bar)
    cut, d = s.far(BAND, fill=True)
    s.h[cut] += 0.0018 * soft(d, -0.0005, 0.0016) - 0.0009 * bell(d + 0.0018, 0.0012)
    s.black[cut] *= 1 - soft(d, -0.0005, 0.0005)
    for q in CUIRASS:
        s.groove(q, 0.0019, 0.0022, 0.0009)
    for q in SKIRT:
        s.lame(q)
    for q in FLUTES:
        s.groove(q, 0.0016, 0.0012, 0.0007)
    for q in BETWEEN:
        s.recess(q)
    cut, d = s.far(GREAVE, fill=True)
    mail = np.zeros((SIZE, SIZE), np.float32)
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) * 1000 / SIZE
    mail[(x < 472) & (y < 560)] = 1
    mail[cut] *= 1 - soft(d, -0.0004, 0.0004)
    mail[(x < 472) & (y >= 560)] = 0
    s.h[cut] += 0.0013 * np.sqrt(np.clip(1 - ((d - 0.0022) / 0.0026) ** 2, 0, 1))
    s.wear(11)
    s.h *= 1 - 0.92 * mail
    c, smooth = s.paint(11)
    under = soft(-d, 0, 0.012)                              # the mail darkens under the edge of the greave
    links = np.array([0.15, 0.152, 0.16]) * (1 + 0.18 * value_noise(s.p / 0.10, 31))[..., None]
    shade = np.ones((SIZE, SIZE), np.float32)
    shade[cut] = 0.45 + 0.55 * np.clip(under, 0, 1)
    c = c * (1 - mail[..., None]) + links * shade[..., None] * mail[..., None]
    n = s.bumps()
    write(TORSO + "_c", np.dstack([screen(c), 1 - 0.5 * mail]))
    write(TORSO + "_n", np.dstack([n * 0.5 + 0.5, smooth * (1 - mail) + 0.55 * mail]))
    print("torso: height %.1f to %.1f mm, %.1f%% gold, %.1f%% blackened" % (s.h[s.on].min() * 1000, s.h[s.on].max() * 1000, s.gold[s.on].mean() * 100, s.black[s.on].mean() * 100), flush=True)


def old(end):
    """The second picture before this tool: its skin is kept."""
    kept = os.path.join(PLAIN, HEAD + end + ".png")
    if not os.path.exists(kept):
        os.makedirs(PLAIN, exist_ok=True)
        made = os.path.join(OUT, HEAD + end + ".png")
        shutil.copy2(made if os.path.exists(made) else os.path.join(HERE, "content/hd", HEAD + end + ".png"), kept)
    return np.dstack([np.asarray(k.resize((SIZE, SIZE), Image.LANCZOS)) for k in Image.open(kept).convert("RGBA").split()]).astype(np.float32) / 255      # one by one: together they would be multiplied with the alpha


def head():
    s = Sheet(HEAD, "light_serpent_head")
    c0, n0 = old("_c"), old("_n")
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) * 1000 / SIZE
    box = lambda x0, y0, x1, y1: (x > x0) & (x < x1) & (y > y0) & (y < y1)
    # which dots are metal: the pieces of belt and foot (above the cap), the sole, the bracer, and the traced shoulder
    belt = box(0, 0, 440, 260) & (y < np.interp(x, [0, 60, 110, 180, 260, 330, 440], [260, 236, 206, 180, 170, 178, 205])) | box(440, 84, 560, 260) & (y > np.interp(x, [440, 482, 495], [0, 100, 84])) | box(556, 86, 712, 262) & (y > np.interp(x, [556, 600, 712], [86, 105, 112]))
    foot = box(560, 40, 1000, 345) & (y > np.interp(x, [560, 640, 690, 700, 745, 760, 900], [262, 240, 225, 40, 40, 40, 200])) & ~(x > 895)
    foot &= ~(box(560, 40, 735, 240) & (y < np.interp(x, [560, 680, 735], [400, 45, 45])) & (y < 250) & (x < 684))
    metal = belt | foot | box(0, 620, 200, 1000) | box(120, 885, 345, 1000)
    metal = blur(metal.astype(np.float32), 1)
    cut, d = s.far(SHOULDER, fill=True)
    metal[cut] = np.maximum(metal[cut], soft(d, -0.0004, 0.0004))
    # belt
    s.recess(INLAY)
    for q in BELT:
        s.lame(q, 0.0018)
    pc, pd = s.far(PLAQUE, fill=True)
    s.h[pc] += soft(pd, -0.0005, 0.0014) * 0.0026 + 0.0012 * np.sqrt(np.clip(1 - ((pd - 0.0020) / 0.0022) ** 2, 0, 1))
    for q in PLAIT:
        s.groove(q, 0.0011, 0.0024, 0.0011)
    for q in RIBS:
        s.groove(q, 0.0010, 0.0020, 0.0009)
    s.groove([(494, 119), (600, 119), (694, 121)], 0.0012, 0.0020, 0.0010)
    for q in LAMES:
        s.lame(q, 0.0019)
    s.h[cut] += 0.0022 * soft(d, 0, 0.0014) * (d > -1) + 0.0014 * np.sqrt(np.clip(1 - ((d - 0.0026) / 0.0030) ** 2, 0, 1))
    for q in WRAPS:
        s.lame(q, 0.0021)
    for q in BRACER:
        s.groove(q, 0.0015, 0.0020, 0.0008)
    for q in SLOTS:
        s.recess(q, 0.0018, 0.0060)
    s.groove(OVAL, 0.0020, 0.0024, 0.0011, closed=True)
    lc, ld = s.far(LENS, fill=True)                         # a polished stone in a gilded ring
    s.h[lc] += 0.0030 * np.sqrt(np.clip(ld / 0.010, 0, 1)) - 0.0012 * bell(ld, 0.0009)
    ring = bell(ld + 0.0018, 0.0014)
    s.h[lc] += 0.0012 * ring
    s.gold[lc] = np.maximum(s.gold[lc], soft(ring, 0.25, 0.6))
    s.wear(23)
    c, smooth = s.paint(23)
    stone = np.zeros((SIZE, SIZE), np.float32)
    stone[lc] = soft(ld, 0.0002, 0.0010)
    c = c * (1 - stone[..., None]) + np.array([0.016, 0.075, 0.050]) * (1 + 0.5 * value_noise(s.p / 0.006, 41))[..., None] * stone[..., None]
    smooth = smooth * (1 - stone) + 0.92 * stone
    # skin beside the shoulder piece: the old rim and its painted shadow go
    skin = linear(c0[..., :3])
    bad = np.zeros((SIZE, SIZE), bool)
    bad[cut] = (d > -0.010) & box(560, 600, 1000, 870)[cut]
    from_ = distance_transform_edt(bad, return_distances=False, return_indices=True)
    fill = skin[from_[0], from_[1]]
    fill = np.dstack([blur(fill[..., k], 7) for k in range(3)])
    soft_ = blur(bad.astype(np.float32), 5)[..., None]
    skin = skin * (1 - soft_) + fill * soft_
    skin[cut] *= (1 - 0.45 * bell(np.minimum(d, 0), 0.0045))[..., None]      # and a real one
    m = metal[..., None]
    n = s.bumps()
    o = n0[..., :3] * 2 - 1
    o = o * (1 - soft_) + np.array([0, 0, 1.0]) * soft_
    n = unit(o * (1 - m) + n * m)
    write(HEAD + "_c", np.dstack([screen(skin * (1 - m) + c * m), metal * (1 - stone * 0.0)]))
    write(HEAD + "_n", np.dstack([n * 0.5 + 0.5, n0[..., 3] * (1 - metal) + smooth * metal]))
    print("head: height %.1f to %.1f mm, %.0f%% metal" % (s.h[s.on].min() * 1000, s.h[s.on].max() * 1000, metal[s.on].mean() * 100), flush=True)


def main():
    torso()
    head()


if __name__ == "__main__":
    main()
