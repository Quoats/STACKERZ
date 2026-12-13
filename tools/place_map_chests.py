"""Puts two treasure chests (Chest, as map entities) on each campaign world map:
just off a route between nodes, on dry ground no higher than one step above
the road beside it (so anyone walking past can hop up to it), away from nodes,
props and each other. Safe to re-run: a map that already has chests is left
alone. maps/dev_world.json is the user's own map and never touched.

    python tools/place_map_chests.py [--dry]
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
NOT_GROUND = ".pb"  # water, road, bridge


def route(a, b):
    """The cells a path crosses: along x first, then along z (MapData.route)."""
    (ax, az), (bx, bz) = a, b
    out = []
    step = 1 if bx >= ax else -1
    for x in range(ax, bx + step, step):
        out.append((x, az))
    step = 1 if bz >= az else -1
    for z in range(az + step, bz + step, step):
        out.append((bx, z))
    return out


def main(dry):
    for name in MAPS:
        path = os.path.join(ROOT, "maps", name + ".json")
        d = json.load(open(path, encoding="utf-8"))
        ents = d.get("entities") or []
        if any(e.get("type") == "chest" for e in ents):
            print(f"{name}: already has chests")
            continue
        w, h = d["size"]
        ground = d["ground"]
        height = [[int(c) for c in row] for row in d["height"]]
        cells = {tuple(n["cell"]) for n in d["nodes"]} | {tuple(p["cell"]) for p in d["props"]} \
            | {tuple(e["cell"]) for e in ents}
        by_id = {n["id"]: tuple(n["cell"]) for n in d["nodes"]}
        road = []
        for a, b in d["paths"]:
            if a in by_id and b in by_id:
                road += route(by_id[a], by_id[b])
        road_set = set(road)
        cand = []
        for rx, rz in road:
            for dx, dz in ((0, 2), (0, -2), (2, 0), (-2, 0), (1, 1), (-1, 1), (1, -1), (-1, -1)):
                x, z = rx + dx, rz + dz
                if not (1 <= x < w - 1 and 1 <= z < h - 1) or (x, z) in road_set:
                    continue
                if ground[z][x] in NOT_GROUND or any((x + i, z + j) in cells for i in (-1, 0, 1) for j in (-1, 0, 1)):
                    continue
                if not 0 <= height[z][x] - height[rz][rx] <= 1:
                    continue
                cand.append((x, z))
        picked = []
        # spread out: the first from the early half of the routes, the second from the late half
        for part in (cand[: len(cand) // 2], cand[len(cand) // 2:]):
            for c in part[len(part) // 3:] + part[: len(part) // 3]:
                if all(abs(c[0] - p[0]) + abs(c[1] - p[1]) > 6 for p in picked):
                    picked.append(c)
                    break
        if not picked:
            print(f"{name}: no spot found")
            continue
        d["entities"] = ents + [{"type": "chest", "cell": [x, z], "tier": "auto"} for x, z in picked]
        if not dry:
            text = open(path, encoding="utf-8").read()
            lines = ",\n".join("    " + json.dumps(e) for e in d["entities"])
            # the layout MapData.format writes: one entity per line, after the props
            text = text[:text.rindex("]")] + '],\n  "entities": [\n' + lines + "\n  ]\n}\n"
            json.loads(text)
            open(path, "w", encoding="utf-8").write(text)
        print(f"{name}: chests at " + ", ".join(f"{x},{z}" for x, z in picked))


if __name__ == "__main__":
    main("--dry" in sys.argv)
