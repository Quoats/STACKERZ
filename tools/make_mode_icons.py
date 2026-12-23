"""Little coloured icons for the lobby's game-mode picker: one per mode, Battle arena and minigame.

Drawn at 4x on a 0-100 grid with PIL (each shape with a dark ink edge, like the game's art) and
scaled down to PX. Writes assets/gen/mode_icons/<name>.png:

    python tools/make_mode_icons.py

Names: campaign, speedrun, the Battle arenas' and minigames' file names (battle_meadow, potato...),
matching Session.BATTLE_ARENAS / Session.MINIGAMES (lobby.gd's ModePicker looks them up by file name).
"""
import math
import os

from PIL import Image, ImageDraw

PX = 64
SS = 4
INK = (26, 20, 30, 255)
EDGE = 5.0   # ink width, on the 0-100 grid
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "gen", "mode_icons")


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Pen:
    def __init__(self):
        self.n = PX * SS
        self.img = Image.new("RGBA", (self.n, self.n), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def s(self, v):
        return v * self.n / 100.0

    def p(self, pts):
        return [(self.s(x), self.s(y)) for x, y in pts]

    # each shape: the ink first (grown by EDGE), then the colour inside
    def circle(self, cx, cy, r, fill, edge=EDGE):
        if edge:
            e = r + edge / 2
            self.d.ellipse([self.s(cx - e), self.s(cy - e), self.s(cx + e), self.s(cy + e)], fill=INK)
        self.d.ellipse([self.s(cx - r), self.s(cy - r), self.s(cx + r), self.s(cy + r)], fill=fill)

    def ellipse(self, x0, y0, x1, y1, fill, edge=EDGE):
        if edge:
            e = edge / 2
            self.d.ellipse([self.s(x0 - e), self.s(y0 - e), self.s(x1 + e), self.s(y1 + e)], fill=INK)
        self.d.ellipse([self.s(x0), self.s(y0), self.s(x1), self.s(y1)], fill=fill)

    def rect(self, x0, y0, x1, y1, fill, r=3, edge=EDGE):
        if edge:
            e = edge / 2
            self.d.rounded_rectangle([self.s(x0 - e), self.s(y0 - e), self.s(x1 + e), self.s(y1 + e)], radius=self.s(r + e), fill=INK)
        self.d.rounded_rectangle([self.s(x0), self.s(y0), self.s(x1), self.s(y1)], radius=self.s(r), fill=fill)

    def poly(self, pts, fill, edge=EDGE):
        if edge:
            self.d.polygon(self.p(pts), fill=INK)
            self.d.line(self.p(pts + [pts[0]]), fill=INK, width=int(self.s(edge)), joint="curve")
            for x, y in self.p(pts):
                r = self.s(edge) / 2
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=INK)
        # the colour, shrunk a touch toward the middle so the ink shows all round
        cx = sum(x for x, _ in pts) / len(pts)
        cy = sum(y for _, y in pts) / len(pts)
        k = 1.0 if not edge else 1.0
        self.d.polygon(self.p([(cx + (x - cx) * k, cy + (y - cy) * k) for x, y in pts]), fill=fill)

    def line(self, pts, fill, w=6, edge=EDGE):
        if edge:
            self.d.line(self.p(pts), fill=INK, width=int(self.s(w + edge)), joint="curve")
            for x, y in self.p([pts[0], pts[-1]]):
                r = self.s(w + edge) / 2
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=INK)
        self.d.line(self.p(pts), fill=fill, width=int(self.s(w)), joint="curve")
        for x, y in self.p([pts[0], pts[-1]]):
            r = self.s(w) / 2
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=fill)

    def shine(self, cx, cy, r):
        a = (255, 255, 255, 150)
        self.d.ellipse([self.s(cx - r), self.s(cy - r), self.s(cx + r), self.s(cy + r)], fill=a)

    def save(self, name):
        os.makedirs(OUT, exist_ok=True)
        self.img.resize((PX, PX), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))


