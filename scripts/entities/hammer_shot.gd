extends Entity

## A Hammer (spin button): tossed up and ahead in a high arc, spinning. It goes
## through everything: every enemy it meets is knocked out and every brick it
## hits shatters, until it falls off the bottom of the level.

var vel := Vector2.ZERO


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(28, 28)
	vel = Vector2(float(prop("vx", Tuning.HAMMER_VX)), float(prop("vy", Tuning.HAMMER_VY)))
	set_sprite("hammer_shot", "spin")
	sprite.offset = Vector2.ZERO


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	vel.y = minf(vel.y + Tuning.HAMMER_GRAVITY * dt, Tuning.MAX_FALL)
	position += vel * dt
	sprite.rotation += signf(vel.x if vel.x != 0.0 else 1.0) * 14.0 * dt
	if position.y > world.level.bounds.end.y + 200.0:
		alive = false
		return
	if world.level.smash_at(position):
		Achievements.add("hammer_bricks")
	var owner_slot := int(prop("owner", -1))
	var r := hit_rect()
	for e in world.entities:
		if e is Enemy and e.alive and e.active and not e.dying and r.intersects(e.hit_rect()):
			var boss: bool = e.power_hit(position.x)
			world.credit_kill(world._player(owner_slot), e)
			if boss:  # (it smashes through enemies, but a boss stops it)
				alive = false
				world.effect("poof", position)
				return
	Pvp.weapon_hits(world, owner_slot, r)  # PvP: other players too (it keeps going)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([vel.x, vel.y]))
