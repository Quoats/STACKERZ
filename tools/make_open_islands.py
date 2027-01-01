"""The open islands: every island 3x as wide and deep, on rolling relief, with mountains, organic coasts
and narrow winding roads - built from each island's small hand-made layout (tools/island_sources/), so
everything placed by hand there (levels, houses, pipes, NPCs, enemies, chests, the Quoats memorial) keeps
its place on the bigger island.

    python tools/make_open_islands.py            # all islands into the scratchpad folder given by --out
    python tools/make_open_islands.py --write    # ...straight into maps/
    python tools/make_open_islands.py world_1 --write

The first run copies maps/*.json into tools/island_sources/ (the small layouts) and always builds from there,
so it can be run again and again while tuning. Edit a small layout there (or in the Island Editor, then copy it
back) and rerun to rebuild its island. Hand polish that only makes sense on the big island goes in POLISH below.

A rebuild keeps what the island's current map already holds that this tool doesn't make (see keep() below):
the flooded cave (its pond is found again, so the mouth follows a moved pond; a cave in a small layout is scaled
up to the big map), what fill_islands.py placed (seeds, warp pads, coins, enemies), green and blue coins and blue
switches, world trees and big trees, island crowns, and the 3D levels' doors and their paths. Single-cell ponds
are removed. The scenery it grows (step 6, per theme in KITS) keeps clear of all of those; the set dressing among it
(fences, lamps, hay, coops, banners, graves) is marked "dress": 1, so a rebuild makes it again instead of keeping it.

Flags (island names may be listed first; none = all eight):
    --write          write into maps/ (without it, into tools/island_preview/)
    --out DIR        write into DIR instead
    --keep-from DIR  read the maps to keep things from in DIR instead of maps/
    --no-keep        keep nothing: build only from tools/island_sources/ (the old behaviour)
    --force          write even though the rebuild would lose things (listed first)
    --help           this text
If a cave's pond is gone it stops and writes nothing, and --force can't override that. Anything else a rebuild
would lose is listed, and nothing is written (for any island) unless --force is given.
Check: python tools/test_islands_keep.py
"""
import json
import math
import os
import random
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAPS = os.path.join(ROOT, "maps")
SRC = os.path.join(ROOT, "tools", "island_sources")
ISLANDS = ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb"]
S = 3                 # each small cell becomes S x S cells
RELIEF_UNITS = 10     # MapData.RELIEF_UNITS: tenths of a height step
NEG = "abcdefghij"    # MapData height chars below 0

# Per theme: how tall its mountains get (in height steps, 0.6 units each), how rough the hills are, what its
# coast is, and what grows in its wilds (prop types scattered, densest far from the roads).
THEMES = {
    # peak: a mountain's height (steps of 0.6 units); hills: the rolling land's; peaks: how many mountains;
    # coast: the shore's ground; rock / cap: the heights' ground and the tallest peaks' (snow);
    # patches: [ground, noise scale, cut] painted where the noise is over the cut (the first that fits);
    # forest: what the woods are made of; wild: what stands about in the open; shore: on the beach;
    # flowers_on: grounds that get the odd flower prop
    "meadow": {"peak": 58, "hills": 9.0, "peaks": 5, "coast": "s", "rock": "r", "cap": "n",
               "patches": [["f", 0.05, 0.22], ["a", 0.035, 0.42]],
               "forest": ["tree", "tree", "tree", "bush", "mushroom", "tree"], "wild": ["tree", "bush", "rock", "flower", "hedge"],
               "shore": ["palm", "rock"], "flowers_on": "gf"},
    "snow": {"road": "t", "peak": 66, "hills": 10.0, "peaks": 6, "coast": "n", "rock": "r", "cap": "",
             "patches": [["i", 0.05, 0.38], ["y", 0.08, 0.6]],
             "forest": ["pine", "pine", "pine", "pine", "rock"], "wild": ["pine", "rock", "crystal"],
             "shore": ["rock"], "flowers_on": ""},
    "haunt": {"peak": 46, "hills": 8.0, "peaks": 5, "coast": "m", "rock": "r", "cap": "",
              "patches": [["m", 0.05, 0.28], ["a", 0.04, 0.4]],
              "forest": ["tree", "tree", "mushroom", "tree", "bush"], "wild": ["mushroom", "rock", "grave", "tree"],
              "shore": ["rock", "mushroom"], "flowers_on": ""},
    "castle": {"road": "t", "peak": 60, "hills": 9.0, "peaks": 5, "coast": "r", "rock": "r", "cap": "",
               "patches": [["r", 0.05, 0.3], ["l", 0.07, 0.62]],
               "forest": ["pine", "rock", "pine", "crystal"], "wild": ["rock", "crystal", "pine"],
               "shore": ["rock"], "flowers_on": ""},
    "west": {"peak": 50, "hills": 8.0, "peaks": 6, "coast": "s", "rock": "d", "cap": "",
             "patches": [["s", 0.05, 0.3], ["r", 0.06, 0.5]],
             "forest": ["cactus", "cactus", "bush", "rock"], "wild": ["cactus", "rock", "bush"],
             "shore": ["rock"], "flowers_on": ""},
    "pirate": {"peak": 44, "hills": 8.0, "peaks": 4, "coast": "s", "rock": "r", "cap": "",
               "patches": [["g", 0.045, 0.05], ["f", 0.07, 0.45]],
               "forest": ["palm", "palm", "palm", "bush", "tree"], "wild": ["palm", "bush", "rock", "flower"],
               "shore": ["palm", "rock"], "flowers_on": "gf"},
    "desert": {"road": "t", "peak": 48, "hills": 9.0, "peaks": 5, "coast": "s", "rock": "d", "cap": "",
               "patches": [["d", 0.04, 0.32], ["t", 0.08, 0.62]],
               "forest": ["palm", "cactus", "palm", "bush"], "wild": ["cactus", "rock", "cactus", "palm"],
               "shore": ["palm"], "flowers_on": ""},
    "alien": {"road": "t", "peak": 56, "hills": 10.0, "peaks": 6, "coast": "y", "rock": "y", "cap": "",
              "patches": [["y", 0.05, 0.38]],
              "forest": ["crystal", "mushroom", "crystal", "mushroom"], "wild": ["crystal", "mushroom", "rock"],
              "shore": ["crystal"], "flowers_on": ""},
}
# Per theme, how its scenery is set out (make_open_islands step 6): trees: what its woods and clumps are made of;
# under / fringe: beneath the trees and at the woods' edge (and how likely); skirt: round a clump's feet; pond: round
# a pond; outcrop: with a boulder; patch: the meadows' small things, patch_cut / patch_max: how much of the land is
# meadow and how thick; yard: what stands by each house; fence / lamps / banners / yards (graveyards) / snowmen /
# decor (the theme's own scenery pictures, how often): the set dressing it gets.
KITS = {
    "meadow": {"trees": ["tree", "tree", "tree", "tree", "tree"], "under": ["bush", "mushroom", "flower", "flower", "bush"],
               "under_p": 0.28, "fringe": ["bush", "flower", "flower", "flower", "mushroom"], "fringe_p": 0.32,
               "skirt": ["bush", "flower", "flower", "flower", "mushroom"], "pond": ["bush", "flower", "flower", "rock", "bush"],
               "outcrop": ["rock", "rock", "bush"], "patch": ["flower"], "patch_cut": 0.06, "patch_max": 0.45,
               "yard": ["hay", "coop", "hay"], "fence": True, "lamps": 10},
    "snow": {"wood": 0.75, "trees": ["pine"], "under": ["rock", "pine", "bush"], "under_p": 0.08, "fringe": ["rock", "bush"], "fringe_p": 0.07,
             "skirt": ["rock", "bush"], "pond": ["rock", "rock", "pine"], "outcrop": ["rock", "rock", "crystal"],
             "patch": ["rock", "crystal"], "patch_cut": 0.2, "patch_max": 0.12, "yard": [],
             "fence": True, "lamps": 10, "snowmen": 6},
    "haunt": {"trees": ["tree"], "under": ["mushroom", "mushroom", "bush"], "under_p": 0.26,
              "fringe": ["mushroom", "bush", "mushroom"], "fringe_p": 0.14, "skirt": ["mushroom", "bush", "rock"],
              "pond": ["mushroom", "bush", "rock", "mushroom"], "outcrop": ["rock", "rock", "grave"],
              "patch": ["mushroom"], "patch_cut": 0.16, "patch_max": 0.3, "yard": ["grave"],
              "fence": True, "lamps": 10, "yards": 2, "decor": 0.006},
    "castle": {"trees": ["pine"], "under": ["rock", "crystal", "crystal"], "under_p": 0.18, "fringe": ["rock", "crystal"], "fringe_p": 0.08,
               "skirt": ["rock", "crystal"], "pond": ["rock", "crystal", "rock"], "outcrop": ["rock", "rock", "crystal"],
               "patch": ["crystal", "crystal", "rock"], "patch_cut": 0.2, "patch_max": 0.2, "yard": [],
               "lamps": 10, "banners": True, "decor": 0.006},
    "west": {"wood": 0.4, "trees": ["cactus", "cactus", "cactus", "bush"], "under": ["bush", "rock"], "under_p": 0.04, "fringe": ["bush", "rock"],
             "fringe_p": 0.03, "skirt": ["bush", "rock", "bush"], "pond": ["bush", "bush", "rock", "palm"],
             "outcrop": ["rock", "rock", "cactus"], "patch": ["bush", "decor"], "patch_cut": 0.18, "patch_max": 0.05,
             "yard": ["hay", "hay", "hay"], "fence": True, "lamps": 10, "decor": 0.008},
    "pirate": {"wood": 0.8, "trees": ["palm", "palm", "palm", "tree"], "under": ["bush", "flower", "flower"], "under_p": 0.14,
               "fringe": ["bush", "flower", "flower"], "fringe_p": 0.18, "skirt": ["bush", "flower", "flower", "rock"],
               "pond": ["palm", "bush", "flower", "flower"], "outcrop": ["rock", "rock", "bush"],
               "patch": ["flower"], "patch_cut": 0.12, "patch_max": 0.42, "yard": ["hay"], "lamps": 10,
               "decor": 0.006},
    "desert": {"wood": 0.55, "trees": ["palm", "palm", "cactus"], "under": ["bush", "cactus"], "under_p": 0.05, "fringe": ["bush", "cactus"],
               "fringe_p": 0.04, "skirt": ["bush", "cactus", "rock"], "pond": ["palm", "palm", "bush", "bush"],
               "outcrop": ["rock", "rock", "cactus"], "patch": ["cactus", "bush"], "patch_cut": 0.18, "patch_max": 0.12,
               "yard": [], "lamps": 10, "decor": 0.008},
    "alien": {"trees": ["crystal", "mushroom", "crystal"], "under": ["mushroom"], "under_p": 0.14, "fringe": ["mushroom", "crystal"],
              "fringe_p": 0.08, "skirt": ["mushroom", "crystal"], "pond": ["crystal", "mushroom", "mushroom"],
              "outcrop": ["rock", "crystal"], "patch": ["mushroom", "crystal"], "patch_cut": 0.2, "patch_max": 0.16,
              "yard": [], "decor": 0.008},
}
# How far each kind spreads round its cell (in cells, grown to its open-island size: MapBuilder.GROW_SIZE at its
# biggest): two things never stand closer than their two spreads added up, so neither pokes into the other.
# A tree's is [its crown, its trunk]: crowns keep apart, low things may stand under a crown but not in its trunk.
FOOTPRINT = {"tree": (0.68, 0.2), "pine": (0.6, 0.2), "palm": (0.5, 0.15), "rock": (0.68, 0.68), "hedge": (0.75, 0.75),
             "bush": (0.4, 0.4), "cactus": (0.35, 0.35), "mushroom": (0.45, 0.45), "crystal": (0.45, 0.45),
             "coop": (0.45, 0.45), "fence": (0.5, 0.5), "hay": (0.35, 0.35), "grave": (0.3, 0.3), "sign": (0.3, 0.3),
             "lamp": (0.15, 0.15), "banner": (0.1, 0.1), "flower": (0.15, 0.15), "decor": (0.2, 0.2),
             "snowman": (0.25, 0.25), "coin": (0.2, 0.2), "block": (0.3, 0.3)}
