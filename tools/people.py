#!/usr/bin/env python3
"""Finer people: rounder shapes and skin without painted light, from content/characters and content/hd into content/people.

    .venv/bin/python tools/people.py [NAME ...]

Every triangle becomes four, those of heads and hands sixteen, bent along the normals (as in curved PN triangles), so outlines are round.
Bones, weights and the places of all old corners stay as they are; moves and lip movements fit as before. Of the pictures of skin the slow
changes of light and colour are taken out, because the game lights them itself. The alpha of such a picture says what is skin (1) and what
hair, cloth or metal (0).
"""
import json
import os
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw

import room

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PEOPLE = ["oneill", "carter", "jackson", "tealc", "grey", "soldier", "jaffa", "doctor", "hammond", "walter", "engineer"]
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
SKIN = ["head_s", "hands", "face", "thomas"]
FINE = SKIN + ["head", "packs", "torso"]
# How light skin is and its colour, the same for face and hands. Who is not here keeps what the picture has.
TONE = {"oneill": (0.165, (1.52, 0.91, 0.58)), "carter": (0.2, (1.46, 0.92, 0.64)), "jackson": (0.18, (1.49, 0.915, 0.61)), "tealc": (0.085, (1.55, 0.89, 0.60)),
        "grey": (0.195, (1.47, 0.92, 0.65)), "hud_hands": (0.165, (1.52, 0.91, 0.58)), "thomas": (0.185, (1.48, 0.92, 0.62)), "doctor": (0.2, (1.47, 0.92, 0.64))}


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class File:
    def __init__(self, path):
        data = open(path, "rb").read()
        n = struct.unpack_from("<I", data, 12)[0]
        self.doc, self.blob = json.loads(data[20:20 + n]), bytearray(data[28 + n:])

    def read(self, i):
        a = self.doc["accessors"][i]
        v = self.doc["bufferViews"][a["bufferView"]]
        t, w = TYPES[a["componentType"]], WIDE[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", 0)
        size = np.dtype(t).itemsize * w
        if step and step != size:
            raw = np.frombuffer(self.blob, np.uint8, step * (a["count"] - 1) + size, at)
            rows = np.lib.stride_tricks.as_strided(raw, (a["count"], size), (step, 1)).copy()
            return rows.view(t).reshape(-1, w)
        return np.frombuffer(self.blob, t, a["count"] * w, at).reshape(-1, w).copy()

    def add(self, array, kind, target):
        self.blob.extend(bytes(-len(self.blob) % 4))
        data = array.tobytes()
        self.doc["bufferViews"].append({"buffer": 0, "byteOffset": len(self.blob), "byteLength": len(data), "target": target})
        self.blob.extend(data)
        one = {"bufferView": len(self.doc["bufferViews"]) - 1, "componentType": {v: k for k, v in TYPES.items()}[array.dtype.type], "count": len(array), "type": kind}
        if kind == "VEC3" and array.dtype == np.float32:
            one["min"], one["max"] = array.min(0).tolist(), array.max(0).tolist()
        self.doc["accessors"].append(one)
        return len(self.doc["accessors"]) - 1

    def write(self, path):
        self.doc["buffers"] = [{"byteLength": len(self.blob)}]
        text = json.dumps(self.doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        blob = bytes(self.blob) + bytes(-len(self.blob) % 4)
        with open(path, "wb") as fh:
            fh.write(struct.pack("<4s2I", b"glTF", 2, 28 + len(text) + len(blob)))
            fh.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def smooth_normals(parts):
    """The normal of each place over all parts, with the angles of the triangles as weights; sharp edges above 75 degrees stay."""
    out = []
    for p in parts:
        v, f = p["v"], p["f"]
        key = np.round(v * 5000).astype(np.int64)
        _, at = np.unique(key, axis=0, return_inverse=True)
        at = at.ravel()
        face = unit(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]))
        total = np.zeros((at.max() + 1, 3))
        for k in range(3):
            a, b = v[f[:, (k + 1) % 3]] - v[f[:, k]], v[f[:, (k + 2) % 3]] - v[f[:, k]]
            wide = np.arccos(np.clip(np.sum(unit(a) * unit(b), 1), -1, 1))
            np.add.at(total, at[f[:, k]], face * wide[:, None])
        n = unit(total)[at]
        own = unit(p["n"])
        flip = np.sum(n * own, 1) < 0.26                   # both sides of a thin piece, or a sharp edge
        n[flip] = own[flip]
        out.append(n)
    return out


