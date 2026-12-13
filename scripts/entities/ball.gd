extends Enemy

## A thrown or falling projectile. Breaks on terrain; a spin knocks it away.

var gravity := 1200.0


func setup() -> void:
	size = Vector2(18, 18)
	stompable = false
	velocity = Vector2(float(prop("vx", 0.0)), float(prop("vy", 0.0)))
	gravity = float(prop("gravity", 1200.0))
	set_sprite("ball_" + str(prop("kind", "rock")), "spin")
	sprite.offset = Vector2(0, -9)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	velocity.y = minf(velocity.y + gravity * dt, 1100.0)
	position += velocity * dt
	if t > 6.0 or world.level.is_solid_cell(Level.cell_of(position + Vector2(0, -9))):
		alive = false
		world.effect("poof", position + Vector2(0, -9))


func hit(_how: String, _from_x: float) -> void:
	alive = false
	world.effect("poof", position + Vector2(0, -9))
