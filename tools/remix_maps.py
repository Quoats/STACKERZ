"""One pass that dresses the world 1-3 maps with the World Editor's newer
ground types and props.

Run once: python tools/remix_maps.py   (--dry: check every placement, write nothing)
It edits maps/world_1.json ... world_3.json in place and writes them in the
exact layout MapData.format uses, so the map scene and the World Editor read
them unchanged (and re-save them byte for byte). It keeps everything already on
a map and refuses to put a prop on a road (the cells a path's rail runs over),
on a node, on water or on another prop, and only repaints the theme's plain
ground. A map that already has any of the newer props is skipped, so running
it again changes nothing. (dev_world (DevWorld) is yours and is left alone.)
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
KNOWN = ["format", "name", "theme", "size", "height", "ground", "nodes", "paths", "props"]
NEW_PROPS = {"palm", "bush", "cactus", "mushroom", "crystal", "fence", "lamp", "grave", "sign"}


class Map:
    def __init__(self, name):
        self.name = name
        self.path = os.path.join(ROOT, "maps", name + ".json")
        self.d = json.load(open(self.path, encoding="utf-8"))
        self.ground = [list(r) for r in self.d["ground"]]
        self.w, self.h = self.d["size"]
        self.base = {"meadow": "g", "snow": "n", "haunt": "h", "cave": "c", "castle": "k"}.get(self.d["theme"], "g")
        self.added = []
        nodes = {n["id"]: tuple(n["cell"]) for n in self.d["nodes"]}
        self.keep_clear = set(nodes.values())
        for a, b in self.d["paths"]:
            if a in nodes and b in nodes:
                self.keep_clear.update(self.route(nodes[a], nodes[b]))

    @staticmethod
    def route(a, b):
        """Same as MapData.route: across first, then down / up."""
        out = [a]
        x, z = a
        while x != b[0]:
            x += 1 if b[0] > x else -1
            out.append((x, z))
        while z != b[1]:
            z += 1 if b[1] > z else -1
            out.append((x, z))
        return out

    def done_before(self):
        return any(p["type"] in NEW_PROPS for p in self.d["props"])

    def fail(self, what):
        raise SystemExit("%s: %s" % (self.name, what))

    def g(self, x, z):
        return self.ground[z][x] if 0 <= x < self.w and 0 <= z < self.h else "."

    def paint(self, x0, z0, rows, letter):
        """Repaint plain ground under a stencil ('#' = paint, anything else = skip).
        Cells on roads or under nodes, and non-plain ground, keep what they have."""
        n = 0
        for dz, row in enumerate(rows):
            for dx, c in enumerate(row):
                x, z = x0 + dx, z0 + dz
                if c == "#" and self.g(x, z) == self.base and (x, z) not in self.keep_clear:
                    self.ground[z][x] = letter
                    n += 1
        if n == 0:
            self.fail("painting %s at %d,%d changed nothing" % (letter, x0, z0))
        self.added.append("%s x%d" % (letter, n))

    def prop(self, type_, x, z, **extra):
        if (x, z) in self.keep_clear:
            self.fail("%s at %d,%d would sit on a road or a node" % (type_, x, z))
        if self.g(x, z) in ".pb":
            self.fail("%s at %d,%d would sit on %r" % (type_, x, z, self.g(x, z)))
        for p in self.d["props"]:
            if tuple(p["cell"]) == (x, z):
                self.fail("%s at %d,%d would share a cell with a %s" % (type_, x, z, p["type"]))
        p = {"type": type_, "cell": [x, z]}
        p.update(extra)
        self.d["props"].append(p)
        self.added.append("%s@%d,%d" % (type_, x, z))

    def props(self, type_, cells, **extra):
        for x, z in cells:
            self.prop(type_, x, z, **extra)

    def text(self):
        """The map in MapData.format's exact layout."""
        self.d["ground"] = ["".join(r) for r in self.ground]
        d = self.d
        dumps = json.dumps
        out = "{\n"
        out += '  "format": 1, "name": %s, "theme": %s, "size": %s,\n' % (dumps(d["name"]), dumps(d["theme"]), dumps(d["size"]))
        for k in d:
            if k not in KNOWN:
                out += "  %s: %s,\n" % (dumps(k), dumps(d[k]))
        for k in ("height", "ground"):
            out += '  "%s": [\n' % k + ",\n".join("    " + dumps(r) for r in d[k]) + "\n  ],\n"
        for k in ("nodes", "paths", "props"):
            out += '  "%s": [\n' % k + ",\n".join("    " + dumps(v) for v in d[k]) + "\n  ]" + (",\n" if k != "props" else "\n")
        out += "}\n"
        return out

    def save(self):
        open(self.path, "w", encoding="utf-8", newline="\n").write(self.text())
        print("%s: %s" % (self.name, ", ".join(self.added)))


