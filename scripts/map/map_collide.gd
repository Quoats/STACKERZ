class_name MapCollide extends RefCounted

## Where the players can go in 3D (an island, an arena, a level's 3D section), by plain sums instead of physics contacts.
## The browser build and the download round physics contacts (a landing, sliding along a wall, a corner, a
## slope's triangles) a hair apart, and online that grows into a desync; sums on the same numbers come out
## the same everywhere. So these players never touch a physics body: move() carries them by their velocity
## against
##   - the arena's blocks and floor (MapBlocks: solid, one-way ledges, crumble, bounce, glass), or
##   - the island ground itself: each cell a column up to its top, flat or sloped (MapData.corners, the
##     same corners the terrain mesh is built from), and
##   - the banks down into the water (MapShores.banks: a cell's little slopes, as they're drawn), and
##   - sloped roofs (MapBuilder.slope_collider), and
##   - every other box in the world on a layer the player meets: ? boxes, props, gates, boss arena walls,
##     a boss's back, crumble slabs.
## Balls, enemies and the like still use the physics bodies.

const R := 0.3            # a player's half width (their capsule's radius)
const EPS := 0.002        # touching, not inside (past the 1/4096 grid players snap to online)
const SUB := 0.2          # a move goes in steps no longer than this (nothing thin is skipped)
const SNAP_DOWN := 0.4    # walking off a step this low keeps you on the floor (floor_snap_length)
const TERRAIN := 2        # a box's kind: 0 solid, 1 one-way ledge, 2 a ground column (its top sloped)
## Relief (MapData.relief): ground steeper than this (its normal's up part) is a rock face - walked into, not up,
## and stood on it you slide down (MapBuilder.CLIFF_NY draws it as rock).
const STEEP_NY := 0.62
const STEEP_LIP := 0.12   # (a rise this small still steps up, steep or not: a crease between two cells)
const SLIDE := 7.0        # how fast a rock face slides you down it (units a second, along the ground)
## How far down the ground columns go (world y): far under the sea's floor and the deepest pond's, and clear over an
## island's hidden cave down below (MapCave).
const COLUMN_FLOOR := -30.0

var map: Node
var blocks: MapBlocks = null   # an arena's blocks (and its floor), or none
var carry: MapCarry = null     # the loose props lying about (boxes while they rest)
var terrain := false           # the island ground as columns (an island, a level's section)
var _clings := false           # its steep faces are walked on, each with its own up (_cling): the AntiGrav rule
var _can_cling := false        # ...if there are any; a party game's stay walls
var _mouth := Vector2i(-1, -1) # the hidden cave's way in: its pond's bank is open under _mouth_top there
var _mouth_top := 0.0
var _banks: Dictionary = {}    # water cell -> its bank's little columns (made from MapShores.banks when first met)
var _corners: Dictionary = {}  # Vector2i cell -> PackedFloat32Array: its four top corners (world y)
var _columns: Dictionary = {}  # Vector2i cell -> its ground column's box, made once (_boxes_in hands out the same one)
var _relief := false           # the island has relief: its steep slopes are rock faces
var _extras: Array = []        # [CollisionShape3D]: the world's other boxes
var _seen: Dictionary = {}     # CollisionShape3D -> true (in _extras)
var _kids := -1                # the world's child count when last looked (new bodies: walls, a back)
var _fixed: Dictionary = {}    # Vector2i cell -> [[x0, y0, z0, x1, y1, z1, 0, layer, shape]]: props that never move


func _init(p_map: Node, p_blocks: MapBlocks, p_terrain: bool) -> void:
	map = p_map
	blocks = p_blocks
	terrain = p_terrain
	if terrain:
		var md: MapData = map.map
		md.keep_shape()
		_relief = md.has_relief()
		_can_cling = _relief and map.game == null
		_clings = _can_cling and bool(Session.rule("anti_grav"))
		for z in md.depth:
			for x in md.width:
				var g := md.ground_at(x, z)
				if g == "." or g == MapData.CRUMBLE:  # (as MapBuilder.terrain: a crumble cell is its own slab)
					continue
				var k := md.corners(x, z)
				_corners[Vector2i(x, z)] = PackedFloat32Array([k[0] * MapData.STEP, k[1] * MapData.STEP,
					k[2] * MapData.STEP, k[3] * MapData.STEP])
				var c: PackedFloat32Array = _corners[Vector2i(x, z)]
				_columns[Vector2i(x, z)] = [x * MapData.CELL, COLUMN_FLOOR, z * MapData.CELL, (x + 1) * MapData.CELL,
					maxf(maxf(c[0], c[1]), maxf(c[2], c[3])), (z + 1) * MapData.CELL, TERRAIN, c, minf(minf(c[0], c[1]), minf(c[2], c[3]))]
		if MapBuilder.SHORES:
			var sea: bool = map.get("open_sea") == true  # (a small map's sea is a splash: nothing to stand on)
			var cave: MapCave = map.get("cave")
			var drawn := MapShores.banks(md)
			for bc: Vector2i in drawn:
				if sea or bool(drawn[bc][2]):
					_banks[bc] = drawn[bc]
			if cave != null:
				_mouth = cave.mouth_cell
				_mouth_top = cave.mouth.y + MapCave.MOUTH_H + 0.3


## A water cell's bank as columns, a quad each, sloped as drawn (the flat bottom of a pool: its own column does).
func _bank_columns(c: Vector2i, made: Array) -> Dictionary:
	var hs: PackedFloat32Array = made[0]
	var n := MapShores.SUB
	var size := MapData.CELL / n
	var bed := float(_columns[c][4]) if _columns.has(c) and float(_columns[c][4]) == float(_columns[c][8]) else -INF  # (a flat one)
	var out: Array = []
	for j in n:
		for i in n:
			var k := PackedFloat32Array([hs[j * (n + 1) + i], hs[j * (n + 1) + i + 1], hs[(j + 1) * (n + 1) + i + 1], hs[(j + 1) * (n + 1) + i],
				float(int(made[1]) >> (j * n + i) & 1)])
			var high := maxf(maxf(k[0], k[1]), maxf(k[2], k[3]))
			if c == _mouth and high <= _mouth_top:
				continue
			if high > bed + 0.01:
				out.append([c.x * MapData.CELL + i * size, COLUMN_FLOOR if c != _mouth else _mouth_top, c.y * MapData.CELL + j * size, c.x * MapData.CELL + (i + 1) * size,
					high, c.y * MapData.CELL + (j + 1) * size, TERRAIN if c != _mouth else 0, k, minf(minf(k[0], k[1]), minf(k[2], k[3]))])
	return {"cols": out}


