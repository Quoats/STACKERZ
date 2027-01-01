"""Generates the game's pixel art into assets/gen/.

Everything is drawn from code: shapes, palettes and a fixed random seed, so the
output is identical every run and fully original. Re-run after edits:

    python tools/make_art.py

Outputs:
  tiles_<theme>.png      64 px terrain/hazard/block/decor tiles for one theme
  bg_<theme>_<n>.png     3 tileable parallax layers per theme
  sprites/<name>.png     sprite sheets (enemies, NPCs, bosses, props)
  atlas.json             where everything is, read by scripts/game/art.gd
Art is drawn at 1x ("native") and scaled up with nearest-neighbour, so one
art pixel is SCALE x SCALE screen pixels.
"""
import json
import math
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "gen")
SCALE = 2
T = 32  # native tile size (64 px in game)
COLS = 8


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    """f > 1 lightens, f < 1 darkens."""
    r, g, b, a = c
    if f >= 1:
        return (int(r + (255 - r) * (f - 1)), int(g + (255 - g) * (f - 1)), int(b + (255 - b) * (f - 1)), a)
    return (int(r * f), int(g * f), int(b * f), a)


CLEAR = (0, 0, 0, 0)


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.a = np.zeros((h, w, 4), np.uint8)

    def px(self, x, y, c):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h:
            self.a[y, x] = c

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return tuple(self.a[y, x])
        return CLEAR

    def rect(self, x, y, w, h, c):
        x0, y0 = max(int(x), 0), max(int(y), 0)
        x1, y1 = min(int(x + w), self.w), min(int(y + h), self.h)
        if x1 > x0 and y1 > y0:
            self.a[y0:y1, x0:x1] = c

    def ellipse(self, cx, cy, rx, ry, c):
        ys, xs = np.mgrid[0:self.h, 0:self.w]
        m = ((xs + 0.5 - cx) / max(rx, 0.01)) ** 2 + ((ys + 0.5 - cy) / max(ry, 0.01)) ** 2 <= 1.0
        self.a[m] = c

    def circle(self, cx, cy, r, c):
        self.ellipse(cx, cy, r, r, c)

    def line(self, x0, y0, x1, y1, c):
        x0, y0, x1, y1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def poly(self, pts, c):
        ys, xs = np.mgrid[0:self.h, 0:self.w]
        px, py = xs + 0.5, ys + 0.5
        inside = np.zeros((self.h, self.w), bool)
        n = len(pts)
        for i in range(n):
            x0, y0 = pts[i]
            x1, y1 = pts[(i + 1) % n]
            cond = ((y0 > py) != (y1 > py))
            xint = (x1 - x0) * (py - y0) / ((y1 - y0) if y1 != y0 else 1e-9) + x0
            inside ^= cond & (px < xint)
        self.a[inside] = c

    def mask(self):
        return self.a[:, :, 3] > 0

    def outline(self, c, diagonal=False):
        m = self.mask()
        grow = np.zeros_like(m)
        grow[1:, :] |= m[:-1, :]
        grow[:-1, :] |= m[1:, :]
        grow[:, 1:] |= m[:, :-1]
        grow[:, :-1] |= m[:, 1:]
        if diagonal:
            grow[1:, 1:] |= m[:-1, :-1]
            grow[:-1, :-1] |= m[1:, 1:]
            grow[1:, :-1] |= m[:-1, 1:]
            grow[:-1, 1:] |= m[1:, :-1]
        self.a[grow & ~m] = c
        return self

    def recolor_where(self, cond_mask, c):
        self.a[cond_mask & self.mask()] = c

    def paste(self, other, x, y):
        h, w = other.h, other.w
        for yy in range(h):
            ty = y + yy
            if not (0 <= ty < self.h):
                continue
            for xx in range(w):
                tx = x + xx
                if 0 <= tx < self.w and other.a[yy, xx, 3] > 0:
                    self.a[ty, tx] = other.a[yy, xx]

    def flipped(self):
        c = Canvas(self.w, self.h)
        c.a = self.a[:, ::-1].copy()
        return c

    def image(self, scale=SCALE):
        img = Image.fromarray(self.a, "RGBA")
        return img.resize((self.w * scale, self.h * scale), Image.NEAREST)


def glyph(cv, x, y, rows, c):
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch != ".":
                cv.px(x + i, y + j, c)


# ============================================================================
# Themes
# ============================================================================

THEMES = {
    "meadow": dict(
        sky=("#5aa0f0", "#cfe8ff"),
        fill=hexc("#8a5a34"), cover="grass", cover_c=hexc("#4caf3a"),
        alt="stone", alt_c=hexc("#8d8f96"),
        ledge=hexc("#a0703c"), ledge_cover=hexc("#4caf3a"),
        liquid=hexc("#3d8fe0", 215), liquid_hi=hexc("#a8dcff"),
        spike=hexc("#c9ced3"), pipe=hexc("#3fae49"), brick=hexc("#c0642c"),
        mover=hexc("#9b6bd0"), outline=hexc("#2b1a0e"),
    ),
    "cave": dict(
        sky=("#1b1426", "#3a2c4f"),
        fill=hexc("#5b4a6b"), cover="rim", cover_c=hexc("#7d6a92"),
        alt="crystal", alt_c=hexc("#4f7fc9"),
        ledge=hexc("#8a6440"), ledge_cover=hexc("#a07a52"),
        liquid=hexc("#2a7fa8", 210), liquid_hi=hexc("#7fe0ff"),
        spike=hexc("#9fd9ff"), pipe=hexc("#8f5cc2"), brick=hexc("#7a5a8c"),
        mover=hexc("#7d6a92"), outline=hexc("#140d1c"),
    ),
    "snow": dict(
        sky=("#8fb8e0", "#eef6ff"),
        fill=hexc("#6d7f99"), cover="snow", cover_c=hexc("#f4f9ff"),
        alt="ice", alt_c=hexc("#9fe3f5"),
        ledge=hexc("#8a6440"), ledge_cover=hexc("#f4f9ff"),
        liquid=hexc("#4f9fd8", 215), liquid_hi=hexc("#e0f6ff"),
        spike=hexc("#d8f4ff"), pipe=hexc("#4f8fd0"), brick=hexc("#7d93b3"),
        mover=hexc("#9fd0f0"), outline=hexc("#1c2838"),
    ),
    "castle": dict(
        sky=("#2a1830", "#5a3048"),
        fill=hexc("#6f6a78"), cover="rim", cover_c=hexc("#938ea0"),
        alt="metal", alt_c=hexc("#4a4e5c"),
        ledge=hexc("#5a5560"), ledge_cover=hexc("#938ea0"),
        liquid=hexc("#ff6a1a"), liquid_hi=hexc("#ffd23a"),
        spike=hexc("#cfd2d8"), pipe=hexc("#8a8f99"), brick=hexc("#8a4a3a"),
        mover=hexc("#8a8f99"), outline=hexc("#140f18"),
    ),
    # World 3 - Spooky Hollow: a moonlit graveyard outside, a haunted manor inside
    "haunt": dict(
        sky=("#0e0a1f", "#3b2a5c"),
        fill=hexc("#4a3f5c"), cover="grass", cover_c=hexc("#5a7d5e"),
        alt="stone", alt_c=hexc("#6f7380"),
        ledge=hexc("#5a4636"), ledge_cover=hexc("#5a7d5e"),
        liquid=hexc("#59c94a", 220), liquid_hi=hexc("#d2ff8f"),
        spike=hexc("#b8b0c8"), pipe=hexc("#6a5a8a"), brick=hexc("#5f4e70"),
        mover=hexc("#7a6a9a"), outline=hexc("#0c0814"),
    ),
    "manor": dict(
        sky=("#1a0f1c", "#3e2234"),
        fill=hexc("#6b4632"), cover="carpet", cover_c=hexc("#8e2b3a"),
        alt="wallpaper", alt_c=hexc("#4f3a5c"),
        ledge=hexc("#7a5a40"), ledge_cover=hexc("#b08a50"),
        liquid=hexc("#8a3ac9", 215), liquid_hi=hexc("#e9b5ff"),
        spike=hexc("#d8ccb4"), pipe=hexc("#a07c3a"), brick=hexc("#7a4a3a"),
        mover=hexc("#b08a50"), outline=hexc("#120a10"),
    ),
    # World 5 - the Wild West: red rock canyons and plank boardwalks
    "west": dict(
        sky=("#f08a3a", "#ffe2a0"),
        fill=hexc("#b8643a"), cover="sand", cover_c=hexc("#e2b26a"),
        alt="planks", alt_c=hexc("#8a5a32"),
        ledge=hexc("#8a5a32"), ledge_cover=hexc("#b07a44"),
        liquid=hexc("#9a6a3a", 225), liquid_hi=hexc("#d8a868"),
        spike=hexc("#5a8a3a"), pipe=hexc("#8a5a32"), brick=hexc("#a8582e"),
        mover=hexc("#b07a44"), outline=hexc("#2a140a"),
    ),
    # World 6 - Pirate Cove: sandy beaches, ship decks and the open sea
    "pirate": dict(
        sky=("#2a9ae8", "#c8f0ff"),
        fill=hexc("#d8b46a"), cover="grass", cover_c=hexc("#5ab84a"),
        alt="planks", alt_c=hexc("#7a4e2a"),
        ledge=hexc("#7a4e2a"), ledge_cover=hexc("#a0703c"),
        liquid=hexc("#2a7ad8", 210), liquid_hi=hexc("#c8f4ff"),
        spike=hexc("#e8e0d0"), pipe=hexc("#3a8a8a"), brick=hexc("#8a6a4a"),
        mover=hexc("#a0703c"), outline=hexc("#241408"),
    ),
    # World 7 - Sunscorch Desert: dunes, sandstone ruins and oases
    "desert": dict(
        sky=("#4aa0e0", "#ffe8b0"),
        fill=hexc("#d8a85a"), cover="sand", cover_c=hexc("#f2d08a"),
        alt="sandstone", alt_c=hexc("#c8925a"),
        ledge=hexc("#b8844a"), ledge_cover=hexc("#e8c078"),
        liquid=hexc("#2ab8c0", 210), liquid_hi=hexc("#c8fff8"),
        spike=hexc("#f0e6c8"), pipe=hexc("#2a8aa8"), brick=hexc("#c88a4a"),
        mover=hexc("#e8c078"), outline=hexc("#2e1a08"),
    ),
    # World 8 - Planet Zorb: alien rock, glowing goo and metal
    "alien": dict(
        sky=("#0a0626", "#3a1a5a"),
        fill=hexc("#4a3a6a"), cover="slime", cover_c=hexc("#7aff5a"),
        alt="metal", alt_c=hexc("#5a6a8a"),
        ledge=hexc("#5a6a8a"), ledge_cover=hexc("#8affc8"),
        liquid=hexc("#7aff3a", 215), liquid_hi=hexc("#e8ffb0"),
        spike=hexc("#c8f0ff"), pipe=hexc("#8a4ad8"), brick=hexc("#5a4a8a"),
        mover=hexc("#8affc8"), outline=hexc("#0a0618"),
    ),
}
# what the inside of plain ground looks like, per theme
GROUND_KIND = {"meadow": "dirt", "cave": "dirt", "snow": "snowdirt", "castle": "castle", "haunt": "dirt", "manor": "planks",
               "west": "redrock", "pirate": "sand", "desert": "sand", "alien": "alienrock"}


def speckle(cv, rng, base, density_dark=0.08, density_light=0.05, x0=0, y0=0, w=None, h=None):
    w = cv.w if w is None else w
    h = cv.h if h is None else h
    cv.rect(x0, y0, w, h, base)
    dark, light = shade(base, 0.8), shade(base, 1.18)
    r = rng.random((h, w))
    for y in range(h):
        for x in range(w):
            if r[y, x] < density_dark:
                cv.px(x0 + x, y0 + y, dark)
            elif r[y, x] > 1 - density_light:
                cv.px(x0 + x, y0 + y, light)


