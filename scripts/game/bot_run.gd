class_name BotRun

## How a bot gets about in a level, from the side: along the ways BotNav knows, each jump tried out in its head first
## (fly()) so it picks the smallest one that gets it there and doesn't land it in the spikes, waiting for what's in the
## way, riding moving platforms, easing in and out. go() gets it somewhere; follow() keeps it with someone, at a spot
## of its own to one side of them.

const HALF := Tuning.BODY_W * 0.5
const SPOT := 74.0           # how far from the person the first spot is, either side...
const ROOM := 62.0           # ...and how far apart they are after that
const LEASH := 150.0         # they've gone this far from where they stood: after them
const LEASH_RUN := 45.0      # ...(running off: sooner)
const AHEAD := 340.0         # how far in front of them someone who leads the way goes, and waits...
const BECKON := 150          # ...with a hop every so many ticks ("this way!")
const HOLDS := [5, 9, 13, 18]
const HIGH := [18, 11]       # ...and the first of a double jump's, for somewhere high up
const HIGH_LESS := [9, 18]   # (or not so high)


static func mind(p: Player) -> BotMind:
	if p.bot_mind == null:
		p.bot_mind = BotMind.new()
	return p.bot_mind


static func feet(p: Player) -> Vector2:
	return Vector2(p.position.x, p.position.y + Tuning.FEET_Y)


static func at_y(p: Player) -> float:
	return p.position.y + Tuning.FEET_Y


static func steady(p: Player) -> bool:
	return p.grounded or p.surfaced and p.level != null and p._in_water()


static func forget(m: BotMind) -> void:
	m.spot = null
	m.anchor = null
	m.start_at = 0
	m.plan = {}
	m.still = 0
	m.shuts = 0


# What a jump of its is like just now, for fly() (body()): on foot with nothing special about it unless told.
static var _run := Tuning.RUN_SPEED
static var _leap := Tuning.JUMP_VELOCITY     # off the ground...
static var _leap_x := 0.0                    # ...which sends it off this fast (0: as fast as it was going)
static var _again := Tuning.JUMP_VELOCITY    # ...and once more in the air (0: it can't)
static var _least := Tuning.MIN_JUMP_VELOCITY
static var _up_g := Tuning.GRAVITY / 60.0
static var _down_g := Tuning.GRAVITY / 60.0
static var _cap := Tuning.MAX_FALL
static var _tall := 40.0
static var _hang := 0                        # holding Jump in the air keeps it up this many ticks (a lizard's flutter, a saucer's hover)...
static var _hang_v := 0.0                    # ...going this fast


## The body of `p` as it is now: on a mount, with a power-up, a pet's perk, a friend on its head; and straight after another
## jump or two a jump is a bigger one, the third a cartwheel with no more in the air after it (Player._jump).
static func body(p: Player) -> void:
	plain_body()
	var up := p.jump_mult() * Stacking.power_factor(p)
	_run = Tuning.RUN_SPEED * p.speed_mult() * (Tuning.MOUNT_SPRINT if p.mount != "" else 1.0)
	_least = Tuning.MIN_JUMP_VELOCITY * up
	_leap = Tuning.JUMP_VELOCITY * up
	_again = _leap
	match p.mount:
		"":
			pass
		"lizard":
			_again = 0.0
			_hang = int((Tuning.FLUTTER_TIME - p.flutter_t) * 60.0)
			_hang_v = Tuning.FLUTTER_RISE
		"saucer":
			_hang = int((Tuning.SAUCER_HOVER - p.flutter_t) * 60.0)
		"bat":
			_again = Tuning.BAT_FLAP * up
	if p.mount != "":
		_tall = 40.0 + Tuning.MOUNT_RAISE
	var g := Tuning.GRAVITY / 60.0
	if Session.twist == "moon":
		g *= Remix.MOON_GRAV
	if p.has_power("moon_boots"):
		g *= Tuning.MOON_GRAVITY
		_cap *= Tuning.MOON_FALL
	_up_g = g
	_down_g = g * PetGrowth.less(p.skills, "feather")
	if p.grounded and p.chain_t > _lag() / 60.0 + 0.001 and absf(p.velocity.x) >= Tuning.CHAIN_MIN_SPEED and signf(p.velocity.x) == float(p.facing):
		if p.jump_chain == 1:
			_leap = Tuning.CHAIN_JUMP_2 * up
		elif p.jump_chain == 2:
			_leap = Tuning.CHAIN_JUMP_3 * up
			_leap_x = float(p.facing) * maxf(absf(p.velocity.x), Tuning.RUN_SPEED * p.speed_mult()) * Tuning.CHAIN_BOOST
			_again = 0.0
			_hang = 0


static func plain_body() -> void:
	_run = Tuning.RUN_SPEED
	_leap = Tuning.JUMP_VELOCITY
	_leap_x = 0.0
	_again = Tuning.JUMP_VELOCITY
	_least = Tuning.MIN_JUMP_VELOCITY
	_up_g = Tuning.GRAVITY / 60.0
	_down_g = _up_g
	_cap = Tuning.MAX_FALL
	_tall = 40.0
	_hang = 0
	_hang_v = 0.0


## Something left in it in the air: a jump, or a flutter.
static func spare(p: Player) -> bool:
	return p.jumps_used < p.max_jumps() or _hang > 0


## A jump tried out: from `at` (feet) at speed `v`, holding Jump for `hold` ticks, a second jump `second` ticks in (-1:
## none), steering for `tx` all the way. {land: where its feet come down, t: ticks} or {dead: true}, {} if it's still
## in the air after a couple of seconds. The same sums Player.step makes, near enough. `low`: coming down below this, it's
## missed what it was after, and that's all it needs to know ({}).
## (Every bot tries a good few of these out each time it jumps, so it's kept quick: the ground's letters in one row
## (_ground), nothing called that can be worked out on the spot.)
static func fly(lv: Level, at: Vector2, v: Vector2, jump: bool, hold: int, second: int, tx: float, run: bool, haz: Array, rise := NAN, low := INF) -> Dictionary:
	const T := float(Level.TILE)
	var ground := Nav.cells(lv)
	var wide := lv.width
	var high := lv.height
	var bottom := high * T + 40.0
	var x := at.x
	var y := at.y
	var vx := v.x
	var vy := _leap if jump else v.y
	var cut := not jump and hold <= 0  # (not a fresh jump, but one still held)
	var speed := _run if run else _run * 0.5
	var since := 0
	var up_g := _up_g
	var down_g := _down_g
	var cap := _cap
	var hang := _hang
	var tall := _tall
	var deck := _aim_deck
	var rising := deck == null and not is_nan(rise)
	var deck_from := Vector2.ZERO
	var deck_way := Vector2.ZERO
	var deck_turn := 0.0
	var deck_half := 0.0
	var along := 0.0  # (keeping up with it takes this much of the stick)
	if deck != null:
		var line := deck_line(deck)
		along = (line[1] as Vector2).x * 60.0 * (0.13 / 45.0 + 1.0 / speed)
		deck_from = line[0]
		deck_way = line[1]
		deck_turn = line[2]
		deck_half = deck.size.x * 0.5
	var keep := _keep
	if jump and _leap_x != 0.0:
		vx = _leap_x
		keep = maxi(keep, int(Tuning.CARTWHEEL_TIME * 60.0))
	var goes: Array[PackedVector2Array] = []  # (...for one that doesn't go straight, where it is every 4 ticks)
	var boxes := PackedFloat32Array()  # (what hurts: its box, and how far it goes in a tick)
	for h: Array in haz:
		var r: Rect2 = h[0]
		var hv: Vector2 = h[1]
		boxes.append_array([r.position.x, r.position.y, r.end.x, r.end.y, hv.x / 60.0, hv.y / 60.0, 1.0 if h.size() > 2 and h[2] else 0.0])
		if h.size() > 3:
			goes.resize(boxes.size() / 7)
			goes[-1] = h[3]
	for k in range(1, 130):
		var d := deck_from
		if deck != null:
			d += deck_way * (k if k <= deck_turn else 2.0 * deck_turn - k)
			tx = d.x + rise
		var s := ((rise if rising and k < second + 8 else tx) - x - vx * 0.13) / 45.0  # (steer(); rise: straight up there first)
		if deck != null:
			s += along if k <= deck_turn else -along
		if k < keep and absf(vx) > speed and (s * vx > 0.0 or absf(s) <= 0.3):
			pass  # (off a roll: the leap keeps its speed)
		elif s > 0.3 or s < -0.3:
			vx = lerpf(vx, clampf(s, -1.0, 1.0) * speed, Tuning.AIR_ACCEL)
		else:
			vx = lerpf(vx, 0.0, Tuning.AIR_DECEL)
		vy = minf(vy + (up_g if vy <= 0.0 else down_g), cap)
		since += 1
		if k == second and _again != 0.0:
			vy = _again
			since = 0
			hold = 18
			cut = false
		if not cut and since > hold and vy < 0.0:
			vy = maxf(vy * Tuning.JUMP_CUT, _least)
			cut = true
		if hang > 0 and second >= 0 and k >= second and vy > -60.0:
			vy = lerpf(vy, _hang_v, 0.2) if _hang_v != 0.0 else move_toward(vy, 0.0, Tuning.SAUCER_BRAKE / 60.0)
			hang -= 1
		var nx := x + vx / 60.0
		var cx := floori((nx + signf(vx) * HALF) / T)
		var cy := floori((y - 3.0) / T)
		var cy2 := floori((y - tall + 2.0) / T)
		if cx < 0 or cx >= wide or cy2 < 0 or cy >= high:
			vx = 0.0
			nx = x
		else:
			var g := ground[cy * wide + cx] | ground[cy2 * wide + cx]
			if cy - cy2 > 1:
				g |= ground[(cy - 1) * wide + cx]
			if g & Nav.SPIKES != 0:
				return {"dead": true}
			if g & Nav.SOLID != 0:
				vx = 0.0
				nx = x
		x = nx
		var ny := y + vy / 60.0
		if deck != null:  # (onto a moving platform: `tx` is from the middle of it)
			if vy > 0.0 and y <= d.y + 6.0 and ny >= d.y:
				if absf(x - d.x) < deck_half + 4.0:
					return {"land": Vector2(x, d.y), "t": k, "deck": true}
			elif vy < 0.0 and ny - tall < d.y + 24.0 and ny > d.y and absf(x - d.x) < deck_half + 12.0:
				return {"dead": true}  # (head into the bottom of it)
			if ny > d.y + 200.0:
				return {"dead": true}
		if vy < 0.0:
			var hy := floori((ny - tall) / T)
			var lx := floori((x - 11.0) / T)
			var rx := floori((x + 11.0) / T)
			if hy < 0 or hy >= high or lx < 0 or rx >= wide:
				vy = 0.0
				ny = y
			else:
				var g := ground[hy * wide + lx] | ground[hy * wide + rx]
				if g & Nav.SPIKES != 0:
					return {"dead": true}
				if g & Nav.SOLID != 0:
					vy = 0.0
					ny = y
		else:
			var row := floori(ny / T)
			if row > floori((y - 0.5) / T) and row < high:  # (past the bottom there's only the drop)
				for off: float in [0.0, -11.0, 11.0]:
					var c := clampi(floori((x + off) / T), 0, wide - 1)
					if not _down.is_empty() and int(_down.get(Vector2i(c, row), 999)) <= k:
						continue
					var g := ground[row * wide + c]
					if g & (Nav.SOLID | Nav.LEDGE) != 0 or (off == 0.0 and g & Nav.SLOPES != 0) or (g & Nav.WATER != 0 and (row == 0 or ground[(row - 1) * wide + c] & Nav.WATER == 0)):
						if (ground[row * wide + clampi(floori((x - 16.0) / T), 0, wide - 1)] | ground[row * wide + clampi(floori((x + 16.0) / T), 0, wide - 1)]) & Nav.SPIKES != 0:
							return {"dead": true}  # (on them, or right beside)
						return {"land": Vector2(x, row * T), "t": k}
		y = ny
		if y > bottom:
			return {"dead": true}
		var fx := floori(x / T)
		var fy := floori((y - 4.0) / T)
		if fx >= 0 and fx < wide and fy >= 0 and fy < high and ground[fy * wide + fx] & Nav.LAVA != 0:
			return {"dead": true}
		for h in range(0, boxes.size(), 7):
			var hx := boxes[h + 4] * k
			var hy := boxes[h + 5] * k
			if h / 7 < goes.size() and not goes[h / 7].is_empty():
				var off := goes[h / 7][mini(k >> 2, 32)]
				hx = off.x
				hy = off.y
			if x + HALF > boxes[h] + hx and x - HALF < boxes[h + 2] + hx and y > boxes[h + 1] + hy and y - tall < boxes[h + 3] + hy:
				if boxes[h + 6] > 0.0 and vy > 60.0 and y - vy / 60.0 <= boxes[h + 1] + hy + 14.0:
					return {"land": Vector2(x, boxes[h + 1] + hy), "t": k, "stomp": true}  # (right on its head: that's the end of it)
				return {"dead": true, "haz": true}
		if y > low and vy > 0.0 and k > second:
			return {}
	return {}


