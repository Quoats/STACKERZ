class_name TreeModels extends RefCounted

## The islands' trees, pines, palms and bushes as proper low-poly models: canopies of lumpy leaf clusters (shaded
## darker underneath and lighter on top, speckled so they read as leaves, not a ball), trunks that taper and fork,
## pines in jagged tiers (snow on their tips in the snow), palms with drooping fronds. Each kind has a few shapes,
## picked by the prop's cell, so a wood isn't one tree copied. Vertex coloured, one material: MapBuilder.merge_static
## folds them all into one mesh. Built once per shape and theme, then shared.

static var _cache := {}
static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		_mat.roughness = 0.55  # (with the toon diffuse: one soft cel step from lit to shade, as the ink sheets')
		_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mat.metallic_specular = 0.05
	_mat.next_pass = InkLines.hull()  # (their ink line: InkLines; none in Performance mode)
	return _mat


static func clear_cache() -> void:
	_cache.clear()
	_mat = null
	FlowerModels.clear_cache()  # (the wildflowers share this material)


## A model of `kind` ("tree", "pine", "palm", "bush", "rock") for `theme`, the shape picked by `c`.
static func instance(kind: String, theme: String, c: Vector2i) -> MeshInstance3D:
	var shapes := 3
	var v := absi(hash(c * 7 + Vector2i(3, 1))) % shapes
	var key := "%s|%s|%d" % [kind, theme, v]
	if not _cache.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		match kind:
			"pine":
				_cache[key] = _pine(theme, v, rng)
			"palm":
				_cache[key] = _palm(v, rng)
			"bush":
				_cache[key] = _bush(theme, v, rng)
			"rock":
				_cache[key] = _rock(theme, v, rng)
			_:
				_cache[key] = _tree(theme, v, rng)
	var mi := MeshInstance3D.new()
	mi.mesh = _cache[key]
	mi.material_override = material()
	return mi


# --- palettes ------------------------------------------------------------------

static func _leaf_colours(theme: String) -> Array[Color]:
	match theme:
		"haunt":
			return [Color(0.34, 0.24, 0.44), Color(0.26, 0.3, 0.3), Color(0.44, 0.3, 0.5)]
		"alien":
			return [Color(0.66, 0.3, 0.82), Color(0.3, 0.7, 0.78), Color(0.8, 0.4, 0.7)]
		"snow":
			return [Color(0.2, 0.42, 0.32), Color(0.24, 0.48, 0.36), Color(0.18, 0.38, 0.3)]
		"castle":
			return [Color(0.3, 0.32, 0.2), Color(0.38, 0.3, 0.16), Color(0.26, 0.3, 0.22)]
		"west", "desert":
			return [Color(0.46, 0.58, 0.24), Color(0.54, 0.6, 0.26), Color(0.4, 0.52, 0.22)]
	return [Color(0.4, 0.78, 0.26), Color(0.5, 0.84, 0.28), Color(0.34, 0.7, 0.26), Color(0.6, 0.86, 0.24)]


const BARK := Color(0.42, 0.28, 0.16)
const BARK_DARK := Color(0.3, 0.2, 0.12)


# --- building blocks -------------------------------------------------------------

