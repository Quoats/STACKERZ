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
	_level_ten()
	await _learns()
	await _in_step()
	await _carries_you()
	await _out_of_the_water()
	await _picked_up_busy()
	await _side_room()
	await _list_2d()
	await _list_island()
	await _notices()
	await _menu()
	await _menu_ten()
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


## Level 10: what its people picked is kept, locks hold, and what it may change itself.
func _level_ten() -> void:
	print("== level 10")
	var mine := BotBrain.CLOWN | BotBrain.COLLECTOR | BotBrain.WARPS
	var with := BotBrain.with_follow(mine, BotMind.NEAREST)
	var ten := BotLearn.at_level(with, "", 10)
	check(BotLearn.is_on(ten.learn) and int(ten.traits) == with and BotLearn.level_of(9, ten.learn) == 10 and BotLearn.level_of(7, "") == 7, "level 10 is a mark of its own, on a 9")
	var got := BotLearn.taken(ten.traits, ten.learn, BotBrain.HUNTER, BotBrain.CLOWN)
	check(int(got.traits) == BotBrain.with_follow(BotBrain.HUNTER | BotBrain.COLLECTOR | BotBrain.WARPS, BotMind.NEAREST), "it picks up Hunter for Clown, and goes with whoever it did")
	check(BotLearn.story(got.traits, got.learn) == "Picked up itself: Hunter in place of Clown.", "...the page says so (%s)" % BotLearn.story(got.traits, got.learn))
	var more := BotLearn.taken(got.traits, got.learn, BotBrain.HELPER, BotBrain.HUNTER)
	check(BotLearn.story(more.traits, more.learn) == "Picked up itself: Helper in place of Clown.", "...and Helper for that: still in place of Clown")
	var back := BotLearn.taken(more.traits, more.learn, BotBrain.CLOWN, BotBrain.HELPER)
	check(int(back.traits) == with and BotLearn.story(back.traits, back.learn) == "", "...Clown again: just as it was")
	for lv in [9, 4]:
		var down := BotLearn.at_level(more.traits, more.learn, lv)
		check(int(down.traits) == with and not BotLearn.is_on(down.learn), "down to %d: its people's traits again" % lv)
	# locks
	var shut := BotLearn.locked(ten.traits, ten.learn, BotBrain.CLOWN, true)
	check(BotLearn.taken(shut.traits, shut.learn, BotBrain.HUNTER, BotBrain.CLOWN) == shut, "a locked trait isn't traded")
	check(BotLearn.taken(shut.traits, shut.learn, BotBrain.SERIOUS, 0) == shut and BotLearn.barred(shut.traits, shut.learn, BotBrain.SERIOUS) == BotBrain.CLOWN, "...nor turned off by one that can't go with it")
	check(BotLearn.barred(ten.traits, ten.learn, BotBrain.SERIOUS) == 0 and BotLearn.clashing(BotBrain.SERIOUS, ten.traits) == BotBrain.CLOWN, "...unlocked, it would be")
	var nine := BotLearn.at_level(shut.traits, shut.learn, 9)
	var again := BotLearn.at_level(nine.traits, nine.learn, 10)
	check(BotLearn.read(again.learn, again.traits).locks == BotBrain.CLOWN and BotLearn.barred(nine.traits, nine.learn, BotBrain.SERIOUS) == 0, "down to 9 and back up: the lock's still there (and does nothing at 9)")
	for i in 40:
		var mix := BotLearn.rolled(BotBrain.roll(shut.traits), shut.traits, shut.learn)
		if int(mix.traits) & BotBrain.CLOWN == 0 or not BotLearn.is_on(mix.learn) or BotLearn.story(mix.traits, mix.learn) != "" or BotLearn.clashing(BotBrain.CLOWN, mix.traits) != 0:
			check(false, "the dice keep what's locked")
			break
	# its people change things meanwhile
	var hush := BotLearn.turned(got.traits, got.learn, BotBrain.TIMID, true)
	check(int(hush.traits) & BotBrain.HUNTER == 0 and int(hush.traits) & (BotBrain.TIMID | BotBrain.CLOWN) == BotBrain.TIMID | BotBrain.CLOWN, "switch on what can't go with its pick: that goes, and what it replaced is back")
	var off := BotLearn.turned(got.traits, got.learn, BotBrain.HUNTER, false)
	check(int(off.traits) == with, "...or switch its pick off")
	check(BotLearn.at_level(hush.traits, hush.learn, 9).traits == hush.traits, "...and what they picked since is theirs too")
	var plain := BotLearn.turned(mine, "", BotBrain.SERIOUS, true)
	check(int(plain.traits) == BotBrain.switched(mine, BotBrain.SERIOUS, true) and plain.learn == "", "any other bot: as ever")
	check(BotLearn.fit(got.learn, got.traits, 5) == "" and BotLearn.fit("nonsense", 3, 9) == "" and BotLearn.fit("1/x/99999999/a:b,7", mine, 9) != "", "odd ones are put right")
	# new ones are never that, and saved ones are
	Net.lobby.clear()
	Net.add_bot()
	check(Net.lobby[-1].bot_learn == "" and int(Net.lobby[-1].bot_skill) <= 9, "a new bot is never level 10")
	var i := Net.lobby.size() - 1
	Net.set_bot(i, 0, 9, got.traits, 17, got.learn)
	check(Net.duplicate_bot(i) == i + 1 and Net.lobby[i + 1].bot_learn == got.learn, "a copy of one is one")
	Net.set_bot(i, 0, 9, got.traits, 20)
	check(Net.lobby[i].bot_learn == got.learn, "...and another of its settings changed: it still is")
	Net.set_bot(i, 0, 6, got.traits, 20)
	check(Net.lobby[i].bot_learn == "", "...but not at 6")
	var e := bot(2, 9, got.traits)
	e.name = "Brainy"
	e.bot_learn = got.learn
	BotPresets.save(2, e)
	var one: Dictionary = JSON.parse_string(JSON.stringify(BotPresets.list()[0]))
	var into := bot(1, 3)
	BotPresets.put_on(1, into, one, [into])
	check(into.bot_learn == got.learn and int(into.bot_traits) == int(got.traits) and int(into.bot_skill) == 9, "saved and brought out again: its level, its locks and what it's picked up")
	one.erase("learn")
	BotPresets.put_on(1, into, one, [into])
	check(into.bot_learn == "" and int(into.bot_traits) == int(got.traits), "one saved before there was a level 10 is as it was")
	BotPresets.remove(0)
	Net.lobby.clear()


