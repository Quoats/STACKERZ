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
##   slope ...... just walk on: a slope's next step, up or down
##   ride ....... over on a moving platform (BotRun.ride)
##   leap ....... a wide gap (or a ledge up across one) in one double jump at a run, for bots good enough (LEAP_FROM)
##   learnt ..... somewhere a person was seen to get to from there (a spring, a geyser, a trick jump): from where
##                they took off (learn)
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
const LEAP_ACROSS := 10        # ...and how wide a gap a double jump at a run can clear (each one's tried out first: _leaps)
const LEAP_UP := 4             # ...(and how far up it can get over one)
const LEAP_FROM := 4           # the skill they're up to those at
const STEP_OUT := 3            # cells a bot can be off the end of its ledge when it rises past another
const DROP_DRIFT := 2          # cells a fall drifts sideways
const BOUNCE_UP := 8           # cells a bounce block's launch and a double jump surely climb (~9 walked on)
const BOUNCE_DRIFT := 4        # cells a bounce's rise drifts sideways

enum { WALK_OFF, ACROSS, UP, KICK, BOUNCE, SLOPE, RIDE, LEARNT, LEAP }

const SPANS_A_TICK := 10      # how much of it is worked out again in a tick, once something's changed (work())

static var _cache := {}        # [level instance id, band top] -> {sig, rev, spans, at, edges, back, routes}
static var _making := {}       # ...and the one being made to take its place, a bit a tick


## The next hop on the way from where `p` stands to the surface under `goal` (px), as
## {kind, launch (px x to take off from), land (px point), to (span index)}; {} when it's already
## on that surface, the level isn't mapped, or there's no way there. `firm`: not by way of anything that drops away.
static func next_hop(p: Player, w: World, goal: Vector2, from := -1, from_sig := 0, firm := false) -> Dictionary:
	var nav := _nav(w.level, int((p.position.y + Tuning.FEET_Y) / Level.TILE))
	if nav.is_empty():
		return {}
	if from >= 0 and from_sig != int(nav.sig):
		from = -1  # (that ledge was on a different band of the map)
	if from < 0:
		from = _span_under(nav, w.level, p.position.x, p.position.y + Tuning.FEET_Y + 4.0)
	var to := _span_under(nav, w.level, goal.x, goal.y + 4.0)
	if firm and to >= 0 and nav.loose[to] == 1:  # (they're out on one of those: to the firm ground on the far side)
		to = _past_falls(nav, to, signf(goal.x - p.position.x))
	if from < 0 or to < 0 or from == to:
		return {}
	var k := _way(nav, w.level, from, to, (1 if p.bot_skill >= LEAP_FROM else 0) | (2 if firm else 0))
	if k < 0:
		return {"none": true}
	var e: Array = nav.edges[from][k]
	var s: Array = nav.spans[e[0]]
	const T := float(Level.TILE)
	return {"kind": int(e[2]), "launch": (int(e[3]) + 0.5) * T, "land": Vector2((int(e[4]) + 0.5) * T, int(s[0]) * T), "col": (int(e[5]) + 0.5) * T,
		"to": int(e[0]), "from": from, "y0": int(nav.spans[from][0]) * T, "x0": int(nav.spans[from][1]) * T, "x1": (int(nav.spans[from][2]) + 1) * T, "lo": int(s[1]) * T, "hi": (int(s[2]) + 1) * T, "sig": int(nav.sig)}


## The firm ground on from a ledge that drops away, going on the same way.
static func _past_falls(nav: Dictionary, to: int, dir: float) -> int:
	var at := to
	for k in 8:
		if nav.loose[at] == 0:
			return at
		var x := (int(nav.spans[at][1]) + int(nav.spans[at][2])) * 0.5
		var on := -1
		var on_d := INF
		for g: Array in nav.edges[at]:
			var s: Array = nav.spans[g[0]]
			var d := (float(int(s[1]) if dir > 0.0 else int(s[2])) - x) * dir
			if d > 0.0 and d < on_d:
				on_d = d
				on = int(g[0])
		if on < 0:
			return to
		at = on
	return to


