#!/usr/bin/env python3
"""The sounds an exported map asks for, as plain PCM: content/sounds/NAME.wav, and what is said into content/speech/NAME.wav.

    python3 tools/export_sounds.py --dump GAME_DIR --bank DIR content/MAP/actors.json ... [--also NAME,NAME]

BANK is what `sound-export.py` of the decompilation wrote. Needs ffmpeg. Files that are there already are kept.
"""
import argparse
import array
import math
import wave
import json
import os
import re
import subprocess
from concurrent.futures import ThreadPoolExecutor


def loudest(path):
    """How loud the loudest tenth of a second is, in dB below full: the game brings all sounds to one loudness by it."""
    with wave.open(path) as w:
        rate, ch = w.getframerate(), w.getnchannels()
        a = array.array("h", w.readframes(w.getnframes()))
    n = max(rate * ch // 10, 1)
    best = max((sum(x * x for x in a[i:i + n:3]) / max(len(a[i:i + n:3]), 1) for i in range(0, max(len(a) - n // 2, 1), n)), default=0)
    return round(10 * math.log10(max(best, 1) / 32768.0 ** 2), 1)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("maps", nargs="+")
    ap.add_argument("--dump", required=True)
    ap.add_argument("--bank", required=True)
    ap.add_argument("--also", default="")
    ap.add_argument("--out", default="content")
    args = ap.parse_args()
    bank, speech, packed = {}, {}, {}
    for top, into in ((args.bank, bank), (os.path.join(args.dump, "Speech"), speech)):
        for d, inside, files in os.walk(top):
            inside.sort(key=str.lower)                         # the same order on every computer: some names are in several packages
            for f in sorted(files):
                if f.lower().endswith(".wav"):
                    name = os.path.splitext(f)[0].lower()
                    into[name] = os.path.join(d, f)
                    packed[os.path.basename(d).lower().removeprefix("sounds_"), name] = os.path.join(d, f)
    want, said = {x.lower() for x in args.also.split(",") if x}, set()
    spelled = {x.lower(): x for x in args.also.split(",") if x and not x.endswith("*")}      # the game asks for these as they are written there
    named = {}
    for path in args.maps:
        text = open(path, encoding="utf-8").read()
        for x in re.findall(r"Sound'([^']+)'", text):
            x = x.lower().split(".")
            want.add(x[-1])
            if (x[0], x[-1]) in packed and x[-1] not in named:     # the package the map means, where several have the name
                named[x[-1]] = packed[x[0], x[-1]]
        said.update(a["properties"].get("DialogueName", "").lower() for a in json.loads(text)["actors"] if a["class"].lower() == "action_talk")
    for x in [x for x in want if x.endswith("*")]:             # a name with a star at its end: all that begin so
        want.remove(x)
        want.update(k for k in bank if k.startswith(x[:-1]))
    jobs, missing = [], []
    bank.update(named)
    for names, source, folder in ((want, bank, "sounds"), (said - {""}, speech, "speech")):
        os.makedirs(os.path.join(args.out, folder), exist_ok=True)
        for n in sorted(names):
            path = source.get(n) or next((p for k, p in source.items() if k.endswith("." + n)), None)
            to = os.path.join(args.out, folder, spelled.get(n, n) + ".wav")
            if not path:
                missing.append(n)
            elif not os.path.exists(to):
                jobs.append((path, to))

    def make(job):
        code = subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", job[0], "-c:a", "pcm_s16le", "-f", "wav", job[1] + ".part"], capture_output=True, stdin=subprocess.DEVNULL).returncode
        if not code:
            os.replace(job[1] + ".part", job[1])                       # half a sound would be taken for a whole one the next time
        return code
    with ThreadPoolExecutor(4) as pool:
        bad = [j[1] for j, code in zip(jobs, pool.map(make, jobs)) if code]
    levels = {}
    for folder in ("sounds", "speech"):
        files = [f for f in os.listdir(os.path.join(args.out, folder)) if f.endswith(".wav")]
        for f in files:
            levels[folder + "/" + f[:-4]] = loudest(os.path.join(args.out, folder, f))
    to = os.path.join(args.out, "loudness.json")                       # beside it and moved into place: in a working copy it may be a link to the game's own
    with open(to + ".new", "w") as f:
        json.dump(levels, f, indent=0, sort_keys=True)
    os.replace(to + ".new", to)
    print("%d made, %d not to be found: %s; %d that ffmpeg refused" % (len(jobs) - len(bad), len(missing), ", ".join(missing[:12]), len(bad)))


if __name__ == "__main__":
    main()
