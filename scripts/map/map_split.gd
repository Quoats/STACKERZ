class_name MapSplit extends Node
## Splitscreen on an island, in a level's 3D part and in an open party arena: with two or more people on this machine,
## each has their own window, all the time - left / right for two, then quarters and rows (up to 8), in slot order. A
## window never merges, moves or changes size while the same people play, wherever they are: nothing is made anew
## mid-game. (Online, the other machines' players show in lenses: MapLens. More than 8 people here: the 9th on share
## a window, the 9th with the first and so on, which pulls back to hold both.)
## Each window is a viewport just its own size, its camera following its own player and turned only by them (turn()).
## While they show, the screen's own 3D isn't drawn. The map's camera still sits where the first window's does, with
## the whole screen's picture shifted to match, so whatever asks it where something shows gets the right answer.
## Each window's cards go to its part of the screen (Hud.float_cards).
## Presentation only: it moves cameras, never anyone in the game.

const MAX_VIEWS := 8
const LINE_PX := 5.0     # the line between two windows (half its width, at 1080p)
const SKY_DIST := 4.0    # looking up at the sky, a window's camera draws in this close (never inside its player's head:
                         # they'd have to be hidden, and the others' windows show them too)

## The windows' cameras this frame (MapEnemies / MapProps / the followers choose model or billboard by the nearest one).
static var cameras: Array[Camera3D] = []

var host: Node             # the WorldMap
var camera: Camera3D       # its camera
var active := false        # split now (two or more people here, and nothing else holding the camera)
var cells: Array[Rect2] = []        # each window's box of the screen (pixels)
var groups: Array = []     # each window's players (Array[MapPlayer]): one, or more past MAX_VIEWS
var shared := {}           # slot -> true: shares a window (off its edge, they get a lens: MapLens)
var _views: Array = []     # [SubViewport, Camera3D, TextureRect] for each window
## Each player's own camera yaw (radians, absolute; the first window's is the map camera's cam_yaw): turned only by
## them (turn()), so their stick means the way their view looks.
var _abs := {}             # slot -> yaw
var _pitch := {}           # slot -> their own view's tilt (as cam_pitch)
var _own := {}             # slot -> true: turns a view of their own (not the map camera's)
var _cam := {}             # window's first slot -> [target, distance]: its camera's smoothed follow
var _zk := {}              # window's first slot -> its own zoom, eased on its own
var _ups := {}             # window's first slot -> its view's up
var _layer: CanvasLayer
var _lines: Lines
var _held_3d := false      # the screen's own 3D is off, by this


func _init(world_map: Node, cam: Camera3D) -> void:
	host = world_map
	camera = cam
	name = "Split"


func _exit_tree() -> void:
	cameras.clear()
	Sfx.ears.clear()
	if _held_3d:
		_held_3d = false
		get_viewport().disable_3d = false


## The windows for `people` (this machine's, in slot order): one each, those past MAX_VIEWS sharing.
static func windows(people: Array[MapPlayer]) -> Array:
	var list := people.duplicate()
	list.sort_custom(func(a: MapPlayer, b: MapPlayer) -> bool: return a.slot < b.slot)
	var out: Array = []
	for i in list.size():
		if i < MAX_VIEWS:
			out.append([list[i]])
		else:
			(out[i % MAX_VIEWS] as Array).append(list[i])
	return out


## The zoom window `key` uses: its own player's setting (Session.zoom_of), eased on its own - so another player's
## zooming never moves it.
func _zoom_of(key: int, dt: float) -> float:
	var want := StageCamera.extra_zoom(key)
	var z := lerpf(float(_zk.get(key, want)), want, 1.0 - exp(-StageCamera.zoom_rate() * dt))
	_zk[key] = z
	return z


## This player's camera turn on top of the map camera's (their own view's way round).
func yaw_delta(slot: int) -> float:
	return wrapf(float(_abs[slot]) - float(host.cam_yaw), -PI, PI) if active and _abs.has(slot) else 0.0


## Can this player turn a view of their own (not the map camera's)?
func owns_view(slot: int) -> bool:
	return active and _own.has(slot)


