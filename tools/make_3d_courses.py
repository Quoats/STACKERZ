"""Builds the islands' 3D course levels (2026-12-09): one for each island, played wholly in 3D (the level starts
in its section "main", as levels/clover_climb_3d.json and the 3D boss levels), a run from the start to a goal
flag up a valley in the island's theme. Each gets a node on its island after the island's second level
("1-2 3D"), with a path to it, so Speedrun and Race pick them up too (Session.island_levels).

The course, from the start (the south end, high z) to the goal (z low):
  1. the start plaza: a sign, coins up the path, a ? block
  2. stepping stones over the sea (a jump each), coins on them, a seed on one off to the side
  3. the lower terrace: the theme's enemies, two ? blocks, a bounce pad up to the first crown's ledge
  4. a crossing: a crumbling bridge, or a moving platform, over a gorge
  5. the checkpoint plateau: a heart, the theme's hazard (spinning firebars, a saw, spike traps), a pillar
     with the second crown (a bounce pad up it)
  6. the climb: a staircase of terraces, more enemies
  7. the summit: the goal flag, the third crown tucked behind a rock, a seed, a caged sprout
Then tools/reshape_3d_levels.py gives each one its valley (ridges, woods, a beach and the sea round it).

    python tools/make_3d_courses.py [--dry name]
"""
import json
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_boss_levels import place_on_island  # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
W, D = 22, 74
MID = W // 2
NL = chr(10)

# file, name, theme, island, after, enemies (3 kinds), ground, hazard, crossing, tree, sprout variant
COURSES = [
    ("meadow_run_3d", "Buttercup Valley", "meadow", "world_1", "1-2", ["walker", "hopper", "spiky"], "g", "saw", "bridge", "tree", 3),
    ("frost_run_3d", "Icicle Ascent", "snow", "world_2", "2-2", ["walker", "spiky", "thrower"], "n", "spikes", "mover", "pine", 7),
    ("haunt_run_3d", "Lantern Hollow", "haunt", "world_3", "3-2", ["ghost", "skeleton", "ghoul"], "h", "firebar", "bridge", "tree", 11),
    ("castle_run_3d", "Ember Ramparts", "castle", "dragon_roost", "4-2", ["drake", "charger", "skeleton"], "k", "firebar", "mover", "rock", 5),
    ("west_run_3d", "Rattlesnake Ridge", "west", "wild_west", "5-2", ["bandit", "tumbleweed", "cobra"], "d", "spikes", "bridge", "cactus", 9),
    ("pirate_run_3d", "Shipwreck Shoals", "pirate", "pirate_cove", "6-2", ["pirate", "walker", "bomber"], "s", "saw", "mover", "palm", 1),
    ("desert_run_3d", "Dune Temple Dash", "desert", "sunscorch_desert", "7-2", ["mummy", "cobra", "walker"], "s", "spikes", "bridge", "cactus", 14),
    ("alien_run_3d", "Crater Hop", "alien", "planet_zorb", "8-2", ["blinker", "tripod", "walker"], "z", "saw", "mover", "crystal", 16),
]
PATH_G = {"meadow": "p", "snow": "t", "haunt": "p", "castle": "t", "west": "p", "pirate": "p", "desert": "t", "alien": "t"}


def h_char(h):
    return str(h) if 0 <= h <= 9 else ("A" if h == 10 else "abcdefghij"[-h - 1])


