class_name InputHub extends RefCounted

## Turns physical devices into InputFrames once per tick.
## Two keyboard layouts are supported so two people can test on one keyboard.
##
## The defaults below; players can rebind them (Bindings, the pause menu's Controls page).
## Gamepad (Xbox names): stick/D-pad move, A jump, X or B run, RB grab,
##   RT ground pound (mid-air) and crouch / crawl with no roll (on the ground), LT crouch (mid-air: air roll),
##   Y spin, Start pause, B back, LB/RB prev/next. Held: right stick click the power-up wheel, D-pad down the
##   bot command wheel, D-pad up the emote wheel (WheelInput).
##   In 2D, stick / D-pad down also crouches and crawls (InputFrame.DOWN); in 3D,
##   down only moves. LT still rolls in both.
## Keyboard A: WASD, Space jump, Shift run, F grab, Ctrl pound, C crouch, E spin (2D and 3D islands),
##   Esc/Enter pause, Backspace back, Q/E menu tabs, Q/R island fast travel (E is Spin in play, not travel).
## Keyboard B: arrows, Numpad 0 jump, Ctrl pound, Numpad 5 crouch, Numpad 1 run, 2 grab, 3 spin,
##   Numpad Enter pause, Numpad . back.
## In 2D, S / Down or a pad's stick held down also pounds in mid-air. On the 3D
## map Down only moves; use Ctrl / RT to pound. C / Numpad 5 / LT rolls.
## On the 2.5D world map all four direction keys are movement-only: W / Up stop
## jumping there (up_jumps = false), and S / Down do not crouch or pound. Space /
## Numpad 0 jump; Ctrl / RT pound in the air. Storage uses its own bind (Tab /
## Numpad * / a pad's View), separate from Spin.

const KB_A := -1
const KB_B := -2
const STICK_DEADZONE := 0.2   # the default (Controls > Stick deadzones changes it: deadzone())
## The four stick deadzones (Controls > Stick deadzones), for a stick with drift: each stick has
## one while playing and one for menus and the editors. Settings keys and defaults.
const DEADZONES := {"dz_left_play": 0.2, "dz_right_play": 0.2, "dz_left_menu": 0.2, "dz_right_menu": 0.25}
const DEADZONE_MAX := 0.6
const TRIGGER_PRESS := 0.35   # LT is a button: pressed past this, released under TRIGGER_RELEASE,
const TRIGGER_RELEASE := 0.15 # so a half-squeezed trigger can't flicker crouch (and rolls) on and off
const STICK_CROUCH := 0.6  # stick y (after the deadzone) that counts as holding down: ~37 deg below level

var _prev: Dictionary = {}  # device -> held mask
static var _jump_keys_prev: Dictionary = {}  # device -> Set of jump keys pressed last read
static var _lt_down: Dictionary = {}  # device * 16 + axis -> that trigger currently counts as pressed
var up_jumps := true


## A keyboard watched for a drop-in (no player's) that poll() could only find untouched: nothing held at its last
## poll and no key, mouse button or pad button down anywhere. The watch skips reading its bindings then - every
## tick, for both keyboards, that read cost more than the rest of a level's drop-in check.
func idle_keyboard(device: int) -> bool:
	return (device == KB_A or device == KB_B) and int(_prev.get(device, 0)) == 0 and not Input.is_anything_pressed()


func poll(device: int) -> InputFrame:
	var raw := read(device, up_jumps)
	var f := InputFrame.make(_prev.get(device, 0), raw.x, raw.y, int(raw.z))
	_prev[device] = f.held
	return f


## Drop edge history (e.g. after a scene change so a held button isn't "pressed").
func prime(device: int) -> void:
	_prev[device] = int(read(device, up_jumps).z) & ~InputFrame.JUMP_RETRIGGER


static func all_devices() -> Array[int]:
	var list: Array[int] = [KB_A, KB_B]
	list.append_array(KeyboardBridge.present())
	list.append_array(pads())
	return list


static var test_pads: Array[int] = []  # (tests: pads that aren't plugged in, fed with made-up events)


