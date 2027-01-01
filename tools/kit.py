#!/usr/bin/env python3
"""Boots, vests, belts and straps of the teams, into content/people: run after cloth.py (which calls it).

    .venv/bin/python tools/kit.py [part of a name]   sews on the folded cloth that cloth.py left in content/people/plain
    .venv/bin/python tools/kit.py last       brings the boots of everyone into the shape of a foot, once

The original's boots are 13 cm wide and as high at the toes as at the instep, and its vests are a photo of black cloth in 512 dots. Here the lines of the vest are
traced by hand (thousandths of the picture) and get what a vest is sewn from: bound edges, stitches, webbing, snaps, eyelets, a zip. The boots are laid out on the
foot itself, in metres: sole, welt, toe cap, laces, a panel of nylon at the shaft. Nothing is added that the original does not have there.
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
from scipy.spatial import cKDTree

import room
import cloth
import hair
import people
import plate
from cloth import OUT
from faces import bell, bumps, soft, value_noise
from people import blur, linear, screen, unit

BLACK, WEBBING, LEATHER, RUBBER = (np.array(c, np.float32) for c in ([0.0170, 0.0170, 0.0175], [0.0235, 0.0232, 0.0228], [0.0135, 0.0125, 0.0118], [0.0150, 0.0148, 0.0145]))
HIDE = 0.33                                                # the alpha that says leather (looks.gd)
LEGS = "sg1_tex.utx.sg1_oneill_legs"

# what is bound with tape: line, width in metres
VESTS = {
    "sg1_tex.utx.sg1_oneill_torso": dict(
        who="oneill", mesh="oneill_torso",
        flaps=[[(299, 646), (288, 684), (284, 703), (289, 718), (305, 726), (340, 733), (400, 734), (440, 738), (462, 733), (470, 720), (473, 690), (466, 648)],
               [(546, 645), (551, 690), (557, 713), (568, 724), (590, 727), (612, 725), (621, 711), (629, 682), (634, 648)],
               [(297, 836), (284, 868), (281, 893), (289, 911), (310, 919), (370, 920), (410, 924), (440, 929), (480, 926), (540, 921), (551, 908), (557, 880), (560, 852), (552, 832)],
               [(767, 48), (760, 75), (757, 100), (762, 118), (780, 124), (820, 128), (870, 131), (904, 131), (913, 122), (918, 90), (920, 52)]],
        edges=[([(808, 312), (811, 400), (813, 480), (812, 530), (800, 578), (770, 610), (720, 634), (666, 657)], 0.014),
               ([(908, 378), (925, 410), (944, 455), (958, 500), (970, 545), (979, 590)], 0.013), ([(706, 888), (760, 890), (820, 899), (890, 905), (972, 906)], 0.012),
               ([(214, 345), (192, 400), (178, 450), (174, 520), (179, 562), (192, 608), (187, 645), (169, 685), (155, 740), (142, 850), (134, 910)], 0.014),
               ([(4, 384), (42, 377), (86, 361), (107, 330), (126, 297)], 0.011)],
        rows=[[(134, 306), (110, 365), (84, 412)], [(190, 316), (166, 370), (146, 436)], [(262, 660), (262, 760)], [(498, 672), (496, 768)], [(290, 765), (400, 778), (478, 762)],
              [(290, 941), (400, 948), (550, 950)], [(556, 740), (556, 792)], [(634, 740), (632, 792)], [(745, 60), (741, 155)], [(934, 70), (938, 155)], [(752, 152), (930, 165)]],
        webs=[[[(5, 533), (62, 533), (121, 535)], 0.013], [[(5, 606), (62, 607), (120, 608)], 0.011], [[(5, 674), (50, 676), (92, 679)], 0.011], [[(5, 741), (50, 742), (88, 743)], 0.010],
              [[(5, 799), (74, 800)], 0.009], [[(5, 850), (40, 851), (72, 852)], 0.010]],
        cuts=[[(45, 541), (45, 600)], [(117, 541), (116, 600)], [(40, 683), (37, 736)], [(92, 683), (87, 736)], [(36, 804), (35, 844)], [(76, 804), (73, 844)]],
        belts=[([(694, 922), (760, 925), (830, 931), (890, 935), (985, 938)], 0.044), ([(0, 957), (125, 957), (250, 958)], 0.044)],
        loops=[([(753, 896), (749, 941)], 0.009), ([(877, 908), (870, 956)], 0.009), ([(838, 920), (836, 953)], 0.024), ([(909, 922), (906, 959)], 0.025), ([(83, 936), (82, 979)], 0.030),
               ([(134, 921), (134, 976)], 0.028), ([(206, 933), (206, 976)], 0.031)],
        snaps=[(591, 698), (839, 931), (908, 936), (83, 951), (134, 948), (207, 948)],
        rings=[(143, 663), (131, 702), (121, 744), (114, 785), (106, 827), (104, 869), (219, 703), (210, 737), (201, 775), (197, 810), (197, 846), (194, 880)],
        cords=[[(143, 663), (163, 690), (185, 716), (210, 737)], [(131, 702), (175, 704), (219, 703)], [(121, 743), (184, 741)], [(161, 747), (201, 775)], [(114, 785), (178, 778)],
               [(153, 772), (197, 810)], [(106, 827), (173, 816)], [(151, 812), (197, 846)], [(104, 869), (176, 853)], [(149, 851), (194, 880)]],
        zips=[[(990, 588), (990, 700), (989, 906)]], black=(715, 30, 962, 196)),
    "sg1_tex.utx.sg1_tealc_torso": dict(
        who="tealc", mesh="tealc_torso",
        flaps=[[(287, 650), (276, 695), (277, 712), (300, 727), (340, 732), (420, 735), (443, 727), (449, 700), (442, 650)],
               [(887, 40), (886, 70), (896, 104), (914, 116), (945, 116), (957, 102), (964, 62), (963, 36)],
               [(270, 808), (265, 868), (271, 889), (292, 898), (360, 899), (400, 908), (450, 906), (498, 898), (508, 878), (518, 812)],
               [(646, 30), (644, 78), (651, 94), (682, 101), (760, 104), (797, 100), (804, 80), (808, 30)]],
        edges=[([(707, 385), (709, 480), (707, 545), (688, 582), (622, 613), (568, 637)], 0.013), ([(806, 372), (826, 410), (850, 470), (868, 530), (882, 580), (886, 700), (879, 800), (872, 890)], 0.012),
               ([(196, 340), (178, 400), (163, 450), (158, 520), (162, 575), (176, 620), (170, 655), (158, 690), (142, 750), (134, 850), (127, 925)], 0.013),
               ([(4, 399), (42, 391), (80, 374), (100, 342), (118, 306)], 0.011)],
        rows=[[(127, 312), (103, 372), (80, 430)], [(180, 322), (156, 385), (138, 448)], [(290, 765), (400, 770), (450, 762)], [(268, 940), (340, 965), (420, 980), (490, 976)], [(648, 128), (740, 140), (812, 142)]],
        webs=[[[(5, 543), (62, 543), (114, 545)], 0.012], [[(5, 621), (62, 621), (112, 622)], 0.011], [[(5, 689), (50, 690), (92, 692)], 0.010], [[(5, 756), (50, 756), (85, 757)], 0.010],
              [[(5, 866), (40, 867), (68, 868)], 0.009]],
        cuts=[[(46, 553), (45, 612)], [(114, 553), (113, 612)], [(41, 696), (38, 748)], [(90, 696), (84, 748)], [(36, 808), (34, 860)], [(74, 808), (72, 860)]],
        belts=[([(590, 909), (650, 912), (715, 917), (780, 925), (850, 932), (900, 934), (985, 938)], 0.057), ([(0, 962), (125, 962), (235, 963)], 0.044)],
        loops=[([(652, 880), (646, 938)], 0.010), ([(774, 891), (767, 950)], 0.010), ([(736, 902), (734, 941)], 0.024), ([(805, 904), (803, 948)], 0.025), ([(75, 940), (74, 985)], 0.028),
               ([(123, 938), (123, 984)], 0.027), ([(190, 938), (190, 984)], 0.029)],
        snaps=[(925, 85), (735, 916), (804, 920), (76, 962), (123, 959), (190, 959)],
        rings=[(138, 681), (127, 718), (118, 760), (111, 801), (103, 842), (102, 883), (207, 719), (198, 753), (191, 792), (187, 826), (187, 860), (185, 894)],
        cords=[[(138, 681), (157, 708), (175, 734), (198, 753)], [(127, 718), (170, 719), (207, 719)], [(118, 759), (174, 756)], [(148, 750), (191, 792)], [(111, 800), (170, 792)], [(144, 787), (187, 826)],
               [(103, 842), (167, 832)], [(143, 826), (187, 860)], [(102, 883), (167, 865)], [(140, 863), (185, 894)]],
        zips=[[(54, 116), (36, 160), (26, 205), (25, 245), (35, 292), (47, 349)]], olive=(0, 104, 134, 366)),
    LEGS: dict(
        who="oneill", mesh="oneill_legs", flaps=[], edges=[], rows=[], webs=[], cuts=[], loops=[], snaps=[(650, 282)], rings=[], cords=[], zips=[],
        belts=[([(671, 22), (668, 100), (662, 170), (650, 260), (640, 348)], 0.034), ([(350, 421), (450, 396), (560, 371), (610, 369), (690, 379), (760, 405), (850, 423), (978, 420)], 0.043)],
        keep=[(645, 104, 688, 168), (763, 386, 818, 442), (583, 343, 594, 393), (675, 353, 693, 402)]),
}


def last(p, bones):
    """Where a dot of the original's boot belongs: a foot 31 cm long, 11 wide and 7 high at the toes."""
    side = np.where(p[..., 0] < 0, -1, 1)
    toe, foot = bones["l toe0"] if "l toe0" in bones else bones["l toe"], bones["l foot"]
    low, middle = toe[1] - 0.0145, abs(foot[0]) + 0.0115
    x, h, z = np.abs(p[..., 0]) - middle, p[..., 1] - low, p[..., 2] - toe[2]
    down = 1 - soft(h, 0.13, 0.20)                         # up in the trousers all stays
    k = np.interp(z, [-0.09, -0.045, -0.01, 0.025, 0.06, 0.090, 0.112], [1, 0.95, 0.84, 0.74, 0.65, 0.63, 0.72])
    h1 = np.where(h > 0.018, 0.018 + (h - 0.018) * k, h)
    h1 = h1 * down + h * (1 - down)
    wide = np.interp(z, [-0.22, -0.12, -0.02, 0.05, 0.11], [0.84, 0.88, 0.87, 0.87, 0.90])
    lip = 1 - soft(h, 0.026, 0.034)                        # the sole stands out from the leather and goes straight down
    wide = wide * (1 + 0.075 * lip * (1 + 0.9 * (1 - soft(h, 0.004, 0.018))))
    x1 = x * (1 + (wide - 1) * down) - 0.009 * soft(z, 0.03, 0.11) * down
    z1 = np.where(z > -0.10, -0.10 + (z + 0.10) * 0.965, -0.10 + (z + 0.10) * 0.93)
    z1 = z1 + lip * (0.0045 * soft(z, 0.05, 0.11) - 0.0035 * soft(-z, 0.15, 0.20)) * (1 + 0.9 * (1 - soft(h, 0.004, 0.018)))
    z1 = z1 * down + z * (1 - down)
    return np.stack([side * (x1 + middle), h1 + low, z1 + toe[2]], -1)


