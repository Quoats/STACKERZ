class_name MapWaterFx extends Node3D

## Splashes and wakes on an island's water (the open sea and the Pools): whoever swims there - players and
## enemies - leaves spreading rings behind them as they move (a trail of them reads as a wake), bobs out gentle
## ripples treading water, and throws up a splash - a burst of droplets and a ring of foam - jumping or falling
## in, and a smaller one jumping out. Presentation only: it watches where things are drawn, after the
## simulation has moved them, and nothing the simulation reads is touched (its own random numbers).
## WorldMap._process calls step() each frame.

const MAX_RINGS := 150
const MAX_DROPS := 110
const LIFT := 0.11          # rings sit this far over the surface (the sea bobs ±0.1)
const SINK := 0.05          # feet this far under the surface counts as in
const BODY := 2.2           # ...and down to this far under, it's at the top (making a wake); deeper, it's under
const WAKE_EVERY := 0.085   # a moving swimmer's rings, this often
const TREAD_EVERY := 0.55   # ...and treading water's, this often
const NEAR := 46.0          # enemies this close to the camera get splashes and wakes
const GRAVITY := 15.0
const LINE_WAKE := 0.9      # a line of pets' one wake (off its last swimmer): near a player's
const PET_SIZE := 0.55       # a pet's splashes and wake, this big next to a player's (and its rings half as often)

class Ring:
	var at := Vector3.ZERO
	var r0 := 0.3
	var r1 := 1.6
	var life := 1.0
	var age := 0.0
	var strength := 1.0
	var seed := 0.0
	var foam := 0.0         # a splash's: a foamy disk inside the ring

class Drop:
	var at := Vector3.ZERO
	var vel := Vector3.ZERO
	var size := 0.08
	var life := 0.8
	var age := 0.0
	var floor_y := 0.0      # the surface it falls back into

var world: Node
var _rings: Array[Ring] = []
var _drops: Array[Drop] = []
var _seen := {}             # body key -> [last position, was in, wake timer]
var _rng := RandomNumberGenerator.new()
var _ring_mm: MultiMesh
var _drop_mm: MultiMesh
var _foam := Color(0.95, 0.98, 1.0)


func _init(p_world: Node) -> void:
	world = p_world
	name = "MapWaterFx"
	_rng.randomize()
	var m: MapData = world.get("map")
	if m != null:
		_foam = MapBuilder.water_tint(m.theme).lerp(Color(0.97, 0.99, 1.0), 0.85 if m.theme != "castle" else 0.45)


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	_ring_mm = MultiMesh.new()
	_ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ring_mm.use_custom_data = true
	_ring_mm.mesh = plane
	_ring_mm.instance_count = MAX_RINGS
	_ring_mm.visible_instance_count = 0
	var rings := MultiMeshInstance3D.new()
	rings.name = "Rings"
	rings.multimesh = _ring_mm
	rings.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := Shader.new()
	sh.code = RING_SHADER
	var rm := ShaderMaterial.new()
	rm.shader = sh
	rm.set_shader_parameter(&"foam", _foam)
	rings.material_override = rm
	rings.extra_cull_margin = 16384.0  # (instances anywhere on the island: never culled by the node's own box)
	rings.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # (moved each frame: a slot's next ring is somewhere else)
	add_child(rings)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	_drop_mm = MultiMesh.new()
	_drop_mm.transform_format = MultiMesh.TRANSFORM_3D
	_drop_mm.mesh = ball
	_drop_mm.instance_count = MAX_DROPS
	_drop_mm.visible_instance_count = 0
	var drops := MultiMeshInstance3D.new()
	drops.name = "Drops"
	drops.multimesh = _drop_mm
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.albedo_color = _foam
	drops.material_override = dm
	drops.extra_cull_margin = 16384.0
	drops.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(drops)


## The water's surface over a point (world y), or -INF (as MapUnderwater.surface_at).
func surface_at(p: Vector3) -> float:
	var s := -INF
	if MapPlayer.water_hook.is_valid():
		s = float(MapPlayer.water_hook.call(p))
	if bool(world.get("open_sea")):
		s = maxf(s, float(world.get("_sea_y")))
	return s