## Pads that only echo the keyboard: some gaming keyboards are a "gamepad" too, pressing a button with
## each key, so one key press joined two players (that pad as P1, the keyboard as P2). Spotted by name,
## or by pressing a button within ECHO_MS of a key twice in the menus; left out of pads() from then on.
static var echo_pads: Dictionary = {}
static var _key_ms := -100000
static var _pad_ms: Dictionary = {}     # pad -> its last button press (msec), not yet matched to a key
static var _echo_hits: Dictionary = {}  # pad -> presses that came with a key
static var _echo_at: Dictionary = {}    # pad -> when it last came with a key
const ECHO_MS := 120


## Quick taps: the buttons are looked at once a tick, so one that went down and came up again between two looks
## (easy when frames come slowly) was never seen. Every press is kept for the one tick that comes next.
static var _taps := {}       # key / mouse button (Bindings' numbers), or pad * 1000 + button below 0 -> the tick count at the press
static var _tap_at := -100   # ...and at the last of them all


static func _note_tap(event: InputEvent) -> void:
	var k := 0
	if event is InputEventKey:
		if not event.pressed or event.echo:
			return
		k = int(event.physical_keycode)
	elif event is InputEventMouseButton:
		if not event.pressed:
			return
		k = Bindings.MOUSE + int(event.button_index)
	elif event is InputEventJoypadButton:
		if not event.pressed or event.device < 0:
			return
		k = -1 - (int(event.device) * 1000 + int(event.button_index))
	else:
		return
	_tap_at = Engine.get_physics_frames()
	_taps[k] = _tap_at


## Went down since the tick before this one (whether or not it's still down).
static func _tapped(k: int) -> bool:
	var before := Engine.get_physics_frames() - 1
	return _tap_at == before and Engine.is_in_physics_frame() and int(_taps.get(k, -100)) == before


## Every input event (Session._input): key presses and pad presses that come together.
static func note_event(event: InputEvent) -> void:
	_note_tap(event)
	var now := Time.get_ticks_msec()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_menu_click = false  # (a menu that takes this press says so after: touch_menu)
	if event is InputEventKey and event.pressed and not event.echo:
		_key_ms = now
		for d: int in _pad_ms.keys():
			if now - int(_pad_ms[d]) <= ECHO_MS and not _playing(d):
				_echo_hit(d, now)
	elif event is InputEventJoypadButton and event.pressed and event.device >= 0:
		if now - _key_ms <= ECHO_MS and not _playing(event.device):
			_echo_hit(event.device, now)
		else:
			_pad_ms[event.device] = now


## Pad `d` has a player in the game (two people playing press together all the time: no echo there).
static func _playing(d: int) -> bool:
	if not (in_play or in_map):
		return false
	for e in Session.roster:
		if int(e.get("device", -99)) == d and int(e.get("peer", 1)) == Net.my_peer():
			return true
	return false


static func _echo_hit(d: int, now: int) -> void:
	_pad_ms.erase(d)
	_echo_at[d] = now
	_echo_hits[d] = int(_echo_hits.get(d, 0)) + 1
	if int(_echo_hits[d]) >= 2:
		echo_pads[d] = true
	# (it got in with that key press - in the lobby, or from the title - so it's out again: the key's own player stays)
	if not Net.in_round and not (in_play or in_map) and Net.slot_of(Net.my_peer(), d) >= 0:
		Net.lobby_input(d, Net.LEAVE)


## A press from pad `d` not to join with: it echoes the keyboard, or just came with a key press.
static func is_echo(d: int) -> bool:
	if d < 0:
		return false
	var now := Time.get_ticks_msec()
	if now - int(_echo_at.get(d, -100000)) < 400 or now - _key_ms <= ECHO_MS:
		return true
	return is_echo_pad(d)


## A pad that's really the keyboard (it echoed it twice, or calls itself one): left out of pads().
static func is_echo_pad(d: int) -> bool:
	if echo_pads.has(d):
		return true
	if d >= 0 and Input.get_connected_joypads().has(d):
		var n := Input.get_joy_name(d).to_lower()
		return n.contains("keyboard") or n.contains("kbd")
	return false