## `slot` turns the camera by `d`: their own window's (true), else false - the map camera turns (the caller's
## cam_yaw: the first window), and nobody else's view moves with it.
func turn(slot: int, d: float) -> bool:
	if not owns_view(slot):
		return false
	var y := wrapf(float(_abs.get(slot, host.cam_yaw)) + d, -PI, PI)
	for p: MapPlayer in groups[part_of(slot)]:
		_abs[p.slot] = y
	return true


## `slot` tilts the camera up or down by `d`: their own window's (true), else false (the map camera tilts).
func tilt(slot: int, d: float, lo: float, hi: float) -> bool:
	if not owns_view(slot):
		return false
	var v := clampf(float(_pitch.get(slot, host.cam_pitch)) + d, lo, hi)
	for p: MapPlayer in groups[part_of(slot)]:
		_pitch[p.slot] = v
	return true


## Window `i` of `n` as a box of the screen: left / right, then one and two, quarters, two rows.
static func cell(n: int, i: int, size: Vector2) -> Rect2:
	if n < 2:
		return Rect2(Vector2.ZERO, size)
	if n == 2:
		return Rect2(Vector2(size.x * 0.5 * i, 0.0), Vector2(size.x * 0.5, size.y))
	if n == 3:
		return Rect2(0.0, 0.0, size.x * 0.5, size.y) if i == 0 else Rect2(size.x * 0.5, size.y * 0.5 * (i - 1), size.x * 0.5, size.y * 0.5)
	var top := ceili(n / 2.0)
	var row := 0 if i < top else 1
	var w := size.x / (top if row == 0 else n - top)
	return Rect2(w * (i if row == 0 else i - top), size.y * 0.5 * row, w, size.y * 0.5)


## Which window player `slot` has (0 with one view).
func part_of(slot: int) -> int:
	for i in groups.size():
		for p: MapPlayer in groups[i]:
			if p.slot == slot:
				return i
	return 0


## Has player `slot` a window all to themselves (its camera always on them, however fast they went somewhere)?
func has_window(slot: int) -> bool:
	return active and not shared.has(slot) and groups.any(func(g: Array) -> bool: return (g[0] as MapPlayer).slot == slot)


## A window's players' spread (world units): how far out its camera needs to be for them all.
static func spread_of(g: Array) -> float:
	var box := AABB((g[0] as MapPlayer).global_position, Vector3.ZERO)
	for p: MapPlayer in g:
		box = box.expand(p.global_position)
	return maxf(box.size.x, box.size.z * 1.4)


static func middle_of(g: Array) -> Vector3:
	var at := Vector3.ZERO
	for p: MapPlayer in g:
		at += p.global_position
	return at / g.size()


## Each frame, once the map's camera is placed: the windows' cameras, pictures and cards. `people`: this machine's own,
## in the game or out of it for now (their window stays). `on`: this is a time for it (nothing else holding the camera).
func update(people: Array[MapPlayer], on: bool, dt: float) -> void:
	if people.size() < 2 or camera == null:
		_end()
		return
	if not on:
		_off()
		return
	var size := host.get_viewport().get_visible_rect().size
	var jolt := Vector2(camera.h_offset, camera.v_offset)
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	if not active:
		_cam.clear()
		_ups.clear()
	active = true
	groups = windows(people)
	var n := groups.size()
	cells.clear()
	for i in n:
		cells.append(cell(n, i, size))
	shared.clear()
	_own.clear()
	for i in n:
		_whose_view(i)
	while _views.size() < n:
		_views.append(_new_view())
	cameras.clear()
	var heard: Array[Transform3D] = []
	var eyes := PackedVector3Array()
	var seen := PackedVector3Array()
	var keep := {}
	var half := tan(deg_to_rad(camera.fov * 0.5))
	for i in n:
		var xf := _place(i, dt, keep)
		var look: Vector3 = (keep[(groups[i][0] as MapPlayer).slot] as Array)[0]
		var up: Vector3 = _ups[(groups[i][0] as MapPlayer).slot]
		heard.append(Transform3D(xf.basis, host.ear_spot(look + up * 0.5, xf.origin)))
		eyes.append(xf.origin)
		seen.append((groups[i][0] as MapPlayer).global_position + Vector3(0, 0.7, 0))
		if i == 0:  # (the map's own: the whole screen's picture, what's straight ahead in the first window's middle)
			camera.global_transform = xf
			camera.set_meta(&"up", up)
			var shift := (size * 0.5 - cells[0].get_center()) * (2.0 * half / size.y) * camera.near * Vector2(1, -1)
			camera.set_frustum(2.0 * camera.near * half, shift, camera.near, camera.far)
		var vc: Camera3D = _views[i][1]
		vc.global_transform = xf
		vc.set_meta(&"up", up)
		vc.fov = rad_to_deg(2.0 * atan(half * cells[i].size.y / size.y))  # (as big as on the whole screen, only less of it)
		vc.near = camera.near
		vc.far = camera.far
		vc.h_offset = jolt.x
		vc.v_offset = jolt.y
		vc.cull_mask = camera.cull_mask
		cameras.append(vc)
	_cam = keep
	host.hear_from(heard)
	MapBuilder.see_from(eyes, seen)
	_show(size)
	_cards(size)


