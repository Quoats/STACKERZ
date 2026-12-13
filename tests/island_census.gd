extends Node

## What an island draws (not one of run_tests' suites):
##   godot --headless --path . res://tests/island_census.tscn -- [--map=res://maps/world_1.json] [--players=1]
## Builds the island as the game does (PC settings, 3D models), then lists every drawn mesh: by the island node it
## hangs under, its count, surfaces (each is a draw call per pass), vertices, materials, and how many of them the
## camera sees from where the player stands (in its frustum and visibility range). Prints CENSUS lines.

var map_path := "res://maps/world_1.json"
var players := 1
var walk := 0  # (--walk=N: N frames walking a wide circle, each frame timed - its spikes)


func _ready() -> void:
	if name != "CensusRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "CensusRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	var phone := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_path = a.get_slice("=", 1)
		elif a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
		elif a.begins_with("--walk="):
			walk = int(a.get_slice("=", 1))
		elif a == "--phone":
			phone = true
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	if phone:
		for k in Session.PHONE_DEFAULTS:
			Session.settings[k] = Session.PHONE_DEFAULTS[k]
	Session.settings["models"] = "3d"
	Session.rig_fallback = false
	Session.roster.clear()
	for i in players:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	Session.map_path = map_path
	var t0 := Time.get_ticks_usec()
	var scene: Node = load("res://scenes/map.tscn").instantiate()
	scene.set("input_provider", func(_slot: int, t: int) -> Vector3:
		return Vector3(cos(t / 380.0), sin(t / 380.0), 0) if walk > 0 and t > 120 else Vector3.ZERO)
	get_tree().root.add_child(scene)
	print("CENSUS build %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for i in 90:
		await get_tree().process_frame
	if walk > 0:
		Engine.max_fps = 0
		var times: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in walk:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append((now - last) / 1000.0)
			last = now
		var p0: Vector3 = (scene.get("players")[0] as Node3D).global_position
		var sorted := times.duplicate()
		sorted.sort()
		var sum := 0.0
		for v in times:
			sum += v
		var over := [0, 0, 0]
		for v in times:
			over[0] += 1 if v > 8.0 else 0
			over[1] += 1 if v > 16.7 else 0
			over[2] += 1 if v > 33.0 else 0
		print("CENSUS walk %d frames: avg %.2f p50 %.2f p99 %.2f max %.2f ms; >8ms %d, >16.7ms %d, >33ms %d; ended at %s" % [walk,
			sum / times.size(), sorted[times.size() / 2], sorted[int(times.size() * 0.99)], sorted[-1], over[0], over[1], over[2], p0])
		var worst: Array = []
		for i in times.size():
			if times[i] > sorted[int(times.size() * 0.99)]:
				worst.append("%d:%.1f" % [i, times[i]])
		print("CENSUS walk spikes ", " ".join(worst))
	var cam := get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum() if cam != null else []
	var eye := cam.global_position if cam != null else Vector3.ZERO
	var groups := {}
	var mats := {}
	var total := [0, 0, 0, 0, 0]  # nodes, surfaces, verts, seen nodes, seen surfaces
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var key := _group(scene, gi)
		var surf := 1
		var verts := 0
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
			var mesh := (gi as MeshInstance3D).mesh
			surf = mesh.get_surface_count()
			for s in surf:
				var arr := mesh.surface_get_arrays(s)
				if arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
					verts += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var mat: Material = gi.material_override if gi.material_override != null else (gi as MeshInstance3D).get_active_material(s)
				if mat != null:
					mats[mat.get_rid()] = true
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null:
			var mm := (gi as MultiMeshInstance3D).multimesh
			surf = mm.mesh.get_surface_count() if mm.mesh != null else 1
		var seen := _seen(gi, planes, eye)
		var g: Array = groups.get(key, [0, 0, 0, 0, 0])
		g[0] += 1
		g[1] += surf
		g[2] += verts
		if seen:
			g[3] += 1
			g[4] += surf
		groups[key] = g
		for k in 5:
			total[k] += [1, surf, verts, 1 if seen else 0, surf if seen else 0][k]
	var keys := groups.keys()
	keys.sort_custom(func(a, b) -> bool: return groups[a][4] > groups[b][4] or (groups[a][4] == groups[b][4] and groups[a][1] > groups[b][1]))
	print("CENSUS %-34s %6s %6s %9s %6s %6s" % ["group", "nodes", "surfs", "verts", "seen", "seenS"])
	for k in keys:
		var g: Array = groups[k]
		print("CENSUS %-34s %6d %6d %9d %6d %6d" % [str(k).left(34), g[0], g[1], g[2], g[3], g[4]])
	print("CENSUS %-34s %6d %6d %9d %6d %6d" % ["TOTAL", total[0], total[1], total[2], total[3], total[4]])
	print("CENSUS materials %d" % mats.size())
	print("CENSUS camera %s fov %s far %s" % [eye, cam.fov if cam else 0.0, cam.far if cam else 0.0])
	var inc := 0
	for n in scene.find_children("MergedStatics*", "MeshInstance3D", true, false):
		var bx := (n as MeshInstance3D).global_transform * (n as MeshInstance3D).get_aabb()
		if cam.is_position_in_frustum(bx.get_center()):
			inc += 1
	print("CENSUS merged regions with their middle in view: %d, viewport %s, cam basis z %s" % [inc, get_viewport().get_visible_rect().size, cam.global_transform.basis.z])
	var big: Array = []
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null:
			var v := 0
			for s2 in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s2)
				if arr.size() > 0 and arr[Mesh.ARRAY_VERTEX] != null:
					v += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			big.append([v, str(scene.get_path_to(mi)), mi.mesh.get_surface_count(), mi.get_aabb().size, mi.visibility_range_end, mi.cast_shadow, _seen(mi, planes, eye)])
	big.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	for b in big.slice(0, 25):
		print("CENSUS big %8d %-40s surf %d size %s vis %.0f shadow %d seen %s" % [b[0], b[1].left(40), b[2], b[3], b[4], b[5], b[6]])
	get_tree().quit()


func _group(scene: Node, n: Node) -> String:
	var path := str(scene.get_path_to(n)).split("/")
	var top := path[0]
	if top.begins_with("@"):
		top = n.get_class() + ":" + (n.get_parent().name if n.get_parent() != null else "")
	var second := path[1] if path.size() > 2 else ""
	if second.begins_with("@") or second == "":
		second = ""
	return (top + "/" + second).left(34) if second != "" else top


func _seen(gi: GeometryInstance3D, planes: Array[Plane], eye: Vector3) -> bool:
	var box := gi.global_transform * gi.get_aabb()
	if gi.visibility_range_end > 0.0:
		var d := box.get_center().distance_to(eye) - box.size.length() * 0.5
		if d > gi.visibility_range_end:
			return false
	for p in planes:
		var far := box.position
		var nrm := p.normal
		far.x += box.size.x if nrm.x < 0.0 else 0.0
		far.y += box.size.y if nrm.y < 0.0 else 0.0
		far.z += box.size.z if nrm.z < 0.0 else 0.0
		# (Godot's frustum planes face outward: the box's corner furthest back from one in front of it - all out)
		if p.distance_to(far) > 0.0:
			return false
	return true
