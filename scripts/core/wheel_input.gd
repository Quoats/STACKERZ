class_name WheelInput extends RefCounted

## The radial wheels, as a device reads (InputHub.read). In play, holding a wheel's button opens it on this
## machine (PowerWheel draws it); either stick (or the mouse, or a finger dragged off the touch button) aims at
## a slice, and letting go sends the pick once, as input, so every machine acts on it on the same tick:
##   "power" (Storage): your stored power-ups - the pick swaps with the one you hold (Session.swap_stored).
##       A quick tap still presses Storage, on the let-go, for one tick: the inventory opens as it always did.
##   "bots" (its own button): the bot commands - attack, stack and throw press their signal (SIG_ATTACK...) for one tick,
##       exactly as their own keys do (those still work too); the rest go as InputFrame.COMMAND.
##   "dance" (its own button): a dance, done by hand (Player.start_dance, MapPlayer.start_dance).
## The power-up and dance picks ride in the frame's wheel value (InputFrame.SWAP_BITS): 1-8 a storage slot,
## DANCE_BASE + i a dance.
##
## While a wheel's open the player stands still (the stick aims) and doesn't jump (W aims up on a
## keyboard); everything else they press still goes through, and the game never stops.

const HOLD_MS := 220       # Storage held this long: the wheel; let go sooner: a tap. (Real time, not ticks: a tap's
                           # a person's, and ticks can bunch up - a slow phone catching up, a keyboard bridge's late let-go.)
const OTHER_MS := 120      # the other wheels have no tap to tell apart: they open sooner
const AIM_MIN := 0.5       # the stick pushed this far points at a slice (back to the middle keeps it)
const STILL := InputFrame.JUMP | InputFrame.JUMP_RETRIGGER | InputFrame.DOWN  # (held back while it's open)
const KINDS: Array[String] = ["power", "bots", "dance"]
const ACTIONS := {"bots": "bot_wheel", "dance": "dance_wheel"}  # (power: "power_wheel" where bound, else the Storage bit)

## The bot commands, slice by slice: what each is (BotBrain.take_command), its name and its picture
## (PassHints.signal_texture). The first three have keys of their own too, and go out as those do.
const BOT_KINDS: Array[String] = ["attack", "here", "wait", "stack", "stack_all", "throw", "coins", "lead", "copy", "dance"]
const BOT_NAMES: Array[String] = ["Attack!", "Come here", "Wait here", "One more on the stack", "Everyone stack! / hop off", "Throw me",
	"Fetch coins for me", "Lead the way", "Copy me", "Dance party"]
const BOT_BITS := {"attack": InputFrame.SIG_ATTACK, "stack": InputFrame.SIG_STACK, "throw": InputFrame.SIG_THROW}
## The dances: the figures' own (RigModel anims) and the idle dances' moves (Player._idle_dance).
const DANCES: Array[String] = ["dance_cheer", "dance_disco", "dance_shuffle", "dance_jacks", "bounce", "sway", "spin"]
const DANCE_NAMES: Array[String] = ["Cheer", "Disco", "Shuffle", "Jacks", "Bounce", "Sway", "Spin"]
const DANCE_BASE := 9      # the wheel value of DANCES[0] (1-8 are the storage slots)

## Off where a power-up swap would be wrong (a minigame's own gear): Storage is just Storage then. The host sets it.
static var on := true
static var _st := {}     # device -> {kind, phase: "down" / "open", from: msec, aim: Vector2, n, sel}
static var _wait := {}   # device -> {kind: true}: held when it couldn't open (a menu): let go before it counts
## device -> {kind, sel, n, frame}: the last wheel let go here (PowerWheel shows the pick as it closes).
static var last_pick := {}


