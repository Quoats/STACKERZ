"""Ink-style parallax backgrounds: three 1920x1080 layers per theme (far, mid, near),
seamless horizontally (the game mirrors them every 1920 px), same roles as make_art.bg_layers.

Far layers: soft, sky-tinted, thin coloured ink. Near layers: dark, full plum ink.
Ridges get a warm rim under the ink line and a halftone band below it.
"""
import math
import random

from PIL import Image, ImageChops, ImageDraw

import inkstyle as ink
from inkstyle import mix, rgb

W, H = 1920, 1080
S = 2                       # supersampling
INK = rgb(ink.INK)


class Layer:
    def __init__(self, ink_amt=1.0, ink_w=6, tint=None):
        self.img = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.ink_col = INK if tint is None else tuple(mix(INK, tint, 1 - ink_amt))
        self.ink_w = ink_w

    def P(self, pts):
        return [(x * S, y * S) for x, y in pts]

    def poly(self, pts, col, outline=True, alpha=255):
        if alpha < 255:
            lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
            ImageDraw.Draw(lay).polygon(self.P(pts), fill=tuple(rgb(col)) + (alpha,))
            self.img.alpha_composite(lay)
        else:
            self.d.polygon(self.P(pts), fill=tuple(rgb(col)) + (255,))
        if outline:
            self.d.line(self.P(pts + pts[:1]), fill=self.ink_col + (255,), width=self.ink_w * S, joint="curve")

    def wrap(self, fn, x, *a):
        for dx in (-W, 0, W):
            if -400 < x + dx < W + 400:
                fn(x + dx, *a)

    def ellipse(self, x, y, rx, ry, col, outline=True, alpha=255):
        box = ((x - rx) * S, (y - ry) * S, (x + rx) * S, (y + ry) * S)
        if alpha < 255:
            lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
            ImageDraw.Draw(lay).ellipse(box, fill=tuple(rgb(col)) + (alpha,))
            self.img.alpha_composite(lay)
        else:
            self.d.ellipse(box, fill=tuple(rgb(col)) + (255,))
        if outline:
            self.d.ellipse(box, outline=self.ink_col + (255,), width=self.ink_w * S)

    def line(self, pts, col, w):
        self.d.line(self.P(pts), fill=tuple(rgb(col)) + (255,), width=int(w * S), joint="curve")

    def glow(self, x, y, r, col, a=110):
        lay = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        dd = ImageDraw.Draw(lay)
        for i in range(8, 0, -1):
            rr = r * i / 8
            dd.ellipse(((x - rr) * S, (y - rr) * S, (x + rr) * S, (y + rr) * S), fill=tuple(rgb(col)) + (int(a / 8),))
        self.img.alpha_composite(lay)

    def done(self):
        return self.img.resize((W, H), Image.LANCZOS)


def ridge(seed, amp, base, freqs):
    """A periodic hill line: returns a function x -> y (wraps every W)."""
    rng = random.Random(seed)
    waves = [(f, rng.uniform(0, math.tau), rng.uniform(0.5, 1.0)) for f in freqs]
    tot = sum(a for _, _, a in waves)

    def top(x):
        return base + amp * sum(a * math.sin(math.tau * f * x / W + p) for f, p, a in waves) / tot
    return top


