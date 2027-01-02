class_name MapNav extends RefCounted

## The ways round an island or a 3D level, for the bots: every cell someone can stand on (or swim in), and how to get
## from each to the next - walk, drop, hop up a ledge, hop over a gap or a rock face, ride a moving platform. A bot asks
## for a path() across it and go() walks the path, a tick at a time (BotBrain.think_map).
## It's worked out a few cells a tick, from where the players are outwards, so nobody waits for it; till it gets to a
## place, bots there head straight for where they're going. It learns too: where a person walks or hops that it thought
## nobody could, it marks a way (learn()).
## Only the machine that thinks for the bots has one, and nothing in the game reads it: what they press is all that counts.

enum { LAND = 1, WATER = 2, SOLID = 4, NONE = 8 }           # what a cell is
enum { WALK = 0, UP = 1, OVER = 2, RIDE = 3 }               # how a link's crossed
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const CORNERS := [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
const STEP := 0.6            # a rise this small is just walked up
const SINGLE := 3.0          # ...one this high takes a jump, and up to...
const DOUBLE := 5.6          # ...this a double jump
const DROP := 14.0
const TALL := 1.5            # (heights count this much more than distance: round a hill, not over it)
const CELLS_A_TICK := 9
const UNKNOWN := 1.0e6
const MEND := 1500           # ticks a way that turned out blocked stays closed

var map: Node
var md: MapData
var star := AStar3D.new()
var what := PackedByteArray()
var hops := {}               # link (from * cells + to) -> UP, OVER or RIDE
var decks := {}              # a RIDE link -> its moving platform (MapThings' record)
var ready := false
var _from := Vector2i.ZERO   # worked outwards from here...
var _far := 0                # ...this many cells out by now...
var _turn := 0               # ...and this much of the way round
var _ups := PackedFloat32Array()  # a cell's four sides: how far up it is to the next (UNKNOWN: not worked out yet)
var _linked := PackedByteArray()
var _round := {}             # a person's slot -> [the cell they were in, how far out from it this has got]
static var _ring: Array[Vector2i] = []  # the cells round one, nearest first
var _n := 0
var _shut: Array = []        # [tick it opens again, from, to, its kind]
var _sea := -INF
var _ends: Array[Vector3] = []  # the level's goals: nobody waits about in one

static var _cur: MapNav = null
static var _plans := Vector2i(-1, 0)   # [the tick, paths worked out on it]


## The map's own one (made the first time a bot asks).
static func of(m: Node) -> MapNav:
	if _cur == null or _cur.map != m or not is_instance_valid(_cur.map):
		_cur = MapNav.new(m)
	return _cur


func _init(m: Node) -> void:
	map = m
	md = m.map
	_n = md.width * md.depth
	what.resize(_n)
	_linked.resize(_n)
	if _ring.is_empty():
		for z in range(-12, 13):
			for x in range(-12, 13):
				if x * x + z * z <= 150:
					_ring.append(Vector2i(x, z))
		_ring.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.length_squared() < b.length_squared())
	if m.get("open_sea") == true:
		_sea = float(m.get("_sea_y"))
	star.reserve_space(maxi(_n, 64))
	for e: Dictionary in md.entities:
		if str(e.get("type", "")).begins_with("goal"):
			_ends.append(md.cell_top(Vector2i(int(e.cell[0]), int(e.cell[1]))))
	_from = Vector2i(md.width / 2, md.depth / 2)
	if not m.players.is_empty():
		_from = md.cell_of((m.players[0] as MapPlayer).global_position)
	_ups.resize(_n * 4)
	_ups.fill(UNKNOWN)


## A bit more of it each tick.
func work(tick: int) -> void:
	while not _shut.is_empty() and int(_shut[0][0]) <= tick:
		var s: Array = _shut.pop_front()
		if star.has_point(s[1]) and star.has_point(s[2]):
			star.connect_points(s[1], s[2], false)
	if ready:
		return
	# (round the people first, wherever they've got to; then the rest of it)
	for q: MapPlayer in map.players:
		if BotBrain.is_bot(int(map._devices.get(q.slot, 0))):
			continue
		var c := md.cell_of(q.global_position)
		var seen: Array = _round.get(q.slot, [c, 0])
		if (c - (seen[0] as Vector2i)).length_squared() > 9:
			seen = [c, 0]
		var done := 0
		while done < CELLS_A_TICK and int(seen[1]) < _ring.size():
			var id := id_of((seen[0] as Vector2i) + _ring[int(seen[1])])
			seen[1] = int(seen[1]) + 1
			if id >= 0 and _linked[id] == 0:
				_link(id)
				done += 1
		_round[q.slot] = seen
		if done > 0:
			break
	for k in CELLS_A_TICK:
		var id := _next()
		while id >= 0 and _linked[id] != 0:
			id = _next()
		if id < 0:
			_link_decks()
			ready = true
			return
		_link(id)


