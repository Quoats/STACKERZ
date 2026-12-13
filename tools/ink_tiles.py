"""Ink-style terrain tilesets, one per theme, with exactly the layout of make_art.build_tileset
(same tile names, same atlas coordinates, same footprints, so collision and autotiling are unchanged).

Terrain is drawn tile-aware: ink only on EXPOSED sides (mask bits 1 up, 2 right, 4 down, 8 left
mean "solid neighbour there"), rounded outer corners, a hue-shifted shadow band + halftone along
exposed edges, and material textures that repeat every tile so neighbours join seamlessly.
Covers (grass, snow, carpet, goo...) hang DOWN from the top edge: nothing can be drawn above a tile.

Our own designs: the pipes are carved conduits, "question" blocks are rune crates with a glowing
sigil, "used" is a cracked empty crate, bricks are hand-cut stones.
"""
import math
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

import inkstyle as ink
from inkstyle import Sprite, mix, rgb, union

T = 32          # units per tile (the old native px)
K = 8           # internal px per unit
OUT = 2         # px per unit in the sheet (64 px tiles)
N = T * K
INK = rgb(ink.INK)
SHADOW = ink.SHADOW_HUE
DET = dict(ink=False, outline=False, halftone=False, rim=False, shade=False)
SOFT = dict(halftone=False)


def hx(c):
    """make_art colours are (r,g,b[,a]) tuples."""
    return tuple(int(v) for v in c[:3])


# ---------------------------------------------------------------- low-level canvas helpers

def blank(v=0):
    return Image.new("L", (N, N), v)


def rect_mask(x0, y0, x1, y1):
    m = blank()
    ImageDraw.Draw(m).rectangle((x0 * K, y0 * K, x1 * K - 1, y1 * K - 1), fill=255)
    return m


def poly_mask(pts):
    m = blank()
    ImageDraw.Draw(m).polygon([(x * K, y * K) for x, y in pts], fill=255)
    return m


def fill(img, m, col, alpha=255):
    layer = Image.new("RGBA", img.size, tuple(col[:3]) + (alpha,))
    img.paste(layer, (0, 0), m) if alpha == 255 else img.alpha_composite(_masked(layer, m))


def _masked(layer, m):
    a = ImageChops.multiply(layer.getchannel("A"), m)
    layer = layer.copy()
    layer.putalpha(a)
    return layer


def stroke(img, pts, w, col, w1=None):
    d = ImageDraw.Draw(img)
    w1 = w if w1 is None else w1
    segs = list(zip(pts, pts[1:]))
    total = sum(math.dist(a, b) for a, b in segs) or 1
    run = 0.0
    for a, b in segs:
        L = math.dist(a, b)
        steps = max(2, int(L * K / 2))
        for i in range(steps + 1):
            t = i / steps
            x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            r = (w + (w1 - w) * ((run + L * t) / total)) * K / 2
            d.ellipse((x * K - r, y * K - r, x * K + r, y * K + r), fill=tuple(col[:3]) + (255,))
        run += L


def erode_sides(m, r, up, right, down, left):
    """Erode m by r px, but treat closed sides as continuing past the tile edge (no ink there)."""
    p = int(r) + 2
    big = Image.new("L", (N + 2 * p, N + 2 * p), 0)
    big.paste(m, (p, p))
    d = ImageDraw.Draw(big)
    if not up:
        d.rectangle((0, 0, N + 2 * p, p), fill=255)
    if not down:
        d.rectangle((0, N + p, N + 2 * p, N + 2 * p), fill=255)
    if not left:
        d.rectangle((0, 0, p, N + 2 * p), fill=255)
    if not right:
        d.rectangle((N + p, 0, N + 2 * p, N + 2 * p), fill=255)
    # re-fill the padding next to closed sides only where the tile itself is solid on that edge
    inv = ImageChops.invert(big).filter(ImageFilter.GaussianBlur(r / 2)).point(lambda v: 255 if v > 6 else 0)
    er = ImageChops.invert(inv)
    return er.crop((p, p, p + N, p + N))


def edge_band(m, width, up, right, down, left):
    return ImageChops.subtract(m, erode_sides(m, width, up, right, down, left))


def halftone(spacing=1.35, r=0.33):
    m = blank()
    d = ImageDraw.Draw(m)
    sp_, rr = spacing * K, r * K
    row = 0
    y = 0.0
    while y < N + sp_:
        x = sp_ / 2 if row % 2 else 0.0
        while x < N + sp_:
            d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=255)
            x += sp_
        y += sp_ * 0.866
        row += 1
    return m


HALF = None


def shade_edges(img, m, base, up, right, down, left, depth=4.0):
    """Shadow band along exposed bottom/right, a halftone strip inside it, a warm rim on exposed left."""
    global HALF
    if HALF is None:
        HALF = halftone()
    tn = ink.tones(base)
    sh = union(edge_band(m, depth * K, False, right, down, False), blank())
    fill(img, sh, tn["shade"])
    deep = edge_band(m, depth * 0.35 * K, False, right, down, False)
    fill(img, deep, tn["deep"])
    strip = ImageChops.subtract(edge_band(m, depth * 1.9 * K, False, right, down, False), sh)
    fill(img, ImageChops.multiply(strip, HALF), tn["shade"])
    if left:
        rim = ImageChops.subtract(edge_band(m, 1.2 * K, False, False, False, left), sh)
        fill(img, rim, tn["rim"])


def ink_edges(img, m, up, right, down, left, w=1.6):
    ring = edge_band(m, w * K, up, right, down, left)
    fill(img, ring, INK)
    if down:  # heavier along the bottom
        fill(img, edge_band(m, (w + 0.8) * K, False, False, True, False), INK)


def wave_edge(x, amp, seed, period=T):
    """A wobble that is 0 at x=0 and x=T, so neighbouring tiles meet."""
    rng = random.Random(seed)
    a, b = rng.uniform(0.4, 1.0), rng.uniform(0.2, 0.6)
    return amp * (a * math.sin(math.pi * x / period) * math.sin(2 * math.pi * x / period + 0.6) +
                  b * math.sin(3 * math.pi * x / period))


def finish(img):
    return img.resize((T * OUT, T * OUT), Image.LANCZOS)


# ---------------------------------------------------------------- materials (tile-periodic textures)

