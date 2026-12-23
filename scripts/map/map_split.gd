class_name MapSplit extends Node
## LEGO-style splitscreen on an island, for this machine's own players (online, the other machines' players show in
## lenses: MapLens). Players close together are a group and share a view; while every group fits on one screen
## it's one camera, as ever. When a group would go off the edge, its own camera takes it, held at a spot that far
## out from the middle, the screen splits into fixed parts - left / right for two, then quarters and rows (up to 8),
## the first group (the lowest slot) always first - and each part is its own camera following its own group, turned
## only by its own players (turn()): nobody's stick or mouse turns anyone else's view, and nobody changes side.
## When the groups come back together (or fit on one screen again, none turned away) it's one camera again. The
## first group's camera is the map's own (straight to the screen); the others draw into their own viewports, laid
## over it. Each group's cards go to its part of the screen (Hud.float_cards).
## Presentation only: it moves cameras, never anyone in the game.

const MAX_VIEWS := 8
const JOIN := 9.0        # two players this close (world units) are in one group...
const PART := 13.0       # ...and stay in it until they're this far apart
const PART_BUBBLE := MapBubbles.LEASH + 3.5  # (someone in a bubble floats at most LEASH from the friend it follows: past that,
                         # so drifting out to the end of it and back never opens and shuts a view of its own)
const RES_HOLD := 1.0    # the views change size (more or fewer of them) only once their number's held this long: each
                         # change makes every view's picture anew, a hitch
const CLIP := 0.36       # a group past this much of the screen's width / height from its middle splits off (well out to the side first)
const LINE_PX := 5.0     # the line between two parts (half its width, at 1080p)
const ZOOM_PART := 1.6   # two players whose zooms are this many times apart don't share a view...
const ZOOM_JOIN := 1.4   # ...until they're this close again
const TOO_FAR := 1.7     # a group the shared camera sees from this many times further off than its own zoom would
                         # (someone zoomed right out, someone not) splits off too: on screen isn't enough, it has to
                         # be big enough to see and steer

## The cameras drawing the island this frame, besides the map's own (MapEnemies / MapProps / the followers choose
## model or billboard by the nearest one).
static var cameras: Array[Camera3D] = []

var host: Node             # the WorldMap
var camera: Camera3D       # its camera: the first group's view
var active := false        # split now (more than one view showing)
var sites := PackedVector2Array()   # each part's spot on the screen (pixels)
var groups: Array = []     # each view's players (Array[MapPlayer]), the first the map camera's
var _offs: Array[Vector2] = []      # each view's shift on the screen (pixels: how far its group's held in from where it is)
var _group_of := {}        # slot -> its group's key (the lowest slot in it), so groups part and join with some give
var _views: Array = []     # [SubViewport, Camera3D] for the second view on
## Each split-off player's own camera yaw (radians, absolute; the first group's is the map camera's cam_yaw): turned
## only by their own group (turn()), so their stick means the way their view looks.
var _abs := {}             # slot -> yaw
var _pitch := {}           # slot -> its own view's tilt (as cam_pitch)
var _own := {}             # slot -> true: in a view of its own this frame (not the map camera's)
var _cam := {}             # group key -> [target, distance]: each own camera's smoothed follow
var _zk := {}              # group key -> its own zoom, eased on its own (nobody else's zoom moves it)
var dropped := {}          # slot -> true: in a group past MAX_VIEWS (packed: it shows in a lens, MapLens)
var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _glide := 0.0
var _res := 0.0            # the views' size (of the screen's), and how long another's been wanted (RES_HOLD)
var _res_t := 0.0


func _init(world_map: Node, cam: Camera3D) -> void:
	host = world_map
	camera = cam
	name = "Split"


func _exit_tree() -> void:
	cameras.clear()
	Sfx.ears.clear()