DRESS = {"fence", "lamp", "hay", "coop", "banner", "grave"}  # (set dressing this tool places: marked "dress", made again)

# Each theme's place names: its town, and pools the mountains, woods, lakes and shores draw from.
AREA_NAMES = {
    "meadow": {"town": "Sproutvale", "woods": ["Whispering Woods", "Acorn Grove", "Mossy Thicket"],
               "peaks": ["Mount Clover", "Breezy Peak", "Bramble Crag", "Sunny Summit", "Pebble Peak"],
               "lakes": ["Lily Lake", "Duck Pond", "Frog Pool"], "shores": ["Seashell Shore", "Sunny Cove", "Driftwood Beach"]},
    "snow": {"town": "Frostford", "woods": ["Pinewhisper Forest", "Icicle Woods", "Snowberry Grove"],
             "peaks": ["Mount Shiver", "Frostfang Peak", "Glacier Crown", "Yeti's Tooth", "Snowcap Ridge", "Hailstone Peak"],
             "lakes": ["Frozen Mere", "Ice Pond", "Skate Lake"], "shores": ["Ice Floe Shore", "Penguin Bay", "Frostbite Beach"]},
    "haunt": {"town": "Gloomhaven", "woods": ["Creepy Copse", "Hollow Woods", "Witchwood"],
              "peaks": ["Bonepeak", "Crow's Crag", "Moonlit Tor", "Grim Ridge", "Gallows Hill"],
              "lakes": ["Murky Mere", "Bog Pool", "Ghostlight Lake"], "shores": ["Mist Shore", "Shipwreck Strand", "Ghostly Bay"]},
    "castle": {"town": "Emberkeep", "woods": ["Charred Pines", "Ashwood", "Cinder Thicket"],
               "peaks": ["Dragon's Spine", "Cinder Peak", "Obsidian Crag", "Scorch Summit", "Ember Ridge"],
               "lakes": ["Magma Moat", "Smoke Pool", "Ash Lake"], "shores": ["Basalt Shore", "Ember Bay", "Soot Strand"]},
    "west": {"town": "Dustwater", "woods": ["Cactus Flats", "Tumbleweed Patch", "Scrub Gulch"],
             "peaks": ["Buzzard Butte", "Red Rock Mesa", "Coyote Crag", "Sundown Peak", "Rattler Ridge", "Gold Gulch Hill"],
             "lakes": ["Oasis Pond", "Watering Hole", "Mule Lake"], "shores": ["Dusty Shore", "Horseshoe Bay", "Prospector's Beach"]},
    "pirate": {"town": "Port Plunder", "woods": ["Palm Grove", "Parrot Jungle", "Coconut Thicket"],
               "peaks": ["Skull Rock", "Cannon Hill", "Lookout Peak", "Parrot Perch"],
               "lakes": ["Blue Lagoon", "Rum Pool", "Mermaid Pond"], "shores": ["Treasure Beach", "Smuggler's Cove", "Coconut Shore"]},
    "desert": {"town": "Mirage Town", "woods": ["Oasis Palms", "Scrubland", "Thorny Patch"],
               "peaks": ["Sphinx Dune", "Sunscorch Mesa", "Scorpion Ridge", "Sandstorm Peak", "Pharaoh's Tor"],
               "lakes": ["The Oasis", "Mirage Pool", "Camel Spring"], "shores": ["Glass Shore", "Salt Flats", "Sunbaked Beach"]},
    "alien": {"town": "Zorb City", "woods": ["Crystal Thicket", "Spore Garden", "Glowshroom Grove"],
              "peaks": ["Mount Zorb", "Crater Rim", "Beacon Peak", "Glowcap Ridge", "Quasar Crag", "Nebula Spire"],
              "lakes": ["Goo Lake", "Plasma Pool", "Slime Springs"], "shores": ["Starlight Shore", "Meteor Bay", "Comet Beach"]},
}

# Where each island lies on the one sea, in cells (each is 132 x 90): the same as MapScreen.LAYOUT. Neighbours
# along the chain sit straight east-west or north-south of each other, so their bridges meet across the water.
SEA = {"world_1": (0, 0), "world_2": (165, -20), "world_3": (330, 10), "dragon_roost": (345, 140),
       "wild_west": (180, 160), "pirate_cove": (15, 140), "sunscorch_desert": (30, 275), "planet_zorb": (250, 300)}

GROW = {"tree", "pine", "palm", "bush", "rock", "flower", "mushroom", "crystal", "cactus", "hedge"}
CLEAR = 3    # cells round a node, a road or a pool that stay flat (no relief)
RAMP = 9     # ...then the hills rise over this many cells


# --- noise -------------------------------------------------------------------

class Noise:
    """Smooth value noise (fBm) from a seed: the same island every run."""

    def __init__(self, seed):
        rnd = random.Random(seed)
        self.perm = list(range(256))
        rnd.shuffle(self.perm)
        self.vals = [rnd.random() * 2.0 - 1.0 for _ in range(256)]

    def _v(self, x, z):
        return self.vals[self.perm[(self.perm[x & 255] + z) & 255]]

    def value(self, x, z):
        x0, z0 = math.floor(x), math.floor(z)
        fx, fz = x - x0, z - z0
        fx, fz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
        a = self._v(x0, z0) + (self._v(x0 + 1, z0) - self._v(x0, z0)) * fx
        b = self._v(x0, z0 + 1) + (self._v(x0 + 1, z0 + 1) - self._v(x0, z0 + 1)) * fx
        return a + (b - a) * fz

    def fbm(self, x, z, octaves=4):
        total, amp, freq, norm = 0.0, 1.0, 1.0, 0.0
        for _ in range(octaves):
            total += self.value(x * freq, z * freq) * amp
            norm += amp
            amp *= 0.5
            freq *= 2.0
        return total / norm


# --- helpers -----------------------------------------------------------------

def char_height(c):
    return -(NEG.index(c) + 1) if c in NEG else int(c)


def height_char(v):
    return NEG[-v - 1] if v < 0 else str(v)


def dist_field(w, d, seeds):
    """Steps (8-way, diagonals 1.4) from every cell to the nearest seed cell."""
    import heapq
    INF = 1e9
    dist = [[INF] * w for _ in range(d)]
    q = []
    for (x, z) in seeds:
        if 0 <= x < w and 0 <= z < d and dist[z][x] > 0:
            dist[z][x] = 0.0
            q.append((0.0, x, z))
    heapq.heapify(q)
    while q:
        dd, x, z = heapq.heappop(q)
        if dd > dist[z][x]:
            continue
        for dx, dz, c in ((1, 0, 1), (-1, 0, 1), (0, 1, 1), (0, -1, 1), (1, 1, 1.4), (1, -1, 1.4), (-1, 1, 1.4), (-1, -1, 1.4)):
            nx, nz = x + dx, z + dz
            if 0 <= nx < w and 0 <= nz < d and dd + c < dist[nz][nx]:
                dist[nz][nx] = dd + c
                heapq.heappush(q, (dd + c, nx, nz))
    return dist


def smooth(v):
    v = max(0.0, min(1.0, v))
    return v * v * (3 - 2 * v)


