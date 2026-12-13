"""Every regular enemy in the ink style (see inkstyle.py and CultOfLambArtStyle/INK_STYLE_SYSTEM.md).

One function per sheet: f(frame) -> Sprite. Frame size (in old-grid units = atlas px / 2),
frame order and facing match the pixel sheets in make_sprites.py exactly, because the
game's animations and hitboxes are built from those. Most sheets face LEFT (the code sets
flip_h when moving right); thrower and bullet face RIGHT.

Designs are our own. A few enemies that used to look like a famous platformer's characters
(biting plant, angry stone block, bullet, walking bomb, cloud rider, shy ghost, "?" block)
were redesigned here as original creatures that do the same job.
"""
import math

from inkstyle import CURSE_RED, Sprite, mix, union

# flat little details: no ink line around them, no shading
DET = dict(ink=False, outline=False, halftone=False, rim=False, shade=False)
SOFT = dict(halftone=False)


def pancake(s, cx, y, w, color, eyes=(-2.3, 2.3), seed=1, extra=None):
    """The shared 'stomped flat' frame: a squashed body with X eyes."""
    body = s.blob(cx, y, w, 2.6, seed=seed, flat_bottom=y + 1.6)
    if extra is not None:
        body = union(body, extra)
    s.part(body, color, depth=0.4)
    for ex in eyes:
        s.x_eye(cx + ex, y - 0.2, 0.75, 0.5)


def legs(s, segs, color, w=1.3, w1=None):
    for pts in segs:
        s.part(s.tube(pts, w, w1 if w1 else w * 0.8), color, **SOFT)


# ============================================================================ walkers (20x20)
# frames: walk0, walk1, squash

def walker_beetle(f):
    s = Sprite(20, 20)
    shell, dark = "#7a4fd0", "#352b48"
    if f == 2:
        pancake(s, 10, 17, 8.6, shell)
        s.brand(14.5, 15.8, 0.55, 0.42)
        return s
    k = 1 if f == 1 else -1
    legs(s, [[(6 + i * 4, 14.5), (5 + i * 4 + k * (1 if i % 2 else -1), 18.4)] for i in range(3)], dark, 1.0)
    s.part(s.blob(5.0, 13.0, 3.6, 3.2, seed=7), dark)
    s.part(s.tube([(3.4, 10.6), (2.0, 7.4), (3.2, 5.6)], 1.1, 0.5), dark, **SOFT)  # horn
    s.part(s.blob(11.5, 11.2, 7.6, 5.8, seed=3, flat_bottom=15.6), shell)
    s.stroke([(11.6, 5.8), (11.9, 15.0)], 0.5, 0.3)
    s.gloss(8.6, 8.2, 2.0, 0.7)
    s.evil_eye(3.6, 12.6, 0.8, 0.9, color="#ffd23a", glow=False)
    s.brand(15.2, 9.0, 0.6)
    return s


def walker_penguin(f):
    s = Sprite(20, 20)
    navy, belly, orange = "#2b3a55", "#ece4d4", "#f08a2a"
    if f == 2:
        pancake(s, 10, 17, 8.4, navy)
        s.brand(14.6, 15.8, 0.55, 0.42)
        return s
    b = 0.6 if f == 1 else 0.0
    s.part(s.blob(7 - b, 18.4, 1.9, 0.9, seed=4), orange, **SOFT)
    s.part(s.blob(12.6 + b, 18.4, 1.9, 0.9, seed=5), orange, **SOFT)
    body = s.blob(10, 11 + b, 6.6, 7.4, seed=6, flat_bottom=18.0)
    s.part(body, navy)
    s.part(s.blob(9.2, 12.4 + b, 4.2, 5.4, seed=8), belly, ink=False, outline=False, halftone=False)
    s.part(s.tube([(15.6, 9.6 + b), (17.2, 13.6 + b)], 1.8, 0.8), navy, **SOFT)  # flipper
    s.part(s.poly([(4.6, 8.8 + b), (1.4, 9.8 + b), (4.6, 10.8 + b)]), orange, **SOFT)
    s.eye(6.4, 7.6 + b, 0.95, 1.2, look=-0.7)
    s.eye(10.2, 7.6 + b, 0.95, 1.2, look=-0.7)
    s.brand(13.6, 5.6 + b, 0.55)
    return s


def walker_goblin(f):
    s = Sprite(20, 20)
    skin, tunic, boot = "#7fb04a", "#7a4a34", "#3a2a22"
    if f == 2:
        pancake(s, 10, 17, 8.6, skin)
        s.brand(14.8, 15.8, 0.55, 0.42)
        return s
    k = 1 if f == 1 else 0
    legs(s, [[(7.5, 14), (7 - k, 18.6)], [(12.5, 14), (13 + k, 18.6)]], boot, 1.6, 1.4)
    s.part(s.blob(10, 12.4, 5.2, 3.6, seed=9, flat_bottom=15.4), tunic)
    s.part(s.poly([(5.2, 6.4), (0.8, 3.4), (1.6, 7.6), (5.4, 9.2)]), skin, **SOFT)
    s.part(s.poly([(14.8, 6.4), (19.2, 3.4), (18.4, 7.6), (14.6, 9.2)]), skin, **SOFT)
    s.part(s.blob(10, 7.2, 5.4, 4.6, seed=10), skin)
    s.evil_eye(7.6, 6.6, 0.9, 1.0, color="#ffd23a", glow=False)
    s.evil_eye(11.4, 6.6, 0.9, 1.0, color="#ffd23a", glow=False)
    s.stroke([(7.8, 9.4), (9.6, 10.0), (11.6, 9.2)], 0.45, 0.3)
    s.teeth(8.6, 10.2, 9.7, 2, 0.8)
    s.brand(13.2, 12.4, 0.55)
    return s


def walker_pumpkin(f):
    s = Sprite(20, 20)
    orange, stem, glow = "#e8781e", "#4a6a2a", "#ffd23a"
    if f == 2:
        pancake(s, 10, 17, 8.6, orange)
        s.brand(14.6, 15.8, 0.55, 0.42)
        return s
    h = 0.8 if f == 1 else 0.0
    legs(s, [[(7, 15.5 - h), (6.4, 18.6)], [(13, 15.5), (13.4, 18.6)]], "#3a5a24", 1.3)
    s.part(s.tube([(10, 5.4 - h), (10.6, 2.6 - h), (12.2, 1.6 - h)], 1.4, 0.8), stem, **SOFT)
    body = union(s.blob(10, 11 - h, 8.2, 6.4, seed=11), s.blob(5.8, 11 - h, 3.4, 5.6, seed=12),
                 s.blob(14.2, 11 - h, 3.4, 5.6, seed=13))
    s.part(body, orange)
    for x in (6.8, 13.2):
        s.stroke([(x, 5.6 - h), (x - 0.4 * (x - 10) / 3, 16.4 - h)], 0.4, 0.25, mix(orange, "#3a2244", 0.55))
    s.glow(10, 11 - h, 8, glow, 0.35)
    s.part(s.poly([(5, 10 - h), (8, 10 - h), (6.6, 7 - h)]), glow, **DET)
    s.part(s.poly([(11.6, 10 - h), (14.6, 10 - h), (13, 7 - h)]), glow, **DET)
    s.part(s.poly([(5.4, 12.4 - h), (14.6, 12.4 - h), (13, 14.6 - h), (11.4, 13.6 - h), (10, 14.8 - h),
                   (8.6, 13.6 - h), (7, 14.6 - h)]), glow, **DET)
    s.brand(15.4, 7.6 - h, 0.55)
    return s


def walker_cactus(f):
    s = Sprite(20, 20)
    g, boot, spine = "#4f9a4c", "#6a4030", "#f0ead0"
    if f == 2:
        pancake(s, 10, 17, 8.6, g)
        s.brand(14.6, 15.8, 0.55, 0.42)
        return s
    k = 1 if f == 1 else 0
    s.part(s.blob(7 - k, 18.0, 2.2, 1.3, seed=14), boot, **SOFT)
    s.part(s.blob(13 + k, 18.0, 2.2, 1.3, seed=15), boot, **SOFT)
    s.part(s.tube([(6.6, 11), (3.6, 10.6), (3.2, 7.4)], 2.2, 1.8), g, **SOFT)
    s.part(s.tube([(13.4, 12), (16.4, 11.8), (16.8, 9.6)], 2.2, 1.8), g, **SOFT)
    s.part(s.blob(10, 10.4, 4.4, 7.2, seed=16, flat_bottom=17.2), g)
    for x, y in ((7.4, 5.2), (12.6, 6.4), (8.0, 14.6), (12.4, 13.4), (3.0, 8.2), (17.0, 10.4)):
        s.stroke([(x, y), (x + (0.8 if x > 10 else -0.8), y - 0.6)], 0.32, 0.15, spine)
    s.stroke([(6.6, 7.0), (8.8, 7.8)], 0.5, 0.3)   # grumpy brows
    s.stroke([(11.2, 7.8), (13.4, 7.0)], 0.5, 0.3)
    s.eye(7.8, 9.2, 0.8, 1.0, look=-0.6)
    s.eye(12.0, 9.2, 0.8, 1.0, look=-0.6)
    s.stroke([(8.6, 12.2), (10.0, 11.6), (11.4, 12.2)], 0.4, 0.3)
    s.part(s.blob(10, 3.6, 1.6, 1.1, seed=17), "#e85a8a", **SOFT)  # a flower on top
    s.brand(12.6, 15.2, 0.5)
    return s


def walker_crab(f):
    s = Sprite(20, 20)
    red, claw = "#d9573a", "#e8704e"
    if f == 2:
        pancake(s, 10, 17, 8.6, red)
        s.brand(14.6, 15.8, 0.55, 0.42)
        return s
    k = 0.8 if f == 1 else -0.8
    legs(s, [[(5 + i * 3.2, 14.2), (4 + i * 3.6 + (k if i % 2 else -k), 18.6)] for i in range(4)], red, 0.9)
    s.part(s.blob(10, 12.4, 7.4, 4.4, seed=18, flat_bottom=16.0), red)
    for side in (-1, 1):
        cx = 10 + side * 7.6
        s.part(s.tube([(10 + side * 5.4, 12.0), (cx, 8.8 + k * side * 0.6)], 1.2, 1.0), red, **SOFT)
        s.part(union(s.blob(cx, 7.0 + k * side * 0.6, 2.2, 2.0, seed=19 + side),
                     s.poly([(cx - 0.6, 6.0), (cx + side * 1.2, 3.6), (cx + side * 2.0, 6.0)])), claw)
    for x in (8.0, 12.0):
        s.part(s.tube([(x, 9.4), (x, 6.2)], 0.7), red, **SOFT)
        s.part(s.blob(x, 5.6, 1.2, 1.3, seed=int(x)), "#f4ecd8", **SOFT)
        s.part(s.blob(x - 0.3, 5.7, 0.55, 0.75, seed=3), "#1f1420", **DET)
    s.stroke([(8.8, 13.2), (10, 13.8), (11.2, 13.2)], 0.4, 0.3)
    s.brand(14.4, 11.4, 0.5)
    return s


