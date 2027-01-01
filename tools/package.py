#!/usr/bin/env python3
"""Makes what players download: the code with everything it needs to build the game from their own copy of the original, and the small update of the code alone.

    .venv/bin/python tools/package.py --version 0.2.0 --out DIR [--only linux|windows|update]
    .venv/bin/python tools/package.py --version 0.2.0 --out DIR --only linux --load      # the same as payload-linux.tar.gz, for the setup with the window (installer/package.sh)

Nothing of the original is in it: the code is what git holds at HEAD, never what lies in the folder. The engine, Python, FFmpeg and the upscaler are fetched once into
~/.cache/sg1-release and checked against the sums below. BASE changes when one of them does; then an update alone will not do (tools/updates.py).
"""
import argparse
import hashlib
import io
import json
import os
import subprocess
import sys
import tarfile
import time
import urllib.request
import zipfile

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CODE = ["prototype", "tools", "decomp", "assets"]
PAPERS = ["README.md", "HOW-IT-WORKS.md", "docs", "CREDITS.md", "LICENSE.md"]
BASE = "1"
GODOT = "https://github.com/godotengine/godot/releases/download/4.8-stable/"
PYTHON = "https://github.com/astral-sh/python-build-standalone/releases/download/20261215/cpython-3.14.11%2B20261215-"
FFMPEG = "https://github.com/BtbN/FFmpeg-Builds/releases/download/autobuild-2026-11-30-12-45/ffmpeg-n9.1-7-gb19b76de55-"      # LGPL; they keep the last of each month
LARGER = "https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.5.0/realesrgan-ncnn-vulkan-20220424-"
SUMS = {      # what is fetched, with its sum: sha256, or sha512 for Godot (its SHA512-SUMS.txt)
    "linux": {"godot": (GODOT + "Godot_v4.8-stable_linux.x86_64.zip", "3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b"),
        "python": (PYTHON + "x86_64-unknown-linux-gnu-install_only_stripped.tar.gz", "af8720bd1e0d71d84f3da6cbf0d8ac93fc1bc381e868f173c880a3f134bd0b19"),
        "ffmpeg": (FFMPEG + "linux64-lgpl-9.1.tar.xz", "bf268ec74d429d326b1aabcce78012d463f383ada0a2d1c438f9343a753cb1d6"),
        "larger": (LARGER + "ubuntu.zip", "e5aa6eb131234b87c0c51f82b89390f5e3e642b7b70f2b9bbe95b6a285a40c96")},
    "windows": {"godot": (GODOT + "Godot_v4.8-stable_win64.exe.zip", "77434f7784af1cdec189904028a8ba1fe491c101d95eed480f9fe09d960eb33c06bd1115b03f5ad70a644315973b869296eb1cc9b8be45940b0acce4a0dd9b7a"),
        "python": (PYTHON + "x86_64-pc-windows-msvc-install_only_stripped.tar.gz", "2f672c11688b2da2978d8cdad544ae6b8260e015a913f0890b57855da0d7a69d"),
        "ffmpeg": (FFMPEG + "win64-lgpl-9.1.zip", "b6542fbb6d391bab3c52f77210e2403b3804b90241c3099f8497d8f4ca772536"),
        "larger": (LARGER + "windows.zip", "abc02804e17982a3be33675e4d471e91ea374e65b70167abc09e31acb412802d")},
}
WHEELS = {      # numpy, Pillow and SciPy, with PyPI's sums
    "linux": [
        ("https://files.pythonhosted.org/packages/00/45/c3eb639d9725fac8b7c9a3b349e654f3f7929b36e0d224337a8bd3c75373/numpy-2.6.0-cp314-cp314-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl", "36bd76d5de4638a9e9557e867de74853b309235e7fb4861a41ad8cc88b8c800a"),
        ("https://files.pythonhosted.org/packages/1d/f2/1371707ce438ba9a43f9d24089828494ec6f9396e28cd7903aa704dd6306/pillow-13.0.0-cp314-cp314-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl", "e91c2b1cbeae768c98752e67e717e283d68dae45717b41f2d91eaee648e37b7d"),
        ("https://files.pythonhosted.org/packages/6b/89/2a844506d49651e9aa1af6ef95b6bd8031cb1d5a4375edec6155037e04cf/scipy-1.18.1-cp314-cp314-manylinux_2_27_x86_64.manylinux_2_28_x86_64.whl", "ac0333bdf38309aa3dcbe7e3fa7ea29e7a2c37c6ea306a757b700ded8e4596ad"),
    ],
    "windows": [
        ("https://files.pythonhosted.org/packages/48/1d/aeee1f52708337ff427aefb5b69e9eb32f78c03cae4bfdaa6c3740fe0d0a/numpy-2.6.0-cp314-cp314-win_amd64.whl", "5b527e3b2b601d6c9cd38ff18bdc06c8a78f22d79f2c691044d0e21302c57774"),
        ("https://files.pythonhosted.org/packages/50/e2/7ad17747517e4c813dca78257d6bb593466f8231baf1384bc98d92745edb/pillow-13.0.0-cp314-cp314-win_amd64.whl", "f7cbb7a64e7ec664775195e4f81923bc8a93d9451b963f844e59118f63147a7a"),
        ("https://files.pythonhosted.org/packages/52/94/d73da0d28f16c45bb9b0a5691b91610b0275c5ef0eb5e43c87cf2dc1bf31/scipy-1.18.1-cp314-cp314-win_amd64.whl", "78a0d7c918e74a232394117160e7e3db503377572a45bcef8826e4ab8a35feba"),
    ],
}
CACHE = os.path.expanduser(os.environ.get("SG1_CACHE", "~/.cache/sg1-release"))
NAME = "AllianceReimagined"


