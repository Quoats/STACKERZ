"""Rebuilds King Clucksworth's 3D arena (levels/chicken_3d.json, "The Coop Rumble"): bigger, with hills, a
dip, tall ledges and a raised back terrace, dressed as his royal farmyard (hay bales, hen coops, banners,
fences), with his clucklings (the tiny "chick" enemies) running about.

The section grows from 22 x 62 to 34 x 70: six columns of sea each side, and the arena eight rows deeper.
Everything outside the arena moves with it (x + 6; rows from the old arena's middle on, z + 8), in the same
order: the section's coins and things are saved by list index, so new things are only appended.

Hay, coops and the tall ledges are solid to the King: his peck rush crashes into them (dazed: stomp him),
as it does into the arena's walls. The low hills are one step: he struts up them.

Run once, on the original file (it checks the size and refuses to run twice).
"""
import json
import os
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PATH = os.path.join(ROOT, "levels", "chicken_3d.json")

OLD_W, OLD_D = 22, 62
PAD = 6                 # new columns of sea each side
GROW = 8                # new arena rows
SPLIT = 20              # old rows from here on move down GROW
W, D = OLD_W + PAD * 2, OLD_D + GROW
AX0, AX1, AZ0, AZ1 = 2, W - 3, 8, 31 + GROW   # the arena, shore to shore (inclusive)
BASE = 2


def move(c):
    x, z = c
    return [x + PAD, z + (GROW if z >= SPLIT else 0)]


def h_char(h):
    return str(h)


def main():
    lv = json.load(open(PATH, encoding="utf-8"))
    sec = lv["sections"]["main"]
    if sec["size"] != [OLD_W, OLD_D]:
        sys.exit("chicken_3d's section is %s, not the original %s: already rebuilt?" % (sec["size"], [OLD_W, OLD_D]))
    old_h, old_g, old_s = sec["height"], sec["ground"], sec["shape"]
    hgt = [[0] * W for _ in range(D)]
    gnd = [["."] * W for _ in range(D)]
    shp = [["."] * W for _ in range(D)]
    for z in range(OLD_D):
        for x in range(OLD_W):
            nx, nz = move((x, z))
            hgt[nz][nx] = int(old_h[z][x])
            gnd[nz][nx] = old_g[z][x]
            shp[nz][nx] = old_s[z][x]

    # --- the arena, from scratch -------------------------------------------------------------------------
    def put(x, z, h, g="f", s="."):
        hgt[z][x] = h
        gnd[z][x] = g
        shp[z][x] = s

    for z in range(AZ0, AZ1 + 1):
        for x in range(AX0, AX1 + 1):
            put(x, z, BASE)
    for x in range(AX0, AX1 + 1):  # a raised terrace along the back (one step: walk up it)
        for z in range(AZ0, AZ0 + 3):
            put(x, z, BASE + 1)
    for x in (AX0, AX0 + 1, AX1 - 1, AX1):  # ...and its corners a step higher again
        for z in range(AZ0, AZ0 + 2):
            put(x, z, BASE + 2)

    def mound(cx, cz, r, peak):
        for z in range(cz - r, cz + r + 1):
            for x in range(cx - r, cx + r + 1):
                d = max(abs(x - cx), abs(z - cz))
                h = BASE + max(0, peak - d)
                if AX0 <= x <= AX1 and AZ0 + 3 <= z <= AZ1 and h > hgt[z][x]:
                    put(x, z, min(h, BASE + 3))

    mound(9, 22, 3, 3)    # two big rolling hills either side of the middle (smooth: steps round into slopes)
    mound(25, 25, 3, 3)
    mound(13, 35, 2, 2)   # two lower ones near the way in
    mound(22, 33, 2, 2)
    mound(17, 13, 1, 1)   # and a hump he starts on
    for z in range(25, 31):  # a dip in the middle (a step down, sloped), muddy
        for x in range(14, 20):
            put(x, z, BASE - 1, "p")
    for (x0, z0, h) in ((5, 14, BASE + 2), (27, 14, BASE + 2), (5, 31, BASE + 1), (27, 31, BASE + 1)):
        for z in range(z0, z0 + 2):  # four ledges to fight from: the back two tall (he crashes into them)
            for x in range(x0, x0 + 2):
                put(x, z, h, "f", "x")
    for z in range(36, AZ1 + 1):  # the way in: a dirt track, as the course's
        put(17, z, BASE, "p")

    sec["size"] = [W, D]
    sec["height"] = ["".join(h_char(h) for h in row) for row in hgt]
    sec["ground"] = ["".join(row) for row in gnd]
    sec["shape"] = ["".join(row) for row in shp]

    # --- everything that was there, moved (same order) ---------------------------------------------------
    for n in sec["nodes"]:
        n["cell"] = move(n["cell"])
    for p in sec["props"]:
        p["cell"] = move(p["cell"])
    for e in sec["entities"]:
        e["cell"] = move(e["cell"])
        if e["type"] == "arena":
            e["cell"] = [(AX0 + AX1 + 1) // 2, (AZ0 + AZ1 + 1) // 2]
            e["w"] = AX1 - AX0 + 1
            e["h"] = AZ1 - AZ0 + 1
        if e["type"] == "boss_chicken":
            e["cell"] = [17, 17]

    # --- the farmyard (appended) -------------------------------------------------------------------------
    props = sec["props"]
    for c in ((3, 8), (31, 8), (11, 9), (23, 9), (3, 39), (31, 39)):
        props.append({"type": "banner", "cell": list(c)})
    for c, turn in (((4, 12), 1), ((30, 12), 3), ((4, 36), 1), ((30, 36), 3)):
        props.append({"type": "coop", "cell": list(c), "turn": turn})
    for c in ((8, 17), (26, 18), (12, 28), (22, 28), (8, 34), (27, 27), (14, 19), (20, 37)):
        props.append({"type": "hay", "cell": list(c)})
    for z in (16, 17, 18, 22, 23, 24, 28, 29, 30):  # fences along both shores, with gaps
        props.append({"type": "fence", "cell": [AX0, z], "across": True})
        props.append({"type": "fence", "cell": [AX1, z], "across": True})
    for c in ((6, 20), (28, 21), (11, 31), (24, 31), (16, 11), (18, 11)):
        props.append({"type": "flower", "cell": list(c)})
    for c in ((13, 45), (21, 45), (14, 6), (20, 6)):  # outside: by the checkpoint, and up by the goal
        props.append({"type": "hay", "cell": list(c)})
    props.append({"type": "coop", "cell": [10, 52], "turn": 1})
    props.append({"type": "sign", "cell": [21, 41], "text": "His clucklings guard the coop: stomp them too!\nHay and coops stop his peck rush cold."})

    ents = sec["entities"]
    for c in ((10, 25), (24, 21), (15, 33), (20, 30), (7, 28), (28, 33)):  # his clucklings, round the arena
        ents.append({"type": "chick", "cell": list(c)})
    for c in ((13, 60), (22, 50)):  # ...and a couple loose on the way up
        ents.append({"type": "chick", "cell": list(c)})
    for c in ((9, 21), (25, 24), (17, 27)):  # coins on the hilltops and in the dip
        ents.append({"type": "coin", "cell": list(c)})

    out = json.dumps(lv, indent=1)
    open(PATH, "w", encoding="utf-8", newline="\n").write(out + "\n")
    print("chicken_3d: %dx%d, arena %d..%d x %d..%d" % (W, D, AX0, AX1, AZ0, AZ1))
    for z, row in enumerate(sec["height"]):
        print("%2d %s  %s" % (z, row, sec["shape"][z]))


if __name__ == "__main__":
    main()
