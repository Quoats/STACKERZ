"""Textures for the 2.5D world map (imported by make_art.py).

Writes assets/gen/map_tiles.png: square tiles seen from above (grass, path,
sand, snow, ice, haunted ground, stone) and from the side (dirt cliffs with a
grass/snow lip, rock), plus house parts, bridge planks and the golden path
rail. build() returns the atlas entry {tiles, index, px}.
"""
import math
import os

import numpy as np
from PIL import Image

C = H = S = None
T = 32
SCALE = 2


def speck(cv, rng, base, dark=0.1, light=0.06, f_dark=0.82, f_light=1.15):
    cv.rect(0, 0, T, T, base)
    r = rng.random((T, T))
    for y in range(T):
        for x in range(T):
            if r[y, x] < dark:
                cv.px(x, y, S(base, f_dark))
            elif r[y, x] > 1 - light:
                cv.px(x, y, S(base, f_light))


def grass_top(seed, base="#4caf3a", flowers=True):
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H(base), 0.12, 0.08)
    for _ in range(10):
        x, y = rng.integers(0, T - 1, 2)
        cv.line(x, y, x + 1, y - 2, S(H(base), 0.7))
    if flowers:
        for col in ("#ffe14d", "#ff7ab8", "#ffffff"):
            x, y = rng.integers(2, T - 3, 2)
            cv.px(x, y, H(col))
            cv.px(x + 1, y, H(col))
    return cv


def path_top(seed, base="#c8a46a"):
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H(base), 0.08, 0.06)
    for _ in range(6):
        x, y = rng.integers(1, T - 3, 2)
        cv.rect(x, y, 2, 2, S(H(base), 1.2))
        cv.px(x + 1, y + 1, S(H(base), 0.75))
    return cv


def side(seed, base, lip=None, lip_h=7):
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H(base), 0.12, 0.05)
    for y in range(4, T, 9):
        cv.rect(0, y, T, 1, S(H(base), 0.85))
    if lip:
        for x in range(T):
            d = lip_h + int(round(1.5 * math.sin(x / 2.3)))
            cv.rect(x, 0, 1, d, H(lip))
            cv.px(x, d, S(H(lip), 0.65))
        cv.rect(0, 0, T, 1, S(H(lip), 1.25))
    return cv