def walker_scarab(f):
    s = Sprite(20, 20)
    shell, gold, dark = "#2e8a84", "#e6b93c", "#22303a"
    if f == 2:
        pancake(s, 10, 17, 8.6, shell)
        s.brand(14.6, 15.8, 0.55, 0.42)
        return s
    k = 1 if f == 1 else -1
    legs(s, [[(6 + i * 4, 14.5), (5 + i * 4 + k * (1 if i % 2 else -1), 18.4)] for i in range(3)], dark, 1.0)
    s.part(s.blob(4.8, 13.2, 3.2, 2.8, seed=21), dark)
    s.part(s.blob(11.4, 11.0, 7.6, 6.0, seed=22, flat_bottom=15.6), shell)
    s.stroke([(11.4, 5.4), (11.6, 15.2)], 0.45, 0.3)
    s.part(s.blob(11.4, 9.4, 2.6, 1.6, seed=23), gold, **DET)  # sun-disc marking
    for a in range(7):
        t = math.pi + a * math.pi / 6
        s.stroke([(11.4 + math.cos(t) * 2.9, 9.4 + math.sin(t) * 1.9),
                  (11.4 + math.cos(t) * 4.2, 9.4 + math.sin(t) * 2.8)], 0.35, 0.2, gold)
    s.gloss(8.2, 7.6, 1.6, 0.6)
    s.evil_eye(3.4, 12.8, 0.7, 0.8, color="#7fe0ff", glow=False)
    s.brand(16.2, 12.6, 0.5)
    return s


def walker_martian(f):
    s = Sprite(20, 20)
    g, suit = "#8fd85a", "#6a6f8a"
    if f == 2:
        pancake(s, 10, 17, 8.6, g)
        s.brand(14.6, 15.8, 0.55, 0.42)
        return s
    k = 1 if f == 1 else 0
    legs(s, [[(8, 14.4), (7.4 - k, 18.6)], [(12, 14.4), (12.6 + k, 18.6)]], suit, 1.4)
    s.part(s.blob(10, 13.0, 3.6, 2.8, seed=24, flat_bottom=15.4), suit)
    for side in (-1, 1):
        s.part(s.tube([(10 + side * 2.6, 4.2), (10 + side * 4.4, 0.9 + k * 0.4)], 0.6, 0.45), g, **SOFT)
        s.part(s.blob(10 + side * 4.4, 0.9 + k * 0.4, 0.9, 0.9, seed=25), "#f2c84b", **SOFT)
    s.part(s.blob(10, 7.6, 5.6, 4.8, seed=26), g)
    for side in (-1, 1):
        x = 10 + side * 2.4
        s.part(s.blob(x, 7.6, 1.6, 2.2, seed=27, rot=side * 0.4), "#1f1420", **DET)
        s.part(s.blob(x - 0.5, 6.8, 0.45, 0.6, seed=28), "#fbf6ea", **DET)
    s.stroke([(9.0, 10.8), (10.0, 11.2), (11.0, 10.8)], 0.35, 0.25)
    s.brand(13.6, 4.8, 0.5)
    return s


# ============================================================================ spiky (20x18): walk0, walk1

def _spiky(f, body, spike, nose, seed):
    s = Sprite(20, 18)
    k = 1 if f == 1 else 0
    legs(s, [[(7, 14), (6.4 - k, 16.8)], [(13, 14), (13.6 + k, 16.8)]], mix(body, "#1f1420", 0.4), 1.3)
    s.part(s.spikes(11, 11, 4.2, 9.4, 9, math.pi * 0.95, math.pi * 2.08, seed=seed), spike)
    s.part(s.blob(10.4, 11.6, 7.2, 4.8, seed=seed, flat_bottom=15.6), body)
    s.part(s.blob(3.6, 12.2, 1.0, 0.9, seed=seed + 1), nose, **SOFT)
    s.eye(6.2, 10.6, 0.8, 1.0, look=-0.7)
    s.brand(12.6, 13.0, 0.5)
    return s


def spiky_hedgehog(f):
    return _spiky(f, "#c79a6a", "#6a4a34", "#1f1420", 31)


def spiky_icespike(f):
    return _spiky(f, "#bfe2f4", "#7fc8f0", "#2c3f8f", 33)


# ============================================================================ turtle -> Coilback (20x22)
# frames: walk0, walk1, shell, spin0, spin1. A slug-bodied crawler with a spiral shell.

def _spiral(s, cx, cy, r, phase, color):
    pts = []
    for i in range(40):
        t = i / 39
        a = phase + t * math.tau * 1.6
        rr = r * (1 - t * 0.85)
        pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
    s.stroke(pts, 0.6, 0.3, color)


def turtle(f):
    s = Sprite(20, 22)
    shell, slug = "#e0a046", "#b9a8c8"
    line = mix(shell, "#3a2244", 0.6)
    if f >= 2:
        spin = f >= 3
        ph = (0.0, 1.6, 3.4)[f - 2]
        s.part(s.blob(10, 15.2, 7.4, 6.6, seed=41, flat_bottom=21.4), shell, depth=0.3)
        _spiral(s, 10.4, 15.0, 5.6, ph, line)
        if not spin:  # something peeks out of the opening
            s.part(s.blob(5.2, 19.0, 1.6, 1.3, seed=42), "#1f1420", **DET)
            s.evil_eye(5.2, 19.0, 0.55, 0.55, color="#ffd23a", glow=False, slit=False)
        else:
            for y in (13.0, 16.4, 19.4):
                s.stroke([(18.6, y), (19.8, y)], 0.4, 0.2)
        s.brand(13.6, 11.6, 0.55)
        return s
    k = 0.8 if f == 1 else 0.0
    body = union(s.blob(9.4, 18.4, 8.4 + k, 2.8, seed=43, flat_bottom=20.8),
                 s.tube([(4.0, 17.4), (2.8, 13.0)], 3.4, 2.6))
    s.part(body, slug)
    s.part(s.tube([(2.4, 12.0), (1.6, 9.0)], 0.6), slug, **SOFT)  # eye stalks
    s.part(s.tube([(3.8, 12.2), (4.6, 9.2)], 0.6), slug, **SOFT)
    s.eye(1.6, 8.6, 0.85, 0.95, look=-0.6)
    s.eye(4.7, 8.8, 0.85, 0.95, look=-0.6)
    s.part(s.blob(11.6, 11.8, 6.6, 6.2, seed=41, flat_bottom=17.6), shell, depth=0.3)
    _spiral(s, 12.0, 11.6, 5.0, 0.0, line)
    s.stroke([(2.6, 15.6), (3.6, 16.0)], 0.35, 0.25)
    s.brand(15.4, 8.0, 0.55)
    return s


# ============================================================================ flyers (22x16): fly0, fly1

def _wing(s, x, y, span, up, color, membrane=False, seed=0):
    tip_y = y - 5.8 if up else y + 3.6
    if membrane:
        pts = [(x, y - 0.6), (x + span * 0.5, tip_y - 0.8), (x + span, tip_y + 0.6), (x + span * 0.72, y + 0.6),
               (x + span * 0.45, y + 0.2), (x + span * 0.22, y + 1.2)]
    else:
        pts = [(x, y - 0.8), (x + span * 0.6, tip_y), (x + span, tip_y + 1.6), (x + span * 0.55, y + 1.2)]
    s.part(s.poly(pts), color, **SOFT)


def flyer_bird(f):
    s = Sprite(22, 16)
    red = "#d65a48"
    up = f == 0
    s.part(s.blob(11, 9.6, 6.0, 4.6, seed=51), red)
    s.part(s.poly([(5.6, 8.4), (2.4, 9.6), (5.6, 10.6)]), "#f2c84b", **SOFT)
    s.part(s.poly([(16.4, 8.4), (20.6, 7.0), (19.8, 10.2), (16.4, 10.6)]), mix(red, "#3a2244", 0.3), **SOFT)
    _wing(s, 9.6, 8.6, 8.4, up, mix(red, "#ece4d4", 0.2))
    s.eye(7.8, 8.2, 0.8, 0.95, look=-0.7)
    s.stroke([(6.6, 6.6), (8.6, 7.0)], 0.4, 0.25)
    s.brand(13.0, 12.0, 0.5)
    return s


def flyer_bat(f):
    s = Sprite(22, 16)
    fur = "#4a2f6a"
    up = f == 0
    for side in (-1, 1):
        tip = 3.0 if up else 13.0
        s.part(s.poly([(11, 8.4), (11 + side * 4.6, tip), (11 + side * 10.4, tip + 2.4), (11 + side * 8.0, 10.6),
                       (11 + side * 5.6, 9.6), (11 + side * 3.0, 11.0)]), mix(fur, "#6e3a8a", 0.5), **SOFT)
    s.part(s.blob(11, 9.0, 3.6, 3.4, seed=52), fur)
    s.part(s.poly([(8.6, 7.0), (8.4, 3.4), (10.2, 6.0)]), fur, **SOFT)
    s.part(s.poly([(13.4, 7.0), (13.6, 3.4), (11.8, 6.0)]), fur, **SOFT)
    s.evil_eye(9.7, 8.6, 0.65, 0.75, color="#ffd23a", glow=False)
    s.evil_eye(12.3, 8.6, 0.65, 0.75, color="#ffd23a", glow=False)
    s.teeth(10.2, 11.8, 10.7, 2, 1.0)
    s.brand(11.0, 12.0, 0.4, 0.4)
    return s


def flyer_vulture(f):
    s = Sprite(22, 16)
    brown, skin = "#6a4a3a", "#e3a092"
    up = f == 0
    s.part(s.blob(12, 9.6, 6.0, 4.0, seed=53), brown)
    s.part(s.blob(12.0, 6.6, 3.6, 1.4, seed=54), "#ece4d4", **SOFT)  # ruff
    s.part(s.tube([(9.6, 6.4), (6.2, 5.6)], 1.3), skin, **SOFT)
    s.part(s.blob(4.8, 5.8, 2.2, 1.9, seed=55), skin)
    s.part(s.poly([(3.0, 5.4), (0.8, 6.8), (2.8, 7.2)]), "#e6b93c", **SOFT)
    _wing(s, 10.4, 8.6, 9.6, up, mix(brown, "#1f1420", 0.25))
    s.evil_eye(4.4, 5.4, 0.55, 0.6, color="#ffd23a", glow=False)
    s.brand(15.6, 12.2, 0.5)
    return s


def flyer_gull(f):
    s = Sprite(22, 16)
    white, grey = "#ece4d4", "#8a92a6"
    up = f == 0
    s.part(s.blob(11.6, 9.4, 6.2, 3.6, seed=56), white)
    s.part(s.poly([(17.0, 8.4), (21.0, 7.4), (20.4, 10.0)]), grey, **SOFT)
    s.part(s.poly([(5.8, 8.4), (2.0, 9.2), (5.8, 10.0)]), "#f2c84b", **SOFT)
    _wing(s, 9.6, 8.4, 9.4, up, grey)
    s.eye(7.4, 8.0, 0.7, 0.8, look=-0.7)
    s.stroke([(6.4, 6.8), (8.4, 7.4)], 0.4, 0.25)
    s.brand(14.0, 11.4, 0.45)
    return s


def flyer_saucer(f):
    s = Sprite(22, 16)
    metal, dome = "#8a92a6", "#9fe8c8"
    s.part(s.blob(11, 6.6, 4.4, 3.8, seed=57), dome, alpha=200, halftone=False)
    s.part(s.blob(11, 7.4, 2.2, 1.8, seed=58), "#8fd85a", **SOFT)
    s.part(s.blob(10.2, 7.0, 0.5, 0.7, seed=3), "#1f1420", **DET)
    s.part(s.blob(11.8, 7.0, 0.5, 0.7, seed=4), "#1f1420", **DET)
    s.part(s.blob(11, 10.2, 9.6, 2.6, seed=59), metal)
    for i, x in enumerate((5.0, 9.0, 13.0, 17.0)):
        on = (i + f) % 2 == 0
        s.part(s.blob(x, 10.6, 0.7, 0.6, seed=i), "#f2c84b" if on else "#4a4f66", **DET)
        if on:
            s.glow(x, 10.6, 2.4, "#f2c84b", 0.4)
    s.brand(15.6, 8.6, 0.45, 0.4)
    return s


# ============================================================================ hoppers (20x18): idle, jump

