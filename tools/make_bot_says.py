"""The bubbles over a bot's head when it's got something to say (BotPal.SAYS, drawn by PassHints in a level and
MapPlayer on an island): a round white speech bubble with a dark outline and a picture in it. One row, in the order of
BotPal.SAYS: a note, an exclamation mark, a heart, a laughing face, two sleepy Zs, a waving hand, a brain.
Run: python tools/make_bot_says.py [out_dir]
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

CELL = 128
K = 6  # drawn this much bigger, then brought down smooth
INK = (24, 18, 40, 255)


class Pen:
    """Draws in a cell's own units (0..128), onto a picture K times as big."""

    def __init__(self):
        self.im = Image.new("RGBA", (CELL * K, CELL * K), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)

    def dot(self, x, y, r, c, ry=None, turn=0.0):
        ry = r if ry is None else ry
        if turn == 0.0:
            self.d.ellipse([(x - r) * K, (y - ry) * K, (x + r) * K, (y + ry) * K], fill=c)
            return
        pts = []
        for i in range(72):
            a = i * math.tau / 72
            px, py = math.cos(a) * r, math.sin(a) * ry
            pts.append(((x + px * math.cos(turn) - py * math.sin(turn)) * K, (y + px * math.sin(turn) + py * math.cos(turn)) * K))
        self.d.polygon(pts, fill=c)

    def stroke(self, pts, r, c, r1=None):
        """A line with round ends and joins, `r` thick each way (to `r1` at its end)."""
        r1 = r if r1 is None else r1
        n = len(pts) - 1
        for i in range(n):
            (ax, ay), (bx, by) = pts[i], pts[i + 1]
            steps = max(int(math.hypot(bx - ax, by - ay) * 2.5), 2)
            for s in range(steps + 1):
                t = s / steps
                w = r + (r1 - r) * (i + t) / n
                self.dot(ax + (bx - ax) * t, ay + (by - ay) * t, w, c)

    def shape(self, pts, c):
        self.d.polygon([(x * K, y * K) for x, y in pts], fill=c)


def arc(x, y, r, a0, a1, n=24, ry=None):
    ry = r if ry is None else ry
    return [(x + math.cos(a0 + (a1 - a0) * i / n) * r, y + math.sin(a0 + (a1 - a0) * i / n) * ry) for i in range(n + 1)]


def bubble():
    """The bubble itself: white, a touch of blue towards the bottom, a dark outline and a tail."""
    p = Pen()
    tail = lambda g: [(46 - g, 92), (82 + g, 92), (64, 122 + g * 1.6)]
    p.dot(64, 56, 54, INK)
    p.shape(tail(5.0), INK)
    body = Pen()
    body.dot(64, 56, 48.5, (255, 255, 255, 255))
    body.shape(tail(-0.5), (255, 255, 255, 255))
    shade = Image.new("RGBA", body.im.size)
    sd = ImageDraw.Draw(shade)
    for y in range(CELL * K):
        t = min(max((y / K - 40) / 70.0, 0.0), 1.0)
        sd.line([(0, y), (CELL * K, y)], fill=(int(255 - 34 * t), int(255 - 26 * t), 255, 255))
    p.im.paste(shade, (0, 0), body.im.getchannel("A"))
    return p


def two_tone(p, draw, main, light, shift=(-2.0, -2.6)):
    """A shape with an ink edge, its colour, and a lighter top left."""
    edge = Pen()
    draw(edge, INK, 3.2)
    p.im.alpha_composite(edge.im)
    base = Pen()
    draw(base, main, 0.0)
    p.im.alpha_composite(base.im)
    top = Pen()
    draw(top, light, -2.4)
    moved = Image.new("RGBA", top.im.size)
    moved.paste(top.im, (int(shift[0] * K), int(shift[1] * K)))
    a = moved.getchannel("A")
    keep = base.im.getchannel("A")
    a = Image.composite(a, Image.new("L", a.size, 0), keep)
    a = a.filter(ImageFilter.GaussianBlur(1.2 * K)).point(lambda v: int(v * 0.75))
    a = Image.composite(a, Image.new("L", a.size, 0), keep)
    moved.putalpha(a)
    p.im.alpha_composite(moved)
    p.d = ImageDraw.Draw(p.im)


