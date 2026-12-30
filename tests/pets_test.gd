extends Node

## Pets growing up (PetGrowth): XP and levels, the buddy, treats, freeing one again, what's kept and what a guest may
## change, the perks in 2D and 3D, how a grown one looks, and the Pets tab.
##   godot --headless --fixed-fps 60 --path . res://tests/pets_test.tscn

const L11 := "res://levels/w1_1.json"

var passed := 0
var failed := 0
var bee := 0
var seal := 0
var fox := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  " + what)


func _ready() -> void:
	if name != "PetsRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "PetsRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	bee = _kind("bee")
	seal = _kind("seal")
	fox = _kind("fox")
	_levels()
	_earning()
	_no_born_gold()
	_treats()
	_kept()
	_fair()
	await _in_2d()
	await _in_3d()
	print("PETS %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _kind(k: String) -> int:
	return PropModels.PETS.map(func(e: Array) -> String: return str(e[2])).find(k)


func _fresh(n: int, line: Array) -> void:
	Session.roster.clear()
	Session.owned.clear()
	Session.parade.clear()
	for i in n:
		Session.roster.append({slot = i, device = 100 + i, color = i * 2})
		Session.owned[i] = {"hats": [], "trails": [], "trail": "", "pets": [bee, seal, fox], "pets_on": line.duplicate()}
		if not line.is_empty():
			Session.parade[i] = line.duplicate()
	PetGrowth.round_starts()


func _levels() -> void:
	check(PetGrowth.level_at(0) == 1 and PetGrowth.level_at(52 * 4 - 1) == 1 and PetGrowth.level_at(52 * 4) == 2, "level 2 takes 52 XP")
	check(PetGrowth.level_at(99999999) == 50, "...and 50's the last")
	var up := true
	for l in range(1, 50):
		up = up and PetGrowth.level_at(PetGrowth._table()[l]) == l + 1 and PetGrowth.level_at(PetGrowth._table()[l] - 1) == l
	check(up, "every level starts just where it should")
	check([1, 9, 10, 19, 20, 34, 35, 49, 50].map(PetGrowth.stage_at) == [0, 0, 1, 1, 2, 2, 3, 3, 4], "the stages: 1, 10, 20, 35, 50")
	check(PetGrowth.STAGE_SIZE[0] == 1.0, "a level 1 pet is the size it always was")


func _earning() -> void:
	_fresh(2, [bee, seal])
	Session.roster.append({slot = 2, device = BotBrain.DEVICE, color = 9})
	Achievements.add("clears")
	check(PetGrowth.buddy_of(0) == bee and PetGrowth.quarters_of(0, bee) == 240 and PetGrowth.quarters_of(0, seal) == 60,
		"finishing a level: 60 XP for the buddy, a quarter of it for the rest of the line")
	check(PetGrowth.quarters_of(1, bee) == 240 and PetGrowth.quarters_of(0, fox) == 0, "...for everyone playing's, not for one at home")
	check(PetGrowth.level_of(0, bee) == 2 and PetGrowth._grew.size() == 2, "...that's level 2, to be shown")
	PetGrowth.set_buddy(0, seal)
	Achievements.add("coins", 10)
	check(PetGrowth.quarters_of(0, seal) == 100 and PetGrowth.quarters_of(0, bee) == 250, "the buddy picked learns the most now")
	PetGrowth.set_buddy(0, fox)
	check(PetGrowth.buddy_of(0) == bee, "a buddy that's at home: the first in line stands in")
	Achievements.add("dances")
	check(PetGrowth.quarters_of(0, bee) == 250, "what isn't worth anything gives nothing")
	PetGrowth.again(0, fox)
	check(PetGrowth.quarters_of(0, fox) == 320, "freeing one you have: 80 XP for it")
	Achievements.stats.erase("pet_level")
	Achievements.done.erase("pet_kid")
	Session.owned[0].pet_xp[bee] = PetGrowth._table()[9] - 4
	Achievements.add("clears")
	check(Achievements.done.has("pet_kid") and not Achievements.done.has("pet_golden") and Costumes.index_of("keeper") >= 0,
		"grown to level 10: the Pet Keeper costume")
	Session.owned[0].pet_xp = {bee: PetGrowth._table()[49], seal: PetGrowth._table()[34]}
	check(PetGrowth.tally(0) == Vector3i(PetGrowth.tally(0).x, 1, 1) and PetGrowth.tally(0).x >= 3, "the collection's count: met, golden, rainbow")
	_fresh(1, [])
	Achievements.add("bosses")
	check(PetGrowth.treats_of(0) == 3 and not Session.owned_of(0).has("pet_xp"), "nobody following: no XP, the treats all the same")


## Gold only comes from growing up: the eight hidden pets start in their own colours, like any other.
func _no_born_gold() -> void:
	_fresh(1, [bee, seal, fox])
	var posy := Followers.hidden_of_world(0)
	var plain := true
	for w in Followers.HIDDEN:
		var v := Followers.hidden_of_world(w)
		var s := Followers.Sprout.new(v)
		plain = plain and str(PropModels.PETS[v][0]) != "#ffd23a" and s.sprite.material == null and s._shine == null \
			and is_equal_approx(s.sprite.scale.x, 0.9) and not PropModels.pet(v).parts[0].has("metal")
		s.grow(PetGrowth.Stage.GOLDEN)
		plain = plain and s.sprite.material == PetGrowth.coat(PetGrowth.Stage.GOLDEN, v) and s._shine != null
		s.free()
	check(range(Followers.HIDDEN).all(func(w: int) -> bool:
		return Followers.how_to_meet(Followers.hidden_of_world(w)).contains(str(Session.WORLDS[w].name))), "each hidden pet says which world it's in")
	check(plain, "a hidden pet's its own colours and size, and turns gold by growing up like the rest")
	check(Followers.on_card(0, [bee, posy, bee]) == [bee, posy], "the HUD card: all of them in turn")
	Session.owned[0].pet_xp = {seal: PetGrowth._table()[34]}
	check(Followers.on_card(0, [bee, seal, posy]) == [seal], "...or only those grown up to gold")
	var type := "pet_%d" % bee
	check(PetGrowth.coated(Color(str(PropModels.PETS[bee][0])), type) and not PetGrowth.coated(Color(str(PropModels.PETS[bee][1])), type)
		and not PetGrowth.coated(Color("#3a2a2a"), type), "a coat's on the body, not the cheeks or the mouth")
	check(PetGrowth.next_words(29) == "Golden in 6 levels" and PetGrowth.next_words(49) == "Rainbow in 1 level" and PetGrowth.next_words(50) == "",
		"the Pets tab says how far off the next stage is")
	Achievements.add("golden_sprouts")
	check(PetGrowth.treats_of(0) == 5, "a hidden pet's found with 5 treats")


func _treats() -> void:
	_fresh(1, [bee])
	check(not PetGrowth.feed(0, bee), "no treats: nothing to give")
	Achievements.add("chests", 2)
	check(PetGrowth.treats_of(0) == 2, "chests have treats in")
	var had := PetGrowth.quarters_of(0, seal)
	check(PetGrowth.feed(0, seal) and PetGrowth.quarters_of(0, seal) == had + 480 and PetGrowth.treats_of(0) == 1,
		"a treat's 120 XP, to any pet that's yours")
	check(not PetGrowth.feed(0, _kind("lion")) and PetGrowth.treats_of(0) == 1, "...not to one you haven't met")
	Session.owned[0].pet_xp[bee] = 99999999
	check(not PetGrowth.feed(0, bee) and PetGrowth.treats_of(0) == 1, "...nor wasted on one that's all grown up")


func _kept() -> void:
	_fresh(1, [bee])
	Achievements.add("clears")
	Achievements.add("chests")
	PetGrowth.set_buddy(0, bee)
	var over: Dictionary = Session.clean_owned(bytes_to_var(var_to_bytes(Session.owned[0])))
	check(int(over.pet_xp.get(bee, 0)) == PetGrowth.quarters_of(0, bee) and int(over.buddy) == bee and int(over.treats) == 1,
		"levels, buddy and treats come through whole from another machine")
	var odd: Dictionary = Session.clean_owned({"pets": [bee], "pet_xp": {bee: 1e15, 5000: 3, "x": 4, seal: "lots"}, "buddy": [], "treats": -5})
	check(odd.pet_xp == {bee: PetGrowth._table()[49]} and not odd.has("buddy") and int(odd.treats) == 0, "...nonsense doesn't")
	check(not Session.clean_owned({"pets": [bee], "pet_xp": 7}).has("pet_xp"), "...of any kind")
	var was := {"pet_xp": {bee: 100}, "treats": 2}
	var now := {"pet_xp": {bee: 999999, seal: 480}, "treats": 1}
	PetGrowth.keep_grown(was, now)
	check(int(now.pet_xp[bee]) == 580 and not now.pet_xp.has(seal) and int(now.treats) == 1, "a guest's lobby: one treat gone is one treat's XP, no more")
	now = {"pet_xp": {bee: 999999}, "treats": 900}
	PetGrowth.keep_grown(was, now)
	check(now.pet_xp == {bee: 100} and int(now.treats) == 2, "...and none can be made up")


func _fair() -> void:
	_fresh(1, [bee])
	check(PetGrowth.fair(false) and not PetGrowth.fair(true), "perks: on in the levels, off in party games")
	Session.race = true
	check(not PetGrowth.fair(false), "...off in a race")
	Session.race = false
	Session.speedrun = true
	check(not PetGrowth.fair(false), "...off against the clock")
	Session.speedrun = false
	Session.settings.pvp = true
	check(not PetGrowth.fair(false), "...off when players fight")
	Session.settings.pvp = false
	check(PetGrowth.perk_kind(bee) == "pull" and PetGrowth.perk_kind(seal) == "swim" and PetGrowth.perk_kind(fox) == "sniff",
		"a flier pulls coins, a sea pet swims, any other sniffs")


func _xp_for(level: int) -> int:
	return PetGrowth._table()[level - 1]


func _in_2d() -> void:
	_fresh(1, [bee, seal, fox])
	Session.owned[0].pet_xp = {bee: _xp_for(50), seal: _xp_for(35), fox: _xp_for(20)}
	Session.play_path = L11
	Session.from_map = false
	var w: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	for i in 30:
		await get_tree().physics_frame
	var p := w.players[0]
	check(p.pet_perk == "pull" and p.pet_pull == 5, "in a level the buddy's perk is on, as strong as it's grown")
	var line: Array = w.followers._line(0)
	check(line.size() == 3 and line[0].stage == 4 and line[1].stage == 3 and line[2].stage == 2, "the line's as grown as they are")
	check(line[0].sprite.material == PetGrowth.coat(4, bee) and line[1].sprite.material == PetGrowth.coat(3, seal) and line[2].sprite.material == null,
		"...rainbow, golden, and its own colours")
	check(line[0].grown == 1.25 and line[2].grown == 1.16, "...and bigger")
	var coin := w.spawn("coin", p.position)
	if coin != null:
		var at := p.position + Vector2(150, -60)
		coin.position = at
		coin.call(&"_magnet", 1.0 / 60.0)
		check(coin.position.distance_to(p.position) < at.distance_to(p.position) - 5.0, "a coin near by comes to you")
		coin.position = p.position + Vector2(400, 0)
		at = coin.position
		coin.call(&"_magnet", 1.0 / 60.0)
		check(coin.position == at, "...one far off stays put")
	var dry := p.speed_mult()
	p.in_water = true
	var lent := p.speed_mult()
	p.pet_swim = 0
	var wet := p.speed_mult()
	check(is_equal_approx(lent, wet * 1.24), "a rainbow bee lends the golden seal's swimming (%.3f, %.3f)" % [wet, lent])
	PetGrowth.set_buddy(0, seal)
	w.on_cosmetics_changed(0)
	check(p.pet_perk == "swim" and is_equal_approx(p.speed_mult(), wet * 1.24), "a golden sea buddy: 24%% faster swimming (%.3f, %.3f)" % [wet, p.speed_mult()])
	check(p.pet_pull == 5 and p.pet_sniff == 0, "...and golden, it lends the next pet's perk as well (the bee's pull), no third")
	p.in_water = false
	check(is_equal_approx(p.speed_mult(), dry), "...only in water")
	PetGrowth.set_buddy(0, fox)
	w.on_cosmetics_changed(0)
	check(p.pet_perk == "sniff" and p.pet_sniff == 3 and p.pet_pull == 0 and p.pet_swim == 0, "a fox sniffs; not golden yet, it lends nothing more")
	# a cuddle: crouched still by them (pictures only: nobody's XP changes)
	var had := str(Session.owned[0].pet_xp)
	var hearts := 0
	for c: Followers.Sprout in line:
		hearts -= c._cuddles
		c.position = p.global_position + Vector2(-40, 0)
	p.mode = Player.Mode.CROUCH
	p.grounded = true
	p.velocity = Vector2.ZERO
	w.followers._cuddling(p, line, 0.3)
	var early := 0
	for c: Followers.Sprout in line:
		early += c._cuddles
	w.followers._cuddling(p, line, 0.5)
	for c: Followers.Sprout in line:
		hearts += c._cuddles
	check(early == 0 and hearts == 1 and str(Session.owned[0].pet_xp) == had, "crouched still by your pets, one gets a cuddle (%d, %d)" % [early, hearts])
	p.mode = Player.Mode.NORMAL
	w.followers._cuddling(p, line, 5.0)
	check(not w.followers._cuddle.has(0), "...only while crouched")
	w.followers._nose.clear()
	w.followers._sniff(p, line, 2.0)
	# tricks: they come round while standing about, and it's back as it was after
	var s: Followers.Sprout = line[2]
	var seen := false
	for i in 900:
		await get_tree().physics_frame
		seen = seen or s._trick >= 0.0
	check(seen, "a grown pet does its tricks while you stand about")
	s.grow(0)
	check(s.sprite.material == null and s.grown == 1.0, "(and back to a baby)")
	Session.owned[0].pet_xp[fox] = _xp_for(35) - 4
	Achievements.add("clears")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(s.stage == 3 and PetGrowth._grew.is_empty(), "growing up in the level: its new coat's on at once")
	w.queue_free()
	await get_tree().process_frame


func _in_3d() -> void:
	_fresh(2, [bee, seal, fox])
	for i in 2:
		Session.owned[i].pet_xp = {bee: _xp_for(50), seal: _xp_for(35), fox: _xp_for(10)}
	Session.play_path = ""
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	var map = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(map)
	for i in 40:
		await get_tree().physics_frame
	var p: MapPlayer = map.players[0]
	check(p.pet_perk == "pull" and p.pet_pull == 5, "on an island too")
	var line: Array = map.followers._lines[p]
	check(line[0].stage == 4 and line[1].stage == 3 and line[2].stage == 1, "...the line's as grown")
	check(p.pet_swim == 4 and p.pet_sniff == 0, "...the rainbow one lends the seal's swimming too")
	var cuddles := 0
	p.mode = MapPlayer.Mode.CROUCH
	if p.grounded():
		map.followers._cuddling(p, line, 0.8)
		for c: MapFollowers.Sprout in line:
			cuddles += c._cuddles
		check(cuddles == 1, "...and a cuddle, crouched by them (%d)" % cuddles)
	else:
		check(false, "(stood on the ground for a cuddle)")
	p.mode = MapPlayer.Mode.NORMAL
	_same_coins(map, p)
	map.followers.set_models(true)
	await get_tree().physics_frame
	var m: BossModel = line[0].model
	check(m != null and m._coat == 4 and m.scale.x > m.base_scale * 1.2, "...its model in its coat, and bigger")
	var plain := BossModel.new("pet_%d" % bee)
	var changed := 0
	for i in mini(plain._paint.size(), m._paint.size()):
		if (plain._paint[i][0] as MeshInstance3D).material_override != (m._paint[i][0] as MeshInstance3D).material_override:
			changed += 1
	check(changed > 0, "...in other colours than a baby's (%d parts)" % changed)
	plain.free()
	var seen := false
	for i in 900:
		await get_tree().physics_frame
		seen = seen or line[2]._trick >= 0.0
	check(seen, "a kid does its trick while you stand about")
	# the Pets tab
	var inv := MapMenus.Inventory.new(map, 0)
	inv.tab = MapMenus.Inventory.Tab.PETS
	inv.sel = fox
	var view: InventoryView = inv.make_view()
	get_tree().root.add_child(view)
	await get_tree().process_frame
	check("Kid, level 10" in str(inv.lines()), "the Pets tab says how grown it is (%s)" % str(inv.lines()))
	inv.step(InputFrame.make(0, 0, 0, InputFrame.CROUCH))
	check(PetGrowth.buddy_of(0) == fox, "Crouch makes it the buddy")
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(p.pet_perk == "sniff", "...its perk's on straight away")
	var q := PetGrowth.quarters_of(0, fox)
	inv.step(InputFrame.make(0, 0, 0, InputFrame.POUND))
	check(PetGrowth.quarters_of(0, fox) == q, "no treats: Pound gives none")
	Session.owned[0].treats = 1
	inv.step(InputFrame.make(0, 0, 0, InputFrame.POUND))
	check(PetGrowth.quarters_of(0, fox) == q + 480 and PetGrowth.treats_of(0) == 0, "a treat with Pound")
	check(Session.parade[0].has(fox), "...and neither sent it home")
	view.refresh()
	await get_tree().process_frame
	check(view._grow_box.visible and "level" in view._grow_level.text and view._treat_label.text == "Treat  x0", "...all of it shown")
	check("Pets met:" in view._info.text and "Rainbow: 1" in view._info.text, "...and how many are met and grown (%s)" % view._info.text)
	check((_cell(view, bee).icon as Control).material == PetGrowth.coat(4, bee), "...the rainbow one in its coat there too")
	view.queue_free()
	map.queue_free()
	await get_tree().process_frame


## A tick only looks at the coins near someone (WorldMap's pull_cells): the ones a flying buddy draws in, and where they
## go, are just as they'd be with every coin asked.
func _same_coins(map: Node, p: MapPlayer) -> void:
	var keep: Array = map._coins
	var some: Array[Dictionary] = []
	var want: Array[Vector3] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var reach := PetGrowth.pull_reach(p.pet_pull) * MapPlayer.MAP_SCALE
	var moved := 0
	for i in 300:
		var off := Vector3(rng.randf_range(-6, 6), rng.randf_range(-2, 2), rng.randf_range(-6, 6))
		if off.length() < 1.4:  # (not near enough to be picked up)
			off = off.normalized() * 1.4 if off.length() > 0.01 else Vector3(1.4, 0, 0)
		var n := Sprite3D.new()
		map.add_child(n)
		n.position = p.global_position + off
		some.append({"node": n, "key": "", "cell": Vector2i(floori(n.position.x / 2.0), floori(n.position.z / 2.0))})
		var near: bool = p.global_position.distance_to(n.position) < reach
		want.append(n.position.move_toward(p.global_position, PetGrowth.PULL_SPEED * MapPlayer.MAP_SCALE / 60.0) if near else n.position)
		moved += int(near)
	map._coins = some
	var others: Array = map.players.duplicate()
	map.players.assign([p])
	map._blocks_and_coins(1.0 / 60.0)
	map.players.assign(others)
	var same := some.size() == 300
	for i in some.size():
		same = same and (some[i].node as Node3D).position.is_equal_approx(want[i])
	check(same and moved > 5 and moved < 295, "on an island a flying buddy draws in just the coins in its reach (%d of 300)" % moved)
	for c in some:
		(c.node as Node).queue_free()
	map._coins = keep


func _cell(view: InventoryView, v: int) -> Dictionary:
	return view._cells[MapMenus.Inventory.Tab.PETS][v]
