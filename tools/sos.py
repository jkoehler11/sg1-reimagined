#!/usr/bin/env python3
"""What plays between the tutorial and mission 1: Thor's call for help and Dr. Fraiser's veto, which the original recorded and no map of it plays.

    python3 tools/sos.py --dump GAME_DIR [--content content]

Puts the lines into content/speech and loudness.json. Then tools/hear.py for their words and tools/export_faces.py for the lips; prototype/sos.gd plays it.
The recordings leave out a line e, between the doctor's last two: O'Neill's answer was never recorded or is not on the disc.
"""
import argparse
import os

from prologue import HERE, lines

LINES = ["tutorial_Final/tut_01_u_obe", "prologue_Final/Tutorial_01_a_oneill", "prologue_Final/Tutorial_01_b_dr",
    "prologue_Final/Tutorial_01_c_oneill", "prologue_Final/Tutorial_01_d_dr", "prologue_Final/Tutorial_01_f_dr"]

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--dump", required=True)
    ap.add_argument("--content", default=os.path.join(os.path.dirname(HERE), "content"))
    args = ap.parse_args()
    lines(args.dump, args.content, LINES)
