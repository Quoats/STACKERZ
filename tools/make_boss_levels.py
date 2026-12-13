"""Writes the islands' bonus boss levels and puts each on its island.

Each one is built like w1_4 (the Blob King's level): a short themed run with a checkpoint and a heart, a gated
arena on channel 9 with ledges to dodge from, then the goal flag, and a bonus room past the right end reached
by a warp pipe in the run. Clucksworth's Henhouse (World 1's 1-5) has one boss. The others are rematches: the
island's own boss and a guest boss at once, in a wider arena. The gates open only when every boss on the
channel is down (World.boss_defeated).

    python tools/make_boss_levels.py            # write every level and add any missing island nodes
    python tools/make_boss_levels.py --dry w5_5 # print one level's rows instead
"""
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
H = 18
FLOOR = 13          # the ground's top row (players stand on row 12)
ARENA_X = 52        # the arena's left gate column
FLOATERS = {"boss_phantom": 6}  # bosses placed up in the air (the rest stand on the floor, row 12)

LEVELS = [
    {"file": "w1_5", "name": "Clucksworth's Henhouse", "theme": "meadow", "map": "world_1", "node": "1-5",
     "after": "1-4", "cell": [28, 8], "bosses": [["boss_chicken", 6]], "run": ["walker", "hopper", "walker"],
     "hello": ["King Clucksworth has taken over the barnyard!",
               "When he smacks into a wall he's dazed,\nand after a big slam he's winded:\nthat's when a stomp hurts him!",
               "Jump his shockwave, and watch for eggs!"],
     "sign": "The King's arena!\nThe gates shut behind you.",
     "bye": ["You knocked the crown right off him!", "The barnyard is free...\nand look, his chick likes you!"]},
    {"file": "w2_5", "name": "The Slush Pit", "theme": "snow", "map": "world_2", "node": "2-5", "after": "2-4",
     "bosses": [["boss_golem", 4], ["boss_blob", 4]], "run": ["walker", "spiky", "hopper"],
     "hello": ["The Frost Golem is back... and he brought\nthe Blob King with him!",
               "Make the Golem smack a wall,\nand stomp the Blob when it lands.",
               "The gates open when BOTH are down!"],
     "sign": "Two kings, one pit.\nThe gates shut behind you.",
     "bye": ["The slush is all yours!", "Two crowns in one go. Not bad!"]},
    {"file": "w5_5", "name": "Rodeo Roundup", "theme": "west", "map": "wild_west", "node": "5-5", "after": "5-4",
     "bosses": [["boss_bull", 4], ["boss_chicken", 4]], "run": ["bandit", "tumbleweed", "bandit"],
     "hello": ["Rodeo day! El Toro AND King Clucksworth\nare loose in the corral!",
               "Both of them charge into walls.\nDodge, let them crash, then stomp!",
               "The gates open when BOTH are down!"],
     "sign": "The corral!\nThe gates shut behind you.",
     "bye": ["Yeehaw! Both rounded up!", "Best rodeo this town's ever seen."]},
    {"file": "w6_5", "name": "Skeleton Crew", "theme": "pirate", "map": "pirate_cove", "node": "6-5",
     "after": "6-4", "bosses": [["boss_captain", 4], ["boss_skeleton", 4]], "run": ["pirate", "walker", "pirate"],
     "hello": ["Cannonbeard hired a new first mate:\nthe Skeleton King!",
               "Knock the Captain's hat off first.\nStomp the Skeleton, then pound his bones!",
               "The gates open when BOTH are down!"],
     "sign": "All hands on deck!\nThe gates shut behind you.",
     "bye": ["The whole crew walked the plank!", "The cove is safe again."]},
    {"file": "w7_5", "name": "The Cursed Tomb", "theme": "desert", "map": "sunscorch_desert", "node": "7-5",
     "after": "7-4", "bosses": [["boss_pharaoh", 4], ["boss_phantom", 4]], "run": ["mummy", "cobra", "mummy"],
     "hello": ["The Pharaoh woke the Phantom King\nto guard his tomb!",
               "Both float up high: drop on them\nfrom the ledges, or throw a friend!",
               "The gates open when BOTH are down!"],
     "sign": "The cursed chamber!\nThe gates shut behind you.",
     "bye": ["The curse is broken!", "The tomb's treasure is yours."]},
    {"file": "w8_5", "name": "Abduction Zone", "theme": "alien", "map": "planet_zorb", "node": "8-5",
     "after": "8-4", "bosses": [["boss_ufo", 4], ["boss_bull", 4]], "run": ["blinker", "tripod", "blinker"],
     "hello": ["The Mothership abducted El Toro...\nand now he's on THEIR side!",
               "Stomp the dome when the ship swoops low,\nand make the bull crash into walls.",
               "The gates open when BOTH are down!"],
     "sign": "The landing zone!\nThe gates shut behind you.",
     "bye": ["Mothership down, bull calmed!", "Planet Zorb owes you one."]},
]


