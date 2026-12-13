"""Checks that rebuilding the open islands (tools/make_open_islands.py) keeps what the maps hold, and that the
shipped World 1 and World 2 maps each have a flooded "cave" whose mouth sits in a pond (MapCave.of's rule).

    python tools/test_islands_keep.py

Prints one line per check and "N passed, M failed"; exits 1 on any failure. Writes nothing into maps/.
"""
import copy
import json
import os
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_open_islands as O  # noqa: E402

passed, failed = 0, 0


def check(ok, what):
    global passed, failed
    if ok:
        passed += 1
        print("ok   " + what)
    else:
        failed += 1
        print("FAIL " + what)


def load(name):
    return json.load(open(os.path.join(O.MAPS, name + ".json"), encoding="utf-8"))


def pool(g, x, z):
    return 0 <= z < len(g) and 0 <= x < len(g[0]) and g[z][x] == "w"


# 1. the shipped caves: World 1 and World 2 each have one, its mouth a Pool cell with land on its side
for name in ("world_1", "world_2"):
    m = load(name)
    cave = m.get("cave")
    check(isinstance(cave, dict) and isinstance(cave.get("mouth"), list) and len(cave["mouth"]) == 2,
          "%s has a cave with a mouth" % name)
    if not isinstance(cave, dict):
        continue
    x, z = int(cave["mouth"][0]), int(cave["mouth"][1])
    sx, sz = O.CAVE_SIDES.get(str(cave.get("side", "n")), (0, -1))
    check(pool(m["ground"], x, z), "%s cave mouth %s is in a pond cell" % (name, [x, z]))
    check(not pool(m["ground"], x + sx, z + sz), "%s cave mouth has the pond's wall on its %s side"
          % (name, cave.get("side", "n")))

# 2. a rebuild from the sources, keeping from maps/, gives the maps back byte for byte
tmp = tempfile.mkdtemp(prefix="islands_keep_")
try:
    for name in O.ISLANDS:
        d = O.build(name)
        old = load(name)
        notes, lost = O.keep(name, d, old)
        text = O.fmt(d)
        same = text == open(os.path.join(O.MAPS, name + ".json"), encoding="utf-8", newline="").read()
        check(same and not lost and not notes, "%s rebuilds byte for byte (cave, coins, seeds, warps kept)" % name)

    # 3. a cave's pond that moves: the mouth follows it, same side, in the pond's wall
    w1 = load("world_1")
    cave = w1["cave"]
    mx, mz = cave["mouth"]
    ponds, at = O._ponds(w1["ground"])
    pond = ponds[at[(mx, mz)]]
    moved = [list(r) for r in w1["ground"]]
    for (x, z) in pond:
        moved[z][x] = "g"
    for (x, z) in pond:
        moved[z + 2][x + 3] = "w"
    moved = ["".join(r) for r in moved]
    new_cave, note = O.anchor_cave("world_1", cave, w1["ground"], moved)
    nx, nz = new_cave["mouth"]
    check(pool(moved, nx, nz) and not pool(moved, nx, nz - 1) and note is not None,
          "a shifted pond takes its cave mouth along (%s -> %s)" % ([mx, mz], [nx, nz]))
    check(new_cave["pet"] == cave["pet"] and new_cave["side"] == cave["side"], "the moved cave keeps its pet and side")

    # 4. a cave's pond that's gone: a loud failure, nothing silently dropped
    dry = ["".join("g" if (x, z) in pond else c for x, c in enumerate(r)) for z, r in enumerate(w1["ground"])]
    try:
        O.anchor_cave("world_1", cave, w1["ground"], dry)
        check(False, "a lost pond fails the rebuild")
    except O.KeepError as e:
        check("gone" in str(e), "a lost pond fails the rebuild: " + str(e)[:80] + "...")

    # 5. ...and the tool itself refuses to write then (a temp source without that pond, a temp out folder)
    src = os.path.join(tmp, "src")
    shutil.copytree(O.SRC, src)
    small = json.load(open(os.path.join(src, "world_1.json"), encoding="utf-8"))
    under = {(x // O.S + dx, z // O.S + dz) for (x, z) in pond for dx in (-1, 0, 1) for dz in (-1, 0, 1)}
    small["ground"] = ["".join("g" if (x, z) in under and c in ".w" else c for x, c in enumerate(r))
                       for z, r in enumerate(small["ground"])]
    json.dump(small, open(os.path.join(src, "world_1.json"), "w", encoding="utf-8"))
    out = os.path.join(tmp, "out")
    keep_src = O.SRC
    O.SRC = src
    argv = sys.argv
    sys.argv = ["make_open_islands.py", "world_1", "--out", out]
    try:
        O.main()
        check(False, "the tool refuses to write a world_1 whose cave's pond is gone")
    except SystemExit as e:
        check(e.code == 1 and not os.path.exists(os.path.join(out, "world_1.json")),
              "the tool refuses to write a world_1 whose cave's pond is gone")
    finally:
        O.SRC = keep_src
        sys.argv = argv

    # 6. something by hand the rules don't know (a node moved in the editor) is named, not lost quietly
    old = copy.deepcopy(w1)
    old["nodes"][0]["cell"] = [old["nodes"][0]["cell"][0] + 1, old["nodes"][0]["cell"][1]]
    d = O.build("world_1")
    notes, lost = O.keep("world_1", d, old)
    check(any("node" in x for x in lost), "a node moved by hand is reported as would-be lost")
finally:
    shutil.rmtree(tmp, ignore_errors=True)

print("%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
