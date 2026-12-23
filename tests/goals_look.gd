extends Node

## A look at the goals, Remix, Party Night and visitors screens in the browser (not one of run_tests' suites):
##   python tools/web_bench.py --scene=res://tests/goals_look.tscn   then each window.__shot is a picture to take (window.__next goes on).
## `?p=8`: how many people; `?x=phone`: phone settings.

var many := 4


func _ready() -> void:
	if name != "Look":
		var r := Node.new()
		r.set_script(get_script())
		r.name = "Look"
		get_tree().root.add_child.call_deferred(r)
		return
	get_viewport().transparent_bg = false
	get_window().transparent = false
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	var q := str(JavaScriptBridge.eval("location.search", true))
	for n in range(1, 9):
		if q.contains("p=%d" % n):
			many = n
	if q.contains("phone"):
		for k in Session.PHONE_DEFAULTS:
			Session.settings[k] = Session.PHONE_DEFAULTS[k]
	_day_with("runaway")
	Goals.daily[0] = Goals.today()[0][1]
	Goals.daily[1] = int(Goals.today()[1][1]) / 2
	Goals.team[0][1] = 9
	for k in 6:
		Session.stats[Session.level_path(k)] = {"medals": 7, "best": 30.0}
	Session.earn_remix(Session.level_path(0), "moon")
	Session.earn_remix(Session.level_path(2), "moon")
	if not q.contains("only=") or q.contains("only=lobby"):
		await _lobby()
	if not q.contains("only=") or q.contains("only=twist"):
		await _twist("giant")
		await _twist("stack")
		await _twist("giant", "res://levels/blob_3d.json")
	if not q.contains("only=") or q.contains("only=night2d"):
		await _podium("res://levels/minigames/coin_rush.json")
	if not q.contains("only=") or q.contains("only=night3d"):
		await _podium("res://levels/minigames/coin_rush_3d.json")
	if not q.contains("only=") or q.contains("only=runaway"):
		await _island("runaway")
	if not q.contains("only=") or q.contains("only=shop"):
		await _island("shop")
	JavaScriptBridge.eval("window.__shot = 'done'", true)


func _day_with(want: String) -> void:
	for d in 28:
		Goals.day = "2027-05-%02d" % (d + 1)
		var t := MapVisitors.today()
		if (t.runaway as Array).has(0) if want == "runaway" else int(t.shop) == 0:
			return


func _people() -> void:
	Session.roster.clear()
	for i in many:
		Session.roster.append({slot = i, device = 100 + i, color = i * 2, hat = i})


func shot(key: String, wait := 40) -> void:
	for i in wait:
		await get_tree().process_frame
	JavaScriptBridge.eval("window.__shot = '%s'" % key, true)
	while str(JavaScriptBridge.eval("String(window.__next)", true)) != key:
		await get_tree().process_frame


func _lobby() -> void:
	var lb: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	for i in 5:
		await get_tree().process_frame
	for i in mini(many, 4):
		Net.add_bot()
	Session.remix = true
	lb._refresh()
	await shot("lobby_remix", 90)
	lb._open_level_picker(0)
	await shot("remix_picker")
	lb._end_pad_menu()
	await get_tree().process_frame
	Session.remix = false
	Session.party_night = true
	lb._refresh()
	await shot("lobby_night")
	lb._open_night_menu(0)
	await shot("night_menu")
	Session.party_night = false
	lb.queue_free()
	await get_tree().process_frame


func _twist(id: String, path := "res://levels/w1_1.json") -> void:
	_people()
	Session.twist = id
	Session.play_path = path
	var w: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	await shot("twist_" + id + ("_3d" if path.contains("_3d") else ""), 260)
	if id == "stack":
		w._results_t = 1e6
		for p in w.players.duplicate():
			w.finish_player(p)
		while w.state != World.State.RESULTS:
			await get_tree().process_frame
		await shot("remix_results", 60)
	Session.twist = ""
	Session.play_path = ""
	w.queue_free()
	await get_tree().process_frame


func _podium(path: String) -> void:
	_people()
	Session.night = {games = [path, path], at = 1, points = {0: 4, 1: 9, 2: 6, 3: 2, 4: 3}}
	Session.play_path = path
	var w: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	for i in 60:
		await get_tree().process_frame
	var hud: Hud = w.section.get("hud") if w.section != null else w.hud
	var tag := "3d" if w.section != null else "2d"
	hud.show_panel("RESULTS", w.minigame_result_lines())
	w._results_t = 1e6
	if w.section != null:
		w.section.set("_game_results_t", 1e6)
	await shot("night_results_" + tag, 60)
	w.open_podium(hud)
	await shot("podium_" + tag, 170)
	Session.night = {}
	Session.play_path = ""
	w.queue_free()
	await get_tree().process_frame


func _island(want: String) -> void:
	_people()
	_day_with(want)
	Goals.met = []
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	var m: Node = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(m)
	for i in 60:
		await get_tree().process_frame
	await shot("arrive_" + want, 60)
	for t: Node in m.hud._toasts.get_children():
		t.free()
	var v: MapVisitors = m.visitors
	var at: Vector3 = v.runaway.at if want == "runaway" else v.shop_at
	if want == "runaway":
		v.runaway.rest = 1e6
	for i in m.players.size():
		m.players[i].global_position = at + Vector3(-1.5 + i * 0.8, MapPlayer.FEET + 0.1, 2.6 if want == "runaway" else 2.2)
	await shot(want, 90)
	if want == "shop":
		m._own.open(MapVisitors.Wares.new(m, 0))
		await shot("shop_menu")
		m._own.close_all()
		for i in many:
			m._own.open(Awards.new(m, i))
		await shot("goals_split")
		m._own.close_all()
		m._open_menu(Awards.new(m, 0))
		await shot("goals_full")
	m.queue_free()
	await get_tree().process_frame
