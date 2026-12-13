"""The wildflowers, in the ink style: KINDS kinds x COLOURS colours, one sheet.

    python tools/make_flowers.py   -> assets/gen/flowers.png

Rows are the kinds (KINDS order), columns the colours (COLOURS order). Each frame is FW x FH units drawn at
OUT px per unit, the stem's foot at the bottom middle. FlowerModels.FLOWER_KINDS / FLOWER_COLOURS are the same
lists (the islands' 3D flowers are these, modelled): keep them in step. Our own designs.
"""
import math
import os
import random

from PIL import Image

import inkstyle
from inkstyle import Sprite, mix

KINDS = ["daisy", "tulip", "sunburst", "bluebell", "poppy", "star", "cosmos", "lavender", "rose", "pom", "lily",
         "forgetmenot"]
COLOURS = ["#e8383d", "#b8203e", "#ff7a5c", "#ff9a2e", "#ffc23a", "#ffe14d", "#fff27a", "#b6e85a",
           "#6fe0b0", "#3fc8c8", "#5ec8ff", "#4a8cff", "#4e5ae0", "#8a5cf0", "#b46cff", "#e05ce0",
           "#ff4fa0", "#ff8fc8", "#ffb8a0", "#ffffff", "#fff0c8", "#d8b8ff", "#ff5a7a", "#a8f0ff"]
FW, FH = 24, 32
OUT = 3
STEM = "#4f9a3a"
LEAF = "#62b043"
SOFT = dict(halftone=False)


def _centre_for(col):
    """A middle that reads against the petals: brown on yellows, gold on the rest."""
    r, g, b = int(col[1:3], 16), int(col[3:5], 16), int(col[5:7], 16)
    return "#7a4a22" if r > 200 and g > 170 and b < 140 else "#ffc93a"


def _petal(s, cx, cy, ang, length, width, col, seed=0, tip=None):
    """One petal: a wobbly ellipse out from (cx, cy) along ang."""
    mx, my = cx + math.cos(ang) * length * 0.55, cy + math.sin(ang) * length * 0.55
    m = s.blob(mx, my, length * 0.55, width * 0.5, seed=seed, rot=ang)
    s.part(m, col, **SOFT)
    if tip:
        tx, ty = cx + math.cos(ang) * length * 0.8, cy + math.sin(ang) * length * 0.8
        s.part(s.blob(tx, ty, length * 0.18, width * 0.22, seed=seed + 7, rot=ang), tip, ink=False, outline=False,
               shade=False, halftone=False, rim=False)


def _stem(s, pts, leaves=((0.55, 1), (0.3, -1)), w=0.9):
    s.part(s.tube(pts, w, w * 0.8), STEM, **SOFT)
    segs = list(zip(pts, pts[1:]))
    total = sum(math.dist(a, b) for a, b in segs) or 1.0
    for t, side in leaves:
        run, want = 0.0, t * total  # the point t of the way up the stem (along it, so curved stems keep their leaves)
        lx, ly = pts[-1]
        for a, b in segs:
            seg = math.dist(a, b)
            if run + seg >= want and seg > 0:
                u = (want - run) / seg
                lx, ly = a[0] + (b[0] - a[0]) * u, a[1] + (b[1] - a[1]) * u
                break
            run += seg
        ang = -math.pi / 2 + side * 1.0
        s.part(s.blob(lx + math.cos(ang) * 2.6, ly + math.sin(ang) * 2.6 + 0.6, 3.0, 1.3, seed=int(t * 50) + side,
                      rot=ang), LEAF, **SOFT)
        s.stroke([(lx, ly), (lx + math.cos(ang) * 4.2, ly + math.sin(ang) * 4.2 + 0.6)], 0.25, 0.1,
                 color=mix(LEAF, "#1f3a18", 0.45))


def _dots(s, cx, cy, r, n, col, size=0.35, seed=1):
    rng = random.Random(seed)

    def fn(d, k):
        for i in range(n):
            a = rng.random() * math.tau
            q = math.sqrt(rng.random()) * r
            x, y = (cx + math.cos(a) * q) * k, (cy + math.sin(a) * q) * k
            rr = size * k
            d.ellipse((x - rr, y - rr, x + rr, y + rr), fill=inkstyle.rgb(col) + (255,))
    s.paint(fn)


