extends Enemy

## Biting plant living in a pipe. Place it on the LEFT top cell of a pipe.
## It stays down while someone stands right next to the pipe.

const HIDE := 2.0
const RISE := 0.6
const UP := 1.6
const SINK := 0.6
const DEPTH := 60.0

var phase := 0.0
var out_amount := 0.0
var shot := false


func setup() -> void:
	super()
	position.x += TILE * 0.5
	size = Vector2(36, 1)
	stompable = false
	set_sprite("plant", "bite")
	z_index = -1
	phase = float(id % 3) * 0.7


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	var cycle := HIDE + RISE + UP + SINK
	if phase < HIDE and phase + dt >= HIDE:
		for p in world.players:
			if not p.is_dead() and absf(p.position.x - position.x) < 90.0 and p.position.y <= position.y + 4.0:
				return  # someone is camping the pipe: stay down
	phase = fmod(phase + dt, cycle)
	if phase < HIDE:
		out_amount = 0.0
		shot = false
	elif phase < HIDE + RISE:
		out_amount = (phase - HIDE) / RISE
	elif phase < HIDE + RISE + UP:
		out_amount = 1.0
		if bool(prop("fire", false)) and not shot and phase > HIDE + RISE + UP * 0.5:
			shot = true
			var target := nearest_player(10.0 * TILE)
			if target != null:
				var dx := clampf((target.position.x - position.x) * 0.8, -320.0, 320.0)
				world.spawn("ball", position + Vector2(0, -50), {"vx": dx, "vy": -380.0, "kind": "fire"})
	else:
		out_amount = 1.0 - (phase - HIDE - RISE - UP) / SINK
	harmful = out_amount > 0.3
	size.y = maxf(DEPTH * out_amount, 1.0)
	if sprite != null:
		sprite.position.y = DEPTH * (1.0 - out_amount)


func touch(p: Player) -> void:
	if out_amount > 0.3:
		super(p)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([phase, int(shot)]))