def hopper_frog(f):
    s = Sprite(20, 18)
    g, belly = "#5fae4a", "#d8e6a0"
    if f == 0:
        s.part(s.blob(5.6, 15.4, 3.4, 2.0, seed=61), g)
        s.part(s.blob(14.4, 15.4, 3.4, 2.0, seed=62), g)
        s.part(s.blob(10, 11.6, 7.2, 4.8, seed=63, flat_bottom=16.4), g)
        s.part(s.blob(10, 13.4, 4.4, 2.6, seed=64), belly, ink=False, outline=False, halftone=False)
        y = 7.2
    else:
        legs(s, [[(6.6, 11.6), (4.4, 15.4), (5.6, 17.4)], [(13.4, 11.6), (15.6, 15.4), (14.4, 17.4)]], g, 2.0, 1.4)
        s.part(s.blob(10, 8.6, 5.4, 5.6, seed=65), g)
        s.part(s.blob(10, 10.2, 3.2, 3.0, seed=66), belly, ink=False, outline=False, halftone=False)
        y = 4.4
    for x in (6.6, 13.4):
        s.part(s.blob(x, y, 2.0, 1.9, seed=int(x)), g)
        s.eye(x, y, 1.0, 1.1, look=-0.5)
    s.stroke([(7.6, y + 3.6), (10, y + 4.4), (12.4, y + 3.6)], 0.45, 0.3)
    s.brand(14.4, y + 4.8, 0.5)
    return s


def hopper_bunny(f):
    s = Sprite(20, 18)
    fur = "#ece4d4"
    lift = 0.0 if f == 0 else 2.6
    for x, a in ((8.0, -0.25), (12.0, 0.25)):
        s.part(s.blob(x, 4.2 - lift * 0.4, 1.4, 3.6, seed=int(x), rot=a), fur)
        s.part(s.blob(x, 4.4 - lift * 0.4, 0.6, 2.4, seed=2, rot=a), "#e3a0b4", **DET)
    if f == 0:
        s.part(s.blob(10, 13.0, 6.0, 4.0, seed=67, flat_bottom=16.6), fur)
    else:
        legs(s, [[(8, 12), (6.6, 16.8)], [(12, 12), (13.4, 16.8)]], fur, 2.0, 1.6)
        s.part(s.blob(10, 11.0, 4.6, 3.6, seed=68), fur)
    s.part(s.blob(10, 9.0 - lift * 0.5, 4.2, 3.4, seed=69), fur)
    s.evil_eye(8.2, 8.6 - lift * 0.5, 0.75, 0.9, color=CURSE_RED, glow=True, slit=False)
    s.evil_eye(11.8, 8.6 - lift * 0.5, 0.75, 0.9, color=CURSE_RED, glow=True, slit=False)
    s.teeth(9.4, 10.6, 10.8 - lift * 0.5, 2, 0.9)
    return s  # (the red eyes are this one's brand)


# ============================================================================ plant -> Snapvine (20x30): bite0, bite1

def plant(f):
    s = Sprite(20, 30)
    stalk, leaf, bulb, tongue = "#4f7a3a", "#5f9a44", "#5a2a5e", CURSE_RED
    s.part(s.tube([(10, 29.6), (10.6, 22), (9.2, 15)], 1.8, 1.4), stalk, **SOFT)
    s.part(s.poly([(10.4, 25), (4.0, 22.6), (2.6, 25.4), (6.2, 26.2)]), leaf)
    s.part(s.poly([(10.4, 22.4), (16.6, 19.8), (17.8, 22.6), (14.2, 23.6)]), leaf)
    for x, y in ((9.6, 19.6), (11.2, 26.6)):
        s.stroke([(x, y), (x + 1.4, y - 0.8)], 0.4, 0.15)
    open_ = f == 0
    if open_:
        jaw_top = s.poly([(2.4, 9.6), (5.0, 3.0), (10.0, 1.0), (15.4, 3.0), (17.8, 9.6), (13.6, 7.4), (6.4, 7.4)])
        jaw_bot = s.poly([(3.0, 10.2), (6.4, 10.6), (13.6, 10.6), (17.0, 10.2), (15.0, 15.4), (10.0, 17.0),
                          (5.0, 15.4)])
        s.part(s.blob(10, 9.6, 6.2, 2.8, seed=71), "#2a1430", **DET)
        s.part(jaw_bot, bulb)
        s.part(jaw_top, bulb)
        s.teeth(4.0, 16.0, 7.8, 6, 2.0)
        s.teeth(4.6, 15.4, 10.8, 5, 1.6, down=False)
        s.part(s.tube([(10.4, 10.4), (12.8, 11.6), (14.4, 13.8)], 1.3, 0.6), tongue, **SOFT)
    else:
        s.part(s.blob(10, 9.6, 7.0, 6.6, seed=72, flat_bottom=16.4), bulb)
        s.stroke([(3.6, 9.4), (6.0, 10.4), (8.0, 9.6), (10.0, 10.6), (12.0, 9.6), (14.0, 10.4), (16.4, 9.4)],
                 0.55, 0.4)
        s.teeth(5.6, 14.4, 10.0, 4, 1.2)
    s.part(s.spikes(10, 9.6, 6.0, 8.4, 5, -math.pi * 0.85, -math.pi * 0.15, seed=73), bulb, **SOFT)
    s.brand(14.2, 5.0 if open_ else 6.0, 0.6)
    return s


# ============================================================================ crusher -> Grudge Stone (48x56): idle, angry

def crusher(f):
    s = Sprite(48, 56, outer_ink=1.3, inner_ink=0.7)
    stone, moss, rope = "#8a8aa0", "#6f8a44", "#5a3a2c"
    angry = f == 1
    body = s.poly([(4.0, 6.0), (11.0, 2.2), (24.0, 1.2), (37.0, 2.4), (44.2, 6.8), (45.6, 30.0), (44.4, 53.4),
                   (24.0, 54.6), (3.6, 53.2), (2.4, 30.0)])
    s.part(body, stone, depth=0.18)
    s.part(s.blob(24, 3.4, 15.0, 2.6, seed=81), moss, **SOFT)
    for x in (9, 18, 29, 38):
        s.part(s.drop(x, 4.0, 1.6, 2.6 + (x % 3), seed=x), moss, **SOFT)
    # carved rune spirals on the cheeks
    for cx in (10.5, 37.5):
        pts = [(cx + math.cos(i / 6) * (3.6 - i * 0.07), 40 + math.sin(i / 6) * (3.6 - i * 0.07)) for i in range(48)]
        s.stroke(pts, 0.6, 0.4, mix(stone, "#1f1420", 0.45))
    # rope band
    s.part(s.poly([(2.6, 44.6), (45.4, 43.2), (45.4, 46.6), (2.6, 48.0)]), rope, halftone=False)
    s.part(s.blob(24, 45.6, 1.6, 2.2, seed=82), rope)
    cr = mix(stone, "#1f1420", 0.6)
    s.stroke([(30.0, 8.0), (32.0, 13.0), (30.6, 16.6)], 0.55, 0.3, cr)
    s.stroke([(8.0, 26.0), (11.6, 30.0)], 0.5, 0.3, cr)
    if angry:
        s.glow(24, 22, 22, CURSE_RED, 0.35)
        s.part(s.poly([(9.0, 19.0), (24.0, 16.4), (39.0, 19.0), (34.0, 25.6), (14.0, 25.6)]), "#1f1420", **DET)
        s.evil_eye(24, 21.4, 6.4, 2.6, color=CURSE_RED, glow=True)
        s.part(s.poly([(10.0, 31.0), (16.0, 34.0), (21.0, 31.4), (27.0, 34.6), (32.0, 31.0), (38.0, 33.6),
                       (37.0, 38.0), (11.0, 38.0)]), "#2a1420", **DET)
        s.teeth(11.6, 36.4, 32.0, 7, 2.6, color="#d8d0c0")
        s.teeth(12.6, 35.4, 37.6, 6, 2.0, down=False, color="#d8d0c0")
        for x0, y0, x1, y1 in ((20.0, 7.0, 17.0, 14.0), (36.0, 26.0, 41.0, 34.0)):
            s.stroke([(x0, y0), (x1, y1)], 0.7, 0.3, CURSE_RED)
    else:
        s.stroke([(17.0, 21.4), (24.0, 23.4), (31.0, 21.4)], 1.0, 0.6)  # its one eye, closed (carved): angry opens it
        s.stroke([(17.0, 34.0), (24.0, 33.0), (31.0, 34.0)], 0.8, 0.5)
        s.brand(39.0, 12.0, 1.1, 0.8)
    return s


# ============================================================================ throwers (20x26): idle, throw (face RIGHT)

def thrower_goblin(f):
    s = Sprite(20, 26)
    skin, tunic, boot = "#7fb04a", "#7a4a34", "#3a2a22"
    legs(s, [[(8, 19.6), (7.4, 25.2)], [(12, 19.6), (12.8, 25.2)]], boot, 1.7, 1.5)
    s.part(s.blob(10, 16.4, 5.0, 4.6, seed=91, flat_bottom=20.4), tunic)
    if f == 0:
        s.part(s.tube([(6.0, 15.0), (4.6, 19.4)], 1.4, 1.2), skin, **SOFT)
        s.part(s.tube([(14.0, 15.0), (15.4, 19.0)], 1.4, 1.2), skin, **SOFT)
    else:
        s.part(s.tube([(6.0, 15.0), (3.0, 11.0), (3.6, 7.8)], 1.4, 1.2), skin, **SOFT)
        s.part(s.tube([(14.0, 15.0), (17.0, 13.0)], 1.4, 1.2), skin, **SOFT)
    s.part(s.poly([(5.2, 8.0), (1.0, 5.0), (1.8, 9.2), (5.4, 10.8)]), skin, **SOFT)
    s.part(s.poly([(14.8, 8.0), (19.0, 5.0), (18.2, 9.2), (14.6, 10.8)]), skin, **SOFT)
    s.part(s.blob(10, 8.8, 5.4, 4.6, seed=92), skin)
    s.evil_eye(9.0, 8.2, 0.9, 1.0, color="#ffd23a", glow=False)
    s.evil_eye(12.8, 8.2, 0.9, 1.0, color="#ffd23a", glow=False)
    s.stroke([(9.0, 11.0), (11.0, 11.6), (13.2, 10.8)], 0.45, 0.3)
    s.teeth(10.4, 12.0, 11.3, 2, 0.8)
    s.brand(7.0, 16.0, 0.55)
    return s


def thrower_snowman(f):
    s = Sprite(20, 26)
    snow, coal, stick, scarf = "#eef4fa", "#1f1420", "#5a3a2c", "#6e3a8a"
    if f == 0:
        s.part(s.tube([(6.0, 14.4), (2.2, 12.6), (1.4, 10.4)], 0.8, 0.5), stick, **SOFT)
        s.part(s.tube([(14.0, 14.4), (17.8, 13.0), (18.6, 15.4)], 0.8, 0.5), stick, **SOFT)
    else:
        s.part(s.tube([(6.0, 14.4), (2.2, 15.6)], 0.8, 0.5), stick, **SOFT)
        s.part(s.tube([(14.0, 14.0), (16.6, 9.6), (16.0, 6.6)], 0.8, 0.5), stick, **SOFT)
    s.part(s.blob(10, 21.0, 6.6, 4.6, seed=93, flat_bottom=25.4), snow)
    s.part(s.blob(10, 14.4, 5.0, 3.8, seed=94), snow)
    s.part(s.blob(10, 8.0, 4.2, 3.8, seed=95), snow)
    s.part(s.poly([(5.6, 10.8), (14.4, 10.8), (14.2, 12.4), (5.8, 12.4)]), scarf, halftone=False)
    s.part(s.tube([(12.4, 12.0), (13.6, 15.6)], 1.4, 1.0), scarf, **SOFT)
    for y in (14.2, 16.6, 19.6):
        s.part(s.blob(10, y, 0.6, 0.6, seed=int(y)), coal, **DET)
    s.evil_eye(8.6, 7.4, 0.75, 0.8, color="#7fe0ff", glow=True, slit=False)
    s.evil_eye(11.8, 7.4, 0.75, 0.8, color="#7fe0ff", glow=True, slit=False)
    s.stroke([(8.2, 9.6), (9.0, 10.0), (10.0, 9.7), (11.0, 10.0), (12.0, 9.6)], 0.4, 0.3)
    s.brand(13.6, 20.0, 0.6)
    return s


