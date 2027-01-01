class_name Catalog

## Every entity type a level can contain. The game spawns from it and the level
## editor builds its palette and property panel from it. Prop defaults also
## define the prop's type in the editor (bool / int / float / String / Array).

const DIR := "res://scripts/entities/"

const TYPES := {
	# --- Enemies ---
	"walker": {"script": "walker.gd", "group": "Enemies", "icon": "walker_slime",
		"help": "Walks back and forth. Stomp it.", "props": {"dir": -1, "edge_turn": false, "speed": 60}},
	"chick": {"script": "chick.gd", "group": "Enemies", "icon": "king_chicken",
		"help": "A cluckling: one of King Clucksworth's tiny hens. Small and quick, goes for the nearest player. Stomp it.",
		"props": {"dir": -1, "edge_turn": false, "speed": 120}},
	"spiky": {"script": "spiky.gd", "group": "Enemies", "icon": "spiky_hedgehog",
		"help": "Can't be stomped or spun. Throw a friend at it.", "props": {"dir": -1, "edge_turn": false}},
	"turtle": {"script": "turtle.gd", "group": "Enemies", "icon": "turtle",
		"help": "Stomp into a shell, then kick it.", "props": {"dir": -1, "edge_turn": true}},
	"flyer": {"script": "flyer.gd", "group": "Enemies", "icon": "flyer_bird",
		"help": "Flies a patrol. range = tiles.", "props": {"range": 3, "vertical": false, "speed": 1.0}},
	"hopper": {"script": "hopper.gd", "group": "Enemies", "icon": "hopper_frog",
		"help": "Leaps toward players.", "props": {}},
	"plant": {"script": "plant.gd", "group": "Enemies", "icon": "plant",
		"help": "Lives in a pipe: put it on the pipe's LEFT top cell.", "props": {"fire": false}},
	"ghost": {"script": "ghost.gd", "group": "Enemies", "icon": "ghost",
		"help": "Creeps up while your back is turned, freezes when you look. Floats through walls. Spin it.", "props": {}},
	"skeleton": {"script": "skeleton.gd", "group": "Enemies", "icon": "skeleton",
		"help": "Stomps and spins only knock it into a pile that gets back up. Throw a friend at it.",
		"props": {"dir": -1, "edge_turn": true, "speed": 70}},
	"thrower": {"script": "thrower.gd", "group": "Enemies", "icon": "thrower_goblin",
		"help": "Lobs projectiles at players.", "props": {}},
	"charger": {"script": "charger.gd", "group": "Enemies", "icon": "charger",
		"help": "A boar: when it sees a player on its level ahead, it paws the ground and charges. Walls daze it. Stomp it.",
		"props": {"dir": -1, "edge_turn": true, "speed": 50}},
	"bomber": {"script": "bomber.gd", "group": "Enemies", "icon": "bomber",
		"help": "Stomp it to light the fuse, then kick it (touch it from the side). Boom: hurts players, knocks out enemies, smashes bricks.",
		"props": {"dir": -1, "edge_turn": true}},
	"diver": {"script": "diver.gd", "group": "Enemies", "icon": "diver",
		"help": "Place it where it should perch, up high: it swoops at players passing below, then flies back.", "props": {}},
	"splitter": {"script": "splitter.gd", "group": "Enemies", "icon": "splitter",
		"help": "A big hopping slime: stomp it and it splits into two small ones. size 2 = big, 1 = small.",
		"props": {"dir": -1, "size": 2}},
	"mole": {"script": "mole.gd", "group": "Enemies", "icon": "mole",
		"help": "Tunnels under the floor (a moving mound) toward players, pops up next to them, then dives. Hit it while it's up.",
		"props": {}},
	"jelly": {"script": "jelly.gd", "group": "Enemies", "icon": "jelly",
		"help": "Drifts up and down `range` tiles. Its tentacles sting, but landing on it is a super bounce. Spin it to pop it.",
		"props": {"range": 2}},
	"spider": {"script": "spider.gd", "group": "Enemies", "icon": "spider",
		"help": "Put it just under a ceiling: it drops on its thread onto players below, then climbs back up.", "props": {}},
	"dropper": {"script": "dropper.gd", "group": "Enemies", "icon": "dropper",
		"help": "Rides a cloud over the group, dropping spiky enemies (3 of its own at most). Stomp it from a friend's head.",
		"props": {}},
	"puffer": {"script": "puffer.gd", "group": "Enemies", "icon": "puffer",
		"help": "Puffs into a spiky ball when players come close: stomp or spin it only while it's small.",
		"props": {"dir": -1, "edge_turn": true, "speed": 45}},
	"mimic": {"script": "mimic.gd", "group": "Enemies", "icon": "mimic",
		"help": "Looks just like a ? block (but never blinks). Wakes and hops after players who come close; bonk it from below while it sleeps.",
		"props": {}},
	"drake": {"script": "drake.gd", "group": "Enemies", "icon": "drake",
		"help": "Dragon whelp: hovers back and forth over `range` tiles and spits a fireball at the nearest player every `period` s.",
		"props": {"range": 3, "period": 2.6}},
	"shellback": {"script": "shellback.gd", "group": "Enemies", "icon": "shellback",
		"help": "Armoured beetle: stomps bounce off and spins don't hurt it. Ground pound it, throw a friend at it, or blast it with a synced pound.",
		"props": {"dir": -1, "edge_turn": true, "speed": 50}},
	"ember": {"script": "ember.gd", "group": "Hazards", "icon": "ember",
		"help": "Lava bubble: put it in lava (or a pit). Leaps `height` tiles up every `period` s. Only a star or a synced pound puts it out.",
		"props": {"height": 5, "period": 1.6}},
	"vampire": {"script": "vampire.gd", "group": "Enemies", "icon": "vampire",
		"help": "Walks slowly, then turns into a bat and swoops at the nearest player for a few seconds.",
		"props": {"speed": 45}},
	"werewolf": {"script": "werewolf.gd", "group": "Enemies", "icon": "werewolf",
		"help": "Prowls fast; howls, then pounces at a player on its level. Spins only shove it back.",
		"props": {"speed": 95}},
	"ghoul": {"script": "ghoul.gd", "group": "Enemies", "icon": "ghoul",
		"help": "Hides underground until a player comes within `range` tiles, then rises and shambles after them.",
		"props": {"range": 4, "speed": 40}},
	"bandit": {"script": "bandit.gd", "group": "Enemies", "icon": "bandit",
		"help": "Wild West gunslinger: draws and fires a bullet straight ahead at a player on its level within `range` tiles, every `period` s.",
		"props": {"range": 8, "period": 1.8}},
	"tumbleweed": {"script": "tumbleweed.gd", "group": "Enemies", "icon": "tumbleweed",
		"help": "Bounds along the ground in big hops, turning at walls. Stomp or spin it.", "props": {"dir": -1, "speed": 150}},
	"pirate": {"script": "pirate.gd", "group": "Enemies", "icon": "pirate",
		"help": "Peg-legged pirate: lunges with its cutlass at a player close ahead, then rests.", "props": {"dir": -1, "speed": 55}},
	"shark": {"script": "shark.gd", "group": "Enemies", "icon": "shark",
		"help": "Put it in the top row of a pool: cruises `range` tiles (just its fin showing) and leaps at players passing above.",
		"props": {"range": 2, "speed": 70}},
	"mummy": {"script": "mummy.gd", "group": "Enemies", "icon": "mummy",
		"help": "Shambles after players. A stomp only knocks it into a heap that gets back up: stomp it again (or spin it) to finish it.",
		"props": {"dir": -1, "speed": 38}},
	"cobra": {"script": "cobra.gd", "group": "Enemies", "icon": "cobra",
		"help": "Rears up and spits venom in an arc at players within `range` tiles, every `period` s.", "props": {"range": 7, "period": 2.0}},
	"blinker": {"script": "blinker.gd", "group": "Enemies", "icon": "blinker",
		"help": "One-eyed alien: every `period` s it teleports right next to the nearest player.", "props": {"dir": -1, "speed": 60, "period": 3.0}},
	"tripod": {"script": "tripod.gd", "group": "Enemies", "icon": "tripod",
		"help": "Tall alien walker that drips goo on players below. Stomp the pod on top, or spin its legs to trip it, then stomp it.",
		"props": {"dir": -1, "speed": 45}},
	"crusher": {"script": "crusher.gd", "group": "Hazards", "icon": "crusher", "foot": Vector2i(2, 2),
		"help": "Slams down on players below. Solid, can't be beaten.", "props": {}},
	"cannon": {"script": "cannon.gd", "group": "Hazards", "icon": "cannon",
		"help": "Fires bullets toward players.", "props": {"period": 3.0}},
	"firebar": {"script": "firebar.gd", "group": "Hazards", "icon": "ball_fire",
		"help": "Rotating fire chain. Negative speed = other way.", "props": {"length": 4, "speed": 90}},
	"saw": {"script": "saw.gd", "group": "Hazards", "icon": "saw",
		"help": "Spinning saw on a path (\"dx,dy dx,dy\" in tiles, like a mover). Hurts on touch, can't be beaten. channel 0 = always moves.",
		"props": {"path": "0,0 4,0", "speed": 120, "channel": 0}},
	"ladder": {"script": "ladder3d.gd", "group": "Platforms", "tile_icon": "ladder",
		"help": "A ladder. Islands and 3D levels: up the cliff beside its cell (dir n / e / s / w, or empty: the highest side), h steps tall (0: up to that side's top); push toward it to climb, away to go down, Jump to leap off. A side-on level: h tiles of rungs up from its cell (0: 3), climbed like ladder tiles.",
		"props": {"dir": "", "h": 0}},
	"spike_trap": {"script": "spike_trap.gd", "group": "Hazards", "tile_icon": "spikes",
		"help": "Spikes, w tiles wide (placed at its left cell). period 0 = always up (a spike floor, in 3D too); else they pop up for `up` s every `period` s, rattling just before (offset: when in the cycle - ripple a row of them).",
		"props": {"w": 1, "period": 0.0, "up": 1.2, "offset": 0.0}},
	# --- Platforms & items ---
	"mover": {"script": "mover.gd", "group": "Platforms", "tile_icon": "mover_M",
		"help": "Moving platform. path: \"dx,dy dx,dy\" in tiles. channel 0 = always moves.",
		"props": {"w": 3, "path": "0,0 4,0", "speed": 100, "channel": 0}},
	"falling": {"script": "falling.gd", "group": "Platforms", "tile_icon": "falling_M",
		"help": "Drops shortly after someone stands on it.", "props": {"w": 3}},
	"spring": {"script": "pickups.gd", "group": "Platforms", "icon": "spring",
		"help": "Big bounce (hold jump for more).", "props": {}},
	"bumper": {"script": "bumper.gd", "group": "Platforms", "icon": "bumper",
		"help": "Pinball bumper: throws whoever touches it away from its middle.", "props": {}},
	"fan": {"script": "fan.gd", "group": "Platforms", "icon": "fan",
		"help": "Blows players upward: w tiles wide (placed at its left cell), h tiles high. channel 0 = always on.",
		"props": {"w": 2, "h": 6, "channel": 0}},
	"geyser": {"script": "geyser.gd", "group": "Platforms", "icon": "geyser",
		"help": "Steam vent: every `period` s it rumbles, then blasts anyone above it `h` tiles up.",
		"props": {"h": 8, "period": 3.0}},
	"coin": {"script": "pickups.gd", "group": "Items", "icon": "coin", "help": "Tip: paint coins with the 'o' tile. Each shows gold, silver or bronze (picked by its cell; all worth 1), and about 1 in 15 comes as a red coin.", "props": {}},
	"red_coin": {"script": "pickups.gd", "group": "Items", "icon": "coin_red", "help": "A red coin: worth 5 on the coin counter.", "props": {}},
	"green_coin": {"script": "pickups.gd", "group": "Items", "icon": "coin_green",
		"help": "A hidden green coin: n = 1..10, once each per level (and per island). Find all ten and a green crown appears where the last one was.", "props": {"n": 1}},
	"light_coin": {"script": "pickups.gd", "group": "Items", "icon": "coin", "experimental": true,
		"help": "A Light coin: n = 1..3. Shown in the level's Light version (and round a player of Light); all three give a 1-UP. Levels without any get three placed for them.", "props": {"n": 1}},
	"dark_coin": {"script": "pickups.gd", "group": "Items", "icon": "coin_silver", "experimental": true,
		"help": "A Dark coin: n = 1..3. Shown in the level's Dark version (and round a burdened player); all three give a 1-UP. Levels without any get three placed for them.", "props": {"n": 1}},
	"blue_coin": {"script": "blue_coin.gd", "group": "Items", "icon": "coin_blue",
		"help": "A blue coin: an outline until a Blue Switch of the same set is pressed, then a coin for its time. Take the whole set in time for a 1-UP.", "props": {"set": 1}},
	"medal": {"script": "pickups.gd", "group": "Items", "icon": "medal",
		"help": "A crown (gold, silver, bronze): n = 1, 2, 3 once each per level. Found crowns are wearable hats.", "props": {"n": 1}},
	"seed": {"script": "pickups.gd", "group": "Items", "icon": "seed_acorn",
		"help": "A seed: money for the world's shop (the level's world's kind). There again every run, and as many as you like. Every 25 picked up hatch a rare sprout.", "props": {}},
	"scroll": {"script": "pickups.gd", "group": "Items", "icon": "scroll",
		"help": "A verse scroll: n = 1, 2... once each per level. Whoever finds it holds it up and its Bible verse is read out, and it's kept in the Book.", "props": {"n": 1}},
	"golden_sprout": {"script": "pickups.gd", "group": "Items", "icon": "sprout_v78",
		"help": "The world's hidden pet (world = 0-7): one per world, hide it well. It joins whoever finds it.", "props": {"world": 0}},
	"powerup": {"script": "pickups.gd", "group": "Items", "icon": "power_speed",
		"help": "kind: speed, jump, triple_jump, star, 1up, wings (Dragon Wings), lasso, spurs, cutlass, parrot, ankh, sun_disc, blaster, moon_boots, bubbles (Bubble Blaster), bow, fire_flower, hammer, claws (Climbing Claws), jetpack, magnet (Coin Magnet), twin (Twin Berry: a copy of you that copies your moves).", "props": {"kind": "speed"}},
	"item_box": {"script": "item_box.gd", "group": "Items", "icon": "item_box",
		"help": "Battle item box: touch it for a random power-up from any world; it comes back after 8 s.", "props": {}},
	"chest": {"script": "chest.gd", "group": "Secrets", "chest_icon": "gold",
		"help": "Treasure chest: grab it or hit it to open. tier: auto (rolled), wood (coins), iron (a power-up), gold (a life + coins), crystal (a hat to keep).",
		"props": {"tier": "auto"}},
	"secret_hat": {"script": "secret_hat.gd", "group": "Secrets", "icon": "gift",
		"help": "A hidden gift: the first to open it keeps the hat inside (hat = a hat id, e.g. duck, cone, banana). Already have it? 50 coins.",
		"props": {"hat": "duck"}},
	"heart": {"script": "pickups.gd", "group": "Items", "icon": "power_1up",
		"help": "1-up heart: an extra life for whoever grabs it.", "props": {}},
	"checkpoint": {"script": "pickups.gd", "group": "Items", "icon": "checkpoint", "help": "Respawn point once reached.", "props": {}},
	"mount": {"script": "mount.gd", "group": "Items", "icon": "mount_lizard",
		"help": "Rideable: land on it or GRAB it, GRAB again to hop off. Takes one hit. kind: lizard (flutter), yak (ram), bat (flaps), horse (gallop + ram), turtle (swims), camel (2 extra hops, spike-proof), saucer (hover); empty = the theme's.",
		"props": {"kind": ""}},
	"goal": {"script": "pickups.gd", "group": "Items", "icon": "goal", "help": "Finish line. One per level.", "props": {}},
	"goal_interact": {"script": "pickups.gd", "group": "Items", "icon": "goal_red",
		"help": "Red finish flag. Press GRAB beside it to finish; starts the 10-second level countdown.", "props": {}},
	# --- Secrets ---
	"warp": {"script": "warp.gd", "group": "Secrets", "tile_icon": "pipe_TL",
		"help": "Warp pipe. Put it on a pipe's LEFT top cell. Crouch on it to come out of the warp named `to`. No `to` = exit only.",
		"props": {"id": "a", "to": ""}},
	"portal3d": {"script": "portal3d.gd", "group": "Secrets", "drawn_icon": "portal3d",
		"help": "Into one of this level's 3D sections (saved in the level: the Level panel's 3D sections, or this portal's New 3D section) the group plays, then comes back out of. look: portal (a ring: stand in it and press Up) or the older pipe (on a pipe's LEFT top cell, crouch). Portals are the way between 2D and 3D; stump pipes stay for moving round inside a level. Its exit portals bring everyone back here, or to the portal their `portal` names; its goal flag clears the level.",
		"props": {"id": "p1", "section": "", "look": "portal"}},
	"hill": {"script": "hill.gd", "group": "Secrets", "drawn_icon": "hill",
		"help": "Minigames (King of the Hill, Rugby end zones): a scoring zone, placed at its bottom-left. The hill moves between them. In a 3D party world it's a hill ring, as the Party group's Hill.",
		"props": {"w": 5, "h": 4}},
	"room": {"script": "room.gd", "group": "Secrets", "drawn_icon": "room",
		"help": "Bonus room: place at its bottom-left, past the right end of the level. The camera only shows it from inside.",
		"props": {"w": 24, "h": 12}},
	# --- Party (a 3D party world's pieces: MapGame.with_pieces reads them; the Island Editor only, in play they're unseen) ---
	"party_spawn": {"script": "party_piece.gd", "group": "Party", "icon": "checkpoint", "map_only": true,
		"help": "3D party worlds: where a player starts (one each, up to 8 or more). top: a height of its own (-1000: the ground's).",
		"props": {"top": -1000.0}},
	"party_hill": {"script": "hill.gd", "group": "Party", "drawn_icon": "hill",
		"help": "Party games: a King of the Hill ring (the hill moves between them), or a Rugby end zone (the first two). The same as the Hill Zone: in a side-on level a w x h tile box from its bottom-left.",
		"props": {"w": 5, "h": 4}},
	"party_coin": {"script": "party_piece.gd", "group": "Party", "icon": "coin", "map_only": true,
		"help": "3D party worlds: a coin to grab (Coin Rush: it comes back). over: how high over the ground; top: a height of its own (-1000: the ground's).",
		"props": {"over": 0.3, "top": -1000.0}},
	"party_gate": {"script": "party_piece.gd", "group": "Party", "tile_icon": "pipe_TL", "map_only": true,
		"help": "3D party worlds (Gladiator Waves): where the enemies come in.",
		"props": {}},
	"party_block": {"script": "party_piece.gd", "group": "Party", "tile_icon": "ledge_M", "map_only": true,
		"help": "3D party worlds: a block, w x d cells from its cell. kind: ledge (jump up through it), solid, crumble (gives way when stood on), bounce. over: its top this high over the highest ground under it (or over top, if set); thick: how deep it is.",
		"props": {"kind": "ledge", "w": 2, "d": 2, "over": 2.4, "thick": 0.35, "top": -1000.0}},
	"party_route": {"script": "party_piece.gd", "group": "Party", "icon": "power_speed", "map_only": true,
		"help": "3D Race: a point on the way for the bots, taken in order of n (then as placed). They head for the point after the one they're nearest, and the flag after the last.",
		"props": {"n": 1}},
	# --- Hubs (2D hubs: the islands' nodes as things in a level, hub_door.gd) ---
	"level_door": {"script": "hub_door.gd", "group": "Hubs", "drawn_icon": "level_door", "node": "level",
		"help": "A level's entrance (a little display: its number, name and crowns). Up in front of it plays `level` (a level file), then everyone comes back out of this door. Opens once `needs` (a level file) is cleared and `crowns` crowns are found. label: what the display calls it (\"\" = its campaign number).",
		"props": {"id": "d1", "level": "", "label": "", "needs": "", "crowns": 0}},
	"house_door": {"script": "hub_door.gd", "group": "Hubs", "drawn_icon": "house", "node": "house",
		"help": "A house, as on the islands: kind items (mystery chests: pick three), slots (Lucky Slots), lives (1-UP House) - once per cleared level - shop, or powers (everyone gets a power-up). needs / crowns: what opens it.",
		"props": {"id": "h1", "kind": "items", "needs": "", "crowns": 0}},
	"minigame_door": {"script": "hub_door.gd", "group": "Hubs", "drawn_icon": "minigame", "node": "minigame",
		"help": "A versus minigame (game = a file in levels/minigames, e.g. coin_rush), then back out of this door. The winner takes a star into the next level.",
		"props": {"id": "m1", "game": "coin_rush", "needs": "", "crowns": 0}},
	"hub_pipe": {"script": "hub_door.gd", "group": "Hubs", "drawn_icon": "pipe", "node": "pipe",
		"help": "On to an island (`to` = a maps/ file) or another hub level (a level file: everyone comes out of its hub pipe that leads back here, if it has one). Up in front of it.",
		"props": {"id": "p1", "to": "", "needs": "", "crowns": 0}},
	"hub_place": {"script": "hub_place.gd", "group": "Hubs", "icon": "sign",
		"help": "A named place (as the Island Editor's Places): a w x h tile box, placed at its bottom-left. Walk into it and the title along the top shows its name (a village, a wood, a peak).",
		"props": {"name": "Sprout Village", "w": 20, "h": 12}},
	# --- NPCs & puzzles ---
	"guide": {"script": "npc.gd", "group": "NPCs", "icon": "guide_green",
		"help": "Talks while players are near. One bubble per line. skin: green, blue, purple, elder, mole, owl, wisp.",
		"props": {"lines": ["Welcome!"], "skin": "green"}},
	"sign": {"script": "npc.gd", "group": "NPCs", "icon": "sign", "help": "Shows text when players are near.", "props": {"text": "Go right!"}},
	"captive": {"script": "captive.gd", "group": "NPCs", "icon": "cage",
		"help": "Rescue target. Break the cage with a spin, ground pound or throw; with a channel, that channel opens it too. Pick the sprout inside (or leave it to pick one).",
		"props": {"channel": 0, "sprout": -1}},
	"helper": {"script": "helper.gd", "group": "NPCs", "icon": "helper",
		"help": "Powers its channel once `need` players gather within `radius` tiles.",
		"props": {"need": 4, "radius": 3, "channel": 1, "ask": "I need more hands here!", "thanks": "Thanks, everyone!"}},
	"plate": {"script": "switch.gd", "group": "Puzzles", "icon": "plate",
		"help": "On while weight >= need (a tower of 3 weighs 3).", "props": {"need": 2, "channel": 1, "latch": false}},
	"lever": {"script": "switch.gd", "group": "Puzzles", "icon": "lever", "help": "Spin next to it to flip.", "props": {"channel": 1, "start_on": false}},
	"target": {"script": "target.gd", "group": "Puzzles", "icon": "target",
		"help": "Archery target: shoot it with the Bow to power its channel (latch: for good, else `time` s). move = tiles it bobs up and down, speed = bobs a second.",
		"props": {"channel": 0, "latch": true, "time": 5, "move": 0, "speed": 0.5}},
	"blue_switch": {"script": "blue_switch.gd", "group": "Puzzles", "icon": "pswitch",
		"help": "Blue switch: stomp, spin or Grab it and the Blue Coins of its set turn real for `time` seconds, ticking. All of them in time: a 1-UP; time up, the rest fade back to outlines.",
		"props": {"set": 1, "time": 10}},
	"pswitch": {"script": "pswitch.gd", "group": "Puzzles", "icon": "pswitch",
		"help": "Timer switch: stomp or spin it to power its channel for `time` seconds, then it resets.",
		"props": {"channel": 1, "time": 10}},
	"quake_block": {"script": "quake_block.gd", "group": "Puzzles", "icon": "quake_slab",
		"help": "Cracked slab, 2 wide and h tall. Only `need` friends ground pounding together beside it break it (fewer when fewer play).",
		"props": {"need": 2, "h": 3}},
	"gate": {"script": "gate.gd", "group": "Puzzles", "tile_icon": "gate",
		"help": "Opens while its channel is on (invert: closes instead).", "props": {"channel": 1, "h": 3, "invert": false}},
	# --- Bosses ---
	"arena": {"script": "arena.gd", "group": "Bosses", "drawn_icon": "arena",
		"help": "Place at the arena's bottom-left. Locks the camera and powers its channel during the fight. fit: the camera frames the boss along with the players (big flying bosses).",
		"props": {"w": 22, "h": 11, "channel": 9, "fit": false}},
	"boss_blob": {"script": "boss_blob.gd", "group": "Bosses", "icon": "blob_king",
		"help": "World 1 boss. channel = its arena's channel.", "props": {"channel": 9, "hp": 5}},
	"boss_golem": {"script": "boss_golem.gd", "group": "Bosses", "icon": "frost_golem",
		"help": "World 2 boss. channel = its arena's channel.", "props": {"channel": 9, "hp": 5}},
	"boss_phantom": {"script": "boss_phantom.gd", "group": "Bosses", "icon": "phantom_king",
		"help": "World 3 boss. Only hurt while dazed after a swoop. channel = its arena's channel.", "props": {"channel": 9, "hp": 5}},
	"boss_skeleton": {"script": "boss_skeleton.gd", "group": "Bosses", "icon": "skeleton_king",
		"help": "Spooky Hollow's graveyard boss. Stomp him into a bone pile, then ground pound the pile (a synced pound hits twice). channel = its arena's channel.",
		"props": {"channel": 9, "hp": 6}},
	"boss_dragon": {"script": "boss_dragon.gd", "group": "Bosses", "icon": "sky_dragon",
		"help": "World 4 boss. Flies; its back is a platform. Only friends ground pounding TOGETHER on its back hurt it. channel = its arena's channel.",
		"props": {"channel": 9, "hp": 4}},
	"boss_bull": {"script": "boss_bull.gd", "group": "Bosses", "icon": "el_toro",
		"help": "Wild West boss, El Toro: charges into walls and is only hurt while dazed. channel = its arena's channel.",
		"props": {"channel": 9, "hp": 5}},
	"boss_captain": {"script": "boss_captain.gd", "group": "Bosses", "icon": "captain",
		"help": "Pirate boss: knock his hat off (throw a friend, ground pound, blast), then stomp him. channel = its arena's channel.",
		"props": {"channel": 9, "hp": 6}},
	"boss_pharaoh": {"script": "boss_pharaoh.gd", "group": "Bosses", "icon": "pharaoh",
		"help": "Desert boss: floats out of a jump's reach (drop on him from a ledge, a friend's head or a throw). channel = its arena's channel.",
		"props": {"channel": 9, "hp": 5}},
	"boss_ufo": {"script": "boss_ufo.gd", "group": "Bosses", "icon": "mothership",
		"help": "Alien boss: stomp its dome while it hovers low with its tractor beam on; blaster bolts hurt it any time. channel = its arena's channel.",
		"props": {"channel": 9, "hp": 6}},
	"boss_chicken": {"script": "boss_chicken.gd", "group": "Bosses", "icon": "king_chicken",
		"help": "King Clucksworth, a giant rooster king: peck rushes (a wall dazes him), flap jumps that slam down a shockwave (jump it; it winds him), and eggs. Stomp him while he's dazed or winded. channel = its arena's channel.",
		"props": {"channel": 9, "hp": 6}},
	# --- Decor ---
	"scenery": {"script": "scenery.gd", "group": "Decor", "tile_icon": "decor_0",
		"help": "Decoration only: the theme's scenery picture `pic` (0-7). scale, flip, and front = drawn over the players.",
		"props": {"pic": 0, "scale": 1.0, "flip": false, "front": false}},
	"island_prop": {"script": "island_prop.gd", "group": "Decor", "island_prop": "tree",
		"help": "Decoration only: one of the islands' props (kind: tree, pine, palm, bush, rock, hedge, cactus, mushroom, crystal, flower, snowman, fence, lamp, grave, sign, block, coin, decor), the same as the Island Editor's. scale, flip, front = over the players.",
		"props": {"kind": "tree", "scale": 1.0, "flip": false, "front": false}},
	# --- Spawned at runtime only ---
	"ball": {"script": "ball.gd", "group": "", "icon": "ball_rock", "props": {}},
	"prop": {"script": "prop.gd", "group": "", "tile_icon": "decor_3", "props": {}},  # (the level's decor, made playable: World._spawn_props)
	"sun_disc": {"script": "sun_disc.gd", "group": "", "icon": "sun_disc", "props": {}},
	"dodgeball": {"script": "dodgeball.gd", "group": "", "icon": "dodgeball", "props": {}},
	"hot_bomb": {"script": "hot_bomb.gd", "group": "", "icon": "bomber", "props": {}},
	"lava_floor": {"script": "lava_floor.gd", "group": "", "icon": "ball_fire", "props": {}},
	"laser": {"script": "laser.gd", "group": "", "icon": "laser", "props": {}},
	"bubble_shot": {"script": "bubble_shot.gd", "group": "", "icon": "bubble", "props": {}},
	"arrow": {"script": "arrow.gd", "group": "", "icon": "arrow", "props": {}},
	"fire_shot": {"script": "fire_shot.gd", "group": "", "icon": "ball_fire", "props": {}},
	"loose_coin": {"script": "loose_coin.gd", "group": "", "icon": "coin", "props": {}},
	"hammer_shot": {"script": "hammer_shot.gd", "group": "", "icon": "hammer_shot", "props": {}},
	"bullet": {"script": "bullet.gd", "group": "", "icon": "bullet", "props": {}},
}

