#!/usr/bin/env python3
"""Looks for a newer release on GitHub and puts it in place; the game's menu calls it (prototype/update.gd).

    python tools/updates.py check                 # one line of JSON: {"kind": "new", "version", "text", "bytes"} or {"kind": "none"}
    python tools/updates.py install VERSION       # loads that release, checks its sum, exchanges the code

An update is a small .zip with the code alone (tools/package.py makes it): what was built stays, and tools/build.py then only runs the steps whose tools changed.
If a release needs another engine or other Python packages, its BASE differs from ours, and the whole download is needed: that is said, not done.
Nothing is touched in a git checkout. SG1_RELEASES names another list of releases, for tests.
"""
import hashlib
import json
import os
import re
import sys
import tempfile
import urllib.request
import zipfile

import trust                                               # noqa: before anything is fetched

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIST = os.environ.get("SG1_RELEASES", "https://api.github.com/repos/jkoehler11/sg1-reimagined/releases?per_page=20")
PARTS = ["prototype", "tools", "decomp", "assets", "VERSION", "BASE"]      # what an update may exchange, and nothing else
LARGEST = 400 << 20


def say(kind, **more):
    print(json.dumps(dict(kind=kind, **more)), flush=True)


def number(text):
    m = re.fullmatch(r"v?(\d+)\.(\d+)\.(\d+)", text.strip())
    return tuple(int(x) for x in m.groups()) if m else None


def read(name):
    with open(os.path.join(HERE, name)) as f:
        return f.read().strip()


def ask(url, wait):
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "AllianceReimagined"}), timeout=wait)


def newest():
    """The newest finished release above ours that has an update with a sum."""
    best, found = number(read("VERSION")), None
    with ask(LIST, 5) as r:
        for x in json.load(r):
            n = number(x["tag_name"])
            if x["draft"] or x["prerelease"] or not n or n <= best:
                continue
            for a in x["assets"]:
                if a["name"] == "AllianceReimagined-update-%d.%d.%d.zip" % n and re.fullmatch("sha256:[0-9a-f]{64}", a.get("digest") or ""):
                    best, found = n, (x, a)
    return found


def exchange(new, old):
    """What is in the folders, not the folders: the game that asked for this runs in prototype/, and Windows would not let go of it."""
    todo = []
    for p in PARTS:
        if os.path.isdir(os.path.join(new, p)):
            os.makedirs(os.path.join(HERE, p), exist_ok=True)
            names = set(os.listdir(os.path.join(HERE, p))) - {".godot", "__pycache__"} | set(os.listdir(os.path.join(new, p)))
            todo += [os.path.join(p, n) for n in sorted(names)]
        else:
            todo.append(p)
    done = []
    try:
        for p in todo:
            here, was, will = (os.path.join(d, p) for d in (HERE, old, new))
            os.makedirs(os.path.dirname(was), exist_ok=True)
            if os.path.lexists(here):
                os.rename(here, was)
                done.append((was, here))
            if os.path.lexists(will):
                os.rename(will, here)
                done.append((here, will))
    except OSError:                                           # half new and half old would not start: all back
        for there, back in reversed(done):
            os.rename(there, back)
        raise


def install(version):
    found = newest()
    if not found or number(found[0]["tag_name"]) != number(version):
        raise ValueError("That release is not there any more.")
    a = found[1]
    with tempfile.TemporaryDirectory(dir=HERE, prefix=".update-") as t:      # beside the rest, so that moving is only renaming
        file, new, old = (os.path.join(t, x) for x in ("update.zip", "new", "old"))
        sum_, have = hashlib.sha256(), 0
        with ask(a["browser_download_url"], 30) as r, open(file, "wb") as f:
            while part := r.read(1 << 18):
                have += len(part)
                if have > min(a["size"], LARGEST):
                    raise ValueError("The download is larger than it should be.")
                sum_.update(part)
                f.write(part)
                say("loading", share=round(have / a["size"], 3))
        if "sha256:" + sum_.hexdigest() != a["digest"]:
            raise ValueError("The download is damaged. Nothing was changed.")
        with zipfile.ZipFile(file) as z:
            for n in z.namelist():
                if "\\" in n or ":" in n or n.startswith("/") or ".." in n.split("/") or n.split("/")[0] not in PARTS:
                    raise ValueError("The download holds something that does not belong there. Nothing was changed.")
            z.extractall(new)
        if any(not os.path.exists(os.path.join(new, p)) for p in PARTS):
            raise ValueError("The download is not complete. Nothing was changed.")
        with open(os.path.join(new, "BASE")) as f:
            if f.read().strip() != read("BASE"):
                raise ValueError("This version needs the whole download from the project's page. What was built can stay: move the folder content into the new one.")
        exchange(new, old)
    say("installed", version=version)


def main():
    if os.path.exists(os.path.join(HERE, ".git")) or not os.path.exists(os.path.join(HERE, "VERSION")):
        say("none", text="not an installed copy")
        return
    try:
        if sys.argv[1:2] == ["install"]:
            install(sys.argv[2])
        else:
            found = newest()
            if found:
                say("new", version=found[0]["tag_name"], text=(found[0].get("body") or "")[:3000], bytes=found[1]["size"])
            else:
                say("none")
    except Exception as e:                                    # no network is no reason to trouble a player: the menu shows this only while installing
        say("failed", text=str(e))
        sys.exit(1)


if __name__ == "__main__":
    main()
