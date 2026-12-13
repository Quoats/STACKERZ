"""The open 3D party arenas: every 3D minigame as its own little island world, on rolling relief like the
islands (smooth hills, cliffs, plateaus with slopes up), each laid out for its game and dressed in its theme,
with the island camera following everyone (not the old side-on view of a 2D level stood up in 3D).

    python tools/make_3d_arenas.py                # writes levels/minigames/<name>_3d.json for every arena
    python tools/make_3d_arenas.py paint crumble  # ...just these
    python tools/make_3d_arenas.py --preview DIR  # also a top-down picture of each into DIR

Each game plays as its 2D one does (MapGame reads the section's "game" key: spawns, hills, coins, gates,
blocks, floor), translated to the open ground: KOs off the island's cliffs into the sea, kings on hilltops,
paint on every slope, crumble floors stacked over a pit, disasters landing all over the island, a volcano to
climb ahead of the lava (its endless tower going on up from the summit), a winding race course across a chain
of islands.

How the ground works (MapData): each cell has a whole height ("tier", in steps of 0.6 units); neighbours up to
two steps apart round into one smooth slope, more than that is a cliff. On top of that the relief (per grid
corner, tenths of a step) rolls the land into hills. "." ground is the sea, a pit in a party game.
"""
import json
import math
import os
import random
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "levels", "minigames")
CELL = 2.0
STEP = 0.6
TILE = 64 * 0.018              # a 2D tile in world units (MapBlocks.TILE)
BASE = 2                       # the land's own tier: its top over the sea
SPAN = 2                       # MapData.SMOOTH_SPAN: rises up to this round into slopes
NEG = "abcdefghij"

# Each theme's grounds (the islands' "blend" layers: main, alt, alt2, road, coast, rock, cap) and what grows there.
LOOK = {
    "meadow": {"layers": "gfapsrn", "cap": 1000, "trees": ["tree", "tree", "bush", "tree", "hedge"],
               "small": ["flower", "flower", "bush", "rock", "mushroom"], "shore": ["palm", "rock"]},
    "snow": {"layers": "niytnr ", "cap": 1000, "trees": ["pine", "pine", "pine", "rock"],
             "small": ["rock", "snowman", "crystal", "rock"], "shore": ["rock"]},
    "haunt": {"layers": "hmapmr ", "cap": 1000, "trees": ["tree", "tree", "mushroom", "bush"],
              "small": ["grave", "mushroom", "rock", "grave", "bush"], "shore": ["rock", "mushroom"]},
    "castle": {"layers": "krltrr ", "cap": 1000, "trees": ["pine", "crystal", "pine", "rock"],
               "small": ["rock", "crystal", "lamp", "rock"], "shore": ["rock"]},
    "alien": {"layers": "zy tyy ", "cap": 1000, "trees": ["crystal", "mushroom", "crystal"],
              "small": ["crystal", "mushroom", "rock", "crystal"], "shore": ["crystal"]},
}


def hc(v):
    assert v <= 10, "a tier over MapData.MAX_HEIGHT (10)"
    return NEG[-v - 1] if v < 0 else "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"[v]