func step(dt: float) -> void:
	if dt <= 0.0:
		return
	var alive := {}
	var ps = world.get("players")
	if ps is Array:
		for p in ps:
			if p is Node3D and is_instance_valid(p) and (p as Node3D).is_visible_in_tree():
				var key := (p as Node3D).get_instance_id()
				alive[key] = true
				_watch(key, (p as Node3D).global_position, 1.0, dt)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var e = world.get("enemies")
	if e is MapEnemies and cam != null:
		var cp := cam.global_position
		for f: MapEnemies.Foe in (e as MapEnemies).foes:
			if not f.alive or f.node == null or not is_instance_valid(f.node) or not f.node.visible:
				continue
			if Vector2(f.at.x - cp.x, f.at.z - cp.z).length() > NEAR:
				continue
			var key := f.get_instance_id()
			alive[key] = true
			_watch(key, f.at, 0.85, dt)
	var fol = world.get("followers")
	if fol is MapFollowers:  # (pets: each splashes in and out, but a line afloat leaves one wake, off its last one)
		for line in (fol as MapFollowers)._lines.values():
			var tail: MapFollowers.Sprout = null
			for sp in line:
				var pet := sp as MapFollowers.Sprout
				if pet == null or not is_instance_valid(pet) or not pet.visible or pet.held:
					continue
				if pet.swimming:
					tail = pet
			for sp in line:
				var pet := sp as MapFollowers.Sprout
				if pet == null or not is_instance_valid(pet) or not pet.visible or pet.held:
					continue
				var key := pet.get_instance_id()
				alive[key] = true
				_watch(key, pet.global_position, LINE_WAKE if pet == tail else PET_SIZE, dt, pet == tail)
	for key: int in _seen.keys():
		if not alive.has(key):
			_seen.erase(key)
	_age(dt)
	_draw()


