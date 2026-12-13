extends Enemy

## A living lava bubble (World 4). Hides in the lava (or a pit) it's placed in,
## leaps `height` tiles straight up, falls back and waits `period` seconds.
## Too hot to stomp or spin; a star, or a synced pound's shockwave, puts it out.

var home := Vector2.ZERO
var wait := 0.0
var leap_v := 900.0


func setup() -> void:
	super()
	size = Vector2(30, 30)
	home = position
	stompable = false
	spin_kills = false
	throw_kills = false
	leap_v = sqrt(2.0 * GRAVITY * maxf(1.0, float(prop("height", 5))) * TILE)
	wait = float(prop("period", 1.6)) * (0.3 + float(id % 3) * 0.3)
	set_sprite("ember", "burn")


func tick(dt: float) -> void:
	if dying:  # (not tick_death up front: that one puts anything sitting in lava out)
		tick_death(dt)
		return
	if wait > 0.0:
		wait -= dt
		position = home
		velocity = Vector2.ZERO
		if wait <= 0.0:
			velocity.y = -leap_v
	else:
		velocity.y += GRAVITY * dt
		position += velocity * dt
		if velocity.y > 0.0 and position.y >= home.y:
			position = home
			wait = float(prop("period", 1.6))
	if sprite != null:
		sprite.visible = position.y < home.y - 6.0
		sprite.flip_v = velocity.y > 0.0


func hit_rect() -> Rect2:
	return super() if position.y < home.y - 6.0 else Rect2()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(wait)
