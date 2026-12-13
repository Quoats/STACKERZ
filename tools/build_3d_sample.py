"""Builds levels/clover_climb_3d.json: a sample level played wholly in 3D (Level.blank_3d's shape, by hand).
A meadow course from the Start up to a goal flag: steps, a gap over the sea on stepping stones, a raised
garden with the three crowns, two seeds and a caged sprout to find, a checkpoint, a few slimes and hoppers,
? blocks and coins. Its 2D part is only a little landing (the level starts in its section "main").
--dry only prints.
"""
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PATH = os.path.join(ROOT, "levels", "clover_climb_3d.json")
DRY = "--dry" in sys.argv
W, D = 16, 50


def h_char(h):
    return str(h) if 0 <= h <= 9 else ("A" if h == 10 else "abcdefghij"[-h - 1])


def course():
    height, ground = [], []
    for z in range(D):
        hrow, grow = "", ""
        for x in range(W):
            edge = x == 0 or x == W - 1 or z == 0 or z == D - 1
            h = 0
            if z < 38:
                h = 1
            if z < 30:
                h = 2
            if z < 14:
                h = 3
            if 3 <= x <= 5 and 16 <= z <= 24:   # the raised garden on the left
                h = 4
            g = "g"
            if (x + z) % 9 == 0:
                g = "f"
            if x == 8 and z > 2:
                g = "p"                          # a path up the middle
            if 26 <= z <= 28 and not (x in (7, 8) and z == 27) and not (x == 11 and z == 26):
                g = "."                          # the gap: the sea, with stepping stones
            if edge:
                g = "."
            hrow += h_char(h)
            grow += g
        height.append(hrow)
        ground.append(grow)
    props = []
    for c in [(2, 46), (13, 44), (2, 34), (13, 36), (13, 20), (2, 10), (13, 6)]:
        props.append({"type": "tree", "cell": list(c)})
    for x in (6, 10):
        props.append({"type": "block", "cell": [x, 42]})
    props += [{"type": "block", "cell": [8, 18], "power": "wings"},
              {"type": "fence", "cell": [6, 25]}, {"type": "fence", "cell": [10, 25]},
              {"type": "lamp", "cell": [9, 30]}, {"type": "flower", "cell": [4, 40]}, {"type": "flower", "cell": [12, 40]},
              {"type": "sign", "cell": [9, 46], "text": "Clover Climb: the goal is up the hill!"}]
    ents = [{"type": "goal", "cell": [8, 3]},
            {"type": "checkpoint", "cell": [8, 31]},
            {"type": "walker", "cell": [6, 36]}, {"type": "walker", "cell": [11, 33]},
            {"type": "hopper", "cell": [9, 20]}, {"type": "walker", "cell": [7, 10]}, {"type": "walker", "cell": [10, 8]},
            {"type": "medal", "cell": [4, 17], "n": 1}, {"type": "medal", "cell": [11, 26], "n": 2},
            {"type": "medal", "cell": [1, 4], "n": 3},
            {"type": "seed", "cell": [5, 23], "n": 1}, {"type": "seed", "cell": [13, 12], "n": 2},
            {"type": "captive", "cell": [4, 20], "sprout": 12},
            {"type": "spring", "cell": [6, 15]}]
    for z in range(34, 46, 3):
        ents.append({"type": "coin", "cell": [8, z]})
    for x in range(4, 13, 2):
        ents.append({"type": "coin", "cell": [x, 12]})
    return {"format": 1, "name": "Clover Climb", "theme": "meadow", "size": [W, D], "height": height, "ground": ground,
            "nodes": [{"id": "start", "type": "start", "cell": [8, D - 3]}], "paths": [], "props": props, "entities": ents}


def main():
    d = {"format": 2, "name": "Clover Climb", "theme": "meadow", "start_section": "main",
         "sections": {"main": course()}}  # (3D only: no side-on part)
    out = json.dumps(d, indent=1)
    if DRY:
        print(out[:1200])
        return
    open(PATH, "w", encoding="utf-8").write(out + "\n")
    print("wrote", PATH)


if __name__ == "__main__":
    main()
