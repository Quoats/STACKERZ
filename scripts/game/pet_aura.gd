class_name PetAura extends RefCounted

## What goes round a pet that's grown past Rainbow (PetGrowth.Stage), on top of its coat: shards of ice-blue light round a
## Crystal one, little gold stars round a Starry one, and a halo and two small white wings on a Heavenly one. As a part
## of its sprite (flat) or of its 3D model (solid: BossModel.set_coat), so it hops, turns and does its tricks with it.
## Presentation only.

const GOLD := Color("#ffe27a")
const INK := Color("#1f1420")

static var _meshes := {}  # "shards" / "stars" / "wing" -> ArrayMesh


## For a 2D pet at `stage` (null: nothing goes round it). In its sprite's own pixels, its feet at 0.
static func flat(stage: int, _frames: SpriteFrames = null) -> Node2D:
	return Flat.new(stage) if stage >= PetGrowth.Stage.CRYSTAL else null


## For a pet's 3D model at `stage` (null: nothing), in the model's own pixels: +x the way it faces, +y up.
static func solid(stage: int) -> Node3D:
	return Solid.new(stage) if stage >= PetGrowth.Stage.CRYSTAL else null


class Flat extends Node2D:
	const MID := Vector2(0, -20)
	var stage := 0
	var _t := 0.0
	var _back: Node2D

	func _init(s: int) -> void:
		stage = s
		name = "Aura"
		_back = Node2D.new()
		_back.show_behind_parent = true
		_back.draw.connect(_draw_back)
		add_child(_back)

	func _ready() -> void:
		(_back as CanvasItem).z_index = 0

	func _process(delta: float) -> void:
		_t += delta
		if is_visible_in_tree():
			queue_redraw()
			_back.queue_redraw()

	func _draw() -> void:
		if stage == PetGrowth.Stage.HEAVENLY:
			_halo()
		else:
			_ring(self, true)

	func _draw_back() -> void:
		if stage == PetGrowth.Stage.HEAVENLY:
			for side: float in [-1.0, 1.0]:
				_wing(side)
		else:
			_ring(_back, false)

	## The shards or stars going round it: those on the near side over it, the far side's behind.
	func _ring(on: Node2D, near: bool) -> void:
		var n := 5 if stage == PetGrowth.Stage.CRYSTAL else 4
		for i in n:
			var a := _t * 1.5 + TAU * i / n
			if (sin(a) >= 0.0) != near:
				continue
			var at := MID + Vector2(cos(a) * 21.0, sin(a) * 6.0 + sin(_t * 2.0 + i * 2.0) * 2.0)
			var k := 0.85 + 0.25 * sin(a)
			var pts := PackedVector2Array()
			if stage == PetGrowth.Stage.CRYSTAL:
				for p: Vector2 in [Vector2(0, -5.5), Vector2(2.6, 0), Vector2(0, 4.5), Vector2(-2.6, 0)]:
					pts.append(at + p * k)
			else:
				for j in 10:
					var r := 4.6 if j % 2 == 0 else 2.0
					pts.append(at + Vector2.UP.rotated(TAU * j / 10.0 + _t) * r * k)
			var line := pts.duplicate()
			line.append(pts[0])
			on.draw_polyline(line, INK, 2.2, true)
			on.draw_colored_polygon(pts, Color("#b8f4ff") if stage == PetGrowth.Stage.CRYSTAL else GOLD)
			if stage == PetGrowth.Stage.CRYSTAL:
				on.draw_line(at + Vector2(0, -4.0) * k, at + Vector2(0, 3.0) * k, Color(1, 1, 1, 0.9), 1.0, true)

	func _halo() -> void:
		var at := Vector2(0, -45.0 + sin(_t * 2.2) * 1.2)
		var ring := PackedVector2Array()
		for i in 25:
			ring.append(at + Vector2(cos(TAU * i / 24.0) * 10.5, sin(TAU * i / 24.0) * 3.4))
		draw_polyline(ring, Color(1.0, 0.9, 0.5, 0.28), 7.0, true)
		draw_polyline(ring, INK, 4.2, true)
		draw_polyline(ring, GOLD, 2.6, true)
		draw_polyline(ring.slice(13, 24), Color("#fffbe0"), 1.2, true)

	func _wing(side: float) -> void:
		var flap := sin(_t * 3.4) * 0.16
		for k: int in [0, 1, 2]:  # (three feathers each, the longest at the top)
			var a := (-0.75 + 0.42 * k + flap * (1.0 - 0.25 * k))
			var dir := Vector2(cos(a) * side, sin(a))
			var root := MID + Vector2(9.0 * side, -1.0 + k * 2.0)
			var long := 19.0 - k * 4.0
			var wide := Vector2(-dir.y, dir.x) * (4.2 - k * 0.5)
			var pts := PackedVector2Array()
			for i in 9:
				var u := float(i) / 8.0
				pts.append(root + dir * long * u + wide * sin(u * PI) * (0.6 + 0.6 * u))
			for i in range(7, 0, -1):
				var u := float(i) / 8.0
				pts.append(root + dir * long * u - wide * sin(u * PI) * (0.6 + 0.6 * u))
			var line := pts.duplicate()
			line.append(pts[0])
			_back.draw_polyline(line, INK, 2.4, true)
			_back.draw_colored_polygon(pts, Color("#fffaf0").lerp(Color("#ffe9b8"), 0.3 * k))


