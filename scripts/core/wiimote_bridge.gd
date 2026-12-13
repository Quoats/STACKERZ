class_name WiimoteBridge extends RefCounted

## Wii Remotes, as gamepads. Windows doesn't show a Wii Remote as a gamepad, so a small
## helper (tools/wiimote_helper, wiimote_helper.exe beside the game) reads them over
## Bluetooth HID and sends their buttons to this PC's port PORT. Here they become emulated
## pads with ids BASE, BASE+1, ...: InputHub reads them like any other pad (binds, the
## Controls page, joining from the lobby), and the rest of the game never knows.
##
## With a Nunchuk (the layout this is made for; tilt the remote to look around: tilt_axis):
##   stick move   A jump   B ground pound in the air, crouch / crawl on the ground (no roll)   C run   Z crouch / roll / air roll   1 and Home spin   2 run (the second
##   speed-up button for the right thumb)   Plus pause   Minus storage
##   D-pad: left / right previous / next (level, fast travel), up stack signal, down grab / throw
## Without one, held sideways (NES style), the D-pad is the stick and:
##   2 jump   1 run   A spin   B grab / throw   Plus pause   Minus storage   Home spin
## They are the same emulated buttons, so the same binds work for both.
## (Controls page names are the Nunchuk layout's.)

const PORT := 47200   # (a test run can use another: --wii-port=N, when the game itself is open)
const BASE := 600
const MAX := 8
const STALE_MSEC := 1500   # the helper sends often: quiet for this long and it's gone
const STICK_RANGE := 90.0  # a Nunchuk stick reads about 128 +/- 95

# the Wii Remote's own buttons, as the helper sends them
const LEFT := 1
const RIGHT := 2
const DOWN := 4
const UP := 8
const PLUS := 16
const TWO := 256
const ONE := 512
const B_BTN := 1024
const A_BTN := 2048
const MINUS := 4096
const HOME := 32768

const NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "1", JOY_BUTTON_Y: "2", JOY_BUTTON_LEFT_SHOULDER: "C",
	JOY_BUTTON_RIGHT_SHOULDER: "Z", JOY_BUTTON_START: "Plus", JOY_BUTTON_BACK: "Minus", JOY_BUTTON_GUIDE: "Home",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down", JOY_BUTTON_DPAD_LEFT: "D-pad left",
	JOY_BUTTON_DPAD_RIGHT: "D-pad right"}

static var _udp: PacketPeerUDP
static var _tried := false
static var _state: Dictionary = {}   # remote number -> {ext, buttons, sx, sy, nbtn, battery, seen}
static var _helper_started := false
static var test_port := 0   # (tests: their own port, so they run with the game open)


static func port() -> int:
	if test_port > 0:
		return test_port
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wii-port="):
			return int(a.get_slice("=", 1))
	return PORT


static func is_virtual(device: int) -> bool:
	return device >= BASE and device < BASE + MAX


## Is this pad the one Windows shows for a real Wii Remote? It has no buttons or stick to read (its
## reports are the remote's own format), so it's no use to anyone while the helper has that remote.
static func is_raw_remote(pad_name: String, info: Dictionary) -> bool:
	var raw := str(info.get("raw_name", ""))
	if pad_name.contains("RVL-CNT") or raw.contains("RVL-CNT"):
		return true
	return int(info.get("vendor_id", "0")) == 0x057e and [0x0306, 0x0330].has(int(info.get("product_id", "0")))


