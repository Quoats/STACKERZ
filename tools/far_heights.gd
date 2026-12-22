extends Node

## Works out the far islands' heights ahead (MapBuilder.silhouette reads them). Run by tools/export_beta.py, or:
##   godot --headless --path . res://tools/far_heights.tscn


func _ready() -> void:
	Session.persist = false
	var out := {}
	for p: String in MapScreen.LAYOUT:
		var m := MapData.load_file(p)
		if m == null:
			continue
		var w := m.width / 3 + 1
		var d := m.depth / 3 + 1
		var hs := PackedFloat32Array()
		for gz in d:
			for gx in w:
				hs.append(MapBuilder.far_height(m, Vector2i(mini(gx * 3, m.width - 1), mini(gz * 3, m.depth - 1))))
		var raw := hs.to_byte_array()
		out[p] = {"key": str(MapBuilder.far_key(m)), "size": raw.size(),
			"hs": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE))}
	var f := FileAccess.open(MapBuilder.FAR_FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("far heights: %d islands" % out.size())
	get_tree().quit()
