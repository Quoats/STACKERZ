extends Enemy

## A Wild West bandit. Stands its ground; when a player is about level with it
## and within `range` tiles, it draws (a short tell) and fires a bullet
## straight ahead, every `period` seconds. Stomp it, spin it.

enum S { IDLE, AIM, SHOT }

var state := S.IDLE
var timer := 0.6


func setup() -> void:
	super()
	size = Vector2(44, 52)
	add_body(Vector2(36, 48))
	set_sprite("bandit", "idle")
	timer = 0.6 + float(id % 3) * 0.4


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	velocity.x = 0.0
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()
	timer -= dt
	var target := nearest_player(float(prop("range", 8)) * TILE)
	match state:
		S.IDLE:
			play("idle")
			if target != null:
				if absf(target.position.x - position.x) > 8.0:
					dir = signf(target.position.x - position.x)
				if timer <= 0.0 and absf(target.position.y - position.y) < 1.5 * TILE:
					state = S.AIM
					timer = 0.55
					play("aim")
					Sfx.play(&"beep", position, 0.6)
		S.AIM:
			if timer <= 0.0:
				world.spawn("ball", position + Vector2(dir * 34.0, -30.0),
					{"vx": dir * 560.0, "vy": 0.0, "gravity": 0.0, "kind": "pellet"})
				Sfx.play(&"cannon", position, 1.9)
				play("shoot")
				state = S.SHOT
				timer = 0.3
		S.SHOT:
			if timer <= 0.0:
				state = S.IDLE
				timer = float(prop("period", 1.8))
	if sprite != null:
		sprite.flip_h = dir > 0.0


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
