class_name MapThings extends RefCounted

## The rest of the Catalog's level things, working on the 3D world map: hazards, moving
## platforms, channel puzzles, pickups, signs and warps. Cells stand in for tiles: a
## path's "dx,dy" is east and south, in cells. Channels work as in a level: a plate,
## lever, timer switch, target or helper powers its number, and gates, movers, saws
## and cages with that number react. MapBuilder makes the sprites; this runs them.
## Plain simulation, so lockstep safe (state_values). What only means something in a
## side-on level (LEVEL_ONLY) stays a sprite, and MapCheck says so.

const TYPES := ["saw", "firebar", "cannon", "mover", "falling", "gate", "plate", "lever", "pswitch", "target", "helper",
	"quake_block", "heart", "medal", "item_box", "checkpoint", "goal", "goal_interact", "secret_hat", "warp", "sign",
	"guide", "captive", "seed", "golden_sprout", "scroll", "spike_trap", "ladder", "blue_switch"]
const LEVEL_ONLY := ["room", "portal3d"]  # (a 3D portal opens a 3D part from a side-on level)
const ONCE := ["heart", "medal", "secret_hat", "captive", "seed", "golden_sprout", "scroll"]  # gone for good once taken (the seeds by their number: Session.seed_finds)
const ITEM_BOX := preload("res://scripts/entities/item_box.gd")
const ITEM_POWERS := ["speed", "jump", "wings", "star", "fire_flower", "magnet"]

const SPEED_SCALE := 0.018   # a level's px/s, in map units/s (MapPlayer.MAP_SCALE)
const TOUCH := 0.9
const SPIN_REACH := 1.7
const TALK_REACH := 3.5
const WARP_REACH := 0.8
const WARP_WAIT := 1.0
const CANNON_RANGE := 14.0
const FALL_WAIT := 0.5
const FALL_SPEED := 9.0
const FALL_BACK := 3.0
const ITEM_BACK := 8.0
const HEART_LIVES := 1
const MEDAL_COINS := 25
const SECRET_COINS := 50
const FIRE_STEP := 0.7       # between a firebar's balls
const PLATE_REACH := 0.75

var map: MapData
var world: Node
var things: Array[Dictionary] = []
var spike_traps: Array[Dictionary] = []  # (the spike traps among them: what a bot hops over, BotBrain)
var movers: Array[Dictionary] = []       # (...the moving platforms, the crumbling ones, the saws and fire bars: BotWalk)
var falls: Array[Dictionary] = []
var burns: Array[Dictionary] = []
var channels := {}           # channel -> on, this tick
var _parent: Node3D


func _init(p_map: MapData, p_world: Node, parent: Node3D) -> void:
	map = p_map
	world = p_world
	_parent = parent


static func is_thing(type: String) -> bool:
	return type in TYPES


## Takes a thing away for good (the lava tower's item boxes, far under the lava).
func remove(th: Dictionary) -> void:
	if is_instance_valid(th.node):
		(th.node as Node).queue_free()
	if th.body != null and is_instance_valid(th.body):
		(th.body as Node).queue_free()
	things.erase(th)


## From MapBuilder's list: {node, type, top, entity, key}.
func add_from(built: Array) -> void:
	for b: Dictionary in built:
		var th := add(str(b.type), b.top, b.node, b.entity, str(b.key))
		if str(b.type) == "item_box" and (world == null or world.get(&"game") == null):
			item_picture(th)  # (its power-up's picture from the start, near or far)


## An island item box's billboard (presentation; far off, in place of its model): the picture of the power-up it
## holds now, as big as its model (MapProps.ITEM_SIZE across, whatever size the picture is).
static func item_picture(th: Dictionary) -> void:
	var node: Variant = th.get("node")
	if not (node is Sprite3D) or str(th.get("shows", "")) == item_kind(th):
		return
	th.shows = item_kind(th)
	var icon := PowerLooks.icon(str(th.shows))
	if icon != null:
		(node as Sprite3D).texture = icon
		(node as Sprite3D).pixel_size = MapProps.ITEM_SIZE / maxf(maxf(icon.get_width(), icon.get_height()), 1.0)


## The power-up an island's item box holds (and shows, turning in the air): one picked by where it stands,
## then the next of ITEM_POWERS each time it's taken (`hold` counts them). Party games roll their own pool.
static func item_kind(th: Dictionary) -> String:
	var home: Vector3 = th.get("home", Vector3.ZERO)
	var base := int(round(home.x * 7.0)) + int(round(home.z * 13.0))
	return ITEM_POWERS[posmod(base + int(th.get("hold", 0.0)), ITEM_POWERS.size())]


