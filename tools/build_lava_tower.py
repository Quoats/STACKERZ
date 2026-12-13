"""The Floor Is Lava's tower (levels/minigames/lava.json): an endless climb.
The file holds a very tall empty shaft with the first few ledges at the bottom;
the game builds the rest of the tower above the climbers as they go (Minigame
mode "lava" with "endless"), so it's never the same twice. A finish platform
waits at the very top, in case anyone ever gets there. Lava rises from the
floor, faster and faster, and rushes up when it falls behind the group.
Re-running this overwrites it.

    python tools/build_lava_tower.py
"""
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
W, H = 32, 900
FLOOR = H - 4      # the floor's surface row
TOP = 4            # the finish platform's row


def build():
    g = [["."] * W for _ in range(H)]

    def put(x, y, c):
        if 0 <= x < W and 0 <= y < H:
            g[y][x] = c

    for y in range(H):                      # walls
        for x in (0, 1, W - 2, W - 1):
            put(x, y, "#")
    for y in range(FLOOR, H):               # the floor
        for x in range(W):
            put(x, y, "#")
    ents = []
    # staggered ledges every 3 rows: two or three per row, never more than 6
    # columns from one on the row below, so there's always a way up
    patterns = [[(3, 6), (14, 5), (24, 5)], [(8, 6), (19, 6)], [(4, 5), (13, 6), (23, 6)], [(9, 5), (18, 7)],
                [(3, 7), (16, 4), (24, 5)], [(10, 6), (20, 5)]]
    row = FLOOR - 3
    k = 0
    while k < 6:                             # the first ledges (the game builds the rest)
        for x, w in patterns[k % len(patterns)]:
            for i in range(w):
                put(x + i, row, "=")
        if k % 5 == 2:                       # a spring for a big boost
            x, w = patterns[k % len(patterns)][0]
            put(x + w // 2, row - 1, "N")
        if k % 4 == 3:                       # a crumbling stretch
            x, w = patterns[k % len(patterns)][-1]
            for i in range(w):
                put(x + i, row, "X")
        if k % 6 == 1:                       # an item box on a ledge
            x, w = patterns[k % len(patterns)][-1]
            ents.append({"type": "item_box", "x": x + w // 2, "y": row - 1})
        row -= 3
        k += 1
    for x in range(2, W - 2):                # the finish platform
        put(x, TOP, "#")
    for x in (6, 15, 24):
        put(x, TOP - 1, "o")
    ents.append({"type": "sign", "x": 15, "y": TOP - 1, "text": "THE TOP! You win!"})
    for x in range(4, 28, 4):
        put(x, FLOOR - 1, "o")
    out = {"format": 2, "name": "The Floor Is Lava", "theme": "castle", "spawn": [15, FLOOR - 1],
           "minigame": {"mode": "lava", "time": 600, "floor_row": FLOOR, "top_row": TOP,
                        "endless": True, "gen_row": row + 3},
           "tiles": ["".join(r) for r in g], "entities": ents}
    path = os.path.join(ROOT, "levels", "minigames", "lava.json")
    with open(path, "w") as f:
        f.write("{\n")
        f.write('  "format": 2, "name": %s, "theme": %s, "spawn": %s,\n' % (
            json.dumps(out["name"]), json.dumps(out["theme"]), json.dumps(out["spawn"])))
        f.write('  "minigame": %s,\n' % json.dumps(out["minigame"]))
        f.write('  "tiles": [\n' + ",\n".join("    " + json.dumps(r) for r in out["tiles"]) + "\n  ],\n")
        f.write('  "entities": [\n' + ",\n".join("    " + json.dumps(e) for e in ents) + "\n  ]\n}\n")
    print(f"minigames/lava: The Floor Is Lava endless tower ({W}x{H}, {len(ents)} entities)")


if __name__ == "__main__":
    build()
