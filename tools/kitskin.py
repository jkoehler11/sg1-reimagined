"""What is the same on every new head, since all share one picture: where lips, lids, brows and beard are, and the real skin of tools/scanskin.py made even."""
import os

import numpy as np
from PIL import Image, ImageDraw

import newhead as N
from people import HERE, blur
from shape import bell, soft

M = N.MARKS


def grid(size, stuff, inside=None):
    """Which triangle of the kit lies under each dot of the picture, and where in it: kept, since it takes long."""
    path = os.path.join(HERE, "content/kitmap_%s_%d.npz" % (stuff, size))
    if os.path.exists(path):
        z = np.load(path)
        return z["corner"], z["share"], z["on"]
    q = N.QUADS[N.STUFF == stuff]
    tri = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    t = N.UV - [np.floor(N.UV[tri[0, 0, 1], 0]), 0]
    p = np.c_[t[:, 0], 1 - t[:, 1]] * size - 0.5
    which, share = np.full((size, size), -1, np.int32), np.zeros((size, size, 3), np.float32)
    for i, one in enumerate(tri):
        x, y = p[one[:, 1], 0], p[one[:, 1], 1]
        x0, x1, y0, y1 = max(int(np.floor(x.min())), 0), min(int(np.ceil(x.max())) + 1, size), max(int(np.floor(y.min())), 0), min(int(np.ceil(y.max())) + 1, size)
        det = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if x1 <= x0 or y1 <= y0 or abs(det) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        u = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / det
        v = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / det
        ok = (u >= -1e-3) & (v >= -1e-3) & (u + v <= 1.001)
        which[y0:y1, x0:x1][ok] = i
        share[y0:y1, x0:x1][ok] = np.stack([u, v, 1 - u - v], -1)[ok]
    on = which >= 0
    corner = tri[np.maximum(which, 0)][..., 0].astype(np.int32)
    np.savez(path, corner=corner, share=share, on=on)
    return corner, share, on


def over(values, g):
    """Values of the corners over the picture."""
    corner, share, on = g
    out = np.zeros(on.shape + values.shape[1:], np.float32)
    c, s = corner[on], share[on]
    out[on] = sum(values[c[:, k]].astype(np.float32) * (s[:, k, None] if values.ndim > 1 else s[:, k]) for k in range(3))
    return out


def dots(k, size):
    """Where corners lie on the picture of the face."""
    where = np.zeros((N.FACE_END, 2))
    q = N.QUADS[N.STUFF == "M_Face"].reshape(-1, 2)
    where[q[:, 0]] = N.UV[q[:, 1]]
    w = where[k]
    return np.c_[w[..., 0], 1 - w[..., 1]] * size - 0.5


def curve(p, many=16, closed=False):
    """A smooth line through points."""
    p = np.asarray(p, float)
    q = np.concatenate([p[-1:], p, p[:2]]) if closed else np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]])
    t = np.linspace(0, 1, many, endpoint=False)[:, None]
    out = [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(q, q[1:], q[2:], q[3:])]
    return np.concatenate(out + ([] if closed else [p[-1:]]))


def area(points, size, soften):
    i = Image.new("L", (size, size), 0)
    ImageDraw.Draw(i).polygon([tuple(x) for x in points], fill=255)
    return blur(np.asarray(i, np.float32) / 255, max(int(soften), 1)).astype(np.float32)


def fill(a, bad, wide):
    """What is bad gets what is round it."""
    w = (~bad).astype(np.float32)
    out, done = np.zeros_like(a), np.zeros(a.shape[:2], np.float32)
    for r in (wide, wide * 3, wide * 9):
        b = blur(w, r)
        much = (1 - done) * np.clip(b * 6, 0, 1)
        for c in range(a.shape[2]):
            out[..., c] += blur(a[..., c] * w, r) / np.maximum(b, 1e-4) * much
        done += much
    return np.where(bad[..., None], out / np.maximum(done, 1e-3)[..., None], a)