def texture(img, m, kind, base, seed):
    rng = random.Random(seed)
    dark = mix(base, SHADOW, 0.35)
    light = mix(base, "#fff1c8", 0.25)
    lay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    if kind in ("dirt", "snowdirt", "sand"):
        for _ in range(7 if kind != "sand" else 10):
            x, y = rng.uniform(4, 28), rng.uniform(5, 28)
            r = rng.uniform(0.6, 1.5) if kind != "sand" else rng.uniform(0.25, 0.5)
            stroke(lay, [(x, y), (x + r * 0.4, y + r * 0.2)], r * 1.6, dark if rng.random() < 0.6 else light)
        if kind == "dirt":
            for _ in range(3):
                x, y = rng.uniform(5, 26), rng.uniform(8, 26)
                stroke(lay, [(x, y), (x + 2.6, y + rng.uniform(-0.6, 0.6))], 0.35, dark, 0.15)
        if kind == "sand":
            for y in (10, 20):
                pts = [(x, y + math.sin(x * math.tau / 16 + y) * 0.8) for x in np.linspace(0, T, 17)]
                stroke(lay, pts, 0.35, light)
    elif kind in ("castle", "sandstone"):
        mortar = mix(base, "#1f1420", 0.45)
        for row in range(4):
            y = row * 8
            stroke(lay, [(0, y), (T, y)], 0.5, mortar)
            for x in ((8, 24) if row % 2 else (0, 16)):
                stroke(lay, [(x, y), (x, y + 8)], 0.5, mortar)
            stroke(lay, [(2, y + 1.4), (6, y + 1.4)], 0.4, light)
    elif kind in ("planks",):
        for y in (0, 8, 16, 24):
            stroke(lay, [(0, y), (T, y)], 0.6, mix(base, "#1f1420", 0.5))
            jx = (y * 7) % 24 + 4
            stroke(lay, [(jx, y), (jx, y + 8)], 0.45, mix(base, "#1f1420", 0.5))
            stroke(lay, [(jx + 4, y + 4), (jx + 9, y + 4.4)], 0.3, dark)
            ImageDraw.Draw(lay).ellipse(((jx - 2) * K, (y + 3.6) * K, (jx - 1.2) * K, (y + 4.4) * K), fill=INK + (255,))
    elif kind == "redrock":
        for y in (6, 14, 23):
            pts = [(x, y + math.sin(x * math.tau / T + y) * 1.2) for x in np.linspace(0, T, 17)]
            stroke(lay, pts, 0.5, dark)
            stroke(lay, [(p[0], p[1] + 1.0) for p in pts], 0.35, light)
    elif kind == "alienrock":
        for _ in range(4):
            x, y = rng.uniform(5, 27), rng.uniform(6, 27)
            ImageDraw.Draw(lay).ellipse(((x - 1.2) * K, (y - 1.2) * K, (x + 1.2) * K, (y + 1.2) * K),
                                        fill=rgb("#7aff5a") + (150,))
            stroke(lay, [(x - 2, y + 2), (x + 2, y + 2.4)], 0.3, dark)
    elif kind == "stone":
        for (cx, cy) in ((8, 8), (24, 8), (16, 24), (0, 24), (32, 24)):
            rr = rng.uniform(5.2, 6.4)
            d = ImageDraw.Draw(lay)
            d.ellipse(((cx - rr) * K, (cy - rr * 0.8) * K, (cx + rr) * K, (cy + rr * 0.8) * K),
                      outline=tuple(mix(base, "#1f1420", 0.5)) + (255,), width=int(0.5 * K))
            stroke(lay, [(cx - rr * 0.5, cy - rr * 0.4), (cx - rr * 0.1, cy - rr * 0.55)], 0.5, light)
    elif kind == "crystal":
        for (x0, y0, x1, y1) in ((0, 10, 14, 0), (14, 0, 32, 14), (0, 22, 18, 32), (18, 32, 32, 20), (8, 16, 24, 16)):
            stroke(lay, [(x0, y0), (x1, y1)], 0.45, light)
        for _ in range(2):
            x, y = rng.uniform(6, 26), rng.uniform(6, 26)
            stroke(lay, [(x, y), (x + 0.4, y - 0.4)], 0.9, rgb("#e8f8ff"))
    elif kind == "ice":
        for (x0, y0, n) in ((5, 6, 9), (18, 17, 6)):
            stroke(lay, [(x0, y0), (x0 + n, y0 + n)], 0.6, rgb("#ffffff"))
    elif kind == "metal":
        d = ImageDraw.Draw(lay)
        d.rectangle((1 * K, 1 * K, 31 * K - 1, 31 * K - 1), outline=tuple(dark) + (255,), width=int(0.5 * K))
        for x, y in ((3.4, 3.4), (28.6, 3.4), (3.4, 28.6), (28.6, 28.6)):
            d.ellipse(((x - 0.9) * K, (y - 0.9) * K, (x + 0.9) * K, (y + 0.9) * K), fill=tuple(light) + (255,))
        stroke(lay, [(6, 16), (26, 16)], 0.4, dark)
    elif kind == "wallpaper":
        for x in (4, 12, 20, 28):
            stroke(lay, [(x, 0), (x, T)], 0.8, mix(base, "#b08a50", 0.25))
        for x, y in ((8, 8), (24, 8), (8, 24), (24, 24)):
            stroke(lay, [(x - 1.2, y), (x, y - 1.6), (x + 1.2, y), (x, y + 1.6), (x - 1.2, y)], 0.4, mix(base, "#b08a50", 0.4))
    img.alpha_composite(_masked(lay, m))


# ---------------------------------------------------------------- terrain

def terrain(th, kind, base, cover, cover_c, mask, seed, alt=False):
    up, right, down, left = (mask & 1) == 0, (mask & 2) == 0, (mask & 4) == 0, (mask & 8) == 0
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    m = blank(255)
    d = ImageDraw.Draw(m)
    R = 6.0 * K
    for cx, cy, on in ((0, 0, up and left), (N, 0, up and right), (0, N, down and left), (N, N, down and right)):
        if on:  # round the exposed outer corner
            d.rectangle((cx - R if cx else 0, cy - R if cy else 0, cx + R if not cx else N, cy + R if not cy else N), fill=0)
            ox, oy = (R if not cx else N - R), (R if not cy else N - R)
            d.ellipse((ox - R, oy - R, ox + R, oy + R), fill=255)
    if down:  # a slight hand-drawn wobble on an exposed bottom edge
        pts = [(x, T - 0.6 + wave_edge(x, 0.7, seed)) for x in np.linspace(0, T, 33)]
        cut = poly_mask(pts + [(T, T + 1), (0, T + 1)])
        m = ImageChops.subtract(m, cut)
    fill(img, m, base)
    texture(img, m, kind, base, seed)
    shade_edges(img, m, base, up, right, down, left)
    if up and cover != "none":
        cover_band(img, m, cover, cover_c, left, right, seed)
    ink_edges(img, m, up, right, down, left)
    return finish(img)


def cover_band(img, m, cover, c, left_open, right_open, seed):
    """The top skin: drawn in the top ~6 units, hanging blades/drips below it."""
    rng = random.Random(seed + 7)
    depth = {"grass": 4.6, "snow": 5.4, "carpet": 4.0, "sand": 3.6, "slime": 4.4, "rim": 2.4}.get(cover, 4.0)
    pts = [(x, depth + wave_edge(x, 0.8, seed + 3)) for x in np.linspace(0, T, 33)]
    band = ImageChops.multiply(poly_mask([(0, -1), (T, -1)] + pts[::-1]), m)
    drips = blank()
    dd = ImageDraw.Draw(drips)
    if cover in ("grass", "snow", "slime"):
        xs = [4, 9.5, 15, 21, 26.5] if cover == "grass" else [6, 14, 23]
        for x in xs:
            x += rng.uniform(-1.2, 1.2)
            h = rng.uniform(1.6, 3.4)
            y0 = depth + wave_edge(x, 0.8, seed + 3)
            if cover == "grass":
                dd.polygon([((x - 1.0) * K, y0 * K), ((x + 1.0) * K, y0 * K), ((x + 0.2) * K, (y0 + h) * K)], fill=255)
            else:
                r = rng.uniform(0.8, 1.3)
                dd.rectangle(((x - r * 0.7) * K, y0 * K, (x + r * 0.7) * K, (y0 + h) * K), fill=255)
                dd.ellipse(((x - r) * K, (y0 + h - r) * K, (x + r) * K, (y0 + h + r) * K), fill=255)
    band = union(band, ImageChops.multiply(drips, m))
    tn = ink.tones(c)
    fill(img, band, c)
    if cover == "carpet":
        stroke(img, [(0, depth - 0.8), (T, depth - 0.8)], 0.6, rgb("#e6b93c"))
    if cover == "slime":
        img.alpha_composite(_masked(Image.new("RGBA", img.size, rgb("#c8ff8a") + (90,)), band.filter(ImageFilter.GaussianBlur(K))))
    hi = poly_mask([(0, -1), (T, -1)] + [(x, 1.4 + wave_edge(x, 0.4, seed + 5)) for x in np.linspace(T, 0, 17)])
    fill(img, ImageChops.multiply(hi, band), tn["rim"])
    low = ImageChops.subtract(band, erode_sides(band, 1.0 * K, False, False, True, False))
    fill(img, low, tn["shade"])
    # ink line under the cover, so it reads as its own layer
    edge = ImageChops.subtract(band, erode_sides(band, 0.6 * K, False, False, True, False))
    fill(img, ImageChops.subtract(edge, ImageChops.subtract(edge, m)), mix(INK, c, 0.25))


def slope(th, rising_right):
    kind = th["_ground"]
    base, cover_c = hx(th["fill"]), hx(th["cover_c"])
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    tri = poly_mask([(0, T), (T, 0), (T, T)] if rising_right else [(0, 0), (T, T), (0, T)])
    fill(img, tri, base)
    texture(img, tri, kind, base, 99)
    d = 4.6
    skin = poly_mask([(0, T), (T, 0), (T, d), (d, T)] if rising_right else [(0, 0), (T, T), (T - d, T), (0, d)])
    skin = ImageChops.multiply(skin, tri)
    fill(img, skin, cover_c)
    tn = ink.tones(cover_c)
    fill(img, ImageChops.multiply(poly_mask([(0, T), (T, 0), (T, 1.4), (1.4, T)] if rising_right else
                                            [(0, 0), (T, T), (T - 1.4, T), (0, 1.4)]), tri), tn["rim"])
    a, b = ((0, T), (T, 0)) if rising_right else ((0, 0), (T, T))
    stroke(img, [a, b], 1.6, INK)
    return finish(img)


# ---------------------------------------------------------------- flat pieces (ledges, platforms, half blocks)

