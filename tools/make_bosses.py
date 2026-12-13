"""The nine bosses' sprite sheets, called by make_sprites.py (which passes its
Canvas, colour helpers and sheet() in).

Bosses are drawn at twice everyone else's pixel depth: one art pixel is one game
pixel (enemies use 2x2), so they read sharper and more detailed than the rest of
the cast. Each boss is a pose function of smooth numbers (a step, a squash, an arm
raised 0..1), sampled many times per move, so its animations have far more
in-between frames than the regular enemies' two-frame flips.

Shapes are laid out on each boss's old plan (the size it is in the game, in old
art pixels) through Scaled, then a detail pass adds rim light, shadow bands and
inner contour lines at full resolution, and a 2 px ink outline goes round it all.
"""
import math

import numpy as np

C = None  # Canvas class
H = None  # hexc
S = None  # shade
K = 2     # art pixels per plan pixel (the dragon's plan is half-size again: K * 2)
WHITE = None


class Scaled:
    """Draws on a canvas `k` times bigger, in the plan's coordinates; f-methods
    draw at one art pixel (fine detail the plan can't hold)."""

    def __init__(self, c, k):
        self.c, self.k = c, k

    def rect(self, x, y, w, h, col):
        self.c.rect(x * self.k, y * self.k, max(w * self.k, 1), max(h * self.k, 1), col)

    def px(self, x, y, col):
        self.rect(x, y, 1, 1, col)

    def poly(self, pts, col):
        self.c.poly([(x * self.k, y * self.k) for x, y in pts], col)

    def ellipse(self, cx, cy, rx, ry, col):
        self.c.ellipse(cx * self.k, cy * self.k, rx * self.k, ry * self.k, col)

    def circle(self, cx, cy, r, col):
        self.ellipse(cx, cy, r, r, col)

    def line(self, x0, y0, x1, y1, col):
        for dx in range(self.k):  # as thick as a plan pixel
            for dy in range(self.k):
                self.c.line(x0 * self.k + dx, y0 * self.k + dy, x1 * self.k + dx, y1 * self.k + dy, col)

    def fline(self, x0, y0, x1, y1, col):
        self.c.line(x0 * self.k, y0 * self.k, x1 * self.k, y1 * self.k, col)

    def fpx(self, x, y, col):
        self.c.px(x * self.k, y * self.k, col)


def _lum(rgb):
    return rgb[..., 0] * 0.3 + rgb[..., 1] * 0.59 + rgb[..., 2] * 0.11


def detail(base):
    """Rim light along the top edges, a dithered shadow band along the bottom,
    and 1 px contour lines where two mid-tone colours meet."""
    a = base.a
    m = a[:, :, 3] > 0
    rgb = a[:, :, :3].astype(np.float32)
    lum = _lum(rgb)
    mid = m & (lum > 40) & (lum < 225)

    def from_above(arr, d):
        out = np.zeros_like(arr)
        out[d:] = arr[:-d]
        return out

    def from_below(arr, d):
        out = np.zeros_like(arr)
        out[:-d] = arr[d:]
        return out

    def from_left(arr, d):
        out = np.zeros_like(arr)
        out[:, d:] = arr[:, :-d]
        return out

    out = rgb.copy()
    # contour lines: the lower / right pixel of a sharp colour change darkens
    for nb_rgb, nb_m in ((from_above(rgb, 1), from_above(mid, 1)), (from_left(rgb, 1), from_left(mid, 1))):
        diff = np.abs(rgb - nb_rgb).sum(axis=2)
        edge = mid & nb_m & (diff > 110)
        darker = np.where((_lum(nb_rgb) < lum)[..., None], nb_rgb, rgb)
        out[edge] = darker[edge] * 0.62
    # rim light: the top two rows of every shape
    rim = mid & ~from_above(m, 1)
    rim2 = mid & from_above(m, 1) & ~from_above(m, 2)
    out[rim] = out[rim] + (255 - out[rim]) * 0.32
    out[rim2] = out[rim2] + (255 - out[rim2]) * 0.14
    # shadow: the bottom three rows (the third dithered)
    ys, xs = np.mgrid[0:base.h, 0:base.w]
    sh1 = mid & ~from_below(m, 1)
    sh2 = mid & from_below(m, 1) & ~from_below(m, 2)
    sh3 = mid & from_below(m, 2) & ~from_below(m, 3) & ((xs + ys) % 2 == 0)
    out[sh1] *= 0.62
    out[sh2] *= 0.74
    out[sh3] *= 0.84
    a[:, :, :3] = np.clip(out, 0, 255).astype(np.uint8)


def frame(w, h, paint, ink, k=None):
    """One frame: `paint(c)` on a Scaled canvas of the plan w x h, then the detail
    pass and a 2 px outline."""
    k = k or K
    base = C(int(w * k), int(h * k), 10 * k)  # (make_sprites.BOSS_PAD)  # (room round it: make_sprites.PAD plan pixels, as the ink sheets)
    paint(Scaled(base, k))
    detail(base)
    base.outline(ink)
    base.outline(ink)
    return base


def sheet_of(sheet, name, groups):
    """groups: [(anim, frames, fps, loop)] laid end to end in one strip."""
    frames, anims = [], {}
    for anim, fr, fps, loop in groups:
        anims[anim] = [len(frames), len(fr), fps, loop]
        frames.extend(fr)
    sheet(name, frames, anims, 1)


def wave(n, i, lo=-1.0, hi=1.0, phase=0.0):
    """The i-th of n samples of a smooth loop between lo and hi."""
    t = 0.5 - 0.5 * math.cos(2 * math.pi * i / n + phase)
    return lo + (hi - lo) * t


def ramp(n, i, lo=0.0, hi=1.0):
    """The i-th of n samples easing from lo to hi (ends on hi)."""
    t = (i + 1) / n
    t = t * t * (3 - 2 * t)
    return lo + (hi - lo) * t


def star(c, x, y, col):
    c.poly([(x, y - 2), (x + 1, y), (x + 3, y), (x + 1, y + 1), (x, y + 3), (x - 1, y + 1), (x - 3, y), (x - 1, y)], col)


def stars(c, cx, cy, rx, ry, phase, n=3):
    """Dazed: stars circling a head (the front ones bigger)."""
    for i in range(n):
        a = phase + i * 2 * math.pi / n
        star(c, cx + math.cos(a) * rx, cy + math.sin(a) * ry, H("#ffe14d"))


# ============================================================================
# Blob King (64x60): idle, jump, hurt
# ============================================================================

