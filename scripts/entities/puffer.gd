extends Enemy

## A pufferfish on little legs. When a player comes within NEAR it puffs up into
## a spiky ball for a while: then stomping or spinning it hurts (throw a friend
## at it, or wait). Deflated, it's easy to stomp.

const NEAR := 2.5 * 64.0
const PUFF_TIME := 2.2
const REST := 1.2

var puffed := 0.0
var rest := 0.0


func setup() -> void:
	super()
	speed = float(prop("speed", 45))
	edge_turn = bool(prop("edge_turn", true))
	add_body(Vector2(32, 28))
	set_sprite("puffer", "walk")
	_shape(false)


func _shape(big: bool) -> void:
	size = Vector2(56, 56) if big else Vector2(40, 34)
	stompable = not big
	spin_kills = not big
	play("puff" if big else "walk")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	rest = maxf(rest - dt, 0.0)
	if puffed > 0.0:
		puffed = maxf(puffed - dt, 0.0)
		velocity.x = 0.0
		velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
		move_and_slide()
		if puffed == 0.0:
			_shape(false)
			rest = REST
		return
	walk(dt)
	if rest <= 0.0 and nearest_player(NEAR) != null:
		puffed = PUFF_TIME
		_shape(true)
		Sfx.play(&"puff", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([puffed, rest]))
