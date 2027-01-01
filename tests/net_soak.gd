extends Node

## Online soak test: every shipped level, minigame and world map, played online by
## two Godot processes on one PC. Run (headless, a couple of minutes):
##   godot --headless --fixed-fps 60 --path . res://tests/net_soak.tscn [-- --only=w5,roost --ticks=900]
## This process hosts with P1 and starts a second Godot, which joins with P2 and P3.
## The host then starts one round per stage, straight from the lobby roster. Bots
## run, jump, spin, grab, throw and pound their way through while both machines
## compare state hashes every Lockstep.HASH_EVERY ticks, so any nondeterminism in
## a level's terrain, enemies, bosses, mounts or power-ups shows up as a desync in
## that stage. Every other stage runs with a long input delay (LONG_DELAY), as an
## internet game would. The guest's log is checked for script errors at the end.
##
## Crossplay: `-- --relay=ws://127.0.0.1:PORT/relay --external-guest=FILE` hosts over the relay
## instead, writes the room code to FILE and waits for another build to join it with no players
## of its own (the browser build: http://localhost:8060/?join=CODE). Every player is on this
## machine; the other one simulates along and sends its state hashes, so a browser that computes
## anything differently from the download (its maths library, its physics build) shows up as a desync.

const PORT := 47124
const HOST_PAD := 100
## --players=N: this machine plays about half, the guest the rest (3 by default: P1, then P2 and P3).
var host_pads: Array[int] = [100]
var guest_pads: Array[int] = [200, 201]
var slot_of := {100: 0, 200: 1, 201: 2}
const LONG_DELAY := 9
const SPOT_EVERY := 40              # tiles between the extra starting spots in a level
const J := InputFrame.JUMP

var guest := false
var players_wanted := 3
var passed := 0
var failed := 0
var ticks := 900
var stage_limit := 120.0  # s a stage may take (--stage-limit=: a slow phone plays along slower than real time)
var only: PackedStringArray = []
var _guest_pid := -1
var _guest_log := ""
var _jump_held: Dictionary = {}   # device -> bot held jump last tick
var relay := ""
var code_file := ""               # --external-guest=FILE: the room code goes here; the guest is another build
## A phone-like guest (the slow-peer soak, tools/net_slow_soak.py): --realtime runs the guest on the clock
## (no --fixed-fps), --guest-relay=URL has it reach the relay another way (through tools/lag_proxy.js: lag
## and jitter), and --slow=FRAME_MS,TICK_MS,HICCUP_MS makes it a slow machine: each drawn frame costs
## FRAME_MS, each tick TICK_MS more, and every couple of seconds it stops for HICCUP_MS (garbage collection).
var realtime := false
var guest_relay := ""
var slow := ""
var join_code := ""
## Frame pacing on this machine, per round (what a player sees as choppy): drawn frames, frames the game stood
## still in, the longest it stood still, ticks a second. Printed as each round ends ("pace round N ...").
var _pace := {}
const HITCH_MSEC := 25
var _pace_all := {frames = 0, frozen = 0, idle = 0, worst_ms = 0, rounds = 0, ticks = 0, msec = 0}


func _ready() -> void:
	if name != "NetSoakRunner":
		# Scene changes free the current scene, so run from a node that stays.
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "NetSoakRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--players="):
			_set_players(int(arg.get_slice("=", 1)))
		if arg.begins_with("--ticks="):
			ticks = int(arg.get_slice("=", 1))
		elif arg.begins_with("--stage-limit="):
			stage_limit = float(arg.get_slice("=", 1))
		elif arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--relay="):
			relay = arg.get_slice("=", 1)
		elif arg.begins_with("--external-guest="):
			code_file = arg.get_slice("=", 1)
		elif arg == "--realtime":
			realtime = true
		elif arg.begins_with("--guest-relay="):
			guest_relay = arg.get_slice("=", 1)
		elif arg.begins_with("--slow="):
			slow = arg.get_slice("=", 1)
		elif arg.begins_with("--code="):
			join_code = arg.get_slice("=", 1)
	guest = OS.get_cmdline_user_args().has("--net-soak-guest")
	Net.relay_url = relay
	if code_file != "":  # (every player on this machine)
		host_pads.assign(range(100, 100 + players_wanted))
		guest_pads.clear()
		slot_of.clear()
		for i in players_wanted:
			slot_of[100 + i] = i
	Session.persist = false
	# (the day's challenges and the islands' visitors: the host's day everywhere, whatever a guest's own clock says)
	Goals.today_is = "2027-06-20" if guest else "2027-05-03"
	Goals.new_day()
	Session.skip_intros = true  # (no opening cinematic on the fresh save)
	Session.seen_maps = {"opening": true}  # (...nor on a browser guest, the ordinary game: it has the host's. Never by this PC's own save)
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.levels_override.clear()
	Session.settings["lives"] = false  # bots fall a lot: classic respawns (the host's setting goes online)
	Net.device_reader = _read
	if guest and slow != "":
		_slow_down(slow)
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	await get_tree().process_frame
	if guest:
		await _guest_main()
	else:
		await _host_main()


