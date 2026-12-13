extends Node

## Where a frame's script time goes, headless (not one of run_tests' suites):
##   godot --headless --path . res://tests/phone_probe.tscn -- --case=island|2d|3d|arena|split [--players=8]
## The scene runs with the browser's trims (half-rate lenses, lite shadows) and phone settings, its figures as 3D
## models (--rigs as process_profile), then each piece of the per-frame presentation is called on its own, many
## times, and timed - and whole frames are timed with one physics tick in each (--fixed-fps 60 is not needed: the
## frame and the tick are timed apart). Prints PHONE lines. Numbers are this PC's; a phone is roughly 4-6x slower.

const WARM := 240
const N := 120
var players := 8
var what := "map"


func _ready() -> void:
	if name != "PhoneRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "PhoneRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	var split := false
	for a in OS.get_cmdline_user_args():
		if a == "--case=2d":
			what = "res://levels/w1_1.json"
		elif a == "--case=3d":
			what = "res://levels/clover_climb_3d.json"
		elif a == "--case=arena":
			what = "res://levels/minigames/battle_meadow_3d.json"
		elif a == "--case=split":
			split = true
		elif a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
	MapBuilder.LITE_SHADOWS = true
	OffscreenLens.HALF_RATE = true
	MapLens.HALF_RATE = true
	Engine.max_fps = 0
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings["mini_pause"] = false
	for k in Session.PHONE_DEFAULTS:
		Session.settings[k] = Session.PHONE_DEFAULTS[k]
	Session.set_setting("quality", "high")
	Session.settings["models"] = "3d"
	Session.rig_fallback = false
	Session.settings["players_style"] = "3d"
	Session.roster.clear()
	for i in players:
		var human := i == 0 or (split and i == 1)
		Session.roster.append({slot = i, device = (100 + i) if human else BotBrain.DEVICE + i, color = i % Session.COLORS.size(),
			bot_skill = 6, bot_traits = BotBrain.HELPER})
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
	var host: Node = scene
	if scene.get("section") is Node:  # (a level's 3D part: its own island-like world)
		host = scene.get("section")
	if split and host.get("players") != null:  # (two people far apart: the island's split screen)
		var pl: Array = host.get("players")
		for k in 30:
			(pl[1] as Node3D).global_position = (pl[0] as Node3D).global_position + Vector3(40, 0, 0)
			await get_tree().process_frame
	# whole frames
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in N:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	var sum := 0.0
	for t in times:
		sum += t
	print("PHONE %s x%d frame avg %.2f ms p50 %.2f p95 %.2f (fps %d) nodes %d" % [what.get_file() if what != "map" else ("split" if split else "island"),
		players, sum / N, times[N / 2], times[int(N * 0.95)], Engine.get_frames_per_second(), scene.find_children("*", "", true, false).size()])
	# each part on its own
	var parts: Array = []
	if host.has_method(&"_portal_present"):
		for p in ["_portal_present", "_area_title", "_place_hints"]:
			parts.append([p, host, p, [1.0 / 60.0] if p != "_place_hints" else []])
		for k in ["lenses", "underwater", "water_fx", "_net_bots"]:
			var o: Variant = host.get(k)
			if o is Object and (o as Object).has_method(&"step"):
				parts.append([k + ".step", o, "step", [1.0 / 60.0]])
		for k in ["enemies", "props", "carry"]:
			var o: Variant = host.get(k)
			if o is Object and (o as Object).has_method(&"present"):
				parts.append([k + ".present", o, "present", [1.0 / 60.0]])
		parts.append(["world_map._process", host, "_process", [1.0 / 60.0]])
		# (pieces of the island's tick, timed on their own: calling them again changes nothing that matters here)
		for p in ["_blocks_and_coins", "_open_chests", "_update_card", "_place_card"]:
			parts.append(["tick " + p, host, p, [1.0 / 60.0] if p in ["_blocks_and_coins", "_place_card"] else []])
		parts.append(["tick _update_camera", host, "_update_camera", [1.0 / 60.0, false]])
		parts.append(["tick _step (whole)", host, "_step", [1.0 / 60.0]])
		print("PHONE   coins %d blocks %d" % [(host.get("_coins") as Array).size(), (host.get("_blocks") as Array).size()])
	parts.append(["scene._process", scene, "_process", [1.0 / 60.0]])
	var pl2: Array = host.get("players") if host.get("players") != null else []
	if not pl2.is_empty():
		parts.append(["players._process (all)", pl2, "_process", [1.0 / 60.0]])
	var models: Array = scene.find_children("*", "Node3D", true, false).filter(func(m: Node) -> bool: return m is BossModel and (m as Node3D).is_visible_in_tree())
	if not models.is_empty():
		parts.append(["BossModel._pose (%d shown)" % models.size(), models, "_pose", []])
	for part: Array in parts:
		var t0 := Time.get_ticks_usec()
		for k in 40:
			if part[1] is Array:
				for q: Node in part[1]:
					q.callv(part[2], part[3])
			else:
				(part[1] as Object).callv(part[2], part[3])
		print("PHONE   %-26s %.3f ms" % [part[0], (Time.get_ticks_usec() - t0) / 40.0 / 1000.0])
	var col: Variant = host.get("collide") if host.has_method(&"_portal_present") else null
	if col != null and not pl2.is_empty():  # (the island's own box physics: the pieces of one player's move)
		var p0: Node3D = pl2[0]
		var x := p0.global_position.x
		var y := p0.global_position.y - MapPlayer.FEET
		var z := p0.global_position.z
		var r := 1.2
		var t0 := Time.get_ticks_usec()
		var near: Array = []
		for k in 200:
			near = col._boxes_in(x - r, y - r, z - r, x + r, y + 2.0 + r, z + r, 1)
		print("PHONE   collide _boxes_in %.3f ms (%d boxes)" % [(Time.get_ticks_usec() - t0) / 200.0 / 1000.0, near.size()])
		t0 = Time.get_ticks_usec()
		for k in (200 if col.blocks != null else 0):
			col.blocks.boxes_in([], x - r, y - r, z - r, x + r, y + 2.0 + r, z + r)
		print("PHONE     blocks.boxes_in %.3f ms" % [(Time.get_ticks_usec() - t0) / 200.0 / 1000.0])
		t0 = Time.get_ticks_usec()
		for k in (200 if col.carry != null else 0):
			col.carry.boxes_in([], x - r, y - r, z - r, x + r, y + 2.0 + r, z + r)
		print("PHONE     carry.boxes_in %.3f ms" % [(Time.get_ticks_usec() - t0) / 200.0 / 1000.0])
		t0 = Time.get_ticks_usec()
		for k in 200:
			col._out_of(near, x, y, z, 1.5)
		print("PHONE     _out_of %.3f ms" % [(Time.get_ticks_usec() - t0) / 200.0 / 1000.0])
		t0 = Time.get_ticks_usec()
		for k in 200:
			col._floor_under(near, x, y, z, 0.3)
		print("PHONE     _floor_under %.3f ms" % [(Time.get_ticks_usec() - t0) / 200.0 / 1000.0])
		print("PHONE     extras %d fixed cells %d" % [col._extras.size(), col._fixed.size()])
	# script groups: each group's _process off in turn, whole frames compared (median of 5)
	if OS.get_cmdline_user_args().has("--groups"):
		var groups := {}
		_collect(get_tree().root, groups)
		var rows: Array = []
		for key: String in groups:
			if key in ["session.gd", "world.gd", "world_map.gd", "phone_probe.gd"]:
				continue
			var on: Array = []
			var off: Array = []
			for rep in 5:
				on.append(await _sample())
				_pause(groups[key], true)
				off.append(await _sample())
				_pause(groups[key], false)
			on.sort()
			off.sort()
			rows.append([on[2] - off[2], key, (groups[key] as Array).size()])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for r in rows.slice(0, 16):
			print("PHONE   group %6.3f ms  %s x%d" % r)
	get_tree().quit()


func _sample() -> float:
	var last := Time.get_ticks_usec()
	var total := 0.0
	for i in 40:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		total += (now - last) / 1000.0
		last = now
	return total / 40.0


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
