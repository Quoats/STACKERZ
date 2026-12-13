extends Entity

## Sun Disc (the desert power-up): thrown with the spin button. It flies straight
## out for Tuning.DISC_OUT seconds, then curves back to its thrower and is gone
## when it gets there. Every enemy it passes through on the way is knocked out.

var dir := 1.0
var back := false
var out_t := 0.0


func setup() -> void:
	super()
	position = Vector2(float(def.px), float(def.py))
	always_active = true
	size = Vector2(30, 30)
	dir = signf(float(prop("dir", 1.0))) if float(prop("dir", 1.0)) != 0.0 else 1.0
	out_t = Tuning.DISC_OUT
	set_sprite("sun_disc", "spin")
	sprite.offset = Vector2.ZERO


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	var owner_p: Player = world._player(int(prop("owner", -1)))
	if not back:
		position.x += dir * Tuning.DISC_SPEED * dt
		out_t -= dt
		if out_t <= 0.0:
			back = true
	else:
		if owner_p == null or owner_p.dead:
			alive = false
			return
		var home := owner_p.position + Vector2(0, -24)
		position = position.move_toward(home, Tuning.DISC_SPEED * 1.2 * dt)
		if position.distance_to(home) < 26.0:
			alive = false
			return
	var r := hit_rect()
	for e in world.entities:
		if e is Enemy and e.alive and e.active and not e.dying and r.intersects(e.hit_rect()):
			if e.power_hit(position.x):
				back = true  # (a boss: it bounces off and comes home)
			world.credit_kill(owner_p, e)
	Pvp.weapon_hits(world, int(prop("owner", -1)), r)  # PvP: and other players (it keeps flying)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([dir, int(back), out_t]))
