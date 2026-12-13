"""The HUD's pixel font (imported by make_art.py, or run on its own).

Every glyph is drawn by hand below on a small grid: 2-pixel stems, caps 7
pixels tall, lowercase 5, descenders 2. build() bakes a dark outline, a soft
drop shadow and a slight top-to-bottom shade into each glyph and writes
assets/gen/hud_font.png plus an AngelCode BMFont file, hud_font.fnt, which
Godot imports as a font. The glyphs are white so a Label's font colour tints
them (the outline stays dark). It's 12 pixels per line, so use font sizes that
are multiples of 12 (36, 48, 60) to keep the pixels square.

    python tools/make_font.py                      # writes the font
    python tools/make_font.py --preview out.png "Text to try" [scale]
"""
import os
import sys

from PIL import Image

LINE = 12        # outline + 7 cap rows + 2 descender rows + outline + shadow
BASE = 8         # baseline, from the top of the line
SPACE = 3        # width of a space (plus the usual 1 pixel gap)
OUTLINE = (22, 18, 40, 255)
SHADOW = (0, 0, 0, 110)
# The fill's brightness for each of the 9 body rows (a light shade downwards).
SHADE = [255, 255, 255, 246, 234, 220, 206, 196, 196]

GLYPHS = r"""
== A
.####.
##..##
##..##
######
##..##
##..##
##..##
== B
#####.
##..##
##..##
#####.
##..##
##..##
#####.
== C
.####.
##..##
##....
##....
##....
##..##
.####.
== D
#####.
##..##
##..##
##..##
##..##
##..##
#####.
== E
#####
##...
##...
####.
##...
##...
#####
== F
#####
##...
##...
####.
##...
##...
##...
== G
.####.
##..##
##....
##.###
##..##
##..##
.#####
== H
##..##
##..##
##..##
######
##..##
##..##
##..##
== I
####
.##.
.##.
.##.
.##.
.##.
####
== J
..####
....##
....##
....##
##..##
##..##
.####.
== K
##..##
##.##.
####..
###...
####..
##.##.
##..##
== L
##...
##...
##...
##...
##...
##...
#####
== M
##...##
###.###
#######
##.#.##
##...##
##...##
##...##
== N
##..##
###.##
######
##.###
##..##
##..##
##..##
== O
.####.
##..##
##..##
##..##
##..##
##..##
.####.
== P
#####.
##..##
##..##
#####.
##....
##....
##....
== Q
.####.
##..##
##..##
##..##
##..##
##.##.
.##.##
== R
#####.
##..##
##..##
#####.
####..
##.##.
##..##
== S
.####.
##..##
##....
.####.
....##
##..##
.####.
== T
######
..##..
..##..
..##..
..##..
..##..
..##..
== U
##..##
##..##
##..##
##..##
##..##
##..##
.####.
== V
##..##
##..##
##..##
##..##
##..##
.####.
..##..
== W
##...##
##...##
##...##
##.#.##
#######
###.###
##...##
== X
##..##
##..##
.####.
..##..
.####.
##..##
##..##
== Y
##..##
##..##
##..##
.####.
..##..
..##..
..##..
== Z
######
....##
...##.
..##..
.##...
##....
######
== a
......
......
.####.
....##
.#####
##..##
.#####
== b
##....
##....
#####.
##..##
##..##
##..##
#####.
== c
.....
.....
.####
##...
##...
##...
.####
== d
....##
....##
.#####
##..##
##..##
##..##
.#####
== e
......
......
.####.
##..##
######
##....
.####.
== f
..###
.##..
####.
.##..
.##..
.##..
.##..
== g
......
......
.#####
##..##
##..##
##..##
.#####
....##
.####.
== h
##....
##....
#####.
##..##
##..##
##..##
##..##
== i
##
..
##
##
##
##
##
== j
..##
....
..##
..##
..##
..##
..##
..##
###.
== k
##....
##....
##..##
##.##.
####..
##.##.
##..##
== l
##.
##.
##.
##.
##.
##.
.##
== m
.......
.......
######.
##.#.##
##.#.##
##.#.##
##.#.##
== n
......
......
#####.
##..##
##..##
##..##
##..##
== o
......
......
.####.
##..##
##..##
##..##
.####.
== p
......
......
#####.
##..##
##..##
##..##
#####.
##....
##....
== q
......
......
.#####
##..##
##..##
##..##
.#####
....##
....##
== r
.....
.....
##.##
####.
##...
##...
##...
== s
......
......
.#####
##....
.####.
....##
#####.
== t
.##..
.##..
#####
.##..
.##..
.##..
..###
== u
......
......
##..##
##..##
##..##
##..##
.#####
== v
......
......
##..##
##..##
##..##
.####.
..##..
== w
.......
.......
##...##
##.#.##
##.#.##
##.#.##
.##.##.
== x
......
......
##..##
.####.
..##..
.####.
##..##
== y
......
......
##..##
##..##
##..##
##..##
.#####
....##
.####.
== z
......
......
######
...##.
..##..
.##...
######
== 0
.###.
##.##
##.##
##.##
##.##
##.##
.###.
== 1
.##.
###.
.##.
.##.
.##.
.##.
####
== 2
.####.
##..##
....##
..###.
.##...
##....
######
== 3
.####.
##..##
....##
..###.
....##
##..##
.####.
== 4
...###
..####
.##.##
##..##
######
....##
....##
== 5
######
##....
#####.
....##
....##
##..##
.####.
== 6
.####.
##....
##....
#####.
##..##
##..##
.####.
== 7
######
....##
...##.
..##..
..##..
..##..
..##..
== 8
.####.
##..##
##..##
.####.
##..##
##..##
.####.
== 9
.####.
##..##
##..##
.#####
....##
...##.
.###..
== !
##
##
##
##
##
..
##
== "
##.##
##.##
.....
.....
.....
.....
.....
== #
......
.#..#.
######
.#..#.
######
.#..#.
......
== $
..##..
.#####
##.#..
.####.
..#.##
#####.
..##..
== %
##...#
##..##
...##.
..##..
.##...
##..##
#...##
== &
.###...
##.##..
.###...
###..##
##.###.
##..##.
.###.##
== '
##
##
..
..
..
..
..
== (
.##
##.
##.
##.
##.
##.
.##
== )
##.
.##
.##
.##
.##
.##
##.
== *
......
.#..#.
..##..
######
..##..
.#..#.
......
== +
......
..##..
..##..
######
..##..
..##..
......
== ,
...
...
...
...
...
.##
.##
##.
== -
.....
.....
.....
#####
.....
.....
.....
== .
..
..
..
..
..
##
##
== /
....##
....##
...##.
..##..
.##...
##....
##....
== :
..
##
##
..
##
##
..
== ;
...
.##
.##
...
.##
.##
##.
== <
.....
...##
.##..
##...
.##..
...##
.....
== =
.....
.....
#####
.....
#####
.....
.....
== >
.....
##...
..##.
...##
..##.
##...
.....
== ?
.####.
##..##
....##
..###.
..##..
......
..##..
== @
.#####.
##...##
##.####
##.#.##
##.####
##.....
.#####.
== [
###
##.
##.
##.
##.
##.
###
== \
##....
##....
.##...
..##..
...##.
....##
....##
== ]
###
.##
.##
.##
.##
.##
###
== ^
..##..
.####.
##..##
......
......
......
......
== _
......
......
......
......
......
......
......
######
== `
##.
.##
...
...
...
...
...
== {
..##
.##.
.##.
##..
.##.
.##.
..##
== |
##
##
##
##
##
##
##
##
##
== }
##..
.##.
.##.
..##
.##.
.##.
##..
== ~
......
......
.##..#
##.###
#..##.
......
......
"""


