"""Short hair for the new heads (newhead.py): some five thousand narrow locks that grow from the skull, lie over each other and keep together in clumps, each with the
picture of a few dozen hairs. The hairline is given on the mean head, so it is the same for everybody; a haircut says how long, which way and how high."""
import numpy as np
from scipy.spatial import cKDTree

import hair
import newhead as N
from faces import bell, new_material, put, save, soft
from people import blur, screen, unit

# length at the nape, the sides, above them, on top, at the crown; where it is parted; how far over the brow; colour of the roots and the tips; volume (m) at the sides and on top;
# comb: how much the hair over the brow goes aside, how much back (less than 0: forwards), and how much it hangs at the temples; wild: how much tufts differ in that; loose: the share that falls over the brow
# shadow: how much of the shaved hair is seen on the skin (1 when not given)
# bob: from the height of the eyes on the hair hangs free, this far (m) from the middle of the head
# tuck: with a bob, only behind the ears: from the temples it goes back over them, and they stay to be seen; low: where it ends (m below the eyes)
# flip: how far (share) the ends turn outwards; lights: the share of hairs that the sun has bleached
CUTS = {
    # layered, a long fringe across the brow, behind the ears, and the ends at the nape turn outwards: Major Carter
    "carter": dict(long=[0.040, 0.075, 0.098, 0.105, 0.090], part=0.050, brow=0.016, slant=0.02, ragged=0.022, sweep=1.4, fore=0.0, thin=0.55, root=(0.040, 0.0255, 0.0135), tone=(0.124, 0.089, 0.052), mix=0.30, lights=0.24, side=0.011, top=0.020, sides=-0.026, scalp=(0.075, 0.048, 0.027), ear=-0.006, up=0.2, many=30000, high=0.0, least=5, fly=0.03, comb=(1.0, -0.42, 0.50), wild=0.28, loose=0.32, bob=0.081, tuck=0.082, flip=0.30),
    "jackson": dict(long=[0.01, 0.014, 0.022, 0.034, 0.032], part=-0.04, brow=0.038, thin=0.5, sweep=1.2, fore=0.15, root=(0.0165, 0.0115, 0.0078), tone=(0.045, 0.0295, 0.0195), mix=0.06, side=0.0038, top=0.011, ear=0.004, up=0.6, many=26000, scalp=(0.05, 0.03, 0.017), high=0.009, least=5, ragged=0.024, fly=0.03, comb=(0.8, -0.3, 0.3), wild=0.6, loose=0.2),
    "engineer": dict(long=(0.010, 0.013, 0.022, 0.046, 0.05), part=0.034, brow=0.052, sweep=0.5, ragged=0.004, root=(0.018, 0.011, 0.007), tone=(0.042, 0.027, 0.017), mix=0.08, side=0.003, top=0.009, ear=-0.006, up=0.0, thin=0.65, many=13000, back=0.8, least=5, dots=0.45, fly=0.03),
    # Sergeant Siler: short, parted at the side, going grey at the temples
    "siler": dict(long=(0.006, 0.008, 0.016, 0.036, 0.040), part=0.036, brow=0.050, sweep=1.1, fore=0.15, thin=0.55, root=(0.021, 0.0150, 0.0100), tone=(0.066, 0.049, 0.034), crown=(0.84, 0.78, 0.70), mix=0.12, salt=0.24, side=0.0026, top=0.013, ear=0.004, up=0.15, many=28000, scalp=(0.115, 0.080, 0.055), high=0.011, least=5, ragged=0.016, fly=0.03, comb=(0.95, 0.20, 0.45), wild=0.40, loose=0.05),
    # what shows below the cap
    "oneill": dict(long=(0.006, 0.008, 0.014, 0.026, 0.026), part=0.03, brow=0.044, thin=0.5, sweep=0.55, root=(0.05, 0.045, 0.039), tone=(0.158, 0.144, 0.127), crown=(0.8, 0.74, 0.67), mix=0.07, salt=0.3, side=0.0024, top=0.01, ear=0.004, up=0.7, many=30000, scalp=(0.15, 0.13, 0.11), high=0.01, ragged=0.022, fly=0.03, comb=(0.5, -0.6, 0.3), wild=0.6, loose=0.15),
    "soldier": dict(long=(0.009, 0.010, 0.014, 0.02, 0.02), part=0.0, brow=0.05, sweep=0.0, root=(0.03, 0.02, 0.012), tone=(0.06, 0.04, 0.025), mix=0.07, side=0.0018, top=0.002, ear=0.012, up=0.0, many=6500, comb=(0.12, -0.8, 0.8), wild=0.12),
    "jaffa": dict(long=(0.006, 0.007, 0.008, 0.010, 0.010), part=0.0, brow=0.055, sweep=0.0, root=(0.012, 0.009, 0.007), tone=(0.022, 0.017, 0.014), mix=0.06, side=0.0016, top=0.0022, ear=0.012, up=0.0, thin=0.90, many=20000, least=5, dots=0.45, fly=0.03, comb=(0.12, -0.8, 0.8), wild=0.12),
    "grey": dict(long=(0.007, 0.009, 0.011, 0.014, 0.014), part=0.0, brow=0.055, sweep=0.0, root=(0.034, 0.021, 0.012), tone=(0.058, 0.036, 0.021), mix=0.07, side=0.002, top=0.0028, ear=0.013, up=0.0, thin=0.65, many=19000, salt=0.6, least=5, dots=0.45, fly=0.03, comb=(0.12, -0.8, 0.8), wild=0.12),
    # shorn: the skin shines through
    "shifu": dict(long=(0.0030, 0.0034, 0.0042, 0.0046, 0.0046), part=0.0, brow=0.058, sweep=0.0, root=(0.020, 0.013, 0.009), tone=(0.034, 0.022, 0.015), mix=0.06, side=0.0006, top=0.0010, ear=0.012, up=0.0, thin=0.7, many=28000, least=4, dots=0.25, fly=0.01, comb=(0.1, -0.8, 0.8), wild=0.1, scalp=(0.030, 0.020, 0.014)),
    # a bald crown, and short hair round it
    "hammond": dict(long=(0.0007, 0.0007, 0.0007, 0.0007, 0.0007), part=0.0, brow=0.05, sweep=0.0, root=(0.215, 0.105, 0.060), tone=(0.23, 0.115, 0.066), mix=0.05, salt=0.0, side=0.0002, top=0.0002, ear=0.004, up=0.0, thin=0.4, many=26, bald=0.048, fly=0.0,
        shadow=0.25, scalp=(0.198, 0.098, 0.059)),      # shaved: no more than a shadow
    "selmak": dict(long=(0.0035, 0.004, 0.0045, 0.004, 0.004), part=0.0, brow=0.05, sweep=0.0, root=(0.038, 0.035, 0.033), tone=(0.100, 0.095, 0.090), mix=0.06, salt=0.28, side=0.0009, top=0.0006, ear=0.004, up=0.0, thin=0.5, many=14000, bald=0.030, fly=0.03, scalp=(0.115, 0.090, 0.075)),      # Jacob: a narrow, cropped wreath
    "walter": dict(long=(0.005, 0.006, 0.007, 0.009, 0.009), part=0.0, brow=0.07, sweep=0.0, root=(0.045, 0.037, 0.030), tone=(0.125, 0.108, 0.092), mix=0.05, thin=0.95, salt=0.08, scalp=(0.102, 0.088, 0.075), side=0.0014, top=0.0022, ear=0.004, up=0.0, many=20000, high=0.022, fly=0.03, comb=(0.12, -0.8, 0.8), wild=0.12),
    # a chin-length bob, parted at the side, over the ears: Dr. Fraiser
    "doctor": dict(long=[0.06, 0.095, 0.125, 0.15, 0.145], part=0.036, brow=0.028, slant=0, ragged=0.01, sweep=1.2, fore=0.05, thin=0.55, root=(0.040, 0.0245, 0.0150), tone=(0.112, 0.064, 0.034), mix=0.2, scalp=(0.12, 0.062, 0.032), side=0.013, top=0.013, sides=-0.1, ear=-0.1, up=0.2, many=30000, high=0.0, least=5, fly=0.03, comb=(1.1, 0.2, 1.0), wild=0.15, loose=0.0, bob=0.088),
}


