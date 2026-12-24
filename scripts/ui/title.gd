extends Node3D

## Arcade title screen, the game's main scene. Behind it a slow camera drifts
## over the world map dioramas (built by MapBuilder, nothing simulated); on top
## the STACKERZ logo (tools/make_logo.py) drops in letter by letter, and players
## jump onto it into a tower until it topples and they get thrown off.
## Any key, pad button or click goes to the lobby with the device that pressed
## already joined. Launching with --host / --join skips straight to the lobby.

const LOBBY_SCENE := "res://scenes/lobby.tscn"
const LOGO_JSON := "res://assets/gen/logo.json"
const MAPS: Array[String] = ["res://maps/world_1.json", "res://maps/world_2.json", "res://maps/world_3.json", "res://maps/dragon_roost.json",
	"res://maps/wild_west.json", "res://maps/pirate_cove.json", "res://maps/sunscorch_desert.json", "res://maps/planet_zorb.json"]
const MAP_SPACING := 2000.0   # the maps are built side by side, far enough apart that one shows at a time
const MAP_TIME := 24.0        # seconds over each map
const PITCH := deg_to_rad(38.0)
const CAM_DIST := 34.0
const BASE_SCREEN := Vector2(1920, 1080)
const LOGO_Y := 500.0         # screen y of the middle of the letters' faces
const PRESS_Y := 810.0
const BLINK := [0.8, 0.3]     # PRESS START: seconds shown, seconds hidden
const STAND := 20.0           # px from a letter's face up to the top of its outline
const DROP := 0.09            # seconds between letters landing
const FIG_SCALE := 1.75
const FIG_FEET := 49.0        # px from a character frame's center down to its feet
const FIG_STEP := 56.0        # px between stacked characters' feet (before FIG_SCALE)
const TOWER_MAX := 4
const GRAVITY := 1900.0

var camera: Camera3D
var _screen_size := BASE_SCREEN
var _screen_offset := Vector2.ZERO
var _maps: Array[Dictionary] = []   # {map: MapData, root: Node3D}
var _map_i := 0
var _map_t := 0.0
var _switching := false
var _env: Array[Node] = []
var _t := 0.0
var _leaving := false

var _ui: CanvasLayer
var _shade: TextureRect
var _dip: ColorRect           # fades the diorama between maps
var _fade: ColorRect          # fades everything (in at launch, out to the lobby)
var _version: Label
var _blessing: Control   # bottom left: a little gold cross and "God bless this game", in Jesus Christ's name
var _update_line: Label  # the PC download updating itself (Updater)
var _logo_meta: Dictionary
var _letters: Array[Sprite2D] = []
var _drop: Array[float] = []       # per letter: px still to fall (negative = above)
var _landed := 0
var _bob_from := INF               # when the letters start bobbing
var _shake := 0.0
var _press: TextureRect
var _players_line: TextureRect

var _figs: Node2D
var _tower: Array[Dictionary] = []   # bottom to top: {node, sprite, k}
var _flying: Array[Dictionary] = []  # {node, sprite, vel, spin, target (tower slot or -1)}
var _tower_letter := 2
var _next_jump := INF
var _topple_at := INF
var _wobble := 0.0
var _colors: Array[int] = []
var _rng := RandomNumberGenerator.new()


var _stage: Array = []  # the shown island's things still to come into view (ShaderWarm.stage)
## The browser build's title: the islands drifting by are a pre-rendered video, not 3D - nothing of the world
## is built till you press start, so the title is up at once. The page plays it (title.mp4 beside index.html,
## the phone's or PC's own video decoder) under the game's canvas, which is see-through while the title shows.
## Made by tools/record_title_video.py (only when asked: it takes a while). A PC draws the islands live.
const CAP_SECONDS := 7.5      # (tools: each island's stretch of the video, recorded by ?titlecap)
const CAP_FPS := 24
var _video_on := false        # the page's video is wanted
var _video_shown := false     # ...and playing
var _cap := false
var _hold := 0

