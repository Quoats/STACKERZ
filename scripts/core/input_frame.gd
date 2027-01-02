class_name InputFrame extends RefCounted

## One player's input for one simulation tick.
## Deliberately tiny (int8 stick + bitmask) so it can be sent over the network
## unchanged later: the simulation only ever reads InputFrames, never devices.

const JUMP := 1
const RUN := 2
const GRAB := 4
const CROUCH := 8
const SPIN := 16
const PAUSE := 32
const BACK := 64
const PREV := 128   # LB / Q
const NEXT := 256   # RB / E
const OFFLINE := 512  # online only: this slot's pad is unplugged or its machine left
const DOWN := 1024    # stick / D-pad / S / Down held down: crouches, crawls and slides like CROUCH, but
                      # never rolls (LT / C / Numpad 5 roll), so down while sprinting slides, never rolls
const POUND := 2048    # RT: ground pound in mid-air (down works too)
const JUMP_RETRIGGER := 4096  # wire marker: a different bound jump key was pressed while jump was held
const STORAGE := 8192  # open the world-map power-up storage
const SIG_ATTACK := 16384  # bot signals (BotBrain.signal_from): go for the enemies...
const SIG_STACK := 32768   # ...climb on me...
const SIG_THROW := 65536   # ...pick me up and throw me
## A bot's own moves, as its input (BotBrain.act): every machine makes them on the same tick, online
## where only the host thinks for the bots. move_x carries who they're about (a slot, as slot / 127),
## or for BOT_AIM the way to face (an angle, as angle / PI).
const BOT_WARP := 131072   # warp to them (left behind, or stuck)
const BOT_CLIMB := 262144  # climb up on top of them (the map)
const BOT_AIM := 524288    # face that way first (the map's throws go the way you face)
const BOT_MOVES := BOT_WARP | BOT_CLIMB | BOT_AIM
const BOT_SAYS := BOT_WARP | BOT_CLIMB  # the two at once: a bubble over its head (BotPal.SAYS, move_x says which)
const WIRE_MASK := 0xFFFFF  # (everything, the bot signals and moves too: online, bots answer anyone's signals)
## The power-up wheel's pick (WheelInput), in the wire's top four held bits: 0 none, else the stored power-up's
## index + 1. Sent once, on the tick the wheel's let go, so every machine swaps on the same tick (Session.swap_stored).
const SWAP_SHIFT := 20
const SWAP_BITS := 0xF << SWAP_SHIFT
const SIZE := 6  # bytes on the wire: x s8, y s8, held u24, yaw u8
const YAW_STEPS := 256.0

var move_x := 0.0
var move_y := 0.0
var held := 0
var pressed := 0
var jump_retrigger := false
var swap := 0  # the wheel's pick this tick: stored power-up index + 1 (0: none)
## Which way round this player's camera is (radians), for the 3D map: the stick moves them that way
## round. Online each machine has its own camera, so it travels with the input (YAW_STEPS steps).
var yaw := 0.0


func is_held(button: int) -> bool:
	return held & button != 0


func just(button: int) -> bool:
	return pressed & button != 0


## A keyboard player's frame for a menu: playing, W / Up also jumps (tap-to-jump), but in a menu Up
## only moves - choosing is Space - so a jump that came with Up pressed is taken out. (A pad: as is.)
static func menu_only(f: InputFrame, keyboard: bool) -> InputFrame:
	if not keyboard or not f.just(JUMP) or f.move_y > -0.5:
		return f
	var g := InputFrame.new()
	g.move_x = f.move_x
	g.move_y = f.move_y
	g.held = f.held & ~JUMP
	g.pressed = f.pressed & ~JUMP
	g.yaw = f.yaw
	return g


## Build the next frame from raw device state and the previous held mask.
static func make(prev_held: int, x: float, y: float, buttons: int, p_yaw := 0.0) -> InputFrame:
	var f := InputFrame.new()
	f.yaw = quantize_yaw(p_yaw)
	# Quantise like the wire format so local and remote players simulate identically.
	f.move_x = roundf(clampf(x, -1.0, 1.0) * 127.0) / 127.0
	f.move_y = roundf(clampf(y, -1.0, 1.0) * 127.0) / 127.0
	f.jump_retrigger = buttons & JUMP_RETRIGGER != 0
	f.swap = (buttons & SWAP_BITS) >> SWAP_SHIFT
	f.held = buttons & ~(JUMP_RETRIGGER | SWAP_BITS)
	f.pressed = f.held & ~prev_held
	if f.jump_retrigger:
		f.pressed |= JUMP
	return f


## The camera's turn as it goes over the wire (so every machine moves the player alike).
static func quantize_yaw(a: float) -> float:
	if a == 0.0:
		return 0.0
	return yaw_of(yaw_byte(a))


static func yaw_byte(a: float) -> int:
	return posmod(roundi(a / TAU * YAW_STEPS), int(YAW_STEPS))


static func yaw_of(byte: int) -> float:
	return wrapf(byte * TAU / YAW_STEPS, -PI, PI)


func encode() -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(SIZE)
	var h := (held & WIRE_MASK) | (JUMP_RETRIGGER if jump_retrigger else 0) | ((swap << SWAP_SHIFT) & SWAP_BITS)
	b.encode_s8(0, int(move_x * 127.0))
	b.encode_s8(1, int(move_y * 127.0))
	b.encode_u16(2, h & 0xFFFF)
	b[4] = (h >> 16) & 0xFF
	b[5] = yaw_byte(yaw)
	return b


## The raw values of an encoded frame: Vector4(x, y, held, yaw).
static func unpack(b: PackedByteArray) -> Vector4:
	return Vector4(b.decode_s8(0) / 127.0, b.decode_s8(1) / 127.0, b.decode_u16(2) | (b[4] << 16), yaw_of(b[5]))


static func decode(prev_held: int, b: PackedByteArray) -> InputFrame:
	var v := unpack(b)
	return make(prev_held, v.x, v.y, int(v.z), v.w)


static func empty() -> InputFrame:
	return InputFrame.new()
