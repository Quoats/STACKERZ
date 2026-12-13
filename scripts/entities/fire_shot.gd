extends Entity

## A Fire Flower fireball (spin button): bounces along the ground ahead of you
## and knocks out the first enemy it touches. Bursts on a wall, and after
## Tuning.FIRE_LIFE.

var vel := Vector2.ZERO
var life := 0.0


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(20, 20)
	var dir := signf(float(prop("dir", 1.0)))
	vel = Vector2((dir if dir != 0.0 else 1.0) * Tuning.FIRE_SPEED, Tuning.FIRE_DROP)
	life = Tuning.FIRE_LIFE
	set_sprite("ball_fire", "spin")
	sprite.offset = Vector2.ZERO


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	life -= dt
	vel.y = minf(vel.y + Tuning.FIRE_GRAVITY * dt, Tuning.MAX_FALL)
	var next := position + vel * dt
	var below := Level.cell_of(next + Vector2(0, 10))
	if vel.y > 0.0 and world.level.is_solid_cell(below):  # off the floor it bounces
		next.y = below.y * Level.TILE - 10.0
		vel.y = Tuning.FIRE_BOUNCE
	if life <= 0.0 or world.level.is_solid_cell(Level.cell_of(next + Vector2(signf(vel.x) * 10.0, 0))) \
			or next.y > world.level.bounds.end.y + 100.0:
		_burst()
		return
	position = next
	var owner_slot := int(prop("owner", -1))
	var r := hit_rect()
	for e in world.entities:
		if e is Enemy and e.alive and e.active and not e.dying and r.intersects(e.hit_rect()):
			if not e.power_hit(position.x):
				Achievements.add("fireball_kos")
			world.credit_kill(world._player(owner_slot), e)
			_burst()
			return
	if Pvp.weapon_hits(world, owner_slot, r) != null:  # PvP: other players too
		_burst()


func _burst() -> void:
	alive = false
	world.effect("poof", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([vel.x, vel.y, life]))
