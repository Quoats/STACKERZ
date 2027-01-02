extends Node

## A look at the Bots page, a bot's inventory, the achievements and a five-way split's shops in the browser (not one of
## run_tests' suites), as goals_look.gd:
##   python tools/web_bench.py --scene=res://tests/bots_look.tscn   then each window.__shot is a picture to take (window.__next goes on).
## `?only=bots` / `things` / `awards` / `shops`; `?x=phone`: phone settings.

const NAMES := ["Robin", "Sky", "Alex"]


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
	if q.contains("phone"):
		for k in Session.PHONE_DEFAULTS:
			Session.settings[k] = Session.PHONE_DEFAULTS[k]
	_save()
	var all := not q.contains("only=")
	if all or q.contains("only=bots") or q.contains("only=things"):
		await _lobby(all or q.contains("only=bots"), all or q.contains("only=things"))
	if all or q.contains("only=list"):
		await _bot_list()
	if all or q.contains("only=door"):
		await _door()
	if all or q.contains("only=card"):
		await _place_cards()
	if all or q.contains("only=wheel"):
		await _wheel()
	if all or q.contains("only=awards"):
		await _awards()
	if all or q.contains("only=shops"):
		await _shops()
	if all or q.contains("only=ten"):
		await _ten()
	if all or q.contains("only=stack"):
		await _stacks()
	JavaScriptBridge.eval("window.__shot = 'done'", true)


## A level 10 bot's pages: what it learned, its locks, and a trait that can't go with the rest.
func _ten() -> void:
	var lb: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	for i in 5:
		await get_tree().process_frame
	Net.lobby_input(40, Net.JOIN)
	for b: Array in [["Rusty", 4], ["Moss", 11]]:
		Net.add_bot()
		Net.lobby[-1].name = b[0]
		Net.lobby[-1].color = b[1]
	var t := BotBrain.HELPER | BotBrain.CLOWN | BotBrain.TIMID | BotBrain.WARPS
	Net.set_bot(1, 0, 9, t, 17, "1/%d/%d/3:5" % [t, BotBrain.HELPER | BotBrain.WARPS])
	lb._refresh()
	lb._open_bots_shortcut()
	await get_tree().process_frame
	var panel: BotsPanel = lb.get_node("BotsPanel")
	panel.rebuild()
	lb._center_bots()
	await shot("ten_list", 12)
	panel.show_bot(1)
	for k in BotsPanel.TABS.size():
		panel._show_tab(k)
		await get_tree().process_frame
		lb._nav._pick(panel.nav_start())
		await shot("ten%d" % k, 12)
	lb.queue_free()
	await get_tree().process_frame


## The swirl, a stack's name, a busy bot's glow and a stack going down a pipe: on an island and in a level.
func _stacks() -> void:
	_crew(1, 5)
	Session.roster[0].color = 9
	var m := await _isle()
	for k in 3:
		Vfx.event(&"respawn", m.players[0].global_position, m.players[0].color)
		await shot("swirl3d_%d" % k, 5 + k * 5)
	for i in [1, 2]:
		MapStacking.attach(m.players[i], MapStacking.top_of(m.players[0]), 0.0)
	_hold(m, [1, 2, 3, 4])
	await shot("name3d", 40)
	m.players[1].busy_t = 100
	m.players[1].set(&"busy_on", true)
	await shot("busy3d", 8)
	m.queue_free()
	await get_tree().process_frame
	Session.level_index = 0
	var w: Node = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	for i in 130:
		await get_tree().process_frame
	for k in 3:
		Vfx.event(&"respawn", w.players[0].position + Vector2(60, -20), w.players[0].color)
		await shot("swirl2d_%d" % k, 5 + k * 5)
	for i in [1, 2]:
		Stacking.attach(w.players[i], Stacking.top_of(w.players[0]), 0.0)
	await shot("name2d", 20)
	w.players[1].busy_t = 100
	w.players[1].set(&"busy_on", true)
	await shot("busy2d", 6)
	w.queue_free()
	await get_tree().process_frame


