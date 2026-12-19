class_name EntranceModels extends RefCounted

## The islands' level entrances: a little themed doorway on a rounded flagstone doorstep, one per level node,
## in place of the old stone block and its voxel miniature. Each island has its own: a hollow tree stump
## (meadow), an igloo (snow), a crypt mound (haunt), a round tower with a portcullis (castle), a mine in a red
## rock (west), a barrel on its side (pirate), a sandstone tomb (desert), a pod (alien). The door says how the
## level stands: shut and boarded up (locked: the whole thing dimmed), shut with its lamp lit (open), ajar on a
## warm glow with a gold pennant (cleared). The door is a mesh of its own on its hinge: it swings wide as someone
## goes in (swing(), WorldMap's way in). A boss's is bigger, with a horned crest over its door and
## red banners; a 3D course's has a round hatch with a swirl in the island's portal colour instead of a door.
## Smooth, patterned (bark, snow blocks, bricks, strata, staves, glyph bands), every part shaded with a second
## colour. Two vertex-coloured meshes (the body, its door) with TreeModels' toon material and ink line, built once
## per look and shared.
## Built round the node's top: the doorstep fills the node's square (DAIS wide, DAIS_H high: you step up onto
## it as before), the house on its back half (SOLID_LO..SOLID_HI, solid), its door facing +z (the camera).

const DAIS := 1.95
const DAIS_H := 0.45
const DOOR_Z := -0.06  # the door's face
## The house's solid box (unscaled, boss: BOSS_SCALE wider and taller), the players stand in front of it.
const SOLID_LO := Vector3(-0.82, 0.0, -0.95)
const SOLID_HI := Vector3(0.82, 1.8, -0.1)
const BOSS_SCALE := 1.16
const FLAG_AT := Vector3(0.8, DAIS_H, 0.68)
const LOCKED := 0
const OPEN := 1
const CLEARED := 2

static var _cache := {}
static var _dim: StandardMaterial3D


static func clear_cache() -> void:
	_cache.clear()
	_dim = null


## An entrance for `theme` (course: a 3D course's hatch; boss: a boss level's; state LOCKED, OPEN or CLEARED).
static func instance(theme: String, course: bool, boss: bool, state: int) -> MeshInstance3D:
	var key := "%s|%d|%d|%d" % [theme, int(course), int(boss), state]
	if not _cache.has(key):
		_cache[key] = _build(theme, course, boss, state, hash(key))
	var made: Array = _cache[key]
	var mat := TreeModels.material() if state != LOCKED else dim_material()
	var mi := MeshInstance3D.new()
	mi.name = "Entrance"
	mi.mesh = made[0]
	mi.material_override = mat
	var door := MeshInstance3D.new()
	door.name = "Door"
	door.mesh = made[1]
	door.material_override = mat
	door.position = made[2]
	mi.add_child(door)
	mi.set_meta(&"shut", AJAR if state == CLEARED else 0.0)
	swing(mi, 0.0)
	return mi


## How far a door is open (radians round its hinge, outward): ajar on a cleared level's; WIDE when someone goes in.
const AJAR := 1.15
const WIDE := 1.9


## Swings `entrance`'s door to `k` (0 where it rests, 1 wide open; WorldMap's way in). Presentation only.
static func swing(entrance: Node3D, k: float) -> void:
	var door := entrance.get_node_or_null(^"Door") as Node3D
	if door == null:
		return
	var rest := float(entrance.get_meta(&"shut", 0.0))
	door.rotation.y = -lerpf(rest, WIDE, clampf(k, 0.0, 1.2))


## Where the doorway is, local to the entrance (its middle, at its sill): the way in walks to it.
static func doorway() -> Vector3:
	return Vector3(0, DAIS_H, DOOR_Z)


## The house's solid box, local to the node's top (before the node's own scale).
static func solid(boss: bool) -> AABB:
	var k := BOSS_SCALE if boss else 1.0
	var lo := Vector3(SOLID_LO.x * k, DAIS_H, SOLID_LO.z)
	var hi := Vector3(SOLID_HI.x * k, DAIS_H + SOLID_HI.y * k, SOLID_HI.z)
	return AABB(lo, hi - lo)


## How high the house reaches above the node's top (crowns and the label float over it).
static func height(boss: bool) -> float:
	return DAIS_H + SOLID_HI.y * (BOSS_SCALE + 0.22 if boss else 1.0)


## A locked level's: the same toon look, greyed and darkened.
static func dim_material() -> StandardMaterial3D:
	if _dim == null:
		_dim = TreeModels.material().duplicate() as StandardMaterial3D
		_dim.albedo_color = Color(0.42, 0.42, 0.5)
	_dim.next_pass = InkLines.hull()
	return _dim


# =====================================================================================================================
# The mesher: parametric surfaces into one SurfaceTool, smooth normals, each vertex painted by a pattern.
# =====================================================================================================================

