extends RefCounted

## Bot navigation: a map of a level's standable surfaces and the moves between them, so a bot
## can plan a route anywhere it can get to, the way a player would, instead of guessing.
##
## A SPAN is a run of standable cells in one row (solid or one-way, with room above). A HOP goes
## from one span to another:
##   walk off ... step off the end and fall (drifting a cell or two) onto what's below
##   across ..... jump a gap to the same height or lower
##   up ......... jump (and double jump) up into a clear column beside it - or, for a one-way
##                ledge, up through it from under it - then in onto it
##   bounce ..... onto a bounce block in its ledge and ride the launch up a clear column (and
##                double-jump at the top), up to BOUNCE_UP - over walls nothing else gets over
##   kick ....... higher than that, beside a wall under it: jump, kick off the wall, double-jump
##                back (BotBrain._kick_climb)
## Built once per level and rebuilt if its tiles change (crumbling floors). A tall level (the
## endless lava tower) is mapped a band of rows at a time round where the bot is (BAND_UP above it,
## BAND_DOWN below), moving up with it.
##
## Everything here is in cells; hops carry pixel points for the bot to aim at.

const MAX_ROWS := 64           # levels taller than this are mapped in bands...
const BAND_UP := 32            # ...this many rows over the bot...
const BAND_DOWN := 16          # ...and this many under it (bands start on multiples of BAND_STEP)
const BAND_STEP := 8
const PLAIN_UP := 5            # cells a jump and a double jump surely climb (~6 at best)
const KICK_UP := 8             # ...with a kick off a wall (~9 at best)
const JUMP_ACROSS := 5         # cells of gap a running jump surely clears
const STEP_OUT := 3            # cells a bot can be off the end of its ledge when it rises past another
const DROP_DRIFT := 2          # cells a fall drifts sideways
const BOUNCE_UP := 8           # cells a bounce block's launch and a double jump surely climb (~9 walked on)
const BOUNCE_DRIFT := 4        # cells a bounce's rise drifts sideways

enum { WALK_OFF, ACROSS, UP, KICK, BOUNCE }

static var _cache := {}        # level instance id -> {sig, spans, at, edges}


## The next hop on the way from where `p` stands to the surface under `goal` (px), as
## {kind, launch (px x to take off from), land (px point), to (span index)}; {} when it's already
## on that surface, the level isn't mapped, or there's no way there.
static func next_hop(p: Player, w: World, goal: Vector2, from := -1, from_sig := 0) -> Dictionary:
	var nav := _nav(w.level, int((p.position.y + Tuning.FEET_Y) / Level.TILE))
	if nav.is_empty():
		return {}
	if from >= 0 and from_sig != int(nav.sig):
		from = -1  # (that ledge was on a different band of the map)
	if from < 0:
		from = _span_under(nav, w.level, p.position.x, p.position.y + Tuning.FEET_Y + 4.0)
	var to := _span_under(nav, w.level, goal.x, goal.y + 4.0)
	if from < 0 or to < 0 or from == to:
		return {}
	if not nav.has("routes"):
		nav.routes = {}
	var rk := Vector2i(from, to)
	if not nav.routes.has(rk):
		if nav.routes.size() > 4096:
			nav.routes.clear()
		var found := _route(nav, from, to)
		nav.routes[rk] = (found[0] as Dictionary).duplicate() if not found.is_empty() else {}
	var first: Dictionary = nav.routes[rk]
	if first.is_empty():
		return {"none": true}
	var hop := first.duplicate()  # (its own copy: a bot keeps the hop it's on)
	hop.sig = int(nav.sig)
	return hop


## Whether this level has a map (not too tall).
static func mapped(lv: Level) -> bool:
	return lv != null and lv.height > 0


## Whether a bot in the air has got to where `hop` was taking it: just over that ledge, coming down
## onto it (or bounced straight off it: a bounce block never lets it stand still to plan from).
static func arrived(p: Player, hop: Dictionary) -> bool:
	if hop.is_empty() or hop.has("none") or p.grounded:
		return false
	var feet := p.position.y + Tuning.FEET_Y
	return feet <= float(hop.land.y) + 2.0 and feet > float(hop.land.y) - 28.0 \
		and p.position.x >= float(hop.lo) and p.position.x <= float(hop.hi)


## Whether `goal` (px, a surface) can be got to from where `p` stands; true when unmapped.
static func reachable(p: Player, w: World, goal: Vector2) -> bool:
	var hop := next_hop(p, w, goal)
	return not hop.has("none")


static var _sigs := {}  # [level, band top] -> [its Level.rev, band bottom, signature]