## The bot command wheel over your card, a stack moving as one, and who takes a command.
func _wheel() -> void:
	_crew(1, 5)
	var m := await _isle()
	const DEV := 7
	for kind: String in ["coins", "stack_all"]:
		WheelInput._st[DEV] = {"kind": "bots", "phase": "open", "from": 0, "aim": Vector2.ZERO, "n": WheelInput.BOT_KINDS.size(), "sel": WheelInput.BOT_KINDS.find(kind)}
		var w := PowerWheel.new(m.hud, 0, DEV, "bots")
		m.hud.add_mini(w)
		await shot("wheel_" + kind, 30)
		w.queue_free()
		WheelInput._st.erase(DEV)
	Session.settings.teams = true
	for i in Session.roster.size():
		Session.roster[i].team = [1, 2, 2, 4, 9, 5][i]
	for i in [1, 2]:
		MapStacking.attach(m.players[i], MapStacking.top_of(m.players[0]), 0.0)
	MapStacking.attach(m.players[4], m.players[3], 0.0)
	_hold(m, [1, 2, 3, 4])
	await shot("teams", 40)
	for i in [1, 2, 4]:
		MapStacking.detach(m.players[i], Vector3.ZERO)
	Session.settings.teams = false
	BotBrain.take_command(m.players[0], "dance", BotBrain._map_bots_of(m.players[0], m), null, m)
	await shot("told", 20)
	for i in range(1, 5):
		MapStacking.attach(m.players[i], MapStacking.top_of(m.players[0]), 0.0)
	for i in 60:
		for p: MapPlayer in m.players:
			p.stack_sync = StackSync.FULL
		await get_tree().process_frame
	await shot("flame", 1)
	m.queue_free()
	await get_tree().process_frame


## A save about half played.
func _save() -> void:
	Goals.day = "2027-05-04"
	Goals.daily = [Goals.today()[0][1], int(Goals.today()[1][1]) / 2, 0]
	Goals.team[0][1] = 9
	for i in Session.LEVELS.size():
		if i % 5 != 4:
			Session.stats[Session.LEVELS[i]] = {"medals": [7, 3, 1, 5][i % 4], "best": 30.0, "clears": 2}
			Session.faith_add_scroll(Session.LEVELS[i], i % 2)
			for n in i % 6:
				Session.add_green(Session.LEVELS[i], n)
	for i in Achievements.LIST.size():
		if i % 3 != 2:
			Achievements.done[Achievements.LIST[i][0]] = true
			Achievements.stats[Achievements.LIST[i][3]] = maxi(int(Achievements.stats.get(Achievements.LIST[i][3], 0)), int(Achievements.LIST[i][4]))
	for w in 4:
		for k in 4:
			Session.faith_add_scroll(str(MapScreen.LAYOUT.keys()[w]), k)
	for f in [0, 1, 2, 4, 5]:
		Session.faith_set_bit("fruit", f)
	for a in [0, 1, 3]:
		Session.faith_set_bit("armor", a)
	for n in 14:
		Session.faith_deed(0, n % 5 != 0)
	Session.earn_remix(Session.level_path(0), "moon")


func shot(key: String, wait := 30) -> void:
	for i in wait:
		await get_tree().process_frame
	JavaScriptBridge.eval("window.__shot = '%s'" % key, true)
	while str(JavaScriptBridge.eval("String(window.__next)", true)) != key:
		await get_tree().process_frame


func _lobby(page: bool, things: bool) -> void:
	var lb: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	for i in 5:
		await get_tree().process_frame
	while Net.lobby.size() < 3:
		Net.lobby_input(40 + Net.lobby.size(), Net.JOIN)
	for i in 3:
		Net.lobby[i].name = NAMES[i]
	var looks := [["Rusty", 4, 5, BotBrain.HELPER | BotBrain.PROTECTOR | BotBrain.CLOWN | BotBrain.WARPS, 0], ["Bolt", 6, 8, BotBrain.SPEEDRUNNER | BotBrain.DAREDEVIL, 1],
		["Pip", 8, 3, BotBrain.DANCER | BotBrain.HELPER | BotBrain.CLOSE | BotBrain.WARPS, 0], ["Captain Waffles", 9, 9, BotBrain.GUIDE | BotBrain.HUNTER | BotBrain.ROAMER | BotBrain.WARPS, 3],
		["Moss", 11, 6, BotBrain.COLLECTOR | BotBrain.ROAMER | BotBrain.WARPS, 2]]
	for b: Array in looks:
		Net.add_bot()
		var i: int = Net.lobby.size() - 1
		Net.lobby[i].name = b[0]
		Net.lobby[i].color = b[1]
		Net.set_bot(i, int(b[4]), b[2], b[3], 17)
		Session.owned[i] = {"hats": [], "trails": [], "trail": "", "costumes": [Costumes.ids()[i]], "costume": Costumes.ids()[i] if i % 2 == 0 else "", "pets": [3, 9]}
		Net.lobby[i].hat = [2, 9, -1, 5, 14][i - 3]
	lb._refresh()
	lb._open_bots_shortcut()
	await get_tree().process_frame
	var panel: BotsPanel = lb.get_node("BotsPanel")
	panel.rebuild()
	lb._center_bots()
	await get_tree().process_frame
	lb._nav._pick(panel.nav_start())
	if page:
		await shot("list")
		panel._roll(3, Net.lobby[3])
		panel._redraw()
		await shot("rolled", 12)
		panel.show_bot(3)
		for t in BotsPanel.TABS.size():
			panel._show_tab(t)
			await get_tree().process_frame
			lb._nav._pick(panel.nav_start() if t == 0 else panel.find_children("all3_*" if t == BotsPanel.ALL else "trait3_*", "", true, false)[1])
			await shot("bot%d" % t, 12)
		panel.find_trait("jump")
		await shot("search", 12)
		for i in [3, 4, 5, 6]:
			BotPresets.save(i, Net.lobby[i])
		panel.show_bot(3)
		panel._show_saved(true)
		await shot("saved", 12)
		panel.show_bot(-1)
		panel._leaving = int(Net.lobby[4].device)
		panel._redraw()
		await shot("bin", 12)
		lb.bot_name(3)
		await shot("keys", 12)
		lb._close_name_editor()
		panel.show_bot(7)
		panel._show_tab(0)
		await shot("locked", 12)
		panel.show_bot(-1)
	if things:
		lb.bot_things(3)
		await shot("things", 20)
		var inv: MapMenus.Inventory = lb._inv_menu
		inv.people = true
		inv.person = inv.recipients().find(0)
		lb._inv_view.refresh()
		await shot("things_people", 12)
		inv.visit(0, MapMenus.Inventory.Tab.POWERS)
		inv.people = true
		inv.person = inv.recipients().find(5)
		lb._inv_view.refresh()
		await shot("yours_people", 12)
		inv.visit(5)
		lb._inv_view.refresh()
		await shot("things_looks", 20)
		inv.tab = MapMenus.Inventory.Tab.COSTUMES
		lb._inv_view.refresh()
		await shot("things_costumes", 20)
		lb._close_lobby_inventory()
	lb.queue_free()
	await get_tree().process_frame


