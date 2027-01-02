"""The story's own counters' pictures: the verse scroll and the Spirit's fruit with God's armor.

"scroll": an open parchment between two rollers with gold knobs, lines of writing, and a
ribbon with a wax seal bearing a cross. Drawn big and brought down smooth (anti-aliased), four frames: a gleam crosses
it. Each verse's stamp has a colour of its own (scripts/game/verse_wax.gd: read from there), so the sheet has a row for each:
"wax0", "wax1"... ("idle", the plain picture, is the first). The HUD's counter, the levels' scrolls, the Collectables and the editors' palettes all show this one.
"fruit_armor": a shield with an apple on it, for the two counted together in the HUD.

    python tools/make_faith_icons.py      (their sheets, and their place in atlas.json; make_art.py runs it too)
"""
import json
import math
import os
import re

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "gen")
W, H, K = 48, 48, 12         # a frame, and how much bigger it's drawn
INK = (43, 27, 34, 255)
PAPER, PAPER_D, PAPER_L = (247, 231, 192, 255), (222, 192, 138, 255), (255, 247, 224, 255)
ROLL, ROLL_D, ROLL_L = (232, 203, 150, 255), (190, 148, 92, 255), (255, 240, 205, 255)
GOLD, GOLD_D, GOLD_L = (255, 201, 64, 255), (206, 134, 28, 255), (255, 240, 170, 255)
RED, RED_D, RED_L = (214, 48, 62, 255), (150, 24, 44, 255), (246, 110, 110, 255)


def waxes():
    """The stamps' colours (VerseWax.COLORS)."""
    with open(os.path.join(HERE, "..", "scripts", "game", "verse_wax.gd"), encoding="utf-8") as fh:
        src = fh.read()
    src = src[src.index("const COLORS"):]
    return [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in re.findall(r'Color\("#([0-9a-f]{6})"\)', src[:src.index("\n]")])]


def _mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a[:3], b[:3])) + (255,)


def _seal(im, wax, cx, cy, r):
    """A blob of wax pressed with a cross: shaped as a height at each point, then lit from the top left."""
    y, x = np.mgrid[0:im.size[1], 0:im.size[0]] + 0.5
    dx, dy = x / K - cx, y / K - cy
    a = np.arctan2(dy, dx)
    d = np.hypot(dx, dy) / (r * (1 + 0.05 * np.sin(a * 3 + 0.6) + 0.035 * np.sin(a * 5 + 2.1) + 0.02 * np.sin(a * 8)))

    def step(lo, hi, v):
        t = np.clip((v - lo) / (hi - lo), 0, 1)
        return t * t * (3 - 2 * t)
    rim = step(0.60, 0.78, d) * (1 - step(0.84, 1.02, d))
    h = 0.55 * (1 - step(0.88, 1.03, d)) + 0.75 * rim  # the face, sunk inside its rim

    def bar(w, top, foot):  # how far inside one of the cross's bars (soft edges)
        return np.minimum(1 - step(w * 0.55, w * 1.15, np.abs(dx)), step(top - 0.3, top + 0.3, dy) * (1 - step(foot - 0.3, foot + 0.3, dy)))
    cross = np.maximum(bar(0.95, -3.0, 3.1), bar(2.6, -1.7, 0.1))
    h += 0.55 * cross
    gy, gx = np.gradient(h * 1.5 * K)
    nz = 1 / np.sqrt(1 + gx * gx + gy * gy)
    lit = (gx * 0.52 + gy * 0.62 + 0.59) * nz  # (the light's from the top left: a slope that rises to the right and down faces it)
    c = np.array(wax[:3], float)
    dark, light = np.array(_mix(wax, (26, 8, 26), 0.55)[:3], float), np.array(_mix(wax, (255, 246, 232), 0.5)[:3], float)
    k = np.clip((lit - 0.59) * 1.5, -1, 1)[..., None]
    rgb = np.where(k < 0, c + (dark - c) * -k, c + (light - c) * k)
    rgb = rgb + (light - rgb) * (cross * 0.5)[..., None]
    gleam = np.exp(-(((dx + r * 0.52) / (r * 0.24)) ** 2 + ((dy + r * 0.56) / (r * 0.16)) ** 2))[..., None]
    rgb = rgb + (255 - rgb) * gleam * 0.6
    alpha = np.clip((1 - d) * r * K + 0.5, 0, 1) * 255
    im.alpha_composite(Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha]).astype("uint8"), "RGBA"))


