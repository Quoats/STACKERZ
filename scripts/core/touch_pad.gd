class_name TouchPad extends CanvasLayer

## On-screen controls for a phone or tablet (the browser build; a Windows touchscreen too): one more
## controller, device DEVICE, that answers InputHub.joy_button / joy_axis like an Xbox pad. So it joins,
## plays, steers menus, goes online and rebinds exactly as a pad does, and nothing else needs to know.
##   playing ... a floating stick on the left (it starts where your thumb lands); on the right Jump (big),
##               Run, Spin, Grab, Roll (LT) and Pound (RT); Pause top right, Items beside it on the islands.
##               On the islands and in 3D, a drag anywhere else on the right turns the camera (the right stick).
##               Two fingers there pinch the picture bigger or smaller: that player's camera zoom.
##   menus ..... A (choose), B (back), Start, the tab buttons (LB / RB) and a small D-pad; rows can be tapped too.
## Settings: touch_controls (auto: on a phone, or once the screen is touched / on / off), touch_size, touch_alpha.
## Each control has a Control under it that stops the click the browser makes out of the tap, so a press on a
## button never also taps the menu row under it.

const DEVICE := 900
const STICK_R := 135.0      # the stick's reach (viewport pixels, at size 1)
const BIG_R := 104.0        # Jump
const BTN_R := 74.0         # the other action buttons
const SMALL_R := 50.0       # Pause, Items, the menu buttons' little ones
const GAP := 22.0
const EDGE := 36.0          # from the safe area's edge
const CAM_R := 170.0        # a camera drag this far from where it began is a full right stick
const CHAT := -100          # the CHAT button's id (online, in play): it opens the Chat line, it's no pad button

static var instance: TouchPad = null
static var _held := {}      # JoyButton -> true while a finger is on it
static var _axes := {}      # JoyAxis -> float
static var _seen_touch := false
static var _pad_used := false  # a real controller / keyboard press since the last touch (auto hides then)
static var test_on := false    # (tests: shown, though headless)

enum Mode { HIDDEN, PLAY, MENU }

var mode := Mode.HIDDEN
var _layout_key := ""
var _buttons: Array[Dictionary] = []  # {id, at, r, label, axis}
var _fingers := {}                    # touch index -> {kind: "stick" | "cam" | "button", ...}
var _stick_home := Vector2.ZERO
var _stick_at := Vector2.ZERO         # where the stick's base is now (its home till a thumb lands)
var _stick_knob := Vector2.ZERO
var _cam_from := Vector2.ZERO
var _stick_zone := Rect2()
var _cam_zone := Rect2()
var _canvas: Control
var _blockers: Control
var _font: Font


## The controls' size setting as a scale (Small 0.8 .. Huge 1.4).
static func size_k() -> float:
	return clampf(str(Session.settings.get("touch_size", "t_100")).trim_prefix("t_").to_float() / 100.0, 0.6, 1.5)


static func is_virtual(device: int) -> bool:
	return device == DEVICE


static func button(b: int) -> bool:
	return _held.has(b)


static func axis(a: int) -> float:
	return float(_axes.get(a, 0.0))


## Shown (and so one of InputHub.pads()).
static func active() -> bool:
	if Session.upright_covered:
		return false  # (a phone held upright, Allow portrait off: under the turn-sideways cover)
	if test_on:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	match str(Session.settings.get("touch_controls", "auto")):
		"off":
			return false
		"on":
			return true
	return (Session.phone_web() or _seen_touch) and not (_pad_used and not _in_roster())


