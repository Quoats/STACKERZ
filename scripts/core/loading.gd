extends Node

## Every scene change goes through here (Loading.go): a plain loading screen - the name and a bar,
## like the browser build's own - goes up first, the next scene loads behind it (in the background
## where the platform can, so the bar moves), and it stays up until the new scene has drawn a few
## frames. That's what used to show as a grey screen for a couple of seconds on slower devices: the
## old scene gone, the new one still loading and compiling its shaders.
## Headless (the tests) it just changes the scene, exactly as before.

const BG := Color(0.141, 0.141, 0.141)  # (the browser build's loading screen colour)
const HOLD_FRAMES := 4                   # the new scene's first frames, still behind it
const WARM_FRAMES := 4                   # ...and the frames ShaderWarm's copies are drawn for (a browser)
const FADE := 0.2

var _layer: CanvasLayer
var _root: Control
var _bar: ProgressBar
var _path := ""
var _phase := 0      # 0 idle, 1 showing (a frame or two to draw it), 2 loading, 3 holding, 4 fading


## The loading screen is up (a stutter behind it isn't one anybody sees).
func busy() -> bool:
	return _phase != 0


## The new scene's 3D isn't to be drawn yet, on the screen or in a splitscreen window (_hold).
func holding_3d() -> bool:
	return _held_3d


var _frames := 0
var _fade := 0.0
var _threaded := false
var _waiting: Label
var _verse: Label    # a verse from the Bible under the bar, a new one each load (Scripture)
var _told := false   # this round's scene has said it's loaded (Net.round_loaded)
var _warm: Node3D    # one of everything the new scene can show, drawn behind the screen (ShaderWarm)
var _warm_left := 0
var _held_3d := false


func _ready() -> void:
	HitchLog.mark("loading starts")
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = CanvasLayer.new()
	_layer.layer = 127  # (over everything, the HUD and menus too)
	add_child(_layer)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP  # (nothing underneath takes a click meanwhile)
	_root.visible = false
	_layer.add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.grow_vertical = Control.GROW_DIRECTION_BOTH
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 40)
	_root.add_child(col)
	var title := Hud.pixel_label(108, Color(1.0, 0.82, 0.2))  # (the game's own pixel font)
	title.text = "STACKERZ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(620, 22)
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var back := StyleBoxFlat.new()
	back.bg_color = Color(1, 1, 1, 0.12)
	back.set_corner_radius_all(11)
	back.border_color = Color.WHITE
	back.set_border_width_all(2)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.04, 0.52, 1.0)  # (the browser build's blue)
	fill.set_corner_radius_all(11)
	_bar.add_theme_stylebox_override("background", back)
	_bar.add_theme_stylebox_override("fill", fill)
	col.add_child(_bar)
	_waiting = Hud.pixel_label(36)
	_waiting.text = "Waiting for everyone to load..."
	_waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting.visible = false
	col.add_child(_waiting)
	_verse = Hud.pixel_label(30, Color(1.0, 0.93, 0.75, 0.85))
	_verse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_verse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_verse.custom_minimum_size = Vector2(1100, 0)
	_verse.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(_verse)


func headless() -> bool:
	return DisplayServer.get_name() == "headless"


## Goes to the scene at `path`, behind the loading screen.
func go(path: String) -> void:
	if headless():
		get_tree().change_scene_to_file.call_deferred(path)
		_tell_soon()
		return
	_path = path
	build_ahead("")
	if path.ends_with("map.tscn") and (Session.map_arrive.ends_with("#cine") or Session.map_arrive == "" and ArrivalMovie.first_look()):
		ArrivalMovie.fetch(Session.map_path)
	HitchLog.note("loading " + path.get_file())
	if OS.has_feature("web"):  # (a browser: the last scene's sprite sheets let go, not kept for later - a phone's
		Art._frames.clear()     # video memory filled up with every stage's sheets: "WebGL context lost")
		SpriteLibrary.clear_cache()
	_phase = 1
	_frames = 0
	_verse.text = Scripture.loading_line()
	_bar.value = 0.0
	_root.modulate.a = 1.0
	_root.visible = true


