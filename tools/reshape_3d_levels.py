"""Gives the 3D levels (the bosses' and Clover Climb, levels/*_3d.json) the islands' land round their courses.

They were built as a course on a flat slab in the sea (tools/make_3d_boss_levels.py): a long rectangle of steps.
This keeps every course cell exactly as it is and puts a valley round it: rocky ridges along both sides (rolling
relief, cliffs, a peak or two, the theme's woods on top), sloping down outside to a wobbly beach and the sea, so
the course runs up a green valley instead of along a plank. The sea gaps the course crosses (the crumbling
bridges) cut right across as gorges, and the ridges' inner faces are cliffs well over a jump (RISE steps over
the course beside them), so nobody walks round a bridge or a boss arena: the course plays as before.

    python tools/reshape_3d_levels.py              # every levels/*_3d.json
    python tools/reshape_3d_levels.py blob_3d      # ...just these

Run again any time: a reshaped level ("valley" in its section) is cropped back to its course first.
"""
import glob
import json
import math
import os
import random
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PAD = 11            # cells of new land (and sea) each side of the course
RISE = 4            # a ridge's inner face: this many steps over the highest course cell beside it
MAX_H = 10          # MapData.MAX_HEIGHT
NEG = "abcdefghij"
DIGITS = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"

# Each theme's ridge grounds (top, patches, coast, rock) and what grows there.
LOOK = {
    "meadow": ("g", "f", "s", "r", ["tree", "tree", "bush", "tree", "grove_tree"], ["flower", "bush", "rock", "mushroom"], ["palm", "rock"]),
    "snow": ("n", "i", "n", "r", ["pine", "pine", "pine", "rock"], ["rock", "snowman", "crystal"], ["rock"]),
    "manor": ("h", "a", "s", "r", ["tree", "tree", "bush", "mushroom"], ["grave", "lamp", "rock", "bush"], ["rock"]),
    "haunt": ("h", "m", "s", "r", ["tree", "tree", "mushroom", "bush"], ["grave", "mushroom", "rock", "grave"], ["rock", "mushroom"]),
    "castle": ("k", "r", "s", "l", ["pine", "crystal", "pine", "rock"], ["rock", "crystal", "lamp"], ["rock"]),
    "west": ("d", "s", "s", "r", ["cactus", "cactus", "rock", "bush"], ["rock", "cactus", "hay"], ["rock"]),
    "pirate": ("s", "g", "s", "r", ["palm", "palm", "bush", "rock"], ["rock", "bush", "flower"], ["palm", "rock"]),
    "desert": ("s", "d", "s", "r", ["palm", "cactus", "cactus", "rock"], ["rock", "cactus"], ["palm", "rock"]),
    "alien": ("z", "y", "z", "y", ["crystal", "mushroom", "crystal"], ["crystal", "mushroom", "rock"], ["crystal"]),
}


def hv(ch):
    return -(NEG.index(ch) + 1) if ch in NEG else DIGITS.index(ch)


def hc(v):
    v = max(-len(NEG), min(MAX_H, v))
    return NEG[-v - 1] if v < 0 else DIGITS[v]


class Noise:
    def __init__(self, seed):
        self.seed = seed

    def at(self, x, z, scale, k=0):
        x, z = x * scale, z * scale
        xi, zi = math.floor(x), math.floor(z)
        fx, fz = x - xi, z - zi
        fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)

        def h(a, b):
            n = (a * 374761393 + b * 668265263 + (self.seed + k * 977) * 2147483647) & 0xFFFFFFFF
            n = (n ^ (n >> 13)) * 1274126177 & 0xFFFFFFFF
            return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0
        top = h(xi, zi) * (1 - fx) + h(xi + 1, zi) * fx
        bot = h(xi, zi + 1) * (1 - fx) + h(xi + 1, zi + 1) * fx
        return top * (1 - fz) + bot * fz

    def fbm(self, x, z, scale, k=0):
        return self.at(x, z, scale, k) * 0.6 + self.at(x, z, scale * 2.1, k + 1) * 0.3 + self.at(x, z, scale * 4.3, k + 2) * 0.1