class Arena:
    def __init__(self, key, theme, w, d, seed):
        self.key, self.theme, self.W, self.D = key, theme, w, d
        self.rng = random.Random(seed)
        self.seed = seed
        self.tier = [[None] * w for _ in range(d)]        # None: the sea
        self.relief = [[0.0] * (w + 1) for _ in range(d + 1)]
        self.ground = [[None] * w for _ in range(d)]
        self.props, self.ents, self.blocks = [], [], []
        self.spawns, self.hills, self.coins, self.gates = [], [], [], []
        self.keep = set()                                  # cells kept clear of trees and rocks (where it's played)
        self.flat = set()                                  # corners kept off the rolling (plateau tops, courts)
        self.extra = {}                                    # more of the game key (lava's shaft, race's route)
        lay = LOOK[theme]["layers"]
        self.main, self.alt, self.alt2, self.road, self.coast, self.rock = lay[0], lay[1], lay[2], lay[3], lay[4], lay[5]
        if self.alt2 == " ":
            self.alt2 = self.alt

    # ---- noise
    def noise(self, x, z, scale, k=0):
        """Smooth value noise in 0..1."""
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
        return (self.noise(x, z, scale, k) * 0.6 + self.noise(x, z, scale * 2.1, k + 1) * 0.3
                + self.noise(x, z, scale * 4.3, k + 2) * 0.1)

    # ---- shapes
    def blob(self, cx, cz, rx, rz, wob=0.18, k=0, square=0.0):
        """The cells inside a wobbly round (or, with `square`, a rounded square) shape."""
        out = []
        for z in range(self.D):
            for x in range(self.W):
                dx, dz = (x + 0.5 - cx) / rx, (z + 0.5 - cz) / rz
                a = math.atan2(dz, dx)
                r = 1.0 + wob * (self.noise(math.cos(a) * 2.0 + 7, math.sin(a) * 2.0 + 3, 1.0, k) * 2 - 1)
                p = 2.0 + square * 6.0
                if (abs(dx) ** p + abs(dz) ** p) ** (1.0 / p) <= r:
                    out.append((x, z))
        return out

    def land(self, cells, tier=BASE):
        for x, z in cells:
            self.tier[z][x] = tier
            self.ground[z][x] = self.main

    def sea(self, cells):
        for x, z in cells:
            self.tier[z][x] = None
            self.ground[z][x] = None

    def raise_to(self, cells, tier):
        """A plateau: its cells this high (land only). More than two steps over what's round it: cliffs."""
        for x, z in cells:
            if self.tier[z][x] is not None:
                self.tier[z][x] = tier

    def slope(self, a, b, t0, t1, width=2):
        """A way up: cells from a to b (cell coords) climbing from tier t0 to t1, a step at a time (so it rounds
        into one smooth slope), `width` cells wide."""
        (ax, az), (bx, bz) = a, b
        n = max(abs(bx - ax), abs(bz - az), 1)
        for i in range(n + 1):
            x = round(ax + (bx - ax) * i / n)
            z = round(az + (bz - az) * i / n)
            t = round(t0 + (t1 - t0) * i / n)
            for ox in range(width):
                for oz in range(width):
                    cx, cz = x + ox - width // 2, z + oz - width // 2
                    if 0 <= cx < self.W and 0 <= cz < self.D and self.tier[cz][cx] is not None:
                        if self.tier[cz][cx] < t1:  # (a plateau's own cells stay as they are)
                            self.tier[cz][cx] = t
                        self.keep.add((cx, cz))

    def bump(self, cx, cz, r, h):
        """A round smooth hill (relief, steps) of height h, r cells across its foot."""
        for z in range(self.D + 1):
            for x in range(self.W + 1):
                d = math.hypot(x - cx, z - cz) / r
                if d < 1.0:
                    self.relief[z][x] += h * (0.5 + 0.5 * math.cos(d * math.pi))

    def roll(self, amp, scale=0.11):
        """Rolling land all over (relief), easing off at the coast and on flat-kept corners."""
        for z in range(self.D + 1):
            for x in range(self.W + 1):
                if (x, z) in self.flat:
                    continue
                coast = self.coast_dist_corner(x, z)
                ease = min(coast / 3.0, 1.0)
                self.relief[z][x] += (self.fbm(x, z, scale, 5) - 0.45) * 2.0 * amp * ease

    def keep_flat(self, cells, pad=0):
        for x, z in cells:
            for ox in range(-pad, 2 + pad):
                for oz in range(-pad, 2 + pad):
                    self.flat.add((x + ox, z + oz))

    def flatten(self, cells):
        """Its corners' relief back to nothing (a court, a plateau top that should stay level)."""
        for x, z in cells:
            for ox in (0, 1):
                for oz in (0, 1):
                    self.relief[z + oz][x + ox] = 0.0
                    self.flat.add((x + ox, z + oz))

    # ---- what's where
    def is_land(self, x, z):
        return 0 <= x < self.W and 0 <= z < self.D and self.tier[z][x] is not None

    def coast_dist_corner(self, x, z):
        best = 9.0
        for oz in range(-4, 5):
            for ox in range(-4, 5):
                cx, cz = x + ox, z + oz
                if not self.is_land(cx, cz):
                    best = min(best, math.hypot(ox + 0.5, oz + 0.5))
        return best

    def corner_tier(self, vx, vz, own):
        """MapData._cell_corners: a corner rounds to the mean of the four cells round it, when they're all land
        and no more than SPAN apart; else the cell keeps its own height there."""
        cs = [(vx - 1, vz - 1), (vx, vz - 1), (vx - 1, vz), (vx, vz)]
        if not all(self.is_land(x, z) for x, z in cs):
            return own
        hs = [self.tier[z][x] for x, z in cs]
        if max(hs) - min(hs) > SPAN:
            return own
        return sum(hs) / 4.0

    def top(self, x, z):
        """World y of a cell's middle (MapData.cell_top: the NW-SE diagonal of its corners)."""
        own = self.tier[z][x]
        if own is None:
            return 0.0
        k0 = self.corner_tier(x, z, own) + self.relief[z][x]
        k2 = self.corner_tier(x + 1, z + 1, own) + self.relief[z + 1][x + 1]
        return (k0 + k2) * 0.5 * STEP

    def edge(self, x, z):
        """A land cell next to the sea (or off the grid)."""
        return any(not self.is_land(x + dx, z + dz) for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    def cliff_top(self, x, z):
        t = self.tier[z][x]
        return any(self.is_land(x + dx, z + dz) and t - self.tier[z + dz][x + dx] > SPAN
                   for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)))

    def w(self, x, z):
        """A cell's middle in world x, z."""
        return (x + 0.5) * CELL, (z + 0.5) * CELL

    # ---- things to place
    def ledge(self, x, z, w, d, over=2.4, kind="ledge", thick=0.35):
        """A block over the ground (one-way ledge, crumble, bounce, solid), `over` units above the highest
        ground under it."""
        g = max(self.top(cx, cz) for cx in range(x, x + w) for cz in range(z, z + d) if self.is_land(cx, cz)) \
            if any(self.is_land(cx, cz) for cx in range(x, x + w) for cz in range(z, z + d)) else BASE * STEP
        y1 = g + over
        self.blocks.append([x, z, w, d, round(y1 - thick, 3), round(y1, 3), kind])
        for cx in range(x, x + w):
            for cz in range(z, z + d):
                self.keep.add((cx, cz))
        return y1

    def pillar(self, x, z, w, d, high, kind="solid"):
        """A solid block up from the ground (sunk into it, so slopes never show a gap under it)."""
        lo = min(self.top(cx, cz) for cx in range(x, x + w) for cz in range(z, z + d) if self.is_land(cx, cz))
        hi = max(self.top(cx, cz) for cx in range(x, x + w) for cz in range(z, z + d) if self.is_land(cx, cz))
        self.blocks.append([x, z, w, d, round(lo - 1.0, 3), round(hi + high, 3), kind])
        for cx in range(x, x + w):
            for cz in range(z, z + d):
                self.keep.add((cx, cz))
        return hi + high

    def qbox(self, x, z, steps=4):
        self.props.append({"type": "block", "cell": [x, z], "height": steps})
        self.keep.add((x, z))

    def item_box(self, x, z, over=1.1):
        wx, wz = self.w(x, z)
        self.ents.append({"type": "item_box", "cell": [x, z], "at": [round(wx, 3), round(self.top(x, z) + over, 3), round(wz, 3)]})
        self.keep.add((x, z))

    def spring(self, x, z):
        self.ents.append({"type": "spring", "cell": [x, z], "elevation": int(round(self.top(x, z) / STEP))})
        self.keep.add((x, z))

    def coin(self, x, z, y=None, over=0.3):
        wx, wz = self.w(x, z)
        self.coins.append([round(wx, 3), round((self.top(x, z) if y is None else y) + over, 3), round(wz, 3)])

    def spawn_ring(self, cx, cz, r, n=8, a0=0.0):
        for i in range(n):
            a = a0 + math.tau * i / n
            x, z = int(cx + math.cos(a) * r), int(cz + math.sin(a) * r)
            x, z = self.nearest_land(x, z)
            self.spawns.append([x, z])
            self.keep.add((x, z))

    def nearest_land(self, x, z):
        for r in range(0, 12):
            for oz in range(-r, r + 1):
                for ox in range(-r, r + 1):
                    if max(abs(ox), abs(oz)) == r and self.is_land(x + ox, z + oz) and not self.edge(x + ox, z + oz):
                        return x + ox, z + oz
        return x, z

    def keep_round(self, cx, cz, r):
        for z in range(self.D):
            for x in range(self.W):
                if math.hypot(x + 0.5 - cx, z + 0.5 - cz) <= r:
                    self.keep.add((x, z))

    # ---- dressing
    def paint_ground(self):
        lk = LOOK[self.theme]
        for z in range(self.D):
            for x in range(self.W):
                if not self.is_land(x, z):
                    continue
                g = self.main
                n = self.fbm(x, z, 0.16, 11)
                if n > 0.6:
                    g = self.alt
                elif n < 0.3:
                    g = self.alt2
                if self.cliff_top(x, z):
                    g = self.rock
                elif self.edge(x, z):
                    g = self.coast
                if self.ground[z][x] not in (None, self.main):  # (painted on purpose: a court, a path)
                    continue
                self.ground[z][x] = g

    def dress(self, trees=0.32, small=0.12, rim=2):
        """Trees round the rim (and wherever's not played on), small things dotted about, the shore's own."""
        lk = LOOK[self.theme]
        taken = {tuple(p["cell"]) for p in self.props}
        for z in range(self.D):
            for x in range(self.W):
                if not self.is_land(x, z) or (x, z) in self.keep or (x, z) in taken:
                    continue
                near_sea = min(math.hypot(ox, oz) for oz in range(-rim - 1, rim + 2) for ox in range(-rim - 1, rim + 2)
                               if not self.is_land(x + ox, z + oz)) if any(not self.is_land(x + ox, z + oz)
                               for oz in range(-rim - 1, rim + 2) for ox in range(-rim - 1, rim + 2)) else 99
                r = self.rng.random()
                if self.edge(x, z):
                    if r < small * 0.8:
                        self.props.append({"type": self.rng.choice(lk["shore"]), "cell": [x, z]})
                elif near_sea <= rim + 0.5 and r < trees and not self.cliff_top(x, z):
                    self.props.append({"type": self.rng.choice(lk["trees"]), "cell": [x, z]})
                elif r < small * 0.5:
                    self.props.append({"type": self.rng.choice(lk["small"]), "cell": [x, z]})

    def pieces(self):
        """The game's pieces as the Creator's Party entities (MapGame.with_pieces): each spawn, hill, coin, gate,
        block and race route point, at its cell, a height of its own where it isn't simply the ground's."""
        out = []

        def at(v):
            if len(v) == 2:
                return [int(v[0]), int(v[1])], None
            return [int(math.floor(v[0] / CELL)), int(math.floor(v[2] / CELL))], round(float(v[1]), 3)
        for kind, vals in (("party_spawn", self.spawns), ("party_hill", self.hills), ("party_gate", self.gates)):
            for v in vals:
                cell, top = at(v)
                e = {"type": kind, "cell": cell}
                if top is not None:
                    e["top"] = top
                out.append(e)
        for v in self.coins:
            cell, top = at(v)
            out.append({"type": "party_coin", "cell": cell, "top": top, "over": 0.0})
        for b in self.blocks:
            out.append({"type": "party_block", "cell": [b[0], b[1]], "w": b[2], "d": b[3], "kind": b[6],
                        "top": round(b[5], 3), "over": 0.0, "thick": round(b[5] - b[4], 3)})
        for i, v in enumerate(self.extra.get("route", [])):
            out.append({"type": "party_route", "cell": [int(v[0]), int(v[1])], "n": i + 1})
        return out

    def section(self, name, mode_extra=None):
        heights, grounds, shapes = [], [], []
        for z in range(self.D):
            heights.append("".join(hc(self.tier[z][x]) if self.tier[z][x] is not None else "0" for x in range(self.W)))
            grounds.append("".join(self.ground[z][x] or "." for x in range(self.W)))
            shapes.append("." * self.W)
        relief = [" ".join(str(int(round(v * 10))) for v in row) for row in self.relief]
        lk = LOOK[self.theme]
        game = {"floor": BASE * STEP}
        game.update({k: v for k, v in self.extra.items() if k != "route"})
        if mode_extra:
            game.update(mode_extra)
        pieces = self.pieces()
        cx, cz = self.W // 2, self.D // 2
        return {
            "format": 1, "name": name, "theme": self.theme, "size": [self.W, self.D],
            "height": heights, "ground": grounds, "shape": shapes, "relief": relief,
            "blend": {"layers": lk["layers"], "cap": lk["cap"]},
            "nodes": [{"id": "start", "type": "start", "cell": [cx, cz]}],
            "paths": [], "props": self.props, "entities": self.ents + pieces,
            "camera": "free",
            "game": game,
        }