def strip_piece(base, top_c, part, height, seed, cracked=False, rivets=False, cover_h=3.0):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    l, r = part in ("L", "S"), part in ("R", "S")
    x0, x1 = (1.4 if l else 0), (T - 1.4 if r else T)
    m = rect_mask(x0, 0.6, x1, height)
    if l or r:
        d = ImageDraw.Draw(m)
        rr = 2.4 * K
        if l:
            d.rectangle((0, 0, x0 * K + rr, height * K), fill=0)
            d.rounded_rectangle((x0 * K, 0.6 * K, x0 * K + 2 * rr, height * K), radius=rr, fill=255)
        if r:
            d.rectangle((x1 * K - rr, 0, N, height * K), fill=0)
            d.rounded_rectangle((x1 * K - 2 * rr, 0.6 * K, x1 * K, height * K), radius=rr, fill=255)
    fill(img, m, base)
    dark = mix(base, SHADOW, 0.4)
    for x in range(4, T, 8):
        stroke(img, [(x, cover_h + 1.0), (x, height - 1.4)], 0.4, dark)
    if top_c is not None:
        fill(img, ImageChops.multiply(rect_mask(0, 0, T, cover_h), m), top_c)
        fill(img, ImageChops.multiply(rect_mask(0, 0, T, 1.0), m), ink.tones(top_c)["rim"])
    sh = ImageChops.multiply(rect_mask(0, height - 2.2, T, height), m)
    fill(img, sh, ink.tones(base)["shade"])
    if rivets:
        for x in range(5, T, 10):
            ImageDraw.Draw(img).ellipse(((x - 0.8) * K, (height / 2 - 0.8) * K, (x + 0.8) * K, (height / 2 + 0.8) * K),
                                        fill=rgb(mix(base, "#fff1c8", 0.4)) + (255,))
    if cracked:
        stroke(img, [(10, 2), (13, 6), (12, 9)], 0.45, mix(base, "#1f1420", 0.6))
        stroke(img, [(22, 2), (19, 7)], 0.45, mix(base, "#1f1420", 0.6))
    ink_edges(img, m, True, r, True, l, w=1.2)
    return finish(img)


def half(th, part, cover):
    """Top half of a terrain tile (crawl spaces), with an inked underside."""
    l, r = part in ("L", "S"), part in ("R", "S")
    mask = 4 | (0 if r else 2) | (0 if l else 8) | (0 if cover else 1)
    full = terrain(th, th["_ground"], hx(th["fill"]), th["cover"], hx(th["cover_c"]), mask, 601 + "LMRS".index(part))
    out = Image.new("RGBA", full.size, (0, 0, 0, 0))
    hh = full.height // 2
    out.paste(full.crop((0, 0, full.width, hh)), (0, 0))
    # bottom edge of the half: ink + shadow
    d = ImageDraw.Draw(out)
    d.rectangle((0, hh - 6, full.width, hh - 4), fill=rgb(mix(hx(th["fill"]), SHADOW, 0.55)) + (255,))
    d.rectangle((0, hh - 4, full.width, hh - 1), fill=INK + (255,))
    return out


# ---------------------------------------------------------------- liquids, spikes, belts

def liquid(th, surface, phase, water=False):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    if water:
        c, hi, a = (54, 132, 226), (214, 242, 255), 150
    else:
        c, hi = hx(th["liquid"]), hx(th["liquid_hi"])
        a = th["liquid"][3] if len(th["liquid"]) > 3 else 255
    top = 0.0
    if surface:
        amp, base_y, per = (1.5, 4.0, 1) if water else (2.0, 5.0, 2)
        pts = [(x, base_y + amp * math.sin(x / T * math.tau * per + phase)) for x in np.linspace(0, T, 65)]
        m = poly_mask(pts + [(T, T), (0, T)])
        top = base_y + 2
    else:
        m = blank(255)
    fill(img, m, c, a)
    deep = ImageChops.multiply(rect_mask(0, 18, T, T), m)
    fill(img, deep, mix(c, SHADOW, 0.25), int(a * 0.5))
    rng = random.Random(int(phase * 10) + (1 if surface else 2) + (10 if water else 0))
    for _ in range(3):
        x, y = rng.uniform(3, 25), rng.uniform(top + 3, T - 3)
        stroke(img, [(x, y), (x + 3.4, y)], 0.5, hi)
    if surface:
        stroke(img, pts, 0.9, hi)
        if not water:
            stroke(img, [(p[0], p[1] - 0.7) for p in pts], 0.5, mix(INK, c, 0.4))
    return finish(img)


def spikes(th):
    s = Sprite(T, T, outer_ink=0.9, inner_ink=0.5)
    c = hx(th["spike"])
    base = s.mask(lambda d: d.rectangle((0, (T - 6) * s.k, T * s.k, T * s.k), fill=255))
    s.part(base, mix(c, SHADOW, 0.45), halftone=False)
    for i in range(4):
        x = i * 8
        s.part(s.poly([(x + 0.6, T - 6), (x + 4, 9.4 + (i % 2)), (x + 7.4, T - 6)]), c, depth=0.35)
    return s.image()


def conveyor(th, right, frame):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    belt, body = rgb("#3b3f4a"), rgb("#7a808c")
    m = rect_mask(0, 1, T, T - 1)
    fill(img, m, body)
    fill(img, rect_mask(0, 1, T, 7.6), belt)
    fill(img, rect_mask(0, T - 7, T, T - 1), belt)
    step = frame * 2 * (1 if right else -1)
    for x in range(-8, T + 8, 6):
        stroke(img, [(x + step, 3.4), (x + step + 2.4, 3.4)], 1.2, mix(belt, "#fff1c8", 0.4))
        stroke(img, [(x - step, T - 4.0), (x - step + 2.0, T - 4.0)], 1.0, mix(belt, "#fff1c8", 0.3))
    for cx in (6, 16, 26):
        d = ImageDraw.Draw(img)
        d.ellipse(((cx - 5) * K, 11 * K, (cx + 5) * K, 21 * K), fill=rgb("#b8bdc8") + (255,), outline=INK + (255,),
                  width=int(0.6 * K))
        a = frame * 0.7 * (1 if right else -1)
        stroke(img, [(cx + math.cos(a) * 3.4, 16 + math.sin(a) * 3.4), (cx - math.cos(a) * 3.4, 16 - math.sin(a) * 3.4)],
               0.6, rgb("#4a4f66"))
    for k in (0, 1):
        x = 8 + k * 12
        pts = [(x + 2, 11), (x + 6, 16), (x + 2, 21)] if right else [(x + 6, 11), (x + 2, 16), (x + 6, 21)]
        fill(img, poly_mask(pts), rgb("#ffcf3a"))
    stroke(img, [(0, 1), (T, 1)], 1.2, INK)
    stroke(img, [(0, T - 1), (T, T - 1)], 1.4, INK)
    return finish(img)


# ---------------------------------------------------------------- block objects (inked sprites)

def _block(base, deco=None, inset=1.6):
    s = Sprite(T, T, outer_ink=1.1, inner_ink=0.55)
    m = s.mask(lambda d: d.rounded_rectangle((inset * s.k, inset * s.k, (T - inset) * s.k, (T - inset - 0.4) * s.k),
                                             radius=3.4 * s.k, fill=255))
    s.part(m, base, depth=0.18)
    if deco:
        deco(s)
    return s.image()


def rune_crate(frame):  # was the "?" block
    def deco(s):
        for y in (10.6, 21.4):
            s.stroke([(4, y), (28, y)], 0.5, 0.5, mix("#a8743a", "#1f1420", 0.5))
        for x, y in ((5.2, 5.2), (26.8, 5.2), (5.2, 26.4), (26.8, 26.4)):
            s.part(s.blob(x, y, 1.2, 1.2, seed=int(x + y)), "#5a6078", **DET)
        s.glow(16, 16, 20 if frame == 0 else 15, "#7fe0ff", 0.55 if frame == 0 else 0.4)
        s.part(s.poly([(16, 6.6), (25.4, 16), (16, 25.4), (6.6, 16)]), "#2a3a5a", **SOFT)
        s.part(s.blob(16, 16, 5.4, 3.0, seed=3), "#7fe0ff", **DET)
        s.part(s.blob(16, 16, 1.8, 2.3, seed=4), "#1f1420", **DET)
        if frame == 1:
            s.part(s.blob(14.6, 14.8, 0.8, 0.8, seed=5), "#ffffff", **DET)
    return _block("#a8743a", deco)


