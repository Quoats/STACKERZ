class_name MapCave extends RefCounted

## An island's hidden flooded cave (an easter egg): a glowing mouth down at the bottom of one of its ponds, and
## swimming into it beams you down into a small room deep under the island - full of water, glowing ores on its
## rock and a caged pet waiting for someone to find it. A warp pad inside beams you back up to the pond.
##
## Set by the island's file: "cave": {"mouth": [x, z] (a Pool cell at a pond's edge), "side": "n" / "e" / "s" / "w"
## (the pond's wall the mouth is in: land that way), "pet": a pet's kind (PropModels.PETS) for the cage}.
##
## The room is off the island's grid, under it (MapCollide's ground columns stop at COLUMN_FLOOR, well above it):
## its walls are boxes MapCollide picks up like any prop's, and drawn from inside only, so the camera up above
## sees in through the ceiling and the near wall. Simulation (the water, the warps, the cage) is plain sums on
## fixed numbers, lockstep safe; the look and the sound are presentation.

const ROOM := Vector3(16.0, 6.5, 10.0)   # the room inside: wide (x), high, deep (z)
const FLOOR_Y := MapCollide.COLUMN_FLOOR - 25.0  # its floor (world y): far under the island and its ground columns
const AIR := 0.9           # the water's top this far under the ceiling (an air pocket to come up into)
const WALL := 1.0          # its walls' thickness (their boxes)
const MOUTH_W := 1.7       # the mouth in the pond's wall: this wide...
const MOUTH_H := 1.5       # ...this high
const MOUTH_OUT := 0.7     # (its warp sits this far out from the wall, in the water)
const MOUTH_REACH := 1.15  # swum this close to it (flat), you're drawn in
const PAD_AT := Vector3(-5.6, 0.0, 0.0)  # the way out's pad (from the room's floor middle)
const CAGE_AT := Vector3(5.2, 0.0, -1.2) # the caged pet
const SIDES := {"n": Vector2i(0, -1), "e": Vector2i(1, 0), "s": Vector2i(0, 1), "w": Vector2i(-1, 0)}
const IN_ID := "~cave_mouth"  # (the two warps' ids: nothing an island's own warps would be called)
const OUT_ID := "~cave_pad"
## Each theme's rock and ore colours (the rest: ROCK_LOOK.meadow).
const ROCK_LOOK := {
	"meadow": [Color(0.2, 0.22, 0.3), Color(0.35, 0.95, 0.85), Color(0.75, 0.45, 1.0)],
	"snow": [Color(0.26, 0.3, 0.4), Color(0.5, 0.85, 1.0), Color(0.85, 0.95, 1.0)],
	"haunt": [Color(0.18, 0.16, 0.24), Color(0.6, 1.0, 0.55), Color(0.85, 0.4, 1.0)],
	"desert": [Color(0.32, 0.24, 0.2), Color(1.0, 0.7, 0.3), Color(0.4, 0.9, 1.0)],
}

## The cave on the island now (WorldMap sets it, and clears it with the map), or null: what the followers and the
## water read.
static var current: MapCave = null

var map: MapData
var mouth_cell := Vector2i.ZERO
var side := Vector2i(0, -1)
var pet := -1                 # the caged pet's variant
var mouth := Vector3.ZERO     # the mouth's foot, on the pond's floor against its wall (world)
var mouth_out := Vector3.ZERO # out from the mouth, over the pond's floor: where its warp is, and you come back to
var origin := Vector3.ZERO    # the room's floor, in its middle (world)
var box := AABB()             # the room inside
var water_y := 0.0            # its water's top
var look: Array = ROCK_LOOK.meadow