def divide(p, n):
    v, f = p["v"], p["f"]
    key = np.round(v * 5000).astype(np.int64)
    _, at = np.unique(key, axis=0, return_inverse=True)
    at = at.ravel()
    edges = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    pair, where = np.unique(np.sort(edges, 1), axis=0, return_inverse=True)
    where = where.ravel()
    place = np.sort(at[pair], 1)
    _, group = np.unique(place, axis=0, return_inverse=True)
    group = group.ravel()
    uses = np.bincount(group[where], minlength=group.max() + 1)
    a, b = pair[:, 0], pair[:, 1]
    middle = (v[a] + v[b]) / 2
    d = v[b] - v[a]
    bend = (np.sum(-d * n[b], 1)[:, None] * n[b] + np.sum(d * n[a], 1)[:, None] * n[a]) / 8
    most = np.linalg.norm(d, axis=1, keepdims=True) * 0.2
    size = np.linalg.norm(bend, axis=1, keepdims=True)
    bend *= np.minimum(1, most / np.maximum(size, 1e-9))
    bend[uses[group] == 1] = 0                             # an open edge stays where the next part expects it
    total, count = np.zeros((group.max() + 1, 3)), np.bincount(group)[:, None]      # the same on both sides of a seam of the picture
    np.add.at(total, group, bend)
    middle = middle - (total / count)[group]
    m = len(v) + where.reshape(3, -1).T
    new = np.concatenate([np.stack(x, 1) for x in [(f[:, 0], m[:, 0], m[:, 2]), (m[:, 0], f[:, 1], m[:, 1]), (m[:, 2], m[:, 1], f[:, 2]), (m[:, 0], m[:, 1], m[:, 2])]])
    bones = max(p["j"].max(), 0) + 1
    full = np.zeros((len(v), bones))
    np.put_along_axis(full, p["j"].astype(int), 0, 1)
    for k in range(4):
        np.add.at(full, (np.arange(len(v)), p["j"][:, k].astype(int)), p["w"][:, k])
    half = (full[a] + full[b]) / 2
    best = np.argsort(-half, 1)[:, :4]
    if best.shape[1] < 4:
        best = np.pad(best, ((0, 0), (0, 4 - best.shape[1])))
        w = np.take_along_axis(half, best, 1)
        w[:, bones:] = 0
    else:
        w = np.take_along_axis(half, best, 1)
    w /= w.sum(1, keepdims=True)
    return {"v": np.concatenate([v, middle]), "n": np.concatenate([p["n"], unit(p["n"][a] + p["n"][b])]), "t": np.concatenate([p["t"], (p["t"][a] + p["t"][b]) / 2]),
            "j": np.concatenate([p["j"], best]), "w": np.concatenate([p["w"], w]), "f": new}


def arms(g, q):
    """How much of each corner hangs on an arm: what is not drawn through his own eyes."""
    joints = [g.doc["nodes"][i]["name"].lower() for i in g.doc["skins"][0]["joints"]]
    on = np.array([any(k in n for k in ("upperarm", "forearm", "foretwist", "hand", "finger", "arm1", "arm2", "palm")) for n in joints], float)
    much = (on[np.minimum(q["j"], len(on) - 1)] * q["w"]).sum(1)
    return np.stack([much, np.zeros_like(much)], 1).astype(np.float32)