## The bank's (or the shore's) height at x, z, world y; -INF where there's none.
func bank_y(x: float, z: float) -> float:
	var c := Vector2i(floori(x / MapData.CELL), floori(z / MapData.CELL))
	var made: Variant = _banks.get(c)
	if made == null:
		return -INF
	if made is Array:
		made = _bank_columns(c, made)
		_banks[c] = made
	for b: Array in made.cols:
		if x >= float(b[0]) and x < float(b[3]) and z >= float(b[2]) and z < float(b[5]):
			return _top(b, x, z)
	return _top(_columns[c], x, z) if _columns.has(c) else -INF


## Its players move by these sums from now on (a player who drops in is picked up on their first tick).
func adopt() -> void:
	var on := _can_cling and bool(Session.rule("anti_grav"))  # (the AntiGrav rule, changed any time: on every machine the same tick)
	if on != _clings:
		_clings = on
		if not on:
			for p: MapPlayer in (map.bodies() if map.has_method(&"bodies") else map.players):
				p.stand_up()
	for p: MapPlayer in (map.bodies() if map.has_method(&"bodies") else map.players):
		if p.box_world != self:
			p.box_world = self
			p.box_hits = 0


## Everything a throw could meet between `a` and `b` and round about, looked up once for several steps of its path
## (flight_hit's `had`; only for showing where it'll go: MapThrowHints).
func flight_boxes(a: Vector3, b: Vector3, h: float, mask: int) -> Array:
	return _boxes_in(minf(a.x, b.x) - R - 0.5, minf(a.y, b.y) - 0.5, minf(a.z, b.z) - R - 0.5,
		maxf(a.x, b.x) + R + 0.5, maxf(a.y, b.y) + h + 0.5, maxf(a.z, b.z) + R + 0.5, mask)


## A flight from feet `a` to feet `b` (one step of a throw's arc): where the body first comes down on
## something on the way ({at: its feet there, floor: true}), or stops against a wall ({at: the last clear spot,
## floor: false}); null when the way is clear. The same boxes and sums move() uses, so the arc lands where the
## throw will.
func flight_hit(a: Vector3, b: Vector3, h: float, mask: int, had: Variant = null) -> Variant:
	var near: Array = had if had != null else _boxes_in(minf(a.x, b.x) - R - 0.5, minf(a.y, b.y) - 0.5, minf(a.z, b.z) - R - 0.5,
		maxf(a.x, b.x) + R + 0.5, maxf(a.y, b.y) + h + 0.5, maxf(a.z, b.z) + R + 0.5, mask)
	if _blocked(near, a.x, a.y, a.z, h):  # (let go of right by something, touching it - a bank, a step: from beside or on top of it)
		var free := _out_of(near, a.x, a.y, a.z, h)
		b += free - a
		a = free
	var n := maxi(1, ceili(a.distance_to(b) / SUB))
	var prev := a
	for i in range(1, n + 1):
		var q := a.lerp(b, float(i) / n)
		if q.y <= prev.y:
			var top := _floor_under(near, q.x, prev.y + EPS, q.z, prev.y - q.y + EPS * 2.0)
			if top > -INF:
				return {at = Vector3(q.x, top, q.z), floor = true}
		if _blocked(near, q.x, q.y, q.z, h):
			return {at = prev, floor = false}
		prev = q
	return null