func _process(_dt: float) -> void:
	if name != "NetSoakRunner" or Net.lockstep == null:
		return
	var ls: Lockstep = Net.lockstep
	var now := Time.get_ticks_msec()
	if _pace.get("id", -1) != ls.round_id:
		_pace_report()
		_pace = {id = ls.round_id, tick = -1, frames = 0, frozen = 0, idle = 0, worst_ms = 0, last_ms = now, t0 = 0, ticks = 0}
	if not ls.started:
		return
	var tick: int = _round_scene(ls.round_id)[1]
	if tick < 0:
		return
	if _pace.tick < 0:
		_pace.tick = tick
		_pace.t0 = now
		_pace.last_ms = now
		return
	_pace.frames += 1
	if tick > _pace.tick:
		_pace.worst_ms = maxi(_pace.worst_ms, now - _pace.last_ms - 1000 / 60)  # (a frame that took long itself: the wait before it)
		_pace.ticks += tick - _pace.tick
		_pace.tick = tick
		_pace.last_ms = now
	elif tick == _pace.tick:  # (a frame with no new tick: a hitch once it's longer than a tick and a half - at a
		_pace.idle += 1
		if now - int(_pace.last_ms) > HITCH_MSEC:  # tempo of 52-65 Hz, frames between ticks are normal)
			_pace.frozen += 1
		_pace.worst_ms = maxi(_pace.worst_ms, now - _pace.last_ms)
	else:  # (a section's own clock, or a restart)
		_pace.tick = tick


func _pace_report() -> void:
	if _pace.is_empty() or _pace.frames < 30:
		return
	var secs := maxf((Time.get_ticks_msec() - int(_pace.t0)) / 1000.0, 0.001)
	print("  pace round %d: %d ticks in %.1f s (%.1f a second), %d frames drawn, %d hitched (%.1f%%), longest freeze %d ms, %d with no new tick" % [
		_pace.id, _pace.ticks, secs, _pace.ticks / secs, _pace.frames, _pace.frozen, 100.0 * _pace.frozen / _pace.frames, _pace.worst_ms,
		_pace.idle])
	_pace_all.frames += _pace.frames
	_pace_all.frozen += _pace.frozen
	_pace_all.idle += _pace.idle
	_pace_all.worst_ms = maxi(_pace_all.worst_ms, _pace.worst_ms)
	_pace_all.rounds += 1
	_pace_all.ticks += _pace.ticks
	_pace_all.msec += int(secs * 1000.0)
	_pace = {}


func _pace_total() -> String:
	_pace_report()
	var a := _pace_all
	return "%d rounds, %.1f ticks a second, %d of %d frames hitched (%.1f%%), longest freeze %d ms, %d with no new tick" % [a.rounds,
		a.ticks * 1000.0 / maxf(a.msec, 1.0), a.frozen, a.frames, 100.0 * a.frozen / maxf(a.frames, 1.0), a.worst_ms, a.idle]


func _set_players(n: int) -> void:
	var mine := maxi(n / 2, 1) if n > 3 else 1
	host_pads.clear()
	guest_pads.clear()
	slot_of.clear()
	for i in n:
		var pad := 100 + i if i < mine else 200 + i - mine
		(host_pads if i < mine else guest_pads).append(pad)
		slot_of[pad] = i
	players_wanted = n


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])