const GROUPS: Array[String] = ["Enemies", "Hazards", "Platforms", "Items", "Secrets", "Hubs", "NPCs", "Puzzles", "Bosses", "Decor", "Party"]

## Terrain tiles for the editor palette: [char, label]
const TILES := [
	["#", "Ground"], ["%", "Alt ground (ice in snow)"], ["=", "One-way ledge"], ["/", "Slope up-right"],
	["\\", "Slope up-left"], ["-", "Half block (crawl spaces: only crouching fits under it)"],
	["^", "Spikes"], ["~", "Deadly liquid (lava, acid, sea: the theme's)"], ["w", "Water (swim in it)"],
	["p", "Pipe (2 wide)"],
	["B", "Brick block"], ["?", "Power-up block"], ["H", "Hidden block (invisible until hit from below)"],
	["C", "Coin brick (looks like a brick, pays 8 coins)"], ["o", "Coin"],
	["I", "Ice block (slippery in every theme)"], ["N", "Bounce block (throws you high; hold jump for more)"],
	["<", "Conveyor left"], [">", "Conveyor right"], ["X", "Crumble block (gives way after you stand on it)"],
	["|", "Ladder (up / down to climb)"], [".", "Erase"],
]

static var _scripts: Dictionary = {}


static func clear_cache() -> void:
	_scripts.clear()


