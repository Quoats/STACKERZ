"""Second half of make_art.py: characters and props as sprite sheets.

Each sheet is one horizontal strip of equal-size frames. build() returns the
atlas entries: {name: {path, w, h, anims: {anim: [first, count, fps, loop]}}}.
Frame sizes below are native pixels (scaled by SCALE in the PNG).
"""
import math
import os
import sys

from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
import tex_fit  # noqa: E402  (strips too wide for phones wrap onto rows)

C = None  # Canvas class, injected by build()
## Room round each frame's drawing, in art pixels: its sides and its top (feet stay on the bottom row), so a
## wing tip, a nose or an outline running to the frame's edge isn't cut off (tools/check_sprite_edges.py).
## inkstyle.PAD is the ink sheets' twin: the same, so the two styles' frames stay the same size.
PAD = 6
BOSS_PAD = 10  # (the bosses lean far out of their frames mid-attack: more room; ink_bosses uses it too)
PC = None  # the padded Canvas (made in build())


def padded_class(base):
    """A Canvas drawn `pad` pixels in from its sides and top: same coordinates for whoever draws on it."""
    class Padded(base):
        def __init__(self, w, h, pad=PAD):
            base.__init__(self, w + 2 * pad, h + pad)
            self.ox = self.oy = pad

        def px(self, x, y, c):
            base.px(self, int(x) + self.ox, int(y) + self.oy, c)

        def get(self, x, y):
            return base.get(self, int(x) + self.ox, int(y) + self.oy)

        def rect(self, x, y, w, h, c):
            base.rect(self, x + self.ox, y + self.oy, w, h, c)

        def ellipse(self, cx, cy, rx, ry, c):
            base.ellipse(self, cx + self.ox, cy + self.oy, rx, ry, c)

        def poly(self, pts, c):
            base.poly(self, [(x + self.ox, y + self.oy) for x, y in pts], c)

        def paste(self, other, x, y):
            base.paste(self, other, x + self.ox - getattr(other, "ox", 0), y + self.oy - getattr(other, "oy", 0))

        def flipped(self):
            c = Padded.__new__(Padded)
            c.w, c.h, c.ox, c.oy = self.w, self.h, self.ox, self.oy
            c.a = self.a[:, ::-1].copy()
            return c
    return Padded
H = None  # hexc
S = None  # shade
SCALE = 2
OUT = ""
ATLAS = {}

INK = None
CLEAR = (0, 0, 0, 0)


def cv(w, h):
    return PC(w, h)


def sheet(name, frames, anims, scale=None):
    k = scale or SCALE  # the bosses (make_bosses.py) are drawn at full size: 1
    w, h = frames[0].w, frames[0].h
    img = Image.new("RGBA", (w * k * len(frames), h * k))
    for i, f in enumerate(frames):
        img.paste(f.image(k), (i * w * k, 0))
    img, cols = tex_fit.wrap(img, w * k, h * k, len(frames))
    path = os.path.join(OUT, "sprites", name + ".png")
    img.save(path)
    ATLAS[name] = {"path": f"res://assets/gen/sprites/{name}.png", "w": w * k, "h": h * k, "anims": anims}
    if cols:
        ATLAS[name]["cols"] = cols


def eyes(c, x, y, gap=4, look=1, h=3, white=None, pupil=None):
    white = white or H("#ffffff")
    pupil = pupil or H("#1a1a1a")
    for ex in (x, x + gap):
        c.rect(ex, y, 2, h, white)
        c.rect(ex + (1 if look > 0 else 0), y + 1, 1, h - 1, pupil)


def finish(c, ink=None):
    c.outline(ink or INK)
    return c


# ============================================================================
# Enemies
# ============================================================================

def walker_frames(skin):
    frames = []
    for f in range(3):  # walk0, walk1, squash
        c = cv(20, 20)
        sq = f == 2
        if skin == "slime":
            body = H("#58c84a")
            if sq:
                c.ellipse(10, 16.5, 9, 3.5, body)
                c.ellipse(8, 15.5, 4, 1.2, S(body, 1.35))
                c.rect(6, 15, 2, 1, H("#1a1a1a"))
                c.rect(12, 15, 2, 1, H("#1a1a1a"))
            else:
                squish = 0.6 if f == 1 else 0.0
                c.ellipse(10, 12.5 + squish, 8 + squish, 7 - squish, body)
                c.ellipse(7, 9 + squish, 3, 2, S(body, 1.4))
                c.px(6, 8 + int(squish), H("#ffffff"))
                eyes(c, 7, 11, gap=5)
                c.rect(8, 16, 4, 1, S(body, 0.55))
        elif skin == "beetle":
            shell = H("#7a4fd0")
            if sq:
                c.ellipse(10, 17, 9, 3, shell)
                c.rect(5, 16, 10, 1, S(shell, 1.4))
            else:
                leg = 1 if f == 1 else -1
                for lx in (5, 10, 15):
                    c.line(lx, 15, lx + leg, 18, H("#2a2a2a"))
                c.ellipse(11, 11, 8, 6, shell)
                c.line(11, 5, 11, 16, S(shell, 0.6))
                c.ellipse(8, 9, 3, 2, S(shell, 1.4))
                c.ellipse(4, 13, 3.5, 3, H("#3a3a4a"))
                c.rect(2, 12, 2, 2, H("#ffe14d"))
                c.line(3, 10, 1, 7, H("#3a3a4a"))
        elif skin == "penguin":
            body = H("#2b3a55")
            if sq:
                c.ellipse(10, 17, 9, 3, body)
                c.ellipse(10, 17, 5, 2, H("#f4f9ff"))
            else:
                bob = 1 if f == 1 else 0
                c.ellipse(10, 11 + bob, 7, 8, body)
                c.ellipse(9, 12 + bob, 4.5, 6, H("#f4f9ff"))
                eyes(c, 6, 7 + bob, gap=4)
                c.poly([(4, 10 + bob), (1, 11 + bob), (4, 12 + bob)], H("#ff9a2a"))
                c.rect(6 - bob, 18, 3, 2, H("#ff9a2a"))
                c.rect(11 + bob, 18, 3, 2, H("#ff9a2a"))
        elif skin == "goblin":
            skin_c = H("#7fb04a")
            if sq:
                c.ellipse(10, 17, 9, 3, skin_c)
                c.rect(5, 15, 10, 2, H("#6a3a2a"))
            else:
                leg = 1 if f == 1 else 0
                c.rect(6, 14, 3, 5 - leg, H("#4a3a2a"))
                c.rect(11, 14, 3, 4 + leg, H("#4a3a2a"))
                c.rect(5, 9, 10, 6, H("#8a4a3a"))
                c.ellipse(10, 7, 6, 5, skin_c)
                c.poly([(5, 5), (1, 2), (1, 5), (5, 9)], skin_c)
                c.poly([(15, 5), (19, 2), (19, 5), (15, 9)], skin_c)
                eyes(c, 6, 5, gap=5, h=2, white=H("#ffe14d"))
                c.rect(8, 9, 4, 1, H("#2a1a0e"))
        elif skin == "pumpkin":
            body = H("#e8781e")
            if sq:
                c.ellipse(10, 17, 9, 3, body)
                c.rect(6, 16, 8, 1, H("#ffe14d"))
            else:
                hop = 1 if f == 1 else 0
                c.rect(6, 16 - hop, 2, 3 + hop, H("#3a5a24"))
                c.rect(12, 16, 2, 3, H("#3a5a24"))
                c.ellipse(10, 11 - hop, 8, 6.5, body)
                c.ellipse(6, 11 - hop, 2.5, 5, S(body, 1.2))
                c.ellipse(14, 11 - hop, 2.5, 5, S(body, 0.85))
                c.rect(9, 3 - hop, 2, 3, H("#4a6a2a"))
                c.poly([(5, 10 - hop), (8, 10 - hop), (7, 7 - hop)], H("#ffe14d"))
                c.poly([(12, 10 - hop), (15, 10 - hop), (13, 7 - hop)], H("#ffe14d"))
                for x in (6, 9, 12):
                    c.rect(x, 13 - hop, 2, 2, H("#ffe14d"))
        elif skin == "cactus":  # Wild West: a grumpy little cactus in boots
            g = H("#4caf50")
            if sq:
                c.ellipse(10, 17, 9, 3, g)
                c.rect(5, 16, 10, 1, S(g, 1.3))
                for x in (6, 10, 14):
                    c.px(x, 14, H("#f0f0d0"))
            else:
                step = 1 if f == 1 else 0
                c.rect(6, 17, 3, 3 - step, H("#8a5a32"))
                c.rect(11, 17, 3, 2 + step, H("#8a5a32"))
                c.ellipse(10, 11, 5.5, 7, g)
                c.rect(2, 8 - step, 3, 6, g)
                c.rect(4, 12 - step, 3, 2, g)
                c.rect(15, 7 + step, 3, 5, g)
                c.rect(14, 11 + step, 2, 2, g)
                c.rect(11, 5, 1, 12, S(g, 1.25))
                for x, y in ((5, 9), (15, 10), (7, 15), (13, 6), (3, 10)):
                    c.px(x, y, H("#f0f0d0"))
                eyes(c, 6, 8, gap=4, look=-1)
                c.rect(6, 7, 3, 1, S(g, 0.45))
                c.rect(7, 13, 4, 1, S(g, 0.5))
                c.poly([(9, 4), (11, 1), (12, 5)], H("#ff5a8a"))
        elif skin == "crab":  # Pirate Cove: a snappy red crab
            r = H("#e2453c")
            if sq:
                c.ellipse(10, 17, 9, 3, r)
                c.rect(3, 15, 3, 2, r)
                c.rect(14, 15, 3, 2, r)
            else:
                snap = 1 if f == 1 else 0
                for lx, d in ((5, -1), (7, -1), (13, 1), (15, 1)):
                    c.line(lx, 14, lx + d * 2, 18 - snap * (lx % 2), S(r, 0.7))
                c.ellipse(10, 12, 7, 4.5, r)
                c.ellipse(8, 10.5, 3, 1.5, S(r, 1.3))
                for cx, arm in ((3, 5), (17, 15)):
                    c.line(arm, 12, cx, 9, r)
                    c.circle(cx, 7 - snap, 2.8, r)
                    c.poly([(cx - 1, 4 - snap), (cx + 1, 4 - snap), (cx, 7 - snap)], CLEAR)  # the pincer's gap
                c.rect(7, 5, 1, 4, S(r, 0.8))
                c.rect(12, 5, 1, 4, S(r, 0.8))
                c.rect(6, 3, 3, 3, H("#ffffff"))
                c.rect(11, 3, 3, 3, H("#ffffff"))
                c.px(6, 4, H("#1a1a1a"))
                c.px(11, 4, H("#1a1a1a"))
                c.rect(8, 14, 4, 1, S(r, 0.55))
        elif skin == "scarab":  # Sunscorch Desert: a jewelled scarab
            shell, gold = H("#2a9a8a"), H("#f2b632")
            if sq:
                c.ellipse(10, 17, 9, 3, shell)
                c.rect(5, 16, 10, 1, gold)
            else:
                leg = 1 if f == 1 else -1
                for lx in (6, 11, 16):
                    c.line(lx, 15, lx + leg, 18, H("#1a2a2a"))
                c.ellipse(11, 11, 8, 6, shell)
                c.line(11, 5, 11, 16, gold)
                c.ellipse(8, 9, 3, 2, S(shell, 1.5))
                c.ellipse(4, 13, 3.5, 3, H("#1a3a3a"))
                c.poly([(2, 11), (0, 6), (4, 10)], gold)
                c.rect(2, 12, 2, 2, H("#ff3a3a"))
        elif skin == "martian":  # Planet Zorb: a little green man
            body = H("#7ad84a")
            if sq:
                c.ellipse(10, 17, 9, 3, body)
                c.rect(5, 15, 3, 2, H("#1a1a1a"))
                c.rect(12, 15, 3, 2, H("#1a1a1a"))
            else:
                bob = 1 if f == 1 else 0
                c.rect(7, 16, 2, 4 - bob, S(body, 0.75))
                c.rect(11, 16, 2, 3 + bob, S(body, 0.75))
                c.ellipse(10, 14, 4, 3.5, H("#c8c8d8"))     # a little silver suit
                c.ellipse(10, 8 + bob, 6.5, 5, body)
                c.ellipse(7, 8 + bob, 2.2, 1.6, H("#1a1a1a"))
                c.ellipse(13, 8 + bob, 2.2, 1.6, H("#1a1a1a"))
                c.px(6, 7 + bob, H("#ffffff"))
                c.px(12, 7 + bob, H("#ffffff"))
                c.line(7, 4 + bob, 5, 1, body)
                c.line(13, 4 + bob, 15, 1, body)
                c.px(5, 1, H("#ff5ad8"))
                c.px(15, 1, H("#ff5ad8"))
        frames.append(finish(c))
    return frames


def ghost_frames():
    """chase0, chase1 (tongue out, arms forward), shy0, shy1 (hiding its face)."""
    frames = []
    for f in range(4):
        c = cv(24, 22)
        body = H("#f4f2ff")
        shy = f >= 2
        wob = f % 2
        c.ellipse(12, 10, 9, 8, body)
        for i, x in enumerate(range(4, 21, 4)):
            c.poly([(x - 2, 13), (x, 19 + ((i + wob) % 2) * 2), (x + 2, 13)], body)
        c.ellipse(9, 6, 3, 2, H("#ffffff"))
        if shy:
            c.ellipse(5, 10 + wob, 3, 2.5, S(body, 0.88))
            c.ellipse(19, 10 + wob, 3, 2.5, S(body, 0.88))
            c.rect(10, 13, 4, 1, H("#ff9ab8"))
        else:
            c.rect(7, 8, 3, 4, H("#1a1a2a"))
            c.rect(14, 8, 3, 4, H("#1a1a2a"))
            c.ellipse(12, 14, 4, 2.5, H("#1a1a2a"))
            c.ellipse(12, 16 + wob, 2, 1.5, H("#ff5a7a"))
            c.ellipse(2, 11, 2.5, 2, body)
            c.ellipse(22, 11, 2.5, 2, body)
        frames.append(finish(c, H("#3a2a5a")))
    return frames


def skeleton_frames():
    """walk0, walk1, pile, pile_shake, rise (bones snapping back together)."""
    frames = []
    bone, dark, ink = H("#ece6d4"), H("#b9b09a"), H("#2a2230")
    for f in range(5):
        c = cv(20, 24)
        if f in (2, 3):  # a heap of bones with the skull on top
            sh = 1 if f == 3 else 0
            for x0, y0, x1, y1 in ((3, 22, 13, 19), (7, 18, 17, 22), (4, 20, 16, 21)):
                c.line(x0 + sh, y0, x1 + sh, y1, bone)
            c.circle(10 - sh, 15, 4, bone)
            c.rect(8 - sh, 14, 1, 2, ink)
            c.rect(11 - sh, 14, 1, 2, ink)
            frames.append(finish(c, ink))
            continue
        rise = f == 4
        leg = 1 if f == 1 else -1
        y0 = 2 if not rise else 5
        c.line(8, 17, 8 + leg, 23, bone)
        c.line(12, 17, 12 - leg, 23, bone)
        c.rect(7, 16, 6, 2, dark)
        c.line(10, 10 + y0 - 2, 10, 16, bone)
        for y in (11, 13):
            c.rect(7, y + y0 - 2, 6, 1, bone)
        c.line(7, 11 + y0 - 2, 4 - leg, 16, bone)
        c.line(13, 11 + y0 - 2, 16 + leg, 15, bone)
        c.circle(10, 5 + y0 - 2, 4.5, bone)
        c.rect(8, 8 + y0 - 2, 4, 2, dark)
        c.rect(7, 4 + y0 - 2, 2, 2, ink)
        c.rect(11, 4 + y0 - 2, 2, 2, ink)
        frames.append(finish(c, ink))
    return frames


def spiky_frames(skin):
    frames = []
    for f in range(2):
        c = cv(20, 18)
        body = H("#a0703c") if skin == "hedgehog" else H("#6fb7e0")
        spike = H("#5a3a1e") if skin == "hedgehog" else H("#e8fbff")
        for i in range(6):
            a = math.pi * (0.1 + 0.8 * i / 5)
            x0, y0 = 10 - 6 * math.cos(a), 12 - 6 * math.sin(a)
            c.poly([(x0 - 2, y0), (10 - 10 * math.cos(a), 12 - 10 * math.sin(a)), (x0 + 2, y0 + 1)], spike)
        c.ellipse(10, 12, 7, 5.5, body)
        c.ellipse(4, 13, 3.5, 3, S(body, 1.2))
        c.rect(2, 12, 2, 2, H("#1a1a1a"))
        c.px(1, 14, H("#ff7ab8"))
        leg = 1 if f else 0
        c.rect(6 + leg, 16, 2, 2, S(body, 0.6))
        c.rect(12 - leg, 16, 2, 2, S(body, 0.6))
        frames.append(finish(c))
    return frames


def turtle_frames():
    frames = []
    shell = H("#e0a020")
    for f in range(5):  # walk0 walk1 shell spin0 spin1
        c = cv(20, 22)
        if f < 2:
            leg = 1 if f == 1 else 0
            c.rect(7 + leg, 18, 3, 3, H("#f2d0a0"))
            c.rect(12 - leg, 18, 3, 3, H("#f2d0a0"))
            c.ellipse(11, 14, 7, 6, shell)
            c.ellipse(11, 14, 4, 3.5, S(shell, 1.3))
            c.rect(5, 18, 13, 1, H("#f2e6d0"))
            c.ellipse(5, 7, 4, 4.5, H("#f2d0a0"))
            c.rect(4, 10, 3, 6, H("#f2d0a0"))
            eyes(c, 3, 5, gap=3, h=3)
        else:
            c.ellipse(10, 16, 8, 5, shell)
            c.rect(2, 18, 17, 2, H("#f2e6d0"))
            if f == 2:
                c.ellipse(10, 15, 4, 2.5, S(shell, 1.3))
            else:
                x = 6 if f == 3 else 12
                c.rect(x, 12, 3, 6, S(shell, 1.35))
        frames.append(finish(c))
    return frames


def flyer_frames(skin):
    frames = []
    for f in range(2):
        c = cv(22, 16)
        up = f == 0
        if skin == "bird":
            body = H("#e2453c")
            c.ellipse(11, 9, 6, 5, body)
            c.ellipse(11, 11, 4, 2.5, H("#ffe0b0"))
            wing = [(9, 8), (2, 2 if up else 13), (13, 8)]
            c.poly(wing, S(body, 0.75))
            eyes(c, 12, 6, gap=3, h=2)
            c.poly([(16, 8), (20, 9), (16, 10)], H("#ffb02a"))
        elif skin == "vulture":  # facing left, bald pink head
            body = H("#6a4a32")
            c.ellipse(12, 9, 6, 4.5, body)
            c.poly([(14, 8), (21, 1 if up else 14), (8, 8)], S(body, 0.75))
            c.poly([(13, 8), (19, 3 if up else 13), (10, 9)], S(body, 0.6))
            c.ellipse(7, 7, 2.5, 2, H("#e8e0d0"))
            c.circle(5, 5, 2.2, H("#e89a8a"))
            c.poly([(3, 5), (0, 7), (4, 6)], H("#ffe0a0"))
            c.px(5, 4, H("#1a1a1a"))
            c.poly([(17, 9), (21, 11), (17, 11)], S(body, 0.8))
        elif skin == "gull":
            body = H("#f4f6f8")
            c.ellipse(11, 9, 6, 4, body)
            c.poly([(13, 8), (21, 1 if up else 14), (8, 8)], H("#aab4c0"))
            c.poly([(20, 1 if up else 14), (21, 2 if up else 13), (18, 3 if up else 12)], H("#3a3a42"))
            c.circle(6, 7, 2.6, body)
            c.poly([(4, 7), (0, 8), (4, 9)], H("#ffc83a"))
            c.px(5, 6, H("#1a1a1a"))
        elif skin == "saucer":
            c.ellipse(11, 10, 10, 3.2, H("#9aa8c8"))
            c.ellipse(11, 11, 6, 1.6, H("#5a6a8a"))
            c.ellipse(11, 7, 4.5, 3.5, H("#8affc8"))
            c.circle(11, 7.5, 1.8, H("#3a8a2a"))
            c.px(10, 7, H("#1a1a1a"))
            for i, x in enumerate((3, 8, 14, 19)):
                c.px(x, 10, H("#ffe14d") if (i + f) % 2 else H("#ff3a3a"))
        else:  # bat
            body = H("#4a3a6a")
            c.ellipse(11, 9, 5, 5, body)
            for side in (-1, 1):
                tip_y = 2 if up else 15
                c.poly([(11 + side * 2, 6), (11 + side * 10, tip_y), (11 + side * 3, 12)], S(body, 0.8))
            c.px(9, 5, body)
            c.px(13, 5, body)
            c.rect(9, 8, 1, 2, H("#ffe14d"))
            c.rect(13, 8, 1, 2, H("#ffe14d"))
        frames.append(finish(c))
    return frames


def hopper_frames(skin):
    frames = []
    for f in range(2):
        c = cv(20, 18)
        body = H("#4caf3a") if skin == "frog" else H("#f4f9ff")
        if skin == "frog":
            if f == 0:
                c.ellipse(10, 13, 8, 4.5, body)
                c.ellipse(4, 15, 3, 2, S(body, 0.8))
                c.ellipse(16, 15, 3, 2, S(body, 0.8))
            else:
                c.ellipse(10, 10, 6, 6, body)
                c.line(6, 14, 3, 18, S(body, 0.8))
                c.line(14, 14, 17, 18, S(body, 0.8))
            c.circle(6, 8 if f == 0 else 5, 2.5, body)
            c.circle(14, 8 if f == 0 else 5, 2.5, body)
            eyes(c, 5, 7 if f == 0 else 4, gap=8, h=2)
            c.rect(7, 13 if f == 0 else 10, 6, 1, S(body, 0.5))
        else:  # snow bunny
            c.ellipse(10, 13 if f == 0 else 10, 7, 5, body)
            c.ellipse(7, 4 if f == 0 else 1, 1.6, 4, body)
            c.ellipse(12, 4 if f == 0 else 1, 1.6, 4, body)
            c.px(7, 4 if f == 0 else 1, H("#ffb0c8"))
            c.px(12, 4 if f == 0 else 1, H("#ffb0c8"))
            eyes(c, 6, 10 if f == 0 else 7, gap=5, h=2, white=H("#e2453c"), pupil=H("#7a1a1a"))
            if f == 1:
                c.ellipse(5, 16, 3, 1.5, body)
        frames.append(finish(c))
    return frames


def plant_frames():
    frames = []
    for f in range(2):
        c = cv(20, 30)
        c.rect(9, 16, 3, 14, H("#2f7d25"))
        c.ellipse(5, 22, 4, 2, H("#4caf3a"))
        c.ellipse(15, 25, 4, 2, H("#4caf3a"))
        head = H("#e2453c")
        open_ = f == 1
        c.ellipse(10, 9, 8, 8, head)
        for sx, sy in ((5, 4), (13, 3), (16, 9), (4, 12), (12, 14)):
            c.circle(sx, sy, 1.2, H("#ffffff"))
        if open_:
            c.poly([(3, 9), (17, 5), (17, 13)], H("#6a0a0a"))
            for tx in (8, 11, 14):
                c.poly([(tx - 1, 7), (tx, 9), (tx + 1, 6.5)], H("#ffffff"))
        else:
            c.line(3, 9, 17, 9, H("#6a0a0a"))
        frames.append(finish(c))
    return frames