def _art(wax):
    im = Image.new("RGBA", (W * K, H * K))
    d = ImageDraw.Draw(im)

    def box(x0, y0, x1, y1, r, c):
        d.rounded_rectangle([x0 * K, y0 * K, x1 * K, y1 * K], r * K, fill=c)

    def ball(x, y, r, c):
        d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=c)

    def line(pts, w, c):
        d.line([(x * K, y * K) for x, y in pts], fill=c, width=int(w * K), joint="curve")
        for x, y in (pts[0], pts[-1]):
            ball(x, y, w / 2, c)
    # the sheet, its edges a little curled, darker under the top roller and at its sides
    left = [(13.2 + 0.5 * math.sin(i * 0.9), 10 + i * 1.5) for i in range(19)]
    right = [(34.8 + 0.5 * math.sin(i * 0.9 + 1.2), 10 + i * 1.5) for i in range(19)]
    d.polygon([(x * K, y * K) for x, y in left + right[::-1]], fill=PAPER)
    shade = Image.new("RGBA", im.size)
    s = ImageDraw.Draw(shade)
    s.rectangle([12 * K, 10 * K, 36 * K, 16.5 * K], fill=PAPER_D)
    s.rectangle([12 * K, 10 * K, 15.2 * K, 38 * K], fill=PAPER_D)
    s.rectangle([33.4 * K, 10 * K, 36 * K, 38 * K], fill=PAPER_D)
    s.rectangle([12 * K, 34 * K, 36 * K, 38 * K], fill=PAPER_D)
    shade = shade.filter(ImageFilter.GaussianBlur(1.3 * K))
    shade.putalpha(ImageChops.multiply(shade.getchannel("A"), im.getchannel("A")))
    im.alpha_composite(shade)
    d = ImageDraw.Draw(im)
    # the writing (a big first letter, then lines)
    ink = (122, 84, 62, 255)
    line([(17.6, 18.2), (17.6, 22.4)], 1.5, RED)
    line([(20.6, 18.6), (30.6, 18.6)], 1.25, ink)
    line([(20.6, 22.0), (28.4, 22.0)], 1.25, ink)
    line([(17.4, 25.4), (30.8, 25.4)], 1.25, ink)
    line([(17.4, 28.8), (24.6, 28.8)], 1.25, ink)
    # the rollers: rounded, lit from above, gold bands and knobs at their ends
    for y in (9.2, 38.6):
        for side in (-1, 1):
            x = 24 + side * 16.4
            ball(x + side * 2.0, y, 2.9, GOLD)
            ball(x + side * 2.3, y + 0.9, 1.9, GOLD_D)
            ball(x + side * 1.8, y - 0.5, 2.1, GOLD)
            ball(x + side * 1.3, y - 1.1, 0.8, GOLD_L)
        box(8.8, y - 3.7, 39.2, y + 3.7, 2.6, ROLL_D)
        box(8.8, y - 3.7, 39.2, y + 2.1, 2.5, ROLL)
        box(11.6, y - 2.9, 36.4, y - 1.5, 0.7, ROLL_L)
        for side in (-1, 1):
            x = 24 + side * 12.9
            box(x - 1.0, y - 3.7, x + 1.0, y + 3.7, 0.4, GOLD_D)
            box(x - 1.0, y - 3.7, x + 1.0, y + 1.8, 0.4, GOLD)
    # the ribbon's tails and the wax seal over them, in the verse's own colour: a dark edge, so it stands off the parchment
    deep = _mix(wax, (26, 8, 26), 0.42)
    cx, cy = 29.8, 29.8
    for side in (-1, 1):
        pts = [(cx + side * 0.4, 32), (cx + side * 5.0, 43.2), (cx + side * 2.6, 41.8), (cx + side * 1.0, 44.0), (cx - side * 1.0, 33)]
        d.polygon([(x * K, y * K) for x, y in pts], fill=_mix(deep, INK, 0.25) if side < 0 else deep)
    _seal(im, _mix(wax, INK, 0.72), cx + 0.15, cy + 0.25, 7.5)
    _seal(im, wax, cx, cy, 6.9)
    return im


