"""Paints the night sky of mission 2 anew, 4096 wide a side: the original's is 256 wide, and stretched over a quarter of the horizon it stays blocks and
blur however it is enlarged. Clouds, colours, stars and the eclipse stay where they are.

    .venv/bin/python tools/sky.py [--from content/hd] [--out content/hd_new] [--size 4096] [--only F,T]      # reads what enhance.py made

The five pictures are the walls and the lid of a box around the eye. Everything is worked out by direction, not by picture, so that nothing breaks at an edge:
the old sky is looked up a little beside each place, by a noise that is finer and finer (that makes wisps of blocks), and the same noise gives clouds their lumps."""
import argparse, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

import before

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
NAME = "M02tex.utx.M02_sky_%s_c.png"
LO, HI = np.array([-1.27, -0.04, -1.27]), np.array([1.29, 1.24, 1.29])      # the box, seen from the eye
SPAN = HI - LO
ECLIPSE = (523.75 / 1024, 839.75 / 1024), (64.0 / 1024, 72.7 / 1024)        # middle and half width in the lid's picture


def place(face, u, v):
    """Where a point of a picture is, from the eye."""
    x, y, z = LO[0] + SPAN[0] * u, HI[1] - SPAN[1] * v, HI[2] - SPAN[2] * u
    one = np.ones_like(u)
    return np.stack({"F": (x, y, one * LO[2]), "K": (HI[0] - SPAN[0] * u, y, one * HI[2]), "L": (one * LO[0], y, z),
                     "R": (one * HI[0], y, LO[2] + SPAN[2] * u), "T": (x, one * HI[1], HI[2] - SPAN[2] * v)}[face], -1).astype(np.float32)


class Noise:
    def __init__(self, seed=5):
        self.grid = np.random.default_rng(seed).uniform(-1, 1, (4, 64, 64, 64)).astype(np.float32)

    def at(self, p, which):
        f = np.floor(p)
        t = p - f
        q = f + t * t * (3 - 2 * t)
        return nd.map_coordinates(self.grid[which], np.moveaxis(q, -1, 0) % 64, order=1, mode="grid-wrap")

    def fbm(self, p, which, octaves, fall=0.5):
        total, a = 0.0, 1.0
        for i in range(octaves):
            total = total + a * self.at(p * 2.03 ** i + 17.3 * i, which)
            a *= fall
        return total


