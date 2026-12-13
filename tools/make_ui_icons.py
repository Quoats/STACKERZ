"""White line icons for the editors' buttons (imported by make_art.py).

Each icon is drawn at 4x on a 0-100 grid with PIL and scaled down, so the
edges come out smooth. Buttons tint them (dimmed when disabled), so they are
plain white on transparent. build() writes assets/gen/ui_icons.png and returns
the atlas entry {path, px, index: {name: [col, row]}}.
"""
import math
import os

from PIL import Image, ImageDraw

PX = 40          # final icon size
SS = 4           # supersampling
COLS = 8
W = (255, 255, 255, 255)
CLEAR = (0, 0, 0, 0)


class Pen:
    def __init__(self):
        self.size = PX * SS
        self.img = Image.new("RGBA", (self.size, self.size), CLEAR)
        self.d = ImageDraw.Draw(self.img)

    def s(self, v):
        return v * self.size / 100.0

    def pts(self, pts):
        return [(self.s(x), self.s(y)) for x, y in pts]

    def line(self, pts, w=8):
        p = self.pts(pts)
        self.d.line(p, fill=W, width=int(self.s(w)), joint="curve")
        r = self.s(w) / 2
        for x, y in (p[0], p[-1]):  # round caps
            self.d.ellipse((x - r, y - r, x + r, y + r), fill=W)

    def poly(self, pts, fill=True, w=8):
        if fill:
            self.d.polygon(self.pts(pts), fill=W)
        else:
            self.line(list(pts) + [pts[0], pts[1]], w)

    def rect(self, x0, y0, x1, y1, w=8, fill=False, r=8):
        box = (self.s(x0), self.s(y0), self.s(x1), self.s(y1))
        if fill:
            self.d.rounded_rectangle(box, radius=self.s(r), fill=W)
        else:
            self.d.rounded_rectangle(box, radius=self.s(r), outline=W, width=int(self.s(w)))

    def circle(self, cx, cy, r, w=8, fill=False):
        box = (self.s(cx - r), self.s(cy - r), self.s(cx + r), self.s(cy + r))
        if fill:
            self.d.ellipse(box, fill=W)
        else:
            self.d.ellipse(box, outline=W, width=int(self.s(w)))

    def erase_circle(self, cx, cy, r):
        self.d.ellipse((self.s(cx - r), self.s(cy - r), self.s(cx + r), self.s(cy + r)), fill=CLEAR)

    def erase_rect(self, x0, y0, x1, y1):
        self.d.rectangle((self.s(x0), self.s(y0), self.s(x1), self.s(y1)), fill=CLEAR)

    def arc(self, cx, cy, r, a0, a1, w=8, n=24):
        """Polyline arc, angles in degrees (0 = right, 90 = down)."""
        return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
                 cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]

    def arrow_head(self, tip, toward_deg, size=16):
        """Filled triangle pointing along `toward_deg` with its tip at `tip`."""
        a = math.radians(toward_deg)
        bx, by = tip[0] - math.cos(a) * size, tip[1] - math.sin(a) * size
        px, py = -math.sin(a) * size * 0.7, math.cos(a) * size * 0.7
        self.poly([tip, (bx + px, by + py), (bx - px, by - py)])

    def plus(self, cx, cy, r, w=8):
        self.line([(cx - r, cy), (cx + r, cy)], w)
        self.line([(cx, cy - r), (cx, cy + r)], w)

    def minus(self, cx, cy, r, w=8):
        self.line([(cx - r, cy), (cx + r, cy)], w)

    def letter_a(self, x, y, h, w=8):
        self.line([(x, y + h), (x + h * 0.38, y), (x + h * 0.76, y + h)], w)
        self.line([(x + h * 0.17, y + h * 0.62), (x + h * 0.59, y + h * 0.62)], w)

    def done(self):
        return self.img.resize((PX, PX), Image.LANCZOS)


# --- the icons ----------------------------------------------------------------

def i_new(p):
    p.poly([(24, 8), (60, 8), (78, 26), (78, 92), (24, 92)], False, 7)
    p.line([(60, 10), (60, 26), (76, 26)], 6)
    p.plus(50, 60, 14, 7)


