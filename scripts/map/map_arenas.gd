class_name MapArenas extends RefCounted

## A boss arena on the 3D map (Catalog "arena", placed in the World Editor): a box of w x h cells centred on
## its cell, for the boss standing in it. When someone walks in while that boss lives, walls of light rise
## round it, anyone still outside is pulled in, and the boss's intro plays as in its level (World.BOSS_INFO:
## the banner with its name and title, its own theme, a roar), everyone held still and the boss frozen.
## Then the fight, the boss kept inside the walls (MapBosses: its patterns sized to the arena). Beaten, the
## walls sink and the map's music comes back. Simulation: it closes on the same tick on every machine.

const INTRO := 2.8          # (a level's Tuning.BOSS_INTRO)
const INTRO_SKIP := 0.8     # Jump skips it after this long
const WALL_H := 6.0         # too tall to jump out of
const WALL_T := 0.5
const PULL_IN := 1.6        # players pulled in land this far inside the wall
const DEFAULT_W := 12       # a map arena's size in cells when its w / h are a level's (too big for a map)
const DEFAULT_H := 10

enum { OPEN, SHUT, DONE }

var world: Node        # the WorldMap
var map: MapData
var enemies: MapEnemies
var list: Array[Dictionary] = []   # {rect (world x / z), state, boss: Foe, walls: Node3D, bodies}
var intro_t := 0.0
var _intro_boss: MapEnemies.Foe = null


func _init(p_world: Node, p_map: MapData, built: Array, p_enemies: MapEnemies) -> void:
	world = p_world
	map = p_map
	enemies = p_enemies
	for b: Dictionary in built:
		var e: Dictionary = b.entity
		var c: Vector2i = b.cell
		var rect := rect_of(e, c)
		var boss: MapEnemies.Foe = null
		for f in enemies.foes:
			if f.ai == MapEnemies.AI.BOSS and f.alive and boss == null and rect.has_point(Vector2(f.home.x, f.home.z)):
				boss = f
		if boss != null:
			boss.arena = rect
		if b.has("node") and is_instance_valid(b.node):
			(b.node as Node3D).visible = false  # (its marker is the editor's: in play the walls show it)
		list.append({"rect": rect, "state": OPEN if boss != null else DONE, "boss": boss, "walls": null, "bodies": [],
			"spawn": boss.at if boss != null else Vector3.ZERO, "spawn_dir": boss.dir if boss != null else Vector3.RIGHT})


## The arena's box in world x / z: w x h cells round its cell (a level-sized w / h falls back to DEFAULT_W / H).
static func rect_of(e: Dictionary, c: Vector2i) -> Rect2:
	var w := int(e.get("w", DEFAULT_W))
	var h := int(e.get("h", DEFAULT_H))
	if w == 22 and h == 11:  # (Catalog's level defaults: a level's tiles, not a map's cells)
		w = DEFAULT_W
		h = DEFAULT_H
	w = clampi(w, 4, 60)
	h = clampi(h, 4, 60)
	var x0 := c.x - w / 2
	var z0 := c.y - h / 2
	return Rect2(Vector2(x0, z0) * MapData.CELL, Vector2(w, h) * MapData.CELL)


static func cells_of(e: Dictionary, c: Vector2i) -> Rect2i:
	var r := rect_of(e, c)
	return Rect2i(Vector2i(r.position / MapData.CELL), Vector2i(r.size / MapData.CELL))


## Each tick, before the enemies move: someone walking in shuts an arena; its boss beaten opens it.
func tick(dt: float) -> void:
	for a in list:
		match int(a.state):
			OPEN:
				var f: MapEnemies.Foe = a.boss
				if f == null or not f.alive:
					a.state = DONE
					continue
				for p: MapPlayer in world.players:
					if (a.rect as Rect2).has_point(Vector2(p.global_position.x, p.global_position.z)):
						_shut(a)
						break
			SHUT:
				var f: MapEnemies.Foe = a.boss
				if f == null or not f.alive:
					_open(a)
				elif not world.players.any(func(p: MapPlayer) -> bool: return not p.out \
						and (a.rect as Rect2).has_point(Vector2(p.global_position.x, p.global_position.z))):
					_reset(a)  # everyone went down and came back outside (a checkpoint, the Start)
	if intro_t > 0.0:
		_tick_intro(dt)


## The boss of a shut arena (the fight the camera frames, and bots fight: MapBossBot), or null.
func fighting() -> MapEnemies.Foe:
	for a in list:
		if int(a.state) == SHUT and a.boss != null and (a.boss as MapEnemies.Foe).alive:
			return a.boss
	return null