## The island's cave, from its file's "cave" (null without one, or one that doesn't fit: not at a pond's edge).
static func of(m: MapData) -> MapCave:
	var d: Variant = m.extra.get("cave")
	if not d is Dictionary or not (d as Dictionary).get("mouth") is Array or (d.mouth as Array).size() < 2:
		return null
	var c := Vector2i(int(d.mouth[0]), int(d.mouth[1]))
	var s: Vector2i = SIDES.get(str(d.get("side", "n")), Vector2i(0, -1))
	if not m.is_pool(c.x, c.y) or m.is_pool(c.x + s.x, c.y + s.y):
		return null
	var cave := MapCave.new()
	cave.map = m
	cave.mouth_cell = c
	cave.side = s
	cave.look = ROCK_LOOK.get(m.theme, ROCK_LOOK.meadow)
	var kinds: Array = PropModels.PETS.map(func(e: Array) -> String: return str(e[2]))
	cave.pet = clampi(kinds.find(str(d.get("pet", ""))), -1, Followers.VARIANTS - 1)
	if cave.pet < 0:
		cave.pet = posmod(c.x * 7 + c.y * 3, Followers.CAGE_VARIANTS)
	var k := m.corners(c.x, c.y)
	var floor_y := maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) * MapData.STEP
	var mid := Vector3((c.x + 0.5) * MapData.CELL, floor_y, (c.y + 0.5) * MapData.CELL)
	var out := -Vector3(s.x, 0, s.y)
	cave.mouth = mid - out * MapData.CELL * 0.5
	cave.mouth_out = cave.mouth + out * MOUTH_OUT
	cave.origin = Vector3(mid.x, FLOOR_Y, mid.z)
	cave.box = AABB(cave.origin - Vector3(ROOM.x * 0.5, 0.0, ROOM.z * 0.5), ROOM)
	cave.water_y = FLOOR_Y + ROOM.y - AIR
	return cave


## In the room (a little past its walls too: a body pressed against them).
func contains(at: Vector3) -> bool:
	return box.grow(0.6).has_point(at)


## Its water's top over a point in it, or -INF.
func water_at(at: Vector3) -> float:
	return water_y if contains(at) else -INF


## Where something stands in the room: its floor.
func floor_at(at: Vector3) -> float:
	return box.position.y if contains(at) else -INF


## A spot kept inside the room (`r` clear of its walls).
func keep_in(at: Vector3, r: float) -> Vector3:
	return Vector3(clampf(at.x, box.position.x + r, box.end.x - r), clampf(at.y, box.position.y, box.end.y - r),
		clampf(at.z, box.position.z + r, box.end.z - r))


# ============================================================================
# Building
# ============================================================================

## The cave's pieces under `parent` (the world map), and its things into `made` (MapBuilder.build's lists: the two
## warps and the cage, for MapThings and MapProps to run). `taken`: the island's taken(key).
func build(parent: Node3D, made: Dictionary, taken: Callable) -> void:
	var root := Node3D.new()
	root.name = "Cave"
	parent.add_child(root)
	root.add_child(_room_mesh())
	root.add_child(_room_body())
	root.add_child(_water_mesh())
	root.add_child(_ores())
	root.add_child(_mouth_mesh())
	for i in 2:  # (two soft lights in the ores' colours, no shadows: light on whoever swims in)
		var lamp := OmniLight3D.new()
		lamp.light_color = look[1 + i]
		lamp.light_energy = 1.4
		lamp.omni_range = 9.0
		lamp.shadow_enabled = false
		lamp.position = origin + Vector3(-3.5 + 7.0 * i, ROOM.y * 0.55, -1.0 + 2.0 * i)
		root.add_child(lamp)
	var hum := CaveSound.new()
	hum.cave = self
	root.add_child(hum)
	var things: Array = made.get("things", [])
	var props: Array = made.get("props", [])
	# the way in: swum into, at the mouth (it beams you down beside the pad); the way out: the pad (Crouch on it)
	var mouth_mark := _marker(root, mouth_out)
	things.append({"node": mouth_mark, "type": "warp", "top": mouth_out, "key": "",
		"entity": {"type": "warp", "id": IN_ID, "to": OUT_ID, "swim": true, "reach": MOUTH_REACH,
			"land": [out_dir().x * 2.2, 1.0, out_dir().z * 2.2]}})
	var pad_at := origin + PAD_AT
	var pad_mark := _marker(root, pad_at)
	var pad := MapBuilder.warp_pad(map.theme)
	pad.position = Vector3(0, -0.65, 0)
	pad_mark.add_child(pad)
	things.append({"node": pad_mark, "type": "warp", "top": pad_at, "key": "",
		"entity": {"type": "warp", "id": OUT_ID, "to": IN_ID, "land": [2.2, 1.0, 0.0]}})
	var key := cage_key(map)
	if not bool(taken.call(key)):
		var at := origin + CAGE_AT
		var cage := Sprite3D.new()
		cage.name = "MapEntity_captive"
		cage.texture = Catalog.icon("captive", map.theme)
		cage.pixel_size = MapEnemies.PIXEL
		cage.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cage.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		cage.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		cage.position = at + Vector3(0, 0.65, 0)
		root.add_child(cage)
		var inside := Sprite3D.new()
		inside.texture = Art.icon("sprout_v%d" % pet)
		inside.pixel_size = 0.012
		inside.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		inside.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		inside.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		inside.position = Vector3(0, -0.14, -0.06)
		cage.add_child(inside)
		var e := {"type": "captive", "sprout": pet}
		things.append({"node": cage, "type": "captive", "top": at, "entity": e, "key": key})
		props.append({"node": cage, "type": "captive", "top": at, "entity": e, "cell": map.cell_of(at)})