def loose_parts(q):
    """A number for each corner: the same for all that hang together."""
    _, at = np.unique(np.round(q["v"], 4), axis=0, return_inverse=True)
    at = at.ravel()
    low = np.arange(at.max() + 1)
    while True:
        least = low[at[q["f"]]].min(1)
        new = low.copy()
        for k in range(3):
            np.minimum.at(new, at[q["f"][:, k]], least)
        new = new[new]
        if (new == low).all():
            return low[at]
        low = new


def take_faces(q, keep):
    used, f = np.unique(q["f"][keep], return_inverse=True)
    return {**{k: q[k][used] for k in "vntjw"}, "f": f.reshape(-1, 3)}


def uniform(name, joints, parts, whats):
    """The team of the series wears a vest, a plain belt and one holster on the right thigh: the original's green pouches all round the hips go."""
    names = np.array([j.lower() for j in joints])
    packs = next((i for i, w in enumerate(whats) if "packs" in w), None)
    for i, what in enumerate(whats):
        if packs is None or not any(k in what for k in ("packs", "torso")):
            continue
        q = parts[i]
        piece = loose_parts(q)
        of = piece[q["f"][:, 0]]
        main = q["j"][np.arange(len(q["j"])), q["w"].argmax(1)]
        for k in np.unique(of):
            here = piece == k
            on = names[np.bincount(main[here]).argmax()]
            if (of == k).sum() > 400 or "head" in on or "spine" in on:
                continue
            holster = on == "bip01 r thigh" and q["v"][here, 1].min() < -0.3
            if holster and i != packs:                     # the soldier's is painted like the jacket
                more = take_faces(q, of == k)
                old = parts[packs]
                parts[packs] = {**{c: np.concatenate([old[c], more[c]]) for c in "vntjw"}, "f": np.concatenate([old["f"], more["f"] + len(old["v"])])}
            if not holster or i != packs:
                q["f"] = q["f"][of != k]
                of = piece[q["f"][:, 0]]
        parts[i] = take_faces(parts[i], slice(None))
        if name == "carter" and "torso" in what:
            earth_patch(parts[i])


def earth_patch(q):
    """Carter has the badge of the SGC on both arms. The left one gets the Earth, from the part of the picture that O'Neill's left arm has."""
    g = File(os.path.join(HERE, "content/characters/oneill.glb"))
    p = next(p for m in g.doc["meshes"] for p in m["primitives"] if "torso" in g.doc["materials"][p["material"]]["name"].lower())
    v, t, f = g.read(p["attributes"]["POSITION"]), g.read(p["attributes"]["TEXCOORD_0"]), g.read(p["indices"]).reshape(-1, 3).astype(int)
    near = np.hypot(*(t - [0.267, 0.55]).T) < 0.13
    left = np.unique(f[(near[f] & (v[f][..., 0] > 0.15) & (t[f][..., 0] > 0.17)).all(1)])
    right = np.nonzero(v[:, 0] < -0.15)[0]
    far = np.linalg.norm(v[left][:, None] * [-1, 1, 1] - v[right][None], axis=2)
    pair = right[far.argmin(1)]
    good = (far.min(1) < 0.004) & (np.hypot(*(t[pair] - [0.449, 0.166]).T) < 0.16)
    a, b = t[pair[good]], t[left[good]]
    way, *_ = np.linalg.lstsq(np.c_[a, np.ones(len(a))], b, rcond=None)
    off = np.linalg.norm(np.c_[a, np.ones(len(a))] @ way - b, axis=1).max()
    close = np.linalg.norm(q["t"][:, None] - a[None], axis=2).min(1) < 0.02
    face = (close[q["f"]] & (q["v"][q["f"]][..., 0] > 0.12)).all(1)
    used, new = np.unique(q["f"][face], return_inverse=True)
    q["f"] = q["f"].copy()
    q["f"][face] = new.reshape(-1, 3) + len(q["v"])
    more = np.c_[q["t"][used], np.ones(len(used))] @ way
    for k in "vnjw":
        q[k] = np.concatenate([q[k], q[k][used]])
    q["t"] = np.concatenate([q["t"], more])
    print("carter: %d faces of the left arm get the Earth, laid on within %.3f" % (face.sum(), off))


