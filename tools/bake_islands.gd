extends Node
## Makes the islands' heavy pieces ahead of time into assets/gen/islands (IslandBake says what and why).
## tools/export_beta.py runs it before every export, an island each side by side, then the props of them all:
##     godot --headless --path . res://tools/bake_islands.tscn -- --map=world_1
##     godot --headless --path . res://tools/bake_islands.tscn -- --props
##     godot --headless --path . res://tools/bake_islands.tscn -- --pictures


func _ready() -> void:
	Session.persist = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			_island(a.get_slice("=", 1))
		elif a == "--props":
			_props()
		elif a == "--pictures":
			var d := pictures_of(MapScreen.LAYOUT.keys())
			print("baked pictures: %d islands, %d KB" % [d.size(), IslandBake.write("pictures", d) / 1024])
	get_tree().quit()


static func _island(id: String) -> void:
	var m := MapData.load_file("res://maps/%s.json" % id)
	if m == null:
		return
	m.ensure_ground()
	IslandBake._asked[id] = true  # (made afresh, never from an older file)
	var made := MapBuilder.terrain(m, true, Rect2i(), true, MapBuilder.SHORES)
	var key: int = MapBuilder.whole_key_of(m, [true, MapBuilder.SHORES])
	var hit: Dictionary = MapBuilder._whole[key]
	var land := MapBuilder.land_regions(made)
	var shore := MapShores.build(m, MapBuilder._chunk_sea[2])
	var job := MapScreen._new_job(m)
	MapScreen._job_rows(job, 1 << 62)
	var size := IslandBake.write(id, {"key": key, "picture": (job.img as Image).get_data(), "field": MapBuilder.blend_bytes(m, MapBuilder.blend_layers(m)), "regions": hit.regions.map(func(r: Array) -> Array: return [r[0], IslandBake.pack(r[1]), r[2]]), "blend": hit.blend != null, "k": hit.k, "v": hit.v,
		"faces": (hit.shape as ConcavePolygonShape3D).get_faces(), "shores": IslandBake.pack(shore.mesh if shore != null else null),
		"banks": MapShores.banks(m)})
	print("baked %s: %d KB" % [id, size / 1024])
	for n: Variant in [land, made.body, shore]:
		if n != null:
			(n as Node).free()


## The islands from above, for the full map: {its file: [what it was made from, the picture]}.
static func pictures_of(paths: Array) -> Dictionary:
	var out := {}
	for p: String in paths:
		var m := MapData.load_file(p)
		if m == null:
			continue
		var job := MapScreen._new_job(m)
		MapScreen._job_rows(job, 1 << 62)
		out[p] = [IslandBake.picture_key(m), (job.img as Image).get_data()]
	return out


func _props() -> void:
	var d := props_of(DirAccess.get_files_at("res://maps"))
	print("baked props: %d shapes and %d doorways, %d KB" % [d.colours.size() + d.meshes.size(), d.doors.size(), IslandBake.write("props", d) / 1024])


static func props_of(maps: PackedStringArray) -> Dictionary:
	IslandBake._asked["props"] = true
	var root := Node3D.new()
	for f: String in maps:
		if not f.ends_with(".json"):
			continue
		var m := MapData.load_file("res://maps/" + f)
		if m == null:
			continue
		for p: Dictionary in m.props + m.entity_props():  # (as MapBuilder.build asks for them)
			var c := m.node_cell(p)
			match str(p.get("type", "")):
				"flower":
					root.add_child(FlowerModels.instance(c))
				"mushroom":
					MapBuilder.mushroom(root, Vector3.ZERO, c)
		for n: Dictionary in m.nodes:  # (its levels' doorways: locked, open, cleared)
			if str(n.get("type", "")) == "level":
				for state in [EntranceModels.LOCKED, EntranceModels.OPEN, EntranceModels.CLEARED]:
					root.add_child(EntranceModels.instance(m.theme, not MapBuilder.has_tiles(str(n.get("level", ""))), bool(n.get("boss", false)), state))
	root.free()
	var d := {"shapes": {}, "colours": {}, "meshes": {}, "doors": {}}
	var keys: Array = FlowerModels._cache.keys()
	keys.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return [a.x, a.z, a.y] < [b.x, b.z, b.y])  # (each shape's colours together)
	for k: Vector3i in keys:
		var a := (FlowerModels._cache[k] as ArrayMesh).surface_get_arrays(0)
		var shape := [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_INDEX]]
		var of := Vector2i(k.x, k.z)
		if not d.shapes.has(of):
			d.shapes[of] = shape
		elif d.shapes[of] != shape:  # (the same in every colour, so kept once: one that isn't is built on the player's machine)
			printerr("baked props: flower %s has its own shape" % k)
			continue
		d.colours[k] = a[Mesh.ARRAY_COLOR]
	for k: String in FlowerModels.meshes:
		d.meshes[k] = IslandBake.pack(FlowerModels.meshes[k])
	for k: String in EntranceModels._cache:
		var e: Array = EntranceModels._cache[k]
		d.doors[k] = [IslandBake.pack(e[0]), IslandBake.pack(e[1]), e[2]]
	return d