class M:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var st: SurfaceTool  # (for MapBuilder's own builders that want one: folded in at commit)
	var xf := Transform3D.IDENTITY
	var nb := Basis.IDENTITY
	var rng := RandomNumberGenerator.new()

	func _init(seed_: int) -> void:
		rng.seed = seed_

	func place(t: Transform3D) -> void:
		xf = t
		nb = t.basis.inverse().transposed()

	func tool() -> SurfaceTool:
		if st == null:
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
		return st

	func _v(p: Vector3, n: Vector3, c: Color) -> int:
		verts.append(xf * p)
		norms.append((nb * n).normalized())
		cols.append(c)
		return verts.size() - 1

	## One triangle, wound to face along its normals (Godot's front faces wind clockwise).
	func tri(p: Array, n: Array, c: Array) -> void:
		var g: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
		var order := [0, 2, 1] if g.dot(n[0] + n[1] + n[2]) > 0.0 else [0, 1, 2]
		for k: int in order:
			idx.append(_v(p[k], n[k], c[k]))

	func commit() -> ArrayMesh:
		if st != null:  # (fold the SurfaceTool's triangles in)
			var arr := st.commit_to_arrays()
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var cc: PackedColorArray = arr[Mesh.ARRAY_COLOR]
			var base := verts.size()
			verts.append_array(v)
			norms.append_array(nn)
			cols.append_array(cc)
			var ii = arr[Mesh.ARRAY_INDEX]
			if ii != null and (ii as PackedInt32Array).size() > 0:
				for k in (ii as PackedInt32Array):
					idx.append(base + k)
			else:
				for k in v.size():
					idx.append(base + k)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	## A grid surface: pos(i, j) for i in 0..nu, j in 0..nv; `inside` a point it faces away from (the normals against
	## it, summed over the grid), `wrap` when column nu is column 0 again, `flat` one colour a triangle (crisp tiles).
	## Each grid point is painted once and shared by its triangles.
	func surface(nu: int, nv: int, pos: Callable, paint: Callable, inside: Vector3, wrap := false, flat := false) -> void:
		var w := nv + 1
		var P := PackedVector3Array()
		P.resize((nu + 1) * w)
		for i in nu + 1:
			for j in w:
				P[i * w + j] = pos.call(i, j)
		var N := PackedVector3Array()
		N.resize(P.size())
		var vote := 0.0
		for i in nu + 1:
			var i0 := (nu - 1 if i == 0 else i - 1) if wrap else maxi(i - 1, 0)
			var i1 := (1 if i == nu else i + 1) if wrap else mini(i + 1, nu)
			for j in w:
				var n := (P[i1 * w + j] - P[i0 * w + j]).cross(P[i * w + mini(j + 1, nv)] - P[i * w + maxi(j - 1, 0)])
				if n.length_squared() < 1e-12:  # (a pole: lean on the next row's)
					var jj := 1 if j == 0 else nv - 1
					n = (P[i1 * w + jj] - P[i0 * w + jj]).cross(P[i * w + mini(jj + 1, nv)] - P[i * w + maxi(jj - 1, 0)])
				n = n.normalized()
				N[i * w + j] = n
				vote += n.dot(P[i * w + j] - inside)
		var sgn := 1.0 if vote >= 0.0 else -1.0
		var flip := sgn > 0.0  # (the grid's own winding faces along du x dv: outward, it goes in reversed)
		if flat:
			for i in nu:
				for j in nv:
					var q := [P[i * w + j], P[(i + 1) * w + j], P[(i + 1) * w + j + 1], P[i * w + j + 1]]
					var qn := [N[i * w + j] * sgn, N[(i + 1) * w + j] * sgn, N[(i + 1) * w + j + 1] * sgn, N[i * w + j + 1] * sgn]
					for t: Array in [[0, 1, 2], [0, 2, 3]]:
						var p := [q[t[0]], q[t[1]], q[t[2]]]
						var n := [qn[t[0]], qn[t[1]], qn[t[2]]]
						var cc: Color = paint.call((p[0] + p[1] + p[2]) / 3.0, (n[0] + n[1] + n[2]).normalized())
						tri(p, n, [cc, cc, cc])
			return
		var base := verts.size()
		for k in P.size():
			var n := N[k] * sgn
			verts.append(xf * P[k])
			norms.append((nb * n).normalized())
			cols.append(paint.call(P[k], n))
		for i in nu:
			for j in nv:
				var a := base + i * w + j
				var b := base + (i + 1) * w + j
				var c := b + 1
				var d := a + 1
				if flip:
					idx.append_array([a, c, b, a, d, c])
				else:
					idx.append_array([a, b, c, a, c, d])

	## A lathe round the y axis through `base`: prof [[r, y], ...] bottom to top, squashed to `sz` in depth.
	func lathe(base: Vector3, prof: Array, seg: int, paint: Callable, sz := 1.0, flat := false, power := 2.0) -> void:
		var pos := func(i: int, j: int) -> Vector3:
			var a := TAU * i / seg
			var c := cos(a)
			var s := sin(a)
			if power != 2.0:  # (a rounded square: a superellipse)
				var k := pow(pow(absf(c), power) + pow(absf(s), power), -1.0 / power)
				c *= k
				s *= k
			var r: float = prof[j][0]
			return base + Vector3(c * r, prof[j][1], s * r * sz)
		var ys := 0.0
		for q: Array in prof:
			ys += float(q[1])
		surface(seg, prof.size() - 1, pos, paint, base + Vector3(0, ys / prof.size(), 0), true, flat)

	## An ellipsoid (radii r) round c, from its top (v0 = 0) down to v1 (1 its bottom, 0.5 its middle), lumpy by `lumps`.
	func ell(c: Vector3, r: Vector3, paint: Callable, seg := 18, rings := 10, v1 := 1.0, lumps := 0.0, flat := false) -> void:
		var pos := func(i: int, j: int) -> Vector3:
			var a := TAU * i / seg
			var t := PI * v1 * j / rings
			var d := Vector3(cos(a) * sin(t), cos(t), sin(a) * sin(t))
			var k := 1.0 + lumps * (EntranceModels.vnoise(d * 2.7 + c * 3.1) - 0.5) * 2.0
			return c + d * r * k
		surface(seg, rings, pos, paint, c, true, flat)

	## A round tube along `path` (radius r, or one per point), `sides` round, with both ends capped.
	func tube(path: Array, r: Variant, sides: int, paint: Callable, caps := true) -> void:
		var n := path.size()
		var frames: Array = []
		var prev_side := Vector3.ZERO
		for k in n:
			var t: Vector3 = (path[mini(k + 1, n - 1)] - path[maxi(k - 1, 0)]).normalized()
			var side: Vector3
			if k == 0:
				side = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
			else:  # (carried along: no twist)
				side = (prev_side - t * prev_side.dot(t)).normalized()
			prev_side = side
			frames.append([side, t.cross(side).normalized()])
		var rad := func(k: int) -> float:
			return float(r[k]) if r is Array else float(r)
		var pos := func(i: int, j: int) -> Vector3:
			var a := TAU * i / sides
			var f: Array = frames[j]
			return path[j] + (f[0] * cos(a) + f[1] * sin(a)) * rad.call(j)
		# (the middle as the inside: a point on the path near the grid's middle)
		var ctr := Vector3.ZERO
		for q: Vector3 in path:
			ctr += q
		surface(sides, n - 1, pos, paint, ctr / n, true)
		if caps:
			for e: int in [0, n - 1]:
				var c: Vector3 = path[e]
				var out: Vector3 = (path[e] - path[1 if e == 0 else n - 2]).normalized()
				for i in sides:
					var a0 := TAU * i / sides
					var a1 := TAU * (i + 1) / sides
					var f: Array = frames[e]
					var p0: Vector3 = c + (f[0] * cos(a0) + f[1] * sin(a0)) * rad.call(e)
					var p1: Vector3 = c + (f[0] * cos(a1) + f[1] * sin(a1)) * rad.call(e)
					var col: Color = paint.call(c, out)
					tri([c + out * rad.call(e) * 0.3, p0, p1], [out, out, out], [col, col, col])

	## A flat shape extruded along -z from z: lo(x)..hi(x) for x in x0..x1 (front face nx by ny), `depth` deep.
	## The front painted by `paint`, the edge by `edge` (null: no back, no edge).
	func slab(x0: float, x1: float, lo: Callable, hi: Callable, z: float, depth: float, nx: int, ny: int,
			paint: Callable, edge: Variant = null, flat := false, faces := true) -> void:
		var front := func(i: int, j: int) -> Vector3:
			var x := lerpf(x0, x1, float(i) / nx)
			var a: float = lo.call(x)
			var b: float = hi.call(x)
			return Vector3(x, lerpf(a, b, float(j) / ny), z)
		var mx := (x0 + x1) * 0.5
		var mid := Vector3(mx, (float(lo.call(mx)) + float(hi.call(mx))) * 0.5, z - 1.0)
		if faces:
			surface(nx, ny, front, paint, mid, false, flat)
		if edge == null or depth <= 0.0:
			return
		var ring: Array[Vector2] = []
		for i in nx + 1:
			var x := lerpf(x0, x1, float(i) / nx)
			ring.append(Vector2(x, lo.call(x)))
		for i in range(nx, -1, -1):
			var x := lerpf(x0, x1, float(i) / nx)
			ring.append(Vector2(x, hi.call(x)))
		ring.append(ring[0])
		var ectr := Vector3(mx, mid.y, z - depth * 0.5)
		var side := func(i: int, j: int) -> Vector3:
			return Vector3(ring[i].x, ring[i].y, z - depth * j)
		surface(ring.size() - 1, 1, side, edge, ectr, true)
		var back := func(i: int, j: int) -> Vector3:
			return Vector3(front.call(i, j)) - Vector3(0, 0, depth)
		if faces:
			surface(nx, ny, back, edge, mid + Vector3(0, 0, 2.0), false, flat)

	## A cloth hung from a rod: two-sided, `w` along +x (or -x), `h` down, a gentle wave; tail: a pennant's point.
	func cloth(at: Vector3, w: float, h: float, paint: Callable, pennant := false, wave := 0.05) -> void:
		var nx := 8
		var ny := 4
		var pos := func(i: int, j: int) -> Vector3:
			var u := float(i) / nx
			var v := float(j) / ny
			var hh := h * (1.0 - u * 0.95) if pennant else h * (1.0 - 0.18 * sin(PI * u) * v)
			var y := -hh * v - (h - hh) * 0.5 if pennant else -hh * v
			if not pennant and j == ny:  # (a banner's swallowtail)
				y += absf(u - 0.5) * h * 0.25 - h * 0.06
			return at + Vector3(w * u, y, sin(u * 5.0 + v * 1.3) * wave * (u if pennant else v))
		surface(nx, ny, pos, paint, at + Vector3(w * 0.5, -h * 0.5, -1.0))
		surface(nx, ny, pos, paint, at + Vector3(w * 0.5, -h * 0.5, 1.0))


# =====================================================================================================================
# Patterns
# =====================================================================================================================

static func hash3(p: Vector3i) -> float:
	var h := (p.x * 374761393 + p.y * 668265263 + p.z * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10007) / 10007.0


## Smooth value noise, 0..1.
static func vnoise(p: Vector3) -> float:
	var i := Vector3i(floori(p.x), floori(p.y), floori(p.z))
	var f := p - Vector3(i)
	f = f * f * (Vector3(3, 3, 3) - f * 2.0)
	var a := lerpf(lerpf(hash3(i), hash3(i + Vector3i(1, 0, 0)), f.x), lerpf(hash3(i + Vector3i(0, 1, 0)), hash3(i + Vector3i(1, 1, 0)), f.x), f.y)
	var b := lerpf(lerpf(hash3(i + Vector3i(0, 0, 1)), hash3(i + Vector3i(1, 0, 1)), f.x), lerpf(hash3(i + Vector3i(0, 1, 1)), hash3(i + Vector3i(1, 1, 1)), f.x), f.y)
	return lerpf(a, b, f.z)


## Shade a colour as the ink sheets do: lighter facing up, toward the plum shadow facing down.
static func shade(c: Color, n: Vector3, k := 1.0) -> Color:
	var up := n.y
	if up > 0.0:
		return c.lightened(0.12 * up * k)
	return c.lerp(BossModel.SHADOW_TONE, 0.28 * -up * k)


## Two colours mottled together.
static func mottle(a: Color, b: Color, scale := 6.0, amount := 0.5) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		return shade(a.lerp(b, clampf((vnoise(p * scale) - 0.35) * 1.6, 0.0, 1.0) * amount), n)


static func solid_c(a: Color, amount := 1.0) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		return shade(a.lerp(a.darkened(0.15), vnoise(p * 9.0) * 0.6), n, amount)


## Courses of blocks round an axis at `axis` (x, z): `rows` high, `cols` round a full turn, staggered, a mortar
## line between (`mortar` how wide, 0..0.5).
static func blocks(axis: Vector2, a: Color, b: Color, mortar_c: Color, row_h: float, cols: float, mortar := 0.12) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		var ang := atan2(p.z - axis.y, p.x - axis.x) / TAU + 0.5
		var r := p.y / row_h
		var row := floori(r)
		var u := ang * cols + (0.5 if row % 2 != 0 else 0.0)
		var cell := Vector3i(floori(u), row, 7)
		var fu := u - floorf(u)
		var fr := r - float(row)
		var c := a.lerp(b, hash3(cell))
		c = c.lerp(c.darkened(0.12), vnoise(p * 14.0) * 0.6)
		var edge := minf(minf(fu, 1.0 - fu) * 2.0, minf(fr, 1.0 - fr) * 2.0)
		if edge < mortar:
			c = mortar_c
		return shade(c, n)


