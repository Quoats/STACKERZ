class_name MapBlocks extends RefCounted

## The blocks of a party game's 3D arena, stacked as the 2D level's tiles are (tools/make_3d_modes.py turns
## each 2D level into its 3D one: two tiles across a cell, a tile high a tile, the depth added). The island
## ground is one height a cell; these are what's above it, in layers:
##   solid    a block of the level's ground ("#"): stand on it, slide down its sides, bump its underside
##   ledge    a one-way platform ("="): jump up through it from below, land on it from above
##   crumble  ("X") each cell gives way CRUMBLE_TIME after anyone stands on it, at any speed, and is gone
##            for good (as Level.tick_crumble)
##   bounce   ("N") throws whoever lands on it up, higher with Jump held
##   glass    unseen walls: the arena's front and back (a 2D level has no way out there either)
## Each is a rect of cells (x, z, w, d) from y0 to y1 (world units). Simulation: the crumbling is plain
## values, the same on every machine on the same tick.
##
## The players don't touch any of it through the physics: MapCollide moves them by plain sums against these
## blocks and the arena's floor (boxes_in). Balls and the like still use the bodies.

const TILE := 64.0 * MapPlayer.MAP_SCALE   # a 2D tile in world units: a block's height
const CRUMBLE_TIME := 0.45                  # (Level.CRUMBLE_TIME)
const FALL := 7.0                           # a crumbled block drops away this fast (presentation)
const SINK := 1.0                           # a block on the ground: its body this far on down into it
const TILE_OF := {"solid": "ground_0", "ledge": "ledge_M", "crumble": "crumble_0", "bounce": "bounce"}

var map: Node
var grace := 0.0                    # crumble: nothing gives way this long from the start (everyone's still reading the rules)
var age := 0.0
var rects: Array[Dictionary] = []   # {x, z, w, d, y0, y1, kind, body, cells (crumble: per cell)}
var _mats: Dictionary = {}
var floor_body: StaticBody3D = null  # the arena's ground as bodies (for balls and the like; _build_floor)
var _floor_boxes: Array = []         # the same as [x0, y0, z0, x1, y1, z1], for the players (MapCollide)


func _init(p_map: Node, list: Array) -> void:
	map = p_map
	for r: Variant in list:
		if not r is Array or (r as Array).size() < 7:
			continue
		var a: Array = r
		rects.append({"x": int(a[0]), "z": int(a[1]), "w": maxi(int(a[2]), 1), "d": maxi(int(a[3]), 1),
			"y0": float(a[4]), "y1": float(a[5]), "kind": str(a[6])})
	for i in rects.size():
		_build(i)
	_build_floor()


## The arena's ground as plain boxes, the fewest that cover it: the players stand on these (move), not on
## the island terrain's mesh.
func _build_floor() -> void:
	var md: MapData = map.map
	floor_body = StaticBody3D.new()
	floor_body.name = "ArenaFloor"
	floor_body.set_meta(&"blocks", true)
	map.add_child(floor_body)
	if md.has_relief():  # (an open arena: its players walk the terrain itself, hills and all - MapCollide)
		return
	var open: Array = []  # [x0, x1, height, z0, z1]: the boxes so far, grown down the rows while they match
	for z in md.depth:
		var row: Array = []
		var x := 0
		while x < md.width:
			var h := md.floor_height(x, z) if md.has_land(x, z) else 0
			if h <= 0:
				x += 1
				continue
			var e := x
			while e + 1 < md.width and md.has_land(e + 1, z) and md.floor_height(e + 1, z) == h:
				e += 1
			row.append([x, e, h])
			x = e + 1
		for run: Array in row:
			var grown := false
			for o: Array in open:
				if o[0] == run[0] and o[1] == run[1] and o[2] == run[2] and o[4] == z - 1:
					o[4] = z
					grown = true
					break
			if not grown:
				open.append([run[0], run[1], run[2], z, z])
	for o: Array in open:
		var top := float(o[2]) * MapData.STEP
		var lo := Vector3(float(o[0]) * MapData.CELL, top - 8.0, float(o[3]) * MapData.CELL)  # (deep: a pit's sides all the way down)
		var hi := Vector3(float(o[1] + 1) * MapData.CELL, top, float(o[4] + 1) * MapData.CELL)
		MapBuilder.box_collider(floor_body, (lo + hi) * 0.5, hi - lo)
		_floor_boxes.append([lo.x, lo.y, lo.z, hi.x, hi.y, hi.z])


