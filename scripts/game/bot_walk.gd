class_name BotWalk

## How a bot gets about on an island and in a 3D level: along the ways MapNav knows, hopping what has to be hopped,
## cutting corners where nothing's in the way, easing in and out as a thumb on a stick would, and round people instead of
## through them. go() gets it somewhere; follow() keeps it with someone, at a spot of its own beside them.

const CLOSE := 0.7           # this near a node on its way, it's there
const ROOM := 1.35           # how far apart bots keep their spots
const NEAR := 2.0            # how far from the person the first ring of spots is...
const RING := 0.85           # ...and each ring after that
const LEASH := 3.1           # they've gone this far from where they stood: after them
const LOST := 300            # ticks getting nowhere at all: it's really stuck
const AHEAD := 6.5           # how far in front of them someone who leads the way goes, and waits...
const BECKON := 160          # ...with a hop every so many ticks ("this way!")
const COIN_FAR := 9.0        # how far off a Collector goes after a coin...
const COIN_LEASH := 11.0     # ...and never further than this from who it's with


static func mind(p: MapPlayer) -> BotMind:
	if p.bot_mind == null:
		p.bot_mind = BotMind.new()
	return p.bot_mind


static func feet(p: MapPlayer) -> Vector3:
	return p.global_position - Vector3(0.0, MapPlayer.FEET, 0.0)


## The stick, held like a thumb holds it (it takes a few ticks to get round), as the bot's input.
static func _out(m: BotMind, want: Vector2, buttons: int, quick := 0.34) -> Vector3:
	for k in m.ticks:
		m.stick = m.stick.lerp(want, quick)
	if want == Vector2.ZERO and m.stick.length() < 0.2:
		m.stick = Vector2.ZERO
	return Vector3(m.stick.x, m.stick.y, buttons)


## Toward `goal` (where its feet should be) and there by `stop`. `hurry`: run all the way.
static func go(p: MapPlayer, map: Node, goal: Vector3, stop: float, hurry: bool, others: Array) -> Vector3:
	var m: BotMind = mind(p)
	var nav := MapNav.of(map)
	var tick := int(map.tick)
	var at := feet(p)
	var late := _lag()
	var ahead := at + Vector3(p.velocity.x, 0.0, p.velocity.z) * late / 60.0  # (online its presses land a few ticks on)
	var flat := Vector2(goal.x - ahead.x, goal.z - ahead.z)
	var far := flat.length()
	if far < stop and absf(goal.y - at.y) < 1.6:
		m.path.clear()
		m.still = 0
		m.shuts = 0
		return _out(m, Vector2.ZERO, 0, 0.5)
	var steady := p.grounded() or p.in_water
	var here := nav.under(at)
	var there := nav.under(goal)
	# --- how it goes: straight there when nothing's in between, else along a way
	if tick >= m.check_at and steady:
		m.check_at = tick + 6
		m.direct = far < 15.0 and (here == there or nav.straight(at, goal))
		if m.direct:
			m.path.clear()
			m.goal_id = -1
		if not m.direct and m.i < m.path.size() and _walks(nav, m) and not nav.straight(at, nav.spot(m.path[m.i])) and here != m.path[m.i - 1] and here != m.path[m.i]:
			m.goal_id = -1  # (off its way: another from here)
	if not m.direct and steady and there >= 0 and here >= 0 and here != there and _deck_under(map, at).is_empty() \
			and (m.goal_id < 0 or (there != m.goal_id and tick >= m.replan_at) or m.i >= m.path.size()) and not MapNav.busy(tick):
		if tick >= m.replan_at or m.goal_id < 0:
			m.path = nav.path(here, there, tick)
			_spread(nav, m, p.slot)
			m.goal_id = there
			m.i = 1
			var whole := not m.path.is_empty() and m.path[-1] == there
			m.replan_at = tick + (22 if whole else 80) + p.slot % 5
	if not steady and not m.direct and m.i > 0 and m.i == m.path.size() - 1 and there >= 0 and here >= 0 and there != m.path[-1] and tick >= m.replan_at and not MapNav.busy(tick):
		var on := nav.path(m.path[-1], there, tick)  # (they've gone on since it jumped: on after them as it lands)
		if on.size() > 1:
			m.path.append_array(on.slice(1))
			m.goal_id = there
		m.replan_at = tick + 15
	if not steady and tick - m.off_at < 40:  # (off someone's head: clear of them first)
		return _out(m, m.off_way, InputFrame.RUN)
	var aim := goal
	var way := MapNav.WALK
	if not m.direct and m.i < m.path.size():
		_advance(nav, m, at, steady, tick)
		aim = nav.spot(m.path[m.i])
		way = nav.how(m.path[m.i - 1], m.path[m.i])
		if way == MapNav.WALK and m.i == m.path.size() - 1 and m.path[m.i] == there:
			aim = goal
	elif not m.direct and nav.ready and here >= 0:  # (no way on from here: not off the edge after them)
		if steady:
			m.still += 1
			if m.still >= 60:
				m.still = 0
				m.shuts += 1
			if at.distance_to(nav.spot(here)) < 0.5:
				return _out(m, Vector2.ZERO, 0)
		aim = nav.spot(here)
	var to := Vector2(aim.x - ahead.x, aim.z - ahead.z)
	var dir := to.normalized()
	var buttons := 0
	var jump := false
	if not steady and way == MapNav.WALK and nav.ready and not nav.open(nav.id_of(nav.md.cell_of(at))) and here >= 0:
		# (in the air over nothing: back over the nearest ground, with another jump if it has one)
		var s := nav.spot(here)
		dir = Vector2(s.x - at.x, s.z - at.z).normalized()
		to = dir * 3.0
		jump = p.velocity.y < 0.0 and at.y < s.y + 1.0 and p.jumps_used < p.max_jumps()
	var held := p.input.is_held(InputFrame.JUMP)
	# --- getting anywhere?
	if tick - m.was_tick > 45:  # (stood about till now)
		m.was_at = at
		m.was_tick = tick
		m.still = 0
	elif tick - m.was_tick >= 20:
		if at.distance_to(m.was_at) < 0.45:
			m.still += tick - m.was_tick
		else:
			m.still = maxi(m.still - 40, 0)
			if at.distance_to(m.was_at) > 1.6:
				m.shuts = 0
		m.was_at = at
		m.was_tick = tick
		if m.still >= 40 and way != MapNav.RIDE and tick >= m.dodge_until:
			# (up against something: a hop at it, off to one side; then that way's shut, and round some other way)
			m.dodge_until = tick + 26
			var s := 1.0 if BotMind.pick(p.slot, tick, 2) == 0 else -1.0
			m.dodge_dir = dir.rotated(s * 0.9) if m.shuts % 2 == 0 else dir.rotated(s * 1.9)
			if m.still >= 80 and not m.direct and m.i < m.path.size():
				nav.shut(m.path[m.i - 1], m.path[m.i], tick)
				m.goal_id = -1
				m.replan_at = tick
				m.still = 40
			m.direct = false
			m.check_at = tick + 50
			m.shuts += 1
	if tick < m.dodge_until:
		dir = m.dodge_dir
		jump = steady
		to = dir * 3.0
	elif way == MapNav.RIDE and not m.direct:
		return _ride(p, map, nav, m, at, aim)
	elif way != MapNav.WALK and not m.direct:
		return _hop(p, map, nav, m, at, ahead, aim, way)
	# --- walking: how fast
	var left := to.length() if m.direct or m.i >= m.path.size() - 1 else 9.0
	var push := 1.0
	if left < 2.4 and not hurry:
		push = clampf(0.35 + (left - stop) * 0.45, 0.35, 1.0)
	m.running = hurry or left > (2.6 if m.running else 4.5)
	if m.running and left > 1.2:
		buttons |= InputFrame.RUN
	# round whoever's in the way
	var shove := Vector2.ZERO
	var where := BotBrain._map_where
	for k in (where.size() if others.size() == where.size() else 0):  # (no `others`: straight through them)
		var d := Vector2(at.x - where[k].x, at.z - where[k].z)
		if absf(d.x) > 1.5 or absf(d.y) > 1.5:
			continue
		var q: MapPlayer = others[k]
		if q == p or q.bubble or q.out or q.carrier == p or p.carrier == q:
			continue
		var gap := d.length()
		if gap < 1.5 and absf(where[k].y - at.y - MapPlayer.FEET) < 1.4:
			var out := d / gap if gap > 0.05 else Vector2(1.0, 0.0).rotated(p.slot)
			if out.dot(dir) < -0.2:  # (ahead: past them, on the side it's already on)
				var side := Vector2(-dir.y, dir.x)
				out = out * 0.4 + side * (1.0 if side.dot(d) >= 0.0 else -1.0)
			shove += out * (1.5 - gap) * 0.9
	if shove != Vector2.ZERO:
		var bent := (dir + shove.limit_length(1.1)).normalized()
		var peek := nav.id_of(nav.md.cell_of(at + Vector3(bent.x, 0.0, bent.y) * 0.9))
		if peek == here or (nav.open(peek) and here >= 0 and nav.star.are_points_connected(here, peek, false) and nav.how(here, peek) == MapNav.WALK):
			dir = bent
	if steady and not p.in_water:
		var mind_out := _mind_out(p, map, at, dir, maxf(Vector2(p.velocity.x, p.velocity.z).length(), 3.0))
		if not mind_out.is_empty():
			var bent: Vector2 = mind_out[0]
			var peek := nav.id_of(nav.md.cell_of(at + Vector3(bent.x, 0.0, bent.y) * 1.1))
			if peek == here or (nav.open(peek) and here >= 0 and nav.star.are_points_connected(here, peek, false) and nav.how(here, peek) == MapNav.WALK):
				dir = bent
			jump = jump or bool(mind_out[1])
		elif way == MapNav.WALK:
			m.calm_at = tick
	var vel := Vector2(p.velocity.x, p.velocity.z)
	if steady and BotBrain._map_hazard_ahead(p, map, dir):
		jump = true
	if steady and not p.in_water and map.things != null and not jump:
		for k: float in ([0.0, 0.1, 0.2, 0.3] if not map.things.spike_traps.is_empty() else []):
			if spiked(map, at + Vector3(dir.x, 0.0, dir.y) * maxf(vel.length(), 3.0) * k, k + late / 60.0):
				jump = true
				break
		var next := crumbling(map, at + Vector3(dir.x, 0.0, dir.y) * 1.2)
		if not next.is_empty() and float(next.hold) > 0.25 and next != crumbling(map, at):  # (going, or gone: over it, or wait till it's back)
			var past := at + Vector3(dir.x, 0.0, dir.y) * 5.5
			var c := nav.id_of(nav.md.cell_of(past))
			var beyond := crumbling(map, past)
			if nav.open(c) and absf(nav.spot(c).y - at.y) < 1.5 and (beyond.is_empty() or float(beyond.hold) == 0.0):
				jump = true
				buttons |= InputFrame.RUN
			elif float(next.hold) > 0.35:
				m.still = 0
				return _out(m, Vector2.ZERO, 0, 0.8)
	if p.in_water and not p.surfaced:
		buttons |= InputFrame.JUMP if not held or p.velocity.y > 0.0 else 0  # (up for air)
	elif jump and not held:
		buttons |= InputFrame.JUMP
	elif held and p.velocity.y > 2.0:
		buttons |= InputFrame.JUMP
	elif not steady and not held and p.velocity.y < 0.0 and _bad_landing(p, map, at, vel):
		if p.jumps_used < p.max_jumps():
			buttons |= InputFrame.JUMP
		else:
			push = -0.6
	return _out(m, dir * push, buttons)


