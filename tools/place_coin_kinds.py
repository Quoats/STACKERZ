"""Places the special coins (CoinKinds in the game). Run again any time: it replaces its own.

  green coins ... ten ("green_coin", n = 1..10) tucked away in every level and on every island:
                  2D levels: one in each tenth of the level, on the most out-of-the-way standable spot there
                  (high up, off the floor most players run along; a bonus room counts); islands and 3D levels:
                  spread out over open land as far from the paths and from each other as it gets
  blue coins .... a blue switch and a set of blue coins (outlines until it's pressed): on World 1's island near the
                  Start, and in BLUE_LEVELS (an open stretch of floor with air over it)

Red coins need no placing: about 1 in 15 ordinary coins comes red by its cell (CoinKinds.ordinary), and a
"red_coin" entity places one by hand. Everything here is fixed (a seeded order, no randomness at play time).

    python tools/place_coin_kinds.py [--dry]
"""
import argparse
import glob
import json
import math
import os
import random

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
import sys  # noqa: E402
sys.path.insert(0, HERE)
import place_collectibles as pc  # noqa: E402  (the levels' files and their standable spots)

GREENS = 10
MINE = ("green_coin", "blue_coin", "blue_switch")
ISLANDS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
BLUE_ISLAND = "world_1"
BLUE_LEVELS = ["w1_2", "w2_1"]
BLUE_COINS = 8      # (round an island's switch)
BLUE_COINS_2D = 6   # (in an arc over a level's floor)
BAD_GROUND = set(".wxqpbteujvol")
LEVEL_SKIP = ("dev_level",)


# ============================================================================ 2D levels

def place_greens_2d(d, rng):
    d["entities"] = [e for e in d["entities"] if e.get("type") != "green_coin"]
    keep = pc.MINE
    pc.MINE = ("green_coin",)  # (the seeds and the rest count as taken: never on top of them)
    try:
        cand = pc.spots(d, inside=None)
    finally:
        pc.MINE = keep
    cand = [c for c in cand if (c[0], c[1]) not in {(int(e.get("x", -9)), int(e.get("y", -9))) for e in d["entities"]}]
    if not cand:
        return 0
    xs = [c[0] for c in cand]
    lo, hi = min(xs), max(xs) + 1
    placed = []
    for i in range(GREENS):
        a = lo + (hi - lo) * i / GREENS
        b = lo + (hi - lo) * (i + 1) / GREENS
        band = [c for c in cand if a <= c[0] < b and all(abs(c[0] - p[0]) > 3 or abs(c[1] - p[1]) > 3 for p in placed)]
        if not band:  # (a short level: anywhere not near the others)
            band = [c for c in cand if all(abs(c[0] - p[0]) > 2 or abs(c[1] - p[1]) > 2 for p in placed)]
        if not band:
            continue
        band.sort(key=lambda c: (c[2] + rng.random() * 2.0), reverse=True)
        pick = band[min(len(band) - 1, rng.randrange(0, 3))]
        placed.append(pick)
        d["entities"].append({"type": "green_coin", "x": pick[0], "y": pick[1], "n": len(placed)})
    return len(placed)


