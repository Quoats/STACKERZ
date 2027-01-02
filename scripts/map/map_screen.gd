class_name MapScreen extends CanvasLayer

## The full map (M on an island): every island of the archipelago from above, where they lie on the sea, with
## their levels (cleared, open, locked), houses, pipes and named areas, and where everyone on this island is.
## Zoom with the wheel, + / -, a pinch, or the triggers; look around with the stick, the arrows / WASD, or by dragging;
## Tab / the shoulder buttons glide to the next island, Home / Y back to you; M, Escape or B closes it (and it has
## buttons for a mouse or a finger). What moves (frames, arrows, the reticle) is on a layer of its own over the map, which
## is only drawn again when the view changes; the 3D under it isn't drawn at all meanwhile.
##
## Presentation only, on this machine: while it's open this machine's players stand still (InputHub.map_open: their
## input goes out as nothing pressed, so online every machine still sees the same game).

## Where each island lies on the sea, in map cells (an island is 132 x 90): a winding chain, World 1 to the
## planet. (Kept with the order of Session.WORLDS.)
const LAYOUT := {
	"res://maps/world_1.json": Vector2(0, 0), "res://maps/world_2.json": Vector2(165, -20),
	"res://maps/world_3.json": Vector2(330, 10), "res://maps/dragon_roost.json": Vector2(345, 140),
	"res://maps/wild_west.json": Vector2(180, 160), "res://maps/pirate_cove.json": Vector2(15, 140),
	"res://maps/sunscorch_desert.json": Vector2(30, 275), "res://maps/planet_zorb.json": Vector2(250, 300),
	"res://maps/pet_sanctuary.json": Vector2(211, 86),  # (last: the ones before it are Session.WORLDS, in order)
}
const SANCTUARY := "res://maps/pet_sanctuary.json"  # the pets' island, in the middle of them all: no levels, always open
const GROUND_COL := {"g": Color(0.36, 0.7, 0.28), "f": Color(0.48, 0.74, 0.34), "p": Color(0.78, 0.64, 0.42),
	"t": Color(0.72, 0.7, 0.66), "s": Color(0.92, 0.85, 0.6), "w": Color(0.32, 0.62, 0.9), "b": Color(0.55, 0.38, 0.22),
	"a": Color(0.8, 0.52, 0.2), "n": Color(0.94, 0.95, 0.98), "i": Color(0.72, 0.9, 0.98), "h": Color(0.36, 0.28, 0.46),
	"m": Color(0.3, 0.38, 0.28), "k": Color(0.5, 0.46, 0.46), "l": Color(0.95, 0.42, 0.12), "r": Color(0.55, 0.52, 0.5),
	"d": Color(0.8, 0.52, 0.34), "z": Color(0.56, 0.36, 0.76), "y": Color(0.66, 0.9, 0.96), "c": Color(0.34, 0.3, 0.3),
	"x": Color(1.0, 0.5, 0.1)}
const SEA := Color(0.16, 0.42, 0.7)
const PX := 4.0          # screen pixels per cell at zoom 1
const ZOOM_MIN := 0.35
const ZOOM_MAX := 6.0

static var _textures := {}   # map path -> ImageTexture (built once)
static var _maps := {}       # map path -> MapData
static var _rails := {}      # map path -> MapMinimap.rails_of (built once)
static var _places := {}     # map path -> MapMinimap.places_of
static var _jobs := {}       # map path -> a picture being made a little at a time (warm)
static var _stale := {}      # map path -> true: its picture is out of date (edited, played again) - made afresh, kept till then

