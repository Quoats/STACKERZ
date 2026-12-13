"""Builds the 3D versions of the party levels (the lobby's 2D / 3D switch: Session.party_path), each one
straight from its 2D level, so the two play the same: the same platforms in the same places, the same
layers, the same gaps, springs, coins, ? boxes and hills.

    python tools/make_3d_modes.py          # writes levels/minigames/<name>_3d.json for every party level

How a 2D level becomes 3D: two tiles across make a cell (MapData.CELL), a tile up is a tile high
(64 px * MapPlayer.MAP_SCALE, as the 3D players jump), and the level gains a few cells of depth. Its ground
row is the island ground (pits are open to the sea below); everything above is blocks (MapBlocks): "#"
solid, "=" one-way ledges, "X" crumble, "N" bounce. Its side walls stay walls; the front and back get
unseen ones (a 2D level has no way out there). Each output is a level with a tiny empty 2D shell that opens
straight into its 3D section ("start_section"); the section's "game" key holds what MapGame reads.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "levels", "minigames")
TILE = 64 * 0.018          # a 2D tile in world units (MapPlayer.MAP_SCALE)
CELL = 2.0                 # MapData.CELL
STEP = 0.6                 # MapData.STEP
GROUND_H = 2               # the ground row's height (steps): its top
DEPTH = 5                  # cells of depth (inside the unseen front and back walls)
LEDGE_T = 0.35             # a one-way ledge's thickness
BLOCK_GAP = 2.4            # MapBuilder.BLOCK_GAP (a ? box's underside over the ground under it)
THEME_GROUND = {"meadow": "g", "snow": "n", "haunt": "h", "cave": "c", "castle": "k", "manor": "h",
                "west": "d", "pirate": "s", "desert": "s", "alien": "z"}
HCH = "0123456789A"
KIND_OF = {"#": "solid", "%": "solid", "=": "ledge", "X": "crumble", "N": "bounce", "-": "ledge", "B": "solid", "C": "solid"}
RANK = {"solid": 4, "crumble": 3, "bounce": 2, "ledge": 1}


def ground_row(tiles):
    """The 2D level's floor: the first row from which every row down is mostly solid (len: no floor)."""
    h, w = len(tiles), len(tiles[0])
    for r in range(h):
        if all(sum(c in "#%<>~" for c in tiles[k][2:-2]) >= (w - 4) * 0.5 for k in range(r, h)):
            return r
    return h