## Wood: planks along `axis` (0 x, 1 y) `w` wide, each its own shade, with grain and a dark seam.
static func planks(a: Color, b: Color, w: float, vertical := true) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		var across := p.x if vertical else p.y
		var along := p.y if vertical else p.x
		var k := across / w
		var i := floori(k)
		var f := k - float(i)
		var c := a.lerp(b, hash3(Vector3i(i, 3, 1)) * 0.8)
		var grain := sin(along * 40.0 + vnoise(Vector3(i, along * 3.0, 0)) * 6.0)
		c = c.lerp(c.darkened(0.18), (grain * 0.5 + 0.5) * 0.45)
		if f < 0.08 or f > 0.92:
			c = c.darkened(0.42)
		return shade(c, n)


# =====================================================================================================================
# Each island's look
# =====================================================================================================================

## stone: the doorstep's flagstones (two shades) and grout; frame: the door frame's [a, b]; door: [a, b];
## metal: hinges and studs; lamp: its lit glow; shape: the door's outline.
const LOOK := {
	"meadow": {"stone": [Color(0.7, 0.64, 0.52), Color(0.56, 0.54, 0.46)], "grout": Color(0.36, 0.5, 0.26),
		"rim": Color(0.55, 0.52, 0.44), "frame": [Color(0.5, 0.33, 0.18), Color(0.38, 0.24, 0.13)],
		"door": [Color(0.3, 0.6, 0.32), Color(0.22, 0.48, 0.26)], "metal": Color(0.85, 0.66, 0.25), "lamp": Color(1.0, 0.85, 0.4), "shape": "arch"},
	"snow": {"stone": [Color(0.86, 0.92, 0.98), Color(0.74, 0.84, 0.94)], "grout": Color(0.58, 0.72, 0.88),
		"rim": Color(0.62, 0.76, 0.9), "frame": [Color(0.94, 0.97, 1.0), Color(0.78, 0.88, 0.98)],
		"door": [Color(0.42, 0.52, 0.66), Color(0.34, 0.42, 0.56)], "metal": Color(0.75, 0.82, 0.9), "lamp": Color(1.0, 0.9, 0.6), "shape": "arch"},
	"haunt": {"stone": [Color(0.42, 0.38, 0.48), Color(0.34, 0.3, 0.4)], "grout": Color(0.2, 0.17, 0.24),
		"rim": Color(0.28, 0.24, 0.32), "frame": [Color(0.55, 0.52, 0.6), Color(0.42, 0.38, 0.48)],
		"door": [Color(0.4, 0.24, 0.42), Color(0.3, 0.17, 0.32)], "metal": Color(0.45, 0.45, 0.5), "lamp": Color(0.8, 0.55, 1.0), "shape": "ogive"},
	"castle": {"stone": [Color(0.5, 0.46, 0.46), Color(0.4, 0.36, 0.37)], "grout": Color(0.24, 0.2, 0.22),
		"rim": Color(0.32, 0.27, 0.28), "frame": [Color(0.72, 0.66, 0.6), Color(0.6, 0.54, 0.5)],
		"door": [Color(0.48, 0.28, 0.16), Color(0.38, 0.2, 0.12)], "metal": Color(0.36, 0.36, 0.4), "lamp": Color(1.0, 0.62, 0.2), "shape": "arch"},
	"west": {"stone": [Color(0.82, 0.62, 0.42), Color(0.72, 0.5, 0.34)], "grout": Color(0.52, 0.34, 0.22),
		"rim": Color(0.6, 0.4, 0.26), "frame": [Color(0.58, 0.4, 0.22), Color(0.44, 0.29, 0.15)],
		"door": [Color(0.36, 0.24, 0.16), Color(0.28, 0.18, 0.12)], "metal": Color(0.4, 0.38, 0.38), "lamp": Color(1.0, 0.8, 0.4), "shape": "mine"},
	"pirate": {"stone": [Color(0.66, 0.5, 0.32), Color(0.56, 0.4, 0.24)], "grout": Color(0.36, 0.24, 0.14),
		"rim": Color(0.44, 0.3, 0.18), "frame": [Color(0.32, 0.32, 0.36), Color(0.22, 0.22, 0.26)],
		"door": [Color(0.2, 0.42, 0.52), Color(0.16, 0.34, 0.44)], "metal": Color(0.85, 0.7, 0.3), "lamp": Color(1.0, 0.85, 0.45), "shape": "arch"},
	"desert": {"stone": [Color(0.92, 0.8, 0.58), Color(0.84, 0.7, 0.48)], "grout": Color(0.66, 0.5, 0.32),
		"rim": Color(0.76, 0.6, 0.4), "frame": [Color(0.2, 0.46, 0.7), Color(0.14, 0.34, 0.56)],
		"door": [Color(0.62, 0.42, 0.22), Color(0.52, 0.34, 0.18)], "metal": Color(0.95, 0.78, 0.3), "lamp": Color(1.0, 0.85, 0.4), "shape": "pylon"},
	"alien": {"stone": [Color(0.42, 0.44, 0.54), Color(0.34, 0.36, 0.46)], "grout": Color(0.3, 0.9, 0.85),
		"rim": Color(0.28, 0.3, 0.38), "frame": [Color(0.72, 0.76, 0.84), Color(0.56, 0.6, 0.7)],
		"door": [Color(0.5, 0.32, 0.7), Color(0.38, 0.24, 0.56)], "metal": Color(0.3, 0.95, 0.88), "lamp": Color(0.45, 1.0, 0.9), "shape": "oval"},
}


## [the body's mesh, the door's mesh, the door's hinge] (EntranceModels.instance puts them together).
static func _build(theme: String, course: bool, boss: bool, state: int, seed_: int) -> Array:
	var L: Dictionary = LOOK.get(theme, LOOK["meadow"])
	var m := M.new(seed_)
	var door := M.new(seed_ + 1)
	_doorstep(m, L)
	var k := BOSS_SCALE if boss else 1.0
	var ctx := {"theme": theme, "boss": boss, "course": course, "state": state, "k": k,
		"dw": 0.6 * k, "dh": 0.98 * k, "hdw": 0.6, "hdh": 0.98, "shape": "round" if course else str(L.shape),
		"door": door, "hinge": Vector3.ZERO}
	m.place(Transform3D(Basis.from_scale(Vector3(k, k, 1.0)), Vector3(0, DAIS_H, 0)))
	match theme:
		"snow": _igloo(m, L, ctx)
		"haunt": _crypt(m, L, ctx)
		"castle": _tower(m, L, ctx)
		"west": _mine(m, L, ctx)
		"pirate": _barrel(m, L, ctx)
		"desert": _tomb(m, L, ctx)
		"alien": _pod(m, L, ctx)
		_: _stump(m, L, ctx)
	m.place(Transform3D(Basis.IDENTITY, Vector3(0, DAIS_H, 0)))
	_doorway(m, L, ctx)
	if boss:
		_boss_marks(m, L, ctx)
	m.place(Transform3D.IDENTITY)
	_pennant(m, L, state, boss)
	return [m.commit(), door.commit(), ctx.hinge]


## The doorstep: a rounded square of flagstones (each stone its own shade, the grout between), a bevelled rim
## with a band of the island's trim round its side.
static func _doorstep(m: M, L: Dictionary) -> void:
	var a: Color = L.stone[0]
	var b: Color = L.stone[1]
	var grout: Color = L.grout
	var rim: Color = L.rim
	var half := DAIS * 0.5
	var prof := [[0.0, DAIS_H + 0.006], [0.18, DAIS_H + 0.004], [0.34, DAIS_H], [0.5, DAIS_H], [0.64, DAIS_H], [0.78, DAIS_H],
		[0.9, DAIS_H], [0.95, DAIS_H - 0.02], [0.985, DAIS_H - 0.07], [1.0, DAIS_H - 0.14], [1.0, 0.14], [1.03, -0.04]]
	for p: Array in prof:
		p[0] = float(p[0]) * half
	var paint := func(p: Vector3, n: Vector3) -> Color:
		if n.y > 0.7 and p.y > DAIS_H - 0.01:  # (the top: flagstones, staggered rows, wobbly)
			var w := Vector3(p.x, 0, p.z) + Vector3(vnoise(p * 3.0), 0, vnoise(p * 3.0 + Vector3(5, 0, 5))) * 0.12
			var row := floori(w.z / 0.36)
			var u := w.x / 0.42 + (0.5 if row % 2 != 0 else 0.0)
			var fu := u - floorf(u)
			var fz := w.z / 0.36 - float(row)
			var c := a.lerp(b, hash3(Vector3i(floori(u), row, 1))).darkened(0.1)
			c = c.lerp(c.darkened(0.16), vnoise(p * 12.0) * 0.8)
			if minf(minf(fu, 1.0 - fu) * 0.42, minf(fz, 1.0 - fz) * 0.36) < 0.03:
				c = grout
			return shade(c, n, 0.35)
		var c2 := rim.lerp(rim.darkened(0.16), vnoise(p * 8.0))
		if p.y > 0.2 and p.y < 0.28:
			c2 = (L.frame[1] as Color).lerp(L.frame[0], 0.4)
		return shade(c2, n, 0.6)
	m.lathe(Vector3.ZERO, prof, 40, paint, 1.0, false, 5.0)