## Ticks go by with bot `p` stuck on `why` all the while.
func _stuck(p: Player, why: String, n: int) -> void:
	for i in n:
		BotLearn.stuck(p, world, why)
		BotLearn.tick(world)


func _learns() -> void:
	print("== learning")
	var mine := BotBrain.DANCER | BotBrain.PROTECTOR | BotBrain.WARPS
	var ten := func(slot: int, traits: int, lock := 0) -> Dictionary:
		var b := bot(slot, 9, traits)
		b.bot_learn = BotLearn.at_level(traits, "", 10).learn
		if lock != 0:
			b.bot_learn = BotLearn.locked(traits, b.bot_learn, lock, true).learn
		return b
	BotLearn.forget()
	await boot([person(0), ten.call(1, mine), bot(2, 9, BotBrain.HELPER)])
	var p: Player = world.players[1]
	check(p.bot_learn != "" and p.bot_skill == 9, "a level 10 bot plays as a 9")
	_stuck(p, "collect", 600)
	check(p.bot_traits == mine, "stuck for ten seconds: nothing yet")
	_stuck(p, "collect", 700)
	check(p.bot_traits == BotBrain.COLLECTOR | BotBrain.PROTECTOR | BotBrain.WARPS, "really stuck for want of a Collector: it's one now (%s)" % BotLearn.names(p.bot_traits))
	check(int(Session.roster[1].bot_traits) == p.bot_traits and Session.roster[1].bot_learn == p.bot_learn, "...in the roster too")
	check(p.signal_kind == "brain" and p.signal_t > 0.0, "...with a brain over its head")
	check(world.players[2].bot_traits == BotBrain.HELPER, "...and nobody else is any different")
	_stuck(p, "collect", 1400)
	check(p.bot_traits & BotBrain.COLLECTOR != 0 and BotLearn.memory(BotBrain.DEVICE + 1).score("collect", BotBrain.COLLECTOR) == -1, "that didn't help: remembered, but no other change for a good while")
	_stuck(p, "collect", BotLearn.WAIT - 1000)
	check(p.bot_traits & BotBrain.SPOTTER != 0 and p.bot_traits & (BotBrain.COLLECTOR | BotBrain.PROTECTOR) == BotBrain.PROTECTOR, "...then something else, in place of what was no use (%s)" % BotLearn.names(p.bot_traits))
	BotLearn.helped(p, world)
	_stuck(p, "", 60)
	check(BotLearn.memory(BotBrain.DEVICE + 1).score("collect", BotBrain.SPOTTER) == 1, "that one helped")
	for i in BotLearn.WAIT:
		BotLearn.tick(world)
	for i in 4:
		BotLearn.failed(p, world, "danger")
	_stuck(p, "", 60)
	check(p.bot_traits & (BotBrain.CAUTIOUS | BotBrain.SPOTTER) == BotBrain.CAUTIOUS | BotBrain.SPOTTER, "caught out four times in the same place: Cautious, and what helped stays (%s)" % BotLearn.names(p.bot_traits))
	# not a level 10, and everything locked
	BotLearn.forget()
	await boot([person(0), bot(1, 9, mine), ten.call(2, BotBrain.DANCER, BotBrain.DANCER)])
	_stuck(world.players[1], "collect", 1400)
	check(world.players[1].bot_traits == mine, "a 9 never changes")
	_stuck(world.players[2], "collect", 1400)
	check(world.players[2].bot_traits == BotBrain.DANCER, "nor one with everything locked")
	# someone has it already: they swap
	BotLearn.forget()
	await boot([person(0), ten.call(1, BotBrain.DANCER), ten.call(2, BotBrain.COLLECTOR | BotBrain.SPOTTER | BotBrain.ROAMER)])
	_stuck(world.players[1], "collect", 1400)
	check(world.players[1].bot_traits == BotBrain.COLLECTOR and world.players[2].bot_traits == BotBrain.DANCER | BotBrain.SPOTTER | BotBrain.ROAMER, "the group has a Collector already: two level 10s swap (%s / %s)"
		% [BotLearn.names(world.players[1].bot_traits), BotLearn.names(world.players[2].bot_traits)])
	# the same change on two machines, and one that came too late
	var ends := []
	for machine in 2:
		await boot([person(0), ten.call(1, mine), ten.call(2, BotBrain.HELPER, BotBrain.HELPER)])
		for ev: Dictionary in [{op = "bot_learn", device = BotBrain.DEVICE + 1, take = BotBrain.HUNTER, drop = BotBrain.DANCER, other = -1},
				{op = "bot_learn", device = BotBrain.DEVICE + 1, take = BotBrain.HELPER, drop = BotBrain.HUNTER, other = BotBrain.DEVICE + 2},
				{op = "bot_learn", device = BotBrain.DEVICE + 9, take = BotBrain.HELPER, drop = 0, other = -1}]:
			RosterEvents.apply(world, ev)
		ends.append(str([Session.roster[1].bot_traits, Session.roster[1].bot_learn, world.players[1].bot_traits, world.players[1].bot_learn, Session.roster[2], world.players[2].bot_traits]))
	check(ends[0] == ends[1] and world.players[1].bot_traits == BotBrain.HUNTER | BotBrain.PROTECTOR | BotBrain.WARPS and world.players[2].bot_traits == BotBrain.HELPER,
		"sent as a roster change, it lands the same on every machine (and a swap for a locked one doesn't happen)")
	check(Net.clean_event({op = "bot_learn", device = 1001, take = 4}).is_empty(), "a guest can't ask for one")
	check(Net.clean_event({op = "bot_set", device = 1001, learn = Session.roster[1].bot_learn}).learn == Session.roster[1].bot_learn, "...but its own settings for a bot go through")
	BotLearn.forget()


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