static func make(type: String) -> Entity:
	var info: Dictionary = TYPES.get(type, {})
	if info.is_empty():
		push_warning("Catalog: unknown entity type '%s'" % type)
		return null
	if not _scripts.has(type):
		_scripts[type] = load(DIR + info.script)
	var e: Entity = _scripts[type].new()
	e.type = type
	return e


## What the editors call each type (anything missing: its type, capitalized).
const NAMES := {
	"plant": "Biting Plant", "turtle": "Shell Turtle", "splitter": "Splitter Blob", "mimic": "Mimic Block",
	"ember": "Ember (lava pit)", "firebar": "Fire Bar", "saw": "Saw Blade", "spike_trap": "Spike Trap", "ladder": "Ladder (3D)",
	"mover": "Moving Platform", "falling": "Falling Platform", "geyser": "Geyser",
	"powerup": "Power-up", "item_box": "Item Box", "secret_hat": "Secret Hat", "chest": "Treasure Chest", "mount": "Mount (a ride)",
	"goal": "Green Flag", "goal_interact": "Red Flag (Grab)",
	"warp": "Warp Pipe", "portal3d": "3D Portal", "hill": "Hill Zone", "room": "Bonus Room",
	"guide": "Guide", "captive": "Caged Sprout", "medal": "Crown", "seed": "Seed", "scroll": "Verse Scroll", "red_coin": "Red Coin", "green_coin": "Green Coin",
	"blue_coin": "Blue Coin", "blue_switch": "Blue Switch", "golden_sprout": "Hidden Pet",
	"plate": "Pressure Plate", "target": "Archery Target", "pswitch": "Timer Switch", "quake_block": "Quake Block",
	"arena": "Boss Arena", "boss_blob": "Blob King", "boss_golem": "Frost Golem", "boss_phantom": "Phantom King",
	"boss_skeleton": "Skeleton King", "boss_dragon": "Sky Dragon", "boss_bull": "El Toro",
	"boss_captain": "Captain Cannonbeard", "boss_pharaoh": "The Pharaoh", "boss_ufo": "The Mothership", "boss_chicken": "King Clucksworth", "chick": "Cluckling",
	"island_prop": "Island Prop", "level_door": "Level Entrance", "house_door": "House", "minigame_door": "Minigame Door", "hub_pipe": "Hub Pipe", "hub_place": "Place Name",
}


