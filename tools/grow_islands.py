"""Makes every campaign island bigger (2026-11-27): 30 x 20 -> 44 x 30, the new land to the east and south.

Nothing already on an island moves: the old cells keep their coordinates, and props, entities and nodes are only
ever added at the end of their lists (the save remembers taken coins, chests and blocks by their place in those
lists), so progress carries over. World 1's memorial garden keeps its shore: no new land below it.

The new land: organic blobs joined to the old coast, themed ground with patches of the island's other grounds,
a hill or two (smooth rises, a plateau on top), a pond to swim in, scenery from the island's own set, a coin
trail over the hill, two chests, a couple of the island's enemies, and a guide with something to say. Then each
island's boss chain (its 3D boss level and bonus level, after its boss level) moves out into it, numbered in
order: each one further on from the Start, with path tiles laid to it. The path tiles an earlier placement laid
(tools/renumber_islands.py) are put back to the ground the shipped v48 island had there (`--old`).

    python tools/grow_islands.py --old <folder of the v48 maps> [--dry]
"""
import collections, json, math, os, random, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import renumber_islands as R  # noqa: E402
import tidy_islands as T  # noqa: E402

ROOT = R.ROOT
W2, D2 = 44, 30
OLD_W, OLD_D = 30, 20
SCENERY = {"rock", "pine", "crystal", "hedge", "tree", "palm", "cactus", "mushroom", "flower", "bush", "decor", "snowman"}
PATCHES = {"world_1": ["f"], "world_2": ["i"], "world_3": ["m"], "dragon_roost": ["r"], "wild_west": ["s", "r"],
           "pirate_cove": ["g"], "sunscorch_desert": ["t"], "planet_zorb": ["y"]}  # (each island's patch grounds)
NO_POND = {"dragon_roost"}  # (its pools draw as lava there)
GUIDE_LINES = {
    "world_1": ["The meadow keeps going past the hills!", "Boss rematches wait out this way."],
    "world_2": ["Fresh snow out east!", "Mind the ice by the pond."],
    "world_3": ["The hollow grows darker this way...", "Two kings sleep beyond the hill."],
    "dragon_roost": ["The roost's high ground goes on!", "Dragons watch from the far rocks."],
    "wild_west": ["More range to ride out here, partner.", "The rodeo's down the trail."],
    "pirate_cove": ["New shores, new treasure!", "Check the chests past the pond."],
    "sunscorch_desert": ["The dunes roll on and on.", "Tombs lie past the oasis."],
    "planet_zorb": ["Uncharted craters ahead!", "Something landed past the hill."],
}


def resize(m):
    m["height"] = [r + "0" * (W2 - len(r)) for r in m["height"]] + ["0" * W2] * (D2 - len(m["height"]))
    m["ground"] = [r + "." * (W2 - len(r)) for r in m["ground"]] + ["." * W2] * (D2 - len(m["ground"]))
    m["size"] = [W2, D2]


