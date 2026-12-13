"""Picks the effects, chests and UI pieces the game uses out of the free assets
library (../FreeAssestsLibrary, outside the project: thousands of files, only
these come in) into assets/vfx/: one horizontal strip per effect plus
vfx.json, which scripts/game/vfx.gd reads.

    python tools/import_vfx.py            (re-run after changing EFFECTS)

Each effect: where its frames are, how big it's drawn (`size`: game pixels
across, the same in levels and, scaled, on the world map), its speed, whether
it loops, where it's anchored (`center`, or `bottom`: its bottom edge on the
point, for things on the ground), and `glow` (unlit, bright in the dark).
A `hue` turns its colours round the wheel at import (0..1).
Player effects are recoloured live in the player's look (Vfx's tint shader),
so their source colour doesn't matter.
"""
import colorsys
import json
import os
import re

import numpy as np
from PIL import Image

import tex_fit  # strips too wide for phones wrap onto rows

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(os.path.dirname(ROOT), "FreeAssestsLibrary")
OUT = os.path.join(ROOT, "assets", "vfx")

SV = "SuperVisualEffectsPack/spritesheet/"
SMOKE = "SmokeEffects/Free Smoke Fx  Pixel 05.png"


def sv(cat, eff, colour):
    return {"sv": f"{SV}{cat}/{eff}/{eff}_small_{colour}/spritesheet.txt"}


def grid(path, cell, row):
    return {"grid": path, "cell": cell, "row": row}