## The door's outline: [lo(x), hi(x)] callables for x in -w/2..w/2 (the door's own frame: y up from the sill).
static func _outline(shape: String, dw: float, dh: float) -> Array:
	var r := dw * 0.5
	match shape:
		"round":
			var rr := dw * 0.66
			var cy := rr + 0.04
			return [func(x: float) -> float: return cy - sqrt(maxf(rr * rr - x * x, 0.0)),
				func(x: float) -> float: return cy + sqrt(maxf(rr * rr - x * x, 0.0))]
		"ogive":
			var R := dw * 0.85
			var top := sqrt(R * R - (R - r) * (R - r))
			var ys := dh - top
			return [func(_x: float) -> float: return 0.0,
				func(x: float) -> float: return ys + sqrt(maxf(R * R - pow(absf(x) + (R - r), 2.0), 0.0))]
		"oval":
			var cy := dh * 0.5
			return [func(x: float) -> float: return maxf(cy - cy * pow(maxf(1.0 - pow(absf(x) / r, 3.0), 0.0), 1.0 / 3.0), 0.0),
				func(x: float) -> float: return cy + cy * pow(maxf(1.0 - pow(absf(x) / r, 3.0), 0.0), 1.0 / 3.0)]
		"mine", "pylon":
			var chamfer := 0.34 if shape == "pylon" else 0.12
			return [func(_x: float) -> float: return 0.0,
				func(x: float) -> float: return dh - maxf(absf(x) - r * (1.0 - chamfer * 1.6), 0.0) * 0.8]
	return [func(_x: float) -> float: return 0.0,
		func(x: float) -> float: return dh - r + sqrt(maxf(r * r - x * x, 0.0))]


## The outline as a path round the door (off its edge by `off`), for its frame: from the left foot over to the
## right (a closed loop for a round one).
static func _frame_path(shape: String, dw: float, dh: float, off: float, n := 18) -> Array:
	var ol := _outline(shape, dw, dh)
	var hi: Callable = ol[1]
	var lo: Callable = ol[0]
	var pts: Array = []
	var r := dw * 0.5
	if shape == "round" or shape == "oval":
		var cy := (float(lo.call(0.0)) + float(hi.call(0.0))) * 0.5
		for i in n * 2 + 1:
			var a := PI * 0.5 + TAU * i / (n * 2)
			var ry := (float(hi.call(0.0)) - cy)
			var rx := r if shape == "oval" else ry
			var d := Vector2(cos(a), sin(a))
			if shape == "oval":
				var k := pow(pow(absf(d.x), 3.0) + pow(absf(d.y), 3.0), -1.0 / 3.0)
				d *= k
			pts.append(Vector3(d.x * (rx + off), cy + d.y * (ry + off), 0))
		return pts
	pts.append(Vector3(-r - off, -0.02, 0))
	for i in n + 1:
		var x := lerpf(-r, r, float(i) / n)
		var y: float = hi.call(x)
		var x2 := clampf(x, -r + 0.001, r - 0.001)
		var dy := (float(hi.call(x2 + 0.01)) - float(hi.call(x2 - 0.01))) / 0.02
		var nrm := Vector2(-dy, 1.0).normalized()
		if i == 0 or i == n:
			nrm = Vector2(signf(x), 0.4).normalized()
		pts.append(Vector3(x + nrm.x * off, y + nrm.y * off, 0))
	pts.append(Vector3(r + off, -0.02, 0))
	# (the straight sides: a point at mid height, so they stay straight)
	var out: Array = [pts[0], pts[0].lerp(pts[1], 0.5)]
	out.append_array(pts.slice(1, pts.size() - 1))
	out.append(pts[pts.size() - 2].lerp(pts[pts.size() - 1], 0.5))
	out.append(pts[pts.size() - 1])
	return out


## The door, its frame and what hangs round it - the same on every island but for colours and outline.
static func _doorway(m: M, L: Dictionary, ctx: Dictionary) -> void:
	var dw: float = ctx.dw
	var dh: float = ctx.dh
	var shape: String = ctx.shape
	var state: int = ctx.state
	var course: bool = ctx.course
	var ol := _outline(shape, dw, dh)
	var lo: Callable = ol[0]
	var hi: Callable = ol[1]
	var r := dw * (0.66 if shape == "round" else 0.5)
	var fa: Color = L.frame[0]
	var fb: Color = L.frame[1]
	var z := DOOR_Z
	# the porch: the doorway's walls running back into the house, in the frame's colour
	var fr := 0.075 * float(ctx.k)
	var porch := func(p: Vector3, n: Vector3) -> Color:
		return shade(fb.lerp(fb.darkened(0.25), vnoise(p * 10.0)), n)
	var plo := func(x: float) -> float: return float(lo.call(clampf(x, -r + 0.001, r - 0.001))) - (0.0 if shape != "round" and shape != "oval" else fr)
	var phi := func(x: float) -> float: return float(hi.call(clampf(x, -r + 0.001, r - 0.001))) + fr * 0.6
	m.slab(-r - fr * 0.6, r + fr * 0.6, plo, phi, z - 0.02, 0.42, 12, 1, porch, porch, false, false)
	# what's behind the door (seen when it's open): a warm glow, a hatch's swirl in the island's portal colour, or
	# (locked) the dark
	var glow: Color = L.lamp
	var tint0 := MapBuilder.portal_colour(str(ctx.theme))
	var inner := func(p: Vector3, n: Vector3) -> Color:
		var q := Vector2(p.x / r, (p.y - dh * 0.45) / (dh * 0.6))
		var d := clampf(q.length(), 0.0, 1.0)
		if state == LOCKED:
			return Color(0.14, 0.1, 0.16).lerp(Color(0.08, 0.06, 0.1), d)
		if course:
			var arm := sin(atan2(q.y, q.x) * 3.0 - d * 8.0)
			return tint0.lightened(0.55).lerp(tint0.darkened(0.35), d * 0.7 + arm * 0.25)
		return glow.lightened(0.3).lerp(glow.darkened(0.25), d * d)
	m.slab(-r, r, lo, hi, z + 0.004, 0.0, 10, 8, inner)
	# the frame: voussoirs, alternate stones (or a round, riveted rim for a hatch)
	var path := _frame_path(shape, dw, dh, fr * 0.55)
	var seg_len := 0.16
	var fpaint := func(p: Vector3, n: Vector3) -> Color:
		var u := atan2(p.y - dh * 0.5, p.x) / TAU * 12.0
		var i := floori(u)
		var c := fa.lerp(fb, 0.35 + hash3(Vector3i(i, 9, 2)) * 0.5)
		var fu := u - float(i)
		if (fu < 0.07 or fu > 0.93) and not course:
			c = c.darkened(0.35)
		c = c.lerp(c.darkened(0.15), vnoise(p * 16.0) * 0.6)
		return shade(c, n)
	var fpath: Array = []
	for p: Vector3 in path:
		fpath.append(Vector3(p.x, p.y, z + 0.02))
	m.tube(fpath, fr, 9, fpaint, shape != "round" and shape != "oval")
	if course:  # rivets round the hatch
		for i in 10:
			var a := TAU * i / 10.0
			var cy := (float(lo.call(0.0)) + float(hi.call(0.0))) * 0.5
			var rr := float(hi.call(0.0)) - cy + fr * 0.55
			m.ell(Vector3(cos(a) * rr, cy + sin(a) * rr, z + 0.02 + fr * 0.9), Vector3.ONE * 0.028, solid_c((L.metal as Color).lightened(0.2)), 6, 4)
	# the door (shut, or ajar when cleared: swung out on its left hinge); a hatch: a disc with the swirl
	var da: Color = L.door[0]
	var db: Color = L.door[1]
	var hinge := Vector3(-r, 0, z + 0.03)
	var d: M = ctx.door  # (its own mesh, round its hinge: it swings - EntranceModels.swing)
	d.place(Transform3D(Basis.IDENTITY, -hinge))
	ctx.hinge = hinge + Vector3(0, DAIS_H, 0)
	if course:
		var tint := MapBuilder.portal_colour(str(ctx.theme))
		var cy := (float(lo.call(0.0)) + float(hi.call(0.0))) * 0.5
		var swirl := func(p: Vector3, n: Vector3) -> Color:
			var q := Vector2(p.x, p.y - cy)
			var rad := q.length() / (dw * 0.66)
			var arm := sin(atan2(q.y, q.x) * 3.0 + rad * 9.0)
			var c := da.darkened(0.25).lerp(tint, clampf(arm * 0.5 + 0.5, 0.0, 1.0) * (0.95 if state != LOCKED else 0.4))
			c = c.lerp(tint.lightened(0.5), maxf(0.0, 1.0 - rad * 3.2) * (1.0 if state != LOCKED else 0.3))
			return shade(c, n, 0.4)
		d.slab(-r, r, lo, hi, z + 0.05, 0.05, 16, 12, swirl, solid_c(fb.darkened(0.2)))
	else:
		var wood := planks(da, db, dw / 4.0)
		d.slab(-r, r, lo, hi, z + 0.06, 0.05, 8, 10, wood, solid_c(db.darkened(0.25)))
		var metal: Color = L.metal
		var met := solid_c(metal)
		for y0: float in [0.2, dh * 0.68]:  # strap hinges
			var top: float = hi.call(-r * 0.2)
			var yy := y0 if y0 < top - 0.08 else top - 0.12
			d.tube([Vector3(-r + 0.02, yy, z + 0.075), Vector3(-r * 0.1, yy, z + 0.075), Vector3(r * 0.25, yy + 0.01, z + 0.075)],
				[0.026, 0.022, 0.014], 6, met)
		d.ell(Vector3(r * 0.62, dh * 0.42, z + 0.1), Vector3(0.045, 0.045, 0.035), met, 8, 5)  # the knob
		d.tube([Vector3(r * 0.62, dh * 0.42, z + 0.065), Vector3(r * 0.62, dh * 0.42, z + 0.09)], 0.02, 6, met, false)
	# locked: boarded up (a pod: red bars)
	if state == LOCKED:
		var board := planks(Color(0.62, 0.48, 0.32), Color(0.5, 0.38, 0.24), 0.2, false)
		for s: float in [-1.0, 1.0]:
			var ang := 0.55 * s
			var mid := Vector3(0, dh * 0.45, z + 0.13 + (0.02 if s > 0 else 0.0))
			m.place(Transform3D(Basis(Vector3.BACK, ang), mid + Vector3(0, DAIS_H, 0)))
			if ctx.theme == "alien":
				m.tube([Vector3(-dw * 0.62, 0, 0), Vector3(dw * 0.62, 0, 0)], 0.035, 7, solid_c(Color(1.0, 0.25, 0.3)))
			else:
				var hw := dw * 0.66
				m.slab(-hw, hw, func(_x: float) -> float: return -0.06, func(_x: float) -> float: return 0.06, 0.0, 0.03, 6, 1, board,
					solid_c(Color(0.42, 0.3, 0.18)))
				for e: float in [-hw + 0.08, hw - 0.08]:
					m.ell(Vector3(e, 0, 0.01), Vector3.ONE * 0.018, solid_c(Color(0.5, 0.5, 0.55)), 5, 3)
		m.place(Transform3D(Basis.IDENTITY, Vector3(0, DAIS_H, 0)))
	# the lamp over the door's right shoulder, on a curled bracket: lit unless locked
	var top_r: float = hi.call(r * 0.6)
	var lamp_at := Vector3(r + fr + 0.1, minf(top_r + 0.05, dh * 0.92), z + 0.16)
	var metal2 := solid_c((L.metal as Color).darkened(0.2))
	m.tube([Vector3(r + fr * 0.4, lamp_at.y + 0.12, z + 0.02), Vector3(r + fr + 0.04, lamp_at.y + 0.16, z + 0.1),
		Vector3(lamp_at.x, lamp_at.y + 0.13, lamp_at.z)], 0.016, 5, metal2)
	var lit := state != LOCKED
	var lc: Color = glow if lit else Color(0.45, 0.45, 0.5)
	m.ell(lamp_at, Vector3(0.06, 0.075, 0.06), func(p: Vector3, n: Vector3) -> Color:
		return lc.lightened(0.35) if lit else shade(lc, n), 10, 6)
	m.ell(lamp_at + Vector3(0, 0.08, 0), Vector3(0.05, 0.025, 0.05), metal2, 8, 4)
	m.ell(lamp_at - Vector3(0, 0.08, 0), Vector3(0.035, 0.02, 0.035), metal2, 8, 4)


