"""The ? box, its opened twin and the shop stall's roof top, as smooth metal plates (assets/gen/):
metal_block_3d.png, metal_used_3d.png (BoxMesh's 3 x 2 face layout) and shop_roof_eye.png for 3D, and the same
boxes pasted into every 2D tile sheet and the item box sprites (apply_2d; tools/make_art.py runs this last).

A brushed steel plate in a bevelled frame, hex bolts in its corners, a black diamond in a white outline holding a
cyan eye. The cyan (the rim round each face, the eye) is the ? box's own, so Rainbow's shader turns it round the
colours with every other rainbow thing; the steel, black and white stay. Drawn at 3x and shrunk for clean edges.
Run: python tools/make_metal_blocks.py
"""
import math
import os
import random

from PIL import Image, ImageDraw

SS = 3
RIM = (112, 214, 250)     # the ? box's cyan (ink_map.CUBE_RIM): what the rainbow turns
RIM_HI = (196, 242, 255)
EDGE = (46, 120, 160)
INK = (16, 18, 24)
STEEL_HI = (214, 220, 230)
STEEL = (158, 166, 180)
STEEL_LO = (96, 102, 116)
GUN_HI = (128, 134, 148)  # (an opened box: darker, spent)
GUN = (88, 94, 108)
GUN_LO = (52, 56, 66)
BLACK = (14, 14, 18)
BLACK_HI = (44, 46, 54)
WHITE = (246, 248, 252)
PUPIL = (10, 10, 14)
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "gen")


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def plate(w, h, u, used, rng, bolt_r=5.6, line=1.0):
    """One face: `u` its unit (a 192-px face's pixel, at SS)."""
    img = Image.new("RGBA", (w, h), RIM + (255,))
    d = ImageDraw.Draw(img)
    hi, mid, lo = (GUN_HI, GUN, GUN_LO) if used else (STEEL_HI, STEEL, STEEL_LO)
    # the rim: a dark edge, a bright line inside it
    d.rectangle([0, 0, w - 1, h - 1], outline=EDGE + (255,), width=int(3 * u))
    d.rectangle([int(6 * u), int(6 * u), w - 1 - int(6 * u), h - 1 - int(6 * u)], outline=RIM_HI + (255,), width=int(1.6 * u))
    # the plate: ink outline, steel shaded from its lit top-left corner, brushed across
    m = 14 * u
    box = [int(m), int(m), int(w - 1 - m), int(h - 1 - m)]
    rad = int(13 * u)
    d.rounded_rectangle(box, radius=rad, fill=INK + (255,))
    inner = [box[0] + int(3 * u), box[1] + int(3 * u), box[2] - int(3 * u), box[3] - int(3 * u)]
    steel = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = steel.load()
    x0, y0, x1, y1 = inner
    streak = [rng.uniform(-6, 6) for _ in range(h)]
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            t = ((x - x0) / (x1 - x0) * 0.45 + (y - y0) / (y1 - y0) * 0.55)
            c = mix(hi, mid, t * 1.5) if t < 0.66 else mix(mid, lo, (t - 0.66) * 2.9)
            s = streak[y]
            px[x, y] = (int(max(0, min(255, c[0] + s))), int(max(0, min(255, c[1] + s))),
                        int(max(0, min(255, c[2] + s * 1.1))), 255)
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).rounded_rectangle(inner, radius=rad - int(3 * u), fill=255)
    img.paste(steel, (0, 0), mask)
    d = ImageDraw.Draw(img)
    # a bevel: a light line along the top and left, a dark one along the bottom and right
    b = int(2.2 * u)
    r2 = rad - int(3 * u)
    d.line([(x0 + r2, y0 + b), (x1 - r2, y0 + b)], fill=WHITE + (170,), width=b)
    d.line([(x0 + b, y0 + r2), (x0 + b, y1 - r2)], fill=WHITE + (130,), width=b)
    d.line([(x0 + r2, y1 - b), (x1 - r2, y1 - b)], fill=INK + (120,), width=b)
    d.line([(x1 - b, y0 + r2), (x1 - b, y1 - r2)], fill=INK + (110,), width=b)
    # the inset panel: a groove a little inside the edge (a dark line over a light one)
    g = int(16 * u)
    gb = [x0 + g, y0 + g, x1 - g, y1 - g]
    d.rounded_rectangle([gb[0] + int(u), gb[1] + int(u), gb[2] + int(u), gb[3] + int(u)], radius=int(8 * u),
                        outline=WHITE + (110,), width=int(1.2 * u))
    d.rounded_rectangle(gb, radius=int(8 * u), outline=INK + (150,), width=int(1.2 * u))
    # hex bolts in the corners
    at = bolt_r * 1.6 * u
    for bx, by in [(x0 + at, y0 + at), (x1 - at, y0 + at), (x0 + at, y1 - at), (x1 - at, y1 - at)]:
        bolt(d, bx, by, bolt_r * u)
    if used:
        cracks(d, (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) * 0.34, u * line, rng)
    return img