def note(p):
    def draw(q, c, g):
        q.dot(50, 75, 12.5 + g, c, 9.5 + g, -0.35)
        q.stroke([(60.5, 72), (60.5, 32)], 3.4 + g, c)
        q.stroke([(60.5, 32), (69, 39), (78, 46), (80, 58)], 4.6 + g, c, 2.6 + g)
    two_tone(p, draw, (150, 92, 255, 255), (214, 184, 255, 255))


def spot(p):
    def draw(q, c, g):
        q.stroke([(64, 29), (64, 62)], 9.5 + g, c, 5.0 + g)
        q.dot(64, 82, 8.0 + g, c)
    two_tone(p, draw, (255, 158, 20, 255), (255, 222, 130, 255))


def heart(p):
    def draw(q, c, g):
        pts = []
        for i in range(120):
            t = i * math.tau / 120
            x = 16 * math.sin(t) ** 3
            y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
            s = 1.95 + g * 0.115
            pts.append((64 + x * s, 55 + y * s))
        q.shape(pts, c)
    two_tone(p, draw, (255, 66, 104, 255), (255, 176, 192, 255))


def laugh(p):
    def draw(q, c, g):
        q.dot(64, 56, 33 + g, c)
    two_tone(p, draw, (255, 204, 44, 255), (255, 240, 160, 255))
    for x in (51, 77):  # (eyes shut, laughing)
        p.stroke(arc(x, 52, 7.0, math.pi * 1.08, math.pi * 1.92, 16, 8.0), 2.3, INK)
    mouth = [(45, 60)] + arc(64, 60, 19, 0.0, math.pi, 30, 20) + [(45, 60)]
    p.shape([(x, y) for x, y in mouth], INK)
    inner = arc(64, 62, 15.6, 0.0, math.pi, 30, 15.0)
    p.shape(inner, (176, 36, 66, 255))
    p.shape([(49.5, 61.6), (78.5, 61.6), (77.0, 67.0), (51.0, 67.0)], (255, 255, 255, 255))
    p.dot(64, 75.5, 8.5, (255, 120, 140, 255), 4.0)


def sleepy(p):
    def z(q, x, y, s, r, c):
        q.stroke([(x - s, y - s), (x + s, y - s), (x - s, y + s), (x + s, y + s)], r, c)

    def draw(q, c, g):
        z(q, 53, 65, 14.5, 4.6 + g, c)
        z(q, 82, 40, 8.5, 3.4 + g, c)
    two_tone(p, draw, (64, 150, 255, 255), (176, 216, 255, 255))


def wave(p):
    turn = math.radians(-14)

    def at(x, y):
        return (62 + x * math.cos(turn) - y * math.sin(turn), 62 + x * math.sin(turn) + y * math.cos(turn))

    def draw(q, c, g):
        q.stroke([at(-7, 8), at(7, 8)], 11.5 + g, c)
        q.stroke([at(-7, 14), at(5, 15)], 9.0 + g, c)
        for x, top, r in ((-13.5, -18, 4.3), (-4.6, -25, 4.6), (4.6, -24, 4.6), (13.2, -16, 4.2)):
            q.stroke([at(x * 0.92, 4), at(x, top)], r + g, c)
        q.stroke([at(14, 12), at(25, -1)], 4.8 + g, c)
    two_tone(p, draw, (255, 206, 92, 255), (255, 242, 190, 255))
    for x in (-9.0, 0.0, 9.0):  # (between the fingers)
        p.stroke([at(x * 0.94, -2), at(x, -12)], 0.9, (150, 96, 20, 255))
    p.stroke(arc(62, 62, 41, math.radians(196), math.radians(222), 12), 2.0, (110, 160, 235, 255))
    p.stroke(arc(62, 62, 41, math.radians(-44), math.radians(-18), 12), 2.0, (110, 160, 235, 255))