static var _dangers: Array = []      # what hurts here this tick: [where (its feet), how fast it's going, how wide, how tall]
static var _dangers_at := Vector2i(-1, -1)
static var _danger_was := {}         # ...where each was the tick before


## What hurts to touch on this map just now: its enemies, its saws, the fire on its fire bars.
static func dangers(map: Node) -> Array:
	var now := Vector2i(map.get_instance_id() % 1000000007, int(map.tick))
	if now == _dangers_at:
		return _dangers
	var fresh := now.x == _dangers_at.x and now.y == _dangers_at.y + 1
	_dangers_at = now
	_dangers = []
	var seen := {}
	var add := func(key: Variant, at: Vector3, wide: float, tall: float) -> void:
		var v: Vector3 = (at - _danger_was[key]) * 60.0 if fresh and _danger_was.has(key) else Vector3.ZERO
		seen[key] = at
		_dangers.append([at, Vector2(v.x, v.z).limit_length(12.0), wide, tall])
	for f: MapEnemies.Foe in map.enemies.foes:
		if f.alive and not f.bubbled and f.state in [MapEnemies.State.NORMAL, MapEnemies.State.WINDUP, MapEnemies.State.RUSH, MapEnemies.State.SLIDE]:
			add.call(f, f.at, maxf(f.reach, f.half_w), f.tall)
	if map.things != null:
		for th: Dictionary in map.things.burns:
			if th.type == "saw":
				add.call(th.node, th.at, 0.75, 1.2)
			else:
				for ball: Node3D in th.balls:
					add.call(ball, ball.position - Vector3(0, 0.7, 0), 0.45, 1.1)
	_danger_was = seen
	return _dangers


## Off someone's head it's landed on, on the way it was going.
static func off_head(p: MapPlayer, map: Node) -> Vector3:
	var m: BotMind = mind(p)
	var nav := MapNav.of(map)
	var at := p.global_position
	var to := Vector2.ZERO
	while m.i > 0 and m.i < m.path.size() - 1:
		var s := nav.spot(m.path[m.i])
		if Vector2(s.x - at.x, s.z - at.z).length() > 1.7:
			break
		m.i += 1
	if m.i > 0 and m.i < m.path.size() and nav.how(m.path[m.i - 1], m.path[m.i]) == MapNav.WALK:
		var s := nav.spot(m.path[m.i])
		to = Vector2(s.x - at.x, s.z - at.z)
	if to.length() < 0.4:
		to = Vector2(p.face_dir.x, p.face_dir.z)
	# (the way it's going or near it, as long as there's ground)
	for a: float in [0.0, 0.6, -0.6, 1.3, -1.3, 2.2, -2.2, PI]:
		var way := to.normalized().rotated(a * (1.0 if p.slot % 2 == 0 else -1.0))
		if nav.open(nav.id_of(nav.md.cell_of(at + Vector3(way.x, 0.0, way.y) * 2.4))):
			m.stick = way
			m.off_at = int(map.tick)
			m.off_way = way
			return Vector3(way.x, way.y, InputFrame.JUMP | InputFrame.RUN)
	return Vector3(to.normalized().x, to.normalized().y, InputFrame.JUMP)


## In a bubble: over to whoever's nearest and can pop it.
static func float_over(p: MapPlayer, map: Node) -> Vector3:
	var m: BotMind = mind(p)
	forget(m)
	var best := Vector2.ZERO
	for q: MapPlayer in map.players:
		if q != p and not q.bubble and not q.out:
			var d := Vector2(q.global_position.x - p.global_position.x, q.global_position.z - p.global_position.z)
			if best == Vector2.ZERO or d.length() < best.length():
				best = d
	return _out(m, best.limit_length(1.0) if best.length() > 0.2 else Vector2.ZERO, 0)


# --- Out of the water with a stack on its head ---------------------------------------------------------------------
const SHORE_CELLS := 1600  # how much water it looks over for a bank (out at sea: a good way)...
const SHORE_TIME := 240    # ...ticks at one, and as many more as the swim takes, before it tries another...
const SHORE_TRIES := 5     # ...and after this many it has a rest
const SHORE_WAIT := 40     # the person up there let go of the stick: this many ticks, then it takes them ashore

