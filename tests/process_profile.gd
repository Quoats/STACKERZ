extends Node

## Which scripts the per-frame time goes to (not one of run_tests' suites; run it in a window, with the browser's
## renderer so drawing costs match the web build):
##   godot --path . res://tests/process_profile.tscn --rendering-method gl_compatibility --position 100,60 -- --case=2d --quality=low
## Groups the nodes that run _process / _draw by script and, for each group, how much TIME_PROCESS drops while
## that group alone is paused (its _process off and its redraws skipped). Rough (one group at a time, noisy),
## but it points at the expensive ones.

const WARM := 400
const SAMPLE := 90
var quality := "low"
var what := "res://levels/w1_1.json"
var players := 8


func _ready() -> void:
	if name != "ProfileRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "ProfileRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = a.get_slice("=", 1)
		elif a == "--case=island":
			what = "map"
		elif a == "--case=3d":
			what = "res://levels/clover_climb_3d.json"
		elif a == "--case=arena":
			what = "res://levels/chicken_3d.json"
		elif a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
	if OS.get_cmdline_user_args().has("--web-like"):  # (the browser build's own trims, on this machine)
		MapBuilder.LITE_SHADOWS = true
		MapBuilder.MERGE_STATICS = true
		OffscreenLens.HALF_RATE = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings["mini_pause"] = false
	Session.settings["models"] = "3d"
	Session.set_setting("quality", quality)
	Session.rig_fallback = false
	if OS.get_cmdline_user_args().has("--rigs"):  # (headless with the 3D figures: RigModel builds them under --rigs)
		Session.settings["players_style"] = "3d"
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in players - 1:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = (i + 1) % Session.COLORS.size(), bot_skill = 6,
			bot_traits = BotBrain.HELPER})
	var scene: Node
	if what == "map":
		Session.map_path = "res://maps/world_1.json"
		scene = load("res://scenes/map.tscn").instantiate()
	else:
		Session.play_path = what
		scene = load("res://scenes/world.tscn").instantiate()
	scene.set("input_provider", func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO)
	get_tree().root.add_child(scene)
	for i in WARM:
		await get_tree().process_frame
	var on_all: Array = []
	for i in 4:
		on_all.append(await _sample())
	var base := _median(on_all)
	print("PROF warm: frame %.2fms worst %.2fms  draws %d  fps %d  frames %d" % [base.x, base.y, base.z, Engine.get_frames_per_second(), Engine.get_process_frames()])
	print("PROF wanted %s data %d style %s models %s" % [RigModel.wanted(), RigModel.data().size(), Styles.of("players"), Styles.models("players")])
	print("PROF rigs built: %d, nodes in scene: %d" % [scene.find_children("*", "RigModel", true, false).size(), scene.find_children("*", "", true, false).size()])
	if OS.get_cmdline_user_args().has("--pose-bench"):
		var rigs := scene.find_children("*", "RigModel", true, false)
		var t0 := Time.get_ticks_usec()
		for k in 50:
			for r: Node in rigs:
				r.set(&"hold", false)
				r.call(&"pose", "run", k % 8, 0.37)
		print("PROF pose: %.3f ms a frame for %d rigs" % [(Time.get_ticks_usec() - t0) / 50.0 / 1000.0, rigs.size()])
		var pl: Array = scene.get("players")
		t0 = Time.get_ticks_usec()
		for k in 50:
			for q: Node in pl:
				q.call(&"_process", 0.016)
		print("PROF players _process: %.3f ms a frame" % [(Time.get_ticks_usec() - t0) / 50.0 / 1000.0])
		t0 = Time.get_ticks_usec()
		for k in 50:
			for q: Node in pl:
				q.call(&"_pose_due")
		print("PROF _pose_due: %.3f ms a frame" % [(Time.get_ticks_usec() - t0) / 50.0 / 1000.0])
		for part: String in ["enemies", "props", "carry", "lenses", "followers", "things", "weapons", "mounts"]:
			var o: Variant = scene.get(part)
			if o == null or not (o is Object):
				continue
			var fn := &"present" if (o as Object).has_method(&"present") else &"step" if (o as Object).has_method(&"step") else &"_process"
			if not (o as Object).has_method(fn):
				continue
			t0 = Time.get_ticks_usec()
			for k in 50:
				if fn == &"present" and part == "arenas":
					continue
				(o as Object).call(fn, 0.016)
			print("PROF %s.%s: %.3f ms a frame" % [part, fn, (Time.get_ticks_usec() - t0) / 50.0 / 1000.0])
		t0 = Time.get_ticks_usec()
		for k in 50:
			scene.call(&"_process", 0.016)
		print("PROF world_map._process: %.3f ms a frame" % [(Time.get_ticks_usec() - t0) / 50.0 / 1000.0])
	if OS.get_cmdline_user_args().has("--census"):
		var census := {}
		_census(scene, census, "")
		var keys := census.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return census[a][1] > census[b][1])
		for k: String in keys.slice(0, 20):
			print("PROF census %-40s meshes %4d  passes %5d" % [k, census[k][0], census[k][1]])
	if OS.get_cmdline_user_args().has("--base-only"):
		get_tree().quit()
		return
	var groups := {}
	_collect(get_tree().root, groups)
	var rows: Array = []
	for key: String in groups:
		if OS.get_cmdline_user_args().has("--layers-only"):
			break
		if key in ["session.gd", "achievements.gd", "loading.gd", "world.gd", "world_map.gd", "process_profile.gd"]:
			continue
		var nodes: Array = groups[key]
		var on: Array = []
		var off: Array = []
		for rep in 4:
			on.append((await _sample()).x)
			_pause(nodes, true)
			off.append((await _sample()).x)
			_pause(nodes, false)
		on.sort()
		off.sort()
		var saved: float = (on[1] + on[2]) * 0.5 - (off[1] + off[2]) * 0.5  # (frame ms)
		rows.append([saved, key, nodes.size()])
		print("PROF   %-40s %.2fms" % [key, saved])
	# then whole layers: each of the scene's CanvasItem / CanvasLayer children hidden in turn (no drawing, no redraws)
	for layer in _layers(scene):
		if OS.get_cmdline_user_args().has("--groups-only"):
			break
		if not is_instance_valid(layer):
			continue
		var on: Array = []
		var off: Array = []
		for rep in 4:
			on.append(await _sample())
			_show(layer, false)
			off.append(await _sample())
			_show(layer, true)
		var d := _median(on) - _median(off)
		rows.append([d.x, "[hide] %s (%d draws)" % [_path(layer), int(d.z)], 1])
		print("PROF   hide %-40s frame %.2fms worst %.2fms draws %d" % [_path(layer), d.x, d.y, int(d.z)])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("PROF %s %s %d players: frame %.2fms  worst %.2fms  draws %d" % [quality, what.get_file(), players, base.x, base.y, base.z])
	for r in rows.slice(0, 25):
		print("PROF  %6.2fms  %-50s x%d" % r)
	get_tree().quit()