## The ledges that drop away once they're stood on, one after another along the way `hop` starts to `goal`: is there one
## that won't be there when it gets to it (`down`: the cells that are going, or gone -> in how many ticks)?
static func gone_ahead(p: Player, w: World, hop: Dictionary, goal: Vector2, down: Dictionary) -> bool:
	var nav := _nav(w.level, int((p.position.y + Tuning.FEET_Y) / Level.TILE))
	if nav.is_empty() or int(hop.get("sig", 0)) != int(nav.sig):
		return false
	var to := _span_under(nav, w.level, goal.x, goal.y + 4.0)
	var at := int(hop.to)
	var land := Level.cell_of((hop.land as Vector2) + Vector2(0.0, 6.0))
	for k in 8:
		if int(down.get(land, 999)) < (maxi(26, int(absf(hop.land.x - p.position.x) / 6.5) + 14) if k == 0 else 26 + k * 30):
			return true
		if not _falls.has(land) or to < 0 or at == to:
			return false  # (firm ground)
		var on := _ways(nav, to, 1 if p.bot_skill >= LEAP_FROM else 0)[at]
		if on < 0:
			return false
		var e: Array = nav.edges[at][on]
		at = int(e[0])
		land = Vector2i(int(e[4]), int(nav.spans[at][0]))
	return false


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


static var _last := {}        # the one that was asked for last...
static var _last_key := [0, 0, -1]  # ...[its level, band top, and that level's Level.rev then]


static func _nav(lv: Level, focus_row := 0) -> Dictionary:
	if lv == null or lv.height == 0:
		return {}
	var y0 := 1
	var y1 := lv.height
	if lv.height > MAX_ROWS:  # (a band round the bot)
		y0 = clampi(floori(float(focus_row - BAND_UP) / BAND_STEP) * BAND_STEP, 1, maxi(lv.height - BAND_UP - BAND_DOWN, 1))
		y1 = mini(y0 + BAND_UP + BAND_DOWN, lv.height)
	var id := lv.get_instance_id()
	if _last_key[0] == id and _last_key[1] == y0 and _last_key[2] == lv.rev:
		return _last
	var key := [id, y0]
	var c: Dictionary = _cache.get(key, {})
	if c.is_empty():
		if _cache.size() > 16:
			_cache.clear()
			_making.clear()
		c = _begin(lv, y0, y1)
		while not _more(c, 1000):
			pass
		_cache[key] = c
	elif int(c.rev) != lv.rev and not _making.has(key):  # (a cell's changed: to anything else, as far as a bot's concerned?)
		if _sig_of(cells(lv), lv.width, y0, y1) == int(c.sig):
			c.rev = lv.rev
		else:
			_making[key] = _begin(lv, y0, y1)
	_last = c
	_last_key = [id, y0, lv.rev]
	return c


## A block's broken, a floor's crumbled: the map's made again a bit a tick, and the old one does till then (all at once,
## it was a hitch you could see). Once a tick (BotRun.watch).
static func work() -> void:
	for key: Array in _making:
		var nav: Dictionary = _making[key]
		if _more(nav, SPANS_A_TICK):
			_making.erase(key)
			_cache[key] = nav
			_last_key = [0, 0, -1]
		return


## What each cell of a level is to a bot, row after row: SOLID, LEDGE... (only the rows that have changed are looked at again).
const SOLID := 1
const LEDGE := 2      # a one-way, or where a falling platform hangs
const SLOPE_UP := 4   # / ...
const SLOPE_DOWN := 8 # ...and \\
const WATER := 16
const SPIKES := 32    # (a whole solid block of them: any touch of it hurts)
const LAVA := 64
const SPRING := 128   # a bounce block
const SLOPES := SLOPE_UP | SLOPE_DOWN
static var _what := _what_of()     # a cell's letter -> what it is
static var _cells := PackedByteArray()
static var _cells_rows: Array[PackedByteArray] = []
static var _cells_of := [0, -1, -1]  # [the level, its Level.rev, how many things are in it]


static func _what_of() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(256)
	for ch in Level.SOLID_CELL + "-":
		out[ch.unicode_at(0)] = SOLID
	out["^".unicode_at(0)] |= SPIKES
	out["N".unicode_at(0)] |= SPRING
	out["=".unicode_at(0)] = LEDGE
	out["/".unicode_at(0)] = SLOPE_UP
	out["\\".unicode_at(0)] = SLOPE_DOWN
	out["w".unicode_at(0)] = WATER
	out["~".unicode_at(0)] = LAVA
	return out