def place_blue_2d(d):
    """A blue switch on an open floor about a third of the way in, its coins in an arc over the floor ahead."""
    d["entities"] = [e for e in d["entities"] if e.get("type") not in ("blue_coin", "blue_switch")]
    t = d["tiles"]
    h, w = len(t), len(t[0])
    used = {(int(e["x"]), int(e["y"])) for e in d["entities"] if "x" in e}

    def air(x, y):
        return 0 <= x < w and 0 <= y < h and t[y][x] not in pc.SOLID and t[y][x] not in "~=^" and (x, y) not in used

    def floor(x, y):
        return 0 <= y + 1 < h and t[y + 1][x] in pc.STAND_ON

    sx = int(d.get("spawn", [3, 12])[0])
    order = sorted((x for x in range(w - 12) if abs(x - sx) > 14), key=lambda x: abs(x - w // 3))
    for x0 in order:
        for y in range(3, h - 1):
            run = range(x0, x0 + BLUE_COINS_2D + 2)
            if all(floor(x, y) and air(x, y) for x in run) and all(air(x, y - k) for x in run for k in range(1, 5)):
                d["entities"].append({"type": "blue_switch", "x": x0, "y": y, "set": 1, "time": 10})
                for i in range(BLUE_COINS_2D):
                    x = x0 + 2 + i
                    dy = 2 + (1 if 1 <= i <= BLUE_COINS_2D - 2 else 0) + (1 if 2 <= i <= BLUE_COINS_2D - 3 else 0)
                    d["entities"].append({"type": "blue_coin", "x": x, "y": y - dy, "set": 1})
                return (x0, y)
    return None


# ============================================================================ islands and 3D levels

def _char_h(c):
    if c.isdigit():
        return int(c)
    return 10 if c == "A" else 0


def open_land(m):
    """The map's open, safe cells to put a coin on, and how far each is from the paths (cells)."""
    w, d = m["size"]

    def g(x, z):
        return m["ground"][z][x] if 0 <= x < w and 0 <= z < d else "."

    def land(x, z):
        return g(x, z) not in BAD_GROUND

    def h(x, z):
        return _char_h(m["height"][z][x])

    taken = {}
    for n in m.get("nodes", []):
        taken[tuple(n["cell"])] = 3
    for e in m.get("entities", []):
        if e.get("type") not in MINE and "cell" in e:
            taken[tuple(e["cell"])] = 1
    for p in m.get("props", []):
        if "cell" in p:
            taken[tuple(p["cell"])] = 2 if p.get("type") in ("world_tree", "grove_tree", "house", "shop") else 0

    def free(x, z):
        return all(abs(x - c[0]) > r or abs(z - c[1]) > r for c, r in taken.items() if abs(x - c[0]) <= 3 and abs(z - c[1]) <= 3)

    def ok(x, z):  # open land whose neighbours aren't a sheer drop all round
        if not (2 <= x < w - 2 and 2 <= z < d - 2) or not land(x, z) or not free(x, z):
            return False
        nb = [h(x + dx, z + dz) for dx in (-1, 0, 1) for dz in (-1, 0, 1) if (dx or dz) and land(x + dx, z + dz)]
        return len(nb) >= 6 and min(nb) >= h(x, z) - 4

    paths = [(x, z) for z in range(d) for x in range(w) if g(x, z) in "ptb"]
    cells = [(x, z) for z in range(d) for x in range(w) if ok(x, z)]
    start = next((n["cell"] for n in m.get("nodes", []) if n.get("type") == "start"), [w // 2, d // 2])

    def away(c):
        if paths:
            return min(math.hypot(c[0] - px, c[1] - pz) for px, pz in paths[::3])
        return math.hypot(c[0] - start[0], c[1] - start[1]) * 0.3
    return cells, away, h, start


def place_greens_map(m):
    m["entities"] = [e for e in m.get("entities", []) if e.get("type") != "green_coin"]
    cells, away, h, start = open_land(m)
    if len(cells) < GREENS:
        return 0
    rng = random.Random(len(cells) * 31 + m["size"][0])
    sample = cells if len(cells) <= 1500 else rng.sample(cells, 1500)
    score = {c: away(c) + h(*c) * 0.4 for c in sample}
    placed = []
    spread = math.sqrt(len(cells)) * 0.55
    for _ in range(GREENS):
        best, best_v = None, -1e9
        for c in sample:
            if c in placed:
                continue
            near = min((math.hypot(c[0] - p[0], c[1] - p[1]) for p in placed), default=spread * 2)
            if math.hypot(c[0] - start[0], c[1] - start[1]) < 4:
                continue
            v = min(near, spread * 2) * 1.0 + score[c] * 0.6
            if v > best_v:
                best, best_v = c, v
        if best is None:
            break
        placed.append(best)
    for i, c in enumerate(placed):
        m["entities"].append({"type": "green_coin", "cell": [c[0], c[1]], "n": i + 1})
    return len(placed)


def place_blue_map(m):
    """A blue switch a little way from the Start, its coins round it on open land within a short run."""
    m["entities"] = [e for e in m.get("entities", []) if e.get("type") not in ("blue_coin", "blue_switch")]
    cells, away, h, start = open_land(m)
    ok = set(cells)
    best = None
    for c in sorted(cells, key=lambda c: abs(math.hypot(c[0] - start[0], c[1] - start[1]) - 10)):
        ring = [(c[0] + round(4 * math.cos(a)), c[1] + round(4 * math.sin(a)))
                for a in (k * math.tau / BLUE_COINS for k in range(BLUE_COINS))]
        if all(r in ok and abs(h(*r) - h(*c)) <= 1 for r in ring) and math.hypot(c[0] - start[0], c[1] - start[1]) >= 7:
            best = (c, ring)
            break
    if best is None:
        return None
    c, ring = best
    m["entities"].append({"type": "blue_switch", "cell": [c[0], c[1]], "set": 1, "time": 12})
    for r in ring:
        m["entities"].append({"type": "blue_coin", "cell": [r[0], r[1]], "set": 1})
    return c


def _eol(path):
    with open(path, "rb") as f:
        return "\r\n" if b"\r\n" in f.read(4096) else "\n"


def _write(path, text, eol):
    with open(path, "w", encoding="utf-8", newline=eol) as f:  # (the file's own line ends kept)
        f.write(text)


def save_level(name, d):
    """A 2D level: only its entities line rewritten (place_collectibles.save), its own line ends kept."""
    path = os.path.join(ROOT, "levels", name + ".json")
    eol = _eol(path)
    old = open(path, encoding="utf-8").read()
    for ea in (True, False):  # (a file written whole with indent 1 is written that way again)
        if json.dumps(json.loads(old), indent=1, ensure_ascii=ea).strip() == old.strip():
            _write(path, json.dumps(d, indent=1, ensure_ascii=ea) + ("\n" if old.endswith("\n") else ""), eol)
            return
    _write(path, _swap_top_entities(old, d["entities"]), eol)


def _swap_top_entities(text, ents):
    """The file's text with its top-level "entities" array (not a section's) swapped for `ents` on one line, as the
    level files keep it; everything else as it was."""
    depth, i, n, in_str = 0, 0, len(text), False
    while i < n:
        ch = text[i]
        if in_str:
            if ch == "\\":
                i += 2
                continue
            if ch == '"':
                in_str = False
        elif ch == '"':
            if depth == 1 and text.startswith('"entities"', i):
                j = text.index("[", i)
                k, dd, s_in = j, 0, False
                while True:
                    c = text[k]
                    if s_in:
                        if c == "\\":
                            k += 2
                            continue
                        if c == '"':
                            s_in = False
                    elif c == '"':
                        s_in = True
                    elif c == "[" or c == "{":
                        dd += 1
                    elif c == "]" or c == "}":
                        dd -= 1
                        if dd == 0:
                            break
                    k += 1
                body = text[j + 1:k]
                if "\n" in body.split("{", 1)[0]:  # (one a line: kept so)
                    pad = body.split("{", 1)[0].split("\n")[-1]
                    close = body.rsplit("\n", 1)[-1]
                    rows = [pad + json.dumps(e, separators=(", ", ": "), ensure_ascii=False) for e in ents]
                    return text[:j] + "[\n" + ",\n".join(rows) + "\n" + close + text[k:]
                return text[:j] + json.dumps(ents, separators=(", ", ": "), ensure_ascii=False) + text[k + 1:]
            in_str = True
        elif ch in "[{":
            depth += 1
        elif ch in "]}":
            depth -= 1
        i += 1
    raise SystemExit("no top-level entities")


def save_island(path, m):
    """Only the entities block rewritten, one a line, as the World Editor saves it."""
    ents = m["entities"]
    eol = _eol(path)
    lines = open(path, encoding="utf-8").read().split("\n")
    begin = lines.index('  "entities": [')
    end = begin + 1
    while not lines[end].startswith("  ]"):
        end += 1
    lines[begin + 1:end] = ["    " + json.dumps(e, ensure_ascii=False) + ("," if i < len(ents) - 1 else "")
                            for i, e in enumerate(ents)]
    _write(path, "\n".join(lines), eol)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry", action="store_true")
    a = ap.parse_args()
    rng = random.Random(4242)
    # 2D levels
    for path in sorted(glob.glob(os.path.join(ROOT, "levels", "*.json"))):
        name = os.path.splitext(os.path.basename(path))[0]
        if name in LEVEL_SKIP:
            continue
        d = json.load(open(path, encoding="utf-8"))
        if "tiles" in d:
            n = place_greens_2d(d, rng)
            blue = place_blue_2d(d) if name in BLUE_LEVELS else None
            print(f"{name}: {n} green coins" + (f", blue switch at {blue}" if blue else ""))
            if not a.dry:
                save_level(name, d)
        elif "sections" in d:  # a 3D level: in its map (the section it starts in)
            sec = d["sections"].get(d.get("start_section", "main"))
            if not isinstance(sec, dict):
                continue
            n = place_greens_map(sec)
            print(f"{name} (3D): {n} green coins")
            if not a.dry:
                _write(path, json.dumps(d, indent=1) + "\n", _eol(path))
    # islands
    for name in ISLANDS:
        path = os.path.join(ROOT, "maps", name + ".json")
        m = json.load(open(path, encoding="utf-8"))
        n = place_greens_map(m)
        blue = place_blue_map(m) if name == BLUE_ISLAND else None
        print(f"{name} (island): {n} green coins" + (f", blue switch at {blue}" if blue else ""))
        if not a.dry:
            save_island(path, m)


if __name__ == "__main__":
    main()
