extends Node

## Bot boss benchmark (not one of run_tests' suites; run it on its own):
##   godot --headless --fixed-fps 60 --path . res://tests/bot_bosses.tscn
## Each boss level: two bots in the arena with an idle player, for a while - first two at skill 9
## with Cautious on, then two at skill 2 - and how much of the boss each pair took off and how
## often they got hit. A good bot hurts the boss and rarely gets hurt; a poor one, the other way.

const LEVELS := ["w1_4", "w2_4", "w3_4", "w3_8", "roost_4", "w5_4", "w6_4", "w7_4", "w8_4", "w1_5", "w2_5", "w5_5", "w6_5", "w7_5", "w8_5"]
const SECONDS := 45.0
var results: Array = []


func _ready() -> void:
	if name != "BossRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "BossRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss="):
			only = a.get_slice("=", 1)
	for lv in LEVELS:
		if only != "" and lv != only:
			continue
		for setup in [[9, BotBrain.CAUTIOUS | BotBrain.HELPER], [2, BotBrain.HELPER]]:
			await _fight(lv, setup[0], setup[1])
	print("BOSSBENCH ---------------------------------------------")
	for r in results:
		print("BOSSBENCH %-8s skill %d: boss hp %d -> %d   bot hits %d   (%.0fs)" % r)
	get_tree().quit()


func _fight(lv: String, skill: int, traits: int) -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in 2:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = 2 + i, bot_skill = skill, bot_traits = traits})
	Session.levels_override.assign(["res://levels/%s.json" % lv])
	Session.level_index = 0
	var world: World = load("res://scenes/world.tscn").instantiate()
	world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
	get_tree().root.add_child(world)
	for i in 20:
		await get_tree().physics_frame
	var arenas := world.entities.filter(func(e: Entity) -> bool: return e.type == "arena")
	if arenas.is_empty():
		world.queue_free()
		return
	var arena: Entity = arenas[0]
	for k in world.players.size():
		world.players[k].place(arena.rect.get_center() + Vector2(-arena.rect.size.x * 0.3 + k * 60.0, arena.rect.size.y * 0.3), false)
	for i in 300:
		await get_tree().physics_frame
		if world.boss_intro > 0.0:
			break
	world.boss_intro = 0.02
	await get_tree().physics_frame
	var boss: Entity = null
	var bosses: Array = []
	for e in world.entities:
		if e is Entity and e.type.begins_with("boss_"):
			boss = e
			bosses.append(e)
	var hp0 := _hp(bosses)
	var hits0 := BotTactics.learned().y
	var wary0: Dictionary = BotTactics._wary.duplicate()
	var t := 0.0
	while t < SECONDS:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		world.players[0].invuln = 1.0  # (the idle player isn't who's being measured)
		if OS.get_cmdline_user_args().has("--trace") and skill == 9 and int(t * 60.0) % 15 == 0 and boss != null:
			var b := world.players[2 if OS.get_cmdline_user_args().has("--second") else 1]
			var plan := BotTactics.boss_plan(b, world, boss)
			print("TRACE t%.2f st %d boss %s top %.0f | bot %s g %s in %.0f,%d | mode %s at %s %s" % [t, int(boss.get("state")), str(boss.position.round()), boss.hit_rect().position.y, str(b.position.round()), b.grounded, b.input.move_x, b.input.held, plan.mode, str(plan.at.round()), ("back %s riders %d pound %d | other %s g %s pound %d" % [boss.call("on_back", b), (boss.call("riders") as Array).size(), b.pound, str(world.players[2].position.round()), world.players[2].grounded, world.players[2].pound]) if boss.type == "boss_dragon" else ""])
		if _hp(bosses) <= 0:
			break
	var hp1 := _hp(bosses)
	results.append([lv, skill, hp0, hp1, BotTactics.learned().y - hits0, t])
	var why: Array = []
	for k in BotTactics._wary:
		var n := int(BotTactics._wary[k]) - int(wary0.get(k, 0))
		if n > 0:
			why.append("%s x%d" % [k, n])
	print("BOSSWHY %s skill %d: %s" % [lv, skill, ", ".join(why)])
	Session.levels_override.clear()
	world.queue_free()
	await get_tree().process_frame


## Every boss's hp left, added up (a duo arena has two).
func _hp(bosses: Array) -> int:
	var n := 0
	for b in bosses:
		if is_instance_valid(b) and b.alive and not b.dying:
			n += int(b.get("hp"))
	return n
