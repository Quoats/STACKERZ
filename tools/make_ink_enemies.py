"""Ink-style test sprites: Walker (slime) and Splitter Blob, our own designs in the ink style.

Writes to assets/ink_test/ (not wired into the game yet):
  walker_slime.png, splitter.png      same frame layout as the pixel sheets, at OUT_K x display size
  preview.png                         old vs new, on a dark stage, at zoom 1 / 2 / 0.45
Run:  python tools/make_ink_enemies.py
"""
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
import inkstyle as ink  # noqa: E402
import tex_fit  # noqa: E402  (strips too wide for phones wrap onto rows)
from inkstyle import PAL, Sprite, union  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "ink_test")


# ---------------------------------------------------------------- Walker
def walker_frame(f):
    """20x20 display px. f: 0 walk0, 1 walk1 (squished), 2 squash (stomped)."""
    s = Sprite(20, 20)
    green = PAL["slime_green"]
    if f == 2:
        body = union(s.blob(10, 17.0, 8.8, 2.6, seed=11, flat_bottom=18.6),
                     s.blob(5.5, 16.6, 2.2, 1.6, seed=12), s.blob(14.8, 16.9, 1.9, 1.3, seed=13))
        s.part(body, green, depth=0.35)
        s.gloss(7.0, 15.9, 1.6, 0.5)
        s.x_eye(7.6, 16.8, 0.75, 0.5)
        s.x_eye(12.2, 16.8, 0.75, 0.5)
        s.brand(15.4, 16.4, 0.55, 0.42)
        return s
    sq = 0.7 if f == 1 else 0.0
    cy, rx, ry = 11.6 + sq, 7.6 + sq, 6.9 - sq
    body = union(
        s.blob(10, cy, rx, ry, seed=3, flat_bottom=18.5),
        # the slime puddles out a little where it meets the floor
        s.blob(10, 17.6, rx + 0.3, 0.95, seed=4, flat_bottom=18.5),
        # drips: hanging off the belly, swapping sides between walk frames
        s.drop(4.4 if f == 0 else 15.4, 15.0, 1.5, 3.3, seed=5),
        s.drop(14.6 if f == 0 else 5.2, 15.8, 1.1, 2.6, seed=6),
    )
    s.part(body, green)
    # a few bubbles trapped inside the jelly
    for bx, by, br in ((13.4, 13.0 + sq, 0.7), (12.1, 15.4 + sq, 0.45), (6.2, 14.6 + sq, 0.4)):
        s.part(s.blob(bx, by, br, br, seed=int(bx * 10)), ink.mix(green, ink.LIGHT_HUE, 0.3),
               ink=False, shade=False, halftone=False, rim=False, outline=False)
    s.gloss(6.3, 7.6 + sq, 1.9, 0.9)
    # big bead eyes, slightly apart = dopey but a bit creepy
    s.eye(7.6, 11.0 + sq, 1.15, 1.55, look=0.6)
    s.eye(12.3, 11.0 + sq, 1.15, 1.55, look=0.6)
    s.stroke([(8.9, 14.0 + sq), (9.9, 14.5 + sq), (11.0, 14.0 + sq)], 0.5, 0.35)  # little smirk
    s.brand(14.3, 7.6 + sq, 0.65)
    return s