def bolt(d, cx, cy, r):
    d.ellipse([cx - r * 1.25, cy - r * 1.25, cx + r * 1.25, cy + r * 1.25], fill=INK + (255,))  # (its washer's shadow)
    d.ellipse([cx - r * 1.12, cy - r * 1.12, cx + r * 1.12, cy + r * 1.12], fill=STEEL_LO + (255,))
    hexa = [(cx + r * math.cos(math.pi / 3 * i + math.pi / 6), cy + r * math.sin(math.pi / 3 * i + math.pi / 6)) for i in range(6)]
    d.polygon(hexa, fill=INK + (255,))
    inner = [(cx + (x - cx) * 0.84, cy + (y - cy) * 0.84) for x, y in hexa]
    d.polygon(inner, fill=STEEL + (255,))
    # its lit upper-left faces, its dark lower-right ones
    d.polygon([inner[3], inner[4], inner[5], (cx, cy)], fill=STEEL_HI + (255,))
    d.polygon([inner[0], inner[1], inner[2], (cx, cy)], fill=STEEL_LO + (255,))
    t = r * 0.42
    d.ellipse([cx - t, cy - t, cx + t, cy + t], fill=mix(STEEL, STEEL_HI, 0.4) + (255,))
    d.ellipse([cx - r * 0.55, cy - r * 0.62, cx - r * 0.25, cy - r * 0.32], fill=WHITE + (255,))


def cracks(d, cx, cy, r, u, rng):
    for k in range(3):
        a = rng.uniform(0, math.tau)
        pts = [(cx + rng.uniform(-r, r) * 0.25, cy + rng.uniform(-r, r) * 0.25)]
        for _ in range(4):
            a += rng.uniform(-0.7, 0.7)
            x, y = pts[-1]
            step = r * rng.uniform(0.2, 0.32)
            pts.append((x + math.cos(a) * step, y + math.sin(a) * step))
        d.line([(x + u, y + u) for x, y in pts], fill=WHITE + (90,), width=int(1.4 * u), joint="curve")
        d.line(pts, fill=INK + (230,), width=int(1.8 * u), joint="curve")


def eye(d, cx, cy, r, u):
    """A black diamond `r` across its half, in a white outline, a cyan eye in a white outline in it."""
    def diamond(s):
        return [(cx, cy - s), (cx + s, cy), (cx, cy + s), (cx - s, cy)]
    d.polygon(diamond(r + 5.5 * u), fill=INK + (255,))
    d.polygon(diamond(r + 3.5 * u), fill=WHITE + (255,))
    d.polygon(diamond(r), fill=BLACK + (255,))
    d.polygon([(cx, cy - r), (cx - r, cy), (cx - r * 0.82, cy), (cx, cy - r * 0.82)], fill=BLACK_HI + (255,))
    ew, eh = r * 0.7, r * 0.37
    lens = [(cx - ew * math.cos(math.pi * i / 64), cy - eh * math.sin(math.pi * i / 64)) for i in range(65)]
    lens += [(cx + ew * math.cos(math.pi * i / 64), cy + eh * math.sin(math.pi * i / 64)) for i in range(65)]
    def grown(k, ky):
        return [(cx + (x - cx) * k, cy + (y - cy) * ky) for x, y in lens]
    d.polygon(grown(1.1, 1.2), fill=WHITE + (255,))
    d.polygon(lens, fill=RIM + (255,))
    d.line(grown(0.84, 0.66)[:65], fill=RIM_HI + (255,), width=int(1.8 * u))
    pw, ph = r * 0.14, r * 0.27
    d.ellipse([cx - pw, cy - ph, cx + pw, cy + ph], fill=PUPIL + (255,))
    d.ellipse([cx - pw * 0.6, cy - ph * 0.72, cx - pw * 0.05, cy - ph * 0.3], fill=WHITE + (255,))


