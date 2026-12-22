class_name Lockstep extends RefCounted

## Delay-based lockstep for one online round (one stage).
## Each machine samples its own players `delay` ticks ahead and sends those
## InputFrames to the host, which relays them to everyone else. The World only
## steps tick t once it holds the frame of every slot for t, so every machine
## simulates identical inputs in identical order. Ticks 1..delay are empty on
## all machines, which lets everyone start at once without a handshake.
## The host picks each round's delay from the ping (Net.pick_delay): MIN_DELAY on
## a LAN, more over the internet, so frames arrive before they're due.
##
## Wire format of one bundle: [slot u8][InputFrame.encode(), InputFrame.SIZE bytes] per slot.

signal desync(tick: int, peer: int, mine: int, theirs: int, state: PackedFloat64Array)

const MIN_DELAY := 3            # 50 ms: a LAN
const MAX_DELAY := 15           # 250 ms: the slowest internet link we wait for without stalling
const HASH_EVERY := 30       # ticks between state hash checks
const KEEP_HASHES := 8       # hash checks remembered for late reports

var round_id := 0
var slot_count := 0
var local_devices: Dictionary = {}   # slot -> device, players on this machine
var delay := MIN_DELAY               # input delay in ticks, the same on every machine (ticks 1..delay are empty)
## How far ahead this machine makes its frames now. It starts at `delay`, and Net moves it a tick at a
## time from what the others see (Net._margin_hint): down while this machine's frames reach everyone
## with time to spare, up as soon as anyone has to wait for them. So each player's input delay follows
## their own connection, not the slowest one in the room. (It's only when frames are sent: every machine
## still simulates the same frames in the same order.)
var lead := MIN_DELAY
var lead_cap := MAX_DELAY            # (the host too: its corrections say which tick they're for, Net.correction_point)
const LEAD_MIN := 2
const MARGIN_EVERY := 60             # ticks between the reports of how early everyone's frames came
var report_margins := Callable()     # func(margins: Dictionary): slot -> the fewest ticks early its frames came
var made := MIN_DELAY                # last tick this machine has produced frames for
var send_frames := Callable()        # func(tick: int, bundle: PackedByteArray)
var send_hash := Callable()          # func(tick: int, hash: int)
var read_device := Callable()        # func(device: int, tick: int) -> Vector3(x, y, held)
var read_yaw := Callable()           # func(device: int) -> float: this machine's camera turn for it (the 3D map)
var muted: Dictionary = {}           # device -> true: sends nothing (its player's on a page only this machine shows: Controls)
var hashes_checked := 0              # hash comparisons made (all equal unless desync fired)
var stalls := 0                      # frames the World spent waiting for a remote frame (after the start)
var waits := 0                       # separate waits (a run of stalled frames counts once)
var longest := 0                     # the longest wait, in frames
var start_wait := 0                  # frames spent behind the loading screen for everyone to load
## Online every machine loads the round, then the host says go once everyone has (Net.round_loaded):
## nobody plays (or waits, frozen) while someone else is still loading. True unless Net says otherwise.
var started := true
var _streak := 0

var _frames: Dictionary = {}         # tick -> {slot: PackedByteArray(4)}
var _last: Dictionary = {}           # slot -> newest tick received
var _gone: Dictionary = {}           # slot -> first OFFLINE tick (host: machine left)
var _suppress: Dictionary = {}       # device -> buttons held since the round began
var _own: Dictionary = {}            # tick -> our state hash
var _dumps: Dictionary = {}          # tick -> state values behind that hash
var _theirs: Dictionary = {}         # tick -> {peer: hash} that arrived before ours
var _strike: Dictionary = {}         # peer -> true: its last hash check didn't match (one miss is let go, see _compare)
var _added: Dictionary = {}          # slot -> the first tick it plays: players who dropped in mid-round (Net.roster_event)
var _sim := 0                        # the tick simulated last (produce())
var _done := 0                       # ...and the last one stepped through (simulated())
const TOO_FAR := 1800                # ticks ahead (30 s) past which another machine's word isn't kept
var _margin: Dictionary = {}         # slot -> the fewest ticks early its frames have come since the last report


func _init(p_round: int, p_slots: int, p_local: Dictionary, p_delay := MIN_DELAY) -> void:
	round_id = p_round
	slot_count = p_slots
	local_devices = p_local
	delay = clampi(p_delay, MIN_DELAY, MAX_DELAY)
	made = delay
	lead = delay


## Every frame, before deciding whether to step: make this machine's frames
## for every tick up to sim_tick + delay that it hasn't made yet.
func produce(sim_tick: int) -> void:
	_sim = sim_tick
	while made < sim_tick + lead:
		made += 1
		var bundle := PackedByteArray()
		for slot in local_devices:
			bundle.append(slot)
			bundle.append_array(_sample(local_devices[slot], made).encode())
		for slot in _gone:
			if made >= _gone[slot]:
				bundle.append(slot)
				bundle.append_array(_offline_frame())
		if bundle.is_empty():
			continue
		receive(made, bundle)
		send_frames.call(made, bundle)