## The next cell out from where it began, round and round (-1: that's all of them).
func _next() -> int:
	if _far == 0:
		_far = 1
		if md.in_bounds(_from.x, _from.y):
			return id_of(_from)
	while _far <= maxi(maxi(_from.x, md.width - _from.x), maxi(_from.y, md.depth - _from.y)):
		var side := _turn / (2 * _far)
		var t := _turn % (2 * _far) - _far
		_turn += 1
		var x := _from.x + (t if side == 0 else _far if side == 1 else -t if side == 2 else -_far)
		var z := _from.y + (-_far if side == 0 else t if side == 1 else _far if side == 2 else -t)
		if _turn >= 8 * _far:
			_turn = 0
			_far += 1
		if x >= 0 and z >= 0 and x < md.width and z < md.depth:
			return z * md.width + x
	return -1


func id_of(c: Vector2i) -> int:
	return c.y * md.width + c.x if md.in_bounds(c.x, c.y) else -1


func cell(id: int) -> Vector2i:
	return Vector2i(id % md.width, id / md.width)


## Where someone stands (or floats) at a node: the middle of its cell, their feet.
func spot(id: int) -> Vector3:
	var v := star.get_point_position(id)
	return Vector3(v.x, v.y / TALL, v.z)


func kind(id: int) -> int:
	if what[id] == 0:
		_look(id)
	return what[id]


func open(id: int) -> bool:
	return id >= 0 and kind(id) & (LAND | WATER) != 0


func how(a: int, b: int) -> int:
	return int(hops.get(a * _n + b, WALK))


func _look(id: int) -> void:
	var c := cell(id)
	var g := md.ground_at(c.x, c.y)
	var at := Vector3((c.x + 0.5) * MapData.CELL, 0.0, (c.y + 0.5) * MapData.CELL)
	if g == MapData.POOL or (g == "." and _sea > -INF):
		at.y = (_sea if g == "." else md.pool_surface(c)) - 0.55
		what[id] = WATER
		star.add_point(id, Vector3(at.x, at.y * TALL, at.z), 2.4)
		return
	if g == "." or g == MapData.MOLTEN:
		what[id] = NONE
		return
	var k := md.corners(c.x, c.y)
	for f in 2:  # (its two halves: neither a rock face)
		var dx := ((k[1] - k[0]) if f == 0 else (k[2] - k[3])) * MapData.STEP / MapData.CELL
		var dz := ((k[2] - k[1]) if f == 0 else (k[3] - k[0])) * MapData.STEP / MapData.CELL
		if 1.0 / sqrt(1.0 + dx * dx + dz * dz) < MapCollide.STEEP_NY + 0.03:
			what[id] = NONE
			return
	at.y = md.surface_y(at)
	if not map.collide.clear_at(at.x, at.y + 0.06, at.z, 1.0, false):
		what[id] = SOLID
		return
	what[id] = LAND
	star.add_point(id, Vector3(at.x, at.y * TALL, at.z), 1.5 if g == MapData.CRUMBLE else 1.0)


## How far up it is from a cell onto the one on its side `s` (SIDES), worked out once.
func _up(id: int, s: int) -> float:
	var v := _ups[id * 4 + s]
	if v == UNKNOWN:
		var c := cell(id)
		v = _rise(c, c + SIDES[s])
		_ups[id * 4 + s] = v
		_ups[id_of(c + SIDES[s]) * 4 + (s ^ 1)] = -v  # (and from there, as far down)
	return v