def world_1(M):
    """Sunny Meadows: a flower meadow round the start, a little plaza with lamps
    at the Item House, an autumn grove up north, palms on the beach, mushrooms by
    Burrow Caves, a fence along the south shore, bushes and a welcome sign."""
    M.paint(3, 15, ["##########", "##########", " #########"], "f")
    M.paint(2, 8, ["####", "#.##", "####"], "t")
    M.props("lamp", [(3, 8), (5, 10)])
    M.paint(9, 1, ["#######", "#######"], "a")
    M.props("palm", [(10, 14), (12, 14)])
    M.props("mushroom", [(14, 11), (15, 10)])
    M.props("fence", [(14, 16), (15, 16), (16, 16), (17, 16), (18, 16), (19, 16)])
    M.props("bush", [(2, 11), (9, 12), (21, 9), (27, 9), (20, 16)])
    M.prop("sign", 3, 15, text="Sunny Meadows")


def world_2(M):
    """Frost Peaks: crystal ground and crystals by Crystal Depths, a plaza with
    lamps before the Ice Fortress, a fence along the frozen lake and a sign."""
    M.paint(3, 3, ["####", "####"], "y")
    M.props("crystal", [(4, 3), (3, 4), (6, 4)])
    M.paint(13, 8, ["#####"], "t")
    M.props("lamp", [(13, 8), (16, 8)])
    M.props("fence", [(14, 13), (15, 13), (16, 13), (17, 13)])
    M.prop("sign", 4, 15, text="Frost Peaks")


def world_3(M):
    """Spooky Hollow: a fenced graveyard by Graveyard Gate, swamp ground and
    purple mushrooms round Wailing Swamp, lamps at Creaky Manor, lava rock round
    the Phantom King's lair, autumn leaves up north, bushes and a sign."""
    M.props("grave", [(4, 16), (8, 16), (10, 16), (6, 15), (9, 15)])
    M.props("fence", [(3, 17), (5, 17), (6, 17), (7, 17), (8, 17), (9, 17)])
    M.paint(14, 9, ["#######", "#######", "#######", "#######"], "m")
    M.props("mushroom", [(15, 10), (19, 11), (16, 12)])
    M.props("lamp", [(7, 6), (9, 6)])
    M.paint(22, 12, ["#.###", "#.###", "#.###", "#.###"], "l")
    M.paint(9, 1, ["#######", "#######"], "a")
    M.props("bush", [(5, 3), (20, 4), (26, 8)])
    M.prop("sign", 2, 15, text="Spooky Hollow")


RECIPES = [world_1, world_2, world_3]


def main():
    dry = "--dry" in sys.argv
    for fn in RECIPES:
        M = Map(fn.__name__)
        if M.done_before():
            print("%s: already has the newer props, skipped" % fn.__name__)
            continue
        fn(M)
        if dry:
            print("%s: ok (%s)" % (fn.__name__, ", ".join(M.added)))
        else:
            M.save()


if __name__ == "__main__":
    main()
