#!/usr/bin/env python3
"""Pictures of content/hd made 4096 on their longer side, from what they are now: for a map or a person that is seen close.

    .venv/bin/python tools/larger.py content/M20D/level.gltf content/characters/prime.glb [--only NAMES] [--but NAMES] [--out DIR]

Each goes through Real-ESRGAN once more, with its other side around it, so that it still tiles. Its broad colour stays as it was. The bump map is the old one, enlarged,
with the fine relief of the new colour on it, and how smooth a place is goes with it. Hulls of ships get the grain of scanned metal (content/free/raw4), because nothing is laid
over them in the game. What is 4096 already is kept. Run enhance.py first, and prototype/pack-pictures.sh after it. Needs a graphics card with Vulkan.
"""
import argparse
import glob
import json
import os
import subprocess
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image, ImageFilter

import room
from enhance import blur, pictures, whole_picture

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SIDE, BORDER = 4096, 32
SHIPS = ("mothership", "deathglider", "alkesh")
CARD = threading.Semaphore(int(os.environ.get("CARD_AT_ONCE", 1)))


def enlarged(image, upscaler, work):
    """Four times the size; whole pictures only, for the card once stopped in the middle of one."""
    a = np.asarray(image)
    small, large = os.path.join(work, "in.png"), os.path.join(work, "out.png")
    Image.fromarray(np.pad(a, [(BORDER, BORDER), (BORDER, BORDER), (0, 0)], "wrap")).save(small, compress_level=1)
    before = None
    for attempt in range(12):
        if attempt:
            time.sleep(5)
        if os.path.exists(large):
            os.remove(large)
        with CARD:
            card_room()
            subprocess.run([os.path.join(upscaler, "realesrgan-ncnn-vulkan"), "-i", small, "-o", large, "-n", "realesrgan-x4plus", "-t", "256", "-f", "png"],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd=upscaler, timeout=240)
        if os.path.exists(large) and whole_picture(large):
            b = Image.open(large).convert("RGB")
            b = b.crop((BORDER * 4, BORDER * 4, b.width - BORDER * 4, b.height - BORDER * 4))
            if alike(a, b):
                return b
            if before is not None and np.array_equal(before, np.asarray(b)) and before.std() > 1:      # the same again and not empty: that is what the model makes of it, not a lack of memory
                return usable(image, b)
            before = np.asarray(b)
    raise SystemExit("not enlarged")


def plainly(image):
    """Four times the size without the model."""
    return image.convert("RGB").resize((image.width * 4, image.height * 4), Image.LANCZOS).filter(ImageFilter.UnsharpMask(3, 60, 0))


def usable(image, made):
    """What the model made, or the picture enlarged plainly: it makes things up where there is only grain, black cracks in a carpet for one."""
    a = np.asarray(image.convert("RGB"), np.float32)
    off = np.abs(np.asarray(made.resize(image.size, Image.BOX), np.float32) - a).mean()
    if off > 14:
        print("  enlarged plainly, the model was %.1f off" % off, flush=True)
        return plainly(image)
    return made


