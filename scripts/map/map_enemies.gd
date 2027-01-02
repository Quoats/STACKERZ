class_name MapEnemies extends RefCounted

## The Catalog's enemies, alive on the 3D world map. A level's enemies are 2D physics
## bodies, so here each type gets one of a few simple brains (AI below) that walks the
## map's cells instead, with the same rules as a level:
##   stomp ............ squash it (if stompable), the player bounces
##   ground pound ..... flattens anything a stomp or spin would beat
##   spin ............. knocks it out (if spin_kills)
##   thrown friend .... knocks it out
##   roll ............. by size, as in a level (Enemy.ROLL_TIERS): small ones go down,
##                      medium ones bonk you both, big ones hurt
##   anything else .... hurts the player (WorldMap.hurt_player)
## Each type's own moves are its level script's, in map units: shooters wind up and lead you a little, the
## charger paws and charges and is dazed by a wall, the werewolf howls and pounces, hoppers and splitters hop
## at you, the dropper drifts over you dropping spikies, the plant comes and goes in its pipe. Bosses have
## their levels' attack patterns and rules (MapBosses), take `hp` hits and stay beaten. Plain simulation
## (no randomness, no clock), and everything that matters is in state_values(), so
## it's lockstep safe. Far from everyone an enemy sleeps. Enemies come back when the
## map loads again, as they do with a level.

enum AI { WALK, CHASE, CHARGE, HOP, FLY, DIVE, GHOST, SHOOT, CRUSH, SWIM, POPUP, BLINK, MIMIC, MOLE, BOSS }
enum State { NORMAL, WINDUP, RUSH, HIDDEN, STUNNED, PILE, FUSE, SHELL, SLIDE, DYING }

## type: [sprite sheet ("" themed, see SKINS), animation, brain, cells a second]
const KINDS := {
	"walker": ["", "walk", AI.WALK, 1.0], "spiky": ["spiky_hedgehog", "walk", AI.WALK, 0.8],
	"turtle": ["turtle", "walk", AI.WALK, 0.8], "skeleton": ["skeleton", "walk", AI.WALK, 1.1],
	"charger": ["charger", "walk", AI.CHARGE, 0.9], "bomber": ["bomber", "walk", AI.WALK, 1.0],
	"splitter": ["splitter", "walk", AI.HOP, 1.4], "tumbleweed": ["tumbleweed", "roll", AI.HOP, 2.4],
	"pirate": ["pirate", "walk", AI.WALK, 1.0], "mummy": ["mummy", "walk", AI.CHASE, 0.8],
	"ghoul": ["ghoul", "walk", AI.CHASE, 1.0], "vampire": ["vampire", "walk", AI.CHASE, 0.9],
	"werewolf": ["werewolf", "run", AI.CHASE, 2.4], "shellback": ["shellback", "walk", AI.WALK, 0.7],
	"tripod": ["tripod", "walk", AI.CHASE, 1.0], "puffer": ["puffer", "walk", AI.WALK, 0.8],
	"hopper": ["", "idle", AI.HOP, 1.8], "flyer": ["", "fly", AI.FLY, 1.4], "jelly": ["jelly", "float", AI.FLY, 0.6],
	"drake": ["drake", "fly", AI.FLY, 1.0], "dropper": ["dropper", "fly", AI.FLY, 1.2],
	"bullet": ["bullet", "fly", AI.FLY, 3.0], "diver": ["diver", "perch", AI.DIVE, 5.0],
	"spider": ["spider", "idle", AI.CRUSH, 4.0], "crusher": ["crusher", "idle", AI.CRUSH, 8.0],
	"ghost": ["ghost", "chase", AI.GHOST, 1.0], "thrower": ["", "idle", AI.SHOOT, 0.0],
	"bandit": ["bandit", "idle", AI.SHOOT, 0.0], "cobra": ["cobra", "idle", AI.SHOOT, 0.0],
	"plant": ["plant", "bite", AI.SHOOT, 0.0], "shark": ["shark", "swim", AI.SWIM, 1.6],
	"ember": ["ember", "burn", AI.POPUP, 0.0], "blinker": ["blinker", "walk", AI.BLINK, 0.9],
	"mimic": ["mimic", "awake", AI.MIMIC, 2.0], "mole": ["mole", "mound", AI.MOLE, 1.6],
	"boss_blob": ["blob_king", "idle", AI.BOSS, 1.6], "boss_bull": ["el_toro", "walk", AI.BOSS, 2.0],
	"boss_captain": ["captain", "walk", AI.BOSS, 1.2], "boss_dragon": ["sky_dragon", "fly", AI.BOSS, 1.6],
	"boss_golem": ["frost_golem", "idle", AI.BOSS, 1.0], "boss_phantom": ["phantom_king", "idle", AI.BOSS, 1.4],
	"boss_pharaoh": ["pharaoh", "float", AI.BOSS, 1.2], "boss_skeleton": ["skeleton_king", "walk", AI.BOSS, 1.2],
	"boss_ufo": ["mothership", "fly", AI.BOSS, 1.4], "boss_chicken": ["king_chicken", "strut", AI.BOSS, 1.4],
	"chick": ["king_chicken", "strut", AI.CHASE, 2.2],
}
## How far up or down (in height steps, relief included) a walker goes from one cell to the next: a step, or a hillside.
const WALK_RISE := 1.5
## Smaller than their sheet (the sheet drawn this small): the King's clucklings are his own sheet, tiny.
const SMALL := {"chick": 0.3}
const CHICK_TINT := Color(1.0, 0.8, 0.6)  # (chick.gd's TINT)
## Themed sheets, as the level scripts pick them.
const SKINS := {"walker": ["walker_slime", "walker_"], "hopper": ["hopper_frog", "hopper_"],
	"flyer": ["flyer_bird", "flyer_"], "thrower": ["thrower_goblin", "thrower_"]}
const NO_STOMP := ["spiky", "shellback", "ghost", "jelly", "plant", "ember", "crusher", "tripod", "shark"]
const NO_SPIN := ["spiky", "shellback", "tripod", "werewolf", "ember", "crusher", "shark"]
const REVIVES := ["skeleton", "mummy", "ghoul"]   # a stomp or spin only knocks these down for a while
const SHOOTS := {"thrower": "rock", "bandit": "fire", "cobra": "fire", "drake": "fire", "dropper": "rock",
	"plant": "fire", "boss_golem": "snow", "boss_dragon": "fire", "boss_captain": "rock", "boss_phantom": "fire",
	"boss_pharaoh": "fire", "boss_skeleton": "rock", "boss_ufo": "fire", "boss_blob": "rock", "boss_bull": ""}
const FLOATS := {"flyer": 1.6, "jelly": 1.0, "drake": 2.2, "dropper": 3.2, "bullet": 1.0, "diver": 3.0,
	"spider": 3.0, "crusher": 3.5, "boss_dragon": 3.0, "boss_phantom": 2.4, "boss_pharaoh": 2.4, "boss_ufo": 3.4}

const PIXEL := 0.025        # world units per sprite pixel: the 2D sizes next to the player (a 58 px figure, ~1.46 units)
const WAKE := 26.0          # nobody this close (flat): it sleeps
const SEE := 9.0            # how far chasers, chargers and hoppers notice a player
const SHOOT_RANGE := 11.0
const SHOOT_EVERY := 2.4
const SHOT_SPEED := 7.0
const SHOT_LIFE := 3.0
const SHOT_REACH := 0.55
const GRAVITY := Enemy.GRAVITY * MapPlayer.MAP_SCALE   # (36: the levels' enemies' gravity, scaled)
const SPIN_REACH := 1.7
const STOMP_BOUNCE := 8.5
const HOP_EVERY := 1.1
const HOP_UP := 9.2
const PX := MapPlayer.MAP_SCALE
const TILE := 64.0 * PX
const CHARGE_WINDUP := 0.55              # charger.gd's
const CHARGE_TIME := 2.2
const CHARGE_SPEED := 430.0 * PX
const CHARGE_SIGHT := 7.0 * TILE
const CHARGE_DAZE := 1.3
const LEAD := 0.25                       # shooters aim where you'll be this much later
## Shooters: [the tell's animation, its length, the wait between shots] (thrower.gd, bandit.gd, cobra.gd).
const TELLS := {"thrower": ["throw", 0.25, 2.4], "bandit": ["aim", 0.55, 1.8], "cobra": ["rise", 0.45, 2.0]}
const PLANT_HIDE := 2.0                  # plant.gd's cycle: down, rising, up, sinking
const PLANT_RISE := 0.6
const PLANT_UP := 1.6
const PLANT_SINK := 0.6
const PLANT_DEPTH := 60.0 * PX
const DROPPER_LEASH := 14.0 * TILE
const PILE_TIME := 3.0
const FUSE_TIME := 2.0
const BLAST := 3.2
const SHELL_SPEED := 9.0
const BLINK_EVERY := 3.2
const DIE_TIME := 0.6
const BOSS_HP := 5
const STEP_CLIMB := 7.0     # a step up is climbed this fast (units a second), not jumped to
const PLAYER_R := 0.3       # a player's body, for pushing (MapPlayer's capsule)


const FAR_FLAT := 45.0    # further than this from the camera (flat), a foe's picture is turned to it...
const FAR_EVERY := 4      # ...one frame in this many


