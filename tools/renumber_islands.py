"""Puts each island's levels in one numbered run, 2D and 3D alike, and gives the boss-fight levels added after
an island's boss level (its 3D boss level, its two-boss bonus level) their own spots in a chain after it:

    X-4 (the boss level) -> its 3D boss level -> the bonus level -> ...

Each chain node is placed on open land 3-6 steps on from the one before (clear of the other nodes, their
labels and the shore), the island's path tiles are laid along the way (on islands that have path tiles), the
paths are relinked into that chain, and then every level node is renamed in order: X-1, X-2, ... Ran once
(2026-11-27); it prints the old -> new names, which Session.NODE_RENAMES carries for saved map spots.

    python tools/renumber_islands.py [--dry]
"""
import json, os, re, sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
KNOWN = ["format", "name", "theme", "size", "height", "ground", "nodes", "paths", "props", "entities"]

# island: [(anchor, [nodes placed after it, in order], fixed next node or None)]
CHAINS = {
    "world_1": [("1-4", ["1-4 3D", "1-5", "1-5 3D"], None)],
    "world_2": [("2-4", ["2-4 3D", "2-5"], None)],
    "world_3": [("3-4", ["3-4 3D"], "3-5"), ("3-8", ["3-8 3D"], None)],
    "dragon_roost": [("4-4", ["4-4 3D"], None)],
    "wild_west": [("5-4", ["5-4 3D", "5-5"], None)],
    "pirate_cove": [("6-4", ["6-4 3D", "6-5"], None)],
    "sunscorch_desert": [("7-4", ["7-4 3D", "7-5"], None)],
    "planet_zorb": [("8-4", ["8-4 3D", "8-5"], None)],
}

# second pass (2026-12-16): each island's 3D course ("X-2 3D", once right beside X-2) gets its own spot on the way
# from X-2 to X-3, and the run is renumbered again (--courses)
COURSES = {name: [("%s-2" % n, ["%s-2 3D" % n], "%s-3" % n)] for name, n in (
    ("world_1", 1), ("world_2", 2), ("world_3", 3), ("dragon_roost", 4), ("wild_west", 5), ("pirate_cove", 6),
    ("sunscorch_desert", 7), ("planet_zorb", 8))}
if "--courses" in sys.argv:
    CHAINS = COURSES


def dumps(v):
    return json.dumps(v, ensure_ascii=False)


def fmt(d):
    out = "{\n"
    out += '  "format": 1, "name": %s, "theme": %s, "size": %s,\n' % (dumps(d.get("name", "World")),
                                                                    dumps(d.get("theme", "meadow")), dumps(d["size"]))
    for k in d:
        if k not in KNOWN:
            out += "  %s: %s,\n" % (dumps(k), dumps(d[k]))
    for k in ("height", "ground"):
        out += '  "%s": [\n' % k + ",\n".join("    " + dumps(r) for r in d[k]) + "\n  ],\n"
    cols = ["nodes", "paths", "props"] + (["entities"] if "entities" in d else [])
    for i, k in enumerate(cols):
        out += '  "%s": [\n' % k + ",\n".join("    " + dumps(v) for v in d.get(k, [])) + "\n  ]" \
            + (",\n" if i < len(cols) - 1 else "\n")
    return out + "}\n"


def cheb(a, b):
    return max(abs(a[0] - b[0]), abs(a[1] - b[1]))


def seg_dist(p, a, b):
    """How close point p comes to the straight line a-b (cells)."""
    ax, az, bx, bz = a[0], a[1], b[0], b[1]
    vx, vz = bx - ax, bz - az
    L = vx * vx + vz * vz
    t = 0.0 if L == 0 else max(0.0, min(1.0, ((p[0] - ax) * vx + (p[1] - az) * vz) / L))
    return ((ax + t * vx - p[0]) ** 2 + (az + t * vz - p[1]) ** 2) ** 0.5


def clear_line(a, b, others):
    """The rope drawn between two nodes passes no other node."""
    return all(seg_dist(o, a, b) > 1.2 for o in others if tuple(o) != tuple(a) and tuple(o) != tuple(b))