func _sample(device: int, tick: int) -> InputFrame:
	var raw: Vector3 = Vector3.ZERO if muted.has(device) else read_device.call(device, tick)
	var held := int(raw.z)
	var jump_retrigger := held & InputFrame.JUMP_RETRIGGER != 0
	held &= ~InputFrame.JUMP_RETRIGGER
	# Buttons still held from the lobby (the Start that began the round) count
	# only once released, like InputHub.prime() does for local play.
	var hold: int = _suppress.get(device, held & ~(InputFrame.OFFLINE | InputFrame.SWAP_BITS))  # (a wheel pick is never held)
	hold &= held
	_suppress[device] = hold
	var buttons := held & ~hold
	if jump_retrigger and buttons & InputFrame.JUMP != 0:
		buttons |= InputFrame.JUMP_RETRIGGER
	var turn: float = read_yaw.call(device) if read_yaw.is_valid() else 0.0
	return InputFrame.make(0, raw.x, raw.y, buttons, turn)


static func _offline_frame() -> PackedByteArray:
	var f := InputFrame.new()
	f.held = InputFrame.OFFLINE
	return f.encode()


func receive(tick: int, bundle: PackedByteArray) -> void:
	if tick < 0 or tick > maxi(_sim, _done) + TOO_FAR:
		return  # (nobody can be that far ahead: they'd be waiting for us)
	if not _frames.has(tick):
		_frames[tick] = {}
	var at: Dictionary = _frames[tick]
	for i in range(0, bundle.size() - InputFrame.SIZE, InputFrame.SIZE + 1):
		var slot := bundle[i]
		at[slot] = bundle.slice(i + 1, i + 1 + InputFrame.SIZE)
		if not local_devices.has(slot) and _sim > delay:  # (how early it came: 0 is just in time, below is late)
			_margin[slot] = mini(int(_margin.get(slot, 1 << 20)), tick - _sim - 1)
		_last[slot] = maxi(_last.get(slot, delay), tick)


func has_tick(tick: int) -> bool:
	if not started:
		return false
	if tick <= delay:
		return true
	if not _frames.has(tick):
		return false
	var at: Dictionary = _frames[tick]
	if at.size() < slot_count:
		return false
	for s in slot_count:
		if not at.has(s):
			return false
	for s in _added:
		if tick >= _added[s] and not at.has(s):
			return false
	return true


## The World couldn't step this frame: count it (and owe the tick, to catch up on).
func stalled() -> void:
	if not started:
		start_wait += 1
		return
	stalls += 1
	_streak += 1
	if _streak == 1:
		waits += 1
	if _streak == 60:  # (a second without a tick: whose frames haven't come, in the log)
		var have: Array = _last.keys().map(func(s: int) -> String: return "%d:%d" % [s, int(_last[s])])
		print("Net: round %d waiting a second at tick %d for slots %s (newest frames by slot %s, made %d)" % [round_id, _sim + 1,
			waiting_on(_sim + 1), ", ".join(have), made])
	longest = maxi(longest, _streak)


## The World stepped a tick: the wait (if any) is over. (No catching up with two ticks in a frame: the
## physics engine moves the platforms once a frame, so a second tick would move them out of step.)
func ran() -> void:
	_streak = 0


## How many ticks past `tick` this machine could run right now: every slot's frame is here for each
## (capped at `most`). Net.pace() keeps it near a target - a machine that has little in hand is ahead
## of someone and eases off, one with a lot is behind and catches up - instead of freezing a frame.
## (Only the other machines' frames count: this one makes its own as it goes.)
func depth(tick: int, most := 24) -> int:
	if not started:
		return 0
	var k := 0
	while k < most:
		var t := tick + k + 1
		if t > delay:
			var at: Dictionary = _frames.get(t, {})
			var ok := true
			for s in slot_total():
				if not local_devices.has(s) and not at.has(s) and (s < slot_count or t >= int(_added.get(s, 1 << 30))):
					ok = false
					break
			if not ok:
				break
		k += 1
	return k


## The last tick simulated here.
func simulated_last() -> int:
	return _sim


## Some slot is played on another machine (alone, nobody is waited for).
func has_remote() -> bool:
	return local_devices.size() < slot_total()


## The slots whose frame for `tick` hasn't come yet (who everyone is waiting on).
func waiting_on(tick: int) -> Array[int]:
	var have: Dictionary = _frames.get(tick, {})
	var out: Array[int] = []
	for s in slot_count:
		if not have.has(s):
			out.append(s)
	for s in _added:
		if tick >= _added[s] and not have.has(s):
			out.append(s)
	return out


## How many slots there are, counting the ones that dropped in: the next new one's number.
func slot_total() -> int:
	return slot_count + _added.size()