## The bottom of a stack (`up`: the person on it, or null) in the water: the nearest bank it can get up, and up it. The
## person's stick comes first. INF: nothing to do, it's on dry land.
static func ashore(p: MapPlayer, map: Node, up: MapPlayer) -> Vector3:
	var m: BotMind = mind(p)
	var tick := int(map.tick)
	if tick - m.shore_tick > SHORE_WAIT:  # (another swim than the last)
		m.shore.clear()
		m.shore_bad.clear()
		m.shore_due = 0
		m.leapt = false
	var c: Vector2i = map.map.cell_of(p.global_position)
	var wet: bool = p.in_water or (tick - m.shore_tick <= SHORE_WAIT and p.grounded() and not map.map.has_land(c.x, c.y))  # (or on a ledge at the water's edge)
	if wet or not m.shore.is_empty() or m.leapt:
		m.shore_tick = tick
	else:
		return Vector3.INF
	var said := Vector3.ZERO
	if up != null:
		said = StackSync.bot_carry(p, up)
		var dives := up.input.held & (InputFrame.CROUCH | InputFrame.POUND) != 0
		if Vector2(said.x, said.y) != Vector2.ZERO or dives:  # (theirs to steer: just a hand up a bank they're pushing at)
			m.shore.clear()
			m.shore_due = tick + SHORE_WAIT
			if not dives:
				said.z = int(said.z) | _climb_out(p, m, p.walled(), wet and p.walled())
			return said
	var nav := MapNav.of(map)
	var at := feet(p)
	if m.shore.is_empty() and wet and tick >= m.shore_due:
		if m.shore_bad.size() >= SHORE_TRIES:
			m.shore_bad.clear()
			m.shore_due = tick + SHORE_TIME * 2
		else:
			m.shore = _bank(nav, at, m.shore_bad)
			m.shore_i = 0
			m.shore_from = tick
			m.shore_due = tick + 90
	if m.shore.is_empty():  # (no bank, or not yet: afloat where it is)
		if p.grounded() and not p.in_water:
			m.leapt = false
		if up == null:
			said.z = _climb_out(p, m, true, false)
		return said
	var last := m.shore.size() - 1
	var land := nav.spot(m.shore[last])
	var to := Vector2(land.x - at.x, land.z - at.z)
	var late := tick - m.shore_from > SHORE_TIME + last * 24
	if p.grounded() and not p.in_water and nav.kind(nav.under(at)) == MapNav.LAND and (to.length() < 0.9 or late):
		m.shore.clear()
		m.leapt = false
		return Vector3.INF
	if late:
		m.shore_bad[m.shore[last]] = true
		m.shore.clear()
		m.shore_due = tick
		return said
	while m.shore_i < last and _open_water(nav, at, nav.spot(m.shore[m.shore_i + 1]), m.shore[last]):
		m.shore_i += 1
	var aim := nav.spot(m.shore[m.shore_i])
	var by := m.shore_i == last and to.length() < 2.1
	var high := land.y - (nav.spot(m.shore[maxi(last - 1, 0)]).y + 0.55) > MapNav.STEP
	said.z = int(said.z) | _climb_out(p, m, true, by and (high or p.walled()), land.y + 0.5)
	var want := Vector2(aim.x - at.x, aim.z - at.z)
	if p.in_water:
		said.z = int(said.z) | InputFrame.RUN
	else:  # (down on the bank, not over it and off the far side)
		want = want * 1.5 - Vector2(p.velocity.x, p.velocity.z) * 0.25
	var way := _out(m, want.limit_length(1.0), 0, 0.5)
	return Vector3(way.x, way.y, said.z)


## What it does with Jump to get out: up to the top (`rise`), a leap at a bank too high to paddle up (`leap`), held all the
## way (or till its feet are at `top`), and another in the air if that wasn't enough.
static func _climb_out(p: MapPlayer, m: BotMind, rise: bool, leap: bool, top := INF) -> int:
	var held := p.input.is_held(InputFrame.JUMP)
	var more := p.velocity.y > 0.5 and feet(p).y < top
	if p.in_water:
		if not p.surfaced:
			return InputFrame.JUMP if rise else 0
		if held:
			return InputFrame.JUMP if m.leapt and more else 0
		m.leapt = leap
		return InputFrame.JUMP if leap else 0
	if p.grounded():
		m.leapt = leap and p.walled()
		return InputFrame.JUMP if m.leapt and not held else 0
	if not m.leapt:
		return 0
	if held:
		return InputFrame.JUMP if more else 0
	return InputFrame.JUMP if p.velocity.y < 0.0 and p.walled() and p.jumps_used < p.max_jumps() else 0


## Water all the way straight from a to b (or b's the bank it's after, `to`)?
static func _open_water(nav: MapNav, a: Vector3, b: Vector3, to: int) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var n := ceili(flat.length() / 0.5)
	var side := flat.normalized().orthogonal() * 0.45
	for k in range(1, n + 1):
		var mid := Vector2(a.x, a.z) + flat * k / n
		for s: float in [-1.0, 0.0, 1.0]:
			var at := mid + side * s
			var id := nav.id_of(nav.md.cell_of(Vector3(at.x, 0.0, at.y)))
			if id < 0 or (id != to and nav.kind(id) != MapNav.WATER):
				return false
	return true


## The cells from `at` (in the water) to the nearest bank someone can get up, an easy one before a high one. Empty: none.
static func _bank(nav: MapNav, at: Vector3, bad: Dictionary) -> PackedInt64Array:
	var md := nav.md
	var c := md.cell_of(at)
	var from := nav.id_of(Vector2i(clampi(c.x, 0, md.width - 1), clampi(c.y, 0, md.depth - 1)))
	if nav.kind(from) != MapNav.WATER:
		from = nav.under(at)
	if from < 0 or (nav.kind(from) == MapNav.WATER and absf(float(MapPlayer.water_hook.call(at)) - nav.spot(from).y - 0.55) > 0.5):
		return PackedInt64Array()  # (not this water: down in a cave)
	if nav.kind(from) == MapNav.LAND:
		return PackedInt64Array([from])
	var came := {from: -1}
	var steps := PackedInt32Array([0])
	var queue := PackedInt64Array([from])
	var best := INF
	var end := -1
	var edge := -1
	var i := 0
	while i < queue.size() and i < SHORE_CELLS and steps[i] < best:
		var id := queue[i]
		for s in 4:
			var t := nav.id_of(nav.cell(id) + MapNav.SIDES[s])
			if t < 0 or came.has(t):
				continue
			var what := nav.kind(t)
			if what == MapNav.WATER:
				came[t] = id
				queue.append(t)
				steps.append(steps[i] + 1)
			elif what == MapNav.LAND and not bad.has(t):
				var up := nav._up(id, s)
				var cost := steps[i] + (0.0 if up <= MapNav.STEP else up * 3.0)
				if up <= MapNav.SINGLE and cost < best:
					best = cost
					end = t
					edge = id
		i += 1
	var out := PackedInt64Array()
	if end >= 0:
		out.append(end)
		while edge >= 0:
			out.append(edge)
			edge = int(came[edge])
		out.reverse()
	return out


## Will there be spikes up at `at` (feet), `eta` seconds from now?
static func spiked(map: Node, at: Vector3, eta: float) -> bool:
	if map.things == null:
		return false
	for th: Dictionary in map.things.spike_traps:
		var e: Dictionary = th.entity
		var half := clampi(int(e.get("w", 1)), 1, 16) * MapData.CELL * 0.5
		var c: Vector3 = th.at
		if absf(at.x - c.x) < half + 0.2 and absf(at.z - c.z) < MapData.CELL * 0.5 + 0.25 and at.y - c.y < 0.6 and at.y - c.y > -0.9 \
				and SpikeTrapRule.state_at(float(th.t) + eta, float(e.get("period", 0.0)), float(e.get("up", 1.2)), float(e.get("offset", 0.0))) == 2:
			return true
	return false