static func _nav(lv: Level, focus_row := 0) -> Dictionary:
	if lv == null or lv.height == 0:
		return {}
	var y0 := 1
	var y1 := lv.height
	if lv.height > MAX_ROWS:  # (a band round the bot)
		y0 = clampi(floori(float(focus_row - BAND_UP) / BAND_STEP) * BAND_STEP, 1, maxi(lv.height - BAND_UP - BAND_DOWN, 1))
		y1 = mini(y0 + BAND_UP + BAND_DOWN, lv.height)
	var key := [lv.get_instance_id(), y0]
	# (the band's signature: hashed again only once a cell has changed since - Level.rev - not on every look)
	var sig := 0
	var seen: Array = _sigs.get(key, [])
	if not seen.is_empty() and int(seen[0]) == lv.rev and int(seen[1]) == y1:
		sig = int(seen[2])
	else:
		for y in range(y0, y1):
			sig = hash([sig, lv.rows[y]])
		if _sigs.size() > 32:
			_sigs.clear()
		_sigs[key] = [lv.rev, y1, sig]
	var c: Dictionary = _cache.get(key, {})
	if not c.is_empty() and int(c.sig) == sig:
		return c
	if _cache.size() > 16:
		_cache.clear()
	c = _build(lv, y0, y1)
	c.sig = sig
	_cache[key] = c
	return c


