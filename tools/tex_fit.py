"""Keeps generated sprite strips small enough for every GPU.

Phones (WebGL in a browser) can't load a texture wider or taller than 4096 pixels
(some PCs stop at 8192): a texture over that comes out blank, so the sprite draws as
a solid block. A strip of frames wider than MAX_TEX wraps onto rows instead; its
atlas / vfx entry gets "cols" (frames per row), which the game reads
(Art.frames, Vfx._frames_of). A strip that fits is left as one row, with no "cols".
"""
from PIL import Image

MAX_TEX = 4096


def cols_for(w, n):
    """Frames per row for n frames w wide (n: they all fit on one row)."""
    return n if w * n <= MAX_TEX else max(1, MAX_TEX // w)


def wrap(img, w, h, n):
    """A one-row strip of n frames (w x h) -> (image, cols): wrapped onto rows when it's
    too wide, else (img, None) unchanged."""
    cols = cols_for(w, n)
    if cols >= n:
        return img, None
    rows = -(-n // cols)
    out = Image.new("RGBA", (cols * w, rows * h))
    for k in range(n):
        out.paste(img.crop((k * w, 0, (k + 1) * w, h)), ((k % cols) * w, (k // cols) * h))
    assert max(out.size) <= MAX_TEX, f"{n} frames of {w} x {h} don't fit in {MAX_TEX}"
    return out, cols