## The crumbling platform at `at` ({}: none).
static func crumbling(map: Node, at: Vector3) -> Dictionary:
	if map.things != null:
		for th: Dictionary in map.things.falls:
			if absf(at.x - th.home.x) < maxf(float(th.entity.get("w", 3)), 1.0) * MapData.CELL * 0.5 + 0.1 \
					and absf(at.z - th.home.z) < MapData.CELL * 0.5 + 0.1 and absf(at.y - th.home.y) < 2.0:
				return th
	return {}


## Something that hurts coming at it, or in its way (going `dir` at `speed`): [what to do instead: a way to go, whether to
## jump], [] if there's nothing. A poor player often doesn't see it.
static func _mind_out(p: MapPlayer, map: Node, at: Vector3, dir: Vector2, speed: float) -> Array:
	if BotMind.chance(p.slot, int(int(map.tick) / 40), 5) < (9 - p.bot_skill) * 0.05 and p.bot_traits & BotBrain.CAUTIOUS == 0:
		return []
	var mv := dir * speed
	var soon := INF
	var out: Array = []
	var all := dangers(map)
	var m := mind(p)
	if all.size() != m.near_n or int(map.tick) >= m.near_at:  # (those that could be on it before it looks again)
		m.near_n = all.size()
		m.near_at = int(map.tick) + 12
		m.near.clear()
		for k in all.size():
			var far: Vector3 = all[k][0]
			if absf(far.x - at.x) < 13.0 and absf(far.z - at.z) < 13.0:
				m.near.append(k)
	for k in m.near:
		var d: Array = all[k]
		var rel := Vector2(d[0].x - at.x, d[0].z - at.z)
		if rel.length_squared() > 64.0 or at.y > float(d[0].y) + float(d[3]) + 0.4 or at.y < float(d[0].y) - 1.6:
			continue
		var rv: Vector2 = d[1] - mv
		var t := clampf(-rel.dot(rv) / maxf(rv.length_squared(), 0.01), 0.0, 0.8)
		var miss := rel + rv * t
		if miss.length() > float(d[2]) + 0.55 or t >= soon:
			continue
		soon = t
		var away := -miss.normalized() if miss.length() > 0.05 else Vector2(-rel.y, rel.x).normalized()
		out = [(dir + away * 1.1).normalized() if dir != Vector2.ZERO else -rel.normalized(), t < 0.4]
	return out


## Coming down onto spikes?
static func _bad_landing(_p: MapPlayer, map: Node, at: Vector3, vel: Vector2) -> bool:
	if map.things == null or map.things.spike_traps.is_empty():
		return false
	for k: float in [0.05, 0.12, 0.2, 0.28]:
		if spiked(map, Vector3(at.x + vel.x * k, at.y + _p.velocity.y * k - 18.0 * k * k, at.z + vel.y * k), k):
			return true
	return false


## Somewhere else all of a sudden (a warp, a respawn): where it was off to, and the way there, start over.
static func forget(m: BotMind) -> void:
	m.path.clear()
	m.i = 0
	m.goal_id = -1
	m.direct = false
	m.check_at = 0
	m.replan_at = 0
	m.still = 0
	m.shuts = 0
	m.spot = null
	m.anchor = null
	m.start_at = 0


static func _lag() -> float:
	return float(Net.lockstep.delay) if Net.lockstep != null else 0.0


static func _walks(nav: MapNav, m: BotMind) -> bool:
	return m.i > 0 and nav.how(m.path[m.i - 1], m.path[m.i]) == MapNav.WALK


## Where its way hops over something wide, not everybody over the same spot: each a cell or two along from it.
static func _spread(nav: MapNav, m: BotMind, slot: int) -> void:
	var k: int = [0, 1, -1, 2, -2][slot % 5]
	if k == 0:
		return
	for j in range(1, mini(m.path.size(), 12)):
		var way := nav.how(m.path[j - 1], m.path[j])
		if way != MapNav.OVER and way != MapNav.UP:
			continue
		var a := nav.cell(m.path[j - 1])
		var b := nav.cell(m.path[j])
		var line := b - a
		var side := Vector2i(0, 1) if absi(line.x) > absi(line.y) else Vector2i(1, 0)
		for n: int in ([k, signi(k)] if absi(k) > 1 else [k]):
			var a2 := nav.id_of(a + side * n)
			var b2 := nav.id_of(b + side * n)
			if not nav.open(a2) or not nav.open(b2) or nav.how(a2, b2) != way or absf(nav.spot(a2).y - nav.spot(m.path[j - 1]).y) > 0.4 or absf(nav.spot(b2).y - nav.spot(m.path[j]).y) > 0.4:
				continue
			if (j < 2 or (nav.how(m.path[j - 2], m.path[j - 1]) == MapNav.WALK and nav.straight(nav.spot(m.path[j - 2]), nav.spot(a2)))) \
					and (j + 1 >= m.path.size() or (nav.how(m.path[j], m.path[j + 1]) == MapNav.WALK and nav.straight(nav.spot(b2), nav.spot(m.path[j + 1])))) \
					and (j > 1 or nav.straight(nav.spot(m.path[0]), nav.spot(a2))):
				m.path[j - 1] = a2
				m.path[j] = b2
				break


## On to the next node of its way: reached this one, or there's nothing between it and one further on.
static func _advance(nav: MapNav, m: BotMind, at: Vector3, steady: bool, tick: int) -> void:
	while m.i < m.path.size():
		var s := nav.spot(m.path[m.i])
		var near := Vector2(s.x - at.x, s.z - at.z).length()
		var hop := nav.how(m.path[m.i - 1], m.path[m.i]) != MapNav.WALK
		if near < (1.1 if hop else CLOSE) and (not hop or (steady and at.y > s.y - 0.7)) and m.i < m.path.size() - 1:
			m.i += 1
			continue
		var on := 0
		if hop and steady:  # (it ran on past where it came down: on from there, not over that gap again)
			for j in range(m.i + 1, mini(m.i + 4, m.path.size())):
				if nav.how(m.path[j - 1], m.path[j]) != MapNav.WALK:
					break
				var q := nav.spot(m.path[j])
				if Vector2(q.x - at.x, q.z - at.z).length() < 1.6 and absf(q.y - at.y) < 0.9:
					on = j
		if on == 0:
			break
		m.i = on
	if steady and (tick + m.goal_id) % 5 == 0 and _walks(nav, m):
		var best := m.i
		for j in range(m.i + 1, mini(m.i + 8, m.path.size())):
			if nav.how(m.path[j - 1], m.path[j]) != MapNav.WALK:
				break
			if nav.straight(at, nav.spot(m.path[j])):
				best = j
		m.i = best