def brain(p):
    """From the front, its two halves all in folds (MenuGlyph's "brain", at 0.72)."""
    k = 72.0

    def at(x, y):
        return 64 + (x - 0.5) * k, 57 + (y - 0.52) * k

    def draw(q, c, g):
        for x, y, r in ((0.37, 0.24, 0.15), (0.23, 0.38, 0.155), (0.19, 0.57, 0.145), (0.28, 0.73, 0.15), (0.42, 0.79, 0.12), (0.36, 0.5, 0.22)):
            for m in (-1, 1):
                q.dot(*at(0.5 + m * (0.5 - x), y), r * k + g, c)
    two_tone(p, draw, (255, 142, 186, 255), (255, 206, 224, 255))
    fold = (186, 62, 120, 255)
    for m in (-1, 1):
        for x, y, rx, ry, a0, a1 in ((0.17, 0.3, 0.11, 0.1, 20, 200), (0.26, 0.52, 0.13, 0.1, 180, 340), (0.19, 0.72, 0.11, 0.1, 170, 340)):
            cx, cy = at(0.5 + m * x, y)
            p.stroke(arc(cx, cy, rx * k, math.radians(a0), math.radians(a1), 16, ry * k), 1.7, fold)
    p.stroke([at(0.5, 0.14), at(0.5, 0.88)], 1.9, INK)


# --- the bot commands' pictures (WheelInput.BOT_KINDS, PassHints.signal_texture): no bubble, bigger ---

def figure(q, x, y, s, c, g):
    """A little person: a head over round shoulders."""
    q.dot(x, y - 13 * s, 10.5 * s + g, c)
    q.stroke([(x - 8 * s, y + 9 * s), (x + 8 * s, y + 9 * s)], 8.0 * s + g, c)


def arrow(q, pts, r, head, c, g):
    """A line that ends in an arrow's head."""
    q.stroke(pts, r + g, c)
    (ax, ay), (bx, by) = pts[-2], pts[-1]
    a = math.atan2(by - ay, bx - ax)
    for t in (2.45, -2.45):
        q.stroke([(bx, by), (bx + math.cos(a + t) * head, by + math.sin(a + t) * head)], r + g, c)


BLUE, PALE_BLUE = (64, 150, 255, 255), (176, 216, 255, 255)
GREEN, PALE_GREEN = (66, 196, 92, 255), (188, 244, 190, 255)
GOLD, PALE_GOLD = (255, 190, 36, 255), (255, 238, 160, 255)
RED, PALE_RED = (255, 74, 84, 255), (255, 182, 178, 255)
VIOLET, PALE_VIOLET = (150, 92, 255, 255), (214, 184, 255, 255)
STEEL, PALE_STEEL = (196, 210, 232, 255), (255, 255, 255, 255)


def c_attack(p):
    def blade(q, c, g):
        q.stroke([(50, 78), (90, 38)], 9.0 + g, c, 7.0 + g)
        q.shape([(80 - g, 32 - g), (106 + g * 1.5, 22 - g * 1.5), (96 + g, 48 + g)], c)
    two_tone(p, blade, STEEL, PALE_STEEL)
    two_tone(p, lambda q, c, g: (q.stroke([(34, 66), (62, 94)], 6.0 + g, c), q.stroke([(46, 82), (29, 99)], 6.5 + g, c), q.dot(27, 101, 7.5 + g, c)), RED, PALE_RED)


def c_here(p):
    two_tone(p, lambda q, c, g: figure(q, 88, 60, 1.35, c, g), GREEN, PALE_GREEN)
    two_tone(p, lambda q, c, g: arrow(q, [(18, 64), (34, 64), (52, 64)], 6.5, 19, c, g), GOLD, PALE_GOLD)


def c_wait(p):
    def sign(q, c, g):
        q.shape([(64 + math.cos(math.radians(22.5 + 45 * i)) * (46 + g), 64 + math.sin(math.radians(22.5 + 45 * i)) * (46 + g)) for i in range(8)], c)
    two_tone(p, sign, RED, PALE_RED)
    for x in (50, 78):
        p.stroke([(x, 46), (x, 82)], 7.0, (255, 255, 255, 255))


