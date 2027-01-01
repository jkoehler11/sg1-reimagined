#!/usr/bin/env python3
"""Folds, seams and stitches for the clothes, into content/people: run after costumes.py (which calls it) and faces.py.

    .venv/bin/python tools/cloth.py [part of a picture's name ...]

The original paints a few soft folds and nothing else. Here every dot of a picture knows where on the body it lies, so that cloth gathers where it does on people:
inside the elbows, behind the knees, over the boots, at the waist and below the arms. Seams run where a tailor puts them, pucker a little and have two rows of thread.
What a picture was before is kept in content/people/plain, so this can run again.
"""
import os
import shutil
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt

import room
import hair
import people
from faces import bell, bumps, put, soft, value_noise
from people import HERE, blur, linear, screen, unit

OUT = os.path.join(HERE, "content/people")
PLAIN = os.path.join(OUT, "plain")
LIGHT = np.array([0.2126, 0.7152, 0.0722], np.float32)
# picture: who wears it, which meshes have it, how strong the folds are, how much of the painted light goes
CLOTHES = {
    "sg1_tex.utx.sg1_oneill_torso": ("oneill", "oneill_torso", 1.0, 0.0),
    "sg1_tex.utx.sg1_oneill_legs": ("oneill", "oneill_legs", 1.0, 0.0),
    "sg1_tex.utx.sg1_tealc_torso": ("tealc", "tealc_torso", 1.0, 0.0),
    "Engineer_Tex.utx.sg_command_walter_torso": ("engineer", "walter_torso", 0.9, 0.75),
    "Engineer_Tex.utx.sg_command_walter_legs": ("engineer", "walter_legs", 0.9, 0.75),
    "siler_walter_legs": ("siler", "walter_legs", 0.9, 0.75),      # made by siler.py out of the engineer's: for shape() alone
    "WalterTex.utx.sg_command_walter_torso": ("walter", "walter_torso", 0.9, 0.75),
    "WalterTex.utx.sg_command_walter_legs": ("walter", "walter_legs", 0.9, 0.75),
    "HammondTex.utx.sg_command_hammond_torso": ("hammond", "hammond_torso", 0.75, 0.5),
    "Doctor_Female.utx.sg_command_doctor_torso": ("doctor", "doctor_torso", 0.55, 0.85),
    "Doctor_Female.utx.sg_command_doctor_face": ("doctor", "doctor_face_ss", 0.8, 0.5),
    "shifu_robe": ("shifu", "shifu_robe", 0.75, 0.0),        # made by boy.py, which also calls this
    "shifu_sleeves": ("shifu", "shifu_sleeves", 0.65, 0.0),
    "jacob_dress": ("selmak", "jacob_dress", 0.6, 0.0),      # made by jacob.py, which also calls this
    "jacob_limbs": ("selmak", "jacob_limbs", 0.95, 0.0),
}


def source(name, end):
    """The picture without folds."""
    kept, made, hd = (os.path.join(d, name + end + ".png") for d in (PLAIN, OUT, os.path.join(HERE, "content/hd")))
    if not os.path.exists(kept):                          # always, else the next run would take what this one made for the original
        os.makedirs(PLAIN, exist_ok=True)
        shutil.copy2(made if os.path.exists(made) else hd, kept)
    return np.asarray(Image.open(kept).convert("RGBA")).astype(np.float32) / 255


