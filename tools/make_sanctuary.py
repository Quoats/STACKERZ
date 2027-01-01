"""The Pet Sanctuary: the island in the middle of the sea (maps/pet_sanctuary.json), with no levels on it: a plaza with the Pet
Box, and a habitat all round it for each sort of pet, where every pet you've ever met lives (scripts/map/pet_sanctuary.gd).

    python tools/make_sanctuary.py            # writes maps/pet_sanctuary.json

The same island every run. "habitats" is the game's: [name, sort, x, z, r] in cells - a sort per SORTS in pet_sanctuary.gd. Where
it lies on the sea is MapScreen.LAYOUT. (It can be changed in the Island Editor too; running this again starts it afresh.)
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_open_islands import MAPS, Noise, fmt, smooth  # noqa: E402

W, D = 76, 60
CX, CZ = 38, 31
HABITATS = [  # name, sort, x, z, r, its ground
    ["Blossom Garden", "garden", 19, 15, 7.5, "g"],
    ["Cloud Roost", "sky", 38, 10, 7.0, "g"],
    ["Wonder Garden", "wonder", 57, 15, 7.5, "y"],
    ["Splash Lagoon", "sea", 62, 32, 7.5, "w"],
    ["Sunny Plains", "plains", 54, 48, 7.5, "s"],
    ["Snowy Nook", "snow", 37, 50, 6.0, "n"],
    ["Cosy Farm", "farm", 20, 47, 7.5, "g"],
    ["Whisker Woods", "woods", 13, 31, 7.5, "a"],
]


def main():
    noise = Noise(777)
    rnd = random.Random(778)
    land = [[False] * W for _ in range(D)]
    edge = [[0.0] * W for _ in range(D)]
    for z in range(D):
        for x in range(W):
            e = math.hypot((x + 0.5 - CX) / 35.0, (z + 0.5 - CZ) / 27.5)
            e += noise.fbm(x * 0.09, z * 0.09, 3) * 0.1
            edge[z][x] = e
            home = any(math.hypot(x - h[2], z - h[3]) < h[4] + 1.2 for h in HABITATS)  # (the coast never cuts into one)
            land[z][x] = (e < 1.0 or home) and 1 < x < W - 2 and 1 < z < D - 2
    ground = [["." for _ in range(W)] for _ in range(D)]
    for z in range(D):
        for x in range(W):
            if land[z][x]:
                ground[z][x] = "s" if edge[z][x] > 0.9 else "g"

    def spread(cx, cz, r, ch, rough=1.0):
        for z in range(D):
            for x in range(W):
                d = math.hypot(x - cx, z - cz) + noise.fbm(x * 0.3 + 40, z * 0.3, 2) * rough
                if d < r and land[z][x]:
                    ground[z][x] = ch

    for (_n, sort, x, z, r, g) in HABITATS:
        if sort == "sea":
            spread(x, z, r + 1.6, "s")
            spread(x, z, r, "w", 0.6)
        else:
            spread(x, z, r, g)
    # the plaza, and a winding stone way out to each habitat
    spread(CX, CZ, 6.6, "p", 0.0)
    road = set()
    gates = []
    for (_n, sort, x, z, r, _g) in HABITATS:
        L = math.hypot(x - CX, z - CZ)
        ux, uz = (x - CX) / L, (z - CZ) / L
        end = L - r * (1.15 if sort == "sea" else 0.72)
        bend = rnd.choice([-1.6, 1.6])
        s = 4.0
        while s < end:
            w = math.sin(s / end * math.pi) * bend
            px, pz = CX + ux * s - uz * w, CZ + uz * s + ux * w
            for dx in (-0.5, 0.5):
                for dz in (-0.5, 0.5):
                    c = (int(round(px + dx)), int(round(pz + dz)))
                    if ground[c[1]][c[0]] not in ".w":
                        ground[c[1]][c[0]] = "p"
                        road.add(c)
            s += 0.5
        side = L - r - 0.6
        gates.append((CX + ux * side - uz * 2.6, CZ + uz * side + ux * 2.6, ux, uz))
    # the lie of the land: a gentle shore, all but level where people and pets walk, the roost up on a hill of its own
    roost = HABITATS[1]
    relief = []
    for z in range(D + 1):
        row = []
        for x in range(W + 1):
            near = [(x - dx, z - dz) for dx in (0, 1) for dz in (0, 1)]
            if not any(0 <= a < W and 0 <= b < D and land[b][a] for a, b in near):
                row.append(-10)
                continue
            e = math.hypot((x - CX) / 35.0, (z - CZ) / 27.5) + noise.fbm(x * 0.09, z * 0.09, 3) * 0.1
            v = 14.0 * smooth((1.0 - e) / 0.16)
            clear = min([math.hypot(x - CX, z - CZ) - 7.5] + [math.hypot(x - h[2], z - h[3]) - h[4] - 1.5 for h in HABITATS]
                        + [math.hypot(x - a, z - b) * 1.5 - 2.0 for a, b in road])
            v += max(noise.fbm(x * 0.13 + 9, z * 0.13 + 4, 2) + 0.35, 0.0) * 26.0 * smooth(clear / 4.0) * smooth((1.0 - e) / 0.2)
            v += 34.0 * smooth(1.25 - math.hypot(x - roost[2], z - roost[3]) / 9.0) * smooth((1.0 - e) / 0.25)
            row.append(int(round(v)))
        relief.append(row)
    lag = HABITATS[3]
    for z in range(D + 1):  # (the lagoon's water lies level, to its very edge)
        for x in range(W + 1):
            if relief[z][x] > -10 and any(0 <= x - a < W and 0 <= z - b < D and ground[z - b][x - a] == "w" for a in (0, 1) for b in (0, 1)):
                relief[z][x] = 12

    nodes = [{"id": "start", "type": "start", "cell": [CX, CZ + 1]},
             {"id": "petbox", "type": "house", "kind": "petbox", "cell": [CX, CZ - 5]},
             {"id": "to1", "type": "pipe", "to": "res://maps/world_1.json", "cell": [CX + 5, CZ + 4]}]
    paths = [["start", "petbox"], ["start", "to1"]]
    props = []
    taken = {(CX, CZ + 1)}
    for dx in range(-2, 3):
        for dz in range(-2, 3):
            taken.add((CX + dx, CZ - 5 + dz))
            taken.add((CX + 5 + dx, CZ + 4 + dz))

    def put(kind, x, z, **more):
        c = (int(round(x)), int(round(z)))
        if c in taken or not (0 <= c[0] < W and 0 <= c[1] < D) or ground[c[1]][c[0]] in ".w" or (c in road and kind != "lamp"):
            return False
        taken.add(c)
        props.append({"type": kind, "cell": [c[0], c[1]], **more})
        return True

    for (h, g) in zip(HABITATS, gates):
        put("sign", g[0], g[1], text=h[0])
    for k in range(8):  # lamps and flower beds round the plaza, between the ways out
        a = math.tau * (k + 0.5) / 8
        put("lamp", CX + math.cos(a) * 6.2, CZ + math.sin(a) * 6.2)
    for k in range(40):
        a = math.tau * k / 40
        put("flower", CX + math.cos(a) * 7.6, CZ + math.sin(a) * 7.6)
    what = {"garden": (["flower", "flower", "bush", "flower", "mushroom"], 0), "sky": (["rock", "flower", "bush"], 0),
            "wonder": (["crystal", "crystal", "mushroom", "flower"], 0), "sea": (["palm", "rock", "bush", "flower"], 0),
            "plains": (["cactus", "palm", "rock", "bush"], 0), "snow": (["pine", "snowman", "pine", "rock"], 0),
            "farm": (["fence", "fence", "hay", "flower"], 0), "woods": (["tree", "tree", "mushroom", "bush", "tree"], 0)}
    for (_n, sort, x, z, r, _g) in HABITATS:  # what grows round each, on its rim (the middle's for the pets), its gate left open
        kinds = what[sort][0]
        n = 26 if sort in ("garden", "farm") else 20
        way = math.atan2(CZ - z, CX - x)
        for k in range(n):
            a = math.tau * k / n
            off = abs((a - way + math.pi) % math.tau - math.pi)
            if off < 0.5:
                continue
            kind = kinds[k % len(kinds)]
            rr = r + (2.4 if sort == "sea" else 1.0) + (rnd.random() * 1.4 if kind != "fence" else 0.0)
            more = {"across": True} if kind == "fence" and abs(math.cos(a)) > 0.7 else {}
            put(kind, x + math.cos(a) * rr, z + math.sin(a) * rr, **more)
    for (x, z, turn) in ((15, 51, 1), ):
        put("coop", x, z, turn=turn)
    for _ in range(900):  # the land between: woods and flowers, thick away from the ways
        x, z = rnd.randrange(3, W - 3), rnd.randrange(3, D - 3)
        if ground[z][x] not in "gs" or min(math.hypot(x - h[2], z - h[3]) - h[4] for h in HABITATS) < 3.0 \
                or math.hypot(x - CX, z - CZ) < 9.5 or min(math.hypot(x - a, z - b) for a, b in road) < 2.5:
            continue
        kind = rnd.choice(["palm", "palm", "rock"] if ground[z][x] == "s" else ["tree", "tree", "bush", "flower", "flower", "mushroom"])
        if kind in ("tree", "palm") and any(p["type"] in ("tree", "palm", "pine") and math.hypot(p["cell"][0] - x, p["cell"][1] - z) < 3.0 for p in props):
            continue
        put(kind, x, z)
    entities = [
        {"type": "guide", "cell": [CX + 3, CZ + 2], "skin": "green", "lines": ["Welcome to the Pet Sanctuary!",
            "Every pet you've ever met lives here.\\nWalk up to one and press Grab to say hello.".replace("\\n", "\n"),
            "Play with them, give them a treat,\nor ask one to come along with you.", "The Pet Box swaps your whole line in one go,\nand its bell calls everyone to the plaza.", "God made every one of them,\nand gave them to us to look after."]},
        {"type": "guide", "cell": [CX - 4, CZ + 2], "skin": "blue", "lines": ["A pet grows through eight stages.\nDo you know what comes after Rainbow?",
            "A good nose finds buried treasure.\nFollow the sparkles, then crouch and dig!"]},
    ]
    out = {"format": 1, "name": "Pet Sanctuary", "theme": "meadow", "size": [W, D],
           "blend": {"layers": "gyapsrn", "cap": 1000},
           "habitats": [[h[0], h[1], h[2], h[3], h[4]] for h in HABITATS],
           "areas": [["Sanctuary Plaza", CX, CZ, 7]] + [[h[0], h[2], h[3], h[4]] for h in HABITATS],
           "height": ["0" * W for _ in range(D)], "ground": ["".join(r) for r in ground],
           "relief": [" ".join(str(v) for v in r) for r in relief],
           "nodes": nodes, "paths": paths, "props": props, "entities": entities}
    with open(os.path.join(MAPS, "pet_sanctuary.json"), "w", encoding="utf-8", newline="\n") as f:
        f.write(fmt(out))
    print("maps/pet_sanctuary.json: %d props" % len(props))


if __name__ == "__main__":
    main()
