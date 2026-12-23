class_name MapTrails

## The trails between an island's places: a haze of coloured light drifting along the roads, each in the colour of the
## place it leads to (MapBuilder.path_colour). Every trail is planned over the island's own roads (routes): along their
## middles, round the water, the rock faces, the trees and other places' doors, and onto a road another trail already
## takes where one goes the same way. They're then painted together into one picture of the island (its colours blended
## wherever trails meet), and that one picture is laid over the ground: nothing is ever drawn over another trail, and it
## follows the land it lies on. Presentation only.

const PX := 4              # the picture's pixels a cell (smoothed between)
const WIDE := 1.35         # a trail's half width, in world units (it fades out to there)
const LIFTS := [0.07, 0.3, 0.58]  # the haze's layers, how high each floats
const CHUNK := 24          # cells a side of each piece (drawn or not as one)
const ROAD := "tpb"        # grounds that are road: paving, dirt track, planks

const BAKED := "res://assets/gen/trails.json"

static var _bake := {}
static var _shader: Shader
static var _noise: ImageTexture


static func clear_cache() -> void:
	_shader = null
	_noise = null


## Every trail on `m`: [its line (cells, their middles at .5), node a, node b]. The same island gives the same lines.
static func routes(m: MapData) -> Array:
	var key := key_of(m)
	if m.has_meta(&"trails") and int((m.get_meta(&"trails") as Array)[0]) == key:
		return (m.get_meta(&"trails") as Array)[1]
	var out := _baked(m, key)
	if out.is_empty():
		out = _plan(m)
	m.set_meta(&"trails", [key, out])
	return out


## What the trails are planned from, as a number: an island changed (in the editor) is planned afresh.
static func key_of(m: MapData) -> int:
	return hash([m.paths, m.nodes, m.ground, m.width, m.depth, m.relief.size()])


## The game's own islands' trails, planned ahead (tools/bake_trails.gd): none for one that's been changed since.
static func _baked(m: MapData, key: int) -> Array:
	if _bake.is_empty():
		_bake = {"": {}}
		if FileAccess.file_exists(BAKED):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BAKED))
			if d is Dictionary:
				_bake.merge(d)
	var b: Dictionary = _bake.get(str(m.path), {})
	var out: Array = []
	if str(b.get("key", "")) != str(key):
		return out
	for row: Array in b.lines:
		var pts := PackedVector2Array()
		for i in range(0, (row[2] as Array).size(), 2):
			pts.append(Vector2(float(row[2][i]), float(row[2][i + 1])))
		out.append([pts, m.node(str(row[0])), m.node(str(row[1]))])
	return out