## Up a ledge, or over a gap: to the take-off, a jump, a second one at the top if that's short, and in onto it.
static func _hop(p: MapPlayer, map: Node, nav: MapNav, m: BotMind, at: Vector3, ahead: Vector3, land: Vector3, way: int) -> Vector3:
	var from := nav.spot(m.path[m.i - 1])
	var line := Vector2(land.x - from.x, land.z - from.z).normalized()
	var lane := Vector3(-line.y, 0.0, line.x) * (float(p.slot * 2 % 3) - 1.0) * 0.55  # (side by side, not all over one spot)
	from += lane
	land += lane
	var to := Vector2(land.x - ahead.x, land.z - ahead.z)
	var dir := to.normalized()
	if to.length() > 11.0:  # (nowhere near it: knocked off, or taken somewhere else)
		forget(m)
		return _out(m, Vector2.ZERO, 0)
	var rise := land.y - from.y
	var held := p.input.is_held(InputFrame.JUMP)
	var buttons := 0
	var steady := p.grounded() or p.in_water
	if steady:
		var back := Vector2(from.x - at.x, from.z - at.z)
		if at.y < from.y - 1.2 and at.y < land.y - MapNav.DOUBLE:  # (fell off: from the start again)
			m.goal_id = -1
			return _out(m, dir, 0)
		dir = (back + line * (1.5 - back.dot(line))).normalized()  # (onto its own lane as it runs up)
		if p.in_water:
			buttons |= InputFrame.JUMP if p.surfaced and not held and to.length() < 2.6 else 0
			return _out(m, dir, buttons)
		if rise > MapNav.SINGLE and way == MapNav.UP and p.max_jumps() < 2 and not p.input.is_held(InputFrame.GRAB):
			return _out(m, Vector2.ZERO, InputFrame.GRAB)  # (riding something with no second jump: off it, and up on foot)
		var go := false
		if way == MapNav.UP:
			var wall := to.length() - 1.0  # (about how far off the ledge's face is)
			if rise > MapNav.SINGLE:  # (a double jump: from a step back, straight up first, or it kicks off the wall)
				if wall < 0.55:
					return _out(m, -line * 0.7, 0)
				go = wall < 1.3
				if go:
					dir = Vector2.ZERO
			else:
				go = wall < 1.25
				buttons |= InputFrame.RUN if wall > 1.5 else 0
		else:
			buttons |= InputFrame.RUN
			var peek := at + Vector3(line.x, 0.0, line.y) * (0.55 + 0.02 * Vector2(p.velocity.x, p.velocity.z).length())
			var c := nav.id_of(nav.md.cell_of(peek))
			go = not nav.open(c) or nav.spot(c).y < at.y - 1.2 or c == m.path[m.i]
			if Vector2(p.velocity.x, p.velocity.z).length() < 2.0 and to.length() > 4.5 and go and back.dot(line) > -0.9:
				go = false if back.length() > 0.5 else go
		if go:  # (someone's in the middle of it, or stood where it lands: after them)
			for q: MapPlayer in map.players:
				if q == p or q.bubble or q.out:
					continue
				var d := Vector2(q.global_position.x - at.x, q.global_position.z - at.z)
				var on := d.dot(line)
				if on > 0.2 and on < minf(to.length(), 1.7) and absf(d.dot(Vector2(-line.y, line.x))) < 0.5 and q.global_position.y - at.y < 4.5 and absf(at.y - q.global_position.y) < 5.0:
					if m.wait_from < int(map.tick) - 90:
						m.wait_from = int(map.tick)
					elif int(map.tick) - m.wait_from > 30:  # (not for ever)
						break
					m.still = 0
					return _out(m, -line * 0.3 if Vector2(p.velocity.x, p.velocity.z).dot(line) > 1.0 else Vector2.ZERO, 0, 0.8)
		if go and not held:
			buttons |= InputFrame.JUMP
		return _out(m, dir, buttons, 0.6)
	# in the air
	var over := at.y > land.y - 0.05
	var left := to.length()
	if rise > MapNav.SINGLE and way == MapNav.UP and not over and p.jumps_used < 2:
		dir = Vector2.ZERO
	if over and (left < 1.1 or to.dot(line) < 0.3) and m.i < m.path.size() - 1 and nav.how(m.path[m.i], m.path[m.i + 1]) == MapNav.WALK:
		var on := nav.spot(m.path[m.i + 1])  # (running on from there)
		dir = Vector2(on.x - at.x, on.z - at.z).limit_length(1.0)
		buttons |= InputFrame.RUN
		left = 0.0  # (it's there: no other jump needed)
	elif over and left < 0.5:
		dir = to  # (right over it: ease off)
	for q: MapPlayer in map.players:  # (not down on someone's head)
		if q != p and not q.bubble and not q.out and q.carried == null:
			var d := Vector2(at.x - q.global_position.x, at.z - q.global_position.z)
			if d.length() < 0.8 and at.y > q.global_position.y - 0.2 and at.y < q.global_position.y + 4.0 and p.velocity.y < 4.0:
				var side := Vector2(-line.y, line.x)
				var s := side.dot(d)
				dir = (dir * 0.5 + side * (signf(s) if absf(s) > 0.05 else (1.0 if p.slot % 2 == 0 else -1.0))).normalized()
				break
	if left > 1.2:
		buttons |= InputFrame.RUN
	if held and p.velocity.y > 1.5:  # (held as long as it takes to get there, no longer)
		var v := maxf(p.velocity.y * 0.5, 8.1) if p.velocity.y > 8.1 else p.velocity.y
		var t := maxf(left - 0.3, 0.0) / clampf(Vector2(p.velocity.x, p.velocity.z).length(), 5.5, 8.2)
		if at.y + v * t - 18.0 * t * t < land.y + 0.5 or at.y + v * v / 72.0 < land.y + 0.35:
			buttons |= InputFrame.JUMP
	elif not held and p.jumps_used < p.max_jumps():
		var short := not over and p.velocity.y < 1.5
		if way == MapNav.OVER and p.velocity.y < 0.0:  # (will it get there before it's down?)
			var v := maxf(Vector2(p.velocity.x, p.velocity.z).length(), 3.0)
			var t := maxf(left - 0.9, 0.0) / v
			short = at.y + p.velocity.y * t - 18.0 * t * t < land.y - 0.1
		if short:
			buttons |= InputFrame.JUMP
	return _out(m, dir, buttons, 0.6)


## The moving platform someone's feet are on ({}: none).
static func _deck_under(map: Node, at: Vector3) -> Dictionary:
	if map.things == null:
		return {}
	for th: Dictionary in map.things.movers:
		if th.shape != null:
			var half: Vector3 = ((th.shape as CollisionShape3D).shape as BoxShape3D).size * 0.5
			var t: Vector3 = th.at
			if absf(at.x - t.x) < half.x + 0.3 and absf(at.z - t.z) < half.z + 0.3 and absf(at.y - t.y - 0.4) < 0.35:
				return th
	return {}


## Over on a moving platform: wait for it, hop on, ride along in the middle of it, hop off at the far side.
static func _ride(p: MapPlayer, map: Node, nav: MapNav, m: BotMind, at: Vector3, land: Vector3) -> Vector3:
	var th: Dictionary = nav.decks.get(m.path[m.i - 1] * nav._n + m.path[m.i], {})
	if th.is_empty():
		m.goal_id = -1
		return Vector3.ZERO
	m.still = 0
	var deck: Vector3 = (th.at as Vector3) + Vector3(0, 0.4, 0)
	var held := p.input.is_held(InputFrame.JUMP)
	var to_deck := Vector2(deck.x - at.x, deck.z - at.z)
	var to_land := Vector2(land.x - at.x, land.z - at.z)
	var on := not _deck_under(map, at).is_empty()
	if on:
		if Vector2(land.x - deck.x, land.z - deck.z).length() < 4.3 and absf(land.y - deck.y) < 2.6:
			return _out(m, to_land.normalized(), InputFrame.RUN | (InputFrame.JUMP if not held else 0), 0.7)
		var in_middle := to_deck + Vector2((m.path.size() * 7 + p.slot * 3) % 5 - 2, 0.0) * 0.25
		return _out(m, in_middle.limit_length(0.8) if in_middle.length() > 0.25 else Vector2.ZERO, 0, 0.6)
	if p.grounded():
		if nav.under(at) == m.path[m.i]:
			return _out(m, to_land.normalized(), 0)
		if to_deck.length() < 3.9 and absf(deck.y - at.y) < 2.4:
			return _out(m, to_deck.normalized(), InputFrame.RUN | (InputFrame.JUMP if not held else 0), 0.7)
		# (waiting for it: a little apart from the others, back from the edge)
		var from := nav.spot(m.path[m.i - 1])
		var line := Vector2(land.x - from.x, land.z - from.z).normalized()
		var place := from + Vector3(-line.y, 0.0, line.x) * (float(p.slot % 3) - 1.0) * 0.75 - Vector3(line.x, 0.0, line.y) * float(p.slot / 3 % 3) * 0.8
		if not nav.straight(from, place):
			place = from
		var back := Vector2(place.x - at.x, place.z - at.z)
		return _out(m, back.limit_length(0.7) if back.length() > 0.45 else Vector2.ZERO, 0)
	# in the air: on to whichever it's nearer to, slowing over it
	var goal := to_land if to_land.length() < to_deck.length() or (Vector2(p.velocity.x, p.velocity.z).dot(to_land) > 0.0 and Vector2(land.x - deck.x, land.z - deck.z).length() < 4.6) else to_deck
	var low := at.y < (land.y if goal == to_land else deck.y) + 0.3 and p.velocity.y < 0.0 and goal.length() > 0.8
	return _out(m, goal.limit_length(1.0), (InputFrame.RUN if goal.length() > 1.2 else 0) | (InputFrame.JUMP if (held and p.velocity.y > 1.5) or (low and not held) else 0), 0.7)


