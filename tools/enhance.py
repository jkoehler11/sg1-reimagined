#!/usr/bin/env python3
"""Larger pictures and bump maps for exported levels and characters: content/hd/NAME_c.png and NAME_n.png.

    .venv/bin/python tools/enhance.py content/DM-Subterranean/level.gltf content/characters/*.glb [--upscaler engine/upscaler]

The colour is enlarged four times by Real-ESRGAN (at most to 2048), with its own other side around it, so that a tiling picture still
tiles. Transparency is enlarged by itself. The bump map is the game's own where a material has one, with fine relief from the colour on it;
else all of it is made from the colour, which is a guess. Its blue is up and its green points down the picture, as the game has it. In its
alpha is how smooth the surface is. With --effects the pictures of smoke, dust and water are done as well, which need no bump map. With --again
what is still small in content/hd is enlarged once more, up to 1024. With --largest 4096 those of 1024 and more keep all of their size, and
are made again where they are smaller. With --single the graphics card gets one picture at a time, waits until it has room and looks at each
result, as larger.py does: that takes minutes where --processor takes hours. Pictures that are there already are kept. Needs numpy, Pillow and a graphics card with Vulkan.
"""
import argparse
import io
import json
import os
import shutil
import struct
import subprocess
import tempfile
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageFilter

import room

BORDER, LARGEST = 24, 2048
GRAIN = ["water_spray", "waterfall_flow", "carpet_green"]  # only drops or threads: the model made blotches and cracked earth of them, so they are enlarged plainly


def pictures(path):
    """({name: image}, {name of a colour: name of its bump map}, names used as colour)"""
    raw = open(path, "rb").read()
    if raw[:4] == b"glTF":
        size = struct.unpack_from("<I", raw, 12)[0]
        doc, blob = json.loads(raw[20:20 + size]), raw[28 + size:]
    else:
        doc, blob = json.loads(raw), b""
    images = []
    for i in doc.get("images", ()):
        if "uri" in i:
            images.append(Image.open(os.path.join(os.path.dirname(path), i["uri"])))
        else:
            v = doc["bufferViews"][i["bufferView"]]
            images.append(Image.open(io.BytesIO(blob[v["byteOffset"]:v["byteOffset"] + v["byteLength"]])))
    names = [i["name"] for i in doc.get("images", ())]
    source = [t["source"] for t in doc.get("textures", ())]
    pairs, colours = {}, set()
    for m in doc.get("materials", []):                      # a plain shape has none
        base = m["pbrMetallicRoughness"].get("baseColorTexture")
        if base:
            colours.add(names[source[base["index"]]])
            if "normalTexture" in m:
                pairs[names[source[base["index"]]]] = names[source[m["normalTexture"]["index"]]]
    more = os.path.join(os.path.dirname(path), "more.json")
    if raw[:4] != b"glTF" and os.path.exists(more):
        colours.update(layer["picture"] for t in json.load(open(more))["terrain"] for layer in t["layers"])
    return dict(zip(names, images)), pairs, colours


