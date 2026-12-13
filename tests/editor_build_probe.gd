extends Node

## How heavy the World Editor's 3D view is (not a suite; run on its own, headless):
##   godot --headless --path . res://tests/editor_build_probe.tscn
## Each island: how long MapBuilder.build takes (what every edit used to redo) and what it makes (meshes,
## lights, grass blades) - the drawing itself can't be timed headless.

const MAPS := ["world_1", "world_2", "world_3", "pirate_cove", "wild_west"]


func _count(n: Node, out: Dictionary) -> void:
	if n is MeshInstance3D:
		out.meshes = int(out.get("meshes", 0)) + 1
	elif n is MultiMeshInstance3D:
		var mm := (n as MultiMeshInstance3D).multimesh
		out.multi = int(out.get("multi", 0)) + (mm.instance_count if mm != null else 0)
	elif n is Light3D:
		out.lights = int(out.get("lights", 0)) + 1
	elif n is Sprite3D or n is Label3D:
		out.sprites = int(out.get("sprites", 0)) + 1
	out.nodes = int(out.get("nodes", 0)) + 1
	for c in n.get_children():
		_count(c, out)


func _ready() -> void:
	for name_ in MAPS:
		var m := MapData.load_file("res://maps/%s.json" % name_)
		if m == null:
			continue
		var steps := {}
		var root := Node3D.new()
		add_child(root)
		var t0 := Time.get_ticks_usec()
		var t := MapBuilder.terrain(m, false)
		steps.terrain = Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		var g := MapBuilder.grass(m)
		steps.grass = Time.get_ticks_usec() - t0
		if t.mesh != null:
			t.mesh.free()
		if g != null:
			g.free()
		t0 = Time.get_ticks_usec()
		MapBuilder.build(root, m, {"collide": false})
		var whole := Time.get_ticks_usec() - t0
		var c := {}
		_count(root, c)
		print("%-12s %dx%d  build %4d ms (terrain %d, grass %d)  %s" % [name_, m.width, m.depth, whole / 1000,
			steps.terrain / 1000, steps.grass / 1000, str(c)])
		root.free()
		root = Node3D.new()
		add_child(root)
		t0 = Time.get_ticks_usec()
		MapBuilder.build(root, m, {"collide": false, "chunked": true})
		var ed := Time.get_ticks_usec() - t0
		var c2 := {}
		_count(root, c2)
		t0 = Time.get_ticks_usec()
		var cx := m.width / 2 / MapBuilder.GRASS_CHUNK
		var cz := m.depth / 2 / MapBuilder.GRASS_CHUNK
		for dz in 2:
			for dx in 2:  # (a brush stroke's patch: about four chunks)
				MapBuilder.terrain_chunk(m, cx + dx, cz + dz).free()
				var gr := MapBuilder.grass(m, Rect2i((cx + dx) * MapBuilder.GRASS_CHUNK, (cz + dz) * MapBuilder.GRASS_CHUNK,
					MapBuilder.GRASS_CHUNK, MapBuilder.GRASS_CHUNK))
				if gr != null:
					gr.free()
		var patch := Time.get_ticks_usec() - t0
		print("    editor build %4d ms  %s   a 4-chunk patch %d ms" % [ed / 1000, str(c2), patch / 1000])
		root.free()
	get_tree().quit()