const NOT_ABOARD := Vector3(0.0, 0.0, -1.0)


static func _gap(at: Vector3, mid: Vector3, half: Vector3) -> float:
	return Vector2(maxf(absf(at.x - mid.x) - half.x, 0.0), maxf(absf(at.z - mid.z) - half.z, 0.0)).length()


## In the air for a moving platform: down in a place of its own on it, with another jump if it'd fall short.
static func _leap(p: MapPlayer, m: BotMind, at: Vector3) -> Vector3:
	var top: Vector3 = (m.boat.at as Vector3) + Vector3(0, 0.4, 0)
	var half: Vector3 = ((m.boat.shape as CollisionShape3D).shape as BoxShape3D).size * 0.5
	var to := Vector2(top.x - at.x, top.z - at.z) + Vector2((float(p.slot * 2 % 5) - 2.0) * 0.3 * half.x, (float(p.slot % 2) - 0.5) * 0.6 * half.z)
	var held := p.input.is_held(InputFrame.JUMP)
	var speed := maxf(Vector2(p.velocity.x, p.velocity.z).length(), 4.0)
	var t := _gap(at, top, half) / speed
	var buttons := InputFrame.RUN if to.length() > 1.0 else 0
	if held and p.velocity.y > 1.5:
		buttons |= InputFrame.JUMP if at.y + p.velocity.y * 0.6 * t - 18.0 * t * t < top.y + 0.6 else 0
	elif not held and p.velocity.y < 1.0 and p.jumps_used < p.max_jumps() and at.y + p.velocity.y * t - 18.0 * t * t < top.y + 0.1:
		buttons |= InputFrame.JUMP
	return _out(m, to.limit_length(1.0), buttons, 0.7)


## With someone on a moving platform: on it after them while there's room, a place of its own on it, and off again where
## they got off. NOT_ABOARD: none of that, on as usual.
static func _aboard(p: MapPlayer, map: Node, nav: MapNav, m: BotMind, at: Vector3, la: Vector3, deck: Dictionary, mine: Dictionary, others: Array) -> Vector3:
	var held := p.input.is_held(InputFrame.JUMP)
	m.still = 0
	m.spot = null
	m.anchor = null
	if mine.is_empty():
		var top: Vector3 = (deck.at as Vector3) + Vector3(0, 0.4, 0)
		var to := Vector2(top.x - at.x, top.z - at.z)
		var aboard := 0
		for q: MapPlayer in others:
			if q != p and _deck_under(map, feet(q)) == deck:
				aboard += 1
		if aboard > 4 or to.length() > 13.0 or absf(top.y - at.y) > 2.4:
			return NOT_ABOARD
		var wide: Vector3 = ((deck.shape as CollisionShape3D).shape as BoxShape3D).size * 0.5
		var gap := _gap(at, top, wide)
		var dir := to.normalized()
		var peek := nav.id_of(nav.md.cell_of(at + Vector3(dir.x, 0.0, dir.y) * (0.6 + 0.03 * Vector2(p.velocity.x, p.velocity.z).length())))
		var edge := not nav.open(peek) or nav.spot(peek).y < at.y - 1.2
		if gap < 1.6 or (edge and gap < 6.5):  # (off the edge, and over to it)
			m.path.clear()
			m.goal_id = -1
			if held:
				return _out(m, dir * 0.3, 0)
			m.boat = deck
			return _out(m, dir, InputFrame.RUN | InputFrame.JUMP, 0.8)
		if edge:
			return NOT_ABOARD
		if nav.straight(at, at + Vector3(dir.x, 0.0, dir.y) * 1.5):
			return _out(m, dir, InputFrame.RUN, 0.6)  # (quick, to the edge, before it's off)
		return NOT_ABOARD
	var half: Vector3 = ((mine.shape as CollisionShape3D).shape as BoxShape3D).size * 0.5
	var mid: Vector3 = (mine.at as Vector3) + Vector3(0, 0.4, 0)
	if deck != mine:  # (they're off it: after them, from as near as it goes)
		var tick := int(map.tick)
		if tick >= m.check_at:
			m.check_at = tick + 8
			m.off_id = -1
			var goal := nav.under(la)
			var best_d := INF
			var c := nav.md.cell_of(mid)
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					var id := nav.id_of(c + Vector2i(dx, dz))
					if nav.open(id):
						var s := nav.spot(id)
						var gap := Vector2(maxf(absf(s.x - mid.x) - half.x, 0.0), maxf(absf(s.z - mid.z) - half.z, 0.0)).length()
						var d := s.distance_to(la) + gap
						if gap < 2.6 and absf(s.y - mid.y) < 2.6 and d < best_d:
							best_d = d
							m.off_id = id
			if m.off_id >= 0 and goal >= 0 and m.off_id != goal:
				var way := nav.path(m.off_id, goal, tick)
				if way.is_empty() or way[-1] != goal:
					m.off_id = -1
				for k in range(1, way.size()):
					if nav.how(way[k - 1], way[k]) == MapNav.RIDE:
						m.off_id = -1  # (that's the side they came from)
						break
		if m.off_id >= 0:
			var s := nav.spot(m.off_id)
			return _out(m, Vector2(s.x - at.x, s.z - at.z).normalized(), InputFrame.RUN | (InputFrame.JUMP if not held else 0), 0.7)
	var place := Vector2(mid.x - at.x, mid.z - at.z) + Vector2((float(p.slot * 2 % 5) - 2.0) * 0.42 * half.x / 1.0 * 0.9, (float(p.slot % 2) - 0.5) * half.z)
	return _out(m, place.limit_length(0.8) if place.length() > 0.25 else Vector2.ZERO, 0, 0.6)


