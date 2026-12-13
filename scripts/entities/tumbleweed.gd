extends Enemy

## A tumbleweed (the Wild West). Bounds along the ground in big hops, turning
## at walls. Prickly to touch; stomp it or spin it to scatter it.

var hop_t := 0.0


func setup() -> void:
	super()
	size = Vector2(36, 36)
	speed = float(prop("speed", 150))
	add_body(Vector2(30, 30))
	set_sprite("tumbleweed", "roll")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	velocity.x = dir * speed
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()
	if is_on_wall():
		dir = -dir
	hop_t -= dt
	if is_on_floor() and hop_t <= 0.0:
		velocity.y = -420.0 - float(id % 3) * 60.0
		hop_t = 0.25
	if sprite != null:
		sprite.rotation += dir * dt * 8.0


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(hop_t)