## Moves `p` by its velocity over `dt`, the way move_and_slide would: along x, then z, then y, in short
## steps; a blocked side stops that way's speed (a wall), a landing stops the fall (the floor), a bump stops
## the rise (a ceiling). Ledges only hold you from above. Steps up to STEP_UP are walked up (slopes too),
## drops up to SNAP_DOWN stepped down. Sets p.box_hits / p.box_wall for grounded(), walled(), ceiled(), wall_n().
func move(p: MapPlayer, dt: float) -> void:
	if _clings and _cling(p, dt):
		return
	var h := _height(p)
	var x := p.global_position.x
	var y := p.global_position.y - MapPlayer.FEET  # (the feet: the body runs from y to y + h)
	var z := p.global_position.z
	var vx := p.velocity.x
	var vy := p.velocity.y
	var vz := p.velocity.z
	var was_floor := p.box_hits & 1 != 0
	var hits := 0
	var wall := Vector3.ZERO
	var mx := vx * dt
	var my := vy * dt
	var mz := vz * dt
	var step_max := p.step_max  # (STEP_UP; more for a swimmer climbing out onto a bank)
	var reach := absf(mx) + absf(my) + absf(mz) + step_max + SNAP_DOWN + 0.4  # (+ room for a push out of something)
	# Only the boxes the body can touch on its way: it stays between x and x + mx (and z, z + mz), plus a slide down a
	# rock face at the end. A box clear of that strip fails every test below on x or z alone, so leaving it out changes
	# nothing - it only spares the sums. (None of the tests minds what order the boxes come in, but _out_of does: inside
	# something, everything round about is looked up, in the order it always was.)
	var pad := R + SLIDE * dt + 0.01
	var near := _boxes_in(minf(x, x + mx) - pad, y - reach, minf(z, z + mz) - pad, maxf(x, x + mx) + pad, y + h + reach,
		maxf(z, z + mz) + pad, p.collision_mask)
	var at := Vector3(x, y, z)
	if _blocked(near, x, y, z, h):  # (pushed or put inside something: out the shortest way first)
		near = _boxes_in(x - R - reach, y - reach, z - R - reach, x + R + reach, y + h + reach, z + R + reach, p.collision_mask)
		at = _out_of(near, x, y, z, h)
	x = at.x
	y = at.y  # (rounded as a Vector3 rounds it, in or out of something)
	z = at.z
	var n := maxi(1, ceili(maxf(absf(mx), maxf(absf(my), absf(mz))) / SUB))
	var can_step := was_floor or vy <= 0.5
	for s in n:
		for axis in 2:  # x, then z
			var m := (mx if axis == 0 else mz) / n
			if m == 0.0:
				continue
			var nx := x + (m if axis == 0 else 0.0)
			var nz := z + (m if axis == 1 else 0.0)
			var stop := INF if m > 0.0 else -INF  # the nearest blocking face
			var rise := 0.0                        # how high the blocking tops are over the feet
			for b: Array in near:
				if b[6] == 1 or not _overlaps(b, nx, y, nz, h):
					continue
				var face: float = (float(b[0]) - R if m > 0.0 else float(b[3]) + R) if axis == 0 \
					else (float(b[2]) - R if m > 0.0 else float(b[5]) + R)
				stop = minf(stop, face) if m > 0.0 else maxf(stop, face)
				rise = maxf(rise, _top(b, nx, nz) - y)
			if stop == INF or stop == -INF:
				x = nx
				z = nz
				continue
			if can_step and rise > 0.0 and (rise <= step_max or _clings and rise < CLING_RISE and _face_on(nx, nz, y, rise)) \
					and not _blocked(near, nx, y + rise, nz, h) and (_clings or rise > MapPlayer.STEP_UP or not (_relief and rise > STEEP_LIP and _steep(nx, nz, y + rise))):
				x = nx  # (a low step or a slope: up onto it)
				z = nz
				y += rise
				if vy <= 0.5:  # (walking: on it. Jumping up a slope: lifted, the jump goes on)
					vy = 0.0
					my = 0.0
					hits |= 1
				continue
			if axis == 0:
				x = maxf(stop, x) if m > 0.0 else minf(stop, x)  # (never back past where it was)
				vx = 0.0
				mx = 0.0
				wall = Vector3(-signf(m), 0, 0)
			else:
				z = maxf(stop, z) if m > 0.0 else minf(stop, z)
				vz = 0.0
				mz = 0.0
				wall = Vector3(0, 0, -signf(m))
			hits |= 2
		if my != 0.0:
			var m := my / n
			var ny := y + m
			if m < 0.0:
				var top := -INF
				for b: Array in near:  # (a ledge only if the feet were on or over its top)
					if (b[6] != 1 or y >= float(b[4]) - EPS) and _overlaps(b, x, ny, z, h):
						top = maxf(top, _top(b, x, z))
				if top > -INF:
					ny = top
					vy = 0.0
					my = 0.0
					hits |= 1
			else:
				var under := INF
				for b: Array in near:
					if b[6] == 0 and _overlaps(b, x, ny, z, h):
						under = minf(under, float(b[1]))
				if under < INF:
					ny = maxf(under - h, y)
					vy = minf(vy, 0.0)
					my = 0.0
					hits |= 4
			y = ny
	if hits & 1 == 0 and vy <= 0.0:
		var top := _floor_under(near, x, y, z, EPS)  # standing (touching a top), or a low step down
		if top == -INF and was_floor:
			top = _floor_under(near, x, y, z, SNAP_DOWN)
		if top > -INF:
			y = top
			vy = 0.0
			hits |= 1
	if _relief and not _clings and hits & 1 != 0:  # (on a rock face: no footing - down it you go)
		var down := _downhill(x, z, y)
		if down != Vector3.ZERO:
			hits &= ~1
			var sx := x + down.x * SLIDE * dt
			var sz := z + down.z * SLIDE * dt
			if not _blocked(near, sx, y + 0.05, sz, h):
				x = sx
				z = sz
	p.global_position = Vector3(x, y + MapPlayer.FEET, z)
	p.velocity = Vector3(vx, vy, vz)
	p.box_hits = hits
	p.box_wall = wall if hits & 2 != 0 else Vector3.ZERO


# --- Steep faces, each with its own up ----------------------------------------------------------------------------
# On an island, ground steeper than TILT_FROM turns whoever walks onto it: their up eases round to the way the face
# looks, and they walk, run, jump and stand in stacks on it as if it were flat. In the air by it, gravity pulls to the
# face; more than CLING_UP away from the ground, or over none, it turns back to straight down.
const TILT_FROM := 0.85     # the ground's normal's up part where the turn begins (about 32 degrees) ...
const TILT_FULL := STEEP_NY # ... and where it's all the way round
const TILT_EASE := 0.16     # of the way each tick, on the ground
const TILT_AIR := 0.07      # ... in the air
const CLING_UP := 6.0       # world units over the ground
const CLING_RISE := 1.3     # how high over the feet a face can come up in one short step and still be landed on
const CLING_GAP := 0.3      # feet this near the ground (a push, a rounding) are still on it


func _cell(q: Vector3) -> Vector2i:
	return Vector2i(floori(q.x / MapData.CELL), floori(q.z / MapData.CELL))


## Cell c's ground at q's x and z (held to the cell's own edges), world y.
func _surf(c: Vector2i, q: Vector3) -> float:
	return _surface(_corners[c], clampf(q.x / MapData.CELL - c.x, 0.0, 1.0), clampf(q.z / MapData.CELL - c.y, 0.0, 1.0))


## The normal of cell c's triangle at q.
func _facet(c: Vector2i, q: Vector3) -> Vector3:
	var k: PackedFloat32Array = _corners[c]
	var dx: float
	var dz: float
	if clampf(q.x / MapData.CELL - c.x, 0.0, 1.0) >= clampf(q.z / MapData.CELL - c.y, 0.0, 1.0):
		dx = (k[1] - k[0]) / MapData.CELL
		dz = (k[2] - k[1]) / MapData.CELL
	else:
		dx = (k[2] - k[3]) / MapData.CELL
		dz = (k[3] - k[0]) / MapData.CELL
	return Vector3(-dx, 1.0, -dz).normalized()


