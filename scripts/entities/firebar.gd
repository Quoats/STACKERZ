extends Entity

## A block with a rotating chain of fireballs. Can't be destroyed; don't touch.

var length := 4
var turn := 90.0
var balls: Array[AnimatedSprite2D] = []


func setup() -> void:
	position = Level.anchor(cell()) + Vector2(0, -32)
	length = clampi(int(prop("length", 4)), 1, 10)
	turn = float(prop("speed", 90))
	var span := (length * 20.0 + 30.0) * 2.0
	size = Vector2(span, span)
	var sb := StaticBody2D.new()
	sb.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(64, 64)
	cs.shape = r
	sb.add_child(cs)
	add_child(sb)
	var block := Sprite2D.new()
	block.texture = Art.tile_texture(theme(), "used")
	add_child(block)
	for i in length:
		var b := Art.sprite("ball_fire", "spin")
		b.offset = Vector2.ZERO
		b.z_index = 2
		add_child(b)
		balls.append(b)
	_place()


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(_dt: float) -> void:
	_place()


func _place() -> void:
	var a := deg_to_rad(turn) * t
	for i in balls.size():
		balls[i].position = Vector2(DetMath.cos(a), DetMath.sin(a)) * (i * 20.0 + 26.0)


func bot_hazard() -> Rect2:  # (where its chain is right now)
	var r := hit_rect()
	for b in balls:
		r = r.expand(position + (b as Node2D).position)
	return r.grow(14.0)


func touch(p: Player) -> void:
	var r := p.body_rect()
	for b in balls:
		var c := position + b.position
		var closest := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
		if closest.distance_to(c) < 12.0:
			p.hurt()
			return