## A stack of bots in the water (the pool in World 1-1): out onto a bank, all still on, whoever's up there or not.
func _out_of_the_water() -> void:
	for one: Array in [["idle", 8, 164.6, 16.8], ["right", 8, 164.6, 16.8], ["left", 4, 161.5, 15.0], ["jump", 4, 158.4, 16.8], ["up", 2, 161.5, 15.0],
			["bots", 2, 161.5, 16.8], ["bots", 8, 164.6, 13.6]]:
		var what: String = one[0]
		var n: int = one[1]
		var ps := await _wet_stack(what != "bots", n, Vector2(float(one[2]), float(one[3])) * 64.0)
		var out := -1
		for t in 300:
			match what:
				"right": cur[0] = Vector3(1, 0, 0)
				"left": cur[0] = Vector3(-1, 0, 0)
				"jump": cur[0] = Vector3(1, 0, InputFrame.JUMP if t % 40 < 12 else 0)
				"up": cur[0] = Vector3(0, -1, 0)
			await ticks(1)
			if ps[0].grounded and not ps[0].in_water:
				out = t
				break
		var x := ps[0].position.x / 64.0
		check(out >= 0 and Stacking.top_of(ps[0]) == ps[n - 1] and StackSync.riders(ps[0]) == n - 1,
			"%d of them in the water (%s): out on the bank, all still on (%d ticks, %d on)" % [n, what, out, StackSync.riders(ps[0])])
		if what in ["left", "right"]:
			check((x < 158.0) if what == "left" else (x > 165.0), "...on the side you point to (%s)" % what)
	var ps := await _wet_stack(true, 4, Vector2(161.5, 13.5) * 64.0)
	for t in 50:
		cur[0] = Vector3(0, 1, InputFrame.DOWN)
		await ticks(1)
	check(ps[0].position.y > 15.5 * 64.0 and ps[0].carried == ps[1], "held down, you take them under (%.1f)" % (ps[0].position.y / 64.0))


