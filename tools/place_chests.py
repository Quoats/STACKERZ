"""Puts treasure chests (scripts/entities/chest.gd) into the campaign levels:
two out-of-the-way ones on the main route (each rolls its own tier) and one in
a bonus room with no secret hat in it: gold (a life and coins), or crystal (a
hat) in each world's second level. Spots are cells someone can reach
(check_levels.py's walk of the level), preferring ledges above the ground
around them. Safe to re-run: a level that already has chests is left alone,
and nothing else in the file changes.

    python tools/place_chests.py [--dry]
"""
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import check_levels  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
KEEP_AWAY = 3   # cells from any other thing


def spots(d, reach):
    rows = d["tiles"]
    h, w = len(rows), max(len(r) for r in rows)
    grid = [r.ljust(w, ".") for r in rows]
    taken = [(int(e.get("x", 0)), int(e.get("y", 0))) for e in d["entities"]]
    floor_of = {}
    for x, y in reach:
        floor_of[x] = max(floor_of.get(x, 0), y)  # the lowest reachable floor in each column
    out = []
    for x, y in reach:
        if not (2 <= y < h - 1) or grid[y][x] != "." or grid[y - 1][x] != "." or grid[y + 1][x] not in check_levels.STAND:
            continue
        if any(abs(x - tx) <= KEEP_AWAY and abs(y - ty) <= 2 for tx, ty in taken):
            continue
        low = max(floor_of.get(cx, y) for cx in range(x - 4, x + 5))
        out.append((low - y, x, y))  # height above the ground around it
    return out


def main(dry):
    paths = sorted(glob.glob(os.path.join(ROOT, "levels", "w*_*.json")) + glob.glob(os.path.join(ROOT, "levels", "roost_*.json")))
    for path in paths:
        key = os.path.basename(path)[:-5]
        if not re.fullmatch(r"w\d_\d|roost_\d", key):
            continue  # (the campaign only, not levels made in the editor)
        text = open(path, encoding="utf-8").read()
        d = json.loads(text)
        if any(e.get("type") == "chest" for e in d["entities"]):
            print(f"{key}: already has chests")
            continue
        check_levels.check(path)
        reach = check_levels.REACHED.get(path, set())
        rooms = [e for e in d["entities"] if e.get("type") == "room"]

        def in_room(x):
            return any(int(r["x"]) <= x < int(r["x"]) + int(r.get("w", 24)) for r in rooms)
        cand = spots(d, reach)
        w = max(len(r) for r in d["tiles"])
        goal_x = next((int(e["x"]) for e in d["entities"] if e["type"] in check_levels.GOALS), w)
        added = []
        for lo, hi in ((0.12, 0.5), (0.5, 0.92)):
            pool = [c for c in cand if lo * goal_x <= c[1] < hi * goal_x and not in_room(c[1])
                    and all(abs(c[1] - a["x"]) > 20 for a in added)]
            if pool:
                best = max(pool, key=lambda c: (c[0], -abs(c[1] - (lo + hi) * 0.5 * goal_x)))
                added.append({"type": "chest", "x": best[1], "y": best[2], "tier": "auto"})
        has_hat = any(e.get("type") == "secret_hat" for e in d["entities"])
        for r in rooms:
            if has_hat:
                break
            pool = [c for c in cand if int(r["x"]) <= c[1] < int(r["x"]) + int(r.get("w", 24))]
            if pool:
                best = max(pool, key=lambda c: (c[1], -c[0]))  # the far end of the room
                added.append({"type": "chest", "x": best[1], "y": best[2], "tier": "crystal" if key.endswith("_2") else "gold"})
                break
        if not added:
            print(f"{key}: no spot found")
            continue
        for entry in added:
            i = text.rindex("}", 0, text.rindex("]"))
            text = text[:i + 1] + ",\n    " + json.dumps(entry) + text[i + 1:]
        json.loads(text)  # still valid
        if not dry:
            open(path, "w", encoding="utf-8").write(text)
        print(f"{key}: " + ", ".join(f"{e['tier']} at {e['x']},{e['y']}" for e in added))


if __name__ == "__main__":
    main("--dry" in sys.argv)
