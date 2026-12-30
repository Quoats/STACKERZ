class_name FlowerModels extends RefCounted

## The wildflowers ("flower" props): 12 kinds in 24 colours. On the islands and in 3D levels each is a little
## model (MapBuilder); in the 2D levels and the editors it's its ink sprite from assets/gen/flowers.png
## (tools/make_flowers.py: rows are the kinds, columns the colours, in these same orders). Which kind and colour
## a flower is comes from its cell (pick), so a flower looks the same in 2D, 3D and the editor. Presentation only.
##
## The models: a curved stem (darker at the foot), a leaf or two folded down their middle, and the head built
## from proper petals - each a cupped spoon (or a point, or a round), darker at its base and lighter at its tip,
## with a vein down its middle, two sided - round a domed centre dotted with seeds. Some cells grow a clump of
## two or three. Vertex coloured, one material (TreeModels.material()), so MapBuilder.merge_static batches them.
## Built once per kind, colour and shape, then shared.

const FLOWER_KINDS := ["daisy", "tulip", "sunburst", "bluebell", "poppy", "star", "cosmos", "lavender", "rose", "pom",
	"lily", "forgetmenot"]
const FLOWER_COLOURS := ["#e8383d", "#b8203e", "#ff7a5c", "#ff9a2e", "#ffc23a", "#ffe14d", "#fff27a", "#b6e85a",
	"#6fe0b0", "#3fc8c8", "#5ec8ff", "#4a8cff", "#4e5ae0", "#8a5cf0", "#b46cff", "#e05ce0",
	"#ff4fa0", "#ff8fc8", "#ffb8a0", "#ffffff", "#fff0c8", "#d8b8ff", "#ff5a7a", "#a8f0ff"]
const SHEET := "res://assets/gen/flowers.png"
const FRAME := Vector2i(72, 96)  # (one flower in the sheet, its stem's foot at the bottom middle)
const VARIANTS := 4  # shapes per kind and colour: 0, 1 one stem; 2 two; 3 three
const STEM := Color("#4f9a3a")
const LEAF := Color("#62b043")
const FINE := [0.0, 0.3, 0.6, 0.85, 1.0]  # (rows down a petal: more for the big ones)
const MID := [0.0, 0.35, 0.7, 1.0]
const SIMPLE := [0.0, 0.55, 1.0]
const HEAD := 1.22  # (the heads, big on their stems as the sprites draw them)

static var _cache := {}
static var _icons := {}
static var meshes := {}  # (other little props' meshes, kept here to be dropped with ours: MapBuilder.mushroom)


## Made ahead (IslandBake): each kind and shape's [corners, normals, triangles], and each flower's colours over them.
static var ready_shapes := {}   # Vector2i(kind, shape) -> its arrays (every colour's the same)
static var ready_colours := {}  # a flower's key -> PackedColorArray


static func clear_cache() -> void:
	ready_shapes.clear()
	ready_colours.clear()
	_cache.clear()
	_icons.clear()
	meshes.clear()


## The meshes kept between visits too (an exported build only: its BuildInfo.ID is a hash of all the game's code
## and data, so a file only ever matches the very build that wrote it). Building an island's few hundred different
## wildflowers was most of the time its props took to put in, on every first visit; read back, a few milliseconds.
const DISK_DIR := "user://cache"
static var _disk_read := false
static var _disk_new := false
static var disk_test := false  # (tests: on in a dev run too)


static func _disk_path() -> String:
	return "%s/props_%s.bin" % [DISK_DIR, BuildInfo.ID.left(16)]


static func _disk_on() -> bool:
	return BuildInfo.ID != "dev" or disk_test


## Reads what an earlier visit kept (once a run).
static func disk_read() -> void:
	IslandBake.props()
	if _disk_read or not _disk_on():
		return
	_disk_read = true
	var f := FileAccess.open_compressed(_disk_path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	HitchLog.mark("    props cache: opened")
	var d: Variant = f.get_var()
	f.close()
	HitchLog.mark("    props cache: read")
	if not d is Dictionary:
		return
	for part: String in ["flowers", "meshes"]:
		var into: Dictionary = _cache if part == "flowers" else meshes
		var got: Variant = (d as Dictionary).get(part)
		if not got is Dictionary:
			continue
		for key: Variant in got:
			if into.has(key) or not got[key] is Array:
				continue
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, got[key])
			into[key] = mesh
	HitchLog.mark("    props cache: meshes made")


