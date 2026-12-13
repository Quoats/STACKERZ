"""Generates the world maps (maps/world_N.json) for the 2.5D overworld.

Map files are plain data. The in-game World Editor (scripts/ui/world_editor.gd)
reads and writes them in exactly this layout (MapData.format):
  name, theme, size [w, d]
  height  - d strings of w chars (height steps -10..10: 0-9, A = 10, a..j = -1..-10)
  ground  - d strings of w letters (surface): g grass  p path  s sand
            r rock  n snow  i ice  h haunted  c cave  k castle  a autumn
            f flowers  m swamp  t plaza  l lava rock  y crystal  b bridge
            "." = water (no ground)
  nodes   - [{id, type, cell:[x,z], ...}] types: start, level, house, minigame, pipe
  paths   - [[from_id, to_id], ...]  (what unlocks what; drawn as gold rails)
  props   - [{type, cell:[x,z], ...}] tree, pine, palm, bush, rock, hedge, cactus,
            mushroom, crystal, flower, snowman, fence (across = runs north-south),
            lamp, grave, sign (text), ? block, coin, decor (pic = one of the
            theme's level scenery sprites, 0-5)
Re-running OVERWRITES maps edited elsewhere.
"""
import json
import math
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


class Map:
    def __init__(self, name, theme, w, d, ground="g"):
        self.name, self.theme, self.w, self.d = name, theme, w, d
        self.h = [[0] * w for _ in range(d)]
        self.g = [["."] * w for _ in range(d)]
        self.base = ground
        self.nodes, self.paths, self.props = [], [], []

    def ok(self, x, z):
        return 0 <= x < self.w and 0 <= z < self.d

    def island(self, cx, cz, rx, rz, wobble=0.18, seed=1, ground=None):
        g = ground or self.base
        for z in range(self.d):
            for x in range(self.w):
                a = math.atan2((z - cz) / rz, (x - cx) / rx)
                r = 1.0 + wobble * math.sin(a * 3 + seed) + wobble * 0.6 * math.sin(a * 5 + seed * 2)
                if ((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2 <= r * r:
                    self.g[z][x] = g

    def rect(self, x0, z0, x1, z1, ground=None, height=None):
        for z in range(z0, z1 + 1):
            for x in range(x0, x1 + 1):
                if self.ok(x, z):
                    if ground is not None:
                        self.g[z][x] = ground
                    if height is not None:
                        self.h[z][x] = height

    def pond(self, cx, cz, r):
        for z in range(self.d):
            for x in range(self.w):
                if (x - cx) ** 2 + (z - cz) ** 2 <= r * r:
                    self.g[z][x] = "."
                    self.h[z][x] = 0

    def plateau(self, x0, z0, x1, z1, h, ground=None):
        """Raise a block of land (creating ground where there was water)."""
        for z in range(z0, z1 + 1):
            for x in range(x0, x1 + 1):
                if self.ok(x, z):
                    self.h[z][x] = h
                    if ground is not None or self.g[z][x] == ".":
                        self.g[z][x] = ground or self.base

    def node(self, id, x, z, type="level", **kw):
        d = {"id": id, "type": type, "cell": [x, z]}
        d.update(kw)
        self.nodes.append(d)

    def path(self, a, b, carve=True, via="xz"):
        self.paths.append([a, b])
        if not carve:
            return
        pa = next(n["cell"] for n in self.nodes if n["id"] == a)
        pb = next(n["cell"] for n in self.nodes if n["id"] == b)
        x, z = pa
        steps = []
        order = [("x", pb[0]), ("z", pb[1])] if via == "xz" else [("z", pb[1]), ("x", pb[0])]
        for axis, target in order:
            while (x if axis == "x" else z) != target:
                if axis == "x":
                    x += 1 if target > x else -1
                else:
                    z += 1 if target > z else -1
                steps.append((x, z))
        for x, z in [tuple(pa)] + steps:
            if self.g[z][x] == ".":
                self.g[z][x] = "b"
            elif self.g[z][x] in "gsnhck":
                self.g[z][x] = "p"

    def prop(self, type, x, z, **kw):
        d = {"type": type, "cell": [x, z]}
        d.update(kw)
        self.props.append(d)

    def scatter(self, type, n, seed, region=None, **kw):
        x0, z0, x1, z1 = region or (0, 0, self.w - 1, self.d - 1)
        taken = {tuple(nd["cell"]) for nd in self.nodes} | {tuple(p["cell"]) for p in self.props}
        k = 0
        i = 0
        while k < n and i < n * 40:
            i += 1
            hsh = (seed * 7919 + i * 104729) % 1000003
            x = x0 + hsh % (x1 - x0 + 1)
            z = z0 + (hsh // 97) % (z1 - z0 + 1)
            if self.g[z][x] in ".pb" or (x, z) in taken:
                continue
            if any(abs(x - nx) <= 1 and abs(z - nz) <= 1 for nx, nz in taken):
                continue
            self.prop(type, x, z, **kw)
            taken.add((x, z))
            k += 1

    def save(self, key):
        out = {"format": 1, "name": self.name, "theme": self.theme, "size": [self.w, self.d],
               "height": ["".join(str(v) for v in row) for row in self.h],
               "ground": ["".join(row) for row in self.g],
               "nodes": self.nodes, "paths": self.paths, "props": self.props}
        os.makedirs(os.path.join(ROOT, "maps"), exist_ok=True)
        with open(os.path.join(ROOT, "maps", key + ".json"), "w") as f:
            f.write("{\n")
            f.write('  "format": 1, "name": %s, "theme": %s, "size": %s,\n' % (
                json.dumps(self.name), json.dumps(self.theme), json.dumps(out["size"])))
            for k in ("height", "ground"):
                f.write('  "%s": [\n' % k + ",\n".join("    " + json.dumps(r) for r in out[k]) + "\n  ],\n")
            for k in ("nodes", "paths", "props"):
                f.write('  "%s": [\n' % k + ",\n".join("    " + json.dumps(v) for v in out[k]) + "\n  ]" + (",\n" if k != "props" else "\n"))
            f.write("}\n")
        print(f"{key}: {self.name} {self.w}x{self.d}, {len(self.nodes)} nodes, {len(self.props)} props")


def world_1():
    M = Map("Sunny Meadows", "meadow", 30, 20)
    M.island(14.5, 9.5, 14.2, 9.0, wobble=0.1, seed=1)
    M.pond(9, 7, 2.2)
    M.pond(22, 15, 1.6)
    M.plateau(17, 3, 24, 7, 1)
    M.plateau(20, 4, 23, 6, 2)
    M.plateau(3, 12, 8, 16, 1)
    M.rect(10, 11, 13, 14, "s")
    M.node("start", 4, 14, "start")
    M.node("1-1", 7, 11, level="res://levels/w1_1.json")
    M.node("items", 4, 9, "house", kind="items")
    M.node("1-2", 13, 13, level="res://levels/w1_2.json")
    M.node("1-3", 16, 8, level="res://levels/w1_3.json")
    M.node("games", 14, 4, "minigame", game="coin_rush")
    M.node("1-4", 22, 5, level="res://levels/w1_4.json", boss=True)
    M.node("to2", 26, 10, "pipe", to="res://maps/world_2.json")
    M.path("start", "1-1", via="zx")
    M.path("1-1", "items", via="zx")
    M.path("1-1", "1-2", via="zx")
    M.path("1-2", "1-3", via="xz")
    M.path("1-3", "games", via="zx")
    M.path("1-3", "1-4", via="xz")
    M.path("1-4", "to2", via="xz")
    # secrets: a hedge ring hiding coins and a ? block on the east shore
    for x, z in ((24, 12), (25, 12), (26, 12), (24, 13), (26, 13), (24, 14), (25, 14)):
        M.prop("hedge", x, z)
    M.prop("coin", 25, 13)
    M.prop("block", 25, 13, height=2)
    M.prop("block", 10, 12)
    M.prop("block", 19, 10)
    for x in range(10, 14):
        M.prop("coin", x, 15)
    M.scatter("tree", 26, 3)
    M.scatter("rock", 6, 5)
    M.scatter("flower", 14, 9)
    M.save("world_1")


def world_2():
    M = Map("Frost Peaks", "snow", 30, 20, ground="n")
    M.island(14.5, 9.5, 14.2, 9.0, wobble=0.1, seed=4, ground="n")
    M.plateau(3, 3, 11, 8, 1)
    M.plateau(5, 4, 9, 6, 2)
    M.plateau(18, 11, 26, 16, 1)
    M.plateau(21, 12, 25, 15, 2)
    M.rect(12, 9, 17, 12, "i")
    M.pond(15, 15, 1.8)
    M.node("start", 4, 14, "start")
    M.node("2-1", 7, 12, level="res://levels/w2_1.json")
    M.node("2-2", 7, 5, level="res://levels/w2_2.json")
    M.node("items", 12, 4, "house", kind="items")
    M.node("2-3", 15, 7, level="res://levels/w2_3.json")
    M.node("games", 13, 15, "minigame", game="king_of_the_hill")
    M.node("2-4", 23, 13, level="res://levels/w2_4.json", boss=True)
    M.node("to3", 27, 8, "pipe", to="res://maps/world_3.json")
    M.node("back1", 1, 11, "pipe", to="res://maps/world_1.json")
    M.path("start", "2-1", via="zx")
    M.path("2-1", "2-2", via="xz")
    M.path("2-2", "items", via="xz")
    M.path("2-2", "2-3", via="xz")
    M.path("2-1", "games", via="xz")
    M.path("2-3", "2-4", via="xz")
    M.path("2-4", "to3", via="zx")
    M.path("start", "back1", via="zx")
    M.prop("block", 15, 10, height=1)
    M.prop("block", 20, 6)
    for x in range(12, 18):
        M.prop("coin", x, 10)
    M.scatter("pine", 30, 6)
    M.scatter("rock", 6, 8)
    M.scatter("snowman", 3, 2)
    M.save("world_2")


def world_3():
    M = Map("Spooky Hollow", "haunt", 30, 20, ground="h")
    M.island(14.5, 9.5, 14.2, 9.0, wobble=0.14, seed=7, ground="h")
    M.plateau(4, 3, 12, 8, 1)
    M.plateau(6, 4, 10, 6, 2)
    M.plateau(19, 10, 27, 17, 1)
    M.plateau(21, 11, 26, 16, 2)
    M.plateau(22, 12, 25, 15, 3)            # the manor hill
    M.pond(16, 15, 2.2)
    M.pond(11, 12, 1.4)
    M.node("start", 3, 14, "start")
    M.node("3-1", 7, 11, level="res://levels/w3_1.json")
    M.node("3-2", 8, 5, level="res://levels/w3_2.json")
    M.node("items", 14, 4, "house", kind="items")
    M.node("3-3", 17, 8, level="res://levels/w3_3.json")
    M.node("games", 12, 16, "minigame", game="survival")
    M.node("3-4", 23, 13, level="res://levels/w3_4.json", boss=True)
    M.node("back2", 1, 10, "pipe", to="res://maps/world_2.json")
    M.path("start", "3-1", via="zx")
    M.path("3-1", "3-2", via="xz")
    M.path("3-2", "items", via="xz")
    M.path("3-2", "3-3", via="xz")
    M.path("3-1", "games", via="xz")
    M.path("3-3", "3-4", via="xz")
    M.path("start", "back2", via="zx")
    M.prop("block", 18, 11, height=1)
    M.prop("block", 4, 17)
    for x in range(14, 19):
        M.prop("coin", x, 6)
    M.scatter("decor", 10, 11, pic=0)       # tombstones
    M.scatter("decor", 6, 12, pic=1)        # jack-o'-lanterns
    M.scatter("decor", 8, 13, pic=2)        # dead trees
    M.scatter("rock", 5, 14)
    M.save("world_3")


if __name__ == "__main__":
    world_1()
    world_2()
    world_3()