func _process(delta: float) -> void:
	match _phase:
		1:  # let the screen draw before anything heavy starts
			_frames += 1
			if _frames >= 2:
				HitchLog.note("load starts")
				_threaded = ResourceLoader.load_threaded_request(_path) == OK
				if not _threaded:
					get_tree().change_scene_to_file(_path)
					_hold()
				else:
					_phase = 2
		2:
			var progress := []
			var status := ResourceLoader.load_threaded_get_status(_path, progress)
			if not progress.is_empty():
				_bar.value = maxf(_bar.value, float(progress[0]) * 90.0)
			if status == ResourceLoader.THREAD_LOAD_LOADED:
				var scene := ResourceLoader.load_threaded_get(_path) as PackedScene
				if scene != null:
					get_tree().change_scene_to_packed(scene)
				else:
					get_tree().change_scene_to_file(_path)
				_hold()
			elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				get_tree().change_scene_to_file(_path)
				_hold()
		3:  # the new scene's first frames (its shaders compiling) stay hidden
			if _frames > 0 and (_held_3d or _warm != null) and _shaders_coming():
				_bar.value = minf(_bar.value + delta * 0.4, 97.0)
				return
			if _frames > 0 and _held_3d:
				get_tree().root.disable_3d = false
				_held_3d = false
			_frames += 1
			if _frames == 1:
				# (before the wait for its shaders: the scene's things are hidden as they came, in the order the
				# list's in - left alone a while, the far ones turn into their billboards)
				_warm = ShaderWarm.build(get_tree().current_scene)
				_warm_left = WARM_FRAMES if _warm != null else 0
				if _warm == null and get_tree().current_scene is World:
					ShaderWarm.flat(get_tree().current_scene as World)
			elif _warm != null and not ShaderWarm.step(_warm):
				return  # (a few looks more each frame, as many as keep frames short: ShaderWarm.reveal)
			elif _warm_left > 0:
				_warm_left -= 1
				if _warm_left == 0:
					ShaderWarm.finish(_warm)
					_warm = null
			if _warm_left > 0:
				return  # (still drawing the copies: the bar waits)
			_bar.value = minf(100.0, 90.0 + _frames * 10.0 / HOLD_FRAMES)
			if _frames >= HOLD_FRAMES and not _told:
				_told = _loaded_once()
			if _frames >= HOLD_FRAMES and not Net.waiting_to_start():
				if not _film_up():
					return
				_phase = 4
				_fade = 0.0
			elif _frames > HOLD_FRAMES + 20:
				_waiting.visible = true
		4:
			_fade += delta
			_root.modulate.a = 1.0 - clampf(_fade / FADE, 0.0, 1.0)
			if _fade >= FADE:
				_root.visible = false
				_phase = 0
				if _path.get_file() in ["lobby.tscn", "title.tscn"]:
					build_ahead(Session.map_path)
					if _path.ends_with("lobby.tscn"):
						ArrivalMovie.fetch(Session.map_path)
				HitchLog.note("screen off")
				HitchLog.mark("loading screen off")


## A browser: the shaders the scene at `path` draws are built while there's nothing else to do ("": stop, the engine's
## busy).
func build_ahead(path: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__szIdle && __szIdle('%s')" % path.get_file().get_basename(), true)


## A browser: are this scene's shaders still being built in the background (tools/web_shaders.js)? The loading screen
## waits for them, the page answering meanwhile, rather than building them itself, the page standing still for each.
## In batches (a browser only keeps so many): one before anything 3D is drawn, the next when ShaderWarm's got through it.
const MOST_WAIT := 90.0
var _asked := false
var _asked_ms := 0
var _batches := false

func _shaders_coming() -> bool:
	if not _asked:
		_asked = true
		_asked_ms = Time.get_ticks_msec()
		var path := Session.map_path if _path.ends_with("map.tscn") else ""
		var scene := get_tree().current_scene
		if scene is World:
			path = (scene as World).level_key
		var ok: Variant = JavaScriptBridge.eval("window.__szWant ? __szWant('%s') : 0" % path.get_file().get_basename(), true) if path != "" else 0
		_batches = ok != null and int(ok) == 1
	if not _batches:
		return false
	if Time.get_ticks_msec() - _asked_ms > MOST_WAIT * 1000.0:
		build_ahead("")
		_batches = false
		return false
	var left: Variant = JavaScriptBridge.eval("__szLeft()" if _held_3d else "__szMore()", true)
	return left != null and int(left) > 0


## A phone, arriving on an island: its film starts before the loading screen goes, so nothing shows in between
## (ArrivalMovie). True once it's playing, or there's none.
func _film_up() -> bool:
	if ArrivalMovie.on():
		return ArrivalMovie.state() != 3
	var scene := get_tree().current_scene
	if not ArrivalMovie.ready_for(Session.map_path) or scene == null or not scene.has_method(&"opening_banner"):
		return true
	var banner: Array = scene.call(&"opening_banner")
	return banner.is_empty() or not ArrivalMovie.play(Session.map_path, banner, get_viewport().get_visible_rect().size)


## Online: this machine's round is in and drawn - tell the host (it says go once everyone's is).
func _loaded_once() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.has_method("report_loaded") and bool(scene.call("report_loaded"))


## Headless (the tests): the same, a few frames after the scene changes.
func _tell_soon() -> void:
	for i in 120:
		await get_tree().process_frame
		if i >= 2 and _loaded_once():
			return


## The scene goes in at the end of this frame and is drawn in it, before ShaderWarm.build can hide its things and bring
## them back a few at a time: that one frame built nearly every shader an island has (34 seconds in a browser that had
## never run the game: Chrome's "Page unresponsive"). So nothing 3D is drawn till then.
func _hold() -> void:
	if ShaderWarm.wanted() and not get_tree().root.disable_3d:
		get_tree().root.disable_3d = true
		_held_3d = true
	HitchLog.note("scene in")
	_waiting.visible = false
	_told = false
	_asked = false
	_phase = 3
	_frames = 0
	_bar.value = 90.0