var host: Node               # the WorldMap
var view: Control
var zoom := 1.4
var centre := Vector2.ZERO   # the map point (in cells, sea coordinates) in the middle of the screen
var _drag := false
var _press := Vector2.INF                    # where the mouse went down (INF: it's moved since, or it's up)
var _focus := -1                             # the island picked
var _goal := Vector2.INF                     # where the view is gliding (INF: nowhere): looking round or zooming stops it
var _touches := {}                           # finger -> where (two: a pinch)
var _mouse_was := Input.MOUSE_MODE_VISIBLE   # (the island hides the pointer for mouse look: shown here, put back after)
var _hover := -1                             # the island under the pointer (or the pad's reticle)
var _pad_used := false                       # looking round with a stick or keys: the reticle in the middle points
var _by_pad := false
var _t := 0.0
var _isles: Control
var _live: Control                           # what moves, over the still map
var _sig := 0                                # what the still map was last drawn for
var _titles := {}                            # map path -> its name on the map
var _taken: Array[Rect2] = []                # words drawn so far: no two over each other
var _font: Font
var _hint: Label
var _was_3d := false


func _init(p_host: Node) -> void:
	host = p_host
	layer = 60


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = SEA.darkened(0.35)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	view = Control.new()
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.draw.connect(_draw_map)
	view.gui_input.connect(_on_gui)
	add_child(view)
	_font = LuckyArt.font()
	_live = Control.new()
	_live.set_anchors_preset(Control.PRESET_FULL_RECT)
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.draw.connect(_draw_live)
	add_child(_live)
	_build_ui()
	_isles = Control.new()  # (the islands' pictures and the bridges, under the rest: the coast's sharp edge is a shader's)
	_isles.set_anchors_preset(Control.PRESET_FULL_RECT)
	_isles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_isles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_isles.material = _coast_material()
	_isles.draw.connect(_draw_isles)
	add_child(_isles)
	move_child(_isles, view.get_index())
	for p: String in LAYOUT:  # (made ahead, a little a frame, while the island's played: warm. Any not done yet: now)
		if not _textures.has(p) and _island(p) != null:
			_step_job(p)
	centre = _here()
	InputHub.map_open = true
	var vp := get_viewport()  # (all of the screen is the map: the island under it isn't drawn)
	_was_3d = not vp.disable_3d
	vp.disable_3d = true
	_mouse_was = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## A dark strip along the bottom with what to press on what's being used, and the buttons on the right.
func _build_ui() -> void:
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", UiKit.box(Color(0.04, 0.06, 0.12, 0.78), Color.TRANSPARENT, 0, 0, 8))
	strip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint = UiKit.hint("")
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strip.add_child(_hint)
	add_child(strip)
	var row := VBoxContainer.new()
	row.name = "MapButtons"
	row.add_theme_constant_override("separation", 10)
	for b: Array in [["Close", close], ["+", func() -> void: _zoom_at(1.3, view.size * 0.5)], ["-", func() -> void: _zoom_at(1.0 / 1.3, view.size * 0.5)],
			["Me", _home], ["Travel", _travel]]:
		var btn := UiKit.button(b[0], b[1])
		btn.custom_minimum_size.x = 96
		row.add_child(btn)
	add_child(row)
	var safe := Session.safe_insets()
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -18.0 - safe.z
	row.offset_left = row.offset_right
	row.offset_top = 18.0 + safe.y
	_show_hint()


func _show_hint() -> void:
	var words := "Wheel or + / -: zoom     Drag or WASD: look around     Tab or click: pick an island     Enter: travel there     Home: back to you     M: close"
	if Session.phone_web():
		words = "Drag: look around     Pinch: zoom     Tap an island, then Travel"
	elif _pad_used and _by_pad:
		words = "Stick: look around     Triggers: zoom     LB / RB: next island     A: travel there     Y: back to you     B: close"
	if _hint.text != words:
		_hint.text = words


func _exit_tree() -> void:
	if _was_3d:
		get_viewport().disable_3d = false
	InputHub.map_open = false
	Input.mouse_mode = _mouse_was


static func _island(p: String) -> MapData:  # (loaded once: the horizon and this map share them)
	if _maps.get(p) == null:  # (a host only sends the islands its own leads to: the rest are this machine's)
		_maps[p] = MapData.load_file(p, not Content.exists(p) and FileAccess.file_exists(p))
	return _maps[p]


