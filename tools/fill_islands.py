"""Island content pass (2026-12-09): the open islands are 3x bigger than they were, but still hold about the
same handful of things, so most of the land is empty. This fills every island with things to find:

- hearts (an extra life) on the highest hilltops you can walk up to
- co-op secrets: a coin cache under a quake block (pound it together) and a cage a lever opens
- coin caches (seeds: 25 coins each out on an island) hidden in the thickest woods
- caged sprouts out in quiet corners (spin the cage to free them)
- item boxes along the paths, ? blocks, coin trails down the paths and coin rings on hilltops
- two more chests, more of the island's own enemies spread over the empty land
- two more guides (hints about the new finds), signs at the named places
- a warp pair: two pads at far ends of the island (crouch on one to zip to the other)

Everything it adds carries "src": "fill", so a rerun first takes its own things out and lays them again
(same seed: the same result). Nothing else is moved, deleted or reordered. The Quoats memorial (World 1,
[19,49]) and the ground round it are never touched.

    python tools/fill_islands.py [--dry]
"""
import collections
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import renumber_islands as R  # noqa: E402
import make_open_islands as O  # noqa: E402

ROOT = R.ROOT
ISLANDS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
MEMORIAL = (19, 49)  # (World 1's grave, where the open-island growth put it)
NEG = "abcdefghij"
CLIMB = 6               # steps a player climbs on foot (MapCheck.CLIMB)
NOT_LAND = set(".wxqoeujvb")  # sea, pool, molten, crumble, bounce, conveyors, bridge
CALM = {"chest", "secret_hat", "guide", "mount", "spring", "medal", "chick", "heart", "seed", "golden_sprout",
        "captive", "item_box", "warp", "ladder", "sign", "helper", "checkpoint", "goal", "goal_interact", "gate",
        "plate", "lever", "pswitch", "target", "quake_block", "saw", "firebar", "cannon", "mover", "falling",
        "spike_trap", "arena", "bumper", "fan", "geyser"}
WATER_ENEMIES = {"shark", "puffer", "jelly"}

TIPS = {
    "meadow": [["Hearts grow on the tallest hills.", "Climb up there for an extra life!"],
               ["Somebody locked sprouts in cages!", "Spin a cage to break it open."]],
    "snow": [["The highest peaks hide hearts.", "Worth the climb, even in this cold."],
             ["Coins get buried in the thick pines.", "Poke around the woods!"]],
    "haunt": [["A cracked block, sealed tight...", "Ground-pound it together to break it."],
              ["Caged sprouts, crying in the dark.", "Spin the cages to set them free!"]],
    "castle": [["A warp pad crosses the whole roost.", "Crouch on it and hold on!"],
               ["Hearts rest on the high towers of rock.", "Climb, if you dare."]],
    "west": [["Rustlers caged up some sprouts.", "Spin 'em loose, partner!"],
             ["Two warp pads out on the range.", "Crouch on one to ride to the other."]],
    "pirate": [["Buried treasure in the thick palms!", "Coins, if you dig around."],
               ["Arr, a warp pad runs end to end.", "Crouch on it to sail across."]],
    "desert": [["The dunes at the top hold hearts.", "Climb high!"],
               ["Coins hide among the cactus groves.", "Look where nobody looks."]],
    "alien": [["Our warp pads link far corners.", "Crouch on one to beam across."],
              ["Hearts float on the highest ridges.", "Up, up, up!"]],
}
WARP_SIGN = "Crouch here to warp"


def char_h(ch):
    if ch.isdigit():
        return int(ch)
    if ch == "A":
        return 10
    i = NEG.find(ch)
    return -(i + 1) if i >= 0 else 0


class Isl:
    def __init__(self, m):
        self.m = m
        self.G = m["ground"]
        self.H = [[char_h(c) for c in row] for row in m["height"]]
        self.d, self.w = len(self.G), len(self.G[0])
        rel = m.get("relief") or []
        self.R = [[int(v) / 10.0 for v in str(r).split()] for r in rel]

    def inside(self, c):
        return 0 <= c[0] < self.w and 0 <= c[1] < self.d

    def ground(self, c):
        return self.G[c[1]][c[0]] if self.inside(c) else "."

    def land(self, c):
        return self.ground(c) not in NOT_LAND

    def h(self, c):
        x, z = c
        r = 0.0
        if self.R:
            r = (self.R[z][x] + self.R[z][x + 1] + self.R[z + 1][x] + self.R[z + 1][x + 1]) * 0.25
        return self.H[z][x] + r

    def flat(self, c, tol=1.2, but=None):
        """Land whose four neighbours are land within `tol` steps: somewhere a thing can sit
        (`but`: a neighbour left out, as the foot of the cliff under a ledge)."""
        if not self.land(c):
            return False
        hc = self.h(c)
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + dx, c[1] + dz)
            if n == but:
                continue
            if not self.land(n) or abs(self.h(n) - hc) > tol:
                return False
        return True


