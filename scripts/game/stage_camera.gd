class_name StageCamera extends Camera2D

## Shared camera that frames every player (NSMBW style). Zooms out as the group
## spreads; once fully zoomed out, the World holds players inside its edges.

const ZOOM_MIN := 0.5     # (the group's widest: only someone further off than this gets a magnifying lens, OffscreenLens)
const BOSS_ZOOM_MIN := 0.62  # framing a boss too: never further out than this (players stay readable)
const FLOOR_SHOWN := 170.0   # locked to an arena: this much floor stays in view under it
const ZOOM_MAX := 1.2     # closest, when everyone's together
const H_PAD := 280.0
const V_PAD := 220.0
const POS_SMOOTH := Vector2(4.5, 3.0)
const ZOOM_SMOOTH := 2.5
const LOOK_AHEAD := 80.0
const EDGE := 24.0

var bounds := Rect2(0, -1000, 10000, 2000)
## The project's base resolution, not the window: play_area() and respawns read
## the camera, so every online machine simulates alike whatever its window size.
## The expanded canvas may reveal more scenery on unusually shaped displays.
var view := Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"),
	ProjectSettings.get_setting("display/window/size/viewport_height"))
var _look := 0.0
var _free_bounds := Rect2()
var _locked := false
var _fit := false  # locked to an arena whose boss is framed along with the players
## Set each tick by the World while `_fit`: the boss's box, kept in frame as far as BOSS_ZOOM_MIN allows.
var focus := Rect2()
var _target_centre := Vector2.ZERO  # what it's heading for, before the level's edges hold it in
## Presentation only: the camera that's actually drawn from. It sits under this one and zooms in further
## (the "cam_zoom" setting) toward `mine`, this machine's own players, while staying inside what this
## camera frames. The play area, respawns and everything else simulated keep reading this camera, so
## each player's zoom is their own and online games stay in step.
var view_cam := Camera2D.new()
var mine: Array[Vector2] = []
## A cinematic is playing (a boss's intro): the zoom setting steps aside so the shot frames what
## it's meant to - and for a boss arena's whole fight too (the camera locked to it), so the boss
## stays on screen - then eases back in after. `_k`: the extra zoom actually used right now.
var cine := false
var _k := 1.0


func _init() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _ready() -> void:
	position_smoothing_enabled = false
	ignore_rotation = true
	view_cam.name = "ViewCamera"
	view_cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	view_cam.position_smoothing_enabled = false
	view_cam.ignore_rotation = true
	add_child(view_cam)


## Draw through the view camera (call instead of make_current).
func show_view() -> void:
	view_cam.make_current()
	_update_view(0.0, true)


## The extra zoom from the setting (-100% to 100%): 1 (off) up to 2 (in), down to 1/4 (out: the camera four times
## as far, mostly for looking round while making things).
## `slot`: that player's own (Session.zoom_of: their own splitscreen view), -1 the shared camera's.
static func extra_zoom(slot := -1) -> float:
	var v := Session.zoom_of(slot)
	return 1.0 + v if v >= 0.0 else 1.0 / (1.0 - 3.0 * v)


## The setting that shows `k` times the picture (extra_zoom, the other way round).
static func setting_for(k: float) -> float:
	return clampf(k - 1.0 if k >= 1.0 else (1.0 - 1.0 / maxf(k, 0.01)) / 3.0, ZOOM_LOW, 1.0)


## How quickly the picture follows the zoom: gently, or right with two fingers that are pinching it (TouchPad).
static func zoom_rate() -> float:
	return 16.0 if TouchPad.pinching() else 3.0


const ZOOM_LOW := -1.0  # (the setting's lowest: -100%)


const ZOOM_STEP := 0.1


