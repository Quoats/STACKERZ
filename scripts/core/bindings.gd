class_name Bindings extends RefCounted

## Rebindable controls, per device: the two keyboard layouts ("kb_a", "kb_b")
## and each pad ("pad_<device>", falling back to the default pad layout).
## Saved per machine in user://bindings.cfg (not the progress file). Only
## InputHub reads them, turning devices into InputFrames, so they never touch
## the simulation or online sync.
##
## A binding is an int: a keyboard profile holds physical keycodes, plus
## MOUSE + button index for mouse buttons; a pad profile holds button indices,
## plus AXIS + axis index for a trigger / stick pushed past halfway (AXIS_NEG
## for pushed the other way).

const PATH := "user://bindings.cfg"
const MOUSE := 1 << 28      # (above every physical keycode: special keys carry bit 22)
const AXIS := 1 << 29
const AXIS_NEG := 1 << 30

## Every action a keyboard can rebind, in menu order, with what it does. (Not every one is an InputFrame bit:
## the two wheels' hold buttons are only read here, by WheelInput - what they pick goes out as input.)
const KEY_ACTIONS: Array[String] = ["left", "right", "up", "down", "jump", "run", "grab", "crouch", "spin", "spin_map", "pound",
	"storage", "power_wheel", "bot_wheel", "dance_wheel", "pause", "back", "prev", "next", "sig_attack", "sig_stack", "sig_throw", "chat", "bot_list"]
## A pad moves with its stick and D-pad; these are its buttons.
const PAD_ACTIONS: Array[String] = ["jump", "run", "grab", "crouch", "duck", "pound", "spin", "spin_map", "storage", "power_wheel", "bot_wheel", "dance_wheel", "pause", "back", "prev", "next",
	"sig_attack", "sig_stack", "sig_throw", "chat", "bot_list"]
const LABELS := {
	"left": "Move left", "right": "Move right", "up": "Up (aim a high throw)", "down": "Down (crouch, crawl)",
	"duck": "Crouch, crawl (no roll)", "jump": "Jump", "run": "Run", "grab": "Grab / throw (hold: hands up)", "crouch": "Crouch, roll, air roll",
	"spin": "Spin, 2D levels (and power-up weapons)", "spin_map": "Spin, 3D islands", "pound": "Ground pound (in the air)",
	"storage": "Inventory (hold: power-up wheel, with no wheel key)", "pause": "Pause",
	"power_wheel": "Power-up wheel (hold)", "bot_wheel": "Bot command wheel (hold)", "dance_wheel": "Emote wheel (hold)",
	"back": "Back", "prev": "Bubble / fast travel (LB, Q)", "next": "Fast travel (RB, R)",
	"sig_attack": "Bot signal: attack", "sig_stack": "Bot signal: stack on me", "sig_throw": "Bot signal: throw me",
	"chat": "Chat (online, Enter too; / for a command)", "bot_list": "Show / hide the players list",
}
const BITS := {
	"jump": InputFrame.JUMP, "run": InputFrame.RUN, "grab": InputFrame.GRAB, "crouch": InputFrame.CROUCH, "duck": InputFrame.DOWN,
	"spin": InputFrame.SPIN, "spin_map": InputFrame.SPIN, "pause": InputFrame.PAUSE, "back": InputFrame.BACK, "prev": InputFrame.PREV,
	"next": InputFrame.NEXT, "pound": InputFrame.POUND, "storage": InputFrame.STORAGE,
	"sig_attack": InputFrame.SIG_ATTACK, "sig_stack": InputFrame.SIG_STACK, "sig_throw": InputFrame.SIG_THROW,
}