# AllianceReimagined.sh opens the setup, where the player presses Play; with --play, or without a setup, the game itself. The setup lies beside it (payload.rs, keep) or came as a .deb.
START = b"""#!/bin/sh
cd "$(dirname "$(readlink -f "$0")")" || exit 1
setup="$PWD/AllianceReimagined-setup.AppImage"
[ -x "$setup" ] || setup=$(command -v alliance-reimagined-setup)
if [ -n "$setup" ]; then
	export APPIMAGELAUNCHER_DISABLE=1      # else it offers to move the setup out of this folder
	[ $# = 0 ] && exec "$setup" "--home=$PWD"
	export SG1_OPENER="$setup" SG1_OPENER_TO="--home=$PWD"
fi
[ "$1" = --play ] && shift
exec ./engine/Godot_v4.8-stable_linux.x86_64 --path prototype "$@"
"""


def code():
    """The files of the last commit, name -> (bytes, may be started)."""
    raw = subprocess.run(["git", "-C", HERE, "archive", "HEAD", *CODE, *PAPERS], check=True, stdout=subprocess.PIPE).stdout
    with tarfile.open(fileobj=io.BytesIO(raw)) as t:
        return {m.name: (t.extractfile(m).read(), bool(m.mode & 0o100)) for m in t if m.isfile()}


def update(files, version, out):
    to = os.path.join(out, "AllianceReimagined-update-%s.zip" % version)
    with zipfile.ZipFile(to, "w", zipfile.ZIP_DEFLATED) as z:
        for n, (data, _) in sorted(files.items()):
            if n.split("/")[0] in CODE:
                z.writestr(n, data)
        z.writestr("VERSION", version + "\n")
        z.writestr("BASE", BASE + "\n")
    return to


def digest(file, kind="sha256"):
    """hashlib.file_digest() is not there before Python 3.11."""
    h = hashlib.new(kind)
    with open(file, "rb") as f:
        while piece := f.read(1 << 20):
            h.update(piece)
    return h.hexdigest()


def fetched(url, known):
    to = os.path.join(CACHE, "fetched", url.rsplit("/", 1)[1])
    if not os.path.exists(to):
        os.makedirs(os.path.dirname(to), exist_ok=True)
        print("fetching", url, flush=True)
        urllib.request.urlretrieve(url, to + ".part")
        os.replace(to + ".part", to)
    if digest(to, "sha512" if len(known) == 128 else "sha256") != known:
        sys.exit(to + " is not what it should be")
    return to


def inside(file):
    """What an archive holds: name, bytes, may be started; links as what they point to."""
    if file.endswith((".zip", ".whl")):
        with zipfile.ZipFile(file) as z:
            for i in z.infolist():
                if not i.is_dir():
                    yield i.filename, z.read(i), bool(i.external_attr >> 16 & 0o100)
    else:
        with tarfile.open(file) as t:
            for m in t:
                if m.isfile() or m.issym() or m.islnk():
                    f = t.extractfile(m)
                    if f:
                        yield m.name, f.read(), bool(m.mode & 0o100)


