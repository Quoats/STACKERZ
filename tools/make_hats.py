"""Cosmetic hats (achievements, the shop, crystal chests): assets/gen/hats.png, one 24x24 frame
per hat, at the player figures' own scale (one art pixel = one game pixel; the
figures' heads are ~10 px across). Each hat has an anchor: the pixel that sits on
the top of the head (make_figures.py exports where that is, per frame). Called by
make_art.py, which passes its Canvas and colour helpers in.
"""
import os

from PIL import Image

W = H = 24
C = None   # Canvas class
X = None   # hexc


def _cv():
    return C(W, H)


def cap(c):
    c.ellipse(12, 16, 6, 4.5, X("#d8323c"))
    c.rect(6, 16, 12, 3, X("#d8323c"))
    c.rect(14, 17, 8, 2, X("#a8202a"))  # visor, out front
    c.rect(11, 12, 2, 1, X("#ffffff"))
    return 12, 19


def propeller(c):
    c.ellipse(12, 17, 6, 4, X("#3a7fd8"))
    c.rect(6, 17, 12, 2, X("#3a7fd8"))
    for x in (8, 12, 16):
        c.rect(x - 1, 14, 2, 5, (X("#ffd23a"), X("#d8323c"), X("#3fae49"))[(x // 4) % 3])
    c.rect(11, 9, 2, 4, X("#5a5f6b"))
    c.rect(5, 8, 14, 2, X("#ffd23a"))
    c.rect(5, 8, 3, 2, X("#d8323c"))
    c.rect(16, 8, 3, 2, X("#d8323c"))
    return 12, 19


def crown(c):
    gold = X("#f2b632")
    c.rect(6, 14, 12, 5, gold)
    for x in (6, 11, 16):
        c.poly([(x, 15), (x + 1, 9), (x + 2, 15)], gold)
    c.rect(6, 17, 12, 1, X("#c88a1a"))
    c.px(12, 16, X("#d8323c"))
    c.px(8, 16, X("#3a7fd8"))
    c.px(16, 16, X("#3fae49"))
    return 12, 19


def party(c):
    c.poly([(7, 19), (12, 5), (17, 19)], X("#ff6ab0"))
    for y in (9, 13, 17):
        c.line(8 + (19 - y) // 3, y, 16 - (19 - y) // 3, y, X("#ffe14d"))
    c.circle(12, 5, 2, X("#ffffff"))
    return 12, 19


def tophat(c):
    c.rect(4, 17, 16, 2, X("#1e1e26"))
    c.rect(7, 6, 10, 11, X("#1e1e26"))
    c.rect(7, 14, 10, 2, X("#d8323c"))
    c.rect(8, 7, 1, 7, X("#3a3a48"))
    return 12, 19


def cowboy(c):
    brown, dark = X("#8a5a2a"), X("#5a3a18")
    c.ellipse(12, 17, 11, 2.5, brown)
    c.rect(1, 15, 3, 2, brown)
    c.rect(20, 15, 3, 2, brown)
    c.rect(7, 10, 10, 7, brown)
    c.rect(7, 10, 10, 1, dark)
    c.px(12, 10, (0, 0, 0, 0))
    c.rect(7, 14, 10, 2, dark)
    return 12, 18


def tricorn(c):
    black = X("#22202a")
    c.poly([(2, 18), (12, 9), (22, 18), (12, 15)], black)
    c.rect(6, 12, 12, 5, black)
    c.rect(4, 17, 16, 1, X("#f2b632"))
    c.circle(12, 13, 1.8, X("#f4f0e0"))
    c.px(11, 13, black)
    c.px(13, 13, black)
    return 12, 18


def viking(c):
    steel, bone = X("#9aa0ae"), X("#f0e6c8")
    c.ellipse(12, 17, 6.5, 5, steel)
    c.rect(5, 17, 14, 2, X("#7a6040"))
    c.poly([(5, 15), (1, 8), (3, 7), (7, 14)], bone)
    c.poly([(19, 15), (23, 8), (21, 7), (17, 14)], bone)
    c.rect(11, 12, 2, 6, X("#c8ccd6"))
    return 12, 19


def wizard(c):
    blue = X("#3a4ab8")
    c.ellipse(12, 18, 9, 2, blue)
    c.poly([(7, 18), (13, 3), (17, 18)], blue)
    c.poly([(13, 3), (18, 5), (15, 7)], blue)
    for x, y in ((10, 14), (14, 10), (12, 16)):
        c.px(x, y, X("#ffe14d"))
    return 12, 19


def chef(c):
    white = X("#f4f6fa")
    c.rect(7, 13, 10, 6, white)
    for x in (8, 12, 16):
        c.circle(x, 11, 3.5, white)
    c.rect(7, 17, 10, 1, X("#c8ccd6"))
    return 12, 19


def halo(c):
    gold = X("#ffe14d")
    c.ellipse(12, 8, 7, 2.5, gold)
    c.ellipse(12, 8, 4.5, 1.2, (0, 0, 0, 0))
    return 12, 19


def horns(c):
    red = X("#d8323c")
    c.poly([(6, 19), (4, 11), (9, 18)], red)
    c.poly([(18, 19), (20, 11), (15, 18)], red)
    return 12, 19


def flower(c):
    c.rect(5, 17, 14, 2, X("#3fae49"))
    for i, x in enumerate((6, 10, 14, 18)):
        col = (X("#ff6ab0"), X("#ffe14d"), X("#9a6aff"), X("#ff8a3a"))[i]
        c.circle(x, 16, 2, col)
        c.px(x, 16, X("#fff4c0"))
    return 12, 19


def bow(c):
    pink = X("#ff6ab0")
    c.poly([(12, 16), (5, 12), (5, 20)], pink)
    c.poly([(12, 16), (19, 12), (19, 20)], pink)
    c.circle(12, 16, 2, X("#d84a90"))
    return 12, 20


def beanie(c):
    green = X("#3fae49")
    c.ellipse(12, 16, 6.5, 5.5, green)
    c.rect(5, 17, 14, 3, X("#2f8a39"))
    c.circle(12, 10, 2, X("#f4f6fa"))
    for x in range(6, 19, 2):
        c.px(x, 18, X("#5fce69"))
    return 12, 20


def jester(c):
    c.rect(6, 15, 12, 4, X("#d8323c"))
    c.poly([(6, 16), (2, 8), (11, 15)], X("#d8323c"))
    c.poly([(18, 16), (22, 8), (13, 15)], X("#3a4ab8"))
    c.circle(2, 8, 1.8, X("#ffe14d"))
    c.circle(22, 8, 1.8, X("#ffe14d"))
    c.rect(6, 17, 12, 2, X("#ffe14d"))
    return 12, 19


def nemes(c):
    blue, gold = X("#2a4aa8"), X("#f2b632")
    c.rect(6, 12, 12, 7, gold)
    c.poly([(6, 14), (3, 24), (8, 24), (8, 15)], gold)    # the lappets hang down the sides
    c.poly([(18, 14), (21, 24), (16, 24), (16, 15)], gold)
    for y in range(13, 24, 2):
        c.line(3, y, 8, y, blue)
        c.line(16, y, 21, y, blue)
    for x in range(7, 18, 2):
        c.line(x, 12, x, 18, blue)
    c.poly([(11, 12), (12, 9), (13, 12)], gold)            # the cobra on the brow
    return 12, 19


def antenna(c):
    c.rect(6, 18, 12, 2, X("#4ad86a"))
    for x, bx in ((8, 5), (16, 19)):
        c.line(x, 18, bx, 9, X("#2a8a3a"))
        c.circle(bx, 8, 2, X("#9aff5a"))
    return 12, 19


def knight(c):
    steel = X("#b8bec8")
    c.ellipse(12, 17, 7, 7, steel)
    c.rect(5, 17, 14, 4, steel)
    c.rect(6, 17, 12, 1, X("#1e1e26"))   # visor slit
    c.poly([(12, 10), (16, 4), (19, 6), (14, 11)], X("#d8323c"))  # plume
    return 12, 15


def dragon(c):
    red, bone = X("#c8323c"), X("#f0e6c8")
    c.ellipse(12, 18, 6, 2.5, red)
    c.poly([(7, 18), (4, 9), (9, 16)], bone)
    c.poly([(17, 18), (20, 9), (15, 16)], bone)
    for x in (10, 12, 14):
        c.poly([(x - 1, 17), (x, 13), (x + 1, 17)], red)
    return 12, 19


def pumpkin(c):
    orange = X("#ff8a1a")
    c.ellipse(12, 16, 8, 7, orange)
    c.rect(11, 7, 2, 3, X("#3a7a2a"))
    c.poly([(8, 14), (10, 12), (11, 15)], X("#3a1a0a"))
    c.poly([(16, 14), (14, 12), (13, 15)], X("#3a1a0a"))
    c.rect(8, 18, 8, 2, X("#3a1a0a"))
    return 12, 15


def headband(c):
    red = X("#d8323c")
    c.rect(6, 16, 12, 3, red)
    c.poly([(6, 17), (1, 20), (2, 22), (7, 19)], red)  # the tails fly out behind
    c.rect(11, 16, 2, 3, X("#f4f6fa"))
    return 12, 19


def mortarboard(c):
    black = X("#22202a")
    c.poly([(2, 12), (12, 8), (22, 12), (12, 16)], black)
    c.rect(8, 13, 8, 5, black)
    c.line(12, 12, 20, 16, X("#ffe14d"))
    c.rect(19, 16, 2, 3, X("#ffe14d"))
    return 12, 19


def sombrero(c):
    straw, red = X("#e8c870"), X("#d8323c")
    c.ellipse(12, 18, 12, 3, straw)
    c.ellipse(12, 13, 4.5, 6, straw)
    c.rect(7, 16, 10, 1, red)
    return 12, 19


def duck(c):
    y = X("#ffd23a")
    c.ellipse(11, 16, 6, 3.5, y)          # body
    c.circle(15, 11, 3, y)                # head
    c.poly([(17, 11), (21, 12), (17, 13)], X("#ff8a1a"))
    c.px(15, 10, X("#1a1a1a"))
    c.poly([(5, 15), (7, 12), (8, 15)], y)  # tail
    return 12, 19


def cone(c):
    o = X("#ff7a1a")
    c.poly([(7, 18), (12, 4), (17, 18)], o)
    c.rect(5, 18, 14, 2, o)
    for y in (9, 14):
        c.line(10 - (y - 9) // 3, y, 14 + (y - 9) // 3, y, X("#ffffff"))
        c.line(10 - (y - 9) // 3, y + 1, 14 + (y - 9) // 3, y + 1, X("#ffffff"))
    return 12, 19


def fishbowl(c):
    c.circle(12, 12, 8, X("#9ad8ff", 150))
    c.ellipse(12, 15, 7, 3, X("#3a8ad8", 170))   # water
    c.ellipse(13, 13, 2.5, 1.5, X("#ff8a1a"))      # a goldfish
    c.poly([(15, 13), (17, 11), (17, 15)], X("#ff8a1a"))
    c.rect(8, 7, 3, 2, X("#ffffff", 220))        # glint
    return 12, 19


def mini_ufo(c):
    c.ellipse(12, 13, 4, 3.5, X("#8affc8"))
    c.circle(12, 13, 1.5, X("#3a8a2a"))
    c.ellipse(12, 16, 10, 2.5, X("#9aa8c8"))
    for x in (5, 9, 15, 19):
        c.px(x, 16, X("#ffe14d"))
    return 12, 19


def banana(c):
    y = X("#ffe14d")
    for i in range(12):
        x = 5 + i
        top = 15 - int(4 * (1 - ((i - 5.5) / 6) ** 2))
        c.rect(x, top, 1, 3, y)
    c.rect(4, 13, 2, 2, X("#6a4a2a"))
    c.rect(17, 14, 1, 2, X("#3a2a1a"))
    return 12, 19


def gold_crown(c):
    gold, shine = X("#ffd23a"), X("#fff2a0")
    c.rect(5, 13, 14, 6, gold)
    for x in (5, 9, 13, 17):
        c.poly([(x, 14), (x + 1, 6), (x + 2, 14)], gold)
        c.circle(x + 1, 6, 1.2, X("#ff5ad8"))
    c.rect(5, 16, 14, 1, shine)
    for x in (7, 12, 16):
        c.px(x, 15, X("#3ad8ff"))
    return 12, 19


# ---- the second batch (the inventory's Hats tab) ----

CLEAR = (0, 0, 0, 0)


def _cut(c, y):
    """Nothing below row `y` (domes drawn as whole ellipses)."""
    c.rect(0, y, W, H - y, CLEAR)


def santa(c):
    red, white = X("#d8323c"), X("#f4f6fa")
    c.poly([(6, 17), (9, 9), (14, 6), (18, 17)], red)       # the cone, flopping over to the right
    c.poly([(13, 6), (18, 7), (20, 12), (16, 9)], red)
    c.line(9, 15, 12, 8, X("#a8202a"))
    c.rect(5, 16, 14, 3, white)                              # fur trim
    c.circle(20, 13, 2.2, white)                             # pompom
    return 12, 19


def bunny(c):
    white, pink = X("#f4f6fa"), X("#ff9ac0")
    c.poly([(7, 17), (5, 6), (7, 2), (10, 6), (10, 17)], white)    # one ear straight up...
    c.poly([(14, 17), (16, 8), (20, 4), (21, 7), (17, 17)], white)  # ...one leaning out
    c.poly([(7, 15), (6, 7), (7, 5), (9, 8), (9, 15)], pink)
    c.poly([(15, 15), (17, 9), (19, 6), (19, 8), (16, 15)], pink)
    c.rect(6, 17, 12, 2, X("#c8ccd6"))                       # headband
    return 12, 19


def cat(c):
    ginger, dark, pink = X("#f08a2a"), X("#b85a10"), X("#ffb0c8")
    c.rect(6, 17, 12, 2, ginger)
    c.poly([(5, 18), (6, 9), (11, 17)], ginger)
    c.poly([(19, 18), (18, 9), (13, 17)], ginger)
    c.poly([(7, 16), (7, 12), (9, 16)], pink)
    c.poly([(17, 16), (17, 12), (15, 16)], pink)
    c.px(6, 10, dark)
    c.px(18, 10, dark)
    return 12, 19


def mushroom(c):
    red, white = X("#e0303a"), X("#f8f4ec")
    c.ellipse(12, 18, 10, 9, red)
    _cut(c, 18)
    for x, y, r in ((7, 14, 2.2), (13, 11, 2.4), (18, 15, 1.8), (11, 16, 1.3)):
        c.circle(x, y, r, white)
    c.rect(4, 17, 16, 2, X("#e8d8b8"))                       # the gills underneath
    return 12, 19


def beret(c):
    red, dark = X("#b0203a"), X("#701428")
    c.ellipse(13, 16, 8.5, 3.5, red)                          # worn at an angle
    c.ellipse(10, 15, 5, 3, red)
    c.rect(12, 11, 1, 2, dark)                                # the little stalk
    c.rect(6, 18, 12, 1, dark)
    return 12, 19


def fez(c):
    red, black = X("#c8283a"), X("#1a1a22")
    c.poly([(7, 19), (8, 10), (16, 10), (17, 19)], red)
    c.rect(8, 10, 8, 1, X("#e85a6a"))
    c.line(12, 10, 17, 12, black)                             # the tassel
    c.rect(17, 12, 2, 5, black)
    return 12, 19


def hardhat(c):
    yellow, dark = X("#ffcc1a"), X("#d0900a")
    c.ellipse(12, 18, 7, 7, yellow)
    _cut(c, 18)
    c.rect(3, 17, 18, 2, yellow)                              # brim
    c.rect(11, 11, 2, 6, dark)                                # ridge
    c.rect(3, 18, 18, 1, dark)
    return 12, 19


def witch(c):
    purple, band = X("#3a2a5a"), X("#7ad84a")
    c.ellipse(12, 18, 11, 2, purple)                          # wide brim
    c.poly([(7, 18), (10, 9), (13, 5), (17, 18)], purple)
    c.poly([(12, 5), (16, 1), (19, 3), (14, 7)], purple)      # crooked tip
    c.rect(8, 15, 9, 2, band)
    c.rect(11, 15, 3, 2, X("#ffd23a"))                        # buckle
    c.px(12, 16, purple)
    return 12, 19


def unicorn(c):
    gold, white = X("#ffd86a"), X("#fff8e8")
    c.poly([(10, 18), (12, 2), (14, 18)], white)              # the horn
    for y in (6, 10, 14):
        w = (y - 2) // 5
        c.line(11 - w, y + 1, 13 + w, y - 1, gold)            # its spiral
    c.ellipse(7, 17, 3, 2, X("#ff7ac8"))                      # mane tufts
    c.ellipse(17, 17, 3, 2, X("#9a7aff"))
    return 12, 19


def raincloud(c):
    grey, dark, rain = X("#d0d4e0"), X("#8a90a0"), X("#5aa8ff")
    for x, y, r in ((8, 6, 3.5), (13, 4, 4), (17, 7, 3)):
        c.circle(x, y, r, grey)
    c.rect(5, 6, 15, 4, grey)
    c.rect(5, 9, 15, 1, dark)
    for x, y in ((7, 12), (11, 14), (15, 12), (18, 15)):
        c.rect(x, y, 1, 2, rain)
    return 12, 19


def cake(c):
    sponge, pink, cream = X("#d09060"), X("#ff8ab8"), X("#fff4e0")
    c.rect(6, 12, 12, 7, sponge)
    c.rect(6, 12, 12, 2, pink)                                # icing...
    for x in (7, 10, 13, 16):
        c.px(x, 14, pink)                                     # ...dripping
    c.rect(6, 16, 12, 1, cream)
    c.rect(11, 7, 2, 5, X("#5ad8ff"))                         # candle
    c.rect(11, 5, 2, 2, X("#ffd23a"))
    c.px(11, 4, X("#ff8a1a"))
    return 12, 19


def nest(c):
    straw, dark, bird = X("#b08040"), X("#6a4a1a"), X("#5ab8ff")
    c.ellipse(12, 17, 8, 3, straw)
    for x in range(5, 20, 3):
        c.line(x, 15, x + 2, 19, dark)
    c.ellipse(10, 12, 3.5, 2.8, bird)                         # a bird sitting in it
    c.circle(13, 9, 2.2, bird)
    c.px(14, 8, X("#1a1a1a"))
    c.poly([(15, 9), (18, 10), (15, 11)], X("#ffaa1a"))
    c.ellipse(17, 15, 1.6, 1.3, X("#e8f0ff"))                 # and an egg
    return 12, 19


def sprout(c):
    leaf, dark = X("#6ae05a"), X("#2a8a2a")
    c.line(12, 18, 12, 10, dark)
    c.poly([(12, 11), (8, 7), (3, 8), (7, 11)], leaf)
    c.poly([(12, 10), (16, 5), (21, 6), (17, 10)], leaf)
    c.line(4, 8, 11, 10, dark)
    c.line(20, 6, 13, 9, dark)
    return 12, 19


def headphones(c):
    band, cup, hi = X("#3a3a48"), X("#d8323c"), X("#ff7a7a")
    c.ellipse(12, 18, 8, 9, band)
    c.ellipse(12, 18, 6.8, 7.8, CLEAR)
    _cut(c, 18)
    for x in (3, 18):  # the cups, over the ears
        c.rect(x, 15, 3, 6, cup)
        c.px(x + (0 if x < 12 else 2), 16, hi)
    return 12, 19


def tiara(c):
    silver, gem = X("#d8e0f0"), X("#ff5ab0")
    c.rect(6, 17, 12, 2, silver)
    c.poly([(8, 17), (12, 9), (16, 17)], silver)
    c.poly([(5, 17), (7, 13), (9, 17)], silver)
    c.poly([(15, 17), (17, 13), (19, 17)], silver)
    c.circle(12, 14, 1.8, gem)
    c.px(7, 15, X("#5ad8ff"))
    c.px(17, 15, X("#5ad8ff"))
    return 12, 19


def laurel(c):
    leaf, dark = X("#6ac85a"), X("#2a7a2a")
    c.line(5, 18, 19, 18, dark)
    for i, x in enumerate((6, 9, 15, 18)):  # two sprigs, leaves pointing up and out from the middle
        s = -1 if x < 12 else 1
        c.poly([(x, 18), (x + 2.5 * s, 14), (x + 3.5 * s, 15), (x + 1.5 * s, 18)], leaf)
        c.poly([(x, 18), (x - 0.5 * s, 14.5), (x + 0.5 * s, 14)], leaf)
    c.circle(12, 17.5, 1.3, X("#ffd23a"))
    return 12, 19


def samurai(c):
    steel, gold, red = X("#3a3a4e"), X("#ffcc3a"), X("#b8202a")
    c.ellipse(12, 18, 7.5, 6.5, steel)
    c.poly([(3, 17), (21, 17), (23, 21), (1, 21)], steel)     # the flared neck guard
    _cut(c, 21)
    c.rect(4, 18, 16, 1, red)
    c.poly([(11, 14), (4, 4), (6, 3), (12, 12)], gold)        # the crest
    c.poly([(13, 14), (20, 4), (18, 3), (12, 12)], gold)
    c.circle(12, 14, 1.5, gold)
    return 12, 18


def frog(c):
    green, white, dark = X("#5ac84a"), X("#f4f6fa"), X("#1a1a1a")
    c.ellipse(12, 18, 7.5, 6, green)
    _cut(c, 19)
    for x in (8, 16):
        c.circle(x, 12, 3, green)
        c.circle(x, 12, 1.8, white)
        c.px(x, 12, dark)
    c.line(9, 17, 15, 17, X("#2a7a2a"))
    c.px(8, 16, X("#2a7a2a"))
    c.px(16, 16, X("#2a7a2a"))
    return 12, 19


def bucket(c):
    tan, dark = X("#c8b07a"), X("#8a7040")
    c.ellipse(12, 16, 5.5, 5, tan)
    _cut(c, 16)
    c.poly([(3, 19), (7, 15), (17, 15), (21, 19)], tan)       # the floppy brim
    c.rect(7, 14, 10, 1, dark)
    return 12, 19


def egg(c):
    shell, shade, spot = X("#fbf2dc"), X("#e6d6b4"), X("#c8a878")
    c.ellipse(12, 18, 6.5, 9, shell)
    c.ellipse(15, 15, 2, 4, shade)
    _cut(c, 19)
    for x in range(5, 20):  # the cracked edge: a zigzag
        if x % 4 in (1, 2):
            c.px(x, 18, CLEAR)
        if x % 4 == 2:
            c.px(x, 17, CLEAR)
    for x, y in ((10, 11), (14, 13), (9, 15), (12, 9)):
        c.px(x, y, spot)
    return 12, 18


# ---- the third batch ----

def bowler(c):
    black, band = X("#26242c"), X("#8a2a2a")
    c.ellipse(12, 15, 5.5, 5, black)
    c.ellipse(12, 18, 9, 1.6, black)          # the brim
    _cut(c, 19)
    c.rect(7, 16, 10, 1, band)
    c.px(9, 12, X("#56545e"))
    return 12, 19


def sailor(c):
    white, shade = X("#f4f6fa"), X("#c8ccd8")
    c.ellipse(12, 14, 5, 4.5, white)
    _cut(c, 17)
    c.rect(5, 16, 14, 3, white)                # the brim, turned up all round
    c.rect(5, 16, 14, 1, shade)
    c.px(12, 10, X("#2a4aa8"))
    return 12, 19


def police(c):
    blue, dark, gold = X("#2a3a8a"), X("#14183a"), X("#ffd23a")
    c.poly([(4, 13), (12, 8), (20, 13), (18, 16), (6, 16)], blue)   # the crown, wider at the top
    c.rect(6, 15, 12, 2, dark)                                     # band
    c.poly([(10, 17), (19, 17), (22, 19), (12, 19)], dark)          # the peak, out front
    c.poly([(11, 10), (14, 10), (14, 13), (12.5, 14.5), (11, 13)], gold)
    return 12, 19


def firefighter(c):
    red, dark, gold = X("#d8323c"), X("#8a1a20"), X("#ffd23a")
    c.ellipse(12, 16, 6.5, 6, red)
    _cut(c, 17)
    c.poly([(1, 18), (5, 16), (19, 16), (21, 18), (19, 19), (2, 19)], red)  # the long brim, longest behind
    c.rect(11, 10, 2, 7, dark)                                            # ridge
    c.poly([(14, 11), (18, 11), (18, 14), (16, 16), (14, 14)], gold)      # the badge
    return 12, 19


def detective(c):
    tweed, dark = X("#9a7a4a"), X("#6a5030")
    c.ellipse(12, 15, 6, 5, tweed)
    _cut(c, 18)
    c.poly([(16, 16), (22, 18), (16, 18)], tweed)   # a peak in front...
    c.poly([(8, 16), (2, 18), (8, 18)], tweed)      # ...and one behind
    for x in range(7, 18, 2):
        c.px(x, 13, dark)
        c.px(x + 1, 15, dark)
    c.rect(6, 17, 12, 1, dark)
    c.circle(12, 10, 1.1, dark)
    return 12, 19


def pineapple(c):
    yellow, dark, leaf = X("#ffc83a"), X("#c8841a"), X("#4ab84a")
    c.ellipse(12, 14, 5.5, 5.5, yellow)
    for y in range(9, 20):                           # the criss-cross skin
        for x in range(6, 19):
            if c.get(x, y)[3] > 0 and ((x + y) % 4 == 0 or (x - y) % 4 == 0):
                c.px(x, y, dark)
    for pts in ([(12, 9), (8, 2), (11, 8)], [(12, 9), (16, 1), (13, 8)], [(12, 9), (12, 0), (13, 8)],
                [(12, 9), (5, 5), (10, 9)], [(12, 9), (19, 4), (14, 9)]):
        c.poly(pts, leaf)
    return 12, 19


def lampshade(c):
    shade, trim = X("#f0e0b0"), X("#d8a050")
    c.poly([(8, 7), (16, 7), (20, 17), (4, 17)], shade)
    c.rect(8, 7, 8, 1, trim)
    c.rect(4, 16, 16, 1, trim)
    for x in range(5, 20, 3):
        c.px(x, 18, trim)                              # tassels
    c.line(9, 9, 6, 15, X("#fff4d8"))
    return 12, 18


def plunger(c):
    red, wood = X("#d8323c"), X("#c8945a")
    c.ellipse(12, 18, 5.5, 3.5, red)
    _cut(c, 19)
    c.rect(11, 2, 2, 14, wood)                         # the handle, straight up
    c.px(11, 2, X("#e8b880"))
    return 12, 19


def dino(c):
    green, spike, white = X("#5ac84a"), X("#ffb02a"), X("#f4f6fa")
    c.ellipse(12, 17, 7.5, 6.5, green)
    _cut(c, 19)
    for pts in ([(7, 12), (4, 7), (9, 11)], [(5, 15), (1, 12), (6, 17)], [(10, 11), (9, 6), (12, 11)]):
        c.poly(pts, spike)                             # spikes down the back
    c.circle(16, 14, 1.8, white)                       # an eye
    c.px(16, 14, X("#1a1a1a"))
    for x in range(14, 20, 2):
        c.poly([(x, 18), (x + 1, 19.5), (x + 2, 18)], white)  # teeth along the front
    return 12, 19


def ice_cream(c):
    pink, cone, dark = X("#ff9ac8"), X("#e0a860"), X("#a8743a")
    c.poly([(7, 13), (17, 13), (12, 1)], cone)         # the cone, pointing up
    for y in (5, 8, 11):
        c.line(12 - (y - 1) // 3, y, 12 + (y - 1) // 3, y, dark)
    c.line(10, 4, 14, 12, dark)
    c.line(14, 4, 10, 12, dark)
    c.ellipse(12, 15, 7, 4, pink)                       # the scoop, upside down on your head
    _cut(c, 19)
    c.rect(7, 17, 1, 2, pink)
    c.rect(15, 17, 1, 2, pink)
    for x, y, col in ((9, 14, "#5ad8ff"), (13, 15, "#ffe14d"), (16, 13, "#8aff5a"), (11, 16, "#ffffff")):
        c.px(x, y, X(col))
    return 12, 19


def bandana(c):
    red, white = X("#d8323c"), X("#f8f0f0")
    c.ellipse(12, 17, 6.5, 4.5, red)
    _cut(c, 19)
    c.poly([(5, 15), (1, 13), (2, 18), (5, 17)], red)      # the knot's tails, behind
    for x, y in ((9, 15), (13, 14), (16, 16), (11, 17)):
        c.px(x, y, white)
    return 12, 19


def aviator(c):
    leather, dark, glass = X("#8a5a2a"), X("#5a3a1a"), X("#9ad8ff")
    c.ellipse(12, 17, 6.5, 5.5, leather)
    _cut(c, 19)
    c.rect(5, 17, 3, 4, leather)                             # an ear flap
    c.rect(6, 14, 12, 2, dark)                               # the goggle strap
    for gx in (11, 16):
        c.circle(gx, 13.5, 2.2, X("#c8c8c8"))
        c.circle(gx, 13.5, 1.4, glass)
    return 12, 19


def flower_pot(c):
    clay, dark, leaf = X("#d87a4a"), X("#a8542a"), X("#4caf3a")
    c.poly([(6, 12), (18, 12), (16, 19), (8, 19)], clay)
    c.rect(5, 11, 14, 2, dark)
    c.line(12, 11, 12, 5, X("#2f7d25"))
    c.ellipse(9, 7, 2.5, 1.2, leaf)
    c.ellipse(15, 8, 2.5, 1.2, leaf)
    for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
        c.circle(12 + dx, 4 + dy, 1.5, X("#ff9ac8"))
    c.circle(12, 4, 1.1, X("#ffd23a"))
    return 12, 19


def snail(c):
    shell, swirl = X("#e8a85a"), X("#a8682a")
    c.circle(12, 13, 6, shell)
    _cut(c, 19)
    c.circle(12, 13, 3.6, X("#f8c87a"))
    c.circle(12.5, 13, 1.6, swirl)
    c.line(6, 17, 18, 17, swirl)
    return 12, 19


def mohawk(c):
    for x in range(7, 18):
        h = 9 - abs(x - 12) * 0.9
        col = X("#ff3ad8") if x % 2 else X("#3affd8")
        c.rect(x, 19 - h - 2, 1, h + 2, col)
    c.rect(7, 18, 11, 1, X("#2a1a2a"))
    return 12, 19


def rice_hat(c):
    straw, dark = X("#e8c87a"), X("#b8944a")
    c.poly([(1, 18), (12, 8), (23, 18)], straw)
    for i in range(3, 22, 3):
        c.line(12, 9, i, 18, dark)
    c.rect(1, 18, 22, 1, dark)
    return 12, 19


def crab(c):
    red, dark, white = X("#e2453c"), X("#a8202a"), X("#ffffff")
    c.ellipse(12, 16, 6, 3.5, red)
    _cut(c, 19)
    for sd in (-1, 1):
        c.circle(12 + sd * 8, 11, 2.4, red)                  # claws, up and out
        c.px(12 + sd * 8, 9, CLEAR_PX)
        c.line(12 + sd * 5, 15, 12 + sd * 7, 12, dark)
        c.line(12 + sd * 2, 13, 12 + sd * 2, 10, dark)       # eye stalks
        c.circle(12 + sd * 2, 9.5, 1.2, white)
        c.px(12 + sd * 2, 9, X("#1a1a1a"))
    return 12, 19


def bulb(c):
    glass, glow, base = X("#fff8c0"), X("#ffe14d"), X("#9aa2b0")
    c.circle(12, 9, 6, glass)
    c.circle(12, 9, 3.5, glow)
    c.rect(9, 14, 6, 4, base)
    for y in (15, 17):
        c.rect(9, y, 6, 1, X("#5a5f6b"))
    c.px(10, 6, X("#ffffff"))
    return 12, 19


def trophy(c):
    gold, dark = X("#f2c632"), X("#b8861a")
    c.poly([(7, 5), (17, 5), (15, 12), (9, 12)], gold)
    for sd in (-1, 1):
        c.circle(12 + sd * 6, 8, 2.2, gold)
        c.circle(12 + sd * 6, 8, 1.0, CLEAR_PX)
    c.rect(11, 12, 2, 3, gold)
    c.rect(8, 15, 8, 4, dark)
    c.px(10, 7, X("#fff4b0"))
    return 12, 19


def robot(c):
    steel, dark = X("#aab4c2"), X("#6e7888")
    c.rect(7, 10, 10, 9, steel)
    c.rect(7, 17, 10, 2, dark)
    for x in (9, 13):
        c.rect(x, 12, 2, 2, X("#4ae0ff"))
    c.line(12, 6, 12, 9, dark)
    c.circle(12, 4, 2, X("#ff3a4a"))
    return 12, 19


def visor(c):
    c.rect(5, 13, 14, 6, X("#2a2e38"))
    c.rect(6, 15, 12, 2, X("#ff2a3a"))
    c.rect(8, 15, 3, 1, X("#ffb0b0"))
    return 12, 19


def windup(c):
    gold, dark = X("#f2c632"), X("#b8861a")
    for x in (7, 17):
        c.circle(x, 7, 3.5, gold)
        c.circle(x, 7, 1.2, CLEAR_PX)
    c.rect(9, 6, 6, 3, gold)
    c.rect(11, 8, 2, 11, dark)
    return 12, 19


def clown(c):
    red = X("#ff3a4a")
    for x, y, r in ((6, 15, 4), (18, 15, 4), (9, 12, 3.5), (15, 12, 3.5)):
        c.circle(x, y, r, red)
    c.poly([(9, 11), (12, 3), (15, 11)], X("#3a7fd8"))
    c.circle(12, 3, 1.5, X("#ffd23a"))
    return 12, 19


def tinfoil(c):
    foil, dark = X("#c8d0d8"), X("#8a939e")
    c.poly([(5, 19), (12, 4), (19, 19)], foil)
    c.line(12, 5, 9, 18, dark)
    c.line(12, 8, 15, 18, dark)
    for x, y in ((10, 12), (14, 15), (8, 17), (13, 9)):
        c.px(x, y, X("#ffffff"))
    return 12, 19


def toaster(c):
    steel, dark = X("#b8c0cc"), X("#6e7888")
    c.rect(8, 5, 8, 6, X("#d8a860"))
    c.rect(8, 5, 8, 1, X("#8a5a2a"))
    c.rect(5, 10, 14, 9, steel)
    c.rect(7, 10, 10, 1, dark)
    c.rect(5, 17, 14, 2, dark)
    c.rect(18, 12, 2, 2, X("#1a1a1a"))
    return 12, 19


def floppy(c):
    c.rect(6, 7, 12, 12, X("#3a5ad8"))
    c.rect(9, 7, 6, 4, X("#c0c8d0"))
    c.rect(12, 8, 2, 2, X("#3a5ad8"))
    c.rect(8, 13, 8, 6, X("#ffffff"))
    c.line(9, 15, 14, 15, X("#8a939e"))
    return 12, 19


def gear(c):
    steel, dark = X("#8a93a0"), X("#5a6270")
    for x, y in ((11, 5), (11, 17), (5, 11), (17, 11), (7, 7), (15, 7), (7, 15), (15, 15)):
        c.rect(x, y, 2, 2, dark)
    c.circle(12, 12, 6, steel)
    c.circle(12, 12, 2, CLEAR_PX)
    return 12, 19


def medic(c):
    white, red = X("#f4f6fa"), X("#e8323c")
    c.ellipse(12, 13, 6, 5, white)
    c.rect(6, 13, 12, 6, white)
    c.rect(11, 11, 2, 7, red)
    c.rect(9, 13, 6, 2, red)
    return 12, 19


def dish(c):
    white, dark = X("#d8dce4"), X("#8a939e")
    c.rect(11, 13, 2, 6, dark)
    c.rect(8, 17, 8, 2, dark)
    c.ellipse(12, 9, 8, 4, white)
    c.ellipse(12, 8, 6, 2.5, dark)
    c.line(12, 8, 12, 3, X("#5a6270"))
    c.circle(12, 3, 1.5, X("#ff3a4a"))
    return 12, 19


def octopus(c):
    pink, dark, white = X("#ff7ab0"), X("#c84a80"), X("#ffffff")
    c.ellipse(12, 12, 6.5, 6, pink)
    for x in range(5, 20, 3):
        c.rect(x, 16, 2, 3, pink)                              # tentacles round the brim
        c.px(x, 18, dark)
    for sd in (-1, 1):
        c.circle(12 + sd * 2.5, 11, 1.5, white)
        c.px(12 + sd * 2.5, 11, X("#1a1a1a"))
    c.px(9, 8, X("#ffb0d0"))
    return 12, 19


CLEAR_PX = (0, 0, 0, 0)


# the crowns you find are wearable: a level's three (the same gold, silver and bronze in every level),
# and one special crown hidden on each world's 3D map, themed to that world
CROWN_TIER = [("gold", "Gold", "#ffd23a", "#fff2a0", "#c89a1a"), ("silver", "Silver", "#d0d8e4", "#ffffff", "#8a94a8"),
              ("bronze", "Bronze", "#cc8450", "#f8c8a0", "#8a4a22")]


def _crown_hat(tier):
    _id, _name, body, shine, deep = CROWN_TIER[tier]

    def paint(c):
        b, s_, d = X(body), X(shine), X(deep)
        c.rect(6, 14, 12, 5, b)
        for x in (6, 11, 16):
            c.poly([(x, 15), (x + 1, 8), (x + 2, 15)], b)
            c.px(x + 1, 8, s_)
        c.rect(6, 17, 12, 2, d)
        c.rect(7, 15, 1, 2, s_)
        c.px(9, 16, X("#e2453c"))
        c.px(12, 16, X("#3a8ae0"))
        c.px(15, 16, X("#3fae49"))
        return 12, 19
    return paint


def crown_meadow(c):  # a crown of leaves and daisies
    c.rect(5, 15, 14, 4, X("#3f8a3a"))
    for x in (5, 9, 13, 17):
        c.poly([(x, 16), (x + 1, 10), (x + 3, 16)], X("#5fc04a"))
    for x in (7, 12, 17):
        c.circle(x, 14, 1.8, X("#ffffff"))
        c.px(x, 14, X("#ffd23a"))
    c.rect(5, 18, 14, 1, X("#2a6a2a"))
    return 12, 19


def crown_frost(c):  # icicle spikes
    ice, pale, deep = X("#9ad8ff"), X("#e8f8ff"), X("#4a9ad0")
    c.rect(6, 15, 12, 4, ice)
    for x, top in ((6, 9), (9, 6), (12, 4), (15, 6), (18, 9)):
        c.poly([(x - 1, 15), (x, top), (x + 1, 15)], ice)
        c.px(x, top + 1, pale)
    c.rect(6, 15, 12, 1, pale)
    c.rect(6, 18, 12, 1, deep)
    return 12, 19


def crown_spooky(c):  # bones and a little skull
    bone, shade, gem = X("#efe6d2"), X("#b8ac90"), X("#a86ad8")
    c.rect(5, 15, 14, 4, bone)
    for x in (6, 17):
        c.rect(x, 10, 2, 6, bone)
        c.circle(x + 1, 10, 1.4, bone)
    c.circle(12, 11, 3.2, bone)
    c.px(11, 11, X("#14101c"))
    c.px(13, 11, X("#14101c"))
    c.rect(11, 13, 3, 1, shade)
    c.px(8, 17, gem)
    c.px(16, 17, gem)
    c.rect(5, 18, 14, 1, shade)
    return 12, 19


def crown_roost(c):  # a dragon's horns
    red, dark, horn = X("#c8443a"), X("#8a2a24"), X("#f4e2c0")
    c.rect(6, 14, 12, 5, red)
    c.poly([(6, 15), (3, 7), (5, 8), (8, 14)], horn)
    c.poly([(18, 15), (21, 7), (19, 8), (16, 14)], horn)
    c.poly([(11, 14), (12, 9), (13, 14)], X("#ffd23a"))
    c.rect(6, 17, 12, 2, dark)
    c.px(9, 16, X("#ffd23a"))
    c.px(15, 16, X("#ffd23a"))
    return 12, 19


def crown_west(c):  # leather and a sheriff's star
    leather, dark, gold = X("#a8683a"), X("#6a3a1a"), X("#ffd23a")
    c.rect(5, 14, 14, 5, leather)
    for x in (5, 17):
        c.poly([(x, 15), (x + 1, 10), (x + 2, 15)], leather)
    c.poly([(12, 8), (13, 11), (16, 11), (13.5, 13), (14.5, 16), (12, 14), (9.5, 16), (10.5, 13), (8, 11), (11, 11)], gold)
    c.rect(5, 18, 14, 1, dark)
    return 12, 19


def crown_pirate(c):  # black and gold, a skull and crossbones
    black, gold, white = X("#2a2430"), X("#ffd23a"), X("#efe6d2")
    c.rect(5, 14, 14, 5, black)
    for x in (5, 10, 15):
        c.poly([(x, 15), (x + 2, 9), (x + 4, 15)], black)
        c.px(x + 2, 9, gold)
    c.circle(12, 15, 2.0, white)
    c.px(11, 15, black)
    c.px(13, 15, black)
    c.line(9, 17, 15, 18, white)
    c.line(9, 18, 15, 17, white)
    c.rect(5, 14, 14, 1, gold)
    return 12, 19


def crown_desert(c):  # the pharaoh's: tall, gold and blue
    gold, blue, deep = X("#ffd23a"), X("#3a5ad8"), X("#c89a1a")
    c.poly([(7, 19), (8, 7), (16, 7), (17, 19)], gold)
    for y in (9, 13, 17):
        c.rect(8, y, 8, 2, blue)
    c.circle(12, 6, 1.6, X("#3fae49"))
    c.rect(7, 18, 10, 1, deep)
    return 12, 19


def crown_alien(c):  # green metal and glowing antennae
    metal, dark, glow = X("#7ac8a0"), X("#3a7a5a"), X("#b0ff7a")
    c.rect(6, 14, 12, 5, metal)
    for x in (8, 12, 16):
        c.line(x, 14, x, 8, dark)
        c.circle(x, 7, 1.6, glow)
    c.rect(6, 16, 12, 1, glow)
    c.rect(6, 18, 12, 1, dark)
    return 12, 19


# ---- ten more (after the crowns, so every hat keeps its index) ----

def taco(c):
    c.ellipse(12, 16, 8, 7, X("#f2b84a"))
    c.rect(3, 19, 18, 5, (0, 0, 0, 0))
    for x in range(5, 20, 3):
        c.circle(x, 11 - (3 if 7 < x < 17 else 0), 1.8, X("#5ac84a") if x % 2 else X("#e83a3a"))
    c.ellipse(12, 17, 7, 5.5, X("#ffd06a"))
    c.rect(3, 19, 18, 5, (0, 0, 0, 0))
    for x, y in ((9, 15), (13, 14), (15, 17)):
        c.px(x, y, X("#c8842a"))
    return 12, 19


def cactus(c):
    g, d = X("#4ab85a"), X("#2a8a42")
    c.rect(10, 5, 5, 14, g)
    c.circle(12, 5, 2.4, g)
    c.rect(5, 10, 6, 3, g)
    c.rect(5, 7, 3, 5, g)
    c.rect(15, 12, 5, 3, g)
    c.rect(17, 9, 3, 5, g)
    c.line(12, 5, 12, 18, d)
    for x, y in ((10, 8), (14, 10), (10, 15), (14, 17)):
        c.px(x, y, X("#f0ffd0"))
    c.circle(12, 2.5, 1.7, X("#ff6ab0"))
    return 12, 19


def melon(c):
    c.ellipse(12, 17, 8, 8, X("#2a9a4a"))
    for x in (6, 10, 14, 18):
        c.line(x, 11 if 7 < x < 17 else 14, x, 18, X("#8ae07a"))
    c.rect(3, 19, 18, 5, (0, 0, 0, 0))
    c.rect(4, 17, 16, 2, X("#ff4a6a"))
    for x in (6, 10, 14, 18):
        c.px(x, 17, X("#2a1420"))
    return 12, 19


def rainbow_cloud(c):
    for r, col in ((9, "#ff4a5a"), (7.6, "#ffb03a"), (6.2, "#fff06a"), (4.8, "#5ae07a"), (3.4, "#5a9aff")):
        c.circle(12, 12, r, X(col))
    c.circle(12, 12, 2, (0, 0, 0, 0))
    c.rect(0, 13, 24, 11, (0, 0, 0, 0))
    for x, y, r in ((4, 14, 3), (7, 15, 3), (17, 15, 3), (20, 14, 3), (12, 16, 2.6)):
        c.circle(x, y, r, X("#ffffff"))
    c.rect(3, 17, 18, 1, X("#c8d8f0"))
    return 12, 19


def bee(c):
    c.ellipse(12, 15, 7, 6, X("#ffd23a"))
    c.rect(5, 15, 14, 4, X("#ffd23a"))
    c.rect(5, 12, 14, 2, X("#2a2030"))
    c.rect(5, 16, 14, 2, X("#2a2030"))
    for x, y in ((8, 5), (16, 5)):
        c.line(x + (1 if x < 12 else -1), 10, x, y, X("#2a2030"))
        c.circle(x, y, 1.6, X("#ffd23a"))
    for x in (2, 21):
        c.ellipse(x, 11, 2, 3, X("#d8f0ff"))
    c.rect(0, 19, 24, 5, (0, 0, 0, 0))
    return 12, 19


def donut(c):
    c.ellipse(12, 14, 9, 5, X("#d8a05a"))
    c.ellipse(12, 12.5, 9, 4.5, X("#ff8ac8"))
    c.ellipse(12, 12, 3, 1.5, X("#7a4a2a"))
    for x, y, col in ((5, 12, "#ffffff"), (8, 10, "#6ae0ff"), (16, 10, "#fff06a"), (19, 13, "#ffffff"), (9, 15, "#fff06a"), (15, 15, "#6ae0ff")):
        c.rect(x, y, 2, 1, X(col))
    return 12, 18


def popcorn(c):
    c.poly([(5, 9), (19, 9), (17, 19), (7, 19)], X("#ffffff"))
    for x in (6, 11, 16):
        c.poly([(x, 9), (x + 2.5, 9), (x + 2, 19), (x + 1, 19)], X("#e8303a"))
    for x, y in ((6, 8), (9, 6), (12, 7), (15, 5), (18, 8), (12, 4)):
        c.circle(x, y, 2.1, X("#fff6d0"))
        c.px(x, y, X("#f2c84a"))
    return 12, 19


def shark(c):  # a shark's head, its jaws round the brim and a fin on top
    c.ellipse(12, 15, 9, 6, X("#5a86b8"))
    c.poly([(9, 10), (17, 10), (19, 2), (13, 5)], X("#4a72a0"))
    c.line(14, 7, 18, 4, X("#9ac0e8"))
    c.rect(3, 15, 18, 4, X("#d8404e"))
    for x in range(3, 21, 3):
        c.poly([(x, 15), (x + 2, 15), (x + 1, 17.5)], X("#ffffff"))
    for x in (6, 16):
        c.rect(x, 11, 2, 2, X("#ffffff"))
        c.px(x + 1, 12, X("#14101c"))
    c.rect(0, 19, 24, 5, (0, 0, 0, 0))
    return 12, 19


def present(c):
    c.rect(5, 9, 14, 10, X("#3aa8e8"))
    c.rect(4, 8, 16, 3, X("#6ac8ff"))
    c.rect(11, 8, 3, 11, X("#ffd23a"))
    c.circle(9, 5, 2.6, X("#ffd23a"))
    c.circle(15, 5, 2.6, X("#ffd23a"))
    c.px(9, 5, X("#c8861a"))
    c.px(15, 5, X("#c8861a"))
    c.rect(11, 5, 3, 3, X("#f0b01a"))
    return 12, 19


def sunflower(c):
    import math
    c.rect(11, 14, 2, 5, X("#3a9a4a"))
    c.ellipse(8, 17, 3, 1.4, X("#5ac85a"))
    c.ellipse(16, 17, 3, 1.4, X("#5ac85a"))
    for k in range(10):
        a = k * math.pi / 5
        c.circle(12 + 5.4 * math.cos(a), 8 + 5.4 * math.sin(a), 2.1, X("#ffd23a") if k % 2 else X("#ffb01a"))
    c.circle(12, 8, 4, X("#7a4a20"))
    for x, y in ((11, 7), (13, 7), (12, 9)):
        c.px(x, y, X("#c88a4a"))
    return 12, 19


NEW_HATS = [("taco", "Taco", taco), ("cactus", "Cactus", cactus), ("melon", "Melon Helmet", melon),
            ("rainbow_cloud", "Rainbow Cloud", rainbow_cloud), ("bee", "Bee Beanie", bee), ("donut", "Donut", donut),
            ("popcorn", "Popcorn Bucket", popcorn), ("shark", "Shark Hat", shark), ("present", "Present", present),
            ("sunflower", "Sunflower", sunflower)]


CROWN_WORLDS = [("meadow", "Meadow", crown_meadow), ("frost", "Frost", crown_frost), ("spooky", "Spooky", crown_spooky),
                ("roost", "Dragon's", crown_roost), ("west", "Sheriff's", crown_west), ("pirate", "Pirate King's", crown_pirate),
                ("desert", "Pharaoh's", crown_desert), ("alien", "Zorbian", crown_alien)]


# id: (display name, painter)
HATS = [
    ("cap", "Ball Cap", cap), ("propeller", "Propeller Beanie", propeller), ("crown", "Crown", crown),
    ("party", "Party Hat", party), ("tophat", "Top Hat", tophat), ("cowboy", "Cowboy Hat", cowboy),
    ("tricorn", "Pirate Tricorn", tricorn), ("viking", "Viking Helmet", viking), ("wizard", "Wizard Hat", wizard),
    ("chef", "Chef's Hat", chef), ("halo", "Halo", halo), ("horns", "Devil Horns", horns),
    ("flower", "Flower Crown", flower), ("bow", "Big Bow", bow), ("beanie", "Beanie", beanie),
    ("jester", "Jester Cap", jester), ("nemes", "Pharaoh Headdress", nemes), ("antenna", "Alien Antennae", antenna),
    ("knight", "Knight Helm", knight), ("dragon", "Dragon Horns", dragon), ("pumpkin", "Pumpkin Head", pumpkin),
    ("headband", "Ninja Headband", headband), ("mortarboard", "Graduation Cap", mortarboard),
    ("sombrero", "Sombrero", sombrero),
    # (added later: appended, so the hats above keep their indices)
    ("duck", "Rubber Duck", duck), ("cone", "Traffic Cone", cone), ("fishbowl", "Fishbowl Helmet", fishbowl),
    ("mini_ufo", "Tiny UFO", mini_ufo), ("banana", "Banana", banana), ("gold_crown", "Golden Crown", gold_crown),
    ("santa", "Santa Hat", santa), ("bunny", "Bunny Ears", bunny), ("cat", "Cat Ears", cat),
    ("mushroom", "Mushroom Cap", mushroom), ("beret", "Beret", beret), ("fez", "Fez", fez),
    ("hardhat", "Hard Hat", hardhat), ("witch", "Witch Hat", witch), ("unicorn", "Unicorn Horn", unicorn),
    ("raincloud", "Rain Cloud", raincloud), ("cake", "Birthday Cake", cake), ("nest", "Bird's Nest", nest),
    ("sprout", "Sprout", sprout), ("headphones", "Headphones", headphones), ("tiara", "Tiara", tiara),
    ("laurel", "Laurel Wreath", laurel), ("samurai", "Samurai Helmet", samurai), ("frog", "Frog Hat", frog),
    ("bucket", "Bucket Hat", bucket), ("egg", "Eggshell", egg),
    ("bowler", "Bowler Hat", bowler), ("sailor", "Sailor Hat", sailor), ("police", "Police Cap", police),
    ("firefighter", "Fire Helmet", firefighter), ("detective", "Detective Hat", detective),
    ("pineapple", "Pineapple", pineapple), ("lampshade", "Lampshade", lampshade), ("plunger", "Plunger", plunger),
    ("dino", "Dino Hood", dino), ("ice_cream", "Ice Cream", ice_cream),
    ("bandana", "Bandana", bandana), ("aviator", "Aviator Cap", aviator), ("flower_pot", "Flower Pot", flower_pot),
    ("snail", "Snail Shell", snail), ("mohawk", "Punk Mohawk", mohawk), ("rice_hat", "Straw Hat", rice_hat),
    ("crab", "Crab", crab), ("bulb", "Bright Idea", bulb), ("trophy", "Trophy", trophy), ("octopus", "Octopus", octopus),
    # (bots: the achievements' hats)
    ("robot", "Robot Head", robot), ("visor", "Killer Visor", visor), ("windup", "Wind-Up Key", windup),
    ("clown", "Clown Wig", clown), ("tinfoil", "Tinfoil Hat", tinfoil), ("toaster", "Toaster", toaster),
    ("floppy", "Floppy Disk", floppy), ("gear", "Big Gear", gear), ("medic", "Medic Cap", medic),
    ("dish", "Satellite Dish", dish),
]
# (the crown hats, last: the three in every level, then each world's own; Session.crown_hats / the maps' secret_hat)
for _t, (_tid, _tname, *_rest) in enumerate(CROWN_TIER):
    HATS.append((f"crown_{_tid}", f"{_tname} Crown", _crown_hat(_t)))
for _w, _wname, _paint in CROWN_WORLDS:
    HATS.append((f"crown_{_w}", f"{_wname} Crown", _paint))
HATS.extend(NEW_HATS)


def build(out, canvas_cls, hexc):
    global C, X
    C, X = canvas_cls, hexc
    strip = Image.new("RGBA", (W * len(HATS), H))
    anchors = []
    for i, (_id, _name, paint) in enumerate(HATS):
        c = _cv()
        ax, ay = paint(c)
        c.outline(X("#14101c"))
        strip.paste(c.image(1), (i * W, 0))
        anchors.append([ax, ay])
    path = os.path.join(out, "hats.png")
    strip.save(path)
    print(f"hats: {len(HATS)}")
    return {"path": "res://assets/gen/hats.png", "w": W, "h": H, "ids": [h[0] for h in HATS],
            "names": [h[1] for h in HATS], "anchors": anchors}