static func _plan(m: MapData) -> Array:
	var todo: Array = []
	for pr: Variant in m.paths:
		if not pr is Array or (pr as Array).size() < 2:
			continue
		var a := m.node(str(pr[0]))
		var b := m.node(str(pr[1]))
		if not a.is_empty() and not b.is_empty():
			todo.append([a, b, m.node_cell(a), m.node_cell(b), todo.size()])
	var lines: Array = []
	lines.resize(todo.size())
	if not m.has_relief():  # (a small stepped map: its roads are carved in Ls)
		for w: Array in todo:
			lines[w[4]] = [_smooth(_dense(MapData.route(w[2], w[3])), 1), w[0], w[1]]
		return lines
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, m.width, m.depth)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	var road := PackedByteArray()
	road.resize(m.width * m.depth)
	for z in m.depth:
		for x in m.width:
			road[z * m.width + x] = int(ROAD.contains(m.ground_at(x, z)) and m.has_land(x, z) and not m.is_pool(x, z))
	var cost := PackedFloat32Array()
	cost.resize(m.width * m.depth)
	for z in m.depth:
		for x in m.width:
			var i := z * m.width + x
			var c := 9.0
			var wet := not m.has_land(x, z) or m.is_pool(x, z)
			if wet:
				c = 40.0  # (only where there's no other way over)
			else:
				var beside := 0
				var shore := 0
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx := x + d.x
					var nz := z + d.y
					if nx < 0 or nz < 0 or nx >= m.width or nz >= m.depth:
						continue
					beside += road[nz * m.width + nx]
					shore += int(not m.has_land(nx, nz) or m.is_pool(nx, nz))
				if road[i] == 1:
					c = 2.0 + 0.4 * (4 - beside)  # (its middle before its edges)
				elif shore > 0:
					c += 5.0
				var k := m.corners(x, z)
				var steep := maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) - minf(minf(k[0], k[1]), minf(k[2], k[3]))
				c += maxf(steep - 1.0, 0.0) * 5.0
			cost[i] = c
	for p: Variant in m.props:
		if p is Dictionary and str(p.get("type", "")) in ["tree", "pine", "palm", "rock", "crystal", "cactus", "world_tree", "grove_tree", "grave", "fence", "mushroom", "hay", "lamp", "snowman"]:
			var c := m.node_cell(p)
			if c.x >= 0 and c.y >= 0 and c.x < m.width and c.y < m.depth:
				cost[c.y * m.width + c.x] += 14.0
	for n: Dictionary in m.nodes:  # (round another place, never through it)
		var c := m.node_cell(n)
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var at := c + Vector2i(dx, dz)
				if at.x >= 0 and at.y >= 0 and at.x < m.width and at.y < m.depth:
					cost[at.y * m.width + at.x] += 24.0 if maxi(absi(dx), absi(dz)) <= 1 else 6.0
	for z in m.depth:
		for x in m.width:
			grid.set_point_weight_scale(Vector2i(x, z), cost[z * m.width + x])
	todo.sort_custom(func(p: Array, q: Array) -> bool:
		var dp := ((p[2] as Vector2i) - (p[3] as Vector2i)).length_squared()
		var dq := ((q[2] as Vector2i) - (q[3] as Vector2i)).length_squared()
		return dp < dq or dp == dq and int(p[4]) < int(q[4]))
	for w: Array in todo:
		var way := grid.get_id_path(w[2], w[3])
		if way.size() < 2:
			way = MapData.route(w[2], w[3])
		for i in range(3, way.size() - 3):  # (the next one going this way goes along with it)
			grid.set_point_weight_scale(way[i], minf(grid.get_point_weight_scale(way[i]), 1.0))
		lines[w[4]] = [_smooth(_dense(way), 2), w[0], w[1]]
	return lines


## A way of cells as points, no more than a cell apart.
static func _dense(way: Array[Vector2i]) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in way.size():
		var c := Vector2(way[i]) + Vector2(0.5, 0.5)
		if i > 0:
			var from := pts[pts.size() - 1]
			var n := maxi(1, ceili(from.distance_to(c) / 1.5))
			for k in range(1, n):
				pts.append(from.lerp(c, float(k) / n))
		pts.append(c)
	return pts