## An island seen from straight above: each cell its ground's colour, lit from the north-west by its slope and a
## little lighter the higher it stands; the sea left clear.
## The island from above, SUB pixels a cell: one lit pixel a cell (its ground, lit by its slope as the 3D sun lights
## it), the sea's pixels given their shore's colour (clear), then smoothed up to SUB a cell by the engine (bilinear):
## the ground blends from cell to cell and the coast comes out rounded, at about the cost of the one-a-cell picture.
const SUB := 5


static func _picture(m: MapData) -> ImageTexture:
	if m.ready_made.has("picture"):  # (made ahead: IslandBake)
		return ImageTexture.create_from_image(Image.create_from_data(m.width, m.depth, false, Image.FORMAT_RGBA8, m.ready_made.picture))
	var job := _new_job(m)
	_job_rows(job, Time.get_ticks_usec() + (1 << 40))
	return job.tex


## Makes the islands' pictures ahead, a little each frame (WorldMap calls it while an island's played): about
## `budget_usec` of work, then it stops till next time. True once every one is made (and its paths). Opening the
## full map then costs nothing: it made them all at once, and froze for seconds (about a second an island on a PC).
static func warm(budget_usec: int) -> bool:
	var until := Time.get_ticks_usec() + budget_usec
	for p: String in LAYOUT:
		if _textures.has(p) and not _stale.has(p) and _rails.has(p):
			continue
		var m := _island(p)
		if m == null:
			continue
		if _textures.has(p) and not _stale.has(p):
			_rails[p] = MapMinimap.rails_of(m)
			_places[p] = MapMinimap.places_of(m)
		elif not _step_job(p, until):
			return false
		if Time.get_ticks_usec() >= until:
			return false
	return true


## The picture of `p` some rows further on (till `until`, usec; -1: to the end); true once it's made.
static func _step_job(p: String, until := -1) -> bool:
	var job: Dictionary = _jobs.get(p, {})
	var made := IslandBake.picture(_maps[p]) if job.is_empty() else PackedByteArray()
	if not made.is_empty():  # (every export ships them: nothing to draw)
		_textures[p] = ImageTexture.create_from_image(Image.create_from_data(_maps[p].width, _maps[p].depth, false, Image.FORMAT_RGBA8, made))
		_stale.erase(p)
		return true
	if job.is_empty() or not is_same(job.m, _maps.get(p)):
		job = _new_job(_maps[p])
		_jobs[p] = job
	if not _job_rows(job, until if until >= 0 else Time.get_ticks_usec() + (1 << 40)):
		return false
	_textures[p] = job.tex
	_jobs.erase(p)
	_stale.erase(p)
	return true


## An island's picture is out of date (WorldMap: it was edited, or it's being played again): made afresh, the old
## one shown till then.
static func refresh(p: String) -> void:
	_stale[p] = true
	_jobs.erase(p)
	_rails.erase(p)
	_places.erase(p)