## The intro's running: the World Map holds everyone still meanwhile.
func holding() -> bool:
	return intro_t > 0.0


func _shut(a: Dictionary) -> void:
	a.state = SHUT
	var rect: Rect2 = a.rect
	var f: MapEnemies.Foe = a.boss
	f.arena_on = true
	f.held = true
	var mid := rect.get_center()
	f.home = Vector3(mid.x, enemies._ground(Vector3(mid.x, 0.0, mid.y)), mid.y)  # (its patterns round the middle)
	# Anyone outside comes in (nobody's left out of the fight, or shut out of the way on).
	for p: MapPlayer in world.players:
		var at := Vector2(p.global_position.x, p.global_position.z)
		if rect.has_point(at) or p.carrier != null:
			continue
		var inner := rect.grow(-PULL_IN)
		var to := Vector2(clampf(at.x, inner.position.x, inner.end.x), clampf(at.y, inner.position.y, inner.end.y))
		var top := map.cell_top(map.cell_of(Vector3(to.x, 0.0, to.y)))
		p.global_position = Vector3(to.x, top.y + MapPlayer.FEET + 0.1, to.y)
		p.velocity = Vector3.ZERO
		p.last_safe = p.global_position
		Vfx.spawn("poof", p.global_position)
	_build_walls(a)
	var info: Array = World.BOSS_INFO.get(f.type, [])
	intro_t = INTRO
	_intro_boss = f
	if not info.is_empty():
		Music.play(str(info[2]), 0.4)
		if world.get("hud") != null:
			world.hud.boss_intro(str(info[0]), str(info[1]), INTRO)
	Sfx.play(&"boss_sting")
	Sfx.play(&"thud", f.at, 0.6)
	if world.has_method(&"shake"):
		world.shake(6.0)


func _tick_intro(dt: float) -> void:
	var was := intro_t
	intro_t = maxf(intro_t - dt, 0.0)
	if INTRO - intro_t > INTRO_SKIP and world.players.any(func(p: MapPlayer) -> bool: return p.input.just(InputFrame.JUMP)):
		intro_t = 0.0
	var f := _intro_boss
	var show_at := INTRO - 0.7
	if f != null and was > show_at and intro_t <= show_at:  # it shows off and roars
		Sfx.play(&"roar", f.at)
		if world.has_method(&"shake"):
			world.shake(10.0)
	if intro_t <= 0.0:
		if world.get("hud") != null:
			world.hud.end_boss_intro()
			world.hud.flash("FIGHT!", 1.0, null, Hud.BAD)
		if f != null:
			f.held = false
			if f.alive and f.phase == 0:
				MapBosses._wake(enemies, f)
		_intro_boss = null


