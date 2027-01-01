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
	await _sanctuary()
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
	check(PetGrowth.level_at(99999999) == 100, "...and 100's the last")
	var up := true
	for l in range(1, 100):
		up = up and PetGrowth.level_at(PetGrowth._table()[l]) == l + 1 and PetGrowth.level_at(PetGrowth._table()[l] - 1) == l
	check(up, "every level starts just where it should")
	check([1, 9, 10, 19, 20, 34, 35, 49, 50, 64, 65, 79, 80, 99, 100].map(PetGrowth.stage_at) == [0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7],
		"the stages: 1, 10, 20, 35, 50, 65, 80, 100")
	var n := PetGrowth.STAGE_FROM.size()
	check([PetGrowth.STAGE_NAMES, PetGrowth.STAGE_SIZE, PetGrowth.STAGE_COLOURS, PetGrowth.LENDS, PetGrowth.TRICKS, PetGrowth.Stage.keys()].all(
		func(a: Array) -> bool: return a.size() == n), "...each with its name, size, colour and tricks")
	check(PetGrowth._table()[49] == 66640 and PetGrowth._table()[60] - PetGrowth._table()[59] == 640 * 4, "up to 50 as it always was; from there every level's 640 XP")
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
	check(PetGrowth.next_words(29) == "Golden in 6 levels" and PetGrowth.next_words(49) == "Rainbow in 1 level" and PetGrowth.next_words(50) == "Crystal in 15 levels"
			and PetGrowth.next_words(100) == "",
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
	check(odd.pet_xp == {bee: PetGrowth._table()[99]} and not odd.has("buddy") and int(odd.treats) == 0, "...nonsense doesn't")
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
		"a flier pulls coins, a sea pet swims, a fox sniffs")
	var of := {}
	for v in Followers.VARIANTS:
		of[PetGrowth.perk_kind(v)] = int(of.get(PetGrowth.perk_kind(v), 0)) + 1
	check(of.size() == PetGrowth.POWERS.size() and of.values().all(func(n: int) -> bool: return n >= 3 and n <= 8), "every power has a few pets (%s)" % of)
	var sorts: Array = PropModels.PETS.map(func(r: Array) -> String: return str(r[2]))
	var listed: Array = []
	for k: String in PetGrowth.KINDS_OF:
		listed.append_array(PetGrowth.KINDS_OF[k])
	check(sorts.all(func(s: String) -> bool: return listed.count(s) == 1) and listed.all(func(s: String) -> bool: return sorts.has(s)),
		"each sort of pet has one power (without: %s; no such pet: %s)" % [sorts.filter(func(s: String) -> bool: return listed.count(s) != 1),
		listed.filter(func(s: String) -> bool: return not sorts.has(s))])
	for k in PetGrowth.POWERS:
		check(PetGrowth.power_size(k, 1) != "" and PetGrowth.power_size(k, 1) != PetGrowth.power_size(k, 8) and PetGrowth.POWER_NAMES.has(k), "...%s: %s, up to %s" % [
			PetGrowth.POWER_NAMES[k], PetGrowth.power_size(k, 1), PetGrowth.power_size(k, 8)])
		check(PetGrowth.POWER_WORDS.has(k) and PetGrowth.POWER_COLOURS.has(k) and PetGrowth.KINDS_OF.has(k), "...and its words, its colour, its pets")
	_powers()
	_skills()