static func display_name(type: String) -> String:
	return str(NAMES.get(type, type.replace("_", " ").capitalize()))


## A group's types, sorted by display name (how the editors' palettes list them).
static func sorted_types_in(group: String) -> Array[String]:
	var out := types_in(group)
	out.sort_custom(func(a: String, b: String) -> bool: return display_name(a).naturalnocasecmp_to(display_name(b)) < 0)
	return out


static func defaults(type: String) -> Dictionary:
	return (TYPES.get(type, {}).get("props", {}) as Dictionary).duplicate(true)


static func icon(type: String, theme: String) -> Texture2D:
	var info: Dictionary = TYPES.get(type, {})
	if info.has("drawn_icon"):
		return DrawnIcons.texture(str(info.drawn_icon))
	if info.has("island_prop"):  # (the Island Editor's own picture of it)
		return load("res://scripts/ui/world_editor.gd").prop_icon(str(info.island_prop), theme)
	if info.has("tile_icon"):
		return Art.tile_texture(theme, info.tile_icon)
	if info.has("chest_icon"):
		return Vfx.chest_texture(info.chest_icon)
	var sheet := str(info.get("icon", "coin"))
	if ICON_ANIM.has(type) and Art.has_sprite(sheet):  # (the pose that shows what it is, not a mound or a vent)
		var sf := Art.frames(sheet)
		if sf.has_animation(ICON_ANIM[type]) and sf.get_frame_count(ICON_ANIM[type]) > 0:
			return sf.get_frame_texture(ICON_ANIM[type], 0)
	return Art.icon(sheet)


