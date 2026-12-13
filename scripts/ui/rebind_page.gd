class_name RebindPage extends Node

## The pause menus' "Controls" page: every action the pausing player's device
## has, with what's bound to it. Pick one, press the new key / button (mouse
## buttons work for keyboard players) and it's saved (Bindings). "Reset to
## defaults" puts the device back the way it shipped. Up/down and jump/grab
## drive it like every other menu; while it waits for a key the menu ignores
## that player (World / WorldMap check busy()). Runs while the tree is paused.

signal changed

const WAIT := 6.0      # seconds to press something before the capture gives up
const ARM := 0.25      # ignore input this long after picking a row (that press isn't the new key)
const COOL := 0.3      # ...and this long after a capture, so the new key doesn't also click the menu
const NOT_HERE := -1000
const RED_MARK := ""   # starts a line the menus draw as a red warning

var device := 0
var hints: Array = []  # extra lines under the first hint (the map's own controls)
var intro := ""
var sel := 0
var waiting := ""      # the action being rebound ("" = not capturing)
## The Stick deadzones page (a pad's Controls has a row for it): its rows are the four deadzones.
var dz := false
const DZ_ROWS := [["dz_left_play", "Left stick, playing"], ["dz_right_play", "Right stick, playing"],
	["dz_left_menu", "Left stick, menus + editors"], ["dz_right_menu", "Right stick, menus + editors"]]
var _side := 0
var _side_t := 0.0
var _live_t := 0.0
var _t := 0.0
var _cool := 0.0
var _axis := 0


func _init(p_device: int, p_hints: Array = [], p_intro := "") -> void:
	device = p_device
	hints = p_hints
	intro = p_intro
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "RebindPage"


## The device a roster slot plays with on this machine (NOT_HERE online for someone else's player).
static func device_for(slot: int) -> int:
	for e in Session.roster:
		if int(e.slot) == slot:
			if Net.is_online() and int(e.get("peer", 1)) != Net.my_peer():
				return NOT_HERE
			return int(e.device)
	return NOT_HERE


func busy() -> bool:
	return waiting != "" or _cool > 0.0


func title() -> String:
	if device == NOT_HERE:
		return "Controls"
	if dz:
		return "Stick deadzones: %s" % InputHub.device_name(device)
	return "Controls: %s" % InputHub.device_name(device)


## Rows: a hint line, every action, "Reset to defaults", "Back".
func lines() -> Array:
	var out: Array = []
	if device == NOT_HERE:
		out.append("Rebind on the machine this player plays on.")
		out.append("Back")
		return out
	if dz:
		out.append("Left / right changes one. Raise it until a stick you let go of stays still (too high feels slow to react).")
		for r in DZ_ROWS:
			var right: bool = str(r[0]).begins_with("dz_right")
			var now := InputHub.raw_stick(device, right).length()
			var v := float(Session.settings.get(r[0], InputHub.DEADZONES[r[0]]))
			var row := "%s:   < %.2f >     stick now %.2f" % [r[1], v, now]
			out.append(RED_MARK + row + "   (past it: it moves)" if now > v and now < 0.5 else row)
		out.append("Reset deadzones")
		out.append("Back")
		return out
	out.append(intro if intro != "" else
		"Pick one, then press a %s to add it (press a bound one to remove it)." %
		("key, or click the mouse that's this keyboard's" if KeyboardBridge.is_virtual(device)
			else "key or mouse button" if Bindings.is_keyboard(device) else "button"))
	out.append_array(hints)
	for a in Bindings.actions(device):
		if a == waiting:
			out.append("%s:   press it now...  (%d)" % [Bindings.LABELS[a], ceili(_t)])
		else:
			var clash := Bindings.clashes(device, a)
			var row := "%s:   %s" % [Bindings.LABELS[a], Bindings.binds_text(device, a)]
			# (a leading RED_MARK paints the row red; clash detail is a separate note line)
			if not clash.is_empty():
				out.append(RED_MARK + row)
				out.append(RED_MARK + "   already bound to: " + ", ".join(clash))
			else:
				out.append(row)
	if _has_sticks():
		out.append("Stick deadzones (stick drift)...")
	out.append("Reset to defaults" + ("" if Bindings.is_custom(device) else "  (already)"))
	out.append("Back")
	return out


## A real controller with sticks (not a keyboard or a Wii Remote): it gets the Stick deadzones row.
func _has_sticks() -> bool:
	return device >= 0 and not Bindings.is_keyboard(device) and not WiimoteBridge.is_virtual(device)


## How many lines at the top are small print (the intro and the map's hints).
func note_count() -> int:
	return 1 if device == NOT_HERE else 1 + hints.size()


## Which line is highlighted (the hint lines are never picked).
func selected_line() -> int:
	var base := 1 if device == NOT_HERE else 1 + hints.size()
	if device == NOT_HERE or dz:
		return sel + base
	# Count clash note lines (non-selectable) that fall before this sel index
	var acts := Bindings.actions(device)
	var extra := 0
	for i in mini(sel, acts.size()):
		if not Bindings.clashes(device, acts[i]).is_empty():
			extra += 1
	return sel + base + extra


func _rows() -> int:
	if device == NOT_HERE:
		return 1
	if dz:
		return DZ_ROWS.size() + 2
	return Bindings.actions(device).size() + 2 + (1 if _has_sticks() else 0)