func add(type: String, top: Vector3, node: Node3D, entity: Dictionary, key := "") -> Dictionary:
	var th := {"type": type, "at": top, "home": top, "node": node, "entity": entity, "key": key, "t": 0.0, "on": false,
		"cd": 0.0, "hold": 0.0, "body": null, "shape": null, "balls": [], "label": null, "path": [], "toward": Vector3.ZERO,
		"top_y": 0.0, "node_extra": null}
	match type:
		"mover", "falling":
			var w := maxf(float(entity.get("w", 3)), 0.5) * MapData.CELL
			var d := maxf(float(entity.get("d", 1)), 0.5) * MapData.CELL  # (a party arena's: the whole depth across)
			_make_body(th, Vector3(w, 0.4, d), top + Vector3(0, 0.2, 0), true)
			node.visible = false
			th.path = _path(str(entity.get("path", "0,0")))
		"saw":
			th.path = _path(str(entity.get("path", "0,0")))
		"gate":
			var h := maxf(float(entity.get("h", 3)), 1.0) * MapData.STEP
			_make_body(th, Vector3(MapData.CELL, h, MapData.CELL * 0.5), top + Vector3(0, h * 0.5, 0), false)
			node.visible = false
		"quake_block":
			var h := maxf(float(entity.get("h", 3)), 1.0) * MapData.STEP
			_make_body(th, Vector3(MapData.CELL * 2.0, h, MapData.CELL), top + Vector3(0, h * 0.5, 0), false)
			node.visible = false
		"ladder":
			_make_ladder(th, top)
			node.visible = false
		"spike_trap":  # (w cells east from its cell; the billboard stands in the middle)
			var w := clampi(int(entity.get("w", 1)), 1, 16)
			th.at = top + Vector3((w - 1) * MapData.CELL * 0.5, 0, 0)
			th.home = th.at
			node.position = th.at + Vector3(0, 0.3, 0)
		"firebar":
			for i in maxi(int(entity.get("length", 4)), 1):
				var ball := Sprite3D.new()
				ball.texture = Art.icon("ball_fire")
				ball.pixel_size = 0.02
				ball.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				ball.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				_parent.add_child(ball)
				(th.balls as Array).append(ball)
		"sign":
			var label := Label3D.new()
			label.text = str(entity.get("text", ""))
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.font = LuckyArt.font()
			label.font_size = 64
			label.pixel_size = 0.0066
			label.outline_size = 20
			label.outline_modulate = Color(0.1, 0.08, 0.05)
			label.position = top + Vector3(0, 1.9, 0)
			label.visible = false
			_parent.add_child(label)
			th.label = label
		"guide":  # its words in a chat bubble over its head (SpeechBubble)
			var bubble := SpeechBubble.new()
			bubble.set_pages(entity.get("lines", []))
			bubble.position = top + Vector3(0, SpeechBubble.HEAD, 0)
			bubble.visible = false
			_parent.add_child(bubble)
			th.label = bubble
	if type == "lever":
		th.on = bool(entity.get("start_on", false))
	things.append(th)
	match type:
		"spike_trap": spike_traps.append(th)
		"mover": movers.append(th)
		"falling": falls.append(th)
		"saw", "firebar": burns.append(th)
	return th


## A ladder: up the cliff on its `dir` side (or its highest), `h` steps tall (0: up to that side's top). Its
## foot (th.at) is on its cell, against that cliff; th.toward points at the cliff; th.top_y is its top.
const LADDER_REACH := 0.75
const LADDER_SIDES := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}


func _make_ladder(th: Dictionary, top: Vector3) -> void:
	var e: Dictionary = th.entity
	var c := map.cell_of(top)
	var side: Vector2i = LADDER_SIDES.get(str(e.get("dir", "")), Vector2i.ZERO)
	if side == Vector2i.ZERO:  # (the highest side)
		var best := -999.0
		for k: String in ["n", "e", "s", "w"]:
			var o: Vector2i = c + LADDER_SIDES[k]
			if map.has_ground(o.x, o.y) and map.level_at(o.x, o.y) > best:
				best = map.level_at(o.x, o.y)
				side = LADDER_SIDES[k]
	if side == Vector2i.ZERO:
		side = Vector2i(0, -1)
	var o := c + side
	var steps := int(e.get("h", 0))
	var top_y := map.level_at(o.x, o.y) * MapData.STEP if steps <= 0 else top.y + steps * MapData.STEP
	top_y = maxf(top_y, top.y + MapData.STEP)
	var toward := Vector3(side.x, 0, side.y)
	th.toward = toward
	th.top_y = top_y
	th.at = Vector3((c.x + 0.5) * MapData.CELL, top.y, (c.y + 0.5) * MapData.CELL) + toward * (MapData.CELL * 0.5 - 0.14)
	th.home = th.at
	# its look: two rails and a rung every 0.3, in wood (the models' surface)
	var wood := BossModel.material(Color("#9a6a3c"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#5a3a1e"), "pattern": 1, "cell": 3.0})
	var holder := Node3D.new()
	holder.name = "Ladder"
	holder.position = th.at
	holder.basis = Basis(Vector3.UP, atan2(-toward.x, -toward.z))  # (its across runs along the cliff)
	var tall := top_y - top.y + 0.35
	for sx: float in [-0.32, 0.32]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.09, tall, 0.09)
		rm.material = wood
		rail.mesh = rm
		rail.position = Vector3(sx, tall * 0.5, 0)
		holder.add_child(rail)
	var y := 0.25
	while y < tall - 0.1:
		var rung := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.64, 0.07, 0.07)
		bm.material = wood
		rung.mesh = bm
		rung.position = Vector3(0, y, 0)
		holder.add_child(rung)
		y += 0.3
	_parent.add_child(holder)
	th.node_extra = holder


## Whoever stands on a moving platform goes where it went (as a level's mover carries its riders): MapCollide
## moves players by sums, which never carry anyone along.
func _carry(th: Dictionary, was: Vector3) -> void:
	var moved: Vector3 = (th.at as Vector3) - was
	if moved == Vector3.ZERO or th.shape == null:
		return
	var half: Vector3 = ((th.shape as CollisionShape3D).shape as BoxShape3D).size * 0.5
	for p: MapPlayer in _who():
		var feet := p.global_position.y - MapPlayer.FEET
		if p.grounded() and not p.bubble and not p.out and p.carrier == null and absf(feet - (was.y + 0.4)) < 0.12 				and absf(p.global_position.x - was.x) < half.x + MapCollide.R and absf(p.global_position.z - was.z) < half.z + MapCollide.R:
			p.global_position += moved


func _make_body(th: Dictionary, size: Vector3, at: Vector3, moving: bool) -> void:
	var body: PhysicsBody3D = AnimatableBody3D.new() if moving else StaticBody3D.new()
	if moving:
		(body as AnimatableBody3D).sync_to_physics = false
	body.collision_layer = 1
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	# (the models' own surface: grain, a pattern, toon light - not a flat plastic box)
	var c: Color = {"mover": Color("#b08a4a"), "falling": Color("#c0704a"), "gate": Color("#6a7aa0"),
		"quake_block": Color("#8a7a6a")}[th.type]
	var look := {"accent": c.darkened(0.45), "pattern": 1 if th.type in ["mover", "falling"] else 4, "cell": 6.0, "amount": 0.55}
	bm.material = BossModel.material(c, th.type == "gate", false, BossModel.Tone.NORMAL, look)
	mesh.mesh = bm
	body.add_child(mesh)
	_parent.add_child(body)
	th.body = body
	th.shape = shape


