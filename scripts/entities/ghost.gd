extends Enemy

## A ghost. It creeps after the nearest player whenever their back is turned,
## and stops to hide its face while they look at it. Floats through walls.
## Stomping does nothing (it hurts); spin, a thrown friend or a star banish it.

const SPEED := 150.0
const ACCEL := 220.0
const SIGHT := 1100.0

var shy := false


func setup() -> void:
	super()
	size = Vector2(40, 36)
	stompable = false
	if not def.has("px"):
		position.y -= 8.0
	set_sprite("ghost", "chase")
	z_index = 5


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	var target := nearest_player(SIGHT)
	var bob := DetMath.sin(t * 3.0) * 12.0
	if target == null:
		velocity = velocity.move_toward(Vector2(0, bob), ACCEL * dt)
	else:
		var to := target.position + Vector2(0, -30) - position
		# the target is looking at us: freeze
		shy = to.x != 0.0 and signf(-to.x) == float(target.facing)
		if shy:
			velocity = velocity.move_toward(Vector2.ZERO, ACCEL * 2.0 * dt)
		else:
			velocity = velocity.move_toward(to.normalized() * SPEED, ACCEL * dt)
		if absf(to.x) > 2.0 and not shy:
			sprite.flip_h = to.x > 0.0
	position += (velocity + Vector2(0, bob * 0.5)) * dt
	play("shy" if shy else "chase")


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(shy))