## How far up it is from cell a onto cell b beside it, at the middle of the edge they share.
func _rise(a: Vector2i, b: Vector2i) -> float:
	var ia := id_of(a)
	var ib := id_of(b)
	var ka := md.corners(a.x, a.y)
	var kb := md.corners(b.x, b.y)
	var d := b - a
	var pa := Vector2i(1, 2) if d.x > 0 else Vector2i(0, 3) if d.x < 0 else Vector2i(3, 2) if d.y > 0 else Vector2i(0, 1)
	var pb := Vector2i(0, 3) if d.x > 0 else Vector2i(1, 2) if d.x < 0 else Vector2i(0, 1) if d.y > 0 else Vector2i(3, 2)
	var ya := (ka[pa.x] + ka[pa.y]) * 0.5 * MapData.STEP if what[ia] != WATER else spot(ia).y + 0.55
	var yb := (kb[pb.x] + kb[pb.y]) * 0.5 * MapData.STEP if what[ib] != WATER else spot(ib).y + 0.55
	return yb - ya


func _join(a: int, b: int, way: int) -> void:
	star.connect_points(a, b, false)
	if way != WALK:
		hops[a * _n + b] = way


## Every way on from a cell.
func _link(id: int) -> void:
	_linked[id] = 1
	var here := what[id] if what[id] != 0 else kind(id)
	if here & (LAND | WATER) == 0:
		return
	var w := md.width
	var d_ := md.depth
	var c := cell(id)
	var level := [false, false, false, false]  # (each side: just walked onto)
	for s in 4:
		var to: Vector2i = c + SIDES[s]
		if to.x < 0 or to.y < 0 or to.x >= w or to.y >= d_:
			continue
		var t := to.y * w + to.x
		var there := what[t] if what[t] != 0 else kind(t)
		if there & (LAND | WATER) != 0:
			var up := _ups[id * 4 + s]
			if up == UNKNOWN:
				up = _up(id, s)
			if here == WATER and there == LAND:
				up -= 0.5  # (swimming, you climb out over a low bank)
			if up <= STEP and up >= -DROP:
				_join(id, t, WALK)
				level[s] = absf(up) <= STEP
			elif up > STEP and up <= (DOUBLE if here == LAND else SINGLE):
				_join(id, t, UP)
			continue
		if there == SOLID:
			continue
		# over it: a gap, lava or a rock face, to the first place to stand past it
		var y := spot(id).y
		var top := y
		for far in range(2, 5):
			var q: Vector2i = c + SIDES[s] * far
			var qi := id_of(q)
			if qi < 0 or kind(qi) == SOLID:
				break
			if md.has_ground(to.x, to.y):
				var k := md.corners(to.x, to.y)
				top = maxf(top, maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) * MapData.STEP)
			if open(qi):
				var up := spot(qi).y - y
				if up <= DOUBLE - far * 0.5 and up >= -DROP and top - maxf(y, spot(qi).y) < 1.6 and (what[id] == LAND or far == 2):
					_join(id, qi, OVER)
				break
			to = q
	for s in 4:
		var d: Vector2i = CORNERS[s]
		var cx := c.x + d.x
		var cz := c.y + d.y
		if cx < 0 or cz < 0 or cx >= w or cz >= d_:
			continue
		var t := cz * w + cx
		if (what[t] if what[t] != 0 else kind(t)) & (LAND | WATER) == 0:
			continue
		var sx := 0 if d.x > 0 else 1
		var sz := 2 if d.y > 0 else 3
		if level[sx] and level[sz] and absf(_up(id + d.x, sz)) <= STEP and absf(_up(id + d.y * md.width, sx)) <= STEP:
			_join(id, t, WALK)
		elif kind(id_of(c + Vector2i(d.x, 0))) == NONE and kind(id_of(c + Vector2i(0, d.y))) == NONE and what[id] == LAND \
				and absf(spot(t).y - spot(id).y) < 2.4:
			_join(id, t, OVER)  # (corner to corner over a gap)


