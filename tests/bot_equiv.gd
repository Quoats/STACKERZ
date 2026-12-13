extends Node

## Do the level bots still decide exactly the same? (not one of run_tests' suites; run it on its own, headless):
##   godot --headless --fixed-fps 60 --path . res://tests/bot_equiv.tscn
## A few levels with 24 players - one person standing still, 23 bots with every trait and skill mixed in - for
## TICKS ticks each; every bot's input each tick goes into a digest per level (and the time the bots took).
## Run it before and after a change to the bots' code: the same digests mean the same choices, tick for tick.

const LEVELS := ["w1_1", "w3_4", "w6_2", "w2_4", "w5_5", "w7_2"]
const TICKS := 900
const TRAITS := [BotBrain.HELPER, BotBrain.PROTECTOR, BotBrain.HUNTER, BotBrain.COLLECTOR, BotBrain.SPEEDRUNNER,
	BotBrain.CLOWN, BotBrain.CAUTIOUS, BotBrain.DAREDEVIL, BotBrain.HELPER | BotBrain.PROTECTOR | BotBrain.WARPS,
	BotBrain.HUNTER | BotBrain.COLLECTOR, BotBrain.AGGRESSIVE, BotBrain.RIVAL]


func _ready() -> void:
	if name != "EquivRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "EquivRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings["mini_pause"] = false
	var all := ""
	for lv in LEVELS:
		var r: Array = await _level(lv)
		print("EQUIV %-6s digest %s   bots %.3f ms a tick" % [lv, r[0], r[1]])
		all += r[0]
	print("EQUIV all %s" % all.md5_text())
	get_tree().quit()


func _level(lv: String) -> Array:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in 23:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = (i + 1) % Session.COLORS.size(),
			bot_skill = 1 + i % 9, bot_traits = TRAITS[i % TRAITS.size()]})
	Session.levels_override.assign(["res://levels/%s.json" % lv])
	Session.level_index = 0
	var world: World = load("res://scenes/world.tscn").instantiate()
	# the person walks right in bursts and jumps now and then (so the bots follow, help and lift)
	world.input_provider = func(slot: int, t: int) -> Vector3:
		if slot != 0:
			return Vector3.ZERO
		var walk := 1.0 if (t / 180) % 3 != 2 else 0.0
		return Vector3(walk, 0.0, InputFrame.JUMP if t % 97 < 12 else 0)
	get_tree().root.add_child(world)
	await get_tree().physics_frame
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	World.laps.clear()
	World.laps_on = true
	for i in TICKS:
		await get_tree().physics_frame
		var row := PackedFloat64Array()
		for p: Player in world.players:
			row.append_array([p.slot, p.input.move_x, p.input.move_y, p.input.held, p.position.x, p.position.y])
		ctx.update(row.to_byte_array())
	World.laps_on = false
	var bots := float(World.laps.get("input + bots", 0)) / 1000.0 / TICKS
	if OS.get_cmdline_user_args().has("--prof"):
		_profile(world)
	var prof: Variant = load("res://scripts/game/bot_brain.gd").get("PROF")
	if prof is Dictionary:
		var ks: Array = (prof as Dictionary).keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return int(prof[a]) > int(prof[b]))
		var line := "TIME %s:" % lv
		for k: String in ks:
			line += "  %s %.3f" % [k, int(prof[k]) / 1000.0 / TICKS]
		print(line)
		(prof as Dictionary).clear()
	world.queue_free()
	await get_tree().process_frame
	return [ctx.finish().hex_encode(), bots]


## (--prof) Each of the bots' lookups on its own, once for every bot, many times over: what one round costs.
func _profile(w: World) -> void:
	var B := BotBrain
	var cases := {
		"think (whole)": func(p: Player) -> void: B.think(p, w),
		"_leader": func(p: Player) -> void: B._leader(w, p),
		"_place_in_line": func(p: Player) -> void: B._place_in_line(p, w),
		"_mate_in_bubble": func(p: Player) -> void: B._mate_in_bubble(p, w),
		"_arena_boss": func(p: Player) -> void: B._arena_boss(p, w),
		"_boss_near": func(p: Player) -> void: B._boss_near(p, w),
		"_enemy_near guard": func(p: Player) -> void: B._enemy_near(w.players[0].position, w, B.GUARD_REACH, p),
		"_enemy_near hunt": func(p: Player) -> void: B._enemy_near(p.position, w, B.HUNT_REACH, p),
		"_coin_near": func(p: Player) -> void: B._coin_near(p, w),
		"_red_flag": func(p: Player) -> void: B._red_flag(w),
		"_nearest_enemy": func(p: Player) -> void: B._nearest_enemy(p, w, 1.0),
		"_shot_at": func(p: Player) -> void: B._shot_at(p, w),
		"_blocked": func(p: Player) -> void: B._blocked(p, w, 1.0),
		"_danger_coming": func(p: Player) -> void: B._danger_coming(p, w),
		"_friend_ahead": func(p: Player) -> void: B._friend_ahead(p, w, 1.0),
		"_floor_below": func(p: Player) -> void: B._floor_below(p, w),
		"_catcher": func(p: Player) -> void: B._catcher(p, w),
		"_foe_for": func(p: Player) -> void: B._foe_for(p, w),
		"_rival_near": func(p: Player) -> void: B._rival_near(p, w, w.players[0]),
		"_is_nearest_bot": func(p: Player) -> void: B._is_nearest_bot(p, w, w.players[0]),
		"_switch_near": func(p: Player) -> void: B._switch_near(p, w, w.players[0]),
		"looks_now": func(p: Player) -> void: BotTactics.looks_now(p, w),
		"dodge": func(p: Player) -> void: BotTactics.dodge(p, w, Vector3(1, 0, 0), [], null),
	}
	var rounds := 40
	var out := []
	for k: String in cases:
		var f: Callable = cases[k]
		var t0 := Time.get_ticks_usec()
		for r in rounds:
			for p: Player in w.players:
				if p.slot != 0:
					f.call(p)
		out.append([(Time.get_ticks_usec() - t0) / 1000.0 / rounds, k])
	out.sort()
	out.reverse()
	for row: Array in out:
		print("PROF   %-20s %.3f ms for all 23 bots" % [row[1], row[0]])