def course(cfg):
    _file, name, theme, _island, _after, foes, ground, hazard, crossing, tree, sprout = cfg
    heights = [[0] * W for _ in range(D)]
    grounds = [["."] * W for _ in range(D)]
    shape = [["."] * W for _ in range(D)]
    pathg = PATH_G[theme]

    def land(x0, x1, z0, z1, h, g=ground):
        for z in range(z0, z1 + 1):
            for x in range(x0, x1 + 1):
                heights[z][x] = h
                grounds[z][x] = g

    def cliff(x0, x1, z0, z1):  # (a ledge's sides: sheer, not sloped)
        for z in range(z0, z1 + 1):
            for x in range(x0, x1 + 1):
                shape[z][x] = "x"

    def path(z0, z1):
        for z in range(z0, z1 + 1):
            if grounds[z][MID] not in ".q":
                grounds[z][MID] = pathg

    props, ents = [], []

    # 1. the start plaza (z 64-71)
    land(4, W - 5, 64, D - 3, 1)
    path(64, D - 3)
    props.append({"type": "sign", "cell": [MID + 2, D - 4], "text": "%s: the goal flag is up at the top!" % name})
    props.append({"type": "block", "cell": [MID - 3, 66]})
    for z in range(65, D - 4, 2):
        ents.append({"type": "coin", "cell": [MID, z]})
    # 2. stepping stones over the sea (z 55-63): 2x2 stones in a line, a one-cell gap between (a jump each),
    # and the second seed on a stone off to the side
    for k, sz in enumerate((61, 58, 55)):
        sx = MID - 1 if k % 2 == 0 else MID
        land(sx, sx + 1, sz, sz + 1, 1)
        ents.append({"type": "coin", "cell": [sx, sz]})
    land(MID - 3, MID - 2, 58, 59, 1)
    ents.append({"type": "seed", "cell": [MID - 3, 58], "n": 2})
    # 3. the lower terrace (z 42-53), a crown ledge up a bounce pad on the left (too high to jump)
    land(3, W - 4, 42, 53, 2)
    path(42, 53)
    land(3, 5, 45, 48, 9)
    cliff(3, 5, 45, 48)
    grounds[47][6] = "o"
    ents.append({"type": "medal", "cell": [4, 46], "n": 1})
    props += [{"type": "block", "cell": [MID - 2, 47]}, {"type": "block", "cell": [MID + 2, 47], "power": "wings"}]
    ents += [{"type": foes[0], "cell": [MID - 4, 51]}, {"type": foes[1], "cell": [MID + 4, 49]},
             {"type": foes[0], "cell": [MID + 3, 44]}]
    for x in range(MID - 3, MID + 4, 2):
        ents.append({"type": "coin", "cell": [x, 43]})
    # 4. the crossing (z 37-41): a gorge too wide to jump, a crumbling bridge or a moving platform over it
    if crossing == "bridge":
        for z in range(37, 42):
            for x in (MID - 1, MID):
                heights[z][x] = 2
                grounds[z][x] = "q"
    else:
        for z in range(37, 42):
            for x in range(MID - 2, MID + 2):
                heights[z][x] = 2  # (the platform rides at the terraces' height)
        ents.append({"type": "mover", "cell": [MID - 1, 41], "w": 2, "path": "0,0 0,-4", "speed": 70})
    # 5. the checkpoint plateau (z 28-36), the theme's hazard across it, a pillar with the second crown (a bounce
    # pad up it: too high to jump)
    land(3, W - 4, 28, 36, 3)
    path(28, 36)
    land(3, 5, 29, 31, 10)
    cliff(3, 5, 29, 31)
    grounds[30][6] = "o"
    ents.append({"type": "medal", "cell": [4, 30], "n": 2})
    ents += [{"type": "checkpoint", "cell": [MID, 35]}, {"type": "heart", "cell": [MID + 4, 34]}]
    if hazard == "firebar":
        ents += [{"type": "firebar", "cell": [MID - 2, 32], "length": 3, "speed": 80},
                 {"type": "firebar", "cell": [MID + 3, 32], "length": 3, "speed": -80}]
    elif hazard == "saw":
        ents.append({"type": "saw", "cell": [7, 32], "path": "0,0 9,0", "speed": 110, "channel": 0})
    else:
        ents += [{"type": "spike_trap", "cell": [7, 33], "w": 10, "period": 2.4, "up": 1.0, "offset": 0.0},
                 {"type": "spike_trap", "cell": [7, 30], "w": 10, "period": 2.4, "up": 1.0, "offset": 1.2}]
    ents.append({"type": foes[2], "cell": [MID + 5, 29]})
    # 6. the climb (z 15-27): terraces a step apart
    for k, (z0, z1) in enumerate([(24, 27), (21, 23), (18, 20), (15, 17)]):
        land(4, W - 5, z0, z1, 4 + k)
    path(15, 27)
    ents += [{"type": foes[1], "cell": [MID - 3, 22]}, {"type": foes[2], "cell": [MID + 2, 16]}]
    for z in range(16, 27, 3):
        ents.append({"type": "coin", "cell": [MID - 1, z]})
    # 7. the summit (z 2-14): the goal, the third crown behind a rock, a seed, a caged sprout
    land(4, W - 5, 2, 14, 8)
    path(3, 14)
    ents.append({"type": "goal", "cell": [MID, 4]})
    props.append({"type": "rock", "cell": [5, 5]})
    ents += [{"type": "medal", "cell": [4, 3], "n": 3},
             {"type": "seed", "cell": [W - 6, 10], "n": 1},
             {"type": "captive", "cell": [W - 6, 4], "sprout": sprout}]
    for c in [(4, D - 3), (W - 5, D - 3), (3, 53), (W - 4, 43), (W - 4, 28), (W - 5, 36), (4, 12), (W - 5, 2)]:
        props.append({"type": tree, "cell": list(c)})
    props += [{"type": "lamp", "cell": [MID - 2, 36]}, {"type": "lamp", "cell": [MID + 2, 12]}]
    return {"format": 1, "name": name, "theme": theme, "size": [W, D],
            "height": ["".join(h_char(h) for h in row) for row in heights],
            "ground": ["".join(row) for row in grounds],
            "nodes": [{"id": "start", "type": "start", "cell": [MID, D - 3]}], "paths": [], "props": props,
            "entities": ents, "shape": ["".join(row) for row in shape]}


def build(cfg):
    return {"format": 2, "name": cfg[1], "theme": cfg[2], "start_section": "main",
            "sections": {"main": course(cfg)}}  # (3D only: no side-on part)


def main():
    if "--dry" in sys.argv:
        which = sys.argv[sys.argv.index("--dry") + 1]
        m = course(next(c for c in COURSES if c[0] == which))
        print("\n".join(m["height"]))
        return
    names = []
    for cfg in COURSES:
        out = os.path.join(ROOT, "levels", cfg[0] + ".json")
        with open(out, "w", encoding="utf-8", newline="\n") as f:
            json.dump(build(cfg), f, indent=1)
            f.write("\n")
        names.append(cfg[0])
        print("wrote", out)
        place_on_island({"file": cfg[0], "map": cfg[3], "node": cfg[4] + " 3D", "after": cfg[4], "boss": False})
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "reshape_3d_levels.py")] + names, check=True)
    for n in names:  # (the valley's woods off anything to find or fight: a crown under a bush is no find)
        out = os.path.join(ROOT, "levels", n + ".json")
        d = json.load(open(out, encoding="utf-8"))
        sec = d["sections"]["main"]
        busy = {tuple(e["cell"]) for e in sec["entities"]}
        sec["props"] = [p for p in sec["props"] if tuple(p["cell"]) not in busy or p["type"] in ("block", "coin")]
        with open(out, "w", encoding="utf-8", newline=NL) as f:
            json.dump(d, f, indent=1)
            f.write(NL)


if __name__ == "__main__":
    main()
