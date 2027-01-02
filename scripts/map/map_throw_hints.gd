class_name MapThrowHints extends Node3D

const DOT_COUNT := 24
const STEP := 1.0 / 60.0
const AHEAD := 8  # steps of the path whose boxes are looked up together
const OUTLINE := 1.35  # the black outline round each dot: its sphere this much bigger, drawn behind it

var world: Node3D
var _dot_groups: Array[Array] = []
var _rings: Array[MeshInstance3D] = []
var _materials: Dictionary = {}
var _outline_material: StandardMaterial3D
var _stack_dots: Dictionary = {}  # slot -> its dots' own materials, for a stack's colours flowing along them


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
		var rim := MeshInstance3D.new()  # (a thin black outline: a bigger black sphere seen only from inside, behind it)
		rim.mesh = _sphere
		rim.scale = Vector3.ONE * OUTLINE
		rim.material_override = _outline()
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dot.add_child(rim)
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


func _process(_delta: float) -> void:
	_refresh()  # (every frame: the arc moves with its thrower smoothly, never a step behind)


func trajectory_for(p: MapPlayer, plan := {}) -> PackedVector3Array:
	var carry: MapCarry = world.get("carry")
	if p.carried == null and carry != null:  # (a prop over your head: its own sums, from its bottom)
		var item := carry.preview(p)
		if item.is_empty():
			return PackedVector3Array()
		return simulate(item.from, item.velocity, MapPlayer.GRAVITY, MapPlayer.MAX_FALL, Vector3.ZERO,  # (a prop: the world's down)
			item.height, item.mask, MapStacking.ARC_TIME, -MapCarry.BOUNCE)
	var players: Array[MapPlayer] = world.get("players")
	if plan.is_empty():
		plan = MapStacking.preview(p, players)
	if plan.is_empty():
		return PackedVector3Array()
	var rider := p.carried
	return simulate(rider.global_position, plan.velocity, MapPlayer.GRAVITY * rider.grav_mult(),
		MapPlayer.MAX_FALL * (Tuning.MOON_FALL if rider.has_power("moon_boots") else 1.0),
		Vector3(0.0, MapPlayer.FEET, 0.0), MapPlayer.BODY_HEIGHT, rider.collision_mask, plan.duration, 0.0, rider.ground_up)