const DEFAULT_KB_A := {
	"left": [KEY_A], "right": [KEY_D], "up": [KEY_W], "down": [KEY_S], "jump": [KEY_SPACE, KEY_W],
	"run": [KEY_SHIFT], "grab": [KEY_F], "crouch": [KEY_C], "spin": [KEY_E, MOUSE + MOUSE_BUTTON_LEFT], "spin_map": [KEY_E, MOUSE + MOUSE_BUTTON_LEFT],
	"pound": [KEY_CTRL], "storage": [KEY_TAB], "power_wheel": [KEY_V], "bot_wheel": [KEY_B, MOUSE + MOUSE_BUTTON_MIDDLE], "dance_wheel": [KEY_N],
	"pause": [KEY_ESCAPE, KEY_ENTER], "back": [KEY_BACKSPACE], "prev": [KEY_Q], "next": [KEY_E, KEY_R],  # (Q / E: left / right in menus; E spins in play (shared()), so out on the islands Q / R fast travel and E spins)
	"sig_attack": [], "sig_stack": [], "sig_throw": [], "chat": [KEY_T], "bot_list": [KEY_G],  # (bot commands: the bot wheel, B or middle click)
}
const DEFAULT_KB_B := {
	"left": [KEY_J, KEY_LEFT], "right": [KEY_L, KEY_RIGHT], "up": [KEY_I, KEY_UP], "down": [KEY_K, KEY_DOWN],
	"jump": [KEY_SEMICOLON, KEY_I, KEY_UP, KEY_KP_0],
	"run": [KEY_APOSTROPHE, KEY_KP_1], "grab": [KEY_SLASH, KEY_KP_2], "crouch": [KEY_PERIOD, KEY_KP_5],
	"spin": [KEY_BRACKETLEFT, KEY_KP_3], "spin_map": [KEY_BRACKETLEFT, KEY_KP_3], "pound": [KEY_BRACKETRIGHT],
	"storage": [KEY_BACKSLASH, KEY_KP_MULTIPLY], "bot_wheel": [KEY_M, KEY_KP_DIVIDE], "dance_wheel": [KEY_COMMA, KEY_KP_SUBTRACT],
	"pause": [KEY_P, KEY_KP_ENTER], "back": [KEY_O, KEY_KP_PERIOD], "prev": [KEY_U, KEY_KP_4], "next": [KEY_Y, KEY_KP_6],
	"sig_attack": [KEY_7, KEY_KP_7], "sig_stack": [KEY_8, KEY_KP_8], "sig_throw": [KEY_9, KEY_KP_9],
}
const DEFAULT_PAD := {
	"jump": [JOY_BUTTON_A], "run": [JOY_BUTTON_X, JOY_BUTTON_B], "grab": [JOY_BUTTON_RIGHT_SHOULDER],
	"crouch": [AXIS + JOY_AXIS_TRIGGER_LEFT], "duck": [AXIS + JOY_AXIS_TRIGGER_RIGHT], "pound": [AXIS + JOY_AXIS_TRIGGER_RIGHT], "spin": [JOY_BUTTON_Y], "spin_map": [JOY_BUTTON_Y],
	"storage": [JOY_BUTTON_BACK],  # (View on an Xbox pad, Share / Create on a PlayStation one, Minus on a Switch)
	"power_wheel": [JOY_BUTTON_RIGHT_STICK], "bot_wheel": [JOY_BUTTON_DPAD_DOWN], "dance_wheel": [JOY_BUTTON_DPAD_UP],
	"pause": [JOY_BUTTON_START], "back": [JOY_BUTTON_B], "prev": [JOY_BUTTON_LEFT_SHOULDER],
	"next": [JOY_BUTTON_RIGHT_SHOULDER],
	"sig_attack": [], "sig_stack": [], "sig_throw": [],  # (bot commands: the bot wheel; D-pad left / right just move)
	"bot_list": [JOY_BUTTON_LEFT_STICK],
}
## The touch buttons (TouchPad) where they differ from a pad's: its BAG button is the inventory on a tap and the
## power-up wheel held, and its DANCE button is its own.
const TOUCH_OWN := {"power_wheel": [], "dance_wheel": [JOY_BUTTON_RIGHT_STICK]}
## A Wii Remote + Nunchuk (WiimoteBridge: the same emulated buttons also serve the remote held sideways).
const DEFAULT_WII := {
	"jump": [JOY_BUTTON_A], "run": [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_Y], "grab": [JOY_BUTTON_DPAD_DOWN],
	"crouch": [JOY_BUTTON_RIGHT_SHOULDER], "duck": [JOY_BUTTON_B], "pound": [JOY_BUTTON_B],
	"spin": [JOY_BUTTON_X, JOY_BUTTON_GUIDE], "spin_map": [JOY_BUTTON_X, JOY_BUTTON_GUIDE],
	"storage": [JOY_BUTTON_BACK], "bot_wheel": [JOY_BUTTON_DPAD_UP], "dance_wheel": [], "pause": [JOY_BUTTON_START], "back": [JOY_BUTTON_B],
	"prev": [JOY_BUTTON_DPAD_LEFT], "next": [JOY_BUTTON_DPAD_RIGHT],
	"sig_attack": [], "sig_stack": [], "sig_throw": [],
}
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start", JOY_BUTTON_LEFT_STICK: "LS click",
	JOY_BUTTON_RIGHT_STICK: "RS click", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right", JOY_BUTTON_MISC1: "Share",
}
## Switch-style pads (InputHub.is_nintendo) name these differently. Pad binds
## mean button positions (InputHub.pad_button), so the bottom face button (Xbox A)
## is the one printed B on a Switch pad, the right one A, the left Y, the top X.
const NINTENDO_NAMES := {
	JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
	JOY_BUTTON_BACK: "Minus", JOY_BUTTON_START: "Plus", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_MISC1: "Capture",
	JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
}
const NINTENDO_AXIS_NAMES := {JOY_AXIS_TRIGGER_LEFT: "ZL", JOY_AXIS_TRIGGER_RIGHT: "ZR"}
const AXIS_NAMES := {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT", JOY_AXIS_RIGHT_X: "Right stick right",
	JOY_AXIS_RIGHT_Y: "Right stick down", JOY_AXIS_LEFT_X: "Stick right", JOY_AXIS_LEFT_Y: "Stick down"}
