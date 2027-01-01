"""Ink-style versions of everything else made by make_sprites.py: projectiles, hazards,
pickups, power-ups, props, NPCs, followers and mounts.

Same rules as ink_enemies.py: sizes in old-grid units (atlas px / 2), same frame order.
Our own designs. Things that used to borrow a famous platformer's look were redesigned:
  item_box  -> a rune-carved offering crate      pswitch  -> a sigil stone button
  power_star -> a sun-charm amulet               power_fire_flower -> an ember lantern-bloom
  power_1up -> a heart vial                      goal / goal_red -> a carved totem with a banner
  checkpoint -> a lantern post with a banner     follower "mushroom" top -> a brown speckled cap
Nothing here gets the red cursed brand: that mark means "enemy".
"""
import math
import random

from inkstyle import Sprite, mix, union

DET = dict(ink=False, outline=False, halftone=False, rim=False, shade=False)
SOFT = dict(halftone=False)
GOLD = "#f2c84b"
BONE = "#ece4d4"
WOOD = "#8a5a34"
IRON = "#5a6078"


def sp(w, h, **kw):
    return Sprite(w, h, **kw)


def star4(s, x, y, r, col=GOLD, thin=0.3):
    s.part(s.poly([(x, y - r), (x + r * thin, y - r * thin), (x + r, y), (x + r * thin, y + r * thin), (x, y + r),
                   (x - r * thin, y + r * thin), (x - r, y), (x - r * thin, y - r * thin)]), col, **SOFT)


# ============================================================================ projectiles (balls 10x10)

def _ball(kind):
    def fn(f):
        s = sp(10, 10, outer_ink=0.7, inner_ink=0.4)
        rot = f * 0.9
        if kind == "rock":
            s.part(s.blob(5, 5.2, 3.8, 3.4, seed=1 + f, rot=rot), "#8a8296")
            s.stroke([(3.6, 4.0), (5.0, 5.0)], 0.35, 0.2, "#3a3448")
        elif kind == "snowball":
            s.part(s.blob(5, 5, 3.8, 3.8, seed=2), "#eef4fa")
            s.part(s.blob(4 + f * 0.6, 4, 0.7, 0.6, seed=3), "#bfd8ec", **DET)
        elif kind == "fire":
            s.glow(5, 5, 7, "#ff7a2a", 0.6)
            s.part(s.blob(5, 5, 3.6, 3.6, seed=4), "#ff8a2a", ink=False, outline=False, halftone=False)
            s.part(s.blob(4.6, 4.6, 2.0 + f * 0.3, 2.0, seed=5), "#ffd23a", **DET)
            s.part(s.blob(4.4, 4.4, 0.9, 0.9, seed=6), "#fff1c8", **DET)
        elif kind == "bone":
            a = rot
            dx, dy = math.cos(a) * 2.8, math.sin(a) * 2.8
            s.part(union(s.tube([(5 - dx, 5 - dy), (5 + dx, 5 + dy)], 1.4),
                         s.blob(5 - dx * 1.2, 5 - dy * 1.2, 1.3, 1.3, seed=7), s.blob(5 + dx * 1.2, 5 + dy * 1.2, 1.3, 1.3, seed=8)),
                   BONE, **SOFT)
        elif kind == "pellet":
            s.part(s.blob(5, 5, 2.4, 2.0, seed=9), "#f2a03a")
            s.part(s.blob(4.4, 4.4, 0.7, 0.5, seed=10), "#fff1c8", **DET)
        elif kind == "cannonball":
            s.part(s.blob(5, 5, 3.9, 3.9, seed=11), "#3a3a4a")
            s.gloss(3.8, 3.6, 1.0, 0.6)
        elif kind == "egg":
            s.part(s.blob(5, 5.2, 3.2, 4.0, seed=13, rot=rot * 0.3), "#f4e6c8")
            s.gloss(4.0, 3.8, 0.9, 1.2)
        elif kind == "venom":
            s.glow(5, 5, 6, "#a8f04a", 0.45)
            s.part(s.drop(5, 1.4 + f * 0.4, 4.4, 7.2, seed=12), "#8ad83a")
            s.gloss(4.0, 5.2, 0.8, 0.5)
        return s
    return fn


def laser(f):  # 20x8, faces right
    s = sp(20, 8, outer_ink=0.6)
    s.glow(14, 4, 8, "#7fff8a", 0.6)
    s.part(s.blob(11, 4, 8.4, 1.8 + f * 0.3, seed=13), "#6af07a", ink=True, halftone=False, rim=False)
    s.part(s.blob(12, 4, 6.0, 0.7, seed=14), "#eaffea", **DET)
    return s


def dodgeball(f):
    s = sp(16, 16)
    s.part(s.blob(8, 8, 6.4, 6.4, seed=15), "#d8484a")
    a = f * 0.8
    s.stroke([(8 + math.cos(a) * 6, 8 + math.sin(a) * 6), (8 + math.cos(a + 3.0) * 6, 8 + math.sin(a + 3.0) * 6)],
             0.5, 0.5, "#8a2030")
    s.gloss(5.6, 5.2, 1.6, 0.8)
    return s


def ember(f):  # a living flame
    s = sp(16, 18)
    s.glow(8, 11, 13, "#ff7a2a", 0.55)
    flick = 0.8 if f else -0.8
    s.part(union(s.blob(8, 12, 5.6, 5.0, seed=16), s.poly([(3.4, 11), (6 + flick, 1.6), (9.4, 9), (11 - flick, 3.0), (12.6, 11)])),
           "#ff8a2a", rim=False)
    s.part(union(s.blob(8, 13, 3.4, 3.0, seed=17), s.poly([(5.4, 12), (8 + flick * 0.6, 5.4), (10.6, 12)])), "#ffd23a",
           **DET)
    s.eye(6.6, 12.0, 0.7, 0.9)
    s.eye(9.6, 12.0, 0.7, 0.9)
    return s


def sun_disc(f):
    s = sp(16, 16)
    s.glow(8, 8, 12, GOLD, 0.5)
    s.part(s.spikes(8, 8, 4.0, 7.4, 8, a0=f * 0.4, a1=f * 0.4 + math.tau, seed=18), GOLD, **SOFT)
    s.part(s.blob(8, 8, 4.2, 4.2, seed=19), "#f2a83a")
    s.part(s.blob(8, 8, 1.8, 1.8, seed=20), "#fff1c8", **DET)
    return s


def hammer_shot(f):
    s = sp(16, 16)
    s.part(s.tube([(5, 13), (9.6, 6.4)], 1.4), WOOD, **SOFT)
    s.part(s.poly([(6.6, 2.6), (13.6, 6.6), (11.6, 10.0), (4.8, 6.0)]), IRON)
    return s


def arrow(f):  # 22x7, faces right
    s = sp(22, 7, outer_ink=0.55, inner_ink=0.3)
    s.part(s.tube([(3, 3.5), (17, 3.5)], 0.9), WOOD, **SOFT)
    s.part(s.poly([(16.4, 1.4), (21.2, 3.5), (16.4, 5.6)]), "#c8ccd8", **SOFT)
    for dy in (-1, 1):
        s.part(s.poly([(1.0, 3.5 + dy * 2.4), (5.4, 3.5), (3.4, 3.5)]), "#e6dcc8", **SOFT)
    return s


# ============================================================================ hazards / blocks

def geyser(f):  # 32x12: idle, rumble, blast
    s = sp(32, 12)
    rock = "#6a5a50"
    s.part(s.blob(16, 9.6, 14.4, 4.6, seed=21, flat_bottom=11.4), rock)
    s.part(s.blob(16, 7.2, 5.6, 1.6, seed=22), "#2a1a14", **DET)
    if f >= 1:
        hot = "#ff8a2a" if f == 2 else "#c8582a"
        s.glow(16, 7, 10 if f == 2 else 6, hot, 0.7)
        s.part(s.blob(16, 7.2, 4.4, 1.1, seed=23), hot, **DET)
        for x in (8.0, 24.0):
            s.stroke([(x, 9.0), (x + 2.0, 7.0)], 0.4, 0.2, hot)
    for x in (5, 27):
        s.part(s.blob(x, 9.0, 1.4, 1.0, seed=x), mix(rock, BONE, 0.3), **DET)
    return s


def quake_slab(f):  # 64x32, 0 top piece (warning chevrons), 1 middle, 2 bottom
    s = sp(64, 32, outer_ink=1.1)
    stone = "#8a8aa0"
    s.part(s.poly([(1.6, 1.6), (62.4, 1.6), (62.4, 30.4), (1.6, 30.4)]), stone, depth=0.18)
    line = mix(stone, "#1f1420", 0.55)
    if f == 0:
        for x in (20, 44):
            for dy in (0, 7):
                s.part(s.poly([(x - 7, 6 + dy), (x, 12 + dy), (x + 7, 6 + dy), (x + 7, 9 + dy), (x, 15 + dy), (x - 7, 9 + dy)]),
                       "#f2a83a", halftone=False)
    else:
        rng = random.Random(f)
        for _ in range(3):
            x = rng.uniform(8, 56)
            s.stroke([(x, 4), (x + rng.uniform(-5, 5), 14), (x + rng.uniform(-4, 4), 28)], 0.6, 0.3, line)
    for x in (6, 58):
        s.part(s.blob(x, 6 if f == 0 else 26, 1.4, 1.4, seed=x), IRON, **DET)
    return s


def saw(f):
    s = sp(30, 30)
    a0 = f * 0.35
    s.part(s.spikes(15, 15, 10.6, 14.4, 14, a0=a0, a1=a0 + math.tau, seed=24, jitter=0.02), "#c8ccd8", **SOFT)
    s.part(s.blob(15, 15, 11.2, 11.2, seed=25), "#a8acb8")
    for i in range(3):
        a = a0 + i * math.tau / 3
        s.part(s.blob(15 + math.cos(a) * 6, 15 + math.sin(a) * 6, 1.6, 1.6, seed=26 + i), "#4a4f66", **DET)
    s.part(s.blob(15, 15, 3.0, 3.0, seed=29), IRON)
    s.part(s.blob(15, 15, 1.0, 1.0, seed=30), "#1f1420", **DET)
    return s


def fan(f):  # 32x14 spin 0..2
    s = sp(32, 14)
    s.part(s.poly([(1.4, 6.0), (30.6, 6.0), (30.0, 12.6), (2.0, 12.6)]), IRON)
    for i in range(7):
        x = 4.6 + i * 3.8 + (f * 1.2) % 3.8
        s.stroke([(x, 7.0), (x - 1.4, 11.6)], 0.8, 0.8, "#c8ccd8")
    s.part(s.poly([(1.0, 4.4), (31.0, 4.4), (31.0, 6.6), (1.0, 6.6)]), "#7a8296", halftone=False)
    s.part(s.blob(16, 5.4, 1.4, 0.9, seed=31), "#7fe0ff" if f % 2 else "#4a6a8a", **DET)
    return s


def bumper(f):
    s = sp(28, 28)
    big = f == 1
    r = 12.4 if big else 11.0
    if big:
        s.glow(14, 14, 22, "#ff7ad8", 0.4)
    s.part(s.blob(14, 14, r, r, seed=32), "#6e3a8a")
    s.part(s.blob(14, 14, r * 0.66, r * 0.66, seed=33), "#ff7ad8" if big else "#c84a98")
    s.part(s.spikes(14, 14, r * 0.3, r * 0.55, 6, seed=34), "#fff1c8" if big else "#ffb4e0", **DET)
    s.gloss(10, 8.6, 2.6, 1.0)
    return s


def spring(f):  # idle (compressed), boing (extended)
    s = sp(18, 18)
    top = 9.0 if f == 0 else 2.6
    n = 3 if f == 0 else 5
    for i in range(n):
        y = 16.4 - (16.4 - top - 1.6) * (i + 0.5) / n
        s.stroke([(4.0, y + 0.8), (14.0, y - 0.8)], 1.0, 1.0, "#a8acb8")
    s.part(s.blob(9, 16.6, 7.6, 1.4, seed=35, flat_bottom=17.6), IRON)
    s.part(s.blob(9, top, 8.0, 2.0, seed=36), "#c85a3a")
    s.part(s.blob(9, top - 0.6, 5.0, 0.6, seed=37), "#f2a083", **DET)
    return s


def plate(f):  # 32x8 pressure plate: up, down
    s = sp(32, 8, outer_ink=0.7)
    s.part(s.poly([(0.6, 6.0), (31.4, 6.0), (31.4, 7.6), (0.6, 7.6)]), IRON, halftone=False)
    y = 2.4 if f == 0 else 4.6
    s.part(s.poly([(3.0, y), (29.0, y), (29.6, 6.2), (2.4, 6.2)]), "#8a8aa0", halftone=False)
    s.part(s.blob(16, (y + 6.2) / 2, 1.6, 0.8, seed=38), "#7fe0ff" if f else "#4a6a8a", **DET)
    if f:
        s.glow(16, 5, 6, "#7fe0ff", 0.4)
    return s


def lever(f):
    s = sp(18, 18)
    a = -0.6 if f == 0 else 0.6
    tip = (9 + math.sin(a) * 9, 13 - math.cos(a) * 9)
    s.part(s.tube([(9, 13), tip], 1.2), WOOD, **SOFT)
    s.part(s.blob(tip[0], tip[1], 1.8, 1.8, seed=39), "#7fe0ff" if f else "#c8584a")
    s.part(s.blob(9, 15, 6.6, 2.6, seed=40, flat_bottom=17.4), IRON)
    return s


