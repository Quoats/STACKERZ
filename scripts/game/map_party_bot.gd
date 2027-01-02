class_name MapPartyBot

## How a bot plays the party games in 3D (MapGame): in each what a good player would do, as well as its skill lets it. A
## clumsy one sees things late or not at all, aims wide and dawdles; a pro misses little. Nobody's ganged up on: whoever's
## after someone has them to itself as far as it can (_rival). Only the machine that thinks for the bots runs this, and it
## changes nothing in the game and draws on none of its random numbers: what they press is all there is to it.

const FEET := MapPlayer.FEET
const RUN := MapPlayer.RUN * MapPlayer.SPRINT_3D
const CELL := MapData.CELL
const HIGH := 3.2            # a jump gets you up onto something this high...
const HIGHER := 5.3          # ...and a double jump this
const HEAD := FEET + 0.75    # from someone's feet up to the top of their head (WorldMap.HEAD_TOP)
const NOTHING := Vector3.INF
const SWING: Array[float] = [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]


## What one bot has in mind in this game.
class Plan:
	var game: MapGame
	var to: Variant = null       # where it's off to...
	var to_until := 0            # ...till this tick
	var foe: MapPlayer = null    # who it's after...
	var foe_until := 0
	var how := ""                # ...and how: run, jump, pound...
	var leap: Variant = null     # in the air for here (feet)
	var leap_at: MapPlayer = null  # ...or for someone's head
	var deck := {}               # ...on this moving platform
	var spring := false          # off that pound's landing: a jump
	var edge := Vector2.ZERO     # the way in from the edges near it...
	var edge_at := 0             # ...as of this tick
	var hold := 0                # Jump's held till this tick...
	var least := 0               # ...and no less than till this one (a shorter press than that is a full jump)
	var landed := false          # has stood on the ground yet
	var wait := 0                # nothing new pressed before this one
	var saw := {}                # what it has seen coming: key -> [since, last, the tick it takes it in (INF: it never does)]
	var off := Vector2.ZERO      # how far out its aim is just now...
	var off_at := 0
	var side := 1.0              # which way round it goes...
	var side_at := 0
	var spins := false           # gliding back to land on a held spin
	var role := ""               # rugby: runner, chaser, mate, back...
	var ball := -1               # dodgeball: the ball it's after
	var level := -1              # crumble: the floor it's on
	var box: Variant = null      # battle: the power-up it's after...
	var box_until := 0
	var given_up := {}           # ...and places it couldn't get to -> the tick it may try again
	var look_at := 0
	var still_at := Vector3.INF  # where it has been getting nowhere...
	var still_since := 0         # ...since this tick
	var loose_until := 0         # ...and how long it's working itself loose for
	var push := 0.0              # how hard it's been pushing the stick lately


static var _game: WeakRef = null
static var _grid := {}           # a cell -> the blocks over it (MapBlocks.rects' indices)...
static var _grid_n := 0          # ...as many of them as have been looked at
static var _peaks := {}          # king: a hill -> the highest place in its ring
static var _floors: Array = []   # crumble: [how high, {cell: its block's record}], the highest first
static var _own := PackedInt32Array()  # paint: whose each cell is (-1: nobody's)...
static var _own_at := -1000            # ...as of this tick
static var _foot: Array = []     # lava: the ground to start up the rock from: [there, how high it gets you]...
static var _foot_n := -1
static var _worked := -1


## What it presses this tick: (stick x, stick z, buttons), in the world's own directions.
static func think(g: MapGame, p: MapPlayer) -> Vector3:
	var skill := p.bot_skill
	p.bot_skill = BotBrain.game_skill(p.bot_traits, skill)  # (a Competitive one tries harder)
	var out := _think(g, p)
	p.bot_skill = skill
	return out


static func _think(g: MapGame, p: MapPlayer) -> Vector3:
	if p.out or p.bubble or g.over:
		return Vector3.ZERO
	var map: Node = g.map
	var tick := int(map.tick)
	BotBrain._map_cache(map)
	var nav := MapNav.of(map)
	_start(g)
	if tick != _worked:
		_worked = tick
		for k in (1 if nav.ready else 4):  # (a small place, and it's wanted at once)
			nav.work(tick)
	var m := BotWalk.mind(p)
	var pl := _plan(m, g)
	if p.bonk_t > 0.0:
		pl.leap = null
		pl.leap_at = null
		pl.still_since = tick
		m.stick = Vector2.ZERO
		return Vector3.ZERO
	if p.carrier != null:  # (picked up: wriggle off again)
		return Vector3(0.0, 0.0, InputFrame.JUMP) if _sees(pl, p, "held", tick) and not p.input.is_held(InputFrame.JUMP) else Vector3.ZERO
	if p.carried != null and g._held_by(p.slot).is_empty() and p.grab_cd <= 0.0 and not p.input.is_held(InputFrame.GRAB) and _sees(pl, p, "rider", tick, 0.7):
		return _heave(g, p, m, pl)
	if p.grounded():
		pl.leap = null if tick >= pl.hold else pl.leap
		pl.leap_at = null if tick >= pl.hold else pl.leap_at
		pl.spins = false
		pl.landed = true
	elif not pl.landed and p.velocity.y <= 0.0 and _comes_down(g, BotWalk.feet(p), p.velocity) > -INF:
		return Vector3.ZERO  # (set down at the start: no hop in the air before its feet are on the ground)
	elif p.pound == MapPlayer.Pound.NONE and not p.in_water:
		var safe := _save(g, p, m, pl, nav, tick)
		if safe != NOTHING:
			return _loose(p, m, pl, tick, safe)
	if tick >= pl.side_at:
		pl.side_at = tick + 50 + BotMind.pick(p.slot, tick, 90, 3)
		pl.side = 1.0 if BotMind.pick(p.slot, tick, 2, 4) == 0 else -1.0
	var out := Vector3.ZERO
	match g.mode:
		"battle":
			out = _battle(g, p, m, pl, nav, tick)
		"coin_rush":
			out = _coins(g, p, m, pl, nav, tick)
		"king":
			out = _king(g, p, m, pl, nav, tick)
		"paint":
			out = _paint(g, p, m, pl, nav, tick)
		"crumble":
			out = _crumble(g, p, m, pl, nav, tick)
		"potato":
			out = _potato(g, p, m, pl, nav, tick)
		"lava":
			out = _climb(g, p, m, pl, nav, tick)
		"survival":
			out = _survive(g, p, m, pl, nav, tick)
		"dodgeball":
			out = _dodgeball(g, p, m, pl, nav, tick)
		"rugby":
			out = _rugby(g, p, m, pl, nav, tick)
		"waves":
			out = _waves(g, p, m, pl, nav, tick)
		"laser_tag":
			out = _laser(g, p, m, pl, nav, tick)
		"race":
			out = _race(g, p, m, pl, nav, tick)
	if p.grounded() and int(out.z) & InputFrame.RUN != 0 and _dawdles(p, tick):
		out.z = int(out.z) & ~InputFrame.RUN
	return _loose(p, m, pl, tick, out)


## Wedged somewhere, or hanging on a wall with no way on: another way for a bit, hopping, and think again.
static func _loose(p: MapPlayer, m: BotMind, pl: Plan, tick: int, out: Vector3) -> Vector3:
	pl.push = lerpf(pl.push, Vector2(out.x, out.y).length(), 0.05)
	if pl.still_at.distance_to(p.global_position) > 1.3 or (p.grounded() and pl.push < 0.3 and tick >= pl.loose_until):
		pl.still_at = p.global_position
		pl.still_since = tick
	elif tick - pl.still_since > 75:
		pl.still_since = tick
		pl.loose_until = tick + 40
		pl.leap = null
		pl.leap_at = null
		pl.deck = {}
		pl.to = null
		BotWalk.forget(m)
	if tick >= pl.loose_until:
		return out
	m.doing = "work loose"
	var way := Vector2(1.0, 0.0).rotated(TAU * BotMind.chance(p.slot, pl.loose_until, 61))
	return Vector3(way.x, way.y, InputFrame.RUN | (InputFrame.JUMP if tick % 14 < 8 else 0))


## Somebody's up on its head: off with them, at the nearest edge if there's one (in a fight), else out of its way.
static func _heave(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan) -> Vector3:
	m.doing = "heave"
	var at := BotWalk.feet(p)
	var way := Vector2(p.face_dir.x, p.face_dir.z).normalized()
	if g.mode == "battle" and _fair(g, p, p.carried) and _k(p) > 0.35:
		for k in 8:
			var w := Vector2(1.0, 0.0).rotated(k * TAU / 8.0)
			if _floor(g, at + Vector3(w.x, 1.0, w.y) * 5.0) == -INF and _floor(g, at + Vector3(w.x, 1.0, w.y) * 7.0) == -INF:
				way = w
				break
	if way.dot(Vector2(p.face_dir.x, p.face_dir.z).normalized()) < 0.9:
		return BotWalk._out(m, way * 0.5, 0, 0.9)
	return BotWalk._out(m, way * 0.5, InputFrame.GRAB, 0.9)


static func _plan(m: BotMind, g: MapGame) -> Plan:
	var pl: Plan = m.party
	if pl == null or pl.game != g:
		pl = Plan.new()
		pl.game = g
		m.party = pl
	return pl


## A new game: what's known of the last one is gone. And the blocks by the cell they're over (the endless tower makes more).
static func _start(g: MapGame) -> void:
	if _game == null or _game.get_ref() != g:
		_game = weakref(g)
		_grid.clear()
		_grid_n = 0
		_peaks.clear()
		_floors.clear()
		_foot.clear()
		_foot_n = -1
		_own_at = -1000
	var rects := g.blocks.rects
	while _grid_n < rects.size():
		var r: Dictionary = rects[_grid_n]
		for z in range(int(r.z), int(r.z) + int(r.d)):
			for x in range(int(r.x), int(r.x) + int(r.w)):
				var c := Vector2i(x, z)
				if not _grid.has(c):
					_grid[c] = PackedInt32Array()
				_grid[c].append(_grid_n)
		_grid_n += 1


# ============================================================================
# How good it is
# ============================================================================

## 0 (a beginner) to 1 (a pro).
static func _k(p: MapPlayer) -> float:
	return clampf((p.bot_skill - 1) / 8.0, 0.0, 1.0)


## Has it taken this in yet? Ask every tick it's so. It takes a moment, a clumsy one most of a second; and now and then it
## just doesn't see it.
static func _sees(pl: Plan, p: MapPlayer, what: Variant, tick: int, quick := 1.0) -> bool:
	var s: Array = pl.saw.get(what, [])
	if s.is_empty() or tick - int(s[1]) > 12:
		if pl.saw.size() > 40:
			pl.saw.clear()
		var late := int((6.0 + (9 - p.bot_skill) * 4.0) * quick) + BotMind.pick(p.slot, tick, 4 + (9 - p.bot_skill) * 2, hash(what))
		if BotMind.chance(p.slot, tick, hash(what) + 1) < 0.02 + (9 - p.bot_skill) * 0.045:
			late += 60
		s = [tick, tick, tick + late]
		pl.saw[what] = s
	s[1] = tick
	return tick >= int(s[2])


## Its aim's this far out, at something `far` away: another way every half a second.
static func _aim_off(p: MapPlayer, pl: Plan, far: float, tick: int) -> Vector2:
	if tick >= pl.off_at:
		pl.off_at = tick + 30
		var r := 0.03 + 0.17 * (1.0 - _k(p))
		pl.off = Vector2(r * sqrt(BotMind.chance(p.slot, tick, 51)), 0.0).rotated(TAU * BotMind.chance(p.slot, tick, 52))
	return pl.off * far


## Just walking for a bit, where a good player would be running.
static func _dawdles(p: MapPlayer, tick: int) -> bool:
	return BotMind.chance(p.slot, tick / 50, 77) < [0.5, 0.5, 0.42, 0.32, 0.22, 0.14, 0.08, 0.03, 0.0, 0.0][clampi(p.bot_skill, 0, 9)]


# ============================================================================
# The ground
# ============================================================================

## The highest there is to stand on at `at`, no more than `over` above it: the ground or a block's top (-INF: nothing).
static func _floor(g: MapGame, at: Vector3, over := 0.35) -> float:
	var md: MapData = g.map.map
	var c := md.cell_of(at)
	var best := -INF
	if md.has_land(c.x, c.y):
		best = md.surface_y(at) if g.open else md.cell_top(c).y
	if _grid.has(c):
		for i: int in _grid[c]:
			var r: Dictionary = g.blocks.rects[i]
			var top := float(r.y1)
			if top > best and top <= at.y + over and str(r.kind) != "removed" and str(r.kind) != "glass" and g.blocks.solid_at(i, at):
				best = top
	if g.map.things != null:
		for th: Dictionary in g.map.things.movers:
			best = _deck_top(th, at, over, best)
		for th: Dictionary in g.map.things.falls:
			if float(th.hold) < 0.4:
				best = _deck_top(th, at, over, best)
	return best


## The same, and a moving (or falling) platform: its top, if that's higher and it's under `at`.
static func _deck_top(th: Dictionary, at: Vector3, over: float, best: float) -> float:
	var d: Vector3 = at - (th.at as Vector3)
	var top := (th.at as Vector3).y + 0.4
	if top > best and top <= at.y + over and absf(d.x) < maxf(float(th.entity.get("w", 3)), 0.5) * CELL * 0.5 + 0.2 \
			and absf(d.z) < maxf(float(th.entity.get("d", 1)), 0.5) * CELL * 0.5 + 0.2:
		return top
	return best


## Going that way for a bit is fine: there's ground, and no great drop.
static func _ok(g: MapGame, at: Vector3, way: Vector2, reach: float, drop := 2.8) -> bool:
	for d: float in [reach * 0.5, reach]:
		var y := _floor(g, at + Vector3(way.x * d, 0.6, way.y * d))
		if y < at.y - drop or y > at.y + 1.3 + d * 0.8:
			return false
	return true


## Straight off that way, for a dodge or a lunge; but round an edge, never off it.
static func _steer(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, way: Vector2, buttons: int, quick := 0.55) -> Vector3:
	if way.length() < 0.05:
		return BotWalk._out(m, Vector2.ZERO, buttons, quick)
	if p.grounded():
		var at := BotWalk.feet(p)
		var reach := 0.9 + Vector2(p.velocity.x, p.velocity.z).length() * 0.13
		for a in SWING:
			var turned := way.rotated(a * pl.side)
			if _ok(g, at, turned.normalized(), reach):
				return BotWalk._out(m, turned, buttons, quick)
		return BotWalk._out(m, Vector2.ZERO, buttons & ~InputFrame.RUN, 0.8)
	return BotWalk._out(m, way, buttons, quick)


static func _go(g: MapGame, p: MapPlayer, to: Vector3, stop := 0.5, hurry := true) -> Vector3:
	return BotWalk.go(p, g.map, to, stop, hurry, g.map.players)


