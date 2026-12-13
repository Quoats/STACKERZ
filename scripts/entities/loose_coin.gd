extends Entity

## A coin knocked out of someone's wallet (the "coin_drop" rule,
## World.scatter_coins): it bursts out, bounces and slides to a stop, and
## blinks away after Tuning.COIN_DROP_LIFE. Anyone can grab it after a moment,
## the one who dropped it too. Back into the wallet only: it doesn't count
## toward the 1-up meter again.

var vel := Vector2.ZERO
var life := 0.0


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(30, 30)
	vel = Vector2(float(prop("vx", 0.0)), float(prop("vy", -300.0)))
	life = Tuning.COIN_DROP_LIFE
	set_sprite("coin", "spin")


func hit_rect() -> Rect2:
	return Rect2(position - Vector2(15, 30), size)


func tick(dt: float) -> void:
	life -= dt
	if life <= 0.0 or position.y > world.level.bounds.end.y + 100.0:
		alive = false
		return
	vel.y = minf(vel.y + Tuning.GRAVITY * 0.9 * dt, Tuning.MAX_FALL)
	var next := position + vel * dt
	if vel.x != 0.0 and world.level.is_solid_cell(Level.cell_of(next + Vector2(signf(vel.x) * 14.0, -14.0))):
		vel.x = -vel.x * 0.5  # off a wall
		next.x = position.x
	var below := Level.cell_of(next)
	if vel.y > 0.0 and world.level.is_solid_cell(below):  # off the floor, a little less each time
		next.y = below.y * Level.TILE
		vel.y = -vel.y * 0.45 if vel.y > 140.0 else 0.0
		vel.x *= 0.7
	position = next
	sprite.visible = life > 1.5 or int(life * 12.0) % 2 == 0  # blinking: about to go


func touch(p: Player) -> void:
	if life > Tuning.COIN_DROP_LIFE - Tuning.COIN_DROP_GRACE or p.dead or p.is_warping():
		return
	alive = false
	Session.add_coins(p.slot, 1)
	Achievements.add("coins")
	Sfx.play(&"coin", position, 1.15)
	world.effect("sparkle", position + Vector2(0, -15))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([vel.x, vel.y, life]))