def convert(name, rows_from=None):
    with open(os.path.join(OUT, name + ".json"), encoding="utf-8") as f:
        flat = json.load(f)
    tiles = flat["tiles"]
    if rows_from is not None:
        tiles = tiles[rows_from:]
    H, W = len(tiles), len(tiles[0])
    g = ground_row(tiles)
    ncell = (W - 4 + 1) // 2
    width, depth = ncell + 2, DEPTH + 2
    theme = flat["theme"]
    base = THEME_GROUND.get(theme, "g")
    y0 = GROUND_H * STEP

    def ch(tx, r):
        if 0 <= r < H and 0 <= tx < W:
            return tiles[r][tx]
        return "."

    def cell_x(tx):
        return 1 + (tx - 2) // 2                       # (the cell a tile falls in)

    def wx(tx):
        return (1 + (tx - 2) / 2.0 + 0.25) * CELL      # (a tile's middle in world x: cells span c..c+1)

    def row_y(r):
        return y0 + (g - r - 1) * TILE                 # the bottom of row r

    def pair(cx, r):
        return ch(2 + (cx - 1) * 2, r), ch(3 + (cx - 1) * 2, r)

    def kind_at(cx, r):
        kinds = [KIND_OF[c] for c in pair(cx, r) if c in KIND_OF]
        return max(kinds, key=lambda k: RANK[k]) if kinds else None

    heights = [["0"] * width for _ in range(depth)]
    ground = [["."] * width for _ in range(depth)]
    shape = [["x"] * width for _ in range(depth)]
    for z in range(1, depth - 1):                      # the floor: the ground row, open where it's a pit
        for cx in range(1, width - 1):
            a, b = pair(cx, g)
            if a in "#%<>N" and (b in "#%<>N" or 3 + (cx - 1) * 2 >= W - 2):  # (a pit tile: the cell's a pit, so no gap closes up)
                heights[z][cx] = HCH[GROUND_H]
                gch = base
                if ">" in (a, b):
                    gch = "e"
                elif "<" in (a, b):
                    gch = "u"
                elif "%" in (a, b) and theme == "snow":
                    gch = "i"
                ground[z][cx] = gch
    for z in range(depth):                             # (under the walls: land, low; the walls are blocks)
        for cx in (0, width - 1):
            heights[z][cx] = "0"
            ground[z][cx] = base

    blocks = []
    top_y = row_y(0) + TILE
    for cx in (0, width - 1):                          # the side walls, all the way up
        blocks.append([cx, 0, 1, depth, 0.0, round(top_y, 3), "solid"])
    for z in (0, depth - 1):                           # unseen front and back
        blocks.append([1, z, width - 2, 1, -3.0, round(top_y + 6.0, 3), "glass"])
    runs = []                                           # [cx0, cx1, row, kind]
    for r in range(g):
        cx = 1
        while cx < width - 1:
            kind = kind_at(cx, r)
            if kind is None:
                cx += 1
                continue
            end = cx
            while end + 1 < width - 1 and kind_at(end + 1, r) == kind:
                end += 1
            runs.append([cx, end, r, kind])
            cx = end + 1
    merged = []                                         # [cx0, cx1, top row, kind, bottom row]: pillars as one
    for cx0, cx1, r, kind in runs:
        hit = None
        if kind == "solid":
            for m in merged:
                if m[3] == "solid" and m[0] == cx0 and m[1] == cx1 and m[4] == r - 1:
                    hit = m
        if hit:
            hit[4] = r
        else:
            merged.append([cx0, cx1, r, kind, r])
    for cx0, cx1, rtop, kind, rbot in merged:
        yb, yt = row_y(rbot), row_y(rtop) + TILE
        if kind == "ledge":
            yb = yt - LEDGE_T
        blocks.append([cx0, 1, cx1 - cx0 + 1, DEPTH, round(yb, 3), round(yt, 3), kind])

    def surface_below(tx, r):
        """The top of the first thing to stand on at or under row r in tile column tx (else the ground)."""
        cx = cell_x(tx)
        for k in range(max(r, 0), g):
            if kind_at(cx, k):
                return row_y(k) + TILE
        return y0 if heights[1 + DEPTH // 2][min(max(cx, 0), width - 1)] != "0" else row_y(g - 1) - 30.0

    props, entities, coins, hills, spawns, gates = [], [], [], [], [], []
    zmid = (1 + DEPTH / 2.0) * CELL
    for r in range(g):
        for tx in range(W):
            c = ch(tx, r)
            if c == "o":
                z = 1 + (tx * 7 + r * 3) % DEPTH
                coins.append([round(wx(tx), 3), round(row_y(r), 3), round((z + 0.5) * CELL, 3)])
            elif c == "?":
                props.append(qbox(cell_x(tx), row_y(r) + TILE * 0.5, heights))
    for e in flat.get("entities", []):
        tx, ty = int(e.get("x", 0)), int(e.get("y", 0))
        if rows_from is not None:
            ty -= rows_from
        kind = e.get("type", "")
        if kind == "item_box":  # (as 2D: a box you touch for a power-up, back again after a while)
            entities.append({"type": "item_box", "cell": [cell_x(tx), 1 + DEPTH // 2],
                             "at": [round(wx(tx), 3), round(row_y(ty) + TILE * 0.5 - 0.65, 3), round(zmid, 3)]})
        elif kind == "mover":   # (as 2D: the same width, path and pace, the whole depth across)
            w = max(int(e.get("w", 3)), 1)
            path = []
            for part in str(e.get("path", "0,0 4,0")).split():
                dx, dy = (float(v) for v in part.split(","))
                path.append("%g,0" % (dx / 2.0) if dy == 0 else "%g,0,%g" % (dx / 2.0, -dy * TILE / CELL))
            entities.append({"type": "mover", "cell": [cell_x(tx), 1 + DEPTH // 2], "w": w / 2.0, "d": DEPTH,
                             "path": " ".join(path), "speed": round(float(e.get("speed", 100)) / TILE, 2),  # (px/s to MapThings: a tile a unit across)
                             "at": [round(wx(tx) - 0.5 + w * 0.5, 3), round(row_y(ty) + TILE - 0.4, 3), round(zmid, 3)]})
        elif kind == "falling":  # (as 2D: drops a moment after it's stood on; the whole depth across)
            w = max(int(e.get("w", 2)), 1)
            entities.append({"type": "falling", "cell": [cell_x(tx), 1 + DEPTH // 2], "w": w / 2.0, "d": DEPTH,
                             "at": [round(wx(tx) - 0.5 + w * 0.5, 3), round(row_y(ty) + TILE - 0.4, 3), round(zmid, 3)]})
        elif kind in ("goal", "goal_interact"):  # (Race: the finish line, on what's under it)
            entities.append({"type": "goal", "cell": [cell_x(tx), 1 + DEPTH // 2],
                             "at": [round(wx(tx), 3), round(surface_below(tx, ty), 3), round(zmid, 3)]})
        elif kind in ("spring", "fan"):
            entities.append({"type": kind, "cell": [cell_x(tx), 1 + DEPTH // 2],
                             "elevation": int(round(surface_below(tx, ty) / STEP))})
        elif kind == "hill":
            hills.append([round(wx(tx), 3), round(surface_below(tx, ty), 3), round(zmid, 3)])
    sx, sy = flat.get("spawn", [W // 2, g - 2])
    if rows_from is not None:
        sy -= rows_from
    sy = min(max(int(sy), 0), g - 1)
    def standable(tx):
        return surface_below(tx, sy) > y0 - 1.0

    for i in range(8):                                  # round the 2D spawn, along and across the depth
        tx = int(min(max(int(sx) + (i - 3.5) * 2.2, 3), W - 4))
        k = 0
        while not standable(tx) and k < W:              # (over a pit: along to the nearest floor)
            k += 1
            for t in (tx - k, tx + k):
                if 3 <= t <= W - 4 and standable(t):
                    tx = t
                    break
        z = 1 + (i * 2) % DEPTH
        y = surface_below(tx, sy)
        spawns.append([round(wx(tx), 3), round(y, 3), round((z + 0.5) * CELL, 3)])
    for z in range(1, DEPTH + 1, 2):                    # waves: in at both sides, on the floor
        gates.append([round(wx(3), 3), round(y0, 3), round((z + 0.5) * CELL, 3)])
        gates.append([round(wx(W - 4), 3), round(y0, 3), round((z + 0.5) * CELL, 3)])

    game = {"spawns": spawns, "hills": hills, "blocks": blocks, "coins": coins, "gates": gates, "floor": y0}
    section = {
        "format": 1, "name": flat["name"].split(": ")[-1], "theme": theme, "size": [width, depth],
        "height": ["".join(r) for r in heights], "ground": ["".join(r) for r in ground],
        "shape": ["".join(r) for r in shape],
        "nodes": [{"id": "start", "type": "start", "cell": [width // 2, depth // 2]}],
        "paths": [], "props": props, "entities": entities,
        "camera": "course", "camera_dir": 0, "camera_pitch": 22,
        "game": game,
    }
    return flat, section, (width, depth, y0, top_y)


def qbox(cx, centre, heights):
    """A ? box (MapBuilder "block") centred at height `centre`: its height in steps over the ground under it."""
    z = 1 + DEPTH // 2
    under = HCH.index(heights[z][cx]) * STEP if heights[z][cx] in HCH else 0.0
    return {"type": "block", "cell": [cx, z], "height": int(round((centre - under - BLOCK_GAP - 0.475) / STEP))}


# (the rest are open island arenas now, from tools/make_3d_arenas.py: only the endless lava tower and the race
# course are still built from their 2D levels here)
NAMES = ["lava", "race"]


def main():
    for key in NAMES:
        rows_from = None
        if key == "lava":  # (the 2D tower is endless: its start, the bottom of it; MapGame builds on up)
            with open(os.path.join(OUT, key + ".json"), encoding="utf-8") as f:
                n = len(json.load(f)["tiles"])
            rows_from = n - 18
        flat, section, (w, d, y0, top_y) = convert(key, rows_from)
        if key == "lava":
            game = section["game"]
            built = max([b[5] for b in game["blocks"] if b[6] in ("ledge", "crumble")] + [y0])
            game["shaft"] = {"x0": 1, "x1": w - 2, "z0": 1, "z1": d - 2, "floor": y0, "built": built}
            for b in game["blocks"]:
                if b[6] == "glass":
                    b[5] = round(built + 4.0, 3)
                elif b[6] == "solid" and b[2] == 1 and b[3] == d:
                    b[5] = round(built, 3)      # (the walls: the tower builds them on up as it goes)
        level = {
            "format": 2, "name": flat["name"], "theme": flat["theme"], "spawn": [2, 10],
            "minigame": flat["minigame"],
            "start_section": "main",
            "sections": {"main": section},
            "tiles": ["." * 30] * 14,
            "entities": [],
        }
        path = os.path.join(OUT, key + "_3d.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(level, f, indent=1)
        print("wrote", os.path.relpath(path, ROOT), "%dx%d" % (w, d), len(section["game"]["blocks"]), "blocks")


if __name__ == "__main__":
    main()