## While playing: the screen's corners the pad's own (the action buttons bottom right, the stick at rest bottom
## left), as rects on a screen `view` big - for things drawn along the edges (lenses) to keep off.
static func keep_out(view: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	if instance == null or not instance.visible or instance.mode != Mode.PLAY:
		return out
	var own := DisplayLayout.viewport_size(instance._canvas)
	if own.x <= 0.0 or own.y <= 0.0:
		return out
	var s := view / own
	var cluster := Rect2()
	for b: Dictionary in instance._buttons:
		var at: Vector2 = b.at
		if at.y < own.y * 0.5:
			continue  # (Pause and Bag, small along the top)
		var r := Rect2(at - Vector2(b.r, b.r), Vector2(b.r, b.r) * 2.0)
		cluster = r if cluster.size == Vector2.ZERO else cluster.merge(r)
	if cluster.size != Vector2.ZERO:
		out.append(Rect2(cluster.position * s, cluster.size * s))
	var sr := instance._stick_r()
	out.append(Rect2((instance._stick_home - Vector2(sr, sr)) * s, Vector2(sr, sr) * 2.0 * s))
	return out


## How far down the small buttons along the top right reach (Pause, Bag, World, Back, Menu), on a screen `view`
## big: 0 when the pad's hidden. The minimap in that corner starts under them.
static func top_right_bottom(view: Vector2) -> float:
	if instance == null or not instance.visible or instance.mode == Mode.HIDDEN:
		return 0.0
	var own := DisplayLayout.viewport_size(instance._canvas)
	if own.x <= 0.0 or own.y <= 0.0:
		return 0.0
	var bottom := 0.0
	for b: Dictionary in instance._buttons:
		var at: Vector2 = b.at
		if at.y < own.y * 0.5 and at.x > own.x * 0.5:
			bottom = maxf(bottom, at.y + float(b.r))
	return bottom * view.y / own.y


static func _in_roster() -> bool:
	for e in Session.roster:
		if int(e.get("device", -1)) == DEVICE and int(e.get("peer", 1)) == Net.my_peer():
			return true
	for e in Net.lobby:
		if int(e.get("device", -1)) == DEVICE and int(e.get("peer", 1)) == Net.my_peer():
			return true
	return false


func _ready() -> void:
	instance = self
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_draw_pad)
	add_child(_canvas)
	_blockers = Control.new()
	_blockers.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blockers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_blockers)
	_font = Hud.toast_font()


func _process(_dt: float) -> void:
	_release_late()
	var want := Mode.HIDDEN
	if active():
		want = Mode.PLAY if InputHub.in_play and not InputHub.menu_devices.has(DEVICE) and _in_roster() else Mode.MENU
		if want == Mode.MENU and _in_editor():
			want = Mode.HIDDEN  # (the Creator is all buttons of its own: Back / Menu only covered its top bar)
	var view := DisplayLayout.viewport_size(_canvas)
	_hud_bottom = _tally_bottom()
	var key := "%d %s %s %s %s %d %s %s" % [want, view, Session.safe_insets(), Session.settings.get("touch_size", 1.0), InputHub.in_map,
		roundi(_hud_bottom), _on_island(), _lobby_card()] + (" hub" if _hub_2d() else "") + (" net" if Net.is_online() else "")
	if key != _layout_key:
		_layout_key = key
		if want != mode:
			_let_go_all(JOY_BUTTON_START)  # (Pause is in the same corner in play and in menus)
		mode = want
		_lay_out(view)
	visible = mode != Mode.HIDDEN and not InputHub.map_open  # (the full map has its own buttons, and takes the drags)
	var look := _look()
	if look != _drawn:  # (its rings and words are ~50 shapes to build: only when one changes, not every frame)
		_drawn = look
		_canvas.queue_redraw()
	var fade := 0.0 if mode != Mode.HIDDEN else 1.0  # (a pad's button hints: not what a phone player has)
	for n in get_tree().get_nodes_in_group(&"pad_hints"):
		(n as CanvasItem).modulate.a = fade


var _hud_bottom := 0.0


## The bottom of the HUD's top-right tally (coins, crowns...), on this layer's screen: Pause goes under it.
func _tally_bottom() -> float:
	var scene := get_tree().current_scene
	var hud: Variant = scene.get("hud") if scene != null else null
	if not hud is CanvasLayer:
		return 0.0
	var plates: Array = [(hud as CanvasLayer).get("_tally_plate")]
	var avoid: Variant = (hud as CanvasLayer).get("avoid_top")  # (the island's own tallies, a level's...)
	if avoid is Array:
		plates.append_array(avoid)
	var view_w := DisplayLayout.viewport_size(_canvas).x
	var bottom := 0.0
	for plate: Variant in plates:
		if not is_instance_valid(plate) or not plate is Control or not (plate as Control).is_visible_in_tree():
			continue
		var r := (hud as CanvasLayer).transform * (plate as Control).get_global_rect()
		if r.end.x > view_w * 0.7:  # (only what's over on the right, where Pause goes)
			bottom = maxf(bottom, r.end.y)
	return bottom


