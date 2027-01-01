"""Hides the verse scrolls in the 2D levels: two each ("scroll", n = 1, 2), one in each half of the level, on an
out-of-the-way spot you can stand on (high up, off the floor most players run along; a bonus room counts), never next to
anything else. An island's six are placed by the game itself (MapFaith). Run again any time: it replaces its own.

    python tools/place_scrolls.py [--dry]
"""
import argparse
import glob
import json
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import place_coin_kinds as ck  # noqa: E402  (writing a level's entities back just as they were laid out)
import place_collectibles as pc  # noqa: E402  (the levels' standable spots)

EACH = 2


def place(d, rng):
    d["entities"] = [e for e in d["entities"] if e.get("type") != "scroll"]
    keep, pc.MINE = pc.MINE, ("scroll",)  # (everything else counts as taken)
    try:
        cand = pc.spots(d)
    finally:
        pc.MINE = keep
    if not cand:
        return []
    xs = [c[0] for c in cand]
    lo, hi = min(xs), max(xs) + 1
    placed = []
    for i in range(EACH):
        a = lo + (hi - lo) * (i + 0.15) / EACH  # (not right at the start)
        b = lo + (hi - lo) * (i + 1) / EACH
        band = [c for c in cand if a <= c[0] < b] or [c for c in cand if c not in placed]
        band.sort(key=lambda c: (c[2] + rng.random() * 2.5), reverse=True)
        pick = band[min(len(band) - 1, rng.randrange(0, 4))]
        placed.append(pick)
        d["entities"].append({"type": "scroll", "x": pick[0], "y": pick[1], "n": len(placed)})
    return placed


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    for path in sorted(glob.glob(os.path.join(ck.ROOT, "levels", "*.json"))):
        name = os.path.splitext(os.path.basename(path))[0]
        with open(path, encoding="utf-8") as f:
            d = json.load(f)
        if name in ck.LEVEL_SKIP or "tiles" not in d:
            continue
        got = place(d, random.Random("scrolls " + name))  # (each level's own: adding a level moves no other's)
        print(f"{name}: {got}")
        if not a.dry:
            ck.save_level(name, d)


if __name__ == "__main__":
    main()
