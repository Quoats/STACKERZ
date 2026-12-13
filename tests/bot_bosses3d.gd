extends Node

## Bot boss benchmark in 3D (not one of run_tests' suites; run it on its own):
##   godot --headless --fixed-fps 60 --path . res://tests/bot_bosses3d.tscn [-- --boss=blob_3d]
## Each 3D boss level (tools/make_3d_boss_levels.py): two bots shut in its arena with an idle player, for a
## while - first at skill 9 with Cautious on, then at skill 2 - and how much of the boss they took off and
## how often they got hit (MapBossBot). The idle player can't be hurt (it isn't who's being measured).

const LEVELS := ["blob_3d", "chicken_3d", "golem_3d", "phantom_3d", "skeleton_3d", "dragon_3d", "bull_3d",
	"captain_3d", "pharaoh_3d", "ufo_3d"]
const SECONDS := 50.0
var results: Array = []


func _ready() -> void:
	if name != "BossRunner3D":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "BossRunner3D"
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
	print("BOSS3D ---------------------------------------------")
	for r in results:
		print("BOSS3D %-12s skill %d: boss hp %d -> %d   bot hits %d   (%.0fs)" % r)
	get_tree().quit()


func _fight(lv: String, skill: int, traits: int) -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in 2:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = 2 + i, bot_skill = skill, bot_traits = traits})
	Session.play_path = "res://levels/%s.json" % lv
	var world: World = load("res://scenes/world.tscn").instantiate()
	world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
	get_tree().root.add_child(world)
	for i in 30:
		await get_tree().physics_frame
	var sec: Node = world.section
	if sec == null or sec.arenas.list.is_empty():
		print("BOSS3D %s: no arena" % lv)
		world.queue_free()
		Session.play_path = ""
		return
	var a: Dictionary = sec.arenas.list[0]
	var rect: Rect2 = a.rect
	var boss: MapEnemies.Foe = a.boss
	var at := Vector3(rect.get_center().x, 0, rect.end.y - 3.0)
	for q: MapPlayer in sec.players:
		q.global_position = sec.map.cell_top(sec.map.cell_of(at)) + Vector3((q.slot - 1) * 1.5, 1.0, 0)
	for i in 400:
		await get_tree().physics_frame
		if not sec.arenas.holding() and int(a.state) == MapArenas.SHUT:
			break
	var hp0 := boss.hp
	var hits := 0
	var was := {}
	var t := 0.0
	while t < SECONDS:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		var idle: MapPlayer = sec.players[0]
		idle.invuln = 1.0
		for q: MapPlayer in sec.players:
			if q.slot == 0:
				continue
			var hurt: bool = q.invuln > 0.5 or q.bubble
			if hurt and not was.get(q.slot, false):
				hits += 1
			was[q.slot] = hurt
		if OS.get_cmdline_user_args().has("--trace") and skill == 9 and int(t * 60.0) % 30 == 0:
			var b: MapPlayer = sec.players[2 if OS.get_cmdline_user_args().has("--second") else 1]
			var plan := MapBossBot._plan(b, sec, boss)
			print("STATE mode %d vel %s carrier %s carried %s plan %s wall %s onwall %s bubble %s ladder %s frozen? %s jumps %d" % [b.mode, str(b.velocity.snapped(Vector3.ONE * 0.1)), b.carrier != null, b.carried != null, b.bot_plan, str(b.wall_normal), b.walled(), b.bubble, b.get("ladder") != null, b.get("frozen"), b.jumps_used])
			print("TRACE t%.1f ph %d boss %s floor %.1f | bot %s fl %s in %.1f,%.1f,%d | %s back %s" % [t, boss.phase,
				str(boss.at.snapped(Vector3.ONE * 0.1)), sec.enemies._ground(boss.home), str(b.global_position.snapped(Vector3.ONE * 0.1)),
				b.grounded(), b.input.move_x, b.input.move_y, b.input.held, plan.mode, "%s top %.1f riders %d" % [str(MapBosses.on_back(boss, b)), MapBosses.back_top(boss), MapBosses._riders(sec.enemies, boss).size()] if boss.type == "boss_dragon" else ""])
		if not boss.alive:
			break
	results.append([lv, skill, hp0, boss.hp if boss.alive else 0, hits, t])
	Session.play_path = ""
	world.queue_free()
	await get_tree().process_frame
