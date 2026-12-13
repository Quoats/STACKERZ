extends Enemy

## Covered in spikes: stomping or spinning it hurts you. Throw a friend at it,
## kick a shell into it, or use a star.


func setup() -> void:
	super()
	size = Vector2(40, 32)
	speed = float(prop("speed", 50))
	stompable = false
	spin_kills = false
	add_body(Vector2(34, 28))
	set_sprite("spiky_" + ("hedgehog" if theme() in ["meadow", "cave", "haunt", "manor"] else "icespike"), "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	walk(dt)