func _layers(scene: Node) -> Array:
	var out: Array = []
	for c in scene.get_children():
		if c is CanvasItem or c is CanvasLayer or c is Node3D:
			out.append(c)
		if c is CanvasLayer:
			for g in c.get_children():
				if g is CanvasItem:
					out.append(g)
	return out


func _show(n: Node, on: bool) -> void:
	if not is_instance_valid(n):
		return
	if n is CanvasItem or n is Node3D:
		n.visible = on
	elif n is CanvasLayer:
		(n as CanvasLayer).visible = on


func _path(n: Node) -> String:
	return "%s:%s" % [n.get_parent().name, n.name]


func _median(v: Array) -> Vector3:
	var xs: Array = v.map(func(a: Vector3) -> float: return a.x)
	var ys: Array = v.map(func(a: Vector3) -> float: return a.y)
	var zs: Array = v.map(func(a: Vector3) -> float: return a.z)
	xs.sort()
	ys.sort()
	zs.sort()
	return Vector3((xs[1] + xs[2]) * 0.5, (ys[1] + ys[2]) * 0.5, (zs[1] + zs[2]) * 0.5)


## 3D meshes visible, grouped by the nearest ancestor with a script: [count, material passes (outline next_pass too)].
func _census(n: Node, out: Dictionary, owner_key: String) -> void:
	var key := owner_key
	var sc: Script = n.get_script()
	if sc != null:
		key = sc.resource_path.get_file()
	if n is Node3D and not (n as Node3D).visible:
		return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var passes := 0
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(si)
			if mi.material_override != null:
				m = mi.material_override
			while m != null:
				passes += 1
				m = m.next_pass
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			key += " (shadow)"
		if OS.get_cmdline_user_args().has("--fine"):  # (what kind of mesh, its material, and the node it hangs from)
			var mo := mi.material_override
			var what := mo.get_class() if mo != null else "surface"
			if mo is StandardMaterial3D:
				var sm := mo as StandardMaterial3D
				what += " tex" if sm.albedo_texture != null else ""
				what += " glow" if sm.emission_enabled else ""
				what += " alpha" if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else ""
			key += " %s %s <%s>" % [mi.mesh.get_class(), what, str(mi.get_parent().name).left(18)]
		if not out.has(key):
			out[key] = [0, 0]
		out[key][0] += 1
		out[key][1] += passes
	elif n is MultiMeshInstance3D:
		if not out.has(key + " [multimesh]"):
			out[key + " [multimesh]"] = [0, 0]
		out[key + " [multimesh]"][0] += 1
	for c in n.get_children():
		_census(c, out, key)


func _pause(nodes: Array, off: bool) -> void:
	for n in nodes:
		if is_instance_valid(n):
			(n as Node).set_process(not off)


func _collect(n: Node, groups: Dictionary) -> void:
	if n != self and n.is_processing():
		var s: Script = n.get_script()
		var key: String = s.resource_path.get_file() if s != null else n.get_class()
		if not groups.has(key):
			groups[key] = []
		groups[key].append(n)
	for c in n.get_children():
		_collect(c, groups)


## (average frame ms, worst frame ms, draw calls) over SAMPLE frames (vsync off: a frame takes what it takes).
func _sample() -> Vector3:
	var total := 0.0
	var worst := 0.0
	var draws := 0.0
	var last := Time.get_ticks_usec()
	for i in SAMPLE:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		total += ms
		worst = maxf(worst, ms)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	return Vector3(total / SAMPLE, worst, draws / SAMPLE)