def new_land(m, name, rng):
    """The cells of new land: blobs in the new strip, each joined to the old land."""
    G = m["ground"]
    old_land = {(x, z) for z in range(OLD_D) for x in range(OLD_W) if G[z][x] != "."}
    allowed = lambda x, z: 1 <= x <= W2 - 2 and 1 <= z <= D2 - 2 and (x >= OLD_W - 2 or z >= OLD_D - 2) \
        and not (name == "world_1" and x <= 15 and z >= 14)  # (the memorial's shore stays a shore)
    land = set()
    centres = []
    for i in range(7):
        for _ in range(60):
            if i % 2 == 0:
                cx, cz = rng.randint(OLD_W, W2 - 6), rng.randint(3, D2 - 4)
            else:
                cx, cz = rng.randint(10, W2 - 6), rng.randint(OLD_D, D2 - 4)
            if allowed(cx, cz) and all(math.dist((cx, cz), c) > 6 for c in centres):
                break
        centres.append((cx, cz))
        rx, rz = rng.uniform(3.5, 6.5), rng.uniform(3.0, 5.5)
        for z in range(D2):
            for x in range(W2):
                wob = 1.0 + 0.18 * math.sin(x * 1.3 + i) * math.cos(z * 1.1 - i)
                if ((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2 <= wob and allowed(x, z):
                    land.add((x, z))
    # join each blob (and so the whole new land) to the old land with a broad causeway
    for cx, cz in centres:
        if not old_land:
            break
        tx, tz = min(old_land, key=lambda c: math.dist(c, (cx, cz)))
        steps = int(max(abs(tx - cx), abs(tz - cz))) + 1
        for s in range(steps + 1):
            x = round(cx + (tx - cx) * s / steps)
            z = round(cz + (tz - cz) * s / steps)
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    if allowed(x + dx, z + dz) and (x + dx, z + dz) not in old_land:
                        land.add((x + dx, z + dz))
    return land - old_land, centres


def run(name, old_dir, dry):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    if m["size"][0] >= W2:
        print("%s: already grown" % name)
        return
    rng = random.Random(name + "-grow")
    old = json.load(open(os.path.join(old_dir, name + ".json"), encoding="utf-8"))
    G = [list(r) for r in m["ground"]]
    for z, row in enumerate(old["ground"]):  # (the earlier placement's path tiles: the old ground again)
        for x, ch in enumerate(row):
            if G[z][x] == "p" and ch != "p":
                G[z][x] = ch
    m["ground"] = ["".join(r) for r in G]
    n_props, n_ents, n_nodes = len(m["props"]), len(m.get("entities", [])), len(m["nodes"])
    resize(m)
    land, centres = new_land(m, name, rng)
    base = {"meadow": "g", "snow": "n", "haunt": "h", "cave": "c", "castle": "k", "manor": "h", "west": "d",
            "pirate": "s", "desert": "s", "alien": "z"}.get(m["theme"], "g")
    others = PATCHES.get(name, [base])
    G = [list(r) for r in m["ground"]]
    H = [list(r) for r in m["height"]]
    for x, z in land:
        G[z][x] = base
    for i in range(10):  # small patches of the island's other grounds, ragged edged
        cx, cz = rng.choice(sorted(land))
        ch = rng.choice(others)
        r = rng.uniform(1.0, 2.0)
        for x, z in land:
            if math.dist((x, z), (cx, cz)) <= r + 0.6 * math.sin(x * 2.1 + z * 1.7 + i):
                G[z][x] = ch
    # hills: a smooth rise to a plateau (one step a ring, so every slope is walkable)
    hills = []
    for cx, cz in sorted(centres, key=lambda c: rng.random())[:3]:
        if (cx, cz) not in land:
            continue
        top = 2 if rng.random() < 0.6 else 3
        for x, z in land:
            d = math.dist((x, z), (cx, cz))
            lvl = max(0, min(top, int(top + 1.2 - d * 0.75)))
            if lvl > int(H[z][x]):
                H[z][x] = str(lvl)
        hills.append((cx, cz, top))
    # a pond on flat ground, ringed by land (Pool: swim and dive)
    flat = [c for c in sorted(land) if H[c[1]][c[0]] == "0" and all(
        (c[0] + dx, c[1] + dz) in land and H[c[1] + dz][c[0] + dx] == "0" for dx in range(-2, 4) for dz in range(-2, 3))]
    pond = set()
    if flat and name not in NO_POND:
        px, pz = rng.choice(flat)
        pond = {(px + dx, pz + dz) for dx in range(0, 3) for dz in range(0, 2)}
        for x, z in pond:
            G[z][x] = "w"
    m["ground"] = ["".join(r) for r in G]
    m["height"] = ["".join(r) for r in H]

    # the boss chain out into the new land, in order
    nodes = {n["id"]: n for n in m["nodes"]}
    start = next(n["cell"] for n in m["nodes"] if n["type"] == "start")
    far = T.walk_dist(m, start)
    guides = [tuple(e["cell"]) for e in m.get("entities", []) if e.get("type") == "guide"]
    has_paths = sum(r.count("p") for r in old["ground"]) >= 10
    for anchor, chain, nxt in T.CHAINS[name]:
        others_at = [n["cell"] for k, n in nodes.items() if k not in chain] + [list(g) for g in guides]
        earlier = [tuple(n["cell"]) for k, n in nodes.items() if k not in chain and k != anchor]
        found = None
        for gap, reach, dh, onward in ((3, 7, 1, True), (3, 8, 2, True), (3, 9, 2, True), (3, 8, 2, False)):
            found = T.place_chain(m, name, chain, nodes[anchor]["cell"], nodes[nxt]["cell"] if nxt else None,
                                  others_at, earlier, far, gap, reach, dh, onward)
            if found is not None:
                break
        if found is None:
            print("%s: no room after %s" % (name, anchor))
            continue
        for nid, cell in zip(chain, found[1]):
            nodes[nid]["cell"] = cell
        if has_paths:
            at = {tuple(n["cell"]) for n in m["nodes"]}
            ids = [anchor] + chain + ([nxt] if nxt else [])
            for a, b in zip(ids, ids[1:]):
                R.lay_path(m, nodes[a]["cell"], nodes[b]["cell"], at)
        print("%s: %s" % (name, [(c, nodes[c]["cell"]) for c in [anchor] + chain]))

    # anything in a node's way steps aside (moved, never removed: its place in the list is its save key)
    taken = {tuple(n["cell"]) for n in m["nodes"]} | {tuple(e["cell"]) for e in m.get("entities", [])}
    used = taken | {tuple(p["cell"]) for p in m["props"] if "cell" in p}
    node_cells = {tuple(n["cell"]) for n in m["nodes"]}
    G = m["ground"]

    def free(c):
        x, z = c
        return 0 < x < W2 - 1 and 0 < z < D2 - 1 and G[z][x] not in ".wpb" and c not in used

    for p in m["props"]:
        c = tuple(p.get("cell", (-1, -1)))
        if c in node_cells or any(R.cheb(c, nc) <= 0 for nc in node_cells):
            spots = sorted((c2 for c2 in land if free(c2) and min(R.cheb(c2, nc) for nc in node_cells) >= 2),
                           key=lambda c2: R.man(c2, c))
            if spots:
                used.discard(c)
                p["cell"] = list(spots[0])
                used.add(spots[0])

    open_land = [c for c in sorted(land) if free(c) and min(R.cheb(c, nc) for nc in node_cells) >= 2]
    rng.shuffle(open_land)

    def take(pred=lambda c: True):
        for i, c in enumerate(open_land):
            if pred(c) and c not in used:
                used.add(c)
                open_land.pop(i)
                return list(c)
        return None

    # scenery from the island's own set
    kinds = collections.Counter(p["type"] for p in old["props"] if p["type"] in SCENERY)
    pool = [k for k, n in kinds.items() for _ in range(n)] or ["rock"]
    big = [k for k in ("tree", "pine", "palm", "cactus", "crystal", "mushroom", "hedge") if k in kinds] or pool
    groves = [rng.choice(sorted(land)) for _ in range(4)]  # (clumps of the island's bigger scenery)
    for gx, gz in groves:
        for c in list(open_land):
            if math.dist(c, (gx, gz)) <= 2.2 and rng.random() < 0.55 and c not in used:
                used.add(c)
                open_land.remove(c)
                m["props"].append({"type": rng.choice(big), "cell": list(c)})
    for c in list(open_land):
        if rng.random() < 0.16 and c not in used and all(R.cheb(c, pc) > 0 for pc in pond):
            used.add(c)
            open_land.remove(c)
            p = {"type": rng.choice(pool), "cell": list(c)}
            for src in old["props"]:  # (a kind's own settings, as the island has it: a decor's variant...)
                if src["type"] == p["type"]:
                    p.update({k: v for k, v in src.items() if k not in ("type", "cell")})
                    break
            m["props"].append(p)
    # a coin trail up the first hill and over its top
    if hills:
        cx, cz, top = hills[0]
        for i in range(9):
            a = i * 0.55
            c = (round(cx + math.cos(a) * (3.2 - i * 0.3)), round(cz + math.sin(a) * (3.2 - i * 0.3)))
            if c in land and c not in used and G[c[1]][c[0]] not in "w":
                used.add(c)
                m["props"].append({"type": "coin", "cell": list(c)})
    # chests, enemies and a guide
    ents = m.setdefault("entities", [])
    for tier in ("auto", "auto"):
        c = take(lambda c: int(m["height"][c[1]][c[0]]) >= 1) or take()
        if c:
            ents.append({"type": "chest", "cell": c, "tier": tier})
    foes = [e["type"] for e in old.get("entities", []) if e["type"] not in ("chest", "secret_hat", "guide", "mount")]
    for _ in range(2):
        if foes:
            c = take(lambda c: min(R.cheb(c, nc) for nc in node_cells) >= 4)
            if c:
                ents.append({"type": rng.choice(foes), "cell": c})
    skin = next((e.get("skin", "green") for e in old.get("entities", []) if e["type"] == "guide"), "green")
    # (its bubble over the cells north of it: no node or sign there)
    c = take(lambda c: not any(abs(n[0] - c[0]) <= 2 and -3 <= n[1] - c[1] <= 2 for n in node_cells))
    if c:
        ents.append({"type": "guide", "cell": c, "lines": GUIDE_LINES[name], "skin": skin})

    assert len(m["props"]) >= n_props and len(ents) >= n_ents and len(m["nodes"]) == n_nodes
    if name == "world_1":
        assert any(p.get("text") == "In memory of Quoats" and p["cell"] == [6, 16] for p in m["props"])
    print("   %d new land cells, %d hills, pond %s, +%d props, +%d entities" % (
        len(land), len(hills), bool(pond), len(m["props"]) - n_props, len(ents) - n_ents))
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(R.fmt(m))


if __name__ == "__main__":
    old_dir = sys.argv[sys.argv.index("--old") + 1]
    for n in T.CHAINS:
        run(n, old_dir, "--dry" in sys.argv)