# ============================================================================ cannon -> Rootmortar (32x32): idle, fire

def cannon(f):
    s = Sprite(32, 32, outer_ink=1.1)
    bark, iron, rope = "#6a4a34", "#4a4f66", "#5a3a2c"
    fire = f == 1
    s.part(s.blob(16, 27.4, 14.0, 3.6, seed=101, flat_bottom=31.2), "#4a3226")  # root base
    for x0, x1 in ((4.0, 1.2), (28.0, 30.8), (11.0, 9.0)):
        s.part(s.tube([(x0, 28.4), (x1, 31.0)], 1.6, 0.8), "#4a3226", **SOFT)
    s.part(s.blob(16, 15.4, 12.6, 12.4, seed=102, flat_bottom=28.6), bark, depth=0.2)
    for y in (6.6, 24.4):
        s.part(s.poly([(4.0, y - 1.0), (28.0, y - 1.0), (28.0, y + 1.2), (4.0, y + 1.2)]), iron, halftone=False)
    s.part(s.blob(16, 15.0, 8.2, 8.0, seed=103), iron)
    s.part(s.blob(16, 15.4, 5.8, 5.6, seed=104), "#120a14", **DET)
    if fire:
        s.glow(16, 15.4, 14, "#ff9a2a", 0.6)
        s.part(s.blob(16, 15.4, 4.2, 4.0, seed=105), "#ffb43a", **DET)
        s.part(s.blob(16, 15.4, 2.2, 2.0, seed=106), "#fff1c8", **DET)
        for a in range(6):
            t = a * math.tau / 6 + 0.3
            s.stroke([(16 + math.cos(t) * 9.4, 15.4 + math.sin(t) * 9.0),
                      (16 + math.cos(t) * 12.0, 15.4 + math.sin(t) * 11.6)], 0.6, 0.2, "#ffb43a")
    s.part(s.tube([(4.6, 12.0), (4.4, 19.0)], 1.0), rope, **SOFT)
    s.part(s.tube([(27.4, 12.0), (27.6, 19.0)], 1.0), rope, **SOFT)
    s.brand(24.0, 4.6 if not fire else 4.0, 0.9, 0.6)
    return s


# ============================================================================ bullet -> Howler shot (16x12, faces RIGHT)

def bullet(f):
    s = Sprite(16, 12, outer_ink=0.8)
    iron = "#4a4f66"
    for i, (x, r) in enumerate(((2.4, 1.4), (4.6, 1.9))):
        s.part(s.blob(x - f * 0.6, 6.0 + (0.6 if (i + f) % 2 else -0.6), r, r, seed=i), "#b9b0c8", alpha=170,
               **DET)
    s.part(s.spikes(9.4, 6.0, 3.0, 5.6, 6, math.pi * 0.55, math.pi * 1.45, seed=111), iron, **SOFT)
    s.part(s.blob(9.6, 6.0, 4.2, 3.8, seed=112), iron)
    s.part(s.blob(12.4, 6.6, 1.6, 1.3 + f * 0.4, seed=113), "#2a1420", **DET)
    s.teeth(11.2, 13.6, 5.4, 2, 0.8)
    s.evil_eye(10.6, 4.4, 0.7, 0.7, color=CURSE_RED, glow=True, slit=True)
    return s


# ============================================================================ ghost -> Shroudling (24x22)
# frames: chase0, chase1, shy0, shy1. A tattered sheet with a dripping hem.

def ghost(f):
    s = Sprite(24, 22, outer_ink=0.9)
    sheet = "#e6e0f0"
    shy = f >= 2
    sway = 0.8 if f % 2 else -0.8
    hem = [(4.0, 11.0)]
    for i in range(7):
        x = 4.0 + i * 2.6
        hem += [(x + 1.3, 19.4 + sway * (1 if i % 2 else -1) + (1.6 if i % 2 else 0)), (x + 2.6, 17.2)]
    hem += [(20.4, 11.0)]
    body = union(s.blob(12, 9.4, 8.4, 7.6, seed=121), s.poly(hem))
    s.part(body, sheet, alpha=235 if not shy else 200)
    if shy:
        s.part(s.poly([(4.6, 6.0), (12.4, 4.6), (19.6, 6.4), (18.6, 11.4), (12.0, 10.0), (5.6, 11.2)]),
               mix(sheet, "#3a2244", 0.12), halftone=False)  # the fold it hides behind
        s.stroke([(6.0, 10.6), (12.0, 9.4), (18.4, 10.8)], 0.45, 0.3)
        s.part(s.blob(9.0, 13.4, 1.4, 0.8, seed=2), "#2a1430", **DET)
    else:
        for x in (8.4, 14.6):
            s.part(s.blob(x, 8.6, 2.0, 2.6, seed=int(x)), "#2a1430", **DET)
            s.evil_eye(x - 0.4, 9.0, 0.55, 0.6, color=CURSE_RED, glow=True, slit=False)
        s.part(s.blob(11.4, 14.0, 2.2, 1.6 + (0.4 if f else 0), seed=5), "#2a1430", **DET)
    return s


# ============================================================================ skeleton (20x24)
# frames: walk0, walk1, pile, pile-shake, rise

BONE = "#ece4d4"


def _skull(s, cx, cy, r, jaw=0.0):
    s.part(s.blob(cx, cy, r, r * 0.9, seed=131), BONE)
    s.part(s.blob(cx + 0.2, cy + r * 0.8 + jaw, r * 0.6, r * 0.32, seed=132), BONE, **SOFT)
    for dx in (-r * 0.42, r * 0.38):
        s.part(s.blob(cx + dx - 0.3, cy + r * 0.05, r * 0.3, r * 0.34, seed=133), "#1f1420", **DET)
        s.glow(cx + dx - 0.3, cy + r * 0.1, r * 0.5, CURSE_RED, 0.5)
        s.part(s.blob(cx + dx - 0.4, cy + r * 0.12, r * 0.1, r * 0.1, seed=134), "#ff6a4a", **DET)


def _bones_pile(s, shake=0.0):
    for (x0, y0, x1, y1) in ((3.0, 22.0, 11.0, 19.6), (8.0, 23.0, 17.0, 21.0), (5.0, 20.0, 15.0, 22.6),
                             (12.0, 19.4, 18.0, 23.0)):
        s.part(s.tube([(x0 + shake, y0), (x1 + shake, y1)], 1.0), BONE, **SOFT)
        for x, y in ((x0, y0), (x1, y1)):
            s.part(s.blob(x + shake, y, 0.9, 0.9, seed=int(x * 3)), BONE, **SOFT)
    _skull(s, 9.6 + shake * 1.5, 17.4, 2.8, jaw=0.4)


def skeleton(f):
    s = Sprite(20, 24)
    if f in (2, 3):
        _bones_pile(s, 0.0 if f == 2 else 0.8)
        s.brand(15.0, 18.0, 0.5)
        return s
    rise = f == 4
    k = 1 if f == 1 else 0
    if rise:
        _bones_pile(s)
        top = 9.0
    else:
        legs(s, [[(9, 15.6), (8.0 - k, 23.4)], [(11.4, 15.6), (12.4 + k, 23.4)]], BONE, 0.9)
        top = 3.4
    s.part(s.tube([(10.2, top + 5.6), (10.2, top + 12.4)], 1.0), BONE, **SOFT)  # spine
    for i in range(3):
        y = top + 7.0 + i * 1.6
        s.part(s.tube([(7.6, y), (12.8, y)], 0.7), BONE, **SOFT)
    s.part(s.tube([(8.0, top + 7.2), (5.0 + k, top + 11.4), (4.4, top + 13.6)], 0.8), BONE, **SOFT)
    s.part(s.tube([(12.4, top + 7.2), (15.0 - k, top + 11.2), (16.0, top + 13.0)], 0.8), BONE, **SOFT)
    _skull(s, 9.6, top + 2.6, 3.2)
    s.brand(13.6, top + 0.2, 0.5)
    return s


# ============================================================================ drake (28x22): fly0, fly1, spit

def drake(f):
    s = Sprite(28, 22)
    scale, belly, wingc = "#d8573a", "#f2c84b", "#8a2a3a"
    up = f != 1
    tip = 1.4 if up else 18.4
    s.part(s.poly([(14.0, 9.6), (17.4, tip + 1.0), (23.6, tip), (21.4, 10.6), (18.0, 12.0)]), wingc, **SOFT)
    s.part(s.tube([(18.6, 13.0), (23.6, 14.4), (26.6, 11.6)], 2.6, 0.6), scale, **SOFT)  # tail
    s.part(s.poly([(26.2, 11.4), (27.8, 9.4), (27.6, 12.6)]), CURSE_RED, **SOFT)
    s.part(s.blob(15.0, 12.4, 5.6, 4.2, seed=141), scale)
    s.part(s.blob(14.2, 14.2, 3.4, 2.0, seed=142), belly, ink=False, outline=False, halftone=False)
    s.part(s.tube([(11.4, 11.0), (8.4, 9.0)], 2.6, 2.2), scale, **SOFT)
    jaw = 1.6 if f == 2 else 0.0
    s.part(s.blob(6.4, 8.4, 3.8, 2.8, seed=143), scale)
    s.part(s.poly([(4.6, 9.6), (1.0, 10.0 + jaw), (4.6, 11.2 + jaw)]), scale, **SOFT)
    s.part(s.poly([(7.0, 6.0), (9.4, 2.4), (9.0, 6.4)]), belly, **SOFT)  # horn
    s.evil_eye(5.6, 7.6, 0.8, 0.85, color="#ffd23a", glow=False)
    if f == 2:
        s.glow(1.6, 10.6, 5, "#ff9a2a", 0.7)
        s.part(s.blob(1.4, 10.6, 1.4, 1.2, seed=144), "#ffb43a", **DET)
    s.brand(15.6, 9.8, 0.5)
    return s


# ============================================================================ vampire (22x26): walk0, walk1, bat0, bat1

def vampire(f):
    s = Sprite(22, 26)
    if f >= 2:
        up = f == 2
        fur = "#3a2244"
        for side in (-1, 1):
            tip = 7.0 if up else 18.0
            s.part(s.poly([(11, 12.4), (11 + side * 4.6, tip), (11 + side * 10.4, tip + 2.4),
                           (11 + side * 7.8, 14.6), (11 + side * 5.4, 13.6), (11 + side * 3.0, 15.0)]),
                   "#5a2a5e", **SOFT)
        s.part(s.blob(11, 13.0, 3.6, 3.4, seed=151), fur)
        s.evil_eye(9.8, 12.6, 0.65, 0.7, color=CURSE_RED, glow=True)
        s.evil_eye(12.2, 12.6, 0.65, 0.7, color=CURSE_RED, glow=True)
        s.teeth(10.2, 11.8, 14.6, 2, 1.0)
        return s
    k = 0.8 if f == 1 else 0.0
    cape, coat, skin = "#1f1420", "#3a2244", "#d8d8e6"
    s.part(s.poly([(4.0, 8.4), (18.0, 8.4), (20.4, 25.6 - k), (11.0, 24.0), (1.6, 25.6 + k)]), cape)
    s.part(s.poly([(6.6, 9.6), (15.4, 9.6), (16.0, 22.4), (6.0, 22.4)]), coat)
    legs(s, [[(9, 22), (8.6 - k, 25.4)], [(13, 22), (13.4 + k, 25.4)]], "#1f1420", 1.4)
    s.part(s.poly([(4.4, 8.8), (7.4, 3.6), (8.6, 9.4)]), CURSE_RED, **SOFT)    # collar points
    s.part(s.poly([(17.6, 8.8), (14.6, 3.6), (13.4, 9.4)]), CURSE_RED, **SOFT)
    s.part(s.blob(11, 6.0, 3.6, 4.0, seed=152), skin)
    s.part(s.poly([(7.4, 4.0), (11, 2.4), (14.6, 4.0), (11, 5.6)]), "#1f1420", **DET)  # widow's peak
    s.evil_eye(9.6, 6.0, 0.6, 0.7, color=CURSE_RED, glow=True)
    s.evil_eye(12.4, 6.0, 0.6, 0.7, color=CURSE_RED, glow=True)
    s.teeth(10.0, 12.0, 8.4, 2, 1.0)
    return s