## The zoom hotkeys, in levels and on the islands: - or the mouse wheel down zooms out, + / = or the wheel up
## zooms in, a step of the camera zoom setting at a time (held: it keeps going), with a moment's "Zoom 30%" on
## screen. They're the keyboard player's: their own zoom (Session.set_zoom), not anyone else's here. `where`:
## the World or WorldMap. True when it was one.
static func zoom_key(event: InputEvent, where: Node) -> bool:
	var step := 0
	var k := event as InputEventKey
	var mb := event as InputEventMouseButton
	if k != null:
		if not k.pressed or k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
			return false
		match k.keycode:
			KEY_MINUS, KEY_KP_SUBTRACT: step = -1
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL: step = 1  # (= is the + key without Shift)
	elif mb != null and mb.pressed and not mb.ctrl_pressed:
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP: step = 1
			MOUSE_BUTTON_WHEEL_DOWN: step = -1
	if step == 0 or where.get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	if mb != null and (Chat.is_open() or not WheelInput.open_kind(InputHub.KB_A).is_empty()):
		return false  # (the wheel scrolls the chat; a radial wheel's open)
	var slot := keyboard_slot(where)
	var was := Session.zoom_of(slot)
	var now := clampf(snappedf(was + step * ZOOM_STEP, ZOOM_STEP), ZOOM_LOW, 1.0)
	if now != was:
		Session.set_zoom(slot, now)
	_zoom_note(where, now, slot)
	return true


## The slot the first keyboard plays here (-1: nobody does: the shared zoom).
static func keyboard_slot(host: Node) -> int:
	var list: Variant = host.get("players")
	if not list is Array:
		return -1
	for p: Variant in list:
		if p is Node and PowerWheel.device_for(host, int((p as Node).get("slot"))) == InputHub.KB_A:
			return int((p as Node).get("slot"))
	return -1


static func _zoom_note(where: Node, v: float, slot := -1) -> void:
	var tree := where.get_tree()
	var layer := tree.root.get_node_or_null("ZoomNote") as CanvasLayer
	if layer == null:
		layer = CanvasLayer.new()
		layer.name = "ZoomNote"
		layer.layer = 50
		var label := Hud.pixel_label(34, Color.WHITE)
		label.name = "Label"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		label.position.y = 90
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(label)
		tree.root.add_child(layer)
	var l := layer.get_node("Label") as Label
	var who := (Session.tag_of(slot) + " ") if slot >= 0 and Session.roster.size() > 1 else ""
	var how := "" if TouchPad.active() else "   (- / +, mouse wheel)"
	l.text = who + ("Zoom %d%%" % roundi(v * 100.0) if roundi(v * 100.0) != 0 else "Zoom off") + how
	l.modulate.a = 1.0
	if l.has_meta(&"fade") and (l.get_meta(&"fade") as Tween).is_valid():
		(l.get_meta(&"fade") as Tween).kill()  # (a pinch asks many times over: one fade, from the last)
	var tw := l.create_tween()
	l.set_meta(&"fade", tw)
	tw.tween_interval(1.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)


## A phone held upright: the level's 16:9 frame would sit small in the middle with sky and ground filling the rest,
## so the picture zooms in (presentation only: what the game itself frames doesn't change) to fill most of the
## height, leaning toward this machine's players as the zoom setting does.
func _portrait_k() -> float:
	var vs := get_viewport_rect().size
	if vs.y <= vs.x or view.y <= 0.0:
		return 1.0
	var shown := vs / (zoom * _k / Session.ui_scale())
	return clampf(shown.y / (view.y * 1.15), 1.0, 2.2)