## "0,0 4,0" (in cells) as offsets on the map.
static func _path(text: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for part in text.split(" ", false):
		var xy := part.split(",")
		if xy.size() == 2:
			out.append(Vector3(float(xy[0]) * MapData.CELL, 0.0, float(xy[1]) * MapData.CELL))
		elif xy.size() == 3:  # (x, z, then up: a party arena's mover from a 2D one going up and down)
			out.append(Vector3(float(xy[0]), float(xy[2]), float(xy[1])) * MapData.CELL)
	if out.is_empty():
		out.append(Vector3.ZERO)
	return out


## Where a thing `d` map units along its path is, going there and back.
static func _along(path: Array, d: float) -> Vector3:
	var total := 0.0
	for i in range(1, path.size()):
		total += (path[i] as Vector3).distance_to(path[i - 1])
	if total <= 0.0:
		return path[0]
	var left := pingpong(d, total)
	for i in range(1, path.size()):
		var leg: float = (path[i] as Vector3).distance_to(path[i - 1])
		if left <= leg:
			return (path[i - 1] as Vector3).lerp(path[i], left / maxf(leg, 0.001))
		left -= leg
	return path[-1]


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([things.size()])
	for th in things:
		v.append_array(PackedFloat64Array([th.at.x, th.at.y, th.at.z, th.t, int(th.on), th.cd, th.hold]))
	return v


func powered(channel: int) -> bool:
	return channel == 0 or bool(channels.get(channel, false))


const NEAR_CELL := 4.0
const NEAR_SLACK := 0.5  # (room for a player a mover carries a little during the tick)
var _pgrid := {}  # Vector2i square -> the players' indices in it, this tick


var _hot := {}    # the squares within reach of anyone, this tick
var _grid_who: Array = []  # everyone, as _pgrid numbers them


## Everyone there is, a Twin Berry's copies too (WorldMap.bodies).
func _who() -> Array:
	if _has_copies < 0:
		_has_copies = int(world.has_method(&"bodies"))
	return world.bodies() if _has_copies == 1 else world.players


var _has_copies := -1  # does this world have copies at all (asked once)


## The players who could be within `r` of `at` (flat), in the same order as world.players: any nearer is in a
## square this covers, so a test of each against `r` gives what testing every player would.
func _near(at: Vector3, r: float) -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	var rr := r + NEAR_SLACK
	if _who().size() <= 4:  # (a few players: asking each is quicker than looking in the squares)
		for p: MapPlayer in _who():
			var pp := p.global_position
			if absf(pp.x - at.x) <= rr and absf(pp.z - at.z) <= rr:
				out.append(p)
		return out
	var idx: Array = []
	for cz in range(floori((at.z - rr) / NEAR_CELL), floori((at.z + rr) / NEAR_CELL) + 1):
		for cx in range(floori((at.x - rr) / NEAR_CELL), floori((at.x + rr) / NEAR_CELL) + 1):
			var list: Variant = _pgrid.get(Vector2i(cx, cz))
			if list != null:
				idx.append_array(list)
	if idx.size() > 1:
		idx.sort()
	for i: int in idx:
		out.append(_grid_who[i])
	return out


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Is `p` standing on or at the thing?
func _at(p: MapPlayer, th: Dictionary, reach := TOUCH) -> bool:
	if p.bubble or p.out:
		return false
	return _flat(p.global_position, th.at) < reach and absf(p.global_position.y - MapPlayer.FEET - th.at.y) < 1.6


func _spun(th: Dictionary) -> bool:
	for p: MapPlayer in _who():
		if p.spin_t > 0.0 and _flat(p.global_position, th.at) < SPIN_REACH:
			return true
	return false


## Spun, or a player just pressed Grab at it (a power-up can take over the spin): levers and timer switches.
func _worked(th: Dictionary) -> bool:
	if _spun(th):
		return true
	for p: MapPlayer in _who():
		if p.input.just(InputFrame.GRAB) and p.carrier == null and _flat(p.global_position, th.at) < SPIN_REACH:
			return true
	return false


func _gone(th: Dictionary) -> void:
	if th.key != "" and str(th.type) != "seed":  # (a seed: Session.seed_finds)
		Session.map_taken[th.key] = true
	(th.node as Node3D).visible = false
	th.on = true


## One tick of everything. Switches first, so what they power reacts this tick.
const SWITCHES := {"plate": 1, "lever": 1, "pswitch": 1, "target": 1, "helper": 1, "blue_switch": 1}
const PICKS := {"heart": 1, "medal": 1, "secret_hat": 1, "seed": 1, "golden_sprout": 1, "scroll": 1}


func tick(dt: float) -> void:
	channels.clear()
	_tick_warping(dt)
	_pgrid.clear()  # (who's in each NEAR_CELL square this tick: a thing looks only at the squares within its reach)
	_grid_who = _who()
	for i in _grid_who.size():
		var pp: Vector3 = _grid_who[i].global_position
		var key := Vector2i(floori(pp.x / NEAR_CELL), floori(pp.z / NEAR_CELL))
		if not _pgrid.has(key):
			_pgrid[key] = []
		(_pgrid[key] as Array).append(i)
	_hot.clear()  # (the squares anyone could touch something in: a pickup anywhere else has nothing to ask)
	var r := TOUCH + NEAR_SLACK
	for p: MapPlayer in _grid_who:
		var at := p.global_position
		for cz in range(floori((at.z - r) / NEAR_CELL), floori((at.z + r) / NEAR_CELL) + 1):
			for cx in range(floori((at.x - r) / NEAR_CELL), floori((at.x + r) / NEAR_CELL) + 1):
				_hot[Vector2i(cx, cz)] = true
	for th in things:
		if float(th.cd) > 0.0:
			th.cd = maxf(float(th.cd) - dt, 0.0)
		if SWITCHES.has(th.type):
			_tick_switch(th, dt)
	for th in things:
		th.t = float(th.t) + dt
		if PICKS.has(th.type):  # (nobody near it: nothing to ask)
			var spot: Vector3 = th.at
			if th.on or not _hot.has(Vector2i(floori(spot.x / NEAR_CELL), floori(spot.z / NEAR_CELL))):
				continue
		_tick_thing(th, dt)


func _power(th: Dictionary) -> void:
	var channel := int(th.entity.get("channel", 1))
	if channel != 0:
		channels[channel] = true


## An arrow at `at` (reach `r`, MapWeapons): an archery target it reaches rings, powering its channel - for good
## with `latch` (the default), else for `time` seconds - as target.gd's on_arrow. True if one did (it sticks there).
func arrow_hit(at: Vector3, r: float) -> bool:
	for th in things:
		if str(th.type) != "target":
			continue
		var base: Vector3 = th.at
		if _flat(at, base) < r + TARGET_R and at.y > base.y - r and at.y < base.y + TARGET_TALL:
			var e: Dictionary = th.entity
			th.cd = 1e9 if bool(e.get("latch", true)) else maxf(float(e.get("time", 5.0)), 0.5)
			Sfx.play(&"switch", base, 1.2)
			return true
	return false


const TARGET_R := 0.55     # an archery target's face, round its post (map units)
const TARGET_TALL := 2.2   # ...up to this high off the ground


func _tick_switch(th: Dictionary, _dt: float) -> void:
	var e: Dictionary = th.entity
	match str(th.type):
		"plate":
			var weight := 0
			for p: MapPlayer in _who():
				weight += int(_at(p, th, PLATE_REACH))
			var need := mini(int(e.get("need", 2)), world.players.size())
			if weight >= need:
				if not th.on:
					Sfx.play(&"plate", th.at)
				th.on = true
			elif not bool(e.get("latch", false)):
				th.on = false
		"lever":
			if th.cd <= 0.0 and _worked(th):
				th.on = not th.on
				th.cd = 0.6
				Sfx.play(&"lever", th.at)
		"pswitch", "target":
			if th.cd <= 0.0 and (_worked(th) if th.type == "pswitch" else _spun(th)):
				th.cd = maxf(float(e.get("time", 10)), 0.5)
				Sfx.play(&"lever", th.at)
			th.on = th.cd > 0.0
		"helper":
			var near := 0
			var reach := maxf(float(e.get("radius", 3)), 1.0) * MapData.CELL
			for p: MapPlayer in _who():
				near += int(_flat(p.global_position, th.at) < reach)
			th.on = near >= mini(int(e.get("need", 4)), world.players.size())
		"blue_switch":
			_tick_blue_switch(th)
			return  # (it powers no channel: its blue coins are WorldMap's)
	if th.on:
		_power(th)


## A blue switch (CoinKinds): stepped on, spun or Grabbed, its set's blue coins turn real (WorldMap.blue_switch) for
## its `time` (th.cd counts it down, th.hold is 1 while it runs), ticking; time up, the ones left fade back. th.on:
## the whole set was taken in time (WorldMap): it stays down.
func _tick_blue_switch(th: Dictionary) -> void:
	if th.on or not world.has_method(&"blue_switch"):
		return
	var e: Dictionary = th.entity
	var s := int(e.get("set", 1))
	if float(th.hold) > 0.0:
		var sec := ceili(float(th.cd))
		if float(th.cd) > 0.0 and sec != int(th.get("sec", 0)):
			th.sec = sec
			Sfx.play(&"lens_tick", th.at, 1.0 if float(th.cd) > 3.0 else 1.4)
		world.hud.set_blue_timer(float(th.cd))
		if float(th.cd) <= 0.0:
			th.hold = 0.0
			th.cd = 1.5  # (a moment before it can go again: not straight back on under whoever stands there)
			world.blue_switch(s, false)
			Sfx.play(&"lever", th.at)
		return
	if float(th.cd) > 0.0:
		return
	var stepped := false
	for p: MapPlayer in _who():
		stepped = stepped or _at(p, th, PLATE_REACH)
	if (stepped or _worked(th)) and world.blue_switch(s, true):
		th.cd = maxf(float(e.get("time", CoinKinds.BLUE_TIME)), 1.0)
		th.hold = 1.0
		th.sec = ceili(float(th.cd))
		Sfx.play(&"lever", th.at)
		world.hud.set_blue_timer(float(th.cd))


func _tick_thing(th: Dictionary, dt: float) -> void:
	var node: Node3D = th.node
	var e: Dictionary = th.entity
	match str(th.type):
		"saw":
			if powered(int(e.get("channel", 0))):
				th.hold = float(th.hold) + dt * float(e.get("speed", 100)) * SPEED_SCALE
			th.at = (th.home as Vector3) + _along(th.path, th.hold)
			node.position = th.at + Vector3(0, 0.65, 0)
			_hurts(th, TOUCH)
		"firebar":
			var a := deg_to_rad(float(th.t) * float(e.get("speed", 90)))
			for i in (th.balls as Array).size():
				var at: Vector3 = (th.home as Vector3) + Vector3(DetMath.cos(a), 0.0, DetMath.sin(a)) * FIRE_STEP * i + Vector3(0, 0.7, 0)
				(th.balls[i] as Sprite3D).position = at
				for p: MapPlayer in _who():
					if p.global_position.distance_to(at) < 0.75:
						world.hurt_player(p, at)
		"cannon":
			if th.cd <= 0.0:
				th.cd = maxf(float(e.get("period", 3.0)), 0.5)
				var p: MapPlayer = _nearest(th, CANNON_RANGE)
				if p != null:
					world.enemies.fire(th.at + Vector3(0, 0.7, 0), p.global_position, "rock")
		"mover":
			if powered(int(e.get("channel", 0))):
				th.hold = float(th.hold) + dt * float(e.get("speed", 100)) * SPEED_SCALE
			var was: Vector3 = th.at
			th.at = (th.home as Vector3) + _along(th.path, th.hold)
			(th.body as Node3D).position = th.at + Vector3(0, 0.2, 0)
			_carry(th, was)
		"falling":
			_tick_falling(th, dt)
		"ladder":
			for p: MapPlayer in _who():
				if p.ladder.is_empty() and not p.bubble and not p.out and p.carrier == null and p.mount == "" \
						and p.wish.dot(th.toward) > 0.5 and _flat(p.global_position, th.at) < LADDER_REACH \
						and p.global_position.y - MapPlayer.FEET > (th.at as Vector3).y - 0.4 \
						and p.global_position.y - MapPlayer.FEET < float(th.top_y) - 0.2:
					p.ladder = {"at": th.at, "toward": th.toward, "top_y": th.top_y, "base_y": (th.at as Vector3).y}
					p.velocity = Vector3.ZERO
		"spike_trap":
			var up := SpikeTrapRule.state_at(float(th.t), float(e.get("period", 0.0)), float(e.get("up", 1.2)), float(e.get("offset", 0.0)))
			th.on = up == 2
			if up == 2:
				var half := clampi(int(e.get("w", 1)), 1, 16) * MapData.CELL * 0.5
				for p: MapPlayer in _who():
					var feet := p.global_position.y - MapPlayer.FEET
					if not p.bubble and not p.out and absf(p.global_position.x - th.at.x) < half - 0.1 							and absf(p.global_position.z - th.at.z) < MapData.CELL * 0.45 and feet - th.at.y < 0.45 and feet - th.at.y > -0.3:
						world.hurt_player(p, th.at + Vector3(0, -1, 0))
		"gate":
			var open: bool = powered(int(e.get("channel", 1))) != bool(e.get("invert", false))
			(th.body as Node3D).visible = not open
			(th.shape as CollisionShape3D).disabled = open
		"quake_block":
			if th.on:
				return
			var pounds := 0
			for p: MapPlayer in _who():
				pounds += int(p.pound_impact_t > 0.0 and _flat(p.global_position, th.at) < 2.5)
			if pounds >= mini(int(e.get("need", 2)), world.players.size()):
				th.on = true
				(th.body as Node3D).visible = false
				(th.shape as CollisionShape3D).disabled = true
				Sfx.play(&"boom", th.at)
		"heart", "medal", "secret_hat", "seed", "golden_sprout", "scroll":
			var spot: Vector3 = th.at
			if not th.on and _hot.has(Vector2i(floori(spot.x / NEAR_CELL), floori(spot.z / NEAR_CELL))):
				for p: MapPlayer in _near(spot, TOUCH):
					if _at(p, th):
						var gets = BotBrain.finder(p.who(), world, BotBrain.leaves_on(p.who(), world))  # (a bot leaves it for the people)
						if gets != null:
							_take(th, gets)
							break
		"item_box":
			node.visible = th.cd <= 0.0
			if world.get(&"game") == null:
				item_picture(th)
			node.position.y = (th.at as Vector3).y + 0.65 + DetMath.sin(float(th.t) * 3.0 + float(th.at.x)) * 0.07  # (a bob, for show)
			if th.cd <= 0.0:
				for p: MapPlayer in _near(th.at, TOUCH):
					var gets = BotBrain.finder(p.who(), world, BotBrain.leaves_power_on(p.who(), world)) if _at(p, th) else null
					if gets != null:
						p = gets
						th.cd = ITEM_BACK
						var kind := item_kind(th)  # (the one it shows: MapProps' model of it)
						th.hold = float(th.hold) + 1.0  # (it comes back as the next one)
						if world.get(&"game") != null:  # (a party game: the 2D Battle box's whole pool, star and all)
							th.hold = float(th.hold) + 1.0
							var pool: Array[String] = ITEM_BOX.POOL
							kind = pool[absi(hash(Vector2i(int(th.hold) * 104729 + int(th.at.x * 16.0) * 7919, world.tick))) % pool.size()]
						Session.queue_power(p.slot, kind)
						if kind == "star":
							p.give_star()  # (another star: its time starts over)
						if p.set_powers(Session.map_powers_for(p.slot)):  # (set here, so the island's own check sees no change: tell the HUD)
							var hud: Variant = world.get(&"hud")
							if hud != null and (hud as Object).has_method(&"refresh_roster_card"):
								hud.refresh_roster_card(p.slot, p.powers)
						Sfx.play(&"powerup", th.at)
						Achievements.add("powerups")
						break
		"checkpoint":
			for p: MapPlayer in _near(th.at, TOUCH):
				if _at(p, th) and not th.on:
					th.on = true
					world.checkpoints.append(th.at)
					Sfx.play(&"checkpoint", th.at)
					var ch: Variant = world.get(&"hud")
					if ch != null:
						(ch as Hud).flash("Checkpoint!  " + Scripture.blessing(), 1.6, Art.icon("checkpoint"))
		"goal", "goal_interact":
			for p: MapPlayer in _near(th.at, TOUCH * 1.3):
				var there := _at(p, th, TOUCH * 1.3)
				if there and (th.type == "goal" or p.input.just(InputFrame.GRAB)) and not th.on:
					var game: MapGame = world.get("game")
					if game == null and BotBrain.leaves_goal(p, world):
						continue  # (it's the people who finish a level: a bot that lands on the goal doesn't end it for them)
					th.on = game == null or game.mode != "race"  # (a race's finish line takes everyone)
					world.reach_goal(p.who())
		"warp":
			_tick_warp(th)
		"sign", "guide":
			(th.label as Node3D).visible = _nearest(th, TALK_REACH) != null
		"captive":
			if th.on:
				return
			var breaker := _breaker(th)
			if breaker != null or (int(e.get("channel", 0)) != 0 and powered(int(e.get("channel", 0)))):
				_gone(th)
				Sfx.play(&"crumble", th.at, 1.2)
				Vfx.spawn("poof", (th.at as Vector3) + Vector3(0, 0.5, 0))
				Vfx.spawn("hit_star", (th.at as Vector3) + Vector3(0, 0.6, 0))
				Sfx.play(&"secret", th.at)
				var by := breaker if breaker != null else _nearest(th, 1000.0)
				if _level() != null:  # (a level's 3D part: rescued for the level, into the nearest one's parade)
					var cell := map.cell_of(th.at)
					var v := int(e.get("sprout", -1))
					if v < 0 or v >= Followers.CAGE_VARIANTS:
						v = posmod(cell.x * 7 + cell.y * 3, Followers.CAGE_VARIANTS)
					_tell(_level().section_got("captive", v, by.slot if by != null else 0), Hud.pet_icon(v))
					_pet_get(by, v, th, false)
				else:
					Achievements.add("sprouts")
					_free_pet(th, by)


## Who broke a cage open this tick: a spin by it, Grab at it, a ground pound landing by it, or jumping into it.
func _breaker(th: Dictionary) -> MapPlayer:
	for p: MapPlayer in _near(th.at, maxf(SPIN_REACH * 1.2, TOUCH * 1.3)):
		if p.bubble or p.out:
			continue
		var d := _flat(p.global_position, th.at)
		if d < SPIN_REACH and (p.spin_t > 0.0 or (p.input.just(InputFrame.GRAB) and p.carrier == null)):
			return p.who()
		if d < SPIN_REACH * 1.2 and p.pound_impact_t > 0.0:
			return p.who()
		if d < TOUCH * 1.3 and not p.grounded() and p.velocity.y > 0.5 and p.carrier == null:  # (jumped up into it)
			return p.who()
	return null


## Everyone playing who isn't a bot.
func _humans() -> Array:
	var out := []
	for q: MapPlayer in world.players:
		if not BotBrain.is_bot(int(world._devices.get(q.slot, 0))):
			out.append(q.slot)
	return out


## An island's cage broken: everyone playing has met its pet (there's only the one cage), and it follows `p` if
## their line has room.
func _free_pet(th: Dictionary, p: MapPlayer) -> void:
	if p == null:
		return
	var v := MapProps.captive_variant(th.entity, map.cell_of(th.at))
	var met := Session.find_for_all("pets", v, _humans())
	if not met:
		PetGrowth.again(p.slot, v)
	var line: Array = (Session.parade.get(p.slot, []) as Array).duplicate()
	var joins := not line.has(v) and line.size() < Followers.MAX_PER_PLAYER
	if joins:
		line.append(v)
		Session.parade[p.slot] = line
		Session.set_pets_on(p.slot, line)
	var pet_name := Followers.NAMES[v] if v < Followers.NAMES.size() else "a new pet"
	_tell(("%s met %s!" % ["Everyone" if _humans().size() > 1 else Session.tag_of(p.slot), pet_name]) if met else "Freed %s!" % pet_name, Hud.pet_icon(v))
	_pet_get(p, v, th, joins)


## The freed pet's show (CrownGet.start_pet_3d, presentation): its finder cheers while it bounces out, flies up over
## their head and hops down beside them - joining their line then, if it does.
func _pet_get(p: MapPlayer, v: int, th: Dictionary, joins: bool) -> void:
	if p == null:
		return
	p.cheer_t = MapPlayer.CHEER_TIME
	var fl: Variant = world.get(&"followers")
	var done := Callable()
	if joins and fl != null:
		done = func() -> void:
			if is_instance_valid(p) and is_instance_valid(fl):
				(fl as MapFollowers).rebuild(p)
				var hud: Variant = world.get(&"hud")
				if hud != null and (hud as Object).has_method(&"refresh_roster_card"):
					hud.refresh_roster_card(p.slot)
	CrownGet.start_pet_3d(world, p, v, (th.at as Vector3) + Vector3(0, 0.1, 0), MapPlayer.CHEER_TIME + 0.5, done)


func _nearest(th: Dictionary, reach: float) -> MapPlayer:
	var best: MapPlayer = null
	var best_d := reach
	for p: MapPlayer in (_near(th.at, reach) if reach < 20.0 else _who()):
		if p.bubble or p.out:
			continue
		var d := _flat(p.global_position, th.at)
		if d < best_d:
			best_d = d
			best = p
	return best


func _hurts(th: Dictionary, reach: float) -> void:
	for p: MapPlayer in _near(th.at, reach):
		if _at(p, th, reach):
			world.hurt_player(p, th.at)


func _tick_falling(th: Dictionary, dt: float) -> void:
	var body: Node3D = th.body
	if float(th.hold) > 0.0:  # going down
		th.hold = float(th.hold) + dt
		if float(th.hold) > FALL_WAIT:
			th.at = (th.at as Vector3) + Vector3.DOWN * FALL_SPEED * dt
		if float(th.hold) > FALL_BACK:
			th.hold = 0.0
			th.at = th.home
	else:
		for p: MapPlayer in _who():
			var w := maxf(float(th.entity.get("w", 3)), 1.0) * MapData.CELL * 0.5
			if absf(p.global_position.x - th.home.x) < w and absf(p.global_position.z - th.home.z) < MapData.CELL * 0.5 \
					and absf(p.global_position.y - MapPlayer.FEET - th.home.y - 0.4) < 0.3:
				th.hold = dt
	body.position = th.at + Vector3(0, 0.2, 0)


func _tick_warp(th: Dictionary) -> void:
	var to := str(th.entity.get("to", ""))
	if to == "" or th.cd > 0.0:
		return
	var swim := bool(th.entity.get("swim", false))  # (a cave's mouth: swum into, not crouched on - MapCave)
	var reach := float(th.entity.get("reach", WARP_REACH))
	for p: MapPlayer in _near(th.at, reach):
		if p.twin_of != null or p.carrier != null or _warping.has(p):  # (copies follow their player through; a stack goes as one, by its bottom)
			continue
		if _at(p, th, reach) and (p.in_water if swim else p.grounded() and p.input.is_held(InputFrame.CROUCH)):
			for o in things:
				if o.type == "warp" and str(o.entity.get("id", "")) == to:
					th.cd = WARP_WAIT
					o.cd = WARP_WAIT
					var land: Variant = o.entity.get("land")  # (where it puts you down, from it: beside it, not on it)
					var off := Vector3(float(land[0]), float(land[1]), float(land[2])) if land is Array and (land as Array).size() == 3 \
						else Vector3(0, 1.2, 0)
					_warping[p] = {"to": (o.at as Vector3) + off, "t": 0.0, "landed": false}
					p.warp_t = 0.2
					p.velocity = Vector3.ZERO
					var feet := p.global_position - Vector3(0, MapPlayer.FEET, 0)  # (fast travel's beam, for one)
					MapBeam.spawn(world, feet, true, Session.look_color(Session.color_index_of(p.slot)))
					Vfx.spawn("warp", p.global_position, p.color)
					Sfx.play(&"dismount", p.global_position)
					return


## Warping off a pad, as fast travel beams everyone (WorldMap's BEAM_ times): up and out in a beam, a moment
## in the light, down in a beam at the other pad. A stack goes with its bottom, one after another from the feet up, and
## comes down still stacked (whoever there's no room for on top comes down beside it).
var _warping := {}  # MapPlayer -> {to, t, landed}
const WARP_EACH := 0.08   # each one up the stack: this much later...
const WARP_EXTRA := 0.5   # ...and the last no later than this
const WARP_UP := 0.2     # (world_map.gd BEAM_UP_TIME, BEAM_FLY_TIME, BEAM_DOWN_TIME)
const WARP_FLY := 0.55
const WARP_DOWN := 0.35


func _tick_warping(dt: float) -> void:
	for p in _warping.keys():
		if not is_instance_valid(p):
			_warping.erase(p)
			continue
		var w: Dictionary = _warping[p]
		w.t = float(w.t) + dt
		p.warp_t = 0.2
		p.velocity = Vector3.ZERO
		var riders := MapStacking.tower_above(p)
		var later := minf(WARP_EACH, WARP_EXTRA / maxf(riders.size(), 1))
		var all := later * riders.size()
		for r in riders:
			r.warp_t = 0.2
			r.sync_wait.fill(0)  # (a leap off pressed just before: not out of the beam)
		var up := WARP_UP
		var fly := WARP_FLY
		var down := WARP_DOWN
		if not bool(w.landed):
			p.beam_k = clampf(float(w.t) / up, 0.0, 1.0)
			for i in riders.size():
				riders[i].beam_k = clampf((float(w.t) - later * (i + 1)) / up, 0.0, 1.0)
			if float(w.t) >= up + all:
				w.landed = true
				w.t = 0.0
				p.global_position = w.to
				p.last_safe = p.global_position
				_land_stack(p)
				p.coyote_t = 0.0
				p.buffer_t = 0.0
				MapBeam.spawn(world, p.global_position - Vector3(0, MapPlayer.FEET, 0), false,
					Session.look_color(Session.color_index_of(p.slot)))
				Vfx.spawn("warp", p.global_position, p.color)
				Sfx.play(&"pipe", p.global_position)
		else:
			p.beam_k = 1.0 - clampf((float(w.t) - fly) / down, 0.0, 1.0)
			for i in riders.size():
				riders[i].beam_k = 1.0 - clampf((float(w.t) - fly - later * (i + 1)) / down, 0.0, 1.0)
			if float(w.t) >= fly + down + all:
				p.beam_k = 0.0
				p.warp_t = 0.0
				for r in riders:
					r.beam_k = 0.0
					r.warp_t = 0.0
				_warping.erase(p)


## Whoever's on `p`'s head comes down there with them; those there's no room for on top land beside it, each in a clear spot.
func _land_stack(p: MapPlayer) -> void:
	if p.carried == null:
		return
	var off: Array[MapPlayer] = world._fit_stack(p, p.global_position)
	var at := p.global_position
	for r in MapStacking.tower_above(p):
		at += p.ground_up * MapStacking.HEAD_OFFSET
		r.global_position = at
		r.last_safe = p.global_position
	var k := 0
	for r in off:
		var spot := p.global_position
		while k < BotBrain.WARP_ROUND.size():
			var o: Vector2 = BotBrain.WARP_ROUND[k]
			k += 1
			if world.collide.clear_at(spot.x + o.x, spot.y - MapPlayer.FEET, spot.z + o.y, MapPlayer.BODY_HEIGHT):
				spot += Vector3(o.x, 0.0, o.y)
				break
		r.global_position = spot
		r.last_safe = spot
		_warping[r] = {"to": spot, "t": 0.0, "landed": true}


## The level this is a 3D part of (World), or null out on an island.
func _level() -> Node:
	var s: Variant = world.get("section")
	return (s as Dictionary).get("world") if s is Dictionary and not (s as Dictionary).is_empty() else null


func _tell(text: String, icon: Texture2D) -> void:
	if text != "":
		world.hud.flash(text, 1.8, icon, Hud.GOOD)


## A crown found: its finder holds it up overhead a moment (their cheer_t: the game holds them still), the light
## bursting behind it (CrownGet: presentation).
func _crown_get(p: MapPlayer, hat: int, th: Dictionary) -> void:
	if hat < 0:
		return
	p.cheer_t = MapPlayer.CHEER_TIME
	CrownGet.start_3d(world, p, hat, (th.at as Vector3) + Vector3(0, 0.65, 0), MapPlayer.CHEER_TIME)


## A verse scroll found, in a level's 3D part (the level's own count) or on an island of your own: held up overhead, its
## verse read out. (The islands' own six are MapFaith's: one placed by hand there keeps a place of its own after them.)
func _scroll_get(p: MapPlayer, th: Dictionary, lw: Node) -> void:
	var n := clampi(int(th.entity.get("n", 1)), 1, 8)
	var said: Array[String] = []
	if lw != null:
		said = lw.scroll_got(n, p.slot)
	else:
		var v := MapFaith.level_verse(map.path, n)
		if map.path != "":
			Session.faith_add_scroll(map.path, 7 + n)
		said = ["A verse scroll!\n" + Scripture.line(v), MapFaith.verse_aloud(v)]
	var verse := MapFaith.level_place(str(lw.get(&"level_key")) if lw != null else map.path, n)  # (its stamp's colour)
	Sfx.play(&"medal", th.at)
	Vfx.spawn("sparkle", th.at, -1, {scale = 1.4})
	p.cheer_t = MapPlayer.CHEER_TIME
	CrownGet.start_item_3d(world, p, MapFaith.scroll_model(verse), (th.at as Vector3) + Vector3(0, 0.65, 0), MapPlayer.CHEER_TIME)
	world.hud.flash_read(said[0], said[1], 5.0, VerseWax.icon(verse), Color(1.0, 0.85, 0.4))


## Which island (Session.WORLDS) this map is: -1 for one of your own.
func _island() -> int:
	var m: Variant = world.get(&"map")
	if m == null:
		return -1
	return Session.island_of_map(str(m.get(&"path")), str(m.get(&"name")))


## A seed picked up (`sheet`: its kind's), as a green coin is: its world's own sound, a sparkle and a word of it.
func _seed_show(th: Dictionary, sheet: String, text: String) -> void:
	Sfx.play(StringName(sheet), th.at)
	Vfx.spawn("sparkle", th.at, -1, {scale = 1.1})
	world.hud.flash(text, 1.6, Art.icon(sheet) if Art.has_sprite(sheet) else null, Hud.GOOD)


## Which seed a seed thing is (MapBuilder's pick: its island's kind).
static func seed_kind(th: Dictionary) -> String:
	var node: Variant = th.get("node")
	if node is Node and (node as Node).has_meta(&"seed_kind"):
		return str((node as Node).get_meta(&"seed_kind"))
	return str(Session.SEED_KINDS[0])


## Which of its place's seeds it is (MapBuilder's numbering).
static func seed_n(th: Dictionary) -> int:
	var node: Variant = th.get("node")
	return int((node as Node).get_meta(&"seed_n", 1)) if node is Node else 1


func _take(th: Dictionary, p: MapPlayer) -> void:
	_gone(th)
	var lw := _level()
	if str(th.type) == "scroll":
		_scroll_get(p, th, lw)
		return
	if lw != null and str(th.type) in ["medal", "seed", "golden_sprout"]:  # a level's 3D part: the level's finds
		var n := int(th.entity.get("n", 1))
		match str(th.type):
			"medal":
				Sfx.play(&"medal", th.at)
				_tell(lw.section_got("medal", n, p.slot), Art.crown_icon(clampi(n, 1, 3)))
				_crown_get(p, Hats.index_of("crown_" + Session.CROWN_TIERS[clampi(n, 1, 3) - 1]), th)
			"seed":
				_seed_show(th, Session.seed_sheet(lw.level_key), lw.section_got("seed", seed_n(th), p.slot))
			"golden_sprout":
				Sfx.play(&"star", th.at)
				var w := int(th.entity.get("world", maxi(Session.world_index_of(lw.level_key), 0)))
				_tell(lw.section_got("golden", w, p.slot), Hud.pet_icon(Followers.hidden_of_world(w)))
		return
	match str(th.type):
		"seed":  # out on an island: one more of that island's seeds (what its shop takes), for good
			Session.add_seed(str(world.call(&"green_place")), seed_n(th))
			_seed_show(th, "seed_" + seed_kind(th), Session.seed_words(_island(), int(world.call(&"seed_found")), int(world.get("_seeds_total"))))
		"golden_sprout":  # (out on an island: a few coins)
			Session.add_coins(p.slot, MEDAL_COINS)
			Session.save_economy()
			Sfx.play(&"coin", th.at)
		"heart":
			Session.lives[p.slot] = Session.lives_of(p.slot) + HEART_LIVES
			Sfx.play(&"one_up", th.at)
			# held up overhead while they cheer, then into them, as a crown or a seed; and up in the notes who found it
			p.cheer_t = MapPlayer.CHEER_TIME
			CrownGet.start_item_3d(world, p, Rainbow.heart(), (th.at as Vector3) + Vector3(0, 0.65, 0), MapPlayer.CHEER_TIME)
			_tell("%s found a Heart!  +%d life" % [Session.tag_of(p.slot), HEART_LIVES], Art.icon("power_1up"))
		"medal":  # an island's own crown: one more for the save's count, like a level's
			var tier := clampi(int(th.entity.get("n", 1)), 1, 3)
			if th.key != "":
				Session.add_island_crown(str(th.key), tier)
			Sfx.play(&"medal", th.at)
			world.hud.flash("%s crown!" % World.CROWN_NAMES[tier - 1], 1.8, Art.crown_icon(tier), Hud.GOOD)
			var lbl: Variant = world.get(&"_crown_label")
			if lbl is Label and is_instance_valid(lbl):
				(lbl as Label).text = "%d" % Session.crowns_total()
			_crown_get(p, Hats.index_of("crown_" + Session.CROWN_TIERS[tier - 1]), th)
		"secret_hat":
			var hat := str(th.entity.get("hat", "duck"))
			if hat.begins_with("crown_") and Hats.index_of(hat) >= 0:  # a world's own crown: for everyone playing
				Session.find_for_all("hats", hat, _humans())
				world.hud.flash("You found the %s! (a hat to wear)" % Hats.name_of(Hats.index_of(hat)), 2.6, Hats.texture(Hats.index_of(hat)), Color(1.0, 0.85, 0.3))
				Sfx.play(&"secret", th.at)
				_crown_get(p, Hats.index_of(hat), th)
				return
			if Hats.index_of(hat) >= 0 and Session.find_for_all("hats", hat, _humans()):  # (for everyone: there's only the one)
				Achievements.add("secrets")
			else:
				Session.add_coins(p.slot, SECRET_COINS)
			Session.save_economy()
			Sfx.play(&"secret", th.at)