## The Creator (the level and island editors) is on screen.
func _in_editor() -> bool:
	var scene := get_tree().current_scene
	if scene == null:
		return false
	if scene is Creator:
		return true
	var sc: Script = scene.get_script()
	return sc != null and sc.resource_path.get_file() in ["editor.gd", "world_editor.gd"]


## Out on an island (not a level's 3D part): RT enters the place you stand on.
## A 2D hub (a level with doors), this screen's player being P1: fast travel's theirs.
func _hub_2d() -> bool:
	var scene := get_tree().current_scene
	if InputHub.in_map or scene == null or not scene.has_method(&"_hub_travel_on") or not scene.call(&"_hub_travel_on"):
		return false
	var p := _my_player()
	return p != null and int(p.get("slot")) == 0


func _on_island() -> bool:
	var scene := get_tree().current_scene
	return InputHub.in_map and scene != null and scene.has_method(&"in_section") and not scene.call(&"in_section")


# --- layout -------------------------------------------------------------------------------------------------

func _lay_out(view: Vector2) -> void:
	_buttons.clear()
	for c in _blockers.get_children():
		c.queue_free()
	if mode == Mode.HIDDEN:
		return
	var k := size_k() * view.y / 1080.0
	var area := DisplayLayout.safe_area(_canvas, Vector2(EDGE, EDGE) * view.y / 1080.0)
	var right := area.end.x
	var bottom := area.end.y
	var top := area.position.y
	var small := SMALL_R * k
	# top right: Start (Pause), and on the islands Items (storage: View)
	var pause_at := Vector2(right - small, maxf(top, _hud_bottom + GAP * k) + small)
	_add(JOY_BUTTON_START, pause_at, small, "II" if mode == Mode.PLAY else ("START" if _lobby_card() else "MENU"))
	if mode == Mode.PLAY:
		# Items (Storage, a pad's View): a tap opens the inventory; held, the power-up wheel opens and the finger
		# dragged off it aims (WheelInput)
		var step := Vector2(small * 2.0 + GAP * k, 0)
		_add(JOY_BUTTON_BACK, pause_at - step, small, "BAG")
		# under them, the other two wheels (held, and aimed the same way): the bot commands and the dances
		var row := Vector2(0, small * 2.0 + GAP * k)
		_add(JOY_BUTTON_DPAD_DOWN, pause_at - step + row, small, "BOTS")
		_add(JOY_BUTTON_RIGHT_STICK, pause_at + row, small, "DANCE")
		if Net.is_online():  # (a third row, under the dances: the text chat)
			_add(CHAT, pause_at + row * 2.0, small, "CHAT")
		if InputHub.in_map:
			if _on_island():  # (hold: everyone off to the previous / next world, as a pad's LB / RB)
				var word := "WORLD" if _world_island() else "TRAVEL"
				_add(JOY_BUTTON_RIGHT_SHOULDER, pause_at - step * 2.0, small, word + ">")
				_add(JOY_BUTTON_LEFT_SHOULDER, pause_at - step * 3.0, small, "<" + word)
		elif _hub_2d():  # (a 2D hub: P1 holds them to hop door to door)
			_add(JOY_BUTTON_RIGHT_SHOULDER, pause_at - step * 2.0, small, "TRAVEL>")
			_add(JOY_BUTTON_LEFT_SHOULDER, pause_at - step * 3.0, small, "<TRAVEL")
		var big := BIG_R * k
		var r := BTN_R * k
		var g := GAP * k
		var jump := Vector2(right - big, bottom - big)
		_add(JOY_BUTTON_A, jump, big, "JUMP")
		var row_y := bottom - r
		var run := Vector2(jump.x - big - g - r, row_y)
		_add(JOY_BUTTON_X, run, r, "RUN")
		var spin := Vector2(jump.x, jump.y - big - g - r)
		_add(JOY_BUTTON_Y, spin, r, "$SPIN")
		var grab := Vector2(run.x - r * 0.15, spin.y + r * 0.35)
		_add(JOY_BUTTON_RIGHT_SHOULDER, grab, r, "$GRAB")
		var roll := Vector2(run.x - r * 2.0 - g, row_y)
		_add(-1 - JOY_AXIS_TRIGGER_LEFT, roll, r * 0.9, "ROLL")
		var pound := Vector2(grab.x - r * 2.0 - g * 0.5, grab.y + r * 0.2)
		_add(-1 - JOY_AXIS_TRIGGER_RIGHT, pound, r * 0.9, "$POUND")
		# the stick: anywhere on the left 40% under the HUD's top strip; it rests bottom left
		var sr := STICK_R * k
		_stick_zone = Rect2(Vector2(0, top + small * 2.6), Vector2(view.x * 0.4, view.y - top - small * 2.6))
		_stick_home = Vector2(area.position.x + sr * 1.15, bottom - sr * 1.05)
		_stick_at = _stick_home
		_block(_stick_zone)
		# the rest of the right side turns the camera (3D)
		var cam_top := pause_at.y + small * 1.3
		_cam_zone = Rect2(Vector2(view.x * 0.4, cam_top), Vector2(view.x * 0.6, view.y - cam_top))
	else:
		# every menu: Back and Menu, small, top right (the rows themselves are tapped)
		_add(JOY_BUTTON_B, pause_at - Vector2(small * 2.0 + GAP * k, 0), small, "BACK")
		_stick_zone = Rect2()
		_cam_zone = Rect2()
		if not _lobby_card():
			return
		# the lobby's cards: the rest of a pad's buttons (ready, mode, achievements, level, colour and hat)
		# A in the corner (ready), X beside it (the mode), Y over it (achievements)
		var r := BTN_R * 0.8 * k
		var g := GAP * 0.5 * k
		var a := Vector2(right - r, bottom - r)
		var dd := r * 2.0 + g
		_add(JOY_BUTTON_A, a, r, "$READY")
		_add(JOY_BUTTON_X, a - Vector2(dd, 0), r * 0.85, "MODE")
		_add(JOY_BUTTON_Y, a - Vector2(0, dd), r * 0.85, "AWARDS")
		_add(-1 - JOY_AXIS_TRIGGER_LEFT, a - Vector2(dd, dd), r * 0.85, "LOOKS")  # (the look editor)
		_add(JOY_BUTTON_RIGHT_SHOULDER, pause_at - Vector2(0, -small * 2.0 - g), small, "LEVEL>")
		_add(JOY_BUTTON_LEFT_SHOULDER, pause_at - Vector2(small * 2.0 + g, -small * 2.0 - g), small, "<LEVEL")
		# a small D-pad bottom left (the lobby's colour and hat; a menu's values)
		var d := small * 1.05
		var c := Vector2(area.position.x + d * 3.0, bottom - d * 3.0)
		_add(JOY_BUTTON_DPAD_UP, c + Vector2(0, -d * 2.0), d, "@0HAT")
		_add(JOY_BUTTON_DPAD_DOWN, c + Vector2(0, d * 2.0), d, "@2HAT")
		_add(JOY_BUTTON_DPAD_LEFT, c + Vector2(-d * 2.0, 0), d, "@3COLOUR")
		_add(JOY_BUTTON_DPAD_RIGHT, c + Vector2(d * 2.0, 0), d, "@1COLOUR")


