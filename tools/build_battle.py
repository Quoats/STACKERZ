"""Battle mode arenas: levels/minigames/battle_*.json (Minigame mode "battle").
First versions only: edit them in the Level Editor afterwards (re-running this
overwrites them).

    python tools/build_battle.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_levels import Lvl, G, arena  # noqa: E402

RULES = {"mode": "battle", "time": 180, "stocks": 3, "floor_row": G}


def box(L, x, y):
    """An item box floating with its bottom on row y."""
    L.e("item_box", x, y)


def meadow_ring():
    """Open grass with a pit in the middle to knock people into, and a tower."""
    L = Lvl("Battle: Meadow Ring", "meadow", 44)
    L.minigame = dict(RULES)
    L.ground(2, 19)
    L.ground(24, 41)
    arena(L)
    L.ledge(5, 9, 4)
    L.ledge(35, 9, 4)
    L.rect(20, 10, 23, 10, "=")             # a bridge of ledges over the pit
    L.ledge(14, 6, 4)
    L.ledge(26, 6, 4)
    L.ledge(20, 3, 4)
    L.blocks(10, G - 1, "N")
    L.blocks(33, G - 1, "N")
    for x, y in ((6, 8), (36, 8), (21, 2), (15, 5), (27, 5)):
        box(L, x, y)
    L.spawn(21, 9)
    L.save("minigames/battle_meadow")


def castle_keep():
    """A castle hall with a lava moat crossed on a mover, and high battlements."""
    L = Lvl("Battle: Castle Keep", "castle", 46)
    L.minigame = dict(RULES)
    L.ground(2, 17)
    L.ground(28, 43)
    L.rect(18, G + 2, 27, G + 4, "~")        # the lava moat
    arena(L)
    L.e("mover", 19, G - 1, w=3, path="0,0 5,0", speed=100)
    L.rect(5, 8, 8, 8, "#")
    L.rect(37, 8, 40, 8, "#")
    L.ledge(12, 9, 3)
    L.ledge(31, 9, 3)
    L.ledge(19, 6, 8)
    L.ledge(9, 4, 3)
    L.ledge(34, 4, 3)
    for x, y in ((6, 7), (39, 7), (22, 5), (10, 3), (35, 3)):
        box(L, x, y)
    L.spawn(22, 5)
    L.save("minigames/battle_castle")


def zorb_station():
    """Floating platforms over glowing goo, with lift vents."""
    L = Lvl("Battle: Zorb Station", "alien", 46)
    L.minigame = dict(RULES)
    L.rect(2, G + 2, 43, G + 4, "~")
    arena(L)
    for x0, x1 in ((3, 10), (15, 20), (25, 30), (35, 42)):
        L.ground(x0, x1)
    L.e("fan", 12, G + 1, w=2, h=9)
    L.e("fan", 32, G + 1, w=2, h=9)
    L.ledge(6, 8, 4)
    L.ledge(36, 8, 4)
    L.ledge(17, 7, 12)
    L.ledge(20, 3, 6)
    for x, y in ((7, 7), (37, 7), (19, 6), (26, 6), (22, 2)):
        box(L, x, y)
    L.spawn(22, 6)
    L.save("minigames/battle_zorb")


ARENAS = ["res://levels/minigames/battle_meadow.json", "res://levels/minigames/battle_castle.json",
          "res://levels/minigames/battle_zorb.json"]

if __name__ == "__main__":
    meadow_ring()
    castle_keep()
    zorb_station()