## Stay with them: a spot of its own by them while they're about there, after them when they go.
static func follow(p: MapPlayer, map: Node, lead: MapPlayer, others: Array, bots: Array) -> Vector3:
	var m: BotMind = mind(p)
	var nav := MapNav.of(map)
	var tick := int(map.tick)
	var at := feet(p)
	var la := feet(lead)
	var trod := int((BotBrain._map_trail.get(lead.slot, [-1]) as Array)[0])
	var lc := nav.md.cell_of(la)
	var deck := _deck_under(map, la)
	var mine := _deck_under(map, at)
	if not m.boat.is_empty():
		if not p.grounded() and not p.in_water and p.carrier == null and at.y > (m.boat.at as Vector3).y - 2.5:
			return _leap(p, m, at)
		m.boat = {} if p.input.is_held(InputFrame.JUMP) or not mine.is_empty() or p.in_water else m.boat
	if not mine.is_empty() or (not deck.is_empty() and p.grounded()):
		var on: Vector3 = _aboard(p, map, nav, m, at, la, deck, mine, others)
		if on != NOT_ABOARD:
			return on
	if trod >= 0 and nav.open(trod) and (not deck.is_empty() or not (nav.md.has_ground(lc.x, lc.y) or nav.open(nav.id_of(lc)))):
		la = nav.spot(trod)  # (up in the air over nothing, or off on a moving platform: where they last stood)
	if m.lead != lead.slot:
		m.lead = lead.slot
		m.spot = null
	var pace := Vector2(lead.velocity.x, lead.velocity.z).length()
	var apart := 2.4 if p.bot_traits & BotBrain.ROOMY != 0 else 1.8 if p.bot_traits & BotBrain.TIMID != 0 and not m.safe else 0.0
	var gone := m.anchor == null
	if not gone:
		var off: Vector3 = la - (m.anchor as Vector3)
		if not lead.grounded() and not lead.in_water:
			off.y = 0.0  # (only jumping)
		gone = off.length() > (LEASH if pace < 4.5 else 1.5) + apart  # (running off: sooner)
	if gone and m.anchor != null and m.start_at == 0:
		m.start_at = tick + BotMind.reaction(p.slot, p.bot_skill, tick)  # (a moment to notice)
	if gone and tick >= m.start_at:
		m.anchor = null
		m.spot = null
	if m.spot == null and (pace < 1.0 or la != feet(lead)) and (lead.grounded() or lead.in_water):  # (they've stopped: where to stand)
		m.spot = _pick_spot(p, nav, la, others, bots)
		m.anchor = la
		m.start_at = 0
	if m.spot != null:
		var s: Vector3 = m.spot
		var d := Vector2(s.x - at.x, s.z - at.z).length()
		if d < (0.9 if not m.moving else 0.3) and absf(s.y - at.y) < 1.6:
			if m.moving:
				m.look_at = tick + 40 + BotMind.pick(p.slot, tick, 160)
			m.moving = false
			m.path.clear()
			m.still = 0
			if (tick + p.slot * 7) % 40 == 0:
				for q: MapPlayer in others:
					if q != p and Vector2(q.global_position.x - at.x, q.global_position.z - at.z).length() < 0.8 \
							and (q.slot == lead.slot or q.slot < p.slot or not bots.has(q)):
						m.spot = null  # (someone's standing in it: another)
						break
			var mind_out := _mind_out(p, map, at, Vector2.ZERO, 0.0) if p.grounded() else []
			if not mind_out.is_empty():  # (something's coming at it)
				var back: Vector2 = mind_out[0]
				var safe := nav.straight(at, at + Vector3(back.x, 0.0, back.y) * 1.5)
				return _out(m, back if safe else Vector2.ZERO, InputFrame.JUMP if bool(mind_out[1]) and not p.input.is_held(InputFrame.JUMP) else 0, 0.7)
			if p.grounded():
				m.calm_at = tick
			return _stand(p, m, lead, tick)
		m.moving = true
		return go(p, map, s, 0.25, false, others)
	# they're on the move: after them, each a little way behind the one in front
	m.moving = true
	var rank := 0
	for b: MapPlayer in bots:
		if b != p and b.bot_mind != null and (b.bot_mind as BotMind).lead == lead.slot and b.slot < p.slot:
			rank += 1
	return go(p, map, la, 1.7 + 0.55 * (rank % 6) + (apart if apart > 0.0 else -0.45 if p.bot_traits & BotBrain.CLOSE != 0 else 0.0),
		(la - at).length() > 7.0 + apart, others)


static var _next := {}   # a person's slot -> [the next place to go for them, looked up again at this tick]


## Where there's to go for `lead`: a 3D level's goal, or on an island the nearest level that's open and not cleared yet.
## Vector3.INF: nowhere.
static func goal_at(map: Node, nav: MapNav, lead: MapPlayer) -> Vector3:
	if not nav._ends.is_empty():
		return nav._ends[0]
	var tick := int(map.tick)
	var had: Array = _next.get(lead.slot, [Vector3.INF, -1, 0])
	if tick < int(had[1]) and int(had[2]) == nav.get_instance_id():
		return had[0]
	var best := Vector3.INF
	var best_d := INF
	for n: Dictionary in nav.md.nodes:
		if str(n.get("type", "")) != "level" or nav.md.is_cleared(n) or not nav.md.is_unlocked(n):
			continue
		var at := nav.md.cell_top(nav.md.node_cell(n))
		var d := (at - lead.global_position).length()
		if d < best_d:
			best_d = d
			best = at
	_next[lead.slot] = [best, tick + 150, nav.get_instance_id()]
	return best


## On ahead of them towards it, and wait there where they can see it, with a hop now and then: "this way!" (Nowhere to go, or
## no way there: just along with them.)
static func lead_on(p: MapPlayer, map: Node, lead: MapPlayer, others: Array, bots: Array) -> Vector3:
	var m: BotMind = mind(p)
	var nav := MapNav.of(map)
	var tick := int(map.tick)
	var at := feet(p)
	var la := feet(lead)
	var trod := int((BotBrain._map_trail.get(lead.slot, [-1]) as Array)[0])
	if trod >= 0 and nav.open(trod) and (not lead.grounded() or not _deck_under(map, la).is_empty()):
		la = nav.spot(trod)
	if tick >= m.ahead_at and not MapNav.busy(tick):
		m.ahead_at = tick + 22 + p.slot % 5
		var goal := goal_at(map, nav, lead)
		m.ahead = null
		if goal.is_finite():
			var rank := 0  # (two of them showing the way: one a bit further on)
			for b: MapPlayer in bots:
				rank += int(b.slot < p.slot and b.bot_traits & BotBrain.GUIDE != 0)
			m.ahead = _on_the_way(map, nav, la, goal, minf(AHEAD + 1.5 * (rank % 4), p.bot_warp * BotBrain.MAP_TILES * 0.7), tick)
	if m.ahead == null or not m.boat.is_empty() or not _deck_under(map, at).is_empty():
		return follow(p, map, lead, others, bots)  # (a moving platform: across it as they'd go)
	var to: Vector3 = m.ahead
	m.spot = null
	m.anchor = null
	if Vector2(to.x - at.x, to.z - at.z).length() < (0.45 if m.moving else 1.1) and absf(to.y - at.y) < 1.6 and (p.grounded() or p.in_water):
		m.moving = false
		m.still = 0
		m.shuts = 0
		m.path.clear()
		var back := Vector2(la.x - at.x, la.z - at.z)
		if back.length() > 3.0 and p.grounded() and (tick + p.slot * 37) % BECKON < 3:
			return _out(m, Vector2.ZERO, InputFrame.JUMP)
		if back.length() > 1.0 and back.normalized().dot(Vector2(p.face_dir.x, p.face_dir.z)) < 0.8:
			m.stick = back.normalized() * 0.24
			return Vector3(m.stick.x, m.stick.y, 0)
		return _out(m, Vector2.ZERO, 0)
	m.moving = true
	return go(p, map, to, 0.3, true, others)


## About `reach` on along the way from `from` to `goal`: dry, level ground with nothing nasty by it, not in the goal itself.
## null: no way there.
static func _on_the_way(map: Node, nav: MapNav, from: Vector3, goal: Vector3, reach: float, tick: int) -> Variant:
	var way := nav.path(nav.under(from), nav.under(goal), tick)
	var last := from
	var far := 0.0
	var best: Variant = null
	for k in range(1, way.size()):
		var s := nav.spot(way[k])
		far += Vector2(s.x - last.x, s.z - last.z).length() + absf(s.y - last.y)
		last = s
		if nav.kind(way[k]) != MapNav.LAND or nav.by_goal(s) or not crumbling(map, s).is_empty() or nav.how(way[k - 1], way[k]) == MapNav.RIDE:
			continue
		var ok := true
		for g: Array in dangers(map):
			if Vector2(g[0].x - s.x, g[0].z - s.z).length() < float(g[2]) + 1.6:
				ok = false
				break
		if ok and far >= reach:
			return s if best == null or far < reach * 1.5 else best  # (not a long way on, out of their sight)
		if ok and far > 2.5:
			best = s
		if far > reach * 2.5:
			break
	return best