const Nav := preload("res://scripts/game/bot_nav.gd")


static var _aim_deck: Entity = null  # the moving platform fly() is trying to land on
static var _keep := 0                # ...and for how many ticks it keeps the speed of a jump off a roll


## Where the middle of the top of a moving platform will be `k` ticks from now.
static func deck_at(e: Entity, k: int) -> Vector2:
	var line := deck_line(e)
	return line[0] + line[1] * (k if k <= float(line[2]) else 2.0 * float(line[2]) - k)


## The way it's going: [the middle of its top now, how far it goes in a tick, how many ticks till it turns back].
static func deck_line(e: Entity) -> Array:
	var path: Array = e.get("path")
	var top := Vector2(0.0, -e.size.y * 0.5)
	var t := int(e.get("target"))
	if path.size() < 2 or t < 0 or t >= path.size() or int(e.prop("channel", 0)) > 0 and not e.world.channel(int(e.prop("channel", 0))):
		return [e.position + top, Vector2.ZERO, 0.0]
	var to: Vector2 = (e.get("origin") as Vector2) + path[t]
	var left := e.position.distance_to(to)
	var go := float(e.get("speed")) / 60.0
	if left <= 0.5 or go <= 0.0:
		return [e.position + top, Vector2.ZERO, 0.0]
	return [e.position + top, (to - e.position) / left * go, left / go]


## The jump (or jumps) that gets it onto a moving platform from here: {hold, second, off}, {} if there's none.
static func pick_deck(p: Player, w: World, deck: Entity, at: Vector2, v: Vector2) -> Dictionary:
	var half := deck.size.x * 0.5
	var out := {}
	_aim_deck = deck
	for second in ([-1, 24, 32] if _again != 0.0 or _hang > 0 else [-1]):
		for hold: int in (HOLDS if second < 0 else [9]):
			for off: float in [(float(p.slot * 2 % 5) - 2.0) * 0.3 * half, 0.0]:
				var r := fly(w.level, at, v, true, hold, second, 0.0, true, [], off)
				if r.has("deck") and not _head_under(p, w, r.land, int(r.t)):
					out = {"hold": hold, "second": second, "off": off}
					break
			if not out.is_empty():
				break
		if not out.is_empty():
			break
	_aim_deck = null
	return out


## Ground that won't be there long once it's stood on (or isn't now).
static func drops(lv: Level, at: Vector2) -> bool:
	var c := Level.cell_of(at + Vector2(0.0, 6.0))
	return Nav._falls.has(c) or lv.ch_str(c.x, c.y) == "X"


## Steering in the air for somewhere `d` px off, going `vx`: all the way over, easing off as it gets there.
static func steer(d: float, vx: float) -> float:
	var s := clampf((d - vx * 0.13) / 45.0, -1.0, 1.0)
	return s if absf(s) > 0.3 else 0.0


## Which jump gets it from here onto the ledge `hop` goes to: {hold, second, tx}, the smallest that does, and not down
## on anyone's head; {} if none does; {wait: true} if it's only something (or someone) in the way that'll have moved on
## in a moment.
## `goal`: where it's off to after that: far enough on, and it jumps to land running. `early`: well before the edge, so only
## a single jump that's sure to make it.
static func pick_jump(p: Player, w: World, hop: Dictionary, at: Vector2, v: Vector2, goal := Vector2.INF, early := false) -> Dictionary:
	var land: Vector2 = hop.land
	var lo := float(hop.lo) + 12.0
	var hi := float(hop.hi) - 12.0
	var haz := _near_hazards(at, land)
	var held_up := false
	var inside := clampf(land.x, lo, hi)
	# (a bit further in than the very edge, if there's room, and not all to the same place)
	var way := signf(land.x - at.x)
	var deep := clampf(land.x + way * (30.0 + 24.0 * (p.slot % 4)), lo, hi)
	var crowded := {}
	var rise := float(hop.launch) if int(hop.kind) == Nav.UP and not Nav._oneway(w.level, int(land.x / Level.TILE), int(land.y / Level.TILE)) else NAN
	var aims: Array[float] = [inside]
	if absf(deep - inside) > 8.0:
		aims.push_front(deep)
	if goal.is_finite() and absf(goal.x - land.x) > 200.0 and absf(goal.x - at.x) > 260.0:
		aims.push_front(at.x + signf(goal.x - at.x) * 520.0)
	var slack := -12.0 if not early else 22.0
	var wide := int(hop.kind) == Nav.LEAP
	for second: int in ([24, 32, 42, 52] if wide else [-1, 24, 32] if not early else [-1]):
		if second >= 0 and _again == 0.0 and _hang == 0:
			continue
		for hold: int in (HOLDS if second < 0 else HIGH if wide or at.y - land.y > 200.0 else HIGH_LESS):
			for tx: float in aims:
				var r := fly(w.level, at, v, true, hold, second, tx, true, haz, rise if second >= 0 else NAN, land.y + 24.0)
				if r.has("land"):
					var on: Vector2 = r.land
					if (absf(on.y - land.y) < (20.0 if not r.has("stomp") else 90.0) and on.x > float(hop.lo) + slack and on.x < float(hop.hi) - slack) \
							or (wide and (on.x - at.x) * way > 100.0 and absf(on.y - land.y) < 140.0):
						var plan := {"hold": hold, "second": second, "tx": tx}
						if wide:
							plan.over = at.x
						if not is_nan(rise):
							plan.col = rise
						if second >= 0 and not is_nan(rise):
							plan.rise = rise
						if not _head_under(p, w, on, int(r.t)):
							return plan
						if crowded.is_empty():
							crowded = plan
				elif r.has("haz"):
					held_up = true
		if not crowded.is_empty():
			crowded.wait = true
			return crowded
	return {"wait": true} if held_up else {}


## Whether someone will be standing just there `t` ticks from now.
static func _head_under(p: Player, w: World, at: Vector2, t: int) -> bool:
	for q: Player in BotBrain._lv_standing:
		if q != p and absf(q.position.x + q.velocity.x * (t / 60.0 if absf(q.velocity.x) > 220.0 else minf(t / 60.0, 0.4)) - at.x) < 34.0 and absf(q.position.y + Tuning.FEET_Y - at.y) < 50.0:
			return true
	return false


static func _near_hazards(a: Vector2, b: Vector2) -> Array:
	var box := Rect2(a, Vector2.ZERO).expand(b).grow_individual(90.0, 330.0, 90.0, 80.0)
	var out: Array = []
	var me := Rect2(a.x - HALF, a.y - 40.0, HALF * 2.0, 40.0)  # (one it's touching already, it can't not)
	for h: Array in _hurts:
		var reach: Rect2 = h[0]
		if h.size() > 3:  # (wherever it gets to)
			for k in range(0, 33, 4):
				reach = reach.merge(Rect2((h[0] as Rect2).position + (h[3] as PackedVector2Array)[k], (h[0] as Rect2).size))
		if reach.intersects(box) and not (h[0] as Rect2).intersects(me):
			out.append(h)
	return out


static func _lag() -> float:
	return float(Net.lockstep.delay) if Net.lockstep != null else 0.0


