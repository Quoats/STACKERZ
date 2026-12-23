"""The slot machine's symbols, the hearts and the mystery chests: assets/gen/lucky.png, drawn by script (smooth, inked).

One sheet of 192 px cells, 6 across, in ORDER (LuckyArt.CELLS in scripts/ui/lucky_art.gd reads it the same way):
Lucky Slots' reels and menu, the item stands' chests, the 1-UP house's cards, and the buildings on the islands.
    python tools/make_lucky_art.py
"""
import math
import os

from PIL import Image, ImageChops, ImageDraw, ImageFilter

CELL, SS, COLS = 192, 4, 6
N = CELL * SS
INK = (31, 20, 32)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "gen", "lucky.png")
ORDER = ["cherry", "lemon", "grapes", "bell", "clover", "horseshoe", "star", "diamond", "seven", "coin", "coins", "heart",
         "heart2", "heart3", "question", "card", "chest", "chest_open", "crown", "sparkle"]


def P(v):
    return v * N / 100.0


class Pic:
    """Drawn in a 100 x 100 space: parts go on one by one, then finish() puts the ink round the lot."""

    def __init__(self):
        self.im = Image.new("RGBA", (N, N), (0, 0, 0, 0))

    def mask(self, fn):
        m = Image.new("L", (N, N), 0)
        fn(ImageDraw.Draw(m))
        return m

    def grow(self, m, r):
        return m.filter(ImageFilter.GaussianBlur(P(r))).point(lambda v: 255 if v > 22 else 0).filter(ImageFilter.GaussianBlur(3))

    def part(self, m, top, low, line=0.9, shade=0.5, gloss=None):
        """Mask `m` filled top to bottom, a cool shade up its lower right edge, a light on its upper left, a thin line round it."""
        if line:
            self.im.paste(INK + (255,), (0, 0), self.grow(m, line))
        box = m.getbbox() or (0, 0, N, N)
        grad = Image.linear_gradient("L").resize((N, max(box[3] - box[1], 1)))
        g = Image.new("L", (N, N), 0)
        g.paste(grad, (0, box[1]))
        self.im.paste(Image.composite(Image.new("RGBA", (N, N), low + (255,)), Image.new("RGBA", (N, N), top + (255,)), g), (0, 0), m)
        if shade:
            inner = ImageChops.offset(m, -int(P(4)), -int(P(4))).filter(ImageFilter.GaussianBlur(P(1.6)))
            edge = ImageChops.subtract(m, inner).point(lambda v: int(v * shade))
            self.im.paste((60, 20, 80, 255), (0, 0), ImageChops.multiply(edge, m))
            inner = ImageChops.offset(m, int(P(2.4)), int(P(2.4))).filter(ImageFilter.GaussianBlur(P(1.0)))
            rim = ImageChops.multiply(ImageChops.subtract(m, inner), m).point(lambda v: int(v * 0.55))
            self.im.paste((255, 250, 225, 255), (0, 0), rim)
        for (x, y, w, h, a) in gloss or []:
            s = self.mask(lambda d: d.ellipse([P(x - w), P(y - h), P(x + w), P(y + h)], fill=255)).rotate(a, center=(P(x), P(y)))
            s = ImageChops.multiply(s.filter(ImageFilter.GaussianBlur(P(0.6))), m).point(lambda v: int(v * 0.85))
            self.im.paste((255, 255, 255, 255), (0, 0), s)

    def finish(self):
        a = self.im.getchannel("A").point(lambda v: 255 if v > 90 else 0)
        out = Image.new("RGBA", (N, N), INK + (0,))
        out.paste(INK + (255,), (0, 0), self.grow(a, 1.9))
        out.alpha_composite(self.im)
        # (premultiplied while it's shrunk, so no dark or light fringe)
        r, g, b, al = out.split()
        pre = Image.merge("RGBA", [ImageChops.multiply(c, al) for c in (r, g, b)] + [al]).resize((CELL, CELL), Image.LANCZOS)
        px = [(min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a), a) if a else INK + (0,)
              for r, g, b, a in pre.get_flattened_data()]
        pre.putdata(px)
        return pre