def shape(name, folder="characters"):
    g = File(os.path.join(HERE, "content", folder, name + ".glb"))
    before = after = 0
    for m in g.doc["meshes"]:
        parts = []
        for p in m["primitives"]:
            a = p["attributes"]
            w = g.read(a["WEIGHTS_0"]).astype(float)
            if g.doc["accessors"][a["WEIGHTS_0"]]["componentType"] == 5121:
                w /= 255
            parts.append({"v": g.read(a["POSITION"]).astype(float), "n": g.read(a["NORMAL"]).astype(float), "t": g.read(a["TEXCOORD_0"]).astype(float),
                          "j": g.read(a["JOINTS_0"]).astype(np.int64), "w": w, "f": g.read(p["indices"]).reshape(-1, 3).astype(np.int64)})
        whats = [g.doc["materials"][p["material"]]["name"].lower() for p in m["primitives"]]
        if folder == "characters":
            uniform(name, [g.doc["nodes"][i]["name"] for i in g.doc["skins"][0]["joints"]], parts, whats)
        for i, p in enumerate(m["primitives"]):
            what = whats[i]
            before += len(parts[i]["f"])
            if "teeth" in what:
                continue
            q = parts[i]
            for _ in range(2 if any(k in what for k in FINE) else 1):
                q = divide(q, smooth_normals([q])[0])
            n = smooth_normals([q])[0]
            after += len(q["f"])
            joint = np.uint8 if q["j"].max() < 256 else np.uint16
            p["attributes"] = {"POSITION": g.add(q["v"].astype(np.float32), "VEC3", 34962), "NORMAL": g.add(n.astype(np.float32), "VEC3", 34962),
                               "TEXCOORD_0": g.add(q["t"].astype(np.float32), "VEC2", 34962), "JOINTS_0": g.add(q["j"].astype(joint), "VEC4", 34962),
                               "WEIGHTS_0": g.add(q["w"].astype(np.float32), "VEC4", 34962), "TEXCOORD_1": g.add(arms(g, q), "VEC2", 34962)}
            p["indices"] = g.add(q["f"].astype(np.uint32).reshape(-1, 1), "SCALAR", 34963)
    g.write(os.path.join(HERE, "content/people", name + ".glb"))
    print("%s: %d triangles, were %d" % (name, after, before))
    return [i["name"] for i in g.doc["images"]]


def blur(a, r):
    """Three boxes, nearly a bell; the edges are repeated."""
    for _ in range(3):
        for axis in (0, 1):
            pad = [(0, 0)] * a.ndim
            pad[axis] = (r + 1, r)
            c = np.cumsum(np.pad(a, pad, mode="edge"), axis=axis, dtype=np.float64)
            n = a.shape[axis]
            a = (np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis) - np.take(c, range(0, n), axis)) / (2 * r + 1)
    return a


def linear(c):
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def screen(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - 0.055)


HAIR = {"doctor_face": [[(0.31, 0), (0.84, 0), (0.82, 0.27), (0.72, 0.29), (0.655, 0.41), (0.57, 0.45), (0.55, 0.52), (0.42, 0.42), (0.3, 0.12)],
                        [(0, 0.225), (0.37, 0.225), (0.37, 0.62), (0, 0.62)]]}