# ============================================================================ werewolf (26x24): run0, run1, howl, leap

def werewolf(f):
    s = Sprite(26, 24)
    fur, dark = "#6a5a50", "#3e322e"
    if f == 2:  # howl: sitting, muzzle up
        s.part(s.blob(14.4, 18.0, 6.6, 5.4, seed=161, flat_bottom=23.4), fur)
        s.part(s.tube([(11.4, 14.0), (9.0, 7.6)], 4.4, 3.4), fur, **SOFT)
        s.part(s.tube([(8.6, 7.6), (6.8, 2.2)], 3.0, 1.6), fur, **SOFT)
        s.part(s.poly([(10.0, 6.4), (12.6, 2.8), (12.2, 7.4)]), dark, **SOFT)
        s.evil_eye(8.6, 6.6, 0.6, 0.6, color="#ffd23a", glow=True)
        legs(s, [[(9.6, 17.0), (9.0, 23.4)]], fur, 1.8, 1.4)
        s.part(s.tube([(20.4, 20.0), (24.4, 17.2), (25.0, 14.4)], 2.4, 1.0), fur, **SOFT)
        s.brand(17.0, 15.4, 0.6)
        return s
    leap = f == 3
    k = 1.6 if f == 1 else -1.6
    by = 11.0 if leap else 13.0
    if leap:
        legs(s, [[(8.0, by + 2), (3.0, by + 5.4)], [(19.0, by + 2), (24.2, by + 4.4)]], fur, 2.0, 1.4)
    else:
        legs(s, [[(8.0, by + 2), (6.0 + k, 23.4)], [(18.6, by + 2), (20.4 - k, 23.4)]], fur, 2.2, 1.6)
    s.part(s.tube([(20.4, by - 1.0), (24.4, by - 4.0), (25.4, by - 6.4)], 2.4, 1.0), fur, **SOFT)
    s.part(s.blob(13.6, by, 7.8, 4.4, seed=162), fur)
    s.part(s.spikes(13.6, by, 3.6, 6.2, 6, -math.pi * 0.8, -math.pi * 0.2, seed=163), dark, **SOFT)
    s.part(s.blob(5.2, by - 2.8, 3.8, 3.2, seed=164), fur)
    s.part(s.poly([(2.6, by - 2.6), (-0.2, by - 1.2), (2.4, by + 0.4)]), fur, **SOFT)
    s.part(s.poly([(5.4, by - 5.6), (6.8, by - 9.0), (7.8, by - 5.0)]), dark, **SOFT)
    s.evil_eye(3.8, by - 3.2, 0.65, 0.65, color="#ffd23a", glow=True)
    s.teeth(0.6, 3.0, by - 0.8, 2, 1.0)
    s.brand(16.6, by + 1.4, 0.6)
    return s


# ============================================================================ ghoul (20x24): mound, rise, walk0, walk1

def ghoul(f):
    s = Sprite(20, 24)
    dirt, skin, rag = "#6a4a34", "#7f9a7a", "#4a4058"
    if f <= 1:
        if f == 1:
            s.part(s.tube([(6.0, 21.0), (4.4, 15.4), (3.4, 13.4)], 1.4, 1.0), skin, **SOFT)
            for dx in (-0.8, 0.0, 0.8):
                s.part(s.tube([(3.4, 13.6), (3.0 + dx * 1.6, 11.6)], 0.5, 0.3), skin, **SOFT)
            s.part(s.blob(11.4, 18.0, 3.6, 3.0, seed=171), skin)
            s.evil_eye(10.4, 17.6, 0.6, 0.6, color="#c8ff6a", glow=True, slit=False)
            s.evil_eye(12.6, 17.6, 0.6, 0.6, color="#c8ff6a", glow=True, slit=False)
        s.part(s.blob(10, 21.6, 8.8, 2.6, seed=172, flat_bottom=23.6), dirt)
        for x in (4, 9, 15):
            s.part(s.blob(x, 19.6, 1.0, 0.8, seed=x), mix(dirt, "#ece4d4", 0.2), **SOFT)
        s.brand(15.0, 20.4, 0.5)
        return s
    k = 1 if f == 3 else 0
    legs(s, [[(8.4, 16), (7.6 - k, 23.4)], [(11.6, 16), (12.4 + k, 23.4)]], rag, 1.5)
    s.part(s.blob(10, 13.0, 4.0, 4.6, seed=173, flat_bottom=17.0), rag)
    s.part(s.tube([(7.0, 10.6), (2.4, 11.2 + k)], 1.2, 1.0), skin, **SOFT)
    s.part(s.tube([(12.6, 10.6), (7.0, 12.0 - k)], 1.2, 1.0), skin, **SOFT)
    s.part(s.blob(9.6, 6.0, 3.6, 3.6, seed=174), skin)
    s.evil_eye(8.0, 5.8, 0.65, 0.7, color="#c8ff6a", glow=True, slit=False)
    s.evil_eye(10.8, 5.8, 0.65, 0.7, color="#c8ff6a", glow=True, slit=False)
    s.stroke([(7.8, 8.4), (8.8, 8.8), (9.8, 8.4), (10.8, 8.8)], 0.35, 0.25)
    s.brand(12.0, 14.4, 0.5)
    return s


# ============================================================================ bandit (26x28): idle, aim, shoot, squash

def bandit(f):
    s = Sprite(26, 28)
    coat, hat, skin, mask = "#a0643a", "#5a3a2c", "#e0b088", "#3a5a7a"
    if f == 3:
        pancake(s, 13, 25, 11.4, coat)
        s.part(s.blob(13, 22.4, 6.0, 1.4, seed=181), hat)
        s.brand(20, 23.6, 0.6, 0.45)
        return s
    legs(s, [[(11, 21), (10.4, 27.4)], [(15, 21), (15.6, 27.4)]], "#3a2a22", 1.8, 1.6)
    s.part(s.blob(13, 17.0, 5.4, 5.2, seed=182, flat_bottom=22.0), coat)
    s.part(s.poly([(7.4, 13.0), (18.6, 13.0), (17.0, 15.4), (9.0, 15.4)]), "#ece4d4", **SOFT)  # poncho stripe
    if f == 0:
        s.part(s.tube([(9.0, 15.0), (8.0, 20.0)], 1.4, 1.2), coat, **SOFT)
    else:
        s.part(s.tube([(10.0, 15.2), (5.0, 15.6)], 1.4, 1.2), coat, **SOFT)
        s.part(s.poly([(5.6, 14.6), (0.8, 14.6), (0.8, 15.8), (4.4, 16.0), (4.6, 17.6), (5.8, 17.4)]), "#4a4f66",
               **SOFT)
        if f == 2:
            s.glow(0.6, 15.0, 4.6, "#ffb43a", 0.8)
            s.part(s.poly([(1.0, 13.4), (-0.4, 15.2), (1.0, 16.8), (2.0, 15.2)]), "#fff1c8", **DET)
    s.part(s.blob(13, 9.4, 3.6, 3.6, seed=183), skin)
    s.part(s.poly([(9.4, 10.2), (16.6, 10.2), (16.2, 13.2), (13, 13.8), (9.8, 13.2)]), mask, halftone=False)
    s.part(s.blob(13, 6.4, 9.6, 1.6, seed=184), hat)
    s.part(s.blob(13, 4.4, 4.2, 2.8, seed=185, flat_bottom=6.4), hat)
    s.evil_eye(11.4, 8.8, 0.55, 0.6, color="#ffd23a", glow=False)
    s.evil_eye(14.4, 8.8, 0.55, 0.6, color="#ffd23a", glow=False)
    s.brand(16.4, 3.6, 0.55)
    return s


# ============================================================================ tumbleweed (20x20): roll0, roll1

def tumbleweed(f):
    s = Sprite(20, 20)
    straw = "#c8a46a"
    s.part(s.blob(10, 10.4, 8.4, 8.0, seed=191), straw, alpha=210, halftone=False)
    rot = f * 0.6
    line = mix(straw, "#3a2244", 0.6)
    for i in range(9):
        a = rot + i * 0.7
        r0, r1 = 2.0 + (i % 3), 7.0 - (i % 2)
        s.stroke([(10 + math.cos(a) * r0, 10.4 + math.sin(a) * r0),
                  (10 + math.cos(a + 1.1) * (r0 + r1) / 2, 10.4 + math.sin(a + 1.1) * (r0 + r1) / 2),
                  (10 + math.cos(a + 2.0) * r1, 10.4 + math.sin(a + 2.0) * r1)], 0.45, 0.2, line)
    s.evil_eye(8.0 + f * 0.6, 9.4, 0.6, 0.6, color="#ffd23a", glow=True, slit=True)
    s.evil_eye(11.6 + f * 0.6, 9.8, 0.6, 0.6, color="#ffd23a", glow=True, slit=True)
    s.brand(14.4, 14.0, 0.5)
    return s


# ============================================================================ pirate (26x28): walk0, walk1, lunge, squash

def pirate(f):
    s = Sprite(26, 28)
    stripe_a, stripe_b, skin, band = "#ece4d4", "#2c3f8f", "#e0b088", "#6e3a8a"
    if f == 3:
        pancake(s, 13, 25, 11.4, stripe_b)
        s.brand(20, 23.6, 0.6, 0.45)
        return s
    k = 1 if f == 1 else 0
    lunge = f == 2
    lean = -2.0 if lunge else 0.0
    legs(s, [[(11, 21), (10.4 - k - (2 if lunge else 0), 27.4)], [(15, 21), (15.6 + k + (1 if lunge else 0), 27.4)]],
         "#3a2a22", 1.8, 1.6)
    s.part(s.blob(13 + lean * 0.5, 17.0, 5.2, 5.0, seed=201, flat_bottom=22.0), stripe_a)
    for y in (14.6, 17.0, 19.4):
        s.stroke([(8.4 + lean * 0.5, y), (17.6 + lean * 0.5, y)], 0.9, 0.9, stripe_b)
    arm_end = (3.0, 15.0) if lunge else (8.6, 20.0)
    s.part(s.tube([(9.6 + lean * 0.5, 15.0), arm_end], 1.4, 1.2), skin, **SOFT)
    # cutlass
    hx, hy = arm_end
    blade = [(hx - 0.4, hy - 0.6), (hx - 7.0, hy - 2.6), (hx - 7.6, hy - 1.4), (hx - 0.6, hy + 0.6)] if lunge else \
        [(hx - 0.6, hy), (hx - 2.0, hy - 7.6), (hx - 0.8, hy - 7.8), (hx + 0.6, hy)]
    s.part(s.poly(blade), "#c8ccd8", **SOFT)
    s.part(s.blob(13 + lean, 9.4, 3.6, 3.6, seed=202), skin)
    s.part(s.blob(14.0 + lean, 11.8, 3.2, 1.6, seed=203), "#3a2a22", **SOFT)  # beard
    s.part(s.blob(13.4 + lean, 6.6, 4.2, 2.0, seed=204), band)
    s.part(s.tube([(17.0 + lean, 6.8), (19.4 + lean, 8.6)], 1.2, 0.6), band, **SOFT)
    s.part(s.blob(11.4 + lean, 9.0, 1.1, 1.0, seed=205), "#1f1420", **DET)  # eye patch
    s.stroke([(10.2 + lean, 7.8), (16.6 + lean, 9.8)], 0.3, 0.3)
    s.evil_eye(14.4 + lean, 9.0, 0.55, 0.6, color="#ffd23a", glow=False)
    s.brand(15.6 + lean, 5.6, 0.5)
    return s