def parse():
    glyphs = {}
    name, rows = None, []
    for line in GLYPHS.strip("\n").split("\n"):
        if line.startswith("== "):
            if name is not None:
                glyphs[name] = rows
            name, rows = line[3:], []
        else:
            rows.append(line)
    glyphs[name] = rows
    for ch, rows in glyphs.items():
        assert len(ch) == 1, "glyph name %r" % ch
        assert 7 <= len(rows) <= 9, "%r has %d rows" % (ch, len(rows))
        assert all(len(r) == len(rows[0]) and set(r) <= set(".#") for r in rows), "%r rows differ" % ch
        rows += ["." * len(rows[0])] * (9 - len(rows))
    return glyphs


def bake(rows):
    """One glyph as a white-fill, dark-outline, shadowed RGBA cell.
    The body sits at (1, 1); the cell is width + 3 by LINE."""
    w = len(rows[0])
    cell = Image.new("RGBA", (w + 3, LINE), (0, 0, 0, 0))
    body = {(x + 1, y + 1) for y, r in enumerate(rows) for x, c in enumerate(r) if c == "#"}
    edge = {(x + dx, y + dy) for x, y in body for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    px = cell.load()
    for x, y in edge:
        px[x + 1, y + 1] = SHADOW
    for x, y in edge:
        px[x, y] = OUTLINE
    for x, y in body:
        v = SHADE[y - 1]
        px[x, y] = (v, v, v, 255)
    return cell


def build(out_dir):
    glyphs = parse()
    cells = {ch: bake(rows) for ch, rows in sorted(glyphs.items(), key=lambda kv: ord(kv[0]))}
    cols = 16
    cw = max(c.width for c in cells.values()) + 1
    ch_ = LINE + 1
    rows_n = (len(cells) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cw, rows_n * ch_), (0, 0, 0, 0))
    lines = []
    for i, (ch, cell) in enumerate(cells.items()):
        x, y = (i % cols) * cw, (i // cols) * ch_
        sheet.alpha_composite(cell, (x, y))
        lines.append("char id=%d x=%d y=%d width=%d height=%d xoffset=-1 yoffset=0 xadvance=%d page=0 chnl=15"
                     % (ord(ch), x, y, cell.width, cell.height, cell.width - 2))
    lines.append("char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=%d page=0 chnl=15" % (SPACE + 1))
    png = os.path.join(out_dir, "hud_font.png")
    sheet.save(png)
    head = [
        'info face="Sprout Pixel" size=%d bold=1 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 '
        'padding=0,0,0,0 spacing=1,1 outline=0' % LINE,
        "common lineHeight=%d base=%d scaleW=%d scaleH=%d pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4"
        % (LINE, BASE, sheet.width, sheet.height),
        'page id=0 file="hud_font.png"',
        "chars count=%d" % len(lines),
    ]
    with open(os.path.join(out_dir, "hud_font.fnt"), "w", newline="\n") as f:
        f.write("\n".join(head + lines) + "\n")
    print("hud_font: %d glyphs, %dx%d" % (len(lines), sheet.width, sheet.height))
    return cells


def preview(path, text, scale=4):
    """Lay out `text` the way Godot will (for a quick look without the game)."""
    cells = {ch: bake(rows) for ch, rows in parse().items()}
    lines_ = text.split("\\n")
    width = max(sum((cells[c].width - 2) if c in cells else SPACE + 1 for c in ln) for ln in lines_) + 4
    img = Image.new("RGBA", (width, LINE * len(lines_) + 2), (90, 140, 200, 255))
    for row, ln in enumerate(lines_):
        x = 2
        for c in ln:
            if c in cells:
                img.alpha_composite(cells[c], (x - 1, row * LINE + 1))
                x += cells[c].width - 2
            else:
                x += SPACE + 1
    img.resize((img.width * scale, img.height * scale), Image.NEAREST).save(path)
    print(path, img.width * scale, img.height * scale)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "--preview":
        preview(sys.argv[2], sys.argv[3] if len(sys.argv) > 3 else "The quick brown fox", int(sys.argv[4]) if len(sys.argv) > 4 else 4)
    else:
        build(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "gen"))
