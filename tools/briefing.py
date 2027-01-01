#!/usr/bin/env python3
"""The talk before mission 2, which the original recorded and no map of it plays: Thor's message and the briefing.

    .venv/bin/python tools/briefing.py --dump GAME_DIR

Puts the lines of Speech/M01int_Final and M02brief_Final into content/speech, without the silence at their ends. tools/hear.py then writes what is said.
The thanks for the belts of mission 1 come with tools/talks.py, run after this: until then O'Neill's line ends before them.
Thor answers a question that O'Neill never asks in these recordings; PARTS takes it from another of his lines. --parts makes only that one.
Run tools/export_faces.py afterwards for the lips.
"""
import argparse
import json
import os
import subprocess

import numpy as np

from export_sounds import loudest

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RATE = 16000
OUT = {"m02brief_01_g_thor", "m02brief_01_h_oneill"}
# a new line: the recording it is a part of, the second at which it begins
PARTS = {"m02brief_01_h2_oneill": ("M02int_Final/m02int_04_g_oneill", 0.68)}
UNTIL = {"m02brief_01_f_oneill": 21.663}                      # the second at which a line ends that goes on in the recording


def samples(path, rate):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(rate), "-"], capture_output=True, check=True, stdin=subprocess.DEVNULL).stdout
    return np.frombuffer(raw, np.float32)


def quiet_from(a, rate):
    """Where the voice is over, in seconds."""
    n = rate // 50
    loud = np.sqrt((a[:len(a) // n * n].reshape(-1, n) ** 2).mean(1))
    on = np.nonzero(loud > max(loud.max() * 0.02, 1e-4))[0]
    return (on[-1] + 1) * n / rate if len(on) else len(a) / rate


def cut_lines(dump, content):
    file, loud = os.path.join(content, "captions.json"), os.path.join(content, "loudness.json")
    words, levels = json.load(open(file)), json.load(open(loud))
    for name, (source, start) in PARTS.items():
        whole = os.path.join(dump, "Speech", source + ".wav")
        end = quiet_from(samples(whole, RATE), RATE) + 0.25
        to = os.path.join(content, "speech", name + ".wav")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", whole, "-af", "atrim=%.3f:%.3f,asetpts=PTS-STARTPTS,afade=t=in:d=0.03,afade=t=out:st=%.3f:d=0.08" % (start, end, end - start - 0.08),
                        "-c:a", "pcm_s16le", to], check=True, stdin=subprocess.DEVNULL)
        words.setdefault(name, "")
        levels["speech/" + name] = loudest(to)
        print("%-24s %5.1f s" % (name, end - start), flush=True)
    keep(words, file, indent=1, ensure_ascii=False)
    keep(levels, loud, indent=0)


def keep(what, path, **how):
    """The game may be reading the old one."""
    with open(path + ".new", "w") as fh:
        json.dump(what, fh, sort_keys=True, **how)
    os.replace(path + ".new", path)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dump", required=True)
    ap.add_argument("--content", default=os.path.join(HERE, "content"))
    ap.add_argument("--parts", action="store_true")
    args = ap.parse_args()
    if args.parts:
        return cut_lines(args.dump, args.content)
    file = os.path.join(args.content, "captions.json")
    words = json.load(open(file)) if os.path.exists(file) else {}
    levels = json.load(open(os.path.join(args.content, "loudness.json")))
    for folder in ("M01int_Final", "M02brief_Final"):
        top = os.path.join(args.dump, "Speech", folder)
        for f in sorted(os.listdir(top)):
            name = os.path.splitext(f)[0].lower()
            if name in OUT:
                continue
            a = samples(os.path.join(top, f), RATE)
            end = UNTIL.get(name, quiet_from(a, RATE) + 0.25)
            words.setdefault(name, "")
            to = os.path.join(args.content, "speech", name + ".wav")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(top, f), "-af", "atrim=0:%.3f,afade=t=out:st=%.3f:d=0.08" % (end, end - 0.08), "-c:a", "pcm_s16le", to],
                           check=True, stdin=subprocess.DEVNULL)
            levels["speech/" + name] = loudest(to)
            print("%-24s %5.1f of %4.1f s" % (name, end, len(a) / RATE), flush=True)
    keep(words, file, indent=1, ensure_ascii=False)
    keep(levels, os.path.join(args.content, "loudness.json"), indent=0)
    cut_lines(args.dump, args.content)


if __name__ == "__main__":
    main()