# id: source + size (game px), fps, loop, anchor, glow, hue
EFFECTS = {
    # hits and impacts
    "hit_star": dict(sv("Impacts", "symmetrical_impact_001", "yellow"), size=76, fps=26, glow=True),
    "hit_burst": dict(sv("Impacts", "symmetrical_impact_003", "yellow"), size=110, fps=24, glow=True),
    "hit_ring": dict(sv("Impacts", "symmetrical_impact_002", "blue"), size=84, fps=26, glow=True),
    "ground_burst": dict(sv("Impacts", "directional_impact_004", "yellow"), size=132, fps=22, anchor="bottom", glow=True),
    "ground_pop": dict(sv("Impacts", "directional_impact_003", "violet"), size=72, fps=24, anchor="bottom", glow=True),
    "side_spray": dict(sv("Impacts", "directional_impact_002", "white"), size=84, fps=26, anchor="bottom"),
    "sparks": dict(sv("Sci-fi", "scifi_spark_burst_001", "yellow"), size=72, fps=26, glow=True),
    "muzzle": dict(sv("Sci-fi", "scifi_muzzle_flash_001", "yellow"), size=56, fps=24, glow=True),
    "zap": dict(sv("Lightning", "lightning_burst_003", "violet"), size=96, fps=24, glow=True),
    "lightning": dict(sv("Lightning", "lightning_strike_001", "violet"), size=140, fps=20, anchor="bottom", glow=True),
    # smoke and explosions
    "smoke": dict(sv("Smoke Bursts", "directional_smoke_burst_001", "white"), size=76, fps=22),
    "smoke_ring": dict(sv("Smoke Bursts", "symmetrical_smoke_burst_001", "brown"), size=100, fps=22),
    "skull": dict(sv("Smoke Bursts", "stylized_skull_smoke_burst_001", "white"), size=104, fps=18),
    "pop": dict(sv("Explosions", "symmetrical_explosion_001", "orange"), size=84, fps=26, glow=True),
    "boom": dict(sv("Explosions", "symmetrical_explosion_002", "orange"), size=120, fps=22, glow=True),
    "boom_big": dict(sv("Explosions", "stylized_explosion_001", "yellow"), size=180, fps=20, glow=True),
    "boom_epic": dict(sv("Explosions", "epic_explosion_001", "orange"), size=230, fps=18, anchor="bottom", glow=True),
    "splat": dict(sv("Splatters", "burst_splatter_003", "green"), size=96, fps=22),
    # rewards
    "sparkle": dict(sv("Magic Bursts", "round_sparkle_burst_001", "blue"), size=96, fps=24, glow=True),
    "sparkle_pop": dict(sv("Magic Bursts", "round_sparkle_burst_003", "red"), size=84, fps=26, glow=True),
    "light_burst": dict(sv("Magic Bursts", "round_light_burst_001", "yellow"), size=150, fps=22, glow=True),
    "hearts": dict(sv("Magic Bursts", "round_heart_burst_001", "red"), size=84, fps=24, glow=True),
    "coins": dict(sv("Magic Bursts", "directional_coin_burst_001", "yellow"), size=104, fps=24, anchor="bottom", glow=True),
    "bubbles": dict(sv("Magic Bursts", "directional_bubble_burst_001", "green"), size=84, fps=22, hue=0.25),
    "firework_a": dict(sv("Magic Bursts", "round_firework_burst_001", "green"), size=150, fps=20, glow=True),
    "firework_b": dict(sv("Magic Bursts", "round_firework_burst_002", "yellow"), size=150, fps=20, glow=True),
    "heal": dict(sv("Fantasy Spells", "spell_heal_001", "red"), size=96, fps=26, glow=True),
    "twinkle": dict(sv("Fantasy Spells", "status_sparkling_001", "yellow"), size=60, fps=14, loop=True, glow=True),
    "poison": dict(sv("Fantasy Spells", "status_poison_001", "green"), size=64, fps=14, loop=True),
    "crown": dict(sv("Symbols", "symbol_crown_001", "yellow"), size=44, fps=16, loop=True, glow=True),
    # travel
    "warp": dict(sv("Sci-fi", "scifi_warp_001", "green"), size=116, fps=22, glow=True),
    "splash": dict(sv("Sci-fi", "scifi_warp_003", "blue"), size=104, fps=24, anchor="bottom"),
    "fire": dict(sv("Fire", "fire_looping_003A", "orange"), size=56, fps=14, loop=True, anchor="bottom", glow=True),
    # the smoke pack's white puffs (tinted: dust takes the ground's colour, a player's their look)
    "dust_land": dict(grid(SMOKE, 64, 8), size=72, fps=24, anchor="bottom"),
    "dust_jump": dict(grid(SMOKE, 64, 9), size=44, fps=26, anchor="bottom"),
    "dust_run": dict(grid(SMOKE, 64, 14), size=30, fps=22, anchor="bottom"),
    "air_ring": dict(grid(SMOKE, 64, 10), size=70, fps=24),
    "ground_ring": dict(grid(SMOKE, 64, 11), size=96, fps=22, anchor="bottom"),
    "puff": dict(grid(SMOKE, 64, 6), size=52, fps=22),
    "poof": dict(grid(SMOKE, 64, 0), size=84, fps=20),
    "star_poof": dict(grid(SMOKE, 64, 12), size=80, fps=24),
    "burst_ring": dict(grid(SMOKE, 64, 4), size=80, fps=22),
    # magic (public domain pack, 100 px frames)
    "freeze": dict(grid("MagicEffects/19_freezing_spritesheet.png", 100, -1), size=100, fps=26, glow=True),
    "shield": dict(grid("MagicEffects/8_protectioncircle_spritesheet.png", 100, -1), size=96, fps=22, loop=True, glow=True),
    "vortex": dict(grid("MagicEffects/13_vortex_spritesheet.png", 100, -1), size=88, fps=24, glow=True),
    "sunburst": dict(grid("MagicEffects/16_sunburn_spritesheet.png", 100, -1), size=96, fps=24, glow=True),
}

# PixelChests (CC0): 22 px chests on a 23 px grid. name: (row, col)
CHESTS = {
    "wood": (15, 4), "iron": (15, 0), "gold": (15, 12), "crystal": (17, 15),
    "meadow": (18, 4), "snow": (20, 5), "haunt": (19, 8), "castle": (18, 11), "manor": (19, 13), "roost": (19, 9),
    "west": (20, 10), "pirate": (18, 12), "desert": (19, 10), "alien": (19, 7), "cave": (18, 10),
    "gift": (19, 3), "heart": (20, 2), "ice": (18, 13),
}
CHEST_LID = 9  # rows of a chest that are its lid (they lift off when it opens)