func until(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func world() -> World:
	return get_tree().current_scene as World


func map_scene() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("_node_under") else null


## The scene running online round `id` and its tick (null, -1 while it isn't up yet).
func _round_scene(id: int) -> Array:
	var w := world()
	if w != null and w.lockstep != null and w.lockstep.round_id == id:
		return [w, int(w.section.tick) if w.section != null else w.tick_count]  # (a level's clock waits in a 3D section)
	var m := map_scene()
	if m != null and m.lockstep != null and m.lockstep.round_id == id:
		return [m, m.tick]
	return [null, -1]


# ============================================================================
# Host (P1)
# ============================================================================

func _stages() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in Session.LEVELS.size():
		var path := Session.LEVELS[i]
		var info := {"scene": "level", "level_index": i, "play_path": "", "from_map": false}
		out.append({"name": path.get_file().get_basename(), "info": info})
		# ...and again from each checkpoint (the lives-mode retry: it reaches the bosses, whose
		# arenas follow a checkpoint), and from spots SPOT_EVERY tiles apart that no checkpoint is near
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var starts: Array[Vector2i] = []
		for e: Dictionary in d.get("entities", []):
			if e.get("type") == "checkpoint":
				starts.append(Vector2i(int(e.x), int(e.y) + 1))
		var n := starts.size()
		var tiles: Array = d.tiles
		for x in range(SPOT_EVERY, (tiles[0] as String).length() - SPOT_EVERY / 2, SPOT_EVERY):
			if starts.any(func(s: Vector2i) -> bool: return absi(s.x - x) < SPOT_EVERY / 2):
				continue
			var spot := _standing_spot(tiles, x)
			if spot.x >= 0:
				starts.append(spot)
		for k in starts.size():
			var s: Vector2i = starts[k]
			out.append({"name": "%s @%s %d" % [path.get_file().get_basename(), "checkpoint" if k < n else "x", s.x], "info": info,
				"retry": {"key": path, "x": (s.x + 0.5) * Level.TILE, "y": s.y * Level.TILE}})
	for f in DirAccess.get_files_at("res://levels/minigames"):
		if f.ends_with(".json"):
			out.append({"name": "minigame " + f.get_basename(),
				"info": {"scene": "level", "level_index": 0, "play_path": "res://levels/minigames/" + f, "from_map": false}})
	for w in Session.WORLDS:
		var first := Session.LEVELS.find(w.levels[0])
		var map := Session.map_for_level(first)
		out.append({"name": "map " + map.get_file().get_basename(),
			"info": {"scene": "map", "level_index": first, "map": map, "map_return": {}, "map_arrive": ""}})
	# (the pets' island, its pets pottering about and the menus Grab opens by them)
	out.append({"name": "map pet_sanctuary", "info": {"scene": "map", "level_index": 0, "map": MapScreen.SANCTUARY, "map_return": {}, "map_arrive": ""}})
	# The 3D levels (each starts in its 3D section; the boss ones end in an arena fight), and World 1-1 from
	# beside its ring portal: in with Up, round its 3D section, out by its exit portal (_read_section)
	for f in DirAccess.get_files_at("res://levels"):
		if f.ends_with("_3d.json"):
			out.append({"name": "3d " + f.get_basename(), "ticks": 2400,
				"info": {"scene": "level", "level_index": 0, "play_path": "res://levels/" + f, "from_map": false}})
	# Race mode on an island's 3D level: its goal flag is the finish line (MapGame "race")
	var race3d := Session.index_of_path("res://levels/blob_3d.json")
	if race3d >= 0:
		out.append({"name": "race3d blob_3d", "ticks": 2400,
			"info": {"scene": "level", "level_index": race3d, "play_path": "", "from_map": false, "race": true}})
	var w11 := Session.LEVELS.find("res://levels/w1_1.json")
	if w11 >= 0:  # (started a few tiles short of the portal - the lives-mode retry spot - not the level's far start)
		var d11: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Session.LEVELS[w11]))
		var stage := {"name": "w1_1 portal", "ticks": 5400, "info": {"scene": "level", "level_index": w11, "play_path": "", "from_map": false}}
		for e: Dictionary in d11.get("entities", []):
			if e.get("type") == "portal3d" and e.get("id") == "coop":
				var spot := _standing_spot(d11.tiles, int(e.x) - 6)
				if spot.x >= 0:
					stage.retry = {"key": Session.LEVELS[w11], "x": (spot.x + 0.5) * Level.TILE, "y": spot.y * Level.TILE}
		out.append(stage)
	# Remix mode's twists, in a level and in 3D, and Party Night's last game: its results, the podium, back to the lobby
	for id: String in Remix.ids():
		out.append({"name": "remix %s" % id,
			"info": {"scene": "level", "level_index": 1, "play_path": "", "from_map": false, "twist": id}})
	if race3d >= 0:
		for id: String in ["hunted", "giant", "stack"]:
			out.append({"name": "remix3d %s" % id,
				"info": {"scene": "level", "level_index": race3d, "play_path": "", "from_map": false, "twist": id}})
	for f: String in ["coin_rush", "coin_rush_3d"]:
		var game := "res://levels/minigames/%s.json" % f
		out.append({"name": "night " + f, "ticks": 5400, "info": {"scene": "level", "level_index": 0, "play_path": game, "from_map": false,
			"night": {"games": [game, game], "at": 1, "points": {0: 5, 1: 3}}}})
	for st: Dictionary in out:  # (a race only where a stage says so: the flag carries over between rounds)
		if not (st.info as Dictionary).has("race"):
			st.info["race"] = false
	if only.is_empty():
		return out
	return out.filter(func(s: Dictionary) -> bool: return Array(only).any(func(o: String) -> bool: return o in s.name))


