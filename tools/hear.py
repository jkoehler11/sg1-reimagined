#!/usr/bin/env python3
"""The captions of what the original recorded without a text for it: a speech recogniser on this computer listens to the recordings in content/speech.

    .venv/bin/python tools/hear.py [--model small.en] [--threads 8]

captions.json names the recordings (briefing.py, prologue.py, sos.py and talks.py put them there), and what has no words yet is heard. Nothing leaves this computer. The first time
it loads the recogniser faster-whisper into engine/hear and its model from huggingface.co, both checked against their sums. SPELT puts
the names right that are always heard alike; others can come out wrong. content/words.json, {recording: words}, goes before what is heard: for corrections by hand, which stay on this computer.
Stopped half way, it goes on from there.
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys

import fetch

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
from briefing import RATE, keep, samples

NAMES = "Stargate SG-1: General O'Neill, Carter, Daniel Jackson, Teal'c, Thor, the Asgard, Goa'uld, Jaffa, naquadah, the Ancients, Anubis."
TOKENS = {"tokenizer.json": "929c5252409436dce1b38a75d1abbcb5e132d170d8e324e4e04ed915fa2d22df", "vocabulary.txt": "ff77588746d3a2595d32ab5b69ffd7b95ce2441ac57533cb66fc3eb575a115cf"}
# How it writes names that it does not know, and how they are spelt.
SPELT = [(re.compile(r"\b(?:%s)\b" % heard), right) for heard, right in (
    ("Hawken|Harkon|Harken|Haken|Hawk and", "Haaken"), ("Colder|Calder", "Coulder"), ("Ritu", "Reetou"), ("Keb|Ceb|Kev|Cab", "Kheb"), ("Tokra", "Tok'ra"), ("Seiler", "Siler"),
    ("Sheevu", "Shifu"), ("St(?:ie|ee|ei)[pn]?(?:n?bergen|ergen)", "Steenburgen"), ("Naquadra|naquadra", "naquadria"), ("pussy", "cat"))]
MODELS = {      # version, and the sum of each file
    "small.en": ("d1d751a5f8271d482d14ca55d9e2deeebbae577f", {"config.json": "666a9605530ac1f61fa8177f3702b4dacec9966749e42610839fcc32661d5fae",
        "model.bin": "62b2a45b05ee59acb4a5341b33ee35e041395d378d418a18acfe4c9e768ee37a", **TOKENS}),
    "medium.en": ("a29b04bd15381511a9af671baec01072039215e3", {"config.json": "4a1848ebabe7938d9797c15a2e8e4ce1d36e6fd4a43d096ae5955257c67c7962",
        "model.bin": "11b220779aea4c6f3ce9d2549c8a95ea869ed84066864b999531ef53e594fe5b", **TOKENS}),
}


def recogniser(name):
    """The folder of the model; loads it and the program when they are not there."""
    to = os.path.join(HERE, "engine", "hear")
    if not os.path.exists(os.path.join(to, "faster_whisper")):
        subprocess.run([sys.executable, "-m", "pip", "install", "--quiet", "--retries", "10", "--timeout", "60", "--disable-pip-version-check", "--no-deps", "--only-binary", ":all:", "--require-hashes", "--upgrade",
                        "--target", to, "-r", os.path.join(HERE, "tools/hear.txt")], check=True)
    folder, (version, files) = os.path.join(to, "models", name), MODELS[name]
    os.makedirs(folder, exist_ok=True)
    for f, known in files.items():
        file = os.path.join(folder, f)
        if os.path.exists(file):
            continue
        fetch.file("https://huggingface.co/Systran/faster-whisper-%s/resolve/%s/%s" % (name, version, f), file + ".new")
        with open(file + ".new", "rb") as fh:
            if hashlib.file_digest(fh, "sha256").hexdigest() != known:
                sys.exit("%s of the speech model is not what it should be" % f)
        os.replace(file + ".new", file)
    return folder


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--content", default=os.path.join(HERE, "content"))
    ap.add_argument("--model", choices=sorted(MODELS), default="small.en")
    ap.add_argument("--threads", type=int, default=max(2, min(8, (os.cpu_count() or 4) // 2)))
    args = ap.parse_args()
    file, mine = os.path.join(args.content, "captions.json"), os.path.join(args.content, "words.json")
    with open(file, encoding="utf-8") as fh:
        words = json.load(fh)
    if os.path.exists(mine):
        with open(mine, encoding="utf-8") as fh:
            words.update({k: v for k, v in json.load(fh).items() if k in words})
    todo = [n for n in sorted(words) if not words[n]]
    if todo:
        folder = recogniser(args.model)
        sys.path.insert(0, os.path.join(HERE, "engine", "hear"))      # only now: Python remembers a folder that was not there
        from faster_whisper import WhisperModel
        ear = WhisperModel(folder, device="cpu", compute_type="int8", cpu_threads=args.threads)
    for k, n in enumerate(todo):
        a = samples(os.path.join(args.content, "speech", n + ".wav"), RATE)
        parts = ear.transcribe(a, language="en", beam_size=5, initial_prompt=NAMES, condition_on_previous_text=False)[0]
        said = "".join(p.text for p in parts).strip()
        for heard, right in SPELT:
            said = heard.sub(right, said)
        words[n] = said if not said or said[-1] in ".?!" else said.rstrip(",") + "..."
        print("%d of %d: %s  %s" % (k + 1, len(todo), n, words[n]), flush=True)
        if k % 10 == 9:
            keep(words, file, indent=1, ensure_ascii=False)
    keep(words, file, indent=1, ensure_ascii=False)
    print("%d heard, %d without words" % (len(todo), sum(not w for w in words.values())))


if __name__ == "__main__":
    main()