## The cage's key in Session.map_taken (its pet is found once, as any island cage's).
static func cage_key(m: MapData) -> String:
	return "%s#cave#pet" % m.path


## Out of the mouth, into the pond (flat, a unit long).
func out_dir() -> Vector3:
	return -Vector3(side.x, 0, side.y)


func _marker(root: Node3D, at: Vector3) -> Sprite3D:
	var s := Sprite3D.new()  # (what MapThings hides when it's done with one: nothing to see of its own)
	s.layers = 0
	s.position = at + Vector3(0, 0.65, 0)
	root.add_child(s)
	return s


## The room's solid boxes (floor, ceiling, four walls), for MapCollide (a fixed body: filed by cell once).
func _room_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "CaveWalls"
	body.set_meta(&"fixed", true)
	var lo := box.position
	var hi := box.end
	var w := WALL
	var parts := [
		[Vector3(lo.x - w, lo.y - w, lo.z - w), Vector3(hi.x + w, lo.y, hi.z + w)],  # floor
		[Vector3(lo.x - w, hi.y, lo.z - w), Vector3(hi.x + w, hi.y + w, hi.z + w)],  # ceiling
		[Vector3(lo.x - w, lo.y, lo.z - w), Vector3(lo.x, hi.y, hi.z + w)],          # west
		[Vector3(hi.x, lo.y, lo.z - w), Vector3(hi.x + w, hi.y, hi.z + w)],          # east
		[Vector3(lo.x, lo.y, lo.z - w), Vector3(hi.x, hi.y, lo.z)],                  # north
		[Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z + w)],                  # south
	]
	for p: Array in parts:
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = b - a
		cs.shape = shape
		cs.position = (a + b) * 0.5
		body.add_child(cs)
	return body


## A front-facing triangle toward `n` (Godot draws clockwise faces: the order is picked to face the right way).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	if (c - a).cross(b - a).dot(n) < 0.0:
		var t := b
		b = c
		c = t
		var tc := cb
		cb = cc
		cc = tc
	st.set_color(ca)
	st.add_vertex(a)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_color(cc)
	st.add_vertex(c)


## Rock's bumps: smooth, from where it is (the same everywhere: a look only).
static func _bump(p: Vector3) -> float:
	return 0.5 + 0.25 * sin(p.x * 1.3 + p.z * 0.7) + 0.15 * sin(p.y * 2.1 - p.x * 0.9) + 0.1 * sin(p.z * 2.7 + p.y * 1.1)