class Foe:
	var type := ""
	var model_far := false   # (_present_models: too far for its model)
	var far_off := false     # (present: FAR_FLAT)
	var ai := AI.WALK
	var key := ""             # (a boss: stays beaten)
	var at := Vector3.ZERO    # feet
	var home := Vector3.ZERO
	var dir := Vector3.RIGHT
	var speed := 1.0
	var tall := 1.0
	var reach := 0.6          # its body's half length (along the way it looks)...
	var half_w := 0.5         # ...and half width: an oval footprint (from its model's shape: _footprint)
	var vy := 0.0
	var on_floor := true
	var state := State.NORMAL
	var state_t := 0.0
	var t := 0.0
	var shot_t := 0.0
	var hp := 1
	var range_cells := 3.0
	var stompable := true
	var spin_kills := true
	var alive := true
	var chips := 0            # spins taken (the "spin_kills" rule off: SPIN_HITS of them knock it out, as in a level)
	var chip_tick := -1000    # the tick the last one landed (one spin counts once)
	var shove := Vector3.ZERO # a spin's shove: where it slides, dazed, slowing to a stop
	var shove_t := 0.0        # ...for this long (a roll's: by how fast it was hit)
	var bubbled := false      # floating in a Bubble Blaster bubble (MapWeapons): harmless, a touch pops it
	# each type's own moves (as its level script's fields):
	var phase := 0            # a boss's own state (MapBosses), 0 asleep
	var timer := 0.0          # its state's timer
	var count := 0            # jumps, charges, volleys, casts, throws (what its patterns count)
	var count2 := 0           # the second count (snowballs thrown, cannon shots left)
	var cycle := 0.0          # a glide's phase (the Pharaoh, the Mothership), the plant's cycle
	var hurt_t := 0.0         # a boss blinking after a hit: nothing more hurts it
	var max_hp := 1
	var vel := Vector3.ZERO   # a leap's speed across (the Blob King, the werewolf, the Captain)
	var aim := Vector3.ZERO   # where a swoop or a descent is headed
	var from := Vector3.ZERO  # where a swoop began
	var axis := Vector3.RIGHT # a boss's arena runs along this (the way it was placed facing)
	var hat_on := true        # the Captain's hat
	var small := false        # a split-off half of a splitter
	var grace := 0.0          # a fresh half can't be hit until it has sprung clear
	var pound_tick := -1000   # pounds landing together (the Sky Dragon's back, the Skeleton King's pile)...
	var pounders := 0         # ...who's in on them (bits by slot)
	var told := false
	var owner_foe: Foe = null # who summoned it (its boss): beaten along with it
	var arena := Rect2()      # a boss's arena on the map (MapArenas, world x / z): it wakes when that closes...
	var arena_on := false     # ...and stays inside its walls while they're up
	var held := false         # frozen through its arena's intro
	var back: AnimatableBody3D  # the Sky Dragon's back, a platform to ride (MapBosses._place_back)
	var extra: Node3D         # presentation: the Mothership's tractor beam
	var model: BossModel      # presentation: its 3D model (the billboard stays underneath, unseen)
	var look := Vector3.ZERO  # presentation: which way it looks (_face): its model turns there
	var squashed := false     # beaten by a stomp: its model goes flat, not flipping over
	var seen_state := -1      # presentation: what the effects last saw (reeling, landing, alive)
	var seen_floor := true
	var seen_alive := true
	var dust_t := 0.0
	var node: AnimatedSprite3D


## Bosses and enemies as 3D models (BossModel, EnemyModels) on this machine: the world map sets it from
## Settings' "Player models" (RigModel.wanted()); off, they're their animated billboards. Presentation only.
static var models_on := false
## An enemy (not a boss) further than this from the camera shows its billboard instead (lots of them stay cheap).
const MODEL_FAR := 34.0

var map: MapData
var world: Node            # the WorldMap: players, hurt_player
var foes: Array[Foe] = []
var shots: Array[Dictionary] = []
var _parent: Node3D
var _solid := {}           # cells props stand on


func _init(p_map: MapData, p_world: Node, parent: Node3D) -> void:
	map = p_map
	world = p_world
	_parent = parent
	for prop: Dictionary in map.props:
		if not str(prop.get("type", "")) in ["coin", "flower", "decor", "sign"]:
			_solid[map.node_cell(prop)] = true


static func is_enemy(type: String) -> bool:
	return KINDS.has(type)


## Each world's own look for the themed enemies, as the level scripts pick it (walker.gd, hopper.gd, flyer.gd,
## thrower.gd): penguins in the snow, crabs at the cove, vultures over the desert...
const THEME_SKINS := {
	"walker": {"meadow": "slime", "cave": "beetle", "snow": "penguin", "castle": "goblin", "haunt": "pumpkin", "manor": "pumpkin",
		"west": "cactus", "pirate": "crab", "desert": "scarab", "alien": "martian"},
	"hopper": {"meadow": "frog", "cave": "frog"},
	"flyer": {"meadow": "bird", "snow": "bird", "west": "vulture", "desert": "vulture", "pirate": "gull", "alien": "saucer"},
	"thrower": {"snow": "snowman"},
}
const THEME_DEFAULT := {"walker": "slime", "hopper": "bunny", "flyer": "bat", "thrower": "goblin"}


static func sheet_of(type: String, theme: String) -> String:
	var sheet := str(KINDS[type][0])
	if sheet == "":
		var skin := str((THEME_SKINS.get(type, {}) as Dictionary).get(theme, THEME_DEFAULT.get(type, "")))
		var themed := "%s_%s" % [type, skin]
		return themed if skin != "" and Art.has_sprite(themed) else str(SKINS[type][0])
	return sheet


## The enemy as a billboard that turns to face the camera, feet on its origin, with
## the level's animated sprites. MapBuilder uses it, so the editor's 3D preview shows
## the same thing.
static func make_sprite(type: String, theme: String, skin := "") -> AnimatedSprite3D:
	var sheet := sheet_of(type, theme)
	if skin != "" and Art.has_sprite("%s_%s" % [type, skin]):
		sheet = "%s_%s" % [type, skin]
	var s := AnimatedSprite3D.new()
	s.name = "MapEntity_%s" % type
	s.sprite_frames = Art.frames(sheet)
	s.pixel_size = PIXEL * float(SMALL.get(type, 1.0))
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if Art.is_smooth(sheet) \
		else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.offset = Vector2(0, Art.sprite_size(sheet).y * 0.5)
	s.set_meta(&"sheet", sheet)  # (its 3D model goes by sheet: each world's skin has its own)
	if type == "chick":
		s.modulate = CHICK_TINT  # (a brown hen, as its model and the levels' clucklings: not the white King)
	_play(s, str(KINDS[type][1]))
	return s


static func _play(s: AnimatedSprite3D, anim: String) -> void:
	var names := s.sprite_frames.get_animation_names()
	if s.sprite_frames.has_animation(anim):
		s.play(anim)
	elif names.size() > 0:
		s.play(names[0])


## The sheet's animation by that name, if it has one (they differ by enemy).
func _anim(f: Foe, anim: String) -> void:
	if f.node.sprite_frames.has_animation(anim) and f.node.animation != anim:
		f.node.play(anim)


## Back to its usual animation.
func _rest(f: Foe) -> void:
	_anim(f, str(KINDS[f.type][1]))


## From MapBuilder's list: {node, type, top, entity, key}.
func add_from(built: Array) -> void:
	for b: Dictionary in built:
		spawn(str(b.type), b.top, b.node, b.entity, str(b.key))


func spawn(type: String, top: Vector3, node: AnimatedSprite3D, entity: Dictionary, key := "") -> Foe:
	var f := Foe.new()
	var row: Array = KINDS[type]
	f.type = type
	f.key = key
	f.ai = row[2]
	f.speed = float(row[3]) * minf(float(entity.get("speed", 60)) / 60.0, 3.0) if type == "walker" else float(row[3])
	f.at = top + Vector3.UP * float(FLOATS.get(type, 0.0))
	f.home = f.at
	f.dir = Vector3.RIGHT * (signf(float(entity.get("dir", -1))) if float(entity.get("dir", -1)) != 0.0 else -1.0)
	if bool(entity.get("vertical", false)):
		f.dir = Vector3.BACK
	f.range_cells = maxf(float(entity.get("range", 3)), 1.0)
	f.stompable = not type in NO_STOMP and not type.begins_with("boss_")
	f.spin_kills = not type in NO_SPIN and not type.begins_with("boss_")
	f.hp = maxi(int(entity.get("hp", BOSS_HP)), 1) if f.ai == AI.BOSS else 1
	f.max_hp = f.hp
	f.axis = Vector3.BACK if bool(entity.get("vertical", false)) else Vector3.RIGHT
	var n := foes.size()  # (a stagger, as the level scripts' `id % k`: the same on every machine)
	match type:
		"thrower": f.shot_t = 1.0 + float(n % 4) * 0.3
		"bandit": f.shot_t = 0.6 + float(n % 3) * 0.4
		"hopper": f.state_t = 0.6 + float(n % 5) * 0.2
		"splitter":
			f.state_t = 0.5 + float(n % 4) * 0.25
			f.speed = 40.0 * PX
		"tumbleweed": f.speed = float(entity.get("speed", 150)) * PX
		"plant": f.cycle = float(n % 3) * 0.7
		"drake": f.shot_t = 1.3 + float(n % 4) * 0.3
		"dropper": f.shot_t = 2.0
	f.node = node
	var sz := Art.sprite_size(sheet_of(type, map.theme)) * PIXEL * float(SMALL.get(type, 1.0))
	f.tall = maxf(sz.y * 0.9, 0.5)
	f.reach = maxf(sz.x * 0.45, 0.45)
	f.half_w = f.reach * 0.8
	_footprint(f)
	f.state = State.HIDDEN if f.ai in [AI.MOLE, AI.POPUP] else State.NORMAL
	if f.ai == AI.MIMIC:
		f.state = State.HIDDEN
	f.node.position = f.at
	foes.append(f)
	if models_on and model_key(f) != "":
		_attach_model(f)
	return f


## Which 3D model a foe has: a boss's by type, an enemy's by its sprite sheet; "" none.
static func model_key(f: Foe) -> String:
	if BossModel.has_model(f.type):
		return f.type
	var sheet := str(f.node.get_meta(&"sheet", "")) if is_instance_valid(f.node) else ""
	return sheet if sheet != "" and BossModel.has_model(sheet) else ""


## A boss's 3D model, standing where its billboard does (which goes unseen: layers 0, so no camera and no
## light draws it, but it keeps playing the animations the model copies).
func _attach_model(f: Foe) -> void:
	f.model_far = false
	f.model = BossModel.new(model_key(f))
	if f.ai != AI.BOSS:
		f.model.fade_with_distance()  # (a boss never turns into its billboard)
	f.model.one_mesh()
	var holder: Node = f.node.get_parent() if f.node.get_parent() != null else _parent
	holder.add_child(f.model)
	f.model.position = f.node.position
	f.model.face_now(f.dir)
	f.node.layers = 0