## One body this frame: in or out of the water, and how fast it's going.
func _watch(key: int, at: Vector3, size: float, dt: float, wake := true) -> void:
	var s := surface_at(at)
	var was: Array = _seen.get(key, [at, false, 0.0])
	var last: Vector3 = was[0]
	var vel := (at - last) / dt
	if (at - last).length() > 4.0:  # (a jump across the map - fast travel, a respawn: nothing to splash)
		vel = Vector3.ZERO
	var depth := s - at.y
	var wet := s > -INF and depth > SINK
	var timer: float = was[2]
	if wet and not bool(was[1]) and vel.y < -1.2:  # in
		splash(Vector3(at.x, s, at.z), clampf(-vel.y / 11.0, 0.35, 1.25) * size)
	elif not wet and bool(was[1]) and s > -INF and vel.y > 1.5 and depth > -1.0:  # out
		splash(Vector3(at.x, s, at.z), 0.35 * size)
	if wet and depth < BODY * size and wake:
		var flat := Vector2(vel.x, vel.z).length()
		if flat > 0.6:  # (setting off from treading water: the wake starts at once)
			timer = minf(timer, WAKE_EVERY)
		timer -= dt
		if timer <= 0.0:
			var here := Vector3(at.x, s, at.z)
			if flat > 0.6:  # moving: a ring in its wake, and spray off the front now and then
				var k := clampf(flat / 7.0, 0.25, 1.0)
				ring(here, 0.35 * size, (1.3 + 1.2 * k) * size, 1.0 + 0.4 * k, 0.55 + 0.35 * k)
				if flat > 3.0 and _rng.randf() < 0.55:
					var ahead := Vector3(vel.x, 0.0, vel.z).normalized()
					var side := Vector3(-ahead.z, 0.0, ahead.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
					drop(here + ahead * 0.35 * size + side * 0.3 * size, (side * 1.6 + ahead * 0.8) * k
						+ Vector3(0.0, 1.8 + 1.4 * k, 0.0), 0.05 + 0.03 * k, s)
				timer = WAKE_EVERY * (1.0 if size > PET_SIZE else 2.2)
			else:  # treading water: slow, gentle ripples
				ring(here, 0.3 * size, 1.4 * size, 1.6, 0.35)
				timer = TREAD_EVERY * _rng.randf_range(0.8, 1.2)
	else:
		timer = 0.0
	_seen[key] = [at, wet, timer]


## A splash at a point on the surface: droplets thrown up and out, a foamy ring, and a wider one after it.
func splash(at: Vector3, strength: float) -> void:
	ring(at, 0.25, 1.6 + 1.6 * strength, 0.9, 1.0, 1.0)
	ring(at, 0.4, 2.6 + 2.0 * strength, 1.5, 0.55)
	var n := int(8 + 16 * strength)
	for i in n:
		var a := _rng.randf() * TAU
		var out := _rng.randf_range(0.6, 2.8) * strength
		var up := _rng.randf_range(2.6, 6.5) * (0.55 + 0.45 * strength)
		var from := at + Vector3(cos(a), 0.0, sin(a)) * _rng.randf_range(0.05, 0.35)
		drop(from, Vector3(cos(a) * out, up, sin(a) * out), _rng.randf_range(0.05, 0.11) * (0.7 + 0.4 * strength), at.y)


func ring(at: Vector3, r0: float, r1: float, life: float, strength: float, foam := 0.0) -> void:
	if _rings.size() >= MAX_RINGS:
		_rings.pop_front()
	var r := Ring.new()
	r.at = at
	r.r0 = r0
	r.r1 = r1
	r.life = life
	r.strength = strength
	r.seed = _rng.randf()
	r.foam = foam
	_rings.append(r)


func drop(at: Vector3, vel: Vector3, size: float, floor_y: float) -> void:
	if _drops.size() >= MAX_DROPS:
		_drops.pop_front()
	var d := Drop.new()
	d.at = at
	d.vel = vel
	d.size = size
	d.floor_y = floor_y
	d.life = 1.6
	_drops.append(d)


func _age(dt: float) -> void:
	var keep: Array[Ring] = []
	for r in _rings:
		r.age += dt
		if r.age < r.life:
			keep.append(r)
	_rings = keep
	var kept: Array[Drop] = []
	for d in _drops:
		d.age += dt
		d.vel.y -= GRAVITY * dt
		d.vel *= 1.0 - 0.6 * dt
		d.at += d.vel * dt
		if d.at.y < d.floor_y and d.vel.y < 0.0:  # back into the water: a tiny ring where it lands
			if d.size > 0.07 and _rings.size() < MAX_RINGS - 8:
				ring(Vector3(d.at.x, d.floor_y, d.at.z), 0.06, 0.45, 0.6, 0.45)
			continue
		if d.age < d.life:
			kept.append(d)
	_drops = kept


func _draw() -> void:
	var n := mini(_rings.size(), MAX_RINGS)
	_ring_mm.visible_instance_count = n
	for i in n:
		var r := _rings[i]
		var k := r.age / r.life
		var rad := r.r0 + (r.r1 - r.r0) * (1.0 - (1.0 - k) * (1.0 - k))
		_ring_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(rad, 1.0, rad)), r.at + Vector3(0.0, LIFT, 0.0)))
		_ring_mm.set_instance_custom_data(i, Color(k, r.seed, r.strength, r.foam))
	var m := mini(_drops.size(), MAX_DROPS)
	_drop_mm.visible_instance_count = m
	for i in m:
		var d := _drops[i]
		var s := d.size * (1.0 - clampf(d.age / d.life, 0.0, 1.0) * 0.6)
		var stretch := clampf(1.0 + d.vel.length() * 0.06, 1.0, 1.6)  # (a fast drop a little drawn out)
		_drop_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s, s * stretch, s)), d.at))


## A ring on the water: a thin, broken line of foam spreading out and fading (a splash's: with a foamy middle).
const RING_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 foam : source_color = vec4(0.95, 0.98, 1.0, 1.0);
varying vec4 info;
void vertex() {
	info = INSTANCE_CUSTOM;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float k = info.x;
	float width = mix(0.16, 0.07, k);
	float line = smoothstep(1.0, 1.0 - width * 0.5, r) * smoothstep(1.0 - width * 1.6, 1.0 - width * 0.6, r);
	float ang = atan(q.y, q.x);
	float broken = 0.6 + 0.4 * sin(ang * 7.0 + info.y * 40.0) * sin(ang * 3.0 - info.y * 17.0 + k * 3.0);
	float inner = info.w * smoothstep(0.95, 0.1, r) * (0.55 + 0.45 * sin(r * 14.0 - k * 9.0 + ang * 2.0)) * (1.0 - k);
	float fade = (1.0 - k) * (1.0 - k * 0.5);
	ALBEDO = foam.rgb;
	ALPHA = clamp((line * broken + inner) * fade * info.z, 0.0, 1.0);
}
"""