func _ready() -> void:
	var scene := _scene_arg() if not _arg_done else ""
	_arg_done = true
	if scene != "":
		Loading.go(scene)
		return
	if _launched_online():
		Loading.go(LOBBY_SCENE)
		return
	HitchLog.mark("title ready")
	await get_tree().process_frame
	HitchLog.mark("title: first frame drawn")
	_update_screen_layout()
	_rng.randomize()
	Music.play("title", 1.0)
	Music.ambience("")
	_cap = OS.has_feature("web") and DisplayServer.get_name() != "headless" and 		int(JavaScriptBridge.eval("location.search.indexOf('titlecap') >= 0 ? 1 : 0", true)) == 1
	if not _cap and _video_wanted():
		_build_ui()
		_start_video()
		HitchLog.mark("title: video asked for")
		Loading.build_ahead(Session.map_path)
		return
	_build_live()


## The islands drawn live, the camera drifting over them.
func _build_live() -> void:
	get_viewport().transparent_bg = false  # (the browser build starts see-through, for the video)
	_build_dioramas()
	HitchLog.mark("title: islands built")
	camera = Camera3D.new()
	camera.fov = 34.0
	camera.far = 300.0
	var cam_fx := CameraAttributesPractical.new()
	cam_fx.dof_blur_far_enabled = true
	cam_fx.dof_blur_far_distance = CAM_DIST + 14.0
	cam_fx.dof_blur_far_transition = 24.0
	cam_fx.dof_blur_amount = 0.06
	camera.attributes = cam_fx
	add_child(camera)
	camera.make_current()
	if _ui == null:
		_build_ui()
	if ShaderWarm.wanted():  # (a browser: the menu's shaders built in a frame of their own, then the sky's, then the island's)
		await get_tree().process_frame
	_show_map(0)
	_warm_up_shaders()
	HitchLog.mark("title: set up")
	if _cap:
		_record()


## The islands as the page's video: the browser build (not the tools' recording).
func _video_wanted() -> bool:
	return OS.has_feature("web") and DisplayServer.get_name() != "headless"


func _start_video() -> void:
	_video_on = true
	get_viewport().transparent_bg = true
	get_window().transparent = true
	ColorGrade.set_see_through(true)
	JavaScriptBridge.eval("""(function(){var v=document.getElementById('stz_title');if(!v){v=document.createElement('video');
		v.id='stz_title';v.muted=true;v.loop=true;v.autoplay=true;v.playsInline=true;v.setAttribute('playsinline','');
		v.setAttribute('muted','');v.preload='auto';v.src='title.mp4';
		v.style.cssText='position:fixed;inset:0;width:100%;height:100%;object-fit:cover;z-index:0;pointer-events:none;background:linear-gradient(#2f7fd6,#1c3f86 55%,#14285c)';
		document.body.insertBefore(v,document.body.firstChild);}var p=v.play();if(p&&p.catch)p.catch(function(){});})();""", true)


## Is the page's video showing pictures yet?
func _video_playing() -> bool:
	var v: Variant = JavaScriptBridge.eval("(function(){var v=document.getElementById('stz_title');return v&&v.readyState>=2&&!v.paused&&v.currentTime>0.05?1:0;})()", true)
	return v != null and int(v) == 1


func _stop_video() -> void:
	if not _video_on:
		return
	_video_on = false
	_video_shown = false
	get_viewport().transparent_bg = false
	get_window().transparent = false
	ColorGrade.set_see_through(false)
	JavaScriptBridge.eval("(function(){var v=document.getElementById('stz_title');if(v){v.pause();v.removeAttribute('src');v.load();v.remove();}})();", true)


func _video_tick() -> void:
	if not _video_on or _video_shown:
		return
	if _video_playing():  # (till then - a slow connection, no file - a plain sky's behind the menu. Never the live
		_video_shown = true  # islands instead: building those stopped the page for seconds at a time)
		HitchLog.mark("title: video playing")


func _exit_tree() -> void:
	_stop_video()


