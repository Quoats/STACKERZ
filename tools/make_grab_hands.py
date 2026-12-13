"""The islands' "hands up" bubble (holding GRAB with nothing to pick up, as PassHints draws it in the levels), drawn
smooth at a high size for a 3D billboard: two white gloved hands, palms out, fingers parted, with a clean dark
outline (grab_hands.png), and the bubble behind them (grab_disc.png) - white, lighter in the middle with a bright rim,
for the game to tint in the player's colour. Same layout as the levels' drawing (a disc 22 across, hands 11 either
side). Run: python tools/make_grab_hands.py [out_dir]
"""
import os
import sys

import numpy as np
from PIL import Image

N = 192
S = (N * 0.5 - 4.0) / 22.0  # pixels per unit of the levels' drawing
INK = np.array([16, 13, 26], dtype=np.float64)


def sd_capsule(px, py, ax, ay, bx, by, r):
    pax, pay = px - ax, py - ay
    bax, bay = bx - ax, by - ay
    h = np.clip((pax * bax + pay * bay) / (bax * bax + bay * bay), 0.0, 1.0)
    return np.hypot(pax - bax * h, pay - bay * h) - r


def sd_round_box(px, py, cx, cy, hx, hy, r):
    qx = np.abs(px - cx) - hx + r
    qy = np.abs(py - cy) - hy + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r - 0.0


def grid():
    y, x = np.mgrid[0:N, 0:N].astype(np.float64)
    return (x + 0.5 - N / 2) / S, (y + 0.5 - N / 2) / S  # (units, y down)


def hands():
    ux, uy = grid()
    d = np.full(ux.shape, 1e9)
    crease = np.full(ux.shape, 1e9)
    for side in (-1.0, 1.0):
        hx = side * 11.0
        d = np.minimum(d, sd_round_box(ux, uy, hx, 4.0, 5.0, 5.0, 2.0))
        for k in range(4):
            fx = hx - 3.75 + k * 2.5
            top = -8.0 + (1.3 if k in (0, 3) else 0.0)
            fd = sd_capsule(ux, uy, fx, 2.0, fx + (k - 1.5) * 0.5, top, 1.15)
            d = np.minimum(d, fd)
            if k > 0:
                crease = np.minimum(crease, np.where(uy < 1.2, np.abs(fd), 1e9))
        d = np.minimum(d, sd_capsule(ux, uy, hx + side * 3.8, 5.5, hx + side * 7.0, 1.6, 1.25))
    dp = d * S  # pixels
    outer = np.clip(0.5 - (dp - 1.15 * S), 0.0, 1.0)  # the outline's outside edge
    fill = np.clip(0.5 - dp, 0.0, 1.0)
    shade = np.clip((uy + 2.0) / 10.0, 0.0, 1.0)[..., None]
    glove = np.array([255.0, 255.0, 255.0]) * (1 - shade) + np.array([206.0, 216.0, 240.0]) * shade
    line = np.clip(1.0 - (crease * S - 0.7) / 1.3, 0.0, 1.0) * np.clip(-dp / 2.5, 0.0, 1.0)
    glove = glove * (1 - line[..., None] * 0.75) + np.array([132.0, 140.0, 172.0]) * line[..., None] * 0.75
    rgb = INK * (1 - fill[..., None]) + glove * fill[..., None]
    a = outer
    return Image.fromarray(np.dstack([rgb, a * 255.0]).clip(0, 255).astype(np.uint8), "RGBA")


def disc():
    ux, uy = grid()
    r = np.hypot(ux, uy)
    edge = np.clip((22.0 - r) * S * 0.5 + 0.5, 0.0, 1.0)
    rim = np.clip(1.0 - np.abs(r - 20.7) * S / 3.2, 0.0, 1.0)
    inner = np.clip(1.0 - r / 22.0, 0.0, 1.0)
    v = 0.78 + 0.22 * inner + 0.22 * rim  # (tinted: the colour, lighter in the middle and at the rim)
    a = edge * (0.6 + 0.32 * rim)
    rgb = np.clip(v, 0.0, 1.0) * 255.0
    return Image.fromarray(np.dstack([rgb, rgb, rgb, a * 255.0]).clip(0, 255).astype(np.uint8), "RGBA")


def main(out_dir=None):
    out = out_dir or os.path.join(os.path.dirname(__file__), "..", "assets", "gen")
    hands().save(os.path.join(out, "grab_hands.png"))
    disc().save(os.path.join(out, "grab_disc.png"))
    print("wrote grab_hands.png, grab_disc.png")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
