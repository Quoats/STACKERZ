"""Draws the STACKERZ title logo and the title screen's pixel text into assets/gen/.

Letters come from hand-made bitmaps below (no font files), shaded like an
arcade marquee: gold gradient, white top highlight, red-orange rim, a dark
3D extrusion down-right and a near-black outer line. Re-run after edits:

    python tools/make_logo.py

Outputs:
  logo.png          the whole word, for the README and anything that wants one picture
  logo_letters.png  one cell per letter (scripts/ui/title.gd drops them in one by one)
  press_start.png   "PRESS START"
  players.png       "1-24 PLAYERS"
  logo.json         cell size, scale and where each letter sits in the word
Art is drawn at 1x and scaled up with nearest-neighbour (LOGO_SCALE / TEXT_SCALE
screen pixels per art pixel), so the title shows it at scale 1.
"""
import json
import os

import numpy as np
from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "gen")
WORD = "STACKERZ"
LOGO_SCALE = 10
TEXT_SCALE = 6
PAD = 5          # art pixels around a glyph: rim, extrusion, outer line
ADVANCE = 12     # art pixels from one letter to the next
EXTRUDE = 3

# 10 x 12, strokes 3 wide
BIG = {
    "S": ["..######..",
          ".########.",
          "####..####",
          "###....##.",
          "####......",
          ".#######..",
          "..#######.",
          "......####",
          ".##....###",
          "####..####",
          ".########.",
          "..######.."],
    "T": ["##########",
          "##########",
          "##########",
          "...####...",
          "...####...",
          "...####...",
          "...####...",
          "...####...",
          "...####...",
          "...####...",
          "...####...",
          "...####..."],
    "A": ["...####...",
          "..######..",
          ".###..###.",
          "###....###",
          "###....###",
          "###....###",
          "##########",
          "##########",
          "###....###",
          "###....###",
          "###....###",
          "###....###"],
    "C": ["..######..",
          ".########.",
          "####..####",
          "###....##.",
          "###.......",
          "###.......",
          "###.......",
          "###.......",
          "###....##.",
          "####..####",
          ".########.",
          "..######.."],
    "K": ["###....###",
          "###...###.",
          "###..###..",
          "###.###...",
          "######....",
          "#####.....",
          "######....",
          "###.###...",
          "###..###..",
          "###...###.",
          "###....###",
          "###....###"],
    "E": ["##########",
          "##########",
          "###.......",
          "###.......",
          "###.......",
          "########..",
          "########..",
          "###.......",
          "###.......",
          "###.......",
          "##########",
          "##########"],
    "R": ["########..",
          "#########.",
          "###...####",
          "###....###",
          "###...####",
          "#########.",
          "########..",
          "###.####..",
          "###..####.",
          "###...####",
          "###....###",
          "###....###"],
    "Z": ["##########",
          "##########",
          ".......###",
          "......###.",
          ".....###..",
          "....###...",
          "...###....",
          "..###.....",
          ".###......",
          "###.......",
          "##########",
          "##########"],
}

# 5 x 7 for the small text
SMALL = {
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
    "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
    "-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."],
    " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
}


def hexc(h, a=255):
    h = h.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a], np.uint8)


GOLD = [hexc("#fff27a"), hexc("#ffd93a"), hexc("#ffb21f"), hexc("#ff8a1a")]
SHINE = hexc("#fffbe6")
UNDER = hexc("#e0600e")
RIM = hexc("#d8320f")
DEPTH = [hexc("#9a1e10"), hexc("#7a160c"), hexc("#5a0f09")]
INK = hexc("#1a0a12")


def bitmap(rows):
    return np.array([[ch != "." for ch in row] for row in rows], bool)


def grow(mask, diagonal=True):
    """mask plus every pixel next to it."""
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    if diagonal:
        out[1:, 1:] |= mask[:-1, :-1]
        out[1:, :-1] |= mask[:-1, 1:]
        out[:-1, 1:] |= mask[1:, :-1]
        out[:-1, :-1] |= mask[1:, 1:]
    return out