def i_open(p):
    p.poly([(10, 26), (38, 26), (46, 36), (90, 36), (90, 84), (10, 84)], False, 7)
    p.line([(10, 46), (90, 46)], 6)


def i_save(p):
    p.rect(14, 14, 86, 86, 7, r=10)
    p.rect(30, 14, 68, 38, 6, r=3)
    p.rect(28, 56, 72, 86, 6, r=3)


def i_save_as(p):
    p.rect(8, 22, 64, 78, 7, r=8)
    p.rect(20, 22, 50, 40, 5, r=3)
    p.line([(56, 90), (92, 54)], 9)
    p.poly([(50, 96), (56, 82), (64, 90)])


def i_undo(p):
    pts = p.arc(56, 58, 26, 200, 380)  # over the top, the arrow head on the left end
    p.line(pts, 8)
    p.arrow_head((pts[0][0] - 5, pts[0][1] + 13), 110, 20)


def i_redo(p):
    pts = [(100 - x, y) for x, y in p.arc(56, 58, 26, 200, 380)]
    p.line(pts, 8)
    p.arrow_head((pts[0][0] + 5, pts[0][1] + 13), 70, 20)


def i_grid(p):
    p.rect(12, 12, 88, 88, 7, r=6)
    for v in (37, 63):
        p.line([(v, 14), (v, 86)], 6)
        p.line([(14, v), (86, v)], 6)


def i_links(p):
    p.circle(36, 50, 20, 8)
    p.circle(64, 50, 20, 8)


def i_eye(p):
    p.line(p.arc(50, 82, 50, 225, 315), 7)
    p.line(p.arc(50, 18, 50, 45, 135), 7)
    p.circle(50, 50, 12, fill=True)


def i_eye_off(p):
    i_eye(p)
    p.line([(16, 16), (84, 84)], 9)


def i_level(p):
    for y, x in ((24, 64), (50, 34), (76, 58)):
        p.line([(12, y), (88, y)], 6)
        p.circle(x, y, 10, fill=True)


def i_text_smaller(p):
    p.letter_a(10, 36, 52, 8)
    p.minus(78, 30, 12, 8)


def i_text_bigger(p):
    p.letter_a(6, 18, 74, 9)
    p.plus(80, 24, 13, 8)


def i_fit(p):
    for (x, y, dx, dy) in ((14, 14, 1, 1), (86, 14, -1, 1), (14, 86, 1, -1), (86, 86, -1, -1)):
        p.line([(x + dx * 22, y), (x, y), (x, y + dy * 22)], 8)


def i_help(p):
    p.circle(50, 50, 40, 7)
    p.line(p.arc(50, 38, 13, 190, 400) + [(50, 58)], 8)
    p.circle(50, 72, 5, fill=True)


def i_play(p):
    p.poly([(30, 16), (30, 84), (84, 50)])


def i_play_here(p):
    i_fit(p)
    p.poly([(40, 32), (40, 68), (70, 50)])


def i_world(p):
    p.circle(50, 50, 38, 7)
    p.d.ellipse((p.s(32), p.s(12), p.s(68), p.s(88)), outline=W, width=int(p.s(6)))
    p.line([(14, 50), (86, 50)], 6)


def i_map(p):
    p.poly([(10, 22), (36, 12), (64, 22), (90, 12), (90, 78), (64, 88), (36, 78), (10, 88)], False, 7)
    p.line([(36, 14), (36, 76)], 5)
    p.line([(64, 24), (64, 86)], 5)


def i_lobby(p):
    p.poly([(12, 48), (50, 14), (88, 48)], False, 7)
    p.line([(22, 42), (22, 86), (78, 86), (78, 42)], 7)
    p.rect(42, 58, 58, 86, 6, r=2)


def i_copy(p):
    p.rect(30, 30, 86, 88, 7, r=8)
    p.line([(18, 66), (14, 66), (14, 14), (66, 14), (66, 20)], 7)


def i_cut(p):
    p.circle(28, 74, 13, 7)
    p.circle(72, 74, 13, 7)
    p.line([(36, 63), (72, 12)], 7)
    p.line([(64, 63), (28, 12)], 7)


def i_paste(p):
    p.rect(18, 18, 82, 90, 7, r=8)
    p.rect(36, 8, 64, 26, 6, r=4)
    p.line([(32, 50), (68, 50)], 6)
    p.line([(32, 68), (58, 68)], 6)