def used_crate():
    def deco(s):
        line = "#2a1a14"
        s.stroke([(7, 7), (12, 14), (10, 21)], 0.6, 0.4, line)
        s.stroke([(23, 6), (19, 13)], 0.6, 0.4, line)
        for y in (10.6, 21.4):
            s.stroke([(4, y), (28, y)], 0.5, 0.5, mix("#5a4a40", "#1f1420", 0.5))
    return _block("#5a4a40", deco)


def stones(th):  # was the brick block
    c = hx(th["brick"])
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    fill(img, blank(255), mix(c, "#1f1420", 0.55))
    rng = random.Random(7)
    for row in range(4):
        y0 = row * 8
        xs = (0, 16, 32) if row % 2 == 0 else (-8, 8, 24, 40)
        for a, b in zip(xs, xs[1:]):
            m = blank()
            ImageDraw.Draw(m).rounded_rectangle(((a + 0.7) * K, (y0 + 0.7) * K, (b - 0.7) * K, (y0 + 7.3) * K),
                                                radius=1.6 * K, fill=255)
            col = mix(c, "#fff1c8", rng.uniform(-0.05, 0.1)) if rng.random() < 0.5 else c
            fill(img, m, col)
            fill(img, ImageChops.subtract(m, erode_sides(m, 1.2 * K, False, True, True, False)), ink.tones(c)["shade"])
            fill(img, ImageChops.multiply(m, rect_mask(a, y0 + 0.7, b, y0 + 1.6)), ink.tones(c)["rim"])
    for e in ((0, 0, T, 0), (0, T, T, T), (0, 0, 0, T), (T, 0, T, T)):
        stroke(img, [(e[0], e[1]), (e[2], e[3])], 1.6, INK)
    return finish(img)


def ice_block():
    def deco(s):
        s.stroke([(7, 7), (15, 15)], 0.7, 0.7, "#ffffff")
        s.stroke([(18, 19), (23, 24)], 0.7, 0.7, "#e6fbff")
    return _block("#8fd8f2", deco)


def bounce_block():
    def deco(s):
        for y in (9, 17):
            s.stroke([(9, y + 6), (16, y), (23, y + 6)], 1.2, 1.2, "#ffffff")
        s.gloss(9, 6.6, 3.0, 1.0)
    return _block("#ff6fae", deco)


def crumble_block(stage):
    def deco(s):
        line = "#4a3015"
        for pts in (((6, 4), (11, 12), (9, 19)), ((22, 3), (19, 10), (24, 16))):
            s.stroke(list(pts), 0.6, 0.4, line)
        if stage == 1:
            for pts in (((9, 19), (14, 27)), ((24, 16), (21, 26)), ((11, 12), (19, 10)), ((3, 22), (9, 19))):
                s.stroke(list(pts), 0.6, 0.4, line)
    return _block("#c79a5b", deco, inset=1.6 if stage == 0 else 2.6)


def gate():
    s = Sprite(T, T, outer_ink=0.9, inner_ink=0.5)
    s.part(s.mask(lambda d: d.rectangle((2 * s.k, 0, (T - 2) * s.k, T * s.k), fill=255)), "#2a2d34", alpha=170,
           ink=False, outline=False, halftone=False, rim=False)
    for x in range(5, T - 4, 6):
        s.part(s.mask(lambda d, x=x: d.rectangle((x * s.k, 0, (x + 2.6) * s.k, T * s.k), fill=255)), "#9aa1ad",
               halftone=False, outline=False)
    for y in (4, T - 7):
        s.part(s.mask(lambda d, y=y: d.rectangle((2 * s.k, y * s.k, (T - 2) * s.k, (y + 3) * s.k), fill=255)), "#5a5f6b",
               halftone=False, outline=False)
    return s.image()


def ladder(th):
    s = Sprite(T, T, outer_ink=0.8, inner_ink=0.5)
    wood = hx(th["ledge"])
    for x in (5, 24):
        s.part(s.mask(lambda d, x=x: d.rectangle((x * s.k, 0, (x + 3.2) * s.k, T * s.k), fill=255)), wood,
               halftone=False, outline=False)
    for y in (3, 11, 19, 27):
        s.part(s.mask(lambda d, y=y: d.rounded_rectangle((7.4 * s.k, y * s.k, 24.6 * s.k, (y + 2.8) * s.k),
                                                         radius=1.0 * s.k, fill=255)), mix(wood, "#fff1c8", 0.1),
               halftone=False, outline=False)
    return s.image()


def conduit(th, part):  # was the pipe: now a hollow, mossy log standing on end
    c = mix(hx(th["pipe"]), "#6a4a34", 0.72)
    moss = mix(hx(th["cover_c"]), "#4f7a3a", 0.3)
    left, top = part.endswith("L"), part.startswith("T")
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    x0, x1 = (2.4, T) if left else (0, T - 2.4)
    rim_y = 7.0 if top else 0.0
    if top:  # jagged broken top edge, different on each half
        jag = [(0, 4.0), (5, 1.6), (9, 4.6), (14, 2.0), (20, 5.0), (25, 2.4), (32, 4.2)] if left else               [(0, 4.2), (6, 1.8), (11, 4.8), (17, 2.6), (22, 5.2), (27, 2.2), (32, 4.0)]
        body = poly_mask(jag + [(T, T), (0, T)])
        side = rect_mask(x0, 0, x1, T)
        m = ImageChops.multiply(body, side)
    else:
        m = rect_mask(x0, 0, x1, T)
    fill(img, m, c)
    tn = ink.tones(c)
    groove = mix(c, "#1f1420", 0.5)
    rng = random.Random(1 if left else 2)
    for x in ((7, 13, 20, 27) if left else (5, 12, 18, 24)):  # bark grooves, wavy, tile-periodic vertically
        pts = [(x + math.sin(y / T * math.tau + x) * 0.8, y) for y in np.linspace(rim_y, T, 9)]
        stroke(img, pts, 0.5, groove)
    if not top:
        kx, ky = (16, 18) if left else (14, 14)
        ImageDraw.Draw(img).ellipse(((kx - 1.6) * K, (ky - 2.2) * K, (kx + 1.6) * K, (ky + 2.2) * K),
                                    fill=tuple(groove) + (255,))
    if left:
        fill(img, ImageChops.multiply(rect_mask(x0, 0, x0 + 3, T), m), tn["rim"])
    else:
        fill(img, ImageChops.multiply(rect_mask(x1 - 6, 0, x1, T), m), tn["shade"])
        fill(img, ImageChops.multiply(ImageChops.multiply(rect_mask(x1 - 9, 0, x1 - 6, T), halftone()), m), tn["shade"])
    if top:  # the dark hollow and a moss cap
        hollow = poly_mask([(6 if left else 0, 6.0), (T, 6.0), (T, 9.4), (6 if left else 0, 9.4)] if left else
                           [(0, 6.0), (T - 6, 6.0), (T - 6, 9.4), (0, 9.4)])
        fill(img, ImageChops.multiply(hollow, m), rgb("#120a14"))
        mossm = ImageChops.multiply(poly_mask([(0, 0), (T, 0), (T, 5.6), (0, 5.6)]), m)
        fill(img, mossm, moss)
        for x in ((8, 18, 27) if left else (4, 14, 23)):
            fill(img, ImageChops.multiply(poly_mask([(x - 1.2, 5.0), (x + 1.2, 5.0), (x, 8.6)]), m), moss)
    side_ring = edge_band(m, 1.4 * K, top, not left, False, left)
    fill(img, side_ring, INK)
    return finish(img)


# ---------------------------------------------------------------- decor (8 per theme; 6,7 hang from the top)

def decor(theme, th, i):
    s = Sprite(T, T, outer_ink=0.9, inner_ink=0.5)
    g = 31.2  # ground line
    o = theme
    if o == "meadow":
        [_flower, _tuft, _bush, _rock, _toadstools, _stump, _roots, _vine][i](s, g)
    elif o == "cave":
        [_crystals, _glowshrooms, _stalagmite, _pebbles, _bones, _lantern_post, _stalactite, _drip_crystals][i](s, g)
    elif o == "snow":
        [_pine, _snow_mound, _ice_crystal, _snow_rock, _tiny_snowman, _fence_post, _icicles, _snow_overhang][i](s, g)
    elif o == "castle":
        [_torch, _barrel, _crate, _candles, _skulls, _banner_pole, _chain, _hanging_banner][i](s, g)
    elif o == "haunt":
        [_tombstone, _jack, _dead_tree, _grave_cross, _crooked_fence, _ghost_shrooms, _cobweb, _dead_vine][i](s, g)
    elif o == "manor":
        [_candelabra, _armchair, _clock, _vase, _bookshelf, _portrait, _chandelier, _cobweb_corner][i](s, g)
    elif o == "west":
        [_saguaro, _weed_ball, _cow_skull, _wagon_wheel, _barrel, _poster_post, _hanging_lantern, _bunting][i](s, g)
    elif o == "pirate":
        [_palm, _chest, _anchor, _barrel, _flag_pole, _shells, _rope_lantern, _net][i](s, g)
    elif o == "desert":
        [_obelisk, _urn, _date_palm, _scarab_statue, _pillar, _bleached_bones, _glyph_banner, _fire_bowl][i](s, g)
    else:
        [_alien_crystals, _alien_shroom, _beacon, _probe, _tentacle_plant, _slime_pod, _glow_vine, _orb][i](s, g)
    return s.image()


