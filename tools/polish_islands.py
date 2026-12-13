"""Island polish (2026-11-28), from the islands audit:
- World 3's graveyard chain (3-6 to 3-10) moves out into the new south/east land, in order going away from 3-5,
  and Planet Zorb's 8-4 to 8-6 out of their zig-zag into its empty land, with path tiles to them (the old path
  tiles that led to where they were go back to grass).
- Props standing right in front of a level (on the camera's side) step aside, and mounts touching a level's
  pedestal move off it. Sunscorch Desert's crown, left out in the open by the newer paths, goes back to hiding.
- New things in the empty new land: King Clucksworth's farmyard (hay, a coop, banners) and three of his
  clucklings by 1-6 / 1-7 on World 1, hay bales out West, and two ? blocks and a spring on every island.

Saves key island props and entities by list index, so nothing is deleted or reordered: things move, new ones
are appended. The Quoats memorial (World 1, [6,16]) and the ground round it are never touched.

    python tools/polish_islands.py [--dry]
"""
import collections
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import renumber_islands as R  # noqa: E402
import tidy_islands as T  # noqa: E402

ROOT = R.ROOT
ISLANDS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
THEME_GROUND = {"meadow": "g", "snow": "n", "haunt": "h", "cave": "c", "castle": "k", "manor": "h",
                "west": "d", "pirate": "s", "desert": "s", "alien": "z"}
MOVE_CHAINS = {"world_3": ("3-5", ["3-6", "3-7", "3-8", "3-9", "3-10"]),
               "planet_zorb": ("8-3", ["8-4", "8-5", "8-6"])}
MEMORIAL = (6, 16)
BLOCKERS = R.SOFT | {"fence", "lamp", "sign", "grave", "hay", "coop", "banner", "block"}


def land(m, c):
    x, z = c
    return 0 <= z < len(m["ground"]) and 0 <= x < len(m["ground"][0]) and m["ground"][z][x] not in ".wb"


def height(m, c):
    ch = m["height"][c[1]][c[0]]
    return int(ch) if ch.isdigit() else 0


def taken(m):
    out = {tuple(n["cell"]) for n in m["nodes"]}
    out |= {tuple(p["cell"]) for p in m.get("props", []) if "cell" in p}
    out |= {tuple(e["cell"]) for e in m.get("entities", []) if "cell" in e}
    return out


def free(m, c, used, near_nodes=2):
    if not land(m, c) or c in used or R.cheb(c, MEMORIAL) <= 3:
        return False
    if any(R.cheb(c, tuple(n["cell"])) < near_nodes for n in m["nodes"]):
        return False
    return m["ground"][c[1]][c[0]] != "p"


def roomy(m, c, used):
    """Open ground all round (a mount or an enemy can move off it and come back): land, flat, nothing on it."""
    for dz in (-1, 0, 1):
        for dx in (-1, 0, 1):
            d = (c[0] + dx, c[1] + dz)
            if not land(m, d) or (d != c and d in used) or height(m, d) != height(m, c):
                return False
    return True


def nearest_free(m, c, used, reach=4, near_nodes=2, keep_height=True, open_round=False):
    best = None
    for r in range(1, reach + 1):
        for dz in range(-r, r + 1):
            for dx in range(-r, r + 1):
                if max(abs(dx), abs(dz)) != r:
                    continue
                d = (c[0] + dx, c[1] + dz)
                if free(m, d, used, near_nodes) and (not keep_height or height(m, d) == height(m, c))                         and (not open_round or roomy(m, d, used)):
                    if best is None or abs(dz) + abs(dx) < abs(best[0] - c[0]) + abs(best[1] - c[1]):
                        best = d
        if best:
            return best
    return None


def l_cells(a, b):
    x, z = a
    out = []
    while x != b[0]:
        x += 1 if b[0] > x else -1
        out.append((x, z))
    while z != b[1]:
        z += 1 if b[1] > z else -1
        out.append((x, z))
    return out


