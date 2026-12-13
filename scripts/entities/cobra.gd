extends Enemy

## A desert cobra. Lies coiled until a player comes within `range` tiles, then
## rears up and spits venom in an arc at them every `period` seconds. Stomp it,
## spin it.

enum S { COILED, RISE, SPIT }

var state := S.COILED
var timer := 0.0


func setup() -> void:
	super()
	size = Vector2(40, 44)
	add_body(Vector2(34, 40))
	set_sprite("cobra", "idle")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	velocity.x = 0.0
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()
	timer -= dt
	var target := nearest_player(float(prop("range", 7)) * TILE)
	if target != null and absf(target.position.x - position.x) > 8.0:
		dir = signf(target.position.x - position.x)
	match state:
		S.COILED:
			play("idle")
			if target != null and timer <= 0.0:
				state = S.RISE
				timer = 0.45
				play("rise")
				Sfx.play(&"puff", position, 1.6)
		S.RISE:
			if timer <= 0.0:
				state = S.SPIT
				timer = 0.3
				play("spit")
				var vx := 0.0
				if target != null:
					vx = clampf((target.position.x - position.x) * 1.05, -420.0, 420.0)
				world.spawn("ball", position + Vector2(dir * 18.0, -36.0),
					{"vx": vx, "vy": -420.0, "gravity": 1100.0, "kind": "venom"})
				Sfx.play(&"throw", position, 1.5)
		S.SPIT:
			if timer <= 0.0:
				state = S.COILED
				timer = float(prop("period", 2.0))
	if sprite != null:
		sprite.flip_h = dir > 0.0


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