# UIButtons: the pieces the lobby and the editors are dressed in (scripts/ui/ui_skin.gd),
# doubled. name: (sheet, box, 9-patch margin in source px, "fill": a solid inside, "bright": lighter)
UI = {
    "button": ("UIButtons/00.png", (0, 85, 48, 107), 6, {}),
    "button_hover": ("UIButtons/00.png", (0, 85, 48, 107), 6, {"bright": 1.25}),
    "button_on": ("UIButtons/00.png", (128, 85, 176, 107), 6, {}),
    "button_off": ("UIButtons/00.png", (64, 85, 112, 107), 6, {"bright": 0.7}),
    "frame_cyan": ("UIButtons/02.png", (4, 100, 28, 124), 5, {"fill": (10, 13, 30, 255)}),
    "frame_purple": ("UIButtons/02.png", (132, 100, 156, 124), 5, {"fill": (12, 10, 30, 255)}),
    "frame_green": ("UIButtons/02.png", (4, 20, 28, 44), 5, {"fill": (10, 16, 22, 255)}),
    "frame_orange": ("UIButtons/02.png", (132, 20, 156, 44), 5, {"fill": (20, 12, 12, 255)}),
    "track": ("UIButtons/04.png", (295, 70, 329, 75), 2, {}),
    "fill": ("UIButtons/04.png", (51, 22, 93, 27), 2, {}),
    "star": ("UIButtons/00.png", (135, 135, 153, 152), 0, {}),
}


def _frames_sv(spec):
    txt = os.path.join(LIB, spec["sv"])
    sheet = Image.open(os.path.join(os.path.dirname(txt), "spritesheet.png")).convert("RGBA")
    out = []
    for line in open(txt):
        m = re.search(r"=\s*(\d+)\s+(\d+)\s+(\d+)\s+(\d+)", line)
        if m:
            x, y, w, h = map(int, m.groups())
            out.append(sheet.crop((x, y, x + w, y + h)))
    return out