func _people(n: int) -> void:
	Session.roster.clear()
	for i in n:
		Session.roster.append({slot = i, device = 100 + i, color = i * 2, hat = i, name = ""})
		Session.wallets[i] = 1234


func _island(n: int) -> Node:
	_people(n)
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	var m: Node = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(m)
	for i in 60:
		await get_tree().process_frame
	return m


## These bots stay as they are (stacked up, they'd hop off each other).
func _hold(m: Node, slots: Array) -> void:
	for i: int in slots:
		m.players[i].bot_order = "stack" if m.players[i].carrier != null else "wait"
		m.players[i].bot_from = 0
		m.players[i].bot_order_t = 30.0


## How far the live coins and counts are from their places over the next frames, as drawn (the picture's name says: px).
func _trail(m: Node, what: String) -> void:
	var worst := 0.0
	for i in 20:
		await RenderingServer.frame_post_draw
		for g in m.hud._glints.get_children():
			if g is HudGlint and g.visible and is_instance_valid(g.slot) and g.grow == 1.0 and g.nudge == Vector2.ZERO:
				worst = maxf(worst, g.global_position.distance_to(g.slot.global_position))
	await shot("trail_%s_%d" % [what, roundi(worst)], 1)


## The bots' list down the side: on an island, split in three, and in a level.
func _bot_list() -> void:
	for crew: Array in [[1, 3], [1, 8], [2, 21], [3, 6]]:
		_crew(crew[0], crew[1])
		var m := await _isle()
		await shot("isle_%d_%d" % crew, 60)
		if crew == [1, 8]:  # (bots on each other: shared rows)
			MapStacking.attach(m.players[2], m.players[1], 0.0)
			for i in range(4, 9):
				if i < 8:
					MapStacking.attach(m.players[i], MapStacking.top_of(m.players[3]), 0.0)
			_hold(m, range(1, 8))
			await _trail(m, "join")
			await shot("rows_shared", 40)
			for i in [2, 4, 5, 6, 7]:
				MapStacking.detach(m.players[i], Vector3.ZERO)
			await _trail(m, "part")
			await shot("rows_apart", 40)
		for n: int in ([1, 2, 5] if crew[1] == 8 else []):  # (and up on a stack of them)
			for k in range(MapStacking.tower_above(m.players[1]).size(), n):
				var top: MapPlayer = MapStacking.top_of(m.players[1])
				if top == m.players[0]:
					MapStacking.detach(top, Vector3.ZERO)
					top = MapStacking.top_of(m.players[1])
				MapStacking.attach(m.players[k + 1] if k > 0 else m.players[0], top, 0.0)
			if m.players[0].carrier == null:
				MapStacking.attach(m.players[0], MapStacking.top_of(m.players[1]), 0.0)
			await shot("stack_%d" % n, 30)
		m.queue_free()
		await get_tree().process_frame
	for crew: Array in [[1, 8], [4, 20]]:
		_crew(crew[0], crew[1])
		Session.level_index = 3
		var w: Node = load("res://scenes/world.tscn").instantiate()
		get_tree().root.add_child(w)
		await shot("level_%d_%d" % crew, 150)
		if crew[0] == 1:
			w.hud.bot_list.toggle()
			await shot("level_shut", 60)
			w.hud.bot_list.toggle()
		w.queue_free()
		await get_tree().process_frame


