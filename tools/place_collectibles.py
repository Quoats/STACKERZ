"""Places the collectibles in the campaign levels (run again any time: it replaces its own):

  seeds .......... SEEDS_PER_LEVEL per level ("seed", n = 1..5), one in each fifth of the level,
                   on the most out-of-the-way ledge there (higher up, away from the floor most
                   players run along), never on spikes, in liquid or on top of something else
  golden sprout .. one per world ("golden_sprout", in the level's world's colour of gold), much
                   harder to find: in a bonus room if the world has one, else on the highest,
                   furthest-off ledge of its last level but one

Every spot is somewhere you can stand (a solid or one-way top with air over it), so it can be
reached. The world order matches Session.WORLDS.
"""
import json
import os
import random

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LEVELS = os.path.join(ROOT, "levels")
SEEDS_PER_LEVEL = 5
WORLDS = [
    ["w1_1", "w1_2", "w1_3", "w1_4"],
    ["w2_1", "w2_2", "w2_3", "w2_4"],
    ["w3_1", "w3_2", "w3_3", "w3_4", "w3_5", "w3_6", "w3_7", "w3_8"],
    ["roost_1", "roost_2", "roost_3", "roost_4"],
    ["w5_1", "w5_2", "w5_3", "w5_4"],
    ["w6_1", "w6_2", "w6_3", "w6_4"],
    ["w7_1", "w7_2", "w7_3", "w7_4"],
    ["w8_1", "w8_2", "w8_3", "w8_4"],
]
SOLID = set("#%p^B?CIN<>X")
STAND_ON = (SOLID - set("^NX")) | {"="}   # (not spikes, bounce blocks or crumbling blocks)
MINE = ("seed", "golden_sprout")


def load(name):
    with open(os.path.join(LEVELS, name + ".json"), encoding="utf-8") as f:
        return json.load(f)


def save(name, d):
    path = os.path.join(LEVELS, name + ".json")
    with open(path, encoding="utf-8") as f:
        old = f.read()
    # keep the files' own compact layout: rewrite only the entities line(s)
    text = json.dumps(d, separators=(", ", ": "))
    try:
        head = old[:old.index('"entities"')]
        ents = json.dumps(d["entities"], separators=(", ", ": "))
        tail = old[old.index('"entities"'):]
        depth, i = 0, tail.index("[")
        for j in range(i, len(tail)):
            if tail[j] == "[":
                depth += 1
            elif tail[j] == "]":
                depth -= 1
                if depth == 0:
                    break
        text = head + '"entities": ' + ents + tail[j + 1:]
    except ValueError:
        pass
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def rooms_of(d):
    out = []
    for e in d["entities"]:
        if e.get("type") == "room":
            w, h = int(e.get("w", 10)), int(e.get("h", 8))
            out.append((int(e["x"]), int(e["y"]) - h + 1, w, h))
    return out


def in_rect(x, y, r):
    rx, ry, rw, rh = r
    return rx <= x < rx + rw and ry <= y < ry + rh


def spots(d, inside=None):
    """Standable cells (the air cell you'd stand in): [(x, y, height_above_floor)]."""
    t = d["tiles"]
    h, w = len(t), len(t[0])
    rooms = rooms_of(d)
    taken = {(int(e["x"]), int(e["y"])) for e in d["entities"] if "x" in e and e.get("type") not in MINE}
    sx, sy = d.get("spawn", [3, 12])
    floor = {}
    for x in range(w):
        for y in range(h - 1, 0, -1):
            if t[y][x] in STAND_ON and t[y - 1][x] not in SOLID:
                floor[x] = y
                break
    out = []
    for y in range(2, h - 1):
        for x in range(2, w - 2):
            if t[y][x] in SOLID or t[y][x] in "~=" or t[y - 1][x] in SOLID or t[y + 1][x] not in STAND_ON:
                continue
            if any((x + dx, y + dy) in taken for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                continue
            if abs(x - sx) < 4 and abs(y - sy) < 4:
                continue
            room = any(in_rect(x, y, r) for r in rooms)
            if inside is not None and room != inside:
                continue
            up = max(floor.get(x, y + 1) - (y + 1), 0)
            out.append((x, y, up))
    return out


def place_seeds(name, d, rng):
    d["entities"] = [e for e in d["entities"] if e.get("type") != "seed"]
    cand = spots(d, inside=False)
    if not cand:
        return 0
    w = len(d["tiles"][0])
    xs = [c[0] for c in cand]
    lo, hi = min(xs), max(xs)
    placed = []
    for i in range(SEEDS_PER_LEVEL):
        a = lo + (hi - lo) * i / SEEDS_PER_LEVEL
        b = lo + (hi - lo) * (i + 1) / SEEDS_PER_LEVEL
        band = [c for c in cand if a <= c[0] < b and all(abs(c[0] - p[0]) > 6 for p in placed)]
        if not band:
            continue
        band.sort(key=lambda c: (c[2] + rng.random() * 2.5), reverse=True)
        pick = band[min(len(band) - 1, rng.randrange(0, 3))]  # (one of the most out-of-the-way few)
        placed.append(pick)
        d["entities"].append({"type": "seed", "x": pick[0], "y": pick[1], "n": len(placed)})
    return len(placed)


def place_golden(world, names, levels, rng):
    for n in names:
        levels[n]["entities"] = [e for e in levels[n]["entities"] if e.get("type") != "golden_sprout"]
    best = None
    middle = names[1:-1] or names  # (not the first level, nor the boss at the end)
    order = middle[len(middle) // 2:] + middle[:len(middle) // 2]
    for n in order:  # the top of a middle level's bonus room: well off the beaten track
        c = spots(levels[n], inside=True)
        if c:
            c.sort(key=lambda s: s[2], reverse=True)
            best = (n, c[0])
            break
    if best is None:
        n = names[-2] if len(names) > 1 else names[0]
        c = spots(levels[n], inside=False)
        c.sort(key=lambda s: (s[2], abs(s[0] - len(levels[n]["tiles"][0]) / 2) * -0.05), reverse=True)
        best = (n, c[0])
    n, s = best
    levels[n]["entities"].append({"type": "golden_sprout", "x": s[0], "y": s[1], "world": world})
    return n, s


def main():
    rng = random.Random(1717)
    levels = {n: load(n) for names in WORLDS for n in names}
    seeds = 0
    for world, names in enumerate(WORLDS):
        for n in names:
            seeds += place_seeds(n, levels[n], rng)
        where, s = place_golden(world, names, levels, rng)
        print(f"world {world + 1}: golden sprout in {where} at {s[0]},{s[1]} ({s[2]} up)")
    for n, d in levels.items():
        save(n, d)
    print(f"seeds placed: {seeds}")


if __name__ == "__main__":
    main()