def item_box(f):  # 26x26: spin0, spin1, empty -- a rune-carved offering crate
    s = sp(26, 26, outer_ink=1.05)
    if f == 2:
        s.part(s.poly([(1.8, 1.8), (24.2, 1.8), (24.2, 24.2), (1.8, 24.2)]), "#5a4a40", depth=0.2)
        s.stroke([(6, 6), (11, 12), (9, 18)], 0.5, 0.3, "#2a1a14")
        s.stroke([(18, 5), (15, 11)], 0.5, 0.3, "#2a1a14")
        return s
    s.part(s.poly([(1.8, 1.8), (24.2, 1.8), (24.2, 24.2), (1.8, 24.2)]), "#a8743a", depth=0.2)
    for y in (8.0, 16.0):
        s.stroke([(3.0, y), (23.0, y)], 0.4, 0.4, mix("#a8743a", "#1f1420", 0.5))
    for x, y in ((4, 4), (22, 4), (4, 22), (22, 22)):
        s.part(s.blob(x, y, 1.0, 1.0, seed=x * y), IRON, **DET)
    glowc = "#7fe0ff"
    s.glow(13, 13, 14 if f == 0 else 10, glowc, 0.55 if f == 0 else 0.35)
    # the sigil: an eye in a diamond
    s.part(s.poly([(13, 5.4), (20.4, 13), (13, 20.6), (5.6, 13)]), "#2a3a5a", **SOFT)
    s.part(s.blob(13, 13, 4.4, 2.4, seed=41), glowc, **DET)
    s.part(s.blob(13, 13, 1.4, 1.8, seed=42), "#1f1420", **DET)
    return s


def gift(f):
    s = sp(22, 22)
    cloth, tie = "#4a7ac8", GOLD
    if f == 0:
        s.part(s.blob(11, 13.6, 8.6, 7.4, seed=43, flat_bottom=20.6), cloth)
        s.part(s.tube([(11, 6.6), (11, 20.4)], 1.4), tie, **SOFT)
        s.part(s.blob(8.0, 5.8, 2.6, 1.8, seed=44, rot=0.4), tie)
        s.part(s.blob(14.0, 5.8, 2.6, 1.8, seed=45, rot=-0.4), tie)
    else:
        s.part(s.blob(11, 16.4, 9.4, 4.4, seed=46, flat_bottom=20.6), cloth)
        s.glow(11, 11, 12, GOLD, 0.6)
        for x, y in ((6.0, 6.0), (11.0, 2.6), (16.0, 6.0)):
            star4(s, x, y, 1.8)
    return s


def pswitch(f):  # 24x22 -- a sigil stone button: up, down
    s = sp(24, 22)
    s.part(s.blob(12, 19.6, 10.4, 1.8, seed=47, flat_bottom=21.4), IRON)
    if f == 0:
        s.part(s.blob(12, 12.4, 8.6, 6.6, seed=48, flat_bottom=18.6), "#6a7aa0")
        s.glow(12, 11.6, 10, "#c86aff", 0.4)
        s.part(s.poly([(9, 8.4), (15, 8.4), (12, 11.6)]), "#e0b8ff", **DET)   # hourglass sigil
        s.part(s.poly([(9, 14.8), (15, 14.8), (12, 11.6)]), "#e0b8ff", **DET)
    else:
        s.part(s.blob(12, 17.6, 9.6, 2.4, seed=49, flat_bottom=19.4), "#4a5470")
    return s


def cage(f):  # 28x30: closed, broken
    s = sp(28, 30)
    s.part(s.blob(14, 27.6, 12.6, 2.0, seed=50, flat_bottom=29.4), IRON)
    if f == 0:
        s.part(s.blob(14, 4.6, 10.4, 3.4, seed=51), IRON)
        for x in (5.0, 9.5, 14.0, 18.5, 23.0):
            s.part(s.tube([(x, 5.0), (x, 26.6)], 1.0), "#7a8296", **SOFT)
        s.part(s.blob(14, 16, 2.4, 2.8, seed=52), GOLD)
        s.part(s.blob(14, 16.4, 0.6, 1.0, seed=53), "#1f1420", **DET)
    else:
        for x, lean in ((5.0, -2.0), (9.5, -0.6), (18.5, 1.2), (23.0, 2.6)):
            s.part(s.tube([(x, 26.6), (x + lean, 17.0)], 1.0), "#7a8296", **SOFT)
        s.part(s.blob(21, 24.0, 6.0, 2.4, seed=54, rot=0.4), IRON)
    return s


def sign(f):
    s = sp(22, 22)
    s.part(s.tube([(11, 12), (11, 21.4)], 2.0), "#6a4a34", **SOFT)
    s.part(s.poly([(2.0, 3.0), (20.0, 2.4), (20.6, 12.4), (2.4, 13.0)]), WOOD, depth=0.25)
    for y in (5.8, 8.6):
        s.stroke([(5.0, y), (16.6, y - 0.2)], 0.5, 0.4, mix(WOOD, "#1f1420", 0.6))
    return s


def target(f):  # 28x34: idle, hit
    s = sp(28, 34)
    s.part(s.tube([(14, 22), (14, 33.4)], 2.4), "#6a4a34", **SOFT)
    rings = ("#ece4d4", "#c8443a", "#ece4d4", "#c8443a")
    for i, c in enumerate(rings):
        r = 12 - i * 3
        s.part(s.blob(14, 13, r, r, seed=55 + i), c, ink=i == 0, outline=i == 0, halftone=False, rim=i == 0)
    s.part(s.blob(14, 13, 1.6, 1.6, seed=60), GOLD, **DET)
    if f:
        s.part(s.tube([(14, 13), (24, 6)], 0.9), WOOD, **SOFT)
        for d in (-1, 1):
            s.part(s.poly([(24, 6), (27, 3 + d * 1.6), (25.6, 6.4)]), BONE, **SOFT)
        star4(s, 7, 6, 2.0)
    return s


def _coin(body=GOLD, mid="#f2a83a", shine="#fff1c8"):
    def fn(f):  # 12x12, spin: face, 3/4, edge, 3/4
        s = sp(12, 12, outer_ink=0.7, inner_ink=0.4)
        w = (4.6, 3.0, 0.9, 3.0)[f]
        s.part(s.blob(6, 6, w, 4.8, seed=61), body, depth=0.3)
        if f != 2:
            s.part(s.blob(6, 6, w * 0.55, 2.6, seed=62), mid, **DET)
            s.part(s.poly([(6, 4.0), (6 + w * 0.22, 6), (6, 8.0), (6 - w * 0.22, 6)]), shine, **DET)
        return s
    return fn


coin = _coin()
# the other coin looks (make_sprites.COIN_LOOKS): body, its middle, its shine
COIN_INK = {"coin_silver": ("#c8d2e0", "#a4b0c4", "#ffffff"), "coin_bronze": ("#c8804a", "#a8602e", "#f8d0a8"),
            "coin_red": ("#e2453c", "#b8282a", "#ffd0c8"), "coin_blue": ("#4a96ea", "#2a6ac8", "#d8ecff"),
            "coin_green": ("#4cc058", "#2a8a3a", "#d8ffc8")}


def coin_ghost(f):  # a blue coin's empty outline: a pale dashed ring over a faint see-through face
    s = sp(12, 12, outer_ink=0.0, inner_ink=0.0)
    s.part(s.blob(6, 6, 4.4, 4.6, seed=61), "#9ad0ff", alpha=60 if f == 0 else 40, **DET)
    for i in range(10):
        a0 = i * math.tau / 10
        pts = [(6 + math.cos(a0 + k * 0.1) * 4.7, 6 + math.sin(a0 + k * 0.1) * 4.9) for k in range(4)]
        s.stroke(pts, 0.55, 0.55, "#d8ecff" if f == 0 else "#9ad0ff")
    return s


CROWN_INK = [("#f2b632", "#fff1c8", "#d8902a"), ("#c8d2e0", "#ffffff", "#8a96aa"), ("#c8804a", "#f8d0a8", "#9a5a2a"),
             ("#4cc058", "#d8ffc8", "#2a8a3a")]  # (4: the green crown)
CROWN_GEMS = ["#e2453c", "#3a8ae0", "#3fae49"]


def _crown(tier):
    """The crowns that replaced the medals (the sheets keep the names): 22x22, spinning."""
    body, shine, deep = CROWN_INK[tier]

    def fn(f):
        s = sp(22, 22)
        wk = (1.0, 0.62, 0.16, 0.62)[f]
        cx = 11

        def X(dx):
            return cx + dx * wk
        s.glow(11, 12, 15, body, 0.3)
        if wk > 0.3:
            s.part(s.poly([(X(-8), 18.5), (X(-8.4), 8.4), (X(-4.6), 12.4), (X(0), 4.2), (X(4.6), 12.4), (X(8.4), 8.4),
                           (X(8), 18.5)]), body, depth=0.3)
            s.part(s.poly([(X(-8), 15.2), (X(8), 15.2), (X(8), 18.5), (X(-8), 18.5)]), deep, **DET)
            for k, dx in enumerate((-5, 0, 5)):
                s.part(s.blob(X(dx), 16.8, 1.3 * max(wk, 0.5), 1.2, seed=70 + k), CROWN_GEMS[k], **DET)
            for dx, top in ((-8.4, 8.4), (0, 4.2), (8.4, 8.4)):
                s.part(s.blob(X(dx), top, 1.4, 1.4, seed=74), shine, **DET)
        else:
            s.part(s.poly([(10, 5), (12, 5), (12, 18.5), (10, 18.5)]), body)
        return s
    return fn


def medal(f):  # (kept for anything that still asks for it: the gold crown)
    return _crown(0)(f)


SEED_INK = [("acorn", "#c8843a", "#7a4a20"), ("pinecone", "#9a6a44", "#5a3a22"), ("pip", "#ff9a2a", "#c8641a"),
            ("ember", "#e2453c", "#ffd23a"), ("cactus", "#7ac85a", "#3f8a3a"), ("coconut", "#8a5a3a", "#f4ead8"),
            ("date", "#b0642a", "#6a3a18"), ("spore", "#b07aff", "#e8d4ff")]


def _seed(k):
    """A seed with a face and a sprouting leaf (make_sprites.SEED_KINDS): idle0, idle1, squash, stretch."""
    name, body, det = SEED_INK[k]

    def fn(f):
        s = sp(16, 18, outer_ink=0.85, inner_ink=0.45)
        sq = 1 if f == 2 else (-1 if f == 3 else 0)
        rx = 5.2 + (0.9 if sq > 0 else 0) - (0.4 if sq < 0 else 0)
        ry = 4.8 - (0.9 if sq > 0 else 0) + (0.9 if sq < 0 else 0) + (0.8 if name in ("date", "spore") else 0)
        cy = 16.4 - ry + (0.6 if f == 1 else 0)
        top = cy - ry
        if name == "spore":
            s.glow(8, cy, 9, det, 0.5)
        if name == "ember":
            s.glow(8, cy, 8, det, 0.4)
        s.part(s.stroke_path([(8, top + 0.6), (8.2, top - 3.2)], 0.5) if hasattr(s, "stroke_path") else s.tube([(8, top + 0.6), (8.2, top - 3.2)], 0.5), "#2f7d25", **SOFT)
        s.part(s.blob(10.2, top - 3.4, 2.2, 1.1, seed=81), "#4caf3a", **SOFT)
        s.part(s.blob(6.0, top - 2.4, 1.6, 0.9, seed=82), "#5fc04a", **SOFT)
        s.part(s.blob(8, cy, rx, ry, seed=83 + k, flat_bottom=None if sq < 0 else 16.6), body)
        if name == "acorn":
            s.part(s.blob(8, top + 1.2, rx + 0.8, 2.2, seed=90), det)
        elif name == "pinecone":
            for yy in (top + 2.6, top + 4.8, top + 7.0):
                s.part(s.poly([(4.2, yy), (11.8, yy), (11.0, yy + 0.8), (5.0, yy + 0.8)]), det, **DET)
        elif name == "pip":
            for dx in (-2, 2):
                s.part(s.poly([(8 + dx - 0.3, top + 1), (8 + dx + 0.3, top + 1), (8 + dx + 0.3, cy + ry - 1), (8 + dx - 0.3, cy + ry - 1)]), det, **DET)
        elif name == "ember":
            s.part(s.blob(8, cy - 0.8, rx - 2, ry - 2, seed=91), det, **DET)
        elif name == "cactus":
            for dx, dy in ((-5, -1), (5, -1), (-4, 3), (4, 3)):
                s.part(s.blob(8 + dx, cy + dy, 0.5, 0.5, seed=92), "#ffffff", **DET)
        elif name == "coconut":
            s.part(s.blob(8, cy + 1.2, 3.0, 2.4, seed=93), det, **DET)
        elif name == "spore":
            for dx, dy in ((-3, -2), (3, 0), (0, 3)):
                s.part(s.blob(8 + dx, cy + dy, 0.9, 0.9, seed=94), det, **DET)
        ey = cy - 0.4
        for side in (-1, 1):
            s.eye(8 + side * 2.2, ey, 0.7, 0.9, look=0.0)
            s.part(s.blob(8 + side * 3.2, ey + 1.6, 0.8, 0.5, seed=95), "#ff9aa0", alpha=200, **DET)
        s.stroke([(7.3, ey + 1.6), (8, ey + 2.0), (8.7, ey + 1.6)], 0.3, 0.25)
        return s
    return fn


def checkpoint(f):  # 18x50 -- a lantern post with a banner: off, on
    s = sp(18, 50)
    s.part(s.tube([(5, 6), (5, 49.4)], 1.8), "#6a4a34", **SOFT)
    s.part(s.blob(5, 48.6, 3.6, 1.2, seed=66), "#4a3226")
    on = f == 1
    ban = "#4caf6a" if on else "#8a8296"
    pts = [(6, 8), (16.6, 9.4), (13.0, 14.0), (16.6, 18.6), (6, 20)] if on else [(6, 8), (12.0, 9.0), (10.4, 16.0), (12.0, 23.0), (6, 21)]
    s.part(s.poly(pts), ban, halftone=False)
    s.part(s.blob(5, 4.4, 2.4, 2.8, seed=67), IRON)
    if on:
        s.glow(5, 4.6, 9, GOLD, 0.8)
        s.part(s.blob(5, 4.6, 1.2, 1.6, seed=68), "#fff1c8", **DET)
    return s