## The lobby's player cards page (join, colour, hat, ready, the mode, the level...), not its main menu.
func _lobby_card() -> bool:
	var scene := get_tree().current_scene
	return scene != null and str(scene.scene_file_path).contains("lobby") and str(scene.get("_page")) == ""


## A button: id >= 0 a pad button, id < 0 a trigger (axis -1 - id) held right down.
func _add(id: int, at: Vector2, r: float, label: String) -> void:
	_buttons.append({"id": id, "at": at, "r": r, "label": label})
	_block(Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0))


func _block(rect: Rect2) -> void:
	var b := Control.new()
	b.position = rect.position
	b.size = rect.size
	b.mouse_filter = Control.MOUSE_FILTER_STOP  # (the tap's emulated click stops here)
	_blockers.add_child(b)


# --- touches ------------------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if InputHub.map_open:
		if not visible:
			_let_go_all()
		return
	if event is InputEventScreenTouch:
		_seen_touch = true
		_pad_used = false
		var t := event as InputEventScreenTouch
		if t.pressed:
			_press(t.index, t.position)
		else:
			_release(t.index)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_drag(d.index, d.position)
	elif (event is InputEventJoypadButton and event.pressed) or (event is InputEventKey and event.pressed):
		if not _pad_used and event.device != DEVICE:
			_pad_used = true