def crusher_frames():
    frames = []
    for f in range(2):
        c = cv(48, 56)
        stone = H("#8d8f9c")
        c.rect(2, 2, 44, 52, stone)
        for x, y in ((4, 6), (40, 8), (6, 44), (38, 46), (22, 4)):
            c.rect(x, y, 4, 3, S(stone, 1.2))
        for i in range(6):
            c.poly([(4 + i * 7, 54), (7 + i * 7, 56), (10 + i * 7, 54)], S(stone, 0.7))
        angry = f == 1
        # one eye, in the middle (as the hand-drawn one): shut while it waits, wide open when it drops
        if angry:
            c.rect(16, 17, 16, 11, H("#ffffff"))
            c.rect(22, 20, 4, 6, H("#1a1a1a"))
            c.line(11, 13, 23, 17, H("#1a1a1a"))
            c.line(37, 13, 25, 17, H("#1a1a1a"))
            c.rect(14, 36, 20, 6, H("#1a1a1a"))
            for tx in range(15, 33, 4):
                c.rect(tx, 36, 2, 2, H("#ffffff"))
        else:
            c.rect(16, 22, 16, 2, H("#3a3a3a"))
            c.rect(16, 38, 16, 2, H("#3a3a3a"))
        frames.append(finish(c))
    return frames


def thrower_frames(skin):
    frames = []
    for f in range(2):
        c = cv(20, 26)
        if skin == "snowman":
            c.circle(10, 20, 6, H("#f4f9ff"))
            c.circle(10, 10, 5, H("#f4f9ff"))
            c.rect(6, 3, 8, 4, H("#2a2a3a"))
            c.rect(4, 6, 12, 1, H("#2a2a3a"))
            eyes(c, 8, 8, gap=3, h=2, white=H("#1a1a1a"), pupil=H("#1a1a1a"))
            c.rect(10, 11, 4, 1, H("#ff8a3a"))
            arm_y = 12 if f == 0 else 6
            c.line(14, 17, 19, arm_y, H("#6e4526"))
            if f == 1:
                c.circle(18, 5, 2, H("#ffffff"))
        else:
            skin_c = H("#7fb04a")
            c.rect(6, 20, 3, 5, H("#4a3a2a"))
            c.rect(11, 20, 3, 5, H("#4a3a2a"))
            c.rect(5, 12, 10, 9, H("#5a6a8a"))
            c.ellipse(10, 8, 6, 5, skin_c)
            c.poly([(5, 6), (1, 2), (1, 5), (5, 10)], skin_c)  # (the ears: thick enough to survive the pixel grid)
            c.poly([(15, 6), (19, 2), (19, 5), (15, 10)], skin_c)
            eyes(c, 6, 6, gap=5, h=2, white=H("#ffe14d"))
            arm_y = 16 if f == 0 else 8
            c.line(14, 14, 18, arm_y, skin_c)
            if f == 1:
                c.circle(18, 7, 2, H("#9a9ca3"))
        frames.append(finish(c))
    return frames


def projectile_frames(kind):
    frames = []
    for f in range(2):
        c = cv(10, 10)
        if kind == "rock":
            c.circle(5, 5, 3.5, H("#9a9ca3"))
            c.px(4 if f == 0 else 6, 3, H("#d0d2d8"))
        elif kind == "snowball":
            c.circle(5, 5, 3.5, H("#f4f9ff"))
            c.px(4, 4, H("#ffffff"))
        elif kind == "bone":  # a thrown bone, end over end
            bone = H("#ece6d4")
            if f == 0:
                c.line(2, 2, 8, 8, bone)
                for x, y in ((2, 2), (8, 8)):
                    c.circle(x, y, 1.6, bone)
            else:
                c.line(2, 8, 8, 2, bone)
                for x, y in ((2, 8), (8, 2)):
                    c.circle(x, y, 1.6, bone)
        elif kind == "pellet":  # a bandit's bullet
            c.ellipse(5, 5, 3.5, 1.6, H("#f2b632"))
            c.rect(6, 4, 2, 2, H("#ffe8a0"))
            if f == 1:
                c.px(9, 5, H("#ffffff"))
        elif kind == "cannonball":
            c.circle(5, 5, 4, H("#2a2a32"))
            c.px(3, 3, H("#8a8a9a"))
            c.px(4 if f == 0 else 6, 2, H("#5a5a6a"))
        elif kind == "egg":  # King Clucksworth's
            c.ellipse(5, 5, 3.2, 4, H("#f4e6c8"))
            c.px(4, 3 if f == 0 else 4, H("#ffffff"))
            c.px(6, 6, H("#d8c8a0"))
        elif kind == "venom":  # a cobra's (or an alien's) green spit
            c.circle(5, 5, 3.2 if f == 0 else 2.8, H("#7aff3a"))
            c.px(4, 4, H("#e8ffb0"))
        else:  # fire
            c.circle(5, 5, 4 if f == 0 else 3.4, H("#ff6a1a"))
            c.circle(5, 5, 2.2, H("#ffd23a"))
        frames.append(finish(c, H("#2a2230") if kind == "bone" else (H("#1a1a1a") if kind != "fire" else H("#8a1a0a"))))
    return frames


def cannon_frames():
    frames = []
    for f in range(2):
        c = cv(32, 32)
        c.rect(2, 4, 28, 26, H("#3a3a48"))
        c.rect(4, 6, 24, 2, H("#5a5a6a"))
        c.circle(16, 15, 7, H("#1a1a22"))
        c.circle(16, 15, 4, H("#000000") if f == 0 else H("#ff8a1a"))
        c.rect(0, 26, 32, 6, H("#5a4030"))
        frames.append(finish(c))
    return frames


def bullet_frames():
    frames = []
    for f in range(2):
        c = cv(16, 12)
        c.ellipse(9, 6, 7, 5, H("#2a2a32"))
        c.rect(1, 2, 3, 8, H("#2a2a32"))
        eyes(c, 9, 3, gap=3, h=3, white=H("#ffffff"))
        c.line(8, 2, 13, 3, H("#ffffff"))
        if f == 1:
            c.rect(0, 4, 1, 4, H("#ff8a1a"))
        frames.append(finish(c))
    return frames


# ============================================================================
# NPCs
# ============================================================================

def guide_frames(robe):
    frames = []
    for f in range(3):  # idle0 idle1 talk
        c = cv(20, 28)
        bob = 1 if f == 1 else 0
        c.line(17, 6, 17, 27, H("#8a5a34"))
        c.circle(17, 5, 2, H("#7fd0ff"))
        c.poly([(4, 27), (6, 12 + bob), (14, 12 + bob), (16, 27)], robe)
        c.rect(6, 18, 8, 1, S(robe, 0.7))
        c.ellipse(10, 9 + bob, 4.5, 4.5, H("#f2c8a0"))
        c.poly([(5, 10 + bob), (10, 20 + bob), (15, 10 + bob)], H("#f4f4f4"))
        c.poly([(3, 7 + bob), (10, -1 + bob), (17, 7 + bob)], S(robe, 0.85))
        c.rect(7, 8 + bob, 1, 1, H("#1a1a1a"))
        c.rect(12, 8 + bob, 1, 1, H("#1a1a1a"))
        if f == 2:
            c.rect(9, 12 + bob, 2, 1, H("#6a2a2a"))
        c.rect(15, 15 + bob, 3, 2, H("#f2c8a0"))
        frames.append(finish(c))
    return frames


def npc_frames(kind):
    """Talking NPCs (guide skins). Frames: idle0 idle1 talk."""
    frames = []
    for f in range(3):
        c = cv(20, 28)
        bob = 1 if f == 1 else 0
        talk = f == 2
        if kind == "elder":  # a big old sprout with spectacles and a cane
            c.line(16, 12 + bob, 17, 27, H("#8a5a34"))
            c.ellipse(9, 20 + bob, 8, 7, H("#f2d8a0"))
            c.ellipse(9, 23 + bob, 6, 3, S(H("#f2d8a0"), 0.9))
            c.line(9, 13 + bob, 9, 7 + bob, H("#5a7d25"))
            c.ellipse(5, 7 + bob, 4, 1.6, H("#8aa83a"))
            c.ellipse(13, 6 + bob, 4, 1.6, H("#8aa83a"))
            c.ellipse(6, 9 + bob, 2.5, 1, H("#c8a04a"))  # a wilted leaf
            for ex in (5, 11):
                c.circle(ex + 1, 18 + bob, 2.2, H("#ffffff"))
                c.px(ex + 1, 18 + bob, H("#1a1a1a"))
            c.line(7, 18 + bob, 10, 18 + bob, H("#6a4a2a"))
            c.rect(6, 22 + bob, 6, 1, H("#ffffff"))  # moustache
            if talk:
                c.rect(8, 23 + bob, 2, 1, H("#6a2a2a"))
            c.rect(15, 18 + bob, 3, 2, H("#f2d8a0"))
        elif kind == "knight":  # a dragon hunter: helmet with a plume, shield with a claw mark
            steel, steel_d = H("#c9ced8"), H("#7a8090")
            c.ellipse(10, 21 + bob, 6, 6, H("#3a5aa0"))                     # tabard
            c.rect(6, 21 + bob, 8, 6, H("#3a5aa0"))
            c.rect(9, 21 + bob, 2, 6, H("#ffcf3a"))
            c.ellipse(10, 11 + bob, 6, 6, steel)                              # helmet
            c.rect(5, 11 + bob, 10, 3, steel_d)
            c.rect(6, 12 + bob, 8, 1, H("#1a1a2a"))                           # visor slit
            if talk:
                c.rect(8, 14 + bob, 4, 1, H("#1a1a2a"))
            c.poly([(10, 5 + bob), (14, 0 + bob), (17, 3 + bob), (12, 7 + bob)], H("#d8323c"))  # plume
            c.ellipse(3, 21 + bob, 3.5, 5, steel_d)                           # shield
            for k in range(3):
                c.line(2 + k, 18 + bob, 3 + k, 24 + bob, H("#d8323c"))
            c.line(17, 12 + bob, 17, 26, steel)                               # spear
            c.poly([(16, 12 + bob), (17, 8 + bob), (18, 12 + bob)], H("#f4ead2"))
            c.rect(6, 27, 3, 1, H("#3a3a48"))
            c.rect(11, 27, 3, 1, H("#3a3a48"))
        elif kind == "mole":  # a miner mole with a helmet lamp
            body = H("#6a5a6a")
            c.ellipse(10, 20 + bob, 7, 8, body)
            c.ellipse(10, 22 + bob, 4.5, 5, H("#9a8a8a"))
            c.ellipse(10, 9 + bob, 6, 3.5, H("#f2c632"))
            c.rect(4, 10 + bob, 12, 2, H("#c89a22"))
            c.circle(10, 7 + bob, 1.8, H("#fffbe0"))
            c.ellipse(10, 15 + bob, 2.5, 1.8, H("#ff9ab0"))
            c.rect(6, 13 + bob, 2, 1, H("#1a1a1a"))
            c.rect(12, 13 + bob, 2, 1, H("#1a1a1a"))
            if talk:
                c.rect(9, 17 + bob, 2, 2, H("#3a1a1a"))
            for cx_ in (3, 17):
                c.ellipse(cx_, 20 + bob, 2.5, 2, H("#ffd0c0"))
            c.rect(6, 27, 3, 1, H("#3a2a3a"))
            c.rect(11, 27, 3, 1, H("#3a2a3a"))
        elif kind == "owl":  # a round owl sage with a scarf
            body = H("#a0743a")
            c.ellipse(10, 17 + bob, 8, 10, body)
            c.ellipse(10, 20 + bob, 5, 6, H("#e8d0a0"))
            for dy in (17, 20, 23):
                c.line(7, dy + bob, 13, dy + bob, S(H("#e8d0a0"), 0.85))
            c.poly([(3, 9 + bob), (4, 4 + bob), (7, 8 + bob)], body)
            c.poly([(17, 9 + bob), (16, 4 + bob), (13, 8 + bob)], body)
            for ex in (6, 14):
                c.circle(ex, 11 + bob, 3, H("#ffffff"))
                c.circle(ex, 11 + bob, 1.5 if f != 1 else 0.6, H("#1a1a1a"))
            c.poly([(9, 13 + bob), (11, 13 + bob), (10, 16 + bob if not talk else 17 + bob)], H("#f2a03a"))
            c.rect(3, 15 + bob, 14, 2, H("#d23a5a"))
            c.rect(14, 16 + bob, 2, 5, H("#d23a5a"))
            c.rect(6, 27, 2, 1, H("#f2a03a"))
            c.rect(12, 27, 2, 1, H("#f2a03a"))
        else:  # wisp: a friendly little ghost with a flower
            body = H("#e8f0ff", 230)
            c.ellipse(10, 13 + bob, 8, 8, body)
            c.rect(2, 13 + bob, 16, 9, body)
            for i in range(4):
                c.circle(4 + i * 4, 22 + bob, 2, body)
            c.ellipse(6, 12 + bob, 1.4, 2, H("#3a3a6a"))
            c.ellipse(14, 12 + bob, 1.4, 2, H("#3a3a6a"))
            c.px(4, 15 + bob, H("#ffb0c8"))
            c.px(16, 15 + bob, H("#ffb0c8"))
            if talk:
                c.ellipse(10, 16 + bob, 1.6, 1.4, H("#3a3a6a"))
            else:
                c.line(9, 16 + bob, 11, 16 + bob, H("#3a3a6a"))
            c.line(16, 6 + bob, 16, 3 + bob, H("#4caf3a"))
            for dx, dy in ((-1, 0), (1, 0), (0, -1)):
                c.circle(16 + dx * 2, 2 + bob + dy * 2, 1.2, H("#ff8ab0"))
        frames.append(finish(c))
    return frames


def helper_frames():
    frames = []
    for f in range(3):  # idle0 idle1 cheer
        c = cv(20, 26)
        c.rect(6, 20, 3, 6, H("#3a4a6a"))
        c.rect(11, 20, 3, 6, H("#3a4a6a"))
        c.rect(5, 12, 10, 9, H("#ff8a1a"))
        c.rect(5, 15, 10, 1, H("#ffe14d"))
        c.ellipse(10, 8, 5, 5, H("#d8a070"))
        c.ellipse(10, 4, 6, 3, H("#ffd23a"))
        c.rect(3, 5, 14, 1, H("#e0b020"))
        c.rect(7, 7, 1, 2, H("#1a1a1a"))
        c.rect(12, 7, 1, 2, H("#1a1a1a"))
        c.rect(8, 10, 4, 1, H("#6a2a2a"))
        if f == 2:
            c.line(5, 13, 1, 6, H("#d8a070"))
            c.line(15, 13, 19, 6, H("#d8a070"))
        else:
            c.line(5, 13, 3, 19 - f, H("#d8a070"))
            c.line(15, 13, 17, 19 - f, H("#d8a070"))
        frames.append(finish(c))
    return frames


def sprout_frames():
    frames = []
    for f in range(3):  # idle0 idle1 happy
        c = cv(16, 18)
        bob = 1 if f == 1 else 0
        c.ellipse(8, 12 + bob, 6, 5, H("#ffe6a8"))
        c.line(8, 7 + bob, 8, 3 + bob, H("#2f7d25"))
        c.ellipse(5, 3 + bob, 3, 1.5, H("#4caf3a"))
        c.ellipse(11, 2 + bob, 3, 1.5, H("#4caf3a"))
        if f == 2:
            c.line(5, 11, 6, 10, H("#1a1a1a"))
            c.line(6, 10, 7, 11, H("#1a1a1a"))
            c.line(9, 11, 10, 10, H("#1a1a1a"))
            c.line(10, 10, 11, 11, H("#1a1a1a"))
        else:
            c.rect(5, 10 + bob, 2, 2, H("#1a1a1a"))
            c.rect(10, 10 + bob, 2, 2, H("#1a1a1a"))
        c.px(4, 13 + bob, H("#ffa0a0"))
        c.px(12, 13 + bob, H("#ffa0a0"))
        frames.append(finish(c))
    return frames


def mount_frames(kind):
    """Rideable mounts, facing right. Frames: idle0 idle1 walk0 walk1 jump flap.
    The rider sits on the back, 14 native px above the feet."""
    frames = []
    for f in range(6):
        c = cv(30, 24)
        bob = 1 if f == 1 else 0
        step = (f - 2) if f in (2, 3) else -1
        if kind == "lizard":  # a chubby teal gecko with a leaf saddle
            body = H("#2fb8a4")
            belly = H("#bff0d8")
            c.poly([(8, 15 + bob), (1, 13 + bob), (0, 15 + bob), (6, 19)], S(body, 0.85))  # tail
            for lx, phase in ((9, 0), (19, 1)):
                off = 0 if step < 0 else (2 if (step + phase) % 2 == 0 else -1)
                if f == 4:
                    off = -2 if phase else 2
                c.rect(lx + off, 19, 3, 4, S(body, 0.75))
                c.rect(lx + off - 1, 22, 5, 2, H("#f2a03a"))
            c.ellipse(14, 15 + bob, 9, 6, body)
            c.ellipse(15, 17 + bob, 6, 3, belly)
            c.circle(23, 10 + bob, 5.5, body)
            c.ellipse(25, 12 + bob, 3, 2, belly)
            c.circle(23, 8 + bob, 2.4, H("#ffffff"))
            c.rect(24, 7 + bob, 1, 2, H("#1a1a1a"))
            c.px(27, 12 + bob, H("#1a4a40"))
            for sx in (9, 12, 15):
                c.px(sx, 9 + bob, H("#f2d23a"))
            c.ellipse(13, 10 + bob, 4, 1.6, H("#6cc24a"))  # leaf saddle
            c.line(10, 10 + bob, 16, 10 + bob, H("#3f8f2a"))
        elif kind == "yak":  # a shaggy snow yak with a red blanket
            fur = H("#8a6040")
            light = H("#c89a6a")
            for lx, phase in ((7, 0), (11, 1), (17, 0), (21, 1)):
                off = 0 if step < 0 else (1 if (step + phase) % 2 == 0 else -1)
                if f == 4:
                    off = 0
                c.rect(lx + off, 18, 3, 5 if f != 4 else 3, H("#3a2618"))
                c.rect(lx + off, 22 if f != 4 else 20, 3, 2, H("#1a1a1a"))
            c.ellipse(14, 13 + bob, 11, 7, fur)
            for hx in range(5, 24, 2):
                c.line(hx, 17 + bob, hx + (1 if hx % 4 else -1), 20 + bob, light)
            c.ellipse(24, 13 + bob, 5, 4.5, H("#4a3020"))
            c.ellipse(26, 15 + bob, 2.5, 2, H("#6a4a38"))
            c.rect(24, 11 + bob, 1, 1, H("#ffffff"))
            c.line(21, 10 + bob, 19, 6 + bob, H("#e8e0d0"))
            c.line(19, 6 + bob, 21, 4 + bob, H("#e8e0d0"))
            c.line(26, 10 + bob, 28, 6 + bob, H("#e8e0d0"))
            c.line(28, 6 + bob, 26, 4 + bob, H("#e8e0d0"))
            c.rect(9, 6 + bob, 9, 3, H("#d23a3a"))
            for bx in range(10, 18, 3):
                c.px(bx, 7 + bob, H("#ffe14d"))
            c.ellipse(13, 6 + bob, 6, 1.4, H("#f4f4f4"))  # snow on its back
        elif kind == "bat":  # a big purple bat to ride, wings up / spread / down
            body = H("#5a3a8a")
            wing = S(body, 0.75)
            up = f in (0, 2, 4)
            down = f == 5
            for side in (-1, 1):
                if down:
                    tip = (15 + side * 15, 22)
                elif up:
                    tip = (15 + side * 14, 2 + bob)
                else:
                    tip = (15 + side * 15, 12 + bob)
                c.poly([(15 + side * 2, 10 + bob), tip, (15 + side * 6, 16 + bob)], wing)
                c.line(15 + side * 2, 10 + bob, tip[0], tip[1], S(body, 0.55))
            c.ellipse(15, 14 + bob, 7, 6, body)
            c.ellipse(15, 16 + bob, 4, 3, H("#8a6aba"))
            c.circle(22, 11 + bob, 4, body)
            c.poly([(20, 8 + bob), (21, 3 + bob), (23, 8 + bob)], body)
            c.poly([(23, 8 + bob), (25, 4 + bob), (25, 9 + bob)], body)
            c.rect(23, 10 + bob, 1, 2, H("#ffe14d"))
            c.px(25, 13 + bob, H("#ffffff"))
            if f != 5:
                c.rect(12, 20, 2, 3, H("#2a1a3a"))
                c.rect(17, 20, 2, 3, H("#2a1a3a"))
            c.ellipse(14, 9 + bob, 4, 1.5, H("#d24a6a"))  # saddle
        elif kind == "horse":  # a chestnut mustang with a white blaze and a red saddle blanket
            coat = H("#a8642e")
            light = H("#d89a5a")
            mane = H("#2a1a12")
            hoof = H("#1a1a1a")
            c.poly([(5, 10 + bob), (1, 12 + bob), (0, 19 + bob), (2, 18 + bob), (4, 14 + bob), (6, 12 + bob)], mane)  # tail
            for lx, phase, far in ((7, 0, True), (10, 1, False), (18, 1, True), (21, 0, False)):
                front = lx > 14
                if f == 4:  # leaping: front legs tucked, back legs kicked out
                    fx, fy = (lx + 3, 20) if front else (lx - 4, 21)
                elif f == 5:  # stretched right out
                    fx, fy = (lx + 4, 21) if front else (lx - 5, 20)
                elif step < 0:
                    fx, fy = lx, 22
                else:
                    fx, fy = lx + (2 if (step + phase) % 2 == 0 else -2), 22
                leg = S(coat, 0.7 if far else 0.9)
                c.line(lx, 16 + bob, fx, fy, leg)
                c.line(lx + 1, 16 + bob, fx + 1, fy, leg)
                c.rect(fx, fy, 2, 23 - fy if fy < 22 else 2, hoof)
            c.ellipse(13, 13 + bob, 9, 4.5, coat)
            c.ellipse(13, 15 + bob, 6, 2, light)  # belly
            c.poly([(17, 13 + bob), (20, 5 + bob), (24, 4 + bob), (23, 12 + bob)], coat)  # neck
            c.ellipse(24, 6 + bob, 3.5, 2.5, coat)
            c.poly([(24, 4 + bob), (29, 7 + bob), (29, 9 + bob), (24, 9 + bob)], coat)  # muzzle
            c.rect(26, 8 + bob, 3, 1, light)
            c.line(25, 4 + bob, 28, 7 + bob, H("#f4ece0"))  # blaze
            c.px(28, 8 + bob, S(coat, 0.5))  # nostril
            c.px(23, 5 + bob, H("#1a1a1a"))  # eye
            c.poly([(21, 3 + bob), (22, 0 + bob), (23, 3 + bob)], coat)  # ear
            c.line(20, 3 + bob, 18, 11 + bob, mane)  # mane
            c.line(21, 3 + bob, 19, 9 + bob, mane)
            c.rect(9, 10 + bob, 7, 3, H("#d23a3a"))  # saddle blanket...
            for bx in (10, 13):
                c.px(bx, 11 + bob, H("#ffe14d"))
            c.ellipse(12, 9 + bob, 3.5, 1.6, H("#6a3a1a"))  # ...the saddle...
            c.rect(15, 7 + bob, 1, 2, H("#6a3a1a"))  # ...and its horn
        elif kind == "turtle":  # a big sea turtle with a striped saddle on its shell
            skin = H("#6ab8a0")
            shell = H("#3a7a3a")
            rim = H("#d8c070")
            swim = f in (4, 5)
            # flippers: on land they step, swimming they sweep forward (4) and back (5)
            for bx, by, phase in ((6, 20, 1), (21, 20, 0)):
                if f == 4:
                    pts = [(bx - 1, by - 2), (bx + 6, by - 4), (bx + 4, by)]
                elif f == 5:
                    pts = [(bx + 1, by - 2), (bx - 6, by + 1), (bx - 3, by + 2)]
                else:
                    off = 0 if step < 0 else (1 if (step + phase) % 2 == 0 else -1)
                    pts = [(bx - 2 + off, by - 2), (bx + 3 + off, by - 2), (bx + 4 + off, by + 3), (bx - 3 + off, by + 3)]
                c.poly(pts, S(skin, 0.85))
            c.poly([(4, 15 + bob), (0, 17 + bob), (4, 18 + bob)], S(skin, 0.85))  # tail
            c.ellipse(14, 16 + bob, 11, 4, rim)  # the shell's rim (and plastron)
            c.ellipse(14, 14 + bob, 10, 6, shell)
            for sx, sy in ((10, 12), (15, 11), (19, 13), (8, 15), (13, 15), (18, 16)):
                c.ellipse(sx, sy + bob, 2, 1.5, S(shell, 1.35))  # scutes
            c.line(4, 17 + bob, 24, 17 + bob, S(rim, 0.8))
            hy = 13 + bob + (1 if swim else 0)
            c.ellipse(24, hy + 1, 3, 2, skin)  # neck
            c.circle(26, hy, 3.5, skin)
            c.rect(26, hy - 2, 2, 2, H("#ffffff"))
            c.px(27, hy - 1, H("#1a1a1a"))
            c.line(27, hy + 2, 29, hy + 1, S(skin, 0.6))  # a beaky smile
            c.rect(10, 8 + bob, 8, 2, H("#f4f4f4"))  # striped seat
            for bx in (10, 13, 16):
                c.rect(bx, 8 + bob, 1, 2, H("#d23a3a"))
        elif kind == "camel":  # a two-humped camel, its seat between the humps
            fur = H("#d8a860")
            dark = S(fur, 0.72)
            for lx, phase, far in ((8, 0, True), (10, 1, False), (18, 1, True), (20, 0, False)):
                if f == 4:
                    fx, fy = (lx + 2, 20) if lx > 14 else (lx - 2, 20)
                elif f == 5:
                    fx, fy = (lx + 3, 21) if lx > 14 else (lx - 3, 21)
                elif step < 0:
                    fx, fy = lx, 22
                else:
                    fx, fy = lx + (2 if (step + phase) % 2 == 0 else -2), 22
                leg = dark if far else S(fur, 0.88)
                kx, ky = (lx + fx) // 2, 19 + bob // 2
                c.line(lx, 16 + bob, kx, ky, leg)
                c.line(kx, ky, fx, fy, leg)
                c.px(kx + 1, ky, leg)  # knobbly knee
                c.rect(fx - 1, min(fy + 1, 22), 3, 2 if fy >= 21 else 1, H("#5a4028"))
            c.line(4, 12 + bob, 2, 17 + bob, dark)  # tail
            c.px(1, 18 + bob, H("#3a2818"))
            c.ellipse(13, 14 + bob, 9, 4, fur)
            for hx in (8, 18):  # humps
                c.circle(hx, 9.5 + bob, 4, fur)
                c.ellipse(hx - 1, 7.5 + bob, 1.6, 1, S(fur, 1.18))
            c.ellipse(13, 16 + bob, 6, 1.6, S(fur, 1.15))
            c.poly([(19, 14 + bob), (21, 9 + bob), (25, 5 + bob), (26, 8 + bob), (23, 12 + bob)], fur)  # neck
            c.ellipse(26, 5 + bob, 3, 2.2, fur)
            c.poly([(26, 4 + bob), (29, 5 + bob), (29, 8 + bob), (26, 7 + bob)], fur)  # muzzle
            c.line(27, 7 + bob, 29, 7 + bob, dark)  # lip
            c.rect(25, 4 + bob, 1, 1, H("#1a1a1a"))  # sleepy eye...
            c.line(24, 3 + bob, 26, 3 + bob, dark)  # ...with a heavy lid
            c.px(24, 2 + bob, dark)  # ear
            c.rect(10, 9 + bob, 6, 3, H("#2a7ad8"))  # blanket between the humps
            c.line(10, 9 + bob, 15, 9 + bob, H("#ffe14d"))
            for tx in (10, 12, 14):
                c.px(tx, 12 + bob, H("#e2453c"))  # tassels
        else:  # saucer: a little flying saucer, open on top for its pilot
            metal = H("#a8b8d0")
            dark = S(metal, 0.6)
            hover = f >= 2
            lift = 0 if not hover else (2 if f in (2, 3) else 3)
            y = 15 + bob - lift
            if not hover:  # parked on its landing legs
                for lx, fx in ((9, 6), (21, 24)):
                    c.line(lx, y + 2, fx, 22, dark)
                    c.rect(fx - 1, 22, 3, 1, dark)
            c.ellipse(15, y + 3, 5, 2, S(metal, 0.75))  # underside bulb
            c.ellipse(15, y, 14, 3.5, metal)  # the disc
            c.line(2, y + 1, 28, y + 1, dark)
            c.ellipse(15, y - 2, 8, 3, H("#5a4a9a"))  # the cockpit (the rider sits in it)
            c.ellipse(15, y - 3, 6, 1.4, H("#8a7ad8"))
            lights = (H("#ffe14d"), H("#7aff5a"), H("#ff6a8a"))
            for i, lx in enumerate((4, 9, 15, 21, 26)):
                c.px(lx, y, lights[(i + f) % 3])
        frames.append(finish(c))
        if kind == "saucer" and f >= 2:  # glow under it, no outline: thrust (walk / jump) or a hover beam (flap)
            y = 15 - (2 if f in (2, 3) else 3) + 5
            if f == 5:
                for yy in range(y, 24):
                    half = 3 + (yy - y) // 2
                    for xx in range(15 - half, 15 + half + 1):
                        if (xx + yy) % 2 == 0 or yy == 23:
                            c.px(xx, yy, H("#b8ff8a", 170))
            else:
                n = 3 if f == 4 else (2 if f == 2 else 1)
                c.rect(13, y, 5, n, H("#7ae8ff", 220))
                c.rect(14, y + n, 3, n, H("#e8ffff", 200))
    return frames