def draw(kind, col, seed):
    s = Sprite(FW, FH, outer_ink=0.7, inner_ink=0.4, bottom_ink=0.2, out_k=OUT)
    rng = random.Random(seed)
    light, dark = mix(col, "#ffffff", 0.45), mix(col, "#3a1440", 0.3)
    centre = _centre_for(col)
    cx, cy = 12.0, 10.0
    sway = rng.uniform(-1.2, 1.2)
    if kind == "daisy":
        _stem(s, [(12, 32), (12 + sway * 0.5, 22), (cx, cy)])
        for i in range(12):
            _petal(s, cx, cy, i * math.tau / 12 + 0.1, 6.2, 1.9, col, seed=i, tip=light)
        s.part(s.blob(cx, cy, 2.4, 2.2, seed=3), centre)
        _dots(s, cx, cy, 1.6, 7, mix(centre, "#5a2a10", 0.5), 0.3, seed)
    elif kind == "tulip":
        _stem(s, [(12, 32), (12 + sway, 20), (cx, cy + 3)], leaves=((0.5, 1), (0.7, -1)))
        s.part(s.blob(cx - 2.6, cy + 0.5, 2.6, 5.0, seed=1, rot=0.25), dark)
        s.part(s.blob(cx + 2.6, cy + 0.5, 2.6, 5.0, seed=2, rot=-0.25), dark)
        s.part(s.blob(cx, cy + 1.0, 3.2, 5.4, seed=3, flat_bottom=cy + 5.4), col)
        s.stroke([(cx, cy - 2.5), (cx, cy + 4.5)], 0.25, 0.1, color=mix(col, "#3a1440", 0.5))
        s.gloss(cx - 1.2, cy - 1.0, 0.8, 2.0)
    elif kind == "sunburst":
        _stem(s, [(12, 32), (12 + sway * 0.4, 22), (cx, cy)], w=1.1)
        for i in range(14):
            _petal(s, cx, cy, i * math.tau / 14 + 0.22, 7.0, 2.2, dark, seed=i + 20)
        for i in range(14):
            _petal(s, cx, cy, i * math.tau / 14, 6.4, 2.0, col, seed=i, tip=light)
        s.part(s.blob(cx, cy, 3.4, 3.2, seed=5), "#6a3a1c")
        _dots(s, cx, cy, 2.6, 16, "#3a1e0e", 0.32, seed)
        _dots(s, cx - 0.6, cy - 0.6, 1.4, 5, "#c88a3a", 0.28, seed + 1)
    elif kind == "bluebell":
        # a stalk that arches over to the right, three bells hanging off it on little stalks
        arch = [(8 + sway * 0.3, 32), (8 + sway * 0.3, 20)]
        for i in range(9):
            a = math.pi - i * (math.pi * 0.85) / 8  # from straight up round to tipping down
            arch.append((14 + math.cos(a) * 6.0, 13 - math.sin(a) * 8.0))
        _stem(s, arch, leaves=((0.22, -1), (0.36, 1)), w=1.1)
        for i, (bx, by) in enumerate(((19.2, 14.0), (14.6, 11.4), (10.0, 13.4))):
            ay = 13 - math.sqrt(max(0.0, 1 - ((bx - 14) / 6.0) ** 2)) * 8.0
            s.stroke([(bx, ay + 0.3), (bx, by - 2.0)], 0.45, 0.35, color=STEM)
            s.part(s.blob(bx, by, 1.9, 2.4, seed=i, flat_bottom=by + 1.9), col)
            s.part(s.spikes(bx, by + 2.0, 1.3, 2.4, 5, a0=0.1, a1=math.pi - 0.1, seed=i), col, **SOFT)
            s.part(s.blob(bx, by + 2.0, 1.0, 0.45, seed=i + 3), dark, ink=False, outline=False, shade=False,
                   halftone=False, rim=False)
            s.gloss(bx - 0.7, by - 0.8, 0.5, 1.0)
    elif kind == "poppy":
        _stem(s, [(12, 32), (12 + sway, 21), (cx, cy + 1)])
        for i in range(4):
            _petal(s, cx, cy, i * math.tau / 4 + 0.4, 5.6, 6.0, col if i % 2 else dark, seed=i)
        for i in range(4):
            _petal(s, cx, cy, i * math.tau / 4 + 1.2, 4.6, 5.0, col, seed=i + 9, tip=light)
        s.part(s.blob(cx, cy, 2.0, 2.0, seed=4), "#2a1a2a")
        _dots(s, cx, cy, 2.6, 10, "#1f1420", 0.28, seed)
        s.part(s.blob(cx, cy, 0.9, 0.9, seed=6), "#7ad15a", **SOFT)
    elif kind == "star":
        _stem(s, [(12, 32), (12 + sway * 0.6, 21), (cx, cy)])
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.tau / 10
            r = 7.0 if i % 2 == 0 else 2.8
            pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
        s.part(s.poly(pts), col)
        for i in range(5):
            a = -math.pi / 2 + i * math.tau / 5
            s.stroke([(cx, cy), (cx + math.cos(a) * 4.8, cy + math.sin(a) * 4.8)], 0.3, 0.1, color=light)
        s.part(s.blob(cx, cy, 1.6, 1.6, seed=2), "#ffffff" if col != "#ffffff" else "#ffd84a")
    elif kind == "cosmos":
        _stem(s, [(12, 32), (12 + sway, 22), (cx, cy)], w=0.7)
        for i in range(8):
            a = i * math.tau / 8 + 0.2
            _petal(s, cx, cy, a, 6.6, 3.4, col, seed=i, tip=light)
            nx, ny = cx + math.cos(a) * 6.6, cy + math.sin(a) * 6.6
            s.part(s.blob(nx, ny, 0.7, 0.7, seed=i), "#000000", ink=False, outline=False, alpha=0)
            s.stroke([(cx + math.cos(a) * 1.8, cy + math.sin(a) * 1.8), (cx + math.cos(a) * 4.6, cy + math.sin(a) * 4.6)],
                     0.25, 0.1, color=dark)
        s.part(s.blob(cx, cy, 1.9, 1.9, seed=8), centre)
        _dots(s, cx, cy, 1.3, 6, "#c87a1a", 0.3, seed)
    elif kind == "lavender":
        _stem(s, [(12, 32), (12 + sway * 0.4, 16), (12 + sway * 0.6, 3)], leaves=((0.2, 1), (0.32, -1)), w=0.7)
        for i in range(9):
            y = 4.0 + i * 1.5
            w = 1.6 + (0.7 if 2 < i < 7 else 0.0)
            x = 12 + sway * 0.6 * (1 - i / 9)
            for side in (-1, 1):
                s.part(s.blob(x + side * w * 0.55, y, w * 0.6, 1.0, seed=i * 2 + side, rot=side * 0.4),
                       light if i % 2 else col)
    elif kind == "rose":
        _stem(s, [(12, 32), (12 + sway, 21), (cx, cy + 2)], leaves=((0.45, 1), (0.6, -1)))
        s.part(s.blob(cx, cy + 0.6, 5.4, 4.8, seed=1), dark)
        s.part(s.blob(cx, cy, 4.4, 4.0, seed=2), col)
        s.part(s.blob(cx + 0.4, cy - 0.4, 2.9, 2.6, seed=3), light)

        def swirl(d, k):
            pts = []
            for i in range(30):
                t = i / 29
                a = t * math.tau * 1.6
                r = 0.4 + t * 3.4
                pts.append(((cx + math.cos(a) * r) * k, (cy - 0.2 + math.sin(a) * r * 0.85) * k))
            d.line(pts, fill=inkstyle.rgb(mix(col, "#2a0f2a", 0.55)) + (255,), width=max(1, int(0.35 * k)))
        s.paint(swirl)
    elif kind == "pom":
        _stem(s, [(12, 32), (12 + sway, 20), (cx, cy + 2)], w=0.7)
        s.part(s.blob(cx, cy, 5.2, 5.0, seed=1), dark)
        rng2 = random.Random(seed)

        def puffs(d, k):
            for i in range(46):
                a = rng2.random() * math.tau
                q = math.sqrt(rng2.random()) * 4.4
                x, y = (cx + math.cos(a) * q) * k, (cy + math.sin(a) * q) * k
                r = (0.7 + rng2.random() * 0.4) * k
                c = light if (math.cos(a) * q + math.sin(a) * q) < -0.5 else col
                d.ellipse((x - r, y - r, x + r, y + r), fill=inkstyle.rgb(c) + (255,))
        s.paint(puffs)
    elif kind == "lily":
        _stem(s, [(12, 32), (12 + sway, 21), (cx, cy + 2)])
        for i in range(6):
            a = -math.pi / 2 + i * math.tau / 6 + 0.25
            _petal(s, cx, cy, a, 7.2, 2.6, col if i % 2 else light, seed=i)
            s.stroke([(cx, cy), (cx + math.cos(a) * 4.6, cy + math.sin(a) * 4.6)], 0.22, 0.08, color=dark)
        _dots(s, cx, cy, 3.2, 10, dark, 0.26, seed)
        for i in range(5):
            a = -math.pi / 2 + (i - 2) * 0.35
            ex, ey = cx + math.cos(a) * 5.0, cy + math.sin(a) * 5.0
            s.stroke([(cx, cy), (ex, ey)], 0.18, 0.18, color="#e8e0b0")
            s.part(s.blob(ex, ey, 0.6, 0.45, seed=i), "#c86a1a", **SOFT)
    elif kind == "forgetmenot":
        _stem(s, [(12, 32), (12 + sway, 20), (12, 12)], leaves=((0.4, 1), (0.55, -1)), w=0.7)
        for j, (fx, fy, r) in enumerate(((12, 10, 3.0), (7.2, 13.2, 2.4), (16.8, 12.8, 2.5), (9.5, 6.2, 2.2),
                                         (15.0, 6.6, 2.3))):
            for i in range(5):
                _petal(s, fx, fy, i * math.tau / 5 + j, r, r * 0.95, col, seed=j * 5 + i)
            s.part(s.blob(fx, fy, r * 0.32, r * 0.32, seed=j), "#ffe14d", **SOFT)
    return s.image()


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "assets", "gen", "flowers.png")
    fw, fh = FW * OUT, FH * OUT
    sheet = Image.new("RGBA", (fw * len(COLOURS), fh * len(KINDS)), (0, 0, 0, 0))
    for r, kind in enumerate(KINDS):
        for c, col in enumerate(COLOURS):
            sheet.alpha_composite(draw(kind, col, r * 100 + c), (c * fw, r * fh))
        print(kind, "done")
    sheet.save(out)
    print("wrote", out, sheet.size)


if __name__ == "__main__":
    main()