## The room's rock, drawn from inside only (each face toward the middle, culled from behind: the camera outside
## sees through the near wall and the ceiling to the far ones), bumped outward away from the walls' boxes and
## lit by the ores (their glow baked into its colours: no light needed for it).
func _room_mesh() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := box.position
	var hi := box.end
	var faces := [  # [corner, u axis, v axis, inward normal, bump depth]
		[lo, Vector3(ROOM.x, 0, 0), Vector3(0, 0, ROOM.z), Vector3.UP, 0.12],
		[Vector3(lo.x, hi.y, lo.z), Vector3(ROOM.x, 0, 0), Vector3(0, 0, ROOM.z), Vector3.DOWN, 0.7],
		[lo, Vector3(0, 0, ROOM.z), Vector3(0, ROOM.y, 0), Vector3.RIGHT, 0.6],
		[Vector3(hi.x, lo.y, lo.z), Vector3(0, 0, ROOM.z), Vector3(0, ROOM.y, 0), Vector3.LEFT, 0.6],
		[lo, Vector3(ROOM.x, 0, 0), Vector3(0, ROOM.y, 0), Vector3.BACK, 0.6],
		[Vector3(lo.x, lo.y, hi.z), Vector3(ROOM.x, 0, 0), Vector3(0, ROOM.y, 0), Vector3.FORWARD, 0.6],
	]
	var glows := _ore_spots()
	for f: Array in faces:
		var o: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var n: Vector3 = f[3]
		var nu := maxi(int(u.length() / 1.0), 2)
		var nv := maxi(int(v.length() / 1.0), 2)
		var pts := []
		var cols := []
		for j in nv + 1:
			for i in nu + 1:
				var s := float(i) / nu
				var t := float(j) / nv
				var p: Vector3 = o + u * s + v * t
				var edge := minf(minf(s, 1.0 - s), minf(t, 1.0 - t))
				var fall := clampf(edge * 6.0, 0.0, 1.0)  # (flat at the face's edges: the faces meet with no gaps)
				p -= n * _bump(p) * float(f[4]) * fall
				pts.append(p)
				cols.append(_rock_colour(p, glows))
		for j in nv:
			for i in nu:
				var a := j * (nu + 1) + i
				var b := a + 1
				var c := a + nu + 1
				var d := c + 1
				_tri(st, pts[a], pts[b], pts[d], n, cols[a], cols[b], cols[d])
				_tri(st, pts[a], pts[d], pts[c], n, cols[a], cols[d], cols[c])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "CaveRock"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB
	mat.cull_mode = BaseMaterial3D.CULL_BACK  # (from inside only)
	mat.roughness = 0.9
	mat.metallic_specular = 0.2
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _rock_colour(p: Vector3, glows: Array) -> Color:
	var rock: Color = look[0]
	var h := clampf((p.y - box.position.y) / ROOM.y, 0.0, 1.0)
	var c := rock.darkened(0.25 * (1.0 - h)).lerp(rock.lightened(0.08), _bump(p * 1.7) * 0.4)
	for g: Array in glows:  # (each ore's glow on the rock round it)
		var d := (g[0] as Vector3).distance_to(p)
		c += (g[1] as Color) * 0.32 * clampf(1.0 - d / 3.2, 0.0, 1.0)
	c.a = 1.0
	return c


## The ores' spots: [where, colour, size, which way they grow] - along the walls, up in the ceiling's corners and a
## few on the floor; the same each time (a look only).
func _ore_spots() -> Array:
	var lo := box.position
	var hi := box.end
	var a: Color = look[1]
	var b: Color = look[2]
	return [
		[Vector3(lo.x + 0.3, lo.y + 0.1, lo.z + 1.6), a, 1.1, Vector3(0.5, 1, 0.2)],
		[Vector3(lo.x + 0.4, lo.y + 3.2, hi.z - 2.0), b, 0.8, Vector3(1, 0.2, 0)],
		[Vector3(lo.x + 3.5, hi.y - 0.2, lo.z + 0.6), a, 0.9, Vector3(0.2, -1, 0.4)],
		[Vector3(-1.5 + origin.x, lo.y + 0.1, lo.z + 0.4), b, 1.3, Vector3(0, 1, 0.5)],
		[Vector3(origin.x + 1.8, lo.y + 2.6, lo.z + 0.2), a, 0.7, Vector3(0, 0.3, 1)],
		[Vector3(hi.x - 0.3, lo.y + 0.1, lo.z + 2.4), a, 1.2, Vector3(-0.5, 1, 0.1)],
		[Vector3(hi.x - 0.2, lo.y + 3.8, origin.z + 1.5), b, 0.9, Vector3(-1, 0.1, 0)],
		[Vector3(hi.x - 3.0, hi.y - 0.2, hi.z - 1.0), b, 1.0, Vector3(0, -1, -0.3)],
		[Vector3(origin.x + 2.5, lo.y + 0.1, hi.z - 0.5), a, 1.0, Vector3(0, 1, -0.6)],
		[Vector3(origin.x - 3.5, lo.y + 0.1, hi.z - 0.4), b, 0.8, Vector3(0.2, 1, -0.5)],
		[(origin + CAGE_AT) + Vector3(1.2, 0.1, -0.8), a, 0.6, Vector3(0.3, 1, 0)],
		[(origin + PAD_AT) + Vector3(-1.0, 0.1, 1.4), b, 0.6, Vector3(-0.2, 1, 0.3)],
	]


