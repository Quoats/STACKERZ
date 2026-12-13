"""Re-render only the player figures (tools/make_figures.py: the level and map sheets, the rig) and their
entries in assets/gen/atlas.json, plus the 2D bones (make_bones2d.py) - without the rest of make_art.py.

    python tools/make_chars.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_figures  # noqa: E402
import make_bones2d  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "gen")

if __name__ == "__main__":
    path = os.path.join(OUT, "atlas.json")
    with open(path) as f:
        atlas = json.load(f)
    atlas["chars2d"], atlas["mapchars"] = make_figures.build(OUT)
    with open(path, "w") as f:
        json.dump(atlas, f, indent=1)
    make_bones2d.main()
