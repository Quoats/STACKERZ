class_name PetDigs extends RefCounted

## Buried treasure: a few spots in every level and on every island, somewhere new each day, that only a pet with a good nose
## finds (PetGrowth's "sniff"). It leads you there (Followers._sniff, MapFollowers._sniff); crouch by it and the two of you
## dig it up: coins for you, treats for everyone's pets, and what your sniffer learns from it.
## Simulation: where they are comes from the day (Goals.day, the host's) and the place, digging from where players are
## and what they press, so it's the same on every machine. Dug ones are kept in Session.map_taken till the next day.

const DIG_TIME := 0.9
const XP := 40              # what the sniffer learns from a find
const REACH_2D := 70.0      # px
const REACH_3D := 1.9       # map units
const ISLAND_SPOTS := 7
const CHANCE := [["coins", 50], ["treat", 82], ["treats", 95], ["hoard", 100]]  # of a hundred

var host: Node              # the World or the WorldMap
var path := ""
var spots: Array[Dictionary] = []  # {at: Vector2 or Vector3 (on the ground), done, t}
var views: Array = []       # a mound for each (presentation), made when a nose first finds it
var _flat := true


func _init(p_host: Node, p_path: String) -> void:
	host = p_host
	path = p_path


## The day's spots in a 2D level: under its coins (so you can get there), on ground that's flat either side.
static func in_level(world: World, key: String) -> PetDigs:
	var d := PetDigs.new(world, key)
	var level := world.level
	if key == "" or level == null or not level.minigame.is_empty():
		return d
	var fits: Array[Vector2i] = []
	var seen := {}
	for e: Dictionary in level.entity_defs:
		if str(e.get("type", "")) in ["coin", "red_coin", "checkpoint"] and e.has("x"):
			_drop(level, Vector2i(int(e.x), int(e.y)), fits, seen)
	for c: Vector2i in level.cells_with("o"):
		_drop(level, c, fits, seen)
	d._pick(fits.map(func(c: Vector2i) -> Vector2: return Vector2((c.x + 0.5) * Level.TILE, c.y * Level.TILE)),
		clampi(level.width / 45, 2, 5), 9.0 * Level.TILE)
	return d


static func _drop(level: Level, from: Vector2i, fits: Array[Vector2i], seen: Dictionary) -> void:
	for y in range(from.y, mini(from.y + 5, level.height)):
		if level.ch_str(from.x, y) == "." or level.ch_str(from.x, y) == "o":
			continue
		var c := Vector2i(from.x, y)
		if seen.has(c) or c.x < 8:
			return
		seen[c] = true
		for x in range(-1, 2):
			if not level.ch_str(c.x + x, y) in ["#", "%"] or not level.ch_str(c.x + x, y - 1) in [".", "o"] or not level.ch_str(c.x + x, y - 2) in [".", "o"]:
				return
		for e: Dictionary in level.entity_defs:  # (never under a spike, a spring or a sign)
			if e.has("x") and absi(int(e.x) - c.x) <= 1 and absi(int(e.y) - y) <= 2 and not str(e.get("type", "")) in ["coin", "red_coin"]:
				return
		fits.append(c)
		return


## ...and on an island: open, level ground a walk from one of its places (MapVisitors.spot finds them).
static func on_island(map: Node, visitors: MapVisitors, key: String) -> PetDigs:
	var d := PetDigs.new(map, key)
	d._flat = false
	var fits: Array = []
	for i in 60:
		var at := visitors.spot(100 + i, 400)
		if at != Vector3.INF and fits.all(func(o: Vector3) -> bool: return o.distance_to(at) >= 12.0):
			fits.append(at)
			if fits.size() >= ISLAND_SPOTS:
				break
	d._pick(fits, ISLAND_SPOTS, 12.0)
	return d