def blob_pose(c, squash=0.0, flash=False, blink=0.0, drip=0.0):
    green = H("#58c84a")
    body = WHITE if flash else green
    deep = WHITE if flash else S(green, 0.72)
    c.ellipse(32, 38 + squash * 0.5, 28 + squash, 21 - squash, body)
    c.ellipse(32, 44 + squash * 0.6, 22 + squash, 9 - squash * 0.4, deep)            # the denser core
    c.ellipse(22, 30 + squash * 0.3, 9, 6, S(body, 1.35))
    c.circle(18, 27 + squash * 0.3, 2, WHITE)
    if not flash:
        for x, y, r in ((44, 45, 1.8), (39, 51, 1.1), (27, 48, 1.4), (50, 38, 1.0)):  # bubbles inside
            c.circle(x, y + squash * 0.4 + drip * 0.5, r, S(green, 1.25))
            c.fpx(x - r * 0.4, y - r * 0.4 + squash * 0.4 + drip * 0.5, WHITE)
        for x, ln in ((12, 3.0), (49, 4.0), (30, 2.0)):                              # slime drips
            dy = 38 + squash * 0.5 + math.sqrt(max(0.0, 1 - ((x - 32) / (28 + squash)) ** 2)) * (21 - squash)
            c.rect(x, dy - 2, 2, ln + drip * 1.5, body)
    ey = 31 + squash * 0.4
    if flash:
        for x in (20, 36):
            c.line(x, ey + 1, x + 8, ey + 7, H("#1a1a1a"))
            c.line(x + 8, ey + 1, x, ey + 7, H("#1a1a1a"))
    else:
        eh = max(1.0, 8 * (1 - blink))
        for x in (20, 38):
            c.rect(x, ey + 8 - eh, 6, eh, WHITE)
            if eh > 2:
                c.rect(x + 3, ey + 8 - eh * 0.6, 3, eh * 0.6, H("#1a1a1a"))
                c.fpx(x + 3.5, ey + 8 - eh * 0.6 + 0.5, H("#ff3a3a"))                # a red glint
        c.line(18, ey - 4, 26, ey - 1, H("#1a1a1a"))                                 # angry brows
        c.line(46, ey - 4, 38, ey - 1, H("#1a1a1a"))
    my = 45 + squash * 0.6
    c.rect(24, my, 16, 3 + max(0, -squash) * 0.3, H("#1a3a12"))                       # a toothy grin
    for x in (25, 29, 33, 37):
        c.poly([(x, my), (x + 1.5, my + 2), (x + 3, my)], WHITE)
    crown_y = 14 + squash * 1.15
    gold = H("#f2b632")
    c.rect(20, crown_y + 4, 24, 6, gold)
    c.rect(20, crown_y + 8, 24, 1, S(gold, 0.7))
    for x in (20, 30, 40):
        c.poly([(x, crown_y + 5), (x + 2, crown_y - 2), (x + 4, crown_y + 5)], gold)
        c.circle(x + 2, crown_y - 2, 0.9, S(gold, 1.4))
    c.circle(32, crown_y + 7, 1.6, H("#e2453c"))
    c.fpx(31.5, crown_y + 6.3, WHITE)
    for x in (24, 40):
        c.circle(x, crown_y + 7, 1.0, H("#3a8ae2"))


def blob_king(sheet):
    ink = H("#0f2a0a")
    f = lambda **kw: frame(64, 60, lambda c: blob_pose(c, **kw), ink)
    idle = [f(squash=wave(10, i, 0.0, 2.2), blink=(0.85 if i == 5 else 0.0), drip=wave(10, i, 0, 1, 0.8)) for i in range(10)]
    jump = [f(squash=s) for s in (2.6, 1.2, -1.0, -2.6, -3.4)]
    hurt = [f(squash=s, flash=fl) for s, fl in ((2.5, True), (0.0, False), (1.5, True), (0.5, True))]
    sheet_of(sheet, "blob_king", [("idle", idle, 15, True), ("jump", jump, 18, False), ("hurt", hurt, 16, False)])


# ============================================================================
# Frost Golem (60x64): idle, throw, charge, dazed
# ============================================================================

def golem_pose(c, lean=0.0, step=0.0, arm=0.0, bob=0.0, dazed=-1.0, flash=False):
    ice = WHITE if flash else H("#9fe3f5")
    dark = S(ice, 0.7)
    deep = S(ice, 0.5)
    c.rect(14 + step, 46 + bob * 0.3, 12, 18 - bob * 0.3, dark)
    c.rect(34 - step, 46 + bob * 0.3, 12, 18 - bob * 0.3, dark)
    for x in (14 + step, 34 - step):                                     # toe blocks
        c.rect(x - 1, 60, 14, 4, deep)
    c.poly([(12 + lean, 18 + bob), (48 + lean, 18 + bob), (52, 50), (8, 50)], ice)
    c.poly([(18 + lean, 30 + bob), (42 + lean, 30 + bob), (44, 48), (16, 48)], S(ice, 0.85))  # chest plate
    for x, y in ((18, 26), (36, 30), (26, 40)):                         # frost crystals
        c.poly([(x + lean * 0.6, y + bob), (x + 4 + lean * 0.6, y - 4 + bob), (x + 8 + lean * 0.6, y + bob)], S(ice, 1.3))
    if not flash:
        for (x0, y0), (x1, y1) in (((22, 20), (27, 28)), ((27, 28), (24, 34)), ((40, 34), (44, 42)), ((30, 44), (34, 49))):
            c.fline(x0 + lean * 0.5, y0 + bob, x1 + lean * 0.5, y1 + bob, deep)   # cracks
        c.circle(30 + lean * 0.7, 38 + bob, 3, H("#5ad8ff"))            # a cold core glowing through
        c.circle(30 + lean * 0.7, 38 + bob, 1.4, WHITE)
    hx = 30 + lean
    c.ellipse(hx, 12 + bob, 12, 10, ice)
    c.rect(hx - 10, 15 + bob, 20, 4, S(ice, 0.8))                       # a heavy brow ridge... jaw
    for x in (20, 28, 36):
        c.poly([(x + lean, 6 + bob), (x + 3 + lean, -2 + bob), (x + 6 + lean, 6 + bob)], H("#e8fbff"))
    if dazed >= 0.0:
        for x in (24, 34):
            c.line(x + lean, 9 + bob, x + 4 + lean, 13 + bob, H("#1a1a1a"))
            c.line(x + 4 + lean, 9 + bob, x + lean, 13 + bob, H("#1a1a1a"))
        stars(c, hx, 4, 14, 2, dazed)
    else:
        c.rect(22 + lean, 8 + bob, 7, 2, H("#1a3a6a"))                   # angry brow
        c.rect(32 + lean, 8 + bob, 7, 2, H("#1a3a6a"))
        c.rect(23 + lean, 10 + bob, 5, 3, H("#1a3a6a"))
        c.rect(33 + lean, 10 + bob, 5, 3, H("#1a3a6a"))
        c.rect(25 + lean, 10.5 + bob, 2, 2, H("#bff6ff"))
        c.rect(35 + lean, 10.5 + bob, 2, 2, H("#bff6ff"))
        c.fpx(25.5 + lean, 11 + bob, WHITE)
        c.fpx(35.5 + lean, 11 + bob, WHITE)
        c.rect(25 + lean, 17 + bob, 10, 1.5, deep)                      # grim mouth
    ay = 22 + (4 - 22) * arm + bob                                       # the throwing arm rises
    c.rect(2, ay, 10, 18, ice)
    c.rect(1, ay + 14, 12, 5, dark)                                      # a big fist
    c.rect(48 + lean, 24 + bob, 10, 16, ice)
    c.rect(47 + lean, 37 + bob, 12, 5, dark)
    if arm > 0.45:
        r = 6 * min(1.0, (arm - 0.45) / 0.4)
        c.circle(7, ay - 1, r, H("#f4f9ff"))
        c.circle(5.5, ay - 2.5, r * 0.35, WHITE)