## A flight as the sim flies it (MapPlayer / MapCarry: gravity, a fall cap, speed kept; off a wall its speed
## times `wall_k`), from `pos` (`feet` above the bottom) to where it first comes down on something.
func simulate(pos: Vector3, velocity: Vector3, gravity: float, max_fall: float, feet: Vector3, height: float,
		mask: int, duration: float, wall_k: float, up := Vector3.UP) -> PackedVector3Array:
	var points := PackedVector3Array([pos])
	var elapsed := 0.0
	var collide: MapCollide = world.get("collide")
	var space := get_world_3d().direct_space_state
	var near: Variant = null  # (the boxes round the next few steps...
	var left := 0             # ...how many of those steps are left...
	var roof := -INF          # ...and the highest any of those boxes goes)
	while elapsed < duration and pos.y > -40.0:
		velocity.y = maxf(velocity.y - gravity * STEP, -max_fall)
		if up != Vector3.UP and collide != null:  # (off a steep face: gravity pulls to it - MapCollide._cling)
			var foot := up * feet.y
			var to := pos + MapPlayer.frame_of(up) * velocity * STEP
			var land: Variant = collide.face_hit(pos - foot, to - foot) if velocity.y <= 0.5 else null
			if land != null:
				points.append((land.at as Vector3) + foot)
				break
			points.append(to)
			pos = to
			elapsed += STEP
			var turn := collide.air_up(up, to - foot)
			if turn != up:
				velocity = MapPlayer.frame_of(turn).transposed() * (MapPlayer.frame_of(up) * velocity)
				up = turn
			continue
		var next := pos + velocity * STEP
		if collide != null:
			if left == 0:
				var far := pos + velocity * STEP
				var fall := velocity
				for i in AHEAD - 1:
					fall.y = maxf(fall.y - gravity * STEP, -max_fall)
					var on := far + fall * STEP
					if (on.y - far.y) * velocity.y < 0.0:  # (the top of the arc: the next few are looked up from there)
						break
					far = on
					left += 1
				left += 1
				near = collide.flight_boxes(pos - feet, far - feet, height, mask)
				roof = -INF
				for b: Array in near:
					roof = maxf(roof, float(b[4]))
			left -= 1
			if minf(pos.y, next.y) - feet.y > roof + 0.1:  # (over everything round about: nothing to hit)
				points.append(next)
				pos = next
				elapsed += STEP
				continue
			var hit: Variant = collide.flight_hit(pos - feet, next - feet, height, mask, near)
			if hit != null:
				left = 0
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
	var devices: Dictionary = world.get("_devices")
	var now := Time.get_ticks_msec() * 0.001
	for p in players:
		if (p.carried == null and p.held_item < 0) or StackSync.thrower(p, devices) != p:  # (one path a stack)
			continue
		var plan := MapStacking.preview(p, players) if p.carried != null else {}
		if plan.is_empty() and p.held_item < 0:
			continue
		var points := trajectory_for(p, plan)
		if points.size() < 2:
			continue
		var catcher: MapPlayer = plan.get("catcher")
		var cols := StackSync.colours(p)  # (the thrower's colour, or the whole stack's in turn)
		var material := _material(cols[0]) if cols.size() == 1 else null
		var slot_index := clampi(p.slot, 0, _dot_groups.size() - 1)
		_make_slot(slot_index)
		_shown.append(slot_index)
		var dots: Array = _dot_groups[slot_index]
		# (spread evenly along the arc's length, each one between the flight's steps: no dot jumps from step to step)
		var lengths := PackedFloat32Array([0.0])
		for j in range(1, points.size()):
			lengths.append(lengths[j - 1] + points[j].distance_to(points[j - 1]))
		var total := lengths[lengths.size() - 1]
		var seg := 1
		for i in dots.size():
			var k := (float(i) + 0.5) / dots.size()
			var at := k * total
			while seg < points.size() - 1 and lengths[seg] < at:
				seg += 1
			var span := lengths[seg] - lengths[seg - 1]
			var u := clampf((at - lengths[seg - 1]) / span, 0.0, 1.0) if span > 0.0001 else 0.0
			var dot: MeshInstance3D = dots[i]
			dot.position = points[seg - 1].lerp(points[seg], u)
			if material == null:
				var own := _own_material(slot_index, i)
				own.albedo_color = StackSync.blend(cols, now * PassHints.FLOW - k * 1.5)
				if dot.material_override != own:
					dot.material_override = own
			elif dot.material_override != material:
				dot.material_override = material
			dot.scale = Vector3.ONE * (1.0 - 0.35 * k)
			dot.visible = true
		if catcher == null:
			var ring := _rings[slot_index]
			ring.position = points[points.size() - 1] - p.ground_up * ((MapPlayer.FEET if p.carried != null else 0.0) - 0.04)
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


func _own_material(slot: int, i: int) -> StandardMaterial3D:
	if not _stack_dots.has(slot):
		var mine: Array[StandardMaterial3D] = []
		for k in DOT_COUNT:
			mine.append(_material(Color.WHITE).duplicate())
		_stack_dots[slot] = mine
	return _stack_dots[slot][i]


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
	material.render_priority = 1  # (over its outline)
	_materials[key] = material
	return material


func _outline() -> StandardMaterial3D:
	if _outline_material == null:
		_outline_material = StandardMaterial3D.new()
		_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_outline_material.albedo_color = Color(0.05, 0.05, 0.08)
		_outline_material.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline_material.no_depth_test = true
		_outline_material.render_priority = 0
	return _outline_material
