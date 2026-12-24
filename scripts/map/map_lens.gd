class_name MapLens extends CanvasLayer
## Magnifying lenses on an island (as the levels' OffscreenLens, but with no countdown: purely to see them): anyone
## this machine's camera isn't framing - online, the other machines' players; here, the bots - who's off every view
## shows in a round window at the screen's edge toward them, a little camera of its own looking at them the same way
## round as the main one, the ring in their colour and an arrow on it pointing their way. Kept clear of the cards
## along the bottom, the title and compass along the top, and each other. Presentation only.

const RADIUS := 66.0       # at a 1080p screen
const RING := 6.0
const ARROW := 15.0
const TOP := 118.0         # clear of the title, the compass and the tally plates
const GAP := 10.0
const LINGER := 0.4        # back in sight this long before their lens shuts (bobbing at the screen's edge: it stays open)
const LOOK := 7.5          # how far its camera stands off them

## A browser draws each lens every other frame (each one draws the island again), and fewer of them.
static var HALF_RATE := OS.has_feature("web")
static var MOST := 2 if OS.has_feature("web") else 4

var host: Node             # the WorldMap
var _lenses := {}          # slot -> Lens
var _spare: Array[Lens] = []  # shut ones, kept for the next (a new one makes its picture and camera anew: a hitch)
var _frame := 0


func _init(world_map: Node) -> void:
	host = world_map
	layer = 9  # (just under the HUD: its cards stay on top)
	name = "Lenses"


func step(dt: float) -> void:
	_frame += 1
	var view := get_viewport().get_visible_rect().size
	var k := clampf(view.y / 1080.0, 0.55, 1.6)
	var framed: Array = host._framed()
	var on: bool = (host.game == null or host.game.open) and host._opening_t <= 0.0 and host._beam == 0 and not InputHub.map_open
	var want: Array[MapPlayer] = []
	if on:  # (nearest first: who's likeliest to matter)
		var away: Array[MapPlayer] = []
		for p: MapPlayer in host.players:
			if (framed.has(p) and not host.split.shared.has(p.slot)) or host.split.has_window(p.slot) or p.out or not p.visible:
				continue  # (one of ours too, off the edge of a window they share: a lens)
			if host.split.on_screen(p.global_position + Vector3(0, 0.5, 0)) == Vector2.INF:
				away.append(p)
		var cam: Camera3D = host.camera
		away.sort_custom(func(a: MapPlayer, b: MapPlayer) -> bool:
			return a.global_position.distance_squared_to(cam.global_position) < b.global_position.distance_squared_to(cam.global_position))
		want = away.slice(0, MOST)
	for slot in _lenses.keys():
		var l: Lens = _lenses[slot]
		if not want.any(func(p: MapPlayer) -> bool: return p.slot == slot):
			l.seen_t += dt
			l.leaving = l.seen_t > LINGER or not on or not l.player.visible or want.size() >= MOST
			if l.gone():
				l.shut()
				_spare.append(l)
				_lenses.erase(slot)
	for p in want:
		if not _lenses.has(p.slot):
			var l: Lens = _spare.pop_back() if not _spare.is_empty() else null
			if l == null:
				l = Lens.new(host)
				add_child(l)
			l.open(p)
			_lenses[p.slot] = l
		else:
			(_lenses[p.slot] as Lens).leaving = false
			(_lenses[p.slot] as Lens).seen_t = 0.0
	_place(view, k)
	for l: Lens in _lenses.values():
		l.step(dt, k, not HALF_RATE or (_frame + l.player.slot) % 2 == 0)