## A boss's marks: a crest over the door (a horned skull on a shield) and red banners either side.
static func _boss_marks(m: M, L: Dictionary, ctx: Dictionary) -> void:
	var dw: float = ctx.dw
	var dh: float = ctx.dh
	var z := DOOR_Z + 0.06
	var red := Color(0.78, 0.14, 0.14)
	var gold := Color(0.95, 0.76, 0.25)
	var y0 := dh + 0.2
	var shield := func(p: Vector3, n: Vector3) -> Color:
		var edge := absf(p.x) > 0.13 or p.y > y0 + 0.17
		return shade(gold if edge else red.lerp(red.darkened(0.25), vnoise(p * 12.0)), n)
	m.slab(-0.17, 0.17, func(x: float) -> float: return y0 - 0.2 + absf(x) * 0.9 + pow(absf(x) / 0.17, 4.0) * 0.06,
		func(_x: float) -> float: return y0 + 0.2, z + 0.06, 0.05, 8, 6, shield, solid_c(gold.darkened(0.2)))
	var bone := mottle(Color(0.96, 0.93, 0.84), Color(0.8, 0.74, 0.62), 10.0, 0.6)
	m.ell(Vector3(0, y0 + 0.02, z + 0.1), Vector3(0.09, 0.085, 0.06), bone, 12, 7)
	m.ell(Vector3(0, y0 - 0.07, z + 0.09), Vector3(0.06, 0.04, 0.045), bone, 10, 5)
	for s: float in [-1.0, 1.0]:
		m.ell(Vector3(0.035 * s, y0 + 0.01, z + 0.155), Vector3(0.022, 0.026, 0.01), solid_c(Color(0.12, 0.08, 0.12)), 8, 4)
		m.tube([Vector3(0.08 * s, y0 + 0.06, z + 0.1), Vector3(0.16 * s, y0 + 0.13, z + 0.1), Vector3(0.19 * s, y0 + 0.24, z + 0.08)],
			[0.03, 0.02, 0.004], 6, mottle(Color(0.95, 0.9, 0.78), Color(0.7, 0.62, 0.5), 14.0, 0.7))
	var cloth := func(p: Vector3, n: Vector3) -> Color:
		var c := red.lerp(red.darkened(0.2), vnoise(p * 9.0))
		if fmod(absf(p.x) + 10.0, 0.26) < 0.035:
			c = gold
		return shade(c, n, 0.5)
	for s: float in [-1.0, 1.0]:
		var x := (dw * 0.5 + 0.2) * s
		var rod := Vector3(x - 0.11, dh * 0.95, z + 0.05)
		m.tube([rod - Vector3(0.02, 0, 0), rod + Vector3(0.24, 0, 0)], 0.016, 6, solid_c(gold))
		m.cloth(rod, 0.22, 0.62 * float(ctx.k), cloth, false, 0.025)


## The pennant at the doorstep's front corner: gold when cleared, red on a boss's, else white.
static func _pennant(m: M, L: Dictionary, state: int, boss: bool) -> void:
	var at := FLAG_AT
	var col := Color(1.0, 0.8, 0.2) if state == CLEARED else (Color(0.86, 0.18, 0.18) if boss else Color(0.96, 0.95, 0.92))
	var stripe := col.darkened(0.22) if state == CLEARED else (Color(0.98, 0.8, 0.3) if boss else Color(0.6, 0.66, 0.78))
	m.ell(at + Vector3(0, 0.03, 0), Vector3(0.07, 0.04, 0.07), solid_c(L.rim), 8, 4, 0.5)
	m.tube([at, at + Vector3(0, 1.42, 0)], [0.034, 0.024], 7, func(p: Vector3, n: Vector3) -> Color:
		return shade(Color(0.92, 0.9, 0.86).lerp(Color(0.7, 0.66, 0.6), fmod(p.y * 5.0, 1.0) * 0.3), n))
	m.ell(at + Vector3(0, 1.46, 0), Vector3.ONE * 0.055, solid_c(Color(1.0, 0.8, 0.22)), 10, 6)
	m.cloth(at + Vector3(0.02, 1.37, 0), 0.5, 0.36, func(p: Vector3, n: Vector3) -> Color:
		var v := (p.y - (at.y + 1.19)) / 0.18
		var c := col if absf(v) > 0.3 else stripe
		return shade(c.lerp(c.darkened(0.12), vnoise(p * 10.0)), n, 0.5), true, 0.06)


# --- the houses: built round the door (at the node's middle, its face at DOOR_Z), back toward -z ---------------------

const HOUSE_C := Vector3(0, 0, -0.5)
const HOUSE_R := Vector3(0.8, 1.3, 0.44)


