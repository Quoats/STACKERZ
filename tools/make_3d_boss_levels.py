"""Builds the 3D boss levels: one for each boss, played wholly in 3D (the level starts in its section "main",
its 2D part only a little landing, as levels/clover_climb_3d.json). Each is a short course in the boss's
theme up to a checkpoint, then the boss's arena (MapArenas: walls of light rise round it, the boss's intro,
the fight with its island moves, MapBosses), then the goal flag past it.

The course: a start plaza with coins and a sign, a crumbling bridge over the sea, a terrace with a few of
the theme's enemies, a power-up block, a spring up to a ledge with the first crown, a checkpoint and a heart.
The arena fills the course from shore to shore (no way round it), with four flat-topped ledges to fight from
(the floating bosses come down to them), the second crown over the middle ledge row, and the third crown and
two seeds by the goal past the arena.

Each level gets a node on its boss's island, after the boss's own level ("1-4 3D"), with a path to it.
--dry <file> prints the course's heights.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_boss_levels import place_on_island  # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
W, D = 22, 62

# file, level name, theme, island, after (the boss's own level node), boss, hp, the course's enemies, ground
LEVELS = [
    ("blob_3d", "Slime Summit", "meadow", "world_1", "1-4", "boss_blob", 5, ["walker", "hopper", "walker"], "g", "Blob King"),
    ("chicken_3d", "The Coop Rumble", "meadow", "world_1", "1-5", "boss_chicken", 6, ["walker", "flyer", "hopper"], "f", "King Clucksworth"),
    ("golem_3d", "Frostpeak Arena", "snow", "world_2", "2-4", "boss_golem", 5, ["walker", "spiky", "thrower"], "n", "the Frost Golem"),
    ("phantom_3d", "Phantom Ballroom", "manor", "world_3", "3-4", "boss_phantom", 5, ["ghost", "skeleton", "ghoul"], "h", "the Phantom King"),
    ("skeleton_3d", "Bone Yard Brawl", "haunt", "world_3", "3-8", "boss_skeleton", 6, ["skeleton", "ghoul", "vampire"], "h", "the Skeleton King"),
    ("dragon_3d", "Dragon's Spire", "castle", "dragon_roost", "4-4", "boss_dragon", 4, ["walker", "drake", "charger"], "k", "the Sky Dragon"),
    ("bull_3d", "Stampede Mesa", "west", "wild_west", "5-4", "boss_bull", 5, ["walker", "tumbleweed", "bandit"], "d", "El Toro"),
    ("captain_3d", "Cannonbeard's Deck", "pirate", "pirate_cove", "6-4", "boss_captain", 5, ["pirate", "walker", "pirate"], "s", "Cannonbeard"),
    ("pharaoh_3d", "Sunken Pyramid", "desert", "sunscorch_desert", "7-4", "boss_pharaoh", 5, ["mummy", "cobra", "walker"], "s", "the Pharaoh"),
    ("ufo_3d", "Crash Site", "alien", "planet_zorb", "8-4", "boss_ufo", 6, ["blinker", "tripod", "walker"], "z", "the Mothership"),
]

# How each one is beaten, for the sign before its arena (the island rules: MapBosses.touch).
HOW = {
    "boss_blob": "Stomp its head! Get out from under it when it hops.",
    "boss_chicken": "Make him crash into the walls with his peck rush,\nthen stomp him while he's dazed! Jump his shockwaves.",
    "boss_golem": "Dodge the snowballs. When he charges into a wall\nhe's dazed: stomp him then!",
    "boss_phantom": "You can't touch him while he floats.\nWhen he swoops and crashes, stomp him!",
    "boss_skeleton": "Stomp him to bits, then ground pound the pile\nbefore he pulls himself together!",
    "boss_dragon": "Climb onto its back when it skims low,\nthen ground pound it TOGETHER!",
    "boss_bull": "Get out of his way when he charges.\nHe's dazed after hitting a wall: stomp him!",
    "boss_captain": "Ground pound him (or throw a friend) to knock his hat off,\nthen stomp him!",
    "boss_pharaoh": "He floats too high to jump on from the floor.\nDrop on him from the ledges, or throw a friend!",
    "boss_ufo": "Stay out of its beam! When it's down low,\nstomp the dome.",
}

ARENA_Z0, ARENA_Z1 = 8, 31          # the arena's rows (z): the goal side is z < ARENA_Z0
ARENA_X0, ARENA_X1 = 2, W - 3       # ...and columns: shore to shore


def h_char(h):
    return str(h) if 0 <= h <= 9 else ("A" if h == 10 else "abcdefghij"[-h - 1])


def course(cfg):
    _file, name, theme, _island, _after, boss, hp, run, ground, title = cfg
    mid = W // 2
    heights = [[0] * W for _ in range(D)]
    grounds = [["."] * W for _ in range(D)]
    shape = [["."] * W for _ in range(D)]

    def land(x0, x1, z0, z1, h, g=ground):
        for z in range(z0, z1 + 1):
            for x in range(x0, x1 + 1):
                heights[z][x] = h
                grounds[z][x] = g

    land(4, W - 5, 48, D - 2, 1)                 # the start plaza
    for z in range(48, D - 2):
        grounds[z][mid] = "p"                    # a path up the middle
    for z in (45, 46, 47):                       # the gap: a crumbling bridge over the sea
        for x in (mid - 1, mid):
            heights[z][x] = 1
            grounds[z][x] = "q"
    land(3, W - 4, 33, 44, 2)                    # the terrace
    land(3, 6, 37, 40, 4)                        # the crown ledge (a spring up)
    for z in range(37, 41):
        for x in range(3, 7):
            shape[z][x] = "x"
    for z in range(33, 45):
        grounds[z][mid] = "p"
    land(ARENA_X0, ARENA_X1, ARENA_Z0, ARENA_Z1 + 1, 2)  # the arena floor
    ledges = [(5, 13), (W - 7, 13), (5, 25), (W - 7, 25)]
    for lx, lz in ledges:                        # four flat-topped ledges to fight from
        for z in (lz, lz + 1):
            for x in (lx, lx + 1):
                heights[z][x] = 3
                shape[z][x] = "x"
    land(mid - 3, mid + 3, 2, ARENA_Z0 - 1, 3)   # past the arena: up to the goal
    for z in range(ARENA_Z0 - 1, 1, -1):
        grounds[z][mid] = "p"

    props = [{"type": "sign", "cell": [mid + 2, D - 4], "text": "%s: %s waits at the top!" % (name, title)},
             {"type": "sign", "cell": [mid + 2, 34], "text": HOW[boss]},
             {"type": "block", "cell": [mid - 2, 41]},
             {"type": "block", "cell": [mid + 2, 41]}]
    for c in [(4, D - 3), (W - 5, D - 3), (4, 49), (W - 5, 49), (3, 34), (W - 4, 44)]:
        props.append({"type": _tree(theme), "cell": list(c)})
    props += [{"type": "lamp", "cell": [mid - 2, 33]}, {"type": "lamp", "cell": [mid + 2, 33]},
              {"type": "lamp", "cell": [mid - 2, 7]}, {"type": "lamp", "cell": [mid + 2, 7]}]

    ents = [{"type": "goal", "cell": [mid, 3]},
            {"type": "checkpoint", "cell": [mid, 35]},
            {"type": "heart", "cell": [mid - 3, 35]},
            {"type": "spring", "cell": [7, 42]},
            {"type": "medal", "cell": [4, 38], "n": 1},
            {"type": "medal", "cell": [mid, 19], "n": 2},
            {"type": "medal", "cell": [mid - 3, 3], "n": 3},
            {"type": "seed", "cell": [W - 5, 52], "n": 1},
            {"type": "seed", "cell": [mid + 3, 4], "n": 2},
            {"type": "arena", "cell": [mid, (ARENA_Z0 + ARENA_Z1) // 2 + 1], "w": ARENA_X1 - ARENA_X0 + 1,
             "h": ARENA_Z1 - ARENA_Z0 + 1, "channel": 9},
            {"type": boss, "cell": [mid, 16], "hp": hp, "channel": 9}]
    ents += [{"type": run[0], "cell": [mid - 4, 51]}, {"type": run[1], "cell": [mid + 4, 39]},
             {"type": run[2], "cell": [mid - 4, 36]}]
    for z in range(50, D - 4, 2):
        ents.append({"type": "coin", "cell": [mid, z]})
    for x in range(mid - 3, mid + 4, 2):
        ents.append({"type": "coin", "cell": [x, 43]})
    for lx, lz in ledges:
        ents.append({"type": "coin", "cell": [lx, lz]})
    m = {"format": 1, "name": name, "theme": theme, "size": [W, D],
         "height": ["".join(h_char(h) for h in row) for row in heights],
         "ground": ["".join(row) for row in grounds],
         "nodes": [{"id": "start", "type": "start", "cell": [mid, D - 3]}], "paths": [], "props": props,
         "entities": ents, "shape": ["".join(row) for row in shape]}
    return m


def _tree(theme):
    return {"snow": "pine", "pirate": "palm", "desert": "cactus", "west": "cactus", "alien": "crystal",
            "haunt": "grave", "manor": "grave", "castle": "rock"}.get(theme, "tree")


def build(cfg):
    return {"format": 2, "name": cfg[1], "theme": cfg[2], "start_section": "main",
            "sections": {"main": course(cfg)}}  # (3D only: no side-on part)


def main():
    if "--dry" in sys.argv:
        which = sys.argv[sys.argv.index("--dry") + 1]
        m = course(next(c for c in LEVELS if c[0] == which))
        print("\n".join(m["height"]))
        return
    for cfg in LEVELS:
        out = os.path.join(ROOT, "levels", cfg[0] + ".json")
        with open(out, "w", encoding="utf-8", newline="\n") as f:
            json.dump(build(cfg), f, indent=1)
            f.write("\n")
        print("wrote", out)
        place_on_island({"file": cfg[0], "map": cfg[3], "node": cfg[4] + " 3D", "after": cfg[4]})


if __name__ == "__main__":
    main()