func _update_view(dt: float, snap: bool) -> void:
	var target := 1.0 if cine or _locked else extra_zoom()  # (a boss arena frames the whole fight: zooming in would lose the boss)
	_k = target if snap else lerpf(_k, target, 1.0 - DetMath.exp(-zoom_rate() * dt))
	var k := _k * _portrait_k()
	var want := Vector2.ZERO
	if k > 1.001 and not mine.is_empty():
		var c := Vector2.ZERO
		for m in mine:
			c += m
		c = c / mine.size() + Vector2(0, -40.0)
		var room := view * 0.5 / zoom.x - view * 0.5 / (zoom.x * k)  # how far it can lean and stay in this camera's frame
		want = (c - position).clamp(-room, room)
	view_cam.zoom = zoom * k / Session.ui_scale()  # (a bigger UI on a phone doesn't zoom the level in)
	# A screen wider (or taller) than 16:9 sees more than `view`: keep what it shows inside the level.
	# (Only along a side the level is big enough for; a level smaller than the screen stays centred.)
	var shown := get_viewport_rect().size / view_cam.zoom
	var wide := bounds.size.x >= shown.x
	var tall := bounds.size.y >= shown.y
	view_cam.limit_left = int(bounds.position.x) if wide else -10000000
	view_cam.limit_right = int(bounds.end.x) if wide else 10000000
	view_cam.limit_top = int(bounds.position.y) if tall else -10000000
	view_cam.limit_bottom = int(bounds.end.y) if tall else 10000000
	if snap:
		view_cam.position = want
	else:
		view_cam.position = view_cam.position.lerp(want, 1.0 - DetMath.exp(-6.0 * dt))
	if snap:
		view_cam.reset_physics_interpolation()


## The main group (Smash style): the most players that fit in the camera at its widest, and of
## equal groups the one furthest along. Everyone else is off on their own (World: the lens, then a KO).
## Simulation: positions only, so it's the same on every machine.
static func main_group(list: Array[Player], view_size: Vector2, widest := ZOOM_MIN) -> Array[Player]:
	if list.size() <= 1:
		return list
	var span := Vector2(view_size.x / widest - H_PAD * 2.0, view_size.y / widest - V_PAD * 2.0)
	var by_x := list.duplicate()
	by_x.sort_custom(func(a: Player, b: Player) -> bool: return a.position.x < b.position.x or (a.position.x == b.position.x and a.slot < b.slot))
	var best: Array[Player] = []
	var best_x := -INF
	for i in by_x.size():
		# everyone within the span to the right of this one, and within the span up and down of its middle
		var run: Array[Player] = []
		for j in range(i, by_x.size()):
			if by_x[j].position.x - by_x[i].position.x > span.x:
				break
			run.append(by_x[j])
		var ys: Array = run.map(func(p: Player) -> float: return p.position.y)
		ys.sort()
		var mid: float = ys[ys.size() / 2]
		var fit: Array[Player] = []
		for p in run:
			if absf(p.position.y - mid) <= span.y * 0.5:
				fit.append(p)
		var far_x: float = fit.map(func(p: Player) -> float: return p.position.x).max()
		if fit.size() > best.size() or (fit.size() == best.size() and far_x > best_x):
			best = fit
			best_x = far_x
	return best


