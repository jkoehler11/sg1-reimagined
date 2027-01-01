#!/usr/bin/env python3
"""Pictures of the walls rebuilt 4096 wide: the original says where stone, moss, joints and rivets are, the scans of content/free/raw4 what they are made of.

    .venv/bin/python tools/finer.py NAME[,NAME...] --large DIR --out DIR

Run it once, on a picture of content/hd that is still 1024 wide. In the first DIR, the part of the name after the last dot (.png) is that picture enlarged four times by
Real-ESRGAN. Made for M02_rockwall_02; metal and carved stone came out no better. Broad colour stays as it was, so a wall looks the same from afar.
"""
import argparse, os, sys
import numpy as np
from PIL import Image
from scipy import fft
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SCANS = ROOT + "/content/free/raw4/"
# part of the name: scan, how many pixels of the picture it covers once, strength of its colour, of its relief, worn edges
KINDS = {"rockwall": ("rock_boulder_dry", 2048, .55, .8, 0.0), "corridor_frame": ("rock_boulder_dry", 1024, .4, .5, .5), "drill": ("green_metal_rust", 2048, .4, .3, .6)}

def soft(a, r):
    fy, fx = fft.fftfreq(a.shape[0])[:, None].astype(np.float32), fft.rfftfreq(a.shape[1])[None].astype(np.float32)
    f = fft.rfft2(a.astype(np.float32), workers=8)
    f *= np.exp(-2 * (np.pi * r) ** 2 * fy ** 2).astype(np.float32); f *= np.exp(-2 * (np.pi * r) ** 2 * fx ** 2).astype(np.float32)
    return fft.irfft2(f, a.shape, workers=8, overwrite_x=True)

def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def scan(name, part, side, shape):
    a = np.asarray(Image.open(SCANS + name + "/" + part + ".jpg").convert("RGB").resize((side, side), Image.LANCZOS), np.float32) / 255
    return np.tile(a, (-(-shape[0] // side), -(-shape[1] // side), 1))[:shape[0], :shape[1]]

def make(name, large, out):
    kind = next(v for k, v in KINDS.items() if k in name); s, side, power, depth, worn = kind
    old = Image.open(f"{ROOT}/content/hd/{name}_c.png").convert("RGB")
    size = (old.width * 4, old.height * 4); shape = size[::-1]
    base = np.asarray(Image.open(f"{large}/{name.split('.')[-1]}.png").convert("RGB"), np.float32) / 255
    assert base.shape[:2] == shape, (base.shape, shape)
    grey = base.mean(2)
    diff, high, arm = scan(s, "diff", side, shape), scan(s, "disp", side, shape)[..., 0], scan(s, "arm", side, shape)
    high = (high - high.mean()) / (high.std() + 1e-6)
    # Where it is flat between edges, chips and grain of the scan; not in black holes, and little on what is lit glass.
    blue = np.clip((base[..., 2] - base[..., 0]) * 8, 0, 1)
    open_ = step(.05, .16, grey) * (1 - .8 * soft(blue, 6))
    d = diff / np.stack([soft(diff[..., k], side / 8) for k in range(3)], 2).clip(.02)
    new = base * (1 + (d.clip(.35, 1.9) - 1) * power * open_[..., None])
    # Moss ends in tufts, not in a haze: its edge follows the height of the stone.
    green = np.clip((base[..., 1] / np.maximum(base[..., 0], .02) - 1.04) * 4, 0, 1)
    moss = np.zeros(shape, np.float32)
    if "wall" in name:
        g, gh = scan("mossy_rock", "diff", side, shape), scan("mossy_rock", "disp", side, shape)[..., 0]
        gh = (gh - gh.mean()) / (gh.std() + 1e-6)
        moss = step(.42, .62, soft(green, 5) + .13 * gh - .10 * high)
        tuft = (g.mean(2) / soft(g.mean(2), side / 8).clip(.02)).clip(.4, 1.9)
        bare = new * np.array([1.10, .97, 1.03], np.float32); lush = base * np.array([.80, .88, .74], np.float32) * (1 + (tuft[..., None] - 1) * .6)
        new = bare * (1 - moss[..., None]) + lush * moss[..., None]
    # Edges have lost their paint in flakes.
    if worn:
        edge = np.abs(soft(grey, 3) - soft(grey, 14)); edge = step(.012, .06, edge) * open_
        flake = step(.35, .8, high + (edge - .5) * 1.4) * edge * worn
        new = new * (1 + .45 * flake[..., None])
    # Broad colour as before.
    for k in range(3):
        a, b = soft(new[..., k], 48), soft(base[..., k], 48)
        new[..., k] *= (b / a.clip(.004)).clip(.6, 1.6)
    new = new.clip(0, 1)
    # Bump map: the one there was, for the shape, and finer relief of what is new.
    n = np.asarray(Image.open(f"{ROOT}/content/hd/{name}_n.png").convert("RGBA").resize(size, Image.BICUBIC), np.float32) / 255
    v = n[..., :3] * 2 - 1; up = v[..., 2].clip(.2); x, y = v[..., 0] / up, v[..., 1] / up
    t = scan(s, "nor", side, shape) * 2 - 1; tu = t[..., 2].clip(.3)
    x += t[..., 0] / tu * depth * open_ * (1 - moss); y -= t[..., 1] / tu * depth * open_ * (1 - moss)   # the scans' green points up, the game's down
    fine = soft(new.mean(2), 1.2) - soft(new.mean(2), 9) + moss * .06
    x += (np.roll(fine, 1, 1) - np.roll(fine, -1, 1)) * 2.2; y += (np.roll(fine, 1, 0) - np.roll(fine, -1, 0)) * 2.2
    l = np.sqrt(x * x + y * y + 1)
    gloss = (n[..., 3] * (1 - .5 * moss) - (arm[..., 1] - arm[..., 1].mean()) * .5).clip(.05, .85)
    N = np.dstack([x / l * .5 + .5, y / l * .5 + .5, .5 / l + .5, gloss])
    os.makedirs(out, exist_ok=True)
    for im, end in ((new, "_c"), (N, "_n")):
        p = f"{out}/{name}{end}.png"
        if os.path.islink(p): os.remove(p)
        Image.fromarray((im * 255 + .5).astype(np.uint8)).save(p + ".part", "PNG", compress_level=3); os.replace(p + ".part", p)
    print(name, size)

if __name__ == "__main__":
    a = argparse.ArgumentParser(); a.add_argument("names"); a.add_argument("--large", required=True); a.add_argument("--out", required=True); a = a.parse_args()
    for n in a.names.split(","): make(n, a.large, a.out)