def build(cfg):
    duo = len(cfg["bosses"]) > 1
    aw = 41 if duo else 35                 # the arena's width
    a0, a1 = ARENA_X, ARENA_X + aw - 1     # its gate columns
    off = a1 - 86                          # (everything past the arena sits where the Henhouse's does, shifted)
    W = 142 + off
    room_x = 110 + off
    rows = [["."] * W for _ in range(H)]

    def put(x, y, ch):
        if 0 <= x < W and 0 <= y < H:
            rows[y][x] = ch

    def span(x0, x1, y, ch):
        for x in range(x0, x1 + 1):
            put(x, y, ch)

    for y in range(FLOOR, H):
        span(0, W - 1, y, "#")
    # a pit with a crumbling bridge (it gives way: keep moving), then a bounce block up to a medal
    for y in range(FLOOR, H):
        span(31, 34, y, ".")
    span(31, 34, FLOOR, "X")
    put(40, 12, "N")
    span(10, 12, 9, "B")
    put(11, 9, "?")
    span(14, 17, 8, "o")
    span(22, 26, 9, "=")
    span(23, 25, 8, "o")
    put(24, 5, "C")
    span(36, 38, 10, "o")
    span(42, 44, 4, "=")
    # the arena: walls above both gates (no jumping out), ledges on both sides and up in the middle
    for y in range(2, 9):
        put(a0, y, "#")
        put(a1, y, "#")
    span(a0 + 4, a0 + 8, 9, "=")
    span(a1 - 8, a1 - 4, 9, "=")
    if duo:
        span(a0 + 12, a0 + 17, 6, "=")
        span(a1 - 17, a1 - 12, 6, "=")
        span((a0 + a1) // 2 - 1, (a0 + a1) // 2 + 1, 4, "=")  # (up to the medal, from the two below)
    else:
        span(66, 72, 6, "=")
    # after the fight: a step up to the flag
    span(96 + off, 97 + off, 12, "#")
    span(98 + off, 99 + off, 11, "#")
    span(98 + off, 99 + off, 12, "#")
    # the bonus room (a wall shuts it off from the level; the camera never shows it from outside)
    for y in range(0, H):
        span(106 + off, 109 + off, y, "#")
        put(W - 2, y, "#")
        put(W - 1, y, "#")
    span(room_x, W - 3, 0, "#")
    span(room_x, W - 3, 1, "#")
    span(room_x + 1, room_x + 2, 11, "p")
    span(room_x + 1, room_x + 2, 12, "p")
    span(room_x + 6, W - 6, 11, "o")
    for k in range(4):
        span(room_x + 7 + k * 6, room_x + 9 + k * 6, 8, "o")
    span(room_x + 10, room_x + 20, 5, "o")
    span(19, 20, 11, "p")  # the warp pipe in (in the run, before the pit)
    span(19, 20, 12, "p")
    tiles = ["".join(r) for r in rows]

    run = cfg["run"]
    entities = [
        {"type": "guide", "x": 6, "y": 12, "skin": "green", "lines": cfg["hello"]},
        {"type": "scenery", "x": 3, "y": 12, "pic": 1},
        {"type": "scenery", "x": 28, "y": 12, "pic": 2},
        {"type": run[0], "x": 15, "y": 12},
        {"type": run[1], "x": 27, "y": 12},
        {"type": run[2], "x": 37, "y": 12},
        {"type": "flyer", "x": 45, "y": 7},
        {"type": "medal", "x": 43, "y": 2, "n": 1},
        {"type": "chest", "x": 24, "y": 8, "tier": "auto"},
        {"type": "seed", "x": 11, "y": 7, "n": 1},
        {"type": "seed", "x": 33, "y": 9, "n": 2},
        {"type": "checkpoint", "x": 47, "y": 12},
        {"type": "heart", "x": 49, "y": 12},
        {"type": "sign", "x": 45, "y": 12, "text": cfg["sign"]},
        {"type": "arena", "x": a0, "y": 12, "w": aw, "h": 11, "channel": 9},
        {"type": "gate", "x": a0, "y": 12, "channel": 9, "h": 4, "invert": True},
        {"type": "gate", "x": a1, "y": 12, "channel": 9, "h": 4, "invert": True},
    ]
    spots = [a0 + 12, a1 - 12] if duo else [74]
    for (kind, hp), x in zip(cfg["bosses"], spots):
        entities.append({"type": kind, "x": x, "y": FLOATERS.get(kind, 12), "channel": 9, "hp": hp})
    entities += [
        {"type": "medal", "x": (a0 + a1) // 2 if duo else 69, "y": 3, "n": 2},
        {"type": "seed", "x": a0 + 6, "y": 7, "n": 3},
        {"type": "seed", "x": a1 - 6, "y": 7, "n": 4},
        {"type": "guide", "x": 91 + off, "y": 12, "skin": "green", "lines": cfg["bye"]},
        {"type": "spring", "x": 94 + off, "y": 12},
        {"type": "medal", "x": 95 + off, "y": 2, "n": 3},
        {"type": "seed", "x": 98 + off, "y": 9, "n": 5},
        {"type": "goal_interact", "x": 102 + off, "y": 12},
        {"type": "warp", "x": 19, "y": 11, "id": "bonus", "to": "bonus_room"},
        {"type": "room", "x": room_x, "y": H - 1, "w": W - room_x, "h": H},
        {"type": "warp", "x": room_x + 1, "y": 11, "id": "bonus_room", "to": "bonus"},
        {"type": "chest", "x": W - 5, "y": 12, "tier": "gold"},
    ]
    return {"format": 2, "name": cfg["name"], "theme": cfg["theme"], "spawn": [3, 12], "tiles": tiles,
            "entities": entities}


def place_on_island(cfg):
    """Adds the level's node (beside the island's boss node) and a path to it, editing the map's text so its
    formatting stays. Leaves a map that already has the node alone."""
    path = os.path.join(ROOT, "maps", cfg["map"] + ".json")
    text = open(path, encoding="utf-8").read()
    m = json.loads(text)
    level = "res://levels/%s.json" % cfg["file"]
    if any(n["id"] == cfg["node"] or n.get("level") == level for n in m["nodes"]):
        return False  # (already there: islands were renumbered since, tools/renumber_islands.py, so by file too)
    cell = cfg.get("cell") or free_cell(m, next(n for n in m["nodes"] if n["id"] == cfg["after"])["cell"])
    node = {"id": cfg["node"], "type": "level", "cell": cell, "level": "res://levels/%s.json" % cfg["file"]}
    if cfg.get("boss", True):
        node["boss"] = True
    after_line = re.search(r'^(\s*)\{"id": "%s".*$' % re.escape(cfg["after"]), text, re.M)
    if after_line.group(0).rstrip().endswith(","):
        text = text[:after_line.end()] + "\n" + after_line.group(1) + json.dumps(node) + "," + text[after_line.end():]
    else:  # (the last node in the list: the comma goes on it)
        text = text[:after_line.end()] + ",\n" + after_line.group(1) + json.dumps(node) + text[after_line.end():]
    paths = re.search(r'^(\s*)"paths": \[\n', text, re.M)
    text = text[:paths.end()] + paths.group(1) + "  " + json.dumps([cfg["after"], cfg["node"]]) + ",\n" + text[paths.end():]
    json.loads(text)  # (still valid)
    open(path, "w", encoding="utf-8", newline="\n").write(text)
    print("  %s: node %s at %s" % (cfg["map"], cfg["node"], cell))
    return True


def free_cell(m, near):
    """free_cell_within(5) steps of `near`, or further out (7, then 9) if there's no room that close."""
    for reach in (5, 7, 9):
        c = free_cell_within(m, near, reach)
        if c is not None:
            return c
    raise AssertionError("no free cell near %s" % near)


def free_cell_within(m, near, reach):
    """A ground cell 2-5 steps from `near` (off the paths and bridges, at most one step up or down), clear of
    nodes, props and entities (and their neighbours): about 3 steps away, at its height if it can."""
    ground, height = m["ground"], m["height"]
    taken = [n["cell"] for n in m["nodes"]] + [p["cell"] for p in m.get("props", []) if "cell" in p] \
        + [e["cell"] for e in m.get("entities", []) if "cell" in e]
    w, h = m["size"]
    want = height[near[1]][near[0]]
    best = None
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            d = abs(x - near[0]) + abs(y - near[1])
            if not 2 <= d <= reach or ground[y][x] in ".wpb" or abs(int(height[y][x]) - int(want)) > 1:
                continue
            if any(abs(x - c[0]) <= 1 and abs(y - c[1]) <= 1 for c in taken):
                continue
            if any(ground[y + dy][x + dx] == "." for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                continue  # (not right on the shore)
            score = abs(d - 3) + (2 if height[y][x] != want else 0)
            if best is None or score < best[0]:
                best = (score, [x, y])
    return best[1] if best else None


if __name__ == "__main__":
    if "--dry" in sys.argv:
        which = sys.argv[sys.argv.index("--dry") + 1]
        print("\n".join(build(next(c for c in LEVELS if c["file"] == which))["tiles"]))
        sys.exit(0)
    for cfg in LEVELS:
        out = os.path.join(ROOT, "levels", cfg["file"] + ".json")
        with open(out, "w", encoding="utf-8") as f:
            json.dump(build(cfg), f, indent=1)
        print("wrote", out)
        place_on_island(cfg)
