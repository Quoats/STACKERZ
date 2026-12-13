"""Finds sprite frames whose drawing runs into the edge of the frame (cut off: a sprout's wing tip, a mount's
nose, an outline that stops short). Checks the pixel and the ink version of every sheet in atlas.json.

    python tools/check_sprite_edges.py            # every sheet with a frame touching an edge
    python tools/check_sprite_edges.py --all      # the counts for every sheet
"""
import json
import os
import sys

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
ALPHA = 40       # a pixel this opaque counts as drawn
MIN_RUN = 2      # this many drawn pixels along an edge counts as cut off (a lone anti-aliased speck doesn't)


def res(p):
    return os.path.join(ROOT, p.replace("res://", ""))


def frames(info, ink):
    path = res(info["ink"] if ink else info["path"])
    if not os.path.exists(path):
        return None, []
    img = Image.open(path).convert("RGBA")
    w, h = info["w"], info["h"]
    cols = info.get("ink_cols" if ink else "cols", 1 << 20)
    anims = info.get("ink_anims", info["anims"]) if ink else info["anims"]
    seen = set()
    out = []
    for name, a in anims.items():
        for i in range(int(a[1])):
            k = int(a[0]) + i
            if k in seen:
                continue
            seen.add(k)
            x, y = (k % cols) * w, (k // cols) * h
            if x + w > img.width or y + h > img.height:
                continue
            out.append((name, k, img.crop((x, y, x + w, y + h))))
    return path, out


def edges(fr):
    a = fr.getchannel("A")
    w, h = fr.size
    px = a.load()
    hit = {}
    for side, pts in (("top", [(x, 0) for x in range(w)]), ("bottom", [(x, h - 1) for x in range(w)]),
                      ("left", [(0, y) for y in range(h)]), ("right", [(w - 1, y) for y in range(h)])):
        n = sum(1 for p in pts if px[p] >= ALPHA)
        if n >= MIN_RUN:
            hit[side] = n
    return hit


def main():
    atlas = json.load(open(os.path.join(ROOT, "assets/gen/atlas.json")))
    show_all = "--all" in sys.argv
    bad = 0
    for sheet, info in sorted(atlas["sprites"].items()):
        for ink in (False, True):
            if ink and "ink" not in info:
                continue
            _, frs = frames(info, ink)
            cut = {}
            for name, k, fr in frs:
                e = edges(fr)
                # the bottom edge is where feet stand: drawn to the bottom row is fine
                e.pop("bottom", None)
                if e:
                    cut.setdefault(tuple(sorted(e)), []).append("%s#%d" % (name, k))
            if cut or show_all:
                bad += 1 if cut else 0
                style = "ink" if ink else "pixel"
                desc = "; ".join("%s: %d frames (%s)" % ("/".join(s), len(v), ", ".join(v[:4])) for s, v in cut.items())
                print("%-24s %-5s %s" % (sheet, style, desc or "ok"))
    print("%d sheet versions with cut-off frames" % bad)


if __name__ == "__main__":
    main()