## To `goal` (a place to stand, px) and there by `stop`; `hurry`: run whenever it's more than a step off.
static func go(p: Player, w: World, goal: Vector2, stop: float, hurry: bool) -> Vector3:
	var m := mind(p)
	var lv := w.level
	var tick := w.tick_count
	var held := p.input.is_held(InputFrame.JUMP)
	var on := steady(p)
	var at := feet(p)
	var ahead := at.x + p.velocity.x * _lag() / 60.0
	# getting anywhere?
	if tick - m.was_tick > 45:
		m.was_at = Vector3(at.x, at.y, 0.0)
		m.was_tick = tick
		m.still = 0
	elif tick - m.was_tick >= 20:
		if Vector2(m.was_at.x, m.was_at.y).distance_to(at) < 14.0:
			m.still += tick - m.was_tick
		else:
			m.still = maxi(m.still - 40, 0)
			if m.still == 0:
				m.shuts = 0
		m.was_at = Vector3(at.x, at.y, 0.0)
		m.was_tick = tick
	if p.mount != "" and on and m.still >= 40 and not p.input.is_held(InputFrame.GRAB):
		m.still = 0
		return Vector3(0.0, 0.0, InputFrame.GRAB)  # (not getting through here riding: off, and on by foot)
	if not on and p.carrier == null and p._in_water():  # (under the water: up to the top first)
		m.plan = {}
		p.bot_hop = {}
		var side := signf(goal.x - at.x)
		return Vector3(side if not BotBrain._blocked(p, w, side) else 0.0, -1.0, InputFrame.RUN)
	# --- a jump it's in the middle of
	if not m.plan.is_empty():
		var t := tick - int(m.plan.t0)
		if t > 6 + int(_lag()) and on or t > 130 or p.carrier != null:
			m.plan = {}
		else:
			if absf(goal.x - float(m.plan.get("goal", m.plan.tx))) > 90.0 and (tick + p.slot) % 6 == 0:
				_go_on(p, w, m, t, goal)
			return _fly_on(p, w, m, t, held)
	if not on and m.board == null and p.carrier == null and not p.ladder and not p._in_water() and p.velocity.y > -850.0:
		if not p.bot_hop.is_empty() and not p.bot_hop.has("none"):  # (not one from before it was moved, or knocked well off its way)
			var to: Vector2 = p.bot_hop.land
			if to.distance_to(at) > 520.0 or (to.distance_to(goal) > at.distance_to(goal) + 60.0 and to.distance_to(at) > 130.0):
				p.bot_hop = {}
		var hp := p.bot_hop
		var has_hop := not hp.is_empty() and not hp.has("none")
		if not has_hop or int(hp.kind) in [Nav.WALK_OFF, Nav.ACROSS, Nav.UP, Nav.SLOPE, Nav.LEARNT, Nav.LEAP]:
			m.plan = {"t0": tick - 20, "hold": 0, "second": -1, "tx": float(hp.land.x) if has_hop else goal.x, "y": float(hp.land.y) if has_hop else goal.y}
			if has_hop:
				m.plan.lo = hp.lo
				m.plan.hi = hp.hi
			else:
				m.plan.goal = goal.x
				m.plan.any = true  # (on the same ground, or nowhere known: anywhere safe will do)
			if p.velocity.y > 0.0:
				_rethink(p, w, m, 20)
			return _fly_on(p, w, m, 20, held)
	if on:
		m.board = null
		var mine := deck_under(at)
		if mine != null:
			return _on_deck(p, w, m, mine, goal, at, held)
	elif m.board != null and is_instance_valid(m.board):
		return _to_deck(p, w, m, m.board, at, held)
	# --- the next hop of its way
	if on or p.bot_hop.is_empty():
		p.bot_hop = Nav.next_hop(p, w, goal)
		if on and not _down.is_empty() and not p.bot_hop.is_empty() and not p.bot_hop.has("none") and Nav.gone_ahead(p, w, p.bot_hop, goal, _down):
			var firm := Nav.next_hop(p, w, goal, -1, 0, true)  # (what's next has dropped away: round it, or over it all in one)
			if firm.has("land"):
				p.bot_hop = firm
	elif Nav.arrived(p, p.bot_hop):
		p.bot_hop = Nav.next_hop(p, w, goal, int(p.bot_hop.to), int(p.bot_hop.get("sig", 0)))
	var hop := p.bot_hop
	if hop.has("none") or hop.is_empty():
		if hop.has("none") and on:
			m.still += 1
			if m.still > 90:
				m.still = 30
				m.shuts += 1
		return _along(p, w, m, goal, stop, hurry, ahead, on, held, hop.has("none"))
	if m.still >= 60 and int(hop.kind) != Nav.RIDE:  # (this hop isn't working out: some other way, if there is one)
		m.still = 20
		m.shuts += 1
		Nav.blame(lv, hop, p.position)
		if on and not held:
			return Vector3(signf(float(hop.launch) - at.x), 0.0, InputFrame.JUMP)
	match int(hop.kind):
		Nav.RIDE:
			return _ride(p, w, m, hop, at, on, held)
		Nav.SLOPE:
			var dir := signf(float(hop.land.x) - at.x)
			if not on:
				return Vector3(dir, 0.0, InputFrame.RUN)
			var far := absf(goal.x - ahead)
			var bump := BotBrain._blocked(p, w, dir) and Nav._solid(lv, floori((at.x + dir * 30.0) / Level.TILE), floori((at.y - 40.0) / Level.TILE))
			return Vector3(dir, 0.0, (InputFrame.RUN if far > 170.0 or hurry else 0) | (InputFrame.JUMP if bump and not held else 0))
		Nav.ACROSS, Nav.UP, Nav.LEAP:
			if on:
				return _take_off(p, w, m, hop, at, ahead, held, goal)
		Nav.LEARNT:
			if on and m.still < 30:
				return _take_off(p, w, m, hop, at, ahead, held, goal)
			if on:
				var dx := float(hop.launch) - ahead
				if absf(dx) < 16.0 and not held:
					return Vector3(signf(float(hop.land.x) - at.x), 0.0, InputFrame.JUMP)
				return Vector3(0.0 if absf(dx) < 8.0 else signf(dx), 0.0, InputFrame.RUN if absf(dx) > 90.0 else 0)
			var off := float(hop.land.x) - at.x
			var low := p.velocity.y > 0.0 and at.y > float(hop.land.y) - 10.0 and spare(p)
			return Vector3(0.0 if absf(off) < 12.0 else signf(off), 0.0, InputFrame.RUN | (InputFrame.JUMP if (low and not held) or (held and p.velocity.y < -100.0) else 0))
		Nav.WALK_OFF:
			if on:
				var dx := float(hop.launch) - ahead
				var out := signf(dx) if absf(dx) > 6.0 else signf(float(hop.land.x) - at.x)
				if out == 0.0:
					out = 1.0 if float(hop.launch) > at.x else -1.0
				if absf(float(hop.land.x) - float(hop.launch)) > 40.0 and p.bot_skill >= 2:
					return _take_off(p, w, m, hop, at, ahead, held, goal)  # (what's under it is a bit further out: a jump to it)
				if _wait_for(p, w, m, out):
					return Vector3.ZERO
				if absf(dx) < 130.0 and p.bot_skill >= 3 and (goal.x - at.x) * out > 260.0 and _runs_off(p, w, m, hop, at, out, goal):
					if absf(dx) < 46.0:
						m.plan = {"t0": w.tick_count, "hold": 0, "second": -1, "tx": at.x + out * 420.0, "y": m.off_land.y, "any": true, "goal": goal.x}
					return Vector3(out, 0.0, InputFrame.RUN)
				var jump := absf(dx) > 50.0 and BotBrain._blocked(p, w, out, false)
				return Vector3(out, 0.0, (InputFrame.RUN if absf(dx) > 90.0 else 0) | (InputFrame.JUMP if jump and not held else 0))
	var out := BotBrain._follow_hop(p, w, hop, hurry or absf(float(hop.launch) - at.x) > 90.0, 0, false)
	if on and _wait_for(p, w, m, out.x):
		return Vector3.ZERO
	return out


## Off the end of a ledge without slowing down: does that come down somewhere good, on its way? (Worked out once for each.)
static func _runs_off(p: Player, w: World, m: BotMind, hop: Dictionary, at: Vector2, out: float, goal: Vector2) -> bool:
	var key := Vector2i(int(hop.from) * 1000 + int(hop.to), w.tick_count / 40)
	if m.off_key != key:
		m.off_key = key
		var from := Vector2(float(hop.launch) - out * (Level.TILE * 0.5 - HALF), at.y)
		var r := fly(w.level, from, Vector2(out * Tuning.RUN_SPEED, 0.0), false, 0, -1, from.x + out * 420.0, true, _near_hazards(from, hop.land))
		m.off_ok = r.has("land") and absf(goal.x - float(r.land.x)) < absf(goal.x - from.x) and not drops(w.level, r.land) and not _head_under(p, w, r.land, int(r.t))
		m.off_land = r.land if r.has("land") else Vector2.ZERO
	return m.off_ok


## Up to `x` and no further, in good time.
static func _halt(p: Player, x: float, ahead: float) -> Vector3:
	var d := x - ahead
	if absf(d) < 12.0 or (d * p.velocity.x > 0.0 and absf(d) < absf(p.velocity.x) * 0.11):
		return _brake(p, signf(p.velocity.x)) if absf(p.velocity.x) > 30.0 else Vector3.ZERO
	return Vector3(clampf(d / 70.0, -1.0, 1.0), 0.0, InputFrame.RUN if absf(d) > 130.0 else 0)


## Going along with a jump it picked: Jump held as long as it said, again when it said, steering for where it lands.
## Looked at again every few ticks: knocked off it, or about to miss, and it thinks of something else (_rethink).
static func _fly_on(p: Player, w: World, m: BotMind, t: int, held: bool) -> Vector3:
	var plan := m.plan
	if t > 2 + int(_lag()) and (w.tick_count + p.slot) % 5 == 0:
		_rethink(p, w, m, t)
	var tx := float(plan.tx)
	var x := p.position.x + p.velocity.x * _lag() / 60.0
	var want := steer(tx - x, p.velocity.x)
	var buttons := InputFrame.RUN
	var second := int(plan.second)
	if plan.has("rise") and t < second + 8:
		want = steer(float(plan.rise) - x, p.velocity.x)
	elif plan.has("any") and second < t and p.velocity.y > 0.0 and p.wall_side != 0 and p.is_on_wall() and want * p.wall_side > 0.0:
		# up against a wall on the way down: no sliding all the way down it, off it and back towards where it's going
		var to := float(plan.get("goal", tx))
		plan.tx = to if (to - p.position.x) * p.wall_side < 0.0 else p.position.x - p.wall_side * 6.0
		want = steer(float(plan.tx) - x, p.velocity.x)
	if second >= 0 and t >= second - 2 and t < second and p.can_wall_jump():
		plan.second = second + 2  # (Jump against a wall kicks off it: a step out from it first)
		return Vector3(-p.wall_side, 0.0, buttons)
	if plan.get("pound", false) and m.prey != null and is_instance_valid(m.prey) and (m.prey as Enemy).alive and p.pound == Player.Pound.NONE:
		var it := m.prey as Enemy  # (right over it: down on its back)
		if t > 8 and absf(it.position.x + it.velocity.x * 0.25 - x) < 22.0 and it.hit_rect().position.y - at_y(p) > 36.0:
			return Vector3(want, 0.0, InputFrame.POUND)
	if t < int(plan.hold) + 1 and (second < 0 or t < second - 2):
		if held or t <= int(plan.get("kick", 0)) + int(_lag()) + 1:  # (let go of already: pressing it again would be its other jump)
			buttons |= InputFrame.JUMP
	elif second >= 0 and t >= second - 1 and (t < second + 18 or _hang > 0):
		buttons |= InputFrame.JUMP
	return Vector3(want, 0.0, buttons)


## They've moved on since it jumped: the same jump, but coming down further on their way if it can.
static func _go_on(p: Player, w: World, m: BotMind, t: int, goal: Vector2) -> void:
	var plan := m.plan
	var at := feet(p)
	var d := goal.x - at.x
	var tx := at.x + clampf(d, -420.0, 420.0)
	plan.goal = goal.x
	var second := int(plan.second) - t if int(plan.second) > t else -1
	var r := fly(w.level, at, p.velocity, false, maxi(int(plan.hold) + 1 - t, 0), second, tx, true, _near_hazards(at, Vector2(tx, plan.y)), float(plan.get("rise", NAN)) if second >= 0 else NAN)
	if r.has("land") and (plan.has("any") or _fine(r, plan, float(plan.get("lo", -INF)), float(plan.get("hi", INF)), float(plan.y))) and not _head_under(p, w, r.land, int(r.t)):
		plan.tx = tx


## In the air: will it still come down where it meant to? If not, the best of what it could do from here: steer
## somewhere else, or jump again, now or in a moment. The ledge it's after for choice, else anywhere safe.
static func _rethink(p: Player, w: World, m: BotMind, t: int) -> void:
	_keep = int(p.roll_jump_t * 60.0)
	_think_again(p, w, m, t)
	_keep = 0