static func filter(device: int, v: Vector3) -> Vector3:
	var b := int(v.z)
	# (a device with a power-up wheel key of its own (a keyboard's V) opens it there, and Storage is just Storage)
	var own := not Bindings.get_binds(device, "power_wheel").is_empty()
	var down := {"power": InputHub.action_held(device, "power_wheel") if own else b & InputFrame.STORAGE != 0}
	for k: String in ACTIONS:
		down[k] = InputHub.action_held(device, ACTIONS[k])
	var waits: Dictionary = _wait.get(device, {})
	for k: String in waits.keys():
		if not down[k]:
			waits.erase(k)
	var s: Dictionary = _st.get(device, {})
	if InputHub.in_menu(device):
		# (a menu has Storage as it is; a hold that runs on out of one must be let go before it counts)
		_st.erase(device)
		for k: String in KINDS:
			if down[k]:
				waits[k] = true
		_wait[device] = waits
		return v
	_wait[device] = waits
	if waits.has("power") and not own:
		b &= ~InputFrame.STORAGE
	if s.is_empty():
		for k: String in KINDS:
			if down[k] and not waits.has(k) and (k != "power" or on):
				s = {"kind": k, "phase": "down", "from": Time.get_ticks_msec(), "aim": Vector2.ZERO, "sel": -1,
					"n": BOT_KINDS.size() if k == "bots" else (DANCES.size() if k == "dance" else 0)}
				_st[device] = s
				break
		if s.is_empty():
			return Vector3(v.x, v.y, b)
	var kind := str(s.kind)
	var storage_hold := kind == "power" and not own
	if storage_hold:
		b &= ~InputFrame.STORAGE
	if down[kind]:
		if str(s.phase) == "down" and Time.get_ticks_msec() - int(s.from) >= (HOLD_MS if storage_hold else OTHER_MS):
			s.phase = "open"
		if str(s.phase) != "open":
			return Vector3(v.x, v.y, b)
		_aim(s, Vector2(v.x, v.y), _right_stick(device))
		_pick(s)
		return Vector3(0.0, 0.0, b & ~STILL)
	_st.erase(device)
	if str(s.phase) == "down":
		return Vector3(v.x, v.y, b | InputFrame.STORAGE if storage_hold else b)  # (a tap: Storage, for this one tick)
	_pick(s)
	var sel := int(s.sel)
	last_pick[device] = {"kind": kind, "sel": sel, "n": int(s.n), "frame": Engine.get_physics_frames()}
	if sel >= 0:
		match kind:
			"power": b |= (sel + 1) << InputFrame.SWAP_SHIFT
			"dance": b |= (DANCE_BASE + sel) << InputFrame.SWAP_SHIFT
			"bots": b |= int(BOT_BITS.get(BOT_KINDS[sel], InputFrame.COMMAND | ((sel + 1) << InputFrame.SWAP_SHIFT)))
	return Vector3(0.0, 0.0, b & ~STILL)  # (the stick was aiming, not walking)


## Aims `s` with either stick: both pushed, the one pushed last (so you can run with one and pick with the other).
static func _aim(s: Dictionary, left: Vector2, right: Vector2) -> void:
	var l := left.length() >= AIM_MIN
	var r := right.length() >= AIM_MIN
	if l and r:
		if not bool(s.get("r", false)):
			s.right = true
		elif not bool(s.get("l", false)):
			s.right = false
	elif l or r:
		s.right = r
	s.l = l
	s.r = r
	if l or r:
		s.aim = right if bool(s.right) else left


## A pad's right stick. (Not a touch screen's, which is a finger turning the camera, nor a Wii Remote's, which is its tilt.)
static func _right_stick(device: int) -> Vector2:
	if Bindings.is_keyboard(device) or device == TouchPad.DEVICE or WiimoteBridge.is_virtual(device):
		return Vector2.ZERO
	return InputHub.shaped(InputHub.raw_stick(device, true), InputHub.deadzone(true, false))


static func _pick(s: Dictionary) -> void:
	var aim: Vector2 = s.aim
	var n := int(s.n)
	s.sel = slice_at(aim, n) if aim != Vector2.ZERO and n > 0 else -1


## Which of `n` slices `aim` points at: slice 0 straight up, then round clockwise.
static func slice_at(aim: Vector2, n: int) -> int:
	if n <= 0:
		return -1
	var a := atan2(aim.x, -aim.y)
	return posmod(roundi(a / (TAU / n)), n)


## The wheel `device` has open ("power", "bots", "dance"; "" none).
static func open_kind(device: int) -> String:
	var s: Dictionary = _st.get(device, {})
	return str(s.kind) if str(s.get("phase", "")) == "open" else ""


## Is `device`'s wheel open (held long enough)?
static func is_open(device: int) -> bool:
	return open_kind(device) != ""


## The slice `device` is pointing at (-1: none yet).
static func selected(device: int) -> int:
	return int(_st.get(device, {}).get("sel", -1)) if is_open(device) else -1


## How many slices `device`'s power-up wheel has (its player's stored power-ups): PowerWheel says, every frame.
static func set_count(device: int, n: int) -> void:
	var s: Dictionary = _st.get(device, {})
	if not s.is_empty() and str(s.kind) == "power" and int(s.get("n", -1)) != n:
		s.n = n
		_pick(s)


## Aim `device`'s open wheel this way (the mouse from the wheel's middle, a finger from where it pressed).
static func set_aim(device: int, aim: Vector2) -> void:
	var s: Dictionary = _st.get(device, {})
	if str(s.get("phase", "")) == "open":
		s.aim = aim
		_pick(s)


## Forget every wheel (a new scene, tests).
static func reset() -> void:
	_st.clear()
	_wait.clear()
	last_pick.clear()
	on = true