# ------------------------------------------------------------------------------------------------ the arenas

def battle_meadow(a):
    """A round grassy island, a flat-topped hill in the middle with slopes up two sides, rolling mounds round it,
    ledges floating over the slopes, ? blocks and item boxes - and cliffs all round into the sea for the KOs."""
    a.land(a.blob(13, 13, 11, 10.5, 0.16, 1))
    hill = a.blob(13, 13, 3.6, 3.2, 0.12, 2)
    a.raise_to(hill, BASE + 4)
    a.flatten(hill)
    a.slope((8, 13), (10, 13), BASE, BASE + 4)
    a.slope((18, 13), (16, 13), BASE, BASE + 4)
    for cx, cz in ((6, 7), (20, 7), (6, 19), (20, 19)):
        a.bump(cx, cz, 4.5, 1.6)
    a.roll(0.6)
    a.paint_ground()
    for x, z in ((7, 7), (17, 7), (7, 17), (17, 17)):
        a.ledge(x, z, 2, 2, 2.6)
    a.ledge(12, 12, 2, 2, 3.4)
    for x, z in ((13, 6), (13, 20), (4, 13)):
        a.qbox(x, z)
    for x, z in ((10, 9), (16, 17), (21, 12)):
        a.item_box(x, z)
    a.spawn_ring(13, 13, 7.0, 8, 0.4)
    a.keep_round(13, 13, 8.5)
    a.dress(0.4, 0.12)


def battle_castle(a):
    """A castle courtyard on a rock: a squared-off stone island, four towers at its corners with ramps winding
    up, a sunken well in the middle with a lift sliding across it, banners of lamps on the walls."""
    a.land(a.blob(13, 13, 11, 11, 0.06, 3, square=0.5))
    for cx, cz, sx, sz in ((6, 6, 1, 1), (20, 6, -1, 1), (6, 20, 1, -1), (20, 20, -1, -1)):
        tower = a.blob(cx, cz, 2.6, 2.6, 0.05, 4, square=0.6)
        a.raise_to(tower, BASE + 5)
        a.flatten(tower)
        a.slope((cx + sx * 2, cz + sz * 5), (cx + sx * 2, cz + sz * 3), BASE, BASE + 5)
    well = a.blob(13, 13, 2.2, 2.2, 0.0, 5)
    a.sea(well)
    a.flatten(a.blob(13, 13, 6, 6, 0.0, 6))
    a.roll(0.25)
    a.paint_ground()
    for x, z in ((9, 13), (17, 13), (13, 9), (13, 17)):
        a.ground[z][x] = a.road
    a.ents.append({"type": "mover", "cell": [10, 12], "w": 2, "d": 2, "path": "0,0 6,0", "speed": 90,
                   "at": [round(11 * CELL, 3), round(BASE * STEP + 0.4, 3), round(13 * CELL, 3)]})
    for x, z in ((6, 6), (19, 6), (6, 19), (19, 19)):
        a.ledge(x, z, 2, 2, 2.4)
    for x, z in ((13, 4), (13, 22), (4, 13), (22, 13)):
        a.qbox(x, z)
    for x, z in ((9, 9), (17, 17), (17, 9), (9, 17)):
        a.item_box(x, z)
    a.spawn_ring(13, 13, 6.5, 8, 0.0)
    a.keep_round(13, 13, 9.0)
    a.dress(0.22, 0.14, rim=1)


