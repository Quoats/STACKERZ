extends Enemy

## Flies straight. Stomp it to drop it.


func setup() -> void:
	size = Vector2(32, 24)
	dir = float(prop("dir", 1.0))
	set_sprite("bullet", "fly")
	sprite.flip_h = dir < 0.0


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	position.x += dir * 240.0 * dt
	if t > 10.0:
		alive = false


func stomped(_p: Player) -> void:
	flip_die(0.0)