def bones_of(g):
    d = g.doc
    s = d["skins"][0]
    pos = np.linalg.inv(g.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))[:, :3, 3]
    return {d["nodes"][j]["name"].lower().replace("bip01 ", ""): pos[i] for i, j in enumerate(s["joints"])}


def shape(g):
    """Gives a person feet of the right size; does nothing the second time."""
    if g.doc["asset"].get("extras", {}).get("boots"):
        return 0
    b, count = bones_of(g), 0
    for i, one in enumerate(g.doc["meshes"][0]["primitives"]):
        name = hair.what(g, i).lower()
        if "oneill_legs" not in name and "light_serpent_torso" not in name:
            continue
        q = hair.part(g, i)
        t = q["t"] - np.floor(q["t"])
        if "light_serpent" in name:                         # the thighs of the Jaffa came through the skirt at every step
            mail, skirt = (t[:, 0] < 0.472) & (t[:, 1] < 0.5), (t[:, 0] > 0.78) & (t[:, 1] < 0.47)
            hem = np.percentile(q["v"][skirt][:, 1], 2)
            for side in "lr":
                a, c = b[side + " thigh"], b[side + " calf"]
                m = mail & (q["v"][:, 0] * a[0] > 0)
                v = q["v"][m]
                at = a + (c - a) * ((v[:, 1] - a[1]) / (c[1] - a[1]))[:, None]
                q["v"][m] = v + (at - v) * [1, 0, 1] * (0.17 * soft(v[:, 1], hem - 0.09, hem + 0.01))[:, None]
                count += int(m.sum())
            q["n"] = people.smooth_normals([q])[0]
            more = {k: v for k, v in one["attributes"].items() if k.startswith("TEXCOORD_") and k != "TEXCOORD_0"}
            new = cloth.put(g, q, one["material"])
            new["attributes"].update(more)
            g.doc["meshes"][0]["primitives"][i] = new
            continue
        toe = b["l toe0"] if "l toe0" in b else b["l toe"]
        boot = (t[:, 0] < 0.336) & (q["v"][:, 1] < toe[1] + 0.30)
        q["v"][boot] = last(q["v"][boot], b)
        q["n"] = people.smooth_normals([q])[0]
        more = {k: v for k, v in one["attributes"].items() if k.startswith("TEXCOORD_") and k != "TEXCOORD_0"}
        new = cloth.put(g, q, one["material"])
        new["attributes"].update(more)
        g.doc["meshes"][0]["primitives"][i] = new
        count += int(boot.sum())
    if count:
        g.doc["asset"].setdefault("extras", {})["boots"] = 1
    return count


