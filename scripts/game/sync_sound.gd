class_name SyncSound extends Node

## What a stack moving in step sounds like (StackSync): it catches fire, crackles louder as the sync grows with a note
## higher at each step, a bright burst when it's full, and goes out when it's lost. One for the World or the WorldMap;
## it only reads the players. Presentation only.

const STEPS := [0.3, 0.52, 0.74, 0.95]   # of a full sync: a rising note at each, the last one the burst
const GIVE := 0.12                        # it drops this far under a step before that step can sound again
const LIT := 0.1                          # sync enough to catch fire...
const OUT := 0.04                         # ...and so little it goes out
const LOOP_DB := Vector2(-26.0, -11.0)    # the crackle, just lit and full

var host: Node
var stacks := {}      # the bottom's slot -> {step, loop, at}
static var _loop: AudioStreamWAV


func _init(p_host: Node) -> void:
	host = p_host
	name = "SyncSound"


func _process(dt: float) -> void:
	var seen := {}
	for b in host.get("players"):
		if b.carrier != null or b.carried == null:
			continue
		var lvl := StackSync.level(b)
		var s: Variant = stacks.get(b.slot)
		if s == null:
			if lvl < LIT:
				continue
			s = {step = 0, loop = _start_loop(), at = _at(b)}
			stacks[b.slot] = s
			Sfx.play(&"sync_start", s.at)
		if lvl <= OUT:
			continue
		seen[b.slot] = true
		s.at = _at(b)
		while int(s.step) < STEPS.size() and lvl >= float(STEPS[s.step]):
			s.step += 1
			if s.step == STEPS.size():
				Sfx.play(&"sync_full", s.at)
			else:
				Sfx.play(&"sync_up", s.at, [1.0, 1.0, 1.1892, 1.4983][s.step])
		while int(s.step) > 0 and lvl < float(STEPS[int(s.step) - 1]) - GIVE:
			s.step -= 1
		var l: AudioStreamPlayer = s.loop
		if l != null:
			var quiet: bool = get_tree().paused or host.get("_paused") == true
			l.volume_db = move_toward(l.volume_db, -60.0 if quiet else lerpf(LOOP_DB.x, LOOP_DB.y, lvl), 90.0 * dt)
			l.pitch_scale = lerpf(0.9, 1.15, lvl)
	for k: int in stacks.keys():
		if not seen.has(k):  # (out of step too long, or off the stack)
			Sfx.play(&"sync_stop", stacks[k].at)
			if stacks[k].loop != null:
				(stacks[k].loop as Node).queue_free()
			stacks.erase(k)


func _at(b) -> Variant:
	return b.global_position


func _start_loop() -> AudioStreamPlayer:
	if _loop == null:
		var w := load(Sfx.DIR + "sync_loop.wav") as AudioStreamWAV
		if w == null:
			return null
		_loop = w.duplicate()
		_loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_loop.loop_begin = 0
		_loop.loop_end = int(w.get_length() * w.mix_rate) - 1
	var p := AudioStreamPlayer.new()
	p.stream = _loop
	p.bus = Sfx.BUS
	p.volume_db = -40.0
	add_child(p)
	p.play()
	return p