## The twenty skills, by their numbers, on a level's player and an island's alike.
func _skills() -> void:
	for p: Node in [Player.new(), MapPlayer.new()]:
		var on := "2D" if p is Player else "3D"
		var down := 1.0 if p is Player else -1.0  # (falling: a level's y goes down)
		if p is Player:
			p.input = InputFrame.empty()
		var fall: Variant = Vector2(0, 300) if p is Player else Vector3(0, -3, 0)
		p.velocity = fall
		p.skills = {}
		var was := [p.jump_mult(), p.speed_mult(), p.grav_mult(), p.roll_time()]
		p.skills = {"spring": 8, "zoom": 8, "feather": 8, "roll": 8}
		check(is_equal_approx(p.jump_mult(), was[0] * 1.12) and is_equal_approx(p.speed_mult(), was[1] * 1.12) and is_equal_approx(p.grav_mult(), was[2] * 0.68)
			and is_equal_approx(p.roll_time(), was[3] * 1.8), "%s: Spring Paws, Zoomies, Feather Fall, Rolling Star" % on)
		p.velocity = -fall
		check(is_equal_approx(p.grav_mult(), was[2]), "...Feather Fall only on the way down")
		p.velocity = fall * 0.0
		p.skills = {"jackpot": 8}
		var got := 0
		for i in 80:
			got += PetGrowth.extra_coins(p, 1)
		check(got == 20, "%s: a Jackpot of 10 every 40 coins (%d in 80)" % [on, got])
		p.skills = {"sky": 8}
		got = 0
		for i in 10:
			got += PetGrowth.extra_coins(p, 1)
		check(got == 5, "%s: Sky Coins, caught in the air (%d in 10)" % [on, got])
		p.skills = {"share": 2, "bounty": 8}
		check(PetGrowth.shared(p, 25) == 2 and PetGrowth.shared(p, 5) == 1, "%s: Share the Love: one for each friend every 10" % on)
		check(PetGrowth.bounty(p) == 0 and PetGrowth.bounty(p) == 5 and PetGrowth.bounty(p) == 0, "%s: a bounty for every second enemy" % on)
		p.skills = {"guard": 1}
		check(PetGrowth.guarded(p) and p.guard_t == 60.0 and not PetGrowth.guarded(p), "%s: a Guardian Bubble blocks one hit, then needs a minute" % on)
		p.skills = {}
		p.guard_t = 0.0
		check(not PetGrowth.guarded(p) and PetGrowth.extra_coins(p, 50) == 0 and PetGrowth.chest_more(p) == 0 and down != 0.0, "...none of it without the pet")
		p.free()
	var cap := _kind("beanie")
	_fresh(1, [cap])
	Session.owned[0].pet_xp = {cap: _xp_for(100) - 1}
	check(PetGrowth.ranks_of(0).study == 7, "a Star Student, seven stages in")
	Session.owned[0].pet_xp = {}
	Achievements.add("clears")
	check(PetGrowth.quarters_of(0, cap) == 259, "...learns more itself (%d)" % PetGrowth.quarters_of(0, cap))
	var snack := _kind("hamster")
	_fresh(1, [snack])
	var had := PetGrowth.treats_of(0)
	PetGrowth.treat_all(6)
	check(PetGrowth.treats_of(0) == had + 7, "a Snack Finder: one more treat in every six")
	var p2 := Player.new()
	PetGrowth.give_perk(p2, 0, false)
	check(p2.skills == {"snack": 1} and p2.pet_perk == "snack", "a buddy's skill is on the player")
	PetGrowth.give_perk(p2, 0, true)
	check(p2.skills.is_empty(), "...not in a party game")
	p2.free()
	PetGrowth.round_starts()


## Skills at work in a level: a hit blocked, a fuller chest, a paid bounty, a friend's share.
func _skills_2d(w: World, p: Player) -> void:
	p.invuln = 0.0
	p.star_t = 0.0
	p.powers.clear()
	p.guard_t = 0.0
	p.skills = {"guard": 8}
	p.hurt()
	check(not p.dead and p.invuln > 0.0 and p.guard_t == 18.0, "in a level: the Guardian Bubble takes the hit")
	p.skills = {"chest": 4}
	var c := w.spawn("chest", p.position + Vector2(200, 0)) as Chest
	if c != null:
		c.tier = "wood"
		var had := Session.coins_of(0)
		var n := 10 + c._roll(2) % 11
		c._open(p)
		check(Session.coins_of(0) == had + n + 12, "...Treasure Hunter: 12 more in the chest (%d)" % (Session.coins_of(0) - had - n))
	p.skills = {"bounty": 8}
	p.skill_n = [0, 0, 0, 1]
	var foe := w.spawn("walker", p.position + Vector2(300, 0)) as Enemy
	if foe != null:
		var had2 := Session.coins_of(0)
		foe.hit("star", p.position.x)
		w.credit_kill(p, foe)
		w.pay_bounty(p, foe)
		check(foe.dying and Session.coins_of(0) == had2 + 5, "...Bounty Hunter: paid, once (%d)" % (Session.coins_of(0) - had2))
	var awake := w.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is GroundTilt and n.is_processing())
	var all := w.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is GroundTilt)
	check(awake.size() * 4 < all.size(), "what isn't moving rests: %d of %d leaning things awake" % [awake.size(), all.size()])
	w.on_cosmetics_changed(0)
	p.invuln = 0.0


