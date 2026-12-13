"""Ink-style world-map textures: map_tiles_ink.png (same names and atlas spots as make_map_art's
map_tiles.png) and the two 3D block cubemaps (rune crate / cracked crate, our own design).

Tops tile seamlessly in every direction (no edge ink, textures repeat per face). Sides get the
inked cover strip on top, like the level tiles.
"""
import math
import random

from PIL import Image, ImageDraw

import ink_tiles as it
from inkstyle import mix, rgb

T, K, N = it.T, it.K, it.N


def top_face(base, deco=None, seed=0, kind=None):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    m = it.blank(255)
    it.fill(img, m, rgb(base))
    if kind:
        it.texture(img, m, kind, rgb(base), seed)
    if deco:
        deco(img, random.Random(seed))
    return it.finish(img)


def side_face(base, cover=None, cover_c=None, seed=0, kind="dirt"):
    # mask 14: neighbours left, right and below; the top edge is the block's lip
    return it.terrain({}, kind, rgb(base), cover or "rim", rgb(cover_c or mix(base, "#fff1c8", 0.2)), 14, seed)


def _blades(c, n=14):
    def deco(img, rng):
        dark, light = mix(c, "#3a2244", 0.35), mix(c, "#fff1c8", 0.3)
        for _ in range(n):
            x, y = rng.uniform(2, 30), rng.uniform(3, 30)
            it.stroke(img, [(x - 0.8, y + 0.8), (x, y - 0.8), (x + 0.8, y + 0.8)], 0.45, dark if rng.random() < 0.6 else light)
    return deco


def _dots(cols, n=8, r=0.7):
    def deco(img, rng):
        d = ImageDraw.Draw(img)
        for i in range(n):
            x, y = rng.uniform(3, 29), rng.uniform(3, 29)
            c = rgb(cols[i % len(cols)])
            d.ellipse(((x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K), fill=c + (255,), outline=it.INK + (255,),
                      width=int(0.3 * K))
    return deco


def _slabs(c):
    def deco(img, rng):
        line = mix(c, "#1f1420", 0.45)
        it.stroke(img, [(0, 16), (T, 16)], 0.5, line)
        it.stroke(img, [(16, 0), (16, 16)], 0.5, line)
        it.stroke(img, [(8, 16), (8, T)], 0.5, line)
        it.stroke(img, [(24, 16), (24, T)], 0.5, line)
        it.stroke(img, [(2, 1.4), (12, 1.4)], 0.4, mix(c, "#fff1c8", 0.3))
    return deco


def _roof(c):
    def deco(img, rng):
        d = ImageDraw.Draw(img)
        sh = rgb(mix(c, "#3a2244", 0.4))
        for row in range(4):
            y = row * 8
            for x in range(-8 if row % 2 else 0, T + 8, 8):
                d.arc(((x) * K, (y - 2) * K, (x + 8) * K, (y + 7) * K), 0, 180, fill=sh + (255,), width=int(0.6 * K))
    return deco


def _wall(img, rng):
    d = ImageDraw.Draw(img)
    d.rectangle((10 * K, 9 * K, 22 * K, 23 * K), fill=rgb("#5a8ac8") + (255,), outline=it.INK + (255,), width=int(0.8 * K))
    it.stroke(img, [(16, 9), (16, 23)], 0.7, rgb("#6a4632"))
    it.stroke(img, [(10, 16), (22, 16)], 0.7, rgb("#6a4632"))
    it.stroke(img, [(11.4, 10.4), (14, 10.4)], 0.5, rgb("#bfe8ff"))


def _lava(img, rng):
    d = ImageDraw.Draw(img)
    for _ in range(3):
        x, y = rng.uniform(5, 27), rng.uniform(5, 27)
        pts = [(x, y), (x + rng.uniform(-5, 5), y + rng.uniform(-5, 5)), (x + rng.uniform(-6, 6), y + rng.uniform(-6, 6))]
        it.stroke(img, pts, 1.1, rgb("#ff8a2a"))
        it.stroke(img, pts, 0.4, rgb("#ffd23a"))


def _cracks(img, rng):
    for _ in range(4):
        x, y = rng.uniform(4, 28), rng.uniform(4, 28)
        pts = [(x, y)]
        for _ in range(3):
            x, y = x + rng.uniform(-5, 5), y + rng.uniform(-5, 5)
            pts.append((x, y))
        it.stroke(img, pts, 0.55, rgb("#5a3a20"))


def _pad(img, rng):
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, T * K - 1, T * K - 1), outline=rgb("#4a4e5a") + (255,), width=int(3 * K))
    for r, c in ((9, "#f07ac8"), (6, "#ff9ad8"), (3, "#ffd8f0")):
        d.ellipse(((16 - r) * K, (16 - r) * K, (16 + r) * K, (16 + r) * K), fill=rgb(c) + (255,),
                  outline=it.INK + (255,), width=int(0.35 * K))