static func _solid(lv: Level, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= lv.width or y >= lv.height:
		return true
	return Level.SOLID_CELL.contains(lv.ch_str(x, y))


static func _oneway(lv: Level, x: int, y: int) -> bool:
	return lv.ch_str(x, y) == "="


static func _standable(lv: Level, x: int, y: int) -> bool:
	return y >= 1 and lv.ch_str(x, y) != "^" and (_solid(lv, x, y) or _oneway(lv, x, y)) and not _solid(lv, x, y - 1) \
		and x > 0 and x < lv.width - 1


static func _build(lv: Level, y0 := 1, y1 := -1) -> Dictionary:
	if y1 < 0:
		y1 = lv.height
	var spans: Array = []      # [row, x0, x1]
	var at := {}               # Vector2i cell -> span index
	for y in range(maxi(y0, 1), y1):
		var x := 0
		while x < lv.width:
			if not _standable(lv, x, y):
				x += 1
				continue
			var x0 := x
			while x + 1 < lv.width and _standable(lv, x + 1, y):
				x += 1
			for k in range(x0, x + 1):
				at[Vector2i(k, y)] = spans.size()
			spans.append([y, x0, x])
			x += 1
	var edges: Array = []
	for i in spans.size():
		edges.append(_edges_from(lv, spans, at, i))
	return {"spans": spans, "at": at, "edges": edges}


## Every hop out of span i: [to, cost, kind, launch cell x, land cell x].
static func _edges_from(lv: Level, spans: Array, at: Dictionary, i: int) -> Array:
	var out: Array = []
	var a: Array = spans[i]
	var ra: int = a[0]
	var best := {}  # to -> index in out (keep the cheapest hop to each span)
	var add := func(to: int, cost: float, kind: int, launch: int, land: int, col := -1) -> void:
		if to == i or to < 0:
			return
		if best.has(to) and float(out[best[to]][1]) <= cost:
			return
		var e := [to, cost, kind, launch, land, col if col >= 0 else launch]
		if best.has(to):
			out[best[to]] = e
		else:
			best[to] = out.size()
			out.append(e)
	# walking off either end, and falling (straight, or drifting a cell or two outward)
	for dir in [-1, 1]:
		var e: int = (a[1] - 1) if dir < 0 else (a[2] + 1)
		if _solid(lv, e, ra - 1) or _solid(lv, e, ra):
			continue
		for drift in DROP_DRIFT + 1:
			var x: int = e + dir * drift
			var clear := true
			for k in range(1, drift + 1):
				if _solid(lv, e + dir * k, ra - 1) or _solid(lv, e + dir * k, ra):
					clear = false
			if not clear:
				break
			var y := ra
			while y < lv.height and not (_solid(lv, x, y) or _oneway(lv, x, y)):
				y += 1
			if y < lv.height and at.has(Vector2i(x, y)):
				add.call(int(at[Vector2i(x, y)]), absf(x - e) + (y - ra) * 0.5 + 1.0, WALK_OFF, e, x)
	var springs: Array[int] = []  # bounce blocks in this ledge
	for x in range(a[1], a[2] + 1):
		if lv.ch_str(x, ra) == "N":
			springs.append(x)
	# jumping to other spans: across gaps, and up
	for j in spans.size():
		if j == i:
			continue
		var b: Array = spans[j]
		var rb: int = b[0]
		var up := ra - rb
		if up > maxi(KICK_UP, BOUNCE_UP if not springs.is_empty() else 0) or up < -8:
			continue
		if up <= 0:  # across (same height or lower): a running jump off our end onto theirs
			for dir in [-1, 1]:
				var e: int = (a[1] - 1) if dir < 0 else (a[2] + 1)
				var land: int = b[2] if dir < 0 else b[1]
				var gap: int = (e - land) * -dir  # cells from our edge to their near end, that way
				if gap < 0 or gap > JUMP_ACROSS - 1 or (dir < 0 and b[2] >= a[1]) or (dir > 0 and b[1] <= a[2]):
					continue
				var clear := true
				var top := mini(ra, rb) - 2
				for x in range(mini(e, land), maxi(e, land) + 1):
					for y in range(maxi(top, 0), mini(ra, rb)):
						if _solid(lv, x, y):
							clear = false
				if clear:
					add.call(j, absf(land - e) + 2.0 - up * 0.3, ACROSS, e, land)
			continue
		# up: a column to rise in - just past either end of a solid ledge, or under a one-way
		var cols: Array = []
		if _oneway(lv, b[1], rb) or _oneway(lv, b[2], rb):
			var mid := clampi((a[1] + a[2]) / 2, b[1], b[2])
			for x in [mid, b[1], b[2]]:
				if _oneway(lv, x, rb):
					cols.append([x, x])
		cols.append([b[1] - 1, b[1]])
		cols.append([b[2] + 1, b[2]])
		for cl in cols:
			var c: int = cl[0]
			var land: int = cl[1]
			var near := clampi(c, a[1], a[2])
			var step_ok := absi(c - near) <= STEP_OUT  # (a plain jump or a kick; a bounce drifts further)
			if not step_ok and springs.is_empty():
				continue
			var clear := true
			for y in range(rb - 1, ra):  # the column, from our height up to over theirs
				if y == rb and c == land:
					continue  # (the one-way itself: up through it)
				if _solid(lv, c, y):
					clear = false
					break
			if step_ok:
				for x in range(mini(c, near), maxi(c, near) + 1):  # out to the column, over our ledge
					if _solid(lv, x, ra - 1) or _solid(lv, x, ra - 2):
						clear = false
			if _solid(lv, land, rb - 1):
				clear = false
			if not clear:
				continue
			if up > PLAIN_UP and up <= BOUNCE_UP:  # a bounce block near enough under the column
				for n in springs:
					if absi(n - c) > BOUNCE_DRIFT:
						continue
					var shaft := true
					for y in range(rb - 1, ra):
						if _solid(lv, n, y) and not (y == rb and n == land):
							shaft = false
							break
					for x in range(mini(n, c), maxi(n, c) + 1):  # (drifting over to the column, up high)
						if _solid(lv, x, rb - 1):
							shaft = false
					if shaft or absi(n - c) <= 1:
						add.call(j, absf(n - c) + up * 1.2 + 2.0, BOUNCE, n, land, c)
						break
			if not step_ok:
				continue
			if up <= PLAIN_UP:
				add.call(j, absf(c - near) + absf(land - c) + up * 1.5 + 1.0, UP, c, land)
			elif c != land:  # higher: only with a wall under that end to kick off
				var wall := land
				if _solid(lv, wall, rb + 1) and _solid(lv, wall, rb + 2) and _solid(lv, wall, rb + 3):
					add.call(j, absf(c - near) + up * 2.5 + 4.0, KICK, c, land)
	return out


static func _span_under(nav: Dictionary, lv: Level, x: float, y: float) -> int:
	var c := Level.cell_of(Vector2(x, y))
	for dy in 3:  # (standing on it, or just over it)
		var k := Vector2i(c.x, c.y + dy)
		if nav.at.has(k):
			return int(nav.at[k])
	for dx in [-1, 1]:
		var k := Vector2i(c.x + dx, c.y)
		if nav.at.has(k):
			return int(nav.at[k])
	return -1


## Cheapest route of hops from span `from` to span `to` (Dijkstra; a level has ~100 spans).
static func _route(nav: Dictionary, from: int, to: int) -> Array:
	var n: int = nav.spans.size()
	var dist := PackedFloat32Array()
	dist.resize(n)
	dist.fill(INF)
	var prev := PackedInt32Array()
	prev.resize(n)
	prev.fill(-1)
	var via: Array = []
	via.resize(n)
	var done := PackedByteArray()
	done.resize(n)
	dist[from] = 0.0
	while true:
		var u := -1
		var best := INF
		for k in n:
			if done[k] == 0 and dist[k] < best:
				best = dist[k]
				u = k
		if u < 0 or u == to:
			break
		done[u] = 1
		for e: Array in nav.edges[u]:
			var v: int = e[0]
			var d: float = dist[u] + float(e[1])
			if d < dist[v]:
				dist[v] = d
				prev[v] = u
				via[v] = e
	if prev[to] < 0:
		return []
	var hops: Array = []
	var v := to
	while v != from:
		var e: Array = via[v]
		var b: Array = nav.spans[v]
		var t := float(Level.TILE)
		hops.push_front({"kind": int(e[2]), "launch": (int(e[3]) + 0.5) * t, "land": Vector2((int(e[4]) + 0.5) * t, int(b[0]) * t),
			"col": (int(e[5]) + 0.5) * t,
			"to": v, "lo": int(b[1]) * t, "hi": (int(b[2]) + 1) * t})
		v = prev[v]
	return hops
