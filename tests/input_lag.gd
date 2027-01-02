extends Node

## How long from a key going down to the player being drawn somewhere else (what's seen, not what's
## worked out: the position between ticks the frame is drawn with). Jumps on the spot, over and over, at
## any point of a tick, in a 2D level, a 3D level and on an island.
##     godot --headless --path . res://tests/input_lag.tscn            (a thread makes the presses)
##     python tools/web_bench.py --scene=res://tests/input_lag.tscn    then tools/input_lag.js (real key presses in a browser)
## The screen itself (and the graphics driver's queue) comes on top, the same before and after.

var presses := 40

var _down := 0       # when the key last went down (usec), 0 = no press waiting
var _lags: Array[float] = []   # (till it's seen to move at all...)
var _fulls: Array[float] = []  # (...and till most of the press's first tick (four fifths) is seen: what it feels like)
var _goal := 0.0
var _began := 0.0
var _rest := Vector3.ZERO
var _who: Node
var _was := Vector2.ZERO  # where it was as the newest tick began
var _thread: Thread
var _stop := false
var _looking := false


func _ready() -> void:
	if name != "LagRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "LagRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	process_priority = 1000
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings["models"] = "3d"
	MiniPause.big_only = true
	Net.phase_headless = true
	Net.phase_on = not OS.get_cmdline_user_args().has("--nophase")
	if not OS.has_feature("web"):
		Engine.max_fps = 60
	else:
		JavaScriptBridge.eval("window.__kd=0;window.addEventListener('keydown',function(e){if(!e.repeat&&e.code==='Space')window.__kd=performance.now();},true);", true)
	var which: PackedStringArray = ["w1_1", "clover_climb_3d", "world:world_1"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="):
			which = a.get_slice("=", 1).split(",")
		elif a.begins_with("--presses="):
			presses = int(a.get_slice("=", 1))
	for w in which:
		await _one(w)
	print("BENCH input lag done")
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__bench='done'", true)
	else:
		get_tree().quit()


func _one(w: String) -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = InputHub.KB_A, color = 0})
	var scene: Node
	Session.play_path = ""
	if w.begins_with("world:"):
		Session.map_taken.clear()
		Session.map_powers = {}
		Session.map_path = "res://maps/%s.json" % w.get_slice(":", 1)
		Session.map_return = {}
		scene = load("res://scenes/map.tscn").instantiate()
	else:
		var path := "res://levels/%s.json" % w
		Session.levels_override.assign([path])
		Session.level_index = 0
		Session.play_path = path if Session.is_three_d_level(path) else ""
		scene = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(scene)
	await get_tree().create_timer(6.0).timeout
	var core: Node = scene
	if scene is World and (scene as World).section != null:
		core = (scene as World).section
	_who = (core.get("players") as Array)[0]
	_lags.clear()
	_fulls.clear()
	_goal = 0.0
	_began = 0.0
	_down = 0
	if not get_tree().physics_frame.is_connected(_ticked):
		get_tree().physics_frame.connect(_ticked)
	_stop = false
	_looking = true
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__press=true", true)
	else:
		_thread = Thread.new()
		_thread.start(_press)
	var t0 := Time.get_ticks_msec()
	while _lags.size() < presses and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	_looking = false
	_stop = true
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	else:
		JavaScriptBridge.eval("window.__press=false", true)
	_lags.sort()
	if _lags.is_empty():
		print("BENCH lag %-16s no jump seen" % w)
	else:
		var sum := 0.0
		for l in _lags:
			sum += l
		_fulls.sort()
		var all := 0.0
		for l in _fulls:
			all += l
		print("BENCH lag %-16s starts %5.1f ms, all there %5.1f ms on average, nine in ten under %5.1f (%d presses; %d frames a second)" % [w,
			sum / _lags.size(), all / maxi(_fulls.size(), 1), _fulls[_fulls.size() * 9 / 10] if not _fulls.is_empty() else 0.0, _lags.size(), Engine.get_frames_per_second()])
	scene.queue_free()
	await get_tree().create_timer(0.5).timeout


func _press() -> void:
	var rng := RandomNumberGenerator.new()
	while not _stop:
		_key(true)
		OS.delay_msec(90)
		_key(false)
		OS.delay_usec(900000 + rng.randi_range(0, 50000))


func _key(on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.physical_keycode = KEY_SPACE
	e.pressed = on
	if on:
		_down = Time.get_ticks_usec()
	Input.parse_input_event(e)


func _at() -> Vector3:
	if _who is Node2D:
		var p := (_who as Node2D).global_position
		if (_who as Node).is_physics_interpolated_and_enabled():
			p = _was.lerp(p, Engine.get_physics_interpolation_fraction())  # (2D nodes don't say where they're drawn)
		return Vector3(p.x, p.y, 0.0)
	return (_who as Node3D).get_global_transform_interpolated().origin


## Last in the frame, just before it's drawn.
func _process(_dt: float) -> void:
	if _looking:
		_drawn()


func _ticked() -> void:
	if is_instance_valid(_who) and _who is Node2D:
		_was = (_who as Node2D).global_position


func _drawn() -> void:
	if not is_instance_valid(_who):
		return
	var at := _at()
	var real: Vector3 = Vector3((_who as Node2D).global_position.x, (_who as Node2D).global_position.y, 0.0) if _who is Node2D else (_who as Node3D).global_position
	var web := OS.has_feature("web")
	var now := float(JavaScriptBridge.eval("performance.now()", true)) if web else Time.get_ticks_usec() / 1000.0
	var tiny := 0.5 if _who is Node2D else 0.005
	if _began > 0.0:  # (off the ground: is its first tick all there yet?)
		if absf(at.y - _rest.y) >= _goal * 0.8:
			_fulls.append(now - _began)
			_began = 0.0
		return
	var down := float(JavaScriptBridge.eval("window.__kd", true)) if web else _down / 1000.0
	if down <= 0.0:
		_rest = at
		_goal = 0.0
		return
	if _goal == 0.0 and absf(real.y - _rest.y) > tiny:
		_goal = absf(real.y - _rest.y)
	if _goal > 0.0 and absf(at.y - _rest.y) > tiny:
		_lags.append(now - down)
		_began = down
		if absf(at.y - _rest.y) >= _goal * 0.8:
			_fulls.append(now - _began)
			_began = 0.0
		if web:
			JavaScriptBridge.eval("window.__kd=0", true)
		_down = 0
		_goal = maxf(_goal, tiny)