const AXIS_NEG_NAMES := {JOY_AXIS_RIGHT_X: "Right stick left", JOY_AXIS_RIGHT_Y: "Right stick up",
	JOY_AXIS_LEFT_X: "Stick left", JOY_AXIS_LEFT_Y: "Stick up"}

static var _custom: Dictionary = {}  # profile -> {action: Array[int]} (only what was changed)
static var _loaded := false
static var _touch := {}  # DEFAULT_PAD with TOUCH_OWN over it


static func profile(device: int) -> String:
	match device:
		InputHub.KB_A: return "kb_a"
		InputHub.KB_B: return "kb_b"
	if WiimoteBridge.is_virtual(device):
		return "wii"  # (every Wii Remote shares one set of binds)
	if KeyboardBridge.is_virtual(device):
		return "kb_" + KeyboardBridge.id_of(device)  # (each separate keyboard has its own)
	if TouchPad.is_virtual(device):
		return "touch"
	return "pad_%d" % device


## True if physical key `k` belongs to Keyboard 2 (and not Keyboard 1): who a press on
## the title screen is. Works for whatever they've rebound.
static func keyboard_two_has(k: int) -> bool:
	for action in KEY_ACTIONS:
		if get_binds(InputHub.KB_A, action).has(k):
			return false
	for action in KEY_ACTIONS:
		if get_binds(InputHub.KB_B, action).has(k):
			return true
	return false


static func is_keyboard(device: int) -> bool:
	return device < 0


static func actions(device: int) -> Array[String]:
	return KEY_ACTIONS if is_keyboard(device) else PAD_ACTIONS


static func defaults(device: int) -> Dictionary:
	match device:
		InputHub.KB_A: return DEFAULT_KB_A
		InputHub.KB_B: return DEFAULT_KB_B
	if KeyboardBridge.is_virtual(device):
		return DEFAULT_KB_A
	if WiimoteBridge.is_virtual(device):
		return DEFAULT_WII
	if TouchPad.is_virtual(device):
		if _touch.is_empty():
			_touch = DEFAULT_PAD.duplicate()
			_touch.merge(TOUCH_OWN, true)
		return _touch
	return DEFAULT_PAD


## What's bound to `action` on `device`.
static func get_binds(device: int, action: String) -> Array:
	if device < 0:
		return _look_up(device, action)  # (keyboards come and go under the same number)
	var got: Variant = _pads.get(device)
	if got == null:
		got = {}
		_pads[device] = got
	var binds: Variant = (got as Dictionary).get(action)
	if binds == null:
		binds = _look_up(device, action)
		(got as Dictionary)[action] = binds
	return binds


static var _pads := {}  # each pad's {action: its buttons}, as last looked up (every pad asks twenty times a tick)


static func _look_up(device: int, action: String) -> Array:
	_load()
	var mine: Dictionary = _custom.get(profile(device), {})
	if mine.has(action):
		return mine[action]
	return defaults(device).get(action, [])