# ============================================================================ shark (34x24): swim0, swim1 (fin), leap

def shark(f):
    s = Sprite(34, 24)
    hide, belly = "#6a7a9a", "#ece4d4"
    if f < 2:
        x = 17 + (0.8 if f else -0.8)
        s.part(s.poly([(x - 4.0, 20.0), (x + 1.4, 11.0), (x + 4.4, 20.0)]), hide)
        s.part(s.poly([(x - 1.0, 13.6), (x + 0.4, 13.2), (x + 0.2, 14.6)]), "#ece4d4", **DET)  # scar
        for i in range(5):
            xx = 8 + i * 4.4
            s.stroke([(xx, 20.6 + (0.4 if (i + f) % 2 else 0)), (xx + 3.0, 20.6 + (0 if (i + f) % 2 else 0.4))],
                     0.5, 0.5, "#bfe8ff")
        s.brand(x + 1.2, 17.6, 0.5)
        return s
    s.part(s.poly([(25.0, 12.0), (33.4, 5.4), (31.6, 12.4), (33.6, 19.2)]), hide)  # tail
    s.part(s.poly([(14.0, 7.6), (18.0, 1.6), (20.4, 8.6)]), hide)  # dorsal
    s.part(s.blob(15.6, 12.4, 11.4, 5.4, seed=211), hide)
    s.part(s.blob(14.0, 14.6, 9.0, 2.6, seed=212), belly, ink=False, outline=False, halftone=False)
    s.part(s.blob(5.6, 13.0, 3.4, 2.6, seed=213), "#2a1420", **DET)
    s.teeth(3.0, 8.4, 11.6, 4, 1.4)
    s.teeth(3.4, 8.0, 14.6, 3, 1.2, down=False)
    s.evil_eye(8.0, 9.4, 0.7, 0.75, color=CURSE_RED, glow=True)
    for x in (11.4, 12.8, 14.2):
        s.stroke([(x, 10.4), (x - 0.6, 13.0)], 0.35, 0.2)
    return s


# ============================================================================ mummy (24x28): walk0, walk1, down, squash

def mummy(f):
    s = Sprite(24, 28)
    wrap = "#d8c8a0"
    line = mix(wrap, "#3a2244", 0.45)
    if f >= 2:
        if f == 3:
            pancake(s, 12, 25, 10.4, wrap)
        else:
            s.part(s.blob(12, 23.4, 10.4, 3.8, seed=221, flat_bottom=27.0), wrap)
            s.part(s.blob(4.4, 21.2, 3.2, 2.8, seed=222), wrap)
            s.evil_eye(3.6, 21.2, 0.6, 0.6, color="#7fe0ff", glow=True, slit=False)
            for x in (8, 12, 16):
                s.stroke([(x, 20.4), (x + 2.4, 26.6)], 0.35, 0.25, line)
        s.brand(18.0, 22.0, 0.55)
        return s
    k = 1 if f == 1 else 0
    legs(s, [[(10, 19), (9.0 - k, 27.4)], [(14, 19), (15.0 + k, 27.4)]], wrap, 2.4, 2.0)
    s.part(s.blob(12, 14.4, 5.0, 6.0, seed=223, flat_bottom=20.6), wrap)
    s.part(s.tube([(8.0, 11.6), (2.0, 11.4 + k)], 2.0, 1.6), wrap, **SOFT)
    s.part(s.tube([(15.0, 11.6), (8.6, 13.2 - k)], 2.0, 1.6), wrap, **SOFT)
    s.part(s.blob(11.6, 6.0, 3.8, 3.8, seed=224), wrap)
    s.part(s.tube([(1.8, 11.4), (-0.4, 13.6), (0.4, 15.6)], 0.8, 0.4), wrap, **SOFT)  # trailing strip
    for y in (4.0, 7.4, 13.0, 15.4, 17.8):
        s.stroke([(7.6, y), (16.4, y + 1.0)], 0.35, 0.25, line)
    s.part(s.poly([(8.4, 5.0), (14.8, 5.0), (14.6, 6.6), (8.6, 6.6)]), "#1f1420", **DET)
    s.evil_eye(10.2, 5.8, 0.65, 0.55, color="#7fe0ff", glow=True, slit=False)
    s.evil_eye(13.0, 5.8, 0.65, 0.55, color="#7fe0ff", glow=True, slit=False)
    s.brand(15.0, 15.4, 0.55)
    return s


# ============================================================================ cobra (22x24): idle (coiled), rise, spit

def cobra(f):
    s = Sprite(22, 24)
    scale, belly, hood = "#c8a43a", "#ece4b0", "#8a6a2a"
    s.part(s.blob(12, 21.0, 8.4, 2.8, seed=231, flat_bottom=23.4), scale)
    s.part(s.blob(14.0, 18.6, 5.6, 2.2, seed=232), scale)
    for x in (7, 11, 15):
        s.stroke([(x, 20.4), (x + 1.6, 22.0)], 0.35, 0.2, mix(scale, "#3a2244", 0.5))
    if f == 0:
        s.part(s.blob(9.4, 16.0, 3.0, 2.4, seed=233), scale)
        s.evil_eye(8.4, 15.4, 0.6, 0.6, color="#c8ff6a", glow=False)
        s.brand(15.0, 18.0, 0.5)
        return s
    top = 4.0 if f == 1 else 5.0
    s.part(s.tube([(13.0, 18.6), (11.4, 13.0), (10.4, top + 5.0)], 3.4, 2.4), scale, **SOFT)
    s.part(s.blob(10.4, top + 4.0, 5.4, 5.0, seed=234), hood)
    s.part(s.blob(10.4, top + 5.0, 2.6, 3.6, seed=235), belly, ink=False, outline=False, halftone=False)
    s.part(s.blob(9.0, top + 0.4, 3.0, 2.2, seed=236), scale)
    jaw = f == 2
    if jaw:
        s.part(s.poly([(6.4, top + 0.8), (3.4, top + 2.6), (6.6, top + 2.6)]), "#2a1420", **DET)
        s.glow(2.8, top + 2.2, 4, "#c8ff6a", 0.7)
        s.part(s.blob(2.6, top + 2.4, 0.9, 0.8, seed=237), "#c8ff6a", **DET)
    s.part(s.tube([(6.4, top + 1.4), (4.6, top + 1.8), (4.0, top + 1.2)], 0.4, 0.2), CURSE_RED, **DET)  # tongue
    s.evil_eye(8.6, top - 0.2, 0.65, 0.7, color="#c8ff6a", glow=True)
    s.brand(13.4, top + 2.4, 0.5)
    return s


# ============================================================================ blinker (20x22): walk0, walk1, blink, squash

def blinker(f):
    s = Sprite(20, 22)
    body = "#8a4ad0"
    if f == 3:
        pancake(s, 10, 19, 8.6, body, eyes=(0.0,))
        s.brand(15, 17.8, 0.5, 0.4)
        return s
    k = 1 if f == 1 else 0
    alpha = 110 if f == 2 else 255
    legs(s, [[(7.6, 16), (7.0 - k, 21.4)], [(12.4, 16), (13.0 + k, 21.4)]], mix(body, "#1f1420", 0.3), 1.5)
    for side in (-1, 1):
        s.part(s.tube([(10 + side * 3.4, 6.0), (10 + side * 5.6, 2.4), (10 + side * 5.0, 0.8)], 1.4, 0.5), body,
               alpha=alpha, **SOFT)
    s.part(s.blob(10, 10.6, 6.6, 6.4, seed=241, flat_bottom=17.0), body, alpha=alpha)
    if f == 2:
        s.stroke([(6.6, 10.0), (10.0, 10.8), (13.4, 10.0)], 0.6, 0.4)
    else:
        s.part(s.blob(9.4, 10.0, 3.4, 3.4, seed=242), "#f4ecd8", **SOFT)
        s.evil_eye(8.8, 10.0, 1.4, 1.6, color="#ffd23a", glow=True)
    s.stroke([(7.8, 14.4), (10.0, 15.0), (12.0, 14.4)], 0.4, 0.3)
    s.brand(14.2, 6.6, 0.5)
    return s


# ============================================================================ tripod (32x56): walk0, walk1, fallen

def tripod(f):
    s = Sprite(32, 56, outer_ink=1.1)
    metal, dome, leg = "#7a8296", "#9fe8c8", "#4a4f66"
    if f == 2:
        legs(s, [[(8.0, 50.0), (2.0, 54.4)], [(16.0, 51.0), (16.6, 55.0)], [(24.0, 50.0), (30.4, 54.6)]], leg, 1.2, 0.8)
        s.part(s.blob(16, 47.6, 10.4, 4.2, seed=251, flat_bottom=52.6), metal)
        s.part(s.blob(16, 43.6, 5.4, 4.0, seed=252), dome, alpha=210, halftone=False)
        s.part(s.blob(16, 44.6, 2.6, 2.4, seed=253), "#8fd85a", **SOFT)
        s.x_eye(15.0, 44.2, 0.5, 0.35)
        s.x_eye(17.0, 44.2, 0.5, 0.35)
        s.stroke([(26.0, 41.6), (27.2, 39.0)], 0.4, 0.2, "#c8ff6a")
        s.brand(22.0, 47.8, 0.6)
        return s
    k = 1.6 if f == 1 else -1.6
    for x0, x1, kk in ((12.0, 3.0, k), (16.0, 16.0, -k), (20.0, 29.0, k)):
        mid = ((x0 + x1) / 2 + kk, 34.0)
        s.part(s.tube([(x0, 16.0), mid, (x1 + kk * 0.5, 55.0)], 1.4, 1.0), leg, **SOFT)
        s.part(s.blob(mid[0], mid[1], 1.2, 1.2, seed=int(x0)), metal, **SOFT)
    s.part(s.blob(16, 14.0, 13.4, 4.4, seed=254), metal)
    for i, x in enumerate((7.0, 12.0, 20.0, 25.0)):
        s.part(s.blob(x, 15.0, 0.9, 0.7, seed=i), "#c8ff6a" if (i + f) % 2 else "#4a4f66", **DET)
    s.glow(16, 18.4, 9, "#c8ff6a", 0.35)
    s.part(s.blob(16, 9.4, 7.0, 6.0, seed=255), dome, alpha=200, halftone=False)
    s.part(s.blob(16, 10.4, 3.4, 3.2, seed=256), "#8fd85a", **SOFT)
    s.part(s.blob(14.8, 10.0, 0.9, 1.3, seed=1, rot=-0.4), "#1f1420", **DET)
    s.part(s.blob(17.2, 10.0, 0.9, 1.3, seed=2, rot=0.4), "#1f1420", **DET)
    s.gloss(12.6, 6.4, 1.8, 0.8)
    s.brand(25.0, 12.2, 0.6)
    return s


# ============================================================================ shellback (28x18): walk0, walk1