def battle_zorb(a):
    """An alien crater: a raised rim all the way round, sloping down into a bowl with bounce pads in it and a
    crystal spire in the middle, ledges hanging over it."""
    a.land(a.blob(13, 13, 11.5, 11, 0.2, 7))
    for z in range(a.D):
        for x in range(a.W):
            if a.is_land(x, z):
                d = math.hypot(x + 0.5 - 13, z + 0.5 - 13)
                a.tier[z][x] = BASE + max(0, min(3, int(d - 5.5)))  # (a step a cell: one smooth bowl)
    a.roll(0.5, 0.15)
    a.paint_ground()
    a.pillar(12, 12, 2, 2, 2.6)
    for x, z in ((9, 9), (16, 9), (9, 16), (16, 16)):
        a.pillar(x, z, 1, 1, 0.5, "bounce")
    for x, z in ((5, 12), (20, 12), (12, 5), (12, 20)):
        a.ledge(x, z, 2, 2, 2.8)
    for x, z in ((8, 13), (18, 13)):
        a.qbox(x, z)
    for x, z in ((13, 7), (13, 19), (6, 6)):
        a.item_box(x, z)
    a.spawn_ring(13, 13, 7.0, 8, 0.2)
    a.keep_round(13, 13, 9.0)
    a.dress(0.3, 0.14, rim=2)


def coin_rush(a):
    """A rolling green valley: hills all over, a flat-topped bluff with slopes up, ledges and coins everywhere -
    on the hilltops, in the dips, over the ledges."""
    a.land(a.blob(14, 13, 12, 10.5, 0.2, 8))
    bluff = a.blob(19, 9, 3.2, 2.6, 0.15, 9)
    a.raise_to(bluff, BASE + 4)
    a.flatten(bluff)
    a.slope((14, 9), (16, 9), BASE, BASE + 4)
    for cx, cz, r, h in ((8, 9, 4, 2.2), (9, 17, 5, 2.6), (19, 17, 4, 1.8), (14, 13, 3, 1.2)):
        a.bump(cx, cz, r, h)
    a.roll(1.0, 0.13)
    a.paint_ground()
    for x, z in ((6, 12), (12, 7), (22, 13), (14, 18)):
        y = a.ledge(x, z, 2, 2, 2.5)
        a.coin(x, z, y)
        a.coin(x + 1, z + 1, y)
    for z in range(a.D):
        for x in range(a.W):
            if a.is_land(x, z) and not a.edge(x, z) and (x * 7 + z * 13) % 9 == 0:
                a.coin(x, z)
    a.spawn_ring(14, 13, 5.5, 8, 0.3)
    for x, z in a.spawns:
        a.keep.add((x, z))
    for c in a.coins:
        a.keep.add((int(c[0] / CELL), int(c[2] / CELL)))
    a.dress(0.32, 0.1)


def king_of_the_hill(a):
    """A snowy island of three hills: a big round one in the middle and two cliff-sided bluffs with slopes up -
    the glowing hill moves between their tops."""
    a.land(a.blob(13, 13, 11.5, 10.5, 0.18, 10))
    a.bump(13, 13, 6.5, 6.0)
    west = a.blob(6, 9, 2.8, 2.4, 0.12, 11)
    east = a.blob(20, 18, 2.8, 2.4, 0.12, 12)
    a.raise_to(west, BASE + 5)
    a.raise_to(east, BASE + 5)
    a.flatten(west)
    a.flatten(east)
    a.slope((6, 14), (6, 11), BASE, BASE + 5)
    a.slope((20, 13), (20, 16), BASE, BASE + 5)
    a.roll(0.5)
    a.paint_ground()
    a.bump(19, 6, 3.5, 3.0)  # (a fourth: a knoll by the north shore)
    a.hills = [[13, 13], [6, 9], [20, 18], [19, 6]]
    for x, z in ((13, 13), (6, 9), (20, 18), (19, 6)):
        a.keep_round(x + 0.5, z + 0.5, 3.0)
    a.ledge(9, 16, 2, 2, 2.6)
    a.ledge(17, 8, 2, 2, 2.6)
    a.spawn_ring(13, 13, 8.0, 8, 0.0)
    a.dress(0.42, 0.12)


def paint(a):
    """A snowy plaza in a ring of pines: wide gentle slopes and two low terraces to roll paint over."""
    a.land(a.blob(13, 13, 11.5, 10.5, 0.14, 13))
    for c, t in (((8, 9), BASE + 2), ((18, 17), BASE + 2)):
        a.raise_to(a.blob(c[0], c[1], 3.4, 2.8, 0.15, c[0]), t)
    a.bump(19, 8, 4, 1.4)
    a.bump(7, 18, 4, 1.4)
    a.roll(0.4)
    a.paint_ground()
    a.ledge(12, 12, 3, 3, 2.2)
    a.spawn_ring(13, 13, 6.0, 8, 0.0)
    a.keep_round(13, 13, 9.5)
    a.dress(0.45, 0.06)


def paint_blocks(a):
    """A meadow of stone stacks: pillars of all heights in rings round the middle, their sides and tops to paint."""
    a.land(a.blob(13, 13, 11.5, 11, 0.14, 14))
    a.roll(0.35)
    a.paint_ground()
    a.pillar(12, 12, 2, 2, TILE * 3)
    for i in range(6):
        ang = math.tau * i / 6 + 0.3
        x, z = int(13 + math.cos(ang) * 4.5), int(13 + math.sin(ang) * 4.5)
        a.pillar(x, z, 1, 1, TILE * (1 + i % 2))
    for i in range(8):
        ang = math.tau * i / 8
        x, z = int(13 + math.cos(ang) * 8), int(13 + math.sin(ang) * 8)
        if a.is_land(x, z) and a.is_land(x + 1, z + 1):
            a.pillar(x, z, 2, 1 + i % 2, TILE * (1 + (i % 3)))
    a.spawn_ring(13, 13, 6.3, 8, 0.0)
    a.keep_round(13, 13, 9.6)
    a.dress(0.4, 0.1)


