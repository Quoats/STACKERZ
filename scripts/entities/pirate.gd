extends Enemy

## A peg-legged pirate (Pirate Cove). Stomps up and down the deck; when a
## player is close ahead on its level, it lunges with its cutlass, then pauses
## to catch its breath. Stomp it, spin it, throw a friend at it.

enum S { WALK, LUNGE, REST }

var state := S.WALK
var timer := 0.0


func setup() -> void:
	super()
	size = Vector2(44, 52)
	speed = float(prop("speed", 55))
	edge_turn = true
	add_body(Vector2(36, 48))
	set_sprite("pirate", "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	timer -= dt
	match state:
		S.WALK:
			walk(dt)
			play("walk")
			var target := nearest_player(3.5 * TILE)
			if target != null and timer <= 0.0 and absf(target.position.y - position.y) < TILE:
				var side := signf(target.position.x - position.x)
				if side != 0.0:
					dir = side
				state = S.LUNGE
				timer = 0.35
				play("lunge")
				Sfx.play(&"spin", position, 1.4)
		S.LUNGE:
			velocity.x = dir * 430.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if timer <= 0.0 or is_on_wall():
				state = S.REST
				timer = 0.6
		S.REST:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if timer <= 0.0:
				state = S.WALK
				timer = 1.0
	if sprite != null:
		sprite.flip_h = dir > 0.0


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