GREEN, LEAF, BARK, STONE = "#3f8a3a", "#5fae44", "#6a4a34", "#8d8f96"


def _flower(s, g):
    s.part(s.tube([(16, g), (16, 20)], 0.9), GREEN, **SOFT)
    s.part(s.blob(14.4, 25, 1.6, 0.8, seed=1, rot=0.5), LEAF, **SOFT)
    for dx, dy in ((0, -2.6), (2.6, 0), (0, 2.6), (-2.6, 0)):
        s.part(s.blob(16 + dx, 17 + dy, 2.0, 2.0, seed=2), "#ff7ab8", **SOFT)
    s.part(s.blob(16, 17, 1.4, 1.4, seed=3), "#ffe14d", **DET)


def _tuft(s, g):
    for x, h in ((9, 7), (12, 11), (15, 8), (18, 12), (21, 9), (24, 6)):
        s.part(s.poly([(x - 1.0, g), (x + 1.0, g), (x + (x % 3 - 1), g - h)]), LEAF, **SOFT)


def _bush(s, g):
    s.part(union(s.blob(10, 25, 7, 6, seed=4), s.blob(20, 23, 9, 8, seed=5), s.blob(26, 27, 5, 4, seed=6),
                 s.blob(16, g - 1.4, 13, 1.6, seed=7, flat_bottom=g)), "#3d9a33")
    for x, y in ((13, 20), (22, 18), (8, 24)):
        s.part(s.blob(x, y, 0.9, 0.9, seed=x), "#c8384a", **DET)


def _rock(s, g):
    s.part(s.blob(16, g - 4, 9, 4.4, seed=8, flat_bottom=g), STONE)
    s.stroke([(12, g - 6), (15, g - 4)], 0.4, 0.3, "#4a4c56")


def _toadstools(s, g):  # (was a red spotted mushroom)
    for x, h, r, c in ((12, 9, 5.0, "#8a5a7a"), (21, 6, 3.6, "#6a4a6a")):
        s.part(s.tube([(x, g), (x, g - h)], 2.0, 1.6), "#e6d8c0", **SOFT)
        s.part(s.blob(x, g - h, r, r * 0.6, seed=x, flat_bottom=g - h + 0.6), c)
        s.part(s.blob(x - r * 0.4, g - h - r * 0.25, r * 0.22, r * 0.15, seed=1), "#e6c898", **DET)


def _stump(s, g):
    s.part(s.blob(16, g - 4, 7, 4.6, seed=9, flat_bottom=g), BARK)
    s.part(s.blob(16, g - 8.2, 6.4, 1.6, seed=10), "#c8a07a")
    s.stroke([(13, g - 8.2), (16, g - 7.8), (19, g - 8.2)], 0.35, 0.25, "#8a5a34")


def _roots(s, g):
    for x in (9, 14, 19, 24):
        s.part(s.tube([(x, 0), (x + 1, 4), (x - 0.6, 7 + x % 3)], 1.4, 0.4), BARK, **SOFT)


def _vine(s, g):
    s.part(s.tube([(18, 0), (17, 6), (19, 12), (17.6, 17)], 1.0, 0.6), GREEN, **SOFT)
    for y in (5, 10, 15):
        s.part(s.blob(19.6 if y % 2 else 15.8, y, 1.6, 0.8, seed=y), LEAF, **SOFT)


def _crystals(s, g):
    for x, h, c in ((12, 9, "#a0d0ff"), (16, 14, "#c0e0ff"), (21, 10, "#80c0ff")):
        s.part(s.poly([(x - 2, g), (x, g - h), (x + 2, g)]), c)
    s.glow(16, g - 6, 10, "#7fe0ff", 0.35)


def _glowshrooms(s, g):
    for x, h in ((11, 6), (17, 9), (22, 5)):
        s.part(s.tube([(x, g), (x, g - h)], 1.2), "#d8d0e8", **SOFT)
        s.part(s.blob(x, g - h, 2.6, 1.4, seed=x), "#7fe0ff")
        s.glow(x, g - h, 5, "#7fe0ff", 0.4)


def _stalagmite(s, g):
    s.part(s.poly([(10, g), (16, g - 16), (22, g)]), "#7d6a92")


def _pebbles(s, g):
    for x, r in ((10, 2.0), (15, 2.6), (21, 1.8)):
        s.part(s.blob(x, g - r * 0.6, r, r * 0.7, seed=x, flat_bottom=g), "#8a7a9a")


def _bones(s, g):
    s.part(s.tube([(8, g - 1.6), (20, g - 3)], 1.4), "#ece4d4", **SOFT)
    s.part(s.blob(23, g - 3.4, 3.2, 2.8, seed=11), "#ece4d4")
    s.part(s.blob(22, g - 3.6, 0.7, 0.8, seed=12), "#1f1420", **DET)
    s.part(s.blob(24.2, g - 3.6, 0.7, 0.8, seed=13), "#1f1420", **DET)


def _lantern_post(s, g):
    s.part(s.tube([(16, g), (16, 10)], 1.4), BARK, **SOFT)
    s.part(s.blob(16, 9, 2.4, 3.0, seed=14), "#5a6078")
    s.glow(16, 9, 10, "#ffd23a", 0.6)
    s.part(s.blob(16, 9.4, 1.2, 1.6, seed=15), "#fff1c8", **DET)


def _stalactite(s, g):
    s.part(s.poly([(10, 0), (22, 0), (16, 16)]), "#7d6a92")


def _drip_crystals(s, g):
    for x, h in ((12, 8), (17, 12), (21, 7)):
        s.part(s.poly([(x - 1.6, 0), (x + 1.6, 0), (x, h)]), "#a0d0ff")
    s.glow(17, 6, 8, "#7fe0ff", 0.3)


def _pine(s, g):
    s.part(s.tube([(16, g), (16, g - 4)], 2.0), BARK, **SOFT)
    for y, w in ((g - 5, 9), (g - 11, 7), (g - 16, 5)):
        s.part(s.poly([(16 - w, y), (16, y - 7), (16 + w, y)]), "#2f6a4a")
        s.part(s.poly([(16 - w * 0.6, y - 2.4), (16, y - 7), (16 + w * 0.5, y - 2.8)]), "#f4f9ff", **SOFT)


def _snow_mound(s, g):
    s.part(s.blob(16, g - 3, 11, 3.4, seed=16, flat_bottom=g), "#f4f9ff")


def _ice_crystal(s, g):
    s.part(s.poly([(13, g), (16, g - 13), (19, g)]), "#9fe3f5")
    s.part(s.poly([(10, g), (12, g - 7), (14, g)]), "#bff0ff")


def _snow_rock(s, g):
    s.part(s.blob(16, g - 4, 9, 4.4, seed=17, flat_bottom=g), "#6d7f99")
    s.part(s.blob(15, g - 7.4, 7, 1.8, seed=18), "#f4f9ff", **SOFT)


def _tiny_snowman(s, g):
    s.part(s.blob(16, g - 4, 4.6, 4.0, seed=19, flat_bottom=g), "#f4f9ff")
    s.part(s.blob(16, g - 10, 3.2, 3.0, seed=20), "#f4f9ff")
    s.eye(15, g - 10.6, 0.5, 0.6)
    s.eye(17.4, g - 10.6, 0.5, 0.6)
    s.part(s.poly([(16, g - 9.6), (19, g - 9.2), (16, g - 9.0)]), "#f28a2a", **SOFT)


def _fence_post(s, g):
    s.part(s.tube([(16, g), (16, g - 12)], 2.6), BARK, **SOFT)
    s.part(s.blob(16, g - 12.6, 2.2, 1.2, seed=21), "#f4f9ff", **SOFT)


def _icicles(s, g):
    for x, h in ((9, 6), (13, 10), (17, 7), (21, 12), (25, 5)):
        s.part(s.poly([(x - 1.6, 0), (x + 1.6, 0), (x, h)]), "#bff0ff")