## Whose stick turns window `i`: the first is the map camera's; the others keep (or take up) their own way round.
func _whose_view(i: int) -> void:
	var g: Array = groups[i]
	if g.size() > 1:
		for p: MapPlayer in g:
			shared[p.slot] = true
	if i == 0:
		for p: MapPlayer in g:
			_abs.erase(p.slot)
			_pitch.erase(p.slot)
		return
	var first := (g[0] as MapPlayer).slot
	var y := float(_abs.get(first, host.cam_yaw))
	var tip := float(_pitch.get(first, maxf(float(host.cam_pitch), host.PITCH_MIN)))
	for p: MapPlayer in g:
		_abs[p.slot] = y
		_pitch[p.slot] = tip
		_own[p.slot] = true


## Where window `i`'s camera goes this frame, following its player (WorldMap.view_aim: a course's look ahead, a boss).
func _place(i: int, dt: float, keep: Dictionary) -> Transform3D:
	var g: Array = groups[i]
	var key := (g[0] as MapPlayer).slot
	var who: Array = host.watched(g)  # (out of it for now: whoever's still in)
	var yaw := float(host.cam_yaw) if i == 0 else float(_abs[key])
	var aim: Array = host.view_aim(middle_of(who), spread_of(who), yaw)
	if bool(aim[2]):  # (up the lava's tower: side-on, low, as the map's own camera)
		var e := 1.0 - exp(-3.0 * dt)
		yaw = lerp_angle(yaw, 0.0, e)
		if i > 0:
			for p: MapPlayer in g:
				_abs[p.slot] = yaw
				_pitch[p.slot] = lerpf(float(_pitch[p.slot]), host.TOWER_PITCH, e)
	var follow: Array = _cam.get(key, [aim[0], aim[1]])
	var at: Vector3 = (follow[0] as Vector3).lerp(aim[0], 1.0 - exp(-6.0 * dt))
	var far: float = lerpf(float(follow[1]), float(aim[1]), 1.0 - exp(-2.5 * dt))
	keep[key] = [at, far]
	var d := far / maxf(_zoom_of(key, dt), 0.1) * HitchLog.far
	var tip := float(host.cam_pitch) if i == 0 else float(_pitch[key])
	var pitch := maxf(tip, host.PITCH_MIN)
	var gaze := maxf(host.PITCH_MIN - tip, 0.0)  # (tilted further: it looks up from there)
	if gaze > 0.0:
		d = lerpf(d, minf(d, SKY_DIST), smoothstep(0.0, 1.0, clampf(gaze / host.SKY_IN, 0.0, 1.0)))
	var up: Vector3 = host.view_up(who, _ups.get(key, host._cam_up), dt)  # (on a steep face: turned with them)
	_ups[key] = up
	var look := at + up * 0.5
	var eye := at + MapPlayer.frame_of(up) * (Basis(Vector3.UP, yaw) * (Vector3(0, sin(pitch), cos(pitch)) * d))
	eye = _clear_of_ground(look, eye, up)
	var xf := Transform3D(Basis.IDENTITY, eye).looking_at(look, up)
	xf.origin += xf.basis.y * _lower(i) * d
	return xf.rotated_local(Vector3.RIGHT, gaze) if gaze > 0.0 else xf


