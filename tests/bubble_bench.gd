extends Node

## What someone in a bubble costs in local co-op on an island: floating in sight, off the screen (a lens), in and out of
## it over and over, and the same with the screen split. Not one of run_tests' suites: it needs drawing
## (`python tools/web_bench.py --scene=res://tests/bubble_bench.tscn`). Prints PROBE lines: each case's frame times, and the
## worst frame just after each change (a lens or a view opening or closing).

const FRAMES := 480
const SETTLE := 90
var world


func _ready() -> void:
	if name != "BubbleBench":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "BubbleBench"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	get_viewport().transparent_bg = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["models"] = "3d"
	Session.skip_intros = true
	Session.unlocked = 40
	for i in 3:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	world = load("res://scenes/map.tscn").instantiate()
	world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	for i in 400:
		await get_tree().process_frame
	var home: Vector3 = world.players[0].global_position
	for round_i in 2:
		for c: Array in [["one view, in sight", false, 0], ["one view, off screen", false, 1], ["one view, in and out", false, 2],
				["split, with a friend", true, 0], ["split, in and out", true, 2]]:
			await _case("%d %s" % [round_i + 1, c[0]], home, c[1], c[2])
	print("PROBE done")


func _case(what: String, home: Vector3, apart: bool, way: int) -> void:
	var b: MapPlayer = world.players[2]
	if not b.bubble:
		world.bubbles.enter(b)
	var far := home + (Vector3(26, 0, 0) if apart else Vector3(1.5, 0, 0))
	far.y = world.map.surface_y(far) + 0.6
	world.players[0].global_position = home
	world.players[1].global_position = far
	var ms: Array[float] = []
	var after: Array[float] = []
	var changes := 0
	var since := 99
	var was := ""
	var views := {}
	var last := Time.get_ticks_usec()
	var draws := 0.0
	for i in SETTLE + FRAMES:
		var d := 4.0 if way == 0 else (12.9 if way == 1 else 8.0 - 5.0 * cos(i / 120.0 * TAU))
		if way == 2 and apart:
			d = 10.0 - 6.0 * cos(i / 120.0 * TAU)
		var at: Vector3 = world.players[1].global_position + Vector3(0, 0, d)
		b.global_position = Vector3(at.x, b.global_position.y, at.z)
		b.bubble_vel = Vector3.ZERO
		b.bubble_idle = 0.0
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var f := (now - last) / 1000.0
		last = now
		var state := "%s %d %d" % [world.split.active, world.split.groups.size(), world.lenses._lenses.size() if world.lenses != null else 0]
		since += 1
		if state != was:
			was = state
			views[state] = int(views.get(state, 0)) + 1
			since = 0
			if i >= SETTLE:
				changes += 1
				after.append(0.0)
		if i >= SETTLE:
			ms.append(f)
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			if since < 4 and not after.is_empty():
				after[-1] = maxf(after[-1], f)
	var sum := 0.0
	for f in ms:
		sum += f
	ms.sort()
	after.sort()
	print("PROBE %-24s avg %5.1f  p95 %5.1f  p99 %5.1f  worst %6.1f ms | draws %4d | %2d changes, worst after each: median %5.1f, most %6.1f | states %s" % [what,
		sum / ms.size(), ms[int(ms.size() * 0.95)], ms[int(ms.size() * 0.99)], ms[-1], draws / ms.size(), changes,
		after[after.size() / 2] if not after.is_empty() else 0.0, after[-1] if not after.is_empty() else 0.0, views])
