#!/usr/bin/env python3
"""The name on the badge of the doctor's coat: the original says Dr Porter, here she is Dr Fraiser.

    .venv/bin/python tools/badge.py             # then prototype/pack-pictures.sh
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFont, PngImagePlugin

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "Dr Fraiser"
PICTURE = "Doctor_Female.utx.sg_command_doctor_torso"
FONT = os.path.join(HERE, "assets/fonts/NotoSans-Medium.ttf")
BOX = (1144, 263, 1240, 287)                               # the black between the frame, on a picture of 2048
LEAN = 0.9                                                 # degrees; the badge sits a little askew
FINE = 8


def written(wide, high):
    """The name, 0 to 1, as large as the old one."""
    font = ImageFont.truetype(FONT, int(high * 0.70 * FINE))
    a = Image.new("L", (wide * FINE, high * FINE))
    d = ImageDraw.Draw(a)
    x0, y0, x1, y1 = d.textbbox((0, 0), NAME, font=font)
    d.text(((wide * FINE - x1 - x0) / 2, (high * FINE - y1 - y0) / 2), NAME, 255, font=font)
    a = a.rotate(-LEAN, Image.BICUBIC).resize((wide, high), Image.BOX)
    return np.asarray(a).astype(np.float32)[..., None] / 255


def main():
    for folder in ("hd", "people", "people/plain"):
        for kind in ("_c", "_n"):
            path = os.path.join(HERE, "content", folder, PICTURE + kind + ".png")
            if not os.path.exists(path):
                continue
            im = Image.open(path)
            im.load()
            a = np.asarray(im).copy()
            k = a.shape[0] / 2048
            x0, y0, x1, y1 = (int(round(q * k)) for q in BOX)
            part = a[y0:y1, x0:x1].astype(np.float32)
            if kind == "_c":
                light = part[..., :3].mean(-1)
                part[..., :3] = np.median(part[light < 40][:, :3], 0)      # the old letters go
                much = written(x1 - x0, y1 - y0)
                part[..., :3] = part[..., :3] * (1 - much) + 232 * much
            else:                                          # they were raised, too
                part[..., :3] = (128, 128, 255)
            a[y0:y1, x0:x1] = np.clip(part + 0.5, 0, 255).astype(np.uint8)
            info = PngImagePlugin.PngInfo()
            for key, value in getattr(im, "text", {}).items():
                info.add_text(key, value)
            Image.fromarray(a, im.mode).save(path + ".part", "PNG", compress_level=1, pnginfo=info)
            os.replace(path + ".part", path)
            print("badge:", folder, kind)


if __name__ == "__main__":
    main()