## Is the socket up? (It isn't if another copy of the game has the port.) The browser build reads the
## remotes itself (WiiWeb).
static func listening() -> bool:
	if WiiWeb.active():
		return true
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
	if WiiWeb.active():
		WiiWeb.read_into(_state)  # (the browser build: WebHID, read once a frame)
		return
	_open()
	if _udp == null:
		return
	while _udp.get_available_packet_count() > 0:
		var p := _udp.get_packet()
		if p.size() < 17 or p[0] != 0x57 or p[1] != 0x4D or p[2] != 0x31:  # "WM1"
			continue
		var n := int(p[3])
		if n >= MAX:
			continue
		if p[4] == 255:
			_state.erase(n)
			continue
		var was: Dictionary = _state.get(n, {})
		_state[n] = {ext = int(p[4]), buttons = int(p[5]) | (int(p[6]) << 8), sx = int(p[7]), sy = int(p[8]),
			nbtn = int(p[9]), battery = int(p[16]), seen = Time.get_ticks_msec()}
		take_accel(_state[n], was, int(p[10]), int(p[11]), int(p[12]))


## The emulated pads that are there right now.
static func present() -> Array[int]:
	pump()
	var out: Array[int] = []
	var now := Time.get_ticks_msec()
	for n: int in _state:
		if now - int(_state[n].seen) < STALE_MSEC:
			out.append(BASE + n)
	out.sort()
	return out


static func name_of(device: int) -> String:
	var s: Dictionary = _state.get(device - BASE, {})
	return "Wii Remote %d%s" % [device - BASE + 1, " + Nunchuk" if int(s.get("ext", 0)) == 1 else " (sideways)"]


static func bind_label(b: int) -> String:
	return NAMES.get(b, "Button %d" % b)


static func _has(s: Dictionary, bit: int) -> bool:
	return int(s.buttons) & bit != 0


## The emulated pad button `b` (an Xbox position: see NAMES for what it is on a Wii Remote).
static func button(device: int, b: int) -> bool:
	pump()
	var s: Dictionary = _state.get(device - BASE, {})
	if s.is_empty():
		return false
	var nunchuk := int(s.ext) == 1
	match b:
		JOY_BUTTON_START: return _has(s, PLUS)
		JOY_BUTTON_BACK: return _has(s, MINUS)
		JOY_BUTTON_GUIDE: return _has(s, HOME)
	if nunchuk:
		match b:
			JOY_BUTTON_A: return _has(s, A_BTN)
			JOY_BUTTON_B: return _has(s, B_BTN)
			JOY_BUTTON_X: return _has(s, ONE)
			JOY_BUTTON_Y: return _has(s, TWO)
			JOY_BUTTON_LEFT_SHOULDER: return int(s.nbtn) & 1 != 0
			JOY_BUTTON_RIGHT_SHOULDER: return int(s.nbtn) & 2 != 0
			JOY_BUTTON_DPAD_UP: return _has(s, UP)
			JOY_BUTTON_DPAD_DOWN: return _has(s, DOWN)
			JOY_BUTTON_DPAD_LEFT: return _has(s, LEFT)
			JOY_BUTTON_DPAD_RIGHT: return _has(s, RIGHT)
		return false
	match b:  # no Nunchuk: held sideways, the face buttons take the same jobs
		JOY_BUTTON_A: return _has(s, TWO)
		JOY_BUTTON_X: return _has(s, A_BTN)
		JOY_BUTTON_LEFT_SHOULDER: return _has(s, ONE)
		JOY_BUTTON_DPAD_DOWN: return _has(s, B_BTN) and not InputHub.in_menu(device)  # (grab / throw: the D-pad is the stick here)
		JOY_BUTTON_B: return _has(s, B_BTN) and InputHub.in_menu(device)  # (in menus it's Back, as with a Nunchuk)
	return false


## The remote's accelerometer (raw, 128 is no force, about ACCEL_G more is 1 g), smoothed over the last few
## reports so a button press or a hop doesn't jerk the camera. `was` is the remote's last state.
static func take_accel(s: Dictionary, was: Dictionary, ax: int, ay: int, az: int) -> void:
	var now := Vector3(ax - 128, ay - 128, az - 128) / ACCEL_G
	var before: Variant = was.get("acc")
	s.acc = now if before == null else (before as Vector3).lerp(now, ACCEL_SMOOTH)