## What each of the newer powers does, what's lent, and good company.
func _powers() -> void:
	var clover := _kind("leaves")
	var robot := _kind("robot")
	var dino := _kind("dino")
	_fresh(1, [robot, clover])
	Achievements.add("clears")
	check(PetGrowth.quarters_of(0, robot) == 240 and PetGrowth.quarters_of(0, clover) == 120, "a Wise Friend: the rest of the line learns half, not a quarter")
	Session.owned[0].pet_xp = {robot: _xp_for(65)}
	check(PetGrowth.line_share(PetGrowth.ranks_of(0).wise) == 3, "...three quarters, once it's Crystal")
	_fresh(1, [bee, seal, fox])
	Achievements.add("clears")
	check(PetGrowth.quarters_of(0, bee) == 300 and PetGrowth.quarters_of(0, fox) == 60, "three different powers together: the buddy learns a quarter more")
	_fresh(1, [bee, seal, fox, clover, robot])
	check(PetGrowth.company(Session.owned[0]) == 2, "...five, and it's half more")
	for l: Array in [[34, 0], [35, 1], [79, 1], [80, 2], [100, 3]]:
		Session.owned[0].pet_xp = {bee: _xp_for(l[0])}
		check(PetGrowth.helpers_of(0) == [seal, fox, clover].slice(0, l[1]), "at level %d a buddy lends %d more (%s)" % [l[0], l[1], PetGrowth.helpers_of(0)])
	check(PetGrowth.sniffer_of(0) == fox, "...whose nose it is, when it's a helper's")
	_fresh(1, [clover])
	var p := Player.new()
	PetGrowth.give_perk(p, 0, false)
	var extra := 0
	for i in 110:
		extra += PetGrowth.lucky(p, 1)
	check(p.pet_lucky == 1 and extra == 10 and PetGrowth.lucky(p, 25) == 2, "a Lucky Charm: one more coin in every 11 (%d of 110)" % extra)
	_fresh(1, [dino])
	PetGrowth.give_perk(p, 0, false)
	check(p.pet_brave == 1 and p.pet_lucky == 0 and is_equal_approx(PetGrowth.brave_mult(p.pet_brave), 1.15), "a Brave Heart: safe longer after a hit")
	PetGrowth.give_perk(p, 0, true)
	check(p.pet_brave == 0, "...not in a party game")
	p.free()
	PetGrowth.round_starts()