func _crew(people: int, bots: int) -> void:
	_people(people)
	for i in bots:
		Session.roster.append({slot = people + i, device = BotBrain.DEVICE + i, color = (people * 2 + i) % Session.COLORS.size(), hat = i, name = ["Rusty", "Bolt", "Pip", "Captain Waffles", "Moss"][i % 5] if i < 5 else "Bot %d" % i,
			bot_skill = 5, bot_traits = BotBrain.DEFAULT_TRAITS, bot_warp = BotBrain.WARP_DEFAULT})
		Session.wallets[people + i] = i * 7


func _isle() -> Node:
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	var m: Node = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(m)
	for i in 60:
		await get_tree().process_frame
	return m


func _awards() -> void:
	var m := await _island(1)
	var aw := Awards.new(m, 0)
	m._open_menu(aw)
	for t in Awards.TABS.size():
		aw.tab = t
		aw.sel = [0, 7, 9, 2][t]
		await shot("awards%d" % t, 30)
	aw.sel = aw.count() - 30
	await shot("awards_scroll", 40)
	Session.settings.experimental = true
	await shot("awards_exp", 30)
	m.queue_free()
	await get_tree().process_frame


func _shops() -> void:
	var m := await _island(5)
	for i in 5:
		m._own.open(MapMenus.Shop.new(m, i))
	await shot("shops", 60)
	m._own.close_all()
	for i in 5:
		m._own.open(Awards.new(m, i))
		(m._own.menus[i].menu as Awards).tab = i % 4
	await shot("awards_split", 60)
	m.queue_free()
	await get_tree().process_frame


## Everyone near hopping in the level's door behind the first, and down a stump.
## The islands' card: a level, a boss, one not open yet, a house, a minigame.
func _place_cards() -> void:
	_crew(1, 1)
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true}
	for lv: String in ["res://levels/w1_1.json", "res://levels/w1_5.json"]:
		Session.stats[lv] = {"medals": 2, "rescued": 3, "best": 31.5}
	Session.map_unlock_all = true
	var map: Node = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(map)
	for i in 60:
		await get_tree().process_frame
	var seen := {}
	for n: Dictionary in map.map.nodes:
		var kind := str(n.get("type", "")) + ("_boss" if bool(n.get("boss", false)) else "")
		if seen.has(kind) or kind == "start":
			continue
		seen[kind] = true
		if kind == "level_boss":
			Session.stats[str(n.level)] = {"medals": 2, "rescued": 0, "best": 31.5}
		map.players[0].global_position = map.map.cell_top(map.map.node_cell(n)) + Vector3(0, MapPlayer.FEET, 0)
		map.players[0].velocity = Vector3.ZERO
		await shot("card_" + kind, 50)
	map.set_physics_process(false)
	map._card_level.set_place("Blob King's Glade", {number = "1-5", boss = true, locked = true, solid = true})
	await shot("card_locked", 20)
	map.queue_free()


func _door() -> void:
	for id: String in ["1-1", "back1", "warp1"]:
		Session.roster.clear()
		for i in 6:
			Session.roster.append({slot = i, device = (100 + i) if i == 0 else BotBrain.DEVICE + i, color = i, bot_skill = 6, name = "" if i == 0 else "Bot %d" % i})
		Session.map_path = "res://maps/world_2.json" if id == "back1" else "res://maps/world_1.json"
		Session.map_unlock_all = true
		Session.seen_maps = {"opening": true}
		var map: Node = load("res://scenes/map.tscn").instantiate()
		get_tree().root.add_child(map)
		for i in 60:
			await get_tree().process_frame
		var n: Dictionary = map.map.node(id)
		if not n.is_empty():
			var c: Vector3 = map.map.cell_top(map.map.node_cell(n))
			for q: MapPlayer in map.players:
				q.global_position = c + Vector3(-3.5 + 1.4 * q.slot, MapPlayer.FEET + 0.3, 2.2 + 0.8 * (q.slot % 2))
				q.velocity = Vector3.ZERO
			for i in 50:
				await get_tree().physics_frame
			map._activate(n, map.players[0])
			for k in 5:
				for i in 24:
					await get_tree().physics_frame
				get_tree().paused = true
				await shot("%s_%d" % [id, k], 2)
				get_tree().paused = false
				if map._leaving:
					break
		map.queue_free()
		for i in 3:
			await get_tree().process_frame