func track(players: Array[Player], dt: float, snap: bool) -> void:
	if players.is_empty():
		return
	# (positions on World's 1/256 px grid: online, the physics can leave them one bit apart on two
	# machines mid-tick, and the camera feeds the game: what's on screen, who's left behind)
	var box := Rect2((players[0].position * World.SNAP).round() / World.SNAP, Vector2.ZERO)
	var vx := 0.0
	for p in players:
		var at := (p.position * World.SNAP).round() / World.SNAP
		box = box.expand(at + Vector2(0, -40))
		box = box.expand(at)
		vx += roundf(p.velocity.x * World.SNAP) / World.SNAP
	vx /= players.size()
	_look = lerpf(_look, clampf(vx / Tuning.RUN_SPEED, -1.0, 1.0) * LOOK_AHEAD, minf(dt * 2.0, 1.0))

	var fit := minf(view.x / (box.size.x + H_PAD * 2.0), view.y / (box.size.y + V_PAD * 2.0))
	var target_zoom := clampf(fit, min_zoom(), ZOOM_MAX)
	var center := box.get_center()
	if _locked and _fit and focus.size.x > 0.0:
		# the boss too, but not at any price: zooming out for it stops at
		# BOSS_ZOOM_MIN (the players themselves always fit), then the view leans
		# toward the boss as far as it can with everyone still on screen
		var both := box.merge(focus)
		var fit_both := minf(view.x / (both.size.x + H_PAD * 2.0), view.y / (both.size.y + V_PAD * 2.0))
		target_zoom = minf(target_zoom, clampf(fit_both, BOSS_ZOOM_MIN, ZOOM_MAX))
		center = both.get_center() + Vector2(0, 60.0)  # (cancels the usual lift below)
		var half := view * 0.5 / target_zoom - Vector2(H_PAD, V_PAD)  # the players keep their full margin
		var lo := box.end - half
		var hi := box.position + half
		center.x = clampf(center.x, lo.x, hi.x) if lo.x <= hi.x else box.get_center().x
		center.y = clampf(center.y, lo.y, hi.y) if lo.y <= hi.y else box.get_center().y
	_target_centre = center + Vector2(_look, -60.0)
	var target := _clamp_to_bounds(_target_centre, target_zoom)

	if snap:
		zoom = Vector2.ONE * target_zoom
		position = target
	else:
		var z := lerpf(zoom.x, target_zoom, 1.0 - DetMath.exp(-ZOOM_SMOOTH * dt))
		zoom = Vector2(z, z)
		position.x = lerpf(position.x, target.x, 1.0 - DetMath.exp(-POS_SMOOTH.x * dt))
		position.y = lerpf(position.y, target.y, 1.0 - DetMath.exp(-POS_SMOOTH.y * dt))
	position = _clamp_to_bounds(position, zoom.x)
	if snap:
		reset_physics_interpolation()
	_update_view(dt, snap)


## The furthest out it may go: ZOOM_MIN, or less far if the level's too short (or narrow) for that, so
## the view never shows past its top and bottom (under the ground). Stragglers past it get the lens.
func min_zoom() -> float:
	var z := ZOOM_MIN
	if bounds.size.y > 1.0:
		z = maxf(z, view.y / bounds.size.y)
	if bounds.size.x > 1.0:
		z = maxf(z, view.x / bounds.size.x)
	return minf(z, ZOOM_MAX)


## Where things in the level wake up around (World._update_activity): the middle of what a zoom-1
## camera would show here, so zooming in closer than 1 doesn't change when enemies and platforms start.
func activity_x() -> float:
	return _clamp_to_bounds(_target_centre, minf(zoom.x, 1.0)).x


func _clamp_to_bounds(p: Vector2, z: float) -> Vector2:
	var half := view * 0.5 / z
	if bounds.size.x > half.x * 2.0:
		p.x = clampf(p.x, bounds.position.x + half.x, bounds.end.x - half.x)
	else:
		p.x = bounds.get_center().x
	if bounds.size.y > half.y * 2.0:
		p.y = clampf(p.y, bounds.position.y + half.y, bounds.end.y - half.y)
	return p


## Boss fights: frame only the arena until unlock(). `fit`: show all of it at
## once (zoomed out as far as it takes) instead of following the players in it.
func lock_to(r: Rect2, fit := false) -> void:
	if not _locked:
		_free_bounds = bounds
	_locked = true
	_fit = fit
	# a strip of floor under the arena too, so the players' feet aren't down
	# behind the player cards at the bottom of the screen
	bounds = r.grow_individual(48.0, 48.0, 48.0, FLOOR_SHOWN)


func unlock() -> void:
	if _locked:
		bounds = _free_bounds
	_locked = false
	_fit = false


## Horizontal span players may occupy: the widest view the camera can show from here.
func play_area() -> Vector2:
	var half := view.x * 0.5 / ZOOM_MIN
	return Vector2(position.x - half + EDGE, position.x + half - EDGE)