## Each lens on the screen's edge toward its player (the way from the middle of the screen to where they'd show,
## or straight out that way when they're behind the camera), then nudged apart along the edge.
func _place(view: Vector2, k: float) -> void:
	var cam: Camera3D = host.camera
	var r := (RADIUS + RING + ARROW) * k
	var hud: Hud = host.hud
	if hud == null:  # (a 3D section / party arena: the level's HUD, the cards along its bottom)
		var w: Node = host.get_parent()
		while w != null and not w is World:
			w = w.get_parent()
		if w != null:
			hud = (w as World).hud
	var bottom := (hud.bottom_inset() if hud != null else 0.0) + 8.0
	var pads := TouchPad.keep_out(view)
	var box := Rect2(Vector2(r + GAP, TOP * k + r), Vector2.ZERO)
	box.end = Vector2(view.x - r - GAP, view.y - bottom - r)
	if box.size.y < 0.0:
		box.size.y = 0.0
	var mid := view * 0.5
	var placed: Array[Vector2] = []
	for l: Lens in _lenses.values():
		var at := l.player.global_position + Vector3(0, 0.5, 0)
		var dir: Vector2
		if cam.is_position_behind(at):
			var local := cam.global_transform.affine_inverse() * at
			dir = Vector2(local.x, -local.y)
		else:
			dir = cam.unproject_position(at) - mid
		if dir.length_squared() < 1.0:
			dir = Vector2.DOWN
		dir = dir.normalized()
		l.pointing = dir
		# out from the middle along that way to the box's edge
		var tx := INF if absf(dir.x) < 1e-4 else ((box.end.x if dir.x > 0.0 else box.position.x) - mid.x) / dir.x
		var ty := INF if absf(dir.y) < 1e-4 else ((box.end.y if dir.y > 0.0 else box.position.y) - mid.y) / dir.y
		var spot := mid + dir * maxf(minf(tx, ty), 0.0)
		spot = spot.clamp(box.position, box.end)
		for pass_i in 3:  # (off the touch controls, then clear of the ones already placed - a few rounds, as each can undo the other)
			spot = _off_pads(spot, pads, r, mid, box)
			for q in placed:
				var gap := spot - q
				if gap.length() < r * 2.0:
					var along := Vector2(-dir.y, dir.x)
					if pass_i > 0 or not pads.is_empty() and gap.length() < 1.0:
						along = gap.normalized() if gap.length() > 1.0 else Vector2.LEFT  # (straight apart, once on a pad corner's edge)
						spot = q + along * r * 2.0
					else:
						spot += along * signf(gap.dot(along) + 0.001) * (r * 2.0 - gap.length())
					spot = spot.clamp(box.position, box.end)
		spot = _off_pads(spot, pads, r, mid, box)
		if hud != null and not hud.windows.is_empty():  # (splitscreen: cards, compasses and plates are all over: the nearest gap)
			var solid := UiDodge.solids(l)
			for q in placed:
				solid.append(Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0))
			spot = UiDodge.near(spot - Vector2(r, r), Vector2(r, r) * 2.0, solid, Rect2(Vector2(4, 4), view - Vector2(8, 8))) + Vector2(r, r)
		placed.append(spot)
		l.target = spot


## Off the touch controls' corners: up out of one, or in along the bottom, whichever's less.
static func _off_pads(spot: Vector2, pads: Array[Rect2], r: float, mid: Vector2, box: Rect2) -> Vector2:
	for p in pads:
		var keep := p.grow(r)
		if keep.has_point(spot):
			var up := Vector2(spot.x, keep.position.y)
			var side := Vector2(keep.position.x if keep.get_center().x > mid.x else keep.end.x, spot.y)
			spot = up if spot.distance_to(up) <= spot.distance_to(side) else side
			spot = spot.clamp(box.position, box.end)
	return spot


