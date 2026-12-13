extends Entity

## A platform that ping-pongs along a path. `path` is "dx,dy dx,dy ..." in
## tiles from where it was placed. With a channel set it only moves while that
## channel is on (a plate, lever or helper powers it).

var w := 3
var origin := Vector2.ZERO
var path: Array[Vector2] = []
var speed := 100.0
var target := 1
var step_dir := 1
var body: AnimatableBody2D


func setup() -> void:
	early = true
	always_active = true
	w = clampi(int(prop("w", 3)), 1, 12)
	speed = float(prop("speed", 100))
	var c := cell()
	origin = Vector2(c.x * TILE + w * TILE * 0.5, c.y * TILE + 12)
	path = parse_path(str(prop("path", "0,0 4,0")))
	position = origin + path[0]
	size = Vector2(w * TILE, 24)
	body = make_platform(self, w, "mover")


static func parse_path(s: String) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for part in s.split(" ", false):
		var xy := part.split(",")
		if xy.size() == 2:
			out.append(Vector2(float(xy[0]), float(xy[1])) * TILE)
	if out.is_empty():
		out.append(Vector2.ZERO)
	return out


## Solid platform body + tile sprites, `w` tiles wide, 24 px tall, centered on `owner_node`.
static func make_platform(owner_node: Node2D, width: int, pieces: String) -> AnimatableBody2D:
	var b := AnimatableBody2D.new()
	b.collision_layer = 1
	b.sync_to_physics = true
	# Top-level so it moves by its own transform: sync_to_physics ignores parent moves.
	b.top_level = true
	b.position = owner_node.position
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(width * TILE, 24)
	cs.shape = r
	cs.name = "Shape"
	b.add_child(cs)
	owner_node.add_child(b)
	var theme_name: String = (owner_node as Entity).theme()
	for i in width:
		var piece := "S" if width == 1 else ("L" if i == 0 else ("R" if i == width - 1 else "M"))
		var s := Sprite2D.new()
		s.texture = Art.tile_texture(theme_name, "%s_%s" % [pieces, piece])
		s.position = Vector2((i - (width - 1) * 0.5) * TILE, 20)
		b.add_child(s)
	return b


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	var ch := int(prop("channel", 0))
	if ch > 0 and not world.channel(ch):
		return
	if path.size() < 2:
		return
	var goal := origin + path[target]
	var stride := speed * dt
	if position.distance_to(goal) <= stride:
		position = goal
		if target + step_dir < 0 or target + step_dir >= path.size():
			step_dir = -step_dir
		target += step_dir
	else:
		position = position.move_toward(goal, stride)
	body.position = position


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([target, step_dir]))