def i_duplicate(p):
    p.rect(10, 10, 60, 60, 7, r=7)
    p.rect(40, 40, 90, 90, 7, r=7)
    p.plus(65, 65, 11, 6)


def i_delete(p):
    p.line([(14, 24), (86, 24)], 7)
    p.line([(38, 24), (40, 12), (60, 12), (62, 24)], 6)
    p.poly([(22, 30), (78, 30), (72, 90), (28, 90)], False, 7)
    for x in (40, 50, 60):
        p.line([(x, 42), (x, 78)], 5)


def i_select(p):
    p.poly([(24, 10), (24, 80), (42, 64), (54, 90), (66, 84), (54, 58), (78, 58)])


def i_start(p):
    p.line([(26, 92), (26, 10)], 8)
    p.poly([(30, 12), (82, 28), (30, 46)])


def i_brush(p):
    p.line([(86, 14), (46, 54)], 10)
    p.poly([(36, 50), (52, 66), (40, 80), (16, 88), (22, 66)])


def i_line(p):
    p.line([(20, 80), (80, 20)], 8)
    p.circle(20, 80, 10, fill=True)
    p.circle(80, 20, 10, fill=True)


def i_rect(p):
    p.rect(16, 22, 84, 78, fill=True, r=6)


def i_outline(p):
    p.rect(16, 22, 84, 78, 9, r=6)


def i_fill(p):
    p.poly([(14, 46), (44, 16), (78, 50), (48, 80)], False, 7)
    p.line([(30, 30), (60, 60)], 5)
    p.d.polygon(p.pts([(84, 58), (92, 76), (84, 84), (76, 76)]), fill=W)


def i_pick(p):
    p.line([(20, 80), (58, 42)], 8)
    p.circle(68, 32, 14, fill=True)
    p.line([(48, 32), (68, 52)], 8)
    p.circle(18, 82, 5, fill=True)


def i_area(p):
    """A dashed selection box with grab handles (so it can't pass for Box's plain outline)."""
    c = [(16, 20), (84, 20), (84, 80), (16, 80)]
    for i in range(4):
        a, b = c[i], c[(i + 1) % 4]
        for t0, t1 in ((0.28, 0.42), (0.58, 0.72)):
            p.line([(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0),
                    (a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1)], 8)
    for x, y in c:
        p.rect(x - 9, y - 9, x + 9, y + 9, fill=True, r=2)


def i_replace(p):
    top = p.arc(50, 50, 30, 200, 330)
    p.line(top, 8)
    p.arrow_head((top[-1][0] + 4, top[-1][1] + 10), 70, 18)
    bot = p.arc(50, 50, 30, 20, 150)
    p.line(bot, 8)
    p.arrow_head((bot[-1][0] - 4, bot[-1][1] - 10), 250, 18)


def i_eraser(p):
    p.poly([(14, 62), (52, 24), (86, 58), (56, 88), (36, 88)], False, 7)
    p.poly([(14, 62), (33, 43), (67, 77), (56, 88), (36, 88)])
    p.line([(36, 90), (88, 90)], 5)


def i_search(p):
    p.circle(42, 42, 26, 8)
    p.line([(62, 62), (86, 86)], 11)


def i_zoom_in(p):
    i_search(p)
    p.plus(42, 42, 12, 6)


def i_zoom_out(p):
    i_search(p)
    p.minus(42, 42, 12, 6)


def i_stamp(p):
    p.circle(50, 22, 12, fill=True)
    p.line([(50, 30), (50, 50)], 10)
    p.rect(18, 50, 82, 70, fill=True, r=5)
    p.line([(16, 84), (84, 84)], 6)


def i_heights(p):
    p.poly([(8, 84), (38, 30), (54, 54), (66, 40), (92, 84)], False, 7)


def i_view3d(p):
    p.poly([(50, 10), (86, 30), (86, 70), (50, 90), (14, 70), (14, 30)], False, 7)
    p.line([(14, 30), (50, 50), (86, 30)], 6)
    p.line([(50, 50), (50, 88)], 6)