## The nearest coin worth going after for a Collector (not far off, on the way to nowhere bad), or null. Looked for now and
## then; kept till it's gone.
static func coin_for(p: MapPlayer, map: Node, lead: MapPlayer) -> Variant:
	var m: BotMind = mind(p)
	var tick := int(map.tick)
	if m.coin is Dictionary:
		var c: Dictionary = m.coin
		if is_instance_valid(c.get("node")) and not (c.node as Node).is_queued_for_deletion() and m.shuts < 2 \
				and (c.node as Node3D).position.distance_to(lead.global_position) < COIN_LEASH + 3.0:
			return c
		if m.shuts >= 2 and is_instance_valid(c.get("node")):
			m.shuts = 0
			m.skip[(c.node as Node).get_instance_id()] = tick + 900  # (no way to it: not that one for a while)
		m.coin = null
		m.coin_at = tick
	if tick < m.coin_at:
		return null
	m.coin_at = tick + 18 + p.slot % 7
	var nav := MapNav.of(map)
	var at := p.global_position
	var best: Variant = null
	var best_d := COIN_FAR
	for c: Dictionary in map._coins:
		var sp: Node3D = c.node
		var off := sp.position - at
		if absf(off.x) > best_d or absf(off.z) > best_d or c.has("pop") or str(c.get("kind", "coin")) in ["powerup", "green_crown"] \
				or (str(c.get("kind", "")) == "blue" and not bool(c.get("on", false))):
			continue
		var d := Vector2(off.x, off.z).length() + absf(off.y) * 1.5
		if d >= best_d or sp.position.distance_to(lead.global_position) > COIN_LEASH or int(m.skip.get(sp.get_instance_id(), 0)) > tick:
			continue
		var id := nav.id_of(nav.md.cell_of(sp.position))
		if not nav.open(id) or sp.position.y - nav.spot(id).y > 3.4:  # (out over nothing, or too high up)
			continue
		var taken := false
		for b: MapPlayer in BotBrain._map_bots:  # (one of them after each)
			taken = taken or (b != p and b.bot_mind != null and is_same((b.bot_mind as BotMind).coin, c))
		if not taken:
			best_d = d
			best = c
	m.coin = best
	return best


## After coin `c`: over to it, and up for it if it's off the ground.
static func take(p: MapPlayer, map: Node, c: Dictionary, others: Array) -> Vector3:
	var nav := MapNav.of(map)
	var spot: Vector3 = (c.node as Node3D).position
	var at := feet(p)
	var off := Vector2(spot.x - at.x, spot.z - at.z)
	if off.length() < 1.0 and spot.y > at.y + 1.3:
		return _out(mind(p), off * 1.2, InputFrame.JUMP if p.grounded() and not p.input.is_held(InputFrame.JUMP) or p.velocity.y > 0.0 else 0)
	return go(p, map, Vector3(spot.x, nav.spot(nav.id_of(nav.md.cell_of(spot))).y, spot.z), 0.2, false, others)


## Standing about: a look round now and then, mostly at who it's with.
static func _stand(p: MapPlayer, m: BotMind, lead: MapPlayer, tick: int) -> Vector3:
	m.stick = Vector2.ZERO
	if m.look_n > 0:
		m.look_n -= 1
		return Vector3(m.look_dir.x, m.look_dir.y, 0)
	if tick >= m.look_at:
		m.look_at = tick + 90 + BotMind.pick(p.slot, tick, 260)
		var d := lead.global_position - p.global_position
		var toward := Vector2(d.x, d.z).normalized() if BotMind.pick(p.slot, tick, 3, 1) > 0 else Vector2(1, 0).rotated(BotMind.chance(p.slot, tick, 2) * TAU)
		if toward.dot(Vector2(p.face_dir.x, p.face_dir.z)) < 0.8:
			m.look_dir = toward * 0.24  # (just enough to turn)
			m.look_n = 2
	return Vector3.ZERO


## A place to stand by someone at `la`: on ground that's walked onto from there, clear of everyone else and their spots,
## as near as can be to where it already is.
static func _pick_spot(p: MapPlayer, nav: MapNav, la: Vector3, others: Array, bots: Array) -> Vector3:
	var at := feet(p)
	var close := p.bot_traits & BotBrain.CLOSE != 0
	var first := 1.3 if close else NEAR + (2.4 if p.bot_traits & BotBrain.ROOMY != 0 else 0.0)
	var taken: Array[Vector2] = []
	for q: MapPlayer in others:
		if q == p:
			continue
		var theirs: Variant = (q.bot_mind as BotMind).spot if q.bot_mind != null else null
		if bots.has(q) and theirs is Vector3:
			taken.append(Vector2((theirs as Vector3).x, (theirs as Vector3).z))
		elif not bots.has(q):
			taken.append(Vector2(q.global_position.x, q.global_position.z))
	var best := la
	var best_d := INF
	var from := nav.ground_by(la)
	var turn := Vector2(1.0, 0.0).rotated(p.slot * 0.7)
	for ring in 6:
		if best_d < ring * 1.2:
			break  # (no nearer one to come)
		for k in 12:
			var off := turn.rotated(k * TAU / 12.0 + ring * 0.26) * (first + RING * ring)
			var s := la + Vector3(off.x, 0.0, off.y)
			var d := Vector2(s.x - at.x, s.z - at.z).length() + ring * 1.2
			if d >= best_d:
				continue
			var ok := true
			for t in taken:
				if t.distance_to(Vector2(s.x, s.z)) < (1.1 if close else ROOM):
					ok = false
					break
			if not ok or not nav.straight(from, s):
				continue
			s.y = nav.md.surface_y(s) if nav.kind(nav.under(s)) == MapNav.LAND else la.y
			if absf(s.y - la.y) > 1.8 or nav.by_goal(s) or not nav.map.collide.clear_at(s.x, s.y + 0.1, s.z, 1.0, false):
				continue
			for g: Array in dangers(nav.map):
				if Vector2(g[0].x - s.x, g[0].z - s.z).length() < float(g[2]) + 1.6:
					ok = false
					break
			ok = ok and crumbling(nav.map, s).is_empty()
			if nav.map.things != null:
				for th: Dictionary in nav.map.things.spike_traps:
					if absf(s.x - th.at.x) < clampi(int(th.entity.get("w", 1)), 1, 16) * MapData.CELL * 0.5 + 0.5 and absf(s.z - th.at.z) < MapData.CELL * 0.5 + 0.6:
						ok = false
			if not ok:
				continue
			best_d = d
			best = s
	if best == la and nav.ready:  # (no room by them, a thin ledge: as near as its turn lets it)
		best = la + Vector3(turn.x, 0.0, turn.y) * 0.9
		if not nav.straight(from, best):
			best = la
	return best


## Off on its own: somewhere round `home` (no further than `reach`), a look about there, and somewhere else.
static func roam(p: MapPlayer, map: Node, home: Vector3, reach: float, others: Array) -> Vector3:
	var m: BotMind = mind(p)
	var nav := MapNav.of(map)
	var tick := int(map.tick)
	var at := feet(p)
	if m.roam is Vector3:
		var r: Vector3 = m.roam
		if Vector2(r.x - at.x, r.z - at.z).length() < 0.8:
			m.roam = null
			m.roam_until = tick + 60 + BotMind.pick(p.slot, tick, 220)
			m.look_at = tick + 20
		elif m.shuts > 1 or (r - home).length() > reach + 4.0:
			m.roam = null
			m.roam_until = tick
		else:
			return go(p, map, r, 0.6, false, others)
	if tick < m.roam_until:
		m.stick = Vector2.ZERO
		if tick == m.look_at:
			m.look_at = tick + 50
			var d := Vector2(1, 0).rotated(BotMind.chance(p.slot, tick, 3) * TAU) * 0.24
			return Vector3(d.x, d.y, 0)
		return Vector3.ZERO
	for k in 6:
		var off := Vector2(1, 0).rotated(BotMind.chance(p.slot, tick, k) * TAU) * lerpf(3.0, reach, BotMind.chance(p.slot, tick, k + 20))
		var id := nav.id_of(nav.md.cell_of(home + Vector3(off.x, 0.0, off.y)))
		if nav.open(id) and nav.what[id] == MapNav.LAND and absf(nav.spot(id).y - home.y) < 6.0:
			m.roam = nav.spot(id)
			m.shuts = 0
			break
	return Vector3.ZERO
