"""More minigame arenas: Hot Potato, Gladiator Waves, Laser Tag, Race, Rugby
(levels/minigames/*.json). First versions only: edit them in the Level Editor
afterwards (re-running this overwrites them).

    python tools/build_minigames3.py            # all
    python tools/build_minigames3.py race       # one
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_levels import Lvl, G, arena  # noqa: E402
from level_kit import Kit  # noqa: E402


def potato():
    """An open meadow with ledges and springs to run rings around each other."""
    L = Lvl("Hot Potato", "meadow", 42)
    L.minigame = {"mode": "potato", "time": 180, "floor_row": G}
    L.ground(2, 39)
    arena(L)
    for x, y, w in ((5, 9, 5), (32, 9, 5), (14, 7, 4), (24, 7, 4), (18, 4, 6), (8, 5, 3), (31, 5, 3)):
        L.ledge(x, y, w)
    L.blocks(12, G - 1, "N")
    L.blocks(29, G - 1, "N")
    L.rect(20, 10, 21, G - 1, "#")                   # a pillar to dodge round
    L.spawn(8, G - 1)                                # open floor left of the pillar, not inside it
    L.save("minigames/potato")


def waves():
    """The arena floor, a couple of ledges to catch your breath on."""
    L = Lvl("Gladiator Waves", "castle", 44)
    L.minigame = {"mode": "waves", "time": 240, "floor_row": G}
    L.ground(2, 41)
    arena(L)
    L.ledge(8, 9, 5)
    L.ledge(31, 9, 5)
    L.ledge(18, 6, 8)
    L.blocks(21, G - 1, "N")
    L.spawn(22, G - 1)
    L.save("minigames/waves")


def laser_tag():
    """A maze of walls and platforms to duck behind."""
    L = Lvl("Laser Tag", "alien", 48)
    L.minigame = {"mode": "laser_tag", "time": 150, "floor_row": G}
    L.ground(2, 45)
    arena(L)
    for x in (10, 23, 36):                          # cover walls
        L.rect(x, G - 3, x, G - 1, "#")
    for x, y, w in ((4, 9, 6), (14, 8, 7), (26, 8, 7), (38, 9, 6), (9, 5, 5), (20, 4, 8), (33, 5, 5)):
        L.ledge(x, y, w)
    for x in (16, 30):                              # walls up top too
        L.rect(x, 5, x, 7, "#")
    L.blocks(6, G - 1, "N")
    L.blocks(41, G - 1, "N")
    L.spawn(23, G - 4)
    L.save("minigames/laser_tag")


def race():
    """A long dash to the flag: gaps, steps, springs and movers."""
    K = Kit("Race", "meadow", seed=7)
    K.L.minigame = {"mode": "race", "time": 120, "floor_row": G}
    K.start(n=8)
    K.run(12, enemies=[], coins=True)
    K.gap(4)
    K.run(8, coins=True)
    K.step(-3)
    K.run(8, coins=True)
    K.hop(3, liquid=False)
    K.run(10, coins=True)
    K.mover(12, liquid=False)
    K.run(8, coins=True)
    K.step(3)
    K.crumble(10)
    K.run(10, coins=True)
    K.step(-2)
    K.gap(5)
    K.run(12, coins=True)
    K.goal(room=False)
    K.save("minigames/race")


def rugby():
    """A long flat pitch with an end zone (a glowing "hill") at each end."""
    L = Lvl("Rugby", "meadow", 58)
    L.minigame = {"mode": "rugby", "time": 150, "floor_row": G}
    L.ground(2, 55)
    arena(L)
    L.e("hill", 2, G - 1, w=5, h=5)                 # red's end zone (blue scores here)
    L.e("hill", 51, G - 1, w=5, h=5)                # blue's end zone (red scores here)
    L.ledge(20, 9, 5)
    L.ledge(33, 9, 5)
    L.spawn(28, G - 1)
    L.save("minigames/rugby")


PARTS = {"potato": potato, "waves": waves, "laser_tag": laser_tag, "race": race, "rugby": rugby}

if __name__ == "__main__":
    for k in sys.argv[1:] or list(PARTS):
        PARTS[k]()
