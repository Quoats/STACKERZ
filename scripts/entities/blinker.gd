extends Enemy

## A blinker (Planet Zorb): a one-eyed alien that teleports. It walks, and
## every `period` seconds blinks out and pops back in right beside the nearest
## player (where there's floor to stand on). Harmless while it fades in and
## out. Stomp it, spin it.

enum S { WALK, OUT, IN }

var state := S.WALK
var timer := 2.0


func setup() -> void:
	super()
	size = Vector2(36, 40)
	speed = float(prop("speed", 60))
	edge_turn = true
	add_body(Vector2(30, 36))
	set_sprite("blinker", "walk")
	timer = float(prop("period", 3.0)) + float(id % 3) * 0.5


func hit_rect() -> Rect2:
	return Rect2() if state != S.WALK else super()


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	timer -= dt
	match state:
		S.WALK:
			walk(dt)
			play("walk")
			if timer <= 0.0:
				var target := nearest_player(10.0 * TILE)
				if target != null and _spot_by(target) != Vector2.INF:
					state = S.OUT
					timer = 0.4
					harmful = false
					play("blink")
					Sfx.play(&"beam_out", position, 1.6)
				else:
					timer = 1.0
		S.OUT:
			velocity = Vector2.ZERO
			if timer <= 0.0:
				var target := nearest_player(12.0 * TILE)
				var at := _spot_by(target) if target != null else Vector2.INF
				if at != Vector2.INF:
					world.effect("sparkle", position + Vector2(0, -20))
					position = at
					dir = signf(target.position.x - position.x) if target.position.x != position.x else dir
				state = S.IN
				timer = 0.45
				Sfx.play(&"beam_in", position, 1.6)
		S.IN:
			velocity = Vector2.ZERO
			if timer <= 0.0:
				state = S.WALK
				harmful = true
				timer = float(prop("period", 3.0))
	if sprite != null:
		sprite.flip_h = dir > 0.0
		sprite.modulate.a = 0.4 if state != S.WALK else 1.0


## A spot to land next to `p`: floor under it, no wall in it, 2 tiles behind or ahead.
func _spot_by(p: Player) -> Vector2:
	var feet: float = p.position.y + Tuning.FEET_Y
	for off in [-2.0, 2.0, -3.0, 3.0]:
		var x: float = p.position.x + off * TILE
		var c := Level.cell_of(Vector2(x, feet - 8.0))
		if world.level.is_solid_cell(c) or world.level.is_solid_cell(c + Vector2i(0, -1)):
			continue
		if world.level.can_stand_at(Vector2(x, feet + 8.0)):
			return Vector2(float(c.x) * TILE + TILE * 0.5, float(c.y + 1) * TILE)
	return Vector2.INF


func stomped(_p: Player) -> void:
	squash()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