def _belt(img, rng):
    d = ImageDraw.Draw(img)
    for y in (0, T - 2.2):
        d.rectangle((0, y * K, T * K, (y + 2.2) * K), fill=rgb("#8a8e9a") + (255,))
    for cx in (9, 23):
        it.stroke(img, [(cx - 3.5, 10), (cx + 2.5, 16), (cx - 3.5, 22)], 1.6, rgb("#f2c84b"))


def _molten(img, rng):
    d = ImageDraw.Draw(img)
    for _ in range(7):
        x, y, r = rng.uniform(4, 28), rng.uniform(4, 28), rng.uniform(1.0, 2.4)
        d.ellipse(((x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K), fill=rgb("#ffd23a") + (255,))
    for _ in range(4):
        x, y = rng.uniform(4, 26), rng.uniform(4, 26)
        it.stroke(img, [(x, y), (x + rng.uniform(2, 5), y + rng.uniform(-2, 2))], 0.9, rgb("#8a2010"))


def _water(img, rng):
    for y in (6, 14, 22, 30):
        pts = [(x, y + math.sin(x / T * math.tau * 2 + y) * 0.8) for x in range(0, T + 1, 2)]
        it.stroke(img, pts, 0.5, rgb("#a8dcff"))


def _crystals(img, rng):
    d = ImageDraw.Draw(img)
    for i in range(4):
        x, y = rng.uniform(5, 27), rng.uniform(5, 27)
        c = rgb(("#ff7ad8", "#8a7aff", "#7fe0ff")[i % 3])
        d.polygon([(x * K, (y - 1.6) * K), ((x + 1.0) * K, y * K), (x * K, (y + 1.6) * K), ((x - 1.0) * K, y * K)],
                  fill=c + (255,), outline=it.INK + (255,), width=int(0.3 * K))


def _keyhole(img, rng):
    d = ImageDraw.Draw(img)
    d.ellipse((13.4 * K, 10 * K, 18.6 * K, 15.2 * K), fill=rgb("#120a14") + (255,))
    d.polygon([(14.6 * K, 14 * K), (17.4 * K, 14 * K), (18.4 * K, 22 * K), (13.6 * K, 22 * K)], fill=rgb("#120a14") + (255,))
    for x, y in ((4, 4), (28, 4), (4, 28), (28, 28)):
        d.ellipse(((x - 1) * K, (y - 1) * K, (x + 1) * K, (y + 1) * K), fill=rgb("#a8acb8") + (255,))


def _sigil(img, rng):
    d = ImageDraw.Draw(img)
    d.polygon([(16 * K, 7 * K), (25 * K, 16 * K), (16 * K, 25 * K), (7 * K, 16 * K)], outline=rgb("#a8743a") + (255,),
              width=int(0.8 * K))


def _bark(img, rng):
    for x in (5, 11, 18, 25):
        pts = [(x + math.sin(y / T * math.tau + x) * 0.8, y) for y in range(0, T + 1, 4)]
        it.stroke(img, pts, 0.5, rgb("#3a2a1a"))


FACES = [
    ("grass_top", lambda: top_face("#4caf3a", _blades("#4caf3a"), 1)),
    ("grass_side", lambda: side_face("#8a5a34", "grass", "#4caf3a", 2)),
    ("path_top", lambda: top_face("#c8a46a", None, 3, "sand")),
    ("dirt_side", lambda: side_face("#8a5a34", "rim", None, 4)),
    ("rock_top", lambda: top_face("#9a9ca3", _slabs("#9a9ca3"), 5)),
    ("rock_side", lambda: side_face("#7d8089", "rim", None, 6, "stone")),
    ("sand_top", lambda: top_face("#e8cf8a", None, 7, "sand")),
    ("sand_side", lambda: side_face("#c9a865", "sand", "#e8cf8a", 8, "sand")),
    ("snow_top", lambda: top_face("#f4f9ff", _blades("#dce8f5", 8), 9)),
    ("snow_side", lambda: side_face("#6d7f99", "snow", "#f4f9ff", 10, "snowdirt")),
    ("ice_top", lambda: top_face("#9fe3f5", None, 0, "ice")),
    ("haunt_top", lambda: top_face("#4a3f6b", _blades("#4a3f6b"), 11)),
    ("haunt_side", lambda: side_face("#2e2438", "grass", "#4a3f6b", 12)),
    ("cave_top", lambda: top_face("#6e5c80", None, 13, "dirt")),
    ("cave_side", lambda: side_face("#4a3d5a", "rim", None, 14)),
    ("castle_top", lambda: top_face("#8d8a98", _slabs("#8d8a98"), 15)),
    ("castle_side", lambda: side_face("#5d5a68", "rim", None, 16, "castle")),
    ("stone_top", lambda: top_face("#a8a6b0", _slabs("#a8a6b0"), 17)),
    ("stone_side", lambda: side_face("#8d8a9c", "rim", None, 18, "stone")),
    ("planks", lambda: top_face("#a0703c", None, 19, "planks")),
    ("roof_red", lambda: top_face("#c8443a", _roof("#c8443a"), 0)),
    ("roof_purple", lambda: top_face("#8e5ad0", _roof("#8e5ad0"), 0)),
    ("roof_green", lambda: top_face("#4f9a4c", _roof("#4f9a4c"), 0)),
    ("wall", lambda: top_face("#ece0c0", _wall, 0)),
    ("gold", lambda: top_face("#e6b93c", _sigil, 0)),
    ("pipe", lambda: top_face("#5a5a34", _bark, 0)),
    ("water", lambda: top_face("#3d8fe0", _water, 20)),
    ("lock", lambda: top_face("#6a6a78", _keyhole, 0)),
    ("lava_top", lambda: top_face("#3a2020", _lava, 21)),
    ("lava_side", lambda: side_face("#2a2020", "rim", "#3a2e2e", 22)),
    ("autumn_top", lambda: top_face("#c98a2e", _dots(["#e8781e", "#c8443a", "#e6b93c"], 10, 0.9), 23)),
    ("autumn_side", lambda: side_face("#8a5a34", "grass", "#c98a2e", 24)),
    ("flowers_top", lambda: top_face("#4caf3a", lambda img, rng: (_blades("#4caf3a", 8)(img, rng),
                                                                   _dots(["#ff7ab8", "#ffe14d", "#ffffff"], 8)(img, rng)), 25)),
    ("plaza_top", lambda: top_face("#d8cfb8", _slabs("#d8cfb8"), 26)),
    ("swamp_top", lambda: top_face("#4f6b3a", _dots(["#7a9a4a", "#3a4a2a"], 7, 1.2), 27)),
    ("swamp_side", lambda: side_face("#4a3a28", "slime", "#4f6b3a", 28)),
    ("crystal_top", lambda: top_face("#3e3456", _crystals, 29)),
    ("crystal_side", lambda: side_face("#2e2640", "rim", "#3e3456", 30)),
    ("canyon_top", lambda: top_face("#b8805a", None, 31, "redrock")),
    ("canyon_side", lambda: side_face("#8a5a3a", "sand", "#b8805a", 32, "redrock")),
    ("alien_top", lambda: top_face("#4a3e6a", None, 33, "alienrock")),
    ("alien_side", lambda: side_face("#4a3e6a", "slime", "#7aff5a", 34, "alienrock")),
    ("crumble_top", lambda: top_face("#c8a066", _cracks, 35, "sand")),
    ("crumble_side", lambda: side_face("#8a6a42", "sand", "#c8a066", 36, "sandstone")),
    ("bounce_top", lambda: top_face("#5a5e6a", _pad, 37)),
    ("conveyor_top", lambda: top_face("#3a3e4a", _belt, 38)),
    ("molten_top", lambda: top_face("#f05a1a", _molten, 39)),
    ("molten_side", lambda: side_face("#3a1a10", "rim", "#f05a1a", 40)),
]


def build_tiles(names):
    """names: the pixel atlas's tile order. Returns the sheet (same size and spots)."""
    by = dict(FACES)
    px = T * it.OUT
    cols = 8
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * px, rows * px))
    for i, name in enumerate(names):
        sheet.paste(by[name](), ((i % cols) * px, (i // cols) * px))
    return sheet


CUBE_MARGIN = 7                 # the cyan rim round each face of the map's ? box
CUBE_RIM = (112, 214, 250)      # (the crate art's own glow colour)
CUBE_EDGE = (46, 120, 160)


def block_cubemap(used):
    """The map's ? box (and its used twin) as a 3D box's six faces (BoxMesh's 3 x 2 layout): every face
    square, the crate exactly in its middle (the eye centred), and the same cyan rim on all four sides of
    every face - the bottom too. (The crate art's own cell is wider than tall, with the crate low in it.)"""
    art = it.used_crate() if used else it.rune_crate(0)
    box = art.getchannel("A").point(lambda a: 255 if a > 128 else 0).getbbox() or (0, 0, art.width, art.height)
    crate = art.crop(box)
    side = max(crate.width, crate.height) + CUBE_MARGIN * 2
    face = Image.new("RGBA", (side, side), CUBE_RIM + (255,))
    d = ImageDraw.Draw(face)
    d.rectangle([0, 0, side - 1, side - 1], outline=CUBE_EDGE + (255,), width=2)
    d.rectangle([3, 3, side - 4, side - 4], outline=mix(CUBE_RIM, (255, 255, 255), 0.45) + (255,), width=1)
    face.alpha_composite(crate, ((side - crate.width) // 2, (side - crate.height) // 2))
    out = Image.new("RGBA", (side * 3, side * 2))
    for r in range(2):
        for c in range(3):
            out.paste(face, (c * side, r * side))
    return out
