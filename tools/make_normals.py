"""Normal maps for the generated tilesets, so terrain catches the 2D lights.

Reads assets/gen/tiles_<theme>.png and writes assets/gen/tiles_<theme>_n.png.
Art.tileset() pairs the two in a CanvasTexture. Each 64x64 tile is handled on
its own (edges clamped), so neighbouring tiles in the atlas never leak into each
other. Height is the pixel's brightness inside the tile, plus a bevel where the
art meets transparency, softened a little. The normals use Godot's convention
(green = up). Re-run after tools/make_art.py:

    python tools/make_normals.py
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
GEN = os.path.join(ROOT, "assets", "gen")
TILE = 64
THEMES = ["meadow", "cave", "snow", "castle", "haunt", "manor", "west", "pirate", "desert", "alien"]
STRENGTH = 2.2      # how steep the relief looks
BEVEL = 0.35        # how much an edge against transparency rounds off


def blur(a):
    """3x3 box blur with clamped edges."""
    p = np.pad(a, 1, mode="edge")
    out = np.zeros_like(a)
    for dy in range(3):
        for dx in range(3):
            out += p[dy:dy + a.shape[0], dx:dx + a.shape[1]]
    return out / 9.0


def tile_normals(rgba):
    rgb = rgba[..., :3] / 255.0
    alpha = rgba[..., 3] / 255.0
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    # bevel: distance-ish falloff from transparent pixels (a few blur passes of alpha)
    edge = alpha.copy()
    for _ in range(3):
        edge = blur(edge)
    height = blur(lum * alpha) * (1.0 - BEVEL) + edge * BEVEL
    p = np.pad(height, 1, mode="edge")
    dx = (p[1:-1, 2:] - p[1:-1, :-2]) * 0.5
    dy = (p[2:, 1:-1] - p[:-2, 1:-1]) * 0.5   # image y grows downward
    n = np.stack([-dx * STRENGTH, dy * STRENGTH, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    out = np.zeros(rgba.shape, dtype=np.uint8)
    out[..., :3] = np.clip((n * 0.5 + 0.5) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    out[..., 3] = 255
    flat = alpha < 0.01
    out[flat] = (128, 128, 255, 255)   # nothing there: flat
    return out


def main():
    for theme in THEMES:
        for name in (f"tiles_{theme}", f"tiles_{theme}_ink"):  # the pixel set and its ink-style twin
            src = os.path.join(GEN, name + ".png")
            if not os.path.exists(src):
                continue
            img = np.asarray(Image.open(src).convert("RGBA"), dtype=np.float64)
            out = np.zeros(img.shape, dtype=np.uint8)
            for ty in range(0, img.shape[0], TILE):
                for tx in range(0, img.shape[1], TILE):
                    out[ty:ty + TILE, tx:tx + TILE] = tile_normals(img[ty:ty + TILE, tx:tx + TILE])
            Image.fromarray(out, "RGBA").save(os.path.join(GEN, name + "_n.png"))
            print(name + "_n.png")


if __name__ == "__main__":
    main()
