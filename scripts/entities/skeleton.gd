extends Enemy

## A skeleton. Stomping or spinning it only knocks it into a heap of bones that
## shakes and pulls itself back together a few seconds later. A thrown friend,
## a shell or a star break it for good.

const PILE_TIME := 3.2
const SHAKE_TIME := 0.9
const RISE_TIME := 0.3

var pile_t := 0.0     # > 0 while it lies in a heap


func setup() -> void:
	super()
	size = Vector2(36, 44)
	speed = float(prop("speed", 70))
	edge_turn = bool(prop("edge_turn", true))
	add_body(Vector2(30, 40))
	set_sprite("skeleton", "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	if pile_t > 0.0:
		pile_t -= dt
		velocity.x = 0.0
		velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
		move_and_slide()
		if pile_t <= 0.0:
			harmful = true
			stompable = true
			play("walk")
			Sfx.play(&"thud", position, 1.6)
		elif pile_t < RISE_TIME:
			play("rise")
		elif pile_t < SHAKE_TIME:
			play("shake")
		return
	walk(dt)


func stomped(_p: Player) -> void:
	_collapse()


func hit(how: String, from_x: float) -> void:
	if dying:
		return
	if how == "spin" or how == "bump":
		_collapse()
		return
	flip_die(signf(position.x - from_x))


func _collapse() -> void:
	if pile_t > 0.0:
		return
	pile_t = PILE_TIME
	harmful = false
	stompable = false
	play("pile")
	Sfx.play(&"stomp", position, 0.7)


func touch(p: Player) -> void:
	if pile_t > 0.0 and not p.has_star() and not p.thrown:
		return  # a harmless heap (until it isn't)
	super(p)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(pile_t)