func _material(kind: String, cracked := false) -> StandardMaterial3D:
	var key := kind + ("+" if cracked else "")
	if _mats.has(key):
		return _mats[key]
	var mat := StandardMaterial3D.new()
	var theme := str((map.map as MapData).theme)
	var tile := "crumble_1" if cracked else str(TILE_OF.get(kind, "ground_0"))
	var tex: Texture2D = Art.tile_texture(theme, tile)
	if tex is AtlasTexture:  # (a 3D material draws an atlas piece's whole sheet: the tile on its own)
		var img := tex.get_image()
		if kind == "ledge":  # (a 2D ledge is a plank along the tile's top: that, filling the face)
			img = _opaque_band(img)
		tex = ImageTexture.create_from_image(img)
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR  # (a ledge's tile is see-through round its plank)
	mat.uv1_triplanar = true  # (the 2D tile once a cell, whatever the block's size)
	mat.uv1_scale = Vector3(1.0 / MapData.CELL, 1.0 / TILE, 1.0 / MapData.CELL)
	_mats[key] = mat
	return mat


## The rows of `img` that are mostly solid (a ledge tile's plank), stretched back to a square.
static func _opaque_band(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var first := -1
	var last := -1
	for y in img.get_height():
		var solid := 0
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				solid += 1
		if solid > w / 2:
			if first < 0:
				first = y
			last = y
	if first < 0:
		return img
	var band := img.get_region(Rect2i(0, first, w, last - first + 1))
	band.resize(w, w, Image.INTERPOLATE_NEAREST)
	return band


func _build(i: int) -> void:
	var r: Dictionary = rects[i]
	var kind := str(r.kind)
	var h := float(r.y1) - float(r.y0)
	if kind == "crumble":  # (a body a cell: each gives way on its own)
		# Drawn as one MultiMesh a rect while whole (a phone draws a 4-floor Crumble in a few calls, not
		# a thousand); a cell gets a mesh of its own once it cracks (_lift), to shake and fall.
		r.cells = {}
		var bm := BoxMesh.new()
		bm.size = Vector3(MapData.CELL * 0.98, h * 0.98, MapData.CELL * 0.98)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bm
		mm.instance_count = int(r.w) * int(r.d)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _material(kind)
		map.add_child(mmi)
		r.mm = mmi
		var idx := 0
		for z in range(int(r.z), int(r.z) + int(r.d)):
			for x in range(int(r.x), int(r.x) + int(r.w)):
				var body := StaticBody3D.new()
				body.set_meta(&"blocks", true)
				map.add_child(body)
				var at := Vector3((x + 0.5) * MapData.CELL, float(r.y0) + h * 0.5, (z + 0.5) * MapData.CELL)
				MapBuilder.box_collider(body, at, Vector3(MapData.CELL, h, MapData.CELL))
				mm.set_instance_transform(idx, Transform3D(Basis(), at))
				r.cells[Vector2i(x, z)] = {"body": body, "mesh": null, "mm": mm, "idx": idx, "home": at, "t": -1.0, "gone": false}
				idx += 1
		return
	var body := StaticBody3D.new()
	body.name = "Block%d" % i
	body.set_meta(&"blocks", true)
	map.add_child(body)
	var size := Vector3(int(r.w) * MapData.CELL, h, int(r.d) * MapData.CELL)
	var centre := Vector3((int(r.x) + int(r.w) * 0.5) * MapData.CELL, float(r.y0) + h * 0.5, (int(r.z) + int(r.d) * 0.5) * MapData.CELL)
	# A block standing on the ground reaches on down into it, for its body: no edge where its side meets
	# the floor for a foot to catch on (the browser build and the download can round that one apart).
	var sink := SINK if kind != "glass" and kind != "ledge" and _on_ground(r) else 0.0
	MapBuilder.box_collider(body, centre - Vector3(0, sink * 0.5, 0), size + Vector3(0, sink, 0))
	r.body = body
	if kind == "glass":
		return  # (an arena's front and back: walls you can't go through, and can see through)
	var mi := _box(size, _material(kind))
	mi.position = centre
	body.add_child(mi)
	r.body = body


## Every cell under the rect is ground whose top is the rect's bottom.
func _on_ground(r: Dictionary) -> bool:
	var md: MapData = map.map
	for z in range(int(r.z), int(r.z) + int(r.d)):
		for x in range(int(r.x), int(r.x) + int(r.w)):
			if not md.in_bounds(x, z) or absf(md.floor_height(x, z) * MapData.STEP - float(r.y0)) > 0.01:
				return false
	return true


## The arena's blocks and floor touching the given bounds, for MapCollide: [x0, y0, z0, x1, y1, z1, kind]
## (kind 1: a one-way ledge, else 0). A crumbled cell isn't there; a removed rect neither.
func boxes_in(out: Array, lx: float, ly: float, lz: float, hx: float, hy: float, hz: float) -> void:
	for r in rects:
		var kind := str(r.kind)
		if kind == "removed" or float(r.y1) < ly or float(r.y0) > hy:
			continue
		if kind == "crumble":
			for key: Vector2i in r.cells:
				if not bool((r.cells[key] as Dictionary).gone):
					_add_box(out, [key.x * MapData.CELL, float(r.y0), key.y * MapData.CELL, (key.x + 1) * MapData.CELL,
						float(r.y1), (key.y + 1) * MapData.CELL, 0], lx, lz, hx, hz)
			continue
		_add_box(out, [int(r.x) * MapData.CELL, float(r.y0), int(r.z) * MapData.CELL, (int(r.x) + int(r.w)) * MapData.CELL,
			float(r.y1), (int(r.z) + int(r.d)) * MapData.CELL, 1 if kind == "ledge" else 0], lx, lz, hx, hz)
	for f: Array in _floor_boxes:
		if float(f[4]) >= ly and float(f[1]) <= hy:
			_add_box(out, [f[0], f[1], f[2], f[3], f[4], f[5], 0], lx, lz, hx, hz)


static func _add_box(out: Array, b: Array, lx: float, lz: float, hx: float, hz: float) -> void:
	if float(b[3]) >= lx and float(b[0]) <= hx and float(b[5]) >= lz and float(b[2]) <= hz:
		out.append(b)


func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	return mi


## The rect's footprint holds `at` (x / z, `pad` wider all round).
func covers(i: int, at: Vector3, pad := 0.0) -> bool:
	var r: Dictionary = rects[i]
	var x0 := int(r.x) * MapData.CELL - pad
	var z0 := int(r.z) * MapData.CELL - pad
	return at.x >= x0 and at.x <= x0 + int(r.w) * MapData.CELL + pad * 2.0 and at.z >= z0 and at.z <= z0 + int(r.d) * MapData.CELL + pad * 2.0


## Is rect `i` still there under `at` (a crumbled cell isn't)?
func solid_at(i: int, at: Vector3) -> bool:
	var r: Dictionary = rects[i]
	if str(r.kind) != "crumble":
		return true
	var c: Dictionary = (r.cells as Dictionary).get((map.map as MapData).cell_of(at), {})
	return not c.is_empty() and not bool(c.gone)


## The block whose top `p` stands on (-1: none, the island's ground or the air).
func under(p: MapPlayer) -> int:
	if not p.grounded():
		return -1
	var feet := p.global_position.y - MapPlayer.FEET
	for i in rects.size():
		if absf(feet - float(rects[i].y1)) < 0.3 and covers(i, p.global_position, 0.25) and solid_at(i, p.global_position):
			return i
	return -1


## The highest floor at or below `at` (a block's top or the island's ground), -INF over nothing.
func floor_y(at: Vector3) -> float:
	var md: MapData = map.map
	var c := md.cell_of(at)
	var best := md.cell_top(c).y if md.has_land(c.x, c.y) else -INF
	for i in rects.size():
		var top := float(rects[i].y1)
		if top <= at.y + 0.2 and top > best and covers(i, at) and solid_at(i, at):
			best = top
	return best


func tick(dt: float) -> void:
	age += dt
	for i in rects.size():
		var r: Dictionary = rects[i]
		match str(r.kind):
			"crumble":
				_tick_crumble(r, dt)
			"bounce":
				for p: MapPlayer in map.players:
					if under(p) == i and p.velocity.y <= 0.05:
						Achievements.add("bounces")
						p.bounce(MapGrounds.BOUNCE_HELD if p.input.is_held(InputFrame.JUMP) else MapGrounds.BOUNCE)
						Sfx.play(&"spring", p.global_position)


func _tick_crumble(r: Dictionary, dt: float) -> void:
	var cells: Dictionary = r.cells
	var md: MapData = map.map
	for p: MapPlayer in map.players:  # (both edges of the feet, as in 2D: at any speed it's touched)
		if p.out or p.bubble or not p.grounded() or age < grace:
			continue
		var feet := p.global_position.y - MapPlayer.FEET
		if absf(feet - float(r.y1)) > 0.3:
			continue
		for off in [Vector3(-0.28, 0, -0.28), Vector3(0.28, 0, 0.28), Vector3(0.28, 0, -0.28), Vector3(-0.28, 0, 0.28)]:
			var c: Dictionary = cells.get(md.cell_of(p.global_position + off), {})
			if not c.is_empty() and float(c.t) < 0.0 and not bool(c.gone):
				c.t = 0.0
				_lift(c)
	for key: Vector2i in cells:
		var c: Dictionary = cells[key]
		if bool(c.gone):
			c.t = float(c.t) + dt
			var mi: MeshInstance3D = c.mesh
			if mi.visible:
				mi.position = (c.home as Vector3) + Vector3.DOWN * FALL * minf(float(c.t), 1.0) * minf(float(c.t), 1.0)
				mi.visible = float(c.t) < 1.0
			continue
		if float(c.t) < 0.0:
			continue
		c.t = float(c.t) + dt
		var mi: MeshInstance3D = c.mesh
		mi.position = (c.home as Vector3) + Vector3(0.05 if int(float(c.t) * 30.0) % 2 == 0 else -0.05, 0, 0)
		if float(c.t) >= CRUMBLE_TIME:
			c.gone = true
			c.t = 0.0
			var body: StaticBody3D = c.body
			body.process_mode = Node.PROCESS_MODE_DISABLED
			for s in body.get_children():
				if s is CollisionShape3D:
					(s as CollisionShape3D).disabled = true
			Sfx.play(&"crumble", c.home)


## Crumble cells not cracking yet (Crumble Tumble cracks some on its own).
func intact() -> Array:
	var out := []
	for r in rects:
		if str(r.kind) == "crumble":
			for key: Vector2i in r.cells:
				var c: Dictionary = r.cells[key]
				if float(c.t) < 0.0 and not bool(c.gone):
					out.append(c)
	return out


func crack(c: Dictionary) -> void:
	if float(c.t) < 0.0 and not bool(c.gone):
		c.t = 0.0
		_lift(c)


## A crumble cell out of its rect's MultiMesh into a mesh of its own, cracked (presentation only).
func _lift(c: Dictionary) -> void:
	if c.mesh != null:
		return
	var mm: MultiMesh = c.mm
	mm.set_instance_transform(int(c.idx), Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -1000, 0)))
	var mi := MeshInstance3D.new()
	mi.mesh = mm.mesh
	mi.material_override = _material("crumble", true)
	mi.position = c.home
	(c.body as Node).add_child(mi)
	c.mesh = mi