def _goal(color):
    def fn(f):  # 36x120, wave 0/1 -- a carved totem with a swallow-tailed banner and a lantern
        s = sp(36, 120, outer_ink=1.2)
        s.part(s.tube([(8, 10), (8, 119.4)], 3.0), "#6a4a34", **SOFT)
        for y in (40, 70, 100):
            s.part(s.blob(8, y, 3.6, 2.6, seed=y), WOOD)
            s.stroke([(6.0, y), (10.0, y)], 0.4, 0.3, "#2a1a14")
        s.part(s.blob(8, 118.6, 6.0, 1.6, seed=69), "#4a3226")
        w = 1.6 if f else -1.6
        s.part(s.poly([(10, 14), (34.0, 16 + w), (26.0, 25), (34.0, 34 - w), (10, 36)]), color, depth=0.25)
        s.part(s.blob(19, 25, 3.0, 3.0, seed=70), mix(color, "#fff1c8", 0.5), **DET)
        s.part(s.blob(8, 6.0, 3.4, 4.0, seed=71), IRON)
        s.glow(8, 6.4, 14, GOLD, 0.8)
        s.part(s.blob(8, 6.4, 1.8, 2.4, seed=72), "#fff1c8", **DET)
        return s
    return fn


def poof(f):  # 24x24, 4 frames expanding and thinning
    s = sp(24, 24, outer_ink=0.7, inner_ink=0.4)
    t = f / 3
    alpha = int(255 * (1 - t * 0.7))
    for i in range(6):
        a = i * math.tau / 6 + f * 0.3
        r = 3 + t * 6
        s.part(s.blob(12 + math.cos(a) * r, 12 + math.sin(a) * r, 3.4 - t * 1.4, 3.4 - t * 1.4, seed=73 + i), "#f4eef2",
               alpha=alpha, halftone=False, ink=False, outline=f == 0)
    if f == 0:
        s.part(s.blob(12, 12, 4.6, 4.6, seed=80), "#ffffff", alpha=alpha, halftone=False)
    return s


def sparkle(f):
    s = sp(14, 14, outer_ink=0.5)
    r = (2.6, 5.4, 4.0)[f]
    s.glow(7, 7, r * 2, GOLD, 0.5)
    star4(s, 7, 7, r, "#fff1c8", 0.22)
    return s


def bubble(f):  # 40x40, the floating rescue bubble (translucent)
    s = sp(40, 40, outer_ink=0.7)
    s.part(s.blob(20, 20, 18, 18, seed=81), "#bfe8ff", alpha=95, halftone=False, rim=True)
    s.gloss(12.6, 11.6, 4.6, 2.2)
    s.part(s.blob(28, 28, 1.6, 1.2, seed=82), "#ffffff", alpha=180, **DET)
    return s


# ============================================================================ power-ups (18x18, glow 0/1)

def _power(draw, glow_col=GOLD):
    def fn(f):
        s = sp(18, 18, outer_ink=0.85)
        if f:
            s.glow(9, 9, 16, glow_col, 0.45)
        draw(s, f)
        return s
    return fn


def _boot(s, x, y, col, flip=1):
    s.part(s.poly([(x - 2.6 * flip, y - 5), (x + 1.4 * flip, y - 5), (x + 1.4 * flip, y), (x + 4.6 * flip, y + 0.6),
                   (x + 4.6 * flip, y + 2.6), (x - 2.6 * flip, y + 2.6)]), col)


def p_speed(s, f):
    _boot(s, 8, 12, "#4a8ac8")
    for i, y in enumerate((6.0, 9.0, 12.0)):
        s.stroke([(14.0 - i, y), (17.0, y - 0.4)], 0.5, 0.2, "#bfe8ff")
    s.part(s.poly([(5.4, 7.0), (2.0, 4.4), (5.6, 5.0)]), BONE, **SOFT)


def p_jump(s, f):
    s.part(s.poly([(4, 4), (14, 4), (14, 8), (4, 8)]), "#e8483a")  # (red, springs and all, as its 3D model and pixel sheet)
    for i in range(3):
        y = 9.6 + i * 2.2
        s.stroke([(5, y), (13, y + 1.0)], 0.9, 0.9, "#d8382c")
    s.part(s.blob(9, 16.0, 5.6, 1.2, seed=90), IRON)


def p_triple(s, f):
    for i, (x, a) in enumerate(((6, -0.3), (9, 0.0), (12, 0.3))):
        s.part(s.blob(x, 9, 1.8, 6.0, seed=91 + i, rot=a), ("#a87ad8", "#c89aff", "#8a5ac8")[i])
        s.stroke([(x - 0.2, 4.0), (x + 0.3, 15.0)], 0.3, 0.2, "#3a2244")


def p_star(s, f):  # sun-charm amulet
    s.part(s.tube([(4, 2.0), (9, 6.0), (14, 2.0)], 0.6), "#6a4a34", **SOFT)
    s.part(s.spikes(9, 10.6, 3.4, 7.0, 8, seed=93), GOLD, **SOFT)
    s.part(s.blob(9, 10.6, 4.0, 4.0, seed=94), "#f2a83a")
    s.part(s.blob(9, 10.6, 1.6, 1.6, seed=95), "#fff1c8", **DET)


def p_1up(s, f):  # heart vial
    s.part(s.tube([(9, 2.0), (9, 4.4)], 2.4), "#c8a07a", **SOFT)
    heart = union(s.blob(6.4, 9.0, 3.6, 3.4, seed=96), s.blob(11.6, 9.0, 3.6, 3.4, seed=97),
                  s.poly([(3.0, 10.0), (15.0, 10.0), (9, 16.6)]))
    s.part(heart, "#4caf6a")
    s.part(s.blob(9, 11, 3.0, 2.4, seed=98), "#a8f0a8", **DET)
    s.gloss(6.0, 7.6, 1.2, 0.6)


def p_wings(s, f):
    up = -1.4 if f else 0.0
    for side in (-1, 1):
        s.part(s.poly([(9, 10), (9 + side * 4, 4 + up), (9 + side * 8.4, 5 + up), (9 + side * 7.0, 9),
                       (9 + side * 8.0, 12), (9 + side * 4, 13)]), BONE)
    s.part(s.blob(9, 10.4, 2.0, 2.4, seed=99), GOLD)


def p_lasso(s, f):
    s.part(s.blob(9, 9, 6.4, 5.4, seed=100), "#c89a5a", shade=False, halftone=False)
    s.part(s.blob(9, 9, 4.0, 3.0, seed=101), "#000000", **DET, alpha=0)
    s.stroke([(9 + 6.0, 9), (16.4, 15.6)], 1.0, 0.6, "#c89a5a")
    s.stroke([(4.6, 8.0), (13.4, 8.0)], 0.4, 0.4, "#8a5a34")


def p_spurs(s, f):
    _boot(s, 8, 12, "#6a4a34")
    s.part(s.spikes(13.6, 13.0, 0.8, 2.6, 6, seed=102), "#c8ccd8", **SOFT)


def p_cutlass(s, f):
    s.part(s.poly([(4.0, 14.0), (13.0, 2.6), (15.0, 3.6), (6.6, 15.0)]), "#d8dce6")
    s.part(s.tube([(2.6, 16.0), (5.4, 13.0)], 1.6), "#6a4a34", **SOFT)
    s.stroke([(3.4, 11.6), (7.6, 15.6)], 1.2, 1.2, GOLD)


def p_parrot(s, f):
    s.part(s.blob(9.6, 10.6, 4.6, 5.4, seed=103), "#4caf6a")
    s.part(s.blob(9.0, 5.6, 3.2, 3.0, seed=104), "#d8484a")
    s.part(s.poly([(6.0, 5.4), (3.6, 7.0), (6.2, 7.6)]), GOLD, **SOFT)
    s.part(s.tube([(12.6, 13.0), (15.6, 17.0)], 1.6, 0.6), "#4a7ac8", **SOFT)
    s.eye(8.4, 5.0, 0.6, 0.7)


def p_ankh(s, f):
    s.part(union(s.blob(9, 5.4, 3.0, 3.6, seed=105), s.tube([(9, 8), (9, 16.4)], 2.2), s.tube([(4, 9.6), (14, 9.6)], 2.0)),
           GOLD)
    s.part(s.blob(9, 5.4, 1.2, 1.8, seed=106), "#000000", **DET, alpha=0)


def p_sun_disc(s, f):
    s.part(s.spikes(9, 9, 4.0, 8.0, 10, seed=107), GOLD, **SOFT)
    s.part(s.blob(9, 9, 4.6, 4.6, seed=108), "#f2a83a")
    s.part(s.blob(9, 9, 2.0, 2.0, seed=109), "#fff1c8", **DET)


def p_blaster(s, f):
    s.part(s.poly([(2.4, 6.0), (14.0, 6.0), (16.0, 8.0), (14.0, 10.0), (8.0, 10.0), (7.0, 15.0), (3.6, 15.0), (4.0, 10.0),
                   (2.4, 10.0)]), "#7a8296")
    s.part(s.blob(15.2, 8.0, 1.0, 1.0, seed=110), "#7fff8a", **DET)
    s.glow(15.2, 8.0, 3, "#7fff8a", 0.6)


def p_moon_boots(s, f):
    _boot(s, 7, 12, "#a8acc8")
    s.part(s.blob(13.4, 5.0, 3.0, 3.0, seed=111), GOLD)
    s.part(s.blob(14.6, 4.2, 2.6, 2.6, seed=112), "#000000", **DET, alpha=0)


def p_bubbles(s, f):
    s.part(s.tube([(3.0, 16.0), (9.0, 9.0)], 1.0), "#c86aa8", **SOFT)
    s.part(s.blob(11.0, 7.0, 3.4, 3.4, seed=113), "#ff9ad8", shade=False, halftone=False)
    s.part(s.blob(11.0, 7.0, 2.2, 2.2, seed=114), "#ffffff", **DET, alpha=0)
    for x, y, r in ((15.0, 3.0, 1.4), (14.0, 12.0, 1.0)):
        s.part(s.blob(x, y, r, r, seed=int(x)), "#bfe8ff", alpha=170, halftone=False)


def p_bow(s, f):
    s.stroke([(6, 2), (11.6, 9), (6, 16)], 1.4, 1.4, "#8a5a34")
    s.stroke([(6, 2), (6, 16)], 0.35, 0.35, BONE)
    s.part(s.tube([(3, 9), (15, 9)], 0.7), "#6a4a34", **SOFT)
    s.part(s.poly([(14.4, 7.6), (17.0, 9), (14.4, 10.4)]), "#c8ccd8", **SOFT)


def p_fire(s, f):  # ember lantern-bloom
    s.part(s.tube([(9, 17.4), (9, 11.0)], 1.4), "#4f7a3a", **SOFT)
    s.part(s.poly([(9, 14), (4.0, 12.6), (5.0, 15.6)]), "#5f9a44", **SOFT)
    s.glow(9, 7.4, 10, "#ff7a2a", 0.6)
    s.part(s.blob(9, 7.6, 4.0, 4.6, seed=115), "#c8402a")
    s.part(s.blob(9, 8.0, 2.4, 3.0, seed=116), "#ffb43a", **DET)
    s.part(s.blob(9, 8.4, 1.0, 1.4, seed=117), "#fff1c8", **DET)
    for x in (6.0, 12.0):
        s.stroke([(x, 4.0), (x + (1.0 if x > 9 else -1.0), 2.0)], 0.5, 0.2, "#c8402a")


def p_hammer(s, f):
    s.part(s.tube([(4, 16), (10, 6.6)], 1.6), WOOD, **SOFT)
    s.part(s.poly([(6.6, 2.0), (15.6, 7.0), (13.6, 10.6), (4.6, 5.6)]), IRON)


def p_claws(s, f):
    s.part(s.blob(8, 11.6, 5.0, 4.6, seed=118), "#6a4a34")
    for i, x in enumerate((5.0, 8.0, 11.0)):
        s.part(s.poly([(x - 0.8, 8.0), (x + 1.4, 2.4 + i * 0.4), (x + 1.0, 8.4)]), BONE, **SOFT)


def p_jetpack(s, f):
    for x in (6.0, 12.0):
        s.part(s.blob(x, 8.0, 2.6, 5.0, seed=int(x)), "#a8acb8")
        s.glow(x, 15.4, 4, "#ff9a2a", 0.7)
        s.part(s.poly([(x - 1.4, 13.0), (x + 1.4, 13.0), (x, 17.0 + f)]), "#ffb43a", **DET)
    s.part(s.tube([(6, 6), (12, 6)], 1.2), "#c8443a", **SOFT)


def p_magnet(s, f):
    s.stroke([(4.6, 4.0), (4.6, 10.6), (9, 15), (13.4, 10.6), (13.4, 4.0)], 3.4, 3.4, "#c8443a")
    for x in (4.6, 13.4):
        s.part(s.poly([(x - 1.7, 2.0), (x + 1.7, 2.0), (x + 1.7, 4.6), (x - 1.7, 4.6)]), "#d8dce6", **SOFT)