## Meadow: a hollow tree stump, bark in ridges, rings on its top, roots over the doorstep, moss and mushrooms.
static func _stump(m: M, _L: Dictionary, ctx: Dictionary) -> void:
	var bark := Color(0.48, 0.32, 0.19)
	var groove := Color(0.3, 0.19, 0.11)
	var bark_paint := func(p: Vector3, n: Vector3) -> Color:
		var ang := atan2(p.z - HOUSE_C.z, p.x)
		var ridge := sin(ang * 16.0 + vnoise(Vector3(0, p.y * 3.0, ang)) * 3.0)
		var c := bark.lerp(groove, clampf(ridge * 0.8 + 0.2, 0.0, 1.0) * 0.8)
		c = c.lerp(Color(0.4, 0.5, 0.24), clampf((0.2 - p.y) * 4.0, 0.0, 0.6) * vnoise(p * 8.0))  # (moss low down)
		return shade(c, n)
	var H := 1.28
	var prof := [[0.94, -0.02], [0.86, 0.1], [0.8, 0.3], [0.78, 0.7], [0.79, 1.05], [0.8, H - 0.04], [0.76, H], [0.6, H + 0.02]]
	m.lathe(HOUSE_C, prof, 28, bark_paint, 0.55)
	var rings := func(p: Vector3, n: Vector3) -> Color:
		var d := Vector2(p.x, (p.z - HOUSE_C.z) / 0.55).length()
		var c := Color(0.86, 0.68, 0.42).lerp(Color(0.66, 0.46, 0.26), (sin(d * 52.0) * 0.5 + 0.5) * 0.7)
		return shade(c, n, 0.3)
	m.lathe(HOUSE_C, [[0.6, H + 0.02], [0.4, H + 0.03], [0.2, H + 0.035], [0.0, H + 0.035]], 28, rings, 0.55)
	# roots, curling out over the doorstep
	for s: float in [-1.0, 1.0]:
		for k in 2:
			var a := (0.35 + k * 0.35) * s
			var base := HOUSE_C + Vector3(sin(a) * 0.78, 0.25, cos(a) * 0.42)
			var out := Vector3(sin(a), 0, cos(a) * 0.6).normalized()
			m.tube([base + Vector3(0, 0.12, 0), base + out * 0.14 + Vector3(0, 0.02, 0), base + out * 0.32 - Vector3(0, 0.2, 0),
				base + out * 0.46 - Vector3(0, 0.25, 0)], [0.1, 0.085, 0.06, 0.042], 7, bark_paint)
	# moss along the rim, a sprout on top
	var moss := mottle(Color(0.42, 0.68, 0.28), Color(0.26, 0.48, 0.2), 9.0, 0.8)
	for i in 7:
		var a := lerpf(-2.4, 2.4, i / 6.0) + m.rng.randf_range(-0.15, 0.15)
		var at := HOUSE_C + Vector3(sin(a) * 0.74, H - 0.02, cos(a) * 0.41)
		m.ell(at, Vector3(0.13, 0.07, 0.1) * m.rng.randf_range(0.8, 1.2), moss, 9, 5, 0.6, 0.25)
	m.tube([HOUSE_C + Vector3(0.18, H, 0), HOUSE_C + Vector3(0.22, H + 0.22, 0.02), HOUSE_C + Vector3(0.3, H + 0.36, 0.04)], [0.025, 0.02, 0.012], 5,
		solid_c(Color(0.36, 0.56, 0.22)))
	var leaf := mottle(Color(0.5, 0.78, 0.3), Color(0.3, 0.56, 0.2), 12.0, 0.6)
	m.ell(HOUSE_C + Vector3(0.38, H + 0.38, 0.05), Vector3(0.11, 0.035, 0.06), leaf, 9, 5)
	m.ell(HOUSE_C + Vector3(0.21, H + 0.3, 0.06), Vector3(0.09, 0.03, 0.05), leaf, 9, 5)
	# ivy round the door's arch
	var dh: float = ctx.hdh
	var dw: float = ctx.hdw
	for i in 9:
		var a := lerpf(0.15, PI - 0.15, i / 8.0)
		var at := Vector3(cos(a) * (dw * 0.5 + 0.12), dh - dw * 0.5 + sin(a) * (dw * 0.5 + 0.12), DOOR_Z + 0.1)
		m.ell(at, Vector3(0.06, 0.045, 0.03) * m.rng.randf_range(0.8, 1.25), leaf, 7, 4, 1.0, 0.2)
	# mushrooms at its foot
	var shroom_l := Transform3D(Basis.from_scale(Vector3.ONE * 0.32), Vector3(-0.62, 0, -0.16))
	var shroom_r := Transform3D(Basis(Vector3.UP, 0.8).scaled(Vector3.ONE * 0.22), Vector3(0.66, 0, -0.12))
	for t: Transform3D in [shroom_l]:
		MapBuilder._mushroom_into(m.tool(), m.xf * t, MapBuilder.mushroom_cap(false), m.rng, 5)


## Snow: an igloo of snow blocks, the door's frame a thick snow arch with icicles, a snowman beside.
static func _igloo(m: M, L: Dictionary, ctx: Dictionary) -> void:
	var paint := blocks(Vector2(0, HOUSE_C.z), Color(0.95, 0.98, 1.0), Color(0.82, 0.9, 0.98), Color(0.62, 0.76, 0.92), 0.22, 22.0, 0.1)
	m.ell(HOUSE_C, Vector3(0.82, 1.32, 0.46), paint, 26, 12, 0.5)
	var snow := mottle(Color(0.97, 0.99, 1.0), Color(0.8, 0.88, 0.98), 7.0, 0.6)
	m.ell(HOUSE_C + Vector3(0, 1.26, 0), Vector3(0.18, 0.08, 0.12), snow, 10, 5)
	# icicles from the arch
	var dw: float = ctx.hdw
	var dh: float = ctx.hdh
	var ice := func(p: Vector3, n: Vector3) -> Color:
		return shade(Color(0.82, 0.94, 1.0).lerp(Color(0.55, 0.78, 0.95), clampf((dh - p.y) * 3.0, 0.0, 1.0)), n, 0.5)
	for i in 7:
		var a := lerpf(0.35, PI - 0.35, i / 6.0)
		var rr := dw * 0.5 + 0.1
		var top := Vector3(cos(a) * rr, dh - dw * 0.5 + sin(a) * rr - 0.04, DOOR_Z + 0.08)
		var ln := 0.1 + 0.08 * float((i * 5) % 3)
		m.lathe(top - Vector3(0, ln, 0), [[0.0, 0.0], [0.016, ln * 0.5], [0.028, ln]], 6, ice)
	# a snowman at the left corner: three balls, coal eyes, a carrot nose, a scarf
	var sm := Vector3(-0.66, 0, -0.12)
	m.ell(sm + Vector3(0, 0.14, 0), Vector3(0.15, 0.14, 0.15), snow, 12, 7)
	m.ell(sm + Vector3(0, 0.36, 0), Vector3(0.11, 0.1, 0.11), snow, 12, 7)
	m.ell(sm + Vector3(0, 0.52, 0), Vector3(0.08, 0.08, 0.08), snow, 12, 7)
	var coal := solid_c(Color(0.15, 0.12, 0.16))
	for s: float in [-1.0, 1.0]:
		m.ell(sm + Vector3(0.028 * s, 0.54, 0.07), Vector3.ONE * 0.012, coal, 5, 3)
	m.lathe(sm + Vector3(0, 0.51, 0.07), [[0.018, 0.0], [0.0, 0.08]], 6, solid_c(Color(1.0, 0.55, 0.15)))
	var scarf := func(p: Vector3, n: Vector3) -> Color:
		return shade(Color(0.85, 0.2, 0.25) if fmod(p.x * 30.0 + 50.0, 2.0) < 1.0 else Color(0.98, 0.95, 0.9), n)
	m.lathe(sm + Vector3(0, 0.44, 0), [[0.085, 0.0], [0.09, 0.025], [0.085, 0.05]], 12, scarf)
	m.tube([sm + Vector3(0.05, 0.46, 0.07), sm + Vector3(0.08, 0.36, 0.1), sm + Vector3(0.09, 0.3, 0.1)], 0.018, 5, scarf)
	# snow drifts on the right
	m.ell(Vector3(0.66, 0.0, -0.14), Vector3(0.16, 0.08, 0.12), snow, 10, 5, 0.5)


