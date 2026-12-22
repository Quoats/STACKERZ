class_name CostumeExtras2D extends Node2D

## A costume's pieces on a 2D figure: what the 3D figures build as shapes (Costumes.gear: a cape, ears, a tail,
## horns, a backpack...) and paint alone can't show, drawn flat in the art's style (its colour, a darker
## shade, the ink outline) on the same rig bones as the 3D ones, frame by frame (tools/make_bones2d.py), so a
## vampire's cloak hangs off their shoulders in a level as it does on the islands. Two of these ride the
## sprite: the pieces behind the body (a cape, a tail) and the ones in front. Presentation only.

const INK := Color(0.08, 0.06, 0.11)

static var _bones: Dictionary = {}

var front := true
var pieces: Array[Dictionary] = []   # Costumes.gear entries this one draws
var anim: StringName = &"idle"
var frame := 0
var speed := Vector2.ZERO            # the player's velocity (px/s): a cape streams behind
var _sway := 0.0


static func bones() -> Dictionary:
	if _bones.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gen/bones2d.json"))
		if parsed is Dictionary:
			_bones = parsed
	return _bones


## The pieces `costume` adds that need drawing in 2D, split behind / in front of the body.
static func pieces_of(costume: String) -> Array:
	var back: Array[Dictionary] = []
	var fore: Array[Dictionary] = []
	if costume == "":
		return [back, fore]
	for g: Dictionary in Costumes.gear(costume):
		var kind := str(g.kind)
		if kind == "band" or bool(g.get("paint", false)):
			continue  # (bands and painted panels: the 2D look's paint already shows them)
		if kind == "cape" or float(g.get("forward", 0.0)) < -1.0 or str(g.get("aim", "")) == "back":
			back.append(g)
		else:
			fore.append(g)
	return [back, fore]


## Facing the way the body does, every frame, after the player has turned it (the parent runs first): a turn
## never leaves the cape a frame behind on the old side.
func _process(_delta: float) -> void:
	var spr := get_parent() as AnimatedSprite2D
	if spr == null:
		return
	var flip := -1.0 if spr.flip_h else 1.0
	var k := SpriteLibrary.sheet_scale()
	scale = Vector2(flip, 1.0) * k
	position = Vector2(-SpriteLibrary.FRAME * 0.5 * flip, -SpriteLibrary.FRAME * 0.5) * k
	if spr.animation != anim or spr.frame != frame:
		anim = spr.animation
		frame = spr.frame
		queue_redraw()


func show_frame(p_anim: StringName, p_frame: int, p_speed: Vector2, dt: float) -> void:
	var want := clampf(-absf(p_speed.x) / 420.0, -1.0, 0.0) * 0.55 + clampf(p_speed.y / 900.0, -0.4, 0.4) * 0.3
	_sway = lerpf(_sway, want, 1.0 - exp(-8.0 * dt))
	if p_anim != anim or p_frame != frame or not is_equal_approx(p_speed.x, speed.x):
		anim = p_anim
		frame = p_frame
		speed = p_speed
		queue_redraw()


## Capsule `i`'s ends in this frame, rig units (y up).
func _ends(i: int) -> Array:
	var b := bones()
	var a: Array = b.get("anims", {}).get(String(anim), [0, 1])
	var k := int(a[0]) + clampi(frame, 0, int(a[1]) - 1)
	var frames: Array = b.get("frames", [])
	if k < 0 or k >= frames.size():
		return []
	var f: Array = frames[k]
	var j := i * 6
	if j + 5 >= f.size():
		return []
	return [Vector3(f[j], f[j + 1], f[j + 2]), Vector3(f[j + 3], f[j + 4], f[j + 5])]


## Rig units -> this node's pixels (the 2D frame's, y down).
func _px(v: Vector3) -> Vector2:
	var o: Array = bones().get("origin", [64, 112])
	return Vector2(float(o[0]) + v.x, float(o[1]) - v.y)