## A column near `x` (searching right) with solid footing under open air: Vector2i(column, row of
## the footing's top). (-1, -1) if there's none within a few tiles.
static func _standing_spot(tiles: Array, x: int) -> Vector2i:
	for cx in range(x, x + 6):
		for row in range(1, tiles.size()):
			var c := (tiles[row] as String)[cx]
			if c == "." or c == "o":
				continue
			var above := (tiles[row - 1] as String)[cx]
			if c in "#%/\\=BCIX" and (above == "." or above == "o") and (row < 2 or (tiles[row - 2] as String)[cx] in ".o"):
				return Vector2i(cx, row)
			break  # the first thing from the top isn't footing (spikes, liquid, ...): try the next column
	return Vector2i(-1, -1)


func _host_main() -> void:
	print("== online soak: %d ticks a stage" % ticks)
	if relay != "":
		check(Net.host_online() == OK and await until(func() -> bool: return Net.room_code != "", 15.0),
			"hosting online, room %s" % Net.room_code)
	else:
		check(Net.host(PORT) == OK, "hosting on port %d" % PORT)
	for pad in host_pads:
		Net.lobby_input(pad, Net.JOIN)
	if code_file != "":
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(Net.room_code)
		f.close()
		print("  waiting for the other build to join room %s ..." % Net.room_code)
		check(await until(func() -> bool: return not multiplayer.get_peers().is_empty(), 900.0), "the other build joined")
		await until(func() -> bool: return Net._plats.has(multiplayer.get_peers()[0]), 30.0)
		print("  joined from: %s" % Net._plats.get(multiplayer.get_peers()[0], "?"))
	else:
		_start_guest()
	check(await until(func() -> bool: return Net.lobby.size() == players_wanted, 90.0),
		"everyone joined (%d in the roster of %d)" % [Net.lobby.size(), players_wanted])
	var colours := {}
	for e in Net.lobby:
		colours[int(e.color)] = true
	check(colours.size() == Net.lobby.size(), "...and each has a colour of their own (%d colours)" % colours.size())
	var roster: Array[Dictionary] = []
	for k in Net.lobby.size():
		roster.append({slot = k, peer = Net.lobby[k].peer, device = Net.lobby[k].device, color = Net.lobby[k].color, hat = -1})
	if code_file != "":
		# (a slot for the other build that nobody plays: its frames say "missing", but the rounds
		# go at its pace, so both machines compare every state hash)
		roster.append({slot = roster.size(), peer = multiplayer.get_peers()[0], device = 300, color = roster.size(), hat = -1})
	Session.new_game()
	var stages := _stages()
	var clean := 0
	for k in stages.size():
		var st: Dictionary = stages[k]
		var before := Net.desyncs
		Net.delay_override = LONG_DELAY if k % 2 == 1 else 0
		Session.new_game()  # (fresh lives)
		Session.settings["lives"] = st.has("retry")
		Session.retry = st.get("retry", {})
		Net._start_round(roster, (st.info as Dictionary).duplicate(true))
		var id: int = Net._round
		var ls: Lockstep = Net.lockstep
		var t0 := Time.get_ticks_msec()
		var ended := func() -> bool: return Net._round != id or not Net.in_round  # (a new round, or the lobby)
		var want: int = int(st.get("ticks", ticks))
		var seen := [false, false, false]  # [into a 3D section, back out of it, a boss fight on]
		var watch := func() -> void:
			var sw := world()
			if sw == null or sw.lockstep != ls:
				return
			if sw.section != null:
				seen[0] = true
				if sw.section.arenas != null and sw.section.arenas.fighting() != null:
					seen[2] = true
			elif seen[0]:
				seen[1] = true
		var ran := await until(func() -> bool:
			watch.call()
			return ended.call() or _round_scene(id)[1] >= want, stage_limit)
		var tick: int = _round_scene(id)[1]
		var best := 0.0
		var w := world()
		if w != null and w.lockstep == ls:
			for p in w.players:
				best = maxf(best, p.position.x / (w.level.width * 64.0))
		var ok: bool = ran and Net.desyncs == before and (ended.call() or ls.hashes_checked >= want / Lockstep.HASH_EVERY - 2)
		if ok:
			clean += 1
		print("  %s  %-30s delay %2d  tick %4d  hashes %3d  stalls %6d  furthest %3d%%  %5.1f s%s" % [
			"ok  " if ok else "FAIL", st.name, ls.delay, tick, ls.hashes_checked, ls.stalls, int(best * 100.0),
			(Time.get_ticks_msec() - t0) / 1000.0, "  (ended on its own)" if ended.call() else ""])
		if st.name == "w1_1 portal":
			check(seen[0] and seen[1], "online: into World 1-1's ring portal with Up, round its 3D section, and out by its exit portal (%s)" % str(seen))
		if st.name == "3d chicken_3d":
			check(seen[2], "online: up The Coop Rumble into King Clucksworth's arena fight (clucklings and all)")
	check(clean == stages.size(), "%d of %d stages ran online with no desync" % [clean, stages.size()])
	print("  host pacing: " + _pace_total())
	Net.leave()
	await until(func() -> bool: return not Net.is_closing(), 5.0)
	if code_file != "":
		_finish()
		return
	var gone := await until(func() -> bool: return not OS.is_process_running(_guest_pid), 15.0)
	var log_text := FileAccess.get_file_as_string(_guest_log)
	check(gone and log_text.contains("guest: soak over"), "the guest played every stage and quit")
	check(not log_text.contains("SCRIPT ERROR"), "no script errors on the guest")
	_finish()