## Two fingers off the buttons: the picture's zoomed by how far apart they go, as photos are (_pinch_with).
const PINCH_MS := 180        # ...a finger on each side of the screen: only when they land together, and
const PINCH_NEAR := 0.5      # this close (screen heights), or both well away from
							 # the stick's place - else it's the stick and the camera, a thumb each
const PINCH_CLEAR := 2.2     # (that far from it: stick radii)

var _pinch := {}             # {a, b: the fingers, from: how far apart they were, k: the zoom then, v: now}


static func pinching() -> bool:
	return instance != null and not instance._pinch.is_empty()


## The finger that makes a pinch with a new one at `at` (-1: none does).
func _pinch_with(at: Vector2, kind: String) -> int:
	if not _pinch.is_empty() or _player_slot() < 0:
		return -1
	for i: int in _fingers:
		var f: Dictionary = _fingers[i]
		if not str(f.kind) in ["stick", "cam"]:
			continue
		var near: bool = at.distance_to(f.at) < PINCH_NEAR * DisplayLayout.viewport_size(_canvas).y
		if f.kind == kind and (kind == "cam" or near) or ((near or _clear_of_stick(at, f.at))
				and Time.get_ticks_msec() - int(f.ms) < PINCH_MS):
			return i
	return -1


func _clear_of_stick(a: Vector2, b: Vector2) -> bool:
	var r := _stick_r() * PINCH_CLEAR
	return a.distance_to(_stick_home) > r and b.distance_to(_stick_home) > r


func _start_pinch(a: int, b: int, at: Vector2) -> void:
	var from: Vector2 = _fingers[a].at
	_release(a)  # (the stick or the camera lets go)
	for i in [a, b]:
		_fingers[i] = {"kind": "pinch", "at": from if i == a else at}
	_pinch = {"a": a, "b": b, "from": maxf(from.distance_to(at), 40.0), "k": StageCamera.extra_zoom(_player_slot()), "v": NAN}


func _drag_pinch() -> void:
	var slot := _player_slot()
	if slot < 0:
		return
	var apart: float = maxf((_fingers[_pinch.a].at as Vector2).distance_to(_fingers[_pinch.b].at), 40.0)
	var v := StageCamera.setting_for(float(_pinch.k) * apart / float(_pinch.from))
	if absf(v) < 0.04:
		v = 0.0  # (easy to get back to exactly none)
	if is_equal_approx(v, float(_pinch.v)):
		return
	_pinch.v = v
	Session.zoom_live(slot, v)
	StageCamera._zoom_note(self, v, slot)


func _end_pinch() -> void:
	if _pinch.is_empty():
		return
	var v := float(_pinch.v)
	for i: int in [_pinch.a, _pinch.b]:  # (the finger still down does nothing more till it's lifted)
		if _fingers.has(i):
			_fingers[i] = {"kind": "tap"}
	_pinch = {}
	if not is_nan(v) and _player_slot() >= 0:
		Session.set_zoom(_player_slot(), snappedf(v, 0.01))  # (kept)


## The touch player's slot in the scene being played (-1: none).
var test_slot := -1


func _player_slot() -> int:
	if test_slot >= 0:
		return test_slot
	var p := _my_player() if mode == Mode.PLAY else null
	return int(p.get("slot")) if p != null else -1


