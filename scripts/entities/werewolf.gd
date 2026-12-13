extends Enemy

## A werewolf (the Spooky Hollow woods). Prowls fast; when a player is near and
## about level with it, it howls, then pounces in a long leap at them and lands
## dazed for a moment. A spin only shoves it back: stomp it, pound it or throw
## a friend at it.

enum S { PROWL, HOWL, LEAP, DAZED }

var state := S.PROWL
var timer := 0.0


func setup() -> void:
	super()
	size = Vector2(46, 46)
	speed = float(prop("speed", 95))
	edge_turn = true
	spin_kills = false
	add_body(Vector2(40, 42))
	set_sprite("werewolf", "run")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	timer -= dt
	match state:
		S.PROWL:
			walk(dt)
			play("run")
			var target := nearest_player(6.0 * TILE)
			if target != null and timer <= 0.0 and absf(target.position.y - position.y) < 2.0 * TILE and is_on_floor():
				state = S.HOWL
				timer = 0.5
				dir = signf(target.position.x - position.x) if target.position.x != position.x else dir
				play("howl")
				Sfx.play(&"roar", position, 1.7)
		S.HOWL:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if timer <= 0.0:
				state = S.LEAP
				velocity = Vector2(dir * 520.0, -760.0)
				play("leap")
		S.LEAP:
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if is_on_floor() and velocity.y >= 0.0:
				state = S.DAZED
				timer = 0.8
				velocity.x = 0.0
				play("howl")
		S.DAZED:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if timer <= 0.0:
				state = S.PROWL
				timer = 1.2  # before it can pounce again
	if sprite != null:
		sprite.flip_h = dir > 0.0


func hit(how: String, from_x: float) -> void:
	if dying:
		return
	if how == "spin":  # shoved back, not beaten
		dir = signf(position.x - from_x) if position.x != from_x else -dir
		velocity = Vector2(dir * 320.0, -300.0)
		state = S.LEAP
		return
	super(how, from_x)


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
