"""The Replicators of mission 1, built from interlocking plates: replicators.py [replicator] [queen] [--side 2048] [--blocks]

The disc has both, but the small one is green and made of flat cards, and its queen is a smooth beetle. In the show they consist of steel blocks that hook into each other.
Here both get a new body on their old bones, so that the disc's moves still fit: the small ones black, the queen after a picture of the show's (a shell of plates that parts
into two wings with a slot between them, two long legs in front, two at each side, and a flap of plates over each hip), about as large as she was.

Reads and replaces content/characters/replicator.glb and queen.glb (from tools/export_character.py; running it again on its own work is fine) and paints
content/hd/M01Tex.utx.Replicator_black and Replicator_steel. After it prototype/pack-pictures.sh.
Also notes where every block sits on its bone (replicator_blocks.json, queen_blocks.json) and one block alone (block.glb), for prototype/rubble.gd, which lets a dead one
fall apart; --blocks makes only these.
"""
import io
import json
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from export_character import add_view, write

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content")
KIND = {5126: ("<f4", 4), 5123: ("<u2", 2), 5121: ("u1", 1), 5125: ("<u4", 4)}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
# A block from above, one long and one wide: a hook at its far end, a slot for the next one's hook at its near end, and a step at each side.
BLOCK = [(-.5, -.5), (-.2, -.5), (-.2, -.26), (.2, -.26), (.2, -.5), (.5, -.5), (.5, .1), (.42, .2), (.42, .5), (.17, .5), (.17, .72), (-.17, .72), (-.17, .5), (-.42, .5), (-.42, .2), (-.5, .1)]
FLAT = [(0, 1, 2), (0, 2, 15), (3, 4, 5), (3, 5, 6), (2, 3, 6), (2, 6, 15), (15, 6, 7), (15, 7, 14), (14, 7, 8), (14, 8, 13), (12, 9, 10), (12, 10, 11)]

# The same with few corners, for the legs of the small ones, of which dozens come at once.
PLAIN = [(-.5, -.5), (.5, -.5), (.42, .5), (.17, .5), (.17, .72), (-.17, .72), (-.17, .5), (-.42, .5)]
PLAIN_FLAT = [(0, 1, 2), (0, 2, 7), (6, 3, 4), (6, 4, 5)]


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


