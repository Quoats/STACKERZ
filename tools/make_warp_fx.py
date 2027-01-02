"""The teleport burst (assets/vfx/warp.png): a small soft swirl, drawn from its maths so it's smooth at any size. In greys: Vfx
maps them onto the player's own colours (TINT: dark edge, colour, light, near-white core).
    python tools/make_warp_fx.py [out.png]"""
import json, os, sys
import numpy as np
from PIL import Image

CELL, FRAMES, FPS, SHOWN = 160, 14, 26, 88.0   # (SHOWN: its size in a level, game pixels)
SS = 3
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def frame(u):
    n = CELL * SS
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
    r, a = np.hypot(x, y), np.arctan2(y, x)
    size = 0.30 + 0.52 * (1 - (1 - u) ** 2.4)       # opens fast, then eases
    gone = smooth(0.45, 1.0, u)                     # thins away rather than blinking out
    d = np.full_like(r, 9.0)                        # distance to the nearest edge (inside < 0)
    q = r / size
    for arm in range(3):
        wind = a - arm * 2 * np.pi / 3 - 2.7 * q + 4.6 * u
        off = np.abs((wind + np.pi) % (2 * np.pi) - np.pi) * r
        w = 0.115 * size * np.sin(np.pi * np.clip((q - 0.16) / 0.84, 0, 1)) ** 0.8 * (1 - 0.92 * gone)
        d = np.minimum(d, np.where((q > 0.16) & (q < 1.0), off / np.sqrt(1 + (2.7 * q) ** 2) - w, 9.0))
    core = 0.20 * (1 - smooth(0.0, 0.62, u)) * (0.6 + 0.4 * smooth(0, 0.12, u))
    if core > 0.004:
        d = np.minimum(d, r - core)
    for k in range(9):                              # sparks drifting out and shrinking
        ang, far = k * 2.39996 + 1.5 * u, size * (0.84 + 0.09 * (k % 3)) + 0.12 * u
        s = (0.030 + 0.012 * (k % 2)) * np.sin(np.pi * np.clip(u * 1.08, 0, 1))
        if s > 0.003:
            d = np.minimum(d, np.hypot(x - np.cos(ang) * far, y - np.sin(ang) * far) - s)
    px = 2.0 / CELL
    fill = smooth(px, -px, d)
    edge = smooth(2.6 * px, 0.8 * px, d) * (1 - 0.7 * gone)
    glow = np.exp(-np.clip(d, 0, 9) / 0.055) * 0.30 * (1 - u)
    lum = 0.36 + 0.40 * np.clip(-d / 0.055, 0, 1) ** 1.3 * (1 - 0.4 * u)   # brighter toward the middle of each arm
    lum = np.maximum(lum, 1.0 - smooth(0.0, 0.26, r) * 1.2 - 0.5 * u)
    alpha = np.maximum.reduce([fill, edge, glow]) * (1 - smooth(0.72, 1.0, u) * 0.85)
    near = np.clip(fill + glow * (1 - edge), 0, 1)
    lum = np.where(edge > fill, lum * near + 0.10 * (1 - near), lum) if u < 2 else lum
    alpha *= smooth(1.0, 0.93, r)
    # premultiplied while it's made smaller, or the edges go dark
    big = np.stack([lum * alpha, alpha], -1).reshape(CELL, SS, CELL, SS, 2).mean((1, 3))
    l = np.where(big[..., 1] > 1e-4, big[..., 0] / np.maximum(big[..., 1], 1e-4), 0.6)
    tone = np.stack([l * 0.86, l * 0.97, np.minimum(l * 1.06, 1)], -1)   # (on its own, no player's look: a cool white)
    return np.dstack([np.clip(tone, 0, 1), np.clip(big[..., 1], 0, 1)])


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "assets", "vfx", "warp.png")
    cols = 7
    sheet = np.zeros((CELL * ((FRAMES + cols - 1) // cols), CELL * cols, 4))
    for i in range(FRAMES):
        sheet[(i // cols) * CELL:(i // cols + 1) * CELL, (i % cols) * CELL:(i % cols + 1) * CELL] = frame((i + 0.5) / FRAMES)
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8), "RGBA").save(out, optimize=True)
    if len(sys.argv) > 1:
        return
    path = os.path.join(ROOT, "assets", "vfx", "vfx.json")
    raw = open(path, encoding="utf-8").read()
    data = json.loads(raw)
    data["effects"]["warp"] = {"path": "res://assets/vfx/warp.png", "w": CELL, "h": CELL, "frames": FRAMES, "cols": cols, "fps": FPS,
        "loop": False, "anchor": "center", "glow": True, "scale": round(SHOWN / CELL, 4), "smooth": True}
    open(path, "w", encoding="utf-8", newline="\n").write(json.dumps(data, indent=1 if "\n " in raw else None) + "\n")


if __name__ == "__main__":
    main()