# ---------------------------------------------------------------- Splitter Blob
def splitter_frame(f):
    """30x26 display px. f: 0 walk0, 1 walk1, 2 hop (tall), 3 squash."""
    s = Sprite(30, 26, outer_ink=1.05)
    blue = PAL["jelly_blue"]
    core = PAL["jelly_core"]
    if f == 3:
        body = union(s.blob(15, 22.6, 13.4, 3.2, seed=21, flat_bottom=24.6),
                     s.blob(5.0, 22.8, 3.0, 1.8, seed=22), s.blob(25.4, 23.0, 2.8, 1.6, seed=23))
        s.part(body, blue, depth=0.4)
        for cx in (11.0, 19.0):
            s.part(s.blob(cx, 23.0, 2.6, 1.1, seed=int(cx)), core, ink=False, rim=False, halftone=False,
                   alpha=150, outline=False)
        s.gloss(9.0, 21.4, 2.6, 0.6)
        s.x_eye(11.6, 22.3, 0.95, 0.6)
        s.x_eye(18.4, 22.3, 0.95, 0.6)
        s.brand(23.6, 21.6, 0.7, 0.5)
        return s
    if f == 2:
        cy, rx, ry = 13.4, 10.2, 11.1
    else:
        sq = 1.0 if f == 1 else 0.0
        cy, rx, ry = 14.6 + sq, 12.6 + sq, 9.6 - sq
    bottom = 24.5
    parts = [s.blob(15, cy, rx, ry, seed=30, flat_bottom=bottom)]
    if f != 2:
        parts.append(s.blob(15, bottom - 0.9, rx + 0.4, 1.1, seed=31, flat_bottom=bottom))
        parts += [s.drop(5.2 if f == 0 else 24.6, bottom - 4.6, 1.8, 3.6, seed=32),
                  s.drop(23.0 if f == 0 else 7.4, bottom - 3.6, 1.3, 2.8, seed=33)]
    body = union(*parts)
    s.part(body, blue, depth=0.22)
    # two cores floating inside: what it splits into
    low = cy + ry * 0.5
    for i, (cx, cyy, r) in enumerate(((11.6, low, 2.4), (18.6, low - 0.5, 2.0))):
        s.part(s.blob(cx, cyy, r, r * 0.92, seed=40 + i), core, ink=False, rim=False, halftone=False,
               alpha=120, outline=False, depth=0.3)
        s.part(s.blob(cx - r * 0.3, cyy - r * 0.3, r * 0.32, r * 0.28, seed=50 + i),
               ink.mix(core, ink.LIGHT_HUE, 0.35), ink=False, shade=False, halftone=False, rim=False,
               outline=False, alpha=150)
    # the seam where it will tear in two: a faint wobbly line down the middle
    s.stroke([(15.4, cy - ry + 1.4), (14.8, cy - ry * 0.2), (15.5, cy + ry * 0.35), (15.0, bottom - 1.6)],
             0.45, 0.2, ink.mix(blue, ink.SHADOW_HUE, 0.6))
    s.gloss(9.0, cy - ry * 0.62, 2.8, 1.1)
    ey = cy - ry * 0.28
    s.eye(10.9, ey, 1.35, 1.8, look=0.5)
    s.eye(19.1, ey, 1.35, 1.8, look=0.5)
    s.stroke([(13.8, ey + 3.0), (15.0, ey + 3.6), (16.2, ey + 3.0)], 0.5, 0.35)
    s.brand(21.8, cy - ry * 0.68, 0.8)
    return s


# ---------------------------------------------------------------- preview
def _pad_to(im, w):
    out = Image.new("RGBA", (w, im.height), (0, 0, 0, 0))
    out.paste(im, (0, 0))
    return out


def preview(sheets, old):
    """Rows per enemy: old vs new at zoom 1 (closest) and zoom 0.45 (furthest out)."""
    bg = ink.rgb("#140d1e")
    stage = ink.rgb("#5f6b3a")
    rows = []
    for name, (img, frames) in sheets.items():
        o = old[name]

        def z(im, k, f=Image.LANCZOS):
            return im.resize((round(im.width * k), round(im.height * k)), f)
        pieces = [
            ("old, zoom 1", o),
            ("NEW, zoom 1", img),
            ("old, 0.45", z(o, 0.45, Image.NEAREST)),
            ("NEW, 0.45", z(img, 0.45)),
        ]
        rows.append((name, pieces))
    pad, label_h = 24, 18
    for _, pieces in rows:  # labels are ~6px/char: keep each column at least that wide
        pieces[:] = [(lb, p) if p.width >= len(lb) * 6 else (lb, _pad_to(p, len(lb) * 6)) for lb, p in pieces]
    width = max(sum(p.width + pad for _, p in pieces) + pad for _, pieces in rows)
    height = sum(max(p.height for _, p in pieces) + label_h + pad * 2 for _, pieces in rows)
    sheet = Image.new("RGBA", (width, height), bg + (255,))
    d = ImageDraw.Draw(sheet)
    y = pad
    for name, pieces in rows:
        rh = max(p.height for _, p in pieces)
        x = pad
        d.text((x, y - 16), name, fill=(236, 228, 212))
        for label, p in pieces:
            d.rectangle((x - 6, y + label_h + rh - 4, x + p.width + 6, y + label_h + rh + 10), fill=stage)
            sheet.alpha_composite(p, (x, y + label_h + rh - p.height))
            d.text((x, y), label, fill=(170, 150, 190))
            x += p.width + pad
        y += rh + label_h + pad * 2
    return sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)