def route(a, b, ground, height, noise, W, D):
    """The cheapest way from a to b over the cells (A*): water is out (bridges are fine), a step of two or more is
    out, a step of one costs extra, and a little noise makes the road wander instead of running straight."""
    import heapq
    best = {a: 0.0}
    came = {}
    q = [(0.0, a)]
    while q:
        _, c = heapq.heappop(q)
        if c == b:
            break
        x, z = c
        for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
            nx, nz = x + dx, z + dz
            if not (0 <= nx < W and 0 <= nz < D) or ground[nz][nx] in ".w":
                continue
            step = abs(height[nz][nx] - height[z][x])
            if step > 1:
                continue
            if dx and dz:  # (a diagonal: only where both cells beside it are open and level with it)
                if ground[z][nx] in ".w" or ground[nz][x] in ".w" or step or height[z][nx] != height[z][x]                         or height[nz][x] != height[z][x]:
                    continue
            cost = best[c] + (1.41 if dx and dz else 1.0) + step * 6.0 + (noise.value(nx * 0.35, nz * 0.35) + 1.0) * 0.6
            if cost < best.get((nx, nz), 1e18):
                best[(nx, nz)] = cost
                came[(nx, nz)] = c
                heapq.heappush(q, (cost + abs(nx - b[0]) + abs(nz - b[1]), (nx, nz)))
    if b not in came and a != b:
        return []  # (no way round: the island's own pipes and bridges have to do)
    out = [b]
    while out[-1] != a:
        out.append(came[out[-1]])
    return out


def simplify(pts, tol):
    """The fewest corners that keep a line of cells within `tol` cells of where it went (Douglas-Peucker)."""
    if len(pts) < 3:
        return list(pts)
    (x0, z0), (x1, z1) = pts[0], pts[-1]
    L = math.hypot(x1 - x0, z1 - z0) or 1e-9
    far, at = 0.0, 0
    for i in range(1, len(pts) - 1):
        d = abs((x1 - x0) * (z0 - pts[i][1]) - (x0 - pts[i][0]) * (z1 - z0)) / L
        if d > far:
            far, at = d, i
    if far <= tol:
        return [pts[0], pts[-1]]
    return simplify(pts[:at + 1], tol)[:-1] + simplify(pts[at:], tol)


def line_cells(a, b):
    """Cells on a straight line from a to b (both ends included)."""
    (x0, z0), (x1, z1) = a, b
    n = max(abs(x1 - x0), abs(z1 - z0), 1)
    return [(round(x0 + (x1 - x0) * i / n), round(z0 + (z1 - z0) * i / n)) for i in range(n + 1)]


# --- the island ---------------------------------------------------------------