def stone_top(seed, base="#b8b4c4"):
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H(base), 0.05, 0.04)
    cv.rect(0, 0, T, 2, S(H(base), 1.2))
    cv.rect(0, T - 2, T, 2, S(H(base), 0.7))
    cv.rect(0, 0, 2, T, S(H(base), 1.1))
    cv.rect(T - 2, 0, 2, T, S(H(base), 0.75))
    cv.rect(T // 2 - 1, 2, 2, T - 4, S(H(base), 0.85))
    cv.rect(2, T // 2 - 1, T - 4, 2, S(H(base), 0.85))
    return cv


def planks(seed):
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    b = H("#a07a52")
    cv.rect(0, 0, T, T, b)
    for y in range(0, T, 8):
        cv.rect(0, y, T, 1, S(b, 0.6))
        for _ in range(3):
            cv.px(int(rng.integers(0, T)), y + 3, S(b, 0.8))
    return cv


def roof(col):
    cv = C(T, T)
    c = H(col)
    cv.rect(0, 0, T, T, c)
    for y in range(0, T, 6):
        cv.rect(0, y, T, 2, S(c, 0.75))
        for x in range((y // 6) % 2 * 4, T, 8):
            cv.rect(x, y + 2, 1, 4, S(c, 0.8))
    return cv


def wall():
    cv = C(T, T)
    c = H("#f2e6c8")
    cv.rect(0, 0, T, T, c)
    cv.rect(0, 0, 3, T, H("#8a5a34"))
    cv.rect(T - 3, 0, 3, T, H("#8a5a34"))
    cv.rect(10, 8, 12, 12, H("#7fc8f0"))
    cv.rect(15, 8, 2, 12, H("#8a5a34"))
    cv.rect(10, 13, 12, 2, H("#8a5a34"))
    return cv


def solid(col, shine=True):
    cv = C(T, T)
    c = H(col)
    cv.rect(0, 0, T, T, c)
    if shine:
        cv.rect(0, 0, T, 4, S(c, 1.3))
        cv.rect(0, T - 4, T, 4, S(c, 0.75))
    return cv


def water(seed):
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    c = H("#3d8fe0")
    cv.rect(0, 0, T, T, c)
    for _ in range(7):
        x, y = rng.integers(0, T - 6), rng.integers(0, T)
        cv.rect(x, y, 5, 1, S(c, 1.3))
    return cv


def lava_top(seed):
    """Cooled black rock with glowing cracks."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#3a2e2e"), 0.12, 0.06)
    glow = H("#ff7a1f")
    x, y = int(rng.integers(0, 8)), int(rng.integers(0, T))
    for _ in range(3):
        for _ in range(9):
            nx, ny = x + int(rng.integers(2, 5)), y + int(rng.integers(-3, 4))
            cv.line(x, y, nx, ny, glow)
            cv.px(x, y + 1, H("#ffd04a"))
            x, y = nx % T, ny % T
        x, y = int(rng.integers(0, 8)), int(rng.integers(0, T))
    return cv


def autumn_top(seed):
    """Orange and red fallen leaves on grass."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#c98a2e"), 0.12, 0.08)
    for _ in range(14):
        x, y = rng.integers(0, T - 2, 2)
        col = ("#d9542a", "#f2b632", "#a8461f", "#e8783a")[int(rng.integers(0, 4))]
        cv.rect(x, y, 2, 2, H(col))
        cv.px(x + 1, y + 1, S(H(col), 0.7))
    return cv


def flowers_top(seed):
    """A meadow thick with flowers."""
    rng = np.random.default_rng(seed)
    cv = grass_top(seed, "#55b844", False)
    for _ in range(18):
        x, y = rng.integers(1, T - 2, 2)
        col = ("#ffe14d", "#ff7ab8", "#ffffff", "#b58cff", "#ff8a4d")[int(rng.integers(0, 5))]
        cv.px(x, y, H(col))
        cv.px(x + 1, y, H(col))
        cv.px(x, y + 1, H(col))
        cv.px(x + 1, y + 1, S(H(col), 0.8))
    return cv


def plaza_top(seed, base="#d9d2c0"):
    """Paved town square: staggered stone slabs."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H(base), 0.05, 0.04)
    joint = S(H(base), 0.72)
    for y in range(0, T, 8):
        cv.rect(0, y, T, 1, joint)
        for x in range((y // 8) % 2 * 6, T, 12):
            cv.rect(x, y, 1, 8, joint)
    return cv


def swamp_top(seed):
    """Murky green bog with lily pads."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#4f6b3a"), 0.14, 0.06)
    for _ in range(5):
        x, y = rng.integers(2, T - 6, 2)
        cv.ellipse(x + 2.5, y + 2, 3, 2, H("#3a5a2a"))
    for _ in range(3):
        x, y = rng.integers(3, T - 5, 2)
        cv.circle(x, y, 2.2, H("#6fbf4a"))
        cv.px(x, y, H("#ff9ad0"))
    return cv


def crystal_top(seed):
    """Dark cave floor studded with glowing crystals."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#3e3456"), 0.12, 0.06)
    for _ in range(5):
        x, y = rng.integers(3, T - 4, 2)
        col = H(("#9f7fff", "#5fd0ff", "#ff7fd8")[int(rng.integers(0, 3))])
        cv.poly([(x, y - 3), (x + 2, y), (x, y + 3), (x - 2, y)], col)
        cv.px(x, y - 1, S(col, 1.5))
    return cv


def canyon_top(seed):
    """Red canyon clay with pebbles and dry cracks."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#b8805a"), 0.12, 0.07)
    for _ in range(3):
        x, y = rng.integers(2, T - 8, 2)
        cv.line(x, y, x + 4, y + 2, H("#8a5a3a"))
        cv.line(x + 4, y + 2, x + 6, y + 1, H("#8a5a3a"))
    for _ in range(4):
        x, y = rng.integers(2, T - 3, 2)
        cv.px(x, y, H("#dcb894"))
    return cv