## ?titlecap (the web build, with --fixed-fps): each island for CAP_SECONDS with the logo and UI hidden, every
## frame sent to the page's server (POST /frame) - the frames of TITLE_VIDEO (see tools: README "title video").
func _record() -> void:
	_switching = true  # (no dips between islands: each is its own stretch)
	_ui.visible = false
	_shade.visible = false
	_dip.visible = false
	var n := 0
	var count := _maps.size()  # (`&maps=N`: only the first N islands - the default video is the first one's loop)
	var want: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('maps') || ''", true)
	if want != null and str(want).is_valid_int():
		count = clampi(int(str(want)), 1, count)
	for i in count:
		_show_map(i)
		while not _stage.is_empty() or _hold > 0:
			await get_tree().process_frame
		for _f in 30:  # (its textures in, its water moving)
			await get_tree().process_frame
		_map_t = 0.0
		for _f in roundi(CAP_SECONDS * CAP_FPS):
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var b64 := Marshalls.raw_to_base64(img.save_png_to_buffer())
			JavaScriptBridge.eval("fetch('/frame?n=%d&map=%d',{method:'POST',body:Uint8Array.from(atob('%s'),function(c){return c.charCodeAt(0);})});" % [n, i, b64])
			n += 1
	JavaScriptBridge.eval("fetch('/frame?done=%d',{method:'POST'});" % n)


## A browser (WebGL) builds each 3D shader the first time it's drawn, and the game freezes while it
## does. The title draws a player figure (look, costume gear, a 3D hat) for a moment, too small to
## see, so the world map doesn't stutter when the players appear on it.
func _warm_up_shaders() -> void:
	if not RigModel.wanted():
		return
	var rig := RigModel.new(RigModel.Context.MAP, MapPlayer.PX)
	add_child(rig)
	rig.set_look(0)
	for id in Costumes.ids():
		if not Costumes.gear(id).is_empty():
			rig.set_costume(id)
			break
	rig.set_hat(0)
	rig.scale = Vector3.ONE * MapPlayer.PX * 0.02
	rig.global_position = camera.global_position - camera.global_transform.basis.z * 4.0
	get_tree().create_timer(1.5).timeout.connect(rig.queue_free)


## `-- --scene=res://...` starts in that scene. Exported release builds don't take a
## scene path on the command line, so the exported test build runs its tests this way.
static var _arg_done := false  # (once: coming back to the title later is the title)

static func _scene_arg() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene=") and ResourceLoader.exists(arg.get_slice("=", 1)):
			return arg.get_slice("=", 1)
	return ""


## `-- --host` / `-- --join=...` (see Net._parse_args) go straight to the lobby.
static func _launched_online() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg == "--host" or arg.begins_with("--host=") or arg.begins_with("--join="):
			return true
	return false


# ============================================================================
# Attract mode: world map dioramas
# ============================================================================

func _build_dioramas() -> void:
	for path in MAPS:
		var m := MapData.load_file(path)
		if m == null:
			continue
		var root := Node3D.new()
		root.position = Vector3(_maps.size() * MAP_SPACING, 0, 0)
		add_child(root)
		_maps.append({"map": m, "root": root})  # (built when it's shown: _show_map - all of them at once took 8 seconds)


func _show_map(i: int) -> void:
	if _maps.is_empty():
		return
	var before := _map_i
	_map_i = i % _maps.size()
	_cam_ground = Vector2(INF, 0.0)  # (a new island: its own ground at once)
	_map_t = 0.0
	if before != _map_i and before >= 0 and before < _maps.size():  # (the one just left: taken down, its memory back)
		var old_root: Node3D = _maps[before].root
		for kid in old_root.get_children():
			kid.queue_free()
		old_root.remove_meta(&"built")
		old_root.remove_meta(&"staged")
		_stage.clear()
	var here: Node3D = _maps[_map_i].root
	if not here.has_meta(&"built"):
		here.set_meta(&"built", true)
		MapBuilder.build(here, _maps[_map_i].map, {"collide": false})
	for n in _env:
		n.queue_free()
	_env = MapBuilder.environment(_maps[_map_i].map.theme, _maps[_map_i].map.skybox())
	for n in _env:
		add_child(n)
	_update_camera()
	var root: Node3D = _maps[_map_i].root
	if not root.has_meta(&"staged"):  # (a browser: its island comes in a few looks a frame the first time - ShaderWarm.stage)
		root.set_meta(&"staged", true)
		_stage.append_array(ShaderWarm.stage(root, camera.cull_mask if camera != null else 0xFFFFF))
		_hold = 1  # (its sky first, a frame to itself)


var _cam_ground := Vector2(INF, 0.0)  # (the eased ground under the view, and how far the camera rises over hills)