def _snow_overhang(s, g):
    s.part(s.blob(16, 0.6, 14, 3.2, seed=22), "#f4f9ff")
    for x in (8, 15, 22):
        s.part(s.drop(x, 2.0, 1.6, 3.0, seed=x), "#f4f9ff")


def _torch(s, g):
    s.part(s.tube([(16, g), (16, 14)], 1.6), BARK, **SOFT)
    s.part(s.blob(16, 13, 2.4, 1.4, seed=23), "#5a6078")
    s.glow(16, 9, 10, "#ff9a2a", 0.6)
    s.part(s.poly([(13.6, 12.6), (16, 5), (18.4, 12.6)]), "#ff8a2a", ink=False, halftone=False)
    s.part(s.poly([(14.8, 12.6), (16, 8.4), (17.2, 12.6)]), "#ffd23a", **DET)


def _barrel(s, g):
    s.part(s.blob(16, g - 7, 6.4, 7.4, seed=24, flat_bottom=g), "#8a5a34")
    for y in (g - 11, g - 4):
        s.stroke([(10.4, y), (21.6, y)], 0.8, 0.8, "#4a4f66")


def _crate(s, g):
    s.part(s.poly([(9, g), (9, g - 13), (23, g - 13), (23, g)]), "#a8743a")
    s.stroke([(9.6, g - 12.4), (22.4, g - 0.6)], 0.6, 0.6, "#6a4a34")


def _candles(s, g):
    for x, h in ((11, 6), (15, 9), (20, 5)):
        s.part(s.tube([(x, g), (x, g - h)], 2.0), "#ece4d4", **SOFT)
        s.part(s.drop(x - 0.8, g - h, 0.8, 1.6, seed=x), "#ece4d4", **SOFT)
        s.glow(x, g - h - 1.4, 3.4, "#ffd23a", 0.6)
        s.part(s.blob(x, g - h - 1.4, 0.6, 1.0, seed=x + 1), "#ffb43a", **DET)


def _skulls(s, g):
    for x, y in ((12, g - 2.6), (19, g - 2.6), (15.6, g - 6.6)):
        s.part(s.blob(x, y, 3.0, 2.6, seed=int(x * y)), "#ece4d4")
        s.part(s.blob(x - 1.0, y - 0.2, 0.6, 0.7, seed=1), "#1f1420", **DET)
        s.part(s.blob(x + 1.0, y - 0.2, 0.6, 0.7, seed=2), "#1f1420", **DET)


def _banner_pole(s, g):
    s.part(s.tube([(12, g), (12, 6)], 1.2), "#5a6078", **SOFT)
    s.part(s.poly([(12.6, 7), (22, 7), (22, 20), (17.3, 17), (12.6, 20)]), "#6e3a8a", halftone=False)


def _chain(s, g):
    for y in range(0, 16, 3):
        s.part(s.blob(16, y + 1.4, 1.2, 1.7, seed=y), "#7a8296", ink=True, outline=True, halftone=False, shade=False)


def _hanging_banner(s, g):
    s.part(s.tube([(8, 1), (24, 1)], 1.0), "#5a6078", **SOFT)
    s.part(s.poly([(10, 1.4), (22, 1.4), (22, 16), (16, 13), (10, 16)]), "#8e2b3a", halftone=False)
    s.part(s.blob(16, 7, 2.4, 2.4, seed=25), "#e6b93c", **SOFT)


def _tombstone(s, g):
    s.part(s.mask(lambda d: d.rounded_rectangle((10 * s.k, (g - 14) * s.k, 22 * s.k, g * s.k), radius=5 * s.k, fill=255)),
           "#6f7380")
    s.stroke([(13, g - 9), (19, g - 9)], 0.5, 0.5, "#3a3c48")
    s.stroke([(13, g - 6), (17, g - 6)], 0.5, 0.5, "#3a3c48")


def _jack(s, g):
    s.part(s.blob(16, g - 5, 6.6, 5.0, seed=26, flat_bottom=g), "#e8781e")
    s.glow(16, g - 5, 8, "#ffd23a", 0.4)
    for x in (13.4, 18.6):
        s.part(s.poly([(x - 1.4, g - 5), (x, g - 7.4), (x + 1.4, g - 5)]), "#ffd23a", **DET)
    s.part(s.poly([(12.6, g - 3.4), (19.4, g - 3.4), (16, g - 1.6)]), "#ffd23a", **DET)


def _dead_tree(s, g):
    s.part(s.tube([(16, g), (15, g - 12), (17, g - 20)], 2.6, 1.0), "#3e322e", **SOFT)
    s.part(s.tube([(15.4, g - 12), (10, g - 17), (8, g - 16)], 1.2, 0.4), "#3e322e", **SOFT)
    s.part(s.tube([(16.4, g - 16), (21, g - 20), (23, g - 19)], 1.0, 0.4), "#3e322e", **SOFT)


def _grave_cross(s, g):
    s.part(union(s.tube([(16, g), (16, g - 14)], 2.0), s.tube([(11.6, g - 10), (20.4, g - 10)], 2.0)), "#5a4636")


def _crooked_fence(s, g):
    for x, a in ((8, -0.15), (16, 0.1), (24, -0.08)):
        s.part(s.tube([(x, g), (x + a * 10, g - 11)], 2.0), "#4a3f3a", **SOFT)
    s.part(s.tube([(6, g - 7), (26, g - 6)], 1.2), "#4a3f3a", **SOFT)


def _ghost_shrooms(s, g):
    for x, h in ((12, 6), (18, 9)):
        s.part(s.tube([(x, g), (x, g - h)], 1.2), "#d8d0e8", **SOFT)
        s.part(s.blob(x, g - h, 2.6, 1.4, seed=x), "#b8f0d0", alpha=220)
        s.glow(x, g - h, 5, "#b8f0d0", 0.4)


def _cobweb(s, g):
    for a in range(5):
        t = a * math.pi / 8
        s.stroke([(0, 0), (math.cos(t) * 16, math.sin(t) * 16)], 0.35, 0.2, "#d8d0e8")
    for r in (5, 10, 15):
        s.stroke([(r, 0), (r * 0.92, r * 0.38), (r * 0.7, r * 0.7), (r * 0.38, r * 0.92), (0, r)], 0.3, 0.3, "#d8d0e8")


def _dead_vine(s, g):
    s.part(s.tube([(15, 0), (16, 5), (14.6, 10), (15.6, 15)], 0.9, 0.4), "#4a3f3a", **SOFT)


def _candelabra(s, g):
    s.part(s.tube([(16, g), (16, g - 10)], 1.2), "#e6b93c", **SOFT)
    s.part(s.tube([(10, g - 10), (22, g - 10)], 1.0), "#e6b93c", **SOFT)
    for x in (10, 16, 22):
        s.part(s.tube([(x, g - 10), (x, g - 14)], 1.4), "#ece4d4", **SOFT)
        s.glow(x, g - 15.6, 3.4, "#ffd23a", 0.6)
        s.part(s.blob(x, g - 15.6, 0.6, 1.0, seed=x), "#ffb43a", **DET)


def _armchair(s, g):
    s.part(s.mask(lambda d: d.rounded_rectangle((9 * s.k, (g - 14) * s.k, 23 * s.k, (g - 3) * s.k), radius=3 * s.k, fill=255)),
           "#8e2b3a")
    s.part(s.blob(16, g - 5, 8.4, 2.4, seed=27), "#a83a4a")
    for x in (10, 22):
        s.part(s.tube([(x, g - 3), (x, g)], 1.0), "#6a4a34", **SOFT)


def _clock(s, g):
    s.part(s.poly([(12, g), (12, g - 22), (20, g - 22), (20, g)]), "#6a4632")
    s.part(s.blob(16, g - 17, 3.0, 3.0, seed=28), "#ece4d4")
    s.stroke([(16, g - 17), (16, g - 19)], 0.4, 0.3)
    s.stroke([(16, g - 17), (17.4, g - 16.4)], 0.4, 0.3)
    s.part(s.blob(16, g - 7, 1.4, 1.4, seed=29), "#e6b93c", **SOFT)


def _vase(s, g):
    s.part(union(s.blob(16, g - 5, 4.4, 5.0, seed=30, flat_bottom=g), s.tube([(16, g - 9), (16, g - 13)], 2.6)), "#3a5a9a")
    s.stroke([(12.4, g - 5), (19.6, g - 5)], 0.6, 0.6, "#e6b93c")


