extends Node

## Online test with two Godot processes on one PC. Run (headless, about a minute):
##   godot --headless --path . res://tests/net_test.tscn
## The guest runs unthrottled (--fixed-fps 60), so it is always ahead and keeps
## waiting for the host's input: the stall path is exercised on every run.
##
## This process hosts with one player (P1). It starts a second Godot as the guest,
## which brings two players (P2, P3) and joins 127.0.0.1. Then, round by round:
##   1. level 1: stack into a tower, tower throw, everyone runs to the goal, results
##   2. level 2: P1 opens and closes their small pause menu (the game plays on), then P2 picks "Back to lobby" for everyone
##   3. the world map (tests/maps/net_map.json, sent by the host): P1 walks to L1
##      and presses RT; the guest's unlocks follow the host's progress
##   4. L1, started from the map with the power-up waiting there: P1 picks "Back to map"
##   5. the map again, back at L1: a fast travel with P2 and P3 spread out, then P1
##      picks "Back to lobby" from the map's pause menu
##   6. level 2 again from the lobby: a forced desync must be caught, then the guest
##      leaves mid-stage and the host carries on with its players marked missing
## Inputs come from scripted "devices" read through Net.device_reader, so they
## travel through the real lockstep, ENet and lobby code.
##
## With `-- --relay=ws://127.0.0.1:PORT/relay` (run_tests.py's net_relay: it starts a relay,
## QuoatsSite/relay.js) the same rounds run over the relay by room code instead of ENet.

const PORT := 47123
const NET_MAP := "res://tests/maps/net_map.json"
const L1_FILE := "res://tests/levels/classic_1.json"
const HOST_PAD := 100
const GUEST_PADS: Array[int] = [200, 201]
const SLOT_OF := {100: 0, 200: 1, 201: 2}
const GRAB := InputFrame.GRAB
const J := InputFrame.JUMP
const FAST_TRAVEL_AT := 240     # round 5, the map's ticks: P1's fast travel...
const FAST_TRAVEL_DONE := 480   # ...and everyone has come down from it
const OWN_INV_AT := 400         # round 5: P2 holds Inventory from here (the small one, then its ring fills: the full one)...
const OWN_INV_CHECK := 485      # ...which is open, theirs alone, by here; Back closes it just after
const FINDS_CHECK := FAST_TRAVEL_AT - 10  # round 5: P2 and P3 have walked over the map's seed and crown (at the east end of their walks) by here
const ISLE_CROWN := "isle:" + NET_MAP + "#entity#1"  # (Session.ISLE + the map's thing's key: MapBuilder's)

var guest := false
var passed := 0
var failed := 0
var _guest_pid := -1
var _guest_log := ""
var _guest_done := false
var _jump_held: Dictionary = {}   # device -> bot held jump last tick
var _grab_held: Dictionary = {}   # device -> bot held grab last tick (at a red flag)
var _perturbed := false
var _grabbed := false
var _round1_hashes := 0
var _round1_stalls := 0
var relay := ""      # the relay's address: the whole test runs over it (room codes, not ENet)
var code := ""       # the guest: the room to join
var _chat: Array = []  # [who, colour, text, kind]: every chat line this machine heard (Net.chat_heard)


func _ready() -> void:
	if name != "NetTestRunner":
		# Scene changes free the current scene, so run from a node that stays.
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "NetTestRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	guest = OS.get_cmdline_user_args().has("--net-test-guest")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relay="):
			relay = a.get_slice("=", 1)
		elif a.begins_with("--code="):
			code = a.get_slice("=", 1)
	Net.relay_url = relay
	Session.persist = false
	Goals.today_is = "2027-06-20" if guest else "2027-05-03"  # (each machine's own clock: the host's day is everyone's)
	Goals.new_day()
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.skip_intros = true
	Session.unlocked = 1
	Session.levels_override.assign(["res://tests/levels/classic_1.json", "res://tests/levels/classic_2.json", "res://tests/levels/classic_3.json"])
	Net.device_reader = _read
	Net.adaptive_lead = false  # (the scripted players play the same game every run: see Net.adaptive_lead)
	Net.chat_heard.connect(func(who: String, colour: int, text: String, kind: String) -> void: _chat.append([who, colour, text, kind]))
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	await get_tree().process_frame
	if guest:
		await _guest_main()
	else:
		await _host_main()


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if guest and Net.mode == Net.Mode.JOINED:
		_report.rpc_id(1, what, ok)


@rpc("any_peer", "call_remote", "reliable")
func _report(what: String, ok: bool) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print("  %s  [guest] %s" % ["PASS" if ok else "FAIL", what])


@rpc("any_peer", "call_remote", "reliable")
func _report_done() -> void:
	_guest_done = true


func world() -> World:
	return get_tree().current_scene as World


## The world map scene, or null.
func map_scene() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("_node_under") else null


func in_lobby() -> bool:
	return not Net.in_round and get_tree().current_scene != null and not get_tree().current_scene is World