func _start_guest() -> void:
	_guest_log = OS.get_user_data_dir().path_join("net_soak_guest.log" if relay == "" else "net_soak_guest_%d.log" % OS.get_process_id())
	print("guest log: ", _guest_log)
	var pace := PackedStringArray(["--max-fps", "60"]) if realtime else PackedStringArray(["--fixed-fps", "60"])
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", _guest_log]) + pace + PackedStringArray(["res://tests/net_soak.tscn", "--", "--net-soak-guest",
		"--players=%d" % players_wanted])
	if OS.has_feature("template"):  # the exported test build (tools/export_beta.py --verify): see Title._scene_arg
		args = PackedStringArray(["--headless", "--log-file", _guest_log]) + pace + PackedStringArray([
			"--", "--scene=res://tests/net_soak.tscn", "--net-soak-guest", "--players=%d" % players_wanted])
	if relay != "":  # (over the relay: it joins the room by its code, through its own way to the relay if it has one)
		args.append_array(["--relay=" + (guest_relay if guest_relay != "" else relay), "--code=" + Net.room_code])
	if slow != "":
		args.append("--slow=" + slow)
	_guest_pid = OS.create_process(OS.get_executable_path(), args)
	check(_guest_pid > 0, "started the guest process")


func _finish() -> void:
	if _guest_pid > 0 and OS.is_process_running(_guest_pid):
		OS.kill(_guest_pid)
	print("\n%d passed, %d failed" % [passed, failed])
	if failed > 0:
		print("guest log: ", _guest_log)
	get_tree().quit(1 if failed > 0 else 0)


# ============================================================================
# Guest (P2, P3): joins, then plays whatever the host starts until it leaves
# ============================================================================