## Its corners eased into bends: each point drawn toward the ones round it, `passes` times (the ends stay put).
static func _smooth(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	for pass_ in passes:
		var was := pts.duplicate()
		for i in range(1, pts.size() - 1):
			var r := mini(mini(i, pts.size() - 1 - i), 2)
			var sum := Vector2.ZERO
			for k in range(-r, r + 1):
				sum += was[i + k]
			pts[i] = sum / (2 * r + 1)
	return pts


## The trails painted into one picture: [its colours, which way each bit runs, the cells it's on, when each bit of a fresh
## trail lights (0: it doesn't change, else 1 to 255 along them all in turn)]. `dark`: fresh ones as they were, unlit.
static func _paint(m: MapData, lines: Array, unlocked: Callable, fresh: Dictionary, dark: bool) -> Array:
	var w := m.width * PX
	var h := m.depth * PX
	var turns := 1
	for id: String in fresh:
		turns = maxi(turns, int(fresh[id]) + 1)
	var when := PackedByteArray()
	when.resize(w * h)
	# painted: for each pixel near a trail its colours (weighed by how near) and how strong it is there
	var heat := {}      # pixel -> [colour x weight, weight, strength, direction x weight]
	var cells := {}
	var reach := WIDE / MapData.CELL
	for ln: Array in lines:
		var pts: PackedVector2Array = ln[0]
		var a: Dictionary = ln[1]
		var b: Dictionary = ln[2]
		var new_ := fresh.has(str(b.get("id", "")))
		var lit: bool = unlocked.call(b) and not (dark and new_)
		var col := MapBuilder.path_colour(a if str(b.get("type", "")) == "start" else b, lit)
		if lit:
			col = Color.from_hsv(col.h, minf(col.s * 1.15, 1.0), maxf(col.v, 0.9))
		var full := 1.0 if lit else 0.6
		var ends: Array = []
		for e: Array in [[a, pts[0]], [b, pts[pts.size() - 1]]]:
			ends.append([e[1], MapBuilder.node_scale(m, str((e[0] as Dictionary).get("type", ""))) / MapData.CELL])
		var mine := {}  # (this trail alone: a bend's pieces overlap, and count once)
		for i in range(1, pts.size()):
			var p := pts[i - 1]
			var q := pts[i]
			var d := q - p
			var len2 := maxf(d.length_squared(), 1e-6)
			var dir := d.normalized()
			var x0 := maxi(int((minf(p.x, q.x) - reach) * PX), 0)
			var x1 := mini(int((maxf(p.x, q.x) + reach) * PX) + 1, w - 1)
			var y0 := maxi(int((minf(p.y, q.y) - reach) * PX), 0)
			var y1 := mini(int((maxf(p.y, q.y) + reach) * PX) + 1, h - 1)
			for y in range(y0, y1 + 1):
				for x in range(x0, x1 + 1):
					var at := Vector2((x + 0.5) / PX, (y + 0.5) / PX)
					var near := (p + d * clampf((at - p).dot(d) / len2, 0.0, 1.0)).distance_to(at) / reach
					if near >= 1.0:
						continue
					var s := (1.0 - near * near)
					s *= s
					var id := y * w + x
					var had: Variant = mine.get(id)
					if had == null or s > (had as Array)[0]:
						mine[id] = [s, dir, i]
		for id: int in mine:
			var s: float = mine[id][0]
			var at := Vector2((id % w + 0.5) / PX, (id / w + 0.5) / PX)
			var fade := full
			if new_:
				when[id] = clampi(1 + int(254.0 * (int(fresh[str(b.id)]) + float(mine[id][2]) / pts.size()) / turns), 1, 255)
			for e: Array in ends:  # (up to a place's step, not over it)
				fade *= smoothstep(0.75, 1.35, at.distance_to(e[0]) / float(e[1]))
			var got: Variant = heat.get(id)
			if got == null:
				got = [Vector3.ZERO, 0.0, 0.0, Vector2.ZERO]
				heat[id] = got
			var weigh := s * (1.0 if lit else 0.25) + 0.002
			got[0] += Vector3(col.r, col.g, col.b) * weigh
			got[1] += weigh
			got[2] = maxf(got[2], s * fade)
			got[3] += (mine[id][1] as Vector2) * s
			cells[Vector2i(id % w / PX, id / w / PX)] = true
	var paint := PackedByteArray()
	paint.resize(w * h * 4)
	var flow := PackedByteArray()
	flow.resize(w * h * 2)
	flow.fill(128)
	for id: int in heat:
		var got: Array = heat[id]
		var c: Vector3 = got[0] / float(got[1])
		paint[id * 4] = int(clampf(c.x, 0.0, 1.0) * 255.0)
		paint[id * 4 + 1] = int(clampf(c.y, 0.0, 1.0) * 255.0)
		paint[id * 4 + 2] = int(clampf(c.z, 0.0, 1.0) * 255.0)
		paint[id * 4 + 3] = int(clampf(got[2], 0.0, 1.0) * 255.0)
		var d: Vector2 = (got[3] as Vector2).normalized()
		flow[id * 2] = int(d.x * 127.0) + 128
		flow[id * 2 + 1] = int(d.y * 127.0) + 128
	return [Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, paint), Image.create_from_data(w, h, false, Image.FORMAT_RG8, flow),
		cells, Image.create_from_data(w, h, false, Image.FORMAT_R8, when)]