static func _flat(a: Vector3, b: Vector3) -> Vector2:
	return Vector2(b.x - a.x, b.z - a.z)


static func _speed(p: MapPlayer) -> Vector2:
	return Vector2(p.velocity.x, p.velocity.z)


## Jump, held for `held` ticks (0: a new press isn't possible this tick, it has to let go first).
static func _jump(p: MapPlayer, pl: Plan, tick: int, held: int) -> int:
	if p.input.is_held(InputFrame.JUMP):
		return 0
	pl.hold = tick + held
	pl.least = tick + 6
	pl.deck = {}
	return InputFrame.JUMP


static func _holding(p: MapPlayer, pl: Plan, tick: int) -> int:
	return InputFrame.JUMP if tick < maxi(pl.hold, pl.least) and p.velocity.y > 0.5 and p.input.is_held(InputFrame.JUMP) else 0


## Where it'd come down, going as it is: how high the ground is there (-INF: into the sea).
static func _comes_down(g: MapGame, at: Vector3, v: Vector3) -> float:
	var y := at.y
	for k in range(1, 15):
		var t := k * 0.08
		var was := y
		y = at.y + v.y * t - MapPlayer.GRAVITY * 0.5 * t * t
		var f := _floor(g, Vector3(at.x + v.x * t, was, at.z + v.z * t), 0.25)
		if f >= y and y < was:
			return f
	return -INF


## The nearest it could come down on: [where], [] if there's nothing for a long way round.
static func _shore(g: MapGame, at: Vector3, high: float) -> Array:
	var md: MapData = g.map.map
	var c := md.cell_of(at)
	var best: Array = []
	var best_d := INF
	for r in 7:
		if best_d < (r - 1) * CELL:
			break
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				var q := Vector3((c.x + dx + 0.5) * CELL, high, (c.y + dz + 0.5) * CELL)
				var y := _floor(g, q, 0.0)
				if y == -INF or y > high:
					continue
				var d := maxf(_flat(at, q).length() - 0.7, 0.0) + maxf(y - at.y, 0.0) * 1.5
				if d < best_d:
					best_d = d
					best = [Vector3(q.x, y, q.z)]
	return best


