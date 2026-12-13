"""The newer minigame arenas: levels/minigames/lava.json (The Floor Is Lava) and
levels/minigames/dodgeball.json. First versions only: edit them in the Level
Editor afterwards (re-running this overwrites those two files).

    python tools/build_minigames2.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_levels import Lvl, G, arena  # noqa: E402


def lava():
    """A castle hall: the floor is the danger, so it's all about the furniture."""
    L = Lvl("The Floor Is Lava", "castle", 42)
    L.minigame = {"mode": "lava", "time": 90, "floor_row": G}
    L.ground(2, 39)
    arena(L)
    for x, h in ((5, 2), (11, 1), (16, 3), (23, 2), (29, 1), (34, 3)):   # tables, crates, a wardrobe
        L.rect(x, G - h, x + 2, G - 1, "#")
    for x, y, w in ((8, 9, 3), (19, 8, 4), (27, 9, 3), (13, 5, 3), (25, 5, 3), (19, 3, 4)):
        L.ledge(x, y, w)
    L.blocks(37, G - 1, "N")                                              # a spring to escape on
    L.rect(31, 7, 32, 7, "X")                                             # these won't hold you long
    L.rect(9, 6, 10, 6, "X")
    L.e("mover", 20, G - 4, w=2, path="0,0 -6,0 6,0", speed=90)
    L.spawn(20, 7)
    L.save("minigames/lava")


def dodgeball():
    """A flat court with a couple of low ledges to throw from."""
    L = Lvl("Dodgeball", "meadow", 38)
    L.minigame = {"mode": "dodgeball", "time": 120, "floor_row": G}
    L.ground(2, 35)
    arena(L)
    L.ledge(6, 9, 4)
    L.ledge(28, 9, 4)
    L.ledge(16, 7, 6)
    L.spawn(19, G - 2)
    L.save("minigames/dodgeball")


if __name__ == "__main__":
    lava()
    dodgeball()