## The pads that are plugged in (and the Wii Remotes: WiimoteBridge). While the helper reads the
## remotes, the dead pad Windows also shows for each one stays out of the list: same remote, no buttons.
static func pads() -> Array[int]:
	var wii := WiimoteBridge.present()
	var list: Array[int] = test_pads.duplicate()
	for d in Input.get_connected_joypads():
		if is_echo_pad(d):
			continue
		if wii.is_empty() or not WiimoteBridge.is_raw_remote(Input.get_joy_name(d), Input.get_joy_info(d)):
			list.append(d)
	list.append_array(wii)
	if TouchPad.active():
		list.append(TouchPad.DEVICE)  # (the on-screen controls: one more pad)
	return list


## Is that pad's button / axis down? An emulated pad (a Wii Remote) answers for itself.
static func joy_button(d: int, b: int) -> bool:
	if WiimoteBridge.is_virtual(d):
		return WiimoteBridge.button(d, b)
	if TouchPad.is_virtual(d):
		return TouchPad.button(b)
	return Input.is_joy_button_pressed(d, b as JoyButton) or _tapped(-1 - (d * 1000 + b))


static func joy_axis(d: int, a: int) -> float:
	if WiimoteBridge.is_virtual(d):
		return WiimoteBridge.axis(d, a)
	if TouchPad.is_virtual(d):
		return TouchPad.axis(a)
	return Input.get_joy_axis(d, a as JoyAxis)


## Windows' XInput sees at most 4 Xbox-style pads at once (a 5th never shows
## up). With SDL's raw-input driver (play.bat, or any exported build) they come
## through raw input instead and that limit is gone. Other pads and the two
## keyboards never count toward it.
const XINPUT_MAX := 4


static func is_xinput(device: int) -> bool:
	return device >= 0 and OS.get_name() == "Windows" and Input.get_connected_joypads().has(device) \
		and Input.get_joy_info(device).has("xinput_index")  # (a pad that's gone has no info: Godot errors)


## Switch-style pads (Nintendo's own, or a PowerA / HORI / PDP one made for the
## Switch). SDL maps their face buttons by the letter printed on them, and Nintendo
## prints A / B and X / Y the other way round from Xbox (A on the right, B at the
## bottom). pad_button swaps them back for that pad itself, so every bind and menu
## works by physical position, exactly like an Xbox pad (the bottom button jumps),
## whatever the binds say; only the names shown differ: B / A / Y / X, L / R /
## ZL / ZR, Plus, Minus, Home, Capture (Bindings.bind_name). Those brands' Xbox
## pads come through XInput instead and stay Xbox pads.
const NINTENDO_VENDORS := {0x057e: "Nintendo", 0x20d6: "PowerA", 0x0f0d: "HORI", 0x0e6f: "PDP"}


static func is_nintendo(device: int) -> bool:
	if device < 0 or not Input.get_connected_joypads().has(device) or is_xinput(device):
		return false
	var info := Input.get_joy_info(device)
	if NINTENDO_VENDORS.has(int(info.get("vendor_id", "0"))):
		return true
	var n := (str(info.get("raw_name", "")) + " " + Input.get_joy_name(device)).to_lower()
	return n.contains("switch") or n.contains("nintendo") or n.contains("joy-con") or n.contains("pro controller")


## The button Godot reports for the button in Xbox position `b` (JOY_BUTTON_A =
## bottom face button) on pad `d`. The swap is its own inverse, so it also turns a
## pressed Switch button back into its position (Bindings.from_event).
static func pad_button(d: int, b: int) -> int:
	if b <= JOY_BUTTON_Y and is_nintendo(d):
		return [JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_Y, JOY_BUTTON_X][b]
	return b


