extends Node

## Every move and combo, driven through the real World with scripted inputs, on
## a purpose-built level (tests/levels/moveset.json): a long flat floor, a
## plateau to walk and roll off (columns 90-99, 4 tiles up), a one-way ledge
## (row 9, columns 20-27), a 45-degree hill (up columns 108-111, top 112-115,
## down 116-119), a mound with a half-block crawl space (columns 60-67), a lone
## half block (70-72, row 11), two bricks (76-77, row 9) and a ? block (80, row 9),
## plus a crawl tunnel added at runtime.
## Run:  godot --headless --path . res://tests/moveset_test.tscn

const J := InputFrame.JUMP
const RUN := InputFrame.RUN
const GRAB := InputFrame.GRAB
const CROUCH := InputFrame.CROUCH
const SPIN := InputFrame.SPIN
const DOWN := InputFrame.DOWN   # a pad's stick / D-pad held down
const POUND := InputFrame.POUND # RT

const FLOOR := 756.0      # standing origin y on the floor (feet 12 px below)
const PLATEAU := 500.0    # standing on the plateau
const LEDGE := 564.0      # standing on the one-way ledge
const HILL := 500.0       # standing on the hill's flat top (row 8)
const TUNNEL := Rect2(40 * 64, 600, 10 * 64, 136)  # leaves 32 px above the floor

var world: World
var cur: Dictionary = {}
var passed := 0
var failed := 0


func _ready() -> void:
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.settings["lives"] = false
	Session.levels_override.assign(["res://tests/levels/moveset.json"])
	await get_tree().process_frame
	await _run()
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


func press(slot: int, buttons: int, x := 0.0) -> void:
	cur[slot] = Vector3(x, 0, buttons)


func p(i: int) -> Player:
	return world.players[i]


func boot(count: int) -> void:
	if world != null:
		world.queue_free()
		await get_tree().process_frame
	Session.roster.clear()
	Session.map_powers.clear()
	for i in count:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	Session.level_index = 0
	cur.clear()
	world = load("res://scenes/world.tscn").instantiate()
	world.input_provider = func(slot: int, _t: int) -> Vector3: return cur.get(slot, Vector3.ZERO)
	get_tree().root.add_child(world)
	await ticks(20)


## Stand a player at column `cx` (center), facing right, and settle.
func put(slot: int, cx: float, y := FLOOR) -> void:
	if p(slot).carrier != null:
		Stacking.detach(p(slot), Vector2.ZERO)
	if p(slot).carried != null:
		Stacking.detach(p(slot).carried, Vector2.ZERO)
	p(slot).place(Vector2((cx + 0.5) * 64.0, y), false)
	p(slot).facing = 1
	press(slot, 0)
	world.camera.track(world.players, 0.0, true)
	await ticks(4)


## Run right until x passes `x`, at most `limit` ticks.
func run_to(slot: int, x: float, limit := 240) -> void:
	press(slot, RUN, 1.0)
	for i in limit:
		if p(slot).position.x >= x:
			return
		await ticks(1)


func until(cond: Callable, limit: int) -> bool:
	for i in limit:
		if cond.call():
			return true
		await ticks(1)
	return cond.call()


func _run() -> void:
	_keyboard_mapping()
	await _quick_taps()
	await _lobby_keys()
	await _basics()
	await _spin()
	await _crouch()
	await _slide()
	await _roll()
	await _slope_roll()
	await _roll_moves()
	await _carry_roll()
	await _roll_tiers()
	await _roll_wall()
	await _bot_team()
	await _bot_signals()
	await _bot_pile()
	await _bot_flag()
	await _bot_rolling()
	await _bot_sums()
	await _bots_in_a_level()
	await _bot_achievements()
	await _bot_teams()
	_remembering()
	await _mini_menus()
	await _dances()
	await _emotes_and_shoes()
	await _wiimote()
	await _keyboards()
	_stick_settings()
	await _both_buttons()
	await _full_inventory()
	await _grab_switches()
	await _offscreen_lens()
	await _bot_camera()
	await _props()
	await _mini_colour_keeps_hud()
	await _mini_runs_rows()
	await _mini_in_a_crowd()
	await _mini_overlap()
	await _top_row()
	await _lobby_first_look()
	await _twenty_four()
	await _pound_jump()
	await _one_way()
	await _combos()
	await _triple_jump()
	await _crawl_spaces()
	await _attacks()
	await _pound()
	await _air_moves()
	await _walls()
	await _team_moves()
	await _mounts()
	await _new_terrain()
	await _new_things()
	await _new_enemies()


## A wall built at runtime: column `cx`, rows 2-11 (640 px tall, on the floor).
func _wall(cx: int) -> void:
	var wall := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(64, 640)
	cs.shape = rs
	wall.position = Vector2(cx * 64.0 + 32.0, 128.0 + 320.0)
	wall.add_child(cs)
	world.add_child(wall)


## Mario's wall slide and wall jump, on walls built at runtime: column 30 (and,
## for the shaft, 33).
func _walls() -> void:
	print("== wall slide and wall jump")
	await boot(1)
	_wall(30)
	await put(0, 29, 200.0)
	press(0, 0, 1.0)  # in the air, pushing into the wall
	check(await until(func() -> bool: return p(0).wall_dir == 1, 90), "falling against a wall while pushing into it grabs it")
	await ticks(20)
	check(absf(p(0).velocity.y - Tuning.WALL_SLIDE_SPEED) < 1.0 and p(0).facing == -1
		and p(0).sprite.animation == &"wall_slide", "...and you slide down it slowly, facing away from it (%.0f px/s)" % p(0).velocity.y)
	press(0, J, 1.0)
	await ticks(1)
	check(p(0).velocity.x < -300.0 and p(0).velocity.y < -800.0 and p(0).facing == -1 and p(0).wall_dir == 0,
		"Jump kicks off it, up and away")
	await ticks(4)
	check(p(0).velocity.x < -300.0, "...carrying you clear, even holding toward the wall")
	press(0, 0, 1.0)
	var back := await until(func() -> bool: return p(0).wall_t > 0.0, 90)
	check(back and not p(0).can_wall_jump(), "back on the same wall, you can't kick off it again before landing")
	press(0, 0, 0.0)
	check(await until(func() -> bool: return p(0).grounded, 120) and p(0).kicked_side == 0, "...landing lets you again")

	await put(0, 29, 200.0)
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).wall_dir == 1, 90)
	await ticks(10)
	press(0, 0, 0.0)
	await ticks(12)
	check(p(0).wall_dir == 0 and p(0).velocity.y > Tuning.WALL_SLIDE_SPEED + 150.0, "letting go drops you off the wall")
	await put(0, 29, 200.0)
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).wall_dir == 1, 90)
	press(0, 0, -1.0)
	await ticks(2)
	press(0, J, -1.0)
	await ticks(1)
	check(p(0).velocity.x < -300.0 and p(0).velocity.y < -800.0, "pushing away and jumping a moment later still kicks off")
	press(0, 0)
	await ticks(1)

	await boot(1)  # a shaft: two walls facing each other, 128 px apart
	_wall(30)
	_wall(33)
	await put(0, 31.5)
	var dir := 1.0
	press(0, J, dir)
	var top := p(0).position.y
	var kicks := 0
	for i in 420:
		await ticks(1)
		top = minf(top, p(0).position.y)
		var held := (int(cur[0].z) & J) != 0
		if p(0).can_wall_jump():
			if held:
				press(0, 0, dir)  # let go of Jump for a tick...
			else:
				dir = -float(p(0).wall_side)
				press(0, J, dir)  # ...and press it again: kick
				kicks += 1
		else:
			press(0, J if held else 0, dir)
		if p(0).position.y < 100.0:
			break
	check(kicks >= 3 and top < FLOOR - 450.0, "two walls facing each other climb, kicking back and forth (%d kicks, %d px up)"
		% [kicks, FLOOR - top])

	await boot(1)
	_wall(30)
	await put(0, 29, 200.0)
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).wall_dir == 1, 90)
	press(0, POUND, 1.0)
	await ticks(3)
	check(p(0).wall_dir == 0 and p(0).pound != Player.Pound.NONE, "a ground pound lets go of the wall and drops")
	press(0, 0)

	await boot(1)  # Climbing Claws: hold on, climb, and kick off the same wall again
	_wall(30)
	p(0).give("claws")
	await put(0, 29, 300.0)
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).wall_dir == 1, 90)
	await ticks(10)
	var y0 := p(0).position.y
	await ticks(10)
	check(p(0).wall_dir == 1 and absf(p(0).position.y - y0) < 1.0, "Climbing Claws: you hold on to a wall instead of sliding")
	cur[0] = Vector3(1.0, -1.0, 0)  # holding up (the stick)
	await ticks(20)
	check(p(0).position.y < y0 - 40.0, "...and climb it holding up")
	press(0, J, 1.0)
	await ticks(1)
	press(0, 0, 1.0)
	var regrabbed := await until(func() -> bool: return p(0).wall_dir == 1, 90)
	check(regrabbed and p(0).can_wall_jump(), "...and can kick off the same wall again and again")
	press(0, 0)


func _alive(type: String, filter := func(_e: Entity) -> bool: return true) -> int:
	return world.entities.filter(func(e: Entity) -> bool: return e.type == type and e.alive and filter.call(e)).size()


## The ten newer enemies, one behaviour each (states: 0 is each one's resting state).
func _new_enemies() -> void:
	print("== newer enemies")
	var feet := FLOOR + Tuning.FEET_Y

	await boot(1)
	var ch: Entity = world.spawn("charger", Vector2(36.5 * 64.0, feet), {"dir": -1})
	await put(0, 30)
	var charged := await until(func() -> bool: return ch.state == 2, 90)
	await ticks(2)
	check(charged and ch.velocity.x < -300.0, "a charger that sees you on its level charges")
	check(await until(func() -> bool: return p(0).dead, 90), "...and runs you over")

	await boot(1)
	world.level.set_ch(39, 10, "B")
	var bm: Entity = world.spawn("bomber", Vector2(40.5 * 64.0, feet), {"dir": -1, "speed": 0})
	var victim: Entity = world.spawn("walker", Vector2(41.5 * 64.0, feet), {"speed": 0})
	await put(0, 40, FLOOR - 150.0)
	check(await until(func() -> bool: return bm.state != 0, 60), "stomping a bomber lights its fuse")
	await put(0, 52)
	var boomed := await until(func() -> bool: return not is_instance_valid(bm) or not bm.alive, 220)
	check(boomed, "...and it blows up")
	check(world.level.ch_str(39, 10) == "." and (not is_instance_valid(victim) or not victim.alive or victim.dying), "the blast smashes bricks and knocks out enemies")
	check(not p(0).dead, "standing clear of it is safe")

	await boot(1)
	var perch := Vector2(46.5 * 64.0, 7.0 * 64.0)
	var dv: Entity = world.spawn("diver", perch)
	await put(0, 44)
	p(0).invuln = 99.0
	check(await until(func() -> bool: return dv.state == 1, 30), "a diver swoops at players below it")
	await put(0, 30)
	p(0).invuln = 99.0
	check(await until(func() -> bool: return dv.state == 0 and dv.position.distance_to(perch) < 1.0, 300), "...then flies back to its perch")

	await boot(1)
	world.spawn("splitter", Vector2(50.5 * 64.0, feet), {"dir": -1})
	await put(0, 50, FLOOR - 200.0)
	check(await until(func() -> bool: return _alive("splitter", func(e: Entity) -> bool: return not e.big) == 2, 60),
		"stomping a big splitter splits it into two small ones")

	await boot(1)
	var ml: Entity = world.spawn("mole", Vector2(56.5 * 64.0, feet))
	check(ml.hit_rect() == Rect2(), "a tunnelling mole can't be touched")
	await put(0, 53)
	p(0).invuln = 99.0
	var popped := await until(func() -> bool: return ml.state == 1, 240)
	check(popped and absf(ml.position.x - p(0).position.x) < 40.0, "a mole tunnels over and pops up beside you")

	await boot(1)
	var jl: Entity = world.spawn("jelly", Vector2(84.5 * 64.0, feet), {"range": 0})
	await put(0, 84, FLOOR - 220.0)
	var top := FLOOR
	for i in 90:
		top = minf(top, p(0).position.y)
		await ticks(1)
	check(FLOOR - top > 260.0 and jl.alive and not jl.dying and not p(0).dead,
		"landing on a jelly bounces you high (%.0f px) and leaves it be" % (FLOOR - top))

	await boot(1)
	var sp: Entity = world.spawn("spider", Vector2(30.5 * 64.0, 5.0 * 64.0))
	await put(0, 30)
	p(0).invuln = 99.0
	var dropped := await until(func() -> bool: return sp.state == 2, 120)
	check(dropped and sp.position.y > 9.0 * 64.0, "a spider drops on its thread onto players below")
	await put(0, 40)
	check(await until(func() -> bool: return sp.state == 0, 300) and absf(sp.position.y - 5.0 * 64.0) < 1.0, "...and climbs back up")

	await boot(1)
	world.spawn("dropper", Vector2(34.5 * 64.0, 4.0 * 64.0))
	await put(0, 34)
	p(0).invuln = 99.0
	check(await until(func() -> bool: return _alive("spiky") > 0, 240), "a dropper drops spiky enemies on players")

	await boot(1)
	var pf: Entity = world.spawn("puffer", Vector2(44.5 * 64.0, feet), {"dir": -1})
	await put(0, 40)
	p(0).invuln = 99.0
	check(await until(func() -> bool: return pf.puffed > 0.0, 150) and not pf.stompable and not pf.spin_kills,
		"a puffer puffs up spiky when you come close")
	await put(0, 30)
	check(await until(func() -> bool: return pf.puffed == 0.0, 200) and pf.stompable, "...and shrinks back after a while")

	await boot(1)
	var mm: Entity = world.spawn("mimic", Vector2(34.5 * 64.0, 9.0 * 64.0))
	await put(0, 34)
	await ticks(20)
	check(mm.state == 0 and not mm.harmful, "a mimic up in the air sleeps while you're underneath it")
	press(0, J); await ticks(30); press(0, 0)
	check(mm.dying, "...and bonking it from below knocks it out")
	var m2: Entity = world.spawn("mimic", Vector2(40.5 * 64.0, feet))
	await put(0, 38)
	await ticks(5)
	check(m2.state == 1 and m2.harmful, "one at your height wakes up and comes for you")


## The editor's newer tiles, painted into the floor (row 12) at runtime: their
## collision is the floor's, their effect comes from the character underfoot.
func _new_terrain() -> void:
	print("== ice, conveyors, bounce blocks, crumble blocks, ladders")
	await boot(1)
	var lvl := world.level
	await put(0, 4)
	await run_to(0, 12 * 64.0)
	press(0, 0); await ticks(60)
	var stop_plain := p(0).position.x - 12 * 64.0
	for x in range(4, 30):
		lvl.set_ch(x, 12, "I")
	await put(0, 4)
	await run_to(0, 12 * 64.0)
	press(0, 0); await ticks(60)
	var stop_ice := p(0).position.x - 12 * 64.0
	check(stop_ice > stop_plain + 100.0, "ice blocks slide (stopped after %.0f px, %.0f on plain ground)" % [stop_ice, stop_plain])

	for x in range(30, 34):
		lvl.set_ch(x, 12, ">")
	await put(0, 31)
	var x0 := p(0).position.x
	await ticks(30)
	check(p(0).position.x > x0 + 50.0 and absf(p(0).velocity.x) < 1.0, "a conveyor carries you along (its speed isn't yours)")

	lvl.set_ch(36, 12, "N")
	await put(0, 36, FLOOR - 64.0)
	var top := FLOOR
	for i in 60:
		top = minf(top, p(0).position.y)
		await ticks(1)
	check(FLOOR - top > 300.0, "a bounce block throws you up (%.0f px)" % (FLOOR - top))

	lvl.set_ch(42, 9, "X")
	await put(0, 42, 9 * 64.0 - Tuning.FEET_Y)
	check(p(0).grounded and lvl.ch_str(42, 9) == "X", "you can stand on a crumble block...")
	await ticks(40)
	check(lvl.ch_str(42, 9) == "." and p(0).position.y > 9 * 64.0, "...for a moment, then it gives way")

	for y in range(5, 12):
		lvl.set_ch(38, y, "|")
	await put(0, 38)
	cur[0] = Vector3(0, -1, 0); await ticks(60)
	check(p(0).ladder and p(0).position.y < FLOOR - 150.0, "holding up on a ladder climbs it")
	cur[0] = Vector3(0, 0, 0); await ticks(20)
	var hang := p(0).position.y
	check(p(0).ladder and absf(p(0).position.y - hang) < 1.0, "letting go of the stick hangs on")
	press(0, J); await ticks(2); press(0, 0)
	check(not p(0).ladder and p(0).velocity.y < 0.0, "jump lets go of the ladder")
	await ticks(10)
	cur[0] = Vector3(0, -1, 0); await ticks(10)
	check(p(0).ladder, "holding up grabs it again in the air")
	cur[0] = Vector3(0, 1, 0)
	await until(func() -> bool: return not p(0).ladder, 200)
	check(not p(0).ladder and p(0).grounded, "climbing down to the floor steps off")


## The editor's newer things: fan, bumper, timer switch, saw, 1-up heart.
func _new_things() -> void:
	print("== fans, bumpers, timer switches, saws, hearts")
	await boot(1)
	var feet := FLOOR + Tuning.FEET_Y
	world.spawn("fan", Vector2(50.5 * 64.0, feet), {"w": 2, "h": 6})
	await put(0, 50)
	await ticks(50)
	check(p(0).position.y < FLOOR - 150.0 and not p(0).grounded, "a fan blows you up (%.0f px)" % (FLOOR - p(0).position.y))
	await put(0, 44)
	await ticks(30)
	check(p(0).grounded, "...but not beside it")

	world.spawn("bumper", Vector2(56.5 * 64.0, feet))
	await put(0, 53)
	press(0, 0, 1.0)
	var bounced := await until(func() -> bool: return p(0).velocity.x < -300.0, 120)
	check(bounced and not p(0).grounded, "a bumper throws you back")
	press(0, 0)

	var sw: Entity = world.spawn("pswitch", Vector2(84.5 * 64.0, feet), {"channel": 3, "time": 2})
	await put(0, 84, FLOOR - 120.0)
	await until(func() -> bool: return sw.on_t > 0.0, 60)
	await ticks(2)
	check(world.channel(3) and p(0).velocity.y < 0.0, "stomping a timer switch powers its channel (and bounces you)")
	await put(0, 82)
	await ticks(140)
	check(not world.channel(3) and sw.on_t == 0.0, "...until its time runs out")

	var lives := p(0).lives
	world.spawn("heart", Vector2(86.5 * 64.0, feet))
	await put(0, 86)
	await ticks(4)
	check(p(0).lives == lives + 1, "a 1-up heart is an extra life")
	var heart_note := "%s found a Heart" % Session.tag_of(0)
	check(p(0).cheer_t > 0.0 and world.get_children().any(func(c: Node) -> bool: return c is CrownGet.Show2D)
		and world.hud._toasts.get_children().any(func(t: Node) -> bool: return heart_note in str(t.get(&"text"))),
		"...held up overhead while they cheer, with a note of who found it")
	await until(func() -> bool: return p(0).cheer_t <= 0.0 and p(0).invuln <= 0.0, 200)
	check(p(0).cheer_t <= 0.0 and not world.get_children().any(func(c: Node) -> bool: return c is CrownGet.Show2D and not c.is_queued_for_deletion()),
		"...then plays on")

	p(0).give("speed")
	world.spawn("saw", Vector2(87.5 * 64.0, FLOOR), {"path": "0,0"})
	await put(0, 87)
	await ticks(4)
	check(p(0).power == "" and p(0).invuln > 0.0, "a saw hurts")


## Real key presses through InputHub: S is "down" (crouch, crawl, slide, never a
## roll), C is the crouch button that rolls; keyboard 2 uses Down / Numpad 5.
## Half blocks ("-"): solid in the top half of the cell, so only a crouch fits under.
func _crawl_spaces() -> void:
	print("== crawl spaces (half blocks)")
	await boot(1)
	await put(0, 56)
	press(0, 0, 1.0); await ticks(80)
	check(p(0).position.x < 60 * 64.0, "standing, you can't walk under a half block")
	press(0, CROUCH, 1.0); await ticks(40)
	check(p(0).position.x > 60 * 64.0 + 30.0 and p(0).mode == Player.Mode.CRAWL, "crawling fits under it")
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).position.x > 68 * 64.0 + 30.0, 400)
	await ticks(4)
	check(p(0).position.x > 68 * 64.0 and p(0).mode == Player.Mode.NORMAL, "you crawl out the far side and stand up")
	await put(0, 56)
	await run_to(0, 58 * 64.0)
	press(0, RUN | CROUCH, 1.0); await ticks(50)
	check(p(0).position.x > 60 * 64.0 + 20.0 and p(0).mode != Player.Mode.NORMAL, "a roll goes under it too")
	await put(0, 71, 11 * 64.0 - Tuning.FEET_Y - 1.0)
	await ticks(20)
	check(p(0).grounded and absf(p(0).position.y - (11 * 64.0 - Tuning.FEET_Y)) < 2.0, "you can stand on top of a half block")


## Rolls and fast slides bowl enemies over; what a spin can't beat still hurts.
func _attacks() -> void:
	print("== roll and slide attacks")
	await boot(1)
	await put(0, 4)
	await run_to(0, 10 * 64.0)
	var w: Entity = world.spawn("walker", Vector2(p(0).position.x + 100.0, FLOOR + Tuning.FEET_Y), {"dir": -1})
	press(0, RUN | CROUCH, 1.0)
	await until(func() -> bool: return w.dying or p(0).position.x > 16 * 64.0, 120)
	check(w.dying and not p(0).dead and p(0).power == "" and p(0).invuln == 0.0, "rolling into a walker knocks it over, no damage")
	press(0, 0); await ticks(40)
	await put(0, 30)
	await run_to(0, 36 * 64.0)
	w = world.spawn("walker", Vector2(p(0).position.x + 70.0, FLOOR + Tuning.FEET_Y), {"dir": -1})
	press(0, RUN | DOWN, 1.0)
	await until(func() -> bool: return w.dying or p(0).position.x > 43 * 64.0, 120)
	check(w.dying and p(0).invuln == 0.0, "a fast slide does too")
	press(0, 0); await ticks(40)
	await put(0, 4)
	p(0).give("speed")
	await run_to(0, 10 * 64.0)
	var s: Entity = world.spawn("spiky", Vector2(p(0).position.x + 100.0, FLOOR + Tuning.FEET_Y), {"dir": -1})
	press(0, RUN | CROUCH, 1.0)
	await until(func() -> bool: return p(0).power == "" or p(0).position.x > 16 * 64.0, 120)
	check(p(0).power == "" and not s.dying, "rolling into spikes still hurts")
	press(0, 0); await ticks(10)