def face(size, used):
    w = size * SS
    u = w / 192.0
    img = plate(w, w, u, used, random.Random(7 if used else 3))
    if not used:
        eye(ImageDraw.Draw(img), w / 2, w / 2, 48 * u, u)
    return img.resize((size, size), Image.LANCZOS)


def cubemap(used, size=192):
    f = face(size, used)
    out = Image.new("RGBA", (size * 3, size * 2))
    for r in range(2):
        for c in range(3):
            out.paste(f, (c * size, r * size))
    return out.convert("RGB")


def roof(W=800, H=608):
    w, h = W * SS, H * SS
    u = h / 192.0 * 0.9
    img = plate(w, h, u, False, random.Random(11))
    eye(ImageDraw.Draw(img), w / 2, h / 2, h * 0.27, u)
    return img.resize((W, H), Image.LANCZOS).convert("RGB")


def tile(px, used, frame=0):
    """The 2D levels' box (a ? box, or `used` its opened twin): the face with its corners rounded off and an ink
    edge, `px` square. Frame 1 is the ? box's shimmer: its cyan a touch brighter."""
    w = 192 * SS
    u = w / 192.0
    img = plate(w, w, u, used, random.Random(7 if used else 3), bolt_r=9.0, line=2.4)  # (bold: read at 64 px)
    d = ImageDraw.Draw(img)
    if not used:
        eye(d, w / 2, w / 2, 52 * u, u)
    rad = int(22 * u)
    d.rounded_rectangle([0, 0, w - 1, w - 1], radius=rad, outline=INK + (255,), width=int(6 * u))
    mask = Image.new("L", (w, w), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, w - 1, w - 1], radius=rad, fill=255)
    img.putalpha(mask)
    out = img.resize((px, px), Image.LANCZOS)
    if frame == 1:
        pix = out.load()
        for y in range(px):
            for x in range(px):
                r, g, b, a = pix[x, y]
                if b > 200 and g > 150 and r < 170:  # (the cyan)
                    pix[x, y] = (min(255, r + 50), min(255, g + 25), b, a)
    return out


TILE = 64
THEMES = ["meadow", "cave", "snow", "castle", "haunt", "manor", "west", "pirate", "desert", "alien"]


def apply_2d():
    """Every 2D box: each theme's ? box (2 frames) and opened box in its tile sheets, pixel and ink (their cells in
    atlas.json), and the item box sprite's frames (2 spinning, the ink one's empty too). Re-run tools/make_normals.py
    after."""
    import json
    with open(os.path.join(OUT, "atlas.json")) as f:
        atlas = json.load(f)
    boxes = {"question_0": tile(TILE, False, 0), "question_1": tile(TILE, False, 1), "used": tile(TILE, True)}
    for theme in THEMES:
        index = atlas.get("themes", {}).get(theme, {}).get("index", {})
        for name in (f"tiles_{theme}.png", f"tiles_{theme}_ink.png"):
            path = os.path.join(OUT, name)
            if not os.path.exists(path):
                continue
            sheet = Image.open(path).convert("RGBA")
            for key, im in boxes.items():
                if key in index:
                    c, r = index[key]
                    sheet.paste(Image.new("RGBA", (TILE, TILE)), (c * TILE, r * TILE))
                    sheet.paste(im, (c * TILE, r * TILE))
            sheet.save(path)
            print("boxes in", name)
    item = atlas.get("sprites", {}).get("item_box", {})
    fw, fh = int(item.get("w", 76)), int(item.get("h", 64))
    side = min(fw, fh) - 12
    frames = [tile(side, False, 0), tile(side, False, 1), tile(side, True)]
    for rel, n in (("sprites/item_box.png", 2), ("sprites/ink/item_box.png", 3)):  # (the pixel one's empty: its dotted frame)
        path = os.path.join(OUT, *rel.split("/"))
        if not os.path.exists(path):
            continue
        sheet = Image.open(path).convert("RGBA")
        for i in range(n):
            sheet.paste(Image.new("RGBA", (fw, fh)), (i * fw, 0))
            sheet.paste(frames[i], (i * fw + (fw - side) // 2, fh - side - 1))
        sheet.save(path)
        print("boxes in", rel)


def main():
    for name, im in [("metal_block_3d.png", cubemap(False)), ("metal_used_3d.png", cubemap(True)), ("shop_roof_eye.png", roof())]:
        path = os.path.normpath(os.path.join(OUT, name))
        im.save(path)
        print("wrote", path, im.size)
    apply_2d()


if __name__ == "__main__":
    main()