## Who's with whom: players within JOIN of each other (PART once together) share a group, linked through each other.
## In slot order, the first group the one with the lowest slot.
func regroup(framed: Array[MapPlayer]) -> Array:
	var n := framed.size()
	var root: Array[int] = []
	for i in n:
		root.append(i)
	var find := func(i: int) -> int:
		while root[i] != i:
			i = root[i]
		return i
	for i in n:
		for j in range(i + 1, n):
			var a := framed[i]
			var b := framed[j]
			var together: bool = _group_of.get(a.slot, -1) == _group_of.get(b.slot, -2)
			if a.global_position.distance_to(b.global_position) < ((PART_BUBBLE if a.bubble or b.bubble else PART) if together else JOIN) \
					and _zooms_apart(a.slot, b.slot) < (ZOOM_PART if together else ZOOM_JOIN):  # (side by side, one zoomed
				# right out and one not: a view each, both players drawn in both)
				var ra: int = find.call(i)
				var rb: int = find.call(j)
				if ra != rb:
					root[maxi(ra, rb)] = mini(ra, rb)
	var by_root := {}
	for i in n:
		var r: int = find.call(i)
		if not by_root.has(r):
			by_root[r] = []
		(by_root[r] as Array).append(framed[i])
	var out: Array = by_root.values()
	for g: Array in out:
		g.sort_custom(func(a: MapPlayer, b: MapPlayer) -> bool: return a.slot < b.slot)
	out.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as MapPlayer).slot < (b[0] as MapPlayer).slot)
	var changed := false
	for g: Array in out:
		var key := (g[0] as MapPlayer).slot
		for p: MapPlayer in g:
			if _group_of.get(p.slot, -1) != key:
				changed = true
			_group_of[p.slot] = key
	if changed:
		_glide = 0.35
	dropped.clear()
	for g: Array in out.slice(MAX_VIEWS):
		for p: MapPlayer in g:
			dropped[p.slot] = true
	return out.slice(0, MAX_VIEWS)


## How many times further in one of these players is zoomed than the other (1: the same).
static func _zooms_apart(a: int, b: int) -> float:
	var x := maxf(StageCamera.extra_zoom(a), 0.01)
	var y := maxf(StageCamera.extra_zoom(b), 0.01)
	return maxf(x, y) / minf(x, y)


## The zoom group `key`'s view uses: its own player's setting (Session.zoom_of), eased on its own - so another
## player's zooming never moves (or wobbles) it.
func _zoom_of(key: int, dt: float) -> float:
	var want := StageCamera.extra_zoom(key)
	var z := lerpf(float(_zk.get(key, want)), want, 1.0 - exp(-3.0 * dt))
	_zk[key] = z
	return z


## How far off the view of group `g` would be, at its own zoom (as update() places it).
func want_distance(g: Array, dt := 0.0) -> float:
	var key := (g[0] as MapPlayer).slot
	var zk := _zoom_of(key, dt) if dt > 0.0 else float(_zk.get(key, StageCamera.extra_zoom(key)))
	return clampf(21.0 + spread_of(g) * 0.6, 21.0, 42.0) / maxf(zk, 0.1)


## Is group `g` too small in the shared camera to see and steer (the camera much further off than its own zoom)?
func _too_far(g: Array, k := 1.0) -> bool:
	if _zooms_apart(-1, (g[0] as MapPlayer).slot) > ZOOM_PART * lerpf(k, 1.0, 0.2):  # (or far closer than it wants)
		return true
	return camera.global_position.distance_to(middle_of(g)) > want_distance(g) * TOO_FAR * k * HitchLog.far


## This player's camera turn on top of the map camera's (their own view's way round).
func yaw_delta(slot: int) -> float:
	return wrapf(float(_abs[slot]) - float(host.cam_yaw), -PI, PI) if _abs.has(slot) else 0.0


## Can this player turn a view of their own (their group split off, not the map camera's)?
func owns_view(slot: int) -> bool:
	return active and _own.has(slot)


## `slot` turns the camera by `d`: their own view if their group has one (everyone in it turns with them; true),
## else false - the map camera turns (the caller's cam_yaw), and nobody else's view moves with it.
func turn(slot: int, d: float) -> bool:
	if not owns_view(slot):
		return false
	for g: Array in groups:
		if g.any(func(p: MapPlayer) -> bool: return p.slot == slot):
			var y := wrapf(float(_abs.get(slot, host.cam_yaw)) + d, -PI, PI)
			for p: MapPlayer in g:
				_abs[p.slot] = y
	return true