## Adds a rect after the start (the endless lava tower's new ledges); returns its index.
func add(x: int, z: int, w: int, d: int, y0: float, y1: float, kind: String) -> int:
	rects.append({"x": x, "z": z, "w": w, "d": d, "y0": y0, "y1": y1, "kind": kind})
	_build(rects.size() - 1)
	return rects.size() - 1


## Takes rect `i` away for good (far under the lava): kept in the list (indices stay), gone from the world.
func remove(i: int) -> void:
	var r: Dictionary = rects[i]
	if str(r.kind) == "crumble":
		if r.has("mm") and is_instance_valid(r.mm):
			(r.mm as Node).queue_free()
		for key: Vector2i in r.cells:
			var c: Dictionary = r.cells[key]
			if is_instance_valid(c.body):
				(c.body as Node).queue_free()
			c.gone = true
	elif r.has("body") and is_instance_valid(r.body):
		(r.body as Node).queue_free()
	r.kind = "removed"
	r.y1 = -1000.0
	r.y0 = -1001.0


func state_values() -> PackedFloat64Array:
	var out := PackedFloat64Array([rects.size()])
	for r in rects:
		if str(r.kind) == "crumble":
			for key: Vector2i in r.cells:
				var c: Dictionary = r.cells[key]
				if float(c.t) >= 0.0 or bool(c.gone):
					out.append_array(PackedFloat64Array([key.x, key.y, float(c.t), int(c.gone)]))
	return out
