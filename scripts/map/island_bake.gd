class_name IslandBake extends RefCounted

## The islands' heavy pieces made ahead of time: the ground, its collision, the shores, the little props' shapes and the levels'
## doorways.
## Working them out was half of a first visit's wait on a phone, and they come out the same everywhere. Every export
## makes them (tools/bake_islands.gd, from tools/export_beta.py) into `dir`; they aren't kept in git, so a run from the
## project has none and builds everything itself. Each island's file holds the key of what it was made from
## (MapBuilder.whole_key_of): an island that's changed since is built live, as it always was.

static var dir := "res://assets/gen/islands"  # (tests: their own)
static var on := OS.has_feature("template")  # (an exported build: from the project, old ones would hide a change to the building)
static var _asked := {}  # file -> read already


static func _read(file: String) -> Dictionary:
	if not on or _asked.has(file):
		return {}
	_asked[file] = true
	var path := "%s/%s.bin" % [dir, file]
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var size := f.get_32()
	var d: Variant = bytes_to_var(f.get_buffer(f.get_length() - 4).decompress(size, FileAccess.COMPRESSION_ZSTD))
	return d if d is Dictionary else {}


static func write(file: String, d: Dictionary) -> int:
	var path := "%s/%s.bin" % [dir, file]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var raw := var_to_bytes(d)
	var small := raw.compress(FileAccess.COMPRESSION_ZSTD)  # (in one piece: a compressed file's little blocks come out half as big again)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_32(raw.size())
	f.store_buffer(small)
	f.close()
	return small.size() + 4


## A mesh as the engine keeps it (packed: a third the size of its arrays, and nothing to work out reading it).
static func pack(mesh: ArrayMesh) -> Array:
	var out: Array = []
	if mesh != null:
		for s: Dictionary in mesh.get("_surfaces"):
			var d := s.duplicate()
			d.erase("material")
			out.append(d)
	return out


static func unpack(surfaces: Array) -> ArrayMesh:
	if surfaces.is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.set("_surfaces", surfaces)
	return mesh


## `m`'s ground and shores into MapBuilder's and MapShores' own stores, if they were made for this very island. True if so.
static func ground(m: MapData, key: int) -> bool:
	if m.path == "":
		return false
	var d := _read(m.path.get_file().get_basename())
	if d.is_empty() or int(d.key) != key:
		return false
	var mesh := unpack(d.mesh)
	if mesh == null:
		return false
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(d.faces)
	m._kstore = (d.k as Array).duplicate()
	m._vval = d.v
	var blend: ShaderMaterial = null
	if bool(d.blend):
		blend = MapBuilder.terrain_material(m, MapBuilder.blend_layers(m))
		mesh.surface_set_material(mesh.get_surface_count() - 1, blend)
	MapBuilder.keep_whole(key, {"mesh": mesh, "blend": blend, "k": d.k, "v": d.v, "shape": shape})
	MapShores.keep(m, blend == null, unpack(d.shores), d.banks)
	HitchLog.mark("    ground: ready made")
	return true


## The little props' shapes (FlowerModels) and the levels' doorways (EntranceModels), once a run.
static func props() -> void:
	var d := _read("props")
	for part: String in ["flowers", "meshes"]:
		var into: Dictionary = FlowerModels._cache if part == "flowers" else FlowerModels.meshes
		for key: Variant in d.get(part, {}):
			if not into.has(key):
				into[key] = unpack(d[part][key])
	for key: String in d.get("doors", {}):
		if not EntranceModels._cache.has(key):
			var door: Array = d.doors[key]
			EntranceModels._cache[key] = [unpack(door[0]), unpack(door[1]), door[2]]
	if not d.is_empty():
		HitchLog.mark("    props: ready made")