## Bosses as models, or back to their billboards (Settings, or RigModel.watch finding this machine slow).
func set_models(on: bool) -> void:
	models_on = on
	for f in foes:
		if on and f.model == null and f.alive and model_key(f) != "":
			_attach_model(f)
		elif not on and f.model != null:
			f.model.queue_free()
			f.model = null
			Styles.fade_sprite(f.node, 1.0)


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([foes.size(), shots.size()])
	for f in foes:
		v.append_array(PackedFloat64Array([f.at.x, f.at.y, f.at.z, f.vy, f.dir.x, f.dir.z, f.state, f.state_t,
			f.t, f.shot_t, f.hp, int(f.alive), f.chips, f.chip_tick, f.shove.x, f.shove.z, int(f.bubbled),
			f.phase, f.timer, f.count, f.count2, f.cycle, f.hurt_t, f.vel.x, f.vel.z, f.aim.x, f.aim.y, f.aim.z,
			f.from.x, f.from.y, f.from.z, int(f.hat_on), int(f.small), f.grace, f.pound_tick, f.pounders,
			int(f.owner_foe != null), f.speed, f.reach, f.half_w, f.look.x, f.look.z]))
	for s in shots:
		v.append_array(PackedFloat64Array([s.at.x, s.at.y, s.at.z, s.vel.x, s.vel.y, s.vel.z, s.t, float(s.get("grav", 0.0))]))
	for f in foes:
		v.append_array(PackedFloat64Array([int(f.arena_on), int(f.held)]))
	for w in waves:
		v.append_array(PackedFloat64Array([w.at.x, w.at.z, w.r, w.hit]))
	return v


## The nearest live one (bots), or null.
func nearest(from: Vector3, reach: float) -> Foe:
	var best: Foe = null
	var best_d := reach
	for f in foes:
		if absf(f.at.x - from.x) >= best_d:
			continue  # (further than the nearest so far on one side alone)
		var d := _flat(f.at - from)
		if f.alive and f.state != State.DYING and f.state != State.HIDDEN and d < best_d:
			best_d = d
			best = f
	return best


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _ground(at: Vector3) -> float:
	return map.surface_y(at)  # (on a slope: where its feet are)


## Can it go from cell to cell? (A swimmer the other way round: water only.)
func _open(f: Foe, from: Vector2i, to: Vector2i) -> bool:
	if not map.in_bounds(to.x, to.y):
		return false
	if f.ai == AI.SWIM:
		return not map.has_ground(to.x, to.y)
	if not map.has_land(to.x, to.y) or _solid.has(to):
		return false  # (nor into a pool: land enemies don't swim)
	return absf(map.level_at(to.x, to.y) - map.level_at(from.x, from.y)) <= WALK_RISE


## A step along `dir`; false if the way's shut.
func _walk(f: Foe, dir: Vector3, speed: float, dt: float) -> bool:
	var next := f.at + dir * speed * dt
	var from := map.cell_of(f.at)
	# its nose and both front corners: none of them into a cell it can't go (a wall, a prop, a drop, the sea)
	var front := clampf(f.reach, 0.35, 1.7)
	var side := clampf(f.half_w, 0.25, 1.3) * 0.8
	var across := Vector3(-dir.z, 0.0, dir.x)
	for probe: Vector3 in [next + dir * front, next + dir * front * 0.7 + across * side, next + dir * front * 0.7 - across * side]:
		var c := map.cell_of(probe)
		if c != from and not _open(f, from, c):
			return false
	f.at.x = next.x
	f.at.z = next.z
	return true


func _fall(f: Foe, dt: float) -> void:
	var floor_y := _ground(f.at)
	if f.on_floor and f.vy <= 0.0 and f.at.y < floor_y - 0.001 and floor_y - f.at.y <= MapData.STEP * 1.5:
		f.at.y = minf(f.at.y + STEP_CLIMB * dt, floor_y)  # up onto a step: climbed, not teleported
		return
	f.vy -= GRAVITY * dt
	f.at.y += f.vy * dt
	f.on_floor = f.at.y <= floor_y + 0.01
	if f.on_floor:
		f.at.y = floor_y
		f.vy = 0.0


## Its footprint from its model's shape (BossModel.footprint, worked from the data alone: the same on every
## machine, with models on or off), snapped to 1/64.
func _footprint(f: Foe) -> void:
	var key := model_key(f)
	if key == "":
		return
	var fp := BossModel.footprint(key)
	if fp.x <= 0.0 or fp.y <= 0.0:
		return
	f.reach = maxf(snappedf(fp.x * PIXEL, 1.0 / 64.0), 0.3)
	f.half_w = maxf(snappedf(fp.y * PIXEL, 1.0 / 64.0), 0.25)


## Whether `pos` (flat) is within its oval footprint, grown by `pad` (a player's body, a spin's reach).
func _inside(f: Foe, pos: Vector3, pad: float) -> bool:
	return _oval(f, pos, pad) < 1.0


## Where `pos` is in its footprint grown by `pad`: under 1 inside, 1 on the edge.
func _oval(f: Foe, pos: Vector3, pad: float) -> float:
	var d := Vector2(pos.x - f.at.x, pos.z - f.at.z)
	var ahead := Vector2(f.look.x, f.look.z) if f.look != Vector3.ZERO else Vector2(f.dir.x, f.dir.z)
	ahead = ahead.normalized() if ahead.length_squared() > 1e-6 else Vector2.RIGHT
	var along := d.dot(ahead)
	var side := d.x * -ahead.y + d.y * ahead.x
	var a := f.reach + pad
	var b := f.half_w + pad
	return (along * along) / (a * a) + (side * side) / (b * b)


## Players and enemies are solid to each other: someone pressed into an enemy (not landing on it) is eased
## back out - the enemy shoved off them where it can move, the player otherwise (a boss, a wall behind it).
func _push_player(f: Foe, p: MapPlayer) -> void:
	if p.carrier != null or p.thrown or f.state == State.HIDDEN or f.state == State.DYING or f.bubbled:
		return
	if f.type == "boss_dragon" and p.global_position.y - MapPlayer.FEET >= MapBosses.back_top(f) - 0.3:
		return  # (riding its back)
	var at := p.global_position
	var feet := at.y - MapPlayer.FEET
	if feet > f.at.y + f.tall - 0.15 or at.y + 0.6 < f.at.y:
		return  # (above it: landing on it is a stomp; under it: a flyer overhead)
	var q := _oval(f, at, PLAYER_R)
	if q >= 1.0:
		return
	var d := Vector3(at.x - f.at.x, 0.0, at.z - f.at.z)
	var dist := d.length()
	var out := d / dist if dist > 0.001 else Vector3(-f.dir.z, 0.0, f.dir.x)
	var overlap := dist * (1.0 / sqrt(maxf(q, 0.0001)) - 1.0) if dist > 0.001 else f.half_w + PLAYER_R
	overlap = minf(overlap, 0.25)
	if f.ai != AI.BOSS and f.state != State.RUSH and _walk(f, -out, overlap / 0.0166667, 0.0166667):
		return
	p.global_position += out * minf(overlap, 0.15)


## Enemies on the ground don't walk through each other: overlapping bodies are eased apart, both where they can.
const GROUNDED := [AI.WALK, AI.CHASE, AI.CHARGE, AI.HOP, AI.SHOOT, AI.BLINK, AI.MIMIC, AI.MOLE, AI.BOSS]


func _separate() -> void:
	var live: Array[Foe] = []
	for f in foes:
		if f.alive and f.state != State.DYING and f.state != State.HIDDEN and not f.bubbled and f.ai in GROUNDED \
				and not (f.ai == AI.BOSS and f.type in MapBosses.FLYING) and _nearest_player(f, WAKE) != null:
			live.append(f)
	for i in live.size():
		for j in range(i + 1, live.size()):
			var a := live[i]
			var b := live[j]
			if absf(a.at.y - b.at.y) > 1.0:
				continue
			var d := Vector3(b.at.x - a.at.x, 0.0, b.at.z - a.at.z)
			var need := (minf(a.reach, a.half_w) + minf(b.reach, b.half_w)) * 0.9
			var dist := d.length()
			if dist >= need:
				continue
			var out := d / dist if dist > 0.001 else Vector3.RIGHT
			var push := minf(need - dist, 0.2)
			var a_moves := a.ai != AI.BOSS and a.state != State.RUSH
			var b_moves := b.ai != AI.BOSS and b.state != State.RUSH
			var share := 0.5 if a_moves and b_moves else 1.0
			if a_moves:
				_walk(a, -out, push * share / 0.0166667, 0.0166667)
			if b_moves:
				_walk(b, out, push * share / 0.0166667, 0.0166667)


var _wake_grid := {}  # Vector2i WAKE-sized square -> the players in it who aren't out, this tick


## Someone (not out of lives; in a bubble counts) within `reach` (no more than WAKE) of `at`, flat.
func _anyone_within(at: Vector3, reach: float) -> bool:
	var cx := floori(at.x / WAKE)
	var cz := floori(at.z / WAKE)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var list: Variant = _wake_grid.get(Vector2i(cx + dx, cz + dz))
			if list == null:
				continue
			for p: MapPlayer in list:
				if _flat(p.global_position - at) < reach:
					return true
	return false


## Everyone there is, a Twin Berry's copies too (WorldMap.bodies).
func _who() -> Array:
	return world.bodies() if world.has_method(&"bodies") else world.players


func _nearest_player(f: Foe, reach: float) -> MapPlayer:
	var best: MapPlayer = null
	var best_d := reach
	var bubbled: MapPlayer = null  # (the nearest in a bubble: only if nobody else is there - a boss keeps up its pattern)
	var bubbled_d := reach
	for p: MapPlayer in _who():
		if p.out:
			continue  # (out of lives: nobody to chase)
		var off := p.global_position - f.at
		if absf(off.x) >= reach or absf(off.z) >= reach:
			continue
		var d := Vector2(off.x, off.z).length()
		if p.bubble:
			if d < bubbled_d:
				bubbled_d = d
				bubbled = p
		elif d < best_d:
			best_d = d
			best = p
	return best if best != null else bubbled


