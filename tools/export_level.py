#!/usr/bin/env python3
"""One map of the game as a glTF scene and a list of its actors.

    python3 tools/export_level.py --decomp REPO --dump GAME_DIR --map NAME --out DIR

REPO is a checkout of stargate-alliance-decomp, whose readers are used. Meshes are written once and placed as often as the map does. A
material becomes its base picture: a `Shader` its `Diffuse`, a modifier what it modifies. Whatever is left out is counted at the end.
"""
import argparse
import array
import collections
import importlib.util
import io
import json
import math
import os
import re
import struct
import sys

from PIL import Image

SCALE = 0.01
HAS_STACK = 0x02000000
INVISIBLE, BACKDROP, PORTAL = 0x1, 0x80, 0x04000000
INNER = {"Shader": ("Diffuse", "SelfIllumination", "Specular"), "Combiner": ("Material1", "Material2"), "BumpSpecularShader": ("Diffuse",)}
# What a class draws when the map names nothing of its own: package and mesh.
OWN_MESH = {"ForceField": "GEN_fx.GEN_forcefield", "HaakenPod": "Haaken_Objects_Meshes.Haaken_Pod", "HaakenPodDoor": "Haaken_Objects_Meshes.Haaken_Pod_Door",
            "MindControlBase": "Haaken_Objects_Meshes.Haaken_Crystal_Base"}
NAME_LISTS = {"PawnTags", "ActorTags", "DamageEventList", "ExplosionEventList", "InteractionEventList", "ValidDriverList", "RandomEvents", "HackTags", "ConditionTags", "LookTargetNames"}
LISTS = {"Polys", "Model", "StaticMeshInstance", "Level", "TerrainSector", "Texture", "Package"}


