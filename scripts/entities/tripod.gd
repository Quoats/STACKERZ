extends Enemy

## A tripod (Planet Zorb): a tall alien walker on three long legs. When a
## player is close below, it stops and drips goo on them. Stomp the pod on top
## (from a ledge or a friend's head), or spin into its legs to trip it over,
## then stomp it while it's down.

enum S { WALK, DRIP, FALLEN }

var state := S.WALK
var timer := 0.0


func setup() -> void:
	super()
	size = Vector2(56, 108)
	speed = float(prop("speed", 45))
	edge_turn = true
	spin_kills = false
	add_body(Vector2(48, 104))
	set_sprite("tripod", "walk")


func hit_rect() -> Rect2:
	if state == S.FALLEN:
		return Rect2(position + Vector2(-30, -36), Vector2(60, 36))
	return super()


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	timer -= dt
	match state:
		S.WALK:
			walk(dt)
			play("walk")
			var target := nearest_player(3.0 * TILE)
			if target != null and timer <= 0.0 and target.position.y > position.y - 2.0 * TILE:
				state = S.DRIP
				timer = 0.5
		S.DRIP:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if timer <= 0.0:
				var target := nearest_player(5.0 * TILE)
				var vx := 0.0
				if target != null:
					vx = clampf((target.position.x - position.x) * 1.4, -260.0, 260.0)
				world.spawn("ball", position + Vector2(0, -80), {"vx": vx, "vy": -120.0, "gravity": 1300.0, "kind": "venom"})
				Sfx.play(&"bubble", position, 0.6)
				state = S.WALK
				timer = 1.6
		S.FALLEN:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if timer <= 0.0:
				state = S.WALK
				harmful = true
				timer = 1.0
				play("walk")
				Sfx.play(&"beep", position, 0.8)


func hit(how: String, from_x: float) -> void:
	if dying:
		return
	if how == "spin" and state != S.FALLEN:  # tripped over
		state = S.FALLEN
		timer = 2.6
		harmful = false
		play("fallen")
		Sfx.play(&"thud", position, 1.2)
		world.effect("poof", position + Vector2(0, -20))
		return
	super(how, from_x)


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
