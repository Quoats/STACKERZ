extends Entity

## A Bow arrow (spin button): flies in an arc (a high one holding up), knocks out
## the first enemy it reaches, rings a target, and sticks in walls for a moment.

var vel := Vector2.ZERO
var stuck := 0.0  # > 0: stuck in a wall, about to vanish


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(20, 12)
	vel = Vector2(float(prop("vx", Tuning.ARROW_SPEED)), float(prop("vy", Tuning.ARROW_LIFT)))
	set_sprite("arrow", "fly")
	sprite.offset = Vector2.ZERO
	sprite.rotation = vel.angle()


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	if stuck > 0.0:
		stuck -= dt
		if stuck <= 0.0:
			alive = false
		return
	vel.y = minf(vel.y + Tuning.ARROW_GRAVITY * dt, Tuning.MAX_FALL)
	var next := position + vel * dt
	if world.level.is_solid_cell(Level.cell_of(next + vel.normalized() * 10.0)):
		stuck = Tuning.ARROW_STICK  # thunk
		Sfx.play(&"thud", position, 1.6)
		return
	position = next
	sprite.rotation = vel.angle()
	if position.y > world.level.bounds.end.y + 200.0:
		alive = false
		return
	var owner_slot := int(prop("owner", -1))
	var r := hit_rect()
	for e in world.entities:
		if not e.alive or not e.active or e == self or not r.intersects(e.hit_rect()):
			continue
		if e.type == "target":
			e.on_arrow(world._player(owner_slot), position)
			stuck = Tuning.ARROW_STICK
			return
		if e is Enemy and not e.dying:
			e.power_hit(position.x)
			world.credit_kill(world._player(owner_slot), e)
			alive = false
			world.effect("sparkle", position)
			return
	if Pvp.weapon_hits(world, owner_slot, r) != null:  # PvP: other players too
		alive = false
		world.effect("sparkle", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([vel.x, vel.y, stuck]))