class Solid extends Node3D:
	var stage := 0
	var _t := 0.0
	var _halo: MeshInstance3D
	var _wings: Array[MeshInstance3D] = []
	var _ring: MeshInstance3D

	func _init(s: int) -> void:
		stage = s
		name = "Aura"
		if stage == PetGrowth.Stage.HEAVENLY:
			_halo = _part(PetAura._mesh("halo"), BossModel.material(PetAura.GOLD, true, true, BossModel.Tone.NORMAL))
			var white := BossModel.material(Color("#fff8ea"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#f0d9a0"), "pattern": 3, "cell": 3.0, "amount": 0.35, "ink": 0.6})
			for side: float in [-1.0, 1.0]:
				var w := _part(PetAura._mesh("wing"), white)
				w.position = Vector3(-3.2, 6.4, 3.4 * side)
				w.scale.z = side
				_wings.append(w)
		elif stage == PetGrowth.Stage.STARRY:
			_ring = _part(PetAura._mesh("stars"), BossModel.material(PetAura.GOLD, false, true, BossModel.Tone.NORMAL, {"ink": 0.6}))
		else:
			_ring = _part(PetAura._mesh("shards"), BossModel.material(Color("#9aecff"), false, false, BossModel.Tone.NORMAL, {"accent": Color("#ffffff"), "pattern": 5, "cell": 2.0, "ink": 0.6}))
		_pose()

	func _part(mesh: Mesh, mat: Material) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		return m

	func _process(delta: float) -> void:
		_t += delta
		if is_visible_in_tree():
			_pose()

	func _pose() -> void:
		if _ring != null:
			_ring.position = Vector3(0, 6.0 + sin(_t * 2.0) * 0.5, 0)
			_ring.rotation.y = _t * 1.5
		if _halo != null:
			_halo.position = Vector3(0, 15.4 + sin(_t * 2.2) * 0.35, 0)
			_halo.rotation = Vector3(0, 0, 0.12)
		for i in _wings.size():
			_wings[i].rotation.y = (0.35 + sin(_t * 3.4) * 0.22) * (1.0 if i == 1 else -1.0)


## The shapes, each one mesh, made once: kept for good.
static func _mesh(what: String) -> ArrayMesh:
	if _meshes.has(what):
		return _meshes[what]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match what:
		"halo":
			var t := TorusMesh.new()
			t.inner_radius = 3.1
			t.outer_radius = 4.1
			t.rings = 24
			t.ring_segments = 8
			st.append_from(t, 0, Transform3D.IDENTITY)
		"wing":  # (three feathers fanned back and out: +z the way out from the body)
			var ball := SphereMesh.new()
			ball.radius = 1.0
			ball.height = 2.0
			ball.radial_segments = 12
			ball.rings = 6
			for k in 3:
				var long := 4.6 - k * 0.9
				var turn := Basis(Vector3.RIGHT, -0.75 + 0.5 * k)  # (up and out, then lower ones)
				var size := Basis.from_scale(Vector3(0.55, 1.15 - 0.1 * k, long))
				st.append_from(ball, 0, Transform3D(turn * size, turn * Vector3(0, 0, long * 0.9) + Vector3(-0.3 * k, 0, 0)))
		"stars":
			for i in 4:
				var a := TAU * i / 4.0
				var at := Vector3(cos(a), 0, sin(a)) * 7.6 + Vector3(0, 1.1 if i % 2 == 0 else -0.9, 0)
				_star(st, at, a, 1.5)
		"shards":
			for i in 5:
				var a := TAU * i / 5.0
				var at := Vector3(cos(a), 0, sin(a)) * 7.4 + Vector3(0, 1.0 if i % 2 == 0 else -1.0, 0)
				_gem(st, at, a)
	_meshes[what] = st.commit()
	return _meshes[what]


static func _face(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, mid: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot((a + b + c) / 3.0 - mid) < 0.0:
		n = -n
		var t := b
		b = c
		c = t
	for v: Vector3 in [a, c, b]:  # (clockwise from outside: the engine's front)
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(v)


static func _gem(st: SurfaceTool, at: Vector3, turn: float) -> void:
	var b := Basis(Vector3.UP, -turn)
	var top := at + Vector3(0, 2.2, 0)
	var low := at - Vector3(0, 1.9, 0)
	for i in 4:
		var p := at + b * (Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * 0.95)
		var q := at + b * (Vector3(cos(TAU * (i + 1) / 4.0), 0, sin(TAU * (i + 1) / 4.0)) * 0.95)
		_face(st, top, p, q, at)
		_face(st, low, p, q, at)


## A five-pointed star, puffed out a little, standing face on to the outside.
static func _star(st: SurfaceTool, at: Vector3, turn: float, r: float) -> void:
	var b := Basis(Vector3.UP, -turn)
	for side: float in [-1.0, 1.0]:
		var tip := at + b * Vector3(0.55 * side, 0, 0)
		for i in 10:
			var r0 := r if i % 2 == 0 else r * 0.45
			var r1 := r if i % 2 == 1 else r * 0.45
			var p := at + b * Vector3(0, cos(TAU * i / 10.0) * r0, sin(TAU * i / 10.0) * r0)
			var q := at + b * Vector3(0, cos(TAU * (i + 1) / 10.0) * r1, sin(TAU * (i + 1) / 10.0) * r1)
			_face(st, tip, p, q, at)