def even_hair(c, shapes):
    """The second piece of hair as light, and of the same colour, as the first; its strands stay."""
    tall, wide = c.shape[:2]
    pieces = []
    for shape in shapes:
        drawn = Image.new("L", (wide, tall))
        ImageDraw.Draw(drawn).polygon([(x * wide, y * tall) for x, y in shape], fill=255)
        pieces.append((np.asarray(drawn) > 0) & (c.sum(-1) > 0.03))         # not the black between the pieces
    first, second = pieces
    y = np.arange(tall)[:, None] / tall
    low = np.median(c[first & (y > 0.18)], axis=0)         # where the ponytail begins
    k = tall // 24
    weight = blur(second.astype(float), k) + 1e-3
    slow = np.stack([blur(c[..., i] * second, k) / weight for i in range(3)], -1)
    even = c * np.clip(low / np.maximum(slow, 1e-3), 0.6, 4.0) ** 0.9
    return np.where(second[..., None], np.minimum(even, 0.9), c)


def skin(name):
    path = os.path.join(HERE, "content/hd", name + "_c.png")
    if not os.path.exists(path):
        return
    rgb = np.asarray(Image.open(path).convert("RGB")).astype(float) / 255
    half = np.asarray(Image.open(path).convert("RGB").resize((rgb.shape[1] // 2, rgb.shape[0] // 2), Image.LANCZOS)).astype(float) / 255
    c = linear(half)
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    light = c @ [0.2126, 0.7152, 0.0722]
    warm = np.clip((r / np.maximum(g, 1e-4) - 1.12) / 0.25, 0, 1) * np.clip((g / np.maximum(b, 1e-4) - 0.85) / 0.2, 0, 1) * np.clip((light - 0.012) / 0.03, 0, 1)
    pale = np.clip((light - 0.16) / 0.1, 0, 1) * np.clip((r / np.maximum(b, 1e-4) - 0.95) / 0.15, 0, 1)    # painted shine
    small = max(half.shape[0] // 256, 1)
    mask = np.clip(blur(np.maximum(warm, pale), 3 * small) * 1.6 - 0.35, 0, 1)
    for k, shapes in HAIR.items():                         # fair hair has the colour of skin
        if k in name.lower():
            drawn = Image.new("L", (half.shape[1], half.shape[0]))
            for shape in shapes:
                ImageDraw.Draw(drawn).polygon([(x * half.shape[1], y * half.shape[0]) for x, y in shape], fill=255)
            mask = mask * (1 - blur(np.asarray(drawn) / 255.0, 3 * small))
    chin = np.zeros_like(light)                            # the black that is painted under a chin is skin too
    if "_head" in name and "serpent" not in name or "thomas" in name:
        y, x = np.mgrid[0:light.shape[0], 0:light.shape[1]] / np.array(light.shape)[:, None, None]
        low, high = (0.66, 0.93) if "tealc" in name else (0.7, 0.86)
        inside = np.clip((y - low + 0.06) / 0.06, 0, 1) * np.clip((high - y) / 0.03, 0, 1) * np.clip((0.25 - np.abs(x - 0.5)) / 0.05, 0, 1)
        chin = blur(inside * (1 - mask), 5 * small)
    brow = np.zeros_like(light)
    if "carter_head_c" in name + "_c" or "jackson_head_c" in name + "_c":      # the shadow of a cap that is no longer there
        y, x = np.mgrid[0:light.shape[0], 0:light.shape[1]] / np.array(light.shape)[:, None, None]
        end = 0.085 if "carter" in name else 0.02
        brow = np.clip((end - y) / 0.025, 0, 1) * np.clip((0.17 - np.abs(x - 0.5)) / 0.04, 0, 1)
    if mask.max() < 0.1:
        return
    usual = np.median(light[mask > 0.8])
    tint = np.median((c / np.maximum(light, 1e-4)[..., None])[mask > 0.8], axis=0)
    for k, (l, t) in TONE.items():
        if k in name.lower():
            usual, tint = l, np.array(t)
    wide = 14 * small
    weight = blur(mask, wide) + 1e-3
    slow = blur(light * mask, wide) / weight
    slow_tint = blur((c / np.maximum(light, 1e-3)[..., None]) * mask[..., None], wide) / weight[..., None]
    gain = np.clip((usual / np.maximum(slow, 1e-3)) ** 0.62, 0.4, 2.8)
    if "doctor" in name:                                   # hardly any light is painted here, and it is what gives the face its shape
        gain = np.full_like(gain, (usual / np.median(light[mask > 0.8])) ** 0.8)
    flat = c * gain[..., None]
    hue = np.clip(tint / np.maximum(slow_tint, 1e-3), 0.55, 1.8) ** 0.85
    flat = flat * hue
    top = usual * 1.9                                      # highlights bend down to a limit
    now = flat @ [0.2126, 0.7152, 0.0722]
    over = np.where(now > usual * 1.25, usual * 1.25 + (top - usual * 1.25) * (1 - np.exp(-(now - usual * 1.25) / (top - usual * 1.25))), now)
    flat = flat * (over / np.maximum(now, 1e-4))[..., None]
    rng = np.random.default_rng(3)
    plain = tint * usual * 0.8 * (1 + 0.05 * rng.standard_normal(light.shape))[..., None]
    change = flat / np.maximum(c, 1e-3)
    # the soot round eyes, nose and mouth is painted shadow: the game has shadows of its own
    if any(k in name.lower() for k in ("_head", "face", "thomas")) and "serpent" not in name and "doctor" not in name:
        so_far = flat * mask[..., None] + c * (1 - mask[..., None])
        near = np.clip(blur(mask, 18 * small) * 2.5 - 0.9, 0, 1)
        share = blur(so_far @ [0.2126, 0.7152, 0.0722], 4 * small) / usual
        lift = 1 + near * np.clip((share - 0.1) / 0.22, 0, 1) * (np.clip((0.95 / np.maximum(share, 0.05)) ** 0.55, 1, 2.1) - 1)
        change = (change * mask[..., None] + 1 - mask[..., None]) * lift[..., None] * (1 + (lift - 1)[..., None] * [0.12, -0.01, -0.12])
        mask_ = np.ones_like(mask)
    else:
        mask_ = mask
    size = (rgb.shape[1], rgb.shape[0])
    big = np.stack([np.asarray(Image.fromarray((change[..., k] * mask_ + 1 - mask_).astype(np.float32), "F").resize(size, Image.BILINEAR)) for k in range(3)], -1)
    full = np.asarray(Image.fromarray(mask.astype(np.float32), "F").resize(size, Image.BILINEAR))
    bare = np.stack([np.asarray(Image.fromarray(plain[..., k].astype(np.float32), "F").resize(size, Image.BILINEAR)) for k in range(3)], -1)
    chin = np.maximum(chin, brow)
    fill = np.asarray(Image.fromarray(chin.astype(np.float32), "F").resize(size, Image.BILINEAR))
    done = linear(rgb) * big
    done = done * (1 - fill[..., None]) + bare * fill[..., None]
    if "doctor_face" in name:                              # her ponytail is painted darker than the hair it hangs from, which shows as a seam
        done = even_hair(done, HAIR["doctor_face"])
    out = np.dstack([screen(done), np.maximum(full, fill)])
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(HERE, "content/people", name + "_c.png"), compress_level=1)
    print("%s: %.0f%% skin, usual light %.2f" % (name, mask.mean() * 100, usual))


def main():
    os.makedirs(os.path.join(HERE, "content/people"), exist_ok=True)
    names = sys.argv[1:] or PEOPLE + ["hands_" + w for w in ("p90", "pistol", "spas12", "staff")]
    with ProcessPoolExecutor(room.workers(4, 2)) as pool:                   # a picture takes up to 1.5 GB
        found = pool.map(shape, names, ["first" if n.startswith("hands_") else "characters" for n in names])
        pictures = {p for some in found for p in some if any(k in p.lower() for k in ["head", "hands_", "face", "thomas", "_hands"]) and not any(k in p.lower() for k in ("hair", "glove"))}
        list(pool.map(skin, sorted(pictures)))


if __name__ == "__main__":
    main()