SPROUTS = [  # (body, cheek, top) for each rescued-friend variant
    ("#ffe6a8", "#ffa0a0", "leaves"), ("#ffc8dc", "#ff7aa0", "flower"), ("#bfe4ff", "#ff9ab0", "bigleaf"),
    ("#e0ccff", "#ff9ac8", "mushroom"), ("#c8f4d8", "#ffa0a0", "acorn"), ("#ffd8b8", "#ff8a8a", "bow"),
    ("#fff2a0", "#ffa070", "crown"), ("#f4f6ff", "#ffb0c8", "beanie"),
    # New variants
    ("#ffe4cc", "#ff9a70", "star"), ("#d4f4e8", "#ff8ac0", "berries"), ("#fff0d8", "#ffb088", "sprout"),
    ("#e8d4ff", "#ffa0d8", "crystal"), ("#ffd4d8", "#ff7090", "horn"), ("#d8ffe4", "#ff90b0", "hat"),
    ("#ffead4", "#ff9880", "antlers"), ("#e4f0ff", "#ffa8d0", "shell"), ("#fff4e0", "#ffb070", "feather"),
    ("#d4ffe8", "#ff88a8", "petal"),
    # the pets batch: twenty creatures (Followers.NAMES has every one's name)
    ("#ffcf98", "#ff8aa0", "cat"), ("#f4f4ff", "#ffa0c0", "bunny"), ("#9ae07a", "#ff9a9a", "frog"),
    ("#ff9a7a", "#ffd0a0", "dragon"), ("#eef2ff", "#c8d0ff", "ghost"), ("#c8d0e0", "#ff9ab0", "robot"),
    ("#b8ffb0", "#7ad8ff", "alien"), ("#3a4a6a", "#ff9ab0", "penguin"), ("#ffd23a", "#ff8a6a", "bee"),
    ("#c8a8ff", "#ff9ad8", "squid"), ("#8ad86a", "#ffb07a", "dino"), ("#ff9a4a", "#ffd0a0", "fox"),
    ("#c8a07a", "#ff9a8a", "owl"), ("#7ae0c8", "#3ab0a0", "slime"), ("#ff9a2a", "#ffd23a", "pumpkin"),
    ("#9ad87a", "#ff8ab0", "cactus"), ("#f4faff", "#ffa8b8", "snowman"), ("#ffb0e0", "#ff7ac0", "jelly"),
    ("#fff4a0", "#ffb070", "starry"), ("#b08a6a", "#ff9a9a", "mole"),
    # the second pets batch: twenty more animals
    ("#ffcf8a", "#ff9a9a", "hamster"), ("#e8c8a0", "#ff9aa0", "puppy"), ("#f8f8f8", "#ffb0c0", "panda"),
    ("#b8bcc8", "#ff9ab0", "koala"), ("#ffb8c8", "#ff7a9a", "pig"), ("#f8f4ec", "#ffa8b0", "sheep"),
    ("#c8945a", "#ffb08a", "monkey"), ("#ffc04a", "#ff9a6a", "lion"), ("#a8784a", "#ff9a8a", "bear"),
    ("#fff07a", "#ffb070", "chick"), ("#c8c8d0", "#ffa0b8", "mouse"), ("#a8a8b0", "#ff9ab0", "raccoon"),
    ("#8ad87a", "#ffb08a", "turtle"), ("#d8b08a", "#ff9a9a", "hedgehog"), ("#d8a06a", "#ff9a9a", "fawn"),
    ("#fff4a0", "#ffa070", "duckling"), ("#6a5a8a", "#ff8ab0", "bat"), ("#a8c0d8", "#ff9ab0", "seal"),
    ("#a87a5a", "#ffa08a", "otter"), ("#ff8a5a", "#ffd0a0", "crab"),
    # the shop's own pets: twenty fancier ones, never in a cage (Followers.SHOP_PETS) -- then the hidden ones
    ("#ff6a3a", "#ffd23a", "phoenix"), ("#a8c8e8", "#ff9ab0", "narwhal"), ("#ffb0d0", "#ff7aa0", "axolotl"),
    ("#b8865a", "#ff9a8a", "capybara"), ("#d8642a", "#ffd0a0", "redpanda"), ("#f4ead8", "#ffa8b0", "llama"),
    ("#ff8ab8", "#ff5a8a", "flamingo"), ("#2a8aa8", "#ffd23a", "peacock"), ("#4a7ac8", "#a8d8ff", "whale"),
    ("#b07ad8", "#ff9ad8", "octopus"), ("#8a9ab0", "#ff9ab0", "shark"), ("#ff9a3a", "#ffd0a0", "tiger"),
    ("#f4f4f4", "#ffa0b8", "zebra"), ("#a8aab8", "#ff9ab0", "elephant"), ("#4ac85a", "#ffd23a", "parrot"),
    ("#c8aa8a", "#ff9a9a", "sloth"), ("#e8c87a", "#ff9a8a", "griffin"), ("#fff4ec", "#ff6a8a", "kitsune"),
    ("#3ac89a", "#ffd23a", "goldragon"), ("#f4f0ff", "#ff9ad8", "prism"),
    # one hidden in each world, much harder to find (Followers.HIDDEN_FROM), in world order
    ("#ff8ac8", "#ff4a8a", "flower"), ("#8ad0ff", "#ff9ac8", "snowman"), ("#b07aff", "#ffb0e0", "pumpkin"),
    ("#4a8aff", "#ffb04a", "dragon"), ("#e89a5a", "#ff6a5a", "hat"), ("#6ae0d0", "#ff9ab8", "shell"),
    ("#ff8a7a", "#ffe07a", "cactus"), ("#c0f04a", "#ff7ad8", "alien"),
    # pets everyone has from the start, after the hidden ones (Followers.STARTERS: a save keeps pets by number)
    ("#a8a5ab", "#ff8a2a", "cockatiel"),
    # the bosses' own pets, one for beating each (Session.BOSS_PETS, in that order)
    ("#ffe066", "#ff9a5a", "kingchick"), ("#7ac85a", "#ffd23a", "slimeking"), ("#bfe8ff", "#ff9ab0", "frostling"), ("#e4dcff", "#c8a0ff", "phantling"), ("#efe6d2", "#ff9a9a", "boneling"), ("#e8484a", "#ffd0a0", "drakeling"), ("#8a5a3a", "#ffb0a0", "calf"), ("#e8c49a", "#ff9a8a", "piratepup"), ("#f0c860", "#ff9a6a", "sphinx"), ("#8af06a", "#c8ffb0", "zorbling"),
    # the secret pets: say their name in chat (Followers.CODE_PETS)
    ("#efdcb8", "#ffa8b0", "lazyllama"), ("#fff2c4", "#ff9ab8", "annabanana"),
    # the wild pets: they visit the Pet Sanctuary (Followers.WILD_FROM)
    ("#f2f6ff", "#ffa8b8", "polarbear"), ("#dbe8fb", "#ff9ab8", "arcticfox"), ("#b07a4c", "#ff9a8a", "reindeer"), ("#8296b8", "#ffa8b8", "husky"),
    ("#e6f4ff", "#8ab8ff", "yeti"), ("#b58a78", "#ff9a8a", "walrus"), ("#e4e9f4", "#ff9ab0", "snowleopard"), ("#bfe6ff", "#ff9ad0", "snowflake"),
    ("#fbfcff", "#ffb0cc", "cloud"), ("#3c4468", "#ff9a6a", "toucan"), ("#5aaaf2", "#ff9a8a", "bluebird"), ("#c9a4f4", "#ff8ac0", "butterfly"),
    ("#fff3fb", "#ff9ac8", "pegasus"), ("#8a5c3c", "#ffb08a", "eagle"), ("#efe6da", "#ff9a9a", "goat"), ("#fdfbf6", "#ff9ab0", "dairycow"),
    ("#9c9fb2", "#ff9aa8", "donkey"), ("#ffd667", "#ff9a6a", "pufferfish"), ("#ff9fc4", "#ff6a9a", "seahorse"), ("#ea473e", "#ffb090", "ladybug"),
]

# crowns (they replaced the medals: the sheets keep the medal names): gold, silver, bronze
CROWN_TIERS = [("#f2b632", "#ffe9a0", "#9a6410"), ("#c8d2e0", "#ffffff", "#5a6478"), ("#c8804a", "#f4c098", "#6a3a1a"),
               ("#3fae49", "#c8f4b0", "#164a1c")]  # (4: the green crown, ten green coins' prize)
CROWN_GEMS = ["#e2453c", "#3a8ae0", "#3fae49"]


def crown_frames(tier):
    """A little crown, spinning (face, 3/4, edge, 3/4), 22x22."""
    body_c, shine_c, ink_c = (H(c) for c in CROWN_TIERS[tier])
    frames = []
    for f, wk in enumerate((1.0, 0.62, 0.16, 0.62)):
        c = cv(22, 22)
        cx = 11
        half = 8.0 * wk

        def X(dx):
            return cx + dx * wk
        if wk > 0.3:
            c.poly([(X(-8), 18), (X(-8), 9), (X(-5), 12.5), (X(0), 5), (X(5), 12.5), (X(8), 9), (X(8), 18)], body_c)
            c.rect(int(round(X(-8))), 15, max(int(round(half * 2)), 1), 3, S(body_c, 0.82))
            c.line(int(round(X(-6))), 13, int(round(X(-6))), 16, shine_c)
            for k, dx in enumerate((-5, 0, 5)):
                c.circle(X(dx), 16, 1.2 if wk > 0.8 else 0.8, H(CROWN_GEMS[k]))
            for dx, top in ((-8, 9), (0, 5), (8, 9)):
                c.circle(X(dx), top, 1.3, shine_c)
        else:
            c.rect(10, 6, 2, 12, body_c)
            c.rect(10, 6, 1, 12, shine_c)
        frames.append(finish(c, ink_c))
    return frames


# seeds: one kind for each world, in world order (Seeds.KINDS): (name, body, detail)
SEED_KINDS = [("acorn", "#c8843a", "#7a4a20"), ("pinecone", "#9a6a44", "#5a3a22"), ("pip", "#ff9a2a", "#c8641a"),
              ("ember", "#e2453c", "#ffd23a"), ("cactus", "#7ac85a", "#3f8a3a"), ("coconut", "#8a5a3a", "#f4ead8"),
              ("date", "#b0642a", "#6a3a18"), ("spore", "#b07aff", "#e8d4ff")]


def seed_frames(k):
    """A fat little seed with a face and a leaf sprouting on top. Frames: idle0, idle1 (bob), squash, stretch."""
    name, body_hex, det_hex = SEED_KINDS[k]
    body, det = H(body_hex), H(det_hex)
    frames = []
    for f in range(4):
        c = cv(16, 18)
        sq = 1 if f == 2 else (-1 if f == 3 else 0)
        cy = 12 + (1 if f == 1 else 0) + (1 if sq > 0 else 0) - (1 if sq < 0 else 0)
        rx, ry = 5 + (1 if sq > 0 else 0), 5 - (1 if sq > 0 else 0) + (1 if sq < 0 else 0)
        if name in ("date", "spore"):
            ry += 1
        c.ellipse(8, cy, rx, ry, body)
        c.ellipse(8, cy + 2, rx - 2, ry - 2.5, S(body, 0.88))
        top = cy - ry
        if name == "acorn":
            c.ellipse(8, top + 1, rx + 1, 2.5, det)
            c.rect(7, top - 2, 2, 2, det)
        elif name == "pinecone":
            for yy in range(int(top) + 2, int(cy + ry) - 1, 2):
                c.line(4, yy, 12, yy, det)
        elif name == "pip":
            for dx in (-2, 2):
                c.line(8 + dx, int(top) + 1, 8 + dx, int(cy + ry) - 1, det)
        elif name == "ember":
            c.ellipse(8, cy - 1, rx - 2, ry - 2, det)
        elif name == "cactus":
            for dx, dy in ((-5, -1), (5, -1), (-4, 3), (4, 3)):
                c.px(8 + dx, cy + dy, H("#ffffff"))
        elif name == "coconut":
            c.ellipse(8, top + 1, rx - 1, 1.6, S(body, 0.7))
            c.ellipse(8, cy + 1, 3, 2.5, det)
        elif name == "date":
            c.line(8, int(top) + 1, 8, int(top) + 3, det)
        elif name == "spore":
            for dx, dy in ((-3, -2), (3, 0), (0, 3)):
                c.circle(8 + dx, cy + dy, 0.9, det)
        c.line(8, int(top), 8, int(top) - 3, H("#2f7d25"))  # the sprout on top
        c.ellipse(10, top - 3, 2.2, 1.2, H("#4caf3a"))
        if f != 1 or True:
            c.ellipse(6, top - 2, 1.6, 0.9, H("#5fc04a"))
        ey = cy - (0 if sq >= 0 else 1)
        face = det if name == "coconut" else H("#2a1a1a")
        c.rect(5, ey, 1, 2, H("#1a1210"))
        c.rect(10, ey, 1, 2, H("#1a1210"))
        c.px(4, ey + 2, H("#ff9aa0"))
        c.px(11, ey + 2, H("#ff9aa0"))
        if name != "coconut":
            c.px(7, ey + 2, face)
            c.px(8, ey + 2, face)
        frames.append(finish(c))
    return frames


def _ears(c, t, body, kind="round", inner="#ffb0b8"):
    for sd in (-1, 1):
        if kind == "round":
            c.circle(8 + sd * 4.5, t + 1, 2, body)
            c.circle(8 + sd * 4.5, t + 1, 1, H(inner))
        elif kind == "pointy":
            c.poly([(8 + sd * 1.5, t + 1), (8 + sd * 5, t - 4), (8 + sd * 6, t + 2)], body)
            c.px(8 + sd * 4.5, t - 1, H(inner))
        elif kind == "side":
            c.ellipse(8 + sd * 6.6, t + 2.5, 2, 1.1, body)
            c.px(8 + sd * 7, t + 2.5, H(inner))
        else:
            c.ellipse(8 + sd * 3, t - 3.5, 1.7, 4.3, body)
            c.ellipse(8 + sd * 3, t - 3.5, 0.7, 2.8, H(inner))


def _muzzle(c, cy, col, nose):
    c.ellipse(8, cy + 2, 3, 2, H(col))
    c.px(8, cy + 1, H(nose))
    c.px(7, cy + 1, H(nose))


def _w_polarbear(c, t, cy, rx, ry, body):
    _ears(c, t, body)
    _muzzle(c, cy, "#ffffff", "#2a2030")
    c.rect(3, cy + 3, 10, 2, H("#3f7ad0"))
    c.rect(11, cy + 3, 2, 3, H("#9ac0f4"))


def _w_arcticfox(c, t, cy, rx, ry, body):
    c.ellipse(14, cy + 1, 1.9, 3.4, body)
    c.ellipse(14, cy - 1, 1.4, 1.5, H("#ffffff"))
    _ears(c, t, body, "pointy")
    _muzzle(c, cy, "#ffffff", "#2a2030")


def _w_reindeer(c, t, cy, rx, ry, body):
    _ears(c, t, body, "side")
    for sd in (-1, 1):
        c.line(8 + sd * 2, t, 8 + sd * 4, t - 4, H("#7a5230"))
        c.line(8 + sd * 3, t - 2, 8 + sd * 6, t - 3, H("#7a5230"))
    c.ellipse(8, cy + 2, 3, 2, H("#f0dcc4"))
    c.circle(8, cy + 1, 1.3, H("#ff4a3a"))


def _w_husky(c, t, cy, rx, ry, body):
    c.ellipse(14, cy, 1.9, 3, body)
    c.px(14, cy - 2, H("#ffffff"))
    _ears(c, t, body, "pointy")
    for sd in (-1, 1):
        c.ellipse(8 + sd * 2.6, cy - 0.5, 2.2, 2.4, H("#f8faff"))
    _muzzle(c, cy, "#f8faff", "#2a2030")


def _w_yeti(c, t, cy, rx, ry, body):
    for sd in (-1, 1):
        c.poly([(8 + sd * 2, t + 1), (8 + sd * 5, t - 4), (8 + sd * 5, t + 2)], H("#f0e6d0"))
        for k in range(3):
            c.poly([(8 + sd * 5, cy - 3 + k * 2.5), (8 + sd * 8, cy - 1 + k * 2.5), (8 + sd * 5, cy + k * 2.5)], body)
    c.ellipse(8, cy, 4.4, 3, H("#8fb8e8"))


def _w_walrus(c, t, cy, rx, ry, body):
    for sd in (-1, 1):
        c.ellipse(8 + sd * 6.6, cy + 3, 1.6, 1.1, S(body, 0.85))
    c.ellipse(8, cy + 2, 3.6, 1.8, H("#ecd4c4"))
    c.rect(7, cy + 1, 2, 1, H("#2a2030"))
    for x in (6, 9):
        c.rect(x, cy + 3, 1, 3, H("#fff8e6"))


def _w_snowleopard(c, t, cy, rx, ry, body):
    c.ellipse(14, cy, 1.5, 3.6, body)
    c.px(14, cy - 2, H("#5a6078"))
    c.px(14, cy, H("#5a6078"))
    _ears(c, t, body)
    for x, y in ((4, t + 2), (8, t + 1), (11, t + 2), (3, cy + 1), (13, cy + 1), (4, cy + 3), (12, cy + 3)):
        c.px(x, y, H("#5a6078"))
    _muzzle(c, cy, "#ffffff", "#ff8aa0")


def _w_snowflake(c, t, cy, rx, ry, body):
    for dx, dy in ((0, 1), (1, 0.5), (1, -0.5)):
        c.line(8 - dx * 4, t - 4 - dy * 3.5, 8 + dx * 4, t - 4 + dy * 3.5, H("#f0fbff"))
    c.px(8, t - 4, H("#7ac0f4"))
    c.px(3, cy - 2, H("#ffffff"))
    c.px(12, cy + 3, H("#ffffff"))


def _w_cloud(c, t, cy, rx, ry, body):
    for x, y, r in ((4, t + 1, 2.8), (8, t - 1, 3.2), (12, t + 1, 2.7), (2, cy + 1, 2.3), (14, cy + 1, 2.3), (4, cy + 4, 2.2), (12, cy + 4, 2.2)):
        c.circle(x, y, r, body)
    c.ellipse(8, cy + 1, 5, 3.6, body)
    c.line(3, cy + 5, 13, cy + 5, H("#c4dcfa"))


def _w_toucan(c, t, cy, rx, ry, body):
    c.ellipse(8, cy, 4.2, 3.4, H("#fff6dc"))
    c.poly([(7, t - 3), (6, t + 1), (9, t + 1)], body)
    c.ellipse(8, cy + 2, 3.6, 1.6, H("#ffa02e"))
    c.rect(7, cy + 1, 2, 3, H("#ff6a2a"))
    c.rect(8, cy + 3, 1, 1, H("#2a2430"))