def old(material):
    """Hair, scalp and brows of the old heads."""
    return any(x in material for x in (" fur", "strands", "scalp")) or "_brow" in material and "_brown" not in material



TURN = [0, 0.34, 0.60, 0.80, 0.97, 1.06, 1.25, 1.40, 1.80, 1.92, 2.05, 2.4, np.pi]
LOW = [0.066, 0.069, 0.060, 0.046, 0.022, -0.017, -0.017, -0.012, -0.012, -0.014, -0.040, -0.066, -0.082]


def strands(name, root, tone, salt=0.0, lights=0.0):
    """Eight locks beside each other, roots at the top: five full ones, two thin ones, and single hairs. Every hair is one, with a round back, and ends where it
    likes, so that a lock thins out instead of ending like a feather. salt: the share of hairs that have gone grey."""
    n, rng = 2048, np.random.default_rng(23)
    colour, cover, high, back = np.zeros((n, n, 3), np.float32), np.zeros((n, n), np.float32), np.full((n, n), -1.0, np.float32), np.zeros((n, n), np.float32)
    y = np.arange(n) / n
    rows = np.arange(n)
    root, tone = np.array(root), np.array(tone)
    for lock in range(8):
        left, wide = lock * n // 8 + 14, n // 8 - 28
        full = lock < 5
        many = 84 if full else 30 if lock < 7 else 9
        tufts = np.sort(rng.random(4))
        for _ in range(many):
            start = rng.random()
            tuft = tufts[np.abs(tufts - start).argmin()]
            tip = np.clip(start + (tuft - start) * rng.uniform(0.0, 0.55) + rng.normal(0, 0.07), 0, 1)
            long = min(0.42 + 0.58 * rng.random() ** 0.55, 0.99)
            begin = rng.random() ** 2 * (0.05 if full else 0.24)
            wave = rng.normal(0, 0.016) * np.sin(y * rng.uniform(2, 5) + rng.uniform(0, 6))
            at = left + wide * np.clip(start + (tip - start) * y ** 1.3 + wave * y, 0, 1)
            shade = root + (tone - root) * (soft(y, 0.02, 0.5) if full else 0.5 + 0.5 * soft(y, 0.02, 0.5))[:, None]
            one = shade * np.exp(rng.normal(0, 0.24)) * (1 + rng.normal(0, 0.025, 3))
            if rng.random() < salt:
                one = one.mean(1, keepdims=True) * np.array([1.55, 1.52, 1.47])
            if lights and rng.random() < lights:
                one = one * np.array([1.55, 1.52, 1.40])
            up = rng.random()
            thick = rng.uniform(4.6, 7.4) * np.clip((long - y) / 0.4, 0, 1) ** 0.5 * np.clip((y - begin) / 0.06 + (0.6 if full else 0.15), 0, 1) + 0.6
            there = (y < long) & (y > begin)
            for dx in range(-5, 6):
                xs = np.floor(at).astype(int) + dx
                off = xs + 0.5 - at
                part = np.clip(thick * 0.5 + 0.5 - np.abs(off), 0, 1) * there * np.clip((long - y) / 0.04, 0, 1)
                xs = np.clip(xs, 0, n - 1)
                win = (part > 0.35) & (up > high[rows, xs])
                colour[rows[win], xs[win]] = (one * (0.66 + 0.4 * up))[win]
                high[rows[win], xs[win]] = up
                back[rows[win], xs[win]] = np.clip(off / (thick * 0.5), -1, 1)[win]
                cover[rows, xs] = np.maximum(cover[rows, xs], part)
    known = cover > 0.3
    weight = blur(known.astype(np.float32), 8) + 1e-4
    around = np.dstack([blur(colour[..., k] * known, 8) / weight for k in range(3)])
    colour = np.where(known[..., None], colour, around)
    bump = unit(np.dstack([back * 0.8, np.zeros((n, n)), np.ones((n, n))]))
    save(name + "_strands_c", np.dstack([screen(np.clip(colour, 0, 1)), cover]))
    save(name + "_strands_n", np.dstack([bump * 0.5 + 0.5, np.clip(np.where(high < 0, 0.5, high), 0, 1)]).astype(np.float32))


