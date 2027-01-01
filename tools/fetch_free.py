#!/usr/bin/env python3
"""Scanned surfaces and plants from Poly Haven (polyhaven.com), which gives them away under CC0: into content/free/raw.

    python3 tools/fetch_free.py        and then        prototype/bake-free.sh
    python3 tools/fetch_free.py --fine and then        prototype/pack-pictures.sh        the surfaces once more, 4096 wide, and the plants'
                                                                                         pictures, 4096 or for small ones 2048 wide (needs the first)

What is there already and whole is kept. Every file is checked against the sum the library names.
"""
import hashlib
import json
import os
import posixpath
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

import trust                                               # noqa: before anything is fetched

SURFACES = ["lichen_rock", "rock_face_03", "forrest_ground_01", "brown_mud_leaves_01", "mossy_rock", "rock_boulder_dry", "palm_bark", "concrete_wall_006",
            "stretch_poplin", "rusty_painted_metal", "green_metal_rust", "fabric_leather_01", "leather_white", "rubberized_track",
            "mud_forest", "rocky_trail", "forest_leaves_03", "rocks_ground_08", "dirty_carpet"]
PLANTS = ["fern_02", "anthurium_botany_01", "calathea_orbifolia_01", "weed_plant_02", "shrub_03", "shrub_04", "nettle_plant", "pachira_aquatica_01",
          "shrub_sorrel_01", "dry_branches_medium_01", "rock_moss_set_02",
          "rock_moss_set_01", "bark_debris_01", "dead_tree_trunk", "tree_stump_01",
          "jacaranda_tree", "shrub_02"]
SMALL = ["calathea_orbifolia_01", "nettle_plant", "shrub_02", "shrub_03", "shrub_04", "shrub_sorrel_01", "weed_plant_02", "jacaranda_tree_leaves"]      # 2048 is enough
UNSEEN = ["jacaranda_tree_branches"]
ENOUGH = ["stretch_poplin", "fabric_leather_01", "leather_white", "rubberized_track", "dirty_carpet"]      # as in scans.gd: 2048 is enough for these too
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "content", "free", "raw")


def get(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "asset-fetcher/1.0"}), timeout=90) as r:
        return r.read()


def keep(entry, path):
    if os.path.exists(path) and hashlib.md5(open(path, "rb").read()).hexdigest() == entry["md5"]:
        return 0
    data = get(entry["url"])
    if hashlib.md5(data).hexdigest() != entry["md5"]:
        raise SystemExit("damaged on the way: " + entry["url"])
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as fh:
        fh.write(data)
    return len(data)


def skins(n, files):
    """The large pictures of a plant: content/free/leaf4/MATERIAL/diff.jpg and so on."""
    d = json.load(open(os.path.join(OUT, n, n + ".gltf")))
    uri = lambda t: d["images"][d["textures"][t["index"]]["source"]]["uri"]
    for m in d["materials"]:
        name, base = m["name"], m["pbrMetallicRoughness"]
        if name in UNSEEN:
            continue
        size = "2k" if name in SMALL else "4k"
        every = files["gltf"][size]["gltf"]["include"]
        for t, end in ((base["baseColorTexture"], "diff"), (m["normalTexture"], "nor"), (base["metallicRoughnessTexture"], "arm")):
            yield every[uri(t).replace("_1k.", "_%s." % size)], os.path.join(OUT, "..", "leaf4", name, end + ".jpg")
        for kind in files:
            if "alpha" in kind.lower() and (len(d["materials"]) == 1 or kind.split("_")[0].lower() in name):
                yield files[kind][size]["png"], os.path.join(OUT, "..", "leaf4", name, "alpha.png")


def main():
    jobs, fine = [], "--fine" in sys.argv
    with ThreadPoolExecutor(8) as pool:
        lists = dict(zip(SURFACES + PLANTS, pool.map(lambda n: json.loads(get("https://api.polyhaven.com/files/" + n)), SURFACES + PLANTS)))
        for n in SURFACES:
            if fine and n in ENOUGH:
                continue
            for kind, end in (("Diffuse", "diff"), ("nor_gl", "nor"), ("arm", "arm"), ("Displacement", "disp")):
                jobs.append((lists[n][kind]["4k" if fine else "2k"]["jpg"], os.path.join(OUT + "4" * fine, n, end + ".jpg")))
        for n in PLANTS if fine else []:
            jobs += skins(n, lists[n])
        for n in [] if fine else PLANTS:
            whole = lists[n]["gltf"]["1k"]["gltf"]
            jobs.append((whole, os.path.join(OUT, n, n + ".gltf")))
            jobs += [(v, os.path.join(OUT, n, posixpath.normpath("/" + k).lstrip("/"))) for k, v in whole["include"].items()]
            for kind in lists[n]:                              # what is see-through comes by itself
                if "alpha" in kind.lower() or "opacity" in kind.lower():
                    jobs.append((lists[n][kind]["1k"]["png"], os.path.join(OUT, n, "alpha_%s.png" % kind)))
        sizes = list(pool.map(lambda j: keep(*j), jobs))
    print("%d files, %d new, %.0f MB fetched" % (len(jobs), sum(s > 0 for s in sizes), sum(sizes) / 2**20))


if __name__ == "__main__":
    main()