def frost_golem(sheet):
    ink = H("#1c2838")
    f = lambda **kw: frame(60, 64, lambda c: golem_pose(c, **kw), ink)
    idle = [f(bob=wave(8, i, 0.0, 1.5)) for i in range(8)]
    throw = [f(arm=ramp(5, i)) for i in range(5)]
    charge = [f(lean=4, step=wave(8, i, -2.5, 2.5), bob=abs(math.sin(i * math.pi / 4)) * 1.2) for i in range(8)]
    dazed = [f(dazed=i * 2 * math.pi / 8, bob=1.5) for i in range(8)]
    sheet_of(sheet, "frost_golem", [("idle", idle, 8, True), ("throw", throw, 16, False),
                                    ("charge", charge, 20, True), ("dazed", dazed, 10, True)])


# ============================================================================
# Phantom King (64x64): idle, cast, swoop, dazed, hurt
# ============================================================================

def phantom_pose(c, bob=0.0, tilt=0.0, arms=0.0, tail=0.0, dazed=-1.0, flash=False):
    is_dazed = dazed >= 0.0
    body = WHITE if flash else (H("#b9a8e8") if is_dazed else H("#e6e0ff"))
    cape = H("#5a2a7a") if not is_dazed else H("#3e2054")
    lining = H("#a8202a") if not is_dazed else H("#6a1a2a")
    c.poly([(14 + tilt, 22 + bob), (50 + tilt, 22 + bob), (56, 50), (40, 62), (26, 58), (8, 50)], cape)
    c.poly([(16 + tilt, 24 + bob), (24 + tilt, 24 + bob), (14, 50), (8, 50)], lining)
    c.poly([(18 + tilt, 24 + bob), (46 + tilt, 24 + bob), (48, 46), (34, 58), (16, 46)], body)
    for j, x in enumerate((18, 26, 34, 42)):                              # the ragged tail, rippling
        c.poly([(x - 3, 46), (x + 1, 54 + 3 * (0.5 + 0.5 * math.sin(tail + j * 1.4))), (x + 4, 46)], body)
    if not flash:
        for y in (32, 38):                                                # wisps across the body
            c.fline(20 + tilt * 0.6, y + bob, 44 + tilt * 0.6, y + 2 + bob, S(body, 0.8))
    hx, hy = 32 + tilt, 20 + bob
    c.ellipse(hx, hy, 15, 13, body)
    c.ellipse(hx - 6, hy - 6, 5, 3, S(body, 1.1) if not flash else body)
    if is_dazed:
        for ex in (24, 36):
            c.line(ex + tilt, 17 + bob, ex + 4 + tilt, 21 + bob, H("#1a1a2a"))
            c.line(ex + 4 + tilt, 17 + bob, ex + tilt, 21 + bob, H("#1a1a2a"))
        stars(c, hx, 2, 13, 3, dazed)
    else:
        for ex in (hx - 6, hx + 6):
            c.ellipse(ex, hy - 1, 3, 4, H("#1a1a2a"))
            c.circle(ex, hy - 1, 1.3, H("#ff3a6a"))
            c.fpx(ex - 0.5, hy - 1.5, H("#ffd0dc"))
        c.poly([(hx - 7, hy + 6), (hx + 7, hy + 6), (hx, hy + 11)], H("#1a1a2a"))
        for x in (-5, -1, 3):
            c.poly([(hx + x, hy + 6), (hx + x + 1, hy + 8), (hx + x + 2, hy + 6)], WHITE)
    cy = 6 + bob + (3 if is_dazed else 0)
    cx = 22 + tilt + (4 if is_dazed else 0)
    gold = H("#f2b632")
    c.rect(cx, cy + 3, 20, 5, gold)
    c.rect(cx, cy + 7, 20, 1, S(gold, 0.7))
    for x in (cx, cx + 8, cx + 16):
        c.poly([(x, cy + 4), (x + 2, cy - 3), (x + 4, cy + 4)], gold)
    c.circle(cx + 10, cy + 5, 1.6, H("#8a2ae2"))
    c.fpx(cx + 9.5, cy + 4.5, WHITE)
    # arms: down at the sides (0) to raised high, orbs of magic growing (1)
    ay0 = 34 + bob
    for side in (-1, 1):
        x = 32 + side * (20 + 2 * arms) + tilt * (1 - arms)
        y = ay0 + (14 - ay0) * arms
        c.ellipse(x, y, 5, 4, body)
        if arms > 0.5:
            r = 3 * (arms - 0.5) * 2
            c.circle(x + side * 2, y - 8 * arms, r + 0.6, H("#6a3ab0"))
            c.circle(x + side * 2, y - 8 * arms, r, H("#b48cff"))
            c.fpx(x + side * 2 - 0.5, y - 8 * arms - 0.5, WHITE)


def phantom_king(sheet):
    ink = H("#1e1030")
    f = lambda **kw: frame(64, 64, lambda c: phantom_pose(c, **kw), ink)
    idle = [f(bob=wave(10, i, 0.0, 2.5), tail=i * 2 * math.pi / 10) for i in range(10)]
    cast = [f(arms=ramp(5, i), bob=1.0 - ramp(5, i), tail=i * 0.8) for i in range(5)]
    swoop = [f(tilt=ramp(4, i, 0, 6), tail=i * 1.2) for i in range(4)]
    dazed = [f(dazed=i * 2 * math.pi / 8, bob=2, tail=i * 0.6) for i in range(8)]
    hurt = [f(flash=fl, bob=b) for fl, b in ((True, 0), (False, 1), (True, 2), (True, 1))]
    sheet_of(sheet, "phantom_king", [("idle", idle, 14, True), ("cast", cast, 16, False), ("swoop", swoop, 18, False),
                                     ("dazed", dazed, 10, True), ("hurt", hurt, 16, False)])


# ============================================================================
# Skeleton King (48x56): walk, throw, pile, rise, hurt
# ============================================================================

