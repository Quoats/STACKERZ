"""The 2D 1-UP: the 3D crystal heart drawn flat (Rainbow.heart's look) - a faceted, see-through ruby in a solid rim.
The rim is the ? box's cyan, so Rainbow's 2D shader (Rainbow.mix_2d_material, on the pickup) turns it round the
colours with every other rainbow thing. Writes assets/gen/sprites/power_1up.png and its ink twin (2 frames of
60x48: the glint moves). Run: python tools/make_crystal_heart.py [out_dir]
"""
import math
import os
import sys

from PIL import Image, ImageDraw

SS = 8
FW, FH = 60, 48
RIM = (112, 214, 250)
RIM_HI = (200, 244, 255)
INK = (20, 12, 24)
RUBY = (200, 30, 70)
RUBY_HI = (250, 96, 130)
RUBY_LO = (120, 12, 44)
RUBY_DEEP = (84, 6, 32)


def heart_pts(cx, cy, s, n=96):
    out = []
    for i in range(n):
        t = math.tau * i / n
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        out.append((cx + x / 34.0 * s, cy - y / 34.0 * s))
    return out


def frame(f):
    w, h = FW * SS, FH * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx, cy, s = w / 2, h * 0.47, h * 0.92
    d.polygon(heart_pts(cx, cy, s * 1.1), fill=INK + (255,))
    d.polygon(heart_pts(cx, cy, s * 1.04), fill=RIM + (255,))
    d.line(heart_pts(cx, cy, s * 1.0)[8:40], fill=RIM_HI + (255,), width=int(1.2 * SS))  # (its lit upper rim)
    d.polygon(heart_pts(cx, cy, s * 0.9), fill=INK + (255,))
    outer = heart_pts(cx, cy, s * 0.86, 18)
    inner = [(cx + (x - cx) * 0.55, cy + s * 0.03 + (y - cy) * 0.55) for x, y in outer]
    tip = (cx - s * 0.03, cy + s * 0.03)
    # facets: an outer ring of quads and an inner fan to a raised point, lit from the upper left
    for i in range(len(outer)):
        j = (i + 1) % len(outer)
        mx = (outer[i][0] + outer[j][0]) / 2 - cx
        my = (outer[i][1] + outer[j][1]) / 2 - cy
        lit = max(0.0, (-mx - my) / (math.hypot(mx, my) + 1e-6))  # (facing up-left)
        col = RUBY_LO if (i % 2) else RUBY
        col = tuple(int(c + (h_ - c) * lit * 0.7) for c, h_ in zip(col, RUBY_HI))
        d.polygon([outer[i], outer[j], inner[j], inner[i]], fill=col + (225,))
        col2 = RUBY if (i % 2) else RUBY_DEEP
        col2 = tuple(int(c + (h_ - c) * lit * 0.55) for c, h_ in zip(col2, RUBY_HI))
        d.polygon([inner[i], inner[j], tip], fill=col2 + (205,))
    for i in range(len(outer)):  # (the facets' edges, faint)
        d.line([outer[i], inner[i], tip], fill=(255, 190, 210, 70), width=int(0.35 * SS))
    # glints: a bright streak and a star, moving between frames
    gx, gy = (cx - s * 0.2, cy - s * 0.17) if f == 0 else (cx + s * 0.12, cy - s * 0.2)
    d.ellipse([gx - 1.6 * SS, gy - 1.0 * SS, gx + 1.6 * SS, gy + 1.0 * SS], fill=(255, 255, 255, 230))
    sx, sy = (cx + s * 0.18, cy + s * 0.02) if f == 0 else (cx - s * 0.14, cy + s * 0.05)
    r = 2.4 * SS
    d.polygon([(sx, sy - r), (sx + r * 0.25, sy - r * 0.25), (sx + r, sy), (sx + r * 0.25, sy + r * 0.25),
               (sx, sy + r), (sx - r * 0.25, sy + r * 0.25), (sx - r, sy), (sx - r * 0.25, sy - r * 0.25)],
              fill=(255, 255, 255, 220))
    return img.resize((FW, FH), Image.LANCZOS)


def sheet():
    out = Image.new("RGBA", (FW * 2, FH))
    for f in range(2):
        out.paste(frame(f), (f * FW, 0))
    return out


def main(out_dir=None):
    gen = out_dir or os.path.join(os.path.dirname(__file__), "..", "assets", "gen", "sprites")
    im = sheet()
    for rel in ("power_1up.png", os.path.join("ink", "power_1up.png")):
        path = os.path.normpath(os.path.join(gen, rel))
        os.makedirs(os.path.dirname(path), exist_ok=True)
        im.save(path)
        print("wrote", path)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else None)