## A cluster of crystals (3 to 5 six-sided points, each tipped) at `at`, growing `up`: smooth-shaded, into `st`.
static func crystal(st: SurfaceTool, at: Vector3, up: Vector3, size: float, col: Color, seed_i: int) -> void:
	up = up.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.y) > 0.5 else Vector3.UP).normalized()
	var fwd := up.cross(side).normalized()
	var count := 3 + posmod(seed_i, 3)
	for k in count:
		var ang := TAU * (float(k) / count) + float(seed_i) * 0.7
		var lean := 0.0 if k == 0 else 0.45 + 0.1 * float(k % 2)
		var dir := (up + (side * cos(ang) + fwd * sin(ang)) * lean).normalized()
		var s2 := dir.cross(fwd if absf(dir.dot(fwd)) < 0.9 else side).normalized()
		var f2 := dir.cross(s2).normalized()
		var r := size * (0.2 if k == 0 else 0.13) * (1.0 + 0.15 * sin(float(seed_i + k)))
		var h := size * (1.0 if k == 0 else 0.62 + 0.1 * float(k % 3))
		var base := at + (side * cos(ang) + fwd * sin(ang)) * (0.0 if k == 0 else r * 0.9)
		var tip := base + dir * h
		var shoulder := base + dir * h * 0.74
		var hi_col := col.lightened(0.35)
		for i in 6:
			var a0 := TAU * i / 6.0
			var a1 := TAU * (i + 1) / 6.0
			var o0 := s2 * cos(a0) + f2 * sin(a0)
			var o1 := s2 * cos(a1) + f2 * sin(a1)
			var b0 := base + o0 * r
			var b1 := base + o1 * r
			var m0 := shoulder + o0 * r * 0.92
			var m1 := shoulder + o1 * r * 0.92
			var n0 := (o0 * 0.85 + dir * 0.15).normalized()  # (the sides smooth round: soft, not blocky)
			var n1 := (o1 * 0.85 + dir * 0.15).normalized()
			for v: Array in [[b0, n0, col], [m1, n1, hi_col], [b1, n1, col], [b0, n0, col], [m0, n0, hi_col], [m1, n1, hi_col]]:
				st.set_normal(v[1])
				st.set_color(v[2])
				st.add_vertex(v[0])
			var nt := (o0 + o1 + dir * 1.4).normalized()
			for v: Array in [[m0, nt, hi_col], [tip, dir, Color.WHITE.lerp(col, 0.4)], [m1, nt, hi_col]]:
				st.set_normal(v[1])
				st.set_color(v[2])
				st.add_vertex(v[0])


## The glowing crystals' look: their colour, lit, and glowing it softly (a slow pulse, each spot its own).
static func ore_material() -> ShaderMaterial:
	if _ore_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float glow = 1.6;