func _update_camera() -> void:
	if _maps.is_empty():
		return
	var m: MapData = _maps[_map_i].map
	var size := Vector3(m.width, 0, m.depth) * MapData.CELL
	var center: Vector3 = _maps[_map_i].root.position + size * 0.5
	var t := _map_t
	var target := center + Vector3(sin(t * 0.09 - 1.2) * size.x * 0.24, 0.0, sin(t * 0.06) * size.z * 0.12)
	var yaw := sin(t * 0.045 + 0.5) * 0.32
	var back := Vector3(sin(yaw) * cos(PITCH), sin(PITCH), cos(yaw) * cos(PITCH)) * CAM_DIST
	# (the islands have hills and cliffs: look at the ground there, not sea level, and keep the camera and its
	# line of sight above the land - it used to sit inside a cliff)
	var origin: Vector3 = _maps[_map_i].root.position
	var ground := 0.0
	for o: Vector3 in [Vector3.ZERO, Vector3(6, 0, 0), Vector3(-6, 0, 0), Vector3(0, 0, 6), Vector3(0, 0, -6)]:
		ground += m.surface_y(target + o - origin)
	ground /= 5.0
	var lift := 0.0
	for k in range(1, 13):  # (along the way back to the camera, and a little either side of it: well clear of any rock)
		var at := target + Vector3(0, ground, 0) + back * (k / 12.0)
		for o: Vector3 in [Vector3.ZERO, Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(0, 0, 4), Vector3(0, 0, -4)]:
			lift = maxf(lift, m.surface_y(at + o - origin) + 9.0 - at.y)
	var want := Vector2(ground, lift)
	_cam_ground = want if _cam_ground.x == INF else _cam_ground.lerp(want, 0.04)  # (eased: no jolt over a cliff edge)
	target.y = _cam_ground.x
	camera.global_position = target + back + Vector3(0, _cam_ground.y, 0)
	camera.look_at(target)


# ============================================================================
# Overlay: logo, PRESS START, the tower
# ============================================================================

func _build_ui() -> void:
	var dip_layer := CanvasLayer.new()
	dip_layer.layer = 1
	add_child(dip_layer)
	_shade = TextureRect.new()
	_shade.texture = _vignette()
	_shade.size = _screen_size
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	dip_layer.add_child(_shade)
	_dip = _rect(Color(0, 0, 0, 0))
	dip_layer.add_child(_dip)

	_ui = CanvasLayer.new()
	_ui.layer = 2
	add_child(_ui)
	_build_logo()
	_figs = Node2D.new()
	_ui.add_child(_figs)

	_press = _picture("res://assets/gen/press_start.png", PRESS_Y + _screen_offset.y)
	_players_line = _picture("res://assets/gen/players.png", _players_y(), 2.0 / 3.0)
	for c: TextureRect in [_press, _players_line]:
		c.modulate.a = 0.0 if not _letters.is_empty() else 1.0  # no logo: nothing to wait for
		_ui.add_child(c)

	_blessing = _make_blessing()
	_ui.add_child(_blessing)
	_blessing.resized.connect(_place_blessing)  # (its height settles once its wrapped lines are laid out)
	_place_blessing()

	if BuildInfo.VERSION != "dev":  # an exported build: which one (online, everyone needs the same)
		_version = Hud.make_label(22, Color(1, 1, 1, 0.55))
		_version.text = Net.version_name(BuildInfo.VERSION, BuildInfo.ID)
		_version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_version.position = Vector2(_screen_size.x - 620.0, _screen_size.y - 44.0)
		_version.size = Vector2(600.0, 34.0)
		_ui.add_child(_version)
		_update_line = Hud.make_label(22, Color(1.0, 0.92, 0.55, 0.85))
		_update_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_update_line.position = Vector2(_screen_size.x - 920.0, _screen_size.y - 78.0)
		_update_line.size = Vector2(900.0, 34.0)
		_ui.add_child(_update_line)
		_show_update_note()
		Updater.changed.connect(_show_update_note)

	_fade = _rect(Color.BLACK)
	_ui.add_child(_fade)
	create_tween().tween_property(_fade, "color:a", 0.0, 0.8)


func _show_update_note() -> void:
	_update_line.text = Updater.note()


## The "1-24 players" line: near the bottom, kept on screen when the view is shorter than the
## 1080 the title is laid out for (a phone's bigger UI).
func _players_y() -> float:
	return minf(1010.0 + _screen_offset.y, _screen_size.y - 30.0)