## In the air with nothing but the sea under it: back over land, with the jump it has left, and gliding the last of it on a
## spin.
static func _save(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	var at := BotWalk.feet(p)
	if p.velocity.y > 6.0 or (not pl.spins and _comes_down(g, at, p.velocity) > -INF):
		return NOTHING
	if not _sees(pl, p, "falling", tick, 0.4):
		return NOTHING
	var more := p.jumps_used < p.max_jumps()
	var land := _shore(g, at, at.y + (3.0 if more else 0.3))
	if land.is_empty():
		return NOTHING
	var s: Vector3 = land[0]
	var to := _flat(at, s)
	var way := to.normalized()
	pl.leap = s
	pl.leap_at = null
	var buttons := InputFrame.RUN
	var held := p.input.is_held(InputFrame.JUMP)
	var v := _speed(p).dot(way)
	var left := maxf(to.length() - 0.9, 0.0)
	var t := left / maxf(v, 4.5)
	if more and not held and p.velocity.y < 1.0 and (at.y < s.y + 0.9 or left < 4.5 or at.y + p.velocity.y * t - 18.0 * t * t < s.y - 0.8):
		buttons |= _jump(p, pl, tick, 40)
	elif held and p.velocity.y > 0.0:
		buttons |= InputFrame.JUMP
	elif not more and _k(p) > 0.3 and p.velocity.y < -2.0 and left > 0.3 and MapWeapons.weapon_of(p) == "" and (p.spin_cd <= 0.0 or pl.spins):
		pl.spins = true
		buttons |= InputFrame.SPIN
	return BotWalk._out(m, way, buttons, 0.8)


## Off for `goal` (its feet), up on a block or a ledge, or on the ground: a walk if it's that, else from near by with a jump.
static func _reach(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int, goal: Vector3, hurry := true) -> Vector3:
	var at := BotWalk.feet(p)
	if not p.grounded() and not p.in_water:
		return _fly(g, p, m, pl, tick)
	var rise := goal.y - at.y
	var to := _flat(at, goal)
	var cell := nav.md.cell_of(goal)
	var id := nav.id_of(cell)
	var ground := nav.open(id) and absf(nav.spot(id).y - goal.y) < 1.1
	var here := _floor(g, at + Vector3(0.0, 0.3, 0.0))
	var up_here := nav.id_of(nav.md.cell_of(at)) < 0 or not nav.open(nav.id_of(nav.md.cell_of(at))) or absf(nav.spot(nav.id_of(nav.md.cell_of(at))).y - at.y) > 1.2
	if ground and not up_here:
		return _go(g, p, goal, 0.45, hurry)
	if absf(rise) < 0.7 and _walks_to(g, at, goal):
		return _steer(g, p, m, pl, to.limit_length(1.0), InputFrame.RUN if to.length() > 1.5 and hurry else 0)
	var near := 3.4 if rise < HIGH * 0.8 else 2.6
	if to.length() < near + (1.5 if rise < 0.7 else 0.0) and rise < HIGHER:
		var roof := _roof(g, at, goal.y)
		if roof >= 0:  # (right under something that can't be jumped up through: out from under it first)
			return _steer(g, p, m, pl, _out_from(g, roof, at), InputFrame.RUN)
		pl.leap = goal
		pl.leap_at = null
		var press := _jump(p, pl, tick, 40 if rise > 1.0 or to.length() > 3.0 else 12)
		return BotWalk._out(m, to.limit_length(1.0) * (0.25 if rise > HIGH else 1.0), press | InputFrame.RUN, 0.8)
	if up_here:
		return _steer(g, p, m, pl, to.normalized(), InputFrame.RUN)
	# (to the ground by it)
	var foot := nav.under(goal)
	if foot < 0:
		return _steer(g, p, m, pl, to.normalized(), InputFrame.RUN)
	return _go(g, p, nav.spot(foot), 0.4, hurry)


## All of it at about the same height, straight from here to there?
static func _walks_to(g: MapGame, at: Vector3, goal: Vector3) -> bool:
	var to := _flat(at, goal)
	var n := ceili(to.length() / 0.7)
	for k in range(1, n + 1):
		var q := at.lerp(goal, float(k) / n)
		if absf(_floor(g, q + Vector3(0.0, 0.5, 0.0)) - q.y) > 0.9:
			return false
	return true


## The block over its head that'd stop a jump up to `to_y` (-1: none).
static func _roof(g: MapGame, at: Vector3, to_y: float) -> int:
	var md: MapData = g.map.map
	for o: Vector2 in [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
		var q := at + Vector3(o.x, 0.0, o.y)
		for i: int in _grid.get(md.cell_of(q), PackedInt32Array()):
			var r: Dictionary = g.blocks.rects[i]
			if not str(r.kind) in ["ledge", "removed", "glass"] and float(r.y0) > at.y + 0.6 and float(r.y0) < to_y + 1.0 and g.blocks.solid_at(i, q):
				return i
	return -1


## The shortest way out from under a block.
static func _out_from(g: MapGame, i: int, at: Vector3) -> Vector2:
	var r: Dictionary = g.blocks.rects[i]
	var w := at.x - int(r.x) * CELL
	var e := (int(r.x) + int(r.w)) * CELL - at.x
	var n := at.z - int(r.z) * CELL
	var s := (int(r.z) + int(r.d)) * CELL - at.z
	var least := minf(minf(w, e), minf(n, s))
	return Vector2(-1, 0) if least == w else Vector2(1, 0) if least == e else Vector2(0, -1) if least == n else Vector2(0, 1)


## In the air for somewhere (pl.leap): over it, easing off as it gets there, with another jump if it'd fall short.
static func _fly(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, tick: int) -> Vector3:
	if pl.leap == null:
		return BotWalk._out(m, _speed(p) / RUN, _holding(p, pl, tick), 0.4)
	var at := BotWalk.feet(p)
	if not pl.deck.is_empty():  # (it's moving: where it'll be as it comes down)
		pl.leap = _deck_then(pl.deck, clampf((p.velocity.y + sqrt(maxf(p.velocity.y * p.velocity.y + 72.0 * maxf(at.y - (pl.leap as Vector3).y, 0.0), 0.0))) / 36.0, 0.0, 1.2))
	var goal: Vector3 = pl.leap
	var to := _flat(at, goal)
	var v := _speed(p)
	var held := p.input.is_held(InputFrame.JUMP)
	var buttons := InputFrame.RUN if to.length() > 0.8 else 0
	var t := maxf(to.length() - 0.5, 0.0) / maxf(v.length(), 5.0)
	var there := at.y + p.velocity.y * t - 18.0 * t * t
	if held:
		if p.velocity.y > 0.0 and (tick < pl.least or at.y + p.velocity.y * p.velocity.y / 72.0 < goal.y + 0.5 or there < goal.y + 0.4):
			buttons |= InputFrame.JUMP
	elif p.jumps_used < p.max_jumps() and p.velocity.y < 1.5 and there < goal.y - 0.05:
		buttons |= _jump(p, pl, tick, 40)
	var way := ((to - v * 0.13) / 0.7).limit_length(1.0)
	if at.y < goal.y - 0.05:  # (not up yet: no leaning on the wall it's getting up, or the next jump kicks it off)
		for i: int in _grid.get((g.map.map as MapData).cell_of(at + Vector3(to.normalized().x, 0.0, to.normalized().y) * 0.7), PackedInt32Array()):
			var r: Dictionary = g.blocks.rects[i]
			if str(r.kind) in ["solid", "crumble", "bounce"] and float(r.y1) > at.y and float(r.y0) < at.y + 1.0 and g.blocks.solid_at(i, goal):
				way = -to.normalized() * 0.2
				break
	return BotWalk._out(m, way, buttons, 0.8)


## Where a moving platform's top is in `t` seconds.
static func _deck_then(th: Dictionary, t: float) -> Vector3:
	return (th.home as Vector3) + MapThings._along(th.path, float(th.hold) + t * float(th.entity.get("speed", 100)) * MapThings.SPEED_SCALE) + Vector3(0.0, 0.4, 0.0)


## Up, and down again in a ground pound at pl.leap: as soon as it's high enough, and over it (within `near`).
static func _slam(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, tick: int, near := 0.8) -> Vector3:
	m.doing = "slam"
	var at := BotWalk.feet(p)
	if pl.leap == null:
		pl.how = ""
		return BotWalk._out(m, _speed(p) / RUN, 0, 0.4)
	var to := _flat(at, pl.leap)
	var high := at.y - _floor(g, at)
	if high > 1.05 + 1.2 * (1.0 - _k(p)) and p.velocity.y < 15.0 and (to.length() < near or p.velocity.y < 0.0):
		pl.leap = null
		pl.how = ""
		return Vector3(0.0, 0.0, InputFrame.POUND)
	return BotWalk._out(m, ((to - _speed(p) * 0.1) / 0.6).limit_length(1.0), _holding(p, pl, tick) | InputFrame.RUN, 0.8)


# ============================================================================
# Who's who
# ============================================================================

static func _is_person(g: MapGame, q: MapPlayer) -> bool:
	return not BotBrain.is_bot(int(g.map._devices.get(q.slot, 0)))


static func _fair(g: MapGame, p: MapPlayer, q: MapPlayer) -> bool:
	if q == p or not is_instance_valid(q) or q.out or q.bubble:
		return false
	if g.mode == "rugby":
		return Minigame.team_of(q.slot) != Minigame.team_of(p.slot)
	return not g._team_mates(p, q)


## How many of the others are after them.
static func _after(g: MapGame, p: MapPlayer, q: MapPlayer, tick: int) -> int:
	var n := 0
	for b: MapPlayer in g.map.players:
		if b != p and b != q and b.bot_mind != null and not b.out:
			var o: Plan = (b.bot_mind as BotMind).party
			if o != null and o.game == g and o.foe == q and tick < o.foe_until:
				n += 1
	return n


## Who it's after: near counts for a lot; but not somebody the others are after already (a person least of all), nor one
## who's only just been hit. Whoever got it last, though; and, for a good player, whoever's winning. It sticks with them a
## while.
static func _rival(g: MapGame, p: MapPlayer, pl: Plan, tick: int, near := 1.0) -> MapPlayer:
	if pl.foe != null and tick < pl.foe_until and _fair(g, p, pl.foe) and pl.foe.global_position.distance_to(p.global_position) < 16.0:
		return pl.foe
	var best: MapPlayer = null
	var best_v := INF
	var top := -1
	if p.bot_skill >= 6:
		for s: int in g.mg.scores:
			if s != p.slot and float(g.mg.scores[s]) > 0.0 and (top < 0 or float(g.mg.scores[s]) > float(g.mg.scores[top])):
				top = s
	var last := -1
	if p.bot_traits & BotBrain.SPORT != 0:
		for s: int in g.mg.scores:
			if s != p.slot and (last < 0 or float(g.mg.scores[s]) < float(g.mg.scores[last])):
				last = s
	var grudge: Array = g._last_hit.get(p.slot, [-1, 99.0])
	for q: MapPlayer in g.map.players:
		if not _fair(g, p, q):
			continue
		var others := _after(g, p, q, tick)
		var v := p.global_position.distance_to(q.global_position) * near + 5.0 * others
		if others > 0 and _is_person(g, q):
			v += 8.0
		if int(grudge[0]) == q.slot and (float(grudge[1]) < 8.0 and others == 0 or p.bot_traits & BotBrain.GRUDGE != 0):
			v -= 3.0 if p.bot_traits & BotBrain.GRUDGE == 0 else 12.0
		if p.bot_traits & BotBrain.SPORT != 0 and q.slot == last:  # (a good sport: not whoever's losing)
			v += 12.0
		if q.slot == top:
			v -= 2.0
		if q.invuln > 0.0 or float((g._last_hit.get(q.slot, [-1, 99.0]) as Array)[1]) < 3.0:
			v += 4.0
		v += 3.0 * BotMind.chance(p.slot, tick, q.slot + 31)
		if v < best_v:
			best_v = v
			best = q
	pl.foe = best
	pl.foe_until = tick + 110 + BotMind.pick(p.slot, tick, 130, 6)
	return best


## Nothing solid between them, at chest height.
static func _in_sight(g: MapGame, a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 0.8)
	var md: MapData = g.map.map
	for k in range(1, n):
		var q := a.lerp(b, float(k) / n)
		var c := md.cell_of(q)
		if md.has_land(c.x, c.y) and (md.surface_y(q) if g.open else md.cell_top(c).y) > q.y:
			return false
		for i: int in _grid.get(c, PackedInt32Array()):
			var r: Dictionary = g.blocks.rects[i]
			if str(r.kind) != "removed" and float(r.y0) < q.y and float(r.y1) > q.y and g.blocks.solid_at(i, q):
				return false
	return true


# ============================================================================
# Fighting (Battle)
# ============================================================================

static func _battle(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "battle"
	if p.pound != MapPlayer.Pound.NONE:  # (Jump on the way down: it springs up again off the landing)
		return Vector3(0.0, 0.0, InputFrame.JUMP if _k(p) > 0.5 and pl.spring else 0)
	var spin := _spin_now(g, p, pl, tick)
	if spin != 0:  # (somebody's in reach: that comes before anything else)
		pl.how = "stomp" if pl.how == "slam" else pl.how
		pl.leap = null
	var out := _battle_move(g, p, m, pl, nav, tick)
	out.z = (int(out.z) & ~InputFrame.POUND if spin != 0 else int(out.z)) | spin
	return out


static func _battle_move(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	var dodge := _dodge(g, p, m, pl, tick)
	if dodge != NOTHING:
		return dodge
	var foe := _rival(g, p, pl, tick)
	if not p.grounded():
		return _slam(g, p, m, pl, tick) if pl.how == "slam" else _fly(g, p, m, pl, tick) if pl.leap != null else _pounce(g, p, m, pl, tick, foe)
	var loot := _loot(g, p, m, pl, nav, tick, foe)
	if loot != NOTHING:
		return loot
	if foe == null:
		return _go(g, p, g._middle() - Vector3.UP * 0.6, 2.5, false)
	var w := MapWeapons.weapon_of(p)
	if SHOTS.has(w) and _flat(p.global_position, foe.global_position).length() > 2.6:
		return _shoot(g, p, m, pl, nav, tick, foe, w)
	return _fight(g, p, m, pl, nav, tick, foe)


## Someone coming down on it, pounding by it, spinning at it, or a shot on its way: out of it, if it's seen it in time.
static func _dodge(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, tick: int) -> Vector3:
	if p.invuln > 0.3 or p.pound != MapPlayer.Pound.NONE or not p.grounded():
		return NOTHING
	var me := p.global_position
	var melee := g.mode == "battle"
	for q: MapPlayer in g.map.players:
		if not (melee or g.mode == "coin_rush") or not _fair(g, p, q):
			continue
		var d := q.global_position - me
		var flat := Vector2(d.x, d.z)
		var far := flat.length()
		if far > 4.5 or absf(d.y) > 5.0:
			continue
		var away := -flat / far if far > 0.05 else Vector2(1.0, 0.0).rotated(p.slot)
		if melee and q.pound != MapPlayer.Pound.NONE and far < MapGame.POUND_REACH + 0.4 and d.y > 0.1:  # (up off the ground as it lands)
			if _sees(pl, p, [1, q.slot], tick, 0.9):
				m.doing = "dodge pound"
				pl.how = "stomp"
				return _steer(g, p, m, pl, away * (1.0 if far < 1.0 else 0.2), _jump(p, pl, tick, 12) | InputFrame.RUN, 0.9)
		elif d.y > 0.8 and far < 2.2 and q.pound == MapPlayer.Pound.NONE and q.velocity.y < 9.0:  # (from under them)
			var t := clampf((q.velocity.y + sqrt(maxf(q.velocity.y * q.velocity.y + 72.0 * (d.y - 0.75), 0.0))) / 36.0, 0.0, 0.5)
			if q.spin_t > 0.0:
				t = clampf((d.y - 0.75) / 4.0, 0.0, 0.5)
			var land := flat + _speed(q) * minf(t, 0.3)
			if land.length() < 0.95 and _sees(pl, p, [2, q.slot], tick, 1.0):
				m.doing = "dodge stomp"
				var out := -land.normalized() if land.length() > 0.2 else away
				var on := _speed(p).normalized()
				if on.length() > 0.5 and on.dot(land) < 0.3:  # (it's on its way already)
					out = (out + on).normalized()
				return _steer(g, p, m, pl, (out + _inward(g, p, pl, tick) * 0.6).normalized(), InputFrame.RUN, 0.9)
	if g.map.weapons != null and g.mode in ["battle", "laser_tag"]:
		for b: Dictionary in g.map.weapons.bolts:
			if int(b.owner) == p.slot or str(b.kind) == "bubble":
				continue
			var rel := _flat(b.at, me)
			var v := Vector2((b.vel as Vector3).x, (b.vel as Vector3).z)
			var t := rel.dot(v) / maxf(v.length_squared(), 0.01)
			if t < 0.0 or t > 0.55 or absf((b.at as Vector3).y + (b.vel as Vector3).y * t - me.y) > 1.1:
				continue
			var miss := rel - v * t
			if miss.length() > 0.95 or not _sees(pl, p, [4, hash(b.node)], tick, 1.0):
				continue
			m.doing = "dodge shot"
			var side := miss.normalized() if miss.length() > 0.05 else Vector2(-v.y, v.x).normalized()
			if t < 0.3 and not p.input.is_held(InputFrame.JUMP):  # (no time to step aside: over it)
				return _steer(g, p, m, pl, side, _jump(p, pl, tick, 16) | InputFrame.RUN, 0.9)
			return _steer(g, p, m, pl, side, InputFrame.RUN, 0.9)
	return NOTHING


## A power-up to pick up, when it has none and there's nobody on top of it: an item box, or a ? block to bump.
static func _loot(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int, foe: MapPlayer) -> Vector3:
	if not p.powers.is_empty() or p.bot_skill < 2:
		pl.box = null
		return NOTHING
	var me := p.global_position
	var close := foe != null and foe.global_position.distance_to(me) < 2.6
	if tick >= pl.box_until or pl.box == null:
		pl.box_until = tick + 45
		pl.box = null
		var best := 7.0 + 7.0 * _k(p)
		for c: Dictionary in g.map._coins:
			if str(c.get("kind", "")) == "powerup":
				best = _better_loot(g, p, pl, (c.node as Node3D).position, 0, best, tick)
		if g.map.things != null:
			for th: Dictionary in g.map.things.things:
				if str(th.type) == "item_box" and float(th.cd) <= 0.3:
					best = _better_loot(g, p, pl, th.at, 0, best, tick)
		for blk: Dictionary in g.map._blocks:
			if not blk.used:
				best = _better_loot(g, p, pl, (blk.node as Node3D).position, 1, best, tick)
	if pl.box == null or (close and p.grounded()):
		return NOTHING
	m.doing = "loot"
	var at: Vector3 = pl.box[0]
	var flat := _flat(me, at)
	if flat.length() < 0.5 and int(pl.box[1]) == 0 and me.y > at.y - 0.6:
		pl.box = null
		return NOTHING
	if int(pl.box[1]) == 1:  # (a ? block: from right under it, up into it)
		if not p.grounded():
			return BotWalk._out(m, (flat / 0.6).limit_length(1.0), InputFrame.JUMP if p.velocity.y > 0.0 else 0, 0.7)
		if flat.length() < 0.45:
			pl.box_until = tick + 50
			return BotWalk._out(m, flat, _jump(p, pl, tick, 30))
		return _go(g, p, Vector3(at.x, _floor(g, Vector3(at.x, me.y, at.z)), at.z), 0.3, true)
	var out := _reach(g, p, m, pl, nav, tick, at)
	if m.shuts > 1:
		pl.given_up[Vector2i(at.x, at.z)] = tick + 900
		pl.box = null
		BotWalk.forget(m)
	return out


static func _better_loot(g: MapGame, p: MapPlayer, pl: Plan, at: Vector3, sort: int, best: float, tick: int) -> float:
	var d := p.global_position.distance_to(at) + absf(at.y - p.global_position.y)
	if d >= best or int(pl.given_up.get(Vector2i(at.x, at.z), 0)) > tick:
		return best
	for q: MapPlayer in g.map.players:  # (someone else will have it first)
		if q != p and not q.out and q.powers.is_empty() and q.global_position.distance_to(at) < d * 0.6:
			return best
	pl.box = [at, sort]
	return d


## The way in from the edges near it, (0, 0) with none: a knock there and it's off.
static func _inward(g: MapGame, p: MapPlayer, pl: Plan, tick: int) -> Vector2:
	if tick >= pl.edge_at:
		pl.edge_at = tick + 8
		pl.edge = Vector2.ZERO
		var at := BotWalk.feet(p)
		for i in 8:
			var w := Vector2(1.0, 0.0).rotated(i * TAU / 8.0)
			if _floor(g, at + Vector3(w.x * 2.3, 0.6, w.y * 2.3)) < at.y - 2.5:
				pl.edge -= w
		pl.edge = pl.edge.limit_length(1.0)
	return pl.edge


## Spin, if somebody's in reach of one, or just about to be: whoever's spinning first as they meet wins. Held on while there's
## still someone by it. (With something to fire it's that, and only in _shoot and _fight.)
static func _spin_now(g: MapGame, p: MapPlayer, pl: Plan, tick: int) -> int:
	if not MapWeapons.weapon_of(p) in ["", "cutlass"] or p.pound != MapPlayer.Pound.NONE:
		return 0
	var held := p.input.is_held(InputFrame.SPIN)
	var k := _k(p)
	if (held or p.spin_cd > 0.0) and not (held and p.spin_t > 0.0 and k > 0.5):
		return 0
	var lead := 0.02 + 0.1 * k
	for q: MapPlayer in g.map.players:
		if not _fair(g, p, q) or q.invuln > lead or MapStacking.same_stack(p, q):
			continue
		var d := q.global_position - p.global_position
		if absf(d.x) > 3.0 or absf(d.z) > 3.0 or absf(d.y) > 2.5:
			continue
		var flat := Vector2(d.x, d.z)
		if held:
			if flat.length() < 1.6 + 1.9 * k and absf(d.y) < 1.9 and p.spin_age < (0.4 + 8.0 * k * k if not _is_person(g, q) else 0.4 + 1.1 * k):
				return InputFrame.SPIN
			continue
		if k > 0.3 and flat.length() < 1.3 + 0.9 * k and absf(d.y) < 1.5 and _sees(pl, p, [6, q.slot], tick, 0.35):
			return InputFrame.SPIN
		var then := flat + (_speed(q) - _speed(p)) * lead + _aim_off(p, pl, flat.length(), tick) * 0.5
		var dy := d.y + ((0.0 if q.grounded() else q.velocity.y) - (0.0 if p.grounded() else p.velocity.y)) * lead * 0.5
		if minf(then.length(), flat.length()) < MapGame.SPIN_REACH * (0.95 if k > 0.3 else 1.25) and absf(dy) < 0.85 and _sees(pl, p, [6, q.slot], tick, 0.35):
			pl.wait = maxi(pl.wait, tick + 6 + (9 - p.bot_skill) * 6)
			return InputFrame.SPIN
	return 0


## How many of them a ground pound would get, landing `t` seconds from now, having gone on as it's going for `on` of them. None,
## if one of them would be spinning into it first.
static func _caught(g: MapGame, p: MapPlayer, pl: Plan, tick: int, t: float, on: float) -> int:
	var at := BotWalk.feet(p)
	var go := _speed(p) * on
	var y := _floor(g, at + Vector3(go.x, 0.3, go.y))
	var n := 0
	for q: MapPlayer in g.map.players:
		if not _fair(g, p, q) or q.invuln > t - 0.03 or q.carrier == p or p.carrier == q:
			continue
		var d := _flat(p.global_position, q.global_position)
		if d.length() > 5.5:
			continue
		d += _aim_off(p, pl, d.length(), tick) - go
		if (q.spin_t > 0.0 or q.spin_cd < t * 0.7) and q.pound == MapPlayer.Pound.NONE and (d + _speed(q) * t * 0.6).length() < MapGame.SPIN_REACH + 0.1:
			return 0
		d += _speed(q) * t * 0.85
		if d.length() > MapGame.POUND_REACH - 0.2:
			continue
		var low := q.global_position.y - FEET
		if not q.grounded():
			low = maxf(low + q.velocity.y * t - 18.0 * t * t, y)
		if absf(low - y) < 0.6:
			n += 1
	return n


## Right at them, all the time, spinning as it gets there (_spin_now), with a hop now and then to come down on them (_pounce).
## It keeps that up against another bot; a person who's just been hit gets a moment to get away first.
static func _fight(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int, foe: MapPlayer) -> Vector3:
	m.doing = "fight"
	var k := _k(p)
	var flat := _flat(p.global_position, foe.global_position)
	var far := flat.length()
	var up := BotWalk.feet(foe).y - BotWalk.feet(p).y
	if foe.grounded() and (up > 1.5 or up < -1.5) or far > 6.0:
		return _reach(g, p, m, pl, nav, tick, BotWalk.feet(foe))
	var w := MapWeapons.weapon_of(p)
	var dir := flat.normalized()
	if _is_person(g, foe) and foe.invuln > 0.2 and absf(up) < 2.0:
		var ring := 4.0 - k
		pl.wait = maxi(pl.wait, tick + 20 + (9 - p.bot_skill) * 8)
		return _steer(g, p, m, pl, (dir * clampf((far - ring) * 0.9, -1.0, 1.0) + Vector2(-dir.y, dir.x) * pl.side * 0.8 + _inward(g, p, pl, tick) * 0.8).limit_length(1.0), InputFrame.RUN)
	if SHOTS.has(w) and tick >= pl.wait and absf(up) < 1.0 and not p.input.is_held(InputFrame.SPIN):  # (something to fire, right up close)
		if dir.dot(Vector2(p.face_dir.x, p.face_dir.z).normalized()) > 0.7:
			pl.wait = tick + 10 + (9 - p.bot_skill) * 6
			return BotWalk._out(m, dir * 0.5, InputFrame.SPIN, 0.9)
		return BotWalk._out(m, dir * 0.6, 0, 0.9)
	var aim := flat + _speed(foe) * 0.15 * k + _aim_off(p, pl, far, tick)
	var way := (aim.normalized() + _inward(g, p, pl, tick) * 0.5).normalized()
	if not p.input.is_held(InputFrame.JUMP) and tick >= pl.wait and (far < 2.4 or (up > 0.5 and far < 3.0)):
		pl.wait = tick + 8 + (9 - p.bot_skill) * 5 + BotMind.pick(p.slot, tick, 16, 10)
		pl.leap_at = foe
		pl.how = "stomp"
		return _steer(g, p, m, pl, way, _jump(p, pl, tick, 24) | InputFrame.RUN, 0.9)
	return _steer(g, p, m, pl, way, InputFrame.RUN, 0.9)


## In the air for someone: over where they'll be by the time it's down; or a pound, once that'd catch them.
static func _pounce(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, tick: int, foe: MapPlayer = null) -> Vector3:
	var q := pl.leap_at if is_instance_valid(pl.leap_at) and not pl.leap_at.out and not pl.leap_at.bubble else foe
	pl.leap_at = q
	if q == null:
		return BotWalk._out(m, Vector2.ZERO, _holding(p, pl, tick))
	m.doing = "pounce"
	var k := _k(p)
	var at := BotWalk.feet(p)
	var vy := p.velocity.y
	var drop := at.y - (q.global_position.y + 0.75)
	var t := clampf((vy + sqrt(maxf(vy * vy + 72.0 * drop, 0.0))) / 36.0, 0.0, 0.7) if vy * vy + 72.0 * drop > 0.0 else 0.0
	var flat := _flat(at, q.global_position)
	var soon := flat + _speed(q) * minf(t, 0.45) * (0.3 + 0.7 * k) + _aim_off(p, pl, 2.5, tick)
	var buttons := InputFrame.RUN
	var high := at.y - _floor(g, at)
	var dazed := q.invuln > t + 0.1  # (no use coming down on them yet)
	if g.mode in ["battle", "paint"] and high > 1.0 and high < 12.0 and vy < 4.0 + 10.0 * k and p.spin_t <= 0.0 and (tick + p.slot) % (10 - p.bot_skill) == 0:
		if _caught(g, p, pl, tick, 0.2 + high / 27.0, 0.0) > 0:
			pl.leap_at = null
			pl.spring = BotMind.chance(p.slot, tick, 14) < 0.7
			return Vector3(0.0, 0.0, InputFrame.POUND)
	if vy > 0.0 and p.input.is_held(InputFrame.JUMP) and tick < pl.hold:
		buttons |= InputFrame.JUMP
	elif k > 0.5 and not p.input.is_held(InputFrame.JUMP) and p.jumps_used < p.max_jumps() and vy < 0.0 and drop < 1.0 and soon.length() > 1.3 and soon.length() < 5.0 and not dazed:
		buttons |= _jump(p, pl, tick, 40)  # (they've moved on: another jump after them)
	var way := ((soon - _speed(p) * 0.1) / 0.6).limit_length(1.0)
	if dazed:  # (wait for it a little way off)
		way = ((soon - soon.normalized() * 2.4) / 1.5).limit_length(1.0)
	return BotWalk._out(m, way, buttons, 0.8)


## How far each shot's any good, and how near it likes to be.
const SHOTS := {"blaster": [10.0, 5.5], "fire_flower": [7.5, 4.5], "sun_disc": [5.2, 3.8], "bow": [8.5, 5.0], "hammer": [4.8, 3.6]}


## With something to shoot: at arm's length, round them, turning to them for each shot when it'd hit.
static func _shoot(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int, foe: MapPlayer, w: String) -> Vector3:
	m.doing = "shoot"
	var k := _k(p)
	var shot: Array = SHOTS.get(w, [5.0, 3.5])
	var flat := _flat(p.global_position, foe.global_position)
	var far := flat.length()
	var dir := flat.normalized()
	if far > float(shot[0]) or absf(foe.global_position.y - p.global_position.y) > 3.5:
		return _go(g, p, BotWalk.feet(foe), 1.5, true)
	var facing := dir.dot(Vector2(p.face_dir.x, p.face_dir.z).normalized())
	if tick >= pl.wait and foe.invuln <= 0.15 and p.carried == null and not p.input.is_held(InputFrame.SPIN):
		var fast := 24.0 if w == "blaster" else 17.0 if w == "bow" else 10.0
		var across := absf(_speed(foe).dot(Vector2(-dir.y, dir.x))) * far / fast
		if across < 0.75 + (1.0 - k) * 2.5 and _in_sight(g, p.global_position + Vector3.UP * 0.25, foe.global_position + Vector3.UP * 0.2):
			if facing > 0.78:
				pl.wait = tick + 9 + (9 - p.bot_skill) * 7 + BotMind.pick(p.slot, tick, 6 + (9 - p.bot_skill) * 4, 12)
				return BotWalk._out(m, dir * 0.4, InputFrame.SPIN, 0.9)
			return BotWalk._out(m, dir * 0.5, 0, 0.9)  # (round to them first)
	var turn := Vector2(-dir.y, dir.x) * pl.side
	var in_out := clampf((far - float(shot[1])) * 0.7, -1.0, 1.0)
	var buttons := InputFrame.RUN
	if p.grounded() and k > 0.4 and far < 7.0 and BotMind.chance(p.slot, tick, 13) < 0.012:
		buttons |= _jump(p, pl, tick, 16)  # (hard to hit)
	return _steer(g, p, m, pl, (dir * in_out + turn * (0.45 + 0.45 * k)).limit_length(1.0), buttons | _holding(p, pl, tick))


# ============================================================================
# Coin Rush
# ============================================================================

static func _coins(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "coins"
	var k := _k(p)
	var me := p.global_position
	if not p.grounded() and pl.leap_at != null:
		return _pounce(g, p, m, pl, tick)
	var dodge := _dodge(g, p, m, pl, tick) if k > 0.5 and float(g.mg.scores.get(p.slot, 0.0)) > 2.0 else NOTHING
	if dodge != NOTHING:
		return dodge
	# a rich rival right here: two of theirs knocked loose are worth a hop
	if k > 0.6 and p.grounded() and tick >= pl.wait:
		for q: MapPlayer in g.map.players:
			if _fair(g, p, q) and float(g.mg.scores.get(q.slot, 0.0)) >= 4.0 and _after(g, p, q, tick) == 0:
				var d := _flat(me, q.global_position)
				if d.length() > 1.2 and d.length() < 3.4 and absf(q.global_position.y - me.y) < 1.0 and _speed(q).length() < 6.0:
					pl.wait = tick + 420
					pl.foe = q
					pl.foe_until = tick + 60
					pl.leap_at = q
					pl.how = "jump"
					return _steer(g, p, m, pl, d.normalized(), _jump(p, pl, tick, 40) | InputFrame.RUN, 0.8)
	if tick >= pl.to_until or pl.to == null or not _coin_there(g, pl.to):
		pl.to = _next_coin(g, p, pl, tick)
		pl.to_until = tick + 20 + (9 - p.bot_skill) * 6
	if pl.to == null:
		return _go(g, p, g._middle() - Vector3.UP * 0.6, 2.0, true)
	var at: Vector3 = pl.to
	var flat := _flat(me, at)
	var high := at.y - me.y
	if not p.grounded():
		if pl.leap == null:
			pl.leap = at - Vector3.UP * FEET
		return _fly(g, p, m, pl, tick)
	if high > 0.8 and flat.length() < 1.5 + minf(high, 3.0) * 0.5:  # (up over its head)
		pl.leap = at - Vector3.UP * FEET
		return _steer(g, p, m, pl, flat.limit_length(1.0), _jump(p, pl, tick, 8 + int(high * 6.0)) | InputFrame.RUN)
	if flat.length() < 2.4 and absf(high) < 1.2:
		return _steer(g, p, m, pl, flat.normalized(), InputFrame.RUN, 0.7)  # (straight through it, and on)
	var ground := _floor(g, at)
	if m.shuts > 1:
		pl.given_up[Vector2i(at.x, at.z)] = tick + 600
		pl.to = null
		BotWalk.forget(m)
	return _reach(g, p, m, pl, nav, tick, Vector3(at.x, ground if ground > -INF else at.y - FEET, at.z))


static func _coin_there(g: MapGame, at: Vector3) -> bool:
	for c: Dictionary in g.map._coins:
		if (c.node as Node3D).position.distance_squared_to(at) < 0.2:
			return true
	return false


## The coin that's worth most to go for: near, with more by it, on its way, and nobody else there first.
static func _next_coin(g: MapGame, p: MapPlayer, pl: Plan, tick: int) -> Variant:
	var me := p.global_position
	var k := _k(p)
	var v := _speed(p)
	var near: Array = []
	for c: Dictionary in g.map._coins:
		if str(c.get("kind", "coin")) == "coin":
			var at: Vector3 = (c.node as Node3D).position
			var d := me.distance_to(at) + absf(at.y - me.y)
			if d < 30.0 and int(pl.given_up.get(Vector2i(at.x, at.z), 0)) <= tick:
				near.append([d, at])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if near.size() > 14:
		near.resize(14)
	var best: Variant = null
	var best_v := INF
	for e: Array in near:
		var at: Vector3 = e[1]
		var worth := float(e[0])
		var with := 0
		for o: Array in near:
			if (o[1] as Vector3).distance_squared_to(at) < 9.0:
				with += 1
		worth -= minf(with - 1, 5) * 0.9 * k
		var to := _flat(me, at)
		if v.length() > 2.0 and to.length() > 0.3:
			worth -= to.normalized().dot(v.normalized()) * 0.9 * k
		for q: MapPlayer in g.map.players:
			if q != p and not q.out:
				var dq := q.global_position.distance_to(at)
				if dq < float(e[0]) * 0.85 and dq < 6.0:
					worth += 2.5 * k + 1.0
				elif q.bot_mind != null and (q.bot_mind as BotMind).party != null:
					var o: Plan = (q.bot_mind as BotMind).party
					if o.game == g and o.to is Vector3 and (o.to as Vector3).distance_squared_to(at) < 0.3:
						worth += 4.0
		worth += BotMind.chance(p.slot, tick, hash(at)) * (0.5 + 4.0 * (1.0 - k))
		if worth < best_v:
			best_v = worth
			best = at
	return best


# ============================================================================
# King of the Hill
# ============================================================================

static func _king(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "king"
	if g.hills.is_empty():
		return Vector3.ZERO
	var k := _k(p)
	var hill := g.hills[g.hill]
	var me := p.global_position
	var from := _flat(hill, me)
	var inside := from.length() < MapGame.HILL_R - 0.2 and me.y > hill.y - 0.25
	var peak := _peak(g, nav)
	if not inside:
		if not p.grounded() and pl.leap_at == null:
			return _fly(g, p, m, pl, tick)
		if not _sees(pl, p, ["hill", g.hill], tick, 2.0) and p.grounded():
			return BotWalk._out(m, Vector2.ZERO, 0)  # (hasn't noticed it's moved)
		var mine := peak + Vector3(0.7, 0.0, 0.0).rotated(Vector3.UP, p.slot * 1.3)
		return _reach(g, p, m, pl, nav, tick, mine if absf(_floor(g, mine + Vector3.UP * 0.5) - peak.y) < 0.5 else peak)
	# in the ring: whoever's highest has it. So up, and onto the heads of the rest
	var high: MapPlayer = null
	var near: MapPlayer = null
	for q: MapPlayer in g.map.players:
		if q == p or q.out or q.bubble or _flat(hill, q.global_position).length() > MapGame.HILL_R + 0.4:
			continue
		if high == null or q.global_position.y > high.global_position.y:
			high = q
		if _fair(g, p, q) and (near == null or q.global_position.distance_to(me) < near.global_position.distance_to(me)) and (_after(g, p, q, tick) == 0 or near == null):
			near = q
	if not p.grounded():
		var edge := -from.normalized() if from.length() > MapGame.HILL_R - 0.9 else Vector2.ZERO
		if pl.leap_at != null and edge == Vector2.ZERO:
			return _pounce(g, p, m, pl, tick)
		var buttons := _holding(p, pl, tick)
		if k > 0.45 and buttons == 0 and p.jumps_used < p.max_jumps() and p.velocity.y < -1.0 - 3.0 * (1.0 - k):
			buttons |= _jump(p, pl, tick, 40)  # (up again: as long as it's up there nobody's higher)
		return BotWalk._out(m, edge if edge != Vector2.ZERO else (_flat(me, peak) * 0.5).limit_length(0.7), buttons, 0.6)
	var alone := high == null
	if not alone and tick >= pl.wait and _sees(pl, p, "rivals", tick, 0.5):
		pl.wait = tick + int(8 + (9 - p.bot_skill) * 9) + BotMind.pick(p.slot, tick, 14, 14)
		if near != null and k > 0.25 and near.global_position.distance_to(me) < 3.4 and near.global_position.distance_to(me) > 0.9 and BotMind.chance(p.slot, tick, 15) < 0.35 + 0.45 * k:
			pl.foe = near
			pl.foe_until = tick + 60
			pl.leap_at = near
			pl.how = "jump"
		return _steer(g, p, m, pl, _flat(me, near.global_position).limit_length(1.0) if pl.leap_at != null else (_flat(me, peak) * 0.6).limit_length(1.0),
			_jump(p, pl, tick, 40) | InputFrame.RUN, 0.7)
	var to := _flat(me, peak)
	if peak.y > me.y - FEET + 0.6:
		return _reach(g, p, m, pl, nav, tick, peak)
	return _steer(g, p, m, pl, (to * 0.6).limit_length(0.8) if to.length() > 0.5 else Vector2.ZERO, 0)


## The highest place to stand in the ring (the middle, if it's all the same).
static func _peak(g: MapGame, nav: MapNav) -> Vector3:
	if _peaks.has(g.hill):
		return _peaks[g.hill]
	var hill := g.hills[g.hill]
	var best := hill
	var best_y := _floor(g, hill + Vector3.UP * 0.5) + 0.25
	for z in range(-3, 4):
		for x in range(-3, 4):
			var off := Vector2(x, z) * 0.9
			if off.length() > MapGame.HILL_R - 0.6:
				continue
			var q := hill + Vector3(off.x, 0.0, off.y)
			var y := _floor(g, q + Vector3.UP * (HIGHER - 0.3))
			if y > best_y and y - hill.y < HIGHER - 0.3:
				best_y = y + 0.05
				best = Vector3(q.x, y, q.z)
	best.y = _floor(g, best + Vector3.UP * 0.5)
	_peaks[g.hill] = best
	return best


# ============================================================================
# Paint Party
# ============================================================================

static func _paint(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "paint"
	var k := _k(p)
	var at := BotWalk.feet(p)
	var mine := g._painter(p)
	_who_has(g, tick)
	if p.pound != MapPlayer.Pound.NONE:  # (a fresh press of Run on the way down: it rolls out of it as it lands)
		if pl.to is Vector3 and k > 0.6:
			var on: Variant = _next_patch(g, p, pl, nav, mine, tick) if tick >= pl.look_at else pl.to
			pl.look_at = tick + 30
			if on is Vector3:
				pl.to = on
				pl.to_until = tick + 90
			var way := _flat(at, pl.to).normalized()
			return Vector3(way.x, way.y, 0 if p.input.is_held(InputFrame.RUN) else InputFrame.RUN)
		return Vector3.ZERO
	if not p.grounded():
		if pl.leap == null:
			return BotWalk._out(m, (_speed(p) / RUN).limit_length(1.0), _holding(p, pl, tick) | InputFrame.RUN, 0.4)
		return _slam(g, p, m, pl, tick, 0.6) if pl.how == "splat" else _fly(g, p, m, pl, tick)
	if pl.to == null or tick >= pl.to_until or (_flat(at, pl.to).length() < 0.6 and absf((pl.to as Vector3).y - at.y) < 1.0):
		pl.to = _next_patch(g, p, pl, nav, mine, tick)
		pl.to_until = tick + 100
	if pl.to == null:
		return _go(g, p, g.spawns[(p.slot * 3 + tick / 200) % g.spawns.size()] - Vector3.UP * 0.6, 1.0, true)
	if m.shuts > 1:
		pl.to = null
		BotWalk.forget(m)
		return _steer(g, p, m, pl, Vector2(1.0, 0.0).rotated(tick * 0.1), _jump(p, pl, tick, 20) | InputFrame.RUN)
	var goal: Vector3 = pl.to
	var to := _flat(at, goal)
	# a pound does nine at once: well worth it where most of them aren't its colour yet
	if k > 0.15 and to.length() < 1.2 + 2.6 * k and to.length() > 0.2 and absf(goal.y - at.y) < 1.5 and tick >= pl.wait and _need(g, goal, mine) >= 8.0 - 2.5 * k:
		pl.wait = tick + 20 + (9 - p.bot_skill) * 22
		pl.how = "splat"
		pl.leap = goal
		return _steer(g, p, m, pl, to.limit_length(1.0), _jump(p, pl, tick, 14) | InputFrame.RUN, 0.8)
	return _reach(g, p, m, pl, nav, tick, goal)


static func _who_has(g: MapGame, tick: int) -> void:
	if tick - _own_at < 8 and tick >= _own_at:
		return
	_own_at = tick
	var md: MapData = g.map.map
	_own.resize(md.width * md.depth)
	_own.fill(-1)
	for f: Vector4i in g.paint:
		if f.x == MapGame.GROUND_TOP:
			_own[f.z * md.width + f.y] = int(g.paint[f])


## What a pound there would be worth: how many of the nine aren't its colour (somebody else's count a bit more).
static func _need(g: MapGame, at: Vector3, mine: int) -> float:
	var md: MapData = g.map.map
	var c := md.cell_of(at)
	var n := 0.0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := c.x + dx
			var z := c.y + dz
			if md.in_bounds(x, z) and md.has_land(x, z):
				var o := _own[z * md.width + x]
				if o != mine:
					n += 1.0 if o < 0 else 1.35
	return n


## Where to paint next: a lot to do there, not far, and nobody else at it.
static func _next_patch(g: MapGame, p: MapPlayer, pl: Plan, nav: MapNav, mine: int, tick: int) -> Variant:
	var md: MapData = g.map.map
	var at := BotWalk.feet(p)
	var c := md.cell_of(at)
	var k := _k(p)
	var v := _speed(p).normalized()
	var theirs: Array[Vector3] = []
	for q: MapPlayer in g.map.players:
		if q != p and not q.out and q.bot_mind != null and (q.bot_mind as BotMind).party != null and ((q.bot_mind as BotMind).party as Plan).to is Vector3:
			theirs.append(((q.bot_mind as BotMind).party as Plan).to)
	var best: Variant = null
	var best_v := 0.0
	for reach: int in [4, 12]:
		for dz in range(-reach, reach + 1, 1 if reach < 6 else 2):
			for dx in range(-reach, reach + 1, 1 if reach < 6 else 2):
				if dx == 0 and dz == 0:
					continue
				var id := nav.id_of(c + Vector2i(dx, dz))
				if id < 0 or nav.kind(id) != MapNav.LAND:
					continue
				var s := nav.spot(id)
				var need := _need(g, s, mine)
				if need < 1.0:
					continue
				var far := _flat(at, s).length() + absf(s.y - at.y) * 1.5
				var worth := need / (far / RUN + 0.75)
				if v != Vector2.ZERO:
					worth *= 1.0 + 0.2 * v.dot(_flat(at, s).normalized()) * k
				for o in theirs:
					if _flat(o, s).length() < 6.0:
						worth *= 0.55
				worth *= 1.0 + (BotMind.chance(p.slot, tick, id) - 0.5) * (0.2 + 1.2 * (1.0 - k))
				if worth > best_v:
					best_v = worth
					best = s
		if best_v > 2.5:
			break
	return best


# ============================================================================
# Crumble Tumble
# ============================================================================

static func _crumble(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "crumble"
	if _floors.is_empty():
		_list_floors(g)
	var k := _k(p)
	var at := BotWalk.feet(p)
	var md: MapData = g.map.map
	var early := g.blocks.age < g.blocks.grace
	if not p.grounded():
		if pl.leap is Vector3:
			var goal: Vector3 = pl.leap
			var drop := at.y - goal.y
			var t := (p.velocity.y + sqrt(maxf(p.velocity.y * p.velocity.y + 72.0 * maxf(drop, 0.0), 0.0))) / 36.0
			var c := _cell_rec(goal)
			if c.is_empty() or bool(c.gone) or (float(c.t) >= 0.0 and MapBlocks.CRUMBLE_TIME - float(c.t) < t + 0.06):  # (it'll be gone by then: another)
				var other: Variant = _next_cell(g, p, pl, at, tick, 2.6)
				if other is Vector3:
					pl.leap = other
					goal = other
			var buttons := 0
			var held := p.input.is_held(InputFrame.JUMP)
			if p.velocity.y > 0.0 and held and tick < pl.hold:
				buttons = InputFrame.JUMP
			elif not held and p.jumps_used < p.max_jumps() and k > 0.3 and p.velocity.y < -3.0 - 4.0 * (1.0 - k) and drop > 0.2 and _sees(pl, p, "again", tick, 0.1):
				buttons = _jump(p, pl, tick, 40)  # (as long in the air as it can: the floor goes when it's stood on)
			var to := _flat(at, goal)
			if to.length() > 0.8:
				buttons |= InputFrame.RUN
			return BotWalk._out(m, ((to - _speed(p) * 0.13) / 0.6).limit_length(1.0), buttons, 0.8)
		return BotWalk._out(m, Vector2.ZERO, 0, 0.8)
	var next: Variant = _next_cell(g, p, pl, at, tick, 2.6 if not early else 8.0)
	if next == null:
		return _steer(g, p, m, pl, _flat(at, g._middle()).normalized(), InputFrame.RUN | _jump(p, pl, tick, 40))
	var to := _flat(at, next)
	if early:  # (they hold for now: off to where there's room)
		if to.length() < 1.0 or tick < pl.look_at:
			return BotWalk._out(m, Vector2.ZERO, 0)
		pl.look_at = tick + (0 if _flat(at, pl.to if pl.to is Vector3 else at).length() > 1.0 else 30)
		return BotWalk._out(m, to.normalized() * 0.8, 0)
	if k < 0.2 and BotMind.chance(p.slot, tick / 40, 16) < 0.6:  # (runs about, and it all goes from under it)
		return BotWalk._out(m, to.normalized(), InputFrame.RUN)
	pl.leap = next
	return BotWalk._out(m, to.limit_length(1.0), _jump(p, pl, tick, 14 + int(26.0 * k)) | InputFrame.RUN, 0.9)


static func _list_floors(g: MapGame) -> void:
	var by := {}
	for r: Dictionary in g.blocks.rects:
		if str(r.kind) == "crumble":
			var y := snappedf(float(r.y1), 0.05)
			if not by.has(y):
				by[y] = {}
			for c: Vector2i in r.cells:
				by[y][c] = r.cells[c]
	for y: float in by:
		_floors.append([y, by[y]])
	_floors.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])


static func _cell_rec(at: Vector3) -> Dictionary:
	var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	for f: Array in _floors:
		if absf(float(f[0]) - at.y) < 0.4:
			return (f[1] as Dictionary).get(c, {})
	return {}


## The cell to be off to next: whole, with plenty more round it, and nobody about to stand on it.
static func _next_cell(g: MapGame, p: MapPlayer, pl: Plan, at: Vector3, tick: int, reach: float) -> Variant:
	var floor_n := -1
	for i in _floors.size():
		if float(_floors[i][0]) < at.y + 0.35:
			floor_n = i
			break
	if floor_n < 0:
		return null
	var y := float(_floors[floor_n][0])
	var cells: Dictionary = _floors[floor_n][1]
	var c := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	var k := _k(p)
	var n := ceili(reach)
	var best: Variant = null
	var best_v := -INF
	for dz in range(-n, n + 1):
		for dx in range(-n, n + 1):
			var q := c + Vector2i(dx, dz)
			var rec: Dictionary = cells.get(q, {})
			if rec.is_empty() or bool(rec.gone) or float(rec.t) >= 0.0 or (dx == 0 and dz == 0 and p.grounded()):
				continue
			var s := Vector3((q.x + 0.5) * CELL, y, (q.y + 0.5) * CELL)
			var far := _flat(at, s).length()
			if far > reach * CELL:
				continue
			var round := 0.0
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
					Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
				var near: Dictionary = cells.get(q + o, {})
				if not near.is_empty() and not bool(near.gone) and float(near.t) < 0.0:
					round += 1.0
			var v := minf(round, 9.0) * (0.25 + 0.75 * k) - absf(far - CELL * 1.05) * 0.8
			for o: MapPlayer in g.map.players:
				if o != p and not o.out and absf(o.global_position.y - y) < 4.5:
					var d := _flat(s, o.global_position).length()
					if d < 4.0:
						v -= (4.0 - d) * 1.1 * (0.3 + 0.7 * k)
			v += BotMind.chance(p.slot, tick, hash(q)) * (0.6 + 3.5 * (1.0 - k))
			if v > best_v:
				best_v = v
				best = s
	return best


# ============================================================================
# Hot Potato
# ============================================================================

static func _potato(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	var h := g._player(g.mg.it)
	if h == null or h.out:
		return _go(g, p, g.spawns[p.slot % g.spawns.size()] - Vector3.UP * 0.6, 1.0, false)
	return _chase(g, p, m, pl, nav, tick) if h == p else _flee(g, p, m, pl, nav, tick, h)


## It's got the bomb: after whoever it can catch.
static func _chase(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "chase"
	var k := _k(p)
	var me := p.global_position
	if not _sees(pl, p, "it's me", tick, 0.8):
		return BotWalk._out(m, m.stick, InputFrame.RUN)
	var can := func(q: MapPlayer) -> bool: return q != p and not q.out and not (q.slot == g.mg.passed_from and g.mg.pass_back > 0.25)
	if pl.foe == null or tick >= pl.foe_until or not is_instance_valid(pl.foe) or not can.call(pl.foe):
		pl.foe = null
		var best := INF
		for q in g._alive():
			if not can.call(q):
				continue
			var to := _flat(me, q.global_position)
			var v := to.length() + absf(q.global_position.y - me.y) * 1.5 + _speed(q).dot(to.normalized()) * 0.25 * k + 2.0 * BotMind.chance(p.slot, tick, q.slot + 17)
			if v < best:
				best = v
				pl.foe = q
		pl.foe_until = tick + (20 if g.mg.fuse < 4.0 else 40)
	if pl.foe == null:
		return Vector3.ZERO
	var q := pl.foe
	var to := _flat(me, q.global_position)
	var far := to.length()
	var dy := q.global_position.y - me.y
	if far > 4.5 or absf(dy) > 2.0:
		return _go(g, p, BotWalk.feet(q) + Vector3(_speed(q).x, 0.0, _speed(q).y) * minf(far / RUN, 0.5) * k, 0.3, true)
	var aim := to + _speed(q) * clampf(far / RUN, 0.05, 0.4) * k + _aim_off(p, pl, far, tick)
	if not p.grounded():
		return BotWalk._out(m, aim.limit_length(1.0), _holding(p, pl, tick) | InputFrame.RUN, 0.7)
	if dy > 0.9 and far < 2.6 and not q.grounded() and tick >= pl.wait:  # (they've hopped up: up after them)
		pl.wait = tick + 30
		return _steer(g, p, m, pl, aim.normalized(), _jump(p, pl, tick, 20) | InputFrame.RUN, 0.8)
	return _steer(g, p, m, pl, aim.normalized(), InputFrame.RUN, 0.7)


## Somebody else has it: well away from them, where there's room to run on, and over them if they get too near.
static func _flee(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int, h: MapPlayer) -> Vector3:
	m.doing = "flee"
	var k := _k(p)
	var me := p.global_position
	var to := _flat(me, h.global_position)
	var far := to.length()
	var coming := far < 3.5 + 5.0 * k or (g.mg.fuse < 3.0 and far < 9.0)
	if not coming or not _sees(pl, p, ["bomb", h.slot], tick, 0.8):
		pl.foe = null
		if not p.grounded():
			return _fly(g, p, m, pl, tick)
		if tick >= pl.to_until or pl.to == null:  # (about, not too near anyone)
			pl.to_until = tick + 90 + BotMind.pick(p.slot, tick, 120, 18)
			pl.to = _roomy(g, p, nav, tick, h)
		return _go(g, p, pl.to, 1.0, far < 9.0)
	if not p.grounded():
		return BotWalk._out(m, (-to.normalized() if pl.leap == null else _flat(me, pl.leap).limit_length(1.0)), _holding(p, pl, tick) | InputFrame.RUN
			| (_jump(p, pl, tick, 40) if far < 1.5 and absf(h.global_position.y - me.y) < 1.4 and p.velocity.y < 0.0 and p.jumps_used < p.max_jumps() and k > 0.5 else 0), 0.6)
	if far < 2.0 and (_speed(h) - _speed(p)).dot(-to) > 0.0 and tick >= pl.wait and k > 0.25 and absf(h.global_position.y - me.y) < 1.5:
		# (nearly got it: over their head, and off the other way)
		pl.wait = tick + 60 + (9 - p.bot_skill) * 12
		var past := me - Vector3(0.0, FEET, 0.0) + Vector3(to.x, 0.0, to.y).normalized() * (far + 2.6)
		if _floor(g, past + Vector3.UP) > me.y - FEET - 2.5 and BotMind.chance(p.slot, tick, 19) < 0.5 + 0.3 * k:
			pl.leap = past
			return BotWalk._out(m, to.normalized(), _jump(p, pl, tick, 40) | InputFrame.RUN, 0.9)
		return _steer(g, p, m, pl, -to.normalized(), _jump(p, pl, tick, 40) | InputFrame.RUN, 0.9)
	# whichever way leaves it with the most room
	if tick >= pl.look_at:
		pl.look_at = tick + 8 + (9 - p.bot_skill) * 2
		var at := BotWalk.feet(p)
		var best_v := -INF
		for n in 12:
			var way := Vector2(1.0, 0.0).rotated(n * TAU / 12.0)
			var run := 0.0
			for step in range(1, 5):
				if not _ok(g, at + Vector3(way.x, 0.0, way.y) * (run + 0.01), way, 1.5):
					break
				run += 1.5
			var end := me + Vector3(way.x, 0.0, way.y) * run
			var v := _flat(h.global_position + Vector3(_speed(h).x, 0.0, _speed(h).y) * 0.3, end).length() + run * 0.5 * k - maxf(way.dot(to.normalized()), 0.0) * (9.0 - far) * 0.9
			v += way.dot(_speed(p).normalized()) * 0.6
			v -= _flat(end, g._middle()).length() * 0.12 * k
			if v > best_v:
				best_v = v
				m.look_dir = way
	return _steer(g, p, m, pl, m.look_dir, InputFrame.RUN, 0.6)


## Somewhere with room round it, away from `h` and the others.
static func _roomy(g: MapGame, p: MapPlayer, nav: MapNav, tick: int, h: MapPlayer) -> Vector3:
	var best := BotWalk.feet(p)
	var best_v := -INF
	for n in 8:
		var s := g.spawns[n % g.spawns.size()].lerp(g._middle(), 0.15 + 0.5 * BotMind.chance(p.slot, tick, n + 40))
		var id := nav.under(s)
		if id < 0:
			continue
		var v := minf(_flat(h.global_position, s).length(), 14.0) - _flat(p.global_position, s).length() * 0.5
		for q in g._alive():
			if q != p and q != h:
				v += minf(_flat(q.global_position, s).length(), 5.0) * 0.4
		if v > best_v:
			best_v = v
			best = nav.spot(id)
	return best


# ============================================================================
# The Floor is Lava
# ============================================================================

static func _climb(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "climb"
	var k := _k(p)
	var at := BotWalk.feet(p)
	var gap := at.y - g.lava_y
	if not p.grounded():
		return _fly(g, p, m, pl, tick)
	# a breather between ledges: a pro hardly any; nobody, with the lava at their heels
	if tick < pl.wait and gap > 4.0 + (9 - p.bot_skill) * 0.25:
		return BotWalk._out(m, Vector2.ZERO, 0)
	if pl.to == null or tick >= pl.to_until or (pl.to as Vector3).y < at.y + 0.4:
		pl.to = _next_ledge(g, p, at, tick)
		pl.to_until = tick + 80
		pl.look_at = tick
	if pl.to == null:  # (nothing in reach: up the slope, to where the rock can be climbed)
		var best := Vector3.INF
		var best_v := INF
		for f: Array in _ways_up(g, nav):
			var s: Vector3 = f[0]
			var v := _flat(at, s).length() + absf(s.y - at.y) * 0.8 - float(f[1]) * 0.3 + 3.0 * BotMind.chance(p.slot, tick / 400, hash(Vector2(s.x, s.z)))
			if v < best_v and s.y > at.y - 1.5:
				best_v = v
				best = s
		if m.shuts > 1:
			BotWalk.forget(m)
			pl.wait = 0
			return _steer(g, p, m, pl, Vector2(1.0, 0.0).rotated(tick * 0.13 + p.slot), _jump(p, pl, tick, 40) | InputFrame.RUN)
		if best == Vector3.INF:  # (not worked out yet: toward the middle)
			return _steer(g, p, m, pl, _flat(at, g._middle()).normalized(), InputFrame.RUN | (_jump(p, pl, tick, 30) if p.walled() else 0))
		return _go(g, p, best, 0.4, true)
	var goal: Vector3 = pl.to
	var to := _flat(at, goal)
	var roof := _roof(g, at, goal.y)
	if roof >= 0:
		return _steer(g, p, m, pl, _out_from(g, roof, at), InputFrame.RUN)
	if to.length() < 3.3:
		if tick - pl.look_at > 200:
			pl.to = null
		pl.leap = goal
		pl.wait = tick + 8 + int(pow(1.0 - k, 1.5) * 60.0) + BotMind.pick(p.slot, tick, 4 + (9 - p.bot_skill) * 7, 20)
		if gap > 4.0 and BotMind.chance(p.slot, tick, 21) < 0.16 * (1.0 - k):  # (a bad jump)
			pl.leap = goal + Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, TAU * BotMind.chance(p.slot, tick, 22)) * 2.2
		return BotWalk._out(m, to.limit_length(1.0) * (0.35 if goal.y - at.y > HIGH and to.length() < 1.5 else 1.0), _jump(p, pl, tick, 40) | InputFrame.RUN, 0.9)
	return _steer(g, p, m, pl, to.normalized(), InputFrame.RUN)


## Ground that something higher can be jumped onto from: [where, how high that is].
static func _ways_up(g: MapGame, nav: MapNav) -> Array:
	if _foot_n >= 0 or not nav.ready:
		return _foot
	_foot_n = g.blocks.rects.size()
	for r: Dictionary in g.blocks.rects:
		var kind := str(r.kind)
		if kind in ["glass", "removed", "bounce"] or (kind == "solid" and mini(int(r.w), int(r.d)) < 2):
			continue
		for z in range(int(r.z) - 1, int(r.z) + int(r.d) + 1):
			for x in range(int(r.x) - 1, int(r.x) + int(r.w) + 1):
				var id := nav.id_of(Vector2i(x, z))
				if id < 0 or not nav.open(id) or nav.kind(id) != MapNav.LAND:
					continue
				var s := nav.spot(id)
				var rise := float(r.y1) - s.y
				if rise > 0.6 and rise < HIGHER - 0.3 and s.y > g._floor_y() + 1.0:
					_foot.append([s, float(r.y1)])
	return _foot


## The next ledge up within a jump (or two): the nearest place on it to come down.
static func _next_ledge(g: MapGame, p: MapPlayer, at: Vector3, tick: int) -> Variant:
	var best: Variant = null
	var best_v := INF
	var rects := g.blocks.rects
	for i in range(rects.size() - 1, -1, -1):
		var r: Dictionary = rects[i]
		var kind := str(r.kind)
		if kind in ["glass", "removed", "bounce"] or (kind == "solid" and mini(int(r.w), int(r.d)) < 2):
			continue  # (the tower's walls aren't a way up)
		var rise := float(r.y1) - at.y
		if rise < 0.6 or rise > HIGHER - 0.1:
			continue
		var x0 := int(r.x) * CELL + 0.7
		var x1 := (int(r.x) + int(r.w)) * CELL - 0.7
		var z0 := int(r.z) * CELL + 0.7
		var z1 := (int(r.z) + int(r.d)) * CELL - 0.7
		var s := Vector3(clampf(at.x, x0, x1), float(r.y1), clampf(at.z + (p.slot % 3 - 1) * 0.6, z0, z1))
		if kind == "crumble" and (not g.blocks.solid_at(i, s) or float(((r.cells as Dictionary).get(Vector2i(floori(s.x / CELL), floori(s.z / CELL)), {"t": -1.0}) as Dictionary).t) >= 0.0):
			continue
		if _floor(g, s + Vector3.UP * 0.2) > s.y + 0.1:
			continue
		var flat := _flat(at, s).length()
		if flat > 11.0:
			continue
		var worth := flat - rise * 0.9 + (1.2 if kind == "crumble" else 0.0)
		if kind != "ledge" and flat < 0.5:
			worth += 2.5  # (right over it, and no way up through it)
		worth += BotMind.chance(p.slot, tick, i) * (0.4 + 2.5 * (1.0 - _k(p)))
		if worth < best_v:
			best_v = worth
			best = s
	return best


# ============================================================================
# Last One Standing
# ============================================================================

static func _survive(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "survive"
	var k := _k(p)
	var at := BotWalk.feet(p)
	var me := p.global_position
	var flood := false
	var away := Vector2.ZERO
	var jump := 0
	var bad: Array = []   # [x, z, how far to keep, in how long]
	for h: Dictionary in g.hazards:
		var warn := float(h.warn)
		match int(h.kind):
			MapGame.STRIKE, MapGame.BOLT:
				if h.has("z"):
					var keep := float(h.half) + 0.75
					if warn < 1.25:
						bad.append([float(h.x), float(h.z), keep, warn])
					var off := Vector2(me.x - float(h.x), me.z - float(h.z))
					if off.length() < keep and warn < 1.2 and _sees(pl, p, [1, h.x, h.z], tick):
						away += (off.normalized() if off.length() > 0.05 else Vector2(1.0, 0.0).rotated(p.slot)) * (1.6 - minf(warn, 1.2))
				elif absf(me.x - float(h.x)) < float(h.half) + 0.8 and _sees(pl, p, [1, h.x], tick):
					away.x += 1.0 if me.x >= float(h.x) else -1.0
			MapGame.BOULDER:
				if h.has("dx"):
					var dir := Vector2(float(h.dx), float(h.dz))
					var rel := Vector2(me.x - float(h.x), me.z - float(h.z))
					var along := rel.dot(dir)
					var side := rel.cross(dir)
					var r := float(h.r)
					var fast := Minigame.BOULDER_SPEED * MapGame.PX
					if along < -r or absf(side) > r + 0.8:
						continue
					var eta := (along - r) / fast + warn
					if eta < 1.6 and _sees(pl, p, [2, h.dx, h.dz], tick):
						var out := Vector2(-dir.y, dir.x) * (-1.0 if side > 0.0 else 1.0)
						if eta < 0.36 and absf(side) < r + 0.35 and eta > 0.05:
							jump = 40  # (no time to get out of its way: over it)
						else:
							away += out * 1.5
				else:
					var ahead := (me.x - float(h.x)) * float(h.dir)
					var eta := (ahead - float(h.r)) / (Minigame.BOULDER_SPEED * MapGame.PX)
					if warn <= 0.0 and ahead > 0.0 and eta < 0.3 and eta > 0.03 and at.y < g._floor_y() + 1.2 and _sees(pl, p, [2, h.dir], tick, 0.5):
						jump = 40
			MapGame.LASER:
				var y := float(h.y)
				if at.y < y + 0.3 and at.y > y - 1.3 and warn > 0.0 and _sees(pl, p, [3, y], tick):
					# a full jump clears it if it goes off at the right moment
					var when := 0.16 + (1.0 - k) * 0.16 * (BotMind.chance(p.slot, int(y * 50.0), 23) - 0.3)
					if warn < when + 0.08:
						jump = 40
			MapGame.FLOOD:
				if _sees(pl, p, "flood", tick):
					flood = true
	if not p.grounded():
		if pl.leap != null and not flood:
			pl.leap = null
		var buttons := _holding(p, pl, tick)
		if flood and pl.leap != null:
			return _fly(g, p, m, pl, tick)
		return BotWalk._out(m, away.limit_length(1.0) if away != Vector2.ZERO else Vector2.ZERO, buttons | InputFrame.RUN, 0.6)
	if jump > 0 and not p.input.is_held(InputFrame.JUMP):
		return _steer(g, p, m, pl, away.limit_length(1.0), _jump(p, pl, tick, jump) | InputFrame.RUN, 0.8)
	if away != Vector2.ZERO:  # (out of it; not into the next one)
		var way := away.normalized()
		for a in SWING:
			var t := me + Vector3(way.rotated(a).x, 0.0, way.rotated(a).y) * 2.2
			var clear := true
			for b: Array in bad:
				if Vector2(t.x - float(b[0]), t.z - float(b[1])).length() < float(b[2]) and a != 0.0:
					clear = false
			if clear and _ok(g, at, way.rotated(a), 1.6):
				way = way.rotated(a)
				break
		return _steer(g, p, m, pl, way, InputFrame.RUN, 0.9)
	if flood:
		var top := g._floor_y() + 2.6 * g.blocks.TILE
		if at.y > top + 0.3:
			return BotWalk._out(m, Vector2.ZERO, 0)
		var up: Variant = _dry_ground(g, p, nav, top)
		if up is Vector3:
			return _reach(g, p, m, pl, nav, tick, up)
	# otherwise somewhere with room to get away in any direction, and near high ground for the flood
	if pl.to == null or tick >= pl.to_until:
		pl.to_until = tick + 240 + BotMind.pick(p.slot, tick, 240, 24)
		pl.to = _roomy(g, p, nav, tick, p)
		if k > 0.5:
			var dry: Variant = _dry_ground(g, p, nav, g._floor_y() + 2.6 * g.blocks.TILE)
			if dry is Vector3:
				pl.to = (pl.to as Vector3).lerp(dry, 0.45)
				var id := nav.under(pl.to)
				pl.to = nav.spot(id) if id >= 0 else pl.to
	return _go(g, p, pl.to, 1.2, false)


## The nearest ground the flood won't reach.
static func _dry_ground(g: MapGame, p: MapPlayer, nav: MapNav, top: float) -> Variant:
	if g._high.is_empty() and g.open:
		g._bot_spot_high(p)  # (MapGame._high: where that is)
	var me := p.global_position
	var best: Variant = null
	var best_d := INF
	for s in g._high:
		var id := nav.id_of(nav.md.cell_of(s))
		if not nav.open(id):
			continue
		var d := _flat(me, s).length() + 2.0 * float((int(s.x) * 7 + int(s.z) * 3 + p.slot) % 3)
		if d < best_d:
			best_d = d
			best = nav.spot(id)
	if best == null:
		for i in g.blocks.rects.size():
			var r: Dictionary = g.blocks.rects[i]
			if str(r.kind) in ["solid", "ledge", "crumble", "bounce"] and float(r.y1) > top:
				var s := Vector3((int(r.x) + int(r.w) * 0.5) * CELL, float(r.y1), clampf(me.z, (int(r.z) + 0.5) * CELL, (int(r.z) + int(r.d) - 0.5) * CELL))
				var d := _flat(me, s).length() + (s.y - me.y) * 0.5
				if d < best_d:
					best_d = d
					best = s
	return best


# ============================================================================
# Dodgeball
# ============================================================================

static func _dodgeball(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "dodgeball"
	var k := _k(p)
	var me := p.global_position
	var mine := g._held_by(p.slot)
	# one on its way at it: catch it, if it's good; or out of the way
	for b: Dictionary in g.balls:
		if not bool(b.live) or int(b.thrower) == p.slot or p.invuln > 0.2:
			continue
		var rel := _flat(b.at, me)
		var v := Vector2((b.vel as Vector3).x, (b.vel as Vector3).z)
		if v.length() < 3.0:
			continue
		var t := rel.dot(v) / v.length_squared()
		if t < 0.0 or t > 0.6 or (rel - v * t).length() > MapGame.BALL_HIT + 0.5:
			continue
		if not _sees(pl, p, [1, g.balls.find(b), b.thrower], tick, 0.55):
			continue
		if mine.is_empty() and BotMind.chance(p.slot, tick / 30, 25) < k * k * 0.75:
			m.doing = "catch"
			return BotWalk._out(m, Vector2.ZERO, InputFrame.GRAB if t < 0.3 or p.input.is_held(InputFrame.GRAB) else 0, 0.8)
		m.doing = "dodge"
		var miss := rel - v * t
		var out := miss.normalized() if miss.length() > 0.1 else Vector2(-v.y, v.x).normalized() * pl.side
		if t < 0.28 and p.grounded() and not p.input.is_held(InputFrame.JUMP):
			return _steer(g, p, m, pl, out, _jump(p, pl, tick, 24) | InputFrame.RUN, 0.9)
		return _steer(g, p, m, pl, out, InputFrame.RUN, 0.9)
	if not mine.is_empty():
		return _throws(g, p, m, pl, nav, tick)
	# a ball of its own: the nearest nobody else is going to get
	var best := INF
	var at := Vector3.INF
	pl.ball = -1
	for i in g.balls.size():
		var b: Dictionary = g.balls[i]
		if int(b.holder) >= 0 or bool(b.live):
			continue
		var d := me.distance_to(b.at)
		for q: MapPlayer in g.map.players:
			if q != p and not q.out and g._held_by(q.slot).is_empty() and q.global_position.distance_to(b.at) < d - 0.3:
				d += 5.0
		if d < best:
			best = d
			at = b.at
			pl.ball = i
	if pl.ball >= 0 and best < 30.0:
		if me.distance_to(at) < MapGame.PICK_REACH * 0.92:
			if not p.input.is_held(InputFrame.GRAB) and tick >= pl.wait:
				pl.wait = tick + 6
				return BotWalk._out(m, _flat(me, at).limit_length(1.0) * 0.5, InputFrame.GRAB, 0.8)
			return BotWalk._out(m, _flat(me, at).limit_length(0.5), 0, 0.8)
		if _flat(me, at).length() < 2.5 and absf(at.y - me.y) < 1.2 and p.grounded():
			return _steer(g, p, m, pl, _flat(me, at).normalized(), InputFrame.RUN, 0.7)
		return _go(g, p, at - Vector3.UP * MapGame.BALL_R, 0.5, true)
	# nothing to throw: well away from whoever has
	var near: MapPlayer = null
	for b: Dictionary in g.balls:
		var h := g._player(int(b.holder))
		if h != null and _fair(g, p, h) and (near == null or h.global_position.distance_to(me) < near.global_position.distance_to(me)):
			near = h
	if near != null and near.global_position.distance_to(me) < 9.0:
		m.doing = "keep off"
		var to := _flat(me, near.global_position)
		return _steer(g, p, m, pl, (-to.normalized() * clampf(9.0 - to.length(), 0.2, 1.0) + Vector2(-to.y, to.x).normalized() * pl.side * 0.8).limit_length(1.0), InputFrame.RUN if to.length() < 7.0 else 0)
	return _go(g, p, g.spawns[p.slot % g.spawns.size()] - Vector3.UP * 0.6, 1.5, false)


## With a ball: near enough to someone that it gets there, turned to where they'll be, and away with it.
static func _throws(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "throw"
	var k := _k(p)
	var me := p.global_position
	var foe := _rival(g, p, pl, tick)
	if foe == null:
		return Vector3.ZERO
	var to := _flat(me, foe.global_position)
	var far := to.length()
	var lead := to + _speed(foe) * (far / MapGame.THROW_SPEED) * (0.2 + 0.8 * k) + _aim_off(p, pl, far, tick) * 0.7
	var dir := lead.normalized()
	var facing := dir.dot(Vector2(p.face_dir.x, p.face_dir.z).normalized())
	if not p.grounded():  # (up and over at them: it carries further from up there)
		if p.velocity.y < 7.0 and far < 7.4 and facing > 0.97 and not p.input.is_held(InputFrame.GRAB):
			return BotWalk._out(m, dir, InputFrame.GRAB, 0.9)
		return BotWalk._out(m, dir, _holding(p, pl, tick) | InputFrame.RUN, 0.9)
	var dy := foe.global_position.y - me.y
	var reach := 3.4 + 0.9 * k - maxf(dy, 0.0) * 1.2
	if foe.invuln > 0.25 or absf(dy) > 3.0:
		return _go(g, p, BotWalk.feet(foe), 3.0, true)
	if far < reach and tick >= pl.wait and _in_sight(g, me + Vector3.UP * 0.2, foe.global_position):
		if facing > 0.965 or (k < 0.3 and facing > 0.8):
			if not p.input.is_held(InputFrame.GRAB):
				pl.wait = tick + 20 + (9 - p.bot_skill) * 6
				return BotWalk._out(m, dir, InputFrame.GRAB, 0.95)
			return BotWalk._out(m, dir, 0, 0.95)
		return BotWalk._out(m, dir, 0, 0.95)
	if far < 7.0 and far > 4.0 and k > 0.6 and tick >= pl.wait and facing > 0.9 and absf(dy) < 1.5 and BotMind.chance(p.slot, tick, 26) < 0.05:
		pl.wait = tick + 40
		return BotWalk._out(m, dir, _jump(p, pl, tick, 20) | InputFrame.RUN, 0.9)
	if far < 6.0 and absf(dy) < 1.2:
		return _steer(g, p, m, pl, (dir + Vector2(-dir.y, dir.x) * pl.side * 0.35).limit_length(1.0), InputFrame.RUN)
	return _go(g, p, BotWalk.feet(foe), 2.0, true)


# ============================================================================
# Rugby
# ============================================================================

static func _rugby(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	if g.balls.is_empty() or g.hills.size() < 2:
		return Vector3.ZERO
	var k := _k(p)
	var me := p.global_position
	var b: Dictionary = g.balls[0]
	var team := Minigame.team_of(p.slot)
	var theirs := g.hills[1 - g._red_zone()] if team == 0 else g.hills[g._red_zone()]
	var ours := g.hills[g._red_zone()] if team == 0 else g.hills[1 - g._red_zone()]
	var has := g._player(int(b.holder))
	if has == p:
		return _carry(g, p, m, pl, nav, tick, theirs, team)
	# who does what: on our side, by how near they are to the ball
	var ball: Vector3 = b.at
	var nearer := 0
	for q in g._alive():
		if q != p and Minigame.team_of(q.slot) == team and q != has and q.global_position.distance_to(ball) < me.distance_to(ball) - 0.2:
			nearer += 1
	if has == null:
		if nearer <= 3:
			pl.role = "ball"
			m.doing = "to the ball"
			var crowd := false
			for o in g._alive():
				crowd = crowd or (Minigame.team_of(o.slot) != team and o.global_position.distance_to(ball) < 3.5)
			if crowd and p.grounded() and me.distance_to(ball) < 2.6 and tick >= pl.wait and not p.input.is_held(InputFrame.JUMP) and k > 0.2:
				pl.wait = tick + 20 + (9 - p.bot_skill) * 6  # (picked up in passing, in the air: whoever has it on the ground there is touched at once)
				return BotWalk._out(m, _flat(me, ball).normalized(), _jump(p, pl, tick, 9) | InputFrame.RUN, 0.9)
			var land := ball + Vector3((b.vel as Vector3).x, 0.0, (b.vel as Vector3).z) * 0.25 * k
			if me.distance_to(ball) < MapGame.PICK_REACH * 0.92 and p.invuln <= 0.0:
				return BotWalk._out(m, _flat(me, ball).normalized(), InputFrame.RUN | _holding(p, pl, tick) | (InputFrame.GRAB if not p.input.is_held(InputFrame.GRAB) and tick % (2 + (9 - p.bot_skill)) == 0 else 0), 0.8)
			if _flat(me, land).length() < 2.5 and p.grounded() and absf(ball.y - me.y) < 1.5:
				return _steer(g, p, m, pl, _flat(me, land).normalized(), InputFrame.RUN, 0.7)
			if not p.grounded() and me.distance_to(ball) < 4.0:
				return BotWalk._out(m, _flat(me, ball).limit_length(1.0), InputFrame.RUN | _holding(p, pl, tick), 0.9)
			return _go(g, p, Vector3(land.x, _floor(g, land + Vector3.UP * 0.5), land.z), 0.5, true)
		m.doing = "back up"
		return _go(g, p, _on_land(nav, ball.lerp(ours, 0.35 if nearer % 2 == 1 else 0.15) + Vector3(0.0, 0.0, (2.5 + nearer) * (1.0 if p.slot % 4 < 2 else -1.0) * 0.7)), 1.0, true)
	if Minigame.team_of(has.slot) == team:
		# up with them, a bit ahead and out to one side: somebody to pass to, and in the way of whoever's coming
		m.doing = "support"
		var chaser: MapPlayer = null
		for q in g._alive():
			if Minigame.team_of(q.slot) != team and (chaser == null or q.global_position.distance_to(has.global_position) < chaser.global_position.distance_to(has.global_position)):
				chaser = q
		if nearer == 2 and chaser != null and k > 0.4 and chaser.global_position.distance_to(has.global_position) < 5.0 and chaser.global_position.distance_to(has.global_position) > 1.2:
			return _go(g, p, chaser.global_position.lerp(has.global_position, 0.4) - Vector3.UP * FEET, 0.4, true)
		var way := theirs - has.global_position
		var on := has.global_position + way.normalized() * clampf(way.length() * [0.35, 0.6, 0.3][mini(nearer, 2)], 3.0, 11.0)
		var out := Vector3(0.0, 0.0, 2.4 * (1.0 if (p.slot / 2) % 2 == 0 else -1.0))
		return _go(g, p, _on_land(nav, on + out), 0.8, true)
	# theirs: the nearest few at them, cutting them off; the rest between them and our line
	if nearer < 4:
		m.doing = "tackle"
		pl.foe = has
		pl.foe_until = tick + 30
		if not _sees(pl, p, ["runs", has.slot], tick, 0.7):
			return BotWalk._out(m, m.stick, InputFrame.RUN)
		var to := _flat(me, has.global_position)
		var far := to.length()
		var then := has.global_position + Vector3(_speed(has).x, 0.0, _speed(has).y) * clampf(far / RUN, 0.0, 1.0) * (0.3 + 0.7 * k)
		if nearer == 1:
			then = then.lerp(ours, 0.18)
		if far < 2.6 and absf(has.global_position.y - me.y) < 1.2:
			var buttons := InputFrame.RUN
			if has.global_position.y > me.y + 0.6 and p.grounded() and tick >= pl.wait:
				pl.wait = tick + 12 + (9 - p.bot_skill) * 4
				buttons |= _jump(p, pl, tick, 16)
			return _steer(g, p, m, pl, _flat(me, then).normalized(), buttons | _holding(p, pl, tick), 0.8)
		if far < 4.0 and has.global_position.y - me.y >= 1.2:  # (they're up on something, or over its head: up after them)
			if p.grounded() and has.grounded():
				return _reach(g, p, m, pl, nav, tick, BotWalk.feet(has))
			var up := 0
			if not p.input.is_held(InputFrame.JUMP) and tick >= pl.wait and (p.grounded() or (p.jumps_used < p.max_jumps() and p.velocity.y < 2.0)):
				pl.wait = tick + 8 + (9 - p.bot_skill) * 4
				up = _jump(p, pl, tick, 40)
			return _steer(g, p, m, pl, _flat(me, then).limit_length(1.0), InputFrame.RUN | up | _holding(p, pl, tick), 0.8)
		return _go(g, p, _on_land(nav, then), 0.3, true)
	m.doing = "guard"
	return _go(g, p, _on_land(nav, ours.lerp(has.global_position, 0.3) + Vector3(0.0, 0.0, 2.0 * (1.0 if p.slot % 4 < 2 else -1.0))), 0.8, true)


## One of the other side's right by them.
static func _marked(g: MapGame, q: MapPlayer, team: int) -> bool:
	for o in g._alive():
		if Minigame.team_of(o.slot) != team and o.global_position.distance_to(q.global_position) < 1.7:
			return true
	return false


static func _on_land(nav: MapNav, at: Vector3) -> Vector3:
	var id := nav.under(at)
	if id < 0 or nav.kind(id) != MapNav.LAND:
		var c := nav.md.cell_of(at)
		for r in range(1, 7):
			for dz in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var i := nav.id_of(c + Vector2i(dx, dz))
					if maxi(absi(dx), absi(dz)) == r and i >= 0 and nav.kind(i) == MapNav.LAND:
						return nav.spot(i)
		return at
	var s := nav.spot(id)
	return Vector3(at.x, s.y, at.z) if nav.md.cell_of(at) == nav.cell(id) else s


## It has the ball: for their line, round whoever's in the way; a hop over the last one, or a pass.
static func _carry(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int, line: Vector3, team: int) -> Vector3:
	m.doing = "run with it"
	var k := _k(p)
	var me := p.global_position
	var goal := _flat(me, line)
	var near: MapPlayer = null
	for q in g._alive():
		if Minigame.team_of(q.slot) != team and (near == null or q.global_position.distance_to(me) < near.global_position.distance_to(me)):
			near = q
	if near != null and p.invuln <= 0.1:
		var to := _flat(me, near.global_position)
		var far := to.length()
		# right on it: away with the ball, up over everyone to somebody further on (as MapGame._throw picks them)
		if far < 1.6 and p.input.held & InputFrame.GRAB == 0 and BotMind.chance(p.slot, tick / 15, 27) < 0.3 and _flat(me, line).length() > MapGame.ZONE_R + 1.5 and _sees(pl, p, ["pass", near.slot], tick, 0.3):
			for q in g._alive():
				var d := q.global_position - me
				if q != p and Minigame.team_of(q.slot) == team and d.x * (1.0 if team == 0 else -1.0) > 2.0 and d.length() < 14.0 and not _marked(g, q, team):
					return BotWalk._out(m, goal.normalized(), InputFrame.GRAB | InputFrame.RUN, 0.9)
		# a touch is all it takes: over their heads, with another jump on the way down if there's someone under it
		var over := p.grounded() and far < 2.0 + 1.3 * k and tick >= pl.wait or not p.grounded() and p.velocity.y < 3.0 and far < 2.6 and p.jumps_used < p.max_jumps()
		if over and absf(near.global_position.y - me.y) < 2.2 and not p.input.is_held(InputFrame.JUMP) and _sees(pl, p, ["tackler", near.slot], tick, 0.5):
			pl.wait = tick + 10 + (9 - p.bot_skill) * 5
			return BotWalk._out(m, goal.normalized(), _jump(p, pl, tick, 40) | InputFrame.RUN, 0.9) if not p.grounded() else _steer(g, p, m, pl, goal.normalized(), _jump(p, pl, tick, 40) | InputFrame.RUN, 0.9)
		var ahead := to.normalized().dot(goal.normalized()) > -0.2
		if far < 2.9 and ahead and _sees(pl, p, ["tackler", near.slot], tick, 0.6):
			var side := Vector2(-goal.y, goal.x).normalized()
			side *= -1.0 if side.dot(to) > 0.0 else 1.0
			return _steer(g, p, m, pl, (goal.normalized() + side * clampf(3.0 - far, 0.2, 1.1)).normalized(), InputFrame.RUN | _holding(p, pl, tick), 0.8)
	if not p.grounded():
		return BotWalk._out(m, goal.normalized(), _holding(p, pl, tick) | InputFrame.RUN, 0.6)
	return _go(g, p, _on_land(nav, line), 0.5, true)


# ============================================================================
# Gladiator Waves
# ============================================================================

static func _waves(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "waves"
	var k := _k(p)
	var me := p.global_position
	var at := BotWalk.feet(p)
	# who's whose: the nearest that nobody nearer is seeing to
	var foe: MapEnemies.Foe = null
	var best := INF
	for f: MapEnemies.Foe in g.wave_left:
		if not f.alive:
			continue
		var d := me.distance_to(f.at)
		if BotPal.taken(p, BotBrain._map_bots, f, tick, d):
			d += 7.0
		if d < best:
			best = d
			foe = f
	if foe == null:
		pl.leap = null
		if not p.grounded():
			return BotWalk._out(m, Vector2.ZERO, 0)
		return _go(g, p, _on_land(nav, g._middle() + Vector3(2.5, 0.0, 0.0).rotated(Vector3.UP, p.slot * 1.7)), 0.8, false)
	m.doing = "%s %d" % [foe.type, foe.state]
	BotPal.takes(m, foe, tick, me.distance_to(foe.at))
	var to := _flat(me, foe.at)
	var far := to.length()
	var dir := to.normalized()
	if not p.grounded():
		if pl.how == "slam":
			return _slam(g, p, m, pl, tick, 1.0)
		if pl.leap == null:
			return BotWalk._out(m, Vector2.ZERO, _holding(p, pl, tick), 0.5)
		var top := foe.at.y + foe.tall
		var fall := maxf(at.y - top, 0.0)
		var t := (p.velocity.y + sqrt(maxf(p.velocity.y * p.velocity.y + 72.0 * fall, 0.0))) / 36.0
		var aim := to + Vector2(foe.dir.x, foe.dir.z) * foe.speed * minf(t, 0.5) * k + _aim_off(p, pl, far, tick)
		if (not foe.stompable or foe.state != MapEnemies.State.NORMAL) and far < foe.reach + 1.2:  # (spikes: not down on that)
			aim = -to
		return BotWalk._out(m, ((aim - _speed(p) * 0.1) / 0.6).limit_length(1.0), _holding(p, pl, tick) | InputFrame.RUN, 0.8)
	# a ground pound shakes the ground round it, and nothing on its feet stands up to that: the best there is, with any
	# number of them coming
	var shock := MapEnemies.POUND_SHOCK
	var near := 0        # how many of them one here would get...
	var close := INF     # ...and how near the nearest is
	var from := Vector2.ZERO
	for f: MapEnemies.Foe in g.wave_left:
		if f.alive and not f.bubbled and absf(f.at.y - at.y) < 1.6:
			var d := _flat(f.at, me)
			var gap := d.length() - f.reach
			if gap < shock - 0.1:
				near += int(f.on_floor)
			if gap < 2.6:
				from += d.normalized() * (2.6 - gap)
			close = minf(close, gap)
	var w := MapWeapons.weapon_of(p)
	var ready := tick >= pl.wait and not p.input.is_held(InputFrame.JUMP)
	if ready and k > 0.2 and foe.on_floor and near > 0 and absf(foe.at.y - at.y) < 1.2 and (close > 0.35 or near > 1):
		pl.wait = tick + 34 + (9 - p.bot_skill) * 12
		pl.how = "slam"
		pl.leap = at + Vector3(dir.x, 0.0, dir.y) * clampf(far - foe.reach - 0.9, -0.3, 1.2)
		return BotWalk._out(m, dir * 0.6 if far - foe.reach > 1.3 else Vector2.ZERO, _jump(p, pl, tick, 8) | InputFrame.RUN, 0.8)
	# the others coming at it: out of their way
	if close < 0.9 + 0.5 * k and p.spin_t <= 0.0 and _sees(pl, p, "close", tick, 0.5):
		if p.spin_cd <= 0.0 and (w == "" or w == "cutlass") and close < 0.8 and not p.input.is_held(InputFrame.SPIN):
			return _steer(g, p, m, pl, from.normalized(), InputFrame.SPIN | InputFrame.RUN, 0.8)
		return _steer(g, p, m, pl, from.normalized(), InputFrame.RUN, 0.9)
	if w != "" and w != "cutlass" and far < 7.0 and far > 1.5 and ready and _in_sight(g, me + Vector3.UP * 0.25, foe.at + Vector3.UP * foe.tall * 0.5):
		if dir.dot(Vector2(p.face_dir.x, p.face_dir.z).normalized()) > 0.8 and not p.input.is_held(InputFrame.SPIN):
			pl.wait = tick + 12 + (9 - p.bot_skill) * 6
			return BotWalk._out(m, dir * 0.4, InputFrame.SPIN, 0.9)
		return BotWalk._out(m, dir * 0.5, 0, 0.9)
	if ready and foe.stompable and foe.state == MapEnemies.State.NORMAL and (k <= 0.2 or not foe.on_floor) and far < 2.4 + 1.4 * k and far > foe.reach + 0.5 and absf(foe.at.y - at.y) < 2.4:
		pl.wait = tick + 24 + (9 - p.bot_skill) * 8
		pl.leap = foe.at
		pl.how = "stomp"
		return _steer(g, p, m, pl, dir, _jump(p, pl, tick, 30) | InputFrame.RUN, 0.8)
	if ready and foe.spin_kills and foe.state == MapEnemies.State.NORMAL and far < foe.reach + 1.15 and absf(foe.at.y - at.y) < 1.2 and p.spin_cd <= 0.0 and (w == "" or w == "cutlass") and not p.input.is_held(InputFrame.SPIN):
		pl.wait = tick + 8 + (9 - p.bot_skill) * 6
		return _steer(g, p, m, pl, dir, InputFrame.SPIN, 0.8)
	if far < 3.5 and absf(foe.at.y - at.y) < 1.2:
		if tick < pl.wait and far < foe.reach + 2.2:  # (not ready yet: round it, at arm's length)
			return _steer(g, p, m, pl, (-dir * (foe.reach + 2.2 - far) + Vector2(-dir.y, dir.x) * pl.side).limit_length(1.0), InputFrame.RUN, 0.7)
		return _steer(g, p, m, pl, (to + _aim_off(p, pl, far, tick)).normalized(), InputFrame.RUN, 0.6)
	return _go(g, p, foe.at, foe.reach + 0.8, true)


# ============================================================================
# Laser Tag
# ============================================================================

static func _laser(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "laser tag"
	var dodge := _dodge(g, p, m, pl, tick)
	if dodge != NOTHING:
		return dodge
	var k := _k(p)
	var me := p.global_position
	# whoever's the best shot just now: near, in front of it, in sight, and not only just tagged
	if pl.foe == null or tick >= pl.foe_until or not _fair(g, p, pl.foe) or pl.foe.invuln > 0.35:
		pl.foe = null
		var best := INF
		for q in g._alive():
			if not _fair(g, p, q):
				continue
			var to := _flat(me, q.global_position)
			var v := to.length() + absf(q.global_position.y - me.y) * 1.5 + 2.5 * _after(g, p, q, tick) * (2.0 if _is_person(g, q) else 1.0) + q.invuln * 7.0
			v -= 2.5 * k * to.normalized().dot(Vector2(p.face_dir.x, p.face_dir.z).normalized())
			if to.length() < 12.0 and not _in_sight(g, me + Vector3.UP * 0.25, q.global_position + Vector3.UP * 0.2):
				v += 6.0
			v += 4.0 * (1.0 - k) * BotMind.chance(p.slot, tick, q.slot + 31)
			if v < best:
				best = v
				pl.foe = q
		pl.foe_until = tick + 24 + (9 - p.bot_skill) * 5
	var foe := pl.foe
	if foe == null:
		return _go(g, p, g._middle() - Vector3.UP * 0.6, 2.0, false)
	var flat := _flat(me, foe.global_position)
	var far := flat.length()
	var up := foe.global_position.y - me.y
	if far > 10.0 or absf(up) > 3.5 or (far > 3.0 and not _in_sight(g, me + Vector3.UP * 0.25, foe.global_position + Vector3.UP * 0.2)):
		return _go(g, p, BotWalk.feet(foe), 1.2, true)
	# the stick's the way it aims: at where they'll be, and a step aside only while the Blaster's recharging
	var aim := (flat + _speed(foe) * (far / 24.0 + 0.03) * k + _aim_off(p, pl, far, tick) * 1.3).normalized()
	var facing := aim.dot(Vector2(p.face_dir.x, p.face_dir.z).normalized())
	if tick >= pl.wait and not p.input.is_held(InputFrame.SPIN) and facing > 0.55 and (foe.invuln < far / 24.0 + 0.1 or k > 0.6):  # (the Blaster does the last bit of aiming)
		pl.wait = tick + 12 + (9 - p.bot_skill) * 5 + BotMind.pick(p.slot, tick, 2 + (9 - p.bot_skill) * 4, 12)
		return BotWalk._out(m, aim, InputFrame.SPIN | InputFrame.RUN | _holding(p, pl, tick), 0.9)
	var buttons := InputFrame.RUN | _holding(p, pl, tick)
	if pl.wait - tick < 7 or far > 6.0:
		return _steer(g, p, m, pl, aim, buttons, 0.9)
	if p.grounded() and (BotMind.chance(p.slot, tick, 13) < 0.02 * k or (up > 1.0 and far < 5.0 and k > 0.3)):  # (hard to hit; or up to their level)
		buttons |= _jump(p, pl, tick, 16)
	return _steer(g, p, m, pl, (aim * clampf((far - 4.5) * 0.5, -0.4, 1.0) + Vector2(-aim.y, aim.x) * pl.side * (0.4 + 0.5 * k)).limit_length(1.0), buttons, 0.9)


# ============================================================================
# Race
# ============================================================================

static func _race(g: MapGame, p: MapPlayer, m: BotMind, pl: Plan, nav: MapNav, tick: int) -> Vector3:
	m.doing = "race"
	if p.in_water:
		pl.leap = null
	var next := g._race_next(p)
	if next == Vector3.INF:
		return Vector3.ZERO
	var at := BotWalk.feet(p)
	if not p.grounded() and pl.leap == null and not p.in_water:  # (hopped, or sprung, off something: on to the next place)
		var pad := _pad_at(g, nav, next)
		pl.leap = Vector3(next.x, pad, next.z) if pad > -INF else _on_land(nav, next)
		pl.deck = {}
	if not p.grounded() and pl.leap is Vector3:
		if p.velocity.y > 9.0 and tick > pl.least and _flat(at, pl.leap).length() < 1.8 and _flat(next, pl.leap).length() > 2.0:
			pl.leap = _on_land(nav, next)  # (sprung off a pad: on up to the next place from there)
			pl.deck = {}
		return _fly(g, p, m, pl, tick)
	var i := g._route.find(next)
	var on := _platform(g, at, 1.0)
	if on.is_empty():
		on = BotWalk._deck_under(g.map, at)
	if p.grounded() and (not on.is_empty() or not _deck_at(g, nav, next).is_empty() or _pad_at(g, nav, next) > -INF):
		# from one platform to the next, over the gap (the falling ones drop away under whoever's on them, and are gone for a bit)
		var far_most := 8.4 if p.bot_skill >= 4 else 5.4
		var to := Vector3.INF
		var deck := {}
		for k in range(maxi(i, 0), mini(maxi(i, 0) + 4, g._route.size())):
			var q := g._route[k]
			var th := _deck_at(g, nav, q)
			var pad := _pad_at(g, nav, q) if th.is_empty() else -INF
			var top := (Vector3(q.x, pad, q.z) if pad > -INF else _on_land(nav, q)) if th.is_empty() else (th.home as Vector3) + Vector3.UP * 0.4 if str(th.type) == "falling" \
				else _deck_then(th, minf(_flat(at, _deck_then(th, 0.5)).length() / 8.0, 1.0))
			if not th.is_empty() and th == on:
				continue
			if _flat(at, top).length() > far_most:
				break
			if str(th.get("type", "")) == "falling" and float(th.hold) > 0.0:
				continue  # (gone, or going)
			to = top
			deck = th if str(th.get("type", "")) == "mover" else {}
			break  # (one at a time: missing one out is slower, and riskier)
		if to != Vector3.INF:
			var way := _flat(at, to)
			if p.input.is_held(InputFrame.JUMP):
				return BotWalk._out(m, way.normalized() * 0.3, 0, 0.9)
			pl.leap = to
			var press := _jump(p, pl, tick, 40)
			pl.deck = deck
			return BotWalk._out(m, way.normalized(), press | InputFrame.RUN, 0.9)
		if not on.is_empty() and str(on.type) == "mover":  # (riding along, till there's somewhere to get off)
			return BotWalk._out(m, (_flat(at, _deck_then(on, 0.1)) * 0.8).limit_length(0.8), 0, 0.8)
		if on.is_empty():  # (not in reach: the nearest ground to it, and wait for it there)
			var th := _deck_at(g, nav, next)
			var foot := nav.under(next if th.is_empty() else _deck_then(th, 0.3) if str(th.type) == "mover" else th.home)
			if foot < 0:
				foot = nav.under(g._route[maxi(i - 1, 0)])
			if foot >= 0:
				return _go(g, p, nav.spot(foot), 0.5, true)
	# (further on along the course, when it can see its way: a shorter line)
	if tick >= pl.look_at or pl.to == null:
		pl.look_at = tick + 12
		pl.to = next
		if i >= 0 and p.grounded() and p.bot_skill >= 3:
			for k in range(mini(i + 3, g._route.size() - 1), i, -1):
				if nav.open(nav.id_of(nav.md.cell_of(g._route[k]))) and nav.straight(at, _on_land(nav, g._route[k])):
					pl.to = g._route[k]
					break
	return _go(g, p, _on_land(nav, pl.to), 0.6, true)


## How high the block is that a point on the course is on (a spring pad's, say): -INF with just the ground there.
static func _pad_at(g: MapGame, nav: MapNav, q: Vector3) -> float:
	var c := nav.md.cell_of(q)
	return _floor(g, q + Vector3.UP * 3.0) if _grid.has(c) and not nav.open(nav.id_of(c)) else -INF


## What's there instead of ground at a point on the course: a falling platform, or a moving one that comes by. {}: nothing.
static func _deck_at(g: MapGame, nav: MapNav, q: Vector3) -> Dictionary:
	if nav.open(nav.id_of(nav.md.cell_of(q))) or g.map.things == null:
		return {}
	var falls := _platform(g, q)
	if not falls.is_empty():
		return falls
	for th: Dictionary in g.map.things.movers:
		for off: Vector3 in th.path:
			for off2: Vector3 in th.path:
				var near := Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.z), Vector2(th.home.x + off.x, th.home.z + off.z), Vector2(th.home.x + off2.x, th.home.z + off2.z))
				if near.distance_to(Vector2(q.x, q.z)) < 2.2:
					return th
	return {}


## The falling platform at `at` ({}: none), its top no more than `off` above or below that.
static func _platform(g: MapGame, at: Vector3, off := INF) -> Dictionary:
	if g.map.things != null:
		for th: Dictionary in g.map.things.falls:
			if absf((th.home as Vector3).x - at.x) < maxf(float(th.entity.get("w", 3)), 0.5) * CELL * 0.5 + 0.35 \
					and absf((th.home as Vector3).z - at.z) < maxf(float(th.entity.get("d", 1)), 0.5) * CELL * 0.5 + 0.35 and absf((th.home as Vector3).y + 0.4 - at.y) < off:
				return th
	return {}
