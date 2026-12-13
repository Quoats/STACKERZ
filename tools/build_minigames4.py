"""More minigame arenas: Paint Party's four maps and Crumble Tumble (levels/minigames/*.json).
Paint Party's maps are built for painting walls as well as floors: pillars to wall-slide down,
floating blocks with four sides, bounce blocks and belts to fling you onto fresh surfaces.
First versions only: edit them in the Level Editor afterwards (re-running this overwrites them).

    python tools/build_minigames4.py            # both
    python tools/build_minigames4.py paint      # one
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_levels import Lvl, G, H, arena  # noqa: E402


def paint():
    """Lots of floor to cover: a wide ground, ledges stacked up both sides and a big middle deck.
    (Every surface you land on takes your colour, so the more surface the better.)"""
    L = Lvl("Paint Party: Snowfield", "snow", 46)
    L.minigame = {"mode": "paint", "time": 90, "floor_row": G}
    L.ground(2, 43)
    arena(L)
    for x, y, w in ((4, 10, 6), (36, 10, 6), (4, 6, 5), (37, 6, 5), (12, 8, 6), (28, 8, 6), (17, 4, 12)):
        L.ledge(x, y, w)
    L.rect(21, 10, 24, 10, "#")                       # the middle deck
    L.rect(22, 11, 23, G - 1, "#")                    # on a stout post
    L.e("spring", 9, G - 1)
    L.e("spring", 36, G - 1)
    L.spawn(14, G - 1)
    L.save("minigames/paint")


def crumble():
    """Four floors of crumble blocks over a bottomless drop. Every block gives way soon after
    someone stands on it: keep moving, and be the last one still up."""
    L = Lvl("Crumble Tumble", "haunt", 40)
    L.minigame = {"mode": "crumble", "time": 150}
    arena(L)
    for y in (4, 8, 12, 16):
        L.rect(3, y, L.w - 4, y, "X")

    L.spawn(L.w // 2, 3)
    L.save("minigames/crumble")


def paint_walls():
    """Wall Works: a hall of pillars, low ones to hop and tall ones to wall-slide between, and
    blocks hung from the ceiling: walls everywhere, each side its own surface."""
    L = Lvl("Paint Party: Wall Works", "castle", 46)
    L.minigame = {"mode": "paint", "time": 90, "floor_row": G}
    L.ground(2, 43)
    arena(L)
    L.rect(2, 0, 43, 0, "#")                                 # a ceiling: its underside stays clean
    for x, top in ((7, 10), (12, 5), (17, 9), (27, 9), (32, 5), (37, 10)):
        L.rect(x, top, x + 1, G - 1, "#")                    # pillars (tall ones: slide between them)
    for x, y in ((9, 2), (20, 3), (24, 3), (35, 2)):
        L.rect(x, 1, x + 1, y, "#")                          # hanging stubs
    L.rect(21, 6, 24, 7, "#")                                 # a block in the middle of the hall
    for x, y, w in ((3, 7, 3), (40, 7, 3), (14, 2, 2), (30, 2, 2)):
        L.ledge(x, y, w)
    L.e("spring", 22, G - 1)
    L.e("spring", 4, G - 1)
    L.e("spring", 41, G - 1)
    L.spawn(22, G - 1)
    L.save("minigames/paint_walls")


def paint_blocks():
    """Block Party: a field of floating blocks in a checkerboard, every one with a top and two
    sides to paint, over a long floor."""
    L = Lvl("Paint Party: Block Party", "meadow", 46)
    L.minigame = {"mode": "paint", "time": 90, "floor_row": G}
    L.ground(2, 43)
    arena(L)
    for row, y in enumerate((10, 7, 4)):
        for k in range(6):
            x = 5 + k * 6 + (3 if row % 2 else 0)
            if x + 1 < 42:
                L.rect(x, y, x + 1, y, "#")
    L.rect(21, 1, 24, 1, "#")                                 # the high block (springs reach it)
    for x in (4, 41):
        L.e("spring", x, G - 1)
    L.spawn(22, G - 1)
    L.save("minigames/paint_blocks")


def paint_bounce():
    """Bounce House: bounce blocks and belts throw you all over a two-deck house, a tower with
    sheer sides in the middle, and walls round every room."""
    L = Lvl("Paint Party: Bounce House", "alien", 46)
    L.minigame = {"mode": "paint", "time": 90, "floor_row": G}
    L.ground(2, 43)
    arena(L)
    L.rect(20, 3, 25, G - 1, "#")                              # the tower
    L.rect(2, 7, 9, 7, "#")                                    # the upper decks
    L.rect(36, 7, 43, 7, "#")
    L.rect(9, 4, 9, 6, "#")                                    # little walls on the deck ends
    L.rect(36, 4, 36, 6, "#")
    L.rect(12, G, 17, G, ">")                                  # belts on the floor, toward the tower
    L.rect(28, G, 33, G, "<")
    for x in (4, 15, 30, 41):
        L.set(x, G - 1, "N")                                   # bounce blocks
    L.rect(13, 9, 15, 9, "N")
    L.rect(30, 9, 32, 9, "N")
    L.ledge(11, 5, 3)
    L.ledge(32, 5, 3)
    L.spawn(11, G - 1)
    L.save("minigames/paint_bounce")


ALL = {"paint": paint, "paint_walls": paint_walls, "paint_blocks": paint_blocks, "paint_bounce": paint_bounce,
       "crumble": crumble}

if __name__ == "__main__":
    for name in (sys.argv[1:] or ALL):
        ALL[name]()