func _toward(from: Vector3, to: Vector3) -> Vector3:
	return _dir_to(from, to)


static func _dir_to(from: Vector3, to: Vector3) -> Vector3:
	var d := Vector3(to.x - from.x, 0.0, to.z - from.z)
	return d.normalized() if d.length_squared() > 0.001 else Vector3.RIGHT


## Where a player will be LEAD from now, on the flat (a shooter's aim).
static func _lead(p: MapPlayer) -> Vector3:
	return p.global_position + Vector3(p.velocity.x, 0.0, p.velocity.z) * LEAD


## A boss's minion (or a dropper's kid): a new foe beside `owner`, beaten along with it.
func summon(type: String, at: Vector3, owner: Foe, skin := "") -> Foe:
	var node := make_sprite(type, map.theme, skin)
	_parent.add_child(node)
	var o := spawn(type, at, node, {"dir": -1})
	o.at = at
	o.home = at
	o.owner_foe = owner
	node.position = at
	Vfx.spawn("poof", at + Vector3.UP * 0.4)
	return o


## How many of `owner`'s minions of that type are about.
func minions(owner: Foe, type: String) -> int:
	var n := 0
	for o in foes:
		if o.owner_foe == owner and o.type == type and o.alive and o.state != State.DYING:
			n += 1
	return n


## Something solid ahead (a higher cell, a prop) rather than a drop or water: a charge slams into it.
func _wall_ahead(f: Foe, dir: Vector3) -> bool:
	var from := map.cell_of(f.at)
	var to := map.cell_of(f.at + dir * 0.6)
	if to == from:
		to = map.cell_of(f.at + dir * 1.2)
	if not map.in_bounds(to.x, to.y) or not map.has_land(to.x, to.y):
		return false
	return _solid.has(to) or map.level_at(to.x, to.y) > map.level_at(from.x, from.y) + 0.5


## Who lobs instead of shooting straight, with the levels' numbers (thrower.gd, plant.gd, cobra.gd):
## [up px/s, across = the distance times this, at most this px/s, gravity px/s^2].
const LOBS := {"thrower": [560.0, 0.9, 380.0, 1200.0], "plant": [380.0, 0.8, 320.0, 1200.0],
	"cobra": [420.0, 0.8, 320.0, 1100.0]}


func _shoot(f: Foe, at: Vector3) -> void:
	var kind := str(SHOOTS.get(f.type, "rock"))
	if kind == "":
		return
	if LOBS.has(f.type):
		var row: Array = LOBS[f.type]
		var px := MapPlayer.MAP_SCALE
		var from := f.at + Vector3.UP * f.tall * 0.6
		var across := clampf(_flat(at - from) / px * float(row[1]), 0.0, float(row[2])) * px
		fire(from, at, kind, _toward(from, at) * across + Vector3.UP * float(row[0]) * px, float(row[3]) * px)
	else:
		fire(f.at + Vector3.UP * f.tall * 0.6, at, kind)
	_anim(f, "throw")
	_anim(f, "spit")


## A shot from `from` at `at` (a cannon's, too): straight at it, or `vel` falling by `grav` (a lob).
func fire(from: Vector3, at: Vector3, kind: String, vel := Vector3.ZERO, grav := 0.0) -> void:
	var s := Sprite3D.new()
	s.texture = Art.icon("ball_" + kind) if Art.has_sprite("ball_" + kind) else Art.icon("ball_rock")
	s.pixel_size = PIXEL * 1.4
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.position = from
	_parent.add_child(s)
	var aim := at + Vector3.UP * 0.5 - from
	shots.append({"at": from, "vel": vel if vel != Vector3.ZERO else aim.normalized() * SHOT_SPEED, "t": SHOT_LIFE,
		"grav": grav, "node": s, "kind": kind})
	Sfx.play(&"throw", from, 1.25, true, -5.0)  # (as a level's thrower: a light whoosh, under the players' own sounds)


## One tick of everything.
func tick(dt: float) -> void:
	_cam_right = _camera_right()
	_wake_grid.clear()  # (where everyone who could wake a foe is, by WAKE-sized square: asked once a foe)
	for p: MapPlayer in _who():
		if not p.out:
			var key := Vector2i(floori(p.global_position.x / WAKE), floori(p.global_position.z / WAKE))
			if not _wake_grid.has(key):
				_wake_grid[key] = []
			(_wake_grid[key] as Array).append(p)
	for p: MapPlayer in _who():
		if p.pound_land_t == Tuning.POUND_JUMP_WINDOW:  # (landed a ground pound this tick)
			_pound_shock(p)
			if p.mount != "":
				MapMounts.pound_fx(world, p)  # each mount slams down its own way
			for f in foes:
				if f.ai == AI.BOSS and f.alive:
					MapBosses.pound_landed(self, f, p)
	for i in range(foes.size() - 1, -1, -1):
		var f := foes[i]
		if f.alive and not f.arena_on and not _anyone_within(f.at, WAKE):
			continue  # asleep (as _nearest_player(f, WAKE) == null)
		if f.held:  # (its arena's intro: frozen and harmless)
			f.node.position = f.at
			continue
		f.t += dt
		f.shot_t = maxf(f.shot_t - dt, 0.0)
		f.state_t = maxf(f.state_t - dt, 0.0)
		if f.state == State.DYING:
			f.at.y += f.vy * dt
			f.vy -= GRAVITY * dt
			f.node.modulate.a = f.state_t / DIE_TIME
			f.node.position = f.at
			if f.state_t <= 0.0:
				Vfx.spawn("poof", f.node.position + Vector3.UP * f.tall * 0.4, -1, {"scale": clampf(f.reach * 1.6, 0.8, 3.0)})
				f.node.queue_free()
				if f.extra != null:
					f.extra.queue_free()
				if f.model != null and is_instance_valid(f.model) and not f.model._dying:
					f.model.queue_free()  # (a dying model finishes its death first, then frees itself)
				foes.remove_at(i)
			continue
		f.grace = maxf(f.grace - dt, 0.0)
		var before := f.at
		_think(f, dt)
		f.node.position = f.at
		if f.type == "plant":  # (down in its pipe, the picture sinks into the ground)
			f.node.position.y -= PLANT_DEPTH * (1.0 - _plant_out(f))
		_face(f, before)
		var touch_r := maxf(f.reach, f.half_w) + SPIN_BOX * Tuning.CUTLASS_REACH + 1.0  # (past this nothing in _contact
		touch_r *= touch_r                                                                 # or _push_player can happen)
		for p: MapPlayer in _who():
			if p.bubble or p.out:
				continue
			var gp := p.global_position
			if (gp.x - f.at.x) * (gp.x - f.at.x) + (gp.z - f.at.z) * (gp.z - f.at.z) >= touch_r:
				continue
			_contact(f, p)
			if not f.alive or f.state == State.DYING:
				break
			_push_player(f, p)
		if f.alive and f.state != State.DYING:
			f.node.position = f.at
	_separate()
	_tick_shots(dt)
	_tick_waves(dt)


## Shockwaves (a boss's heavy landing or slam, MapBosses._wave): a ring along the ground from `at` out to
## `reach`, hurting whoever's standing on the ground as it passes them (each once). Jump it.
var waves: Array[Dictionary] = []
const WAVE_BAND := 0.45     # how thick the ring is, as it passes


func shockwave(at: Vector3, reach: float, speed: float) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 48
	torus.ring_segments = 6
	ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.86, 0.55, 0.85)
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = at + Vector3.UP * 0.08
	ring.scale = Vector3(0.1, 0.6, 0.1)
	_parent.add_child(ring)
	waves.append({"at": at, "r": 0.2, "reach": reach, "speed": speed, "hit": 0, "node": ring})
	Vfx.spawn("poof", at + Vector3.UP * 0.2, -1, {"scale": 1.6})


func _tick_waves(dt: float) -> void:
	for i in range(waves.size() - 1, -1, -1):
		var w: Dictionary = waves[i]
		w.r = float(w.r) + float(w.speed) * dt
		var at: Vector3 = w.at
		for p: MapPlayer in _who():
			var bit := 1 << (p.slot if p.twin_of == null else 24 + p.twin_id % 38)
			if int(w.hit) & bit or p.invuln > 0.0 or p.carrier != null:
				continue
			var feet := p.global_position.y - MapPlayer.FEET
			if absf(_flat(p.global_position - at) - float(w.r)) < WAVE_BAND and feet < at.y + 0.35 and p.grounded():
				w.hit = int(w.hit) | bit
				world.hurt_player(p, at)
		var node: MeshInstance3D = w.node
		if is_instance_valid(node):
			var r := float(w.r)
			node.scale = Vector3(r, 0.6, r)
			(node.material_override as StandardMaterial3D).albedo_color.a = 0.85 * clampf(1.0 - r / float(w.reach), 0.0, 1.0)
		if float(w.r) >= float(w.reach):
			if is_instance_valid(node):
				node.queue_free()
			waves.remove_at(i)


## Every frame (presentation only, each machine by its own camera): each enemy's picture turned to face the
## camera and leaned back toward it from its feet, as far as LEAN of the way the camera looks down at it,
## with the rest made up by a little stretch. A picture that only turned round its upright (a Y billboard)
## went flat under the map's steep camera, and flatter still with you jumping over it.
const LEAN := 0.75
const MAX_STRETCH := 1.6


## An enemy's billboard in ink or (performance mode, far out) pixel: its frames swapped, its place kept.
static func _tier(n: AnimatedSprite3D, ink: bool) -> void:
	if (n.has_meta(&"ink_now") and bool(n.get_meta(&"ink_now")) == ink) or not n.has_meta(&"sheet"):
		return
	n.set_meta(&"ink_now", ink)
	var sheet := str(n.get_meta(&"sheet"))
	var anim := n.animation
	var frame := n.frame
	var progress := n.frame_progress
	var playing := n.is_playing()
	n.sprite_frames = Art.frames(sheet, "ink" if ink else "pixel")
	n.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR if Art.is_smooth(sheet, "ink" if ink else "pixel") 		else BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if n.sprite_frames.has_animation(anim):
		n.animation = anim
		n.set_frame_and_progress(mini(frame, n.sprite_frames.get_frame_count(anim) - 1), progress)
		if playing:
			n.play(anim)