## The up someone on the ground at q should have: the faces round there averaged (no jolt from one to the next),
## straight up on gentle ground.
func _up_at(q: Vector3) -> Vector3:
	var n := Vector3.ZERO
	for off: Vector3 in [Vector3.ZERO, Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]:
		var at := q + off
		var c := _cell(at)
		if _corners.has(c):
			n += _facet(c, at) * (2.0 if off == Vector3.ZERO else 1.0)
	if n == Vector3.ZERO:
		return Vector3.UP
	n = n.normalized()
	var k := clampf((TILT_FROM - n.y) / (TILT_FROM - TILT_FULL), 0.0, 1.0)
	return Vector3.UP if k <= 0.0 else Vector3.UP.lerp(n, k).normalized()


static func _ease_up(u: Vector3, want: Vector3, k: float) -> Vector3:
	return want if u.dot(want) > 0.9998 else u.lerp(want, k).normalized()


## The up of someone in the air at feet q with up u, a tick on (a throw's arc goes by it too: MapThrowHints).
func air_up(u: Vector3, q: Vector3) -> Vector3:
	if u == Vector3.UP or not _clings:
		return u
	for i in 16:  # (the ground it's falling to: down along its own up, not under it - off a steep face that's far below)
		var foot := q - u * (CLING_UP * i / 15.0)
		var c := _cell(foot)
		if _corners.has(c) and foot.y <= _surf(c, foot) + EPS:
			return _ease_up(u, _up_at(foot), TILT_AIR)
	return _ease_up(u, Vector3.UP, TILT_AIR)


## The ground at x, z is a steep face that comes up `rise` over feet at y, and runs on from where they are: not the side
## of a ledge.
func _face_on(x: float, z: float, y: float, rise: float) -> bool:
	var q := Vector3(x, y, z)
	var c := _cell(q)
	if not _corners.has(c) or absf(_surf(c, q) - y - rise) > 0.05 or _facet(c, q).y >= TILT_FULL:
		return false
	var k: PackedFloat32Array = _corners[c]
	return minf(minf(k[0], k[1]), minf(k[2], k[3])) - y <= MapPlayer.STEP_UP


## A prop (anything but the ground) where a body with up u would stand, its feet at q. What it can step on doesn't count.
func _prop_at(near: Array, q: Vector3, u: Vector3, h: float) -> bool:
	var head := q + u * h
	var foot := q + u * MapPlayer.STEP_UP * 0.5
	var lo := Vector3(minf(foot.x, head.x) - R * u.y, minf(foot.y, head.y), minf(foot.z, head.z) - R * u.y)
	var hi := Vector3(maxf(foot.x, head.x) + R * u.y, maxf(foot.y, head.y), maxf(foot.z, head.z) + R * u.y)
	for b: Array in near:
		if b[6] == 0 and hi.x > float(b[0]) and lo.x < float(b[3]) and hi.y > float(b[1]) and lo.y < float(b[4]) \
				and hi.z > float(b[2]) and lo.z < float(b[5]):
			return true
	return false


var _gentle := {}  # cell -> nothing steep in it or next to it (its ground never tilts anyone)


## Is the ground in cell c and the eight round it all gentle? Then _up_at anywhere in c is straight up, and so is
## what's a step ahead: no need to work either out.
func _is_gentle(c: Vector2i) -> bool:
	var known: Variant = _gentle.get(c)
	if known != null:
		return known
	var ok := true
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var o := c + Vector2i(dx, dz)
			if _corners.has(o):
				for f in 2:  # (its two triangles)
					ok = ok and _facet(o, Vector3((o.x + (0.75 if f == 0 else 0.25)) * MapData.CELL, 0.0,
						(o.y + (0.25 if f == 0 else 0.75)) * MapData.CELL)).y >= TILT_FROM
	_gentle[c] = ok
	return ok