def alien_top(seed):
    """Purple alien soil with glowing green goo spots."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#7a6aaa"), 0.12, 0.08)
    for _ in range(5):
        x, y = rng.integers(3, T - 4, 2)
        cv.ellipse(x, y, 2.5, 1.8, H("#7aff5a"))
        cv.px(x - 1, y - 1, H("#e8ffb0"))
    return cv


def crumble_top(seed):
    """Cracked, crumbly sandstone: it gives way under you."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#c8a066"), 0.14, 0.08)
    dark = H("#6a4a2a")
    for _ in range(4):
        x, y = int(rng.integers(2, T - 2)), int(rng.integers(2, T - 2))
        for _ in range(5):
            nx, ny = x + int(rng.integers(-4, 5)), y + int(rng.integers(-4, 5))
            cv.line(x, y, nx, ny, dark)
            x, y = max(0, min(T - 1, nx)), max(0, min(T - 1, ny))
    cv.rect(0, 0, T, 1, S(H("#c8a066"), 1.2))
    cv.rect(0, T - 1, T, 1, S(H("#c8a066"), 0.7))
    return cv


def bounce_top(seed):
    """A springy pink pad in a frame: it throws you up."""
    cv = C(T, T)
    frame = H("#5a5e6a")
    cv.rect(0, 0, T, T, frame)
    pad = H("#e65ab8")
    cv.rect(3, 3, T - 6, T - 6, pad)
    cv.rect(3, 3, T - 6, 2, S(pad, 1.3))
    cv.rect(3, T - 5, T - 6, 2, S(pad, 0.72))
    cv.circle(T // 2, T // 2, 7, S(pad, 1.18))
    cv.circle(T // 2, T // 2, 4, H("#ffd0f0"))
    for (x, y) in ((1, 1), (T - 2, 1), (1, T - 2), (T - 2, T - 2)):
        cv.px(x, y, H("#d8dce8"))
    return cv


def conveyor_top(seed):
    """A belt with chevrons pointing east (+x): turned for the other ways."""
    cv = C(T, T)
    belt = H("#3a3e4a")
    cv.rect(0, 0, T, T, belt)
    cv.rect(0, 0, T, 2, H("#7a7e8a"))
    cv.rect(0, T - 2, T, 2, H("#7a7e8a"))
    for i in range(0, T, 4):
        cv.px(i, 2, S(belt, 0.7))
        cv.px(i, T - 3, S(belt, 0.7))
    arrow = H("#f2c84b")
    for cx in (8, 22):
        for k in range(6):
            cv.px(cx + k - 3, T // 2 - 6 + k, arrow)
            cv.px(cx + k - 3, T // 2 + 6 - k, arrow)
            cv.px(cx + k - 2, T // 2 - 6 + k, arrow)
            cv.px(cx + k - 2, T // 2 + 6 - k, arrow)
    return cv


def molten_top(seed):
    """Molten lava, bright and deadly (not the cooled lava rock you can walk on)."""
    rng = np.random.default_rng(seed)
    cv = C(T, T)
    speck(cv, rng, H("#f05a1a"), 0.1, 0.12, 0.86, 1.2)
    for _ in range(6):
        x, y = int(rng.integers(3, T - 3)), int(rng.integers(3, T - 3))
        cv.circle(x, y, int(rng.integers(1, 3)), H("#ffd23a"))
    for _ in range(4):
        x, y = int(rng.integers(2, T - 4)), int(rng.integers(2, T - 4))
        cv.rect(x, y, 3, 2, H("#7a1a0a"))
    return cv


def question_block_face(is_top=False):
    """Single face of the ? block cube. is_top adds extra highlight."""
    g = H("#f2b632")
    cv = C(T, T)
    cv.rect(0, 0, T, T, g)
    # Top edge highlight
    cv.rect(1, 1, T - 2, 2, S(g, 1.35) if is_top else S(g, 1.25))
    # Bottom shadow
    cv.rect(1, T - 3, T - 2, 2, S(g, 0.7))
    # Corner details
    for x, y in ((3, 3), (T - 5, 3), (3, T - 6), (T - 5, T - 6)):
        cv.rect(x, y, 2, 2, S(g, 0.6))
    # Draw the ? mark in the center
    cv.rect(12, 8, 8, 2, H("#ffffff"))
    cv.rect(14, 10, 4, 2, H("#ffffff"))
    cv.rect(16, 12, 2, 2, H("#ffffff"))
    cv.rect(14, 14, 4, 6, H("#ffffff"))
    cv.rect(14, 22, 4, 2, H("#ffffff"))
    # Shadow under the ?
    cv.rect(15, 15, 2, 2, S(g, 0.55))
    # Border
    o = H("#1a1a1a")
    cv.rect(0, 0, T, 1, o)
    cv.rect(0, T - 1, T, 1, o)
    cv.rect(0, 0, 1, T, o)
    cv.rect(T - 1, 0, 1, T, o)
    return cv


def used_block_face():
    """Single face of the used/empty block cube."""
    b = H("#9a6a3c")
    cv = C(T, T)
    cv.rect(0, 0, T, T, b)
    cv.rect(1, 1, T - 2, 1, S(b, 1.25))
    for x, y in ((3, 3), (T - 5, 3), (3, T - 6), (T - 5, T - 6)):
        cv.rect(x, y, 2, 2, S(b, 0.6))
    # Border
    o = H("#1a1a1a")
    cv.rect(0, 0, T, 1, o)
    cv.rect(0, T - 1, T, 1, o)
    cv.rect(0, 0, 1, T, o)
    cv.rect(T - 1, 0, 1, T, o)
    return cv


def block_cubemap(used=False):
    """Cubemap texture for 3D ? block: 3 columns x 2 rows layout.
    Top row: [skip] [top] [skip]
    Bottom row: [left] [front] [right] [back] [bottom]
    Actually simpler: just tile the same face texture, which works for a uniform block."""
    # For a uniform block where all faces look similar, we can use a simple 2x3 layout
    # where Godot's BoxMesh UV will sample appropriately
    if used:
        face = used_block_face()
    else:
        face_normal = question_block_face(False)
        face_top = question_block_face(True)
        # For now, just use normal face for all sides - the top will be brighter from lighting
        face = face_normal
    
    # Create a 3x2 grid (192x64 at SCALE=2, or 96x32 native)
    cols, rows = 3, 2
    cv = C(T * cols, T * rows)
    # Fill all positions with the face
    for row in range(rows):
        for col in range(cols):
            for y in range(T):
                for x in range(T):
                    px = face.a[y, x]
                    cv.a[row * T + y, col * T + x] = px
    return cv


def build(out, canvas_cls, hexc, shade, scale):
    global C, H, S, SCALE
    C, H, S, SCALE = canvas_cls, hexc, shade, scale
    tiles = [
        ("grass_top", grass_top(1)), ("grass_side", side(2, "#8a5a34", "#4caf3a")),
        ("path_top", path_top(3)), ("dirt_side", side(4, "#8a5a34")),
        ("rock_top", stone_top(5, "#9a9ca3")), ("rock_side", side(6, "#7d8089")),
        ("sand_top", path_top(7, "#e8cf8a")), ("sand_side", side(8, "#c9a865")),
        ("snow_top", grass_top(9, "#f4f9ff", False)), ("snow_side", side(10, "#6d7f99", "#f4f9ff")),
        ("ice_top", solid("#9fe3f5")), ("haunt_top", grass_top(11, "#4a3f6b", False)),
        ("haunt_side", side(12, "#2e2438", "#4a3f6b")), ("cave_top", path_top(13, "#6e5c80")),
        ("cave_side", side(14, "#4a3d5a")), ("castle_top", stone_top(15, "#8d8a98")),
        ("castle_side", side(16, "#5d5a68")), ("stone_top", stone_top(17)), ("stone_side", side(18, "#8d8a9c")),
        ("planks", planks(19)), ("roof_red", roof("#d4473d")), ("roof_purple", roof("#8e5ad0")),
        ("roof_green", roof("#3fae49")), ("wall", wall()), ("gold", solid("#f2c632")),
        ("pipe", solid("#3fae49")), ("water", water(20)), ("lock", solid("#6a6a78")),
        # (added later: appended so earlier tiles keep their atlas spots)
        ("lava_top", lava_top(21)), ("lava_side", side(22, "#2a2020", "#3a2e2e", 4)),
        ("autumn_top", autumn_top(23)), ("autumn_side", side(24, "#8a5a34", "#c98a2e")),
        ("flowers_top", flowers_top(25)), ("plaza_top", plaza_top(26)), ("swamp_top", swamp_top(27)),
        ("swamp_side", side(28, "#4a3a28", "#4f6b3a", 5)), ("crystal_top", crystal_top(29)),
        ("crystal_side", side(30, "#2e2640", "#3e3456", 4)),
        ("canyon_top", canyon_top(31)), ("canyon_side", side(32, "#8a5a3a", "#b8805a", 4)),
        ("alien_top", alien_top(33)), ("alien_side", side(34, "#4a3e6a", "#7aff5a", 3)),
        ("crumble_top", crumble_top(35)), ("crumble_side", side(36, "#8a6a42", "#c8a066", 3)),
        ("bounce_top", bounce_top(37)), ("conveyor_top", conveyor_top(38)), ("molten_top", molten_top(39)),
        ("molten_side", side(40, "#3a1a10", "#f05a1a", 4)),
    ]
    cols = 8
    rows = (len(tiles) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * T * SCALE, rows * T * SCALE))
    index = {}
    for i, (name, cv) in enumerate(tiles):
        cx, cy = i % cols, i // cols
        sheet.paste(cv.image(SCALE), (cx * T * SCALE, cy * T * SCALE))
        index[name] = [cx, cy]
    sheet.save(os.path.join(out, "map_tiles.png"))
    
    # Generate 3D block cubemaps
    question_cube = block_cubemap(False)
    question_cube.image(SCALE).save(os.path.join(out, "question_block_3d.png"))
    used_cube = block_cubemap(True)
    used_cube.image(SCALE).save(os.path.join(out, "used_block_3d.png"))
    
    # the ink-style twins (the "art_style" setting picks; these pixel ones stay as the fallback)
    import ink_map  # noqa: E402
    ink_sheet = ink_map.build_tiles([name for name, _ in tiles])
    if ink_sheet.size != sheet.size:
        raise SystemExit("ink map tiles don't match the pixel atlas")
    ink_sheet.save(os.path.join(out, "map_tiles_ink.png"))
    ink_map.block_cubemap(False).save(os.path.join(out, "question_block_3d_ink.png"))
    ink_map.block_cubemap(True).save(os.path.join(out, "used_block_3d_ink.png"))

    print(f"map tiles: {len(tiles)}")
    return {"tiles": "res://assets/gen/map_tiles.png", "index": index, "px": T * SCALE, "cols": cols, "rows": rows,
            "question_block_3d": "res://assets/gen/question_block_3d.png",
            "used_block_3d": "res://assets/gen/used_block_3d.png",
            "tiles_ink": "res://assets/gen/map_tiles_ink.png",
            "question_block_3d_ink": "res://assets/gen/question_block_3d_ink.png",
            "used_block_3d_ink": "res://assets/gen/used_block_3d_ink.png"}