def _w_bluebird(c, t, cy, rx, ry, body):
    for sd in (-1, 1):
        c.ellipse(8 + sd * 6.6, cy, 1.8, 2.8, S(body, 0.78))
    c.poly([(7, t - 3), (6, t + 1), (9, t + 1)], body)
    c.ellipse(8, cy + 3, 4, 2, H("#ff9a5c"))
    c.poly([(6.5, cy + 1), (9.5, cy + 1), (8, cy + 2.6)], H("#ffc02a"))


def _w_butterfly(c, t, cy, rx, ry, body):
    for sd in (-1, 1):
        c.line(8 + sd, t, 8 + sd * 3, t - 4, H("#4a2a5a"))
        c.px(8 + sd * 3, t - 5, H("#ffd23a"))
        c.ellipse(8 + sd * 6, cy - 3.5, 2.2, 3.4, H("#ff8ad0"))
        c.px(8 + sd * 6, cy - 4, H("#8af0ff"))
        c.ellipse(8 + sd * 6.4, cy + 2, 1.8, 2, H("#ffc04a"))


def _w_pegasus(c, t, cy, rx, ry, body):
    _ears(c, t, body, "pointy")
    for k, col in enumerate(("#ff7a9a", "#ffe46a", "#8ae08a", "#7ab8ff", "#c08aff")):
        c.circle(6 + k, t - 0.5 - (1 if k in (1, 2, 3) else 0), 1.1, H(col))
    for sd in (-1, 1):
        c.ellipse(8 + sd * 6.8, cy - 2, 1.5, 3.2, H("#ffffff"))
        c.px(8 + sd * 6.8, cy, H("#ffc8e6"))
    c.ellipse(8, cy + 2, 2.8, 1.6, H("#ffb8c6"))


def _w_eagle(c, t, cy, rx, ry, body):
    for sd in (-1, 1):
        c.ellipse(8 + sd * 6.6, cy + 1, 1.8, 3, S(body, 0.75))
    c.ellipse(8, cy - 1.6, 5.4, 3.6, H("#fbf8f0"))
    for sd in (-1, 1):
        c.line(8 + sd * 1.5, cy - 2, 8 + sd * 4, cy - 3, H("#c89a30"))
    c.poly([(6, cy + 1), (10, cy + 1), (8, cy + 3.4)], H("#ffb02a"))


def _w_goat(c, t, cy, rx, ry, body):
    _ears(c, t, body, "side")
    for sd in (-1, 1):
        c.line(8 + sd * 2, t, 8 + sd * 4, t - 3, H("#a88858"))
        c.line(8 + sd * 4, t - 3, 8 + sd * 6, t - 2, H("#a88858"))
        c.line(8 + sd * 6, t - 2, 8 + sd * 6, t, H("#a88858"))
    _muzzle(c, cy, "#ffffff", "#ff8aa0")
    c.poly([(6.5, cy + 3), (9.5, cy + 3), (8, cy + 6)], H("#d8c8a8"))


def _w_dairycow(c, t, cy, rx, ry, body):
    _ears(c, t, body, "side")
    for sd in (-1, 1):
        c.poly([(8 + sd * 2, t + 1), (8 + sd * 3.5, t - 3), (8 + sd * 4, t + 1)], H("#efe0c0"))
    c.ellipse(11, t + 2, 2.6, 1.8, H("#3a3038"))
    c.ellipse(3.5, cy + 2, 1.8, 2, H("#3a3038"))
    c.ellipse(8, cy + 2, 3, 1.8, H("#ffb8c6"))
    c.rect(7, cy + 4, 2, 2, H("#f2c84b"))


def _w_donkey(c, t, cy, rx, ry, body):
    _ears(c, t, body, "long")
    c.rect(7, t - 2, 2, 4, H("#4a4660"))
    _muzzle(c, cy, "#ece4e0", "#2a2030")


def _w_pufferfish(c, t, cy, rx, ry, body):
    for k in range(9):
        a = math.pi * (0.95 + k * 1.1 / 8)
        x, y = 8 + math.cos(a) * (rx + 1.6), cy + math.sin(a) * (ry + 1.8)
        c.line(8 + math.cos(a) * (rx - 1), cy + math.sin(a) * (ry - 1), x, y, H("#f0a04a"))
    for sd in (-1, 1):
        c.ellipse(8 + sd * 6.6, cy + 1.5, 1.4, 1.2, H("#ffa84a"))
    c.ellipse(8, cy + 3, 4, 1.8, H("#fff6dc"))


def _w_seahorse(c, t, cy, rx, ry, body):
    for k in range(5):
        c.ellipse(4 + k * 2, t - (0 if k in (0, 4) else 1.4), 1.1, 1.8, H("#ffd86a"))
    c.line(14, cy + 3, 15, cy + 1, body)
    c.px(14, cy, body)
    c.ellipse(8, cy + 2, 1.9, 1.4, S(body, 0.88))
    c.px(8, cy + 2, H("#a83a6a"))


def _w_ladybug(c, t, cy, rx, ry, body):
    for sd in (-1, 1):
        c.line(8 + sd, t, 8 + sd * 3, t - 4, H("#2a2030"))
        c.px(8 + sd * 3, t - 5, H("#2a2030"))
        for x, y in ((4, t + 2.5), (5.6, cy)):
            c.circle(8 + sd * x, y, 1, H("#2a2030"))
    c.line(8, t, 8, t + 2, H("#2a2030"))
    c.ellipse(8, cy + 1, 4, 3, H("#ffd9b8"))


WILD_TOPS = {k[3:]: f for k, f in list(globals().items()) if k.startswith("_w_")}


def sprout_variant_frames(v):
    """A rescued friend. Frames: idle0 idle1 happy hop0 (squash) hop1 (stretch)."""
    body_c, cheek_c, top = SPROUTS[v]
    body, cheek = H(body_c), H(cheek_c)
    frames = []
    for f in range(5):
        c = cv(16, 20)
        bob = 1 if f == 1 else 0
        sq = 1 if f == 3 else (-1 if f == 4 else 0)  # squash / stretch
        cy = 14 + bob + (1 if sq > 0 else 0)
        rx, ry = 6 + (1 if sq > 0 else 0), 5 - (1 if sq > 0 else 0) + (1 if sq < 0 else 0)
        c.ellipse(8, cy, rx, ry, body)
        c.ellipse(8, cy + 2, rx - 2, ry - 2.5, S(body, 0.92))
        t = cy - ry  # top of the head
        if top == "leaves":
            c.line(8, t, 8, t - 4, H("#2f7d25"))
            c.ellipse(5, t - 4, 3, 1.5, H("#4caf3a"))
            c.ellipse(11, t - 5, 3, 1.5, H("#4caf3a"))
        elif top == "flower":
            c.line(8, t, 8, t - 3, H("#2f7d25"))
            for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2)):
                c.circle(8 + dx, t - 5 + dy, 1.6, H("#ffffff"))
            c.circle(8, t - 5, 1.3, H("#ffd23a"))
        elif top == "bigleaf":
            c.line(8, t, 9, t - 3, H("#2f7d25"))
            c.ellipse(11, t - 5, 4, 2.2, H("#3fbf5a"))
            c.line(8, t - 4, 14, t - 6, H("#2a8a3a"))
        elif top == "mushroom":
            c.ellipse(8, t - 1, 7, 3.5, H("#e2453c"))
            c.rect(1, t, 14, 1, H("#ffffff"))
            for sx in (5, 10):
                c.circle(sx, t - 2, 1.1, H("#ffffff"))
        elif top == "acorn":
            c.ellipse(8, t, 6.5, 3, H("#8a5a2a"))
            for sx in range(3, 14, 3):
                c.px(sx, t - 1, H("#b07a3a"))
            c.line(8, t - 3, 9, t - 5, H("#5a3a1a"))
        elif top == "bow":
            c.line(8, t, 8, t - 2, H("#2f7d25"))
            c.poly([(8, t - 3), (3, t - 6), (3, t - 1)], H("#e2453c"))
            c.poly([(8, t - 3), (13, t - 6), (13, t - 1)], H("#e2453c"))
            c.circle(8, t - 3, 1.2, H("#ff8a7a"))
        elif top == "crown":
            c.poly([(3, t + 1), (3, t - 4), (5, t - 2), (8, t - 5), (11, t - 2), (13, t - 4), (13, t + 1)], H("#f2c632"))
            c.px(8, t - 2, H("#e2453c"))
        elif top == "beanie":
            c.ellipse(8, t, 6.5, 3.5, H("#3f6fbf"))
            c.rect(2, t + 1, 12, 2, H("#f4f4f4"))
            c.circle(8, t - 4, 1.8, H("#f4f4f4"))
        elif top == "star":
            c.line(8, t, 8, t - 2, H("#2f7d25"))
            # Five-pointed star
            c.poly([(8, t - 6), (9, t - 4), (11, t - 4), (10, t - 2), (11, t), (8, t - 1), (5, t), (6, t - 2), (5, t - 4), (7, t - 4)], H("#ffd23a"))
            c.px(8, t - 4, H("#ffe14d"))
        elif top == "berries":
            c.line(8, t, 8, t - 3, H("#2f7d25"))
            c.ellipse(6, t - 4, 2, 1.2, H("#4caf3a"))
            c.ellipse(10, t - 5, 2, 1.2, H("#4caf3a"))
            # Berry cluster
            c.circle(6, t - 3, 1.2, H("#e2453c"))
            c.circle(8, t - 4, 1.2, H("#e2453c"))
            c.circle(10, t - 3, 1.2, H("#e2453c"))
        elif top == "sprout":
            c.line(8, t, 8, t - 2, H("#2f7d25"))
            # Little baby sprout growing
            c.ellipse(8, t - 4, 2.5, 2, H("#8aa83a"))
            c.line(8, t - 6, 8, t - 7, H("#2f7d25"))
            c.ellipse(7, t - 7, 1.5, 0.8, H("#4caf3a"))
            c.ellipse(9, t - 7, 1.5, 0.8, H("#4caf3a"))
        elif top == "crystal":
            # Crystal cluster
            c.poly([(8, t - 6), (9, t - 3), (8, t - 1), (7, t - 3)], H("#a0d0ff"))
            c.poly([(6, t - 4), (7, t - 1), (5, t - 1), (5, t - 3)], H("#c0e0ff"))
            c.poly([(10, t - 5), (11, t - 1), (9, t - 1), (10, t - 3)], H("#80c0ff"))
            c.px(8, t - 5, H("#ffffff"))
        elif top == "horn":
            # Unicorn-style horn
            c.poly([(8, t - 6), (9, t), (7, t)], H("#ffd8e8"))
            for hy in (t - 2, t - 4):
                c.line(7, hy, 9, hy, H("#ffb0d0"))
        elif top == "hat":
            # Witch/wizard hat
            c.ellipse(8, t + 1, 7, 2.5, H("#5a3a8a"))
            c.poly([(6, t), (10, t), (8, t - 6)], H("#5a3a8a"))
            c.rect(6, t - 2, 4, 1, H("#f2c632"))
        elif top == "antlers":
            # Deer antlers
            c.line(6, t, 4, t - 3, H("#8a5a2a"))
            c.line(4, t - 3, 2, t - 2, H("#8a5a2a"))
            c.line(4, t - 3, 3, t - 5, H("#8a5a2a"))
            c.line(10, t, 12, t - 3, H("#8a5a2a"))
            c.line(12, t - 3, 14, t - 2, H("#8a5a2a"))
            c.line(12, t - 3, 13, t - 5, H("#8a5a2a"))
        elif top == "shell":
            # Snail shell spiral
            c.ellipse(8, t - 1, 6, 3.5, H("#ff9a7a"))
            c.ellipse(8, t - 1, 4, 2, H("#ffc8a8"))
            c.circle(10, t - 1, 1.5, H("#ff8a6a"))
        elif top == "feather":
            c.line(8, t, 8, t - 5, H("#3a8fbf"))
            # Feather shape
            c.poly([(8, t - 6), (11, t - 4), (8, t - 3)], H("#5aafd8"))
            c.poly([(8, t - 6), (5, t - 4), (8, t - 3)], H("#5aafd8"))
            c.line(8, t - 6, 8, t - 3, H("#2a6a8a"))
        elif top == "petal":
            # Flower petal crown
            for angle in range(0, 360, 72):
                a = math.radians(angle)
                px, py = 8 + 3 * math.cos(a), t - 3 + 3 * math.sin(a)
                c.ellipse(px, py, 1.8, 1.2, H("#ff9ac8"))
            c.circle(8, t - 3, 1.5, H("#ffd23a"))
        elif top in WILD_TOPS:
            WILD_TOPS[top](c, t, cy, rx, ry, body)
        elif top == "cat":
            for sd in (-1, 1):
                c.poly([(8 + sd * 2, t + 2), (8 + sd * 6, t - 4), (8 + sd * 6, t + 3)], body)
                c.poly([(8 + sd * 3.5, t + 1), (8 + sd * 5.5, t - 2), (8 + sd * 5.5, t + 2)], H("#ff9ab0"))
            for sd in (-1, 1):
                c.line(8 + sd * 4, cy + 1, 8 + sd * 7, cy, H("#8a5a3a"))  # whiskers
        elif top == "bunny":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 3, t - 4, 1.8, 4.5, body)
                c.ellipse(8 + sd * 3, t - 4, 0.8, 3, H("#ffb0c8"))
        elif top == "frog":
            for sd in (-1, 1):
                c.circle(8 + sd * 3, t, 2.4, body)
                c.circle(8 + sd * 3, t - 0.5, 1.4, H("#ffffff"))
                c.px(8 + sd * 3, t - 1, H("#1a1a1a"))
            c.line(5, cy + 2, 11, cy + 2, H("#3a8a2a"))
        elif top == "dragon":
            for sd in (-1, 1):
                c.poly([(8 + sd * 6, cy - 1), (8 + sd * 8, cy - 6), (8 + sd * 7, cy + 1)], H("#c84a3a"))  # wings
                c.poly([(8 + sd * 2, t + 1), (8 + sd * 4, t - 4), (8 + sd * 4, t + 1)], H("#ffe6b0"))  # horns
        elif top == "ghost":
            c.poly([(8, t - 5), (6, t + 1), (10, t + 1)], body)
            c.px(8, t - 3, H("#d8e0ff"))
            for x in (3, 7, 11):
                c.px(x, cy + ry, CLEAR)
        elif top == "robot":
            c.line(8, t, 8, t - 4, H("#5a5f6b"))
            c.circle(8, t - 5, 1.6, H("#ff5a5a"))
            c.rect(1, cy - 1, 2, 3, H("#5a5f6b"))
            c.rect(13, cy - 1, 2, 3, H("#5a5f6b"))
            c.rect(6, cy + 2, 4, 1, H("#4ad86a"))
        elif top == "alien":
            for sd in (-1, 1):
                c.line(8 + sd * 2, t, 8 + sd * 4, t - 5, H("#4a9a3a"))
                c.circle(8 + sd * 4, t - 6, 1.3, H("#ffe14d"))
        elif top == "penguin":
            c.ellipse(8, cy + 1, 4.2, 3.6, H("#f4f6ff"))
            c.poly([(8, t - 3), (7, t + 1), (9, t + 1)], body)
            c.poly([(6.5, cy + 1), (9.5, cy + 1), (8, cy + 2.6)], H("#ffb02a"))
        elif top == "bee":
            for y in (cy + 1, cy + 3):
                c.line(3, y, 13, y, H("#3a2a1a"))
            for sd in (-1, 1):
                c.ellipse(8 + sd * 5, t, 2.6, 1.7, H("#e0f4ff"))
                c.line(8 + sd, t, 8 + sd * 3, t - 4, H("#3a2a1a"))
                c.px(8 + sd * 3, t - 5, H("#3a2a1a"))
        elif top == "squid":
            c.poly([(2, t + 3), (8, t - 6), (14, t + 3)], body)
            for x in (4, 12):
                c.px(x, t + 1, S(body, 0.75))
            for x in (4, 7, 10):
                c.rect(x, cy + ry - 1, 2, 2, S(body, 0.85))
        elif top == "dino":
            for x, h in ((4, 3), (7, 4), (10, 3)):
                c.poly([(x, t + 2), (x + 1.5, t - h + 1), (x + 3, t + 2)], H("#ffb02a"))
        elif top == "fox":
            for sd in (-1, 1):
                c.poly([(8 + sd * 1.5, t + 1), (8 + sd * 5, t - 5), (8 + sd * 6, t + 2)], body)
                c.px(8 + sd * 5, t - 4, H("#3a2a1a"))
            c.ellipse(8, cy + 2, 3, 2, H("#fff4e8"))
        elif top == "owl":
            for sd in (-1, 1):
                c.poly([(8 + sd * 3, t + 1), (8 + sd * 6, t - 3), (8 + sd * 6, t + 2)], H("#8a6040"))
                c.circle(8 + sd * 2.5, cy - 1.5, 2.4, H("#fff4d8"))
            c.poly([(7, cy + 1), (9, cy + 1), (8, cy + 2.5)], H("#ffb02a"))
        elif top == "slime":
            c.ellipse(8, t + 1, 3, 2, body)
            c.circle(8, t - 1, 1.6, body)
            c.px(7, t - 1, H("#ffffff"))
            c.px(4, cy - 2, H("#ffffff"))
        elif top == "pumpkin":
            for x in (5, 11):
                c.line(x, t + 2, x, cy + 3, S(body, 0.8))
            c.rect(7, t - 3, 2, 3, H("#5a3a1a"))
            c.ellipse(11, t - 2, 2.5, 1.2, H("#4caf3a"))
        elif top == "cactus":
            for x, y in ((3, cy - 1), (13, cy), (5, cy + 3), (11, cy + 3), (8, cy + 4)):
                c.px(x, y, H("#2a6a2a"))
            c.circle(8, t - 1, 1.9, H("#ff6ab0"))
            c.px(8, t - 1, H("#ffe14d"))
        elif top == "snowman":
            c.rect(4, t - 1, 8, 1, H("#1a1a22"))
            c.rect(5, t - 5, 6, 4, H("#1a1a22"))
            c.rect(5, t - 2, 6, 1, H("#d8323c"))
            c.poly([(8, cy + 1), (12, cy + 1.6), (8, cy + 2.2)], H("#ff8a1a"))
        elif top == "jelly":
            c.ellipse(8, t - 1, 5.5, 3, H("#d8a8ff"))
            c.rect(2, t, 12, 2, CLEAR)
            for x in (4, 7, 10, 12):
                c.line(x, t, x + (1 if x % 2 else -1), t + 2, H("#d8a8ff"))
        elif top == "starry":
            for k in range(5):
                a2 = -math.pi / 2 + k * 2 * math.pi / 5
                x0, y0 = 8 + 6.5 * math.cos(a2), cy + 5.5 * math.sin(a2)
                c.poly([(x0, y0 - 1.5), (x0 + 1.5, y0), (x0, y0 + 1.5), (x0 - 1.5, y0)], H("#ffe14d"))
        elif top == "mole":
            c.ellipse(8, t + 1, 6, 2.6, H("#ffcc1a"))
            c.rect(2, t + 2, 12, 1, H("#c8941a"))
            c.circle(8, t - 1, 1.5, H("#fff8c0"))
            c.px(8, cy + 1, H("#ff7a9a"))
        elif top == "hamster":
            for sd in (-1, 1):
                c.circle(8 + sd * 4, t + 1, 1.8, body)
                c.circle(8 + sd * 4, t + 1, 0.9, H("#ffb0b0"))
            c.ellipse(8, cy + 2, 4, 2.2, H("#fff4e0"))
        elif top == "puppy":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 6, cy - 1, 1.8, 3.6, H("#8a5a3a"))  # floppy ears
            c.circle(8, cy + 1, 1.1, H("#3a2a1a"))
        elif top == "panda":
            for sd in (-1, 1):
                c.circle(8 + sd * 4.5, t + 1, 2, H("#1a1a22"))
                c.ellipse(8 + sd * 2.5, cy - 1.5, 2, 1.6, H("#1a1a22"))
        elif top == "koala":
            for sd in (-1, 1):
                c.circle(8 + sd * 5.5, t + 2, 2.8, body)
                c.circle(8 + sd * 5.5, t + 2, 1.5, H("#f4e8f0"))
            c.ellipse(8, cy + 1, 1.5, 1.8, H("#3a3a44"))
        elif top == "pig":
            for sd in (-1, 1):
                c.poly([(8 + sd * 3, t + 1), (8 + sd * 5, t - 3), (8 + sd * 6, t + 2)], S(body, 0.85))
            c.ellipse(8, cy + 1.5, 2.2, 1.5, S(body, 0.8))
            c.px(7, cy + 1, H("#a84a6a"))
            c.px(9, cy + 1, H("#a84a6a"))
        elif top == "sheep":
            for x, y in ((3, t + 1), (6, t - 1), (10, t - 1), (13, t + 1), (8, t - 2)):
                c.circle(x, y, 2.2, H("#ffffff"))
            c.ellipse(8, cy, 4, 3.5, H("#3a3040"))
        elif top == "monkey":
            for sd in (-1, 1):
                c.circle(8 + sd * 6.5, cy - 1, 2, body)
                c.circle(8 + sd * 6.5, cy - 1, 1, H("#ffd8b0"))
            c.ellipse(8, cy + 0.5, 4, 3, H("#ffd8b0"))
        elif top == "lion":
            for k in range(10):
                a2 = k * 2 * math.pi / 10
                c.circle(8 + 6.5 * math.cos(a2), cy + 5.5 * math.sin(a2) - 1, 2.0, H("#c86a1a"))
            c.ellipse(8, cy, 5.5, 4.5, body)
        elif top == "bear":
            for sd in (-1, 1):
                c.circle(8 + sd * 4.5, t + 1, 2, body)
                c.circle(8 + sd * 4.5, t + 1, 1, S(body, 0.75))
            c.ellipse(8, cy + 1.5, 2.5, 1.8, H("#e8c8a0"))
            c.px(8, cy + 1, H("#2a1a1a"))
        elif top == "chick":
            for x in (7, 8, 9):
                c.line(x, t, x + (x - 8), t - 3, H("#ffd23a"))
            c.poly([(6.5, cy + 1), (9.5, cy + 1), (8, cy + 2.6)], H("#ff9a1a"))
        elif top == "mouse":
            for sd in (-1, 1):
                c.circle(8 + sd * 5, t, 3, body)
                c.circle(8 + sd * 5, t, 1.8, H("#ffb0c8"))
            c.px(8, cy + 1, H("#ff7a9a"))
        elif top == "raccoon":
            c.rect(3, cy - 3, 10, 3, H("#2a2a32"))
            for sd in (-1, 1):
                c.poly([(8 + sd * 2, t + 1), (8 + sd * 5, t - 3), (8 + sd * 6, t + 2)], body)
            c.ellipse(8, cy + 2, 3, 1.6, H("#f4f4f4"))
        elif top == "turtle":
            c.ellipse(8, t + 1, 6.5, 3.5, H("#7a5a2a"))
            c.rect(1, t + 2, 14, 2, CLEAR)
            for x in (5, 8, 11):
                c.px(x, t, H("#c8a050"))
        elif top == "hedgehog":
            for x in range(2, 15, 2):
                c.poly([(x - 1, t + 3), (x, t - 3 + abs(x - 8) * 0.4), (x + 1, t + 3)], H("#6a4a2a"))
            c.ellipse(8, cy + 1, 4, 3, H("#f4dcc0"))
        elif top == "fawn":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 6, t + 1, 2.4, 1.3, body)
            for x, y in ((4, cy + 1), (11, cy), (6, cy + 3), (10, cy + 3)):
                c.px(x, y, H("#fff4e0"))
            c.line(6, t, 5, t - 3, H("#8a5a2a"))
            c.line(10, t, 11, t - 3, H("#8a5a2a"))
        elif top == "duckling":
            c.circle(8, t - 1, 1.5, body)
            c.ellipse(8, cy + 1.5, 3, 1.4, H("#ff9a1a"))
        elif top == "bat":
            for sd in (-1, 1):
                c.poly([(8 + sd * 5, cy - 2), (8 + sd * 9, cy - 5), (8 + sd * 8, cy + 1), (8 + sd * 6, cy + 2)], S(body, 0.8))
                c.poly([(8 + sd * 2, t + 1), (8 + sd * 4, t - 3), (8 + sd * 5, t + 2)], body)
            c.px(7, cy + 2, H("#ffffff"))
            c.px(9, cy + 2, H("#ffffff"))
        elif top == "seal":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 6.5, cy + 3, 2, 1, S(body, 0.8))  # flippers
                c.line(8 + sd * 2, cy + 1, 8 + sd * 5, cy + 0.5, H("#5a6a7a"))  # whiskers
            c.circle(8, cy + 0.5, 1, H("#2a2a32"))
        elif top == "otter":
            for sd in (-1, 1):
                c.circle(8 + sd * 4.5, t + 1.5, 1.4, S(body, 0.8))
            c.ellipse(8, cy + 1.5, 3.5, 2.4, H("#e8d0b0"))
            c.px(8, cy + 1, H("#2a1a1a"))
            c.ellipse(13, cy + 3, 2, 1.2, H("#a8d8ff"))  # a shell to crack
        elif top == "crab":
            for sd in (-1, 1):
                c.circle(8 + sd * 7, cy - 2, 2, body)
                c.px(8 + sd * 7, cy - 4, CLEAR)
                c.line(8 + sd * 2, t + 1, 8 + sd * 2, t - 2, S(body, 0.8))
                c.circle(8 + sd * 2, t - 3, 1.2, H("#ffffff"))
        elif top == "phoenix":
            for k, (dx, hgt, col) in enumerate(((-3, 4, "#ff3a1a"), (0, 6, "#ffd23a"), (3, 4, "#ff3a1a"), (-1, 5, "#ff8a1a"), (1, 5, "#ff8a1a"))):
                c.poly([(8 + dx - 1.5, t + 1), (8 + dx, t - hgt), (8 + dx + 1.5, t + 1)], H(col))
        elif top == "narwhal":
            c.line(8, t, 8, t - 6, H("#f4ecd0"))
            for y in range(t - 5, t, 2):
                c.px(8, y, H("#c8b88a"))
            c.ellipse(8, cy + 2, 4, 2, S(body, 1.15))
        elif top == "axolotl":
            for sd in (-1, 1):
                for k in range(3):
                    c.line(8 + sd * 5, cy - 3 + k * 2, 8 + sd * 8, cy - 5 + k * 2, H("#ff5a9a"))
        elif top == "capybara":
            for sd in (-1, 1):
                c.circle(8 + sd * 4, t + 1, 1.3, S(body, 0.7))
            c.ellipse(8, cy + 1.5, 4, 2.4, S(body, 0.8))
            c.px(7, cy + 1, H("#2a1a12"))
            c.px(9, cy + 1, H("#2a1a12"))
        elif top == "redpanda":
            for sd in (-1, 1):
                c.poly([(8 + sd * 2, t + 2), (8 + sd * 5, t - 3), (8 + sd * 7, t + 2)], body)
                c.poly([(8 + sd * 3.5, t + 1), (8 + sd * 5, t - 1), (8 + sd * 6, t + 1)], H("#fff4e8"))
                c.ellipse(8 + sd * 3, cy - 1, 1.6, 1.2, H("#fff4e8"))
            c.ellipse(8, cy + 2, 2.5, 1.6, H("#fff4e8"))
        elif top == "llama":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 4, t - 2, 1.2, 3, body)
            for x in (6, 8, 10):
                c.circle(x, t, 1.8, H("#ffffff"))
            c.ellipse(8, cy + 1.5, 3, 2, S(body, 0.9))
        elif top == "flamingo":
            c.line(8, t, 9, t - 4, H("#ff5a8a"))
            c.circle(10, t - 4, 1.4, H("#ff5a8a"))
            c.poly([(8, cy), (12, cy + 1), (8, cy + 2)], H("#f4f4f4"))
            c.px(12, cy + 1, H("#1a1a1a"))
        elif top == "peacock":
            for k in range(7):
                a2 = math.pi * (0.15 + 0.7 * k / 6)
                x, y = 8 - 7 * math.cos(a2), t + 2 - 7 * math.sin(a2)
                c.line(8, t + 1, x, y, H("#1a6a5a"))
                c.circle(x, y, 1.6, H("#2ac8a8"))
                c.px(int(round(x)), int(round(y)), H("#3a3aff"))
            c.px(8, t - 1, H("#ffd23a"))
        elif top == "whale":
            for dx in (-2, 0, 2):
                c.line(8, t, 8 + dx, t - 4, H("#9ad8ff"))
                c.circle(8 + dx, t - 5, 0.9, H("#c8ecff"))
            c.ellipse(8, cy + 2.5, 5, 2, H("#e8f4ff"))
        elif top == "octopus":
            for x in (3, 6, 10, 13):
                c.circle(x, cy + ry, 1.4, body)
            for x in (5, 11):
                c.px(x, t + 2, S(body, 1.3))
        elif top == "shark":
            c.poly([(5, t + 1), (9, t - 5), (11, t + 1)], S(body, 0.85))
            c.ellipse(8, cy + 2.5, 4, 1.8, H("#f4f8ff"))
            for x in range(5, 12, 2):
                c.px(x, cy + 2, H("#ffffff"))
        elif top == "tiger":
            for sd in (-1, 1):
                c.circle(8 + sd * 4.5, t + 1, 1.8, body)
                c.circle(8 + sd * 4.5, t + 1, 0.9, H("#2a1a12"))
            for x in (6, 8, 10):
                c.line(x, t, x, t + 2, H("#2a1a12"))
            c.ellipse(8, cy + 2, 3, 1.8, H("#fff4e8"))
        elif top == "zebra":
            for x in range(3, 14, 3):
                c.line(x, t + 1, x + 1, t + 4, H("#1a1a22"))
            for x in (6, 8, 10):
                c.line(x, t, x, t - 3, H("#1a1a22"))
            c.ellipse(8, cy + 2, 3, 1.8, H("#3a3a44"))
        elif top == "elephant":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 6.5, cy - 1, 2.6, 4, S(body, 0.9))
                c.ellipse(8 + sd * 6.5, cy - 1, 1.4, 2.6, H("#ffb0c0"))
            c.line(8, cy + 1, 8, cy + 4, S(body, 0.85))
            c.line(9, cy + 1, 9, cy + 4, S(body, 0.85))
        elif top == "parrot":
            for dx, col in ((-1, "#e2453c"), (1, "#ffd23a"), (0, "#3a8aff")):
                c.line(8, t, 8 + dx * 2, t - 4, H(col))
            c.poly([(7, cy), (10, cy + 1), (8, cy + 3)], H("#ffb02a"))
        elif top == "sloth":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 2.5, cy - 1.5, 2.2, 1.6, H("#6a4a32"))
            c.ellipse(8, cy + 1.5, 2, 1.2, H("#4a3a2a"))
            c.ellipse(8, t + 1, 4, 1.5, S(body, 0.85))
        elif top == "griffin":
            for dx, hgt in ((-2, 3), (0, 4), (2, 3)):
                c.line(8, t + 1, 8 + dx, t - hgt, H("#f4f4f4"))
            for sd in (-1, 1):
                c.poly([(8 + sd * 5, cy), (8 + sd * 8, cy - 5), (8 + sd * 7, cy + 2)], H("#c8964a"))
            c.poly([(7, cy), (9, cy), (8, cy + 2)], H("#ffb02a"))
        elif top == "kitsune":
            for sd in (-1, 1):
                c.poly([(8 + sd * 2, t + 2), (8 + sd * 5, t - 4), (8 + sd * 7, t + 2)], body)
                c.poly([(8 + sd * 4, t + 1), (8 + sd * 5, t - 2), (8 + sd * 6, t + 1)], H("#ff6a8a"))
                c.line(8 + sd * 3, cy - 3, 8 + sd * 4, cy - 2, H("#ff3a5a"))
            c.circle(8, t + 1, 0.9, H("#ff3a5a"))
        elif top == "goldragon":
            for sd in (-1, 1):
                c.line(8 + sd * 3, t + 1, 8 + sd * 5, t - 3, H("#fff4a0"))
                c.poly([(8 + sd * 5, cy - 1), (8 + sd * 8, cy - 6), (8 + sd * 8, cy + 1)], H("#ffb02a"))
            c.px(8, t + 1, H("#e2453c"))
        elif top == "cockatiel":  # a grey cockatiel: yellow face, a crest swept back, orange cheeks, white wing bars
            c.ellipse(8, cy - 2, 4.2, 2.6, H("#f2dc72"))
            for dx, hgt, col in ((-1, 4, "#d8cf98"), (0, 6, "#f2dc72"), (1, 5, "#e6da8a"), (2, 3, "#b8b2aa")):
                c.line(8 + dx, t + 1, 8 + dx - 2, t - hgt, H(col))
            for sd in (-1, 1):
                c.ellipse(8 + sd * 5, cy + 1, 1.4, 2.2, H("#f8f6f0"))
            c.poly([(7, cy - 1), (9, cy - 1), (8, cy + 1)], H("#d0b4b0"))
            c.ellipse(4.5, cy - 0.5, 1.4, 1.2, cheek)  # (the big orange cheek patches)
            c.ellipse(11.5, cy - 0.5, 1.4, 1.2, cheek)
        elif top == "kingchick":  # King Clucksworth's: a little comb and a beak
            for dx in (-1, 0, 1):
                c.circle(8 + dx * 1.5, t - 1 - (1 if dx == 0 else 0), 1.3, H("#e8343a"))
            c.poly([(7, cy), (10, cy + 1), (7, cy + 2)], H("#f0a03a"))
            for sd in (-1, 1):
                c.ellipse(8 + sd * 6, cy + 1, 1.6, 2.4, S(body, 0.85))
        elif top == "slimeking":
            for sd in (-1, 1):
                c.ellipse(8 + sd * 5, cy + 4, 1.2, 2, S(body, 0.8))
            c.rect(5, t - 3, 7, 2, H("#e8b83a"))
            for px in (5, 8, 11):
                c.px(px, t - 4, H("#e8b83a"))
        elif top == "frostling":
            for dx, hgt in ((-3, 3), (0, 5), (3, 3)):
                c.poly([(8 + dx - 1.5, t + 1), (8 + dx, t - hgt), (8 + dx + 1.5, t + 1)], H("#e8f8ff"))
                c.line(8 + dx, t, 8 + dx, t - hgt + 1, H("#8ad0ff"))
        elif top == "phantling":
            for x in range(3, 14, 3):
                c.poly([(x, cy + 3), (x + 1.5, cy + 6), (x + 3, cy + 3)], body)
            c.rect(6, t - 2, 5, 2, H("#a070e8"))
            c.px(6, t - 3, H("#a070e8"))
            c.px(10, t - 3, H("#a070e8"))
        elif top == "boneling":
            c.rect(5, t - 2, 7, 2, H("#8a8a96"))
            for px in (5, 8, 11):
                c.px(px, t - 3, H("#8a8a96"))
            c.line(6, cy + 3, 10, cy + 3, S(body, 0.7))
        elif top == "drakeling":
            for sd in (-1, 1):
                c.poly([(8 + sd * 2, t + 1), (8 + sd * 3, t - 3), (8 + sd * 4, t + 1)], H("#f4ead2"))
                c.poly([(8 + sd * 5, cy - 1), (8 + sd * 9, cy - 5), (8 + sd * 8, cy + 1)], H("#8e1f2f"))
        elif top == "calf":
            for sd in (-1, 1):
                c.poly([(8 + sd * 3, t + 1), (8 + sd * 6, t - 2), (8 + sd * 4, t + 2)], H("#f0e6c8"))
            c.ellipse(8, cy + 2, 3, 1.6, H("#e8a0a0"))
        elif top == "piratepup":
            c.poly([(2, t + 1), (8, t - 4), (14, t + 1)], H("#2a2230"))
            c.rect(3, t, 10, 1, H("#e8b83a"))
            c.line(5, cy - 3, 11, cy - 1, H("#1a1a1a"))
            c.rect(9, cy - 2, 2, 2, H("#1a1a1a"))
        elif top == "sphinx":
            c.ellipse(8, t + 1, 6.5, 2.5, H("#3a6ad0"))
            for sd in (-1, 1):
                c.rect(8 + sd * 6 - 1, t + 1, 2, 6, H("#3a6ad0"))
                c.line(8 + sd * 6, t + 2, 8 + sd * 6, t + 6, H("#e8b83a"))
            c.line(4, t, 12, t, H("#e8b83a"))
        elif top == "zorbling":
            for sd in (-1, 1):
                c.line(8 + sd * 2, t, 8 + sd * 4, t - 4, S(body, 0.7))
                c.circle(8 + sd * 4, t - 4, 1.2, H("#ff6af0"))
            c.ellipse(8, cy + 2, 8, 1.5, H("#a8b0c4"))
        elif top == "lazyllama":  # a dozy llama: one ear up and one flopped, a mop of wool, tucked hooves, a woven blanket, z's
            for sd in (-1, 1):
                c.rect(8 + sd * 6 - 1, cy, 2, 4, H("#d8484a"))  # the blanket's sides, peeping out
                c.rect(8 + sd * 6 - 1, cy + 1, 2, 1, H("#ffd23a"))
                c.rect(8 + sd * 6 - 1, cy + 3, 2, 1, H("#3a9ac8"))
                c.ellipse(8 + sd * 3, cy + ry - 0.5, 2, 1.2, S(body, 1.4))
                c.px(8 + sd * 3, cy + ry, H("#5a4030"))
            c.ellipse(4.5, t - 3, 1.4, 4, body)  # (one ear up...)
            c.line(4, t - 5, 4, t - 2, H("#f0a8b8"))
            c.ellipse(11.5, t - 1.5, 1.4, 2.5, body)  # (...the other flopped over)
            c.ellipse(13.5, t - 2.5, 2.4, 1.2, body)
            c.ellipse(15, t - 1, 1.1, 1.8, S(body, 0.85))
            for x, y in ((6.5, 0), (9.5, 0), (8, -1.5)):
                c.circle(x, t + y, 1.9, H("#fffaf0"))
            c.ellipse(8, cy + 1.8, 2.8, 2.6, H("#fffaf0"))
            c.px(7, cy + 1, H("#7a5a4a"))
            c.px(9, cy + 1, H("#7a5a4a"))
        elif top == "annabanana":  # a banana, half peeled: the peel's a hood with its flaps hanging down, and a pink bow
            peel, dark_peel, tip = H("#ffd83a"), H("#e0aa1e"), H("#6a4a22")
            for sd in (-1, 1):
                c.poly([(8 + sd * 3, t + 1), (8 + sd * 7, t + 3), (8 + sd * 8.5, cy + 4), (8 + sd * 5, cy)], peel)
                c.line(8 + sd * 6, t + 3, 8 + sd * 7, cy + 2, dark_peel)
            c.ellipse(8, t + 1, 6, 2.6, peel)
            c.poly([(5, t), (8, t - 5), (10, t - 5), (11, t)], peel)
            c.line(6, t, 8, t - 4, dark_peel)
            c.rect(8, t - 6, 2, 2, tip)
            c.px(10, t - 1, tip)
            c.px(4, t + 1, tip)
            c.poly([(11, t), (14, t - 2), (14, t + 2)], H("#ff6aa8"))
            c.poly([(11, t), (8, t - 2), (8, t + 2)], H("#ff6aa8"))
            c.px(11, t, H("#ffd0e4"))
        elif top == "prism":
            for k, col in enumerate(("#ff4a4a", "#ffa02a", "#ffe14d", "#4ad86a", "#4aa8ff", "#a86aff")):
                r = 6.5 - k * 0.8
                for a in range(0, 181, 12):
                    a2 = math.radians(a)
                    c.px(int(round(8 + r * math.cos(a2))), int(round(t + 1 - r * 0.7 * math.sin(a2))), H(col))
        ey = cy - 2
        if f == 2:
            for ex in (5, 10):
                c.line(ex, ey + 1, ex + 1, ey, H("#1a1a1a"))
                c.line(ex + 1, ey, ex + 2, ey + 1, H("#1a1a1a"))
            c.rect(7, ey + 3, 2, 1, H("#a02a2a"))
        else:
            c.rect(5, ey, 2, 2, H("#1a1a1a"))
            c.rect(10, ey, 2, 2, H("#1a1a1a"))
            if top == "lazyllama":  # (half shut)
                c.rect(4, ey, 3, 1, S(body, 0.7))
                c.rect(10, ey, 3, 1, S(body, 0.7))
            else:
                c.px(5, ey, H("#ffffff"))
                c.px(10, ey, H("#ffffff"))
        c.px(4, ey + 3, cheek)
        c.px(12, ey + 3, cheek)
        finish(c)
        if top == "lazyllama":  # (a z, drifting: no outline)
            zy = t - 9 - (1 if f == 1 else 0)
            for x, y in ((0, 0), (1, 0), (2, 0), (3, 0), (2, 1), (1, 2), (0, 3), (1, 3), (2, 3), (3, 3)):
                c.px(15 + x, zy + y, H("#4a86e8"))
        frames.append(c)
    return frames