def blur(a, r):
    """A box blur of a picture that tiles."""
    for axis in (0, 1):
        n = min(r, a.shape[axis] // 2 - 1)
        if n < 1:
            continue
        wide = np.concatenate([a.take(range(-n - 1, 0), axis), a, a.take(range(n), axis)], axis)
        total = wide.cumsum(axis)
        size = a.shape[axis]
        a = (total.take(range(2 * n + 1, 2 * n + 1 + size), axis) - total.take(range(size), axis)) / (2 * n + 1)
    return a


def slopes(grey):
    """The relief of a picture taken as its height, coarse and fine, as x and y slopes."""
    x = y = 0
    for r, strength in ((0, 0.9), (2, 1.6), (6, 2.6), (16, 3.0)):
        a = blur(blur(grey, r), r) if r else grey
        x = x + (np.roll(a, 1, 1) - np.roll(a, -1, 1)) * strength
        y = y + (np.roll(a, 1, 0) - np.roll(a, -1, 0)) * strength
    return x, y


def bump_map(colour, own):
    grey = np.asarray(colour.convert("L"), np.float32) / 255
    flat = grey - blur(blur(grey, 40), 40)                 # what is dark over a large part is paint, not depth
    x, y = slopes(flat)
    if own and abs(np.median(np.asarray(own.convert("RGB"))[:, :, :2]) - 128) > 40:      # the doctor's face has a white picture there, not a relief
        own = None
    if own:
        n = np.asarray(own.convert("RGB").resize(colour.size, Image.BICUBIC), np.float32) / 127.5 - 1
        up = np.maximum(n[:, :, 2], 0.2)
        x, y = x * 0.35 + n[:, :, 0] / up, y * 0.35 + n[:, :, 1] / up
    else:
        x, y = x * 1.6, y * 1.6
    length = np.sqrt(x * x + y * y + 1)
    smooth = np.clip(0.25 + 0.55 * (blur(grey, 2) - 0.25) + 0.8 * flat, 0.05, 0.85)
    out = np.stack([x / length, y / length, 1 / length], 2) * 127.5 + 127.5
    return Image.fromarray(np.dstack([out, smooth * 255]).clip(0, 255).astype(np.uint8), "RGBA")


def tiled(image):
    """The picture with its other side around it."""
    a = np.asarray(image)
    b = [min(BORDER, s) for s in a.shape[:2]]
    return Image.fromarray(np.pad(a, [(b[0], b[0]), (b[1], b[1]), (0, 0)], "wrap")), b


def effects(path):
    """The pictures of a map's smoke, dust and water, without those of fire: the game draws real fire there."""
    more = os.path.join(os.path.dirname(path), "more.json")
    if not os.path.exists(more):
        return set()
    return {n for n in json.load(open(more)).get("effects", {}).values() if n and "gen_fire_" not in n.lower()}


def finish(name, old, path, border, own, out, largest=LARGEST, bumpy=True):
    by, bx = border
    wide = Image.open(path).convert("RGB")
    colour = wide.crop((bx * 4, by * 4, wide.width - bx * 4, wide.height - by * 4))
    share = min(1, largest / max(colour.size))
    size = tuple(max(4, round(s * share)) for s in colour.size)
    colour = colour.resize(size, Image.LANCZOS)
    bumps = bump_map(colour, own) if bumpy else None
    if old.mode == "RGBA" and old.getextrema()[3][0] < 250:
        colour.putalpha(old.getchannel("A").resize(size, Image.BICUBIC))
    for im, end in ((colour, "_c.png"), (bumps, "_n.png")):   # whole or not at all: the game may be reading
        if im is None:
            continue
        im.save(os.path.join(out, name + end + ".part"), "PNG")
        os.replace(os.path.join(out, name + end + ".part"), os.path.join(out, name + end))



def by_processor(upscaler, threads):
    """The same model without the graphics card (pip install ncnn): slow, but it cannot hang the driver."""
    import ncnn
    import larger
    net = ncnn.Net()
    net.opt.use_vulkan_compute = False
    net.opt.num_threads = threads
    model = os.path.join(upscaler, "models", "realesrgan-x4plus")
    if net.load_param(model + ".param") or net.load_model(model + ".bin"):
        raise SystemExit("no model at " + model)

    def enlarge(image, tile=160, edge=10):
        a = np.asarray(image.convert("RGB"), np.float32) / 255
        h, w = a.shape[:2]
        out = np.zeros((h * 4, w * 4, 3), np.uint8)
        a = np.pad(a, ((edge, edge), (edge, edge), (0, 0)), "edge")
        for y in range(0, h, tile):
            for x in range(0, w, tile):
                part = a[y:min(y + tile, h) + 2 * edge, x:min(x + tile, w) + 2 * edge]
                e = net.create_extractor()
                part = np.ascontiguousarray(part.transpose(2, 0, 1))      # ncnn reads it from here, so it has to stay until the end
                e.input("data", ncnn.Mat(part))
                wrong, made = e.extract("output")
                made = np.array(made)
                if wrong or not np.isfinite(made).all():
                    raise SystemExit("the model failed")
                made = made.transpose(1, 2, 0)[edge * 4:-edge * 4, edge * 4:-edge * 4]
                out[y * 4:y * 4 + made.shape[0], x * 4:x * 4 + made.shape[1]] = (made.clip(0, 1) * 255 + 0.5).astype(np.uint8)
        out = Image.fromarray(out)
        off = np.abs(np.asarray(out.resize((w, h), Image.BOX)).astype(np.float32) - np.asarray(image.convert("RGB"))).mean()
        rough = np.abs(np.asarray(out.resize((8, 8), Image.BOX)).astype(np.float32) - np.asarray(image.convert("RGB").resize((8, 8), Image.BOX))).mean()
        if rough > 40:
            raise SystemExit("the result does not look like the picture: %.1f off" % rough)
        if off > 14:                                       # it makes things up where there is only grain, black cracks in a carpet for one
            print("enlarged plainly, the model was %.1f off" % off)
            out = larger.plainly(image)
        return out
    return enlarge


def by_card(upscaler, work):
    """One picture at a time on the graphics card. larger.py knows when it has room and whether the result is one."""
    import larger
    upscaler, slow = os.path.abspath(upscaler), []

    def enlarge(image):
        try:
            return larger.enlarged(image, upscaler, work)   # with a border of its own, which is off again
        except SystemExit:                                  # the card had no room for it
            try:
                slow or slow.append(by_processor(upscaler, 6))
            except ImportError:                             # the players' download has no ncnn
                print("  enlarged plainly, the card gave no picture", flush=True)
                return larger.plainly(image)
            return slow[0](image)
    return enlarge


def whole_picture(path):
    try:
        with Image.open(path) as im:
            im.load()
        return True
    except (OSError, SyntaxError):
        return False


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("files", nargs="+")
    ap.add_argument("--upscaler", default="engine/upscaler")
    ap.add_argument("--out", default="content/hd")
    ap.add_argument("--plain", action="store_true", help="enlarge without the graphics card, less sharp; plain.txt says which, and the next run without this redoes them")
    ap.add_argument("--processor", type=int, metavar="THREADS", help="the full enlargement without the graphics card, about four minutes for 1024 x 1024; 8 threads are as fast as 16")
    ap.add_argument("--single", action="store_true", help="on the graphics card, one after another, each looked at; what it does badly the processor does")
    ap.add_argument("--effects", action="store_true", help="only the pictures of smoke, dust and water")
    ap.add_argument("--again", metavar="HD", help="enlarge once more what is under 1024 in this folder, content/hd for one")
    ap.add_argument("--largest", type=int, default=LARGEST, help="the widest a picture may become; what could be larger than it is now is made again")
    ap.add_argument("--only", help="names, or parts of them, with commas between")
    ap.add_argument("--but", help="names, or parts of them, to leave out")
    args = ap.parse_args()
    images, pairs, colours = {}, {}, set()
    for path in args.files:
        for whole, part in zip((images, pairs, colours), pictures(path)):
            whole.update(part)
    bumpy, largest = True, args.largest
    if args.effects:
        colours, bumpy = {n for path in args.files for n in effects(path) if n in images}, False
    if args.again:
        largest = 1024
        for n in sorted(colours):
            file = os.path.join(args.again, n + "_c.png")
            if not os.path.exists(file) or max(Image.open(file).size) >= largest:
                colours.discard(n)
                continue
            own = images.get(pairs.get(n))                   # the game's bump map stays the one that counts
            images[n], images["own " + n] = Image.open(file), own
            pairs[n] = "own " + n
    parts = lambda t: [k.strip().lower() for k in t.split(",") if k.strip()]
    if args.only:
        colours = {n for n in colours if any(k in n.lower() for k in parts(args.only))}
    if args.but:
        colours = {n for n in colours if not any(k in n.lower() for k in parts(args.but))}
    os.makedirs(args.out, exist_ok=True)
    note = os.path.join(args.out, "plain.txt")
    plain = set(open(note).read().split("\n")) - {""} if os.path.exists(note) else set()
    todo = [n for n in sorted(colours) if not os.path.exists(os.path.join(args.out, n + ("_n.png" if bumpy else "_c.png"))) or n in plain and not args.plain]
    if largest > LARGEST and not args.again:
        def grows(n):
            file = os.path.join(args.out, n + "_c.png")
            return min(max(images[n].size) * 4, largest) > (max(Image.open(file).size) if os.path.exists(file) else LARGEST)
        todo = [n for n in sorted(colours) if grows(n)]
    with tempfile.TemporaryDirectory() as work:
        small, large = os.path.join(work, "in"), os.path.join(work, "out")
        os.mkdir(small)
        os.mkdir(large)
        borders = {}
        for n in todo:
            wide, borders[n] = tiled(images[n].convert("RGB"))
            wide.save(os.path.join(small, n + ".png"))
            if any(k in n.lower() for k in GRAIN):
                wide.resize((wide.width * 4, wide.height * 4), Image.LANCZOS).filter(ImageFilter.UnsharpMask(3, 60, 0)).save(os.path.join(large, n + ".png"), compress_level=1)
        if args.processor or args.single:
            enlarge = by_card(args.upscaler, work) if args.single else by_processor(args.upscaler, args.processor)
            same = {}
            for n in todo:                                 # some people share their clothes
                same.setdefault(open(os.path.join(small, n + ".png"), "rb").read(), []).append(n)
            same = {n: g for g in same.values() for n in g}
            pool, under_way = ProcessPoolExecutor(room.workers(4, 1)), []     # the bump maps and the saving take longer than the card does

            def one_done():
                k, n, f = under_way.pop(0)
                f.result()
                os.remove(os.path.join(large, n + ".png"))
                plain.discard(n)                           # after each, so that it can be stopped and goes on from there
                open(note, "w").write("\n".join(sorted(plain)))
                print("%d of %d: %s" % (k + 1, len(todo), n), flush=True)

            def several(k):
                """The next eight that are still to be done, with one start of the enlarger."""
                import larger
                some = []
                for n in todo[k:]:
                    if not os.path.exists(os.path.join(large, n + ".png")) and n not in {t for m in some for t in same[m]}:
                        some.append(n)
                    if len(some) == 8:
                        break
                made = larger.enlarged_many([Image.open(os.path.join(small, n + ".png")).convert("RGB") for n in some], os.path.abspath(args.upscaler), work)
                for n, im in zip(some, made):
                    if im:
                        im.save(os.path.join(large, n + ".png"), compress_level=1)
                        for twin in same[n]:
                            if twin != n:
                                os.link(os.path.join(large, n + ".png"), os.path.join(large, twin + ".png"))
                return set(some)

            tried = set()
            for k, n in enumerate(todo):
                if args.single and n not in tried and not os.path.exists(os.path.join(large, n + ".png")):
                    tried |= several(k)
                if not os.path.exists(os.path.join(large, n + ".png")):
                    with Image.open(os.path.join(small, n + ".png")) as im:
                        enlarge(im).save(os.path.join(large, n + ".png"), compress_level=1)
                    for twin in same[n]:
                        if twin != n:
                            os.link(os.path.join(large, n + ".png"), os.path.join(large, twin + ".png"))
                under_way.append((k, n, pool.submit(finish, n, images[n], os.path.join(large, n + ".png"), borders[n], images.get(pairs.get(n)), args.out, largest, bumpy)))
                if len(under_way) > 5:
                    one_done()
            while under_way:
                one_done()
            pool.shutdown()
            return
        if args.plain:
            for n in todo:
                with Image.open(os.path.join(small, n + ".png")) as im:
                    im.resize((im.width * 4, im.height * 4), Image.LANCZOS).filter(ImageFilter.UnsharpMask(3, 90, 2)).save(os.path.join(large, n + ".png"), compress_level=1)
        # A few at a time: once the graphics card stopped answering, and the program waited for ever.
        for k in range(0, 0 if args.plain else len(todo), 8):
            left = [n for n in todo[k:k + 8] if not os.path.exists(os.path.join(large, n + ".png"))]
            if not left:
                continue
            for attempt in range(3):
                some = os.path.join(work, "some")
                shutil.rmtree(some, ignore_errors=True)
                os.mkdir(some)
                for n in left:
                    os.link(os.path.join(small, n + ".png"), os.path.join(some, n + ".png"))
                tool = os.path.abspath(os.path.join(args.upscaler, "realesrgan-ncnn-vulkan"))
                run = subprocess.Popen([tool, "-i", some, "-o", large, "-n", "realesrgan-x4plus", "-t", "256", "-f", "png"],
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, cwd=args.upscaler)
                try:
                    run.wait(120)
                except subprocess.TimeoutExpired:
                    run.kill()
                    raise SystemExit("the upscaler stopped answering at %s; look at the kernel log before trying again, or use --plain" % left[0])
                left = [n for n in left if not whole_picture(os.path.join(large, n + ".png"))]
                if not left:
                    break
            else:
                raise SystemExit("not enlarged: " + ", ".join(left))
        with ProcessPoolExecutor(room.workers(3, 1)) as pool:
            for f in [pool.submit(finish, n, images[n], os.path.join(large, n + ".png"), borders[n], images.get(pairs.get(n)), args.out, largest, bumpy) for n in todo]:
                f.result()
    plain = plain | set(todo) if args.plain else plain - set(todo)
    open(note, "w").write("\n".join(sorted(plain)))
    print("%d pictures made, %d there already, %d with a bump map of the game" % (len(todo), len(colours) - len(todo), sum(n in pairs for n in colours)))


if __name__ == "__main__":
    main()