## Down in mid-air: a flip, then straight down. It smashes bricks, bumps blocks,
## flattens enemies and friends, and the landing shakes everyone nearby off their feet.
func _pound() -> void:
	print("== ground pound")
	await boot(2)
	await put(0, 30)
	await put(1, 31)
	press(0, J); await ticks(14)
	press(0, DOWN); await ticks(2)
	check(p(0).pound == Player.Pound.WINDUP and p(0).velocity == Vector2.ZERO, "down in the air starts a ground pound: hang and flip")
	await ticks(int(Tuning.POUND_WINDUP * 60.0) + 2)
	check(p(0).pound == Player.Pound.DROP and p(0).velocity.y == Tuning.POUND_SPEED, "...then drop straight down fast")
	await until(func() -> bool: return p(0).grounded, 60)
	check(p(0).grounded and p(0).pound == Player.Pound.NONE, "the pound ends on the ground")
	await ticks(1)
	check(not p(1).grounded and p(1).velocity.y < 0.0, "the landing bounces a nearby friend off their feet")
	press(0, 0); await ticks(60)

	await put(0, 76, 300.0)
	p(0).position.x = 77.0 * 64.0
	await ticks(2)
	press(0, DOWN); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(0).grounded, 120)
	check(world.level.ch_str(76, 9) == "." and world.level.ch_str(77, 9) == "." and absf(p(0).position.y - FLOOR) < 2.0,
		"a pound smashes through bricks and keeps going")
	var items := world.entities.filter(func(e: Entity) -> bool: return e.type == "powerup").size()
	await put(0, 80, 300.0)
	press(0, DOWN); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(0).grounded, 120)
	await ticks(2)
	check(world.entities.filter(func(e: Entity) -> bool: return e.type == "powerup").size() == items + 1 and world.level.ch_str(80, 9) == "?",
		"pounding a ? block bumps it from above")

	await put(0, 40)
	var w: Entity = world.spawn("walker", Vector2(40.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	p(0).place(Vector2(40.5 * 64.0, FLOOR - 260.0), false)
	press(0, DOWN); await ticks(2); press(0, 0)
	await until(func() -> bool: return w.dying, 80)
	check(w.dying and not p(0).dead and p(0).velocity.y > 0.0, "a pound flattens an enemy and keeps going")
	await ticks(40)

	await put(1, 50)
	p(0).place(Vector2(p(1).position.x, FLOOR - 300.0), false)
	press(0, DOWN); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(1).dizzy_t > 0.0, 90)
	check(p(1).dizzy_t > 0.0 and p(0).velocity.y < 0.0, "pounding onto a friend's head flattens them and bounces you")
	press(1, J); await ticks(3)
	check(p(1).grounded and p(1).mode == Player.Mode.CROUCH, "...and they can't jump until they get up")
	press(1, 0); await ticks(60)
	check(p(1).dizzy_t == 0.0 and p(1).mode == Player.Mode.NORMAL, "then they're back on their feet")


func _ride(slot: int, kind: String, cx: float) -> Entity:
	var m: Entity = world.spawn("mount", Vector2((cx + 0.5) * 64.0, FLOOR + Tuning.FEET_Y), {"kind": kind})
	await ticks(10)
	p(slot).place(Vector2(m.position.x, FLOOR - 160.0), false)
	await until(func() -> bool: return p(slot).mount != "", 60)
	await ticks(5)
	return m


## RT pounds; GRAB in the air only grabs; the air roll is a safe fast fall that keeps your speed.
func _air_moves() -> void:
	print("== air moves")
	await boot(2)
	await put(0, 30)
	press(0, J); await ticks(14)
	press(0, POUND); await ticks(2); press(0, 0)
	check(p(0).pound == Player.Pound.WINDUP, "RT in the air starts a ground pound")
	await until(func() -> bool: return p(0).grounded, 90)
	await ticks(10)

	press(0, J); await ticks(14)
	press(0, GRAB); await ticks(2); press(0, 0)
	check(p(0).pound == Player.Pound.NONE and not p(0).air_roll, "GRAB in the air with nobody near doesn't ground-pound")
	await until(func() -> bool: return p(0).grounded, 90)
	await put(1, 31)
	press(0, J); await ticks(3)
	press(0, GRAB); await ticks(2); press(0, 0)
	check(p(0).carried == p(1) and p(0).pound == Player.Pound.NONE, "GRAB in the air picks up a friend next to you")
	await until(func() -> bool: return p(0).grounded, 90)
	press(0, J); await ticks(12)
	press(0, POUND); await ticks(2)
	check(p(0).pound == Player.Pound.WINDUP and p(0).carried == p(1) and p(1).carrier == p(0),
		"the bottom player can start a ground pound while carrying a friend")
	press(0, 0)
	await until(func() -> bool: return p(0).grounded and p(0).pound == Player.Pound.NONE, 90)
	check(p(0).grounded and p(0).carried == p(1) and p(1).carrier == p(0),
		"the carried player stays stacked through the pound landing")
	await ticks(10)
	Stacking.detach(p(1), Vector2.ZERO)
	await ticks(20)

	await put(1, 140)
	await put(0, 20)
	press(0, J); await ticks(6)
	var rising := p(0).velocity.y < 0.0
	press(0, CROUCH); await ticks(1)
	check(rising and p(0).air_roll and p(0).velocity.y >= 0.0 and p(0).rolling_attack(), "the crouch button in the air curls you up and cuts the rise off")
	press(0, 0)
	await until(func() -> bool: return p(0).grounded, 90)
	check(not p(0).air_roll and not p(0).hard_land and p(0).mode != Player.Mode.ROLL, "...it ends on landing; from a standstill, no roll")
	await ticks(30)

	p(0).place(Vector2(30.5 * 64.0, FLOOR - 400.0), false)
	p(0).velocity.x = 400.0
	press(0, CROUCH); await ticks(2)
	var vx := p(0).velocity.x
	press(0, 0); await ticks(18)
	check(p(0).air_roll and p(0).velocity.y > Tuning.AIR_ROLL_FALL - 1.0 and vx > 300.0 and absf(p(0).velocity.x - vx) < 1.0,
		"the air roll dives fast and keeps your speed (no air drag)")
	await until(func() -> bool: return p(0).grounded, 90)
	check(not p(0).hard_land and p(0).mode == Player.Mode.ROLL and p(0).velocity.x > Tuning.ROLL_ENTRY_SPEED,
		"...lands safely and carries the momentum into a ground roll")
	await ticks(80)

	await put(0, 40)
	var w: Entity = world.spawn("walker", Vector2(44.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	p(0).place(Vector2(44.5 * 64.0, FLOOR - 300.0), false)
	press(0, CROUCH); await ticks(2); press(0, 0)
	await until(func() -> bool: return w.dying or p(0).grounded, 80)
	await ticks(2)
	check(w.dying and not p(0).dead and p(0).invuln <= 0.0, "an air roll onto an enemy beats it")
	await ticks(30)


## Passing friends like a ball (hold GRAB = hands up: throws aim at you, you catch),
## the up-throw, and synced ground pounds.
func _team_moves() -> void:
	print("== team moves")
	await boot(3)
	await put(0, 20)
	await put(1, 21)
	await put(2, 28)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(4)
	press(2, GRAB); await ticks(2)
	press(0, GRAB); await ticks(1); press(0, 0)
	check(p(1).thrown and p(1).velocity.x > 0.0, "a throw at a friend holding GRAB flies at them")
	await until(func() -> bool: return p(2).carried == p(1), 60)
	check(p(2).carried == p(1), "...and they catch it")
	press(2, 0); await ticks(20)
	# the ball game: the catcher, mid-jump, passes it on to a friend jumping with hands up
	await put(0, 36)
	press(0, J | GRAB); press(2, J); await ticks(8)
	press(2, J); await ticks(2)
	press(2, J | GRAB); await ticks(1); press(2, J)
	var thrown_in_air := p(1).thrown and not p(2).grounded
	await until(func() -> bool: return p(0).carried == p(1), 60)
	check(thrown_in_air and p(0).carried == p(1) and p(0).pound == Player.Pound.NONE, "a pass thrown in mid-air is caught by a friend jumping with hands up")
	press(0, 0); press(2, 0)
	await until(func() -> bool: return p(0).grounded and p(2).grounded, 90)
	await ticks(20)
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(1)
	check(p(1).velocity.x > 0.0, "with nobody's hands up it's the usual throw")
	await until(func() -> bool: return p(1).grounded, 120)
	await put(1, 20)
	await put(0, 21)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(4)
	cur[0] = Vector3(0, -1, GRAB); await ticks(1); press(0, 0); await ticks(1)
	check(p(1).velocity.y < Tuning.THROW.y - 200.0 and absf(p(1).velocity.x) < 400.0, "holding up throws high")
	await until(func() -> bool: return p(1).grounded, 120)
	await ticks(20)

	# synced pounds
	await put(2, 22)
	await put(0, 30)
	await put(1, 32)
	var near_l: Entity = world.spawn("walker", Vector2(26.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0, "speed": 0})
	var near_r: Entity = world.spawn("walker", Vector2(36.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0, "speed": 0})
	var far: Entity = world.spawn("walker", Vector2(48.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0, "speed": 0})
	await ticks(2)
	press(0, J); await ticks(14); press(0, DOWN); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(0).grounded, 60)
	await ticks(3)
	check(not near_r.dying and not near_l.dying, "a lone pound doesn't reach enemies a few tiles away")
	await ticks(30)
	press(0, J); press(1, J); await ticks(14)
	press(0, DOWN); press(1, DOWN); await ticks(2); press(0, 0); press(1, 0)
	await until(func() -> bool: return p(0).grounded and p(1).grounded, 60)
	await ticks(3)
	check(near_l.dying and near_r.dying and not far.dying and p(0).sync_tick == p(1).sync_tick and p(0).sync_tick > 0,
		"two friends pounding together knock out every enemy around them")
	await ticks(40)
	press(0, J); await ticks(10); press(1, J); await ticks(14)
	press(0, DOWN); await ticks(30); press(1, DOWN); await ticks(2); press(0, 0); press(1, 0)
	await until(func() -> bool: return p(0).grounded and p(1).grounded, 60)
	check(p(1).sync_tick != world.tick_count and absi(p(0).pound_tick - p(1).pound_tick) > 10, "pounds landing too far apart in time don't sync")
	await ticks(30)


## Mounts: land on one to ride, GRAB to hop off; each takes one hit for you.
func _mounts() -> void:
	print("== mounts")
	await boot(2)
	await put(1, 2)
	var m := await _ride(0, "lizard", 10)
	check(p(0).mount == "lizard" and not m.visible and is_equal_approx(p(0)._rect.size.y, Tuning.BODY_H + Tuning.MOUNT_RAISE),
		"landing on a mount rides it (and you stand taller)")
	press(0, J); await ticks(40)
	check(p(0).flutter_t > 0.0 and p(0).velocity.y < 100.0, "lizard: holding jump while falling flutters")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)
	p(0).give("speed")
	p(0).hurt()
	check(p(0).mount == "" and not p(0).dead and p(0).power == "speed" and m.visible and m.flee_t > 0.0,
		"a hit knocks you off instead: the mount runs off, your power-up stays")
	await ticks(120)
	p(0).invuln = 0.0
	p(0).place(Vector2(m.position.x, FLOOR - 160.0), false)
	await until(func() -> bool: return p(0).mount != "", 60)
	check(p(0).mount == "lizard", "...and you can catch it again")
	await ticks(5)
	press(0, GRAB); await ticks(2); press(0, 0)
	check(p(0).mount == "" and p(0).velocity.y < 0.0 and m.visible and p(0).pound == Player.Pound.NONE, "GRAB hops off (and doesn't ground-pound)")
	await ticks(60)
	m = await _ride(0, "lizard", 26)
	var s: Entity = world.spawn("spiky", Vector2(40.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 1})
	p(0).position = Vector2(s.position.x + 6.0, FLOOR - 120.0)  # (place() would get you off the mount)
	p(0).velocity = Vector2.ZERO
	var squashed := await until(func() -> bool: return not is_instance_valid(s) or s.dying or p(0).invuln > 0.0, 60)
	check(squashed and (not is_instance_valid(s) or s.dying) and p(0).mount == "lizard", "lizard: its feet stomp even spiky enemies")
	await put(1, 25)
	press(1, GRAB); await ticks(2); press(1, 0)
	check(p(0).carrier == null and p(1).carried == null, "riders can't be picked up")

	await boot(1)
	m = await _ride(0, "yak", 6)
	check(p(0).mount == "yak", "riding a yak")
	world.level.set_ch(30, 11, "B")
	var w: Entity = world.spawn("walker", Vector2(20.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).position.x > 32 * 64.0, 240)
	check((not is_instance_valid(w) or w.dying) and p(0).invuln == 0.0 and p(0).mount == "yak", "yak: at full tilt it rams enemies over")
	check(world.level.ch_str(30, 11) == "." and p(0).position.x > 31 * 64.0, "...and smashes through bricks")
	press(0, 0); await ticks(60)
	var plate: Entity = world.spawn("plate", Vector2(p(0).position.x, FLOOR + Tuning.FEET_Y), {"need": 2, "channel": 3})
	press(0, GRAB); await ticks(2); press(0, 0); await ticks(40)
	p(0).place(Vector2(p(0).position.x + 400.0, FLOOR), false)
	await ticks(10)
	check(plate.on and plate.weight == 2, "a yak parked on a plate holds it down (it weighs 2)")

	await boot(1)
	m = await _ride(0, "bat", 6)
	press(0, J); await ticks(12)
	for i in Tuning.BAT_FLAPS:
		press(0, 0); await ticks(3); press(0, J); await ticks(10)
	check(p(0).jumps_used == 1 + Tuning.BAT_FLAPS and p(0).position.y < FLOOR - 400.0,
		"bat: %d flaps in the air (%.0f px up)" % [Tuning.BAT_FLAPS, FLOOR - p(0).position.y])
	await until(func() -> bool: return p(0).velocity.y > 0.0, 60)
	await ticks(20)
	check(p(0).velocity.y <= Tuning.BAT_GLIDE + 0.5, "bat: holding jump glides down slowly")
	press(0, 0)


func _keyboard_mapping() -> void:
	print("== keyboard mapping")
	var held := func(device: int, key: Key) -> int:
		_key(key, true)
		var b := int(InputHub.read(device).z)
		_key(key, false)
		return b
	var s: int = held.call(InputHub.KB_A, KEY_S)
	check(s & DOWN != 0 and s & CROUCH == 0, "S is down (crouch / crawl / slide), not the roll button")
	var c: int = held.call(InputHub.KB_A, KEY_C)
	check(c & CROUCH != 0 and c & DOWN == 0, "C is the crouch button (rolls)")
	var dn: int = held.call(InputHub.KB_B, KEY_DOWN)
	var k5: int = held.call(InputHub.KB_B, KEY_KP_5)
	check(dn & DOWN != 0 and dn & CROUCH == 0 and k5 & CROUCH != 0, "keyboard 2: Down is down, Numpad 5 rolls")
	var kk: int = held.call(InputHub.KB_B, KEY_K)
	var dot: int = held.call(InputHub.KB_B, KEY_PERIOD)
	var semi: int = held.call(InputHub.KB_B, KEY_SEMICOLON)
	check(kk & DOWN != 0 and dot & CROUCH != 0 and semi & J != 0, "...and on a small keyboard: K is down, . rolls, ; jumps")
	check(Bindings.keyboard_two_has(KEY_J) and Bindings.keyboard_two_has(KEY_LEFT) and not Bindings.keyboard_two_has(KEY_SPACE),
		"the title screen tells the two keyboards apart")


## A key or button down and up again between two ticks still counts, for the one tick after it. And the ticks are
## steered to where a frame shows them soonest (Net.phase_off).
func _quick_taps() -> void:
	var seen: Array[int] = [0, 0]
	var look := func() -> void:
		seen[0] += int(int(InputHub.read(InputHub.KB_A).z) & InputFrame.JUMP != 0)
		seen[1] += int(int(InputHub.read(7).z) & InputFrame.JUMP != 0)
	get_tree().physics_frame.connect(look)
	for on: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEY_SPACE
		k.physical_keycode = KEY_SPACE
		k.pressed = on
		Input.parse_input_event(k)
		var b := InputEventJoypadButton.new()
		b.device = 7
		b.button_index = JOY_BUTTON_A
		b.pressed = on
		Input.parse_input_event(b)
	for i in 6:
		await get_tree().physics_frame
	get_tree().physics_frame.disconnect(look)
	check(seen[0] == 1 and seen[1] == 1, "a key and a pad button tapped between two ticks count once each (%s)" % str(seen))
	var at := func(f: float) -> float:
		return Net.phase_off(Vector2.from_angle(f * TAU), Vector2.from_angle(f * TAU * 2.0))
	check(absf(at.call(Net.PHASE_AT)) < 0.001 and absf(at.call(0.5) - 0.38) < 0.001 and absf(at.call(0.1) + 0.22) < 0.001,
		"ticks are steered the short way round to just before a frame")
	check(absf(Net.phase_off(Vector2.ZERO, Vector2.from_angle(0.3 * TAU * 2.0)) - 0.08) < 0.001 and Net.phase_off(Vector2.ZERO, Vector2.ZERO) == 0.0,
		"...on a 120 Hz screen too, and left alone when frames don't keep step")


## The lobby on keyboard 1: Space joins and readies, W / S step through the hats (W isn't ready there).
func _lobby_keys() -> void:
	print("== lobby keys")
	var keep_done := Achievements.done.duplicate()
	Achievements.done["west"] = true  # a hat to pick (the cowboy hat)
	Achievements.done["desert"] = true  # (the nemes)
	var lobby: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lobby)
	await ticks(5)
	var tap := func(key: Key) -> void:
		_key(key, true)
		await ticks(3)
		_key(key, false)
		await ticks(3)
	await tap.call(KEY_SPACE)
	var me := Net.slot_of(Net.my_peer(), InputHub.KB_A)
	check(me >= 0 and not Net.lobby[me].ready, "Space joins")
	var fav_keep: Dictionary = Session.owned_of(me).duplicate(true)
	var fav_o: Dictionary = fav_keep.duplicate(true)
	fav_o.favs = Session.hats_for(me).slice(0, 2).map(func(h: int) -> String: return "hat:" + Hats.id_of(h))  # (up / down: what's on and the starred ones)
	Session.owned[me] = fav_o
	var hats := [int(Net.lobby[me].get("hat", -1))]
	await tap.call(KEY_S)
	hats.append(int(Net.lobby[me].get("hat", -1)))
	await tap.call(KEY_S)
	hats.append(int(Net.lobby[me].get("hat", -1)))
	await tap.call(KEY_W)
	hats.append(int(Net.lobby[me].get("hat", -1)))
	check(hats[1] != hats[0] and hats[2] != hats[1] and hats[3] == hats[1] and not Net.lobby[me].ready,
		"S steps through the starred hats and W steps back, without readying up (hats %s)" % [hats])
	Session.owned[me] = fav_keep
	# a bot's page: anyone can change a public bot, only the owner an owned one
	check(Net.add_bot(), "a bot joins")
	var bot_i: int = Net.lobby.size() - 1
	check(lobby._may_edit_bot(bot_i, me), "a public bot is anyone's to change")
	Net.lobby[bot_i].bot_owners = 1 << (me + 1)
	check(not lobby._may_edit_bot(bot_i, me) and lobby._may_edit_bot(bot_i, me + 1), "...an owned one only its owner's")
	lobby._open_pad_menu(InputHub.KB_A)
	lobby._nav_panel(lobby._toggle_bots, "BotsPanel")
	await ticks(2)
	var page: BotsPanel = lobby.get_node("BotsPanel")
	check((page.find_child("looks%d" % bot_i, true, false) as Button).disabled and (page.find_child("roll%d" % bot_i, true, false) as Button).disabled
		and not (page.find_child("edit%d" % bot_i, true, false) as Button).disabled, "...so its card's Looks and dice are greyed out for everyone else")
	page.show_bot(bot_i)
	var locked := true
	for t in BotsPanel.TABS.size():
		page._show_tab(t)
		for c: Control in page._tab_page.find_children("*", "BaseButton", true, false) + page._tab_page.find_children("*", "Slider", true, false):
			if not str(c.name).begins_with("on%d_" % bot_i):  # (what's switched on: each just goes to its tab)
				var shut: bool = (c as BaseButton).disabled if c is BaseButton else not (c as Slider).editable
				if not shut and not str(c.name).begins_with("find"):
					print("    open: ", c.name, " on ", BotsPanel.TABS[t])
				locked = locked and (shut or str(c.name).begins_with("find"))  # (looking for a trait is anyone's)
	check(locked and (page.find_child("things%d" % bot_i, true, false) as Button).disabled and (page.find_child("remove%d" % bot_i, true, false) as Button).disabled,
		"...and they can look through its page, but not change it")
	Net.lobby[bot_i].bot_owners = 0
	page._show_tab(0)
	await _bot_page_tests(lobby, page, bot_i, me)
	# a lot of bots: the page scrolls and stays on the screen, and the pad can reach the last one
	for k in 18:
		Net.add_bot()
	lobby._reopen_bots()
	await ticks(4)
	var big_panel: Control = lobby.get_node("BotsPanel")
	var screen_h := lobby.get_viewport().get_visible_rect().size.y
	check(big_panel.size.y <= screen_h, "nineteen bots: the Bots page fits the screen (%.0f of %.0f)" % [big_panel.size.y, screen_h])
	var rows_scroll: ScrollContainer = big_panel.find_child("BotRows", true, false)
	check(rows_scroll != null and rows_scroll.get_v_scroll_bar().max_value > rows_scroll.size.y, "...its rows scroll")
	lobby._nav._pick(big_panel.find_children("roll*", "Button", true, false).back())
	await ticks(2)
	check(rows_scroll.scroll_vertical > 0, "...and picking the last bot's buttons scrolls to them")
	for k in 18:
		Net.remove_bot()
	lobby._reopen_bots()
	await ticks(3)
	# Duplicate: the same permissions, level and traits, a numbered name, a colour of its own
	Net.set_bot(bot_i, 1 << 1, 8, BotBrain.HUNTER | BotBrain.RIVAL, 25)
	Net.lobby[bot_i].name = "Rusty"
	Net.lobby[bot_i].hat = 3
	var copy_i := Net.duplicate_bot(bot_i)
	var orig: Dictionary = Net.lobby[bot_i]
	check(copy_i == Net.lobby.size() - 1 and copy_i > bot_i, "Duplicate adds a bot")
	var cp: Dictionary = Net.lobby[copy_i]
	check(int(cp.bot_owners) == 2 and int(cp.bot_skill) == 8 and int(cp.bot_traits) == (BotBrain.HUNTER | BotBrain.RIVAL)
		and int(cp.bot_warp) == 25 and int(cp.hat) == 3, "...with the same owners, skill, traits, warp and hat")
	check(str(cp.name) == "Rusty" or str(cp.name).begins_with("Rusty"), "...and a name from the original (%s)" % str(cp.name))
	check(int(cp.color) != int(orig.color), "...in a colour of its own")
	Net.remove_bot()
	var bot_device := int(Net.lobby[bot_i].device)
	lobby._open_look_editor(bot_i, bot_device, InputHub.KB_A)
	check(lobby._look_editor != null and lobby._look_editor.device == bot_device and lobby._look_editor.driver == InputHub.KB_A,
		"a bot's look editor is worked by the player who opened it")
	# a pad walks the look editor top to bottom as it's drawn: sliders, the row of buttons, the looks
	var le: LookEditor = lobby._look_editor
	var down := func() -> void:
		le.nav(InputFrame.make(0, 0.0, 1.0, 0), 0.016)
		le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	le.sel = LookEditor.Row.GLOW
	down.call()
	check(le.sel == LookEditor.Row.SAVE, "Down from the last slider reaches the row of buttons")
	le.nav(InputFrame.make(0, 1.0, 0.0, 0), 0.016)
	le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	check(le.sel == LookEditor.Row.DELETE, "...Right moves along them")
	down.call()
	check(le.sel == LookEditor.Row.LOOKS, "...and Down from any button reaches the looks")
	le.nav(InputFrame.make(0, 0.0, -1.0, 0), 0.016)
	le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	check(le.sel == LookEditor.Row.DELETE, "...Up goes back to the button it left")
	le.sel = LookEditor.Row.HUE
	le.nav(InputFrame.make(0, 0.0, -1.0, 0), 0.016)
	le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	check(le.sel == LookEditor.Row.LOOKS, "...and Up from the top wraps to the looks")
	# ...and Down from the Looks heading goes in among the swatches
	le.sel = LookEditor.Row.LOOKS
	var picked_before: int = le._pick
	down.call()
	check(le._in_grid and le.sel == LookEditor.Row.LOOKS and le._cursor == le._pick, "Down from Looks puts a cursor on the swatches")
	le.nav(InputFrame.make(0, 1.0, 0.0, 0), 0.016)
	le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	check(le._cursor == (picked_before + 1) % 11 + (picked_before / 11) * 11 or le._cursor != picked_before, "...Right moves it along the row")
	var at: int = le._cursor
	down.call()
	check(le._in_grid and le._cursor / 11 != at / 11, "...Down moves it to the next row")
	le.nav(InputFrame.make(0, 0.0, 0.0, InputFrame.JUMP), 0.016)
	check(le._pick == le._cursor and lobby._look_editor == le, "...and Jump puts that look on without closing")
	le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	for k in 6:
		if le._in_grid:
			down.call()
	check(not le._in_grid and le.sel == LookEditor.Row.HUE, "...off the bottom it goes round to the top")
	# Random: a colour nobody has, and a costume, trail and a few pets (a bot gets anything: now its own)
	var keep_owned: Dictionary = Session.owned.duplicate(true)
	var keep_parade: Dictionary = Session.parade.duplicate(true)
	le.sel = LookEditor.Row.DONE
	le.nav(InputFrame.make(0, 1.0, 0.0, 0), 0.016)
	le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
	check(le.sel == LookEditor.Row.RANDOM, "Random is the last button (%d)" % le.sel)
	var rolls := {}
	for k in 6:
		le.nav(InputFrame.make(0, 0.0, 0.0, InputFrame.JUMP), 0.016)
		le.nav(InputFrame.make(0, 0.0, 0.0, 0), 0.016)
		var on: Array = Session.owned_of(bot_i).get("pets_on", [])
		var c := Session.costume_of(bot_i)
		var t := Session.trail_of(bot_i)
		var hat := int(Net.lobby[bot_i].get("hat", -1))
		check(le._preset >= 0 and not le._taken(le._preset) and (c == "" or Session.owns_costume(bot_i, c))
			and (t == "" or (Session.owned_of(bot_i).trails as Array).has(t)) and on.size() >= 1 and on.size() <= LookEditor.RANDOM_PETS
			and on.all(func(v: int) -> bool: return Session.pets_of(bot_i).has(v)) and lobby._look_editor == le
			and (hat < 0 or Session.hats_for(bot_i).has(hat)),
			"Random %d: a free colour, a hat, a costume, a trail and pets, worn (%d %d %s %s %s)" % [k, le._preset, hat, c, t, str(on)])
		rolls[str([le._preset, hat, c, t, on])] = true
	check(rolls.size() >= 4, "...a different look most goes (%d of 6)" % rolls.size())
	var rolled: int = le._preset
	lobby._look_editor._close()
	await ticks(3)
	check(int(Net.lobby[bot_i].color) == rolled, "...and closing puts the rolled colour on the bot")
	var was_n := Net.lobby.size()  # a full lobby of bots, Random on every one: still a colour each, nobody's twice
	while Net.add_bot():
		pass
	await ticks(2)
	for i in Net.lobby.size():
		if BotBrain.is_bot(int(Net.lobby[i].device)):
			lobby._open_look_editor(i, int(Net.lobby[i].device), InputHub.KB_A)
			var lr: LookEditor = lobby._look_editor
			if lr != null:
				lr.roll_look()
				lr._close()
			await ticks(1)
	var cols := {}
	for e: Dictionary in Net.lobby:
		cols[int(e.color)] = true
	check(Net.lobby.size() == Session.MAX_PLAYERS and cols.size() == Net.lobby.size() and lobby._look_editor == null,
		"a full lobby of bots (%d), Random on each: every colour still different (%d)" % [Net.lobby.size(), cols.size()])
	while Net.lobby.size() > was_n:
		Net.remove_bot()
	await ticks(2)
	Session.owned = keep_owned
	Session.parade = keep_parade
	lobby._edit_bot_name(bot_i, InputHub.KB_A)
	lobby._name_editor._box.text = "Rusty"
	lobby._name_editor._done()
	await ticks(3)
	check(str(Net.lobby[bot_i].name) == "Rusty", "and you can rename it")
	lobby._end_pad_menu()
	Net.remove_bot()
	await ticks(2)
	await tap.call(KEY_ENTER)
	var menu: Control = lobby.get_node_or_null("LobbyMenu")
	check(menu != null and lobby._nav_device == InputHub.KB_A, "Pause before everyone's ready opens the lobby menu")
	var picks: Array[Control] = lobby._nav.items()
	check(picks.size() >= 8, "...with everything in it (%d entries)" % picks.size())
	var settings_at := -1
	for k in picks.size():
		if (picks[k] as Button).text == "Settings":
			settings_at = k
	for k in settings_at:  # (the cursor starts on the first)
		await tap.call(KEY_S)
	await ticks(2)
	check((lobby._nav.selected() as Button).text == "Settings", "the stick walks down the menu")
	await tap.call(KEY_SPACE)
	var panel: Control = lobby.get_node_or_null("SettingsPanel")
	check(panel != null and lobby._nav.root == panel, "Jump opens Settings, and the cursor goes into it")
	var slider: HSlider = null
	for c in lobby._nav.items():
		if c is HSlider:
			slider = c
			break
	lobby._nav._pick(slider)
	var v := slider.value
	await tap.call(KEY_A)
	check(slider.value < v, "left and right change a slider")
	slider.value = v
	await tap.call(KEY_BACKSPACE)
	check(lobby.get_node_or_null("SettingsPanel") == null and lobby._nav.root == menu, "Back steps out to the menu")
	await tap.call(KEY_BACKSPACE)
	check(lobby.get_node_or_null("LobbyMenu") == null and lobby._nav_device == -1000 and not Net.lobby.is_empty(),
		"...and Back again closes it, still joined")
	await tap.call(KEY_SEMICOLON)
	var two := Net.slot_of(Net.my_peer(), InputHub.KB_B)
	check(two >= 0 and two != me, "; joins a second player on the same keyboard")
	await tap.call(KEY_J)
	await tap.call(KEY_SEMICOLON)
	check(Net.lobby[two].ready, "...who picks a colour and readies up with their own keys")
	await tap.call(KEY_O)
	await tap.call(KEY_O)
	check(Net.slot_of(Net.my_peer(), InputHub.KB_B) < 0, "...and O backs out")
	await tap.call(KEY_SPACE)
	check(Net.lobby[me].ready, "Space readies up")
	await tap.call(KEY_W)
	check(Net.lobby[me].ready and int(Net.lobby[me].get("hat", -1)) == hats[3], "once ready, W leaves the hat alone")
	lobby.queue_free()
	Net.lobby.clear()
	await ticks(2)

	# from the title: the main menu first, then Local or Online
	Session.lobby_front = true
	lobby = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lobby)
	await ticks(5)
	check(lobby._page == "front" and lobby._front.visible and not lobby._col.visible, "the title leads to the main menu")
	check((lobby._nav.selected() as Button).text == "Local Play", "...with the cursor on Local Play")
	await tap.call(KEY_S)
	check((lobby._nav.selected() as Button).text == "Online Play", "the stick moves down the main menu")
	await tap.call(KEY_SPACE)
	check(lobby._page == "online" and lobby._online_page.visible and not lobby._front.visible, "Online Play has its own page")
	await tap.call(KEY_BACKSPACE)
	check(lobby._page == "front", "...and Back leaves it")
	check((lobby._nav.selected() as Button).text == "Online Play", "...with the cursor back on Online Play")
	await tap.call(KEY_W)
	await tap.call(KEY_SPACE)
	check(lobby._page == "" and lobby._col.visible and not lobby._front.visible, "Local Play goes to the lobby")
	check(lobby._help.text != "" and lobby._help.get_line_count() >= 1, "...with one line of hints")
	lobby.queue_free()
	Net.lobby.clear()
	Achievements.done = keep_done
	await ticks(2)