static func cells(lv: Level) -> PackedByteArray:
	var id := lv.get_instance_id()
	if _cells_of[0] == id and _cells_of[1] == lv.rev:
		return _cells
	var wide := lv.width
	if _cells_of[0] != id or _cells_of[2] != lv.entity_defs.size() or _cells_rows.size() != lv.height or _cells.size() != wide * lv.height:
		_cells = PackedByteArray()
		_cells.resize(wide * lv.height)
		_cells_rows.clear()
		_cells_rows.resize(lv.height)
		_falls.clear()
		for e: Variant in lv.entity_defs:
			if e is Dictionary and str(e.get("type", "")) == "falling":
				for k in int(e.get("w", 3)):
					_falls[Vector2i(int(e.get("x", 0)) + k, int(e.get("y", 0)))] = true
	for y in lv.height:
		var row: PackedByteArray = lv.rows[y]
		if row == _cells_rows[y]:
			continue
		_cells_rows[y] = row.duplicate()
		for x in wide:
			_cells[y * wide + x] = _what[row[x]] | (LEDGE if not _falls.is_empty() and _falls.has(Vector2i(x, y)) else 0)
	_cells_of = [id, lv.rev, lv.entity_defs.size()]
	return _cells


static func _sig_of(f: PackedByteArray, wide: int, y0: int, y1: int) -> int:
	return hash(f.slice((y0 - 1) * wide, y1 * wide)) & 0x7fffffff  # (it goes in a Vector2i: span_at)


## One cell of them (off the level's all solid).
static func _g(f: PackedByteArray, wide: int, high: int, x: int, y: int) -> int:
	return f[y * wide + x] if x >= 0 and y >= 0 and x < wide and y < high else SOLID