## Press-to-bind: a new key / button joins what `action` already has; one it already has comes off again.
## (Any key can sit on several actions, and an action can have several keys: clashes only warn, see clashes.)
static func add_bind(device: int, action: String, bind: int) -> void:
	var binds := get_binds(device, action).duplicate()
	if binds.has(bind):
		binds.erase(bind)
	else:
		binds.append(bind)
	set_binds(device, action, binds)


## The other actions that share a key / button with `action` (names, for the red warning). Shipped
## overlaps (a pad's B runs and goes back) aren't warned about: only ones the player's own binds make.
## Spin vs spin_map, and a key shared() with Prev/Next (E: spin in play, next tab in menus), are
## two uses of the same key in different places — not a clash.
static func clashes(device: int, action: String) -> Array[String]:
	_load()
	var out: Array[String] = []
	var mine: Dictionary = _custom.get(profile(device), {})
	for other in actions(device):
		if other == action or not (mine.has(action) or mine.has(other)):
			continue
		if _alt_spin(action, other):
			continue
		for b in get_binds(device, action):
			if not get_binds(device, other).has(b):
				continue
			if shared(device, int(b)) and _spin_and_tab(action, other):
				continue
			out.append(LABELS[other])
			break
	return out


static func _alt_spin(a: String, b: String) -> bool:
	return (a == "spin" and b == "spin_map") or (a == "spin_map" and b == "spin")


static func _spin_and_tab(a: String, b: String) -> bool:
	var spin := a == "spin" or a == "spin_map" or b == "spin" or b == "spin_map"
	var tab := a == "prev" or a == "next" or b == "prev" or b == "next"
	return spin and tab


static func set_binds(device: int, action: String, binds: Array) -> void:
	_load()
	var key := profile(device)
	var mine: Dictionary = _custom.get(key, {})
	mine[action] = binds.duplicate()
	_custom[key] = mine
	_pads.clear()
	_save()


static func reset(device: int) -> void:
	_load()
	_custom.erase(profile(device))
	_pads.clear()
	_save()
	if KeyboardBridge.is_virtual(device):
		KeyboardBridge.unlink_mice(device)


static func is_custom(device: int) -> bool:
	_load()
	return not (_custom.get(profile(device), {}) as Dictionary).is_empty()


## A binding as text: "Space", "Mouse 1", "RB", "LT".
static func bind_name(device: int, b: int) -> String:
	if is_keyboard(device):
		if b >= MOUSE:
			match b - MOUSE:
				MOUSE_BUTTON_LEFT: return "Left click"
				MOUSE_BUTTON_RIGHT: return "Right click"
				MOUSE_BUTTON_MIDDLE: return "Middle click"
			return "Mouse %d" % (b - MOUSE)
		return OS.get_keycode_string(b as Key)
	if WiimoteBridge.is_virtual(device) and b < AXIS:
		return WiimoteBridge.bind_label(b)
	if b >= AXIS_NEG:
		return AXIS_NEG_NAMES.get(b - AXIS_NEG, "Axis %d -" % (b - AXIS_NEG))
	var switch := InputHub.is_nintendo(device)
	if b >= AXIS:
		if switch and NINTENDO_AXIS_NAMES.has(b - AXIS):
			return NINTENDO_AXIS_NAMES[b - AXIS]
		return AXIS_NAMES.get(b - AXIS, "Axis %d" % (b - AXIS))
	if switch and NINTENDO_NAMES.has(b):
		return NINTENDO_NAMES[b]
	return PAD_NAMES.get(b, "Button %d" % b)


static func binds_text(device: int, action: String) -> String:
	var parts: Array[String] = []
	for b in get_binds(device, action):
		# Prev/Next: E is the next menu tab (shared with Spin) — don't list it as Fast travel.
		if (action == "prev" or action == "next") and not counts(device, action, int(b), false):
			continue
		parts.append(bind_name(device, int(b)))
	if parts.is_empty():
		return "Down, in the air" if action == "pound" and is_keyboard(device) else "(none)"
	return " / ".join(parts)


## Is anything bound to `action` held on a keyboard profile right now? `menu`: in a menu or in
## play (a shared key counts for one or the other: counts()).
static func key_held(device: int, action: String, menu := false) -> bool:
	for b in get_binds(device, action):
		if counts(device, action, int(b), menu) and InputHub.key_or_mouse(device, int(b)):
			return true
	return false