func _open(a: Dictionary) -> void:
	a.state = DONE
	for b: Node in a.bodies:
		if is_instance_valid(b):
			b.queue_free()
	a.bodies = []
	var walls: Node3D = a.walls
	if walls != null and is_instance_valid(walls):  # they sink away (presentation)
		var tw := walls.create_tween()
		tw.tween_property(walls, "position:y", -WALL_H, 1.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_callback(walls.queue_free)
	a.walls = null
	intro_t = 0.0
	_intro_boss = null
	if world.get("hud") != null:
		world.hud.end_boss_intro()
	var w: Variant = world.get("section")
	if w is Dictionary and not (w as Dictionary).is_empty() and is_instance_valid(w.get("world")):
		Music.play(w.world.level_track(), 2.0)  # (a level's section: its level's music)
	else:
		Music.play(Music.island_track(world.map.theme), 2.0)  # (back to the island's own theme)


## Nobody's left in the fight (they all went down and came back at a checkpoint or the Start): the walls go,
## and the boss is back where it was placed, asleep and fully healed, for another go (as a level's boss on a
## retry). Its minions go with it.
func _reset(a: Dictionary) -> void:
	var f: MapEnemies.Foe = a.boss
	a.state = OPEN
	for b: Node in a.bodies:
		if is_instance_valid(b):
			b.queue_free()
	a.bodies = []
	var walls: Node3D = a.walls
	if walls != null and is_instance_valid(walls):
		walls.queue_free()
	a.walls = null
	a.erase("faces")
	if _intro_boss == f:
		intro_t = 0.0
		_intro_boss = null
	for o in enemies.foes:
		if o.owner_foe == f and o.alive and o.state != MapEnemies.State.DYING:
			enemies._down(o, Vector3.ZERO)
	f.at = a.spawn
	f.home = a.spawn
	f.dir = a.spawn_dir
	f.hp = f.max_hp
	f.phase = 0
	f.timer = 0.0
	f.count = 0
	f.count2 = 0
	f.cycle = 0.0
	f.hurt_t = 0.0
	f.vy = 0.0
	f.vel = Vector3.ZERO
	f.shove = Vector3.ZERO
	f.shove_t = 0.0
	f.chips = 0
	f.hat_on = true
	f.state = MapEnemies.State.NORMAL
	f.state_t = 0.0
	f.on_floor = true
	f.pounders = 0
	f.arena_on = false
	f.held = false
	f.node.position = f.at
	if f.extra != null:
		f.extra.visible = false
	if f.back != null:
		MapBosses._place_back(enemies, f)
	if world.get("hud") != null:
		world.hud.end_boss_intro()
	var w: Variant = world.get("section")
	if w is Dictionary and not (w as Dictionary).is_empty() and is_instance_valid(w.get("world")):
		Music.play(w.world.level_track(), 1.0)
	else:
		Music.play(Music.island_track(world.map.theme), 1.0)  # (back to the island's own theme)


## Four walls round the box: solid (players can't leave), drawn as glowing curtains that rise (presentation).
func _build_walls(a: Dictionary) -> void:
	var rect: Rect2 = a.rect
	var root := Node3D.new()
	root.name = "ArenaWalls"
	world.add_child(root)
	a.walls = root
	var base := 0.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(1.0, 0.35, 0.3, 0.32)
	var edge := StandardMaterial3D.new()
	edge.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	edge.albedo_color = Color(1.0, 0.75, 0.4)
	var sides := [
		[Vector3(rect.get_center().x, 0, rect.position.y), Vector3(rect.size.x + WALL_T, WALL_H, WALL_T)],
		[Vector3(rect.get_center().x, 0, rect.end.y), Vector3(rect.size.x + WALL_T, WALL_H, WALL_T)],
		[Vector3(rect.position.x, 0, rect.get_center().y), Vector3(WALL_T, WALL_H, rect.size.y + WALL_T)],
		[Vector3(rect.end.x, 0, rect.get_center().y), Vector3(WALL_T, WALL_H, rect.size.y + WALL_T)],
	]
	var outward := [Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(1, 0, 0)]
	a.faces = []
	for i in sides.size():
		var s: Array = sides[i]
		var at: Vector3 = s[0]
		var size: Vector3 = s[1]
		var body := StaticBody3D.new()
		body.set_meta(&"gate", true)  # (pets go through: MapCollide.solids_near)
		body.collision_layer = 1
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size + Vector3(0, 4.0, 0)
		shape.shape = box
		body.add_child(shape)
		body.position = at + Vector3(0, base + size.y * 0.5 + 1.0, 0)
		world.add_child(body)
		a.bodies.append(body)
		var curtain := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(maxf(size.x, 0.06), size.y, maxf(size.z, 0.06)) * Vector3(1, 1, 1)
		curtain.mesh = mesh
		curtain.material_override = mat
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		curtain.position = at + Vector3(0, base + size.y * 0.5, 0)
		root.add_child(curtain)
		var rim := MeshInstance3D.new()
		var rim_mesh := BoxMesh.new()
		rim_mesh.size = Vector3(maxf(size.x, 0.12), 0.12, maxf(size.z, 0.12))
		rim.mesh = rim_mesh
		rim.material_override = edge
		rim.position = at + Vector3(0, base + size.y, 0)
		root.add_child(rim)
		a.faces.append([curtain, rim, outward[i], at])
	root.position.y = -WALL_H
	var tw := root.create_tween()
	tw.tween_property(root, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Presentation: a wall the camera looks in through (it's on that wall's outside) isn't drawn, so the
## fight inside is never behind a curtain of light. The walls still stop everyone, drawn or not.
func present(cam: Camera3D) -> void:
	if cam == null:
		return
	var eye := cam.global_position
	for a in list:
		if int(a.state) != SHUT or not a.has("faces"):
			continue
		for f: Array in a.faces:
			var see := (eye - (f[3] as Vector3)).dot(f[2] as Vector3) <= 0.0
			(f[0] as Node3D).visible = see
			(f[1] as Node3D).visible = see


func state() -> PackedFloat64Array:
	var v := PackedFloat64Array([list.size(), intro_t])
	for a in list:
		v.append(float(a.state))
	return v
