extends Enemy

## Sits, then leaps toward the nearest player.

var wait := 1.0


func setup() -> void:
	super()
	size = Vector2(40, 34)
	add_body(Vector2(34, 28))
	set_sprite("hopper_" + ("frog" if theme() in ["meadow", "cave"] else "bunny"), "idle")
	wait = 0.6 + float(id % 5) * 0.2


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	if is_on_floor():
		velocity.x = 0.0
		play("idle")
		wait -= dt
		if wait <= 0.0:
			var target := nearest_player(8.0 * TILE)
			if target != null and target.position.x != position.x:
				dir = signf(target.position.x - position.x)
			velocity = Vector2(dir * 170.0, -720.0)
			wait = 1.4
			play("jump")
	move_and_slide()
	if sprite != null:
		sprite.flip_h = dir > 0.0


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([wait]))
