"""The home screen icon for the browser build (Add to Home Screen on iPhone / iPad / Android):
the logo's pixel "S" on the title screen's sky, over a strip of grass and dirt. Drawn from
assets/gen/logo_letters.png (make_logo.py), so it always matches the logo.

Writes assets/app_icon_{1024,512,192,180,144}.png (the Web export preset's icon options point at
them). Re-run after the logo changes:  python tools/make_app_icon.py
"""
import json
import os

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..")
GEN = os.path.join(ROOT, "assets", "gen")
SIZE = 1024
SIZES = (512, 192, 180, 144)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def build():
    with open(os.path.join(GEN, "logo.json")) as f:
        logo = json.load(f)
    letters = Image.open(os.path.join(GEN, "logo_letters.png")).convert("RGBA")
    cw, ch = logo["cell"]
    s = letters.crop((0, 0, cw, ch))           # the "S"
    s = s.crop(s.getbbox())

    icon = Image.new("RGBA", (SIZE, SIZE))
    d = ImageDraw.Draw(icon)
    top, low = (34, 110, 240), (150, 205, 255)   # the title screen's sky, darker up top
    for y in range(SIZE):
        d.line([(0, y), (SIZE, y)], fill=lerp(top, low, y / SIZE) + (255,))
    # soft pixel clouds
    for cx, cy, r in ((210, 250, 70), (300, 230, 90), (390, 255, 66), (760, 170, 56), (830, 150, 72), (900, 175, 52)):
        d.ellipse([cx - r, cy - r * 0.62, cx + r, cy + r * 0.62], fill=(255, 255, 255, 235))
    # the ground: grass over dirt, with the levels' dark edge
    g = int(SIZE * 0.80)
    d.rectangle([0, g, SIZE, SIZE], fill=(116, 64, 30, 255))
    d.rectangle([0, g, SIZE, g + 46], fill=(70, 190, 60, 255))
    d.rectangle([0, g - 8, SIZE, g], fill=(20, 16, 28, 255))
    for x in range(0, SIZE, 64):
        d.rectangle([x + 18, g + 70 + (x // 64 % 3) * 30, x + 30, g + 82 + (x // 64 % 3) * 30], fill=(150, 90, 46, 255))
    # the S, big and nearest-neighbour (crisp pixels), standing on the grass
    k = int((SIZE * 0.70) / s.height)
    big = s.resize((s.width * k, s.height * k), Image.NEAREST)
    icon.alpha_composite(big, ((SIZE - big.width) // 2, g + 26 - big.height))
    out = []
    for n in (SIZE,) + SIZES:
        path = os.path.join(ROOT, "assets", "app_icon_%d.png" % n)
        (icon if n == SIZE else icon.resize((n, n), Image.LANCZOS)).convert("RGB").save(path)
        out.append(path)
    return out


if __name__ == "__main__":
    for p in build():
        print("wrote", os.path.relpath(p, ROOT))
