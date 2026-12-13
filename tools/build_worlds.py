"""The big content update: Spooky Hollow's graveyard (3-5 to 3-8) and the four new
worlds (Wild West, Pirate Cove, Sunscorch Desert, Planet Zorb), laid out with
tools/level_kit.py. First versions only: edit them in the Level / World Editor
afterwards (re-running a part overwrites its files; maps that already have
their nodes and pipes are left alone).

    python tools/build_worlds.py                 # everything
    python tools/build_worlds.py west west_map   # some parts (graveyard, west, west_map, pirate,
                                                 # pirate_map, desert, desert_map, alien, alien_map)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from level_kit import Kit  # noqa: E402
from build_maps import Map  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


# ============================================================================
# Map helpers: add nodes / paths to an existing map, in its own file layout
# ============================================================================

def _write_map(path, d):
    with open(path, "w") as f:
        f.write("{\n")
        f.write('  "format": 1, "name": %s, "theme": %s, "size": %s,\n' % (
            json.dumps(d["name"]), json.dumps(d["theme"]), json.dumps(d["size"])))
        for k in ("height", "ground"):
            f.write('  "%s": [\n' % k + ",\n".join("    " + json.dumps(r) for r in d[k]) + "\n  ],\n")
        for k in ("nodes", "paths", "props"):
            f.write('  "%s": [\n' % k + ",\n".join("    " + json.dumps(v) for v in d[k]) + "\n  ]" + (",\n" if k != "props" else "\n"))
        f.write("}\n")


def add_to_map(name, nodes, paths):
    """Nodes ({id, type, cell, ...}) and paths added to maps/<name>.json, once."""
    path = os.path.join(ROOT, "maps", name + ".json")
    d = json.load(open(path))
    ids = {n["id"] for n in d["nodes"]}
    added = [n for n in nodes if n["id"] not in ids]
    if not added:
        print(f"{name}: already has its new nodes")
        return
    d["nodes"].extend(added)
    for a, b in paths:
        if [a, b] not in d["paths"]:
            d["paths"].append([a, b])
    taken = {tuple(n["cell"]) for n in d["nodes"]}
    d["props"] = [p for p in d["props"] if tuple(p["cell"]) not in taken]  # nothing standing on a new node
    _write_map(path, d)
    print(f"{name}: + {', '.join(n['id'] for n in added)}")


# ============================================================================
# Spooky Hollow's graveyard: 3-5 to 3-8 (a side path after 3-4)
# ============================================================================

def graveyard():
    K = Kit("Moonlit Cemetery", "haunt", seed=35)
    K.start(lines=["Shh... something's moving\nunder the graves.", "Ghouls sleep in the soil until\nyou walk too close!",
                   "And watch the bats. Some of them\nare not bats at all..."], skin="wisp")
    K.run(10, enemies=["ghoul", "ghoul"])
    K.gap(3)
    K.run(9, enemies=["vampire"], blocks="B?B")
    K.cage()
    K.step(-2)
    K.ledges(12, medal=1)
    K.run(8, enemies=[("ghoul", {"range": 5}), "skeleton"])
    K.checkpoint()
    K.hop(3, liquid=True)
    K.run(10, enemies=["vampire", "ghoul"], blocks="?BB?")
    K.perch(2, h=7)
    K.step(2)
    K.run(9, enemies=["ghoul", "vampire"])
    K.secret()
    K.goal(medal=3)
    K.save("w3_5")

    K = Kit("Bat Belfry", "manor", seed=36)
    K.start(lines=["The old bell tower is full of bats.", "When one turns into a vampire,\nstomp it before it bites!"], skin="purple")
    K.run(8, enemies=["vampire"])
    K.crumble(10)
    K.run(8, enemies=[("flyer", {"range": 3})], blocks="B?B")
    K.step(-3)
    K.ledges(12, medal=1)
    K.run(9, enemies=["vampire", "skeleton"])
    K.checkpoint()
    K.mover(12, liquid=True)
    K.cage(enemy="vampire")
    K.step(-2)
    K.run(10, enemies=["vampire", ("flyer", {"range": 4, "vertical": True})])
    K.perch(2, h=7)
    K.step(3)
    K.crumble(10)
    K.run(8, enemies=["vampire", "vampire"])
    K.secret()
    K.goal(medal=3)
    K.save("w3_6")

    K = Kit("Howling Woods", "haunt", seed=37)
    K.start(lines=["A full moon tonight...", "Werewolves howl before they pounce.\nWhen you hear it: JUMP!",
                   "Spinning only shoves them.\nStomp, pound or throw a friend."], skin="owl")
    K.run(12, enemies=["werewolf"])
    K.gap(4, liquid=True)
    K.run(9, enemies=["ghoul", "ghoul"], blocks="B?B")
    K.step(-2)
    K.run(10, enemies=["werewolf"])
    K.cage()
    K.checkpoint()
    K.hop(4, liquid=True)
    K.ledges(12, medal=1)
    K.run(12, enemies=["werewolf", "ghoul"])
    K.step(2)
    K.crumble(10, liquid=True)
    K.perch(2, h=7)
    K.run(10, enemies=["werewolf", "werewolf"], blocks="?B?")
    K.secret()
    K.goal(medal=3)
    K.save("w3_7")

    K = Kit("Bone King's Crypt", "haunt", seed=38)
    K.start(lines=["The Skeleton King rules this crypt.", "Stomp him and he falls to pieces...\nthen POUND the pile!",
                   "Pound it together with a friend\nand it hurts him twice as much."], skin="elder")
    K.run(10, enemies=["skeleton", "ghoul"], blocks="?B?")
    K.ledges(10, medal=1)
    K.checkpoint()
    K.arena("boss_skeleton", hp=6, w=30)
    K.run(6, coins=True)
    K.perch(2, h=7)
    K.goal(medal=3, room=False)
    K.save("w3_8")

    add_to_map("world_3", [
        {"id": "3-5", "type": "level", "cell": [27, 9], "level": "res://levels/w3_5.json"},
        {"id": "3-6", "type": "level", "cell": [25, 7], "level": "res://levels/w3_6.json"},
        {"id": "3-7", "type": "level", "cell": [21, 4], "level": "res://levels/w3_7.json"},
        {"id": "3-8", "type": "level", "cell": [17, 2], "level": "res://levels/w3_8.json", "boss": True},
    ], [["3-4", "3-5"], ["3-5", "3-6"], ["3-6", "3-7"], ["3-7", "3-8"]])


# ============================================================================
# World 5: the Wild West (5-1 to 5-4), after Dragon's Roost
# ============================================================================

def west():
    K = Kit("Dusty Gulch", "west", seed=51)
    K.start(lines=["Howdy, partners! Welcome to\nDusty Gulch.", "Bandits draw before they shoot.\nWhen you see the gun: JUMP!",
                   "Tumbleweeds bounce every which way.\nStomp 'em or spin 'em."], skin="elder")
    K.run(10, enemies=["walker", "walker"])
    K.gap(3)
    K.run(10, enemies=[("bandit", {"range": 7})], blocks="B?B")
    K.cage()
    K.step(-2)
    K.ledges(12, medal=1)
    K.run(10, enemies=["tumbleweed", "walker"])
    K.checkpoint()
    K.hop(3, liquid=True)
    K.run(10, enemies=["bandit", "walker"], blocks="?BB?")
    K.perch(2, h=7)
    K.step(2)
    K.thing("powerup", kind="lasso")
    K.run(10, enemies=["tumbleweed", ("bandit", {"period": 1.5})])
    K.secret()
    K.goal(medal=3)
    K.save("w5_1")

    K = Kit("Canyon Rails", "west", seed=52)
    K.start(lines=["The old mine rails cross the canyon.", "Vultures circle up high,\nso keep your heads down!"], skin="elder")
    K.run(8, enemies=[("flyer", {"range": 3})])
    K.mover(12, liquid=True)
    K.run(9, enemies=["bandit"], blocks="B?B")
    K.step(-3)
    K.ledges(12, medal=1)
    K.run(9, enemies=["tumbleweed", "tumbleweed"])
    K.checkpoint()
    K.crumble(10, liquid=True)
    K.cage(enemy="bandit")
    K.step(2)
    K.mover(12, liquid=True)
    K.run(10, enemies=[("flyer", {"range": 4}), "walker"], blocks="?B?")
    K.perch(2, h=7)
    K.run(9, enemies=["bandit", "bandit"])
    K.secret()
    K.goal(medal=3)
    K.save("w5_2")

    K = Kit("Ghost Town", "west", seed=53)
    K.start(lines=["This town's been empty for years...", "...except for the bandits. And\nthat runaway horse out back.",
                   "Ride the horse: at a gallop\nit rams anything in its way!"], skin="elder")
    K.run(10, enemies=["walker", "tumbleweed"])
    K.thing("mount")
    K.run(12, enemies=["bandit", "walker", "bandit"], blocks="B?B")
    K.gap(4)
    K.run(9, enemies=["tumbleweed"])
    K.cage()
    K.checkpoint()
    K.step(-2)
    K.ledges(12, medal=1)
    K.hop(4, liquid=True)
    K.run(10, enemies=[("bandit", {"range": 9}), "walker"], blocks="?BB?")
    K.step(-2)
    K.perch(2, h=7)
    K.crumble(10)
    K.thing("powerup", kind="spurs")
    K.run(10, enemies=["tumbleweed", "tumbleweed", "bandit"])
    K.secret()
    K.goal(medal=3)
    K.save("w5_3")

    K = Kit("High Noon Showdown", "west", seed=54)
    K.start(lines=["El Toro, the meanest bull in the West!", "Let him charge into the fence...\nthen stomp him while he's dizzy.",
                   "Stomp him any other time and\nhe'll just buck you off!"], skin="elder")
    K.run(10, enemies=["bandit", "tumbleweed"], blocks="?B?")
    K.ledges(10, medal=1)
    K.checkpoint()
    K.arena("boss_bull", hp=5, w=30)
    K.run(6, coins=True)
    K.perch(2, h=7)
    K.goal(medal=3, room=False)
    K.save("w5_4")


def west_map():
    M = Map("Wild West", "west", 30, 20, ground="d")
    M.island(14.5, 9.5, 14.2, 9.0, wobble=0.14, seed=5, ground="d")
    M.rect(2, 12, 12, 17, ground="s")
    M.plateau(5, 2, 12, 7, 1, ground="d")
    M.plateau(7, 3, 10, 5, 2, ground="d")              # a mesa
    M.plateau(19, 3, 26, 9, 1, ground="d")
    M.plateau(21, 4, 25, 7, 2, ground="d")
    M.plateau(22, 4, 24, 6, 3, ground="r")
    M.pond(16, 15, 1.4)
    M.node("start", 3, 14, "start")
    M.node("5-1", 8, 12, level="res://levels/w5_1.json")
    M.node("5-2", 9, 6, level="res://levels/w5_2.json")
    M.node("items", 14, 4, "house", kind="items")
    M.node("5-3", 18, 9, level="res://levels/w5_3.json")
    M.node("games", 12, 16, "minigame", game="dodgeball")
    M.node("5-4", 23, 13, level="res://levels/w5_4.json", boss=True)
    M.node("back4", 1, 10, "pipe", to="res://maps/dragon_roost.json")
    M.node("to6", 27, 13, "pipe", to="res://maps/pirate_cove.json")
    M.path("start", "5-1", via="zx")
    M.path("5-1", "5-2", via="xz")
    M.path("5-2", "items", via="xz")
    M.path("5-2", "5-3", via="xz")
    M.path("5-1", "games", via="xz")
    M.path("5-3", "5-4", via="xz")
    M.path("start", "back4", via="zx")
    M.path("5-4", "to6", via="xz")
    M.prop("sign", 4, 12, text="Wild West")
    for c in ((6, 9), (11, 9), (19, 11), (15, 6)):
        M.prop("lamp", *c)
    M.prop("block", 18, 13, height=1)
    for x in range(10, 14):
        M.prop("coin", x, 9)
    M.scatter("cactus", 14, 51)
    M.scatter("decor", 8, 52, pic=1)
    M.scatter("decor", 5, 53, pic=2)
    M.scatter("rock", 8, 54)
    M.save("wild_west")
    add_to_map("dragon_roost", [{"id": "to5", "type": "pipe", "cell": [27, 13], "to": "res://maps/wild_west.json"}],
               [["4-4", "to5"]])


# ============================================================================
# World 6: Pirate Cove (6-1 to 6-4)
# ============================================================================

def pirate():
    K = Kit("Shipwreck Shore", "pirate", seed=61)
    K.start(lines=["Ahoy! This be Pirate Cove.", "Mind the water: sharks swim\nunder every wave!",
                   "Jump quick, or they'll leap\nup and snap at ye."], skin="blue")
    K.run(10, enemies=["walker", "walker"])
    K.gap(3, liquid=True, hazard=("shark", {"range": 1}))
    K.run(10, enemies=["pirate"], blocks="B?B")
    K.cage()
    K.step(-2)
    K.ledges(12, medal=1)
    K.run(9, enemies=[("flyer", {"range": 3}), "walker"])
    K.checkpoint()
    K.hop(3, liquid=True, hazard=("shark", {"range": 4}))
    K.run(10, enemies=["pirate", "walker"], blocks="?BB?")
    K.perch(2, h=7)
    K.step(2)
    K.thing("powerup", kind="cutlass")
    K.run(10, enemies=["pirate", "pirate"])
    K.secret()
    K.goal(medal=3)
    K.save("w6_1")

    K = Kit("Walk the Plank", "pirate", seed=62)
    K.start(lines=["The crew left planks across\nthe bay. Don't fall in!", "Gulls dive at anything shiny,\nand that includes you."], skin="blue")
    K.run(8, enemies=[("flyer", {"range": 3})])
    K.mover(12, liquid=True)
    K.run(9, enemies=["pirate"], blocks="B?B")
    K.crumble(10, liquid=True)
    K.step(-2)
    K.ledges(12, medal=1)
    K.run(9, enemies=["walker", "thrower"])
    K.checkpoint()
    K.gap(4, liquid=True, hazard=("shark", {"range": 2}))
    K.cage(enemy="pirate")
    K.mover(12, liquid=True)
    K.run(10, enemies=[("flyer", {"range": 4}), "pirate"], blocks="?B?")
    K.perch(2, h=7)
    K.run(9, enemies=["pirate", "walker"])
    K.secret()
    K.goal(medal=3)
    K.save("w6_2")

    K = Kit("Skull Island", "pirate", seed=63)
    K.start(lines=["X marks the spot... somewhere\non Skull Island.", "A parrot will fly ye\nacross the wide gaps!"], skin="blue")
    K.run(10, enemies=["walker", "pirate"])
    K.thing("powerup", kind="parrot")
    K.hop(4, liquid=True, hazard=("shark", {"range": 5}))
    K.run(10, enemies=["pirate", "thrower"], blocks="B?B")
    K.step(-3)
    K.ledges(12, medal=1)
    K.cage()
    K.checkpoint()
    K.gap(5, liquid=True, hazard=("shark", {"range": 2}))
    K.run(10, enemies=["pirate", "walker", "walker"], blocks="?BB?")
    K.step(2)
    K.crumble(10, liquid=True)
    K.perch(2, h=7)
    K.hop(3, liquid=True, hazard=("shark", {"range": 3}))
    K.run(10, enemies=["pirate", "pirate"])
    K.secret()
    K.goal(medal=3)
    K.save("w6_3")

    K = Kit("Cannonbeard's Galleon", "pirate", seed=64)
    K.start(lines=["Captain Cannonbeard's aboard!", "Stomps bounce off his big hat.\nThrow a mate at him, or ground\npound him, to knock it off...",
                   "...then stomp him while he\nruns for a new one!"], skin="blue")
    K.run(10, enemies=["pirate", "walker"], blocks="?B?")
    K.ledges(10, medal=1)
    K.checkpoint()
    K.arena("boss_captain", hp=6, w=30)
    K.run(6, coins=True)
    K.perch(2, h=7)
    K.goal(medal=3, room=False)
    K.save("w6_4")


def pirate_map():
    M = Map("Pirate Cove", "pirate", 30, 20, ground="s")
    M.island(9.5, 10.5, 8.6, 8.2, wobble=0.18, seed=6, ground="s")
    M.island(23.0, 9.0, 6.0, 7.5, wobble=0.2, seed=8, ground="s")
    M.rect(5, 6, 12, 13, ground="g")
    M.plateau(6, 7, 10, 10, 1, ground="g")
    M.plateau(21, 5, 25, 9, 1, ground="g")
    M.plateau(22, 6, 24, 8, 2, ground="r")              # Skull Rock
    M.node("start", 3, 13, "start")
    M.node("6-1", 7, 15, level="res://levels/w6_1.json")
    M.node("6-2", 8, 8, level="res://levels/w6_2.json")
    M.node("items", 12, 4, "house", kind="items")
    M.node("6-3", 19, 9, level="res://levels/w6_3.json")
    M.node("6-4", 23, 13, level="res://levels/w6_4.json", boss=True)
    M.node("back5", 2, 9, "pipe", to="res://maps/wild_west.json")
    M.node("to7", 27, 10, "pipe", to="res://maps/sunscorch_desert.json")
    M.path("start", "6-1", via="zx")
    M.path("6-1", "6-2", via="xz")
    M.path("6-2", "items", via="xz")
    M.path("6-2", "6-3", via="xz")
    M.path("6-3", "6-4", via="xz")
    M.path("start", "back5", via="zx")
    M.path("6-4", "to7", via="zx")
    M.prop("sign", 4, 11, text="Pirate Cove")
    for x in range(13, 18):
        M.prop("coin", x, 10)
    M.scatter("palm", 14, 61)
    M.scatter("decor", 6, 62, pic=1)
    M.scatter("decor", 4, 63, pic=2)
    M.scatter("rock", 6, 64)
    M.save("pirate_cove")


# ============================================================================
# World 7: Sunscorch Desert (7-1 to 7-4)
# ============================================================================

def desert():
    K = Kit("Dune Sea", "desert", seed=71)
    K.start(lines=["Welcome to the Sunscorch Desert.", "Cobras spit from far away.\nKeep moving and they'll miss!",
                   "Find an ankh: it saves you\nonce from a nasty fall."], skin="purple")
    K.run(10, enemies=["walker", "walker"])
    K.gap(3)
    K.run(10, enemies=["cobra"], blocks="B?B")
    K.cage()
    K.step(-2)
    K.ledges(12, medal=1)
    K.run(10, enemies=[("flyer", {"range": 3}), "walker"])
    K.checkpoint()
    K.thing("powerup", kind="ankh")
    K.hop(3, liquid=True)
    K.run(10, enemies=["cobra", "walker"], blocks="?BB?")
    K.perch(2, h=7)
    K.step(2)
    K.thing("geyser", h=8, period=3.0)
    K.run(10, enemies=["mummy", "cobra"])
    K.secret()
    K.goal(medal=3)
    K.save("w7_1")

    K = Kit("Pyramid Steps", "desert", seed=72)
    K.start(lines=["Up the pyramid we go!", "Mummies get back up after one\nstomp. Stomp the heap again!"], skin="purple")
    K.run(9, enemies=["mummy"])
    K.step(-3)
    K.ledges(12, medal=1)
    K.run(9, enemies=["cobra"], blocks="B?B")
    K.step(-3)
    K.run(9, enemies=["mummy", "walker"])
    K.checkpoint()
    K.crumble(10)
    K.cage(enemy="mummy")
    K.step(3)
    K.run(10, enemies=["cobra", ("flyer", {"range": 4})], blocks="?B?")
    K.step(3)
    K.perch(2, h=7)
    K.thing("powerup", kind="sun_disc")
    K.run(10, enemies=["mummy", "mummy"])
    K.secret()
    K.goal(medal=3)
    K.save("w7_2")

    K = Kit("Tomb of Traps", "desert", seed=73)
    K.start(lines=["The tomb floor crumbles\nand the pits run deep.", "Stay together and\nwatch for the mummies!"], skin="purple")
    K.run(10, enemies=["mummy", "walker"])
    K.crumble(10, liquid=True)
    K.run(10, enemies=["cobra", "mummy"], blocks="B?B")
    K.mover(12, liquid=True)
    K.step(-2)
    K.ledges(12, medal=1)
    K.cage()
    K.checkpoint()
    K.hop(4, liquid=True)
    K.run(10, enemies=["mummy", "cobra", "walker"], blocks="?BB?")
    K.step(2)
    K.crumble(10)
    K.perch(2, h=7)
    K.thing("geyser", h=8, period=2.6)
    K.run(10, enemies=["cobra", "cobra", "mummy"])
    K.secret()
    K.goal(medal=3)
    K.save("w7_3")

    K = Kit("The Pharaoh's Chamber", "desert", seed=74)
    K.start(lines=["The Pharaoh floats above his tomb,\nhigher than you can jump.", "Drop on him from the top ledge,\njump off a friend's head...",
                   "...or get a friend to throw you!"], skin="purple")
    K.run(10, enemies=["mummy", "cobra"], blocks="?B?")
    K.ledges(10, medal=1)
    K.checkpoint()
    K.arena("boss_pharaoh", hp=5, w=30)
    K.run(6, coins=True)
    K.perch(2, h=7)
    K.goal(medal=3, room=False)
    K.save("w7_4")


def desert_map():
    M = Map("Sunscorch Desert", "desert", 30, 20, ground="s")
    M.island(14.5, 9.5, 14.2, 9.0, wobble=0.12, seed=7, ground="s")
    M.plateau(18, 3, 26, 11, 1, ground="t")              # the great pyramid, in steps
    M.plateau(19, 4, 25, 10, 2, ground="t")
    M.plateau(20, 5, 24, 9, 3, ground="t")
    M.plateau(21, 6, 23, 8, 4, ground="t")
    M.plateau(4, 3, 9, 7, 1, ground="t")
    M.rect(10, 12, 14, 16, ground="g")
    M.pond(12, 14, 1.8)                                   # an oasis
    M.node("start", 3, 14, "start")
    M.node("7-1", 7, 11, level="res://levels/w7_1.json")
    M.node("7-2", 6, 5, level="res://levels/w7_2.json")
    M.node("items", 13, 4, "house", kind="items")
    M.node("7-3", 16, 8, level="res://levels/w7_3.json")
    M.node("games", 16, 15, "minigame", game="lava")
    M.node("7-4", 22, 7, level="res://levels/w7_4.json", boss=True)
    M.node("back6", 1, 10, "pipe", to="res://maps/pirate_cove.json")
    M.node("to8", 27, 14, "pipe", to="res://maps/planet_zorb.json")
    M.path("start", "7-1", via="zx")
    M.path("7-1", "7-2", via="xz")
    M.path("7-2", "items", via="xz")
    M.path("7-2", "7-3", via="zx")
    M.path("7-1", "games", via="zx")
    M.path("7-3", "7-4", via="xz")
    M.path("start", "back6", via="zx")
    M.path("7-4", "to8", via="zx")
    M.prop("sign", 4, 12, text="Sunscorch Desert")
    for c in ((6, 9), (10, 9), (15, 11), (17, 5)):
        M.prop("lamp", *c)
    for x in range(9, 13):
        M.prop("coin", x, 3)
    M.scatter("palm", 6, 71, region=(9, 11, 15, 17))
    M.scatter("cactus", 6, 72)
    M.scatter("decor", 6, 73, pic=0)
    M.scatter("decor", 5, 74, pic=1)
    M.scatter("rock", 6, 75)
    M.save("sunscorch_desert")


# ============================================================================
# World 8: Planet Zorb (8-1 to 8-4)
# ============================================================================

def alien():
    K = Kit("Crash Site", "alien", seed=81)
    K.start(lines=["We crash-landed on Planet Zorb!", "Grab a blaster: SPIN fires a bolt\nthat zaps anything ahead.",
                   "Blinkers teleport right next\nto you, so stay on your toes!"], skin="wisp")
    K.thing("powerup", kind="blaster")
    K.run(10, enemies=["walker", "walker"])
    K.gap(3, liquid=True)
    K.run(10, enemies=["blinker"], blocks="B?B")
    K.cage()
    K.step(-2)
    K.ledges(12, medal=1)
    K.run(10, enemies=[("flyer", {"range": 3}), "walker"])
    K.checkpoint()
    K.hop(3, liquid=True)
    K.run(10, enemies=["blinker", "walker"], blocks="?BB?")
    K.perch(2, h=7)
    K.step(2)
    K.run(10, enemies=["tripod", "walker"])
    K.secret()
    K.goal(medal=3)
    K.save("w8_1")

    K = Kit("Goo Lagoon", "alien", seed=82)
    K.start(lines=["Don't touch the green goo!", "Tripods stand tall. Spin their\nlegs to trip them up!"], skin="wisp")
    K.run(10, enemies=["tripod"])
    K.hop(4, liquid=True)
    K.run(9, enemies=["blinker", "walker"], blocks="B?B")
    K.crumble(10, liquid=True)
    K.step(-2)
    K.ledges(12, medal=1)
    K.cage(enemy="blinker")
    K.checkpoint()
    K.mover(12, liquid=True)
    K.run(10, enemies=["tripod", ("flyer", {"range": 4})], blocks="?B?")
    K.step(2)
    K.perch(2, h=7)
    K.hop(3, liquid=True)
    K.run(10, enemies=["blinker", "blinker"])
    K.secret()
    K.goal(medal=3)
    K.save("w8_2")

    K = Kit("Moon Base Zeta", "alien", seed=83)
    K.start(lines=["Moon boots make you float\nlike you're on the moon!", "The lift vents blow you up high.\nFind what's hidden up there!"], skin="wisp")
    K.thing("powerup", kind="moon_boots")
    K.run(10, enemies=["walker", "blinker"])
    K.mover(12, liquid=True)
    K.run(10, enemies=["tripod"], blocks="B?B")
    K.thing("fan", n=6, w=2, h=8)
    K.step(-3)
    K.ledges(12, medal=1)
    K.cage()
    K.checkpoint()
    K.crumble(10, liquid=True)
    K.run(10, enemies=["tripod", "blinker", "walker"], blocks="?BB?")
    K.step(3)
    K.perch(2, h=7)
    K.gap(5, liquid=True)
    K.run(10, enemies=[("flyer", {"range": 3, "vertical": True}), "tripod"])
    K.secret()
    K.goal(medal=3)
    K.save("w8_3")

    K = Kit("The Mothership", "alien", seed=84)
    K.start(lines=["The Mothership is coming!", "When it hovers low with its beam on,\nstomp its glass dome!",
                   "Stay out of the beam, or it'll\nsuck you up into the hull!"], skin="wisp")
    K.thing("powerup", kind="blaster")
    K.run(10, enemies=["blinker", "walker"], blocks="?B?")
    K.ledges(10, medal=1)
    K.checkpoint()
    K.arena("boss_ufo", hp=6, w=30)
    K.run(6, coins=True)
    K.perch(2, h=7)
    K.goal(medal=3, room=False)
    K.save("w8_4")


def alien_map():
    M = Map("Planet Zorb", "alien", 30, 20, ground="z")
    M.island(14.5, 9.5, 14.0, 8.8, wobble=0.2, seed=13, ground="z")
    M.plateau(4, 3, 10, 8, 1, ground="y")
    M.plateau(6, 4, 8, 6, 2, ground="y")
    M.plateau(19, 9, 26, 16, 1, ground="z")
    M.plateau(21, 10, 25, 15, 2, ground="y")
    M.plateau(22, 11, 24, 14, 3, ground="y")
    M.pond(14, 14, 1.6)
    M.node("start", 3, 14, "start")
    M.node("8-1", 7, 11, level="res://levels/w8_1.json")
    M.node("8-2", 9, 5, level="res://levels/w8_2.json")
    M.node("items", 14, 4, "house", kind="items")
    M.node("8-3", 17, 8, level="res://levels/w8_3.json")
    M.node("games", 10, 16, "minigame", game="survival")
    M.node("8-4", 23, 12, level="res://levels/w8_4.json", boss=True)
    M.node("back7", 1, 10, "pipe", to="res://maps/sunscorch_desert.json")
    M.path("start", "8-1", via="zx")
    M.path("8-1", "8-2", via="xz")
    M.path("8-2", "items", via="xz")
    M.path("8-2", "8-3", via="xz")
    M.path("8-1", "games", via="xz")
    M.path("8-3", "8-4", via="xz")
    M.path("start", "back7", via="zx")
    M.prop("sign", 4, 12, text="Planet Zorb")
    for x in range(14, 18):
        M.prop("coin", x, 6)
    M.scatter("crystal", 12, 81)
    M.scatter("mushroom", 8, 82)
    M.scatter("decor", 6, 83, pic=2)
    M.scatter("decor", 5, 84, pic=3)
    M.save("planet_zorb")


# ============================================================================
# The secret level: opens once every campaign medal is found (a "secret" node)
# ============================================================================

def secret():
    K = Kit("The Crown Vault", "castle", seed=99)
    K.start(lines=["Every medal found?! The vault is open!", "It's the toughest run in the game...",
                   "...and the richest. Grab everything!"], skin="elder")
    K.run(10, enemies=["walker", "thrower"], blocks="?B?")
    K.gap(4, liquid=True, hazard=("ember", {"height": 5, "period": 1.4}))
    K.run(8, enemies=["shellback"])
    K.crumble(10, liquid=True)
    K.step(-3)
    K.ledges(12, medal=1)
    K.hop(4, liquid=True, hazard=("ember", {"height": 6, "period": 1.2}))
    K.run(10, enemies=["charger", "bomber"], blocks="?BB?")
    K.checkpoint()
    K.mover(12, liquid=True)
    K.thing("powerup", kind="star")
    K.run(12, enemies=["skeleton", "werewolf", "mummy"])
    K.step(2)
    K.crumble(10, liquid=True)
    K.perch(2, h=7)
    K.gap(5, liquid=True, hazard=("ember", {"height": 6, "period": 1.0}))
    K.run(12, enemies=["tripod", "pirate", "bandit"], blocks="?B?B?")
    K.cage()
    K.secret()
    K.goal(medal=3)
    K.save("secret_vault")
    from add_houses import free_cell  # noqa: E402
    path = os.path.join(ROOT, "maps", "world_1.json")
    d = json.load(open(path))
    if not any(n["id"] == "vault" for n in d["nodes"]):
        start = next(n for n in d["nodes"] if n["id"] == "start")
        cell = free_cell(d, start["cell"])
        add_to_map("world_1", [{"id": "vault", "type": "level", "cell": cell, "level": "res://levels/secret_vault.json",
                                "secret": True}], [["start", "vault"]])
    else:
        print("world_1: already has the vault")


PARTS = {"graveyard": graveyard, "west": west, "west_map": west_map, "pirate": pirate, "pirate_map": pirate_map,
         "desert": desert, "desert_map": desert_map, "alien": alien, "alien_map": alien_map, "secret": secret}

if __name__ == "__main__":
    for key in sys.argv[1:] or list(PARTS):
        PARTS[key]()
