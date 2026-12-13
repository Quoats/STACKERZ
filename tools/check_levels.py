"""Rough reachability check for levels: can a player get from the start to the
goal, and to every medal / captive?

    python tools/check_levels.py                 # all levels in levels/
    python tools/check_levels.py levels/w1_2.json

Model (in tiles, deliberately a bit conservative):
  - you stand on top of solid cells, ledges, pipes, blocks, platforms
  - walk to a neighbour cell, fall any distance, or jump up to JUMP rows and
    across up to REACH columns, as long as the columns in between are open
    somewhere between your feet and the jump's apex
  - springs (and geysers) add SPRING rows; moving platforms count along their whole path
  - quake slabs count as open: whoever reaches one can pound it down
  - gates are walls until a switch on their channel has been reached
    (inverted gates start open); boss arenas are assumed beaten. A gate only
    a held-down plate opens (no latch, no mount before it) is reported: the
    last player through has nobody left to hold the plate
  - standing on a warp pipe takes you to its destination warp; hidden blocks
    ("H") count as empty, coin bricks ("C") as solid
Reported medals marked "co-op" need more than a solo double jump (a friend's
head or a power-up).
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SOLID = "#%p^B?C/\\IN<>X"
STAND = "#%pB?C/\\=-IN<>X"  # not spikes: standing on them hurts ("-" half blocks: crawl under, stand on)
JUMP = 6        # rows: single + double jump (~6.3)
COOP_JUMP = 7   # standing on a friend first
REACH = 6       # columns per jump (running)
SPRING = 10
GOALS = ("goal", "goal_interact")  # the green flag, and the red one you Grab (a bonus pipe lies past it)
REACHED = {}  # path -> cells someone can stand in (tools/place_chests.py uses it)


def check(path):
    d = json.load(open(path))
    if d.get("start_section") and not d.get("tiles"):  # 3D only: no side-on part at all
        print(f"{os.path.basename(path):12s} {d['name']:20s} a 3D level (nothing side-on to check) OK")
        return True
    rows = d["tiles"]
    h, w = len(rows), max(len(r) for r in rows)
    grid = [list(r.ljust(w, ".")) for r in rows]
    ents = d.get("entities", [])
    for e in ents:  # (levels saved by the in-game editor can hold 6.0 for 6)
        e["x"], e["y"] = int(e.get("x", 0)), int(e.get("y", 0))
    if d.get("start_section"):  # played wholly in 3D (its section's goal flag): nothing side-on to check
        print(f"{os.path.basename(path):12s} {d['name']:20s} a 3D level (nothing side-on to check) OK")
        return True
    if not any(e["type"] in GOALS for e in ents):
        # someone's level still being built in the editor: say so, don't fail on it
        print(f"{os.path.basename(path):12s} {d['name']:20s} in progress (no goal yet), not checked")
        return True
    gates = [e for e in ents if e["type"] == "gate"]
    sources = [e for e in ents if e["type"] in ("plate", "lever", "helper", "pswitch")]

    def solid(x, y, open_ch):
        if x < 0 or x >= w:
            return True
        if y < 0 or y >= h:
            return False
        if grid[y][x] in SOLID:
            return True
        for g in gates:
            ch = int(g.get("channel", 1))
            is_open = (ch in open_ch) != bool(g.get("invert", False))
            if not is_open and g["x"] == x and g["y"] - int(g.get("h", 3)) < y <= g["y"]:
                return True
        return False

    def standable_below(x, y, extra):
        if y + 1 >= h:
            return False
        return grid[y + 1][x] in STAND or (x, y) in extra or grid[y][x] == "|"  # (hanging on a ladder)

    def platforms():
        cells = set()
        for e in ents:
            if e["type"] in ("mover", "falling"):
                wd = int(e.get("w", 3))
                pts = [(0, 0)]
                if e["type"] == "mover":
                    pts = [tuple(int(round(float(v))) for v in p.split(",")) for p in str(e.get("path", "0,0")).split()]
                # every cell along the path segments
                for (ax, ay), (bx, by) in zip(pts, pts[1:] + pts[-1:]):
                    steps = max(abs(bx - ax), abs(by - ay), 1)
                    for s in range(steps + 1):
                        px = ax + (bx - ax) * s // steps
                        py = ay + (by - ay) * s // steps
                        for i in range(wd):
                            cells.add((e["x"] + px + i, e["y"] + py - 1))
        return cells

    springs = {(e["x"], e["y"]) for e in ents if e["type"] == "spring"}
    springs |= {(x, y) for y in range(h - 1) for x in range(w) if grid[y + 1][x] == "N"}  # bounce blocks
    springs |= {(e["x"], e["y"]) for e in ents if e["type"] == "geyser"}  # steam vents launch you like springs
    # warp pipes: standing on one (either column) leads to its destination's top
    warp_by_id = {str(e.get("id", "")): e for e in ents if e["type"] == "warp"}
    warps = {}
    for e in ents:
        dest = warp_by_id.get(str(e.get("to", ""))) if e["type"] == "warp" else None
        if dest is not None:
            for i in range(2):
                warps[(e["x"] + i, e["y"] - 1)] = (dest["x"], dest["y"] - 1)

    def bfs(open_ch, jump):
        extra = platforms()
        start = tuple(d["spawn"])
        seen = {start}
        todo = [start]
        while todo:
            x, y = todo.pop()
            if (x, y) in warps and warps[(x, y)] not in seen:
                seen.add(warps[(x, y)])
                todo.append(warps[(x, y)])
            up = jump + (SPRING if (x, y) in springs else 0)
            for dx in range(-REACH, REACH + 1):
                tx = x + dx
                if tx < 0 or tx >= w:
                    continue
                for ty in range(max(0, y - up), h - 1):
                    if (tx, ty) in seen or solid(tx, ty, open_ch) or not standable_below(tx, ty, extra):
                        continue
                    apex = min(y, ty) - (up if ty <= y else 1)
                    if dx == 0 and ty > y:
                        pass  # falling straight down through nothing
                    ok = True
                    step = 1 if dx > 0 else -1
                    for cx in range(x + step, tx, step) if dx != 0 else []:
                        if all(solid(cx, cy, open_ch) for cy in range(max(0, apex), max(y, ty) + 1)):
                            ok = False
                            break
                    if ok and ty < y:
                        # going up: need headroom above the start column
                        if all(solid(x, cy, open_ch) for cy in range(ty, y)):
                            ok = False
                    if ok:
                        seen.add((tx, ty))
                        todo.append((tx, ty))
        return seen

    open_ch = set()  # arenas count as beaten: their channel is off, so their doors are open
    while True:
        seen = bfs(open_ch, JUMP)
        newly = set()
        for s in sources:
            ch = int(s.get("channel", 1))
            if ch not in open_ch and any(abs(sx - s["x"]) <= 2 and abs(sy - s["y"]) <= 1 for sx, sy in seen):
                newly.add(ch)
        if not newly:
            break
        open_ch |= newly
    coop = bfs(open_ch, COOP_JUMP)
    REACHED[path] = seen | coop

    def near(target, cells, rows):
        tx, ty = target
        return any(abs(sx - tx) <= 2 and 0 <= sy - ty <= rows + (SPRING if (sx, sy) in springs else 0)
                   for sx, sy in cells)

    problems = []
    goal = [e for e in ents if e["type"] in GOALS]
    if not goal:
        problems.append("no goal")
    elif not near((goal[0]["x"], goal[0]["y"]), seen, 1):
        problems.append("GOAL UNREACHABLE")
    medals = []
    for e in ents:
        if e["type"] == "medal":
            t = (e["x"], e["y"])
            if near(t, seen, JUMP):
                medals.append(f"m{e.get('n', 1)}:ok")
            elif near(t, coop, COOP_JUMP):
                medals.append(f"m{e.get('n', 1)}:co-op")
            else:
                medals.append(f"m{e.get('n', 1)}:UNREACHABLE")
                problems.append(f"medal {e.get('n', 1)} unreachable")
        if e["type"] == "captive" and not near((e["x"], e["y"]), seen, 2):
            problems.append(f"captive at {e['x']} unreachable")
        if e["type"] == "chest" and not near((e["x"], e["y"]), coop, 1):
            problems.append(f"chest at {e['x']} unreachable")
    # A gate that's only open while a plate is held down shuts the last of the
    # group out, unless they can leave a mount on the plate. (Solo is fine: a
    # plate that wants more players than there are latches in the game.)
    mounts_x = [e["x"] for e in ents if e["type"] == "mount"]
    for g in gates:
        ch = int(g.get("channel", 1))
        if bool(g.get("invert", False)) or ch not in open_ch:
            continue
        feeds = [s for s in sources if int(s.get("channel", 1)) == ch]
        if all(s["type"] == "plate" and not s.get("latch", False) for s in feeds) and not any(mx < g["x"] for mx in mounts_x):
            problems.append(f"gate at {g['x']} only opens while its plate is held (latch the plate or put a mount before it)")
    secrets = []
    hidden = sum(r.count("H") for r in rows)
    bricks = sum(r.count("C") for r in rows)
    rooms = [e for e in ents if e["type"] == "room"]
    if hidden:
        secrets.append(f"{hidden}H")
    if bricks:
        secrets.append(f"{bricks}C")
    for i, r in enumerate(rooms):
        inside = [(sx, sy) for sx, sy in seen if r["x"] <= sx < r["x"] + int(r.get("w", 24))]
        secrets.append(f"room{i + 1}:" + ("ok" if inside else "UNREACHABLE"))
        if not inside:
            problems.append(f"bonus room {i + 1} unreachable")
    for e in ents:
        if e["type"] == "warp" and e.get("to") and str(e["to"]) not in warp_by_id:
            problems.append(f"warp {e.get('id')} leads to missing warp {e['to']}")
    ns = sorted(e.get("n", 1) for e in ents if e["type"] == "medal")
    if ns != [1, 2, 3]:
        problems.append(f"medals numbered {ns}, want [1, 2, 3]")
    print(f"{os.path.basename(path):12s} {d['name']:20s} {' '.join(medals):34s} {' '.join(secrets):22s} "
          f"{'OK' if not problems else '; '.join(problems)}")
    return not problems


if __name__ == "__main__":
    files = sys.argv[1:] or sorted(os.path.join(ROOT, "levels", f) for f in os.listdir(os.path.join(ROOT, "levels")) if f.endswith(".json"))
    ok = all([check(f) for f in files])
    sys.exit(0 if ok else 1)