## Icons drawn from another animation than the sheet's first (which is a mound underground, a quiet vent...).
const ICON_ANIM := {"ghoul": "walk", "mole": "up", "geyser": "blast"}


## The icon for the editors' palettes: icon(), cut down to the pixels the sprite really uses (most sheets
## leave room round the drawing, which left some no bigger than a few pixels at button size) and squared,
## a tall one (a flag on its pole) to its top, and a dark one ringed in light so it shows on the dark
## buttons. Cached by type, theme and art style.
static var _palette: Dictionary = {}
static var _sheets: Dictionary = {}   # atlas texture -> its Image (read once)


static func palette_icon(type: String, theme: String) -> Texture2D:
	var key := "%s|%s|%s" % [type, theme, Art.ink_on()]
	if _palette.has(key):
		return _palette[key]
	var tex := fit_icon(icon(type, theme))
	_palette[key] = tex
	return tex


## Any icon trimmed to what it draws and squared up (the world editor's props use it too).
static func fit_icon(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var img := _image_of(tex)
	if img == null or img.is_empty():
		return tex
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return tex
	if used.size.y > used.size.x * 2:  # a flag on its pole: its top
		used.size.y = used.size.x
	elif used.size.x > used.size.y * 3 / 2:  # a long thin thing (a platform, a fan, a saucer): its middle, so it's not a sliver
		var w := used.size.y * 3 / 2
		used.position.x += (used.size.x - w) / 2
		used.size.x = w
	img = img.get_region(used)
	var dark := _is_dark(img)
	var side := maxi(used.size.x, used.size.y) + 2
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	var at := Vector2i((side - used.size.x) / 2, (side - used.size.y) / 2)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, used.size), at)
	if dark:
		var src := out.duplicate() as Image
		var glow := Color(0.86, 0.84, 1.0, 0.75)
		for y in side:
			for x in side:
				if src.get_pixel(x, y).a > 0.05:
					continue
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + o
					if q.x >= 0 and q.y >= 0 and q.x < side and q.y < side and src.get_pixel(q.x, q.y).a > 0.05:
						out.set_pixel(x, y, glow)
						break
	return ImageTexture.create_from_image(out)


static func _image_of(tex: Texture2D) -> Image:
	if tex is AtlasTexture:
		var at := tex as AtlasTexture
		if at.atlas == null:
			return null
		var sheet: Image = _sheets.get(at.atlas)
		if sheet == null:
			sheet = at.atlas.get_image()
			if sheet == null:
				return null
			if sheet.is_compressed():
				sheet.decompress()
			sheet.convert(Image.FORMAT_RGBA8)
			_sheets[at.atlas] = sheet
		var r := Rect2i(at.region)
		r = r.intersection(Rect2i(Vector2i.ZERO, sheet.get_size()))
		return sheet.get_region(r) if r.size.x > 0 and r.size.y > 0 else null
	var img := tex.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Mostly dark (the Phantom King, the ghoul): it gets a light ring.
static func _is_dark(img: Image) -> bool:
	var sum := 0.0
	var n := 0
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				sum += c.get_luminance()
				n += 1
	return n > 0 and sum / n < 0.24


static func types_in(group: String) -> Array[String]:
	var out: Array[String] = []
	for t: String in TYPES:
		if TYPES[t].group == group:
			out.append(t)
	return out