def man(a, b):
    return abs(a[0] - b[0]) + abs(a[1] - b[1])


# scenery a node may clear room for (never coins, blocks, lamps, signs or graves: the Quoats memorial stays)
SOFT = {"rock", "pine", "crystal", "hedge", "tree", "palm", "cactus", "mushroom", "flower", "bush", "decor", "snowman"}


def soft_cells(m):
    return {tuple(t["cell"]) for t in m.get("props", []) if t.get("type") in SOFT and "cell" in t}


def near_cells(c):
    return [c] + [(c[0] + dx, c[1] + dz) for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1))]


def candidates(m, prev, nxt, others, gap, reach, max_dh=1):
    G, H = m["ground"], m["height"]
    w, h = m["size"]
    soft = soft_cells(m)
    things = {tuple(t["cell"]) for k in ("props", "entities") for t in m.get(k, []) if "cell" in t} - soft
    hp = int(H[prev[1]][prev[0]])
    out = []
    for z in range(1, h - 1):
        for x in range(1, w - 1):
            c = (x, z)
            if G[z][x] in ".wbp" or c in things:
                continue
            if any(G[z + dz][x + dx] in ".w" for dx in (-1, 0, 1) for dz in (-1, 0, 1)):
                continue  # (not on the shore, nor beside a pool)
            if any((x + dx, z + dz) in things for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                continue
            if any(cheb(c, o) < gap for o in others):
                continue
            d = man(c, prev)
            if not 3 <= d <= reach:
                continue
            if nxt is not None and not 3 <= man(c, nxt) <= reach:
                continue
            if not clear_line(prev, c, others) or (nxt is not None and not clear_line(c, nxt, others)):
                continue
            hc = int(H[z][x])
            if abs(hc - hp) > max_dh:
                continue
            # its label and crowns float over the cells north of it: none of the others there, nor it over theirs
            clash = sum(1 for o in others if abs(o[0] - x) <= 2 and 1 <= abs(o[1] - z) <= 3)
            crowd = sum(1 for o in others if cheb(c, o) <= 5)
            # a level's own neighbours (hill tops vs the slope): a flat spot reads best
            flat = sum(1 for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)) if int(H[z + dz][x + dx]) != hc)
            cleared = sum(1 for q in near_cells(c) if q in soft)
            score = abs(d - 4) + 2 * abs(hc - hp) + 6 * clash + 0.5 * crowd + 0.7 * flat + 1.2 * cleared
            out.append((score, c))
    out.sort()
    return out


def place_chain(m, chain, prev, nxt, others, gap, reach):
    """The best spots for the chain's nodes in turn (a short look ahead: each spot must leave room for the
    rest): (total score, [cells]) or None."""
    if not chain:
        return (0.0, [])
    last = len(chain) == 1
    best = None
    for score, c in candidates(m, prev, nxt if last else None, others, gap, reach)[:12]:
        rest = place_chain(m, chain[1:], c, nxt, others + [c], gap, reach)
        if rest is not None and (best is None or score + rest[0] < best[0]):
            best = (score + rest[0], [list(c)] + rest[1])
    return best


def lay_path(m, a, b, nodes_at):
    """The island's path tiles along an L from a to b (along x, then z): over land only, not under a prop."""
    G = [list(r) for r in m["ground"]]
    things = {tuple(t["cell"]) for t in m.get("props", []) if "cell" in t}
    x, z = a
    cells = []
    while x != b[0]:
        x += 1 if b[0] > x else -1
        cells.append((x, z))
    while z != b[1]:
        z += 1 if b[1] > z else -1
        cells.append((x, z))
    for c in cells:
        if c in nodes_at or c in things or G[c[1]][c[0]] in ".wb":
            continue
        G[c[1]][c[0]] = "p"
    m["ground"] = ["".join(r) for r in G]


def number_key(nid, world):
    """Where a level node falls in its island's run: "X-n" by n, "X-n 3D" just after X-n."""
    mm = re.fullmatch(r"(\d+)-(\d+)( 3D)?", nid)
    if not mm:
        return None
    return int(mm.group(2)) * 2 + (1 if mm.group(3) else 0)