func _update_screen_layout() -> void:
	var size := DisplayLayout.viewport_size(self)
	if size.is_equal_approx(_screen_size):
		return
	_screen_size = size
	_screen_offset = DisplayLayout.composition_offset(size)
	if _shade != null:
		_shade.size = size
	if _dip != null:
		_dip.size = size
	if _fade != null:
		_fade.size = size
	if _press != null:
		_center_picture(_press, PRESS_Y + _screen_offset.y)
	if _players_line != null:
		_center_picture(_players_line, _players_y())
	if _blessing != null:
		_place_blessing()
	if _version != null:
		_version.position = Vector2(size.x - 620.0, size.y - 44.0)
	if _update_line != null:
		_update_line.position = Vector2(size.x - 920.0, size.y - 78.0)
	if not _logo_meta.is_empty():
		var left := _screen_offset.x + (BASE_SCREEN.x - float(_logo_meta.size[0])) * 0.5
		var cell_x := float(_logo_meta.cell[0])
		for i in _letters.size():
			_letters[i].position.x = left + float(_logo_meta.x[i]) + cell_x * 0.5


func _build_logo() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(LOGO_JSON))
	if not data is Dictionary or not ResourceLoader.exists(str(data.get("letters", ""))):
		push_warning("Title: no generated logo; run tools/make_logo.py")
		_bob_from = 0.0
		_next_jump = INF
		return
	_logo_meta = data
	var sheet: Texture2D = load(data.letters)
	var cell := Vector2(data.cell[0], data.cell[1])
	var left := _screen_offset.x + (BASE_SCREEN.x - float(data.size[0])) * 0.5
	var base := LOGO_Y + _screen_offset.y + float(data.face_h) * 0.5
	for i in str(data.word).length():
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(i * cell.x, 0, cell.x, cell.y)
		var s := Sprite2D.new()
		s.texture = at
		s.centered = false
		# origin at the bottom middle of the letter's face, so it squashes onto its baseline
		s.offset = Vector2(-cell.x * 0.5, -float(data.top) - float(data.face_h))
		s.position = Vector2(left + float(data.x[i]) + cell.x * 0.5, base)
		_ui.add_child(s)
		_letters.append(s)
		_drop.append(-_screen_size.y)


## The letters fall in once the island behind them is all there (a browser brings it in a few looks a frame:
## ShaderWarm.stage, over slow frames the first time), so the drop plays smoothly instead of under those frames.
var _dropping := false