func _guest_main() -> void:
	for d in guest_pads:
		Net.lobby_input(d, Net.JOIN)
	if join_code != "":
		Net.join_code(join_code)
	else:
		Net.join("127.0.0.1", PORT)
	if not await until(func() -> bool: return Net.mode == Net.Mode.JOINED, 30.0):
		print("guest: could not join")
		get_tree().quit(1)
		return
	await until(func() -> bool: return Net.mode == Net.Mode.OFFLINE, 3600.0)
	print("guest pacing: " + _pace_total())
	print("guest: soak over, %d desyncs seen here" % Net.desyncs)
	get_tree().quit(0)


## The slow-peer soak's guest: a phone's costs, on purpose (see `slow`).
func _slow_down(spec: String) -> void:
	var v := spec.split(",")
	var node := SlowMachine.new()
	node.frame_usec = int(float(v[0]) * 1000.0) if v.size() > 0 else 0
	node.tick_usec = int(float(v[1]) * 1000.0) if v.size() > 1 else 0
	node.hiccup_usec = int(float(v[2]) * 1000.0) if v.size() > 2 else 0
	get_tree().root.add_child.call_deferred(node)
	print("guest: a slow machine: %s ms a frame, %s ms a tick, %s ms hiccups" % [v[0], v[1] if v.size() > 1 else "0", v[2] if v.size() > 2 else "0"])


class SlowMachine extends Node:
	var frame_usec := 0
	var tick_usec := 0
	var hiccup_usec := 0
	var _rng := RandomNumberGenerator.new()  # (test timing only, never the game's)
	var _next := 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		_rng.seed = 7
		_next = Time.get_ticks_msec() + 2000

	func _process(_dt: float) -> void:
		OS.delay_usec(frame_usec + _rng.randi_range(0, frame_usec / 2))  # (a phone's frames vary)
		if hiccup_usec > 0 and Time.get_ticks_msec() > _next:
			OS.delay_usec(hiccup_usec)
			_next = Time.get_ticks_msec() + _rng.randi_range(1200, 3500)

	func _physics_process(_dt: float) -> void:
		OS.delay_usec(tick_usec)


# ============================================================================
# Bots (each machine only reads its own)
# ============================================================================

func _read(device: int, t: int) -> Vector3:
	if not slot_of.has(device):
		return Vector3.ZERO
	var slot: int = slot_of[device]
	var m := map_scene()
	if m != null and m.lockstep != null:
		# Wander the map (never RT or GRAB: those would enter a level).
		var a := float((t / 50 + slot * 3) % 8) * TAU / 8.0
		return Vector3(cos(a), sin(a), J if (t + slot * 7) % 40 == 0 else 0)
	var w := world()
	if w == null or w.lockstep == null or slot >= w.players.size():
		return Vector3.ZERO
	if w.section != null:
		return _read_section(w.section, slot, t)
	var p := w.players[slot]
	var ring := w.find_portal("coop") if w.level_key.ends_with("w1_1.json") else null
	if ring != null and absf(p.position.x - ring.position.x) < 500.0:
		var dx: float = ring.position.x - p.position.x
		if p.carried != null:  # (no one goes through carrying a friend, or carried: put them down first / hop off)
			return Vector3(0, 0, InputFrame.GRAB if (t / 6) % 2 == 0 else 0)
		if p.carrier != null:
			return Vector3(0, 0, J if _jumps(p, device) else 0)
		if absf(dx) < 14.0 and p.grounded:
			return Vector3(0, -1, 0) if (t / 6) % 2 == 0 else Vector3.ZERO  # (in it: Up, tapped - a press only counts standing, so one spent on a friend's head isn't the last)
		var hop := absf(dx) > 60.0 and _jumps(p, device)  # (over the stump beside it)
		return Vector3(signf(dx) * (1.0 if absf(dx) > 60.0 else 0.4), 0, J if hop else 0)
	var dir := -1.0 if slot % 3 == 2 and (t / 240) % 4 == 3 else 1.0  # every third one turns back now and then
	var held := InputFrame.RUN
	var down := 0.0
	if (t + slot * 37) % 150 == 0:
		held |= InputFrame.GRAB      # pick up a friend / throw / hop off a mount
	elif (t + slot * 23) % 97 == 0:
		held |= InputFrame.SPIN
	elif (t + slot * 11) % 130 == 0 and not p.grounded:
		held |= InputFrame.POUND
	elif (t + slot * 5) % 211 < 12 and p.grounded:
		held |= InputFrame.DOWN      # crouch / slide / crawl
		down = 1.0
	if _jumps(p, device):
		held |= J
	return Vector3(dir, down, held)