def skel_pose(c, step=0.0, arm=0.0, crouch=0.0, flash=False, bob=0.0):
    bone = WHITE if flash else H("#ece6d4")
    dark, ink, gold, robe = H("#b9b09a"), H("#2a2230"), H("#f2b632"), H("#5a2a7a")
    y0 = crouch + bob
    c.poly([(12, 54), (16, 26 + y0), (32, 26 + y0), (36, 54)], robe)
    c.poly([(14, 54), (17, 40 + y0 * 0.5), (31, 40 + y0 * 0.5), (34, 54)], S(robe, 0.8))     # the robe's folds
    c.rect(16, 26 + y0, 16, 3, gold)
    for x in (18, 22, 26, 30):
        c.fpx(x, 27 + y0, H("#d8323c"))                                  # gems on the collar
    for x, s in ((16, 1), (30, -1)):
        c.line(x + 2, 46, x + 2 + step * s * 1.6, 55, bone)              # legs
        c.rect(x + 1 + step * s * 1.6, 54, 4, 2, dark)                   # bony feet
    for y in (30, 34, 38):
        c.rect(19, y + y0, 10, 2, bone)                                  # ribs
        c.fline(19, y + 2 + y0, 29, y + 2 + y0, dark)
    c.line(24, 28 + y0, 24, 44, bone)
    # the throwing arm: from hanging (0) to raised high with a bone (1)
    hx, hy = 30, 30 + y0
    ex = 36 + (38 - 36) * arm
    ey = 42 + step * 0.5 + (16 - 42) * arm
    c.line(hx, hy, ex, ey, bone)
    if arm > 0.5:
        c.line(ex - 2, ey - 2 * arm, ex + 4, ey - 6 * arm, bone)
        c.circle(ex + 4, ey - 6 * arm, 1.4, bone)
    c.line(18, 30 + y0, 8, 34 + bob * 0.5, bone)                         # the scepter arm
    c.line(8, 22 + bob * 0.5, 8, 46 + bob * 0.5, gold)
    c.circle(8, 20 + bob * 0.5, 3, bone)
    c.fpx(7, 19.5 + bob * 0.5, ink)
    c.fpx(9, 19.5 + bob * 0.5, ink)
    c.circle(24, 16 + y0, 8, bone)                                       # skull
    c.rect(19, 20 + y0, 10, 3, dark)
    for x in (20, 22, 24, 26):
        c.fline(x, 20 + y0, x, 23 + y0, ink)                             # teeth
    c.rect(18, 13 + y0, 4, 4, ink)
    c.rect(26, 13 + y0, 4, 4, ink)
    c.rect(19, 14 + y0, 1.5, 1.5, H("#ff3a3a"))
    c.rect(27, 14 + y0, 1.5, 1.5, H("#ff3a3a"))
    c.fpx(19, 14 + y0, H("#ffc0a0"))
    c.fpx(27, 14 + y0, H("#ffc0a0"))
    c.fline(21, 9 + y0, 23, 12 + y0, dark)                               # a crack in the skull
    c.rect(16, 4 + y0, 16, 5, gold)
    c.rect(16, 8 + y0, 16, 1, S(gold, 0.7))
    for x in (16, 22, 28):
        c.poly([(x, 5 + y0), (x + 2, -1 + y0), (x + 4, 5 + y0)], gold)
    c.px(24, 6 + y0, H("#d8323c"))


def skel_pile(c, shake=0.0):
    bone, ink, gold, robe = H("#ece6d4"), H("#2a2230"), H("#f2b632"), H("#5a2a7a")
    for x0, y0, x1, y1 in ((6, 54, 30, 48), (16, 46, 42, 54), (10, 50, 38, 51), (20, 52, 44, 47)):
        c.line(x0 + shake, y0, x1 + shake, y1, bone)
    c.poly([(8, 56), (16, 48), (34, 48), (42, 56)], robe)
    c.circle(24 + shake, 40, 7, bone)
    c.rect(20 + shake, 38, 2, 3, ink)
    c.rect(26 + shake, 38, 2, 3, ink)
    c.rect(17 + shake, 30, 14, 4, gold)
    for x in (17, 23, 29):
        c.poly([(x + shake, 31), (x + 1 + shake, 26), (x + 2 + shake, 31)], gold)


def skeleton_king(sheet):
    ink = H("#2a2230")
    f = lambda **kw: frame(48, 56, lambda c: skel_pose(c, **kw), ink)
    walk = [f(step=math.sin(i * 2 * math.pi / 10), bob=abs(math.sin(i * 2 * math.pi / 10)) * -1.0) for i in range(10)]
    throw = [f(arm=ramp(5, i)) for i in range(5)]
    pile = [frame(48, 56, lambda c, s=s: skel_pile(c, s), ink) for s in (0.0, 0.6, -0.6, 0.0)]
    rise = [f(crouch=cr) for cr in (12, 9, 6, 3, 1)]
    hurt = [f(flash=fl, crouch=cr) for fl, cr in ((True, 2), (False, 1), (True, 1), (True, 0))]
    sheet_of(sheet, "skeleton_king", [("walk", walk, 18, True), ("throw", throw, 16, False), ("pile", pile, 14, False),
                                      ("rise", rise, 14, False), ("hurt", hurt, 16, False)])


# ============================================================================
# El Toro (64x46): walk, paw, charge, dazed, hurt
# ============================================================================

def bull_pose(c, step=0.0, low=0.0, scrape=0.0, dust=-1.0, dazed=-1.0, flash=False, bob=0.0):
    hide, dark, horn, nose = H("#6a3a22"), H("#4a2414"), H("#f0e6c8"), H("#d89a8a")
    ink = H("#1a0e08")
    hd = WHITE if flash else hide
    for lx, ph in ((14, 0), (22, 1), (42, 0), (50, 1)):
        off = step if ph else -step
        if lx == 14:
            off += scrape                                                # a front hoof scraping
        c.rect(lx + off, 32 + bob, 5, 11 - bob, dark)
        c.rect(lx + off, 42, 5, 3, H("#2a1a0e"))
        c.fline(lx + off + 2.5, 42, lx + off + 2.5, 45, ink)             # cloven hooves
    c.ellipse(37, 24 + bob, 22, 12, hd)
    c.ellipse(36, 31 + bob, 15, 4, S(hd, 1.18))
    c.ellipse(24, 22 + bob, 9, 10, S(hd, 0.85) if not flash else hd)     # the hump of muscle
    if not flash:
        for x in (30, 38, 46):
            c.fline(x, 16 + bob, x + 3, 30 + bob, S(hide, 0.75))         # muscle lines
    c.line(58, 19 + bob, 62, 29 + bob, dark)
    c.circle(62, 30 + bob, 1.6, dark)
    c.rect(32, 11 + bob, 13, 5, H("#c8a03a"))                             # a rodeo saddle
    c.rect(32, 15 + bob, 13, 1, H("#8a5a32"))
    c.rect(35, 8 + bob, 3, 4, H("#8a5a32"))
    for x in (34, 38, 42):
        c.fpx(x, 13 + bob, H("#f2e6a0"))                                 # studs
    hy = 19 + 8 * low + bob
    c.ellipse(14, hy, 9, 8, hd)
    c.ellipse(8, hy + 5, 6, 4, nose if not flash else WHITE)
    c.rect(4.5, hy + 3.5, 1.5, 1.5, ink)
    c.rect(8.5, hy + 3.5, 1.5, 1.5, ink)
    c.circle(7, hy + 8, 1.4, H("#f2b632"))                               # nose ring
    c.poly([(9, hy - 5), (2, hy - 13), (6, hy - 3)], horn)
    c.poly([(17, hy - 6), (23, hy - 14), (20, hy - 3)], horn)
    c.fline(4, hy - 10, 6, hy - 6, S(horn, 0.75))                        # horn ridges
    c.fline(20, hy - 11, 19, hy - 7, S(horn, 0.75))
    if dazed >= 0.0:
        c.line(10, hy - 3, 13, hy, ink)
        c.line(13, hy - 3, 10, hy, ink)
        stars(c, 14, 4, 12, 3, dazed)
    else:
        angry = low > 0.3
        c.rect(10, hy - 2, 3, 2, H("#ff3a3a") if angry else ink)
        if angry:
            c.fpx(10.5, hy - 1.5, H("#ffe0a0"))
        c.line(9, hy - 4, 14, hy - 3, ink)
    if low > 0.5 and dazed < 0.0:                                        # steam from the nostrils
        for i in range(2):
            c.circle(1 - i * 2 - (dust if dust > 0 else 0) * 0.8, hy + 3 - i, 1.2 - i * 0.3, H("#e8e8f0"))
    if dust >= 0.0:
        for i, (x, y) in enumerate(((60, 43), (55, 44), (63, 41))):
            r = 2 + 1.5 * (0.5 + 0.5 * math.sin(dust + i * 2.1))
            c.ellipse(x + dust * 0.6, y, r * 1.3, r * 0.7, H("#d8b48a"))