## Haunt: a crypt in a lumpy mound, a pointed stone arch, candles and a leaning cross.
static func _crypt(m: M, _L: Dictionary, _ctx: Dictionary) -> void:
	var earth := mottle(Color(0.36, 0.28, 0.36), Color(0.22, 0.17, 0.24), 5.0, 0.9)
	m.ell(HOUSE_C + Vector3(0, -0.05, 0), Vector3(0.82, 1.34, 0.46), earth, 24, 12, 0.52, 0.12)
	var moss := mottle(Color(0.36, 0.46, 0.3), Color(0.2, 0.3, 0.2), 9.0, 0.8)
	for i in 4:
		var a := lerpf(-1.9, 1.9, i / 3.0)
		m.ell(HOUSE_C + Vector3(sin(a) * 0.62, 0.55 + 0.2 * (i % 2), cos(a) * 0.34), Vector3(0.14, 0.08, 0.1), moss, 9, 5, 1.0, 0.3)
	var stone := mottle(Color(0.6, 0.58, 0.66), Color(0.42, 0.4, 0.48), 8.0, 0.8)
	var cross := Vector3(0.12, 1.2, -0.5)
	m.place(m.xf * Transform3D(Basis(Vector3.BACK, 0.22), cross))
	m.tube([Vector3(0, -0.1, 0), Vector3(0, 0.42, 0)], 0.045, 8, stone)
	m.tube([Vector3(-0.15, 0.26, 0), Vector3(0.15, 0.26, 0)], 0.04, 8, stone)
	m.place(Transform3D(Basis.from_scale(Vector3(_ctx.k, _ctx.k, 1.0)), Vector3(0, DAIS_H, 0)))
	var wax := mottle(Color(0.95, 0.92, 0.82), Color(0.8, 0.74, 0.62), 12.0, 0.5)
	var flame := func(p: Vector3, n: Vector3) -> Color: return Color(1.0, 0.86, 0.5).lerp(Color(0.85, 0.55, 1.0), clampf((p.y - 0.3) * 6.0, 0.0, 1.0))
	for c: Vector3 in [Vector3(-0.66, 0, -0.14), Vector3(-0.54, 0, -0.08), Vector3(0.64, 0, -0.12)]:
		var h := 0.16 + absf(c.x - 0.6) * 0.18
		m.lathe(c, [[0.05, 0.0], [0.042, 0.02], [0.04, h], [0.03, h + 0.01], [0.0, h + 0.012]], 10, wax)
		m.lathe(c + Vector3(0, h + 0.01, 0), [[0.0, 0.0], [0.024, 0.03], [0.012, 0.07], [0.0, 0.1]], 8, flame)
	var web := solid_c(Color(0.85, 0.85, 0.9))
	var dw: float = _ctx.hdw
	var corner := Vector3(dw * 0.5 + 0.06, _ctx.hdh * 0.78, DOOR_Z + 0.06)
	for i in 3:
		var a := -PI * 0.5 - 0.3 - i * 0.45
		m.tube([corner, corner + Vector3(cos(a), sin(a), 0) * 0.2], 0.005, 3, web, false)


## Castle: a round tower of dressed stone with battlements, a raised portcullis, torches.
static func _tower(m: M, _L: Dictionary, ctx: Dictionary) -> void:
	var paint := blocks(Vector2(0, HOUSE_C.z), Color(0.56, 0.5, 0.5), Color(0.44, 0.38, 0.4), Color(0.26, 0.22, 0.24), 0.17, 26.0, 0.12)
	var H := 1.14
	m.lathe(HOUSE_C, [[0.86, -0.02], [0.82, 0.12], [0.8, H], [0.86, H + 0.04], [0.86, H + 0.12], [0.62, H + 0.12], [0.0, H + 0.12]], 28, paint, 0.55)
	var merlon := mottle(Color(0.58, 0.52, 0.52), Color(0.42, 0.36, 0.38), 9.0, 0.7)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var at := HOUSE_C + Vector3(cos(a) * 0.74, H + 0.24, sin(a) * 0.4)
		m.lathe(at - Vector3(0, 0.12, 0), [[0.0, 0.0], [0.11, 0.0], [0.12, 0.02], [0.12, 0.2], [0.1, 0.24], [0.0, 0.25]], 10, merlon, 1.0, false, 4.0)
	# the portcullis: down (iron bars over the door) unless cleared, when it's pulled up under the arch's top
	var dw: float = ctx.hdw
	var dh: float = ctx.hdh
	var iron := solid_c(Color(0.3, 0.3, 0.34))
	var lift := dh * 0.7  # (raised: the door under it swings open)
	if bool(ctx.course):  # (a hatch: no portcullis)
		lift = dh * 2.0
	var z := DOOR_Z + 0.15
	var tip := solid_c(Color(0.5, 0.5, 0.56))
	for i in 5:
		var x := lerpf(-dw * 0.4, dw * 0.4, i / 4.0)
		var top := dh - dw * 0.5 + sqrt(maxf(pow(dw * 0.5, 2) - x * x, 0.0)) - 0.02
		var bot := maxf(lift, 0.08)
		if bot < top - 0.05:
			m.tube([Vector3(x, bot, z), Vector3(x, top, z)], 0.02, 6, iron)
			m.lathe(Vector3(x, bot - 0.07, z), [[0.0, 0.0], [0.024, 0.07]], 6, tip)
	for y: float in [0.28, 0.6]:
		if y > lift:
			m.tube([Vector3(-dw * 0.47, y, z + 0.02), Vector3(dw * 0.47, y, z + 0.02)], 0.018, 6, iron)
	# torches in sconces either side
	var flame := func(p: Vector3, _n: Vector3) -> Color: return Color(1.0, 0.9, 0.45).lerp(Color(1.0, 0.4, 0.1), clampf((p.y - dh * 0.85) * 6.0, 0.0, 1.0))
	for s: float in [-1.0, 1.0]:
		var at := Vector3((dw * 0.5 + 0.24) * s, dh * 0.62, DOOR_Z - 0.02)
		m.tube([at, at + Vector3(0.02 * s, 0.18, 0.12)], [0.022, 0.032], 6, solid_c(Color(0.42, 0.28, 0.16)))
		m.lathe(at + Vector3(0.02 * s, 0.17, 0.12), [[0.035, 0.0], [0.045, 0.04], [0.03, 0.1], [0.0, 0.16]], 8, flame)


## West: a mine dug into a red rock, its timber frame, a lantern, rails out over the doorstep, a pick.
static func _mine(m: M, _L: Dictionary, ctx: Dictionary) -> void:
	var rock := func(p: Vector3, n: Vector3) -> Color:
		var band := p.y * 6.0 + vnoise(p * 2.5) * 2.2
		var bands: Array[Color] = [Color(0.78, 0.42, 0.26), Color(0.86, 0.56, 0.34), Color(0.7, 0.36, 0.24), Color(0.9, 0.68, 0.44)]
		var c: Color = bands[posmod(floori(band), 4)]
		c = c.lerp(c.darkened(0.15), vnoise(p * 11.0) * 0.7)
		return shade(c, n)
	m.ell(HOUSE_C + Vector3(0, -0.05, 0), Vector3(0.84, 1.32, 0.47), rock, 26, 12, 0.52, 0.16)
	m.ell(HOUSE_C + Vector3(-0.45, 0.85, 0.1), Vector3(0.3, 0.42, 0.26), rock, 14, 8, 0.6, 0.2)
	var timber := planks(Color(0.6, 0.42, 0.24), Color(0.5, 0.33, 0.18), 0.5, true)
	var dw: float = ctx.hdw
	var dh: float = ctx.hdh
	var z := DOOR_Z + 0.08
	for s: float in [-1.0, 1.0]:
		m.tube([Vector3((dw * 0.5 + 0.08) * s, -0.02, z), Vector3((dw * 0.5 + 0.07) * s, dh + 0.06, z)], 0.065, 7, timber)
	m.tube([Vector3(-dw * 0.5 - 0.2, dh + 0.08, z + 0.02), Vector3(dw * 0.5 + 0.2, dh + 0.1, z + 0.02)], 0.07, 7, timber)
	# rails over the doorstep
	var steel := solid_c(Color(0.55, 0.55, 0.6))
	var sleeper := planks(Color(0.5, 0.34, 0.2), Color(0.42, 0.28, 0.16), 0.2, false)
	for zz: float in [0.12, 0.38, 0.64]:
		m.slab(-0.26, 0.26, func(_x: float) -> float: return 0.0, func(_x: float) -> float: return 0.02, zz + 0.04, 0.08, 4, 1, func(p: Vector3, n: Vector3) -> Color:
			return shade(Color(0.5, 0.34, 0.2).lerp(Color(0.38, 0.25, 0.14), vnoise(p * 20.0)), n), sleeper)
	for s: float in [-1.0, 1.0]:
		m.tube([Vector3(0.17 * s, 0.035, DOOR_Z), Vector3(0.17 * s, 0.035, 0.8)], 0.016, 5, steel)
	# a pick leaning on the rock
	var pick_at := Vector3(0.62, 0, -0.14)
	m.tube([pick_at, pick_at + Vector3(-0.1, 0.5, -0.12)], 0.02, 6, timber)
	m.tube([pick_at + Vector3(-0.22, 0.42, -0.08), pick_at + Vector3(-0.1, 0.5, -0.12), pick_at + Vector3(0.04, 0.46, -0.14)],
		[0.012, 0.032, 0.012], 6, steel)


