"""Hides three crowns on each island (a gold, a silver and a bronze "medal" out on the island: each one found adds to
the save's Crowns, like a level's). The gold one tops the island's highest ground, the silver one is off in the
corner furthest from the Start, the bronze one is on a quiet stretch of shore away from the paths.

    python tools/place_island_crowns.py [--dry]

Run again any time: the crowns it hid before come out and go back in (the same spots, unless the island changed).
Move them by hand in the World Editor after if you like (the Crown entity; its "n" is 1 gold, 2 silver, 3 bronze).
"""
import argparse
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MAPS = os.path.join(HERE, "..", "maps")
WORLDS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
BAD_GROUND = set(".wxqpbteujvol")  # water, pool, lava, crumble, path, bridge, plaza, conveyors, bounce...
WATER = set(".wq")


def char_h(c):
    if c.isdigit():
        return int(c)
    return 10 if c == "A" else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    for name in WORLDS:
        path = os.path.join(MAPS, name + ".json")
        m = json.load(open(path, encoding="utf-8"))
        w, d = m["size"]
        ents = [e for e in m.get("entities", []) if e.get("type") != "medal"]

        def g(x, z):
            return m["ground"][z][x] if 0 <= x < w and 0 <= z < d else "."

        def h(x, z):
            return char_h(m["height"][z][x])

        def land(x, z):
            return g(x, z) not in BAD_GROUND

        keep_out = []
        for n in m["nodes"]:
            keep_out.append((tuple(n["cell"]), 5))
        for e in ents:
            keep_out.append((tuple(e["cell"]), 3))
        for p in m["props"]:
            t = p.get("type")
            if t in ("world_tree", "grove_tree"):
                keep_out.append((tuple(p["cell"]), 3 if t == "world_tree" else 2))
            elif "Quoats" in str(p.get("text", "")):
                keep_out.append((tuple(p["cell"]), 8))
            elif t not in ("flower", "mushroom", "bush", "rock", "tree", "pine", "palm", "decor", "crystal", "cactus"):
                keep_out.append((tuple(p["cell"]), 1))
        path_cells = [(x, z) for z in range(d) for x in range(w) if g(x, z) in "ptb"]

        def free(x, z):
            return all(math.hypot(x - c[0], z - c[1]) > r for c, r in keep_out)

        def ok(x, z):  # open land, standing on a cell whose neighbours aren't a sheer drop all round (not a needle)
            if not (3 <= x < w - 3 and 3 <= z < d - 3) or not land(x, z) or not free(x, z):
                return False
            nb = [h(x + dx, z + dz) for dx in (-1, 0, 1) for dz in (-1, 0, 1) if (dx or dz) and land(x + dx, z + dz)]
            return len(nb) >= 5 and min(nb) >= h(x, z) - 5

        def near_path(x, z):
            return min((math.hypot(x - px, z - pz) for px, pz in path_cells), default=99.0)

        start = next((n["cell"] for n in m["nodes"] if n.get("type") == "start"), [w // 2, d // 2])
        cells = [(x, z) for z in range(d) for x in range(w) if ok(x, z)]
        if not cells:
            print("%s: no room" % name)
            continue
        hidden = []
        # gold: the highest ground (nearer the middle of a peak breaks a tie)
        gold = max(cells, key=lambda c: (h(*c), -near_path(*c) * -0.01))
        hidden.append((gold, 1))
        # silver: as far from the Start as it gets, well away from the gold
        far = [c for c in cells if math.hypot(c[0] - gold[0], c[1] - gold[1]) > 28]
        if far:
            silver = max(far, key=lambda c: math.hypot(c[0] - start[0], c[1] - start[1]) + near_path(*c) * 0.5)
            hidden.append((silver, 2))
        # bronze: a quiet beach, away from the paths and the other two
        shore = [c for c in cells if any(g(c[0] + dx, c[1] + dz) in WATER for dx in (-1, 0, 1) for dz in (-1, 0, 1))
            and all(math.hypot(c[0] - o[0][0], c[1] - o[0][1]) > 26 for o in hidden)]
        if shore:
            bronze = max(shore, key=lambda c: near_path(*c))
            hidden.append((bronze, 3))
        for (x, z), n in hidden:
            ents.append({"type": "medal", "cell": [x, z], "n": n})
        m["entities"] = ents
        print("%s: %s" % (name, ", ".join("%s %s" % (["gold", "silver", "bronze"][n - 1], list(c)) for c, n in hidden)))
        if not a.dry:  # (only the entities block rewritten, one a line, as the editor saves it)
            lines = open(path, encoding="utf-8").read().split("\n")
            begin = lines.index('  "entities": [')
            end = begin + 1
            while not lines[end].startswith("  ]"):
                end += 1
            lines[begin + 1:end] = ["    " + json.dumps(e, ensure_ascii=False) + ("," if i < len(ents) - 1 else "")
                for i, e in enumerate(ents)]
            open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))


if __name__ == "__main__":
    main()
