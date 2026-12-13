"""A small kit for laying levels out left to right from segments (the newer
worlds use it: tools/build_worlds.py). It wraps build_levels.Lvl with a cursor
and a ground height that can rise and fall, and every segment keeps what a
player needs in reach: gaps of at most 5 tiles, steps of at most 3, ledges a
jump apart. tools/check_levels.py checks the result.

    K = Kit("Moonlit Cemetery", "haunt", seed=31)
    K.start(lines=[...]); K.run(8, enemies=["walker"]); K.gap(4, liquid=True)
    ...; K.goal(); K.save("w3_5")
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_levels import Lvl, G, H, room_coins, room_blocks, room_tower  # noqa: E402,F401

ROOMS = [room_coins, room_blocks, room_tower]


class Kit:
    def __init__(self, name, theme, seed=1, width=400):
        self.L = Lvl(name, theme, width)
        self.x = 0           # next free column
        self.g = G           # current ground surface row
        self.seed = seed
        self.medals = 0
        self.captives = 0
        self._n = 0

    # --- helpers -----------------------------------------------------------
    def rnd(self, n):
        """A deterministic pick in [0, n)."""
        self._n += 1
        return (self.seed * 7919 + self._n * 104729) % 1000003 % max(n, 1)

    def _ground(self, x0, x1, top=None):
        top = self.g if top is None else top
        for x in range(x0, x1 + 1):
            self.L.rect(x, top, x, H - 1, "#")

    def e(self, type, x, y=None, **props):
        self.L.e(type, x, self.g - 1 if y is None else y, **props)

    # --- segments ----------------------------------------------------------
    def start(self, lines=None, skin="green", sign=None, n=10):
        self._ground(0, n - 1)
        self.L.spawn(3, self.g - 1)
        if lines:
            self.e("guide", 6, lines=lines, skin=skin)
        if sign:
            self.e("sign", 9, text=sign)
        self.x = n

    def run(self, n, enemies=(), coins=True, blocks=None, decor_blocks=False):
        """Flat ground; enemies spread along it; a coin line; a block row over it."""
        x0 = self.x
        self._ground(x0, x0 + n - 1)
        for i, kind in enumerate(enemies):
            ex = x0 + 2 + (i + 1) * (n - 3) // (len(enemies) + 1)
            if isinstance(kind, tuple):
                self.e(kind[0], ex, **kind[1])
            else:
                self.e(kind, ex)
        if coins and n >= 6:
            self.L.coins(x0 + 2, self.g - 2, min(4, n - 4))
        if blocks:
            self.L.blocks(x0 + (n - len(blocks)) // 2, self.g - 4, blocks)
        self.x += n

    def step(self, dh, n=3):
        """Ground rises (dh < 0: up) or falls by |dh| rows (|dh| <= 3) over a short stair."""
        dh = max(-3, min(3, dh))
        x0 = self.x
        new = self.g + dh
        if dh < 0:  # up: one column at the old height, then the new one
            self._ground(x0, x0, self.g)
            self._ground(x0 + 1, x0 + n - 1, new)
        else:       # down: the old height, then a drop on the last column
            self._ground(x0, x0 + n - 2, self.g)
            self._ground(x0 + n - 1, x0 + n - 1, new)
        self.g = new
        self.x += n

    def gap(self, n, liquid=False, hazard=None, arc=True):
        """A pit (or a liquid pool) n columns wide (n <= 5), with a coin arc over it."""
        n = max(1, min(5, n))
        x0 = self.x
        if liquid:
            self.L.rect(x0, H - 3, x0 + n - 1, H - 1, "~")
        if hazard:
            self.e(hazard[0], x0 + n // 2, H - 3, **hazard[1])
        if arc and n >= 3:
            self.L.arc(x0, self.g - 3, n)
        self.x += n

    def hop(self, pieces=3, liquid=True, rise=2, hazard=None):
        """Little platforms across a long pit or pool: gaps of 3, each a little higher or lower."""
        x0 = self.x
        w = pieces * 4 + 3
        if liquid:
            self.L.rect(x0, H - 3, x0 + w - 1, H - 1, "~")
        for i in range(pieces):
            px = x0 + 3 + i * 4
            row = self.g - (rise if i % 2 == 0 else 1)
            self.L.ledge(px, row, 2)
            self.L.coins(px, row - 1, 2)
        if hazard:
            self.e(hazard[0], x0 + w // 2, H - 3, **hazard[1])
        self.x += w

    def mover(self, n=12, liquid=True):
        """A long pit crossed on a moving platform."""
        x0 = self.x
        if liquid:
            self.L.rect(x0, H - 3, x0 + n - 1, H - 1, "~")
        self.L.e("mover", x0 + 1, self.g - 1, w=3, path="0,0 %d,0" % (n - 4), speed=110)
        self.x += n

    def crumble(self, n=10, liquid=False):
        """A pit crossed on falling platforms."""
        x0 = self.x
        if liquid:
            self.L.rect(x0, H - 3, x0 + n - 1, H - 1, "~")
        for i in range(1, n - 1, 3):
            self.L.e("falling", x0 + i, self.g - 1 - (i // 3) % 2, w=2)
        self.x += n

    def ledges(self, n=10, medal=None, coins=True):
        """Flat ground with one-way ledges climbing over it (a medal on the top one)."""
        x0 = self.x
        self._ground(x0, x0 + n - 1)
        rows = [self.g - 3, self.g - 6, self.g - 9]
        for i, row in enumerate(rows):
            lx = x0 + 1 + i * (n - 4) // 3
            self.L.ledge(lx, row, 3)
            if coins:
                self.L.coins(lx, row - 1, 3)
        if medal:
            self.L.e("medal", x0 + 1 + 2 * (n - 4) // 3 + 1, rows[-1] - 1, n=medal)
            self.medals += 1
        self.x += n

    def perch(self, medal, h=7, n=6):
        """A one-way ledge h rows up with a medal on it, over open ground (you walk
        under it): h 7+ is co-op (a friend's head, or a high throw)."""
        x0 = self.x
        self._ground(x0, x0 + n - 1)
        px = x0 + n // 2 - 1
        self.L.ledge(px, self.g - h, 3)
        self.L.e("medal", px + 1, self.g - h - 1, n=medal)
        self.medals += 1
        self.x += n

    def cage(self, n=8, enemy=None):
        """A trapped sprout on a little rise (spin next to the cage to free it)."""
        x0 = self.x
        self._ground(x0, x0 + n - 1)
        self.L.rect(x0 + 2, self.g - 2, x0 + n - 3, self.g - 1, "#")
        self.L.e("captive", x0 + n // 2, self.g - 3)
        self.captives += 1
        if enemy:
            self.e(enemy, x0 + n - 1)
        self.x += n

    def checkpoint(self, n=5):
        self._ground(self.x, self.x + n - 1)
        self.e("checkpoint", self.x + 2)
        self.x += n

    def thing(self, type, n=6, **props):
        """Flat ground with one thing on it (a geyser, a sign, a mount...)."""
        self._ground(self.x, self.x + n - 1)
        self.e(type, self.x + n // 2, **props)
        self.x += n

    def slab(self, n=6, sign=True):
        """A quake slab plugging a corridor (synced pound to break; one pound solo)."""
        x0 = self.x
        self._ground(x0, x0 + n - 1)
        if sign:
            self.e("sign", x0, text="Cracked slab: pound TOGETHER\\nright beside it!")
        sx = x0 + n - 2
        self.L.rect(sx, 0, sx + 1, self.g - 4, "#")
        self.L.e("quake_block", sx, self.g - 1, h=3)
        self.x += n

    def secret(self, room=None):
        """A hidden block and a coin brick somewhere above the last stretch."""
        self.L.set(self.x - 4, self.g - 4, "H")
        self.L.set(self.x - 7, self.g - 4, "C")

    def goal(self, medal=None, room=True):
        """The end: the last medal on a ledge, the goal pole, and (room) a bonus room."""
        x0 = self.x
        self._ground(x0, x0 + 25)
        if medal:
            self.L.ledge(x0 + 3, self.g - 5, 3)
            self.L.e("medal", x0 + 4, self.g - 6, n=medal)
            self.medals += 1
        self.e("goal", x0 + 14)
        self.x += 26
        self.L.w = self.x
        for row in self.L.g:
            del row[self.x:]
        if room:
            r = ROOMS[self.seed % len(ROOMS)]
            self.L.bonus_room(x0 + 20, r)

    def arena(self, boss, hp=None, w=30, h=11, ledges=True, **props):
        """A boss arena: walls, inverted gates, a couple of ledges, the boss in the middle."""
        x0 = self.x
        self._ground(x0, x0 + w - 1)
        top = max(1, self.g - h)
        self.L.rect(x0, top, x0, self.g - 5, "#")
        self.L.rect(x0 + w - 1, top, x0 + w - 1, self.g - 5, "#")
        self.L.e("arena", x0, self.g - 1, w=w, h=h, channel=9)
        self.L.e("gate", x0, self.g - 1, channel=9, h=4, invert=True)
        self.L.e("gate", x0 + w - 1, self.g - 1, channel=9, h=4, invert=True)
        if ledges:
            self.L.ledge(x0 + 5, self.g - 4, 3)
            self.L.ledge(x0 + w - 8, self.g - 4, 3)
            self.L.ledge(x0 + w // 2 - 2, self.g - 7, 4)
        bp = dict(channel=9)
        if hp:
            bp["hp"] = hp
        bp.update(props)
        self.L.e(boss, x0 + w // 2, self.g - 1, **bp)
        self.x += w

    def save(self, key):
        self.L.save(key)
        return self.L
