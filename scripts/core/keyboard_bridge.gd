class_name KeyboardBridge extends RefCounted

## Separate keyboards and mice, a player each. Godot hears every keyboard as one, so with the
## "Separate keyboards" setting on a small helper (tools/wiimote_helper, keyboard_helper.exe beside
## the game) reads them through Windows' Raw Input and tells this PC's port PORT what's held on each.
## It only passes anything on while the game's window is in front.
##
## One "board" is one physical thing: a keyboard and the touchpad in the same box are one board. The
## first keyboard typed on is the main one (remembered): it's Keyboard and Keyboard 2 as ever, and every other
## keyboard becomes its own device the moment it's typed on, so its Jump joins the lobby like a new
## pad, with its own binds (Bindings.profile). Ids are negative like every keyboard's, so all that
## asks "is this a keyboard?" (Bindings.is_keyboard) already says yes.
##
## Mice: a board's own mouse is its keyboard's. Any other mouse belongs to the main keyboard until a
## click on another keyboard's Controls page links it to that keyboard (link_mouse).
##
## With the setting off, or no helper, this is just Godot's Input and nothing changes.

const PORT := 47201   # (a test run can use another: --kb-port=N, when the game itself is open)
const BASE := -10     # board n is device BASE - n
const MAX := 32
const STALE_MSEC := 1500   # the helper sends a heartbeat: quiet for this long and it's gone
const VIRTUAL := "virtual"   # keys from software (no device): always the main keyboard's
const SETTING := "separate_keyboards"
const E0 := 0x100     # the scancode's prefix, as the helper sends it

## Scancodes as the helper sends them -> Godot's physical keycodes.
const KEYS := {
	0x01: KEY_ESCAPE, 0x02: KEY_1, 0x03: KEY_2, 0x04: KEY_3, 0x05: KEY_4, 0x06: KEY_5, 0x07: KEY_6, 0x08: KEY_7,
	0x09: KEY_8, 0x0A: KEY_9, 0x0B: KEY_0, 0x0C: KEY_MINUS, 0x0D: KEY_EQUAL, 0x0E: KEY_BACKSPACE, 0x0F: KEY_TAB,
	0x10: KEY_Q, 0x11: KEY_W, 0x12: KEY_E, 0x13: KEY_R, 0x14: KEY_T, 0x15: KEY_Y, 0x16: KEY_U, 0x17: KEY_I,
	0x18: KEY_O, 0x19: KEY_P, 0x1A: KEY_BRACKETLEFT, 0x1B: KEY_BRACKETRIGHT, 0x1C: KEY_ENTER, 0x1D: KEY_CTRL,
	0x1E: KEY_A, 0x1F: KEY_S, 0x20: KEY_D, 0x21: KEY_F, 0x22: KEY_G, 0x23: KEY_H, 0x24: KEY_J, 0x25: KEY_K,
	0x26: KEY_L, 0x27: KEY_SEMICOLON, 0x28: KEY_APOSTROPHE, 0x29: KEY_QUOTELEFT, 0x2A: KEY_SHIFT, 0x2B: KEY_BACKSLASH,
	0x2C: KEY_Z, 0x2D: KEY_X, 0x2E: KEY_C, 0x2F: KEY_V, 0x30: KEY_B, 0x31: KEY_N, 0x32: KEY_M, 0x33: KEY_COMMA,
	0x34: KEY_PERIOD, 0x35: KEY_SLASH, 0x36: KEY_SHIFT, 0x37: KEY_KP_MULTIPLY, 0x38: KEY_ALT, 0x39: KEY_SPACE,
	0x3A: KEY_CAPSLOCK, 0x3B: KEY_F1, 0x3C: KEY_F2, 0x3D: KEY_F3, 0x3E: KEY_F4, 0x3F: KEY_F5, 0x40: KEY_F6,
	0x41: KEY_F7, 0x42: KEY_F8, 0x43: KEY_F9, 0x44: KEY_F10, 0x45: KEY_NUMLOCK, 0x46: KEY_SCROLLLOCK,
	0x47: KEY_KP_7, 0x48: KEY_KP_8, 0x49: KEY_KP_9, 0x4A: KEY_KP_SUBTRACT, 0x4B: KEY_KP_4, 0x4C: KEY_KP_5,
	0x4D: KEY_KP_6, 0x4E: KEY_KP_ADD, 0x4F: KEY_KP_1, 0x50: KEY_KP_2, 0x51: KEY_KP_3, 0x52: KEY_KP_0,
	0x53: KEY_KP_PERIOD, 0x56: KEY_BACKSLASH, 0x57: KEY_F11, 0x58: KEY_F12,
	E0 | 0x1C: KEY_KP_ENTER, E0 | 0x1D: KEY_CTRL, E0 | 0x35: KEY_KP_DIVIDE, E0 | 0x37: KEY_PRINT, E0 | 0x38: KEY_ALT,
	E0 | 0x47: KEY_HOME, E0 | 0x48: KEY_UP, E0 | 0x49: KEY_PAGEUP, E0 | 0x4B: KEY_LEFT, E0 | 0x4D: KEY_RIGHT,
	E0 | 0x4F: KEY_END, E0 | 0x50: KEY_DOWN, E0 | 0x51: KEY_PAGEDOWN, E0 | 0x52: KEY_INSERT, E0 | 0x53: KEY_DELETE,
	E0 | 0x5B: KEY_META, E0 | 0x5C: KEY_META, E0 | 0x5D: KEY_MENU,
}

