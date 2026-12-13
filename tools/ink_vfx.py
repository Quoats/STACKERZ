"""Ink-style twins of the effects (assets/vfx: hit stars, poofs, booms, sparkles...) and the HUD's heart, so a
switch of the art style takes everything with it (Vfx picks "path_ink" with the ink style; Hud the heart's).

Effects are soft (glows, smoke), so not the hats' filter (ink_small.inkify, made for solid icons): per frame,
the pixel steps are rounded off (up 6x, a small blur, back down with Lanczos) and the solid parts get a soft
plum ink edge, while the see-through glow stays as it was. Same size, same frames.

    python tools/ink_vfx.py
"""
import json
import os

import numpy as np
from PIL import Image, ImageFilter

import ink_small

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
VFX = os.path.join(ROOT, "assets", "vfx")
GEN = os.path.join(ROOT, "assets", "gen")
INK = (0x1f, 0x14, 0x20)
UP = 6


def ink_cell(cell):
    if cell.getchannel("A").getextrema()[1] == 0:
        return cell
    w, h = cell.size
    big = cell.resize((w * UP, h * UP), Image.NEAREST).filter(ImageFilter.GaussianBlur(UP * 0.35))
    a = np.asarray(big, np.float32)
    solid = (a[..., 3] > 150).astype(np.uint8) * 255
    edge = Image.fromarray(solid, "L").filter(ImageFilter.MaxFilter(UP + 1 if UP % 2 == 0 else UP))
    edge = np.asarray(edge, np.float32) / 255.0
    inside = a[..., 3] / 255.0
    ring = np.clip(edge - inside, 0.0, 1.0) * 0.85  # the ink just outside the solid parts
    out = a.copy()
    out[..., :3] = a[..., :3] * (1 - ring[..., None]) + np.array(INK, np.float32) * ring[..., None]
    out[..., 3] = np.maximum(a[..., 3], ring * 255.0)
    # a touch of the ink style's purple in the dark tones
    lum = (a[..., :3] @ np.array([0.299, 0.587, 0.114], np.float32)) / 255.0
    k = np.clip((0.4 - lum) / 0.4, 0.0, 1.0)[..., None] * 0.25
    out[..., :3] = out[..., :3] * (1 - k) + np.array([0x3a, 0x22, 0x44], np.float32) * k
    img = Image.fromarray(out.clip(0, 255).astype(np.uint8), "RGBA")
    return img.resize((w, h), Image.LANCZOS)


def ink_sheet(path, w, h):
    sheet = Image.open(path).convert("RGBA")
    out = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    for y in range(0, sheet.height - h + 1, h):
        for x in range(0, sheet.width - w + 1, w):
            out.paste(ink_cell(sheet.crop((x, y, x + w, y + h))), (x, y))
    return out


def main():
    jp = os.path.join(VFX, "vfx.json")
    d = json.load(open(jp))
    n = 0
    for name, e in d["effects"].items():
        src = os.path.join(ROOT, e["path"].replace("res://", ""))
        if not os.path.exists(src):
            continue
        dst = src[:-4] + "_ink.png"
        ink_sheet(src, int(e["w"]), int(e["h"])).save(dst)
        e["path_ink"] = "res://" + os.path.relpath(dst, ROOT).replace("\\", "/")
        n += 1
    with open(jp, "w") as f:
        json.dump(d, f, indent=1)
    heart = os.path.join(GEN, "hud_heart.png")
    if os.path.exists(heart):
        img = Image.open(heart).convert("RGBA")
        ink_small.inkify(img, img.width, img.height).save(os.path.join(GEN, "hud_heart_ink.png"))
    print(f"ink vfx: {n} effects, and the HUD heart")


if __name__ == "__main__":
    main()
