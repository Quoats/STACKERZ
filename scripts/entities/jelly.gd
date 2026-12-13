extends Enemy

## A jellyfish drifting up and down `range` tiles (and a little side to side).
## Its tentacles sting, but its bell is bouncy: land on it and it throws you
## high (hold jump for more), unhurt. Spin it, throw a friend or kick a shell at
## it to pop it.

const BOUNCE := -1050.0
const BOUNCE_HELD := -1300.0

var origin := Vector2.ZERO
var span := 128.0
var squish := 0.0


func setup() -> void:
	super()
	size = Vector2(44, 54)
	stompable = false
	origin = position
	span = maxf(0.0, float(prop("range", 2))) * TILE
	set_sprite("jelly", "float")
	z_index = 3


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	squish = maxf(squish - dt, 0.0)
	var prev := position
	position = origin + Vector2(DetMath.sin(t * 0.7) * 12.0, -(0.5 - 0.5 * DetMath.cos(t * 1.3)) * span)
	velocity = (position - prev) / dt
	play("squish" if squish > 0.0 else "float")


func touch(p: Player) -> void:
	if dying:
		return
	if p.has_star() or p.thrown or p.rolling_attack() or p.ramming():
		hit("throw", p.position.x)
		return
	if p.can_stomp(hit_rect().position.y + 12.0):
		p.launch(BOUNCE_HELD if p.input.is_held(InputFrame.JUMP) else BOUNCE)
		squish = 0.25
		Sfx.play(&"bounce", position)
		return
	p.hurt()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(squish)