func _press(index: int, at: Vector2) -> void:
	if mode == Mode.HIDDEN:
		return
	if ArrivalMovie.on():  # (the film's over the buttons: a tap anywhere is Jump, which skips it)
		_fingers[index] = {"kind": "button", "id": JOY_BUTTON_A, "from": at}
		_set_button(JOY_BUTTON_A, true)
		return
	for b in _buttons:
		if at.distance_to(b.at) <= float(b.r) * 1.15:  # (a little over the drawn edge: thumbs are blunt)
			if int(b.id) == CHAT:
				_fingers[index] = {"kind": "tap"}
				Chat.open(DEVICE)
				return
			_fingers[index] = {"kind": "button", "id": b.id, "from": at}
			_set_button(int(b.id), true)
			_vibrate()
			return
	var kind := "stick" if _stick_zone.has_point(at) else ("cam" if _cam_zone.has_point(at) else "")
	var other := _pinch_with(at, kind) if kind != "" else -1
	if other >= 0:
		_start_pinch(other, index, at)
		return
	if kind == "stick":
		_fingers[index] = {"kind": "stick", "at": at, "ms": Time.get_ticks_msec()}
		var k := DisplayLayout.viewport_size(_canvas).y / 1080.0 * size_k()
		var sr := STICK_R * k
		_stick_at = Vector2(maxf(at.x, sr * 0.6), at.y)
		_stick_knob = Vector2.ZERO
		_stick_axes()
	elif kind == "cam":
		_fingers[index] = {"kind": "cam", "at": at, "ms": Time.get_ticks_msec()}
		_cam_from = at


func _drag(index: int, at: Vector2) -> void:
	var f: Variant = _fingers.get(index)
	if f == null:
		return
	if f.has("at"):
		f.at = at
	match str(f.kind):
		"pinch":
			_drag_pinch()
		"stick":
			var sr := _stick_r()
			_stick_knob = (at - _stick_at).limit_length(sr)
			if (at - _stick_at).length() > sr * 1.6:  # (the base follows a thumb that wanders far off)
				_stick_at = at - (at - _stick_at).normalized() * sr
			_stick_axes()
		"cam" when InputHub.in_map:
			var v := ((at - _cam_from) / (CAM_R * DisplayLayout.viewport_size(_canvas).y / 1080.0)).limit_length(1.0)
			_axes[JOY_AXIS_RIGHT_X] = v.x
			_axes[JOY_AXIS_RIGHT_Y] = v.y
		"button":  # (slide a thumb from one button onto the next: Run to Jump without lifting)
			if int(f.id) in WHEEL_BUTTONS:  # (BAG, BOTS, DANCE held: their wheel, aimed by the drag)
				var off: Vector2 = at - f.get("from", at)
				if off.length() > 20.0 * DisplayLayout.viewport_size(_canvas).y / 1080.0:
					WheelInput.set_aim(DEVICE, off)
				return
			for b in _buttons:
				if int(b.id) != int(f.id) and at.distance_to(b.at) <= float(b.r) and int(b.id) in [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER]:
					_set_button(int(f.id), false)
					f.id = b.id
					_set_button(int(b.id), true)
					return


## The buttons that hold a wheel open (WheelInput): Storage, the bot commands, the dances.
const WHEEL_BUTTONS: Array[int] = [JOY_BUTTON_BACK, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_RIGHT_STICK]


func _release(index: int) -> void:
	var f: Variant = _fingers.get(index)
	if f == null:
		return
	_fingers.erase(index)
	match str(f.kind):
		"pinch":
			_end_pinch()
		"stick":
			_stick_knob = Vector2.ZERO
			_stick_at = _stick_home
			_axes[JOY_AXIS_LEFT_X] = 0.0
			_axes[JOY_AXIS_LEFT_Y] = 0.0
		"cam":
			_axes[JOY_AXIS_RIGHT_X] = 0.0
			_axes[JOY_AXIS_RIGHT_Y] = 0.0
		"button":
			_set_button(int(f.id), false)


## Every finger lets go - but `keep`, a button in the same spot in both layouts, stays held: Pause, held to fill
## the little pause menu's ring for the full one, keeps being held as the pad turns into the menu's.
func _let_go_all(keep := -999) -> void:
	var kept := false
	for i in _fingers.keys():
		var f: Dictionary = _fingers[i]
		if str(f.kind) == "button" and int(f.id) == keep:
			kept = true
			continue
		_release(int(i))
	var was: Variant = _held.get(keep)
	_held.clear()
	if kept and was != null:
		_held[keep] = was
	_axes.clear()
	_late_up.clear()


func _stick_r() -> float:
	return STICK_R * DisplayLayout.viewport_size(_canvas).y / 1080.0 * size_k()


