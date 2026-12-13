"""Generates the shipped levels (Worlds 1-3 and the minigames) into levels/*.json.

This was used once to author the first versions. From here on, edit levels in
the in-game Level Editor - re-running this script OVERWRITES those edits:

    python tools/build_levels.py            # writes every level
    python tools/build_levels.py w1_2       # just one

Grid: 18 rows, ground surface on row 13. An entity at (x, y) stands on the
bottom of cell y, so things standing on row-13 ground use y = 12.

Secrets: "H" hidden blocks, "C" coin bricks, and a bonus room per level built
past the right end (bonus_room), reached through a warp pipe.
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
H = 18
G = 13


class Lvl:
    def __init__(self, name, theme, w):
        self.name, self.theme, self.w = name, theme, w
        self.g = [["."] * w for _ in range(H)]
        self.ents = []
        self.spawn_at = [3, G - 1]
        self.minigame = None

    # --- terrain -----------------------------------------------------------
    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < H:
            self.g[y][x] = c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def ground(self, x0, x1, top=G, c="#"):
        self.rect(x0, top, x1, H - 1, c)

    def clear(self, x0, y0, x1, y1):
        self.rect(x0, y0, x1, y1, ".")

    def pit(self, x0, x1):
        self.clear(x0, 0, x1, H - 1)

    def liquid(self, x0, x1, top=15):
        """A pit with deadly water / lava filling it from row `top` down."""
        self.clear(x0, G - 3, x1, H - 1)
        self.rect(x0, top, x1, H - 1, "~")

    def ledge(self, x, y, w):
        self.rect(x, y, x + w - 1, y, "=")

    def blocks(self, x, y, s):
        for i, c in enumerate(s):
            if c != " ":
                self.set(x + i, y, c)

    def coins(self, x, y, n, step=1):
        for i in range(n):
            self.set(x + i * step, y, "o")

    def arc(self, x, y, n):
        """Coin arc over a gap: highest in the middle."""
        for i in range(n):
            d = abs(i - (n - 1) / 2)
            self.set(x + i, y - int(round(2 - d)) if d < 2 else y, "o")

    def pipe(self, x, top, bottom=G - 1):
        self.rect(x, top, x + 1, bottom, "p")

    def stairs(self, x, n, base=G):
        for i in range(n):
            self.rect(x + i, base - 1 - i, x + i, base - 1, "#")

    def slope_up(self, x, base, n, c="#"):
        """Rise n rows from ground top `base`; plateau top is base - n from x + n."""
        for i in range(n):
            self.set(x + i, base - 1 - i, "/")
            self.rect(x + i, base - i, x + i, H - 1, c)

    def slope_down(self, x, top, n, c="#"):
        """Descend n rows starting from plateau top `top`."""
        for i in range(n):
            self.set(x + i, top + i, "\\")
            self.rect(x + i, top + i + 1, x + i, H - 1, c)

    def spikes(self, x0, x1, y=G - 1):
        self.rect(x0, y, x1, y, "^")

    # --- entities ----------------------------------------------------------
    def e(self, type, x, y=G - 1, **props):
        d = {"type": type, "x": x, "y": y}
        d.update(props)
        self.ents.append(d)

    def spawn(self, x, y=G - 1):
        self.spawn_at = [x, y]

    def gate_wall(self, x, ch, top=2, h=4, invert=False):
        """A gate on the ground with solid wall above it up to row `top`."""
        self.rect(x, top, x, G - 1 - h, "#")
        self.e("gate", x, G - 1, channel=ch, h=h, invert=invert)

    # --- secrets -----------------------------------------------------------
    def floor_at(self, x):
        """Top row of the solid ground at the bottom of column x."""
        y = H - 1
        while y > 0 and self.g[y - 1][x] in "#%":
            y -= 1
        return y

    def widen(self, n):
        for r in self.g:
            r.extend(["."] * n)
        self.w += n

    def bonus_room(self, pipe_x, layout, top=None):
        """A warp pipe at pipe_x (an existing pipe whose top row is `top`, or a new
        2-tall one on the floor) down into a bonus room built past the right end
        of the level. The room's own pipe brings everyone back out the same pipe."""
        if top is None:
            floor = self.floor_at(pipe_x)
            top = floor - 2
            self.pipe(pipe_x, top, floor - 1)
        self.e("warp", pipe_x, top, id="bonus", to="bonus_room")
        rw = 30                                        # inside width
        base = self.w
        self.widen(rw + 6)
        self.rect(base, 0, base + 1, H - 1, "#")       # the level's end wall
        rx = base + 2
        self.rect(rx, 0, rx + rw + 3, 1, "#")          # ceiling
        self.rect(rx, 0, rx + 1, H - 1, "#")
        self.rect(rx + rw + 2, 0, rx + rw + 3, H - 1, "#")
        self.rect(rx, G, rx + rw + 3, H - 1, "#")      # floor
        self.e("room", rx, H - 1, w=rw + 4, h=H)
        ix = rx + 2
        self.pipe(ix + 1, G - 2)
        self.e("warp", ix + 1, G - 2, id="bonus_room", to="bonus")
        layout(self, ix + 5, rw - 6)

    # --- moves: crawl spaces and ground-pound stashes ---------------------------
    def free_flat(self, start, n, stop=0.85, avoid=(), clear=3, depth=1):
        """First spot past column `start`: n columns (plus one each side) of flat
        ground at one height with `clear` empty rows above it, `depth` solid rows
        under its surface, and nothing placed there. Returns (x, surface row) or None."""
        x = int(start)
        while x + n + 1 < int(self.w * stop):
            cols = range(x - 1, x + n + 1)
            f = self.floor_at(x - 1)
            ok = 2 <= f - clear and f + depth <= H
            ok = ok and all(self.floor_at(c) == f and all(self.g[y][c] in "#%" for y in range(f, min(H, f + depth)))
                            and all(self.g[y][c] == "." for y in range(f - clear, f)) for c in cols)
            busy = any(x - 2 <= e["x"] <= x + n + 1 and f - clear - 1 <= e["y"] <= f for e in self.ents)
            busy = busy or any(x - 4 <= a <= x + n + 3 for a in avoid)
            if ok and not busy:
                return x, f
            x += 1
        if start > self.w * 0.1:
            return self.free_flat(self.w * 0.1, n, min(stop, start / self.w + 0.02), avoid, clear, depth)
        return None

    def crawl_mound(self, x, n, f=G, h=2, reward="coins"):
        """A mound of ground on the surface at row f with a crawl space through its
        bottom row: half blocks ("-") leave room only for a crouching player.
        reward: coins along the tunnel, or "1up" for an extra-life heart in the middle."""
        self.rect(x, f - 1 - h, x + n - 1, f - 2, "#")
        self.rect(x, f - 1, x + n - 1, f - 1, "-")
        if reward == "1up":
            self.e("powerup", x + n // 2, f - 1, kind="1up")
        else:
            for i in range(1, n - 1):
                self.e("coin", x + i, f - 1)

    def pound_stash(self, x, f=G, n=3):
        """Bricks set into the floor over a little pit of coins: ground pound through."""
        self.rect(x, f, x + n - 1, f, "B")
        self.clear(x, f + 1, x + n - 1, f + 2)
        self.coins(x, f + 2, n)

    def moves_pass(self, tall=False, avoid=()):
        """A crawl space, a pound stash and (tall) a wall you can only crawl through
        (or tower over), each on the first free flat stretch past a share of the level."""
        placed = {}
        spot = self.free_flat(self.w * 0.2, 5, avoid=avoid)
        if spot:
            self.crawl_mound(spot[0], 5, spot[1])
            placed["crawl"] = spot[0]
        spot = self.free_flat(self.w * 0.42, 3, avoid=avoid, clear=1, depth=4)
        if spot:
            self.pound_stash(spot[0], spot[1])
            placed["pound"] = spot[0]
        if tall:
            spot = self.free_flat(self.w * 0.55, 4, avoid=avoid, clear=6)
            if spot:
                self.crawl_mound(spot[0], 4, spot[1], h=5, reward="1up")
                placed["wall"] = spot[0]
        return placed

    def place_mount(self, start, kind, sign=None, avoid=()):
        """This world's mount on the first free flat stretch past a share of the level
        (with a sign before it when given)."""
        spot = self.free_flat(self.w * start, 5 if sign else 2, avoid=avoid)
        if spot:
            self.e("mount", spot[0] + (3 if sign else 1), spot[1] - 1, kind=kind)
            if sign:
                self.e("sign", spot[0], spot[1] - 1, text=sign)
        return spot

    def place_npc(self, start, skin, lines, avoid=()):
        """A talking NPC on the first free flat spot past a share of the level."""
        spot = self.free_flat(self.w * start, 1, avoid=avoid, clear=2)
        if spot:
            self.e("guide", spot[0], spot[1] - 1, lines=lines, skin=skin)
        return spot

    def save(self, key):
        rows = ["".join(r) for r in self.g]
        path = os.path.join(ROOT, "levels", key + ".json")
        with open(path, "w") as f:
            f.write("{\n")
            f.write('  "format": 2, "name": %s, "theme": %s, "spawn": %s,\n' % (
                json.dumps(self.name), json.dumps(self.theme), json.dumps(self.spawn_at)))
            if self.minigame:
                f.write('  "minigame": %s,\n' % json.dumps(self.minigame))
            f.write('  "tiles": [\n' + ",\n".join("    " + json.dumps(r) for r in rows) + "\n  ],\n")
            f.write('  "entities": [\n' + ",\n".join("    " + json.dumps(e) for e in self.ents) + "\n  ]\n}\n")
        print(f"{key}: {self.name} ({self.w} wide, {len(self.ents)} entities)")


# --- bonus room layouts: (level, first free column, width) ---------------------

def room_coins(L, x, n):
    """A coin carpet, coin arcs and a row of blocks with coin bricks and a ? inside."""
    L.coins(x, G - 2, n)
    for i in range(3):
        L.arc(x + 1 + i * 8, G - 5, 5)
    L.blocks(x + 7, 6, "BCB?BCB")
    L.coins(x + 7, 4, 7)


def room_blocks(L, x, n):
    """Brick rows full of coin bricks, two ? blocks and coins on a ledge."""
    L.blocks(x, 9, "BCBCBCB")
    L.blocks(x + 10, 9, "?BC?")
    L.ledge(x + 3, 5, 8)
    L.coins(x + 3, 4, 8)
    L.coins(x + 15, G - 2, 8)
    L.arc(x + 16, 7, 5)


def room_tower(L, x, n):
    """Ledges climbing toward the ceiling, coins on every step, blocks at the top."""
    for dx, y in ((0, 11), (5, 9), (10, 7)):
        L.ledge(x + dx, y, 4)
        L.coins(x + dx, y - 1, 4)
    L.blocks(x + 11, 4, "?C")
    L.coins(x + 10, 3, 4)
    L.ledge(x + 16, 5, 5)
    L.coins(x + 16, 4, 5)
    L.coins(x + 18, G - 2, 6)


# ============================================================================
# World 1 - Sunny Meadows
# ============================================================================

def w1_1():
    L = Lvl("Meadow March", "meadow", 200)
    L.ground(0, 35)
    L.spawn(3)
    L.e("guide", 7, lines=["Welcome to Sunny Meadows!", "Hold RUN to sprint.\nPress JUMP again in the air to double jump.",
                           "GRAB picks up a friend.\nGRAB again throws them!",
                           "Knocked out? You float back in a bubble.\nTouch a friend's bubble to pop it!",
                           "Falling behind? LB / Q hides you\nin a bubble too."], skin="green")
    L.e("sign", 13, text="Stomp enemies from above!\nSPIN works on most of them too.")
    L.coins(16, 10, 4)
    L.blocks(18, 9, "B?B?B")
    L.e("walker", 26)
    L.pipe(31, 11)
    L.arc(35, 9, 5)
    L.ground(39, 59)
    L.slope_up(41, G, 2)
    L.rect(43, 11, 50, 12, "#")
    L.slope_down(51, 11, 2)
    L.e("walker", 45, 10)
    L.e("walker", 48, 10, dir=1)
    L.coins(44, 9, 6)
    L.ledge(46, 8, 3)
    L.e("medal", 47, 4, n=1)
    L.e("hopper", 57)
    L.ground(60, 76)
    L.pipe(62, 10)
    L.e("plant", 62, 9)
    L.e("turtle", 66)
    L.blocks(65, 9, "B?B")
    L.pipe(70, 9)
    L.ledge(78, 10, 2)
    L.arc(77, 8, 5)
    L.ground(82, 199)
    L.e("checkpoint", 85)
    L.e("sign", 89, text="Some doors need a crowd.\nBring your friends!")
    L.e("helper", 92, need=2, radius=3, channel=1, ask="This gate is stuck!\nTwo of you, give me a hand!",
        thanks="Heave-ho! It's open!")
    L.gate_wall(97, 1)
    L.blocks(103, 9, "BB?BB")
    L.blocks(105, 5, "?")
    L.e("turtle", 110)
    L.e("walker", 114)
    L.coins(110, 10, 5)
    L.e("sign", 117, text="Too high to reach?\nStand on a friend's head\nand jump off it!")
    L.ledge(121, 6, 2)
    L.e("medal", 122, 5, n=2)
    L.spikes(127, 130)
    L.coins(127, 9, 4)
    L.e("walker", 133)
    L.rect(136, 11, 141, 12, "#")
    L.e("sign", 135, text="A sprout is trapped!\nSpin next to the cage to free it.")
    L.e("captive", 139, 10)
    L.e("spring", 146)
    L.ledge(146, 4, 7)
    L.coins(147, 3, 3)
    L.e("medal", 151, 3, n=3)
    L.e("flyer", 156, 9, range=4)
    L.stairs(166, 8)
    L.rect(174, 5, 175, 12, "#")
    L.coins(178, 8, 6)
    L.e("goal", 188)
    # secrets
    L.set(9, 9, "H")
    L.set(163, 9, "H")
    L.set(20, 9, "C")
    spots = L.moves_pass(avoid=(31,))
    L.place_npc(0.55, "elder", ["Oh dear, my little sprouts got caged!", "Free them and they'll follow you\neverywhere you go.", "They even come along to the next level!"], avoid=(31,))
    L.place_mount(0.3, "lizard", sign="A friendly gecko! Land on it to ride.\nHold JUMP to flutter. GRAB gets off.", avoid=(31,))
    if "crawl" in spots:
        L.e("sign", spots["crawl"] - 2, text="Too low to walk under?\nCrouch and crawl through!")
    if "pound" in spots:
        L.e("sign", spots["pound"] - 2, text="DOWN in mid-air: GROUND POUND!\nSmash the bricks below.")
    L.bonus_room(31, room_coins, top=11)
    L.e("flyer", 5, 10, range=3, vertical=False, speed=1)  # added in the level editor
    L.save("w1_1")


def w1_2():
    L = Lvl("Burrow Caves", "cave", 180)
    L.rect(0, 0, 179, 2, "#")
    L.ground(0, 24)
    L.spawn(3)
    L.e("guide", 6, skin="purple", lines=["Careful down here...", "Bats swoop and frogs leap.",
                                          "The sprouts are locked up deep inside.\nFree them!"])
    L.coins(10, 10, 4)
    L.e("walker", 14)
    L.blocks(16, 9, "B?B")
    L.e("flyer", 20, 9, range=3)
    L.rect(22, 3, 24, 6, "#")
    L.liquid(25, 36)
    L.e("falling", 27, 12, w=2)
    L.e("falling", 31, 11, w=2)
    L.e("falling", 34, 12, w=2)
    L.coins(27, 10, 2)
    L.coins(31, 9, 2)
    L.e("medal", 31, 6, n=1)
    L.ground(37, 70)
    L.e("hopper", 42)
    L.e("spiky", 47)
    L.rect(50, 10, 51, 12, "%")
    L.e("checkpoint", 55)
    L.e("sign", 58, text="Spin next to the lever!")
    L.e("lever", 60, channel=2)
    L.gate_wall(64, 2, top=3)
    L.coins(65, 11, 3)
    L.e("captive", 68)
    L.e("sign", 70, text="Stand on the plate to start the raft.\nShort on friends? Stack up!")
    L.e("plate", 69, need=3, channel=3, latch=True)
    L.liquid(71, 88)
    L.e("mover", 71, 11, w=3, path="0,0 14,0", speed=110, channel=3)
    L.e("flyer", 80, 7, range=5)
    L.ground(89, 130)
    L.blocks(93, 9, "B?B")
    L.e("thrower", 96)
    L.rect(100, 10, 101, 12, "%")
    L.rect(102, 8, 103, 12, "%")
    L.rect(104, 6, 105, 12, "%")
    L.clear(104, 0, 106, 2)
    L.e("medal", 105, 1, n=2)
    L.e("spiky", 110)
    L.e("walker", 115)
    L.e("hopper", 120)
    L.spikes(123, 125)
    L.e("checkpoint", 127)
    L.liquid(131, 140)
    L.e("mover", 131, 12, w=2, path="0,0 0,-5", speed=90)
    L.ledge(134, 6, 3)
    L.e("medal", 135, 5, n=3)
    L.e("falling", 134, 12, w=2)
    L.e("falling", 137, 12, w=2)
    L.ground(141, 179)
    L.e("turtle", 146)
    L.e("flyer", 150, 8, range=3)
    L.ledge(156, 10, 4)
    L.e("captive", 157, 9)
    L.coins(162, 10, 4)
    L.e("goal", 172)
    # secrets
    L.set(11, 9, "H")
    L.set(95, 9, "C")
    L.moves_pass(avoid=(38,))
    L.place_npc(0.15, "mole", ["Dig it! Bricks set in the floor?\nGround pound them!", "There's always something\nunder a brick floor."], avoid=(38,))
    L.bonus_room(38, room_blocks)
    L.save("w1_2")


def w1_3():
    L = Lvl("Treetop Trail", "meadow", 190)
    L.ground(0, 14)
    L.spawn(3)
    L.e("guide", 6, skin="blue", lines=["The treetops! Watch your step...", "...it's a long way down.",
                                        "Falling platforms drop when you stand on them."])
    L.ground(18, 22, top=12)
    L.e("mover", 24, 11, w=3, path="0,0 5,0", speed=100)
    L.ground(34, 40, top=11)
    L.e("flyer", 37, 7, range=4)
    L.e("spring", 39, 10)
    L.ledge(42, 5, 4)
    L.coins(42, 4, 3)
    L.e("medal", 44, 4, n=1)
    L.ground(46, 52, top=12)
    L.e("walker", 49, 11)
    L.e("falling", 54, 11, w=2)
    L.e("falling", 57, 10, w=2)
    L.e("falling", 60, 11, w=2)
    L.ground(63, 84, top=12)
    L.e("checkpoint", 64, 11)
    L.slope_up(66, 12, 2)
    L.rect(68, 10, 71, 11, "#")
    L.slope_down(72, 10, 2)
    L.e("cannon", 70, 9)
    L.e("sign", 79, 11, text="The bridge is up.\nThe builder needs a crowd!")
    L.e("helper", 82, 11, need=6, radius=3, channel=4, ask="Six of you here\nand I'll lower the bridge!",
        thanks="Bridge is moving! Hop on!")
    L.e("mover", 85, 11, w=4, path="0,0 12,0", speed=120, channel=4)
    L.ground(101, 110, top=12)
    L.e("turtle", 105, 11)
    L.e("captive", 109, 11)
    L.e("mover", 111, 12, w=2, path="0,0 0,-6", speed=80)
    L.ground(114, 119, top=6)
    L.e("medal", 116, 2, n=2)
    L.e("flyer", 124, 5, range=3)
    L.e("flyer", 128, 8, range=3, vertical=True)
    L.e("falling", 121, 8, w=2)
    L.e("falling", 125, 10, w=2)
    L.e("falling", 129, 12, w=2)
    L.ground(133, 150, top=12)
    L.e("checkpoint", 134, 11)
    L.blocks(137, 8, "B?B")
    L.e("hopper", 140, 11)
    L.e("walker", 145, 11)
    L.e("cannon", 148, 11)
    L.e("mover", 152, 11, w=2, path="0,0 4,0", speed=90)
    L.ground(159, 163, top=10)
    L.e("spring", 161, 9)
    L.e("medal", 162, 1, n=3)
    L.ground(165, 189, top=12)
    L.e("walker", 170, 11)
    L.stairs(174, 4, base=12)
    L.rect(178, 8, 179, 11, "#")
    L.e("goal", 184, 11)
    # secrets
    L.set(19, 8, "H")
    L.set(139, 8, "C")
    L.crawl_mound(75, 4, 12)
    L.moves_pass(tall=True, avoid=(101,))
    L.place_npc(0.6, "owl", ["Hoo! Can't reach that ledge?", "Three running jumps in a row\ngo higher every time!", "Riding the gecko? Hold JUMP\nwhile falling to flutter."], avoid=(101,))
    L.place_mount(0.45, "lizard", avoid=(101,))
    L.bonus_room(101, room_tower)
    L.save("w1_3")


def w1_4():
    L = Lvl("Blob King's Glade", "meadow", 86)
    L.ground(0, 85)
    L.spawn(3)
    L.e("guide", 7, lines=["The Blob King stole the sprouts' garden!", "Stomp his crown...\nor throw a friend at him!",
                           "Don't stand where he lands!"], skin="green")
    L.e("walker", 14)
    L.e("walker", 18)
    L.blocks(15, 9, "?B?")
    L.coins(20, 10, 4)
    L.ledge(21, 6, 2)
    L.e("medal", 22, 5, n=1)
    L.e("checkpoint", 26)
    L.rect(32, 2, 32, 8, "#")
    L.rect(57, 2, 57, 8, "#")
    L.e("arena", 32, w=26, h=11, channel=9)
    L.e("gate", 32, channel=9, h=4, invert=True)
    L.e("gate", 57, channel=9, h=4, invert=True)
    L.ledge(36, 9, 3)
    L.ledge(51, 9, 3)
    L.ledge(43, 5, 3)
    L.e("medal", 44, 4, n=2)
    L.e("boss_blob", 46, channel=9, hp=5)
    L.e("guide", 64, skin="green", lines=["You did it!", "The meadow sprouts are safe...\nfor now. On to Frost Peaks!"])
    L.coins(68, 10, 5)
    L.e("spring", 70)
    L.e("medal", 71, 2, n=3)
    L.e("goal", 76)
    # secrets
    L.set(29, 9, "H")
    L.bonus_room(10, room_coins)
    L.save("w1_4")


# ============================================================================
# World 2 - Frost Peaks
# ============================================================================

def w2_1():
    L = Lvl("Snowdrift Slopes", "snow", 210)
    L.ground(0, 44)
    L.spawn(3)
    L.e("guide", 6, skin="blue", lines=["Brr! Welcome to Frost Peaks.", "Ice is slippery -\ndon't slide off the edge!",
                                        "Snowmen throw snowballs.\nStomp them!"])
    L.e("walker", 15)
    L.slope_up(21, G, 3)
    L.rect(24, 10, 30, 12, "#")
    L.slope_down(31, 10, 3)
    L.e("thrower", 28, 9)
    L.rect(36, G, 44, G, "%")
    L.ground(50, 110)
    L.e("hopper", 55)
    L.blocks(57, 9, "B?B?")
    L.e("spiky", 60)
    L.e("checkpoint", 64)
    L.e("sign", 66, text="The sprout's locked in the hut.\nWeigh down the plate!")
    L.e("plate", 69, need=2, channel=5)
    L.rect(73, 9, 78, 9, "#")
    L.rect(78, 10, 78, 12, "#")
    L.e("gate", 73, channel=5, h=3)
    L.e("captive", 76)
    L.slope_up(86, G, 4)
    L.rect(90, 9, 96, 12, "#")
    L.rect(90, 9, 96, 9, "%")
    L.slope_down(97, 9, 4)
    L.e("thrower", 93, 8)
    L.e("medal", 93, 4, n=1)
    L.e("flyer", 104, 8, range=4)
    L.pit(111, 115)
    L.ledge(112, 10, 3)
    L.ground(116, 160)
    L.e("checkpoint", 118)
    L.e("spring", 124)
    L.ledge(126, 4, 5)
    L.coins(126, 3, 3)
    L.e("medal", 129, 3, n=2)
    L.e("walker", 130)
    L.e("walker", 134, dir=1)
    L.e("spiky", 140)
    L.rect(144, 9, 147, 12, "#")
    L.rect(144, 9, 147, 9, "%")
    L.slope_down(148, 9, 4)
    L.e("turtle", 155)
    L.pit(161, 167)
    L.e("falling", 162, 12, w=2)
    L.e("falling", 165, 11, w=2)
    L.ground(168, 209)
    L.e("hopper", 172)
    L.e("helper", 178, need=4, radius=3, channel=6, ask="Help me shove this ice block!\nFour of you!",
        thanks="It moved! Thank you!")
    L.gate_wall(182, 6)
    L.ledge(188, 8, 2)
    L.e("medal", 189, 7, n=3)
    L.stairs(194, 5)
    L.rect(199, 8, 200, 12, "#")
    L.e("goal", 204)
    # secrets
    L.set(37, 9, "H")
    L.set(108, 9, "H")
    L.set(59, 9, "C")
    L.crawl_mound(157, 4, G, h=5, reward="1up")
    L.moves_pass(avoid=(81,))
    L.place_npc(0.6, "owl", ["Brr! Ice is slippery...", "...unless you ride a yak.\nThose hooves never slip!"], avoid=(81,))
    L.place_mount(0.3, "yak", sign="A snow yak! Land on it to ride.\nRUN to ram enemies and bricks.", avoid=(81,))
    L.bonus_room(81, room_tower)
    L.save("w2_1")


def w2_2():
    L = Lvl("Crystal Depths", "cave", 190)
    L.rect(0, 0, 189, 2, "#")
    L.ground(0, 40)
    L.spawn(3)
    L.e("guide", 6, skin="purple", lines=["These caves glitter... and bite.", "Plants hide in pipes.\nWait for them to sink!",
                                          "Kick a shell to clear the way."])
    L.e("turtle", 12)
    L.pipe(20, 10)
    L.e("plant", 20, 9)
    L.blocks(24, 9, "B?BB")
    L.e("walker", 26)
    L.e("walker", 28)
    L.pipe(32, 9)
    L.e("plant", 32, 8, fire=True)
    L.liquid(41, 52)
    L.e("mover", 42, 11, w=3, path="0,0 7,0", speed=100)
    L.e("flyer", 46, 7, range=4)
    L.ground(53, 90)
    L.e("checkpoint", 55)
    L.e("cannon", 62)
    L.e("hopper", 66)
    L.rect(70, 9, 72, 12, "%")
    L.ledge(74, 7, 3)
    L.e("medal", 75, 6, n=1)
    L.e("spiky", 78)
    L.e("lever", 80, channel=7)
    L.gate_wall(84, 7, top=3)
    L.e("captive", 88)
    L.liquid(91, 104)
    for x, y in ((92, 12), (95, 11), (98, 12), (101, 11)):
        L.e("falling", x, y, w=2)
    L.ground(105, 150)
    L.pipe(108, 11)
    L.e("plant", 108, 10)
    L.e("turtle", 112)
    L.pipe(116, 10)
    L.e("plant", 116, 9, fire=True)
    L.e("thrower", 122)
    L.e("checkpoint", 125)
    L.e("sign", 128, text="Weigh down the plate\nto open the cage!")
    L.e("plate", 130, need=4, channel=8, latch=True)
    L.e("captive", 134, channel=8)
    L.rect(138, 8, 139, 12, "%")
    L.clear(140, 0, 142, 2)
    L.e("medal", 141, 2, n=2)
    L.e("flyer", 146, 8, range=3)
    L.liquid(151, 160)
    L.e("mover", 151, 12, w=2, path="0,0 0,-5", speed=90)
    L.ledge(154, 7, 4)
    L.e("medal", 156, 6, n=3)
    L.e("falling", 154, 12, w=2)
    L.e("falling", 157, 12, w=2)
    L.ground(161, 189)
    L.e("walker", 166)
    L.e("spiky", 170)
    L.coins(174, 10, 4)
    L.e("goal", 182)
    # secrets
    L.set(16, 9, "H")
    L.set(26, 9, "C")
    L.moves_pass(tall=True, avoid=(36,))
    L.place_npc(0.15, "mole", ["Low tunnels hide treasure.", "Crouch and crawl in, or roll\nright through at full speed!"], avoid=(36,))
    L.place_mount(0.45, "yak", avoid=(36,))
    L.bonus_room(36, room_blocks)
    L.save("w2_2")


def w2_3():
    L = Lvl("Ice Fortress", "castle", 200)
    L.rect(0, 0, 199, 1, "#")
    L.ground(0, 16)
    L.spawn(3)
    L.e("guide", 6, skin="blue", lines=["The Frost Golem's fortress!", "Fire bars spin - time your runs.",
                                        "Stone faces drop when you\nwalk under them!"])
    L.e("walker", 12)
    L.liquid(17, 22, top=14)
    L.rect(19, 12, 20, 17, "#")
    L.ground(23, 64)
    L.e("firebar", 28, length=4, speed=90)
    L.e("crusher", 35, 7)
    L.e("crusher", 40, 7)
    L.e("spiky", 45)
    L.blocks(47, 9, "B?B")
    L.e("cannon", 54)
    L.e("checkpoint", 57)
    L.ledge(58, 9, 3)
    L.e("lever", 59, 8, channel=10)
    L.e("sign", 61, text="The lever is up on the ledge.")
    L.gate_wall(64, 10)
    L.ground(65, 100)
    L.e("thrower", 70)
    L.spikes(74, 77)
    L.e("firebar", 80, 9, length=5, speed=-70)
    L.e("walker", 85)
    L.e("walker", 88, dir=1)
    L.blocks(92, 9, "?")
    L.liquid(101, 118, top=14)
    for x, y in ((102, 12), (106, 11), (110, 12), (114, 11)):
        L.e("falling", x, y, w=2)
    L.e("flyer", 108, 7, range=5)
    L.ground(119, 160)
    L.e("checkpoint", 121)
    L.e("plate", 126, need=3, channel=11)
    L.e("captive", 130, channel=11)
    L.ledge(133, 7, 2)
    L.e("medal", 134, 6, n=1)
    L.rect(136, 2, 151, 6, "#")
    L.e("crusher", 139, 8)
    L.e("crusher", 144, 8)
    L.e("crusher", 149, 8)
    L.e("medal", 144, n=2)
    L.e("turtle", 154)
    L.liquid(161, 170, top=14)
    L.e("mover", 162, 11, w=3, path="0,0 5,0", speed=110)
    L.ground(171, 199)
    L.e("cannon", 176)
    L.e("spiky", 180)
    L.clear(186, 0, 188, 1)
    L.ledge(186, 6, 3)
    L.e("medal", 187, 1, n=3)
    L.e("goal", 194)
    # secrets
    L.set(24, 9, "H")
    L.set(158, 9, "H")
    L.set(49, 9, "C")
    L.moves_pass(tall=True, avoid=(95,))
    L.place_npc(0.25, "elder", ["Out of lives? You'll sit out the level...", "...but your friends can still finish it.\nCheer them on!"], avoid=(95,))
    L.bonus_room(95, room_coins)
    L.save("w2_3")


def w2_4():
    L = Lvl("Frost Golem's Hall", "castle", 90)
    L.rect(0, 0, 89, 1, "#")
    L.ground(0, 89)
    L.spawn(3)
    L.e("guide", 6, skin="blue", lines=["The Frost Golem awaits.", "When he slams into a wall he's dazed.\nThat's your chance - stomp him!",
                                        "Watch out for falling icicles!"])
    L.e("firebar", 12, 10, length=3, speed=100)
    L.e("walker", 16)
    L.blocks(18, 9, "?")
    L.ledge(21, 7, 2)
    L.e("medal", 22, 6, n=1)
    L.e("checkpoint", 26)
    L.rect(32, 2, 32, 8, "#")
    L.rect(59, 2, 59, 8, "#")
    L.e("arena", 32, w=28, h=11, channel=9)
    L.e("gate", 32, channel=9, h=4, invert=True)
    L.e("gate", 59, channel=9, h=4, invert=True)
    L.ledge(37, 8, 3)
    L.ledge(52, 8, 3)
    L.ledge(44, 4, 3)
    L.e("medal", 45, 3, n=2)
    L.e("boss_golem", 50, channel=9, hp=5)
    L.e("guide", 66, skin="blue", lines=["You beat the Frost Golem!", "Frost Peaks is free!\nThanks for playing.",
                                         "Now try building your own levels\nin the Level Editor!"])
    L.coins(70, 10, 5)
    L.clear(73, 0, 75, 1)
    L.ledge(72, 7, 4)
    L.e("medal", 74, 2, n=3)
    L.e("goal", 80)
    # secrets
    L.set(29, 9, "H")
    L.bonus_room(9, room_coins)
    L.save("w2_4")


# ============================================================================
# World 3 - Spooky Hollow
# ============================================================================

def w3_1():
    L = Lvl("Graveyard Gate", "haunt", 210)
    L.ground(0, 30)
    L.spawn(3)
    L.e("guide", 6, skin="purple", lines=["Welcome to Spooky Hollow...", "Ghosts only move while you look away.\nKeep your eyes on them!",
                                          "Skeletons get back up.\nThrow a friend at them to break them for good."])
    L.blocks(17, 9, "B?BC")
    L.e("walker", 14)
    L.e("ghost", 24, 8)
    L.liquid(31, 36)
    L.ledge(32, 10, 2)
    L.ground(37, 70)
    L.slope_up(40, G, 2)
    L.rect(42, 11, 50, 12, "#")
    L.slope_down(51, 11, 2)
    L.e("skeleton", 46, 10)
    L.e("skeleton", 58)
    L.spikes(54, 55)
    L.e("checkpoint", 61)
    L.e("ghost", 66, 7)
    L.e("ghost", 70, 9)
    L.ground(71, 110)
    L.stairs(76, 3)
    L.rect(79, 10, 84, 12, "#")
    L.ledge(81, 6, 3)
    L.e("medal", 82, 5, n=1)
    L.e("skeleton", 88)
    L.e("thrower", 96)
    L.coins(99, 10, 5)
    L.liquid(111, 124)
    for x, y in ((112, 11), (116, 10), (120, 11)):
        L.e("falling", x, y, w=2)
    L.e("flyer", 118, 7, range=4)
    L.ground(125, 170)
    L.e("checkpoint", 127)
    L.e("captive", 133)
    L.e("skeleton", 140)
    L.e("skeleton", 147, dir=1)
    L.e("ghost", 150, 6)
    L.rect(154, 9, 157, 12, "#")
    L.ledge(158, 6, 3)
    L.e("medal", 159, 5, n=2)
    L.e("walker", 164)
    L.liquid(171, 180)
    L.e("mover", 172, 11, w=3, path="0,0 5,0", speed=120)
    L.ground(181, 209)
    L.stairs(184, 4)
    L.ledge(189, 6, 3)
    L.e("medal", 190, 5, n=3)
    L.e("ghost", 196, 7)
    L.e("goal", 204)
    # secrets
    L.set(10, 9, "H")
    L.set(92, 9, "H")
    L.moves_pass(avoid=(101,))
    L.place_npc(0.5, "wisp", ["Boo! Ha, got you.\nDon't worry, I'm a nice ghost.", "The others are shy:\nlook right at them and they freeze!"], avoid=(101,))
    L.place_mount(0.3, "bat", sign="A giant bat! Land on it to ride.\nJUMP in the air to flap, hold to glide.", avoid=(101,))
    L.bonus_room(101, room_coins)
    L.save("w3_1")


def w3_2():
    L = Lvl("Creaky Manor", "manor", 200)
    L.rect(0, 0, 199, 1, "#")
    L.ground(0, 40)
    L.spawn(3)
    L.e("guide", 6, skin="purple", lines=["The Phantom King's manor.", "Something moves in every portrait...",
                                          "Plates need weight. Stack up!"])
    L.e("skeleton", 14)
    L.blocks(18, 9, "B?B")
    L.e("ghost", 24, 7)
    L.e("firebar", 30, 9, length=3, speed=80)
    L.e("skeleton", 36, dir=1)
    L.liquid(41, 48)
    L.e("mover", 42, 11, w=2, path="0,0 0,-3 4,-3 4,0", speed=90)
    L.ground(49, 90)
    L.e("checkpoint", 51)
    L.e("plate", 56, need=2, channel=12, latch=True)  # held-only would shut the last ones out
    L.gate_wall(62, 12)
    L.e("crusher", 66, 7)
    L.e("crusher", 71, 7)
    L.e("skeleton", 76)
    L.ledge(78, 8, 3)
    L.e("medal", 79, 7, n=1)
    L.e("ghost", 84, 6)
    L.spikes(86, 87)
    L.liquid(91, 104)
    for x, y in ((92, 11), (96, 10), (100, 11)):
        L.e("falling", x, y, w=2)
    L.ground(105, 150)
    L.e("checkpoint", 107)
    L.e("helper", 112, need=3, radius=3, channel=13, ask="Three of you, over here!\nThe gate's stuck!", thanks="Off you go!")
    L.gate_wall(118, 13)
    L.e("captive", 121, channel=13)
    L.e("skeleton", 126)
    L.e("skeleton", 131, dir=1)
    L.e("thrower", 136)
    L.rect(140, 9, 145, 12, "#")
    L.ledge(141, 5, 3)
    L.e("medal", 142, 4, n=2)
    L.e("ghost", 147, 6)
    L.liquid(151, 160)
    L.e("mover", 152, 10, w=3, path="0,0 5,0", speed=110)
    L.ground(161, 199)
    L.e("firebar", 166, 10, length=4, speed=-90)
    L.e("skeleton", 172)
    L.clear(180, 0, 182, 1)
    L.ledge(180, 6, 3)
    L.e("medal", 181, 1, n=3)
    L.e("goal", 194)
    # secrets
    L.set(26, 9, "H")
    L.set(128, 9, "H")
    L.set(19, 9, "C")
    L.pound_stash(18)
    L.moves_pass(tall=True, avoid=(33,))
    L.place_npc(0.6, "wisp", ["Knocked out? You float back in a bubble.", "Bump into a friend's bubble\nto pop them free!"], avoid=(33,))
    L.bonus_room(33, room_blocks)
    L.save("w3_2")


def w3_3():
    L = Lvl("Wailing Swamp", "haunt", 220)
    L.ground(0, 22)
    L.spawn(3)
    L.e("guide", 6, skin="purple", lines=["The swamp water is poison.", "Ghosts hang over it, waiting...",
                                          "Don't look back!"])
    L.e("walker", 15)
    L.blocks(17, 9, "?C")
    L.liquid(23, 44, top=13)
    for x, y in ((24, 11), (29, 10), (34, 11), (39, 10)):
        L.e("falling", x, y, w=2)
    L.e("ghost", 33, 6)
    L.ground(45, 70)
    L.e("checkpoint", 47)
    L.e("hopper", 53)
    L.e("skeleton", 60)
    L.ledge(63, 8, 3)
    L.e("medal", 64, 7, n=1)
    L.liquid(71, 96, top=13)
    L.e("mover", 72, 11, w=3, path="0,0 8,0", speed=130)
    L.rect(84, 10, 86, 17, "#")
    L.e("skeleton", 85, 9)
    L.e("mover", 87, 11, w=3, path="0,0 6,0", speed=130)
    L.e("ghost", 80, 6)
    L.e("ghost", 92, 7)
    L.ground(97, 140)
    L.e("checkpoint", 99)
    L.e("cannon", 106)
    L.e("hopper", 112)
    L.e("flyer", 118, 7, range=6)
    L.e("captive", 124)
    L.stairs(128, 4)
    L.rect(132, 9, 135, 12, "#")
    L.ledge(133, 5, 2)
    L.e("medal", 133, 4, n=2)
    L.e("spiky", 138)
    L.liquid(141, 170, top=13)
    for x, y in ((142, 11), (147, 10), (152, 11)):
        L.e("falling", x, y, w=2)
    L.rect(156, 10, 158, 17, "#")
    L.e("ghost", 157, 6)
    for x, y in ((160, 11), (165, 10)):
        L.e("falling", x, y, w=2)
    L.e("flyer", 163, 6, range=4, vertical=True)
    L.ground(171, 219)
    L.e("skeleton", 178)
    L.e("skeleton", 184, dir=1)
    L.stairs(190, 4)
    L.ledge(195, 6, 3)
    L.e("medal", 196, 5, n=3)
    L.e("ghost", 202, 8)
    L.e("goal", 212)
    # secrets
    L.set(9, 9, "H")
    L.set(113, 9, "H")
    L.moves_pass(tall=True, avoid=(117,))
    L.place_npc(0.3, "elder", ["Every 100 coins is an extra life\nfor the whole team!", "And the 8th stomp in a row\nwithout landing... try it!"], avoid=(117,))
    L.place_mount(0.45, "bat", avoid=(117,))
    L.bonus_room(117, room_tower)
    L.save("w3_3")


def w3_4():
    L = Lvl("Phantom King's Ballroom", "manor", 92)
    L.rect(0, 0, 91, 1, "#")
    L.ground(0, 91)
    L.spawn(3)
    L.e("guide", 6, skin="purple", lines=["The Phantom King holds court here.", "You can't touch him while he floats.\nWait for him to swoop and crash!",
                                          "Then stomp him - or throw a friend!"])
    L.e("skeleton", 13)
    L.blocks(17, 9, "?")
    L.ledge(21, 7, 2)
    L.e("medal", 22, 6, n=1)
    L.e("checkpoint", 26)
    L.rect(32, 2, 32, 8, "#")
    L.rect(61, 2, 61, 8, "#")
    L.e("arena", 32, w=30, h=11, channel=9)
    L.e("gate", 32, channel=9, h=4, invert=True)
    L.e("gate", 61, channel=9, h=4, invert=True)
    L.ledge(37, 8, 3)
    L.ledge(54, 8, 3)
    L.ledge(45, 5, 4)
    L.e("medal", 47, 4, n=2)
    L.e("boss_phantom", 47, 6, channel=9, hp=5)
    L.e("guide", 66, skin="purple", lines=["The Phantom King is gone!", "Spooky Hollow is free.\nThanks for playing!",
                                           "Build your own worlds\nin the Level Editor!"])
    L.coins(70, 10, 5)
    L.clear(74, 0, 76, 1)
    L.ledge(73, 7, 4)
    L.e("medal", 75, 2, n=3)
    L.e("goal", 82)
    # secrets
    L.set(29, 9, "H")
    L.bonus_room(10, room_coins)
    L.save("w3_4")


# ============================================================================
# Minigames (map "minigame" nodes): levels/minigames/<game>.json
# ============================================================================

def arena(L):
    """Walls on both ends of a minigame arena."""
    L.rect(0, 0, 1, H - 1, "#")
    L.rect(L.w - 2, 0, L.w - 1, H - 1, "#")


def coin_rush():
    L = Lvl("Coin Rush", "meadow", 40)
    L.minigame = {"mode": "coin_rush", "time": 60}
    L.ground(2, 37)
    arena(L)
    L.liquid(18, 21)
    L.ledge(16, 10, 8)                       # bridge over the pond
    L.spawn(19, 9)
    L.ledge(5, 10, 5)
    L.ledge(30, 10, 5)
    L.ledge(11, 7, 4)
    L.ledge(25, 7, 4)
    L.ledge(17, 4, 6)
    L.blocks(7, 6, "?")
    L.blocks(32, 6, "?")
    L.coins(3, 12, 6)
    L.coins(31, 12, 6)
    L.coins(9, 12, 6)
    L.coins(23, 12, 6)
    L.coins(5, 9, 5)
    L.coins(30, 9, 5)
    L.coins(11, 6, 4)
    L.coins(25, 6, 4)
    L.coins(17, 3, 6)
    L.e("spring", 3)
    L.e("spring", 36)
    L.save("minigames/coin_rush")


def king_of_the_hill():
    L = Lvl("King of the Hill", "snow", 40)
    L.minigame = {"mode": "king", "time": 75}
    L.ground(2, 37)
    L.rect(11, G, 28, G, "%")                # slippery ice in the middle
    arena(L)
    L.rect(4, 9, 9, G - 1, "#")              # left plateau
    L.e("hill", 4, 8, w=6, h=3)
    L.rect(30, 9, 35, G - 1, "#")            # right plateau
    L.e("hill", 30, 8, w=6, h=3)
    L.rect(18, 6, 21, G - 1, "#")            # the tower
    L.e("hill", 18, 5, w=4, h=3)
    L.ledge(11, 9, 4)
    L.ledge(25, 9, 4)
    L.ledge(17, 2, 6)                        # sky perch
    L.e("hill", 17, 1, w=6, h=2)
    L.e("spring", 14)
    L.e("spring", 25)
    L.spawn(13)
    L.save("minigames/king_of_the_hill")


def survival():
    L = Lvl("Last One Standing", "haunt", 36)
    L.minigame = {"mode": "survival", "time": 90}
    L.ground(2, 33)
    arena(L)
    L.liquid(9, 10)
    L.liquid(25, 26)
    for x in (5, 16, 29):                    # a few roofs to hide under (not enough for everyone)
        L.rect(x, 9, x + 2, 9, "#")
    L.ledge(12, 6, 3)
    L.ledge(21, 6, 3)
    L.spawn(17)
    L.save("minigames/survival")


MINIGAMES = {"coin_rush": coin_rush, "king_of_the_hill": king_of_the_hill, "survival": survival}

LEVELS = {"w1_1": w1_1, "w1_2": w1_2, "w1_3": w1_3, "w1_4": w1_4,
          "w2_1": w2_1, "w2_2": w2_2, "w2_3": w2_3, "w2_4": w2_4,
          "w3_1": w3_1, "w3_2": w3_2, "w3_3": w3_3, "w3_4": w3_4}

if __name__ == "__main__":
    for key in (sys.argv[1:] or list(LEVELS) + list(MINIGAMES)):
        (LEVELS.get(key) or MINIGAMES[key])()
