extends Node

## The art styles' cost, drawn (not one of run_tests' suites; run it in a window - it measures drawing):
##   godot --path . res://tests/style_bench.tscn --position 100,60 --resolution 1920x1080
## Each Quality (Graphics: High = 3D, Medium = ink, Low = pixel) on the same scenes - the World 1 island, the
## 3D level Clover Climb (both with 8 players, bots moving them) and World 1-1 side-on - with vsync off and no
## frame cap, so a frame takes as long as it takes. Per case: the frame time (average and 95th percentile),
## the CPU and GPU time drawing it (RenderingServer's measured render times), and the draw calls. Then
## performance mode on top of High. Writes the table to user://style_bench.txt as well.

const WARM := 120
const FRAMES := 360
const PLAYERS := 8
var rows: Array = []


func _ready() -> void:
	if name != "BenchRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "BenchRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings["mini_pause"] = false
	Session.settings["models"] = "3d"  # (Auto could turn 3D off mid-run when it's slow: not here)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var cases := [["island", "map"], ["3d level", "res://levels/clover_climb_3d.json"], ["2d level", "res://levels/w1_1.json"]]
	for q: Array in [["high", false], ["medium", false], ["low", false], ["high", true]]:
		Session.set_setting("quality", q[0])
		Session.settings["performance"] = q[1]
		Session.rig_fallback = false
		for c: Array in cases:
			await _case(str(q[0]) + (" + perf" if q[1] else ""), c[0], c[1])
	var out: Array[String] = []
	out.append("%-14s %-9s %9s %9s %9s %9s %7s" % ["quality", "scene", "frame avg", "frame p95", "cpu draw", "gpu draw", "draws"])
	for r in rows:
		out.append("%-14s %-9s %7.2fms %7.2fms %7.2fms %7.2fms %7d" % r)
	# the order the styles are meant to cost: High (3D) the most, then Medium (ink), then Low (pixel), per scene
	# (frame time and drawing time together; 3% leeway for noise)
	var failed := 0
	for scene: String in ["island", "3d level", "2d level"]:
		var cost := {}
		for r in rows:
			if r[1] == scene:
				cost[r[0]] = float(r[2]) + float(r[4]) + float(r[5])
		var ok: bool = cost.high > cost.medium * 1.03 and cost.medium > cost.low * 1.0
		failed += int(not ok)
		out.append("%s  %s: high %.2f > medium %.2f > low %.2f (frame + cpu + gpu ms)" % ["PASS" if ok else "FAIL", scene, cost.high, cost.medium, cost.low])
	for line in out:
		print("BENCH " + line)
	var f := FileAccess.open("user://style_bench.txt", FileAccess.WRITE)
	f.store_string("\n".join(out) + "\n")
	f.close()
	get_tree().quit(1 if failed > 0 else 0)


func _roster() -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in PLAYERS - 1:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = (i + 1) % Session.COLORS.size(), bot_skill = 6,
			bot_traits = BotBrain.HELPER})
	Session.parade = {0: [3, 12, 40], 1: [7], 2: [87]}


func _case(quality: String, label: String, what: String) -> void:
	_roster()
	var scene: Node
	if what == "map":
		Session.map_path = "res://maps/world_1.json"
		Session.play_path = ""
		scene = load("res://scenes/map.tscn").instantiate()
	else:
		Session.play_path = what
		scene = load("res://scenes/world.tscn").instantiate()
	scene.set("input_provider", func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO)
	get_tree().root.add_child(scene)
	for i in WARM:
		await get_tree().process_frame
	var vp := get_viewport().get_viewport_rid()
	var frames: Array = []
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		frames.append((now - last) / 1000.0)
		last = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	frames.sort()
	var sum := 0.0
	for t: float in frames:
		sum += t
	rows.append([quality, label, sum / FRAMES, frames[int(FRAMES * 0.95)], cpu / FRAMES, gpu / FRAMES, draws / FRAMES])
	scene.queue_free()
	Session.play_path = ""
	for i in 5:
		await get_tree().process_frame