## A pad's name for people: "Switch pad (PowerA)" rather than "0x20d6/0xa711".
static func pad_name(device: int) -> String:
	if WiimoteBridge.is_virtual(device):
		return WiimoteBridge.name_of(device)
	if TouchPad.is_virtual(device):
		return "Touch"
	if is_xinput(device):
		return "Xbox pad"
	var n := Input.get_joy_name(device)
	if OS.has_feature("web") and (n == "Standard Gamepad Mapping" or n.is_empty()):
		return "Controller"  # (a browser calls every standard pad that)
	if is_nintendo(device):
		var brand: String = NINTENDO_VENDORS.get(int(Input.get_joy_info(device).get("vendor_id", "0")), "")
		if n.begins_with("0x") or n.is_empty():
			return "Switch pad" + (" (%s)" % brand if brand != "" else "")
	return n


## Any button at all on a pad (unmapped pads may not report "A" where we expect it).
static func any_pad_button(device: int) -> bool:
	if device < 0:
		return false
	for b in 21:
		if joy_button(device, b):
			return true
	return false


static func device_name(device: int) -> String:
	match device:
		KB_A: return "Keyboard"
		KB_B: return "Keyboard 2"
	if WiimoteBridge.is_virtual(device):
		return WiimoteBridge.name_of(device)
	if KeyboardBridge.is_virtual(device):
		return KeyboardBridge.name_of(device)
	if TouchPad.is_virtual(device):
		return "Touch"
	return "Bot" if BotBrain.is_bot(device) else "Pad %d" % (device + 1)


## Returns (move_x, move_y, button mask) packed in a Vector3. What each key or
## button does comes from Bindings (rebindable in the pause menu's Controls page).
static func read(device: int, up_jumps := true) -> Vector3:
	if map_open or (chat_devices.has(device) and device != typing and _chat_holds(device, up_jumps)):
		var picked: Variant = _touch_read(device) if searching == device and not map_open else null  # (what it found, put on: its own steps)
		return picked if picked != null else Vector3.ZERO
	var tapped: Variant = _touch_read(device) if device != typing or device != searching else null  # (the search reading its pad: not its own steps)
	if tapped != null:
		return tapped
	if not Bindings.is_keyboard(device):
		return WheelInput.filter(device, _read_pad(device, up_jumps))
	return WheelInput.filter(device, _read_keys(device, up_jumps))


static func _read_keys(device: int, up_jumps: bool) -> Vector3:
	var up := Bindings.key_held(device, "up")
	var down := Bindings.key_held(device, "down")
	var x := float(Bindings.key_held(device, "right")) - float(Bindings.key_held(device, "left"))
	var y := float(down) - float(up)
	var b := _down_action_mask(down, up_jumps)
	var jump_keys_now: Array[int] = []
	for k in Bindings.get_binds(device, "jump"):
		if _jump_binding_allowed(device, int(k), up_jumps) and key_or_mouse(device, int(k)):
			jump_keys_now.append(int(k))
			b |= InputFrame.JUMP
	if _new_jump_key_pressed(device, jump_keys_now):
		b |= InputFrame.JUMP_RETRIGGER
	var menu := in_menu(device)  # (a key shared by Spin and Next: the tab in a menu, Spin in play)
	for action in Bindings.BITS:
		if action != "jump" and Bindings.key_held(device, action, menu):
			b |= Bindings.BITS[action]
	b |= _stick_extras(device, x, y, up_jumps)
	# Autorun (0 toggles it: debugging): it holds right in a level, forward on the islands and in 3D levels, and
	# Run - unless you steer yourself. It's in the keyboard's own input, so it goes online like any press.
	if autorun_poll(device) and not menu:
		if x == 0.0 and y == 0.0:
			if in_map:
				y = -1.0  # (forward: away from the camera)
			else:
				x = 1.0
		b |= InputFrame.RUN
	# Crouch + left/right on a keyboard can't be analog: walk crouched = crawl.
	return Vector3(x, y, b)


## Autorun, per keyboard (the main one's top-row 0 key, a separate keyboard's own; - and = are the camera zoom,
## and the numpad's 0 is the shared keyboard's second player's jump).
static var autorun := {}
static var _autorun_seen := {}  # device -> [the physics frame it was last looked at, 0 down then]


