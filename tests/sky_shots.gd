extends Node3D

## Every skybox (SkyBoxes), photographed: not a test suite - it needs a real window (the shader only
## compiles and draws with a renderer).
##   godot --path . res://tests/sky_shots.tscn -- --out=<folder> [--map]
## --map: over Sunny Meadows' map, from the camera's lowest tilt, instead of an empty sky.

var out_dir := "user://sky_shots"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(960, 540)
	var with_map := OS.get_cmdline_user_args().has("--map")
	var cam := Camera3D.new()
	cam.fov = 34.0 if with_map else 62.0
	add_child(cam)
	cam.make_current()
	var land: Node3D = null
	if with_map:
		land = Node3D.new()
		add_child(land)
		var m := MapData.new()
		m.load_dict(Content.json("res://maps/world_1.json"))
		MapBuilder.build(land, m, {"collide": false})
		var at := Vector3(m.width * MapData.CELL * 0.5, 0.0, m.depth * MapData.CELL * 0.75)
		cam.global_position = at + Vector3(0, sin(deg_to_rad(6.0)), cos(deg_to_rad(6.0))) * 30.0
		cam.look_at(at + Vector3(0, 0.5, 0))
	else:
		cam.rotation = Vector3(deg_to_rad(14.0), 0.0, 0.0)
	var env_nodes: Array[Node] = []
	for e: Array in SkyBoxes.LIST:
		for n in env_nodes:
			n.queue_free()
		env_nodes = MapBuilder.environment("meadow", str(e[0]))
		for n in env_nodes:
			add_child(n)
		for i in 40:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s%s.png" % [out_dir, "map_" if with_map else "", str(e[0])])
		print("SKYSHOT ", e[0])
	get_tree().quit()