def stars_out(a):
    """The stars of a picture (y, x, colour) and the picture without them."""
    grey = a.max(-1)
    calm = nd.median_filter(grey, 13)
    spot, n = nd.label(grey - calm > 0.1)
    found, gone = [], np.zeros(grey.shape, bool)
    for i, where in enumerate(nd.find_objects(spot), 1):
        h, w = where[0].stop - where[0].start, where[1].stop - where[1].start
        around = calm[max(where[0].start - 5, 0):where[0].stop + 5, max(where[1].start - 5, 0):where[1].stop + 5]
        if max(h, w) > 11 or around.max() > 0.16:                # as large or on something as bright, it is a piece of cloud
            continue
        m = spot[where] == i
        y, x = nd.center_of_mass(np.where(m, grey[where], 0))
        found.append((y + where[0].start, x + where[1].start, a[where][m].max(0), m.sum() ** 0.5))
        gone[where] |= m
    gone = nd.binary_dilation(gone, iterations=5)
    soft = np.stack([nd.median_filter(a[..., c], 25) for c in range(3)], -1)
    return found, np.where(gone[..., None], soft, a)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--from", dest="src", default=os.path.join(HERE, "content/hd"))
    ap.add_argument("--out", default=os.path.join(HERE, "content/hd_new"))
    ap.add_argument("--size", type=int, default=4096)
    ap.add_argument("--only", default="F,K,L,R,T")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    noise, old, stars = Noise(), {}, {}
    for f in "FKLRT":
        i = Image.open(before.first(os.path.join(args.src, NAME % f), (1024, 1024 if f == "T" else 512))).convert("RGB")
        a = np.asarray(i, np.float32) / 255
        if f == "T":                                             # the eclipse is drawn anew: fill its disc from around it, or its edge would fray
            h, w = a.shape[:2]
            y, x = np.mgrid[:h, :w]
            r = np.hypot((x / w - ECLIPSE[0][0]) / ECLIPSE[1][0], (y / h - ECLIPSE[0][1]) / ECLIPSE[1][1])
            near = nd.distance_transform_edt(r < 1.05, return_distances=False, return_indices=True)
            a = a[near[0], near[1]]
        stars[f], a = stars_out(a)
        a = np.stack([nd.gaussian_filter(nd.median_filter(a[..., c], 5), 2.2, mode="nearest") for c in range(3)])
        old[f] = np.stack([nd.spline_filter(c, 3, output=np.float32) for c in a])

    def look(d):
        """The old sky in these directions. Near an edge of the box both pictures count, as the original's do not quite meet there."""
        far = [np.where(d[..., k] > 0, HI[k], -LO[k]) / np.maximum(np.abs(d[..., k]), 1e-6) for k in (0, 2)]
        lid = HI[1] / np.maximum(d[..., 1], 1e-3)
        fade = lambda t: np.clip(t / 0.12 + 0.5, 0, 1) ** 2 * (3 - 2 * np.clip(t / 0.12 + 0.5, 0, 1))
        up = fade(np.log(np.minimum(*far) / lid))
        ahead = fade(np.log(far[0] / far[1])) * (1 - up)         # the walls in front and behind, against those at the sides
        out = np.zeros(d.shape, np.float32)
        for f, t, share in (("F", far[1], ahead * (d[..., 2] < 0)), ("K", far[1], ahead * (d[..., 2] >= 0)), ("L", far[0], (1 - up - ahead) * (d[..., 0] < 0)),
                            ("R", far[0], (1 - up - ahead) * (d[..., 0] >= 0)), ("T", lid, up)):
            m = share > 1e-4
            if m.any():
                q = (d[m] * t[m][:, None] - LO) / SPAN
                u = {"F": q[:, 0], "K": 1 - q[:, 0], "L": 1 - q[:, 2], "R": q[:, 2], "T": q[:, 0]}[f]
                v = 1 - (q[:, 2] if f == "T" else q[:, 1])
                h, w = old[f].shape[1:]
                at = np.stack([np.clip(v * h - 0.5, 4, h - 5), np.clip(u * w - 0.5, 4, w - 5)])       # the outermost rows are spoilt by the enlarging
                out[m] += np.stack([nd.map_coordinates(c, at, order=3, mode="nearest", prefilter=False) for c in old[f]], -1) * share[m][:, None]
        return np.clip(out, 0, 1)

    chance = np.random.default_rng(11)
    for f in args.only.split(","):
        w, h = args.size, args.size if f == "T" else args.size // 2
        whole = np.zeros((h, w, 3), np.uint8)
        for top in range(0, h, 256):                             # in strips, for the memory
            n = min(256, h - top)
            v, u = np.mgrid[top:top + n, :w].astype(np.float32)
            u, v = (u + 0.5) / w, (v + 0.5) / h
            p = place(f, u, v)
            d = p / np.linalg.norm(p, axis=-1, keepdims=True)
            flat = d * np.array([1, 1.7, 1], np.float32)         # clouds are wider than high
            calm = 1.0
            if f == "T":
                r = np.hypot((u - ECLIPSE[0][0]) / ECLIPSE[1][0], (v - ECLIPSE[0][1]) / ECLIPSE[1][1])
                calm = np.clip((r - 1.0) / 1.6, 0, 1)
            shift = np.stack([noise.fbm(flat * 14, k, 7, 0.58) for k in range(3)], -1)
            c = look(d + shift * 0.011 * (np.asarray(calm)[..., None] * 0.85 + 0.15))
            light = c.max(-1)
            cloud = np.clip((light - 0.05) / 0.22, 0, 1)
            lumps = noise.fbm(flat * 22 + shift * 0.35, 3, 7, 0.56)
            c *= (1 + lumps * 0.30 * cloud * (np.asarray(calm) * 0.8 + 0.2))[..., None]
            if f == "T":
                edge = 1.2 / (ECLIPSE[1][0] * w)
                rim = np.exp(-np.abs(r - 1.0) / 0.035) * np.clip((r - 1.0) / edge + 0.5, 0, 1)
                c += rim[..., None] * np.array([0.35, 0.42, 0.42]) * np.clip(light * 1.6, 0.25, 1)[..., None]
                inside = np.clip((1.0 - r) / edge + 0.5, 0, 1)
                ring = np.clip((r - 0.62) / 0.2, 0, 1)
                ring = ring * ring * (3 - 2 * ring)
                disc = np.array([0.03, 0.15, 0.135]) * (ring * (0.8 + 0.25 * lumps))[..., None]
                c = c * (1 - inside[..., None]) + disc * inside[..., None]
            c += chance.uniform(-0.5, 0.5, (n, w, 1)) / 255      # a dark sky has few steps: a grain hides them
            whole[top:top + n] = np.clip(c * 255 + 0.5, 0, 255).astype(np.uint8)
        sky = whole.astype(np.float32) / 255
        big = w / 1024
        lot = [(y * h / old[f].shape[1], x * w / 1024, col, min(1.3 + s * 0.4, 3.2) * w / 4096) for y, x, col, s in stars[f]]
        light = old[f].max(0)
        for _ in range(int(500 * (2 if f == "T" else 1))):       # faint ones between them, where the sky is clear
            y, x = chance.uniform(0, h * (1 if f == "T" else 0.62)), chance.uniform(0, w)
            b = 0.16 + 0.5 * chance.power(0.35)
            if light[min(int(y / big), light.shape[0] - 1), min(int(x / big), 1023)] < 0.05:
                lot.append((y, x, np.array([0.85, 0.95, 1.0]) * b, 1.25 * w / 4096))
        for y, x, col, s in lot:
            k = int(np.ceil(s * 9))
            y0, x0 = max(int(y) - k, 0), max(int(x) - k, 0)
            if f == "T" and np.hypot((x / w - ECLIPSE[0][0]) / ECLIPSE[1][0], (y / h - ECLIPSE[0][1]) / ECLIPSE[1][1]) < 1.6:
                continue
            yy, xx = np.mgrid[y0:min(int(y) + k + 1, h), x0:min(int(x) + k + 1, w)]
            rr = ((yy - y) ** 2 + (xx - x) ** 2) / (s * s)
            glow = np.exp(-rr / 2) + 0.07 * np.exp(-rr / 18)
            sky[yy[0, 0]:yy[-1, 0] + 1, xx[0, 0]:xx[0, -1] + 1] += glow[..., None] * col
        whole = np.clip(sky * 255 + 0.5, 0, 255).astype(np.uint8)
        before.save(Image.fromarray(whole), os.path.join(args.out, NAME % f))
        print(f, whole.shape, len(stars[f]), "stars and", len(lot) - len(stars[f]), "faint ones", flush=True)


main()
