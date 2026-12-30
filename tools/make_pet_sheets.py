"""Draws just the pets named by number again (after a change to their row in make_sprites.SPROUTS), pixel and ink, and
merges them into assets/gen/atlas.json, without running the whole of make_art.py.

    python tools/make_pet_sheets.py 78 79
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import make_art  # noqa: E402
import make_sprites  # noqa: E402
import make_ink_enemies  # noqa: E402


def main(which):
    names = [f"sprout_v{v}" for v in which]
    ms = make_sprites
    ms.C, ms.H, ms.S, ms.SCALE, ms.OUT = make_art.Canvas, make_art.hexc, make_art.shade, make_art.SCALE, make_art.OUT
    ms.PC = ms.padded_class(make_art.Canvas)
    ms.INK = ms.H("#1a1a1a")
    ms.ATLAS.clear()
    for v in which:
        ms.sheet(f"sprout_v{v}", ms.sprout_variant_frames(v), {"idle": [0, 2, 3, True], "happy": [2, 1, 1, False], "hop": [3, 2, 8, True]})
    sprites = dict(ms.ATLAS)
    make_ink_enemies.build(make_art.OUT, sprites, only=names)
    path = os.path.join(make_art.OUT, "atlas.json")
    with open(path) as f:
        atlas = json.load(f)
    atlas["sprites"].update(sprites)
    with open(path, "w") as f:
        json.dump(atlas, f, indent=1)
    print("pet sheets:", ", ".join(sorted(sprites)))


if __name__ == "__main__":
    main([int(a) for a in sys.argv[1:]])