static var _udp: PacketPeerUDP
static var _tried := false
static var _boards: Dictionary = {}   # n -> {id, name, keys: {Key: true}, mouse: mask, typed: bool, seen: msec}
static var _heard := 0
static var _pid := -1
static var test_port := 0   # (tests: their own port, so they run with the game open)


static func port() -> int:
	if test_port > 0:
		return test_port
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kb-port="):
			return int(a.get_slice("=", 1))
	return PORT


static func is_virtual(device: int) -> bool:
	return device <= BASE and device > BASE - MAX


static func enabled() -> bool:
	return bool(Session.settings.get(SETTING, false))


## Is the helper telling us who's who right now? If not, it's all Godot's Input as ever.
static func active() -> bool:
	if not enabled():
		return false
	pump()
	return _heard > 0 and Time.get_ticks_msec() - _heard < STALE_MSEC


static func listening() -> bool:
	_open()
	return _udp != null


static func _open() -> void:
	if _tried:
		return
	_tried = true
	var u := PacketPeerUDP.new()
	if u.bind(port(), "127.0.0.1") == OK:
		_udp = u


## Takes in whatever the helper has sent. Cheap: call it as often as you like.
static func pump() -> void:
	_open()
	if _udp == null:
		return
	while _udp.get_available_packet_count() > 0:
		var p := _udp.get_packet()
		if p.size() < 5 or p[0] != 0x4B or p[1] != 0x42 or int(p[3]) >= MAX:  # "KB"
			continue
		var n := int(p[3])
		if not _boards.has(n):
			_boards[n] = {id = "", name = "", keys = {}, mouse = 0, typed = false, seen = 0}
		_heard = Time.get_ticks_msec()
		if p[2] == 0x4E:  # N
			_read_name(_boards[n], p)
		elif p[2] == 0x31:
			_read_state(_boards[n], p)


static func _read_name(b: Dictionary, p: PackedByteArray) -> void:
	var id_end := 5 + int(p[4])
	if p.size() <= id_end or p.size() < id_end + 1 + int(p[id_end]):
		return
	b.id = p.slice(5, id_end).get_string_from_ascii()
	b.name = p.slice(id_end + 1, id_end + 1 + int(p[id_end])).get_string_from_utf8()


static func _read_state(b: Dictionary, p: PackedByteArray) -> void:
	if p.size() < 8 or p.size() < 8 + 2 * int(p[7]):
		return
	b.seen = Time.get_ticks_msec()
	b.mouse = int(p[5]) | (int(p[6]) << 8)
	var keys := {}
	for i in int(p[7]):
		var key: int = KEYS.get(int(p[8 + 2 * i]) | (int(p[9 + 2 * i]) << 8), KEY_NONE)
		if key != KEY_NONE:
			keys[key] = true
	b.keys = keys
	if not keys.is_empty() and not b.typed:
		_first_key(b)


## This board has just been typed on for the first time. With no main keyboard here, it's the main one.
static func _first_key(b: Dictionary) -> void:
	b.typed = true
	if b.id == "" or b.id == VIRTUAL:
		return
	var main := str(Session.settings.get("main_keyboard", ""))
	if main == "" or not _here(main):
		Session.settings["main_keyboard"] = b.id
		Session.save_settings()


static func _here(id: String) -> bool:
	var now := Time.get_ticks_msec()
	for n: int in _boards:
		if _boards[n].id == id and now - int(_boards[n].seen) < STALE_MSEC:
			return true
	return false