def run(name, dry):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    nodes = {n["id"]: n for n in m["nodes"]}
    if not any(k.endswith(" 3D") for k in nodes):
        print("%s: already done" % name)
        return {}
    has_paths = sum(r.count("p") for r in m["ground"]) >= 10
    for anchor, chain, nxt in CHAINS[name]:
        chain_ids = [anchor] + chain
        # relink: the chain's own paths replace anything joining its members out of order
        m["paths"] = [p for p in m["paths"] if not (p[0] in chain_ids + ([nxt] if nxt else []) and
                                                      p[1] in chain_ids + ([nxt] if nxt else []))]
        links = list(zip(chain_ids, chain_ids[1:])) + ([(chain_ids[-1], nxt)] if nxt else [])
        for a, b in reversed(links):
            m["paths"].insert(0, [a, b])
        others = [n["cell"] for k, n in nodes.items() if k not in chain]
        found = None
        for gap, reach in ((3, 6), (3, 7), (3, 8), (2, 8)):
            found = place_chain(m, chain, nodes[anchor]["cell"], nodes[nxt]["cell"] if nxt else None, others, gap, reach)
            if found is not None:
                break
        if found is None:
            raise SystemExit("no room for %s after %s" % (chain, anchor))
        for nid, cell in zip(chain, found[1]):
            nodes[nid]["cell"] = cell
            room = set(near_cells(tuple(cell)))
            m["props"] = [t for t in m["props"] if not (t.get("type") in SOFT and tuple(t.get("cell", (-1, -1))) in room)]
        if has_paths:
            at = {tuple(n["cell"]) for n in m["nodes"]}
            for a, b in links:
                lay_path(m, nodes[a]["cell"], nodes[b]["cell"], at)
    # renumber: each level node in its run order
    world = None
    levels = [n for n in m["nodes"] if n["type"] == "level" and number_key(n["id"], world) is not None]
    levels.sort(key=lambda n: number_key(n["id"], world))
    prefix = levels[0]["id"].split("-")[0] if levels else ""
    renames = {}
    for i, n in enumerate(levels):
        new = "%s-%d" % (prefix, i + 1)
        if new != n["id"]:
            renames[n["id"]] = new
    for n in m["nodes"]:
        n["id"] = renames.get(n["id"], n["id"])
    m["paths"] = [[renames.get(a, a), renames.get(b, b)] for a, b in m["paths"]]
    for n in m["nodes"]:
        if n["type"] == "level" and n.get("boss") and n["id"] in renames.values():
            pass
    print("%s: %s" % (name, ", ".join("%s -> %s" % kv for kv in renames.items()) or "no renames"))
    for anchor, chain, nxt in CHAINS[name]:
        print("   placed", [(renames.get(c, c), nodes[c]["cell"]) for c in chain])
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(fmt(m))
    return renames


