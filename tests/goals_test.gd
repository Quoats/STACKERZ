extends Node

## Things to aim for: the day's challenges and team goals (Goals), kindness, Remix mode's twists and badges, Party
## Night from its first game to its podium in 2D and 3D, and the islands' visitors.
##   godot --headless --fixed-fps 60 --path . res://tests/goals_test.tscn

const L11 := "res://levels/w1_1.json"

var passed := 0
var failed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  " + what)


func _ready() -> void:
	if name != "GoalsRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "GoalsRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	_people(3)
	_days()
	_team()
	_saved()
	_kindness()
	_badges()
	_scores()
	await _twists()
	await _stacked()
	await _night()
	await _visitors()
	print("GOALS %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _people(n: int) -> void:
	Session.roster.clear()
	for i in n:
		Session.roster.append({slot = i, device = 100 + i, color = i * 2})


func _coins() -> Array:
	return range(3).map(func(i: int) -> int: return Session.coins_of(i))


func _day(d: String) -> void:
	Goals.today_is = d
	Goals.new_day()


func _days() -> void:
	Goals._blank()
	Goals.count("coins", 500)
	check(Goals.day == "" and Goals.daily == [0, 0, 0], "with no day set, nothing's asked and nothing counts")
	var kinds := {}
	var clash := false
	for i in 60:
		Goals.day = "2027-%02d-%02d" % [i / 28 + 1, i % 28 + 1]
		var t := Goals.today()
		kinds[str(t)] = true
		clash = clash or t[0][0] == t[1][0] or t[1][0] == t[2][0]
	check(kinds.size() > 20 and not clash, "the three are different ones day to day, never the same thing twice in a day (%d sets)" % kinds.size())
	Goals._blank()
	_day("2027-01-05")
	var three := Goals.today()
	var was := _coins()
	Goals.count(three[0][0], int(three[0][1]) - 1)
	check(int(Goals.daily[0]) == int(three[0][1]) - 1 and _coins() == was, "a challenge fills up, unpaid till it's done")
	Goals.count(three[0][0], 5)
	check(int(Goals.daily[0]) == int(three[0][1]) and range(3).all(func(i: int) -> bool: return _coins()[i] >= was[i] + Goals.DAILY_PAY[0]),
		"done: everyone's paid")
	was = _coins()
	Goals.daily[0] = three[0][1]
	var team_was: Array = Goals.team.duplicate(true)
	Goals.count("nothing", 50)
	check(_coins() == was and Goals.team == team_was, "...once, and other counts leave it be")
	_day("2027-01-04")
	check(Goals.day == "2027-01-05", "a clock turned back changes nothing")
	_day("2027-01-09")
	check(Goals.daily == [0, 0, 0] and Goals.team == team_was, "days missed cost nothing: three new ones, the team goals as they were")
	var s := Goals.state()
	Goals._blank()
	Goals.use_host(s)
	check(Goals.state() == s and Goals.borrowed, "a guest plays by the host's")
	_day("2027-03-01")
	check(Goals.day == "2027-01-09", "...and never by its own clock")
	Goals.use_host({day = 5, daily = "x", team = [[1], "y", [-4, -9]], met = {}, next = -2})
	check(Goals.team.size() == 3 and Goals.daily == [0, 0, 0] and Goals.met.is_empty(), "nonsense from a host is taken as nothing")
	Goals.borrowed = false


func _team() -> void:
	Goals._blank()
	_day("2027-01-05")
	var g := Goals.team_goal(int(Goals.team[0][0]))
	var was := _coins()
	var st := Session.stickers.size() if "stickers" in Session else 0
	Goals.count(g[0], int(g[1]))
	check(_coins()[2] >= was[2] + Goals.TEAM_PAY and int(Goals.team[0][0]) == 3 and int(Goals.team[0][1]) == 0,
		"a team goal filled pays everyone, and the next takes its place")
	check(not ("stickers" in Session) or Session.stickers.size() > st, "...with a sticker")
	check(int(Goals.team_goal(Goals.TEAM.size())[1]) == int(g[1]) * 2, "after the last they come round again, bigger")


## Written into the save with the achievements, and read back from it.
func _saved() -> void:
	var keep := Session.save_path
	Session.save_path = "user://goals_test.cfg"
	Session.persist = true
	Goals.load_save()
	check(Goals.day == Goals.date() and Goals.team.size() == 3 and Goals.team[0] == [0, 0], "a save with no goals yet starts with today's three and the first team goals")
	Goals.count(Goals.team_goal(1)[0], 7)
	Goals.meet(4)
	var s := Goals.state()
	Goals.flush()
	Achievements.flush()
	Goals._blank()
	Goals.load_save()
	check(Goals.state() == s and Goals.met == [4] and int(Goals.team[1][1]) == 7, "...and what's done is still there after loading it again (%s)" % str(Goals.state()))
	var purse := Session.wallets
	Session.wallets = {0: 7}  # (coins picked up one after another: written once, a moment later)
	Session.save_economy_soon()
	var cfg := ConfigFile.new()
	Session.load_cfg(cfg, Session.save_path)
	var early: Dictionary = cfg.get_value("economy", "wallets", {})
	PetGrowth.tick_save(1.0)
	PetGrowth.tick_save(1.1)
	cfg = ConfigFile.new()
	Session.load_cfg(cfg, Session.save_path)
	check(int(early.get(0, 0)) != 7 and int(cfg.get_value("economy", "wallets", {}).get(0, 0)) == 7 and not Session.economy_due, "coins are saved within a couple of seconds")
	Session.wallets = purse
	DirAccess.remove_absolute("user://goals_test.cfg")
	Session.persist = false
	Session.save_path = keep
	Goals._blank()


func _kindness() -> void:
	Goals.round_starts()
	var was := Session.coins_of(0)
	var n := float(Achievements.stats.get("kindness", 0.0))
	check(Goals.kind("pop", 0, 1, 100) and Session.coins_of(0) >= was + Goals.KIND_PAY, "a kind thing pays a little")
	check(not Goals.kind("pop", 0, 1, 200) and Goals.kind("pop", 0, 2, 200) and Goals.kind("pop", 0, 1, 100 + Goals.KIND_AGAIN),
		"...the same to the same friend only after a while")
	check(not Goals.kind("pop", 1, 1, 9000) and float(Achievements.stats.get("kindness", 0.0)) == n + 3.0, "...never to yourself")
	Session.roster[2].device = BotBrain.DEVICE
	if BotBrain.is_bot(int(Session.roster[2].device)):
		check(not Goals.kind("pop", 2, 0, 9000), "a bot isn't thanked")
	Session.roster[2].device = 102
	var got := false
	for t in Goals.CARRY_TICKS:
		got = Goals.carrying(1, 0, true, 9000 + t)
	check(got, "a friend carried along far enough is a kindness")
	Goals.round_starts()


func _badges() -> void:
	Session.remixes = {}
	check(Session.earn_remix(L11, "moon") and not Session.earn_remix(L11, "moon") and Session.earn_remix(L11, "icy"), "a badge for each twist, once")
	check(Session.has_remix(L11, "icy") and not Session.has_remix(L11, "giant") and Session.remix_count("moon") == 1, "...and it's known which")


func _scores() -> void:
	Session.night = {games = ["a", "b"], at = 0, points = {}}
	check(Session.score_night([1, 0, 2], [1]) == {1: 5, 0: 3, 2: 2}, "Party Night: 5, 3 and 2 for the places")
	Session.score_night([0, 2, 1], [0, 2])
	check(Session.night_order() == [0, 2, 1] and Session.night.points == {1: 7, 0: 8, 2: 7} or Session.night_order()[0] == 0, "...first place for each who shares it, and they add up")
	Session.night = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for kind: String in Session.NIGHT_KINDS:
		Session.night_kind = kind
		Session.night_rounds = 5
		var games: Array = Session.pick_night(rng).games
		var threes := games.filter(func(g: String) -> bool: return g.contains("_3d")).size()
		var set_ := {}
		for g: String in games:
			set_[g.replace("_3d", "")] = true
		check(games.size() == 5 and set_.size() == 5 and games.all(func(g: String) -> bool: return ResourceLoader.exists(g) or FileAccess.file_exists(g)),
			"a %s night: five different games" % kind)
		check(threes == 0 if kind == "2d" else threes == 5 if kind == "3d" else threes in [2, 3], "...in the right kind (%d in 3D)" % threes)
	Session.night_kind = "mix"


func _world(path: String, frames := 20) -> World:
	Session.play_path = path
	Session.from_map = false
	Session.race = false
	var w: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	for i in frames:
		await get_tree().physics_frame
	return w


func _bye(w: Node) -> void:
	w.queue_free()
	await get_tree().process_frame


func _twists() -> void:
	for path: String in [L11, "res://levels/blob_3d.json"]:
		for id: String in Remix.ids():
			Session.twist = id
			var w := await _world(path, 40)
			check(w.players.size() == 3 and w.hud._title.text != "", "%s runs with the twist \"%s\"" % [path.get_file(), id])
			await _bye(w)
	Session.twist = ""


func _stacked() -> void:
	_people(3)
	Session.twist = "stack"
	Session.remixes = {}
	var w := await _world(L11, 12)
	check(w.players[1].carrier == w.players[0] and w.players[2].carrier == w.players[1], "All in a stack: they start as one")
	var was := Session.coins_of(1)
	for p in w.players.duplicate():
		w.finish_player(p)
	for i in 5:
		await get_tree().physics_frame
	for i in 200:
		if w.state == World.State.RESULTS:
			break
		await get_tree().physics_frame
	check(w.state == World.State.RESULTS and w.stack_goal and Session.has_remix(L11, "stack") and Session.coins_of(1) >= was + Remix.BADGE_COINS,
		"the goal reached as a stack: the badge, and coins for everyone")
	await _bye(w)
	Session.twist = ""
	Session.play_path = ""


func _night() -> void:
	for path: String in ["res://levels/minigames/coin_rush.json", "res://levels/minigames/coin_rush_3d.json"]:
		_people(3)
		Session.night = {games = [path, path], at = 1, points = {0: 1, 1: 9, 2: 3}}
		var w := await _world(path, 10)
		var lines := w.minigame_result_lines()
		check(lines.any(func(l: Variant) -> bool: return str(l).contains("game 2 of 2")) and Session.night_order()[0] == 1, "%s: the night's points on its results" % path.get_file())
		var hud: Hud = w.section.get("hud") if w.section != null else w.hud
		var wins := float(Achievements.stats.get("night_wins", 0.0))
		var was := Session.coins_of(1)
		check(w.open_podium(hud) and not w.open_podium(hud), "...then the podium, once")
		check(hud.has_node("NightPodium") and float(Achievements.stats.get("night_wins", 0.0)) == wins + 1.0 and Session.coins_of(1) >= was + 60,
			"...with the winner's coins")
		for i in 90:
			await get_tree().process_frame
		await _bye(w)
		Session.night = {games = [path, path], at = 0, points = {}}
		w = await _world(path, 5)
		check(not w.open_podium(w.hud), "...and none between games")
		await _bye(w)
	Session.night = {}
	Session.play_path = ""


func _visitors() -> void:
	var where := {}
	var bad := 0
	for d in 28:
		Goals.day = "2027-02-%02d" % (d + 1)
		var t := MapVisitors.today()
		var all: Array = (t.runaway as Array) + [t.shop]
		bad += int(all[0] == all[1] or all.has(-1) or all[2] == all[0] or all[2] == all[1])
		for w: int in all:
			where[w] = true
	var ok_all := true
	Goals.day = "2027-04-01"
	for w in Session.WORLDS.size():
		var mm := MapData.load_file(str(Session.WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1))))
		ok_all = ok_all and MapVisitors.new(self, mm, -1).spot(1) != Vector3.INF
	check(ok_all and bad == 0 and where.size() == Session.WORLDS.size(), "three islands a day have a visitor, and every island gets its turn")
	var stage := Node3D.new()
	get_tree().root.add_child(stage)
	for w in Session.WORLDS.size():
		var path := str(Session.WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1)))
		var m := MapData.load_file(path)
		var spots := {}
		var ok := true
		for d in 10:
			Goals.day = "2027-04-%02d" % (d + 1)
			var v := MapVisitors.new(stage, m, -1)
			for salt in [1, 2]:
				var at := v.spot(salt)
				ok = ok and at != Vector3.INF
				spots[at] = true
		check(ok and spots.size() > 12, "%s: somewhere new and open to stand each day (%d places, %s)" % [path.get_file(), spots.size(), "all found" if ok else "one not found"])
	stage.free()
	# an island with a runaway, walked up to and caught
	Session.play_path = ""
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	Session.from_map = false
	for want in ["runaway", "shop"]:
		_people(3)
		for d in 28:
			Goals.day = "2027-05-%02d" % (d + 1)
			var t := MapVisitors.today()
			if (t.runaway as Array).has(0) if want == "runaway" else int(t.shop) == 0:
				break
		Goals.met = []
		var map: Node = load("res://scenes/map.tscn").instantiate()
		get_tree().root.add_child(map)
		for i in 30:
			await get_tree().physics_frame
		var v: MapVisitors = map.visitors
		if want == "runaway":
			check(not v.runaway.is_empty(), "World 1 has its runaway that day")
			if not v.runaway.is_empty():
				var p: MapPlayer = map.players[0]
				var from: Vector3 = v.runaway.at
				p.global_position = from + Vector3(2.5, MapPlayer.FEET, 0)
				var wet := false
				for i in 400:
					v.tick(1.0 / 60.0)
					var c: Vector2i = map.map.cell_of(v.runaway.at)
					wet = wet or not map.map.has_land(c.x, c.y) or map.map.is_pool(c.x, c.y)
					if i % 20 == 0:
						p.global_position = (v.runaway.at as Vector3) + Vector3(2.5, MapPlayer.FEET, 0)
				check(from.distance_to(v.runaway.at) > 4.0 and not wet, "...it runs from whoever comes near, and keeps to the land (%.1f)" % from.distance_to(v.runaway.at))
				var was := _coins()
				p.global_position = (v.runaway.at as Vector3) + Vector3(0.2, MapPlayer.FEET, 0)
				v.tick(1.0 / 60.0)
				check(v.runaway.is_empty() and Goals.met == [0] and range(3).all(func(i: int) -> bool: return _coins()[i] >= was[i] + MapVisitors.PAY),
					"...caught: coins for everyone, and it's gone for the day")
				check(MapVisitors.new(map, map.map, 0).runaway.is_empty(), "...not back till another day")
		else:
			check(v.shop_at != Vector3.INF, "World 1 has the travelling shopkeeper that day")
			if v.shop_at != Vector3.INF:
				var p: MapPlayer = map.players[0]
				p.global_position = v.shop_at + Vector3(0, MapPlayer.FEET, 0.6)
				p.input = InputFrame.make(0, 0, 0, InputFrame.GRAB)
				v.tick(1.0 / 60.0)
				check(map._own.is_open(p.slot) and not p.input.just(InputFrame.GRAB), "...Grab at the cart opens its shop, for that player")
				var shop := MapVisitors.Wares.new(map, 0)
				check(shop._current_items().size() >= 4 and shop.lines().size() > 4, "...with a few things in it")
				Session.set_coins(0, 5000) if Session.has_method("set_coins") else Session.add_coins(0, 5000)
				var it: Array = shop._current_items()[0]
				var had := Session.coins_of(0)
				var n := float(Achievements.stats.get("wares", 0.0))
				shop.step(InputFrame.make(0, 0, 0, InputFrame.JUMP))
				check(Session.coins_of(0) == had - int(it[3]) and float(Achievements.stats.get("wares", 0.0)) == n + 1.0, "...bought at its price (%s)" % str(it))
		await _bye(map)
	Goals.today_is = ""
	Goals._blank()