## `n` of them in a stack at `at`, in World 1-1, a person sixth up (or on top of a smaller one; or stood on the far side of it).
func _wet_stack(rides: bool, n: int, at: Vector2) -> Array[Player]:
	var who: Array = [person(0)]
	for i in range(1, n if rides else n + 1):
		who.append(bot(i, 6))
	await boot(who, "res://levels/w1_1.json")
	for e in world.entities:
		if e is Enemy:
			e.alive = false  # (nobody to knock them off)
			e.position.y = -9000.0
	var ps: Array[Player] = []
	for q: Player in world.players:
		if q.slot != 0:
			ps.append(q)
	if rides:
		ps.insert(mini(5, n - 1), world.players[0])
	else:
		world.players[0].place(Vector2(168.5 * 64.0, 500.0), false)
	for i in n:
		ps[i].place(at, false)
		if i > 0:
			Stacking.attach(ps[i], ps[i - 1], 0.0)
	return ps


## You (slot 0) and a bot by you, and a walker at column `col` the bot's after if `col` isn't 0; then you pick the bot up.
func _grab_bot(col: int, traits := BotBrain.DEFAULT_TRAITS, pit := Vector2i.ZERO) -> Entity:
	await boot([person(0), bot(1, 8, traits)])
	for x in range(pit.x, pit.y):
		for y in range(12, 16):
			world.level.set_ch(x, y, ".")
	var me: Player = world.players[0]
	var b: Player = world.players[1]
	me.place(Vector2(30 * 64.0, 756.0), false)
	b.place(Vector2(30 * 64.0 + 34.0, 756.0), false)
	await ticks(3)
	var w: Entity = null
	if col != 0:
		w = world.spawn("walker", Vector2(col * 64.0, 768.0), {"dir": 0})
		await ticks(1)
		BotRun.mind(b).after = w
		BotRun.mind(b).after_at = world.tick_count
	b.place(me.position + Vector2(34.0, 0.0), false)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	check(b.carrier == me, "you pick the bot up")
	return w