def bricks(cv, base, mortar, rows=4, x0=0, y0=0, w=None, h=None, offset=0):
    w = cv.w if w is None else w
    h = cv.h if h is None else h
    cv.rect(x0, y0, w, h, base)
    bh = h // rows
    for r in range(rows):
        y = y0 + r * bh
        cv.rect(x0, y + bh - 1, w, 1, mortar)
        cv.rect(x0, y, w, 1, shade(base, 1.15))
        shift = (w // 4) if (r + offset) % 2 else 0
        for x in range(x0 + shift, x0 + w + 16, w // 2):
            if x0 <= x < x0 + w:
                cv.rect(x, y, 1, bh, mortar)


def fill_texture(cv, rng, kind, c, th):
    """Interior of a terrain tile."""
    if kind in ("dirt",):
        speckle(cv, rng, c, 0.10, 0.06)
        for _ in range(3):
            px_, py_ = rng.integers(2, 29), rng.integers(8, 29)
            cv.rect(px_, py_, 2, 2, shade(c, 1.25))
            cv.px(px_ + 1, py_ + 1, shade(c, 0.7))
    elif kind == "stone":
        speckle(cv, rng, c, 0.06, 0.04)
        for cx, cy, r in ((8, 9, 6), (23, 8, 5), (15, 22, 7), (28, 24, 4), (3, 25, 4)):
            cv.ellipse(cx, cy, r, r * 0.8, shade(c, 1.12))
            cv.ellipse(cx + 1, cy + 1, r * 0.6, r * 0.45, shade(c, 1.22))
        cv.recolor_where(rng.random((T, T)) < 0.05, shade(c, 0.8))
    elif kind == "crystal":
        speckle(cv, rng, shade(c, 0.6), 0.05, 0.02)
        for cx, cy in ((7, 10), (21, 6), (14, 21), (26, 23)):
            cv.poly([(cx - 3, cy + 5), (cx, cy - 5), (cx + 3, cy + 5)], c)
            cv.line(cx, cy - 4, cx, cy + 4, shade(c, 1.5))
    elif kind == "ice":
        cv.rect(0, 0, T, T, c)
        for i in range(-T, T, 11):
            cv.line(i, T, i + T, 0, shade(c, 1.25))
            cv.line(i + 1, T, i + T + 1, 0, shade(c, 1.25))
        cv.recolor_where(rng.random((T, T)) < 0.04, shade(c, 0.9))
    elif kind == "castle":
        bricks(cv, c, shade(c, 0.65), rows=4)
        cv.recolor_where(rng.random((T, T)) < 0.05, shade(c, 0.88))
    elif kind == "metal":
        cv.rect(0, 0, T, T, c)
        cv.rect(0, 0, T, 1, shade(c, 1.3))
        cv.rect(0, T // 2, T, 1, shade(c, 0.7))
        cv.rect(0, T // 2 + 1, T, 1, shade(c, 1.2))
        for x, y in ((3, 3), (T - 4, 3), (3, T // 2 + 3), (T - 4, T // 2 + 3)):
            cv.px(x, y, shade(c, 1.5))
            cv.px(x + 1, y + 1, shade(c, 0.6))
    elif kind == "snowdirt":
        speckle(cv, rng, c, 0.08, 0.08)
    elif kind == "planks":
        # floorboards: horizontal boards with grain and the odd nail
        cv.rect(0, 0, T, T, c)
        for i, y in enumerate(range(0, T, 8)):
            board = shade(c, (1.0, 1.08, 0.94, 1.04)[i % 4])
            cv.rect(0, y, T, 7, board)
            cv.rect(0, y + 7, T, 1, shade(c, 0.55))
            seam = (i * 13 + 7) % T
            cv.rect(seam, y, 1, 7, shade(c, 0.6))
            for _ in range(2):
                gx, gy = int(rng.integers(0, T - 6)), y + int(rng.integers(1, 6))
                cv.rect(gx, gy, int(rng.integers(3, 7)), 1, shade(board, 0.85))
            cv.px((seam + 3) % T, y + 3, shade(c, 1.5))
    elif kind == "redrock":
        # canyon rock: horizontal strata with a few pebbles
        cv.rect(0, 0, T, T, c)
        for i, y in enumerate(range(0, T, 6)):
            cv.rect(0, y, T, 6, shade(c, (1.0, 1.1, 0.92, 1.05, 0.96, 1.08)[i % 6]))
        speckle(cv, rng, c, 0.04, 0.03)
    elif kind == "sand":
        speckle(cv, rng, c, 0.07, 0.09)
        for _ in range(3):
            y = int(rng.integers(8, 28))
            x0 = int(rng.integers(0, 16))
            cv.line(x0, y, x0 + 10, y - 1, shade(c, 1.12))
    elif kind == "sandstone":
        bricks(cv, c, shade(c, 0.72), rows=3)
        cv.recolor_where(rng.random((T, T)) < 0.06, shade(c, 1.1))
    elif kind == "alienrock":
        speckle(cv, rng, c, 0.06, 0.04)
        for cx, cy, r in ((8, 10, 4), (22, 20, 5), (14, 25, 3), (26, 7, 3)):
            cv.ellipse(cx, cy, r, r * 0.7, shade(c, 0.75))
            cv.ellipse(cx - 1, cy - 1, r * 0.6, r * 0.4, shade(c, 1.3))
        for _ in range(4):
            cv.px(int(rng.integers(2, 30)), int(rng.integers(6, 30)), hexc("#8affc8"))
    elif kind == "wallpaper":
        # faded haunted-manor wallpaper: stripes and little diamonds
        cv.rect(0, 0, T, T, c)
        for x in range(0, T, 8):
            cv.rect(x, 0, 2, T, shade(c, 1.15))
        for y in range(4, T, 10):
            for x in range(4, T, 8):
                cv.poly([(x, y - 2), (x + 2, y), (x, y + 2), (x - 2, y)], shade(c, 1.4))
        cv.recolor_where(rng.random((T, T)) < 0.04, shade(c, 0.8))


def apply_cover(cv, rng, cover, c, left_open, right_open):
    if cover == "grass":
        depth = [5 + int(rng.integers(0, 3)) for _ in range(T)]
        for x in range(T):
            for y in range(depth[x]):
                cv.px(x, y, c)
            cv.px(x, depth[x], shade(c, 0.6))
            if rng.random() < 0.25:
                cv.px(x, depth[x] + 1, shade(c, 0.6))
        cv.rect(0, 1, T, 1, shade(c, 1.25))
        for x in range(0, T, 3):
            cv.px(x + int(rng.integers(0, 2)), 2, shade(c, 1.35))
        cv.rect(0, 0, T, 1, shade(c, 0.55))
    elif cover == "snow":
        depth = [6 + int(round(1.5 * math.sin(x / 3.0))) for x in range(T)]
        for x in range(T):
            for y in range(depth[x]):
                cv.px(x, y, c)
            cv.px(x, depth[x], hexc("#b8d3ec"))
        cv.rect(0, 0, T, 1, hexc("#b8d3ec"))
        cv.rect(0, 1, T, 1, hexc("#ffffff"))
    elif cover == "rim":
        cv.rect(0, 0, T, 4, c)
        cv.rect(0, 0, T, 1, shade(c, 1.3))
        cv.rect(0, 4, T, 1, shade(c, 0.6))
    elif cover == "sand":
        depth = [4 + int(round(1.2 * math.sin(x / 4.0 + 1.0))) for x in range(T)]
        for x in range(T):
            for y in range(depth[x]):
                cv.px(x, y, c)
            cv.px(x, depth[x], shade(c, 0.78))
        cv.rect(0, 0, T, 1, shade(c, 1.2))
        for x in range(1, T, 5):
            cv.px(x, 2, shade(c, 0.85))
    elif cover == "slime":
        depth = [3 + int(rng.integers(0, 2)) for _ in range(T)]
        for x in range(T):
            for y in range(depth[x]):
                cv.px(x, y, c)
            if x % 7 == 3:  # a drip
                for y in range(depth[x], depth[x] + 3):
                    cv.px(x, y, c)
        cv.rect(0, 0, T, 1, shade(c, 1.35))
    elif cover == "carpet":
        # red runner with a gold trim
        cv.rect(0, 0, T, 6, c)
        cv.rect(0, 0, T, 1, shade(c, 1.35))
        cv.rect(0, 4, T, 1, hexc("#d9a94a"))
        for x in range(1, T, 6):
            cv.px(x, 2, hexc("#d9a94a"))
        cv.rect(0, 6, T, 1, shade(c, 0.5))
    if left_open:
        cv.px(0, 0, CLEAR)
        cv.px(1, 0, CLEAR)
        cv.px(0, 1, CLEAR)
    if right_open:
        cv.px(T - 1, 0, CLEAR)
        cv.px(T - 2, 0, CLEAR)
        cv.px(T - 1, 1, CLEAR)


def terrain_tile(theme, alt, mask, seed):
    """mask bits: 1 = solid above, 2 = right, 4 = below, 8 = left."""
    th = THEMES[theme]
    rng = np.random.default_rng(seed)
    cv = Canvas(T, T)
    if alt:
        kind, c = th["alt"], th["alt_c"]
    else:
        kind = GROUND_KIND[theme]
        c = th["fill"]
    fill_texture(cv, rng, kind, c, th)
    up, right, down, left = (mask & 1) == 0, (mask & 2) == 0, (mask & 4) == 0, (mask & 8) == 0
    edge = th["outline"]
    dark = shade(c, 0.7)
    if left:
        cv.rect(0, 0, 2, T, dark)
        cv.rect(0, 0, 1, T, edge)
    if right:
        cv.rect(T - 2, 0, 2, T, dark)
        cv.rect(T - 1, 0, 1, T, edge)
    if down:
        cv.rect(0, T - 2, T, 2, dark)
        cv.rect(0, T - 1, T, 1, edge)
        if down and left:
            cv.px(0, T - 1, CLEAR)
        if down and right:
            cv.px(T - 1, T - 1, CLEAR)
    if up:
        cover = th["cover"] if not alt else ("snow" if theme == "snow" and kind != "ice" else "none")
        if alt and kind == "ice":
            cv.rect(0, 0, T, 1, shade(c, 1.5))
            cv.rect(0, 1, T, 1, shade(c, 1.3))
        elif alt:
            cv.rect(0, 0, T, 1, edge)
            cv.rect(0, 1, T, 1, shade(c, 1.25))
        else:
            apply_cover(cv, rng, cover, th["cover_c"], left, right)
            if cover in ("rim",):
                cv.rect(0, 0, T, 1, edge)
    return cv


def slope_tile(theme, rising_right):
    th = THEMES[theme]
    rng = np.random.default_rng(99)
    kind = GROUND_KIND[theme]
    cv = Canvas(T, T)
    fill_texture(cv, rng, kind, th["fill"], th)
    cover_c = th["cover_c"]
    for y in range(T):
        for x in range(T):
            sx = x if rising_right else T - 1 - x
            surf = T - 1 - sx  # surface y at this column
            if y < surf:
                cv.px(x, y, CLEAR)
            elif y < surf + 6:
                cv.px(x, y, cover_c if y > surf else th["outline"])
            elif y == surf + 6:
                cv.px(x, y, shade(cover_c, 0.6))
    return cv


def ledge_tile(theme, part):
    """One-way platform piece, drawn in the top 9 native px. part: L, M, R, S."""
    th = THEMES[theme]
    cv = Canvas(T, T)
    c = th["ledge"]
    cv.rect(0, 2, T, 7, c)
    for x in range(0, T, 8):
        cv.rect(x, 3, 1, 5, shade(c, 0.75))
    cv.rect(0, 8, T, 1, shade(c, 0.6))
    cv.rect(0, 0, T, 3, th["ledge_cover"])
    cv.rect(0, 0, T, 1, shade(th["ledge_cover"], 1.25))
    cv.rect(0, 3, T, 1, shade(th["ledge_cover"], 0.7))
    if part in ("L", "S"):
        cv.rect(0, 0, 1, 9, CLEAR)
        cv.px(1, 0, CLEAR)
        cv.px(1, 8, CLEAR)
    if part in ("R", "S"):
        cv.rect(T - 1, 0, 1, 9, CLEAR)
        cv.px(T - 2, 0, CLEAR)
        cv.px(T - 2, 8, CLEAR)
    cv.outline(th["outline"])
    return cv


def spike_tile(theme):
    th = THEMES[theme]
    cv = Canvas(T, T)
    c = th["spike"]
    cv.rect(0, T - 6, T, 6, shade(c, 0.55))
    cv.rect(0, T - 6, T, 1, shade(c, 0.8))
    for i in range(4):
        x = i * 8
        cv.poly([(x + 0.5, T - 6), (x + 4, 10), (x + 7.5, T - 6)], c)
        cv.line(x + 4, 11, x + 2, T - 7, shade(c, 1.3))
        cv.line(x + 5, 12, x + 7, T - 7, shade(c, 0.7))
    cv.outline(th["outline"])
    return cv


def liquid_tile(theme, surface, phase):
    th = THEMES[theme]
    cv = Canvas(T, T)
    c, hi = th["liquid"], th["liquid_hi"]
    top = 0
    if surface:
        for x in range(T):
            h = 5 + int(round(2 * math.sin((x / T) * 2 * math.pi * 2 + phase)))
            cv.rect(x, h, 1, T - h, c)
            cv.px(x, h, hi)
            cv.px(x, h + 1, shade(hi, 0.9) if theme == "castle" else hi)
        top = 8
    else:
        cv.rect(0, 0, T, T, c)
    rng = np.random.default_rng(int(phase * 10) + (1 if surface else 2))
    for _ in range(4):
        x, y = rng.integers(0, T - 4), rng.integers(top + 2, T - 2)
        cv.rect(x, y, 3, 1, shade(c, 1.2))
    return cv


WATER = (54, 132, 226, 150)       # swimmable water ("w"): the same see-through blue in every theme
WATER_HI = (214, 242, 255, 225)
WATER_BAND = (120, 190, 250, 170)


def water_tile(surface, phase):
    """Drawn over the players (Level.water layer), so it's see-through."""
    cv = Canvas(T, T)
    top = 0
    if surface:
        for x in range(T):
            h = 4 + int(round(1.5 * math.sin((x / T) * 2 * math.pi + phase)))
            cv.rect(x, h, 1, T - h, WATER)
            cv.px(x, h, WATER_HI)
            cv.rect(x, h + 1, 1, 2, WATER_BAND)
        top = 7
    else:
        cv.rect(0, 0, T, T, WATER)
    rng = np.random.default_rng(int(phase * 10) + (5 if surface else 6))
    for _ in range(3):  # glints
        x, y = rng.integers(0, T - 4), rng.integers(top + 2, T - 2)
        cv.rect(x, y, 3, 1, WATER_BAND)
    return cv


def pipe_tile(theme, part):
    th = THEMES[theme]
    cv = Canvas(T, T)
    c = th["pipe"]
    left = part.endswith("L")
    top = part.startswith("T")
    x0 = 3 if left else 0
    x1 = T if left else T - 3
    cv.rect(x0, 0, x1 - x0, T, c)
    if left:
        cv.rect(x0 + 4, 0, 4, T, shade(c, 1.35))
        cv.rect(x0 + 10, 0, 2, T, shade(c, 1.15))
        cv.rect(x0, 0, 1, T, th["outline"])
    else:
        cv.rect(x1 - 7, 0, 5, T, shade(c, 0.7))
        cv.rect(x1 - 1, 0, 1, T, th["outline"])
    if top:
        cv.rect(0, 0, T, 12, c)
        if left:
            cv.rect(3, 1, 4, 10, shade(c, 1.35))
            cv.rect(0, 0, 1, 12, th["outline"])
        else:
            cv.rect(T - 7, 1, 5, 10, shade(c, 0.7))
            cv.rect(T - 1, 0, 1, 12, th["outline"])
        cv.rect(0, 0, T, 1, th["outline"])
        cv.rect(0, 11, T, 1, th["outline"])
    return cv


QMARK = [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."]


def block_tile(theme, kind, frame=0):
    th = THEMES[theme]
    cv = Canvas(T, T)
    o = th["outline"]
    if kind == "brick":
        bricks(cv, th["brick"], shade(th["brick"], 0.55), rows=4)
    elif kind == "question":
        g = hexc("#f2b632")
        cv.rect(0, 0, T, T, g)
        cv.rect(1, 1, T - 2, 1, shade(g, 1.35))
        cv.rect(1, T - 3, T - 2, 2, shade(g, 0.7))
        for x, y in ((3, 3), (T - 5, 3), (3, T - 6), (T - 5, T - 6)):
            cv.rect(x, y, 2, 2, shade(g, 0.6))
        big = Canvas(5, 7)
        glyph(big, 0, 0, QMARK, hexc("#ffffff") if frame == 0 else hexc("#fff3c4"))
        for j in range(7):
            for i in range(5):
                if big.a[j, i, 3]:
                    cv.rect(11 + i * 2, 8 + j * 2, 2, 2, tuple(big.a[j, i]))
                    cv.rect(12 + i * 2, 9 + j * 2, 2, 2, shade(g, 0.55)) if not big.get(i + 1, j + 1)[3] else None
        if frame == 1:
            cv.line(5, T - 6, T - 6, 5, shade(g, 1.2))
    elif kind == "used":
        b = hexc("#9a6a3c")
        cv.rect(0, 0, T, T, b)
        cv.rect(1, 1, T - 2, 1, shade(b, 1.25))
        for x, y in ((3, 3), (T - 5, 3), (3, T - 6), (T - 5, T - 6)):
            cv.rect(x, y, 2, 2, shade(b, 0.6))
    cv.rect(0, 0, T, 1, o)
    cv.rect(0, T - 1, T, 1, o)
    cv.rect(0, 0, 1, T, o)
    cv.rect(T - 1, 0, 1, T, o)
    return cv


def half_tile(theme, part, cover):
    """Half block: solid in the top half of the cell, open below, so only a crouching
    player fits under it (crawl spaces). part: L, M, R, S. cover=False when terrain
    sits right on top of it (no grass on its top)."""
    th = THEMES[theme]
    left_open = part in ("L", "S")
    right_open = part in ("R", "S")
    mask = 4 | (0 if right_open else 2) | (0 if left_open else 8) | (0 if cover else 1)
    base = terrain_tile(theme, False, mask, 601 + "LMRS".index(part))
    cv = Canvas(T, T)
    hh = T // 2
    cv.a[:hh] = base.a[:hh]
    cv.rect(0, hh - 3, T, 2, shade(th["fill"], 0.6))
    cv.rect(0, hh - 1, T, 1, th["outline"])
    for x in range(3, T - 2, 7):
        cv.px(x, hh - 3, shade(th["fill"], 1.25))
    if left_open:
        cv.px(0, hh - 1, CLEAR)
    if right_open:
        cv.px(T - 1, hh - 1, CLEAR)
    return cv


def platform_piece(color, part, cracked=False, outline=hexc("#1a1a1a")):
    """Moving / falling platform piece: top 12 native px of a tile."""
    cv = Canvas(T, T)
    cv.rect(0, 0, T, 12, color)
    cv.rect(0, 1, T, 2, shade(color, 1.3))
    cv.rect(0, 10, T, 2, shade(color, 0.65))
    for x in range(4, T, 10):
        cv.px(x, 6, shade(color, 0.5))
        cv.px(x + 1, 6, shade(color, 1.4))
    if cracked:
        cv.line(10, 3, 14, 9, shade(color, 0.45))
        cv.line(22, 2, 19, 8, shade(color, 0.45))
    if part in ("L", "S"):
        cv.rect(0, 0, 1, 12, CLEAR)
    if part in ("R", "S"):
        cv.rect(T - 1, 0, 1, 12, CLEAR)
    cv.rect(0, 0, T, 1, outline)
    cv.rect(0, 11, T, 1, outline)
    if part in ("L", "S"):
        cv.rect(1, 0, 1, 12, outline)
    if part in ("R", "S"):
        cv.rect(T - 2, 0, 1, 12, outline)
    return cv


def gate_tile():
    cv = Canvas(T, T)
    frame = hexc("#5a5f6b")
    bar = hexc("#9aa1ad")
    cv.rect(2, 0, T - 4, T, hexc("#2a2d34", 200))
    for x in range(5, T - 4, 6):
        cv.rect(x, 0, 3, T, bar)
        cv.rect(x, 0, 1, T, shade(bar, 1.3))
    cv.rect(2, 4, T - 4, 3, frame)
    cv.rect(2, T - 7, T - 4, 3, frame)
    cv.rect(0, 0, 3, T, frame)
    cv.rect(T - 3, 0, 3, T, frame)
    return cv


def bevel_block(c, o, inset=1):
    """A rounded, bevelled block filling the tile, outlined with `o`."""
    cv = Canvas(T, T)
    cv.rect(inset, inset + 1, T - inset * 2, T - inset * 2 - 2, c)
    cv.rect(inset + 1, inset, T - inset * 2 - 2, T - inset * 2, c)
    cv.rect(inset + 1, inset + 1, T - inset * 2 - 2, 2, shade(c, 1.35))
    cv.rect(inset + 1, inset + 1, 2, T - inset * 2 - 3, shade(c, 1.18))
    cv.rect(inset + 1, T - inset - 3, T - inset * 2 - 2, 2, shade(c, 0.72))
    cv.rect(T - inset - 3, inset + 2, 2, T - inset * 2 - 4, shade(c, 0.82))
    cv.outline(o)
    return cv


def ice_block_tile(theme):
    """'I': an ice block, slippery in every theme."""
    c = hexc("#8fd8f2")
    cv = bevel_block(c, hexc("#2c5d7a"))
    for x0, y0, n in ((7, 7, 8), (19, 19, 5)):
        cv.line(x0, y0, x0 + n, y0 + n, hexc("#ffffff"))
        cv.line(x0 + 1, y0, x0 + n + 1, y0 + n, hexc("#e6fbff"))
    for x, y in ((23, 7), (9, 22), (26, 14), (14, 26)):
        cv.px(x, y, shade(c, 1.45))
    return cv


def bounce_tile(theme):
    """'N': a jelly block that throws whoever lands on it high into the air."""
    c = hexc("#ff6fae")
    cv = bevel_block(c, hexc("#6b1a40"))
    for k, y in enumerate((8, 16)):
        col = hexc("#ffffff") if k == 0 else hexc("#ffd0e6")
        for dy in (0, 1):
            cv.line(9, y + 6 + dy, 16, y + dy, col)
            cv.line(16, y + dy, 23, y + 6 + dy, col)
    return cv


def crumble_tile(theme, stage):
    """'X': a crumbly rock that gives way soon after someone stands on it."""
    c = hexc("#c79a5b")
    cv = bevel_block(c, hexc("#4a3015"))
    crack = shade(c, 0.5)
    cv.line(6, 4, 11, 12, crack)
    cv.line(11, 12, 9, 19, crack)
    cv.line(22, 3, 19, 10, crack)
    cv.line(19, 10, 24, 16, crack)
    if stage == 1:
        cv.line(9, 19, 14, 27, crack)
        cv.line(24, 16, 21, 26, crack)
        cv.line(11, 12, 19, 10, crack)
        cv.line(3, 22, 9, 19, crack)
        for x, y in ((2, 2), (T - 4, 3), (3, T - 4), (T - 5, T - 5)):
            cv.rect(x, y, 3, 3, CLEAR)
    return cv


def ladder_tile(theme):
    """'|': a ladder you climb with up / down."""
    th = THEMES[theme]
    wood = th["ledge"]
    cv = Canvas(T, T)
    for x in (5, 24):
        cv.rect(x, 0, 3, T, wood)
        cv.rect(x, 0, 1, T, shade(wood, 1.3))
    for y in (3, 11, 19, 27):
        cv.rect(8, y, 16, 3, shade(wood, 0.92))
        cv.rect(8, y, 16, 1, shade(wood, 1.25))
    cv.outline(th["outline"])
    return cv


def conveyor_tile(theme, right, frame):
    """'<' / '>': a conveyor belt carrying whoever stands on it left / right."""
    th = THEMES[theme]
    o = th["outline"]
    cv = Canvas(T, T)
    belt = hexc("#3b3f4a")
    body = hexc("#7a808c")
    cv.rect(0, 1, T, T - 2, body)
    cv.rect(0, 1, T, 7, belt)
    cv.rect(0, T - 7, T, 6, belt)
    step = frame * 2 * (1 if right else -1)
    for x in range(-8, T + 8, 6):
        cv.rect(x + step, 3, 2, 3, shade(belt, 1.7))
        cv.rect(x - step, T - 5, 2, 2, shade(belt, 1.5))
    for cx in (6, 16, 26):
        cv.circle(cx, 16, 5, hexc("#b8bdc8"))
        cv.circle(cx, 16, 2, belt)
    arrow = hexc("#ffcf3a")
    for k in (0, 1):
        x = 8 + k * 12
        if right:
            cv.poly([(x + 2, 11), (x + 6, 16), (x + 2, 21)], arrow)
        else:
            cv.poly([(x + 6, 11), (x + 2, 16), (x + 6, 21)], arrow)
    cv.rect(0, 0, T, 1, o)
    cv.rect(0, T - 1, T, 1, o)
    return cv


def decor(theme, i):
    """Small scenery sprites standing on ground (bottom-aligned), or hanging (i >= 6)."""
    th = THEMES[theme]
    cv = Canvas(T, T)
    o = th["outline"]
    rng = np.random.default_rng(1000 + i)
    if theme == "meadow":
        if i == 0:  # flower
            cv.line(16, 31, 16, 20, hexc("#2f7d25"))
            cv.px(15, 25, hexc("#4caf3a"))
            cv.px(17, 23, hexc("#4caf3a"))
            for dx, dy in ((0, -3), (3, 0), (0, 3), (-3, 0)):
                cv.circle(16 + dx, 18 + dy, 2.2, hexc("#ff7ab8"))
            cv.circle(16, 18, 1.5, hexc("#ffe14d"))
        elif i == 1:  # grass tuft
            for x, h in ((9, 8), (12, 12), (15, 9), (18, 13), (21, 10), (24, 7)):
                cv.line(x, 31, x + rng.integers(-1, 2), 31 - h, hexc("#4caf3a"))
                cv.px(x, 31 - h // 2, hexc("#7ad15a"))
        elif i == 2:  # bush
            cv.circle(10, 25, 7, hexc("#3d9a33"))
            cv.circle(20, 23, 9, hexc("#3d9a33"))
            cv.circle(26, 27, 5, hexc("#3d9a33"))
            cv.circle(18, 20, 4, hexc("#5cc04a"))
            cv.rect(0, 31, T, 1, CLEAR)
        elif i == 3:  # rock
            cv.ellipse(16, 27, 9, 6, hexc("#9a9ca3"))
            cv.ellipse(14, 25, 4, 2, hexc("#c3c5cb"))
        elif i == 4:  # mushroom (deeper at the rim, lighter on top, gills, a skirt, white spots: MapBuilder.mushroom)
            cv.ellipse(16, 21, 8, 5, hexc("#a8282a"))
            cv.rect(7, 22, 19, 6, CLEAR)
            cv.ellipse(16, 21, 7, 4, hexc("#e2453c"))
            cv.rect(7, 22, 19, 6, CLEAR)
            cv.ellipse(14, 18, 3, 1.5, hexc("#f2756a"))
            cv.rect(10, 22, 13, 1, hexc("#c8b496"))
            cv.rect(14, 23, 5, 9, hexc("#f2e6d0"))
            cv.rect(17, 23, 2, 9, hexc("#d8c8aa"))
            cv.rect(13, 26, 7, 1, hexc("#fffaf0"))
            for x, y, r in ((12, 19, 1.5), (17, 17.5, 1.3), (21, 19.5, 1.2), (15.5, 20.2, 0.8), (9.5, 20.5, 0.7)):
                cv.circle(x, y, r, hexc("#ffffff"))
        elif i == 5:  # sign-less stump
            cv.rect(10, 22, 12, 10, hexc("#8a5a34"))
            cv.ellipse(16, 22, 6, 2, hexc("#c49a6c"))
            cv.ellipse(16, 22, 3, 1, hexc("#8a5a34"))
        elif i == 6:  # hanging roots
            for x in (6, 13, 20, 26):
                ln = int(rng.integers(6, 16))
                cv.line(x, 0, x + rng.integers(-2, 3), ln, hexc("#6e4526"))
        elif i == 7:  # hanging vine
            for y in range(0, 22):
                cv.px(16 + int(2 * math.sin(y / 3)), y, hexc("#2f7d25"))
                if y % 5 == 2:
                    cv.px(17 + int(2 * math.sin(y / 3)), y, hexc("#5cc04a"))
    elif theme == "cave":
        if i == 0:  # crystal cluster
            for cx, h, col in ((11, 12, "#7fd0ff"), (17, 17, "#a3e4ff"), (22, 10, "#5fb0ef")):
                cv.poly([(cx - 3, 32), (cx, 32 - h), (cx + 3, 32)], hexc(col))
                cv.line(cx, 33 - h, cx, 31, hexc("#e0f8ff"))
        elif i == 1:  # glow mushrooms
            for cx, h in ((10, 6), (17, 10), (23, 5)):
                cv.rect(cx, 32 - h, 2, h, hexc("#d8d0e8"))
                cv.ellipse(cx + 1, 32 - h, 4, 2.5, hexc("#6ff2c0"))
        elif i == 2:  # stalagmite
            cv.poly([(9, 32), (16, 12), (23, 32)], hexc("#6e5c80"))
            cv.line(15, 14, 13, 31, hexc("#8f7ca3"))
        elif i == 3:  # pebbles
            cv.ellipse(10, 29, 4, 3, hexc("#6e5c80"))
            cv.ellipse(20, 30, 5, 2.5, hexc("#7d6a92"))
        elif i == 4:  # bones (cartoon)
            cv.rect(9, 28, 14, 2, hexc("#e8e0d0"))
            cv.circle(9, 28, 2, hexc("#e8e0d0"))
            cv.circle(23, 28, 2, hexc("#e8e0d0"))
        elif i == 5:  # lantern on post
            cv.rect(15, 14, 2, 18, hexc("#5a4030"))
            cv.rect(12, 10, 8, 7, hexc("#ffcf5a"))
            cv.rect(12, 9, 8, 1, hexc("#3a2a20"))
        elif i == 6:  # stalactite
            cv.poly([(10, 0), (16, 22), (22, 0)], hexc("#6e5c80"))
            cv.line(15, 1, 15, 18, hexc("#8f7ca3"))
        elif i == 7:  # dripping crystals
            cv.poly([(12, 0), (14, 12), (16, 0)], hexc("#7fd0ff"))
            cv.poly([(18, 0), (20, 8), (22, 0)], hexc("#a3e4ff"))
    elif theme == "snow":
        if i == 0:  # snowy pine (small)
            cv.rect(15, 26, 3, 6, hexc("#6e4526"))
            for k, (w, y) in enumerate(((11, 26), (9, 20), (6, 14))):
                cv.poly([(16 - w, y), (16.5, y - 9), (17 + w, y)], hexc("#2f6b4f"))
                cv.line(16 - w + 2, y - 1, 16, y - 7, hexc("#f4f9ff"))
        elif i == 1:  # snow mound
            cv.ellipse(16, 30, 12, 6, hexc("#f4f9ff"))
            cv.ellipse(18, 31, 8, 3, hexc("#d6e6f5"))
        elif i == 2:  # ice crystal
            cv.poly([(12, 32), (16, 14), (20, 32)], hexc("#9fe3f5"))
            cv.line(16, 16, 16, 31, hexc("#e8fbff"))
        elif i == 3:  # rock with snow
            cv.ellipse(16, 27, 9, 6, hexc("#7d8796"))
            cv.ellipse(15, 23, 8, 3, hexc("#f4f9ff"))
        elif i == 4:  # tiny snowman
            cv.circle(16, 26, 6, hexc("#f4f9ff"))
            cv.circle(16, 17, 4, hexc("#f4f9ff"))
            cv.px(15, 16, hexc("#1c2838"))
            cv.px(18, 16, hexc("#1c2838"))
            cv.rect(17, 18, 3, 1, hexc("#ff8a3a"))
        elif i == 5:  # fence post
            cv.rect(14, 16, 4, 16, hexc("#8a6440"))
            cv.rect(13, 15, 6, 2, hexc("#f4f9ff"))
        elif i == 6:  # icicles
            for x, ln in ((7, 12), (13, 18), (19, 9), (25, 14)):
                cv.poly([(x - 2, 0), (x, ln), (x + 2, 0)], hexc("#d8f4ff"))
        elif i == 7:  # snow overhang
            cv.ellipse(16, 1, 15, 5, hexc("#f4f9ff"))
            cv.rect(0, 0, T, 1, hexc("#f4f9ff"))
    elif theme == "castle":
        if i == 0:  # torch
            cv.rect(15, 18, 3, 14, hexc("#5a4030"))
            cv.ellipse(16, 14, 4, 6, hexc("#ff8a1a"))
            cv.ellipse(16, 15, 2, 3, hexc("#ffe14d"))
        elif i == 1:  # barrel
            cv.rect(9, 16, 14, 16, hexc("#8a5a34"))
            cv.rect(9, 19, 14, 2, hexc("#4a4e5c"))
            cv.rect(9, 27, 14, 2, hexc("#4a4e5c"))
        elif i == 2:  # crate
            cv.rect(8, 16, 16, 16, hexc("#a07a52"))
            cv.line(8, 16, 23, 31, hexc("#6e5038"))
            cv.line(23, 16, 8, 31, hexc("#6e5038"))
        elif i == 3:  # candles
            for x, h in ((11, 7), (16, 10), (21, 6)):
                cv.rect(x, 32 - h, 3, h, hexc("#f2e6d0"))
                cv.px(x + 1, 31 - h, hexc("#ffcf5a"))
        elif i == 4:  # skull pile (cartoon)
            cv.circle(16, 27, 5, hexc("#e8e0d0"))
            cv.px(14, 26, hexc("#140f18"))
            cv.px(18, 26, hexc("#140f18"))
        elif i == 5:  # banner pole
            cv.rect(15, 8, 2, 24, hexc("#5a5560"))
            cv.poly([(17, 9), (27, 12), (17, 16)], hexc("#c0392b"))
        elif i == 6:  # hanging chain
            for y in range(0, 22, 3):
                cv.rect(15, y, 3, 2, hexc("#8a8f99"))
        elif i == 7:  # hanging banner
            cv.rect(9, 0, 14, 20, hexc("#8e2b3a"))
            cv.poly([(9, 20), (16, 26), (23, 20)], hexc("#8e2b3a"))
            cv.rect(14, 6, 4, 6, hexc("#f2b632"))
    elif theme == "haunt":
        if i == 0:  # tombstone
            cv.rect(10, 16, 12, 16, hexc("#8a8e9a"))
            cv.ellipse(16, 16, 6, 5, hexc("#8a8e9a"))
            cv.rect(14, 18, 4, 1, hexc("#5a5e6a"))
            cv.rect(15, 16, 2, 6, hexc("#5a5e6a"))
            cv.rect(10, 30, 12, 2, hexc("#5a7d5e"))
        elif i == 1:  # jack-o'-lantern
            cv.ellipse(16, 26, 9, 6, hexc("#e8781e"))
            cv.ellipse(12, 26, 3, 5, hexc("#f59a3a"))
            cv.rect(15, 18, 3, 3, hexc("#4a6a2a"))
            cv.poly([(11, 24), (14, 24), (12, 21)], hexc("#ffe14d"))
            cv.poly([(18, 24), (21, 24), (20, 21)], hexc("#ffe14d"))
            cv.rect(12, 28, 9, 2, hexc("#ffe14d"))
        elif i == 2:  # dead tree
            cv.rect(15, 12, 3, 20, hexc("#3a2c34"))
            cv.line(16, 18, 8, 10, hexc("#3a2c34"))
            cv.line(17, 15, 25, 8, hexc("#3a2c34"))
            cv.line(9, 11, 6, 12, hexc("#3a2c34"))
            cv.line(24, 9, 27, 10, hexc("#3a2c34"))
        elif i == 3:  # grave cross
            cv.rect(15, 14, 3, 18, hexc("#6f6a78"))
            cv.rect(10, 18, 13, 3, hexc("#6f6a78"))
        elif i == 4:  # crooked fence
            for x, lean in ((8, -1), (16, 0), (24, 1)):
                cv.line(x, 31, x + lean, 18, hexc("#4a3a40"))
                cv.poly([(x + lean - 1, 18), (x + lean, 15), (x + lean + 1, 18)], hexc("#4a3a40"))
            cv.rect(6, 22, 21, 1, hexc("#4a3a40"))
        elif i == 5:  # ghostly mushrooms
            for cx, h in ((10, 5), (16, 9), (22, 6)):
                cv.rect(cx, 32 - h, 2, h, hexc("#d8d0e8"))
                cv.ellipse(cx + 1, 32 - h, 4, 2.5, hexc("#b48cff"))
        elif i == 6:  # cobweb
            for a in range(0, 5):
                ang = a * math.pi / 8
                cv.line(0, 0, int(22 * math.cos(ang)), int(22 * math.sin(ang)), hexc("#cfd2e0", 200))
            for r in (7, 13, 19):
                for a in range(5):
                    p0 = (int(r * math.cos(a * math.pi / 8)), int(r * math.sin(a * math.pi / 8)))
                    p1 = (int(r * math.cos((a + 1) * math.pi / 8)), int(r * math.sin((a + 1) * math.pi / 8)))
                    if a < 4:
                        cv.line(p0[0], p0[1], p1[0], p1[1], hexc("#cfd2e0", 200))
        elif i == 7:  # dangling dead vine
            for y in range(0, 20):
                cv.px(15 + int(2 * math.sin(y / 2.5)), y, hexc("#4a3a40"))
            cv.circle(15 + int(2 * math.sin(19 / 2.5)), 20, 1.5, hexc("#6a4a5a"))
    elif theme == "manor":
        if i == 0:  # candelabra
            cv.rect(15, 18, 3, 12, hexc("#c9a24a"))
            cv.rect(11, 30, 11, 2, hexc("#c9a24a"))
            cv.rect(9, 17, 15, 2, hexc("#c9a24a"))
            for x in (9, 15, 22):
                cv.rect(x, 12, 3, 5, hexc("#f2e6d0"))
                cv.ellipse(x + 1, 10, 1.5, 2.5, hexc("#ffcf5a"))
        elif i == 1:  # armchair
            cv.rect(8, 14, 16, 14, hexc("#7a2a3a"))
            cv.rect(6, 20, 4, 10, hexc("#6a1f2e"))
            cv.rect(22, 20, 4, 10, hexc("#6a1f2e"))
            cv.rect(10, 22, 12, 4, hexc("#9a3a4a"))
            cv.rect(8, 28, 2, 4, hexc("#3a2418"))
            cv.rect(22, 28, 2, 4, hexc("#3a2418"))
        elif i == 2:  # grandfather clock
            cv.rect(11, 4, 10, 28, hexc("#5a3824"))
            cv.circle(16, 10, 4, hexc("#f2e6d0"))
            cv.line(16, 10, 16, 7, hexc("#1a1a1a"))
            cv.line(16, 10, 18, 11, hexc("#1a1a1a"))
            cv.rect(14, 17, 4, 10, hexc("#2a1810"))
            cv.circle(16, 25, 1.5, hexc("#c9a24a"))
        elif i == 3:  # vase
            cv.ellipse(16, 25, 6, 7, hexc("#3a6aa8"))
            cv.rect(14, 15, 4, 4, hexc("#3a6aa8"))
            cv.rect(13, 14, 6, 2, hexc("#5a8ac8"))
            cv.rect(11, 24, 10, 1, hexc("#f2e6d0"))
        elif i == 4:  # little bookshelf
            cv.rect(8, 12, 16, 20, hexc("#5a3824"))
            for k, y in enumerate((14, 22)):
                for x in range(10, 22, 3):
                    cv.rect(x, y, 2, 6, hexc(("#8e2b3a", "#3a6a4a", "#2a4a8a", "#c9a24a")[(x + k) % 4]))
        elif i == 5:  # spooky portrait on an easel
            cv.line(10, 31, 14, 18, hexc("#5a3824"))
            cv.line(22, 31, 18, 18, hexc("#5a3824"))
            cv.rect(9, 8, 14, 13, hexc("#c9a24a"))
            cv.rect(11, 10, 10, 9, hexc("#3a2a4a"))
            cv.ellipse(16, 14, 3, 3.5, hexc("#d8d0c0"))
            cv.px(15, 14, hexc("#ff3a3a"))
            cv.px(17, 14, hexc("#ff3a3a"))
        elif i == 6:  # chandelier
            cv.rect(15, 0, 2, 8, hexc("#c9a24a"))
            cv.rect(6, 8, 20, 2, hexc("#c9a24a"))
            for x in (6, 15, 24):
                cv.rect(x, 4, 2, 4, hexc("#f2e6d0"))
                cv.px(x, 3, hexc("#ffcf5a"))
            cv.poly([(12, 10), (16, 16), (20, 10)], hexc("#c9a24a"))
        elif i == 7:  # cobweb corner
            for a in range(0, 5):
                ang = math.pi - a * math.pi / 8
                cv.line(T - 1, 0, T - 1 + int(20 * math.cos(ang)), int(20 * math.sin(ang)), hexc("#cfd2e0", 190))
    elif theme == "west":
        if i == 0:  # saguaro cactus
            g = hexc("#4a8a3a")
            cv.rect(14, 8, 5, 24, g)
            cv.rect(8, 14, 4, 8, g)
            cv.rect(8, 20, 7, 3, g)
            cv.rect(21, 12, 4, 9, g)
            cv.rect(18, 19, 7, 3, g)
            cv.rect(15, 9, 1, 22, shade(g, 1.3))
        elif i == 1:  # tumbleweed
            for r in (9, 6, 3):
                cv.ellipse(16, 23, r, r * 0.85, hexc("#a8844a", 200 if r > 3 else 255))
                cv.ellipse(16, 23, r - 1.3, r * 0.85 - 1.3, CLEAR)
            cv.line(9, 20, 23, 27, hexc("#8a6a3a"))
            cv.line(9, 27, 23, 19, hexc("#8a6a3a"))
        elif i == 2:  # cow skull
            bone = hexc("#f0e6c8")
            cv.ellipse(16, 25, 5, 5, bone)
            cv.poly([(11, 22), (3, 17), (5, 21), (11, 25)], bone)
            cv.poly([(21, 22), (29, 17), (27, 21), (21, 25)], bone)
            cv.rect(13, 24, 2, 2, hexc("#3a2a1a"))
            cv.rect(17, 24, 2, 2, hexc("#3a2a1a"))
        elif i == 3:  # wagon wheel against a post
            cv.rect(20, 10, 3, 22, hexc("#6a4a2a"))
            cv.ellipse(13, 22, 9, 9, hexc("#7a5a32"))
            cv.ellipse(13, 22, 7, 7, CLEAR)
            for a in range(0, 8):
                ang = a * math.pi / 4
                cv.line(13, 22, 13 + int(7 * math.cos(ang)), 22 + int(7 * math.sin(ang)), hexc("#7a5a32"))
        elif i == 4:  # barrel
            cv.rect(9, 14, 14, 18, hexc("#8a5a32"))
            for y in (16, 23, 29):
                cv.rect(8, y, 16, 2, hexc("#5a5a62"))
            cv.rect(10, 14, 1, 18, hexc("#a87444"))
        elif i == 5:  # WANTED poster on a post
            cv.rect(15, 18, 2, 14, hexc("#6a4a2a"))
            cv.rect(8, 4, 16, 16, hexc("#e8d4a0"))
            cv.rect(10, 6, 12, 2, hexc("#5a3a1a"))
            cv.ellipse(16, 13, 3, 3.5, hexc("#a87444"))
            cv.rect(11, 17, 10, 1, hexc("#5a3a1a"))
        elif i == 6:  # hanging lantern
            cv.rect(15, 0, 2, 8, hexc("#3a3a42"))
            cv.rect(11, 8, 10, 12, hexc("#3a3a42"))
            cv.rect(13, 10, 6, 8, hexc("#ffcf5a"))
            cv.rect(12, 20, 8, 2, hexc("#3a3a42"))
        elif i == 7:  # bunting
            cv.line(0, 2, T - 1, 2, hexc("#6a4a2a"))
            for x, col in ((2, "#d8323c"), (12, "#3a7fd8"), (22, "#ffd23a")):
                cv.poly([(x, 3), (x + 8, 3), (x + 4, 11)], hexc(col))
    elif theme == "pirate":
        if i == 0:  # palm sapling
            cv.line(16, 31, 14, 14, hexc("#8a6a3a"))
            cv.line(17, 31, 15, 14, hexc("#8a6a3a"))
            for dx, dy in ((-9, 4), (9, 4), (-6, -3), (7, -2)):
                cv.poly([(15, 13), (15 + dx, 13 + dy), (15 + dx // 2, 15 + dy // 2)], hexc("#3fae49"))
        elif i == 1:  # treasure chest
            cv.rect(8, 18, 16, 13, hexc("#8a5a2a"))
            cv.ellipse(16, 18, 8, 4, hexc("#8a5a2a"))
            cv.rect(8, 19, 16, 2, hexc("#f2b632"))
            cv.rect(15, 21, 3, 4, hexc("#f2b632"))
            for x in (11, 15, 20):
                cv.circle(x, 15, 1.5, hexc("#ffe14d"))
        elif i == 2:  # anchor
            steel = hexc("#5a5f6b")
            cv.rect(15, 8, 3, 20, steel)
            cv.ellipse(16, 7, 3, 3, steel)
            cv.ellipse(16, 7, 1.5, 1.5, CLEAR)
            cv.rect(10, 12, 13, 2, steel)
            cv.poly([(8, 24), (16, 30), (24, 24), (22, 23), (16, 27), (10, 23)], steel)
        elif i == 3:  # barrel of rum
            cv.rect(9, 15, 14, 17, hexc("#7a4e2a"))
            for y in (17, 24, 29):
                cv.rect(8, y, 16, 2, hexc("#3a3a42"))
            cv.rect(14, 20, 4, 3, hexc("#d8323c"))
        elif i == 4:  # skull-and-bones flag pole
            cv.rect(8, 2, 2, 30, hexc("#6a4a2a"))
            cv.rect(10, 3, 16, 11, hexc("#1a1a22"))
            cv.ellipse(18, 7, 3, 3, hexc("#f0e6c8"))
            cv.line(13, 11, 23, 13, hexc("#f0e6c8"))
            cv.line(13, 13, 23, 11, hexc("#f0e6c8"))
        elif i == 5:  # seashells and a starfish
            cv.poly([(6, 31), (10, 24), (14, 31)], hexc("#ff9ab0"))
            for k in range(5):
                ang = -math.pi / 2 + k * 2 * math.pi / 5
                cv.line(21, 27, 21 + int(5 * math.cos(ang)), 27 + int(5 * math.sin(ang)), hexc("#ff7a3a"))
            cv.circle(21, 27, 1.5, hexc("#ff7a3a"))
        elif i == 6:  # rope with a ship's lantern
            cv.line(16, 0, 16, 10, hexc("#a87444"))
            cv.rect(12, 10, 8, 10, hexc("#3a3a42"))
            cv.rect(14, 12, 4, 6, hexc("#ffcf5a"))
        elif i == 7:  # fishing net
            for x in range(4, 29, 4):
                cv.line(x, 0, x + 2, 16, hexc("#c8b080", 200))
            for y in range(2, 17, 4):
                cv.line(4, y, 28, y, hexc("#c8b080", 200))
    elif theme == "desert":
        if i == 0:  # little obelisk
            stone = hexc("#e0b878")
            cv.poly([(12, 31), (14, 6), (18, 6), (20, 31)], stone)
            cv.poly([(14, 6), (16, 2), (18, 6)], hexc("#f2b632"))
            for y in (12, 18, 24):
                cv.rect(15, y, 2, 2, hexc("#8a5a2a"))
        elif i == 1:  # clay urn
            cv.ellipse(16, 23, 7, 8, hexc("#c86a3a"))
            cv.rect(13, 12, 6, 4, hexc("#c86a3a"))
            cv.rect(12, 11, 8, 2, hexc("#a8502a"))
            cv.rect(9, 22, 14, 2, hexc("#2a4aa8"))
        elif i == 2:  # date palm
            cv.line(15, 31, 17, 10, hexc("#8a6a3a"))
            cv.line(16, 31, 18, 10, hexc("#8a6a3a"))
            for dx, dy in ((-10, 5), (10, 5), (-7, -3), (8, -3), (0, -6)):
                cv.poly([(17, 9), (17 + dx, 9 + dy), (17 + dx // 2, 12 + dy // 2)], hexc("#4caf3a"))
            cv.circle(17, 12, 1.5, hexc("#8a3a1a"))
        elif i == 3:  # scarab statue
            cv.rect(8, 26, 16, 6, hexc("#c8925a"))
            cv.ellipse(16, 21, 6, 5, hexc("#2a8a7a"))
            cv.line(16, 16, 16, 26, hexc("#1a5a4a"))
            cv.ellipse(16, 15, 3, 2, hexc("#2a8a7a"))
        elif i == 4:  # half-buried pillar
            cv.rect(10, 12, 12, 20, hexc("#e0b878"))
            for x in (12, 16, 20):
                cv.rect(x, 12, 1, 20, hexc("#b88a5a"))
            cv.rect(8, 10, 16, 3, hexc("#e8c888"))
        elif i == 5:  # bleached bones
            bone = hexc("#f0e6c8")
            cv.line(5, 30, 15, 26, bone)
            cv.line(17, 30, 27, 27, bone)
            cv.ellipse(22, 24, 4, 3, bone)
        elif i == 6:  # hieroglyph banner
            cv.rect(8, 0, 16, 24, hexc("#2a4aa8"))
            cv.rect(8, 0, 16, 2, hexc("#f2b632"))
            for y in (5, 11, 17):
                cv.rect(13, y, 6, 3, hexc("#f2b632"))
            cv.poly([(8, 24), (16, 30), (24, 24)], hexc("#2a4aa8"))
        elif i == 7:  # hanging fire bowl
            cv.line(10, 0, 14, 12, hexc("#5a4a3a"))
            cv.line(22, 0, 18, 12, hexc("#5a4a3a"))
            cv.ellipse(16, 14, 7, 3, hexc("#8a6a3a"))
            cv.poly([(12, 13), (16, 4), (20, 13)], hexc("#ff8a1a"))
            cv.poly([(14, 13), (16, 7), (18, 13)], hexc("#ffe14d"))
    elif theme == "alien":
        if i == 0:  # crystal cluster
            for cx, h, col in ((11, 14, "#8affc8"), (17, 20, "#5ad8ff"), (22, 11, "#c88aff")):
                cv.poly([(cx - 3, 31), (cx, 31 - h), (cx + 3, 31)], hexc(col))
                cv.line(cx, 31 - h + 2, cx, 29, hexc("#ffffff"))
        elif i == 1:  # glowing mushroom
            cv.rect(14, 18, 4, 14, hexc("#c8b8e8"))
            cv.ellipse(16, 17, 10, 6, hexc("#ff5ad8"))
            for x in (11, 16, 21):
                cv.circle(x, 15, 1.5, hexc("#fff0ff"))
        elif i == 2:  # beacon antenna
            cv.rect(15, 10, 2, 22, hexc("#8a9aba"))
            cv.rect(11, 28, 10, 4, hexc("#5a6a8a"))
            cv.circle(16, 8, 3, hexc("#ff3a3a"))
        elif i == 3:  # crashed probe
            cv.poly([(4, 31), (10, 20), (26, 24), (28, 31)], hexc("#9aa8c8"))
            cv.ellipse(15, 24, 4, 3, hexc("#3ad8ff"))
            cv.line(22, 22, 28, 14, hexc("#9aa8c8"))
        elif i == 4:  # tentacle plant
            for x0, h in ((10, 16), (16, 22), (22, 14)):
                for y in range(h):
                    cv.px(x0 + int(2 * math.sin(y / 3.0)), 31 - y, hexc("#5ad87a"))
                    cv.px(x0 + 1 + int(2 * math.sin(y / 3.0)), 31 - y, hexc("#5ad87a"))
                cv.circle(x0 + int(2 * math.sin(h / 3.0)), 31 - h, 2, hexc("#c8ff5a"))
        elif i == 5:  # slime pod
            cv.ellipse(16, 25, 9, 7, hexc("#7aff5a", 220))
            cv.ellipse(14, 23, 3, 2, hexc("#e8ffb0"))
            cv.ellipse(18, 27, 2, 1.5, hexc("#3a8a2a"))
        elif i == 6:  # glowing vine
            for y in range(0, 22):
                cv.px(15 + int(3 * math.sin(y / 2.8)), y, hexc("#5ad87a"))
            for y in (6, 13, 20):
                cv.circle(15 + int(3 * math.sin(y / 2.8)), y, 1.6, hexc("#c8ff5a"))
        elif i == 7:  # floating orb
            cv.circle(16, 10, 5, hexc("#5ad8ff", 200))
            cv.circle(14, 8, 1.6, hexc("#ffffff"))
            cv.ellipse(16, 10, 8, 1.5, hexc("#c88aff", 180))
    cv.outline(o)
    return cv


# ============================================================================
# Backgrounds (3 tileable parallax layers per theme)
# ============================================================================

BG_W, BG_H = 480, 270  # native, scaled 4x to 1920x1080


def ridge(x, seed, amp, base, freqs):
    rng = np.random.default_rng(seed)
    y = base
    for k in freqs:
        y = y + amp / k * np.sin(2 * np.pi * k * x / BG_W + rng.random() * 6.283)
    return y


def wrap_draw(fn, x, *args):
    for dx in (-BG_W, 0, BG_W):
        fn(x + dx, *args)


def bg_layers(theme):
    layers = []
    xs = np.arange(BG_W)
    if theme == "meadow":
        far = Canvas(BG_W, BG_H)
        for cx, cy in ((60, 40), (200, 25), (330, 55), (430, 30)):
            wrap_draw(lambda x, y=cy: (far.ellipse(x, y, 26, 8, hexc("#ffffff", 230)), far.ellipse(x + 12, y - 5, 14, 8, hexc("#ffffff", 230))), cx)
        top = ridge(xs, 1, 40, 150, (1, 2, 5))
        for x in xs:
            far.rect(x, int(top[x]), 1, BG_H, hexc("#9cc7e0"))
            if top[x] < 130:
                far.rect(x, int(top[x]), 1, 6, hexc("#eef6ff"))
        mid = Canvas(BG_W, BG_H)
        top = ridge(xs, 2, 30, 190, (1, 3, 4))
        for x in xs:
            mid.rect(x, int(top[x]), 1, BG_H, hexc("#79c36a"))
        for tx in range(10, BG_W, 37):
            ty = int(top[tx % BG_W])
            wrap_draw(lambda x, y=ty: (mid.rect(x - 1, y - 14, 3, 14, hexc("#5a7a3a")), mid.circle(x, y - 20, 10, hexc("#4f9f45")), mid.circle(x - 4, y - 23, 5, hexc("#62b456"))), tx)
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 3, 12, 238, (2, 5, 7))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#3f8f3a"))
        for bx in range(0, BG_W, 23):
            wrap_draw(lambda x: near.circle(x, int(top[x % BG_W]) + 2, 9, hexc("#3f8f3a")), bx)
        layers = [far, mid, near]
    elif theme == "cave":
        far = Canvas(BG_W, BG_H)
        far.rect(0, 0, BG_W, BG_H, hexc("#241b33"))
        for sx in range(5, BG_W, 19):
            ln = 20 + (sx * 37) % 50
            wrap_draw(lambda x, l=ln: far.poly([(x - 7, 0), (x, l), (x + 7, 0)], hexc("#33284a")), sx)
            ln2 = 15 + (sx * 53) % 40
            wrap_draw(lambda x, l=ln2: far.poly([(x - 8, BG_H), (x + 2, BG_H - l), (x + 9, BG_H)], hexc("#33284a")), sx + 9)
        mid = Canvas(BG_W, BG_H)
        for px_ in range(30, BG_W, 90):
            wrap_draw(lambda x: mid.rect(x - 12, 0, 24, BG_H, hexc("#3b2f4f")), px_)
            wrap_draw(lambda x: (mid.poly([(x - 4, 150), (x, 132), (x + 4, 150)], hexc("#5fb0ef")), mid.poly([(x + 3, 170), (x + 6, 158), (x + 9, 170)], hexc("#7fd0ff"))), px_)
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 4, 10, 250, (2, 5))
        bot = ridge(xs, 5, 10, 18, (3, 4))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#1a1326"))
            near.rect(x, 0, 1, int(bot[x]), hexc("#1a1326"))
        layers = [far, mid, near]
    elif theme == "snow":
        far = Canvas(BG_W, BG_H)
        top = ridge(xs, 6, 70, 140, (1, 2, 3, 7))
        for x in xs:
            far.rect(x, int(top[x]), 1, BG_H, hexc("#c9dbee"))
            far.rect(x, int(top[x]), 1, 10, hexc("#f4f9ff"))
            if (x // 6) % 2 == 0:
                far.rect(x, int(top[x]) + 10, 1, 6, hexc("#b4cbe3"))
        mid = Canvas(BG_W, BG_H)
        top = ridge(xs, 7, 25, 200, (1, 3))
        for x in xs:
            mid.rect(x, int(top[x]), 1, BG_H, hexc("#e8f1fb"))
        for tx in range(8, BG_W, 29):
            ty = int(top[tx % BG_W])
            def pine(x, y=ty):
                mid.poly([(x - 9, y + 2), (x, y - 30), (x + 9, y + 2)], hexc("#3f6f5f"))
                mid.poly([(x - 5, y - 10), (x, y - 30), (x + 5, y - 10)], hexc("#f4f9ff"))
            wrap_draw(pine, tx)
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 8, 10, 245, (2, 3, 6))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#ffffff"))
            near.px(x, int(top[x]), hexc("#d6e6f5"))
        layers = [far, mid, near]
    elif theme == "castle":
        far = Canvas(BG_W, BG_H)
        for tx in range(20, BG_W, 70):
            h = 90 + (tx * 31) % 60
            def tower(x, hh=h):
                far.rect(x - 10, BG_H - hh, 20, hh, hexc("#3a2a4a"))
                far.poly([(x - 13, BG_H - hh), (x, BG_H - hh - 26), (x + 13, BG_H - hh)], hexc("#3a2a4a"))
                far.rect(x - 2, BG_H - hh + 14, 4, 7, hexc("#ffcf5a", 200))
            wrap_draw(tower, tx)
        far.circle(380, 50, 18, hexc("#f4e2c0", 220))
        mid = Canvas(BG_W, BG_H)
        mid.rect(0, 120, BG_W, BG_H - 120, hexc("#4a3a5a"))
        for y in range(120, BG_H, 12):
            mid.rect(0, y, BG_W, 1, hexc("#3b2d49"))
        for wx in range(30, BG_W, 60):
            def window(x):
                mid.rect(x - 8, 150, 16, 34, hexc("#22182c"))
                mid.circle(x, 150, 8, hexc("#22182c"))
                mid.rect(x - 1, 140, 2, 44, hexc("#4a3a5a"))
            wrap_draw(window, wx)
        for bx in range(0, BG_W, 24):
            mid.rect(bx, 108, 14, 12, hexc("#4a3a5a"))
        near = Canvas(BG_W, BG_H)
        for px_ in range(40, BG_W, 120):
            wrap_draw(lambda x: (near.rect(x - 14, 0, 28, BG_H, hexc("#2a1f33")), near.rect(x - 18, 0, 36, 10, hexc("#2a1f33")), near.rect(x - 18, BG_H - 14, 36, 14, hexc("#2a1f33"))), px_)
        layers = [far, mid, near]
    elif theme == "haunt":
        # far: a huge moon, stars, the manor on a distant hill
        far = Canvas(BG_W, BG_H)
        for sx in range(7, BG_W, 23):
            far.px(sx, (sx * 37) % 120, hexc("#e8e0ff", 200))
        far.circle(340, 70, 34, hexc("#f2ecd2", 235))
        far.circle(352, 62, 8, hexc("#ddd4b4", 235))
        far.circle(330, 84, 5, hexc("#ddd4b4", 235))
        top = ridge(xs, 21, 25, 200, (1, 3))
        for x in xs:
            far.rect(x, int(top[x]), 1, BG_H, hexc("#2a2140"))
        mx = 120
        my = int(top[mx]) - 4
        far.rect(mx - 26, my - 30, 52, 30, hexc("#2a2140"))
        for tx_, th_ in ((mx - 26, 52), (mx + 18, 46), (mx - 4, 62)):
            far.rect(tx_, my - th_, 10, th_, hexc("#2a2140"))
            far.poly([(tx_ - 3, my - th_), (tx_ + 5, my - th_ - 14), (tx_ + 13, my - th_)], hexc("#2a2140"))
        for wx_, wy_ in ((mx - 16, my - 20), (mx + 6, my - 20), (mx - 1, my - 46)):
            far.rect(wx_, wy_, 4, 5, hexc("#ffcf5a", 220))
        # mid: dead trees on a ridge
        mid = Canvas(BG_W, BG_H)
        top = ridge(xs, 22, 18, 222, (1, 2, 5))
        for x in xs:
            mid.rect(x, int(top[x]), 1, BG_H, hexc("#1d1730"))
        for tx in range(16, BG_W, 53):
            ty = int(top[tx % BG_W])
            def tree(x, y=ty):
                mid.rect(x - 2, y - 40, 4, 40, hexc("#1d1730"))
                mid.line(x, y - 28, x - 16, y - 46, hexc("#1d1730"))
                mid.line(x, y - 34, x + 14, y - 52, hexc("#1d1730"))
                mid.line(x - 9, y - 37, x - 15, y - 34, hexc("#1d1730"))
                mid.line(x + 8, y - 42, x + 16, y - 40, hexc("#1d1730"))
            wrap_draw(tree, tx)
        # near: tombstones and a drifting fog band
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 23, 8, 250, (2, 5))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#120e20"))
        for gx in range(10, BG_W, 41):
            gy = int(top[gx % BG_W])
            wrap_draw(lambda x, y=gy: (near.rect(x - 5, y - 14, 10, 14, hexc("#120e20")), near.circle(x, y - 14, 5, hexc("#120e20"))), gx)
        fog = ridge(xs, 24, 6, 236, (1, 3))
        for x in xs:
            near.rect(x, int(fog[x]), 1, 8, hexc("#b8b0d8", 50))
        layers = [far, mid, near]
    elif theme == "manor":
        # far: wallpaper with tall windows and lightning outside
        far = Canvas(BG_W, BG_H)
        far.rect(0, 0, BG_W, BG_H, hexc("#2e1a2c"))
        for x in range(0, BG_W, 12):
            far.rect(x, 0, 3, BG_H, hexc("#35203a"))
        for wx in range(40, BG_W, 120):
            def window(x):
                far.rect(x - 14, 50, 28, 70, hexc("#3b3a6a"))
                far.circle(x, 50, 14, hexc("#3b3a6a"))
                far.line(x + 6, 52, x - 2, 80, hexc("#e8e8ff"))
                far.line(x - 2, 80, x + 4, 82, hexc("#e8e8ff"))
                far.line(x + 4, 82, x - 4, 110, hexc("#e8e8ff"))
                far.rect(x - 1, 36, 2, 84, hexc("#1a0f1c"))
                far.rect(x - 14, 84, 28, 2, hexc("#1a0f1c"))
                far.rect(x - 18, 120, 36, 4, hexc("#1a0f1c"))
            wrap_draw(window, wx)
        # mid: portraits with glowing eyes, and a staircase rail
        mid = Canvas(BG_W, BG_H)
        for px_ in range(100, BG_W, 120):
            def portrait(x):
                mid.rect(x - 16, 70, 32, 40, hexc("#8a6a2a"))
                mid.rect(x - 13, 73, 26, 34, hexc("#241828"))
                mid.ellipse(x, 88, 8, 10, hexc("#4a3a4a"))
                mid.px(x - 3, 86, hexc("#ff4a4a"))
                mid.px(x + 3, 86, hexc("#ff4a4a"))
            wrap_draw(portrait, px_)
        for x in xs:
            y = 200 + int(30 * ((x % 160) / 160.0))
            mid.rect(x, y, 1, 3, hexc("#3a2418"))
            if x % 10 == 0:
                mid.rect(x, y, 2, 40, hexc("#3a2418"))
        # near: pillars and a hanging curtain fringe
        near = Canvas(BG_W, BG_H)
        for px_ in range(60, BG_W, 160):
            wrap_draw(lambda x: (near.rect(x - 12, 0, 24, BG_H, hexc("#1a0f1a")), near.rect(x - 16, BG_H - 16, 32, 16, hexc("#1a0f1a"))), px_)
        for x in xs:
            near.rect(x, 0, 1, 10 + int(4 * math.sin(x / 5.0)), hexc("#5a1424"))
        layers = [far, mid, near]
    elif theme == "west":
        far = Canvas(BG_W, BG_H)
        wrap_draw(lambda x: far.circle(x, 70, 26, hexc("#fff0b0", 230)), 360)
        for mx, w, h in ((40, 70, 70), (170, 50, 95), (270, 90, 60), (410, 60, 85)):   # mesas
            wrap_draw(lambda x, w=w, h=h: (far.rect(x - w // 2, BG_H - 80 - h, w, h + 80, hexc("#c86a4a")),
                                           far.rect(x - w // 2 - 6, BG_H - 80 - h, w + 12, 6, hexc("#d88a5a"))), mx)
        mid = Canvas(BG_W, BG_H)
        top = ridge(xs, 21, 22, 196, (1, 3, 6))
        for x in xs:
            mid.rect(x, int(top[x]), 1, BG_H, hexc("#a8503a"))
        for ax in (90, 330):
            wrap_draw(lambda x: (mid.rect(x - 30, 150, 14, 60, hexc("#a8503a")), mid.rect(x + 16, 150, 14, 60, hexc("#a8503a")),
                                 mid.ellipse(x, 150, 30, 14, hexc("#a8503a")), mid.ellipse(x, 158, 16, 10, CLEAR)), ax)
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 22, 8, 244, (2, 5))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#7a3a2a"))
        for cx in range(20, BG_W, 70):
            wrap_draw(lambda x, y=int(top[cx % BG_W]): (near.rect(x - 2, y - 30, 5, 30, hexc("#3a5a2a")),
                                                        near.rect(x - 8, y - 22, 4, 10, hexc("#3a5a2a")),
                                                        near.rect(x - 8, y - 14, 8, 3, hexc("#3a5a2a"))), cx)
        layers = [far, mid, near]
    elif theme == "pirate":
        far = Canvas(BG_W, BG_H)
        far.rect(0, 170, BG_W, BG_H - 170, hexc("#3a8ad8"))
        for x in range(0, BG_W, 9):
            far.rect(x, 172 + (x * 7) % 30, 5, 1, hexc("#8acaff"))
        wrap_draw(lambda x: (far.ellipse(x, 172, 40, 14, hexc("#5aa04a")), far.rect(x - 2, 140, 3, 30, hexc("#7a5a32")),
                             far.ellipse(x, 140, 12, 4, hexc("#3a8a3a"))), 120)
        for cx, cy in ((60, 40), (280, 60), (420, 30)):
            wrap_draw(lambda x, y=cy: (far.ellipse(x, y, 24, 8, hexc("#ffffff", 230)), far.ellipse(x + 10, y - 5, 12, 7, hexc("#ffffff", 230))), cx)
        mid = Canvas(BG_W, BG_H)
        def ship(x):
            mid.poly([(x - 40, 175), (x + 40, 175), (x + 30, 192), (x - 30, 192)], hexc("#5a3a22"))
            mid.rect(x - 2, 110, 3, 66, hexc("#3a2414"))
            mid.rect(x + 18, 125, 2, 50, hexc("#3a2414"))
            mid.poly([(x + 2, 114), (x + 30, 122), (x + 2, 150)], hexc("#f0ead8"))
            mid.poly([(x + 21, 128), (x + 38, 136), (x + 21, 160)], hexc("#f0ead8"))
            mid.rect(x - 1, 104, 12, 7, hexc("#1a1a22"))
        wrap_draw(ship, 300)
        for x in xs:
            y = 196 + int(4 * math.sin(x / 9.0))
            mid.rect(x, y, 1, BG_H, hexc("#2a6ac0"))
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 31, 8, 246, (2, 4))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#e8c878"))
        for px_ in range(40, BG_W, 150):
            wrap_draw(lambda x, y=int(top[px_ % BG_W]): (near.line(x, y, x + 8, y - 60, hexc("#7a5a32")),
                                                         near.line(x + 1, y, x + 9, y - 60, hexc("#7a5a32")),
                                                         near.ellipse(x + 8, y - 62, 22, 6, hexc("#2f8a3a"))), px_)
        layers = [far, mid, near]
    elif theme == "desert":
        far = Canvas(BG_W, BG_H)
        wrap_draw(lambda x: far.circle(x, 60, 30, hexc("#fff8d0", 240)), 100)
        for px_, s in ((230, 70), (330, 50), (420, 36)):                                 # pyramids
            wrap_draw(lambda x, s=s: (far.poly([(x - s, 200), (x, 200 - s), (x + s, 200)], hexc("#e0b070")),
                                      far.poly([(x, 200 - s), (x + s, 200), (x, 200)], hexc("#c8925a"))), px_)
        mid = Canvas(BG_W, BG_H)
        top = ridge(xs, 41, 26, 200, (1, 2, 4))
        for x in xs:
            mid.rect(x, int(top[x]), 1, BG_H, hexc("#e8b870"))
            mid.px(x, int(top[x]), hexc("#f8d898"))
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 42, 10, 244, (2, 3))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#c88a4a"))
        for ox in range(60, BG_W, 140):
            wrap_draw(lambda x, y=int(top[ox % BG_W]): (near.poly([(x - 6, y), (x - 3, y - 50), (x + 3, y - 50), (x + 6, y)], hexc("#a86a3a")),
                                                        near.poly([(x - 3, y - 50), (x, y - 56), (x + 3, y - 50)], hexc("#f2b632"))), ox)
        layers = [far, mid, near]
    elif theme == "alien":
        far = Canvas(BG_W, BG_H)
        rng = np.random.default_rng(55)
        for _ in range(140):
            far.px(int(rng.integers(0, BG_W)), int(rng.integers(0, BG_H)), hexc("#ffffff", int(rng.integers(120, 255))))
        def ringed(x):
            far.circle(x, 80, 40, hexc("#c86aff"))
            far.circle(x - 10, 70, 30, hexc("#d88aff"))
            for py in range(70, 99):
                for px_ in range(x - 66, x + 67):
                    outer = ((px_ - x) / 66.0) ** 2 + ((py - 84) / 9.0) ** 2 <= 1.0
                    inner = ((px_ - x) / 48.0) ** 2 + ((py - 84) / 4.5) ** 2 <= 1.0
                    behind = py < 84 and (px_ - x) ** 2 + (py - 80) ** 2 <= 40 * 40
                    if outer and not inner and not behind:
                        far.px(px_, py, hexc("#ffd8a0") if py >= 84 else hexc("#d8b080"))
        wrap_draw(ringed, 320)
        wrap_draw(lambda x: far.circle(x, 40, 9, hexc("#8affc8")), 90)
        mid = Canvas(BG_W, BG_H)
        for sx, h in ((40, 90), (120, 130), (200, 70), (300, 110), (390, 150)):          # alien spires
            wrap_draw(lambda x, h=h: (mid.poly([(x - 12, BG_H), (x - 4, BG_H - h), (x + 4, BG_H - h), (x + 12, BG_H)], hexc("#3a2a5a")),
                                      mid.circle(x, BG_H - h, 6, hexc("#5ad8a0"))), sx)
        near = Canvas(BG_W, BG_H)
        top = ridge(xs, 51, 10, 244, (2, 5))
        for x in xs:
            near.rect(x, int(top[x]), 1, BG_H, hexc("#241838"))
        for mx in range(25, BG_W, 60):
            wrap_draw(lambda x, y=int(top[mx % BG_W]): (near.rect(x - 1, y - 18, 3, 18, hexc("#3a2a5a")),
                                                        near.ellipse(x, y - 19, 9, 5, hexc("#5a2a7a"))), mx)
        layers = [far, mid, near]
    return layers


# ============================================================================
# Assemble tilesets
# ============================================================================

def build_tileset(theme):
    """Rows are laid out so animated tiles (liquid surface) sit side by side."""
    th = THEMES[theme]
    rows_spec = [
        [(f"ground_{m}", terrain_tile(theme, False, m, 11 + m)) for m in range(8)],
        [(f"ground_{m}", terrain_tile(theme, False, m, 11 + m)) for m in range(8, 16)],
        [(f"alt_{m}", terrain_tile(theme, True, m, 211 + m)) for m in range(8)],
        [(f"alt_{m}", terrain_tile(theme, True, m, 211 + m)) for m in range(8, 16)],
        [(f"ledge_{p}", ledge_tile(theme, p)) for p in "LMRS"]
        + [("slope_r", slope_tile(theme, True)), ("slope_l", slope_tile(theme, False)),
           ("spikes", spike_tile(theme)), ("liquid", liquid_tile(theme, False, 0.0))],
        [("liquid_top_0", liquid_tile(theme, True, 0.0)), ("liquid_top_1", liquid_tile(theme, True, 2.1)),
         ("liquid_top_2", liquid_tile(theme, True, 4.2))]
        + [(f"pipe_{p}", pipe_tile(theme, p)) for p in ("TL", "TR", "BL", "BR")]
        + [("brick", block_tile(theme, "brick"))],
        [("question_0", block_tile(theme, "question", 0)), ("question_1", block_tile(theme, "question", 1)),
         ("used", block_tile(theme, "used")), ("gate", gate_tile())]
        + [(f"mover_{p}", platform_piece(th["mover"], p, False, th["outline"])) for p in "LMRS"],
        [(f"falling_{p}", platform_piece(hexc("#c49a6c"), p, True, th["outline"])) for p in "LMRS"],
        [(f"decor_{i}", decor(theme, i)) for i in range(8)],
        [(f"half_{p}", half_tile(theme, p, True)) for p in "LMRS"]
        + [(f"halfc_{p}", half_tile(theme, p, False)) for p in "LMRS"],
        [("ice", ice_block_tile(theme)), ("bounce", bounce_tile(theme)), ("crumble_0", crumble_tile(theme, 0)),
         ("crumble_1", crumble_tile(theme, 1)), ("ladder", ladder_tile(theme))],
        [(f"conveyor_l_{f}", conveyor_tile(theme, False, f)) for f in range(3)]
        + [(f"conveyor_r_{f}", conveyor_tile(theme, True, f)) for f in range(3)],
        [("water_top_0", water_tile(True, 0.0)), ("water_top_1", water_tile(True, 2.1)),
         ("water_top_2", water_tile(True, 4.2)), ("water", water_tile(False, 0.0))],
    ]
    tiles = []
    for r, row in enumerate(rows_spec):
        for c, item in enumerate(row):
            tiles.append((r, c) + item)
    rows = len(rows_spec)
    sheet = Image.new("RGBA", (COLS * T * SCALE, rows * T * SCALE))
    index = {}
    for cy, cx, name, cv in tiles:
        sheet.paste(cv.image(), (cx * T * SCALE, cy * T * SCALE))
        index[name] = [cx, cy]
    sheet.save(os.path.join(OUT, f"tiles_{theme}.png"))
    for n, layer in enumerate(bg_layers(theme)):
        layer.image(4).save(os.path.join(OUT, f"bg_{theme}_{n}.png"))
    info = {"tiles": f"res://assets/gen/tiles_{theme}.png", "index": index,
            "sky": list(th["sky"]), "liquid_lethal": True,
            "bg": [f"res://assets/gen/bg_{theme}_{n}.png" for n in range(3)]}
    # the ink-style twin (the "art_style" setting picks one; the pixel set above stays as the fallback)
    import ink_tiles  # noqa: E402
    ink_sheet, ink_index = ink_tiles.build(theme, th, GROUND_KIND[theme])
    if ink_index != index or ink_sheet.size != sheet.size:
        raise SystemExit(f"ink tiles for {theme} don't match the pixel layout")
    ink_sheet.save(os.path.join(OUT, f"tiles_{theme}_ink.png"))
    info["tiles_ink"] = f"res://assets/gen/tiles_{theme}_ink.png"
    import ink_bgs  # noqa: E402  (ink-style parallax layers, same three roles)
    for n, layer in enumerate(ink_bgs.build(theme)):
        layer.save(os.path.join(OUT, f"bg_{theme}_{n}_ink.png"))
    info["bg_ink"] = [f"res://assets/gen/bg_{theme}_{n}_ink.png" for n in range(3)]
    return info


def main():
    os.makedirs(os.path.join(OUT, "sprites"), exist_ok=True)
    atlas = {"tile_px": T * SCALE, "themes": {}, "sprites": {}}
    for theme in THEMES:
        atlas["themes"][theme] = build_tileset(theme)
        print(f"theme {theme} done")
    try:
        import make_sprites  # noqa: E402  (second half: characters & props)
        atlas["sprites"] = make_sprites.build(OUT, Canvas, hexc, shade, SCALE)
        import make_ink_enemies  # noqa: E402  (ink-style enemies/bosses replace their pixel sheets)
        make_ink_enemies.build(OUT, atlas["sprites"])
        import make_faith_icons  # noqa: E402  (the verse scroll, the fruit and armor: one smooth picture each for both looks)
        make_faith_icons.build(atlas["sprites"])
    except ImportError as e:
        print("sprites skipped:", e)
    import make_map_art  # noqa: E402  (2.5D world map textures)
    atlas["map"] = make_map_art.build(OUT, Canvas, hexc, shade, SCALE)
    import make_figures  # noqa: E402  (player characters: one 3D rig, side view + 8 map directions)
    atlas["chars2d"], atlas["mapchars"] = make_figures.build(OUT)
    import make_ui_icons  # noqa: E402  (white line icons for the editors' buttons)
    atlas["ui"] = make_ui_icons.build(OUT)
    import make_font  # noqa: E402  (the HUD's outlined pixel font: hud_font.fnt)
    make_font.build(OUT)
    import make_hud_icons  # noqa: E402  (the HUD's little pixel icons, e.g. the lives heart)
    make_hud_icons.build(OUT)
    import make_hats  # noqa: E402  (cosmetic hats unlocked by achievements)
    atlas["hats"] = make_hats.build(OUT, Canvas, hexc)
    import make_trails  # noqa: E402  (the shop's trails: their bits, for the levels and the map)
    atlas["trails"] = make_trails.build(OUT, Canvas, hexc)
    # ink-style twins of the hats and trails (same cells; the "art_style" setting picks)
    import ink_small  # noqa: E402
    hat_ids = atlas["hats"].get("ids", [])
    recolor = {hat_ids.index("mushroom"): ink_small.toadstool} if "mushroom" in hat_ids else None
    ink_small.inkify(Image.open(os.path.join(OUT, "hats.png")), atlas["hats"]["w"], atlas["hats"]["h"],
                     recolor).save(os.path.join(OUT, "hats_ink.png"))
    atlas["hats"]["path_ink"] = "res://assets/gen/hats_ink.png"
    cell = atlas["trails"]["cell"]
    ink_small.inkify(Image.open(os.path.join(OUT, "trails.png")), cell, cell).save(os.path.join(OUT, "trails_ink.png"))
    atlas["trails"]["path_ink"] = "res://assets/gen/trails_ink.png"
    # ink-style treasure chests (Vfx.chest_texture picks them; the pixel pack's stay the fallback)
    import ink_chests  # noqa: E402
    vfx_path = os.path.normpath(os.path.join(OUT, "..", "vfx", "vfx.json"))
    if os.path.exists(vfx_path):
        with open(vfx_path) as f:
            chest_idx = json.load(f).get("chests", {})
        names = sorted(chest_idx, key=lambda n: chest_idx[n])
        ink_chests.build_sheet(names).save(os.path.join(OUT, "chests_ink.png"))
        atlas["chests_ink"] = {"sheet": "res://assets/gen/chests_ink.png", "k": ink_chests.K_OUT}
    # Colors for the little level models on the world map.
    for theme, th in THEMES.items():
        def hx(c):
            return "#%02x%02x%02x" % tuple(c[:3])
        atlas["themes"][theme]["mini"] = {"top": hx(th["cover_c"]), "side": hx(th["fill"]), "alt": hx(th["alt_c"]),
                                         "ledge": hx(th["ledge"]), "liquid": hx(th["liquid"])}
    with open(os.path.join(OUT, "atlas.json"), "w") as f:
        json.dump(atlas, f, indent=1)
    print("atlas.json written")
    import make_metal_blocks  # noqa: E402  (the metal ? boxes, 3D and 2D: over the sheets' old boxes)
    make_metal_blocks.main()
    import make_crystal_heart  # noqa: E402  (the 1-UP: the islands' crystal heart, drawn flat)
    make_crystal_heart.main()
    import make_grab_hands  # noqa: E402  (the islands' "hands up" bubble)
    make_grab_hands.main()


if __name__ == "__main__":
    import sys
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    main()