func _key(key: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _basics() -> void:
	print("== walking, running, jumping")
	await boot(1)
	await put(0, 4)
	press(0, 0, 1.0); await ticks(45)
	check(absf(p(0).velocity.x - Tuning.WALK_SPEED) < 8.0, "walk speed ~%d (got %.0f)" % [Tuning.WALK_SPEED, p(0).velocity.x])
	press(0, RUN, 1.0); await ticks(45)
	check(absf(p(0).velocity.x - Tuning.RUN_SPEED) < 15.0, "run speed ~%d (got %.0f)" % [Tuning.RUN_SPEED, p(0).velocity.x])
	press(0, 0); await ticks(30)
	check(p(0).velocity.x == 0.0, "letting go stops you")

	await put(0, 4)
	press(0, J); await ticks(12); press(0, 0); await ticks(3)
	press(0, J); await ticks(2)
	check(p(0).jumps_used == 2 and p(0).velocity.y < -800.0, "double jump")
	press(0, 0); await ticks(3)
	press(0, J); await ticks(1)
	check(p(0).jumps_used == 2 and p(0).velocity.y > -800.0, "no third jump without the power-up")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)
	p(0).give("triple_jump")
	press(0, J); await ticks(10); press(0, 0); await ticks(2)
	press(0, J); await ticks(8); press(0, 0); await ticks(2)
	press(0, J); await ticks(1)
	check(p(0).jumps_used == 3 and p(0).velocity.y < -800.0, "Triple Jump power gives a third jump")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 150)
	p(0).power = ""

	await put(0, 97, PLATEAU)
	press(0, 0, 1.0)
	await until(func() -> bool: return not p(0).grounded, 60)
	await ticks(2)
	press(0, J, 1.0); await ticks(1)
	check(p(0).velocity.y < -800.0 and p(0).jumps_used == 1, "coyote time: a late jump off a ledge is still the ground jump")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 150)

	await put(0, 97, PLATEAU)
	press(0, 0, 1.0)
	await until(func() -> bool: return not p(0).grounded, 60)
	await ticks(12)
	press(0, J, 1.0); await ticks(1)
	check(p(0).jumps_used == 2, "walking off a ledge leaves only the air jump")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 150)

	await put(0, 4)
	await put(0, 4, FLOOR - 300.0)
	press(0, J); await ticks(1); press(0, 0)
	check(p(0).jumps_used == 2, "placed in the air (respawn), the first jump is the air jump: no leftover coyote time")
	await until(func() -> bool: return p(0).grounded, 90)

	await put(0, 4, FLOOR - 160.0)
	p(0).jumps_used = 2  # both jumps spent: only the buffer can make the next one
	await until(func() -> bool: return p(0).velocity.y > 0.0 and p(0).position.y > FLOOR - 40.0, 60)
	press(0, J); await ticks(1); press(0, 0)
	var buffered := await until(func() -> bool: return p(0).velocity.y < -600.0, 12)
	check(buffered, "jump pressed just before landing fires on landing (buffer)")
	await ticks(60)


func _spin() -> void:
	print("== spin")
	await boot(1)
	await put(0, 4)
	press(0, SPIN); await ticks(1); press(0, 0)
	check(p(0).spin_t > 0.0 and p(0).velocity.y < -300.0, "spin on the ground hops")
	await ticks(10)
	var left := p(0).spin_t
	press(0, SPIN); await ticks(1); press(0, 0)
	check(p(0).spin_t < left, "spin has a cooldown")
	await ticks(60)
	await put(0, 4, FLOOR - 700.0)
	p(0).jumps_used = 2
	await ticks(24)
	var falling := p(0).velocity.y
	press(0, SPIN); await ticks(10); press(0, 0)
	check(falling > 600.0 and p(0).velocity.y < Tuning.SPIN_MAX_FALL + 40.0,
		"spinning in the air slows the fall (%.0f -> %.0f)" % [falling, p(0).velocity.y])
	await ticks(90)
	await put(0, 4, FLOOR - 1400.0)
	p(0).jumps_used = 2
	await ticks(10)
	press(0, SPIN); await ticks(90)
	check(p(0).spin_t > 0.0 and not p(0).grounded and p(0).velocity.y < Tuning.SPIN_MAX_FALL + 40.0,
		"holding Spin keeps spinning and floating down (1.5 s in, %.0f px/s)" % p(0).velocity.y)
	press(0, 0); await ticks(int(Tuning.SPIN_TIME * 60.0) + 2)
	check(p(0).spin_t == 0.0, "...and it stops once you let go")
	await until(func() -> bool: return p(0).grounded, 200)


func _crouch() -> void:
	print("== crouch, crawl, tunnel")
	await boot(1)
	await put(0, 4)
	var x0 := p(0).position.x
	press(0, CROUCH, 0.15); await ticks(30)
	check(p(0).mode == Player.Mode.CROUCH and p(0).velocity.x == 0.0 and absf(p(0).position.x - x0) < 1.0,
		"crouch with the stick only nudged sideways stays put (no sliding in the crouch pose)")
	press(0, CROUCH, 0.3); await ticks(30)
	check(p(0).mode == Player.Mode.CRAWL and absf(p(0).velocity.x - Tuning.CRAWL_SPEED) < 6.0,
		"crouch + a small sideways push crawls at full speed, like a keyboard (%.0f px/s)" % p(0).velocity.x)
	press(0, CROUCH, -0.3); await ticks(30)
	check(p(0).mode == Player.Mode.CRAWL and absf(p(0).velocity.x + Tuning.CRAWL_SPEED) < 6.0 and p(0).facing == -1,
		"...either way")
	press(0, CROUCH, 1.0); await ticks(30)
	check(p(0).mode == Player.Mode.CRAWL and absf(p(0).velocity.x - Tuning.CRAWL_SPEED) < 6.0,
		"crouch + full stick = crawl (%.0f px/s)" % p(0).velocity.x)
	check(p(0)._rect.size.y == Tuning.CROUCH_H and p(0).top_y() > FLOOR + 12.0 - Tuning.BODY_H,
		"crouching uses the short hitbox")
	press(0, CROUCH, 0.0); await ticks(10)
	check(p(0).mode == Player.Mode.CROUCH and p(0).velocity.x == 0.0, "letting go of the stick stops the crawl, still crouched")
	press(0, 0); await ticks(5)
	press(0, DOWN, 0.1); await ticks(10)
	check(p(0).mode == Player.Mode.CROUCH and p(0).velocity.x == 0.0, "pad stick held down crouches in place")
	press(0, DOWN, 0.4); await ticks(30)
	check(p(0).mode == Player.Mode.CRAWL and absf(p(0).velocity.x - Tuning.CRAWL_SPEED) < 6.0, "stick down and a bit sideways crawls")
	press(0, 0); await ticks(5)

	var roof := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = TUNNEL.size
	cs.shape = rs
	roof.position = TUNNEL.get_center()
	roof.add_child(cs)
	world.add_child(roof)
	await put(0, 37)
	press(0, 0, 1.0); await ticks(80)
	check(p(0).position.x < TUNNEL.position.x, "standing, you can't walk into a low tunnel")
	press(0, CROUCH, 1.0); await ticks(60)
	check(p(0).position.x > TUNNEL.position.x + 40.0, "crawling fits into it")
	press(0, 0, 0.0); await ticks(5)
	check(p(0).mode == Player.Mode.CRAWL, "letting go of crouch under the roof keeps you crawling")
	press(0, J); await ticks(3); press(0, 0)
	check(p(0).grounded and p(0).velocity.y >= 0.0, "no jumping into the roof")
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).position.x > TUNNEL.end.x + 30.0, 400)
	await ticks(3)
	check(p(0).mode == Player.Mode.NORMAL, "you stand up by yourself once out of the tunnel")
	roof.queue_free()


func _slide() -> void:
	print("== slide")
	await boot(1)
	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | CROUCH, 0.0); await ticks(2)
	check(p(0).mode == Player.Mode.SLIDE, "run, then crouch with the stick centred = slide")
	var x0 := p(0).position.x
	await until(func() -> bool: return p(0).mode != Player.Mode.SLIDE, 150)
	var dist := p(0).position.x - x0
	check(dist > 90.0, "a slide carries you (%.0f px)" % dist)
	check(p(0).mode == Player.Mode.CROUCH, "a slide that runs out leaves you crouched")
	press(0, 0); await ticks(5)

	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | CROUCH, 0.0); await ticks(2)
	press(0, CROUCH, 0.0); await ticks(4)
	check(p(0).mode == Player.Mode.SLIDE and p(0).velocity.x > 250.0, "letting go of run mid-slide keeps sliding")
	press(0, 0); await ticks(20)

	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | CROUCH, 0.0); await ticks(5)
	press(0, RUN | CROUCH | J, 0.0); await ticks(1)
	check(p(0).mode == Player.Mode.NORMAL and p(0).velocity.y < -800.0 and p(0).velocity.x > 250.0,
		"slide jump keeps the slide's speed (%.0f px/s)" % p(0).velocity.x)
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)


func _roll() -> void:
	print("== roll")
	await boot(1)
	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	check(p(0).mode == Player.Mode.ROLL and p(0)._rect.size.y == Tuning.CROUCH_H, "run + crouch + direction = roll (short hitbox)")
	press(0, RUN | CROUCH, 1.0); await ticks(17)
	check(absf(p(0).velocity.x - Tuning.ROLL_SPEED) < 30.0, "rolling speed ~%d (got %.0f)" % [Tuning.ROLL_SPEED, p(0).velocity.x])
	press(0, 0)
	await until(func() -> bool: return p(0).mode != Player.Mode.ROLL, 40)
	check(p(0).mode == Player.Mode.RECOVER, "a roll ends in a short recovery")
	await until(func() -> bool: return p(0).mode != Player.Mode.RECOVER, 40)
	check(p(0).mode == Player.Mode.NORMAL, "then you're back on your feet")

	await put(0, 4)
	press(0, RUN, 0.45); await ticks(45)
	press(0, RUN | CROUCH, 0.45); await ticks(2)
	check(p(0).mode == Player.Mode.ROLL,
		"a part-tilted stick rolls the same as a keyboard (running at %.0f px/s)" % absf(p(0).velocity.x))
	press(0, 0); await ticks(60)

	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | DOWN, 1.0); await ticks(2)
	check(p(0).mode == Player.Mode.SLIDE, "sprinting + S (still holding the direction) slides")
	press(0, 0); await ticks(40)

	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | DOWN, 0.7); await ticks(2)
	check(p(0).mode == Player.Mode.SLIDE, "a pad's stick pushed down-forward on a run slides, it never rolls (only LT rolls)")
	press(0, 0); await ticks(40)

	var roof := StaticBody2D.new()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = TUNNEL.size
	cs.shape = rs
	roof.position = TUNNEL.get_center()
	roof.add_child(cs)
	world.add_child(roof)
	await put(0, 30)
	await run_to(0, TUNNEL.position.x - 110.0)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	press(0, 0)
	await until(func() -> bool: return p(0).mode == Player.Mode.NORMAL or p(0).mode == Player.Mode.CRAWL, 90)
	check(p(0).position.x > TUNNEL.position.x + 20.0 and p(0).mode == Player.Mode.CRAWL,
		"a roll gets you under a low roof, and you come out of it crawling")
	roof.queue_free()

	await put(0, 90, PLATEAU)
	await run_to(0, 6280.0)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	check(p(0).mode == Player.Mode.ROLL, "rolling toward the plateau's edge")
	await until(func() -> bool: return not p(0).grounded, 40)
	await ticks(6)
	check(absf(p(0).velocity.x) > 180.0, "rolling off a ledge keeps your momentum (%.0f px/s)" % p(0).velocity.x)
	press(0, J | RUN, 1.0); await ticks(1)
	check(p(0).velocity.y < -800.0, "and you can still jump in the air")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 150)


func _slope_roll() -> void:
	print("== rolling on slopes")
	await boot(1)
	await put(0, 113, HILL)
	await run_to(0, 115.4 * 64.0)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	press(0, 0, 1.0)
	check(p(0).mode == Player.Mode.ROLL, "rolling off the hilltop")
	var top_speed := 0.0
	var rolled := 0
	for i in 90:
		await ticks(1)
		rolled += 1
		top_speed = maxf(top_speed, absf(p(0).velocity.x))
		if p(0).position.x > 119.6 * 64.0:
			break
	check(top_speed > Tuning.ROLL_SPEED + 150.0, "rolling downhill speeds you up (top %.0f px/s)" % top_speed)
	check(p(0).mode == Player.Mode.ROLL and rolled > int(Tuning.ROLL_TIME * 60.0) - 6,
		"the roll lasts all the way down (%d ticks, still rolling)" % rolled)
	await ticks(8)
	check(absf(p(0).velocity.x) > Tuning.ROLL_SPEED + 80.0, "and carries the speed onto the flat (%.0f px/s)" % absf(p(0).velocity.x))
	press(0, 0); await ticks(80)

	await put(0, 104)
	await run_to(0, 107.6 * 64.0)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	press(0, 0, 1.0)
	var x0 := p(0).position.x
	await ticks(20)
	check(p(0).position.x - x0 > 50.0 and p(0).position.y < FLOOR - 20.0, "a roll still climbs a slope (%.0f px)" % (p(0).position.x - x0))
	press(0, 0); await ticks(60)