def hill(L, top, col, rim=True, halftone=True, bottom=H + 10):
    pts = [(x, top(x)) for x in range(0, W + 1, 8)]
    L.poly(pts + [(W, bottom), (0, bottom)], col, outline=False)
    tn = ink.tones(col)
    if halftone:  # dots in a band under the crest
        lay = Image.new("L", L.img.size, 0)
        dd = ImageDraw.Draw(lay)
        band = [(x * S, (top(x) + 70) * S) for x in range(0, W + 1, 8)] + \
               [(x * S, (top(x) + 150) * S) for x in range(W, -1, -8)]
        dd.polygon(band, fill=255)
        dots = Image.new("L", L.img.size, 0)
        dd2 = ImageDraw.Draw(dots)
        sp_ = 26
        for row, y in enumerate(range(0, H * S, int(sp_ * 0.866))):
            for x in range((sp_ // 2) if row % 2 else 0, W * S, sp_):
                dd2.ellipse((x - 5, y - 5, x + 5, y + 5), fill=255)
        m = ImageChops.multiply(lay, dots)
        L.img.paste(Image.new("RGBA", L.img.size, tuple(tn["shade"]) + (255,)), (0, 0), m)
        deep = [(x, top(x) + 150) for x in range(0, W + 1, 8)]
        L.poly(deep + [(W, bottom), (0, bottom)], tn["shade"], outline=False)
    if rim:
        L.line([(x, top(x) + L.ink_w * 0.9) for x in range(0, W + 1, 8)], tn["rim"], L.ink_w * 0.9)
    L.line([(x, top(x)) for x in range(0, W + 1, 8)], L.ink_col, L.ink_w)


def cloud(L, x, y, s, col="#ffffff", alpha=235):
    for dx, dy, r in ((-1.0, 0.25, 0.55), (-0.35, -0.2, 0.7), (0.4, -0.05, 0.6), (1.0, 0.3, 0.45), (0.0, 0.35, 0.8)):
        L.ellipse(x + dx * s, y + dy * s * 0.6, r * s, r * s * 0.62, col, outline=True, alpha=alpha)
    L.ellipse(x, y + 0.36 * s, 1.3 * s, 0.28 * s, col, outline=False, alpha=alpha)


def round_tree(L, x, y, h, leaf, trunk="#5a3a2c"):
    L.poly([(x - 6, y + 4), (x - 4, y - h * 0.5), (x + 4, y - h * 0.5), (x + 6, y + 4)], trunk)
    r = h * 0.42
    L.ellipse(x, y - h * 0.72, r, r * 0.92, leaf)
    tn = ink.tones(leaf)
    L.ellipse(x - r * 0.3, y - h * 0.84, r * 0.4, r * 0.3, tn["rim"], outline=False)
    L.line([(x - r * 0.4, y - h * 0.62), (x, y - h * 0.7), (x + r * 0.3, y - h * 0.56)], tn["shade"], 4)


def pine(L, x, y, h, leaf, snow=None):
    for k, (yy, w) in enumerate(((0.0, 0.5), (0.3, 0.4), (0.58, 0.3))):
        base = y - h * yy
        L.poly([(x - h * w * 0.5, base), (x, base - h * 0.42), (x + h * w * 0.5, base)], leaf)
        if snow:
            L.poly([(x - h * w * 0.25, base - h * 0.2), (x, base - h * 0.42), (x + h * w * 0.25, base - h * 0.2)], snow,
                   outline=False)


def dead_tree(L, x, y, h, col):
    L.line([(x, y), (x - 3, y - h * 0.5), (x + 2, y - h)], col, 10)
    L.line([(x - 2, y - h * 0.55), (x - h * 0.3, y - h * 0.85), (x - h * 0.42, y - h * 0.8)], col, 6)
    L.line([(x + 1, y - h * 0.7), (x + h * 0.28, y - h * 1.0), (x + h * 0.36, y - h * 0.96)], col, 5)


def tower(L, x, base, h, col, win="#ffcf5a"):
    L.poly([(x - 34, base), (x - 34, base - h), (x + 34, base - h), (x + 34, base)], col)
    L.poly([(x - 44, base - h), (x, base - h - 90), (x + 44, base - h)], col)
    L.poly([(x - 8, base - h + 50), (x - 8, base - h + 80), (x + 8, base - h + 80), (x + 8, base - h + 50)], win,
           outline=False)
    L.glow(x, base - h + 65, 40, win, 70)


# ============================================================================ themes

def meadow():
    sky = "#9cc7e0"
    far = Layer(0.35, 5, sky)
    for cx, cy, s in ((240, 160, 110), (800, 100, 90), (1320, 220, 120), (1720, 120, 80)):
        far.wrap(lambda x, y=cy, s=s: cloud(far, x, y, s), cx)
    top = ridge(1, 160, 600, (1, 2, 5))
    hill(far, top, "#8ab8d8")
    for x in range(0, W, 8):
        if top(x) < 520:
            far.line([(x, top(x) + 4), (x + 8, top(x + 8) + 4)], "#eef6ff", 18)
    mid = Layer(0.7, 6, "#79c36a")
    top = ridge(2, 120, 760, (1, 3, 4))
    hill(mid, top, "#79c36a")
    for tx in range(40, W, 150):
        mid.wrap(lambda x: round_tree(mid, x, top(x % W) + 6, 110 + (x * 7) % 40, "#4f9f45"), tx)
    near = Layer(1.0, 8)
    base = ridge(3, 50, 950, (2, 5, 7))

    def bushy(x):  # the bushes are bumps in the near hill's own outline
        y = base(x)
        for bx in range(0, W + 92, 92):
            for c in (bx - W, bx, bx + W):
                dx = x - c
                if abs(dx) < 44:
                    y = min(y, base(c) + 8 - math.sqrt(44 * 44 - dx * dx) * 0.68)
        return y
    hill(near, bushy, "#3f8f3a")
    return [far, mid, near]


def cave():
    far = Layer(0.4, 5, "#241b33")
    far.poly([(0, 0), (W, 0), (W, H), (0, H)], "#241b33", outline=False)
    for sx in range(20, W, 76):
        ln = 80 + (sx * 37) % 200
        far.wrap(lambda x, l=ln: far.poly([(x - 28, 0), (x, l), (x + 28, 0)], "#33284a"), sx)
        ln2 = 60 + (sx * 53) % 160
        far.wrap(lambda x, l=ln2: far.poly([(x - 32, H), (x + 8, H - l), (x + 36, H)], "#33284a"), sx + 36)
    mid = Layer(0.7, 6, "#3b2f4f")
    for px_ in range(120, W, 360):
        mid.wrap(lambda x: mid.poly([(x - 50, 0), (x + 50, 0), (x + 40, H), (x - 44, H)], "#3b2f4f"), px_)
        for dx, dy, h in ((-14, 600, 70), (16, 660, 50)):
            mid.wrap(lambda x, dx=dx, dy=dy, h=h: (mid.glow(x + dx, dy, 60, "#7fd0ff", 60),
                                                    mid.poly([(x + dx - 14, dy), (x + dx, dy - h), (x + dx + 14, dy)], "#5fb0ef")),
                     px_)
    near = Layer(1.0, 8)
    top = ridge(4, 40, 1000, (2, 5))
    bot = ridge(5, 40, 72, (3, 4))
    hill(near, top, "#1a1326", halftone=False)
    pts = [(x, bot(x)) for x in range(0, W + 1, 8)]
    near.poly([(0, -10), (W, -10)] + pts[::-1], "#1a1326", outline=False)
    near.line(pts, near.ink_col, 8)
    return [far, mid, near]


def snow():
    far = Layer(0.35, 5, "#c9dbee")
    top = ridge(6, 280, 560, (1, 2, 3, 7))
    hill(far, top, "#c9dbee")
    for x in range(0, W, 8):
        far.line([(x, top(x) + 6), (x + 8, top(x + 8) + 6)], "#f4f9ff", 30)
    mid = Layer(0.7, 6, "#e8f1fb")
    top = ridge(7, 100, 800, (1, 3))
    hill(mid, top, "#e8f1fb")
    for tx in range(30, W, 116):
        mid.wrap(lambda x: pine(mid, x, top(x % W) + 8, 130, "#3f6f5f", "#f4f9ff"), tx)
    near = Layer(1.0, 8)
    top = ridge(8, 40, 980, (2, 3, 6))
    hill(near, top, "#ffffff")
    return [far, mid, near]


def castle():
    far = Layer(0.4, 5, "#3a2a4a")
    far.ellipse(1520, 200, 72, 72, "#f4e2c0", alpha=230)
    far.glow(1520, 200, 200, "#f4e2c0", 60)
    for tx in range(80, W, 280):
        h = 360 + (tx * 31) % 240
        far.wrap(lambda x, hh=h: tower(far, x, H + 10, hh, "#3a2a4a"), tx)
    mid = Layer(0.7, 6, "#4a3a5a")
    mid.poly([(0, 480), (W, 480), (W, H), (0, H)], "#4a3a5a", outline=False)
    for bx in range(0, W, 96):
        mid.poly([(bx, 480), (bx, 432), (bx + 56, 432), (bx + 56, 480)], "#4a3a5a")
    for y in range(528, H, 48):
        mid.line([(0, y), (W, y)], "#3b2d49", 4)
    for wx in range(120, W, 240):
        mid.wrap(lambda x: (mid.poly([(x - 32, 740), (x - 32, 620), (x, 588), (x + 32, 620), (x + 32, 740)], "#22182c"),
                            mid.line([(x, 600), (x, 740)], "#4a3a5a", 8)), wx)
    mid.line([(0, 480), (W, 480)], mid.ink_col, 6)
    near = Layer(1.0, 8)
    for px_ in range(160, W, 480):
        near.wrap(lambda x: (near.poly([(x - 56, -10), (x + 56, -10), (x + 56, H + 10), (x - 56, H + 10)], "#2a1f33"),
                             near.poly([(x - 72, -10), (x + 72, -10), (x + 72, 40), (x - 72, 40)], "#2a1f33"),
                             near.poly([(x - 72, H - 56), (x + 72, H - 56), (x + 72, H + 10), (x - 72, H + 10)], "#2a1f33")), px_)
    return [far, mid, near]


def haunt():
    far = Layer(0.4, 5, "#2a2140")
    for sx in range(28, W, 92):
        far.ellipse(sx, (sx * 37) % 480, 3, 3, "#e8e0ff", outline=False, alpha=200)
    far.glow(1360, 280, 260, "#f2ecd2", 60)
    far.ellipse(1360, 280, 136, 136, "#f2ecd2")
    far.ellipse(1408, 248, 30, 30, "#ddd4b4", outline=False)
    far.ellipse(1320, 336, 20, 20, "#ddd4b4", outline=False)
    top = ridge(21, 100, 800, (1, 3))
    hill(far, top, "#2a2140", halftone=False)
    mx, my = 480, top(480) - 16
    far.poly([(mx - 104, my), (mx - 104, my - 120), (mx + 104, my - 120), (mx + 104, my)], "#2a2140")
    for tx_, th_ in ((mx - 104, 208), (mx + 72, 184), (mx - 16, 248)):
        far.poly([(tx_, my - 100), (tx_, my - th_), (tx_ + 40, my - th_), (tx_ + 40, my - 100)], "#2a2140")
        far.poly([(tx_ - 12, my - th_), (tx_ + 20, my - th_ - 56), (tx_ + 52, my - th_)], "#2a2140")
    for wx_, wy_ in ((mx - 64, my - 80), (mx + 24, my - 80), (mx - 4, my - 184)):
        far.poly([(wx_, wy_), (wx_ + 16, wy_), (wx_ + 16, wy_ + 20), (wx_, wy_ + 20)], "#ffcf5a", outline=False)
        far.glow(wx_ + 8, wy_ + 10, 30, "#ffcf5a", 60)
    mid = Layer(0.7, 6, "#1d1730")
    top = ridge(22, 72, 888, (1, 2, 5))
    hill(mid, top, "#1d1730", halftone=False)
    for tx in range(64, W, 212):
        mid.wrap(lambda x: dead_tree(mid, x, top(x % W) + 6, 180, "#1d1730"), tx)
    near = Layer(1.0, 8)
    top = ridge(23, 32, 1000, (2, 5))
    hill(near, top, "#120e20", halftone=False)
    for gx in range(40, W, 164):
        near.wrap(lambda x: (near.poly([(x - 20, top(x % W) + 6), (x - 20, top(x % W) - 50), (x, top(x % W) - 70),
                                        (x + 20, top(x % W) - 50), (x + 20, top(x % W) + 6)], "#120e20")), gx)
    fog = ridge(24, 24, 944, (1, 3))
    lay = Layer(1.0, 0)
    pts = [(x, fog(x)) for x in range(0, W + 1, 8)]
    near.poly(pts + [(W, fog(W) + 40), (0, fog(0) + 40)], "#b8b0d8", outline=False, alpha=50)
    return [far, mid, near]


def manor():
    far = Layer(0.4, 5, "#2e1a2c")
    far.poly([(0, 0), (W, 0), (W, H), (0, H)], "#2e1a2c", outline=False)
    for x in range(0, W, 48):
        far.line([(x, 0), (x, H)], "#35203a", 12)
    for wx in range(160, W, 480):
        far.wrap(lambda x: (far.poly([(x - 56, 480), (x - 56, 200), (x, 140), (x + 56, 200), (x + 56, 480)], "#3b3a6a"),
                            far.line([(x, 160), (x, 480)], "#2e1a2c", 8), far.line([(x - 56, 320), (x + 56, 320)], "#2e1a2c", 8),
                            far.line([(x + 10, 200), (x - 8, 280), (x + 14, 290), (x - 4, 380)], "#e8e0ff", 4)), wx)
    mid = Layer(0.7, 6, "#3a2234")
    for px_ in range(320, W, 480):
        mid.wrap(lambda x: (mid.poly([(x - 60, 420), (x + 60, 420), (x + 60, 580), (x - 60, 580)], "#b08a50"),
                            mid.poly([(x - 46, 434), (x + 46, 434), (x + 46, 566), (x - 46, 566)], "#3a2440", outline=False),
                            mid.ellipse(x, 500, 26, 34, "#5a4a5a", outline=False),
                            mid.glow(x - 10, 494, 14, "#ff5a4a", 120), mid.glow(x + 10, 494, 14, "#ff5a4a", 120),
                            mid.ellipse(x - 10, 494, 4, 4, "#ff8a6a", outline=False),
                            mid.ellipse(x + 10, 494, 4, 4, "#ff8a6a", outline=False)), px_)
    mid.line([(0, 860), (W, 700)], "#6a4632", 14)
    for x in range(0, W, 80):
        mid.line([(x, 860 - x * 160 / W), (x, 940 - x * 160 / W)], "#6a4632", 8)
    near = Layer(1.0, 8)
    for px_ in range(200, W, 640):
        near.wrap(lambda x: near.poly([(x - 60, -10), (x + 60, -10), (x + 60, H + 10), (x - 60, H + 10)], "#1a0f1c"), px_)
    pts = [(x, 40 + 14 * math.sin(x / W * math.tau * 24)) for x in range(0, W + 1, 4)]
    near.poly([(0, -10), (W, -10)] + pts[::-1], "#6a1e2a")
    return [far, mid, near]


def west():
    far = Layer(0.4, 5, "#e09060")
    for mx, w, h in ((160, 280, 280), (680, 200, 380), (1080, 360, 240), (1640, 240, 340)):
        far.wrap(lambda x, w=w, h=h: far.poly([(x - w / 2 - 40, H), (x - w / 2, H - h * 0.9 - 300), (x + w / 2, H - h * 0.9 - 300),
                                               (x + w / 2 + 40, H)], "#d88a5a"), mx)
    mid = Layer(0.7, 6, "#c86a3a")
    top = ridge(31, 80, 820, (1, 2, 4))
    hill(mid, top, "#c86a3a")
    for cx in range(90, W, 260):
        def cactus(x):
            y = top(x % W) + 6
            mid.poly([(x - 10, y), (x - 10, y - 110), (x, y - 122), (x + 10, y - 110), (x + 10, y)], "#4f9a4c")
            mid.poly([(x - 10, y - 60), (x - 34, y - 60), (x - 34, y - 92), (x - 24, y - 96), (x - 24, y - 72), (x - 10, y - 72)], "#4f9a4c")
        mid.wrap(cactus, cx)
    near = Layer(1.0, 8)
    top = ridge(32, 40, 980, (2, 5))
    hill(near, top, "#8a4a2a")
    for fx in range(0, W, 120):
        near.wrap(lambda x: near.poly([(x - 6, top(x % W) + 4), (x - 6, top(x % W) - 50), (x + 6, top(x % W) - 50),
                                       (x + 6, top(x % W) + 4)], "#6a4a34"), fx)
    near.line([(x, top(x) - 34) for x in range(0, W + 1, 8)], "#6a4a34", 8)
    return [far, mid, near]


def pirate():
    far = Layer(0.35, 5, "#7ac0f0")
    for cx, cy, s in ((300, 180, 100), (1100, 120, 130), (1600, 220, 90)):
        far.wrap(lambda x, y=cy, s=s: cloud(far, x, y, s), cx)
    far.poly([(0, 640), (W, 640), (W, H), (0, H)], "#3a8ad8", outline=False)
    far.line([(0, 640), (W, 640)], "#2a6ab8", 6)
    for y in (700, 780, 880):
        for x in range(0, W, 160):
            far.line([(x + (y % 3) * 30, y), (x + 60 + (y % 3) * 30, y)], "#8ac8f8", 4)
    sx = 1400  # a distant ship
    far.poly([(sx - 110, 630), (sx + 110, 630), (sx + 80, 660), (sx - 80, 660)], "#4a3a3a")
    far.line([(sx, 630), (sx, 450)], "#4a3a3a", 8)
    far.poly([(sx + 6, 470), (sx + 90, 520), (sx + 6, 600)], "#ece4d4")
    mid = Layer(0.7, 6, "#5ab84a")
    top = ridge(41, 60, 830, (1, 3))
    hill(mid, top, "#e2c88a")
    for px_ in range(160, W, 340):
        def palm(x):
            y = top(x % W) + 4
            mid.line([(x, y), (x + 14, y - 80), (x + 6, y - 160)], "#8a6a44", 14)
            for a in (-2.6, -2.0, -1.2, -0.5):
                mid.line([(x + 6, y - 160), (x + 6 + math.cos(a) * 90, y - 160 + math.sin(a) * 40 + 40)], "#4caf3a", 14)
        mid.wrap(palm, px_)
    near = Layer(1.0, 8)
    top = ridge(42, 36, 990, (2, 5))
    hill(near, top, "#c89a5a")
    return [far, mid, near]


def desert():
    far = Layer(0.35, 5, "#e8c890")
    far.glow(320, 220, 240, "#fff1c8", 90)
    far.ellipse(320, 220, 80, 80, "#fff1c8")
    for px_, s in ((920, 280), (1320, 200), (1680, 144)):
        far.wrap(lambda x, s=s: (far.poly([(x - s, H - 330), (x, H - 330 - s * 0.9), (x + s, H - 330)], "#d8b07a"),
                                 far.poly([(x, H - 330 - s * 0.9), (x + s, H - 330), (x + s * 0.2, H - 330)], "#c8925a",
                                          outline=False)), px_)
    far.poly([(0, H - 330), (W, H - 330), (W, H), (0, H)], "#e2c080", outline=False)
    mid = Layer(0.7, 6, "#e8c078")
    top = ridge(51, 90, 800, (1, 2, 3))
    hill(mid, top, "#e8c078")
    for ox in range(240, W, 560):
        mid.wrap(lambda x: mid.poly([(x - 20, top(x % W) + 6), (x - 14, top(x % W) - 140), (x, top(x % W) - 160),
                                     (x + 14, top(x % W) - 140), (x + 20, top(x % W) + 6)], "#c8925a"), ox)
    near = Layer(1.0, 8)
    top = ridge(52, 44, 990, (2, 4))
    hill(near, top, "#d8a85a")
    return [far, mid, near]


def alien():
    far = Layer(0.4, 5, "#2a1a5a")
    for sx in range(16, W, 52):
        far.ellipse(sx, (sx * 53) % 600, 2 + sx % 3, 2 + sx % 3, "#e8e0ff", outline=False, alpha=210)
    far.glow(1440, 260, 220, "#8a4ad8", 70)
    far.ellipse(1440, 260, 120, 120, "#8a4ad8")
    far.line([(1260, 300), (1620, 220)], "#c8a8ff", 14)
    far.ellipse(360, 160, 36, 36, "#8affc8")
    top = ridge(61, 100, 760, (1, 3))
    hill(far, top, "#2a1a5a", halftone=False)
    mid = Layer(0.7, 6, "#3a2a6a")
    for sx, h in ((160, 360), (480, 520), (800, 280), (1200, 440), (1560, 600)):
        mid.wrap(lambda x, h=h: (mid.poly([(x - 40, H), (x - 14, H - h), (x, H - h - 60), (x + 14, H - h), (x + 40, H)], "#3a2a6a"),
                                 mid.glow(x, H - h - 40, 40, "#7aff5a", 90),
                                 mid.ellipse(x, H - h - 40, 8, 8, "#c8ff8a", outline=False)), sx)
    near = Layer(1.0, 8)
    top = ridge(62, 40, 980, (2, 5))
    hill(near, top, "#4a3a6a", halftone=False)
    near.line([(x, top(x) + 10) for x in range(0, W + 1, 8)], "#7aff5a", 10)
    for gx in range(80, W, 220):
        near.wrap(lambda x: near.line([(x, top(x % W) + 4), (x + 10, top(x % W) - 50), (x - 6, top(x % W) - 90)], "#8a4ad8", 14), gx)
    return [far, mid, near]


THEMES = {"meadow": meadow, "cave": cave, "snow": snow, "castle": castle, "haunt": haunt, "manor": manor, "west": west,
          "pirate": pirate, "desert": desert, "alien": alien}


def build(theme):
    """The three layers (far, mid, near) as 1920x1080 RGBA images."""
    return [L.done() for L in THEMES[theme]()]