def pts(l):
    return [(P(x), P(y)) for x, y in l]


def ell(p, x, y, rx, ry, rot=0):
    m = p.mask(lambda d: d.ellipse([P(x - rx), P(y - ry), P(x + rx), P(y + ry)], fill=255))
    return m.rotate(rot, center=(P(x), P(y)), resample=Image.BICUBIC) if rot else m


def poly(p, l, soft=0.0):
    m = p.mask(lambda d: d.polygon(pts(l), fill=255))
    if soft:  # (rounded corners)
        m = m.filter(ImageFilter.GaussianBlur(P(soft))).point(lambda v: max(0, min(255, (v - 118) * 16)))
    return m


def join(*ms):
    out = ms[0]
    for m in ms[1:]:
        out = ImageChops.lighter(out, m)
    return out


def curve(p, l, w):
    return p.mask(lambda d: (d.line(pts(l), fill=255, width=int(P(w)), joint="curve"),
                             [d.ellipse([P(x - w / 2), P(y - w / 2), P(x + w / 2), P(y + w / 2)], fill=255) for x, y in (l[0], l[-1])]))


def bez(a, b, c, n=24):
    return [((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * b[0] + t * t * c[0], (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * b[1] + t * t * c[1])
            for t in [i / n for i in range(n + 1)]]


def heart_pts(cx, cy, s):
    out = []
    for i in range(121):
        t = math.tau * i / 120
        out.append((cx + s * math.sin(t) ** 3, cy - s * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 16.0))
    return out


def star_pts(cx, cy, r, inner=0.5, n=5, turn=0.0):
    return [(cx + math.sin(turn + math.pi * i / n) * (r if i % 2 == 0 else r * inner),
             cy - math.cos(turn + math.pi * i / n) * (r if i % 2 == 0 else r * inner)) for i in range(n * 2)]


GOLD, GOLD2 = (255, 222, 92), (232, 142, 30)


def cherry():
    p = Pic()
    p.part(join(curve(p, bez((33, 62), (38, 32), (62, 17)), 4.6), curve(p, bez((68, 66), (70, 38), (62, 17)), 4.6)), (120, 190, 70), (62, 128, 50), shade=0)
    leaf = poly(p, bez((60, 18), (74, 2), (93, 15)) + bez((93, 15), (78, 32), (60, 18)))
    p.part(leaf, (132, 220, 84), (52, 150, 62))
    for x, y in ((31, 70), (68, 73)):
        p.part(ell(p, x, y, 20, 20), (255, 84, 84), (196, 14, 52), gloss=[(x - 8, y - 9, 5, 3.4, 35)])
    return p


def lemon():
    p = Pic()
    m = join(ell(p, 50, 54, 35, 26, 24), ell(p, 17, 68, 9, 7, 30), ell(p, 83, 40, 9, 7, 30)).filter(ImageFilter.GaussianBlur(P(2.4))).point(lambda v: max(0, min(255, (v - 118) * 16)))
    p.part(poly(p, bez((70, 24), (72, 4), (92, 9)) + bez((92, 9), (90, 26), (70, 24))), (132, 220, 84), (52, 150, 62))
    p.part(m, (255, 240, 96), (246, 178, 26), gloss=[(36, 43, 9, 4, 30), (52, 37, 2.6, 2, 30)])
    return p


def grapes():
    p = Pic()
    p.part(curve(p, bez((50, 24), (48, 12), (58, 6)), 5), (150, 104, 60), (96, 62, 40), shade=0)
    p.part(poly(p, bez((50, 20), (66, 0), (88, 14)) + bez((88, 14), (74, 34), (50, 20))), (132, 220, 84), (52, 150, 62))
    for x, y in ((50, 82), (38, 68), (62, 68), (26, 53), (50, 54), (74, 53), (36, 38), (62, 38)):
        p.part(ell(p, x, y, 13, 13), (198, 118, 255), (104, 40, 190), line=0.7, gloss=[(x - 4.5, y - 5, 3.2, 2.3, 35)])
    return p


def bell():
    p = Pic()
    p.part(ell(p, 50, 84, 10, 10), (255, 204, 70), (196, 100, 22))
    p.part(ell(p, 50, 15, 8, 8), GOLD, GOLD2)
    body = [(50, 14)] + bez((50, 14), (76, 16), (77, 46)) + bez((77, 46), (78, 66), (90, 74)) + [(10, 74)] + bez((10, 74), (22, 66), (23, 46)) + bez((23, 46), (24, 16), (50, 14))
    p.part(poly(p, body), GOLD, GOLD2, gloss=[(37, 38, 4, 12, -12)])
    p.part(poly(p, [(7, 70), (93, 70), (93, 81), (7, 81)], 1.6), (255, 232, 130), (222, 124, 26))
    return p


def clover():
    p = Pic()
    p.part(curve(p, bez((50, 54), (54, 80), (68, 93)), 6), (96, 200, 90), (30, 116, 62), shade=0)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        m = poly(p, heart_pts(50, 50, 20)).rotate(0)
        cx, cy = 50 + math.cos(a) * 21.5, 47 + math.sin(a) * 21.5
        m = Image.new("L", (N, N), 0)
        turn = a + math.pi / 2
        q = [(cx + (x * math.cos(turn) - y * math.sin(turn)), cy + (x * math.sin(turn) + y * math.cos(turn))) for x, y in heart_pts(0, -1.5, 19.5)]
        p.part(poly(p, q), (124, 236, 112), (28, 158, 78), gloss=[(cx - 5, cy - 6, 3.6, 2.4, 35)])
    return p


def horseshoe():
    p = Pic()
    def arc(d, r, c=255):
        d.pieslice([P(50 - r), P(46 - r), P(50 + r), P(46 + r)], 125, 55, fill=c)
    ring = p.mask(lambda d: d.ellipse([P(10), P(6), P(90), P(86)], fill=255))
    hole = p.mask(lambda d: (d.ellipse([P(30), P(26), P(70), P(68)], fill=255), d.polygon(pts([(36, 58), (64, 58), (71, 100), (29, 100)]), fill=255)))
    m = ImageChops.subtract(join(ring, poly(p, [(14, 60), (86, 60), (84, 92), (16, 92)], 1.5)), hole)
    m = m.filter(ImageFilter.GaussianBlur(P(1.6))).point(lambda v: max(0, min(255, (v - 118) * 16)))
    p.part(m, (150, 214, 255), (52, 96, 206), gloss=[(25, 30, 4, 9, -35)])
    for a in (200, 236, 270, 304, 340):
        x, y = 50 + 30 * math.cos(math.radians(a)), 47 + 30 * math.sin(math.radians(a))
        p.part(ell(p, x, y, 3, 3), GOLD, GOLD2, line=0.5, shade=0)
    for x in (22, 78):
        p.part(ell(p, x, 74, 3, 3), GOLD, GOLD2, line=0.5, shade=0)
    return p


def star():
    p = Pic()
    p.part(poly(p, star_pts(50, 54, 45, 0.52), 2.4), (255, 240, 110), (250, 158, 24), gloss=[(41, 34, 3.6, 7, 20)])
    for x in (42, 58):
        p.part(ell(p, x, 54, 3.4, 6.6), (60, 34, 50), INK, line=0, shade=0)
        p.part(ell(p, x - 0.8, 51, 1.3, 1.8), (255, 255, 255), (255, 255, 255), line=0, shade=0)
    return p


def diamond():
    p = Pic()
    top, girdle, tip = 22, 42, 90
    p.part(poly(p, [(26, top), (74, top), (94, girdle), (50, tip), (6, girdle)], 0.8), (150, 240, 255), (40, 140, 240), shade=0.35)
    def facet(l, col, a):
        im = Image.new("RGBA", (N, N), col + (255,))
        p.im.paste(im, (0, 0), poly(p, l).point(lambda v: int(v * a)))
    facet([(26, top), (38, girdle), (6, girdle)], (255, 255, 255), 0.55)
    facet([(38, girdle), (62, girdle), (50, tip)], (255, 255, 255), 0.35)
    facet([(38, girdle), (50, top), (62, girdle)], (255, 255, 255), 0.7)
    facet([(62, girdle), (94, girdle), (50, tip)], (20, 60, 190), 0.35)
    facet([(74, top), (94, girdle), (62, girdle)], (30, 90, 220), 0.25)
    return p


def seven():
    p = Pic()
    body = [(14, 12), (88, 12), (88, 27)] + bez((88, 27), (62, 52), (58, 90)) + [(34, 90)] + bez((34, 90), (40, 56), (60, 34)) + [(32, 34), (28, 42), (14, 42)]
    p.part(poly(p, [(x + (0), y + 1) for x, y in body], 1.6), GOLD, GOLD2, line=1.4)
    m = poly(p, body, 1.6)
    inner = m.filter(ImageFilter.GaussianBlur(P(2.4))).point(lambda v: max(0, min(255, (v - 214) * 12)))
    p.part(inner, (255, 74, 74), (190, 8, 48), line=0.5, gloss=[(44, 21, 20, 2.4, 0)])
    return p


def _coin(p, x, y, r):
    p.part(ell(p, x, y, r, r), GOLD, GOLD2)
    p.part(ell(p, x, y, r * 0.74, r * 0.74), (255, 206, 66), (246, 170, 44), line=0.35, shade=0.3)
    p.part(poly(p, star_pts(x, y + r * 0.03, r * 0.46, 0.5), 0.6), (255, 246, 170), (255, 224, 110), line=0.35, shade=0)


def coin():
    p = Pic()
    _coin(p, 50, 50, 42)
    return p


def coins():
    p = Pic()
    for x, y, r in ((30, 66, 24), (70, 66, 24), (50, 36, 25)):
        _coin(p, x, y, r)
    return p


def _heart(p, x, y, s):
    p.part(poly(p, heart_pts(x, y, s)), (255, 104, 128), (208, 14, 62), gloss=[(x - s * 0.46, y - s * 0.42, s * 0.2, s * 0.13, 35)])


def heart():
    p = Pic()
    _heart(p, 50, 47, 42)
    return p


def heart2():
    p = Pic()
    _heart(p, 35, 38, 29)
    _heart(p, 64, 60, 31)
    return p


def heart3():
    p = Pic()
    _heart(p, 30, 35, 23)
    _heart(p, 70, 35, 23)
    _heart(p, 50, 65, 28)
    return p


def question():
    p = Pic()
    arc = [(50 + 19 * math.cos(math.radians(a)), 34 + 19 * math.sin(math.radians(a))) for a in range(-190, 62, 6)]
    m = join(*[ell(p, x, y, 7.2, 7.2) for x, y in arc + bez(arc[-1], (51, 54), (50, 66))], ell(p, 50, 85, 8.6, 8.6))
    p.part(m, (255, 240, 130), (250, 158, 30))
    return p


def card():
    p = Pic()
    r = p.mask(lambda d: d.rounded_rectangle([P(15), P(5), P(85), P(95)], P(9), fill=255))
    p.part(r, (255, 252, 240), (232, 220, 226), shade=0.2)
    q = p.mask(lambda d: d.rounded_rectangle([P(20.5), P(10.5), P(79.5), P(89.5)], P(6), fill=255))
    p.part(q, (92, 214, 150), (24, 142, 116), line=0.4, shade=0.3)
    for i in range(3):
        for k in range(4):
            x, y = 31 + i * 19 + (0 if k % 2 == 0 else 9.5), 21 + k * 19
            if x < 74:
                m = ImageChops.multiply(poly(p, heart_pts(x, y, 5.6)), q).point(lambda v: int(v * 0.4))
                p.im.paste((255, 255, 255, 255), (0, 0), m)
    _heart(p, 50, 49, 17)
    return p


def _chest(p, is_open):
    wood, wood2 = (186, 104, 226), (108, 46, 160)
    if is_open:
        p.part(poly(p, [(14, 44), (20, 8), (80, 8), (86, 44)], 2.6), wood2, (66, 24, 104))
        p.part(poly(p, [(22, 40), (27, 15), (73, 15), (78, 40)], 2), (56, 20, 80), (34, 14, 52), line=0.4, shade=0)
        glow = ell(p, 50, 42, 34, 15).filter(ImageFilter.GaussianBlur(P(3)))
        p.im.paste((255, 226, 110, 255), (0, 0), ImageChops.multiply(glow, p.im.getchannel("A")))
        p.part(poly(p, [(10, 43), (90, 43), (86, 91), (14, 91)], 2.4), wood, wood2)
    else:
        lid = [(11, 47)] + bez((11, 47), (11, 14), (34, 13)) + [(66, 13)] + bez((66, 13), (89, 14), (89, 47))
        p.part(poly(p, [(12, 46), (88, 46), (85, 91), (15, 91)], 2.4), wood, wood2)
        p.part(poly(p, lid, 1.4), (212, 138, 246), (136, 62, 190), gloss=[(36, 23, 13, 2.4, -6)])
    y0 = 46 if is_open else 14
    for x in (22, 78):
        p.part(poly(p, [(x - 4.4, y0 + 3), (x + 4.4, y0 + 3), (x + 4.4, 90), (x - 4.4, 90)], 1), GOLD, GOLD2, line=0.6, shade=0.3)
    p.part(poly(p, [(8, 43), (92, 43), (92, 52), (8, 52)], 1.4), GOLD, GOLD2, line=0.7, shade=0.3)
    if not is_open:
        p.part(p.mask(lambda d: d.rounded_rectangle([P(39), P(40), P(61), P(68)], P(5), fill=255)), (255, 236, 130), GOLD2)
        p.part(join(ell(p, 50, 51, 4, 4), poly(p, [(48, 52), (52, 52), (54, 62), (46, 62)])), (70, 36, 70), INK, line=0, shade=0)


def chest():
    p = Pic()
    _chest(p, False)
    return p


def chest_open():
    p = Pic()
    _chest(p, True)
    return p


def crown():
    p = Pic()
    p.part(poly(p, [(16, 78), (11, 32), (32, 52), (50, 18), (68, 52), (89, 32), (84, 78)], 1.8), GOLD, GOLD2)
    p.part(poly(p, [(15, 74), (85, 74), (84, 88), (16, 88)], 1.6), (255, 232, 130), (222, 124, 26))
    for x, y, c in ((12, 29, 1), (50, 15, 1), (88, 29, 1)):
        p.part(ell(p, x, y, 6, 6), (255, 104, 128), (208, 14, 62), line=0.6)
    for x, c in ((30, (90, 190, 255)), (50, (255, 90, 110)), (70, (110, 230, 130))):
        p.part(ell(p, x, 81, 4, 4), c, tuple(int(v * 0.7) for v in c), line=0.5, shade=0)
    return p


def sparkle():
    p = Pic()
    p.im.paste((255, 255, 255, 255), (0, 0), poly(p, star_pts(50, 50, 46, 0.2, 4), 0.6))
    return p


def main():
    rows = math.ceil(len(ORDER) / COLS)
    sheet = Image.new("RGBA", (COLS * CELL, rows * CELL), INK + (0,))
    for i, name in enumerate(ORDER):
        pic = globals()[name]()
        cell = pic.finish() if name != "sparkle" else pic.im.resize((CELL, CELL), Image.LANCZOS)
        # (a clear edge round every cell: nothing bleeds in from next door when it's drawn small)
        room = Image.new("RGBA", (CELL, CELL), INK + (0,))
        room.paste(cell.resize((CELL - 16, CELL - 16), Image.LANCZOS), (8, 8))
        sheet.paste(room, (i % COLS * CELL, i // COLS * CELL))
    sheet.save(OUT)
    print("lucky.png", sheet.size)


if __name__ == "__main__":
    main()