static func _think_again(p: Player, w: World, m: BotMind, t: int) -> void:
	var plan := m.plan
	var lv := w.level
	var at := feet(p)
	var lo := float(plan.get("lo", -INF))
	var hi := float(plan.get("hi", INF))
	var y := float(plan.y)
	var haz := _near_hazards(at, Vector2(plan.tx, y))
	var more := spare(p)
	var second := int(plan.second)
	var left := maxi(int(plan.hold) + 1 - t, 0) if p.velocity.y < 0.0 else 0
	if second >= 0 and t >= second:
		left = maxi(second + 18 - t, 0) if p.velocity.y < 0.0 else 0
		second = -1
	var r := fly(lv, at, p.velocity, false, left, second - t if second >= 0 else -1, plan.tx, true, haz, float(plan.get("rise", NAN)) if second >= 0 else NAN)
	var any := plan.has("any")
	var best := {}
	var best_s := INF
	var to := float(plan.get("goal", plan.tx))
	if r.has("land") and (any or _fine(r, plan, lo, hi, y)) and (int(r.t) > 25 or not _head_under(p, w, r.land, int(r.t))):
		if not any or not more or absf(to - at.x) < 200.0 or absf((r.land as Vector2).x - to) < absf(at.x - to) - 30.0 or p.velocity.y < 0.0:
			return
		best_s = 90.0 + clampf((absf((r.land as Vector2).x - to) - absf(at.x - to)) * 0.4, -130.0, 130.0)  # (up against a wall, say: unless there's something better)
	# the same again, held longer or with its other jump (up the side of a ledge first, if that's the way in)
	if is_finite(lo):
		var inside := clampf(float(plan.tx), lo + 14.0, hi - 14.0)
		var longer: Array = [left + 5, left + 10] if left > 0 and p.input.is_held(InputFrame.JUMP) else []
		for h: int in longer:
			r = fly(lv, at, p.velocity, false, h, -1, inside, true, haz, NAN, y + 24.0)
			if r.has("land") and _fine(r, plan, lo, hi, y) and not _head_under(p, w, r.land, int(r.t)):
				plan.hold = t + h
				plan.second = -1
				plan.tx = inside
				return
		if more:
			for js: int in [2, 7, 13, 20]:
				r = fly(lv, at, p.velocity, false, left, js + int(_lag()), inside, true, haz, float(plan.get("col", NAN)), y + 24.0)
				if r.has("land") and _fine(r, plan, lo, hi, y) and not _head_under(p, w, r.land, int(r.t)):
					plan.hold = t + left if left > 0 else 0
					plan.second = t + js + int(_lag())
					plan.tx = inside
					if plan.has("col"):
						plan.rise = plan.col
					return
	var wide := lv.width * float(Level.TILE) - 40.0
	var goals: Array[float] = [float(plan.tx)]
	if absf(to - at.x) > 200.0:
		goals.append(at.x + signf(to - at.x) * 420.0)
	if is_finite(lo):
		goals.append(clampf(at.x, lo + 14.0, hi - 14.0))
	goals.append(at.x)
	goals.append(at.x + 130.0)
	goals.append(at.x - 130.0)
	var now := 2 + int(_lag())
	for jump: int in ([-1, now, now + 12] if more else [-1]):
		for g in goals:
			if g < 40.0 or g > wide:
				continue
			r = fly(lv, at, p.velocity, false, 0, jump, g, true, haz)
			if not r.has("land"):
				continue
			var on: Vector2 = r.land
			var s := (130.0 + clampf((absf(on.x - to) - absf(at.x - to)) * 0.4, -130.0, 130.0) if any else 0.0 if _fine(r, plan, lo, hi, y) else 300.0 + absf(on.x - float(plan.tx)) + absf(on.y - y)) + (60.0 if jump >= 0 else 0.0) \
				+ (120.0 if _head_under(p, w, on, int(r.t)) else 0.0) + (90.0 if any and drops(lv, on) else 0.0)
			if s < best_s:
				best_s = s
				best = {"hold": 0, "second": t + jump if jump >= 0 else -1, "tx": g}
		if best_s < (100.0 if any else 60.0):
			break
	if (best.is_empty() or best_s > 290.0) and p.can_wall_jump() and not p.input.is_held(InputFrame.JUMP):
		for again: int in [-1, 22]:  # (off the wall it's sliding down, and maybe a jump after that)
			for g in goals:
				r = fly(lv, at, Vector2(-p.wall_side * Tuning.WALL_JUMP_X, Tuning.WALL_JUMP_Y), false, 18, again, g, true, haz)
				if r.has("land"):
					var on: Vector2 = r.land
					var s := 30.0 if any or _good(on, lo, hi, y) else 340.0 + absf(on.x - float(plan.tx)) + absf(on.y - y)
					if s < best_s:
						best_s = s
						best = {"hold": t + 18, "second": t + again if again > 0 else -1, "tx": g, "kick": t}
	if best.is_empty():
		if best_s < INF:
			return  # (no: as it was)
		if more and p.velocity.y > 0.0:
			best = {"hold": 0, "second": t + now, "tx": plan.tx}
		else:
			return
	plan.erase("rise")
	plan.merge(best, true)


static func _good(on: Vector2, lo: float, hi: float, y: float) -> bool:
	return on.x > lo - 12.0 and on.x < hi + 12.0 and absf(on.y - y) < 20.0


## ...or as good as: on the head of something standing there, or (over a wide gap) on something on the way across.
static func _fine(r: Dictionary, plan: Dictionary, lo: float, hi: float, y: float) -> bool:
	var on: Vector2 = r.land
	if _good(on, lo, hi, y) or (r.has("stomp") and on.x > lo and on.x < hi and on.y < y and on.y > y - 90.0):
		return true
	return plan.has("over") and absf(on.y - y) < 140.0 and (on.x - float(plan.over)) * signf(float(plan.tx) - float(plan.over)) > 100.0


## Off someone's head: on the way it was going if there's a jump that way (it's a good high start), else just clear of them.
static func off_head(p: Player, w: World, to: Player) -> Vector3:
	var at := feet(p)
	var dx := to.position.x - at.x if to != null else 0.0
	var dir := signf(dx) if absf(dx) > 60.0 else (1.0 if p.slot % 2 == 0 else -1.0)
	var wide := w.level.width * float(Level.TILE) - 44.0
	var haz := _near_hazards(at, at + Vector2(dir * 300.0, 0.0))
	var hop := p.bot_hop
	if absf(dx) > 200.0 and not hop.is_empty() and not hop.has("none") and int(hop.kind) in [Nav.UP, Nav.ACROSS, Nav.LEAP] and (hop.land as Vector2).distance_to(at) < 420.0:
		var plan := pick_jump(p, w, hop, at, p.velocity, feet(to))
		if plan.has("hold") and not plan.has("wait"):
			plan.merge({"t0": w.tick_count, "y": hop.land.y, "lo": hop.lo, "hi": hop.hi, "goal": to.position.x})
			mind(p).plan = plan
			return Vector3(signf(float(plan.tx) - at.x), 0.0, InputFrame.JUMP | InputFrame.RUN)
	var tries: Array = [[dir * 110.0, 6], [-dir * 110.0, 6]]
	if absf(dx) > 200.0:
		tries = [[dir * 420.0, 6], [dir * 420.0, 18], [dir * 200.0, 9], [dir * 110.0, 6], [-dir * 110.0, 6]]
	for pass_ in 2:
		for k: Array in tries:
			var tx := clampf(at.x + float(k[0]), 44.0, wide)
			var r := fly(w.level, at, p.velocity, true, int(k[1]), -1, tx, true, haz)
			if r.has("land") and (pass_ == 1 or not _head_under(p, w, r.land, int(r.t))):
				mind(p).plan = {"t0": w.tick_count, "hold": int(k[1]), "second": -1, "tx": tx, "y": r.land.y, "any": true, "goal": to.position.x if absf(dx) > 200.0 else tx}
				return Vector3(signf(tx - at.x), 0.0, InputFrame.JUMP | InputFrame.RUN)
	return Vector3(dir, 0.0, InputFrame.JUMP)


const BANK_REACH := 34.0   # its middle this close to the bank: up and out from here
const BANK_IDLE := 40      # whoever it carries let go of the stick: this many ticks for them to go on, then it sees to it itself

## In the water with someone on its head: up to the top, over to a bank, and a leap out onto it, all the way till it's stood
## there (null: it isn't in the water, or getting out). `r`, the person up there (if any), points which way; they swim it
## about as they like till they come up against a bank. Nobody steering: the nearest bank (bots: rather the one `to` is by).
static func ashore(p: Player, w: World, r: Player, to: Player) -> Variant:
	var m := mind(p)
	var wet := p._in_water()
	if not wet and (p.grounded or m.bank == 0):
		m.bank = 0
		return null
	m.plan = {}
	m.board = null
	p.bot_hop = {}
	var stick := Vector2.ZERO
	if r != null:
		stick = Vector2(r.sync_dir().x, signf(r.input.move_y) if absf(r.input.move_y) > 0.5 else 0.0)
		if stick != Vector2.ZERO or r.input.is_held(InputFrame.JUMP):
			m.bank_led = w.tick_count
		if r.holding_down():
			stick.y = 1.0
		if stick.x != 0.0:
			m.bank = int(stick.x)
	if m.bank == 0:
		var side := 0.0
		if r == null and to != null and to != p:
			side = signf(to.position.x - p.position.x)
		m.bank = _nearest_bank(p, w, side)
	if wet:
		m.bank_at = _bank(w.level, p.position, m.bank)
	var dir := float(m.bank)
	var gap := (m.bank_at.x - p.position.x) * dir  # (less than nothing: over the bank already)
	var held := p.input.is_held(InputFrame.JUMP)
	var shut := wet and (w.level.is_solid_cell(Level.cell_of(p.position + Vector2(dir * BANK_REACH, -Tuning.SWIM_PROBE))) \
		or w.level.is_solid_cell(Level.cell_of(p.position + Vector2(dir * BANK_REACH, 0.0))))
	if r != null and (stick.y > 0.0 or (gap > BANK_REACH and not shut and (stick.x != 0.0 or (stick.y == 0.0 and w.tick_count - m.bank_led < BANK_IDLE)))):
		var out := StackSync.bot_carry(p, r)
		out.y = stick.y
		return out
	if not wet:  # out of it: on over the edge, no higher than it takes (and once more in the air, if it's a high one)
		var over := m.bank_at.y - p.position.y - Tuning.FEET_Y
		var low := p.velocity.y > -40.0 and over < 0.0 and gap > -BANK_REACH
		return Vector3(dir if gap > -BANK_REACH or stick.x != 0.0 else 0.0, 0.0, InputFrame.RUN | (InputFrame.JUMP if (p.velocity.y < 0.0 and over < 30.0) or (low and not held) else 0))
	var depth := w.level.liquid_depth(p.position - Vector2(0, Tuning.SWIM_PROBE))
	if depth >= Tuning.SWIM_SURFACE_BAND:
		return Vector3(0.0 if shut else dir, -1.0, InputFrame.RUN)
	var leap := gap <= BANK_REACH and (not held or p.velocity.y < -200.0)
	return Vector3(dir, 0.0, InputFrame.RUN | (InputFrame.JUMP if leap else 0))


## In the water, or on its way out of it, with someone on its head? (They stay on till it's out.)
static func wading(b: Player) -> bool:
	return b.is_a_bot() and (b._in_water() or mind(b).bank != 0)