def c_stack(p):
    two_tone(p, lambda q, c, g: figure(q, 54, 90, 1.15, c, g), BLUE, PALE_BLUE)
    two_tone(p, lambda q, c, g: figure(q, 54, 42, 1.15, c, g), GREEN, PALE_GREEN)
    two_tone(p, lambda q, c, g: (q.stroke([(100, 34), (100, 58)], 5.5 + g, c), q.stroke([(88, 46), (112, 46)], 5.5 + g, c)), GOLD, PALE_GOLD)


def c_stack_all(p):
    for y, c1, c2 in ((101, BLUE, PALE_BLUE), (70, GREEN, PALE_GREEN), (39, GOLD, PALE_GOLD)):
        two_tone(p, lambda q, c, g: figure(q, 46, y, 0.84, c, g), c1, c2)
    two_tone(p, lambda q, c, g: arrow(q, [(94, 102), (94, 60), (94, 28)], 6.5, 21, c, g), VIOLET, PALE_VIOLET)


def c_throw(p):
    two_tone(p, lambda q, c, g: figure(q, 32, 90, 1.1, c, g), BLUE, PALE_BLUE)
    two_tone(p, lambda q, c, g: arrow(q, arc(72, 78, 34, math.radians(196), math.radians(338), 20, 46) , 6.0, 20, c, g), GOLD, PALE_GOLD)


def c_coins(p):
    for x, y, r in ((46, 82, 25), (84, 76, 25), (63, 44, 27)):
        two_tone(p, lambda q, c, g: q.dot(x, y, r + g, c), GOLD, PALE_GOLD)
        p.stroke([(x, y - r * 0.38), (x, y + r * 0.38)], 4.0, (190, 112, 12, 255))


def c_lead(p):
    two_tone(p, lambda q, c, g: q.stroke([(40, 20), (40, 108)], 5.0 + g, c), STEEL, PALE_STEEL)
    two_tone(p, lambda q, c, g: q.shape([(44 - g, 20 - g * 1.4), (106 + g * 2.2, 43), (44 - g, 68 + g * 1.4)], c), GREEN, PALE_GREEN)


def c_copy(p):
    two_tone(p, lambda q, c, g: figure(q, 82, 58, 1.3, c, g), PALE_VIOLET, (255, 255, 255, 255))
    two_tone(p, lambda q, c, g: figure(q, 48, 74, 1.45, c, g), VIOLET, PALE_VIOLET)


def c_dance(p):
    def draw(q, c, g):
        q.dot(40, 92, 15 + g, c, 11.5 + g, -0.35)
        q.dot(90, 82, 15 + g, c, 11.5 + g, -0.35)
        q.stroke([(52, 88), (52, 34)], 4.5 + g, c)
        q.stroke([(102, 78), (102, 24)], 4.5 + g, c)
        q.stroke([(52, 36), (102, 26)], 8.0 + g, c)
    two_tone(p, draw, (255, 92, 170, 255), (255, 200, 226, 255))


def main(out_dir=None):
    out = out_dir or os.path.join(os.path.dirname(__file__), "..", "assets", "gen")
    row = [note, spot, heart, laugh, sleepy, wave, brain]
    sheet = Image.new("RGBA", (CELL * len(row), CELL), (0, 0, 0, 0))
    for i, what in enumerate(row):
        p = bubble()
        what(p)
        sheet.paste(p.im.resize((CELL, CELL), Image.LANCZOS), (i * CELL, 0))
    sheet.save(os.path.join(out, "bot_says.png"), optimize=True)
    print("wrote bot_says.png", sheet.size)
    row = [c_attack, c_here, c_wait, c_stack, c_stack_all, c_throw, c_coins, c_lead, c_copy, c_dance]  # (WheelInput.BOT_KINDS)
    sheet = Image.new("RGBA", (CELL * len(row), CELL), (0, 0, 0, 0))
    for i, what in enumerate(row):
        p = Pen()
        what(p)
        sheet.paste(p.im.resize((CELL, CELL), Image.LANCZOS), (i * CELL, 0))
    sheet.save(os.path.join(out, "bot_commands.png"), optimize=True)
    print("wrote bot_commands.png", sheet.size)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