## A player dropping in mid-round, from tick `from` on every machine. On the machine they play on
## (`device` >= 0) their frames start there: any ticks already made get a still frame, sent at once.
func add_slot(slot: int, from: int, device := -1) -> void:
	if slot < slot_count or _added.has(slot):
		return
	_added[slot] = from
	if device < 0:
		return
	local_devices[slot] = device
	_suppress.erase(device)  # (the press that joined them counts only once let go)
	for t in range(from, made + 1):
		var bundle := PackedByteArray([slot])
		bundle.append_array(InputFrame.new().encode())
		receive(t, bundle)
		send_frames.call(t, bundle)


## World.input_provider: Vector3(move_x, move_y, held) exactly as it went over the wire.
func input_for(slot: int, tick: int) -> Vector3:
	if tick <= delay:
		return Vector3.ZERO
	var v := InputFrame.unpack(_frames[tick][slot])
	return Vector3(v.x, v.y, v.z)


## The camera turn that came with that frame (the 3D map moves the player that way round).
func yaw_for(slot: int, tick: int) -> float:
	if tick <= delay:
		return 0.0
	return InputFrame.unpack(_frames[tick][slot]).w


## Slots whose bundle (a machine's players) are all in it. For the host to validate.
func slots_in(bundle: PackedByteArray) -> Array[int]:
	var out: Array[int] = []
	for i in range(0, bundle.size() - InputFrame.SIZE, InputFrame.SIZE + 1):
		out.append(bundle[i])
	return out


## Host only: a machine left. Its slots get OFFLINE frames from the first tick it
## never sent, so every remaining machine marks them missing on the same tick.
## Frames it did send were already relayed ahead of these on the same ordered channel.
func drop(slots: Array[int]) -> void:
	if slots.is_empty():
		return
	# (the first tick any of them is missing, found by looking: never taken from the newest one they claimed to send, or
	# a machine that sent one frame from far ahead and left would leave everyone waiting for the ones in between)
	var from := -1
	for s in slots:
		var t := maxi(maxi(_sim, _done), delay) + 1
		if _added.has(s):
			t = maxi(t, int(_added[s]))
		while _frames.has(t) and (_frames[t] as Dictionary).has(s):
			t += 1
		from = t if from < 0 else mini(from, t)
	for s in slots:
		_gone[s] = from
	for t in range(from, made + 1):
		var bundle := PackedByteArray()
		for s in slots:
			bundle.append(s)
			bundle.append_array(_offline_frame())
		receive(t, bundle)
		send_frames.call(t, bundle)


## After the World stepped `tick`: free its frames and, every HASH_EVERY ticks,
## record and send the state hash.
func simulated(tick: int, values: Callable) -> void:
	_frames.erase(tick)
	_done = tick
	if tick % MARGIN_EVERY == 0 and tick > MARGIN_EVERY * 2 and report_margins.is_valid() and not _margin.is_empty():
		report_margins.call(_margin)
		_margin = {}
	if tick % HASH_EVERY != 0:
		return
	var state: PackedFloat64Array = values.call()
	var h := hash(coarse(state))
	_own[tick] = h
	_dumps[tick] = state
	_own.erase(tick - HASH_EVERY * KEEP_HASHES)
	_dumps.erase(tick - HASH_EVERY * KEEP_HASHES)
	send_hash.call(tick, h)
	var early: Dictionary = _theirs.get(tick, {})
	for peer in early:
		_compare(tick, peer, early[peer])
	_theirs.erase(tick)


## The state as the hash sees it: every value to 1/16 (of a pixel, a second...). The browser build and
## the download can round a body one 1/256 px step apart, and the host's corrections even that out a few
## ticks later; a check in between called it a desync (both players a step apart mid ground pound, 3-1).
## A real desync grows past this at once, so it's still caught.
static func coarse(state: PackedFloat64Array) -> PackedFloat64Array:
	var out := state.duplicate()
	for i in out.size():
		out[i] = roundf(out[i] * 16.0)
	return out


## Another machine's hash for `tick` (it may be a few ticks ahead of or behind us).
func remote_hash(peer: int, tick: int, h: int) -> void:
	if _own.has(tick):
		_compare(tick, peer, h)
	elif tick > _newest_own() and tick <= maxi(_sim, _done) + TOO_FAR:
		if not _theirs.has(tick):
			_theirs[tick] = {}
		_theirs[tick][peer] = h


func _newest_own() -> int:
	var n := 0
	for t in _own:
		n = maxi(n, t)
	return n


## One mismatch is let go: a body one rounding step apart (the browser build and the download can
## round a physics contact differently) is put right by the host's next correction (Net.correction_for),
## before the next check. A difference still there at the next check is a real desync.
func _compare(tick: int, peer: int, h: int) -> void:
	hashes_checked += 1
	if h == _own[tick]:
		_strike.erase(peer)
		return
	if not _strike.get(peer, false):
		_strike[peer] = true
		return
	desync.emit(tick, peer, _own[tick], h, _dumps[tick])