def shellback(f):
    s = Sprite(28, 18)
    plate, skin = "#3e5a8a", "#9a8aa6"
    k = 1 if f == 1 else -1
    legs(s, [[(8 + i * 5, 13.4), (7 + i * 5 + (k if i % 2 else -k), 17.4)] for i in range(4)], skin, 1.4, 1.2)
    s.part(s.blob(4.6, 11.4, 3.2, 2.6, seed=261), skin)
    s.part(s.poly([(2.0, 11.0), (0.2, 12.2), (2.2, 12.8)]), skin, **SOFT)
    s.part(s.blob(15.0, 9.4, 11.0, 6.0, seed=262, flat_bottom=14.6), plate)
    for x in (9.0, 13.4, 17.8, 22.0):
        s.stroke([(x, 4.0), (x + 0.6, 14.2)], 0.5, 0.3, mix(plate, "#1f1420", 0.6))
    s.part(s.spikes(15.0, 9.4, 5.4, 7.8, 5, -math.pi * 0.9, -math.pi * 0.1, seed=263), "#c8ccd8", **SOFT)
    s.part(s.tube([(25.4, 11.0), (27.6, 12.6)], 1.6, 0.6), skin, **SOFT)
    s.evil_eye(3.6, 10.8, 0.55, 0.6, color="#ffd23a", glow=False)
    s.brand(19.6, 7.4, 0.55)
    return s


# ============================================================================ charger (28x22)
# frames: walk0, walk1, windup, charge0, charge1, dazed

def charger(f):
    s = Sprite(28, 22)
    hide, dark, tusk = "#6a4a3a", "#3e2a22", "#ece4d4"
    low = 1.6 if f in (2, 3, 4) else 0.0
    k = (1.4, -1.4, 0.0, 2.2, -2.2, 0.0)[f]
    stretch = 1.4 if f in (3, 4) else 0.0
    legs(s, [[(9.0, 13.0), (7.4 + k, 21.4)], [(12.0, 13.0), (13.0 - k, 21.4)],
             [(19.0, 13.0), (18.0 - k + stretch, 21.4)], [(22.0, 13.0), (23.4 + k + stretch, 21.4)]], dark, 1.6, 1.4)
    s.part(s.blob(15.6 + stretch * 0.5, 11.4, 9.0 + stretch, 5.4, seed=271), hide)
    s.part(s.spikes(15.6, 11.4, 4.8, 7.6, 7, -math.pi * 0.95, -math.pi * 0.3, seed=272), dark, **SOFT)
    s.part(s.tube([(24.0 + stretch, 9.0), (26.6 + stretch, 6.4)], 0.8, 0.4), hide, **SOFT)
    s.part(s.blob(6.0, 11.8 + low, 4.6, 3.8, seed=273), hide)
    s.part(s.blob(2.0, 13.0 + low, 1.6, 1.4, seed=274), mix(hide, "#e3a092", 0.5), **SOFT)
    s.part(s.poly([(3.6, 14.0 + low), (1.0, 11.0 + low), (2.6, 14.8 + low)]), tusk, **SOFT)
    s.part(s.poly([(7.0, 8.4 + low), (8.6, 5.0 + low), (9.4, 8.8 + low)]), dark, **SOFT)
    if f == 5:
        s.x_eye(5.4, 10.6 + low, 0.6, 0.4)
        for i, (x, y) in enumerate(((3.0, 4.0), (7.0, 2.6), (11.0, 4.2))):
            s.part(s.poly([(x, y - 1.2), (x + 0.4, y - 0.3), (x + 1.2, y), (x + 0.4, y + 0.3), (x, y + 1.2),
                           (x - 0.4, y + 0.3), (x - 1.2, y), (x - 0.4, y - 0.3)]), "#f2c84b", **SOFT)
    else:
        s.evil_eye(5.0, 10.6 + low, 0.7, 0.7, color=CURSE_RED if f in (2, 3, 4) else "#ffd23a", glow=f in (2, 3, 4))
    if f == 2:
        for i in range(3):
            s.part(s.blob(1.0 + i * 0.4, 16.0 - i * 2.4, 0.9 + i * 0.3, 0.8 + i * 0.3, seed=i), "#ece4d4",
                   alpha=170, **DET)
    if f in (3, 4):
        for y in (8.0, 12.0, 16.0):
            s.stroke([(25.6 + stretch, y), (27.6, y)], 0.4, 0.2)
    s.brand(18.4, 9.4, 0.55)
    return s


# ============================================================================ bomber -> Fusecap (20x22): walk0, walk1, lit0, lit1

def bomber(f):
    s = Sprite(20, 22)
    # a squat, warty seed-gourd with a wick: lit = embers glow through cracks in the rind
    lit = f >= 2
    cap = "#5a4a6a" if not (lit and f == 3) else "#7a3a2a"
    stem = "#c8b89a"
    k = 1 if f % 2 else 0
    legs(s, [[(8, 18.0), (7.2 - k, 21.4)], [(12, 18.0), (12.8 + k, 21.4)]], "#3a2a22", 1.6, 1.4)
    s.part(s.blob(10, 15.0, 4.6, 4.0, seed=281, flat_bottom=19.0), stem)
    s.part(union(s.blob(10, 9.0, 7.0, 6.0, seed=282, flat_bottom=12.6), s.blob(10, 4.6, 3.0, 2.4, seed=285)), cap)
    for x0, x1 in ((6.0, 7.4), (14.0, 12.6), (10.0, 10.0)):
        s.stroke([(x0, 5.0), (x1, 12.0)], 0.4, 0.25, mix(cap, "#1f1420", 0.5))  # gourd ribs
    for x, y in ((7.0, 9.0), (13.2, 8.0)):
        s.part(s.blob(x, y, 0.7, 0.6, seed=int(x * 3)), mix(cap, "#1f1420", 0.45), **DET)  # warts
    if lit:
        s.glow(10, 9.0, 9, "#ff7a2a", 0.45 if f == 3 else 0.25)
        for pts in (((7.6, 6.4), (8.8, 8.4), (8.0, 10.4)), ((12.4, 6.0), (11.6, 8.0), (12.6, 10.6))):
            s.stroke(list(pts), 0.5, 0.3, "#ffb43a")
    s.part(s.tube([(10.6, 2.6), (11.6, 1.4), (13.4, 1.0)], 0.7, 0.5), "#8a6a44", **SOFT)  # wick
    if lit:
        s.glow(13.6, 1.4, 4.4, "#ffb43a", 0.85)
        s.part(s.blob(13.6, 1.4, 0.9, 0.9, seed=283), "#fff1c8", **DET)
        s.evil_eye(8.2, 14.6, 0.7, 0.8, color=CURSE_RED, glow=True)
        s.evil_eye(11.4, 14.6, 0.7, 0.8, color=CURSE_RED, glow=True)
    else:
        s.eye(8.2, 14.6, 0.7, 0.85, look=-0.6)
        s.eye(11.4, 14.6, 0.7, 0.85, look=-0.6)
        s.brand(15.4, 8.6, 0.5)
    s.stroke([(8.6, 17.0), (10.0, 17.6 if lit else 16.8), (11.4, 17.0)], 0.4, 0.3)
    return s


# ============================================================================ diver (26x20): perch, fly0, fly1, dive

def diver(f):
    s = Sprite(26, 20)
    feather, beak = "#5a3a8a", "#e6b93c"
    if f == 0:
        s.part(s.tube([(13, 16), (12.4, 19.4)], 0.6), beak, **SOFT)
        s.part(s.tube([(15, 16), (15.4, 19.4)], 0.6), beak, **SOFT)
        s.part(s.blob(14, 11.6, 4.4, 5.0, seed=291, flat_bottom=16.6), feather)
        s.part(s.blob(12.6, 6.4, 3.0, 2.8, seed=292), feather)
        s.part(s.poly([(10.0, 6.0), (7.0, 7.0), (10.0, 7.6)]), beak, **SOFT)
        s.evil_eye(11.8, 5.8, 0.6, 0.65, color="#ffd23a", glow=False)
        s.brand(16.4, 10.4, 0.5)
        return s
    if f == 3:  # tucked dive, beak down-left
        s.part(s.poly([(23.0, 2.0), (21.4, 6.6), (12.0, 12.6), (5.6, 18.6), (9.4, 11.0), (19.0, 3.0)]), feather)
        s.part(s.poly([(7.4, 15.6), (3.6, 19.6), (8.6, 17.0)]), beak, **SOFT)
        s.evil_eye(9.6, 13.2, 0.6, 0.6, color=CURSE_RED, glow=True)
        for x, y in ((17.0, 0.6), (21.0, 1.2), (24.6, 4.0)):
            s.stroke([(x, y), (x + 1.4, y - 0.6)], 0.4, 0.2)
        s.brand(17.0, 5.6, 0.5)
        return s
    up = f == 1
    s.part(s.blob(14, 10.6, 6.6, 3.4, seed=293), feather)
    s.part(s.poly([(20.0, 9.6), (25.4, 7.6), (24.6, 12.0)]), feather, **SOFT)
    s.part(s.blob(7.0, 9.0, 2.8, 2.6, seed=294), feather)
    s.part(s.poly([(4.6, 8.8), (0.8, 9.8), (4.6, 10.4)]), beak, **SOFT)
    _wing(s, 11.6, 9.4, 10.0, up, mix(feather, "#2c3f8f", 0.3))
    s.evil_eye(6.2, 8.4, 0.6, 0.65, color="#ffd23a", glow=False)
    s.brand(16.6, 12.6, 0.5)
    return s


# ============================================================================ mole (22x20): mound, up0, up1, dive

def mole(f):
    s = Sprite(22, 20)
    fur, dirt, claw = "#6a5848", "#8a6a44", "#ece4d4"
    if f in (1, 2, 3):
        sink = 5.0 if f == 3 else 0.0
        claw_y = 8.6 if f == 2 else 11.4
        s.part(s.blob(11, 10 + sink, 6.4, 7.0, seed=301), fur)
        s.part(s.blob(11, 12.4 + sink, 3.6, 3.6, seed=302), mix(fur, "#ece4d4", 0.3), ink=False, outline=False,
               halftone=False)
        s.part(s.blob(5.4, 9.4 + sink, 2.0, 1.6, seed=303), "#e3a0b4", **SOFT)
        s.stroke([(7.4, 6.6 + sink), (9.2, 7.0 + sink)], 0.5, 0.3)
        s.stroke([(11.4, 7.0 + sink), (13.2, 6.6 + sink)], 0.5, 0.3)
        for x in (3.0, 19.0):
            s.part(s.blob(x, claw_y + sink, 1.8, 1.4, seed=int(x)), fur)
            for d in (-0.8, 0.0, 0.8):
                s.part(s.poly([(x + d - 0.3, claw_y - 1.0 + sink), (x + d, claw_y - 2.6 + sink),
                               (x + d + 0.3, claw_y - 1.0 + sink)]), claw, **DET)
        s.brand(14.6, 4.6 + sink, 0.5)
    s.part(s.blob(11, 17.4, 9.4, 2.6, seed=304, flat_bottom=19.6), dirt)
    for x, y in ((4, 16.2), (16, 15.8), (11, 18.4)):
        s.part(s.blob(x, y, 0.9, 0.7, seed=x), mix(dirt, "#1f1420", 0.4), **DET)
    if f == 0:
        s.part(s.blob(11, 15.4, 6.0, 3.0, seed=305), dirt)
        s.brand(14.0, 14.4, 0.5)
    return s


# ============================================================================ jelly (24x30): float0, float1, squish