def i_path(p):
    p.circle(18, 78, 10, fill=True)
    p.circle(82, 22, 10, fill=True)
    pts = [(18 + 64 * t, 78 - 56 * t - 30 * math.sin(math.pi * t)) for t in [k / 10 for k in range(11)]]
    for k in range(0, 10, 2):
        p.line([pts[k], pts[k + 1]], 6)


def i_raise(p):
    p.line([(50, 70), (50, 18)], 9)
    p.arrow_head((50, 10), 270, 22)
    p.line([(16, 86), (84, 86)], 8)


def i_lower(p):
    p.line([(50, 14), (50, 62)], 9)
    p.arrow_head((50, 78), 90, 22)
    p.line([(16, 88), (84, 88)], 8)


def i_set_height(p):
    p.rect(30, 10, 70, 90, 7, r=4)
    for k, y in enumerate((26, 40, 54, 68)):
        p.line([(30, y), (46 if k % 2 else 54, y)], 5)


def i_jump(p):
    pts = [(14 + 72 * t, 84 - 260 * t * (1 - t)) for t in [k / 14 for k in range(15)]]
    for k in range(0, 14, 2):
        p.line([pts[k], pts[k + 1]], 6)
    p.arrow_head((pts[-1][0] + 2, pts[-1][1] + 6), 60, 16)
    p.circle(14, 84, 8, fill=True)


def i_contrast(p):
    p.circle(50, 50, 38, 7)
    p.d.pieslice((p.s(12), p.s(12), p.s(88), p.s(88)), 90, 270, fill=W)


def i_scatter(p):
    for x, y, r in ((22, 26, 8), (58, 18, 6), (80, 40, 9), (36, 56, 7), (68, 72, 8), (20, 82, 6), (50, 88, 4)):
        p.circle(x, y, r, fill=True)


def i_smooth(p):
    for y in (30, 52, 74):
        p.line([(12 + 76 * t, y + 9 * math.sin(t * math.tau)) for t in [k / 16 for k in range(17)]], 6)


def i_close(p):
    p.line([(22, 22), (78, 78)], 9)
    p.line([(78, 22), (22, 78)], 9)


def i_check(p):
    p.line([(16, 52), (40, 76), (86, 26)], 10)


def i_warn(p):
    p.poly([(50, 10), (92, 86), (8, 86)], False, 7)
    p.line([(50, 36), (50, 60)], 8)
    p.circle(50, 73, 5, fill=True)


def i_error(p):
    p.circle(50, 50, 38, 7)
    p.line([(36, 36), (64, 64)], 8)
    p.line([(64, 36), (36, 64)], 8)


def i_things(p):
    p.circle(50, 36, 22, fill=True)
    p.erase_circle(42, 32, 5)
    p.erase_circle(60, 32, 5)
    p.rect(26, 52, 74, 86, fill=True, r=10)


def i_bulb(p):
    p.circle(50, 38, 26, 7)
    p.line([(40, 66), (40, 78), (60, 78), (60, 66)], 6)
    p.line([(42, 88), (58, 88)], 6)


ICONS = [
    "new", "open", "save", "save_as", "undo", "redo", "grid", "links",
    "eye", "eye_off", "level", "text_smaller", "text_bigger", "fit", "help", "play",
    "play_here", "world", "map", "lobby", "copy", "cut", "paste", "duplicate",
    "delete", "select", "start", "brush", "line", "rect", "outline", "fill",
    "pick", "area", "replace", "eraser", "search", "zoom_in", "zoom_out", "stamp",
    "heights", "view3d", "path", "raise", "lower", "set_height", "jump", "contrast",
    "scatter", "smooth", "close", "check", "warn", "error", "things", "bulb",
]


def build(out):
    rows = (len(ICONS) + COLS - 1) // COLS
    sheet = Image.new("RGBA", (COLS * PX, rows * PX), CLEAR)
    index = {}
    for i, name in enumerate(ICONS):
        pen = Pen()
        globals()["i_" + name](pen)
        cx, cy = i % COLS, i // COLS
        sheet.paste(pen.done(), (cx * PX, cy * PX))
        index[name] = [cx, cy]
    sheet.save(os.path.join(out, "ui_icons.png"))
    print(f"ui icons: {len(ICONS)}")
    return {"path": "res://assets/gen/ui_icons.png", "px": PX, "index": index}


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    build(os.path.join(here, "..", "assets", "gen"))