def el_toro(sheet):
    ink = H("#1a0e08")
    f = lambda **kw: frame(64, 46, lambda c: bull_pose(c, **kw), ink)
    walk = [f(step=2 * math.sin(i * 2 * math.pi / 8), bob=abs(math.sin(i * 2 * math.pi / 8)) * -0.8) for i in range(8)]
    paw = [f(low=ramp(3, i)) for i in range(3)] + [f(low=1, scrape=s) for s in (-2, 1, -2, 1)]
    charge = [f(low=1, step=2.5 * math.sin(i * 2 * math.pi / 6), dust=i * 1.0,
                bob=abs(math.sin(i * 2 * math.pi / 6)) * -1.2) for i in range(6)]
    dazed = [f(dazed=i * 2 * math.pi / 8) for i in range(8)]
    hurt = [f(flash=fl, low=0.3) for fl in (True, False, True, True)]
    sheet_of(sheet, "el_toro", [("walk", walk, 18, True), ("paw", paw, 12, False), ("charge", charge, 18, True),
                                ("dazed", dazed, 10, True), ("hurt", hurt, 16, False)])


# ============================================================================
# Captain Cannonbeard (40x58): walk, fire, hatless, hurt, jump
# ============================================================================

def captain_pose(c, step=0.0, tuck=0.0, aim=0.0, bang=False, dazed=-1.0, flash=False, bob=0.0):
    skin, beard, pants, boot = H("#e8b48a"), H("#2a1a12"), H("#3a3a5a"), H("#1a1a22")
    gold, hat = H("#f2b632"), H("#1a1a22")
    coat = WHITE if flash else H("#a8202a")
    ly = 40 - 2 * tuck
    short = 4 * tuck
    c.rect(13 - step, ly + bob, 6, 14 - short, pants)
    c.rect(12 - step, ly + 10 - short + bob, 8, 6, boot)
    c.fline(12 - step, ly + 11 - short + bob, 20 - step, ly + 11 - short + bob, S(boot, 1.6))  # boot cuff
    c.rect(24 + step, ly + bob, 3, 16 - short, H("#8a5a32"))              # peg leg
    c.rect(23.5 + step, ly + 14 - short + bob, 4, 2, S(H("#8a5a32"), 0.7))
    c.poly([(9, 46 + bob), (12, 22 + bob), (28, 22 + bob), (31, 46 + bob)], coat)
    c.poly([(9, 46 + bob), (11, 34 + bob), (14, 46 + bob)], S(coat, 0.75))  # coat tails
    c.poly([(31, 46 + bob), (29, 34 + bob), (26, 46 + bob)], S(coat, 0.75))
    for y in (26, 30, 38, 42):
        c.px(15, y + bob, gold)
        c.px(25, y + bob, gold)
    c.rect(11, 34 + bob, 18, 3, H("#3a2414"))
    c.rect(18, 34 + bob, 4, 3, gold)
    c.fpx(19.5, 35 + bob, H("#3a2414"))
    for x in (8, 25):                                                     # epaulettes, fringed
        c.rect(x, 21 + bob, 7, 3, gold)
        for j in range(4):
            c.fline(x + 1 + j * 1.6, 24 + bob, x + 1 + j * 1.6, 25.5 + bob, S(gold, 0.75))
    c.circle(20, 15 + bob, 7, skin)
    c.ellipse(20, 22 + bob, 8, 6, beard)
    c.poly([(13, 22 + bob), (20, 32 + bob), (27, 22 + bob)], beard)
    for x in (16, 20, 24):
        c.fline(x, 24 + bob, x + 0.5, 30 + bob, S(beard, 1.6))           # beard braids
    c.rect(17, 19 + bob, 6, 1, H("#5a1a1a"))
    c.px(16, 13 + bob, H("#1a1a1a"))
    c.fpx(16.5, 13.5 + bob, H("#ff5a3a"))
    c.rect(22, 11 + bob, 3, 3, H("#1a1a1a"))                              # eye patch
    c.line(13, 9 + bob, 27, 13 + bob, H("#1a1a1a"))
    c.line(31, 28 + bob, 35, 36 + bob, coat)
    c.line(35, 36 + bob, 36, 40 + bob, H("#c8ccd8"))                      # hook hand
    c.line(36, 40 + bob, 34, 42 + bob, H("#c8ccd8"))
    if dazed >= 0.0:
        c.ellipse(20, 9 + bob, 6, 3, skin)
        c.fline(17, 8 + bob, 23, 8 + bob, S(skin, 0.8))                  # a bald pate
        stars(c, 20, 2 + bob, 12, 3, dazed)
    else:
        c.poly([(4, 9 + bob), (20, 1 + bob), (36, 9 + bob), (20, 7 + bob)], hat)
        c.rect(10, 4 + bob, 20, 5, hat)
        c.line(4, 9 + bob, 36, 9 + bob, gold)
        c.circle(20, 5 + bob, 1.8, H("#f0e6c8"))
        c.fpx(19.5, 4.5 + bob, H("#1a1a1a"))
        c.fpx(20.5, 4.5 + bob, H("#1a1a1a"))
    if aim > 0.0:                                                         # the hand cannon swings up
        ay = 34 + (25 - 34) * aim + bob
        c.rect(2 + (1 - aim) * 4, ay, 12, 5, H("#3a3a42"))
        c.rect(2 + (1 - aim) * 4, ay, 12, 1, H("#6a6a78"))
        c.rect(10, ay + 1, 5, 3, skin)
        if bang:
            c.circle(1, ay + 2, 3.2, H("#ff8a1a"))
            c.circle(1, ay + 2, 2.0, H("#ffe14d"))
    else:
        c.line(9, 24 + bob, 6, 34 + bob, coat)
        c.rect(5, 34 + bob, 3, 3, skin)


