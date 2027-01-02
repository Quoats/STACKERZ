extends Node

## The bots: keeping in step in a stack, going where whoever's on their head points, side rooms, their traits and finding
## them, saved bots, the name keyboard, the bin on a card, the list down the side, and the 3D party games.
##   python tools/run_tests.py bots

var world: World
var map: Node
var cur := {}
var passed := 0
var failed := 0


func _ready() -> void:
	if name != "BotsRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "BotsRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate(true)
	Session.settings["lives"] = false
	_traits()
	_presets()
	await _in_step()
	await _carries_you()
	await _side_room()
	await _list_2d()
	await _list_island()
	await _notices()
	await _menu()
	await _party()
	await _on_their_own()
	await _friends()
	print("\n%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("  PASS  ", what)
	else:
		failed += 1
		print("  FAIL  ", what)


func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func bot(slot: int, skill := 7, traits := BotBrain.DEFAULT_TRAITS) -> Dictionary:
	return {slot = slot, device = BotBrain.DEVICE + slot, color = slot, bot_skill = skill, bot_traits = traits, name = "Bot %d" % slot}


func person(slot: int) -> Dictionary:
	return {slot = slot, device = 100 + slot, color = slot}


func boot(roster: Array, level := "res://tests/levels/moveset.json") -> void:
	await shut()
	Session.roster.assign(roster)
	Session.map_powers.clear()
	Session.levels_override.assign([level])
	Session.level_index = 0
	cur.clear()
	world = load("res://scenes/world.tscn").instantiate()
	world.input_provider = func(slot: int, _t: int) -> Vector3:
		return BotBrain.think(world.players[slot], world) if Session.is_bot_slot(slot) else cur.get(slot, Vector3.ZERO)
	get_tree().root.add_child(world)
	await ticks(20)


func shut() -> void:
	for n: Node in [world, map]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	world = null
	map = null
	Session.levels_override.clear()
	await ticks(2)


func _traits() -> void:
	print("== traits")
	var all: Array[int] = []
	for g: String in BotBrain.GROUPS:
		for bit: int in BotBrain.GROUPS[g]:
			if all.has(bit):
				check(false, "%s is in one group only" % BotBrain.trait_name(bit))
			all.append(bit)
	check(all.size() >= 30 and all.all(func(b: int) -> bool: return BotBrain.TRAIT_HELP.has(b) and BotBrain.SIGNS.has(b)), "%d traits, each with a sign and what it does" % all.size())
	check(BotBrain.find_traits("sleepy") == [BotBrain.SLEEPY], "the search finds one by its name")
	check(BotBrain.find_traits("jump").has(BotBrain.BOUNCY), "...and by what it does")
	check(BotBrain.find_traits("qqq").is_empty(), "...and nothing for nonsense")
	check(BotBrain.game_skill(BotBrain.COMPETITIVE, 5) > 5 and BotBrain.game_skill(0, 5) == 5, "a Competitive one tries harder in party games")


func _presets() -> void:
	print("== saved bots")
	var e := bot(2, 8, BotBrain.SLEEPY | BotBrain.SHY)
	e.name = "Napper"
	check(BotPresets.save(2, e) and BotPresets.list().size() == 1, "a bot saved")
	e.bot_skill = 3
	BotPresets.save(2, e)
	check(BotPresets.list().size() == 1 and int(BotPresets.list()[0].skill) == 3, "...again under the same name: over the old one")
	var other := bot(1, 9)
	var all: Array = [person(0), other, bot(3)]
	BotPresets.put_on(1, other, BotPresets.list()[0], all)
	check(other.name == "Napper" and int(other.bot_skill) == 3 and int(other.bot_traits) & BotBrain.SHY != 0, "...picked again: its name, skill and traits")
	var odd := BotPresets.clean({name = "x", skill = 99, hat = "no such hat", color = -50, tint = "zzz", pets = "1,1,abc,99999"})
	check(int(odd.skill) == 9 and odd.hat == "" and int(odd.color) == -1 and odd.pets == "1", "a broken one's put right")
	BotPresets.remove(0)
	check(BotPresets.list().is_empty(), "...and thrown away")


## A person at the bottom running and jumping about with a bot on their head: how far in step they get.
func _ride(skill: int) -> float:
	await boot([person(0), bot(1, skill)])
	world.players[0].place(Vector2(8 * 64.0, 756.0), false)
	world.players[1].place(Vector2(8 * 64.0, 680.0), false)
	await ticks(6)
	if world.players[1].carrier != world.players[0]:
		Stacking.attach(world.players[1], world.players[0], 1)
	var sum := 0.0
	for i in 420:
		var dir := 1.0 if (i / 140) % 2 == 0 else -1.0
		cur[0] = Vector3(dir, 0.0, InputFrame.RUN | (InputFrame.JUMP if i % 50 < 14 else 0))
		await ticks(1)
		sum += StackSync.level(world.players[0])
	return sum / 420.0


func _in_step() -> void:
	print("== in step in a stack")
	var good := await _ride(9)
	var poor := await _ride(1)
	check(good > 0.4, "a pro on your head keeps in step with you (%.2f)" % good)
	check(good > poor, "...better than a beginner (%.2f)" % poor)


func _carries_you() -> void:
	await boot([person(0), bot(1, 8)])
	var me: Player = world.players[0]
	var under: Player = world.players[1]
	under.place(Vector2(8 * 64.0, 756.0), false)
	me.place(Vector2(8 * 64.0, 680.0), false)
	await ticks(6)
	if me.carrier != under:
		Stacking.attach(me, under, 1)
	var from := under.position.x
	for i in 90:
		cur[0] = Vector3(1.0, 0.0, InputFrame.RUN)
		await ticks(1)
	check(me.carrier == under and under.position.x > from + 250.0, "stood on a bot, you steer: it goes where you point (%d px)" % int(under.position.x - from))


## Down a pipe: a Speedrunner doesn't run at the goal through the side room's wall.
func _side_room() -> void:
	print("== a side room")
	await boot([person(0), bot(1, 7, BotBrain.DEFAULT_TRAITS | BotBrain.SPEEDRUNNER)], "res://levels/w1_3.json")



	var me: Player = world.players[0]
	var b: Player = world.players[1]
	world.room = Rect2(me.position - Vector2(700, 500), Vector2(1400, 800))
	var out := 0.0
	for i in 200:
		await ticks(1)
		out += absf(b.position.x - me.position.x)
	check(out / 200.0 < 500.0, "a Speedrunner in a side room stays with you (%d px off)" % int(out / 200.0))
	world.room = Rect2()


func _rows(hud: Hud, people: int, bots: int, what: String) -> void:
	check(hud.bot_list.rows.get_child_count() == bots and hud._total == people, "%s: %d cards for people, %d rows for bots" % [what, people, bots])
	check(hud.bot_list.panel.visible and hud.bot_list.tab.visible and hud.bot_list.panel.position.x < hud._root.size.x * 0.25, "...on the left")
	var wide := {}
	var need := 0.0
	for c: Hud.Chip in hud.bot_list.rows.get_children():
		if not c.visible or not c._mates.is_empty():
			continue  # (stacked up: part of another's row)
		wide[[c._name.size.x, roundi(c.size.x)]] = true
		need = maxf(need, c.wants().x)
	check(wide.size() == 1 and absf(float((wide.keys()[0] as Array)[0]) - need) < 2.0, "...every row the same, its name's space just the longest name's (%s, %.0f)" % [str(wide.keys()), need])
	var bounds := Rect2(Vector2.ZERO, hud._root.size)
	check(bounds.grow(1.0).encloses(Rect2(hud.bot_list.panel.position, hud.bot_list.panel.size * hud.bot_list.panel.scale)), "...all of it on the screen")


func _list_2d() -> void:
	print("== the bots' list")
	await boot([person(0), bot(1), bot(2), person(3), bot(4)])
	await ticks(90)
	var hud: Hud = world.hud
	_rows(hud, 2, 3, "a level")
	# stacked up, they share a row; on your stack, they're on your card
	var pl: Array[Player] = world.players
	hud.set_stacks([])
	var row := func(i: int) -> Hud.Chip: return hud._chips_by_slot[i]
	var wide: float = row.call(1).size.x
	pl[1].carried = pl[2]
	pl[2].carrier = pl[1]
	hud.set_stacks(pl)
	check(row.call(1).visible and not row.call(2).visible and row.call(4).visible and row.call(1)._mates.size() == 1, "two bots stacked: one row between them")
	hud.bot_list.line_up()
	check(row.call(1).get_combined_minimum_size().x <= maxf(wide, row.call(4).get_combined_minimum_size().x) + 1.0, "...no wider than the others")
	check(row.call(1)._coins.text == "%d" % (Session.coins_of(pl[1].slot) + Session.coins_of(pl[2].slot)), "...their coins added up")
	pl[2].carried = pl[0]
	pl[0].carrier = pl[2]
	hud.set_stacks(pl)
	check(not row.call(1).visible and not row.call(2).visible and row.call(0)._mates.size() == 2, "...you up on them: they're on your card")
	pl[1].carried = null
	pl[2].carrier = null
	pl[2].carried = null
	pl[0].carrier = null
	hud.set_stacks(pl)
	check(row.call(1).visible and row.call(2).visible and row.call(0)._mates.is_empty(), "...and apart again, a row each")
	InputHub.in_play = true
	var key := InputEventKey.new()
	key.keycode = KEY_G
	key.physical_keycode = KEY_G
	key.pressed = true
	hud.bot_list.toggle()
	await ticks(60)
	check(not hud.bot_list.panel.visible and hud.bot_list.tab.visible and Session.settings.bot_list == false, "shut: just its tab left, and remembered")
	hud.bot_list.toggle()
	await ticks(60)
	check(hud.bot_list.panel.visible, "...and open again")
	check(Bindings.get_binds(InputHub.KB_A, "bot_list").has(Bindings.from_event(InputHub.KB_A, key)), "G opens it")


func _list_island() -> void:
	for crew: Array in [[1, 3], [2, 20]]:
		await shut()
		var all := []
		for i in int(crew[0]):
			all.append(person(i))
		for i in int(crew[1]):
			all.append(bot(int(crew[0]) + i))
		Session.roster.assign(all)
		Session.map_path = "res://maps/world_1.json"
		Session.seen_maps = {"opening": true}
		map = load("res://scenes/map.tscn").instantiate()
		get_tree().root.add_child(map)
		await ticks(90)
		_rows(map.hud, crew[0], crew[1], "an island with %d" % all.size())


## A notice comes up beside the list, not over it: on a wide screen, and on a narrower one (where it drops under the plates).
func _notices() -> void:
	for wide: int in [1920, 1600]:
		for crew: Array in [[1, 8], [2, 8]]:
			await shut()
			var all := []
			for i in int(crew[0]) + int(crew[1]):
				all.append(person(i) if i < int(crew[0]) else bot(i))
			Session.roster.assign(all)
			get_window().content_scale_size = Vector2i(wide, wide * 9 / 16)
			get_window().size = Vector2i(wide, wide * 9 / 16)
			map = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(map)
			await ticks(60)
			var hud: Hud = map.hud
			hud.flash("Today: Finish a level in Remix mode, and throw a friend five times over", 6.0)
			await ticks(60)
			var list := hud.bot_list.panel.get_global_rect()
			var left := INF
			for t: Control in hud._toasts.get_children():
				left = minf(left, t.get_global_rect().position.x)
			check(is_finite(left) and left >= list.end.x, "%d wide, %d playing: a notice is beside the list (%d, the list to %d)" % [wide, crew[0], int(left), int(list.end.x)])
	get_window().content_scale_size = Vector2i(1920, 1080)
	get_window().size = Vector2i(1920, 1080)


func _menu() -> void:
	print("== the menu")
	await shut()
	Session.roster.clear()
	Net.lobby.clear()
	var lb: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	await ticks(5)
	Net.add_bot()
	Net.add_bot()
	lb._toggle_bots()
	await ticks(5)
	var panel := lb.get_node_or_null("BotsPanel") as BotsPanel
	check(panel != null, "the Bots page opens")
	if panel == null:
		lb.queue_free()
		return
	var bins := panel.find_children("bin*", "Button", true, false)
	check(bins.size() == 2, "a bin on each bot's card")
	var n := Net.lobby.size()
	(bins[0] as Button).pressed.emit()
	await ticks(3)
	check(Net.lobby.size() == n - 1, "one press takes it away")
	Net.add_bot()
	Net.add_bot()
	panel.rebuild()
	(panel.find_child("deleteall", true, false) as Button).pressed.emit()
	await ticks(3)
	var nav := PadNav.new()
	nav.root = panel
	check(Net.lobby.size() == n + 1 and nav.items().size() == 2, "Delete all asks first, and only the question can be pressed")
	check(panel.nav_back() and nav.items().size() > 2, "...Back keeps them")
	(panel.find_child("deleteall", true, false) as Button).pressed.emit()
	(panel.find_child("yesall", true, false) as Button).pressed.emit()
	await ticks(3)
	check(Session.seats_of(Net.lobby).count(true) == 0, "...yes: every bot gone")
	Net.add_bot()
	panel = lb.get_node_or_null("BotsPanel") as BotsPanel
	panel.rebuild()
	await ticks(3)
	panel.show_bot(Session.seats_of(Net.lobby).find(true))
	panel._show_tab(BotsPanel.ALL)
	panel.find_trait("sleep")
	await ticks(3)
	check(panel.find_children("trait0_*", "", true, false).size() + panel.find_children("all0_*", "", true, false).size() >= 1, "typing in the search finds traits")
	for t in BotsPanel.TABS.size():
		var tb := panel.find_child("tab%d" % t, true, false) as Button
		check(tb.text == BotsPanel.TABS[t] and tb.get_node_or_null(^"Sign") != null, "%s: a sign of its own, no number" % BotsPanel.TABS[t])
	lb.bot_name(0)
	await ticks(5)
	var keys: Control = lb.find_children("*", "NameEditor", true, false)[0] if not lb.find_children("*", "NameEditor", true, false).is_empty() else null
	check(keys != null, "Name opens the keyboard")
	if keys != null:
		var box := keys.get_global_rect()
		var mid := box.get_center() - keys.get_viewport().get_visible_rect().size * 0.5
		check(mid.length() < 30.0, "...in the middle of the screen (%s off)" % str(mid.round()))
	lb.queue_free()
	Net.lobby.clear()
	await ticks(3)


## The 3D party games: everyone's on the move in each, nobody's stuck, and it all runs without a hitch.
func _party() -> void:
	print("== 3D party games")
	for lv: String in ["battle_meadow", "coin_rush", "king_of_the_hill", "paint", "crumble", "potato", "lava", "survival", "dodgeball", "rugby", "waves", "laser_tag", "race"]:
		await shut()
		Session.roster.assign([bot(0, 3), bot(1, 5), bot(2, 7), bot(3, 9)])
		Session.map_powers.clear()
		Session.play_path = "res://levels/minigames/%s_3d.json" % lv
		world = load("res://scenes/world.tscn").instantiate()
		get_tree().root.add_child(world)
		await ticks(10)
		var g: MapGame = world.section.get("game") if world.section != null else null
		if g == null:
			check(false, "%s starts" % lv)
			continue
		var seq := g._seq
		var went := {}
		var was := {}
		for i in 900:
			await ticks(1)
			if g.over:
				break
			for p: MapPlayer in world.section.players:
				went[p.slot] = float(went.get(p.slot, 0.0)) + p.global_position.distance_to(was.get(p.slot, p.global_position))
				was[p.slot] = p.global_position
		check(went.size() == 4 and went.values().all(func(d: float) -> bool: return d > 6.0), "%s: every bot gets going (%s)" % [lv, went.values().map(func(d: float) -> int: return int(d))])
		Session.play_path = ""


## Nobody real left: the bots play on - a level to its finish, an island to a level - and go back to following when someone's in.
func _on_their_own() -> void:
	print("== only bots left")
	await boot([bot(0), bot(1), bot(2)], "res://levels/w1_1.json")
	var from := world.players[0].position.x
	await ticks(600)
	var far := 0.0
	for p in world.players:
		far = maxf(far, p.position.x - from)
	check(far > 1500.0, "in a level they get going by themselves (%d along)" % int(far))
	for i in 90:
		if world.state != World.State.PLAYING:
			break
		await ticks(60)
	check(world.state != World.State.PLAYING and not world._game_over and world.players[0].finished, "...and finish it")
	await boot([person(0), bot(1), bot(2)], "res://levels/w1_1.json")
	await ticks(60)
	world.players[1].bot_order = "wait"
	world.players[1].bot_from = 0
	world.players[2].bot_order = "wait"
	world.players[2].bot_from = 0
	world.drop_out(0)
	from = world.players[0].position.x
	await ticks(480)
	check(world.players.size() == 2 and world.players.any(func(p: Player) -> bool: return p.position.x - from > 900.0),
		"told to wait, and then you leave: they play on")
	await shut()
	Session.roster.assign([bot(0), bot(1), bot(2)])
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true}
	map = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(map)
	await ticks(90)
	BotCaptain._since = -BotCaptain.LOOK_ROUND
	for i in 60:
		if not is_instance_valid(map) or map._leaving or not (map._dive as Dictionary).is_empty():
			break
		await ticks(60)
	check(not is_instance_valid(map) or map._leaving or not (map._dive as Dictionary).is_empty(), "on an island they're off to a level, and go in")
	await shut()