def cage_frames():
    frames = []
    for f in range(2):
        c = cv(28, 30)
        metal = H("#8a8f99")
        if f == 0:
            c.ellipse(14, 4, 13, 4, metal)
            c.rect(1, 26, 26, 4, metal)
            for x in range(2, 27, 4):
                c.rect(x, 4, 2, 23, metal)
            c.rect(12, 0, 4, 2, metal)
            c.rect(11, 14, 6, 6, H("#e0b020"))
            c.rect(13, 16, 2, 2, H("#3a2a1a"))
        else:
            c.rect(1, 26, 26, 4, metal)
            for x, h in ((2, 8), (6, 5), (22, 7), (26, 4)):
                c.rect(x, 26 - h, 2, h, metal)
        frames.append(finish(c, H("#2a2d34")))
    return frames


def sign_frames():
    c = cv(22, 22)
    c.rect(10, 12, 3, 10, H("#6e4526"))
    c.rect(1, 2, 20, 12, H("#c49a6c"))
    c.rect(1, 2, 20, 1, H("#e0b88c"))
    for y in (5, 8, 11):
        c.rect(4, y, 14, 1, H("#6e4526"))
    return [finish(c)]


def quake_slab_frames():
    """64x32 each (2 tiles wide, 1 tall): top, middle, bottom of a cracked slab.
    The top shows the sync glyph: two pairs of arrows pounding down together."""
    frames = []
    stone, dark, light = H("#8d8a96"), H("#5b5866"), H("#b9b6c2")
    gold = H("#ffcf3a")
    for f in range(3):
        c = cv(64, 32)
        c.rect(0, 0, 64, 32, stone)
        c.rect(0, 0, 64, 2, light)
        c.rect(0, 30, 64, 2, dark)
        for x in (0, 31, 62):                 # blocky seams
            c.rect(x, 0, 2, 32, dark)
        cracks = [((10, 4), (18, 14), (14, 24)), ((40, 2), (36, 12), (46, 20), (42, 30)),
                  ((22, 18), (30, 26)), ((50, 6), (56, 14))]
        for line in cracks[f:] + cracks[:f]:
            for a, b in zip(line, line[1:]):
                c.line(a[0], a[1], b[0], b[1], dark)
        if f == 0:
            for gx in (18, 46):
                for dy in (6, 14):
                    c.poly([(gx - 6, dy), (gx + 6, dy), (gx, dy + 7)], gold)
                c.rect(gx - 2, 2, 4, 4, gold)
        frames.append(finish(c, H("#2a2733")))
    return frames


def vampire_frames():
    """A vampire, facing left: walk0, walk1 (cape swaying), bat0, bat1 (wings up / down)."""
    frames = []
    skin, cape, lining = H("#d8dce8"), H("#1e1a2e"), H("#a8202a")
    for f in range(4):
        c = cv(22, 26)
        if f < 2:
            sway = 1 if f == 1 else 0
            c.poly([(5 - sway, 25), (8, 8), (14, 8), (18 + sway, 25)], cape)
            c.poly([(8, 25), (10, 12), (12, 12), (14, 25)], lining)
            c.rect(9, 21, 2, 4, H("#2a2430"))
            c.rect(12, 21, 2, 4, H("#2a2430"))
            c.circle(11, 6, 4.5, skin)
            c.poly([(6, 2), (11, 4), (16, 2), (11, 7)], H("#1a1220"))   # widow's peak
            c.rect(8, 6, 2, 1, H("#ff3a3a"))
            c.rect(13, 6, 2, 1, H("#ff3a3a"))
            c.px(9, 9, H("#ffffff"))
            c.px(12, 9, H("#ffffff"))
            c.poly([(6, 8), (3, 4), (8, 8)], cape)                       # the high collar
            c.poly([(16, 8), (19, 4), (14, 8)], cape)
        else:
            up = f == 2
            c.ellipse(11, 14, 4, 4, cape)
            if up:
                c.poly([(8, 13), (0, 6), (3, 15)], cape)
                c.poly([(14, 13), (22, 6), (19, 15)], cape)
            else:
                c.poly([(8, 14), (0, 20), (4, 13)], cape)
                c.poly([(14, 14), (22, 20), (18, 13)], cape)
            c.poly([(8, 11), (9, 7), (10, 11)], cape)
            c.poly([(12, 11), (13, 7), (14, 11)], cape)
            c.px(10, 13, H("#ff3a3a"))
            c.px(12, 13, H("#ff3a3a"))
        frames.append(finish(c, H("#0a0812")))
    return frames


def werewolf_frames():
    """A werewolf, facing left: run0, run1, howl (head up), leap (stretched out)."""
    frames = []
    fur, dark, belly = H("#6a5a4a"), H("#4a3a2e"), H("#9a8a74")
    for f in range(4):
        c = cv(26, 24)
        if f == 3:  # leaping, stretched out
            c.ellipse(13, 12, 9, 4.5, fur)
            c.poly([(4, 10), (0, 9), (2, 13)], fur)            # snout
            c.circle(5, 10, 3.5, fur)
            c.poly([(21, 11), (26, 8), (24, 13)], dark)        # tail
            c.line(8, 15, 3, 19, dark)
            c.line(18, 15, 24, 19, dark)
            c.rect(4, 9, 1, 1, H("#ffe14d"))
        else:
            step = 1 if f == 1 else 0
            c.ellipse(13, 13, 7, 5.5, fur)
            c.ellipse(12, 15, 4, 3, belly)
            for x, d in ((9, step), (15, -step)):
                c.rect(x + d, 17, 2, 6, dark)
            c.poly([(19, 11), (25, 6 + step), (22, 13)], dark)  # tail
            hy = 3 if f == 2 else 6
            c.circle(7, hy + 2, 4, fur)
            c.poly([(4, hy + 2), (0, hy + (0 if f == 2 else 3)), (3, hy + 5)], fur)
            c.poly([(6, hy - 1), (7, hy - 5), (9, hy - 1)], dark)  # ears
            c.poly([(9, hy - 1), (10, hy - 4), (11, hy)], dark)
            c.rect(5, hy + 1, 1, 1, H("#ffe14d"))
            if f == 2:
                c.rect(1, hy, 2, 1, H("#3a1a1a"))
        frames.append(finish(c, H("#1e140c")))
    return frames