## Odyssey-style rolling: RUN mid-roll boosts it (mash to keep going), Jump
## mid-roll is a long low leap, the stick against it brakes and turns it, a
## crouch + RUN rolls from a standstill, and RUN held through a ground pound's
## landing shoots straight into a fast roll.
func _roll_moves() -> void:
	print("== continuous rolling")
	await boot(1)
	await put(0, 4)
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	check(p(0).mode == Player.Mode.ROLL, "rolling")
	var top := 0.0
	for i in 5:
		press(0, CROUCH, 1.0); await ticks(5)
		press(0, CROUCH | RUN, 1.0); await ticks(5)
		top = maxf(top, absf(p(0).velocity.x))
	check(top > Tuning.ROLL_SPEED + 250.0, "mashing RUN mid-roll speeds it up (top %.0f px/s)" % top)
	check(p(0).mode == Player.Mode.ROLL, "...and keeps you rolling well past one roll (%d ticks)" % 52)
	var sp := absf(p(0).velocity.x)
	press(0, 0, 1.0); await ticks(1)
	press(0, CROUCH, 1.0); await ticks(1)
	check(p(0).mode == Player.Mode.ROLL and p(0).mode_t > Tuning.ROLL_TIME - 0.05 and absf(p(0).velocity.x) >= sp - 20.0,
		"...and so does the roll button itself (C / LT) pressed again")
	press(0, CROUCH | J, 1.0); await ticks(1)
	var vx := absf(p(0).velocity.x)
	check(not p(0).grounded and p(0).mode == Player.Mode.NORMAL and p(0).velocity.y < 0.0 and p(0).velocity.y > Tuning.JUMP_VELOCITY + 100.0,
		"Jump mid-roll is a low leap (vy %.0f)" % p(0).velocity.y)
	check(vx > top * 0.95, "...that keeps the roll's speed (%.0f px/s)" % vx)
	press(0, 0); await ticks(20)
	check(absf(p(0).velocity.x) > vx * 0.9, "...through the air, no drag (%.0f px/s)" % absf(p(0).velocity.x))
	press(0, J); await ticks(1)
	check(p(0).velocity.y < -800.0, "...and the air jump is still there")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)
	await ticks(40)

	await put(0, 20)
	press(0, CROUCH); await ticks(4)
	press(0, CROUCH | RUN); await ticks(2)
	check(p(0).mode == Player.Mode.ROLL and p(0).velocity.x > Tuning.ROLL_SPEED * 0.8, "crouch + RUN rolls off from a standstill")
	press(0, CROUCH, -1.0)
	var turned := await until(func() -> bool: return p(0).facing == -1, 40)
	check(turned and p(0).mode == Player.Mode.ROLL, "the stick against a roll brakes it and swings it round")
	press(0, 0); await ticks(60)

	await put(0, 30)
	press(0, J); await ticks(14)
	press(0, POUND, 1.0); await ticks(2)
	press(0, CROUCH, 1.0)
	await until(func() -> bool: return p(0).grounded, 90)
	await ticks(2)
	check(p(0).mode == Player.Mode.ROLL and absf(p(0).velocity.x) >= Tuning.ROLL_POUND_SPEED - 30.0,
		"the roll button held through a ground pound's landing: straight into a fast roll (%.0f px/s)" % absf(p(0).velocity.x))
	press(0, 0); await ticks(80)

	await put(0, 30)
	press(0, RUN | J, 1.0); await ticks(14)
	press(0, RUN | POUND, 1.0); await ticks(2)
	press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 90)
	await ticks(4)
	check(p(0).mode == Player.Mode.NORMAL, "a sprint held straight through a pound lands still sprinting, no roll")
	press(0, 0); await ticks(40)

	await put(0, 30)
	press(0, RUN | J, 1.0); await ticks(14)
	press(0, RUN | POUND, 1.0); await ticks(2)
	press(0, 0, 1.0); await ticks(4)
	press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 90)
	await ticks(2)
	check(p(0).mode == Player.Mode.ROLL and absf(p(0).velocity.x) >= Tuning.ROLL_POUND_SPEED - 30.0,
		"...but let go of RUN and press it again during the pound, and you roll out of the landing")
	press(0, 0); await ticks(80)