def places(who, mesh, size):
    """Where on the body each dot lies (left and right share a picture, so all on one side), and which dots are used at all."""
    g = people.File(os.path.join(OUT, who + ".glb"))
    d = g.doc
    s = d["skins"][0]
    pos = np.linalg.inv(g.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))[:, :3, 3]
    bones = {d["nodes"][j]["name"].lower().replace("bip01 ", ""): pos[i] for i, j in enumerate(s["joints"])}
    p, on = np.zeros((size, size, 3), np.float32), np.zeros((size, size), bool)
    for i in range(len(d["meshes"][0]["primitives"])):
        if mesh not in hair.what(g, i).lower():
            continue
        q = hair.part(g, i)
        f = q["f"][q["v"][q["f"]][:, :, 0].mean(1) > (-9 if who == "shifu" or mesh == "jacob_dress" else -0.004)]      # their two sides have pictures of their own
        v, t = q["v"] * [1, 1, 1], q["t"][f]
        t = (t - np.floor(t.mean(1, keepdims=True))) * size - 0.5
        for one, uv in zip(f, t):
            x, y = uv[:, 0], uv[:, 1]
            x0, x1, y0, y1 = max(int(np.floor(x.min())), 0), min(int(np.ceil(x.max())) + 1, size), max(int(np.floor(y.min())), 0), min(int(np.ceil(y.max())) + 1, size)
            det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
            if x1 <= x0 or y1 <= y0 or abs(det) < 1e-9:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
            a = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / det
            b = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / det
            ok = (a >= -0.01) & (b >= -0.01) & (a + b <= 1.01)
            p[y0:y1, x0:x1][ok] = (a[..., None] * v[one[0]] + b[..., None] * v[one[1]] + (1 - a - b)[..., None] * v[one[2]])[ok]
            on[y0:y1, x0:x1][ok] = True
    return p, on, bones


def ridges(q, seed, sharp=0.35, half=True):
    """Folds: rounded ridges with wide flat valleys between them, 0 to 1."""
    return np.exp(-(value_noise(q.astype(np.float32), seed, half) / sharp) ** 2)


class Limb:
    """An arm or a leg as a bent tube: how far along it each dot lies, and on which side."""
    def __init__(self, p, a, b, c):
        self.first, self.all = np.linalg.norm(b - a), np.linalg.norm(b - a) + np.linalg.norm(c - b)
        a, b, c = (k.astype(np.float32) for k in (a, b, c))
        u, w = unit((b - a)[None])[0].astype(np.float32), unit((c - b)[None])[0].astype(np.float32)
        s1, s2 = (p - a) @ u, (p - b) @ w
        lower = soft(((p - b) @ unit((u + w)[None])[0].astype(np.float32)), -0.04, 0.04)[..., None].astype(np.float32)
        out = ((p - a) - s1[..., None] * u) * (1 - lower) + ((p - b) - s2[..., None] * w) * lower
        self.s = (s1 * (1 - lower[..., 0]) + (self.first + s2) * lower[..., 0]).astype(np.float32)
        self.r = np.linalg.norm(out, axis=-1).astype(np.float32)
        self.e = (out / np.maximum(self.r, 1e-4)[..., None]).astype(np.float32)
        self.axis = (u * (1 - lower) + w * lower).astype(np.float32)
        self.inner = unit((w - u)[None])[0]

    def tube(self, along, around, slope=0.0):
        """A place for noise that closes round the limb."""
        s = self.s + slope * self.r * (self.e @ np.array([0.0, 0.3, 1.0], np.float32))
        return self.e * around + self.axis * (s * along)[..., None]

    def side(self, x, z):
        """How far (m, round the limb) from the line that runs along it on that side."""
        w = unit(np.array([[x, 0.0, z]]))[0].astype(np.float32)
        w = w - self.axis * (self.axis @ w)[..., None]
        w = w / np.maximum(np.linalg.norm(w, axis=-1, keepdims=True), 1e-4)
        return self.r * np.arccos(np.clip((self.e * w).sum(-1), -1, 1))


