"""Trail bits (the shop's trails, worn in the levels and on the world map):
assets/gen/trails.png, one 16 px cell per frame, one row per trail (and per
variant of it). One art pixel is one game pixel, like the hats. How the bits
move, fade and are coloured is the game's (Trail.KINDS); the same art is used
in a level and, as billboards, on the world map.
  - Trails in the player's own look (comet, paint) are drawn in greys: the
    game maps them onto the look's palette (Vfx.TINT), dark to light.
  - Trails in a list of colours, or a rainbow (notes, confetti, rainbow), are
    drawn in white, which the game tints per bit.
Called by make_art.py, which passes its Canvas and colour helpers in.
"""
import math
import os

from PIL import Image

N = 16
C = None   # Canvas class
X = None   # hexc
CLEAR = (0, 0, 0, 0)


def _cv():
    return C(N, N)


def _rot(pts, cx, cy, deg):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * ca - (y - cy) * sa, cy + (x - cx) * sa + (y - cy) * ca) for x, y in pts]


def _ink():
    return X("#14101c")


# ---- the first six (the shop's originals) ----

def sparkle():
    gold, white = X("#ffe680"), X("#ffffff")
    frames = []
    for arm, diag in ((7, 3), (5, 2), (3, 1), (1, 0)):
        c = _cv()
        c.line(8 - arm, 8, 8 + arm, 8, gold)
        c.line(8, 8 - arm, 8, 8 + arm, gold)
        for d in range(1, diag + 1):
            for sx, sy in ((1, 1), (1, -1), (-1, 1), (-1, -1)):
                c.px(8 + sx * d, 8 + sy * d, gold)
        if arm > 1:
            c.line(8 - arm // 2, 8, 8 + arm // 2, 8, white)
            c.line(8, 8 - arm // 2, 8, 8 + arm // 2, white)
        c.px(8, 8, white)
        frames.append(c)
    return [frames]


def _heart(c, cx, cy, r, col):
    c.circle(cx - r * 0.55, cy - r * 0.25, r * 0.62, col)
    c.circle(cx + r * 0.55, cy - r * 0.25, r * 0.62, col)
    c.poly([(cx - r * 1.12, cy - r * 0.1), (cx + r * 1.12, cy - r * 0.1), (cx, cy + r * 1.05)], col)


def hearts():
    frames = []
    for r in (3.5, 5.5, 4.5):  # pops in, then settles
        c = _cv()
        _heart(c, 8, 8, r, X("#ff4a80"))
        c.px(int(8 - r * 0.6), int(8 - r * 0.45), X("#ffc0d8"))
        frames.append(c.outline(X("#5a0a24")))
    return [frames]


def bubbles():
    edge, inner, hi = X("#6ab8f0"), X("#bfe8ff", 70), X("#ffffff")
    frames = []
    for rx, ry in ((5, 5), (5.5, 4.5)):
        c = _cv()
        c.ellipse(8, 8, rx, ry, edge)
        c.ellipse(8, 8, rx - 1.2, ry - 1.2, inner)
        c.px(6, 5, hi)
        c.px(5, 6, hi)
        frames.append(c)
    c = _cv()  # pop
    for x, y in ((3, 8), (13, 8), (8, 3), (8, 13), (5, 5), (11, 5), (5, 11), (11, 11)):
        c.px(x, y, edge)
    frames.append(c)
    return [frames]


def _flame(c, k, outer, inner, core):
    c.ellipse(8, 10.5, 4.5 * k, 4 * k, outer)
    c.poly([(8 - 4.5 * k, 10.5), (8, 10.5 - 9 * k), (8 + 4.5 * k, 10.5)], outer)
    c.ellipse(8, 11, 2.8 * k, 2.6 * k, inner)
    c.poly([(8 - 2.8 * k, 11), (8, 11 - 6 * k), (8 + 2.8 * k, 11)], inner)
    if core:
        c.ellipse(8, 11.5, 1.2 * k, 1.2 * k, core)


def fire():
    frames = []
    for k, outer, inner, core in ((1.0, "#ff7a1a", "#ffd23a", "#fff8d0"), (0.8, "#ff5a1a", "#ffaa2a", "#ffe680"),
                                  (0.6, "#e83a1a", "#ff8a1a", None)):
        c = _cv()
        _flame(c, k, X(outer), X(inner), X(core) if core else None)
        frames.append(c)
    c = _cv()  # a wisp of smoke
    for x, y, r in ((7, 9, 2.6), (9.5, 8, 2.2), (8, 6, 1.8)):
        c.circle(x, y, r, X("#8a8a96", 170))
    frames.append(c)
    return [frames]


def _star(c, cx, cy, r, col, inner=0.45):
    pts = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * inner
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    c.poly(pts, col)


def stars():
    frames = []
    for glint in (False, True):
        c = _cv()
        _star(c, 8, 8.5, 6.5, X("#ffd23a"))
        _star(c, 7.5, 8.5, 3.0, X("#fff2a0"))
        c.outline(X("#7a4a00"))
        if glint:
            for x, y in ((11, 4), (10, 4), (12, 4), (11, 3), (11, 5)):
                c.px(x, y, X("#ffffff"))
        frames.append(c)
    return [frames]


def rainbow():
    frames = []
    for r in (5.5, 4.5, 3.5):
        c = _cv()
        c.circle(8, 8, r, X("#ffffff", 130))
        c.circle(8, 8, r - 1.2, X("#ffffff"))
        frames.append(c)
    return [frames]


# ---- the second batch ----

def notes():
    w = X("#ffffff")
    a = _cv()  # an eighth note
    a.ellipse(6.5, 12, 2.6, 2.0, w)
    a.rect(8, 3, 1, 9, w)
    a.line(9, 3, 11, 5, w)
    a.line(9, 4, 11, 6, w)
    a.line(11, 6, 11, 8, w)
    b = _cv()  # two beamed
    b.ellipse(4.5, 12.5, 2.4, 1.8, w)
    b.ellipse(11.5, 11, 2.4, 1.8, w)
    b.rect(6, 4, 1, 8, w)
    b.rect(13, 3, 1, 8, w)
    b.poly([(6, 4), (14, 2), (14, 4.5), (6, 6.5)], w)
    return [[a.outline(X("#1a1430"))], [b.outline(X("#1a1430"))]]


def _leaf(c, deg, squash, col, rib):
    pts = []
    for i in range(20):
        t = i / 20 * 2 * math.pi
        pts.append((8 + 6.0 * math.cos(t), 8 + 3.0 * squash * math.sin(t) * (1 - 0.35 * math.cos(t))))
    c.poly(_rot(pts, 8, 8, deg), col)
    (x0, y0), (x1, y1) = _rot([(2.5, 8), (12.5, 8)], 8, 8, deg)
    c.line(x0, y0, x1, y1, rib)


def leaves():
    out = []
    for col, rib in (("#f08a2a", "#a04a10"), ("#d8402a", "#8a1a10"), ("#e8c040", "#9a7a10")):
        frames = []
        for deg, sq in ((35, 1.0), (15, 0.75), (-5, 0.55), (15, 0.75)):  # rocking as it falls
            c = _cv()
            _leaf(c, deg, sq, X(col), X(rib))
            frames.append(c.outline(X("#3a1a08")))
        out.append(frames)
    return out


def _flake(c, r, col):
    for k in range(3):
        a = math.radians(90 + k * 60)
        dx, dy = r * math.cos(a), r * math.sin(a)
        c.line(8 - dx, 8 - dy, 8 + dx, 8 + dy, col)


def snow():
    white = X("#ffffff")
    a = _cv()
    _flake(a, 6, white)
    for k in range(6):  # a bead on each arm
        t = math.radians(90 + k * 60)
        a.px(round(8 + 4 * math.cos(t)), round(8 + 4 * math.sin(t)) - (1 if k in (0, 3) else 0), white)
    a.circle(8, 8, 1.2, X("#cfe8ff"))
    b = _cv()
    _flake(b, 4, white)
    b.circle(8, 8, 1.5, white)
    return [[a.outline(X("#6a98d8"))], [b.outline(X("#6a98d8"))]]


def coins():
    gold, dark, hi = X("#ffd23a"), X("#d0901a"), X("#fff2a0")
    frames = []
    for rx in (5.0, 3.4, 1.0, 3.4):  # spinning
        c = _cv()
        if rx > 2:
            c.ellipse(8, 8, rx, 5.5, gold)
            c.ellipse(8, 8, rx - 1.5, 3.9, dark)
            c.rect(8, 6, 1, 5, gold)
            c.px(int(8 - rx * 0.6), 5, hi)
        else:
            c.rect(7, 3, 2, 11, dark)
            c.rect(7, 3, 1, 11, gold)
        frames.append(c.outline(X("#6a3a00")))
    return [frames]


def _flower(c, stage, petal, centre):
    stem, leaf = X("#3a9a3a"), X("#5ad84a")
    if stage == 0:  # a sprout
        c.line(8, 15, 8, 12, stem)
        c.px(7, 12, leaf)
        c.px(6, 11, leaf)
        c.px(9, 11, leaf)
        c.px(10, 10, leaf)
        return
    if stage == 4:  # wilting
        c.line(8, 15, 8, 10, stem)
        c.line(8, 10, 10, 9, stem)
        c.px(7, 13, leaf)
        dull = tuple(int(v * 0.65) for v in petal[:3]) + (255,)
        for x, y in ((11, 10), (12, 11), (10, 11), (11, 12)):
            c.px(x, y, dull)
        return
    c.line(8, 15, 8, 8, stem)
    c.poly([(8, 13), (4, 11), (6, 13)], leaf)
    c.poly([(8, 12), (12, 10), (10, 12)], leaf)
    if stage == 1:  # a bud
        c.ellipse(8, 7, 1.6, 2.2, petal)
        return
    r = 2.6 if stage == 2 else 3.0
    for i in range(5):
        a = -math.pi / 2 + i * 2 * math.pi / 5
        c.circle(8 + r * math.cos(a), 6 + r * math.sin(a), 1.9, petal)
    c.circle(8, 6, 1.3, centre)


def flowers():
    out = []
    for petal, centre in (("#ff7ab0", "#ffe680"), ("#ffd23a", "#e8701a"), ("#6aa8ff", "#ffe680")):
        frames = []
        for stage in range(5):  # sprouts, buds, blooms, blooms, wilts
            c = _cv()
            _flower(c, stage, X(petal), X(centre))
            frames.append(c.outline(_ink()))
        out.append(frames)
    return out


def zap():
    paths = ([(5, 1), (9, 6), (6, 8), (11, 14)], [(10, 1), (6, 6), (10, 9), (5, 15)], [(2, 6), (7, 8), (9, 4), (14, 10)])
    out = []
    for pts in paths:
        frames = []
        for outer, core in (("#5ae8ff", "#ffffff"), ("#3a8aff", "#bff4ff")):
            c = _cv()
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                c.line(x0, y0, x1, y1, X(outer))
                c.line(x0 + 1, y0, x1 + 1, y1, X(outer))
            for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
                c.line(x0, y0, x1, y1, X(core))
            frames.append(c)
        out.append(frames)
    return out


def ghosts():
    white, shade, ink = X("#f4f6ff"), X("#c8d0e8"), X("#1a1430")
    frames = []
    for phase in (0, 1):  # the hem waves
        c = _cv()
        c.circle(8, 7, 5, white)
        c.rect(3, 7, 11, 5, white)
        for x in range(3, 14):
            if (x // 2 + phase) % 2 == 0:
                c.px(x, 12, white)
                c.px(x, 13, white)
        c.rect(3, 8, 1, 4, shade)
        c.rect(6, 6, 1, 2, ink)
        c.rect(10, 6, 1, 2, ink)
        c.px(8, 9, ink)
        frames.append(c.outline(X("#4a4a6a")))
    return [frames]


def confetti():
    w = X("#ffffff")
    frames = []
    for shape in range(4):  # tumbling
        c = _cv()
        if shape == 0:
            c.rect(5, 7, 6, 2, w)
        elif shape == 1:
            c.poly([(5, 11), (10, 5), (11.5, 6.5), (6.5, 12)], w)
        elif shape == 2:
            c.rect(7, 5, 2, 6, w)
        else:
            c.poly([(5, 5), (10, 10.5), (8.5, 12), (3.5, 6.5)], w)
        frames.append(c)
    return [frames]


def comet():
    frames = []
    for r in (5.5, 4.5, 3.2):
        c = _cv()
        c.circle(8, 8, r + 1, X("#6a6a6a", 110))
        c.circle(8, 8, r, X("#6a6a6a"))
        c.circle(8, 8, r - 1.3, X("#a8a8a8"))
        c.circle(8, 8, max(r - 2.8, 0.8), X("#ffffff"))
        frames.append(c)
    return [frames]


def bats():
    body, eye = X("#5a3a8a"), X("#ff4a4a")
    frames = []
    for up in (True, False):  # flapping
        c = _cv()
        if up:
            c.poly([(7, 9), (2, 3), (3, 7), (1, 8), (6, 10.5)], body)
            c.poly([(9, 9), (14, 3), (13, 7), (15, 8), (10, 10.5)], body)
        else:
            c.poly([(7, 9), (1, 11), (3.5, 11), (3, 13), (7, 10.5)], body)
            c.poly([(9, 9), (15, 11), (12.5, 11), (13, 13), (9, 10.5)], body)
        c.ellipse(8, 9, 2.2, 2.6, body)
        c.px(7, 6, body)
        c.px(9, 6, body)
        c.px(7, 8, eye)
        c.px(9, 8, eye)
        frames.append(c.outline(_ink()))
    return [frames]


def paint():
    mid, light, dark = X("#8a8a8a"), X("#d0d0d0"), X("#303030")
    side = []
    for splash in (True, False):  # side on (a level): a splash, then a puddle
        c = _cv()
        c.ellipse(8, 14.5, 6.5 if splash else 7, 1.6, mid)
        c.line(4, 14, 7, 14, light)
        if splash:
            c.circle(4, 10, 1.1, mid)
            c.circle(12, 9, 1.3, mid)
            c.circle(8, 7.5, 1.0, light)
        side.append(c.outline(dark))
    top = []
    for splash in (True, False):  # from above (the world map): a splat, then a puddle
        c = _cv()
        c.circle(8, 8, 4.5, mid)
        if splash:
            for x, y, r in ((3, 5, 1.6), (13, 6, 1.4), (12, 13, 1.7), (4, 12, 1.2), (8, 2.5, 1.0)):
                c.circle(x, y, r, mid)
        c.circle(7, 7, 1.6, light)
        top.append(c.outline(dark))
    return [side], [top]


# ---- the third batch ----

def petals():
    out = []
    for col, rib in (("#ffb0d0", "#e070a0"), ("#ffd8e8", "#f090b8")):
        frames = []
        for deg, sq in ((30, 0.9), (10, 0.65), (-10, 0.5), (10, 0.65)):
            c = _cv()
            pts = []
            for i in range(16):
                t = i / 16 * 2 * math.pi
                pts.append((8 + 4.5 * math.cos(t), 8 + 3.2 * sq * math.sin(t) * (1 - 0.3 * math.cos(t))))
            c.poly(_rot(pts, 8, 8, deg), X(col))
            c.px(8, 8, X(rib))
            frames.append(c.outline(X("#7a2a4a")))
        out.append(frames)
    return out


def smoke():
    frames = []
    for k in (0.6, 0.85, 1.0, 1.0):  # a puff that billows
        c = _cv()
        for x, y, r in ((6, 9, 3.2), (10, 8, 3.6), (8, 5.5, 3.0)):
            c.circle(8 + (x - 8) * k, 8 + (y - 8) * k, r * k, X("#9a9aa6"))
        c.circle(8 + (8 - 8) * k, 8 + (5.5 - 8) * k, 1.8 * k, X("#c8c8d2"))
        frames.append(c)
    return [frames]


def candy():
    frames = []
    for deg in (0, 45, 90, 135):  # tumbling
        c = _cv()
        body = _rot([(5, 6), (11, 6), (11, 10), (5, 10)], 8, 8, deg)
        left = _rot([(5, 8), (2, 5), (2, 11)], 8, 8, deg)
        right = _rot([(11, 8), (14, 5), (14, 11)], 8, 8, deg)
        c.poly(left, X("#d8d8d8"))
        c.poly(right, X("#d8d8d8"))
        c.poly(body, X("#ffffff"))
        frames.append(c.outline(X("#2a2030")))
    return [frames]


def skulls():
    bone, ink = X("#f0ead8"), X("#1a1420")
    frames = []
    for open_ in (False, True):
        c = _cv()
        c.circle(8, 7, 5, bone)
        c.rect(5, 10, 6, 3 if not open_ else 4, bone)
        c.rect(5, 6, 2, 2, ink)
        c.rect(9, 6, 2, 2, ink)
        c.px(8, 9, ink)
        for x in (6, 8, 10):
            c.px(x, 12 if not open_ else 13, ink)
        frames.append(c.outline(X("#3a3040")))
    return [frames]


def cash():
    green, dark, light = X("#5ab85a"), X("#2a7a3a"), X("#b8f0a8")
    frames = []
    for w in (6.0, 4.0, 1.0, 4.0):  # fluttering
        c = _cv()
        if w > 1.5:
            c.rect(8 - w, 5, w * 2, 6, green)
            c.rect(8 - w, 5, w * 2, 1, light)
            c.circle(8, 8, 1.6 if w > 5 else 1.0, dark)
        else:
            c.rect(7, 5, 2, 6, dark)
        frames.append(c.outline(X("#1a3a1a")))
    return [frames]


def feathers():
    white, rib = X("#f8f8ff"), X("#c8d0e0")
    frames = []
    for deg in (35, 15, -5, 15):
        c = _cv()
        pts = []
        for i in range(16):
            t = i / 16 * 2 * math.pi
            pts.append((8 + 6.0 * math.cos(t), 8 + 2.4 * math.sin(t) * (1 + 0.4 * math.cos(t))))
        c.poly(_rot(pts, 8, 8, deg), white)
        (x0, y0), (x1, y1) = _rot([(1, 8), (13, 8)], 8, 8, deg)
        c.line(x0, y0, x1, y1, rib)
        frames.append(c.outline(X("#6a7088")))
    return [frames]


def butterflies():
    white, body = X("#ffffff"), X("#2a2030")
    frames = []
    for open_ in (True, False):
        c = _cv()
        if open_:
            c.ellipse(4.5, 6, 3.5, 3.5, white)
            c.ellipse(11.5, 6, 3.5, 3.5, white)
            c.ellipse(5.5, 11, 2.5, 2.5, white)
            c.ellipse(10.5, 11, 2.5, 2.5, white)
        else:
            c.ellipse(6.5, 6, 1.8, 3.5, white)
            c.ellipse(9.5, 6, 1.8, 3.5, white)
            c.ellipse(7, 11, 1.5, 2, white)
            c.ellipse(9, 11, 1.5, 2, white)
        c.rect(8, 4, 1, 9, body)
        c.px(7, 3, body)
        c.px(9, 3, body)
        frames.append(c.outline(X("#2a2030")))
    return [frames]


def embers():
    frames = []
    for r, col in ((2.2, "#fff0a0"), (1.6, "#ffb040"), (1.0, "#ff6020")):
        c = _cv()
        c.circle(8, 8, r + 1.2, X(col, 120))
        c.circle(8, 8, r, X(col))
        frames.append(c)
    return [frames]


def glitter():
    frames = []
    for arm in (6, 4, 2):
        c = _cv()
        c.poly([(8, 8 - arm), (8 + arm * 0.5, 8), (8, 8 + arm), (8 - arm * 0.5, 8)], X("#a8a8a8"))
        c.px(8, 8, X("#ffffff"))
        if arm > 2:
            c.px(8, 8 - arm + 1, X("#ffffff"))
        frames.append(c)
    return [frames]


def slime():
    goo, light, dark = X("#6ad84a"), X("#c8ff9a"), X("#2a7a2a")
    side = []
    for splash in (True, False):  # side on: a splat, then a puddle
        c = _cv()
        c.ellipse(8, 14.5, 6.5 if splash else 7, 1.7, goo)
        c.line(4, 14, 7, 14, light)
        if splash:
            c.circle(5, 10, 1.2, goo)
            c.circle(11, 11, 1.0, goo)
            c.rect(10, 13, 1, 2, goo)
        side.append(c.outline(dark))
    top = []
    for splash in (True, False):  # from above (the world map)
        c = _cv()
        c.circle(8, 8, 4.5, goo)
        if splash:
            for x, y, r in ((3, 6, 1.5), (13, 5, 1.3), (12, 12, 1.6), (4, 12, 1.1)):
                c.circle(x, y, r, goo)
        c.circle(7, 7, 1.5, light)
        top.append(c.outline(dark))
    return [side], [top]


# ---- the third batch: thirty more ----

def moons():
    frames = []
    for k in (1.0, 0.85, 0.7):
        c = _cv()
        c.circle(8, 8, 5.5 * k, X("#fff2b0"))
        c.circle(10.5, 6.5, 5.0 * k, CLEAR)
        frames.append(c)
    for f in frames:
        for y in range(N):
            for x in range(N):
                if f.get(x, y)[3] > 0 and f.get(x + 1, y)[3] == 0:
                    f.px(x, y, X("#ffe070"))
    return [frames]


def diamonds():
    frames = []
    for w in (5.0, 3.5, 1.5, 3.5):
        c = _cv()
        c.poly([(8, 2), (8 + w, 7), (8, 14), (8 - w, 7)], X("#9ae8ff"))
        c.poly([(8, 2), (8 + w, 7), (8, 7)], X("#e8ffff"))
        c.line(8 - w, 7, 8 + w, 7, X("#5ab8e8"))
        frames.append(c.outline(X("#1a3a5a")))
    return [frames]


def clovers():
    out = []
    for col in ("#4ab84a", "#6ad86a"):
        frames = []
        for deg in (0, 30, 60, 30):
            c = _cv()
            for a in (0, 90, 180, 270):
                (x, y), = _rot([(8, 4.5)], 8, 8, a + deg)
                c.circle(x, y, 2.6, X(col))
            (x0, y0), (x1, y1) = _rot([(8, 8), (8, 14)], 8, 8, deg)
            c.line(x0, y0, x1, y1, X("#2a7a2a"))
            frames.append(c.outline(X("#1a4a1a")))
        out.append(frames)
    return out


def raindrops():
    frames = []
    for h in (4, 5, 6):
        c = _cv()
        c.poly([(8, 8 - h), (11, 9), (8, 12), (5, 9)], X("#7ac8ff"))
        c.circle(8, 9.5, 3, X("#7ac8ff"))
        c.px(7, 8, X("#e8f8ff"))
        frames.append(c.outline(X("#2a5a8a")))
    return [frames]


def pixels():
    frames = []
    for s in (5, 4, 3, 2):
        c = _cv()
        c.rect(8 - s, 8 - s, s * 2, s * 2, X("#e8e8e8"))
        c.rect(8 - s, 8 - s, s * 2, 1, X("#ffffff"))
        frames.append(c)
    return [frames]


def bubblegum():
    frames = []
    for r in (2.5, 4.0, 5.5, 6.5):
        c = _cv()
        c.circle(8, 8, r, X("#ff9ad0"))
        c.circle(8 - r * 0.4, 8 - r * 0.4, max(r * 0.3, 0.8), X("#ffe0f0"))
        frames.append(c.outline(X("#a83a7a")))
    return [frames]


def _paw(c, cx, cy, col):
    c.ellipse(cx, cy + 2, 3, 2.4, col)
    for dx, dy in ((-3, -1.5), (-1, -3.5), (1.2, -3.5), (3.2, -1.5)):
        c.circle(cx + dx, cy + dy, 1.2, col)


def paws():
    side = []
    for _ in range(2):
        c = _cv()
        c.ellipse(8, 14.5, 4, 1.4, X("#5a3a2a"))
        c.circle(5, 13.2, 0.9, X("#5a3a2a"))
        c.circle(11, 13.2, 0.9, X("#5a3a2a"))
        side.append(c)
    top = []
    for _ in range(2):
        c = _cv()
        _paw(c, 8, 8, X("#5a3a2a"))
        top.append(c)
    return [side], [top]


def footprints():
    side = []
    for _ in range(2):
        c = _cv()
        c.ellipse(8, 14.5, 5, 1.4, X("#3a3040", 200))
        side.append(c)
    top = []
    for _ in range(2):
        c = _cv()
        c.ellipse(8, 9, 2.6, 4, X("#3a3040", 200))
        for x in (6, 7.5, 9, 10.5):
            c.circle(x, 3.8, 0.7, X("#3a3040", 200))
        top.append(c)
    return [side], [top]


def orbs():
    frames = []
    for r in (4.0, 3.2, 2.4, 1.6):
        c = _cv()
        c.circle(8, 8, r + 1.5, X("#b0b0b0", 90))
        c.circle(8, 8, r, X("#d8d8d8"))
        c.circle(7, 7, r * 0.45, X("#ffffff"))
        frames.append(c)
    return [frames]


def runes():
    shapes = [[(5, 3, 5, 13), (5, 3, 11, 7), (5, 8, 11, 12)], [(8, 2, 8, 14), (4, 6, 12, 10), (12, 6, 4, 10)],
              [(4, 13, 8, 3), (8, 3, 12, 13), (6, 8, 10, 8)], [(5, 3, 11, 3), (8, 3, 8, 13), (5, 13, 11, 9)]]
    frames = []
    for lines in shapes:
        c = _cv()
        for x0, y0, x1, y1 in lines:
            c.line(x0, y0, x1, y1, X("#c89aff"))
        frames.append(c.outline(X("#4a2a8a", 180)))
    return [frames]


def shards():
    frames = []
    for deg in (0, 40, 80, 120):
        c = _cv()
        c.poly(_rot([(8, 2), (11, 9), (8, 14), (6, 9)], 8, 8, deg), X("#bfefff"))
        c.poly(_rot([(8, 2), (11, 9), (8, 9)], 8, 8, deg), X("#ffffff"))
        frames.append(c.outline(X("#4a8ab8")))
    return [frames]


def sand():
    frames = []
    for k in (0.6, 0.9, 1.1, 1.2):
        c = _cv()
        for x, y, r in ((6, 10, 2.6), (10, 10, 2.8), (8, 8, 2.4)):
            c.circle(8 + (x - 8) * k, 8 + (y - 8) * k, r * k, X("#e8c88a"))
        c.circle(8, 8 - k, 1.2 * k, X("#f8e8b8"))
        frames.append(c)
    return [frames]


def _pips(c, n, deg):
    spots = {1: [(8, 8)], 2: [(6, 6), (10, 10)], 3: [(5.5, 5.5), (8, 8), (10.5, 10.5)],
             4: [(6, 6), (10, 6), (6, 10), (10, 10)], 5: [(5.5, 5.5), (10.5, 5.5), (8, 8), (5.5, 10.5), (10.5, 10.5)],
             6: [(6, 5), (10, 5), (6, 8), (10, 8), (6, 11), (10, 11)]}[n]
    for (x, y) in _rot(spots, 8, 8, deg):
        c.circle(x, y, 0.9, X("#1a1420"))


def dice():
    frames = []
    for i, deg in enumerate((0, 25, 50, 75)):
        c = _cv()
        c.poly(_rot([(3, 3), (13, 3), (13, 13), (3, 13)], 8, 8, deg), X("#f8f8f8"))
        _pips(c, (i % 6) + 1 if i < 3 else 6, deg)
        frames.append(c.outline(X("#3a3040")))
    return [frames]


def cards():
    out = []
    for suit, col in (("heart", "#d8323c"), ("spade", "#1a1420"), ("diamond", "#d8323c"), ("club", "#1a1420")):
        frames = []
        for w in (4.5, 3.0, 1.0, 3.0):
            c = _cv()
            c.rect(8 - w, 2, w * 2, 12, X("#fafafa"))
            if w > 2:
                if suit == "heart":
                    c.circle(7, 7, 1.4, X(col))
                    c.circle(9, 7, 1.4, X(col))
                    c.poly([(5.6, 7.5), (10.4, 7.5), (8, 10.5)], X(col))
                elif suit == "diamond":
                    c.poly([(8, 5), (10, 8), (8, 11), (6, 8)], X(col))
                elif suit == "spade":
                    c.poly([(8, 5), (10.5, 8.5), (5.5, 8.5)], X(col))
                    c.circle(6.8, 8.6, 1.3, X(col))
                    c.circle(9.2, 8.6, 1.3, X(col))
                    c.rect(7.5, 9, 1, 2.5, X(col))
                else:
                    for x, y in ((8, 6), (6.5, 8.5), (9.5, 8.5)):
                        c.circle(x, y, 1.3, X(col))
                    c.rect(7.5, 9, 1, 2.5, X(col))
            frames.append(c.outline(X("#3a3040")))
        out.append(frames)
    return out


def donuts():
    out = []
    for icing in ("#ff9ac8", "#7a4a2a", "#9ad8ff"):
        frames = []
        for deg in (0, 45, 90, 135):
            c = _cv()
            c.circle(8, 8, 5.5, X("#d8a050"))
            c.circle(8, 7.5, 4.8, X(icing))
            c.circle(8, 8, 1.8, CLEAR)
            for (x, y) in _rot([(5, 6), (11, 7), (8, 4), (6, 10.5), (10, 10)], 8, 8, deg):
                c.px(x, y, X(("#ffffff", "#ffe14d", "#5ad8ff")[int(x + y) % 3]))
            frames.append(c.outline(X("#5a3a1a")))
        out.append(frames)
    return out


def fruit():
    out = []
    # an apple, a cherry pair, an orange
    for kind in ("apple", "cherry", "orange"):
        frames = []
        for deg in (0, 20, 0, -20):
            c = _cv()
            if kind == "apple":
                c.circle(8, 9, 5, X("#e2453c"))
                c.circle(6.5, 7.5, 1.3, X("#ff9a8a"))
                c.line(8, 4, 9, 2, X("#5a3a1a"))
                c.ellipse(10.5, 3.5, 2, 1, X("#4caf3a"))
            elif kind == "cherry":
                c.circle(5.5, 11, 2.8, X("#c8203c"))
                c.circle(10.5, 11, 2.8, X("#c8203c"))
                c.line(5.5, 9, 8, 3, X("#3a7a2a"))
                c.line(10.5, 9, 8, 3, X("#3a7a2a"))
                c.px(5, 10, X("#ff8a9a"))
                c.px(10, 10, X("#ff8a9a"))
            else:
                c.circle(8, 9, 5, X("#ff9a2a"))
                c.circle(6.5, 7.5, 1.2, X("#ffd08a"))
                c.ellipse(8, 3.8, 1.8, 1, X("#4caf3a"))
            out_c = C(N, N)
            for y in range(N):
                for x in range(N):
                    (sx, sy), = _rot([(x, y)], 8, 8, -deg)
                    col = c.get(int(round(sx)), int(round(sy)))
                    if col[3] > 0:
                        out_c.px(x, y, col)
            frames.append(out_c.outline(X("#2a1a1a")))
        out.append(frames)
    return out


def gems():
    out = []
    for col, hi in (("#e2453c", "#ffb0a8"), ("#3fbf5a", "#b0ffc0"), ("#3a6ad8", "#b0c8ff"), ("#b04ad8", "#e8b0ff")):
        frames = []
        for w in (5.0, 3.5, 1.5, 3.5):
            c = _cv()
            c.poly([(8 - w, 6), (8 - w * 0.5, 3), (8 + w * 0.5, 3), (8 + w, 6), (8, 13)], X(col))
            c.poly([(8 - w * 0.5, 3), (8, 6), (8 - w, 6)], X(hi))
            frames.append(c.outline(X("#1a1420")))
        out.append(frames)
    return out


def rings():
    frames = []
    for r in (2.0, 3.5, 5.0, 6.5):
        c = _cv()
        c.circle(8, 8, r, X("#e8e8e8"))
        c.circle(8, 8, max(r - 1.3, 0.0), CLEAR)
        frames.append(c)
    return [frames]


def chevrons():
    frames = []
    for k in (1.0, 0.8, 0.6):
        c = _cv()
        for dx in (-3, 2):
            c.poly([(8 + dx - 2 * k, 3), (8 + dx + 2 * k, 8), (8 + dx - 2 * k, 13),
                    (8 + dx - 4 * k, 13), (8 + dx, 8), (8 + dx - 4 * k, 3)], X("#e8e8e8"))
        frames.append(c)
    return [frames]


def hexes():
    frames = []
    for r in (5.5, 4.5, 3.5, 2.5):
        c = _cv()
        pts = [(8 + r * math.cos(math.radians(60 * i + 30)), 8 + r * math.sin(math.radians(60 * i + 30))) for i in range(6)]
        c.poly(pts, X("#4affd8", 160))
        inner = [(8 + (r - 1.5) * math.cos(math.radians(60 * i + 30)), 8 + (r - 1.5) * math.sin(math.radians(60 * i + 30)))
                 for i in range(6)]
        if r > 2:
            c.poly(inner, CLEAR)
        frames.append(c)
    return [frames]


def binary():
    out = []
    for digit in ("0", "1"):
        frames = []
        for a in (255, 200, 140):
            c = _cv()
            col = X("#5aff7a", a)
            if digit == "0":
                c.rect(5, 3, 6, 10, col)
                c.rect(7, 5, 2, 6, CLEAR)
            else:
                c.rect(7, 3, 2, 10, col)
                c.rect(5, 4, 2, 2, col)
                c.rect(5, 12, 6, 1, col)
            frames.append(c)
        out.append(frames)
    return out


def planets():
    out = []
    for body, ring in (("#ff9a5a", "#ffe0a0"), ("#7ab8ff", "#d8f0ff"), ("#c89aff", "#ffd8ff")):
        frames = []
        for tilt in (0.0, 0.5, 1.0, 0.5):
            c = _cv()
            c.ellipse(8, 8, 7.2, 1.6 + tilt, X(ring))
            c.circle(8, 8, 3.8, X(body))
            c.ellipse(8, 8.6 + tilt * 0.3, 7.2, 1.0 + tilt * 0.5, X(ring))
            c.circle(8, 7.4 - tilt * 0.5, 3.4, X(body))
            c.circle(7, 6.5, 1.0, X("#ffffff", 160))
            frames.append(c.outline(X("#1a1430")))
        out.append(frames)
    return out


def fish():
    out = []
    for col, fin in (("#ff9a2a", "#ffd08a"), ("#5ab8ff", "#c8ecff")):
        frames = []
        for tail in (2, 0, -2, 0):
            c = _cv()
            c.ellipse(7, 8, 5, 3.4, X(col))
            c.poly([(11, 8), (15, 5 + tail * 0.5), (15, 11 + tail * 0.5)], X(fin))
            c.circle(4.5, 7, 1.0, X("#1a1420"))
            c.px(7, 10, X(fin))
            frames.append(c.outline(X("#1a2a3a")))
        out.append(frames)
    return out


def balloons():
    frames = []
    for sway in (0, 1, 0, -1):
        c = _cv()
        c.ellipse(8 + sway * 0.5, 6, 4.2, 5, X("#e8e8e8"))
        c.poly([(7 + sway * 0.5, 10.5), (9 + sway * 0.5, 10.5), (8 + sway * 0.5, 12)], X("#e8e8e8"))
        c.line(8 + sway * 0.5, 12, 8 - sway, 15, X("#a8a8a8"))
        c.circle(6.5 + sway * 0.5, 4, 1.1, X("#ffffff"))
        frames.append(c)
    return [frames]


def popcorn():
    frames = []
    for deg in (0, 60, 120):
        c = _cv()
        for (x, y), r in zip(_rot([(6, 8), (10, 7), (8, 10.5), (8, 5.5)], 8, 8, deg), (2.6, 2.4, 2.2, 2.0)):
            c.circle(x, y, r, X("#fff8e0"))
        for (x, y) in _rot([(7, 9), (9.5, 8)], 8, 8, deg):
            c.px(x, y, X("#ffd060"))
        frames.append(c.outline(X("#a8843a")))
    return [frames]


def crowns():
    frames = []
    for deg in (-15, 0, 15, 0):
        c = _cv()
        pts = [(3, 12), (3, 5), (5.5, 8), (8, 3), (10.5, 8), (13, 5), (13, 12)]
        c.poly(_rot(pts, 8, 8, deg), X("#f2c632"))
        (x, y), = _rot([(8, 10)], 8, 8, deg)
        c.px(x, y, X("#e2453c"))
        frames.append(c.outline(X("#7a5a1a")))
    return [frames]


def eyes():
    frames = []
    for lid in (0.0, 0.0, 0.6, 1.0):
        c = _cv()
        h = 3.6 * (1.0 - lid) + 0.4
        c.ellipse(8, 8, 5.5, h, X("#f8f8ff"))
        if lid < 0.9:
            c.circle(8, 8, min(2.4, h), X("#e2453c"))
            c.circle(8, 8, min(1.0, h * 0.5), X("#1a1420"))
        frames.append(c.outline(X("#3a1a3a")))
    return [frames]


def fireworks():
    frames = []
    for r in (1.5, 3.5, 5.5, 6.5):
        c = _cv()
        for i in range(8):
            a = math.radians(45 * i)
            x0, y0 = 8 + math.cos(a) * r * 0.5, 8 + math.sin(a) * r * 0.5
            x1, y1 = 8 + math.cos(a) * r, 8 + math.sin(a) * r
            c.line(x0, y0, x1, y1, X("#f0f0f0"))
        c.px(8, 8, X("#ffffff"))
        frames.append(c)
    return [frames]


def bones():
    frames = []
    for deg in (0, 45, 90, 135):
        c = _cv()
        (x0, y0), (x1, y1) = _rot([(4, 8), (12, 8)], 8, 8, deg)
        c.line(x0, y0, x1, y1, X("#f0ead8"))
        (a0, b0), (a1, b1) = _rot([(4, 8), (12, 8)], 8, 8, deg)
        for (x, y) in _rot([(3.2, 6.8), (3.2, 9.2), (12.8, 6.8), (12.8, 9.2)], 8, 8, deg):
            c.circle(x, y, 1.4, X("#f0ead8"))
        c.line(a0, b0, a1, b1, X("#f0ead8"))
        frames.append(c.outline(X("#5a4a3a")))
    return [frames]


def nebula():
    frames = []
    for k in (0.7, 1.0, 1.2, 1.3):
        c = _cv()
        for x, y, r, a in ((6, 9, 3.4, 120), (10, 7, 3.0, 140), (8, 8, 2.2, 200)):
            c.circle(8 + (x - 8) * k, 8 + (y - 8) * k, r * k, X("#e0e0e0", a))
        c.px(7, 7, X("#ffffff"))
        frames.append(c)
    return [frames]


# ---- twenty more ----

def _still(draw, n=2, edge="#14101c"):
    """`n` frames of draw(c, i), each with an ink edge."""
    out = []
    for i in range(n):
        c = _cv()
        draw(c, i)
        if edge:
            c.outline(X(edge))
        out.append(c)
    return [out]


def doves():
    def d(c, i):
        w, s = X("#ffffff"), X("#c8d8f0")
        c.ellipse(8, 9, 4, 2.2, w)
        c.circle(12, 7.5, 1.8, w)
        c.px(14, 8, X("#ffb03a"))
        c.px(12, 7, X("#1f1420"))
        c.poly([(5, 9), (1, 7), (1, 11)], s)
        c.poly([(6, 8), (10, 8), (6, 2)], s) if i == 0 else c.poly([(6, 10), (10, 10), (6, 14)], s)
        c.px(13, 10, X("#5ac85a"))
    return _still(d)


def crosses():
    frames = []
    for r in (6, 5, 4, 2):
        c = _cv()
        c.circle(8, 7, r, X("#fff0a8", 70))
        c.rect(7, 2, 2, 12, X("#ffd86a"))
        c.rect(4, 5, 8, 2, X("#ffd86a"))
        c.line(7, 2, 7, 13, X("#fffbe0"))
        c.line(4, 5, 11, 5, X("#fffbe0"))
        frames.append(c)
    return [frames]


def suns():
    def d(c, i):
        for k in range(8):
            a = k * 45 + i * 22.5
            c.poly(_rot([(6.5, 4), (9.5, 4), (8, 0.5)], 8, 8, a), X("#ff9a2a"))
        c.circle(8, 8, 4, X("#ffd23a"))
        c.circle(7, 7, 1.8, X("#fff6b0"))
    return _still(d, 2, "#8a3a00")


def aurora():
    frames = []
    for i in range(3):
        c = _cv()
        for x in range(16):
            y = 8 + 3 * math.sin((x + i * 5) * 0.4)
            for k in range(8):
                c.px(x, int(y - k + 3), X("#ffffff", 210 - k * 25))
        frames.append(c)
    return [frames]


def magma():
    def d(c, i):
        r = (5.2, 4.6)[i]
        c.circle(8, 8, r, X("#e8401a"))
        c.circle(8, 8, r - 1.5, X("#ff8a1a"))
        c.circle(7, 7, 1.6, X("#ffe86a"))
        for x, y in ((4, 9), (11, 6), (9, 12)):
            c.rect(x, y, 2, 1, X("#5a1410"))
    return _still(d, 2, "#3a0c0a")


def mint():
    def d(c, i):
        c.circle(8, 8, 5.5, X("#ffffff"))
        for k in range(4):
            a = k * 90 + i * 45
            c.poly(_rot([(8, 8), (6.5, 2.8), (10.5, 3.2)], 8, 8, a), X("#3ad8a0"))
        c.circle(8, 8, 1.2, X("#d8fff0"))
    return _still(d)


def berries():
    def d(c, i):
        c.circle(8, 9, 5, X("#4a5ae8"))
        c.circle(6, 7.5, 1.3, X("#c0ccff"))
        for k in range(5):
            c.poly(_rot([(8, 8.5), (7, 5.5), (9, 5.5)], 9, 8, k * 72 + i * 36), X("#26308a"))
        c.poly(_rot([(8, 5), (13, 4), (11, 1)], 8, 5, i * 14), X("#5ad05a"))
    return _still(d)


def lemons():
    def d(c, i):
        pts = [(1, 8), (4, 5), (8, 3.5), (12, 5), (15, 8), (12, 11), (8, 12.5), (4, 11)]
        c.poly(_rot(pts, 8, 8, 25 + i * 50), X("#ffe83a"))
        c.circle(7, 7, 1.4, X("#fffcc0"))
        c.px(10, 10, X("#d8b01a"))
    return _still(d)


def melons():
    def d(c, i):
        a = i * 30 - 15
        c.poly(_rot([(1, 5), (15, 5), (12, 11), (8, 13), (4, 11)], 8, 8, a), X("#2a9a4a"))
        c.poly(_rot([(2.5, 5), (13.5, 5), (11, 9.5), (8, 11.3), (5, 9.5)], 8, 8, a), X("#d8ffc0"))
        c.poly(_rot([(3.5, 5), (12.5, 5), (10.5, 8.8), (8, 10.2), (5.5, 8.8)], 8, 8, a), X("#ff4a6a"))
        for x, y in _rot([(6, 7), (8, 8.5), (10, 7)], 8, 8, a):
            c.px(int(x), int(y), X("#2a1420"))
    return _still(d)


def jellyfish():
    def d(c, i):
        c.ellipse(8, 6, 5, 4, X("#ff9af0"))
        c.rect(3, 6, 10, 2, X("#d86ae0"))
        c.circle(6, 5, 1.2, X("#ffe0ff"))
        for k, x in enumerate((4, 7, 10, 12)):
            c.line(x, 8, x + (1 if (k + i) % 2 else -1), 11, X("#c08aff"))
            c.line(x + (1 if (k + i) % 2 else -1), 11, x, 14, X("#a06ae8"))
    return _still(d)


def stardust():
    frames = []
    for i in range(4):
        c = _cv()
        for k, (x, y) in enumerate(((3, 4), (11, 3), (7, 8), (13, 10), (4, 12), (10, 13))):
            if (k + i) % 4 == 3:
                continue
            c.px(x, y, X("#ffffff"))
            if (k + i) % 4 == 0:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    c.px(x + dx, y + dy, X("#ffffff", 150))
        frames.append(c)
    return [frames]


def shells():
    def d(c, i):
        base = [(8, 13.5), (2, 8), (3, 4.5), (6, 2.5), (10, 2.5), (13, 4.5), (14, 8)]
        a = i * 24 - 12
        c.poly(_rot(base, 8, 8, a), X("#ffb8a0"))
        for x in (4, 6.5, 9.5, 12):
            (x0, y0), (x1, y1) = _rot([(8, 12.5), (x, 4.5)], 8, 8, a)
            c.line(int(x0), int(y0), int(x1), int(y1), X("#f07a7a"))
    return _still(d)


def cupcakes():
    def d(c, i):
        c.poly([(4, 9), (12, 9), (11, 14), (5, 14)], X("#5ac8f0"))
        for x in (6, 8, 10):
            c.line(x, 10, x, 13, X("#2a8ac0"))
        c.ellipse(8, 8, 5, 2.4, X("#ff9ad0"))
        c.ellipse(8, 5.5, 3.3, 2, X("#ffc0e4"))
        c.circle(8, 3, 1.4, X("#e8304a"))
        for x, y in (((5, 8), (10, 6)), ((7, 7), (11, 8)))[i]:
            c.px(x, y, X("#fff06a"))
    return _still(d)


def ladybugs():
    def d(c, i):
        c.circle(8, 4, 2.4, X("#2a2030"))
        c.px(7, 3, X("#ffffff"))
        c.px(9, 3, X("#ffffff"))
        if i:  # (wings out)
            c.ellipse(3, 11, 2, 3.2, X("#e0f0ff"))
            c.ellipse(13, 11, 2, 3.2, X("#e0f0ff"))
        c.ellipse(8, 10, 5, 4.6, X("#f03a40"))
        c.line(8, 6, 8, 14, X("#2a2030"))
        for x, y in ((5, 8), (10, 8), (5, 11), (10, 11)):
            c.rect(x, y, 2, 2, X("#2a2030"))
    return _still(d)


def mushrooms():
    def d(c, i):
        c.rect(6, 8, 4, 6, X("#fff0d8"))
        c.ellipse(8, 7, 6, 4, X("#9a4ae0"))
        c.rect(2, 8, 12, 2, X("#7a30c0"))
        for x, y in (((5, 5), (9, 4), (11, 7)), ((4, 6), (8, 5), (11, 5)))[i]:
            c.circle(x, y, 1.1, X("#8affd8"))
    return _still(d)


def puzzle():
    def d(c, i):
        w = X("#ffffff")
        c.rect(2, 6, 9, 9, w)
        c.rect(5, 4, 3, 2, w)
        c.rect(4, 2, 5, 3, w)
        c.rect(11, 9, 2, 3, w)
        c.rect(12, 8, 3, 5, w)
        c.rect(2, 9, 2, 3, CLEAR)
        c.rect(5, 13, 3, 2, CLEAR)
        c.line(9, 7, 9, 13, X("#c0c0cc"))
    return _still(d, 1)


def planes():
    def d(c, i):
        a = -18 + i * 14
        c.poly(_rot([(1, 5), (15, 7), (6, 9)], 8, 8, a), X("#ffffff"))
        c.poly(_rot([(6, 9), (15, 7), (8, 13)], 8, 8, a), X("#9ac0f0"))
        (x0, y0), (x1, y1) = _rot([(6, 9), (14, 7)], 8, 8, a)
        c.line(int(x0), int(y0), int(x1), int(y1), X("#5a80c0"))
    return _still(d)


def pizza():
    def d(c, i):
        a = i * 40 - 20
        c.poly(_rot([(1.5, 3), (14.5, 3), (8, 15)], 8, 8, a), X("#ffd05a"))
        c.poly(_rot([(1, 1.5), (15, 1.5), (14, 4.5), (2, 4.5)], 8, 8, a), X("#c87a30"))
        for x, y in _rot([(6, 7), (10, 6.5), (8, 10.5)], 8, 8, a):
            c.circle(x, y, 1.3, X("#d8303a"))
    return _still(d)


def ribbons():
    frames = []
    for i in range(3):
        c = _cv()
        for x in range(1, 15):
            y = 8 + 4 * math.sin((x + i * 4.5) * 0.52)
            up = math.cos((x + i * 4.5) * 0.52) > 0
            c.rect(x, int(y) - 1, 1, 4, X("#ffffff") if up else X("#b8b8c4"))
        c.outline(_ink())
        frames.append(c)
    return [frames]


def toxic():
    def d(c, i):
        c.circle(8, 9, 4.6, X("#7af03a"))
        c.circle(6.5, 7.5, 1.4, X("#e8ffc0"))
        c.circle((12, 11)[i], (4, 3)[i], 1.5, X("#a8ff5a"))
        c.circle((4, 5)[i], (3, 2)[i], 1, X("#a8ff5a"))
        c.rect(8, 10, 3, 2, X("#3aa01a"))
    return _still(d, 2, "#1a4a10")


# kind: painter (returns [variant: [frames]], or (side, top) for a trail that lies flat on the map)
KINDS = [
    ("sparkle", sparkle), ("hearts", hearts), ("bubbles", bubbles), ("fire", fire), ("stars", stars),
    ("rainbow", rainbow), ("notes", notes), ("leaves", leaves), ("snow", snow), ("coins", coins),
    ("flowers", flowers), ("zap", zap), ("ghosts", ghosts), ("confetti", confetti), ("comet", comet),
    ("bats", bats), ("paint", paint),
    ("petals", petals), ("smoke", smoke), ("candy", candy), ("skulls", skulls), ("cash", cash),
    ("feathers", feathers), ("butterflies", butterflies), ("embers", embers), ("glitter", glitter), ("slime", slime),
    ("moons", moons), ("diamonds", diamonds), ("clovers", clovers), ("raindrops", raindrops), ("pixels", pixels),
    ("bubblegum", bubblegum), ("paws", paws), ("footprints", footprints), ("orbs", orbs), ("runes", runes),
    ("shards", shards), ("sand", sand), ("dice", dice), ("cards", cards), ("donuts", donuts), ("fruit", fruit),
    ("gems", gems), ("rings", rings), ("chevrons", chevrons), ("hexes", hexes), ("binary", binary),
    ("planets", planets), ("fish", fish), ("balloons", balloons), ("popcorn", popcorn), ("crowns", crowns),
    ("eyes", eyes), ("fireworks", fireworks), ("bones", bones), ("nebula", nebula),
    ("doves", doves), ("crosses", crosses), ("suns", suns), ("aurora", aurora), ("magma", magma), ("mint", mint),
    ("berries", berries), ("lemons", lemons), ("melons", melons), ("jellyfish", jellyfish), ("stardust", stardust),
    ("shells", shells), ("cupcakes", cupcakes), ("ladybugs", ladybugs), ("mushrooms", mushrooms), ("puzzle", puzzle),
    ("planes", planes), ("pizza", pizza), ("ribbons", ribbons), ("toxic", toxic),
]


def build(out, canvas_cls, hexc):
    global C, X
    C, X = canvas_cls, hexc
    rows = []    # [frames]
    kinds = {}
    for kind, paint_fn in KINDS:
        got = paint_fn()
        top = None
        if isinstance(got, tuple):
            got, top = got
        kinds[kind] = {"row": len(rows), "frames": len(got[0]), "variants": len(got)}
        rows.extend(got)
        if top is not None:
            kinds[kind]["top"] = len(rows)
            rows.extend(top)
    cols = max(len(r) for r in rows)
    sheet = Image.new("RGBA", (cols * N, len(rows) * N))
    for y, frames in enumerate(rows):
        for x, c in enumerate(frames):
            sheet.paste(c.image(1), (x * N, y * N))
    sheet.save(os.path.join(out, "trails.png"))
    print(f"trails: {len(kinds)} ({len(rows)} rows)")
    return {"path": "res://assets/gen/trails.png", "cell": N, "kinds": kinds}
