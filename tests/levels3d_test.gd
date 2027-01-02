extends Node

## 3D levels as levels of their own: a 3D-only level's file has no side-on part (Level.three_only), Race
## can pick the islands' 3D levels (their numbers come after the campaign's: Session.race_count) and plays
## one with its goal flag as the finish line (MapGame "race"), and a world's Speedrun runs its levels in
## island order, 3D ones too (Session.world_run).
##   godot --headless --fixed-fps 60 --path . res://tests/levels3d_test.tscn

var passed := 0
var failed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  " + what)


func _ready() -> void:
	if name != "Levels3DRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "Levels3DRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	_format()
	_numbers()
	_speedrun_order()
	_party_pieces()
	await _race()
	await _hud_bar()
	print("LEVELS3D %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _format() -> void:
	var raw: Dictionary = Content.json("res://levels/blob_3d.json")
	check(not raw.has("tiles") and not raw.has("entities"), "a 3D level's file has no side-on part")
	var lv := Level.from_dict(raw)
	check(lv.three_only() and lv.width == Level.LANDING_W, "...it loads with its landing made, and is 3D only")
	var d := lv.to_dict()
	check(not d.has("tiles") and d.has("sections") and str(d.start_section) == "main", "...and saves without one again")
	var text := preload("res://scripts/ui/editor.gd").format_level(d)
	var back: Variant = JSON.parse_string(text)
	check(back is Dictionary and not (back as Dictionary).has("tiles") and (back as Dictionary).has("sections"),
		"the editor's file writer writes it as good JSON, 3D only")
	var fresh := Level.from_dict(Level.blank_3d("snow"))
	add_child(fresh)
	check(fresh.three_only(), "New 3D level is 3D only")
	var cells: Array[Vector2i] = [Vector2i(5, 5)]
	fresh.set_cells(cells, "#")
	check(not fresh.three_only() and fresh.to_dict().has("tiles"), "painting its landing gives it a side-on part (saved)")
	lv.free()
	fresh.free()


func _numbers() -> void:
	var three := Session.island_levels()
	check(three.has("res://levels/blob_3d.json") and three.has("res://levels/skeleton_3d.json"),
		"the islands' 3D levels are listed (%d)" % three.size())
	check(not three.has(Session.SECRET_LEVEL), "...not the vault")
	var i := Session.index_of_path("res://levels/blob_3d.json")
	check(i >= Session.LEVELS.size() and i < Session.race_count(), "...numbered after the campaign's levels")
	check(Session.level_path(i) == "res://levels/blob_3d.json" and Session.world_of_level(i) == 0, "...and that number plays it, in World 1")
	check(Session.level_label(i) == "1-6", "...labelled by its island number (%s)" % Session.level_label(i))
	check(Session.map_for_level(i) == "res://maps/world_1.json", "...on World 1's island")


func _speedrun_order() -> void:
	var run := Session.world_run(0)
	var a := run.find("res://levels/w1_4.json")
	check(a >= 0 and a + 1 < run.size() and str(run[a + 1]) == "res://levels/blob_3d.json",
		"World 1's Speedrun goes 1-4 then the 3D 1-5 %s" % str(run))
	check(not run.has(Session.SECRET_LEVEL) and run.size() >= Session.WORLDS[0].levels.size(), "...every campaign level, not the vault")
	var w: World = load("res://scenes/world.tscn").instantiate()
	Session.level_index = Session.index_of_path("res://levels/w1_4.json")
	check(w._speedrun_next() == Session.index_of_path("res://levels/blob_3d.json"), "...the run's next level after 1-4 is 1-5 (3D)")
	Session.level_index = Session.index_of_path("res://levels/blob_3d.json")
	check(w._speedrun_next() == Session.index_of_path("res://levels/w1_5.json"), "...and after it, 1-6 (%d, want %d)" % [w._speedrun_next(), Session.index_of_path("res://levels/w1_5.json")])
	w.free()
	Session.level_index = 0


## The Creator's Party pieces: a 3D party world's spawns, hills, coins, gates, blocks and race route are entities
## the Island Editor places and moves (not the level editor), MapGame takes them in, and saving keeps them.
func _party_pieces() -> void:
	var party := Catalog.sorted_types_in("Party")
	check(party.size() == 6 and party.all(func(t: String) -> bool: return bool(Catalog.TYPES[t].get("map_only", false)) == (t != "party_hill")),
		"the Party group: six pieces, the islands' own (not the level editor's) but the hill, the Hill Zone in 2D %s" % str(party))
	var lv: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/minigames/battle_meadow_3d.json"))
	var sec: Dictionary = lv.sections.main
	var md := MapData.from_dict(sec, "")
	var spawns := (md.entities.filter(func(e: Dictionary) -> bool: return str(e.type) == "party_spawn")).size()
	check(spawns >= 8 and not sec.game.has("spawns"), "a party world's spawns are Party pieces in it (%d)" % spawns)
	md.entities.append({"type": "party_spawn", "cell": [13, 13]})
	md.entities.append({"type": "party_block", "cell": [12, 12], "w": 2, "d": 1, "kind": "crumble", "over": 2.0, "thick": 0.5, "top": -1000.0})
	var g := MapGame.with_pieces(sec.game, md)
	var mid := md.cell_top(Vector2i(13, 13))
	var found := (g.spawns as Array).any(func(v: Array) -> bool: return absf(float(v[0]) - mid.x) < 0.01 and absf(float(v[1]) - mid.y) < 0.01)
	var hi := maxf(md.cell_top(Vector2i(12, 12)).y, md.cell_top(Vector2i(13, 12)).y)
	var blk: Array = (g.blocks as Array).back()
	check(found and int(blk[0]) == 12 and int(blk[2]) == 2 and str(blk[6]) == "crumble" and absf(float(blk[5]) - hi - 2.0) < 0.01
		and absf(float(blk[5]) - float(blk[4]) - 0.5) < 0.01,
		"a placed spawn starts someone there, a placed block sits its height over the ground under it")
	var back := MapData.from_dict(md.to_dict(), "")
	check(back.entities.size() == md.entities.size() and back.extra.has("game"), "...and saving keeps every piece and the game's own settings")


## A 3D level played as itself: its top bar as an island's (the globe, "WORLD 1 : <island> - <level>", the compass).
func _hud_bar() -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	Session.race = false
	Session.play_path = ""
	Session.from_map = false
	Session.level_index = Session.index_of_path("res://levels/blob_3d.json")
	var world: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	for i in 12:
		await get_tree().physics_frame
	var sec: Node = world.section
	var hud: Hud = sec.get("hud") if sec != null else null
	check(hud != null and hud._title.text.begins_with("WORLD 1 : %s - " % str(Session.WORLDS[0].name)),
		"a 3D level's title reads as an island's: WORLD 1 : <island> - <level> (%s)" % (hud._title.text if hud != null else "-"))
	check(hud != null and hud._title_icon.get_child(0) is Control and hud._title_icon.get_child(0) != hud._title,
		"...with its island's globe in front")
	check(sec != null and (sec.get("_card_compass") as Dictionary).size() == 1, "...and the compass on the player's card")
	check(world.rescue_kinds.size() == world.rescue_total, "the level knows which sprout is in each of its cages (%d)" % world.rescue_total)
	world.queue_free()
	Session.level_index = 0
	await get_tree().process_frame


func _race() -> void:
	Session.roster.clear()
	for i in 2:
		Session.roster.append({slot = i, device = 100 + i, color = i * 3})
	Session.race = true
	Session.play_path = ""
	Session.from_map = false
	Session.level_index = Session.index_of_path("res://levels/clover_climb_3d.json")
	if Session.level_index < 0:  # (the sample isn't on an island: race the first 3D level there is)
		Session.level_index = Session.LEVELS.size()
	var world: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	for i in 10:
		await get_tree().physics_frame
	var sec: Node = world.section
	var game: MapGame = sec.get("game") if sec != null else null
	check(game != null and game.mode == "race", "Race on a 3D level plays it in 3D with the race on (%s)" % Session.level_path())
	if game == null:
		world.queue_free()
		Session.race = false
		await get_tree().process_frame
		return
	var a: MapPlayer = sec.players[0]
	var b: MapPlayer = sec.players[1]
	var home := b.global_position
	b.global_position = a.global_position + Vector3(40.0, 0.0, 0.0)  # (on one machine: splitscreen)
	for i in 3:
		await get_tree().process_frame
	var sp: MapSplit = sec.split
	check(sp.active and sp.cells.size() == 2, "a 3D level's part: two players have a window each")
	b.global_position = home
	sec.reach_goal(b)
	check(world.minigame.finish == [b.slot] and float(world.minigame.scores.get(b.slot, 0.0)) == Minigame.RACE_POINTS[0] and b.out,
		"the goal flag is the finish line: first across scores first place, and is done")
	check(world.section == sec and not game.over, "...and the race runs on for the rest")
	for i in 3:
		await get_tree().physics_frame
	check(world.minigame.race_left > 0.0, "...who now have a few seconds left")
	sec.reach_goal(a)
	for i in 3:
		await get_tree().physics_frame
	check(game.over and world.minigame.finish == [b.slot, a.slot], "everyone across: the race is over, in that order")
	world.queue_free()
	Session.race = false
	Session.level_index = 0
	await get_tree().process_frame