## Spin has two bindings: "spin" in the 2D levels and "spin_map" on the 3D islands (both E by default; Q / R
## fast travel there). Whichever is in use now; the other one does nothing.
static func spin_action() -> String:
	return "spin_map" if InputHub.in_map else "spin"


static func active(action: String) -> bool:
	return (action != "spin" and action != "spin_map") or action == spin_action()


## A keyboard key bound to Spin and to Prev / Next as well (E, by default, in a level) is shared: in
## a menu it's Prev / Next only (the next tab), in play Spin only - one press never does both.
static func shared(device: int, b: int) -> bool:
	if not is_keyboard(device) or not get_binds(device, spin_action()).has(b):
		return false
	return get_binds(device, "prev").has(b) or get_binds(device, "next").has(b)


static func counts(device: int, action: String, b: int, menu: bool) -> bool:
	if not active(action):
		return false
	# One button on both prev and next (added to one in Controls while the other still has it by default): it's
	# the one it belongs to by default - Q left, R right - not both at once, which a menu would read as "next".
	if action == "prev" or action == "next":
		var other := "next" if action == "prev" else "prev"
		if get_binds(device, other).has(b) and (defaults(device).get(other, []) as Array).has(b) and not (defaults(device).get(action, []) as Array).has(b):
			return false
	var spin := action == "spin" or action == "spin_map"
	if spin and menu and b >= MOUSE:
		return false  # (a click on Spin is play only: in a menu it's a click on the menu, and Spin there closes it)
	if (not spin and action != "prev" and action != "next") or not shared(device, b):
		return true
	return not spin if menu else spin


## The first binding of `action` that works there (in a menu or in play), for a hint; -1 if none.
## "spin" means whichever Spin is in use now.
static func hint_bind(device: int, action: String, menu: bool) -> int:
	if action == "spin":
		action = spin_action()
	for b in get_binds(device, action):
		if counts(device, action, int(b), menu):
			return int(b)
	return -1


## The binding an input event would make for `device` (or -1: not this device's, or not usable).
static func from_event(device: int, e: InputEvent) -> int:
	if is_keyboard(device):
		if e is InputEventKey and e.pressed and not e.echo:
			var k := (e as InputEventKey).physical_keycode
			return int(k) if k != KEY_NONE else -1
		if e is InputEventMouseButton and e.pressed:
			return MOUSE + int((e as InputEventMouseButton).button_index)
		return -1
	if e.device != device:
		return -1
	if e is InputEventJoypadButton and e.pressed:
		return InputHub.pad_button(device, int((e as InputEventJoypadButton).button_index))
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		if m.axis_value > 0.6:
			return AXIS + int(m.axis)
		if m.axis_value < -0.6 and m.axis != JOY_AXIS_TRIGGER_LEFT and m.axis != JOY_AXIS_TRIGGER_RIGHT:
			return AXIS_NEG + int(m.axis)
	return -1


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if Session.load_cfg(cfg, PATH) != OK:
		return
	for key in cfg.get_sections():
		var mine := {}
		for action in cfg.get_section_keys(key):
			var v: Variant = cfg.get_value(key, action, [])
			if v is Array:
				mine[action] = (v as Array).map(func(x: Variant) -> int: return int(x))
		_custom[key] = mine
	if _forget_old_defaults():
		_save()


## Keyboards that saved the old defaults (Spin on R, Next / fast travel on E alone: set_binds keeps whatever a
## Controls page visit wrote, defaults too) take today's - E spins, Q / R fast travel - instead. Only those exact
## old lists go; a key the player picked themselves stays.
const OLD_DEFAULTS := {"spin": [KEY_R], "spin_map": [KEY_R], "next": [KEY_E]}


static func _forget_old_defaults() -> bool:
	var changed := false
	for key: String in _custom:
		if not key.begins_with("kb_") or key == "kb_b":
			continue
		var mine: Dictionary = _custom[key]
		for action: String in OLD_DEFAULTS:
			if mine.has(action) and mine[action] == OLD_DEFAULTS[action]:
				mine.erase(action)
				changed = true
	return changed


static func _save() -> void:
	if not Session.persist:
		return  # (tests)
	var cfg := ConfigFile.new()
	for key in _custom:
		for action in _custom[key]:
			cfg.set_value(key, action, _custom[key][action])
	cfg.save(PATH)


## Tests: forget every custom binding (in memory only).
static func clear_all() -> void:
	_loaded = true
	_custom.clear()
	_pads.clear()
