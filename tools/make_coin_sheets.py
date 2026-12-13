"""Draws just the coin looks beside the gold (silver, bronze, red, blue, green), the blue coins' dashed outline
and the green crown (medal_4), pixel and ink, and merges them into assets/gen/atlas.json, without running the
whole of make_art.py. make_art.py draws them too (make_sprites.coin_sheets, ink_props.PROPS).

    python tools/make_coin_sheets.py
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import make_art  # noqa: E402
import make_sprites  # noqa: E402
import make_ink_enemies  # noqa: E402

NAMES = list(make_sprites.COIN_LOOKS) + ["coin_ghost", "medal_4"]


def main():
    ms = make_sprites
    ms.C, ms.H, ms.S, ms.SCALE, ms.OUT = make_art.Canvas, make_art.hexc, make_art.shade, make_art.SCALE, make_art.OUT
    ms.PC = ms.padded_class(make_art.Canvas)
    ms.INK = ms.H("#1a1a1a")
    ms.ATLAS.clear()
    ms.coin_sheets()
    sprites = dict(ms.ATLAS)
    make_ink_enemies.build(make_art.OUT, sprites, only=NAMES)
    path = os.path.join(make_art.OUT, "atlas.json")
    with open(path) as f:
        atlas = json.load(f)
    atlas["sprites"].update(sprites)
    with open(path, "w") as f:
        json.dump(atlas, f, indent=1)
    print("coin sheets:", ", ".join(sorted(sprites)))


if __name__ == "__main__":
    main()