def course_spot(m, route, others):
    """A spot for a course partway along the path's route (a list of cells): on open land beside the route,
    40-60% of the way along, clear of the other nodes. (score, cell, index of the route point it's after)."""
    G, H = m["ground"], m["height"]
    w, h = m["size"]
    soft = soft_cells(m)
    things = {tuple(t["cell"]) for k in ("props", "entities") for t in m.get(k, []) if "cell" in t} - soft
    pts = []  # every cell along the route, with its distance along it and the route leg it's on
    total = 0.0
    for i in range(len(route) - 1):
        a, b = route[i], route[i + 1]
        n = max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1)
        for k in range(n):
            pts.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n, total + k / n * man(a, b) / n * n, i))
        total += man(a, b)
    best = None
    for px, pz, along, leg in pts:
        f = along / total if total else 0.5
        if not 0.35 <= f <= 0.65:
            continue
        for dx in range(-2, 3):
            for dz in range(-2, 3):
                x, z = int(round(px)) + dx, int(round(pz)) + dz
                if not (1 <= x < w - 1 and 1 <= z < h - 1):
                    continue
                c = (x, z)
                if G[z][x] in ".wbp" or c in things:
                    continue
                if any(G[z + ez][x + ex] in ".w" for ex in (-1, 0, 1) for ez in (-1, 0, 1)):
                    continue
                if any((x + ex, z + ez) in things for ex, ez in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    continue
                if any(cheb(c, o) < 5 for o in others):
                    continue
                hc = int(H[z][x])
                clash = sum(1 for o in others if abs(o[0] - x) <= 2 and 1 <= abs(o[1] - z) <= 3)
                flat = sum(1 for ex, ez in ((1, 0), (-1, 0), (0, 1), (0, -1)) if int(H[z + ez][x + ex]) != hc)
                cleared = sum(1 for q in near_cells(c) if q in soft)
                score = 4 * abs(f - 0.5) + abs(dx) + abs(dz) + 6 * clash + 0.7 * flat + 1.2 * cleared
                if best is None or score < best[0]:
                    best = (score, c, leg)
    return best


def run_courses(name, dry):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    nodes = {n["id"]: n for n in m["nodes"]}
    (anchor, chain, nxt), = CHAINS[name]
    course = chain[0]
    if course not in nodes:
        print("%s: already done" % name)
        return {}
    link = next((p for p in m["paths"] if [p[0], p[1]] == [anchor, nxt]), None)
    if link is None:
        raise SystemExit("%s: no path %s -> %s" % (name, anchor, nxt))
    ways = [list(c) for c in (link[2] if len(link) > 2 else [])]
    route = [nodes[anchor]["cell"]] + ways + [nodes[nxt]["cell"]]
    others = [n["cell"] for k, n in nodes.items() if k != course]
    found = course_spot(m, route, others)
    if found is None:
        raise SystemExit("no room for %s between %s and %s" % (course, anchor, nxt))
    _, cell, leg = found
    nodes[course]["cell"] = list(cell)
    room = set(near_cells(tuple(cell)))
    m["props"] = [t for t in m["props"] if not (t.get("type") in SOFT and tuple(t.get("cell", (-1, -1))) in room)]
    # the path X-2 -> X-3 becomes X-2 -> course -> X-3, the route's bends split where the course sits
    m["paths"] = [p for p in m["paths"] if [p[0], p[1]] not in ([anchor, nxt], [anchor, course])]
    m["paths"].insert(0, [course, nxt, ways[leg:]])
    m["paths"].insert(0, [anchor, course, ways[:leg]])
    if sum(r.count("p") for r in m["ground"]) >= 10:  # (a short spur of path tiles onto it from the route)
        at = {tuple(n["cell"]) for n in m["nodes"]}
        p = route[leg]
        q = route[leg + 1]
        n = max(abs(q[0] - p[0]), abs(q[1] - p[1]), 1)
        near = min(((p[0] + (q[0] - p[0]) * k / n, p[1] + (q[1] - p[1]) * k / n) for k in range(n + 1)),
                   key=lambda r: abs(r[0] - cell[0]) + abs(r[1] - cell[1]))
        lay_path(m, (int(round(near[0])), int(round(near[1]))), tuple(cell), at)
    levels = [n for n in m["nodes"] if n["type"] == "level" and number_key(n["id"], None) is not None]
    levels.sort(key=lambda n: number_key(n["id"], None))
    prefix = levels[0]["id"].split("-")[0]
    renames = {}
    for i, n in enumerate(levels):
        new = "%s-%d" % (prefix, i + 1)
        if new != n["id"]:
            renames[n["id"]] = new
    for n in m["nodes"]:
        n["id"] = renames.get(n["id"], n["id"])
    m["paths"] = [[renames.get(p[0], p[0]), renames.get(p[1], p[1])] + p[2:] for p in m["paths"]]
    print("%s: %s at %s (was beside %s)" % (name, renames.get(course, course), cell, anchor))
    print("   ", ", ".join("%s -> %s" % kv for kv in renames.items()))
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(fmt(m))
    return renames


if __name__ == "__main__":
    if "--courses" in sys.argv:
        table = {}
        for name in CHAINS:
            table["res://maps/%s.json" % name] = run_courses(name, "--dry" in sys.argv)
        print(json.dumps(table))
        sys.exit(0)
    dry = "--dry" in sys.argv
    table = {}
    for name in CHAINS:
        table["res://maps/%s.json" % name] = run(name, dry)
    print(json.dumps(table))