func present(delta := 1.0 / 60.0) -> void:
	_present_models(delta)
	var vp: Viewport = world.get_viewport() if world != null and world.is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var turn := Engine.get_process_frames()
	for f in foes:
		var n := f.node
		turn += 1
		if not is_instance_valid(n) or not n.visible:
			continue
		if turn % FAR_EVERY != 0 and f.far_off:
			continue  # (a speck in the distance: turned to the camera a few frames in turn)
		var to := MapSplit.near_camera(cam, n.global_position).global_position - n.global_position
		_tier(n, Styles.ink("enemies") and not Styles.pixel_far(to.length()))
		var flat := Vector2(to.x, to.z).length()
		f.far_off = flat > FAR_FLAT
		var down := clampf(atan2(to.y, maxf(flat, 0.001)), 0.0, deg_to_rad(85.0))  # how far the camera looks down at it
		var lean := down * LEAN
		var stretch := minf(1.0 / maxf(cos(down - lean), 0.01), MAX_STRETCH)
		n.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		n.basis = Basis(Vector3.UP, atan2(to.x, to.z)) * Basis(Vector3.RIGHT, -lean) * Basis.from_scale(Vector3(1.0, stretch, 1.0))


## Every frame: each boss model where its billboard is, facing the way the boss does (turning smoothly),
## playing the billboard's animation, blinking with it, pale while it's hurt, red with a power-up's chip, and
## shrinking away as a beaten boss's billboard fades.
func _present_models(delta: float) -> void:
	var vp: Viewport = world.get_viewport() if world != null and world.is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var views: Array = world.call(&"view_cameras") if cam != null and world.has_method(&"view_cameras") else []
	var turn := Engine.get_process_frames()
	for f in foes:
		turn += 1
		if f.model_far and f.alive and turn % FAR_EVERY != 0:
			continue  # (too far off for its model, its flat picture's up: they take turns to see if you've come nearer)
		if f.model == null or not is_instance_valid(f.node):
			continue
		var n := f.node
		var m := f.model
		var a := 1.0 if f.alive else clampf(f.state_t / DIE_TIME, 0.0, 1.0)  # (its own fade, beaten: never the swap's)
		m.position = n.position
		var k := Styles.model_blend(Styles.swap_distance(cam, n.global_position)) if cam != null and f.ai != AI.BOSS else 0.0
		var far := k >= 1.0
		Styles.fade_sprite(n, k, a)  # (fading in before the model dissolves away: never a gap with neither)
		m.set_swap(k)
		f.model_far = far
		if far:
			m.visible = false
			continue
		if f.alive:
			m.visible = n.visible
			m.scale = Vector3.ONE * m.base_scale
		else:
			m.visible = a > 0.05
			m.scale = Vector3.ONE * m.base_scale * maxf(a, 0.05)
		if n.animation == &"hurt" or f.hurt_t > 0.0:
			m.set_tone(BossModel.Tone.PALE)
		elif n.modulate.g < 0.8 and n.modulate.b < 0.8:
			m.set_tone(BossModel.Tone.RED)
		else:
			m.set_tone(BossModel.Tone.NORMAL)
		m.face(f.look if f.look != Vector3.ZERO else f.dir, delta)
		_foe_fx(f, m, delta)
		# in step with the sprite: where it is in its loop, and how long that loop is
		var sf := n.sprite_frames
		var an := n.animation
		var u := -1.0
		var period := 0.0
		if sf != null and sf.has_animation(an) and sf.get_animation_loop(an):
			var count := sf.get_frame_count(an)
			period = float(count) / maxf(sf.get_animation_speed(an) * absf(n.speed_scale), 0.01)
			u = (float(n.frame) + n.frame_progress) / float(maxi(count, 1))
		m.unseen = f.alive and f.ai != AI.BOSS and MapSplit.unseen(views, n.global_position, 2.0 + f.tall + f.reach)
		m.play(str(an), delta, u, period)


## The 2D enemies' effects, in 3D (presentation only, from what the simulation did): a hit star and a squash-
## stretch when it's sent reeling, stars round its head while it reels, landing dust from a hop or a leap, dust
## kicked up by a charge or a run, and its death: flattened by a stomp, flipped over by anything else.
func _foe_fx(f: Foe, m: BossModel, delta: float) -> void:
	var mid := f.at + Vector3.UP * f.tall * 0.5
	var size := clampf(f.reach * 1.4, 0.6, 3.0)
	if f.state == State.STUNNED and f.seen_state != State.STUNNED and f.alive:
		Vfx.spawn("hit_star", mid, -1, {"scale": size * 0.8})
		m.punch(0.22)
	m.dazed = f.state == State.STUNNED and f.alive and not f.bubbled
	m.stars_at = f.tall / m.base_scale * 1.05
	var grounded := f.ai in GROUNDED and f.ai != AI.BOSS
	if grounded and f.on_floor and not f.seen_floor and f.alive:
		Vfx.spawn("dust_land", f.at, -1, {"scale": size * 0.7})
		m.punch(0.16)
	f.dust_t -= delta
	var running := f.state == State.RUSH or f.state == State.SLIDE or (f.speed > 2.2 and f.ai in [AI.WALK, AI.CHASE, AI.HOP])
	if grounded and f.on_floor and running and f.alive and f.dust_t <= 0.0:
		f.dust_t = 0.14
		Vfx.spawn("dust_run", f.at - f.dir * f.reach * 0.6, -1, {"scale": size * 0.6})
	if f.seen_alive and not f.alive:
		Vfx.spawn("hit_star", mid, -1, {"scale": size})
		var near := _nearest_player(f, 6.0)
		m.die(f.squashed, (f.at - near.global_position) if near != null else -f.dir)
	f.seen_state = f.state
	f.seen_floor = f.on_floor
	f.seen_alive = f.alive


## Brains that go for a player: they face whoever they're after while they wind up and attack.
const TARGETING := [AI.CHASE, AI.CHARGE, AI.HOP, AI.SHOOT, AI.DIVE, AI.CRUSH, AI.MOLE, AI.BLINK, AI.BOSS, AI.MIMIC,
	AI.GHOST]
var _cam_right := Vector3.RIGHT


## This machine's camera's right, flat on the ground (the billboards face it).
func _camera_right() -> Vector3:
	var vp: Viewport = world.get_viewport() if world != null and world.is_inside_tree() else null
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	if cam == null:
		return Vector3.RIGHT
	var r := cam.global_transform.basis.x
	r.y = 0.0
	return r.normalized() if r.length_squared() > 0.0001 else Vector3.RIGHT


## How far off they notice you (Remix mode's Hunted: much further).
static func _sight() -> float:
	return SEE * (Remix.HUNT_SIGHT if Session.twist == "hunted" else 1.0)


## Which way the billboard looks, as this machine's camera sees it (presentation only: each machine by its
## own camera). A charge looks where it's going; anything going for a player looks at them; anything
## else, the way it's moving. The sheets face left, so heading right on screen flips them.
func _face(f: Foe, before: Vector3) -> void:
	var look := Vector3.ZERO
	if f.state == State.WINDUP or f.state == State.RUSH or f.state == State.SLIDE or f.ai == AI.BOSS:
		look = f.dir  # (a boss: its pattern turns it, at whoever it's after or where it's charging)
	elif f.state == State.NORMAL and (f.ai in TARGETING or f.type in SHOOTS):
		var p := _nearest_player(f, SHOOT_RANGE if f.ai == AI.SHOOT or f.type in SHOOTS else SEE)
		if p != null:
			look = p.global_position - f.at
	if look == Vector3.ZERO:
		look = f.at - before
	look.y = 0.0
	if look.length_squared() > 1e-8:
		f.look = look.normalized()  # (its model turns this way)
	var side := look.dot(_cam_right)
	if absf(side) > 0.0005:
		f.node.flip_h = side > 0.0