def paint_bounce(a):
    """An alien moonscape of bounce pads: springy blocks all over, ledges high over them to paint from below and
    above."""
    a.land(a.blob(13, 13, 11.5, 11, 0.2, 15))
    a.roll(0.7, 0.14)
    a.paint_ground()
    for i in range(10):
        ang = math.tau * i / 10
        r = 4.0 if i % 2 == 0 else 7.5
        x, z = int(13 + math.cos(ang) * r), int(13 + math.sin(ang) * r)
        a.pillar(x, z, 1, 1, 0.5, "bounce")
    for x, z in ((8, 8), (16, 8), (8, 16), (16, 16), (12, 12)):
        a.ledge(x, z, 2, 2, 4.2)
    a.spawn_ring(13, 13, 5.5, 8, 0.3)
    a.keep_round(13, 13, 9.5)
    a.dress(0.3, 0.12)


def paint_walls(a):
    """A castle maze: curving stone walls in two broken rings round a middle tower, every face of them to paint."""
    a.land(a.blob(13, 13, 11.5, 11.5, 0.06, 16, square=0.35))
    a.roll(0.2)
    a.paint_ground()
    a.pillar(12, 12, 2, 2, TILE * 3)
    for r, gaps, n in ((4.5, (0, 4, 8, 12), 16), (8.0, (2, 9, 15, 21), 26)):
        for i in range(n):
            if i in gaps:
                continue
            ang = math.tau * i / n
            x, z = int(round(13 - 0.5 + math.cos(ang) * r)), int(round(13 - 0.5 + math.sin(ang) * r))
            if a.is_land(x, z) and not any(b[0] == x and b[1] == z for b in a.blocks):
                a.pillar(x, z, 1, 1, TILE * 2)
    for i in range(8):
        ang = math.tau * (i + 0.5) / 8
        x, z = a.nearest_land(int(13 + math.cos(ang) * 6.2), int(13 + math.sin(ang) * 6.2))
        if not any(b[0] == x and b[1] == z for b in a.blocks):
            a.spawns.append([x, z])
    a.keep_round(13, 13, 10.0)
    a.dress(0.2, 0.1, rim=1)


def crumble(a):
    """A haunted pit: three round floors of crumbling stone stacked over a black drop, a ring of dead woods on
    the far shore all round. Each floor gives way under you; the last one up wins."""
    a.land(a.blob(13, 13, 12.5, 12.5, 0.1, 17))
    a.sea(a.blob(13, 13, 9.5, 9.5, 0.12, 18))
    a.roll(0.6)
    a.paint_ground()
    layers = [2.6, 5.0, 7.4, 9.8]
    for y in layers:  # (a row's run as one block: each cell of it still crumbles on its own - MapBlocks)
        for z in range(a.D):
            run = [x for x in range(a.W) if math.hypot(x + 0.5 - 13, z + 0.5 - 13) <= 6.3]
            if run:
                a.blocks.append([run[0], z, len(run), 1, round(y - TILE * 0.5, 3), round(y, 3), "crumble"])
    top = layers[-1]
    for i in range(8):
        ang = math.tau * i / 8
        x, z = int(13 + math.cos(ang) * 3.5), int(13 + math.sin(ang) * 3.5)
        wx, wz = a.w(x, z)
        a.spawns.append([round(wx, 3), round(top, 3), round(wz, 3)])
    a.dress(0.5, 0.15, rim=4)


def potato(a):
    """A round meadow with cover: boulders, bushes and two mounds to dodge round while the bomb goes about."""
    a.land(a.blob(13, 13, 11, 10.5, 0.16, 19))
    a.bump(8, 15, 4, 2.2)
    a.bump(18, 10, 4, 2.2)
    a.roll(0.5)
    a.paint_ground()
    for i in range(7):
        ang = math.tau * i / 7 + 0.2
        x, z = int(13 + math.cos(ang) * 5.5), int(13 + math.sin(ang) * 5.5)
        if a.is_land(x, z):
            a.pillar(x, z, 1, 1, TILE * 1.2)
    for x, z in ((13, 13), (9, 9), (17, 17)):
        a.props.append({"type": "bush", "cell": [x, z]})
    a.spawn_ring(13, 13, 7.5, 8, 0.0)
    a.keep_round(13, 13, 9.0)
    a.dress(0.4, 0.1)


def survival(a):
    """A haunted meadow under a stormy sky: open ground for the meteors and lightning, and three high bluffs with
    slopes winding up them to escape the flood."""
    a.land(a.blob(13, 13, 11.5, 11, 0.16, 20))
    for cx, cz, k, way in ((6, 7, 21, ((10, 9), (8, 8))), (20, 8, 22, ((16, 10), (18, 9))), (13, 20, 23, ((13, 16), (13, 18)))):
        b = a.blob(cx, cz, 2.6, 2.4, 0.12, k)
        a.raise_to(b, BASE + 7)
        a.flatten(b)
        (s0, s1) = way
        a.slope(s0, s1, BASE + 3, BASE + 7)
        a.slope(((s0[0] * 2 - s1[0]) * 1, (s0[1] * 2 - s1[1])), s0, BASE, BASE + 3)
    a.roll(0.5)
    a.paint_ground()
    a.ledge(12, 11, 2, 2, 2.4)
    a.spawn_ring(13, 13, 4.5, 8, 0.0)
    a.keep_round(13, 13, 6.0)
    a.dress(0.35, 0.16, rim=2)


def dodgeball(a):
    """A grass court on a cliff-top island: level ground, a painted line across the middle, low mounds for cover
    on each side, hedges round the edge."""
    a.land(a.blob(15, 11, 13.5, 9.5, 0.12, 24, square=0.3))
    court = [(x, z) for z in range(4, 18) for x in range(4, 26) if a.is_land(x, z)]
    a.flatten(court)
    for x, z in court:
        a.keep.add((x, z))
    a.paint_ground()
    for z in range(4, 18):
        if a.is_land(15, z):
            a.ground[z][15] = a.road
    for cx in (8, 22):
        a.pillar(cx, 10, 1, 2, TILE * 0.9)
    a.spawns = [[9, 7], [9, 14], [11, 11], [7, 11], [21, 7], [21, 14], [19, 11], [23, 11]]
    a.dress(0.35, 0.08, rim=1)