varying float pulse;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pulse = 0.75 + 0.25 * sin(TIME * 1.7 + w.x * 0.9 + w.z * 1.3);
}
void fragment() {
	ALBEDO = COLOR.rgb * 0.6;
	EMISSION = COLOR.rgb * glow * pulse;
	ROUGHNESS = 0.15;
	SPECULAR = 0.8;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION += COLOR.rgb * rim * 0.8;
}
"""
		_ore_mat = ShaderMaterial.new()
		_ore_mat.shader = sh
	return _ore_mat


static var _ore_mat: ShaderMaterial = null


func _ores() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := 0
	for o: Array in _ore_spots():
		crystal(st, o[0], o[3], float(o[2]), o[1], i)
		i += 1
	var mi := MeshInstance3D.new()
	mi.name = "CaveOres"
	mi.mesh = st.commit()
	mi.material_override = ore_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The room's water: a still sheet near its ceiling, seen from under it (a look only: swimming reads water_y).
func _water_mesh() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "CaveWater"
	var q := PlaneMesh.new()
	q.size = Vector2(ROOM.x, ROOM.z)
	mi.mesh = q
	mi.position = Vector3(origin.x, water_y, origin.z)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var tint: Color = (look[1] as Color).lerp(Color(0.1, 0.35, 0.55), 0.6)
	tint.a = 0.35
	mat.albedo_color = tint
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## The mouth, in the pond's wall: a dark hollow in a ring of glowing stones, crystals sprouting round it.
func _mouth_mesh() -> Node3D:
	var root := Node3D.new()
	root.name = "CaveMouth"
	var out := out_dir()
	var right := Vector3.UP.cross(out).normalized()
	var face := mouth + out * 0.04
	var hole := SurfaceTool.new()
	hole.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dark: Color = (look[0] as Color).darkened(0.8)
	var rim_glow: Color = look[1]
	var segs := 12
	for i in segs:  # (a half-ellipse: flat along the floor, round over the top)
		var a0 := PI * i / segs
		var a1 := PI * (i + 1) / segs
		var p0 := face + right * cos(a0) * MOUTH_W * 0.5 + Vector3.UP * sin(a0) * MOUTH_H
		var p1 := face + right * cos(a1) * MOUTH_W * 0.5 + Vector3.UP * sin(a1) * MOUTH_H
		_tri(hole, face, p0, p1, out, dark, dark.lerp(rim_glow, 0.25), dark.lerp(rim_glow, 0.25))
	hole.generate_normals()
	var hm := MeshInstance3D.new()
	hm.mesh = hole.commit()
	var hmat := StandardMaterial3D.new()
	hmat.vertex_color_use_as_albedo = true
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hm.material_override = hmat
	root.add_child(hm)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:  # (the ring of stones, glowing, and crystals at its feet)
		var a := PI * i / 8.0
		var p := face + right * cos(a) * MOUTH_W * 0.56 + Vector3.UP * sin(a) * MOUTH_H * 1.08
		crystal(st, p, out + Vector3(cos(a), sin(a), 0.0) * 0.4 if i % 2 == 0 else out, 0.32, look[1 + i % 2], i + 20)
	crystal(st, face + right * MOUTH_W * 0.75, Vector3.UP + out * 0.3, 0.7, look[1], 31)
	crystal(st, face - right * MOUTH_W * 0.7, Vector3.UP + out * 0.2 - right * 0.2, 0.55, look[2], 32)
	var cm := MeshInstance3D.new()
	cm.mesh = st.commit()
	cm.material_override = ore_material()
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cm)
	return root


## The cave's sound (presentation): water dripping and low bubbling, near the mouth and down in the room, for
## whoever's there - a little cue at the pond's floor that something's down there.
class CaveSound extends Node:
	var cave: MapCave
	var _t := 0.8
	var _n := 0

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		_n += 1
		_t = 0.9 + 0.6 * absf(sin(float(_n) * 1.93)) + (1.2 if _n % 3 == 0 else 0.0)
		var world: Node = get_parent().get_parent() if get_parent() != null else null
		if world == null or not ("players" in world):
			return
		for p: MapPlayer in world.get("players"):
			if not is_instance_valid(p) or p.out:
				continue
			var at := p.global_position
			if cave.contains(at):
				var spot: Array = cave._ore_spots()[_n % cave._ore_spots().size()]
				Sfx.play(&"bubble", spot[0], 0.5 + 0.15 * float(_n % 3), true, -10.0)
				if _n % 2 == 0:
					Sfx.play(&"lens_tick", spot[0], 1.6 + 0.2 * float(_n % 4), true, -16.0)  # (a drip)
				return
			if at.distance_to(cave.mouth) < 7.0:
				Sfx.play(&"bubble", cave.mouth + Vector3.UP * 0.5, 0.6 + 0.1 * float(_n % 3), true, -12.0)
				return
