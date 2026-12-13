"""Spreads each island's places (levels, houses, minigames, pipes) out over the whole island (2026-11-28): the
user found levels still 2-3 cells apart while a third of every island stood empty.

Every place but the Start is relaxed together: pushed off any place nearer than SPACING, pulled back toward the
places a path joins it to when they drift further than REACH (so the order of play and the routes keep their
shape), and held on solid land (not the sea, a pool or a bridge) clear of the Quoats memorial. Then each snaps
to the nearest open cell, the path tiles are laid again along the new routes (the old ones go back to grass) and
props standing on or beside a place step aside. Props and entities are only moved, never deleted or reordered
(saves key them by list index). A place that would end up somewhere the Start can't walk to stays where it was.

    python tools/space_islands.py [--dry] [names...]
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import renumber_islands as R  # noqa: E402
import tidy_islands as T  # noqa: E402
import polish_islands as P  # noqa: E402

ROOT = R.ROOT
ISLANDS = P.ISLANDS
SPACING = 9.5      # places at least this far apart (cells), where the island has room
REACH = 12.0        # ...and no further than this from the places a path joins them to
MEMORIAL = (6, 16)


def solid(m, c):
    x, z = c
    if not (0 <= z < len(m["ground"]) and 0 <= x < len(m["ground"][0])):
        return False
    return m["ground"][z][x] not in ".wb" and R.cheb(c, MEMORIAL) > 3


def nearest_solid(m, x, z, cells):
    best, bd = None, 1e9
    for c in cells:
        d = (c[0] - x) ** 2 + (c[1] - z) ** 2
        if d < bd:
            best, bd = c, d
    return best


def run(name, dry, report):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    counts = (len(m.get("props", [])), len(m.get("entities", [])))
    types = [(p.get("type"), p.get("text")) for p in m.get("props", [])]
    nodes = m["nodes"]
    start = next(n for n in nodes if n["type"] == "start")
    old_routes = P.path_cells(m)
    cells = [(x, z) for z in range(len(m["ground"])) for x in range(len(m["ground"][0])) if solid(m, (x, z))]
    links = {n["id"]: set() for n in nodes}
    for pr in m.get("paths", []):
        if isinstance(pr, list) and len(pr) >= 2 and pr[0] in links and pr[1] in links:
            links[pr[0]].add(pr[1])
            links[pr[1]].add(pr[0])
    pos = {n["id"]: [float(n["cell"][0]), float(n["cell"][1])] for n in nodes}
    ids = [n["id"] for n in nodes]
    for _ in range(300):
        moves = {}
        for a in ids:
            if a == start["id"]:
                continue
            fx = fz = 0.0
            for b in ids:
                if b == a:
                    continue
                dx, dz = pos[a][0] - pos[b][0], pos[a][1] - pos[b][1]
                d = math.hypot(dx, dz) or 0.01
                if d < SPACING:
                    fx += dx / d * (SPACING - d) * 0.5
                    fz += dz / d * (SPACING - d) * 0.5
                if b in links[a] and d > REACH:
                    fx -= dx / d * (d - REACH) * 0.25
                    fz -= dz / d * (d - REACH) * 0.25
            c = (round(pos[a][0] + fx), round(pos[a][1] + fz))
            if not solid(m, c):  # (held on the land)
                s = nearest_solid(m, pos[a][0] + fx, pos[a][1] + fz, cells)
                fx, fz = s[0] - pos[a][0], s[1] - pos[a][1]
            mag = math.hypot(fx, fz)
            if mag > 1.0:
                fx, fz = fx / mag, fz / mag
            moves[a] = (fx, fz)
        for a, (fx, fz) in moves.items():
            pos[a][0] += fx
            pos[a][1] += fz
    # snap: nearest open cell, nearest first to its place, each clear of the ones already placed
    walk = T.walk_dist(m, start["cell"])
    placed = {start["id"]: tuple(start["cell"])}
    order = sorted([n for n in nodes if n is not start], key=lambda n: walk.get(tuple(n["cell"]), 999))
    for n in order:
        want = pos[n["id"]]
        best = None
        for c in cells:
            if c not in walk or any(R.cheb(c, o) < 6 for o in placed.values()):
                continue
            d = (c[0] - want[0]) ** 2 + (c[1] - want[1]) ** 2
            if best is None or d < best[0]:
                best = (d, c)
        placed[n["id"]] = best[1] if best else tuple(n["cell"])
    # the levels in order going away from the Start: two in a row the wrong way round swap places
    lv = sorted([n for n in nodes if n["type"] == "level" and R.number_key(n["id"], 0) is not None],
                key=lambda n: R.number_key(n["id"], 0))
    for _ in range(len(lv)):
        for a, b in zip(lv, lv[1:]):
            if walk.get(placed[a["id"]], 999) > walk.get(placed[b["id"]], 999):
                placed[a["id"]], placed[b["id"]] = placed[b["id"]], placed[a["id"]]
    moved = 0
    for n in nodes:
        new = list(placed[n["id"]])
        if new != n["cell"]:
            moved += 1
        n["cell"] = new
    # props on or beside a place step aside (moved, never deleted)
    used = P.taken(m)
    for n in nodes:
        room = set(R.near_cells(tuple(n["cell"])))
        for p in m.get("props", []):
            if p.get("type") in P.BLOCKERS and tuple(p.get("cell", (-1, -1))) in room and R.cheb(tuple(p["cell"]), MEMORIAL) > 3:
                to = P.nearest_free(m, tuple(p["cell"]), used, 6, 2, False)
                if to:
                    used.discard(tuple(p["cell"]))
                    p["cell"] = list(to)
                    used.add(to)
    for e in m.get("entities", []):  # (enemies, mounts, chests, guides standing on a place's spot)
        if any(R.cheb(tuple(e["cell"]), tuple(n["cell"])) <= 1 for n in nodes) and e.get("type") not in ("secret_hat",):
            to = P.nearest_free(m, tuple(e["cell"]), used, 6, 2, False, e.get("type") in ("mount",))
            if to:
                used.discard(tuple(e["cell"]))
                e["cell"] = list(to)
                used.add(to)
    # the paths: old tiles back to the island's ground, new ones laid
    has_paths = sum(r.count("p") for r in m["ground"]) >= 10
    if has_paths:
        base = P.THEME_GROUND.get(m.get("theme", "meadow"), "g")
        keep = P.path_cells(m)
        G = [list(r) for r in m["ground"]]
        for c in old_routes - keep:
            if G[c[1]][c[0]] == "p" and R.cheb(c, MEMORIAL) > 3:
                G[c[1]][c[0]] = base
        m["ground"] = ["".join(r) for r in G]
        at = {tuple(n["cell"]) for n in nodes}
        for pr in m.get("paths", []):
            if isinstance(pr, list) and len(pr) >= 2:
                a = next((n for n in nodes if n["id"] == pr[0]), None)
                b = next((n for n in nodes if n["id"] == pr[1]), None)
                if a and b:
                    R.lay_path(m, a["cell"], b["cell"], at)
    assert [(p.get("type"), p.get("text")) for p in m["props"][:counts[0]]] == types
    assert len(m["entities"]) == counts[1]
    if name == "world_1":
        assert any(p.get("text") == "In memory of Quoats" and p["cell"] == [6, 16] for p in m["props"])
    near = sorted({min(R.cheb(tuple(a["cell"]), tuple(b["cell"])) for b in nodes if b is not a) for a in nodes})
    walk2 = T.walk_dist(m, start["cell"])
    levels = sorted([n for n in nodes if n["type"] == "level"], key=lambda n: R.number_key(n["id"], 0) or 0)
    report.append("%s: %d moved, closest pair now %d cells, level walk distances %s" % (
        name, moved, near[0] if near else 0, [walk2.get(tuple(n["cell"])) for n in levels]))
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(R.fmt(m))




def clear_stray_paths(name, report):
    """Path tiles that lead nowhere (left by earlier placements): back to the island's ground. The tiles on the
    routes between places stay, and the Quoats memorial's garden is left as it is."""
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    keep = P.path_cells(m)
    base = P.THEME_GROUND.get(m.get("theme", "meadow"), "g")
    G = [list(r) for r in m["ground"]]
    n = 0
    for z, row in enumerate(G):
        for x, ch in enumerate(row):
            if ch == "p" and (x, z) not in keep and R.cheb((x, z), MEMORIAL) > 3:
                G[z][x] = base
                n += 1
    m["ground"] = ["".join(r) for r in G]
    open(path, "w", encoding="utf-8", newline="\n").write(R.fmt(m))
    report.append("%s: %d stray path tiles back to ground" % (name, n))


if __name__ == "__main__":
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or ISLANDS
    report = []
    for n in names:
        run(n, "--dry" in sys.argv, report)
        if "--dry" not in sys.argv:
            clear_stray_paths(n, report)
    print("\n".join(report))
