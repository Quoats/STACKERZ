"""Ink-style treasure chests: one 22 x 22 unit chest per name in assets/vfx/vfx.json "chests"
(same order), drawn at OUT_K px per unit. Rows 0..LID are the lid (it lifts off when the
chest opens), the rest the body, exactly as the pixel chests from import_vfx.py, so the
level chest (Chest), the map chest (MapBuilder) and the editor icon crop them the same way.
"""
import math

from PIL import Image

from inkstyle import Sprite, mix, union

K_OUT = 2
LID = 9
DET = dict(ink=False, outline=False, halftone=False, rim=False, shade=False)
SOFT = dict(halftone=False)

# name: (body, band, lid colour or None = body, trim, motif)
STYLES = {
    "wood": ("#8a5a34", "#5a6078", None, "#c8ccd8", None),
    "iron": ("#6a7088", "#3a3e50", None, "#c8ccd8", "rivets"),
    "gold": ("#e6b93c", "#a8743a", None, "#fff1c8", "gems"),
    "crystal": ("#7fd8f0", "#3a7ac8", None, "#e8fbff", "crystal"),
    "meadow": ("#8a5a34", "#4f7a3a", None, "#c8ccd8", "moss"),
    "snow": ("#7a5a44", "#5a6078", None, "#c8ccd8", "snow"),
    "haunt": ("#4a3a5a", "#2a2430", None, "#b8b0c8", "skull"),
    "castle": ("#6f6a78", "#3a3448", None, "#c8ccd8", "rivets"),
    "manor": ("#6a2a2a", "#e6b93c", None, "#e6b93c", "trim"),
    "roost": ("#a8243a", "#5a1a2e", None, "#e6dcc8", "scales"),
    "west": ("#a8703c", "#6a4a34", None, "#c8ccd8", "horseshoe"),
    "pirate": ("#6a4632", "#e6b93c", None, "#e6b93c", "gems"),
    "desert": ("#d8b07a", "#2c3f8f", None, "#e6b93c", "stripes"),
    "alien": ("#5a6a8a", "#3a3e60", None, "#8affc8", "glow"),
    "cave": ("#5b4a6b", "#3a2e4a", None, "#a0d0ff", "crystals"),
    "gift": ("#4a7ac8", "#e6b93c", None, "#e6b93c", "ribbon"),
    "heart": ("#e86aa0", "#a83a6a", None, "#fff1c8", "heart"),
    "ice": ("#9fe3f5", "#5aa8d0", None, "#ffffff", "ice"),
}


def chest(name):
    body, band, lid_c, trim, motif = STYLES.get(name, STYLES["wood"])
    lid_c = lid_c or mix(body, "#fff1c8", 0.08)
    s = Sprite(22, 22, outer_ink=0.85, inner_ink=0.5, out_k=K_OUT)
    # body: rows LID..22
    s.part(s.mask(lambda d: d.rounded_rectangle((2.0 * s.k, (LID - 0.4) * s.k, 20.0 * s.k, 21.0 * s.k),
                                                radius=1.4 * s.k, fill=255)), body, depth=0.22)
    # lid: a dome in rows 1..LID
    s.part(union(s.blob(11, LID - 0.2, 9.4, 6.6, seed=3, wobble=0.02, flat_bottom=LID + 0.2),
                 s.mask(lambda d: d.rectangle((1.6 * s.k, (LID - 2.0) * s.k, 20.4 * s.k, (LID + 0.2) * s.k), fill=255))),
           lid_c, depth=0.25)
    # bands round the box and over the lid
    for x in (5.4, 16.6):
        s.part(s.mask(lambda d, x=x: d.rectangle(((x - 1.0) * s.k, 3.0 * s.k, (x + 1.0) * s.k, 21.0 * s.k), fill=255)),
               band, halftone=False, outline=False)
    s.part(s.mask(lambda d: d.rectangle((1.8 * s.k, (LID - 0.6) * s.k, 20.2 * s.k, (LID + 0.8) * s.k), fill=255)),
           band, halftone=False, outline=False)
    # the clasp
    s.part(s.mask(lambda d: d.rounded_rectangle((9.4 * s.k, (LID - 1.4) * s.k, 12.6 * s.k, (LID + 3.0) * s.k),
                                                radius=0.6 * s.k, fill=255)), trim, halftone=False)
    s.part(s.blob(11, LID + 1.4, 0.5, 0.7, seed=4), "#1f1420", **DET)
    _motif(s, motif, body, band, trim)
    return s.image()


