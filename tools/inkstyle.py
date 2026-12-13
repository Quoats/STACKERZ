"""Ink style: hand-inked, "cute but sinister" sprites drawn by script.

The look (see Desktop/CultOfLambArtStyle/README.md for the reference study):
  - wobbly hand-drawn shapes, never perfect geometry
  - thick plum-black ink silhouette, heavier along the bottom; thinner inner lines
  - flat fills + ONE cel-shade step hue-shifted toward purple (never just darker)
  - a halftone dot band where light meets shadow, a warm rim light on the lit side
  - cute proportions + exactly one red "cursed brand" accent per enemy

Coordinates are in the old sprite grid's units (the native pixels make_sprites.py
draws in), so a 20x20 walker stays 20x20. Everything is drawn at K px per unit and
scaled down to OUT_K px per unit. OUT_K = 2 = make_sprites.SCALE, so the sheet is
exactly the old sheet's size and is 1:1 on screen at zoom 1 (ZOOM_MAX), smooth and
anti-aliased instead of blocky. Show it with a linear texture filter.

    s = Sprite(20, 20)
    body = s.blob(10, 12, 8, 7, seed=3, flat_bottom=18.4)
    s.part(body, PAL["slime_green"])
    s.eye(7, 11, 1.2, 1.6)
    img = s.image()          # RGBA, (20*OUT_K, 20*OUT_K)
"""
import math
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

K = 8       # internal pixels per display pixel (supersampling)
## Room round every sprite sheet frame's drawing, in units: its sides and its top (feet stay on the bottom
## row). Without it a wing tip, a nose or an outline running to the frame's edge was cut off there.
## make_ink_enemies sets it while it builds the sheets; make_sprites.PAD is the pixel sheets' twin.
PAD = 0


class _Shifted:
    """An ImageDraw that draws everything `ox`, `oy` pixels over (a padded frame's drawing in its place)."""

    def __init__(self, d, ox, oy):
        self._d, self._ox, self._oy = d, ox, oy

    def _xy(self, xy):
        if isinstance(xy, (list, tuple)) and xy and isinstance(xy[0], (list, tuple)):
            return [(p[0] + self._ox, p[1] + self._oy) for p in xy]
        if isinstance(xy, (list, tuple)):
            return [v + (self._ox if i % 2 == 0 else self._oy) for i, v in enumerate(xy)]
        return xy

    def __getattr__(self, name):
        fn = getattr(self._d, name)
        if not callable(fn):
            return fn

        def call(xy=None, *a, **kw):
            if name == "regular_polygon" and isinstance(xy, (list, tuple)) and len(xy) == 2 and isinstance(xy[0], (list, tuple)):
                return fn(((xy[0][0] + self._ox, xy[0][1] + self._oy), xy[1]), *a, **kw)
            return fn(self._xy(xy), *a, **kw)
        return call
OUT_K = 2   # texture pixels per unit; = make_sprites.SCALE so sheets are drop-in sized

# ---------------------------------------------------------------- palette
INK = "#1f1420"          # outline ink: plum-black, never pure #000
SHADOW_HUE = "#3a2244"   # shadows lean toward this purple
LIGHT_HUE = "#fff1c8"    # rim light leans toward warm cream
CURSE_RED = "#d8261e"    # the one sinister accent
GLINT = "#fbf6ea"

PAL = {
    # name: base colour. shade/rim/halftone are derived (see tones()).
    "slime_green": "#86c94f",
    "jelly_blue": "#4f9fdc",
    "jelly_core": "#2c3f8f",
    "moss": "#a8a85a",
    "bark": "#5a3a2c",
    "bone": "#ece4d4",
    "gold": "#f2c84b",
    "teal": "#2bc4a4",
    "royal": "#6e3a8a",
}


def rgb(h):
    if not isinstance(h, str):
        return tuple(h[:3])
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def tones(base):
    """The four tones every material uses, all derived from one base colour."""
    return {
        "base": rgb(base),
        "shade": mix(mix(base, SHADOW_HUE, 0.5), "#000000", 0.08),
        "deep": mix(base, SHADOW_HUE, 0.75),
        "rim": mix(base, LIGHT_HUE, 0.45),
    }