## One tick of someone on (or by) a steep face. False: nothing steep about it, move() has them.
func _cling(p: MapPlayer, dt: float) -> bool:
	var u := p.ground_up
	var at := p.feet_at()
	var c := _cell(at)
	if u == Vector3.UP and absf(p.velocity.x) + absf(p.velocity.z) < MapData.CELL / dt * 0.9 and _is_gentle(c):
		return false  # (nearly everyone, nearly always)
	var land := _corners.has(c)
	var on := land and p.box_hits & 1 != 0 and p.velocity.y <= 0.5 and absf(at.y - _surf(c, at)) < CLING_GAP
	if u == Vector3.UP:
		if not on:
			return false
		var ahead := at + Vector3(p.velocity.x, 0.0, p.velocity.z) * dt
		var ca := _cell(ahead)
		if _facet(c, at).y >= TILT_FROM and _up_at(at) == Vector3.UP \
				and not (_corners.has(ca) and _facet(ca, ahead).y < TILT_FROM and _surf(ca, ahead) > at.y):
			return false
	var h := _height(p)
	var way := p.turned(Vector3(p.velocity.x, 0.0, p.velocity.z) if on else p.velocity)
	var far := way.length() * dt
	var pad := Vector3.ONE * (far + h + 1.0)
	var near := _boxes_in(at.x - pad.x, at.y - pad.y, at.z - pad.z, at.x + pad.x, at.y + pad.y, at.z + pad.z, p.collision_mask)
	near = near.filter(func(b: Array) -> bool: return b[6] == 0)
	var stuck := _prop_at(near, at, u, h)  # (already in one, turning: free to walk out)
	var hits := 0
	var wall := Vector3.ZERO
	var n := maxi(1, ceili(far / SUB))
	var step := far / n
	if on:
		at.y = _surf(c, at)
		hits = 1
		if far > 0.0001:
			var d := way.normalized()
			for s in n:
				var nrm := _facet(c, at)
				var t := d - nrm * d.dot(nrm)
				if t.length_squared() < 0.0001:
					break
				t = t.normalized() * step
				var went := false
				for go: Vector3 in [t, Vector3(t.x, 0, 0), Vector3(0, 0, t.z)]:  # (stopped by something: along it)
					var q := at + go
					var c2 := _cell(q)
					if not _corners.has(c2):  # (off the island's edge)
						at = q
						hits = 0
						went = true
						break
					if c2 != c:
						var rise := _surf(c2, Vector3(clampf(q.x, c.x * MapData.CELL, (c.x + 1) * MapData.CELL), 0.0,
							clampf(q.z, c.y * MapData.CELL, (c.y + 1) * MapData.CELL))) - _surf(c, q)
						if rise > MapPlayer.STEP_UP:
							continue  # (a ledge's side)
						if rise < -SNAP_DOWN * 2.0:  # (off a ledge)
							at = q
							hits = 0
							went = true
							break
					q.y = _surf(c2, q)
					if not stuck and _prop_at(near, q, u, h):
						continue
					at = q
					c = c2
					went = true
					break
				if not went:
					hits |= 2
					wall = p.unturned(-t).normalized()
					p.velocity.x = 0.0
					p.velocity.z = 0.0
					break
				if hits == 0:
					break
		p.velocity.y = 0.0
		if hits & 1 != 0:
			p.set_up(_ease_up(u, _up_at(at), TILT_EASE), at)
		else:
			p.set_up(u, at)
	else:
		var rising := p.velocity.y > 0.5
		for s in n:
			var q := at + way * (dt / n)
			if not stuck and _prop_at(near, q, u, h):  # (into a prop: gravity's its own again, down it falls)
				p.velocity = Vector3(0.0, minf(p.turned(p.velocity).y, 0.0), 0.0)
				p.set_up(Vector3.UP, at)
				p.box_hits = 0
				p.box_wall = Vector3.ZERO
				return true
			var c2 := _cell(q)
			if _corners.has(c2):
				var y := _surf(c2, q)
				if q.y <= y + EPS:
					if (y - q.y) * _facet(c2, q).y > MapPlayer.STEP_UP:  # (a ledge's side)
						hits |= 2
						wall = p.unturned(Vector3(-way.x, 0.0, -way.z)).normalized()
						p.velocity.x = 0.0
						p.velocity.z = 0.0
						break
					q.y = y
					if not rising:  # (landed; jumping up along it: lifted, the jump goes on)
						at = q
						hits = 1
						p.velocity.y = 0.0
						break
			at = q
		if hits & 1 != 0:
			p.set_up(_ease_up(u, _up_at(at), TILT_EASE), at)
		else:
			var u2 := air_up(u, at)
			if u2 != u:  # (its speed in the world the same as its up turns)
				var w := p.turned(p.velocity)
				p.set_up(u2, at)
				p.velocity = p.unturned(w)
			else:
				p.set_up(u, at)
	p.box_hits = hits
	p.box_wall = wall if hits & 2 != 0 else Vector3.ZERO
	return true


## Where a flight by a steep face, from feet `a` to `b`, comes down on the ground (null: it doesn't).
func face_hit(a: Vector3, b: Vector3) -> Variant:
	var c := _cell(b)
	if not _corners.has(c) or b.y > _surf(c, b) + EPS:
		return null
	return {at = Vector3(b.x, _surf(c, b), b.z), floor = true}


## The ground at x, z is a rock face (its triangle too steep) and it's the ground itself the feet are at `y` on.
func _steep(x: float, z: float, y: float) -> bool:
	return _downhill(x, z, y) != Vector3.ZERO


## Down a rock face (flat, unit length) when the feet at `y` are on one at x, z; else zero.
func _downhill(x: float, z: float, y: float) -> Vector3:
	var c := Vector2i(floori(x / MapData.CELL), floori(z / MapData.CELL))
	if not _corners.has(c):
		return Vector3.ZERO
	var k: PackedFloat32Array = _corners[c]
	var u := clampf(x / MapData.CELL - c.x, 0.0, 1.0)
	var v := clampf(z / MapData.CELL - c.y, 0.0, 1.0)
	if absf(_surface(k, u, v) - y) > 0.08:
		return Vector3.ZERO  # (standing on something else: a prop, a block)
	var dx: float
	var dz: float
	if u >= v:  # (the triangle's slope: height per unit east, per unit south)
		dx = (k[1] - k[0]) / MapData.CELL
		dz = (k[2] - k[1]) / MapData.CELL
	else:
		dx = (k[2] - k[3]) / MapData.CELL
		dz = (k[3] - k[0]) / MapData.CELL
	var ny := 1.0 / sqrt(1.0 + dx * dx + dz * dz)
	if ny >= STEEP_NY:
		return Vector3.ZERO
	var flat := sqrt(dx * dx + dz * dz)
	return Vector3(-dx / flat, 0.0, -dz / flat)


## Shoves `p` sideways by `motion` (a conveyor, a push), stopped by what's in the way; its hits stay as they were.
func slide(p: MapPlayer, motion: Vector3) -> void:
	var h := _height(p)
	var x := p.global_position.x
	var y := p.global_position.y - MapPlayer.FEET
	var z := p.global_position.z
	var near := _boxes_in(x - R - 1.0, y - 1.0, z - R - 1.0, x + R + 1.0, y + h + 1.0, z + R + 1.0, p.collision_mask)
	for axis in 2:
		var m := motion.x if axis == 0 else motion.z
		var nx := x + (m if axis == 0 else 0.0)
		var nz := z + (m if axis == 1 else 0.0)
		if m != 0.0 and not _blocked(near, nx, y, nz, h):
			x = nx
			z = nz
	p.global_position = Vector3(x, y + MapPlayer.FEET, z)


## The player's body height now (shorter crouched, sliding, rolling); its feet stay put (_set_collider_height).
static func _height(p: MapPlayer) -> float:
	var cap := p.shape.shape as CapsuleShape3D
	return cap.height if cap != null else MapPlayer.BODY_HEIGHT


