"""Every level (2D) frame's rig bones, for the costume pieces drawn on the 2D figures (capes, ears, tails:
scripts/game/costume_extras_2d.gd), so they ride each frame of every animation as the 3D figures' do.

    python tools/make_bones2d.py     # writes assets/gen/bones2d.json

Per frame (in the level sheet's order, as atlas chars2d "anims"): each rig capsule's two end points in rig units
(feet on y = 0, facing +x, +z the right side) - one rig unit is one game pixel in the 2D frame, whose
origin is (FOX, FOY) there. Run it again after the figures' poses change (tools/make_figures.py).
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_figures as mf  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    frames, anims, k = [], {}, 0
    for name, (fn, n, _fps, _loop) in mf.ANIMS.items():
        anims[name] = [k, n]
        for i in range(n):
            caps = mf.rig(fn(i, n))
            if mf.yaw_2d(name):  # (a dance, seen from the front: turned as its frames are drawn)
                caps = [(g, (-a[2], a[1], a[0]), (-b[2], b[1], b[0]), r1, r2) for g, a, b, r1, r2 in caps]
            frames.append([round(float(v), 2) for _g, a, b, _r1, _r2 in caps for v in (*a, *b)])
        k += n
    out = os.path.join(ROOT, "assets", "gen", "bones2d.json")
    with open(out, "w") as f:
        json.dump({"origin": [mf.FOX, mf.FOY], "anims": anims, "frames": frames}, f, separators=(",", ":"))
    print("bones2d:", len(frames), "frames ->", os.path.relpath(out, ROOT))


if __name__ == "__main__":
    main()