## The bank of the water at `at`, going `dir`: its edge and the top of it (px).
static func _bank(lv: Level, at: Vector2, dir: int) -> Vector2:
	var c := Level.cell_of(at - Vector2(0, Tuning.SWIM_PROBE))
	while lv.in_water(Vector2((c.x + 0.5) * Level.TILE, (c.y - 0.5) * Level.TILE)):
		c.y -= 1
	for k in range(1, 40):
		var x := c.x + dir * k
		if Nav._solid(lv, x, c.y):
			var y := c.y
			while y > 0 and Nav._solid(lv, x, y - 1):
				y -= 1
			return Vector2((x if dir > 0 else x + 1) * Level.TILE, y * Level.TILE)
	return Vector2(at.x + dir * 40.0 * Level.TILE, c.y * Level.TILE)


## Which way is out soonest: the nearer bank, unless it's a high one or something's prowling over it; rather on `side`, when that's not much further.
static func _nearest_bank(p: Player, w: World, side: float) -> int:
	var best := 1
	var least := INF
	for dir: int in ([1, -1] if p.velocity.x >= 0.0 else [-1, 1]):
		var b := _bank(w.level, p.position, dir)
		var cost := absf(b.x - p.position.x) + maxf(p.position.y - b.y - 130.0, 0.0) * 3.0 - (200.0 if side == dir else 0.0)
		if BotBrain._enemy_near(b - Vector2(0, 120.0), w, 420.0) != null:
			cost += 500.0
		if cost < least:
			least = cost
			best = dir
	return best


## Out of a roll with a jump off it, far and fast, if there's one that comes down well on its way (or it'd stop dead as the
## roll ran out).
static func roll_out(p: Player, w: World, goal: Vector2) -> bool:
	var dir := signf(p.velocity.x)
	var far := (goal.x - p.position.x) * dir
	if p.mode != Player.Mode.ROLL or not p.grounded or p.input.is_held(InputFrame.JUMP) or far < 260.0 or p.mode_t * 60.0 < _lag() + 1.0 \
			or p.carried != null or (w.tick_count + p.slot) % 2 != 0:
		return false
	var at := Vector2(p.position.x + p.velocity.x * _lag() / 60.0, p.position.y + Tuning.FEET_Y)
	var v := Vector2(dir * minf(maxf(absf(p.velocity.x), Tuning.ROLL_SPEED) * Tuning.ROLL_JUMP_BOOST, maxf(Tuning.ROLL_JUMP_MAX, absf(p.velocity.x))), Tuning.ROLL_JUMP_VELOCITY)
	var haz := _near_hazards(at, at + Vector2(dir * 500.0, 0.0))
	_keep = int(Tuning.ROLL_JUMP_TIME * 60.0)
	for second: int in [-1, 26, 36]:
		var r := fly(w.level, at, v, false, 99, second, at.x + dir * 1600.0, true, haz)
		if r.has("land") and ((r.land as Vector2).x - at.x) * dir < far + 40.0 and absf((r.land as Vector2).y - goal.y) < maxf(absf(at.y - goal.y), 140.0) + 10.0 \
				and not drops(w.level, r.land) and not _head_under(p, w, r.land, int(r.t)):
			_keep = 0
			mind(p).plan = {"t0": w.tick_count, "hold": 0, "second": second, "tx": at.x + dir * 1600.0, "y": r.land.y, "any": true, "goal": goal.x}
			return true
	_keep = 0
	return false


## A clear run ahead: nothing that hurts, no walls, and flat ground for a good way (a roll's for catching up on).
static func clear_run(p: Player, w: World, dir: float) -> bool:
	var at := feet(p)
	var lane := Rect2(at.x if dir > 0.0 else at.x - 420.0, at.y - 70.0, 420.0, 66.0)
	for h: Array in _hurts:
		if (h[0] as Rect2).intersects(lane):
			return false
	var y := floori((at.y + 6.0) / Level.TILE)
	for k in range(0, 7):
		var x := floori(at.x / Level.TILE) + int(dir) * k
		if drops(w.level, Vector2((x + 0.5) * Level.TILE, at.y)) or not Nav._solid(w.level, x, y) or Nav._solid(w.level, x, y - 1) or w.level.ch_str(x, y - 1) == "^" \
				or Nav._slope(w.level, x, y - 1):
			return false
	return true


## Down again from a jump: done with it.
static func settle(p: Player, w: World) -> void:
	if p.bot_mind != null and not (p.bot_mind as BotMind).plan.is_empty() and steady(p) \
			and w.tick_count - int((p.bot_mind as BotMind).plan.t0) > 6 + int(_lag()):
		(p.bot_mind as BotMind).plan = {}


## Something that hurts right in its way, that it'd run into in a moment (if it notices: a poor player often doesn't).
static func foe_ahead(p: Player, w: World, dir: float) -> bool:
	if BotMind.chance(p.slot, int(w.tick_count / 40), 5) < (9 - p.bot_skill) * 0.05 and p.bot_traits & BotBrain.CAUTIOUS == 0:
		return false
	var at := feet(p)
	for h: Array in _hurts:
		var r: Rect2 = h[0]
		var gap := (r.get_center().x - at.x) * dir
		if gap < 0.0 or gap > 330.0:
			continue
		var rise := gap if Nav._slope(w.level, floori(r.get_center().x / Level.TILE), floori((r.end.y + 2.0) / Level.TILE)) \
			or Nav._slope(w.level, floori(at.x / Level.TILE), floori((at.y - 2.0) / Level.TILE)) else 0.0  # (up or down a slope from it)
		if r.position.y > at.y - 2.0 + rise or r.end.y < at.y - 46.0 - rise:
			continue
		var closing := maxf(absf(p.velocity.x) - (h[1] as Vector2).x * dir, 60.0)
		if gap - r.size.x * 0.5 - HALF < maxf(closing * (0.2 + p.bot_skill * 0.018), 30.0):
			return true
	return false


## Up and over something in front (an enemy, a friend, a trap), or up out of its way: a jump that comes down clear of
## it, or false if it can't think of one.
static func hop_over(p: Player, w: World, dir: float) -> bool:
	if not p.grounded or p.input.is_held(InputFrame.JUMP):
		return false
	var m := mind(p)
	var at := feet(p)
	var haz := _near_hazards(at, at + Vector2(dir * 300.0, 0.0))
	var wide := w.level.width * float(Level.TILE) - 40.0
	for hold: int in HOLDS:
		for far: float in ([420.0, 260.0, 190.0, 120.0] if dir != 0.0 else [0.0]):
			var r := fly(w.level, at, p.velocity, true, hold, -1, at.x + dir * far, true, haz)
			if r.has("land") and (r.land as Vector2).y < at.y + 150.0 and at.x + dir * far > 40.0 and at.x + dir * far < wide and ((r.land as Vector2).x - at.x) * dir > (60.0 if dir != 0.0 else -1.0) \
					and not _head_under(p, w, r.land, int(r.t)):
				m.plan = {"t0": w.tick_count, "hold": hold, "second": -1, "tx": at.x + dir * far, "y": r.land.y, "any": true, "goal": at.x + dir * 400.0}
				return true
	return false


## Whether it knows a way to beat one: on its head, with a spin, or (if it's any good) a pound on its back.
static func beatable(p: Player, en: Enemy) -> bool:
	return en.stompable or en.spin_kills or (en.type == "shellback" and p.bot_skill >= 4)


## Up, and down on an enemy's head (or a pound on the back of one only that beats): the jump worked out, false if there's none
## from here. The better it is, the more it goes for that rather than a spin.
static func pounce(p: Player, w: World, en: Enemy) -> bool:
	if not p.grounded or p.input.is_held(InputFrame.JUMP) or p.mode == Player.Mode.ROLL or p.mode == Player.Mode.RECOVER or not (en.stompable or en.type == "shellback") \
			or not beatable(p, en) or BotMind.chance(p.slot, int(w.tick_count / 40), 9) > 0.35 + p.bot_skill * 0.08:
		return false
	var box := en.hit_rect().grow(4.0)
	var mid := box.get_center().x
	var at := Vector2(p.position.x + p.velocity.x * _lag() / 60.0, p.position.y + Tuning.FEET_Y)
	if absf(mid - at.x) > 330.0 or absf(mid - at.x) < 30.0 or box.position.y < at.y - 230.0 or box.position.y > at.y + 200.0:
		return false
	var go := en.velocity if absf(en.velocity.y) < 60.0 else Vector2(en.velocity.x, 0.0)
	var haz: Array = [[box, go, true]]
	for h: Array in _near_hazards(at, Vector2(mid, box.position.y)):
		if not (h[0] as Rect2).intersects(box):
			haz.append(h)
	for hold: int in ([9, 13, 18, 5] if en.stompable else [18, 13]):
		var tx := mid + go.x * 0.6
		for k in 2:
			var r := fly(w.level, at, p.velocity, true, hold, -1, tx, true, haz)
			if not r.has("t"):
				break
			var there := mid + go.x * float(r.t) / 60.0
			if r.has("stomp") and absf((r.land as Vector2).x - there) < box.size.x * 0.5 + HALF:
				var m := mind(p)
				m.prey = en
				m.plan = {"t0": w.tick_count, "hold": hold, "second": -1, "tx": there, "y": box.position.y, "any": true, "goal": there, "pound": not en.stompable}
				return true
			tx = there
	return false