def shift(mask, dx, dy):
    out = np.zeros_like(mask)
    h, w = mask.shape
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = \
        mask[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return out


def big_letter(ch):
    """One letter in its own (glyph + 2 * PAD) cell, RGBA uint8."""
    g = bitmap(BIG[ch])
    gh, gw = g.shape
    h, w = gh + PAD * 2, gw + PAD * 2
    face = np.zeros((h, w), bool)
    face[PAD:PAD + gh, PAD:PAD + gw] = g
    rim = grow(face, diagonal=False) & ~face
    front = face | rim
    depth = [shift(front, k, k) & ~front for k in range(1, EXTRUDE + 1)]
    body = front.copy()
    for d in depth:
        body |= d
    ink = grow(body) & ~body

    img = np.zeros((h, w, 4), np.uint8)
    img[ink] = INK
    # extrusion: nearest step darkest last so closer steps win
    for k in reversed(range(EXTRUDE)):
        img[depth[k] & ~front] = DEPTH[k]
    img[rim] = RIM
    for y in range(h):
        row = face[y]
        if not row.any():
            continue
        t = (y - PAD) / max(gh - 1, 1)
        img[y, row] = GOLD[min(int(t * len(GOLD)), len(GOLD) - 1)]
    above = shift(face, 0, 1)   # pixel above is face
    below = shift(face, 0, -1)
    img[face & ~above] = SHINE
    img[face & ~below & above] = UNDER
    return img


def small_text(text, fill=hexc("#ffffff"), shade=hexc("#a8c8ff")):
    """Small pixel text with a dark outline and a one-pixel drop shadow."""
    glyphs = [bitmap(SMALL[c]) for c in text]
    w = sum(g.shape[1] + 1 for g in glyphs) - 1 + 4
    h = 7 + 4
    face = np.zeros((h, w), bool)
    x = 2
    for g in glyphs:
        face[2:9, x:x + g.shape[1]] = g
        x += g.shape[1] + 1
    shadow = shift(face, 1, 1) & ~face
    body = face | shadow
    ink = grow(body) & ~body
    img = np.zeros((h, w, 4), np.uint8)
    img[ink | shadow] = INK
    img[face] = fill
    img[face & ~shift(face, 0, -1) & shift(face, 0, 1)] = shade   # bottom pixels of strokes
    return img


def save(arr, name, scale):
    img = Image.fromarray(arr, "RGBA")
    img.resize((img.width * scale, img.height * scale), Image.NEAREST).save(os.path.join(OUT, name))


def main():
    os.makedirs(OUT, exist_ok=True)
    cells = [big_letter(c) for c in WORD]
    ch, cw = cells[0].shape[:2]
    strip = np.concatenate(cells, axis=1)
    save(strip, "logo_letters.png", LOGO_SCALE)

    word_w = ADVANCE * (len(WORD) - 1) + cw
    word = Image.new("RGBA", (word_w, ch))
    for i, cell in enumerate(cells):   # left to right: each letter covers the last one's extrusion
        word.alpha_composite(Image.fromarray(cell, "RGBA"), (i * ADVANCE, 0))
    word.resize((word_w * LOGO_SCALE, ch * LOGO_SCALE), Image.NEAREST).save(os.path.join(OUT, "logo.png"))

    save(small_text("PRESS START"), "press_start.png", TEXT_SCALE)
    save(small_text("1-24 PLAYERS", fill=hexc("#ffe9a0"), shade=hexc("#e0a040")), "players.png", TEXT_SCALE)

    meta = {
        "word": WORD,
        "letters": "res://assets/gen/logo_letters.png",
        "cell": [cw * LOGO_SCALE, ch * LOGO_SCALE],
        "size": [word_w * LOGO_SCALE, ch * LOGO_SCALE],
        "x": [i * ADVANCE * LOGO_SCALE for i in range(len(WORD))],
        "top": PAD * LOGO_SCALE,          # where the letters' faces start inside a cell
        "face_h": len(BIG["S"]) * LOGO_SCALE,
    }
    with open(os.path.join(OUT, "logo.json"), "w") as f:
        json.dump(meta, f, indent=1)
    print("logo written:", meta["size"])


if __name__ == "__main__":
    main()