def _bookshelf(s, g):
    s.part(s.poly([(9, g), (9, g - 14), (23, g - 14), (23, g)]), "#6a4632")
    for row, y in enumerate((g - 12.6, g - 6)):
        for i, c in enumerate(("#8e2b3a", "#3a5a9a", "#4f7a3a", "#e6b93c", "#6e3a8a")):
            x = 10.4 + i * 2.4
            s.part(s.poly([(x, y + 5.0), (x, y + (0.6 if (i + row) % 2 else 1.4)), (x + 2.0, y + (0.6 if (i + row) % 2 else 1.4)),
                           (x + 2.0, y + 5.0)]), c, **DET)


def _portrait(s, g):
    for x0, x1 in ((11, 13), (21, 19)):
        s.part(s.tube([(x0, g), (x1, g - 12)], 0.9), "#6a4632", **SOFT)
    s.part(s.poly([(9, g - 9), (9, g - 22), (23, g - 22), (23, g - 9)]), "#e6b93c")
    s.part(s.poly([(10.6, g - 10.6), (10.6, g - 20.4), (21.4, g - 20.4), (21.4, g - 10.6)]), "#3a2440", **DET)
    s.part(s.blob(16, g - 16, 2.6, 3.0, seed=31), "#8a8296", **DET)
    s.evil_eye(15.0, g - 16.4, 0.5, 0.5, glow=True, slit=False)
    s.evil_eye(17.0, g - 16.4, 0.5, 0.5, glow=True, slit=False)


def _chandelier(s, g):
    s.part(s.tube([(16, 0), (16, 6)], 0.8), "#5a6078", **SOFT)
    s.part(s.blob(16, 8, 8, 1.6, seed=32), "#e6b93c")
    for x in (9, 16, 23):
        s.part(s.tube([(x, 7), (x, 4)], 1.2), "#ece4d4", **SOFT)
        s.glow(x, 2.6, 3.0, "#ffd23a", 0.6)


def _cobweb_corner(s, g):
    _cobweb(s, g)


def _saguaro(s, g):
    s.part(union(s.tube([(16, g), (16, g - 18)], 4.0), s.tube([(14, g - 9), (10, g - 10), (10, g - 15)], 2.6),
                 s.tube([(18, g - 12), (22, g - 13), (22, g - 17)], 2.4)), "#4f9a4c")
    for x, y in ((15, g - 14), (17, g - 6), (10.6, g - 13)):
        s.stroke([(x, y), (x + 0.8, y - 0.6)], 0.3, 0.15, "#f0ead0")


def _weed_ball(s, g):
    s.part(s.blob(16, g - 6, 6, 6, seed=33), "#c8a46a", alpha=220, halftone=False)
    for a in range(6):
        t = a * 1.1
        s.stroke([(16 + math.cos(t) * 2, g - 6 + math.sin(t) * 2), (16 + math.cos(t + 1.2) * 5, g - 6 + math.sin(t + 1.2) * 5)],
                 0.35, 0.2, "#7a5a3a")


def _cow_skull(s, g):
    s.part(s.blob(16, g - 3.4, 3.6, 3.2, seed=34, flat_bottom=g), "#ece4d4")
    for side in (-1, 1):
        s.part(s.tube([(16 + side * 2.6, g - 5), (16 + side * 7, g - 7), (16 + side * 8, g - 10)], 1.4, 0.5), "#ece4d4",
               **SOFT)
    s.part(s.blob(14.8, g - 4, 0.8, 0.9, seed=1), "#1f1420", **DET)
    s.part(s.blob(17.2, g - 4, 0.8, 0.9, seed=2), "#1f1420", **DET)


def _wagon_wheel(s, g):
    s.part(s.tube([(22, g), (22, g - 14)], 2.0), "#6a4632", **SOFT)
    s.part(s.blob(14, g - 8, 7.4, 7.4, seed=35), "#8a5a34", shade=False, halftone=False)
    s.part(s.blob(14, g - 8, 5.6, 5.6, seed=36), "#000000", alpha=0, **DET)
    for a in range(6):
        t = a * math.pi / 3
        s.stroke([(14, g - 8), (14 + math.cos(t) * 6.6, g - 8 + math.sin(t) * 6.6)], 0.6, 0.6, "#6a4632")


def _poster_post(s, g):
    s.part(s.tube([(16, g), (16, g - 16)], 1.6), "#6a4632", **SOFT)
    s.part(s.poly([(10.6, g - 21), (21.4, g - 21), (21.4, g - 9), (10.6, g - 9)]), "#e6d8b8")
    s.part(s.blob(16, g - 15, 2.4, 2.8, seed=37), "#8a7a6a", **DET)
    for y in (g - 19.6, g - 11):
        s.stroke([(12, y), (20, y)], 0.5, 0.5, "#6a4a34")


def _hanging_lantern(s, g):
    s.part(s.tube([(16, 0), (16, 6)], 0.6), "#5a6078", **SOFT)
    s.part(s.blob(16, 9, 2.6, 3.2, seed=38), "#5a6078")
    s.glow(16, 9, 10, "#ffd23a", 0.6)
    s.part(s.blob(16, 9.4, 1.2, 1.8, seed=39), "#fff1c8", **DET)


def _bunting(s, g):
    s.stroke([(0, 2), (8, 4), (16, 4.6), (24, 4), (32, 2)], 0.5, 0.5, "#6a4a34")
    for i, x in enumerate((4, 12, 20, 28)):
        y = 3.4 + (1 if 8 < x < 24 else 0)
        s.part(s.poly([(x - 2.4, y), (x + 2.4, y), (x, y + 4.6)]), ("#c8443a", "#e6b93c", "#3a7ac8", "#4caf6a")[i], **SOFT)


def _palm(s, g):
    s.part(s.tube([(16, g), (17, g - 10), (16, g - 16)], 2.2, 1.6), "#8a6a44", **SOFT)
    for a in (-2.6, -1.9, -1.2, -0.5):
        s.part(s.tube([(16, g - 16), (16 + math.cos(a) * 6, g - 16 + math.sin(a) * 4 + 3)], 1.8, 0.4), "#4caf3a", **SOFT)


def _chest(s, g):
    s.part(s.poly([(9, g), (9, g - 8), (23, g - 8), (23, g)]), "#8a5a34")
    s.part(s.blob(16, g - 8.6, 7.4, 3.0, seed=40, flat_bottom=g - 7.4), "#8a5a34")
    s.part(s.blob(16, g - 7, 1.4, 1.6, seed=41), "#e6b93c", **SOFT)


def _anchor(s, g):
    s.part(union(s.tube([(16, g - 3), (16, g - 16)], 1.6), s.tube([(10, g - 5), (13, g - 2), (19, g - 2), (22, g - 5)], 1.4),
                 s.tube([(13, g - 13), (19, g - 13)], 1.2)), "#5a6078")
    s.part(s.blob(16, g - 17, 1.8, 1.8, seed=42), "#5a6078")


def _flag_pole(s, g):
    s.part(s.tube([(12, g), (12, g - 20)], 1.0), "#6a4a34", **SOFT)
    s.part(s.poly([(12.6, g - 20), (23, g - 18), (12.6, g - 13)]), "#2a2430", halftone=False)
    s.part(s.blob(16.4, g - 17, 1.2, 1.1, seed=43), "#ece4d4", **DET)


def _shells(s, g):
    s.part(s.blob(12, g - 1.6, 2.4, 1.8, seed=44, flat_bottom=g), "#ffb4a0")
    s.part(s.spikes(20, g - 2.4, 0.8, 3.0, 5, seed=45, jitter=0.05), "#f28a5a", **SOFT)
    s.part(s.blob(20, g - 2.4, 1.2, 1.2, seed=46), "#f28a5a", **SOFT)


def _rope_lantern(s, g):
    s.stroke([(16, 0), (16, 6)], 0.6, 0.6, "#a0703c")
    _hanging_lantern(s, g)


def _net(s, g):
    for x in range(4, 30, 4):
        s.stroke([(x, 0), (x + 2, 10)], 0.3, 0.3, "#c8a46a")
    for y in (3, 6, 9):
        s.stroke([(3, y), (30, y)], 0.3, 0.3, "#c8a46a")


def _obelisk(s, g):
    s.part(s.poly([(12, g), (13.4, g - 18), (16, g - 21), (18.6, g - 18), (20, g)]), "#c8925a")
    s.stroke([(16, g - 15), (16, g - 12)], 0.6, 0.5, "#6a4a2a")