WALK_UP = 4.0    # steps up from cell to cell that is still a slope you walk up (steeper is a rock face:
                 # MapCollide.STEEP_NY over a 2-unit cell is about 4.2)
JUMP_UP = 6.5    # a rise nobody gets up without a ladder


def reach(isl, start, up):
    """Cells reached on foot from `start`: up at most `up` steps a cell, any drop."""
    seen = {start}
    todo = [start]
    while todo:
        c = todo.pop()
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            n = (c[0] + dx, c[1] + dz)
            if n not in seen and isl.land(n) and isl.h(n) - isl.h(c) <= up:
                seen.add(n)
                todo.append(n)
    return seen


def near_land(isl, c):
    """The land cell nearest c (a Start can stand on a spawn platform over the water)."""
    if isl.land(c):
        return c
    best = min(((x, z) for z in range(isl.d) for x in range(isl.w) if isl.land((x, z))),
               key=lambda q: (q[0] - c[0]) ** 2 + (q[1] - c[1]) ** 2)
    return best


def cheb(a, b):
    return max(abs(a[0] - b[0]), abs(a[1] - b[1]))


def run(name, dry, report):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    m["props"] = [p for p in m["props"] if p.get("src") != "fill"]
    m["entities"] = [e for e in m["entities"] if e.get("src") != "fill"]
    keep = ([(p.get("type"), p.get("text"), tuple(p["cell"])) for p in m["props"]],
            [(e.get("type"), tuple(e["cell"])) for e in m["entities"]])
    isl = Isl(m)
    theme = m["theme"]
    rng = random.Random("fill:" + name)
    added = collections.Counter()

    # cells that are taken, and cells things keep clear of
    nodes = [tuple(n["cell"]) for n in m["nodes"]]
    taken = set()
    for p in m["props"]:
        taken.add(tuple(p["cell"]))
    for e in m["entities"]:
        taken.add(tuple(e["cell"]))
    trees = collections.Counter()
    for p in m["props"]:
        if p["type"] in R.SOFT:
            trees[tuple(p["cell"])] += 1
    path_set = {(x, z) for z in range(isl.d) for x in range(isl.w) if isl.G[z][x] == "p"}
    at = {n["id"]: tuple(n["cell"]) for n in m["nodes"] if "id" in n}
    for pr in m["paths"]:  # (the routes between nodes: some islands draw no Path ground under them)
        pts = [at.get(pr[0])] + [tuple(q) for q in (pr[2] if len(pr) > 2 else [])] + [at.get(pr[1])]
        pts = [q for q in pts if q]
        for a, b in zip(pts, pts[1:]):
            steps = max(abs(b[0] - a[0]), abs(b[1] - a[1]), 1)
            for i in range(steps + 1):
                q = (round(a[0] + (b[0] - a[0]) * i / steps), round(a[1] + (b[1] - a[1]) * i / steps))
                if isl.land(q):
                    path_set.add(q)
    path_cells = sorted(path_set)
    start = next((tuple(n["cell"]) for n in m["nodes"] if n["type"] == "start"), (0, 0))
    placed = []  # (cell, kind) of what this run lays, for spacing

    def free(c, gap=3, node_gap=3, on_path=False, level=True):
        if not isl.inside(c) or c in taken or not (isl.flat(c) if level else isl.land(c)):
            return False
        if cheb(c, MEMORIAL) <= 6 and name == "world_1":
            return False
        if not on_path and c in path_set:
            return False
        if any(cheb(c, n) <= node_gap for n in nodes):
            return False
        return all(cheb(c, q) > gap for q, _ in placed)

    def put_ent(kind, c, **kw):
        e = {"type": kind, "cell": list(c)} | kw | {"src": "fill"}
        m["entities"].append(e)
        taken.add(c)
        placed.append((c, kind))
        added[kind] += 1
        return e

    def put_prop(kind, c, **kw):
        m["props"].append({"type": kind, "cell": list(c)} | kw | {"src": "fill"})
        taken.add(c)
        placed.append((c, kind))
        added[kind] += 1

    land_cells = [(x, z) for z in range(1, isl.d - 1) for x in range(1, isl.w - 1) if isl.land((x, z))]

    walk = {}
    try:
        import tidy_islands as T
        walk = T.walk_dist(m, start)
    except Exception:  # noqa: BLE001
        pass
    beside = [c for c in land_cells if c not in path_set and free(c, gap=0)
              and any((c[0] + dx, c[1] + dz) in path_set for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)))]
    # 2. co-op secrets: a coin cache sealed under a quake block (ground-pound it together), and a cage a
    # lever a few steps off opens
    walked = reach(isl, near_land(isl, start), WALK_UP)
    spots = [c for c in land_cells if c in walked and c not in path_set and free(c, gap=0)]
    rng.shuffle(spots)
    for c in spots:
        if free(c, gap=14):
            put_ent("seed", c, n=1)
            put_ent("quake_block", c, need=2, h=4)  # (tall enough that standing on it doesn't reach the find)
            put_prop("sign", next((q for q in ((c[0] + 2, c[1]), (c[0] - 2, c[1]), (c[0], c[1] + 2), (c[0], c[1] - 2))
                                   if free(q, gap=0)), (c[0] + 2, c[1])), text="Pound it together!")
            break
    for c in spots[len(spots) // 2:]:
        if not free(c, gap=14):
            continue
        lever = next((q for q in ((c[0] + dx, c[1] + dz) for dx, dz in ((5, 0), (-5, 0), (0, 5), (0, -5), (4, 3), (-4, -3)))
                      if q in walked and free(q, gap=2)), None)
        if lever:
            put_ent("captive", c, channel=7)
            put_ent("lever", lever, channel=7)
            break

    # 8. a warp pair, at the two quiet ends of the island farthest apart
    ends = [c for c in land_cells if c in walk and free(c, gap=0) and cheb(c, start) > 10]
    best, far = None, 0
    for a in ends[::7]:
        for b in ends[::11]:
            d = math.dist(a, b)
            if d > far and free(a, gap=12) and free(b, gap=12):
                best, far = (a, b), d
    if best:
        a, b = best
        put_ent("warp", a, id="fill_a", to="fill_b")
        put_ent("warp", b, id="fill_b", to="fill_a")
        for w in (a, b):
            for dx, dz in ((2, 0), (-2, 0), (0, 2), (0, -2)):
                s = (w[0] + dx, w[1] + dz)
                if free(s, gap=0):
                    put_prop("sign", s, text=WARP_SIGN)
                    break

    # 7. two guides with hints, signs at the named places
    skin = next((e.get("skin") for e in m["entities"] if e["type"] == "guide" and e.get("skin")), "green")
    tips = TIPS.get(theme, TIPS["meadow"])
    near_path = [c for c in beside if free(c, gap=0)]
    near_path.sort(key=lambda c: -walk.get(c, 0))
    guides = 0
    for c in near_path[len(near_path) // 4:]:
        if guides >= 2:
            break
        if free(c, gap=12) and all(cheb(c, tuple(e["cell"])) > 20 for e in m["entities"] if e["type"] == "guide"):
            put_ent("guide", c, lines=tips[guides], skin=skin)
            guides += 1
    # 1. hearts on the highest hilltops (a local top: nothing within 4 cells is higher), far apart
    tops = []
    for c in land_cells:
        if c not in walked or not free(c, gap=0):
            continue
        hc = isl.h(c)
        if all(isl.h(n) <= hc for n in ((c[0] + dx, c[1] + dz) for dx in range(-4, 5) for dz in range(-4, 5))
               if isl.inside(n) and isl.land(n)):
            tops.append((hc, c))
    tops.sort(reverse=True)
    hilltops = []
    for hc, c in tops:
        if all(cheb(c, q) > 18 for q in hilltops):
            hilltops.append(c)
    hearts = 0
    for c in hilltops:
        if hearts < 2 and free(c, gap=6):
            hearts += 1
            put_ent("heart", c)
    # coin rings round the next hilltops down
    rings = 0
    for c in hilltops[2:]:
        if rings >= 3:
            break
        ring = [(c[0] + dx, c[1] + dz) for dx, dz in ((2, 0), (1, 1), (0, 2), (-1, 1), (-2, 0), (-1, -1), (0, -2), (1, -1))]
        ring = [q for q in ring if free(q, gap=0)]
        if len(ring) >= 6:
            for q in ring:
                put_prop("coin", q)
            rings += 1

    # 3. coin caches deep in the woods (most trees round them)
    woods = []
    for c in land_cells:
        if trees[c] or not free(c, gap=0):
            continue
        n = sum(trees[(c[0] + dx, c[1] + dz)] for dx in range(-2, 3) for dz in range(-2, 3))
        if n >= 5:
            woods.append((n, rng.random(), c))
    woods.sort(reverse=True)
    caches = 0
    for n, _, c in woods:
        if caches >= 4:
            break
        if free(c, gap=12):
            put_ent("seed", c, n=caches + 2)
            caches += 1

    # 4. caged sprouts in quiet corners: far from the start and from any path
    quiet = [c for c in land_cells if c in walk and free(c, gap=0)
             and all(cheb(c, p) > 5 for p in path_cells[::3])]
    quiet.sort(key=lambda c: -walk.get(c, 0) + rng.random() * 40)
    cages = 0
    for c in quiet:
        if cages >= 3:
            break
        if free(c, gap=20):
            put_ent("captive", c)
            cages += 1

    # 5. item boxes beside the paths, ? blocks, coin trails down the paths
    rng.shuffle(beside)
    boxes = 0
    for c in beside:
        if boxes >= 4:
            break
        if free(c, gap=11):
            put_ent("item_box", c)
            boxes += 1
    blocks = 0
    for c in beside:
        if blocks >= 6:
            break
        if free(c, gap=10):
            put_prop("block", c)
            blocks += 1
    trails = 0
    starts = path_cells[:]
    rng.shuffle(starts)
    for c in starts:
        if trails >= 8:
            break
        for dx, dz in ((1, 0), (0, 1), (-1, 0), (0, -1)):
            run_ = [(c[0] + dx * i, c[1] + dz * i) for i in range(0, 9, 2)]
            if all(q in path_set and free(q, gap=0, node_gap=2, on_path=True) for q in run_) \
                    and all(cheb(run_[0], q) > 12 for q, k in placed if k == "coin"):
                for q in run_:
                    put_prop("coin", q)
                trails += 1
                break

    # 6. two more chests and more of the island's own enemies, out on the empty land
    open_land = [c for c in land_cells if free(c, gap=0) and cheb(c, start) > 12]
    rng.shuffle(open_land)
    chests = 0
    for c in open_land:
        if chests >= 2:
            break
        if free(c, gap=18):
            put_ent("chest", c, tier="auto")
            chests += 1
    kinds = [e for e in m["entities"] if e["type"] not in CALM and e["type"] not in WATER_ENEMIES
             and not e["type"].startswith("boss") and e.get("src") != "fill"]
    foes = 0
    for c in open_land:
        if foes >= 10 or not kinds:
            break
        if free(c, gap=9, node_gap=5):
            src = kinds[foes % len(kinds)]
            kw = {k: v for k, v in src.items() if k not in ("type", "cell", "src")}
            if "dir" in kw or rng.random() < 0.5:
                kw["dir"] = rng.choice([-1, 1])
            put_ent(src["type"], c, **kw)
            foes += 1

    signed = {p.get("text") for p in m["props"] if p["type"] == "sign"}
    signs = 0
    for area in m.get("areas", []):
        if signs >= 4:
            break
        label, ax, az = area[0], area[1], area[2]
        if label in signed:
            continue
        best = None
        for c in sorted(land_cells, key=lambda q: (q[0] - ax) ** 2 + (q[1] - az) ** 2)[:200]:
            if free(c, gap=4):
                best = c
                break
        if best:
            put_prop("sign", best, text=label)
            signs += 1

    # (append-only over what was there)
    assert [(p.get("type"), p.get("text"), tuple(p["cell"])) for p in m["props"][:len(keep[0])]] == keep[0]
    assert [(e.get("type"), tuple(e["cell"])) for e in m["entities"][:len(keep[1])]] == keep[1]
    if name == "world_1":
        assert any(p.get("text") == "In memory of Quoats" and p["cell"] == list(MEMORIAL) for p in m["props"])
    report.append("%s: %s" % (name, dict(added)))
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(O.fmt(m))


if __name__ == "__main__":
    report = []
    for n in ISLANDS:
        run(n, "--dry" in sys.argv, report)
    print("\n".join(report))