func _stick_axes() -> void:
	var v := _stick_knob / _stick_r()
	_axes[JOY_AXIS_LEFT_X] = v.x
	_axes[JOY_AXIS_LEFT_Y] = v.y


## A quick tap on a slow frame (a phone loading, a busy island) could come and go between two reads of the pad and
## be lost: a button stays down at least MIN_FRAMES frames, and a release before then waits for them.
const MIN_FRAMES := 2
var _down_at := {}    # id -> the process frame it went down
var _late_up := {}    # id -> true: let go too soon, released once its frames are up


func _set_button(id: int, down: bool) -> void:
	if down:
		_down_at[id] = Engine.get_process_frames()
		_late_up.erase(id)
	elif Engine.get_process_frames() - int(_down_at.get(id, -100)) < MIN_FRAMES:
		_late_up[id] = true
		return
	_apply_button(id, down)


func _release_late() -> void:
	for id: int in _late_up.keys():
		if Engine.get_process_frames() - int(_down_at.get(id, -100)) >= MIN_FRAMES:
			_late_up.erase(id)
			_apply_button(id, false)


func _apply_button(id: int, down: bool) -> void:
	if id < 0:
		_axes[-1 - id] = 1.0 if down else 0.0
	elif down:
		_held[id] = true
	else:
		_held.erase(id)


func _vibrate() -> void:
	if OS.has_feature("web") and bool(Session.settings.get("rumble", true)):
		Input.vibrate_handheld(12)


# --- drawing ------------------------------------------------------------------------------------------------

## Everything the pad's picture depends on (_draw_pad): the same as last time, and it isn't drawn again.
var _drawn: Array = []


func _look() -> Array:
	var out: Array = [mode, float(Session.settings.get("touch_alpha", 0.5)), _canvas.size]
	if mode == Mode.HIDDEN:
		return out
	if mode == Mode.PLAY:
		out.append_array([_stick_r(), _stick_at, _stick_knob, _fingers.values().any(func(f: Dictionary) -> bool: return f.kind == "stick")])
	for b in _buttons:
		out.append_array([b.at, b.r, _is_down(int(b.id)), _live_label(str(b.label))])
	return out


func _draw_pad() -> void:
	if mode == Mode.HIDDEN:
		return
	var alpha := clampf(float(Session.settings.get("touch_alpha", 0.5)), 0.15, 1.0)
	if mode == Mode.PLAY:
		var sr := _stick_r()
		var on := _fingers.values().any(func(f: Dictionary) -> bool: return f.kind == "stick")
		var a := alpha * (1.0 if on else 0.6)
		_canvas.draw_circle(_stick_at, sr, Color(0, 0, 0, 0.28 * a))
		_canvas.draw_arc(_stick_at, sr, 0.0, TAU, 48, Color(1, 1, 1, 0.55 * a), 5.0, true)
		_canvas.draw_circle(_stick_at + _stick_knob, sr * 0.42, Color(1, 1, 1, 0.5 * a))
	for b in _buttons:
		var down := _is_down(int(b.id))
		var at: Vector2 = b.at
		var r := float(b.r)
		var fill := Color(1, 1, 1, 0.42 * alpha) if down else Color(0, 0, 0, 0.32 * alpha)
		_canvas.draw_circle(at, r * (0.94 if down else 1.0), fill)
		_canvas.draw_arc(at, r, 0.0, TAU, 40, Color(1, 1, 1, 0.7 * alpha), maxf(r * 0.06, 3.0), true)
		var text := _live_label(str(b.label))
		var ink := Color(1, 1, 1, minf(0.95, alpha + 0.35))
		if text.begins_with("@"):  # (an arrow: @0 up, @1 right, @2 down, @3 left; then a word under it)
			var ang := int(text.substr(1, 1)) * PI * 0.5
			var word := text.substr(2)
			var c := at + (Vector2(0, -r * 0.18) if word != "" else Vector2.ZERO)
			var pts := PackedVector2Array()
			for v: Vector2 in [Vector2(0, -0.42), Vector2(0.36, 0.22), Vector2(-0.36, 0.22)]:
				pts.append(c + v.rotated(ang) * r * (0.7 if word != "" else 1.0))
			_canvas.draw_colored_polygon(pts, ink)
			if word != "":
				_word(word, at + Vector2(0, r * 0.62), r * 1.8, r * 0.4, ink)
			continue
		var arrow := 0  # ("<WORD" / "WORD>": a little arrow drawn beside the word)
		if text.begins_with("<"):
			arrow = -1
			text = text.substr(1)
		elif text.ends_with(">"):
			arrow = 1
			text = text.left(-1)
		if arrow != 0:
			var tip := at + Vector2(0, -r * 0.42)
			var pts := PackedVector2Array()
			for v: Vector2 in [Vector2(0.2, 0), Vector2(-0.12, -0.16), Vector2(-0.12, 0.16)]:
				pts.append(tip + Vector2(v.x * arrow, v.y) * r)
			_canvas.draw_colored_polygon(pts, ink)
			_word(text, at + Vector2(0, r * 0.12), r * 1.75, r * 0.5, ink)
			continue
		_word(text, at, r * 1.7, r * (0.75 if text.length() <= 2 else 0.5), ink)


