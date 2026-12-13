class_name OffscreenLens extends CanvasLayer

## Smash-style magnifying lenses: a player off the screen, away from the group (World._update_offscreen),
## shows in a round window on the screen's edge toward them, with what's around them - from the moment
## they're off, so nobody gets lost. Its ring is in their colour and, after World.OFFSCREEN_GRACE seconds,
## fills red as World.OFFSCREEN_KO runs out (a tick every second, faster and higher),
## an arrow on it points at them, and at the end it cracks and bursts. Kept clear of the HUD cards along
## the top and bottom and the plates in the corners, and of each other.
## Presentation only: it reads the players, never changes them.

const RADIUS := 74.0        # the window's radius, at a 1080p screen
const RING := 7.0
const MAX_LENSES := 8       # (each one draws the level again: past this many, the furthest go without)
const MAX_QUIET := 4        # a minigame's lenses on whoever's off screen (no countdown): at most this many
const ZOOM := 0.95          # how much of the level it shows around them
const CORNER_TOP := 96.0    # clear of the level title and the tally plates in the top corners
const GAP := 10.0
const ARROW := 16.0        # how far the arrow sticks out past the ring

## In a browser a lens redraws what's around its player every other frame (each one draws the level again).
static var HALF_RATE := OS.has_feature("web")

var world: World
var _lenses: Dictionary = {}   # slot -> Lens


func _init(p_world: World) -> void:
	world = p_world
	layer = 9  # just under the HUD (10): its cards stay on top
	name = "OffscreenLens"


func _process(dt: float) -> void:
	var view := get_viewport().get_visible_rect().size
	var k := clampf(view.y / 1080.0, 0.55, 1.6)
	var want: Array[Player] = []
	var seen: Rect2 = world._view_rect().grow(-30.0)
	for p in world.players:
		if p.offscreen_t > 0.0 and not p.dead and (p.offscreen_t > World.OFFSCREEN_GRACE or not seen.has_point(p.position)):
			want.append(p)  # (back on screen in the grace: its lens closes - the timer winds down unseen)
	want.sort_custom(func(a: Player, b: Player) -> bool: return a.offscreen_t > b.offscreen_t)
	want = want.slice(0, MAX_LENSES)
	# Anyone the camera isn't showing gets a lens the moment they're off, so nobody gets lost (with no
	# countdown running - a minigame, or someone the camera keeps with the group - theirs stays at 0:
	# no red, no ticking, no knock-out). The furthest off first, and only a few, so the edges don't fill up.
	var away: Array[Player] = []
	for p in world.players:
		if not p.dead and not want.has(p) and not seen.has_point(p.position):
			away.append(p)
	var mid := seen.get_center()
	away.sort_custom(func(a: Player, b: Player) -> bool: return a.position.distance_squared_to(mid) > b.position.distance_squared_to(mid))
	var quiet := MAX_QUIET if not OS.has_feature("web") else 2  # (each lens draws the level again: fewer in a browser)
	want.append_array(away.slice(0, mini(quiet, MAX_LENSES - want.size())))
	for slot in _lenses.keys():
		var l: Lens = _lenses[slot]
		if not want.any(func(p: Player) -> bool: return p.slot == slot):
			if not l.leaving:
				l.leave(l.player.dead)  # knocked out: it bursts; back on screen: it just closes
			if l.gone():
				l.queue_free()
				_lenses.erase(slot)
	for p in want:
		if not _lenses.has(p.slot) or _lenses[p.slot].leaving:
			if _lenses.has(p.slot):
				_lenses[p.slot].queue_free()
			var l := Lens.new(p, world)
			_lenses[p.slot] = l
			add_child(l)
			Sfx.play(&"lens_open", p.position, 1.0 + 0.05 * (p.slot % 4))
	_place(view, k)
	for l: Lens in _lenses.values():
		l.step(dt, k)


## Each lens on the screen's edge where its player is, kept clear of the HUD and the other lenses.
func _place(view: Vector2, k: float) -> void:
	var r := RADIUS * k
	var top := maxf(world.hud._top_inset, 0.0) + CORNER_TOP * k
	var bottom := world.hud.bottom_inset() + 12.0 * k
	var edge := r + ARROW * k + GAP  # (room for the arrow too)
	var box := Rect2(Vector2(edge, top + r), view - Vector2(edge, top + r) - Vector2(edge, bottom + r))
	if box.size.x <= 0.0 or box.size.y <= 0.0:
		return
	var canvas := get_viewport().get_canvas_transform()
	var centre := box.get_center()
	var spots: Array = []
	for l: Lens in _lenses.values():
		var at: Vector2 = canvas * (l.player.position + Vector2(0, -30))
		var d := at - centre
		var t := 1.0
		if absf(d.x) > 0.001:
			t = minf(t, box.size.x * 0.5 / absf(d.x))
		if absf(d.y) > 0.001:
			t = minf(t, box.size.y * 0.5 / absf(d.y))
		var spot := centre + d * t if d.length() > 1.0 else centre
		spots.append(spot)
		l.aim = d.angle()
	# two lenses on the same spot: slide them apart along the edge
	for pass_i in 6:
		for i in spots.size():
			for j in range(i + 1, spots.size()):
				var a: Vector2 = spots[i]
				var b: Vector2 = spots[j]
				var gap := a.distance_to(b)
				var need := r * 2.0 + GAP
				if gap < need:
					var along := (b - a).normalized() if gap > 0.5 else Vector2.RIGHT.rotated(0.7 * j)
					spots[i] = (a - along * (need - gap) * 0.5).clamp(box.position, box.end)
					spots[j] = (b + along * (need - gap) * 0.5).clamp(box.position, box.end)
	var n := 0
	for l: Lens in _lenses.values():
		l.target = spots[n]
		n += 1