## Buried treasure in a level: spots to stand on, dug up only with a sniffer, and only once.
func _digs(w: World, p: Player) -> void:
	var d := w.digs
	check(d != null and d.spots.size() >= 2, "a level has treasure buried in it (%d)" % (d.spots.size() if d != null else -1))
	if d == null or d.spots.is_empty():
		return
	var fine := true
	for s in d.spots:
		var c := Level.cell_of(s.at + Vector2(0, 4))
		fine = fine and w.level.is_solid_cell(c) and not w.level.is_solid_cell(c - Vector2i(0, 1))
	check(fine, "...in the ground, with room over it")
	var again := PetDigs.in_level(w, w.level_key)
	check(again.spots.map(func(s: Dictionary) -> Vector2: return s.at) == d.spots.map(func(s: Dictionary) -> Vector2: return s.at), "...in the same places on every machine")
	var was := p.position
	var mode := p.mode
	var spot: Vector2 = d.spots[0].at
	p.position = spot - Vector2(0, Tuning.FEET_Y)
	p.mode = Player.Mode.CROUCH
	p.grounded = true
	p.velocity = Vector2.ZERO
	p.pet_sniff = 0
	for i in 90:
		d.tick(1.0 / 60.0)
	check(not d.spots[0].done, "nobody digs it up without a nose for it")
	p.pet_sniff = 3
	w.followers._nose.clear()
	w.followers._sniff(p, w.followers._line(0), 2.0)
	check(d.views[0] != null, "a sniffer near it finds the spot")
	check(w.followers._nose[0] < Followers.SNIFF_SLOW - 0.5, "...sniffing faster, this close")
	var coins := Session.coins_of(0)
	var xp := PetGrowth.quarters_of(0, fox)
	for i in 90:
		d.tick(1.0 / 60.0)
	check(d.spots[0].done and Session.coins_of(0) >= coins + 10 and PetGrowth.quarters_of(0, fox) > xp, "crouch by it: dug up, for coins and XP")
	check(d.nearest(spot, 30.0) == null and PetDigs.in_level(w, w.level_key).spots[0].done, "...once a day")
	p.position = was
	p.mode = mode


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
	_skills_2d(w, p)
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
	_digs(w, p)
	var coats := {}
	for st in PetGrowth.STAGE_FROM.size():
		line[0].grow(st)
		coats[line[0].sprite.material] = true
		check((line[0]._aura != null) == (st >= PetGrowth.Stage.CRYSTAL), "stage %d: %s" % [st, "something going round it" if st >= 5 else "just its coat"])
	check(coats.size() == 6, "every stage from golden on has a coat of its own (%d)" % coats.size())
	line[0].grow(4)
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
	p.invuln = 0.0
	p.guard_t = 0.0
	p.skills = {"guard": 8}
	map.hurt_player(p, p.global_position + Vector3.RIGHT)
	check(not p.bubble and p.invuln > 0.0 and p.guard_t == 18.0, "...a Guardian Bubble takes a hit here as well")
	p.skills = {}
	p.invuln = 0.0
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
	check(m != null and m._skin != null and m._paint.size() <= 3, "...drawn as one mesh (%d pieces)" % (m._paint.size() if m != null else -1))
	var plain := BossModel.new("pet_%d" % bee)
	plain.one_mesh()
	var changed := 0
	var was_tints: PackedColorArray = plain._skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var now_tints: PackedColorArray = m._skin.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	for i in mini(was_tints.size(), now_tints.size()):
		if was_tints[i] != now_tints[i]:
			changed += 1
	check(changed > 0, "...in other colours than a baby's (%d points)" % changed)
	for st in PetGrowth.STAGE_FROM.size():
		plain.set_coat(st)
		check((plain._aura != null) == (st >= PetGrowth.Stage.CRYSTAL), "...stage %d in 3D" % st)
	plain.free()
	check(map.digs != null and map.digs.spots.size() == PetDigs.ISLAND_SPOTS, "the island has buried treasure too (%d)" % (map.digs.spots.size() if map.digs != null else -1))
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
	check(view._grow_box.visible and "level" in view._grow.level.text and view._treat.label.text == "Treat  x0", "...all of it shown")
	check("Pets met:" in view._info.text and "Rainbow: 1" in view._info.text, "...and how many are met and grown (%s)" % view._info.text)
	check((_cell(view, bee).icon as Control).material == PetGrowth.coat(4, bee), "...the rainbow one in its coat there too")
	view.queue_free()
	map.queue_free()
	await get_tree().process_frame