def captain(sheet):
    ink = H("#140808")
    f = lambda **kw: frame(40, 58, lambda c: captain_pose(c, **kw), ink)
    walk = [f(step=math.sin(i * 2 * math.pi / 8), bob=abs(math.sin(i * 2 * math.pi / 8)) * -1.0) for i in range(8)]
    fire = [f(aim=ramp(3, i)) for i in range(3)] + [f(aim=1, bang=True), f(aim=1)]
    hatless = [f(dazed=i * 2 * math.pi / 8, bob=1) for i in range(8)]
    hurt = [f(flash=fl) for fl in (True, False, True, True)]
    jump = [f(tuck=ramp(4, i)) for i in range(4)]
    sheet_of(sheet, "captain", [("walk", walk, 18, True), ("fire", fire, 16, False), ("hatless", hatless, 10, True),
                                ("hurt", hurt, 16, False), ("jump", jump, 16, False)])


# ============================================================================
# The Pharaoh (44x62): float, cast, hurt
# ============================================================================

def pharaoh_pose(c, wave_x=0.0, bob=0.0, cast=0.0, flash=False):
    gold, blue, skin = H("#f2b632"), H("#2a4aa8"), H("#c8925a")
    robe = WHITE if flash else H("#f0ead8")
    w = wave_x
    c.poly([(12, 28 + bob), (32, 28 + bob), (36 + w, 58), (28, 61 - w * 0.5), (22, 57), (16, 61 + w * 0.5), (8 + w, 58)], robe)
    c.rect(20, 30 + bob, 4, 27, H("#d8cdb8"))
    if not flash:
        for x in (14, 30):
            c.fline(x, 32 + bob, x + w * 0.8, 56, S(robe, 0.8))           # robe folds
        for x in range(10, 36, 4):                                        # a hieroglyph hem
            c.rect(x + w * 0.5, 54, 2, 1.5, blue)
    c.ellipse(22, 30 + bob, 12, 5, gold)
    c.ellipse(22, 30 + bob, 9, 3, blue)
    c.ellipse(22, 29 + bob, 6, 2, gold)
    c.poly([(8, 24 + bob), (12, 4 + bob), (32, 4 + bob), (36, 24 + bob), (30, 27 + bob), (14, 27 + bob)], gold)
    for y in range(7, 25, 3):
        c.line(9, y + bob, 35, y + bob, blue)
    c.ellipse(22, 16 + bob, 7, 8, skin)
    c.fline(16, 18 + bob, 28, 18 + bob, S(skin, 0.85))
    c.rect(16, 13 + bob, 5, 1.5, H("#1a1a1a"))                            # kohl-lined eyes
    c.rect(23, 13 + bob, 5, 1.5, H("#1a1a1a"))
    eye = H("#5affff") if cast > 0.3 else H("#1a1a1a")
    c.rect(17.5, 14.5 + bob, 1.5, 1.5, eye)
    c.rect(24.5, 14.5 + bob, 1.5, 1.5, eye)
    if cast > 0.3:
        c.fpx(18, 15 + bob, WHITE)
        c.fpx(25, 15 + bob, WHITE)
    c.rect(21, 18 + bob, 2, 2, S(skin, 0.8))
    c.rect(20, 23 + bob, 4, 7, gold)
    for y in (25, 28):
        c.rect(20, y + bob, 4, 1, blue)
    c.rect(21, 4 + bob, 2, 4, gold)
    c.circle(22, 4 + bob, 1.6, H("#2a8a7a"))                              # the cobra on the crown
    c.fpx(21.5, 3.5 + bob, H("#ff3a3a"))
    if cast > 0.0:
        for side in (-1, 1):
            hx = 22 + side * (8 + 10 * cast)
            hy = 32 + (18 - 32) * cast + bob
            c.line(22 + side * 10, 32 + bob, hx, hy, skin)
            r = 3.2 * cast
            c.circle(hx, hy - 3, r + 1.2, H("#ff9a1a"))
            c.circle(hx, hy - 3, r, H("#ffe14d"))
            c.fpx(hx - 0.5, hy - 3.5, WHITE)
    else:
        c.line(14, 34 + bob, 30, 41 + bob, gold)                          # crook and flail, crossed
        c.line(30, 34 + bob, 14, 41 + bob, blue)
        c.circle(13, 33 + bob, 1.8, gold)
        c.circle(31, 33 + bob, 1.8, blue)


def pharaoh(sheet):
    ink = H("#1e1206")
    f = lambda **kw: frame(44, 62, lambda c: pharaoh_pose(c, **kw), ink)
    floating = [f(wave_x=math.sin(i * 2 * math.pi / 10), bob=wave(10, i, 0, 1.5, 1.0)) for i in range(10)]
    cast = [f(cast=ramp(5, i), bob=-ramp(5, i)) for i in range(5)]
    hurt = [f(flash=fl) for fl in (True, False, True, True)]
    sheet_of(sheet, "pharaoh", [("float", floating, 12, True), ("cast", cast, 16, False), ("hurt", hurt, 16, False)])


# ============================================================================
# The Zorb Mothership (80x42): fly, beam, hurt
# ============================================================================

def ufo_pose(c, lights=0.0, bob=0.0, hatch=0.0, flash=False):
    hull = WHITE if flash else H("#9aa8c8")
    c.ellipse(40, 15, 16, 12, H("#8affc8"))                               # the dome
    c.ellipse(34, 10, 5, 3, H("#d8fff0"))
    c.circle(40, 16 + bob, 6, H("#7ad84a"))                               # the pilot
    c.ellipse(40, 9.5 + bob, 1.4, 3, H("#7ad84a"))                        # antenna stalk
    c.circle(40, 6.5 + bob, 1.4, H("#ff5ad8"))
    if flash:
        for x in (35, 41):
            c.line(x, 13 + bob, x + 4, 17 + bob, H("#1a1a1a"))
            c.line(x + 4, 13 + bob, x, 17 + bob, H("#1a1a1a"))
    else:
        for x in (37, 43):
            c.ellipse(x, 15 + bob, 2, 1.5, H("#1a1a1a"))
            c.fpx(x - 0.5, 14.5 + bob, WHITE)
        c.fline(37, 19 + bob, 43, 19 + bob, H("#2a5a1a"))                 # a thin grin
    c.line(40, 3, 40, 0, H("#c8ccd8"))
    c.ellipse(40, 25, 38, 9, hull)
    c.ellipse(40, 22, 36, 3, S(hull, 1.15))
    c.ellipse(40, 30, 22, 5, H("#5a6a8a"))
    if not flash:
        for x in range(6, 76, 6):                                         # hull plates
            c.fline(x, 23, x - 1, 28, S(hull, 0.75))
    for i in range(8):                                                    # lights chasing round the rim
        x = 8 + i * 9
        glow = 0.5 + 0.5 * math.cos((i - lights) * 2 * math.pi / 4)
        col = H("#ffe14d") if glow > 0.5 else H("#ff5ad8")
        c.circle(x, 26, 1.6 + 0.8 * glow, col)
        if glow > 0.85:
            c.fpx(x - 0.5, 25.5, WHITE)
    if hatch > 0.0:
        c.ellipse(40, 33, 12 * hatch + 1, 4 * hatch + 0.5, H("#e8ffb0"))
        c.ellipse(40, 33, 7 * hatch, 2 * hatch, WHITE)