const ACCEL_G := 26.0          # (a Wii Remote's 1 g is about this many counts from 128)
const ACCEL_SMOOTH := 0.25     # (each report moves the smoothed reading this much of the way)
const TILT_DEAD := deg_to_rad(14.0)   # tilt look: held about level does nothing...
const TILT_FULL := deg_to_rad(42.0)   # ...and this far over turns the camera at full speed


## Tilt look (the "wii_tilt" setting), as the right stick: with a Nunchuk, twist the remote (roll) to turn
## and tip its nose up / down to look up / down; held sideways, steer it like a wheel to turn (no up / down:
## tipping it is too easy by accident there). No sensor bar needed - it's the accelerometer, so it knows
## which way is down but not where it points: the camera turns while you hold it over, like a stick.
static func tilt_axis(s: Dictionary, a: int) -> float:
	if not bool(Session.settings.get("wii_tilt", true)) or not s.has("acc"):
		return 0.0
	var g: Vector3 = s.acc
	if g.length() < 0.6 or g.length() > 1.5:
		return 0.0  # (being swung or shaken, not held: no reading of which way is down)
	var angle := 0.0
	if int(s.ext) == 1:
		if a == JOY_AXIS_RIGHT_X:
			angle = atan2(g.x, g.z)    # (+x is the remote's left: twisted right, its left side comes up)
		else:
			angle = -atan2(g.y, g.z)   # (nose up: +y comes up; the stick's up is negative)
	elif a == JOY_AXIS_RIGHT_X:
		angle = atan2(g.y, g.z)        # (sideways, nose to the left: steering right lifts the nose)
	var mag := absf(angle)
	if mag <= TILT_DEAD:
		return 0.0
	return signf(angle) * minf((mag - TILT_DEAD) / (TILT_FULL - TILT_DEAD), 1.0)


## The emulated stick: the Nunchuk's, or (sideways, no Nunchuk) the D-pad turned a quarter. The right stick
## is tilt look (tilt_axis).
static func axis(device: int, a: int) -> float:
	pump()
	var s: Dictionary = _state.get(device - BASE, {})
	if not s.is_empty() and (a == JOY_AXIS_RIGHT_X or a == JOY_AXIS_RIGHT_Y):
		return tilt_axis(s, a)
	if s.is_empty() or (a != JOY_AXIS_LEFT_X and a != JOY_AXIS_LEFT_Y):
		return 0.0
	if int(s.ext) == 1:
		var raw := int(s.sx) if a == JOY_AXIS_LEFT_X else int(s.sy)
		var v := clampf(float(raw - 128) / STICK_RANGE, -1.0, 1.0)
		return v if a == JOY_AXIS_LEFT_X else -v  # (up is negative)
	if a == JOY_AXIS_LEFT_X:
		return float(int(_has(s, DOWN)) - int(_has(s, UP)))  # the top of the remote points left
	return float(int(_has(s, LEFT)) - int(_has(s, RIGHT)))


## Where wiimote_pair.exe is (beside the game's exe, or in the source tree), or "".
static func pair_tool_path() -> String:
	if OS.get_name() != "Windows":
		return ""
	for path in [OS.get_executable_path().get_base_dir().path_join("wiimote_pair.exe"),
			ProjectSettings.globalize_path("res://tools/wiimote_helper/bin/wiimote_pair.exe")]:
		if FileAccess.file_exists(path):
			return path
	return ""


## Starts the helper (once), if it's here: beside the game's exe, or in the source tree.
static func start_helper() -> void:
	if _helper_started or OS.get_name() != "Windows" or DisplayServer.get_name() == "headless":
		return
	_helper_started = true
	for path in [OS.get_executable_path().get_base_dir().path_join("wiimote_helper.exe"),
			ProjectSettings.globalize_path("res://tools/wiimote_helper/bin/wiimote_helper.exe")]:
		if FileAccess.file_exists(path):
			OS.create_process(path, ["--parent", str(OS.get_process_id())])
			return