## The moving platforms: from beside one end of its way to beside the other.
func _link_decks() -> void:
	if map.things == null:
		return
	for th: Dictionary in map.things.movers:
		var ends: Array = []
		for off: Vector3 in th.path:
			var at: Vector3 = (th.home as Vector3) + off + Vector3(0, 0.4, 0)
			var near: Array = []
			var c := md.cell_of(at)
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					var id := id_of(c + Vector2i(dx, dz))
					if open(id) and what[id] == LAND:
						var s := spot(id)
						var d := Vector2(s.x - at.x, s.z - at.z).length()
						if d < 4.6 and absf(s.y - at.y) < 2.6:
							near.append([d, id])
			near.sort()
			ends.append(near.slice(0, 3))
		for i in ends.size():
			for j in ends.size():
				if i == j:
					continue
				for a: Array in ends[i]:
					for b: Array in ends[j]:
						if a[1] != b[1] and not star.are_points_connected(a[1], b[1], false):
							_join(a[1], b[1], RIDE)
							decks[int(a[1]) * _n + int(b[1])] = th


## The node someone's at: their own cell's, or (in the air over nothing, up on a prop) the nearest. -1: none near.
func under(at: Vector3) -> int:
	var c := md.cell_of(at)
	var id := id_of(c)
	if open(id):
		return id
	var best := -1
	var best_d := 30.0
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var i := id_of(c + Vector2i(dx, dz))
			if open(i):
				var s := spot(i)
				var d := Vector2(s.x - at.x, s.z - at.z).length_squared() + absf(s.y - at.y)
				if d < best_d:
					best_d = d
					best = i
	return best


## Where straight() goes from, for someone at `at` (feet): right there; or, up against a tree or a sign (that cell counts as
## solid), the nearest open ground.
func ground_by(at: Vector3) -> Vector3:
	if open(id_of(md.cell_of(at))):
		return at
	var id := under(at)
	return spot(id) if id >= 0 else at


## The way from a to b, a node at a time (as near as it gets, if there's none all the way). Empty: nowhere to go,
## or others have been asking this tick (`busy`): ask again the next.
func path(a: int, b: int, tick: int) -> PackedInt64Array:
	if a < 0 or b < 0 or a == b:
		return PackedInt64Array()
	if _plans.x != tick:
		_plans = Vector2i(tick, 0)
	_plans.y += 1
	return star.get_id_path(a, b, true)


static func busy(tick: int) -> bool:
	return _plans.x == tick and _plans.y >= 2


## Nothing in the way straight from a to b (feet), all of it walked?
func straight(a: Vector3, b: Vector3) -> bool:
	var flat := Vector2(b.x - a.x, b.z - a.z)
	var far := flat.length()
	if far < 0.05:
		return true
	var n := ceili(far / 0.45)
	var side := Vector2(-flat.y, flat.x) / far * 0.34
	var was := id_of(md.cell_of(a))
	if not open(was):
		return false
	for k in range(1, n + 1):
		var x := a.x + flat.x * k / n
		var z := a.z + flat.y * k / n
		var id := id_of(Vector2i(floori(x / MapData.CELL), floori(z / MapData.CELL)))
		if id != was:
			if not open(id) or hops.has(was * _n + id) or not star.are_points_connected(was, id, false) or what[id] != what[was]:
				return false
			was = id
		for s in [1.0, -1.0]:
			var e := id_of(Vector2i(floori((x + side.x * s) / MapData.CELL), floori((z + side.y * s) / MapData.CELL)))
			if e != id and (not open(e) or absf(spot(e).y - spot(id).y) > 2.2):
				return false
	return true


## By a goal (it's the people who finish the level, not a bot standing about in it)?
func by_goal(at: Vector3) -> bool:
	for g in _ends:
		if Vector2(g.x - at.x, g.z - at.z).length() < 2.6:
			return true
	return false


## This way's blocked after all: closed for a while.
func shut(a: int, b: int, tick: int) -> void:
	if a >= 0 and b >= 0 and star.has_point(a) and star.has_point(b) and star.are_points_connected(a, b, false):
		star.disconnect_points(a, b, false)
		_shut.append([tick + MEND, a, b])


## A person just went from a to b on their own feet (or with a hop): so it can be done.
func learn(a: int, b: int, hopped: bool) -> void:
	if a < 0 or b < 0 or a == b or not star.has_point(a) or not star.has_point(b) or star.are_points_connected(a, b, false):
		return
	var d := cell(b) - cell(a)
	if maxi(absi(d.x), absi(d.y)) > 4 or spot(b).y - spot(a).y > DOUBLE:
		return
	_join(a, b, WALK if not hopped and maxi(absi(d.x), absi(d.y)) == 1 else UP if maxi(absi(d.x), absi(d.y)) == 1 else OVER)