def p_twin(s, f):  # Twin Berry: a blueberry with its see-through twin peeking out behind it
    s.part(s.blob(12.0, 7.0, 4.4, 4.2, seed=131), "#a8d4ff", alpha=150, halftone=False)
    s.gloss(10.8, 5.4, 1.0, 0.6)
    s.part(s.blob(7.0, 11.0, 5.4, 5.2, seed=132), "#4a5ad0")
    s.part(s.blob(7.8, 12.2, 3.0, 2.6, seed=133), "#6a7cf0", **DET)
    star4(s, 7.0, 6.6, 1.7, "#2a2f78", thin=0.45)
    s.part(s.blob(9.6, 3.4, 2.6, 1.2, seed=134, rot=-0.6), "#6cc46a")
    s.gloss(4.8, 9.0, 1.3, 0.8)


POWERS = {"speed": p_speed, "jump": p_jump, "triple_jump": p_triple, "star": p_star, "1up": p_1up, "wings": p_wings,
          "lasso": p_lasso, "spurs": p_spurs, "cutlass": p_cutlass, "parrot": p_parrot, "ankh": p_ankh,
          "sun_disc": p_sun_disc, "blaster": p_blaster, "moon_boots": p_moon_boots, "bubbles": p_bubbles, "bow": p_bow,
          "fire_flower": p_fire, "hammer": p_hammer, "claws": p_claws, "jetpack": p_jetpack, "magnet": p_magnet,
          "twin": p_twin}


# ============================================================================ NPCs (20x28): idle0, idle1, talk

def _robe_guide(robe, hat=True):
    def fn(f):
        s = sp(20, 28)
        b = 0.6 if f == 1 else 0.0
        talk = f == 2
        s.part(s.tube([(16.4, 27.4), (16.0, 6.0)], 1.0), "#6a4a34", **SOFT)  # staff
        s.part(s.blob(16.0, 5.0, 1.6, 1.6, seed=120), "#7fe0ff")
        s.glow(16.0, 5.0, 5, "#7fe0ff", 0.4)
        s.part(s.poly([(4.0, 27.4), (16.0, 27.4), (13.4, 13.0 + b), (6.6, 13.0 + b)]), robe)
        s.part(s.tube([(12.6, 15.0 + b), (15.4, 19.0)], 1.6, 1.4), robe, **SOFT)
        s.part(s.blob(10, 11.0 + b, 3.8, 3.6, seed=121), "#f0c8a0")
        s.part(s.poly([(6.6, 12.0 + b), (13.4, 12.0 + b), (12.0, 18.6 + b), (10, 20.4 + b), (8.0, 18.6 + b)]), BONE, **SOFT)
        if talk:
            s.part(s.blob(10, 13.6 + b, 1.0, 0.8, seed=122), "#3a2a2a", **DET)
        s.eye(8.6, 10.4 + b, 0.55, 0.65)
        s.eye(11.4, 10.4 + b, 0.55, 0.65)
        if hat:
            s.part(s.poly([(4.0, 8.6 + b), (16.0, 8.6 + b), (11.4, 0.6 + b), (8.0, 4.0 + b)]), robe)
            s.part(s.blob(10, 8.6 + b, 6.6, 1.2, seed=123), mix(robe, "#1f1420", 0.3))
        return s
    return fn


def guide_elder(f):  # an old onion-sprout sage
    s = sp(20, 28)
    b = 0.6 if f == 1 else 0.0
    s.part(s.tube([(10, 9 + b), (9.0, 4 + b), (6.4, 1.4 + b)], 1.0), "#4f7a3a", **SOFT)
    s.part(s.blob(6.0, 2.0 + b, 2.4, 1.2, seed=124), "#5f9a44")
    s.part(s.tube([(10, 9 + b), (12.4, 3.6 + b)], 1.0), "#4f7a3a", **SOFT)
    s.part(s.blob(13.0, 3.0 + b, 2.4, 1.2, seed=125), "#5f9a44")
    s.part(s.blob(10, 18.0 + b, 7.6, 8.4, seed=126, flat_bottom=27.4), "#ece0c0")
    for x in (6.6, 13.4):
        s.stroke([(10, 10.0 + b), (x, 26.0)], 0.35, 0.2, mix("#ece0c0", "#3a2244", 0.4))
    s.part(s.poly([(7.4, 19.0 + b), (12.6, 19.0 + b), (10, 25.0 + b)]), BONE, **SOFT)
    s.stroke([(7.0, 15.0 + b), (8.6, 15.6 + b)], 0.4, 0.3)
    s.stroke([(11.4, 15.6 + b), (13.0, 15.0 + b)], 0.4, 0.3)
    if f == 2:
        s.part(s.blob(10, 18.0 + b, 0.9, 0.7, seed=127), "#3a2a2a", **DET)
    return s


def guide_mole(f):
    s = sp(20, 28)
    b = 0.6 if f == 1 else 0.0
    fur = "#7a6858"
    s.part(s.blob(10, 19.0 + b, 7.0, 8.0, seed=128, flat_bottom=27.4), fur)
    s.part(s.blob(10, 21.0 + b, 4.4, 5.0, seed=129), "#b8a088", ink=False, outline=False, halftone=False)
    s.part(s.blob(10, 9.6 + b, 6.2, 3.4, seed=130, flat_bottom=11.6 + b), "#f2c84b")  # miner helmet
    s.part(s.blob(10, 8.6 + b, 1.4, 1.2, seed=131), "#fff1c8", **DET)
    s.glow(10, 8.6 + b, 5, "#fff1c8", 0.6)
    s.part(s.blob(10, 15.0 + b, 1.6, 1.2, seed=132), "#e3a0b4", **SOFT)
    s.stroke([(6.6, 13.0 + b), (8.4, 13.4 + b)], 0.45, 0.3)
    s.stroke([(11.6, 13.4 + b), (13.4, 13.0 + b)], 0.45, 0.3)
    if f == 2:
        s.part(s.blob(10, 17.0 + b, 0.9, 0.7, seed=133), "#3a2a2a", **DET)
    return s


def guide_owl(f):
    s = sp(20, 28)
    b = 0.6 if f == 1 else 0.0
    s.part(s.blob(10, 17.0 + b, 7.6, 10.0, seed=134, flat_bottom=27.4), "#a8784a")
    s.part(s.blob(10, 20.0 + b, 4.6, 6.0, seed=135), "#e6c898", ink=False, outline=False, halftone=False)
    for side in (-1, 1):
        s.part(s.poly([(10 + side * 3.0, 9.0 + b), (10 + side * 6.4, 4.4 + b), (10 + side * 6.0, 10.0 + b)]), "#a8784a", **SOFT)
        s.part(s.blob(10 + side * 3.0, 12.0 + b, 2.6, 2.6, seed=136), BONE, **SOFT)
        s.eye(10 + side * 3.0, 12.0 + b, 1.2, 1.4 if f != 2 else 0.6)
    s.part(s.poly([(9.0, 14.4 + b), (11.0, 14.4 + b), (10, 16.6 + b)]), GOLD, **SOFT)
    return s


def guide_wisp(f):
    s = sp(20, 28)
    b = 0.8 if f == 1 else 0.0
    s.glow(10, 14 + b, 11, "#bfe8ff", 0.4)
    s.part(union(s.blob(10, 13.0 + b, 7.0, 7.4, seed=137),
                 s.poly([(3.2, 14 + b), (16.8, 14 + b), (14.0, 25 + b), (11.0, 22 + b), (8.0, 26 + b), (6.0, 22 + b)])),
           "#e6f0ff", alpha=230, halftone=False)
    s.part(s.tube([(10, 6.0 + b), (11, 2.6 + b)], 0.6), "#4f7a3a", **SOFT)
    s.part(s.blob(12.6, 2.4 + b, 1.8, 1.4, seed=138), "#ff9ad8", **SOFT)
    s.eye(8.0, 12.0 + b, 0.8, 1.0)
    s.eye(12.0, 12.0 + b, 0.8, 1.0)
    if f == 2:
        s.part(s.blob(10, 15.4 + b, 1.0, 0.8, seed=139), "#3a2a4a", **DET)
    return s


def guide_knight(f):
    s = sp(20, 28)
    b = 0.6 if f == 1 else 0.0
    steel = "#a8acc0"
    s.part(s.poly([(4.6, 27.4), (15.4, 27.4), (14.6, 14.0 + b), (5.4, 14.0 + b)]), "#3a5a9a")
    s.part(s.blob(10, 15.6 + b, 5.6, 2.4, seed=140), steel)
    s.part(s.blob(10, 9.0 + b, 5.0, 5.6, seed=141, flat_bottom=13.4 + b), steel)
    s.part(s.poly([(6.0, 8.6 + b), (14.0, 8.6 + b), (14.0, 10.0 + b), (6.0, 10.0 + b)]), "#1f1420", **DET)
    s.part(s.tube([(10, 3.6 + b), (13.0, 0.8 + b), (15.4, 1.6 + b)], 1.4, 0.6), "#4a7ac8", **SOFT)  # plume
    s.part(s.poly([(14.0, 16.0), (18.6, 16.0), (18.0, 22.0), (16.3, 24.0), (14.6, 22.0)]), "#4a7ac8")  # shield
    if f == 2:
        s.glow(10, 9.3 + b, 4, "#7fe0ff", 0.4)
    return s


def helper(f):  # 20x26: idle0, idle1, cheer
    s = sp(20, 26)
    b = 0.6 if f == 1 else 0.0
    vest, skin = "#f28a2a", "#f0c8a0"
    s.part(s.tube([(8, 20), (7.6, 25.4)], 2.0), "#4a5a7a", **SOFT)
    s.part(s.tube([(12, 20), (12.4, 25.4)], 2.0), "#4a5a7a", **SOFT)
    s.part(s.blob(10, 16.4 + b, 4.8, 4.6, seed=142, flat_bottom=21.0), vest)
    s.stroke([(6.4, 15.6 + b), (13.6, 15.6 + b)], 0.6, 0.6, "#fff1c8")
    arms = [(5.4, 14 + b), (2.4, 8 + b)] if f == 2 else [(5.4, 14 + b), (4.4, 19 + b)]
    s.part(s.tube(arms, 1.4), skin, **SOFT)
    s.part(s.tube([(14.6, 14 + b), (17.6, 8 + b) if f == 2 else (15.6, 19 + b)], 1.4), skin, **SOFT)
    s.part(s.blob(10, 9.0 + b, 4.0, 3.8, seed=143), skin)
    s.part(s.blob(10, 6.0 + b, 4.6, 2.4, seed=144, flat_bottom=7.0 + b), GOLD)
    s.part(s.blob(10, 7.0 + b, 6.0, 0.8, seed=145), GOLD, **SOFT)
    if f == 2:
        s.stroke([(7.6, 8.8 + b), (8.6, 8.0 + b), (9.4, 8.8 + b)], 0.4, 0.3)
        s.stroke([(10.6, 8.8 + b), (11.6, 8.0 + b), (12.4, 8.8 + b)], 0.4, 0.3)
        s.part(s.blob(10, 11.0 + b, 1.2, 0.9, seed=146), "#3a2a2a", **DET)
    else:
        s.eye(8.4, 8.8 + b, 0.55, 0.7)
        s.eye(11.6, 8.8 + b, 0.55, 0.7)
    return s


# ============================================================================ followers (16x20 / sprout 16x18)
# idle0, idle1, happy, hop0 (squash), hop1 (stretch)

