#!/usr/bin/env python3
"""A character of the game with chosen animations and its pictures in one glTF.

    python3 tools/export_character.py --decomp REPO --dump GAME_DIR --mesh PACKAGE.NAME [--set PACKAGE.NAME --moves a,b,c] --out FILE.glb

Bones are matched by name, without case. A set that only turns bones (the crew's) takes their positions from the mesh.
"""
import argparse
import json
import os
import re
import struct
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import export_level  # noqa: E402


def only(dump, package, into):
    """A game directory with one package in it, so that the exporters of the decompilation read no other."""
    os.makedirs(os.path.join(into, "Animations"), exist_ok=True)
    folder = os.path.join(dump, "Animations")
    name = next(f for f in os.listdir(folder) if f.lower() == package.lower() + ".ukx")
    there, here = os.path.join(os.path.abspath(folder), name), os.path.join(into, "Animations", name)
    for way in (os.symlink, os.link, shutil.copyfile):        # Windows lets few people link, and a hard link needs the same disk
        try:
            way(there, here)
            break
        except OSError:
            continue
    return into


def run(repo, tool, *args):
    done = subprocess.run([sys.executable, os.path.join(repo, "tools", tool), *args], capture_output=True, text=True)
    if done.returncode:
        raise SystemExit("%s: %s" % (tool, (done.stdout + done.stderr)[-800:]))


def found(folder, name):
    for d, _, files in os.walk(folder):
        for f in files:
            if f.lower() == name.lower() + ".gltf":
                return os.path.join(d, f)
    raise SystemExit("no %s" % name)


def read(path):
    with open(path, encoding="utf-8") as fh:
        doc = json.load(fh)
    with open(os.path.join(os.path.dirname(path), doc["buffers"][0]["uri"]), "rb") as fh:
        return doc, bytearray(fh.read())


def add_view(doc, blob, data, **more):
    blob.extend(bytes(-len(blob) % 4))
    doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), **more})
    blob.extend(data)
    return len(doc["bufferViews"]) - 1


def moves(doc, blob, path, wanted):
    """Puts the wanted sequences of a set on the bones of `doc`."""
    source, data = read(path)
    bones = {n["name"].lower(): i for i, n in enumerate(doc["nodes"])}
    low = {a["name"].lower(): a for a in source["animations"]}
    missing = [w for w in wanted if w.lower() not in low]
    if missing:
        raise SystemExit("not in the set: %s" % ", ".join(missing))
    copied, lost = {}, set()

    def copy(i):
        if i not in copied:
            a = dict(source["accessors"][i])
            v = source["bufferViews"][a["bufferView"]]
            a["bufferView"] = add_view(doc, blob, data[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]])
            doc["accessors"].append(a)
            copied[i] = len(doc["accessors"]) - 1
        return copied[i]
    for w in wanted:
        a, channels, samplers = low[w.lower()], [], []
        for c in a["channels"]:
            bone = source["nodes"][c["target"]["node"]]["name"].lower()
            if bone not in bones:                          # the staff of the first-person view calls the right arm by other names
                bone = re.sub("^standardhumanrarm(?=collarbone|palm|2)|^standardhumanrarm1$", lambda m: "standardhumanrarm1" + ("10" if m[0][-1] == "1" else ""), bone)
            if bone not in bones:
                lost.add(bone)
                continue
            s = a["samplers"][c["sampler"]]
            samplers.append({**s, "input": copy(s["input"]), "output": copy(s["output"])})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": bones[bone], "path": c["target"]["path"]}})
        doc.setdefault("animations", []).append({"name": w, "channels": channels, "samplers": samplers})
    return lost


def dress(doc, blob, game, package, name):
    """Gives the materials their base pictures, inside the file."""
    pkg = game.package(next(p for p in game.places[package.lower()] if p.lower().endswith(".ukx")))
    e = next(e for e in pkg.exports if pkg.class_name_of(e) == "SkeletalMesh" and pkg.name(e["name"]).lower() == name.lower())
    refs = [m["ref"] for m in game.data.read(pkg, e)["materials"]]
    with tempfile.TemporaryDirectory() as folder:
        scene = export_level.Scene(game, folder)
        doc["images"], doc["textures"], place = [], [], {}
        for m in doc["materials"]:
            slot = int(m["name"].split()[0][4:])
            made = scene.materials[scene.material(pkg, refs[slot] if slot < len(refs) else 0)[0]]
            m["pbrMetallicRoughness"] = {"metallicFactor": 0, "roughnessFactor": 0.85}
            if "invisible" in m["name"].lower():
                m["pbrMetallicRoughness"]["baseColorFactor"], m["alphaMode"] = [0, 0, 0, 0], "BLEND"
                continue
            base = made["pbrMetallicRoughness"].get("baseColorTexture")
            if not base:
                continue
            for number in [base["index"]] + ([made["normalTexture"]["index"]] if "normalTexture" in made else []):
                if number not in place:
                    uri = scene.images[number]["uri"]
                    with open(os.path.join(folder, uri), "rb") as fh:
                        doc["images"].append({"name": os.path.basename(uri)[:-4], "bufferView": add_view(doc, blob, fh.read()), "mimeType": "image/png"})
                    doc["textures"].append({"source": len(doc["images"]) - 1})
                    place[number] = len(doc["textures"]) - 1
            m["pbrMetallicRoughness"]["baseColorTexture"] = {"index": place[base["index"]]}
            if "normalTexture" in made:
                m["normalTexture"] = {"index": place[made["normalTexture"]["index"]]}
            if made.get("alphaMode") == "MASK":
                m["alphaMode"] = "MASK"


def write(doc, blob, path):
    doc["buffers"] = [{"byteLength": len(blob)}]
    doc = {k: v for k, v in doc.items() if v != []}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob = bytes(blob) + bytes(-len(blob) % 4)
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(struct.pack("<4s2I", b"glTF", 2, 28 + len(text) + len(blob)))
        fh.write(struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--decomp", required=True)
    ap.add_argument("--dump", required=True)
    ap.add_argument("--mesh", required=True, help="PACKAGE.NAME")
    ap.add_argument("--set", help="PACKAGE.NAME of the animations")
    ap.add_argument("--moves", default="", help="names of sequences")
    ap.add_argument("--out", required=True)
    args = ap.parse_args()
    repo = os.path.expanduser(args.decomp)
    package, name = args.mesh.split(".")
    with tempfile.TemporaryDirectory() as work:
        run(repo, "skeletal-mesh.py", "--dump", args.dump, "--export", os.path.join(work, "mesh"), "--package", package)
        doc, blob = read(found(os.path.join(work, "mesh"), name))
        lost = set()
        if args.set:
            source, title = args.set.split(".")
            run(repo, "animation-export.py", "--dump", only(args.dump, source, os.path.join(work, "game")), "--out", os.path.join(work, "set"))
            lost = moves(doc, blob, found(os.path.join(work, "set"), title), [m for m in args.moves.split(",") if m])
        dress(doc, blob, export_level.Game(repo, args.dump), package, name)
    write(doc, blob, args.out)
    print("%s: %d bones, %d sequences, %d pictures, %.1f MB%s" % (args.out, len(doc["skins"][0]["joints"]), len(doc.get("animations", ())),
          len(doc["images"]), len(blob) / 2**20, "; bones of the set the mesh does not have: " + ", ".join(sorted(lost)) if lost else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
