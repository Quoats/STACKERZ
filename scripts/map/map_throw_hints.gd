class_name MapThrowHints extends Node3D

const DOT_COUNT := 24
const STEP := 1.0 / 60.0
const REFRESH_TIME := 0.08

var world: Node3D
var _dot_groups: Array[Array] = []
var _rings: Array[MeshInstance3D] = []
var _materials: Dictionary = {}
var _refresh_t := 0.0


func _init(p_world: Node3D) -> void:
	world = p_world
	name = "MapThrowHints"


func _ready() -> void:
	_sphere = SphereMesh.new()
	_sphere.radius = 0.11
	_sphere.height = 0.22
	_sphere.radial_segments = 8
	_sphere.rings = 4
	_torus = TorusMesh.new()
	_torus.inner_radius = 0.19
	_torus.outer_radius = 0.25
	for player_slot in Session.MAX_PLAYERS:  # (each slot's dots are made the first time it aims: most never do)
		_dot_groups.append([])
		_rings.append(null)


var _sphere: SphereMesh
var _torus: TorusMesh
var _shown: Array[int] = []  # the slots whose arc is showing


## A slot's dots and landing ring, made the first time that player aims a throw.
func _make_slot(player_slot: int) -> void:
	if not (_dot_groups[player_slot] as Array).is_empty():
		return
	var dots: Array[MeshInstance3D] = []
	for i in DOT_COUNT:
		var dot := MeshInstance3D.new()
		dot.name = "P%dTrajectoryDot%d" % [player_slot + 1, i]
		dot.mesh = _sphere
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.visible = false
		add_child(dot)
		dots.append(dot)
	_dot_groups[player_slot] = dots
	var ring := MeshInstance3D.new()
	ring.name = "P%dTrajectoryLanding" % (player_slot + 1)
	ring.mesh = _torus
	ring.rotation.x = PI * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	_rings[player_slot] = ring


func _process(delta: float) -> void:
	_refresh_t -= delta
	if _refresh_t > 0.0:
		return
	_refresh_t = REFRESH_TIME
	_refresh()


func trajectory_for(p: MapPlayer) -> PackedVector3Array:
	var carry: MapCarry = world.get("carry")
	if p.carried == null and carry != null:  # (a prop over your head: its own sums, from its bottom)
		var item := carry.preview(p)
		if item.is_empty():
			return PackedVector3Array()
		return simulate(item.from, item.velocity, MapPlayer.GRAVITY, MapPlayer.MAX_FALL, Vector3.ZERO,
			item.height, item.mask, MapStacking.ARC_TIME, -MapCarry.BOUNCE)
	var players: Array[MapPlayer] = world.get("players")
	var plan := MapStacking.preview(p, players)
	if plan.is_empty():
		return PackedVector3Array()
	var rider := p.carried
	return simulate(rider.global_position, plan.velocity, MapPlayer.GRAVITY * rider.grav_mult(),
		MapPlayer.MAX_FALL * (Tuning.MOON_FALL if rider.has_power("moon_boots") else 1.0),
		Vector3(0.0, MapPlayer.FEET, 0.0), MapPlayer.BODY_HEIGHT, rider.collision_mask, plan.duration, 0.0)


## A flight as the sim flies it (MapPlayer / MapCarry: gravity, a fall cap, speed kept; off a wall its speed
## times `wall_k`), from `pos` (`feet` above the bottom) to where it first comes down on something.
func simulate(pos: Vector3, velocity: Vector3, gravity: float, max_fall: float, feet: Vector3, height: float,
		mask: int, duration: float, wall_k: float) -> PackedVector3Array:
	var points := PackedVector3Array([pos])
	var elapsed := 0.0
	var collide: MapCollide = world.get("collide")
	var space := get_world_3d().direct_space_state
	while elapsed < duration and pos.y > -40.0:
		velocity.y = maxf(velocity.y - gravity * STEP, -max_fall)
		var next := pos + velocity * STEP
		if collide != null:
			var hit: Variant = collide.flight_hit(pos - feet, next - feet, height, mask)
			if hit != null:
				next = (hit.at as Vector3) + feet
				if bool(hit.floor):
					points.append(next)
					break
				velocity = Vector3(velocity.x * wall_k, velocity.y, velocity.z * wall_k)
		else:
			var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos - feet, next - feet, 1))
			if not ray.is_empty():
				points.append((ray.position as Vector3) + feet)
				break
		points.append(next)
		pos = next
		elapsed += STEP
	return points


func _refresh() -> void:
	_hide_all()
	if bool(world.get("_paused")) or bool(world.get("_leaving")):
		return
	var players: Array[MapPlayer] = world.get("players")
	for p in players:
		var plan := MapStacking.preview(p, players) if p.carried != null else {}
		if plan.is_empty() and p.held_item < 0:
			continue
		var points := trajectory_for(p)
		if points.size() < 2:
			continue
		var catcher: MapPlayer = plan.get("catcher")
		var tint := Session.look_color(catcher.color).lightened(0.4) if catcher != null \
			else Color(1.0, 0.94, 0.68)
		var material := _material(tint)
		var slot_index := clampi(p.slot, 0, _dot_groups.size() - 1)
		_make_slot(slot_index)
		_shown.append(slot_index)
		var dots: Array = _dot_groups[slot_index]
		for i in dots.size():
			var k := (float(i) + 0.5) / dots.size()
			var point_index := mini(roundi(k * (points.size() - 1)), points.size() - 1)
			var dot: MeshInstance3D = dots[i]
			dot.position = points[point_index]
			if dot.material_override != material:
				dot.material_override = material
			dot.scale = Vector3.ONE * (1.0 - 0.35 * k)
			dot.visible = true
		if catcher == null:
			var ring := _rings[slot_index]
			ring.position = points[points.size() - 1] - Vector3(0.0, (MapPlayer.FEET if p.carried != null else 0.0) - 0.04, 0.0)
			var white := _material(Color.WHITE)
			if ring.material_override != white:
				ring.material_override = white
			ring.visible = true


func _hide_all() -> void:
	for slot in _shown:
		for dot: MeshInstance3D in _dot_groups[slot]:
			dot.visible = false
		if _rings[slot] != null:
			_rings[slot].visible = false
	_shown.clear()


func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _materials.has(key):
		return _materials[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.no_depth_test = true
	_materials[key] = material
	return material