## `slot` tilts the camera up or down by `d`: their own view if their group has one (true), else false (the map
## camera tilts; nobody else's view moves with it).
func tilt(slot: int, d: float, lo: float, hi: float) -> bool:
	if not owns_view(slot):
		return false
	for g: Array in groups:
		if g.any(func(p: MapPlayer) -> bool: return p.slot == slot):
			var v := clampf(float(_pitch.get(slot, host.cam_pitch)) + d, lo, hi)
			for p: MapPlayer in g:
				_pitch[p.slot] = v
	return true


## The fixed spots of `n` parts (fractions of the screen): left / right, then three, quarters, two rows.
static func layout(n: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	match n:
		2: out = [Vector2(0.25, 0.5), Vector2(0.75, 0.5)]
		3: out = [Vector2(0.25, 0.5), Vector2(0.75, 0.25), Vector2(0.75, 0.75)]
		4: out = [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]
		_:
			var top := ceili(n / 2.0)
			for i in n:
				var row := 0 if i < top else 1
				var in_row := top if row == 0 else n - top
				var k := i if row == 0 else i - top
				out.append(Vector2((k + 0.5) / in_row, 0.25 + 0.5 * row))
	return out


## Part `i` of `n` as a box of the screen (three or more: about where its view is, round its spot in layout()).
static func cell(n: int, i: int, size: Vector2) -> Rect2:
	if n < 2:
		return Rect2(Vector2.ZERO, size)
	var mid := layout(n)[i] * size
	var half := Vector2(size.x * 0.25, size.y * (0.5 if n == 2 or (n == 3 and i == 0) else 0.25))
	if n > 4:
		half.x = size.x * 0.5 / (ceili(n / 2.0) if i < ceili(n / 2.0) else n - ceili(n / 2.0))
	return Rect2(mid - half, half * 2.0)


## Which part player `slot` is seen in (0 with one view).
func part_of(slot: int) -> int:
	for i in groups.size():
		if (groups[i] as Array).any(func(p: MapPlayer) -> bool: return p.slot == slot):
			return i
	return 0


## Each group's widest spread (world units): how far out the camera needs to be for the biggest of them.
static func spread_of(g: Array) -> float:
	var box := AABB((g[0] as MapPlayer).global_position, Vector3.ZERO)
	for p: MapPlayer in g:
		box = box.expand(p.global_position)
	return maxf(box.size.x, box.size.z * 1.4)


static func middle_of(g: Array) -> Vector3:
	var at := Vector3.ZERO
	for p: MapPlayer in g:
		at += p.global_position
	return at / g.size() + Vector3(0, 0.5, 0)


## Each frame, once the map's camera is placed (where it'd frame everyone, its shift off): where each group sits on
## the screen, which have to be held in (their own cameras), the split, and the cards. `on`: this is a time for it
## (an island, nothing else holding the camera).
func update(gs: Array, on: bool, dt: float) -> void:
	_glide = maxf(_glide - dt, 0.0)
	if not on or gs.size() < 2 or camera == null:
		_end()
		return
	var size := host.get_viewport().get_visible_rect().size
	var mid := size * 0.5
	var t := camera.global_transform
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	_lens(camera, camera, Vector2.ZERO)
	if not active:  # (one camera still: split once a group would go off the edge of it)
		var r := size * CLIP
		var off_edge := false
		for g: Array in gs:
			var at := middle_of(g)
			if camera.is_position_behind(at):
				off_edge = true
				break
			var u := camera.unproject_position(at) - mid
			if (u.x / r.x) * (u.x / r.x) + (u.y / r.y) * (u.y / r.y) > 1.0 or _too_far(g):
				off_edge = true
				break
		if not off_edge:
			_end()
			return
		_cam.clear()
	elif _rejoined(gs, t, size):
		_end()
		return
	var fresh := not active
	active = true
	groups = gs
	# who turns what: the first group is the map camera's; the others keep (or take up) their own yaw
	_own.clear()
	for i in gs.size():
		var g: Array = gs[i]
		if i == 0:
			for p: MapPlayer in g:
				_abs.erase(p.slot)
				_pitch.erase(p.slot)
			continue
		var y := float(host.cam_yaw)
		var tip := maxf(float(host.cam_pitch), deg_to_rad(6.0))
		for p: MapPlayer in g:
			if _abs.has(p.slot):
				y = float(_abs[p.slot])
				tip = float(_pitch.get(p.slot, tip))
				break
		for p: MapPlayer in g:
			_abs[p.slot] = y
			_pitch[p.slot] = tip
			_own[p.slot] = true
	var spots := layout(gs.size())
	sites = PackedVector2Array()
	_offs.clear()
	for i in gs.size():
		sites.append(spots[i] * size)
		_offs.append(Vector2(0.0, 100.0 * (i + 1)))  # (each part its own view: the lines drawn, never blended)
	var upp := 2.0 * tan(deg_to_rad(camera.fov * 0.5)) / size.y  # (world units a pixel, a unit in front)
	var res := 1.0 if gs.size() <= 2 else (0.8 if gs.size() <= 4 else 0.62)
	if OS.has_feature("web"):
		res *= 0.85
	_res_t = _res_t + dt if res != _res else 0.0
	if fresh or _res_t > RES_HOLD:
		_res = res
	res = _res
	while _views.size() < gs.size() - 1:
		_views.append(_new_view())
	cameras.clear()
	var heard: Array[Transform3D] = []
	var keep := {}
	for i in gs.size():
		var g: Array = gs[i]
		var key := (g[0] as MapPlayer).slot
		var yaw := float(host.cam_yaw) if i == 0 else float(_abs[(g[0] as MapPlayer).slot])
		var want_at := middle_of(g) - Vector3(0, 0.5, 0)
		var want_d := want_distance(g, dt)  # (each view its own player's zoom, eased on its own)
		var follow: Array = _cam.get(key, [want_at, want_d])
		var at: Vector3 = (follow[0] as Vector3).lerp(want_at, 1.0 - exp(-6.0 * dt))
		var d: float = lerpf(float(follow[1]), want_d, 1.0 - exp(-2.5 * dt))
		keep[key] = [at, d]
		var pitch := maxf(float(host.cam_pitch) if i == 0 else float(_pitch.get((g[0] as MapPlayer).slot, host.cam_pitch)), deg_to_rad(6.0))
		var up: Vector3 = host.view_up(g, _ups.get(key, host._cam_up), dt)  # (on a steep face: turned with them)
		_ups[key] = up
		var eye := at + MapPlayer.frame_of(up) * (Basis(Vector3.UP, yaw) * (Vector3(0, sin(pitch), cos(pitch)) * d))
		eye = _clear_of_ground(at + up * 0.5, eye, up)
		var xf := Transform3D(Basis.IDENTITY, eye).looking_at(at + up * 0.5, up)
		heard.append(Transform3D(xf.basis, host.ear_spot(at + up * 0.5, eye)))
		var shift := (mid - sites[i]) * upp * camera.near * Vector2(1, -1)  # (its group in its part's middle)
		if i == 0:
			camera.global_transform = xf
			camera.set_meta(&"up", up)
			_lens(camera, camera, shift)
			continue
		var vp: SubViewport = _views[i - 1][0]
		var vc: Camera3D = _views[i - 1][1]
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED if InputHub.map_open else SubViewport.UPDATE_ALWAYS
		vp.size = Vector2i(maxi(int(size.x * res), 64), maxi(int(size.y * res), 64))
		vc.global_transform = xf
		vc.set_meta(&"up", up)
		_lens(vc, camera, shift)
		vc.cull_mask = camera.cull_mask
		cameras.append(vc)
	host.hear_from(heard)
	_cam = keep
	for i in range(gs.size() - 1, _views.size()):
		(_views[i][0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	_composite(size, gs.size())
	_cards(size)


## Camera `c` sees as `from` does, its picture moved so the way it looks is in its part's middle (`shift`: at the near
## plane). The lens moves, not the camera: what's straight ahead stays in the part's middle however far off it is.
static func _lens(c: Camera3D, from: Camera3D, shift: Vector2) -> void:
	if c == null:
		return
	c.fov = from.fov
	c.near = from.near
	c.far = from.far
	if shift == Vector2.ZERO:
		c.projection = Camera3D.PROJECTION_PERSPECTIVE
	else:
		c.set_frustum(2.0 * from.near * tan(deg_to_rad(from.fov * 0.5)), shift, from.near, from.far)


## Back to one camera now? Every group in the map camera's frame again, and no split-off view turned far from it.
func _rejoined(gs: Array, t: Transform3D, size: Vector2) -> bool:
	for k: int in _abs:
		if absf(wrapf(float(_abs[k]) - float(host.cam_yaw), -PI, PI)) > 0.35:
			return false
	var mid := size * 0.5
	var r := size * CLIP * 0.8  # (a little inside where it split: no flicker at the edge)
	for g: Array in gs:
		var at := middle_of(g)
		if camera.is_position_behind(at):
			return false
		var u := camera.unproject_position(at) - mid
		if (u.x / r.x) * (u.x / r.x) + (u.y / r.y) * (u.y / r.y) > 1.0 or _too_far(g, 0.85):
			return false
	return true


## Keeps a view's camera over the hills between it and its group (as the map camera's _clear_of_ground).
var _ups := {}  # a group's first slot -> its view's up


func _clear_of_ground(look: Vector3, eye: Vector3, up: Vector3) -> Vector3:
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


func _end() -> void:
	_own.clear()
	_abs.clear()
	_pitch.clear()
	_cam.clear()
	_ups.clear()
	_off()


func _new_view() -> Array:
	var vp := SubViewport.new()
	vp.name = "View%d" % (_views.size() + 2)
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	vp.audio_listener_enable_3d = false
	var main := host.get_viewport()
	vp.msaa_3d = main.msaa_3d
	vp.screen_space_aa = main.screen_space_aa
	vp.positional_shadow_atlas_size = main.positional_shadow_atlas_size
	vp.use_hdr_2d = main.use_hdr_2d  # (the same colour space as the screen it's drawn into: else it shows washed out, too bright)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var vc := Camera3D.new()
	vp.add_child(vc)
	vc.current = true
	return [vp, vc]


## The parts on the screen: one canvas over the map camera's picture, each pixel the view of the nearest spot
## (the map camera's own showing through), an ink line with a light core where two different views meet.
func _composite(size: Vector2, n: int) -> void:
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = 1  # (under the HUD, the lenses)
		_layer.name = "SplitViews"
		add_child(_layer)
		_rect = ColorRect.new()
		_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = SHADER
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_rect.material = _mat
		_layer.add_child(_rect)
	_layer.visible = true
	var s := PackedVector2Array()
	var o := PackedVector2Array()
	for i in MAX_VIEWS:
		s.append(sites[i] if i < n else Vector2(-1e6, -1e6))
		o.append(_offs[i] if i < n else Vector2.ZERO)
	_mat.set_shader_parameter(&"count", n)
	_mat.set_shader_parameter(&"sites", s)
	_mat.set_shader_parameter(&"offs", o)
	_mat.set_shader_parameter(&"screen", size)
	_mat.set_shader_parameter(&"line_px", LINE_PX * clampf(size.y / 1080.0, 0.6, 1.6))
	for i in range(1, MAX_VIEWS):
		var tex: Texture2D = (_views[i - 1][0] as SubViewport).get_texture() if i - 1 < _views.size() and i < n else null
		_mat.set_shader_parameter(StringName("v%d" % i), tex)


## Which part of the screen a point's in (its view's number): the nearest spot.
func view_at(p: Vector2) -> int:
	if not active:
		return 0
	var best := 0
	var bd := INF
	for i in sites.size():
		var d := p.distance_squared_to(sites[i])
		if d < bd:
			bd = d
			best = i
	return best


## The camera showing view `i` (the map's own for the first; the map's own too for one that's the same as it).
func camera_of(i: int) -> Camera3D:
	if i <= 0 or i - 1 >= _views.size() or (_views[i - 1][0] as SubViewport).render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return camera
	return _views[i - 1][1]


## Where on the screen a point in the world shows, through whichever view it's in (Vector2.INF: in none of them).
func on_screen(at: Vector3) -> Vector2:
	var size := host.get_viewport().get_visible_rect().size
	var n := sites.size() if active else 1
	for i in n:
		var c := camera_of(i)
		if c.is_position_behind(at):
			continue
		var p := c.unproject_position(at)
		if c != camera:
			p *= size / Vector2((_views[i - 1][0] as SubViewport).size)
		if Rect2(Vector2.ZERO, size).has_point(p) and view_at(p) == i:
			return p
	return Vector2.INF


## Each group's cards to the bottom of its part of the screen (or the side or top where its part doesn't reach the
## bottom): the point round the screen's edge, in its part, lowest down and nearest under its spot.
func _cards(size: Vector2) -> void:
	var hud: Hud = host.hud
	if hud == null:
		return
	var edge: Array[Vector2] = []
	var m := 22.0
	var top := 120.0
	for i in 17:  # (along the bottom, up the sides, along the top under the title and the compass)
		var x := lerpf(m, size.x - m, i / 16.0)
		edge.append(Vector2(x, size.y - m))
		edge.append(Vector2(x, top))
	for i in 9:
		var y := lerpf(top, size.y - m, i / 8.0)
		edge.append(Vector2(m, y))
		edge.append(Vector2(size.x - m, y))
	var spots: Array = []
	for g in groups.size():
		var best := Vector2.INF
		for e in edge:
			if view_at(e) != g:
				continue
			if best == Vector2.INF or e.y > best.y + 1.0 or (absf(e.y - best.y) <= 1.0 and absf(e.x - sites[g].x) < absf(best.x - sites[g].x)):
				best = e
		if best == Vector2.INF:
			best = sites[g]
		var slots: Array = []
		for p: MapPlayer in groups[g]:
			slots.append(p.slot)
		spots.append([best, slots, best.y > size.y * 0.5])
	hud.float_cards(spots)


func _off() -> void:
	if active:
		active = false
		if host.hud != null:
			host.hud.float_cards([])
	_lens(camera, camera, Vector2.ZERO)
	groups = []
	sites = PackedVector2Array()
	cameras.clear()
	Sfx.ears.clear()
	for v in _views:
		(v[0] as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _layer != null:
		_layer.visible = false


## The distance from `at` to the nearest camera drawing the island (the map's own, and any split view's).
static func view_distance(cam: Camera3D, at: Vector3) -> float:
	var d := cam.global_position.distance_to(at)
	for c in cameras:
		if is_instance_valid(c):
			d = minf(d, c.global_position.distance_to(at))
	return d


const SHADER := """
shader_type canvas_item;
uniform int count = 2;
uniform vec2 sites[8];
uniform vec2 offs[8];
uniform vec2 screen = vec2(1920.0, 1080.0);
uniform float line_px = 3.5;
uniform sampler2D v1 : filter_linear;
uniform sampler2D v2 : filter_linear;
uniform sampler2D v3 : filter_linear;
uniform sampler2D v4 : filter_linear;
uniform sampler2D v5 : filter_linear;
uniform sampler2D v6 : filter_linear;
uniform sampler2D v7 : filter_linear;
vec4 view(int i, vec2 uv) {
	if (i == 1) return texture(v1, uv);
	if (i == 2) return texture(v2, uv);
	if (i == 3) return texture(v3, uv);
	if (i == 4) return texture(v4, uv);
	if (i == 5) return texture(v5, uv);
	if (i == 6) return texture(v6, uv);
	return texture(v7, uv);
}
void fragment() {
	vec2 p = SCREEN_UV * screen;
	int a = 0;
	int b = 0;
	float da = 1e12;
	float db = 1e12;
	for (int i = 0; i < 8; i++) {
		if (i >= count) break;
		float d = dot(p - sites[i], p - sites[i]);
		if (d < da) { db = da; b = a; da = d; a = i; }
		else if (d < db) { db = d; b = i; }
	}
	// how far this pixel is from the line halfway between the two nearest spots
	float edge = (db - da) / (2.0 * max(length(sites[b] - sites[a]), 0.001));
	float differ = clamp(length(offs[a] - offs[b]) / 36.0, 0.0, 1.0);
	bool own = a != 0 && length(offs[a] - offs[0]) > 0.5;
	vec4 c = own ? vec4(view(a, SCREEN_UV).rgb, 1.0) : vec4(0.0);
	float line = (1.0 - smoothstep(line_px - 0.8, line_px + 0.8, edge)) * differ;
	float core = 1.0 - smoothstep(line_px * 0.22, line_px * 0.22 + 0.9, edge);
	vec3 ink = mix(vec3(0.04, 0.04, 0.08), vec3(1.0, 0.97, 0.88), core * 0.85);
	COLOR = vec4(mix(c.rgb, ink, line), max(c.a, line));
}
"""
