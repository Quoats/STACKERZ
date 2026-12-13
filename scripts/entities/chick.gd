extends Enemy

## A cluckling: one of King Clucksworth's tiny hens, a little brown copy of the King scurrying about his
## coop. Faster than a walker and goes for the nearest player; stomp it, spin it, throw a friend at it.

const SCALE := 0.3                      # (the King's own sheet, this small)
const TINT := Color(1.0, 0.8, 0.6)      # a brown hen, not the white King


func setup() -> void:
	super()
	size = Vector2(30, 28)
	speed = float(prop("speed", 120))
	add_body(Vector2(26, 24))
	set_sprite("king_chicken", "strut")
	sprite.scale = Vector2.ONE * SCALE
	sprite.modulate = TINT


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	walk(dt)
