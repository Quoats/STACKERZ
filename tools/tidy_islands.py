"""Re-places the boss chains on the islands (the 3D boss level and the two-boss bonus level after each island's
boss level) so the numbers read in order: each one further along from the Start than the one before (by walking
distance over the land), out in open ground away from the island's earlier levels and houses, with path tiles
laid to it. The path tiles an earlier placement laid (tools/renumber_islands.py) come up first: put back to the
ground the shipped v48 islands had there (`--old` folder). Run once (2026-11-27).

    python tools/tidy_islands.py --old <folder of the v48 maps> [--dry]
"""
import collections, json, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import renumber_islands as R  # noqa: E402

ROOT = R.ROOT
CHAINS = {  # island: [(boss level, [the chain after it], the fixed node after the chain or None)]
    "world_1": [("1-4", ["1-5", "1-6", "1-7"], None)],
    "world_2": [("2-4", ["2-5", "2-6"], None)],
    "world_3": [("3-4", ["3-5"], "3-6"), ("3-9", ["3-10"], None)],
    "dragon_roost": [("4-4", ["4-5"], None)],
    "wild_west": [("5-4", ["5-5", "5-6"], None)],
    "pirate_cove": [("6-4", ["6-5", "6-6"], None)],
    "sunscorch_desert": [("7-4", ["7-5", "7-6"], None)],
    "planet_zorb": [("8-4", ["8-5", "8-6"], None)],
}
MEMORIAL = (6, 16)  # World 1's memorial garden stays quiet


def walk_dist(m, start):
    """Steps over land (not the sea, not a pool) from the Start to every cell."""
    G = m["ground"]
    h, w = len(G), len(G[0])
    d = {tuple(start): 0}
    q = collections.deque([tuple(start)])
    while q:
        x, z = q.popleft()
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, nz = x + dx, z + dz
            if 0 <= nx < w and 0 <= nz < h and (nx, nz) not in d and G[nz][nx] not in ".w":
                d[(nx, nz)] = d[(x, z)] + 1
                q.append((nx, nz))
    return d


def candidates(m, name, prev, nxt, others, earlier, far, prev_far, gap, reach, dh=1, onward=True):
    out = []
    for score, c in R.candidates(m, prev, nxt, others, gap, reach, dh):
        if c not in far or (onward and far[c] <= prev_far + 2):
            continue  # (on from the one before, not back toward the Start)
        if name == "world_1" and R.cheb(c, MEMORIAL) <= 3:
            continue
        near = sum(1 for o in earlier if R.cheb(c, o) <= 4)
        out.append((score + 2.5 * near - 0.35 * far[c], c))
    out.sort()
    return out


def place_chain(m, name, chain, prev, nxt, others, earlier, far, gap, reach, dh=1, onward=True):
    if not chain:
        return (0.0, [])
    best = None
    last = len(chain) == 1
    for score, c in candidates(m, name, prev, nxt if last else None, others, earlier, far, far.get(tuple(prev), 0),
                               gap, reach, dh, onward)[:14]:
        rest = place_chain(m, name, chain[1:], c, nxt, others + [c], earlier, far, gap, reach, dh, onward)
        if rest is not None and (best is None or score + rest[0] < best[0]):
            best = (score + rest[0], [list(c)] + rest[1])
    return best


def run(name, old_dir, dry):
    path = os.path.join(ROOT, "maps", name + ".json")
    m = json.load(open(path, encoding="utf-8"))
    old = json.load(open(os.path.join(old_dir, name + ".json"), encoding="utf-8"))
    # the path tiles the earlier placement laid: back to the ground that was there
    G = [list(r) for r in m["ground"]]
    for z, row in enumerate(old["ground"]):
        for x, ch in enumerate(row):
            if G[z][x] == "p" and ch != "p":
                G[z][x] = ch
    m["ground"] = ["".join(r) for r in G]
    nodes = {n["id"]: n for n in m["nodes"]}
    start = next(n["cell"] for n in m["nodes"] if n["type"] == "start")
    far = walk_dist(m, start)
    things = [tuple(e["cell"]) for e in m.get("entities", []) if e.get("type") == "guide"]
    has_paths = sum(r.count("p") for r in old["ground"]) >= 10
    for anchor, chain, nxt in CHAINS[name]:
        others = [n["cell"] for k, n in nodes.items() if k not in chain] + [list(t) for t in things]
        earlier = [tuple(n["cell"]) for k, n in nodes.items() if k not in chain and k != anchor]
        found = None
        # (tightest first; then down off a hill top two steps; then, at the far end of an island, anywhere open)
        for gap, reach, dh, onward in ((3, 6, 1, True), (3, 7, 1, True), (3, 8, 2, True), (2, 8, 2, True),
                                       (3, 7, 2, False), (2, 8, 2, False)):
            found = place_chain(m, name, chain, nodes[anchor]["cell"], nodes[nxt]["cell"] if nxt else None, others,
                                earlier, far, gap, reach, dh, onward)
            if found is not None:
                break
        if found is None:
            print("%s: no room after %s, left as it is" % (name, anchor))
            continue
        for nid, cell in zip(chain, found[1]):
            nodes[nid]["cell"] = cell
            room = set(R.near_cells(tuple(cell)))
            m["props"] = [t for t in m["props"] if not (t.get("type") in R.SOFT and tuple(t.get("cell", (-1, -1))) in room)]
        if has_paths:
            at = {tuple(n["cell"]) for n in m["nodes"]}
            ids = [anchor] + chain + ([nxt] if nxt else [])
            for a, b in zip(ids, ids[1:]):
                R.lay_path(m, nodes[a]["cell"], nodes[b]["cell"], at)
        print("%s: %s" % (name, [(c, nodes[c]["cell"], far.get(tuple(nodes[c]["cell"]))) for c in [anchor] + chain]))
    if name == "world_1":
        assert any(p.get("text") == "In memory of Quoats" and p["cell"] == [6, 16] for p in m["props"])
    if not dry:
        open(path, "w", encoding="utf-8", newline="\n").write(R.fmt(m))


if __name__ == "__main__":
    old_dir = sys.argv[sys.argv.index("--old") + 1]
    for n in CHAINS:
        run(n, old_dir, "--dry" in sys.argv)