## The Pet Sanctuary: everyone at home who isn't out with somebody, in a habitat of their own; cuddles, fetch, coming along and the
## Pet Box's bell.
func _sanctuary() -> void:
	_fresh(2, [bee, seal, fox])
	var owl := 30
	Session.owned[0].pets = [bee, seal, fox, owl]
	Session.parade[0] = [bee, seal]
	Session.owned[1].pets = [bee, seal, fox]
	Session.parade[1] = [bee, seal]
	Session.play_path = ""
	Session.map_path = MapScreen.SANCTUARY
	Session.seen_maps = {"opening": true, MapScreen.SANCTUARY: true}
	var map = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(map)
	for i in 30:
		await get_tree().physics_frame
	var home: PetSanctuary = map.sanctuary
	check(home != null and home.homes.size() == 8 and home.pets.size() == Followers.VARIANTS, "the Pet Sanctuary has a place for every pet there is")
	if home == null:
		map.queue_free()
		return
	check(home.homes.all(func(h: Dictionary) -> bool: return (h.pets as Array).size() >= 4), "...eight habitats, a few sorts in each (%s)" % str(home.homes.map(func(h: Dictionary) -> int: return h.pets.size())))
	check(home.here.has(fox) and home.here.has(owl) and not home.here.has(bee), "who's met and isn't out is at home (%s)" % str(home.here))
	var land := true
	var apart := true
	for v: int in home.pets:
		var r: Dictionary = home.pets[v]
		for k in 12:
			var at := home._way(r, k)
			var c: Vector2i = map.map.cell_of(at)
			var good: bool = map.map.ground_at(c.x, c.y) != "." and (map.map.is_pool(c.x, c.y) == (home.homes[r.home].sort == "sea"))
			if not good:
				print("  (%s in %s: %s)" % [Followers.NAMES[v], home.homes[r.home].name, c])
			land = land and good
		for u: int in home.pets:
			apart = apart and (u <= v or MapVisitors._flat(r.spot, home.pets[u].spot) > 1.6)
	check(land, "...pottering about on land, the sea pets in the lagoon")
	check(apart, "...each with room of its own")
	for n: Dictionary in map.map.nodes:
		check(map.map.is_unlocked(n), "...%s is open from the start" % n.id)
	var was := home.at(fox)
	for i in 400:
		await get_tree().physics_frame
	check(was.distance_to(home.at(fox)) > 0.1, "...it wanders")
	var p: MapPlayer = map.players[0]
	p.global_position = home.at(fox) + Vector3(1.2, MapPlayer.FEET, 0)
	check(home.nearest(p) == fox, "walk up to one")
	home.pets[fox].hi = 0
	home.present(0.1)
	home.present(0.1)
	var plate: PetPlate = home._plates.get(fox)
	check(plate != null and plate.visible and plate._face.shown[0] == "Foxy" and "Lv" in plate._face.shown[1], "...and its nameplate says who it is")
	# looking at it and holding Grab: a ring fills, and a full one's its menu; looking away, or letting go, is nothing
	var hold := func(way: Vector3, n: int, held: int) -> void:
		for i in n:
			p.global_position = home.at(fox) + Vector3(1.2, MapPlayer.FEET, 0)
			p.face_dir = way
			p.input = InputFrame.make(0 if i == 0 else held, 0, 0, held, PI * 0.5 if way.x < 0.0 else -PI * 0.5)
			home._hello(p, 1.0 / 60.0)
	hold.call(Vector3(1, 0, 0), 80, InputFrame.GRAB)
	check(home.looked_at(p) != fox and not map._own.is_open(0), "holding Grab with your back to it: nothing")
	hold.call(Vector3(-1, 0, 0), 18, InputFrame.GRAB)
	home._talk([p], 0.1)
	check(home.looked_at(p) == fox and p.greeting and not map._own.is_open(0) and absf(home._plates[fox].ring - 0.5) < 0.06, "looking at it, Grab held: the ring's filling (%.2f)" % home._plates[fox].ring)
	p.input = InputFrame.make(InputFrame.GRAB, 0, 0, 0, PI * 0.5)
	home._hello(p, 1.0 / 60.0)
	check(home._hold.is_empty() and not map._own.is_open(0), "...let go: empty again")
	hold.call(Vector3(-1, 0, 0), 64, InputFrame.GRAB)
	check(map._own.is_open(0) and map._own.menus[0].menu is PetSanctuary.PetMenu, "...held till it's full: its menu")
	map._own.close(0)
	var menu := PetSanctuary.PetMenu.new(map, 0, fox)
	check(menu.rows() == ["cuddle", "fetch", "treat", "bring", "buddy", "bye"] and menu.lines().size() == menu._head().size() + 6, "...its menu (%s)" % str(menu.lines()))
	var none := InputFrame.make(0, 0, 0, 0)
	var ok := InputFrame.make(0, 0, 0, InputFrame.JUMP)
	var down := InputFrame.make(0, 0, 1, 0)
	var q := PetGrowth.quarters_of(0, fox)
	check(menu.step(ok) and home.pets[fox].play.has("cuddle") and PetGrowth.quarters_of(0, fox) == q + PetSanctuary.CUDDLE_XP * 4, "a cuddle: the menu goes away for it, and it learns from it")
	var close := INF
	for i in 170:
		await get_tree().physics_frame
		close = minf(close, MapVisitors._flat(home.at(fox), p.global_position))
	check(close < 1.0 and home.pets[fox].play.is_empty(), "...right up to you, and back (%.2f)" % close)
	menu.step(ok)
	for i in 170:
		await get_tree().physics_frame
	check(PetGrowth.quarters_of(0, fox) == q + PetSanctuary.CUDDLE_XP * 4, "...once in a while")
	menu.step(down)
	check(menu.step(ok) and not home.pets[fox].play.is_empty(), "fetch: off goes the ball")
	var spot := home.at(fox)
	var far := 0.0
	for i in 200:
		await get_tree().physics_frame
		far = maxf(far, home.at(fox).distance_to(spot))
	check(far > 3.0 and home.pets[fox].play.is_empty() and PetGrowth.quarters_of(0, fox) >= q + (PetSanctuary.CUDDLE_XP + PetSanctuary.FETCH_XP) * 4, "...it ran for it and back (%.1f), and learned from it (%d)" % [far, PetGrowth.quarters_of(0, fox) - q])
	menu = PetSanctuary.PetMenu.new(map, 0, fox)
	menu.sel = 3
	check(menu.step(ok) and (Session.parade[0] as Array).has(fox), "come along with me: it's in the line")
	check(home.home_with(fox) == [1] and home.here.has(fox), "...P2's own is still at home")
	menu = PetSanctuary.PetMenu.new(map, 0, fox)
	check(menu.rows() == ["cuddle", "fetch", "bye"], "...to play with, not to take")
	var full: Array = range(40, 40 + Followers.MAX_PER_PLAYER)
	Session.owned[0].pets = full + [owl]
	Session.parade[0] = full.duplicate()
	menu = PetSanctuary.PetMenu.new(map, 0, owl)
	menu.sel = 4
	menu.step(ok)
	check((Session.parade[0] as Array).size() == Followers.MAX_PER_PLAYER and (Session.parade[0] as Array).has(owl) and PetGrowth.buddy_of(0) == owl
		and not (Session.parade[0] as Array).has(full[-1]), "a full line: the last one swaps with it, and it's your buddy")
	check(home.here.has(full[-1]), "...and that one's home")
	home.open_box(0)
	check(map._own.is_open(0), "the Pet Box opens")
	map._own.close(0)
	# the wild ones: a couple a day in each habitat that has any left to meet, a treat to make friends
	home._count()
	check(home.wild.size() == 9 and home.wild.all(func(v: int) -> bool: return Followers.wild(v) and home.here.has(v)), "wild pets visit today (%s)" % str(home.wild))
	var was_wild := home.wild.duplicate()
	home._count()
	check(home.wild == was_wild, "...the same ones all day")
	var shy: int = home.wild[0]
	Session.owned[0].treats = 0
	menu = PetSanctuary.PetMenu.new(map, 0, shy)
	check(menu.rows() == ["friend", "cuddle", "fetch", "bye"] and not menu.step(ok) and not Session.pets_of(0).has(shy), "...shy without a treat")
	Session.owned[0].treats = 2
	menu.step(ok)
	check(Session.pets_of(0).has(shy) and Session.pets_of(1).has(shy) and PetGrowth.treats_of(0) == 1, "...a friend of everyone's for one")
	check(not home.wild.has(shy) and home.wild.size() == 8 and menu.rows().has("bring"), "...and lives there now")
	check(range(Followers.VARIANTS).all(func(v: int) -> bool: return Followers.how_to_meet(v) != "") and Followers.how_to_meet(shy).contains("wild"), "...the inventory says how to meet them")
	var sizes := home.homes.map(func(h: Dictionary) -> int: return h.pets.size())
	check(sizes.min() >= 13, "no habitat's left short of pets (%s)" % str(sizes))
	var box := PetSanctuary.BoxMenu.new(map, 0)
	box.sel = 1
	Session.map_taken.erase("pet_party")
	check(box.step(ok) and home.party > 0.0, "the bell rings")
	for i in 420:
		await get_tree().physics_frame
	check(home.here.all(func(v: int) -> bool: return MapVisitors._flat(home.at(v), home.plaza()) < 14.0), "...and everyone's at the plaza")
	check(home.state_values().size() == 2 + home.here.size() * 2 + map.players.size() * 2, "...all of it in the state checked online")
	box.sel = 2
	box.step(ok)
	check((Session.parade.get(0, []) as Array).is_empty() and home.here.has(owl), "send them all home")
	for i in 40:
		await get_tree().process_frame
	check(home._views.size() > 0 and home._views.size() <= PetSanctuary.SHOWN, "...they're there to see (%d)" % home._views.size())
	check(home._signs.all(func(l: Label3D) -> bool: return " met" in l.text), "every habitat says how many of its pets are met")
	none = null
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
