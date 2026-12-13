extends Enemy

## A boar. It paces about until it sees a player on its own level ahead of it,
## paws the ground (snort!) and charges. A wall knocks it dazed for a moment;
## a ledge makes it skid to a stop. Stomp it, spin it, throw a friend at it.

enum S { WALK, WINDUP, CHARGE, DAZED }

const SIGHT := 7.0 * 64.0
const WINDUP := 0.55
const CHARGE_SPEED := 430.0
const CHARGE_TIME := 2.2
const DAZE := 1.3

var state := S.WALK
var state_t := 0.0


func setup() -> void:
	super()
	size = Vector2(52, 40)
	speed = float(prop("speed", 50))
	edge_turn = bool(prop("edge_turn", true))
	add_body(Vector2(46, 34))
	set_sprite("charger", "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	state_t += dt
	match state:
		S.WALK:
			walk(dt)
			if is_on_floor() and _spotted() != null:
				_to(S.WINDUP, "windup")
				Sfx.play(&"snort", position)
		S.WINDUP:
			_stand(dt)
			if state_t >= WINDUP:
				_to(S.CHARGE, "charge")
		S.CHARGE:
			velocity.x = dir * CHARGE_SPEED
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			var ahead := position + Vector2(dir * (size.x * 0.5 + 6.0), 8.0)
			if is_on_wall():
				_to(S.DAZED, "dazed")
				dir = -dir
				Sfx.play(&"thud", position)
				world.shake(3.0)
			elif state_t >= CHARGE_TIME or (is_on_floor() and not world.level.can_stand_at(ahead)):
				_to(S.WALK, "walk")
		S.DAZED:
			_stand(dt)
			if state_t >= DAZE:
				_to(S.WALK, "walk")
	if sprite != null:
		sprite.flip_h = dir > 0.0


## A player on about the same floor, in front of it and close enough.
func _spotted() -> Player:
	for p in world.players:
		if p.is_dead():
			continue
		var dx := p.position.x - position.x
		if signf(dx) == dir and absf(dx) < SIGHT and absf(p.position.y + Tuning.FEET_Y - position.y) < 40.0:
			return p
	return null


func _stand(dt: float) -> void:
	velocity.x = 0.0
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()


func _to(s: S, anim: String) -> void:
	state = s
	state_t = 0.0
	play(anim)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, state_t]))