PET = {  # feature tokens per kind (see _feature)
    "leaves": ["leaves"], "flower": ["flower"], "bigleaf": ["bigleaf"], "mushroom": ["toadstool"], "acorn": ["acorn"],
    "bow": ["bow"], "crown": ["crown"], "beanie": ["beanie"], "star": ["startop"], "berries": ["berries"],
    "sprout": ["babysprout"], "crystal": ["crystal"], "horn": ["unihorn"], "hat": ["witchhat"],
    "antlers": ["antlers"], "shell": ["snailshell"], "feather": ["feather"], "petal": ["petals"],
    "cat": ["ears_pointy", "whiskers"], "bunny": ["ears_long"], "frog": ["frogeyes"], "dragon": ["horns", "wings_small"],
    "ghost": ["hem"], "robot": ["antenna", "bolts"], "alien": ["antennae"], "penguin": ["beak", "belly"],
    "bee": ["stripes", "wings_bug", "antennae"], "squid": ["tentacles"], "dino": ["spikes_back"],
    "fox": ["ears_pointy", "muzzle"], "owl": ["tufts", "beak"], "slime": ["drips"], "pumpkin": ["stem", "ribs"],
    "cactus": ["spines", "topflower"], "snowman": ["scarf", "nose_carrot"], "jelly": ["tentacles"], "starry": ["sparkles"],
    "mole": ["snout_pink"], "hamster": ["ears_round", "cheeks_big"], "puppy": ["ears_floppy"], "panda": ["ears_round_dark", "eyepatch"],
    "koala": ["ears_fluffy", "nose_big"], "pig": ["ears_pointy", "snout"], "sheep": ["wool"], "monkey": ["ears_side", "face"],
    "lion": ["mane"], "bear": ["ears_round", "muzzle"], "chick": ["beak", "tuft"], "mouse": ["ears_big"],
    "raccoon": ["ears_pointy", "mask"], "turtle": ["shell_back"], "hedgehog": ["spikes_back"], "fawn": ["ears_side", "spots"],
    "duckling": ["bill", "tuft"], "bat": ["ears_pointy", "wings_bat"], "seal": ["whiskers", "flippers"], "otter": ["ears_round", "whiskers"],
    "crab": ["claws", "eyestalks"], "phoenix": ["crest_fire", "beak"], "narwhal": ["unihorn", "flippers"],
    "axolotl": ["gills"], "capybara": ["ears_round", "nose_big"], "redpanda": ["ears_pointy", "mask_white"],
    "llama": ["ears_long", "wool"], "flamingo": ["beak", "crest"], "peacock": ["fan", "crest"], "whale": ["spout", "flippers"],
    "octopus": ["tentacles"], "shark": ["fin", "teeth"], "tiger": ["ears_pointy", "stripes"], "zebra": ["ears_side", "stripes"],
    "elephant": ["ears_big", "trunk"], "parrot": ["beak", "crest"], "sloth": ["mask", "face"], "griffin": ["beak", "wings_small"],
    "kitsune": ["ears_pointy", "tails"], "goldragon": ["horns", "wings_small", "spikes_back"], "prism": ["facets"],
    "cockatiel": ["tiel_face", "tiel_wings", "tiel_crest", "tiel_cheeks", "tiel_beak"],
    # the bosses' pets
    "kingchick": ["comb", "beak"], "slimeking": ["drips", "crown"], "frostling": ["crystal", "spikes_back"],
    "phantling": ["hem", "crown"], "boneling": ["crown", "bolts"], "drakeling": ["horns", "wings_small"],
    "calf": ["horns", "snout"], "piratepup": ["eyepatch", "witchhat"], "sphinx": ["stripes", "crown"],
    "zorbling": ["antennae", "sparkles"],
    # the secret pets (say their name in chat)
    "lazyllama": ["ears_droopy", "blanket", "hooves", "wool_top", "muzzle_llama", "zzz", "lids"],
    "annabanana": ["peel_flaps", "peel_hood", "bow_side"],
    # the wild pets
    "polarbear": ["ears_round", "muzzle", "scarf_blue"], "arcticfox": ["tail_fluff", "ears_pointy", "muzzle"], "reindeer": ["ears_side", "antlers", "muzzle_pale", "nose_red"],
    "husky": ["tail_fluff", "ears_pointy", "husky_face", "nose_dark"], "yeti": ["shag", "horns", "yeti_face"], "walrus": ["flippers", "muzzle_pale", "nose_dark", "tusks"],
    "snowleopard": ["tail_spot", "ears_round", "rosettes", "muzzle_pale", "nose_pink"], "snowflake": ["flake_top", "sparkles"], "cloud": ["puffs"],
    "toucan": ["wings_small", "toucan_face", "bigbill", "crest"], "bluebird": ["wings_small", "belly_warm", "beak", "tuft"], "butterfly": ["wings_butterfly", "antennae"],
    "pegasus": ["wings_feather", "ears_pointy", "mane_rainbow", "muzzle_pink"], "eagle": ["wings_small", "eagle_head", "beak"], "goat": ["ears_side", "horns_curl", "muzzle_pale", "nose_pink", "beard"],
    "dairycow": ["patches", "ears_side", "horns", "muzzle_pink", "bell"], "donkey": ["ears_long", "mane_short", "muzzle_pale", "nose_dark"], "pufferfish": ["spikes_all", "flippers", "belly"],
    "seahorse": ["curl_tail", "crest_fin", "snout_tube"], "ladybug": ["wingcase", "antennae"],
}