def dress(name):
    who, mesh, strong, plain = CLOTHES[name]
    c4, n4 = source(name, "_c"), source(name, "_n")
    size = c4.shape[0]
    if n4.shape[0] != size:
        n4 = np.asarray(Image.fromarray((n4 * 255 + 0.5).astype(np.uint8)).resize((size, size), Image.LANCZOS)).astype(np.float32) / 255
    p, on, bones = places(who, mesh, size)
    near = distance_transform_edt(~on, return_distances=False, return_indices=True)      # a rim round each piece, for the small versions of the picture
    p = p[near[0], near[1]]
    p[..., 0] = np.abs(p[..., 0])
    # where two pieces lie over each other on the picture, a dot and its neighbour are not neighbours on the body: neither folds nor thread there
    step = np.maximum(np.linalg.norm(np.diff(p, axis=0, append=p[-1:]), axis=-1), np.linalg.norm(np.diff(p, axis=1, append=p[:, -1:]), axis=-1))
    torn = np.clip(blur((step > 0.004).astype(np.float32), 4) * 8, 0, 1).astype(np.float32)
    c, light = linear(c4[..., :3]), linear(c4[..., :3]) @ LIGHT
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    box = lambda x0, y0, x1, y1: (x > x0) & (x < x1) & (y > y0) & (y < y1)
    blue = blur((c[..., 2] > c[..., 0] * 1.25).astype(np.float32), 3) > 0.5
    # what is cloth of the kind that folds, and what stiffer
    if "sg1_" in name or "jacob" in name:
        cloth, stiff = soft(blur(c4[..., 3], 2), 0.7, 0.95), soft(0.25 - np.abs(blur(c4[..., 3], 2) - 0.5), 0, 0.12)
    elif "walter_legs" in name:
        cloth, stiff = (box(0, 0, 1, 0.665) | box(0.35, 0.70, 0.545, 0.99) & blue).astype(np.float32), 0
    elif "walter_torso" in name:
        cloth, stiff = (y < 0.94).astype(np.float32), 0
    elif "hammond" in name:
        cloth, stiff = ((blue & (light > 0.06)) | box(0.02, 0.44, 0.38, 1)).astype(np.float32), 0
    elif "doctor_torso" in name:
        cloth, stiff = (box(0, 0, 0.45, 1) | box(0.45, 0.5, 0.485, 1) | (light > 0.07) & (c[..., 2] < c[..., 0] * 1.9) & (box(0.45, 0, 0.47, 0.5) | box(0.62, 0, 1, 0.52)) | box(0.44, 0.67, 0.89, 1)).astype(np.float32), 0
    elif "shifu" in name:
        cloth, stiff = np.ones((size, size), np.float32) * (p[..., 1] > 0.1), 0
    else:
        cloth, stiff = box(0, 0.73, 0.55, 1).astype(np.float32), 0
    kinds = [cloth > 0.5]
    if "hammond" in name or "doctor_torso" in name:         # two stuffs on one picture
        other = box(0.02, 0.44, 0.38, 1) if "hammond" in name else box(0.44, 0.67, 0.89, 1)
        kinds = [kinds[0] & other, kinds[0] & ~other]
    cloth = blur(cloth.astype(np.float32), 2).astype(np.float32) * (1 - torn)
    seed = len(name)
    # the painted light and its streaks
    if plain:
        for one in kinds:
            one = one & on
            usual = np.median(c[one], 0)
            m = blur(one.astype(np.float32), 2)
            slow = blur(light * one, size // 90) / (blur(one.astype(np.float32), size // 90) + 1e-3)
            fine = np.clip(light / np.maximum(slow, 1e-4), 0.45, 1.9)
            level = np.clip(slow / (usual @ LIGHT), 0.15, 4.0) ** (1 - plain)
            m = (m * min(plain * 1.3, 1))[..., None]
            c = (c * (1 - m) + usual * (fine * level)[..., None] * m).astype(np.float32)
    b = lambda n: bones[n]
    arm = Limb(p, b("l upperarm"), b("l forearm"), b("l hand"))
    leg = Limb(p, b("l thigh"), b("l calf"), b("l foot"))
    shoulder, hip, neck = b("l upperarm"), b("pelvis")[1], b("neck")[1]
    on_arm = soft(p[..., 0], shoulder[0] - 0.02, shoulder[0] + 0.05) * soft(arm.s, -0.02, 0.05) * soft(-arm.r, -0.15, -0.11)
    if "walter_torso" in name:
        on_arm = np.maximum(on_arm, soft(arm.s, -0.02, 0.03))
    coat = "doctor_torso" in name
    on_leg = soft(hip - p[..., 1], -0.02, 0.07) * (1 - on_arm) * (0 if coat else 1)
    trunk = (1 - on_arm) * (1 - on_leg)
    slow = value_noise(p * 9, seed) * 0.012                      # nothing runs quite straight
    h = np.zeros((size, size), np.float32)
    for limb, much, spots in (
            (arm, on_arm, ((arm.first, 0.085, 0.0085, 0.45), (arm.all - 0.05, 0.05, 0.0045, 0.0), (0.06, 0.07, 0.0060, 0.4))),
            (leg, on_leg, ((leg.first + 0.01, 0.09, 0.0085, 0.4), (leg.all - 0.12, 0.10, 0.0105, 0.0), (0.05, 0.08, 0.0080, 0.3)))):
        if much.max() < 0.05:
            continue
        limb.s = limb.s + slow
        inside = limb.e @ limb.inner.astype(np.float32)
        size_ = 0.0030 + sum(deep * bell(limb.s - at, wide) * (1 - turn + turn * inside) for at, wide, deep, turn in spots)
        wide_ = ridges(limb.tube(1 / 0.046, 0.75, 0.6), seed + 1)
        slim = ridges(limb.tube(1 / 0.024, 1.15, -0.5), seed + 2)
        long = ridges(limb.tube(1 / 0.11, 1.9, 0.0), seed + 3)
        h += much * size_ * (0.72 * wide_ + 0.3 * slim) + much * 0.0030 * long
    if trunk.max() > 0.05:
        waist, pit = bell(p[..., 1] - hip - 0.10, 0.07), np.exp(-(np.linalg.norm(p - (shoulder - [0.02, 0.13, 0]), axis=-1) / 0.10) ** 2)
        q = p + slow[..., None]
        size_ = 0.0026 + 0.0070 * waist * (0.3 if coat else 1) + 0.0060 * pit
        flat = np.stack([q[..., 0] / 0.13, (q[..., 1] + 0.45 * q[..., 0] - 0.2 * q[..., 2]) / 0.034, q[..., 2] / 0.13], -1)
        slant = np.stack([q[..., 0] / 0.10, (q[..., 1] - 0.9 * q[..., 0]) / 0.05, q[..., 2] / 0.10], -1)
        one = size_ * (0.7 * ridges(flat, seed + 4) + 0.35 * ridges(slant, seed + 5))
        if coat:                                          # it hangs
            hang = np.stack([q[..., 0] / 0.055, q[..., 1] / 0.5, q[..., 2] / 0.055], -1)
            one = one + soft(hip + 0.2 - p[..., 1], 0, 0.5) * 0.0110 * ridges(hang, seed + 6, 0.45)
        h += trunk * one
    h = h.astype(np.float32)
    bend = np.dstack([h, np.maximum(on_arm * soft(arm.all - 0.03 - arm.s, 0, 0.05), on_leg) * cloth])[::2, ::2].astype(np.float16)      # what the shape itself follows (shape())
    os.makedirs(PLAIN, exist_ok=True)
    np.save(os.path.join(PLAIN, name + "_h.npy"), bend * [strong, 1])
    # seams: a groove between two rows of thread, and the cloth on both sides puckers
    far = np.full((size, size), 1.0, np.float32)
    along = np.zeros((size, size), np.float32)
    def seam(d, s, where):
        nonlocal far, along
        d = np.where(where, d, 1.0)
        along = np.where(d < far, s, along)
        far = np.minimum(far, d)
    tailored = "hammond" not in name and "shifu" not in name and "jacob" not in name and not coat and "doctor" not in name
    if on_arm.max() > 0.05 and "doctor_face" not in name:
        w = (on_arm > 0.75) & (arm.r > 0.03) & (arm.r < 0.105)
        seam(arm.side(-0.75, -0.65), arm.s, (on_arm > 0.3) & (arm.r > 0.03) & (arm.r < 0.15) & (arm.s > 0.02))      # from the armpit on
        if "sg1_" not in name and "shifu" not in name and "jacob" not in name:    # under the vest otherwise
            seam(np.abs(arm.s - 0.03), arm.r * np.arctan2(arm.e[..., 2], arm.e[..., 1]), w & (np.minimum(p[..., 1] - shoulder[1], 0) > -0.09) & (cloth > 0.9))
        if tailored:
            seam(np.abs(arm.s - arm.all + 0.052), arm.r * np.arctan2(arm.e[..., 2], arm.e[..., 1]), w)
    if on_leg.max() > 0.05:
        w = (on_leg > 0.75) & (leg.r > 0.03) & (leg.r < 0.14)
        round_ = leg.r * np.arctan2(leg.e[..., 0], leg.e[..., 2])
        seam(leg.side(1, -0.12), leg.s, w)
        seam(leg.side(-1, -0.05), leg.s, w)
        if "sg1_" in name:                                # double knees
            seam(np.abs(np.abs(leg.s - leg.first) - 0.115), round_, w & (leg.e[..., 2] > 0))
    if coat:
        seam(np.abs(p[..., 2] - np.interp(p[..., 1], [-1, 0.5], [-0.05, -0.06])), p[..., 1], trunk > 0.5)
    # a line that only grazes a piece of the picture leaves crumbs: whatever is shorter than two centimetres goes
    from scipy.ndimage import label
    parts, _ = label(((far < 0.006) & on)[::2, ::2])
    many = np.bincount(parts.ravel())
    crumbs = np.repeat(np.repeat((many < 500)[parts] & (parts > 0), 2, 0), 2, 1)
    far = np.where(crumbs, 1.0, far).astype(np.float32)
    dot = 0.0006
    h = h * (1 - 0.5 * bell(far, 0.006)) - 0.0010 * bell(far, 0.0011 + dot / 2) + 0.0005 * bell(far - 0.004, 0.003) + 0.0006 * bell(far, 0.009) * np.sin(along * 2 * np.pi / 0.011 + 5 * value_noise(p * 40, seed + 9))
    row = bell(np.abs(far - 0.0042), 0.00055) * (np.mod(along / 0.0036, 1) < 0.68)
    h = h * strong * (cloth + 0.36 * stiff) + 0.0003 * row * cloth
    # the picture: less light in the hollows, washed out where it rubs, thread
    broad = blur(h, max(size // 110, 1))
    hollow = np.clip((broad - h) / 0.0030, 0, 1)
    top = np.clip((h - broad) / 0.0030, 0, 1)
    even_ = value_noise(p * 14, seed + 11) * 0.05 + value_noise(p * 45, seed + 12) * 0.03
    tone = 1 + cloth * (even_ - 0.34 * hollow + 0.13 * top - 0.42 * bell(far, 0.0013) + 0.10 * bell(far - 0.0025, 0.0016)) + 0.45 * row * cloth
    c = c * np.clip(tone, 0.2, 2)[..., None]
    if "doctor_face" in name:                             # the clip in the doctor's hair: horn, not light blue plastic
        clip = blur((box(0.24, 0, 0.47, 0.075) & ((c[..., 2] > c[..., 0] * 1.02))).astype(np.float32), 2)[..., None]
        horn = np.array([0.045, 0.021, 0.010], np.float32) * (1 + 0.8 * value_noise(p * 160, 7))[..., None]
        c = c * (1 - clip) + horn * clip
    b_ = bumps(p, h, on)
    b_ = b_[near[0], near[1]]
    o = n4[..., :3] * 2 - 1
    keep = 1 - 0.55 * plain * cloth                       # the bumps of a streaky picture are streaks
    o = np.dstack([o[..., 0] * keep, o[..., 1] * keep, np.maximum(o[..., 2], 0.2)])
    new = unit(np.dstack([o[..., 0] / o[..., 2] + b_[..., 0] / b_[..., 2], o[..., 1] / o[..., 2] + b_[..., 1] / b_[..., 2], np.ones((size, size), np.float32)]))
    write(name + "_c", np.dstack([screen(np.clip(c, 0, 1)), c4[..., 3]]))
    write(name + "_n", np.dstack([new * 0.5 + 0.5, n4[..., 3]]))
    print("%s: %.0f%% of the picture is worn, folds up to %.1f mm" % (name, on.mean() * 100, h[on].max() * 1000), flush=True)


def shape(g):
    """The clothes of one person follow their folds, so that an outline is not as smooth as a balloon (newhead.py). The light on them comes from the picture alone."""
    d, count = g.doc, 0
    prims = d["meshes"][0]["primitives"]
    for i, one in enumerate(prims):
        m = d["materials"][one["material"]].get("pbrMetallicRoughness", {}).get("baseColorTexture")
        name = d["images"][d["textures"][m["index"]]["source"]]["name"] if m else ""
        path = os.path.join(PLAIN, name + "_h.npy")
        if name not in CLOTHES or CLOTHES[name][1] not in hair.what(g, i).lower() or not os.path.exists(path):
            continue
        q = hair.part(g, i)
        more = "TEXCOORD_1" in one["attributes"]
        if more:
            q["t"] = np.c_[q["t"], g.read(one["attributes"]["TEXCOORD_1"]).astype(float)]
        for _ in range(4):
            long = np.linalg.norm(q["v"][q["f"][:, 0]] - q["v"][q["f"][:, 1]], axis=1)
            if len(q["f"]) > 9000 or np.median(long) < 0.012:
                break
            q = people.divide(q, people.smooth_normals([q])[0])
        n = people.smooth_normals([q])[0]
        a = np.load(path).astype(np.float32)
        at = np.clip((np.mod(q["t"][:, :2], 1) * a.shape[0]).astype(int), 0, a.shape[0] - 1)
        up = a[at[:, 1], at[:, 0]]
        up = (up[:, 0] - 0.0022) * up[:, 1]
        _, same = np.unique(np.round(q["v"] * 5000).astype(np.int64), axis=0, return_inverse=True)      # nothing opens at a seam of the picture
        same = same.ravel()
        up = (np.bincount(same, up) / np.bincount(same))[same]
        q["v"] = q["v"] + n * up[:, None]
        q["n"] = n
        extra = q["t"][:, 2:]
        q["t"] = q["t"][:, :2]
        prims[i] = put(g, q, one["material"])
        if more:
            prims[i]["attributes"]["TEXCOORD_1"] = g.add(extra.astype(np.float32), "VEC2", 34962)
        count += len(q["f"])
    return count


def write(name, a):
    Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, name + ".png"), compress_level=1)


def main(which=()):
    todo = [n for n in CLOTHES if n != "siler_walter_legs" and (not which or any(w in n for w in which))]
    if not which:                                          # Shifu's and Jacob's come later, from boy.py and jacob.py
        todo = [n for n in todo if any(os.path.exists(os.path.join(d, n + "_c.png")) for d in (PLAIN, OUT, os.path.join(HERE, "content/hd")))]
    with ProcessPoolExecutor(room.workers(3, 7.5)) as pool:                  # 4096 wide: seven gigabytes each
        list(pool.map(dress, todo))
    import kit                                             # boots, vests and straps lie on it
    sewn = [n for n in todo if n in kit.VESTS]
    for n in sewn:
        for end in ("_c", "_n"):
            shutil.copy2(os.path.join(OUT, n + end + ".png"), os.path.join(PLAIN, n + "_folded" + end + ".png"))
    if sewn:
        kit.main(sewn)


if __name__ == "__main__":
    main(sys.argv[1:])
