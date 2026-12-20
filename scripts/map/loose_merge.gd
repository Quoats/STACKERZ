class_name LooseMerge
extends Node3D
## The island's loose props (MapCarry's) drawn while they still lie where they grew: merged, one mesh a region
## (MapBuilder.MERGE_REGION), as the still props are. Hundreds lie about an island, each a handful of little meshes,
## and each of those drawn again for every shadow split: in a browser they were half the island's draw calls. The first
## time one is disturbed (lifted, knocked, bounced, put somewhere else) its own model shows again and its region's mesh
## is made again without it. Presentation only: the sim never looks at any of this.

var _pieces := {}   # a prop's node -> [region, its merged parts (hidden), its triangles: indices into its region's vertices]
var _regions := {}  # Vector2i -> [the region's MeshInstance3D, the props' nodes in it, its vertex arrays (never change)]
static var _baked := {}  # merges made this session, by what they're made of: an island visited again, again at once


## Merges what it can of each prop under `root` (the LooseProps node; parts the still props' merge would skip - a
## texture, a glow, see-through - stay as they are). Null if there's too little to bother.
static func build(root: Node3D, holds: Array[Node3D]) -> LooseMerge:
	var lm := LooseMerge.new()
	lm.name = "LooseMerge"
	# (first what each prop's merge is made of, then - unless an earlier visit this session made the very same: _baked -
	# the baking itself)
	var jobs: Array = []  # per prop: [its region, its parts, [[mesh, surface, transform, material]...]]
	var sig: Array = []
	for hold in holds:
		var parts: Array[MeshInstance3D] = []
		var bakes: Array = []
		var region := Vector2i(floori(hold.position.x / MapBuilder.MERGE_REGION), floori(hold.position.z / MapBuilder.MERGE_REGION))
		sig.append(region)
		for node in hold.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			var mat := mi.material_override as StandardMaterial3D
			if mi.mesh == null or mat == null or mat.albedo_texture != null or mat.emission_enabled or not mi.visible \
					or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mi.get_child_count() > 0:
				continue
			var t := mi.transform  # (into root's space, up through its parents)
			var up := mi.get_parent()
			while up != root and up is Node3D:
				t = (up as Node3D).transform * t
				up = up.get_parent()
			for surf in mi.mesh.get_surface_count():
				if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(surf) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				bakes.append([mi.mesh, surf, t, mat])
				sig.append([MapBuilder._content_key(mi.mesh), surf, t, mat.albedo_color, mat.vertex_color_use_as_albedo])
			parts.append(mi)
		jobs.append([region, parts, bakes])
	var key := hash(sig)
	var made: Array = _baked.get(key, [])  # [region -> its vertex arrays, per prop: its triangles]
	if made.is_empty():
		var verts := {}
		var tris_of: Array = []
		for job: Array in jobs:
			if not verts.has(job[0]):
				verts[job[0]] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
			var vs: Array = verts[job[0]]
			var into: Array = [vs[0], vs[1], vs[2], PackedInt32Array()]  # (its own triangles, into the region's vertices)
			vs.fill(null)
			for b: Array in job[2]:
				MapBuilder.bake_surface(into, b[0], b[1], b[2], b[3])
			vs[0] = into[0]
			vs[1] = into[1]
			vs[2] = into[2]
			tris_of.append(into[3])
		made = [verts, tris_of]
		if _baked.size() >= 8:
			_baked.clear()
		_baked[key] = made
	for i in jobs.size():
		var region: Vector2i = jobs[i][0]
		var parts: Array[MeshInstance3D] = jobs[i][1]
		var tris: PackedInt32Array = made[1][i]
		if not lm._regions.has(region):
			lm._regions[region] = [null, [], made[0][region]]  # (the vertex arrays are only read: shared is fine)
		if parts.is_empty() or tris.is_empty():
			continue
		for mi in parts:
			mi.visible = false
		lm._pieces[holds[i]] = [region, parts, tris]
		(lm._regions[region][1] as Array).append(holds[i])
	if lm._pieces.size() < 2:
		for hold: Node3D in lm._pieces:
			for mi: MeshInstance3D in lm._pieces[hold][1]:
				mi.visible = true
		lm.free()
		return null
	root.add_child(lm)
	var regions := lm._regions.keys()
	regions.sort()
	for region: Vector2i in regions:
		var mi := MeshInstance3D.new()
		mi.name = "MergedLoose_%d_%d" % [region.x, region.y]
		mi.material_override = MapBuilder.see_through()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		lm.add_child(mi)
		lm._regions[region][0] = mi
		lm._remake(region)
	return lm


## Is this prop's model drawn in a merged mesh (not by its own parts)?
func has(hold: Node3D) -> bool:
	return _pieces.has(hold)


## The prop is moving: its own parts drawn again, and its region's mesh without it.
func release(hold: Node3D) -> void:
	var piece: Variant = _pieces.get(hold)
	if piece == null:
		return
	_pieces.erase(hold)
	for mi: MeshInstance3D in piece[1]:
		if is_instance_valid(mi):
			mi.visible = true
	var region: Vector2i = piece[0]
	(_regions[region][1] as Array).erase(hold)
	_remake(region)


func _remake(region: Vector2i) -> void:
	var r: Array = _regions[region]
	var mi: MeshInstance3D = r[0]
	if (r[1] as Array).is_empty():
		mi.mesh = null
		return
	var tris := PackedInt32Array()  # (the props still in it: their triangles; the vertices stay as they are)
	for hold: Node3D in r[1]:
		tris.append_array(_pieces[hold][2])
	var vs: Array = r[2]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs[0]
	arrays[Mesh.ARRAY_NORMAL] = vs[1]
	arrays[Mesh.ARRAY_COLOR] = vs[2]
	arrays[Mesh.ARRAY_INDEX] = tris
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mi.mesh = mesh