def build(name, keep_dir=MAPS):
    """The island from its small layout. keep_dir: where its map is now, whose kept things (the 3D levels' doors,
    coins, seeds, world trees...) the scenery keeps clear of (None: nothing)."""
    old_path = os.path.join(keep_dir, name + ".json") if keep_dir else None
    old_map = json.load(open(old_path, encoding="utf-8")) if old_path and os.path.exists(old_path) else None
    if old_map:  # (added since where nothing grows: the scenery's dice fall just as they did without it)
        old_map["nodes"] = [n for n in old_map["nodes"] if not n.get("added")]
        old_map["paths"] = [q for q in old_map["paths"] if all(any(n["id"] == e for n in old_map["nodes"]) for e in q[:2])]
        old_map["entities"] = [e for e in old_map.get("entities", []) if e.get("src") != "seeds"]  # (spread_seeds.py)
    small = json.load(open(os.path.join(SRC, name + ".json"), encoding="utf-8"))
    theme = small.get("theme", "meadow")
    T = THEMES.get(theme, THEMES["meadow"])
    w0, d0 = small["size"]
    W, D = w0 * S, d0 * S
    seed = sum(ord(c) * (i + 1) for i, c in enumerate(name))
    noise = Noise(seed)
    warp = Noise(seed + 1)
    rnd = random.Random(seed + 2)
    g0 = [row.ljust(w0, ".")[:w0] for row in small["ground"]]
    h0 = [[char_height(c) for c in row.ljust(w0, "0")[:w0]] for row in small["height"]]
    base = {"meadow": "g", "snow": "n", "haunt": "h", "castle": "k", "west": "d", "pirate": "s", "desert": "s", "alien": "z"}.get(theme, "g")

    def big(c):
        return (int(c[0]) * S + S // 2, int(c[1]) * S + S // 2)

    def small_at(fx, fz):
        """The small cell under a point (in small-cell units), clamped."""
        return min(max(int(math.floor(fx)), 0), w0 - 1), min(max(int(math.floor(fz)), 0), d0 - 1)

    # 1. ground and heights: each big cell reads the small cell under it, through a gentle warp, so the coast,
    #    the cliffs and the edges between grounds wander instead of running in straight lines.
    ground = [["."] * W for _ in range(D)]
    height = [[0] * W for _ in range(D)]
    for z in range(D):
        for x in range(W):
            fx = (x + 0.5) / S + warp.fbm(x * 0.09, z * 0.09, 3) * 0.75
            fz = (z + 0.5) / S + warp.fbm(x * 0.09 + 40.0, z * 0.09 + 40.0, 3) * 0.75
            sx, sz = small_at(fx, fz)
            g = g0[sz][sx]
            if g == "p":
                g = base  # (roads are drawn again below, narrow)
            ground[z][x] = g
            height[z][x] = h0[sz][sx]
    # bridges and pools stay exactly where they were (a warp would tear a bridge or spill a pool)
    for sz in range(d0):
        for sx in range(w0):
            if g0[sz][sx] in "bw":
                for z in range(sz * S, sz * S + S):
                    for x in range(sx * S, sx * S + S):
                        ground[z][x] = g0[sz][sx]
                        height[z][x] = h0[sz][sx]

    # 1b. lakes: water inside the island (not joined to the open sea) is a pool you can swim in, its rim at the
    #     height of the land round it - only the sea round the island is the deadly kind
    seen = set()
    for z0 in range(D):
        for x0 in range(W):
            if ground[z0][x0] != "." or (x0, z0) in seen:
                continue
            stack, cells, edge = [(x0, z0)], [], False
            seen.add((x0, z0))
            while stack:
                x, z = stack.pop()
                cells.append((x, z))
                if x in (0, W - 1) or z in (0, D - 1):
                    edge = True
                for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, nz = x + dx, z + dz
                    if 0 <= nx < W and 0 <= nz < D and (nx, nz) not in seen and ground[nz][nx] == ".":
                        seen.add((nx, nz))
                        stack.append((nx, nz))
            if edge:
                continue
            rim = [height[z + dz][x + dx] for x, z in cells for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1))
                   if 0 <= x + dx < W and 0 <= z + dz < D and ground[z + dz][x + dx] != "."]
            lv = min(rim) if rim else 0
            for x, z in cells:
                ground[z][x] = "w"
                height[z][x] = lv

    # 2. nodes: each on a flat pad of its small cell's height and ground
    nodes = []
    pads = set()
    for n in small["nodes"]:
        n = dict(n)
        sc = n["cell"]
        c = big(sc)
        n["cell"] = [c[0], c[1]]
        nodes.append(n)
        g = g0[sc[1]][sc[0]]
        for z in range(c[1] - 1, c[1] + 2):
            for x in range(c[0] - 1, c[0] + 2):
                ground[z][x] = base if g == "p" else g
                height[z][x] = h0[sc[1]][sc[0]]
                pads.add((x, z))

    # 2b. bridges: for each island a pipe leads to, a wide plank bridge from the coast straight out toward it to
    #     the map's edge, a crossing at its end (a pipe of kind "bridge": WorldMap moves the group across, arriving
    #     at the other island's bridge), opened by whatever opens the pipe. The span over the open sea between the
    #     two ends is scenery (WorldMap._bridge_spans).
    here = SEA.get(name)
    extra_paths = []
    for pn in list(small["nodes"]):
        to = str(pn.get("to", ""))
        other = to.replace("res://maps/", "").replace(".json", "")
        if pn.get("type") != "pipe" or here is None or other not in SEA:
            continue
        there = SEA[other]
        dx, dz = there[0] - here[0], there[1] - here[1]
        across = abs(dx) >= abs(dz)  # (the bridge runs east-west)
        sgn = (1 if dx > 0 else -1) if across else (1 if dz > 0 else -1)
        if across:  # the row both islands share, in the middle of their overlap
            lo, hi = max(here[1], there[1]), min(here[1] + D, there[1] + D)
            want = min(max((lo + hi) // 2 - here[1], 4), D - 5)
        else:
            lo, hi = max(here[0], there[0]), min(here[0] + W, there[0] + W)
            want = min(max((lo + hi) // 2 - here[0], 4), W - 5)
        found = None
        for off in sorted(range(-14, 15), key=abs):
            line = want + off
            if not (4 <= line < (D - 4 if across else W - 4)):
                continue
            span = range(W - 1, -1, -1) if (across and sgn > 0) else range(W) if across else \
                range(D - 1, -1, -1) if sgn > 0 else range(D)
            for k in span:
                g = ground[line][k] if across else ground[k][line]
                if g != ".":
                    found = (line, k)
                    break
            if found:
                break
        if not found:
            continue
        line, coast = found
        end = (W - 3 if sgn > 0 else 2) if across else (D - 3 if sgn > 0 else 2)
        k = coast if (end - coast) * sgn > 0 else end  # (land right to the edge: just the crossing's pad)
        while k != end + sgn:
            for w in (-1, 0, 1):
                x, z = (k, line + w) if across else (line + w, k)
                if 0 <= x < W and 0 <= z < D and (ground[z][x] == "." or k == end or abs(k - end) <= 1):
                    ground[z][x] = "b"
                    height[z][x] = 0
            k += sgn
        cell = [end, line] if across else [line, end]
        bid = "bridge_" + other
        nodes.append({"id": bid, "type": "pipe", "kind": "bridge", "to": to, "cell": cell})
        for x in range(cell[0] - 1, cell[0] + 2):
            for z in range(cell[1] - 1, cell[1] + 2):
                if 0 <= x < W and 0 <= z < D:
                    ground[z][x] = "b"
                    height[z][x] = 0
                    pads.add((x, z))
        for pr in small["paths"]:  # (opened as the pipe is)
            if pr[1] == pn["id"]:
                extra_paths.append([pr[0], bid])
            elif pr[0] == pn["id"]:
                extra_paths.append([bid, pr[1]])

    # 3. roads: winding dirt roads between the places that are linked (the map's paths), and from every other
    #    node to the nearest one - routed round cliffs and the sea (a step of one is fine: it becomes a ramp)
    roads = set()
    by_id = {n["id"]: tuple(n["cell"]) for n in nodes}
    links = [(by_id[a], by_id[b]) for a, b in (tuple(p[:2]) for p in small["paths"] + extra_paths) if a in by_id and b in by_id]
    linked = {c for l in links for c in l}
    for n in nodes:
        c = tuple(n["cell"])
        if c not in linked or n["type"] in ("house", "minigame", "pipe", "start"):
            others = [o for o in by_id.values() if o != c]
            if others:
                links.append((c, min(others, key=lambda o: (o[0] - c[0]) ** 2 + (o[1] - c[1]) ** 2)))
    ways = {}
    for a, b in links:
        cells = route(a, b, ground, height, noise, W, D)
        roads.update(cells)
        ways[(a, b)] = cells
    road = T.get("road", "p")
    for (x, z) in roads:
        if ground[z][x] not in ".bw":
            ground[z][x] = road
    # a road crossing a step is a ramp: both sides of the step stay as they are, the road cell itself slopes
    shape = [["."] * W for _ in range(D)]
    for (x, z) in roads:
        h = height[z][x]
        if any(0 <= x + dx < W and 0 <= z + dz < D and height[z + dz][x + dx] < h and (x + dx, z + dz) in roads
               for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            shape[z][x] = "r"
    # the rails between linked nodes follow their road: its corners, stored with the path
    paths = []
    for pr in small["paths"] + extra_paths:
        a, b = by_id.get(pr[0]), by_id.get(pr[1])
        cells = ways.get((a, b)) or list(reversed(ways.get((b, a), [])))
        if len(cells) < 3:
            paths.append(pr[:2])
            continue
        cells = list(reversed(cells)) if cells[0] != a else cells  # (route() returns them b first)
        corners = [list(c) for c in simplify(cells, 1.1)[1:-1]]
        paths.append([pr[0], pr[1], corners])

    # 4. relief everywhere on land: broad hills, rolling slopes, bumps, and tall rocky mountains in the wildest
    #    spots - only the coast eases down to a beach, and roads and level pads are smoothed, not flattened away
    land = [[ground[z][x] != "." for x in range(W)] for z in range(D)]
    placed = set(pads) | roads
    for z in range(D):
        for x in range(W):
            if ground[z][x] in "bw":
                placed.add((x, z))
    for e in small.get("entities", []) + small.get("props", []):
        if e.get("type") not in GROW:
            placed.add(big(e["cell"]))
    d_flat = dist_field(W, D, placed)
    d_sea = dist_field(W, D, [(x, z) for z in range(D) for x in range(W) if not land[z][x]] +
                       [(x, -1) for x in range(W)] + [(x, D) for x in range(W)] + [(-1, z) for z in range(D)] + [(W, z) for z in range(D)])
    wild = [[smooth((d_flat[z][x] - 2.0) / 10.0) * smooth((d_sea[z][x] - 2.0) / 9.0) for x in range(W)] for z in range(D)]
    peaks = []
    cand = sorted(((wild[z][x] * min(d_flat[z][x], 30) + noise.value(x * 0.21, z * 0.21) * 3.0, x, z)
                   for z in range(D) for x in range(W) if land[z][x]), reverse=True)
    for score, x, z in cand:
        if len(peaks) >= T.get("peaks", 5) or score < 5.0:
            break
        if all((x - px) ** 2 + (z - pz) ** 2 > 24 ** 2 for px, pz, _ in peaks):
            peaks.append((x, z, min(d_flat[z][x] + 8, d_sea[z][x] + 4, 26) * 1.25 + 6))
    hills_amp = T["hills"]

    def corner_min(f, vx, vz):
        vals = [f[z][x] for z in (vz - 1, vz) for x in (vx - 1, vx) if 0 <= x < W and 0 <= z < D]
        return min(vals) if vals else 0.0

    def raw(vx, vz):
        """The landscape at a corner before the roads and pads are eased in (steps)."""
        sea = smooth((corner_min(d_sea, vx, vz) - 1.0) / 12.0)
        broad = (noise.fbm(vx * 0.028, vz * 0.028, 3) * 0.5 + 0.5) * hills_amp * 2.0
        roll = noise.fbm(vx * 0.075 + 9.0, vz * 0.075 + 9.0, 3) * hills_amp * 0.8
        bump = noise.value(vx * 0.33 + 3.0, vz * 0.33) * 0.9
        mount = 0.0
        for px, pz, r in peaks:
            dd = math.sqrt((vx - px) ** 2 + (vz - pz) ** 2) / r
            if dd < 1.0:
                ridge = 1.0 - abs(noise.fbm(vx * 0.09 + 70.0, vz * 0.09, 3))  # (rocky ridges, not a smooth dome)
                crag = max(0.0, noise.fbm(vx * 0.25 + 5.0, vz * 0.25, 2)) * 6.0  # (outcrops: rock faces)
                mount = max(mount, (1.0 - dd) ** 1.5 * T["peak"] * (0.6 + 0.4 * ridge) + crag * (1.0 - dd))
        wv = corner_min(wild, vx, vz)
        return max(0.0, broad + roll + bump) * sea + mount * wv

    R = [[raw(vx, vz) for vx in range(W + 1)] for vz in range(D + 1)]
    # the roads and pads: a blurred landscape under them (gentle slopes you can walk and see along), eased into
    # the rest over a few cells; a pad's corners all one height (it stands level)
    blur = [row[:] for row in R]
    for _ in range(4):
        nb = [row[:] for row in blur]
        for vz in range(D + 1):
            for vx in range(W + 1):
                acc, n = 0.0, 0
                for dz in (-2, -1, 0, 1, 2):
                    for dx in (-2, -1, 0, 1, 2):
                        if 0 <= vx + dx <= W and 0 <= vz + dz <= D:
                            acc += blur[vz + dz][vx + dx]
                            n += 1
                nb[vz][vx] = acc / n
        blur = nb
    relief = [[0.0] * (W + 1) for _ in range(D + 1)]
    for vz in range(D + 1):
        for vx in range(W + 1):
            t = smooth((corner_min(d_flat, vx, vz) - 0.5) / 4.0)  # 0 on a road or pad, 1 four cells off
            relief[vz][vx] = blur[vz][vx] * (1.0 - t) * 0.85 + R[vz][vx] * t
    for n in nodes:  # (each pad level, at its middle's height)
        cx, cz = n["cell"]
        mid = sum(relief[vz][vx] for vz in range(cz - 1, cz + 3) for vx in range(cx - 1, cx + 3)) / 16.0
        for vz in range(cz - 1, cz + 3):
            for vx in range(cx - 1, cx + 3):
                relief[vz][vx] = mid
    for e in small.get("entities", []) + small.get("props", []):  # (whatever was placed by hand stands level)
        if e.get("type") in GROW:
            continue
        cx, cz = big(e["cell"])
        mid = (relief[cz][cx] + relief[cz][cx + 1] + relief[cz + 1][cx] + relief[cz + 1][cx + 1]) / 4.0
        for vz, vx in ((cz, cx), (cz, cx + 1), (cz + 1, cx), (cz + 1, cx + 1)):
            relief[vz][vx] = mid
    for z in range(D):  # (pools and bridges level too)
        for x in range(W):
            if ground[z][x] in "bw":
                lv = min(relief[z][x], relief[z][x + 1], relief[z + 1][x], relief[z + 1][x + 1])
                for vz, vx in ((z, x), (z, x + 1), (z + 1, x), (z + 1, x + 1)):
                    relief[vz][vx] = min(relief[vz][vx], lv)
    # the beach: corners touching the sea dip under the water, so the sand runs down into it
    for vz in range(D + 1):
        for vx in range(W + 1):
            cells = [(x, z) for z in (vz - 1, vz) for x in (vx - 1, vx)]
            if any(not (0 <= x < W and 0 <= z < D) or not land[z][x] for x, z in cells) and \
                    not any(0 <= x < W and 0 <= z < D and ground[z][x] in "bw" for x, z in cells):
                relief[vz][vx] = -1.0 - max([height[z][x] for x, z in cells if 0 <= x < W and 0 <= z < D] + [0])
    for vz in range(D + 1):
        for vx in range(W + 1):
            relief[vz][vx] = round(relief[vz][vx] * RELIEF_UNITS) / RELIEF_UNITS

    def cell_h(x, z):  # (how high a cell's middle stands, in steps)
        return height[z][x] + (relief[z][x] + relief[z][x + 1] + relief[z + 1][x] + relief[z + 1][x + 1]) / 4.0

    def cell_slope(x, z):
        k = (relief[z][x], relief[z][x + 1], relief[z + 1][x], relief[z + 1][x + 1])
        return max(k) - min(k)

    # 5. the ground: the coast's sand, patches of the theme's other grounds by noise (meadows, groves, dirt),
    #    rock on the heights and steep sides, snow on the tallest peaks
    top = max([cell_h(x, z) for z in range(D) for x in range(W) if land[z][x]] or [1.0])
    for z in range(D):
        for x in range(W):
            g = ground[z][x]
            if g in ".bw" or (x, z) in placed:
                continue
            near_sea = any(not (0 <= x + dx < W and 0 <= z + dz < D) or ground[z + dz][x + dx] == "."
                           for dx in (-1, 0, 1) for dz in (-1, 0, 1))
            h = cell_h(x, z)
            if near_sea or (d_sea[z][x] < 3.5 and h < 2.0 and noise.value(x * 0.3, z * 0.3) > -0.4):
                ground[z][x] = T["coast"]
                continue
            if T.get("cap") and h > top * 0.8 + noise.value(x * 0.4, z * 0.4) * 2.0:
                ground[z][x] = T["cap"]
                continue
            if h > top * 0.5 + noise.value(x * 0.3, z * 0.3) * 3.0 or cell_slope(x, z) > 4.0:
                ground[z][x] = T.get("rock", "r")
                continue
            if g != base:
                continue  # (a ground the small layout chose on purpose)
            for i, (patch, freq, cut) in enumerate(T.get("patches", [])):
                if noise.fbm(x * freq + 100.0 + i * 37.0, z * freq + 50.0 + i * 11.0, 3) > cut:
                    ground[z][x] = patch
                    break

    # 6. props: the hand-placed ones where they were (the memorial's flowers and lamp right beside it, as made),
    #    each growing thing joined by a few more of its kind; then the scenery in passes, each with its own dice so
    #    tuning one leaves the others be: dressing by the roads, houses and ponds, rock outcrops on the slopes and at
    #    the mountains' feet, woods dense in their middle and thinning into bushes and flowers at their edges, clumps
    #    of trees out in the open, clusters on the beaches, flower meadows in patches (all by noise and spacing, not
    #    a dice roll per cell) - never on a road, a pad, a pool, in front of a level, or on anything placed
    K = KITS.get(theme, KITS["meadow"])
    reserved = set()
    feet = []  # (a world tree's foot: the scenery stays clear of it)
    if old_map is not None and old_map.get("size") == [W, D]:
        ids = {n["id"] for n in nodes}
        cells_of = {n["id"]: tuple(n["cell"]) for n in old_map.get("nodes", [])}
        for n in old_map.get("nodes", []):  # (the other passes' nodes, the 3D levels' doors: a pad each)
            if n["id"] not in ids:
                cx, cz = n["cell"]
                reserved.update((cx + dx, cz + dz) for dx in (-1, 0, 1) for dz in (-1, 0, 1))
        for p in old_map.get("paths", []):  # (...and the paths to them)
            if p[0] in ids and p[1] in ids or p[0] not in cells_of or p[1] not in cells_of:
                continue
            pts = [cells_of[p[0]]] + [tuple(c) for c in (p[2] if len(p) > 2 else [])] + [cells_of[p[1]]]
            for a, b in zip(pts, pts[1:]):
                reserved.update(line_cells(a, b))
        for e in old_map.get("entities", []):
            reserved.add(tuple(e["cell"]))
        for p in old_map.get("props", []):
            if p.get("type") in TREE_FOOT:
                feet.append((tuple(p["cell"]), TREE_FOOT[p["type"]] + 1))
            elif p.get("type") not in SCENERY and not p.get("dress"):
                reserved.add(tuple(p["cell"]))
    taken = set(pads) | roads | {big(e["cell"]) for e in small.get("entities", [])} | reserved
    props = []
    grave = next((p for p in small["props"] if p.get("type") == "grave" and "Quoats" in str(p.get("text", ""))), None)
    node_cells = [tuple(n["cell"]) for n in nodes] + [tuple(n["cell"]) for n in (old_map or {}).get("nodes", [])
                                                     if n["id"] not in {m["id"] for m in nodes}]
    # in front of a level (the camera's side, south) nothing tall: its door stays in sight
    front = {(cx + dx, cz + dz) for cx, cz in node_cells for dx in range(-2, 3) for dz in range(2, 6)}
    keep_off = set(pads) | roads | reserved | {big(e["cell"]) for e in small.get("entities", [])}
    for z in range(D):
        for x in range(W):
            if ground[z][x] == "b":
                keep_off.add((x, z))
    for e in small.get("props", []):
        if e.get("type") not in GROW:
            keep_off.add(big(e["cell"]))
    d_keep = dist_field(W, D, keep_off)  # (how far from a road, a pad or anything placed)
    d_road = dist_field(W, D, roads)
    pools = [(x, z) for z in range(D) for x in range(W) if ground[z][x] == "w"]
    d_pool = dist_field(W, D, pools) if pools else [[1e9] * W for _ in range(D)]
    TALL = {"tree", "pine", "palm", "cactus", "crystal", "hedge", "coop", "banner", "lamp"}

    def coastal(x, z):  # (the beach: where the coast's ground is the island's own too, only that near the sea)
        return ground[z][x] == T["coast"] and (T["coast"] != base or d_sea[z][x] < 4.5)

    def rocky(x, z):  # (the heights' rock: where it's the island's own ground too, only up high or steep)
        return ground[z][x] == T.get("rock", "r") and (T.get("rock", "r") != base or cell_h(x, z) > top * 0.5
                                                       or cell_slope(x, z) > 4.0)

    def free(c, flat=1.8):
        x, z = c
        return (0 <= x < W and 0 <= z < D and land[z][x] and ground[z][x] not in "bw" and c not in roads and c not in taken
                and cell_slope(x, z) < flat and not rocky(x, z) and ground[z][x] != T.get("cap")
                and not any(abs(x - f[0]) <= r and abs(z - f[1]) <= r for f, r in feet))

    feet_at = {}  # (cell -> how far round it, in cells, what stands there spreads: FOOTPRINT)

    def put(p, c):
        q = dict(p)
        q["cell"] = [c[0], c[1]]
        props.append(q)
        taken.add(c)
        feet_at[c] = FOOTPRINT.get(str(p.get("type", "")), (0.3, 0.3))

    def overlaps(t, c):  # (would it stand into something already there - a canopy, a boulder, a hedge?)
        top_n, foot_n = FOOTPRINT.get(t, (0.3, 0.3))
        for dx in (-2, -1, 0, 1, 2):
            for dz in (-2, -1, 0, 1, 2):
                o = feet_at.get((c[0] + dx, c[1] + dz))
                if o is None:
                    continue
                # (two crowns mustn't meet; anything under a crown only keeps clear of the trunk)
                r = top_n + o[0] if top_n > foot_n and o[0] > o[1] else foot_n + o[1]
                if dx * dx + dz * dz < r * r - 1e-6:
                    return True
        return False

    for c in reserved:  # (the coins, seeds, doors... kept from the map: nothing big leans over them)
        feet_at.setdefault(c, (0.25, 0.25))

    def grow(t, c):  # (scenery: tall things never in front of a level, nothing into its neighbour)
        if (t in TALL and c in front) or overlaps(t, c):
            return False
        if t in DRESS:
            put({"type": t, "dress": 1}, c)
        elif t == "decor":
            put({"type": "decor", "pic": dice[0].choice(K["pics"])}, c)
        else:
            put({"type": t}, c)
        return True

    for p in small["props"]:
        sc = p["cell"]
        if grave is not None and p is not grave and abs(sc[0] - grave["cell"][0]) <= 1 and abs(sc[1] - grave["cell"][1]) <= 1:
            gc = big(grave["cell"])  # (the memorial as it was made: its neighbours stay its neighbours)
            put(p, (gc[0] + sc[0] - grave["cell"][0], gc[1] + sc[1] - grave["cell"][1]))
            continue
        c = big(sc)
        if p.get("type") == "fence":  # (a fence runs on across the whole stretch)
            across = bool(p.get("across", False))
            for k in range(-1, 2):
                put(p, (c[0], c[1] + k) if across else (c[0] + k, c[1]))
            continue
        put(p, c)
        if p.get("type") in GROW:
            for _ in range(rnd.randint(1, 3)):
                o = (c[0] + rnd.randint(-2, 2), c[1] + rnd.randint(-2, 2))
                if free(o) and not overlaps(p["type"], o):
                    put({"type": p["type"]}, o)
    K = dict(K, pics=sorted({int(p.get("pic", 0)) for p in small["props"] if p.get("type") == "decor"}) or [0])
    dice = [random.Random(seed * 31 + k) for k in range(12)]  # (each pass its own)

    def shuffled(cells, r):
        cells = list(cells)
        r.shuffle(cells)
        return cells

    # spacing: what's already grown near a cell, by kind (Poisson-like: a new one only so far from the last)
    near_grid = {}

    def mark(c, kind):
        near_grid.setdefault((c[0] // 4, c[1] // 4), []).append((c, kind))

    def crowded(c, kind, r):
        gx, gz = c[0] // 4, c[1] // 4
        for bx in (gx - 1, gx, gx + 1):
            for bz in (gz - 1, gz, gz + 1):
                for o, k in near_grid.get((bx, bz), ()):
                    if k == kind and (o[0] - c[0]) ** 2 + (o[1] - c[1]) ** 2 < r * r:
                        return True
        return False

    def place(t, c, kind=None, r=0.0):
        if (kind and crowded(c, kind, r)) or not grow(t, c):
            return False
        if kind:
            mark(c, kind)
        return True

    open_land = [(x, z) for z in range(D) for x in range(W) if land[z][x]]
    for p in props:
        if p.get("type") == "lamp":
            mark(tuple(p["cell"]), "lamp")

    # 6a. the town: fences along the straight stretches of road round it, lamps at its crossroads and beside each
    #     level's door, and by the houses the theme's farmyard (hay, a coop), its snowmen or its banners
    start = next((tuple(n["cell"]) for n in nodes if n["type"] == "start"), (W // 2, D // 2))
    homes = [tuple(n["cell"]) for n in nodes if n["type"] in ("house", "minigame")]
    town = [h for h in homes if (h[0] - start[0]) ** 2 + (h[1] - start[1]) ** 2 < 30 ** 2]
    t_r = min(max([math.hypot(h[0] - start[0], h[1] - start[1]) for h in town] + [8.0]) + 5, 22) + 4
    t_x = (start[0] + sum(h[0] for h in town)) / (1 + len(town))
    t_z = (start[1] + sum(h[1] for h in town)) / (1 + len(town))
    lamps = 0
    if K.get("fence"):
        r = dice[1]
        for (x, z) in sorted(roads):
            if math.hypot(x - t_x, z - t_z) > t_r:
                continue
            ew = (x - 1, z) in roads or (x + 1, z) in roads
            ns = (x, z - 1) in roads or (x, z + 1) in roads
            if ew == ns:
                continue  # (a bend or a crossing: no fence)
            run = noise.value(x * 0.22 + 500.0, z * 0.22)  # (stretches of fence and gaps, on one side at a time)
            if run < 0.05:
                continue
            side = 1 if noise.value(x * 0.1 + 600.0, z * 0.1) > 0 else -1
            c = (x, z + side) if ew else (x + side, z)
            if free(c, 0.9) and not overlaps("fence", c) and d_keep[c[1]][c[0]] >= 1.0 and min(abs(c[0] - n[0]) + abs(c[1] - n[1]) for n in node_cells) > 3:
                put({"type": "fence", "across": True, "dress": 1} if ns else {"type": "fence", "dress": 1}, c)
    if K.get("lamps"):
        def branches(x, z):  # (how many ways a road leaves this cell: 3 or more is a crossroads)
            ring = [(1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1), (0, -1), (1, -1)]
            on = [(x + dx, z + dz) in roads for dx, dz in ring]
            return sum(1 for i in range(8) if on[i] and not on[i - 1])
        spots = []
        for n in nodes + [n for n in (old_map or {}).get("nodes", []) if n["id"] not in {m["id"] for m in nodes}]:
            if n.get("type") == "level":
                cx, cz = n["cell"]
                spots.append([(cx - 2, cz + 2), (cx + 2, cz + 2), (cx - 2, cz - 2), (cx + 2, cz - 2)])
        for (x, z) in sorted(roads):
            if branches(x, z) >= 3:
                spots.append([(x + dx, z + dz) for dx, dz in ((1, 1), (-1, 1), (1, -1), (-1, -1), (1, 0), (-1, 0), (0, 1), (0, -1))])
        for opts in spots:
            if lamps >= K["lamps"]:
                break
            for c in opts:
                if free(c, 1.2) and not overlaps("lamp", c) and not crowded(c, "lamp", 9.0):
                    put({"type": "lamp", "dress": 1}, c)
                    mark(c, "lamp")
                    lamps += 1
                    break
    r = dice[2]
    for hx, hz in homes:
        ring = shuffled([(hx + dx, hz + dz) for dx in range(-4, 5) for dz in range(-4, 5) if max(abs(dx), abs(dz)) >= 2
                         and dz < 2], r)  # (beside and behind the house, not across its front)
        want = list(K.get("yard", []))
        for c in ring:
            if not want:
                break
            if free(c, 0.9) and c not in front and d_keep[c[1]][c[0]] >= 1.0 and not overlaps(want[0], c):
                t = want.pop(0)
                if t == "coop":
                    put({"type": "coop", "turn": r.randint(0, 3), "dress": 1}, c)
                else:
                    grow(t, c)
    if K.get("banners"):  # (a banner each side of every level's door and the start)
        for n in nodes:
            if n.get("type") in ("level", "start"):
                cx, cz = n["cell"]
                for c in ((cx - 2, cz - 1), (cx + 2, cz - 1)):
                    if free(c, 1.2) and not overlaps("banner", c):
                        put({"type": "banner", "dress": 1}, c)
    if K.get("yards"):  # (a little graveyard or two out by the roads: rows of stones)
        r = dice[3]
        made = []
        for (x, z) in shuffled(open_land, r):
            if len(made) >= K["yards"]:
                break
            if not (3.0 <= d_road[z][x] <= 7.0) or d_keep[z][x] < 3.0 or any(math.hypot(x - a, z - b) < 30 for a, b in made):
                continue
            stones = [(x + dx * 2, z + dz * 2) for dx in (-1, 0, 1) for dz in (0, 1)]
            if all(free(c, 0.8) and c not in front and not overlaps("grave", c) for c in stones):
                for c in stones:
                    put({"type": "grave", "dress": 1}, c)
                made.append((x, z))

    # 6b. round the ponds: a ring of the theme's waterside things (reeds of bush, flowers, stones)
    r = dice[4]
    for (x, z) in shuffled(open_land, r):
        if 1.0 <= d_pool[z][x] <= 2.5 and d_keep[z][x] >= 1.5 and free((x, z)) and r.random() < 0.32:
            place(r.choice(K["pond"]), (x, z), "pond", 1.4)

    # 6c. rock: outcrops (a few boulders together) on the slopes and at the mountains' feet, the odd one up high
    r = dice[5]
    for (x, z) in shuffled(open_land, r):
        if d_keep[z][x] < 1.5 or not free((x, z)):
            continue
        h = cell_h(x, z)
        foot = any(0 <= x + dx < W and 0 <= z + dz < D and rocky(x + dx, z + dz) for dx in (-2, 0, 2) for dz in (-2, 0, 2))
        if h > top * 0.42:
            if r.random() < 0.05:  # (high up: the odd boulder, no trees)
                place("rock", (x, z))
            continue
        steep = cell_slope(x, z) > 1.3
        if not (foot or steep) or coastal(x, z) or r.random() > (0.3 if foot else 0.12) \
                or crowded((x, z), "outcrop", 9.0):
            continue
        mark((x, z), "outcrop")
        place("rock", (x, z))
        for _ in range(r.randint(1, 3)):
            c = (x + r.randint(-1, 1), z + r.randint(-1, 1))
            if free(c) and d_keep[c[1]][c[0]] >= 1.0:
                place(r.choice(K["outcrop"]), c)

    # 6d. woods: trees close together in the middle, further apart toward the edge, with undergrowth beneath and
    #     round them; at the very edge only bushes and flowers
    r = dice[6]
    dens = {}
    for (x, z) in open_land:
        f = noise.fbm(x * 0.06 + 200.0, z * 0.06 + 200.0, 3)  # (the same woods the area names find)
        if f > 0.06:
            dens[(x, z)] = smooth((f - 0.06) / 0.26)
    trees = []
    for c in shuffled(dens, r):
        x, z = c
        dn = dens[c]
        if d_keep[z][x] < 1.5 or not free(c) or cell_h(x, z) > top * 0.42 or coastal(x, z):
            continue
        wk = K.get("wood", 1.0)  # (how thick this theme's woods grow: a cactus patch is no forest)
        if dn > 0.15 and r.random() < (0.45 + dn * 0.5) * wk and \
                place(r.choice(K["trees"]), c, "tree", 1.2 + (1.0 - dn) * 1.7 + (1.0 - wk) * 2.0):
            trees.append(c)
    for c in shuffled(dens, r):
        x, z = c
        dn = dens[c]
        if d_keep[z][x] < 1.5 or not free(c) or cell_h(x, z) > top * 0.42 or coastal(x, z):
            continue
        if dn > 0.2 and crowded(c, "tree", 1.6) and r.random() < K["under_p"]:
            place(r.choice(K["under"]), c, "under", 1.4)
        elif dn <= 0.45 and r.random() < K["fringe_p"] * (1.0 - dn):
            place(r.choice(K["fringe"]), c, "under", 1.4)

    # 6e. out in the open: clumps of a few trees with bushes and flowers round their feet, spaced well apart
    r = dice[7]
    for (x, z) in shuffled(open_land, r):
        if (x, z) in dens or d_keep[z][x] < 2.5 or not free((x, z)) or coastal(x, z) \
                or cell_h(x, z) > top * 0.42 or crowded((x, z), "clump", 7.0) or r.random() > 0.3 + 0.5 * wild[z][x]:
            continue
        mark((x, z), "clump")
        n = r.randint(1, 3) + (1 if wild[z][x] > 0.5 else 0)
        place(r.choice(K["trees"]), (x, z), "tree", 1.4)
        for _ in range(n * 3):
            if n <= 0:
                break
            c = (x + r.randint(-2, 2), z + r.randint(-2, 2))
            if free(c) and d_keep[c[1]][c[0]] >= 1.5 and place(r.choice(K["trees"]), c, "tree", 1.4):
                n -= 1
        for _ in range(r.randint(3, 6)):
            c = (x + r.randint(-3, 3), z + r.randint(-3, 3))
            if free(c) and d_keep[c[1]][c[0]] >= 1.5:
                place(r.choice(K["skirt"]), c)

    # 6f. the beaches: a few things together here and there, not one every so often
    r = dice[8]
    for (x, z) in shuffled(open_land, r):
        if not coastal(x, z) or d_keep[z][x] < 1.5 or not free((x, z)) or crowded((x, z), "shore", 8.0) \
                or r.random() > 0.25:
            continue
        mark((x, z), "shore")
        place(r.choice(T["shore"]), (x, z))
        for _ in range(r.randint(1, 3)):
            c = (x + r.randint(-2, 2), z + r.randint(-2, 2))
            if free(c) and coastal(c[0], c[1]) and d_keep[c[1]][c[0]] >= 1.0:
                place(r.choice(T["shore"]), c)

    # 6g. meadows: the theme's small things (flowers...) thick in patches the noise draws, none between them
    r = dice[9]
    for (x, z) in shuffled(open_land, r):
        m = noise.fbm(x * 0.085 + 300.0, z * 0.085 + 300.0, 3)
        if m < K["patch_cut"] or d_keep[z][x] < 1.5 or not free((x, z)) or coastal(x, z) \
                or cell_h(x, z) > top * 0.42:
            continue
        if r.random() < min(K["patch_max"], (m - K["patch_cut"]) * 2.5):
            place(r.choice(K["patch"]), (x, z), "patch", 1.0)

    # 6h. the odd thing on its own in the wilds, and the theme's own bits of scenery (decor) among them
    r = dice[10]
    for (x, z) in shuffled(open_land, r):
        if d_keep[z][x] < 1.5 or not free((x, z)) or coastal(x, z) or cell_h(x, z) > top * 0.42:
            continue
        if r.random() < 0.01 + 0.02 * wild[z][x]:
            place(r.choice(T["wild"]), (x, z), "lone", 4.0)
        elif K.get("decor") and r.random() < K["decor"]:
            place("decor", (x, z), "decor", 6.0)
    if K.get("snowmen"):  # (snowmen about the town)
        r = dice[11]
        made = 0
        for (x, z) in shuffled(open_land, r):
            if made >= K["snowmen"]:
                break
            if math.hypot(x - t_x, z - t_z) < t_r and d_keep[z][x] >= 2.0 and free((x, z), 0.9) \
                    and not crowded((x, z), "snowman", 6.0):
                place("snowman", (x, z), "snowman", 6.0)
                made += 1

    # 6i. named areas for the title as you walk about (WorldMap._area_title): the town round the start and its
    #     houses, each mountain, each wood, each lake, and a few stretches of shore
    names = AREA_NAMES.get(theme, AREA_NAMES["meadow"])
    nrnd = random.Random(seed + 9)
    areas = []
    start = next((tuple(n["cell"]) for n in nodes if n["type"] == "start"), (W // 2, D // 2))
    houses = [tuple(n["cell"]) for n in nodes if n["type"] in ("house", "minigame")]
    near = [h for h in houses if (h[0] - start[0]) ** 2 + (h[1] - start[1]) ** 2 < 30 ** 2]
    tr = max([math.sqrt((h[0] - start[0]) ** 2 + (h[1] - start[1]) ** 2) for h in near] + [8.0]) + 5
    tx = (start[0] + sum(h[0] for h in near)) / (1 + len(near))
    tz = (start[1] + sum(h[1] for h in near)) / (1 + len(near))
    areas.append([names["town"], round(tx, 1), round(tz, 1), round(min(tr, 22), 1)])
    pool = {k: nrnd.sample(v, len(v)) for k, v in names.items() if k != "town"}

    def take(kind):
        lst = pool.get(kind) or []
        return lst.pop() if lst else None

    for px, pz, r in peaks:
        nm = take("peaks")
        if nm:
            areas.append([nm, px, pz, round(r * 0.45, 1)])

    def blobs(test, min_size):
        seen, out = set(), []
        for z in range(D):
            for x in range(W):
                if (x, z) in seen or not test(x, z):
                    continue
                stack, cells = [(x, z)], []
                seen.add((x, z))
                while stack:
                    cx, cz = stack.pop()
                    cells.append((cx, cz))
                    for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, nz = cx + dx, cz + dz
                        if 0 <= nx < W and 0 <= nz < D and (nx, nz) not in seen and test(nx, nz):
                            seen.add((nx, nz))
                            stack.append((nx, nz))
                if len(cells) >= min_size:
                    out.append(cells)
        return sorted(out, key=len, reverse=True)

    for cells in blobs(lambda x, z: land[z][x] and noise.fbm(x * 0.06 + 200.0, z * 0.06 + 200.0, 3) > 0.15, 50)[:3]:
        nm = take("woods")
        if nm:
            cx = sum(c[0] for c in cells) / len(cells)
            cz = sum(c[1] for c in cells) / len(cells)
            areas.append([nm, round(cx, 1), round(cz, 1), round(math.sqrt(len(cells) / math.pi) + 3, 1)])
    for cells in blobs(lambda x, z: not land[z][x] or ground[z][x] == "w", 12):
        if any(x in (0, W - 1) or z in (0, D - 1) for x, z in cells):
            continue  # (the open sea)
        nm = take("lakes")
        if nm:
            cx = sum(c[0] for c in cells) / len(cells)
            cz = sum(c[1] for c in cells) / len(cells)
            areas.append([nm, round(cx, 1), round(cz, 1), round(math.sqrt(len(cells) / math.pi) + 4, 1)])
    coast = [(x, z) for z in range(D) for x in range(W) if land[z][x] and ground[z][x] == T["coast"]]
    picked = []
    for c in sorted(coast, key=lambda c: noise.value(c[0] * 0.5, c[1] * 0.5)):
        if len(picked) >= 3:
            break
        if all((c[0] - p[0]) ** 2 + (c[1] - p[1]) ** 2 > 35 ** 2 for p in picked) and \
                all((c[0] - a[1]) ** 2 + (c[1] - a[2]) ** 2 > a[3] ** 2 for a in areas):
            picked.append(c)
            nm = take("shores")
            if nm:
                areas.append([nm, c[0], c[1], 12])

    # 7. entities where they were; a walker's beat is S times longer
    entities = []
    for e in small.get("entities", []):
        e = dict(e)
        e["cell"] = list(big(e["cell"]))
        if "range" in e:
            e["range"] = int(e["range"]) * S
        entities.append(e)

    # 8. a lone pool cell (no pool beside it, a speck the warped coast left) is the ground round it: a pond that
    #    small is no pond (its height stays: only its ground changes, so the relief round it is as it was)
    for z in range(D):
        for x in range(W):
            if ground[z][x] != "w":
                continue
            near = [ground[z + dz][x + dx] for dx, dz in ((0, -1), (-1, 0), (1, 0), (0, 1))
                    if 0 <= x + dx < W and 0 <= z + dz < D]
            if "w" not in near:
                land_near = [g for g in near if g != "."] or [base]
                ground[z][x] = max(land_near, key=land_near.count)

    out = {"format": 1, "name": small["name"], "theme": theme, "size": [W, D]}
    for k, v in small.items():
        if k not in ("format", "name", "theme", "size", "height", "ground", "nodes", "paths", "props", "entities", "shape"):
            out[k] = v
    if isinstance(small.get("cave"), dict) and isinstance(small["cave"].get("mouth"), list):
        out["cave"] = dict(small["cave"], mouth=list(big(small["cave"]["mouth"])))  # (a small layout's cave: its cell, bigger)
    if any(c != "." for row in shape for c in row):
        out["shape"] = ["".join(r) for r in shape]
    out["height"] = ["".join(height_char(v) for v in row) for row in height]
    out["ground"] = ["".join(row) for row in ground]
    out["relief"] = [" ".join(str(int(round(v * RELIEF_UNITS))) for v in row) for row in relief]
    pat = [q[0] for q in T.get("patches", [])] + [" ", " "]
    out["blend"] = {"layers": "".join([base, pat[0], pat[1], road, T["coast"], T.get("rock", "r"), T.get("cap") or " "]),
                    "cap": round(top * 0.8 * 0.6, 2) if T.get("cap") else 1000}
    out["areas"] = areas
    out["nodes"] = nodes
    out["paths"] = paths
    out["props"] = props
    out["entities"] = entities
    out["_src"] = {"props": {p.get("type") for p in small.get("props", [])},
                   "entities": {e.get("type") for e in small.get("entities", [])}}
    return out


# --- what the island already holds ------------------------------------------------
#
# The islands are not only this tool's: after it, other passes add to each map in place (fill_islands.py: seeds,
# warps, coins, foes... all "src": "fill"; place_world_trees.py; place_island_crowns.py: medals;
# make_3d_courses.py: the 3D level nodes; place_coin_kinds.py: green / blue coins and the blue switch), and some
# things are placed by hand in the World Editor or in the file (the flooded "cave", the crown up its world tree).
# A rebuild keeps all of them, from the island's map as it is (maps/ unless --keep-from), each where it was among
# what this tool makes. What it would lose instead (something by hand the rules below don't know), it names and
# refuses to write (--force writes anyway). The scenery this tool grows (trees, rocks...) is simply grown again.

SCENERY = GROW | {"decor", "snowman"}   # (grown or strewn here: never carried over, made again; so is a "dress" prop)
TREE_FOOT = {"world_tree": 2, "grove_tree": 1}  # place_world_trees.py: small scenery this near goes
TREE_CLEARS = SCENERY - {"hedge"}
BUILT_KEYS = ("format", "name", "theme", "size", "shape", "height", "ground", "relief", "blend", "areas",
              "nodes", "paths", "props", "entities")


class KeepError(Exception):
    pass


def _key(v):
    return json.dumps(v, sort_keys=True, ensure_ascii=False)


def _ponds(ground):
    """Each pond (4-joined Pool cells) as a set of (x, z), and which pond each Pool cell is in."""
    D, W = len(ground), len(ground[0]) if ground else 0
    at, ponds = {}, []
    for z0 in range(D):
        for x0 in range(W):
            if ground[z0][x0] != "w" or (x0, z0) in at:
                continue
            cells, stack = set(), [(x0, z0)]
            at[(x0, z0)] = len(ponds)
            while stack:
                x, z = stack.pop()
                cells.add((x, z))
                for dx, dz in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    n = (x + dx, z + dz)
                    if 0 <= n[0] < W and 0 <= n[1] < D and n not in at and ground[n[1]][n[0]] == "w":
                        at[n] = len(ponds)
                        stack.append(n)
            ponds.append(cells)
    return ponds, at


CAVE_SIDES = {"n": (0, -1), "e": (1, 0), "s": (0, 1), "w": (-1, 0)}


def anchor_cave(name, cave, old_ground, new_ground):
    """The cave's mouth in the same pond on the new ground (MapCave.of: a Pool cell whose `side` neighbour isn't
    Pool). Its pond on the old ground is found again on the new as the pond that covers most of it; the mouth stays
    put if it still fits, else moves to the cell in that wall nearest where it was (shifted with the pond)."""
    cave = dict(cave)
    mx, mz = int(cave["mouth"][0]), int(cave["mouth"][1])
    side = str(cave.get("side", "n"))
    sx, sz = CAVE_SIDES.get(side, (0, -1))
    D, W = len(new_ground), len(new_ground[0])

    def pool(g, x, z):
        return 0 <= z < len(g) and 0 <= x < len(g[0]) and g[z][x] == "w"

    old_ponds, old_at = _ponds(old_ground)
    new_ponds, new_at = _ponds(new_ground)
    if (mx, mz) not in old_at:
        raise KeepError("%s: its cave's mouth %s is not in a pond on the island as it is (fix the map's \"cave\" first)"
                        % (name, [mx, mz]))
    was = old_ponds[old_at[(mx, mz)]]
    hits = {}
    for c in was:
        if c in new_at:
            hits[new_at[c]] = hits.get(new_at[c], 0) + 1
    if not hits:
        raise KeepError("%s: the pond its cave is in (round %s, %d cells) is gone after the rebuild - put a pond back "
                        "there in tools/island_sources/%s.json, or move the cave's mouth (\"cave\" in maps/%s.json) "
                        "to another pond, or take the cave out of that file, then rebuild"
                        % (name, [mx, mz], len(was), name, name))
    pond = new_ponds[max(hits, key=lambda i: (hits[i], -i))]
    if (mx, mz) in pond and not pool(new_ground, mx + sx, mz + sz):
        return cave, None
    ox = sum(c[0] for c in was) / len(was)
    oz = sum(c[1] for c in was) / len(was)
    nx = sum(c[0] for c in pond) / len(pond)
    nz = sum(c[1] for c in pond) / len(pond)
    want = (mx + nx - ox, mz + nz - oz)
    fits = [c for c in pond if not pool(new_ground, c[0] + sx, c[1] + sz) and 0 <= c[0] + sx < W and 0 <= c[1] + sz < D]
    if not fits:
        raise KeepError("%s: the pond its cave is in (round %s) has no wall on its %s side after the rebuild - move "
                        "the cave (\"cave\" in maps/%s.json) and rebuild" % (name, [mx, mz], side, name))
    best = min(fits, key=lambda c: ((c[0] - want[0]) ** 2 + (c[1] - want[1]) ** 2, c[1], c[0]))
    cave["mouth"] = [best[0], best[1]]
    return cave, "%s: cave mouth moved %s -> %s (same pond)" % (name, [mx, mz], cave["mouth"])


def _merge(new, old, carried, dropped=()):
    """`new` (this tool's list) with `carried` (indexes into `old`) put back where they were: each after the last
    item before it in `old` that `new` has too. `dropped`: indexes into `new` to leave out."""
    used = set()
    by_key = {}
    for i, v in enumerate(new):
        by_key.setdefault(_key(v), []).append(i)
    after = {}  # new index (-1: the front) -> carried items, in order
    anchor = -1
    for i, v in enumerate(old):
        if i in carried:
            after.setdefault(anchor, []).append(v)
            continue
        for j in by_key.get(_key(v), []):
            if j not in used:
                used.add(j)
                anchor = j
                break
    out = list(after.get(-1, []))
    for j, v in enumerate(new):
        if j not in dropped:
            out.append(v)
        out.extend(after.get(j, []))
    return out


def keep(name, out, old, src_cave=False):
    """Carry over into `out` (this tool's island) everything in `old` (the island's map as it is) the tool doesn't
    make. Returns (notes, lost): what moved, and what would be lost (by hand, unknown to the rules here)."""
    src = out.pop("_src", {"props": set(), "entities": set()})
    notes, lost = [], []
    if old is None:
        if "cave" in out:  # (a cave from the small layout only: it must still sit in a pond)
            out["cave"] = anchor_cave(name, out["cave"], out["ground"], out["ground"])[0]
        return notes, lost
    if old.get("size") != out["size"]:
        lost.append("the map is %s, the rebuild %s: nothing carried over" % (old.get("size"), out["size"]))
        return notes, lost
    # the file's own keys (the cave, anything new), in the file's order after the tool's
    for k, v in old.items():
        if k not in BUILT_KEYS and (k not in out or k == "cave"):
            out[k] = v
    if "cave" in out:
        out["cave"], note = anchor_cave(name, out["cave"], old["ground"] if "cave" in old else out["ground"], out["ground"])
        if note:
            notes.append(note)
    # nodes the tool doesn't make (the 3D levels' doors...), and the paths to them
    ids = {n["id"] for n in out["nodes"]}
    old_nodes = old.get("nodes", [])
    carried = {i for i, n in enumerate(old_nodes) if n.get("id") not in ids}
    for n in old_nodes:
        if n.get("id") in ids:
            mine = next(m for m in out["nodes"] if m["id"] == n["id"])
            if _key(mine) != _key(n):
                lost.append("node %s is %s in the map, %s from the source" % (n["id"], _key(n), _key(mine)))
    out["nodes"] = _merge(out["nodes"], old_nodes, carried)
    ids = {n["id"] for n in out["nodes"]}
    pairs = {tuple(p[:2]) for p in out["paths"]}
    old_paths = old.get("paths", [])
    carried = {i for i, p in enumerate(old_paths) if tuple(p[:2]) not in pairs and p[0] in ids and p[1] in ids}
    for p in old_paths:
        if tuple(p[:2]) not in pairs and not (p[0] in ids and p[1] in ids):
            lost.append("path %s (a node it joins is gone)" % _key(p[:2]))
    out["paths"] = _merge(out["paths"], old_paths, carried)
    # entities: the other passes' and those placed by hand; a crown moved by hand (up its tree) stays moved
    have = {}
    for e in out["entities"]:
        have[_key(e)] = have.get(_key(e), 0) + 1
    old_ents = old.get("entities", [])
    old_keys = {_key(e) for e in old_ents}
    carried, dropped = set(), set()
    for i, e in enumerate(old_ents):
        k = _key(e)
        if have.get(k):
            have[k] -= 1
            continue
        if e.get("type") == "secret_hat":  # (the source's crown, where the map has it elsewhere: the map's wins)
            j = next((j for j, m in enumerate(out["entities"]) if j not in dropped and m.get("type") == "secret_hat"
                      and m.get("hat") == e.get("hat") and _key(m) not in old_keys), None)
            if j is not None:
                dropped.add(j)
                carried.add(i)
                continue
        if "src" in e or e.get("type") not in src["entities"]:
            carried.add(i)
        else:
            lost.append("entity %s" % k)
    out["entities"] = _merge(out["entities"], old_ents, carried, dropped)
    # props: the other passes' (and the world trees, which clear the small scenery round their foot)
    have = {}
    for p in out["props"]:
        have[_key(p)] = have.get(_key(p), 0) + 1
    old_props = old.get("props", [])
    carried = set()
    for i, p in enumerate(old_props):
        k = _key(p)
        if have.get(k):
            have[k] -= 1
            continue
        t = p.get("type")
        if p.get("dress"):
            continue  # (set dressing this tool placed: made again, where it now goes)
        if "src" in p or t in TREE_FOOT or (t not in SCENERY and t not in src["props"]):
            carried.add(i)
        elif t not in SCENERY:
            lost.append("prop %s" % k)
    feet = [(old_props[i]["cell"], TREE_FOOT[old_props[i]["type"]]) for i in carried if old_props[i].get("type") in TREE_FOOT]
    dropped = {j for j, p in enumerate(out["props"]) if (p.get("type") in TREE_CLEARS or p.get("dress")) and
               any(abs(p["cell"][0] - c[0]) <= r and abs(p["cell"][1] - c[1]) <= r for c, r in feet)}
    out["props"] = _merge(out["props"], old_props, carried, dropped)
    return notes, lost


def _whole(v):
    """Whole floats as ints, as MapData._json writes them (66.0 -> 66), so the game re-saves a map byte for byte."""
    if isinstance(v, float) and v == int(v) and abs(v) < 1e15:
        return int(v)
    if isinstance(v, list):
        return [_whole(x) for x in v]
    if isinstance(v, dict):
        return {k: _whole(x) for k, x in v.items()}
    return v


def fmt(d):
    """As MapData.format: a row per line, an item per line."""
    j = lambda v: json.dumps(_whole(v), ensure_ascii=False)
    lines = ['{', '  "format": 1, "name": %s, "theme": %s, "size": %s,' % (j(d["name"]), j(d["theme"]), j(d["size"]))]
    known = ("format", "name", "theme", "size", "height", "ground", "relief", "nodes", "paths", "props", "entities")
    for k, v in d.items():
        if k not in known:
            lines.append('  %s: %s,' % (j(k), j(v)))
    for k in ("height", "ground", "relief"):
        if k in d:
            lines.append('  "%s": [' % k)
            lines.append(",\n".join("    " + j(r) for r in d[k]))
            lines.append('  ],')
    cols = [k for k in ("nodes", "paths", "props", "entities") if k in d]
    for i, k in enumerate(cols):
        lines.append('  "%s": [' % k)
        lines.append(",\n".join("    " + j(v) for v in d[k]))
        lines.append('  ]' + ("," if i < len(cols) - 1 else ""))
    lines.append('}')
    return "\n".join(lines) + "\n"


def main():
    args = sys.argv[1:]
    if "--help" in args or "-h" in args:
        print(__doc__)
        return
    write = "--write" in args
    out_dir = MAPS
    if "--out" in args:
        out_dir = args[args.index("--out") + 1]
    elif not write:
        out_dir = os.path.join(ROOT, "tools", "island_preview")
    skip = {out_dir, args[args.index("--keep-from") + 1] if "--keep-from" in args else None}
    names = [a for a in args if not a.startswith("--") and a not in skip] or ISLANDS
    os.makedirs(SRC, exist_ok=True)
    os.makedirs(out_dir, exist_ok=True)
    for n in ISLANDS:
        if not os.path.exists(os.path.join(SRC, n + ".json")):
            shutil.copy(os.path.join(MAPS, n + ".json"), os.path.join(SRC, n + ".json"))
    keep_from = None if "--no-keep" in args else args[args.index("--keep-from") + 1] if "--keep-from" in args else MAPS
    built, failed = [], False
    for n in names:  # (all built and checked first: nothing is written if one fails)
        d = build(n, keep_from)
        path = os.path.join(keep_from, n + ".json") if keep_from else None
        old = json.load(open(path, encoding="utf-8")) if path and os.path.exists(path) else None
        try:
            notes, lost = keep(n, d, old)
        except KeepError as e:
            print("FAILED: " + str(e), file=sys.stderr)
            failed = True
            continue
        for note in notes:
            print("  " + note)
        if lost:
            print("%s: the rebuild would lose %d thing(s) from %s:" % (n, len(lost), path), file=sys.stderr)
            for x in lost:
                print("    " + x[:240], file=sys.stderr)
            if "--force" not in args:
                failed = True
                continue
        built.append((n, d))
    if failed:
        print("Nothing written. Fix the above (or --force to lose what's listed; a lost cave can't be forced).",
              file=sys.stderr)
        sys.exit(1)
    for n, d in built:
        with open(os.path.join(out_dir, n + ".json"), "w", encoding="utf-8", newline="\n") as f:
            f.write(fmt(d))
        print("%-18s %dx%d  %d props  %d nodes" % (n, d["size"][0], d["size"][1], len(d["props"]), len(d["nodes"])))


if __name__ == "__main__":
    main()