## Keeps them for the next visit, if any were built this time.
static func disk_write() -> void:
	if not _disk_new or not _disk_on():
		return
	_disk_new = false
	var d := {"flowers": {}, "meshes": {}}
	for part: String in ["flowers", "meshes"]:
		var from: Dictionary = _cache if part == "flowers" else meshes
		for key: Variant in from:
			var mesh := from[key] as ArrayMesh
			if mesh != null and mesh.get_surface_count() == 1:
				d[part][key] = mesh.surface_get_arrays(0)
	DirAccess.make_dir_recursive_absolute(DISK_DIR)
	for old in DirAccess.get_files_at(DISK_DIR):  # (an older build's: never read again)
		if old.begins_with("props_") and DISK_DIR + "/" + old != _disk_path():
			DirAccess.remove_absolute(DISK_DIR + "/" + old)
	var f := FileAccess.open_compressed(_disk_path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f != null:
		f.store_var(d)
		f.close()


## A mesh was built that the disk doesn't have yet.
static func built_new() -> void:
	_disk_new = true


## Which flower grows at `c`: Vector2i(kind, colour), indexes into FLOWER_KINDS / FLOWER_COLOURS.
static func pick(c: Vector2i) -> Vector2i:
	return Vector2i(absi(hash(c * 13 + Vector2i(5, 2))) % FLOWER_KINDS.size(),
		absi(hash(c * 29 + Vector2i(11, 7))) % FLOWER_COLOURS.size())


## The ink sprite of the flower at `c` (its frame of the sheet).
static func icon(c: Vector2i) -> Texture2D:
	return frame(pick(c))


## The ink sprite of flower `kc` (Vector2i(kind, colour)).
static func frame(kc: Vector2i) -> Texture2D:
	if not _icons.has(kc):
		var sheet := load(SHEET) as Texture2D
		if sheet == null:
			return null
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(kc.y * FRAME.x, kc.x * FRAME.y, FRAME.x, FRAME.y)
		_icons[kc] = at
	return _icons[kc]


## The model of the flower at `c` (round its foot), turned its own way.
static func instance(c: Vector2i) -> MeshInstance3D:
	var kc := pick(c)
	var v := absi(hash(c * 7 + Vector2i(1, 9))) % VARIANTS
	var key := Vector3i(kc.x, kc.y, v)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_of(key)
	mi.material_override = TreeModels.material()
	mi.rotation.y = float(absi(hash(c * 5 + Vector2i(2, 3))) % 628) / 100.0
	return mi


## The mesh of flower `key` (kind, colour, shape), made the first time it's asked for.
static func mesh_of(key: Vector3i) -> ArrayMesh:
	if not _cache.has(key):
		disk_read()
	if not _cache.has(key) and ready_colours.has(key):
		var shape: Array = ready_shapes[Vector2i(key.x, key.z)]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = shape[0]
		arrays[Mesh.ARRAY_NORMAL] = shape[1]
		arrays[Mesh.ARRAY_COLOR] = ready_colours[key]
		arrays[Mesh.ARRAY_INDEX] = shape[2]
		_cache[key] = MapBuilder.keep_arrays(arrays)
	if not _cache.has(key):
		_cache[key] = _build(key.x, key.y, key.z)
		built_new()
	return _cache[key]


static func _build(kind: int, colour: int, v: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(kind, 5, v * 31 + 7))  # (the same shapes in every colour: they pack together small - IslandBake)
	var col := Color(FLOWER_COLOURS[colour])
	var name: String = FLOWER_KINDS[kind]
	var stems: int = [1, 1, 2, 3][v]
	var a0 := rng.randf() * TAU
	for i in stems:
		var base := Vector3.ZERO
		var k := 1.0
		if stems > 1:
			var a := a0 + i * TAU / stems + rng.randf_range(-0.3, 0.3)
			base = Vector3(cos(a), 0, sin(a)) * (0.04 if i == 0 else 0.1 + rng.randf() * 0.05)
			k = 1.0 if i == 0 else 0.72 + rng.randf() * 0.16
		_one(st, name, col, base, k, rng)
	st.index()
	return st.commit()


## One stem of `name` from `base`, `k` times the size.
static func _one(st: SurfaceTool, name: String, col: Color, base: Vector3, k: float, rng: RandomNumberGenerator) -> void:
	var la := atan2(base.z, base.x) + rng.randf_range(-0.6, 0.6) if base != Vector3.ZERO else rng.randf() * TAU
	var lean_dir := Vector3(cos(la), 0, sin(la))
	var across := Vector3(-lean_dir.z, 0, lean_dir.x)
	var h := (0.5 + rng.randf() * 0.07) * k
	var lean := (0.04 + rng.randf() * 0.06) * k
	var tilt := rng.randf_range(0.35, 0.6)
	match name:
		"tulip", "rose", "pom":
			tilt = rng.randf_range(0.05, 0.2)
		"sunburst":
			h *= 1.08
		"lavender":
			h *= 1.12
	if name == "bluebell":
		_bluebell(st, base, lean_dir, col, k, rng)
		return
	var top := base + lean_dir * lean + Vector3.UP * h
	var mid := base + lean_dir * (lean * 0.1) + Vector3.UP * (h * 0.5) + across * rng.randf_range(-0.03, 0.03) * k
	var pts := _curve(base, mid, top, 5)
	_tube(st, pts, 0.016 * k, 0.011 * k, STEM.darkened(0.25), STEM.lightened(0.06))
	var la2 := la + PI * 0.5 + rng.randf_range(-0.4, 0.4)
	var leaves := 2 if k > 0.9 or rng.randf() < 0.5 else 1
	for j in leaves:
		var t := 0.22 + 0.2 * j + rng.randf() * 0.06
		var at := _bez(base, mid, top, t)
		var a := la2 + PI * j + rng.randf_range(-0.3, 0.3)
		_leaf(st, at, Vector3(cos(a), 0, sin(a)), (0.19 + rng.randf() * 0.05) * k, 0.075 * k)
	var face := (Vector3.UP * cos(tilt) + lean_dir * sin(tilt)).normalized()
	if name == "lavender":
		_lavender(st, base, mid, top, col, k)
	elif name == "forgetmenot":
		_forgetmenot(st, top, col, k * HEAD, rng)
	else:
		_head(st, name, top, face, col, k * HEAD, rng)


static func _head(st: SurfaceTool, name: String, top: Vector3, face: Vector3, col: Color, s: float, rng: RandomNumberGenerator) -> void:
	var e1 := _perp(face)
	var e2 := face.cross(e1)
	var light := col.lightened(0.18)
	var a0 := rng.randf() * TAU
	match name:
		"daisy":
			for i in 12:
				var r := _radial(e1, e2, a0 + i * TAU / 12.0)
				_petal(st, top, (r + face * 0.15).normalized(), face, 0.15 * s, 0.042 * s, 0.3, 0.12, col, MID)
			_centre(st, top + face * 0.004 * s, face, 0.045 * s, 0.03 * s, _centre_for(col), _centre_for(col).darkened(0.5), 7, rng)
		"sunburst":
			for i in 14:
				var r := _radial(e1, e2, a0 + (i + 0.5) * TAU / 14.0)
				_petal(st, top - face * 0.004 * s, (r + face * 0.04).normalized(), face, 0.17 * s, 0.05 * s, 0.25, 0.08,
					col.darkened(0.18), MID)
			for i in 14:
				var r := _radial(e1, e2, a0 + i * TAU / 14.0)
				_petal(st, top, (r + face * 0.16).normalized(), face, 0.15 * s, 0.048 * s, 0.3, 0.12, col, MID)
			_centre(st, top + face * 0.006 * s, face, 0.062 * s, 0.036 * s, Color("#6a3a1c"), Color("#3a1e0e"), 14, rng)
			_centre(st, top + face * 0.03 * s, face, 0.022 * s, 0.012 * s, Color("#8a5a2a"), Color("#c88a3a"), 4, rng, 6)
		"tulip":
			for ring in 2:
				for i in 3:
					var r := _radial(e1, e2, a0 + (i + ring * 0.5) * TAU / 3.0)
					var out := (r * 0.42 + face).normalized()
					_petal(st, top + r * (0.02 if ring == 0 else 0.008) * s - face * 0.01 * s, out, -r, 0.17 * s,
						(0.12 if ring == 0 else 0.105) * s, 0.55, 0.28, col if ring == 0 else col.lightened(0.12), FINE)
		"poppy":
			for ring in 2:
				for i in 4:
					var r := _radial(e1, e2, a0 + (i + ring * 0.5) * TAU / 4.0)
					var up := 0.35 if ring == 0 else 0.7
					var out := (r * (1.0 - up) + face * up).normalized()
					_petal(st, top, out, (face - r * up * 0.5).normalized(), (0.15 if ring == 0 else 0.12) * s,
						(0.17 if ring == 0 else 0.14) * s, 0.35, 0.3, col.darkened(0.1) if ring == 0 and i % 2 == 0 else col, FINE, 2)
			_centre(st, top + face * 0.01 * s, face, 0.036 * s, 0.03 * s, Color("#2a1a2a"), Color("#0e080e"), 9, rng)
			_centre(st, top + face * 0.036 * s, face, 0.016 * s, 0.018 * s, Color("#7ad15a"), Color("#3a7a2a"), 0, rng, 6)
		"star":
			for i in 5:
				var r := _radial(e1, e2, a0 + i * TAU / 5.0)
				_petal(st, top, (r + face * 0.08).normalized(), face, 0.16 * s, 0.1 * s, 0.14, 0.08, col, MID, 1)
			var mid := Color("#ffd84a") if col.v > 0.97 and col.s < 0.05 else Color(1, 1, 1)
			_centre(st, top + face * 0.004 * s, face, 0.032 * s, 0.026 * s, mid, mid.darkened(0.3), 0, rng)
		"cosmos":
			for i in 8:
				var r := _radial(e1, e2, a0 + i * TAU / 8.0)
				_petal(st, top, (r + face * 0.12).normalized(), face, 0.15 * s, 0.085 * s, 0.22, 0.12, col, MID)
			_centre(st, top + face * 0.004 * s, face, 0.036 * s, 0.026 * s, _centre_for(col), Color("#c87a1a"), 6, rng)
		"rose":
			var rings := [[3, 0.07, 0.075, 0.95, 0.5], [5, 0.1, 0.1, 0.65, 0.4], [5, 0.125, 0.12, 0.3, 0.3]]
			for ri in rings.size():
				var spec: Array = rings[ri]
				for i in int(spec[0]):
					var r := _radial(e1, e2, a0 + ri * 0.6 + i * TAU / float(spec[0]))
					var up: float = spec[3]
					var out := (r * (1.0 - up) + face * up).normalized()
					var c := col.darkened(0.15) if ri == 0 else (col if ri == 1 else col.lightened(0.04))
					_petal(st, top + r * 0.008 * ri * s, out, (face * (1.0 - up) - r * up).normalized(), float(spec[1]) * s,
						float(spec[2]) * s, 0.6, float(spec[4]), c, FINE)
			_sepals(st, top - face * 0.01 * s, face, e1, e2, s, 5, a0 + 0.3)
		"pom":
			TreeModels._blob(st, top + face * 0.075 * s, Vector3(0.095, 0.085, 0.095) * s, col, rng, 0.28)
			_sepals(st, top, face, e1, e2, s, 4, a0)
		"lily":
			for i in 6:
				var r := _radial(e1, e2, a0 + i * TAU / 6.0)
				_petal(st, top, (r + face * 0.55).normalized(), face, 0.19 * s, 0.065 * s, 0.3, -0.3,
					col if i % 2 == 0 else light, MID, 1)
			_centre(st, top + face * 0.004 * s, face, 0.016 * s, 0.014 * s, Color("#d8e870"), Color("#a0b040"), 0, rng, 6)
			for i in 5:
				var r := _radial(e1, e2, a0 + 0.5 + i * TAU / 5.0)
				var tip := top + face * 0.09 * s + r * 0.04 * s
				_tube(st, [top, top + face * 0.05 * s + r * 0.015 * s, tip], 0.0035 * s, 0.0025 * s, Color("#e8e0b0"),
					Color("#f4eccc"))
				_bud(st, tip, Vector3(0.008, 0.006, 0.008) * s, Color("#c86a1a"))


## Bluebells: a stalk that arches over, three bells hanging off it on little stalks.
static func _bluebell(st: SurfaceTool, base: Vector3, d: Vector3, col: Color, k: float, rng: RandomNumberGenerator) -> void:
	var c := base + Vector3.UP * 0.48 * k + d * 0.11 * k
	var pts: Array = [base, base + Vector3.UP * 0.25 * k]
	for j in 7:
		var a := PI - j * (PI * 0.85) / 6.0
		pts.append(c + d * cos(a) * 0.11 * k + Vector3.UP * sin(a) * 0.2 * k)
	_tube(st, pts, 0.015 * k, 0.008 * k, STEM.darkened(0.25), STEM.lightened(0.06))
	var side := Vector3(-d.z, 0, d.x)
	for j in 2:
		var at := (pts[1] as Vector3).lerp(pts[0], 0.3 + 0.35 * j)
		var a := atan2(side.z, side.x) + PI * j + rng.randf_range(-0.4, 0.4)
		_leaf(st, at, Vector3(cos(a), 0, sin(a)), 0.16 * k, 0.055 * k)
	for j: int in [4, 6, 8]:
		var at: Vector3 = pts[j]
		var hang := (0.03 + 0.008 * (j % 3)) * k
		var end := at - Vector3.UP * hang + d * (0.03 if j == 4 else 0.006) * k
		_tube(st, [at, at.lerp(end, 0.5) + Vector3.UP * 0.006 * k, end], 0.004 * k, 0.003 * k, STEM, STEM)
		_bell(st, end, (-Vector3.UP + d * 0.25).normalized(), 0.042 * k, col)


## A hanging bell: a cup from `top` down `axis` (`r` across its mouth), its lip flared into five points. Two sided.
static func _bell(st: SurfaceTool, top: Vector3, axis: Vector3, r: float, col: Color) -> void:
	var e1 := _perp(axis)
	var e2 := axis.cross(e1)
	var seg := 10
	var prof := [[0.0, 0.0], [0.25, 0.62], [0.75, 0.92], [1.45, 1.0]]  # [depth x r, radius x r]
	var prev: Array = []
	for k in prof.size() + 1:
		var row: Array = []
		var f := float(k) / float(prof.size())
		var c := col.darkened(0.3).lerp(col.lightened(0.15), f)
		for j in seg + 1:
			var ang := TAU * float(j % seg) / seg
			var dir := e1 * cos(ang) + e2 * sin(ang)
			var depth: float
			var rad: float
			if k < prof.size():
				depth = float(prof[k][0])
				rad = float(prof[k][1])
			else:  # the lip: five points flared out
				var tip := j % 2 == 0
				depth = 1.62 if tip else 1.5
				rad = 1.5 if tip else 1.15
			var p := top + axis * (depth * r) + dir * (rad * r)
			row.append([p, c.lightened(0.1) if k == prof.size() and j % 2 == 0 else c, (dir - axis * 0.25).normalized()])
			if k == 0:
				break
		if not prev.is_empty():
			_strip(st, prev, row, true)
		prev = row


## Lavender: buds in little whorls up the top of the stem, smaller toward the tip.
static func _lavender(st: SurfaceTool, base: Vector3, mid: Vector3, top: Vector3, col: Color, k: float) -> void:
	var light := col.lightened(0.25)
	var levels := 9
	for l in levels:
		var f := float(l) / float(levels - 1)
		var t := 0.55 + 0.45 * f
		var at := _bez(base, mid, top, t) + Vector3.UP * 0.02 * k
		var rad := 0.026 * (1.0 - 0.45 * f) * k
		for j in 3:
			var a := l * 1.1 + j * TAU / 3.0
			var d := Vector3(cos(a), 0.15, sin(a))
			_bud(st, at + d * rad, Vector3(0.02, 0.028, 0.02) * (1.0 - 0.35 * f) * k, light if (l + j) % 2 == 0 else col)


## Forget-me-nots: the stem splits into five little florets at the top.
static func _forgetmenot(st: SurfaceTool, top: Vector3, col: Color, k: float, rng: RandomNumberGenerator) -> void:
	var split := top - Vector3.UP * 0.08 * k
	var a0 := rng.randf() * TAU
	var spots: Array = [Vector3(0, 0.02, 0)]
	for i in 4:
		var a := a0 + i * TAU / 4.0 + rng.randf_range(-0.3, 0.3)
		spots.append(Vector3(cos(a) * 0.085, -0.02 - rng.randf() * 0.04, sin(a) * 0.085))
	for i in spots.size():
		var at: Vector3 = top + (spots[i] as Vector3) * k
		if i > 0:
			_tube(st, [split, split.lerp(at, 0.5) + Vector3.UP * 0.02 * k, at], 0.006 * k, 0.004 * k, STEM, STEM.lightened(0.06))
		var off := Vector3((spots[i] as Vector3).x, 0, (spots[i] as Vector3).z)
		var face := (Vector3.UP + off * 6.0).normalized()
		var e1 := _perp(face)
		var e2 := face.cross(e1)
		var b := rng.randf() * TAU
		for j in 5:
			var r := _radial(e1, e2, b + j * TAU / 5.0)
			_petal(st, at, (r + face * 0.1).normalized(), face, 0.052 * k, 0.056 * k, 0.25, 0.15, col, SIMPLE, 2)
		_centre(st, at + face * 0.002 * k, face, 0.012 * k, 0.008 * k, Color("#ffe14d"), Color("#ffe14d"), 0, rng, 5)


# --- parts -------------------------------------------------------------------------

## One petal from `at`: its spine out along `out` (bent toward `face` by `curl`; less than 0 curls it back),
## `width` across, cupped (its edges rise toward `face`). Darker at its base, lighter at its tip, a darker vein
## down its middle. Shape 0 a spoon, 1 a point, 2 a broad round. Two sided.
static func _petal(st: SurfaceTool, at: Vector3, out: Vector3, face: Vector3, length: float, width: float, cup: float,
		curl: float, col: Color, rows: Array, shape := 0) -> void:
	var side := face.cross(out).normalized()
	var base_c := _base_of(col)
	var tip_c := col.lightened(0.3)
	var prev: Array = []
	for t: float in rows:
		var w := width * 0.5 * _profile(t, shape)
		var tangent := (out * length + face * (2.0 * curl * length * t)).normalized()
		var n0 := (face - tangent * face.dot(tangent)).normalized()
		var spine := at + out * (length * t) + face * (curl * length * t * t)
		var c := base_c.lerp(tip_c, pow(t, 0.8))
		var row: Array = []
		if w < 0.0015:
			row.append([spine, c, n0])
		else:
			for sx: float in [-1.0, 0.0, 1.0]:
				var p := spine + side * (sx * w) + n0 * (cup * w * sx * sx)
				row.append([p, c.darkened(0.1) if sx == 0.0 else c, (n0 - side * (2.0 * cup * sx)).normalized()])
		if not prev.is_empty():
			_strip(st, prev, row, true)
		prev = row


## A petal's colour at its base: deeper and a touch warmer (not muddy), a pale one just a shade darker.
static func _base_of(col: Color) -> Color:
	if col.s < 0.12:
		return Color.from_hsv(0.1, col.s + 0.06, col.v * 0.93)
	return Color.from_hsv(fposmod(col.h - 0.025, 1.0), minf(1.0, col.s * 1.1 + 0.12), col.v * 0.74)


static func _profile(t: float, shape: int) -> float:
	match shape:
		1:
			return sin(PI * pow(t, 0.8))
		2:
			return pow(maxf(sin(PI * pow(t, 1.3)), 0.0), 0.55)
	return sin(PI * pow(t, 1.6))


## Little green sepals under a head (pointing out and down).
static func _sepals(st: SurfaceTool, at: Vector3, face: Vector3, e1: Vector3, e2: Vector3, s: float, n: int, a0: float) -> void:
	for i in n:
		var r := _radial(e1, e2, a0 + i * TAU / n)
		_petal(st, at, (r - face * 0.45).normalized(), face, 0.07 * s, 0.032 * s, 0.2, 0.1, STEM, SIMPLE, 1)


## A leaf from `at` along `out` (level): rising then drooping, folded up along its midrib. Two sided.
static func _leaf(st: SurfaceTool, at: Vector3, out: Vector3, length: float, width: float) -> void:
	var up := Vector3.UP
	var side := up.cross(out).normalized()
	var prev: Array = []
	for t: float in [0.0, 0.3, 0.65, 1.0]:
		var spine := at + out * (length * t) + up * (length * (0.5 * t - 0.6 * t * t))
		var tangent := (out + up * (0.5 - 1.2 * t)).normalized()
		var n0 := (up - tangent * up.dot(tangent)).normalized()
		var w := width * 0.5 * sin(PI * pow(t, 0.75))
		var c := LEAF.darkened(0.25).lerp(LEAF.lightened(0.18), t)
		var row: Array = []
		if w < 0.0015:
			row.append([spine, c, n0])
		else:
			for sx: float in [-1.0, 0.0, 1.0]:
				var p := spine + side * (sx * w) + n0 * (0.35 * w * absf(sx))
				row.append([p, c.lightened(0.12) if sx == 0.0 else c, (n0 - side * (0.35 * sx)).normalized()])
		if not prev.is_empty():
			_strip(st, prev, row, true)
		prev = row


## A flower's middle: a low dome on `face` (`r` round, `h` high), dotted with `dots` seeds, and a disc under it.
static func _centre(st: SurfaceTool, at: Vector3, face: Vector3, r: float, h: float, col: Color, dot_col: Color,
		dots: int, rng: RandomNumberGenerator, seg := 8) -> void:
	var e1 := _perp(face)
	var e2 := face.cross(e1)
	var rings := [[1.0, 0.0], [0.72, 0.68], [0.0, 1.0]]  # [radius x r, height x h]
	var prev: Array = []
	var rim: Array = []
	for k in rings.size():
		var rr: float = float(rings[k][0]) * r
		var hh: float = float(rings[k][1]) * h
		var c := col.darkened(0.18).lerp(col.lightened(0.14), float(k) / 2.0)
		var row: Array = []
		if rr <= 0.0:
			row.append([at + face * hh, c, face])
		else:
			for j in seg + 1:
				var d := _radial(e1, e2, TAU * float(j % seg) / seg)
				row.append([at + d * rr + face * hh, c, (d * (1.0 - k * 0.4) + face * (0.4 + k * 0.4)).normalized()])
				if k == 0:
					rim.append([at + d * rr, col.darkened(0.35), -face])
		if not prev.is_empty():
			_strip(st, prev, row, false)
		prev = row
	_strip(st, [[at - face * h * 0.25, col.darkened(0.4), -face]], rim, false)
	for i in dots:
		var d := _radial(e1, e2, rng.randf() * TAU)
		var q := sqrt(rng.randf()) * 0.8
		var p := at + d * (q * r) + face * (h * sqrt(1.0 - q * q))
		_spot(st, p, (face + d * q).normalized(), r * 0.13, dot_col)


## A seed: a tiny three-sided bump at `p` standing out along `n`.
static func _spot(st: SurfaceTool, p: Vector3, n: Vector3, sr: float, col: Color) -> void:
	var e1 := _perp(n)
	var e2 := n.cross(e1)
	var tip := [p + n * sr * 0.8, col.lightened(0.1), n]
	var ring: Array = []
	for j in 4:
		var d := _radial(e1, e2, TAU * float(j % 3) / 3.0)
		ring.append([p + d * sr - n * sr * 0.3, col, (d + n).normalized()])
	_strip(st, [tip], ring, false)


## A bud: a little eight-faced gem round `at`, `r` its half sizes; lighter on top.
static func _bud(st: SurfaceTool, at: Vector3, r: Vector3, col: Color) -> void:
	var eq := [Vector3(r.x, 0, 0), Vector3(0, 0, r.z), Vector3(-r.x, 0, 0), Vector3(0, 0, -r.z)]
	for pole: Vector3 in [Vector3(0, r.y, 0), Vector3(0, -r.y, 0)]:
		var c := col.lightened(0.15) if pole.y > 0.0 else col.darkened(0.15)
		for i in 4:
			var p0: Vector3 = at + pole
			var p1: Vector3 = at + eq[i]
			var p2: Vector3 = at + eq[(i + 1) % 4]
			var n := (p1 - p0).cross(p2 - p0).normalized()
			if n.dot((p0 + p1 + p2) / 3.0 - at) < 0.0:
				n = -n
			_tri(st, [[p0, c, n], [p1, c, n], [p2, c, n]])


## A tube along `pts` (radius r0 at the start to r1 at the end), its rings kept from twisting.
static func _tube(st: SurfaceTool, pts: Array, r0: float, r1: float, c0: Color, c1: Color, sides := 4) -> void:
	var n := pts.size()
	var prev: Array = []
	var a := Vector3.ZERO
	for i in n:
		var p: Vector3 = pts[i]
		var tg := ((pts[mini(i + 1, n - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		a = _perp(tg) if i == 0 else (a - tg * a.dot(tg)).normalized()
		var b := tg.cross(a)
		var f := float(i) / float(n - 1)
		var r := lerpf(r0, r1, f)
		var c := c0.lerp(c1, f)
		var row: Array = []
		for j in sides + 1:
			var ang := TAU * float(j % sides) / sides
			var d := a * cos(ang) + b * sin(ang)
			row.append([p + d * r, c if j % 2 == 0 else c.darkened(0.08), d])
		if i > 0:
			_strip(st, prev, row, false)
		prev = row


# --- helpers -----------------------------------------------------------------------

## Joins two rows of a surface (each a list of [point, colour, normal] corners; a row of one is a tip).
static func _strip(st: SurfaceTool, ra: Array, rb: Array, two_sided: bool) -> void:
	if ra.size() == 1 and rb.size() == 1:
		return
	if ra.size() == 1 or rb.size() == 1:
		var tip: Array = ra[0] if ra.size() == 1 else rb[0]
		var row: Array = rb if ra.size() == 1 else ra
		for i in row.size() - 1:
			_tri(st, [tip, row[i], row[i + 1]], two_sided)
		return
	for i in mini(ra.size(), rb.size()) - 1:
		_tri(st, [ra[i], ra[i + 1], rb[i + 1]], two_sided)
		_tri(st, [ra[i], rb[i + 1], rb[i]], two_sided)


## One triangle of [point, colour, normal] corners, facing the way its normals point (Godot's front faces wind
## clockwise); two sided: its back as well, a shade darker.
static func _tri(st: SurfaceTool, v: Array, two_sided := false) -> void:
	var p0: Vector3 = v[0][0]
	var p1: Vector3 = v[1][0]
	var p2: Vector3 = v[2][0]
	var toward: Vector3 = (v[0][2] as Vector3) + (v[1][2] as Vector3) + (v[2][2] as Vector3)
	var order := [0, 2, 1] if (p1 - p0).cross(p2 - p0).dot(toward) > 0.0 else [0, 1, 2]
	for i: int in order:
		st.set_color(v[i][1])
		st.set_normal(v[i][2])
		st.add_vertex(v[i][0])
	if two_sided:
		for i: int in [order[0], order[2], order[1]]:
			st.set_color((v[i][1] as Color).darkened(0.05))
			st.set_normal(-(v[i][2] as Vector3))
			st.add_vertex(v[i][0])


static func _perp(v: Vector3) -> Vector3:
	return (v.cross(Vector3.UP) if absf(v.y) < 0.95 else v.cross(Vector3.RIGHT)).normalized()


static func _radial(e1: Vector3, e2: Vector3, a: float) -> Vector3:
	return e1 * cos(a) + e2 * sin(a)


static func _bez(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	return a * (1.0 - t) * (1.0 - t) + b * (2.0 * (1.0 - t) * t) + c * (t * t)


static func _curve(a: Vector3, b: Vector3, c: Vector3, n: int) -> Array:
	var out: Array = []
	for i in n + 1:
		out.append(_bez(a, b, c, float(i) / n))
	return out


## A middle that reads against the petals: brown on yellows, gold on the rest (as make_flowers.py).
static func _centre_for(col: Color) -> Color:
	return Color("#7a4a22") if col.r8 > 200 and col.g8 > 170 and col.b8 < 140 else Color("#ffc93a")