def enlarged_many(images, upscaler, work):
    """As enlarged(), for several pictures with one start of the program, which alone takes some seconds. Still one after another on the card (-j 1:1:1).
    None where the result is no good: enlarged() tries that one again."""
    card_room()
    with tempfile.TemporaryDirectory(dir=work) as d:
        small, large = os.path.join(d, "in"), os.path.join(d, "out")
        os.mkdir(small)
        os.mkdir(large)
        whole = [np.asarray(i) for i in images]
        for k, a in enumerate(whole):
            Image.fromarray(np.pad(a, [(BORDER, BORDER), (BORDER, BORDER), (0, 0)], "wrap")).save(os.path.join(small, "%d.png" % k), compress_level=1)
        subprocess.run([os.path.join(upscaler, "realesrgan-ncnn-vulkan"), "-i", small, "-o", large, "-n", "realesrgan-x4plus", "-t", "256", "-f", "png", "-j", "1:1:1"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd=upscaler, timeout=60 + 60 * len(images))
        out = []
        for k, a in enumerate(whole):
            path, b = os.path.join(large, "%d.png" % k), None
            if os.path.exists(path) and whole_picture(path):
                b = Image.open(path).convert("RGB")
                b = b.crop((BORDER * 4, BORDER * 4, b.width - BORDER * 4, b.height - BORDER * 4))
            out.append(b if b is not None and alike(a, b) else None)
        return out


def card_room(least=1800):
    """Waits, ten minutes at most, until the graphics card has this many MB to spare; a Radeon says so in a file."""
    for t in range(200):
        left = [int(open(f.replace("used", "total")).read()) - int(open(f).read()) for f in glob.glob("/sys/class/drm/card*/device/mem_info_vram_used")]
        if not left or max(left) >> 20 >= least:
            return
        time.sleep(3)


def alike(a, b):
    """With too little memory on the card the enlarger returns an empty picture and no error. Only broad shapes count: it does smooth away grain."""
    a, b = (np.asarray(i.resize((64, 64), Image.BOX), np.float32) for i in (Image.fromarray(a), b))
    off, most = np.abs(a - b).mean(), 2 + 0.35 * np.abs(a - a.mean((0, 1))).mean() + 0.08 * a.mean()
    if off >= most:
        print("  not usable: %.1f off, %.1f allowed" % (off, most), flush=True)
    return off < most


def numbers(image):
    return np.asarray(image, np.float32) / 255


def sized(a, size, how=Image.BICUBIC):
    """Each channel by itself: an alpha of 0 must not take the colour with it."""
    return np.dstack([np.asarray(Image.fromarray(a[..., i]).resize(size, how)) for i in range(a.shape[2])])


def metal(shape, side=1400):
    """Scratches and spots of scanned metal, about 0, without its broad colour."""
    g = numbers(Image.open(os.path.join(HERE, "content/free/raw4/green_metal_rust/diff.jpg")).convert("L").resize((side, side), Image.LANCZOS))
    g = np.tile(g, (-(-shape[0] // side), -(-shape[1] // side)))[:shape[0], :shape[1]]
    g = g - blur(blur(g, 24), 24)
    return np.clip(g / (g.std() + 1e-6), -3, 3)


def spread(path):
    """How often each picture fits on a metre of the level, where it is drawn widest (a tenth of its surface is drawn wider still), and how many square metres show it."""
    g = json.load(open(path))
    blobs = [open(os.path.join(os.path.dirname(path), b["uri"]), "rb").read() for b in g["buffers"]]

    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t = np.dtype({5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]])
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        step = v.get("byteStride") or k * t.itemsize
        flat = np.frombuffer(blobs[v["buffer"]], t, offset=v.get("byteOffset", 0) + a.get("byteOffset", 0), count=(a["count"] - 1) * step // t.itemsize + k)
        return np.lib.stride_tricks.as_strided(flat, (a["count"], k), (step, t.itemsize))

    def turn(n):
        if "matrix" in n:
            return np.array(n["matrix"]).reshape(4, 4).T[:3, :3]
        x, y, z, w = n.get("rotation", [0, 0, 0, 1])
        r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
             [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
        return np.array(r) * np.array(n.get("scale", [1, 1, 1]))

    found = {}
    todo = [(i, np.eye(3)) for i in g["scenes"][0]["nodes"]]
    while todo:
        i, t = todo.pop()
        n = g["nodes"][i]
        t = t @ turn(n)
        todo += [(c, t) for c in n.get("children", [])]
        for p in g["meshes"][n["mesh"]]["primitives"] if "mesh" in n else []:
            m = g["materials"][p["material"]].get("pbrMetallicRoughness", {}) if "material" in p else {}
            if "baseColorTexture" not in m or "TEXCOORD_0" not in p["attributes"]:
                continue
            name = g["images"][g["textures"][m["baseColorTexture"]["index"]]["source"]].get("name", "")
            v, uv = read(p["attributes"]["POSITION"]) @ t.T, read(p["attributes"]["TEXCOORD_0"])
            f = (read(p["indices"]).reshape(-1) if "indices" in p else np.arange(len(v))).astype(int).reshape(-1, 3)
            area = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
            a, b = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
            on = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0])
            ok = (area > 1e-7) & (on > 1e-9)
            found.setdefault(name, []).append((area[ok], np.sqrt(on[ok] / area[ok])))
    out = {}
    for name, l in found.items():
        area, often = (np.concatenate(x) for x in zip(*l))
        if len(area):
            o = np.argsort(often)
            out[name] = often[o][np.searchsorted(np.cumsum(area[o]) / area.sum(), 0.1)], area.sum() / 2
    return out


def make(name, folder, out, upscaler, work, side, relief):
    old = Image.open(os.path.join(folder, name + "_c.png"))
    alpha = old.getchannel("A") if old.mode == "RGBA" else None
    rgb = old.convert("RGB")
    share = side / max(rgb.size)
    size = tuple(int(round(s * share)) for s in rgb.size)
    start = rgb
    while max(start.size) * 4 < side:                      # the very small ones go twice
        start = enlarged(start, upscaler, work)
    new = numbers(enlarged(start, upscaler, work).resize(size, Image.LANCZOS))
    was = numbers(rgb)
    off = was - numbers(Image.fromarray((new.clip(0, 1) * 255 + 0.5).astype(np.uint8)).resize(rgb.size, Image.BOX))
    new = new + sized(off, size)                           # all of it, or fine grain would be lost
    if any(k in name.lower() for k in SHIPS):
        light = new.mean(2, keepdims=True)
        new = new * (1 + 0.13 * metal(new.shape[:2])[..., None] * np.clip(1.4 - 2.2 * light, 0, 1))      # lit windows stay clean
    new = new.clip(0, 1)
    colour = Image.fromarray((new * 255 + 0.5).astype(np.uint8))
    n = os.path.join(folder, name + "_n.png")
    if os.path.exists(n):
        less = max(1, side // max(relief, max(Image.open(n).size)))
        its = (size[0] // less, size[1] // less)
        b = sized(numbers(Image.open(n).convert("RGBA")), its)
        up = b[..., :3] * 2 - 1
        grey = np.asarray(Image.fromarray(new.mean(2)).resize(its, Image.BOX))
        fine = grey - blur(blur(grey, 7), 7)
        x = (np.roll(fine, 1, 1) - np.roll(fine, -1, 1)) * 2.4
        y = (np.roll(fine, 1, 0) - np.roll(fine, -1, 0)) * 2.4
        z = np.maximum(up[..., 2], 0.2)
        x, y = up[..., 0] / z + x, up[..., 1] / z + y
        long_ = np.sqrt(x * x + y * y + 1)
        bumps = np.dstack([x / long_ * 0.5 + 0.5, y / long_ * 0.5 + 0.5, 0.5 / long_ + 0.5, b[..., 3] + 0.5 * fine]).clip(0, 1)
        write(Image.fromarray((bumps * 255 + 0.5).astype(np.uint8), "RGBA"), os.path.join(out, name + "_n.png"))
    if alpha:
        colour.putalpha(alpha.resize(size, Image.BICUBIC))
    write(colour, os.path.join(out, name + "_c.png"))      # last: it says that this one is done
    return rgb.size, size


def write(im, path):
    im.save(path + ".part", "PNG", compress_level=4)
    os.replace(path + ".part", path)                       # the game may be reading


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("files", nargs="+")
    ap.add_argument("--hd", default=os.path.join(HERE, "content", "hd"))
    ap.add_argument("--out")
    ap.add_argument("--upscaler", default=os.path.join(HERE, "engine", "upscaler"))
    ap.add_argument("--only", default="", help="parts of names, with commas between")
    ap.add_argument("--but", default="")
    ap.add_argument("--see", type=float, default=0, help="points on a metre that a screen can show close up (2400 at 2560x1440): what is drawn finer than that stays smaller")
    ap.add_argument("--relief", type=int, default=SIDE, help="longer side of the bump maps, unless they are larger already")
    ap.add_argument("--at-once", type=int, default=3, help="pictures in work: while the card enlarges one, the processor finishes the others (2 to 3 GB each)")
    ap.add_argument("--list", action="store_true", help="only say what would be made")
    args = ap.parse_args()
    out = args.out or args.hd
    os.makedirs(out, exist_ok=True)
    names = sorted(set().union(*[pictures(f)[2] for f in args.files]))
    has = lambda n, t: any(k and k in n.lower() for k in t.lower().split(","))
    names = [n for n in names if (not args.only or has(n, args.only)) and not has(n, args.but) and os.path.exists(os.path.join(args.hd, n + "_c.png"))]
    sides = dict.fromkeys(names, SIDE)
    if args.see:
        wide = {}
        for f in args.files:
            for n, (often, _) in spread(f).items():
                wide[n] = min(often, wide.get(n, often))
        for n in names:
            sides[n] = SIDE if n not in wide else min(SIDE, 2 ** int(np.ceil(np.log2(max(args.see / wide[n], 1)))))
    size = lambda d, n: max(Image.open(os.path.join(d, n + "_c.png")).size) if os.path.exists(os.path.join(d, n + "_c.png")) else 0
    names = [n for n in names if size(args.hd, n) < sides[n] and size(out, n) < sides[n]]
    if args.list:
        print("\n".join("%5d to %d  %s" % (size(args.hd, n), sides[n], n) for n in names))
        return
    starting = threading.Lock()

    def one(i, n):
        with starting:
            while os.path.exists("/proc/meminfo") and int(next(l for l in open("/proc/meminfo") if "MemAvailable" in l).split()[1]) < 6500000:      # a test of the game may be running
                time.sleep(3)
        with tempfile.TemporaryDirectory() as work:                                                        # one for each: they all write in.png
            try:
                print("%d of %d: %s %s to %s" % (i + 1, len(names), n, *make(n, args.hd, out, os.path.abspath(args.upscaler), work, sides[n], args.relief)), flush=True)
            except SystemExit:
                print("%d of %d: %s stays as it is, the model cannot do it" % (i + 1, len(names), n), flush=True)

    with ThreadPoolExecutor(room.workers(args.at_once, 3)) as pool:
        for job in [pool.submit(one, i, n) for i, n in enumerate(names)]:
            job.result()


if __name__ == "__main__":
    main()