## `n` of `fits`, by the day, no two closer than `apart`.
func _pick(fits: Array, n: int, apart: float) -> void:
	var gone := _dug()
	var h := absi(("digs|%s|%s" % [Goals.day, path]).hash())
	while spots.size() < n and not fits.is_empty():
		h = (h * 1103515245 + 12345) & 0x7fffffff
		var at: Variant = fits.pop_at((h >> 8) % fits.size())
		if spots.all(func(s: Dictionary) -> bool: return s.at.distance_to(at) >= apart):
			spots.append({at = at, done = gone & (1 << spots.size()) != 0, t = 0.0})
			views.append(null)


func _dug() -> int:
	var was := str(Session.map_taken.get("dug|" + path, ""))
	return int(was.get_slice("|", 1)) if was.contains("|") and was.get_slice("|", 0) == Goals.day else 0


func left() -> int:
	return spots.filter(func(s: Dictionary) -> bool: return not s.done).size()


## The nearest one still buried within `reach` of `at` (null: none).
func nearest(at: Variant, reach: float) -> Variant:
	var best: Variant = null
	for s in spots:
		if not s.done and s.at.distance_to(at) < reach:
			reach = s.at.distance_to(at)
			best = s.at
	return best


func tick(dt: float) -> void:
	for i in spots.size():
		var s := spots[i]
		if s.done:
			continue
		var by: Node = null
		for p in host.players:
			if int(p.pet_sniff) > 0 and _digging(p, s.at):
				by = p
				break
		if by == null:
			s.t = maxf(float(s.t) - dt, 0.0)
			continue
		var was := float(s.t)
		s.t = was + dt
		if int(was / 0.15) != int(float(s.t) / 0.15):
			_dirt(s.at)
		if float(s.t) >= DIG_TIME:
			_found(i, by)


func _digging(p: Node, at: Variant) -> bool:
	if _flat:
		var q := p as Player
		return q.mode == Player.Mode.CROUCH and q.grounded and not q.dead and absf(q.velocity.x) < 20.0 and q.carrier == null \
			and (q.position + Vector2(0, Tuning.FEET_Y)).distance_to(at) < REACH_2D
	var m := p as MapPlayer
	return m.mode == MapPlayer.Mode.CROUCH and m.grounded() and not m.out and not m.bubble and m.carrier == null \
		and (m.global_position - Vector3(0, MapPlayer.FEET, 0)).distance_to(at) < REACH_3D


func _found(i: int, by: Node) -> void:
	var s := spots[i]
	s.done = true
	Session.map_taken["dug|" + path] = "%s|%d" % [Goals.day, _dug() | (1 << i)]
	var h := absi(("%s|%s|%d" % [Goals.day, path, i]).hash())
	var roll := h % 100
	var what: String = CHANCE.filter(func(c: Array) -> bool: return roll < int(c[1]))[0][0]
	var coins := 10 + h / 100 % 11
	var treats := 0
	match what:
		"treat":
			treats = 1
		"treats":
			treats = 2
		"hoard":
			coins = 75
			treats = 3
	var nose := PetGrowth.sniffer_of(int(by.slot))
	Session.add_coins(int(by.slot), coins)
	if treats > 0:
		PetGrowth.treat_all(treats)
	PetGrowth.teach(int(by.slot), nose, XP)
	Achievements.add("digs")
	Session.save_economy_soon()
	var words := "%d coins" % coins
	if treats > 0:
		words += " and %s for everyone" % ("a treat" if treats == 1 else "%d treats" % treats)
	var who: String = Followers.NAMES[nose] if nose >= 0 else "Your pet"
	host.hud.flash("%s %s: %s!" % [who, "dug up a whole hoard" if what == "hoard" else "dug it up", words], 3.0,
		Hud.pet_icon(nose) if nose >= 0 else Hud.coin_icon(), Hud.GOOD)
	Sfx.play(&"secret" if what == "hoard" else &"item_appear", s.at)
	var up: Variant = s.at + (Vector2(0, -36) if _flat else Vector3(0, 0.8, 0))
	Vfx.spawn("firework_a" if what == "hoard" else "sparkle_pop", up)
	Vfx.spawn("sparkle", up, -1, {scale = 1.2})
	if views[i] != null and is_instance_valid(views[i]):
		(views[i] as Node).queue_free()
	views[i] = null


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array()
	for s in spots:
		v.append(-1.0 if s.done else float(s.t))
	return v


