extends Enemy

## A big slime that hops along. Stomp it and it splits into two small ones that
## spring apart (those squash as usual). size: 2 = big, 1 = small.

const GRACE := 0.3  # a fresh half can't be hit until it has sprung clear

var big := true
var hop_t := 0.0
var grace := 0.0


func setup() -> void:
	super()
	big = int(prop("size", 2)) >= 2
	speed = 40.0 if big else 75.0
	size = Vector2(56, 46) if big else Vector2(30, 26)
	add_body(Vector2(50, 40) if big else Vector2(26, 22))
	set_sprite("splitter", "walk")
	if not big:
		sprite.scale = Vector2(0.55, 0.55)
	hop_t = 0.5 + float(id % 4) * 0.25
	velocity.y = float(prop("vy", 0.0))
	grace = GRACE if velocity.y < 0.0 else 0.0


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	grace = maxf(grace - dt, 0.0)
	walk(dt)
	if is_on_floor():
		hop_t -= dt
		if hop_t <= 0.0:
			velocity.y = -380.0 if big else -460.0
			hop_t = 1.3 if big else 0.9
	play("walk" if is_on_floor() else "hop")


func touch(p: Player) -> void:
	if grace > 0.0:
		return
	super(p)


func stomped(_p: Player) -> void:
	if not big:
		squash()
		return
	dying = true  # (nobody else gets to stomp the same slime this tick)
	harmful = false
	alive = false
	Sfx.play(&"stomp", position)
	world.effect("poof", position + Vector2(0, -24))
	for side: float in [-1.0, 1.0]:
		world.spawn("splitter", position + Vector2(side * 18.0, -4.0), {"size": 1, "dir": side, "vy": -420.0})


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([int(big), hop_t, grace]))