def jelly(f):
    s = Sprite(24, 30)
    bell, rim = "#e88ad0", "#a84a98"
    sq = f == 2
    cy, ry = (12.4, 5.4) if sq else (10.0, 7.6)
    for i, x in enumerate((5.0, 9.4, 14.6, 19.0)):
        wave = 1.2 if (i + f) % 2 else -1.2
        top = cy + 2.6
        s.part(s.tube([(x, top), (x + wave, top + 6.0), (x - wave * 0.6, top + 11.0), (x, top + 14.4)], 1.1, 0.4),
               rim, alpha=220, **SOFT)
    body = s.blob(12, cy, 11.0 if sq else 9.8, ry, seed=311, flat_bottom=cy + 3.0)
    s.part(body, bell, alpha=225)
    s.part(s.blob(12, cy + 1.0, 7.0, 3.4, seed=312), mix(bell, "#fff1c8", 0.35), alpha=150, **DET)
    s.gloss(7.6, cy - ry * 0.55, 2.2, 0.9)
    s.eye(9.4, cy - 0.4, 0.95, 1.2 if not sq else 0.7, look=-0.3)
    s.eye(14.6, cy - 0.4, 0.95, 1.2 if not sq else 0.7, look=-0.3)
    s.brand(17.4, cy - ry * 0.6, 0.55)
    return s


# ============================================================================ spider (26x22): idle, drop, climb0, climb1

def spider(f):
    s = Sprite(26, 22)
    body = "#2e2a3e"
    spread = {0: 1.0, 1: 4.0, 2: 2.0, 3: 3.0}[f]
    s.stroke([(13, 0), (13, 6.0)], 0.35, 0.35, "#ece4d4")  # thread
    for side in (-1, 1):
        for i in range(4):
            y0 = 8.8 + i * 1.6
            bend = 1.4 if (i + f) % 2 else -0.4
            kx = 13 + side * 5.0
            ex = 13 + side * (8.0 + spread)
            s.part(s.tube([(13 + side * 2.4, y0), (kx + side * 1.0, y0 - 3.4 + bend), (ex, y0 + 4.2 - i * 0.4)],
                          0.9, 0.5), body, **SOFT)
    s.part(s.blob(13, 13.4, 4.8, 4.4, seed=321), body)
    s.part(s.blob(13, 8.4, 3.0, 2.6, seed=322), body)
    for x, y, r in ((11.6, 8.2, 0.6), (14.4, 8.2, 0.6), (12.4, 9.6, 0.4), (13.6, 9.6, 0.4)):
        s.evil_eye(x, y, r, r, color="#ffd23a", glow=False, slit=False)
    s.glow(13, 8.8, 5, "#ffd23a", 0.3)
    s.part(s.poly([(12.0, 12.0), (14.0, 12.0), (13.0, 13.6), (14.0, 15.2), (12.0, 15.2), (13.0, 13.6)]),
           CURSE_RED, **DET)  # its brand is an hourglass
    return s


# ============================================================================ dropper -> Gasbag (34x30): fly0, fly1, throw
# A floating spotted gas sack with a grin and little arms, not a rider on a cloud.

def dropper(f):
    s = Sprite(34, 30, outer_ink=1.1)
    sack, spot, skin = "#8a9a5a", "#5a6a3a", "#c8b48a"
    b = 0.8 if f == 1 else 0.0
    s.part(s.tube([(17.0, 22.4 + b), (16.0, 26.6 + b), (17.4, 29.2 + b)], 1.4, 0.6), sack, **SOFT)  # knot tail
    body = s.blob(17, 13.0 + b, 13.4, 10.4, seed=331)
    s.part(body, sack, depth=0.22)
    for x, y, r in ((8.0, 8.0, 2.0), (25.0, 7.0, 1.6), (27.4, 15.4, 1.4), (11.0, 17.6, 1.2)):
        s.part(s.blob(x, y + b, r, r * 0.8, seed=int(x)), spot, **DET)
    s.gloss(10.0, 5.4 + b, 3.0, 1.0)
    arm = (2.6, 6.0 + b) if f == 2 else (3.6, 18.6 + b)
    s.part(s.tube([(6.4, 15.0 + b), arm], 1.4, 1.0), skin, **SOFT)
    s.part(s.tube([(27.6, 15.0 + b), (31.0, 18.6 + b)], 1.4, 1.0), skin, **SOFT)
    if f == 2:
        s.part(s.blob(2.4, 4.0 + b, 2.4, 2.4, seed=332), "#4a4f66")
        s.part(s.spikes(2.4, 4.0 + b, 2.0, 3.6, 6, seed=333), "#4a4f66", **SOFT)
    s.evil_eye(13.0, 11.4 + b, 1.2, 1.4, color="#ffd23a", glow=True)
    s.evil_eye(20.0, 11.0 + b, 1.0, 1.2, color="#ffd23a", glow=True)
    s.part(s.blob(16.8, 16.4 + b, 5.0, 1.8, seed=334, flat_bottom=17.6 + b), "#2a1420", **DET)
    s.teeth(12.6, 21.0, 15.6 + b, 5, 1.2)
    s.brand(24.4, 19.6 + b, 0.7)
    return s


# ============================================================================ puffer (30x30): walk0, walk1, puff

def puffer(f):
    s = Sprite(30, 30)
    fish, belly = "#e6b93c", "#f4ecd0"
    if f == 2:
        s.part(s.spikes(15, 15, 9.6, 14.2, 18, seed=341), mix(fish, "#ece4d4", 0.3), **SOFT)
        s.part(s.blob(15, 15, 10.6, 10.4, seed=342), fish)
        s.part(s.blob(15, 18.4, 7.0, 5.0, seed=343), belly, ink=False, outline=False, halftone=False)
        s.evil_eye(10.4, 12.6, 1.3, 1.4, color=CURSE_RED, glow=True)
        s.evil_eye(19.4, 12.6, 1.3, 1.4, color=CURSE_RED, glow=True)
        s.part(s.blob(15, 19.0, 1.6, 1.4, seed=344), "#2a1420", **DET)
        return s
    w = 1.2 if f == 1 else -1.2
    s.part(s.poly([(20.0, 16.0), (27.6, 11.0 + w), (26.4, 16.4), (27.6, 21.6 - w)]), fish)
    s.part(s.blob(13.4, 16.0, 8.4, 6.0, seed=345), fish)
    s.part(s.blob(12.4, 18.6, 5.6, 2.8, seed=346), belly, ink=False, outline=False, halftone=False)
    s.part(s.spikes(13.4, 16.0, 6.0, 8.4, 6, -math.pi * 0.85, -math.pi * 0.25, seed=347), fish, **SOFT)
    s.part(s.poly([(15.0, 17.0), (19.0, 19.6 + w), (15.4, 19.8)]), mix(fish, "#ece4d4", 0.3), **SOFT)  # fin
    s.part(s.blob(5.6, 17.0, 1.0, 1.0, seed=348), "#2a1420", **DET)
    s.evil_eye(8.6, 14.2, 1.0, 1.1, color="#ffd23a", glow=False)
    s.brand(15.4, 12.6, 0.55)
    return s


# ============================================================================ mimic (32x32): sleep, awake, jump
# A banded wooden chest that turns out to be all mouth.

def mimic(f):
    s = Sprite(32, 32, outer_ink=1.1)
    wood, band, gold = "#8a5a34", "#4a4f66", "#e6b93c"
    if f == 2:  # jump: lid flung up, mouth wide, little legs
        legs(s, [[(9, 26), (7, 31.4)], [(23, 26), (25, 31.4)]], "#4a3226", 1.8, 1.4)
        s.part(s.poly([(3.0, 15.0), (29.0, 15.0), (28.0, 28.0), (4.0, 28.0)]), wood)
        s.part(s.poly([(3.6, 12.4), (6.0, 1.0), (27.0, 2.6), (28.6, 13.4)]), wood)
        s.part(s.poly([(5.0, 12.6), (27.4, 13.4), (27.4, 15.4), (5.0, 15.4)]), "#2a1420", **DET)
        s.teeth(5.0, 27.0, 12.6, 9, 2.6)
        s.teeth(5.6, 26.4, 15.4, 8, 2.2, down=False)
        s.part(s.tube([(12.0, 16.0), (16.0, 20.0), (22.0, 19.0), (24.4, 23.4)], 2.2, 1.2), CURSE_RED, **SOFT)
        s.evil_eye(11.0, 7.4, 1.6, 1.4, color="#ffd23a", glow=True)
        s.evil_eye(21.0, 7.6, 1.6, 1.4, color="#ffd23a", glow=True)
        for x in (4.0, 27.6):
            s.part(s.poly([(x - 0.8, 15.0), (x + 0.8, 15.0), (x + 0.8, 28.0), (x - 0.8, 28.0)]), band, **SOFT)
        return s
    awake = f == 1
    s.part(s.poly([(2.4, 13.0), (29.6, 13.0), (29.0, 30.6), (3.0, 30.6)]), wood, depth=0.2)
    s.part(s.poly([(2.4, 13.4), (4.0, 4.4), (16.0, 2.0), (28.0, 4.4), (29.6, 13.4)]), wood, depth=0.2)
    for x in (4.2, 27.8):
        s.part(s.poly([(x - 1.0, 4.4), (x + 1.0, 4.4), (x + 1.0, 30.6), (x - 1.0, 30.6)]), band, halftone=False)
    for y in (8.0, 22.6):
        s.stroke([(6.0, y), (26.0, y)], 0.4, 0.4, mix(wood, "#1f1420", 0.5))
    if awake:
        s.part(s.poly([(5.4, 12.0), (26.6, 12.0), (26.6, 14.6), (5.4, 14.6)]), "#2a1420", **DET)
        s.teeth(5.4, 26.6, 12.0, 8, 1.6)
        s.evil_eye(12.0, 18.0, 1.3, 1.2, color="#ffd23a", glow=True)
        s.evil_eye(20.0, 18.0, 1.3, 1.2, color="#ffd23a", glow=True)
    else:
        s.stroke([(5.0, 13.2), (27.0, 13.2)], 0.6, 0.6)
        s.part(s.blob(16, 18.0, 2.2, 2.6, seed=351), gold)
        s.part(s.poly([(15.4, 17.4), (16.6, 17.4), (16.4, 20.0), (15.6, 20.0)]), "#1f1420", **DET)
    s.brand(24.4, 25.4, 0.8)
    return s


# ============================================================================ registry
# name -> (frame fn, frame count)
ENEMIES = {
    "walker_beetle": (walker_beetle, 3), "walker_penguin": (walker_penguin, 3), "walker_goblin": (walker_goblin, 3),
    "walker_pumpkin": (walker_pumpkin, 3), "walker_cactus": (walker_cactus, 3), "walker_crab": (walker_crab, 3),
    "walker_scarab": (walker_scarab, 3), "walker_martian": (walker_martian, 3),
    "spiky_hedgehog": (spiky_hedgehog, 2), "spiky_icespike": (spiky_icespike, 2),
    "turtle": (turtle, 5),
    "flyer_bird": (flyer_bird, 2), "flyer_bat": (flyer_bat, 2), "flyer_vulture": (flyer_vulture, 2),
    "flyer_gull": (flyer_gull, 2), "flyer_saucer": (flyer_saucer, 2),
    "hopper_frog": (hopper_frog, 2), "hopper_bunny": (hopper_bunny, 2),
    "plant": (plant, 2), "crusher": (crusher, 2),
    "thrower_goblin": (thrower_goblin, 2), "thrower_snowman": (thrower_snowman, 2),
    "cannon": (cannon, 2), "bullet": (bullet, 2),
    "ghost": (ghost, 4), "skeleton": (skeleton, 5), "drake": (drake, 3), "vampire": (vampire, 4),
    "werewolf": (werewolf, 4), "ghoul": (ghoul, 4), "bandit": (bandit, 4), "tumbleweed": (tumbleweed, 2),
    "pirate": (pirate, 4), "shark": (shark, 3), "mummy": (mummy, 4), "cobra": (cobra, 3),
    "blinker": (blinker, 4), "tripod": (tripod, 3), "shellback": (shellback, 2), "charger": (charger, 6),
    "bomber": (bomber, 4), "diver": (diver, 4), "mole": (mole, 4), "jelly": (jelly, 3), "spider": (spider, 4),
    "dropper": (dropper, 3), "puffer": (puffer, 3), "mimic": (mimic, 3),
}