def low_line(name):
    """The hairline: LOW, and further up over the brow for who has a high one."""
    return np.array(LOW) + CUTS[name].get("high", 0.0) * (1 - soft(np.array(TURN), 0.75, 1.0))


def ears(m):
    """What stands off the head there; the skin just above an ear is skull, and has hair."""
    return (np.abs(m[:, 0]) > np.interp(m[:, 1], [-0.04, -0.02, 0.0, 0.012], [0.0690, 0.0735, 0.0785, 0.0800])) & (m[:, 1] < 0.012) & (m[:, 1] > -0.06) & (m[:, 2] > -0.12) & (m[:, 2] < -0.055)


def region(name):
    """Where hair grows on the skin of the mean head: 0 to 1 for each corner, also below a cap."""
    m = N.MEAN[:N.SKIN_END] - N.MEAN[np.concatenate(N.BALLS)].mean(0)
    turn = np.arctan2(np.abs(m[:, 0]), m[:, 2] + 0.085)
    grows = soft(m[:, 1] - np.interp(turn, TURN, low_line(name)), -0.008, 0.016) * (m[:, 1] > -0.09)
    if "bald" in CUTS[name]:
        grows = grows * (1 - soft(m[:, 1] - CUTS[name]["bald"], -0.035, 0.020)) * soft(turn, 0.80, 1.24)
    return grows * ~ears(m) * (np.arange(len(m)) < N.FACE_END + 1839)