def ghoul_frames():
    """A ghoul: mound (buried), rise (clawing out), walk0, walk1 (arms out, shambling)."""
    frames = []
    skin, rag, soil = H("#7aa07a"), H("#4a4a3a"), H("#5a4632")
    for f in range(4):
        c = cv(20, 24)
        if f == 0:
            c.ellipse(10, 22, 8, 3, soil)
            c.px(7, 20, H("#3a2a1a"))
            c.px(13, 21, H("#3a2a1a"))
        elif f == 1:
            c.ellipse(10, 22, 9, 3, soil)
            c.circle(10, 15, 4, skin)
            c.line(5, 19, 3, 12, skin)
            c.line(15, 19, 17, 12, skin)
            c.rect(8, 14, 1, 1, H("#ff5a1a"))
            c.rect(11, 14, 1, 1, H("#ff5a1a"))
        else:
            step = 1 if f == 3 else 0
            c.rect(7, 10, 6, 8, rag)
            c.rect(7, 18, 2, 6 - step, rag)
            c.rect(11, 18, 2, 5 + step, rag)
            c.line(7, 11, 1, 12 + step, skin)       # arms reaching out (to the left)
            c.line(8, 13, 2, 15 - step, skin)
            c.circle(10, 6, 4, skin)
            c.rect(7, 5, 2, 2, H("#1a1a1a"))
            c.px(7, 5, H("#ff5a1a"))
            c.rect(9, 9, 3, 1, H("#3a1a1a"))
        frames.append(finish(c, H("#142014")))
    return frames


def bandit_frames():
    """A Wild West bandit, facing left: idle, aim (pistol out), shoot (muzzle flash), squash."""
    frames = []
    skin, poncho, hat, jeans = H("#e8b48a"), H("#c8642a"), H("#5a3a22"), H("#3a4a7a")
    for f in range(4):
        c = cv(26, 28)
        if f == 3:
            c.ellipse(14, 25, 10, 3, poncho)
            c.rect(9, 24, 10, 1, H("#f2d08a"))
            c.ellipse(14, 22, 8, 1.6, hat)
            c.rect(11, 20, 6, 2, hat)
            frames.append(finish(c))
            continue
        c.rect(10, 23, 3, 5, H("#3a2414"))
        c.rect(15, 23, 3, 5, H("#3a2414"))
        c.rect(10, 18, 8, 6, jeans)
        c.poly([(6, 20), (14, 10), (22, 20)], poncho)
        c.rect(8, 16, 12, 1, H("#f2d08a"))
        c.rect(9, 18, 10, 1, H("#3a7a5a"))
        c.circle(14, 8, 4, skin)
        c.rect(10, 9, 8, 3, H("#d8323c"))                  # bandana over the mouth
        c.px(11, 7, H("#1a1a1a"))
        c.px(14, 7, H("#1a1a1a"))
        c.rect(10, 6, 2, 1, H("#3a2414"))                  # a mean brow
        c.rect(6, 4, 17, 2, hat)
        c.rect(10, 0, 8, 5, hat)
        c.rect(10, 3, 8, 1, H("#2a1a0e"))
        if f >= 1:
            c.rect(4, 12, 7, 2, poncho)
            c.rect(2, 11, 4, 2, H("#3a3a42"))
            c.rect(4, 13, 1, 2, H("#3a3a42"))
            if f == 2:
                c.circle(1, 12, 1.6, H("#ffe14d"))
        else:
            c.rect(7, 14, 2, 5, skin)
        frames.append(finish(c))
    return frames


def tumbleweed_frames():
    """A rolling tumbleweed: two turns of the roll."""
    frames = []
    col, dk = H("#c09a5a"), H("#8a6a3a")
    for f in range(2):
        c = cv(20, 20)
        for r in (8.5, 5.8, 3.0):
            c.ellipse(10, 10, r, r, col)
            c.ellipse(10, 10, r - 1.3, r - 1.3, CLEAR)
        a0 = f * math.pi / 4
        for k in range(4):
            ang = a0 + k * math.pi / 4
            dx, dy = int(round(8 * math.cos(ang))), int(round(8 * math.sin(ang)))
            c.line(10 - dx, 10 - dy, 10 + dx, 10 + dy, dk)
        frames.append(finish(c, H("#4a3418")))
    return frames


def pirate_frames():
    """A peg-legged pirate, facing left: walk0, walk1, lunge (cutlass out), squash."""
    frames = []
    skin, pants, red, blue = H("#e8b48a"), H("#3a3a5a"), H("#d8323c"), H("#2a4aa8")
    steel = H("#e8ecf4")
    for f in range(4):
        c = cv(26, 28)
        if f == 3:
            c.ellipse(13, 25, 10, 3, H("#f0ead8"))
            c.rect(8, 24, 10, 1, blue)
            c.ellipse(13, 22, 6, 1.6, red)
            frames.append(finish(c))
            continue
        step = 1 if f == 1 else 0
        lunge = f == 2
        c.rect(9 - step, 22, 3, 6, pants)
        c.rect(9 - step, 26, 4, 2, H("#1a1a22"))
        c.rect(15 + step, 22, 2, 6, H("#8a5a32"))           # the peg leg
        c.rect(8, 13, 10, 10, H("#f0ead8"))
        for y in (14, 17, 20):
            c.rect(8, y, 10, 1, blue)
        c.rect(8, 21, 10, 1, H("#3a2414"))
        c.circle(13, 8, 4.5, skin)
        c.poly([(9, 10), (13, 15), (17, 10)], H("#3a2414"))   # beard
        c.rect(10, 6, 2, 2, H("#1a1a1a"))                    # eyepatch
        c.line(9, 5, 17, 7, H("#1a1a1a"))
        c.px(14, 7, H("#1a1a1a"))
        c.rect(8, 2, 10, 3, red)
        c.poly([(18, 3), (22, 5), (18, 6)], red)
        if lunge:
            c.rect(3, 14, 6, 2, skin)
            c.rect(2, 13, 1, 4, H("#f2b632"))
            c.rect(0, 14, 2, 1, steel)
        else:
            c.rect(6, 14, 2, 5, skin)
            c.line(6, 19, 1, 13, steel)
            c.rect(5, 18, 3, 1, H("#f2b632"))
        frames.append(finish(c))
    return frames


def shark_frames():
    """A shark: fin0, fin1 (cruising at the surface), leap (the whole shark, facing left)."""
    frames = []
    grey, belly = H("#7a8a9a"), H("#e8ecf0")
    for f in range(3):
        c = cv(34, 24)
        if f < 2:
            x = 14 + f
            c.poly([(x - 5, 23), (x + 1, 11), (x + 6, 23)], grey)
            c.rect(x - 9 + f * 2, 22, 22, 2, H("#c8f4ff"))
        else:
            c.ellipse(16, 13, 13, 6, grey)
            c.ellipse(15, 16, 10, 2.6, belly)
            c.poly([(14, 8), (19, 1), (22, 8)], grey)
            c.poly([(27, 13), (33, 5), (31, 13), (33, 21)], grey)
            c.poly([(17, 17), (21, 22), (22, 17)], grey)
            c.line(4, 15, 11, 16, H("#3a1a1a"))
            for x in (5, 7, 9):
                c.px(x, 15, H("#ffffff"))
            c.px(8, 11, H("#1a1a1a"))
        frames.append(finish(c, H("#1a2430")))
    return frames


def mummy_frames():
    """A mummy, facing left: walk0, walk1, down (unravelled heap), squash."""
    frames = []
    wrap, dk = H("#e8dcc0"), H("#b8a888")
    for f in range(4):
        c = cv(24, 28)
        if f == 3:
            c.ellipse(12, 25, 10, 3, wrap)
            c.line(3, 25, 21, 24, dk)
        elif f == 2:
            c.ellipse(12, 24, 10, 4, wrap)
            for y in (22, 24, 26):
                c.line(3, y, 21, y + 1, dk)
            c.circle(8, 20, 3.6, wrap)
            c.rect(6, 19, 2, 1, H("#8a7a3a"))
            c.line(15, 21, 22, 17, wrap)
        else:
            step = 1 if f == 1 else 0
            c.rect(8, 20, 3, 8 - step, wrap)
            c.rect(13, 20, 3, 7 + step, wrap)
            c.rect(7, 9, 10, 12, wrap)
            c.circle(12, 6, 4.5, wrap)
            for y in range(3, 26, 3):
                c.line(6, y, 17, y + 1, dk)
            c.rect(0, 11 + step, 8, 3, wrap)
            c.rect(1, 15 - step, 7, 3, wrap)
            c.line(0, 12 + step, 7, 13 + step, dk)
            c.rect(9, 5, 2, 1, H("#ffe14d"))
            c.rect(13, 5, 2, 1, H("#ffe14d"))
            c.line(17, 12, 22, 19 - step, wrap)              # a loose bandage
        frames.append(finish(c, H("#3a2e1a")))
    return frames


def cobra_frames():
    """A desert cobra, facing left: coiled (idle), risen (hood out), spit (mouth open)."""
    frames = []
    g, belly, mark = H("#c8a83a"), H("#f0e0a0"), H("#5a3a1a")
    for f in range(3):
        c = cv(22, 24)
        c.ellipse(13, 20, 9, 3.5, g)
        c.ellipse(13, 18.5, 6, 2.4, S(g, 1.15))
        for x in (8, 12, 16):
            c.px(x, 21, mark)
        if f == 0:
            c.rect(6, 12, 4, 8, g)
            c.ellipse(7, 11, 3.6, 2.6, g)
            c.px(6, 10, H("#ff3a3a"))
            c.line(3, 12, 1, 13, H("#ff3a3a"))
        else:
            c.rect(8, 7, 4, 12, g)
            c.ellipse(10, 9, 5.5, 6.5, g)
            c.ellipse(10, 10, 2.6, 3.6, belly)
            c.px(10, 8, mark)
            c.px(10, 11, mark)
            c.ellipse(7, 5, 3.8, 2.6, g)
            c.px(5, 4, H("#ff3a3a"))
            if f == 2:
                c.poly([(4, 5), (0, 3), (0, 8)], H("#3a1a1a"))
                c.circle(1, 5, 1.2, H("#7aff3a"))
            else:
                c.line(3, 6, 1, 7, H("#ff3a3a"))
        frames.append(finish(c, H("#2e1e08")))
    return frames


def blinker_frames():
    """A one-eyed alien that teleports: walk0, walk1, blink (fading out), squash."""
    frames = []
    body = H("#a85ad8")
    for f in range(4):
        c = cv(20, 22)
        if f == 3:
            c.ellipse(10, 19, 9, 3, body)
            c.ellipse(9, 18, 3, 1.4, H("#ffffff"))
            frames.append(finish(c))
            continue
        fade = f == 2
        col = H("#e0c0ff", 150) if fade else body
        step = 1 if f == 1 else 0
        c.rect(6, 17, 2, 5 - step, S(body, 0.7) if not fade else col)
        c.rect(12, 17, 2, 4 + step, S(body, 0.7) if not fade else col)
        c.ellipse(10, 12, 7, 7, col)
        c.line(6, 6, 4, 1, col)
        c.line(14, 6, 16, 1, col)
        c.px(4, 1, H("#8affc8"))
        c.px(16, 1, H("#8affc8"))
        if fade:
            c.rect(5, 11, 8, 1, H("#ffffff"))
            for x, y in ((2, 4), (17, 8), (3, 16), (16, 18)):
                c.px(x, y, H("#ffffff"))
        else:
            c.ellipse(9, 10, 4, 3.5, H("#ffffff"))
            c.circle(8, 10, 1.8, H("#1a1a1a"))
            c.px(7, 9, H("#ffffff"))
            c.rect(8, 15, 4, 1, S(body, 0.5))
        frames.append(finish(c, H("#1a0a28")))
    return frames


def tripod_frames():
    """A tall alien walker: walk0, walk1 (on three long legs), fallen (tripped over)."""
    frames = []
    metal, dark, glow = H("#8a9aba"), H("#4a5a7a"), H("#5affc8")
    for f in range(3):
        c = cv(32, 56)
        if f == 2:
            c.line(1, 54, 30, 52, metal)
            c.line(4, 50, 28, 55, metal)
            c.ellipse(16, 46, 13, 6, metal)
            c.ellipse(16, 42, 7, 5, H("#8affc8"))
            c.circle(16, 43, 3, H("#7ad84a"))
            c.line(14, 42, 16, 44, H("#1a1a1a"))
            c.line(16, 42, 14, 44, H("#1a1a1a"))
            for x, y in ((8, 34), (24, 33)):
                c.poly([(x, y - 2), (x + 1, y), (x + 3, y), (x + 1, y + 1), (x, y + 3), (x - 1, y + 1), (x - 3, y), (x - 1, y)], H("#ffe14d"))
            frames.append(finish(c, H("#141a2a")))
            continue
        feet = ((3, 55), (16, 55), (29, 55)) if f == 0 else ((6, 55), (16, 52), (26, 55))
        for fx, fy in feet:
            for d in (0, 1):
                c.line(16 + d, 18, fx + d, fy - 12, metal)
                c.line(fx + d, fy - 12, fx + d, fy, metal)
            c.rect(fx - 1, fy - 1, 4, 2, dark)
        c.ellipse(16, 13, 14, 7, metal)
        c.rect(6, 16, 20, 2, dark)
        c.ellipse(16, 8, 7, 6, H("#8affc8"))
        c.circle(16, 9, 3, H("#7ad84a"))
        c.px(15, 8, H("#1a1a1a"))
        c.px(17, 8, H("#1a1a1a"))
        c.px(5, 14, glow)
        c.px(27, 14, glow)
        c.px(16, 18, H("#ff3a3a"))
        frames.append(finish(c, H("#141a2a")))
    return frames


def sun_disc_frames():
    """The thrown Sun Disc: 2 frames of a spinning golden disc."""
    frames = []
    for f in range(2):
        c = cv(16, 16)
        for k in range(8):
            a = k * math.pi / 4 + f * math.pi / 8
            c.line(8, 8, 8 + 7 * math.cos(a), 8 + 7 * math.sin(a), H("#ffe14d"))
        c.circle(8, 8, 4.5, H("#ffb020"))
        c.circle(8, 8, 2, H("#fff4c0"))
        frames.append(finish(c, H("#5a3a0a")))
    return frames


def dodgeball_frames():
    """A red rubber dodgeball: 2 frames (the stripe turns)."""
    frames = []
    for f in range(2):
        c = cv(16, 16)
        c.circle(8, 8, 7, H("#e0383c"))
        c.circle(6, 6, 2.5, H("#ff8a8a"))
        if f == 0:
            c.line(1, 8, 15, 8, H("#a81e24"))
        else:
            c.line(8, 1, 8, 15, H("#a81e24"))
        frames.append(finish(c, H("#4a0a0e")))
    return frames


def arrow_frames():
    """A Bow's arrow (drawn flying right; the game turns it along its arc)."""
    c = cv(22, 7)
    c.line(1, 3, 17, 3, H("#b88a4e"))
    c.poly([(16, 0), (21, 3), (16, 6)], H("#c9ced3"))
    c.line(0, 1, 3, 3, H("#e0383c"))
    c.line(0, 5, 3, 3, H("#e0383c"))
    c.line(2, 1, 5, 3, H("#f4f4f4"))
    c.line(2, 5, 5, 3, H("#f4f4f4"))
    return [finish(c, H("#2a1a0a"))]


def target_frames():
    """An archery target on a post: idle, then hit (the bullseye flashes)."""
    frames = []
    for f in range(2):
        c = cv(28, 34)
        c.rect(12, 22, 4, 12, H("#7a5230"))
        rings = ("#f4f4f4", "#e0383c", "#f4f4f4", "#e0383c", "#ffd84a" if f else "#f2c632")
        for i, col in enumerate(rings):
            c.circle(14, 12, 11 - i * 2.2, H(col))
        if f:
            c.circle(14, 12, 2.2, H("#ffffff"))
        frames.append(finish(c, H("#3a1a10")))
    return frames


def hammer_frames():
    """A thrown Hammer (the game spins it): a wooden handle and a steel head."""
    c = cv(16, 16)
    c.rect(7, 5, 2, 11, H("#c8945a"))
    c.rect(8, 5, 1, 11, H("#e0b07a"))
    c.rect(2, 1, 12, 5, H("#8a90a0"))
    c.rect(2, 1, 12, 1, H("#c8ccd8"))
    return [finish(c, H("#2a2a32"))]


def laser_frames():
    """A Blaster bolt: 2 frames of a green energy streak."""
    frames = []
    for f in range(2):
        c = cv(20, 8)
        c.ellipse(10, 4, 9, 2.6, H("#4ad86a"))
        c.ellipse(11, 4, 7, 1.3, H("#d8ffc8"))
        c.px(2 + f, 2, H("#9aff5a"))
        c.px(3 - f, 6, H("#9aff5a"))
        frames.append(finish(c, H("#0a3a14")))
    return frames


def drake_frames():
    """A dragon whelp, facing left: fly0, fly1 (wings up / down), spit (mouth open, flame)."""
    frames = []
    hide, dark, belly = H("#e0502a"), H("#a83218"), H("#ffd27a")
    wing = H("#7a2a5a")
    for f in range(3):
        c = cv(28, 22)
        up = f != 1
        if up:
            c.poly([(14, 10), (20, 0), (26, 2), (22, 10)], wing)
        else:
            c.poly([(14, 11), (22, 20), (27, 16), (22, 10)], wing)
        c.poly([(18, 13), (25, 15), (27, 19), (23, 16), (17, 16)], dark)      # tail
        c.ellipse(15, 13, 7, 5, hide)
        c.ellipse(14, 15, 5, 2.5, belly)
        c.ellipse(7, 9, 5, 4, hide)                                         # head
        c.poly([(3, 9), (0, 10), (0, 12), (5, 12)], hide)                   # snout
        c.poly([(8, 5), (10, 1), (11, 6)], H("#f4ead2"))                   # horn
        c.rect(5, 7, 2, 2, H("#ffffff"))
        c.px(5, 8, H("#1a1a1a"))
        if f == 2:
            c.poly([(0, 12), (5, 12), (4, 15), (0, 14)], H("#5a1010"))
            c.circle(1, 13, 2, H("#ffb020"))
        c.rect(12, 18, 2, 3, dark)
        c.rect(17, 18, 2, 3, dark)
        frames.append(finish(c, H("#2a0a0a")))
    return frames


def ember_frames():
    """A living lava bubble: 2 frames of flickering flame around a hot core, with eyes."""
    frames = []
    for f in range(2):
        c = cv(16, 18)
        flick = 1 if f else 0
        c.poly([(2, 10), (4, 2 + flick), (7, 6), (8, 0), (10, 5), (12, 1 + flick), (14, 10)], H("#ff6a1a"))
        c.circle(8, 11, 6.5, H("#ff8a1a"))
        c.circle(8, 12, 4.5, H("#ffd23a"))
        c.circle(8, 13, 2.5, H("#fff4c0"))
        c.rect(5, 10, 2, 3, H("#3a0a0a"))
        c.rect(9, 10, 2, 3, H("#3a0a0a"))
        frames.append(finish(c, H("#5a1a0a")))
    return frames


def shellback_frames():
    """An armoured beetle, facing left: walk0, walk1. The plated shell has a pound mark on top."""
    frames = []
    shell, shell_d, shell_l = H("#4a5a8a"), H("#2e3a5e"), H("#8a9ad0")
    for f in range(2):
        c = cv(28, 18)
        step = 1 if f else 0
        for k, lx in enumerate((7, 13, 19)):                                 # legs
            off = step if k % 2 == 0 else -step
            c.line(lx, 13, lx - 2 + off, 17, H("#1a1a2a"))
        c.ellipse(15, 10, 12, 7, shell)
        c.rect(3, 10, 24, 4, shell)
        for x in (9, 15, 21):                                               # plates
            c.line(x, 4, x, 13, shell_d)
        c.rect(6, 4, 18, 1, shell_l)
        c.poly([(13, 3), (17, 3), (15, 6)], H("#ffcf3a"))                   # the pound mark
        c.ellipse(4, 11, 4, 3, H("#3a3a4a"))                                # head
        c.poly([(1, 9), (0, 6), (3, 9)], H("#c9ced3"))                      # horn
        c.rect(2, 10, 2, 2, H("#ffe14d"))
        frames.append(finish(c, H("#10141e")))
    return frames


def geyser_frames():
    """A rocky steam vent: idle, rumble (glowing, cracked), blast (wide open)."""
    frames = []
    rock, rock_d = H("#6a5a52"), H("#43362f")
    for f in range(3):
        c = cv(32, 12)
        c.poly([(0, 12), (4, 4), (10, 2), (22, 2), (28, 4), (32, 12)], rock)
        c.poly([(3, 12), (6, 7), (26, 7), (29, 12)], rock_d)
        hole = H("#ff8a2a") if f == 1 else (H("#ffe0a0") if f == 2 else H("#2a1a14"))
        c.ellipse(16, 4, 8 if f == 2 else 6, 2, hole)
        if f >= 1:
            for x in (8, 23):
                c.line(x, 5, x - 2, 10, H("#ff8a2a"))
        frames.append(finish(c, H("#1e1410")))
    return frames


# ============================================================================
# Props / pickups / effects
# ============================================================================

# coin looks beside the gold (CoinKinds in the game): body colour and outline ink. Each is still a coin
# (silver / bronze worth 1 like gold), red worth 5, blue the switch coins, green the ten hidden ones per place.
COIN_LOOKS = {"coin_silver": ("#c8d2e0", "#4a5468"), "coin_bronze": ("#c8804a", "#5a2e12"),
              "coin_red": ("#e2453c", "#5a1010"), "coin_blue": ("#3a8ae0", "#122a5a"),
              "coin_green": ("#3fae49", "#123f18")}


