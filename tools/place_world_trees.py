"""Plants each world's own trees on its island (WorldTrees): ONE giant "world_tree" and a few "grove_tree"s,
on open, flat land away from paths, nodes, things and the memorial. Small scenery under a tree's foot goes.

    python tools/place_world_trees.py [--grove 5] [--dry]

Run again any time: it takes out the trees it planted before and plants them again (the same spots, unless
the island changed). Move them by hand in the World Editor after if you like (World tree / Big tree props).
"""
import argparse
import json
import math
import os

HERE = os.path.dirname(os.path.abspath(__file__))
MAPS = os.path.join(HERE, "..", "maps")
WORLDS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
NEG = "abcdefghij"  # (map_data.gd NEG_CHARS is only used under water; land here is 0-9 / A)
SOFT = {"tree", "pine", "palm", "bush", "rock", "flower", "mushroom", "crystal", "cactus", "decor", "snowman"}  # (not hedges: they can ring a secret)
BAD_GROUND = set(".wxqpbteujvo")  # water, pool, lava, crumble, path, bridge, plaza, conveyors, bounce


def char_h(c):
    if c.isdigit():
        return int(c)
    return 10 if c == "A" else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--grove", type=int, default=5, help="big trees per island (besides the giant)")
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    for name in WORLDS:
        path = os.path.join(MAPS, name + ".json")
        m = json.load(open(path, encoding="utf-8"))
        w, d = m["size"]
        props = [p for p in m["props"] if p.get("type") not in ("world_tree", "grove_tree")]
        rel = [[int(v) / 10.0 for v in row.split()] for row in m.get("relief", [])]

        def corner(x, z):
            return rel[z][x] if rel and z < len(rel) and x < len(rel[z]) else 0.0

        def land(x, z):
            return 0 <= x < w and 0 <= z < d and m["ground"][z][x] not in BAD_GROUND

        def spread(cx, cz, r):  # how uneven the ground is round (cx, cz): its corners' highest - lowest
            hs = []
            for z in range(cz - r, cz + r + 1):
                for x in range(cx - r, cx + r + 1):
                    if not land(x, z):
                        return None
                    h = char_h(m["height"][z][x])
                    hs += [h + corner(x, z), h + corner(x + 1, z), h + corner(x + 1, z + 1), h + corner(x, z + 1)]
            return max(hs) - min(hs)

        keep_out = []  # (cell, radius)
        for n in m["nodes"]:
            keep_out.append((tuple(n["cell"]), 4))
        for e in m.get("entities", []):
            keep_out.append((tuple(e["cell"]), 2))
        for p in props:
            if p.get("type") not in SOFT:
                big = p.get("type") in ("fence", "lamp", "sign", "grave", "hay", "coop", "banner", "hedge")
                keep_out.append((tuple(p["cell"]), 8 if "Quoats" in str(p.get("text", "")) else (1 if big else 0)))
        for pa in m.get("paths", []):
            for c in pa[2] if len(pa) > 2 else []:
                keep_out.append((tuple(c), 2))
        for z in range(d):  # (paths drawn on the ground: keep a step off them)
            for x in range(w):
                if m["ground"][z][x] in "ptb":
                    keep_out.append(((x, z), 1))

        def free(x, z, r):
            return all(math.hypot(x - c[0], z - c[1]) > r + rr for c, rr in keep_out)

        def best(r, flat, room_r):
            out = []
            for z in range(4, d - 4):
                for x in range(4, w - 4):
                    if not free(x, z, r):
                        continue
                    sp = spread(x, z, r)
                    if sp is None or sp > flat:
                        continue
                    # (the middle of open land beats a spot squeezed against the shore)
                    room = sum(1 for zz in range(z - room_r, z + room_r + 1, 2) for xx in range(x - room_r, x + room_r + 1, 2) if land(xx, zz))
                    out.append((sp - room * 0.04, x, z))
            out.sort()
            return out

        planted = []
        for _, x, z in best(2, 2.6, 8)[:1]:
            planted.append((x, z))
        for _, x, z in best(1, 1.8, 4):
            if len(planted) > a.grove:
                break
            need = 16 if len(planted) == 1 else 12  # (spread round the island, clear of the giant)
            if planted and all(math.hypot(x - px, z - pz) > need for px, pz in planted):
                planted.append((x, z))
        if not planted:
            print("%s: no room" % name)
            continue
        new = []
        for i, (x, z) in enumerate(planted):
            new.append({"type": "world_tree" if i == 0 else "grove_tree", "cell": [x, z]})
            r = 2 if i == 0 else 1
            props = [p for p in props if not (p.get("type") in SOFT and abs(p["cell"][0] - x) <= r and abs(p["cell"][1] - z) <= r)]
        m["props"] = props + new
        print("%s (%s): giant at %s, %d big" % (name, m["theme"], list(planted[0]), len(planted) - 1))
        if not a.dry:  # (only the props block rewritten, one prop a line, as the editor saves it)
            lines = open(path, encoding="utf-8").read().split("\n")
            start = lines.index('  "props": [')
            end = start + 1
            while not lines[end].startswith("  ]"):
                end += 1
            lines[start + 1:end] = ["    " + json.dumps(p, ensure_ascii=False) + ("," if i < len(m["props"]) - 1 else "")
                for i, p in enumerate(m["props"])]
            open(path, "w", encoding="utf-8", newline="\n").write("\n".join(lines))


if __name__ == "__main__":
    main()