## In a 3D section: after its boss if it has one alive (hopping onto it now and then), else (once they've had
## a look round) to its exit portal and in, else toward its goal flag; wandering when there's none.
var _sec_seen := {}

func _read_section(m: Node, slot: int, t: int) -> Vector3:
	if slot >= m.players.size():
		return Vector3.ZERO
	var p: MapPlayer = m.players[slot]
	var since: int = t - int(_sec_seen.get(m.get_instance_id(), t))
	_sec_seen[m.get_instance_id()] = int(_sec_seen.get(m.get_instance_id(), t))
	var target := Vector3.INF
	var enter := false
	var shut_in: bool = m.arenas != null and m.arenas.fighting() != null  # (walled in with a boss: no way out till it's beaten)
	if shut_in:  # (the 3D bots' own boss book: it reads only the sim; its stick is the map's way round, so turned to the camera's)
		var bot := MapBossBot.think(p, m, m.arenas.fighting())
		var bv := DetMath.yaw(Vector3(bot.x, 0.0, bot.y), -float(m.cam_yaw))
		return Vector3(bv.x, bv.z, bot.z)
	if m.enemies != null and (since < 400 or shut_in):  # (a while at the boss, then off to the exit if there's one)
		for f: MapEnemies.Foe in m.enemies.foes:
			if f.type.begins_with("boss_") and f.alive:
				target = f.at
	var map: MapData = m.map
	if not shut_in and ((target == Vector3.INF and since > 240) or since >= 400):
		for n: Dictionary in map.nodes:
			if str(n.get("type", "")) == "pipe":
				target = map.cell_top(map.node_cell(n))
				enter = true
	if target == Vector3.INF:
		for e: Dictionary in map.entities:
			if str(e.get("type", "")) in ["goal", "goal_interact"]:
				target = map.cell_top(map.node_cell(e))
	var held := 0
	if (t + slot * 13) % 45 == 0:
		held |= J
	if target == Vector3.INF:
		var a := float((t / 50 + slot * 3) % 8) * TAU / 8.0
		return Vector3(cos(a), sin(a), held)
	var d := target - p.global_position
	d.y = 0.0
	if enter and d.length() < 2.5:  # (no hopping at the way out: onto each other's heads, P1 - the one who may use it - can't)
		if p.carrier != null:
			return Vector3(0, 0, J if t % 2 == 0 else 0)  # (carried: hop off)
		held = 0
	if enter and d.length() < 0.7:
		return Vector3(0, 0, InputFrame.POUND if t % 2 == 0 and p.grounded() else 0)  # (on it: in)
	var dir := d.normalized()
	# (something in the way - World 1-1's sign stands right between its section's start and exit - and no nearer
	# for a second: off to one side for a second, hopping, then straight on again)
	var key := "%d:%d" % [m.get_instance_id(), slot]
	var best: Array = _sec_best.get(key, [INF, t, Vector3.INF])
	if (best[2] as Vector3).distance_to(target) > 0.5 or d.length() < float(best[0]) - 0.3:
		best = [d.length(), t, target]
	_sec_best[key] = best
	var stuck: int = t - int(best[1])
	if stuck > 60:
		if stuck > 120:
			_sec_best[key] = [d.length(), t, target]
		var side := 1.0 if slot % 2 == 0 else -1.0
		dir = (Vector3(-dir.z, 0.0, dir.x) * side + dir * 0.3).normalized()
		held |= J if t % 20 == 0 else 0
	var v := DetMath.yaw(dir, -float(m.cam_yaw))
	return Vector3(v.x, v.z, held)


var _sec_best := {}  # "section:slot" -> [nearest it's got to its target, when, that target]


## Hop along with full-height double jumps.
func _jumps(p: Player, device: int) -> bool:
	var held: bool = _jump_held.get(device, false)
	var want: bool
	if p.grounded or (p.velocity.y > -120.0 and p.jumps_used < p.max_jumps()):
		want = not held                      # tap: press now, release next tick
	else:
		want = held and p.velocity.y < 0.0   # keep holding while rising
	_jump_held[device] = want
	return want