static func _is_main(b: Dictionary) -> bool:
	return b.id == VIRTUAL or b.id == "" or b.id == str(Session.settings.get("main_keyboard", ""))


## The extra keyboards that have been typed on, as devices.
static func present() -> Array[int]:
	var out: Array[int] = []
	if not active():
		return out
	var now := Time.get_ticks_msec()
	for n: int in _boards:
		var b: Dictionary = _boards[n]
		if b.typed and not _is_main(b) and now - int(b.seen) < STALE_MSEC:
			out.append(BASE - n)
	out.sort()
	out.reverse()  # (lowest board first)
	return out


static func name_of(device: int) -> String:
	var b: Dictionary = _boards.get(BASE - device, {})
	var s := str(b.get("name", ""))
	return s if s != "" else "Keyboard %d" % (BASE - device + 1)


## What Bindings saves this keyboard's binds under: it stays the same whatever port or order it's in.
static func id_of(device: int) -> String:
	return str(_boards.get(BASE - device, {}).get("id", str(device)))


## Is key `k` held on this keyboard?
static func key_held(device: int, k: int) -> bool:
	if not active():
		return not is_virtual(device) and Input.is_physical_key_pressed(k as Key)
	if is_virtual(device):
		return _boards.get(BASE - device, {}).get("keys", {}).has(k)
	for n: int in _boards:
		if _is_main(_boards[n]) and _boards[n].keys.has(k):
			return true
	return false


## Is mouse button `button` held on this keyboard's mouse?
static func mouse_held(device: int, button: int) -> bool:
	if not active():
		return not is_virtual(device) and Input.is_mouse_button_pressed(button as MouseButton)
	var me := device if is_virtual(device) else InputHub.KB_A
	for n: int in _boards:
		if int(_boards[n].mouse) & (1 << button) != 0 and _mouse_owner(n) == me:
			return true
	return false


## Whose mouse board n is: the keyboard it was linked to, the extra keyboard it's built into, or the main keyboard.
static func _mouse_owner(n: int) -> int:
	var b: Dictionary = _boards[n]
	var linked := str((Session.settings.get("mouse_links", {}) as Dictionary).get(b.id, ""))
	if linked != "":
		for m: int in _boards:
			if _boards[m].id == linked and _boards[m].typed and not _is_main(_boards[m]):
				return BASE - m
	return BASE - n if b.typed and not _is_main(b) else InputHub.KB_A


## From now on this mouse (found by a press from held_binds) is `device`'s.
static func link_mouse(mouse_board: String, device: int) -> void:
	var links: Dictionary = (Session.settings.get("mouse_links", {}) as Dictionary).duplicate()
	links[mouse_board] = id_of(device)
	Session.set_setting("mouse_links", links)


## Back to the main keyboard, for every mouse linked to `device`.
static func unlink_mice(device: int) -> void:
	var links: Dictionary = (Session.settings.get("mouse_links", {}) as Dictionary).duplicate()
	for mouse: String in links.keys():
		if links[mouse] == id_of(device):
			links.erase(mouse)
	Session.set_setting("mouse_links", links)


## Everything down that `device` could bind right now, for the Controls page: binding -> the board it came
## from. Its own keys, and the buttons of any mouse (clicking one on this page is how it gets linked).
static func held_binds(device: int) -> Dictionary:
	var out := {}
	pump()
	var b: Dictionary = _boards.get(BASE - device, {})
	for k: int in b.get("keys", {}):
		out[k] = str(b.get("id", ""))
	for n: int in _boards:
		for button in range(1, 16):
			if int(_boards[n].mouse) & (1 << button) != 0:
				out[Bindings.MOUSE + button] = str(_boards[n].id)
	return out


## Where keyboard_helper.exe is (beside the game's exe, or in the source tree), or "".
static func helper_path() -> String:
	if OS.get_name() != "Windows":
		return ""
	for path in [OS.get_executable_path().get_base_dir().path_join("keyboard_helper.exe"),
			ProjectSettings.globalize_path("res://tools/wiimote_helper/bin/keyboard_helper.exe")]:
		if FileAccess.file_exists(path):
			return path
	return ""


## Starts or stops the helper to match the setting (Session.apply_settings).
static func sync_helper() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var running := _pid > 0 and OS.is_process_running(_pid)
	if enabled() and not running and helper_path() != "":
		_pid = OS.create_process(helper_path(), ["--parent", str(OS.get_process_id())])
	elif not enabled() and running:
		OS.kill(_pid)
		_pid = -1


## Tests: forget every board.
static func reset() -> void:
	_boards.clear()
	_heard = 0