def path_cells(m):
    at = {n["id"]: tuple(n["cell"]) for n in m["nodes"]}
    keep = set()
    for pr in m.get("paths", []):
        if isinstance(pr, list) and len(pr) >= 2 and pr[0] in at and pr[1] in at:
            keep |= set(l_cells(at[pr[0]], at[pr[1]]))
    return keep


def move_chain(m, name, report):
    anchor, chain = MOVE_CHAINS[name]
    nodes = {n["id"]: n for n in m["nodes"]}
    old_routes = path_cells(m)
    start = next(n["cell"] for n in m["nodes"] if n["type"] == "start")
    far = T.walk_dist(m, start)
    others = [n["cell"] for k, n in nodes.items() if k not in chain]
    others += [e["cell"] for e in m.get("entities", []) if e.get("type") == "guide"]
    earlier = [tuple(n["cell"]) for k, n in nodes.items() if k not in chain and k != anchor]
    found = None
    for gap, reach, dh, onward in ((3, 6, 1, True), (3, 7, 1, True), (3, 8, 2, True), (2, 8, 2, True)):
        found = T.place_chain(m, name, chain, nodes[anchor]["cell"], None, others, earlier, far, gap, reach, dh, onward)
        if found is not None:
            break
    if found is None:
        report.append("%s: no room for %s, left as it is" % (name, chain))
        return
    used = taken(m)
    for nid, cell in zip(chain, found[1]):
        nodes[nid]["cell"] = cell
    used = taken(m)
    for nid in chain:  # (a prop standing where a level now is, or right beside it: steps aside, never deleted)
        for p in m.get("props", []):
            if p.get("type") in BLOCKERS and tuple(p.get("cell", (-1, -1))) in set(R.near_cells(tuple(nodes[nid]["cell"]))):
                to = nearest_free(m, tuple(p["cell"]), used, 5, 2, False)
                if to:
                    used.discard(tuple(p["cell"]))
                    p["cell"] = list(to)
                    used.add(to)
    has_paths = sum(r.count("p") for r in m["ground"]) >= 10
    if has_paths:  # (the old way's path tiles back to grass, the new way laid)
        base = THEME_GROUND.get(m.get("theme", "meadow"), "g")
        keep = path_cells(m)
        G = [list(r) for r in m["ground"]]
        for c in old_routes - keep:
            if G[c[1]][c[0]] == "p" and R.cheb(c, MEMORIAL) > 3:
                G[c[1]][c[0]] = base
        m["ground"] = ["".join(r) for r in G]
        at = {tuple(n["cell"]) for n in m["nodes"]}
        ids = [anchor] + chain
        for a, b in zip(ids, ids[1:]):
            R.lay_path(m, nodes[a]["cell"], nodes[b]["cell"], at)
    report.append("%s: %s" % (name, [(c, nodes[c]["cell"], far.get(tuple(nodes[c]["cell"]))) for c in [anchor] + chain]))


def declutter(m, name, report):
    used = taken(m)
    moved = 0
    for n in m["nodes"]:
        if n.get("type") not in ("level", "minigame", "house", "pipe"):
            continue
        x, z = n["cell"]
        front = {(x, z + 1), (x, z + 2), (x - 1, z + 1), (x + 1, z + 1)}  # (the camera's side: south)
        for p in m.get("props", []):
            if p.get("type") in R.SOFT and tuple(p.get("cell", (-1, -1))) in front and R.cheb(tuple(p["cell"]), MEMORIAL) > 3:
                to = nearest_free(m, (x + (3 if p["cell"][0] >= x else -3), z), used, 4, 2, False)
                if to:
                    used.discard(tuple(p["cell"]))
                    p["cell"] = list(to)
                    used.add(to)
                    moved += 1
    for e in m.get("entities", []):
        if e.get("type") in ("mount", "walker", "spiky", "hopper") and any(
                R.cheb(tuple(e["cell"]), tuple(n["cell"])) <= 1 for n in m["nodes"] if n.get("type") != "start"):
            to = nearest_free(m, tuple(e["cell"]), used, 6, 3, False, True)
            if to:
                used.discard(tuple(e["cell"]))
                e["cell"] = list(to)
                used.add(to)
                moved += 1
    report.append("%s: %d things stepped away from levels" % (name, moved))