def coin_frames(size=12, big=False, body="#f2b632", ink="#7a4a10"):
    frames = []
    widths = [1.0, 0.6, 0.15, 0.6]
    for f in range(4):
        c = cv(size, size)
        r = size / 2 - 1
        gold = H(body)
        c.ellipse(size / 2, size / 2, max(r * widths[f], 0.8), r, gold)
        if widths[f] > 0.3:
            c.ellipse(size / 2, size / 2, max(r * widths[f] * 0.6, 0.5), r * 0.6, S(gold, 1.25))
            if big:
                c.rect(size // 2 - 1, size // 2 - 3, 2, 6, S(gold, 0.7))
                c.rect(size // 2 - 3, size // 2 - 1, 6, 2, S(gold, 0.7))
        frames.append(finish(c, H(ink)))
    return frames


def coin_ghost_frames(size=12):
    """A blue coin's empty outline (not yet switched on): a pale dashed ring, mostly see-through. 2 frames (a slow blink)."""
    frames = []
    for f in range(2):
        c = cv(size, size)
        r = size / 2 - 1
        ring = H("#9ad0ff", 200 if f == 0 else 140)
        for i in range(12):
            if i % 2:
                continue
            for k in range(3):
                a = (i + k / 3.0) * math.tau / 12
                c.px(size / 2 + math.cos(a) * r - 0.5, size / 2 + math.sin(a) * r - 0.5, ring)
        c.ellipse(size / 2, size / 2, r * 0.45, r * 0.45, H("#9ad0ff", 50))
        frames.append(c)
    return frames


def coin_sheets():
    """The coin looks beside the gold, the blue coins' outline and the green crown (tools/make_coin_sheets.py
    draws just these)."""
    for name, (body, ink) in COIN_LOOKS.items():
        sheet(name, coin_frames(12, body=body, ink=ink), {"spin": [0, 4, 8, True]})
    sheet("coin_ghost", coin_ghost_frames(12), {"blink": [0, 2, 2, True]})
    sheet("medal_4", crown_frames(3), {"spin": [0, 4, 6, True]})


def spring_frames():
    frames = []
    for f in range(2):
        c = cv(18, 18)
        top = 4 if f == 0 else 10
        c.rect(1, 15, 16, 3, H("#3a3a48"))
        for y in range(top + 3, 15, 2):
            c.rect(4, y, 10, 1, H("#c9ced3"))
        c.rect(1, top, 16, 3, H("#e2453c"))
        c.rect(1, top, 16, 1, H("#ff8a80"))
        frames.append(finish(c))
    return frames


# --- newer enemies (all face left; the game flips them) -----------------------

def charger_frames():
    """Boar: walk x2, windup (head down, pawing), charge x2 (dust behind), dazed (stars)."""
    frames = []
    hide = H("#8a5a3a")
    dark = S(hide, 0.65)
    for f in range(6):
        c = cv(28, 22)
        lean = {2: 2, 3: 1, 4: 1}.get(f, 0)
        leg = 1 if f in (1, 4) else 0
        for i, lx in enumerate((8, 12, 17, 21)):
            off = leg if i % 2 == 0 else -leg
            c.rect(lx + off, 16, 2, 5, dark)
        c.ellipse(16, 12, 10, 6.5, hide)
        c.ellipse(16, 9, 7, 2, S(hide, 1.22))
        for x in range(10, 24, 3):
            c.line(x, 6, x + 1, 3, dark)
        hx, hy = 7, 12 + lean
        c.ellipse(hx + 1, hy, 5, 4.5, hide)
        c.rect(hx - 5, hy, 4, 3, S(hide, 1.18))
        c.px(hx - 5, hy + 1, H("#3a2010"))
        c.px(hx - 3, hy + 1, H("#3a2010"))
        c.line(hx - 2, hy + 3, hx - 3, hy, H("#f4ecd8"))
        c.poly([(hx + 2, hy - 4), (hx + 5, hy - 8), (hx + 5, hy - 3)], dark)
        if f == 5:
            c.line(hx - 1, hy - 3, hx + 1, hy - 1, H("#1a1a1a"))
            c.line(hx + 1, hy - 3, hx - 1, hy - 1, H("#1a1a1a"))
            for sx, sy in ((3, 2), (9, 0), (14, 3)):
                c.rect(sx, sy, 2, 2, H("#ffe14d"))
        else:
            c.rect(hx - 1, hy - 3, 2, 2, H("#ffffff"))
            c.px(hx - 1, hy - 2, H("#c0201a") if f >= 2 else H("#1a1a1a"))
            c.line(hx - 2, hy - 4, hx + 2, hy - 3, H("#1a1a1a"))
        c.line(26, 10, 27, 8, dark)
        if f in (3, 4):
            for k, (dx, dy) in enumerate(((26, 18), (24, 20), (27, 15))):
                c.circle(dx - (f - 3), dy, 1.6 - k * 0.3, H("#d8c8a8"))
        frames.append(finish(c))
    return frames


def bomber_frames():
    """Walking bomb: walk x2, lit x2 (flashing, fuse sparking)."""
    frames = []
    for f in range(4):
        c = cv(20, 22)
        lit = f >= 2
        body = H("#e84a3a") if f == 3 else H("#2e2e3e")
        step = 1 if f in (1, 3) else 0
        c.rect(4 - step, 18, 5, 3, H("#f2b632"))
        c.rect(11 + step, 18, 5, 3, H("#f2b632"))
        c.circle(10, 12, 7.5, body)
        c.circle(7, 9, 2.2, S(body, 1.7))
        c.rect(8, 3, 4, 3, H("#9aa1ad"))
        c.line(11, 3, 13, 0, H("#c8a878"))
        if lit:
            c.circle(14, 1, 1.6, H("#ffe14d") if f == 2 else H("#ff7a1f"))
        eyes(c, 5, 10, gap=4)
        c.rect(17, 11, 3, 1, H("#c9ced3"))
        c.rect(19, 9, 1, 5, H("#c9ced3"))
        frames.append(finish(c))
    return frames


def diver_frames():
    """Swooping hawk: perched (wings folded), flap x2, dive (tucked, beak first)."""
    frames = []
    body = H("#6a4a8a")
    belly = H("#d4b4f0")
    beak = H("#ffb02e")
    for f in range(4):
        c = cv(26, 20)
        if f == 0:
            c.ellipse(13, 12, 5, 7, body)
            c.ellipse(12, 14, 3, 4, belly)
            c.ellipse(16, 12, 2.5, 5.5, S(body, 0.75))
            c.circle(11, 6, 3.5, body)
            c.poly([(8, 6), (5, 7), (8, 8)], beak)
            c.rect(10, 5, 2, 2, H("#ffffff"))
            c.px(10, 6, H("#1a1a1a"))
            c.rect(11, 18, 1, 2, beak)
            c.rect(14, 18, 1, 2, beak)
        elif f in (1, 2):
            up = f == 1
            if up:
                c.poly([(12, 10), (2, 2), (8, 11)], S(body, 0.85))
                c.poly([(15, 10), (25, 2), (19, 11)], S(body, 0.85))
            else:
                c.poly([(12, 11), (2, 18), (8, 10)], S(body, 0.85))
                c.poly([(15, 11), (25, 18), (19, 10)], S(body, 0.85))
            c.ellipse(14, 11, 7, 4, body)
            c.ellipse(14, 12, 4, 2, belly)
            c.circle(7, 9, 3.2, body)
            c.poly([(4, 9), (1, 10), (4, 11)], beak)
            c.rect(6, 8, 2, 2, H("#ffffff"))
            c.px(6, 9, H("#1a1a1a"))
            c.poly([(21, 10), (25, 8), (25, 13)], S(body, 0.8))
        else:
            c.poly([(5, 16), (15, 5), (22, 7), (11, 17)], body)
            c.poly([(8, 14), (15, 7), (18, 8), (10, 15)], belly)
            c.circle(6, 15, 3, body)
            c.poly([(4, 17), (2, 20), (6, 18)], beak)
            c.rect(5, 13, 2, 2, H("#ffffff"))
            c.px(5, 14, H("#c0201a"))
        frames.append(finish(c))
    return frames


def splitter_frames():
    """Big jelly slime with a core: walk x2, hop (tall), squash."""
    frames = []
    body = H("#4aa0e8")
    for f in range(4):
        c = cv(30, 26)
        if f == 3:
            c.ellipse(15, 22, 14, 4, body)
            c.ellipse(11, 21, 4, 1.2, S(body, 1.4))
            frames.append(finish(c))
            continue
        if f == 2:
            c.ellipse(15, 13, 10, 12, body)
        else:
            sq = 1.2 if f == 1 else 0.0
            c.ellipse(15, 15 + sq, 13 + sq, 10 - sq, body)
        c.ellipse(10, 9, 4, 2.5, S(body, 1.45))
        c.px(9, 8, H("#ffffff"))
        c.circle(19, 16, 3.2, S(body, 0.72))
        c.circle(18, 15, 1.2, S(body, 1.1))
        eyes(c, 8, 12, gap=6, h=3)
        c.rect(10, 19, 5, 1, S(body, 0.45))
        frames.append(finish(c))
    return frames


def mole_frames():
    """Mole: mound (just dirt), up x2 (claws), diving (half sunk)."""
    frames = []
    fur = H("#6a5848")
    dirt = H("#8a6a44")
    for f in range(4):
        c = cv(22, 20)
        if f == 0:
            c.ellipse(11, 17, 9, 4, dirt)
            c.ellipse(9, 15, 3, 1.5, S(dirt, 1.3))
            for px_, py_ in ((4, 17), (16, 16), (12, 18)):
                c.px(px_, py_, S(dirt, 0.6))
        else:
            sink = 6 if f == 3 else 0
            c.ellipse(11, 10 + sink, 7, 8, fur)
            c.ellipse(11, 13 + sink, 4, 4, S(fur, 1.35))
            c.circle(6, 9 + sink, 2, H("#ff8aa8"))
            c.rect(8, 6 + sink, 2, 1, H("#1a1a1a"))
            c.rect(12, 6 + sink, 2, 1, H("#1a1a1a"))
            claw_y = 9 if f == 2 else 12
            c.rect(3, claw_y + sink, 3, 2, H("#f4ecd8"))
            c.rect(16, claw_y + sink, 3, 2, H("#f4ecd8"))
            c.ellipse(11, 18, 10, 3, dirt)
            c.ellipse(8, 17, 3, 1, S(dirt, 1.3))
        frames.append(finish(c))
    return frames


def jelly_frames():
    """Jellyfish: float x2 (tentacles sway), squish (bounced on)."""
    frames = []
    bell = H("#ff8ad8")
    rim = H("#c84aa8")
    for f in range(3):
        c = cv(24, 30)
        sq = f == 2
        cy, ry = (11, 6) if sq else (9, 8)
        c.ellipse(12, cy, 12 if sq else 11, ry, bell)
        c.rect(1, cy + 1, 22, 2, rim)
        c.rect(0, cy + 3, 24, 2, CLEAR)
        c.ellipse(8, cy - 3, 3, 2, S(bell, 1.35))
        eyes(c, 8, cy - 1, gap=6, h=2)
        for k, x in enumerate((4, 9, 14, 19)):
            wave = 1 if (k + f) % 2 else -1
            top = cy + 3
            c.line(x, top, x + wave, top + 6, rim)
            c.line(x + wave, top + 6, x, top + 13, rim)
        frames.append(finish(c))
    return frames


def spider_frames():
    """Spider: waiting (legs tucked), dropping (legs out), climbing x2."""
    frames = []
    body = H("#2e2a3e")
    for f in range(4):
        c = cv(26, 22)
        spread = {0: 1, 1: 4, 2: 2, 3: 3}[f]
        for side in (-1, 1):
            for k in range(4):
                y0 = 8 + k * 2
                bend = (k + f) % 2
                kx = 13 + side * 5
                ex = 13 + side * (8 + spread)
                c.line(kx, y0, (kx + ex) // 2, y0 - 3 + bend, body)
                c.line((kx + ex) // 2, y0 - 3 + bend, ex, y0 + 3 + k, body)
        c.ellipse(13, 9, 6, 6, body)
        c.circle(13, 15, 4, S(body, 1.3))
        c.poly([(12, 7), (14, 7), (13, 9), (12, 11), (14, 11)], H("#e84a3a"))
        for ex, ey in ((11, 15), (15, 15), (12, 17), (14, 17)):
            c.px(ex, ey, H("#ff4a4a"))
        frames.append(finish(c))
    return frames


def dropper_frames():
    """A goggled rider on a smiling cloud: fly x2, throw (arm up with a spiky)."""
    frames = []
    skin = H("#7fc84a")
    for f in range(3):
        c = cv(34, 30)
        bob = 1 if f == 1 else 0
        c.circle(17, 9 + bob, 6, skin)
        c.rect(12, 7 + bob, 10, 3, H("#3a3a48"))
        c.circle(15, 8 + bob, 1.5, H("#9fe3f5"))
        c.circle(19, 8 + bob, 1.5, H("#9fe3f5"))
        c.rect(14, 12 + bob, 6, 1, H("#3a5a24"))
        if f == 2:
            c.line(22, 10, 26, 3, skin)
            c.circle(27, 3, 3, H("#e84a3a"))
            for a in range(6):
                ang = a * math.tau / 6
                c.px(27 + round(math.cos(ang) * 4), 3 + round(math.sin(ang) * 4), H("#f4ecd8"))
        white = H("#f4f9ff")
        for cx_, cy_, r in ((9, 22, 7), (17, 20, 8.5), (25, 22, 7)):
            c.circle(cx_, cy_ + bob, r, white)
        c.rect(4, 22 + bob, 26, 5, white)
        c.rect(5, 26 + bob, 24, 1, S(white, 0.8))
        c.rect(12, 21 + bob, 2, 2, H("#1a1a1a"))
        c.rect(20, 21 + bob, 2, 2, H("#1a1a1a"))
        c.line(14, 25 + bob, 19, 25 + bob, H("#c0607a"))
        frames.append(finish(c))
    return frames


def puffer_frames():
    """Pufferfish on legs: walk x2, puffed (a big spiky ball)."""
    frames = []
    skin = H("#f2c94a")
    belly = H("#fff3c4")
    for f in range(3):
        c = cv(30, 30)
        if f < 2:
            c.rect(10 + f, 26, 3, 3, H("#c8902a"))
            c.rect(17 - f, 26, 3, 3, H("#c8902a"))
            c.ellipse(14, 21, 9, 6, skin)
            c.ellipse(13, 23, 6, 3, belly)
            c.poly([(22, 21), (28, 16), (28, 26)], S(skin, 0.85))
            c.poly([(14, 15), (18, 12), (18, 17)], S(skin, 0.85))
            c.rect(7, 18, 3, 3, H("#ffffff"))
            c.px(7, 19, H("#1a1a1a"))
            c.rect(5, 22, 2, 1, H("#c0607a"))
        else:
            for k in range(16):
                a = k * math.tau / 16
                c.line(15 + math.cos(a) * 10, 15 + math.sin(a) * 10, 15 + math.cos(a) * 14, 15 + math.sin(a) * 14, H("#efe6c8"))
            c.circle(15, 15, 11, skin)
            c.circle(14, 18, 7, belly)
            c.rect(8, 10, 3, 3, H("#ffffff"))
            c.rect(14, 10, 3, 3, H("#ffffff"))
            c.px(8, 11, H("#1a1a1a"))
            c.px(14, 11, H("#1a1a1a"))
            c.line(7, 9, 10, 10, H("#1a1a1a"))
            c.line(17, 9, 14, 10, H("#1a1a1a"))
            c.circle(11, 17, 1.5, H("#c0607a"))
        frames.append(finish(c))
    return frames


def mimic_frames():
    """Fake ? block: sleep (the disguise, one sly eye open), awake (teeth), jump (wide open, legs)."""
    frames = []
    g = H("#f2b632")
    ink = H("#3a2410")
    for f in range(3):
        c = cv(32, 32)
        if f == 0:
            c.rect(0, 0, 32, 32, g)
            c.rect(1, 1, 30, 1, S(g, 1.35))
            c.rect(1, 29, 30, 2, S(g, 0.7))
            for x, y in ((3, 3), (27, 3), (3, 26), (27, 26)):
                c.rect(x, y, 2, 2, S(g, 0.6))
            c.line(12, 9, 15, 7, H("#ffffff"))
            c.line(15, 7, 19, 8, H("#ffffff"))
            c.line(19, 8, 19, 12, H("#ffffff"))
            c.line(19, 12, 16, 15, H("#ffffff"))
            c.line(16, 15, 16, 18, H("#ffffff"))
            c.rect(15, 21, 2, 2, H("#ffffff"))
            c.rect(22, 18, 3, 2, H("#ffffff"))
            c.px(23, 19, H("#c0201a"))
        else:
            gap = 5 if f == 1 else 9
            lid_bottom = 13 - (gap - 5) // 2
            c.rect(0, 0, 32, lid_bottom, g)
            c.rect(0, lid_bottom + gap, 32, 32 - lid_bottom - gap - (3 if f == 2 else 0), g)
            c.rect(1, 1, 30, 1, S(g, 1.35))
            c.rect(0, lid_bottom, 32, gap, H("#5a1020"))
            c.rect(6, lid_bottom + gap - 2, 20, 2, H("#ff6a8a"))
            for x in range(2, 30, 5):
                c.poly([(x, lid_bottom), (x + 4, lid_bottom), (x + 2, lid_bottom + 3)], H("#ffffff"))
                c.poly([(x + 2, lid_bottom + gap), (x + 6, lid_bottom + gap), (x + 4, lid_bottom + gap - 3)], H("#ffffff"))
            for ex in (7, 20):
                c.rect(ex, 4, 5, 4, H("#ffffff"))
                c.rect(ex + 1, 5, 2, 3, H("#c0201a"))
            c.line(6, 3, 12, 5, ink)
            c.line(25, 3, 19, 5, ink)
            if f == 2:
                c.rect(6, 29, 4, 3, S(g, 0.6))
                c.rect(22, 29, 4, 3, S(g, 0.6))
        c.rect(0, 0, 32, 1, ink)
        c.rect(0, 0, 1, 32 - (3 if f == 2 else 0), ink)
        c.rect(31, 0, 1, 32 - (3 if f == 2 else 0), ink)
        if f != 2:
            c.rect(0, 31, 32, 1, ink)
        frames.append(c)
    return frames


def bumper_frames():
    """Pinball bumper: idle, then squashed bright when something bounces off it."""
    frames = []
    for f in range(2):
        c = cv(28, 28)
        r = 12.5 if f == 0 else 13.5
        c.circle(14, 14, r, H("#2f6fd6") if f == 0 else H("#5fa0ff"))
        c.circle(14, 14, r - 3, H("#f2f4ff"))
        c.circle(14, 14, r - 6, H("#ff4f6a") if f == 0 else H("#ffd34f"))
        c.circle(12, 11, 2.5, H("#ffffff"))
        frames.append(finish(c))
    return frames


def fan_frames():
    """Floor fan blowing upward: 3 spin frames."""
    frames = []
    for f in range(3):
        c = cv(32, 14)
        c.rect(1, 9, 30, 5, H("#4a4e5c"))
        c.rect(1, 9, 30, 1, H("#7a808c"))
        c.rect(3, 4, 26, 5, H("#9aa1ad"))
        for k in range(4):
            x = 4 + ((k * 7 + f * 2) % 24)
            c.rect(x, 4, 4, 5, H("#d8dce4"))
            c.rect(x, 4, 1, 5, H("#ffffff"))
        c.rect(14, 2, 4, 3, H("#ffcf3a"))
        frames.append(finish(c))
    return frames


def gift_frames():
    """A secret gift: idle (wrapped, a bow on top), open (the lid off, sparkles)."""
    frames = []
    for f in range(2):
        c = cv(22, 22)
        box, ribbon = H("#d8323c"), H("#ffd23a")
        if f == 0:
            c.rect(3, 9, 16, 12, box)
            c.rect(2, 7, 18, 4, S(box, 1.2))
            c.rect(10, 7, 3, 14, ribbon)
            c.rect(2, 8, 18, 2, ribbon)
            c.ellipse(8, 5, 3, 2, ribbon)
            c.ellipse(14, 5, 3, 2, ribbon)
            c.px(11, 5, S(ribbon, 0.8))
            frames.append(finish(c, H("#2a0a10")))
        else:
            c.rect(3, 11, 16, 10, box)
            c.rect(10, 11, 3, 10, ribbon)
            c.rect(3, 11, 16, 2, S(box, 0.7))
            for x, y in ((5, 4), (11, 1), (17, 5), (8, 8), (15, 8)):
                c.rect(x, y, 1, 3, H("#fff2a0"))
                c.rect(x - 1, y + 1, 3, 1, H("#fff2a0"))
            frames.append(finish(c, H("#2a0a10")))
    return frames


def item_box_frames():
    """A Battle item box: spin0, spin1 (a rainbow "?" cube, colours cycling), empty (a dotted frame)."""
    frames = []
    rainbow = ["#ff4a4a", "#ffa63a", "#ffe14d", "#5ad85a", "#4aa8ff", "#b05aff"]
    for f in range(3):
        c = cv(26, 26)
        if f == 2:
            for i in range(0, 24, 3):
                for x, y in ((1 + i, 1), (1 + i, 24), (1, 1 + i), (24, 1 + i)):
                    c.rect(x, y, 2, 1 if y in (1, 24) else 2, H("#c8c8d8", 200))
            frames.append(c)
            continue
        for i in range(6):
            col = H(rainbow[(i + f * 2) % 6])
            c.rect(2 + i * 4 - (1 if i == 0 else 0), 2, 4 + (1 if i in (0, 5) else 0), 22, col)
        c.rect(2, 2, 22, 2, H("#ffffff", 180))
        c.rect(5, 6, 16, 14, H("#ffffff", 70))
        # the "?"
        q = H("#ffffff")
        c.rect(9, 7, 8, 2, q)
        c.rect(15, 9, 2, 3, q)
        c.rect(12, 12, 4, 2, q)
        c.rect(12, 14, 2, 2, q)
        c.rect(12, 17, 2, 2, q)
        frames.append(finish(c, H("#1a1030")))
    return frames


def pswitch_frames():
    """Timer switch: up (ready), down (counting)."""
    frames = []
    for f in range(2):
        c = cv(24, 22)
        h = 14 if f == 0 else 6
        top = 22 - 3 - h
        c.rect(0, 19, 24, 3, H("#5a5f6b"))
        c.rect(2, top, 20, h, H("#3d7fe0"))
        c.rect(1, top + 2, 22, h - 2, H("#3d7fe0"))
        c.rect(2, top, 20, 2, H("#8fbfff"))
        c.rect(2, top + h - 2, 20, 2, H("#244f9a"))
        if f == 0:  # a clock face
            c.circle(12, top + 7, 4.5, H("#ffffff"))
            c.line(12, top + 7, 12, top + 4, H("#1a1a1a"))
            c.line(12, top + 7, 14, top + 8, H("#1a1a1a"))
        frames.append(finish(c))
    return frames


def saw_frames():
    """Spinning saw blade: 2 frames (teeth shift)."""
    frames = []
    for f in range(2):
        c = cv(30, 30)
        for k in range(12):
            a = (k + f * 0.5) * math.tau / 12
            x, y = 15 + math.cos(a) * 13, 15 + math.sin(a) * 13
            b1 = a - 0.18
            b2 = a + 0.32
            c.poly([(15 + math.cos(b1) * 10, 15 + math.sin(b1) * 10), (x, y),
                    (15 + math.cos(b2) * 10, 15 + math.sin(b2) * 10)], H("#c9ced3"))
        c.circle(15, 15, 10.5, H("#a9b0b8"))
        c.circle(15, 15, 7, H("#d8dde2"))
        c.circle(15, 15, 3, H("#4a4e5c"))
        c.line(9, 9, 12, 12, H("#ffffff"))
        frames.append(finish(c))
    return frames


def plate_frames():
    frames = []
    for f in range(2):
        c = cv(32, 8)
        c.rect(0, 5, 32, 3, H("#4a4e5c"))
        h = 4 if f == 0 else 1
        col = H("#e2453c") if f == 0 else H("#4caf3a")
        c.rect(3, 5 - h, 26, h, col)
        c.rect(3, 5 - h, 26, 1, S(col, 1.3))
        frames.append(finish(c))
    return frames


def lever_frames():
    frames = []
    for f in range(2):
        c = cv(18, 18)
        c.rect(3, 13, 12, 5, H("#4a4e5c"))
        x1 = 4 if f == 0 else 14
        c.line(9, 14, x1, 4, H("#8a5a34"))
        c.circle(x1, 4, 2.5, H("#e2453c") if f == 0 else H("#4caf3a"))
        frames.append(finish(c))
    return frames


def flag_frames():
    frames = []
    for f in range(2):
        c = cv(18, 50)
        c.rect(2, 4, 2, 46, H("#d8d8d8"))
        c.circle(3, 3, 2, H("#f2b632"))
        col = H("#e2453c") if f == 0 else H("#f2b632")
        c.poly([(4, 6), (17, 11), (4, 17)], col)
        c.rect(0, 47, 7, 3, H("#6a6a6a"))
        frames.append(finish(c))
    return frames


def goal_frames(cloth="#4caf3a"):
    """The finish flag (green), or the red one you Grab to finish (cloth="#d8323c")."""
    frames = []
    for f in range(2):
        c = cv(36, 120)
        c.rect(15, 8, 4, 108, H("#e8e8e8"))
        c.rect(16, 8, 1, 108, H("#ffffff"))
        c.circle(17, 6, 5, H("#f2b632"))
        c.circle(16, 5, 2, H("#fff0b0"))
        fy = 14 if f == 0 else 16
        c.poly([(19, fy), (35, fy + 8), (19, fy + 16)], H(cloth))
        c.circle(25, fy + 8, 2.5, H("#ffffff"))
        c.rect(8, 114, 20, 6, H("#7a7a7a"))
        frames.append(finish(c))
    return frames


def powerup_frames(kind):
    frames = []
    for f in range(2):
        c = cv(18, 18)
        glow = 0.4 if f else 0.0
        if kind == "speed":  # winged boot
            boot = S(H("#2f8fe0"), 1 + glow * 0.3)
            c.rect(5, 6, 6, 8, boot)
            c.rect(5, 12, 11, 4, boot)
            c.rect(5, 15, 11, 1, H("#ffffff"))
            c.poly([(4, 7), (0, 3), (1, 9)], H("#ffffff"))
            c.poly([(4, 10), (0, 8), (2, 12)], H("#e8e8e8"))
        elif kind == "jump":  # spring shoe
            c.rect(4, 4, 10, 6, S(H("#e8483a"), 1 + glow * 0.3))  # (red, springs and all, as its 3D model and ink sheet)
            c.rect(4, 4, 10, 1, H("#ffa090"))
            for y in (11, 13, 15):
                c.rect(5, y, 8, 1, H("#f0584a"))
            c.rect(3, 16, 12, 2, H("#3a3a48"))
        elif kind == "triple_jump":  # feather
            col = S(H("#a05ae0"), 1 + glow * 0.3)
            c.ellipse(10, 8, 4, 7, col)
            c.line(10, 2, 6, 17, H("#f4e8ff"))
            for y in range(4, 13, 2):
                c.px(8 + (y % 4 == 0), y, S(col, 0.75))
        elif kind == "1up":  # a green heart with a face: an extra life
            col = S(H("#3fc24a"), 1 + glow * 0.3)
            c.circle(5.5, 6.5, 4.2, col)
            c.circle(12.5, 6.5, 4.2, col)
            c.poly([(1.4, 8), (16.6, 8), (9, 16.5)], col)
            c.ellipse(5, 5, 1.6, 1.1, H("#c8ffc0"))
            c.rect(6, 8, 1, 2, H("#1a1a1a"))
            c.rect(11, 8, 1, 2, H("#1a1a1a"))
            c.rect(8, 11, 2, 1, H("#1a5a1a"))
        elif kind == "lasso":  # a coiled rope with its loop
            rope = S(H("#c8964a"), 1 + glow * 0.3)
            for r in (6.5, 4.5):
                c.ellipse(8, 10, r, r * 0.8, rope)
                c.ellipse(8, 10, r - 1.4, r * 0.8 - 1.2, CLEAR)
            c.line(13, 8, 17, 3, rope)
            c.ellipse(15, 3, 2.5, 2, rope)
            c.ellipse(15, 3, 1.2, 0.8, CLEAR)
        elif kind == "spurs":  # a cowboy boot with a star spur
            boot = S(H("#8a5a2a"), 1 + glow * 0.3)
            c.rect(6, 3, 6, 10, boot)
            c.rect(6, 11, 10, 4, boot)
            c.rect(6, 3, 6, 2, S(boot, 1.3))
            c.rect(5, 15, 12, 1, H("#3a2410"))
            for dx, dy in ((0, -3), (3, 0), (0, 3), (-3, 0)):
                c.line(3, 13, 3 + dx, 13 + dy, H("#e8e8f0"))
            c.circle(3, 13, 1.2, H("#ffe14d"))
        elif kind == "cutlass":  # a curved pirate sword
            blade = S(H("#d8dde6"), 1 + glow * 0.3)
            c.poly([(4, 15), (13, 2), (16, 3), (8, 15)], blade)
            c.line(13, 3, 7, 13, H("#ffffff"))
            c.rect(2, 13, 8, 2, H("#f2b632"))
            c.rect(3, 15, 3, 3, H("#6a3a1a"))
        elif kind == "parrot":  # a green parrot, wings up
            body = S(H("#3fae49"), 1 + glow * 0.3)
            c.ellipse(9, 11, 4.5, 5, body)
            c.circle(9, 5, 3.2, H("#d8323c"))
            c.poly([(11, 5), (15, 6), (11, 8)], H("#ffd23a"))
            c.px(9, 4, H("#1a1a1a"))
            c.poly([(5, 9), (0, 4), (4, 13)], H("#3a7fd8"))
            c.poly([(13, 9), (18, 4), (14, 13)], H("#3a7fd8"))
            c.poly([(8, 15), (9, 18), (11, 15)], H("#d8323c"))
        elif kind == "ankh":  # the golden ankh
            gold = S(H("#f2b632"), 1 + glow * 0.3)
            c.ellipse(9, 5, 3.5, 4.5, gold)
            c.ellipse(9, 5, 1.6, 2.6, CLEAR)
            c.rect(3, 9, 12, 2, gold)
            c.rect(8, 9, 2, 8, gold)
            c.px(9, 2, H("#fff4c0"))
        elif kind == "sun_disc":  # a golden disc with rays
            gold = S(H("#ffb020"), 1 + glow * 0.3)
            for k in range(8):
                a = k * math.pi / 4
                c.line(9, 9, 9 + 8 * math.cos(a), 9 + 8 * math.sin(a), H("#ffe14d"))
            c.circle(9, 9, 5, gold)
            c.circle(9, 9, 2.5, H("#fff4c0"))
        elif kind == "blaster":  # a ray gun
            body = S(H("#7a8aa8"), 1 + glow * 0.3)
            c.rect(3, 6, 11, 5, body)
            c.rect(13, 7, 3, 3, H("#4ad86a"))
            c.rect(4, 10, 4, 6, H("#3a3f52"))
            for x in (5, 8, 11):
                c.rect(x, 5, 1, 1, H("#9aff5a"))
            c.circle(17, 8, 1.5, H("#c8ffb0"))
        elif kind == "bubbles":  # Bubble Blaster: a pink bubble wand blowing bubbles
            pink = S(H("#e86fb0"), 1 + glow * 0.3)
            c.line(2, 15, 8, 10, pink)
            c.line(3, 15, 9, 10, pink)
            c.circle(10.5, 8.5, 3.4, pink)
            c.circle(10.5, 8.5, 2.0, CLEAR)
            for bx, by, r in ((15, 4, 2.6), (8, 3, 1.8), (16, 10, 1.5)):
                c.circle(bx, by, r, H("#bfe8ff", 170))
                c.px(int(bx - r * 0.4), int(by - r * 0.4), H("#ffffff"))
        elif kind == "bow":  # a wooden bow with an arrow nocked
            wood = S(H("#a8682e"), 1 + glow * 0.3)
            for (x0, y0, x1, y1) in ((6, 1, 9, 4), (9, 4, 11, 9), (11, 9, 9, 14), (9, 14, 6, 17)):
                c.line(x0, y0, x1, y1, wood)
                c.line(x0 + 1, y0, x1 + 1, y1, S(wood, 0.8))
            c.line(6, 1, 6, 17, H("#f0ead8"))
            c.line(2, 9, 15, 9, H("#d8c8a0"))
            c.poly([(15, 7), (18, 9), (15, 11)], H("#c9ced3"))
            c.line(2, 8, 4, 9, H("#e0383c"))
            c.line(2, 10, 4, 9, H("#e0383c"))
        elif kind == "moon_boots":  # chunky silver boots and a little moon
            boot = S(H("#c8ccd8"), 1 + glow * 0.3)
            for x in (3, 10):
                c.rect(x, 8, 5, 6, boot)
                c.rect(x - 1, 13, 7, 3, boot)
                c.rect(x, 9, 5, 1, H("#4ad86a"))
            c.circle(14, 4, 3, H("#ffe68a"))
            c.circle(15.5, 3, 2.4, CLEAR)
        elif kind == "fire_flower":  # a fire flower: orange petals, a sunny face, a stem
            stem = H("#3fae49")
            c.rect(8, 10, 2, 8, stem)
            c.poly([(8, 15), (3, 11), (5, 16)], stem)
            c.poly([(10, 14), (15, 10), (13, 15)], stem)
            for k in range(6):
                a = k * math.pi / 3
                c.circle(9 + 4.2 * math.cos(a), 6 + 4.2 * math.sin(a), 2.6, S(H("#ff6a1a"), 1 + glow * 0.3))
            c.circle(9, 6, 3.2, H("#ffe14d"))
            c.rect(7, 5, 1, 2, H("#1a1a1a"))
            c.rect(10, 5, 1, 2, H("#1a1a1a"))
        elif kind == "hammer":  # a big wooden hammer
            wood = S(H("#c8945a"), 1 + glow * 0.3)
            c.line(4, 17, 11, 6, wood)
            c.line(5, 17, 12, 6, wood)
            c.poly([(7, 3), (13, 0), (18, 8), (12, 11)], H("#8a90a0"))
            c.poly([(12, 1), (13, 0), (18, 8), (17, 9)], H("#c8ccd8"))
        elif kind == "claws":  # a climbing glove with steel hooks
            glove = S(H("#8a5a3a"), 1 + glow * 0.3)
            c.rect(4, 7, 9, 9, glove)
            c.rect(3, 15, 11, 2, H("#5a3a20"))
            c.rect(12, 9, 3, 4, glove)
            for x in (5, 8, 11):
                c.poly([(x, 7), (x + 2, 7), (x + 1.5, 1), (x + 0.5, 2)], H("#e0e4ee"))
        elif kind == "jetpack":  # twin tanks and their flames
            tank = S(H("#c8ccd8"), 1 + glow * 0.3)
            for x in (3, 10):
                c.rect(x, 2, 5, 11, tank)
                c.circle(x + 2.5, 2.5, 2.5, tank)
                c.rect(x + 1, 13, 3, 1, H("#5a5f6b"))
                c.poly([(x + 0.5, 14), (x + 4.5, 14), (x + 2.5, 18)], H("#ff8a1a"))
                c.poly([(x + 1.5, 14), (x + 3.5, 14), (x + 2.5, 16.5)], H("#ffe14d"))
            c.rect(8, 5, 2, 5, H("#d8323c"))
        elif kind == "magnet":  # a red horseshoe magnet with silver tips
            red = S(H("#e0383c"), 1 + glow * 0.3)
            c.circle(9, 7, 7, red)
            c.circle(9, 7, 3.5, CLEAR)
            c.rect(6, 7, 6, 11, CLEAR)  # the gap between its arms
            c.rect(2, 7, 4, 7, red)
            c.rect(12, 7, 4, 7, red)
            c.rect(2, 13, 4, 3, H("#e0e4ee"))
            c.rect(12, 13, 4, 3, H("#e0e4ee"))
            for x in (1, 17):
                c.px(x, 17, H("#ffe14d"))
        elif kind == "twin":  # Twin Berry: a blueberry with its see-through twin peeking out behind it
            c.circle(12, 7, 5, H("#a8d4ff", 150))
            c.circle(11, 5.6, 1.4, H("#ffffff", 170))
            berry = S(H("#4a5ad0"), 1 + glow * 0.3)
            c.circle(7, 11, 6, berry)
            for dx, dy in ((0, -2), (-2, -1), (2, -1), (-1, 0), (1, 0)):
                c.px(7 + dx, 7 + dy, H("#2a2f78"))  # its little crown
            c.circle(4.6, 9.4, 1.6, H("#c8d8ff"))
            c.poly([(7, 5), (9, 1), (11, 3)], H("#6cc46a"))
        elif kind == "wings":  # Dragon Wings: a pair of red membrane wings
            col = S(H("#d8323c"), 1 + glow * 0.3)
            for side in (-1, 1):
                x0 = 9 + side * 1
                c.poly([(x0, 8), (x0 + side * 8, 2), (x0 + side * 8, 12), (x0 + side * 4, 10)], col)
                c.line(x0, 8, x0 + side * 8, 2, H("#f4ead2"))
            c.ellipse(9, 10, 2, 4, H("#f2b36b"))
        else:  # star
            col = S(H("#f2c632"), 1 + glow * 0.3)
            pts = []
            for i in range(10):
                a = -math.pi / 2 + i * math.pi / 5
                r = 8 if i % 2 == 0 else 3.6
                pts.append((9 + r * math.cos(a), 9.5 + r * math.sin(a)))
            c.poly(pts, col)
            c.rect(7, 8, 1, 3, H("#1a1a1a"))
            c.rect(10, 8, 1, 3, H("#1a1a1a"))
        frames.append(finish(c))
    return frames


def poof_frames():
    frames = []
    for f in range(4):
        c = cv(24, 24)
        r = 3 + f * 2.5
        alpha = 255 - f * 50
        for a in range(6):
            ang = a * math.pi / 3 + f * 0.3
            c.circle(12 + math.cos(ang) * r, 12 + math.sin(ang) * r, 3.5 - f * 0.6, H("#ffffff", alpha))
        frames.append(c)
    return frames


def sparkle_frames():
    frames = []
    for f in range(3):
        c = cv(14, 14)
        r = 2 + f * 2
        col = H("#fff3a0", 255 - f * 70)
        c.line(7 - r, 7, 7 + r, 7, col)
        c.line(7, 7 - r, 7, 7 + r, col)
        if f > 0:
            c.px(7 - r // 2, 7 - r // 2, col)
            c.px(7 + r // 2, 7 + r // 2, col)
            c.px(7 + r // 2, 7 - r // 2, col)
            c.px(7 - r // 2, 7 + r // 2, col)
        frames.append(c)
    return frames


def bubble_frames():
    c = cv(40, 40)
    c.circle(20, 20, 18, H("#bfe8ff", 90))
    c.circle(20, 20, 18, H("#bfe8ff", 90))
    c.ellipse(13, 12, 5, 3, H("#ffffff", 200))
    c.outline(H("#7fc8f0", 230))
    return [c]


# ============================================================================

def build(out, canvas_cls, hexc, shade, scale):
    global C, H, S, SCALE, OUT, INK, PC
    C, H, S, SCALE, OUT = canvas_cls, hexc, shade, scale, out
    PC = padded_class(canvas_cls)
    INK = H("#1a1a1a")
    ATLAS.clear()
    for skin in ("slime", "beetle", "penguin", "goblin", "pumpkin"):
        sheet(f"walker_{skin}", walker_frames(skin), {"walk": [0, 2, 6, True], "squash": [2, 1, 1, False]})
    for skin in ("hedgehog", "icespike"):
        sheet(f"spiky_{skin}", spiky_frames(skin), {"walk": [0, 2, 6, True]})
    sheet("turtle", turtle_frames(), {"walk": [0, 2, 6, True], "shell": [2, 1, 1, False], "spin": [3, 2, 16, True]})
    for skin in ("bird", "bat"):
        sheet(f"flyer_{skin}", flyer_frames(skin), {"fly": [0, 2, 8, True]})
    for skin in ("frog", "bunny"):
        sheet(f"hopper_{skin}", hopper_frames(skin), {"idle": [0, 1, 1, False], "jump": [1, 1, 1, False]})
    sheet("plant", plant_frames(), {"bite": [0, 2, 4, True]})
    sheet("crusher", crusher_frames(), {"idle": [0, 1, 1, False], "angry": [1, 1, 1, False]})
    for skin in ("goblin", "snowman"):
        sheet(f"thrower_{skin}", thrower_frames(skin), {"idle": [0, 1, 1, False], "throw": [1, 1, 1, False]})
    for kind in ("rock", "snowball", "fire", "bone", "pellet", "cannonball", "venom", "egg"):
        sheet(f"ball_{kind}", projectile_frames(kind), {"spin": [0, 2, 10, True]})
    sheet("cannon", cannon_frames(), {"idle": [0, 1, 1, False], "fire": [1, 1, 1, False]})
    sheet("bullet", bullet_frames(), {"fly": [0, 2, 10, True]})
    for name, robe in (("guide_green", "#3f8f4a"), ("guide_blue", "#3f6fbf"), ("guide_purple", "#7f4fbf")):
        sheet(name, guide_frames(H(robe)), {"idle": [0, 2, 2, True], "talk": [0, 3, 6, True]})
    sheet("helper", helper_frames(), {"idle": [0, 2, 2, True], "cheer": [2, 1, 1, False]})
    for kind in ("elder", "mole", "owl", "wisp", "knight"):
        sheet(f"guide_{kind}", npc_frames(kind), {"idle": [0, 2, 2, True], "talk": [0, 3, 6, True]})
    sheet("sprout", sprout_frames(), {"idle": [0, 2, 3, True], "happy": [2, 1, 1, False]})
    for v in range(len(SPROUTS)):
        sheet(f"sprout_v{v}", sprout_variant_frames(v), {"idle": [0, 2, 3, True], "happy": [2, 1, 1, False],
                                                         "hop": [3, 2, 8, True]})
    for kind in ("lizard", "yak", "bat", "horse", "turtle", "camel", "saucer"):
        sheet(f"mount_{kind}", mount_frames(kind), {"idle": [0, 2, 3, True], "walk": [2, 2, 8, True],
                                                    "run": [2, 2, 14, True], "jump": [4, 1, 1, False],
                                                    "flap": [4, 2, 12, True],
                                                    # (the pixel set reuses frames; the ink set has its own: ink_props)
                                                    "sprint": [2, 2, 20, True], "pound": [4, 2, 1, False]})
    sheet("cage", cage_frames(), {"closed": [0, 1, 1, False], "broken": [1, 1, 1, False]})
    sheet("sign", sign_frames(), {"idle": [0, 1, 1, False]})
    sheet("ghost", ghost_frames(), {"chase": [0, 2, 6, True], "shy": [2, 2, 4, True]})
    sheet("skeleton", skeleton_frames(), {"walk": [0, 2, 6, True], "pile": [2, 1, 1, False],
                                          "shake": [2, 2, 14, True], "rise": [4, 1, 1, False]})
    sheet("drake", drake_frames(), {"fly": [0, 2, 9, True], "spit": [2, 1, 1, False]})
    sheet("vampire", vampire_frames(), {"walk": [0, 2, 4, True], "bat": [2, 2, 10, True]})
    sheet("werewolf", werewolf_frames(), {"run": [0, 2, 10, True], "howl": [2, 1, 1, False], "leap": [3, 1, 1, False]})
    sheet("ghoul", ghoul_frames(), {"mound": [0, 1, 1, False], "rise": [1, 1, 1, False], "walk": [2, 2, 4, True]})
    sheet("sun_disc", sun_disc_frames(), {"spin": [0, 2, 14, True]})
    # worlds 5-8
    for skin in ("cactus", "crab", "scarab", "martian"):
        sheet(f"walker_{skin}", walker_frames(skin), {"walk": [0, 2, 6, True], "squash": [2, 1, 1, False]})
    for skin in ("vulture", "gull", "saucer"):
        sheet(f"flyer_{skin}", flyer_frames(skin), {"fly": [0, 2, 8, True]})
    sheet("bandit", bandit_frames(), {"idle": [0, 1, 1, False], "aim": [1, 1, 1, False], "shoot": [2, 1, 1, False],
                                      "squash": [3, 1, 1, False]})
    sheet("tumbleweed", tumbleweed_frames(), {"roll": [0, 2, 10, True]})
    sheet("pirate", pirate_frames(), {"walk": [0, 2, 6, True], "lunge": [2, 1, 1, False], "squash": [3, 1, 1, False]})
    sheet("shark", shark_frames(), {"swim": [0, 2, 4, True], "leap": [2, 1, 1, False]})
    sheet("mummy", mummy_frames(), {"walk": [0, 2, 3, True], "down": [2, 1, 1, False], "squash": [3, 1, 1, False]})
    sheet("cobra", cobra_frames(), {"idle": [0, 1, 1, False], "rise": [1, 1, 1, False], "spit": [2, 1, 1, False]})
    sheet("blinker", blinker_frames(), {"walk": [0, 2, 6, True], "blink": [2, 1, 1, False], "squash": [3, 1, 1, False]})
    sheet("tripod", tripod_frames(), {"walk": [0, 2, 4, True], "fallen": [2, 1, 1, False]})
    sheet("laser", laser_frames(), {"fly": [0, 2, 12, True]})
    sheet("dodgeball", dodgeball_frames(), {"spin": [0, 2, 8, True]})
    sheet("ember", ember_frames(), {"burn": [0, 2, 10, True]})
    sheet("shellback", shellback_frames(), {"walk": [0, 2, 6, True]})
    sheet("geyser", geyser_frames(), {"idle": [0, 1, 1, False], "rumble": [1, 1, 1, False], "blast": [2, 1, 1, False]})
    sheet("quake_slab", quake_slab_frames(), {"idle": [0, 3, 1, False]})
    import make_bosses  # the bosses: twice the pixel depth, many in-between frames
    make_bosses.build(sheet, PC, H, S)  # (padded like the rest: make_bosses.frame pads by PAD plan pixels)
    sheet("coin", coin_frames(12), {"spin": [0, 4, 8, True]})
    sheet("medal", crown_frames(0), {"spin": [0, 4, 6, True]})  # (crowns now: gold, silver, bronze)
    sheet("medal_2", crown_frames(1), {"spin": [0, 4, 6, True]})
    sheet("medal_3", crown_frames(2), {"spin": [0, 4, 6, True]})
    coin_sheets()
    for k, (name, _b, _d) in enumerate(SEED_KINDS):
        sheet(f"seed_{name}", seed_frames(k), {"idle": [0, 2, 3, True], "hop": [2, 2, 8, True]})
    sheet("spring", spring_frames(), {"idle": [0, 1, 1, False], "boing": [1, 1, 1, False]})
    sheet("plate", plate_frames(), {"up": [0, 1, 1, False], "down": [1, 1, 1, False]})
    sheet("charger", charger_frames(), {"walk": [0, 2, 6, True], "windup": [2, 1, 1, False],
                                        "charge": [3, 2, 14, True], "dazed": [5, 1, 1, False]})
    sheet("bomber", bomber_frames(), {"walk": [0, 2, 6, True], "lit": [2, 2, 10, True]})
    sheet("diver", diver_frames(), {"perch": [0, 1, 1, False], "fly": [1, 2, 9, True], "dive": [3, 1, 1, False]})
    sheet("splitter", splitter_frames(), {"walk": [0, 2, 4, True], "hop": [2, 1, 1, False], "squash": [3, 1, 1, False]})
    sheet("mole", mole_frames(), {"mound": [0, 1, 1, False], "up": [1, 2, 4, True], "dive": [3, 1, 1, False]})
    sheet("jelly", jelly_frames(), {"float": [0, 2, 3, True], "squish": [2, 1, 1, False]})
    sheet("spider", spider_frames(), {"idle": [0, 1, 1, False], "drop": [1, 1, 1, False], "climb": [2, 2, 8, True]})
    sheet("dropper", dropper_frames(), {"fly": [0, 2, 3, True], "throw": [2, 1, 1, False]})
    sheet("puffer", puffer_frames(), {"walk": [0, 2, 6, True], "puff": [2, 1, 1, False]})
    sheet("mimic", mimic_frames(), {"sleep": [0, 1, 1, False], "awake": [1, 1, 1, False], "jump": [2, 1, 1, False]})
    sheet("bumper", bumper_frames(), {"idle": [0, 1, 1, False], "hit": [1, 1, 1, False]})
    sheet("fan", fan_frames(), {"spin": [0, 3, 18, True], "off": [0, 1, 1, False]})
    sheet("item_box", item_box_frames(), {"spin": [0, 2, 6, True], "empty": [2, 1, 1, False]})
    sheet("gift", gift_frames(), {"idle": [0, 1, 1, False], "open": [1, 1, 1, False]})
    sheet("pswitch", pswitch_frames(), {"up": [0, 1, 1, False], "down": [1, 1, 1, False]})
    sheet("saw", saw_frames(), {"spin": [0, 2, 16, True]})
    sheet("lever", lever_frames(), {"off": [0, 1, 1, False], "on": [1, 1, 1, False]})
    sheet("checkpoint", flag_frames(), {"off": [0, 1, 1, False], "on": [1, 1, 1, False]})
    sheet("goal", goal_frames(), {"wave": [0, 2, 3, True]})
    sheet("goal_red", goal_frames("#d8323c"), {"wave": [0, 2, 3, True]})
    for kind in ("speed", "jump", "triple_jump", "star", "1up", "wings",
                 "lasso", "spurs", "cutlass", "parrot", "ankh", "sun_disc", "blaster", "moon_boots", "bubbles", "bow",
                 "fire_flower", "hammer", "claws", "jetpack", "magnet", "twin"):
        sheet(f"power_{kind}", powerup_frames(kind), {"glow": [0, 2, 4, True]})
    sheet("hammer_shot", hammer_frames(), {"spin": [0, 1, 1, False]})
    sheet("arrow", arrow_frames(), {"fly": [0, 1, 1, False]})
    sheet("target", target_frames(), {"idle": [0, 1, 1, False], "hit": [1, 1, 1, False]})
    sheet("poof", poof_frames(), {"poof": [0, 4, 14, False]})
    sheet("sparkle", sparkle_frames(), {"sparkle": [0, 3, 12, False]})
    sheet("bubble", bubble_frames(), {"idle": [0, 1, 1, False]})
    print(f"{len(ATLAS)} sprite sheets done")
    return dict(ATLAS)