def mothership(sheet):
    ink = H("#0a0e1a")
    f = lambda **kw: frame(80, 42, lambda c: ufo_pose(c, **kw), ink)
    fly = [f(lights=i * 4 / 8 * 2, bob=wave(8, i, 0, 1)) for i in range(8)]
    beam = [f(hatch=ramp(4, i), lights=i) for i in range(4)]
    hurt = [f(flash=fl) for fl in (True, False, True, True)]
    sheet_of(sheet, "mothership", [("fly", fly, 12, True), ("beam", beam, 14, False), ("hurt", hurt, 16, False)])


# ============================================================================
# The Sky Dragon (176x80 plan, double size): fly, breath, hurt
# ============================================================================

def dragon_pose(c, flap=30.0, jaw=0.0, flame=0.0, flash=False):
    """Facing right, belly at the bottom. The flat back (plan x 40-136, top at
    y 32) is where players stand: keep it clear."""
    hide, hide_d = H("#c8323c"), H("#8e1f2f")
    belly, belly_d = H("#f2b36b"), H("#d98a45")
    wing, wing_d = H("#6e1a3a"), H("#4a0f28")
    bone = H("#f4ead2")
    body = WHITE if flash else hide
    dark = H("#ffd0d0") if flash else hide_d
    c.poly([(98, 36), (66, flap + 6), (38, flap + 2), (30, flap + 14), (52, 34)], S(wing_d, 0.85))   # far wing
    c.poly([(46, 46), (24, 50), (8, 58), (2, 66), (10, 64), (28, 58), (48, 56)], dark)               # tail
    c.poly([(2, 66), (-2, 58), (8, 56), (12, 64)], dark)
    c.poly([(0, 62), (6, 52), (12, 60)], bone)
    for x in (14, 24, 34):
        c.poly([(x, 51 + (34 - x) * 0.2), (x + 2, 47 + (34 - x) * 0.2), (x + 4, 51 + (34 - x) * 0.2)], bone)  # tail spikes
    c.ellipse(88, 52, 52, 20, body)
    c.rect(40, 32, 97, 10, body)                                          # the flat back (standing room)
    c.ellipse(90, 60, 40, 11, belly if not flash else WHITE)
    for x in range(56, 126, 9):                                           # belly plates
        c.line(x, 52, x - 2, 70, belly_d)
    c.rect(42, 32, 93, 3, S(body, 1.18))
    for x in range(46, 134, 8):
        c.rect(x, 32, 1, 3, dark)
    if not flash:
        for x in range(50, 128, 6):                                       # scales along the flank
            for y in (40, 46):
                c.fline(x + (y % 12) * 0.25, y, x + 2 + (y % 12) * 0.25, y + 2, dark)
    for lx in (62, 110):                                                  # legs, tucked up
        c.ellipse(lx, 70, 8, 6, dark)
        for j in range(3):
            c.poly([(lx - 6 + j * 5, 74), (lx - 5 + j * 5, 79), (lx - 3 + j * 5, 74)], bone)
    c.poly([(122, 52), (128, 36), (146, 20), (156, 26), (142, 42), (136, 58)], body)                # neck
    for j in range(4):
        x, y = 132 + j * 6, 34 - j * 4
        c.poly([(x, y), (x + 1, y - 5), (x + 4, y - 1)], bone)
    c.ellipse(156, 22, 14, 10, body)
    c.poly([(160, 16), (176, 20), (176, 26), (162, 28)], body)             # snout
    c.poly([(150, 28), (174, 28 + jaw), (172, 32 + jaw), (150, 32)], dark)  # jaw
    for x in (164, 168, 172):                                              # teeth
        c.poly([(x, 26), (x + 1, 28.5), (x + 2, 26)], bone)
        if jaw > 2:
            c.poly([(x - 1, 28 + jaw * (x - 150) / 24), (x, 26 + jaw * (x - 150) / 24), (x + 1, 28 + jaw * (x - 150) / 24)], bone)
    if jaw > 2:
        c.poly([(162, 28), (176, 26), (176, 30 + jaw), (162, 31)], H("#ff6a1a"))
        r = 3 + flame
        c.circle(174, 28 + jaw / 2, r + 1.5, H("#ff6a1a"))
        c.circle(174, 28 + jaw / 2, r, H("#ffe14d"))
        c.circle(174.5, 28 + jaw / 2, r * 0.4, WHITE)
    c.px(173, 19, H("#1a1a1a"))
    c.poly([(148, 14), (138, 2), (146, 6), (154, 12)], bone)               # horns
    c.poly([(156, 13), (154, 0), (160, 6), (160, 13)], bone)
    c.fline(141, 4, 147, 10, S(bone, 0.7))
    c.fline(155.5, 2, 157, 11, S(bone, 0.7))
    if flash:
        c.line(152, 17, 158, 23, H("#1a1a1a"))
        c.line(158, 17, 152, 23, H("#1a1a1a"))
    else:
        c.ellipse(155, 19, 4, 3, H("#ffe14d"))
        c.rect(156, 17, 1, 5, H("#1a1a1a"))
        c.fpx(154, 18, WHITE)
        c.line(150, 14, 160, 16, dark)
    c.poly([(110, 40), (84, flap + 10), (54, flap + 4), (44, flap + 18), (64, 38)], wing)          # near wing
    for j in range(3):
        c.line(110, 40, 54 + j * 12, flap + 6 + j * 3, wing_d)
    if not flash:
        for j in range(2):                                                # membrane veins
            c.fline(110, 40, 60 + j * 12, flap + 12 + j * 4, S(wing, 1.3))
    c.circle(110, 40, 3, dark)
    c.poly([(42, flap + 17), (40, flap + 23), (46, flap + 19)], bone)     # the wing's claw


def sky_dragon(sheet):
    ink = H("#2a0a14")
    f = lambda **kw: frame(176, 80, lambda c: dragon_pose(c, **kw), ink, K * 2)
    fly = [f(flap=wave(12, i, 4, 52, math.pi)) for i in range(12)]          # the tip: up (4) to down (52) and back
    breath = [f(flap=wave(6, i, 14, 26), jaw=6, flame=wave(6, i, 0, 2.5)) for i in range(6)]
    hurt = [f(flash=True, flap=30), f(flash=False, flap=28)]
    sheet_of(sheet, "sky_dragon", [("fly", fly, 22, True), ("breath", breath, 14, True), ("hurt", hurt, 14, False)])


# ============================================================================
# King Clucksworth (88x96, faces LEFT): an overly big rooster king. strut, peck, flap, slam, lay, dazed, hurt
# ============================================================================