def load(repo, name, file):
    spec = importlib.util.spec_from_file_location(name, os.path.join(repo, "tools", file))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class Game:
    """The packages of the game, and objects in them by reference."""

    def __init__(self, repo, dump):
        sys.path.insert(0, os.path.join(repo, "tools"))
        self.files = load(repo, "material_files", "material-files.py")
        self.meshes = load(repo, "mesh_export", "mesh-export.py")
        self.shapes = load(repo, "shape_data", "shape_data.py")
        self.data = self.meshes.mesh_data
        self.tex, self.Refused = self.data.tex, self.data.Refused
        self.unread, self.near = collections.Counter(), collections.Counter()
        self.dump, self.open_packages, self.places = dump, {}, collections.defaultdict(list)
        for d, _, files in os.walk(dump):
            for f in files:
                stem, ext = os.path.splitext(f.lower())
                if ext in (".u", ".utx", ".usx", ".ukx", ".unr"):
                    self.places[stem].append(os.path.join(d, f))

    def package(self, path):
        if path not in self.open_packages:
            pkg = self.tex.opened(path)
            pkg.names_of = self.files.Names(pkg)
            pkg.by_path = {}
            for e in pkg.exports:
                pkg.by_path.setdefault((pkg.class_name_of(e).lower(), self.path_of(pkg, e["index"] + 1).lower()), e)
            self.open_packages[path] = pkg
        return self.open_packages[path]

    @staticmethod
    def path_of(pkg, ref):
        parts = []
        while ref:
            item = pkg.exports[ref - 1] if ref > 0 else pkg.imports[-ref - 1]
            parts.append(pkg.name(item["name"]))
            ref = item["outer"]
        return ".".join(reversed(parts))

    def find(self, pkg, ref):
        """As the reference says; else, where the package it names is empty, the picture of that name in the package itself (the queen's)."""
        found = self.find_named(pkg, ref)
        if not found and ref:
            last = str(self.path_of(pkg, ref)).split(".")[-1].lower()
            e = pkg.by_path.get(("texture", "dds." + last))
            found = (pkg, e) if e else None
        return found

    def find_named(self, pkg, ref):
        """(package, export) of a reference, or None."""
        if not ref:
            return None
        if ref > 0:
            return pkg, pkg.exports[ref - 1]
        kind = pkg.name(pkg.imports[-ref - 1]["class"]).lower()
        stem, _, inside = self.path_of(pkg, ref).partition(".")
        for path in self.places.get(stem.lower(), ()):
            other = self.package(path)
            e = other.by_path.get((kind, inside.lower())) or other.by_path.get((kind, inside.split(".")[-1].lower()))
            if e:
                return other, e
        # One crystal's shader is asked for in a texture package and is in the package of the mesh.
        last = inside.split(".")[-1].lower()
        e = pkg.by_path.get((kind, last))
        if e:
            return pkg, e
        # Some materials are asked for by a name that is not there, and a near one is: `x_S` for `x_SS`, or the picture `x` itself.
        for path in self.places.get(stem.lower(), ()) if kind in ("shader", "bumpspecularshader") else ():
            other = self.package(path)
            for near in (("bumpspecularshader", last + "s"), ("shader", last + "s"), ("texture", re.sub("_s+$", "", last))):
                if near in other.by_path:
                    self.near["%s for %s" % (near[1], last)] += 1
                    return other, other.by_path[near]
        return None

    def payload(self, pkg, e):
        """The bytes of an object from its properties on: an actor has the state of its script in front."""
        b, o = bytes(pkg.data[e["offset"]:e["offset"] + e["size"]]), 0
        if e["flags"] & HAS_STACK:
            node, o = self.tex.compact(b, 0)
            _, o = self.tex.compact(b, o)
            o += 12
            if node:
                _, o = self.tex.compact(b, o)
        return b[o:]

    def properties(self, pkg, e):
        """{name: value}; elements of a fixed array behind the first are `name[1]` and so on."""
        b, names, out = self.payload(pkg, e), pkg.names_of, {}
        found, _, why = self.files.ps.read_block(b, pkg)
        if why != "None":
            raise self.Refused("the properties do not end")
        for p in found:
            raw = b[p["value_offset"]:p["value_offset"] + p["size"]]
            name = p["name"] + ("[%d]" % p["array_index"] if p["array_index"] else "")
            try:
                out[name] = p["value"] if p["type"] == "Bool" else self.files.value_of(raw, p["type"], p["struct"], names, p["name"])
            except (self.Refused, struct.error, IndexError):
                out[name] = self.references(raw, names) if p["type"] == "Array" else self.wide(raw) if p["type"] in ("Str", "String") else None
                if out[name] is None:
                    self.unread["%s %s" % (p["type"], p["name"])] += 1
                    out[name] = {"unread": raw.hex()}
            if p["name"] in NAME_LISTS:                    # a list of names, which reads as references just as well
                count, o = self.tex.compact(raw, 0)
                out[name] = []
                for _ in range(count):
                    ref, o = self.tex.compact(raw, o)
                    out[name].append(pkg.name(ref))
        return out

    def wide(self, raw):
        """A text of two bytes a letter: its length is written as a negative number."""
        count, o = self.tex.compact(raw, 0)
        return raw[o:o - 2 * count].decode("utf-16-le", "replace").rstrip("\0") if count < 0 and o - 2 * count <= len(raw) else None

    def references(self, raw, names):
        """An array of objects: a count and as many references, to the last byte."""
        count, o = self.tex.compact(raw, 0)
        out = []
        try:
            for _ in range(count):
                ref, o = self.tex.compact(raw, o)
                out.append(names.text(ref))
        except (self.Refused, IndexError):
            return None
        return out if o == len(raw) else None

    def reference(self, pkg, text):
        return pkg.names_of.ref(text) if text else 0


def number(values, name, default):
    v = values.get(name)
    return default if v is None else v


def axes(rotation):
    """The three axes of an Unreal rotation (pitch, yaw, roll; 65536 is a turn)."""
    p, y, r = (v * math.pi / 32768 for v in rotation)
    sp, cp, sy, cy, sr, cr = math.sin(p), math.cos(p), math.sin(y), math.cos(y), math.sin(r), math.cos(r)
    return ((cp * cy, cp * sy, sp), (sr * sp * cy - cr * sy, sr * sp * sy + cr * cy, -sr * cp),
            (-(cr * sp * cy + sr * sy), cy * sr - cr * sp * sy, cr * cp))


