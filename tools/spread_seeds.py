"""Seeds are money (each world's own kind), so how many there are differs from place to place: 3 to 14 in a 2D level, 4 to
12 in a 3D one, 12 to 24 out on an island. Some lie alone, some two or three in a row. Each place's number and spots come
from its name: the same every run, and adding a level moves no other's.

A 2D level's are laid afresh. The islands and the 3D levels keep what they have, and get more after everything else in
the file ("src": "seeds", taken out again first on a rerun): an island's crowns are saved by their place in that list.

    python tools/spread_seeds.py [--dry]
"""
import argparse
import glob
import json
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fill_islands as fi  # noqa: E402
import place_coin_kinds as ck  # noqa: E402
import place_collectibles as pc  # noqa: E402

IN_2D, IN_3D, ON_ISLE = (3, 14), (4, 12), (12, 24)
MINE = "seeds"


def groups(n, rng):
    """`n` split into ones, twos and threes."""
    out = []
    while n > 0:
        k = min(n, rng.choice((1, 1, 2, 2, 3)))
        out.append(k)
        n -= k
    return out


def level_2d(name, d):
    rng = random.Random("seeds " + name)
    want = rng.randint(*IN_2D)
    d["entities"] = [e for e in d["entities"] if e.get("type") != "seed"]
    keep, pc.MINE = pc.MINE, ("seed",)  # (everything else counts as taken)
    try:
        cand = {(c[0], c[1]): c[2] for c in pc.spots(d)}
    finally:
        pc.MINE = keep
    if not cand:
        return 0
    lo, hi = min(c[0] for c in cand), max(c[0] for c in cand) + 1
    parts = groups(want, rng)
    got = []
    for i, k in enumerate(parts):  # (a stretch of the level each, high up and off the floor most players run along)
        a, b = lo + (hi - lo) * i / len(parts), lo + (hi - lo) * (i + 1) / len(parts)

        def fits(x, y, size):
            return all((x + j, y) in cand and all(abs(x + j - g[0]) > 1 or abs(y - g[1]) > 1 for g in got) for j in range(size))

        for size in range(k, 0, -1):
            band = [c for c in cand if a <= c[0] < b and fits(c[0], c[1], size)] or [c for c in cand if fits(c[0], c[1], size)]
            if band:
                band.sort(key=lambda c: (cand[c] + rng.random() * 3.0, c), reverse=True)
                x, y = band[rng.randrange(0, min(len(band), 4))]
                got += [(x + j, y) for j in range(size)]
                break
    d["entities"] += [{"type": "seed", "x": x, "y": y} for x, y in sorted(got)]
    return len(got)


def clearings(isl, m):
    """Every cell in an empty 5 x 5 patch of land: the game sets its chapel, market stall, fruit and scrolls out in those
    (MapFaith._free_cells), so a seed in one would move them all."""
    used = {tuple(t["cell"]) for k in ("props", "nodes", "entities") for t in m[k] if "cell" in t}
    out = set()
    for z in range(2, isl.d - 2):
        for x in range(2, isl.w - 2):
            patch = [(x + i, z + j) for i in range(-2, 3) for j in range(-2, 3)]
            if all(c not in used and isl.ground(c) not in ".w" for c in patch):
                out.update(patch)
    return out


def land_3d(name, m, span, near_coins):
    rng = random.Random("seeds " + name)
    m["entities"] = [e for e in m["entities"] if e.get("src") != MINE]
    have = sum(e.get("type") == "seed" for e in m["entities"])
    want = max(rng.randint(*span) - have, 0)
    isl = fi.Isl(m)
    start = next((tuple(n["cell"]) for n in m["nodes"] if n["type"] == "start"), (0, 0))
    cells = set(ck.open_land(m)[0])
    cells = {c for c in cells if isl.flat(c)}
    if near_coins:  # (a course over water: only by its coins, where everyone goes)
        coins = [tuple(e["cell"]) for e in m["entities"] if e.get("type") == "coin"]
        cells = {c for c in cells if any(fi.cheb(c, q) <= 4 and abs(isl.h(c) - isl.h(q)) <= 2 for q in coins)}
    else:
        cells &= fi.reach(isl, fi.near_land(isl, start), fi.WALK_UP)
        cells -= clearings(isl, m)
    taken = {tuple(e["cell"]) for e in m["entities"] if "cell" in e}
    if name == "world_1":
        cells = {c for c in cells if fi.cheb(c, fi.MEMORIAL) > 6}
    got = []
    for k in groups(want, rng):
        for size, gap in [(s, g) for s in range(k, 0, -1) for g in ((10, 5) if not near_coins else (4, 2))]:
            band = sorted(c for c in cells if all((c[0] + j, c[1]) in cells and (c[0] + j, c[1]) not in taken for j in range(size))
                          and all(fi.cheb(c, g) > gap for g in got))
            if band:
                x, z = rng.choice(band)
                got += [(x + j, z) for j in range(size)]
                break
    m["entities"] += [{"type": "seed", "cell": list(c), "src": MINE} for c in got]
    return have + len(got)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    for path in sorted(glob.glob(os.path.join(ck.ROOT, "levels", "*.json"))):
        name = os.path.splitext(os.path.basename(path))[0]
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
        if name in ck.LEVEL_SKIP:
            continue
        if "tiles" in d:
            if not any(e.get("type") == "seed" for e in d["entities"]):
                continue  # (a secret level, a minigame: none there)
            n = level_2d(name, d)
            if not a.dry:
                ck.save_level(name, d)
        else:
            main_part = d.get("sections", {}).get(d.get("start_section", "main"))
            if main_part is None or not any(e.get("type") == "seed" for e in main_part["entities"]):
                continue
            n = land_3d(name, main_part, IN_3D, True)
            if not a.dry:
                ck.save_level(name, d)
        print("%-20s %d" % (name, n))
    for name in fi.ISLANDS:
        path = os.path.join(ck.ROOT, "maps", name + ".json")
        with open(path, encoding="utf-8") as f:
            m = json.load(f)
        print("%-20s %d" % (name, land_3d(name, m, ON_ISLE, False)))
        if not a.dry:
            ck.save_island(path, m)


if __name__ == "__main__":
    main()
