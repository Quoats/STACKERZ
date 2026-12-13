extends Entity

## A solid cannon that fires bullets toward the nearest player's side.

var cooldown := 1.0
var flash := 0.0


func setup() -> void:
	super()
	size = Vector2(64, 64)
	var sb := StaticBody2D.new()
	sb.collision_layer = 1
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(64, 64)
	cs.shape = r
	cs.position = Vector2(0, -32)
	sb.add_child(cs)
	add_child(sb)
	set_sprite("cannon", "idle")
	cooldown = 1.0 + float(id % 3) * 0.5


func tick(dt: float) -> void:
	flash = maxf(flash - dt, 0.0)
	play("fire" if flash > 0.0 else "idle")
	cooldown -= dt
	if cooldown > 0.0:
		return
	var best: Player = null
	var best_d := 14.0 * TILE
	for p in world.players:
		var d := absf(p.position.x - position.x)
		if not p.is_dead() and d < best_d and d > 80.0:
			best = p
			best_d = d
	if best == null:
		cooldown = 0.5
		return
	cooldown = float(prop("period", 3.0))
	flash = 0.2
	var d := signf(best.position.x - position.x)
	world.spawn("bullet", position + Vector2(d * 40.0, -20.0), {"dir": d})
	Sfx.play(&"cannon", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([cooldown]))
