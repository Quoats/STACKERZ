"""Ink-style versions of the small pixel sheets (hats, trails), made by filtering the pixel
art rather than redrawing 137 tiny icons: same cells, same size, same anchors.

Per cell: upscale, round off the stair-stepped silhouette, turn near-black outline pixels
into the plum ink, lean dark tones toward the shadow purple, add a plum outer outline,
scale back down. `recolor` (cell index -> fn(rgb) -> rgb) swaps colours first, for the few
icons whose pixel colours borrowed a famous look.
"""
import colorsys

import numpy as np
from PIL import Image, ImageFilter

INK = np.array([0x1f, 0x14, 0x20], np.float32)
SHADOW = np.array([0x3a, 0x22, 0x44], np.float32)
UP = 8


def _inkify_cell(cell, recolor=None):
    a = np.asarray(cell.convert("RGBA"), np.float32)
    if a[..., 3].max() == 0:
        return cell
    rgb = a[..., :3]
    if recolor is not None:
        flat = rgb.reshape(-1, 3)
        for i in range(flat.shape[0]):
            flat[i] = recolor(tuple(flat[i]))
        rgb = flat.reshape(rgb.shape)
    lum = rgb @ np.array([0.299, 0.587, 0.114], np.float32) / 255.0
    dark = (lum < 0.16)[..., None]
    rgb = np.where(dark, INK, rgb)
    k = np.clip((0.45 - lum) / 0.45, 0.0, 1.0)[..., None] * 0.35  # darker tones lean purple
    rgb = np.where(dark, rgb, rgb * (1 - k) + SHADOW * k)
    a = np.concatenate([rgb, a[..., 3:4]], -1).clip(0, 255).astype(np.uint8)
    h, w = a.shape[:2]
    big = Image.fromarray(a, "RGBA").resize((w * UP, h * UP), Image.NEAREST)
    alpha = big.getchannel("A")
    smooth = alpha.filter(ImageFilter.GaussianBlur(UP * 0.45)).point(lambda v: 255 if v > 110 else 0)
    # colours for pixels the rounding added: spread the nearest colour outward
    col = big.copy()
    for _ in range(3):
        col = Image.alpha_composite(col.filter(ImageFilter.MaxFilter(3)), col)
    body = col.copy()
    body.putalpha(smooth)
    ring = smooth.filter(ImageFilter.GaussianBlur(UP * 0.5)).point(lambda v: 255 if v > 8 else 0)
    out = Image.new("RGBA", big.size, tuple(int(v) for v in INK) + (0,))
    out.putalpha(ring)
    out = Image.alpha_composite(out, body)
    return out.resize((w, h), Image.LANCZOS)


def inkify(sheet, cw, ch, recolor=None):
    sheet = sheet.convert("RGBA")
    out = Image.new("RGBA", sheet.size, (0, 0, 0, 0))
    cols, rows = sheet.width // cw, sheet.height // ch
    for r in range(rows):
        for c in range(cols):
            i = r * cols + c
            box = (c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)
            fn = (recolor or {}).get(i)
            out.paste(_inkify_cell(sheet.crop(box), fn), box[:2])
    return out


def toadstool(rgb):
    """Red cap + white spots -> a brown speckled cap (the pixel hat used the famous red/white)."""
    r, g, b = (v / 255.0 for v in rgb)
    h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if s > 0.45 and (h < 0.06 or h > 0.93):          # the red cap
        return tuple(int(x * 255) for x in colorsys.hsv_to_rgb(0.06, 0.5, v * 0.62))
    if s < 0.12 and v > 0.85:                          # the white spots
        return (230, 200, 152)
    return rgb