def crop(s):
    """A reshaped section back to its course (as make_3d_boss_levels wrote it)."""
    v = s.pop("valley")
    pad = int(v["pad"])
    w, d = s["size"]
    w0 = w - 2 * pad
    for key in ("height", "ground", "shape"):
        if key in s:
            s[key] = [row[pad:pad + w0] for row in s[key]]
    s.pop("relief", None)
    s["size"] = [w0, d]
    keep = {tuple(c) for c in v.get("added_props", [])}
    s["props"] = [p for p in s.get("props", []) if tuple(p["cell"]) not in keep]
    for key in ("props", "entities", "nodes"):
        for e in s.get(key, []):
            e["cell"] = [e["cell"][0] - pad, e["cell"][1]]
    return s


def reshape(s, seed):
    if "valley" in s:
        s = crop(s)
    theme = s.get("theme", "meadow")
    top_g, alt_g, coast_g, rock_g, trees, small, shore = LOOK.get(theme, LOOK["meadow"])
    w0, d = s["size"]
    heights = [[hv(c) for c in row] for row in s["height"]]
    grounds = [list(row) for row in s["ground"]]
    shapes = [list(row) for row in s.get("shape") or ["." * w0] * d]
    rng = random.Random(seed)
    nz = Noise(seed)
    w = w0 + 2 * PAD

    # The course's rows: the highest land in each, and the gorges (nothing but sea or a crumbling bridge across).
    course_top, gorge = [], []
    for z in range(d):
        land = [heights[z][x] for x in range(w0) if grounds[z][x] not in (".", "q", "b")]
        course_top.append(max(land) if land else None)
        gorge.append(not land)
    first = next((z for z in range(d) if not gorge[z]), 0)
    last = max((z for z in range(d) if not gorge[z]), default=d - 1)

    def wall(z):
        """The ridges' height by row z: over the highest course cell within two rows (so a step up the course
        never brings it within a jump of a ridge top)."""
        near = [course_top[k] for k in range(max(0, z - 2), min(d, z + 3)) if course_top[k] is not None]
        return min(MAX_H - 2, (max(near) if near else 2) + RISE)

    tier = [[None] * w for _ in range(d)]
    ground = [["."] * w for _ in range(d)]
    shape = [["."] * w for _ in range(d)]
    for z in range(d):
        for x in range(w0):
            tier[z][x + PAD] = heights[z][x] if grounds[z][x] != "." else None
            ground[z][x + PAD] = grounds[z][x]
            shape[z][x + PAD] = shapes[z][x]
    ridge = set()
    for z in range(first, last + 1):
        if gorge[z]:
            continue
        # how far out the land reaches this row (a wobbly coast), rounding off toward the course's two ends
        end = min(z - first, last - z)
        taper = max(0.0, 1.0 - end / 6.0)
        for side in (-1, 1):
            reach = PAD - 1 - (nz.fbm(z * 0.9, side * 13.0, 0.18, 3) * 4.0 + taper * 5.0)
            reach = max(2.0, reach)
            for i in range(PAD):  # i: cells out from the course's edge (0 = right beside it)
                x = PAD - 1 - i if side < 0 else PAD + w0 + i
                if i > reach:
                    continue
                out_k = (reach - i)  # cells in from the coast
                h = wall(z)
                if out_k < 1.0:
                    h = 1
                elif out_k < 2.0:
                    h = max(2, min(h, 3))
                elif out_k < 3.0:
                    h = max(3, h - 2)
                tier[z][x] = h
                ridge.add((x, z))
                g = top_g
                n = nz.fbm(x, z, 0.2, 7)
                if n > 0.62:
                    g = alt_g
                if out_k < 1.5:
                    g = coast_g
                elif i == 0 or out_k < 3.0:
                    g = rock_g if n < 0.55 else g
                ground[z][x] = g

    # Relief on the ridges: rolling, a peak or two, nothing at any corner the course's cells share.
    relief = [[0.0] * (w + 1) for _ in range(d + 1)]
    peaks = [(rng.randint(1, PAD - 4) if rng.random() < 0.5 else w - rng.randint(2, PAD - 3), rng.randint(first + 4, max(first + 5, last - 4)))
             for _ in range(max(2, d // 18))]

    def course_corner(cx, cz):
        for ox in (-1, 0):
            for oz in (-1, 0):
                x, z = cx + ox, cz + oz
                if 0 <= x < w and 0 <= z < d and (x, z) not in ridge and tier[z][x] is not None:
                    return True
        return False

    for cz in range(d + 1):
        for cx in range(w + 1):
            if course_corner(cx, cz):
                continue
            cells = [(cx + ox, cz + oz) for ox in (-1, 0) for oz in (-1, 0)]
            if not any(c in ridge for c in cells):
                continue
            inner = min(abs(cx - PAD), abs(cx - (PAD + w0)))
            ease = min(1.0, inner / 2.5)
            v = (nz.fbm(cx, cz, 0.13, 5) - 0.45) * 3.2 * ease
            for px, pz in peaks:
                dd = math.hypot(cx - px, cz - pz) / 4.5
                if dd < 1.0:
                    v += 2.6 * (0.5 + 0.5 * math.cos(dd * math.pi))
            relief[cz][cx] = max(-1.0, min(3.0, v))

    # The woods: trees on the ridge tops, small things dotted about, the beach's own; not on the inner faces.
    taken = {tuple(p["cell"]) for p in s.get("props", [])}
    added = []
    for (x, z) in sorted(ridge):
        if (x, z) in taken:
            continue
        i = (PAD - 1 - x) if x < PAD else (x - PAD - w0)
        r = rng.random()
        kind = None
        if ground[z][x] == coast_g and tier[z][x] <= 2:
            if r < 0.07:
                kind = rng.choice(shore)
        elif i >= 2:
            dense = nz.fbm(x, z, 0.16, 9)
            if r < 0.06 + 0.32 * max(0.0, dense - 0.4):
                kind = rng.choice(trees)
            elif r > 0.94:
                kind = rng.choice(small)
        if kind:
            s.setdefault("props", []).append({"type": kind, "cell": [x, z]})
            added.append([x, z])

    for key in ("props", "entities", "nodes"):
        for e in s.get(key, []):
            if list(e["cell"]) not in added:
                e["cell"] = [e["cell"][0] + PAD, e["cell"][1]]
    s["size"] = [w, d]
    s["height"] = ["".join(hc(tier[z][x]) if tier[z][x] is not None else "0" for x in range(w)) for z in range(d)]
    s["ground"] = ["".join(ground[z][x] for x in range(w)) for z in range(d)]
    s["shape"] = ["".join(shape[z][x] for x in range(w)) for z in range(d)]
    s["relief"] = [" ".join(str(int(round(v * 10))) for v in row) for row in relief]
    s["valley"] = {"pad": PAD, "added_props": added}
    return s


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("-")]
    files = sorted(glob.glob(os.path.join(ROOT, "levels", "*_3d.json")))
    if names:
        files = [f for f in files if os.path.basename(f)[:-5] in names]
    for f in files:
        with open(f, encoding="utf-8") as fh:
            data = json.load(fh)
        key = data.get("start_section", "main")
        sec = data["sections"][key]
        seed = sum(ord(c) * (i + 1) for i, c in enumerate(os.path.basename(f)))
        data["sections"][key] = reshape(sec, seed)
        with open(f, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=1)
            fh.write("\n")
        print("reshaped", os.path.relpath(f, ROOT), data["sections"][key]["size"])


if __name__ == "__main__":
    main()