def _frames_grid(spec):
    sheet = Image.open(os.path.join(LIB, spec["grid"])).convert("RGBA")
    c = spec["cell"]
    rows = range(sheet.height // c) if spec["row"] < 0 else [spec["row"]]
    out = []
    for r in rows:
        for k in range(sheet.width // c):
            f = sheet.crop((k * c, r * c, (k + 1) * c, (r + 1) * c))
            if f.getbbox():
                out.append(f)
    return out


def _hue(img, shift):
    a = np.array(img).astype(np.float32) / 255.0
    rgb = a[..., :3]
    out = np.zeros_like(rgb)
    flat = rgb.reshape(-1, 3)
    res = np.array([colorsys.hsv_to_rgb((h + shift) % 1.0, s, v) for h, s, v in
                    (colorsys.rgb_to_hsv(*p) for p in flat)])
    out = res.reshape(rgb.shape)
    a[..., :3] = out
    return Image.fromarray((a * 255).round().astype(np.uint8), "RGBA")


IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=false
process/fix_alpha_border=true
detect_3d/compress_to=0
"""


def _save(img, name):
    path = os.path.join(OUT, name)
    img.save(path)
    if not os.path.exists(path + ".import"):
        with open(path + ".import", "w", newline="\n") as f:
            f.write(IMPORT)
    return "res://assets/vfx/" + name


def build():
    os.makedirs(OUT, exist_ok=True)
    index = {"effects": {}, "chests": {}}
    for name, spec in EFFECTS.items():
        frames = _frames_sv(spec) if "sv" in spec else _frames_grid(spec)
        if spec.get("hue"):
            frames = [_hue(f, spec["hue"]) for f in frames]
        w = max(f.width for f in frames)
        h = max(f.height for f in frames)
        # trim the empty border all frames share (keeping each frame's centre)
        box = None
        for f in frames:
            b = f.getbbox()
            if b:
                box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
        l, t, r, b = box
        mx = min(l, w - r)
        bottom = spec.get("anchor") == "bottom"
        top_cut = t
        bot_cut = h - b
        if not bottom:
            top_cut = bot_cut = min(t, h - b)
        fw, fh = w - 2 * mx, h - top_cut - bot_cut
        strip = Image.new("RGBA", (fw * len(frames), fh))
        for i, f in enumerate(frames):
            strip.alpha_composite(f.crop((mx, top_cut, mx + fw, top_cut + fh)), (i * fw, 0))
        strip, cols = tex_fit.wrap(strip, fw, fh, len(frames))
        path = _save(strip, name + ".png")
        index["effects"][name] = {"path": path, "w": fw, "h": fh, "frames": len(frames), "fps": spec["fps"],
                                  "loop": bool(spec.get("loop", False)), "anchor": spec.get("anchor", "center"),
                                  "glow": bool(spec.get("glow", False)),
                                  "scale": round(spec["size"] / float(w), 4)}  # game px per source px
        if cols:
            index["effects"][name]["cols"] = cols
    # chests: closed body and lid as separate rows (the lid lifts off), background keyed out
    sheet = np.array(Image.open(os.path.join(LIB, "PixelChests", "chests.PNG")).convert("RGBA"))
    bg = ((sheet[..., :3] == 215).all(2)) | ((sheet[..., :3] == 235).all(2))
    sheet[bg] = 0
    # the chests are drawn dark (for dungeon floors): lift them so they read on bright levels
    rgb = sheet[..., :3].astype(np.float32) / 255.0
    rgb = 1.0 - (1.0 - rgb) ** 1.7  # brighter mids and darks, highlights kept
    sheet[..., :3] = (rgb * 255.0).round().astype(np.uint8)
    names = list(CHESTS)
    out = Image.new("RGBA", (22 * len(names), 22))
    for i, n in enumerate(names):
        r, c = CHESTS[n]
        cell = Image.fromarray(sheet[23 * r + 1:23 * r + 23, 23 * c + 1:23 * c + 23])
        out.alpha_composite(cell, (22 * i, 0))
        index["chests"][n] = i
    index["chest_sheet"] = _save(out, "chests.png")
    # UI pieces, packed in a row
    pieces = []
    for name, (src, box, margin, opt) in UI.items():
        img = Image.open(os.path.join(LIB, src)).convert("RGBA").crop(box)
        px = np.array(img).astype(np.float32)
        if "bright" in opt:
            px[..., :3] = np.clip(px[..., :3] * opt["bright"], 0, 255)
        if "fill" in opt:  # the frame's see-through inside becomes a solid panel (flood from the middle)
            h, w = px.shape[:2]
            todo, seen = [(h // 2, w // 2)], set()
            while todo:
                y, x = todo.pop()
                if (y, x) in seen or not (0 <= y < h and 0 <= x < w) or px[y, x, 3] >= 8:
                    continue
                seen.add((y, x))
                px[y, x] = opt["fill"]
                todo += [(y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)]
        img = Image.fromarray(px.round().astype(np.uint8), "RGBA")
        pieces.append((name, img.resize((img.width * 2, img.height * 2), Image.NEAREST), margin * 2))
    ui = Image.new("RGBA", (sum(p[1].width + 2 for p in pieces), max(p[1].height for p in pieces)))
    x = 0
    index["ui"] = {}
    for name, img, margin in pieces:
        ui.alpha_composite(img, (x, 0))
        index["ui"][name] = [x, 0, img.width, img.height, margin]
        x += img.width + 2
    index["ui_sheet"] = _save(ui, "ui.png")
    index["chest_cell"] = 22
    index["chest_lid"] = CHEST_LID
    with open(os.path.join(OUT, "vfx.json"), "w") as f:
        json.dump(index, f, indent=1)
    print(f"vfx: {len(EFFECTS)} effects, {len(CHESTS)} chests, {len(UI)} UI pieces -> assets/vfx/")


if __name__ == "__main__":
    build()