def _feature(s, kind, tok, cx, top, cy, rx, body, cheek):
    dark = mix(body, "#3a2244", 0.45)
    if tok == "leaves":
        s.part(s.tube([(cx, top), (cx, top - 3.4)], 0.6), "#3f7a2a", **SOFT)
        s.part(s.blob(cx - 2.6, top - 3.6, 2.6, 1.2, seed=1, rot=0.3), "#5fae44")
        s.part(s.blob(cx + 2.8, top - 4.4, 2.6, 1.2, seed=2, rot=-0.3), "#5fae44")
    elif tok == "flower":
        s.part(s.tube([(cx, top), (cx, top - 2.6)], 0.6), "#3f7a2a", **SOFT)
        for dx, dy in ((-1.7, 0), (1.7, 0), (0, -1.7), (0, 1.7)):
            s.part(s.blob(cx + dx, top - 4.4 + dy, 1.3, 1.3, seed=3), BONE, **SOFT)
        s.part(s.blob(cx, top - 4.4, 1.0, 1.0, seed=4), GOLD, **DET)
    elif tok == "bigleaf":
        s.part(s.tube([(cx, top), (cx + 1, top - 2.6)], 0.6), "#3f7a2a", **SOFT)
        s.part(s.blob(cx + 3.0, top - 4.2, 3.6, 1.8, seed=5, rot=-0.3), "#4fbf5a")
    elif tok == "toadstool":
        s.part(s.blob(cx, top - 0.8, 6.0, 3.0, seed=6, flat_bottom=top + 0.6), "#8a5a3a")
        for dx in (-2.6, 0.6, 3.0):
            s.part(s.blob(cx + dx, top - 1.6, 0.6, 0.5, seed=7), "#e6c898", **DET)
    elif tok == "acorn":
        s.part(s.blob(cx, top, 6.0, 2.6, seed=8, flat_bottom=top + 1.0), "#8a5a2a")
        s.part(s.tube([(cx, top - 2.4), (cx + 1, top - 4.0)], 0.6), "#5a3a1a", **SOFT)
    elif tok == "bow":
        s.part(s.poly([(cx, top - 1.6), (cx - 4.6, top - 4.4), (cx - 4.6, top + 0.4)]), "#d8484a", **SOFT)
        s.part(s.poly([(cx, top - 1.6), (cx + 4.6, top - 4.4), (cx + 4.6, top + 0.4)]), "#d8484a", **SOFT)
        s.part(s.blob(cx, top - 1.6, 1.0, 1.0, seed=9), "#ff8a7a", **SOFT)
    elif tok == "comb":  # a chick's: three red bumps on top
        for i, dx in enumerate((-1.8, 0.0, 1.8)):
            s.part(s.blob(cx + dx, top - 0.6 - (0.8 if dx == 0 else 0), 1.4, 1.5, seed=90 + i), "#e8343a", **SOFT)
    elif tok == "crown":
        s.part(s.poly([(cx - 4.6, top + 0.6), (cx - 4.6, top - 3.4), (cx - 2.4, top - 1.6), (cx, top - 4.4),
                       (cx + 2.4, top - 1.6), (cx + 4.6, top - 3.4), (cx + 4.6, top + 0.6)]), GOLD)
    elif tok == "beanie":
        s.part(s.blob(cx, top + 0.4, 5.8, 3.2, seed=10, flat_bottom=top + 1.6), "#3f6fbf")
        s.part(s.blob(cx, top - 3.0, 1.6, 1.6, seed=11), BONE, **SOFT)
    elif tok == "startop":
        s.part(s.tube([(cx, top), (cx, top - 1.6)], 0.6), "#3f7a2a", **SOFT)
        star4(s, cx, top - 3.6, 2.6, GOLD, 0.35)
    elif tok == "berries":
        s.part(s.blob(cx - 2, top - 3, 1.8, 1.0, seed=12), "#5fae44")
        for dx, dy in ((-1.2, -1.6), (0.8, -2.6), (1.6, -0.8)):
            s.part(s.blob(cx + dx, top + dy, 1.1, 1.1, seed=13), "#c8384a", **SOFT)
    elif tok == "babysprout":
        s.part(s.tube([(cx, top), (cx, top - 4.0)], 0.5), "#3f7a2a", **SOFT)
        s.part(s.blob(cx - 1.4, top - 4.2, 1.4, 0.7, seed=14), "#5fae44")
        s.part(s.blob(cx + 1.4, top - 4.2, 1.4, 0.7, seed=15), "#5fae44")
    elif tok == "crystal":
        for dx, h, c in ((-2.0, 3.4, "#c0e0ff"), (0.0, 5.4, "#a0d0ff"), (2.0, 4.0, "#80c0ff")):
            s.part(s.poly([(cx + dx - 1.0, top + 0.6), (cx + dx, top - h), (cx + dx + 1.0, top + 0.6)]), c)
    elif tok == "unihorn":
        s.part(s.poly([(cx - 1.2, top + 0.6), (cx, top - 5.4), (cx + 1.2, top + 0.6)]), "#ffd8e8")
    elif tok == "witchhat":
        s.part(s.blob(cx, top + 0.6, 6.4, 1.6, seed=16), "#5a3a8a")
        s.part(s.poly([(cx - 3.0, top + 0.4), (cx + 3.0, top + 0.4), (cx + 1.6, top - 5.6)]), "#5a3a8a")
    elif tok == "antlers":
        for side in (-1, 1):
            s.stroke([(cx + side * 2, top + 0.6), (cx + side * 4, top - 2.6), (cx + side * 6, top - 1.6)], 0.8, 0.5, "#8a5a2a")
            s.stroke([(cx + side * 4, top - 2.6), (cx + side * 3.4, top - 4.6)], 0.7, 0.4, "#8a5a2a")
    elif tok == "snailshell":
        s.part(s.blob(cx, top - 0.6, 5.0, 3.2, seed=17), "#ff9a7a")
        s.stroke([(cx + 2.0, top - 0.6), (cx, top - 2.0), (cx - 1.4, top - 0.4), (cx, top + 0.6)], 0.4, 0.3, "#8a3a2a")
    elif tok == "feather":
        s.part(s.blob(cx + 1.0, top - 3.6, 1.2, 3.6, seed=18, rot=0.4), "#7ac8f0")
    elif tok == "petals":
        for a in range(5):
            t = a * math.tau / 5
            s.part(s.blob(cx + math.cos(t) * 1.8, top - 3.0 + math.sin(t) * 1.8, 1.2, 1.2, seed=19), "#ffb0d8", **SOFT)
    elif tok in ("ears_pointy", "ears_dark"):
        col = dark if tok == "ears_dark" else body
        for side in (-1, 1):
            s.part(s.poly([(cx + side * 1.6, top + 1.2), (cx + side * 4.4, top - 3.0), (cx + side * 5.0, top + 2.0)]), col)
    elif tok == "ears_long":
        for side in (-1, 1):
            s.part(s.blob(cx + side * 2.0, top - 3.4, 1.2, 3.6, seed=20, rot=side * 0.2), body)
    elif tok in ("ears_round", "ears_fluffy", "ears_big", "ears_round_dark"):
        r = {"ears_round": 1.6, "ears_fluffy": 2.2, "ears_big": 2.6, "ears_round_dark": 1.7}[tok]
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx - 1.0), top + 0.6, r, r, seed=21), "#2a2430" if tok == "ears_round_dark" else body)
    elif tok == "ears_floppy":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx - 0.4), top + 3.4, 1.4, 3.0, seed=22, rot=side * 0.3), dark)
    elif tok == "ears_side":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx + 0.6), top + 2.4, 2.0, 1.0, seed=23, rot=side * -0.3), body)
    elif tok == "frogeyes":
        for side in (-1, 1):
            s.part(s.blob(cx + side * 2.6, top + 0.4, 1.8, 1.8, seed=24), body)
    elif tok == "horns":
        for side in (-1, 1):
            s.part(s.poly([(cx + side * 2.0, top + 1.0), (cx + side * 3.6, top - 3.0), (cx + side * 3.6, top + 1.4)]), BONE)
    elif tok in ("wings_small", "wings_bat", "wings_bug"):
        col = {"wings_small": dark, "wings_bat": "#4a2f6a", "wings_bug": "#e6f4ff"}[tok]
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx + 1.4), cy - 1.6, 2.2, 1.4, seed=25, rot=side * -0.5), col,
                   alpha=200 if tok == "wings_bug" else 255)
    elif tok == "antenna":
        s.part(s.tube([(cx, top), (cx, top - 3.0)], 0.5), "#7a8296", **SOFT)
        s.part(s.blob(cx, top - 3.4, 1.0, 1.0, seed=26), "#ff5a4a", **SOFT)
    elif tok == "antennae":
        for side in (-1, 1):
            s.stroke([(cx + side * 1.4, top + 0.6), (cx + side * 3.0, top - 3.0)], 0.4, 0.3)
            s.part(s.blob(cx + side * 3.0, top - 3.2, 0.8, 0.8, seed=27), GOLD, **SOFT)
    elif tok == "bolts":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx + 0.2), cy, 0.9, 0.9, seed=28), "#7a8296", **SOFT)
    elif tok in ("beak", "bill"):
        s.part(s.poly([(cx - 1.2, cy + 0.4), (cx + 1.2, cy + 0.4), (cx, cy + 2.0)]) if tok == "beak" else
               s.blob(cx, cy + 1.0, 1.8, 0.8, seed=29), "#f2a83a", **SOFT)
    elif tok == "belly":
        s.part(s.blob(cx, cy + 1.6, rx * 0.6, 2.4, seed=30), BONE, **DET)
    elif tok == "stripes":
        for dx in (-2.6, 0.0, 2.6):
            s.stroke([(cx + dx, cy - 2.4), (cx + dx * 0.9, cy + 3.0)], 0.6, 0.4, dark)
    elif tok == "tentacles":
        for dx in (-3.6, -1.2, 1.2, 3.6):
            s.part(s.tube([(cx + dx, cy + 2.6), (cx + dx * 1.2, cy + 5.4)], 1.2, 0.5), body, **SOFT)
    elif tok == "spikes_back":
        s.part(s.spikes(cx, cy, rx - 1.0, rx + 1.8, 5, -math.pi * 0.95, -math.pi * 0.35, seed=31), dark, **SOFT)
    elif tok == "muzzle":
        s.part(s.blob(cx, cy + 1.6, 2.4, 1.6, seed=32), mix(body, "#ffffff", 0.5), **DET)
        s.part(s.blob(cx, cy + 0.8, 0.7, 0.5, seed=33), "#3a2a2a", **DET)
    elif tok == "tufts":
        for side in (-1, 1):
            s.part(s.poly([(cx + side * 2.0, top + 1.0), (cx + side * 3.6, top - 2.6), (cx + side * 4.2, top + 1.4)]), dark)
    elif tok == "drips":
        s.part(s.drop(cx - rx * 0.7, cy + 1.0, 1.0, 2.4, seed=34), body)
    elif tok == "stem":
        s.part(s.tube([(cx, top + 0.6), (cx + 0.6, top - 2.0)], 1.0), "#4a6a2a", **SOFT)
    elif tok == "ribs":
        for dx in (-2.4, 2.4):
            s.stroke([(cx + dx, top + 1.0), (cx + dx * 1.1, cy + 3.0)], 0.35, 0.2, dark)
    elif tok == "spines":
        for x, y in ((cx - 3, cy - 1), (cx + 3, cy), (cx - 1, top + 1.6), (cx + 2, cy + 2.4)):
            s.stroke([(x, y), (x + 0.6, y - 0.6)], 0.3, 0.15, BONE)
    elif tok == "topflower":
        s.part(s.blob(cx, top - 0.6, 1.4, 1.0, seed=35), "#e85a8a", **SOFT)
    elif tok == "scarf":
        s.part(s.blob(cx, cy + 2.6, rx - 0.6, 1.0, seed=36), "#c8443a", **SOFT)
    elif tok == "nose_carrot":
        s.part(s.poly([(cx, cy + 0.4), (cx - 2.6, cy + 1.0), (cx, cy + 1.4)]), "#f28a2a", **SOFT)
    elif tok == "sparkles":
        star4(s, cx - rx, top, 1.4)
        star4(s, cx + rx - 0.6, top + 2.0, 1.0)
    elif tok in ("snout_pink", "snout"):
        s.part(s.blob(cx, cy + 1.2, 1.6, 1.0, seed=37), "#e3a0b4", **SOFT)
    elif tok == "cheeks_big":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx - 1.4), cy + 1.6, 1.8, 1.4, seed=38), mix(body, "#ffffff", 0.4), **DET)
    elif tok == "eyepatch":
        for side in (-1, 1):
            s.part(s.blob(cx + side * 2.0, cy - 0.4, 1.6, 1.4, seed=39, rot=side * 0.4), "#2a2430", **DET)
    elif tok == "nose_big":
        s.part(s.blob(cx, cy + 1.0, 1.4, 1.2, seed=40), "#3a3440", **SOFT)
    elif tok == "wool":
        for i in range(5):
            a = math.pi + i * math.pi / 4
            s.part(s.blob(cx + math.cos(a) * rx * 0.9, cy + math.sin(a) * 4.6, 1.8, 1.6, seed=41 + i), BONE)
    elif tok == "face":
        s.part(s.blob(cx, cy + 0.4, rx * 0.62, 2.8, seed=46), mix(body, "#ffe0c0", 0.5), **DET)
    elif tok == "mane":
        s.part(s.spikes(cx, cy - 0.6, rx - 0.6, rx + 2.4, 9, -math.pi * 1.1, math.pi * 0.1, seed=47), "#c8783a", **SOFT)
    elif tok == "tuft":
        s.part(s.poly([(cx - 0.8, top + 0.6), (cx, top - 2.2), (cx + 1.2, top + 0.6)]), body)
    elif tok in ("mask", "mask_white"):
        s.part(s.blob(cx, cy - 0.4, rx * 0.72, 1.6, seed=48), "#2a2430" if tok == "mask" else BONE, **DET)
    elif tok == "shell_back":
        s.part(s.blob(cx, top + 2.0, rx * 0.8, 2.6, seed=49), "#5a8a3a")
    elif tok == "spots":
        for dx, dy in ((-2.6, -1.4), (2.0, -2.0), (3.0, 1.0)):
            s.part(s.blob(cx + dx, cy + dy, 0.7, 0.6, seed=50), BONE, **DET)
    elif tok == "whiskers":
        for side in (-1, 1):
            for dy in (-0.4, 0.6):
                s.stroke([(cx + side * 2.2, cy + 1.2), (cx + side * 4.6, cy + 1.2 + dy)], 0.25, 0.15)
    elif tok == "flippers":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx + 0.4), cy + 2.4, 1.6, 0.9, seed=51, rot=side * 0.6), body)
    elif tok == "claws":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx + 1.0), cy - 1.4, 1.8, 1.6, seed=52), body)
    elif tok == "eyestalks":
        for side in (-1, 1):
            s.stroke([(cx + side * 1.6, top + 1.0), (cx + side * 2.0, top - 1.8)], 0.5, 0.4, body)
    elif tok == "tiel_face":  # a cockatiel's yellow face
        s.part(s.blob(cx, cy - 1.4, rx * 0.66, 2.5, seed=71), "#f2dc72", **DET)
    elif tok == "tiel_wings":  # the white bars on its wings
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx - 1.1), cy + 1.3, 1.2, 1.9, seed=72 + side), "#f6f3ea", **DET)
    elif tok == "tiel_crest":  # the crest, long feathers swept back
        for dx, h, col in ((-1.4, 3.2, "#d8cf98"), (-0.2, 4.8, "#f2dc72"), (1.0, 3.9, "#e6da8a"), (1.9, 2.6, "#b8b2aa")):
            s.part(s.tube([(cx + dx, top + 0.9), (cx + dx - 0.5, top - h * 0.55), (cx + dx - 1.7, top - h)], 0.8, 0.25), col, **SOFT)
    elif tok == "tiel_cheeks":  # the big orange cheek patches
        for side in (-1, 1):
            s.part(s.blob(cx + side * 2.9, cy + 0.5, 1.3, 1.1, seed=74 + side), cheek, **DET)
    elif tok == "tiel_beak":  # a small pale beak
        s.part(s.poly([(cx - 0.9, cy + 0.2), (cx + 0.9, cy + 0.2), (cx, cy + 1.6)]), "#d6bcb6", **SOFT)
    elif tok == "ears_droopy":  # a dozy llama's: one up, one flopped over
        s.part(s.tube([(cx - 2.6, top + 1.0), (cx - 3.6, top - 2.6), (cx - 3.0, top - 5.4)], 2.4, 1.0), body)
        s.part(s.tube([(cx - 3.0, top - 0.6), (cx - 3.5, top - 2.6), (cx - 3.1, top - 4.4)], 0.9, 0.4), "#f0a8b8", **DET)
        s.part(s.tube([(cx + 2.6, top + 1.0), (cx + 3.8, top - 2.4), (cx + 6.0, top - 2.6), (cx + 7.4, top + 0.4)], 2.4, 1.2), body)
        s.part(s.tube([(cx + 5.6, top - 2.0), (cx + 6.9, top - 0.2)], 0.8, 0.4), "#f0a8b8", **DET)
    elif tok == "blanket":  # a woven blanket over its back, hanging down each side
        for side in (-1, 1):
            for k, col in enumerate(("#d8484a", "#f2c84b", "#3a9ac8")):
                s.part(s.blob(cx + side * (rx - 0.5), cy + 0.6 + k * 1.2, 1.3, 0.75, seed=83), col, **SOFT)
    elif tok == "hooves":
        for side in (-1, 1):
            s.part(s.blob(cx + side * 2.7, cy + 4.2, 1.9, 1.0, seed=84), mix(body, "#ffffff", 0.4), **SOFT)
            s.part(s.blob(cx + side * 2.7, cy + 4.7, 0.9, 0.5, seed=85), "#5a4030", **DET)
    elif tok == "wool_top":
        for dx, dy in ((-1.9, 0.5), (1.9, 0.5), (0.0, -1.0)):
            s.part(s.blob(cx + dx, top + dy, 1.9, 1.7, seed=86), "#fffaf0", **SOFT)
    elif tok == "muzzle_llama":
        s.part(s.blob(cx, cy + 1.9, 2.3, 2.3, seed=87), "#fffaf0", **DET)
        for side in (-1, 1):
            s.stroke([(cx + side * 0.6, cy + 0.7), (cx + side * 0.3, cy + 1.1)], 0.35, 0.25, "#7a5a4a")
    elif tok == "zzz":
        for x, y, r in ((cx + 8.6, top - 2.6, 0.8), (cx + 9.6, top - 5.6, 1.3)):
            s.stroke([(x - r, y - r), (x + r, y - r), (x - r, y + r), (x + r, y + r)], 0.5, 0.5, "#6aa0f0")
    elif tok == "peel_flaps":  # the peel, hanging down in strips
        for side in (-1, 1):
            s.part(s.poly([(cx + side * 2.6, top + 0.8), (cx + side * 6.2, top + 1.8), (cx + side * 7.6, cy + 3.2),
                           (cx + side * 6.4, cy + 4.0), (cx + side * 4.6, cy)]), "#ffd83a")
    elif tok == "peel_hood":
        s.part(s.poly([(cx - 3.0, top + 0.6), (cx - 0.6, top - 4.2), (cx + 1.6, top - 4.6), (cx + 3.2, top + 0.6)]), "#ffd83a", **SOFT)
        s.part(s.blob(cx, top + 1.0, 5.9, 2.3, seed=88), "#ffd83a", **SOFT)
        s.part(s.blob(cx + 0.7, top - 4.7, 1.0, 0.8, seed=89), "#6a4a22", **SOFT)
        s.stroke([(cx - 1.4, top + 0.8), (cx + 0.2, top - 3.6)], 0.35, 0.2, "#d89a1a")
        for dx, dy in ((-3.4, 0.8), (-2.4, 1.8), (0.9, -1.4)):
            s.part(s.blob(cx + dx, top + dy, 0.45, 0.35, seed=90), "#8a5a22", **DET)
    elif tok == "bow_side":
        for side in (-1, 1):
            s.part(s.poly([(cx + 3.4, top + 0.6), (cx + 3.4 + side * 2.6, top - 1.2), (cx + 3.4 + side * 2.6, top + 2.2)]), "#ff6aa8", **SOFT)
        s.part(s.blob(cx + 3.4, top + 0.6, 0.8, 0.8, seed=91), "#ffc0dc", **SOFT)
    elif tok == "scarf_blue":
        s.part(s.blob(cx, cy + 3.0, rx - 0.6, 1.0, seed=93), "#3f7ad0", **SOFT)
        s.part(s.poly([(cx + 2.6, cy + 3.0), (cx + 4.4, cy + 3.0), (cx + 4.2, cy + 5.4), (cx + 2.6, cy + 5.2)]), "#3f7ad0", **SOFT)
        for dx in (-3.0, -0.8, 1.4):
            s.stroke([(cx + dx, cy + 2.4), (cx + dx + 0.3, cy + 3.6)], 0.5, 0.4, "#e8f2ff")
    elif tok == "tail_fluff":
        s.part(s.tube([(cx + rx - 1.0, cy + 3.0), (cx + rx + 1.6, cy + 1.6), (cx + rx + 1.6, cy - 1.6)], 2.6, 3.0), body)
        s.part(s.blob(cx + rx + 1.4, cy - 2.4, 1.6, 1.7, seed=94), mix(body, "#ffffff", 0.75), **SOFT)
    elif tok == "tail_spot":
        s.part(s.tube([(cx + rx - 1.0, cy + 3.0), (cx + rx + 1.8, cy + 1.4), (cx + rx + 1.2, cy - 3.0)], 2.2, 1.8), body)
        for dy in (1.2, -0.6, -2.4):
            s.stroke([(cx + rx + 0.7, cy + dy), (cx + rx + 2.4, cy + dy - 0.2)], 0.6, 0.5, "#4a5068")
    elif tok in ("muzzle_pale", "muzzle_pink"):
        s.part(s.blob(cx, cy + 1.7, 2.6, 1.7, seed=95), "#ffb8c6" if tok == "muzzle_pink" else mix(body, "#fff6ea", 0.62), **DET)
        if tok == "muzzle_pink":
            for side in (-1, 1):
                s.part(s.blob(cx + side * 1.1, cy + 1.3, 0.3, 0.4, seed=96), "#a85a70", **DET)
    elif tok == "nose_red":
        s.glow(cx, cy + 0.8, 3, "#ff6a4a", 0.5)
        s.part(s.blob(cx, cy + 0.8, 1.2, 1.1, seed=97), "#ff4a3a", **SOFT)
    elif tok in ("nose_dark", "nose_pink"):
        s.part(s.blob(cx, cy + 0.8, 0.8, 0.55, seed=98), "#2a2030" if tok == "nose_dark" else "#ff8aa0", **DET)
    elif tok == "husky_face":
        for side in (-1, 1):
            s.part(s.blob(cx + side * 2.1, cy - 0.5, 1.7, 2.1, seed=99), "#f8faff", **DET)
            s.part(s.blob(cx + side * 1.8, cy - 3.2, 0.6, 0.4, seed=100), "#f8faff", **DET)
        s.part(s.blob(cx, cy + 1.7, 2.4, 1.7, seed=101), "#f8faff", **DET)
    elif tok == "yeti_face":
        s.part(s.blob(cx, cy + 0.2, rx * 0.72, 3.0, seed=102), "#8fb8e8", **DET)
        for side in (-1, 1):
            s.part(s.poly([(cx + side * 0.8, cy + 2.6), (cx + side * 1.5, cy + 2.6), (cx + side * 1.15, cy + 1.6)]), BONE, **DET)
    elif tok == "shag":
        s.part(s.spikes(cx, cy, rx - 0.8, rx + 1.9, 15, 0.0, math.tau, seed=103), body, **SOFT)
    elif tok == "tusks":
        for side in (-1, 1):
            s.part(s.poly([(cx + side * 0.7, cy + 2.6), (cx + side * 1.8, cy + 2.6), (cx + side * 1.4, cy + 5.6)]), "#fff8e6", **SOFT)
            s.stroke([(cx + side * 2.0, cy + 1.5), (cx + side * 4.6, cy + 1.2)], 0.25, 0.15)
    elif tok == "rosettes":
        for dx, dy in ((-3.6, -2.0), (-1.2, -3.6), (1.6, -3.5), (3.7, -1.8), (-4.3, 1.0), (4.3, 1.0), (-3.2, 3.0), (3.3, 3.0)):
            s.part(s.blob(cx + dx, cy + dy, 0.75, 0.62, seed=104), "#4a5068", **DET)
            s.part(s.blob(cx + dx, cy + dy, 0.35, 0.28, seed=105), mix(body, "#a8b0c8", 0.4), **DET)
    elif tok == "flake_top":
        for a in (math.pi / 2, math.pi / 6, -math.pi / 6):
            ux, uy = math.cos(a) * 3.8, math.sin(a) * 3.8
            s.stroke([(cx - ux, top - 3.4 - uy), (cx + ux, top - 3.4 + uy)], 1.0, 1.0, "#7ac0f4")
            s.stroke([(cx - ux, top - 3.4 - uy), (cx + ux, top - 3.4 + uy)], 0.5, 0.5, "#f0fbff")
        s.part(s.blob(cx, top - 3.4, 0.9, 0.9, seed=106), "#eafaff", **DET)
    elif tok == "puffs":
        for dx, dy, r in ((-3.4, -3.4, 2.6), (0.2, -4.8, 3.0), (3.6, -3.2, 2.5), (-5.4, 0.4, 2.2), (5.6, 0.4, 2.3), (-3.6, 3.2, 2.1), (3.8, 3.2, 2.1)):
            s.part(s.blob(cx + dx, cy + dy, r, r * 0.9, seed=107), body, **SOFT)
    elif tok == "toucan_face":
        s.part(s.blob(cx, cy + 0.2, rx * 0.72, 3.4, seed=108), "#fff6dc", **DET)
    elif tok == "bigbill":
        s.part(s.blob(cx, cy + 2.0, 3.6, 1.7, seed=109), "#ffa02e", **SOFT)
        for dx in (-1.6, 0.2):
            s.stroke([(cx + dx, cy + 0.9), (cx + dx + 0.3, cy + 3.1)], 0.7, 0.5, "#ff6a2a")
        s.part(s.blob(cx + 2.9, cy + 2.2, 0.9, 0.9, seed=110), "#2a2430", **DET)
    elif tok == "belly_warm":
        s.part(s.blob(cx, cy + 2.2, rx * 0.68, 2.3, seed=111), "#ff9a5c", **DET)
    elif tok == "wings_butterfly":
        for side in (-1, 1):
            s.part(s.blob(cx + side * (rx - 0.2), cy - 3.0, 2.8, 3.8, seed=112, rot=side * 0.5), "#ff8ad0")
            s.part(s.blob(cx + side * (rx + 0.2), cy + 2.2, 2.1, 2.2, seed=113), "#ffc04a")
            s.part(s.blob(cx + side * (rx + 0.5), cy - 3.9, 1.1, 1.3, seed=114), "#8af0ff", **DET)
            s.part(s.blob(cx + side * (rx + 0.9), cy + 2.4, 0.7, 0.7, seed=115), "#e0508a", **DET)
    elif tok == "wings_feather":
        for side in (-1, 1):
            for i, col in enumerate(("#e4e0ff", "#ffe4f4", "#ffffff")):
                s.part(s.blob(cx + side * (rx + 1.2), cy + 1.0 - i * 1.5, 2.5, 0.95, seed=116 + i, rot=side * (-0.35 - i * 0.2)), col, **SOFT)
    elif tok == "mane_rainbow":
        for i, col in enumerate(("#ff7a9a", "#ffb05a", "#ffe46a", "#8ae08a", "#7ab8ff", "#c08aff")):
            a = math.pi * (1.22 + i * 0.112)
            s.part(s.blob(cx + math.cos(a) * 4.6, cy + math.sin(a) * 5.6, 1.5, 1.9, seed=119 + i), col, **SOFT)
    elif tok == "eagle_head":
        s.part(s.blob(cx, cy - 1.5, rx * 0.97, 3.5, seed=125), "#fbf8f0", **SOFT)
        for side in (-1, 1):
            s.stroke([(cx + side * 1.0, cy - 1.6), (cx + side * 3.4, cy - 2.6)], 0.7, 0.4, "#c89a30")
    elif tok == "horns_curl":
        for side in (-1, 1):
            s.part(s.tube([(cx + side * 1.8, top + 0.8), (cx + side * 3.2, top - 2.4), (cx + side * 5.8, top - 2.2), (cx + side * 6.0, top + 0.2)], 1.8, 0.7), "#c8a878", **SOFT)
    elif tok == "beard":
        s.part(s.poly([(cx - 1.3, cy + 3.0), (cx + 1.3, cy + 3.0), (cx + 0.2, cy + 5.8)]), "#d8c8a8", **SOFT)
    elif tok == "patches":
        s.part(s.blob(cx + 3.0, cy - 2.6, 2.1, 1.6, seed=126, rot=0.4), "#3a3038", **DET)
        s.part(s.blob(cx - 4.1, cy + 1.2, 1.2, 1.8, seed=127), "#3a3038", **DET)
        s.part(s.blob(cx - 1.4, cy - 4.0, 1.1, 0.7, seed=128), "#3a3038", **DET)
    elif tok == "bell":
        s.stroke([(cx - 3.8, cy + 3.3), (cx, cy + 4.0), (cx + 3.8, cy + 3.3)], 0.6, 0.6, "#c8443a")
        s.part(s.blob(cx, cy + 4.3, 1.0, 1.0, seed=129), GOLD, **SOFT)
    elif tok == "mane_short":
        s.part(s.spikes(cx, cy, 4.0, 7.0, 5, -math.pi * 0.66, -math.pi * 0.34, seed=130), "#4a4660", **SOFT)
    elif tok == "spikes_all":
        s.part(s.spikes(cx, cy, rx - 0.8, rx + 1.9, 13, 0.1, math.tau + 0.1, seed=131), "#f0a04a", **SOFT)
    elif tok == "curl_tail":
        s.part(s.tube([(cx + rx - 1.4, cy + 2.6), (cx + rx + 1.0, cy + 3.4), (cx + rx + 2.0, cy + 1.4), (cx + rx + 0.8, cy + 0.6)], 1.9, 0.9), body, **SOFT)
    elif tok == "crest_fin":
        for i in range(5):
            a = math.pi * (1.16 + i * 0.17)
            s.part(s.blob(cx + math.cos(a) * 5.0, cy + math.sin(a) * 5.2, 1.3, 1.9, seed=132 + i, rot=a + math.pi / 2), "#ffd86a", **SOFT)
    elif tok == "snout_tube":
        s.part(s.blob(cx, cy + 1.6, 1.8, 1.3, seed=137), mix(body, "#ffffff", 0.25), **SOFT)
        s.part(s.blob(cx, cy + 1.7, 0.7, 0.55, seed=138), "#a83a6a", **DET)
    elif tok == "wingcase":
        for dx, dy in ((3.6, -2.6), (4.5, 0.8), (1.5, -4.0)):
            for side in (-1, 1):
                s.part(s.blob(cx + side * dx, cy + dy, 0.95, 0.85, seed=139), "#2a2030", **DET)
        s.stroke([(cx, top + 0.3), (cx, top + 2.2)], 0.5, 0.4, "#2a2030")
        s.part(s.blob(cx, cy + 0.9, rx * 0.66, 3.0, seed=140), "#ffd9b8", **DET)
    elif tok in ("crest", "crest_fire"):
        col = "#ffb43a" if tok == "crest_fire" else dark
        for dx, h in ((-1.0, 2.6), (0.4, 3.4), (1.6, 2.4)):
            s.part(s.poly([(cx + dx - 0.6, top + 0.8), (cx + dx, top - h), (cx + dx + 0.6, top + 0.8)]), col)
        if tok == "crest_fire":
            s.glow(cx, top - 1.6, 4, "#ff7a2a", 0.5)
    elif tok == "fan":
        for i in range(5):
            a = math.pi + 0.3 + i * (math.pi - 0.6) / 4
            s.part(s.blob(cx + math.cos(a) * (rx + 1.4), cy - 1 + math.sin(a) * 6.0, 1.6, 1.6, seed=53 + i), "#2a8aa8")
    elif tok == "spout":
        s.stroke([(cx, top), (cx, top - 2.4)], 0.6, 0.4, "#bfe8ff")
        for side in (-1, 1):
            s.part(s.blob(cx + side * 1.4, top - 3.0, 0.8, 0.8, seed=58), "#bfe8ff", **DET)
    elif tok == "fin":
        s.part(s.poly([(cx - 1.4, top + 1.0), (cx + 0.6, top - 3.4), (cx + 2.0, top + 1.0)]), body)
    elif tok == "teeth":
        s.teeth(cx - 1.8, cx + 1.8, cy + 1.4, 3, 0.8)
    elif tok == "gills":
        for side in (-1, 1):
            for dy in (-1.6, 0.0, 1.6):
                s.part(s.blob(cx + side * (rx + 0.8), cy - 1.4 + dy, 1.2, 0.5, seed=59, rot=side * dy * 0.3), "#ff7ab0", **SOFT)
    elif tok == "trunk":
        s.part(s.tube([(cx, cy + 0.6), (cx - 0.4, cy + 3.4), (cx - 1.6, cy + 4.4)], 1.4, 0.9), body, **SOFT)
    elif tok == "tails":
        for a in (-0.5, 0.0, 0.5):
            s.part(s.blob(cx + rx + 1.6, cy + 1.0 + a * 4, 2.2, 1.0, seed=60, rot=a), BONE)
    elif tok == "facets":
        s.stroke([(cx - 3, cy - 2), (cx, cy + 1), (cx + 3, cy - 2)], 0.35, 0.25, "#a0c8ff")
        s.stroke([(cx, cy + 1), (cx, cy + 3.6)], 0.35, 0.25, "#a0c8ff")


