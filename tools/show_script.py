#!/usr/bin/env python3
"""The script of an exported map, short: show_script.py content/MAP/actors.json [words to look for]"""
import json
import sys

HIDE = {"Level", "Region", "PhysicsVolume", "Base", "HiddenList", "PathList", "nextNavigationPoint", "visitedWeight", "Rotation", "DrawScale", "ColLocation",
        "bHidden", "Actions", "MainScale", "PostScale", "Touching", "RelativeLocation", "RelativeRotation", "DrawScale3D", "StaticMeshInstance", "Skins",
        "bBlockZeroExtentTraces", "bBlockNonZeroExtentTraces", "SoundOcclusion", "Group", "AttachTag", "TransientSoundRadius"}


def short(p):
    out = []
    for k, v in p.items():
        if k in HIDE:
            continue
        if isinstance(v, list) and v and all(isinstance(x, float) for x in v):
            v = [round(x) for x in v]
        elif isinstance(v, str) and "'" in v:
            v = v.split("'")[1] if v.count("'") == 2 else v
        out.append("%s=%s" % (k, str(v)[:110]))
    return " ".join(out)


def main():
    actors = json.load(open(sys.argv[1]))["actors"]
    by = {a["name"]: a for a in actors}
    want = sys.argv[2:] or ["Script", "Trigger", "counter", "Objective", "Spawner", "PlayerStart", "SceneManager", "Sequence", "Vehicle", "Timer"]
    for a in actors:
        if any(w.lower() in a["class"].lower() for w in want) and not a["class"].startswith(("ACTION", "Action", "SubAction")):
            print("%s %s: %s" % (a["class"], a["name"], short(a["properties"])))
            for r in a["properties"].get("Actions") or ():
                b = by.get(r.split("'")[1]) if isinstance(r, str) else None
                if b:
                    print("    %s %s" % (b["class"].replace("ACTION_", "").replace("Action_", ""), short(b["properties"])))


if __name__ == "__main__":
    main()
