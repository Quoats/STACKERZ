class_name LooseMerge
extends Node3D
## The island's loose props (MapCarry's) drawn while they still lie where they grew: merged, one mesh a region
## (MapBuilder.MERGE_REGION), as the still props are. Hundreds lie about an island, each a handful of little meshes,
## and each of those drawn again for every shadow split: in a browser they were half the island's draw calls. The first
## time one is disturbed (lifted, knocked, bounced, put somewhere else) its own model shows again and its region's mesh
## is made again without it. Presentation only: the sim never looks at any of this.

var _pieces := {}   # a prop's node -> [region, its merged parts (hidden), its triangles: indices into its region's vertices]
var _regions := {}  # Vector2i -> [the region's MeshInstance3D, the props' nodes in it, its vertex arrays (never change)]


## Merges what it can of each prop under `root` (the LooseProps node; parts the still props' merge would skip - a
## texture, a glow, see-through - stay as they are). Null if there's too little to bother.
static func build(root: Node3D, holds: Array[Node3D]) -> LooseMerge:
	var lm := LooseMerge.new()
	lm.name = "LooseMerge"
	for hold in holds:
		var parts: Array[MeshInstance3D] = []
		var region := Vector2i(floori(hold.position.x / MapBuilder.MERGE_REGION), floori(hold.position.z / MapBuilder.MERGE_REGION))
		if not lm._regions.has(region):
			lm._regions[region] = [null, [], [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]]
		var vs: Array = lm._regions[region][2]
		var into: Array = [vs[0], vs[1], vs[2], PackedInt32Array()]  # (its own triangles, into the region's vertices)
		vs.fill(null)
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
				MapBuilder.bake_surface(into, mi.mesh, surf, t, mat)
			parts.append(mi)
		vs[0] = into[0]
		vs[1] = into[1]
		vs[2] = into[2]
		var tris: PackedInt32Array = into[3]
		if parts.is_empty() or tris.is_empty():
			continue
		for mi in parts:
			mi.visible = false
		lm._pieces[hold] = [region, parts, tris]
		(lm._regions[region][1] as Array).append(hold)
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