def _urn(s, g):
    s.part(union(s.blob(16, g - 5, 5, 5, seed=47, flat_bottom=g), s.tube([(16, g - 9), (16, g - 12)], 3.0)), "#b86a3a")
    s.stroke([(11.4, g - 6), (20.6, g - 6)], 0.6, 0.6, "#2c3f8f")


def _date_palm(s, g):
    _palm(s, g)
    for x in (14.4, 17.4):
        s.part(s.blob(x, g - 14.6, 1.0, 1.4, seed=int(x)), "#8a4a2a", **SOFT)


def _scarab_statue(s, g):
    s.part(s.poly([(9, g), (9, g - 3), (23, g - 3), (23, g)]), "#c8925a")
    s.part(s.blob(16, g - 7, 5.4, 4.0, seed=48), "#2e8a84")
    s.stroke([(16, g - 11), (16, g - 3.4)], 0.4, 0.3)


def _pillar(s, g):
    s.part(s.poly([(11, g), (11, g - 13), (21, g - 15), (21, g)]), "#d8b07a")
    for x in (14, 18):
        s.stroke([(x, g - 13), (x, g - 1)], 0.4, 0.3, "#8a6a3a")


def _bleached_bones(s, g):
    _bones(s, g)


def _glyph_banner(s, g):
    s.part(s.tube([(8, 1), (24, 1)], 1.0), "#6a4a2a", **SOFT)
    s.part(s.poly([(10, 1.4), (22, 1.4), (22, 17), (10, 17)]), "#e6d8b8")
    for y in (5, 9, 13):
        s.stroke([(13, y), (15, y - 1), (17, y), (19, y - 1)], 0.5, 0.4, "#2c3f8f")


def _fire_bowl(s, g):
    s.stroke([(10, 0), (13, 8)], 0.5, 0.5, "#5a6078")
    s.stroke([(22, 0), (19, 8)], 0.5, 0.5, "#5a6078")
    s.part(s.blob(16, 9, 6, 2.4, seed=49, flat_bottom=10.4), "#8a6a44")
    s.glow(16, 6, 8, "#ff9a2a", 0.6)
    s.part(s.poly([(12.4, 7.4), (16, 1.6), (19.6, 7.4)]), "#ff8a2a", ink=False, halftone=False)


def _alien_crystals(s, g):
    for x, h, c in ((12, 9, "#c8ff8a"), (16, 13, "#8affc8"), (21, 8, "#7aff5a")):
        s.part(s.poly([(x - 2, g), (x, g - h), (x + 2, g)]), c)
    s.glow(16, g - 6, 10, "#7aff5a", 0.4)


def _alien_shroom(s, g):
    s.part(s.tube([(16, g), (16, g - 9)], 1.8), "#c8a8ff", **SOFT)
    s.part(s.blob(16, g - 10, 5.0, 2.6, seed=50), "#8a4ad8")
    for x in (13.6, 18.0):
        s.part(s.blob(x, g - 10.4, 0.8, 0.6, seed=int(x)), "#7aff5a", **DET)
    s.glow(16, g - 10, 7, "#8a4ad8", 0.3)


def _beacon(s, g):
    s.part(s.tube([(16, g), (16, g - 16)], 1.0), "#7a8296", **SOFT)
    s.part(s.blob(16, g - 0.8, 4.0, 1.0, seed=51), "#5a6078")
    s.glow(16, g - 17, 6, "#ff5a8a", 0.7)
    s.part(s.blob(16, g - 17, 1.4, 1.4, seed=52), "#ff9ad8", **DET)


def _probe(s, g):
    s.part(s.blob(16, g - 4, 6, 4, seed=53, flat_bottom=g), "#8a92a6")
    s.part(s.tube([(19, g - 6), (25, g - 11)], 0.8), "#7a8296", **SOFT)
    s.part(s.blob(14, g - 5, 1.4, 1.4, seed=54), "#ff5a4a", **DET)
    s.stroke([(10, g - 1), (12, g - 6)], 0.4, 0.3, "#4a4f66")


def _tentacle_plant(s, g):
    for x0, x1 in ((12, 9), (16, 17), (20, 23)):
        s.part(s.tube([(x0, g), ((x0 + x1) / 2 + 1, g - 7), (x1, g - 12)], 1.8, 0.6), "#8a4ad8", **SOFT)
    s.part(s.blob(16, g - 1, 5, 1.4, seed=55), "#5a3a8a")


def _slime_pod(s, g):
    s.part(s.blob(16, g - 5, 5, 5.4, seed=56, flat_bottom=g), "#7aff5a", alpha=220)
    s.part(s.blob(16, g - 5, 2.0, 2.0, seed=57), "#3a8a2a", **DET)
    s.glow(16, g - 5, 9, "#7aff5a", 0.4)


def _glow_vine(s, g):
    s.part(s.tube([(16, 0), (15, 6), (17, 12)], 0.9, 0.5), "#3a8a6a", **SOFT)
    for y in (4, 8, 12):
        s.glow(16, y, 3, "#8affc8", 0.6)
        s.part(s.blob(16, y, 0.8, 0.8, seed=y), "#c8fff0", **DET)


def _orb(s, g):
    s.glow(16, 8, 12, "#8affc8", 0.5)
    s.part(s.blob(16, 8, 3.6, 3.6, seed=58), "#8affc8", alpha=230)
    s.gloss(14.8, 6.6, 1.2, 0.6)


# ---------------------------------------------------------------- the sheet

def build(theme, th, ground_kind):
    """Same rows_spec as make_art.build_tileset. Returns (image, index)."""
    th = dict(th)
    th["_ground"] = ground_kind
    fill_c, cover, cover_c = hx(th["fill"]), th["cover"], hx(th["cover_c"])
    alt_kind, alt_c = th["alt"], hx(th["alt_c"])

    def ground(m):
        return terrain(th, ground_kind, fill_c, cover, cover_c, m, 11 + m)

    def altg(m):
        c2 = "snow" if theme == "snow" and alt_kind != "ice" else "none"
        return terrain(th, alt_kind, alt_c, c2, rgb("#f4f9ff"), m, 211 + m, alt=True)

    ledge_c, ledge_cov, mover = hx(th["ledge"]), hx(th["ledge_cover"]), hx(th["mover"])
    rows = [
        [(f"ground_{m}", ground(m)) for m in range(8)],
        [(f"ground_{m}", ground(m)) for m in range(8, 16)],
        [(f"alt_{m}", altg(m)) for m in range(8)],
        [(f"alt_{m}", altg(m)) for m in range(8, 16)],
        [(f"ledge_{p}", strip_piece(ledge_c, ledge_cov, p, 9.0, 5)) for p in "LMRS"]
        + [("slope_r", slope(th, True)), ("slope_l", slope(th, False)), ("spikes", spikes(th)),
           ("liquid", liquid(th, False, 0.0))],
        [("liquid_top_0", liquid(th, True, 0.0)), ("liquid_top_1", liquid(th, True, 2.1)),
         ("liquid_top_2", liquid(th, True, 4.2))]
        + [(f"pipe_{p}", conduit(th, p)) for p in ("TL", "TR", "BL", "BR")]
        + [("brick", stones(th))],
        [("question_0", rune_crate(0)), ("question_1", rune_crate(1)), ("used", used_crate()), ("gate", gate())]
        + [(f"mover_{p}", strip_piece(mover, None, p, 12.0, 6, rivets=True)) for p in "LMRS"],
        [(f"falling_{p}", strip_piece(rgb("#c49a6c"), None, p, 12.0, 7, cracked=True)) for p in "LMRS"],
        [(f"decor_{i}", decor(theme, th, i)) for i in range(8)],
        [(f"half_{p}", half(th, p, True)) for p in "LMRS"] + [(f"halfc_{p}", half(th, p, False)) for p in "LMRS"],
        [("ice", ice_block()), ("bounce", bounce_block()), ("crumble_0", crumble_block(0)),
         ("crumble_1", crumble_block(1)), ("ladder", ladder(th))],
        [(f"conveyor_l_{f}", conveyor(th, False, f)) for f in range(3)]
        + [(f"conveyor_r_{f}", conveyor(th, True, f)) for f in range(3)],
        [("water_top_0", liquid(th, True, 0.0, True)), ("water_top_1", liquid(th, True, 2.1, True)),
         ("water_top_2", liquid(th, True, 4.2, True)), ("water", liquid(th, False, 0.0, True))],
    ]
    px = T * OUT
    sheet = Image.new("RGBA", (8 * px, len(rows) * px))
    index = {}
    for r, row in enumerate(rows):
        for c, (name, im) in enumerate(row):
            sheet.paste(im, (c * px, r * px))
            index[name] = [c, r]
    return sheet, index