## Box b's top for a body at x, z (a ground column's: its slope under the body's middle - see below).
func _top(b: Array, x: float, z: float) -> float:
	if b.size() < 9 or float(b[8]) == float(b[4]):  # (a box, or flat ground: its top is its top)
		return float(b[4])
	# A slope is stood on at the body's middle (where its figure's feet are), not its uphill corner. A cell the
	# body's middle is in: its surface there. A cell beside it the footprint reaches into: its slope carried on to the
	# middle, but never over its own edge nearest the middle - so ground that runs smoothly on from cell to cell is
	# stood on where it is, and a step up (a higher cell, a wall) still stops the body at its side.
	var k: PackedFloat32Array = b[7]
	var u := (x - float(b[0])) / (float(b[3]) - float(b[0]))
	var v := (z - float(b[2])) / (float(b[5]) - float(b[2]))
	var uc := clampf(u, 0.0, 1.0)
	var vc := clampf(v, 0.0, 1.0)
	var at_edge := _surface(k, uc, vc)
	if uc == u and vc == v:
		return at_edge
	var on: float
	if k.size() > 4 and k[4] > 0.5:  # (split the other way)
		on = k[0] + u * (k[1] - k[0]) + v * (k[3] - k[0]) if uc + vc <= 1.0 else k[2] + (1.0 - u) * (k[3] - k[2]) + (1.0 - v) * (k[1] - k[2])
	else:
		on = k[0] + u * (k[1] - k[0]) + v * (k[2] - k[1]) if uc >= vc else k[0] + v * (k[3] - k[0]) + u * (k[2] - k[3])
	return minf(on, at_edge)


## A cell's top at (u, v) across it (0..1), on its two triangles (as MapData.surface_y and the mesh); a fifth number over
## a half: split from its north-east corner to its south-west (a bank's quad, a spire's).
static func _surface(k: PackedFloat32Array, u: float, v: float) -> float:
	if k.size() > 4 and k[4] > 0.5:
		if u + v <= 1.0:
			return k[0] + u * (k[1] - k[0]) + v * (k[3] - k[0])
		return k[2] + (1.0 - u) * (k[3] - k[2]) + (1.0 - v) * (k[1] - k[2])
	if u >= v:
		return k[0] + u * (k[1] - k[0]) + v * (k[2] - k[1])
	return k[0] + v * (k[3] - k[0]) + u * (k[2] - k[3])


## The body (feet at y, h high) is inside box b, past touching.
func _overlaps(b: Array, x: float, y: float, z: float, h: float) -> bool:
	if not (x - R < float(b[3]) - EPS and x + R > float(b[0]) + EPS and z - R < float(b[5]) - EPS and z + R > float(b[2]) + EPS):
		return false
	if not y + h > float(b[1]) + EPS:
		return false
	if b[6] == TERRAIN:  # (over its highest corner: clear of it - no slope sums)
		if y >= float(b[4]) - EPS:
			return false
	return y < _top(b, x, z) - EPS


## Room for a body `h` tall standing at x, y, z: nothing solid there (the ground, a prop, a stump). For placing things
## that don't move by physics (pets landing after a stump: MapFollowers._safe_spot).
## `gates` false: a boss arena's walls don't count (pets: they follow their leader through).
func clear_at(x: float, y: float, z: float, h: float, gates := true) -> bool:
	_gateless = not gates
	var near := _boxes_in(x - R - 0.1, y - 0.1, z - R - 0.1, x + R + 0.1, y + h + 0.1, z + R + 0.1, 1)
	_gateless = false
	return not _blocked(near, x, y, z, h)


## The highest solid top that isn't the ground (a pad, a step, a prop at rest) at x, z that's no higher than `y` and no more
## than `drop` under it; -INF if none. For things placed by hand rather than moved (pets: MapFollowers._ground_y).
func floor_at(x: float, y: float, z: float, drop: float) -> float:
	var near := _boxes_in(x - R - 0.1, y - drop - 0.1, z - R - 0.1, x + R + 0.1, y + 0.1, z + R + 0.1, 1)
	near = near.filter(func(b: Array) -> bool: return b[6] != TERRAIN)  # (the ground itself: MapData.surface_y, exact)
	return _floor_under(near, x, y, z, drop)


## The body would be inside something solid there (ledges never block).
func _blocked(near: Array, x: float, y: float, z: float, h: float) -> bool:
	for b: Array in near:
		if b[6] != 1 and _overlaps(b, x, y, z, h):
			return true
	return false


## The highest top at the feet or up to `drop` below them, under the body (-INF: none).
func _floor_under(near: Array, x: float, y: float, z: float, drop: float) -> float:
	var best := -INF
	for b: Array in near:
		if not (x - R < float(b[3]) - EPS and x + R > float(b[0]) + EPS and z - R < float(b[5]) - EPS and z + R > float(b[2]) + EPS):
			continue
		var top := _top(b, x, z)
		if top <= y + EPS and top >= y - drop and top > best:
			best = top
	return best


## Out of anything solid the body's inside, by the shortest way each time (a few goes, for corners). A ground
## column has no underside: out of it is up, or off its side.
func _out_of(near: Array, x: float, y: float, z: float, h: float) -> Vector3:
	var from := Vector3(x, y, z)
	for k in 5:
		if k == 4:  # (still in: down through the floor of a house and back up, over and over. Out of the lot at once)
			return _out_of_all(near, from, h) if _blocked(near, x, y, z, h) else Vector3(x, y, z)
		var hit: Array = []
		for b: Array in near:
			if b[6] != 1 and _overlaps(b, x, y, z, h):
				hit = b
				break
		if hit.is_empty():
			break
		var ways := [float(hit[0]) - R - x, float(hit[3]) + R - x, float(hit[2]) - R - z, float(hit[5]) + R - z,
			_top(hit, x, z) - y, float(hit[1]) - h - y if hit[6] != TERRAIN else INF]  # -x, +x, -z, +z, up, down
		var best := 0
		for i in range(1, 6):
			if absf(ways[i]) < absf(ways[best]):
				best = i
		if best < 2:
			x += ways[best]
		elif best < 4:
			z += ways[best]
		else:
			y += ways[best]
	return Vector3(x, y, z)