func _start_drops() -> void:
	_dropping = true
	var base := LOGO_Y + _screen_offset.y + float(_logo_meta.get("face_h", 0)) * 0.5
	for i in _letters.size():
		var tw := create_tween()
		tw.tween_interval(0.35 + i * DROP)
		tw.tween_method(func(v: float) -> void: _drop[i] = v, -base - 60.0, 0.0, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(_letter_landed.bind(i))


func _letter_landed(i: int) -> void:
	var s := _letters[i]
	s.scale = Vector2(1.3, 0.7)
	create_tween().tween_property(s, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play(&"bump", null, 0.8 + i * 0.05)
	_landed += 1
	_shake = maxf(_shake, 6.0)
	if _landed == _letters.size():
		Sfx.play(&"stomp")
		_shake = 18.0
		_bob_from = _t + 0.2
		_next_jump = _t + 0.9
		create_tween().tween_property(_players_line, "modulate:a", 1.0, 0.4).set_delay(0.3)


## Screen y of letter i's top edge (where a tower stands) and its x, this frame.
func _letter_top(i: int) -> Vector2:
	var s := _letters[i]
	return Vector2(s.position.x, s.position.y - float(_logo_meta.face_h) * s.scale.y - STAND)


func _process(delta: float) -> void:
	_update_screen_layout()
	_video_tick()
	_poll_wii()
	_t += delta
	_map_t += delta
	if _maps.size() > 1 and _map_t > MAP_TIME and not _switching and not _leaving:
		_next_map()
	_update_camera()
	if _hold > 0:
		_hold -= 1
	else:
		ShaderWarm.reveal(_stage)
		var scenery := camera != null or _video_shown or _video_on and _t > 3.0
		if not _dropping and _stage.is_empty() and scenery and not _letters.is_empty() and not Loading.busy() and not _cap:
			_start_drops()
	_animate_logo(delta)
	_animate_tower(delta)


func _next_map() -> void:
	_switching = true
	var tw := create_tween()
	tw.tween_property(_dip, "color:a", 1.0, 0.6)
	tw.tween_callback(func() -> void:
		_show_map(_map_i + 1)
		_switching = false)
	tw.tween_property(_dip, "color:a", 0.0, 0.8)


func _animate_logo(delta: float) -> void:
	var bob := clampf((_t - _bob_from) / 1.0, 0.0, 1.0) * 7.0
	var base := LOGO_Y + _screen_offset.y + (float(_logo_meta.face_h) * 0.5 if not _logo_meta.is_empty() else 0.0)
	for i in _letters.size():
		_letters[i].position.y = base + _drop[i] + sin(_t * 2.6 - i * 0.6) * bob
	_shake = move_toward(_shake, 0.0, delta * 60.0)
	_ui.offset = Vector2(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * _shake
	if _t >= _bob_from and not _leaving:
		_press.modulate.a = 1.0 if fmod(_t - _bob_from, BLINK[0] + BLINK[1]) < BLINK[0] else 0.0


# --- players stacking on the logo ---

func _animate_tower(delta: float) -> void:
	if _letters.is_empty():
		return
	if _t >= _next_jump and not _leaving:
		_jump_in()
	if _t >= _topple_at:
		_topple()
	if _topple_at < INF:
		_wobble += delta
	var top := _letter_top(_tower_letter)
	var lean := sin(_wobble * 11.0) * minf(_wobble * 0.06, 0.12)
	for f in _tower:
		var h: float = f.k * FIG_STEP * FIG_SCALE
		f.node.position = top + Vector2(sin(lean) * h, -cos(lean) * h)
		f.node.rotation = lean
	for f in _flying.duplicate():
		f.vel.y += GRAVITY * delta
		f.node.position += f.vel * delta
		f.node.rotation += f.spin * delta
		var sp: AnimatedSprite2D = f.sprite
		if f.target >= 0:
			if f.vel.y > 0.0 and sp.animation != &"fall":
				sp.play(&"fall")
			var stand: float = top.y - f.target * FIG_STEP * FIG_SCALE
			if f.vel.y > 0.0 and f.node.position.y >= stand:
				_flying.erase(f)
				_land_on_tower(f)
		elif f.node.position.y > _screen_size.y + 200.0 or absf(f.node.position.x - _screen_size.x * 0.5) > _screen_size.x:
			_flying.erase(f)
			f.node.queue_free()


func _figure(color: int) -> Dictionary:
	var node := Node2D.new()
	node.scale = Vector2.ONE * FIG_SCALE
	var sp := AnimatedSprite2D.new()
	SpriteLibrary.dress(sp, color)
	sp.offset = Vector2(0, -FIG_FEET) * SpriteLibrary.sheet_scale()   # node origin at the feet
	node.add_child(sp)
	_figs.add_child(node)
	return {"node": node, "sprite": sp, "vel": Vector2.ZERO, "spin": 0.0, "target": -1, "k": 0}


## Next player leaps in from off screen onto the top of the tower.
func _jump_in() -> void:
	var slot := _tower.size() + _flying.filter(func(f: Dictionary) -> bool: return f.target >= 0).size()
	if slot >= TOWER_MAX:
		_next_jump = INF
		return
	if _colors.is_empty():
		for c in Session.COLORS.size():
			_colors.append(c)
		_shuffle(_colors)
	var f := _figure(_colors.pop_back())
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var from := Vector2(_screen_size.x * 0.5 + side * (_screen_size.x * 0.5 + 80.0),
		_rng.randf_range(820.0, 1000.0) + _screen_offset.y)
	var to := _letter_top(_tower_letter) - Vector2(0, slot * FIG_STEP * FIG_SCALE)
	var time := _rng.randf_range(0.95, 1.2)
	f.node.position = from
	f.vel = Vector2((to.x - from.x) / time, (to.y - from.y - 0.5 * GRAVITY * time * time) / time)
	f.target = slot
	f.sprite.flip_h = f.vel.x < 0.0
	f.sprite.play(&"jump" if slot % 2 == 0 else &"double_jump")
	_flying.append(f)
	Sfx.play(&"jump")
	_next_jump = _t + _rng.randf_range(0.7, 1.0)


func _land_on_tower(f: Dictionary) -> void:
	f.k = _tower.size()
	f.sprite.play(&"land")
	f.sprite.animation_finished.connect(func() -> void: f.sprite.play(&"idle"), CONNECT_ONE_SHOT)
	_tower.append(f)
	Sfx.play(&"ride" if f.k > 0 else &"land")
	if _tower.size() >= TOWER_MAX:
		_topple_at = _t + 1.6


## The tower has wobbled long enough: the bottom player throws everyone off, then hops away.
func _topple() -> void:
	_topple_at = INF
	_wobble = 0.0
	Sfx.play(&"throw")
	for f in _tower:
		var dir := -1.0 if f.k % 2 == 1 else 1.0
		if f.k == 0:
			dir = -1.0 if f.node.position.x > _screen_size.x * 0.5 else 1.0
		f.vel = Vector2(dir * _rng.randf_range(250.0, 650.0), -_rng.randf_range(700.0, 1100.0) - f.k * 60.0)
		f.spin = dir * _rng.randf_range(6.0, 12.0) if f.k > 0 else 0.0
		f.target = -1
		f.sprite.flip_h = dir < 0.0
		f.sprite.play(&"roll" if f.k > 0 else &"double_jump")
		_flying.append(f)
	_tower.clear()
	var next := _rng.randi_range(0, _letters.size() - 2)
	_tower_letter = next + 1 if next >= _tower_letter else next   # somewhere new
	_next_jump = _t + 1.4


func _shuffle(a: Array[int]) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp := a[i]
		a[i] = a[j]
		a[j] = tmp


# ============================================================================
# Press start
# ============================================================================

## Wii Remotes (WiimoteBridge: the PC helper, or WebHID in the browser) send no input events: their A,
## 2 (held sideways) or Plus is read here instead, and counts like any controller's press.
var _wii_held: Dictionary = {}


func _poll_wii() -> void:
	for d in WiimoteBridge.present():
		var down := WiimoteBridge.button(d, JOY_BUTTON_A) or WiimoteBridge.button(d, JOY_BUTTON_START)
		if down and not _wii_held.get(d, true):
			_press_start(d)
		_wii_held[d] = down


func _input(event: InputEvent) -> void:
	var device := _device_of(event)
	if device == 0x7fffffff:
		return
	get_viewport().set_input_as_handled()
	_press_start(device)


## Someone pressed start (`device`: their controller, or TAP_ONLY): off to the lobby, with them in it.
func _press_start(device: int) -> void:
	if _leaving:
		if device != TAP_ONLY:
			Net.lobby_input(device, Net.JOIN)  # anyone else pressing on the way out comes along
		return
	_leaving = true
	if device == TAP_ONLY and TouchPad.active():
		device = TouchPad.DEVICE  # (a phone: the on-screen controls are P1)
	if device != TAP_ONLY:
		Net.lobby_input(device, Net.JOIN)
	Sfx.play(&"start")
	_next_jump = INF
	var tw := create_tween()
	for k in 4:
		tw.tween_property(_press, "modulate:a", 1.0, 0.0)
		tw.tween_interval(0.06)
		tw.tween_property(_press, "modulate:a", 0.15, 0.0)
		tw.tween_interval(0.06)
	tw.tween_property(_fade, "color:a", 1.0, 0.3)
	tw.tween_callback(func() -> void:
		Session.lobby_front = true
		Loading.go(LOBBY_SCENE))


## The InputHub device a fresh press belongs to (0x7fffffff when it isn't one):
## Keyboard 2's keys (IJKL and its right-hand keys, arrows, numpad) are keyboard 2, any other key or a click keyboard 1,
## a pad button that pad. Stick and trigger motion doesn't count (drift).
## A finger on a touchscreen (a phone / tablet, the browser build): it starts the game, but joins
## nobody: a phone has no keyboard player, so the controller that presses A in the lobby is P1.
const TAP_ONLY := -0x7ffffffe
static var _touch_ms := -1  # when the screen was last touched


static func _device_of(event: InputEvent) -> int:
	if event is InputEventScreenTouch:
		_touch_ms = Time.get_ticks_msec()
		return TAP_ONLY if event.pressed else 0x7fffffff
	if event is InputEventMouseButton:
		# (the click Godot makes out of a tap, the one the phone's browser makes too, or any click on a
		# touchscreen in the browser: none of them is a keyboard player)
		var from_tap: bool = event.device == InputEvent.DEVICE_ID_EMULATION \
			or (_touch_ms >= 0 and Time.get_ticks_msec() - _touch_ms < 1500) \
			or (OS.has_feature("web") and DisplayServer.is_touchscreen_available())
		if from_tap:
			return TAP_ONLY if event.is_pressed() else 0x7fffffff
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		var k := key.physical_keycode
		return InputHub.KB_B if Bindings.keyboard_two_has(k) else InputHub.KB_A
	var button := event as InputEventJoypadButton
	if button != null and button.pressed:
		return 0x7fffffff if InputHub.is_echo(button.device) else button.device  # (a keyboard's own "pad")
	if event is InputEventMouseButton and event.is_pressed():
		return InputHub.KB_A
	return 0x7fffffff


# ============================================================================
# Helpers
# ============================================================================

func _picture(path: String, y: float, zoom := 1.0) -> TextureRect:
	var r := TextureRect.new()
	if ResourceLoader.exists(path):
		r.texture = load(path)
		var size := r.texture.get_size() * zoom
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.size = size
		_center_picture(r, y)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func _center_picture(r: TextureRect, y: float) -> void:
	r.position = Vector2((_screen_size.x - r.size.x) * 0.5, y - r.size.y * 0.5)


func _rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.size = _screen_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Dark at the top and bottom, clear in the middle band, so the text reads over any map.
static func _vignette() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 0.72, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.5), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.0),
		Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.75)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 4
	t.height = 256
	t.fill_from = Vector2(0, 0)
	t.fill_to = Vector2(0, 1)
	return t