## The top row's windows have their cards along the top: their cameras sit a little higher, so their players are in the
## middle of what's left under those (how far, for each unit the camera's away).
func _lower(i: int) -> float:
	var size := host.get_viewport().get_visible_rect().size
	if host.hud == null or cells.size() < 3 or cells[i].end.y > size.y - 1.0:
		return 0.0
	var px := minf(host.hud.top_inset() * 0.4, cells[i].size.y * 0.16)
	return px * 2.0 * tan(deg_to_rad(camera.fov * 0.5)) / size.y


## Keeps a window's camera over the hills between it and its player (as the map camera's _clear_of_ground).
func _clear_of_ground(look: Vector3, eye: Vector3, up: Vector3) -> Vector3:
	if host.cave != null and host.cave.contains(look):  # (down in the cave: the island's ground is all far overhead)
		return eye
	var m: MapData = host.map
	var need := 0.0
	for i in range(3, 11):
		var k := float(i) / 10.0
		var pt := look.lerp(eye, k)
		var c := m.cell_of(pt)
		if not m.has_land(c.x, c.y):
			continue
		need = maxf(need, (m.surface_y(pt) + 1.1 - pt.y) * up.y / k)
	return eye + up * need


## The windows on the screen: each viewport the size of its own window, so all of them together draw one screenful.
func _show(size: Vector2) -> void:
	_layer.visible = true
	var main := host.get_viewport()
	var px := 1.0  # (screen pixels a canvas unit: as sharp as the screen's own 3D)
	if main is Window and DisplayServer.get_name() != "headless":
		px = maxf(float((main as Window).size.y) / maxf(size.y, 1.0), 0.1)
	for i in _views.size():
		var vp: SubViewport = _views[i][0]
		var pic: TextureRect = _views[i][2]
		var shown := i < cells.size()
		pic.visible = shown
		var mode := SubViewport.UPDATE_ALWAYS if shown and not InputHub.map_open and not Loading.holding_3d() else SubViewport.UPDATE_DISABLED
		if vp.render_target_update_mode != mode:
			vp.render_target_update_mode = mode
		if not shown:
			continue
		var want := Vector2i((cells[i].size * px).round()).max(Vector2i(16, 16))
		if vp.size != want:
			vp.size = want
		if vp.msaa_3d != main.msaa_3d:
			vp.msaa_3d = main.msaa_3d
		if vp.screen_space_aa != main.screen_space_aa:
			vp.screen_space_aa = main.screen_space_aa
		if vp.scaling_3d_scale != main.scaling_3d_scale:
			vp.scaling_3d_mode = main.scaling_3d_mode
			vp.scaling_3d_scale = main.scaling_3d_scale
		pic.position = cells[i].position
		pic.size = cells[i].size
	_lines.step(cells, LINE_PX * clampf(size.y / 1080.0, 0.6, 1.6))
	_screen_3d()


## The screen's own 3D: off under the windows - once the loading screen's gone, which warms every look up in it
## (ShaderWarm) - and back on with one view. The full map (MapScreen) turns it off itself while it's open.
func _screen_3d() -> void:
	var main := host.get_viewport()
	if active and not Loading.busy():
		if not main.disable_3d:
			main.disable_3d = true
		_held_3d = true
	elif _held_3d and not InputHub.map_open:
		main.disable_3d = false
		_held_3d = false


func _new_view() -> Array:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 1  # (under the HUD, the lenses)
		_layer.name = "SplitViews"
		add_child(_layer)
		_lines = Lines.new()
		_lines.set_anchors_preset(Control.PRESET_FULL_RECT)
		_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(_lines)
	var vp := SubViewport.new()
	vp.name = "View%d" % (_views.size() + 1)
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	vp.audio_listener_enable_3d = false
	var main := host.get_viewport()
	vp.positional_shadow_atlas_size = main.positional_shadow_atlas_size
	vp.use_hdr_2d = main.use_hdr_2d  # (the same colour space as the screen it's drawn into: else it shows washed out, too bright)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var vc := Camera3D.new()
	vp.add_child(vc)
	vc.current = true
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(pic)
	_layer.move_child(_lines, -1)
	return [vp, vc, pic]