## Right out of a building someone's been put down inside (its walls and roof together): out of the nearest side with
## room to stand, else up on top. Never down: the ground's there. Its front (+z, the door) wins a near tie.
func _out_of_all(near: Array, at: Vector3, h: float) -> Vector3:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var used := {}
	var spots: Array = [at]
	for k in 6:
		var grew := false
		for q: Vector3 in spots:
			for i in near.size():
				var b: Array = near[i]
				if used.has(i) or b[6] == 1 or b[6] == TERRAIN and b[7] is PackedFloat32Array and float(b[1]) == COLUMN_FLOOR \
						or not _overlaps(b, q.x, q.y, q.z, h):
					continue
				used[i] = true
				grew = true
				lo = Vector3(minf(lo.x, float(b[0])), minf(lo.y, float(b[1])), minf(lo.z, float(b[2])))
				hi = Vector3(maxf(hi.x, float(b[3])), maxf(hi.y, float(b[4])), maxf(hi.z, float(b[5])))
		if not grew:
			break
		spots = [Vector3(at.x, at.y, hi.z + R), Vector3(at.x, at.y, lo.z - R), Vector3(hi.x + R, at.y, at.z),
			Vector3(lo.x - R, at.y, at.z), Vector3(at.x, hi.y, at.z)]
		var best := -1
		var best_d := INF
		for i in spots.size():
			var q: Vector3 = spots[i]
			for up in ([0.0, 0.5, 1.0] if i < 4 else [0.0]):  # (the ground out there a little higher)
				if not _blocked(near, q.x, q.y + float(up), q.z, h):
					var d := q.distance_to(at) + float(up) - (0.05 if i == 0 else 0.0)
					if d < best_d:
						best_d = d
						best = i
						spots[i] = Vector3(q.x, q.y + float(up), q.z)
					break
		if best >= 0:
			return spots[best]
	return at


## Every box touching the given bounds, as [x0, y0, z0, x1, y1, z1, kind (, cell x, cell z: a ground column)].
func _boxes_in(lx: float, ly: float, lz: float, hx: float, hy: float, hz: float, mask: int) -> Array:
	var out: Array = []
	if blocks != null:
		blocks.boxes_in(out, lx, ly, lz, hx, hy, hz)
	if carry != null:
		carry.boxes_in(out, lx, ly, lz, hx, hy, hz)
	if terrain:
		var md: MapData = map.map
		for cz in range(maxi(floori(lz / MapData.CELL), 0), mini(floori(hz / MapData.CELL), md.depth - 1) + 1):
			for cx in range(maxi(floori(lx / MapData.CELL), 0), mini(floori(hx / MapData.CELL), md.width - 1) + 1):
				var col: Variant = _columns.get(Vector2i(cx, cz))
				if col != null and float(col[4]) >= ly and float(col[1]) <= hy:  # (its corners and its lowest one ride along: _top needs no look-up, and a flat one no sums)
					out.append(col)
		if not _banks.is_empty():
			for cz in range(floori(lz / MapData.CELL), floori(hz / MapData.CELL) + 1):
				for cx in range(floori(lx / MapData.CELL), floori(hx / MapData.CELL) + 1):
					var made: Variant = _banks.get(Vector2i(cx, cz))
					if made == null:
						continue
					if made is Array:
						made = _bank_columns(Vector2i(cx, cz), made)
						_banks[Vector2i(cx, cz)] = made
					for b: Array in made.cols:
						if float(b[4]) >= ly and float(b[1]) <= hy and float(b[3]) >= lx and float(b[0]) <= hx and float(b[5]) >= lz and float(b[2]) <= hz:
							out.append(b)
	_find_new()
	if not _fixed.is_empty():  # (an island's props, by cell: one spanning several cells is handed over once)
		_stamp += 1
		for cz in range(floori(lz / MapData.CELL), floori(hz / MapData.CELL) + 1):
			for cx in range(floori(lx / MapData.CELL), floori(hx / MapData.CELL) + 1):
				var list: Variant = _fixed.get(Vector2i(cx, cz))
				if list == null:
					continue
				for f: Array in list:
					if int(f[10]) == _stamp:
						continue
					f[10] = _stamp
					if int(f[7]) & mask != 0 and float(f[4]) >= ly and float(f[1]) <= hy and float(f[3]) >= lx and float(f[0]) <= hx 							and float(f[5]) >= lz and float(f[2]) <= hz and not (f[8] as CollisionShape3D).disabled:
						out.append(f[9])  # (its box, made once: nothing changes a box it's handed)
	if not _still_grid.is_empty():  # (still extras - a bridge's planks - by cell, once their bounds are known)
		var seen_still := {}
		for cz in range(floori(lz / MapData.CELL), floori(hz / MapData.CELL) + 1):
			for cx in range(floori(lx / MapData.CELL), floori(hx / MapData.CELL) + 1):
				var list: Variant = _still_grid.get(Vector2i(cx, cz))
				if list == null:
					continue
				for one: Variant in list:  # (untyped: one freed since can't even be put in a typed variable)
					if not is_instance_valid(one):
						continue
					var cs: CollisionShape3D = one
					if seen_still.has(cs):
						continue
					seen_still[cs] = true
					var sa: AABB = _still[cs]
					if not (sa.end.y >= ly and sa.position.y <= hy and sa.end.x >= lx and sa.position.x <= hx and sa.end.z >= lz and sa.position.z <= hz):
						continue
					if cs.disabled or not cs.is_inside_tree():
						continue
					var sbody := cs.get_parent() as CollisionObject3D
					if sbody == null or sbody.process_mode == Node.PROCESS_MODE_DISABLED or sbody.collision_layer & mask == 0:
						continue
					out.append([sa.position.x, sa.position.y, sa.position.z, sa.end.x, sa.end.y, sa.end.z, 0])
	var gridded: Array = []
	for one: Variant in _extras:
		if not is_instance_valid(one):
			continue
		var cs: CollisionShape3D = one
		var sb: Variant = _still.get(cs)
		if sb != null:  # (a still one well away: out without the rest of the checks, which come to the same)
			var s: AABB = sb
			if not (s.end.y >= ly and s.position.y <= hy and s.end.x >= lx and s.position.x <= hx and s.end.z >= lz and s.position.z <= hz):
				continue
		if cs.disabled or not cs.is_inside_tree():
			continue
		var body := cs.get_parent() as CollisionObject3D
		if body == null or body.process_mode == Node.PROCESS_MODE_DISABLED or body.collision_layer & mask == 0:
			continue
		if _gateless and body.has_meta(&"gate"):
			continue
		var bb: AABB
		if cs.has_meta(&"still"):  # (one that never moves - a bridge's planks: its bounds worked out once)
			if not _still.has(cs):
				_still[cs] = _aabb(cs)
				gridded.append(cs)  # (from now on found by cell)
			bb = _still[cs]
		else:
			bb = _aabb(cs)
		if bb.end.y >= ly and bb.position.y <= hy and bb.end.x >= lx and bb.position.x <= hx and bb.end.z >= lz and bb.position.z <= hz:
			out.append([bb.position.x, bb.position.y, bb.position.z, bb.end.x, bb.end.y, bb.end.z, 0])
	for cs: CollisionShape3D in gridded:
		_extras.erase(cs)
		var gb: AABB = _still[cs]
		for cz in range(floori(gb.position.z / MapData.CELL), floori(gb.end.z / MapData.CELL) + 1):
			for cx in range(floori(gb.position.x / MapData.CELL), floori(gb.end.x / MapData.CELL) + 1):
				if not _still_grid.has(Vector2i(cx, cz)):
					_still_grid[Vector2i(cx, cz)] = []
				(_still_grid[Vector2i(cx, cz)] as Array).append(cs)
	return out