def grow(g, name, v, n, middle, joint, cap=None, there=None):
    """v, n: the skin of the new head. Returns the primitive and the places of the roots."""
    cut = CUTS[name]
    rng = np.random.default_rng(len(name) + 40)
    eyes = N.MEAN[np.concatenate(N.BALLS)].mean(0)
    m = N.MEAN[:N.SKIN_END] - [eyes[0], eyes[1], eyes[2]]
    turn = np.arctan2(np.abs(m[:, 0]), m[:, 2] + 0.085)
    grows = soft(m[:, 1] - np.interp(turn, TURN, low_line(name)), -0.005, 0.013) * (m[:, 1] > -0.09)
    skull = ~ears(m)
    outer = np.arange(len(v)) < N.FACE_END + 1839
    if "bald" in cut:
        grows = grows * (1 - soft(m[:, 1] - cut["bald"], -0.030, 0.016)) * soft(turn, 0.80, 1.24)
    if cap is not None:                                    # nothing grows into the cloth
        d, i = cKDTree(cap[0]).query(v)
        off = cap[0][i] - v
        under = (off * cap[1][i]).sum(1)
        beside = np.linalg.norm(off - cap[1][i] * under[:, None], axis=1)
        grows = grows * ~((d < 0.07) & (under > -0.004) & (beside < 0.0035 + 0.6 * np.maximum(under, 0)))
        round_it = lambda q: np.arctan2(q[:, 0], q[:, 2] - middle[2] + 0.097)
        bins = np.linspace(-np.pi, np.pi, 61)
        k = np.digitize(round_it(cap[0]), bins)
        rim = np.array([cap[0][k == b, 1].min() if (k == b).any() else 9.0 for b in range(62)])
        rim = np.minimum(rim, np.minimum(np.roll(rim, 1), np.roll(rim, -1)))
        grows = grows * (v[:, 1] < rim[np.digitize(round_it(v), bins)] + 0.003)
    if there is not None and not cut.get("alone", True):
        grows = grows * (m[:, 2] > -0.075) * (m[:, 1] > 0.0)
    f = N.SKIN[(outer & skull)[N.SKIN].all(1)]
    grows = grows * skull * outer
    e = middle
    centre = np.array([0.0, e[1] + 0.02, e[2] - 0.10])
    ids = np.nonzero(outer & skull)[0]
    tree = cKDTree(v[ids])

    def ground(p):
        d, i = tree.query(p.reshape(-1, 3), k=6, workers=6)
        i = ids[i]
        w = 1 / (d + 0.002) ** 2
        w /= w.sum(1, keepdims=True)
        q = p.reshape(-1, 3)
        no = unit((n[i] * w[..., None]).sum(1))
        q = q - no * (((q[:, None] - v[i]) * n[i]).sum(2) * w).sum(1)[:, None]
        return q.reshape(p.shape), no.reshape(p.shape)

    def flat(p):
        way = unit(p - centre)
        return way[:, [0, 2]] / np.maximum(np.linalg.norm(way[:, [0, 2]], axis=1, keepdims=True), 1e-6) * np.arccos(np.clip(way[:, 1], -1, 1))[:, None] * 0.095

    def round_(uv):
        r = np.linalg.norm(uv, axis=1)
        w = uv / np.maximum(r, 1e-6)[:, None]
        return np.c_[w[:, 0] * np.sin(r / 0.095), np.cos(r / 0.095), w[:, 1] * np.sin(r / 0.095)]
    size = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1) * (0.12 + 0.88 * soft(grows[f].mean(1), 0.25, 0.9)) * (grows[f].mean(1) > 0.06)
    fuv = flat(v[f].mean(1))
    edge = 1 + 1.0 * soft(grows[f].mean(1), 1.0, 0.8) + 2.6 * bell(fuv[:, 0] - cut["part"], 0.013) * soft(fuv[:, 1], -0.09, -0.05) + 7.0 * bell(np.hypot(fuv[:, 0] - cut["part"] * 0.5, fuv[:, 1] + 0.05), 0.011)
    many = cut["many"]
    wisps = many // 6
    total = many + wisps
    even = 1.7 if cut["top"] < 0.003 else 1.25                # more than are needed; those that stand closest go, so that no gaps are left between them
    pick = rng.choice(len(f), int(total * even), p=size * edge / (size * edge).sum())
    u = rng.dirichlet([1, 1, 1], len(pick))
    root = (v[f[pick]] * u[..., None]).sum(1)
    dense = np.sqrt(edge * (0.12 + 0.88 * soft(grows[f].mean(1), 0.25, 0.9)))[pick]
    for left in np.linspace(len(pick), total, 9)[1:].astype(int):
        d = cKDTree(root).query(root, k=3)[0][:, 1:].mean(1) * dense
        stay = rng.permutation(np.argsort(-d)[:left])
        pick, u, root, dense = pick[stay], u[stay], root[stay], dense[stay]
    rare = 1 - soft((grows[f[pick]] * u).sum(1), 0.35, 1.0)      # at the edge single hairs
    uv = flat(root)
    x, z = uv[:, 0], uv[:, 1]
    height = root[:, 1] - e[1]
    # which way: from the parting to both sides, the fringe across the brow, the sides back and down
    a, b = np.array([cut["part"], 0.0]), np.array([cut["part"] * 0.5, 0.0])
    a[1], b[1] = 0.075, -0.05
    s = np.clip(((uv - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)[:, None]
    away = uv - (a + (b - a) * s)
    away = away / np.maximum(np.linalg.norm(away, axis=1, keepdims=True), 1e-6)
    top = soft(height, 0.045, 0.085)
    front = soft(z, 0.02, 0.075) * (1 - soft(np.abs(x), 0.05, 0.075)) * top
    aside = -np.sign(cut["part"])
    want = away * (1 - 0.55 * front)[:, None] + np.c_[aside * cut["sweep"] * front * np.where((x - cut["part"]) * aside > -0.004, 1, -0.5), 0.45 * front]
    temple = soft(np.abs(x), 0.05, 0.08) * soft(z, -0.05, 0.01) * soft(height, -0.045, -0.01)      # short hair grows forwards there: its tips lie on the skin, not its roots
    want[:, 1] += cut.get("fore", 0.75) * temple
    if "comb" in cut:                                      # away from the face: from the brow aside and back, at the temples back and down
        over, back_, low_ = cut["comb"]
        tufts = rng.choice(total, 260, replace=False)      # whole tufts go their own way, not single hairs
        tuft = cKDTree(uv[tufts]).query(uv)[1]
        own = rng.normal(0, cut.get("wild", 0.25), 260)[tuft]
        loose = (rng.random(260) < cut.get("loose", 0.0))[tuft]
        way_ = np.where((x - cut["part"] + rng.normal(0, 0.0045, 260)[tuft] + rng.normal(0, 0.013 if "tuck" in cut else 0.007 if "bob" in cut else 0.0015, total)) * aside > 0, aside, -aside)      # no parting is drawn with a ruler
        brow_ = soft(z, -0.045, 0.045) * soft(height, 0.03, 0.07)
        swept = np.c_[way_ * over * (1 + own), -back_ * (1 + own)]
        swept[loose] = (np.c_[aside * 0.75 + own * 0.2, 0.75 + 0 * x] if "tuck" in cut else np.c_[way_ * 0.9, 0.5 + 0 * x])[loose]      # a few fall over the brow
        beside = soft(np.abs(x), 0.05, 0.085) * soft(z, -0.075, -0.015) * (1 - brow_)
        hang = np.c_[np.sign(x) * low_, (-1.1 if "tuck" in cut else -0.22 if "bob" in cut else -1 if back_ > 0 else 0.5) + own * 0.15]
        want = want * (1 - brow_)[:, None] + swept * brow_[:, None]
        want = want / np.maximum(np.linalg.norm(want, axis=1, keepdims=True), 1e-6)
        if "tuck" in cut:                                  # also above the ear it goes back, not down
            beside = soft(np.abs(x), 0.012, 0.085) * soft(z, -0.115, -0.035) * (1 - brow_)
        want = want * (1 - beside)[:, None] + hang * beside[:, None]
    if cut.get("back"):
        want = want * (1 - cut["back"]) + np.c_[0.35 * x / 0.07 * (1 - soft(height, 0.0, 0.05)) - 0.4 * x / 0.07 * (cut["back"] == 1), -np.ones(total)] * cut["back"]
    if cut["up"] and "comb" not in cut:                    # combed forwards on top
        want = want * (1 - 0.6 * top)[:, None] + np.c_[0.25 * np.sign(x), np.ones(total)] * (0.6 * top)[:, None]
    want = want / np.maximum(np.linalg.norm(want, axis=1, keepdims=True), 1e-6)
    whorl = bell(np.hypot(x - cut["part"] * 0.5, z + 0.05), 0.012)      # where all turn away from each other they cross, so that no skin shows
    spin = rng.normal(0, 0.13 + 0.22 * cut["up"], total) + whorl * rng.normal(0.6, 1.5, total)
    near = bell(np.hypot(x - cut["part"] * 0.5, z + 0.05), 0.017)
    spin = spin + np.pi * (rng.random(total) < 0.55 * near)      # half of them back over the middle
    want = np.c_[want[:, 0] * np.cos(spin) - want[:, 1] * np.sin(spin), want[:, 0] * np.sin(spin) + want[:, 1] * np.cos(spin)]
    long = np.interp(height, [-0.07, -0.02, 0.035, 0.08, 0.125], cut["long"]) * rng.uniform(0.80 - 0.3 * cut["up"], 1.12, total)
    fly = rng.random(total) < cut.get("fly", 0.0)             # a few strands that stand out of the cut
    long = long * np.where(fly, 1.35, 1.0)
    long *= 1 - 0.55 * rare
    long *= 1 - 0.35 * soft(np.abs(x), 0.055, 0.08) * soft(z, 0.0, 0.03)
    layer = rng.random(total) ** 0.8                       # 0 lies on the skin, 1 on top
    layer = np.where(fly, np.maximum(layer, 0.88), layer)
    stray = np.r_[np.zeros(many), rng.random(wisps)]
    steps = 8
    clumps = rng.choice(many, many // 13, replace=False)
    mine = cKDTree(uv[clumps]).query(uv)[1]
    pull = rng.uniform(0.1, 0.55, total) * (1 - 0.7 * stray) * (1 - 0.8 * rare) * (0.25 if cut["top"] < 0.003 else 1.0)      # cropped hair stands singly: in tufts the skin showed as dots

    held = 1 - 0.85 * soft(z, 0.0, 0.05) * soft(height, 0.03, 0.07) * ("comb" in cut)

    def comb(long):
        p, no = ground(root)
        line, out = [p - no * 0.0006], [no]
        curl = np.random.default_rng(12).uniform(0.35, 1.3, len(clumps))[mine]      # each tuft turns out as it likes
        way = unit(round_(uv + want * 0.006) - round_(uv))
        for k in range(1, steps):
            t = k / (steps - 1)
            fall = held
            if "tuck" in cut:                              # back over the ear, and only behind it down
                fall = held * (1 - 0.75 * beside) + 2.2 * beside * soft(np.abs(np.arctan2(p[:, 0], p[:, 2] - e[2] + 0.092)), 1.45, 1.75)
            way = unit(way + np.array([0, 1.0, 0]) * ((-0.05 - 0.13 * t) * (1 - 0.8 * cut.get("back", 0)) * fall)[:, None])
            way = unit(way - no * (way * no).sum(1, keepdims=True))
            step = p + way * (long / (steps - 1))[:, None]
            p, no = ground(step)
            if "bob" in cut:                               # from the height of the eyes on it hangs free, clear of the ears and the neck, and turns in at the ends
                low = soft(e[1] + 0.050 - step[:, 1], 0.0, 0.055)[:, None]
                if "tuck" in cut:
                    low = low * soft(np.abs(np.arctan2(step[:, 0], step[:, 2] - e[2] + 0.092)), 1.62, 1.92)[:, None]
                y_, side_ = step[:, 1] - e[1], np.sign(root[:, 0])
                off = np.stack([step[:, 0], step[:, 2] - e[2] + 0.092], 1)
                far = np.maximum(np.linalg.norm(off, axis=1), 1e-6)
                turn_ = np.abs(np.arctan2(off[:, 0], off[:, 1]))
                want_ = cut["bob"] * (1 - (0.24 * soft(-y_, -0.020, 0.050) if "tuck" in cut else 0.16 * soft(-y_, 0.055, 0.105))) * (1 + 0.05 * layer)      # how far from the middle of the head
                want_ = want_ * (1 + cut.get("flip", 0.0) * curl * soft(-y_, 0.030, 0.072) ** 1.5)
                want_ = want_ * np.interp(turn_, [0.6, 1.05, 1.45, 1.9, 2.5, np.pi], [0.90, 0.91, 0.98, 1.0, 1.02, 1.0])
                free = np.c_[off[:, 0] / far * want_, step[:, 1] - e[1], off[:, 1] / far * want_ - 0.092] + [0, e[1], e[2]]
                p = p * (1 - low) + free * low
                no = unit(no * (1 - low) + np.c_[off[:, 0] / far, 0 * far, off[:, 1] / far] * low)
                way = unit(way * (1 - low) + np.array([0, -1.0, 0]) * low)
            body = cut["side"] + (cut["top"] - cut["side"]) * soft(p[:, 1] - e[1], 0.03, 0.095)
            rise = (0.0006 + body * (0.18 + 0.82 * layer)) * (1 + 0.7 * cut["up"] * soft(z, 0.0, 0.05)) * np.sin(np.pi * np.minimum(t * (0.95 - 0.55 * cut["up"]), 0.62 - 0.12 * cut["up"])) + stray * 0.004 * t
            if "tuck" in cut:                              # close to the temples
                rise = rise * (1 - 0.6 * beside * soft(p[:, 2] - e[2], -0.085, -0.055))
            line.append(p + no * rise[:, None])
            out.append(no)
        line, out = np.stack(line, 1), np.stack(out, 1)
        t = (np.linspace(0, 1, steps) ** 1.2)[None, :, None]
        guide = line[clumps][mine] + (line[:, :1] - line[clumps][mine][:, :1]) * 0.45
        return line + (guide - line) * t * pull[:, None, None], out
    line, out = comb(long)
    lx, ly, lz = np.abs(line[..., 0]), line[..., 1] - e[1], line[..., 2] - e[2] + N.FRONT
    ragged = cut.get("ragged", 0.012 + 0.022 * cut["up"]) * rng.random(total)[:, None]
    slope = 0.0 if cut["long"][2] > 0.06 else 0.10         # short hair goes over into the sideburns without a corner
    bad = ((lx > 0.06) & (ly < cut["ear"] - (0.019 if cut["ear"] > 0 and not cut.get("back") else 0) + ragged) & (lz < -0.066) & (lz > (-0.112 if cut.get("back") or cut["ear"] < 0 else -0.098))) | ((lz > -0.03) & (ly < cut["brow"] - slope * soft(lx, 0.046, 0.070) + ragged + cut.get("slant", 0.0) * np.clip(line[..., 0] * np.sign(cut["part"]) + 0.03, 0, 0.08)) & (lx < 0.075)) | ((lz > -0.066) & (ly < cut.get("sides", -0.022) + ragged)) | (ly < (-0.100 if "bob" in cut else -0.086) + ragged)
    if "tuck" in cut:
        fringe = np.random.default_rng(14).random(len(clumps))[mine][:, None] ** 1.6 * 0.034      # strands of different lengths, with the forehead between them
        over = (lz > -0.030) & (ly < cut["brow"] + fringe + 0.35 * ragged + cut.get("slant", 0.0) * np.clip(line[..., 0] * np.sign(cut["part"]) + 0.03, 0, 0.08)) & (lx < 0.075)
        ahead = (lz > -0.066) & (ly < cut["sides"] + ragged)
        ear_ = (lx > 0.055) & (lz <= -0.066) & (lz > -0.099) & (ly < cut["ear"] + 0.3 * ragged)
        ends = np.random.default_rng(13).uniform(-0.004, 0.034, len(clumps))[mine][:, None]      # layers: whole tufts end higher than others
        bad = over | ahead | ear_ | (ly < -cut["tuck"] + ends + 0.4 * ragged)
    if cap is not None:
        d, i = cKDTree(cap[0]).query(line.reshape(-1, 3))
        off = line.reshape(-1, 3) - cap[0][i]
        out_ = (off * cap[1][i]).sum(1)
        bad |= ((d < 0.07) & (out_ < 0.012) & (np.linalg.norm(off - cap[1][i] * out_[:, None], axis=1) < 0.003 + 0.6 * np.abs(out_))).reshape(bad.shape)
    bad[:, 0] = False
    stop = np.where(bad.any(1), bad.argmax(1), steps)
    good = stop >= cut.get("least", 2)                  # a cut that leaves only a stub drops the lock instead
    line, out = comb(long * np.where(stop < steps, np.maximum(stop - 0.6, 0.6) / (steps - 1), 1.0))
    line, out = line[good], out[good]
    fine = cut["top"] < 0.003                               # short hair: hairs, not locks
    kind, layer, clump, rare = stray[good], layer[good], mine[good], rare[good]
    c = len(line)
    t = np.linspace(0, 1, steps)
    along = unit(np.gradient(line, axis=1))
    side = unit(np.cross(along, out))
    tilt = rng.normal(0, 0.2, c)[:, None, None]
    side = unit(side * np.cos(tilt) + out * np.sin(tilt))
    half = np.where(kind > 0, rng.uniform(0.0013, 0.0024, c), rng.uniform(0.0016, 0.0029, c))[:, None] * np.interp(t, [0, 0.3, 0.75, 1], [0.8, 1.0, 1.0, 0.85])[None] * (1 - (0.82 if fine else 0.62) * rare)[:, None] * (0.72 if fine else 1.0) * cut.get("thin", 1.0)
    V = np.stack([line - side * half[..., None], line + side * half[..., None]], 2).reshape(-1, 3)
    way = unit(line - centre)
    soft_n = unit(out * 0.6 + way * 0.4 + np.array([0, 0, 0.9]) * (rare * (line[:, 0, 2] > e[2] - 0.075))[:, None, None])      # those at the temples lie towards the face
    NN = unit(np.stack([soft_n - side * 0.4, soft_n + side * 0.4], 2)).reshape(-1, 3)
    lock = np.where(kind > 0, 7, np.where(layer > 0.72, rng.integers(5, 7, c), rng.integers(0, 5, c)))
    lock = np.where(fine, rng.choice([1, 3, 5, 6, 5, 6, 7], c), lock)
    lock = np.where((rare > rng.random(c)) & (kind == 0), rng.integers(5, 8, c), lock)
    first = 0.015 * rng.random(c)
    T = np.stack([np.stack([np.repeat((lock / 8 + edge_)[:, None], steps, 1), first[:, None] + (0.985 - first)[:, None] * t[None]], -1) for edge_ in (0.005, 0.12)], 2).reshape(-1, 2)
    least = 0.75 if cut["top"] < 0.003 else 0.0            # short hair has no depth
    deep = np.clip((0.35 + 0.65 * soft(t, 0.0, 0.4))[None] * (0.5 + 0.5 * soft(layer, 0.0, 0.7))[:, None], least, 1)      # how much light gets there
    at_edge = 1 - soft((grows[f[pick]] * u).sum(1), 0.75, 1.0)[good] if "comb" in cut else 0.0
    open_ = np.maximum(np.maximum(rare, 0.7 * whorl[good]), at_edge)[:, None]    # where few hairs lie, light gets to their roots
    deep = deep + (1 - deep) * 0.75 * open_
    tone = rng.normal(0, 1, len(clumps))[clump] * cut["mix"] + rng.normal(0, 0.05, c)
    C = np.exp(tone[:, None] * [0.8, 1.0, 1.25])
    if "crown" in cut:                                     # grey at the temples, darker on top
        up_ = soft(line[:, 0, 1] - e[1] + rng.normal(0, 0.014, c) + 0.25 * np.maximum(-0.07 - (line[:, 0, 2] - e[2]), 0), 0.010, 0.085)[:, None]
        C = C * (1 - up_ + up_ * np.array(cut["crown"]))
    C = np.repeat(np.concatenate([np.repeat(C[:, None], steps, 1), deep[..., None]], -1).reshape(-1, 4), 2, 0)
    C[:, :3] = np.clip(C[:, :3] * 0.8, 0, 1)
    i = (np.arange(c)[:, None] * steps * 2 + np.arange(steps - 1)[None] * 2).reshape(-1)
    F = np.concatenate([np.stack([i, i + 1, i + 2], 1), np.stack([i + 1, i + 3, i + 2], 1)])
    J, W = np.zeros((len(V), 4), int), np.zeros((len(V), 4))
    J[:, 0], W[:, 0] = joint, 1
    if not cut.get("alone", True):                         # the hair of faces.py behind it gets the same finer picture
        strands(name, cut["root"], np.array(cut["tone"]) / 0.8, cut.get("salt", 0))
    title = name + ("" if cut.get("alone", True) else "_front")
    strands(title, cut["root"], np.array(cut["tone"]) / 0.8, cut.get("salt", 0), cut.get("lights", 0))
    stuff = new_material(g, "slot25 %s_strands" % title, title + "_strands", alphaMode="MASK", alphaCutoff=0.4, doubleSided=True)
    print("%s: %d locks, %d triangles of hair" % (name, c, len(F)), flush=True)
    return put(g, {"v": V, "n": NN, "t": T, "j": J, "w": W, "f": F}, stuff, C), root[good]


def sheet(title, root, tone):
    """Hair without gaps, two and a half centimetres wide and ten long, that goes on at all its edges: for the shell below the locks."""
    n, rng = 1024, np.random.default_rng(29)
    colour, high, back = np.zeros((n, n, 3), np.float32), np.full((n, n), -1.0, np.float32), np.zeros((n, n), np.float32)
    y, rows = np.arange(n) / n, np.arange(n)
    root, tone = np.array(root), np.array(tone)
    for _ in range(2600):
        at = rng.random() * n + rng.normal(0, 9) * np.sin(2 * np.pi * y + rng.uniform(0, 6.3)) + rng.normal(0, 3) * np.sin(4 * np.pi * y + rng.uniform(0, 6.3))
        one = (root + (tone - root) * rng.random()) * np.exp(rng.normal(0, 0.24)) * (1 + rng.normal(0, 0.025, 3))
        up = np.clip(rng.random() + 0.12 * np.sin(2 * np.pi * y + rng.uniform(0, 6.3)), 0, 1)
        thick = rng.uniform(4.0, 6.5)
        for dx in range(-4, 5):
            xs = np.floor(at).astype(int) + dx
            off = xs + 0.5 - at
            xs = xs % n
            win = (np.abs(off) < thick / 2) & (up > high[rows, xs])
            colour[rows[win], xs[win]] = (one * (0.5 + 0.5 * up[:, None]))[win]
            high[rows[win], xs[win]] = up[win]
            back[rows[win], xs[win]] = (off / (thick / 2))[win]
    bump = unit(np.dstack([back * 0.8, np.zeros((n, n)), np.ones((n, n))]))
    save(title + "_c", np.dstack([screen(np.clip(colour, 0, 1)), np.ones((n, n))]))
    save(title + "_n", np.dstack([bump * 0.5 + 0.5, np.clip(np.where(high < 0, 0.5, high), 0, 1)]).astype(np.float32))


def split(g, name):
    """The hair becomes a mesh of its own, and a second one with few and wide locks for everything beyond some metres and for shadows (main.gd: hair_of)."""
    prims = g.doc["meshes"][0]["primitives"]
    rng = np.random.default_rng(3)
    near, far, count = [], [], 0
    for i, one in enumerate(prims):
        t = hair.what(g, i).lower()
        if "strands" not in t or "lash" in t:
            continue
        p = hair.part(g, i)
        c = g.read(one["attributes"]["COLOR_0"])
        c = c / (255.0 if c.dtype == np.uint8 else 65535.0 if c.dtype == np.uint16 else 1.0)
        steps = round(1 / (1 - len(p["f"]) / len(p["v"])))
        locks = len(p["v"]) // (2 * steps)
        assert locks * 2 * steps == len(p["v"]), (name, t, steps, len(p["v"]))
        share = min(1.0, 2600 / locks)
        keep = np.sort(rng.choice(locks, int(locks * share), replace=False))
        at = np.array([0, steps // 3, 2 * steps // 3, steps - 1])
        ids = (keep[:, None, None] * 2 * steps + at[None, :, None] * 2 + np.arange(2)[None, None]).reshape(-1)
        v = p["v"].reshape(locks, steps, 2, 3)[keep][:, at]
        v = v.mean(2, keepdims=True) + (v - v.mean(2, keepdims=True)) * min(1.15 / share ** 0.5, 2.6)
        a = (np.arange(len(keep))[:, None] * 8 + np.arange(3)[None] * 2).reshape(-1)
        f = np.concatenate([np.stack([a, a + 1, a + 2], 1), np.stack([a + 1, a + 3, a + 2], 1)])
        near.append(one)
        far.append(put(g, {"v": v.reshape(-1, 3), "n": p["n"][ids], "t": p["t"][ids], "j": p["j"][ids], "w": p["w"][ids], "f": f}, one["material"], c[ids]))
        count += len(f)
    if near:
        g.doc["meshes"][0]["primitives"] = [p for p in prims if not any(p is q for q in near)]
        N.add_mesh(g, name + "_hair", near)
        N.add_mesh(g, name + "_hair_far", far)
    return count


if __name__ == "__main__":                                 # finished heads made before the hair was a mesh of its own
    import os
    import sys
    import people
    for name in sys.argv[1:] or CUTS:
        path = os.path.join(people.HERE, "content/people", name + ".glb")
        g = people.File(path)
        if not any(m.get("name") == name + "_hair" for m in g.doc["meshes"]):
            n = split(g, name)
            g.write(path)
            print("%s: %d triangles of hair from afar, %.1f MB" % (name, n, os.path.getsize(path) / 1e6), flush=True)
