extends Entity

## A Fire Flower fireball (spin button): bounces along the ground ahead of you
## and knocks out the first enemy it touches. Bursts on a wall, and after
## Tuning.FIRE_LIFE. Thrown at someone (lock_on, as the islands' lock) it goes to
## them wherever they move: hopping along while they're on its level, straight at
## them once they're above or below it.

var vel := Vector2.ZERO
var life := 0.0
var aim: Variant = null   # the Enemy (or with PvP on, the Player) it's locked on to
var homing := false       # flying straight at them, not hopping

const HOP_REACH := 40.0   # further above or below it than this: a hop would miss them
const PASSED := 24.0      # this far past them, it lets go


## From Aim2D.target ({}: nobody, it just rolls ahead).
func lock_on(at: Dictionary) -> void:
	aim = at.get("enemy", at.get("player"))


## The middle of who it's locked on to; INF once they're gone, or it's gone by them.
func _aim_at() -> Vector2:
	if not is_instance_valid(aim):
		return Vector2.INF
	var mid := Vector2.INF
	if aim is Enemy and aim.alive and aim.active and not aim.dying:
		mid = aim.hit_rect().get_center()
	elif aim is Player and not aim.dead and not aim.is_warping():
		mid = aim.body_rect().get_center()
	return mid if mid != Vector2.INF and (mid.x - position.x) * signf(vel.x) > -PASSED else Vector2.INF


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
	var mid := _aim_at()
	if mid == Vector2.INF:
		aim = null
		if homing:  # (it rolls on)
			homing = false
			vel.x = signf(vel.x) * Tuning.FIRE_SPEED
	elif absf(mid.y - position.y) > HOP_REACH:
		homing = true
	if homing:
		var to := mid - position
		var way := signf(vel.x)
		vel = to / maxf(to.length(), 1.0) * Tuning.FIRE_SPEED
		if vel.x * way < 1.0:  # (right over or under them: still going the way it was thrown)
			vel.x = way
	else:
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
	out.append_array(PackedFloat64Array([vel.x, vel.y, life, int(homing)]))