def star(cx, cy, r1, r2, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r1 if i % 2 == 0 else r2
        a = math.radians(rot + i * 180 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def heart(cx, cy, s):
    pts = []
    for i in range(40):
        t = i / 40 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((cx + x * s, cy + y * s))
    return pts


# --- the icons -------------------------------------------------------------

def campaign(p):
    p.ellipse(10, 78, 90, 96, hexc("#4caf50"))          # a little hill
    p.line([(30, 86), (30, 10)], hexc("#8d6e63"), 6)    # pole
    p.poly([(33, 12), (80, 24), (33, 40)], hexc("#43c56a"))
    p.circle(30, 9, 5, hexc("#ffd54f"))


def speedrun(p):
    p.rect(44, 6, 56, 16, hexc("#b0bec5"), r=2)
    p.line([(72, 20), (80, 12)], hexc("#b0bec5"), 6)
    p.circle(50, 56, 36, hexc("#eceff1"))
    p.circle(50, 56, 28, hexc("#ffffff"), edge=0)
    for k in range(12):
        a = math.radians(k * 30)
        p.line([(50 + 24 * math.cos(a), 56 + 24 * math.sin(a)), (50 + 27 * math.cos(a), 56 + 27 * math.sin(a))], INK, 1.5, edge=0)
    p.line([(50, 56), (50, 36)], hexc("#e53935"), 4, edge=2)
    p.line([(50, 56), (64, 64)], INK, 4, edge=0)
    p.circle(50, 56, 4, INK, edge=0)


def _swords(p):
    for flip in (1, -1):
        bx = 50 - 26 * flip
        tx = 50 + 26 * flip
        p.line([(bx, 74), (tx, 18)], hexc("#e0e6ee"), 8)                  # blade
        hx, hy = 50 - 20 * flip, 64
        p.line([(hx - 9 * flip, hy - 7), (hx + 9 * flip, hy + 7)], hexc("#ffb300"), 6)   # guard
        p.line([(bx, 74), (bx - 6 * flip, 86)], hexc("#795548"), 7)       # grip


def battle_meadow(p):
    p.circle(50, 52, 44, hexc("#7ccf6a"))
    p.ellipse(10, 66, 90, 96, hexc("#3f9e46"), edge=0)
    _swords(p)


def battle_castle(p):
    p.rect(14, 30, 86, 92, hexc("#9aa3b0"), r=2)
    for x in (14, 34, 54, 74):
        p.rect(x, 18, x + 12, 32, hexc("#9aa3b0"), r=1)
    p.rect(40, 62, 60, 92, hexc("#5d4037"), r=8)
    _swords(p)


def battle_zorb(p):
    p.circle(50, 52, 44, hexc("#8fd3ff", 220))
    p.shine(34, 34, 8)
    p.d.arc([p.s(14), p.s(16), p.s(86), p.s(88)], 200, 250, fill=(255, 255, 255, 200), width=int(p.s(4)))
    _swords(p)


def potato(p):
    p.line([(62, 30), (70, 18), (80, 14)], hexc("#a1887f"), 5)
    p.poly(star(82, 12, 11, 5, 6), hexc("#ffca28"))
    p.circle(44, 60, 34, hexc("#37474f"))
    p.rect(52, 22, 68, 34, hexc("#607d8b"), r=2)
    p.shine(32, 48, 7)


def waves(p):
    # a gladiator's helmet, crest up
    p.poly([(30, 30), (36, 6), (64, 6), (70, 30)], hexc("#e53935"))
    p.ellipse(18, 22, 82, 94, hexc("#ffc107"))
    p.rect(30, 46, 70, 58, INK, r=2, edge=0)
    p.rect(46, 58, 54, 86, INK, r=2, edge=0)
    p.shine(32, 36, 6)


def laser_tag(p):
    p.line([(56, 40), (96, 40)], hexc("#ff4081"), 7, edge=0)
    p.line([(56, 40), (96, 40)], hexc("#ffffff"), 2.5, edge=0)
    p.rect(10, 30, 60, 50, hexc("#26c6da"), r=6)
    p.rect(16, 46, 32, 76, hexc("#00838f"), r=4)
    p.rect(48, 34, 64, 46, hexc("#b2ebf2"), r=2)


def race(p):
    p.line([(18, 92), (18, 8)], hexc("#8d6e63"), 6)
    x0, y0, cw = 21, 10, 13
    p.rect(x0, y0, x0 + cw * 5, y0 + cw * 3.4, hexc("#ffffff"), r=1)
    for r in range(3):
        for c in range(5):
            if (r + c) % 2 == 0:
                p.d.rectangle([p.s(x0 + c * cw), p.s(y0 + r * cw * 1.13), p.s(x0 + (c + 1) * cw), p.s(y0 + (r + 1) * cw * 1.13)], fill=INK)


def rugby(p):
    # drawn level on its own layer, then tipped 30 degrees
    q = Pen()
    q.ellipse(8, 26, 92, 74, hexc("#a0522d"))
    q.d.arc([q.s(8), q.s(26), q.s(92), q.s(74)], 0, 360, fill=INK, width=int(q.s(1)))
    q.line([(34, 50), (66, 50)], hexc("#ffffff"), 3, edge=0)
    for k in range(5):
        x = 38 + k * 6
        q.line([(x, 44), (x, 56)], hexc("#ffffff"), 2.5, edge=0)
    q.d.arc([q.s(14), q.s(30), q.s(40), q.s(70)], 120, 240, fill=hexc("#ffffff"), width=int(q.s(3)))
    q.d.arc([q.s(60), q.s(30), q.s(86), q.s(70)], -60, 60, fill=hexc("#ffffff"), width=int(q.s(3)))
    p.img.alpha_composite(q.img.rotate(30, resample=Image.BICUBIC))


def dodgeball(p):
    for k, y in enumerate((34, 50, 66)):
        p.line([(6, y), (26 - k * 3, y)], hexc("#ffffff"), 4, edge=3)
    p.circle(60, 50, 32, hexc("#e53935"))
    p.d.arc([p.s(34), p.s(24), p.s(86), p.s(76)], 100, 260, fill=hexc("#b71c1c"), width=int(p.s(3)))
    p.shine(50, 38, 7)


def lava(p):
    p.poly([(4, 60), (20, 52), (36, 60), (52, 52), (68, 60), (84, 52), (96, 58), (96, 96), (4, 96)], hexc("#ff7043"))
    p.poly([(4, 76), (22, 70), (40, 77), (58, 70), (76, 77), (96, 71), (96, 96), (4, 96)], hexc("#ffca28"), edge=0)
    p.poly([(50, 6), (74, 32), (60, 32), (60, 46), (40, 46), (40, 32), (26, 32)], hexc("#ffffff"))


def coin_rush(p):
    for k, (cx, cy) in enumerate(((36, 72), (64, 72), (50, 50), (40, 28), (66, 34))):
        p.ellipse(cx - 16, cy - 16, cx + 16, cy + 16, hexc("#ffc107"))
        p.ellipse(cx - 9, cy - 10, cx + 9, cy + 10, hexc("#ffe082"), edge=0)
        p.rect(cx - 2.5, cy - 7, cx + 2.5, cy + 7, hexc("#ffb300"), r=1, edge=0)


def king_of_the_hill(p):
    p.ellipse(-10, 62, 110, 140, hexc("#66bb6a"))
    p.poly([(26, 62), (26, 30), (38, 44), (50, 22), (62, 44), (74, 30), (74, 62)], hexc("#ffd54f"))
    for x in (38, 50, 62):
        p.circle(x, 54, 3.5, hexc("#e53935"), edge=0)


def survival(p):
    p.poly(heart(50, 52, 2.6), hexc("#e53935"))
    p.line([(50, 24), (44, 42), (56, 54), (48, 72)], INK, 3, edge=0)
    p.shine(34, 38, 6)


def paint(p):
    # a paint roller over a fresh stripe
    p.rect(6, 70, 94, 90, hexc("#ff4fa3"), r=4)
    p.rect(18, 70, 40, 90, hexc("#4fc3ff"), r=0, edge=0)
    p.line([(70, 46), (82, 46), (82, 58), (52, 58), (52, 74)], hexc("#90a4ae"), 4)
    p.rect(18, 14, 82, 40, hexc("#ffd54f"), r=8)
    p.rect(18, 30, 82, 40, hexc("#ffb300"), r=4, edge=0)
    p.rect(46, 70, 58, 96, hexc("#6d4c41"), r=3)


def paint_walls(p):
    # two pillars, paint dripping down their facing sides
    p.rect(8, 10, 34, 94, hexc("#9aa3b0"), r=2)
    p.rect(66, 10, 92, 94, hexc("#9aa3b0"), r=2)
    p.rect(28, 10, 34, 70, hexc("#ff4fa3"), r=0, edge=0)
    p.circle(31, 72, 4, hexc("#ff4fa3"), edge=0)
    p.rect(66, 10, 72, 56, hexc("#4fc3ff"), r=0, edge=0)
    p.circle(69, 58, 4, hexc("#4fc3ff"), edge=0)
    p.rect(42, 40, 58, 60, hexc("#ffd54f"), r=6)       # a little splat in the air


def paint_blocks(p):
    # floating blocks in a checkerboard, some painted
    cols = ["#ff4fa3", "#8bc34a", "#4fc3ff", "#8bc34a", "#ffd54f", "#8bc34a"]
    for k, (x, y) in enumerate(((8, 66), (40, 66), (72, 66), (24, 36), (56, 36), (40, 8))):
        p.rect(x, y, x + 22, y + 20, hexc(cols[k]), r=3)


def paint_bounce(p):
    # a bounce block with a blob springing off it
    p.rect(20, 66, 80, 94, hexc("#ab47bc"), r=6)
    for x in (32, 50, 68):
        p.line([(x - 6, 80), (x, 74), (x + 6, 80)], hexc("#f3e5f5"), 3, edge=0)
    p.circle(50, 30, 16, hexc("#ff4fa3"))
    p.shine(44, 24, 4)
    for k, x in enumerate((30, 70)):
        p.line([(x, 56), (x + (6 if k else -6), 46)], hexc("#ffffff"), 3, edge=3)


def crumble(p):
    # a cracking block, bits falling off
    p.rect(14, 12, 86, 66, hexc("#a1887f"), r=3)
    p.line([(50, 12), (44, 30), (56, 42), (48, 66)], INK, 3, edge=0)
    p.line([(14, 40), (30, 36), (44, 30)], INK, 2.5, edge=0)
    for x, y, r in ((26, 80, 7), (52, 88, 5), (72, 78, 8), (40, 96, 4)):
        p.rect(x - r, y - r, x + r, y + r, hexc("#8d6e63"), r=1)


def remix(p):
    # two arrows chasing round a star
    for a0, col in ((200, "#42a5f5"), (20, "#ec407a")):
        a1 = a0 + 130
        box = [p.s(12), p.s(12), p.s(88), p.s(88)]
        p.d.arc([p.s(9), p.s(9), p.s(91), p.s(91)], a0 - 3, a1 + 3, fill=INK, width=int(p.s(20)))
        p.d.arc(box, a0, a1, fill=hexc(col), width=int(p.s(14)))
        a = math.radians(a1)
        cx, cy = 50 + 31 * math.cos(a), 50 + 31 * math.sin(a)
        tx, ty = -math.sin(a), math.cos(a)
        nx, ny = math.cos(a), math.sin(a)
        p.poly([(cx + nx * 17, cy + ny * 17), (cx - nx * 17, cy - ny * 17), (cx + tx * 24, cy + ty * 24)], hexc(col))
    p.poly(star(50, 50, 19, 8), hexc("#ffd54f"))


def party_night(p):
    # a crescent moon, a trophy cup and confetti
    p.circle(50, 50, 44, hexc("#3949ab"))
    for x, y, c in ((22, 34, "#ff80ab"), (80, 30, "#80d8ff"), (74, 68, "#b9f6ca"), (20, 64, "#ffd180"), (38, 16, "#ea80fc"), (64, 14, "#ffff8d")):
        p.circle(x, y, 3.6, hexc(c), edge=0)
    for x in (30, 70):
        p.circle(x, 42, 11, hexc("#ffb300"))
        p.circle(x, 42, 5, hexc("#3949ab"))
    p.poly([(30, 26), (70, 26), (67, 48), (58, 60), (42, 60), (33, 48)], hexc("#ffd54f"))
    p.poly([(46, 60), (54, 60), (56, 72), (44, 72)], hexc("#ffb300"))
    p.rect(34, 72, 66, 81, hexc("#8d6e63"))
    p.poly(star(50, 41, 11, 4.6), hexc("#fffde7"), edge=0)


ICONS = [remix, party_night, campaign, speedrun, battle_meadow, battle_castle, battle_zorb, potato, waves, laser_tag, race,
         rugby, dodgeball, lava, coin_rush, king_of_the_hill, survival, paint, paint_walls, paint_blocks, paint_bounce, crumble]


def build():
    for fn in ICONS:
        pen = Pen()
        fn(pen)
        pen.save(fn.__name__)
    return [fn.__name__ for fn in ICONS]


if __name__ == "__main__":
    print("mode icons:", ", ".join(build()))
