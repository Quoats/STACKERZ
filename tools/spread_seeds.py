"""Lays out the seeds: each world's own kind, found once each and spent in its island's shop (scripts/game/seeds.gd).
How many differs from place to place within one range: 6 to 12 in every level (2D or 3D), 20 to 30 out on an island.
They're spread over the whole place, each on its own stretch of it, never in clumps. Each place's number and spots come
from its name: the same every run, and adding a level moves no other's.

A 2D level's are laid afresh. The islands and the 3D levels keep what they have, and get more after everything else in
the file ("src": "seeds", taken out again first on a rerun): an island's crowns are saved by their place in that list.
Every seed gets its number ("n", from 1: the save remembers them by it), and how many there are goes into seeds.gd's
COUNTS, which the shop's prices are worked out from: run this (or --count, which moves nothing) after adding any.

    python tools/spread_seeds.py [--dry] [--count]
"""
import argparse
import glob
import json
import os
import random
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fill_islands as fi  # noqa: E402
import place_coin_kinds as ck  # noqa: E402
import place_collectibles as pc  # noqa: E402

IN_LEVEL, ON_ISLE = (6, 12), (20, 30)
MINE = "seeds"
APART_2D = 5  # cells between two in a 2D level, at the very least
ROOT = ck.ROOT
# Spots the bots' route-finder (BotNav) can't prove a way to, from the start or anything else there is to reach: none goes
# within 4 cells of one.
NO_WAY = {"w1_1": [(122, 15)], "w1_3": [(117, 8)], "w2_1": [(126, 3)], "w2_3": [(187, 5)], "w2_4": [(75, 6)],
          "w3_2": [(88, 12), (181, 5)], "roost_4": [(54, 12)]}


def level_2d(name, d):
    rng = random.Random("seeds " + name)
    want = rng.randint(*IN_LEVEL)
    d["entities"] = [e for e in d["entities"] if e.get("type") != "seed"]
    keep, pc.MINE = pc.MINE, ("seed",)  # (everything else counts as taken)
    try:
        cand = {(c[0], c[1]): c[2] for c in pc.spots(d)
                if all(abs(c[0] - q[0]) > 4 or abs(c[1] - q[1]) > 1 for q in NO_WAY.get(name, []))}
    finally:
        pc.MINE = keep
    if not cand:
        return 0
    lo, hi = min(c[0] for c in cand), max(c[0] for c in cand) + 1
    got = []
    for i in range(want):  # (a stretch of the level each: most up high, off the floor everyone runs along, some down on it)
        a, b = lo + (hi - lo) * i / want, lo + (hi - lo) * (i + 1) / want
        clear = [c for c in cand if all(abs(c[0] - g[0]) + abs(c[1] - g[1]) >= APART_2D for g in got)]
        band = sorted(c for c in clear if a <= c[0] < b)
        if band:
            high = -1.0 if i % 3 == 2 else 1.0
            band.sort(key=lambda c: (high * cand[c] + rng.random() * 3.0, c), reverse=True)
            got.append(band[rng.randrange(0, min(len(band), 4))])
        elif clear:  # (nothing to stand on there: the spot furthest from the rest)
            got.append(max(sorted(clear), key=lambda c: min([abs(c[0] - g[0]) + abs(c[1] - g[1]) for g in got] or [0])))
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
    got = [tuple(e["cell"]) for e in m["entities"] if e.get("type") == "seed"]
    there = len(got)
    cells = sorted(c for c in cells if c not in taken)
    gap = {c: min([_far(c, g) for g in got] or [1e9]) for c in cells}
    for _ in range(want):  # (each in one of the emptiest spots left, so they end up all over)
        if not cells:
            break
        best = sorted(cells, key=lambda c: (-gap[c], c))[:max(len(cells) // 60, 1)] if got else cells
        c = rng.choice([b for b in best if gap[b] >= gap[best[0]] * 0.85])
        got.append(c)
        for k in cells:
            gap[k] = min(gap[k], _far(k, c))
    m["entities"] += [{"type": "seed", "cell": list(c), "src": MINE} for c in got[there:]]
    return len(got)


def _far(a, b):
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5


def number(lists):
    """Every seed's n, from 1, in order through a place's parts. How many there are."""
    n = 0
    for ents in lists:
        for e in ents:
            if e.get("type") == "seed":
                n += 1
                e["n"] = n
    return n


def parts(d):
    """A level's lists of things: its 2D part's, then each 3D section's, in the file's order (World's too)."""
    return ([d["entities"]] if "tiles" in d else []) + [s["entities"] for s in d.get("sections", {}).values()
                                                        if isinstance(s, dict) and "entities" in s]


def write_counts():
    """seeds.gd's COUNTS, from what the files hold."""
    rows = []
    for name in ISLES:
        m = json.load(open(os.path.join(ROOT, "maps", name + ".json"), encoding="utf-8"))
        here = {"isle:res://maps/%s.json" % name: sum(e.get("type") == "seed" for e in m["entities"])}
        for node in m["nodes"]:
            lv = str(node.get("level", ""))
            if lv.startswith("res://levels/") and lv not in here:
                d = json.load(open(os.path.join(ROOT, lv[len("res://"):]), encoding="utf-8"))
                n = sum(e.get("type") == "seed" for l in parts(d) for e in l)
                if n:
                    here[lv] = n
        rows.append(here)
        print("%-20s %4d  %s" % (name, sum(here.values()), list(here.values())))
    path = os.path.join(ROOT, "scripts", "game", "seeds.gd")
    with open(path, encoding="utf-8", newline="") as f:
        old = f.read()
    eol = "\r\n" if "\r\n" in old else "\n"
    body = ["const COUNTS := ["]
    for here in rows:
        body += ["\t{"] + ['\t\t"%s": %d,' % kv for kv in here.items()] + ["\t},"]
    new = re.sub(r"(?s)#COUNTS\r?\n.*?#/COUNTS", lambda _: eol.join(["#COUNTS"] + body + ["]", "#/COUNTS"]), old)
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write(new)


ISLES = ("world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    ap.add_argument("--count", action="store_true", help="only count them again (seeds.gd): nothing moves")
    a = ap.parse_args()
    if a.count:
        write_counts()
        return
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
            number(parts(d))
            if not a.dry:
                ck.save_level(name, d)
        else:
            main_part = d.get("sections", {}).get(d.get("start_section", "main"))
            if main_part is None or not any(e.get("type") == "seed" for e in main_part["entities"]):
                continue
            n = land_3d(name, main_part, IN_LEVEL, True)
            number(parts(d))
            if not a.dry:
                ck.save_level(name, d)
        print("%-20s %d" % (name, n))
    for name in fi.ISLANDS:
        path = os.path.join(ck.ROOT, "maps", name + ".json")
        with open(path, encoding="utf-8") as f:
            m = json.load(f)
        print("%-20s %d" % (name, land_3d(name, m, ON_ISLE, False)))
        number([m["entities"]])
        if not a.dry:
            ck.save_island(path, m)
    if not a.dry:
        write_counts()


if __name__ == "__main__":
    main()