func _draw() -> void:
	var facing := String(anim).begins_with("dance_")  # (a dance faces you: ahead and behind are toward you and away)
	for g in pieces:
		if facing and str(g.get("aim", "")) == "back" and str(g.kind) != "cape":
			continue  # (a tail: hidden behind them)
		var i := RigModel.PART_OF.find(int(g.part))
		var e := _ends(i)
		if e.is_empty():
			continue
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		var y := (b - a).normalized() if a.distance_to(b) > 0.01 else Vector3.UP
		var x := Vector3(1, 0, 0) - y * y.x
		x = x.normalized() if x.length() > 0.01 else Vector3(0, -1, 0)
		var at3 := a + y * (float(g.t) * a.distance_to(b)) + x * (0.0 if facing else float(g.get("forward", 0.0)))
		var at := _px(at3)
		var size: Vector3 = g.get("size", Vector3.ONE)
		var col: Color = g.colour
		match str(g.kind):
			"cape":
				_cape(at, size, col)
				if facing:  # (from the front it shows on both sides)
					draw_set_transform(Vector2(at.x * 2.0, 0.0), 0.0, Vector2(-1.0, 1.0))
					_cape(at, size, col)
					draw_set_transform(Vector2.ZERO)
			"sphere":
				_blob(at, Vector2(size.x, size.y), _px(at3 + y) - at, col)
			"box":
				var up := (_px(at3 + y) - at).normalized()
				var side := Vector2(-up.y, up.x)
				var hw := side * size.x * 0.5
				var hh := up * size.y * 0.5
				_shape(PackedVector2Array([at - hw - hh, at + hw - hh, at + hw + hh, at - hw + hh]), col)
			"cone":
				var dir := y
				match str(g.get("aim", "")):
					"back": dir = (-x * 1.0 - y * 0.25).normalized()
					"front": dir = (x * 1.0 - y * 0.1).normalized() if not facing else -y * 0.35
					"down": dir = -y
					"out": dir = (y * 0.5).normalized()
				var tip := _px(at3 + dir * size.y)
				var along := (tip - at).normalized()
				var side2 := Vector2(-along.y, along.x) * size.x
				_shape(PackedVector2Array([at - side2, tip, at + side2]), col)


## A cape seen side-on: gathered at the shoulders, falling open behind, streaming back as they run.
func _cape(top: Vector2, size: Vector3, col: Color) -> void:
	var length := size.y
	var flare := maxf(size.x * 0.8, 4.0)
	var lean := _sway  # (-: blown back)
	var pts := PackedVector2Array()
	const N := 6
	for k in N + 1:  # the front edge, down against the back
		var v := float(k) / N
		var ang := lean * v * 1.3
		pts.append(top + Vector2(-1.0 - v * 1.5 + sin(ang) * length * v, cos(ang) * length * v))
	for k in range(N, -1, -1):  # the back edge, up from the hem
		var v := float(k) / N
		var ang := lean * v * 1.3
		var out := 2.5 + flare * smoothstep(0.0, 0.7, v) + sin(v * 9.0 + frame) * 0.6 * v
		pts.append(top + Vector2(-out + sin(ang) * length * v, cos(ang) * length * v - (0.0 if k < N else 0.0)))
	_shape(pts, col)
	# a fold line down it
	var fold := PackedVector2Array()
	for k in N:
		var v := float(k + 1) / N
		var ang := lean * v * 1.3
		fold.append(top + Vector2(-2.0 - flare * 0.45 * smoothstep(0.0, 0.6, v) + sin(ang) * length * v, cos(ang) * length * v))
	draw_polyline(fold, col.darkened(0.35), 1.0)


func _blob(at: Vector2, radii: Vector2, up: Vector2, col: Color) -> void:
	var u := up.normalized() if up.length() > 0.01 else Vector2.UP
	var s := Vector2(-u.y, u.x)
	var pts := PackedVector2Array()
	for k in 14:
		var t := TAU * k / 14.0
		pts.append(at + s * cos(t) * radii.x + u * sin(t) * radii.y)
	_shape(pts, col)


## A filled shape in the art's style: its colour, a shade along its lower half, the ink outline.
func _shape(pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 3:
		return
	if Geometry2D.triangulate_polygon(pts).is_empty():
		return
	draw_colored_polygon(pts, col)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, INK, 1.0)
