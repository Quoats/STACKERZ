"""Adds "The King's Coop" to World 1-1: a 3D portal partway through the level (cell 72, 12) into the level's own
3D section, a little meadow island where King Clucksworth waits in a boss arena (beat him: his chick pet). Its
exit pipe, outside the arena by the Start, brings everyone back out of the portal. Skips the level if it already
has the section. --dry only prints.
"""
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PATH = os.path.join(ROOT, "levels", "w1_1.json")
DRY = "--dry" in sys.argv


def coop():
    w, d = 20, 18
    height, ground = [], []
    for z in range(d):
        hrow, grow = "", ""
        for x in range(w):
            edge = x == 0 or z == 0 or x == w - 1 or z == d - 1
            grow += "." if edge else ("p" if (x == 10 and z >= 12) or (z == 15 and 10 <= x <= 14) else
                                     ("f" if (x + z) % 7 == 0 and z > 12 else "g"))
            hrow += "1" if (not edge and (x <= 2 or x >= w - 3)) else "0"   # a low rise round the sides
        height.append(hrow)
        ground.append(grow)
    props = [{"type": "tree", "cell": [2, 14]}, {"type": "tree", "cell": [17, 13]}, {"type": "bush", "cell": [3, 16]},
             {"type": "fence", "cell": [6, 13]}, {"type": "fence", "cell": [7, 13]}, {"type": "fence", "cell": [12, 13]},
             {"type": "fence", "cell": [13, 13]}, {"type": "lamp", "cell": [8, 15]},
             {"type": "sign", "cell": [12, 16], "text": "The King's Coop: mind the King!"}]
    entities = [
        {"type": "arena", "cell": [10, 7], "elevation": 0, "w": 14, "h": 10, "channel": 9, "fit": False},
        {"type": "boss_chicken", "cell": [10, 6], "elevation": 0, "channel": 9, "hp": 6},
        {"type": "coin", "cell": [5, 15], "elevation": 0}, {"type": "coin", "cell": [6, 15], "elevation": 0},
        {"type": "coin", "cell": [15, 14], "elevation": 0},
    ]
    return {"format": 1, "name": "The King's Coop", "theme": "meadow", "size": [w, d], "height": height,
            "ground": ground, "nodes": [{"id": "start", "type": "start", "cell": [10, 16]},
                                        {"id": "exit", "type": "pipe", "cell": [14, 16], "portal": ""}],
            "paths": [["start", "exit"]], "props": props, "entities": entities}


def fmt_map(m):  # (MapData.format's layout, indented into the level file)
    lines = ['{', '  "format": 1, "name": %s, "theme": %s, "size": %s,' % (json.dumps(m["name"]), json.dumps(m["theme"]),
                                                                           json.dumps(m["size"]))]
    for k in ("height", "ground"):
        lines.append('  "%s": [' % k)
        lines.append(",\n".join("    " + json.dumps(r) for r in m[k]))
        lines.append("  ],")
    for i, k in enumerate(("nodes", "paths", "props", "entities")):
        lines.append('  "%s": [' % k)
        lines.append(",\n".join("    " + json.dumps(v) for v in m[k]))
        lines.append("  ]" + ("," if i < 3 else ""))
    lines.append("}")
    return "\n".join(lines)


def main():
    d = json.load(open(PATH, encoding="utf-8"))
    if "coop" in d.get("sections", {}):
        print("w1_1 already has the King's Coop")
        return
    d.setdefault("sections", {})["coop"] = coop()
    d["entities"].append({"type": "portal3d", "x": 72, "y": 12, "id": "coop", "section": "coop", "look": "portal"})
    out = "{\n"
    out += '  "format": 2, "name": %s, "theme": %s, "spawn": %s,\n' % (json.dumps(d["name"]), json.dumps(d["theme"]),
                                                                      json.dumps(d["spawn"]))
    for k in ("music", "minigame", "blocks", "start_section"):
        if k in d:
            out += '  "%s": %s,\n' % (k, json.dumps(d[k]))
    parts = ['    %s: %s' % (json.dumps(k), fmt_map(v).replace("\n", "\n    ")) for k, v in d["sections"].items()]
    out += '  "sections": {\n' + ",\n".join(parts) + "\n  },\n"
    out += '  "tiles": [\n' + ",\n".join("    " + json.dumps(r) for r in d["tiles"]) + "\n  ],\n"
    out += '  "entities": [\n' + ",\n".join("    " + json.dumps(e) for e in d["entities"]) + "\n  ]\n}\n"
    if DRY:
        print(out[:1500])
        return
    open(PATH, "w", encoding="utf-8").write(out)
    print("w1_1: the King's Coop added (portal at 72, 12)")


if __name__ == "__main__":
    main()
