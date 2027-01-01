#!/usr/bin/env python3
"""The plain safety signs of the base, lettered anew: content/hd/NAME_c.png and NAME_n.png.

    .venv/bin/python tools/signs.py [--out content/hd]

Enlarging makes mush of words that are eight pixels high. These are ordinary safety labels in lettering of their own; only where each label lies
on the picture is given, because the walls take their piece from there. Screens and printed papers are not drawn here: they are enlarged.
"""
import argparse
import glob
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

import enhance

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(HERE, "assets/fonts/NimbusSansNarrow-Bold.otf")
BIG = 2                                                    # drawn larger and made smaller, for clean edges


def font(size):
    return ImageFont.truetype(FONT, size)


def words(d, box, text, colour, share=0.62):
    """The words in the middle of a box, as large as they fit."""
    x0, y0, x1, y1 = box
    size = int((y1 - y0) * share * 1.4)
    while True:
        f = font(size)
        a = d.textbbox((0, 0), text, font=f)
        if a[2] - a[0] <= (x1 - x0) and a[3] - a[1] <= (y1 - y0) * share or size < 12:
            break
        size -= 4
    d.text(((x0 + x1 - a[0] - a[2]) / 2, (y0 + y1 - a[1] - a[3]) / 2), text, font=f, fill=colour)


def stripes(d, box, one, two, wide):
    x0, y0, x1, y1 = box
    d.rectangle(box, fill=one)
    tall = y1 - y0
    for x in range(int(x0 - tall), int(x1 + tall), wide * 2):
        d.polygon([(x, y1), (x + wide, y1), (x + wide + tall, y0), (x + tall, y0)], fill=two)


def used(image, seed, strong=0.05):
    """Paint is never quite even, and it has been wiped and scratched."""
    r = np.random.default_rng(seed)
    a = np.asarray(image.convert("RGB"), np.float32) / 255
    h, w = a.shape[:2]
    for size, share in ((6, 0.5), (24, 0.3), (160, 0.35)):
        n = Image.fromarray((r.random((size, max(size * w // h, 4))) * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC)
        a *= 1 + (np.asarray(n, np.float32)[:, :, None] / 255 - 0.5) * strong * 2 * share
    a += (r.random((h, w, 1)) - 0.5) * 0.012
    return Image.fromarray((a.clip(0, 1) * 255).astype(np.uint8))


def labels(old):
    s = 1024 * BIG
    u = s / 128
    # below the labels the picture is the painted wall itself: that stays the game's
    o = old.convert("RGB").resize((s, s), Image.BICUBIC).filter(ImageFilter.GaussianBlur(u * 0.6))
    d = ImageDraw.Draw(o)
    for (y0, y1), text, ground, ink, edge in (((0, 26.5), "HAZARD", (226, 200, 24), (18, 18, 18), "stripes"), ((26.5, 52.5), "HIGH PRESSURE", (24, 44, 104), (238, 240, 242), "line"),
                                             ((52.5, 79), "HIGH OCTANE", (30, 104, 44), (238, 240, 238), "line"), ((79, 105.5), "TOXIC GAS", (186, 24, 22), (244, 242, 240), "line")):
        box = (0, y0 * u, s, y1 * u)
        d.rectangle(box, fill=ground)
        if edge == "stripes":
            side = Image.new("RGB", (int(18 * u), int((y1 - y0) * u)))
            stripes(ImageDraw.Draw(side), (0, 0, side.width, side.height), ground, ink, int(4 * u))
            o.paste(side, (0, int(y0 * u)))
            o.paste(side, (s - side.width, int(y0 * u)))
        else:
            m = 1.6 * u
            d.rounded_rectangle((m, y0 * u + m, s - m, y1 * u - m), radius=2.2 * u, outline=ink, width=int(0.7 * u))
        words(d, (22 * u, y0 * u, 106 * u, y1 * u), text, ink, 0.44)
    return used(o.resize((1024, 1024), Image.LANCZOS), 5)


def way_out(old):
    w, h = 1024 * BIG, 512 * BIG
    u = w / 64
    o = old.convert("RGB").resize((w, h), Image.BICUBIC).filter(ImageFilter.GaussianBlur(u * 2.5))      # its glow stays, without the letters
    d = ImageDraw.Draw(o)
    d.rounded_rectangle((8 * u, 4.5 * u, 57 * u, 27 * u), radius=1.6 * u, fill=(246, 246, 238))
    d.rounded_rectangle((9 * u, 5.5 * u, 56 * u, 26 * u), radius=1.1 * u, outline=(14, 104, 40), width=int(0.5 * u))
    words(d, (12 * u, 5 * u, 53 * u, 26.5 * u), "EXIT", (14, 104, 40), 0.72)
    out = used(o.resize((1024, 512), Image.LANCZOS), 7, 0.02)
    out.putalpha(old.getchannel("A").resize(out.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(14)))
    return out


SIGNS = {"M17_18coreTex.utx.M05_labels": labels, "M17_18coreTex.utx.M05_sign_exit": way_out}


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--out", default=os.path.join(HERE, "content", "hd"))
    args = ap.parse_args()
    for name, draw in SIGNS.items():
        found = sorted(glob.glob(os.path.join(HERE, "content", "*", "textures", name + ".png")))
        if not found:
            print("not in any map here: " + name)
            continue
        colour = draw(Image.open(found[0]))
        for im, end in ((colour, "_c.png"), (enhance.bump_map(colour, None), "_n.png")):
            im.save(os.path.join(args.out, name + end + ".part"), "PNG")
            os.replace(os.path.join(args.out, name + end + ".part"), os.path.join(args.out, name + end))
        print(name, colour.size)


if __name__ == "__main__":
    main()
