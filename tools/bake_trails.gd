extends Node
## Plans every island's trails ahead (MapTrails.routes) into assets/gen/trails.json, so the game never has to: planning one
## takes a third of a second. Run it after changing an island's places, paths or ground (map_test says when it's needed):
## tools/export_beta.py runs it, or:
##     godot --headless --path . res://tools/bake_trails.tscn


func _ready() -> void:
	Session.persist = false
	var out := {}
	for f: String in DirAccess.get_files_at("res://maps"):
		if not f.ends_with(".json"):
			continue
		var m := MapData.load_file("res://maps/" + f)
		if m == null or not m.has_relief():
			continue
		var t0 := Time.get_ticks_msec()
		var lines: Array = MapTrails._plan(m)
		var t1 := Time.get_ticks_msec()
		var rows := []
		for ln: Array in lines:
			var flat := []
			for p: Vector2 in ln[0]:
				flat.append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
			rows.append([str(ln[1].id), str(ln[2].id), flat])
		out["res://maps/" + f] = {"key": str(MapTrails.key_of(m)), "lines": rows}
		var haze: Node = MapTrails.build(m, func(_n: Dictionary) -> bool: return true)
		print("%s: %d trails, planned in %d ms, painted in %d ms" % [f, rows.size(), t1 - t0, Time.get_ticks_msec() - t1])
		if haze != null:
			haze.free()
	var fa := FileAccess.open("res://assets/gen/trails.json", FileAccess.WRITE)
	fa.store_string(JSON.stringify(out))
	fa.close()
	get_tree().quit()