def rugby(a):
    """A long pitch on a green island: end zones at both ends on gentle rises, open ground between, hedges and
    trees along the sides."""
    a.land(a.blob(18, 10, 16.5, 8.5, 0.1, 25, square=0.35))
    a.bump(4, 10, 4, 1.2)
    a.bump(32, 10, 4, 1.2)
    pitch = [(x, z) for z in range(4, 17) for x in range(7, 30) if a.is_land(x, z)]
    a.flatten(pitch)
    for x, z in pitch:
        a.keep.add((x, z))
    a.paint_ground()
    for z in range(4, 17):
        if a.is_land(18, z):
            a.ground[z][18] = a.road
    a.hills = [[5, 10], [31, 10]]
    a.keep_round(5.5, 10.5, 4)
    a.keep_round(31.5, 10.5, 4)
    a.spawns = [[12, 6], [12, 14], [14, 10], [10, 10], [24, 6], [24, 14], [22, 10], [26, 10]]
    a.dress(0.32, 0.06, rim=1)


def waves(a):
    """A hilltop fort: a stone plateau in the middle with slopes up all four sides, the land falling away to the
    shores where the enemies climb up out of the sea."""
    a.land(a.blob(13, 13, 11.5, 11, 0.16, 26))
    fort = a.blob(13, 13, 4.5, 4.5, 0.05, 27, square=0.5)
    a.raise_to(fort, BASE + 4)
    a.flatten(fort)
    for s, e in (((13, 21), (13, 17)), ((13, 5), (13, 9)), ((5, 13), (9, 13)), ((21, 13), (17, 13))):
        a.slope(s, e, BASE, BASE + 4)
    a.roll(0.6)
    a.paint_ground()
    for x, z in fort:
        if a.cliff_top(x, z):
            a.ground[z][x] = a.road
    for i in range(8):
        ang = math.tau * i / 8 + 0.4
        x, z = a.nearest_land(int(13 + math.cos(ang) * 10), int(13 + math.sin(ang) * 10))
        a.gates.append([x, z])
    a.spawn_ring(13, 13, 2.5, 8, 0.0)
    a.ledge(12, 12, 2, 2, 2.6)
    a.keep_round(13, 13, 6.0)
    a.dress(0.3, 0.12)


def laser_tag(a):
    """An alien battlefield of cover: crystal walls and pillars, two raised bases at opposite ends, ledges to
    shoot down from."""
    a.land(a.blob(15, 13, 13.5, 10.5, 0.16, 28))
    for cx in (5, 25):
        base = a.blob(cx, 13, 2.8, 3.2, 0.1, 29 + cx)
        a.raise_to(base, BASE + 4)
        a.flatten(base)
        a.slope((cx + (5 if cx < 15 else -5), 13), (cx + (3 if cx < 15 else -3), 13), BASE, BASE + 4)
    a.roll(0.5)
    a.paint_ground()
    for x, z, w, d in ((11, 8, 1, 3), (19, 15, 1, 3), (14, 12, 2, 2), (9, 16, 2, 1), (20, 9, 2, 1), (15, 5, 1, 1), (15, 20, 1, 1)):
        a.pillar(x, z, w, d, TILE * 1.6)
    a.ledge(14, 7, 2, 2, 2.6)
    a.ledge(14, 17, 2, 2, 2.6)
    a.spawns = [[5, 11], [5, 15], [8, 13], [4, 13], [25, 11], [25, 15], [22, 13], [26, 13]]
    a.keep_round(15, 13, 10)
    a.dress(0.32, 0.1, rim=2)


def lava(a):
    """A volcano island: three rings of cliffs up its sides, a ramp up each one (turning a third of the way
    round each time, so the slow way spirals), springs at the cliff feet for the quick way, a stepped pyramid
    of rock up off the summit to a crown ledge - and the endless tower going on up from there, as in 2D."""
    c = 15
    a.land(a.blob(c, c, 13.5, 13.5, 0.14, 40))
    rings = ((10.5, BASE + 3, 41), (7.5, BASE + 6, 42), (4.5, BASE + 8, 43))
    for r, t, k in rings:
        a.raise_to(a.blob(c, c, r, r, 0.1, k), t)
    summit = a.blob(c, c, 4.5, 4.5, 0.1, 43)
    a.flatten(summit)
    lo = BASE
    for i, (r, t, k) in enumerate(rings):  # (each ramp from the ring below, a third of the way round from the last)
        ang = math.radians(90 + 120 * i)
        a.slope((round(c + math.cos(ang) * (r + 3.2)), round(c + math.sin(ang) * (r + 3.2))),
                (round(c + math.cos(ang) * (r - 0.6)), round(c + math.sin(ang) * (r - 0.6))), lo, t)
        lo = t
    a.roll(0.35)
    a.paint_ground()
    for x, z in summit:
        if a.cliff_top(x, z) or math.hypot(x + 0.5 - c, z + 0.5 - c) < 1.8:
            a.ground[z][x] = a.road
    for i, (r, t, k) in enumerate(rings):  # (springs at each cliff's foot, half way between the ramps)
        ang = math.radians(150 + 120 * i)
        x, z = round(c + math.cos(ang) * (r + 1.4)), round(c + math.sin(ang) * (r + 1.4))
        if a.is_land(x, z):
            a.spring(x, z)
    for i, (r, t, k) in enumerate(rings[:2]):  # (item boxes on the terraces)
        ang = math.radians(30 + 120 * i)
        x, z = round(c + math.cos(ang) * (r - 1.5)), round(c + math.sin(ang) * (r - 1.5))
        a.item_box(x, z)
    for ang in (210, 330):
        a.ledge(round(c + math.cos(math.radians(ang)) * 9), round(c + math.sin(math.radians(ang)) * 9), 2, 2, 2.6)
    # Off the summit: a stepped pyramid, then the crown - a one-way ledge the width of the tower.
    step = 2.3
    for i in range(4):  # (a stepped pyramid of rock: up from any side, a step at a time)
        a.pillar(c - 4 + i, c - 4 + i, 8 - 2 * i, 8 - 2 * i, step * (i + 1))
    x0, x1, z0, z1 = c - 5, c + 5, c - 1, c + 1
    crown = max(a.top(x, z) for x, z in summit) + step * 5
    a.blocks.append([x0, z0, x1 - x0 + 1, z1 - z0 + 1, round(crown - 0.35, 3), round(crown, 3), "ledge"])
    a.coin(c, c, crown)
    a.extra["shaft"] = {"x0": x0, "x1": x1, "z0": z0, "z1": z1, "floor": 0.0, "built": round(crown, 3),
                        "top": round(crown, 3)}
    a.spawn_ring(c, c, 12.3, 8, 0.3)
    a.keep_round(c, c, 12.0)
    a.dress(0.4, 0.14, rim=2)