## To the take-off point, and off: the jump picked on the spot, from how fast it's going.
static func _take_off(p: Player, w: World, m: BotMind, hop: Dictionary, at: Vector2, ahead: float, held: bool, goal: Vector2) -> Vector3:
	var going := drops(w.level, at)  # (this one's going to go: no hanging about)
	if not going and not _down.is_empty() and Nav.gone_ahead(p, w, hop, goal, _down):
		var way := signf(float(hop.land.x) - at.x)
		var lo := float(hop.x0) + 24.0
		var hi := maxf(float(hop.x1) - 24.0, lo)
		m.still = 0
		return _halt(p, clampf(clampf(float(hop.launch), lo, hi) - way * (8.0 + 32.0 * (p.slot % 4)), lo, hi), ahead)
	var up := int(hop.kind) == Nav.UP
	var launch := float(hop.launch)
	var dx := launch - ahead
	var dir := signf(float(hop.land.x) - at.x) if absf(float(hop.land.x) - at.x) > 20.0 else signf(dx)
	var want := 0.0 if absf(dx) < 10.0 else signf(dx)
	var edge := want != 0.0 and BotBrain._edge_ahead(p, w, want)
	if at.y < float(hop.y0) - 24.0:  # (still up on the ledge before it: off that first)
		return Vector3(dir, 0.0, InputFrame.RUN if absf(dx) > 90.0 else 0)
	var go := edge or absf(dx) < 22.0
	if int(hop.kind) == Nav.LEAP:  # (it wants a run at it: back from the edge a way first, if it hasn't got one)
		if w.tick_count < m.back_until and signf(at.x - float(hop.launch)) == -dir:
			var room := at.x - float(hop.x0) if dir > 0.0 else float(hop.x1) - at.x
			if room > 30.0 and not BotBrain._blocked(p, w, -dir):
				return Vector3(-dir, 0.0, InputFrame.RUN)
			m.back_until = 0
		go = edge
	if up and not go and not held and p.bot_skill >= 3 and absf(dx) < 260.0 and p.velocity.x * dx > 0.0 and absf(p.velocity.x) > 240.0 \
			and (w.tick_count + p.slot) % 3 == 0 and not p.mode == Player.Mode.ROLL:  # (on the run: up from here already?)
		var soon := pick_jump(p, w, hop, Vector2(ahead, at.y), p.velocity, goal, true)
		if soon.has("hold") and not soon.has("wait"):
			soon.merge({"t0": w.tick_count, "y": hop.land.y, "lo": hop.lo, "hi": hop.hi, "goal": goal.x})
			m.plan = soon
			m.still = 0
			return Vector3(signf(float(soon.tx) - at.x), 0.0, InputFrame.JUMP | InputFrame.RUN)
	if go and not held:
		var from := Vector2(ahead, at.y)
		var plan := pick_jump(p, w, hop, from, p.velocity, goal)
		if plan.has("hold") and (not plan.has("wait") or going or w.tick_count - m.wait_from > 40):
			plan.t0 = w.tick_count
			plan.y = hop.land.y
			plan.lo = hop.lo
			plan.hi = hop.hi
			plan.goal = goal.x
			# (how good it is shows: a clumsy one lets go early or late, or leaves it too long)
			var off := (9 - p.bot_skill) * 0.45
			if off > 0.5 and p.bot_skill < 7:
				plan.hold = maxi(int(plan.hold) + roundi((BotMind.chance(p.slot, w.tick_count, 3) - 0.35) * off * 2.0), 3)
			m.plan = plan
			m.still = 0
			return Vector3(signf(float(plan.tx) - at.x), 0.0, InputFrame.JUMP | InputFrame.RUN)
		if plan.has("wait") and w.tick_count - m.wait_from < 150:
			return _brake(p, want)
		if p.mount != "" and not p.input.is_held(InputFrame.GRAB):
			return Vector3(0.0, 0.0, InputFrame.GRAB)  # (not with this under it: off, and on by foot)
		if int(hop.kind) == Nav.LEAP and absf(p.velocity.x) < 330.0 and w.tick_count > m.back_until + 60:
			m.back_until = w.tick_count + 25
			return Vector3(-dir, 0.0, InputFrame.RUN)
		m.wait_from = w.tick_count if not plan.has("wait") else m.wait_from
		if up or absf(dx) < 22.0:
			# (nothing it can think of gets there from just here: the old way)
			return BotBrain._follow_hop(p, w, hop, true, 0, false)
		if edge and w.tick_count % 3 == 0:
			Nav.blame(w.level, hop, p.position)
		return BotBrain._follow_hop(p, w, hop, true, 0, false)
	if not go:
		m.wait_from = w.tick_count
	if want == 0.0:
		want = dir
	if not going and _wait_for(p, w, m, want):
		return _brake(p, want)
	if not up and absf(dx) < 190.0 and _queue(p, want):
		return _brake(p, want)  # (someone's in front, about to go: after them)
	var jump := not go and BotBrain._blocked(p, w, want, false)
	return Vector3(want, 0.0, (InputFrame.RUN if absf(dx) > 60.0 or not up else 0) | (InputFrame.JUMP if jump and not held else 0))


## Someone standing right in front.
static func _queue(p: Player, dir: float) -> bool:
	for q: Player in BotBrain._lv_standing:
		if q != p and q.velocity.x * dir < 120.0 and absf(q.position.y - p.position.y) < 30.0 and (q.position.x - p.position.x) * dir > 0.0 \
				and absf(q.position.x - p.position.x) < Tuning.BODY_W + 18.0 and BotBrain._lv_bots.has(q):
			return true
	return false


static func _brake(p: Player, want: float) -> Vector3:
	return Vector3(-want * 0.5 if p.velocity.x * want > 120.0 else 0.0, 0.0, 0)


## Something that hurts right in front that won't be there long (a trap that's up, a saw going by, a bar of fire coming
## round): it waits for it, if it's good enough to know to.
static func _wait_for(p: Player, w: World, m: BotMind, dir: float) -> bool:
	if dir == 0.0 or (p.bot_skill < 4 and p.bot_traits & BotBrain.CAUTIOUS == 0) or not p.grounded:
		return false
	var reach := 46.0 + absf(p.velocity.x) * 0.22
	var at := feet(p)
	var box := Rect2(at.x if dir > 0.0 else at.x - reach, at.y - 44.0, reach, 44.0)
	var me := Rect2(at.x - HALF - 6.0, at.y - 44.0, HALF * 2.0 + 12.0, 44.0)
	for r: Rect2 in BotBrain._lv_hazards:
		if r.intersects(box) and not r.intersects(me):
			if m.wait_since < w.tick_count - 200:
				m.wait_since = w.tick_count
			return w.tick_count - m.wait_since < 130
	return false


## On the ledge it's going to already: there, slowing down as it gets there, over anything on the floor in the way.
static func _along(p: Player, w: World, m: BotMind, goal: Vector2, stop: float, hurry: bool, ahead: float, on: bool, held: bool, lost: bool) -> Vector3:
	var at := feet(p)
	var dx := goal.x - ahead
	var dir := signf(dx)
	var far := absf(dx)
	if far < stop:
		m.running = false
		if on:
			m.still = 0
		return Vector3(0.0, 0.0, 0)
	if not on:
		var low := p.velocity.y > 60.0 and spare(p) and not BotBrain._floor_below(p, w) and not held
		return Vector3(dir if far > 12.0 else 0.0, 0.0, (InputFrame.RUN if far > 90.0 else 0) | (InputFrame.JUMP if low or (held and p.velocity.y < -100.0) else 0))
	if _wait_for(p, w, m, dir):
		if not held and p.bot_skill >= 5 and hop_over(p, w, dir):
			return Vector3(dir, 0.0, InputFrame.JUMP | InputFrame.RUN)
		return _brake(p, dir)
	if not _down.is_empty() and not drops(w.level, at):  # (ground ahead that's just going: not onto that)
		for k in range(1, 5):
			var c := Level.cell_of(Vector2(at.x + dir * k * 50.0, at.y + 6.0))
			if int(_down.get(c, 999)) < k * 8 + 20:
				return _brake(p, dir)
	var jump := BotBrain._blocked(p, w, dir)
	if lost and BotBrain._edge_ahead(p, w, dir):  # (no way known: not over the edge after them, unless it's just a step down)
		if not BotBrain._floor_below(p, w) or jump:
			return Vector3.ZERO
	if jump and not held and far > 90.0 and hop_over(p, w, dir):
		return Vector3(dir, 0.0, InputFrame.JUMP | InputFrame.RUN)
	m.running = hurry and far > 60.0 or far > (110.0 if m.running else 230.0)
	var push := 1.0 if m.running else clampf(0.4 + (far - stop) / 110.0, 0.4, 1.0)
	return Vector3(dir * push, 0.0, (InputFrame.RUN if m.running else 0) | (InputFrame.JUMP if jump and not held else 0))


static func _mover(w: World, key: int) -> Entity:
	for e: Entity in _movers:
		if roundi((e.get("origin") as Vector2).x / Level.TILE - int(e.get("w")) * 0.5) * 1000 + int((e.get("origin") as Vector2).y / Level.TILE) == key:
			return e
	return null


## The moving platform under someone's feet.
static func deck_under(at: Vector2) -> Entity:
	for e: Entity in _movers:
		var r := e.hit_rect()
		if absf(at.y - r.position.y) < 12.0 and absf(at.x - r.get_center().x) < r.size.x * 0.5 + 12.0:
			return e
	return null


## Aboard one, for `goal`: off as soon as there's a jump that gets it nearer, till then a place of its own on it.
static func _on_deck(p: Player, w: World, m: BotMind, deck: Entity, goal: Vector2, at: Vector2, held: bool) -> Vector3:
	m.still = 0
	var r := deck.hit_rect()
	var mid := r.get_center().x
	var half := r.size.x * 0.5
	var far := absf(goal.x - at.x)
	var dir := signf(goal.x - at.x)
	var over := far < half and absf(goal.y - at.y) < 20.0  # (it's going to somewhere on it)
	if not held and not over and (w.tick_count + p.slot) % 4 == 0:
		var haz := _near_hazards(at, at + Vector2(dir * 300.0, 0.0))
		for second: int in ([-1, 24] if _again != 0.0 or _hang > 0 else [-1]):
			for hold: int in (HOLDS if second < 0 else [9]):
				for off: float in [420.0, 290.0, 200.0, 120.0]:
					var tx := at.x + dir * minf(off, far)
					var f := fly(w.level, at, p.velocity, true, hold, second, tx, true, haz)
					if f.has("land") and absf(f.land.x - goal.x) < maxf(far - 50.0, 50.0) and f.land.y < maxf(at.y, goal.y) + 140.0 \
							and not _head_under(p, w, f.land, int(f.t)):
						m.plan = {"t0": w.tick_count, "hold": hold, "second": second, "tx": tx, "y": f.land.y, "any": true, "goal": goal.x}
						return Vector3(dir, 0.0, InputFrame.JUMP | InputFrame.RUN)
					if off > far:
						break
	# (a bit of room from whoever's next to it, and in from the edge)
	var push := 0.0
	for q: Player in BotBrain._lv_standing:
		var d := at.x - q.position.x
		if q != p and absf(d) < 31.0 and absf(feet(q).y - at.y) < 24.0:
			push += (signf(d) if absf(d) > 1.0 else (1.0 if p.slot > q.slot else -1.0)) * (31.0 - absf(d))
	var rel := at.x - mid
	if absf(rel + signf(push) * 8.0) > half - 4.0 and rel * push > 0.0:
		push = 0.0  # (nowhere to go that way)
	if absf(rel) > half - 8.0:
		push = -signf(rel) * 30.0
	return Vector3(clampf(push / 24.0, -0.7, 0.7), 0.0, 0) if absf(push) > 7.0 else Vector3.ZERO


## Onto one that's near enough to get to: up to the edge, and a jump across as soon as there's one that'd make it;
## Vector3.INF: it's too far off.
static func _board(p: Player, w: World, m: BotMind, deck: Entity, at: Vector2, held: bool) -> Vector3:
	var r := deck.hit_rect()
	var mid := r.get_center().x
	var off := maxf(absf(mid - at.x) - r.size.x * 0.5, 0.0)
	var up := at.y - r.position.y
	if off > 620.0 or up > 300.0 or up < -330.0:
		return Vector3.INF
	var dir := signf(mid - at.x)
	if off < 24.0 and absf(up) < 20.0:  # (right alongside: a step across)
		m.board = deck
		m.plan = {}
		return Vector3(dir, 0.0, InputFrame.RUN)
	if not held and off < 420.0 and (w.tick_count + p.slot) % 3 == 0:
		var ahead := Vector2(at.x + p.velocity.x * _lag() / 60.0, at.y)
		var pick := pick_deck(p, w, deck, ahead, p.velocity)
		if not pick.is_empty():
			m.board = deck
			m.plan = {}
			m.hop_at = w.tick_count
			m.hop_how = pick
			return Vector3(dir, 0.0, InputFrame.JUMP | InputFrame.RUN)
	if BotBrain._edge_ahead(p, w, dir):
		return _brake(p, dir) if absf(p.velocity.x) > 40.0 else Vector3(0.0, 0.0, 0)
	if BotBrain._blocked(p, w, dir):
		return Vector3.INF
	return Vector3(dir, 0.0, InputFrame.RUN)