static func _new_job(m: MapData) -> Dictionary:
	var img := Image.create(m.width, m.depth, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var land := PackedByteArray()
	land.resize(m.width * m.depth)
	return {m = m, img = img, land = land, z = 0, stage = 0, tex = null}


## One lit pixel a cell (its ground, lit by its slope as the 3D sun lights it), then the sea's pixels next to land
## given their shore's colour (still clear, so the smoothing doesn't darken the coast). Drawn smoothed (bilinear)
## with a sharp edge where it's half clear (_coast_material): the ground blends cell to cell, the coast comes out
## round. A row at a time till `until` (usec); true when done.
static func _job_rows(job: Dictionary, until: int) -> bool:
	var m: MapData = job.m
	var img: Image = job.img
	var land: PackedByteArray = job.land
	var w := m.width
	var d := m.depth
	while int(job.stage) < 2:
		var z: int = job.z
		if int(job.stage) == 0:
			for x in w:
				var g := m.ground_at(x, z)
				if g == ".":
					continue
				# (its own height and the relief at its corners: plain reads - MapData.corners worked out every one
				# of an island's 12000 the first time, near a second an island; a picture this size can't tell)
				var h := float(m.floor_height(x, z))
				var k0 := h + m.relief_at(x, z)
				var k1 := h + m.relief_at(x + 1, z)
				var k2 := h + m.relief_at(x + 1, z + 1)
				var k3 := h + m.relief_at(x, z + 1)
				var lit := (k0 + k3 - k1 - k2) * 0.05 + (k0 + k1 + k2 + k3) * 0.25 * 0.01
				var c: Color = GROUND_COL.get(g, Color(0.5, 0.6, 0.4))
				var hi := m.height_at(x, z)
				var cliff := false  # (a sheer drop to a neighbour: rock, as the 3D cliffs are)
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if m.has_land(x + o.x, z + o.y) and absi(hi - m.height_at(x + o.x, z + o.y)) >= 3:
						cliff = true
						break
				if cliff and g != "w":
					c = GROUND_COL["r"]
				c = c.lightened(clampf(lit, 0.0, 0.5)) if lit > 0.0 else c.darkened(clampf(-lit, 0.0, 0.5))
				img.set_pixel(x, z, c)
				land[z * w + x] = 1
		else:
			for x in w:
				if land[z * w + x] == 1:
					continue
				var sum := Color(0, 0, 0, 0)
				var n := 0
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var xx := x + o.x
					var zz := z + o.y
					if xx >= 0 and zz >= 0 and xx < w and zz < d and land[zz * w + xx] == 1:
						sum += img.get_pixel(xx, zz)
						n += 1
				if n > 0:
					var c := sum / float(n)
					img.set_pixel(x, z, Color(c.r, c.g, c.b, 0.0))
		job.z = z + 1
		if int(job.z) >= d:
			job.z = 0
			job.stage = int(job.stage) + 1
		if Time.get_ticks_usec() >= until:
			break
	if int(job.stage) < 2:
		return false
	job.tex = ImageTexture.create_from_image(img)
	return true


## The islands' pictures drawn smoothed, the coast cut sharp where they're half clear. (It was an enlarged copy with
## every pixel's clearness snapped by hand: most of the second each island took.)
static var _coast_mat: ShaderMaterial


static func _coast_material() -> ShaderMaterial:
	if _coast_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	COLOR = vec4(t.rgb * COLOR.rgb, step(0.5, t.a) * COLOR.a);  // (a line has no texture: white, all there)
}
"""
		_coast_mat = ShaderMaterial.new()
		_coast_mat.shader = sh
	return _coast_mat


func _here() -> Vector2:
	var off: Vector2 = LAYOUT.get(_path(), Vector2.ZERO)
	for p in host.players:
		if host._is_mine(p.slot):
			return off + Vector2(p.global_position.x, p.global_position.z) / MapData.CELL
	return off + Vector2(66, 45)


func _path() -> String:
	return str(host.map.path)


func _to_screen(at: Vector2) -> Vector2:
	return view.size * 0.5 + (at - centre) * PX * zoom


func _process(delta: float) -> void:
	_t += delta
	if host._leaving or host._beam != 0:  # (everyone's off somewhere: a level picked, a fast travel)
		close()
		return
	var keys := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	keys += Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	var pan := Vector2.ZERO
	for d in Input.get_connected_joypads():
		var stick := Vector2(Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.2:
			pan += stick
			_by_pad = true
		var trig := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
		if absf(trig) > 0.15:
			_by_pad = true
			_pad_used = true
			_zoom_at(1.0 + trig * delta * 2.0, view.size * 0.5)
	if pan == Vector2.ZERO and keys != Vector2.ZERO:
		pan = keys
		_by_pad = false
	if pan.length() > 0.0:
		look_by(pan.limit_length(1.0) * delta * 260.0 / zoom)
		_pad_used = true
		_hover = _island_at(view.size * 0.5)
		if _hover >= 0:
			_focus = _hover
	if _goal != Vector2.INF:
		centre = centre.lerp(_goal, 1.0 - exp(-8.0 * delta))
		if centre.distance_to(_goal) < 0.2:
			_goal = Vector2.INF
	_show_hint()
	var sig := [centre, zoom, view.size, _textures.size(), _rails.size(), _stale.size()].hash()
	if sig != _sig:
		_sig = sig
		view.queue_redraw()
		_isles.queue_redraw()
	_live.queue_redraw()


## Looks round by `by` (in cells): never off the archipelago, and it stops any glide.
func look_by(by: Vector2) -> void:
	_goal = Vector2.INF
	var all := _bounds()
	centre = (centre + by).clamp(all.position, all.end)


static var _all := Rect2()

static func _bounds() -> Rect2:
	if _all.size == Vector2.ZERO:
		for p: String in LAYOUT:
			var m := _island(p)
			var r := Rect2(LAYOUT[p], Vector2(m.width, m.depth) if m != null else Vector2(132, 90))
			_all = r if _all.size == Vector2.ZERO else _all.merge(r)
	return _all


func _unhandled_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo:
		match k.keycode:
			KEY_M, KEY_ESCAPE:
				close()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_zoom_at(1.25, view.size * 0.5)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_at(1.0 / 1.25, view.size * 0.5)
			KEY_TAB:
				_next(-1 if k.shift_pressed else 1)
			KEY_HOME:
				_home()
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_travel()
	if k != null and is_inside_tree():
		get_viewport().set_input_as_handled()
	var jb := e as InputEventJoypadButton
	if jb != null and jb.pressed:
		_by_pad = true
		match jb.button_index:
			JOY_BUTTON_B, JOY_BUTTON_BACK:
				close()
			JOY_BUTTON_RIGHT_SHOULDER:
				_next(1)
			JOY_BUTTON_LEFT_SHOULDER:
				_next(-1)
			JOY_BUTTON_Y:
				_home()
			JOY_BUTTON_A:
				_travel()
		get_viewport().set_input_as_handled()


func _home() -> void:
	_focus = LAYOUT.keys().find(_path())
	_goal = _here()


func _next(step: int) -> void:
	var keys := LAYOUT.keys()
	if _focus < 0:
		_focus = keys.find(_path())
	_focus = posmod(_focus + step, keys.size())
	_goal = _middle(_focus)
	Sfx.play(&"ui_move")


func _middle(i: int) -> Vector2:
	var p: String = LAYOUT.keys()[i]
	var m: MapData = _maps.get(p)
	return LAYOUT[p] + (Vector2(m.width, m.depth) * 0.5 if m != null else Vector2(66, 45))


func _on_gui(e: InputEvent) -> void:
	var st := e as InputEventScreenTouch
	if st != null:
		if st.pressed:
			_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() > 1:
			_drag = false
			_press = Vector2.INF
		return
	var sd := e as InputEventScreenDrag
	if sd != null:
		if _touches.size() == 2 and _touches.has(sd.index):  # (a pinch: about the middle of the two fingers)
			var other: Vector2 = _touches.values()[0] if _touches.keys()[1] == sd.index else _touches.values()[1]
			var was: Vector2 = _touches[sd.index]
			_zoom_at(clampf(sd.position.distance_to(other) / maxf(was.distance_to(other), 1.0), 0.5, 2.0), (sd.position + other) * 0.5)
			look_by((was - sd.position) * 0.5 / (PX * zoom))
		_touches[sd.index] = sd.position
		return
	var pinch := e as InputEventMagnifyGesture
	if pinch != null:
		_zoom_at(pinch.factor, pinch.position)
	var mb := e as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_at(1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_at(1.0 / 1.15, mb.position)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = _touches.size() < 2
				_press = mb.position
				if mb.double_click and _island_at(mb.position) >= 0:
					_focus = _island_at(mb.position)
					_press = Vector2.INF
					_travel()
			else:  # (let go where it went down: a click, which picks the island there. A drag only looked round)
				_drag = false
				if _press != Vector2.INF and _island_at(mb.position) >= 0:
					_focus = _island_at(mb.position)
					Sfx.play(&"ui_move")
				_press = Vector2.INF
	var mm := e as InputEventMouseMotion
	if mm != null:
		if mm.relative != Vector2.ZERO:
			_pad_used = false
		_hover = _island_at(mm.position)
		if _drag and _touches.size() < 2:
			if _press != Vector2.INF and mm.position.distance_to(_press) > 8.0:
				_press = Vector2.INF
			look_by(-mm.relative / (PX * zoom))


## The island under a point on the screen (-1: the sea).
func _island_at(screen: Vector2) -> int:
	var at := centre + (screen - view.size * 0.5) / (PX * zoom)
	var keys := LAYOUT.keys()
	for i in keys.size():
		var m: MapData = _maps.get(keys[i])
		if m != null and Rect2(LAYOUT[keys[i]], Vector2(m.width, m.depth)).has_point(at):
			return i
	return -1


func _zoom_at(f: float, at: Vector2) -> void:  # (the point under the mouse stays put)
	_goal = Vector2.INF
	var before := centre + (at - view.size * 0.5) / (PX * zoom)
	zoom = clampf(zoom * f, ZOOM_MIN, ZOOM_MAX)
	centre = (before - (at - view.size * 0.5) / (PX * zoom)).clamp(_bounds().position, _bounds().end)


## Fast travel to the picked island (Tab / a click), when it's open: the map closes and everyone beams off
## (WorldMap.ask_travel: through the host online). A locked one says so.
func _travel() -> void:
	if _focus < 0:
		return
	var to: String = LAYOUT.keys()[_focus]
	if to == _path():
		close()
		return
	var w := Session.world_number_of_map(to) - 1
	if to != SANCTUARY and (w < 0 or not WorldMap_open(w)):
		host.hud.flash("Clear more levels to open %s" % (Session.WORLDS[w].name if w >= 0 else "it"), 1.8, null, Hud.BAD)
		Sfx.play(&"ui_back")
		return
	close()
	host.ask_travel(to)


static func WorldMap_open(w: int) -> bool:  # (the worlds you can fast travel to: their first level open)
	var first := 0
	for k in Session.WORLDS.size():
		if k == w:
			return first < Net.unlocked() or Session.map_unlock_all
		first += (Session.WORLDS[k].levels as Array).size()
	return false


func close() -> void:
	if is_queued_for_deletion():
		return
	InputHub.map_open = false
	Input.mouse_mode = _mouse_was
	for p in host.players:  # (the button that closed it, or picked an island, isn't a jump or a pause too: let go first)
		if host._is_mine(p.slot) and host._devices.has(p.slot):
			InputHub.chat_devices[int(host._devices[p.slot])] = Time.get_ticks_msec() + 1500
	if _was_3d and is_inside_tree():
		get_viewport().disable_3d = false
	queue_free()


# --- drawing ------------------------------------------------------------------------

## Under the rest: the bridges, then each island's picture (_coast_material: smoothed, the coast cut sharp).
func _draw_isles() -> void:
	var here := _path()
	for p: String in LAYOUT:  # the bridges first, under the islands
		var m: MapData = _maps.get(p)
		if m == null:
			continue
		for n: Dictionary in m.nodes:
			var to := str(n.get("to", ""))
			if str(n.get("kind", "")) != "bridge" or not LAYOUT.has(to) or _maps.get(to) == null:
				continue
			for o: Dictionary in (_maps[to] as MapData).nodes:
				if str(o.get("kind", "")) == "bridge" and str(o.get("to", "")) == p:
					var a := _to_screen(LAYOUT[p] + Vector2(m.node_cell(n)) + Vector2(0.5, 0.5))
					var b := _to_screen(LAYOUT[to] + Vector2((_maps[to] as MapData).node_cell(o)) + Vector2(0.5, 0.5))
					_isles.draw_line(a, b, Color(0.25, 0.15, 0.06), clampf(6.0 * zoom, 4.0, 22.0))
					_isles.draw_line(a, b, Color(0.62, 0.42, 0.22), clampf(4.0 * zoom, 2.5, 16.0))
	for p: String in LAYOUT:
		var m: MapData = _maps.get(p)
		var tex: ImageTexture = _textures.get(p)
		if m == null or tex == null:
			continue
		var r := Rect2(_to_screen(LAYOUT[p]), Vector2(m.width, m.depth) * PX * zoom)
		if not r.intersects(Rect2(Vector2.ZERO, view.size)):
			continue
		_isles.draw_texture_rect(tex, r, false, Color(1, 1, 1, 1) if p == here else Color(0.82, 0.82, 0.86))


func _draw_map() -> void:
	var here := _path()
	var screen := Rect2(Vector2.ZERO, view.size)
	var labels: Array = []  # [at, words, size, colour]: drawn after every island's shapes (text breaks the batch), what matters most first
	_taken.clear()
	for p: String in LAYOUT:
		var m: MapData = _maps.get(p)
		if m == null or _textures.get(p) == null:
			continue
		var off: Vector2 = LAYOUT[p]
		var r := Rect2(_to_screen(off), Vector2(m.width, m.depth) * PX * zoom)
		if not r.grow(60.0).intersects(screen):
			continue
		if p == here:
			view.draw_rect(r.grow(4), Color(1, 0.86, 0.3, 0.8), false, 3.0)
		# its paths in their colours and a pin for each place, as on the minimap (MapMinimap draws them both)
		if not _rails.has(p):
			_rails[p] = MapMinimap.rails_of(m)
			_places[p] = MapMinimap.places_of(m)
		var lw := clampf(PX * zoom * 0.7, 1.5, 8.0)
		for rl: Array in _rails[p]:
			var pts: PackedVector2Array = rl[0]
			var col := MapBuilder.path_colour(rl[1], m.is_unlocked(rl[1]))
			var a := _to_screen(off + pts[0])
			for i in range(1, pts.size()):
				var b := _to_screen(off + pts[i])
				if i + 1 < pts.size() and a.distance_squared_to(b) < 9.0:
					continue  # (zoomed out: bits shorter than their own width)
				Batch2D.line(view, a, b, col, lw)
				a = b
		var ps := clampf(zoom, 0.8, 2.4)
		for pl: Array in _places[p]:
			var at := _to_screen(off + (pl[0] as Vector2))
			if not screen.grow(30.0).has_point(at):
				continue
			MapMinimap.pin(view, m, at, pl[1], pl[2], ps)
			if zoom > 1.1 and pl[1] == "level":
				labels.append([at + Vector2(0, -5.5 * ps - 8.0), str((pl[2] as Dictionary).get("id", "")), 15, Color.WHITE])
		if zoom > 1.7:  # its named areas (zoomed in)
			for a: Variant in m.places():
				if a is Array and (a as Array).size() >= 4:
					labels.append([_to_screen(off + Vector2(float(a[1]), float(a[2]))), str(a[0]), 14, Color(1, 1, 1, 0.8)])
		labels.push_front([_to_screen(off + Vector2(m.width * 0.5, -6.0)), _title(p, m), int(clampf(17.0 * sqrt(zoom), 14.0, 34.0)), Color(1, 0.95, 0.75)])
	for lb: Array in labels:
		_text(view, lb[0], lb[1], lb[2], lb[3], true)


## "WORLD 3  Haunted Hollow": worked out once.
func _title(p: String, m: MapData) -> String:
	if not _titles.has(p):
		var w := Session.WORLDS.find_custom(func(wd: Dictionary) -> bool: return m.nodes.any(func(n: Dictionary) -> bool: return wd.levels.has(str(n.get("level", "")))))
		_titles[p] = "WORLD %d  %s" % [w + 1, m.name] if w >= 0 else m.name
	return _titles[p]


## What moves, every frame: the frames round the island picked and the one pointed at, everyone on this island, the reticle.
func _draw_live() -> void:
	var here := _path()
	var keys := LAYOUT.keys()
	for i: int in ([_hover, _focus] if _hover != _focus else [_focus]):
		if i < 0:
			continue
		var p: String = keys[i]
		var m: MapData = _maps.get(p)
		if m == null:
			continue
		var r := Rect2(_to_screen(LAYOUT[p]), Vector2(m.width, m.depth) * PX * zoom)
		if i != _focus:
			_live.draw_rect(r.grow(6), Color(1, 1, 1, 0.45), false, 3.0)
			continue
		_live.draw_rect(r.grow(8), Color(1, 1, 1, 0.6 + 0.4 * sin(_t * 5.0)), false, 4.0)
		var wn := Session.world_number_of_map(p) - 1
		var can := p == here or p == SANCTUARY or (wn >= 0 and WorldMap_open(wn))
		var go := "Travel button: go here" if Session.phone_web() else ("A: travel here" if _by_pad else "Enter: travel here")
		var at := _to_screen(LAYOUT[p] + Vector2(m.width * 0.5, m.depth + 8.0))
		at = at.clamp(Vector2(140, 90), view.size - Vector2(140, 70))  # (its words always on the screen)
		_text(_live, at, "You're here" if p == here else (go if can else "Locked: clear more levels"), 20,
			Color(0.6, 1.0, 0.6) if can else Color(1.0, 0.6, 0.5))
	if _pad_used:  # the reticle
		var c := view.size * 0.5
		_live.draw_arc(c, 14.0, 0.0, TAU, 24, Color(0, 0, 0, 0.7), 5.0)
		_live.draw_arc(c, 14.0, 0.0, TAU, 24, Color(1, 1, 1, 0.95), 2.5)
		for dd: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_live.draw_line(c + dd * 18.0, c + dd * 28.0, Color(1, 1, 1, 0.95), 2.5)
	# everyone on this island: an arrow each in their colour, the way they face (as on the minimap)
	var off_here: Vector2 = LAYOUT.get(here, Vector2.ZERO)
	var ss := clampf(zoom, 1.0, 2.2) * (1.0 + 0.12 * sin(_t * 6.0))
	for p in host.players:
		var at := _to_screen(off_here + Vector2(p.global_position.x, p.global_position.z) / MapData.CELL)
		var face: Vector3 = p.get("face_dir")
		var dir := Vector2(face.x, face.z)
		MapMinimap.arrow(_live, at, dir.normalized() if dir.length() > 0.01 else Vector2(0, -1), Session.look_color(int(p.color)), ss)
	for p in host.players:
		var col: Color = Session.look_color(int(p.color))
		_text(_live, _to_screen(off_here + Vector2(p.global_position.x, p.global_position.z) / MapData.CELL) + Vector2(0, -12.0 * ss - 4.0),
			Session.tag_of(p.slot), 15, col.lightened(0.4))


## Words centred over `at`, outlined. `apart`: not over any drawn so far this way.
func _text(on: Control, at: Vector2, s: String, size: int, col: Color, apart := false) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var from := at - Vector2(w * 0.5, 0)
	if apart:
		var box := Rect2(from - Vector2(2, size * 0.8), Vector2(w + 4.0, size))
		for r in _taken:
			if r.intersects(box):
				return
		_taken.append(box)
	on.draw_string_outline(_font, from, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, 0.85))
	on.draw_string(_font, from, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
