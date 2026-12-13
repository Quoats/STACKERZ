extends Enemy

## A dragon whelp (World 4). Hovers on a lazy figure-eight like a flyer and,
## every `period` seconds, turns to the nearest player in range and spits a
## fireball at them. Stomp it, spin it, throw a friend at it.

var origin := Vector2.ZERO
var span := 192.0
var period := 2.6
var spit_t := 0.0


func setup() -> void:
	super()
	size = Vector2(48, 34)
	origin = position + Vector2(0, -20)
	span = float(prop("range", 3)) * TILE
	period = maxf(0.8, float(prop("period", 2.6)))
	spit_t = period * 0.5 + float(id % 4) * 0.3
	set_sprite("drake", "fly")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	var prev := position
	position = origin + Vector2(DetMath.sin(t * 1.1) * span * 0.5, DetMath.sin(t * 2.2) * 18.0)
	velocity = (position - prev) * 60.0
	var target := nearest_player(9.0 * TILE)
	spit_t -= dt
	if spit_t <= 0.25 and target != null:
		play("spit")
	if spit_t <= 0.0:
		spit_t = period
		if target != null:
			var mouth := position + Vector2(signf(target.position.x - position.x) * 22.0, -18.0)
			var v := (target.position + Vector2(0, -20) - mouth).normalized() * 420.0
			world.spawn("ball", mouth, {"vx": v.x, "vy": v.y, "kind": "fire", "gravity": 120.0})
			Sfx.play(&"throw", mouth, 1.4)
		play("fly")
	if sprite != null:
		if target != null:
			sprite.flip_h = target.position.x > position.x
		elif absf(velocity.x) > 1.0:
			sprite.flip_h = velocity.x > 0.0


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(spit_t)