## Menu input from the pausing player's frame. Returns true when the page closes.
func nav(f: InputFrame) -> bool:
	if busy():
		return false
	if dz:
		return _dz_nav(f)
	var dir := signi(roundi(f.move_y))
	var moved := dir != 0 and dir != _axis
	_axis = dir
	if moved:
		sel = wrapi(sel + dir, 0, _rows())
		Sfx.play(&"ui_move")
		changed.emit()
		return false
	var back := sel == _rows() - 1
	if f.just(InputFrame.PAUSE) or f.just(InputFrame.BACK) or (back and (f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB))):
		Sfx.play(&"ui_back")
		return true
	if f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB):
		var acts := Bindings.actions(device)
		if sel < acts.size():
			waiting = acts[sel]
			_t = WAIT
			Sfx.play(&"ui_confirm")
		elif sel == acts.size() and _has_sticks():  # the Stick deadzones page
			dz = true
			sel = 0
			Sfx.play(&"ui_confirm")
		else:  # reset
			Bindings.reset(device)
			Sfx.play(&"ui_confirm")
		changed.emit()
	return false


## The Stick deadzones page: up / down picks, left / right changes it (held: keeps going), Back
## returns to Controls.
func _dz_nav(f: InputFrame) -> bool:
	var dir := signi(roundi(f.move_y))
	var moved := dir != 0 and dir != _axis
	_axis = dir
	var rows := DZ_ROWS.size() + 2
	if moved:
		sel = wrapi(sel + dir, 0, rows)
		Sfx.play(&"ui_move")
		changed.emit()
		return false
	var back := sel == rows - 1
	if f.just(InputFrame.PAUSE) or f.just(InputFrame.BACK) or (back and (f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB))):
		dz = false
		sel = Bindings.actions(device).size()  # (back on the row that opened it)
		Sfx.play(&"ui_back")
		changed.emit()
		return false
	if sel == rows - 2 and (f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB)):
		for r in DZ_ROWS:
			Session.settings[r[0]] = InputHub.DEADZONES[r[0]]
		Session.save_settings()
		Sfx.play(&"ui_confirm")
		changed.emit()
		return false
	var side := signi(roundi(f.move_x))
	var step := side != 0 and side != _side
	if side != 0 and side == _side:
		_side_t += get_process_delta_time()
		if _side_t > 0.35:  # (held: one step every 50 ms)
			_side_t -= 0.05
			step = true
	else:
		_side_t = 0.0
	_side = side
	if step and sel < DZ_ROWS.size():
		var key: String = DZ_ROWS[sel][0]
		var v := float(Session.settings.get(key, InputHub.DEADZONES[key]))
		Session.settings[key] = snappedf(clampf(v + 0.01 * side, 0.0, InputHub.DEADZONE_MAX), 0.01)
		Session.save_settings()
		Sfx.play(&"ui_move")
		changed.emit()
	return false


func _process(delta: float) -> void:
	if dz:  # (the "stick now" readouts are live)
		_live_t += delta
		if _live_t > 0.1:
			_live_t = 0.0
			changed.emit()
	if _cool > 0.0:
		_cool = maxf(_cool - delta, 0.0)
	if waiting == "":
		_wii_down.clear()
		_board_down = null
		return
	if WiimoteBridge.is_virtual(device) and WAIT - _t >= ARM:
		_poll_wii()
		if waiting == "":
			return
	if KeyboardBridge.is_virtual(device) and WAIT - _t >= ARM:
		_poll_board()
		if waiting == "":
			return
	var before := ceili(_t)
	_t -= delta
	if _t <= 0.0:
		waiting = ""
		_cool = COOL
		Sfx.play(&"ui_back")
		changed.emit()
	elif ceili(_t) != before:
		changed.emit()  # the countdown


## A Wii Remote sends no input events (WiimoteBridge emulates it), so its next new press is read here.
var _wii_down := {}


func _poll_wii() -> void:
	for btn: int in WiimoteBridge.NAMES:
		var now := WiimoteBridge.button(device, btn)
		var was: bool = _wii_down.get(btn, true)  # (held when the wait began: not a new press)
		_wii_down[btn] = now
		if now and not was:
			Bindings.add_bind(device, waiting, btn)
			waiting = ""
			_cool = COOL
			Sfx.play(&"ui_confirm")
			changed.emit()
			return


## Godot can't say which keyboard an event came from, so a separate keyboard's next new press is read here
## too. A click from a mouse that isn't its own makes that mouse this keyboard's.
var _board_down: Variant = null  # (what was already down: null until the wait begins)


func _poll_board() -> void:
	var held := KeyboardBridge.held_binds(device)
	if _board_down == null:
		_board_down = held
		return
	for bind: int in held:
		if (_board_down as Dictionary).has(bind):
			continue
		if bind >= Bindings.MOUSE and held[bind] != KeyboardBridge.id_of(device):
			KeyboardBridge.link_mouse(held[bind], device)
		Bindings.add_bind(device, waiting, bind)
		waiting = ""
		_cool = COOL
		Sfx.play(&"ui_confirm")
		changed.emit()
		return
	_board_down = held


func _input(e: InputEvent) -> void:
	if waiting == "" or WAIT - _t < ARM or KeyboardBridge.is_virtual(device):
		return
	var b := Bindings.from_event(device, e)
	if b < 0:
		return
	Bindings.add_bind(device, waiting, b)
	waiting = ""
	_cool = COOL
	Sfx.play(&"ui_confirm")
	get_viewport().set_input_as_handled()
	changed.emit()
