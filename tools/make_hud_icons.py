"""Small pixel icons for the stage HUD (imported by make_art.py, or run on its own).

Each icon is a hand-drawn grid below; build() gives it the same dark outline
as the HUD font and writes assets/gen/hud_<name>.png at 1 pixel per cell (the
HUD scales them up with nearest filtering, so they stay crisp).

Grid letters: R base colour, D its shade, L its light, W shine.
"""
import os

from PIL import Image

OUTLINE = (22, 18, 40, 255)
ICONS = {
    # the lives counter on the player cards
    "heart": {
        "colors": {"R": (240, 64, 96), "D": (180, 34, 72), "L": (255, 128, 150), "W": (255, 255, 255)},
        "grid": [
            ".RR...RR.",
            "RWLR.RRRR",
            "RWLRRRRRR",
            "RLRRRRRRD",
            ".RRRRRRD.",
            "..RRRRD..",
            "...RRD...",
            "....D....",
        ],
    },
}


def bake(icon):
    grid, cols = icon["grid"], icon["colors"]
    w, h = len(grid[0]), len(grid)
    img = Image.new("RGBA", (w + 2, h + 2), (0, 0, 0, 0))
    px = img.load()
    cells = {(x + 1, y + 1): cols[c] for y, row in enumerate(grid) for x, c in enumerate(row) if c != "."}
    for x, y in cells:
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                px[x + dx, y + dy] = OUTLINE
    for (x, y), c in cells.items():
        px[x, y] = c + (255,) if len(c) == 3 else c
    return img


def build(out_dir):
    for name, icon in ICONS.items():
        bake(icon).save(os.path.join(out_dir, "hud_%s.png" % name))
    print("hud icons: %s" % ", ".join(ICONS))


if __name__ == "__main__":
    build(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "gen"))