def chicken_pose(c, step=0.0, peck=0.0, flap=0.0, squash=0.0, lay=0.0, dazed=-1.0, flash=False, bob=0.0):
    white, white_d, gold = H("#f6f1e4"), H("#d8cdb6"), H("#e8b83a")
    leg, comb, cape, cape_d = H("#f0a03a"), H("#e8343a"), H("#b8243a"), H("#7a1426")
    ink = H("#2a1a12")
    sq = squash * 8
    by = 54 + bob + sq * 0.6                       # the body's middle
    body = WHITE if flash else white
    # legs (thick, scaly, three toes)
    for lx, ph in ((36, 1), (52, -1)):
        off = step * ph
        top = by + 14
        c.rect(lx - 3 + off * 0.4, top, 6, 92 - top - 4, S(leg, 0.9) if ph < 0 else leg)
        for y in range(int(top) + 3, 88, 4):
            c.fline(lx - 3 + off * 0.4, y, lx + 2 + off * 0.4, y, S(leg, 0.75))       # scales
        for tx in (-7, 0, 6):
            c.poly([(lx + off, 87), (lx + off + tx - 2, 93), (lx + off + tx + 2, 93)], leg)
        c.poly([(lx + off + 3, 82), (lx + off + 9, 84), (lx + off + 4, 86)], S(leg, 0.8))  # the spur
    # tail: a tall fan of feathers, gold-tipped
    for i, (tx, ty) in enumerate(((70, 10), (78, 14), (84, 22), (86, 32), (82, 42))):
        tip = (tx + flap * 2, ty - flap * 3 + sq)
        c.poly([(62, by - 6), tip, (tip[0] + 6, tip[1] + 6), (66, by + 2)], body if i % 2 == 0 else S(body, 0.92))
        c.circle(tip[0] + 3, tip[1] + 3, 3, gold)
    # the royal cape down its back (ermine trim)
    c.poly([(26, by - 22), (64, by - 18 + sq), (70, by + 16), (40, by + 20)], cape_d if not flash else WHITE)
    c.poly([(28, by - 22), (62, by - 18 + sq), (66, by + 12), (38, by + 16)], cape if not flash else WHITE)
    c.rect(26, by - 26 + sq * 0.3, 30, 6, H("#fbf8ee"))
    for x in range(28, 56, 6):
        c.fpx(x, by - 24 + sq * 0.3, ink)                                             # ermine spots
    # body: a big round chest
    c.ellipse(44, by, 30, 24 - sq, body)
    c.ellipse(42, by + 10 - sq * 0.5, 22, 12 - sq * 0.5, white_d if not flash else WHITE)
    for x in (30, 38, 46):
        c.fline(x, by + 2, x - 3, by + 9, S(white_d, 0.85))                           # breast feathers
    # the near wing (flaps up)
    wy = by - 4 - flap * 14
    c.poly([(40, by - 8), (66, wy - 6), (72, wy + 6), (60, by + 12), (42, by + 10)], white_d if not flash else WHITE)
    for k in range(3):
        c.fline(48 + k * 7, by + 8, 64 + k * 3, wy + k * 3, S(white_d, 0.8))           # flight feathers
    # an egg on the way (laying)
    if lay > 0.0:
        c.ellipse(58, 86 - lay * 4, 7, 9, H("#f4e6c8"))
        c.ellipse(56, 83 - lay * 4, 2, 3, H("#ffffff"))
    # neck and head (pecks forward and down)
    hx, hy = 20 - peck * 10, 26 + peck * 18 + bob + sq
    c.poly([(30, by - 16), (hx + 8, hy + 6), (hx + 14, hy + 12), (40, by - 10)], body)
    c.circle(hx + 4, hy, 13, body)
    # comb, and the crown on it
    for i, (cx, cy) in enumerate(((hx - 2, hy - 12), (hx + 4, hy - 15), (hx + 10, hy - 12))):
        c.circle(cx, cy, 4.2 - i * 0.4, comb if not flash else WHITE)
    c.rect(hx - 4, hy - 22, 16, 5, gold)
    for px in (hx - 4, hx + 2, hx + 8):
        c.poly([(px, hy - 22), (px + 2, hy - 28), (px + 4, hy - 22)], gold)
    c.circle(hx + 4, hy - 20, 1.6, H("#3a9ad0"))
    # beak, wattle, eye
    c.poly([(hx - 8, hy), (hx - 20, hy + 3), (hx - 8, hy + 6)], leg)
    c.poly([(hx - 8, hy + 4), (hx - 16, hy + 4), (hx - 8, hy + 6)], S(leg, 0.75))
    c.ellipse(hx - 5, hy + 11, 3.5, 5, comb if not flash else WHITE)
    if dazed >= 0.0:
        c.line(hx - 4, hy - 4, hx, hy, ink)
        c.line(hx, hy - 4, hx - 4, hy, ink)
        stars(c, hx + 4, hy - 30, 12, 3, dazed)
    else:
        c.circle(hx - 2, hy - 2, 3.2, H("#fff6d0"))
        c.circle(hx - 3, hy - 2, 1.8, ink)
        c.line(hx - 7, hy - 7, hx + 2, hy - 5, ink)                                   # an angry brow


def king_chicken(sheet):
    ink = H("#2a1a12")
    f = lambda **kw: frame(88, 96, lambda c: chicken_pose(c, **kw), ink)
    strut = [f(step=3 * math.sin(i * 2 * math.pi / 8), peck=0.15 * max(0.0, math.sin(i * 2 * math.pi / 8)),
               bob=abs(math.sin(i * 2 * math.pi / 8)) * -1.2) for i in range(8)]
    peck = [f(step=4 * math.sin(i * 2 * math.pi / 6), peck=0.5 + 0.5 * abs(math.sin(i * 2 * math.pi / 6)),
              bob=abs(math.sin(i * 2 * math.pi / 6)) * -1.5) for i in range(6)]
    flap = [f(flap=wave(6, i, 0.0, 1.0), bob=-wave(6, i, 0.0, 2.0)) for i in range(6)]
    slam = [f(squash=s) for s in (1.0, 0.6, 0.2)]
    lay = [f(lay=ramp(4, i), squash=0.3 * ramp(4, i)) for i in range(4)]
    dazed = [f(dazed=i * 2 * math.pi / 8, squash=0.2) for i in range(8)]
    hurt = [f(flash=fl, flap=0.3) for fl in (True, False, True, True)]
    sheet_of(sheet, "king_chicken", [("strut", strut, 14, True), ("peck", peck, 18, True), ("flap", flap, 16, True),
                                     ("slam", slam, 12, False), ("lay", lay, 8, False), ("dazed", dazed, 10, True),
                                     ("hurt", hurt, 16, False)])


def build(sheet, canvas_cls, hexc, shade):
    global C, H, S, WHITE
    C, H, S = canvas_cls, hexc, shade
    WHITE = H("#ffffff")
    blob_king(sheet)
    frost_golem(sheet)
    phantom_king(sheet)
    skeleton_king(sheet)
    el_toro(sheet)
    captain(sheet)
    pharaoh(sheet)
    mothership(sheet)
    sky_dragon(sheet)
    king_chicken(sheet)