## A lumpy ball of leaves: an icosphere pushed in and out by noise, coloured darker underneath, lighter on top,
## each face a touch its own (the speckle that makes it read as leaves).
static func _blob(st: SurfaceTool, at: Vector3, r: Vector3, col: Color, rng: RandomNumberGenerator, lumps := 0.22) -> void:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0), Vector3(0, -1, t),
		Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t), Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6],
		[7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	# one subdivision: 80 faces, round enough, still cheap
	var mids := {}
	var sub: Array = []
	for f: Array in faces:
		var m: Array[int] = []
		for e in 3:
			var a: int = f[e]
			var b: int = f[(e + 1) % 3]
			var k := Vector2i(mini(a, b), maxi(a, b))
			if not mids.has(k):
				verts.append((verts[a] + verts[b]) * 0.5)
				mids[k] = verts.size() - 1
			m.append(mids[k])
		sub.append([f[0], m[0], m[2]])
		sub.append([f[1], m[1], m[0]])
		sub.append([f[2], m[2], m[1]])
		sub.append([m[0], m[1], m[2]])
	var push := PackedFloat32Array()
	for i in verts.size():
		verts[i] = verts[i].normalized()
		push.append(1.0 + (rng.randf() - 0.5) * 2.0 * lumps)
	for f: Array in sub:
		var p: Array[Vector3] = []
		for i in 3:
			var vi: int = f[i]
			p.append(at + verts[vi] * push[vi] * r)
		var n := (p[1] - p[0]).cross(p[2] - p[0]).normalized()
		var order := [0, 2, 1]  # (Godot's front faces wind clockwise: an outward face goes in reversed, else it's culled)
		if n.dot(p[0] - at) < 0.0:
			n = -n
			order = [0, 1, 2]
		var up := (n.y + 1.0) * 0.5  # 0 underneath .. 1 on top
		var c := col.darkened(0.22 * (1.0 - up)).lightened(0.22 * up * up)
		var speck := rng.randf()
		if speck > 0.9:
			c = c.lightened(0.12)
		elif speck < 0.08:
			c = c.darkened(0.08)
		for i: int in order:  # (soft: each corner's normal leans out from the cluster's middle, so it shades round, not faceted)
			st.set_color(c)
			st.set_normal((n * 0.35 + (p[i] - at).normalized() * 0.65).normalized())
			st.add_vertex(p[i])


## A triangle's corners in the order that makes it face `toward` (Godot's front faces wind clockwise).
static func _facing(tri: Array, toward: Vector3) -> Array:
	var raw: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
	return [tri[0], tri[2], tri[1]] if raw.dot(toward) > 0.0 else tri


## A tapered, slightly bent log from a to b (radius ra at a, rb at b), six sided.
static func _log(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, col: Color) -> void:
	var axis := (b - a).normalized()
	var side := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var side2 := axis.cross(side)
	var n := 6
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var d0 := side * cos(a0) + side2 * sin(a0)
		var d1 := side * cos(a1) + side2 * sin(a1)
		var c := col if i % 2 == 0 else col.darkened(0.12)
		var quad := [a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb]
		var nn := ((d0 + d1) * 0.5).normalized()
		for k in [0, 2, 1, 0, 3, 2]:  # (clockwise from outside: Godot's front faces)
			st.set_color(c)
			st.set_normal(nn)
			st.add_vertex(quad[k])


# --- the kinds ---------------------------------------------------------------------

## A broadleaf: a trunk that forks into two or three branches, a canopy of several leaf clusters round their tips.
## Shapes: 0 a round oak, 1 a tall poplar, 2 a wide spreading one.
static func _tree(theme: String, v: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var greens := _leaf_colours(theme)
	var base: Color = greens[v % greens.size()]
	var h: float = [1.2, 1.6, 1.0][v]
	var top := Vector3(rng.randf_range(-0.08, 0.08), h, rng.randf_range(-0.08, 0.08))
	_log(st, Vector3.ZERO, top, 0.16, 0.1, BARK)
	_log(st, Vector3(0, -0.05, 0), Vector3(0, 0.25, 0), 0.22, 0.16, BARK_DARK)  # (a flared foot)
	var tips: Array[Vector3] = [top]
	var branches: int = [2, 2, 3][v]
	for i in branches:
		var a: float = TAU * i / branches + rng.randf() * 0.8
		var out: float = [0.45, 0.25, 0.7][v]
		var tip := top + Vector3(cos(a) * out, rng.randf_range(0.15, 0.4), sin(a) * out)
		_log(st, top * 0.85, tip, 0.08, 0.05, BARK)
		tips.append(tip)
	var size: float = [0.62, 0.45, 0.58][v]
	for tip in tips:
		var shade: Color = greens[rng.randi() % greens.size()].lerp(base, 0.6)
		var stretch := Vector3(1.0, float([0.85, 1.5, 0.7][v]), 1.0)
		_blob(st, tip + Vector3(0, size * 0.35, 0), stretch * size * rng.randf_range(0.9, 1.15), shade, rng)
	# a crown on top and a few small clumps round the edge, so the outline isn't round
	_blob(st, top + Vector3(0, size * float([1.0, 1.6, 0.7][v]), 0), Vector3(1.0, float([0.9, 1.4, 0.7][v]), 1.0) * size * 0.95, base.lightened(0.05), rng)
	for i in 4:
		var a := rng.randf() * TAU
		var at := top + Vector3(cos(a) * size * 0.9, size * rng.randf_range(0.1, 0.9), sin(a) * size * 0.9)
		_blob(st, at, Vector3.ONE * size * rng.randf_range(0.35, 0.5), greens[rng.randi() % greens.size()], rng, 0.3)
	return MapBuilder.keep_arrays(st.commit_to_arrays())


## A pine: a straight trunk and four or five jagged cone tiers, narrowing up; snow on each tier's top in the snow.
static func _pine(theme: String, v: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var green: Color = _leaf_colours("snow" if theme in ["snow", "castle"] else theme)[v % 3].darkened(0.05)
	var snowy := theme == "snow"
	_log(st, Vector3.ZERO, Vector3(0, 0.6, 0), 0.12, 0.09, BARK_DARK)
	var tiers := 4 + v % 2
	var y := 0.35
	var r := 0.8
	for t in tiers:
		var hgt := 0.75 - t * 0.06
		var n := 9
		var apex := Vector3(rng.randf_range(-0.03, 0.03), y + hgt, rng.randf_range(-0.03, 0.03))
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var j0 := r * (1.0 + (0.18 if i % 2 == 0 else -0.08))  # (a jagged rim: boughs, not a smooth cone)
			var j1 := r * (1.0 + (0.18 if (i + 1) % 2 == 0 else -0.08))
			var p0 := Vector3(cos(a0) * j0, y - (0.06 if i % 2 == 0 else 0.0), sin(a0) * j0)
			var p1 := Vector3(cos(a1) * j1, y - (0.06 if (i + 1) % 2 == 0 else 0.0), sin(a1) * j1)
			var nn := (p1 - p0).cross(apex - p0).normalized()
			if nn.y < 0.0:
				nn = -nn
			var c := green.lightened(0.08 * t).darkened(0.1 if i % 3 == 0 else 0.0)
			for p in _facing([p0, apex, p1], nn):
				var pc := c
				if snowy and p == apex:
					pc = Color(0.94, 0.97, 1.0)
				st.set_color(pc)
				st.set_normal(nn)
				st.add_vertex(p)
			for p in _facing([p0, p1, Vector3(0, y + 0.05, 0)], Vector3.DOWN):  # (the underside, dark)
				st.set_color(green.darkened(0.45))
				st.set_normal(Vector3.DOWN)
				st.add_vertex(p)
		y += hgt * 0.55
		r *= 0.74
	return MapBuilder.keep_arrays(st.commit_to_arrays())


## A palm: a curving trunk of stacked rings and a crown of drooping fronds, each a long strip with a fold.
static func _palm(v: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	var seg := 6
	var prev := Vector3.ZERO
	for i in seg:
		var t := float(i + 1) / seg
		var at := Vector3(0, t * 1.9, 0) + lean * t * t
		_log(st, prev, at, 0.12 - t * 0.03, 0.1 - t * 0.03, BARK if i % 2 == 0 else BARK.lightened(0.1))
		prev = at
	var top := prev
	var fronds := 7 + v
	var leaf := Color(0.3, 0.62, 0.2)
	for i in fronds:
		var a := TAU * i / fronds + rng.randf() * 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-dir.z, 0, dir.x)
		var pts: Array[Vector3] = []
		for k in 5:  # (out and up, then drooping)
			var d := float(k) / 4.0
			pts.append(top + dir * d * 1.15 + Vector3(0, 0.25 * d - 0.9 * d * d, 0))
		for k in 4:
			var w0 := 0.22 * sin(PI * (k / 4.0 + 0.1))
			var w1 := 0.22 * sin(PI * ((k + 1) / 4.0 + 0.1))
			var c := leaf.lightened(0.05 * k) if i % 2 == 0 else leaf.darkened(0.08)
			var mid0 := pts[k] + Vector3(0, 0.05, 0)
			var mid1 := pts[k + 1] + Vector3(0, 0.05, 0)
			for tri in [[mid0, pts[k] + side * w0, pts[k + 1] + side * w1], [mid0, pts[k + 1] + side * w1, mid1],
					[mid0, mid1, pts[k + 1] - side * w1], [mid0, pts[k + 1] - side * w1, pts[k] - side * w0]]:
				var nn: Vector3 = ((tri[1] - tri[0]).cross(tri[2] - tri[0])).normalized()
				if nn.y < 0.0:
					nn = -nn
				for p in _facing(tri, nn) + _facing(tri, -nn):  # (a frond: both sides, seen from under it too)
					st.set_color(c)
					st.set_normal(nn)
					st.add_vertex(p)
	for i in 3:  # coconuts
		var a := TAU * i / 3.0
		_blob(st, top + Vector3(cos(a) * 0.12, -0.12, sin(a) * 0.12), Vector3.ONE * 0.09, Color(0.45, 0.3, 0.15), rng, 0.1)
	return MapBuilder.keep_arrays(st.commit_to_arrays())


## A bush: three to five leaf clusters hugging the ground, now and then dotted with berries or blossoms.
static func _bush(theme: String, v: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var greens := _leaf_colours(theme)
	var n := 3 + v
	for i in n:
		var a := TAU * i / n + rng.randf() * 0.5
		var at := Vector3(cos(a) * 0.22, 0.3 + rng.randf() * 0.1, sin(a) * 0.22)
		_blob(st, at, Vector3(1.0, 0.8, 1.0) * rng.randf_range(0.3, 0.4), greens[rng.randi() % greens.size()], rng, 0.28)
	_blob(st, Vector3(0, 0.45, 0), Vector3(1.0, 0.8, 1.0) * 0.36, greens[0].lightened(0.06), rng, 0.28)
	if v != 1:  # berries or blossoms
		var dot: Color = [Color(0.9, 0.15, 0.2), Color(1, 1, 1), Color(0.95, 0.5, 0.75)][v]
		for i in 7:
			var a := rng.randf() * TAU
			var e := rng.randf_range(0.2, 0.9)
			var at := Vector3(cos(a) * 0.4 * (1.0 - e * 0.4), 0.3 + e * 0.35, sin(a) * 0.4 * (1.0 - e * 0.4))
			_blob(st, at, Vector3.ONE * 0.05, dot, rng, 0.05)
	return MapBuilder.keep_arrays(st.commit_to_arrays())


## A boulder: one big lumpy stone (two or three on shape 2, a little pile), the theme's rock colour, mossy on top
## in the green worlds. About 1.1 wide and 0.7 high at size 1, sitting on its base.
static func _rock(theme: String, v: int, rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols: Dictionary = {"west": Color(0.72, 0.46, 0.32), "desert": Color(0.82, 0.62, 0.4), "castle": Color(0.34, 0.31, 0.31),
		"alien": Color(0.5, 0.4, 0.62), "snow": Color(0.58, 0.62, 0.68), "haunt": Color(0.4, 0.37, 0.46)}
	var base: Color = cols.get(theme, Color(0.58, 0.55, 0.52))
	var stones := [[Vector3(0, 0.3, 0), Vector3(0.6, 0.42, 0.5)]] if v != 2 else 		[[Vector3(-0.2, 0.28, 0), Vector3(0.48, 0.36, 0.42)], [Vector3(0.32, 0.2, 0.15), Vector3(0.32, 0.26, 0.3)],
		[Vector3(0.05, 0.14, -0.35), Vector3(0.24, 0.18, 0.22)]]
	if v == 1:
		stones = [[Vector3(0, 0.38, 0), Vector3(0.48, 0.52, 0.44)]]  # (a taller one)
	for sdef in stones:
		var c: Color = base.lightened(rng.randf_range(-0.06, 0.08))
		_blob(st, sdef[0], sdef[1], c, rng, 0.2)
		if theme in ["meadow", "pirate", "haunt"]:  # (a cap of moss)
			var at: Vector3 = sdef[0] + Vector3(0, (sdef[1] as Vector3).y * 0.62, 0)
			_blob(st, at, Vector3(sdef[1].x * 0.7, sdef[1].y * 0.32, sdef[1].z * 0.7), Color(0.34, 0.56, 0.22), rng, 0.3)
	return MapBuilder.keep_arrays(st.commit_to_arrays())