# sheet name -> (frame function, frame count). Frame order/size must match make_sprites.py
# (build() checks it against the pixel sheet's atlas entry and refuses a mismatch).
INK_SHEETS = {
    "walker_slime": (walker_frame, 3),
    "splitter": (splitter_frame, 4),
}
import ink_enemies  # noqa: E402  (every other regular enemy)
INK_SHEETS.update(ink_enemies.ENEMIES)
import ink_bosses  # noqa: E402  (the bosses: finer, scarier; fn() -> every frame)
INK_SHEETS.update({name: (fn, None) for name, fn in ink_bosses.BOSSES.items()})
import ink_props  # noqa: E402  (projectiles, hazards, pickups, power-ups, props, NPCs, followers, mounts)
INK_SHEETS.update(ink_props.PROPS)


def render_sheet(name):
    fn, n = INK_SHEETS[name]
    if n is None:  # a boss: fn() builds all its frames (with the bosses' own room round them)
        import make_sprites
        keep = ink.PAD
        ink.PAD = make_sprites.BOSS_PAD
        try:
            return ink.strip([sp.image() for sp in fn()])
        finally:
            ink.PAD = keep
    return ink.strip([fn(f).image() for f in range(n)])


def build(out, sprites, only=None):
    """Called by make_art.py after make_sprites. Each ink sheet is written to sprites/ink/
    (same size, frame layout and anims as its pixel sheet, which stays where it is: it is the
    light fallback). The atlas entry gets "ink": <its path>, and Art picks one by the
    "art_style" setting."""
    os.makedirs(os.path.join(out, "sprites", "ink"), exist_ok=True)
    import make_sprites
    keep_pad = ink.PAD
    ink.PAD = make_sprites.PAD  # (the same room round each frame as the pixel sheets: same frame sizes)
    try:
        return _build(out, sprites, only)
    finally:
        ink.PAD = keep_pad  # (only these sheets: the ink chests, map tiles and the rest drawn after stay unpadded)


def _build(out, sprites, only):
    done = 0
    for name in INK_SHEETS:
        if only and name not in only:
            continue
        info = sprites.get(name)
        if info is None:
            print("ink: no pixel sheet to replace:", name)
            continue
        img = render_sheet(name)
        anims = info["anims"]
        extra = ink_props.INK_ANIMS.get(name)
        if extra:  # the ink sheet has frames of its own beyond the pixel set's (e.g. a mount's sprint)
            anims = dict(anims)
            anims.update(extra)
            info["ink_anims"] = anims
        frames = max(a[0] + a[1] for a in anims.values())
        if img.size != (info["w"] * frames, info["h"]):
            raise SystemExit(f"ink: {name} is {img.size}, its anims need "
                             f"{(info['w'] * frames, info['h'])}")
        img, cols = tex_fit.wrap(img, info["w"], info["h"], frames)
        info.pop("ink_cols", None)
        if cols:
            info["ink_cols"] = cols  # (its own: the ink sheet can have more frames than the pixel one)
        img.save(os.path.join(out, "sprites", "ink", name + ".png"))
        info["ink"] = f"res://assets/gen/sprites/ink/{name}.png"
        done += 1
    print(f"ink: {done} sheets")


def main():
    os.makedirs(OUT, exist_ok=True)
    sheets = {n: (render_sheet(n), INK_SHEETS[n][1]) for n in ("walker_slime", "splitter")}
    old = {}
    pixel_dir = os.path.join(OUT, "pixel")  # the pixel originals, kept for the side-by-side
    os.makedirs(pixel_dir, exist_ok=True)
    for name, (img, _) in sheets.items():
        img.save(os.path.join(OUT, name + ".png"))
        keep = os.path.join(pixel_dir, name + ".png")
        if not os.path.exists(keep):
            Image.open(os.path.join(ROOT, "assets", "gen", "sprites", name + ".png")).save(keep)
        old[name] = Image.open(keep).convert("RGBA")
    preview(sheets, old).save(os.path.join(OUT, "preview.png"))
    print("wrote", OUT)


if __name__ == "__main__":
    main()