## In the air for one: down where it said on it, with another jump when it said, or if it'd miss.
static func _to_deck(p: Player, w: World, m: BotMind, deck: Entity, at: Vector2, held: bool) -> Vector3:
	var r := deck.hit_rect()
	var half := r.size.x * 0.5
	var t := w.tick_count - m.hop_at
	var how := m.hop_how
	var d := deck_at(deck, int(_lag()))
	var dx := d.x + float(how.get("off", 0.0)) - at.x - p.velocity.x * _lag() / 60.0
	var second := int(how.get("second", -1))
	var jump := (t <= int(how.get("hold", 0)) and (held or t <= int(_lag()) + 1)) or (second >= 0 and t >= second - 1 and t < second + 18)
	if second >= 0 and t >= second - 3 and t < second - 1:
		jump = false
	if p.velocity.y > 0.0 and at.y > r.position.y - 40.0 and at.y < r.position.y + 90.0 and absf(d.x - at.x) > half and spare(p) and not held and t > second:
		jump = true
		m.hop_how = {"second": t + 1, "off": float(how.get("off", 0.0))}
	var line := deck_line(deck)
	var go := (line[1] as Vector2).x * 60.0 * (1.0 if _lag() <= float(line[2]) else -1.0)
	var s := clampf((dx - (p.velocity.x - go) * 0.13) / 45.0 + go / _run, -1.0, 1.0)  # (steer(), and along with it as it goes)
	return Vector3(s if absf(s) > 0.3 else 0.0, 0.0, InputFrame.RUN | (InputFrame.JUMP if jump else 0))


## Over on a moving platform: wait for it to come, and hop on (the rest: _on_deck).
static func _ride(p: Player, w: World, m: BotMind, hop: Dictionary, at: Vector2, on: bool, held: bool) -> Vector3:
	var e := _mover(w, int(float(hop.col) / Level.TILE))
	m.still = 0
	if e == null:
		m.still = 60  # (gone: some other way)
		return Vector3.ZERO
	if not on:
		return _to_deck(p, w, m, e, at, held)
	var go := _board(p, w, m, e, at, held)
	if go.is_finite():
		return go
	var back := float(hop.launch) - signf(float(hop.land.x) - float(hop.launch)) * float(p.slot % 4) * 34.0 - at.x
	return Vector3(clampf(back / 60.0, -1.0, 1.0) if absf(back) > 16.0 else 0.0, 0.0, InputFrame.RUN if absf(back) > 120.0 else 0)


# --- with someone ---------------------------------------------------------------------------------------------------

static var _movers: Array = []  # the moving platforms here
static var _down := {}         # the cells that are going, or gone (falling platforms, cracking blocks) -> in how many ticks
static var _hurts: Array = []  # what hurts this tick: [its box, how fast it's going]
static var _cracks: Array = []  # the blocks that crack and go, in this level as it is now (_cracks_of)
static var _cracks_of := Vector2i(0, -1)
static var _trod := {}   # a person's slot -> {at: where they last stood (feet), span, launch: where they left it, air}


## Where the people have been, a tick at a time: what they get up to, bots can (BotNav.learn).
static func watch(w: World) -> void:
	_hurts.clear()
	_down.clear()
	_movers = w.bot_list("mover")
	Nav.cells(w.level)
	Nav.work()
	for e: Entity in w.bot_list("falling"):
		if e.alive and int(e.get("state")) == 0:
			continue
		var o: Vector2 = e.get("origin")
		var left := maxi(int(float(e.get("timer")) * 60.0) - 2, 0) if e.alive and int(e.get("state")) == 1 else 0  # (it's shaking: there for a moment yet)
		for k in int(e.get("w")):
			_down[Vector2i(roundi(o.x / Level.TILE - int(e.get("w")) * 0.5) + k, int(o.y / Level.TILE))] = left
	if _cracks_of != Vector2i(w.level.get_instance_id() & 0x7fffffff, w.level.rev):
		_cracks_of = Vector2i(w.level.get_instance_id() & 0x7fffffff, w.level.rev)
		_cracks.clear()
		for c: Vector2i in w.level.blocks:
			var blk := w.level.blocks[c] as Level.Block
			if blk != null and blk.kind == "X":
				_cracks.append(blk)
	for blk: Variant in _cracks:
		if is_instance_valid(blk) and (blk as Level.Block).crack_t >= 0.0:
			_down[(blk as Level.Block).cell] = int((Level.CRUMBLE_TIME - (blk as Level.Block).crack_t) * 60.0)
	_hurts.append_array(BotBrain._lv_hurts)
	for e: Entity in w.bot_list("enemy"):
		var en := e as Enemy
		if en != null and en.alive and not en.dying and en.active and en.harmful and en.stun_t <= 0.0:
			_hurts.append([en.hit_rect().grow(4.0), en.velocity if absf(en.velocity.y) < 60.0 else Vector2(en.velocity.x, 0.0), en.stompable or en.type == "shellback"])
	for q: Player in BotBrain._lv_people:
		var was: Dictionary = _trod.get(q.slot, {})
		if was.get("w") != w.get_instance_id() or q.dead or q.bubble or q.carrier != null or q.mount != "" or q.is_warping():
			var solid: Variant = was.get("solid") if was.get("w") == w.get_instance_id() and not q.dead else null
			was = {"w": w.get_instance_id(), "at": feet(q), "span": Vector2i(-1, 0), "air": 0, "launch": q.position.x}
			if solid is Vector2:
				was.solid = solid
			_trod[q.slot] = was
			if q.dead or q.bubble:
				continue
		if steady(q):
			var air := int(was.air)
			was.air = 0
			if air > 0 or absf(float((was.at as Vector2).x) - q.position.x) > 30.0:
				var s := Nav.span_at(w.level, feet(q))
				var top := Nav.span_box(w.level, s, feet(q))
				if top.is_empty() or absf(float(top[2]) - feet(q).y) > 40.0:
					was.span = Vector2i(-1, 0)  # (on a moving platform, or the like)
				else:
					was.solid = feet(q)
					if air > 3 and was.span.x >= 0 and was.span != s and absf(q.position.x - float(was.launch)) < 900.0:
						Nav.learn(w.level, was.span, s, float(was.launch), q.position.x, q.position)
					was.span = s
				was.at = feet(q)
			was.land = null
		else:
			if (w.tick_count + q.slot) % 6 == 0:  # (up in the air: where they'll come down)
				body(q)
				var r := fly(w.level, feet(q), q.velocity, false, 0, -1, q.position.x + (signf(q.velocity.x) * 700.0 if absf(q.velocity.x) > 60.0 else 0.0), true, [])
				if not r.has("land") and q.jumps_used < q.max_jumps():  # (over a pit: with their other jump, then)
					r = fly(w.level, feet(q), q.velocity, false, 0, 10, q.position.x + signf(q.velocity.x) * 700.0, true, [])
				was.land = r.land if r.has("land") else null
			if int(was.air) == 0:
				was.launch = q.position.x
			was.air = int(was.air) + 1


## Stay with them: a spot of its own to one side while they're about there, after them when they go.
static func follow(p: Player, w: World, lead: Player) -> Vector3:
	var m := mind(p)
	var tick := w.tick_count
	var at := feet(p)
	var was: Dictionary = _trod.get(lead.slot, {})
	var la: Vector2 = feet(lead) if steady(lead) or was.is_empty() else was.at
	if lead.bubble:
		la = feet(lead)
	elif was.get("land") is Vector2 and not steady(lead):
		la = was.land
	if was.get("solid") is Vector2 and Nav.span_at(w.level, la).x < 0 and deck_under(la) == null:
		la = was.solid  # (nowhere it knows how to stand)
	if m.lead != lead.slot:
		m.lead = lead.slot
		m.spot = null
		m.anchor = null
	var pace := absf(lead.velocity.x)
	var deck := deck_under(feet(lead)) if steady(lead) else null
	if deck != null:  # (they're on a moving platform: on it too while there's room)
		var held := p.input.is_held(InputFrame.JUMP)
		m.spot = null
		m.anchor = null
		if steady(p):
			m.board = null
			var mine := deck_under(at)
			if mine == deck:
				return _on_deck(p, w, m, deck, at, at, held)
			var aboard := 0
			for q: Player in w.players:
				if q != p and deck_under(feet(q)) == deck:
					aboard += 1
			if mine == null and aboard <= int(deck.hit_rect().size.x / 44.0):
				var hop := _board(p, w, m, deck, at, held)
				if hop.is_finite():
					return hop
		elif m.board == deck or (absf(deck.position.x - at.x) < deck.size.x * 0.5 + 230.0 and at.y < deck.hit_rect().position.y + 130.0 \
				and absf(deck.position.x - at.x) < absf((was.get("solid", at) as Vector2).x - at.x)):
			if m.board != deck:  # (knocked off it, or up off it in a hop: back onto it)
				m.board = deck
				m.plan = {}
				m.hop_at = w.tick_count - 40
				m.hop_how = {"off": clampf(at.x - deck.position.x, -deck.size.x * 0.35, deck.size.x * 0.35)}
			return _to_deck(p, w, m, deck, at, held)
		if was.get("solid") is Vector2:  # (else by where they got on)
			return go(p, w, was.solid, 24.0 + 34.0 * (p.slot % 5), true)
		return _stand(p, m, lead, tick) if steady(p) else go(p, w, at, 20.0, false)
	var apart := _apart(p)
	var gone: bool = m.anchor == null or absf(la.x - float(m.anchor.x)) > (LEASH + apart if pace < 260.0 and absf(la.x - at.x) < 330.0 + apart else LEASH_RUN + apart) or absf(la.y - float(m.anchor.y)) > 90.0
	if gone and m.anchor != null and m.start_at == 0:
		m.start_at = tick + int(BotMind.reaction(p.slot, p.bot_skill, tick) * (1.0 if pace < 260.0 else 0.6))
	if gone and tick >= m.start_at:
		m.anchor = null
		m.spot = null
	if m.spot == null and pace < 60.0 and steady(lead):
		m.spot = _pick_spot(p, w, lead, la)
		m.anchor = la
		m.start_at = 0
	if m.spot != null:
		var s: Vector2 = m.spot
		if absf(s.x - at.x) < (30.0 if not m.moving else 12.0) and absf(s.y - at.y) < 40.0 and steady(p):
			if m.moving:
				m.look_at = tick + 30 + BotMind.pick(p.slot, tick, 150)
			m.moving = false
			m.still = 0
			m.shuts = 0
			if (tick + p.slot * 7) % 45 == 0:
				for q in w.players:
					if q != p and not q.dead and absf(q.position.x - at.x) < 44.0 and absf(q.position.y - p.position.y) < 30.0 \
							and (not BotBrain._lv_bots.has(q) or q.slot < p.slot):
						m.spot = null  # (someone's standing in it)
						break
			return _stand(p, m, lead, tick)
		m.moving = true
		if (tick + p.slot * 7) % 30 == 0:
			for q in w.players:
				if q != p and not q.dead and steady(q) and absf(q.velocity.x) < 40.0 and absf(q.position.x - s.x) < 44.0 and absf(feet(q).y - s.y) < 40.0:
					m.spot = null  # (someone's got there first)
					break
		return go(p, w, s, 11.0, false)
	m.moving = true
	var rank := 0
	for b in BotBrain._lv_bots:
		if b.bot_mind != null and (b.bot_mind as BotMind).lead == lead.slot and b.slot < p.slot:
			rank += 1
	return go(p, w, la, 70.0 + 40.0 * (rank % 6) + (apart if apart > 0.0 else -22.0 if p.bot_traits & BotBrain.CLOSE != 0 else 0.0), absf(la.x - at.x) > 320.0 + apart)


