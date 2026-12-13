extends Entity

## A portcullis `h` tiles tall that slides up while its channel is on.
## With invert set it's the opposite: open until the channel turns on (boss
## arena doors use this to shut behind you).

var h := 3
var open := 0.0
var body: AnimatableBody2D
var shape: CollisionShape2D


func setup() -> void:
	super()
	always_active = true
	h = clampi(int(prop("h", 3)), 1, 12)
	size = Vector2(64, h * TILE)
	body = AnimatableBody2D.new()
	body.collision_layer = 1
	body.sync_to_physics = true
	shape = CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(60, h * TILE)
	shape.shape = r
	shape.position = Vector2(0, -h * TILE * 0.5)
	body.add_child(shape)
	for i in h:
		var s := Sprite2D.new()
		s.texture = Art.tile_texture(theme(), "gate")
		s.position = Vector2(0, -TILE * (i + 0.5))
		body.add_child(s)
	add_child(body)
	open = 1.0 if _wants_open() else 0.0
	_apply()


func _wants_open() -> bool:
	return world.channel(int(prop("channel", 1))) != bool(prop("invert", false))


func tick(dt: float) -> void:
	var before := open
	open = move_toward(open, 1.0 if _wants_open() else 0.0, dt * 1.8)
	if (before == 0.0 and open > 0.0) or (before == 1.0 and open < 1.0):
		Sfx.play(&"gate", position)
	_apply()


func _apply() -> void:
	body.position.y = -open * h * TILE * 0.92
	shape.disabled = open > 0.9


func hit_rect() -> Rect2:
	return Rect2()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(open)