def quaternion(m):
    """Of a matrix given by its columns."""
    (a, d, g), (b, e, h), (c, f, i) = m
    t = a + e + i
    if t > 0:
        s = 2 * math.sqrt(t + 1)
        q = ((h - f) / s, (c - g) / s, (d - b) / s, s / 4)
    elif a > e and a > i:
        s = 2 * math.sqrt(1 + a - e - i)
        q = (s / 4, (b + d) / s, (c + g) / s, (h - f) / s)
    elif e > i:
        s = 2 * math.sqrt(1 + e - a - i)
        q = ((b + d) / s, s / 4, (f + h) / s, (c - g) / s)
    else:
        s = 2 * math.sqrt(1 + i - a - e)
        q = ((c + g) / s, (f + h) / s, s / 4, (d - b) / s)
    size = math.sqrt(sum(x * x for x in q))
    return [x / size for x in q]


def swap(v):
    return [v[0], v[2], v[1]]


def placement(values):
    """glTF's translation, rotation and scale of an actor."""
    place, turn = number(values, "Location", [0, 0, 0]), axes(number(values, "Rotation", [0, 0, 0]))
    size = [number(values, "DrawScale", 1.0) * v for v in number(values, "DrawScale3D", [1, 1, 1])]
    pivot = [s * v for s, v in zip(size, number(values, "PrePivot", [0, 0, 0]))]
    moved = [place[k] - sum(pivot[a] * turn[a][k] for a in range(3)) for k in range(3)]
    columns = [swap(turn[0]), swap(turn[2]), swap(turn[1])]
    return {"translation": [v * SCALE for v in swap(moved)], "rotation": quaternion(columns), "scale": swap(size)}