## The world's other solid boxes: every box or cylinder of a static or moving body that isn't the arena's own
## (MapBlocks marks those) or the island's terrain (the ground columns stand in for it; its mesh is a trimesh).
## The whole world once, then its own children again whenever they change (boss arena walls, a boss's back).
func _find_new() -> void:
	var kids := map.get_child_count()
	if kids == _kids:
		return
	var first := _kids < 0
	_kids = kids
	_extras = _extras.filter(func(cs: Variant) -> bool: return is_instance_valid(cs))  # (freed ones gone)
	for cs: Variant in _seen.keys():
		if not is_instance_valid(cs):
			_seen.erase(cs)
	if first:
		_scan(map, true)
	else:
		_scan(map, false)


## A box or cylinder shape's bounds in the world.
var _stamp := 0  # each look-up's number (a fixed prop over several cells: met once)
var _still_grid := {}  # Vector2i cell -> the still extras over it, once their bounds are known
var _still := {}  # CollisionShape3D -> its bounds, for the extras marked "still" (never moved once placed)


## A slope's (MapBuilder.slope_collider) bounds in the world: bodies with slopes are only ever moved, not turned or grown.
static func _slope_bounds(cs: CollisionShape3D) -> AABB:
	var s: Array = cs.get_meta(&"slope")
	return AABB(cs.global_position + (s[0] as Vector3), (s[1] as Vector3) - (s[0] as Vector3))


static func _aabb(cs: CollisionShape3D) -> AABB:
	if cs.shape is BoxShape3D:
		var size := (cs.shape as BoxShape3D).size
		return cs.global_transform * AABB(-size * 0.5, size)
	var cyl := cs.shape as CylinderShape3D
	return cs.global_transform * AABB(Vector3(-cyl.radius, -cyl.height * 0.5, -cyl.radius),
		Vector3(cyl.radius * 2.0, cyl.height, cyl.radius * 2.0))


func _scan(node: Node, deep: bool) -> void:
	for c in node.get_children():
		if c is MapPlayer:
			continue
		if (c is StaticBody3D or c is AnimatableBody3D) and not c.has_meta(&"blocks") and c.name != "Terrain":
			for s in c.get_children():
				if s is CollisionShape3D and not _seen.has(s) \
						and ((s as CollisionShape3D).shape is BoxShape3D or (s as CollisionShape3D).shape is CylinderShape3D
							or s.has_meta(&"slope") and c.has_meta(&"fixed")):
					_seen[s] = true
					if c.has_meta(&"fixed"):
						var bb := _aabb(s) if not s.has_meta(&"slope") else _slope_bounds(s)
						var f := [bb.position.x, bb.position.y, bb.position.z, bb.end.x, bb.end.y, bb.end.z, 0,
							(c as CollisionObject3D).collision_layer, s,
							[bb.position.x, bb.position.y, bb.position.z, bb.end.x, bb.end.y, bb.end.z, 0], 0]  # (its box; the last look-up it was met in)
						if s.has_meta(&"slope"):  # (a roof's slope: a box with a sloped top, as a ground column's)
							var k: PackedFloat32Array = (s.get_meta(&"slope")[2] as PackedFloat32Array).duplicate()
							for q in 4:
								k[q] += (s as CollisionShape3D).global_position.y
							(f[9] as Array).append_array([k, minf(minf(k[0], k[1]), minf(k[2], k[3]))])
						for cz in range(floori(bb.position.z / MapData.CELL), floori(bb.end.z / MapData.CELL) + 1):
							for cx in range(floori(bb.position.x / MapData.CELL), floori(bb.end.x / MapData.CELL) + 1):
								if not _fixed.has(Vector2i(cx, cz)):
									_fixed[Vector2i(cx, cz)] = []
								(_fixed[Vector2i(cx, cz)] as Array).append(f)
					else:
						_extras.append(s)
		if deep:
			_scan(c, true)


## The solid boxes (props, rocks, stumps, walls, a box at rest: not the ground's columns, not one-way ledges)
## touching the square `r` round x, z between heights y0 and y1, as [x0, y0, z0, x1, y1, z1, 0]. For pets steering
## round things (MapFollowers._look_round), which keep the list a few frames. `gates` false: without a boss arena's walls,
## which shut round the players and would leave their pets outside.
func solids_near(x: float, z: float, r: float, y0: float, y1: float, gates := true) -> Array:
	var out: Array = []
	_gateless = not gates
	for b: Array in _boxes_in(x - r, y0, z - r, x + r, y1, z + r, 1):
		if b[6] == 0:
			out.append(b)
	_gateless = false
	return out


var _gateless := false  # (while a pet's asking: _boxes_in leaves the arenas' walls out)
