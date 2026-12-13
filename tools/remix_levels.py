"""One pass that adds the editor's newer pieces to the 12 campaign levels.

Run once: python tools/remix_levels.py   (--dry: check every placement, write nothing)
It edits levels/w1_1.json ... w3_4.json in place, adding the newer terrain
(ice, bounce, conveyor, crumble, ladder), things (saw, bumper, fan, timer
switch, 1-up heart, scenery) and the ten newer enemies, each where it suits the
level. It keeps everything already in a level (including edits made in the
in-game editor) and refuses to put anything on top of what's there, next to an
existing thing, or inside a boss arena or bonus room. Levels it has already
remixed are skipped, so running it again changes nothing.

(The world 4 levels you made yourself and the minigames are left alone.)
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
STAND = "#%pB?C/\\=-IN<>X"
SOLID = "#%p^B?CIN<>X"
MARK = "remixed"   # a level's first entity carries {"remixed": 1} once done
FLYING = {"diver", "dropper", "jelly", "spider", "mimic", "saw", "bumper", "scenery", "heart"}


class Lvl:
    def __init__(self, name):
        self.path = os.path.join(ROOT, "levels", name + ".json")
        self.name = name
        self.text = open(self.path, encoding="utf-8").read()
        self.d = json.loads(self.text)
        self.rows = [list(r) for r in self.d["tiles"]]
        self.h = len(self.rows)
        self.w = max(len(r) for r in self.rows)
        for r in self.rows:
            r.extend("." * (self.w - len(r)))
        self.ents = self.d["entities"]
        self.added = []
        self.blocked = []   # rects nothing new may go in: [x0, y0, x1, y1] inclusive
        for e in self.ents:
            if e["type"] in ("room", "arena"):
                w, h = int(e.get("w", 24)), int(e.get("h", 12))
                x, y = int(e["x"]), int(e["y"])
                self.blocked.append((x, y - h + 1, x + w - 1, y))

    def done_before(self):
        return any(e.get(MARK) for e in self.ents)

    def ch(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.rows[y][x]
        return "#" if y >= self.h else "."

    def fail(self, what):
        raise SystemExit("%s: %s" % (self.name, what))

    def ground(self, x):
        """The lowest empty cell at column x with something standable under it."""
        for y in range(self.h - 2, -1, -1):
            if self.ch(x, y) in ".o" and self.ch(x, y + 1) in STAND:
                return y
        self.fail("no ground at column %d" % x)

    def _check_free(self, x, y, near=1, what="thing"):
        if self.ch(x, y) not in ".":
            self.fail("%s at %d,%d: the cell holds %r" % (what, x, y, self.ch(x, y)))
        for bx0, by0, bx1, by1 in self.blocked:
            if bx0 <= x <= bx1 and by0 <= y <= by1:
                self.fail("%s at %d,%d is inside an arena or bonus room" % (what, x, y))
        for e in self.ents:
            if max(abs(int(e["x"]) - x), abs(int(e["y"]) - y)) <= near and e["type"] not in ("room", "arena"):
                self.fail("%s at %d,%d is next to the %s at %d,%d" % (what, x, y, e["type"], int(e["x"]), int(e["y"])))

    def put(self, type_, x, y=None, near=1, **props):
        """Add a thing. Without y it stands on the ground at column x."""
        if y is None:
            y = self.ground(x)
        self._check_free(x, y, near, type_)
        if type_ not in FLYING and self.ch(x, y + 1) not in STAND and type_ not in ("fan",):
            self.fail("%s at %d,%d has nothing to stand on" % (type_, x, y))
        e = {"type": type_, "x": x, "y": y}
        e.update(props)
        self.ents.append(e)
        self.added.append("%s@%d,%d" % (type_, x, y))
        return e

    def tiles(self, x, y, pattern, over="."):
        """Stamp rows of tiles with their top-left at x, y. ' ' leaves a cell as is.
        Only cells holding one of `over` may change."""
        for dy, row in enumerate(pattern):
            for dx, c in enumerate(row):
                if c == " ":
                    continue
                cx, cy = x + dx, y + dy
                if self.ch(cx, cy) not in over:
                    self.fail("tile %r at %d,%d would cover %r" % (c, cx, cy, self.ch(cx, cy)))
                if c in SOLID:
                    for e in self.ents:
                        if int(e["x"]) == cx and int(e["y"]) == cy and e["type"] not in ("room", "arena"):
                            self.fail("tile %r at %d,%d would bury the %s" % (c, cx, cy, e["type"]))
                self.rows[cy][cx] = c
        self.added.append("tiles@%d,%d" % (x, y))

    def floor_to(self, x0, x1, c):
        """Turn the floor surface under columns x0..x1 into tile c (ice, bounce, conveyor...)."""
        for x in range(x0, x1 + 1):
            y = self.ground(x) + 1
            if self.ch(x, y) not in "#%":
                self.fail("floor at %d,%d is %r, not ground" % (x, y, self.ch(x, y)))
            self.rows[y][x] = c
        self.added.append("floor %s@%d-%d" % (c, x0, x1))

    def save(self):
        if self.ents:
            self.ents[0][MARK] = 1
        compact = '{"type":"' in self.text
        sep = (",", ":") if compact else (", ", ": ")
        head = self.text[: self.text.index('  "tiles": [')]
        out = head + '  "tiles": [\n'
        rows = ["".join(r) for r in self.rows]
        out += ",\n".join("    " + json.dumps(r) for r in rows) + "\n  ],\n"
        out += '  "entities": [\n'
        out += ",\n".join("    " + json.dumps(e, separators=sep, ensure_ascii=False) for e in self.ents) + "\n"
        out += "  ]\n}\n"
        open(self.path, "w", encoding="utf-8", newline="\n").write(out)
        print("%s: %d additions: %s" % (self.name, len(self.added), ", ".join(self.added)))


# ============================================================================
# World 1
# ============================================================================

def w1_1(L):
    """Meadow March: a gentle first taste. A crumbling bridge, a bounce-block
    coin arc, a splitter, a mole, a diver on the gate wall, a boar before the
    goal and a heart on top of the last hill."""
    L.tiles(77, 13, ["XXXXX"])                     # the pit after the pipes now crumbles under you
    L.floor_to(54, 55, "N")
    L.tiles(53, 6, [".oo.", "o..o"])
    L.put("splitter", 75, dir=-1)
    L.put("mole", 131)
    L.put("diver", 97, 1)
    L.put("charger", 182, dir=-1)
    L.put("heart", 164)
    for x, pic in ((10, 1), (60, 3), (178, 2)):
        L.put("scenery", x, pic=pic)


def w1_2(L):
    """Burrow Caves: spiders under the ceiling, a mole, a mimic beside the ?
    blocks, a ladder up to a crumbling coin shelf, a bomber and a puffer."""
    for x in (44, 117, 148):
        L.put("spider", x, 3)
    L.put("mole", 118)
    L.put("mimic", 97, 9)
    L.tiles(40, 5, [".oooo", "|XXXX", "|", "|", "|", "|", "|", "|"])
    L.put("bomber", 52, dir=-1)
    L.put("puffer", 154, dir=-1)
    L.put("splitter", 163, dir=-1)
    L.put("heart", 106, 2, near=0)


def w1_3(L):
    """Treetop Trail: sky things. A fan lifting you to a coin ledge, a crumble
    bridge with a bumper above, bounce blocks at the start, divers, a cloud
    rider dropping spikies, and jellies to bounce on over a gap."""
    L.floor_to(12, 13, "N")
    L.tiles(11, 5, ["o..o", ".oo."])
    L.tiles(47, 5, ["====", "    "])
    L.tiles(47, 4, ["oooo"])
    L.put("fan", 51, near=0, w=2, h=7, channel=0)
    L.tiles(41, 12, ["XXXXX"])
    L.put("bumper", 43, 8)
    L.put("diver", 90, 6)
    L.put("diver", 140, 5)
    L.put("dropper", 100, 3)
    L.put("jelly", 58, 8, range=2)


def w1_4(L):
    """Blob King's Glade: a puffer on the way in, a heart before the arena, and
    bounce blocks with coins on the way out."""
    L.put("puffer", 22, dir=-1)
    L.put("heart", 29)
    L.floor_to(67, 68, "N")
    L.tiles(66, 6, ["o..o", ".oo."])


# ============================================================================
# World 2
# ============================================================================

def w2_1(L):
    """Snowdrift Slopes: ice blocks, a boar charging out of the crawl space, a
    snow slime, a mole, a ladder up the big wall, an owl over the helper and a
    heart on the last block."""
    L.tiles(140, 8, ["IIII"])
    L.tiles(140, 7, ["oooo"])
    L.put("charger", 113, dir=-1)
    L.put("splitter", 52, dir=-1)
    L.put("mole", 150)
    L.tiles(155, 7, ["|", "|", "|", "|", "|", "|"])
    L.put("diver", 182, 1)
    L.put("heart", 200)
    L.put("puffer", 22, dir=-1)


def w2_2(L):
    """Crystal Depths: spiders, a mole, a mimic by the ? blocks, mining
    conveyors, a bomber by a brick wall, and a heart on the crystal pillar."""
    for x in (48, 110, 170):
        L.put("spider", x, 3)
    L.put("mole", 136)
    L.put("mimic", 29, 9)
    L.floor_to(14, 18, ">")
    L.put("charger", 164, dir=-1)
    L.floor_to(168, 173, "<")
    L.tiles(179, 9, ["BB", "BB", "BB", "BB"])
    L.put("bomber", 172, dir=-1)
    L.put("heart", 71)


def w2_3(L):
    """Ice Fortress: conveyors under the crushers, saws, a crumbling step over
    the lava, a timer switch that runs a fan up to a heart, and bombers."""
    L.floor_to(33, 42, ">")
    L.put("saw", 78, 9, near=0, path="0,0 -6,0", speed=140)
    L.put("saw", 100, 7, path="0,0 0,4", speed=110)
    L.tiles(117, 12, ["XX"])
    L.put("pswitch", 173, channel=14, time=8)
    L.put("fan", 183, w=2, h=8, channel=14)
    L.tiles(182, 5, ["===="])
    L.put("heart", 184, 4)
    L.put("bomber", 146, dir=-1)
    L.put("bomber", 178, dir=-1)


def w2_4(L):
    """Frost Golem's Hall: ice steps on the way in, a heart before the arena,
    bumpers on the way out."""
    L.tiles(20, 9, ["II"])
    L.put("heart", 29)
    L.put("bumper", 70, 9)
    L.put("bumper", 75, 9)


# ============================================================================
# World 3
# ============================================================================

def w3_1(L):
    """Graveyard Gate: a mimic among the ? blocks, a bomber, a cloud rider over
    the graves, a diver on the pillar, a boar before the goal and a heart."""
    L.put("mimic", 22, 9)
    L.put("bomber", 28, dir=1)
    L.put("dropper", 140, 3)
    L.put("diver", 157, 8)
    L.put("charger", 199, dir=-1)
    L.put("heart", 188)


def w3_2(L):
    """Creaky Manor: spiders under the ceiling, a mimic, conveyors in the long
    hall, a saw, and a timer switch racing you to the last gate."""
    for x in (100, 140):
        L.put("spider", x, 2)
    L.put("mimic", 22, 9)
    L.floor_to(124, 131, "<")
    L.put("saw", 160, 9, path="0,0 4,0", speed=120)
    L.put("pswitch", 176, channel=20, time=6)
    L.put("gate", 188, channel=20, h=10, invert=False)
    L.put("bomber", 90, dir=-1)


def w3_3(L):
    """Wailing Swamp: jellies to bounce off over the poison water, puffers on
    the banks, a cloud rider, a diver, bounce blocks and a heart."""
    L.put("jelly", 27, 12, range=1)
    L.put("jelly", 37, 12, range=1)
    L.put("jelly", 150, 12, range=2)
    L.put("puffer", 109, dir=-1)
    L.put("puffer", 131, dir=-1)
    L.put("dropper", 120, 3)
    L.put("diver", 190, 7)
    L.floor_to(198, 199, "N")
    L.tiles(198, 4, ["oo"])
    L.put("heart", 173)


def w3_4(L):
    """Phantom King's Ballroom: a mimic by the ? block and a heart before the arena."""
    L.put("mimic", 19, 9)
    L.put("heart", 29)
    L.put("scenery", 70, pic=4)


RECIPES = [w1_1, w1_2, w1_3, w1_4, w2_1, w2_2, w2_3, w2_4, w3_1, w3_2, w3_3, w3_4]


def main():
    dry = "--dry" in sys.argv
    only = [a for a in sys.argv[1:] if not a.startswith("--")]
    for fn in RECIPES:
        if only and fn.__name__ not in only:
            continue
        L = Lvl(fn.__name__)
        if L.done_before():
            print("%s: already remixed, skipped" % fn.__name__)
            continue
        fn(L)
        if dry:
            print("%s: ok (%d additions)" % (fn.__name__, len(L.added)))
        else:
            L.save()


if __name__ == "__main__":
    main()