def hide_crown(m, report):
    """Sunscorch's crown: the open cell furthest from every level, house and path tile."""
    crown = next((e for e in m.get("entities", []) if e.get("type") == "secret_hat"), None)
    if crown is None:
        return
    used = taken(m)
    paths = [(x, z) for z, r in enumerate(m["ground"]) for x, ch in enumerate(r) if ch == "p"]
    marks = [tuple(n["cell"]) for n in m["nodes"]] + paths
    best = None
    for z in range(len(m["ground"])):
        for x in range(len(m["ground"][0])):
            c = (x, z)
            if not free(m, c, used, 3):
                continue
            d = min(R.cheb(c, o) for o in marks) if marks else 0
            if best is None or d > best[0]:
                best = (d, c)
    if best:
        crown["cell"] = list(best[1])
        report.append("sunscorch_desert: crown to %s (%d cells from anything)" % (best[1], best[0]))


def empty_spots(m, n, used, avoid_near=4):
    """n open cells in the emptiest parts of the island (far from levels and from each other)."""
    marks = [tuple(x["cell"]) for x in m["nodes"]] + list(used)
    picks = []
    cells = [(x, z) for z in range(len(m["ground"])) for x in range(len(m["ground"][0]))]
    for _ in range(n):
        best = None
        for c in cells:
            if not free(m, c, used | set(picks), 3):
                continue
            d = min([R.cheb(c, o) for o in marks + picks] or [99])
            if d >= 2 and (best is None or d > best[0]):
                best = (d, c)
        if best is None:
            break
        picks.append(best[1])
    return picks


def add_things(m, name, report):
    used = taken(m)
    props, ents = m.setdefault("props", []), m.setdefault("entities", [])
    added = []
    for c in empty_spots(m, 2, used):  # two ? blocks (a power-up each) out in the new land
        props.append({"type": "block", "cell": list(c)})
        used.add(c)
        added.append("block")
    for c in empty_spots(m, 1, used):  # a spring to bounce on
        ents.append({"type": "spring", "cell": list(c)})
        used.add(c)
        added.append("spring")
    if name == "world_1":  # King Clucksworth's farmyard by his levels, and three clucklings loose in it
        nodes = {n["id"]: tuple(n["cell"]) for n in m["nodes"]}
        hub = nodes.get("1-7") or nodes.get("1-6")
        if hub:
            for kind, k in (("coop", 1), ("hay", 3), ("banner", 2), ("chick", 3)):
                for _ in range(k):
                    spot = nearest_free(m, (hub[0], hub[1] + 3), used, 6, 2, False)
                    if not spot:
                        break
                    if kind == "chick":
                        ents.append({"type": "chick", "cell": list(spot)})
                    else:
                        props.append({"type": kind, "cell": list(spot)} | ({"turn": 2} if kind == "coop" else {}))
                    used.add(spot)
                    added.append(kind)
    if name == "wild_west":
        for c in empty_spots(m, 3, used):
            props.append({"type": "hay", "cell": list(c)})
            used.add(c)
            added.append("hay")
    report.append("%s: added %s" % (name, collections.Counter(added)))


def run(name, dry, report):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    counts = (len(m.get("props", [])), len(m.get("entities", [])))
    types = [(p.get("type"), p.get("text")) for p in m.get("props", [])]
    if name in MOVE_CHAINS:
        move_chain(m, name, report)
    declutter(m, name, report)
    if name == "sunscorch_desert":
        hide_crown(m, report)
    add_things(m, name, report)
    # (append-only: every prop and entity that was there still is, at the same index, of the same kind)
    assert [(p.get("type"), p.get("text")) for p in m["props"][:counts[0]]] == types
    assert len(m["entities"]) >= counts[1]
    if name == "world_1":
        assert any(p.get("text") == "In memory of Quoats" and p["cell"] == [6, 16] for p in m["props"])
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(R.fmt(m))


if __name__ == "__main__":
    report = []
    for n in ISLANDS:
        run(n, "--dry" in sys.argv, report)
    print("\n".join(report))
