"""Generates World 4, Dragon's Roost: levels/roost_1..4.json, maps/dragon_roost.json,
and the pipe from Spooky Hollow (maps/world_3.json) that leads there.

Like build_levels.py / build_maps.py this authors the first versions; after
that, edit them in the Level Editor / World Editor. Re-running OVERWRITES those
edits (only this world's files; the pipe in world_3 is added once, not twice):

    python tools/build_roost.py              # everything
    python tools/build_roost.py roost_2      # one level
    python tools/build_roost.py map          # the map (and the world 3 pipe)

The world builds up to the Sky Dragon:
  4-1 Ember Foothills   passing friends like a ball (hands up = hold GRAB), embers, drakes, geysers
  4-2 Cinder Keep       quake slabs and synced ground pounds, shellbacks
  4-3 Stormcrag Spire   Dragon Wings, the climb, everything together
  4-4 Dragon's Roost    the boss: throw friends onto its back, pound there together
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_levels import Lvl, G, room_coins, room_blocks, room_tower  # noqa: E402
from build_maps import Map  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def knight(L, x, lines, y=G - 1):
    L.e("guide", x, y, skin="knight", lines=lines)


def slab_door(L, x, h=3, top=0):
    """A quake slab plugging a corridor: solid rock above it up to row `top`."""
    L.rect(x, top, x + 1, G - 1 - h, "#")
    L.e("quake_block", x, G - 1, h=h)


def room_medal(layout):
    """A bonus room layout with the level's third medal over its middle."""
    def build(L, x, n):
        layout(L, x, n)
        L.e("medal", x + n // 2, 3, n=3)
    return build


# ============================================================================
# 4-1 Ember Foothills: passing, embers, drakes
# ============================================================================

def roost_1():
    L = Lvl("Ember Foothills", "castle", 176)
    L.ground(0, 175)
    L.spawn(3)
    knight(L, 6, ["Halt, travellers! The Sky Dragon\nnests at the top of this mountain.",
                  "Hold GRAB to put your hands up:\na friend's throw flies right to you!",
                  "Catch them and throw them on.\nYou can pass in mid-air, like a ball!",
                  "Mind the lava. Some of it\nis alive, and it jumps."])
    L.blocks(13, 9, "B?B")
    L.coins(12, 8, 5)
    L.e("walker", 21)
    L.liquid(25, 29)
    L.e("ember", 27, 16, height=6, period=1.8)
    L.arc(25, 9, 5)
    L.e("drake", 37, 8, range=4)
    L.e("sign", 42, text="Shellbacks shrug off stomps.\nGround pound them\n(or throw a friend at them)!")
    L.e("shellback", 46)
    L.ledge(50, 9, 4)
    L.coins(50, 8, 4)
    L.e("sign", 55, text="Too high? Hold UP + GRAB\nto throw a friend sky-high!")
    L.ledge(57, 6, 4)
    L.e("medal", 58, 5, n=1)
    L.e("checkpoint", 65)
    L.e("sign", 69, text="Steam vents blast you upward.\nWait for the rumble!")
    L.e("geyser", 72, h=8)
    L.ledge(74, 5, 5)
    L.coins(74, 4, 5)
    L.e("drake", 81, 7, range=3, period=2.2)
    L.liquid(85, 89)
    L.e("ember", 87, 16, height=6, period=1.5)
    L.e("shellback", 94)
    L.blocks(96, 9, "?B?")
    L.e("shellback", 99, dir=1)
    # the pass canyon: lava with three pillars - pass your friends across
    L.e("sign", 102, text="Pass your friends across!\nHands up on the far side.")
    L.liquid(105, 125)
    for px in (109, 115, 121):
        L.rect(px, 10, px + 1, 17, "#")
        L.coins(px, 9, 2)
    L.e("ember", 107, 16, height=6, period=1.9)
    L.e("ember", 113, 16, height=7, period=1.4)
    L.e("ember", 119, 16, height=6, period=2.2)
    L.e("ember", 124, 16, height=5, period=1.7)
    L.e("drake", 117, 5, range=6, period=3.0)
    L.e("charger", 134)
    L.e("powerup", 139, 11, kind="wings")
    L.e("geyser", 145, h=10)
    L.rect(147, 5, 149, 12, "#")
    L.e("medal", 148, 4, n=2)
    L.e("drake", 154, 7)
    L.bonus_room(158, room_medal(room_coins))
    L.e("goal", 166)
    L.set(36, 9, "H")
    L.save("roost_1")


# ============================================================================
# 4-2 Cinder Keep: quake slabs, synced pounds, shellbacks
# ============================================================================

def roost_2():
    L = Lvl("Cinder Keep", "castle", 186)
    L.ground(0, 185)
    L.spawn(3)
    knight(L, 6, ["Cracked slabs only break when\nfriends ground pound TOGETHER\nright beside them!",
                  "Jump together, pound together.\nThe shockwave flattens\nevery enemy around you too!",
                  "Playing alone? Then one pound\nis enough. Lucky you."])
    slab_door(L, 14)
    L.blocks(20, 9, "B?B")
    L.e("thrower", 23, fire=True)
    L.e("sign", 27, text="A crowd? Pound together:\nthe blast flattens them all!")
    for i, x in enumerate((31, 33, 35, 37, 39)):
        L.e("walker", x, dir=1 if i % 2 else -1, speed=45)
    L.e("shellback", 36)
    L.liquid(45, 49)
    L.e("ember", 47, 16, height=6)
    L.e("firebar", 55, 9, length=4, speed=100)
    L.e("checkpoint", 60)
    # the lava lake: a moving raft, embers leaping around it
    L.liquid(64, 80)
    L.e("mover", 65, 11, w=3, path="0,0 12,0", speed=120)
    L.e("ember", 70, 16, height=7, period=1.7)
    L.e("ember", 76, 16, height=7, period=2.1)
    # a vault sealed by a slab, the first medal inside
    L.rect(84, 8, 92, 8, "#")
    L.rect(92, 9, 92, 12, "#")
    L.e("quake_block", 84, G - 1, h=4)
    L.e("medal", 89, G - 1, n=1)
    L.coins(86, 12, 5)
    L.e("drake", 98, 7, range=3)
    L.e("shellback", 104)
    L.e("shellback", 108, dir=1)
    L.blocks(106, 9, "B?B")
    L.e("geyser", 116, h=10)
    L.ledge(118, 3, 4)
    L.e("medal", 119, 2, n=2)
    L.coins(118, 2, 4)
    slab_door(L, 126)
    L.e("thrower", 134, fire=True)
    L.liquid(140, 144)
    L.e("ember", 142, 16, height=6, period=1.3)
    L.e("powerup", 149, 11, kind="wings")
    L.e("drake", 153, 7)
    L.bonus_room(158, room_medal(room_blocks))
    L.e("goal", 172)
    L.set(57, 6, "H")
    L.save("roost_2")


# ============================================================================
# 4-3 Stormcrag Spire: Dragon Wings and the climb
# ============================================================================

def roost_3():
    L = Lvl("Stormcrag Spire", "snow", 182)
    L.ground(0, 181)
    L.spawn(3)
    knight(L, 6, ["The Roost is just above us.\nIts whelps guard the way.",
                  "Grab the Dragon Wings:\nhold JUMP while falling to glide!",
                  "They give you an extra\nair jump, too."])
    L.e("powerup", 11, 11, kind="wings")
    L.slope_up(16, G, 3)
    L.rect(19, 10, 33, 17, "#")
    L.e("shellback", 24, 9)
    L.e("drake", 29, 6, range=3)
    L.slope_down(34, 10, 3)
    L.e("geyser", 41, h=8)
    L.ledge(43, 6, 6)
    L.coins(43, 5, 6)
    L.e("medal", 47, 5, n=1)
    L.e("checkpoint", 52)
    # a chasm crossed on crumbling platforms, a whelp patrolling it
    L.pit(57, 72)
    L.e("falling", 59, 11, w=2)
    L.e("falling", 63, 10, w=2)
    L.e("falling", 67, 11, w=2)
    L.e("drake", 65, 6, range=5, period=2.4)
    L.e("flyer", 80, 9, range=4)
    L.rect(84, 13, 96, 13, "%")          # an icy stretch
    L.e("shellback", 90)
    L.e("sign", 99, text="Slab ahead!\nJump together, pound together.")
    slab_door(L, 104)
    L.e("shellback", 110)
    L.e("shellback", 113, dir=1)
    L.blocks(116, G - 1, "N")
    L.ledge(118, 6, 4)
    L.e("medal", 120, 5, n=2)
    L.e("checkpoint", 128)
    L.liquid(132, 136)
    L.e("drake", 134, 8, range=2, period=2.0)
    # the summit: stairs up to the plateau the Roost sits on
    L.stairs(140, 6)
    L.rect(146, 7, 181, 17, "#")
    L.e("drake", 153, 3, range=4, period=2.0)
    L.e("shellback", 158, 6)
    L.e("geyser", 162, 6, h=6)
    L.ledge(164, 2, 3)
    L.e("medal", 165, 1, n=3)
    L.e("goal", 174, 6)
    L.set(26, 6, "H")
    L.save("roost_3")


# ============================================================================
# 4-4 Dragon's Roost: the Sky Dragon
# ============================================================================

def roost_4():
    """A tall stage (30 rows, not 18): the Sky Dragon is twice the size of the first
    version and its arena twice as wide and tall, framed whole by the camera."""
    import build_levels as B
    keep = (B.H, B.G)
    B.H, B.G = 30, 25                       # the Lvl helpers read these at run time
    g = B.G - 1                             # standing on the floor
    try:
        L = Lvl("Dragon's Roost", "castle", 140)
        L.ground(0, 139, top=B.G)
        L.spawn(3, g)
        knight(L, 6, ["The Sky Dragon! Its scales\nshrug off everything...",
                      "...except friends ground pounding\nTOGETHER on its back!",
                      "Its back is wide: jump on when it\nswoops low, drop on from the\nhigh perches, or get thrown up!",
                      "Hold UP + GRAB for a high throw.\nGood luck!"], g)
        L.e("sign", 12, g, text="One pound alone just tickles it.\nPound its back together!")
        L.e("shellback", 16, g)
        L.blocks(18, B.G - 4, "?B?")
        L.ledge(22, B.G - 6, 2)
        L.e("medal", 22, B.G - 7, n=1)
        L.e("powerup", 25, g - 1, kind="wings")
        L.e("checkpoint", 27, g)
        # the arena: 64 x 22 tiles, walls up to the sky, doors that shut behind you
        ax, aw, ah = 30, 64, 22
        L.rect(ax, 0, ax, B.G - 5, "#")
        L.rect(ax + aw - 1, 0, ax + aw - 1, B.G - 5, "#")
        L.e("arena", ax, g, w=aw, h=ah, channel=9, fit=True)
        L.e("gate", ax, g, channel=9, h=4, invert=True)
        L.e("gate", ax + aw - 1, g, channel=9, h=4, invert=True)
        for lx in (36, 84):                 # low side ledges (4 up): throw from here
            L.ledge(lx, B.G - 4, 4)
        for lx in (45, 75):                 # mid ledges (7 up)
            L.ledge(lx, B.G - 7, 4)
        for lx in (51, 70):                 # high perches (12 up): drop onto its back as it passes
            L.ledge(lx, B.G - 12, 4)
            L.coins(lx, B.G - 13, 4)
        L.e("geyser", 61, g, h=10, period=4.0)
        L.e("medal", 52, B.G - 13, n=2)
        L.e("boss_dragon", 62, B.G - 10, channel=9, hp=4)
        # after the fight
        bx = ax + aw + 4
        knight(L, bx, ["You did it! The Sky Dragon\nis grounded for good.",
                       "Dragon's Roost is free.\nThanks for playing!",
                       "Build your own worlds\nin the Level Editor!"], g)
        L.coins(bx + 4, B.G - 3, 5)
        L.ledge(bx + 9, B.G - 6, 3)
        L.e("medal", bx + 10, B.G - 7, n=3)
        L.e("goal", bx + 26, g)
        L.set(15, B.G - 4, "H")
        L.save("roost_4")
    finally:
        B.H, B.G = keep


# ============================================================================
# The map, and the way in from Spooky Hollow
# ============================================================================

def roost_map():
    M = Map("Dragon's Roost", "castle", 30, 20, ground="l")
    M.island(14.5, 9.5, 14.2, 9.0, wobble=0.16, seed=9, ground="l")
    M.plateau(4, 3, 12, 8, 1, ground="r")
    M.plateau(6, 4, 10, 6, 2, ground="r")
    M.plateau(18, 9, 27, 17, 1, ground="r")
    M.plateau(20, 10, 26, 16, 2, ground="r")
    M.plateau(21, 11, 25, 15, 3, ground="k")
    M.plateau(22, 12, 24, 14, 4, ground="k")      # the Roost on the peak
    M.pond(12, 13, 1.5)
    M.node("start", 3, 14, "start")
    M.node("4-1", 7, 11, level="res://levels/roost_1.json")
    M.node("4-2", 8, 5, level="res://levels/roost_2.json")
    M.node("items", 14, 4, "house", kind="items")
    M.node("4-3", 17, 8, level="res://levels/roost_3.json")
    M.node("games", 12, 16, "minigame", game="lava")
    M.node("4-4", 23, 13, level="res://levels/roost_4.json", boss=True)
    M.node("back3", 1, 10, "pipe", to="res://maps/world_3.json")
    M.path("start", "4-1", via="zx")
    M.path("4-1", "4-2", via="xz")
    M.path("4-2", "items", via="xz")
    M.path("4-2", "4-3", via="xz")
    M.path("4-1", "games", via="xz")
    M.path("4-3", "4-4", via="xz")
    M.path("start", "back3", via="zx")
    M.prop("block", 18, 11, height=1)
    M.prop("block", 4, 17)
    for x in range(13, 18):
        M.prop("coin", x, 6)
    M.prop("sign", 4, 12, text="Dragon's Roost")
    for c in ((6, 9), (11, 9), (19, 6), (15, 12)):
        M.prop("lamp", *c)
    M.scatter("decor", 10, 21, pic=0)
    M.scatter("decor", 6, 22, pic=1)
    M.scatter("rock", 10, 23)
    M.scatter("crystal", 6, 24)
    M.save("dragon_roost")
    add_world3_pipe()


def add_world3_pipe():
    """Spooky Hollow gets a pipe to Dragon's Roost, opened by beating 3-4."""
    path = os.path.join(ROOT, "maps", "world_3.json")
    d = json.load(open(path))
    if any(n.get("to") == "res://maps/dragon_roost.json" for n in d["nodes"]):
        print("world_3: already has the pipe to Dragon's Roost")
        return
    d["nodes"].append({"id": "to4", "type": "pipe", "cell": [28, 12], "to": "res://maps/dragon_roost.json"})
    d["paths"].append(["3-4", "to4"])
    with open(path, "w") as f:
        f.write("{\n")
        f.write('  "format": 1, "name": %s, "theme": %s, "size": %s,\n' % (
            json.dumps(d["name"]), json.dumps(d["theme"]), json.dumps(d["size"])))
        for k in ("height", "ground"):
            f.write('  "%s": [\n' % k + ",\n".join("    " + json.dumps(r) for r in d[k]) + "\n  ],\n")
        for k in ("nodes", "paths", "props"):
            f.write('  "%s": [\n' % k + ",\n".join("    " + json.dumps(v) for v in d[k]) + "\n  ]" + (",\n" if k != "props" else "\n"))
        f.write("}\n")
    print("world_3: pipe to Dragon's Roost added after 3-4")


BUILDERS = {"roost_1": roost_1, "roost_2": roost_2, "roost_3": roost_3, "roost_4": roost_4, "map": roost_map}

if __name__ == "__main__":
    for key in sys.argv[1:] or list(BUILDERS):
        BUILDERS[key]()