class Model:
    def __init__(self, path):
        data = open(path, "rb").read()
        n = struct.unpack("<I", data[12:16])[0]
        self.path, self.doc, self.blob = path, json.loads(data[20:20 + n]), data[28 + n:]
        skin = self.doc["skins"][0]
        self.joints = {self.doc["nodes"][j]["name"]: i for i, j in enumerate(skin["joints"])}
        self.rest = np.linalg.inv(self.get(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))
        self.pos, self.nor, self.uv, self.bone, self.idx = [], [], [], [], []
        self.dice = np.random.default_rng(5)
        self.blocks = []                                       # bone, place, its three sides, which part of the picture

    def get(self, i):
        a = self.doc["accessors"][i]
        v, (t, _), w = self.doc["bufferViews"][a["bufferView"]], KIND[a["componentType"]], WIDE[a["type"]]
        return np.frombuffer(self.blob, t, a["count"] * w, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)

    def at(self, bone):
        return self.rest[self.joints[bone]][:3, 3]

    def face(self, pts, normal, uvs, bone, order):
        first = len(self.pos)
        self.pos += [tuple(p) for p in pts]
        self.nor += [tuple(normal)] * len(pts)
        self.uv += uvs
        self.bone += [self.joints[bone]] * len(pts)
        for a, b, c in order:
            turn = np.dot(np.cross(pts[b] - pts[a], pts[c] - pts[a]), normal)
            if abs(turn) > 1e-14:
                self.idx += [first + a, first + b, first + c] if turn > 0 else [first + a, first + c, first + b]

    def block(self, at, along, up, wide, long_, thick, bone, both=True):
        """One block round a place: its hook points along, its engraved face looks up."""
        y = unit(along)
        z = unit(np.asarray(up, float) - np.dot(up, y) * y)
        x = np.cross(y, z)
        at = np.asarray(at, float)
        tile, flip = self.dice.integers(0, 4), self.dice.choice((-1, 1))
        self.blocks.append((bone, at, x * wide, y * long_, z * thick, int(tile)))
        place = lambda p, k, h: at + x * p[0] * wide * k + y * p[1] * long_ * k + z * h      # noqa: E731
        spot = lambda p, k=1.0: ((tile % 2 + .5 + p[0] * flip * k * .78) / 2, (tile // 2 + .56 - p[1] * k * .78) / 2)      # noqa: E731
        n = len(BLOCK)
        for s in (1, -1) if both else (1,):
            self.face([place(p, .93, s * thick / 2) for p in BLOCK], z * s, [spot(p, .93) for p in BLOCK], bone, FLAT)
        for i in range(n):                                        # a slanted edge that catches the light, and the side below it
            p, q = BLOCK[i], BLOCK[(i + 1) % n]
            out = unit(x * (q[1] - p[1]) * long_ - y * (q[0] - p[0]) * wide)
            rim = [spot(p), spot(q), spot(q, .93), spot(p, .93)]
            self.face([place(p, 1, thick * .3), place(q, 1, thick * .3), place(q, .93, thick / 2), place(p, .93, thick / 2)], unit(out + z), rim, bone, [(0, 1, 2), (0, 2, 3)])
            low = -thick / 2 if both else -thick * .3
            self.face([place(p, 1, thick * .3), place(q, 1, thick * .3), place(q, 1, low), place(p, 1, low)], out, rim, bone, [(0, 1, 2), (0, 2, 3)])

    def sheet(self, surface, rows, columns, thick, bone, fill=1.0):
        """Rows of blocks over surface(u, v): u across from 0 to 1, v along. Each hooks into the next, and columns beside each other are half a block apart."""
        for c in range(columns):
            for r in range(rows):
                shift = .5 * (c % 2) if rows > 2 else 0
                if r + shift + .5 > rows:
                    continue
                u, v = (c + .5) / columns, (r + .5 + shift) / rows
                e = 1e-3
                p = np.asarray(surface(u, v), float)
                du, dv = (np.asarray(surface(u + e, v)) - p) / e, (np.asarray(surface(u, v + e)) - p) / e
                up = np.cross(dv, du)
                up = up * (1 if np.dot(up, self.outward(p)) >= 0 else -1)
                self.block(p, dv, up, np.linalg.norm(du) / columns * .97 * fill, np.linalg.norm(dv) / rows * .97, thick, bone(v))

    def slab(self, at, along, up, wide, long_, thick, bone):
        """A block with few corners and no slanted edges."""
        y = unit(along)
        z = unit(np.asarray(up, float) - np.dot(up, y) * y)
        x = np.cross(y, z)
        tile = self.dice.integers(0, 4)
        self.blocks.append((bone, np.asarray(at, float), x * wide, y * long_, z * thick, int(tile)))
        pts = [np.asarray(at, float) + x * p[0] * wide + y * p[1] * long_ for p in PLAIN]
        uvs = [((tile % 2 + .5 + p[0] * .78) / 2, (tile // 2 + .56 - p[1] * .78) / 2) for p in PLAIN]
        for s in (1, -1):
            self.face([p + z * s * thick / 2 for p in pts], z * s, uvs, bone, PLAIN_FLAT)
        for i, p in enumerate(pts):
            q, k = pts[(i + 1) % len(pts)], (i + 1) % len(pts)
            self.face([p + z * thick / 2, q + z * thick / 2, q - z * thick / 2, p - z * thick / 2], unit(np.cross(q - p, z)), [uvs[i], uvs[k], uvs[k], uvs[i]], bone, [(0, 1, 2), (0, 2, 3)])

    def lowest(self, move):
        """How far down the body reaches in a move: the disc's models do not stand at zero."""
        doc, nodes = self.doc, self.doc["nodes"]
        m = next(a for a in doc["animations"] if a["name"] == move)
        parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
        pos, bone, out = np.array(self.pos), np.array(self.bone), []
        back = np.linalg.inv(self.rest)
        for f in np.linspace(0, .9, 6):
            now = {i: [np.array(n.get("translation", (0, 0, 0)), float), np.array(n.get("rotation", (0, 0, 0, 1)), float)] for i, n in enumerate(nodes)}
            for ch in m["channels"]:
                s, path = m["samplers"][ch["sampler"]], ch["target"]["path"]
                t, v = self.get(s["input"])[:, 0], self.get(s["output"])
                if path in ("translation", "rotation"):
                    now[ch["target"]["node"]][path == "rotation"] = v[min(np.searchsorted(t, t[-1] * f), len(v) - 1)].astype(float)
            done = {}

            def place(i):
                if i not in done:
                    (x, y, z, w), k = unit(now[i][1]), np.eye(4)
                    k[:3, :3] = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
                    k[:3, 3] = now[i][0]
                    done[i] = place(parent[i]) @ k if i in parent else k
                return done[i]
            mats = np.array([place(j) for j in doc["skins"][0]["joints"]]) @ back
            out.append((np.einsum("nij,nj->ni", mats[bone][:, :3, :3], pos) + mats[bone][:, :3, 3])[:, 1].min())
        return out

    def chain(self, a, b, n, wide, thick, bone, side, light=False):
        """A limb between two places: blocks on edge, three abreast, the middle one half a block on, thinner towards its end."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        way = unit(b - a)
        side = unit(np.asarray(side, float) - np.dot(side, way) * way)
        long_ = np.linalg.norm(b - a) / n
        for i in range(n):
            w = wide[0] + (wide[1] - wide[0]) * (i + .5) / n
            if light:
                for k in (-1, 1):
                    self.slab(a + (b - a) * (i + .5 + k * .2) / n + side * k * thick * .6, way, side, w * (1.1 + k * .1), long_ * .97, thick, bone)
                continue
            for k in (-1, 0, 1):
                f = i + .5 + (.5 if k == 0 else 0)
                self.block(a + (b - a) * f / n + side * k * thick * 1.15, way, side, w * (1.0 if k else 1.22), long_ * .97, thick, bone)

    def turn_bone(self, name, parent, from_, to, narrow):
        """Lets a limb point elsewhere in every move: one more turn, and its root nearer to the middle. Done only once."""
        mark = self.doc["asset"].setdefault("extras", {}).setdefault("turned", [])
        if name in mark:
            return
        mark.append(name)
        a, b = unit(from_), unit(to)
        c = self.rest[self.joints[parent]][:3, :3]
        axis, angle = unit(np.cross(a, b)), math.acos(np.clip(np.dot(a, b), -1, 1))
        axis = c.T @ axis                                         # as the parent sees it
        fix = np.array([*(axis * math.sin(angle / 2)), math.cos(angle / 2)])

        def mul(q):
            x, y, z, w = fix
            m = np.array([[w, -z, y, x], [z, w, -x, y], [-y, x, w, z], [-x, -y, -z, w]])
            return q @ m.T
        slim = np.array([narrow, 1, 1])
        node = next(i for i, n in enumerate(self.doc["nodes"]) if n["name"] == name)
        n = self.doc["nodes"][node]
        n["rotation"] = [float(v) for v in mul(np.array(n["rotation"], float)[None])[0]]
        n["translation"] = [float(v) for v in np.array(n["translation"]) * slim]
        self.blob, done = bytearray(self.blob), set()
        for m in self.doc["animations"]:
            for ch in m["channels"]:
                k = m["samplers"][ch["sampler"]]["output"]
                if ch["target"]["node"] != node or k in done:
                    continue
                done.add(k)
                v = self.get(k).astype(float)
                v = mul(v) if ch["target"]["path"] == "rotation" else v * slim if ch["target"]["path"] == "translation" else v
                acc = self.doc["accessors"][k]
                o = self.doc["bufferViews"][acc["bufferView"]].get("byteOffset", 0) + acc.get("byteOffset", 0)
                raw = v.astype("<f4").tobytes()
                self.blob[o:o + len(raw)] = raw

    def note_blocks(self):
        """Every block as its bone sees it."""
        back, rows = np.linalg.inv(self.rest), []
        for bone, at, x, y, z, tile in self.blocks:
            m = back[self.joints[bone]]
            rows.append([self.joints[bone]] + [round(float(v), 5) for k in (x, y, z) for v in m[:3, :3] @ k] + [round(float(v), 5) for v in m[:3, :3] @ at + m[:3, 3]] + [tile])
        path = self.path.replace(".glb", "_blocks.json")
        json.dump({"bones": list(self.joints), "blocks": rows}, open(path + ".new", "w"), separators=(",", ":"))
        os.replace(path + ".new", path)
        print(os.path.basename(path), len(rows), "blocks")

    def save(self, picture):
        """Writes the bones and moves as they were, and the new body."""
        self.note_blocks()
        if "--blocks" in sys.argv:
            return
        low = {a["name"]: min(self.lowest(a["name"])) for a in self.doc["animations"] if a["name"] in ("Idle", "Walk")}
        old, blob, doc = self.doc, bytearray(), {k: v for k, v in self.doc.items() if k not in ("bufferViews", "accessors", "buffers", "images", "textures", "materials", "samplers")}
        doc["bufferViews"], doc["accessors"], seen = [], [], {}

        def keep(i):
            if i not in seen:
                a = {k: v for k, v in old["accessors"][i].items() if k != "byteOffset"}
                a["bufferView"] = add_view(doc, blob, self.get(i).tobytes())
                doc["accessors"].append(a)
                seen[i] = len(doc["accessors"]) - 1
            return seen[i]

        def new(data, kind, type_, **more):
            doc["accessors"].append({"bufferView": add_view(doc, blob, data.tobytes()), "componentType": kind, "count": len(data), "type": type_, **more})
            return len(doc["accessors"]) - 1
        for m in doc["animations"]:
            for s in m["samplers"]:
                s["input"], s["output"] = keep(s["input"]), keep(s["output"])
        doc["skins"][0]["inverseBindMatrices"] = keep(doc["skins"][0]["inverseBindMatrices"])
        pos = np.array(self.pos, "<f4")
        joints = np.zeros((len(pos), 4), "<u2")
        joints[:, 0] = self.bone
        small = io.BytesIO()
        Image.open(os.path.join(HERE, "hd", picture + "_c.png")).convert("RGB").resize((64, 64)).save(small, "PNG")
        doc["images"] = [{"name": picture, "bufferView": add_view(doc, blob, small.getvalue()), "mimeType": "image/png"}]
        doc["textures"], doc["materials"] = [{"source": 0}], [{"name": "slot0 " + picture.split(".")[-1], "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": .85, "baseColorTexture": {"index": 0}}}]
        doc["meshes"] = [{"name": old["meshes"][0]["name"], "primitives": [{"material": 0, "indices": new(np.array(self.idx, "<u4").reshape(-1, 1), 5125, "SCALAR"), "attributes": {
            "POSITION": new(pos, 5126, "VEC3", min=[float(v) for v in pos.min(0)], max=[float(v) for v in pos.max(0)]), "NORMAL": new(np.array(self.nor, "<f4"), 5126, "VEC3"),
            "TEXCOORD_0": new(np.array(self.uv, "<f4"), 5126, "VEC2"), "JOINTS_0": new(joints, 5123, "VEC4"), "WEIGHTS_0": new(np.tile(np.array([1, 0, 0, 0], "<f4"), (len(pos), 1)), 5126, "VEC4")}}]}]
        write(doc, blob, self.path + ".new")
        os.replace(self.path + ".new", self.path)
        print("%s: %d triangles, %.2f x %.2f x %.2f m, lowest at %s (SOLE in prototype/creature.gd)" % (os.path.basename(self.path), len(self.idx) // 3, *(pos.max(0) - pos.min(0)), {k: round(float(v), 3) for k, v in low.items()}))


def replicator():
    """Looks to -x. A pointed body of two columns, two wings that open towards the back, four legs."""
    m = Model(os.path.join(HERE, "characters", "replicator.glb"))
    m.outward = lambda p: (0, 1, 0)
    body = lambda v: "weapon_bone"                                 # noqa: E731
    m.sheet(lambda u, v: (-.19 + .33 * v, .022 - .10 * (v - .55) ** 2 - .05 * (2 * u - 1) ** 2 * (.4 + v), (u - .5) * (.055 + .10 * math.sin(math.pi * min(v + .12, 1) * .62))), 6, 2, .014, body)
    m.sheet(lambda u, v: (-.13 + .25 * v, -.018 + .02 * v, (u - .5) * .085), 4, 2, .016, body)      # what is under the shell
    for s in (-1, 1):
        m.sheet(lambda u, v, s=s: (-.05 + .20 * v + .03 * u, .010 - .035 * u + .025 * v, s * (.062 + .070 * u + .045 * v)), 4, 2, .011, body)
        m.chain((-.165, -.012, s * .022), (-.225, -.045, s * .014), 2, (.022, .012), .006, "weapon_bone", (0, 0, 1), True)      # its jaws
    for hip, knee, shin, foot, out in (("Left Low Front Leg", "Left Mid Front Leg", "Left Low Far Leg", "Left End Front Leg", (0, 0, -1)), ("Lower Right Front", "Mid Right Front", "Far Right Front", "End Right Front", (0, 0, 1)),
                                       ("Line25", "Line22", "Line23", "Line24", (1, 0, 0)), ("Line29", "Line26", "Line27", "Line28", (1, 0, 0))):
        places = [m.at(b) for b in (hip, knee, shin, foot)]
        tip = places[3] + np.array([0, -.135, 0]) + np.array(out) * .012
        side = np.cross(out, (0, 1, 0))
        for a, b, n, w, bone in zip(places, places[1:] + [tip], (2, 3, 5, 3), ((.034, .032), (.032, .030), (.030, .024), (.024, .010)), (hip, knee, shin, foot)):
            m.chain(a, b, n, w, .0095, bone, side, True)
    m.save("M01Tex.utx.Replicator_black")


def queen():
    """Looks to +z."""
    m = Model(os.path.join(HERE, "characters", "queen.glb"))
    m.outward = lambda p: p - np.array([0, -.15, -.35])
    # the shell from the front edge over the back to the ends of the wings: how far back, how high, half as wide, and half the gap in its middle
    line = np.array([(0, .62, -.52, .50, .0), (.08, .60, -.22, .60, .0), (.18, .40, .12, .66, .0), (.30, .12, .48, .68, .07), (.44, -.24, .82, .72, .13), (.56, -.60, 1.06, .78, .03), (.66, -.92, 1.22, .83, .03),
                     (.80, -1.32, 1.38, .90, .12), (1.02, -1.86, 1.52, .96, .22)])
    at = lambda v, k: float(np.interp(v, line[:, 0], line[:, k]))  # noqa: E731

    def shell(s, lift=0.0, slim=1.0):
        def surface(u, v):
            smooth = [sum(at(v + d, k) for d in (-.05, -.025, 0, .025, .05)) / 5 for k in (1, 2, 3, 4)]
            wide = smooth[3] + (smooth[2] * slim - smooth[3]) * u
            return s * wide, smooth[1] - .30 * u ** 2.4 - lift, smooth[0] - .05 * u
        return surface
    spine = lambda v: "CATRigBody" if v < .13 else "CATRigSpine1" if v < .27 else "CATRigSpine2" if v < .36 else "CATRigChest"      # noqa: E731
    for s in (-1, 1):
        side = "L" if s > 0 else "R"
        m.sheet(shell(s), 13, 4, .045, spine)
        m.sheet(shell(s, .09, .9), 11, 3, .04, spine, .94)          # a second layer, so that one does not look through between the plates
        # the belly from the front to the tail
        m.sheet(lambda u, v, s=s: (s * u * (.46 - .22 * v), -.62 - .16 * math.sin(math.pi * v) + .25 * v + .12 * u, .50 - 1.75 * v), 7, 2, .05, lambda v: "CATRigBody" if v < .6 else "CATRigTail")
        m.sheet(lambda u, v, s=s: (s * u * (.40 - .18 * v), -.40 + .45 * v - .1 * u, .40 - 1.55 * v), 6, 2, .06, lambda v: "CATRigBody" if v < .6 else "CATRigTail")
        for x, long_, bone in ((.09, .30, "CATRigBody"), (.24, .24, "CATRigBody")):      # short feelers under the front edge
            m.chain((s * x, -.50, .62), (s * x * .9, -.50 - long_, .74), 3, (.10, .05), .022, bone, (1, 0, 0))
        # the flap over the hip
        stub, claw = "CATRig%sArmStub" % side, "CATRig%sArmClaw" % side
        m.sheet(lambda u, v, s=s: (s * (.62 + .30 * u + .46 * v - .10 * v * v), .16 - .10 * u - .82 * v, .42 - .22 * u + .34 * v), 5, 2, .04, lambda v, a=stub, b=claw: a if v < .55 else b)
        # two legs at the side
        for bones, tip in ((["CATRig%sLeg%s" % (side, k) for k in ("1", "2", "Ankle")], (s * 1.17, -1.56, .60)),
                           (["CATRigLLeg21", "CATRigLLeg22", "CATRigLLeg2Ankle"] if s > 0 else ["CATRigRLeg31", "CATRigRLeg32", "CATRigRLeg3Ankle"], (s * 1.09, -1.56, -.95))):
            places = [m.at(b) for b in bones] + [np.array(tip)]
            for a, b, n, w, bone in zip(places, places[1:], (4, 3, 4), ((.20, .18), (.18, .15), (.15, .05)), bones):
                m.chain(a, b, n, w, .03, bone, np.cross(b - a, (0, 1, 0)))
        # what the shell sits on
        for x in (.10, .30):
            m.chain((s * x, -.55, .02), (s * x, .55, -.10), 5, (.34, .30), .05, "CATRigSpine1", (1, 0, 0))
        # the long legs in front, and the shoulder they hang from
        m.chain((s * .20, .30, .02), (s * .56, .66, .24), 3, (.30, .24), .045, "CATRigChest", (0, 1, 0))
        arm = ["CATRig%sArmCollarBone" % side] + (["CATRigLArm1", "CATRigLArm2", "CATRigLArmPalm"] if s > 0 else ["CATRigRarm1", "CATRigRArm2", "CATRigRarmPalm"])
        places = [m.at(b) for b in arm] + [m.at(arm[3]) + np.array([s * .24, -.42, .27])]
        for a, b, n, w, bone in zip(places, places[1:], (5, 4, 4, 5), ((.21, .20), (.20, .18), (.18, .15), (.15, .05)), arm):
            m.chain(a, b, n, w, .034, bone, np.cross(b - a, (0, 1, 0)))
        m.turn_bone(arm[0], "CATRigChest", places[-1] - places[0], (s * .10, -.82, .56), .62)
    m.save("M01Tex.utx.Replicator_steel")


def block():
    """One block alone, a metre each way."""
    m = Model.__new__(Model)
    m.pos, m.nor, m.uv, m.bone, m.idx, m.blocks, m.joints = [], [], [], [], [], [], {"": 0}
    m.dice = type("Same", (), {"integers": lambda s, a, b: 0, "choice": lambda s, a: 1})()
    m.block((0, 0, 0), (0, 1, 0), (0, 0, 1), 1, 1, 1, "")
    doc, blob = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "block", "mesh": 0}], "bufferViews": [], "accessors": []}, bytearray()

    def new(data, kind, type_, **more):
        doc["accessors"].append({"bufferView": add_view(doc, blob, data.tobytes()), "componentType": kind, "count": len(data), "type": type_, **more})
        return len(doc["accessors"]) - 1
    pos = np.array(m.pos, "<f4")
    doc["meshes"] = [{"name": "block", "primitives": [{"indices": new(np.array(m.idx, "<u4").reshape(-1, 1), 5125, "SCALAR"), "attributes": {
        "POSITION": new(pos, 5126, "VEC3", min=[float(v) for v in pos.min(0)], max=[float(v) for v in pos.max(0)]), "NORMAL": new(np.array(m.nor, "<f4"), 5126, "VEC3"), "TEXCOORD_0": new(np.array(m.uv, "<f4"), 5126, "VEC2")}}]}]
    path = os.path.join(HERE, "characters", "block.glb")
    write(doc, blob, path + ".new")
    os.replace(path + ".new", path)


def paint(name, colour, dirt, side):
    """Four blocks on one picture: brushed metal with cut lines, darker towards the edges and bright where they are worn."""
    rng = np.random.default_rng(len(name))
    big = side
    lines = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(lines)
    q = big // 2
    for t in range(4):
        ox, oy = (t % 2) * q, (t // 2) * q
        for k in range(6):                                        # lines across with a kink, as the disc's own picture of them has
            y, x0, x1 = oy + q * (.24 + .115 * k), ox + q * (.17 + .05 * rng.random()), ox + q * (.80 + .05 * rng.random())
            bend, rise = ox + q * (.36 + .28 * rng.random()), q * .045 * rng.choice((-1, 1))
            if rng.random() < .8:
                d.line([(x0, y), (bend, y), (bend + q * .06, y + rise), (x1, y + rise)], fill=255, width=max(2, q // 90))
        if t % 2:
            d.line([(ox + q * .5, oy + q * .12), (ox + q * .5, oy + q * .3)], fill=255, width=max(2, q // 60))
    cut = np.asarray(lines.filter(ImageFilter.GaussianBlur(big / 1400)), np.float32) / 255
    noise = lambda w, h: np.asarray(Image.fromarray((rng.random((h, w)) * 255).astype(np.uint8)).resize((big, big), Image.BICUBIC), np.float32) / 255 - .5      # noqa: E731
    brushed, cloud = noise(big // 24, big), noise(9, 9) + .5 * noise(31, 31)
    yy, xx = np.mgrid[0:big, 0:big].astype(np.float32) / q
    edge = np.maximum(np.abs(xx % 1 - .5) / .39, np.abs(yy % 1 - .52) / .44)
    worn = np.clip((edge - .86) / .1, 0, 1) * np.clip(1.05 - edge, 0, 1) * 4 * np.clip(.5 + cloud, 0, 1)
    light = (1 + .30 * brushed + dirt * cloud) * (1 - .72 * cut) + worn * .8
    rgb = np.asarray(colour, np.float32) * np.clip(light, .1, 3)[..., None]
    height = -cut * 1.0 + .10 * brushed
    gy, gx = np.gradient(height)
    n = np.dstack([-gx * 2.2, gy * 2.2, np.ones_like(gx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    gloss = np.clip(.62 + .14 * brushed - .30 * cut - .12 * cloud + .1 * worn, 0, 1)
    save = lambda a, end: (Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(HERE, "hd", name + end + ".new.png")), os.replace(os.path.join(HERE, "hd", name + end + ".new.png"), os.path.join(HERE, "hd", name + end + ".png")))      # noqa: E731
    save(np.clip(rgb, 0, 1) ** (1 / 2.2), "_c")
    save(np.dstack([n * .5 + .5, gloss]), "_n")


def main():
    args = sys.argv[1:]
    side = int(args.pop(args.index("--side") + 1)) if "--side" in args else 2048
    want = [a for a in args if not a.startswith("--")] or ["replicator", "queen"]
    block()
    if "--blocks" in args:
        paint_ = lambda *a: None      # noqa: E731
    else:
        paint_ = paint
    if "replicator" in want:
        paint_("M01Tex.utx.Replicator_black", (.030, .031, .035), .5, side)
        replicator()
    if "queen" in want:
        paint_("M01Tex.utx.Replicator_steel", (.30, .31, .335), .45, side)
        queen()


if __name__ == "__main__":
    main()