class Scene:
    def __init__(self, game, folder):
        self.game, self.folder = game, folder
        self.blob, self.views, self.accessors = bytearray(), [], []
        self.meshes, self.nodes, self.materials, self.images = [], [], [], []
        self.mesh_of, self.material_of, self.image_of, self.left_out = {}, {}, {}, collections.Counter()

    def accessor(self, values, kind, target):
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[kind]
        raw = values.tobytes()
        self.blob.extend(bytes(-len(self.blob) % 4))
        self.views.append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(raw), "target": target})
        a = {"bufferView": len(self.views) - 1, "type": kind, "count": len(values) // width,
             "componentType": {"f": 5126, "H": 5123, "I": 5125, "B": 5121}[values.typecode]}
        if values.typecode == "B":
            a["normalized"] = True
        if kind == "VEC3":
            a["min"], a["max"] = [min(values[i::3]) for i in range(3)], [max(values[i::3]) for i in range(3)]
        self.blob.extend(raw)
        self.accessors.append(a)
        return len(self.accessors) - 1

    def primitive(self, streams, indices, material):
        kinds = {"P": "VEC3", "N": "VEC3", "T": "VEC2", "C": "VEC4"}
        return {"attributes": {a: self.accessor(v, kinds[a[0]], 34962) for a, v in streams.items()},
                "indices": self.accessor(indices, "SCALAR", 34963), "material": material}

    # ---- materials
    def picture(self, pkg, e, depth=0):
        """(package, export of a texture, whether it is seen through) at the bottom of a material, or None."""
        kind = pkg.class_name_of(e)
        if kind == "Texture":
            return pkg, e, False
        if depth > 8:
            return None
        try:
            values = self.game.properties(pkg, e)
        except self.game.Refused:
            return None
        clear = bool(values.get("Opacity")) or bool(values.get("OutputBlending")) or bool(values.get("FrameBufferBlending"))
        for name in INNER.get(kind, ("Material",)):
            found = self.game.find(pkg, self.game.reference(pkg, values.get(name)))
            below = self.picture(*found, depth + 1) if found else None
            if below:
                return below[0], below[1], below[2] or clear
        return None

    def bumps(self, pkg, e, depth=0):
        """The number of a material's own bump map, or None."""
        if depth > 6 or pkg.class_name_of(e) == "Texture":
            return None
        try:
            values = self.game.properties(pkg, e)
        except self.game.Refused:
            return None
        found = self.game.find(pkg, self.game.reference(pkg, values.get("NormalMap")))
        if found and found[0].class_name_of(found[1]) == "Texture":
            try:
                return self.image(*found)[0]
            except self.game.Refused:
                return None
        found = self.game.find(pkg, self.game.reference(pkg, values.get("Material")))
        return self.bumps(*found, depth + 1) if found else None

    def image(self, pkg, e):
        key = pkg.path, e["index"]
        if key not in self.image_of:
            values, fmt, chain = self.game.tex.read(pkg, e)
            name = re.sub(r"[^\w.-]", "_", "%s.%s" % (os.path.basename(pkg.path), self.game.path_of(pkg, e["index"] + 1)))
            made = self.game.tex.encode(pkg, values, fmt, chain)
            raw = next(x for x in made if isinstance(x, (bytes, bytearray)))
            picture = Image.open(io.BytesIO(raw)).convert("RGBA")
            masked = bool(values.get("bMasked") or values.get("bAlphaTexture"))
            os.makedirs(os.path.join(self.folder, "textures"), exist_ok=True)
            (picture if masked or fmt != self.game.tex.DXT1 else picture.convert("RGB")).save(os.path.join(self.folder, "textures", name + ".png"))
            self.images.append({"name": name, "uri": "textures/%s.png" % name})
            self.image_of[key] = len(self.images) - 1, masked, chain[0][:2]
        return self.image_of[key]

    def material(self, pkg, ref):
        """(number in the file, size of the picture)."""
        found = self.game.find(pkg, ref)
        name = self.game.path_of(pkg, ref) if ref else "none"
        key = (found[0].path, found[1]["index"]) if found else name
        if key not in self.material_of:
            out = {"name": name, "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.9}}
            below, size = self.picture(*found) if found else None, (256, 256)
            if below:
                number_, masked, size = self.image(*below[:2])
                bumps = self.bumps(*found)
                if bumps is not None:
                    out["normalTexture"] = {"index": bumps}
                out["pbrMetallicRoughness"]["baseColorTexture"] = {"index": number_}
                if below[2]:
                    out["alphaMode"] = "BLEND"
                elif masked:
                    out["alphaMode"] = "MASK"
            else:
                self.left_out["material without a picture: " + name] += 1
            self.materials.append(out)
            self.material_of[key] = len(self.materials) - 1, size
        return self.material_of[key]

    # ---- shapes
    def slots(self, pkg, m):
        """The references of the mesh's materials. `Materials` is an array of structs, each a property block of its own."""
        b, o, tex = m["front"], 0, self.game.tex
        while True:
            name, at = tex.compact(b, o)
            if pkg.name(name) == "None":
                return []
            code = b[at] >> 4 & 7
            if pkg.name(name) == "Materials" and b[at] & 15 == 9:
                count, at = tex.compact(b, at + 1 + (1 << (code - 5) if code >= 5 else 0))
                out = []
                for _ in range(count):
                    values, size = tex.tags(pkg, b[at:])
                    out.append(values.get("Material") or 0)
                    at += size
                return out
            o += self.game.meshes.tag_size(b, o)

    def light(self, pkg, values):
        """The light baked for one placed mesh: a colour a vertex, red first, in its `StaticMeshInstance`; or None."""
        found = self.game.find(pkg, self.game.reference(pkg, values.get("StaticMeshInstance")))
        if not found:
            return None
        b = self.game.payload(*found)
        _, o = self.game.files.block(b, pkg.names_of)
        count, o = self.game.tex.compact(b, o)
        colours = bytearray(b[o:o + 4 * count])
        colours[0::4], colours[2::4] = colours[2::4], colours[0::4]          # as a mesh has them
        return bytes(colours) if count and len(colours) == 4 * count else None

    def mesh(self, pkg, e, skins=(), light=None):
        """The number of a static mesh; `skins` are (package, reference) that stand in for its materials. One with light is not shared."""
        key = pkg.path, e["index"], tuple((p.path, r) for p, r in skins), light
        if key not in self.mesh_of:
            m = self.game.data.read(pkg, e)
            if light and len(light) == len(m["vertices"]) // 6:
                m["colours"] = light
            else:
                if light:
                    self.left_out["light for another number of vertices"] += 1
                m["colours"] = b""
            slots, parts = self.slots(pkg, m), []
            for slot, streams, indices in self.game.meshes.primitives(m):
                streams = {a: v for a, v in streams.items() if a in ("POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0")}
                streams["POSITION"] = array.array("f", [v * SCALE for v in streams["POSITION"]])
                own = (pkg, slots[slot] if slot < len(slots) else 0)
                where = skins[slot] if slot < len(skins) and skins[slot][1] else own
                parts.append(self.primitive(streams, indices, self.material(*where)[0]))
            if parts:
                self.meshes.append({"name": self.game.path_of(pkg, e["index"] + 1), "primitives": parts})
            self.mesh_of[key] = len(self.meshes) - 1 if parts else None
        return self.mesh_of[key]

    def walls(self, pkg, e, eye=None):
        """The map's own geometry: one mesh, a part for each material. Returns the number of polygons."""
        b = bytes(pkg.data[e["offset"]:e["offset"] + e["size"]])
        _, o = self.game.files.block(b, pkg.names_of)
        # A level goes on in another way than a brush behind its vertices, so only the fields up to there are read.
        m, _ = self.game.shapes.read(self.game.shapes.MODEL[:7], b, o, pkg.names_of)
        # The corners of a polygon are on its plane, or this was not read right. A few are welded to a neighbour beside it: up to 4.3 cm in
        # M20D, further in M07B, M12A and M12B. So one corner in a hundred may be off, but none may point outside the list.
        beside, corners_ = [], 0
        for n in m["nodes"]:
            for x in m["vertices"][n["first_vertex"]:][:n["vertices"]]:
                if not 0 <= x["point"] < len(m["points"]):
                    raise self.game.Refused("the walls: a corner that is not there")
                corners_ += 1
                far = abs(sum(p * q for p, q in zip(m["points"][x["point"]], n["plane"])) - n["plane"][3])
                if far > 5:
                    beside.append(far)
        if len(beside) * 100 > corners_:
            raise self.game.Refused("the walls: corners beside their plane")
        if beside:
            self.left_out["corners more than 5 cm beside their plane, up to %.0f cm (kept)" % max(beside)] += len(beside)
        parts, sky, drawn = {}, {}, 0
        for n in m["nodes"]:
            s = m["surfaces"][n["surface"]]
            if n["vertices"] < 3:
                continue
            if s["flags"] & (INVISIBLE | BACKDROP | PORTAL):
                self.left_out["wall polygons that are not drawn (invisible, sky or portal)"] += 1
                continue
            material, size = self.material(pkg, self.game.reference(pkg, s["material"]))
            corners = [swap(m["points"][x["point"]]) for x in m["vertices"][n["first_vertex"]:][:n["vertices"]]]
            far = eye and max(math.dist([v * SCALE for v in c], eye) for c in corners) < 40       # the room the sky is painted in
            streams, indices = (sky if far else parts).setdefault(material, ({"POSITION": array.array("f"), "NORMAL": array.array("f"),
                                                            "TEXCOORD_0": array.array("f")}, array.array("I")))
            base, u, v = m["points"][s["base"]], m["vectors"][s["texture_u"]], m["vectors"][s["texture_v"]]
            points = [m["points"][x["point"]] for x in m["vertices"][n["first_vertex"]:][:n["vertices"]]]
            normal, first = n["plane"][:3], len(streams["POSITION"]) // 3
            for p in points:
                away = [p[k] - base[k] for k in range(3)]
                streams["POSITION"].extend(x * SCALE for x in swap(p))
                streams["NORMAL"].extend(swap(normal))
                streams["TEXCOORD_0"].extend(sum(a * w for a, w in zip(away, axis)) / side for axis, side in zip((u, v), size))
            area = [0.0, 0.0, 0.0]                     # which way round the polygon goes, seen from its front
            for p, q in zip(points, points[1:] + points[:1]):
                for k in range(3):
                    area[k] += p[(k + 1) % 3] * q[(k + 2) % 3] - p[(k + 2) % 3] * q[(k + 1) % 3]
            ahead = sum(a * w for a, w in zip(area, normal)) > 0
            for k in range(1, len(points) - 1):        # y and z are exchanged, so the order turns too
                indices.extend((first, first + k + 1, first + k) if ahead else (first, first + k, first + k + 1))
            drawn += 1
        if parts:
            self.meshes.append({"name": "Walls", "primitives": [self.primitive(*p, mat) for mat, p in parts.items()]})
            self.nodes.append({"name": "Walls", "mesh": len(self.meshes) - 1})
        if sky:
            self.meshes.append({"name": "Sky", "primitives": [self.primitive(*p, mat) for mat, p in sky.items()]})
            self.nodes.append({"name": "Sky", "mesh": len(self.meshes) - 1})
        return drawn

    def model(self, pkg, e):
        """The corners of the polygons of a brush, each a list of points."""
        b = bytes(pkg.data[e["offset"]:e["offset"] + e["size"]])
        _, o = self.game.files.block(b, pkg.names_of)
        m, _ = self.game.shapes.read(self.game.shapes.MODEL[:7], b, o, pkg.names_of)
        return [[m["points"][x["point"]] for x in m["vertices"][n["first_vertex"]:][:n["vertices"]]] for n in m["nodes"] if n["vertices"] > 2]

    def block(self, pkg, values):
        """The triangles of a volume that nobody walks through, in metres, as one flat list."""
        found = self.game.find(pkg, self.game.reference(pkg, values.get("Brush")))
        if not found:
            return []
        place, turn = number(values, "Location", [0, 0, 0]), axes(number(values, "Rotation", [0, 0, 0]))
        pivot, size = number(values, "PrePivot", [0, 0, 0]), number(values, "DrawScale", 1.0)
        out = []
        for points in self.model(*found):
            q = []
            for p in points:
                d = [size * (p[k] - pivot[k]) for k in range(3)]
                q.append([round(x * SCALE, 3) for x in swap([place[k] + sum(d[a] * turn[a][k] for a in range(3)) for k in range(3)])])
            for k in range(1, len(q) - 1):
                out.extend(q[0] + q[k] + q[k + 1])
        return out

    def terrain(self, pkg, e, values):
        """Draws the ground as the game has it finished: a grid of corners with normals and baked light. Returns its layers of pictures."""
        b, compact = self.game.payload(pkg, e), self.game.tex.compact
        _, o, why = self.game.files.ps.read_block(b, pkg)
        count, o = compact(b, o)
        for _ in range(count):
            _, o = compact(b, o)
        n, o = compact(b, o)
        points = struct.unpack_from("<%df" % (3 * n), b, o)
        o += 12 * n + 8
        again, o = compact(b, o)
        normals = struct.unpack_from("<%df" % (6 * again), b, o)
        o += 24 * again + 96
        wide, high = struct.unpack_from("<ii", b, o)
        colours, o = compact(b, o + 8)
        side = round(n ** 0.5)
        if not n == again == colours == side * side or o + 4 * n != len(b):
            raise self.game.Refused("the terrain does not end where it should")

        def bits(name):
            raw = values.get(name)
            raw = bytes.fromhex(raw["unread"]) if isinstance(raw, dict) else b""
            words, at = compact(raw, 0) if raw else (0, 0)
            return raw[at:at + 4 * words]
        shown, turned = bits("QuadVisibilityBitmap"), bits("EdgeTurnBitmap")
        bit = lambda a, i, default: a[i >> 3] >> (i & 7) & 1 if i >> 3 < len(a) else default          # noqa: E731
        streams = {"POSITION": array.array("f"), "NORMAL": array.array("f"), "TEXCOORD_0": array.array("f"), "COLOR_0": array.array("B", b[o:o + 4 * n])}
        for i in range(n):
            normal = [normals[6 * i + k] + normals[6 * i + 3 + k] for k in range(3)]
            size = math.sqrt(sum(x * x for x in normal)) or 1
            streams["POSITION"].extend(x * SCALE for x in swap(points[3 * i:3 * i + 3]))
            streams["NORMAL"].extend(x / size for x in swap(normal))
            streams["TEXCOORD_0"].extend(((i % side + 0.5) / side, (i // side + 0.5) / side))
        indices, hidden = array.array("I"), 0
        for y in range(side - 1):
            for x in range(side - 1):
                a = y * side + x
                if not bit(shown, a, 1):
                    hidden += 1
                    continue
                c = a, a + 1, a + side + 1, a + side
                indices.extend((c[0], c[3], c[1], c[1], c[3], c[2]) if bit(turned, a, 0) else (c[0], c[2], c[1], c[0], c[3], c[2]))     # swap() mirrors
        layers = []
        for i in range(32):
            layer = {x["name"]: x["value"] for x in values.get("Layers[%d]" % i if i else "Layers") or ()}
            found = self.game.find(pkg, self.game.reference(pkg, layer.get("Texture")))
            cover = self.game.find(pkg, self.game.reference(pkg, layer.get("AlphaMap")))
            below = self.picture(*found) if found else None
            if not below or not cover:
                continue
            plane = {q["name"]: {x["name"]: x["value"] for x in q["value"]} for q in layer["TerrainMatrix"]}
            layers.append({"picture": self.images[self.image(*below[:2])[0]]["name"], "cover": self.images[self.image(*cover)[0]]["name"],
                           "u": [plane["XPlane"]["X"] / SCALE, plane["ZPlane"]["X"] / SCALE, plane["YPlane"]["X"] / SCALE, plane["WPlane"]["X"]],
                           "v": [plane["XPlane"]["Y"] / SCALE, plane["ZPlane"]["Y"] / SCALE, plane["YPlane"]["Y"] / SCALE, plane["WPlane"]["Y"]]})
        self.materials.append({"name": "terrain", "pbrMetallicRoughness": {"metallicFactor": 0, "roughnessFactor": 0.95}})
        title = pkg.name(e["name"])
        self.meshes.append({"name": title, "primitives": [self.primitive(streams, indices, len(self.materials) - 1)]})
        self.nodes.append({"name": title, "mesh": len(self.meshes) - 1})
        return {"name": title, "side": side, "hidden": hidden, "layers": layers}

    def write(self, name):
        doc = {"asset": {"version": "2.0", "generator": "export_level.py"}, "scene": 0,
               "scenes": [{"name": name, "nodes": list(range(len(self.nodes)))}], "nodes": self.nodes, "meshes": self.meshes,
               "materials": self.materials, "images": self.images, "textures": [{"source": i} for i in range(len(self.images))],
               "accessors": self.accessors, "bufferViews": self.views, "buffers": [{"byteLength": len(self.blob), "uri": "level.bin"}]}
        os.makedirs(self.folder, exist_ok=True)
        with open(os.path.join(self.folder, "level.bin"), "wb") as fh:
            fh.write(self.blob)
        with open(os.path.join(self.folder, "level.gltf"), "w", encoding="utf-8") as fh:
            json.dump({k: v for k, v in doc.items() if v != []}, fh, separators=(",", ":"))


def export(game, name, out):
    path = next(p for p in game.places[name.lower()] if p.lower().endswith(".unr"))
    pkg, folder = game.package(path), os.path.join(out, name)          # the disc writes some of its maps' names small
    more = {"terrain": [], "blocks": [], "sky": [], "effects": {}, "hidden": []}
    zone = lambda v: next((x["value"] for x in v.get("Region") or () if x["name"] == "ZoneNumber"), None)          # noqa: E731
    sky = set()
    for e in pkg.exports:
        if pkg.class_name_of(e) == "SkyZoneInfo":
            values = game.properties(pkg, e)
            sky.add(zone(values))
            more["eye"] = swap([x * SCALE for x in values["Location"]])
    scene, actors, placed, unread = Scene(game, folder), [], collections.Counter(), collections.Counter()
    for e in pkg.exports:
        kind = pkg.class_name_of(e)
        if kind in LISTS or not e["size"]:
            continue
        try:
            values = game.properties(pkg, e)
        except (game.Refused, struct.error, IndexError) as err:
            unread["%s (%s)" % (kind, err)] += 1
            continue
        actors.append({"name": pkg.name(e["name"]), "class": kind, "properties": values})
        try:
            if kind == "TerrainInfo":
                more["terrain"].append(scene.terrain(pkg, e, values))
            elif kind == "BlockingVolume":
                more["blocks"].append(scene.block(pkg, values))
            elif kind == "SpriteEmitter" and values.get("Texture"):
                found = game.find(pkg, game.reference(pkg, values["Texture"]))
                below = scene.picture(*found) if found else None
                if below:
                    more["effects"][actors[-1]["name"]] = scene.images[scene.image(*below[:2])[0]]["name"]
        except (game.Refused, struct.error, IndexError, KeyError) as err:
            scene.left_out["%s (%r)" % (kind, err)] += 1
        if kind == "Gate":                                       # its class has the meshes, the map only the place
            for part in ("Gate_Body", "Gate_Symbol_Ring"):
                parts = game.package(game.places["stargate_gate_meshes"][0])
                scene.nodes.append({"name": "%s_%s" % (actors[-1]["name"], part), **placement(values),
                                    "mesh": scene.mesh(parts, parts.by_path[("staticmesh", part.lower())])})
        if kind in OWN_MESH and not values.get("StaticMesh"):
            package, name_ = OWN_MESH[kind].lower().split(".")
            parts = game.package(game.places[package][0])
            number_ = scene.mesh(parts, parts.by_path.get(("staticmesh", name_)) or next(x for k, x in parts.by_path.items() if k[0] == "staticmesh" and k[1].split(".")[-1] == name_))
            scene.nodes.append({"name": actors[-1]["name"], "mesh": number_, **placement(values)})
            placed[kind] += 1
            continue
        mesh = game.find(pkg, game.reference(pkg, values.get("StaticMesh")))
        if not e["flags"] & HAS_STACK or not values.get("StaticMesh"):
            continue
        if values.get("bHidden"):
            more["hidden"].append(actors[-1]["name"])      # a script may show it
        if not mesh:
            scene.left_out["mesh not found: " + values["StaticMesh"]] += 1
        else:
            skins = [(pkg, game.reference(pkg, s)) for s in values.get("Skins") or () if isinstance(s, (str, type(None)))]
            number_ = scene.mesh(*mesh, skins, scene.light(pkg, values))
            if number_ is not None:
                scene.nodes.append({"name": actors[-1]["name"], "mesh": number_, **placement(values)})
                placed[kind] += 1
                if sky and (zone(values) in sky or math.dist(scene.nodes[-1]["translation"], more["eye"]) < 40):
                    more["sky"].append(actors[-1]["name"])
    models = [e for e in pkg.exports if pkg.class_name_of(e) == "Model"]
    walls = scene.walls(pkg, max(models, key=lambda e: e["size"]), more.get("eye")) if models else 0
    scene.write(name)
    with open(os.path.join(folder, "actors.json"), "w", encoding="utf-8") as fh:
        json.dump({"map": name, "actors": actors}, fh, indent=1)
    with open(os.path.join(folder, "more.json"), "w", encoding="utf-8") as fh:
        json.dump(more, fh)
    print("%s: %d actors and objects read, %d not" % (name, len(actors), sum(unread.values())))
    print("  placed: %s; %d different meshes, %d wall polygons" % (", ".join("%d %s" % (n, k) for k, n in placed.most_common()),
                                                                 len(scene.mesh_of), walls))
    print("  %d terrains with %s layers, %d volumes that block, %d parts of the sky, %d effects" % (len(more["terrain"]),
          "/".join(str(len(t["layers"])) for t in more["terrain"]) or "no", len(more["blocks"]), len(more["sky"]), len(more["effects"])))
    print("  %d materials, %d pictures, %.1f MB of geometry" % (len(scene.materials), len(scene.images), len(scene.blob) / 2**20))
    for what, n in game.unread.most_common(8):
        print("  kept as bytes: %d x %s" % (n, what))
    for what, n in game.near.most_common(8):
        print("  a near name used: %d x %s" % (n, what))
    for what, n in [*unread.most_common(8), *scene.left_out.most_common(12)]:
        print("  left out: %d x %s" % (n, what))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--decomp", required=True, help="a checkout of stargate-alliance-decomp")
    ap.add_argument("--dump", required=True, help="the game directory")
    ap.add_argument("--map", required=True)
    ap.add_argument("--out", default="content")
    args = ap.parse_args()
    return export(Game(os.path.expanduser(args.decomp), args.dump), args.map, args.out)


if __name__ == "__main__":
    sys.exit(main())