class Lens extends Control:
	var player: MapPlayer
	var host: Node
	var target := Vector2.ZERO
	var pointing := Vector2.DOWN
	var leaving := false
	var seen_t := 0.0       # how long they've been back in sight
	var _k := 0.0           # popping in and out
	var _vp: SubViewport
	var _cam: Camera3D
	var _pic: TextureRect
	var _placed := false
	var _r := RADIUS

	func _init(h: Node) -> void:
		host = h
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_vp = SubViewport.new()
		var px := int(RADIUS * 2.0 * (0.8 if OS.has_feature("web") else 1.25))
		_vp.size = Vector2i(px, px)
		_vp.handle_input_locally = false
		_vp.gui_disable_input = true
		_vp.audio_listener_enable_3d = false
		_vp.use_hdr_2d = (Engine.get_main_loop() as SceneTree).root.use_hdr_2d  # (the screen's colour space: not washed out)
		_vp.msaa_3d = h.get_viewport().msaa_3d  # (as the screen's: another setting has the graphics card make every material anew)
		add_child(_vp)
		_cam = Camera3D.new()
		_cam.fov = 38.0
		_cam.far = 300.0
		_vp.add_child(_cam)
		_cam.current = true
		_pic = TextureRect.new()
		_pic.texture = _vp.get_texture()
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_SCALE
		_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = _mask()
		_pic.material = m
		add_child(_pic)

	func open(p: MapPlayer) -> void:
		player = p
		leaving = false
		seen_t = 0.0
		_k = 0.0
		_placed = false
		visible = true

	func shut() -> void:
		visible = false
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

	func gone() -> bool:
		return leaving and _k <= 0.0

	func step(dt: float, k: float, draw_now: bool) -> void:
		_k = move_toward(_k, 0.0 if leaving else 1.0, dt * 6.0)
		_r = RADIUS * k
		if not _placed:
			position = target
			_placed = true
		position = position.lerp(target, 1.0 - exp(-12.0 * dt))
		var pop := _k * _k * (3.0 - 2.0 * _k) * (1.0 + 0.12 * sin(_k * PI))  # (a little overshoot)
		scale = Vector2.ONE * pop
		modulate.a = clampf(_k * 1.5, 0.0, 1.0)
		_pic.position = Vector2(-_r, -_r)
		_pic.size = Vector2(_r, _r) * 2.0
		# its camera: the map camera's way round, close on them
		var yaw: float = host.cam_yaw
		var pitch: float = maxf(host.cam_pitch, deg_to_rad(6.0))
		var at := player.global_position + Vector3(0, 0.45, 0)
		_cam.global_position = at + Basis(Vector3.UP, yaw) * (Vector3(0, sin(pitch), cos(pitch)) * LOOK)
		_cam.look_at(at)
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if draw_now else SubViewport.UPDATE_DISABLED
		queue_redraw()

	func _draw() -> void:
		var col: Color = Session.look_color(Session.color_index_of(player.slot))
		var ring := RING * (_r / RADIUS)
		draw_arc(Vector2.ZERO, _r + ring * 0.5, 0.0, TAU, 48, Color(0.04, 0.04, 0.08), ring + 4.0, true)
		draw_arc(Vector2.ZERO, _r + ring * 0.5, 0.0, TAU, 48, col, ring, true)
		var a := pointing.angle()
		var tip := Vector2.from_angle(a) * (_r + ring + ARROW * (_r / RADIUS))
		var l := Vector2.from_angle(a + 0.42) * (_r + ring * 0.3)
		var rr := Vector2.from_angle(a - 0.42) * (_r + ring * 0.3)
		draw_colored_polygon(PackedVector2Array([tip * 1.06, l * 1.02, rr * 1.02]), Color(0.04, 0.04, 0.08))
		draw_colored_polygon(PackedVector2Array([tip, l, rr]), col)

	static var _shader: Shader

	static func _mask() -> Shader:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = """
shader_type canvas_item;
void fragment() {
	float d = distance(UV, vec2(0.5));
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= 1.0 - smoothstep(0.49, 0.5, d);
	COLOR.rgb *= 1.0 - smoothstep(0.38, 0.5, d) * 0.18;  // (a touch darker round its rim: a lens)
}
"""
		return _shader