def _follower(body_c, cheek_c, kind, h=20, frames=5):
    feats = PET.get(kind, [])
    behind = {"wings_small", "wings_bat", "wings_bug", "fan", "tails", "mane", "ears_floppy", "flippers", "claws", "gills", "ears_droopy", "peel_flaps",
              "tail_fluff", "tail_spot", "shag", "puffs", "wings_butterfly", "wings_feather", "spikes_all", "curl_tail", "crest_fin", "mane_rainbow", "mane_short"}

    def fn(f):
        s = sp(16, h, outer_ink=0.85, inner_ink=0.45)
        bob = 0.8 if f == 1 else 0.0
        sq = 1 if f == 3 else (-1 if f == 4 else 0)
        rx = 5.6 + (0.9 if sq > 0 else 0) - (0.4 if sq < 0 else 0)
        ry = 4.8 - (0.9 if sq > 0 else 0) + (0.9 if sq < 0 else 0)
        cy = h - 1.6 - ry + bob * 0.4 - (1.6 if sq < 0 else 0)
        top = cy - ry
        cx = 8
        for tok in feats:
            if tok in behind:
                _feature(s, kind, tok, cx, top, cy, rx, body_c, cheek_c)
        s.part(s.blob(cx, cy, rx, ry, seed=sum(map(ord, kind)) % 97, flat_bottom=None if sq < 0 else h - 1.4), body_c)
        if kind == "ghost":
            s.part(s.poly([(cx - rx, cy), (cx + rx, cy), (cx + rx, cy + ry + 0.4), (cx + 2, cy + ry - 0.8), (cx, cy + ry + 0.6),
                           (cx - 2, cy + ry - 0.8), (cx - rx, cy + ry + 0.4)]), body_c, ink=False, outline=True)
        for tok in feats:
            if tok not in behind:
                _feature(s, kind, tok, cx, top, cy, rx, body_c, cheek_c)
        happy = f == 2
        ey = cy - 0.6
        for side in (-1, 1):
            ex = cx + side * 2.2
            if happy:
                s.stroke([(ex - 0.9, ey + 0.3), (ex, ey - 0.6), (ex + 0.9, ey + 0.3)], 0.45, 0.35)
            else:
                s.eye(ex, ey, 0.75, 0.95, look=0.0)
                if "lids" in feats:  # (half shut: it's nearly asleep)
                    s.part(s.blob(ex, ey - 0.75, 1.15, 0.75, seed=92), mix(body_c, "#3a2244", 0.22), **DET)
                    s.stroke([(ex - 1.1, ey - 0.1), (ex + 1.1, ey - 0.1)], 0.35, 0.3)
            s.part(s.blob(ex + side * 1.0, ey + 1.6, 0.9, 0.6, seed=61), cheek_c, alpha=200, **DET)
        if happy:
            s.part(s.blob(cx, ey + 2.0, 1.0, 0.8, seed=62), "#3a2a2a", **DET)
        else:
            s.stroke([(cx - 0.7, ey + 1.6), (cx, ey + 2.0), (cx + 0.7, ey + 1.6)], 0.3, 0.25)
        return s
    return fn


# ============================================================================ mounts (30x24, face RIGHT)
# idle0, idle1, walk0 (= run0), walk1, jump/flap0, flap1

def _legs4(s, col, f, y0=15.0, y1=23.4, xs=(8.0, 11.6, 18.4, 22.0), w=2.2):
    k = (0.0, 0.0, 2.0, -2.0, 0.0, 0.0)[f]
    tuck = 3.0 if f >= 4 else 0.0
    for i, x in enumerate(xs):
        d = k if i % 2 == 0 else -k
        s.part(s.tube([(x, y0), (x + d, y1 - tuck)], w, w * 0.8), col)


MOUNT_FX = {  # kind -> (trail colour, impact colour)
    "lizard": ("#5fae44", "#a8f06a"), "yak": ("#f4f9ff", "#d8e8ff"), "bat": ("#8a5ac8", "#c89aff"),
    "horse": ("#c8a46a", "#f2c84b"), "turtle": ("#7fc8f0", "#bfe8ff"), "camel": ("#e8c890", "#f2d08a"),
    "saucer": ("#8fff6a", "#c8ff8a"),
}