## Picked up busy, a bot stays on your head and sees it through with the whole stack, then it's yours again (BotBusy).
func _picked_up_busy() -> void:
	print("== picked up busy")
	var w: Entity = await _grab_bot(34)
	var me: Player = world.players[0]
	var b: Player = world.players[1]
	var from := me.position.x
	var drove := 0
	var kept := true
	var far := from
	for i in 170:
		cur[0] = Vector3(-1.0, 0.0, 0)  # (you'd rather go the other way)
		await ticks(1)
		kept = kept and b.carrier == me
		if b.busy_on:
			drove += 1
			far = maxf(far, me.position.x)
			if drove == 1:
				check(StackSync.aura(b) > 0.9, "...it lights up: it has the stack")
		elif drove > 0:
			break
	check(drove > 5 and far > from + 60.0, "...and goes for what it was after, you under it (%d ticks, %d px)" % [drove, int(far - from)])
	check(not is_instance_valid(w) or w.get("dying") == true or not w.alive, "...and gets it")
	check(kept and not b.busy_on and drove <= StackSync.BUSY_MOST, "...never off your head, and done in under two seconds")
	await ticks(50)
	var at := me.position.x
	await ticks(30)
	check(me.position.x < at - 30.0 and b.carrier == me, "...then it's you who steers again")

	# Grab is still yours meanwhile
	await _grab_bot(36)
	me = world.players[0]
	b = world.players[1]
	for i in 40:
		await ticks(1)
		if b.busy_on:
			break
	await ticks(24)
	check(b.busy_on, "a busy bot has the stack")
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	await ticks(StackSync.HOLD)
	check(b.carrier == null and not b.busy_on and b.busy_t == 0, "...and Grab still throws it")

	# not over the edge
	await _grab_bot(36, BotBrain.DEFAULT_TRAITS, Vector2i(33, 35))
	me = world.players[0]
	b = world.players[1]
	var low := me.position.y
	var had_it := false
	for i in 170:
		await ticks(1)
		had_it = had_it or b.busy_on
		low = maxf(low, me.position.y)
	check(had_it and low < 790.0 and not me.dead and me.position.x < 33 * 64.0, "...it doesn't take you down a hole to get there (%d, %d)" % [int(low), int(me.position.x)])

	# nothing to do: yours at once
	await _grab_bot(0)
	me = world.players[0]
	b = world.players[1]
	at = me.position.x
	var took := false
	for i in 50:
		cur[0] = Vector3(-1.0, 0.0, InputFrame.RUN)
		await ticks(1)
		took = took or b.busy_on
	check(not took and me.position.x < at - 150.0 and b.carrier == me, "a bot with nothing on is yours at once")

	# a Rival on your side doesn't struggle
	await _grab_bot(0, BotBrain.DEFAULT_TRAITS | BotBrain.RIVAL)
	await ticks(150)
	check(world.players[1].carrier == world.players[0], "a Rival you've picked up stays, with PvP off")
	# ...with PvP on, and not on your side, it does
	var was_pvp: bool = Session.settings.get("pvp", false)
	Session.settings["pvp"] = true
	await _grab_bot(0, BotBrain.DEFAULT_TRAITS | BotBrain.RIVAL)
	var off := false
	for i in 90:
		await ticks(1)
		off = off or world.players[1].carrier == null
	check(off, "...and fights its way off with PvP on")
	Session.settings["pvp"] = was_pvp

	# a friend in a bubble: it takes you over to pop them
	await boot([person(0), bot(1, 8), person(2)])
	world.lives_on = true  # (bubbles are part of lives)
	me = world.players[0]
	b = world.players[1]
	var mate: Player = world.players[2]
	me.place(Vector2(30 * 64.0, 756.0), false)
	mate.place(Vector2(33 * 64.0, 700.0), false)
	world._bubble_up(mate)
	await ticks(int(Tuning.BUBBLE_MIN_TIME * 30.0) + 2)
	mate.position = Vector2(34 * 64.0, 640.0)
	b.place(me.position + Vector2(34.0, 0.0), false)
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	await ticks(2)
	cur[0] = Vector3.ZERO
	var had_to := false
	var stayed := b.carrier == me
	for i in 150:
		await ticks(1)
		had_to = had_to or b.busy_on
		stayed = stayed and b.carrier == me
		if not mate.bubble:
			break
	await ticks(3)
	check(had_to and stayed and not mate.bubble and not b.busy_on, "a bot after a friend in a bubble takes you over and pops them (%s, %s, %s)" % [had_to, stayed, mate.bubble])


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