## Friends, teams and learning (BotBonds, BotLessons).
func _friends() -> void:
	print("== friends, teams, lessons")
	BotBonds.clear()
	BotLessons.clear()
	var T := BotBrain.DEFAULT_TRAITS
	await boot([person(0), bot(1, 7, T), bot(2, 7, T), bot(3, 2, T & ~BotBrain.PROTECTOR | BotBrain.TIMID)], "res://levels/w1_1.json")
	var a := world.players[1]
	var b := world.players[2]
	var was := BotBonds.between(1, 2)
	BotBonds.helped(1, 2)
	check(BotBonds.between(1, 2) > was and BotBonds.between(2, 1) == BotBonds.between(1, 2), "a hand from someone, and they get on better - both ways")
	BotRun.mind(a).ride_on = 2  # (as if it had just had the idea)
	BotRun.mind(a).ride_at = world.tick_count
	BotRun.mind(a).ride_until = world.tick_count + 400
	BotRun.mind(a).ride_why = "fun"
	for i in 300:
		if a.carrier == b:
			break
		await ticks(1)
	check(a.carrier == b, "a bot gets up on a friend by itself")
	await ticks(90)
	check(a.carrier == b, "...and stays up there")
	for i in 900:
		if a.carrier == null:
			break
		await ticks(1)
	check(a.carrier == null, "...and hops off when it's had enough")
	# teams
	var rules: Dictionary = {teams = Session.rule("teams"), pvp = Session.rule("pvp")}
	Session.settings["teams"] = true
	Session.settings["pvp"] = false
	BotsPage.changed_sides(world, 1, 2)
	BotsPage.changed_sides(world, 2, 1)
	check(a.team == 2 and Session.team_of(1) == 2, "a bot goes over to another side")
	for e in Session.roster:
		if int(e.slot) == 0:
			e.team = 1
	world.players[0].team = 1
	check(BotBrain.obeys(a, 0, false, null) and not BotBrain.obeys(a, 0, true, null), "PvP off, a public bot listens whatever its team; on, only to its own side")
	Session.settings["pvp"] = true
	check(Pvp.allies(b, world.players[0]) and not Pvp.hit(world, b, world.players[0], "spin"), "PvP on: your own team still can't hurt you")
	BotBonds.bonds[BotBonds._key(1, 0)] = 1.0
	a.bot_traits = a.bot_traits | BotBrain.AGGRESSIVE
	check(BotBrain._foe_for(a, world) != world.players[0], "...and a good friend on another side leaves you be")
	BotBonds.bonds[BotBonds._key(1, 0)] = -1.0
	check(BotBonds.between(1, 0) < BotBonds.BITTER, "...fallen out, it remembers")
	for k: String in rules:
		Session.settings[k] = rules[k]
	# lessons
	await boot([person(0), bot(1, 2, T)], "res://levels/w1_1.json")
	a = world.players[1]
	await ticks(30)
	check(BotLessons.wary(a) == 0.0, "nothing's gone wrong here yet")
	a.die(false)
	await ticks(3)
	a.dead = false
	check(BotLessons.wary(a) >= 1.0 and BotLessons.skill(a, 1.0) == 3, "it went down here: more care the next time")
	a.position.x += 1400.0
	check(BotLessons.wary(a) == 0.0, "...and not everywhere")
	BotBonds.clear()
	BotLessons.clear()
	await shut()