# --- How they look (presentation only) ---------------------------------------------------

func _dirt(at: Variant) -> void:
	Vfx.spawn("dust_run", at + (Vector2(0, -8) if _flat else Vector3(0, 0.1, 0)), -1, {scale = 0.9})
	Sfx.play(&"land", at, 1.7)


## Every so often while a sniffer's out (the followers' _sniff): the mounds it can smell from here show themselves.
func show_near(at: Variant, reach: float) -> void:
	for i in spots.size():
		if not spots[i].done and views[i] == null and spots[i].at.distance_to(at) < reach:
			var v: Node = Mound2D.new() if _flat else _mound()
			v.position = spots[i].at
			if _flat:
				host.followers.get_parent().add_child(v)
				host.followers.get_parent().move_child(v, 0)
			else:
				host.add_child(v)
			views[i] = v


class Mound2D extends Node2D:
	var _t := 0.0

	func _init() -> void:
		name = "DigSpot"
		z_index = -1

	func _process(delta: float) -> void:
		_t += delta
		scale = Vector2.ONE * minf(_t * 4.0, 1.0) * Vector2(1.0, 1.0 + 0.05 * sin(_t * 5.0))

	func _draw() -> void:
		var heap := PackedVector2Array()
		for i in 17:
			var a := PI + PI * i / 16.0
			heap.append(Vector2(cos(a) * 30.0, sin(a) * (15.0 + 2.5 * sin(i * 2.1)) + 3.0))
		draw_polyline(heap, Color("#1f1420"), 5.0, true)
		draw_colored_polygon(heap, Color("#9a683c"))
		for p: Vector3 in [Vector3(-16, -4, 3.5), Vector3(13, -5, 4.0), Vector3(3, -1, 3.0), Vector3(-5, -9, 2.6), Vector3(20, 0, 2.4)]:
			draw_circle(Vector2(p.x, p.y), p.z, Color("#7a4e2a"), true, -1.0, true)
			draw_circle(Vector2(p.x - 1, p.y - 1), p.z * 0.5, Color("#c08a54"), true, -1.0, true)
		for pair: Array in [[Color("#1f1420"), 7.5], [Color("#e8483a"), 4.5]]:  # (X marks the spot)
			draw_line(Vector2(-8, -29), Vector2(8, -15), pair[0], pair[1], true)
			draw_line(Vector2(8, -29), Vector2(-8, -15), pair[0], pair[1], true)


static func _mound() -> Node3D:
	var n := Node3D.new()
	n.name = "DigSpot"
	var earth := BossModel.material(Color("#9a683c"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#5a3618"), "pattern": 1, "cell": 4.0, "amount": 0.7})
	var red := BossModel.material(Color("#e8483a"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#a82a24"), "pattern": 1, "cell": 3.0})
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 16
	ball.rings = 8
	for b: Array in [[Vector3(0, 0, 0), Vector3(1.3, 0.62, 1.2)], [Vector3(0.42, 0, 0.3), Vector3(0.5, 0.36, 0.5)], [Vector3(-0.46, 0, 0.22), Vector3(0.44, 0.3, 0.42)],
			[Vector3(-0.2, 0, -0.5), Vector3(0.46, 0.34, 0.4)]]:
		var m := MeshInstance3D.new()
		m.mesh = ball
		m.material_override = earth
		m.position = b[0]
		m.scale = b[1]
		n.add_child(m)
	var plank := BoxMesh.new()
	plank.size = Vector3(0.13, 0.62, 0.07)
	for side: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		m.mesh = plank
		m.material_override = red
		m.position = Vector3(0, 0.56, 0.12)
		m.rotation.z = side * PI * 0.25
		n.add_child(m)
	return n
