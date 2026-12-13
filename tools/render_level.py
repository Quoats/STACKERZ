"""Renders a level JSON to a PNG overview using the generated art.

    python tools/render_level.py levels/w1_1.json out.png [scale]

Mirrors the auto-tiling rules in scripts/game/level.gd (close enough for a
design overview; decorations are skipped). Entities are drawn with their
first sprite frame; arenas and mover paths are outlined.
"""
import json
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
T = 64
TERRAIN = "#%/\\"
JOIN = TERRAIN + "IN<>"  # ice, bounce and conveyor blocks set into the ground join it


def res(path):
    return os.path.join(ROOT, path.replace("res://", ""))


def main(src, dst, scale=0.25):
    lvl = json.load(open(src))
    atlas = json.load(open(os.path.join(ROOT, "assets/gen/atlas.json")))
    theme = atlas["themes"][lvl.get("theme", "meadow")]
    tiles_img = Image.open(res(theme["tiles"])).convert("RGBA")
    idx = theme["index"]
    rows = lvl["tiles"]
    h = len(rows)
    w = max(len(r) for r in rows)
    rows = [r.ljust(w, ".") for r in rows]

    def ch(x, y):
        if 0 <= y < h and 0 <= x < w:
            return rows[y][x]
        return "."

    def tile(name):
        cx, cy = idx[name]
        return tiles_img.crop((cx * T, cy * T, cx * T + T, cy * T + T))

    sky = [int(theme["sky"][0][i:i + 2], 16) for i in (1, 3, 5)]
    img = Image.new("RGBA", (w * T, h * T), tuple(sky) + (255,))
    for y in range(h):
        for x in range(w):
            c = ch(x, y)
            name = None
            if c in "#%":
                m = 0
                if y > 0 and ch(x, y - 1) in JOIN: m |= 1
                if x >= w - 1 or ch(x + 1, y) in JOIN: m |= 2
                if y >= h - 1 or ch(x, y + 1) in JOIN or ch(x, y + 1) == "-": m |= 4
                if x <= 0 or ch(x - 1, y) in JOIN: m |= 8
                name = ("ground_%d" if c == "#" else "alt_%d") % m
            elif c == "=":
                l, r = ch(x - 1, y) == "=", ch(x + 1, y) == "="
                name = "ledge_" + ("M" if l and r else "R" if l else "L" if r else "S")
            elif c == "/":
                name = "slope_r"
            elif c == "\\":
                name = "slope_l"
            elif c == "^":
                name = "spikes"
            elif c == "~":
                name = "liquid" if ch(x, y - 1) == "~" else "liquid_top_0"
            elif c == "w":
                name = "water" if ch(x, y - 1) == "w" else "water_top_0"
            elif c == "p":
                run, xx = 0, x - 1
                while ch(xx, y) == "p":
                    run += 1
                    xx -= 1
                name = "pipe_" + ("T" if ch(x, y - 1) != "p" else "B") + ("L" if run % 2 == 0 else "R")
            elif c == "-":
                l, r = ch(x - 1, y) in "-#%", ch(x + 1, y) in "-#%"
                covered = ch(x, y - 1) in TERRAIN or ch(x, y - 1) == "-"
                name = ("halfc_" if covered else "half_") + ("M" if l and r else "R" if l else "L" if r else "S")
            elif c in "BC":
                name = "brick"
            elif c in "IN<>X|":
                name = {"I": "ice", "N": "bounce", "<": "conveyor_l_0", ">": "conveyor_r_0",
                        "X": "crumble_0", "|": "ladder"}[c]
            elif c == "?":
                name = "question_0"
            elif c == "H":
                name = "used"
            if name:
                img.alpha_composite(tile(name), (x * T, y * T))
            if c == "o":
                spr = sprite_frame(atlas, "coin")
                img.alpha_composite(spr, (x * T + (T - spr.width) // 2, y * T + (T - spr.height) // 2))

    draw = ImageDraw.Draw(img)
    for e in lvl.get("entities", []):
        t = e["type"]
        x, y = int(e.get("x", 0)), int(e.get("y", 0))
        ax, ay = (x + 0.5) * T, (y + 1) * T
        if t in ("mover", "falling"):
            n = int(e.get("w", 3))
            for i in range(n):
                piece = "S" if n == 1 else ("L" if i == 0 else "R" if i == n - 1 else "M")
                img.alpha_composite(tile(f"{t}_{piece}"), ((x + i) * T, y * T))
            if t == "mover":
                ox, oy = x * T + n * T / 2, y * T + 12
                pts = [tuple(float(v) * T for v in p.split(",")) for p in str(e.get("path", "0,0")).split()]
                for a, b in zip(pts, pts[1:]):
                    draw.line([(ox + a[0], oy + a[1]), (ox + b[0], oy + b[1])], fill=(180, 150, 255, 255), width=6)
                for p in pts[1:]:
                    draw.rectangle([ox + p[0] - n * T / 2, oy + p[1] - 12, ox + p[0] + n * T / 2, oy + p[1] + 12], outline=(180, 150, 255, 255), width=4)
            continue
        if t == "gate":
            for i in range(int(e.get("h", 3))):
                img.alpha_composite(tile("gate"), (x * T, (y - i) * T))
            continue
        if t == "arena":
            aw, ah = int(e.get("w", 22)), int(e.get("h", 11))
            draw.rectangle([x * T, (y - ah + 1) * T, (x + aw) * T, (y + 1) * T], outline=(255, 80, 80, 255), width=8)
            continue
        if t == "firebar":
            img.alpha_composite(tile("used"), (x * T, y * T))
            continue
        sheet = icon_sheet(t, e, lvl.get("theme", "meadow"))
        spr = sprite_frame(atlas, sheet)
        if spr is None:
            continue
        px = int(ax - spr.width / 2 + (T / 2 if t == "plant" else 0))
        py = int(ay - spr.height)
        img.alpha_composite(spr, (px, py))
        if "channel" in e and int(e["channel"]) > 0:
            draw.text((px, py - 14), "ch%d" % int(e["channel"]), fill=(150, 220, 255, 255))
    sx, sy = lvl.get("spawn", [2, 10])
    draw.rectangle([sx * T, sy * T, sx * T + T, sy * T + T], outline=(80, 255, 120, 255), width=6)
    if scale != 1:
        img = img.resize((int(img.width * scale), int(img.height * scale)), Image.LANCZOS)
    img.save(dst)
    print(dst, img.size)


SKINS = {
    "walker": {"meadow": "walker_slime", "cave": "walker_beetle", "snow": "walker_penguin", "castle": "walker_goblin"},
    "spiky": {"meadow": "spiky_hedgehog", "cave": "spiky_hedgehog", "snow": "spiky_icespike", "castle": "spiky_icespike"},
    "flyer": {"meadow": "flyer_bird", "cave": "flyer_bat", "snow": "flyer_bird", "castle": "flyer_bat"},
    "hopper": {"meadow": "hopper_frog", "cave": "hopper_frog", "snow": "hopper_bunny", "castle": "hopper_bunny"},
    "thrower": {"meadow": "thrower_goblin", "cave": "thrower_goblin", "snow": "thrower_snowman", "castle": "thrower_goblin"},
}
ICONS = {"turtle": "turtle", "plant": "plant", "crusher": "crusher", "cannon": "cannon", "spring": "spring",
         "coin": "coin", "medal": "medal", "checkpoint": "checkpoint", "goal": "goal", "goal_interact": "goal_red", "sign": "sign",
         "captive": "cage", "helper": "helper", "plate": "plate", "lever": "lever",
         "boss_blob": "blob_king", "boss_golem": "frost_golem", "boss_phantom": "phantom_king", "boss_dragon": "sky_dragon", "boss_skeleton": "skeleton_king", "boss_bull": "el_toro", "boss_captain": "captain", "boss_pharaoh": "pharaoh", "boss_ufo": "mothership", "quake_block": "quake_slab",
         "ghost": "ghost", "skeleton": "skeleton", "mount": "mount_lizard", "heart": "power_1up",
         "bumper": "bumper", "fan": "fan", "pswitch": "pswitch", "saw": "saw"}
for _t in ("charger", "bomber", "diver", "splitter", "mole", "jelly", "spider", "dropper", "puffer", "mimic"):
    ICONS[_t] = _t


def icon_sheet(t, e, theme):
    if t in SKINS:
        return SKINS[t].get(theme, SKINS[t]["castle"])
    if t == "guide":
        return "guide_" + e.get("skin", "green")
    if t == "powerup":
        return "power_" + e.get("kind", "speed")
    return ICONS.get(t, "coin")


_cache = {}


def sprite_frame(atlas, sheet):
    if sheet in _cache:
        return _cache[sheet]
    info = atlas["sprites"].get(sheet)
    if info is None:
        return None
    im = Image.open(res(info["path"])).convert("RGBA")
    first = list(info["anims"].values())[0][0]
    fr = im.crop((first * info["w"], 0, first * info["w"] + info["w"], info["h"]))
    _cache[sheet] = fr
    return fr


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else 0.25)
