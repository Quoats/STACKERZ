class_name Aim2D

## The 2D levels' throw lock-on, like the islands' (MapWeapons.aim_target / MapCarry): a rock, pot or barrel - or
## a friend - thrown ahead goes to the nearest enemy in front of you in range, or with PvP on the nearest player
## not on your side, in an arc that lands on them (leading one that's moving). Holding up still throws high, and
## a friend with their hands up still gets the pass (Stacking.pass_target). Part of the sim: the same everywhere.

const RANGE := 9.0 * Level.TILE   # how far it reaches
const HIGH := 5.0 * Level.TILE    # how far above or below you it looks
const SPEED := 820.0              # the throw's speed along the ground (how long it flies)
const FLIGHT := Vector2(0.32, 1.1)  # the flight time's range (s)
const LEAD := 0.6                 # how much of a moving target's run it leads


## Who a throw by `p` from `from` would lock on to: {mid, vel, enemy | player}, or {} (`skip`: the one being thrown;
## `seen`: only what's in a straight line of sight, for a shot that flies at it).
static func target(p: Player, from: Vector2, skip: Player = null, seen := false) -> Dictionary:
	var w := p.world
	if w == null or (p.input != null and p.input.move_y < -0.5):  # (holding up: the high throw)
		return {}
	var out := {}
	var best := RANGE
	var low := Stacking.bottom_of(p).position.y if p.carrier != null or p.carried != null else from.y  # (up on a stack: from its foot too)
	for e in w.entities:
		if not (e is Enemy) or not e.alive or not e.active or (e as Enemy).dying:
			continue
		var mid := e.hit_rect().get_center()
		var d := mid - from
		d.y = minf(absf(d.y), absf(mid.y - low))
		if d.x * p.facing <= 8.0 or d.y > HIGH:
			continue
		var dist := d.length()
		if dist < best and (not seen or clear(w, from, mid)):
			best = dist
			out = {mid = mid, vel = Vector2.ZERO, enemy = e}
	if bool(Session.rule("pvp")):
		for q in w.players:
			if q == p or q == skip or q.dead or q.is_warping() or q.finished or q.carrier != null or Stacking.same_stack(p, q):
				continue
			if Session.teams_on() and Session.team_of(p.slot) != 0 and Session.team_of(p.slot) == Session.team_of(q.slot):
				continue
			var mid := q.body_rect().get_center()
			var d := mid - from
			d.y = minf(absf(d.y), absf(mid.y - low))
			if d.x * p.facing <= 8.0 or d.y > HIGH:
				continue
			var dist := d.length()
			if dist < best and (not seen or clear(w, from, mid)):
				best = dist
				out = {mid = mid, vel = q.velocity, player = q}
	return out


## Nothing solid in a straight line between these two?
static func clear(w: World, from: Vector2, to: Vector2) -> bool:
	var n := ceili(from.distance_to(to) / 16.0)
	for i in range(1, n):
		if w.level.is_solid_cell(Level.cell_of(from + (to - from) * (float(i) / n))):
			return false
	return true


## The launch that lands on `aim`'s middle from `from` under gravity `g`, as the sim steps a throw (velocity
## first, then position, each 1/60 s).
static func lob(from: Vector2, aim: Dictionary, g: float) -> Vector2:
	var to: Vector2 = aim.mid
	var tv: Vector2 = aim.vel
	var t := clampf(absf(to.x - from.x) / SPEED, FLIGHT.x, FLIGHT.y)
	to.x += tv.x * t * LEAD
	t = clampf(absf(to.x - from.x) / SPEED, FLIGHT.x, FLIGHT.y)
	var dt := 1.0 / 60.0
	return Vector2((to.x - from.x) / t, (to.y - from.y) / t - 0.5 * g * t - 0.5 * g * dt)
