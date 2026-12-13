"""Hides each world's own crown on its 3D map (a secret_hat map entity with hat "crown_<world>"):
on dry ground you can walk to (one step up or down at a time from the roads), as far from every
road as that gets - you have to go exploring for it. Safe to re-run: it replaces its own.
maps/dev_world.json is the user's own map and never touched.

    python tools/place_world_crowns.py [--dry]
"""
import json
import os
import sys
from collections import deque

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPS = [("world_1", "meadow"), ("world_2", "frost"), ("world_3", "spooky"), ("dragon_roost", "roost"),
        ("wild_west", "west"), ("pirate_cove", "pirate"), ("sunscorch_desert", "desert"), ("planet_zorb", "alien")]
NOT_GROUND = ".pb"  # water, road, bridge


def route(a, b):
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
    for name, world in MAPS:
        path = os.path.join(ROOT, "maps", name + ".json")
        d = json.load(open(path, encoding="utf-8"))
        hat = "crown_" + world
        ents = [e for e in (d.get("entities") or []) if not (e.get("type") == "secret_hat" and e.get("hat") == hat)]
        w, h = d["size"]
        ground = d["ground"]
        height = [[int(c) for c in row] for row in d["height"]]
        blocked = {tuple(n["cell"]) for n in d["nodes"]} | {tuple(p["cell"]) for p in d["props"]} \
            | {tuple(e["cell"]) for e in ents}
        by_id = {n["id"]: tuple(n["cell"]) for n in d["nodes"]}
        road = set()
        for a, b in d["paths"]:
            if a in by_id and b in by_id:
                road |= set(route(by_id[a], by_id[b]))
        # walk out from the roads: how far each walkable cell is from the nearest road
        dist = {c: 0 for c in road}
        q = deque(road)
        while q:
            x, z = q.popleft()
            for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, nz = x + dx, z + dz
                if not (1 <= nx < w - 1 and 1 <= nz < h - 1) or (nx, nz) in dist:
                    continue
                if ground[nz][nx] in NOT_GROUND and (nx, nz) not in road:
                    continue
                if abs(height[nz][nx] - height[z][x]) > 1:
                    continue
                dist[(nx, nz)] = dist[(x, z)] + 1
                q.append((nx, nz))
        cand = [c for c, k in dist.items() if k >= 3 and c not in road and ground[c[1]][c[0]] not in NOT_GROUND
                and not any((c[0] + i, c[1] + j) in blocked for i in (-1, 0, 1) for j in (-1, 0, 1))]
        if not cand:
            print(f"{name}: no spot found")
            continue
        cand.sort(key=lambda c: (dist[c], height[c[1]][c[0]], c[0] * 7 + c[1]), reverse=True)
        x, z = cand[0]
        ents.append({"type": "secret_hat", "cell": [x, z], "hat": hat})
        d["entities"] = ents
        if not dry:
            text = open(path, encoding="utf-8").read()
            lines = ",\n".join("    " + json.dumps(e) for e in ents)
            cut = text.index('"entities"') if '"entities"' in text else -1
            if cut >= 0:
                head = text[:cut].rstrip().rstrip(",")
            else:
                head = text[:text.rindex("]") + 1]
            text = head + ',\n  "entities": [\n' + lines + "\n  ]\n}\n"
            json.loads(text)
            open(path, "w", encoding="utf-8").write(text)
        print(f"{name}: {hat} at {x},{z} ({dist[(x, z)]} cells from the nearest road)")


if __name__ == "__main__":
    main("--dry" in sys.argv)
