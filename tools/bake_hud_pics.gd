extends Node

## Paints the HUD's script-drawn pictures (HudArt.all_painted) into assets/hud_pics/, for the game to read ready-made:
##   godot --headless --path . res://tools/bake_hud_pics.tscn
## Run it again after changing how one is painted (sim_test says when they no longer match).


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/hud_pics"))
	var all := HudArt.all_painted()
	for id: String in all:
		var from := Time.get_ticks_msec()
		var img: Image = (all[id] as Callable).call()
		print("%s: %d x %d, painted in %d ms, %s" % [id, img.get_width(), img.get_height(), Time.get_ticks_msec() - from,
			error_string(ResourceSaver.save(img, HudArt.BAKED % id, ResourceSaver.FLAG_COMPRESS))])
	get_tree().quit()