## How much further off than most it keeps (the Gives you room toggle).
static func _apart(p: Player) -> float:
	return 150.0 if p.bot_traits & BotBrain.ROOMY != 0 else 110.0 if p.bot_traits & BotBrain.TIMID != 0 and not mind(p).safe else 0.0


static var _goal := Vector2.INF   # the level's goal...
static var _goal_of := [0, 0.0]   # ...of this one


## The ground at the level's goal - a green flag's post, or a red one to grab (INF: it hasn't one, or everyone's off in a side room).
static func goal_at(w: World) -> Vector2:
	if w.room.size.x != 0.0:
		return Vector2.INF
	var gx := w.goal_x if is_finite(w.goal_x) and w.goal_x > 0.0 else 0.0
	var red: Entity = BotBrain._red_flag(w) if gx == 0.0 else null
	if red != null:
		gx = red.position.x
	if gx == 0.0:
		return Vector2.INF
	if int(_goal_of[0]) != w.level.get_instance_id() or float(_goal_of[1]) != gx:
		_goal_of = [w.level.get_instance_id(), gx]
		_goal = Vector2.INF
		for e in w.entities:
			if (e.type != "goal" and e.type != "goal_interact") or absf(e.position.x - gx) > 1.0:
				continue
			for dx: float in ([0.0, -24.0, 24.0] if red != null else [-24.0, -56.0, 8.0]):
				var y := w.level.surface_y(gx + dx, e.position.y)
				if is_finite(y) and Nav.span_at(w.level, Vector2(gx + dx, y)).x >= 0:
					_goal = Vector2(gx + dx, y)
					break
	return _goal


## On ahead of them towards the goal, and wait there where they can see it, with a hop now and then: "this way!" However far
## they get, it's that far in front; they turn back, and it comes back too. (No goal, or no way there: just along with them.)
static func lead_on(p: Player, w: World, lead: Player) -> Vector3:
	var m := mind(p)
	var tick := w.tick_count
	var at := feet(p)
	var was: Dictionary = _trod.get(lead.slot, {})
	var la: Vector2 = feet(lead) if steady(lead) and deck_under(feet(lead)) == null or not was.get("solid") is Vector2 else was.solid
	if tick >= m.ahead_at:
		m.ahead_at = tick + 8 + p.slot % 4
		var goal := goal_at(w)
		var rank := 0  # (two of them showing the way: one a bit further on)
		for b in BotBrain._lv_bots:
			rank += int(b.slot < p.slot and b.bot_traits & BotBrain.GUIDE != 0)
		var far := minf(AHEAD + 76.0 * (rank % 5), p.bot_warp * Level.TILE * 0.7)
		m.ahead = null
		if goal.is_finite() and absf(goal.x - la.x) > 420.0:  # (by the finish, just along with them: it's theirs)
			for k: float in [1.0, 0.6, 0.2]:  # (nowhere good to wait till a long way on: nearer, then, where they can see it)
				var spot: Variant = _waits_at(w, Nav.on_the_way(w.level, la, goal, far * k), la)
				if spot is Vector2 and (spot as Vector2).distance_to(la) < maxf(far + 120.0, 640.0):
					m.ahead = spot
					break
	if m.ahead == null:
		return follow(p, w, lead)
	var to: Vector2 = m.ahead
	m.spot = null
	m.anchor = null
	if steady(p) and absf(to.x - at.x) < (20.0 if m.moving else 64.0) and absf(to.y - at.y) < 50.0:
		m.moving = false
		m.still = 0
		m.shuts = 0
		var back := signf(la.x - at.x)
		if back != 0.0 and int(back) != p.facing:
			return Vector3(back * 0.35, 0.0, 0)
		if (tick + p.slot * 37) % BECKON < 4 and absf(la.x - at.x) > 200.0 and p.grounded:
			return Vector3(0.0, 0.0, InputFrame.JUMP)
		return Vector3.ZERO
	m.moving = true
	return go(p, w, to, 14.0, true)


## Where to wait for them near `at`, on the way ahead of `la`: a bit back (or on) from anything that wouldn't let it stand there.
static func _waits_at(w: World, at: Vector2, la: Vector2) -> Variant:
	if not at.is_finite():
		return null
	var back := signf(la.x - at.x)
	for k: int in [0, 1, 2, -1, 3, -2, 4, -3, 5]:
		var x := at.x + back * k * 34.0
		var y := w.level.surface_y(x, at.y)
		if is_finite(y) and absf(y - at.y) < 44.0 and w.level.can_stand_at(Vector2(x, y + 4.0)) and stays(w, Vector2(x, y)):
			return Vector2(x, y)
	return null


## Standing here (`at`: feet), does it stay put? Not on a bounce block, a belt or a mushroom, over a geyser or a fan, on ground
## that drops away, or by something that hurts.
static func stays(w: World, at: Vector2) -> bool:
	var lv := w.level
	for dx: float in [-HALF, HALF]:
		var c := Level.cell_of(at + Vector2(dx, 8.0))
		if "NX<>".contains(lv.ch_str(c.x, c.y)) or Nav._falls.has(c) or "^~".contains(lv.ch_str(c.x, c.y - 1)):
			return false
	for e: Entity in w.bot_list("jet"):
		if not e.alive or absf(e.position.x - at.x) > 800.0:
			continue
		var r := Rect2(e.position + Vector2(-34.0, -70.0), Vector2(68.0, 76.0))
		if e.type == "geyser" or e.type == "fan":
			r = e.call(&"column" if e.type == "geyser" else &"zone")
		if r.grow(HALF + 4.0).has_point(at + Vector2(0.0, -8.0)):
			return false
	for r: Rect2 in BotBrain._lv_hazards:
		if r.grow(20.0).has_point(at + Vector2(0.0, -20.0)):
			return false
	return true


static func _stand(p: Player, m: BotMind, lead: Player, tick: int) -> Vector3:
	if tick >= m.look_at:  # (a look round: mostly at who it's with)
		m.look_at = tick + 100 + BotMind.pick(p.slot, tick, 260)
		var toward := signf(lead.position.x - p.position.x) if BotMind.pick(p.slot, tick, 4, 1) > 0 else -float(p.facing)
		if toward != 0.0 and int(toward) != p.facing:
			return Vector3(toward * 0.35, 0.0, 0)
	return Vector3.ZERO


## Somewhere to stand by someone at `la`: to one side of them on the same ground (the side it's on already, for choice),
## clear of everyone else; on a thin ledge, close; and if there's no room at all, on the next ledge over.
static func _pick_spot(p: Player, w: World, lead: Player, la: Vector2) -> Vector2:
	var lv := w.level
	var at := feet(p)
	var close := p.bot_traits & BotBrain.CLOSE != 0
	var least := 42.0 if close else 58.0 + _apart(p)
	var taken: Array[Vector2] = []
	for q in w.players:
		if q == p or q.dead:
			continue
		var theirs: Variant = (q.bot_mind as BotMind).spot if q.bot_mind != null else null
		if theirs is Vector2:
			taken.append(theirs)
		if not theirs is Vector2 or (steady(q) and absf(q.velocity.x) < 40.0):
			taken.append(feet(q))
	var best := Vector2.INF
	var best_d := INF
	for side in [-1.0, 1.0]:
		var y := la.y
		for k in range(1, 27):  # (out from them a step at a time, as far as it's just walked)
			var out := k * 16.0 + float(p.slot * 7 % 11)  # (not in a neat row)
			var x: float = la.x + side * out
			if x < 44.0 or x > lv.width * Level.TILE - 44.0:
				break
			var s := lv.surface_y(x, y)
			if not is_finite(s) or absf(s - y) > 44.0 or not lv.can_stand_at(Vector2(x, s + 4.0)):
				break
			var cell := Level.cell_of(Vector2(x, s - 8.0))
			if Nav._falls.has(cell + Vector2i(0, 1)) or lv.ch_str(cell.x, cell.y + 1) == "X":
				continue  # (not one that drops away)
			if Nav._solid(lv, cell.x, cell.y) or "^~".contains(lv.ch_str(cell.x, cell.y)):
				break
			y = s
			if out < least or (w.goal_x > 0.0 and is_finite(w.goal_x) and x > w.goal_x - 110.0 and not lead.finished):
				continue
			var d := absf(x - at.x) * 0.4 + out
			if d >= best_d:
				continue
			var ok := true
			for t in taken:
				if absf(t.x - x) < (40.0 if close else ROOM) and absf(t.y - s) < 50.0:
					ok = false
					break
			if ok and stays(w, Vector2(x, s)):
				best_d = d
				best = Vector2(x, s)
	if best.is_finite():
		return best
	if at.distance_to(la) < 400.0 and steady(p) and deck_under(at) == null and not drops(lv, at):
		return at  # (no room over there: near enough here)
	return la + Vector2((34.0 if at.x > la.x else -34.0), 0.0) if is_finite(lv.surface_y(la.x + (34.0 if at.x > la.x else -34.0), la.y)) else la


## Off on its own about `home`: somewhere near, a look about, and somewhere else.
static func roam(p: Player, w: World, home: Vector2, reach: float) -> Vector3:
	var m := mind(p)
	var tick := w.tick_count
	var at := feet(p)
	if m.roam is Vector2:
		var r: Vector2 = m.roam
		if absf(r.x - at.x) < 24.0 and absf(r.y - at.y) < 50.0:
			m.roam = null
			m.roam_until = tick + 50 + BotMind.pick(p.slot, tick, 200)
		elif m.shuts > 1 or absf(r.x - home.x) > reach + 250.0:
			m.roam = null
			m.roam_until = tick
			m.shuts = 0
		else:
			return go(p, w, r, 20.0, false)
	if tick < m.roam_until:
		return Vector3(-p.facing * 0.35, 0.0, 0) if tick % 70 == p.slot * 9 % 70 else Vector3.ZERO
	if not steady(p):
		return Vector3.ZERO
	for k in 6:
		var x := home.x + (BotMind.chance(p.slot, tick, k) * 2.0 - 1.0) * reach
		var y := w.level.surface_y(x, home.y + (BotMind.chance(p.slot, tick, k + 9) * 2.0 - 1.0) * 260.0)
		if is_finite(y) and Nav.span_at(w.level, Vector2(x, y)).x >= 0 and Nav.reachable(p, w, Vector2(x, y)):
			m.roam = Vector2(x, y)
			m.shuts = 0
			break
	return Vector3.ZERO