def zones(size=2048):
    """Everything about the picture that does not depend on the person."""
    path = os.path.join(HERE, "content/kitzones_%d.npz" % size)
    if os.path.exists(path):
        return dict(np.load(path))
    from scipy.spatial import cKDTree
    g = grid(size, "M_Face")
    eye = N.MEAN[np.concatenate(N.BALLS)].mean(0)
    p = over(N.MEAN[:N.FACE_END] - eye, g)
    on = g[2]
    mm = size / 2048 * 7.6                                 # dots on a millimetre, in the middle of the face
    out = {"on": on}
    # the lips: their border is a line through marks; the seam and the rims of the lids are where the skin of the face ends
    border = curve(dots(np.array(M[48:60]), size), closed=True)
    out["lips"] = area(border, size, 0.45 * mm)
    out["lipsnear"] = area(border, size, 1.6 * mm)
    sock = np.unique(N.QUADS[N.STUFF == "M_BackHead"][:, :, 0])
    rim = sock[sock < N.FACE_END]
    v = N.MEAN[rim] - eye
    inmouth = rim[(np.abs(v[:, 0]) < 0.034) & (np.abs(v[:, 1] + 0.069) < 0.02) & (v[:, 2] > 0.0)]
    lids = rim[(np.abs(v[:, 1]) < 0.012) & (v[:, 2] > 0.0) & (np.abs(v[:, 0]) > 0.01)]
    print("the rim of the mouth has %d corners, that of the lids %d" % (len(inmouth), len(lids)))
    here = p[on]
    far = np.zeros(on.shape, np.float32) + 1
    far[on] = cKDTree(N.MEAN[inmouth] - eye).query(here)[0]
    out["seam"] = far
    lid = np.zeros(on.shape, np.float32) + 1
    lid[on] = cKDTree(N.MEAN[lids] - eye).query(here)[0]
    out["lid"] = lid
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    out["place"] = p
    # the brows, as a strip: along it 0 to 1, across it in metres
    # skin of the scan
    s = np.load(os.path.join(HERE, "content/scanskin.npz"))
    c = s["face_colour"]
    c = np.where(s["face_on"][..., None], c, 0)
    if c.shape[0] != size:
        c = np.dstack([np.asarray(Image.fromarray(c[..., k], "F").resize((size, size), Image.BICUBIC)) for k in range(3)])
    mask = on & (np.asarray(Image.fromarray(s["face_on"]).resize((size, size))) > 0) & (c.sum(2) > 0.05)
    brow = np.zeros(on.shape, bool)
    for a in (M[17:22], M[22:27]):
        i = Image.new("L", (size, size), 0)
        ImageDraw.Draw(i).line([tuple(q) for q in curve(dots(np.array(a), size))], fill=255, width=int(15 * mm), joint="curve")
        brow |= np.asarray(i) > 0
    brow |= (np.abs(y - 0.02) < 0.012) & (x < 0.02) & (z > 0.01)
    brow |= (x > 0.036) & (x < 0.062) & (y > 0.002) & (y < 0.034) & (z > -0.03)
    brow |= (x < 0.04) & (y > 0.0075) & (y < 0.036) & (z > 0.0)
    eyes = (lid < 0.007) | ((x > 0.008) & (x < 0.022) & (np.abs(y) < 0.008) & (z > 0))
    lips = out["lipsnear"] > 0.02
    beard = soft(-y, 0.046, 0.052) * (1 - soft(-y, 0.15, 0.165)) * soft(z, -0.075, -0.06)      # below the nose
    beard = np.maximum(beard, soft(x, 0.04, 0.048) * soft(-y, 0.018, 0.03) * soft(z, -0.09, -0.078) * (1 - soft(x, 0.072, 0.076)) * (1 - soft(-y, 0.15, 0.165)))
    beard = np.maximum(beard, soft(x, 0.055, 0.06) * soft(-y, -0.02, -0.005) * soft(z, -0.075, -0.065) * (1 - soft(x, 0.069, 0.072)))      # to the sideburns
    beard = beard * on
    lum = c @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    slow = blur(lum * mask, int(3 * mm)) / np.maximum(blur(mask.astype(np.float32), int(3 * mm)), 1e-3)
    mole = (blur(lum, max(int(0.5 * mm), 1)) < slow * 0.86) & (beard < 0.4)
    mole = blur(mole.astype(np.float32), int(0.8 * mm)) > 0.05
    ears = (x > 0.066) & (y < 0.03)
    bad = ~mask | brow | eyes | lips | (mole & ~ears) | (beard > 0.25)
    even = fill(c, bad, int(5 * mm))
    good = on & ~bad & ~ears & (z > -0.03) & (y > -0.05)
    mean = np.median(even[good], 0)
    print("skin of the scan:", mean.round(3))
    even = even / mean
    wide = np.dstack([blur(even[..., k], int(1.4 * mm)) for k in range(3)])
    fine = np.clip(even / np.maximum(wide, 0.05), 0.75, 1.25)
    usual = fine[good].std(0)
    from faces import value_noise                          # where there was a beard the skin gets grain that is as strong as that of the cheek
    q = p * np.array([1, 1, 1], np.float32)
    grain = value_noise(q * 420, 3) * 0.5 + value_noise(q * 1000, 4) * 0.5
    lent = 1 + grain[..., None] * usual * 2.2
    b = np.clip(blur(bad.astype(np.float32), int(1.2 * mm)) * 1.6, 0, 1)[..., None]
    out["fine"] = fine * (1 - b) + lent * b
    wide = np.dstack([blur(wide[..., k], int(1.5 * mm)) for k in range(3)])
    wide = (wide + wide[:, ::-1]) / 2                      # nobody is red on one side
    out["wide"] = wide
    dark = np.clip(lum / np.maximum((np.dstack([blur((even * mean)[..., k], int(2 * mm)) for k in range(3)])) @ np.array([0.2126, 0.7152, 0.0722], np.float32), 0.02), 0.1, 1.15)
    out["stubble"] = np.where(mask, 1 - dark, 0) * beard * (1 - soft(out["lipsnear"], 0.05, 0.4))
    out["beard"] = beard.astype(np.float32)
    r = s["face_relief"]
    if r.shape[0] != size:
        r = np.dstack([np.asarray(Image.fromarray(r[..., k], "F").resize((size, size), Image.BICUBIC)) for k in range(3)])
    r = np.dstack([r[..., k] - blur(r[..., k], int(9 * mm)) for k in range(2)])      # not what the shape itself does
    calm = 1 - np.clip(blur((brow | lips | (lid < 0.0015)).astype(np.float32), int(1 * mm)) * 1.2, 0, 1)
    out["relief"] = np.clip(r, -0.6, 0.6) * calm[..., None] * on[..., None]
    print("grain of the skin", usual.round(3), "relief", np.abs(out["relief"][good]).mean().round(3))
    out = {k: a.astype(np.float16) if a.dtype == np.float32 and k != "place" else a for k, a in out.items()}
    np.savez(path, **out)
    return out