def _gifts():
    """The fruit of the Spirit and the Armor of God in one: a steel shield edged in gold, a red apple on it."""
    im = Image.new("RGBA", (W * K, H * K))
    d = ImageDraw.Draw(im)

    def shield(s, c):  # (s: how far its edge is drawn in)
        pts = []
        for i in range(41):  # the top edge, dipping from its middle point to the shoulders
            x = -1 + i / 20
            pts.append((24 + x * (18.5 - s), 6.5 + s * 0.9 + 3.2 * abs(x) ** 0.7 - (1.6 * max(abs(x) - 0.85, 0) / 0.15)))
        for i in range(1, 41):  # the right side, down to the point
            t = i / 40
            pts.append((24 + (18.5 - s) * (1 - t ** 2.3), 8.5 + s * 0.4 + (36.6 - s * 1.6) * t))
        pts += [(48 - x, y) for x, y in pts[41:][::-1]]
        d.polygon([(x * K, y * K) for x, y in pts], fill=c)
        return pts
    shield(0, GOLD_D)
    shield(0.9, GOLD)
    shield(3.4, (92, 110, 146, 255))
    inner = Image.new("L", im.size)
    keep, d = d, ImageDraw.Draw(inner)
    shield(4.3, 255)
    d = keep
    face = Image.new("RGBA", im.size, (150, 170, 204, 255))
    f = ImageDraw.Draw(face)
    f.rectangle([24 * K, 0, W * K, H * K], fill=(118, 138, 178, 255))  # (the half away from the light)
    f.polygon([(7 * K, 8 * K), (15 * K, 8 * K), (9 * K, 30 * K), (4 * K, 30 * K)], fill=(204, 218, 238, 255))
    face = face.filter(ImageFilter.GaussianBlur(0.5 * K))
    face.putalpha(inner)
    im.alpha_composite(face)
    d = ImageDraw.Draw(im)

    def ell(x, y, rx, ry, c):
        d.ellipse([(x - rx) * K, (y - ry) * K, (x + rx) * K, (y + ry) * K], fill=c)

    def apple(g, c):  # two lobes at the top, drawn in to a narrower foot
        for side in (-1, 1):
            d.ellipse([(24 + side * 3.7 - 6.2 - g) * K, (16.8 - g) * K, (24 + side * 3.7 + 6.2 + g) * K, (30.4 + g) * K], fill=c)
            d.ellipse([(24 + side * 2.4 - 5.2 - g) * K, (21.5 - g) * K, (24 + side * 2.4 + 5.2 + g) * K, (34.2 + g) * K], fill=c)
    apple(1.2, INK)
    apple(0, RED_D)
    for side in (-1, 1):
        ell(23.4 + side * 3.4, 23.0, 5.5, 5.9, RED)
    ell(23.4, 26.6, 6.4, 5.8, RED)
    ell(18.6, 21.4, 1.9, 2.6, RED_L)
    ell(18.2, 20.6, 0.9, 1.2, (255, 222, 214, 255))
    ell(24, 17.9, 2.6, 1.1, RED_D)
    # its stalk and leaf
    d.line([(24 * K, 18 * K), (24.6 * K, 13.2 * K)], fill=INK, width=int(3.0 * K), joint="curve")
    d.line([(24 * K, 18 * K), (24.6 * K, 13.4 * K)], fill=(134, 88, 48, 255), width=int(1.5 * K), joint="curve")

    def leaf(g, c):
        pts = []
        for i in range(21):
            t = i / 20
            pts.append((24.6 + 8.0 * t, 15.0 - 3.4 * t - (2.5 + g) * math.sin(math.pi * t)))
        for i in range(20, -1, -1):
            t = i / 20
            pts.append((24.6 + 8.0 * t, 15.0 - 3.4 * t + (1.5 + g) * math.sin(math.pi * t)))
        d.polygon([(x * K, y * K) for x, y in pts], fill=c)
    leaf(1.1, INK)
    leaf(0, (98, 190, 72, 255))
    d.line([(25.6 * K, 14.6 * K), (31.2 * K, 12.2 * K)], fill=(52, 128, 48, 255), width=int(0.7 * K))
    return im


def _outline(im):
    """A dark hand-drawn rim round the whole thing, standing on the frame's bottom edge."""
    a = im.getchannel("A")
    r = int(1.25 * K)
    fat = Image.new("L", im.size)
    for i in range(40):
        t = i * math.tau / 40
        fat = ImageChops.lighter(fat, ImageChops.offset(a, int(r * math.cos(t)), int(r * math.sin(t))))
    out = Image.new("RGBA", im.size, INK)
    out.putalpha(fat)
    out.alpha_composite(im)
    return out


def frames(base):
    out = []
    for f in range(4):
        im = base.copy()
        if f:  # a gleam, slanting across the parchment
            g = Image.new("L", im.size)
            x = (4 + f * 12) * K
            ImageDraw.Draw(g).polygon([(x, 0), (x + 5 * K, 0), (x - 9 * K, H * K), (x - 14 * K, H * K)], fill=150)
            g = ImageChops.multiply(g.filter(ImageFilter.GaussianBlur(0.8 * K)), im.getchannel("A"))
            im = Image.composite(Image.new("RGBA", im.size, (255, 255, 255, 255)), im, g)
            im.putalpha(base.getchannel("A"))
        out.append(_outline(im).resize((W, H), Image.LANCZOS))
    return out


def build(sprites):
    """Their sheets, and their entries in the atlas's sprites (smooth in both looks: there's no pixel one)."""
    for name, arts in (("scroll", [_art(c) for c in waxes()]), ("fruit_armor", [_gifts()])):
        sheet = Image.new("RGBA", (W * 4, H * len(arts)))
        for row, art in enumerate(arts):
            for i, f in enumerate(frames(art)):
                sheet.paste(f, (i * W, row * H))
        for sub in ("sprites", os.path.join("sprites", "ink")):
            sheet.save(os.path.join(OUT, sub, name + ".png"))
        sprites[name] = {"path": f"res://assets/gen/sprites/{name}.png", "w": W, "h": H,
                         "anims": {"idle": [0, 4, 5, True]}, "ink": f"res://assets/gen/sprites/ink/{name}.png"}
        if len(arts) > 1:
            sprites[name]["cols"] = sprites[name]["ink_cols"] = 4
            for row in range(len(arts)):
                sprites[name]["anims"][f"wax{row}"] = [row * 4, 4, 5, True]


if __name__ == "__main__":
    path = os.path.join(OUT, "atlas.json")
    with open(path, encoding="utf-8") as fh:
        atlas = json.load(fh)
    build(atlas["sprites"])
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(atlas, fh, indent=1)