def _motif(s, motif, body, band, trim):
    if motif == "rivets":
        for x in (3.4, 18.6):
            for y in (12.0, 18.6):
                s.part(s.blob(x, y, 0.6, 0.6, seed=int(x * y)), trim, **DET)
    elif motif == "gems":
        for x, c in ((5.4, "#c8443a"), (16.6, "#3a7ac8")):
            s.part(s.blob(x, 15.0, 0.9, 1.1, seed=int(x)), c, **SOFT)
    elif motif == "crystal":
        s.glow(11, 13, 14, "#7fe0ff", 0.45)
        for x0, y0, x1, y1 in ((4, 12, 8, 19), (13, 11, 18, 18)):
            s.stroke([(x0, y0), (x1, y1)], 0.5, 0.3, "#ffffff")
    elif motif == "moss":
        s.part(s.blob(8, 3.4, 4.4, 1.4, seed=5), "#5fae44", **SOFT)
        for x in (5.0, 9.4):
            s.part(s.drop(x, 3.8, 1.0, 2.2, seed=int(x)), "#5fae44", **SOFT)
        s.part(s.blob(15.4, 3.0, 1.0, 1.0, seed=6), "#ff7ab8", **SOFT)
    elif motif == "snow":
        s.part(s.blob(11, 2.8, 9.0, 1.8, seed=7), "#f4f9ff", **SOFT)
        for x in (4.0, 13.0, 18.0):
            s.part(s.drop(x, LID, 0.8, 2.4, seed=int(x)), "#dff6ff", **SOFT)
    elif motif == "skull":
        s.part(s.blob(11, 15.6, 2.2, 2.0, seed=8), "#e6dcc8")
        for dx in (-0.8, 0.8):
            s.part(s.blob(11 + dx, 15.4, 0.4, 0.5, seed=9), "#1f1420", **DET)
        s.stroke([(2.4, 10.0), (6.0, 13.4)], 0.25, 0.25, "#d8d0e8")
        s.stroke([(2.4, 13.6), (6.0, 10.4)], 0.25, 0.25, "#d8d0e8")
    elif motif == "trim":
        for y in (12.0, 19.4):
            s.stroke([(3.0, y), (19.0, y)], 0.45, 0.45, trim)
    elif motif == "scales":
        for row in range(3):
            for x in range(4, 19, 3):
                s.stroke([(x - 1.2, 12.0 + row * 2.8), (x, 13.0 + row * 2.8), (x + 1.2, 12.0 + row * 2.8)], 0.35, 0.3,
                         mix(body, "#1f1420", 0.45))
        s.part(s.poly([(9.0, 2.6), (11, -0.2 + 0.6), (13.0, 2.6)]), trim, **SOFT)
    elif motif == "horseshoe":
        s.stroke([(9.0, 13.6), (9.0, 16.8), (11, 18.4), (13.0, 16.8), (13.0, 13.6)], 0.8, 0.8, "#c8ccd8")
    elif motif == "stripes":
        for y in (12.4, 15.6, 18.8):
            s.stroke([(2.6, y), (19.4, y)], 0.7, 0.7, band)
    elif motif == "glow":
        s.glow(11, 15, 10, "#8affc8", 0.5)
        for y in (13.0, 17.6):
            s.stroke([(3.0, y), (19.0, y)], 0.4, 0.4, "#8affc8")
    elif motif == "crystals":
        for x, h in ((4.6, 3.4), (17.0, 4.0)):
            s.part(s.poly([(x - 1.2, 3.6), (x, 3.6 - h), (x + 1.2, 3.6)]), "#a0d0ff")
        s.glow(11, 4, 8, "#7fe0ff", 0.3)
    elif motif == "ribbon":
        s.part(s.blob(8.6, 1.8, 2.4, 1.4, seed=10, rot=0.4), trim)
        s.part(s.blob(13.4, 1.8, 2.4, 1.4, seed=11, rot=-0.4), trim)
    elif motif == "heart":
        s.part(union(s.blob(9.4, 14.6, 1.8, 1.7, seed=12), s.blob(12.6, 14.6, 1.8, 1.7, seed=13),
                     s.poly([(7.8, 15.2), (14.2, 15.2), (11, 18.6)])), "#fff1c8", **SOFT)
    elif motif == "ice":
        s.stroke([(4, 11), (8, 15)], 0.5, 0.5, "#ffffff")
        s.stroke([(14, 16), (17, 19)], 0.5, 0.5, "#ffffff")


def build_sheet(names):
    """names: vfx.json's chest names in index order -> the sheet (22 * K_OUT px cells)."""
    c = 22 * K_OUT
    out = Image.new("RGBA", (c * len(names), c))
    for i, n in enumerate(names):
        out.paste(chest(n), (i * c, 0))
    return out