def whole(files, version, system, out, load=False):
    """The code with the engine, Python, FFmpeg and the upscaler, in one folder to unpack and start."""
    win, get, all_ = system == "windows", SUMS[system], dict(files)
    all_["VERSION"], all_["BASE"] = ((x + "\n").encode() for x in (version, BASE))
    all_ = {k: v if isinstance(v, tuple) else (v, False) for k, v in all_.items()}
    for n, data, _ in inside(fetched(*get["godot"])):
        all_["engine/" + n] = data, True
    for n, data, x in inside(fetched(*get["python"])):
        if "/test/" not in n and "/idlelib/" not in n and "/tcl" not in n and "/tk" not in n:
            all_[n] = data, x                                 # it begins with python/ already
    packages = "python/Lib/site-packages/" if win else "python/lib/python3.14/site-packages/"
    for w in WHEELS[system]:
        for n, data, x in inside(fetched(*w)):
            if "/tests/" not in n:
                all_[packages + n] = data, x
    for n, data, _ in inside(fetched(*get["ffmpeg"])):
        if n.rsplit("/", 1)[-1] in ("ffmpeg", "ffmpeg.exe"):
            all_["engine/" + n.rsplit("/", 1)[-1]] = data, True
        elif n.endswith("LICENSE.txt"):
            all_["engine/FFMPEG-LICENSE.txt"] = data, False
    for n, data, _ in inside(fetched(*get["larger"])):
        if "x4plus." in n or "/" not in n and (n.endswith((".exe", "vcomp140.dll")) or n == "realesrgan-ncnn-vulkan"):      # the one model we use
            all_["engine/upscaler/" + n] = data, "models/" not in n
    if win:
        all_[NAME + ".bat"] = b'@echo off\r\nif exist "%~dp0AllianceReimagined.exe" if "%~1"=="" start "" "%~dp0AllianceReimagined.exe" & exit /b\r\nstart "" "%~dp0engine\\Godot_v4.8-stable_win64.exe" --path "%~dp0prototype" %*\r\n', True
    else:
        all_[NAME + ".sh"] = START, True
    # For who built the game with the window and wants it in RecompLauncher too: there the folder can be added as it is. The file of the downloads is installer/recomplauncher.json.
    # It only takes a folder with a program at its top. On Windows that is AllianceReimagined.exe, which the setup puts there (payload.rs, starter).
    all_["recomplauncher.json"] = json.dumps({"$schema": "https://recomplauncher.com/schema/recomplauncher.json", "format": 1, "name": "Stargate SG-1: Alliance Reimagined",
        "start": {"program": [NAME + (".exe" if win else ".sh")], "args": ["--play"], "opens": "game"}}, indent=2).encode() + b"\n", False
    to = os.path.join(out, "payload-%s.tar.gz" % system if load else "%s-%s-%s" % (NAME, version, "windows.zip" if win else "linux.tar.gz"))
    if win and not load:
        with zipfile.ZipFile(to, "w", zipfile.ZIP_DEFLATED) as z:
            for n, (data, _) in sorted(all_.items()):
                z.writestr(NAME + "/" + n, data)
    else:
        with tarfile.open(to, "w:gz", compresslevel=6) as t:
            for n, (data, x) in sorted(all_.items()):
                i = tarfile.TarInfo(NAME + "/" + n)
                i.size, i.mode, i.mtime = len(data), 0o755 if x else 0o644, int(time.time())
                t.addfile(i, io.BytesIO(data))
    return to


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--version", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", choices=["update", "linux", "windows"])
    ap.add_argument("--load", action="store_true", help="for the setup: always a .tar.gz, named payload-SYSTEM")
    args = ap.parse_args()
    os.makedirs(args.out, exist_ok=True)
    files = code()
    for what in [args.only] if args.only else ["update", "linux", "windows"]:
        made = update(files, args.version, args.out) if what == "update" else whole(files, args.version, what, args.out, args.load)
        print("%s  %.1f MB  sha256:%s" % (made, os.path.getsize(made) / 1e6, digest(made)), flush=True)


if __name__ == "__main__":
    main()