func until(cond: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


## Wait until online round `round_id` has simulated `tick`.
func at_tick(round_id: int, tick: int, seconds := 60.0) -> bool:
	return await until(func() -> bool:
		var w := world()
		return w != null and w.lockstep != null and w.lockstep.round_id == round_id and w.tick_count >= tick, seconds)


## The same for a round on the world map.
func at_map_tick(round_id: int, tick: int, seconds := 60.0) -> bool:
	return await until(func() -> bool:
		var m := map_scene()
		return m != null and m.lockstep != null and m.lockstep.round_id == round_id and m.tick >= tick, seconds)


func _round1_results_or_advanced() -> bool:
	var current := world()
	if current == null or current.lockstep == null:
		return false
	if current.lockstep.round_id == 1:
		_round1_hashes = current.lockstep.hashes_checked
		_round1_stalls = current.lockstep.stalls
	return current.state == World.State.RESULTS or current.lockstep.round_id > 1


## How far P1 is from map node `id` (on the ground plane).
func _dist_to(m: Node, id: String) -> float:
	var c: Vector3 = m.map.cell_top(m.map.node_cell(m.map.node(id)))
	var at: Vector3 = m.players[0].global_position
	return Vector2(at.x - c.x, at.z - c.z).length()


## Would P2 and P3 land off the map, if they kept their place around P1 at the Start?
func _spread_past_edge(m: Node) -> bool:
	var to: Vector3 = m.map.cell_top(m.map.node_cell(m.map.node("start")))
	return m.players.slice(1).all(func(p: MapPlayer) -> bool:
		var c: Vector2i = m.map.cell_of(to + p.global_position - m.players[0].global_position)
		return not m.map.has_ground(c.x, c.y))


## Is everyone standing on the map's land?
## This machine's map camera is over these players (nearer them than the others).
func _cam_on(m: Node, slots: Array) -> bool:
	var at: Vector3 = m._cam_target
	var mine := 0.0
	var theirs := 0.0
	for p: MapPlayer in m.players:
		var d := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if slots.has(p.slot):
			mine = maxf(mine, d)
		else:
			theirs = maxf(theirs, d)
	return mine + 1.0 < theirs


## The map's HUD counters and progress, for the seed and crown P2 and P3 (the guest's) find in round 5.
func _finds(m: Node) -> Dictionary:
	return {"seeds": m.seed_found(), "crowns": Session.crowns_total(),
		"seed_hud": m._seed_label.text if m._seed_label != null else "-", "crown_hud": m._crown_label.text if m._crown_label != null else "-"}


## On every machine: the seed and the crown the guest's P2 and P3 walked over are gone, the shared game's progress (the
## host's: Session.progress()) has them, and the HUD's seed and crown counters went up by one each, at once.
func _check_finds(m: Node, was: Dictionary, who: String) -> void:
	var gone := 0
	for th: Dictionary in m.things.things:
		gone += int(str(th.key) in [NET_MAP + "#entity#0", NET_MAP + "#entity#1"] and bool(th.on))
	var now := _finds(m)
	check(gone == 2 and Session.progress().has(ISLE_CROWN),
		who + "P2 and P3 (the guest's) walked over the map's seed and crown: taken, in the shared game's progress (%d taken)" % gone)
	check(was.seed_hud == "%d/%d" % [int(was.seeds), m._seeds_total] and now.seeds == int(was.seeds) + 1 and now.seed_hud == "%d/%d" % [now.seeds, m._seeds_total],
		who + "the HUD's seed counter counts the guest's find (%s -> %s)" % [was.seed_hud, now.seed_hud])
	check(was.crown_hud == "%d" % int(was.crowns) and now.crowns == int(was.crowns) + 1 and now.crown_hud == "%d" % now.crowns,
		who + "...and its crown counter (%s -> %s; %d -> %d)" % [was.crown_hud, now.crown_hud, int(was.crowns), int(now.crowns)])


func _on_land(m: Node) -> bool:
	return m != null and m.players.all(func(p: MapPlayer) -> bool:
		var c: Vector2i = m.map.cell_of(p.global_position)
		return p.grounded() and m.map.has_ground(c.x, c.y))


# ============================================================================
# Host (P1)
# ============================================================================

func _host_main() -> void:
	print("== lobby")
	Net.skip_map = true  # rounds 1 and 2 go straight to the level
	if relay != "":
		check(Net.host_online() == OK and await until(func() -> bool: return Net.room_code.length() == 5, 10.0),
			"hosting online: the relay gave a room code (%s)" % Net.room_code)
	else:
		check(Net.host(PORT) == OK, "hosting on port %d" % PORT)
	Net.lobby_input(HOST_PAD, Net.JOIN)
	_start_guest()
	check(await until(func() -> bool: return Net.lobby.size() == 3, 30.0), "guest joined with two players (3 in the roster)")
	check(Net.lobby.all(func(e: Dictionary) -> bool: return Net.platform_of(e) == "pc") and str(Net.lobby[0].get("plat", "")) == "pc"
		and str(Net.lobby[2].get("plat", "")) == "pc", "every player is tagged with their machine (PC)")
	var colors := {}
	for s in Net.lobby:
		colors[s.color] = true
	check(colors.size() == 3, "colors are unique across machines")
	check(await until(func() -> bool: return Net.lobby.size() == 3 and Net.lobby[1].color == Session.COLORS.size() - 1, 10.0),
		"guest's color change skips the host's color")
	check(await until(func() -> bool: return Net.lobby.size() == 3 and Net.lobby[2].has("look"), 10.0)
		and int(Net.lobby[2].color) == Session.COLORS.size() and Session.look(Net.lobby[2].color).metallic == 1.0
		and Session.look_name(Net.lobby[2].color) == "Pink Chrome",
		"a guest's own look (the look editor) reaches the host, at the first index past the presets")
	Net.lobby_look(HOST_PAD, {preset = int(Net.lobby[1].color)})
	check(int(Net.lobby[0].color) == 0, "a preset someone else has can't be picked")
	Net.lobby_look(HOST_PAD, {preset = 6})
	check(int(Net.lobby[0].color) == 6, "a free preset can (white)")
	Net.lobby_look(HOST_PAD, {preset = 0})
	# Text chat: its own reliable message up to the host (never the lockstep), named and coloured from the host's roster,
	# cleaned and capped, at most CHAT_RATE lines a machine in CHAT_RATE_MSEC; then the host's goes to everyone.
	var from_guest := func() -> Array: return _chat.filter(func(l: Array) -> bool: return str(l[2]).begins_with("hi from the guest"))
	check(await until(func() -> bool: return not from_guest.call().is_empty(), 15.0), "chat: a guest's line reaches the host")
	await until(func() -> bool: return _chat.any(func(l: Array) -> bool: return l[2] == "spam 11"), 2.0)  # (no: the flood is cut)
	var first: Array = from_guest.call()[0] if not from_guest.call().is_empty() else ["", -1, "", ""]
	check(first[0] == "P2" and int(first[1]) == int(Net.lobby[1].color) and first[3] == "say",
		"chat: ...named and coloured as the guest's P2 (%s, %d)" % [first[0], int(first[1])])
	check(str(first[2]).length() == Net.CHAT_MAX and not str(first[2]).contains(char(7)), "chat: ...capped at %d characters, control characters stripped" % Net.CHAT_MAX)
	var spam := _chat.filter(func(l: Array) -> bool: return str(l[2]).begins_with("spam")).size()
	check(spam >= 1 and spam + 1 <= Net.CHAT_RATE, "chat: a flood is cut to %d lines (%d of 12 spam lines got through)" % [Net.CHAT_RATE, spam])
	Net.pet_code(97)  # (a secret pet's name said in the lobby)
	check(range(Net.lobby.size()).all(func(i: int) -> bool: return Session.pets_of(i).has(97)), "a secret pet said in the lobby: everyone in it gets it")
	Net.chat_send(HOST_PAD, "hello guest", "me")
	var guest_id: int = multiplayer.get_peers()[0]
	check(await until(func() -> bool: return Net._pings.has(guest_id), 5.0) and Net.pick_delay() == Lockstep.MIN_DELAY,
		"the host times the guest's ping (%d ms): a LAN gets the shortest input delay" % Net.ping_ms(guest_id))
	var measured: Array = Net._pings[guest_id]
	Net._pings[guest_id] = [120, 120, 95]  # (the usual one counts: 60 ms each way = 3.6 ticks)
	check(Net.pick_delay() == 6, "a guest with a 120 ms ping gets a 6-tick input delay (got %d)" % Net.pick_delay())
	Net._pings[guest_id] = [120, 120, 900]  # (a ping answered while it loaded a stage: not the next round's delay)
	check(Net.pick_delay() == 6, "one slow ping (a machine busy loading) doesn't stretch the input delay (got %d)" % Net.pick_delay())
	Net._pings[guest_id] = measured
	check(Net._shared_address("100.72.4.1") and Net._shared_address("192.168.0.5") and not Net._shared_address("203.0.113.7"),
		"carrier-grade NAT and private addresses count as unreachable from the internet")
	Net.lobby_input(HOST_PAD, Net.READY)
	check(await until(func() -> bool: return Net.in_round, 15.0), "guest pressed start once everyone was ready")

	print("== round 1: level 1")
	check(await at_tick(1, 30, 20.0), "level 1 runs (both machines feeding inputs)")
	check(world().players.size() == 3, "3 players on the stage")
	check(world().cams.size() == 2 and world().cams.get(1) == world().camera and world().cams.has(guest_id)
		and not (world().cams[guest_id] as StageCamera).enabled,
		"each machine has its own camera in the level (this one draws through its own; the guest's runs here, unseen)")
	check(world().players[2].sprite.material == SpriteLibrary.material_for(Session.COLORS.size())
		and float(world().players[2].sprite.material.get_shader_parameter(&"metallic")) == 1.0,
		"P3 plays in the guest's own look")
	await at_tick(1, 150)
	var w := world()
	check(Stacking.tower_above(w.players[0]).size() == 2 and w.players[2].carrier == w.players[1],
		"three players stacked into a tower across machines")
	await at_tick(1, 163)
	check(w.players[1].carrier == null and w.players[2].carrier == null and w.players[1].thrown and w.players[2].thrown,
		"tower throw launched both guests")
	check(await until(_round1_results_or_advanced, 120.0), "someone reached the goal and round 1 completed")
	check(Net.desyncs == 0 and _round1_hashes >= 10,
		"no desync during level 1 (%d state hashes compared, host waited %d frames for input)"
		% [_round1_hashes, _round1_stalls])

	print("== round 2: level 2")
	var r2 := await at_tick(2, 30, 30.0)
	check(r2 and world().level.title == "Long Road", "advanced to level 2 together (%s %s)" % [str(r2), world().level.title if world() != null else "-"])
	await at_tick(2, 62)
	check(bool(Session.rule("pvp")), "a guest turned PvP on from their small menu mid-level: it counts at once (here too)")
	await at_tick(2, 70)
	check(not bool(Session.rule("pvp")), "...and off again")
	check(world()._groups.get(1, []) == [world().players[0]] and (world()._groups.get(guest_id, []) as Array).size() == 2,
		"the host's camera frames only P1, the guest's camera P2 and P3")
	check(world().state == World.State.PLAYING and world()._mini.is_open(0) and world()._mini.menus[0].menu.visible,
		"P1's pause opens their own small menu (online it's always the small one): the game plays on")
	await at_tick(2, 90)
	check(world()._mini.is_open(0) and world().state == World.State.PLAYING, "P2's press doesn't close P1's menu")
	await at_tick(2, 120)
	check(world()._own.is_open(2) and world()._own.menus[2].view == null and world().state == World.State.PLAYING,
		"P3 holds Inventory for their full inventory mid-level: theirs alone, the level plays on (not shown on the host)")
	await at_tick(2, 110)
	check(not world()._mini.is_open(0) and world().state == World.State.PLAYING, "P1 closed it")
	await at_tick(2, 128)
	check(not world()._own.is_open(2), "...and P3's Back closes theirs")
	check(await until(in_lobby, 20.0), "P2 chose \"Back to lobby\": everyone is back in the lobby")
	check(Net.desyncs == 0 and Net.lobby.size() == 3 and not Net.all_ready(), "same group, waiting to ready up again")

	print("== rounds 3-5: the world map")
	Net.skip_map = false
	Session.map_override = NET_MAP
	Session.map_powers = {0: ["jump"]}
	Session.next_powers = {0: "speed"}   # as if P1 had hit a ? block on the map
	Net.lobby_input(HOST_PAD, Net.READY)
	check(await at_map_tick(3, 30, 30.0), "Start opens the world map on every machine")
	var m := map_scene()
	check(m.players.size() == 3 and m.map.name == "Net Test Map", "3 players walk the host's map")
	check(m.players[0].powers == ["jump", "speed"]
		and m.hud._chips_by_slot[0]._power.texture == PowerLooks.icon("speed")
		and m.hud._chips_by_slot[0]._more[0].texture == PowerLooks.icon("jump"),
		"the host's carried power-up state reaches every map HUD")
	check(m.players[1].carried == m.players[2] and m.players[2].carrier == m.players[1],
		"players stack together on the map in lockstep")
	var map_lockstep: Lockstep = m.lockstep
	check(await at_tick(4, 30, 60.0), "P1 walked to L1 and pressed RT: the level starts for everyone")
	check(map_lockstep.hashes_checked >= 2, "the map ran in lockstep (%d map state hashes compared)" % map_lockstep.hashes_checked)
	check(world().level_key == L1_FILE and Session.from_map and world().players[0].power == "speed",
		"it's the level picked on the map, with P1's power-up from the map")
	check(await at_map_tick(5, 30, 60.0), "\"Back to map\" in the level's pause menu: everyone is back on the map")
	check(_dist_to(map_scene(), "L1") < 4.0, "players come back at L1")
	m = map_scene()
	var finds_was := _finds(m)
	check(await at_map_tick(5, FINDS_CHECK, 60.0), "round 5 reached the finds check")
	_check_finds(map_scene(), finds_was, "")
	check(await at_map_tick(5, FAST_TRAVEL_AT - 5, 60.0) and _spread_past_edge(map_scene()),
		"P2 and P3 are far enough east that keeping their place would drop them past the map's edge")
	m = map_scene()
	check(m.cam_yaw == 0.0 and _cam_on(m, [0]),
		"the host's map camera stays its own (not turned) and follows P1 alone, while the guest's turned round")
	check(m.players[1].global_position.x > 15.0 and absf(m.players[1].input.yaw) > 3.0,
		"the guest's players walk east by THEIR camera: the stick held left, their camera turned right round")
	check(await at_map_tick(5, FAST_TRAVEL_DONE, 60.0) and _on_land(map_scene()),
		"P1 fast traveled with P2 and P3 spread out: everyone comes down on land on every machine")
	check(await at_map_tick(5, OWN_INV_CHECK, 60.0) and map_scene()._own.is_open(1) and map_scene()._own.menus[1].view == null
		and not map_scene()._paused and map_scene()._menu == null,
		"P2 holds Inventory for their full inventory: online it's theirs alone - nobody else stops, and the host doesn't show it")
	check(map_scene()._own.is_open(2) and map_scene()._own.menus[2].menu is MapMenus.Shop and map_scene()._own.menus[2].view == null,
		"...while P3 shops from their small pause menu, at the same time (the host doesn't show that either)")
	check(await at_map_tick(5, OWN_INV_CHECK + 30, 60.0) and not map_scene()._own.is_open(1) and not map_scene()._own.is_open(2),
		"...and their Backs close them")
	check(await until(in_lobby, 30.0), "\"Back to lobby\" in the map's pause menu: everyone is in the lobby")
	check(Net.desyncs == 0, "no desync on the map or in the level picked there")
	Net.skip_map = true
	Net.set_bot(3, 0, 9, BotBrain.DEFAULT_TRAITS, 17, "1/%d/0/" % BotBrain.DEFAULT_TRAITS)  # (level 10)
	Net.lobby_input(HOST_PAD, Net.READY)

	print("== round 6: level 2 again")
	check(await at_tick(6, 30, 30.0), "started again from the lobby")
	var w6 := world()
	check(bool(Session.rule("coin_drop")) and int((Session.owned.get(1, {}) as Dictionary).get("test_mark", 0)) == 7,
		"a guest's game rule change in the lobby and its lobby Inventory changes reached the host's save")
	check(w6.players.size() == 4 and w6.players[3].is_a_bot() and int(Net._slot_peer.get(3, 0)) == 1
		and w6.lockstep.local_devices.has(3), "the bot a guest asked for in the lobby plays online: the host's player, thought for here")
	var bot_dev := int(w6._devices.get(3, -1)) if w6._devices.has(3) else int(Session.roster[3].device)
	BotBonds._join(w6.players[3], w6, 3, w6.tick_count)  # (it goes over to another side, and changes a trait: its own ideas)
	Net.bot_learns({op = "bot_learn", device = bot_dev, take = BotBrain.COLLECTOR, drop = 0, other = -1})
	check(await until(func() -> bool: return world() != null and world().players[3].team == 3 and world().players[3].bot_traits & BotBrain.COLLECTOR != 0, 20.0),
		"a bot changes sides by itself online, and a level 10 one a trait")
	check(await until(func() -> bool: return world() != null and world().players.size() == 5, 20.0)
		and int(Session.roster[4].get("peer", 0)) == guest_id and str(Session.roster[4].get("name", "")) == "Late"
		and not Net.slot_is_mine(4), "a guest's controller dropped in mid-level: P5, theirs, on every machine")
	check(await until(func() -> bool: return world() != null and world().players.size() == 6, 20.0)
		and world().players[5].is_a_bot() and Net.slot_is_mine(5), "the guest added a bot mid-level (its Bots page): the host's to play")
	Net.roster_event({op = "bot_remove"})
	check(await until(func() -> bool: return world() != null and world().players.size() == 5, 20.0)
		and not world().players[4].is_a_bot() and Net.lobby.size() == 5, "the host took the newest bot out again; the lobby keeps up")
	await at_tick(6, 200)
	check(Net.desyncs == 0, "no desync before the forced one (bots, a drop-in and a bot coming and going included)")
	print("  ...  the guest now moves P1 by 2 px on its machine only: the DESYNC errors below are expected")
	check(await until(func() -> bool: return Net.desyncs > 0, 15.0), "(expected) the guest's forced desync was detected")
	check(await until(func() -> bool: return _guest_done and multiplayer.get_peers().is_empty(), 30.0), "guest disconnected")
	check(await until(func() -> bool: return world() != null and world()._missing.size() == 3, 10.0),
		"the guest's players are marked missing (the late joiner too)")
	check(world().state == World.State.PLAYING, "online nobody stops for a disconnect: the guest's players just stand still")
	check(Net.lobby.size() == 2, "the guest's players left the roster (the host's bot stays)")
	check(world().state == World.State.PLAYING, "P1 plays on without them")
	var t := world().tick_count
	await get_tree().create_timer(1.0).timeout
	check(world().tick_count > t + 30, "the host keeps simulating alone")
	_finish()


func _start_guest() -> void:
	_guest_log = OS.get_user_data_dir().path_join("net_test_guest.log")
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", _guest_log, "--fixed-fps", "60", "res://tests/net_test.tscn", "--", "--net-test-guest"])
	if OS.has_feature("template"):  # the exported test build (tools/export_beta.py --verify): see Title._scene_arg
		args = PackedStringArray(["--headless", "--log-file", _guest_log, "--fixed-fps", "60",
			"--", "--scene=res://tests/net_test.tscn", "--net-test-guest"])
	if relay != "":
		args.append_array(["--relay=" + relay, "--code=" + Net.room_code])
	args.append("--tempo-shake")  # (its tempo and ticks a frame jump about all the time: still in step with the host)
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
# Guest (P2, P3)
# ============================================================================

func _guest_main() -> void:
	# Join on this machine first: these players come along when connecting.
	for d in GUEST_PADS:
		Net.lobby_input(d, Net.JOIN)
	if relay != "":
		Net.join_code(code.to_lower())  # (typed in any case)
	else:
		Net.join("127.0.0.1", PORT)
	if not await until(func() -> bool: return Net.mode == Net.Mode.JOINED and Net.lobby.size() == 3, 30.0):
		print("guest: could not join")
		get_tree().quit(1)
		return
	check(Net.lobby[0].peer == 1 and Net.lobby[1].peer == Net.my_peer(), "guest sees the shared roster")
	Net.lobby_input(GUEST_PADS[0], Net.COLOR, -1)
	await until(func() -> bool: return Net.lobby[1].color == Session.COLORS.size() - 1, 10.0)
	Net.lobby_look(GUEST_PADS[1], {color = Color(1.0, 0.2, 0.6), metallic = 1.0, roughness = 0.15, emissive = 0.3,
		name = "Pink Chrome"})
	check(await until(func() -> bool: return Net.lobby[2].has("look"), 10.0)
		and Session.look_name(Net.lobby[2].color) == "Pink Chrome", "guest: P3's own look comes back from the host")
	Net._chat_up.rpc_id(1, GUEST_PADS[0], "hi from\u0007 the guest " + "x".repeat(200), "say")  # (straight to the host: no cleaning here first)
	for i in 12:
		Net._chat_up.rpc_id(1, GUEST_PADS[0], "spam %d" % i, "say")
	check(await until(func() -> bool: return _chat.any(func(l: Array) -> bool: return l[2] == "hello guest" and l[3] == "me" and l[0] == "P1"), 20.0),
		"guest: the host's chat line (/me) reaches this machine, named")
	check(_chat.any(func(l: Array) -> bool: return str(l[2]).begins_with("hi from the guest") and l[0] == "P2"),
		"guest: its own line comes back from the host, as everyone else sees it")
	check(await until(func() -> bool: return Session.pets_of(1).has(97), 10.0) and Session._own_economy is Dictionary
		and (Session._own_economy.owned as Dictionary).has(1) and (Session._own_economy.owned[0].pets as Array).has(97),
		"guest: the secret pet's in the room's collection, and in both its players' own")
	await until(func() -> bool: return int(Net.lobby[0].color) == 0 and not Net.lobby[0].has("look"), 10.0)
	await _ready_up_and_start()

	check(await at_tick(1, 150, 30.0), "guest runs level 1")
	check(Goals.day == "2027-05-03" and Goals.borrowed and Goals.team.size() == 3, "guest: today's challenges and the team goals are the host's (%s)" % Goals.day)
	check(world().players[2].sprite.material == SpriteLibrary.material_for(Session.COLORS.size()),
		"guest: P3 in their own look on this machine too")
	check(world().cams.size() == 2 and world().camera == world().cams.get(Net.my_peer()) and not (world().cams[1] as StageCamera).enabled,
		"guest: draws through its own camera; the host's runs here unseen")
	check(Stacking.tower_above(world().players[0]).size() == 2, "guest sees the same tower")
	check(await until(_round1_results_or_advanced, 120.0),
		"guest reached the results screen or advanced to the next round")
	check(Net.desyncs == 0 and _round1_hashes >= 10,
		"guest: no desync during level 1 (%d hashes compared)" % _round1_hashes)

	check(await at_tick(2, 62, 30.0) and bool(Session.rule("pvp")), "guest: PvP on, on the same tick as the host")
	check(await at_tick(2, 70, 30.0) and world().state == World.State.PLAYING and world()._mini.is_open(0)
		and not world()._mini.menus[0].menu.visible, "guest: P1's small menu runs here too, unseen, and the game plays on")
	check(await at_tick(2, 120, 30.0) and world()._own.is_open(2) and world()._own.menus[2].view != null,
		"guest: P3's full inventory shows on P3's own machine")
	await at_tick(2, 110)
	check(not world()._mini.is_open(0), "guest: ...and it closed here too")
	check(await until(in_lobby, 20.0), "guest: back in the lobby with the host")
	Session.stats.clear()  # the host has cleared level 1; this machine now hasn't
	# ...but has, in its own save, the map's crown already (found playing alone): online the crown is still out (the
	# host's progress decides what's out, the same on every machine), and the counters count the host's crowns.
	Session.stats[ISLE_CROWN] = {"medals": 1, "rescued": 0, "best": 0.0}
	await _ready_up_and_start()

	check(await at_map_tick(3, 30, 30.0), "guest: on the world map with the host")
	var m := map_scene()
	check(Content.use_remote and Content.remote.has(NET_MAP) and m.map.name == "Net Test Map",
		"guest: plays the map file the host sent")
	check(m.players[1].carried == m.players[2] and m.players[2].carrier == m.players[1],
		"guest: the map stack matches the host")
	check(m.map.is_unlocked(m.map.node("L2")), "guest: what's unlocked follows the host's progress")
	check(await at_tick(4, 30, 60.0) and world().level_key == L1_FILE and Content.remote.has(L1_FILE)
		and world().players[0].power == "speed", "guest: in L1 from the map, with P1's power-up")
	check(await at_map_tick(5, 30, 60.0) and _dist_to(map_scene(), "L1") < 4.0, "guest: back on the map at L1")
	var finds_was := _finds(map_scene())
	check(await at_map_tick(5, FINDS_CHECK, 60.0), "guest: round 5 reached the finds check")
	_check_finds(map_scene(), finds_was, "guest: ")
	check(Session._own_seeds is Array and not (Session._own_seeds[0] as Dictionary).is_empty() and Session.stats.has(ISLE_CROWN) and int(Session.stats[ISLE_CROWN].medals) == 1,
		"guest: ...and the seed and crown its P2 and P3 found are in its own save too (they count when it plays alone)")
	check(await at_map_tick(5, FAST_TRAVEL_AT - 5, 60.0) and absf(map_scene().cam_yaw) > 3.0 and _cam_on(map_scene(), [1, 2]),
		"guest: its map camera is turned right round and follows P2 and P3, not P1")
	check(await at_map_tick(5, OWN_INV_CHECK, 60.0) and map_scene()._own.is_open(1) and map_scene()._own.menus[1].view != null,
		"guest: P2's full inventory shows on P2's own machine")
	check(map_scene()._own.is_open(2) and map_scene()._own.menus[2].view != null, "guest: ...and P3's shop, on the same screen")
	check(await until(in_lobby, 30.0), "guest: back in the lobby from the map")
	check(Net.desyncs == 0, "guest: no desync on the map")
	Net.set_rule("coin_drop", true)  # (the lobby's Game rules, on a guest: the room's)
	check(bool(Session.rule("coin_drop")), "guest: a game rule changed in the lobby shows at once")
	Session.owned[1] = {"test_mark": 7}
	Net.economy_edit(1)  # (as when closing the lobby's Inventory)
	Net.add_bot()  # (a guest asks: the host adds it - online, bots are the host's players)
	check(await until(func() -> bool: return Net.lobby.size() == 4 and BotBrain.is_bot(int(Net.lobby[3].device)), 10.0),
		"guest: asked for a bot in the online lobby, and the host added it")
	await _ready_up_and_start()

	check(await at_tick(6, 40, 30.0) and world().players.size() == 4, "guest: the bot plays here too")
	check(await until(func() -> bool: return world() != null and world().players[3].team == 3 and world().players[3].bot_traits & BotBrain.COLLECTOR != 0, 20.0),
		"guest: ...and it changes sides, and a trait, here as well")
	Net.roster_event({op = "join", device = 202, name = "Late"})  # (as a controller that wasn't playing pressing A)
	check(await until(func() -> bool: return world() != null and world().players.size() == 5, 20.0) and Net.slot_is_mine(4)
		and not Net.slot_is_mine(3), "guest: its late joiner dropped in mid-level, as one of this machine's players")
	Net.roster_event({op = "bot_add"})
	check(await until(func() -> bool: return world() != null and world().players.size() == 6, 20.0),
		"guest: a bot it added mid-level joined")
	check(await until(func() -> bool: return world() != null and world().players.size() == 5, 20.0),
		"guest: ...and left again when the host took it out")
	await at_tick(6, 200)
	check(Net.desyncs == 0, "guest: no desync before the forced one")
	check(await until(func() -> bool: return Net.desyncs > 0, 15.0), "guest: (expected) forced desync detected")
	_report_done.rpc_id(1)
	# Leave at once: the host must still get every report sent before (a game-time
	# timer is no help here, --fixed-fps makes 0.5 s pass in a few milliseconds).
	Net.leave()
	if not await until(func() -> bool: return not Net.is_closing(), 5.0):
		print("guest: the host never acknowledged the goodbye")
	get_tree().quit(0)


func _ready_up_and_start() -> void:
	for d in GUEST_PADS:
		Net.lobby_input(d, Net.READY)
	await until(func() -> bool: return Net.all_ready(), 15.0)
	Net.lobby_input(GUEST_PADS[1], Net.START)


# ============================================================================
# Scripted devices (each machine only reads its own)
# ============================================================================

func _read(device: int, t: int) -> Vector3:
	if not SLOT_OF.has(device):
		return Vector3.ZERO
	var slot: int = SLOT_OF[device]
	var m := map_scene()
	if m != null and m.lockstep != null:
		return _map_round(m, slot, t)
	var w := world()
	if w == null or w.lockstep == null:
		return Vector3.ZERO
	match w.lockstep.round_id:
		1: return _round_1(w, slot, device, t)
		2: return _round_2(slot, t)
		4: return _round_4(slot, t)
	return _round_6(w, slot, t)


## Stack into a tower, tower-throw, then everyone runs for the goal.
func _round_1(w: World, slot: int, device: int, t: int) -> Vector3:
	if t >= 200:
		return _bot(w, w.players[slot], device)
	var me := w.players[slot]
	match slot:
		0:
			if t == 40 or t == 160:
				return Vector3(0, 0, GRAB)   # pick up P2, later throw the tower
		1:
			if t == 110:
				return Vector3(0, 0, GRAB)   # from P1's head, lift P3
		2:
			if t >= 60 and t < 105 and me.position.x - w.players[0].position.x > 50.0:
				return Vector3(-1, 0, 0)     # walk up next to P1
	return Vector3.ZERO


## P1 pauses (their own small menu: online the game plays on), P2's press must not close it, P1 closes
## it. Then P2 pauses and picks the last row, "Back to lobby" (pressed twice: it asks to confirm).
func _round_2(slot: int, t: int) -> Vector3:
	match slot:
		0:
			if t == 60 or t == 100:
				return Vector3(0, 0, InputFrame.PAUSE)
		2:
			if t >= 30 and t < 116:
				return Vector3(0, 0, InputFrame.STORAGE)  # (held: the small inventory, then its ring fills: the full one)
			if t == 124:
				return Vector3(0, 0, InputFrame.BACK)
		1:
			if t == 16:
				return Vector3(0, 0, InputFrame.PAUSE)
			if t >= 20 and t <= 52 and (t - 20) % 4 == 0:
				return Vector3(0, 1, 0)      # nine down: Game rules (past Chat, Achievements, Graphics, under Bots)
			if t == 56 or t == 62 or t == 70:
				return Vector3(0, 0, J)      # into it, PvP on... and off again
			if t == 76:
				return Vector3(0, 0, InputFrame.BACK)
			if t == 80 or t == 178 or t == 184:
				return Vector3(0, 0, J)
			if t == 130:
				return Vector3(0, 0, InputFrame.PAUSE)
			if t >= 134 and t <= 174 and (t - 134) % 4 == 0:
				return Vector3(0, 1, 0)      # menu down, eleven times (Resume, Inventory, Chat, Restart, Achievements, Controls, Bots, Graphics, Settings, Game rules, Drop out)
	return Vector3.ZERO


## Round 3: P1 walks to L1 and presses RT. Round 5: P2 and P3 wander off east, P1
## fast travels to the Start, east of L1, which would leave them out past the map's
## edge; then P1 pauses the map and picks the last option, "Back to lobby" (twice: it
## asks to confirm).
func _map_round(m: Node, slot: int, t: int) -> Vector3:
	match m.lockstep.round_id:
		3:
			if slot == 1 and (t == 10 or t == 40):
				return Vector3(0, 0, InputFrame.GRAB)
			if slot != 0:
				return Vector3.ZERO
			var p: MapPlayer = m.players[0]
			var target: Vector3 = m.map.cell_top(m.map.node_cell(m.map.node("L1")))
			var d := Vector2(target.x - p.global_position.x, target.z - p.global_position.z)
			if d.length() > 0.35:
				d = d.normalized()
				return Vector3(d.x, d.y, 0)  # move_y is the map's z (down the screen)
			if p.grounded() and not _grabbed:
				_grabbed = true
				return Vector3(0, 0, InputFrame.POUND)  # RT enters a level on the map
		5:
			var pause_at := FAST_TRAVEL_DONE + 10
			if slot == 1 and t >= OWN_INV_AT and t < OWN_INV_AT + 90:
				return Vector3(0, 0, InputFrame.STORAGE)  # (held: the small inventory, then its ring fills: the full one)
			if slot == 1 and t == OWN_INV_CHECK + 10:
				return Vector3(0, 0, InputFrame.BACK)
			if slot == 2:  # P3: Pause, down three times (Resume, Inventory, Chat), Shop: their own shop
				if t == OWN_INV_AT:
					return Vector3(0, 0, InputFrame.PAUSE)
				if t == OWN_INV_AT + 8 or t == OWN_INV_AT + 12 or t == OWN_INV_AT + 16:
					return Vector3(0, 1, 0)
				if t == OWN_INV_AT + 22:
					return Vector3(0, 0, J)
				if t == OWN_INV_CHECK + 10:
					return Vector3(0, 0, InputFrame.BACK)
			if slot != 0:  # (the guest's camera is turned right round: left on the stick walks them east)
				m.cam_yaw = PI
				if m.split.active and slot != 1:  # (P3's own window: turned the same)
					m._turn(slot, wrapf(PI - m.yaw_of(slot), -PI, PI))
				if t < FAST_TRAVEL_AT - 20 and m.players[slot].global_position.x < 17.0:
					var row: float = m.map.cell_top(Vector2i(8, 5 if slot == 1 else 3)).z  # (east along the rows with the seed, P2's, and the crown, P3's, at their ends)
					var dz: float = row - m.players[slot].global_position.z
					return Vector3(-1, -clampf(dz, -1.0, 1.0) if absf(dz) > 0.2 else 0.0, 0)
				return Vector3.ZERO
			if t >= FAST_TRAVEL_AT and t < FAST_TRAVEL_AT + 64:
				return Vector3(0, 0, InputFrame.PREV)  # (held: fast travel fills its ring first)
			if t == pause_at:
				return Vector3(0, 0, InputFrame.PAUSE)
			if t >= pause_at + 4 and t <= pause_at + 44 and (t - pause_at - 4) % 4 == 0:
				return Vector3(0, 1, 0)  # (eleven down: Resume, Inventory, Chat, Shop, Achievements, Controls, Bots, Graphics, Settings, Game rules, Drop out)
			if t == pause_at + 48 or t == pause_at + 54:
				return Vector3(0, 0, J)
	return Vector3.ZERO


## In L1 from the map: P1 pauses and picks the last row, "Back to map" (twice: it asks to confirm).
func _round_4(slot: int, t: int) -> Vector3:
	if slot == 0:
		if t == 60:
			return Vector3(0, 0, InputFrame.PAUSE)
		if t >= 64 and t <= 104 and (t - 64) % 4 == 0:
			return Vector3(0, 1, 0)  # (eleven down, past Chat, Achievements, Bots, Graphics and Drop out)
		if t == 100 + 8 or t == 106 + 8:
			return Vector3(0, 0, J)
	return Vector3.ZERO


## A desync forced on the guest only; after the guest leaves, P1 resumes the
## disconnect pause ("Resume" is the selected option).
func _round_6(w: World, slot: int, t: int) -> Vector3:
	if guest and t == 200 + w.lockstep.delay and not _perturbed:
		_perturbed = true
		w.players[0].position.x += 2.0   # local-only change, past what a correction mends (World.CORR_MAX_STEPS): hashes must disagree
	if slot == 0 and w.state == World.State.PAUSED and w._pause_by < 0 and t % 2 == 0:
		return Vector3(0, 0, J)
	return Vector3.ZERO


## Run right, hopping with full-height double jumps.
func _bot(w: World, p: Player, device: int) -> Vector3:
	if p.bubble:  # in a bubble: fly it to the nearest friend still playing, as a player would
		var near: Player = null
		for o in w.players:
			if o != p and not o.dead and (near == null or o.position.distance_to(p.position) < near.position.distance_to(p.position)):
				near = o
		if near != null:
			var to := (near.position + Vector2(0, -40) - p.position).normalized()
			return Vector3(to.x, to.y, 0)
	# a red flag (a bonus pipe past it) wants Grab: tap it while beside the pole
	for e in w.entities:
		if e.type == "goal_interact" and absf(e.position.x - p.position.x) < 40.0:
			var tap := not bool(_grab_held.get(device, false))
			_grab_held[device] = tap
			return Vector3(0, 0, InputFrame.GRAB if tap else 0)
	var held: bool = _jump_held.get(device, false)
	var want: bool
	# a gap just ahead (or under us): full jumps, held, so the hop doesn't land in it
	var feet := Vector2i(floori(p.position.x / Level.TILE), floori((p.position.y + Tuning.FEET_Y + 8.0) / Level.TILE))
	var gap := false
	for dx in range(0, 4):
		var below := false
		for dy in range(0, 4):
			if w.level.is_solid_cell(feet + Vector2i(dx, dy)):
				below = true
				break
		if not below:
			gap = true
			break
	if gap and p.velocity.y < 0.0:
		want = true                          # hold through the rise
	elif p.grounded or (p.velocity.y > -120.0 and p.jumps_used < p.max_jumps()):
		want = not held                      # tap: press now, release next tick
	else:
		want = held and p.velocity.y < 0.0   # keep holding while rising
	_jump_held[device] = want
	return Vector3(1, 0, InputFrame.RUN | (J if want else 0))
