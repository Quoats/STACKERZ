extends Node

## The party games' 3D versions (MapGame, tools/make_3d_modes.py, the lobby's 2D / 3D switch):
## each one loads straight into its arena with its rules running, bots play it a while without a script
## error, and the rules do what the 2D ones do - a stomp costs a heart and a fall a stock (Battle), a coin is
## a point and comes back (Coin Rush), the highest in the ring scores (King), standing paints (Paint) - and
## the clock running out brings up the results.
##   godot --headless --fixed-fps 60 --path . res://tests/mode3d_test.tscn

const LEVELS := ["battle_meadow", "battle_castle", "battle_zorb", "coin_rush", "king_of_the_hill",
	"paint", "paint_blocks", "paint_bounce", "paint_walls", "crumble", "potato", "lava", "survival", "dodgeball",
	"rugby", "waves", "laser_tag", "race"]
var passed := 0
var failed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  " + what)


func _ready() -> void:
	if name != "Mode3DRunner":  # (the scene's own node goes when a level changes scene: run from the root)
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "Mode3DRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	_bubble_pose_tests()
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	_switch()
	for lv in LEVELS:
		await _play(lv)
	await _split()
	print("MODE3D %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## The switch: off, every party pick plays its 2D level; on, the ones with a 3D version play that.
func _switch() -> void:
	var list := Session.party_levels()
	var battle := list.find("res://levels/minigames/battle_meadow.json")
	Session.party = battle
	Session.settings["mode_3d"] = false
	check(Session.party_path() == list[battle], "the 2D / 3D switch off: Battle plays its 2D arena")
	Session.settings["mode_3d"] = true
	check(Session.party_path() == "res://levels/minigames/battle_meadow_3d.json", "...on: its 3D one")
	var race := list.find("res://levels/minigames/race.json")
	Session.party = race
	check(race < 0 or Session.party_path() == "res://levels/minigames/race_3d.json", "...and Race plays its 3D course")
	var missing := list.filter(func(path: String) -> bool: return Session.three_d_version(path) == "")
	check(missing.is_empty(), "every Battle arena and minigame has a 3D version %s" % str(missing))
	Session.party = -1
	check(Session.RULES.has("mode_3d"), "the switch is a game rule (online, the host's goes to everyone)")


## Splitscreen in a party arena: this machine's two people have a window each (the bots none), apart or
## together.
func _split() -> void:
	Session.roster.clear()
	for i in 4:
		Session.roster.append({slot = i, device = (100 + i) if i < 2 else BotBrain.DEVICE + i, color = i * 3, bot_skill = 6})
	Session.play_path = "res://levels/minigames/battle_meadow_3d.json"
	var world: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	for i in 10:
		await get_tree().physics_frame
	var sec: Node = world.section
	var a: MapPlayer = sec.players[0]
	var b: MapPlayer = sec.players[1]
	var md: MapData = sec.map
	var west := md.cell_top(Vector2i(5, 13)) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	var east := md.cell_top(Vector2i(21, 13)) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	for i in 40:
		a.global_position = west
		b.global_position = east
		a.velocity = Vector3.ZERO
		b.velocity = Vector3.ZERO
		await get_tree().process_frame
	var sp: MapSplit = sec.split
	var bots_in := false
	for g: Array in sp.groups:
		for q: MapPlayer in g:
			bots_in = bots_in or q.slot >= 2
	check(sp.active and sp.cells.size() == 2 and not bots_in, "a party arena: two people have a window each, the bots none")
	for i in 40:
		b.global_position = a.global_position + Vector3(1.0, 0, 0)
		b.velocity = Vector3.ZERO
		await get_tree().process_frame
	check(sp.active and sp.cells.size() == 2, "...and still when they stand together")
	var c: MapPlayer = sec.players[2]
	var d: MapPlayer = sec.players[3]
	for i in 5:
		c.global_position = a.global_position + Vector3(2.0, 0, 0)
		d.global_position = east + Vector3(0, 0, 0)
		b.global_position = a.global_position + Vector3(0, 0, 1.0)
		await get_tree().process_frame
	var framed: Array = sec._framed()
	check(framed.has(a) and framed.has(c) and not framed.has(d), "an open arena's camera: this screen's people and the bot beside them, not the far bot")
	for i in 30:
		d.global_position = east
		d.velocity = Vector3.ZERO
		await get_tree().process_frame
	var ml: MapLens = sec.lenses
	check(ml != null and ml._lenses.has(d.slot), "...and the far bot shows in a lens at the screen's edge")
	Session.play_path = ""
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _play(lv: String) -> void:
	Session.roster.clear()
	for i in 4:
		var idle := lv == "lava"  # (bots climb the mountain fast: these checks want the lava, not a winner)
		Session.roster.append({slot = i, device = (100 + i) if idle else BotBrain.DEVICE + i, color = i * 3, bot_skill = 6})
	Session.play_path = "res://levels/minigames/%s_3d.json" % lv
	var world: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	for i in 10:
		await get_tree().physics_frame
	var sec: Node = world.section
	var game: MapGame = sec.get("game") if sec != null else null
	check(world.minigame3d and game != null, "%s: opens straight into its 3D arena with its rules on" % lv)
	if game == null:
		world.queue_free()
		await get_tree().process_frame
		return
	var mg := world.minigame
	var spots := {}
	for q: MapPlayer in sec.players:
		spots[sec.map.cell_of(q.global_position)] = true
	check(spots.size() == sec.players.size(), "%s: everyone starts on a spot of their own" % lv)
	if true:  # (an open arena: its own little island, the island camera, its hills walked on)
		var md: MapData = sec.map
		check(game.open and md.has_relief() and md.camera_mode() == "free" and is_nan(sec.course_yaw),
			"%s: an open island arena (hills, the island camera following everyone)" % lv)
		var stood := {}  # (bots jump about: anyone on the ground at some point in half a second)
		for i in 50:
			await get_tree().physics_frame
			if i >= 20:
				for q: MapPlayer in sec.players:
					if not q.out and not q.bubble and (q.grounded() or q.carrier != null):
						stood[q.slot] = true
		var standing := stood.size()
		var on_hills: int = sec.players.size() if sec.collide != null and sec.collide.terrain else 0
		check(standing >= 2 and on_hills >= 2, "%s: ...its players stand on its ground, walking the terrain itself (%d standing)" % [lv, standing])
	for i in 240:  # (the bots play it a while: no script errors)
		await get_tree().physics_frame
	var a: MapPlayer = sec.players[0]
	var b: MapPlayer = sec.players[1]
	match game.mode:
		"battle":
			b.invuln = 0.0
			mg.hearts[b.slot] = maxi(int(mg.hearts[b.slot]), 2)  # (a stomp that isn't their last heart)
			var hearts := int(mg.hearts[b.slot])
			Session.map_powers[b.slot] = []
			game.on_head_bounce(a, b)
			check(int(mg.hearts[b.slot]) == hearts - 1 or hearts == 1, "%s: a stomp costs a heart" % lv)
			var stocks := int(mg.stocks[b.slot])
			var kos := float(mg.scores.get(a.slot, 0.0))
			game.on_fall(b)
			check(int(mg.stocks[b.slot]) == stocks - 1 and float(mg.scores.get(a.slot, 0.0)) == kos + 1.0,
				"%s: off the edge just after a hit: a stock lost, and a KO for the hitter" % lv)
			check(game.blocks.floor_y(b.global_position) > -INF or b.out,
				"%s: ...and back on the arena (or out)" % lv)
			var boxes: Array = sec.things.things.filter(func(t: Dictionary) -> bool: return str(t.type) == "item_box")
			check(boxes.size() >= 3, "%s: the 2D level's item boxes (%d)" % [lv, boxes.size()])
			if not boxes.is_empty():  # touch one: a power-up, and it's an empty frame a while
				var box: Dictionary = boxes[0]
				for q: MapPlayer in sec.players:
					q.global_position = Vector3(0, -40, 0) if q != a else (box.at as Vector3) + Vector3(0, MapPlayer.FEET + 0.1, 0)
				Session.map_powers[a.slot] = []
				box.cd = 0.0
				for i in 3:
					await get_tree().physics_frame
				check(float(box.cd) > 0.0 and not (box.node as Node3D).visible, "%s: touching an item box takes it (back in a while)" % lv)
			var movers: Array = sec.things.things.filter(func(t: Dictionary) -> bool: return str(t.type) == "mover")
			if lv == "battle_castle":
				check(movers.size() == 1, "%s: the 2D level's moving platform" % lv)
			if not movers.is_empty():  # stand on it: it carries you along
				var mv: Dictionary = movers[0]
				sec._devices[a.slot] = 100  # (still: a pad nobody's holding, not a bot walking off)
				for q: MapPlayer in sec.players:
					q.global_position = Vector3(0, -40, 0) if q != a else (mv.at as Vector3) + Vector3(0, 0.4 + MapPlayer.FEET + 0.05, 0)
					q.velocity = Vector3.ZERO
				for i in 6:
					await get_tree().physics_frame
				var off: float = a.global_position.x - (mv.at as Vector3).x
				var x0: float = a.global_position.x
				for i in 40:
					await get_tree().physics_frame
				check(absf(a.global_position.x - x0) > 0.5 and absf(a.global_position.x - (mv.at as Vector3).x - off) < 0.05,
					"%s: standing on the moving platform carries you with it (%.2f)" % [lv, a.global_position.x - x0])
		"race":
			var far := 0.0
			for q: MapPlayer in sec.players:
				far = maxf(far, q.global_position.x)
			check(far > 24.0 and (game._game.get("route", []) as Array).size() >= 10,
				"%s: the bots follow the winding course's route (furthest x %.1f)" % [lv, far])
			var goals: Array = sec.things.things.filter(func(t: Dictionary) -> bool: return str(t.type) == "goal")
			var falls: Array = sec.things.things.filter(func(t: Dictionary) -> bool: return str(t.type) == "falling")
			check(goals.size() == 1 and falls.size() == 3, "%s: the 2D course's finish flag and falling platforms" % lv)
			if not goals.is_empty():
				for q: MapPlayer in sec.players:
					if q != a:
						q.global_position = Vector3(0, -40, 0)
				a.global_position = (goals[0].at as Vector3) + Vector3(0, MapPlayer.FEET + 0.05, 0)
				a.velocity = Vector3.ZERO
				for i in 4:
					await get_tree().physics_frame
				check(mg.finish.has(a.slot) and float(mg.scores.get(a.slot, 0.0)) == Minigame.RACE_POINTS[0],
					"%s: reaching the flag finishes first (%s)" % [lv, str(mg.finish)])
		"coin_rush":
			var coins: Array = sec._coins.filter(func(c: Dictionary) -> bool: return str(c.get("kind", "coin")) == "coin")
			check(coins.size() >= 10, "%s: coins all over (%d)" % [lv, coins.size()])
			var before := float(mg.scores.get(a.slot, 0.0))
			var wallet := Session.coins_of(a.slot)
			var at: Vector3 = (coins[0].node as Sprite3D).position
			var n: int = sec._coins.size()
			a.global_position = at
			for i in 3:
				await get_tree().physics_frame
			check(float(mg.scores.get(a.slot, 0.0)) >= before + 1.0 and Session.coins_of(a.slot) == wallet,
				"%s: a coin is a point (paid out at the end, not now)" % lv)
			a.global_position = at + Vector3(30, 0, 30)
			for i in int(Minigame.COIN_RETURN * 60.0) + 10:
				await get_tree().physics_frame
			check(sec._coins.any(func(c: Dictionary) -> bool: return (c.node as Sprite3D).position.distance_to(at) < 0.1),
				"%s: ...and it comes back where it was" % lv)
		"king":
			check(game.hills.size() >= 3, "%s: hills for the ring to move between (%d)" % [lv, game.hills.size()])
			var top: Vector3 = game.hills[game.hill]
			for q: MapPlayer in sec.players:
				q.global_position = top + Vector3(20, 2, 20) if q != a else top + Vector3.UP * 0.7
				q.velocity = Vector3.ZERO
			var before := float(mg.scores.get(a.slot, 0.0))
			var reigned := 0  # (the others are dropped off the arena; bots climb back, so: king most of the time)
			for i in 60:
				a.global_position = top + Vector3.UP * 0.7
				await get_tree().physics_frame
				reigned += int(mg.king == a.slot)
			check(float(mg.scores.get(a.slot, 0.0)) > before + 0.5 and reigned >= 31, "%s: standing on the hill scores" % lv)
		"paint":
			for i in 30:
				await get_tree().physics_frame
			check(game.paint.size() > 0 and mg.ranking().size() == 4, "%s: standing paints (%d cells)" % [lv, game.paint.size()])
			var total := 0.0
			for q: MapPlayer in sec.players:
				total += float(mg.scores.get(q.slot, 0.0))
			check(int(total) == game.paint.size(), "%s: everyone's score is the cells in their colour" % lv)
			check(game.mg.rules() == Minigame.RULES["paint"] and game.rules() == Minigame.RULES["paint"], "%s: the 2D game's rules" % lv)
			var roof := -1  # (a solid block up off the floor: its underside a ceiling to paint)
			for i in game.blocks.rects.size():
				var r: Dictionary = game.blocks.rects[i]
				if str(r.kind) == "solid" and int(r.w) < sec.map.width - 2 and float(r.y0) > 2.5 and int(r.x) > 0 and int(r.x) + int(r.w) < sec.map.width - 1:
					var open := true  # (open air under its first cell: not a block sitting on another)
					for o: Dictionary in game.blocks.rects:
						if o != r and str(o.kind) != "glass" and int(o.x) <= int(r.x) and int(o.x) + int(o.w) > int(r.x) 								and float(o.y1) > float(r.y0) - 2.2 and float(o.y0) < float(r.y0):
							open = false
					if open:
						roof = i
						break
			if roof >= 0:  # jump into its underside: the ceiling takes your colour
				var r: Dictionary = game.blocks.rects[roof]
				var under := Vector3((int(r.x) + 0.5) * MapData.CELL, float(r.y0) - 1.6, (int(r.z) + 1.5) * MapData.CELL)
				var hit := false
				for i in 40:
					if i % 20 == 0:
						a.global_position = under
						a.velocity = Vector3(0, 14.0, 0)
					await get_tree().physics_frame
					for k: Vector4i in game.paint:
						if k.x == MapGame.BLOCK_BOTTOM and int(game.paint[k]) == a.slot:
							hit = true
				check(hit, "%s: jumping into a block's underside paints the ceiling" % lv)
		"crumble":
			var floors := {}
			for r: Dictionary in game.blocks.rects:
				if str(r.kind) == "crumble":
					floors[float(r.y1)] = true
			check(floors.size() >= 4, "%s: floors of crumble blocks, one over another, as in 2D (%d)" % [lv, floors.size()])
			var low: Dictionary = {}  # (the lowest floor's widest run of blocks)
			for r: Dictionary in game.blocks.rects:
				if str(r.kind) == "crumble" and (low.is_empty() or float(r.y1) < float(low.y1) - 0.01
						or (absf(float(r.y1) - float(low.y1)) < 0.01 and int(r.w) > int(low.w))):
					low = r
			# run straight across it, fast: every block underfoot still gives way (as in 2D)
			for q: MapPlayer in sec.players:  # (everyone else stood still on the far shore: still in, so it isn't over)
				sec._devices[q.slot] = 100 + q.slot
				q.global_position = (sec.map as MapData).cell_top(Vector2i(1 + q.slot, 13)) + Vector3(0, MapPlayer.FEET + 0.05, 0)
				q.velocity = Vector3.ZERO
			b.global_position = Vector3((int(low.x) + 0.5) * MapData.CELL, float(low.y1) + 0.6, (int(low.z) + int(low.d) * 0.5) * MapData.CELL)
			for i in 10:
				await get_tree().physics_frame
			var cracked := 0
			for i in 50:
				b.velocity.x = 9.0
				await get_tree().physics_frame
			var floor_rects: Array = game.blocks.rects.filter(func(r: Dictionary) -> bool:  # (its whole floor: a round one is many rows)
				return str(r.kind) == "crumble" and absf(float(r.y1) - float(low.y1)) < 0.01)
			for r: Dictionary in floor_rects:
				for key: Vector2i in r.cells:
					if float(r.cells[key].t) >= 0.0 or bool(r.cells[key].gone):
						cracked += 1
			check(cracked >= 4, "%s: sprinting across, the blocks underfoot still crumble (%d over %s out %s age %.1f x %.1f y %.1f)" % [lv, cracked, game.over, b.out, game.blocks.age, b.global_position.x, b.global_position.y])
			for i in 60:
				await get_tree().physics_frame
			var gone := 0
			for r: Dictionary in floor_rects:
				for key: Vector2i in r.cells:
					if bool(r.cells[key].gone):
						gone += 1
			check(gone >= 4, "%s: ...and drop, gone for good (%d)" % [lv, gone])
			game.on_fall(a)
			check(a.out and mg.knocked_out.has(a.slot), "%s: off the bottom is out" % lv)
		"potato":
			var h := game._player(mg.it)
			check(h != null and game._bomb != null and game._bomb.visible, "%s: someone has the bomb, over their head" % lv)
			if h != null:
				var o: MapPlayer = sec.players[0] if h != sec.players[0] else sec.players[1]
				mg.pass_cd = 0.0
				mg.passed_from = -1
				o.global_position = h.global_position + Vector3(0.4, 0, 0)
				await get_tree().physics_frame
				check(mg.it == o.slot, "%s: a touch passes it on" % lv)
				mg.fuse = 0.02
				for i in 3:
					await get_tree().physics_frame
				check(o.out, "%s: when it blows, whoever has it is out" % lv)
		"lava":
			var built: float = game._gen_y
			a.global_position.y = built - 2.0  # (high up the tower: it builds on above)
			for i in 2:
				await get_tree().physics_frame
			check(game._gen_y > built + 5.0, "%s: the tower builds itself on up as you climb (%.1f -> %.1f)" % [lv, built, game._gen_y])
			check(mg.endless, "%s: endless, as the 2D tower" % lv)
			a.global_position.y = game._gen_y + 150.0  # (a long way up: now and then a ledge has an item box, as in 2D)
			for i in 2:
				await get_tree().physics_frame
			var items: int = sec.things.things.filter(func(t: Dictionary) -> bool: return str(t.type) == "item_box").size()
			check(items > 0, "%s: item boxes on some ledges, as the 2D tower's (%d)" % [lv, items])
			a.global_position.y = built - 2.0
			var y0: float = game.lava_y
			for i in 240:
				for q: MapPlayer in sec.players:  # (kept up out of it while it rises)
					if q != b:
						q.global_position = Vector3(q.global_position.x, game.lava_y + 4.0, q.global_position.z)
						q.velocity = Vector3.ZERO
				await get_tree().physics_frame
			check(game.lava_y > y0 + 0.5, "%s: the lava rises, as fast as in 2D (%.2f -> %.2f)" % [lv, y0, game.lava_y])
			check(b.out, "%s: whoever's left in it is out" % lv)
		"survival":
			for i in int(Minigame.DISASTER_FIRST * 60.0) + 30:
				await get_tree().physics_frame
			check(not game.hazards.is_empty() or game._seq > 0, "%s: disasters come" % lv)
			b.invuln = 0.0
			game.hazards.append({"kind": MapGame.STRIKE, "x": b.global_position.x, "half": 1.0, "warn": 0.0, "act": 0.3})
			b.global_position.y += 6.0  # (high up: a column comes straight down through everything, as in 2D)
			for i in 3:
				await get_tree().physics_frame
			check(b.out, "%s: a meteor column where you are is out, however high you are" % lv)
			var c: MapPlayer = sec.players[2]
			c.invuln = 0.0
			game.hazards.append({"kind": MapGame.LASER, "y": c.global_position.y - MapPlayer.FEET + 0.5, "warn": 0.0, "act": 0.4})
			for i in 3:
				await get_tree().physics_frame
			check(c.out, "%s: the laser across the arena at your height is out" % lv)
		"dodgeball":
			check(game.balls.size() == Minigame.DODGE_BALLS, "%s: balls on the court" % lv)
			var ball: Dictionary = game.balls[0]
			ball.holder = -1
			ball.live = false
			for k in range(1, game.balls.size()):  # (the rest held out of the way: nobody near one to grab)
				game.balls[k].holder = sec.players[3].slot
			ball.at = Vector3(sec.map.width * MapData.CELL * 0.5, game._floor_y() + 0.6, sec.map.depth * MapData.CELL * 0.5)
			a.global_position = ball.at  # (on the court's floor: wherever the bots left it, it might be up on a ledge)
			a.velocity = Vector3.ZERO
			check(game.on_grab(a) and int(ball.holder) == a.slot, "%s: Grab picks a ball up" % lv)
			b.invuln = 0.0
			b.bot_skill = 0  # (never puts its hands up: this is about a hit, not a catch)
			b.global_position = a.global_position + Vector3(3.0, 0, 0)
			a.face_dir = Vector3.RIGHT
			var hearts := int(mg.hearts[b.slot])
			var pts := float(mg.scores.get(a.slot, 0.0))
			var stand := a.global_position
			var aside: Array[MapPlayer] = []  # (the other two out of the ball's way: a throw that meets them first is theirs)
			for q: MapPlayer in sec.players:
				if q != a and q != b:
					aside.append(q)
			game.on_grab(a)
			for i in 30:  # (both held where they are: the thrower's a bot, and a sprint's kick would carry it off)
				a.global_position = stand
				a.velocity = Vector3.ZERO
				b.global_position = stand + Vector3(3.0, 0, 0)
				b.velocity = Vector3.ZERO  # (a low-skill bot hops about now and then: kept on the floor, in the ball's way)
				for j in aside.size():
					aside[j].global_position = stand + Vector3(-6.0, 0, -2.0 + 4.0 * j)
					aside[j].velocity = Vector3.ZERO
				await get_tree().physics_frame
			check(int(mg.hearts[b.slot]) == hearts - 1 and float(mg.scores.get(a.slot, 0.0)) >= pts + 1.0,  # (a bot: it may score again)
				"%s: ...and a throw that hits costs them a heart, a point for you (hearts %d->%d, ball %s live %s holder %s, a %s b %s)" % [lv, hearts, int(mg.hearts[b.slot]), str(ball.at), str(ball.live), str(ball.holder), str(a.global_position), str(b.global_position)])
		"rugby":
			_hold_still(sec)  # (an open pitch: bots would stack up and wander about)
			check(game.hills.size() == 2 and game.balls.size() == 1, "%s: two end zones and a ball" % lv)
			await get_tree().physics_frame
			var red: MapPlayer = sec.players[0]  # (P1: red, scores in the east end zone)
			var ball: Dictionary = game.balls[0]
			ball.holder = red.slot
			for q: MapPlayer in sec.players:
				if q != red:
					q.global_position = game._middle() + Vector3(0, 0, 30)  # (nobody to tackle)
			var east: Vector3 = game.hills[1 - game._red_zone()]
			for i in 10:
				red.global_position = east + Vector3.UP * 0.6
				await get_tree().physics_frame
			check(mg.team_score[0] == 1, "%s: the ball carried into their end zone is a try" % lv)
		"waves":
			_hold_still(sec)  # (an open island: bots would wander off the fort)
			for i in sec.players.size():  # (all back up on the fort to start)
				var q: MapPlayer = sec.players[i]
				q.out = false
				q.global_position = game.spawns[i % game.spawns.size()]
			for i in int(Minigame.WAVE_BREAK * 60.0) + 20:
				await get_tree().physics_frame
			check(mg.wave == 1 and not game.wave_left.is_empty(), "%s: the first wave comes in (%d)" % [lv, game.wave_left.size()])
			if not game.wave_left.is_empty():
				var f: MapEnemies.Foe = game.wave_left[0]
				for q: MapPlayer in sec.players:
					q.invuln = 5.0
				a.global_position = f.at + Vector3(0.5, 0.5, 0)
				var before := float(mg.scores.get(a.slot, 0.0))
				sec.enemies._down(f, Vector3.ZERO)
				await get_tree().physics_frame
				check(float(mg.scores.get(a.slot, 0.0)) >= before + 1.0, "%s: one beaten is a point" % lv)
		"laser_tag":
			await get_tree().physics_frame
			check(sec.players.all(func(q: MapPlayer) -> bool: return Session.map_powers_for(q.slot).has("blaster")), "%s: everyone has a Blaster" % lv)
			b.invuln = 0.0
			var pts := float(mg.scores.get(a.slot, 0.0))
			check(game.shot_hits(b.global_position, a, 0.45) and float(mg.scores.get(a.slot, 0.0)) == pts + 1.0, "%s: a shot that hits is a tag" % lv)
	mg.time_left = 0.05
	if game.mode == "lava":  # (endless: no bell - the last one standing ends it)
		for q: MapPlayer in sec.players:
			if q != a:
				game._out(q)
	for i in 10:
		await get_tree().physics_frame
	check(game.over and float(sec.get("_game_results_t")) >= 0.0 and sec.hud.clear_screen != null
		and (sec.hud.clear_screen.data.rows as Array).size() == sec.players.size(), "%s: time's up: the results, ranked" % lv)
	Session.play_path = ""
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## Every player still (an idle pad, not a bot), none stacked on anyone: an open arena's bots roam and climb.
func _hold_still(sec: Node) -> void:
	for q: MapPlayer in sec.players:
		sec._devices[q.slot] = 100
		if q.carrier != null or q.carried != null:
			MapStacking.dismount(q.carried if q.carried != null else q, Vector3.ZERO)
		q.velocity = Vector3.ZERO


## The bubble's curled-up pose (RigModel._add_bubble): there, every capsule its idle length, and curled - the knees
## up by the chest, the head down level with them, the whole figure about half its standing height.
func _bubble_pose_tests() -> void:
	var d := RigModel.data()
	if d.is_empty():
		return
	var b: Array = d.anims.get("bubble", [])
	check(b.size() == 4 and int(b[1]) == RigModel.CURL_FRAMES, "a curled-up bubble pose is made for the figures")
	if b.is_empty():
		return
	var idle: PackedVector3Array = d.frames[int(d.anims.idle[0])]
	var worst := 0.0
	var tall := -INF
	var low := INF
	for k in int(b[1]):
		var f: PackedVector3Array = d.frames[int(b[0]) + k]
		for i in range(0, f.size(), 2):
			worst = maxf(worst, absf(f[i].distance_to(f[i + 1]) - idle[i].distance_to(idle[i + 1])))
			tall = maxf(tall, maxf(f[i].y, f[i + 1].y))
			low = minf(low, minf(f[i].y, f[i + 1].y))
	check(worst < 0.01, "...every capsule keeps its length (off by %.3f at most)" % worst)
	var f0: PackedVector3Array = d.frames[int(b[0])]
	var stand := idle[11].y - minf(idle[15].y, idle[21].y)
	check(tall - low < stand * 0.6, "...a ball about half as tall as standing (%.1f of %.1f)" % [tall - low, stand])
	check(f0[13].y > f0[0].y + 3.0 and f0[13].x > f0[0].x + 6.0, "...the knees pulled up ahead of the hips (%s)" % f0[13])
	check(f0[11].y < f0[7].y + 4.0, "...the head tucked down, not up over the shoulders (%s)" % f0[11])
