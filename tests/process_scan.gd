extends PerfProbe

## Scratch: which scripts' _process cost the most on an island (each called by hand, headless).

func _ready() -> void:
	if name != "ScanRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "ScanRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	for exp_on in [false, true]:
		Session.settings["experimental"] = exp_on
		_roster(4)
		Session.map_taken.clear()
		Session.map_powers = {}
		Session.map_path = "res://maps/world_1.json"
		Session.map_return = {}
		get_tree().change_scene_to_file("res://scenes/map.tscn")
		await get_tree().process_frame
		await get_tree().process_frame
		for i in 60:
			await get_tree().physics_frame
		var root: Node = get_tree().current_scene
		var meshes := {}
		_count_meshes(root, "", meshes)
		var mk := meshes.keys()
		mk.sort_custom(func(a, b) -> bool: return meshes[a] > meshes[b])
		var ml := "MESHES experimental=%s:" % str(exp_on)
		for k in mk.slice(0, 15):
			ml += "\n  %-40s %d" % [k, meshes[k]]
		print(ml)
		var cost := {}
		var count := {}
		var nodes: Array[Node] = []
		_collect(root, nodes)
		for nd in nodes:
			var key := str(nd.get_script().resource_path.get_file()) if nd.get_script() != null else nd.get_class()
			var t0 := Time.get_ticks_usec()
			for k in 30:
				nd._process(1.0 / 60.0)
			cost[key] = float(cost.get(key, 0.0)) + (Time.get_ticks_usec() - t0) / 30.0
			count[key] = int(count.get(key, 0)) + 1
		var keys := cost.keys()
		keys.sort_custom(func(a, b) -> bool: return cost[a] > cost[b])
		var line := "SCAN experimental=%s:" % str(exp_on)
		var total := 0.0
		for k in keys:
			total += float(cost[k])
		for k in keys.slice(0, 18):
			line += "\n  %-28s x%-4d %.3f ms" % [k, count[k], float(cost[k]) / 1000.0]
		print(line, "\n  total %.2f ms" % (total / 1000.0))
		root.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _collect(n: Node, out: Array[Node]) -> void:
	if n.get_script() != null and n.has_method(&"_process") and n.is_processing():
		out.append(n)
	for c in n.get_children():
		_collect(c, out)


## Visible MeshInstance3Ds by the nearest named owner under the scene (its script, or its node name).
func _count_meshes(n: Node, owner_key: String, out: Dictionary) -> void:
	var key := owner_key
	if n.get_script() != null:
		key = str(n.get_script().resource_path.get_file())
	elif owner_key == "" or n.get_parent() == get_tree().current_scene:
		key = String(n.name).left(24)
	if n is MeshInstance3D and (n as MeshInstance3D).is_visible_in_tree():
		out[key] = int(out.get(key, 0)) + 1
	for c in n.get_children():
		_count_meshes(c, key, out)