## The haze over `m`'s ground: `unlocked` says which places' trails are lit. `fresh` (node id -> its turn, from 0): places
## opened just now - their trails start grey, and light along their length as show_to goes from 0 to 1.
static func build(m: MapData, unlocked: Callable, fresh := {}) -> Node3D:
	var lines := routes(m)
	if lines.is_empty():
		return null
	var made := _paint(m, lines, unlocked, fresh, false)
	var cells: Dictionary = made[2]
	var mat := _material()
	mat.set_shader_parameter(&"paint", ImageTexture.create_from_image(made[0]))
	mat.set_shader_parameter(&"flow", ImageTexture.create_from_image(made[1]))
	mat.set_shader_parameter(&"land", Vector2(m.width, m.depth) * MapData.CELL)
	if not fresh.is_empty():
		mat.set_shader_parameter(&"paint_was", ImageTexture.create_from_image(_paint(m, lines, unlocked, fresh, true)[0]))
		mat.set_shader_parameter(&"when", ImageTexture.create_from_image(made[3]))
		mat.set_shader_parameter(&"show", 0.0)
	var root := Node3D.new()
	root.name = "Trails"
	var chunks := {}
	for c: Vector2i in cells:
		var at := c / CHUNK
		if not chunks.has(at):
			chunks[at] = [PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
		var g: Array = chunks[at]
		var ys := PackedFloat32Array([0, 0, 0, 0])
		if m.is_pool(c.x, c.y):
			ys.fill(m.pool_surface(c))
		elif m.has_land(c.x, c.y):
			var k := m.corners(c.x, c.y)
			for i in 4:
				ys[i] = k[i] * MapData.STEP
		else:
			continue
		var v: PackedVector3Array = g[0]
		var uv: PackedVector2Array = g[1]
		var ix: PackedInt32Array = g[2]
		var layers := 2 if Session.phone_web() else LIFTS.size()
		for l in layers:
			var from := v.size()
			for i in 4:  # (its corners: north-west, north-east, south-east, south-west; the terrain's own diagonal)
				v.append(Vector3((c.x + (1 if i == 1 or i == 2 else 0)) * MapData.CELL, ys[i] + float(LIFTS[l]), (c.y + (1 if i >= 2 else 0)) * MapData.CELL))
				uv.append(Vector2(float(l) / maxi(LIFTS.size() - 1, 1), 0))
			ix.append_array(PackedInt32Array([from, from + 1, from + 2, from, from + 2, from + 3]))
		g[0] = v
		g[1] = uv
		g[2] = ix
	for at: Vector2i in chunks:
		var g: Array = chunks[at]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g[0]
		arrays[Mesh.ARRAY_TEX_UV] = g[1]
		arrays[Mesh.ARRAY_INDEX] = g[2]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	root.set_meta(&"mat", mat)
	return root


## The fresh trails lit up to `k` (0 to 1: all of them).
static func show_to(trails: Node3D, k: float) -> void:
	if trails != null and trails.has_meta(&"mat"):
		(trails.get_meta(&"mat") as ShaderMaterial).set_shader_parameter(&"show", 2.0 if k >= 1.0 else k)


## The trail that leads to place `id`, from its other end to it, as points on the ground (none: it has no trail).
static func way_to(m: MapData, id: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	for ln: Array in routes(m):
		if str((ln[2] as Dictionary).get("id", "")) != id or not m.is_cleared(ln[1]):
			continue
		for p: Vector2 in ln[0]:
			var c := Vector2i(int(p.x), int(p.y))
			out.append(Vector3(p.x * MapData.CELL, m.cell_top(c).y if m.has_ground(c.x, c.y) else 0.0, p.y * MapData.CELL))
		break
	return out


static func _material() -> ShaderMaterial:
	if _shader == null:
		_shader = load("res://shaders/trail_haze.gdshader")
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.022
		fn.fractal_octaves = 4
		var img := fn.get_seamless_image(128, 128)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter(&"noise", _noise)
	return mat