## The game's blessing: a small gold cross and the words, quiet in the corner, and a verse under them.
## Bottom left, its last line just over the screen's edge, however many lines it wraps to.
var _blessing_wide := 0.0

func _place_blessing() -> void:
	var h := get_viewport().get_visible_rect().size.y if is_inside_tree() else _screen_size.y
	var wide := clampf(_screen_size.x * 0.5 - 270.0, 320.0, 760.0)  # (clear of PRESS START and the players line)
	if _blessing_wide != wide:
		_blessing_wide = wide
		for l in _blessing.get_children():
			if l is Label:
				(l as Label).custom_minimum_size.x = wide
		_blessing.size = Vector2(wide, 0.0)
	_blessing.position = Vector2(20.0, h - _blessing.size.y - 12.0)


func _make_blessing() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cross := Control.new()
	cross.custom_minimum_size = Vector2(18, 30)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.draw.connect(func() -> void:
		var ink := Color(0.1, 0.07, 0.04, 0.8)
		var gold := Color(1.0, 0.85, 0.4, 0.9)
		cross.draw_rect(Rect2(6, 2, 7, 27), ink)
		cross.draw_rect(Rect2(0, 8, 19, 7), ink)
		cross.draw_rect(Rect2(7.5, 3.5, 4, 24), gold)
		cross.draw_rect(Rect2(1.5, 9.5, 16, 4), gold))
	row.add_child(cross)
	var words := Hud.make_label(22, Color(1.0, 0.95, 0.8, 0.7))
	words.text = "God bless this game"
	row.add_child(words)
	col.add_child(row)
	if MapFaith.christmas():  # Christmas time: the reason for the season, over the blessing
		var xmas := Hud.make_label(22, Color(1.0, 0.85, 0.45, 0.9))
		xmas.text = "Merry Christmas! Jesus is born.  \"%s\"  - %s" % MapFaith.BORN
		xmas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(xmas)
		col.move_child(xmas, 0)
	var verse := Hud.make_label(18, Color(1.0, 0.95, 0.8, 0.55))
	verse.text = "\"May the LORD bless you and protect you.\"  - Numbers 6:24\nToday: " + Scripture.line(Scripture.of_the_day())
	verse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(verse)
	var notice := Hud.make_label(11, Color(1.0, 0.95, 0.8, 0.4))
	notice.text = Scripture.NOTICE
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(notice)
	return col