def race(a):
    """A race across a chain of islands, west to east: a start meadow, a hill to climb and a cliff to drop
    off, a strait to cross on stepping stones (or the ferry), a high mesa (a long ramp round, or a spring up),
    falling platforms over a chasm, a narrow canyon winding between cliffs, a gap crossed on platforms sliding
    to and fro, bounce pads up a sheer cliff (or the long ramp round), then the long run downhill to the flag.
    "route": the way along it, for bots."""
    way = [(4, 12), (12, 9), (21, 6), (28, 9), (31, 12), (38, 16), (45, 16), (51, 13), (58, 9), (66, 11), (70, 13),
           (74, 15), (78, 13), (83, 11)]
    way2 = [(93, 12), (100, 12), (108, 12), (118, 12), (125, 12)]

    def along(p, q, r):
        cells = set()
        n = int(max(abs(q[0] - p[0]), abs(q[1] - p[1])) * 2) + 1
        for i in range(n + 1):
            px, pz = p[0] + (q[0] - p[0]) * i / n, p[1] + (q[1] - p[1]) * i / n
            for z in range(a.D):
                for x in range(a.W):
                    if math.hypot(x + 0.5 - px, z + 0.5 - pz) <= r + a.noise(x, z, 0.3, 50) * 1.2:
                        cells.add((x, z))
        return sorted(cells)
    for i in range(len(way) - 1):
        a.land(along(way[i], way[i + 1], 4.2))
    for i in range(len(way2) - 1):
        a.land(along(way2[i], way2[i + 1], 4.4))
    # The hill: up a long smooth rise to a ridge, then a cliff straight down the far side.
    ridge = [(x, z) for x, z in a.blob(21, 7, 4.2, 4.0, 0.12, 51) if a.is_land(x, z)]
    a.raise_to(ridge, BASE + 6)
    a.slope((11, 10), (17, 8), BASE, BASE + 6, 3)
    a.raise_to([(x, z) for x, z in along((26, 8), (30, 11), 4.4) if a.is_land(x, z) and (x, z) not in ridge], BASE + 1)
    # The strait: open water, two stepping stones across it, the ferry going over beside them.
    a.sea([(x, z) for x, z in along((31, 12), (42, 16), 5.5) if 32 <= x <= 41])
    for x, z in ((34, 14), (38, 15)):
        a.land([(x, z), (x + 1, z), (x, z + 1), (x + 1, z + 1)], BASE)
    # The mesa: a cliff all round; the long way up winds round its south side, the spring is the quick way.
    mesa = [(x, z) for x, z in a.blob(48, 14, 3.6, 4.1, 0.1, 52) if a.is_land(x, z)]
    a.raise_to(mesa, BASE + 8)
    a.flatten(mesa)
    a.land([(x, z) for x in range(42, 53) for z in (19, 20, 21)], BASE)
    a.slope((43, 20), (50, 18), BASE, BASE + 8, 2)
    # The chasm: gone, with falling platforms over it at the mesa's height and a last solid one.
    chasm = [(x, z) for x, z in a.blob(54, 11, 2.6, 4.5, 0.08, 53) if x >= 52]
    a.sea(chasm)
    a.raise_to([(x, z) for x, z in a.blob(59, 9, 3.4, 3.4, 0.1, 54) if a.is_land(x, z)], BASE + 5)
    a.slope((67, 11), (61, 10), BASE, BASE + 5, 3)
    # The canyon: the land either side of a narrow way up to sheer walls.
    canyon = way[9:]
    def near_way(x, z, pts, r):
        for (px, pz), (qx, qz) in zip(pts, pts[1:]):
            dx, dz = qx - px, qz - pz
            t = max(0.0, min(1.0, ((x + 0.5 - px) * dx + (z + 0.5 - pz) * dz) / float(dx * dx + dz * dz)))
            if math.hypot(x + 0.5 - (px + dx * t), z + 0.5 - (pz + dz * t)) <= r:
                return True
        return False
    a.raise_to([(x, z) for z in range(a.D) for x in range(68, 83) if a.is_land(x, z) and not near_way(x, z, canyon, 1.6)],
               BASE + 8)
    # The sliding platforms: open water, two platforms going to and fro across the way.
    a.sea([(x, z) for z in range(a.D) for x in range(85, 92)])
    # The cliff: a sheer mesa, bounce pads at its foot, the long ramp round its south side.
    cliff = [(x, z) for x, z in a.blob(105, 12, 4.4, 5.0, 0.08, 55) if a.is_land(x, z) and x >= 101]
    a.raise_to(cliff, BASE + 8)
    a.flatten(cliff)
    a.land([(x, z) for x in range(94, 109) for z in (15, 16, 17, 18)], BASE)
    a.slope((96, 17), (105, 16), BASE, BASE + 8, 2)
    a.slope((123, 12), (109, 12), BASE, BASE + 8, 4)  # (the long run down to the flag)
    a.roll(0.45)
    a.paint_ground()
    road = []
    for pts in (way, way2):
      for i in range(len(pts) - 1):
        (px, pz), (qx, qz) = pts[i], pts[i + 1]
        n = max(abs(qx - px), abs(qz - pz))
        for k in range(n + 1):
            road.append((round(px + (qx - px) * k / n), round(pz + (qz - pz) * k / n)))
    for k in range(84, 93):
        road.append((k, 12))
    for x, z in road:
        if a.is_land(x, z) and not a.cliff_top(x, z):
            a.ground[z][x] = a.road
        a.keep.add((x, z))
    # The ferry: across the strait and back, beside the stones.
    fy = BASE * STEP + 0.1
    a.ents.append({"type": "mover", "cell": [32, 18], "w": 1.5, "d": 1.5, "path": "0,0 8,0", "speed": 90.0,
                   "at": [round(32 * CELL + 1.5, 3), round(fy, 3), round(18 * CELL + 1.5, 3)]})
    a.spring(43, 15)
    a.item_box(44, 18)
    a.item_box(48, 13)
    my = max(a.top(x, z) for x, z in mesa)
    for i, (x, z) in enumerate(((52, 12), (54, 11), (56, 10))):
        a.ents.append({"type": "falling", "cell": [x, z], "w": 1.4, "d": 1.4,
                       "at": [round((x + 0.5) * CELL, 3), round(my - 0.4 - i * 0.4, 3), round((z + 0.5) * CELL, 3)]})
        a.coin(x, z, my - i * 0.4 + 0.6)
    for x, z0 in ((87, 10), (90, 11)):  # (the sliding platforms, out of step)
        a.ents.append({"type": "mover", "cell": [x, z0], "w": 1.4, "d": 1.4, "path": "0,0 0,3", "speed": 70.0,
                       "at": [round((x + 0.5) * CELL, 3), round(fy, 3), round((z0 + 0.5) * CELL, 3)]})
    a.ledge(99, 10, 2, 5, 0.4, "bounce", 0.6)
    a.item_box(96, 15)
    a.item_box(112, 12)
    a.ledge(29, 6, 2, 2, 2.6)
    a.qbox(13, 12)
    a.qbox(62, 13)
    for x, z in road[::3]:
        if a.is_land(x, z):
            a.coin(x, z)
    gx, gz = way2[-1]
    wx, wz = a.w(gx, gz)
    a.ents.append({"type": "goal", "cell": [gx, gz], "at": [round(wx, 3), round(a.top(gx, gz), 3), round(wz, 3)]})
    a.extra["route"] = [[12, 9], [17, 8], [21, 6], [28, 9], [31, 13], [34, 14], [35, 15], [38, 15], [39, 16],
                        [42, 18], [43, 20], [50, 18], [49, 14], [51, 13], [52, 12], [54, 11], [56, 10], [58, 9],
                        [66, 11], [70, 13], [74, 15], [78, 13], [83, 11], [84, 12], [87, 12], [90, 12], [93, 12],
                        [97, 12], [99, 12], [103, 12], [108, 12], [118, 12]]
    for i in range(8):
        x, z = a.nearest_land(3 + (i % 2) * 2, 9 + (i // 2) * 2)
        a.spawns.append([x, z])
        a.keep.add((x, z))
    a.dress(0.42, 0.12, rim=2)


# key: (builder, grid width, depth, seed)
ARENAS = {
    "battle_meadow": (battle_meadow, 26, 26, 101), "battle_castle": (battle_castle, 26, 26, 102),
    "battle_zorb": (battle_zorb, 26, 26, 103), "coin_rush": (coin_rush, 28, 26, 104),
    "king_of_the_hill": (king_of_the_hill, 26, 26, 105), "paint": (paint, 26, 26, 106),
    "paint_blocks": (paint_blocks, 26, 26, 107), "paint_bounce": (paint_bounce, 26, 26, 108),
    "paint_walls": (paint_walls, 26, 26, 109), "crumble": (crumble, 26, 26, 110), "potato": (potato, 26, 26, 111),
    "survival": (survival, 26, 26, 112), "dodgeball": (dodgeball, 30, 22, 113), "rugby": (rugby, 36, 20, 114),
    "waves": (waves, 26, 26, 115), "laser_tag": (laser_tag, 30, 26, 116), "lava": (lava, 30, 30, 117),
    "race": (race, 130, 24, 118),
}


def build(key):
    with open(os.path.join(OUT, key + ".json"), encoding="utf-8") as f:
        flat = json.load(f)
    fn, w, d, seed = ARENAS[key]
    a = Arena(key, flat["theme"], w, d, seed)
    fn(a)
    sec = a.section(flat["name"].split(": ")[-1])
    level = {
        "format": 2, "name": flat["name"], "theme": flat["theme"], "spawn": [2, 10],
        "minigame": flat["minigame"],
        "start_section": "main",
        "sections": {"main": sec},
        "tiles": ["." * 30] * 14,
        "entities": [],
    }
    return a, level


def preview(a, path):
    """A top-down picture: the land shaded by height, cliffs dark, blocks, spawns, hills and coins marked."""
    from PIL import Image, ImageDraw
    px = 14
    img = Image.new("RGB", (a.W * px, a.D * px), (40, 90, 160))
    dr = ImageDraw.Draw(img)
    for z in range(a.D):
        for x in range(a.W):
            if not a.is_land(x, z):
                continue
            y = a.top(x, z)
            v = max(0, min(255, int(70 + y * 18)))
            col = (v // 2, v, v // 3) if not a.cliff_top(x, z) else (90, 80, 70)
            dr.rectangle([x * px, z * px, x * px + px - 1, z * px + px - 1], fill=col)
    for p in a.props:
        x, z = p["cell"]
        dr.ellipse([x * px + 3, z * px + 3, x * px + px - 4, z * px + px - 4], fill=(20, 60, 20) if p["type"] != "block" else (240, 200, 40))
    for b in a.blocks:
        col = {"solid": (150, 150, 160), "ledge": (200, 150, 90), "crumble": (120, 90, 140), "bounce": (230, 90, 200)}.get(b[6], (255, 255, 255))
        dr.rectangle([b[0] * px + 1, b[1] * px + 1, (b[0] + b[2]) * px - 2, (b[1] + b[3]) * px - 2], outline=col, width=2)
    for s in a.spawns:
        x, z = (s[0], s[1]) if len(s) == 2 else (s[0] / CELL, s[2] / CELL)
        dr.ellipse([x * px + 2, z * px + 2, x * px + px - 2, z * px + px - 2], outline=(255, 255, 255), width=2)
    for h in a.hills:
        dr.ellipse([h[0] * px - 10, h[1] * px - 10, h[0] * px + px + 10, h[1] * px + px + 10], outline=(255, 230, 0), width=2)
    for c in a.coins:
        dr.ellipse([c[0] / CELL * px - 2, c[2] / CELL * px - 2, c[0] / CELL * px + 2, c[2] / CELL * px + 2], fill=(255, 220, 0))
    for g in a.gates:
        dr.rectangle([g[0] * px + 3, g[1] * px + 3, g[0] * px + px - 3, g[1] * px + px - 3], fill=(220, 40, 40))
    img.save(path)


def main():
    args = sys.argv[1:]
    out_dir = None
    if "--preview" in args:
        i = args.index("--preview")
        out_dir = args[i + 1]
        del args[i:i + 2]
    keys = args or list(ARENAS)
    for key in keys:
        a, level = build(key)
        path = os.path.join(OUT, key + "_3d.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(level, f, indent=1)
        print("wrote", os.path.relpath(path, ROOT), "%dx%d" % (a.W, a.D), len(a.blocks), "blocks", len(a.props), "props",
              len(a.spawns), "spawns")
        if out_dir:
            os.makedirs(out_dir, exist_ok=True)
            preview(a, os.path.join(out_dir, key + ".png"))


if __name__ == "__main__":
    main()
