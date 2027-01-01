#!/usr/bin/env python3
"""How mouths and faces move when somebody speaks, from the original's lip-sync files.

    python3 tools/export_faces.py --dump GAME_DIR [--content content]

System/LIPSincData/Controllers/*.lad holds for each of the crew a face at rest and 19 more: 15 mouths (Eat Earth If Ox Oat Wet Size Church
Fave Though Told Bump New Roar Cage), two of the brows and two of closed eyes; and for each line that is spoken 26 curves over milliseconds:
how much of each of the 19 faces, then degrees by which the head and the eyes turn.
Writes content/faces/WHO.json (bones and what each face does to them) and content/faces/lines.json (the curves of the lines that
content/speech and content/sounds hold). The order of the last seven curves is read from how they mirror each other: head nod, tilt, turn,
then the eyes' turn (two) and nod (two), which go against the head.
"""
import argparse
import json
import os
import struct

from briefing import PARTS


class Reader:
    def __init__(self, data):
        self.data, self.at = data, 0

    def take(self, form):
        out = struct.unpack_from("<" + form, self.data, self.at)
        self.at += struct.calcsize("<" + form)
        return out

    def count(self):
        first, shift = self.take("B")[0], 6
        value, more = first & 0x3F, first & 0x40
        while more:
            byte = self.take("B")[0]
            value, shift, more = value | (byte & 0x7F) << shift, shift + 7, byte & 0x80
        return -value if first & 0x80 else value

    def text(self):
        n = self.count()
        return self.take("%ds" % n)[0][:-1].decode("latin1") if n > 0 else ""

    def list(self, what):
        return [what() for _ in range(self.count())]

    def pose(self):
        return self.take("I7f")[1:]

    def frame(self):
        self.take("I")
        return self.list(self.pose)

    def clip(self):
        self.take("I")
        return self.list(self.text), self.list(self.frame), self.text()

    def curve(self):
        self.take("I")
        self.text()
        return self.list(lambda: self.take("Iid")[1:])

    def track(self):
        self.take("I")
        name = self.text()
        self.text()
        self.take("I2f")
        curves = self.list(self.curve)
        if self.take("B") != (0,):
            raise SystemExit("a track of the lip-sync file does not end where it should")
        return name.lower(), curves


def read(path):
    with open(path, "rb") as fh:
        r = Reader(fh.read())
    r.take("2I")
    return r.list(r.text), r.list(r.frame), r.list(r.clip), dict(r.list(r.track))


def turn(q):
    """The rotation with the axes of the exported models (y up), seen from the bone."""
    x, y, z, w = q
    return (-x, -z, -y, -w)



def keep(what, to):
    """Written beside the old one and moved into place: the game may be reading, and in a working copy it may be a link."""
    with open(to + ".new", "w") as f:
        json.dump(what, f, separators=(",", ":"))
    os.replace(to + ".new", to)


def later(curve, start):
    """The curve (time, value, time, value ...) from that millisecond on."""
    keys = list(zip(curve[::2], curve[1::2]))
    left = [(t - start, v) for t, v in keys if t > start]
    before = [k for k in keys if k[0] <= start]
    if before and left:
        (t0, v0), (t1, v1) = before[-1], (left[0][0] + start, left[0][1])
        left.insert(0, (0, v0 + (v1 - v0) * (start - t0) / max(t1 - t0, 1e-6)))
    elif before:
        left = [(0, before[-1][1])]
    return [round(x, 4) for k in left for x in k]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dump", required=True)
    ap.add_argument("--content", default="content")
    args = ap.parse_args()
    said = {f[:-4].lower() for d in ("speech", "sounds") for f in os.listdir(os.path.join(args.content, d)) if f.endswith(".wav")}
    os.makedirs(os.path.join(args.content, "faces"), exist_ok=True)
    lines = {}
    for who in ("oneill", "carter", "jackson", "tealc", "grey"):
        bones, frames, _, tracks = read(os.path.join(args.dump, "System", "LIPSincData", "Controllers", ("" if who == "grey" else "sg1_crew_") + who + ".lad"))
        rest, poses = frames[0], []
        for f in frames[1:]:
            poses.append([[round((f[b][0] - rest[b][0]) / 100, 6), round((f[b][2] - rest[b][2]) / 100, 6), round((f[b][1] - rest[b][1]) / 100, 6)]
                          + [round(v, 5) for v in turn(f[b][3:])] for b in range(len(bones))])
        jaw = poses[3][bones.index("BN-Jaw-Pivot")]
        print(who, len(bones), "bones", len(poses), "faces", len(tracks), "lines; the jaw of Ox turns by", jaw[3:])
        keep({"bones": bones, "faces": poses}, os.path.join(args.content, "faces", who + ".json"))
        for name, curves in tracks.items():
            if name in said and (name not in lines or name.endswith(who) or who == "jackson" and name.endswith("daniel")):
                lines[name] = [[round(v, 4) for key in c for v in key] for c in curves]
    for name, (source, start) in PARTS.items():             # a line that is the end of another one
        whole = lines.get(os.path.basename(source))
        if whole:
            lines[name] = [later(c, start * 1000) for c in whole]
    keep(lines, os.path.join(args.content, "faces", "lines.json"))
    print("%d of %d spoken lines have curves" % (len([n for n in lines]), len(said)))


if __name__ == "__main__":
    main()
