class_name MapShores

## The islands' water edges, smooth: the sea's coast and the pools' banks, drawn as one gently sloping skirt instead of
## the cells' square walls dropping into the water (MapBuilder.terrain leaves those out when this is built).
##
## Each edge's waterline is a contour of the land softened by a blur (the land's cells as a 0/1 field, blurred - worked
## out at the grid corners, smoothly in between: its value `s0` traces a curve a little out from the land, rounding
## both the outer corners and the staircases of a diagonal coast). The skirt's height is that field turned into height
## - over the water inside the curve, under it outside - eased into the land's own edge height right by the land, so
## it meets the terrain with no step. A pool is a round bowl so: its banks come down from the rim to the water (filled
## to the top) and on down to its floor.
##
## The skirt is solid too: MapCollide takes the very heights it's drawn at (banks()), so nobody walks or swims through
## a bank. Worked out with plain sums and DetMath only, and rounded: the same on every machine (lockstep).

const SUB := 3               # quads across a cell, each way
const SEA_REACH := 1         # cells out from the land the sea's skirt runs (past it: the open sea)
const SEA_SIGMA := 0.42      # the blur's width, in cells (the sea's: bigger curves)
const SEA_S0 := 0.15         # the blurred land's value the waterline follows
const SEA_DIP := 0.9         # how far under the water the skirt drops just past the waterline (world units)...
const SEA_SHELF := 1.4       # ...and then further per cell out from the land: a gentle shelf, never a steep face
const POOL_SIGMA := 0.3      # (a pool's: tighter, so a channel a cell wide still has water in it)
const POOL_S0 := 0.22
const BLEND := 0.3           # cells from the land's edge over which the skirt eases off the land's own height
const OVER := 0.06           # how far over the water a bank's lowest edge stays (no shimmering where they cross)
const DRY_REACH := 0.15  # (cells: MapCollide's R over CELL - how far past its edge a body still stands on the land)
const DRY_DIP := 0.15
const PAD := 4


static var _made := {}  # whole_key_of -> the skirt's mesh (null: none)
static var _banks := {}  # whole_key_of -> banks()


## The skirt's heights, for the players to stand on: water cell -> [its (SUB + 1)^2 heights row by row (world y), its
## quads split the other way (a bit each), true for a pool's].
static func banks(m: MapData) -> Dictionary:
	var key := MapBuilder.whole_key_of(m, ["banks"])
	if not _banks.has(key):
		var b := _Build.new(m, false)
		b.run()
		_keep_banks(key, b.banks)
	return _banks[key]


static func _keep(key: int, mesh: ArrayMesh) -> void:
	if _made.size() >= 8:
		_made.clear()
	_made[key] = mesh


## Both, made ahead of time (IslandBake).
static func keep(m: MapData, atlas: bool, mesh: ArrayMesh, bank: Dictionary) -> void:
	_keep(MapBuilder.whole_key_of(m, ["shores", atlas]), mesh)
	_keep_banks(MapBuilder.whole_key_of(m, ["banks"]), bank)


static func _keep_banks(key: int, made: Dictionary) -> void:
	if _banks.size() >= 8:
		_banks.clear()
	_banks[key] = made


## The skirt for the sea round `m`'s land and the banks of its pools; `blend_mat`: the blended ground's material (an
## open island's: the skirt picks up the coast's ground from its field), else the atlas, tiled with the land's ground.
static func build(m: MapData, blend_mat: Material) -> MeshInstance3D:
	var key := MapBuilder.whole_key_of(m, ["shores", blend_mat == null])
	if not _made.has(key):  # (built once a session per island as it is: coming back from a level, at once)
		var b := _Build.new(m, blend_mat == null)
		b.run()
		_keep_banks(MapBuilder.whole_key_of(m, ["banks"]), b.banks)
		var mesh: ArrayMesh = null
		if not b.empty:
			b.st.generate_normals()
			mesh = b.st.commit()
		_keep(key, mesh)
	if _made[key] == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Shores"
	mi.mesh = _made[key]
	mi.material_override = blend_mat if blend_mat != null else MapBuilder.atlas_ao_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The standard normal's cumulative distribution (an erf approximation, good to ~1e-4: plenty for a shape).
static func _phi(x: float) -> float:
	var t := 1.0 / (1.0 + 0.2316419 * absf(x))
	var d := 0.3989423 * DetMath.exp(-x * x * 0.5)
	var p := d * t * (0.3193815 + t * (-0.3565638 + t * (1.781478 + t * (-1.821256 + t * 1.330274))))
	return 1.0 - p if x > 0.0 else p