## A word centred at `at`, as big as fits `width` (and no taller than `most`).
func _word(text: String, at: Vector2, width: float, most: float, ink: Color) -> void:
	var size := maxi(int(most), 8)
	while size > 8 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 2
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_canvas.draw_string(_font, at + Vector2(-w * 0.5, size * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)


const WEAPON_LABELS := {"lasso": "LASSO", "sun_disc": "DISC", "blaster": "BLAST", "cutlass": "SLASH",
	"bubbles": "BUBBLE", "bow": "SHOOT", "fire_flower": "FIRE", "hammer": "SWING"}


## What a "$..." button does right now: GRAB is THROW while you carry something, the islands' RT is ENTER
## standing on a place (else POUND), the lobby's A is JOIN till you've a card, then READY.
func _live_label(text: String) -> String:
	if not text.begins_with("$"):
		return text
	match text:
		"$GRAB":
			var p := _my_player()
			if p != null and (p.get("carried") != null or p.get("held_prop") != null or int(p.get("held_item") if p.get("held_item") != null else -1) >= 0):
				return "THROW"
			return "GRAB"
		"$POUND":
			if _on_island():
				var scene := get_tree().current_scene
				var card: Variant = scene.get("_card") if scene != null else null
				return "ENTER" if card is Control and (card as Control).visible else "POUND"
			return "POUND"
		"$SPIN":  # (a weapon power-up held: Spin uses it - Laser Tag's blaster says BLAST)
			var p := _my_player()
			var held: Variant = p.get("powers") if p != null else null
			if p != null and Session.map_powers.has(int(p.get("slot"))):  # (3D: the islands keep them here)
				held = Session.map_powers[int(p.get("slot"))]
			if held is Array:
				for k in range((held as Array).size() - 1, -1, -1):
					var kind := str(held[k])
					if WEAPON_LABELS.has(kind):
						return WEAPON_LABELS[kind]
			return "SPIN"
		"$READY":
			return "READY" if _in_roster() else "JOIN"
	return text.substr(1)


## This screen's touch player in the scene (a level's or an island's), or null.
func _my_player() -> Node:
	var slot := -1
	for i in Session.roster.size():
		var e: Dictionary = Session.roster[i]
		if int(e.get("device", -1)) == DEVICE and int(e.get("peer", 1)) == Net.my_peer():
			slot = int(e.get("slot", i))
	var scene := get_tree().current_scene
	if slot < 0 or scene == null:
		return null
	var players: Variant = scene.get("players")
	if not players is Array:
		return null
	for p: Variant in players:
		if p is Node and int((p as Node).get("slot")) == slot:
			return p
	return null


## An island of a world (its own number): LB / RB travel world to world, not fast travel.
func _world_island() -> bool:
	var scene := get_tree().current_scene
	var map: Variant = scene.get("map") if scene != null else null
	return map != null and (Session.world_number_of_map(str(map.get("path"))) > 0 or str(map.get("path")) == MapScreen.SANCTUARY) and not Session.map_test


func _is_down(id: int) -> bool:
	return axis(-1 - id) > 0.5 if id < 0 else _held.has(id)