func _tick_shots(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		s.t -= dt
		s.vel.y -= float(s.get("grav", 0.0)) * dt
		s.at += s.vel * dt
		(s.node as Sprite3D).position = s.at
		var gone: bool = s.t <= 0.0 or s.at.y < _ground(s.at)
		for p: MapPlayer in _who():
			if p.global_position.distance_to(s.at) < SHOT_REACH + 0.3:
				if p.spin_t > 0.0 or (MapFaith.shield_on and str(s.get("kind", "")) == "fire"):
					gone = true  # a spin bats it away (and the Shield of Faith stops fire)
				else:
					world.hurt_player(p, s.at)
					gone = true
		if gone:
			(s.node as Sprite3D).queue_free()
			shots.remove_at(i)


func _think(f: Foe, dt: float) -> void:
	match f.state:
		State.STUNNED, State.PILE:
			if f.bubbled:
				return  # (the bubble carries it: MapWeapons)
			_fall(f, dt)
			if f.shove != Vector3.ZERO:  # a spin (or a roll) sent it flying: slowing to a stop, then dazed
				var k := f.shove_t / Tuning.SPIN_SHOVE_TIME
				f.shove_t = maxf(f.shove_t - dt, 0.0)
				if k <= 0.0 or not _walk(f, f.shove.normalized(), f.shove.length() * minf(k, 1.0), dt):
					f.shove = Vector3.ZERO
			if f.state_t <= 0.0:
				f.state = State.NORMAL
				f.node.modulate = Color.WHITE
				_rest(f)
			return
		State.FUSE:
			_fall(f, dt)
			f.node.modulate = Color.RED if int(f.t * 10.0) % 2 == 0 else Color.WHITE
			if f.state_t <= 0.0:
				_blow(f)
			return
		State.SHELL:
			_fall(f, dt)
			return
		State.SLIDE:
			_fall(f, dt)
			if not _walk(f, f.dir, SHELL_SPEED, dt):
				f.dir = -f.dir
			for o in foes:
				if o != f and o.alive and o.state != State.DYING and f.at.distance_to(o.at) < f.reach + o.reach:
					_down(o, Vector3.UP * 6.0)
			return
	match f.ai:
		AI.WALK:
			_fall(f, dt)
			var prey := _nearest_player(f, _sight()) if Session.twist == "hunted" else null
			if prey != null:
				f.dir = _toward(f.at, prey.global_position)
			if not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir
		AI.CHASE, AI.MIMIC:
			_fall(f, dt)
			if f.type == "werewolf":
				_werewolf(f, dt)
				return
			if f.ai == AI.MIMIC and f.state == State.HIDDEN:
				if _nearest_player(f, 2.5) != null:
					f.state = State.NORMAL
				return
			var p := _nearest_player(f, _sight())
			if p != null:
				f.dir = _toward(f.at, p.global_position)
				_walk(f, f.dir, f.speed, dt)
		AI.CHARGE:
			_fall(f, dt)
			_charge(f, dt)
		AI.HOP:
			_fall(f, dt)
			_hop(f, dt)
		AI.BOSS:
			MapBosses.think(self, f, dt)
		AI.FLY:
			if f.type == "dropper":
				_dropper(f, dt)
			else:
				_fly(f, dt)
		AI.DIVE, AI.CRUSH:
			_drop(f, dt)
		AI.GHOST:
			var p := _nearest_player(f, _sight() * 1.5)
			_anim(f, "shy")
			if p != null and p.face_dir.dot(f.at - p.global_position) < 0.0:  # your back is turned
				_rest(f)
				f.dir = _toward(f.at, p.global_position)
				f.at += f.dir * f.speed * dt
				f.at.y = move_toward(f.at.y, p.global_position.y, dt)
		AI.SHOOT:
			_fall(f, dt)
			if f.type == "plant":
				_plant(f, dt)
			else:
				_shooter(f, dt)
		AI.SWIM:
			f.at.y = -0.2
			if not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir
		AI.POPUP:
			_fall(f, dt)
			if f.on_floor and f.state_t <= 0.0:
				f.vy = HOP_UP * 1.3
				f.state_t = HOP_EVERY * 2.0
			f.state = State.NORMAL if not f.on_floor else State.HIDDEN
			f.node.visible = f.state == State.NORMAL
		AI.BLINK:
			_fall(f, dt)
			var p := _nearest_player(f, _sight())
			if p != null and f.state_t <= 0.0:
				f.state_t = BLINK_EVERY
				var spot := p.global_position - p.face_dir.normalized() * 2.0
				var c := map.cell_of(spot)
				if map.in_bounds(c.x, c.y) and map.has_land(c.x, c.y) and not _solid.has(c):
					f.at = Vector3(spot.x, _ground(spot), spot.z)
					Sfx.play(&"beam_in", f.at)
			elif not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir
		AI.MOLE:
			_fall(f, dt)
			var p := _nearest_player(f, _sight())
			if f.state == State.HIDDEN:
				if p != null:
					f.dir = _toward(f.at, p.global_position)
					_walk(f, f.dir, f.speed, dt)
					if _flat(p.global_position - f.at) < 1.0:
						f.state = State.NORMAL
						f.state_t = 1.5
						f.vy = HOP_UP * 0.6
						_anim(f, "pop")
						Sfx.play(&"pop", f.at)
			elif f.state_t <= 0.0:
				f.state = State.HIDDEN
				_rest(f)


## The charger (charger.gd): paces about until it sees a player ahead of it about on its level, paws the
## ground (the wind-up, facing them) and charges in a straight line. A wall knocks it dazed and turns it round;
## a drop makes it skid to a stop and turn.
func _charge(f: Foe, dt: float) -> void:
	match f.state:
		State.WINDUP:
			_anim(f, "windup")
			if f.state_t <= 0.0:
				f.state = State.RUSH
				f.state_t = CHARGE_TIME
				_anim(f, "charge")
		State.RUSH:
			if not _walk(f, f.dir, CHARGE_SPEED, dt):
				if _wall_ahead(f, f.dir):
					f.state = State.STUNNED  # a wall dazes it
					f.state_t = CHARGE_DAZE
					_anim(f, "dazed")
					Sfx.play(&"thud", f.at)
				else:
					f.state = State.NORMAL  # a ledge: it skids to a stop
					_rest(f)
					Sfx.play(&"skid", f.at, 1.2)
				f.dir = -f.dir
			elif f.state_t <= 0.0:
				f.state = State.NORMAL
				_rest(f)
		_:
			var p := _spotted(f)
			if p != null and f.on_floor:
				f.dir = _toward(f.at, p.global_position)
				_anim(f, "windup")
				f.state = State.WINDUP
				f.state_t = CHARGE_WINDUP
				Sfx.play(&"snort", f.at)
			elif not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir


## A player in front of the charger (within 60 degrees or so), close, about on its floor.
func _spotted(f: Foe) -> MapPlayer:
	for p: MapPlayer in _who():
		var to := Vector3(p.global_position.x - f.at.x, 0.0, p.global_position.z - f.at.z)
		if to.length() < CHARGE_SIGHT and to.normalized().dot(f.dir) > 0.5 \
				and absf(p.global_position.y - MapPlayer.FEET - f.at.y) < 40.0 * PX + 0.3:
			return p
	return null


## The werewolf (werewolf.gd): prowls fast; a player near and about level, it howls (facing them), then
## pounces in a long leap at them and lands dazed for a moment. A spin only shoves it back (_contact).
func _werewolf(f: Foe, dt: float) -> void:
	f.timer -= dt
	match f.state:
		State.WINDUP:
			_anim(f, "howl")
			if f.state_t <= 0.0:
				f.state = State.RUSH
				f.vel = f.dir * 520.0 * PX
				f.vy = 760.0 * PX
				f.on_floor = false
				_anim(f, "leap")
		State.RUSH:
			if f.vel != Vector3.ZERO and not _walk(f, f.vel.normalized(), f.vel.length(), dt):
				f.vel = Vector3.ZERO
			if f.on_floor and f.vy <= 0.0:
				f.vel = Vector3.ZERO
				f.state = State.STUNNED
				f.state_t = 0.8
				f.timer = 0.8 + 1.2  # (dazed, then a while before it can pounce again)
				_anim(f, "howl")
		_:
			_anim(f, "run")
			if not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir
			var p := _nearest_player(f, 6.0 * TILE)
			if p != null and f.timer <= 0.0 and f.on_floor and absf(p.global_position.y - f.at.y) < 2.0 * TILE:
				f.dir = _toward(f.at, p.global_position)
				f.state = State.WINDUP
				f.state_t = 0.5
				_anim(f, "howl")
				Sfx.play(&"roar", f.at, 1.7)


## Hoppers (hopper.gd): sit a moment, then leap at the nearest player. Splitters (splitter.gd) walk and hop
## along, turning to whoever's near as they hop. Tumbleweeds bound along, turning at walls.
func _hop(f: Foe, dt: float) -> void:
	match f.type:
		"tumbleweed":
			if not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir
			if f.on_floor and f.state_t <= 0.0:
				f.vy = (420.0 + float(foes.find(f) % 3) * 60.0) * PX
				f.state_t = 0.25
		"splitter":
			if not _walk(f, f.dir, f.speed, dt):
				f.dir = -f.dir
			if f.on_floor and f.state_t <= 0.0:
				var p := _nearest_player(f, _sight())
				if p != null:
					f.dir = _toward(f.at, p.global_position)
				f.vy = (460.0 if f.small else 380.0) * PX
				f.state_t = 0.9 if f.small else 1.3
			_anim(f, "walk" if f.on_floor else "hop")
		_:
			if f.on_floor:
				f.vel = Vector3.ZERO
				_anim(f, "idle")
				if f.state_t > 0.0:
					return
				var p := _nearest_player(f, 8.0 * TILE)
				if p != null:
					f.dir = _toward(f.at, p.global_position)
				f.vel = f.dir * 170.0 * PX
				f.vy = 720.0 * PX
				f.on_floor = false
				f.state_t = 1.4
				_anim(f, "jump")
				Sfx.play(&"jump", f.at, 0.8)
			elif f.vel != Vector3.ZERO and not _walk(f, f.vel.normalized(), f.vel.length(), dt):
				f.vel = Vector3.ZERO


## Shooters (thrower.gd, bandit.gd, cobra.gd): face the nearest player in range, show their tell (the throw,
## the draw, rearing up), then let fly at where the player will be. The bandit only draws on someone about on
## its level, and fires straight.
func _shooter(f: Foe, dt: float) -> void:
	var row: Array = TELLS.get(f.type, ["throw", 0.25, SHOOT_EVERY])
	var p := _nearest_player(f, SHOOT_RANGE)
	if f.state == State.WINDUP:
		if p != null:
			f.dir = _toward(f.at, p.global_position)
		if f.state_t <= 0.0:
			f.state = State.NORMAL
			f.shot_t = float(row[2])
			if p != null:
				if f.type == "bandit":
					var from := f.at + f.dir * f.reach + Vector3.UP * f.tall * 0.55
					var flat := _lead(p) - from
					flat.y = 0.0
					fire(from, from + flat, "pellet", flat.normalized() * 560.0 * PX)
					Sfx.play(&"cannon", f.at, 1.9)
					_anim(f, "shoot")
				else:
					_shoot(f, _lead(p))
		return
	if f.shot_t < float(row[2]) - 0.3:
		_rest(f)
	if p == null:
		return
	f.dir = _toward(f.at, p.global_position)
	if f.shot_t <= 0.0 and (f.type != "bandit" or absf(p.global_position.y - MapPlayer.FEET - f.at.y) < 1.5 * TILE):
		f.state = State.WINDUP
		f.state_t = float(row[1])
		_anim(f, str(row[0]))
		if f.type in ["bandit", "cobra"]:  # (their tells; a thrower's wind-up is silent, as in a level: the throw's heard)
			Sfx.play(&"beep" if f.type == "bandit" else &"puff", f.at, 0.6, true, -4.0)


## How far up out of its pipe the plant is (0 down, 1 up).
func _plant_out(f: Foe) -> float:
	var c := f.cycle
	if c < PLANT_HIDE:
		return 0.0
	if c < PLANT_HIDE + PLANT_RISE:
		return (c - PLANT_HIDE) / PLANT_RISE
	if c < PLANT_HIDE + PLANT_RISE + PLANT_UP:
		return 1.0
	return 1.0 - (c - PLANT_HIDE - PLANT_RISE - PLANT_UP) / PLANT_SINK


## The plant (plant.gd): down, rising, up (spitting a fireball halfway), sinking - and it stays down while
## someone stands right by it. Only out far enough can it bite, or be hit.
func _plant(f: Foe, dt: float) -> void:
	var cycle := PLANT_HIDE + PLANT_RISE + PLANT_UP + PLANT_SINK
	if f.cycle < PLANT_HIDE and f.cycle + dt >= PLANT_HIDE:
		for p: MapPlayer in _who():
			if _flat(p.global_position - f.at) < 90.0 * PX + 0.3 and p.global_position.y - MapPlayer.FEET <= f.at.y + 0.1:
				return  # someone's camping it: it stays down
	f.cycle = fmod(f.cycle + dt, cycle)
	if f.cycle < PLANT_HIDE:
		f.count = 0
	elif f.count == 0 and f.cycle > PLANT_HIDE + PLANT_RISE + PLANT_UP * 0.5:
		f.count = 1
		var p := _nearest_player(f, 10.0 * TILE)
		if p != null:
			_shoot(f, _lead(p))
	f.state = State.NORMAL if _plant_out(f) > 0.3 else State.HIDDEN


## The dropper (dropper.gd): drifts over the nearest player, never far from where it was placed, and drops a
## spiky on them every few seconds (at most three of its own about).
func _dropper(f: Foe, dt: float) -> void:
	f.timer = maxf(f.timer - dt, 0.0)
	var p := _nearest_player(f, DROPPER_LEASH * 1.5)
	var goal := Vector3(f.home.x, 0.0, f.home.z)
	if p != null:
		goal = Vector3(p.global_position.x, 0.0, p.global_position.z) + f.axis * 48.0 * PX * DetMath.sin(f.t * 0.8)
		var off := goal - Vector3(f.home.x, 0.0, f.home.z)
		if off.length() > DROPPER_LEASH:
			goal = Vector3(f.home.x, 0.0, f.home.z) + off.normalized() * DROPPER_LEASH
	var flat := Vector3(f.at.x, 0.0, f.at.z).move_toward(goal, 150.0 * PX * dt)
	f.at = Vector3(flat.x, maxf(f.home.y + DetMath.sin(f.t * 1.7) * 8.0 * PX, _ground(flat) + 1.0), flat.z)
	if p != null:
		f.dir = _toward(f.at, p.global_position)
	if p != null and f.shot_t <= 0.0 and minions(f, "spiky") < 3 and _flat(p.global_position - f.at) < 3.0 * TILE:
		f.shot_t = 3.2
		f.timer = 0.35
		var kid := summon("spiky", f.at, f)
		kid.vy = 320.0 * PX
		kid.on_floor = false
		kid.dir = f.dir
		Sfx.play(&"throw", f.at, 1.2)
	_anim(f, "throw" if f.timer > 0.0 else "fly")


func _fly(f: Foe, dt: float) -> void:
	var reach := f.range_cells * MapData.CELL
	var along := f.home + f.dir * DetMath.sin(f.t * f.speed / maxf(f.range_cells, 1.0)) * reach
	f.at.x = along.x
	f.at.z = along.z
	f.at.y = maxf(f.home.y + DetMath.sin(f.t * 2.2) * 0.25, _ground(f.at) + 0.6)  # (over a hill: above it, not in it)
	if f.type in SHOOTS:
		var p := _nearest_player(f, SHOOT_RANGE)
		if f.type == "drake":  # (drake.gd: the spit's tell, then a fireball aimed at you, sagging a little)
			if p != null and f.shot_t <= 0.25:
				_anim(f, "spit")
			if f.shot_t <= 0.0:
				f.shot_t = 2.6
				_rest(f)
				if p != null:
					var mouth := f.at + _toward(f.at, p.global_position) * f.reach + Vector3.UP * f.tall * 0.4
					var v := (_lead(p) + Vector3.UP * 0.4 - mouth).normalized() * 420.0 * PX
					fire(mouth, mouth + v, "fire", v, 120.0 * PX)
		elif p != null and f.shot_t <= 0.0:
			f.shot_t = SHOOT_EVERY
			_shoot(f, _lead(p))


## Waits up high, drops on whoever comes under it, goes back up.
func _drop(f: Foe, dt: float) -> void:
	match f.state:
		State.RUSH:
			f.at.y -= f.speed * dt
			var floor_y := _ground(f.at)
			_anim(f, "dive")
			_anim(f, "angry")
			if f.at.y <= floor_y:
				f.at.y = floor_y
				f.state = State.WINDUP
				f.state_t = 1.0
				Sfx.play(&"thud", f.at)
		State.WINDUP:
			if f.state_t <= 0.0:
				f.at.y = move_toward(f.at.y, f.home.y, 2.0 * dt)
				if f.at.y >= f.home.y:
					f.state = State.NORMAL
					_rest(f)
		_:
			var p := _nearest_player(f, 1.4)
			if p != null and f.state_t <= 0.0:
				f.state = State.RUSH


func _blow(f: Foe) -> void:
	Sfx.play(&"boom", f.at)
	for o in foes:
		if o != f and o.alive and o.state != State.DYING and o.at.distance_to(f.at) < BLAST:
			_down(o, Vector3.UP * 7.0)
	for p: MapPlayer in _who():
		if p.global_position.distance_to(f.at) < BLAST:
			world.hurt_player(p, f.at)
	_down(f, Vector3.ZERO)


func _down(f: Foe, _knock: Vector3) -> void:
	if f.ai == AI.BOSS:
		MapBosses.full_hit(self, f)  # (a blast, a kicked shell: as a hit, the Captain's hat first)
		return
	f.state = State.DYING
	f.state_t = DIE_TIME
	f.vy = 7.0
	f.alive = false
	f.node.visible = true
	if world.has_method(&"pop_coins"):  # (coins pop out of it: more from a big one)
		world.call(&"pop_coins", f.at, clampi(roundi(1.0 + f.tall * 1.2), 1, 4))


func _boss_hit(f: Foe) -> void:
	MapBosses.take_hit(self, f)


func _credit(p: MapPlayer) -> void:
	Achievements.add("stomps")
	var owed := PetGrowth.bounty(p)
	if owed > 0:
		Session.add_coins(p.slot, owed)
		Achievements.add("coins", owed)
		Sfx.play(&"coin", p.global_position)
		Vfx.spawn("sparkle_pop", p.global_position + Vector3(0, 0.8, 0), -1, {scale = 1.2})
		if world.get("hud") != null:
			world.hud.refresh_roster_card(p.slot, p.powers)
	SoulLight.kill(p.slot)  # (brighter round them)
	if BotBrain.is_bot(int(world._devices.get(p.slot, 0))):
		Achievements.add("bot_stomps")


func _pile(f: Foe) -> void:
	f.state = State.PILE
	f.state_t = PILE_TIME
	_anim(f, "pile")
	_anim(f, "down")


func _stomp(f: Foe, p: MapPlayer) -> void:
	_credit(p)
	f.squashed = true
	Sfx.play(&"stomp", f.at)
	if f.type in REVIVES:
		_pile(f)
	elif f.type == "bomber":
		f.state = State.FUSE
		f.state_t = FUSE_TIME
		_anim(f, "lit")
	elif f.type == "turtle":
		f.state = State.SHELL if f.state != State.SHELL else State.SLIDE
		_anim(f, "shell")
		f.dir = _toward(p.global_position, f.at)
	elif f.type == "splitter" and not f.small:  # (splitter.gd) it splits in two small ones that spring apart
		var side := DetMath.yaw(_toward(p.global_position, f.at), PI * 0.5)
		for sd: float in [-1.0, 1.0]:
			var o := summon("splitter", f.at + side * sd * 0.35, null)
			o.small = true
			o.node.scale = Vector3.ONE * 0.55
			o.tall *= 0.55
			o.reach = maxf(o.reach * 0.55, 0.3)
			o.speed = 75.0 * PX
			o.dir = side * sd
			o.vy = 420.0 * PX
			o.on_floor = false
			o.grace = 0.3
		_down(f, Vector3.ZERO)
	else:
		_down(f, Vector3.ZERO)


const BUBBLE_SETTLE := 0.35   # a bubble that's just caught something can't be popped yet (not by the one who blew it)
const SPIN_BOX := 74.0 * MapPlayer.MAP_SCALE   # World.SPIN_REACH (62 px) and a little more: depth is harder to judge in 3D
const SPIN_HIT_TIME := 0.3                      # World.SPIN_HIT_TIME
const POUND_SHOCK := Tuning.POUND_REACH * MapPlayer.MAP_SCALE


## A power-up's hit (a shot, the lasso, the Cutlass), as Enemy.power_hit: an enemy is knocked out; a boss only
## takes a chip (Tuning.BOSS_CHIPS of them make one real hit). True if it was a boss.
func power_hit(f: Foe, by: MapPlayer) -> bool:
	if f.ai == AI.BOSS:
		_chip(f)
		return true
	if by != null:
		_credit(by)
	_down(f, Vector3.ZERO)
	return false


## One chip off a boss: a red flash, and every BOSS_CHIPS of them a real hit (as Enemy.chip).
func _chip(f: Foe) -> void:
	if not MapBosses.can_chip(f):
		Sfx.play(&"bonk", f.at, 1.4)  # (a clink: it shrugs that one off)
		return
	if world.tick - f.chip_tick < Tuning.BOSS_CHIP_GAP:
		return
	f.chip_tick = world.tick
	f.chips += 1
	f.node.modulate = Color(1.0, 0.5, 0.5)
	Sfx.play(&"bump", f.at, 1.2)
	if f.chips >= Tuning.BOSS_CHIPS:
		f.chips = 0
		MapBosses.full_hit(self, f)


## As Enemy._spin_tick: with the "spin_kills" rule off a spin is a red damage tick and a hard shove away,
## and only the SPIN_HITS'th (by size) knocks it out (false: this one does). One spin counts once.
func _spin_tick(f: Foe, p: MapPlayer) -> bool:
	if world.tick - f.chip_tick < Tuning.SPIN_HIT_GAP:
		return true
	f.chip_tick = world.tick
	f.chips += 1
	var tier: int = int(Enemy.ROLL_TIERS.get(f.type, 0 if f.reach < 0.7 else (1 if f.reach < 1.2 else 2)))
	if f.chips >= Tuning.SPIN_HITS[clampi(tier, 0, Tuning.SPIN_HITS.size() - 1)]:
		return false
	var away := _toward(p.global_position, f.at)
	f.shove = away * Tuning.SPIN_SHOVE_SPEED * MapPlayer.MAP_SCALE
	f.shove_t = Tuning.SPIN_SHOVE_TIME
	f.state = State.STUNNED
	f.state_t = Tuning.SPIN_SHOVE_TIME
	f.node.modulate = Color(1.0, 0.45, 0.45)  # (red: hurt)
	Sfx.play(&"bump", f.at, 0.9)
	return true


## A spin shoves back whatever's on the ground in its reach, all the way round you - what it can't beat (a spiky,
## a shell-back...) and what's already reeling too: it slides off, dazed a moment (harmless meanwhile). True if
## it did. Bosses and flyers stand their ground; a kicked shell gets sent sliding.
func _spin_shove(f: Foe, p: MapPlayer) -> bool:
	if f.ai == AI.BOSS or not f.ai in GROUNDED or f.state in [State.DYING, State.HIDDEN, State.FUSE, State.SLIDE, State.RUSH] or f.bubbled:
		return false
	if world.tick - f.chip_tick < Tuning.SPIN_HIT_GAP:
		return true  # (this spin already shoved it)
	f.chip_tick = world.tick
	var away := _toward(p.global_position, f.at)
	if f.state == State.SHELL:
		f.state = State.SLIDE
		f.dir = away
		Sfx.play(&"kick", f.at)
		return true
	f.shove = away * Tuning.SPIN_SHOVE_SPEED * MapPlayer.MAP_SCALE
	f.shove_t = Tuning.SPIN_SHOVE_TIME
	f.state = State.STUNNED
	f.state_t = Tuning.SPIN_SHOVE_TIME
	Sfx.play(&"bump", f.at + Vector3.UP * f.tall * 0.5, 0.9)
	return true


## (as Enemy.roll_shove) A roll into one too big to bowl over: it flies back, hopping off its feet, and lies
## stunned, as far and as long as you were rolling fast; the roll loses some of its speed.
func _roll_shove(f: Foe, p: MapPlayer, weight: float) -> void:
	var hv := Vector3(p.velocity.x, 0.0, p.velocity.z)
	var k := clampf(hv.length() / (Tuning.ROLL_SPEED * MapPlayer.MAP_SCALE), Tuning.ROLL_HIT_MIN, Tuning.ROLL_HIT_MAX) * weight
	var away := _toward(p.global_position, f.at)
	f.shove = away * Tuning.SPIN_SHOVE_SPEED * MapPlayer.MAP_SCALE * k
	f.shove_t = Tuning.SPIN_SHOVE_TIME * maxf(k, 0.5)
	f.state = State.STUNNED
	f.state_t = f.shove_t + Tuning.ROLL_HIT_STUN * k
	f.vy = 260.0 * PX * minf(k, 2.0)  # (a hop off its feet as it flies back)
	f.on_floor = false
	p.velocity.x *= 1.0 - Tuning.ROLL_HIT_DRAG
	p.velocity.z *= 1.0 - Tuning.ROLL_HIT_DRAG
	Sfx.play(&"bump", f.at + Vector3.UP * f.tall * 0.5, 1.1 - 0.1 * minf(k, 2.0))
	Vfx.spawn("hit_star", f.at + Vector3.UP * f.tall * 0.5)


## A ground pound landing shakes the floor (World._pound_shock): enemies standing close are bumped over.
func _pound_shock(p: MapPlayer) -> void:
	var feet := p.global_position.y - MapPlayer.FEET
	for f in foes:
		if not f.alive or f.state == State.DYING or f.state == State.HIDDEN or f.ai == AI.BOSS or not f.on_floor:
			continue
		if _flat(f.at - p.global_position) < POUND_SHOCK * PetGrowth.more(p.skills, "quake") + f.reach and absf(f.at.y - feet) < 1.0:
			_credit(p)
			_down(f, Vector3.ZERO)


func _contact(f: Foe, p: MapPlayer) -> void:
	if f.state == State.HIDDEN or p.carrier != null or f.grace > 0.0:
		return
	var at := p.global_position
	var feet := at.y - MapPlayer.FEET
	var flat := _flat(at - f.at)
	if f.bubbled:  # floating in a bubble: a touch pops it, and that beats it (as bubble_shot.gd)
		if f.state_t < Tuning.BUBBLE_HOLD - BUBBLE_SETTLE and flat < f.reach + 0.5 and absf(at.y - (f.at.y + f.tall * 0.5)) < f.tall + 0.6:
			f.bubbled = false
			Sfx.play(&"pop", f.at)
			_credit(p)
			_down(f, Vector3.ZERO)
		return
	# a spin attacks for its first SPIN_HIT_TIME, its box SPIN_REACH round you, against the foe's own size (World's).
	# The Cutlass: further (CUTLASS_REACH), and it beats anything, as a power-up's hit.
	var cut := p.has_power("cutlass")
	var spin_box := SPIN_BOX * PetGrowth.more(p.skills, "whirl")
	var box := spin_box * (Tuning.CUTLASS_REACH if cut else 1.0)
	if cut and p.spin_t > Tuning.SPIN_TIME - SPIN_HIT_TIME and _inside(f, at, box) and feet < f.at.y + f.tall + box \
			and at.y + box > f.at.y and f.state != State.STUNNED:
		power_hit(f, p)
		return
	var spun := p.spin_t > Tuning.SPIN_TIME - SPIN_HIT_TIME and _inside(f, at, spin_box) \
		and feet < f.at.y + f.tall + spin_box and at.y + spin_box > f.at.y
	if spun and f.type == "werewolf" and f.state != State.RUSH:  # (werewolf.gd) shoved back, not beaten
		f.dir = _toward(at, f.at)
		f.vel = f.dir * 320.0 * PX
		f.vy = 300.0 * PX
		f.on_floor = false
		f.state = State.RUSH
		_anim(f, "leap")
		return
	if spun and f.spin_kills and f.state != State.PILE and f.state != State.STUNNED:
		if not bool(Session.rule("spin_kills")) and _spin_tick(f, p):
			return  # (a damage tick and a shove, not knocked out yet)
		_credit(p)
		if f.type in REVIVES:
			_pile(f)
		else:
			_down(f, Vector3.ZERO)
		return
	if spun and _spin_shove(f, p):
		return  # (one a spin can't beat, or one already reeling: shoved back all the same, and no harm done)
	if not _inside(f, at, PLAYER_R + 0.05) or feet > f.at.y + f.tall + 0.3 or at.y + 0.9 < f.at.y:
		return
	var from_above := p.velocity.y < 0.0 and feet > f.at.y + f.tall * 0.45
	var pounding: bool = p.pound != MapPlayer.Pound.NONE
	if f.ai == AI.BOSS:
		MapBosses.touch(self, f, p, from_above, pounding)
		return
	if p.rams() or (p.mount == "lizard" and from_above):  # (as in a level) a charging yak or horse runs it down;
		_credit(p)                                         # the lizard stomps anything, spikes and all
		_down(f, Vector3.ZERO)
		if from_above:
			p.bounce(STOMP_BOUNCE * PetGrowth.more(p.skills, "boing"))
		Sfx.play(&"stomp", f.at)
		return
	if p.has_star() or p.thrown or (pounding and from_above and (f.stompable or f.spin_kills or f.ai == AI.BOSS)):
		_credit(p)
		_down(f, Vector3.ZERO)
		return
	if Session.twist == "giant" and f.spin_kills and int(Enemy.ROLL_TIERS.get(f.type, 0)) == 0 and f.state == State.NORMAL and not from_above:
		_credit(p)  # (Remix: a giant just walks through the small ones)
		_down(f, Vector3.ZERO)
		return
	match f.state:
		State.PILE, State.STUNNED, State.FUSE:
			if f.state == State.FUSE and not from_above:
				f.dir = _toward(at, f.at)  # kicked: it goes off where it's sent
				_walk(f, f.dir, SHELL_SPEED, 1.0 / 60.0)
			return
		State.SHELL:
			f.state = State.SLIDE
			f.dir = _toward(at, f.at)
			Sfx.play(&"kick", f.at)
			return
	if from_above:
		if f.stompable:
			_stomp(f, p)
			p.bounce(STOMP_BOUNCE * PetGrowth.more(p.skills, "boing"))
		elif f.type == "shellback":
			p.bounce(STOMP_BOUNCE * PetGrowth.more(p.skills, "boing"))  # its shell shrugs it off
		else:
			world.hurt_player(p, f.at)
		return
	if p.mode == MapPlayer.Mode.ROLL or p.air_roll:
		var tier: int = 2 if f.ai == AI.BOSS else int(Enemy.ROLL_TIERS.get(f.type, 0))
		if tier == 0:
			_credit(p)
			_down(f, Vector3.ZERO)
			return
		if tier == 1:
			_roll_shove(f, p, 1.0)
			return
		_roll_shove(f, p, Tuning.ROLL_HIT_BIG)  # a big one: a lighter shove, and you bounce off it
		p._bonk(_toward(f.at, at))
		return
	world.hurt_player(p, f.at)