## How much of a cell `k` cells from a grid corner (k = -2..1: the cell [v + k, v + k + 1]) a blur of `sigma` puts
## at the corner, along one axis.
static func _taps(sigma: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in range(-2, 2):
		out.append(_phi(float(k + 1) / sigma) - _phi(float(k) / sigma))
	return out


class _Build:
	var m: MapData
	var atlas: bool
	var st := SurfaceTool.new()
	var empty := true
	var banks := {}  # (MapShores.banks)
	var w: int  # padded width
	var land := PackedByteArray()   # ground (the sea's land)
	var bank := PackedByteArray()   # ground that isn't a pool (a pool's land)
	var _s_cache := {}              # [sigma key, corner] -> blurred land there

	func _init(p_m: MapData, p_atlas: bool) -> void:
		m = p_m
		atlas = p_atlas
		w = m.width + PAD * 2
		var size := w * (m.depth + PAD * 2)
		land.resize(size)
		bank.resize(size)
		for z in m.depth:
			for x in m.width:
				if m.has_ground(x, z):
					var i := (z + PAD) * w + x + PAD
					land[i] = 1
					if not m.is_pool(x, z):
						bank[i] = 1
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func _at(arr: PackedByteArray, x: int, z: int) -> bool:
		if x < -PAD or z < -PAD or x >= m.width + PAD or z >= m.depth + PAD:
			return false
		return arr[(z + PAD) * w + x + PAD] == 1

	func run() -> void:
		var sea_cells := {}
		for z in range(-1, m.depth + 1):
			for x in range(-1, m.width + 1):
				if not _at(land, x, z):
					continue
				for oz in range(-1, 2):
					for ox in range(-1, 2):
						if not _at(land, x + ox, z + oz):
							for rz in range(-SEA_REACH, SEA_REACH + 1):
								for rx in range(-SEA_REACH, SEA_REACH + 1):
									var c := Vector2i(x + ox + rx, z + oz + rz)
									if not _at(land, c.x, c.y):
										sea_cells[c] = true
		var keys := sea_cells.keys()
		keys.sort()  # (the same mesh every time)
		var sea := {"w": m.sea_y(), "sigma": SEA_SIGMA, "s0": SEA_S0, "pool": false, "taps": MapShores._taps(SEA_SIGMA)}
		for c: Vector2i in keys:
			_cell(c, sea)
		var pool_taps := MapShores._taps(POOL_SIGMA)
		var sea_y := m.sea_y()
		for z in m.depth:
			for x in m.width:
				if m.is_pool(x, z):
					var c := Vector2i(x, z)
					# (its floor where the game's is: nothing swims under it. The sea isn't drawn over a pond: shore_mask)
					var fl := m.pool_surface(c) - float(MapData.POOL_STEPS) * MapData.STEP + MapData.POOL_SINK
					_cell(c, {"w": m.pool_surface(c), "floor": fl,
						"sigma": POOL_SIGMA, "s0": POOL_S0, "pool": true, "taps": pool_taps})

	## The blurred land at grid corner (vx, vz).
	func _corner_s(vx: int, vz: int, o: Dictionary) -> float:
		var key := Vector3i(vx, vz, 1 if o.pool else 0)
		if _s_cache.has(key):
			return _s_cache[key]
		var taps: PackedFloat32Array = o.taps
		var arr := bank if o.pool else land
		var s := 0.0
		for kz in 4:
			var rz := vz - 2 + kz
			var row := 0.0
			for kx in 4:
				if _at(arr, vx - 2 + kx, rz):
					row += taps[kx]
			s += row * taps[kz]
		_s_cache[key] = s
		return s

	func _cell(c: Vector2i, o: Dictionary) -> void:
		empty = false
		var pool: bool = o.pool
		var arr := bank if pool else land
		var water: float = o.w
		var s0: float = o.s0
		var s00 := _corner_s(c.x, c.y, o)
		var s10 := _corner_s(c.x + 1, c.y, o)
		var s11 := _corner_s(c.x + 1, c.y + 1, o)
		var s01 := _corner_s(c.x, c.y + 1, o)
		# the land within a cell of it (its edge heights, for the skirt's easing off it)
		var near: Array[Vector2i] = []
		var r := 1 if pool else 2
		for oz in range(-r, r + 1):
			for ox in range(-r, r + 1):
				if _at(arr, c.x + ox, c.y + oz):
					near.append(Vector2i(c.x + ox, c.y + oz))
		var k: float
		var low: float
		var bed := PackedFloat32Array()  # (a pond: the game's own floor under this cell, its corners - drawn right on it)
		if pool:
			bed = m.corners(c.x, c.y)
			low = minf(minf(bed[0], bed[1]), minf(bed[2], bed[3])) * MapData.STEP
			k = (water - low + 0.3) / s0
		else:
			low = water - SEA_DIP
			k = SEA_DIP / s0
		var n := SUB + 1
		var hs := PackedFloat32Array()
		hs.resize(n * n)
		var tile := "sand_top"
		var best := INF
		for j in n:
			for i in n:
				var u := float(i) / SUB
				var v := float(j) / SUB
				var s := lerpf(lerpf(s00, s10, u), lerpf(s01, s11, u), v)
				var floor_here := low
				if pool:
					floor_here = lerpf(lerpf(bed[0], bed[1], u), lerpf(bed[3], bed[2], u), v) * MapData.STEP
				var want := maxf(water + (s - s0) * k, floor_here)
				var p := Vector2(c.x + u, c.y + v)
				var h := want
				var nd := INF
				var edge := INF
				var nc := Vector2i.ZERO
				for l in near:
					var q := Vector2(clampf(p.x, l.x, l.x + 1), clampf(p.y, l.y, l.y + 1))
					var d := q.distance_to(p)
					if d < nd - 0.0001:
						nd = d
						nc = l
						edge = _top_at(l, q, water)
					elif d <= nd + 0.0001:
						edge = maxf(edge, _top_at(l, q, water))
				if not pool:  # (the shelf: deeper the further from the land, so its edge is lost in the deep)
					want -= SEA_SHELF * maxf((nd if nd < INF else 2.5) - 0.5, 0.0)
				if nd < INF:
					want = minf(want, edge)  # (never over the land it runs out from)
					if want > water - 0.001 and want < water + OVER:
						want = water + OVER
					h = lerpf(edge, want, smoothstep(0.0, BLEND, nd))
					# above the water only as far out as a body can still stand on the land's edge (its half width):
					# beyond that the sim has it swimming, so the shore's under the surface there
					h = minf(h, lerpf(edge, water - DRY_DIP, smoothstep(0.0, DRY_REACH, nd)))
					if atlas and nd < best:
						best = nd
						tile = MapBuilder.TOP.get(m.ground_at(nc.x, nc.y), "sand_top")
				hs[j * n + i] = roundf(h * 256.0) / 256.0
		var other := 0
		var ur := MapBuilder.uv_rect(tile) if atlas else Rect2()
		var cell := MapData.CELL
		for j in SUB:
			for i in SUB:
				var vs: Array[Vector3] = []
				var fs: Array[Vector2] = []
				for q: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					vs.append(Vector3((c.x + float(q.x) / SUB) * cell, hs[q.y * n + q.x], (c.y + float(q.y) / SUB) * cell))
					fs.append(Vector2(float(q.x) / SUB, float(q.y) / SUB))
				# (split along the diagonal that follows the slope better: fewer creases across the curve)
				var order := [0, 1, 2, 0, 2, 3]
				if absf(vs[0].y - vs[2].y) > absf(vs[1].y - vs[3].y):
					order = [0, 1, 3, 1, 2, 3]
					other |= 1 << (j * SUB + i)
				for q: int in order:
					st.set_color(Color.WHITE if atlas else Color(0, 0, 0, 0))
					st.set_uv(ur.position + fs[q] * ur.size if atlas else Vector2.ZERO)
					st.set_uv2(Vector2.ZERO)
					st.add_vertex(vs[q])
		banks[c] = [hs, other, pool]

	## The top of land cell `l` at point `q` (in cells) on its edge, world y: its corners, blended across it.
	func _top_at(l: Vector2i, q: Vector2, water: float) -> float:
		if not m.in_bounds(l.x, l.y):
			return water + 0.3
		var kc := m.corners(l.x, l.y)
		var u := clampf(q.x - l.x, 0.0, 1.0)
		var v := clampf(q.y - l.y, 0.0, 1.0)
		return lerpf(lerpf(kc[0], kc[1], u), lerpf(kc[3], kc[2], u), v) * MapData.STEP