def _mount(kind):
    """Frames 0-5 the base poses; 6-7 sprint, 8 pound (tucked, falling), 9 pound (the slam)."""
    base = _mount_base(kind)
    trail, impact = MOUNT_FX[kind]
    air = kind in ("bat", "saucer")

    def fn(f):
        if f < 6:
            return base(f)
        if f in (6, 7):  # sprint: the gallop poses, speed lines and the mount's own trail behind
            s = base(2 if f == 6 else 3)
            for i, y in enumerate((7.0, 11.0, 15.0)):
                x = 4.6 - i * 0.8 + (1.2 if f == 7 else 0.0)
                s.stroke([(x, y), (x - 3.6, y)], 0.45, 0.15)
            gy = 14.0 if air else 21.6
            for i in range(3):
                x = 3.0 - i * 1.0 + (0.8 if (i + f) % 2 else 0.0)
                y = gy - i * 1.6 - (0.6 if f == 7 else 0.0)
                r = 1.4 - i * 0.3
                if kind == "turtle":
                    s.part(s.drop(x, y - 2.0, r, r * 2.0, seed=i), trail, alpha=220, **SOFT)
                elif kind == "lizard":
                    s.part(s.blob(x, y, r * 1.2, r * 0.6, seed=i, rot=0.6), trail, **SOFT)
                else:
                    s.part(s.blob(x, y, r, r * 0.85, seed=i), trail, alpha=210, halftone=False)
            if kind == "saucer":
                s.glow(4, 13, 6, trail, 0.5)
            return s
        if f == 8:  # pound wind-up: tucked, about to drop
            s = base(4)
            for x in (8.0, 15.0, 22.0):
                s.stroke([(x, 0.4), (x, 3.4)], 0.5, 0.2)
            s.glow(15, 12, 10, impact, 0.3)
            return s
        s = base(0)  # the slam: the mount's own impact at its feet
        fy = 23.0
        if kind == "lizard":
            star4(s, 5.0, 19.0, 3.0, impact)
            star4(s, 25.0, 19.6, 2.4, impact)
        elif kind == "yak":
            for x0, x1 in ((15, 8), (15, 22), (15, 13)):
                s.stroke([(x0, fy), ((x0 + x1) / 2, fy - 0.4), (x1, fy - 0.2)], 0.5, 0.3)
            for x in (3.0, 27.0):
                s.part(s.blob(x, fy - 2.0, 2.4, 1.8, seed=int(x)), impact, alpha=220, halftone=False)
        elif kind == "bat":
            for r in (5.0, 8.0):
                s.stroke([(15 - r, fy - 1.0), (15 - r * 0.7, fy - r * 0.45), (15, fy - r * 0.55),
                          (15 + r * 0.7, fy - r * 0.45), (15 + r, fy - 1.0)], 0.5, 0.5, impact)
        elif kind == "horse":
            for x, a in ((5.0, -0.6), (9.0, -0.3), (21.0, 0.3), (25.0, 0.6)):
                s.stroke([(x, fy - 1.0), (x + a * 4.0, fy - 4.6)], 0.5, 0.15, impact)
            s.glow(15, fy - 1, 8, impact, 0.4)
        elif kind == "turtle":
            for x, h in ((4.0, 5.0), (8.0, 7.0), (22.0, 7.0), (26.0, 5.0)):
                s.part(s.drop(x, fy - h, 1.0, 2.4, seed=int(x)), impact, alpha=230, **SOFT)
        elif kind == "camel":
            for x, h in ((3.0, 6.0), (27.0, 6.0)):
                s.part(s.poly([(x - 2.4, fy), (x, fy - h), (x + 2.4, fy)]), impact, alpha=230, halftone=False)
        else:  # saucer: a beam slammed into the ground
            s.glow(15, fy - 3, 12, impact, 0.6)
            s.part(s.poly([(11, 15), (19, 15), (22, fy), (8, fy)]), impact, alpha=120, **DET)
        return s
    return fn


def _mount_base(kind):
    def fn(f):
        s = sp(30, 24)
        b = 0.5 if f == 1 else 0.0
        flap_up = f == 4
        if kind == "lizard":
            g = "#3fb07a"
            s.part(s.tube([(6, 14 + b), (2.4, 12.0), (1.0, 8.6)], 2.6, 1.0), g)
            _legs4(s, mix(g, "#1f1420", 0.2), f, y0=15.5, y1=21.8)
            s.part(s.blob(14, 13 + b, 9.4, 4.6, seed=70), g)
            s.part(s.blob(14, 15.6 + b, 6.0, 2.0, seed=71), "#c8f0a0", **DET)
            s.part(s.tube([(21, 11 + b), (24.6, 8.0 + b)], 3.4, 3.0), g)
            s.part(s.blob(26.0, 7.4 + b, 3.6, 2.6, seed=72), g)
            s.eye(26.6, 6.6 + b, 0.7, 0.8, look=0.6)
            s.part(s.blob(13, 8.8 + b, 3.6, 0.8, seed=73), "#8a3a4a", **SOFT)  # saddle
        elif kind == "yak":
            fur = "#6a4a3a"
            _legs4(s, "#3a2a22", f, w=2.4)
            s.part(s.blob(14, 13 + b, 10.4, 6.0, seed=74), fur)
            for x in range(6, 24, 3):
                s.stroke([(x, 17 + b), (x - 0.4, 19.6 + b)], 0.6, 0.3, mix(fur, "#1f1420", 0.4))
            s.part(s.blob(25.0, 12.0 + b, 3.8, 3.4, seed=75), fur)
            for side in (-1, 1):
                s.part(s.tube([(25 + side * 1.6, 9.6 + b), (25 + side * 4.0, 7.0 + b), (25 + side * 4.4, 9.0 + b)], 1.0, 0.5), BONE)
            s.eye(26.4, 11.6 + b, 0.6, 0.7, look=0.6)
            s.part(s.blob(14, 7.6 + b, 4.0, 0.9, seed=76), "#8a3a4a", **SOFT)
        elif kind == "bat":
            fur = "#4a2f6a"
            up = -6 if flap_up else (2 if f == 5 else -2)
            for side, dx in ((-1, 0), (1, 1)):
                s.part(s.poly([(14 + dx, 10), (8 + dx, 4 + up), (1 + dx, 8 + up * 0.5), (5 + dx, 13), (9 + dx, 12)]),
                       mix(fur, "#6e3a8a", 0.5))
            s.part(s.blob(15, 12 + b, 7.0, 4.4, seed=77), fur)
            s.part(s.blob(23, 11.0 + b, 3.4, 3.0, seed=78), fur)
            for side in (-1, 1):
                s.part(s.poly([(23 + side * 1.4, 9 + b), (23 + side * 2.4, 5.0 + b), (23 + side * 2.8, 9.6 + b)]), fur)
            s.eye(24.4, 10.6 + b, 0.6, 0.7, look=0.6)
            s.part(s.tube([(13, 16 + b), (12, 21)], 1.0), fur)
            s.part(s.tube([(18, 16 + b), (19, 21)], 1.0), fur)
            s.part(s.blob(15, 8.0 + b, 3.2, 0.8, seed=79), "#8a3a4a", **SOFT)
        elif kind == "horse":
            hide = "#8a5a3a"
            s.part(s.tube([(5, 11 + b), (2.0, 14.0), (2.4, 18.0)], 2.2, 1.0), "#3a2a22")
            _legs4(s, hide, f, w=1.8)
            s.part(s.blob(14, 12 + b, 9.0, 4.4, seed=80), hide)
            s.part(s.tube([(21, 10 + b), (24.0, 4.6 + b)], 4.0, 3.2), hide)
            s.part(s.blob(26.0, 4.4 + b, 3.4, 2.2, seed=81, rot=0.3), hide)
            s.part(s.spikes(22.4, 7.0 + b, 1.0, 3.0, 4, -math.pi * 1.0, -math.pi * 0.5, seed=82), "#3a2a22", **SOFT)
            s.eye(26.0, 3.8 + b, 0.55, 0.6, look=0.6)
            s.part(s.blob(14, 7.8 + b, 3.6, 0.8, seed=83), "#8a3a4a", **SOFT)
        elif kind == "turtle":
            skin = "#7ab06a"
            _legs4(s, skin, f, y0=16, y1=21.6, xs=(6.0, 10.0, 18.0, 22.0), w=2.6)
            s.part(s.blob(25.0, 14.0 + b, 3.6, 3.0, seed=84), skin)
            s.eye(26.4, 13.4 + b, 0.6, 0.7, look=0.6)
            s.part(s.blob(14, 12.0 + b, 10.4, 6.4, seed=85, flat_bottom=17.6), "#4a7a3a")
            for x in (9, 14, 19):
                s.stroke([(x, 7 + b), (x, 16.6)], 0.5, 0.3, "#2a4a22")
            s.part(s.blob(14, 6.0 + b, 3.6, 0.8, seed=86), "#8a3a4a", **SOFT)
        elif kind == "camel":
            hide = "#c89a5a"
            _legs4(s, hide, f, y0=14, w=1.8)
            s.part(s.blob(14, 12 + b, 9.0, 4.0, seed=87), hide)
            s.part(s.blob(11, 8.6 + b, 3.6, 3.0, seed=88), hide)
            s.part(s.blob(18, 8.6 + b, 3.6, 3.0, seed=89), hide)
            s.part(s.tube([(22, 11 + b), (25.6, 6.0 + b), (26.4, 3.6 + b)], 2.6, 2.0), hide)
            s.part(s.blob(27.0, 3.6 + b, 2.4, 1.8, seed=90), hide)
            s.eye(27.4, 3.0 + b, 0.5, 0.6, look=0.6)
            s.part(s.blob(14.5, 6.6 + b, 2.8, 1.0, seed=91), "#4a7ac8", **SOFT)
        elif kind == "saucer":
            s.part(s.blob(15, 8.0 + b, 5.6, 4.4, seed=92), "#9fe8c8", alpha=200, halftone=False)
            s.part(s.blob(15, 12.6 + b, 13.4, 3.0, seed=93), "#8a92a6")
            for i, x in enumerate((6, 11, 19, 24)):
                on = (i + f) % 2 == 0
                s.part(s.blob(x, 13.0 + b, 0.8, 0.7, seed=i), GOLD if on else "#4a4f66", **DET)
            if f >= 2:
                s.glow(15, 18 + b, 8, "#8fff6a", 0.4)
                s.part(s.poly([(12, 15.4 + b), (18, 15.4 + b), (20, 23.4), (10, 23.4)]), "#c8ff8a", alpha=110, **DET)
        return s
    return fn


# ============================================================================ registry: name -> (fn, frames)

MOUNTS = ("lizard", "yak", "bat", "horse", "turtle", "camel", "saucer")
# ink sheets with frames beyond the pixel set's: the mounts' sprint (6-7) and pound (8 tucked, 9 slam)
INK_ANIMS = {f"mount_{k}": {"sprint": [6, 2, 18, True], "pound": [8, 2, 1, False]} for k in MOUNTS}

def _sheets():
    import make_sprites
    out = {}
    for kind in ("rock", "snowball", "fire", "bone", "pellet", "cannonball", "venom", "egg"):
        out[f"ball_{kind}"] = (_ball(kind), 2)
    out.update({"laser": (laser, 2), "dodgeball": (dodgeball, 2), "ember": (ember, 2), "sun_disc": (sun_disc, 2),
                "hammer_shot": (hammer_shot, 1), "arrow": (arrow, 1), "geyser": (geyser, 3), "quake_slab": (quake_slab, 3),
                "saw": (saw, 2), "fan": (fan, 3), "bumper": (bumper, 2), "spring": (spring, 2), "plate": (plate, 2),
                "lever": (lever, 2), "item_box": (item_box, 3), "gift": (gift, 2), "pswitch": (pswitch, 2),
                "cage": (cage, 2), "sign": (sign, 1), "target": (target, 2), "coin": (coin, 4), "medal": (_crown(0), 4),
                "medal_2": (_crown(1), 4), "medal_3": (_crown(2), 4), "medal_4": (_crown(3), 4),
                "coin_ghost": (coin_ghost, 2),
                "checkpoint": (checkpoint, 2), "goal": (_goal("#4caf6a"), 2), "goal_red": (_goal("#c8443a"), 2),
                "poof": (poof, 4), "sparkle": (sparkle, 3), "bubble": (bubble, 1)})
    for name, cols in COIN_INK.items():
        out[name] = (_coin(*cols), 4)
    for k, draw in POWERS.items():
        out[f"power_{k}"] = (_power(draw), 2)
    for name, robe in (("guide_green", "#3f8a4a"), ("guide_blue", "#3f5abf"), ("guide_purple", "#6e3a8a")):
        out[name] = (_robe_guide(robe), 3)
    out.update({"guide_elder": (guide_elder, 3), "guide_mole": (guide_mole, 3), "guide_owl": (guide_owl, 3),
                "guide_wisp": (guide_wisp, 3), "guide_knight": (guide_knight, 3), "helper": (helper, 3)})
    out["sprout"] = (_follower("#ffe6a8", "#ffa0a0", "leaves", h=18), 3)
    for v, (body, cheek, kind) in enumerate(make_sprites.SPROUTS):
        out[f"sprout_v{v}"] = (_follower(body, cheek, kind), 5)
    for kind in MOUNTS:
        out[f"mount_{kind}"] = (_mount(kind), 10)
    for k, (name, _b, _d) in enumerate(SEED_INK):
        out[f"seed_{name}"] = (_seed(k), 4)
    return out


PROPS = _sheets()