## Pirate: a great barrel on its side, staves and iron hoops, its door in its end; a rope coil and a keg.
static func _barrel(m: M, _L: Dictionary, _ctx: Dictionary) -> void:
	var R := 0.62
	var stave := func(p: Vector3, n: Vector3) -> Color:
		var ang := atan2(p.y - R, p.x)
		var k := ang / TAU * 24.0
		var i := floori(k)
		var c := Color(0.66, 0.46, 0.26).lerp(Color(0.52, 0.34, 0.18), hash3(Vector3i(i, 0, 5)))
		c = c.lerp(c.darkened(0.2), (sin(p.z * 30.0 + float(i)) * 0.5 + 0.5) * 0.4)
		if k - float(i) < 0.08:
			c = c.darkened(0.4)
		return shade(c, n)
	var keep := m.xf
	var spin := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, R + 0.02, -0.98))  # (its axis along +z)
	m.place(keep * spin)
	var prof := [[R * 0.9, 0.0], [R * 0.97, 0.2], [R, 0.45], [R * 0.97, 0.7], [R * 0.9, 0.86]]
	m.lathe(Vector3.ZERO, prof, 26, stave)
	var hoop := solid_c(Color(0.3, 0.3, 0.34))
	for y: float in [0.06, 0.24, 0.66, 0.8]:
		var rr := R * (0.92 if y < 0.1 or y > 0.75 else 0.985) + 0.012
		m.lathe(Vector3.ZERO, [[rr, y - 0.025], [rr + 0.012, y], [rr, y + 0.025]], 26, hoop)
	m.place(keep)
	var lid := func(p: Vector3, n: Vector3) -> Color:
		var c := Color(0.62, 0.44, 0.26).lerp(Color(0.5, 0.34, 0.2), hash3(Vector3i(floori(p.x / 0.14), 0, 4)))
		return shade(c.lerp(c.darkened(0.15), vnoise(p * 18.0)), n, 0.4)
	var R2 := R * 0.9
	m.slab(-R2, R2, func(x: float) -> float: return R + 0.02 - sqrt(maxf(R2 * R2 - x * x, 0.0)),
		func(x: float) -> float: return R + 0.02 + sqrt(maxf(R2 * R2 - x * x, 0.0)), -0.11, 0.0, 12, 10, lid)
	# a rope coil and a little keg
	var rope := func(p: Vector3, n: Vector3) -> Color:
		return shade(Color(0.86, 0.74, 0.5).lerp(Color(0.66, 0.54, 0.34), sin((p.x + p.z) * 60.0) * 0.5 + 0.5), n)
	var coil: Array = []
	var cc := Vector3(-0.66, 0.03, -0.12)
	for i in 40:
		var a := i * 0.5
		var rr := 0.06 + i * 0.0028
		coil.append(cc + Vector3(cos(a) * rr, 0.0 + (0.03 if i > 30 else 0.0), sin(a) * rr))
	m.tube(coil, 0.025, 6, rope)
	var keg := Vector3(0.66, 0, -0.14)
	m.lathe(keg, [[0.11, 0.0], [0.13, 0.1], [0.11, 0.22], [0.0, 0.225]], 14, stave)
	for y: float in [0.04, 0.18]:
		m.lathe(keg, [[0.118, y - 0.012], [0.135, y], [0.118, y + 0.012]], 14, hoop)
	m.ell(Vector3(-0.46, 0.04, -0.62), Vector3(0.1, 0.06, 0.2), mottle(Color(0.5, 0.36, 0.22), Color(0.38, 0.26, 0.16)), 8, 5, 0.5)
	m.ell(Vector3(0.46, 0.04, -0.62), Vector3(0.1, 0.06, 0.2), mottle(Color(0.5, 0.36, 0.22), Color(0.38, 0.26, 0.16)), 8, 5, 0.5)


## Desert: a sandstone tomb with sloping walls, bands of painted glyphs, a sun disc on top, urns at its feet.
static func _tomb(m: M, _L: Dictionary, ctx: Dictionary) -> void:
	var H := 1.2
	var sand := Color(0.9, 0.76, 0.52)
	var glyphs := func(p: Vector3, n: Vector3) -> Color:
		var c := sand.lerp(Color(0.78, 0.62, 0.4), vnoise(p * 9.0) * 0.8)
		var row := p.y
		if (row > 0.82 and row < 0.98) or (row > 0.16 and row < 0.26):  # glyph bands: little marks in teal, red, gold
			var u := (atan2(p.z - HOUSE_C.z, p.x) / TAU + 0.5) * 34.0
			var cell := Vector3i(floori(u), floori(row * 10.0), 3)
			var f := u - floorf(u)
			var h := hash3(cell)
			c = Color(0.82, 0.68, 0.46)
			if f > 0.25 and f < 0.75:
				c = [Color(0.2, 0.55, 0.65), Color(0.75, 0.25, 0.18), Color(0.92, 0.72, 0.25), Color(0.25, 0.3, 0.55)][int(h * 4.0) % 4]
		elif absf(row - 0.8) < 0.02 or absf(row - 1.0) < 0.02:
			c = Color(0.2, 0.42, 0.62)
		return shade(c, n)
	var prof := [[0.9, -0.02], [0.86, 0.1], [0.78, H - 0.1], [0.82, H - 0.06], [0.84, H], [0.6, H + 0.02], [0.0, H + 0.03]]
	m.lathe(HOUSE_C, prof, 32, glyphs, 0.55, false, 3.0)
	var gold := solid_c(Color(0.98, 0.78, 0.26))
	var disc := HOUSE_C + Vector3(0, H + 0.28, 0.12)
	var sun := func(p: Vector3, n: Vector3) -> Color:
		var d := Vector2(p.x - disc.x, p.y - disc.y).length()
		return shade(Color(1.0, 0.85, 0.3).lerp(Color(0.92, 0.42, 0.15), clampf(d * 7.0 - 0.3, 0.0, 1.0)), n, 0.4)
	m.slab(-0.2, 0.2, func(x: float) -> float: return disc.y - sqrt(maxf(0.04 - x * x, 0.0)),
		func(x: float) -> float: return disc.y + sqrt(maxf(0.04 - x * x, 0.0)), disc.z, 0.05, 10, 6, sun, gold)
	for s: float in [-1.0, 1.0]:  # wings either side of the disc
		m.slab(-0.52 if s < 0 else 0.2, -0.2 if s < 0 else 0.52, func(x: float) -> float: return disc.y - 0.02 + absf(absf(x) - 0.2) * 0.1,
			func(x: float) -> float: return disc.y + 0.07 - absf(absf(x) - 0.2) * 0.12 * (1.0 + sin(absf(x) * 40.0) * 0.3), disc.z - 0.01, 0.03, 8, 2,
			planks(Color(0.2, 0.5, 0.7), Color(0.95, 0.75, 0.3), 0.04, true), gold)
	var urn := func(p: Vector3, n: Vector3) -> Color:
		var c := Color(0.75, 0.42, 0.24) if fmod(p.y * 14.0, 2.0) < 1.6 else Color(0.18, 0.4, 0.55)
		return shade(c.lerp(c.darkened(0.15), vnoise(p * 15.0)), n)
	for at: Vector3 in [Vector3(-0.66, 0, -0.12), Vector3(0.66, 0, -0.14)]:
		m.lathe(at, [[0.05, 0.0], [0.11, 0.06], [0.13, 0.14], [0.1, 0.24], [0.055, 0.29], [0.07, 0.32], [0.0, 0.325]], 14, urn)


## Alien: a pod, panels with glowing seams, an antenna pair with glowing bulbs, crystals round its foot.
static func _pod(m: M, L: Dictionary, _ctx: Dictionary) -> void:
	var seam: Color = L.metal
	var panels := func(p: Vector3, n: Vector3) -> Color:
		var u := (atan2(p.z - HOUSE_C.z, p.x) / TAU + 0.5) * 14.0
		var v := p.y / 0.3
		var cell := Vector3i(floori(u), floori(v), 8)
		var c := Color(0.66, 0.7, 0.8).lerp(Color(0.5, 0.52, 0.66), hash3(cell))
		c = c.lerp(Color(0.62, 0.46, 0.8), 0.25 * float(hash3(cell + Vector3i(0, 0, 1)) > 0.7))
		var fu := u - floorf(u)
		var fv := v - floorf(v)
		if fv < 0.06 or fu < 0.04:
			return seam
		return shade(c, n)
	m.ell(HOUSE_C + Vector3(0, -0.02, 0), Vector3(0.82, 1.34, 0.46), panels, 28, 12, 0.52)
	var metal := solid_c(Color(0.62, 0.66, 0.74))
	var bulb := func(_p: Vector3, _n: Vector3) -> Color: return seam.lightened(0.3)
	for s: float in [-1.0, 1.0]:
		var base := HOUSE_C + Vector3(0.22 * s, 1.2, 0.1)
		var tip := base + Vector3(0.12 * s, 0.34, 0.04)
		m.tube([base, base + Vector3(0.03 * s, 0.18, 0.02), tip], [0.024, 0.018, 0.012], 6, metal)
		m.ell(tip, Vector3.ONE * 0.05, bulb, 10, 6)
	var crystal := func(p: Vector3, n: Vector3) -> Color:
		return shade(Color(0.85, 0.45, 1.0).lerp(Color(0.45, 0.2, 0.75), clampf(0.3 - p.y, 0.0, 1.0) * 2.5), n, 0.5)
	for c: Array in [[Vector3(-0.64, 0, -0.14), 0.3, 0.2], [Vector3(-0.54, 0, -0.04), 0.18, -0.3], [Vector3(0.64, 0, -0.12), 0.26, -0.15]]:
		var at: Vector3 = c[0]
		var h: float = c[1]
		var keep := m.xf
		m.place(keep * Transform3D(Basis(Vector3.BACK, float(c[2])), at))
		m.lathe(Vector3.ZERO, [[0.0, -0.02], [0.06, 0.02], [0.06, h * 0.7], [0.0, h]], 6, crystal)
		m.place(keep)