## Which window a point on the screen is in (its number).
func view_at(p: Vector2) -> int:
	if not active:
		return 0
	var best := 0
	var bd := INF
	for i in cells.size():
		var d := p.distance_squared_to(p.clamp(cells[i].position, cells[i].end))
		if d < bd:
			bd = d
			best = i
	return best


## The camera showing window `i` (one view: the map's own).
func camera_of(i: int) -> Camera3D:
	return _views[i][1] if active and i >= 0 and i < _views.size() else camera


## Where on the screen a point in the world shows, through whichever window it's in (Vector2.INF: in none of them).
func on_screen(at: Vector3) -> Vector2:
	if not active:
		if camera.is_position_behind(at):
			return Vector2.INF
		var p := camera.unproject_position(at)
		return p if host.get_viewport().get_visible_rect().has_point(p) else Vector2.INF
	for i in cells.size():
		var c: Camera3D = _views[i][1]
		if c.is_position_behind(at):
			continue
		var p := cells[i].position + c.unproject_position(at) * cells[i].size / Vector2((_views[i][0] as SubViewport).size)
		if cells[i].has_point(p):
			return p
	return Vector2.INF


## Each window's cards to the bottom of it (the top row's: along the top, under the plates).
func _cards(size: Vector2) -> void:
	var hud: Hud = host.hud
	if hud == null:
		return
	var spots: Array = []
	for i in groups.size():
		var r := cells[i]
		var low := r.end.y > size.y - 1.0
		var slots: Array = []
		for p: MapPlayer in groups[i]:
			slots.append(p.slot)
		spots.append([r, slots, low])
	hud.float_cards(spots)


## One player here: everything as if there had never been windows.
func _end() -> void:
	_own.clear()
	_abs.clear()
	_pitch.clear()
	_off()


## One picture for now (an opening, a beam, the way out): everyone's way round is kept for after.
func _off() -> void:
	if active:
		active = false
		if host.hud != null:
			host.hud.float_cards([])
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		groups = []
		cells.clear()
		shared.clear()
		cameras.clear()
		Sfx.ears.clear()
		for v in _views:
			(v[0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
		_layer.visible = false
	_screen_3d()


## The distance from `at` to the nearest camera drawing the island (the map's own, and any window's).
static func view_distance(cam: Camera3D, at: Vector3) -> float:
	return near_camera(cam, at).global_position.distance_to(at)


## Is something at `at`, `r` across every way, out of all of `views` (WorldMap.view_cameras: each a camera and its
## frustum)? No views: as if it's seen. Presentation only.
static func unseen(views: Array, at: Vector3, r: float) -> bool:
	for v: Array in views:
		var inside := true
		for pl: Plane in v[1]:
			if pl.distance_to(at) > r:
				inside = false
				break
		if inside:
			return false
	return not views.is_empty()


## The nearest camera to `at` of those drawing the island: what something there turns its flat side to.
static func near_camera(cam: Camera3D, at: Vector3) -> Camera3D:
	if cameras.is_empty() or cam == null:
		return cam
	var best := cam
	var bd := cam.global_position.distance_squared_to(at)
	for c in cameras:
		if is_instance_valid(c):
			var d := c.global_position.distance_squared_to(at)
			if d < bd:
				bd = d
				best = c
	return best


## The lines between the windows: ink with a light core. Drawn again only when the windows change.
class Lines extends Control:
	var _cells: Array[Rect2] = []
	var _w := 0.0

	func step(cells_now: Array[Rect2], w: float) -> void:
		if cells_now != _cells or w != _w:
			_cells = cells_now.duplicate()
			_w = w
			queue_redraw()

	func _draw() -> void:
		for pass_ in 2:
			var c := Color(0.04, 0.04, 0.08) if pass_ == 0 else Color(0.86, 0.835, 0.76)
			var w := _w * (2.0 if pass_ == 0 else 0.44)
			for r in _cells:
				if r.position.x > 1.0:
					draw_line(r.position, Vector2(r.position.x, r.end.y), c, w)
				if r.position.y > 1.0:
					draw_line(r.position, Vector2(r.end.x, r.position.y), c, w)
