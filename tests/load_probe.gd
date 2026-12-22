extends Node
## Where an island's first load goes (headless): godot --headless --path . res://tests/load_probe.tscn
func _ready() -> void:
	Session.persist = false
	var m := MapData.load_file("res://maps/world_1.json")
	var lap := func(what: String, f: Callable) -> void:
		var t := Time.get_ticks_usec()
		f.call()
		print("LOAD %-28s %7.1f ms" % [what, (Time.get_ticks_usec() - t) / 1000.0])
	lap.call("refresh_shape", func() -> void: m.refresh_shape())
	lap.call("corners, all", func() -> void:
		for z in m.depth:
			for x in m.width:
				m.corners(x, z))
	var area := Rect2i(0, 0, m.width, m.depth)
	lap.call("smooth normals", func() -> void: MapBuilder._smooth_normals(m, area.grow(1)))
	var layers := MapBuilder.blend_layers(m)
	lap.call("blend weights x6", func() -> void:
		for z in m.depth:
			for x in m.width:
				for i in 6:
					MapBuilder._blend_weights(m, layers, x, z))
	lap.call("ao field", func() -> void: MapBuilder._ao_field(m, area))
	lap.call("terrain, whole", func() -> void: MapBuilder.terrain(m, true, Rect2i(), true, true))
	lap.call("shores", func() -> void: MapShores.build(m, MapBuilder._chunk_sea[2]))
	var os: Array = []
	lap.call("other islands: read", func() -> void:
		for p: String in MapScreen.LAYOUT:
			os.append(MapScreen._island(p)))
	lap.call("other islands: silhouettes", func() -> void:
		for o in os:
			MapBuilder.silhouette(o, 3))
	get_tree().quit()
