extends Entity

## A Blaster bolt (the alien power-up): flies straight ahead and knocks out the
## first enemy it touches. Stops at walls; fizzles out after Tuning.BLASTER_LIFE.

var dir := 1.0
var life := 0.0


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(34, 12)
	dir = signf(float(prop("dir", 1.0))) if float(prop("dir", 1.0)) != 0.0 else 1.0
	life = Tuning.BLASTER_LIFE
	set_sprite("laser", "fly")
	sprite.offset = Vector2.ZERO
	sprite.flip_h = dir < 0.0


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	position.x += dir * Tuning.BLASTER_SPEED * dt
	life -= dt
	if life <= 0.0 or world.level.is_solid_cell(Level.cell_of(position)):
		alive = false
		world.effect("poof", position)
		return
	var r := hit_rect()
	for e in world.entities:
		if e is Enemy and e.alive and e.active and not e.dying and r.intersects(e.hit_rect()):
			e.power_hit(position.x)
			world.credit_kill(world._player(int(prop("owner", -1))), e)
			alive = false
			world.effect("sparkle", position)
			return
	if Pvp.weapon_hits(world, int(prop("owner", -1)), r) != null:  # PvP: other players too
		alive = false
		world.effect("sparkle", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([dir, life]))