static func _solid(lv: Level, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= lv.width or y >= lv.height:
		return true
	var ch := lv.ch_str(x, y)
	return Level.SOLID_CELL.contains(ch) or ch == "-"


static func _oneway(lv: Level, x: int, y: int) -> bool:
	return lv.ch_str(x, y) == "=" or _falls.has(Vector2i(x, y))


static func _slope(lv: Level, x: int, y: int) -> bool:
	var ch := lv.ch_str(x, y)
	return ch == "/" or ch == "\\"


## The top of some water (swum along, and leapt out of).
static func _float(lv: Level, x: int, y: int) -> bool:
	return lv.ch_str(x, y) == "w" and lv.ch_str(x, y - 1) != "w"


static var _falls := {}  # the cells falling platforms hang in (ledges, while they're up), for the level being mapped


static func _begin(lv: Level, y0: int, y1: int) -> Dictionary:
	var f := cells(lv)
	var wide := lv.width
	var spans: Array = []      # [row, x0, x1], the rows going down
	var at := {}               # Vector2i cell -> span index
	var loose := PackedByteArray()  # 1: it drops away once it's stood on
	var rows := PackedInt32Array()  # a row (from y0) -> the first span in it, or after it
	rows.resize(y1 - y0 + 1)
	for y in range(y0, y1):
		rows[y - y0] = spans.size()
		var line := y * wide
		var x := 1
		while x < wide - 1:
			var x0 := x
			while x < wide - 1:  # (room over it, and something to stand on)
				var up := f[line - wide + x]
				var me := f[line + x]
				if up & (SOLID | SLOPES | LAVA | WATER) != 0 or me & SPIKES != 0 or me & (SOLID | LEDGE | SLOPES | WATER) == 0:
					break  # (the bottom of a pool's no use: the top of it's where it's swum from)
				at[Vector2i(x, y)] = spans.size()
				x += 1
			if x > x0:
				spans.append([y, x0, x - 1])
				loose.append(1 if _falls.has(Vector2i(x0, y)) else 0)
			x += 1
	rows[y1 - y0] = spans.size()
	var edges: Array = []
	edges.resize(spans.size())
	return {"spans": spans, "at": at, "rows": rows, "y0": y0, "y1": y1, "edges": edges, "loose": loose, "next": 0, "routes": {}, "sure": {}, "lv": lv, "rev": lv.rev,
		"sig": _sig_of(f, wide, y0, y1)}


## The ways on from the next `n` of its ledges. True: that's all of them.
static func _more(nav: Dictionary, n: int) -> bool:
	var lv: Level = nav.lv if is_instance_valid(nav.lv) else null
	if lv == null:
		return true
	var f := cells(lv)
	var i := int(nav.next)
	var all: int = nav.spans.size()
	var to := mini(i + n, all)
	while i < to:
		nav.edges[i] = _edges_from(nav, f, lv.width, lv.height, i)
		i += 1
	nav.next = i
	if i < all:
		return false
	_link_movers(lv, nav.spans, nav.at, nav.edges)
	var back: Array = []  # a ledge -> every way onto it: [from, which of its ways on] one after another
	back.resize(all)
	for k in all:
		back[k] = PackedInt32Array()
	for k in all:
		var out: Array = nav.edges[k]
		for g in out.size():
			back[int(out[g][0])].append_array([k, g])
	nav.back = back
	return true


## (Keep the cheapest hop to each span.)
static func _add(out: Array, best: Dictionary, i: int, to: int, cost: float, kind: int, launch: int, land: int, col := -1) -> void:
	if to == i or to < 0:
		return
	var e := [to, cost, kind, launch, land, col if col >= 0 else launch]
	if not best.has(to):
		best[to] = out.size()
		out.append(e)
	elif float(out[best[to]][1]) > cost:
		out[best[to]] = e


## Every hop out of span i: [to, cost, kind, launch cell x, land cell x, the column it rises in].
static func _edges_from(nav: Dictionary, f: PackedByteArray, wide: int, high: int, i: int) -> Array:
	var spans: Array = nav.spans
	var at: Dictionary = nav.at
	var out: Array = []
	var a: Array = spans[i]
	var ra: int = a[0]
	var a0: int = a[1]
	var a1: int = a[2]
	var best := {}  # to -> index in out
	# a slope's next step: just walked onto
	for dir: int in [-1, 1]:
		var e := a0 - 1 if dir < 0 else a1 + 1
		var end := a0 if dir < 0 else a1
		var rising := SLOPE_UP if dir > 0 else SLOPE_DOWN  # (going that way)
		for dy: int in [-1, 1]:
			var k := Vector2i(e, ra + dy)
			if at.has(k) and (_g(f, wide, high, e, ra + dy) | _g(f, wide, high, end, ra)) & SLOPES != 0:
				if (dy < 0 and _g(f, wide, high, e, ra - 1) & rising != 0) or (dy > 0 and _g(f, wide, high, end, ra) & rising == 0):
					_add(out, best, i, int(at[k]), 1.0, SLOPE, e, e)
	# walking off either end, and falling (straight, or drifting a cell or two outward)
	for dir: int in [-1, 1]:
		var e := a0 - 1 if dir < 0 else a1 + 1
		if (_g(f, wide, high, e, ra - 1) | _g(f, wide, high, e, ra)) & SOLID != 0:
			continue
		for drift in DROP_DRIFT + 1:
			var x: int = e + dir * drift
			if drift > 0 and (_g(f, wide, high, x, ra - 1) | _g(f, wide, high, x, ra)) & SOLID != 0:
				break
			var y := ra
			while y < high:
				var g := f[y * wide + x]
				if g & (SOLID | LEDGE | SLOPES) != 0 or (g & WATER != 0 and f[(y - 1) * wide + x] & WATER == 0):
					break
				if g & LAVA != 0:
					y = high  # (something that burns)
					break
				y += 1
			if y < high and at.has(Vector2i(x, y)):
				_add(out, best, i, int(at[Vector2i(x, y)]), absf(x - e) + (y - ra) * 0.5 + 1.0, WALK_OFF, e, x)
	var springs: Array[int] = []  # bounce blocks in this ledge
	for x in range(a0, a1 + 1):
		if f[ra * wide + x] & SPRING != 0:
			springs.append(x)
	# jumping to other spans: across gaps, and up (only the ones near enough to, up and down and across)
	var y0 := int(nav.y0)
	var rows: PackedInt32Array = nav.rows
	var side := maxi(STEP_OUT, BOUNCE_DRIFT if not springs.is_empty() else 0) + 1
	for j in range(rows[clampi(ra - maxi(KICK_UP, BOUNCE_UP), y0, int(nav.y1)) - y0], rows[mini(ra + 9, int(nav.y1)) - y0]):
		if j == i:
			continue
		var b: Array = spans[j]
		var b0: int = b[1]
		var b1: int = b[2]
		if b0 - a1 > JUMP_ACROSS + 1 or a0 - b1 > JUMP_ACROSS + 1:
			continue
		var rb: int = b[0]
		var up := ra - rb
		if up <= 0:  # across (same height or lower): a running jump off our end onto theirs
			var dir := 1 if b0 > a1 else -1 if b1 < a0 else 0
			if dir == 0:
				continue
			var e := a1 + 1 if dir > 0 else a0 - 1
			var land := b0 if dir > 0 else b1
			var gap := absi(land - e)
			if gap > JUMP_ACROSS - 1:
				continue
			var clear := true
			for y in range(maxi(ra - 2, 0), ra):
				for x in range(mini(e, land), maxi(e, land) + 1):
					if f[y * wide + x] & SOLID != 0:
						clear = false
						break
				if not clear:
					break
			if clear:
				_add(out, best, i, j, gap + 2.0 - up * 0.3, ACROSS, e, land)
			continue
		if b0 - a1 > side + 1 or a0 - b1 > side + 1:
			continue
		# up: a column to rise in - just past either end of a solid ledge, or under a one-way
		var cols: Array[Vector2i] = []
		if (f[rb * wide + b0] | f[rb * wide + b1]) & LEDGE != 0:
			for x: int in [clampi((a0 + a1) / 2, b0, b1), b0, b1]:
				if f[rb * wide + x] & LEDGE != 0:
					cols.append(Vector2i(x, x))
		cols.append(Vector2i(b0 - 1, b0))
		cols.append(Vector2i(b1 + 1, b1))
		for cl in cols:
			var c := cl.x
			var land := cl.y
			var near := clampi(c, a0, a1)
			var step_ok := absi(c - near) <= STEP_OUT  # (a plain jump or a kick; a bounce drifts further)
			if (not step_ok and springs.is_empty()) or c < 0 or c >= wide:
				continue
			if rb >= 1 and f[(rb - 1) * wide + land] & SOLID != 0:
				continue
			var clear := true
			for y in range(maxi(rb - 1, 0), ra):  # the column, from our height up to over theirs
				if y == rb and c == land:
					continue  # (the one-way itself: up through it)
				if f[y * wide + c] & SOLID != 0:
					clear = false
					break
			if clear and step_ok:
				for x in range(mini(c, near), maxi(c, near) + 1):  # out to the column, over our ledge
					if (_g(f, wide, high, x, ra - 1) | _g(f, wide, high, x, ra - 2)) & SOLID != 0:
						clear = false
						break
			if not clear:
				continue
			if up > PLAIN_UP and up <= BOUNCE_UP:  # a bounce block near enough under the column
				for n in springs:
					if absi(n - c) > BOUNCE_DRIFT:
						continue
					var shaft := true
					for y in range(maxi(rb - 1, 0), ra):
						if f[y * wide + n] & SOLID != 0 and not (y == rb and n == land):
							shaft = false
							break
					for x in range(mini(n, c), maxi(n, c) + 1):  # (drifting over to the column, up high)
						if _g(f, wide, high, x, rb - 1) & SOLID != 0:
							shaft = false
					if shaft or absi(n - c) <= 1:
						_add(out, best, i, j, absf(n - c) + up * 1.2 + 2.0, BOUNCE, n, land, c)
						break
			if not step_ok:
				continue
			if up <= PLAIN_UP:
				_add(out, best, i, j, absf(c - near) + absf(land - c) + up * 1.5 + 1.0, UP, c, land)
			elif c != land:  # higher: only with a wall under that end to kick off
				if _g(f, wide, high, land, rb + 1) & _g(f, wide, high, land, rb + 2) & _g(f, wide, high, land, rb + 3) & SOLID != 0:
					_add(out, best, i, j, absf(c - near) + up * 2.5 + 4.0, KICK, c, land)
	# a wide gap in one go: a double jump at a run (whether it makes it, it finds out when it wants to: _leaps)
	if nav.loose[i] == 0 and f[ra * wide + a0] & WATER == 0:
		for j in range(rows[clampi(ra - LEAP_UP, y0, int(nav.y1)) - y0], rows[mini(ra + 9, int(nav.y1)) - y0]):
			var b: Array = spans[j]
			var gap: int = maxi(int(b[1]) - a1, a0 - int(b[2])) - 1
			var up := ra - int(b[0])
			if gap < (4 if up > 0 else 5) or gap > LEAP_ACROSS + (-up if up > 0 else -up / 2) or best.has(j) or nav.loose[j] == 1 or f[int(b[0]) * wide + int(b[1])] & WATER != 0:
				continue
			var right := int(b[1]) > a1
			_add(out, best, i, j, gap * 1.2 + 4.0 + maxf(up, 0.0) * 1.5, LEAP, a1 + 1 if right else a0 - 1, int(b[1]) if right else int(b[2]), 0)
	for g: Array in out:  # (over some water: it's slow going)
		var s: Array = spans[g[0]]
		if f[int(s[0]) * wide + int(s[1])] & WATER != 0:
			g[1] = float(g[1]) + (int(s[2]) - int(s[1]) + 1) * 0.6
	return out


## How fast it's going after a run-up this long (px).
static func _run_up(d: float) -> float:
	var v := 0.0
	while d > 0.0 and v < Tuning.RUN_SPEED - 4.0:
		v = lerpf(v, Tuning.RUN_SPEED, Tuning.GROUND_ACCEL)
		d -= v / 60.0
	return v


## Whether the leap `g` off span `i` makes it: tried out in its head (BotRun.fly), as if nothing that drops away was there.
static func _leaps(nav: Dictionary, lv: Level, i: int, g: Array) -> bool:
	const T := float(Level.TILE)
	var a: Array = nav.spans[i]
	var b: Array = nav.spans[g[0]]
	var right := int(g[3]) > int(a[2])
	var dir := 1.0 if right else -1.0
	var from := Vector2((int(a[2]) + 1) * T - 6.0 if right else int(a[1]) * T + 6.0, int(a[0]) * T)
	var v := Vector2(dir * _run_up((int(a[2]) - int(a[1]) + 1) * T - 40.0), 0.0)
	var to := clampf((int(g[4]) + 0.5) * T + dir * 40.0, int(b[1]) * T + 16.0, (int(b[2]) + 1) * T - 16.0)
	var down := BotRun._down
	BotRun._down = _falls
	BotRun.plain_body()
	var ok := false
	for second: int in [32, 46, 53]:
		var r := BotRun.fly(lv, from, v, true, 18, second, to, true, [], NAN, int(b[0]) * T + 24.0)
		if r.has("land") and int(nav.at.get(Level.cell_of((r.land as Vector2) + Vector2(0.0, 6.0)), -1)) == int(g[0]):
			ok = true
			break
	BotRun._down = down
	return ok


## The moving platforms: from a ledge by one end of its way to one by the other.
static func _link_movers(lv: Level, spans: Array, at: Dictionary, edges: Array) -> void:
	for e: Variant in lv.entity_defs:
		if not e is Dictionary or str(e.get("type", "")) != "mover":
			continue
		var w := int(e.get("w", 3))
		var ends: Array = []
		for part: String in str(e.get("path", "0,0")).split(" ", false):
			var xy := part.split(",")
			if xy.size() < 2:
				continue
			var mx := float(e.get("x", 0)) + float(xy[0])
			var my := float(e.get("y", 0)) + float(xy[1])
			var near := {}  # span -> [how far, cell x]
			for y in range(int(my) - 3, int(my) + 5):
				for x in range(floori(mx) - 4, ceili(mx) + w + 4):
					var k := Vector2i(x, y)
					if at.has(k):
						var d := maxf(maxf(mx - x - 0.5, x + 0.5 - mx - w), 0.0) + absf(y - my) * 0.5
						if not near.has(at[k]) or d < float(near[at[k]][0]):
							near[at[k]] = [d, x]
			ends.append(near)
		for i in ends.size():
			for j in ends.size():
				if i == j:
					continue
				for a: int in ends[i]:
					for b: int in ends[j]:
						if a == b or (ends[i] as Dictionary).has(b):
							continue
						var known := false
						for g: Array in edges[a]:
							known = known or int(g[0]) == b
						if not known:
							edges[a].append([b, 14.0 + float(ends[i][a][0]) + float(ends[j][b][0]), RIDE, ends[i][a][1], ends[j][b][1], int(e.get("x", 0)) * 1000 + int(e.get("y", 0))])


## The span someone stands on (-1: none), on the map round `row`, with the map's signature.
static func span_at(lv: Level, at: Vector2) -> Vector2i:
	var nav := _nav(lv, int(at.y / Level.TILE))
	if nav.is_empty():
		return Vector2i(-1, 0)
	return Vector2i(_span_under(nav, lv, at.x, at.y + 4.0), int(nav.sig))


## About `d` px on along the way from `at` to `goal`, somewhere firm with room to stand: where someone showing the way waits.
## No way all the way there it knows: as far as it does know. Vector2.INF: nowhere.
static func on_the_way(lv: Level, at: Vector2, goal: Vector2, d: float) -> Vector2:
	const T := float(Level.TILE)
	var nav := _nav(lv, int(at.y / T))
	if nav.is_empty():
		return Vector2.INF
	var s := _span_under(nav, lv, at.x, at.y + 4.0)
	if s < 0:
		return Vector2.INF
	var to := _span_under(nav, lv, goal.x, goal.y + 4.0)
	if to < 0 or (s != to and _ways(nav, to, 1)[s] < 0):
		to = _furthest(nav, s, int(goal.x / T))
		if to == s:
			return Vector2.INF
	var ways := _ways(nav, to, 1)
	var x := at.x
	for k in 80:
		var span: Array = nav.spans[s]
		var off := goal.x
		var g: Array = []
		if s != to:
			if ways[s] < 0:
				return Vector2.INF
			g = nav.edges[s][ways[s]]
			off = (int(g[3]) + 0.5) * T
		var walk := absf(off - x)
		if s == to or (d <= walk and nav.loose[s] == 0 and int(span[2]) - int(span[1]) >= 2):
			x = clampf(move_toward(x, off, maxf(d, 40.0)), (int(span[1]) + 0.5) * T, (int(span[2]) + 0.5) * T)
			var y := lv.surface_y(x, int(span[0]) * T)
			return Vector2(x, y if is_finite(y) else int(span[0]) * T)
		x = (int(g[4]) + 0.5) * T
		d -= walk + absf(x - off) + 30.0  # (the jump counts too)
		s = int(g[0])
	return Vector2.INF


## The span that gets nearest to column `gx` of all those there's a way to from span `s`.
static func _furthest(nav: Dictionary, s: int, gx: int) -> int:
	var key := Vector2i(s, gx)
	if nav.routes.has(key):
		return nav.routes[key][0]
	var seen := {s: true}
	var on := PackedInt32Array([s])
	var best := s
	var best_d := maxi(maxi(int(nav.spans[s][1]) - gx, gx - int(nav.spans[s][2])), 0)
	var i := 0
	while i < on.size():
		for g: Array in nav.edges[on[i]]:
			var v := int(g[0])
			if seen.has(v):
				continue
			seen[v] = true
			on.append(v)
			var d := maxi(maxi(int(nav.spans[v][1]) - gx, gx - int(nav.spans[v][2])), 0)
			if d < best_d and nav.loose[v] == 0:
				best_d = d
				best = v
		i += 1
	nav.routes[key] = PackedInt32Array([best])
	return best


## A span's ends in px, and its top: [x0, x1, y].
static func span_box(lv: Level, span: Vector2i, at: Vector2) -> Array:
	var nav := _nav(lv, int(at.y / Level.TILE))
	if nav.is_empty() or int(nav.sig) != span.y or span.x < 0 or span.x >= nav.spans.size():
		return []
	var s: Array = nav.spans[span.x]
	return [float(s[1]) * Level.TILE, float(int(s[2]) + 1) * Level.TILE, float(s[0]) * Level.TILE]


## A person got from one span to another with no way known between them: now there is one.
static func learn(lv: Level, from: Vector2i, to: Vector2i, launch: float, land: float, at: Vector2) -> void:
	var nav := _nav(lv, int(at.y / Level.TILE))
	if nav.is_empty() or from.y != int(nav.sig) or to.y != from.y or from.x < 0 or to.x < 0 or from.x == to.x:
		return
	if _ways(nav, to.x, 0)[from.x] >= 0:
		return  # (there's a way it knows already)
	(nav.back[to.x] as PackedInt32Array).append_array([from.x, nav.edges[from.x].size()])
	nav.edges[from.x].append([to.x, 9.0 + absf(land - launch) / Level.TILE, LEARNT, int(launch / Level.TILE), int(land / Level.TILE), int(launch / Level.TILE)])
	nav.routes = {}
	nav.sure = {}


## A hop that didn't work out: dearer from now on, so another way's tried first if there is one.
static func blame(lv: Level, hop: Dictionary, at: Vector2) -> void:
	var nav := _nav(lv, int(at.y / Level.TILE))
	if nav.is_empty() or not hop.has("from") or int(hop.get("sig", 0)) != int(nav.sig):
		return
	for g: Array in nav.edges[int(hop.from)]:
		if int(g[0]) == int(hop.to):
			g[1] = float(g[1]) + 25.0
	nav.routes = {}
	nav.sure = {}


static func _span_under(nav: Dictionary, lv: Level, x: float, y: float) -> int:
	var c := Level.cell_of(Vector2(x, y))
	if lv.ch_str(c.x, c.y) == "w" or (not nav.at.has(c) and lv.ch_str(c.x, c.y - 1) == "w"):  # (in the water, or on the bottom: the top of it)
		var top := Vector2i(c.x, c.y if lv.ch_str(c.x, c.y) == "w" else c.y - 1)
		while lv.ch_str(top.x, top.y - 1) == "w":
			top.y -= 1
		if nav.at.has(top):
			return int(nav.at[top])
	if not nav.at.has(c):  # (right at the end of one, half off it: still on that one, not the step under it)
		for dx: int in [-1, 1]:
			var k := Vector2i(c.x + dx, c.y)
			if nav.at.has(k) and absf(x - (k.x + 0.5) * Level.TILE) < Level.TILE * 0.5 + Tuning.BODY_W * 0.5 + 2.0:
				return int(nav.at[k])
	for dy in 3:  # (standing on it, or just over it)
		var k := Vector2i(c.x, c.y + dy)
		if nav.at.has(k):
			return int(nav.at[k])
	for dx in [-1, 1]:
		var k := Vector2i(c.x + dx, c.y)
		if nav.at.has(k):
			return int(nav.at[k])
	return -1


## The hop from span `from` on the way to `to` (-1: no way): _ways, and any leaps on the way tried out first (once each), so
## nobody's sent to the edge of a gap they can't clear.
static func _way(nav: Dictionary, lv: Level, from: int, to: int, how: int) -> int:
	var ways := _ways(nav, to, how)
	if how & 1 == 0:
		return ways[from]
	var key := (to * 4 + how) * 8192 + from
	if nav.sure.has(key):
		return ways[from]
	var at := from
	while at != to:
		var k := ways[at]
		if k < 0:
			return -1
		var g: Array = nav.edges[at][k]
		if int(g[2]) == LEAP and int(g[5]) == 0:
			if _leaps(nav, lv, at, g):
				g[5] = 1
			else:  # (it doesn't: that's no way, then)
				g[1] = INF
				nav.routes = {}
				nav.sure = {}
				ways = _ways(nav, to, how)
				at = from
				continue
		at = int(g[0])
	nav.sure[key] = true
	return ways[from]


## Which of each span's hops starts the cheapest way from there to span `to` (-1: no way there): worked out backwards from
## `to`, for all of them at once, so everyone after the same person shares it. (No hop costs less than 1: the spans are
## taken in order of how far off they are, a whole number at a time.) `how`: 1, leaps too; 2, nothing that drops away.
static func _ways(nav: Dictionary, to: int, how: int) -> PackedInt32Array:
	var key := to * 4 + how
	if nav.routes.has(key):
		return nav.routes[key]
	if nav.routes.size() > 64:
		nav.routes.clear()
		nav.sure.clear()
	var n: int = nav.spans.size()
	var far := PackedFloat32Array()
	far.resize(n)
	far.fill(INF)
	var way := PackedInt32Array()
	way.resize(n)
	way.fill(-1)
	far[to] = 0.0
	var steps: Array[PackedInt32Array] = [PackedInt32Array([to])]
	var b := 0
	while b < steps.size():
		for u in steps[b]:
			if int(far[u]) != b or (how & 2 != 0 and u != to and nav.loose[u] == 1):
				continue  # (it turned out nearer than this)
			var on: PackedInt32Array = nav.back[u]
			for k in range(0, on.size(), 2):
				var v := on[k]
				var g: Array = nav.edges[v][on[k + 1]]
				if how & 1 == 0 and int(g[2]) == LEAP:
					continue
				var d := far[u] + float(g[1])
				if d < far[v]:
					far[v] = d
					way[v] = on[k + 1]
					var s := int(d)
					while steps.size() <= s:
						steps.append(PackedInt32Array())
					steps[s].append(v)
		b += 1
	nav.routes[key] = way
	return way