def shape_all():
    for f in sorted(os.listdir(OUT)):
        if f.endswith(".glb"):
            g = people.File(os.path.join(OUT, f))
            if g.doc.get("skins") and shape(g):
                g.write(os.path.join(OUT, f))
                print(f, "has new boots", flush=True)


class Kit(plate.Sheet):
    """A picture as cloth.py left it, and what is sewn on: how high (h), its colour, what of the old bumps goes, and the alpha that names the stuff."""
    def __init__(self, name, spec):
        super().__init__(name, spec["mesh"], spec["who"])
        self.c4 = np.asarray(Image.open(os.path.join(cloth.PLAIN, name + "_folded_c.png")).convert("RGBA")).astype(np.float32) / 255
        self.n4 = np.asarray(Image.open(os.path.join(cloth.PLAIN, name + "_folded_n.png")).convert("RGBA").resize(self.h.shape[::-1], Image.LANCZOS)).astype(np.float32) / 255
        self.c, self.a = linear(self.c4[..., :3]).astype(np.float32), self.c4[..., 3].copy()
        self.flat, self.smooth = np.zeros_like(self.h), self.n4[..., 3].copy()

    def follow(self, points, wide=0.03, closed=False):
        """Around a line: the dots, how far (m) they are across (with a sign: left of the line is more than 0) and along."""
        q = plate.curve(points, closed) * plate.SIZE / 1000
        dot0 = float(np.median(self.dot[np.clip(q[:, 1].astype(int), 0, plate.SIZE - 1), np.clip(q[:, 0].astype(int), 0, plate.SIZE - 1)]))
        room = int(wide / dot0) + 4
        long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
        s = np.arange(0, long[-1], 0.5)
        q = np.c_[np.interp(s, long, q[:, 0]), np.interp(s, long, q[:, 1])]
        x0, y0 = np.maximum(np.floor(q.min(0)).astype(int) - room, 0)
        x1, y1 = np.minimum(np.ceil(q.max(0)).astype(int) + room, plate.SIZE)
        cut = np.s_[y0:y1, x0:x1]
        gy, gx = np.mgrid[y0:y1, x0:x1]
        d, i = cKDTree(q).query(np.stack([gx, gy], -1).reshape(-1, 2), distance_upper_bound=room, workers=4)
        far = ~np.isfinite(d)
        i = np.where(far, 0, i)
        t = np.gradient(q, axis=0)[i]
        off = np.stack([gx, gy], -1).reshape(-1, 2) - q[i]
        sign = np.where(t[:, 0] * off[:, 1] - t[:, 1] * off[:, 0] > 0, -1, 1)
        end = np.abs((off * t).sum(1) / np.maximum(np.linalg.norm(t, axis=1), 1e-6)) > 1.0       # past the ends
        d = np.where(far | end & ((i == 0) | (i == len(q) - 1)), 1e3, d * sign)
        shape_ = gx.shape
        return cut, (d.reshape(shape_) * dot0).astype(np.float32), (s[i].reshape(shape_) * dot0).astype(np.float32)

    def lay(self, cut, on, colour, alpha, flat=0.9):
        """On these dots lies something else."""
        w = on[..., None]
        self.c[cut] = self.c[cut] * (1 - w) + (colour if np.ndim(colour) > 1 else np.asarray(colour)) * w
        self.a[cut] = self.a[cut] * (1 - on) + alpha * on
        self.flat[cut] = np.maximum(self.flat[cut], flat * on)

    def thread(self, cut, d, s, where=1.0, pitch=0.0034, colour=0.040):
        """A row of stitches: thread that dips in at both ends of every stitch, in a slight channel."""
        k = np.mod(s / pitch, 1)
        up = np.sqrt(np.clip(np.sin(np.pi * np.clip(k / 0.74, 0, 1)), 0, 1)) * (k < 0.74)
        row = bell(d, 0.00050) * up * where
        self.h[cut] += 0.00042 * row - 0.00032 * bell(d, 0.0011) * where - 0.0003 * bell(d, 0.0008) * (k >= 0.74) * where
        self.c[cut] += (colour - self.c[cut]) * (0.55 * row)[..., None]

    def tape(self, points, wide=0.010, high=0.0010, over=0.0):
        """Bound edge: ribbed tape with a row of stitches at each side; what lies under it to the right is in its shadow."""
        cut, d, s = self.follow(points, wide / 2 + 0.012)
        half = wide / 2
        on = 1 - soft(np.abs(d), half - 0.0003, half + 0.0003)
        ribs = 0.5 + 0.5 * np.cos(2 * np.pi * s / 0.0016)
        crown = np.sqrt(np.clip(1.08 - (d / (half + 0.0002)) ** 4, 0, 1))
        worn = 1 + 0.12 * value_noise(self.p[cut] / 0.02, 3) + 0.10 * value_noise(self.p[cut] / 0.005, 4)
        self.lay(cut, on, WEBBING * (worn * (0.86 + 0.18 * ribs))[..., None], 0.5)
        self.h[cut] += on * (high * crown + 0.00010 * ribs) - 0.0009 * bell(np.abs(d) - half - 0.0008, 0.0009)
        for e in (-1, 1):
            self.thread(cut, d - e * (half - 0.0022), s)
        if over:                                           # a flap stands off from its pocket
            side = d * np.sign(over)
            gone = soft(side, half, half + 0.0006) * np.exp(-np.clip(side - half, 0, 1) / 0.0040)
            self.h[cut] -= abs(over) * gone
            self.c[cut] *= (1 - 0.62 * gone)[..., None]

    def web(self, points, wide, high=0.0012, colour=WEBBING, ends=False, stitched=True, keep=()):
        """Woven strap: cords along it, bound together in a slant."""
        cut, d, s = self.follow(points, wide / 2 + 0.010)
        half = wide / 2
        on = 1 - soft(np.abs(d), half - 0.0003, half + 0.0003)
        for x0, y0, x1, y1 in keep:
            k = plate.SIZE / 1000
            gy, gx = np.mgrid[cut[0], cut[1]] / k
            on = on * (1 - ((gx > x0) & (gx < x1) & (gy > y0) & (gy < y1)))
        many = max(round(wide / 0.0021), 4)
        u = d / wide * many
        cords = np.abs(np.cos(np.pi * u)) ** 0.7
        weft = 0.5 + 0.5 * np.cos(2 * np.pi * (s / 0.0019 + 0.5 * np.floor(u + 0.5)))
        lip = bell(np.abs(d) - half + 0.0009, 0.0009)
        worn = 1 + 0.16 * value_noise(self.p[cut] / 0.03, 5) + 0.10 * value_noise(self.p[cut] / 0.006, 6) + 0.30 * lip
        self.lay(cut, on, colour * (worn * (0.72 + 0.30 * cords * (0.6 + 0.4 * weft)))[..., None], 0.5)
        self.h[cut] += on * (high + 0.00022 * cords * (0.65 + 0.35 * weft) + 0.00025 * lip) - 0.0010 * bell(np.abs(d) - half - 0.0009, 0.0010) * (1 if not keep else on * 0 + 1)
        if stitched and wide > 0.007:
            for e in (-1, 1):
                self.thread(cut, d - e * (half - 0.0017), s, on)
        self.c[cut] *= (1 - 0.35 * bell(np.abs(d) - half - 0.0015, 0.0018))[..., None]

    def disc(self, at, r):
        k = plate.SIZE / 1000
        x, y = at[0] * k, at[1] * k
        dot = float(self.dot[int(y), int(x)])
        w = int(r / dot * 1.9) + 3
        cut = np.s_[max(int(y) - w, 0):int(y) + w + 1, max(int(x) - w, 0):int(x) + w + 1]
        gy, gx = np.mgrid[cut]
        return cut, np.hypot(gx - x, gy - y) * dot, (gy - y) * dot

    def snap(self, at, r=0.0062):
        """A press stud: blackened cap with a rolled rim."""
        cut, d, _ = self.disc(at, r * 1.35)
        cap = 1 - soft(d, r - 0.0003, r + 0.0003)
        clean = 1 - soft(d, r * 1.25, r * 1.5)              # the photo of a shining one goes
        self.lay(cut, clean, BLACK * 1.1, 0.5, 1.0)
        self.lay(cut, cap, np.array([0.020, 0.020, 0.021]), 0.0, 1.0)
        dome = np.sqrt(np.clip(1 - (d / (r * 1.02)) ** 2, 0, 1))
        self.h[cut] += cap * (0.0011 * dome + 0.0006 * bell(d - r * 0.80, 0.0008) - 0.0005 * bell(d - r * 0.55, 0.0006)) - 0.0008 * bell(d - r - 0.0008, 0.0009)

    def ring(self, at, r=0.0062):
        """An eyelet: a rolled ring round a hole."""
        cut, d, _ = self.disc(at, r * 1.3)
        clean = 1 - soft(d, r * 1.15, r * 1.4)
        self.lay(cut, clean, BLACK * 1.1, 0.5, 1.0)
        rim = np.sqrt(np.clip(1 - ((d - r * 0.76) / (r * 0.30)) ** 2, 0, 1))
        self.lay(cut, soft(rim, 0, 0.4), np.array([0.030, 0.029, 0.028]), 0.0, 1.0)
        hole = 1 - soft(d, r * 0.42, r * 0.5)
        self.lay(cut, hole, BLACK * 0.15, 0.5, 1.0)
        self.h[cut] += 0.0012 * rim - 0.0015 * hole

    def cord(self, points, r=0.0019, colour=(0.026, 0.025, 0.023), where=None):
        """A lace, plaited."""
        cut, d, s = self.follow(points, r + 0.006)
        on = 1 - soft(np.abs(d), r - 0.0002, r + 0.0002)
        round_ = np.sqrt(np.clip(1 - (d / r) ** 2, 0, 1))
        plait = 0.5 + 0.5 * np.cos(2 * np.pi * (s / 0.0030 + np.abs(d) / 0.0034 * np.sign(d)))
        self.lay(cut, on, np.asarray(colour, np.float32) * (0.55 + 0.6 * plait * round_)[..., None], 0.5, 1.0)
        self.h[cut] += on * (0.0024 * round_ + 0.0003 * plait) - 0.0007 * bell(np.abs(d) - r - 0.0006, 0.0008)
        self.c[cut] *= (1 - 0.5 * bell(np.abs(d) - r - 0.0008, 0.0011))[..., None]

    def zip(self, points):
        """Teeth of dark metal between two tapes."""
        cut, d, s = self.follow(points, 0.016)
        band = 1 - soft(np.abs(d), 0.0112, 0.0118)
        ribs = 0.5 + 0.5 * np.cos(2 * np.pi * s / 0.0014)
        self.lay(cut, band, WEBBING * (0.75 + 0.15 * ribs)[..., None], 0.5, 1.0)
        k = np.mod(s / 0.0030 + 0.5 * (d > 0), 1)
        tooth = soft(0.34 - np.abs(k - 0.5), 0, 0.08) * soft(d * np.where(d > 0, 1, -1), -0.001, 0.0) * (1 - soft(np.abs(d), 0.0028, 0.0032))
        self.lay(cut, tooth, np.array([0.060, 0.058, 0.055]), 0.0, 1.0)
        self.h[cut] += 0.0011 * tooth + 0.0004 * band - 0.0010 * bell(np.abs(d) - 0.0036, 0.0008)
        for e in (-1, 1):
            self.thread(cut, d - e * 0.0088, s)

    # ---- on the body instead of on the picture
    def slope(self, f):
        """How much a function of the place changes on a metre of the surface."""
        gx = (np.roll(f, -1, 1) - np.roll(f, 1, 1)) / np.maximum(np.linalg.norm(np.roll(self.p, -1, 1) - np.roll(self.p, 1, 1), axis=-1), 1e-5)
        gy = (np.roll(f, -1, 0) - np.roll(f, 1, 0)) / np.maximum(np.linalg.norm(np.roll(self.p, -1, 0) - np.roll(self.p, 1, 0), axis=-1), 1e-5)
        return blur(np.clip(np.hypot(gx, gy), 0.15, 8).astype(np.float32), 3)

    def boots(self, bones):
        p = self.p
        y_, x_ = np.mgrid[0:plate.SIZE, 0:plate.SIZE].astype(np.float32) * 1000 / plate.SIZE
        boot = (x_ < 337) & self.on | (x_ < 337) & (distance_transform_edt(~self.on) < 14)
        under = boot & (y_ < 372) & (x_ > 40) & (x_ < 192)
        toe, foot = bones["l toe0"] if "l toe0" in bones else bones["l toe"], bones["l foot"]
        x, h, z = p[..., 0] - abs(foot[0]) - 0.0115, p[..., 1] - toe[1] + 0.0145, p[..., 2] - toe[2]
        all_ = np.s_[:, :]
        up = boot & ~under
        noise = lambda size, seed: value_noise(p / size, seed)
        fine, mid, big = noise(0.0016, 51), noise(0.007, 52), noise(0.03, 53)
        # the front of the shaft and the instep: a line from the toes up, and how far along it a dot lies
        ang, r = np.arctan2(h - 0.045, z + 0.062), np.hypot(h - 0.045, z + 0.062)
        ridge = up & (np.abs(x) < 0.010) & (z > -0.075) & (h > 0.03)
        a_ = np.arange(0.12, 1.62, 0.05)
        way = []
        for a0 in a_:
            m = ridge & (np.abs(ang - a0) < 0.05)
            if m.sum() > 30:
                top = np.percentile(r[m], 92)
                way.append((np.cos(a0) * top - 0.062, np.sin(a0) * top + 0.045))
        way = np.array(way)
        long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))]
        s_ = np.arange(0, long[-1], 0.0005)
        line = np.c_[np.interp(s_, long, way[:, 0]), np.interp(s_, long, way[:, 1])]
        d_, i_ = cKDTree(line).query(np.stack([z, h], -1)[up], workers=4)
        s, away = np.zeros_like(h), np.ones_like(h)
        s[up], away[up] = s_[i_], d_
        begin = float(np.interp(0.018, line[::-1, 0], s_[::-1]))      # behind the toe cap
        front = up & (away < 0.024) & (z > -0.09) & (s > begin - 0.004)
        # ---- leather
        flex = bell(z - 0.022, 0.030) * soft(h, 0.03, 0.05)
        crease = np.stack([x / 0.055, (z + 0.35 * h) / 0.0085, h / 0.03], -1).astype(np.float32)
        folds = np.exp(-(value_noise(crease, 57) / 0.22) ** 2)
        ankle = bell(h - 0.135, 0.030) * (1 - soft(h, 0.17, 0.19))
        ring_ = np.exp(-(value_noise(np.stack([x / 0.05, h / 0.010, z / 0.05], -1).astype(np.float32), 58) / 0.25) ** 2)
        self.h[up] = 0
        height = 0.00005 * fine + 0.00008 * noise(0.0032, 59) + 0.00035 * big - 0.0011 * flex * folds - 0.0013 * ankle * ring_
        worn = np.clip(soft(z, 0.055, 0.105) * soft(noise(0.011, 60) + 0.3 * mid, -0.35, 0.5) * 0.9 + 0.35 * flex * (1 - folds) * soft(mid, -0.2, 0.6), 0, 1)
        colour = LEATHER * (1 + 0.16 * big + 0.10 * mid + 0.05 * fine)[..., None] * (1 - 0.45 * flex * folds)[..., None]
        colour = colour + (np.array([0.040, 0.037, 0.034]) - colour) * (0.40 * worn)[..., None]
        smooth = 0.52 + 0.05 * big + 0.07 * mid - 0.05 * np.abs(fine) - 0.20 * worn - 0.12 * flex * folds
        alpha = np.full_like(h, HIDE)
        dirt = (1 - soft(h, 0.026, 0.055)) * soft(noise(0.013, 61) + 0.4 * mid, -0.6, 0.7)
        def lay(on, col, al, sm):
            nonlocal colour, alpha, smooth
            colour = colour * (1 - on[..., None]) + np.asarray(col) * on[..., None]
            alpha, smooth = alpha * (1 - on) + al * on, smooth * (1 - on) + sm * on
        # ---- a panel of nylon at both sides of the shaft
        side = np.abs(x)
        back = z + 0.128 + 0.10 * (h - 0.10)               # 0 at the strip up the heel
        panel = soft(h, 0.0985, 0.0995) * soft(back, 0.0, 0.001) * soft(np.where(front, side - 0.030, 0.02), -0.0004, 0.0004) * (1 - soft(h, 0.187, 0.188)) * up
        lay(panel, BLACK * (1.0 + 0.15 * big)[..., None], 0.5, 0.3)
        height -= 0.0010 * panel
        def seam(f, along, where, groove=0.0007, rows=(0.0022, 0.0048), step=0.0):
            """A cut edge where f is 0 (the side above 0 lies on top) and rows of stitches beside it."""
            nonlocal height, colour
            d = f / self.slope(f)
            near = where * (np.abs(d) < 0.02)
            height += near * (step * soft(d, -0.0003, 0.0004) * np.exp(-np.clip(d, 0, 1) / 0.012) - groove * bell(d + 0.0004, 0.0007))
            colour *= (1 - 0.55 * near * bell(d + 0.0005, 0.0010))[..., None]
            for at in rows:
                k = np.mod(along / 0.0030, 1)
                row = bell(d - at, 0.00045) * np.sqrt(np.clip(np.sin(np.pi * np.clip(k / 0.74, 0, 1)), 0, 1)) * (k < 0.74) * near
                height += 0.00035 * row - 0.00030 * bell(d - at, 0.0010) * near
                colour += (0.045 - colour) * (0.5 * row)[..., None]
        w = up.astype(np.float32)
        round_ = np.arctan2(x, z + 0.03) * 0.075
        body = soft(h, 0.032, 0.035)
        seam((z - 0.047 + 7.0 * x * x).astype(np.float32), x, w * body * (z > 0), step=0.0010)      # toe cap
        seam((-(z + 0.030) - 0.62 * (h - 0.060) + 9.0 * np.clip(h - 0.075, 0, 1) ** 2).astype(np.float32), h, w * body * (h < 0.0985) * (z > -0.09) * (side > 0.018), step=0.0010)     # quarter over vamp
        seam((-(z + 0.098) - 1.1 * np.clip(h - 0.055, -0.03, 1)).astype(np.float32), h, w * body * (h < 0.0975) * (z < -0.05), step=0.0008)      # heel counter
        seam((0.0985 - h).astype(np.float32), round_, w * (away > 0.010) * (~front | (side > 0.030)))
        seam((h - 0.1875).astype(np.float32), round_, w, rows=(0.0022,))
        seam((-back).astype(np.float32), h, w * (h > 0.0985) * (h < 0.1875) * (z < -0.06))
        height += w * 0.0016 * soft(h, 0.190, 0.196) * np.abs(np.cos(np.pi * (h - 0.19) / 0.017)) ** 0.6       # padded collar
        # ---- tongue, facing and laces
        f = front.astype(np.float32)
        tongue = f * (1 - soft(side, 0.0118, 0.0126)) * soft(s, begin - 0.001, begin + 0.001)
        height = height * (1 - tongue) + tongue * (-0.0022 + 0.0004 * mid)
        colour = colour * (1 - 0.45 * tongue)[..., None]
        height += f * 0.0011 * soft(side, 0.0122, 0.0130) * (1 - soft(side, 0.0290, 0.0300)) * soft(s, begin - 0.001, begin + 0.002)
        for at in (0.0142, 0.0278):
            k = np.mod(s / 0.0030, 1)
            row = f * bell(side - at, 0.00045) * (k < 0.74) * soft(s, begin, begin + 0.002)
            height += 0.0003 * row
            colour += (0.045 - colour) * (0.5 * row)[..., None]
        pitch, rows = 0.0205, 7
        def lace(d, along, on):
            nonlocal height
            r0 = 0.0021
            in_ = (1 - soft(np.abs(d), r0 - 0.0002, r0 + 0.0002)) * on
            dome = np.sqrt(np.clip(1 - (d / r0) ** 2, 0, 1))
            plait = 0.5 + 0.5 * np.cos(2 * np.pi * (along / 0.0028 + d / 0.0036))
            lay(in_, np.array([0.027, 0.026, 0.024]) * (0.5 + 0.65 * plait * dome)[..., None], 0.5, 0.3)
            height = height * (1 - in_) + in_ * (0.0016 + 0.0022 * dome + 0.0003 * plait) - on * 0.0006 * bell(np.abs(d) - r0 - 0.0006, 0.0008)
        for i in range(rows):
            at = begin + 0.007 + i * pitch
            if at > s_[-1] - 0.004:
                break
            for e in (-1, 1):
                r1 = np.hypot(x - e * 0.0205, s - at)
                rim = f * np.sqrt(np.clip(1 - ((r1 - 0.0036) / 0.0015) ** 2, 0, 1))
                lay(soft(rim, 0, 0.4), [0.030, 0.029, 0.028], 0.0, 0.6)
                height += 0.0009 * rim
                hole = f * (1 - soft(r1, 0.0021, 0.0025))
                lay(hole, [0.002, 0.002, 0.002], HIDE, 0.2)
                if i + 1 < rows and at + pitch < s_[-1] - 0.004:
                    a, b = np.array([e * 0.0205, at]), np.array([-e * 0.0205, at + pitch])
                    u = (b - a) / np.linalg.norm(b - a)
                    t = (x - a[0]) * u[0] + (s - a[1]) * u[1]
                    lace((x - a[0]) * -u[1] + (s - a[1]) * u[0], t, f * (t > -0.001) * (t < np.linalg.norm(b - a) + 0.001))
            if i == 0:
                lace(s - at, x, f * (side < 0.0205))
        # ---- sole and welt
        sole = up * (1 - soft(h, 0.0285, 0.0292))
        lugs = soft(np.abs(np.mod(round_ / 0.0125, 1) - 0.5), 0.30, 0.36) * (1 - soft(h, 0.0150, 0.0160))
        height = height * (1 - sole) + sole * (0.0020 - 0.0022 * lugs - 0.0011 * bell(h - 0.0195, 0.0009) + 0.00012 * fine)
        lay(sole, RUBBER * (1 + 0.15 * mid + 0.12 * big - 0.5 * lugs)[..., None], HIDE, 0.20 + 0.04 * mid)
        welt = up * soft(h, 0.0285, 0.0290) * (1 - soft(h, 0.0330, 0.0336))
        height = height * (1 - welt) + welt * 0.0024
        k = np.mod(round_ / 0.0046, 1)
        stitch = welt * bell(h - 0.0311, 0.0007) * (k < 0.7)
        height += 0.0004 * stitch - 0.0016 * up * bell(h - 0.0345, 0.0010)
        colour = colour * (1 - 0.6 * up * bell(h - 0.0345, 0.0013))[..., None]
        colour += (0.050 - colour) * (0.55 * stitch)[..., None]
        colour += (np.array([0.052, 0.045, 0.036]) - colour) * (0.34 * dirt * up)[..., None]
        smooth = smooth * (1 - 0.35 * dirt)
        # ---- under it: lugs
        b1 = np.abs(np.mod((z + 0.9 * np.abs(x)) / 0.021, 1) - 0.5)
        tread = soft(b1, 0.13, 0.17) * soft(np.abs(x), 0.0030, 0.0040)
        bottom = under.astype(np.float32)
        height = height * (1 - bottom) + bottom * 0.0040 * (tread - 1)
        lay(bottom, RUBBER * (0.45 + 0.6 * tread + 0.12 * mid)[..., None], HIDE, 0.2)
        m = blur(boot.astype(np.float32), 1)
        self.lay(all_, m, colour.astype(np.float32), alpha, 1.0)
        self.a = np.where(boot, alpha, self.a)
        self.h = self.h * (1 - m) + height.astype(np.float32) * m
        self.smooth = self.smooth * (1 - m) + np.clip(smooth, 0.05, 0.9) * m
        print("  boots: %d dots, the laces run over %.1f cm" % (boot.sum(), (s_[-1] - begin) * 100))

    def finish(self):
        h = self.h
        k = [max(int(round(m / np.median(self.dot[self.on]))), 1) for m in (0.0016, 0.0050)]
        near, wide = blur(h, k[0]), blur(h, k[1])
        deep = np.clip(np.maximum((near - h) / 0.0009, (wide - h) / 0.0024), 0, 1)
        high = np.clip((h - near) / 0.0008, 0, 1)
        c = self.c * (1 - 0.55 * deep + 0.28 * high)[..., None]
        b = bumps(self.p, h, self.on)[self.near[0], self.near[1]]
        o = self.n4[..., :3] * 2 - 1
        keep = 1 - self.flat
        o = np.dstack([o[..., 0] * keep, o[..., 1] * keep, np.maximum(o[..., 2], 0.2)])
        n = unit(np.dstack([o[..., 0] / o[..., 2] + b[..., 0] / b[..., 2], o[..., 1] / o[..., 2] + b[..., 1] / b[..., 2], np.ones_like(h)]))
        plate.write(self.name + "_c", np.dstack([screen(np.clip(c, 0, 1)), self.a]))
        plate.write(self.name + "_n", np.dstack([n * 0.5 + 0.5, self.smooth]))