# ---------------------------------------------------------------- masks
def _blank(w, h):
    return Image.new("L", (w, h), 0)


def moved(m, dx, dy):
    """Mask content shifted by (dx, dy) internal px, no wrap-around."""
    out = _blank(*m.size)
    out.paste(m, (round(dx), round(dy)))
    return out


def band(m, dx, dy):
    """The strip of m that disappears when m is slid by (dx, dy): the edge on the opposite side."""
    return ImageChops.subtract(m, moved(m, dx, dy))


def grow(m, r):
    """Round dilation by r internal px (gaussian + threshold, keeps corners soft)."""
    if r <= 0:
        return m
    return m.filter(ImageFilter.GaussianBlur(r / 2)).point(lambda v: 255 if v > 6 else 0)


def shrink(m, r):
    inv = ImageChops.invert(m)
    return ImageChops.invert(grow(inv, r))


def union(*ms):
    out = ms[0]
    for m in ms[1:]:
        out = ImageChops.lighter(out, m)
    return out


def inter(a, b):
    return ImageChops.darker(a, b)


# ---------------------------------------------------------------- sprite
class Sprite:
    def __init__(self, w, h, light=(-1.5, -1.0), outer_ink=0.95, inner_ink=0.55, bottom_ink=0.35,
                 k=K, out_k=OUT_K, u=1.0, flash=False):
        # u = style scale: line widths, halftone and rim are u units wide. The bosses are drawn
        # in screen pixels (1 unit = 1 px, not 2), so they pass u ~1.6: finer than 2 = more detail.
        # flash = the hurt frame: every fill jumps most of the way to white (ink stays).
        self.k, self.out_k, self.u, self.flash = k, out_k, u, flash
        outer_ink, inner_ink, bottom_ink = outer_ink * u, inner_ink * u, bottom_ink * u
        self.pad = PAD
        self.w, self.h = w + 2 * PAD, h + PAD
        self.W, self.H = int(round(self.w * k)), int(round(self.h * k))
        self.ox = self.oy = PAD * k   # (the drawing's coordinates, shifted into the padded frame)
        n = math.hypot(*light)
        self.light = (light[0] / n, light[1] / n)  # unit vector pointing TOWARD the light
        self.outer_ink, self.inner_ink, self.bottom_ink = outer_ink, inner_ink, bottom_ink
        self.ops = []  # ("part", mask, opts) | ("paint", fn)

    # ---- shape builders (return masks) ----
    def mask(self, draw_fn):
        m = _blank(self.W, self.H)
        draw_fn(self._draw(m))
        return m

    def _draw(self, img):
        d = ImageDraw.Draw(img)
        return _Shifted(d, self.ox, self.oy) if self.ox or self.oy else d

    def poly(self, pts):
        return self.mask(lambda d: d.polygon([(x * self.k, y * self.k) for x, y in pts], fill=255))

    def blob(self, cx, cy, rx, ry, seed=0, wobble=0.045, flat_bottom=None, rot=0.0, n=72):
        """Hand-drawn ellipse: radius wobbles with a few low-frequency waves (seeded = stable per frame)."""
        rng = random.Random(seed)
        waves = [(k, rng.uniform(0, math.tau), rng.uniform(0.5, 1.0) / k) for k in (2, 3, 4, 5)]
        pts = []
        for i in range(n):
            t = math.tau * i / n
            r = 1 + wobble * sum(a * math.sin(k * t + p) for k, p, a in waves)
            x, y = math.cos(t) * rx * r, math.sin(t) * ry * r
            x, y = x * math.cos(rot) - y * math.sin(rot), x * math.sin(rot) + y * math.cos(rot)
            y = cy + y
            if flat_bottom is not None:
                y = min(y, flat_bottom)
            pts.append((cx + x, y))
        return self.poly(pts)

    def tube(self, pts, w0, w1=None):
        """Mask of a tapered limb/tail/stalk along a polyline, width w0 -> w1."""
        w1 = w0 if w1 is None else w1
        k = self.k

        def fn(d):
            segs = list(zip(pts, pts[1:]))
            total = sum(math.dist(a, b) for a, b in segs) or 1
            run = 0.0
            for a, b in segs:
                L = math.dist(a, b)
                steps = max(2, int(L * k / 2))
                for i in range(steps + 1):
                    t = i / steps
                    x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                    r = (w0 + (w1 - w0) * ((run + L * t) / total)) * k / 2
                    d.ellipse((x * k - r, y * k - r, x * k + r, y * k + r), fill=255)
                run += L
        return self.mask(fn)

    def spikes(self, cx, cy, r_in, r_out, n, a0=0.0, a1=math.tau, seed=0, jitter=0.15):
        """A ring of triangular spikes (mask) between angles a0..a1."""
        rng = random.Random(seed)
        ms = []
        for i in range(n):
            t = a0 + (a1 - a0) * (i + 0.5) / n
            hw = (a1 - a0) / n * 0.55
            ro = r_out * (1 + rng.uniform(-jitter, jitter))
            ms.append(self.poly([(cx + math.cos(t - hw) * r_in, cy + math.sin(t - hw) * r_in),
                                 (cx + math.cos(t) * ro, cy + math.sin(t) * ro),
                                 (cx + math.cos(t + hw) * r_in, cy + math.sin(t + hw) * r_in)]))
        return union(*ms)

    def teeth(self, x0, x1, y, n, h, down=True, color="#ece4d4"):
        """A row of jagged fangs from x0..x1 hanging from (down) or rising to y."""
        ms = []
        w = (x1 - x0) / n
        for i in range(n):
            a = x0 + i * w
            tip = y + (h if down else -h) * (0.75 + 0.25 * ((i * 7) % 3) / 2)
            ms.append(self.poly([(a + w * 0.08, y), (a + w * 0.5, tip), (a + w * 0.92, y)]))
        self.part(union(*ms), color, shade=False, halftone=False, rim=False, outline=False)

    def drop(self, x, y, w, length, seed=0):
        """A hanging drip (teardrop), top at y."""
        return union(self.blob(x, y + length - w * 0.5, w * 0.5, w * 0.55, seed=seed, wobble=0.02),
                     self.poly([(x - w * 0.42, y), (x + w * 0.42, y), (x + w * 0.3, y + length - w * 0.5),
                                (x - w * 0.3, y + length - w * 0.5)]))

    # ---- layers ----
    def part(self, m, base, shade=True, ink=True, halftone=True, rim=True, depth=0.24, alpha=255, outline=True):
        """A filled material region. depth = shadow band width as a fraction of the part's size."""
        self.ops.append(("part", m, dict(base=base, shade=shade, ink=ink, halftone=halftone, rim=rim,
                                         depth=depth, alpha=alpha, outline=outline)))

    def paint(self, fn):
        """Free drawing on the colour layer, after the parts so far: fn(ImageDraw, self.k)."""
        self.ops.append(("paint", fn))

    # ---- details ----
    def stroke(self, pts, w0, w1=None, color=INK):
        """Ink stroke along a polyline, width tapering w0 -> w1 (display px)."""
        w1 = w0 if w1 is None else w1
        col = rgb(color) + (255,)

        def fn(d, k):
            segs = list(zip(pts, pts[1:]))
            total = sum(math.dist(a, b) for a, b in segs) or 1
            run = 0.0
            for a, b in segs:
                L = math.dist(a, b)
                steps = max(2, int(L * k / 2))
                for i in range(steps + 1):
                    t = i / steps
                    x, y = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
                    r = (w0 + (w1 - w0) * ((run + L * t) / total)) * k / 2
                    d.ellipse((x * k - r, y * k - r, x * k + r, y * k + r), fill=col)
                run += L
        self.paint(fn)

    def eye(self, x, y, rx, ry, glint=True, look=0.0):
        """Bead eye: ink oval + glint. look shifts the glint (-1..1)."""
        col = rgb(INK) + (255,)
        g = rgb(GLINT) + (255,)

        def fn(d, k):
            d.ellipse(((x - rx) * k, (y - ry) * k, (x + rx) * k, (y + ry) * k), fill=col)
            if glint:
                gr = min(rx, ry) * 0.42
                gx, gy = x - rx * 0.32 + look * rx * 0.3, y - ry * 0.38
                d.ellipse(((gx - gr) * k, (gy - gr) * k, (gx + gr) * k, (gy + gr) * k), fill=g)
        self.paint(fn)

    def glow(self, x, y, r, color=CURSE_RED, strength=0.75):
        """Soft coloured light (eyes, fuses, embers): a blurred disc laid over everything so far."""
        self.ops.append(("glow", (x, y, r, rgb(color), strength)))

    def evil_eye(self, x, y, rx, ry, color=CURSE_RED, glow=True, slit=True):
        """Glowing eye: coloured oval, dark slit pupil, light halo. The scary-eye counterpart to eye()."""
        c = rgb(color) + (255,)
        hot = mix(color, "#fff1c8", 0.55) + (255,)
        ink = rgb(INK) + (255,)
        if glow:
            self.glow(x, y, max(rx, ry) * 2.4, color, 0.55)

        def fn(d, k):
            d.ellipse(((x - rx) * k, (y - ry) * k, (x + rx) * k, (y + ry) * k), fill=c)
            d.ellipse(((x - rx * 0.55) * k, (y - ry * 0.6) * k, (x + rx * 0.2) * k, (y - ry * 0.05) * k), fill=hot)
            if slit:
                d.ellipse(((x - rx * 0.2) * k, (y - ry * 0.85) * k, (x + rx * 0.2) * k, (y + ry * 0.85) * k), fill=ink)
        self.paint(fn)

    def x_eye(self, x, y, r, w=0.6):
        self.stroke([(x - r, y - r), (x + r, y + r)], w)
        self.stroke([(x + r, y - r), (x - r, y + r)], w)

    def brand(self, x, y, r, w=0.55):
        """The cursed brand: a small red hand-scratched cross with a dot. One per enemy."""
        self.stroke([(x - r, y - r * 0.9), (x + r * 0.95, y + r)], w, w * 0.6, CURSE_RED)
        self.stroke([(x + r, y - r), (x - r * 0.9, y + r * 0.9)], w, w * 0.6, CURSE_RED)

    def gloss(self, x, y, rx, ry, rot=-0.5):
        """Wet highlight for slimes/jelly (no ink, no shading)."""
        m = self.blob(x, y, rx, ry, seed=99, wobble=0.03, rot=rot)
        self.part(m, GLINT, shade=False, ink=False, halftone=False, rim=False, outline=False)

    # ---- render ----
    def render(self):
        W, H = self.W, self.H
        canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ink = rgb(INK) + (255,)
        lx, ly = self.light

        # 1. outer silhouette ink, heavier on the bottom
        outlined = [o[1] for o in self.ops if o[0] == "part" and o[2]["outline"]]
        if outlined:  # (a sprite of only soft parts, e.g. a smoke puff, has no silhouette to ink)
            sil = union(*outlined)
            outer = grow(sil, self.outer_ink * self.k)
            outer = union(outer, moved(outer, 0, self.bottom_ink * self.k))
            # a ring, not a filled shape: see-through parts (bubbles, ghosts, smoke) must not show ink under them
            canvas.paste(Image.new("RGBA", (W, H), ink), (0, 0), ImageChops.subtract(outer, sil))
        edge = _edge_fade(W, H, self.k * 1.5)  # glows fade out before the frame edge (no square halos)

        for op in self.ops:
            if op[0] == "glow":
                x, y, r, col, st = op[1]
                g = _blank(W, H)
                self._draw(g).ellipse(((x - r * 0.5) * self.k, (y - r * 0.5) * self.k,
                                       (x + r * 0.5) * self.k, (y + r * 0.5) * self.k), fill=255)
                g = g.filter(ImageFilter.GaussianBlur(r * self.k * 0.35)).point(lambda v: int(v * st))
                g = ImageChops.multiply(g, edge)
                layer = Image.new("RGBA", (W, H), col + (0,))
                layer.putalpha(g)
                canvas.alpha_composite(layer)
                continue
            if op[0] == "paint":
                layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
                op[1](self._draw(layer), self.k)
                canvas.alpha_composite(layer)
                continue
            _, m, o = op
            tn = tones(o["base"])
            if self.flash:
                tn = {k2: mix(v, "#ffffff", 0.72) for k2, v in tn.items()}
            if o["ink"]:
                canvas.paste(Image.new("RGBA", (W, H), ink), (0, 0),
                             ImageChops.subtract(grow(m, self.inner_ink * self.k), m))
            bbox = m.getbbox()
            if not bbox:
                continue
            size = min(bbox[2] - bbox[0], bbox[3] - bbox[1])
            d = size * o["depth"]
            layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            layer.paste(Image.new("RGBA", (W, H), tn["base"] + (255,)), (0, 0), m)
            if o["shade"]:
                # bottom-right band = slide toward the light, see what falls off the far side
                sh = band(m, lx * d, ly * d)
                sh = sh.filter(ImageFilter.GaussianBlur(self.k * 0.6 * self.u)).point(lambda v: 255 if v > 110 else 0)
                sh = inter(sh, m)
                layer.paste(Image.new("RGBA", (W, H), tn["shade"] + (255,)), (0, 0), sh)
                deep = inter(band(m, lx * d * 0.35, ly * d * 0.35), sh)
                layer.paste(Image.new("RGBA", (W, H), tn["deep"] + (255,)), (0, 0), deep)
                if o["halftone"]:
                    # dots in the strip just on the lit side of the shadow edge
                    strip = ImageChops.subtract(inter(band(m, lx * d * 1.45, ly * d * 1.45), m), sh)
                    dots = _halftone(W, H, spacing=1.35 * self.k * self.u, r=0.33 * self.k * self.u)
                    layer.paste(Image.new("RGBA", (W, H), tn["shade"] + (255,)), (0, 0), inter(dots, strip))
            if o["rim"]:
                rm = inter(band(m, -lx * self.k * 0.7 * self.u, -ly * self.k * 0.7 * self.u), shrink(m, self.k * 0.35 * self.u))
                layer.paste(Image.new("RGBA", (W, H), tn["rim"] + (255,)), (0, 0), rm)
            if o["alpha"] < 255:
                a = layer.getchannel("A").point(lambda v: v * o["alpha"] // 255)
                layer.putalpha(a)
            canvas.alpha_composite(layer)
        return canvas

    def image(self, out_k=None):
        out_k = out_k or self.out_k
        return self.render().resize((round(self.w * out_k), round(self.h * out_k)), Image.LANCZOS)


def _edge_fade(W, H, margin):
    """L mask: 255 inside, ramping to 0 at the frame border over `margin` px."""
    m = _blank(W, H)
    d = ImageDraw.Draw(m)
    steps = max(1, int(margin))
    for i in range(steps):
        v = int(255 * (i + 1) / steps)
        d.rectangle((i, i, W - 1 - i, H - 1 - i), fill=v)
    return m


def _halftone(W, H, spacing, r):
    m = _blank(W, H)
    d = ImageDraw.Draw(m)
    row = 0
    y = 0.0
    while y < H + spacing:
        x = (spacing / 2) if row % 2 else 0.0
        while x < W + spacing:
            d.ellipse((x - r, y - r, x + r, y + r), fill=255)
            x += spacing
        y += spacing * 0.866
        row += 1
    return m


def strip(frames):
    """Frames (same size) side by side, like make_sprites.sheet()."""
    w, h = frames[0].size
    out = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        out.paste(f, (i * w, 0))
    return out