## A level 10 bot's page: the slider, the locks, and what can't go together.
func _menu_ten() -> void:
	print("== the menu, level 10")
	await shut()
	Session.roster.clear()
	Net.lobby.clear()
	var lb: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	await ticks(5)
	Net.add_bot()
	lb._toggle_bots()
	await ticks(3)
	var panel := lb.get_node_or_null("BotsPanel") as BotsPanel
	var at := Session.seats_of(Net.lobby).find(true)
	var mine := BotBrain.CLOWN | BotBrain.HELPER | BotBrain.WARPS
	Net.set_bot(at, 0, 7, mine, 17)
	panel.show_bot(at)
	panel._show_tab(0)
	await ticks(3)
	var find := func(what: String) -> Node: return panel.find_child(what, true, false)
	check(find.call("lock%d_%d" % [at, BotBrain.CLOWN]) == null, "no locks below level 10")
	(find.call("skill%d" % at) as HSlider).value = 10
	await ticks(3)
	check(int(Net.lobby[at].bot_skill) == 9 and BotLearn.is_on(Net.lobby[at].bot_learn), "the slider goes to 10: self-improving, playing as a 9")
	check((find.call("skill%d" % at) as HSlider).value == 10 and panel.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == BotLearn.SAYS and l.is_visible_in_tree()), "...and the page says what that means")
	check(find.call("Brain") != null, "...with a brain by its name")
	var got := BotLearn.taken(Net.lobby[at].bot_traits, Net.lobby[at].bot_learn, BotBrain.HUNTER, BotBrain.HELPER)
	Net.set_bot(at, 0, 9, got.traits, 17, got.learn)
	panel.rebuild()
	check(panel.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Picked up itself: Hunter in place of Helper."), "...and what it's picked up itself")
	panel._show_tab(BotsPanel.ALL)
	await ticks(3)
	var serious: Button = find.call("all%d_%d" % [at, BotBrain.SERIOUS])
	var clown: Button = find.call("all%d_%d" % [at, BotBrain.CLOWN])
	panel.nav_at(serious)
	check(clown.get_node_or_null(^"Clash") != null and (find.call("all%d_%d" % [at, BotBrain.DANCER]) as Node).get_node_or_null(^"Clash") != null and (find.call("all%d_%d" % [at, BotBrain.HELPER]) as Node).get_node_or_null(^"Clash") == null,
		"pointing at Serious marks what it can't go with")
	var foot := func() -> String: return " ".join(panel._foot.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	check(str(foot.call()).begins_with("Turns off Clown Also can't go with"), "...and says so beforehand (%s)" % str(foot.call()).left(60))
	(find.call("lock%d_%d" % [at, BotBrain.CLOWN]) as Button).pressed.emit()
	await ticks(3)
	check(BotLearn.read(Net.lobby[at].bot_learn, Net.lobby[at].bot_traits).locks == BotBrain.CLOWN, "its lock shuts")
	serious = find.call("all%d_%d" % [at, BotBrain.SERIOUS])
	serious.pressed.emit()
	await ticks(3)
	check(int(Net.lobby[at].bot_traits) & (BotBrain.SERIOUS | BotBrain.CLOWN) == BotBrain.CLOWN and str(foot.call()).begins_with("Clown is locked"), "...and Serious can't be picked now: Clown is locked")
	(find.call("lock%d_%d" % [at, BotBrain.CLOWN]) as Button).pressed.emit()
	await ticks(3)
	(find.call("all%d_%d" % [at, BotBrain.SERIOUS]) as Button).pressed.emit()
	await ticks(2)
	check(int(Net.lobby[at].bot_traits) & (BotBrain.SERIOUS | BotBrain.CLOWN) == BotBrain.SERIOUS and (find.call("all%d_%d" % [at, BotBrain.CLOWN]) as Node).get_node_or_null(^"Blink") != null, "unlocked it can, and Clown blinks as it goes off")
	panel._show_tab(4)  # (Fun)
	await ticks(2)
	check((find.call("trait%d_%d" % [at, BotBrain.CLOWN]) as Node).find_children("Note", "Label", true, false).any(func(l: Label) -> bool: return l.text == "Turns off Serious"), "the pages by kind say it on the switch")
	for t in BotsPanel.TABS.size():
		panel._show_tab(t)
		await ticks(2)
		var page: Control = find.call("TabPage")
		check(page.size.y <= BotsPanel.PAGE.y + 1.0 and page.size.x <= BotsPanel.PAGE.x + 1.0, "%s fits its page (%s)" % [BotsPanel.TABS[t], page.size])
	panel._show_tab(0)
	await ticks(2)
	(find.call("skill%d" % at) as HSlider).value = 9
	await ticks(3)
	check(Net.lobby[at].bot_learn == "" and int(Net.lobby[at].bot_traits) & (BotBrain.HELPER | BotBrain.HUNTER) == BotBrain.HELPER, "back to 9: Helper again, as it was picked")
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
	BotLessons.clear()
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
