"""Puts the newer houses on the shipped world maps: a Shop by every Start, and
Lucky Slots / a 1-UP House / a minigame by a level here and there. Each goes on free land of
the same height a couple of cells from its node, with a path to it. Run it as
often as you like: a map that already has a house keeps it (and the rest of the
map is written back unchanged). maps/dev_world.json is the user's own: left alone.

    python tools/add_houses.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_worlds import _write_map  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")

# map -> [(new id, kind, next to which node)]
# ("game:<minigame>" puts a minigame house there instead)
PLAN = {
    "world_1": [("shop", "shop", "start"), ("slots", "slots", "1-3")],
    "world_2": [("shop", "shop", "start"), ("lives", "lives", "2-2"), ("potato", "game:potato", "2-3")],
    "world_3": [("shop", "shop", "start"), ("slots", "slots", "3-3"), ("lives", "lives", "3-6"), ("waves", "game:waves", "3-5")],
    "dragon_roost": [("shop", "shop", "start"), ("lives", "lives", "4-3")],
    "wild_west": [("shop", "shop", "start"), ("slots", "slots", "5-3")],
    "pirate_cove": [("shop", "shop", "start"), ("lives", "lives", "6-2"), ("race", "game:race", "6-1")],
    "sunscorch_desert": [("shop", "shop", "start"), ("slots", "slots", "7-3"), ("rugby", "game:rugby", "7-1")],
    "planet_zorb": [("shop", "shop", "start"), ("lives", "lives", "8-2"), ("laser", "game:laser_tag", "8-3")],
}


def free_cell(d, near):
    w, depth = d["size"]
    taken = [tuple(n["cell"]) for n in d["nodes"]]
    nx, nz = near
    h0 = d["height"][nz][nx]
    for r in (2, 3, 4):
        ring = [(nx + dx, nz + dz) for dz in range(-r, r + 1) for dx in range(-r, r + 1) if max(abs(dx), abs(dz)) == r]
        ring.sort(key=lambda c: (abs(c[1] - nz) + abs(c[0] - nx), c[1] < nz, c[0]))  # close, toward the camera first
        for x, z in ring:
            if not (1 <= x < w - 1 and 1 <= z < depth - 1):
                continue
            if d["ground"][z][x] == "." or d["height"][z][x] != h0:
                continue
            if any(abs(x - tx) <= 1 and abs(z - tz) <= 1 for tx, tz in taken):
                continue
            # it and its neighbours must be land (not a spit into the water)
            if any(d["ground"][z + dz][x + dx] == "." for dz in (-1, 0, 1) for dx in (-1, 0, 1)):
                continue
            return [x, z]
    return None


def main():
    for name, houses in PLAN.items():
        path = os.path.join(ROOT, "maps", name + ".json")
        if not os.path.exists(path):
            continue
        d = json.load(open(path))
        ids = {n["id"] for n in d["nodes"]}
        added = []
        for hid, kind, near_id in houses:
            if hid in ids:
                continue
            near = next((n for n in d["nodes"] if n["id"] == near_id), None)
            if near is None:
                print(f"{name}: no node {near_id} for the {kind}")
                continue
            cell = free_cell(d, near["cell"])
            if cell is None:
                print(f"{name}: no room for the {kind} by {near_id}")
                continue
            if kind.startswith("game:"):
                d["nodes"].append({"id": hid, "type": "minigame", "cell": cell, "game": kind[5:]})
            else:
                d["nodes"].append({"id": hid, "type": "house", "kind": kind, "cell": cell})
            d["paths"].append([near_id, hid])
            ids.add(hid)
            added.append(f"{kind}@{cell}")
        if added:
            taken = {tuple(n["cell"]) for n in d["nodes"]}
            d["props"] = [p for p in d["props"] if tuple(p["cell"]) not in taken]
            _write_map(path, d)
            print(f"{name}: + {', '.join(added)}")
        else:
            print(f"{name}: nothing to add")


if __name__ == "__main__":
    main()