def sew(name):
    v = VESTS[name]
    k = Kit(name, v)
    # the photo's scratches and brown light: black cloth is one stuff
    dark = soft(0.25 - np.abs(blur(k.a, 1) - 0.5), 0, 0.10) * k.on
    light = k.c @ cloth.LIGHT
    level = np.clip(light / BLACK.mean(), 0.05, 3.0) ** 0.62
    k.c = k.c * (1 - dark[..., None]) + BLACK * level[..., None] * dark[..., None]
    y, x = np.mgrid[0:plate.SIZE, 0:plate.SIZE].astype(np.float32) * 1000 / plate.SIZE
    for key, colour, alpha in (("olive", None, 1.0), ("black", BLACK, 0.5)):
        if key in v:
            x0, y0, x1, y1 = v[key]
            m = (x > x0) & (x < x1) & (y > y0) & (y < y1)
            if key == "olive":                             # the front of the shirt, between the edges of the vest
                m &= (k.p[..., 0] < 0.10) & (k.p[..., 2] > 0)
                colour = np.median(k.c[(k.a > 0.95) & k.on], 0)
            else:
                m &= k.a > 0.62
            m = blur(m.astype(np.float32), 1)
            k.lay(np.s_[:, :], m, colour * (1 + 0.10 * value_noise(k.p / 0.04, 71))[..., None], alpha, 0.75)
    for points, wide in v["edges"]:
        k.tape(points, wide)
    for points in v["rows"]:
        cut, d, s = k.follow(points, 0.012)
        k.h[cut] -= 0.0006 * bell(d, 0.0016)
        for e in (-1, 1):
            k.thread(cut, d - e * 0.0028, s)
    for points in v["cuts"]:
        cut, d, s = k.follow(points, 0.010)
        k.h[cut] -= 0.0011 * bell(d, 0.0010)
        for e in (-1, 1):
            k.thread(cut, d - e * 0.0024, s)
    for points in v["flaps"]:
        k.tape(points, 0.0085, 0.0009, over=0.0022)
    for points, wide in v["webs"]:
        k.web(points, wide, 0.0010)
    for points, wide in v["belts"]:
        k.web(points, wide, 0.0008, keep=v.get("keep", ()))
    for points, wide in v["loops"]:
        k.web(points, wide, 0.0018, WEBBING * 0.85, stitched=wide > 0.02)
    for at in v["rings"]:
        k.ring(at)
    for points in v["cords"]:
        k.cord(points)
    for at in v["snaps"]:
        k.snap(at)
    for points in v["zips"]:
        k.zip(points)
    if name == LEGS:
        g = people.File(os.path.join(OUT, v["who"] + ".glb"))
        k.boots(bones_of(g))
    k.finish()
    print("%s: sewn, %.1f to %.1f mm" % (name, k.h[k.on].min() * 1000, k.h[k.on].max() * 1000), flush=True)


def studs(name="sg1_tex.utx.sg1_packs", spots=((366, 143), (479, 210)), r=9):
    """The press studs of the holster are no coins."""
    path = os.path.join(OUT, name + "_c.png")
    if not os.path.exists(path):
        return
    a = np.asarray(Image.open(path).convert("RGBA")).copy()
    k = a.shape[0] / 1000
    y, x = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    for u, v in spots:
        on = np.hypot(x - u * k, y - v * k) < r * k
        grey = np.minimum(a[on][:, :3].mean(1), 42)
        a[on] = np.c_[grey, grey, grey, np.zeros_like(grey)].astype(np.uint8)
    Image.fromarray(a).save(path, compress_level=1)


def main(which=None):
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(room.workers(3, 3)) as pool:
        list(pool.map(sew, which or list(VESTS)))
    studs()


if __name__ == "__main__":
    if sys.argv[1:] == ["last"]:
        shape_all()
    else:
        main([n for n in VESTS if not sys.argv[1:] or any(w in n for w in sys.argv[1:])])