## Rolls by enemy size: small ones are bowled over, medium ones bonk you both, big ones hurt.
func _roll_tiers() -> void:
	print("== rolling into enemies by size")
	await boot(1)
	var w: Entity = world.spawn("walker", Vector2(14.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	var c: Entity = world.spawn("charger", Vector2(34.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	var t: Entity = world.spawn("tripod", Vector2(54.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	check(w.roll_tier() == 0 and c.roll_tier() == 1 and t.roll_tier() == 2, "walker small, charger medium, tripod big")
	await put(0, 11)
	p(0).invuln = 0.0
	press(0, RUN, 1.0); await ticks(12)
	press(0, RUN | CROUCH, 1.0)
	await until(func() -> bool: return w.dying, 60)
	check(w.dying and not p(0).dead and p(0).invuln == 0.0, "a roll bowls over a small enemy")
	press(0, 0); await ticks(60)
	await put(0, 28)
	p(0).invuln = 0.0
	press(0, RUN, 1.0); await ticks(30)
	press(0, RUN | CROUCH, 1.0)
	var cx: float = c.position.x
	await until(func() -> bool: return c.stun_t > 0.0, 90)
	check(c.stun_t > 0.0 and not c.dying and p(0).bonk_t == 0.0 and p(0).power == "" and p(0).invuln == 0.0,
		"a medium one is shoved back and stunned by a roll: no damage, and you don't bonk")
	press(0, 0); await ticks(14)
	check(absf(c.position.x - cx) > 40.0 and signf(c.position.x - cx) == 1.0, "...it flies back away from you (%.0f -> %.0f, shove %.0f)" % [cx, c.position.x, c.shove_v])
	await ticks(150)
	check(c.stun_t == 0.0, "then it gets up")
	await put(0, 48)
	p(0).invuln = 0.0
	p(0).give("speed")
	press(0, RUN, 1.0); await ticks(30)
	press(0, RUN | CROUCH, 1.0)
	await until(func() -> bool: return p(0).powers.is_empty(), 90)
	check(p(0).powers.is_empty() and not t.dying, "rolling into the tripod (a spin can't move it either) just hurts you")
	press(0, 0); await ticks(60)


## Bots as teammates: lifts and throws, plates, synced pounds.
func _bot_team() -> void:
	print("== bots as teammates")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	_wall(12)
	await put(0, 10)
	await put(1, 8)
	press(0, 0, 1.0)
	await until(func() -> bool: return p(0).carrier == p(1), 180)
	check(p(0).carrier == p(1), "push against a wall you can't clear: a bot comes and picks you up")
	var y0 := p(0).position.y
	await until(func() -> bool: return p(0).carrier == null, 60)
	press(0, 0)
	check(p(0).carrier == null and p(0).thrown and p(0).velocity.y < -500.0, "...and throws you up, high")
	var top := p(0).position.y
	for i in 40:
		await ticks(1)
		top = minf(top, p(0).position.y)
	check(y0 - top > 250.0, "...about %d px up" % int(y0 - top))
	await until(func() -> bool: return p(0).grounded, 200)
	await ticks(60)

	await put(0, 30)
	await put(1, 28)
	press(0, GRAB)
	var quiet := true
	for i in 240:
		await ticks(1)
		quiet = quiet and p(0).carrier == null and p(1).carrier == null and not p(1).input.is_held(InputFrame.GRAB)
	press(0, 0)
	check(quiet, "holding Grab is calling for a throw: a bot with nobody to throw leaves you be")

	# a rock thrown by a friend: it locks on to whoever's calling for it ahead, and they catch it
	await boot(2)
	await put(0, 30)
	await put(1, 36)
	var rock: Entity = world.spawn("prop", p(0).position + Vector2(20, Tuning.FEET_Y), {"kind": "carry", "pic": 3})
	rock.call("lift", p(0))
	p(0).facing = 1
	check(not Aim2D.target(p(0), p(0).position).has("call"), "nobody calling: no one's claimed the throw")
	press(1, GRAB)
	await ticks(10)
	check(Aim2D.target(p(0), p(0).position).get("player") == p(1), "hold Grab and a friend's throw locks on to you")
	press(0, GRAB)
	await ticks(2)
	await until(func() -> bool: return p(1).held_prop == rock, 120)
	check(p(1).held_prop == rock and p(0).held_prop == null, "...and you catch the rock they throw")
	await ticks(30)
	check(p(1).held_prop == rock, "...keeping it while you still hold Grab")
	press(0, 0)
	press(1, 0)
	await ticks(20)

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	var plate: Entity = world.spawn("plate", Vector2(36.5 * 64.0, FLOOR + Tuning.FEET_Y), {"need": 2, "channel": 7})
	await put(0, 34)
	await put(1, 31)
	await until(func() -> bool: return absf(p(1).position.x - plate.position.x) < 30.0, 240)
	check(absf(p(1).position.x - plate.position.x) < 30.0 and p(1).bot_plan == "plate", "a bot goes and stands on a plate near you")
	await ticks(60)
	check(absf(p(1).position.x - plate.position.x) < 30.0, "...and stays on it")

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	await put(0, 34)
	await put(1, 33)
	await ticks(20)
	press(0, J); await ticks(16)
	press(0, POUND); await ticks(2); press(0, 0)
	var joined := false
	for i in 60:
		await ticks(1)
		joined = joined or p(1).pound != Player.Pound.NONE
	check(joined, "you pound, and a bot next to you pounds with you")
	await ticks(60)


## Two bots and you: the signal adds one at a time; a bot at the bottom goes where you point, the bot between you and it too;
## what it touches is yours.
func _tall_stack() -> void:
	const STK := InputFrame.SIG_STACK
	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	await put(0, 30)
	await put(1, 27)
	await put(2, 25)
	await ticks(10)
	for n in 2:
		press(0, STK); await ticks(2); press(0, 0)
		await until(func() -> bool: return Stacking.tower_above(p(0)).size() == n + 1, 300)
		check(Stacking.tower_above(p(0)).size() == n + 1, "the Stack signal, %d: another bot climbs on" % (n + 1))
	press(0, RUN, 1.0); await ticks(60); press(0, 0)
	check(Stacking.tower_above(p(0)).size() == 2 and p(1).stack_sync > 0 and p(2).stack_sync > 0, "...both in step as you run")
	var card: Hud.Chip = world.hud._chips_by_slot[0]
	var coins := 0
	for q in world.players:
		coins += Session.coins_of(q.slot)
	check(card._mates.size() == 2 and card._coins.text == str(coins) and card._more_names.text == "+2" and card._colours().size() == 3,
		"...and one card for all three: their coins together (%s), +2, three colours" % card._coins.text)
	check(int((card._more_names.get_meta(&"hues") as ShaderMaterial).get_shader_parameter("hues_n")) == 3, "...and the +2 in all three")
	press(0, STK); await ticks(2); press(0, 0)
	await until(func() -> bool: return Stacking.tower_above(p(0)).is_empty(), 90)
	check(Stacking.tower_above(p(0)).is_empty(), "...and with both up, once more takes them off")
	await ticks(2)
	check(card._mates.is_empty() and card._coins.text == str(Session.coins_of(0)) and not card._more_names.visible, "...your card is only yours again")
	# on one bot, and down with it onto another: three high, and they stay
	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	await put(0, 30)
	await put(1, 27)
	await put(2, 25)
	await ticks(10)
	Stacking.attach(p(0), p(1), 0.0)
	await ticks(5)
	Stacking._land_on_head(p(1), p(2), p(2).top_y())
	check(p(1).carrier == p(2) and p(0).carrier == p(1), "down on another bot with the one you're on: three high")
	await ticks(150)
	check(p(1).carrier == p(2) and p(0).carrier == p(1), "...and the one in the middle doesn't hop off with you")
	press(0, RUN, 1.0); await ticks(60); press(0, 0)
	check(p(1).carrier == p(2) and p(0).carrier == p(1), "...running along too")
	await boot(2)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(3)
	check(world.hud._chips_by_slot[0].visible and not world.hud._chips_by_slot[1].visible and world.hud.mini_anchor(1).size.x > 60.0, "two people here stacked share one card")
	Stacking.detach(p(1), Vector2(200, -300))
	await ticks(3)
	check(world.hud._chips_by_slot[1].visible, "...and each their own once apart")
	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	await put(1, 30)
	await put(2, 27)
	await put(0, 33)
	Stacking.attach(p(2), p(1), 0.0)
	Stacking.attach(p(0), p(2), 0.0)
	await ticks(3)
	var x0 := p(1).position.x
	world.spawn("powerup", p(1).position + Vector2(260.0, 0.0), {"kind": "speed"})
	p(0).powers.clear()
	press(0, 0, 1.0); await ticks(70); press(0, 0)
	check(p(1).position.x > x0 + 200.0 and p(2).carrier == p(1) and p(0).carrier == p(2), "on two bots: the bottom one goes where you point, all still on (%.0f px)" % (p(1).position.x - x0))
	check(p(0).powers.has("speed") and not p(1).powers.has("speed"), "...and the power-up it runs into is yours")
	# every move is the stack's: a jump stood still, a pound out of it, a spin; nobody comes off
	await ticks(30)
	press(0, J)
	await until(func() -> bool: return not p(1).grounded, 20)
	check(not p(1).grounded and p(0).carrier == p(2), "driving it: a jump standing still is the stack's")
	await ticks(8); press(0, 0); await ticks(2)
	press(0, InputFrame.POUND)
	await until(func() -> bool: return p(1).pound != Player.Pound.NONE, 20)
	check(p(1).pound != Player.Pound.NONE and p(0).carrier == p(2), "...a ground pound too")
	press(0, 0)
	await until(func() -> bool: return p(1).grounded, 90)
	await ticks(30)
	press(0, InputFrame.SPIN)
	await until(func() -> bool: return p(1).spin_t > 0.0, 20)
	check(p(1).spin_t > 0.0 and p(0).carrier == p(2), "...and a spin")
	press(0, 0); await ticks(60)
	check(p(0).carrier == p(2) and p(2).carrier == p(1), "...all still on")
	press(0, InputFrame.GRAB); await ticks(StackSync.HOLD / 2)
	check(p(0).carrier == p(2) and StackSync.hold_k(p(0)) > 0.1 and world.hud.stack_hints._plates.has(0), "Grab held: the ring fills (%.2f)" % StackSync.hold_k(p(0)))
	press(0, 0); await ticks(3)
	check(p(0).carrier == p(2), "...let go before it's full, nothing happens")
	press(0, InputFrame.GRAB); await ticks(StackSync.HOLD + 2); press(0, 0)
	check(p(0).carrier == null and p(2).carrier == null and p(1).carried == null, "...held till it's full, the whole stack comes apart")
	await ticks(90)
	Stacking.attach(p(0), p(1), 0.0)
	await ticks(3)
	press(0, InputFrame.GRAB); await ticks(4); press(0, 0); await ticks(2)
	check(p(0).carrier == null and p(0).thrown and absf(p(0).velocity.x) > 200.0, "a tap throws you off the bot's head (%.0f)" % p(0).velocity.x)
	await ticks(60)


## Player `i` picks a command off the bot wheel.
func _tell(i: int, kind: String) -> void:
	press(i, InputFrame.COMMAND | ((WheelInput.BOT_KINDS.find(kind) + 1) << InputFrame.SWAP_SHIFT)); await ticks(2); press(i, 0); await ticks(1)


## Signalling bots: attack, stack, throw; owners; skill.
func _bot_signals() -> void:
	print("== bot signals")
	const ATT := InputFrame.SIG_ATTACK
	const STK := InputFrame.SIG_STACK
	const THR := InputFrame.SIG_THROW
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	await put(0, 30)
	await put(1, 27)
	var w: Entity = world.spawn("walker", Vector2(36.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	await ticks(10)
	press(0, ATT); await ticks(2); press(0, 0)
	check(p(1).bot_order == "attack" and p(0).signal_kind == "attack" and p(0).signal_t > 0.0, "the Attack signal: a bubble over you, and the bot takes it")
	await until(func() -> bool: return w.dying, 240)
	check(w.dying, "...it goes and beats the enemy near you")
	await ticks(30)
	await put(0, 30)
	await put(1, 27)
	await ticks(10)
	press(0, STK); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(1).carrier == p(0), 240)
	check(p(1).carrier == p(0), "the Stack signal: it climbs on your head")
	press(0, RUN, 1.0); await ticks(40); press(0, 0)
	check(p(1).carrier == p(0), "...and stays up there while you run")
	press(0, STK); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(1).carrier == null, 60)
	check(p(1).carrier == null, "...until you signal again")
	await _tall_stack()
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	await ticks(60)
	await put(0, 30)
	await put(1, 27)
	await ticks(10)
	press(0, THR, 1.0); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(0).carrier == p(1), 180)
	check(p(0).carrier == p(1), "the Throw signal: it comes and picks you up")
	await until(func() -> bool: return p(0).carrier == null, 60)
	check(p(0).thrown or absf(p(0).velocity.x) > 300.0, "...and throws you")
	await until(func() -> bool: return p(0).grounded, 200)

	# the Team Stack rule
	await boot(2)
	var sides: Array = Session.roster.map(func(e: Dictionary) -> int: return int(e.get("team", 0)))
	Session.settings["teams"] = true
	Session.settings["team_stack"] = true
	Session.roster[0].team = 1
	Session.roster[1].team = 2
	await put(0, 30)
	await put(1, 30)
	check(not Stacking._can_pickup(p(0), p(1)), "Team Stack: no picking up the other team")
	Stacking._land_on_head(p(0), p(1), p(1).top_y())
	check(p(0).carrier == null and p(0).velocity.y < 0.0, "...you bounce off their heads")
	check(Session.teams_in([0, 1]) == [1, 2], "both teams' colours on a mixed stack")
	Session.roster[1].team = 1
	check(Stacking._can_pickup(p(0), p(1)) and Session.teams_in([0, 1]) == [1], "...your own team you can")
	Stacking.attach(p(0), p(1), 0.0)
	Session.roster[1].team = 2
	await ticks(2)
	check(p(0).carrier == null, "...and one of you changing sides takes it apart")
	Session.settings["teams"] = false
	check(Stacking._can_pickup(p(0), p(1)) or p(1).pickup_cd > 0.0 or p(0).pickup_cd > 0.0, "...and with Teams off it doesn't matter")
	Session.settings["team_stack"] = false
	for i in 2:
		Session.roster[i].team = sides[i]
	# the newer commands
	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	await put(0, 30)
	await put(1, 27)
	await put(2, 26)
	await ticks(10)
	await _tell(0, "wait")
	check(p(1).bot_order == "wait" and p(2).bot_order == "wait" and p(1).signal_kind == "wait", "Wait here: they take it")
	await ticks(20)
	var x1 := p(1).position.x
	await put(0, 38)
	await ticks(150)
	check(absf(p(1).position.x - x1) < 40.0, "...and stay put while you go (%.0f)" % (p(1).position.x - x1))
	await _tell(0, "here")
	await ticks(200)
	check(absf(p(1).position.x - p(0).position.x) < 320.0 and absf(p(2).position.x - p(0).position.x) < 320.0, "Come here: they do (%.0f, %.0f)" % [p(1).position.x - p(0).position.x, p(2).position.x - p(0).position.x])
	await _tell(0, "dance")
	await ticks(90)
	check(p(1).dance != "" and p(2).dance != "", "Dance party: they dance")
	await _tell(0, "copy")
	await ticks(30)
	press(0, InputFrame.JUMP); await ticks(6)
	check(not p(1).grounded and not p(2).grounded, "Copy me: you jump, they jump")
	press(0, 0); await ticks(60)
	await _tell(0, "stack_all")
	await until(func() -> bool: return p(1).carrier != null and p(2).carrier != null, 420)
	check(Stacking.bottom_of(p(1)) == p(0) and Stacking.bottom_of(p(2)) == p(0), "Everyone stack: they all climb on")
	await _tell(0, "stack_all")
	await until(func() -> bool: return p(1).carrier == null and p(2).carrier == null, 120)
	check(p(0).carried == null, "...and again, they all hop off")
	await ticks(40)
	var mine := Session.coins_of(0)
	await _tell(0, "coins")
	world.spawn("coin", p(1).position + Vector2(150, 0), {})
	await until(func() -> bool: return Session.coins_of(0) > mine, 300)
	check(Session.coins_of(0) > mine, "Fetch coins: what they pick up is yours (%d)" % (Session.coins_of(0) - mine))
	# who listens
	var b1 := p(1)
	check(BotBrain.obeys(b1, 0, false, null) and BotBrain.obeys(b1, 0, true, null), "a public bot takes orders")
	var traits := b1.bot_traits
	b1.bot_traits |= BotBrain.RIVAL
	check(not BotBrain.obeys(b1, 0, true, null), "...a public Rival with PvP on doesn't: it's your enemy")
	b1.bot_owners = 1
	check(BotBrain.obeys(b1, 0, true, null), "...your own does")
	b1.bot_owners = 4
	check(not BotBrain.obeys(b1, 0, false, null), "...someone else's never")
	b1.bot_owners = 0
	b1.bot_traits = traits

	await boot(3)
	world._devices[2] = BotBrain.DEVICE
	p(2).bot_owners = 2
	await put(0, 30)
	await put(1, 34)
	await put(2, 32)
	await ticks(5)
	press(0, ATT); await ticks(2); press(0, 0)
	check(p(2).bot_order == "", "someone else's bot ignores your signals")
	press(1, ATT); await ticks(2); press(1, 0)
	check(p(2).signal_kind == "attack" and p(2).signal_t > 0.0, "...and answers to its owner")
	await ticks(10)

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.SPEEDRUNNER
	world.goal_x = 80.5 * 64.0
	await put(0, 4)
	await put(1, 6)
	var x0 := p(1).position.x
	await ticks(120)
	check(p(1).position.x > x0 + 500.0, "Speedrunner: it runs for the goal on its own (%.0f px)" % (p(1).position.x - x0))
	check(BotBrain.skill_name(1) == "Clumsy" and BotBrain.skill_name(9) == "Pro", "the skill levels have names")

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.PROTECTOR
	await put(0, 30)
	await put(1, 27)
	await ticks(10)
	press(0, 0, 1.0); await ticks(4); press(0, GRAB); await ticks(40); press(0, 0)
	check(p(0).carrier == null, "a bot without Helper doesn't give lifts")
	await ticks(10)
	p(1).bot_traits = BotBrain.PROTECTOR
	var w2: Entity = world.spawn("walker", p(0).position + Vector2(200.0, Tuning.FEET_Y), {"dir": 0})
	for k in 400:  # (you're not what's being tested: it takes two spins now, and it comes at you)
		p(0).invuln = 1.0
		await ticks(1)
		if w2.dying:
			break
	check(w2.dying and not p(0).dead, "Protector: it goes for the enemy near you, unasked")
	await ticks(30)

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.HUNTER
	await put(0, 4)
	await put(1, 8)
	var w3: Entity = world.spawn("walker", Vector2(14.5 * 64.0, FLOOR + Tuning.FEET_Y), {"dir": 0})
	await until(func() -> bool: return w3.dying, 240)
	check(w3.dying, "Hunter: it clears enemies around it, near you or not")
	await ticks(30)

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.COLLECTOR
	await put(0, 4)
	await put(1, 8)
	var coin: Entity = null
	for e in world.entities:  # (a coin the test level already has, ahead of the bot on the floor)
		if e.type == "coin" and e.alive and (coin == null or absf(e.position.x - p(1).position.x) < absf(coin.position.x - p(1).position.x)):
			coin = e
	if coin == null:
		world.level.set_ch(12, 11, "o")
		world._create({"type": "coin", "x": 12, "y": 11})
		coin = world.entities.back()
	else:
		p(1).place(coin.position + Vector2(-200.0, -8.0), false)
	await until(func() -> bool: return not is_instance_valid(coin) or not coin.alive, 200)
	check(not is_instance_valid(coin) or not coin.alive, "Collector: it goes and gets coins")
	await ticks(10)

	var keep_pvp: Variant = Session.settings.get("pvp", false)
	Session.settings["pvp"] = true
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.RIVAL
	p(1).bot_skill = 7
	p(0).give("speed")
	await put(0, 30)
	await put(1, 27)
	await until(func() -> bool: return p(0).invuln > 0.0, 400)
	check(p(0).invuln > 0.0 and p(0).last_hit_by == 1, "Rival with PvP on: it comes after you and hits you")

	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	p(1).bot_traits = BotBrain.RIVAL
	p(1).bot_skill = 7
	p(2).bot_traits = BotBrain.PROTECTOR
	p(2).bot_skill = 7
	p(1).give("speed")
	await put(0, 30)
	await put(1, 26)
	await put(2, 33)
	await until(func() -> bool: return p(1).invuln > 0.0 and p(1).last_hit_by == 2, 500)
	check(p(1).last_hit_by == 2, "Protector with PvP on: it fights a Rival back")
	Session.settings["pvp"] = keep_pvp
	await ticks(5)


## A red flag has to be grabbed, and bots know it.
func _bot_flag() -> void:
	print("== bots and the red flag")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	var flag: Entity = world.spawn("goal_interact", Vector2(14.5 * 64.0, FLOOR + Tuning.FEET_Y), {})
	await put(0, 13)
	await put(1, 9)
	await ticks(20)
	check(not p(1).finished, "a bot leaves the flag to you")
	p(0).position.x = flag.position.x
	press(0, GRAB); await ticks(2); press(0, 0)
	check(p(0).finished, "you grab it")
	await until(func() -> bool: return p(1).finished, 240)
	check(p(1).finished, "...then the bot goes and grabs it too")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.SPEEDRUNNER
	world.spawn("goal_interact", Vector2(24.5 * 64.0, FLOOR + Tuning.FEET_Y), {})
	await put(0, 4)
	await put(1, 8)
	await until(func() -> bool: return p(1).finished, 300)
	check(p(1).finished, "a Speedrunner runs to the red flag and grabs it")
	await ticks(5)


## A bot's page in the lobby: its tabs, its toggles, the dice, and its things.
func _bot_page_tests(lobby: Node, page: BotsPanel, bot: int, me: int) -> void:
	var device := int(Net.lobby[bot].device)
	page.show_bot(-1)
	lobby._nav._pick(page.find_child("edit%d" % bot, true, false))
	check(lobby._nav.selected() != null and lobby._nav.step(InputFrame.make(0, 0, 0, 0), 0.016) == false, "the cursor's on a bot's Edit")
	lobby._nav._press()
	lobby._nav.step(InputFrame.make(0, 0, 0, 0), 0.016)
	check(page.page == device and str(lobby._nav.selected().name) == "tab0", "Edit opens that bot's own page, the cursor on its tabs (%s)" % lobby._nav.selected().name)
	lobby._nav.step(InputFrame.make(0, 0, 0, InputFrame.NEXT), 0.016)
	lobby._nav.step(InputFrame.make(0, 0, 0, 0), 0.016)
	check(page.tab == 1, "RB is the next tab")
	lobby._nav.step(InputFrame.make(0, 0, 0, InputFrame.PREV), 0.016)
	lobby._nav.step(InputFrame.make(0, 0, 0, 0), 0.016)
	check(page.tab == 0, "...LB the one before")
	# only one way to get about at a time
	page._show_tab(BotsPanel.TABS.find("Moving"))
	var flip := func(bit: int) -> void:
		var b: BaseButton = page.find_child("trait%d_%d" % [bot, bit], true, false)
		b.button_pressed = not b.button_pressed
	flip.call(BotBrain.CLOSE)
	await ticks(2)
	var one := int(Net.lobby[bot].bot_traits)
	flip.call(BotBrain.ROOMY)
	await ticks(2)
	var two := int(Net.lobby[bot].bot_traits)
	check(one & BotBrain.CLOSE != 0 and two & BotBrain.ROOMY != 0 and two & BotBrain.CLOSE == 0 and (page.find_child("trait%d_%d" % [bot, BotBrain.ROOMY], true, false) as BaseButton).button_pressed,
		"Gives you room turns Sticks close off")
	check(BotBrain.switched(BotBrain.GUIDE, BotBrain.SPEEDRUNNER, true) == BotBrain.SPEEDRUNNER and BotBrain.switched(BotBrain.HELPER, BotBrain.CLOWN, true) == BotBrain.HELPER | BotBrain.CLOWN,
		"...and Speedrunner Leads the way; the rest go together")
	# the dice, and Undo
	var was := BotBrain.with_follow(BotBrain.HELPER | BotBrain.WARPS, BotMind.NEAREST)
	Net.lobby[bot].bot_traits = was
	page.rebuild()
	check((page.find_child("undo%d" % bot, true, false) as Button).disabled, "nothing to undo before the dice")
	for k in 3:
		(page.find_child("roll%d" % bot, true, false) as Button).pressed.emit()
		await ticks(1)
	var rolled := int(Net.lobby[bot].bot_traits)
	check(rolled != was and BotBrain.follow_of(rolled) == BotMind.NEAREST and rolled & BotBrain.WARPS != 0 and not (page.find_child("undo%d" % bot, true, false) as Button).disabled,
		"the dice: another mix of toggles, but who it goes with and its warping stay")
	(page.find_child("undo%d" % bot, true, false) as Button).pressed.emit()
	await ticks(1)
	check(int(Net.lobby[bot].bot_traits) == was, "...and Undo puts back what it had before the first of them")
	var mixes := {}
	var sound := true
	for k in 200:
		var t := BotBrain.roll(BotBrain.DEFAULT_TRAITS)
		mixes[t] = true
		for g: Array in BotBrain.EITHER:
			sound = sound and g.filter(func(b: int) -> bool: return t & b != 0).size() <= 1
		sound = sound and t & (BotBrain.RIVAL | BotBrain.AGGRESSIVE) == 0 and BotBrain.title_of(t) != BotBrain.title_of(BotBrain.DEFAULT_TRAITS)
	check(mixes.size() > 40 and sound, "...they come up all sorts, never two that don't go together, and no fighters without PvP (%d mixes)" % mixes.size())
	# its things, from its page, and back to it
	(page.find_child("things%d" % bot, true, false) as Button).pressed.emit()
	await ticks(2)
	var inv: MapMenus.Inventory = lobby._inv_menu
	check(inv != null and inv.slot == bot and inv.driver == me and not page.visible and lobby.get_node_or_null("BotsPanel") == page, "Inventory: that bot's things, the page behind them")
	if inv != null:
		inv.visit(me, MapMenus.Inventory.Tab.POWERS)
		check(inv.slot == me and not inv.visiting(), "your own card there: your things")
		inv.step(InputFrame.make(0, 0, 0, InputFrame.BACK))
		check(inv.slot == bot and inv.people and inv.recipients()[inv.person] == me, "...and Back is the bot's again")
		lobby._close_lobby_inventory()
	await ticks(2)
	check(page.visible and page.page == device, "...closed, its page is back")
	lobby._nav.step(InputFrame.make(0, 0, 0, InputFrame.BACK), 0.016)
	lobby._nav.step(InputFrame.make(0, 0, 0, 0), 0.016)
	check(page.page == -1 and lobby.get_node_or_null("BotsPanel") == page and str(lobby._nav.selected().name) == "edit%d" % bot, "Back from a bot's page is the list, the cursor on that bot")
	Net.lobby[bot].bot_traits = BotBrain.DEFAULT_TRAITS
	page.rebuild()
	# Remove, on its page: gone at one press, and back at the list
	var there := Net.lobby.size()
	page.show_bot(bot)
	(page.find_child("remove%d" % bot, true, false) as Button).pressed.emit()
	await ticks(1)
	check(Net.lobby.size() == there - 1 and page.page == -1, "Remove takes it away at one press")
	Net.add_bot()
	page.rebuild()


## The Bots page, from a paused level.
func _bots_in_a_level() -> void:
	print("== the Bots page mid-level")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	Session.roster[1].device = BotBrain.DEVICE
	await ticks(2)
	check(world._pause_options().has("Bots"), "the level's pause menu has Bots")
	world._pause(0)
	world._pause_sel = world._pause_options().find("Bots")
	press(0, InputFrame.JUMP)
	await ticks(2)
	press(0, 0)
	await ticks(2)
	var page: BotsPage = world._bots_page
	check(page != null and not world.hud._panel.visible and page.panel.find_child("edit1", true, false) != null,
		"...it opens the Bots page over the paused level")
	if page == null:
		return
	page.bot_set(1, 1, 8, BotBrain.RIVAL, 30)
	check(p(1).bot_skill == 8 and p(1).bot_traits == BotBrain.RIVAL and p(1).bot_owners == 1 and p(1).bot_warp == 30,
		"...and a change reaches the bot out there right away")
	page.panel.show_bot(1)
	page.bot_set(1, 1, 8, BotBrain.with_follow(BotBrain.RIVAL, BotMind.PICK), 30)
	check(p(1).bot_follow == BotMind.PICK and p(1).bot_traits & BotBrain.RIVAL != 0
		and page.panel.find_child("follow1", true, false) is OptionButton, "...and who it follows")
	check(BotBrain.follow_of(BotBrain.moved_follow(BotBrain.with_follow(1, BotMind.PICK + 2), {0: 0, 2: 1})) == BotMind.PICK + 1
		and BotBrain.moved_follow(BotBrain.with_follow(1, BotMind.PICK + 2), {0: 0, 1: 1}) == 1
		and BotBrain.moved_follow(BotBrain.with_follow(1, BotMind.NOBODY), {}) == BotBrain.with_follow(1, BotMind.NOBODY),
		"...which moves along with that player's slot, and lets go once they've left")
	page.bot_set(1, 1, 8, BotBrain.RIVAL, 30)
	# its things, over the page: like your own inventory, with the bot's in it, and whatever you have to put on it
	Session.owned[0] = {"hats": [], "trails": [], "trail": "", "costumes": [Costumes.ids()[1]], "costume": ""}
	Session.owned[1] = {"hats": [], "trails": [], "trail": ""}
	page.bot_look(1)
	await ticks(2)
	var inv := page.things as MapMenus.Inventory
	check(inv != null and not page.panel.visible and inv.slot == 1 and inv.driver == 0 and inv.visiting() and inv.tab == MapMenus.Inventory.Tab.LOOKS
		and not inv.can_drop_out(), "its Looks: the inventory, at the looks, with the bot's things in it")
	inv.tab = MapMenus.Inventory.Tab.COSTUMES
	inv.sel = 2
	press(0, InputFrame.JUMP)
	await ticks(2)
	press(0, 0)
	await ticks(2)
	check(inv.owns_costume(Costumes.ids()[1]) and not inv.owns_costume(Costumes.ids()[2]) and Session.costume_of(1) == Costumes.ids()[1] and Session.costume_of(0) == "",
		"...it can wear a costume of yours, and you don't (%s)" % Session.costume_of(1))
	press(0, InputFrame.BACK)
	await ticks(2)
	press(0, 0)
	await ticks(2)
	check(page.things == null and page.panel.visible and world._bots_page == page, "...and Back is the page again")
	page.bot_add()
	await ticks(2)
	check(world.players.size() == 3 and p(2).is_a_bot() and p(2).bot_traits == BotBrain.DEFAULT_TRAITS,
		"...it can add a bot")
	p(2).bot_skill = 7
	Session.owned[2] = {"hats": [], "trails": [], "trail": "", "costumes": [Costumes.ids()[3]], "costume": Costumes.ids()[3]}
	page.bot_remove(1)
	await ticks(2)
	check(world.players.size() == 2 and page.me == 0 and p(1).bot_skill == 7 and Session.costume_of(1) == Costumes.ids()[3]
		and str(Session.owned_of(2).get("costume", "")) == Costumes.ids()[1], "...and take that one away: the other one keeps its own things")
	page.bot_set(1, 0, 5, BotBrain.DEFAULT_TRAITS, 17)
	page.bot_close()
	press(0, 0)
	await ticks(3)
	check(world._bots_page == null and world.state == World.State.PLAYING and not world.hud._panel.visible,
		"...Close is out of every menu, back to the game")
	world._pause(0)
	world._pause_run("Bots")
	await ticks(2)
	press(0, InputFrame.PAUSE)
	await ticks(3)
	press(0, 0)
	await ticks(2)
	check(world._bots_page == null and world.state == World.State.PAUSED and world.hud._panel.visible, "...Esc is one back: the pause menu")
	world._resume()
	await ticks(2)


## What a bot reckons a jump will do, against the jump: on foot, the second and third in a row, and with what it's riding.
func _bot_sums() -> void:
	print("== bots' jump sums")
	for kind: String in ["on foot", "second in a row", "third in a row", "lizard", "bat", "yak", "horse", "moon_boots"]:
		await boot(1)
		if kind in ["lizard", "bat", "yak", "horse"]:
			await _ride(0, kind, 30)
		else:
			await put(0, 30)
		if kind == "moon_boots":
			p(0).give(kind)
		press(0, RUN, 1.0)
		await ticks(35)
		for i in {"second in a row": 1, "third in a row": 2}.get(kind, 0):
			press(0, RUN | J, 1.0); await ticks(14)
			press(0, RUN, 1.0)
			await until(func() -> bool: return p(0).grounded, 120)
		BotRun.body(p(0))
		var at := BotRun.feet(p(0))
		var sum := BotRun.fly(world.level, at, p(0).velocity, true, 9, 30, at.x + 9000.0, true, [])
		var again := BotRun._again != 0.0 or BotRun._hang > 0
		BotRun.plain_body()
		var t := 0
		while t < 160:
			press(0, RUN | (J if t <= 9 or (again and t >= 29 and (t < 48 or kind == "lizard")) else 0), 1.0)
			await ticks(1)
			t += 1
			if t > 3 and p(0).grounded:
				break
		press(0, 0)
		var on: Vector2 = sum.get("land", Vector2.INF)
		check(absf(BotRun.feet(p(0)).x - on.x) < 30.0 and absi(t - int(sum.get("t", 0))) <= 3,
			"%s: a bot knows where its jump will land (%.1f tiles on, and it's %.1f; %d ticks, and it's %d)"
			% [kind, (on.x - at.x) / 64.0, (BotRun.feet(p(0)).x - at.x) / 64.0, int(sum.get("t", 0)), t])


## The bot achievements: each counts what it says.
func _bot_achievements() -> void:
	print("== bot achievements")
	var ids := {}
	var bad: Array = []
	for a: Array in Achievements.LIST:
		if ids.has(a[0]) or (Achievements.reward(a)[0] == "hat" and Hats.index_of(str(a[5])) < 0):
			bad.append(a[0])
		ids[a[0]] = true
	check(bad.is_empty(), "every achievement has its own id and a real hat (%s)" % str(bad))
	var keep_stats := Achievements.stats.duplicate()
	var keep_done := Achievements.done.duplicate()
	Achievements.stats = {}
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	Session.roster[1].device = BotBrain.DEVICE
	var got := func(stat: String) -> int: return int(Achievements.stats.get(stat, 0))

	Stacking.attach(p(0), p(1), 0.0)
	check(got.call("bot_stack") == 0, "a person on a bot isn't a bot on a person")
	Stacking.throw(p(1), world.players)
	check(got.call("bot_tosses") == 1, "thrown by a bot: counted")
	Stacking.detach(p(0), Vector2.ZERO)
	p(0).thrown = false
	Stacking.attach(p(1), p(0), 0.0)
	check(got.call("bot_stack") == 1, "a bot on your head: counted")
	Stacking.throw(p(0), world.players)
	check(got.call("bot_bowled") == 1, "throwing a bot: counted")
	Stacking.detach(p(1), Vector2.ZERO)
	p(1).thrown = false

	world._pop_bubble(p(0), p(1))
	world._pop_bubble(p(1), p(0))
	check(got.call("bot_rescues") == 1 and got.call("bots_rescued") == 1, "bubble rescues, both ways: counted")

	p(1).bot_traits = BotBrain.RIVAL
	world._count_bot_ko(p(1), p(0))
	check(got.call("bot_betrayals") == 1 and Achievements.is_done("et_tu"), "knocked out by a Rival: Et Tu, Bot?")
	world._count_bot_ko(p(0), p(1))
	check(got.call("rival_kos") == 1, "knocking out a Rival: counted")

	world.add_coins(5, Vector2.ZERO, p(1))
	check(got.call("bot_coins") == 5, "a bot's coins: counted")
	press(0, InputFrame.SIG_ATTACK)
	await ticks(1)
	press(0, 0)
	await ticks(1)
	check(got.call("bot_signals") == 1, "signalling a bot: counted")
	world.finish_player(p(1))
	check(Achievements.is_done("toaster"), "a bot at the goal first: Beaten by a Toaster")
	Achievements.stats = keep_stats
	Achievements.done = keep_done


## Teams: who fights whom. Owners: who manages a bot. Two separate things.
func _bot_teams() -> void:
	print("== teams and owners")
	var keep := Session.settings.duplicate()
	Session.settings.pvp = true
	Session.settings.teams = false
	await boot(2)
	p(0).team = 1
	p(1).team = 1
	check(Pvp.hit(world, p(0), p(1), "spin"), "Teams off: picking a team changes nothing")
	await ticks(90)
	Session.settings.teams = true
	check(not Pvp.hit(world, p(0), p(1), "spin"), "Teams on: a teammate can't be hurt")
	p(1).team = 3
	check(Pvp.hit(world, p(0), p(1), "spin"), "...another team can")
	await ticks(90)
	var last := Session.TEAMS.size() - 1
	p(0).team = last
	p(1).team = last
	check(last == 10 and not Pvp.hit(world, p(0), p(1), "spin"), "ten teams, the newest a side like any other (%s)" % Session.team_name(last))
	var apart := INF
	for a in range(1, last + 1):
		for b in range(a + 1, last + 1):
			var ca := Session.team_color(a)
			var cb := Session.team_color(b)
			apart = minf(apart, Vector3(ca.r - cb.r, ca.g - cb.g, ca.b - cb.b).length())
	check(apart > 0.25, "...each in a colour of its own (closest two %.2f apart)" % apart)
	var purple := Session.team_color(6)
	var pink := Session.team_color(7)
	check(pink.get_luminance() - purple.get_luminance() > 0.35, "...purple deep and pink pale, so a glow of one isn't taken for the other")
	var was: int = Session.team_of(0)
	var picked := {}
	for i in Session.TEAMS.size():
		Session.cycle_team(0, 1)
		picked[Session.team_of(0)] = true
	check(picked.size() == 11 and Session.team_of(0) == was, "...and the picker goes round them all and back")
	check(Session.team_edge(Session.team_color(9)) == Color.WHITE and Session.team_edge(Session.team_color(1)) == Color.BLACK
		and "blend_mix" in MapPlayer._ring_shader(true).code and "blend_add" in MapPlayer._ring_shader().code,
		"...and a black team is edged in white, its ring on the ground drawn dark")
	p(0).team = 0
	p(1).team = 0
	check(Pvp.hit(world, p(0), p(1), "spin"), "...and no team means against everyone")

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.RIVAL
	p(1).bot_skill = 7
	p(1).give("speed")
	p(0).team = 1
	p(1).team = 1
	await put(0, 30)
	await put(1, 26)
	await ticks(240)
	check(p(0).last_hit_by != 1 and p(0).invuln == 0.0, "a red Rival leaves a red player alone")
	check(not p(1).dead and absf(p(1).position.x - p(0).position.x) < 400.0, "...and tags along, since nobody's left to fight")
	p(0).team = 2
	await until(func() -> bool: return p(0).invuln > 0.0 and p(0).last_hit_by == 1, 500)
	check(p(0).last_hit_by == 1, "...but goes for a blue one")

	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	p(1).bot_traits = BotBrain.RIVAL
	p(2).bot_traits = BotBrain.PROTECTOR
	p(2).bot_skill = 7
	p(1).team = 1
	p(2).team = 1
	p(0).team = 2
	check(BotBrain._rival_near(p(2), world, p(0)) == null, "a Protector won't fight its own team's Rival")
	p(2).team = 2
	await put(0, 30)
	await put(1, 26)
	await put(2, 33)
	check(BotBrain._rival_near(p(2), world, p(0)) == p(1), "...but goes for the other team's")
	p(1).team = 0
	p(2).team = 3
	p(0).team = 3
	check(BotBrain._leader(world, p(2)) == p(0), "a bot follows a human on its own team")

	# owners: 2 and 4 manage it; 1 and 3 don't, and that says nothing about teams
	await boot(4)
	world._devices[3] = BotBrain.DEVICE
	Session.roster[3].device = BotBrain.DEVICE
	p(3).bot_owners = (1 << 1) | (1 << 2)
	check(BotBrain._bots_of(p(1), world).has(p(3)) and BotBrain._bots_of(p(2), world).has(p(3)), "a bot can have several owners")
	check(not BotBrain._bots_of(p(0), world).has(p(3)), "...and the rest can't signal it")
	p(3).bot_owners = 0
	check(BotBrain._bots_of(p(0), world).has(p(3)), "no owners at all: a public bot")
	Session.roster[3].bot_owners = (1 << 1) | (1 << 2)
	Session.roster[3].bot_traits = BotBrain.DEFAULT_TRAITS
	var page := BotsPage.new(world, 0)
	world.add_child(page)
	page.panel.show_bot(3)
	await ticks(2)
	check(page.panel.find_child("team3", true, false) != null and (page.panel.find_child("team3", true, false) as OptionButton).disabled,
		"the page shows its team, greyed out for a non-owner")
	check((page.panel.find_child("own3_1", true, false) as Button).button_pressed
		and not (page.panel.find_child("own3_0", true, false) as Button).button_pressed, "...and who owns it")
	page.me = 1
	page.panel.rebuild()
	await ticks(1)
	check(not (page.panel.find_child("own3_2", true, false) as Button).disabled, "an owner can change who else owns it")
	page.bot_team(3, 2)
	check(p(3).team == 2, "...and its team, at once")
	(page.panel.find_child("own3_1", true, false) as Button).button_pressed = false
	await ticks(2)
	check(p(3).bot_owners == 1 << 2 and (page.panel.find_child("skill3", true, false) as Slider).editable == false,
		"giving up your share of it greys it out for you")
	Session.settings.teams = false
	page.panel.rebuild()
	await ticks(1)
	check(page.panel.find_child("team3", true, false) == null, "with the Teams rule off the team picker's gone")
	page.queue_free()
	Session.settings.teams = true
	SettingsRows.group = "rules"
	check(SettingsRows.lines(0).any(func(l: String) -> bool: return l.begins_with("Your team")), "the pause menu's Game rules has your team")
	var row := SettingsRows.count(0) - 1
	SettingsRows.change(row, 1, 0)
	check(Session.team_of(0) == 1, "...and steps through them")
	Session.settings.teams = false
	check(not SettingsRows.lines(0).any(func(l: String) -> bool: return l.begins_with("Your team")), "...only with the rule on")
	SettingsRows.group = "settings"
	Session.settings.merge(keep, true)
	await ticks(2)


## The pause menu and inventory as small pop-ups in a level.
func _mini_menus() -> void:
	print("== the little menus in a level")
	await boot(2)
	press(0, InputFrame.PAUSE)
	await ticks(2)
	press(0, 0)
	await ticks(2)
	check(world._mini.is_open(0) and world.state == World.State.PLAYING and not get_tree().paused,
		"Pause pops up a little menu and the level keeps going")
	var x1: float = p(1).position.x
	var x0: float = p(0).position.x
	press(1, 0, 1.0)
	press(0, 0, 1.0)
	await ticks(30)
	press(1, 0)
	press(0, 0)
	check(p(1).position.x > x1 + 40.0, "...others keep moving")
	check(absf(p(0).position.x - x0) < 5.0, "...and you stand still while it's open")
	var m0: MiniMenu = world._mini.menus[0].menu
	check(m0.title == "%s Paused" % Session.tag_of(0), "its title says whose it is (%s)" % m0.title)
	var picks: Array[int] = []
	m0.picked.connect(func(row: int) -> void: picks.append(row))
	var before := m0.sel
	m0.nav(InputFrame.make(0, 0.0, -1.0, InputFrame.JUMP), 0.016)  # W: Up and Jump at once
	m0.nav(InputFrame.make(InputFrame.JUMP, 0.0, 0.0, 0), 0.016)
	check(picks.is_empty() and m0.sel != before, "on a keyboard W moves the cursor up and doesn't also pick")
	m0.nav(InputFrame.make(0, 0.0, 0.0, InputFrame.JUMP), 0.016)
	check(picks.size() == 1, "...and Jump alone still picks")
	m0.nav(InputFrame.make(InputFrame.JUMP, 0.0, 0.0, 0), 0.016)
	press(0, InputFrame.PAUSE)
	await ticks(1)
	press(0, 0)
	await ticks(2)
	check(not world._mini.is_open(0), "Pause again closes it")
	press(0, InputFrame.PAUSE)
	await ticks(90)
	press(0, 0)
	check(world.state == World.State.PAUSED and not world._mini.is_open(0), "holding Pause fills the ring and opens the full menu (state %d, open %s)" % [world.state, str(world._mini.menus.keys())])
	world._resume()
	await ticks(5)
	var owned_before: Dictionary = Session.owned.duplicate(true)
	Session.owned[0] = {"hats": [], "trails": [], "trail": "", "costumes": ["tiger"], "costume": "", "favs": ["costume:tiger"]}
	press(0, InputFrame.STORAGE)
	await ticks(2)
	press(0, 0)
	await ticks(2)
	check(world._mini.is_open(0) and world._mini.menus[0].page == "inv", "Storage opens the little inventory in a level")
	world._mini._cycle(0, 2, 1)
	check(p(0).costume == "tiger", "...a costume goes on you live")
	world._mini._show(0, 0)
	var inv_rows: MiniRows = world._mini.menus[0].menu._rows
	var pictured := inv_rows.shown_rows().filter(func(r: Dictionary) -> bool: return r.icon)
	check(pictured.size() >= 2, "the little inventory shows a picture of your colour and costume (%d rows)" % pictured.size())
	var words := func(line: Array) -> String: return "".join(line.map(func(q: Array) -> String: return str(q[0])))
	var in_order := true
	for r: Dictionary in inv_rows._rows:
		if r.icon_node != null:  # (icon : name < value >, with nothing over anything else, the cursor's mark outside it)
			var pic: TextureRect = r.icon_node
			var left := float(r.x) + float(r.lead_w)
			in_order = in_order and is_equal_approx(pic.position.x, left) and str(words.call(r.name)).begins_with(": ") \
				and (float(r.lead_w) > 0.0) == (int(r.line) == 0) \
				and pic.position.x + pic.size.x + float(r.name_w) + float(r.value_w) < float(r.x) + float(r.w)
	check(in_order, "...the picture first, then the name and what's worn")
	var menu0: MiniMenu = world._mini.menus[0].menu
	menu0.nav(InputFrame.make(0, 0.0, 1.0, 0), 1.0 / 60.0)  # down a row
	var still := menu0._rows.shown_rows().filter(func(r: Dictionary) -> bool: return r.icon)
	check(menu0.sel == 1 and still.size() == pictured.size(), "...and they stay as the cursor moves")
	world._mini._picked(menu0.lines.find("Close"), 0)  # (found by name: favourites add rows above it)
	await ticks(3)
	MiniPause.big_only = true
	press(0, InputFrame.PAUSE)
	await ticks(2)
	press(0, 0)
	check(world.state == World.State.PAUSED, "with Mini pause off, Pause is the full menu as before")
	MiniPause.big_only = false
	Session.owned = owned_before
	world._resume()
	await ticks(3)


## The little menu at the edges of a group of twelve.
func _mini_in_a_crowd() -> void:
	print("== the little menu with twelve players")
	await boot(12)
	await ticks(5)
	var screen: Vector2 = world.hud.mini_screen()
	var smallest := 1.0
	for slot in [0, 5, 6, 11]:
		world._mini.open(slot, "pause")
		await ticks(20)
		var m: MiniMenu = world._mini.menus[slot].menu
		var r := m.visual_rect()
		var card: Rect2 = world.hud.mini_anchor(slot)
		var on_card := r.position.y >= card.end.y - 4.0 if world.hud.mini_from_top(slot) else r.end.y <= card.position.y + 4.0
		check(r.position.x >= 0.0 and r.end.x <= screen.x and r.position.y >= 0.0 and on_card,
			"P%d's little menu is on screen and sits on its card (%s on %s, card %s)" % [slot + 1, str(r), str(screen), str(card)])
		check(r.size.x >= card.size.x - 1.0, "...at least as wide as the card (%.0f of %.0f)" % [r.size.x, card.size.x])
		smallest = minf(smallest, m.scale.x)
		check(absf(m.scale.x - clampf(world.hud.mini_scale(slot), MiniMenu.MIN_SCALE, MiniMenu.MAX_SCALE)) < 0.01,
			"...and it's drawn at the card's scale (%.2f)" % m.scale.x)
		world._mini.close(slot)
		await ticks(15)
	check(smallest >= MiniMenu.MIN_SCALE - 0.01 and smallest <= MiniMenu.MAX_SCALE, "...never smaller than readable (%.2f)" % smallest)
	# squeeze the cards the way a small window does, and it follows them down
	world.hud._chips.scale = Vector2(0.4, 0.4)
	world._mini.open(3, "pause")
	await ticks(20)
	var squeezed: MiniMenu = world._mini.menus[3].menu
	check(absf(squeezed.scale.x - MiniMenu.MIN_SCALE) < 0.01, "...and with the cards squeezed it stops at the smallest size (%.2f)" % squeezed.scale.x)
	world._mini.close(3)
	await ticks(5)


## P7 to P12 along the top: their cards, their menus dropping down, and the rest of the HUD clear of them.
func _top_row() -> void:
	print("== the top row of cards")
	await boot(1)
	await ticks(8)
	var solo: float = world.hud._chips.scale.x
	await boot(3)
	await ticks(8)
	var three: float = world.hud._chips.scale.x
	await boot(6)
	await ticks(8)
	var six: float = world.hud._chips.scale.x
	check(solo > 1.3 and solo > three and three > six - 0.001 and six <= 1.001,
		"a lone player gets a big card, and the cards shrink as the group grows (%.2f, %.2f, %.2f)" % [solo, three, six])
	check(world.hud.top_inset() == 0.0, "...with no top row until there are seven")
	for n in [7, 8, 9, 11]:
		await boot(n)
		await ticks(10)
		var below := 0
		var above := 0
		for s in n:
			if world.hud.mini_from_top(s):
				above += 1
			else:
				below += 1
		check(below == (n + 1) / 2 and above == n / 2, "%d players split evenly, %d along the bottom and %d along the top" % [n, below, above])
		var lo := [INF, INF]
		var hi := [-INF, -INF]
		for s in n:
			var r: Rect2 = world.hud.mini_anchor(s)
			var row := 1 if world.hud.mini_from_top(s) else 0
			lo[row] = minf(lo[row], r.position.x)
			hi[row] = maxf(hi[row], r.end.x)
		var middle_below: float = (lo[0] + hi[0]) * 0.5
		var middle_above: float = (lo[1] + hi[1]) * 0.5
		check(absf(middle_above - middle_below) < 3.0, "...and the top row is centred over the bottom one (%.0f, %.0f)" % [middle_above, middle_below])
	await boot(12)
	await ticks(10)
	var hud: Hud = world.hud
	var screen: Vector2 = hud.mini_screen()
	var along_top := true
	var along_bottom := true
	for s in 12:
		var card: Rect2 = hud.mini_anchor(s)
		if s >= 6:
			along_top = along_top and card.position.y < 150.0
		else:
			along_bottom = along_bottom and card.end.y > screen.y - 150.0
	check(along_top and along_bottom, "P1-P6 along the bottom and P7-P12 along the top")
	var plates: Array[Rect2] = []
	for c: Control in [hud._info_plate, hud._tally_plate]:
		if c.visible:
			plates.append(Rect2(c.global_position, c.get_combined_minimum_size().max(c.size)))
	var clear := true
	for s in range(6, 12):
		for r in plates:
			clear = clear and not hud.mini_anchor(s).grow(-1.0).intersects(r)
	check(clear, "...and the top cards fit between the title and the tally")
	check(hud._info_plate.position == Hud.INFO_AT and hud._time_plate.position.y >= Hud.INFO_AT.y + (hud._info_plate.size.y if hud._info_plate.visible else 0.0)
		and hud._tally_plate.get_child(0).is_ancestor_of(hud._coins) and hud._tally_plate.get_child(0).is_ancestor_of(hud._seeds) and hud._tally_plate.get_child(1).is_ancestor_of(hud._scrolls), "the sprouts and green coins over the name and clock, the team's coins, crowns and seeds over the finds")
	for s in [6, 9, 11]:
		world._mini.open(s, "pause")
	await ticks(70)
	var down := true
	for s in [6, 9, 11]:
		var r: Rect2 = (world._mini.menus[s].menu as MiniMenu).visual_rect()
		down = down and r.position.y >= hud.mini_anchor(s).end.y - 5.0 and r.position.x >= 0.0 and r.end.x <= screen.x
	check(down, "their little menus drop down from the card, on screen")
	world._mini.close_all()
	await ticks(20)
	hud.flash("A notification")
	await ticks(80)
	check(hud._toasts.offset_top >= hud.top_inset() - 1.0 and hud.top_inset() > 0.0,
		"notifications sit under the top row (%.0f under %.0f)" % [hud._toasts.offset_top, hud.top_inset()])
	hud.show_panel("Paused", ["Resume", "Settings", "Back"], 0)
	await ticks(2)
	check(hud._panel.position.y >= hud.top_inset() - 1.0 and hud._panel.get_rect().end.y <= screen.y - hud.bottom_inset() + 1.0,
		"...and so does the pause panel")
	var long_menu: Array = []
	for n in 90:
		long_menu.append("Setting %d   < On >" % n)
	hud.show_panel("Settings", long_menu, 45)
	await ticks(2)
	var shown := hud._panel.shown_rows().filter(func(r: Dictionary) -> bool: return int(r.line) >= 0).size()
	check(shown > 12 and shown < long_menu.size(),
		"a menu too long to fit scrolls, showing as many rows as fit (%d of %d), not just a few" % [shown, long_menu.size()])
	hud.hide_panel()
	await boot(2)
	await ticks(5)


## The lobby, the first time it's laid out: the cards are full size straight away, not small until you come back.
func _lobby_first_look() -> void:
	print("== the lobby's first look")
	var keep: Array = Net.lobby.duplicate(true)
	for n in [1, 6]:
		Net.lobby.clear()
		for i in n:
			Net._add_player(1, 100 + i)
		var fresh = load("res://scenes/lobby.tscn").instantiate()
		get_tree().root.add_child(fresh)
		var sizes: Array[float] = []
		for frame in 4:
			await get_tree().process_frame
			sizes.append(fresh._grid.scale.x)
		check(sizes.all(func(k: float) -> bool: return k > 0.99), "%d card%s at full size from the very first frames (%s)" % [n, "" if n == 1 else "s", str(sizes)])
		fresh.queue_free()
		await get_tree().process_frame
	Net.lobby.assign(keep)


## 24 players: every one of them a colour of their own, and the HUD, the lobby and the menus at 12 a row.
func _twenty_four() -> void:
	print("== 24 players")
	check(Session.MAX_PLAYERS == 24 and Session.COLORS.size() >= 24 and Net.MAX_GUESTS >= 23, "the game takes 24 players, with a colour for each")
	var keep: Array = Net.lobby.duplicate(true)
	Net.lobby.clear()
	for i in 24:
		Net._add_player(1, 100 + i)
	var seen := {}
	for e in Net.lobby:
		seen[int(e.color)] = true
	check(Net.lobby.size() == 24 and seen.size() == 24, "24 players join, and all 24 colours are different (%d)" % seen.size())
	Net.lobby.assign(keep)
	await boot(24)
	await ticks(12)
	var hud: Hud = world.hud
	var screen: Vector2 = hud.mini_screen()
	var below := 0
	var above := 0
	for s in 24:
		if hud.mini_from_top(s):
			above += 1
		else:
			below += 1
		var r: Rect2 = hud.mini_anchor(s)
		if s in [0, 11, 12, 23]:
			check(r.position.x >= -1.0 and r.end.x <= screen.x + 1.0, "P%d's card is on screen (%s)" % [s + 1, str(r)])
	check(below == 12 and above == 12, "the HUD splits 24 into 12 and 12 (%d, %d)" % [below, above])
	var clash := ""
	for i in 24:
		for j in range(i + 1, 24):
			if hud.mini_anchor(i).grow(-2.0).intersects(hud.mini_anchor(j).grow(-2.0)):
				clash += " %d/%d" % [i + 1, j + 1]
	check(clash == "", "...no two cards cover each other%s" % clash)
	check(hud._chips.scale.x >= 0.8 and hud._chips.columns <= 6 and hud._chips_top.columns <= 6,
		"...the cards wrap into two rows of six a side so they stay big (%.2f, %d and %d across)" % [hud._chips.scale.x, hud._chips.columns, hud._chips_top.columns])
	var spots := {}
	var inside := true
	for p in world.players:
		spots[int(p.position.x / 8.0)] = true
		inside = inside and p.position.x > 0.0 and p.position.x < world.level.width * Level.TILE
	check(inside and not world.players.any(func(p: Player) -> bool: return p.dead), "all 24 start on the level and alive")
	for s in 24:
		world._mini.open(s, "pause")
	await ticks(90)
	var rects: Array[Rect2] = []
	for s in 24:
		rects.append((world._mini.menus[s].menu as MiniMenu).visual_rect())
	clash = ""
	for i in 24:
		if rects[i].position.x < 1.0 or rects[i].end.x > screen.x - 1.0:
			clash += " [%d off screen]" % (i + 1)
		for j in range(i + 1, 24):
			if rects[i].grow(-1.0).intersects(rects[j].grow(-1.0)):
				clash += " [%d covers %d]" % [i + 1, j + 1]
	check(clash == "", "all 24 little menus open at once without covering each other%s" % clash)
	world._mini.close_all()
	await ticks(20)
	await boot(2)
	await ticks(5)


## Open menus mustn't cover each other: they slide aside, and shrink together if they must.
func _mini_overlap() -> void:
	print("== little menus open together")
	await boot(12)
	await ticks(5)
	var screen: Vector2 = world.hud.mini_screen()
	var cases := {"two neighbours": [0, 1], "the two ends of the first row": [0, 5], "a row and the one under it": [2, 8],
		"three in a column": [1, 7, 6], "the two ends of the second row": [6, 11], "everyone": [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]}
	for name: String in cases:
		var slots: Array = cases[name]
		for s in slots:
			world._mini.open(s, "pause")
		await ticks(70)  # (time to slide)
		var rects: Array[Rect2] = []
		for s in slots:
			rects.append((world._mini.menus[s].menu as MiniMenu).visual_rect())
		var clash := ""
		for i in rects.size():
			if rects[i].position.x < 2.0 or rects[i].end.x > screen.x - 2.0:
				clash += " [%d off screen %s]" % [slots[i], str(rects[i])]
			for j in range(i + 1, rects.size()):
				if rects[i].grow(-1.0).intersects(rects[j].grow(-1.0)):
					clash += " [%d covers %d]" % [slots[i], slots[j]]
		check(clash == "", "%s: no little menu covers another or leaves the screen%s" % [name, clash])
		var crowd: float = (world._mini.menus[slots[0]].menu as MiniMenu).crowd
		if name == "two neighbours" or name == "the two ends of the first row":
			check(crowd == 1.0, "...and two don't shrink, they just slide (%.2f)" % crowd)
		elif name == "everyone":
			check(crowd <= 1.0 and crowd > 0.1, "...a full house still fits, shrinking together only if it must (%.2f)" % crowd)
		world._mini.close_all()
		await ticks(20)
	# one alone goes straight back over its card
	world._mini.open(3, "pause")
	await ticks(60)
	var m: MiniMenu = world._mini.menus[3].menu
	var card: Rect2 = world.hud.mini_anchor(3)
	check(absf(m.visual_rect().get_center().x - card.get_center().x) < 3.0 or m.visual_rect().position.x <= 5.0
		or m.visual_rect().end.x >= screen.x - 5.0, "a lone menu sits right over its own card")
	world._mini.close_all()
	await ticks(20)


## Jump on a row of the little pause menu does it: no hovering over it in the big menu.
func _mini_runs_rows() -> void:
	print("== rows of the little menu")
	await boot(2)
	await ticks(5)
	world._mini.open(0, "pause")
	await ticks(3)
	var rows: Array = world._mini._options(0)
	var controls := rows.find("Controls")
	world._mini._picked(controls, 0)
	await ticks(3)
	check(world.state == World.State.PAUSED and world._controls_open, "Jump on Controls opens the Controls page, not just the big menu")
	world._resume()
	await ticks(3)
	world._mini.open(0, "pause")
	await ticks(3)
	var restart := rows.find("Restart level")
	world._mini._picked(restart, 0)
	check(world._mini.is_open(0) and world.state == World.State.PLAYING and str(world._mini.menus[0].menu.lines[restart]).contains("Press again"),
		"Restart level asks first (Press again)")
	world._mini.close_all()
	await ticks(3)


## Changing your colour from the little inventory mustn't change how big the HUD is.
func _mini_colour_keeps_hud() -> void:
	print("== a colour change keeps the HUD's size")
	for n in [1, 3]:
		await boot(n)
		await ticks(10)
		var size_before: float = world.hud._chips.scale.x
		var inset_before: float = world.hud.bottom_inset()
		world._mini.open(0, "inv")
		await ticks(5)
		var t_open: float = world.elapsed
		await ticks(10)
		check((world.elapsed == t_open) == (n == 1),
			"%d player%s: the level %s while P1's little menu is open" % [n, "" if n == 1 else "s", "waits" if n == 1 else "plays on for the others"])
		world._mini._cycle(0, 1, 1)  # the colour
		await ticks(20)
		check(absf(world.hud._chips.scale.x - size_before) < 0.01 and absf(world.hud.bottom_inset() - inset_before) < 1.0,
			"%d player%s: the HUD cards stay the same size when a colour changes (%.2f then %.2f)" % [n, "" if n == 1 else "s", size_before, world.hud._chips.scale.x])
		world._mini.close_all()
		await ticks(5)


## What this machine remembers between runs.
func _remembering() -> void:
	print("== remembered players and looks")
	var keep := Session.settings.duplicate(true)
	var keep_lobby: Array = Net.lobby.duplicate(true)
	Session.memory_test = true
	Session.settings.players = {}
	Session.settings.wear = {}
	Net.lobby.clear()
	var red := {peer = Net.my_peer(), device = InputHub.KB_A, color = 3, ready = false, hat = -1, name = "Rusty"}
	Session.remember_players([red], Net.my_peer())
	Net._add_player(Net.my_peer(), InputHub.KB_A)
	check(int(Net.lobby[0].color) == 3 and str(Net.lobby[0].name) == "Rusty", "a joining player gets their last colour and name back")
	Net.lobby.clear()
	check(Session.remembered_wear(3).get("name", "") == "Rusty", "a preset colour remembers what it had on")
	var own := {color = Color.ORANGE, name = "Lava"}
	var mine := {peer = Net.my_peer(), device = InputHub.KB_A, color = Session.COLORS.size(), ready = false, hat = -1,
		look = own, name = "Ash"}
	Session.remember_players([mine], Net.my_peer())
	Net._add_player(Net.my_peer(), InputHub.KB_A)
	check(int(Net.lobby[0].color) >= Session.COLORS.size() and Net.lobby[0].look.name == "Lava", "...and their own look comes back too")
	Net.lobby.clear()
	Net._add_player(1, BotBrain.DEVICE)
	check(str(Net.lobby[0].get("name", "")) == "", "bots don't pick up a player's outfit")
	Net.lobby.clear()
	check(Session.clean_look({"color": Color.RED, "name": "x", "wear": {"hat": 2}}).wear.hat == 2, "a saved look keeps its cosmetics")
	Session.memory_test = false
	Session.settings.merge(keep, true)
	Net.lobby.assign(keep_lobby)


## The optional stick settings work in play and never in menus.
func _stick_settings() -> void:
	print("== Stick settings")
	var kept := Session.settings.duplicate()
	var run := func(x: float) -> bool: return InputHub._stick_extras(0, x, 0.0) & InputFrame.RUN != 0
	var tap := func() -> void:
		run.call(1.0)
		run.call(0.0)
	InputHub.in_play = true
	InputHub.menu_devices = {}
	Session.settings["double_tap_sprint"] = false
	tap.call()
	check(not run.call(1.0), "double tap sprint is off until it's turned on")
	run.call(0.0)
	Session.settings["double_tap_sprint"] = true
	check(not run.call(1.0), "one push doesn't sprint")
	run.call(0.0)
	check(run.call(1.0) and run.call(1.0), "a quick second push the same way sprints, and keeps sprinting")
	check(not run.call(0.0), "...until it's let go")
	check(not run.call(-1.0), "a push the other way isn't a double tap")
	run.call(0.0)
	OS.delay_msec(InputHub.SPRINT_TAP_MSEC + 20)
	check(not run.call(-1.0), "too slow isn't a double tap")
	run.call(0.0)
	check(InputHub._stick_extras(0, 0.0, -1.0) & InputFrame.RUN == 0, "...and any direction counts: up after left is a new first tap")
	InputHub._stick_extras(0, 0.0, 0.0)
	check(InputHub._stick_extras(0, 0.0, -1.0) & InputFrame.RUN != 0, "up twice sprints too")
	InputHub._stick_extras(0, 0.0, 0.0)
	Session.settings["double_tap_sprint"] = false
	Session.settings["stick_jump"] = true
	InputHub.in_play = false
	InputHub._stick_extras(0, 0.0, -1.0)
	var flick := InputHub._stick_extras(0, 0.0, 0.0)
	InputHub.menu_devices = {0: true}
	check(flick & InputFrame.JUMP == 0, "in a menu a flick up only moves the cursor: it doesn't press Jump and pick the row")
	InputHub.in_play = true
	InputHub._stick_extras(0, 0.0, -1.0)
	flick = InputHub._stick_extras(0, 0.0, 0.0)
	check(flick & InputFrame.JUMP == 0, "...and the same in a small pop-up menu")
	InputHub.menu_devices = {}
	InputHub._stick_extras(0, 0.0, -1.0)
	check(InputHub._stick_extras(0, 0.0, 0.0) & InputFrame.JUMP != 0, "in play the flick still jumps")
	InputHub.in_play = false
	Session.settings = kept
	InputHub._tap_until.clear()


## Separate keyboards: the helper's packets become one device per keyboard, and the main keyboard stops hearing them.
func _keyboards() -> void:
	print("== Separate keyboards")
	# always a port of our own: with the game open here, its helper would send what's really being typed to the usual one
	if KeyboardBridge._udp != null:
		KeyboardBridge._udp.close()
		KeyboardBridge._udp = null
	KeyboardBridge.test_port = 49100 + randi() % 800
	KeyboardBridge._tried = false
	if not KeyboardBridge.listening():
		print("  (the port's in use here: skipped)")
		return
	var sender := PacketPeerUDP.new()
	sender.set_dest_address("127.0.0.1", KeyboardBridge.port())
	var label := func(n: int, id: String, text: String) -> void:
		var p := PackedByteArray([0x4B, 0x42, 0x4E, n, id.length()])
		p.append_array(id.to_ascii_buffer())
		p.append(text.length())
		p.append_array(text.to_utf8_buffer())
		sender.put_packet(p)
	var state := func(n: int, keys: Array = [], mouse := 0) -> void:
		var p := PackedByteArray([0x4B, 0x42, 0x31, n, 3, mouse & 0xFF, mouse >> 8, keys.size()])
		for k: int in keys:
			p.append(k & 0xFF)
			p.append(k >> 8)
		sender.put_packet(p)
	var settle := func() -> void:  # (frames fly by in a test: give the packet a moment to arrive)
		OS.delay_msec(5)
		KeyboardBridge.pump()
		await get_tree().process_frame
		await get_tree().process_frame
	var kept := Session.settings.duplicate()
	Session.settings[KeyboardBridge.SETTING] = true
	Session.settings["main_keyboard"] = ""
	Session.settings["mouse_links"] = {}
	KeyboardBridge.reset()
	check(not KeyboardBridge.active() and KeyboardBridge.key_held(InputHub.KB_A, KEY_SPACE) == Input.is_physical_key_pressed(KEY_SPACE),
		"with no helper, the keyboard is Godot's as ever")
	label.call(0, "box-main", "")
	label.call(1, "box-rii", "Rii Keyboard")
	label.call(2, "box-mouse", "")
	for n in 3:
		state.call(n)
	await settle.call()
	check(KeyboardBridge.active() and KeyboardBridge.present().is_empty(), "keyboards nobody has typed on aren't players yet")
	var main := InputHub.KB_A
	var rii := KeyboardBridge.BASE - 1
	state.call(0, [0x1E])  # A
	await settle.call()
	check(Session.settings.main_keyboard == "box-main" and KeyboardBridge.key_held(main, KEY_A), "the first keyboard typed on is the main one")
	check(KeyboardBridge.present().is_empty(), "...and it's still plain Keyboard, not a new device")
	state.call(0)
	state.call(1, [0x39])  # Space
	await settle.call()
	check(InputHub.all_devices().has(rii) and InputHub.device_name(rii) == "Rii Keyboard" and Bindings.is_keyboard(rii),
		"another keyboard shows up as its own device the moment it's typed on (%s)" % InputHub.device_name(rii))
	check(int(InputHub.read(rii).z) & InputFrame.JUMP != 0 and int(InputHub.read(main).z) & InputFrame.JUMP == 0,
		"Space on it jumps for that keyboard only: the main keyboard doesn't hear it")
	state.call(1, [KeyboardBridge.E0 | 0x48])  # Up arrow
	await settle.call()
	check(KeyboardBridge.key_held(rii, KEY_UP) and not KeyboardBridge.key_held(rii, KEY_SPACE), "a key with the E0 prefix is the right key, and the last packet is the whole state")
	state.call(1)
	state.call(0, [0x39])
	await settle.call()
	check(int(InputHub.read(main).z) & InputFrame.JUMP != 0 and int(InputHub.read(rii).z) & InputFrame.JUMP == 0, "...and the main keyboard's Space stays its own")
	state.call(0)
	Bindings.clear_all()
	Bindings.set_binds(rii, "jump", [KEY_B])
	check(Bindings.profile(rii) == "kb_box-rii" and Bindings.get_binds(main, "jump") == Bindings.DEFAULT_KB_A.jump, "each keyboard has its own binds, kept under its own id")
	state.call(1, [0x30])  # B
	await settle.call()
	check(int(InputHub.read(rii).z) & InputFrame.JUMP != 0, "...and they work")
	Bindings.clear_all()
	state.call(1)
	var left := 1 << MOUSE_BUTTON_LEFT
	state.call(2, [], left)
	await settle.call()
	check(KeyboardBridge.mouse_held(main, MOUSE_BUTTON_LEFT) and not KeyboardBridge.mouse_held(rii, MOUSE_BUTTON_LEFT), "a mouse on its own belongs to the main keyboard")
	state.call(2)
	state.call(1, [], left)
	await settle.call()
	check(KeyboardBridge.mouse_held(rii, MOUSE_BUTTON_LEFT) and not KeyboardBridge.mouse_held(main, MOUSE_BUTTON_LEFT), "a touchpad in the keyboard's own box is that keyboard's")
	state.call(1)
	await settle.call()
	# the Controls page: a key from that keyboard binds, and a click from another mouse links that mouse
	var page := RebindPage.new(rii)
	page.waiting = "grab"
	page._t = RebindPage.WAIT - RebindPage.ARM - 0.1
	page._process(0.0)  # (what's already down doesn't count)
	state.call(0, [0x21])  # F on the main keyboard: not this page's
	await settle.call()
	page._process(0.0)
	check(page.waiting == "grab", "the Controls page of a separate keyboard ignores the other keyboards")
	state.call(0)
	state.call(1, [0x24])  # J
	await settle.call()
	page._process(0.0)
	check(page.waiting == "" and Bindings.get_binds(rii, "grab").has(KEY_J), "...and takes its own key")
	state.call(1)
	await settle.call()
	page.waiting = "pound"
	page._t = RebindPage.WAIT - RebindPage.ARM - 0.1
	page._cool = 0.0
	page._process(0.0)
	page._process(0.0)
	state.call(2, [], left)
	await settle.call()
	page._process(0.0)
	check(Bindings.get_binds(rii, "pound").has(Bindings.MOUSE + MOUSE_BUTTON_LEFT), "a click from a spare mouse binds...")
	check(KeyboardBridge.mouse_held(rii, MOUSE_BUTTON_LEFT) and not KeyboardBridge.mouse_held(main, MOUSE_BUTTON_LEFT), "...and that mouse is this keyboard's from then on")
	Bindings.reset(rii)
	check(KeyboardBridge.mouse_held(main, MOUSE_BUTTON_LEFT), "Reset to defaults gives it back")
	page.free()
	Bindings.clear_all()
	state.call(2)
	await settle.call()
	# the lobby: its jump joins like a new pad
	var lb = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	await settle.call()
	state.call(1, [0x39])
	await get_tree().physics_frame
	await get_tree().physics_frame
	await settle.call()
	check(Net.slot_of(Net.my_peer(), rii) >= 0 and Net.slot_of(Net.my_peer(), main) < 0, "pressing jump on it joins the lobby as a new player, and only as that")
	state.call(1)
	await settle.call()
	Net.lobby_input(rii, Net.BACK)
	lb.queue_free()
	await settle.call()
	Session.settings[KeyboardBridge.SETTING] = false
	check(KeyboardBridge.present().is_empty() and not KeyboardBridge.key_held(rii, KEY_SPACE), "with the setting off there's only the one keyboard")
	Session.settings = kept
	KeyboardBridge.reset()
	await settle.call()


## Wii Remotes: packets from the helper become emulated pads.
func _wiimote() -> void:
	print("== Wii Remote")
	check(WiimoteBridge.is_raw_remote("Nintendo RVL-CNT-01", {}) and WiimoteBridge.is_raw_remote("", {vendor_id = str(0x057e), product_id = str(0x0306)})
		and not WiimoteBridge.is_raw_remote("Xbox Series Controller", {vendor_id = str(0x045e), product_id = str(0x0b13)})
		and not WiimoteBridge.is_raw_remote("Joy-Con (L)", {vendor_id = str(0x057e), product_id = str(0x2006)}),
		"the dead pad Windows shows for a Wii Remote is told apart from real pads")
	if not WiimoteBridge.listening():  # the game's open here (it has the port): a port of our own
		WiimoteBridge.test_port = 48100 + randi() % 800
		WiimoteBridge._tried = false
	if not WiimoteBridge.listening():
		print("  (the port's in use here: skipped)")
		return
	var sender := PacketPeerUDP.new()
	sender.set_dest_address("127.0.0.1", WiimoteBridge.port())
	var send := func(ext: int, buttons: int, sx := 128, sy := 128, nbtn := 0) -> void:
		var p := PackedByteArray([0x57, 0x4D, 0x31, 0, ext, buttons & 0xFF, buttons >> 8, sx, sy, nbtn, 0, 0, 0, 0, 0, 0, 100, 0, 0, 0])
		sender.put_packet(p)
	send.call(1, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var dev := WiimoteBridge.BASE
	check(InputHub.all_devices().has(dev) and InputHub.device_name(dev).contains("Nunchuk"), "a Wii Remote with a Nunchuk shows up as a controller (%s)" % InputHub.device_name(dev))
	var idle := InputHub.read(dev)
	check(idle.z == 0.0 and absf(idle.x) < 0.01, "...and does nothing while untouched")
	send.call(1, WiimoteBridge.A_BTN, 255, 128, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	var jump := InputHub.read(dev)
	check(int(jump.z) & InputFrame.JUMP != 0 and jump.x > 0.9, "A jumps and the stick moves (%s)" % str(jump))
	send.call(1, WiimoteBridge.B_BTN | WiimoteBridge.ONE, 128, 240, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	var mix := InputHub.read(dev)
	check(int(mix.z) & InputFrame.POUND != 0 and int(mix.z) & InputFrame.DOWN != 0 and int(mix.z) & InputFrame.CROUCH == 0 and int(mix.z) & InputFrame.SPIN != 0
		and int(mix.z) & InputFrame.RUN != 0 and int(mix.z) & InputFrame.GRAB == 0 and mix.y < -0.9,
		"B pounds and ducks (no roll), 1 spins, C runs, stick up goes up (%s)" % str(mix))
	send.call(1, WiimoteBridge.DOWN, 128, 128, 2)
	await get_tree().process_frame
	await get_tree().process_frame
	var low := InputHub.read(dev)
	check(int(low.z) & InputFrame.GRAB != 0 and int(low.z) & InputFrame.CROUCH != 0 and int(low.z) & InputFrame.POUND == 0,
		"the D-pad down grabs, Z crouches, neither pounds")
	InputHub.in_play = false
	check(InputHub.read(dev).y > 0.9, "in menus the D-pad still moves")
	InputHub.in_play = true
	var low_play := InputHub.read(dev)
	InputHub.in_play = false
	check(int(low_play.z) & InputFrame.GRAB != 0 and low_play.y < 0.1, "in play a D-pad direction that grabs doesn't also walk")
	InputHub.in_play = true
	InputHub.menu_devices = {dev: true}
	check(InputHub.read(dev).y > 0.9, "a small pop-up menu steers with the D-pad while the game plays on")
	InputHub.menu_devices = {}
	send.call(1, WiimoteBridge.B_BTN)
	await get_tree().process_frame
	await get_tree().process_frame
	check(int(InputHub.read(dev).z) & InputFrame.BACK == 0 and int(InputHub.read(dev).z) & InputFrame.POUND != 0, "in play B pounds and isn't Back")
	InputHub.menu_devices = {dev: true}
	check(int(InputHub.read(dev).z) & InputFrame.BACK != 0, "...in a pop-up menu it's Back")
	InputHub.menu_devices = {}
	InputHub.in_play = false
	check(int(InputHub.read(dev).z) & InputFrame.BACK != 0, "...and in any other menu")
	var rt := Bindings.AXIS + JOY_AXIS_TRIGGER_RIGHT
	check(Bindings.get_binds(0, "duck") == [rt] and Bindings.get_binds(0, "pound") == [rt] and Bindings.get_binds(0, "crouch") == [Bindings.AXIS + JOY_AXIS_TRIGGER_LEFT],
		"on a pad RT pounds and ducks with no roll, like a Wii Remote's B, and LT still rolls")
	send.call(1, WiimoteBridge.DOWN, 128, 128, 2)
	await get_tree().process_frame
	await get_tree().process_frame
	check(Bindings.bind_name(dev, JOY_BUTTON_LEFT_SHOULDER) == "C" and Bindings.get_binds(dev, "jump") == [JOY_BUTTON_A],
		"the Controls page calls them by their Wii names")
	send.call(0, WiimoteBridge.TWO | WiimoteBridge.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	var side := InputHub.read(dev)
	check(int(side.z) & InputFrame.JUMP != 0 and side.x < -0.9 and InputHub.device_name(dev).contains("sideways"),
		"with no Nunchuk, held sideways: 2 jumps, and the D-pad's top is left (%s)" % str(side))
	# tilt look: the accelerometer is the right stick (twist to turn, tip to look up and down)
	var tilt := func(ext: int, deg_roll: float, deg_pitch: float) -> Vector2:
		var g := Vector3(sin(deg_to_rad(deg_roll)), sin(deg_to_rad(deg_pitch)), cos(deg_to_rad(deg_roll)) * cos(deg_to_rad(deg_pitch)))
		var a := Vector3i((Vector3(128, 128, 128) + g * WiimoteBridge.ACCEL_G).round())
		for k in 30:  # (it's smoothed over reports)
			sender.put_packet(PackedByteArray([0x57, 0x4D, 0x31, 0, ext, 0, 0, 128, 128, 0, a.x, a.y, a.z, 0, 0, 0, 100, 0, 0, 0]))
		await get_tree().process_frame
		await get_tree().process_frame
		return InputHub.raw_stick(dev, true)
	var was_tilt: Variant = Session.settings.get("wii_tilt", true)
	Session.settings["wii_tilt"] = true
	var level: Vector2 = await tilt.call(1, 0.0, 6.0)
	check(level.length() < 0.01, "Wii tilt look: held about level, the camera stays put (%s)" % str(level))
	var twist: Vector2 = await tilt.call(1, 40.0, 0.0)
	check(twist.x > 0.8 and absf(twist.y) < 0.1, "...twisted right it turns right (%s)" % str(twist))
	var nose: Vector2 = await tilt.call(1, 0.0, 35.0)
	check(nose.y < -0.5 and absf(nose.x) < 0.1, "...nose up it looks up (%s)" % str(nose))
	var wheel: Vector2 = await tilt.call(0, 0.0, -40.0)
	check(wheel.x < -0.8 and wheel.y == 0.0, "...held sideways, steering it turns (%s)" % str(wheel))
	Session.settings["wii_tilt"] = false
	var off: Vector2 = await tilt.call(1, 40.0, 30.0)
	check(off == Vector2.ZERO, "...and the setting turns it off")
	Session.settings["wii_tilt"] = was_tilt
	# the lobby's Pair button opens its panel (and in a test never starts the tool)
	var lb = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	await get_tree().process_frame
	lb._toggle_wii_pair()
	await get_tree().process_frame
	var pair_panel: Control = lb.get_node_or_null("WiiPairPanel")
	check(pair_panel != null and pair_panel.find_child("PairOutput", true, false) != null and lb._wii_pid <= 0, "the lobby's Pair Wii Remote panel opens")
	lb._toggle_wii_pair()
	await get_tree().process_frame
	check(lb.get_node_or_null("WiiPairPanel") == null, "...and closes")
	lb.queue_free()
	send.call(0, WiimoteBridge.B_BTN)
	await get_tree().process_frame
	await get_tree().process_frame
	check(int(InputHub.read(dev).z) & InputFrame.GRAB != 0, "sideways, B grabs")
	var gone := PackedByteArray([0x57, 0x4D, 0x31, 0, 255, 0, 0, 128, 128, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	sender.put_packet(gone)
	await get_tree().process_frame
	await get_tree().process_frame
	check(not InputHub.all_devices().has(dev), "and it goes when the remote does")
	sender.close()


## One button that is both crouch and pound (a Wii Remote's B): in the air it pounds, on the ground it crouches.
func _both_buttons() -> void:
	print("== a button that crouches and pounds")
	await boot(1)
	await ticks(20)
	check(p(0).grounded, "standing on the ground")
	press(0, InputFrame.DOWN | InputFrame.POUND)
	await ticks(3)
	check(p(0).pound == Player.Pound.NONE and not p(0).air_roll, "on the ground it does no pound (it crouches)")
	press(0, 0)
	await ticks(5)
	p(0).position.y -= 260.0
	p(0).grounded = false
	await ticks(1)
	press(0, InputFrame.DOWN | InputFrame.POUND)
	await ticks(3)
	check(p(0).pound != Player.Pound.NONE and not p(0).air_roll, "in the air it pounds and doesn't air roll")
	press(0, 0)
	await ticks(150)
	p(0).position.y -= 260.0
	p(0).grounded = false
	await ticks(1)
	press(0, InputFrame.CROUCH)  # Z: crouch alone
	await ticks(3)
	check(p(0).air_roll and p(0).pound == Player.Pound.NONE, "crouch on its own in the air is still the air roll")
	press(0, 0)
	await ticks(60)


## Holding Storage in a level's little inventory opens the world map's full one over the level.
func _full_inventory() -> void:
	print("== full inventory in a level")
	await boot(1)
	await ticks(10)
	check(world.mini_has_full_inventory(), "a level has a full inventory to hold for")
	world.mini_full(0, "inv")
	await ticks(3)
	check(world._inv_menu != null and world._inv_view != null and is_instance_valid(world._inv_view) and world.state == World.State.PAUSED,
		"the ring filling opens the full inventory over the paused level")
	press(0, InputFrame.BACK)
	await ticks(3)
	press(0, 0)
	await ticks(3)
	check(world._inv_menu == null and world.state == World.State.PLAYING, "Back closes it and the level goes on")


## Grab works levers and timer switches (a power-up like the Blaster takes over the spin).
func _grab_switches() -> void:
	print("== grab works switches")
	await boot(1)
	await ticks(20)
	var at := p(0).position
	var lever: Entity = world.spawn("lever", at + Vector2(30, 0), {"channel": 9})
	var timer: Entity = world.spawn("pswitch", at + Vector2(-30, 10), {"channel": 10, "time": 3})
	await ticks(2)
	p(0).powers.append("blaster")
	press(0, InputFrame.GRAB)
	await ticks(2)
	press(0, 0)
	await ticks(2)
	check(lever.get("on") == true and float(timer.get("on_t")) > 0.0, "Grab flips a lever and presses a timer switch, Blaster or not")
	p(0).powers.erase("blaster")


## With bots, the camera follows the person: a bot off on its own never pulls it away (it gets a lens).
func _bot_camera() -> void:
	print("== the camera and bots")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	put(0, 10)
	put(1, 10 + 40)
	await ticks(3)
	var framed: Array = world._tracked_players()
	check(framed.size() == 1 and framed[0] == p(0), "the camera frames the person, not the bot far off")
	world._devices[1] = 101


## Far from the group: the camera keeps framing the rest, the straggler gets a lens and three
## seconds, then they're out and come back in a bubble they can fly like a plane.
func _offscreen_lens() -> void:
	print("== off-screen lens")
	await boot(3)
	world.lives_on = true
	for q in world.players:
		q.use_lives = true
		q.lives = 5
	put(0, 10)
	put(1, 12)
	put(2, 10 + 70)  # far down the level
	await ticks(3)
	var group := StageCamera.main_group(world.alive_players(), world.camera.view)
	check(group.size() == 2 and not group.has(p(2)), "the camera frames the two together, not the one far off")
	await ticks(60)
	check(p(2).offscreen_t == 0.0 and not p(2).dead and world.get_node_or_null("OffscreenLens") != null,
		"the Offscreen Kill Tick rule off (as it starts): the far one just shows in a lens, no countdown")
	var middle: Vector2 = world.camera.position
	check(p(2).position.distance_to(middle) > Sfx.FAR_2D and Sfx.heard_at_2d(p(2).position, middle).distance_to(middle) < Sfx.NEAR_2D + 1.0
		and Sfx.heard_at_2d(p(2).position + Vector2(900, 0), middle) == p(2).position + Vector2(900, 0),
		"...and they still hear their own steps (%.0f px off, heard from %.0f)" % [p(2).position.distance_to(middle), Sfx.heard_at_2d(p(2).position, middle).distance_to(middle)])
	Session.settings["offscreen_ko"] = true
	await ticks(60)
	check(p(2).offscreen_t > 0.5 and not p(2).dead, "the rule on: the far one's countdown runs (%.2f s)" % p(2).offscreen_t)
	await ticks(int((World.OFFSCREEN_GRACE + World.OFFSCREEN_KO) * 60.0))
	Session.settings["offscreen_ko"] = false
	check(p(2).dead or p(2).bubble, "after %d s off on their own, they're out" % int(World.OFFSCREEN_GRACE + World.OFFSCREEN_KO))
	var waited := 0
	while not p(2).bubble and waited < 400:
		await ticks(5)
		waited += 5
	check(p(2).bubble and world._view_rect().has_point(p(2).position), "...and come back on screen in a bubble")
	# flying the bubble: push right and it speeds up that way, let go and it glides on
	p(2).velocity = Vector2.ZERO
	press(2, 0)
	var way := signf(world._view_rect().get_center().x - p(2).position.x)  # toward the middle (it came back at an edge)
	cur[2] = Vector3(way, 0, 0)
	await ticks(40)
	var flying := p(2).velocity.x * way
	cur[2] = Vector3.ZERO
	await ticks(20)
	check(flying > 150.0 and p(2).velocity.x * way > flying * 0.4, "a bubble flies where you push and glides on after (%.0f, then %.0f)" % [flying, p(2).velocity.x])


## The level's decor you can play with: lift and throw a rock, spin a stump to bits, bounce on a mushroom.
func _props() -> void:
	print("== props")
	await boot(1)
	var props := world.entities.filter(func(e: Entity) -> bool: return e.type == "prop")
	check(props.size() > 5, "the level's decor is playable (%d props)" % props.size())
	var find := func(k: String) -> Entity:
		for e in props:
			if e.alive and e.kind == k:
				return e
		return null
	var rock: Entity = find.call("carry")
	if rock != null:
		p(0).place(rock.position + Vector2(-30, 0), false)
		await ticks(4)
		press(0, InputFrame.GRAB)
		await ticks(2)
		press(0, 0)
		await ticks(4)
		check(p(0).held_prop == rock and rock.state == 1, "Grab next to a rock lifts it over your head")
		await ticks(30)  # (the pickup played out)
		press(0, InputFrame.JUMP)
		await ticks(4)
		var up := str(p(0).sprite.animation)
		press(0, 0)
		var down := ""
		for i in 80:
			await ticks(1)
			if p(0).velocity.y > 60.0 and not p(0).grounded:
				down = str(p(0).sprite.animation)
				break
		check(up == "carry_jump" and down == "carry_fall",
			"jumping with it overhead, the legs jump and then pedal on the way down (%s, %s)" % [up, down])
		for i in 80:
			await ticks(1)
			if p(0).grounded:
				break
		await ticks(20)
		press(0, InputFrame.GRAB)
		await ticks(2)
		press(0, 0)
		await ticks(90)
		check(p(0).held_prop == null and rock.alive and rock.state == 0 and absf(rock.position.x - p(0).position.x) > 60.0,
			"Grab again throws it, and it lands to be lifted again")
	var stump: Entity = find.call("break")
	if stump != null:
		p(0).place(stump.position + Vector2(-34, 0), false)
		await ticks(4)
		press(0, InputFrame.SPIN)
		await ticks(3)
		press(0, 0)
		await ticks(6)
		check(not is_instance_valid(stump) or not stump.alive, "a spin smashes a stump")
	var shroom: Entity = find.call("bounce")
	if shroom != null:
		p(0).place(shroom.position + Vector2(0, -200), false)
		p(0).grounded = false
		p(0).coyote_t = 0.0
		p(0).jumps_used = 9  # (no jump of their own: only the mushroom sends them up)
		press(0, InputFrame.JUMP)
		var top := 0.0
		for i in 60:
			await ticks(1)
			top = minf(top, p(0).velocity.y)
		press(0, 0)
		check(top < -1000.0, "landing on a mushroom holding Jump bounces you up (%.0f)" % top)
		var spot := shroom.position
		await boot(2)  # (and with someone on your head)
		await ticks(4)
		p(0).place(spot + Vector2(0, -200), false)
		p(0).grounded = false
		p(0).coyote_t = 0.0
		p(0).jumps_used = 9  # (no jump of their own: only the mushroom sends them up)
		Stacking.attach(p(1), p(0), 0.0)
		press(0, InputFrame.JUMP)
		top = 0.0
		for i in 60:
			await ticks(1)
			top = minf(top, p(0).velocity.y)
		press(0, 0)
		check(top < -1000.0 and p(1).carrier == p(0), "...and so does a stack (%.0f)" % top)


## The emote wheel's dances on the 2D sprites, and what's worn staying on the body at speed.
func _emotes_and_shoes() -> void:
	print("== emotes and worn power-ups on the 2D figure")
	await boot(1)
	await ticks(100)
	for d: String in WheelInput.DANCES:
		if not d.begins_with("dance_"):
			continue
		var began := p(0).start_dance(d)
		var seen := {}
		for i in 130:
			await ticks(1)
			if p(0).sprite.animation == StringName(d):
				seen[p(0).sprite.frame] = true
		check(began and seen.size() == 12 and p(0).fx.scale.is_equal_approx(Vector2.ONE),
			"%s plays its own dance in 2D, all of it (%d frames)" % [d, seen.size()])
		p(0).dance = ""
		await ticks(5)
	var sheet: Dictionary = Art.atlas().get("chars2d", {}).get("anims", {})
	var matching := true
	for a: String in sheet:
		matching = matching and RigModel.level_data().anims.has(a) and int(RigModel.level_data().anims[a][1]) == int(sheet[a][1])
	check(matching, "every 2D animation has its own poses, frame for frame")
	var looks: PowerLooks.Looks2D = p(0).fx.get_node("PowerLooks")
	for kind: String in ["speed", "jump"]:
		p(0).powers.clear()
		p(0).give(kind)
		await put(0, 4)
		press(0, InputFrame.RUN, 1.0)
		var worst := 0.0
		var ran := {}
		for i in 60:
			await get_tree().process_frame
			var sp := p(0).sprite
			ran["%s%d" % [sp.animation, sp.frame]] = true
			var b := CostumeExtras2D.bones()
			var f: Array = b.frames[int(b.anims[String(sp.animation)][0]) + sp.frame]
			for foot in 2:
				var o := (16 + foot * 6) * 3
				var mid := Vector2((float(f[o]) + float(f[o + 3])) * 0.5 * (-1.0 if sp.flip_h else 1.0), -(float(f[o + 1]) + float(f[o + 4])) * 0.5)
				var want := sp.position + (mid + Vector2(0, 48)).rotated(sp.rotation)
				worst = maxf(worst, looks._sprites[foot].position.distance_to(want))
		press(0, 0)
		check(ran.size() > 6 and worst < 1.6, "%s: the shoes stay on the feet at a run (at most %.2f px off, %d frames)" % [kind, worst, ran.size()])
	check(not p(0).fx.is_physics_interpolated() and p(0).is_physics_interpolated(), "...placed with the body, not trailing it between ticks")
	var rig := RigModel.new(RigModel.Context.LEVEL)
	rig.level_poses = true
	world.add_child(rig)
	var same := true
	for a: String in ["run", "carry_walk", "carry_jump", "idle"]:
		rig.pose(a, 2)
		same = same and rig._ends == RigModel.ends_of(a, 2, 0.0, 0.0, true)
	check(same, "the 3D figure in a level takes the level's own poses (carrying along too)")
	rig.queue_free()


## Idle dances and the new bot toggles.
func _dances() -> void:
	print("== idle dances")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.DANCER
	await ticks(100)
	check(p(0)._idle_t > 0.9, "standing still, the idle clock runs (%.1f)" % p(0)._idle_t)
	var danced := [false]
	for i in 110:
		await ticks(1)
		danced[0] = danced[0] or p(1).dance != "" or p(1)._idle_t > Player.DANCER_WAIT and (p(1).fx.scale != Vector2.ONE or absf(p(1).fx.rotation) > 0.001)
	check(danced[0],
		"a Dancer bot is dancing after a moment (%.1f s)" % p(1)._idle_t)
	check(p(0)._idle_t < Player.IDLE_WAIT, "...and a player isn't yet (%.1f s)" % p(0)._idle_t)
	await ticks(300)
	check(p(0)._idle_t > Player.IDLE_WAIT, "after a while a player dances too (%.1f s)" % p(0)._idle_t)
	press(0, 0, 1.0)
	await ticks(5)
	press(0, 0)
	check(p(0)._idle_t == 0.0, "moving stops it")
	Session.settings.idle_dances = false
	await ticks(30)
	check(p(1)._idle_t == 0.0, "the setting turns it off")
	Session.settings.idle_dances = true
	var grouped := 0
	for g: String in BotBrain.GROUPS:
		grouped += (BotBrain.GROUPS[g] as Array).size()
		check(BotsPanel.TABS.has(g), "the %s toggles have a tab" % g)
	var told := func(t: Array) -> bool:
		return BotBrain.TRAIT_HELP.has(int(t[0])) and BotBrain.SIGNS.has(int(t[0])) and BotBrain.GROUPS.values().any(func(g: Array) -> bool: return g.has(int(t[0])))
	check(grouped == BotBrain.TRAITS.size() and grouped >= 30 and BotBrain.TRAITS.all(told),
		"%d bot toggles (%d), each with a sign, a tab and what it does" % [grouped, BotBrain.TRAITS.size()])
	p(1).bot_traits = BotBrain.CAUTIOUS | BotBrain.DAREDEVIL | BotBrain.HELPER
	p(1).bot_skill = 4
	await put(0, 20)
	await put(1, 14)
	await ticks(180)
	check(not p(1).dead, "a Cautious Daredevil bot gets along")


## Good bots get around like good players.
func _bot_rolling() -> void:
	print("== pro bots roll")
	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.SPEEDRUNNER
	p(1).bot_skill = 9
	world.goal_x = 58.5 * 64.0
	await put(0, 4)
	await put(1, 8)
	var rolled := 0
	var top := 0.0
	var start := p(1).position.x
	for i in 150:
		await ticks(1)
		rolled += int(p(1).mode == Player.Mode.ROLL)
		top = maxf(top, absf(p(1).velocity.x))
	check(rolled > 60, "a pro keeps rolling, tapping it along (%d of 150 ticks)" % rolled)
	check(top > Tuning.ROLL_SPEED + 150.0, "...and builds speed doing it (top %.0f px/s)" % top)
	check(p(1).position.x > start + 800.0, "...covering ground (%.0f px)" % (p(1).position.x - start))

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_traits = BotBrain.SPEEDRUNNER
	p(1).bot_skill = 9
	world.goal_x = 58.5 * 64.0
	await put(0, 4)
	p(1).place(Vector2(8.5 * 64.0, FLOOR - 260.0), false)
	p(1).velocity.x = 400.0
	var curled := false
	for i in 60:
		await ticks(1)
		curled = curled or p(1).air_roll
	check(curled, "falling at speed, it curls into an air roll")

	await boot(2)
	world._devices[1] = BotBrain.DEVICE
	p(1).bot_skill = 3
	p(1).bot_traits = BotBrain.PROTECTOR
	await put(0, 40)
	await put(1, 26)
	var slow := 0
	for i in 90:
		await ticks(1)
		slow += int(p(1).mode == Player.Mode.ROLL)
	check(slow == 0, "a rookie just runs")
	await ticks(5)


## Two bots landing on each other don't stay that way.
func _bot_pile() -> void:
	print("== bots don't get stuck on each other")
	await boot(3)
	world._devices[1] = BotBrain.DEVICE
	world._devices[2] = BotBrain.DEVICE + 1
	await put(0, 30)
	await put(1, 27)
	await put(2, 27)
	await ticks(4)
	Stacking.attach(p(2), p(1), 0.0)
	await until(func() -> bool: return p(2).carrier == null, 60)
	check(p(2).carrier == null, "a bot on another bot hops off")
	press(0, RUN, 1.0); await ticks(60); press(0, 0)
	await ticks(60)
	check(p(0).position.distance_to(p(1).position) < 400.0 and p(0).position.distance_to(p(2).position) < 400.0, "...and they both carry on after you")
	await put(0, 30)
	await put(1, 34)
	await put(2, 34)
	await ticks(4)
	press(0, GRAB)
	Stacking.attach(p(2), p(1), 0.0)
	await until(func() -> bool: return p(2).carrier == p(0), 120)
	check(p(2).carrier == p(0), "hold Grab, hands up: a bot carrying someone throws them to you, and you catch them")
	press(0, 0)
	await ticks(30)


## Rolling head-on into a solid wall bonks you like a medium enemy.
func _roll_wall() -> void:
	print("== rolling into a wall")
	await boot(1)
	_wall(12)
	await put(0, 9)
	press(0, RUN, 1.0); await ticks(25)
	press(0, RUN | CROUCH, 1.0)
	await until(func() -> bool: return p(0).bonk_t > 0.0, 90)
	check(p(0).bonk_t > 0.0 and p(0).mode != Player.Mode.ROLL and p(0).velocity.x <= 0.0,
		"rolling into a wall bonks you: the roll stops and you're knocked back")
	press(0, 0); await ticks(80)
	check(p(0).bonk_t == 0.0 and p(0).mode == Player.Mode.NORMAL, "...then you get up")


## The carrier of a stack can roll it along; the rider stays on top.
func _carry_roll() -> void:
	print("== rolling while carrying")
	await boot(2)
	await put(0, 4)
	await put(1, 4)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(4)
	check(p(1).carrier == p(0), "a friend on your head")
	press(0, RUN, 1.0); await ticks(45)
	press(0, RUN | CROUCH, 1.0); await ticks(3)
	check(p(0).mode == Player.Mode.ROLL and p(1).carrier == p(0) and p(1).mode == Player.Mode.NORMAL,
		"the carrier rolls with them on top (the rider doesn't roll)")
	press(0, CROUCH, 1.0); await ticks(1)
	press(0, 0, 1.0); await ticks(1)
	press(0, CROUCH, 1.0); await ticks(1)
	check(p(0).mode == Player.Mode.ROLL and p(1).carrier == p(0), "...and can keep it going")
	press(0, 0); await ticks(80)
	check(p(1).carrier == p(0) and p(0).mode == Player.Mode.NORMAL, "the rider is still up there when the roll ends")
	_wall(12)
	await put(0, 9)
	await put(1, 9)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(4)
	press(0, RUN, 1.0); await ticks(25)
	press(0, RUN | CROUCH, 1.0)
	await until(func() -> bool: return p(0).bonk_t > 0.0, 90)
	check(p(0).bonk_t > 0.0 and p(1).carrier == null and p(0).carried == null,
		"the carrier rolling into a stun: the stack falls apart")
	press(0, 0); await until(func() -> bool: return p(1).grounded, 120)
	check(p(1).grounded and not p(1).dead and p(1).bonk_t > 0.0 and p(1).sprite.animation == &"stunned",
		"...and the rider lands on their own, stunned too for a moment")
	await ticks(60)

	await boot(2)
	await put(0, 32)
	await put(1, 34)
	await _ride(0, "yak", 32)
	await ticks(10)
	p(1).place(p(0).position + Vector2(0, -260), false)
	await until(func() -> bool: return p(1).carrier != null, 60)
	check(p(0).mount == "yak" and p(1).carrier == p(0), "you can land on (and stack on) a friend riding a mount")
	press(0, 0, 1.0); await ticks(30)
	check(p(1).carrier == p(0), "...and ride along as they go")
	press(0, 0); await ticks(10)
	await boot(2)
	await put(0, 32)
	await put(1, 34)
	await _ride(0, "saucer", 32)
	await ticks(10)
	p(1).place(p(0).position + Vector2(0, -260), false)
	await until(func() -> bool: return p(1).carrier != null, 60)
	check(p(0).mount == "saucer" and p(1).carrier == p(0), "...the UFO too (let go of Jump to land on them)")
	await ticks(10)


## Jump just after a ground pound lands: a big spring up, the air jump still to come.
func _pound_jump() -> void:
	print("== ground pound jump")
	await boot(1)
	await put(0, 30)
	press(0, J); await ticks(14)
	press(0, DOWN); await ticks(2); press(0, 0)
	await until(func() -> bool: return p(0).grounded, 90)
	press(0, J); await ticks(1)
	check(p(0).velocity.y < Tuning.JUMP_VELOCITY - 200.0, "a jump off a pound's landing springs higher (vy %.0f)" % p(0).velocity.y)
	var top := p(0).position.y
	for i in 40:
		await ticks(1)
		top = minf(top, p(0).position.y)
	check(FLOOR - top > 330.0, "...about %d px up" % int(FLOOR - top))
	press(0, 0); await ticks(1)
	press(0, J); await ticks(1)
	check(p(0).velocity.y < -800.0, "...and you can still double jump after it")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 150)
	await ticks(30)
	press(0, J); await ticks(2); press(0, 0); await ticks(12)
	press(0, DOWN); await ticks(4)
	press(0, J)  # pressed early in the drop, held all the way down
	await until(func() -> bool: return p(0).velocity.y < Tuning.JUMP_VELOCITY - 200.0 or p(0).grounded and p(0).pound_land_t <= 0.0, 90)
	check(p(0).velocity.y < Tuning.JUMP_VELOCITY - 200.0, "Jump pressed during the pound and held: the landing springs you up at once")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 150)
	await ticks(30)
	press(0, J); await ticks(2); press(0, 0)
	var y0 := p(0).velocity.y
	check(y0 > Tuning.JUMP_VELOCITY - 50.0, "a plain jump later is a normal one")
	await until(func() -> bool: return p(0).grounded, 120)


func _one_way() -> void:
	print("== one-way platforms")
	await boot(1)
	await put(0, 23, LEDGE)
	check(p(0).grounded and absf(p(0).position.y - LEDGE) < 2.0, "standing on a one-way ledge")
	press(0, CROUCH); await ticks(3)
	press(0, CROUCH | J); await ticks(1)
	check(p(0).velocity.y >= 0.0, "crouch + jump on a one-way doesn't jump...")
	press(0, 0); await ticks(20)
	check(p(0).position.y > LEDGE + 60.0, "...it drops you through")
	await until(func() -> bool: return p(0).grounded, 60)
	press(0, J); await ticks(30); press(0, 0)
	await until(func() -> bool: return p(0).grounded, 90)
	check(absf(p(0).position.y - LEDGE) < 2.0, "jumping up through it lands you on top")
	await put(0, 23, LEDGE)
	press(0, DOWN); await ticks(3)
	press(0, DOWN | J); await ticks(1); press(0, 0); await ticks(20)
	check(p(0).position.y > LEDGE + 60.0, "stick down + jump drops through too")
	await put(0, 4)
	press(0, CROUCH); await ticks(3)
	press(0, CROUCH | J); await ticks(1)
	check(p(0).velocity.y < -800.0 and p(0).mode == Player.Mode.NORMAL, "crouch + jump on solid ground is a normal jump")
	press(0, 0); await ticks(60)


func _combos() -> void:
	print("== combos")
	await boot(2)
	await put(1, 10)
	await put(0, 10, FLOOR - 220.0)
	await until(func() -> bool: return p(0).carrier != null or p(0).grounded, 60)
	check(p(0).carrier == p(1), "falling onto a head rides it")
	press(0, J); await ticks(1)
	check(p(0).carrier == null and absf(p(0).velocity.y - Tuning.RIDE_JUMP) < 40.0, "jumping off a friend's head is a big jump")
	await ticks(12); press(0, 0); await ticks(2)
	press(0, J); await ticks(1)
	check(p(0).jumps_used == 2 and p(0).velocity.y < -800.0, "...with the double jump still to come")
	press(0, 0); await until(func() -> bool: return p(0).grounded or p(0).carrier != null, 150)

	await put(1, 10)
	await put(0, 10, FLOOR - 220.0)
	await until(func() -> bool: return p(0).carrier != null, 60)
	await ticks(5)
	press(0, SPIN); await ticks(1); press(0, 0)
	await until(func() -> bool: return p(0).carrier == null, StackSync.WINDOW + 2)  # (it waits for the bottom's own spin)
	check(p(0).carrier == null and absf(p(0).velocity.x) > 100.0 and p(0).velocity.y < 0.0, "spin dismounts sideways")
	await until(func() -> bool: return p(0).grounded, 90)

	await put(1, 10)
	await put(0, 10, FLOOR - 220.0)
	p(0).jumps_used = 2  # holding jump must not air-jump on the way down
	press(0, J)
	await until(func() -> bool: return p(0).velocity.y < -900.0, 60)
	check(p(0).carrier == null and p(0).velocity.y < -900.0, "holding jump as you land on a head bounces off it")
	var head := p(1).top_y() - Tuning.FEET_Y
	var top := p(0).position.y
	for i in 60:
		await ticks(1)
		top = minf(top, p(0).position.y)
	press(0, 0)
	check(head - top > 210.0, "the head bounce beats a full jump (%.0f px above the head)" % (head - top))
	await until(func() -> bool: return p(0).grounded or p(0).carrier != null, 90)

	await put(1, 10)
	await put(0, 10)
	p(1).position.x = p(0).position.x + 40.0
	await ticks(2)
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(10)
	check(p(1).carrier == p(0), "grab picks up a friend")
	press(0, CROUCH); await ticks(3)
	check(p(0).mode == Player.Mode.NORMAL, "you can't crouch with someone on your head")
	press(0, 0)
	p(0).facing = 1
	press(0, GRAB); await ticks(1); press(0, 0)
	await ticks(6)
	press(1, J); await ticks(1); press(1, 0)
	check(not p(1).thrown and p(1).velocity.y < -800.0, "a thrown friend can jump out of the throw")
	await until(func() -> bool: return p(1).grounded, 120)

	p(0).input.held = J
	p(0).stomp_bounce()
	var high := p(0).velocity.y
	p(0).input.held = 0
	p(0).stomp_bounce()
	check(high < p(0).velocity.y - 100.0, "holding jump on a stomp bounces higher (%.0f vs %.0f)" % [high, p(0).velocity.y])


func _triple_jump() -> void:
	print("== triple jump")
	await boot(1)
	await put(0, 30)
	press(0, RUN, 1.0); await ticks(40)
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).jump_chain == 1 and p(0).velocity.y < Tuning.JUMP_VELOCITY + 40.0, "first jump of the chain is a normal jump")
	await ticks(14); press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 120)
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).jump_chain == 2 and p(0).velocity.y < Tuning.CHAIN_JUMP_2 + 40.0, "jump again right as you land: higher second jump")
	await ticks(16); press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 120)
	var ground := p(0).position.y
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).jump_chain == 3 and p(0).velocity.y < Tuning.CHAIN_JUMP_3 + 40.0 and p(0).flip_t > 0.0,
		"and a third: the cartwheel")
	check(absf(p(0).velocity.x) > Tuning.RUN_SPEED * 1.1, "the cartwheel gains speed (%.0f px/s)" % absf(p(0).velocity.x))
	var top := p(0).position.y
	for i in 40:  # hold jump to the top (letting go early cuts it, as it should)
		await ticks(1)
		top = minf(top, p(0).position.y)
		if p(0).velocity.y >= 0.0:
			break
	press(0, RUN, 1.0); await ticks(2)
	var vy := p(0).velocity.y
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).velocity.y > vy, "no air jump after the cartwheel")
	press(0, RUN, 1.0)
	for i in 60:
		if p(0).grounded:
			break
		await ticks(1)
		top = minf(top, p(0).position.y)
	check(ground - top > 300.0, "the cartwheel is the highest jump (%.0f px)" % (ground - top))
	check(p(0).flip_t == 0.0 and p(0).jump_chain == 0, "landing ends it")
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).jump_chain == 1 and p(0).velocity.y > Tuning.CHAIN_JUMP_2 + 40.0, "the next jump starts a new chain")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)

	await put(0, 40)
	press(0, RUN, 1.0); await ticks(30)
	press(0, RUN | J, 1.0); await ticks(14); press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 120)
	await ticks(20)
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).jump_chain == 1, "too slow after landing: back to a normal jump")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)

	await put(0, 40)
	press(0, J); await ticks(14); press(0, 0)
	await until(func() -> bool: return p(0).grounded, 120)
	press(0, J); await ticks(1)
	check(p(0).jump_chain == 1, "standing still doesn't chain")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)

	await put(0, 40)
	press(0, RUN, 1.0); await ticks(30)
	press(0, RUN | J, 1.0); await ticks(10); press(0, RUN, 1.0); await ticks(2)
	press(0, RUN | J, 1.0); await ticks(1); press(0, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 120)
	press(0, RUN | J, 1.0); await ticks(1)
	check(p(0).jump_chain == 1, "a double jump on the way breaks the chain")
	press(0, 0); await until(func() -> bool: return p(0).grounded, 120)