## One magnifying lens.
class Lens extends Control:
	var player: Player
	var world: World
	var aim := 0.0          # toward the player (radians)
	var target := Vector2.ZERO
	var leaving := false
	var _burst := false
	var _t := 0.0           # since it opened
	var _out_t := 0.0       # since it started closing
	var _pop := 0.0         # 0 -> 1 opening, 1 -> 0 closing
	var _tick := 0          # whole seconds of the countdown already ticked
	var _sub: SubViewport
	var _cam: Camera2D
	var _view: TextureRect
	var _over: Control
	var _k := 1.0
	var _placed := false

	const OPEN := 0.18
	const CLOSE := 0.22
	const BURST := 0.45

	func _init(p: Player, w: World) -> void:
		player = p
		world = w
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sub = SubViewport.new()
		_sub.world_2d = w.get_viewport().world_2d  # the same level, seen from somewhere else
		_sub.transparent_bg = true
		_sub.render_target_update_mode = SubViewport.UPDATE_ONCE if OffscreenLens.HALF_RATE else SubViewport.UPDATE_ALWAYS
		_sub.size = Vector2i(160, 160)
		_cam = Camera2D.new()
		_cam.zoom = Vector2.ONE * OffscreenLens.ZOOM
		_cam.position_smoothing_enabled = false
		_cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS  # (physics interpolation needs it: Godot warned and switched it)
		_sub.add_child(_cam)
		add_child(_sub)
		_view = TextureRect.new()
		_view.texture = _sub.get_texture()
		_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_view.stretch_mode = TextureRect.STRETCH_SCALE
		_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = _mask_shader()
		_view.material = mat
		add_child(_view)
		_over = Control.new()
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.draw.connect(func() -> void: _paint_over(_over))
		add_child(_over)

	func leave(burst: bool) -> void:
		leaving = true
		_burst = burst
		_out_t = 0.0

	func gone() -> bool:
		return leaving and _out_t >= (BURST if _burst else CLOSE)

	func step(dt: float, k: float) -> void:
		_k = k
		_t += dt
		if leaving:
			_out_t += dt
			_pop = 1.0 - clampf(_out_t / (BURST if _burst else CLOSE), 0.0, 1.0)
		else:
			_pop = clampf(_t / OPEN, 0.0, 1.0)
			var whole := int(floor(player.offscreen_t - World.OFFSCREEN_GRACE)) if player.offscreen_t > World.OFFSCREEN_GRACE else 0  # (no ticking in the grace)
			if whole > _tick and whole < int(World.OFFSCREEN_KO):  # the countdown: faster, higher
				Sfx.play(&"lens_tick", player.position, 1.0 + 0.5 * clampf((whole - World.OFFSCREEN_KO + 6.0) / 5.0, 0.0, 1.0))  # (higher over the last few)
			_tick = whole
		var r := OffscreenLens.RADIUS * k
		var px := int(round(r * 2.0))
		if _sub.size.x != px:
			_sub.size = Vector2i(px, px)
		var d := r * 2.0
		size = Vector2(d, d)
		pivot_offset = size * 0.5
		if not _placed:
			position = target - size * 0.5
			_placed = true
		elif not leaving:
			position = position.lerp(target - size * 0.5, 1.0 - exp(-14.0 * dt))
		var danger := clampf((player.offscreen_t - World.OFFSCREEN_GRACE) / World.OFFSCREEN_KO, 0.0, 1.0)
		var shake := Vector2(sin(_t * 61.0), cos(_t * 53.0)) * 3.0 * k * maxf(danger - 0.55, 0.0) / 0.45 if not leaving else Vector2.ZERO
		_view.position = Vector2(RING * k, RING * k) + shake
		_view.size = size - Vector2(RING * k, RING * k) * 2.0
		var swell := 1.0 + 0.08 * (1.0 - absf(fmod(maxf(player.offscreen_t - World.OFFSCREEN_GRACE, 0.0), 1.0) * 2.0 - 1.0)) * danger  # beats with each second
		var burst_k := 1.0 + (0.35 * (1.0 - _pop) if _burst and leaving else 0.0)
		scale = Vector2.ONE * (lerpf(0.2, 1.0, ease(_pop, 0.4)) * swell if not (_burst and leaving) else burst_k)
		modulate.a = _pop if not (_burst and leaving) else clampf(_pop * 1.6, 0.0, 1.0)
		_cam.global_position = player.position + Vector2(0, -26)
		if OffscreenLens.HALF_RATE and (Engine.get_process_frames() + player.slot) % 2 == 0:
			_sub.render_target_update_mode = SubViewport.UPDATE_ONCE  # (a browser: what's around them, every other frame)
		queue_redraw()
		_over.size = size
		_over.queue_redraw()

	func _draw() -> void:
		var r := size.x * 0.5
		var c := Vector2(r, r)
		var col := Session.look_color(Session.color_index_of(player.slot))
		var danger := clampf((player.offscreen_t - World.OFFSCREEN_GRACE) / World.OFFSCREEN_KO, 0.0, 1.0)
		var hot := Color(1.0, 0.18, 0.15)
		# the glass behind the view (the level's sky doesn't come through a second view), and a drop shadow
		draw_circle(c + Vector2(0, 5 * _k), r, Color(0, 0, 0, 0.35))
		var sky: Array = Art.theme_info(str(world.level.theme)).get("sky", ["#5aa0f0", "#cfe8ff"])  # (a second view has no sky layer)
		draw_circle(c, r - OffscreenLens.RING * _k * 0.5, Color(sky[0]).lerp(Color(sky[1]), 0.4))
		# the arrow, on the ring, toward them
		var tip := c + Vector2.RIGHT.rotated(aim) * (r + 13.0 * _k)
		var side := Vector2.RIGHT.rotated(aim + PI * 0.5) * 11.0 * _k
		var base := c + Vector2.RIGHT.rotated(aim) * (r - 2.0 * _k)
		draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), col.lerp(hot, danger))
		draw_polyline(PackedVector2Array([tip, base + side, base - side, tip]), Color(0, 0, 0, 0.6), 2.0 * _k)

	## The ring, the countdown and the cracks go over the view (_over, drawn on top of it).
	func _paint_over(over: Control) -> void:
		var r := size.x * 0.5
		var c := Vector2(r, r)
		var ring := OffscreenLens.RING * _k
		var col := Session.look_color(Session.color_index_of(player.slot))
		var danger := clampf((player.offscreen_t - World.OFFSCREEN_GRACE) / World.OFFSCREEN_KO, 0.0, 1.0)
		var hot := Color(1.0, 0.18, 0.15)
		over.draw_arc(c, r - ring * 0.5, 0.0, TAU, 64, col.darkened(0.35), ring + 2.0 * _k, true)
		# the countdown: red sweeping round from the top as their time runs out
		if danger > 0.0:
			over.draw_arc(c, r - ring * 0.5, -PI * 0.5, -PI * 0.5 + TAU * danger, 64, hot.lerp(Color(1, 0.9, 0.3), 0.25 * sin(_t * 18.0) + 0.25), ring, true)
		over.draw_arc(c, r - ring * 0.5, 0.0, TAU, 64, Color(1, 1, 1, 0.18), 1.5 * _k, true)
		# glass glint
		over.draw_arc(c, r - ring * 1.8, -PI * 0.92, -PI * 0.62, 12, Color(1, 1, 1, 0.45), 3.0 * _k, true)
		# their tag under it
		var font := Hud.toast_font()
		var tag := Session.tag_of(player.slot)
		var fs := maxi(roundi(24 * _k / 12.0), 1) * 12
		var tw := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		over.draw_string(font, Vector2(r - tw * 0.5, size.y + fs * 0.9), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.2))
		# cracks as the last second runs out, and when it bursts
		var crack := clampf((danger - 0.66) / 0.34, 0.0, 1.0) if not leaving else (1.0 if _burst else 0.0)
		if crack > 0.0:
			var n := 3 + int(crack * 4.0)
			for i in n:
				var a := float(i) * 2.399 + float(player.slot)
				var p0 := c + Vector2.RIGHT.rotated(a) * r * 0.15
				var p1 := c + Vector2.RIGHT.rotated(a + 0.25) * r * (0.45 + 0.35 * crack)
				var p2 := c + Vector2.RIGHT.rotated(a - 0.1) * r * (0.6 + 0.35 * crack)
				over.draw_polyline(PackedVector2Array([p0, p1, p2]), Color(1, 1, 1, 0.75 * crack), 2.0 * _k)
		if leaving and _burst:  # the flash as it bursts
			over.draw_circle(c, r * (1.0 + 0.4 * (1.0 - _pop)), Color(1, 0.95, 0.85, 0.5 * _pop))

	static var _shader: Shader

	static func _mask_shader() -> Shader:
		if _shader == null:
			_shader = Shader.new()
			_shader.code = """shader_type canvas_item;
void fragment() {
	vec2 d = UV - vec2(0.5);
	float r = length(d) * 2.0;
	if (r > 1.0) { discard; }
	vec4 c = texture(TEXTURE, UV);
	// a lens: a touch of bulge-bright in the middle, darker toward the rim
	c.rgb *= mix(1.08, 0.72, smoothstep(0.55, 1.0, r));
	COLOR = c;
}"""
		return _shader
