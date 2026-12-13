extends Enemy

## A hawk perched up high (place it where it should sit). When a player passes
## underneath within REACH sideways, it swoops at where they were, then flies
## back up to its perch to wait again. Stomp it, spin it.

enum S { PERCH, SWOOP, RETURN }

const SWOOP_SPEED := 400.0
const RETURN_SPEED := 200.0
const REACH := 4.0 * 64.0
const REST := 1.0

var state := S.PERCH
var perch := Vector2.ZERO
var target := Vector2.ZERO
var rest := 0.0


func setup() -> void:
	super()
	size = Vector2(40, 32)
	perch = position
	set_sprite("diver", "perch")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	match state:
		S.PERCH:
			rest = maxf(rest - dt, 0.0)
			position = perch
			velocity = Vector2.ZERO
			if rest > 0.0:
				return
			for p in world.players:
				if not p.is_dead() and p.position.y > position.y + 32.0 and absf(p.position.x - position.x) < REACH:
					target = p.position + Vector2(0, 8.0)
					state = S.SWOOP
					play("dive")
					Sfx.play(&"flutter", position, 1.4)
					break
		S.SWOOP:
			_fly_to(target, SWOOP_SPEED, dt)
			if position.distance_to(target) < 6.0:
				state = S.RETURN
				play("fly")
		S.RETURN:
			_fly_to(perch, RETURN_SPEED, dt)
			if position.distance_to(perch) < 4.0:
				state = S.PERCH
				rest = REST
				play("perch")


func _fly_to(goal: Vector2, spd: float, dt: float) -> void:
	var prev := position
	position = position.move_toward(goal, spd * dt)
	velocity = (position - prev) / dt
	if sprite != null and absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x > 0.0


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, target.x, target.y, rest]))