## Whether this keyboard's autorun is on; a fresh press of 0 (in play) turns it on or off, looked at once a
## physics frame however often its input is read.
static func autorun_poll(device: int) -> bool:
	if device == KB_B:
		return false  # (the shared keyboard's 0 is the main player's)
	var frame := Engine.get_physics_frames()
	var seen: Array = _autorun_seen.get(device, [-1, false])
	if int(seen[0]) != frame:
		var down := key_or_mouse(device, KEY_0)
		if down and not bool(seen[1]) and (in_play or in_map):
			autorun[device] = not bool(autorun.get(device, false))
			_autorun_note(device)
		_autorun_seen[device] = [frame, down]
	return bool(autorun.get(device, false))


static func _autorun_note(device: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene := tree.current_scene if tree != null else null
	var hud: Variant = scene.get("hud") if scene != null else null
	if hud != null and hud.has_method("flash"):
		hud.flash("Autorun %s (%s: 0)" % ["on" if autorun[device] else "off", device_name(device)], 1.2)


static func _jump_binding_allowed(device: int, key: int, up_jumps: bool) -> bool:
	return up_jumps or not Bindings.get_binds(device, "up").has(key)


static func _new_jump_key_pressed(device: int, jump_keys_now: Array) -> bool:
	var previous: Dictionary = _jump_keys_prev.get(device, {})
	var current: Dictionary = {}
	for key in jump_keys_now:
		current[int(key)] = true
	_jump_keys_prev[device] = current
	for key in current:
		if not previous.has(key):
			return true
	return false


const TAP_MSEC := 200   # an up press this short, then let go, is a tap
const TAP_HOLD_MSEC := 120  # ...and the jump it makes is held this long (so it's seen as a press)
static var _up_since: Dictionary = {}  # device -> when "up" went down (msec), while it is
static var _tap_until: Dictionary = {}  # device -> the jump from a tap is held until


const SPRINT_TAP_MSEC := 300   # let go and push the same way again within this, and it's a double tap
const SPRINT_PUSH := 0.6       # how far the stick has to go to count as a push
const SPRINT_SAME_WAY := 0.7   # (a dot product: about 45 degrees either side)
static var _sprint: Dictionary = {}  # device -> {dir, down, on, let_go}


## The optional settings, for any controller (stick or keys, and the same in 2D and 3D): down
## pounds in the air (a POUND press: only the air cares), a tap of up jumps, and a double tap of a
## direction sprints. None of it is for menus: there a stick only moves the cursor.
## `flat_2d` false on the 3D map: there up and down are directions to walk, so neither
## the down-pound nor the up-tap jump applies (pound with Ctrl / RT, jump with Space / A).
static func _stick_extras(device: int, x: float, y: float, flat_2d := true) -> int:
	if in_menu(device):
		_up_since.erase(device)
		_tap_until.erase(device)
		_sprint.erase(device)
		return 0
	var bits := _double_tap_sprint(device, Vector2(x, y))
	if flat_2d and Session.settings.get("stick_pound", false) and y >= STICK_CROUCH:
		bits |= InputFrame.POUND
	if flat_2d and Session.settings.get("stick_jump", false):
		var now := Time.get_ticks_msec()
		var up := y <= -STICK_CROUCH
		if up and not _up_since.has(device):
			_up_since[device] = now
		elif not up and _up_since.has(device):
			if now - int(_up_since[device]) <= TAP_MSEC:
				_tap_until[device] = now + TAP_HOLD_MSEC
			_up_since.erase(device)
		if now < int(_tap_until.get(device, 0)):
			bits |= InputFrame.JUMP
	else:
		_up_since.erase(device)
	return bits


## Like Minecraft: push a direction, let go, and push it again quickly. RUN stays held until the push ends.
static func _double_tap_sprint(device: int, move: Vector2) -> int:
	if not Session.settings.get("double_tap_sprint", false):
		_sprint.erase(device)
		return 0
	var s: Dictionary = _sprint.get(device, {dir = Vector2.ZERO, down = false, on = false, let_go = -SPRINT_TAP_MSEC})
	_sprint[device] = s
	var pushed := move.length() >= SPRINT_PUSH
	if pushed and not s.down:
		var dir := move.normalized()
		s.on = dir.dot(s.dir) >= SPRINT_SAME_WAY and Time.get_ticks_msec() - int(s.let_go) <= SPRINT_TAP_MSEC
		s.dir = dir
	elif s.down and not pushed:
		s.on = false
		s.let_go = Time.get_ticks_msec()
	s.down = pushed
	return InputFrame.RUN if s.on else 0


static func _down_action_mask(down_pressed: bool, down_is_action: bool) -> int:
	return InputFrame.DOWN if down_pressed and down_is_action else 0


## A keyboard binding held on this keyboard (KeyboardBridge says whose keys are whose).
static func key_or_mouse(device: int, k: int) -> bool:
	if k >= Bindings.MOUSE:
		if _menu_click and k - Bindings.MOUSE == MOUSE_BUTTON_LEFT:
			return false
		return KeyboardBridge.mouse_held(device, k - Bindings.MOUSE) or (_tapped(k) and not KeyboardBridge.active() and not KeyboardBridge.is_virtual(device))
	return KeyboardBridge.key_held(device, k) or (_tapped(k) and not KeyboardBridge.active() and not KeyboardBridge.is_virtual(device))


## A stick's deadzone (Settings): `right` stick or left, `menu` (menus and the editors) or playing.
static func deadzone(right: bool, menu: bool) -> float:
	var key := "dz_%s_%s" % ["right" if right else "left", "menu" if menu else "play"]
	return clampf(float(Session.settings.get(key, DEADZONES[key])), 0.0, DEADZONE_MAX)


## A stick's raw position with its deadzone taken out: nothing inside it, and the rest stretched so
## the edge still reaches full (round, so a diagonal is as easy as straight).
static func shaped(v: Vector2, dz: float) -> Vector2:
	var mag := v.length()
	if mag <= dz or mag <= 0.0:
		return Vector2.ZERO
	return v / mag * minf((mag - dz) / maxf(1.0 - dz, 0.01), 1.0)


## A pad's stick, raw (Controls > Stick deadzones shows it live).
static func raw_stick(d: int, right: bool) -> Vector2:
	if right:
		return Vector2(joy_axis(d, JOY_AXIS_RIGHT_X), joy_axis(d, JOY_AXIS_RIGHT_Y))
	return Vector2(joy_axis(d, JOY_AXIS_LEFT_X), joy_axis(d, JOY_AXIS_LEFT_Y))


static func _read_pad(d: int, down_is_action: bool) -> Vector3:
	var stick := shaped(raw_stick(d, false), deadzone(false, in_menu(d)))
	if _dpad_moves(d, JOY_BUTTON_DPAD_LEFT): stick.x = -1.0
	if _dpad_moves(d, JOY_BUTTON_DPAD_RIGHT): stick.x = 1.0
	if _dpad_moves(d, JOY_BUTTON_DPAD_UP): stick.y = -1.0
	if _dpad_moves(d, JOY_BUTTON_DPAD_DOWN): stick.y = 1.0
	var b := 0
	for action in Bindings.PAD_ACTIONS:
		if not Bindings.active(action) or not Bindings.BITS.has(action):
			continue  # (the other Spin: 2D levels / 3D map; a wheel's hold button: WheelInput reads it)
		if action == "back" and WiimoteBridge.is_virtual(d) and not in_menu(d):
			continue  # (B pounds in play: it's only Back in menus)
		var tabs := action == "prev" or action == "next"
		for bind in Bindings.get_binds(d, action):
			if _pad_held(d, int(bind)) and (not tabs or Bindings.counts(d, action, int(bind), true)):
				b |= Bindings.BITS[action]  # (a button on both prev and next: the one it is by default, not both)
				break
	b |= _down_action_mask(stick.y >= STICK_CROUCH, down_is_action)
	b |= _stick_extras(d, stick.x, stick.y, down_is_action)
	return Vector3(stick.x, stick.y, b)


## A tap (or a click) on a menu's row becomes the presses a controller would make, fed to that menu's
## device one physics tick at a time with a let-go between them (menus act on a press). So every menu
## works by touch with no code of its own, online too (they go through lockstep like any press).
static var _touch_steps: Array[Vector3] = []
static var _touch_device := -100000
static var _touch_frame := -1
static var _touch_now := Vector3.ZERO
## The left click down now was a menu row's (touch_menu): nothing else reads it till it's let go or pressed again, or the
## click that closes a menu would spin the player behind it (Spin's on the left button).
static var _menu_click := false


static func touch_menu(device: int, steps: Array[Vector3]) -> void:
	_menu_click = true
	_touch_device = device
	_touch_steps.clear()
	for s in InputFrame.packed(steps):  # (straight there, not one option at a time)
		_touch_steps.append(s)
		_touch_steps.append(Vector3.ZERO)


static func _touch_read(device: int) -> Variant:
	if device != _touch_device:
		return null
	var frame := Engine.get_physics_frames()
	if frame != _touch_frame:
		if _touch_steps.is_empty():
			return null
		_touch_frame = frame
		_touch_now = _touch_steps.pop_front()
	return _touch_now


## True in play (not in menus): a D-pad direction bound to an action does that
## instead of moving (the stick still moves; menus keep the whole D-pad).
static var in_play := false
## True on the 3D world map (its own Spin binding: Bindings.spin_action()).
static var in_map := false
## The controllers steering a small pop-up menu while everyone else plays on (MiniPause).
static var menu_devices: Dictionary = {}
## The full map (MapScreen) is open on this machine: its players' input reads as nothing pressed (sent online as
## such, so every machine still plays the same game) while the map takes the keys and sticks.
static var map_open := false


## Text chat (Chat) is open here: these devices read as nothing pressed (sent online as such) while its line is
## open (0), and after it closes until they're let go or that msec passes (Enter / Esc don't also jump or pause).
static var chat_devices: Dictionary = {}
## The pad whose on-screen keys Chat is reading right now: it alone gets through, as in a menu.
static var typing := -100000
## The device whose inventory search is open (InventorySearch): it reads as nothing pressed too, but for the steps the
## search itself takes in the menu.
static var searching := -100000


static func _chat_holds(device: int, up_jumps: bool) -> bool:
	var until: int = chat_devices[device]
	if until == 0:
		return true
	chat_devices.erase(device)
	if Time.get_ticks_msec() < until and (int(read(device, up_jumps).z) & ~InputFrame.RUN) != 0:
		chat_devices[device] = until
		return true
	return false


static func in_menu(d: int) -> bool:
	return not in_play or menu_devices.has(d) or d == typing


static func _dpad_moves(d: int, button: int) -> bool:
	if not joy_button(d, button):
		return false
	if not in_menu(d):
		for action in Bindings.PAD_ACTIONS:  # (bound to anything: it does that, it doesn't also walk)
			if Bindings.get_binds(d, action).has(button):
				return false
	return true


## Is anything bound to `action` held on `device` (a keyboard's keys, a pad's buttons)? For the actions that
## aren't InputFrame bits: the wheels' hold buttons (WheelInput).
static func action_held(device: int, action: String) -> bool:
	if Bindings.is_keyboard(device):
		return Bindings.key_held(device, action)
	for bind in Bindings.get_binds(device, action):
		if _pad_held(device, int(bind)):
			return true
	return false


## A pad binding held: a button, or an axis pushed past halfway. Triggers count
## as pressed past TRIGGER_PRESS and released under TRIGGER_RELEASE, so a
## half-squeezed trigger can't flicker crouch (and rolls) on and off.
static func _pad_held(d: int, bind: int) -> bool:
	if bind >= Bindings.AXIS_NEG:
		return joy_axis(d, bind - Bindings.AXIS_NEG) < -0.5
	if bind >= Bindings.AXIS:
		var axis := bind - Bindings.AXIS
		var key := d * 16 + axis
		var held: bool = joy_axis(d, axis) > (TRIGGER_RELEASE if _lt_down.get(key, false) else TRIGGER_PRESS)
		_lt_down[key] = held
		return held
	return joy_button(d, pad_button(d, bind))
