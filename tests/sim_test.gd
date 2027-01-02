extends Node

## Headless gameplay test. Drives the real World scene with scripted inputs.
## Run:  godot --headless --path . res://tests/sim_test.tscn

const J := InputFrame.JUMP
const RUN := InputFrame.RUN
const C := InputFrame.CROUCH
const GRAB := InputFrame.GRAB
const CROUCH := InputFrame.CROUCH
const SPIN := InputFrame.SPIN
const DOWN := InputFrame.DOWN
const ArenaEntity := preload("res://scripts/entities/arena.gd")

var world: World
var cur: Dictionary = {}       # slot -> Vector3(move_x, move_y, held)
var scripted := Callable()     # optional func(slot, tick) -> Vector3
var passed := 0
var failed := 0
var left_to := ""              # the scene the World tried to change to


func _ready() -> void:
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.settings["experimental"] = true  # (the Day and Night, Light and Dark update's own checks too)
	Session.skip_intros = true
	Session.unlocked = 1
	Session.settings["lives"] = false  # classic respawns; _lives_tests turns NSMBW lives on
	Session.levels_override.assign(["res://tests/levels/classic_1.json", "res://tests/levels/classic_2.json", "res://tests/levels/classic_3.json"] + ["res://tests/levels/sandbox.json", "res://tests/levels/secrets.json",
		"res://levels/minigames/coin_rush.json", "res://levels/minigames/king_of_the_hill.json", "res://levels/minigames/survival.json",
		"res://levels/roost_4.json", "res://levels/roost_2.json", "res://levels/minigames/lava.json", "res://levels/minigames/dodgeball.json",
		"res://levels/minigames/battle_meadow.json", "res://levels/minigames/potato.json", "res://levels/minigames/waves.json",
		"res://levels/minigames/laser_tag.json", "res://levels/minigames/race.json", "res://levels/minigames/rugby.json",
		"res://levels/minigames/paint_walls.json"])
	await get_tree().process_frame
	await _run()
	print("\n%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _provider(slot: int, t: int) -> Vector3:
	if scripted.is_valid():
		return scripted.call(slot, t)
	return cur.get(slot, Vector3.ZERO)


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


## Wait until `cond` holds, at most `limit` ticks.
func until(cond: Callable, limit: int) -> bool:
	for i in limit:
		if cond.call():
			return true
		await ticks(1)
	return cond.call()


func press(slot: int, buttons: int, x := 0.0) -> void:
	cur[slot] = Vector3(x, 0, buttons)


func boot(count: int, level := 0) -> void:
	if world != null:
		world.queue_free()
		await get_tree().process_frame
	get_tree().paused = false
	Session.roster.clear()
	Session.map_powers.clear()
	for i in count:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	Session.level_index = level
	cur.clear()
	scripted = Callable()
	world = load("res://scenes/world.tscn").instantiate()
	world.input_provider = _provider
	world.on_leave = func(path: String) -> void: left_to = path
	left_to = ""
	get_tree().root.add_child(world)
	await ticks(30)


func p(i: int) -> Player:
	return world.players[i]


func of_type(t: String) -> Array:
	return world.entities.filter(func(e: Entity) -> bool: return e.type == t and e.alive)


## How much stronger a jump pressed by the bottom and all its `n` riders on the same tick gets (StackSync alone).
func _kick_of(n: int) -> float:
	var all: Array = []
	for i in n + 1:
		var q := Player.new()
		q.input = InputFrame.make(0, 0.0, 0.0, J)
		if i > 0:
			q.carrier = all[i - 1]
			all[i - 1].carried = q
		all.append(q)
	StackSync.tick(all, 5000)
	all[0].velocity.y = -100.0  # (its jump, as step() would)
	StackSync.after(all)
	var k: float = all[0].velocity.y / -100.0
	for q in all:
		q.free()
	return k


func jump_height(slot: int, hold_ticks: int) -> float:
	var start := p(slot).position.y
	var top := start
	press(slot, J)
	for i in 70:
		if i == hold_ticks:
			press(slot, 0)
		await ticks(1)
		top = minf(top, p(slot).position.y)
	press(slot, 0)
	await ticks(10)
	return start - top


func _run() -> void:
	print("== volume curve")
	check(is_equal_approx(Music.slider_db(1.0), 0.0) and Music.slider_db(0.5) < -10.0 and Music.slider_db(0.1) < -38.0,
		"volume sliders follow a loudness curve (50%% = %.0f dB, 10%% = %.0f dB)" % [Music.slider_db(0.5), Music.slider_db(0.1)])
	await _section_tests()
	await _chicken_tests()
	await _hub_tests()
	await _wheel_tests()
	await _level3d_tests()
	await _boss3d_tests()
	print("== movement")
	await boot(2)
	check(p(0).grounded and p(1).grounded, "players spawn grounded")
	var full := await jump_height(0, 60)
	check(full > 185.0 and full < 215.0, "full jump height ~202px (got %.1f)" % full)
	var tap := await jump_height(0, 1)
	check(tap < full * 0.6 and tap > 40.0, "tapped jump is shorter (got %.1f)" % tap)
	press(0, J); await ticks(12); press(0, 0); await ticks(3); press(0, J); await ticks(2)
	check(p(0).jumps_used == 2 and p(0).velocity.y < 0.0, "double jump in the air")
	await boot(1)
	press(0, RUN, 1.0); await ticks(45)
	check(p(0).velocity.x > 380.0, "running reaches run speed (%.0f)" % p(0).velocity.x)
	press(0, RUN | CROUCH, 1.0); await ticks(2)
	check(p(0).mode == Player.Mode.ROLL, "run + crouch + direction = roll")
	press(0, 0); await ticks(60)
	check(p(0).mode == Player.Mode.NORMAL, "roll recovers to standing")
	press(0, CROUCH, 1.0); await ticks(3)
	check(p(0).mode == Player.Mode.CRAWL and p(0)._rect.size.y == Tuning.CROUCH_H, "crouch + direction = crawl with short hitbox")
	press(0, 0); await ticks(3)
	check(p(0).mode == Player.Mode.NORMAL and p(0)._rect.size.y == Tuning.BODY_H, "release crouch stands up")

	print("== carrying")
	await boot(3)
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(10)
	check(p(1).carrier == p(0) and p(0).carried == p(1), "grab picks up the adjacent player")
	check(p(1).position.distance_to(p(0).position + Tuning.HEAD_OFFSET) < 0.5, "carried player sits on the carrier's head")
	await boot(3)
	var solo := await jump_height(0, 60)
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(10)
	var loaded := await jump_height(0, 60)
	check(loaded / solo > 1.03, "STACKERZ: a rider makes the stack jump higher, not lower (height ratio %.2f)" % (loaded / solo))
	check(Stacking.carry_power(1) > 1.0 and Stacking.carry_power(3) > Stacking.carry_power(2)
		and Stacking.carry_power(20) == Stacking.carry_power(4), "each rider adds jump power, up to four")
	check(p(1).carrier == p(0), "rider stays on through a jump")
	p(0).facing = 1
	press(0, GRAB); await ticks(1); press(0, 0)
	check(p(1).carrier == null and p(1).thrown and p(1).velocity.x > 1000.0, "grab again throws the rider")
	await ticks(90)

	print("== stacks in sync")
	await boot(3)
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(10)
	check(p(1).carrier == p(0), "(a stack)")
	var lone := Stacking.power_factor(p(0))
	press(0, RUN, 1.0)
	press(1, 0, -1.0)
	await ticks(60)
	check(p(1).stack_sync == 0, "a rider holding the other way: no sync")
	press(1, RUN, 1.0)
	await ticks(150)
	check(p(1).stack_sync > StackSync.FULL / 2 and StackSync.aura(p(1)) > 0.2 and Stacking.power_factor(p(0)) > lone
		and p(0).speed_mult() > 1.1, "running the same way as the bottom builds the stack's sync: a glow, more speed and jump (%d)" % p(1).stack_sync)
	for q in [p(0), p(1)]:
		var own := Session.look_color(q.color)
		check(own.s < 0.15 or absf(angle_difference(StackSync.aura_color(q).h * TAU, own.h * TAU)) < 0.05, "...each one's flame in their own colour")
	check(StackSync.aura_color(p(0)) != StackSync.aura_color(p(1)), "...so two colours of fire in one stack")
	var snd := world.get_node("SyncSound") as SyncSound
	check(snd.stacks.has(0) and int(snd.stacks[0].step) > 0, "...and it catches fire and crackles, a note up as it grows")
	var sync_was := p(1).stack_sync
	press(0, RUN | J, 1.0)
	await ticks(3)
	press(1, RUN | J, 1.0)
	await ticks(2)
	check(p(1).carrier == p(0) and p(1).stack_sync >= mini(sync_was + StackSync.PULSE - 10, StackSync.FULL),
		"a rider jumping a moment after the bottom jumps with it: in sync, it stays on")
	press(0, RUN, 1.0)
	press(1, RUN, 1.0)
	await until(func() -> bool: return p(0).grounded, 120)
	await ticks(20)
	press(1, J, 1.0)
	await ticks(2)
	press(1, 0)
	check(p(1).carrier == p(0), "a rider's own jump waits a moment (the bottom might jump too)...")
	await ticks(StackSync.WINDOW + 2)
	check(p(1).carrier == null and p(0).speed_mult() == 1.0 and Stacking.power_factor(p(0)) == 1.0,
		"...then it leaps off as before (and the bottom, alone, has no stack power)")
	await get_tree().process_frame
	await get_tree().process_frame
	check(snd.stacks.is_empty(), "...and the fire goes out")
	press(0, 0)
	await until(func() -> bool: return p(1).grounded or p(1).carrier != null, 120)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(20)
	for i in StackSync.WINDOW + 4:  # (a new press every other tick)
		press(1, J if i % 2 == 0 else 0)
		await ticks(1)
	check(p(1).carrier == null, "a rider mashing jump still gets off")
	press(1, 0)

	var solo_kick := _kick_of(1)
	check(solo_kick > 1.0 and is_equal_approx(_kick_of(9), solo_kick), "a jump in sync is one kick, however tall the stack (%.2f)" % solo_kick)

	print("== stacks rolling in step")
	var fast := []
	for n in [0, 1, 2]:  # (how many riders roll along: none of two, one, both)
		await boot(3)
		Stacking.attach(p(1), p(0), 0.0)
		Stacking.attach(p(2), p(1), 0.0)
		for i in 3:
			press(i, RUN, 1.0)
		await ticks(25)
		press(0, RUN | C, 1.0)
		await ticks(3)
		for i in range(1, n + 1):
			press(i, RUN | C, 1.0)
		await ticks(12)
		check(p(0).mode == Player.Mode.ROLL and StackSync.rollers(p(0)) == n and p(1).carrier == p(0) and p(2).carrier == p(1),
			"%d of two riders pressing the roll with the bottom roll along, on the stack" % n)
		await get_tree().process_frame
		check((p(1).sprite.animation == &"roll") == (n > 0) and (p(2).sprite.animation == &"roll") == (n > 1),
			"...curled up, the others on their feet")
		if n > 0:
			check(p(1).sprite.frame == p(0).sprite.frame and p(1).stack_shift.y > 3.0, "...tumbling turn for turn, close on the one below")
		await ticks(10)
		fast.append(absf(p(0).velocity.x))
		if n == 2:
			p(0).position.x = 180.0  # (back to the open ground: something's in the way by now)
			press(0, RUN, 1.0); await ticks(1); press(0, RUN | C, 1.0)
			press(1, RUN, 1.0)
			await ticks(StackSync.WINDOW + 3)
			check(p(1).carrier == p(0) and p(0).mode == Player.Mode.ROLL and not p(1).sync_roll and p(2).sync_roll, "rolled on faster, one who let go is up on their feet; one who held on rolls (%s)" % [[p(0).mode, p(0).position, p(1).sync_roll, p(2).sync_roll]])
			press(0, 0); press(2, 0)
			await until(func() -> bool: return p(0).mode != Player.Mode.ROLL and p(0).grounded, 200)
			await ticks(2)
			check(not p(2).sync_roll, "...and the roll over, so is theirs")
	check(fast[1] > fast[0] + 60.0 and fast[2] > fast[1] and fast[1] > Tuning.RUN_SPEED, "the more roll in step, the faster (%s)" % str(fast))
	var way: Array[Vector3] = [Vector3(0, 1, 0), Vector3(0, 1, 0), Vector3(-1, 0, 0), Vector3(-1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, J)]
	var one := InputFrame.packed(way)
	var sent := InputFrame.decode(0, InputFrame.make(0, one[0].x, one[0].y, int(one[0].z)).encode())
	var did: Array = []
	InputFrame.steps(sent, func(f: InputFrame) -> bool:
		if f.pressed != 0 or f.move_x != 0.0 or f.move_y != 0.0:
			did.append(Vector3(f.move_x, f.move_y, f.pressed))
		return false)
	check(one.size() == 1 and sent.move_x == 0.0 and sent.pressed == 0 and did == way, "a click's presses go over the wire as one, and come out in order (%s)" % str(did))
	check(not InputFrame.decode(InputFrame.BURST, InputFrame.make(0, one[0].x, one[0].y, int(one[0].z)).encode()).is_burst(), "...and read twice they're still one click")
	check(StackSync.person(p(2), {0: BotBrain.DEVICE, 1: 0, 2: BotBrain.DEVICE + 2}) == p(1) and StackSync.person(p(0), {0: BotBrain.DEVICE, 1: BotBrain.DEVICE + 1, 2: BotBrain.DEVICE + 2}) == null,
		"a stack's person is found wherever they are in it")
	check(StackSync.bot_ride(p(1)) == Vector3.ZERO, "(a bot on top holds nothing while nobody rolls)")
	await boot(2)
	Stacking.attach(p(1), p(0), 0.0)
	press(0, RUN | C, 1.0); await ticks(1)
	check(int(StackSync.bot_ride(p(1)).z) == RUN | C, "...and rolls along when the bottom does")

	print("== a stack on a slope")
	await boot(3)
	Stacking.attach(p(1), p(0), 0.0)
	Stacking.attach(p(2), p(1), 0.0)
	await ticks(20)
	p(0).tilt.set_process(false)
	p(0).tilt.set_notify_transform(false)
	p(0).tilt.rotation = 0.6
	p(0).tilt.position = p(0).tilt.pivot + Vector2(0, 9) - p(0).tilt.pivot.rotated(0.6)
	for i in 4:
		await get_tree().process_frame
	var at := func(q: Player) -> Vector2:  # (its feet, as drawn)
		return q.sprite.global_position + Vector2(0.0, Tuning.FEET_Y - Tuning.SPRITE_OFFSET.y).rotated(q.sprite.global_rotation)
	var lean := 0.6
	for i in [1, 2]:  # (each one's feet on the head of the one below, at its lean; standing up a little straighter)
		var off: float = (at.call(p(i)) as Vector2).distance_to(at.call(p(i - 1)) + Tuning.HEAD_OFFSET.rotated(lean))
		lean *= 1.0 - StackSync.STAND_UP
		check(off < 2.5 and absf(p(i).sprite.global_rotation - lean) < 0.08,
			"rider %d's feet are on the leaning head below, not in the air beside it (%.2f px off)" % [i, off])

	print("== towers")
	await boot(3)
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(5)
	p(2).position.x = p(0).position.x + 40.0
	await ticks(1)
	press(1, GRAB); await ticks(1); press(1, 0); await ticks(30)
	check(p(2).carrier == p(1) and Stacking.tower_above(p(0)).size() == 2, "top of a stack can lift a third player")
	check(p(2).position.distance_to(p(0).position + Tuning.HEAD_OFFSET * 2.0) < 0.5, "third player climbed to the top")
	p(0).facing = 1
	press(0, GRAB); await ticks(1); press(0, 0)
	check(p(1).carrier == null and p(2).carrier == null and p(2).velocity.y < p(1).velocity.y, "tower throw launches everyone, fanned out")
	await ticks(90)

	print("== head landing")
	await boot(2)
	p(1).place(p(0).position + Vector2(0, -160), false)
	await ticks(40)
	check(p(1).carrier == p(0), "falling onto a head without jump = ride")
	await ticks(20)
	press(1, J); await ticks(1); press(1, 0); await ticks(2)
	await until(func() -> bool: return p(1).carrier == null, StackSync.WINDOW + 2)  # (it waits for the bottom's own)
	check(p(1).carrier == null and p(1).velocity.y < 0.0, "jump while riding jumps off")
	await ticks(80)
	p(1).place(p(0).position + Vector2(0, -160), false)
	press(1, J)
	var bounced := false
	for i in 40:
		await ticks(1)
		if p(1).velocity.y < -500.0 and p(1).position.y < p(0).position.y:
			bounced = true
	press(1, 0)
	check(bounced and p(1).carrier == null, "holding jump bounces off a head")
	await ticks(80)
	p(1).place(p(0).position + Vector2(0, -160), false)
	await ticks(40)
	press(1, SPIN); await ticks(1); press(1, 0); await ticks(2)
	await until(func() -> bool: return p(1).carrier == null, StackSync.WINDOW + 2)  # (it waits for the bottom's own)
	check(p(1).carrier == null and absf(p(1).velocity.x) > 100.0, "spin while riding dismounts sideways")

	print("== level objects")
	await boot(1)
	var before := of_type("powerup").size()
	p(0).place(Vector2(416, 384 - Tuning.FEET_Y), false)
	await ticks(20)
	press(0, J); await ticks(30); press(0, 0); await ticks(30)
	check(of_type("powerup").size() == before + 1, "bumping a ? block pops a power-up")
	p(0).place(of_type("powerup")[-1].position + Vector2(0, 8), false)
	await ticks(2)
	check(p(0).power != "" or p(0).star_t > 0.0, "touching a power-up grants it")
	p(0).place(Vector2(p(0).position.x, world.level.bounds.end.y + 400.0), false)
	await ticks(60)
	check(not p(0).dead and p(0).position.y < world.level.bounds.end.y and p(0).invuln > 0.0, "falling out respawns with invulnerability")
	press(0, J, 1.0)
	p(0).place(Vector2(world.goal_x - 30.0, world.level.ground_at(world.goal_x) - 20.0), false)
	world.camera.track(world.players, 0.0, true)
	await ticks(30)
	check(world.state == World.State.RESULTS, "reaching the goal with everyone finishes the level")
	world.set_physics_process(false)

	await _entity_tests()
	await _world3_tests()
	await _world4_tests()
	await _new_worlds_tests()
	await _spike_trap_tests()
	await _secret_tests()
	await _coin_kinds_tests()
	await _minigame_tests()
	await _lives_tests()
	await _looks_tests()

	print("== lockstep")
	var smooth := await _ride_mover(0)
	var stalled := await _ride_mover(3)
	check(smooth.size() > 0 and smooth == stalled,
		"waiting for remote input changes nothing (riding a moving platform, 1 frame in 3 stalled)")

	print("== 12 players")
	var a := await _stress()
	var b := await _stress()
	check(a[0] == b[0], "same inputs give identical results (deterministic sim)")
	print("  simulation time per tick: %.3f ms (avg over 600 ticks, 12 players + 16 enemies)" % a[1])
	check(a[1] < 3.0, "12-player tick well under budget (16.7 ms frame; %.2f ms)" % a[1])


func _world3_tests() -> void:
	print("== world 3 enemies")
	var sandbox := 3
	await boot(1, sandbox)
	var ghost := world.spawn("ghost", p(0).position + Vector2(400, -30), {})
	var start_x := ghost.position.x
	press(0, 0, 1.0)  # face the ghost...
	await ticks(2)
	press(0, 0)
	p(0).velocity = Vector2.ZERO
	await ticks(60)
	check(ghost.shy and absf(ghost.position.x - start_x) < 40.0, "a watched ghost stays put")
	p(0).facing = -1  # ...then turn away
	await ticks(60)
	check(not ghost.shy and ghost.position.x < start_x - 60.0, "a ghost creeps up when you turn away")
	ghost.hit("spin", p(0).position.x)
	check(ghost.dying, "a spin banishes a ghost")

	await boot(1, sandbox)
	var bones := world.spawn("skeleton", p(0).position + Vector2(260, Tuning.FEET_Y), {"speed": 0})
	drop_on(0, bones)
	await ticks(40)
	check(bones.pile_t > 0.0 and not bones.dying and not p(0).dead, "stomping a skeleton knocks it into a pile")
	await ticks(int(bones.PILE_TIME * 60) + 10)
	check(bones.pile_t <= 0.0 and bones.harmful, "the skeleton pulls itself back together")
	bones.hit("throw", p(0).position.x)
	check(bones.dying, "a thrown friend breaks a skeleton for good")

	await boot(1, sandbox)
	var king := world.spawn("boss_phantom", p(0).position + Vector2(500, Tuning.FEET_Y), {"channel": 9, "hp": 3})
	for i in 30:
		world.power_channel(9)
		await ticks(1)
	check(king.state != 0, "the Phantom King wakes when its arena channel powers on")
	drop_on(0, king)
	for i in 30:
		world.power_channel(9)
		await ticks(1)
	check(king.hp == 3, "it can't be hurt while it floats")
	king.state = 5  # DAZED, as after a swoop
	king.timer = 3.0
	king.position.y = ground_y()
	p(0).invuln = 0.0
	drop_on(0, king)
	for i in 30:
		world.power_channel(9)
		await ticks(1)
	check(king.hp == 2, "stomping it while dazed hurts it")


const ROOST_4 := 8
const ROOST_2 := 9
const LAVA := 10
const DODGE := 11
const BATTLE := 12
const POTATO := 13
const WAVES := 14
const LASER := 15
const RACE := 16
const RUGBY := 17
const PAINT_WALLS := 18


## A boss arena's intro: everyone's held and the boss frozen, its theme plays,
## and Jump skips it (only after a moment); then the boss wakes.
func _boss_intro_tests() -> void:
	await boot(2, 3)  # (the sandbox)
	var boss := world.spawn("boss_blob", Vector2(24.5 * Level.TILE, ground_y()), {"channel": 9, "hp": 3})
	world.spawn("arena", Vector2(8.5 * Level.TILE, ground_y()), {"x": 8, "y": 9, "w": 22, "h": 9, "channel": 9})
	await ticks(5)
	p(0).place(Vector2(15.5 * Level.TILE, ground_y() - Tuning.FEET_Y), false)
	await ticks(10)
	check(world.boss_intro > 0.0 and boss.state == 0, "walking into a boss arena starts its intro, the boss frozen")
	check(Music.current == "boss_blob", "...with the boss's own theme playing (%s)" % Music.current)
	press(0, InputFrame.JUMP); await ticks(1); press(0, 0)
	await ticks(2)
	check(world.boss_intro > 0.0, "Jump right away doesn't skip it yet")
	var x0 := p(1).position.x
	press(1, 0, 1.0)
	await ticks(30)
	check(absf(p(1).position.x - x0) < 2.0, "players are held still during the intro")
	press(0, InputFrame.JUMP); await ticks(1); press(0, 0)
	await ticks(3)
	check(world.boss_intro <= 0.0, "...a moment later Jump skips it")
	await ticks(10)
	check(boss.state != 0, "the fight starts: the boss wakes")
	press(1, 0)
	for k in world.BOSS_INFO:
		var info: Array = world.BOSS_INFO[k]
		check(ResourceLoader.exists("res://assets/music/%s.ogg" % info[2]), "%s has its own theme" % info[0])
		check(Art.frames(str(Catalog.TYPES[k].icon)).get_frame_count(str(info[3])) >= 3,
			"%s's '%s' move has in-between frames" % [info[0], info[3]])


## Into the Sky Dragon's arena on 4-4: everyone walks in, the fight starts.
func _dragon_fight(count: int) -> Entity:
	await boot(count, ROOST_4)
	for i in count:
		p(i).place(Vector2((40.5 + i) * Level.TILE, 12.0 * Level.TILE - Tuning.FEET_Y), false)
	await ticks(90 + int(Tuning.BOSS_INTRO * 60.0))  # (past the arena's intro)
	return of_type("boss_dragon")[0]


## Drop players onto the dragon's back from just above it, then pound.
func _pound_on_back(dragon: Entity, slots: Array) -> void:
	for i in slots.size():
		var s: int = slots[i]
		p(s).invuln = 2.0
		p(s).place(Vector2(dragon.position.x - 30.0 + 60.0 * i, dragon.back_y() - Tuning.FEET_Y - 90.0), false)
	await ticks(1)
	for s in slots:
		press(s, InputFrame.DOWN)
	await ticks(2)
	for s in slots:
		press(s, 0)
	await ticks(24)


## World 4: the Sky Dragon, quake slabs, and the new enemies, vent and power-up.
func _world4_tests() -> void:
	print("== world 4: the Sky Dragon")
	var dragon := await _dragon_fight(2)
	check(dragon.state != 0, "walking into the Roost's arena wakes the Sky Dragon")
	for i in 2:
		p(i).invuln = 5.0
		p(i).place(Vector2(dragon.position.x - 30.0 + 60.0 * i, dragon.back_y() - Tuning.FEET_Y - 4.0), false)
	await ticks(40)
	check(dragon.riders().size() == 2, "its back is a platform that carries riders along")
	var x0: float = dragon.position.x
	await ticks(240)
	check(dragon.riders().size() == 2 and absf(dragon.position.x - x0) > 200.0,
		"riders standing still stay on its (wide) back while it flies around (4 s)")
	var view := Rect2(world.camera.position - world.camera.view * 0.5 / world.camera.zoom.x, world.camera.view / world.camera.zoom.x)
	check(world.camera.zoom.x >= StageCamera.BOSS_ZOOM_MIN - 0.01 and view.intersects(dragon.camera_rect())
		and world.players.all(func(q: Player) -> bool: return view.has_point(q.position)),
		"the camera frames the players and the dragon, not zoomed way out (zoom %.2f)" % world.camera.zoom.x)
	await _pound_on_back(dragon, [0])
	check(dragon.hp == 4 and not p(0).dead, "one pound on its back alone doesn't hurt it")
	await ticks(100)
	await _pound_on_back(dragon, [0, 1])
	check(dragon.hp == 3, "two friends pounding its back together do")
	check(p(0).velocity.y < 0.0 or not dragon.on_back(p(0)), "...and it bucks everyone off")
	await ticks(110)
	dragon.hp = 1
	await _pound_on_back(dragon, [0, 1])
	check(world.boss_is_down(9) and dragon.dying, "the last synced pound brings it down")

	dragon = await _dragon_fight(1)
	await _pound_on_back(dragon, [0])
	check(dragon.hp == 3, "playing alone, one pound on its back is enough")
	await ticks(100)
	p(0).invuln = 0.0
	p(0).place(Vector2(dragon.position.x, dragon.position.y + Tuning.FEET_Y - 20.0 - Tuning.FEET_Y), false)
	await ticks(2)
	check(p(0).dead or p(0).invuln > 0.0, "touching its belly hurts")

	print("== world 4: quake slabs")
	await boot(2, ROOST_2)
	var slab: Entity = of_type("quake_block")[0]
	for i in 2:
		p(i).place(Vector2((11.5 + i) * Level.TILE, 12.0 * Level.TILE - Tuning.FEET_Y + 64.0 - 12.0), false)
	await ticks(20)
	press(0, J); await ticks(14); press(0, InputFrame.DOWN); await ticks(2); press(0, 0)
	await ticks(40)
	check(not slab.broken, "a lone pound beside a quake slab only knocks dust off")
	press(0, J); press(1, J); await ticks(14)
	press(0, InputFrame.DOWN); press(1, InputFrame.DOWN); await ticks(2); press(0, 0); press(1, 0)
	await ticks(40)
	check(slab.broken, "a synced pound beside it breaks it")
	await boot(1, ROOST_2)
	slab = of_type("quake_block")[0]
	p(0).place(Vector2(12.5 * Level.TILE, 12.0 * Level.TILE), false)
	await ticks(20)
	press(0, J); await ticks(14); press(0, InputFrame.DOWN); await ticks(2); press(0, 0)
	await ticks(40)
	check(slab.broken, "playing alone, one pound breaks it")

	print("== world 4: drakes, embers, shellbacks, geysers, Dragon Wings")
	var sandbox := 3
	await boot(1, sandbox)
	var balls := of_type("ball").size()
	var drake := world.spawn("drake", p(0).position + Vector2(300, -120), {"period": 1.0})
	var spat := false
	for i in 90:
		await ticks(1)
		spat = spat or of_type("ball").size() > balls
	check(spat, "a drake spits fireballs at you")
	await boot(1, sandbox)
	drake = world.spawn("drake", p(0).position + Vector2(300, -120), {"period": 99.0})
	await ticks(5)
	drop_on(0, drake, 50.0)
	await ticks(30)
	check(drake.dying, "...and a stomp knocks it out of the sky")

	await boot(1, sandbox)
	var shell := world.spawn("shellback", p(0).position + Vector2(260, Tuning.FEET_Y), {"speed": 0})
	drop_on(0, shell)
	await ticks(30)
	check(not shell.dying and not p(0).dead, "stomping a shellback just bounces you off its shell")
	shell.hit("spin", p(0).position.x)
	check(not shell.dying, "spins don't dent it either")
	p(0).place(Vector2(shell.position.x, shell.hit_rect().position.y - 160.0), false)
	await ticks(1)
	press(0, InputFrame.DOWN); await ticks(2); press(0, 0)
	await ticks(30)
	check(shell.dying, "a ground pound cracks it")

	await boot(1, sandbox)
	var ember := world.spawn("ember", p(0).position + Vector2(300, Tuning.FEET_Y + 64.0), {"height": 4, "period": 0.5})
	await ticks(60)
	check(ember.alive and not ember.dying, "an ember lives in its pit and leaps from it")
	ember.hit("spin", p(0).position.x)
	check(not ember.dying, "a spin can't put an ember out")
	ember.hit("sync", p(0).position.x)
	check(ember.dying, "a synced pound's shockwave can")

	await boot(1, sandbox)
	var vent := world.spawn("geyser", p(0).position + Vector2(0, Tuning.FEET_Y), {"h": 8, "period": 0.5})
	var best := 0.0
	for i in 120:
		await ticks(1)
		best = minf(best, p(0).velocity.y)
	check(best < -1000.0, "a geyser's blast launches whoever stands on it")

	await boot(1, sandbox)
	p(0).give("wings")
	check(p(0).max_jumps() == Tuning.MAX_JUMPS + 1, "Dragon Wings give an extra air jump")
	p(0).place(p(0).position + Vector2(0, -400), false)
	press(0, J)
	await ticks(50)
	check(p(0).gliding() and p(0).velocity.y <= Tuning.GLIDE_FALL + 1.0, "holding jump while falling with Dragon Wings glides")
	press(0, 0)

	print("== pause menu")
	await boot(1, sandbox)
	world._pause(0)
	world._pause_sel = world._pause_options().find("Restart level")
	press(0, J); await ticks(2); press(0, 0); await ticks(2)
	check(world._confirm == "Restart level" and world.state == World.State.PAUSED and left_to == "",
		"\"Restart level\" asks first: one press doesn't throw the run away")
	world._pause_sel = world._pause_options().find("Controls")
	world._confirm = ""
	press(0, J); await ticks(2); press(0, 0); await ticks(2)
	check(world._controls_open and world._rebind != null, "the pause menu has a Controls page (rebindable)")
	press(0, InputFrame.BACK); await ticks(2); press(0, 0); await ticks(2)
	check(not world._controls_open and world.state == World.State.PAUSED, "...and Back goes back to the menu")
	world._resume()

	print("== drop in mid-level")
	await boot(2, sandbox)
	check(p(0).pad == 100 and p(1).pad == 101, "each player knows their own controller (for rumble)")
	var joined: Player = world.drop_in(107)
	await ticks(90)
	check(world.players.size() == 3 and Session.roster.size() == 3 and joined.slot == 2 and joined.grounded and not joined.dead
		and absf(joined.position.x - p(0).position.x) < 300.0, "a new controller drops in mid-level, next to the group")
	Session.roster.resize(2)

	print("== colour in the pause menu")
	await boot(2, sandbox)  # P1 red (0), P2 green (1)
	world._pause(1)
	world._settings_open = true
	world._settings_sel = 0
	world._draw_pause()
	press(1, 0, 1.0); await ticks(2); press(1, 0); await ticks(2)
	check(p(1).color == 2 and int(Session.roster[1].color) == 2 and p(1).sprite.material == SpriteLibrary.material_for(2),
		"Settings' first row changes your colour (green -> blue), sprite and all")
	press(1, 0, -1.0); await ticks(2); press(1, 0); await ticks(2)
	press(1, 0, -1.0); await ticks(2); press(1, 0); await ticks(2)
	check(p(1).color == Session.COLORS.size() - 1 and p(0).color == 0, "...and skips colours someone else has (red is P1's)")
	check(world.hud._panel.row_text(0).contains(Session.look_name(p(1).color)), "...and the row says which colour")
	world._resume()

	print("== the graveyard: vampires, werewolves, ghouls, the Skeleton King")
	await boot(1, sandbox)
	var vamp: Entity = world.spawn("vampire", p(0).position + Vector2(300, Tuning.FEET_Y), {})
	var bat_seen := false
	for i in 300:
		await ticks(1)
		bat_seen = bat_seen or vamp.state == 1
	check(bat_seen, "a vampire turns into a bat and swoops")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	var wolf: Entity = world.spawn("werewolf", p(0).position + Vector2(260, Tuning.FEET_Y), {"speed": 0})
	await ticks(3)
	wolf.hit("spin", p(0).position.x)
	var pounced := false
	for i in 200:
		await ticks(1)
		pounced = pounced or wolf.state == 2
	check(not wolf.dying and pounced, "a spin only shoves a werewolf, and it pounces")
	await boot(1, sandbox)
	var ghoul: Entity = world.spawn("ghoul", p(0).position + Vector2(180, Tuning.FEET_Y), {"range": 4})
	await ticks(60)
	check(ghoul.state != 0 and ghoul.harmful, "a ghoul rises when you come close")
	await boot(2, sandbox)
	var king: Entity = world.spawn("boss_skeleton", p(0).position + Vector2(400, Tuning.FEET_Y), {"channel": 9, "hp": 6})
	for i in 20:
		world.power_channel(9)
		await ticks(1)
	p(0).invuln = 99.0
	drop_on(0, king, 80.0)
	await ticks(30)
	check(king.state == 4 and king.hp == 6, "stomping the Skeleton King knocks him into a bone pile (no damage yet)")
	p(0).place(Vector2(king.position.x, king.hit_rect().position.y - 160.0), false)
	await ticks(1)
	press(0, InputFrame.DOWN); await ticks(2); press(0, 0)
	await ticks(40)
	check(king.hp == 5, "pounding the pile hurts him")
	king.hurt_t = 0.0
	king.state = 4
	king.quake([p(0), p(1)] as Array[Player], king.position)
	check(king.hp == 3, "a synced pound by the pile hurts him twice")

	print("== The Floor Is Lava")
	await boot(2, LAVA)
	var mg: Minigame = world.minigame
	var start_y := mg.lava_y
	await ticks(int(Minigame.LAVA_GRACE * 60.0) + 30)
	check(mg.lava_y < start_y - 20.0, "Floor Is Lava: after a moment the lava starts rising")
	mg.lava_y = mg.floor_y - 2.0 * Level.TILE                                   # the lava's over the floor...
	p(1).place(Vector2(10.5 * Level.TILE, mg.floor_y - 6.0 * Level.TILE - Tuning.FEET_Y - 2.0), false)  # P2 up a ledge
	p(0).place(Vector2(15.5 * Level.TILE, mg.floor_y - Tuning.FEET_Y - 2.0), false)                     # P1 on the floor
	await ticks(3)
	check(p(0).dead and not p(1).dead, "touching the lava knocks you out")
	await ticks(10)
	check(world.state == World.State.RESULTS and mg.winners() == ([1] as Array[int]), "...and the last one standing wins")
	await boot(2, LAVA)
	mg = world.minigame
	p(1).place(Vector2(15.5 * Level.TILE, mg.top_y - 2.0), false)
	await ticks(3)
	check(world.state == World.State.RESULTS and mg.winners() == ([1] as Array[int]), "reaching the top wins outright")
	await boot(2, LAVA)                                                           # the endless climb
	mg = world.minigame
	var g0 := mg.gen_row
	check(mg.endless and g0 < Minigame.cell_row(mg.floor_y) - Minigame.LAVA_LOOKAHEAD + 4, "endless lava: the tower's built above the start")
	var ledges := 0
	for x in world.level.width:
		ledges += int("=XN".contains(world.level.ch_str(x, g0)))
	check(ledges >= 9, "...a row of ledges (three of them) at the top of what's built")
	var hi_y := mg.floor_y - 60.0 * Level.TILE
	for i in 2:
		p(i).place(Vector2((8.5 + i * 12.0) * Level.TILE, hi_y), false)
	await ticks(2)
	check(mg.gen_row <= Minigame.cell_row(hi_y) - Minigame.LAVA_LOOKAHEAD + 6, "...and more is built as the group climbs")
	await ticks(int(Minigame.LAVA_GRACE * 60.0) + 120)
	var behind := mg.lava_y - (maxf(p(0).position.y, p(1).position.y) + Tuning.FEET_Y)  # (from the lowest climber)
	check(behind < Minigame.LAVA_CATCH_GAP * Level.TILE * 1.5, "...the lava races up after a group that got far ahead (%d px behind)" % int(behind))
	check(world.state != World.State.RESULTS or mg.clock() > 0.0, "...and there's no clock to run out")

	print("== Paint Party")
	await boot(2, PAINT_WALLS)
	mg = world.minigame
	var face_x := 12.0 * Level.TILE                                  # Wall Works: a tall pillar's west side
	p(0).place(Vector2(face_x - Tuning.BODY_W * 0.5 - 2.0, 13.0 * Level.TILE - Tuning.FEET_Y - 1.0), false)
	await ticks(6)
	check(mg.paint.has(Vector3i(11, 13, Minigame.PAINT_TOP)), "paint: the floor you stand on takes your colour")
	check(mg.paint.has(Vector3i(12, 12, Minigame.PAINT_LEFT)), "paint: so does the wall right beside you")
	check(int(mg.scores[0]) >= 3, "...each surface a point (%d)" % int(mg.scores[0]))
	# the hanging block over the middle (rows 6-7, columns 21-24): jump up into its underside
	p(1).place(Vector2(22.5 * Level.TILE, 8.0 * Level.TILE + 2.0 + Tuning.BODY_H - Tuning.FEET_Y), false)
	p(1).velocity.y = -300.0
	await ticks(2)
	check(mg.paint.has(Vector3i(22, 7, Minigame.PAINT_BOTTOM)), "paint: a ceiling you jump up into takes your colour too")

	print("== Collectibles")
	var col_stats: Dictionary = Session.stats.duplicate(true)
	var col_hatched := Session.seeds_hatched
	var col_stickers: Array = Session.stickers.duplicate()
	Session.stats = {"res://levels/w1_1.json": {"medals": 2, "seeds": 31, "rescued": 0, "best": 0.0},
		"res://levels/w1_2.json": {"medals": 0, "seeds": 31, "rescued": 0, "best": 0.0}}
	var col_seeds := [Session.seed_finds, Session.seed_pets]
	Session.seed_finds = {}
	Session.seed_pets = []
	Session.seeds_hatched = 0
	_seed_table_tests()
	var w11 := "res://levels/w1_1.json"
	check(Session.seeds_total() == 0 and Session.add_seed(w11, 1) and Session.add_seed(w11, 3) and not Session.add_seed(w11, 3)
		and Session.has_seed(w11, 3) and not Session.has_seed(w11, 2) and Session.seed_count(w11) == 2,
		"seeds: each is found once, kept by its number (an old save's hunt starts afresh)")
	check(Session.island_seeds(0) == 2 and Session.island_seeds(3) == 0 and Session.seed_words(0, 2, 9) == "Acorn!  (2 / 9)", "...and counts for its own island's shop")
	Session.add_seed("user://levels/mine.json", 1)
	check(Session.island_seeds(0) == 2 and Session.seeds_total() == 3, "...one in a level of your own is no island's")
	check(Session.world_index_of("res://levels/golem_3d.json") == 1 and Session.seed_sheet("res://levels/golem_3d.json") == "seed_pinecone"
		and Session.world_index_of("res://nope.json") == -1, "...a 3D level's too: its own island's kind")
	Session.use_host_seeds({w11: 1}, [], 0)
	Session.add_seed(w11, 2)
	check(Session.island_seeds(0) == 2 and Session.seed_count(w11) == 2 and int(Session._own_seeds[0][w11]) == 7,
		"online a guest plays with the host's seeds, and its own save keeps what's found too")
	Session.restore_own_seeds()
	check(Session.seed_count(w11) == 3, "...its own again afterwards")
	# every seed of every island found: its shop's pets, one by one, to the last seed
	var col_even := true
	for w in Seeds.COUNTS.size():
		for place: String in Seeds.COUNTS[w]:
			Session.seed_finds[place] = (1 << int(Seeds.COUNTS[w][place])) - 1
		for v: int in Seeds.PETS[w]:
			col_even = Session.buy_seed_pet(v, 0) and Session.pets_of(0).has(v) and Session.pets_of(1).has(v) and col_even
		col_even = col_even and Session.island_seeds(w) == 0
	check(col_even, "...all of an island's seeds buy all of its pets, with none left over, and the whole team gets them")
	check(Session.seed_price(int(Seeds.PETS[0][0])) == 0 and Session.buy_seed_pet(int(Seeds.PETS[0][0]), 0), "...a pet paid for is free for whoever joins later")
	Session.seed_finds = {w11: (1 << 11) - 1, "res://levels/w1_3.json": (1 << 12) - 1}
	check(Session.hatch_seeds().is_empty(), "23 seeds: none hatch yet")
	Session.add_seed("res://levels/w1_2.json", 1)
	Session.add_seed("res://levels/w1_2.json", 2)
	var col_hatch := Session.hatch_seeds()
	check(col_hatch.size() == 1 and int(col_hatch[0]) < Followers.CAGE_VARIANTS and Session.pets_of(0).has(int(col_hatch[0])),
		"...every 25 hatch a pet for the players, never one of the shops'")
	check(Session.hatch_seeds().is_empty(), "...and only once per 25")
	var col_silver := Hats.index_of("crown_silver")
	check(col_silver >= 0 and Session.crown_hats().has(col_silver) and not Session.crown_hats().has(Hats.index_of("crown_gold")),
		"crowns: a silver crown found is a hat to wear (the gold one isn't, yet)")
	check(Session.hats_for(0).has(col_silver), "...in the hats you can pick")
	check(Followers.hidden(Followers.hidden_of_world(0)) and not Followers.shop_only(Followers.hidden_of_world(0))
		and Followers.NAMES.size() == Followers.VARIANTS, "the hidden pets: their own kind, never in the shop")
	check(Followers.on_card(0, [3, Followers.hidden_of_world(2), 7, 3]) == [3, Followers.hidden_of_world(2), 7],
		"the HUD's pets take turns: a hidden one's no different from the rest")
	Session.stickers = []
	var col_got := Session.award_sticker()
	check(col_got != "" and Session.stickers == [col_got] and not Stickers.SPECIAL.has(col_got), "stickers: a new one, at random (not a special one)")
	check(Session.award_sticker("gold_rush") == "gold_rush" and Session.award_sticker("gold_rush") == "", "...a special one once, by name")
	var col_st := Stickers.make(col_got)
	check(col_st.get_child_count() > 0, "...and it draws")
	col_st.free()
	Session.stats = col_stats
	Session.seeds_hatched = col_hatched
	Session.seed_finds = col_seeds[0]
	Session.seed_pets = col_seeds[1]
	Session.stickers = col_stickers

	print("== Dodgeball")
	await boot(2, DODGE)
	mg = world.minigame
	var dballs := of_type("dodgeball")
	check(dballs.size() == Minigame.DODGE_BALLS, "dodgeball starts with balls on the court")
	var dball: Entity = dballs[0]
	p(0).place(dball.position + Vector2(-20, -10), false)
	p(0).facing = 1
	p(1).place(dball.position + Vector2(300, -10), false)
	await ticks(15)
	press(0, GRAB); await ticks(2); press(0, 0); await ticks(2)
	check(mg.held.get(0) == dball, "GRAB picks a ball up")
	var aim: Player = dball.throw_target(p(0))
	var ball_arc: PackedVector2Array = dball.throw_path(p(0), 1.4)
	check(aim == p(1) and ball_arc.size() > 3 and absf(ball_arc[ball_arc.size() - 1].x - p(1).position.x) < 40.0,
		"a held ball shows its throw arc, out to who it's aimed at")
	press(0, GRAB); await ticks(2); press(0, 0)
	await ticks(40)
	check(int(mg.hearts[1]) == Minigame.DODGE_HEARTS - 1 and mg.scores[0] == 1.0, "a thrown ball hits: a point, and a heart off the target")
	await ticks(70)
	p(1).invuln = 0.0
	# P0 takes a ball again and throws it at P1, who holds GRAB: a catch
	dball = of_type("dodgeball").filter(func(b: Entity) -> bool: return b.loose())[0]
	p(0).place(dball.position + Vector2(-20, -10), false)
	await ticks(10)
	press(0, GRAB); await ticks(2); press(0, 0); await ticks(2)
	p(1).place(Vector2(5.5 * Level.TILE, mg.floor_y - Tuning.FEET_Y - 2.0), false)  # by the wall, away from the loose balls
	p(0).place(p(1).position + Vector2(300, 0), false)
	p(0).facing = -1
	await ticks(10)
	press(1, GRAB)
	press(0, GRAB); await ticks(2); press(0, 0)
	await ticks(40)
	press(1, 0)
	check(mg.held.get(1) != null and int(mg.hearts[1]) == Minigame.DODGE_HEARTS - 1, "holding GRAB catches it instead")
	var rb: Entity = of_type("dodgeball").filter(func(b: Entity) -> bool: return b.loose())[0]
	rb.position = Vector2(3.5 * Level.TILE, mg.floor_y - 4.0 * Level.TILE)
	rb.state = 2  # flying, toward the left wall
	rb.thrower = 0
	rb.velocity = Vector2(-900.0, -200.0)
	var bounced_live := false
	for i in 30:
		await ticks(1)
		bounced_live = bounced_live or (rb.velocity.x > 0.0 and rb.state == 2)
	check(bounced_live, "a ball off a wall ricochets and stays live")
	var b1: Entity = of_type("dodgeball").filter(func(b: Entity) -> bool: return b.loose() and b != rb)[0]
	var b2: Entity = of_type("dodgeball").filter(func(b: Entity) -> bool: return b.loose() and b != rb and b != b1)[0]
	b1.position = Vector2(14.0 * Level.TILE, mg.floor_y - 20.0)
	b2.position = b1.position + Vector2(60.0, 0.0)
	b1.velocity = Vector2(500.0, 0.0)
	b2.velocity = Vector2.ZERO
	var knocked := 0.0
	for i in 12:
		await ticks(1)
		knocked = maxf(knocked, b2.velocity.x)
	check(knocked > 250.0, "balls knock into each other")

	print("== the new worlds' power-ups")
	await boot(1, sandbox)
	var foot := p(0).position + Vector2(0, Tuning.FEET_Y)
	var w1: Entity = world.spawn("walker", foot + Vector2(220, 0), {"speed": 0})
	p(0).give("lasso")
	p(0).facing = 1
	press(0, SPIN); await ticks(2); press(0, 0); await ticks(2)
	check(w1.dying and p(0).spin_t == 0.0, "Lasso: spin ropes the enemy ahead (instead of spinning)")
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(260, 0), false)
	await ticks(5)
	p(0).give("lasso")
	p(0).facing = 1
	var gap := p(1).position.x - p(0).position.x
	press(0, SPIN); await ticks(2); press(0, 0); await ticks(20)
	check(p(1).position.x - p(0).position.x < gap - 60.0, "...or yanks a friend over")

	await boot(1, sandbox)
	p(0).give("spurs")
	p(0).facing = 1
	press(0, J); await ticks(8); press(0, 0); await ticks(1)
	press(0, RUN, 1.0); await ticks(2)
	check(absf(p(0).velocity.x - Tuning.SPURS_SPEED) < 1.0 and p(0).dashed, "Spurs: RUN in mid-air dashes")
	press(0, 0); await ticks(20); press(0, RUN, 1.0); await ticks(2)
	check(p(0).dash_t == 0.0, "...once per jump")
	press(0, 0)

	await boot(1, sandbox)
	var spike: Entity = world.spawn("spiky", p(0).position + Vector2(90, Tuning.FEET_Y), {"speed": 0})
	await ticks(2)
	press(0, SPIN); await ticks(4); press(0, 0)
	var spin_spared: bool = not spike.dying
	p(0).invuln = 9.0
	await ticks(60)  # (past the spin's cooldown)
	p(0).give("cutlass")
	press(0, SPIN); await ticks(4); press(0, 0)
	check(spin_spared and spike.dying, "Cutlass: the spin becomes a slash that beats even spikies")

	await boot(1, sandbox)
	p(0).give("parrot")
	check(p(0).max_jumps() == Tuning.MAX_JUMPS + Tuning.PARROT_FLAPS, "Parrot: extra flaps after your jumps")

	await boot(1, sandbox)
	await ticks(10)
	var safe := p(0).position
	p(0).give("ankh")
	p(0).place(safe + Vector2(0, -10), false)
	p(0).last_ground = safe
	p(0).die(false)
	check(not p(0).dead and p(0).power == "" and p(0).position.distance_to(safe) < 1.0 and p(0).invuln > 0.0,
		"Ankh: a knock-out (or a pit) puts you back on solid ground instead, once")

	await boot(1, sandbox)
	var w2: Entity = world.spawn("walker", p(0).position + Vector2(240, Tuning.FEET_Y), {"speed": 0})
	p(0).give("sun_disc")
	p(0).facing = 1
	press(0, SPIN); await ticks(2); press(0, 0)
	check(of_type("sun_disc").size() == 1, "Sun Disc: spin throws a boomerang disc")
	await ticks(30)
	check(w2.dying, "...that knocks out what it passes through")
	await ticks(60)
	check(of_type("sun_disc").is_empty(), "...and comes back to you")

	await boot(1, sandbox)
	var w3: Entity = world.spawn("walker", p(0).position + Vector2(400, Tuning.FEET_Y), {"speed": 0})
	p(0).give("blaster")
	p(0).facing = 1
	press(0, SPIN); await ticks(2); press(0, 0)
	check(of_type("laser").size() == 1, "Blaster: spin fires a bolt")
	await ticks(30)
	check(w3.dying, "...that zaps the enemy ahead")

	await boot(1, sandbox)
	var y0b := p(0).position.y
	press(0, J); await ticks(40)
	var plain := y0b - p(0).position.y
	press(0, 0); await ticks(80)
	p(0).give("moon_boots")
	y0b = p(0).position.y
	var top := y0b
	press(0, J)
	for i in 70:
		await ticks(1)
		top = minf(top, p(0).position.y)
	press(0, 0)
	check(y0b - top > plain * 1.15, "Moon Boots: low gravity, higher jumps (%.0f vs %.0f px)" % [y0b - top, plain])
	await ticks(60)

	print("== achievements and hats")
	var keep_stats := Achievements.stats.duplicate()
	var keep_done := Achievements.done.duplicate()
	Achievements.stats.erase("syncs")
	Achievements.done.erase("sync_1")
	Achievements.done.erase("sync_25")
	Achievements.add("syncs")
	check(Achievements.is_done("sync_1") and not Achievements.is_done("sync_25") and Achievements.progress("sync_25") == Vector2(1, 25),
		"an achievement unlocks when its count reaches the goal (and the next one counts on)")
	var party := Hats.index_of("party")
	check(Achievements.unlocked_hats().has(party) and Achievements.cycle_hat(-1, 1) >= 0, "...and its hat can be worn")
	await boot(1, sandbox)
	p(0).set_hat(party)
	await ticks(5)
	await get_tree().process_frame
	var hat_at: Vector2 = p(0)._hat_sprite.global_position
	check(p(0)._hat_sprite.visible and absf(hat_at.x - p(0).position.x) < 20.0 and hat_at.y < p(0).position.y - 25.0
		and hat_at.y > p(0).position.y - 90.0, "a hat sits on the player's head (%.0f, %.0f from the feet)" % [hat_at.x - p(0).position.x, hat_at.y - p(0).position.y])
	# joined on a friend's save: its achievements, earned again there; your own hats stay; leaving gives yours back
	Achievements.done["sync_1"] = true
	Achievements.use_host({}, {})
	check(Achievements.borrowed and not Achievements.is_done("sync_1") and Achievements.unlocked_hats().has(party),
		"on a friend's save: its achievements (not yours), your hats still on")
	Achievements.add("syncs")
	check(Achievements.is_done("sync_1"), "...and you can earn one again there")
	Achievements.reload()
	check(not Achievements.borrowed, "...and leaving puts your own back")
	Achievements.stats = keep_stats
	Achievements.done = keep_done

	print("== drop out mid-level")
	await boot(3, sandbox)
	world._pause(1)
	world._pause_sel = world._pause_options().find("Drop out")
	press(1, J); await ticks(2); press(1, 0); await ticks(2)
	check(world.players.size() == 3 and world._confirm == "Drop out", "\"Drop out\" is in the stage's pause menu (and asks first)")
	press(1, J); await ticks(2); press(1, 0); await ticks(10)
	check(world.state == World.State.PLAYING and world.players.size() == 2 and Session.roster.size() == 2,
		"...the second press: P2 beams out and play goes on")
	check(p(1).slot == 1 and world._devices.get(1, -1) == 102 and int(Session.roster[1].device) == 102,
		"...and P3 is P2 now, still on their own controller")
	var y0 := p(1).position.y
	press(1, J); await ticks(12); press(1, 0)
	check(p(1).position.y < y0 - 40.0, "...whose buttons still move them")
	await ticks(40)
	world.drop_out(0)
	await ticks(5)
	check(world.players.size() == 1 and not world.can_drop_out() and not world._pause_options().has("Drop out"),
		"the last player can't drop out")
	Session.roster.resize(2)
	Session.roster[1] = {slot = 1, device = 101, color = 1}  # (whole again, not a blank entry)


## NSMBW lives: knock-outs cost a life and come back as bubbles a teammate pops;
## the whole team down means a retry from the checkpoint, out of lives a game over.
## Spawn a boss in the sandbox and wake it up (its arena channel powered for a moment).
func _wake(type: String, dx := 400.0, props := {}) -> Entity:
	var d := {"channel": 9}
	d.merge(props)
	var boss: Entity = world.spawn(type, p(0).position + Vector2(dx, Tuning.FEET_Y), d)
	for i in 10:
		world.power_channel(9)
		await ticks(1)
	return boss


## The Spike Trap (2D; the islands share its rule): up hurts, down doesn't, period 0 is always up.
func _spike_trap_tests() -> void:
	print("== spike trap")
	check(SpikeTrapRule.state_at(5.0, 0.0, 1.0, 0.0) == 2, "spike trap: period 0 is always up")
	check(SpikeTrapRule.state_at(0.5, 2.0, 1.0, 0.0) == 2 and SpikeTrapRule.state_at(1.2, 2.0, 1.0, 0.0) == 0
		and SpikeTrapRule.state_at(1.8, 2.0, 1.0, 0.0) == 1, "spike trap: up, then down, then rattling just before it pops up")
	check(SpikeTrapRule.state_at(0.5, 2.0, 1.0, 1.0) == 0, "spike trap: its offset shifts it along the cycle")
	var who := p(0)
	who.invuln = 0.0
	who.powers.clear()
	var down: Entity = world.spawn("spike_trap", who.position, {"w": 2, "period": 2.0, "up": 0.5, "offset": 1.0})
	await ticks(10)
	check(who.invuln <= 0.0 and not who.dead, "spikes sunk into the floor: walked over safely")
	down.alive = false
	await ticks(1)
	var up: Entity = world.spawn("spike_trap", who.position, {"w": 2, "period": 0.0})
	await ticks(10)
	check(who.invuln > 0.0 or who.dead, "spikes up: standing on them hurts")
	up.alive = false
	await ticks(1)
	who.dead = false
	who.invuln = 0.0


func _balls(kind: String) -> Array:
	return of_type("ball").filter(func(b: Entity) -> bool: return str(b.prop("kind", "")) == kind)


func _new_worlds_tests() -> void:
	var sandbox := 3
	print("== worlds 5-8: the campaign")
	var names := Session.WORLDS.map(func(w: Dictionary) -> String: return str(w.name))
	check(names.slice(4) == ["Wild West", "Pirate Cove", "Sunscorch Desert", "Planet Zorb"], "four new worlds follow Dragon's Roost")
	var all_there := true
	for w in Session.WORLDS.slice(4):
		var m := MapData.load_file(str(w.map))
		all_there = all_there and m != null and (w.levels as Array).size() == 4 and w.has("key")
		for lv in w.levels:
			all_there = all_there and Session.LEVELS.has(lv) and Content.exists(lv)
			all_there = all_there and m.nodes.any(func(n: Dictionary) -> bool: return str(n.get("level", "")) == lv)
	check(all_there, "each has a map with its 4 levels on it, in the level list, and a world key")
	var chain := ["res://maps/dragon_roost.json", "res://maps/wild_west.json", "res://maps/pirate_cove.json",
		"res://maps/sunscorch_desert.json", "res://maps/planet_zorb.json"]
	var piped := true
	for i in chain.size() - 1:
		var here := MapData.load_file(chain[i])
		var there := MapData.load_file(chain[i + 1])
		piped = piped and here.nodes.any(func(n: Dictionary) -> bool: return str(n.get("to", "")) == chain[i + 1])
		piped = piped and there.nodes.any(func(n: Dictionary) -> bool: return str(n.get("to", "")) == chain[i])
	check(piped, "pipes chain the worlds together, both ways (Roost -> West -> Pirate -> Desert -> Zorb)")
	var themed := true
	for th in ["west", "pirate", "desert", "alien"]:
		themed = themed and Art.THEMES.has(th) and Lighting.THEMES.has(th) and Atmosphere.SPECS.has(th) \
			and Music.THEME_TRACK.has(th) and MapData.THEME_GROUND.has(th) and Art.has_sprite("walker_" + _walker_skin(th))
	check(themed, "the four themes have tiles, lighting, particles, music, map ground and their own walkers")
	var keep_stats := Achievements.stats.duplicate()
	var keep_done := Achievements.done.duplicate()
	var keep_progress := Session.stats.duplicate(true)
	var keep_unlocked := Session.unlocked
	Achievements.done.erase("west")
	Achievements.stats.erase("world_west")
	Session.complete_level("res://levels/w5_4.json", [], 0, 30.0)
	check(Achievements.is_done("west"), "clearing 5-4 clears the Wild West (Sheriff in Town: the cowboy hat)")
	Achievements.stats = keep_stats
	Achievements.done = keep_done
	Session.stats = keep_progress
	Session.unlocked = keep_unlocked

	print("== worlds 5-8: enemies")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	world.spawn("bandit", p(0).position + Vector2(320, Tuning.FEET_Y), {"period": 0.5})
	await ticks(150)  # (its first shot waits up to 1.4 s, by its id)
	check(_balls("pellet").size() > 0, "a bandit draws and fires bullets at you")
	await boot(1, sandbox)
	var tw: Entity = world.spawn("tumbleweed", p(0).position + Vector2(500, Tuning.FEET_Y), {})
	var hopped := false
	for i in 60:
		await ticks(1)
		hopped = hopped or tw.velocity.y < -300.0
	check(hopped and not tw.dying, "a tumbleweed bounds along")
	tw.speed = 0.0
	for i in 60:
		await ticks(1)
		if tw.is_on_floor():
			break
	drop_on(0, tw, 30.0)
	await ticks(30)
	check(tw.dying or not tw.alive, "...and a stomp scatters it")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	var pir: Entity = world.spawn("pirate", p(0).position + Vector2(160, Tuning.FEET_Y), {"speed": 0})
	var lunged := false
	for i in 60:
		await ticks(1)
		lunged = lunged or pir.state == 1
	check(lunged, "a pirate lunges at you with its cutlass")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	p(0).place(Vector2(38.5 * Level.TILE, 10.0 * Level.TILE - Tuning.FEET_Y - 2.0), false)
	var shark: Entity = world.spawn("shark", Vector2(40.5 * Level.TILE, 11.0 * Level.TILE), {"range": 1})
	var leapt := false
	for i in 60:
		await ticks(1)
		leapt = leapt or shark.state == 1
	check(leapt and shark.alive, "a shark leaps out of the water at you (and the water doesn't hurt it)")
	await boot(1, sandbox)
	var mum: Entity = world.spawn("mummy", p(0).position + Vector2(300, Tuning.FEET_Y), {"speed": 0})
	await ticks(5)
	drop_on(0, mum, 80.0)
	await ticks(25)
	check(mum.state == 1 and not mum.dying and not mum.harmful, "one stomp only knocks a mummy into a heap")
	p(0).place(Vector2(mum.position.x + 200.0, p(0).position.y), false)
	await ticks(40)
	drop_on(0, mum, 80.0)
	await ticks(25)
	check(mum.dying, "...stomp the heap to finish it")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	world.spawn("cobra", p(0).position + Vector2(260, Tuning.FEET_Y), {"period": 0.5})
	await ticks(60)
	check(_balls("venom").size() > 0, "a cobra rears up and spits venom")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	var blink: Entity = world.spawn("blinker", p(0).position + Vector2(520, Tuning.FEET_Y), {"period": 0.3, "speed": 0})
	var start_x := blink.position.x
	await ticks(150)
	check(absf(blink.position.x - start_x) > 100.0 and absf(blink.position.x - p(0).position.x) < 3.5 * Level.TILE,
		"a blinker teleports right next to you")
	await boot(1, sandbox)
	var tri: Entity = world.spawn("tripod", p(0).position + Vector2(300, Tuning.FEET_Y), {"speed": 0})
	await ticks(5)
	tri.hit("spin", p(0).position.x)
	check(tri.state == 2 and not tri.dying, "a spin trips a tripod over")
	drop_on(0, tri, 80.0)
	await ticks(20)
	check(tri.dying, "...and then you can stomp it")

	print("== worlds 5-8: bosses")
	await boot(1, sandbox)
	p(0).invuln = 99.0
	var bull: Entity = await _wake("boss_bull", 400.0, {"hp": 5})
	check(bull.state != 0, "El Toro wakes when the arena locks")
	bull.state = 1  # trotting
	bull.hurt_t = 0.0
	drop_on(0, bull, 60.0)
	await ticks(20)
	check(bull.hp == 5, "stomping El Toro while he's up just bucks you off")
	bull.state = 4  # dazed after hitting a wall
	bull.timer = 3.0
	bull.hurt_t = 0.0
	drop_on(0, bull, 60.0)
	await ticks(20)
	check(bull.hp == 4, "...but stomp him while he's dazed and it hurts")
	bull.state = 3  # charging
	bull.face = 1.0
	world.spawn("gate", Vector2(bull.position.x + 3.0 * Level.TILE, ground_y()), {"channel": 7, "h": 3})  # a shut gate: a wall
	var dazed := false
	for i in 60:
		await ticks(1)
		dazed = dazed or bull.state == 4
	check(dazed, "a charge into a wall leaves him dazed")

	await boot(1, sandbox)
	p(0).invuln = 99.0
	var cap: Entity = await _wake("boss_captain", 420.0, {"hp": 6})
	cap.state = 1
	cap.timer = 5.0
	drop_on(0, cap, 60.0)
	await ticks(15)
	check(cap.hp == 6 and cap.hat_on, "stomps bounce off Captain Cannonbeard's hat")
	cap.timer = 5.0
	p(0).place(Vector2(cap.position.x, cap.hit_rect().position.y - 200.0), false)
	await ticks(1)
	press(0, InputFrame.DOWN); await ticks(2); press(0, 0)
	await ticks(30)
	check(not cap.hat_on, "a ground pound knocks his hat off")
	drop_on(0, cap, 60.0)
	await ticks(20)
	check(cap.hp == 5 and cap.hat_on, "...then a stomp hurts him (and he finds a new hat)")
	cap.hurt_t = 0.0
	cap.state = 1
	cap.hit("star", p(0).position.x)
	check(not cap.hat_on, "a blaster bolt knocks the hat off too")

	await boot(1, sandbox)
	p(0).invuln = 99.0
	var ph: Entity = await _wake("boss_pharaoh", 300.0, {"hp": 5})
	await ticks(150)
	var lift := ground_y() - ph.position.y
	check(ph.state == 1 or ph.state == 2, "the Pharaoh rises when the arena locks")
	check(lift > 4.0 * Level.TILE and lift < 5.2 * Level.TILE, "...and floats out of a jump's reach (%.1f tiles up)" % (lift / Level.TILE))
	ph.state = 2  # casting: holds still
	ph.timer = 5.0
	drop_on(0, ph, 60.0)
	await ticks(15)
	check(ph.hp == 4 and ph.state == 3, "dropping on him hurts him, and he vanishes")
	await ticks(60)
	check(ph.state == 1 and ph.sprite.visible, "...and reappears elsewhere")

	await boot(1, sandbox)
	p(0).invuln = 99.0
	var ufo: Entity = await _wake("boss_ufo", 0.0, {"hp": 6})
	check(ufo.state == 1 and ground_y() - ufo.position.y > 7.0 * Level.TILE, "the Mothership cruises high")
	ufo.position = Vector2(p(0).position.x, ground_y() - 3.2 * Level.TILE)
	ufo.state = 3  # beaming
	ufo.timer = 3.0
	var y0 := p(0).position.y
	await ticks(20)
	check(p(0).position.y < y0 - 40.0, "its tractor beam lifts players up")
	ufo.state = 3
	ufo.timer = 3.0
	ufo.hurt_t = 0.0
	p(0).place(Vector2(ufo.position.x + 40.0, ufo.hit_rect().position.y - 60.0), false)
	await ticks(15)
	check(ufo.hp == 5, "stomping its dome while it's down low hurts it")
	ufo.hurt_t = 0.0
	ufo.hit("star", ufo.position.x - 100.0)
	check(ufo.hp == 4, "blaster bolts hurt it")

	print("== rebinding and game rules")
	Bindings.clear_all()
	var hud_layout := Hud.new()
	add_child(hud_layout)
	await get_tree().process_frame
	var full_roster: Array[Dictionary] = []
	for slot in 12:
		full_roster.append({"slot": slot, "color": slot})
	hud_layout.roster_cards(full_roster)
	var chips_size: Vector2 = hud_layout._chips.get_combined_minimum_size()
	var chip_height: float = hud_layout._chips.get_child(0).get_combined_minimum_size().y
	check(hud_layout._chips.columns == 6 and hud_layout._chips.get_child_count() == 6 and hud_layout._chips_top.get_child_count() == 6
		and chips_size.y >= chip_height and hud_layout._chips.scale.x <= 1.0 and hud_layout._chips_top.scale.x == hud_layout._chips.scale.x,
		"12 player HUD cards take two rows, P1-P6 along the bottom and P7-P12 along the top, the same size, and fit the window")
	hud_layout.queue_free()
	InputHub._jump_keys_prev.erase(InputHub.KB_A)
	check(not InputHub._new_jump_key_pressed(InputHub.KB_A, []) and
		InputHub._new_jump_key_pressed(InputHub.KB_A, [KEY_W]) and
		not InputHub._new_jump_key_pressed(InputHub.KB_A, [KEY_W]) and
		InputHub._new_jump_key_pressed(InputHub.KB_A, [KEY_W, KEY_SPACE]) and
		not InputHub._new_jump_key_pressed(InputHub.KB_A, [KEY_SPACE]) and
		InputHub._new_jump_key_pressed(InputHub.KB_A, [KEY_SPACE, KEY_W]),
		"switching between bound jump keys creates fresh presses in either order")
	var sampled_buttons := {"raw": Vector3.ZERO}
	var edge_lockstep := Lockstep.new(1, 1, {})
	edge_lockstep.read_device = func(_device: int, _tick: int) -> Vector3: return sampled_buttons.raw
	edge_lockstep._sample(InputHub.KB_A, 1)
	sampled_buttons.raw = Vector3(0.0, 0.0, J | InputFrame.JUMP_RETRIGGER)
	var jump_edge := edge_lockstep._sample(InputHub.KB_A, 2)
	var decoded_jump_edge := InputFrame.decode(J, jump_edge.encode())
	check(jump_edge.just(J) and decoded_jump_edge.held == J and decoded_jump_edge.just(J),
		"alternate-key jump presses survive lockstep input sampling and encoding")
	# Each machine's lead (how far ahead it sends its frames) moves on its own; the frames don't change
	var lead_ls := Lockstep.new(1, 2, {0: 7}, 6)
	var sent: Array = []
	lead_ls.read_device = func(_device: int, _tick: int) -> Vector3: return Vector3(0.5, 0.0, J)
	lead_ls.send_frames = func(t: int, _b: PackedByteArray) -> void: sent.append(t)
	lead_ls.produce(20)
	check(lead_ls.made == 26 and sent.size() == 20, "frames go out `lead` ticks ahead (it starts at the round's delay)")
	lead_ls.lead = 3
	lead_ls.produce(21)
	lead_ls.produce(22)
	lead_ls.produce(23)
	check(lead_ls.made == 26, "a smaller lead sends nothing until the game catches up (a tick less input delay each time)")
	lead_ls.produce(24)
	check(lead_ls.made == 27, "...then one a tick again")
	lead_ls.receive(30, PackedByteArray([1]) + InputFrame.new().encode())
	lead_ls.receive(25, PackedByteArray([1]) + InputFrame.new().encode())
	check(int(lead_ls._margin.get(1, 99)) == 0 and not lead_ls._margin.has(0),
		"how early another machine's frames come is noted (25 at tick 24: just in time); our own aren't")
	var big := InputFrame.make(0, 0.0, 0.0, InputFrame.SIG_THROW | InputFrame.BOT_AIM | J, 1.0)
	var back := InputFrame.decode(0, big.encode())
	check(back.held == big.held and absf(back.yaw - big.yaw) < 0.0001 and absf(big.yaw - 1.0) < TAU / 256.0,
		"bot signals and moves and the camera's turn go over the wire (six bytes a player)")
	check(Bindings.get_binds(InputHub.KB_A, "jump") == [KEY_SPACE, KEY_W] and Bindings.get_binds(InputHub.KB_B, "jump").has(KEY_SEMICOLON)
		and Bindings.get_binds(InputHub.KB_B, "jump").has(KEY_UP), "keyboard 2 works on a small keyboard, and with arrows and a numpad")
	var shared: Array = []
	for action in Bindings.KEY_ACTIONS:
		for k in Bindings.get_binds(InputHub.KB_B, action):
			for other in Bindings.KEY_ACTIONS:
				if Bindings.get_binds(InputHub.KB_A, other).has(k) and not shared.has(k):
					shared.append(k)
	check(shared.is_empty(), "the two keyboards share no keys (%s)" % str(shared))
	check(InputHub._jump_binding_allowed(InputHub.KB_A, KEY_SPACE, false)
		and not InputHub._jump_binding_allowed(InputHub.KB_A, KEY_W, false)
		and InputHub._jump_binding_allowed(InputHub.KB_A, KEY_W, true)
		and InputHub._jump_binding_allowed(InputHub.KB_B, KEY_KP_0, false)
		and not InputHub._jump_binding_allowed(InputHub.KB_B, KEY_UP, false),
		"world-map movement keys stay directional while dedicated jump keys still jump")
	check(Bindings.get_binds(InputHub.KB_A, "pound") == [KEY_CTRL] and
		Bindings.get_binds(InputHub.KB_B, "pound") == [KEY_BRACKETRIGHT],
		"each keyboard has its own ground-pound key")
	check(Bindings.get_binds(InputHub.KB_A, "storage") == [KEY_TAB]
		and Bindings.get_binds(InputHub.KB_B, "storage").has(KEY_KP_MULTIPLY)
		and Bindings.get_binds(0, "storage") == [JOY_BUTTON_BACK]
		and Bindings.BITS["storage"] == InputFrame.STORAGE
		and InputFrame.decode(0, InputFrame.make(0, 0, 0, InputFrame.STORAGE).encode()).just(InputFrame.STORAGE),
		"world-map storage has its own rebindable, network-safe input")
	check(Bindings.BITS["pound"] == InputFrame.POUND
		and InputHub._down_action_mask(true, true) == InputFrame.DOWN
		and InputHub._down_action_mask(true, false) == 0,
		"Ctrl pounds in both modes while S / Down pounds only in 2D")
	var kpage := RebindPage.new(InputHub.KB_A)
	add_child(kpage)
	kpage.sel = Bindings.KEY_ACTIONS.find("jump")
	var fj := InputFrame.make(0, 0.0, 0.0, InputFrame.JUMP)
	kpage.nav(fj)
	check(kpage.waiting == "jump" and kpage.busy(), "picking Jump on the Controls page waits for a key")
	kpage._t = RebindPage.WAIT - 1.0  # (past the moment that ignores the picking press)
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_K
	ev.pressed = true
	kpage._input(ev)
	check(Bindings.get_binds(InputHub.KB_A, "jump") == [KEY_SPACE, KEY_W, KEY_K] and kpage.waiting == "", "...and pressing K adds K to Jump")
	Bindings.add_bind(InputHub.KB_A, "run", KEY_K)
	check(Bindings.clashes(InputHub.KB_A, "run").size() == 1 and Bindings.get_binds(InputHub.KB_A, "run").has(KEY_K)
		and Bindings.get_binds(InputHub.KB_A, "jump").has(KEY_K), "one key on two actions is allowed, and warned about")
	Bindings.add_bind(InputHub.KB_A, "jump", KEY_K)
	check(not Bindings.get_binds(InputHub.KB_A, "jump").has(KEY_K), "pressing a bound key again removes it")
	var mev := InputEventMouseButton.new()
	mev.button_index = MOUSE_BUTTON_LEFT
	mev.pressed = true
	check(Bindings.from_event(InputHub.KB_A, mev) == Bindings.MOUSE + MOUSE_BUTTON_LEFT and
		Bindings.bind_name(InputHub.KB_A, Bindings.MOUSE + MOUSE_BUTTON_LEFT) == "Left click", "mouse buttons can be bound on a keyboard")
	var lt := InputEventJoypadMotion.new()
	lt.device = 0
	lt.axis = JOY_AXIS_TRIGGER_LEFT
	lt.axis_value = 0.9
	var other_pad := InputEventJoypadButton.new()
	other_pad.device = 1
	other_pad.button_index = JOY_BUTTON_A
	other_pad.pressed = true
	check(Bindings.from_event(0, lt) == Bindings.AXIS + JOY_AXIS_TRIGGER_LEFT and Bindings.from_event(0, other_pad) == -1,
		"a pad binds buttons and triggers, and only its own")
	Bindings.reset(InputHub.KB_A)
	check(Bindings.get_binds(InputHub.KB_A, "jump") == [KEY_SPACE, KEY_W], "Reset to defaults puts them back")
	Bindings.set_binds(InputHub.KB_A, "next", [KEY_E, KEY_R])
	Bindings.set_binds(InputHub.KB_A, "spin", [KEY_E])
	check(Bindings.clashes(InputHub.KB_A, "spin").is_empty() and Bindings.clashes(InputHub.KB_A, "spin_map").is_empty()
		and Bindings.clashes(InputHub.KB_A, "next").is_empty(),
		"E on Spin and Next is the menu/play share, not a clash; 2D Spin vs 3D Spin neither")
	check(Bindings.binds_text(InputHub.KB_A, "next") == "R" and Bindings.binds_text(InputHub.KB_A, "prev") == "Q",
		"Fast travel lists R (and Q on Prev), not menu-tab E stacked on the same line")
	Bindings.reset(InputHub.KB_A)
	kpage.queue_free()
	Bindings.clear_all()

	var keep_rules := Session.settings.duplicate()
	Session.settings["player_collision"] = false
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(0, -140), false)
	await ticks(40)
	check(p(1).carrier == null and p(0).carried == null, "with player collision off, you fall right through a friend")
	Session.settings["player_collision"] = true
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(0, -140), false)
	await ticks(40)
	check(p(1).carrier == p(0), "...and with it on (the default) you land on their head")
	Session.settings = keep_rules
	Session.host_rules = {"pvp": true}
	check(Session.rule("pvp") == true and Session.rule("lives") == Session.settings.get("lives", true),
		"online, the host's game rules win over this machine's")
	Session.host_rules = null

	print("== wallets")
	var keep_wallets := Session.wallets.duplicate()
	Session.wallets = {}
	await boot(2, sandbox)
	world.add_coins(3, p(1).position, p(1))
	world.add_coins(2, p(0).position)
	check(Session.coins_of(1) == 3 and Session.coins_of(0) == 0, "coins go to the wallet of whoever grabs them")
	Session.wallets = keep_wallets

	print("== secrets")
	var keep_owned := Session.owned.duplicate(true)
	var keep_w2 := Session.wallets.duplicate()
	Session.owned = {}
	await boot(1, sandbox)
	var gift: Entity = world.spawn("secret_hat", p(0).position + Vector2(160, Tuning.FEET_Y), {"hat": "duck"})
	p(0).place(gift.position + Vector2(0, -20), false)
	await ticks(3)
	check(Session.owns_hat(0, "duck") and Session.hats_for(0).has(Hats.index_of("duck")) and gift.opened,
		"a secret gift gives its finder the hat inside, to keep")
	print("== finds for everyone, and the secret pets")
	Session.owned = {}
	await boot(2, sandbox)
	var gift2: Entity = world.spawn("secret_hat", p(0).position + Vector2(160, Tuning.FEET_Y), {"hat": "duck"})
	p(0).place(gift2.position + Vector2(0, -20), false)
	await ticks(3)
	check(Session.owns_hat(0, "duck") and Session.owns_hat(1, "duck"), "P1 finds a hat: P2 has it too")
	check(Followers.pet_of_code("lazyllama") == 97 and Followers.pet_of_code(" Lazy Llama! ") == 97 and Followers.pet_of_code("AnnaBanana") == 98
		and Followers.pet_of_code("i like lazyllama") < 0 and Followers.pet_of_code("Tiel") < 0 and Followers.pet_of_code("") < 0,
		"a secret pet's name is its code, however it's typed (and no other pet's is)")
	check(not Session.pets_of(0).has(97) and Followers.how_to_meet(97).contains("chat"), "(not met yet: the inventory says how)")
	var met := []
	var hear := func(v: int, fresh: bool) -> void: met.append([v, fresh])
	Net.pet_met.connect(hear)
	Net._chat_times.clear()
	var dev := int(Session.roster[0].device)
	Net.chat_send(dev, "hello")
	Net.chat_send(dev, "LazyLlama")
	await ticks(2)
	check(Session.pets_of(0).has(97) and Session.pets_of(1).has(97) and not Session.pets_of(0).has(98) and met == [[97, true]],
		"\"LazyLlama\" in chat: everyone in the split screen gets it (%s)" % [met])
	Net.chat_send(dev, "annabanana")
	Net.chat_send(dev, "lazyllama")
	await ticks(2)
	check(Session.pets_of(1).has(98) and met == [[97, true], [98, true], [97, false]], "...and AnnaBanana; said again, it's already theirs (%s)" % [met])
	Net.pet_met.disconnect(hear)
	Net._chat_times.clear()
	# An online guest plays the host's collection: what's found goes into its own save as well.
	var keep_f := Session.faith
	var keep_g := Session.greens
	Session.faith = {}
	Session.greens = {}
	Session.owned = {}
	Session.host_stats = {}
	Session.use_host_economy({}, {}, {0: {"hats": ["duck"], "trails": [], "trail": ""}})
	Session.use_host_faith({"fruit": 4})
	Session.use_host_greens({"a": 1})
	Session.faith_add_scroll("res://maps/world_1.json", 1)
	Session.faith_set_bit("fruit", 0)
	Session.add_green("a", 3)
	Session.find_for_all("hats", "duck")
	var in_round := Net.in_round
	Net.in_round = true
	Session.find_for_all("pets", 98)
	Net.in_round = in_round
	Session.host_stats = null
	Session.restore_own_economy()
	Session.restore_own_faith()
	Session.restore_own_greens()
	check(Session.faith_scroll("res://maps/world_1.json", 1) and Session.faith_bit("fruit", 0) and not Session.faith_bit("fruit", 2)
		and Session.has_green("a", 3) and not Session.has_green("a", 1) and Session.pets_of(0).has(98) and Session.pets_of(1).has(98),
		"a guest keeps what's found in the host's game, and only that (%s, %s, %s)" % [Session.faith, Session.greens, Session.owned])
	Session.faith = keep_f
	Session.greens = keep_g
	Session.owned = keep_owned
	Session.wallets = keep_w2
	var vault := {"id": "vault", "type": "level", "cell": [0, 0], "secret": true}
	var m := MapData.load_file("res://maps/world_1.json")
	var keep_medals := Session.stats.duplicate(true)
	Session.stats = {}
	check(not m.is_unlocked(vault), "the Medal Vault stays sealed...")
	for key in Session.LEVELS:
		Session.stats[key] = {"medals": 7, "rescued": 0, "best": 0.0}
	check(m.is_unlocked(vault), "...until every campaign medal is found")
	Session.stats = keep_medals

	print("== speedrun mode")
	Session.speedrun = true
	Session.play_path = ""
	await boot(1, 0)
	check(world.speedrun, "speedrun mode is on for a level started from the lobby")
	await ticks(30)
	check(world.elapsed == 0.0, "...and its clock waits for the first input")
	press(0, RUN, 1.0)
	await ticks(30)
	press(0, 0)
	check(world.elapsed > 0.3 and world._ghost_rec.size() > 5, "...then runs, recording P1's path for a ghost")
	world._show_results()
	check(world.state == World.State.RESULTS and (Session.speedrun_run.splits as Array).size() == 1,
		"finishing records the split")
	await boot(1, 0)
	press(0, InputFrame.BACK); await ticks(2); press(0, 0)
	check(left_to == "res://scenes/world.tscn", "Back restarts the level at once")
	Session.speedrun = false
	Session.speedrun_run = {}

	print("== PvP")
	var keep_pvp := Session.settings.duplicate()
	Session.settings["pvp"] = false
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(50, 0), false)
	await ticks(5)
	press(0, SPIN); await ticks(2); press(0, 0); await ticks(5)
	check(p(1).knock_t == 0.0 and p(1).invuln == 0.0, "with PvP off (the default), a spin doesn't touch a friend")
	Session.settings["pvp"] = true
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(50, 0), false)
	p(1).give("speed")
	p(1).give("jump")
	await ticks(5)
	var x1 := p(1).position.x
	press(0, SPIN); await ticks(2); press(0, 0); await ticks(8)
	check(p(1).knock_t > 0.0 or p(1).position.x > x1 + 40.0, "with PvP on, a spin knocks a friend back")
	check(p(1).powers == (["speed"] as Array[String]) and p(1).invuln > 0.0, "...costing their newest power-up, then they blink")
	check(not p(1).dead, "...but a hit alone never knocks anyone out in a level")
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(0, -150), false)
	await ticks(40)
	check(p(1).carrier == p(0) and p(0).last_hit_by == -1 and p(0).invuln == 0.0,
		"PvP in a level: jumping onto a head stacks, no hit (only rolls and pounds hurt)")
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(0, -260), false)
	await ticks(3)
	press(1, DOWN); await ticks(2); press(1, 0)
	await ticks(50)
	check(p(1).carrier == null and p(0).last_hit_by == 1 and p(0).dizzy_t > 0.0, "...a ground pound onto a head still hits")
	# one landing right beside them: shoved off and stunned with PvP on, just bounced with it off, untouched further out
	for c: Array in [[true, 70.0, true], [true, -70.0, true], [false, 70.0, false], [true, 190.0, false]]:
		Session.settings["pvp"] = c[0]
		await boot(2, sandbox)
		p(0).give("speed")
		await ticks(5)
		var was := p(0).position.x
		p(1).place(p(0).position + Vector2(-float(c[1]), -260), false)
		await ticks(3)
		press(1, DOWN); await ticks(2); press(1, 0)
		var stunned := false
		for i in 60:
			await ticks(1)
			stunned = stunned or p(0).bonk_t > 0.0
		var went := (p(0).position.x - was) * signf(float(c[1]))
		check(stunned == bool(c[2]) and (went > 60.0) == bool(c[2]) and p(0).powers == (["speed"] as Array[String]) and p(1).bonk_t == 0.0,
			"PvP %s, a ground pound landing %d px away: stunned %s, pushed %.0f, nothing lost" % ["on" if c[0] else "off", absf(c[1]), stunned, went])
	Session.settings["pvp"] = true
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(-200, 0), false)
	p(0).give("speed")
	await ticks(5)
	press(1, RUN, 1.0); await ticks(20)
	press(1, RUN | CROUCH, 1.0); await ticks(2); press(1, 0, 1.0)
	await until(func() -> bool: return p(0).last_hit_by == 1, 40)
	check(p(0).last_hit_by == 1 and p(0).powers.is_empty(), "...and so does a roll into them")
	await boot(2, sandbox)
	p(1).place(p(0).position + Vector2(50, 0), false)
	await ticks(5)
	press(0, SPIN); await ticks(2); press(0, 0); await ticks(3)
	p(1).invuln = 0.0
	p(1).die(false)
	check(int(world.pvp_kos.get(0, 0)) == 1, "knocked out soon after a hit: it's the hitter's KO")
	Session.settings = keep_pvp

	print("== Battle")
	await boot(2, BATTLE)
	var mgb: Minigame = world.minigame
	check(mgb != null and mgb.mode == "battle" and Pvp.on(world), "Battle is a minigame with PvP always on")
	var boxes := of_type("item_box")
	check(boxes.size() >= 4, "its arena has item boxes")
	var bx: Entity = boxes[0]
	p(0).place(bx.position + Vector2(0, -10), false)
	await ticks(3)
	check(not p(0).powers.is_empty() or p(0).star_t > 0.0, "an item box hands out a power-up")
	check(bx.wait > 0.0, "...and comes back later")
	p(0).powers.clear()
	p(0).star_t = 0.0
	p(1).powers.clear()
	for i in Minigame.BATTLE_HEARTS:
		p(1).invuln = 0.0
		Pvp.hit(world, p(0), p(1), "spin")
	check(p(1).dead and int(mgb.stocks[1]) == Minigame.BATTLE_STOCKS - 1 and mgb.scores[0] == 1.0,
		"three unshielded hits: a KO, a stock lost and a point for the hitter")
	await ticks(150)
	check(not p(1).dead and int(mgb.hearts[1]) == Minigame.BATTLE_HEARTS, "...and they're back with full hearts")
	mgb.stocks[1] = 1
	p(1).invuln = 0.0
	p(1).die(true)
	await ticks(5)
	check(world.state == World.State.RESULTS and mgb.winners() == ([0] as Array[int]), "the last one with stocks left wins")
	Session.next_powers.clear()  # (the winner's star would carry into the next test)

	print("== Hot Potato")
	await boot(3, POTATO)
	var hp: Minigame = world.minigame
	check(hp.it >= 0 and hp.fuse > 0.0 and of_type("hot_bomb").size() == 1, "Hot Potato: someone starts with the bomb")
	var holder := p(hp.it)
	var other := p((hp.it + 1) % 3)
	await ticks(40)
	other.place(holder.position + Vector2(20, 0), false)
	await ticks(3)
	check(hp.it == other.slot, "touching someone passes it on")
	other.place(holder.position + Vector2(20, 0), false)
	await ticks(3)
	check(hp.it == other.slot, "...but it can't come straight back")
	hp.fuse = 0.03
	await ticks(3)
	check(other.dead and hp.knocked_out.has(other.slot) and hp.it != other.slot and hp.it >= 0,
		"when it blows, the holder's out and someone else gets a new bomb")

	print("== PvP in every minigame")
	for lv in [6, LAVA, DODGE, POTATO, RACE, RUGBY, PAINT_WALLS]:  # (6: King of the Hill)
		await boot(2, lv)
		var off_ok := not Pvp.on(world) or world.minigame.pvp()
		Session.settings["pvp"] = true
		var mg_name: String = world.minigame.mode if world.minigame != null else "?"
		var a := p(0)
		var v := p(1)
		v.invuln = 0.0
		var landed := Pvp.hit(world, a, v, "spin") if Pvp.on(world) else false
		var mates := world.minigame != null and world.minigame.team_game() and Minigame.team_of(0) == Minigame.team_of(1)
		check(off_ok and Pvp.on(world) and (landed or mates), "%s: PvP off by default, and with the PvP rule on, players can fight" % mg_name)
		v.invuln = 0.0
		check(not Pvp.head_landing(world, a, v, false), "%s with PvP on: a jump onto a head still stacks (no attack)" % mg_name)
		Session.settings["pvp"] = false
	await boot(4, RUGBY)
	Session.settings["pvp"] = true
	p(2).invuln = 0.0
	p(1).invuln = 0.0
	check(not Pvp.hit(world, p(0), p(2), "spin") and Pvp.hit(world, p(0), p(1), "spin"), "Rugby with PvP: teammates can't hit each other, the other side can")
	Session.settings["pvp"] = false

	await boot(2, BATTLE)
	p(1).invuln = 0.0
	check(Pvp.head_landing(world, p(0), p(1), false), "Battle: a stomp on a head is still an attack")

	Session.round_rules = {"pvp": false}
	Session.settings["pvp"] = true
	check(not bool(Session.rule("pvp")), "online, the host's rules hold still for the round (a change counts from the next)")
	Session.round_rules = null
	check(bool(Session.rule("pvp")), "...and after it, the host's own settings again")
	Session.settings["pvp"] = false

	print("== Gladiator Waves")
	await boot(1, WAVES)
	var gw: Minigame = world.minigame
	p(0).invuln = 99.0
	await ticks(int(Minigame.WAVE_BREAK * 60.0) + 10)
	check(gw.wave == 1 and gw.wave_left.size() == 3, "the first wave pours in")
	var foe: Entity = gw.wave_left[0]
	foe.hit("star", p(0).position.x)  # (they hunt you now: hit it where it is)
	world.credit_kill(p(0), foe)
	await ticks(20)
	check(float(gw.scores.get(0, 0.0)) >= 1.0, "beating one is a point")
	for e in gw.wave_left:
		e.flip_die(0.0)
	await ticks(5)
	check(gw.wave_t > 0.0, "clear them all and there's a breather before the next wave")

	print("== Laser Tag")
	await boot(2, LASER)
	var ltg: Minigame = world.minigame
	check(p(0).has_power("blaster") and p(1).has_power("blaster") and Pvp.on(world), "Laser Tag: everyone has a Blaster, PvP on")
	p(0).place(Vector2(12.5 * Level.TILE, ltg.floor_y - Tuning.FEET_Y - 2.0), false)  # (open floor between two cover walls)
	p(1).place(Vector2(17.5 * Level.TILE, ltg.floor_y - Tuning.FEET_Y - 2.0), false)
	await ticks(10)
	p(0).facing = 1
	press(0, SPIN); await ticks(2); press(0, 0)
	await ticks(20)
	check(float(ltg.scores.get(0, 0.0)) == 1.0 and p(1).has_power("blaster"), "a tag is a point (and you keep your Blaster)")

	print("== Race")
	await boot(2, RACE)
	var rc: Minigame = world.minigame
	p(1).place(Vector2(world.goal_x + 10.0, world.level.ground_at(world.goal_x) - 30.0), false)
	await ticks(3)
	check(rc.finish == ([1] as Array[int]) and float(rc.scores[1]) == Minigame.RACE_POINTS[0], "first over the line: 10 points")
	p(0).place(Vector2(world.goal_x + 10.0, world.level.ground_at(world.goal_x) - 30.0), false)
	await ticks(5)
	check(world.state == World.State.RESULTS and rc.winners() == ([1] as Array[int]), "everyone in: the winner's the fastest")
	Session.race = true                                               # Race mode: any campaign level, as a race
	await boot(2, 0)
	rc = world.minigame
	check(rc != null and rc.mode == "race" and not world.lives_on, "Race mode: a campaign level becomes a race to its goal")
	p(0).place(Vector2(world.goal_x + 10.0, world.level.ground_at(world.goal_x) - 30.0), false)
	await ticks(3)
	check(rc.finish == ([0] as Array[int]), "...its goal flag is the finish line")
	rc.race_finish(p(1))
	await ticks(5)
	check(world.state == World.State.RESULTS and rc.winners() == ([0] as Array[int]), "...a goal you GRAB counts too (race_finish)")
	Session.race = false
	Session.next_powers.clear()

	print("== Rugby")
	await boot(2, RUGBY)
	var rg: Minigame = world.minigame
	var rball: Entity = of_type("dodgeball")[0]
	check(rg._zones.size() == 2 and Minigame.team_of(0) != Minigame.team_of(1), "Rugby: two end zones, red vs blue")
	p(0).place(rball.position + Vector2(-20, -10), false)
	await ticks(10)
	press(0, GRAB); await ticks(2); press(0, 0); await ticks(2)
	check(rg.held.get(0) == rball, "GRAB picks up the ball")
	p(1).place(p(0).position + Vector2(18, 0), false)
	await ticks(3)
	check(not rg.held.has(0), "an opponent's touch: the carrier drops it")
	await ticks(70)
	p(1).place(Vector2(rball.position.x - 20.0, rball.position.y - 10.0), false)
	await ticks(5)
	press(1, GRAB); await ticks(2); press(1, 0); await ticks(2)
	var zone_left: Rect2 = rg._zones[0].zone()
	p(1).place(Vector2(zone_left.get_center().x, zone_left.end.y - Tuning.FEET_Y - 2.0), false)
	await ticks(3)
	check(rg.team_score[1] == 1 and float(rg.scores[1]) == 1.0, "carrying it into their end zone is a try")
	Session.next_powers.clear()

	print("== power-up stacking")
	await boot(1, sandbox)
	var base_jumps := p(0).max_jumps()
	var base_speed := p(0).speed_mult()
	p(0).give("speed")
	p(0).give("triple_jump")
	p(0).give("parrot")
	check(p(0).powers == (["speed", "triple_jump", "parrot"] as Array[String]) and p(0).power == "parrot",
		"movement power-ups stack instead of replacing each other")
	check(p(0).speed_mult() > base_speed and p(0).max_jumps() == base_jumps + 1 + Tuning.PARROT_FLAPS,
		"...and they all work at once (speed, the extra jump and the parrot's flaps)")
	p(0).give("lasso")
	p(0).give("blaster")
	check(p(0).weapon() == "blaster" and not p(0).has_power("lasso") and p(0).has_power("speed"),
		"spin-button weapons replace each other (the movement ones stay)")
	check(p(0).powers.size() <= Tuning.MAX_POWERS, "there's a cap on how many you hold")
	var held := p(0).powers.size()
	p(0).invuln = 0.0
	p(0).hurt()
	check(p(0).powers.size() == held - 1 and not p(0).has_power("blaster") and not p(0).dead, "a hit takes the newest one first")
	p(0).give("ankh")
	p(0).give("speed")
	p(0).invuln = 0.0
	p(0).die(false)
	check(not p(0).dead and not p(0).has_power("ankh") and p(0).has_power("speed"), "an Ankh anywhere in the stack still saves you")

	await _new_mounts_tests(sandbox)
	await _swim_tests(sandbox)
	await _bubble_bow_tests(sandbox)
	await _chest_tests(sandbox)
	await _costume_and_name_tests(sandbox)
	await _bot_tests(sandbox)
	_save_slot_tests()
	await _trail_tests(sandbox)
	await _new_power_tests(sandbox)
	await _twin_tests(sandbox)
	await _coin_drop_tests(sandbox)
	await _block_pop_tests(sandbox)


## Treasure chests: grab or hit one open; what's inside goes by its tier.
func _chest_tests(sandbox: int) -> void:
	print("== treasure chests")
	await boot(2, sandbox)
	var at := Vector2(8.5 * Level.TILE, ground_y())
	p(0).place(at + Vector2(-20, -2), false)
	p(1).place(Vector2(3.5 * Level.TILE, ground_y() - 2.0), false)
	await ticks(3)
	var wood: Entity = world.spawn("chest", at, {"tier": "wood"})
	var coins := world.coins
	await ticks(3)
	check(not wood.opened, "a chest stays shut when you just walk into it")
	press(0, InputFrame.GRAB)
	await ticks(2)
	press(0, 0)
	check(wood.opened and world.coins >= coins + 10, "Grab opens it: a wooden chest holds coins (%d)" % (world.coins - coins))
	var iron: Entity = world.spawn("chest", at + Vector2(200, 0), {"tier": "iron"})
	iron.hit("spin", iron.position.x - 30.0)
	check(iron.opened and p(0).power != "", "a spin opens one too; an iron chest holds a power-up (%s)" % p(0).power)
	var lives := p(0).lives
	var gold: Entity = world.spawn("chest", at + Vector2(400, 0), {"tier": "gold"})
	gold.hit("pound", at.x)
	check(gold.opened and p(0).lives == mini(lives + 1, Tuning.MAX_LIVES), "a gold chest holds an extra life")
	var keep: Dictionary = Session.owned_of(0).duplicate(true)
	var crystal: Entity = world.spawn("chest", at + Vector2(600, 0), {"tier": "crystal"})
	crystal.hit("throw", at.x)
	var now := Session.owned_of(0)
	check(crystal.opened and (now.hats as Array).size() + (now.trails as Array).size() + (now.get("costumes", []) as Array).size()
		== (keep.hats as Array).size() + (keep.trails as Array).size() + (keep.get("costumes", []) as Array).size() + 1,
		"a crystal chest holds a hat, a trail or a costume to keep (%s)" % str((now.hats as Array) + (now.trails as Array)))
	Session.set_owned(0, keep)
	var a1: Entity = world.spawn("chest", at + Vector2(800, 0), {"tier": "auto"})
	var a2: Entity = world.spawn("chest", at + Vector2(800, 0), {"tier": "auto"})
	var tiers := {}
	for i in 12:
		tiers[world.spawn("chest", at + Vector2(800 + i * 64, 0), {"tier": "auto"}).tier] = true
	check(a1.tier == a2.tier and tiers.size() >= 2, "\"auto\" rolls a tier from the level and the spot: the same every time, varied across spots")


## The Fire Flower, Hammer, Climbing Claws, Jetpack and Coin Magnet, and freeing a sprout into your Pets.
## The "coin_drop" rule: a hit knocks coins out of your wallet; anyone (you too)
## can grab them back after a moment, and they blink away if nobody does.
func _coin_drop_tests(sandbox: int) -> void:
	print("== coin drop")
	await boot(2, sandbox)
	Session.settings["coin_drop"] = false
	Session.add_coins(0, 40 - Session.coins_of(0))
	p(0).give("speed")  # (a hit takes it, not your life)
	p(0).invuln = 0.0
	p(0).hurt()
	await ticks(2)
	check(Session.coins_of(0) == 40 and of_type("loose_coin").is_empty(), "with Coin drop off, a hit keeps your coins")
	Session.settings["coin_drop"] = true
	p(0).give("speed")  # (a hit takes it, not your life)
	p(0).invuln = 0.0
	p(0).hurt()
	await ticks(2)
	var loose := of_type("loose_coin")
	check(Session.coins_of(0) == 30 and loose.size() == 10, "with it on, a hit knocks out a quarter of them (%d out)" % loose.size())
	var xs: Array = loose.map(func(c: Entity) -> float: return c.vel.x)
	check(xs.min() < -100.0 and xs.max() > 100.0, "...fanned out both ways, not in a pile")
	for i in 2:  # (out of reach while they land)
		p(i).invuln = 5.0
		p(i).place(Vector2(30.5 * Level.TILE, ground_y() - Tuning.FEET_Y), false)
	await ticks(90)
	var left := of_type("loose_coin")
	check(left.size() == 10 and left.all(func(c: Entity) -> bool: return absf(c.position.y - ground_y()) < 6.0),
		"...they bounce and settle on the floor")
	var c0: Entity = left[0]
	p(1).invuln = 2.0
	p(1).place(c0.position + Vector2(0, -Tuning.FEET_Y), false)
	var had := Session.coins_of(1)
	await ticks(3)
	check(Session.coins_of(1) > had, "a friend can grab them")
	var mine: Entity = of_type("loose_coin")[-1]
	p(0).invuln = 2.0
	p(0).place(mine.position + Vector2(0, -Tuning.FEET_Y), false)
	had = Session.coins_of(0)
	await ticks(3)
	check(Session.coins_of(0) > had, "...and so can the one who dropped them")
	p(0).place(Vector2(2.5 * Level.TILE, ground_y() - Tuning.FEET_Y), false)
	p(1).place(Vector2(2.5 * Level.TILE, ground_y() - Tuning.FEET_Y), false)
	await ticks(int(Tuning.COIN_DROP_LIFE * 60.0))
	check(of_type("loose_coin").is_empty(), "the rest blink away")
	Session.add_coins(0, 3 - Session.coins_of(0))
	p(0).give("speed")  # (a hit takes it, not your life)
	p(0).invuln = 0.0
	p(0).hurt()
	await ticks(2)
	check(Session.coins_of(0) == 0 and of_type("loose_coin").size() == 3, "with only a few coins, they all spill")
	Session.settings["coin_drop"] = false


## A ? block's item leaves the way it was hit: up from below, down out of the
## bottom from a ground pound (falling), out the far side from a side hit.
## And a chest knocked off its brick falls, then vanishes once opened.
func _block_pop_tests(sandbox: int) -> void:
	print("== ? blocks by hit direction, falling chests")
	await boot(1, sandbox)
	world.level.set_ch(8, 6, "?")
	p(0).place(Vector2(8.5 * Level.TILE, 3.0 * Level.TILE), false)
	await ticks(2)
	press(0, InputFrame.DOWN); await ticks(2); press(0, 0)
	var item: Entity = null
	for i in 60:
		await ticks(1)
		if not of_type("powerup").is_empty():
			item = of_type("powerup")[0]
			break
	check(item != null and item.position.y > 7.0 * Level.TILE, "a ground pound pops the item out the bottom")
	await ticks(60)
	check(item != null and is_instance_valid(item) and absf(item.position.y - ground_y()) < 4.0, "...and it falls to the floor")

	await boot(1, sandbox)
	world.level.set_ch(8, 9, "?")
	p(0).place(Vector2(2.5 * Level.TILE, ground_y() - Tuning.FEET_Y), false)
	world.level.side_bump(Vector2(8.5 * Level.TILE, 9.5 * Level.TILE), 1.0)
	await ticks(40)
	var side := of_type("powerup")
	check(side.size() == 1 and side[0].position.x > 9.5 * Level.TILE, "a side hit pops it out the far side")
	world.level.set_ch(14, 9, "B")
	world.level.side_bump(Vector2(14.5 * Level.TILE, 9.5 * Level.TILE), -1.0)
	await ticks(2)
	check(not world.level.is_solid_cell(Vector2i(14, 9)), "...and a side hit shatters a brick")

	# a ? block its maker filled holds that, every time (the rest keep the cycle)
	await boot(1, sandbox)
	world.level.set_ch(8, 9, "?")
	world.level.block_items[Vector2i(8, 9)] = "jetpack"
	world.level.side_bump(Vector2(8.5 * Level.TILE, 9.5 * Level.TILE), 1.0)
	await ticks(40)
	var held := of_type("powerup")
	check(held.size() == 1 and str(held[0].get("kind")) == "jetpack", "a ? block filled with a jetpack pops a jetpack")
	var round := Level.from_dict(world.level.to_dict(), true)
	check(round.block_items.get(Vector2i(8, 9), "") == "jetpack", "...and the level keeps what it holds when saved")
	round.free()

	await boot(1, sandbox)
	world.level.set_ch(12, 7, "B")
	var chest: Entity = world.spawn("chest", Vector2(12.5 * Level.TILE, 7.0 * Level.TILE), {"tier": "wood"})
	await ticks(20)
	check(absf(chest.position.y - 7.0 * Level.TILE) < 1.0, "a chest sits on its brick")
	world.level.smash_at(Vector2(12.5 * Level.TILE, 7.5 * Level.TILE))
	await ticks(60)
	check(absf(chest.position.y - ground_y()) < 1.0 and not chest.opened, "smash the brick and it falls to the floor, still shut")
	chest.hit("spin", chest.position.x - 20.0)
	await ticks(90)
	check(chest.opened and chest.hit_rect().size == Vector2.ZERO and not chest.get("_base").visible,
		"opening it makes the whole chest pop away")


func _new_power_tests(sandbox: int) -> void:
	print("== the newer power-ups, and pets")
	await boot(1, sandbox)
	var at := Vector2(6.5 * Level.TILE, ground_y() - 2.0)
	var named: Array = ["fire_flower", "hammer", "claws", "jetpack", "magnet"].filter(func(k: String) -> bool:
		return (World.POWER_NAMES.has(k) and (load("res://scripts/entities/pickups.gd").POWER_KINDS as Array).has(k) and MapMenus.POWER_PRICES.has(k)
			and Art.icon("power_" + k) != null))
	check(named.size() == 5, "five new power-ups: named, placeable, sold, and drawn (%s)" % str(named))

	p(0).place(at, false)
	p(0).facing = 1
	p(0).give("fire_flower")
	var wk: Entity = world.spawn("walker", at + Vector2(330, 0), {"speed": 0})
	await ticks(2)
	press(0, InputFrame.SPIN)
	await ticks(1)
	press(0, 0)
	var shot := world.entities.filter(func(e: Entity) -> bool: return e.type == "fire_shot" and e.alive)
	check(shot.size() == 1 and p(0).spin_t <= 0.0, "Fire Flower: Spin throws a fireball instead")
	var bounced := false
	for i in 60:
		await ticks(1)
		if not shot.is_empty() and is_instance_valid(shot[0]) and shot[0].alive and shot[0].vel.y < 0.0:
			bounced = true
		if not is_instance_valid(wk) or not wk.alive or wk.dying:
			break
	check(bounced and (not is_instance_valid(wk) or not wk.alive or wk.dying), "...that bounces along the ground and knocks out an enemy")

	# its lock-on: at whoever's ahead in sight, above you or moving, never through a wall
	for c: Array in [["one in the air", Vector2(300, -190), 0.0], ["one overhead running off", Vector2(220, -150), 170.0]]:
		await boot(1, sandbox)
		p(0).place(at, false)
		p(0).facing = 1
		p(0).give("fire_flower")
		var up: Entity = world.spawn("walker", at + (c[1] as Vector2), {"speed": 0})
		await ticks(2)
		press(0, InputFrame.SPIN)
		await ticks(1)
		press(0, 0)
		var hit := false
		for i in 90:
			if is_instance_valid(up) and up.alive and not up.dying:  # (held up there, as a flyer is)
				up.position = at + (c[1] as Vector2) + Vector2(float(c[2]) * i / 60.0, 0)
			await ticks(1)
			if not is_instance_valid(up) or not up.alive or up.dying:
				hit = true
				break
		check(hit, "Fire Flower locks on to %s" % c[0])
	await boot(1, sandbox)
	p(0).place(at, false)
	p(0).facing = 1
	var hid: Entity = world.spawn("walker", at + Vector2(200, 0), {"speed": 0})
	await ticks(1)
	var hand := p(0).position + Player.FIRE_HAND
	check(Aim2D.target(p(0), hand, null, true).get("enemy") == hid, "...the nearest one ahead it can see")
	p(0).facing = -1
	check(Aim2D.target(p(0), p(0).position + Player.FIRE_HAND * Vector2(-1, 1), null, true).is_empty(), "...not one behind")
	check(not Aim2D.clear(world, hand, hand + Vector2(0, 200)), "...nor one through the floor")

	# up on two bots: the throw (off the head you're on) locks on where you look
	await boot(3, sandbox)
	world._devices[0] = BotBrain.DEVICE
	world._devices[1] = BotBrain.DEVICE + 1
	p(0).place(at, false)
	Stacking.attach(p(1), p(0), 0.0)
	Stacking.attach(p(2), p(1), 0.0)
	p(0).facing = 1
	p(1).facing = -1  # (the one between looks the other way)
	p(2).facing = 1
	var prey: Entity = world.spawn("walker", at + Vector2(330, 0), {"speed": 0})
	await ticks(4)
	check(p(2).stack_drive and StackSync.thrower(p(2), world._devices) == p(1) and StackSync.thrower(p(0), world._devices) == p(1),
		"on top of two bots: one path for the stack, off the head you're on")
	check(p(1).facing == 1 and Aim2D.target(p(1), p(2).position, p(2)).get("enemy") == prey, "...locked on to who you're looking at")
	press(2, InputFrame.GRAB); await ticks(3); press(2, 0)
	var got := false
	for i in 90:
		await ticks(1)
		if not is_instance_valid(prey) or not prey.alive or prey.dying:
			got = true
			break
	check(got, "...and a tap throws you right at them")

	# the lobby's shuffled music
	var heard: Array[String] = []
	Music.play("")
	Music.shuffle(Music.LOBBY)
	for i in Music.LOBBY.size():
		heard.append(Music.current)
		Music._process(1e6)
	var once := {}
	for t in heard:
		once[t] = true
	check(once.size() == Music.LOBBY.size() and Music.LOBBY.all(func(t: String) -> bool: return ResourceLoader.exists(Music.DIR + t + ".ogg")),
		"the lobby's music: every tune once before any comes round again (%s)" % [heard])
	Music.play("meadow")
	Music._process(1e6)
	check(Music.current == "meadow", "...until a stage plays its own")

	await boot(1, sandbox)
	p(0).place(at, false)
	p(0).facing = 1
	p(0).give("hammer")
	var wk2: Entity = world.spawn("walker", at + Vector2(252, 0), {"speed": 0})  # where the arc comes down
	var wk3: Entity = world.spawn("walker", at + Vector2(262, 0), {"speed": 0})
	await ticks(2)
	press(0, InputFrame.SPIN)
	await ticks(1)
	press(0, 0)
	var gone := func(e: Entity) -> bool: return not is_instance_valid(e) or not e.alive or e.dying
	var ok_both := await until(func() -> bool: return gone.call(wk2) and gone.call(wk3), 120)
	check(ok_both, "Hammer: tossed in an arc, it goes through every enemy in its way")
	check(world.level.smash_at(Vector2(-999, -999)) == false, "...and smashes only bricks")

	await boot(1, sandbox)
	p(0).place(at, false)
	p(0).give("jetpack")
	press(0, InputFrame.JUMP)
	await ticks(1)
	press(0, 0)
	await until(func() -> bool: return not p(0).grounded, 30)
	await ticks(8)
	press(0, InputFrame.JUMP)
	await until(func() -> bool: return p(0).jumps_used >= 2, 30)
	await until(func() -> bool: return p(0).velocity.y >= -1.0, 90)  # the double jump tops out...
	await ticks(3)
	var flying := p(0).jet_on and p(0).velocity.y < 0.0
	var low := p(0).position.y
	await ticks(20)
	check(flying and p(0).position.y < low, "Jetpack: keep holding Jump after your jumps and you fly up")
	await until(func() -> bool: return p(0).jet_fuel <= 0.0, 120)
	await ticks(1)
	check(not p(0).jet_on, "...until the fuel runs out")
	press(0, 0)
	await until(func() -> bool: return p(0).grounded, 200)
	await ticks(1)
	check(is_equal_approx(p(0).jet_fuel, Tuning.JET_FUEL), "...and it fills up again on the ground")

	await boot(1, sandbox)
	p(0).place(at, false)
	p(0).give("magnet")
	var coin: Entity = world.spawn("coin", at + Vector2(200, -60))
	var coins := world.coins
	check(await until(func() -> bool: return not is_instance_valid(coin) or not coin.alive, 60) and world.coins == coins + 1,
		"Coin Magnet: coins nearby fly to you")

	await boot(1, sandbox)
	var keep := Session.owned.duplicate(true)
	Session.owned.erase(0)
	p(0).place(at, false)
	var cage: Entity = world.spawn("captive", at + Vector2(60, 0))
	var v: int = cage.variant
	cage.hit("spin", at.x)
	check(Session.pets_of(0).has(v) and Followers.NAMES.size() == Followers.VARIANTS and Followers.VARIANTS >= 58
		and Art.icon("sprout_v%d" % (Followers.VARIANTS - 1)) != null,
		"freeing a sprout adds it to your Pets (%s)" % Followers.NAMES[v])
	# Every cage breaks with a spin or a ground pound, even one wired to a puzzle (2-3's), and a level
	# can say which sprout is inside.
	var wired: Entity = world.spawn("captive", at + Vector2(200, 0), {"channel": 9, "sprout": 17})
	check(wired.variant == 17, "a cage holds the sprout its level picked (%s)" % Followers.NAMES[17])
	wired.hit("pound", at.x)
	check(wired.freed and Session.pets_of(0).has(17), "a ground pound breaks a cage wired to a puzzle too")
	var wired2: Entity = world.spawn("captive", at + Vector2(300, 0), {"channel": 9})
	wired2.hit("spin", at.x)
	check(wired2.freed, "and so does a spin")
	# Anything carried shows where a throw would go: a lifted rock traces the arc tick() will fly.
	var rock: Entity = world.spawn("prop", p(0).position + Vector2(0, Tuning.FEET_Y), {"pic": 1, "kind": "carry"})
	p(0).facing = 1
	rock.lift(p(0))
	var arc: PackedVector2Array = rock.throw_path(1.4)
	check(rock.held_by(p(0)) and arc.size() > 5 and arc[arc.size() - 1].x > p(0).position.x + 100.0
		and arc[0].y < p(0).position.y, "a lifted rock shows its throw arc (%d dots ahead)" % arc.size())
	p(0).facing = -1
	var back: PackedVector2Array = rock.throw_path(1.4)
	check(back.size() > 5 and back[back.size() - 1].x < p(0).position.x, "...and it turns round with you")
	p(0).held_prop = null
	rock.alive = false
	Session.owned = keep


## The Twin Berry: copies of you that take your inputs, pop at a hit, and do your jobs for you.
func _twin_tests(sandbox: int) -> void:
	print("== Twin Berry")
	await boot(1, sandbox)
	var at := Vector2(6.5 * Level.TILE, ground_y() - 2.0)
	p(0).place(at, false)
	p(0).facing = 1
	await ticks(5)
	check(World.POWER_NAMES.has("twin") and (load("res://scripts/entities/pickups.gd").POWER_KINDS as Array).has("twin")
		and MapMenus.POWER_PRICES.has("twin") and Art.icon("power_twin") != null and Sfx.MIX.has("twin_split"),
		"Twin Berry: named, placeable, sold, drawn and heard")
	world.spawn("powerup", p(0).position + Vector2(0, -10), {"kind": "twin"})
	await ticks(3)
	var t: Player = world.twins[0] if world.twins.size() == 1 else null
	check(t != null and t.twin_of == p(0) and p(0).powers.is_empty() and t.position.distance_to(p(0).position) < 70.0,
		"touching a Twin Berry makes a copy of you beside you (not a held power-up)")
	if t == null:
		return
	check(t.modulate.a < 1.0 and t.get_children().any(func(n: Node) -> bool: return n is Player.Tag and not n.visible),
		"...see-through, and without your name tag")
	await ticks(10)
	var x0 := p(0).position.x
	var tx0 := t.position.x
	press(0, 0, 1.0); await ticks(30)
	check(absf((p(0).position.x - x0) - (t.position.x - tx0)) < 1.0 and p(0).position.x - x0 > 50.0,
		"the copy takes your input: it runs right with you (%.1f vs %.1f px)" % [p(0).position.x - x0, t.position.x - tx0])
	press(0, J); await ticks(6)
	check(not p(0).grounded and not t.grounded and t.velocity.y < 0.0, "...and jumps when you do")
	press(0, 0); await until(func() -> bool: return p(0).grounded and t.grounded, 120)
	p(0).give("speed")
	await ticks(1)
	check(t.has_power("speed"), "...and has your power-ups")
	for i in 6:
		p(0).give("twin")
	check(world.twins_of(p(0)).size() == Tuning.MAX_TWINS, "more berries, more copies, up to %d" % Tuning.MAX_TWINS)
	await ticks(40)  # (past the new ones' moment of safety)
	var hit: Player = world.twins[1]
	hit.invuln = 0.0
	hit.hurt()
	await ticks(1)
	check(world.twins.size() == Tuning.MAX_TWINS - 1 and not world.twins.has(hit) and not p(0).dead and p(0).has_power("speed"),
		"a hit pops just that copy (you keep your power-ups)")
	var faller: Player = world.twins[0]
	faller.place(Vector2(faller.position.x, world.level.bounds.end.y + Tuning.FALL_MARGIN + 50.0), false)
	await ticks(1)
	check(not world.twins.has(faller) and world.twins.size() == Tuning.MAX_TWINS - 2, "a copy that falls out pops too")
	# A copy collects for you and stomps for you.
	var c2: Player = world.twins[0]
	var coins := Session.coins_of(0)
	var coin: Entity = world.spawn("coin", c2.position + Vector2(0, -20))
	await ticks(2)
	check((not is_instance_valid(coin) or not coin.alive) and Session.coins_of(0) == coins + 1, "a copy's coin goes in your wallet")
	var wk: Entity = world.spawn("walker", c2.position + Vector2(0, 0), {"speed": 0})
	c2.place(Vector2(wk.position.x, wk.hit_rect().position.y - 140.0), false)
	await until(func() -> bool: return not is_instance_valid(wk) or not wk.alive or wk.dying, 60)
	check(not is_instance_valid(wk) or not wk.alive or wk.dying, "a copy stomps enemies")
	# You go down with a copy left: it carries on as you.
	await ticks(30)
	var left := world.twins.size()
	var heir: Player = world.twins[0]
	var heir_at := heir.position
	p(0).invuln = 0.0
	p(0).powers.clear()
	p(0).hurt()
	check(not p(0).dead and p(0).position.distance_to(heir_at) < 1.0, "knocked out with a copy left: you carry on where it was")
	await ticks(1)
	check(world.twins.size() == left - 1 and not world.twins.has(heir), "...and that copy is used up")
	p(0).die(false)
	await ticks(1)
	check(not p(0).dead and world.twins.is_empty(), "...as long as copies last")
	p(0).die(false)
	check(p(0).dead, "...then you go down as usual")
	await ticks(130)
	p(0).give("twin")
	await ticks(1)
	check(world.twins.size() == 1, "back in, a berry makes a copy again")
	p(0).sit_out()
	await ticks(1)
	check(world.twins.is_empty(), "with you out, your copies go too")

	print("== Twin Berry: plates, the goal, bots, minigames")
	await boot(1, sandbox)
	p(0).place(at, false)
	p(0).give("twin")
	var plate: Entity = world.spawn("plate", Vector2(at.x + 400.0, ground_y()), {"need": 1, "channel": 7})
	world.twins[0].place(Vector2(plate.position.x, plate.position.y - Tuning.FEET_Y - 2.0), false)
	await ticks(20)
	check(plate.on, "a copy standing on a plate presses it")
	await boot(1)
	for i in 3:
		p(0).give("twin")
	await ticks(int(Tuning.TWIN_OFFSCREEN * 60.0) + 30)
	var spread := world.twins.size() == 3
	for a in world.twins:
		for b in world.twins + [p(0)]:
			spread = spread and (a == b or absf(a.position.x - b.position.x) > 20.0)
	check(spread, "three berries at the level start: three copies, standing apart, still there after a while")
	var g: Player = world.twins[0]
	g.place(Vector2(world.goal_x - 5.0, world.level.ground_at(world.goal_x) - 20.0), false)
	await ticks(2)
	check(p(0).finished and absf(p(0).position.x - world.goal_x) > 200.0, "a copy reaching the goal finishes you")
	await boot(2, sandbox)
	world._devices[1] = BotBrain.DEVICE
	p(0).place(at, false)
	p(1).place(at + Vector2(-60.0, 0.0), false)
	await ticks(5)
	var for_you: Entity = world.spawn("powerup", p(1).position + Vector2(0, -10), {"kind": "twin"})
	await ticks(3)
	check(world.twins_of(p(1)).is_empty() and for_you.alive, "a bot leaves a power-up for you while you've none")
	p(0).give("fire")
	for_you.position = p(1).position + Vector2(0, -10)
	await ticks(3)
	check(world.twins_of(p(1)).size() == 1, "...and picks it up, and gets a copy, once you have one")
	var bt: Player = world.twins_of(p(1))[0]
	var bx := bt.position.x
	press(0, RUN, 1.0); await ticks(70); press(0, 0)
	check(bt.position.x > bx + 100.0 and world.twins.has(bt), "...that follows along as the bot does")
	await boot(2, 5)  # (a minigame: copies would muddle its scores)
	p(0).give("twin")
	check(world.twins.is_empty(), "no copies in minigames")

	print("== Twin Berry: determinism")
	var r1 := await _twin_run(sandbox)
	var r2 := await _twin_run(sandbox)
	check(r1[1] > 0 and r1[0] == r2[0], "copies are deterministic: same inputs, same state (%d copies left)" % r1[1])


## Two players with copies mashing scripted inputs: [World.state_values() hash, copies left].
func _twin_run(sandbox: int) -> Array:
	await boot(2, sandbox)
	for i in 2:
		p(i).place(Vector2(6.5 * Level.TILE + i * 90.0, ground_y() - 2.0), false)
		for k in 3:
			p(i).give("twin")
	world.spawn("walker", Vector2(14.0 * Level.TILE, ground_y()), {})
	scripted = func(slot: int, tk: int) -> Vector3:
		var h := hash(slot * 7919 + int(tk / 11))
		var buttons := 0
		if h & 16: buttons |= J
		if h & 32: buttons |= RUN
		if h % 17 == 0: buttons |= SPIN
		return Vector3(float(h % 3 - 1), 0, buttons)
	await ticks(300)
	scripted = Callable()
	return [hash(world.state_values()), world.twins.size()]


## Bots (BotBrain): they follow the first human, warp when left behind, and can be stacked on.
func _bot_tests(sandbox: int) -> void:
	print("== bots")
	await boot(2, sandbox)
	world._devices[1] = BotBrain.DEVICE
	var at := Vector2(6.5 * Level.TILE, ground_y() - 2.0)
	p(0).place(at, false)
	p(1).place(at + Vector2(-60.0, 0.0), false)
	await ticks(10)
	var start := p(1).position.x
	press(0, RUN, 1.0); await ticks(70); press(0, 0)
	check(p(1).position.x > start + 150.0, "a bot follows the first human (%.0f px)" % (p(1).position.x - start))
	await ticks(90)
	check(absf(p(1).position.x - p(0).position.x) < 200.0 and not p(1).dead, "...and stops near them, in line")
	p(1).place(p(0).position + Vector2(-(p(1).bot_warp * Level.TILE + 200.0), -400.0), false)
	await ticks(10)
	check(p(0).position.distance_to(p(1).position) < 300.0, "left far behind, it warps to them")
	p(1).bot_warp = 8
	p(1).place(p(0).position + Vector2(-(9.0 * Level.TILE), -400.0), false)
	await ticks(10)
	check(p(0).position.distance_to(p(1).position) < 300.0, "the warp distance is the bot's own setting")
	p(1).bot_warp = BotBrain.WARP_DEFAULT
	p(1).bot_traits &= ~BotBrain.WARPS
	var far_x := p(0).position.x - (BotBrain.WARP_MAX + 2.0) * Level.TILE
	p(1).place(Vector2(far_x, p(0).position.y - 40.0), false)
	await ticks(10)
	check(p(0).position.distance_to(p(1).position) > 1000.0, "with Warps off, it stays where it is")
	p(1).bot_traits |= BotBrain.WARPS
	await ticks(10)
	await ticks(30)
	Stacking.attach(p(0), p(1), 0.0)
	await ticks(40)
	check(p(0).carrier == p(1), "you can stand on a bot: it stays put as a step")
	Stacking.detach(p(0), Vector2.ZERO)
	p(0).place(p(1).position + Vector2(160.0, -4.0), false)
	await ticks(30)
	Stacking.attach(p(1), p(0), 0.0)
	await ticks(40)
	check(p(1).carrier == p(0), "...and carry one: it doesn't hop off")
	Stacking.detach(p(1), Vector2.ZERO)
	await ticks(20)
	world.lives_on = true  # (bubbles are a lives thing: they drift toward the nearest player and pop on a touch)
	p(0).enter_bubble(p(1).position + Vector2(500.0, -160.0))
	var freed := false
	for i in 180:
		await ticks(1)
		if not p(0).bubble:
			freed = true
			break
	check(freed and not p(0).dead, "a bot goes and pops a teammate's bubble")
	world.lives_on = false
	await ticks(10)

	var keep := Net.lobby.duplicate(true)
	Net.lobby.clear()
	Net.lobby.append({peer = 1, device = InputHub.KB_A, color = 0, ready = false, hat = -1})
	check(Net.add_bot() and Net.lobby.size() == 2 and str(Net.lobby[1].name) == "Bot 1", "the lobby adds a bot")
	check(InputHub.device_name(int(Net.lobby[1].device)) == "Bot", "...shown as a bot")
	check(not Net.all_ready(), "bots don't ready up for you")
	Net.lobby[0].ready = true
	check(Net.all_ready(), "...they're always ready")
	Net.set_bot(1, -1, 5, BotBrain.DEFAULT_TRAITS, 99)
	check(int(Net.lobby[1].bot_warp) == BotBrain.WARP_MAX, "the warp distance stays in range")
	check(Net.remove_bot() and Net.lobby.size() == 1 and not Net.remove_bot(), "...and go again")
	Net.lobby.clear()
	Net.lobby.append_array(keep)


## Save slots: each slot file holds its own progress; an empty one is a fresh game.
func _save_slot_tests() -> void:
	print("== save slots")
	var keep_path := Session.save_path
	var keep := [Session.unlocked, Session.stats.duplicate(true), Session.wallets.duplicate(true), Session.owned.duplicate(true)]
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "unlocked", 5)
	cfg.set_value("progress", "stats", {"res://levels/w1_1.json": {"medals": 5}})
	cfg.set_value("economy", "wallets", {0: 120, 1: 30})
	cfg.save("user://test_slot.cfg")
	Session.save_path = "user://test_slot.cfg"
	Session.load_progress()
	check(Session.unlocked == 5 and int(Session.wallets.get(0, 0)) == 120, "a slot's file loads its own progress")
	Session.save_path = "user://no_such_slot.cfg"
	Session.load_progress()
	check(Session.unlocked == 1 and Session.stats.is_empty() and Session.wallets.is_empty() and Session.owned.is_empty()
		and Session.continue_level() == 0, "an empty slot is a fresh game, starting on World 1")
	check(Session.SLOTS == 4 and Session.DEV_SLOT == 4 and Session.slot_path(2) == "user://save_2.cfg", "three slots and DEV, one file each")
	DirAccess.remove_absolute("user://test_slot.cfg")
	Session.save_path = keep_path
	Session.unlocked = keep[0]
	Session.stats = keep[1]
	Session.wallets = keep[2]
	Session.owned = keep[3]


## Costumes (Costumes.LIST) and player names (Session.tag_of): data checks.
func _costume_and_name_tests(sandbox: int) -> void:
	print("== costumes and names")
	var bad: Array = []
	for c: Array in Costumes.LIST:
		for e: Array in c[3]:
			if not Costumes.GROUPS.has(str(e[0])) or (e.size() > 2 and not Costumes.PATTERNS.has(str(e[2]))):
				bad.append("%s: %s" % [c[0], str(e)])
	var stale: Array[String] = []  # (painted ready in assets/hud_pics: the same as painting them now)
	for id: String in HudArt.all_painted():
		var kept: Image = load(HudArt.BAKED % id) as Image if ResourceLoader.exists(HudArt.BAKED % id) else null
		var now: Image = (HudArt.all_painted()[id] as Callable).call()
		if kept == null or kept.get_data() != now.get_data():
			stale.append(id)
	check(stale.is_empty(), "the HUD's ready-painted pictures are up to date (else run tools/bake_hud_pics.tscn): %s" % str(stale))
	check(Costumes.count() == 75 and bad.is_empty() and Costumes.ids().size() == 75,
		"75 costumes, every part group and pattern known (%s)" % str(bad))
	check(str(Art.atlas().get("chars2d", {}).get("parts", "")) != "" and str(Art.atlas().get("mapchars", {}).get("parts", "")) != "",
		"the figures have parts sheets for costumes")
	var pieces := 0
	var rig := RigModel.new(RigModel.Context.MAP, 1.0)
	add_child(rig)
	_security()
	for id in Costumes.ids():  # every costume's 3D gear builds on a figure
		rig.set_costume(id)
		pieces += rig._gear.size()
	check(pieces > 250, "every costume dresses a 3D figure in real gear (%d pieces in all)" % pieces)
	rig.queue_free()
	await boot(1, sandbox)
	var keep := Session.owned.duplicate(true)
	Session.owned[0] = {"hats": [], "trails": [], "trail": "", "costumes": ["tiger"], "costume": "tiger"}
	p(0).set_costume(Session.costume_of(0))
	var m := p(0).sprite.material as ShaderMaterial
	check(p(0).costume == "tiger" and m.get_shader_parameter(&"costume_on") == true
		and m != SpriteLibrary.material_for(p(0).color), "a worn costume dresses the player's sprite (its own material)")
	var got := Chest.give_wearable(0, 0)
	check(not got.is_empty(), "a crystal chest still finds something to give")
	Session.owned = keep
	check(Session.clean_name("  Zoë the GREAT!!!  ") == "Zo the GREAT" and Session.clean_name("abcdefghijklmnopq").length() == Session.NAME_MAX,
		"names keep printable letters, at most %d" % Session.NAME_MAX)
	Session.roster[0]["name"] = "Turbo"
	check(Session.tag_of(0) == "Turbo" and Session.tag_of(5) == "P6", "a nametag shows the name, else P1")
	Session.roster[0].erase("name")


## Trails: bits dropped behind a moving player (Trail.KINDS, shared with the map's MapTrail).
func _trail_tests(sandbox: int) -> void:
	print("== trails")
	await boot(1, sandbox)
	var drawn: Dictionary = Trail.info().get("kinds", {})
	var missing: Array = MapMenus.TRAILS.keys().filter(func(t: String) -> bool:
		return not Trail.KINDS.has(t) or (t != "afterimage" and not drawn.has(t)))
	check(missing.is_empty() and MapMenus.TRAILS.size() == 78 and Hats.count() == 101,
		"every trail has its bits drawn and its way of moving (%d trails, %d hats; missing %s)"
		% [MapMenus.TRAILS.size(), Hats.count(), str(missing)])
	var at := Vector2(6.5 * Level.TILE, ground_y() - 2.0)
	p(0).place(at, false)
	p(0).set_trail("confetti")
	await ticks(2)
	var tr := p(0).get_node(^"Trail") as Trail
	var n := tr._dots.size()
	p(0).place(at + Vector2(64, 0), false)
	await ticks(2)
	check(tr._dots.size() > n and tr.kind == "confetti", "moving drops a trail's bits behind you")
	await ticks(90)
	check(tr._dots.size() <= n + 1, "...and they fade away")
	p(0).set_trail("comet")
	await ticks(1)
	tr = p(0).get_node(^"Trail") as Trail
	check(tr.kind == "comet" and p(0).get_children().filter(func(c: Node) -> bool: return c is Trail).size() == 1
		and tr.material == Vfx.sheet_material("", true, p(0).color, Vfx.View.CANVAS),
		"a new trail replaces the old one; the comet's in your own look")
	p(0).set_trail("flowers")
	p(0).place(at + Vector2(0, -260), false)
	await ticks(3)
	tr = p(0).get_node(^"Trail") as Trail
	n = tr._dots.size()
	p(0).place(at + Vector2(90, -260), false)
	await ticks(2)
	var aloft := tr._dots.size()
	for i in 120:
		await ticks(1)
		if p(0).grounded:
			break
	await ticks(2)
	check(aloft == n and tr._dots.size() > aloft, "flowers only grow where you stand (none in the air)")
	p(0).set_trail("afterimage")
	await ticks(1)
	tr = p(0).get_node(^"Trail") as Trail
	p(0).place(at + Vector2(200, 0), false)
	await ticks(2)
	check(not tr._dots.is_empty() and tr._dots.back()[3] != null and tr.material == Trail.silhouette_material(),
		"the afterimage leaves copies of your figure")
	p(0).set_trail("")
	await ticks(1)
	check(p(0).get_node_or_null(^"Trail") == null, "and no trail is no trail")


## Bubble Blaster and Bow (both fire with the spin button), and archery targets.
func _bubble_bow_tests(sandbox: int) -> void:
	print("== bubble blaster and bow")
	await boot(1, sandbox)
	p(0).place(Vector2(6.5 * Level.TILE, ground_y() - 2.0), false)
	p(0).facing = 1
	p(0).give("bubbles")
	var wk: Entity = world.spawn("walker", Vector2(9.5 * Level.TILE, ground_y()), {"speed": 0})
	await ticks(5)
	press(0, SPIN)
	await ticks(2)
	press(0, 0)
	var shots := of_type("bubble_shot")
	check(shots.size() == 1 and p(0).spin_t == 0.0, "Bubble Blaster: spin blows a bubble (instead of spinning)")
	var trapped := false
	for i in 90:
		await ticks(1)
		if wk.trapped:
			trapped = true
			break
	check(trapped and not wk.active and not wk.dying, "...an enemy it touches is trapped inside, frozen")
	var bub: Entity = shots[0]
	await ticks(30)
	check(absf(wk.position.y - (bub.position.y + wk.size.y * 0.5)) < 1.0 and bub.position.y < ground_y() - 40.0,
		"...and floats up with the bubble")
	p(0).place(bub.position + Vector2(0, 20), false)
	await ticks(2)
	check((not is_instance_valid(bub) or not bub.alive) and wk.dying and wk.credited, "...popping it beats the enemy")
	var wk2: Entity = world.spawn("walker", Vector2(14.5 * Level.TILE, ground_y()), {"speed": 0})
	var b2: Entity = world.spawn("bubble_shot", Vector2(14.5 * Level.TILE, ground_y() - 20.0), {"dir": 1})
	await ticks(3)
	check(wk2.trapped, "(a second bubble traps another)")
	b2.life = 0.05
	await ticks(4)
	check((not is_instance_valid(b2) or not b2.alive) and not wk2.trapped and not wk2.dying,
		"...unpopped, the bubble bursts and lets it go")
	var plat: Entity = world.spawn("bubble_shot", Vector2(20.5 * Level.TILE, ground_y() - 100.0), {"dir": 1})
	plat.vx = 0.0
	p(0).place(Vector2(20.5 * Level.TILE, ground_y() - 260.0), false)
	var launched := 0.0
	for i in 40:
		await ticks(1)
		launched = minf(launched, p(0).velocity.y)
	check(launched <= Tuning.BUBBLE_BOUNCE * 0.95 and is_instance_valid(plat) and plat.bounces == Tuning.BUBBLE_BOUNCES - 1,
		"an empty bubble is a bouncy platform")
	for e in of_type("bubble_shot"):
		e.alive = false
	await ticks(2)
	p(0).place(Vector2(6.5 * Level.TILE, ground_y() - 2.0), false)
	for i in 5:
		p(0).power_cd = 0.0
		press(0, SPIN)
		await ticks(2)
		press(0, 0)
		await ticks(2)
	check(of_type("bubble_shot").size() == Tuning.BUBBLE_MAX, "only %d bubbles out at once" % Tuning.BUBBLE_MAX)

	await boot(1, sandbox)
	p(0).place(Vector2(6.5 * Level.TILE, ground_y() - 2.0), false)
	p(0).facing = 1
	p(0).give("bow")
	var wk3: Entity = world.spawn("walker", Vector2(13.5 * Level.TILE, ground_y()), {"speed": 0})
	await ticks(5)
	press(0, SPIN)
	await ticks(2)
	press(0, 0)
	var arrows := of_type("arrow")
	check(arrows.size() == 1 and arrows[0].vel.y < 0.0, "Bow: spin shoots an arrow, rising at first")
	for i in 60:
		await ticks(1)
		if not is_instance_valid(wk3) or wk3.dying:
			break
	check(is_instance_valid(wk3) and wk3.dying and wk3.credited, "...it arcs down into an enemy and knocks it out")
	var tg: Entity = world.spawn("target", Vector2(16.5 * Level.TILE, ground_y()), {"channel": 7})
	p(0).place(Vector2(12.5 * Level.TILE, ground_y() - 2.0), false)
	p(0).power_cd = 0.0
	await ticks(3)
	press(0, SPIN)
	await ticks(2)
	press(0, 0)
	var rang := false
	for i in 60:
		await ticks(1)
		if world.channel(7):
			rang = true
			break
	check(rang and tg.hits == 1, "an arrow in a target powers its channel")
	await ticks(120)
	check(world.channel(7), "...for good (latched)")
	p(0).power_cd = 0.0
	cur[0] = Vector3(0, -1, SPIN)
	await ticks(2)
	press(0, 0)
	var lob := of_type("arrow").filter(func(a: Entity) -> bool: return a.stuck <= 0.0)
	check(lob.size() == 1 and absf(lob[0].vel.y - Tuning.ARROW_LIFT_UP) < 60.0, "holding up lobs it high")
	var t_score := 0
	t_score = tg.points_at(tg.hit_rect().get_center())
	check(t_score == 3 and tg.points_at(tg.hit_rect().position) == 1, "a target's bullseye is worth most")


## Swimmable water ("w"): a pool poured onto the sandbox floor, cells 8-15 by 3-9.
func _swim_tests(sandbox: int) -> void:
	print("== swimming")
	await boot(1, sandbox)
	for cy in range(3, 10):
		for cx in range(8, 16):
			world.level.set_ch(cx, cy, "w")
	check(world.level.water.get_cell_source_id(Vector2i(10, 3)) == 0 and world.level.tiles.get_cell_source_id(Vector2i(10, 3)) == -1,
		"water is drawn on its own layer over the players")
	# the pets' three lanes: a dragon over the heads, a dog on the ground; in the water the squid swims under, the dog floats
	var kind_at := func(kinds: Array) -> int:
		return range(Followers.VARIANTS).filter(func(v: int) -> bool: return str(PropModels.PETS[v][2]) in kinds)[0]
	var fl: Followers = world.followers
	fl.add(p(0).position, kind_at.call(MapFollowers.FLY_KINDS), p(0))
	fl.add(p(0).position, kind_at.call(MapFollowers.SEA_KINDS), p(0))
	fl.add(p(0).position, range(Followers.VARIANTS).filter(func(v: int) -> bool:
		return not str(PropModels.PETS[v][2]) in MapFollowers.FLY_KINDS + MapFollowers.SEA_KINDS)[0], p(0))
	p(0).place(Vector2(22.0 * Level.TILE, ground_y() - Tuning.FEET_Y), false)
	await ticks(90)
	var pets: Array = fl._lines[0]
	var g_y := p(0).position.y + Tuning.FEET_Y
	check(absf(pets[0].position.y - (g_y - Followers.SKY_H)) < 8.0 and absf(pets[1].position.y - g_y) < 6.0 and absf(pets[2].position.y - g_y) < 6.0,
		"2D pets: the winged one flies a lane above, the others are on the ground (%s)" % [pets.map(func(q: Node2D) -> int: return roundi(q.position.y - g_y))])
	check(absf(pets[0].position.x - pets[1].position.x) < 4.0 and absf(pets[2].position.x - pets[1].position.x) > 20.0, "...each lane its own file")
	cur[0] = Vector3(1, 0, InputFrame.JUMP)  # (a jump along, then stood still: they land too)
	await ticks(45)
	cur[0] = Vector3.ZERO
	await ticks(90)
	g_y = p(0).position.y + Tuning.FEET_Y
	check(p(0).grounded and absf(pets[1].position.y - g_y) < 6.0 and absf(pets[2].position.y - g_y) < 6.0 and pets[0].position.y < g_y - 60.0,
		"...after a jump the ones on the ground come down with you (%s)" % [pets.map(func(q: Node2D) -> int: return roundi(q.position.y - g_y))])
	p(0).place(Vector2(9.0 * Level.TILE, 7.0 * Level.TILE), false)
	cur[0] = Vector3(1, 0, 0)
	await ticks(100)
	cur[0] = Vector3.ZERO
	await ticks(60)
	var top_y := 3.0 * Level.TILE
	check(p(0).in_water and pets[0].position.y < top_y - 30.0 and absf(pets[2].position.y - top_y - Followers.AFLOAT) < 8.0
		and pets[1].wet and pets[1].position.y > top_y + 25.0,
		"...in water: it flies over it, the walker floats at the top and the sea pet swims under it (%s)" % [pets.map(func(q: Node2D) -> int: return roundi(q.position.y - top_y))])
	# underwater, let go: you hover where you are (you swim back up yourself)
	p(0).place(Vector2(12.0 * Level.TILE, 7.0 * Level.TILE), false)
	p(0).velocity = Vector2.ZERO
	await ticks(20)
	var held_y := p(0).position.y
	await ticks(60)
	check(p(0).in_water and not p(0).surfaced and absf(p(0).position.y - held_y) < 6.0,
		"let go underwater and you stay there: no floating back up (moved %.0f px)" % (p(0).position.y - held_y))
	# at the top: you float, head out
	p(0).place(Vector2(12.0 * Level.TILE, 3.0 * Level.TILE + Tuning.SWIM_PROBE + 20.0), false)
	p(0).velocity = Vector2.ZERO
	await ticks(90)
	var chest := p(0).position.y - Tuning.SWIM_PROBE - 3.0 * Level.TILE
	check(p(0).in_water and p(0).surfaced and absf(chest - Tuning.SWIM_FLOAT) < 8.0 and absf(p(0).velocity.y) < 30.0,
		"at the surface you float, head out (chest %.0f px under)" % chest)
	# hold down: dive, all the way to the bottom
	cur[0] = Vector3(0, 1, 0)
	await ticks(20)
	check(not p(0).surfaced and p(0).velocity.y > Tuning.SWIM_DIVE_SPEED * 0.5, "hold Down to dive (%.0f px/s)" % p(0).velocity.y)
	await ticks(90)
	check(not p(0).dead and p(0).grounded and p(0).in_water, "...down to the bottom (water isn't deadly)")
	# hold up: swim up; on a slant: both ways at once
	cur[0] = Vector3(0, -1, 0)
	await ticks(20)
	check(p(0).velocity.y < -Tuning.SWIM_UP_SPEED * 0.5, "hold up underwater to swim up (%.0f px/s)" % p(0).velocity.y)
	p(0).place(Vector2(10.0 * Level.TILE, 7.0 * Level.TILE), false)
	var at := p(0).position
	cur[0] = Vector3(1, 1, 0)
	await ticks(30)
	check(p(0).position.x > at.x + 20.0 and p(0).position.y > at.y + 20.0, "the stick on a slant swims on a slant")
	# Jump underwater: a stroke the way the stick points (up, let go)
	p(0).place(Vector2(12.0 * Level.TILE, 8.0 * Level.TILE), false)
	p(0).velocity = Vector2.ZERO
	cur[0] = Vector3.ZERO
	await ticks(2)
	press(0, J)
	await ticks(2)
	press(0, 0)
	check(p(0).velocity.y < -200.0 and not p(0).dead, "Jump underwater strokes up (%.0f px/s)" % p(0).velocity.y)
	await ticks(200)
	cur[0] = Vector3(1, 0, RUN)
	var fastest := 0.0
	for i in 30:
		await ticks(1)
		if p(0).in_water:
			fastest = maxf(fastest, absf(p(0).velocity.x))
	press(0, 0)
	check(fastest > 0.0 and fastest <= Tuning.RUN_SPEED * Tuning.SWIM_SPEED + 1.0,
		"moving in water is slower (%.0f px/s)" % fastest)
	p(0).place(Vector2(12.0 * Level.TILE, 4.0 * Level.TILE), false)
	p(0).velocity = Vector2.ZERO
	await ticks(2)
	press(0, J)
	await ticks(2)
	check(p(0).velocity.y < Tuning.SWIM_STROKE * 1.5, "near the surface, Jump leaps out")
	var peak := p(0).position.y
	for i in 40:
		await ticks(1)
		peak = minf(peak, p(0).position.y)
	press(0, 0)
	check(peak + Tuning.FEET_Y < 3.0 * Level.TILE - 40.0, "...clear of the water (feet %.0f px above it)"
		% (3.0 * Level.TILE - peak - Tuning.FEET_Y))
	p(0).place(Vector2(12.0 * Level.TILE, 0.0), false)
	var hit_v := 0.0
	for i in 60:
		await ticks(1)
		if p(0).in_water:
			await ticks(12)
			hit_v = p(0).velocity.y
			break
	check(hit_v > 0.0 and hit_v <= Tuning.SWIM_MAX_FALL + 1.0, "diving in, the water brakes your fall (%.0f px/s)" % hit_v)
	cur[0] = Vector3(0, 1, InputFrame.POUND)
	await ticks(2)
	check(p(0).pound == Player.Pound.NONE and not p(0).air_roll, "no ground pound in water")
	press(0, 0)


## Worlds 5-8 each have their own mount (sandbox: floor row 10, spikes at 30-31, water at 40-43).
func _new_mounts_tests(sandbox: int) -> void:
	print("== worlds 5-8: mounts")
	var kinds: Dictionary = load("res://scripts/entities/mount.gd").KINDS
	var own := true
	for th in ["west", "pirate", "desert", "alien"]:
		var k := str(kinds[th])
		var info: Dictionary = Art.atlas().sprites.get("mount_" + k, {})
		own = own and not k in ["lizard", "yak", "bat"] and Art.icon("mount_" + k) != null \
			and (info.get("anims", {}) as Dictionary).has_all(["idle", "walk", "run", "jump", "flap"])
	check(own and kinds.west == "horse" and kinds.pirate == "turtle" and kinds.desert == "camel" and kinds.alien == "saucer",
		"each new world has its own mount, with its own sprite sheet (horse, turtle, camel, saucer)")

	await boot(1, sandbox)
	await _mount_up("horse", 6)
	check(p(0).mount == "horse", "landing on a mount rides it")
	await ticks(20)
	press(0, InputFrame.GRAB)
	await ticks(2)
	press(0, 0)
	await ticks(40)
	check(p(0).mount == "", "GRAB (the real button) hops off, and you don't land straight back on")
	await _mount_up("horse", 6)
	var w: Entity = world.spawn("walker", Vector2(20.5 * Level.TILE, ground_y()), {"speed": 0})
	press(0, RUN, 1.0)
	var top := 0.0
	for i in 240:
		await ticks(1)
		top = maxf(top, absf(p(0).velocity.x))
		if p(0).position.x > 26.0 * Level.TILE:
			break
	press(0, 0)
	check(p(0).mount == "horse" and top > Tuning.RUN_SPEED * Tuning.YAK_SPEED + 10.0,
		"horse: gallops faster than the yak (%.0f px/s)" % top)
	check((not is_instance_valid(w) or w.dying) and p(0).invuln == 0.0 and p(0).mount == "horse",
		"horse: at a gallop it rams enemies over")

	await boot(1, sandbox)
	await _mount_up("turtle", 36)
	press(0, 0, 1.0)
	await ticks(150)
	var feet := p(0).position.y + Tuning.FEET_Y
	check(not p(0).dead and p(0).mount == "turtle" and p(0).swim and feet > ground_y() and feet < ground_y() + 30.0,
		"turtle: its rider swims out into the water, floating at the surface (feet %.0f px under)" % (feet - ground_y()))
	press(0, J, 1.0)
	var out := false
	for i in 120:
		await ticks(1)
		if p(0).grounded and p(0).position.x > 44.0 * Level.TILE:
			out = true
			break
	press(0, 0)
	check(out and not p(0).dead and p(0).mount == "turtle", "...and jumps off the water onto the far bank")
	var parked: Entity = world.spawn("mount", Vector2(41.5 * Level.TILE, ground_y() - 90.0), {"kind": "turtle"})
	await ticks(90)
	var afloat := true
	for i in 30:
		await ticks(1)
		afloat = afloat and parked.position.y > ground_y() and parked.position.y < ground_y() + 30.0
	check(afloat, "a turtle nobody is riding floats too (instead of going home)")

	# Hit while swimming (a shark's fin): the turtle takes it, and you don't drown at once.
	await boot(1, sandbox)
	var tm := await _mount_up("turtle", 36)
	press(0, 0, 1.0)
	await ticks(150)
	press(0, 0)
	await ticks(10)
	p(0).hurt()
	var knocked := p(0).mount == "" and not p(0).dead and tm.get("rider") == null
	var paddled := false
	var back := -1
	var deepest := 0.0
	for i in 120:
		await ticks(1)
		if p(0).treading_water():
			paddled = true
			deepest = maxf(deepest, p(0).position.y + Tuning.FEET_Y - ground_y())
		if p(0).mount == "turtle":
			back = i + 1
			break
	await ticks(maxi(60 - back, 0))
	check(knocked and paddled and not p(0).dead and deepest < Tuning.BODY_H,
		"turtle: hit while swimming, its rider is knocked off but treads water (head above it: %.0f px under at most), not dead a second later" % deepest)
	check(back > 0 and p(0).mount == "turtle" and p(0).paddle_t == 0.0,
		"...and the turtle paddles back for them, and they climb on again (%.1f s)" % (back / 60.0))
	await ticks(100)  # (past the hit's invulnerability)
	p(0).hurt()
	tm.alive = false  # no turtle to come back this time
	await ticks(int(Tuning.PADDLE_TIME * 60.0) - 30)
	var still := not p(0).dead
	await ticks(60)
	check(still and p(0).dead, "...but with no turtle, treading water only lasts %.0f s before they sink" % Tuning.PADDLE_TIME)

	await boot(1, sandbox)
	await _mount_up("camel", 10)
	press(0, J); await ticks(12)
	for i in Tuning.CAMEL_HOPS:
		press(0, 0); await ticks(3); press(0, J); await ticks(8)
	check(p(0).mount == "camel" and p(0).jumps_used == 1 + Tuning.CAMEL_HOPS and p(0).velocity.y < 0.0,
		"camel: %d extra hops in the air, one per hump" % Tuning.CAMEL_HOPS)
	press(0, 0)
	for i in 120:
		await ticks(1)
		if p(0).grounded:
			break
	p(0).position = Vector2(30.5 * Level.TILE, 9.0 * Level.TILE - Tuning.FEET_Y - 120.0)  # (place() would get you off)
	p(0).velocity = Vector2.ZERO
	await ticks(60)
	check(p(0).grounded and p(0).invuln == 0.0 and not p(0).dead and p(0).mount == "camel"
		and absf(p(0).position.y + Tuning.FEET_Y - 9.0 * Level.TILE) < 4.0, "camel: its tough feet stand on spikes")

	await boot(1, sandbox)
	await _mount_up("saucer", 10)
	press(0, J)
	await ticks(50)
	var y_a := p(0).position.y
	await ticks(50)
	var y_b := p(0).position.y
	check(p(0).mount == "saucer" and not p(0).grounded and absf(y_b - y_a) < 3.0 and ground_y() - y_b > 150.0,
		"saucer: holding jump hovers level in mid-air (%.1f px drift)" % (y_b - y_a))
	await ticks(int(Tuning.SAUCER_HOVER * 60.0) - 50)
	check(p(0).velocity.y > 100.0, "...until its hover runs out (%.1f s a jump)" % Tuning.SAUCER_HOVER)
	press(0, 0)


## Spawns a mount of `kind` on the sandbox floor at cell x and drops P1 onto it.
func _mount_up(kind: String, cx: float) -> Entity:
	var m: Entity = world.spawn("mount", Vector2((cx + 0.5) * Level.TILE, ground_y()), {"kind": kind})
	await ticks(10)
	p(0).place(Vector2(m.position.x, ground_y() - 160.0), false)
	for i in 60:
		await ticks(1)
		if p(0).mount != "":
			break
	await ticks(5)
	return m


func _walker_skin(theme: String) -> String:
	return str(load("res://scripts/entities/walker.gd").SKINS.get(theme, ""))


func _looks_tests() -> void:
	print("== looks")
	check(Session.look(13).metallic == 1.0 and Session.look(18).roughness == Session.METAL_ROUGHNESS
		and Session.look(3).metallic == 0.0 and Session.look_name(20) == "Rose Gold",
		"the colours are preset looks: Gold, Silver, Bronze and Rose Gold are metal")
	check(float(SpriteLibrary.material_for(13).get_shader_parameter(&"metallic")) == 1.0
		and float(SpriteLibrary.material_for(3).get_shader_parameter(&"metallic")) == 0.0,
		"Gold's material shades it as metal, Yellow's as paint")
	var own := Session.COLORS.size()
	Session.set_custom_look(own, {color = Color(0.2, 0.9, 0.4), metallic = 7.0, roughness = -1.0, emissive = 9.0,
		name = "A look name far too long"})
	var l := Session.look(own)
	check(l.metallic == 1.0 and l.roughness == 0.0 and l.emissive == 2.0 and str(l.name).length() == 16,
		"a player's own look is clamped as it comes in (from the network or a save)")
	var m := SpriteLibrary.material_for(own)
	Session.set_custom_look(own, {color = Color(1, 0, 0), name = "Red Too"})
	check(m.get_shader_parameter(&"mid") == SpriteLibrary.palette(Session.look(own))[3]
		and Session.look_color(own) == Color(1, 0, 0) and Session.look_name(own) == "Red Too",
		"changing a look recolours its material in place, with its colour and name")
	var lm := SpriteLibrary.look_material(Session.look(13))
	check(m.get_shader_parameter(&"mid") == SpriteLibrary.palette(Session.look(own))[3]
		and lm.get_shader_parameter(&"metallic") == 1.0, "a look editor preview material leaves the shared ones alone")
	await boot(2)
	m = SpriteLibrary.material_for(own)  # (a level restyles its players into its own style as it starts: the material then)
	check(p(0).sprite.sprite_frames == p(1).sprite.sprite_frames and p(0).sprite.material != p(1).sprite.material
		and p(0).sprite.scale == Vector2.ONE / SpriteLibrary.sheet_scale(),
		"every player shares one set of frames (double resolution, drawn at half scale); the look is the material")
	p(1).set_color(own)
	p(1).set_hat(Hats.index_of("tophat"))
	await ticks(2)
	var h := Hats.head_2d(p(1).sprite.animation, p(1).sprite.frame)
	var hat := p(1)._hat_sprite
	check(p(1).sprite.material == m and hat.material == null and hat.scale == Vector2.ONE * SpriteLibrary.sheet_scale()
		and is_equal_approx(hat.position.y / SpriteLibrary.sheet_scale(), h.y - SpriteLibrary.FRAME * 0.5),
		"a player in their own look; the hat keeps its own colours and still sits on the head")
	var face := Hud.portrait(own)
	check(face != null and face.get_width() == int(SpriteLibrary.PORTRAIT.size.x * SpriteLibrary.sheet_scale()),
		"the HUD portrait is baked in the look (an ordinary texture for cards and toasts)")
	var marks := p(1).get_children().filter(func(c: Node) -> bool: return &"_shown_color" in c)
	Session.set_custom_look(own, {color = Color(0, 0, 1), name = "Blue Too"})
	await get_tree().process_frame
	await get_tree().process_frame
	check(marks.size() == 1 and marks[0]._shown_color == Color(0, 0, 1) and Hud.portrait(own) != face,
		"one look of their own changed for another redraws the name tag and the HUD portrait")
	Session.custom_looks.erase(own)
	await _rig_tests()


func _rig_tests() -> void:
	print("== 3D player models")
	var d := RigModel.data()
	check(not d.is_empty() and (d.prims as Array).size() == 18 and d.anims.has("triple_jump") and d.anims.has("crawl"),
		"the rig file has the mannequin's 18 capsules and every animation")
	check(not RigModel.wanted(), "headless (the tests) never draws 3D players")
	var rig := RigModel.new()
	var a: Array = d.anims.walk
	rig.pose("walk", 3, 0.5)
	var f3: PackedVector3Array = d.frames[int(a[0]) + 3]
	var f4: PackedVector3Array = d.frames[int(a[0]) + 4]
	check(rig._parts.size() == 18 and rig._skeleton.get_bone_pose_position(6).is_equal_approx(f3[12].lerp(f4[12], 0.5)),
		"a rig poses from the same frames as the sprites, blending between them")
	rig.set_look(13)
	check(rig._body.material_override == RigModel.material(13, RigModel.Context.LEVEL)
		and float(rig._body.material_override.get_shader_parameter(&"metallic")) == 1.0
		and rig._body.material_override.next_pass.next_pass != null, "...in the look, with an ink and a rim outline")
	check(rig._body.mesh.get_surface_count() == 1 and rig._skeleton.get_bone_count() == 18
		and rig._skeleton.get_bone_pose_position(6).is_equal_approx(f3[12].lerp(f4[12], 0.5)),
		"...drawn as one mesh, its capsules on bones that take the pose")
	rig.free()
	await boot(2)
	var stage := RigStage.new(world)
	world.add_child(stage)
	await ticks(3)
	var view := stage.view_of(p(1))
	check(view != null and view.get_parent() == p(1).sprite and p(1).sprite.self_modulate.a == 0.0
		and (stage._rigs[p(1)].rig as RigModel).color == p(1).color,
		"in a level each player's figure is drawn from the rig stage onto their sprite (which only picks the frames)")
	Session.settings["models"] = "auto"
	RigModel.watch_start()
	var slow := false
	for i in 300:
		slow = slow or RigModel.watch(1.0 / 30.0)
	check(slow and Session.rig_fallback and not RigModel.wanted(), "Auto: running slow with them switches to the sprites")
	stage.fall_back()
	await ticks(2)
	check(p(1).sprite.self_modulate.a == 1.0 and p(1).sprite.get_node_or_null("RigView") == null,
		"...everyone at once, back to their sprites")
	Session.set_setting("models", "3d")
	RigModel.watch_start()
	slow = false
	for i in 300:
		slow = slow or RigModel.watch(1.0 / 30.0)
	check(not slow and not Session.rig_fallback, "choosing a model setting measures afresh; \"3D\" never falls back")
	SettingsRows.group = "graphics"  # (the Graphics page)
	SettingsRows.change(SettingsRows.GRAPHICS_KEYS.find("models"), 1)
	SettingsRows.group = "settings"
	check(Session.settings.models == "pixel" and SettingsRows.value_text("models") == "Pixel", "Settings steps through Auto / 3D / Pixel")
	Session.settings["models"] = "auto"
	var mp := MapPlayer.new()
	mp.setup(0, 18)
	mp.use_rig(true)
	check(mp.rig != null and mp.rig.get_parent() == mp.sprite and mp.sprite.layers == 0 and mp.rig.color == 18,
		"on the world map the figure stands in the 3D world itself (the billboard hidden)")
	mp.use_rig(false)
	check(mp.rig == null and mp.sprite.layers == 1, "...and the billboard comes back without it")
	mp.free()
	# live: Models and Art apply mid-level
	var was_persist: bool = Session.persist
	Session.persist = false
	Session.set_setting("models", "3d")
	await ticks(2)
	var stages := world.get_children().filter(func(c): return c is RigStage and not c.is_queued_for_deletion())
	check(stages.size() == (1 if RigModel.wanted() else 0), "Models to 3D mid-level: the figures come in at once (wherever they can be drawn)")
	if stages.is_empty():
		world.add_child(RigStage.new(world))  # (headless never wants models: one by hand, for the setting to take out)
		await ticks(2)
	Session.set_setting("models", "pixel")
	await ticks(2)
	stages = world.get_children().filter(func(c): return c is RigStage and not c.is_queued_for_deletion())
	check(stages.is_empty() and p(1).sprite.self_modulate.a == 1.0, "...and to Pixel: back to the sprites at once")
	var was_art = Session.settings.get("art_style", "ink")
	Session.set_setting("art_style", "pixel" if str(was_art) != "pixel" else "ink")
	await ticks(2)
	var stale := 0
	var swapped := 0
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is AnimatedSprite2D and n.has_meta(&"sheet"):
			if (n as AnimatedSprite2D).sprite_frames == Art.frames(str(n.get_meta(&"sheet"))):
				swapped += 1
			else:
				stale += 1
	check(stale == 0 and world._art_backdrop.size() > 0, "Art mid-level: every sprite and the backdrop in the other style (%d swapped)" % swapped)
	Session.set_setting("art_style", was_art)
	Session.settings["models"] = "auto"
	Session.persist = was_persist


func _lives_tests() -> void:
	print("== lives and bubbles")
	Session.settings["lives"] = true
	Session.new_game()
	await boot(2)
	check(world.lives_on and p(0).use_lives and p(0).lives == Tuning.START_LIVES, "everyone starts with %d lives" % Tuning.START_LIVES)
	p(1).die(true)
	check(p(1).lives == Tuning.START_LIVES - 1 and not p(1).out, "a knock-out costs a life")
	await ticks(int(Tuning.DEATH_TIME * 60.0) + 4)
	check(p(1).bubble and p(1).dead and world._wipe_t == 0.0, "...and you come back in a bubble")
	await ticks(200)
	check(p(1).bubble and p(1).position.distance_to(p(0).position) < 160.0, "the bubble drifts over to a teammate (%.0f px)" % p(1).position.distance_to(p(0).position))
	for i in 3:
		press(0, J); await ticks(14); press(0, 0); await ticks(30)
		if not p(1).bubble:
			break
	check(not p(1).dead and not p(1).bubble and p(1).invuln > 0.0, "jumping into a bubble pops it")
	await ticks(60)
	press(1, InputFrame.PREV); await ticks(2); press(1, 0)
	check(p(1).bubble and p(1).lives == Tuning.START_LIVES - 1, "LB / Q hides you in a bubble for free")
	press(0, InputFrame.PREV); await ticks(2); press(0, 0)
	check(not p(0).bubble, "...but not the last one standing")

	# 1-ups
	var lives: int = p(0).lives
	world.coin_meter = Tuning.COINS_PER_LIFE - 1
	world.add_coins(1, p(0).position, p(0))
	check(p(0).lives == lives + 1 and p(1).lives == Tuning.START_LIVES and world.coin_meter == 0,
		"every %d coins is a 1-up for the whole team" % Tuning.COINS_PER_LIFE)
	p(0).stomp_chain = Tuning.STOMP_1UP - 1
	p(0).stomp_bounce()
	await ticks(1)
	check(p(0).lives == lives + 2, "the %dth stomp in a row is a 1-up" % Tuning.STOMP_1UP)

	# the whole team down: retry at the checkpoint, lives kept
	var cp: Vector2 = world.level.spawn + Vector2(4.0 * Level.TILE, 0.0)
	world._checkpoint_pos = cp
	var keep: int = p(0).lives
	p(0).die(false)
	await ticks(1)
	check(world._wipe_t > 0.0, "everyone down at once: Too bad!")
	await ticks(int(Tuning.WIPE_TIME * 60.0) + 5)
	check(left_to == "res://scenes/world.tscn" and Session.retry.get("key") == world.level_key, "...then the level restarts")
	check(Session.lives_of(0) == keep - 1 and Session.lives_of(1) == Tuning.START_LIVES, "lives carry into the retry")
	await boot(2)
	check(absf(p(0).position.x - cp.x) < 120.0 and Session.retry.is_empty(), "the retry starts at the checkpoint")

	# out of lives: sit out; everyone out: game over
	p(1).lives = 1
	p(1).die(true)
	check(p(1).out and p(1).lives == 0, "losing your last life puts you out")
	await ticks(int(Tuning.DEATH_TIME * 60.0) + 4)
	check(p(1).out and not p(1).bubble and not p(1).visible, "...and you sit out the rest of the level")
	p(0).lives = 1
	p(0).die(true)
	await ticks(int(Tuning.WIPE_TIME * 60.0) + 5)
	check(world.state == World.State.RESULTS and world._game_over, "everyone out of lives: game over")
	await ticks(int(Tuning.GAME_OVER_TIME * 60.0) + 5)
	check(left_to != "" and left_to != "res://scenes/world.tscn" and Session.lives.is_empty(),
		"game over goes back (to %s) with lives reset" % left_to.get_file())

	# a player out after a retry stays out; clearing the level brings them back
	Session.lives = {0: 3, 1: 0}
	await boot(2)
	check(p(1).out and not p(0).out and p(0).lives == 3, "a player out of lives stays out on the next try")
	var rcoins := world.entities.filter(func(e: Entity) -> bool: return e.type == "light_coin" or e.type == "dark_coin")
	check(world.level.width < 24 or rcoins.size() >= 2, "Light and Dark coins placed in a level without any (%d)" % rcoins.size())
	var keep_faith: Dictionary = Session.faith.duplicate(true)
	Session.faith["burden"] = {0: [0, 0]}
	var keep_realm := Session.level_realm
	Session.level_realm = ""  # (no version all round: only their own sides)
	check(world.realm_coin_for(p(0), true) and not world.realm_coin_for(p(0), false) and world.realm_coin_for(p(1), false)
		and not world.realm_coin_for(p(1), true), "...a burdened player takes Dark ones, a player of Light the Light ones")
	Session.level_realm = keep_realm
	Session.faith["clock"] = 0.5
	Session.day_tick(Session.DAY_LENGTH * 0.4)
	check(Session.is_night() and absf(Session.day_clock() - 0.9) < 0.001 and Session.clock_text().begins_with("9:3") and Session.clock_text().ends_with("PM"),
		"the day goes by: night at %s" % Session.clock_text())
	Session.faith = {}
	p(1).last_hit_by = 0
	p(1).last_hit_t = 1.0
	world.on_player_down(p(1))
	check(Session.faith_burdened(0), "knocking a friend out in a level: a sin (hurting others)")
	world.faith_deed(p(0), true, "")
	check(Session.faith_deeds(0)[0] == 1, "...and good deeds count in levels too")
	Session.faith = {}
	world._carry_t.clear()
	p(0).carried = p(1)
	p(0).velocity.x = 300.0
	for i in 250:
		world._deeds_tick(1.0 / 60.0)
	p(0).carried = null
	check(Session.faith_deeds(0)[0] == 1, "carrying a friend along a while: a good deed (%s)" % str(Session.faith_deeds(0)))
	world._neglect_t[1] = -1e9
	p(1).bubble = true
	for i in 30:
		world._deeds_tick(1.0)
	p(1).bubble = false
	check(not Session.faith_burdened(0), "...a friend in a bubble on purpose isn't neglected")
	check((Lighting.realm() in ["light", "dark"]) == (world.level.width >= 24 and world.level.minigame.is_empty()),
		"a level from the lobby has its version by the clock (%s)" % Lighting.realm())
	Session.settings["experimental"] = false
	var c_off := Session.day_clock()
	Session.day_tick(600.0)
	Session.faith["clock"] = 0.95
	check(Session.day_clock() == 0.95 and not Session.is_night() and c_off == c_off,
		"the Experimental rule off: no clock, no night (nor the rest of the update)")
	Session.settings["experimental"] = true
	check(Sins.kind("thank you so much!") and Sins.kind("God bless") and not Sins.kind("thanks idiot") and not Sins.kind("hello"),
		"kind words in chat are a good deed")
	Session.faith = keep_faith
	world._save_lives(true)
	check(Session.lives_of(1) == Tuning.START_LIVES, "...and rejoins with full lives after the level")
	var keep_from := Session.from_map
	Session.from_map = true
	world._save_lives(true)
	Session.from_map = keep_from
	check(Session.lives_of(1) == 0 and Session.lives_of(0) == 3,
		"...but back to an island, with none: a dark bubble at the chapel there (%d)" % Session.lives_of(1))
	Session.lives = {0: 3, 1: Tuning.START_LIVES}
	# the Infinite lives rule: a knock-out never costs one, even the last
	p(0).lives = 1
	Session.settings["infinite_lives"] = true
	p(0).die(true)
	Session.settings["infinite_lives"] = false
	check(p(0).lives == 1 and not p(0).out, "with the Infinite lives rule a knock-out costs nothing, even your last life")
	Session.new_game()
	Session.settings["lives"] = false


## Coin kinds in a level (CoinKinds): looks by cell, a red coin's five, a blue switch's set and its 1-UP, ten green
## coins and the green crown they bring out; and the shipped levels' green and blue coins.
func _coin_kinds_tests() -> void:
	print("== coin kinds")
	await boot(1, 3)
	var e1: Variant = world._create({"type": "coin", "x": 11, "y": 5})
	var e2: Variant = world._create({"type": "coin", "x": 11, "y": 5})
	check(e1.look == e2.look and e1.look == CoinKinds.ordinary(11, 5) and e1.n == CoinKinds.value(e1.look),
		"a level's coin takes its look from its cell, the same every time (%s)" % e1.look)
	var dropped: Variant = world.spawn("coin", Vector2(12345, 64 * 5))
	var red_ok := true
	for x in 60:
		red_ok = red_ok and CoinKinds.ordinary(x, 3, false) != CoinKinds.RED
	check(dropped.look in CoinKinds.LOOKS and red_ok, "a coin spawned mid-game is never red")
	for e: Variant in [e1, e2, dropped]:
		e.alive = false
	await ticks(1)
	var c0 := world.coins
	world.spawn("red_coin", p(0).position + Vector2(0, -10))
	await ticks(3)
	check(world.coins == c0 + CoinKinds.RED_VALUE, "a red coin adds 5 to the coin counter (%d)" % (world.coins - c0))

	# blue coins: outlines until their switch; the whole set in time is a 1-UP
	var here := p(0).position + Vector2(0, -10)
	var b1: Variant = world.spawn("blue_coin", here, {"set": 3})
	var b2: Variant = world.spawn("blue_coin", here, {"set": 3})
	await ticks(3)
	check(b1.alive and b2.alive and not b1.on, "a blue coin's outline can't be taken before its switch")
	var sw: Variant = world.spawn("blue_switch", p(0).position + Vector2(400, 0), {"set": 3, "time": 4})
	var lives0: int = p(0).lives
	sw.press()
	check(b1.on and b2.on and world.hud.blue_timer_text() != "", "pressing the blue switch turns its coins real, the countdown on the HUD")
	await ticks(3)
	check((not is_instance_valid(b1) or not b1.alive) and (not is_instance_valid(b2) or not b2.alive) and sw.done and p(0).lives == lives0 + 1,
		"taking them all in time: a 1-UP (lives %d -> %d)" % [lives0, p(0).lives])
	var b3: Variant = world.spawn("blue_coin", p(0).position + Vector2(600, -200), {"set": 4})
	var sw2: Variant = world.spawn("blue_switch", p(0).position + Vector2(800, 0), {"set": 4, "time": 1})
	sw2.press()
	await ticks(75)
	check(b3.alive and not b3.on and sw2.on_t == 0.0 and not sw2.done and world.hud.blue_timer_text() == "",
		"time up: the ones left go back to outlines and the switch pops up for another go")

	# ten green coins: counted per level and saved; the tenth brings out the green crown there
	for own: Variant in of_type("green_coin"):  # (the level's own hidden ten: out of the way, so only these count)
		own.alive = false  # (as a taken pickup: the world clears it)
	await ticks(1)
	var place := world.green_place()
	Session.greens.erase(place)
	var crowns0 := Session.crowns_total()
	var greens: Array[Entity] = []
	for n in range(1, 11):
		greens.append(world.spawn("green_coin", p(0).position + Vector2(-900 - n * 50, -300), {"n": n}))
	world._show_totals()
	check(world.greens_total == 10 and world.hud.greens_text() == "0/10",
		"a level counts its green coins, on the HUD (%d, %s)" % [world.greens_total, world.hud.greens_text()])
	for gi in greens.size():  # (by index: a taken coin is freed, and freed ones all compare equal)
		greens[gi].position = p(0).position + Vector2(0, -10)
		await ticks(2)
		if gi == 8:
			check(Session.green_count(place) == 9 and of_type("medal").filter(func(m: Variant) -> bool: return m.n == 4).is_empty(),
				"nine green coins: counted and saved, no crown yet (%d)" % Session.green_count(place))
	check(Session.green_count(place) == 10 and world.green_found() == 10, "all ten green coins found and saved")
	await ticks(10)
	for m: Variant in of_type("medal"):  # (it pops out just over their head: they reach up, as for a coin)
		if m.n == CoinKinds.GREEN_CROWN:
			m.position = p(0).position + Vector2(0, -10)
	await ticks(4)
	check(Session.has_green_crown(place) and Session.crowns_total() == crowns0 + 1,
		"the tenth brings out the green crown right there, and taking it adds to the crowns (%d -> %d)" % [crowns0, Session.crowns_total()])
	check(Art.crown_sheet(CoinKinds.GREEN_CROWN) == "medal_4", "the green crown has its own look")
	Session.greens.erase(place)
	p(0).cheer_t = 0.0

	# a level's verse scrolls: counted on the HUD, held up by whoever finds one, kept for good
	for own: Variant in of_type("scroll"):
		own.alive = false
	await ticks(1)
	var faith0: Dictionary = Session.faith.duplicate(true)
	Session.faith.erase("scrolls")
	world.scrolls_total = 0
	world.scrolls_run = 0
	var rolls: Array[Entity] = []
	for n in [1, 2]:
		rolls.append(world.spawn("scroll", p(0).position + Vector2(-900 - n * 50, -300), {"n": n}))
	check(range(2).all(func(i: int) -> bool: return (rolls[i].sprite as AnimatedSprite2D).animation == VerseWax.anim(MapFaith.level_place(world.level_key, i + 1))),
		"a level's scrolls wear their own verses' wax stamps")
	world._show_totals()
	check(world.hud._gifts.text == Session.faith_gifts(), "...and the fruit and armor found, by the scrolls (%s)" % world.hud._gifts.text)
	check(world.hud.scrolls_text() == "0/2", "a level counts its verse scrolls, on the HUD (%s)" % world.hud.scrolls_text())
	rolls[1].position = p(0).position + Vector2(0, -10)
	await ticks(2)
	check(world.hud.scrolls_text() == "1/2" and world.has_scroll(2) and not world.has_scroll(1) and p(0).cheer_t > 0.0
		and (place == "" or Session.faith_scroll(place, 1)), "a scroll found is held up, counted and kept (%s, %s)" % [world.hud.scrolls_text(), place])
	p(0).cheer_t = 0.0
	Session.faith = faith0
	var verses := {}
	for i in Session.WORLDS.size():
		for k in Session.ISLE_SCROLLS:
			verses[MapFaith.scroll_verse(MapFaith.isle_scroll(i, k))[1]] = true
	check(verses.size() == Session.WORLDS.size() * Session.ISLE_SCROLLS, "every island scroll has a verse of its own (%d)" % verses.size())
	var mute := ""
	for l in Session.LEVELS:
		for k in Session.LEVEL_SCROLLS:
			var v := MapFaith.level_verse(l, k + 1)
			verses[v[1]] = true
			if Voice.clips(MapFaith.verse_aloud(v), []).is_empty():
				mute += " " + str(v[1])
	check(verses.size() == Scripture.VERSES.size() + Scripture.MORE.size() and mute == "",
		"between them the scrolls tell every verse in the game, each with its recording (%d%s)" % [verses.size(), mute])

	# each verse's wax stamp: its own colour, the same one wherever its scroll is, and its neighbours' all different
	var stamps := {}   # verse -> its colour
	var odd: Array[String] = []
	var note := func(v: Array, place_n: int) -> int:
		var w := VerseWax.index(place_n)
		if stamps.get(v[1], w) != w:
			odd.append("%s changes" % v[1])
		stamps[v[1]] = w
		return w
	for i in Session.WORLDS.size():
		var six := {}
		for k in Session.ISLE_SCROLLS:
			var at := MapFaith.isle_scroll(i, k)
			six[note.call(MapFaith.scroll_verse(at), MapFaith.scroll_place(at))] = true
		if six.size() != Session.ISLE_SCROLLS:
			odd.append("island %d repeats one" % (i + 1))
	var before := -1
	for l in Session.LEVELS:
		for k in Session.LEVEL_SCROLLS:
			var w: int = note.call(MapFaith.level_verse(l, k + 1), MapFaith.level_place(l, k + 1))
			if w == before:
				odd.append("%s as the one before" % l)
			before = w
	var used := {}
	for v: String in stamps:
		used[stamps[v]] = true
	check(odd.is_empty() and used.size() == VerseWax.COLORS.size(), "every verse's stamp keeps its own colour, its neighbours' others (%d colours%s)" % [used.size(), str(odd) if odd else ""])
	var sf := Art.frames("scroll")
	var looks := {}
	for i in VerseWax.COLORS.size():
		var t := sf.get_frame_texture("wax%d" % i, 0) as AtlasTexture if sf.has_animation("wax%d" % i) else null
		if t != null and t.region.end.y <= t.atlas.get_height():
			looks[t.region.position] = true
	check(looks.size() == VerseWax.COLORS.size(), "the scroll is drawn with each of them (%d)" % looks.size())
	var models: Array[Node3D] = [MapFaith.scroll_model(3), MapFaith.scroll_model(4), MapFaith.scroll_model(3 + VerseWax.COLORS.size())]
	var seals := models.map(func(m: Node3D) -> Mesh: return (m.get_node(^"Seal") as MeshInstance3D).mesh)
	check(seals[0] != seals[1] and seals[0] == seals[2], "the 3D scroll's seal is its verse's colour, each built once")
	for m in models:
		m.free()

	# the shipped levels: ten green coins each; blue switches with their coins in World 1 and World 2
	var bad: Array[String] = []
	var blue_levels := 0
	for f in DirAccess.get_files_at("res://levels"):
		if not f.ends_with(".json") or f.ends_with("_3d.json") or f == "dev_level.json":
			continue
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://levels/" + f))
		if not d is Dictionary or not (d as Dictionary).has("tiles"):
			continue
		var ns := {}
		var rolls_in := (d.entities as Array).filter(func(e: Variant) -> bool: return e is Dictionary and str(e.get("type", "")) == "scroll").size()
		if rolls_in != Session.LEVEL_SCROLLS:
			bad.append("%s: %d scrolls" % [f, rolls_in])
		var sw_sets := {}
		var blue_sets := {}
		for e: Variant in d.entities:
			match str(e.get("type", "")):
				"green_coin":
					ns[int(e.get("n", 0))] = true
				"blue_switch":
					sw_sets[int(e.get("set", 1))] = true
				"blue_coin":
					blue_sets[int(e.get("set", 1))] = true
		if ns.size() != 10:
			bad.append("%s: %d" % [f, ns.size()])
		if not sw_sets.is_empty() and sw_sets.keys().all(func(k: int) -> bool: return blue_sets.has(k)):
			blue_levels += 1
	check(bad.is_empty(), "every 2D level hides ten green coins (%s)" % ", ".join(bad))
	check(blue_levels >= 2, "blue switches with their blue coins in %d levels" % blue_levels)


func _secret_tests() -> void:
	print("== secrets")
	var secrets := 4
	var floor_y := 10.0 * Level.TILE - Tuning.FEET_Y
	await boot(1, secrets)
	var hidden: Level.Block = world.level.blocks[Vector2i(8, 7)]
	check(hidden.secret and not world.level.is_solid_cell(Vector2i(8, 7)), "a hidden block starts invisible and not solid")
	var before := of_type("powerup").size()
	p(0).place(Vector2(8.5 * Level.TILE, floor_y), false)
	await ticks(5)
	press(0, J)
	await ticks(30)
	press(0, 0)
	await ticks(30)
	check(not hidden.secret and world.level.is_solid_cell(Vector2i(8, 7)) and of_type("powerup").size() == before + 1,
		"jumping into a hidden block reveals it and pops a power-up")

	p(0).place(Vector2(14.5 * Level.TILE, floor_y), false)
	await ticks(5)
	for i in 3:
		press(0, J)
		await ticks(25)
		press(0, 0)
		await ticks(35)
	check(world.coins == 3, "each bump of a coin brick pays a coin (got %d)" % world.coins)

	await boot(2, secrets)
	# respawning above a teammate who stands under terrain must not land inside it
	world.level.set_ch(8, 7, "#")
	check(not world._rect_solid(Rect2(world._free_spot(Vector2(8.5 * Level.TILE, 7.9 * Level.TILE)) - Vector2(14, 28), Vector2(28, 40))),
		"respawns move out of solid terrain")
	world.level.set_ch(8, 7, "H")
	# with nobody on the ground, you still come back by a teammate: the ground they last stood on
	p(1).grounded = false
	p(1).last_ground = Vector2(300, 200)
	check(world._respawn_anchor(p(0)) == p(1) and world._anchor_spot(p(1)) == Vector2(300, 200),
		"a teammate in mid-air still anchors a respawn, by the ground they left")
	await boot(2, secrets)
	var pipe_top := 8.0 * Level.TILE
	p(0).place(Vector2(21.0 * Level.TILE, pipe_top - Tuning.FEET_Y), false)
	await ticks(5)
	press(0, CROUCH)
	await ticks(20)
	press(0, 0)
	check(p(0).is_warping() and not p(1).is_warping(), "crouching on a warp pipe goes in")
	var room: Rect2 = world.level.rooms[0]
	for i in 400:
		await ticks(1)
		if room.has_point(p(1).position) and not p(0).is_warping() and not p(1).is_warping():
			break
	check(room.has_point(p(0).position) and room.has_point(p(1).position) and world.room == room,
		"the group warps into the bonus room (stragglers are pulled along)")
	await ticks(30)
	check(room.has_point(world.camera.position) and not p(0).dead and not p(1).dead, "the camera frames the bonus room")
	for i in 2:
		p(i).place(Vector2(57.0 * Level.TILE, pipe_top - Tuning.FEET_Y), false)
	await ticks(5)
	press(0, CROUCH)
	press(1, CROUCH)
	for i in 200:
		await ticks(1)
		if world.room.size.x == 0.0 and not p(0).is_warping() and not p(1).is_warping():
			break
	press(0, 0)
	press(1, 0)
	await ticks(30)
	check(world.room.size.x == 0.0 and p(0).position.x < 40.0 * Level.TILE and p(1).position.x < 40.0 * Level.TILE,
		"the room's pipe leads back to the level")
	check(world.camera.position.x < 40.0 * Level.TILE, "the camera is back on the level")
	# a bot follows someone down a pipe on its own (before the group pull would fetch it)
	await boot(2, secrets)
	world._devices[1] = BotBrain.DEVICE
	p(0).place(Vector2(21.0 * Level.TILE, pipe_top - Tuning.FEET_Y), false)
	p(1).place(Vector2(17.5 * Level.TILE, ground_y() - 2.0), false)
	await ticks(10)
	press(0, CROUCH)
	var went_itself := false
	for i in 200:
		await ticks(1)
		if p(1).is_warping() and world._warp_from != null:
			went_itself = true
			break
	press(0, 0)
	check(went_itself, "a bot follows a player down a pipe by itself")
	await _stacks_down_pipes(secrets, pipe_top)


## A whole stack goes down a pipe and comes out of the other end still stacked (Player._warp_stacked).
func _stacks_down_pipes(secrets: int, pipe_top: float) -> void:
	await boot(3, secrets)
	var on_pipe := Vector2(21.0 * Level.TILE, pipe_top - Tuning.FEET_Y)
	var room: Rect2 = world.level.rooms[0]
	var pile := func(at: Vector2) -> void:
		p(0).place(at, false)
		for i in range(1, 3):
			p(i).place(at + Tuning.HEAD_OFFSET * i, false)
			if p(i).carrier == null:
				Stacking.attach(p(i), p(i - 1), 0.0)
	var stacked := func() -> bool: return p(1).carrier == p(0) and p(2).carrier == p(1)
	var clear := func() -> bool: return range(3).all(func(i: int) -> bool: return not world._rect_solid(Rect2(p(i).position - Vector2(12, 24), Vector2(24, 34))))
	pile.call(on_pipe)
	await ticks(8)
	for i in 3:
		p(i).stack_sync = 400
	press(0, CROUCH)
	await until(func() -> bool: return p(0).is_warping(), 30)
	press(0, 0)
	check(range(3).all(func(i: int) -> bool: return p(i).is_warping()) and stacked.call(), "a stack of three goes down a pipe together")
	await until(func() -> bool: return not p(0).is_warping() and room.has_point(p(0).position), 400)
	check(stacked.call() and range(3).all(func(i: int) -> bool: return room.has_point(p(i).position) and not p(i).is_warping()) and clear.call(),
		"...and comes out of the other end still stacked, nobody in a wall")
	check(p(0).stack_sync > 0, "...as in step as they were (%d)" % p(0).stack_sync)
	await ticks(40)
	check(stacked.call() and p(0).grounded, "...and lands as one")
	# no room for them all over the way out: the top ones come out after, by the pipe
	await boot(3, secrets)
	for x in range(50, 62):
		world.level.set_ch(x, 6, "#")
	pile.call(on_pipe)
	await ticks(8)
	press(0, CROUCH)
	await until(func() -> bool: return p(0).is_warping(), 30)
	press(0, 0)
	await until(func() -> bool: return range(3).all(func(i: int) -> bool: return room.has_point(p(i).position) and not p(i).is_warping()), 500)
	await ticks(40)
	# (one may have come down on another's head again: a rider's head can brush a ceiling, anywhere in the game)
	check(range(3).all(func(i: int) -> bool: return room.has_point(p(i).position) and (p(i).carrier != null
		or not world._rect_solid(Rect2(p(i).position - Vector2(12, 24), Vector2(24, 34))))), "under a low ceiling they all get out, nobody in a wall")
	# the one in the middle drops out while they're in there
	await boot(3, secrets)
	pile.call(on_pipe)
	await ticks(8)
	press(0, CROUCH)
	await until(func() -> bool: return p(0).is_warping(), 30)
	press(0, 0)
	await ticks(10)
	world.drop_out(1)
	await until(func() -> bool: return range(2).all(func(i: int) -> bool: return room.has_point(p(i).position) and not p(i).is_warping()), 500)
	check(world.players.size() == 2 and range(2).all(func(i: int) -> bool: return room.has_point(p(i).position) and not p(i).is_warping() and p(i).visible),
		"someone dropping out inside leaves the others to come out as usual")
	# up on bots, you're the one who says when
	await boot(3, secrets)
	world._devices[0] = BotBrain.DEVICE
	world._devices[1] = BotBrain.DEVICE
	pile.call(on_pipe)
	await ticks(8)
	press(2, CROUCH)
	await until(func() -> bool: return p(0).is_warping(), 40)
	press(2, 0)
	check(range(3).all(func(i: int) -> bool: return p(i).is_warping()) and stacked.call(), "riding bots, you hold Down and the stack goes in")
	await until(func() -> bool: return not p(0).is_warping() and room.has_point(p(0).position), 400)
	check(stacked.call(), "...still up on them on the other side")


func _minigame_tests() -> void:
	print("== minigames")
	await boot(2, 5)
	var mg := world.minigame
	check(mg != null and mg.mode == "coin_rush", "a minigame level starts its versus rules")
	var coin: Entity = of_type("coin")[0]
	var coins_before := of_type("coin").size()
	p(0).place(coin.position + Vector2(0, 20), false)
	await ticks(3)
	check(mg.scores[0] == 1.0 and mg.scores[1] == 0.0, "coins count for the player who grabbed them")
	await ticks(int(Minigame.COIN_RETURN * 60) + 10)
	check(of_type("coin").size() >= coins_before, "taken coins come back")
	mg.scores[1] = 5.0
	var ground := world.level.ground_at(10.0 * Level.TILE) - Tuning.FEET_Y
	p(1).place(Vector2(10.0 * Level.TILE, ground), false)
	p(0).place(Vector2(10.0 * Level.TILE, ground - 160.0), false)
	await ticks(4)
	Stacking.bounce_hook.call(p(0), p(1))  # what a head bounce calls
	await ticks(2)
	check(mg.scores[1] == 3.0, "bouncing on a head knocks two coins loose (left %d)" % int(mg.scores[1]))
	mg.time_left = 0.05
	await ticks(5)
	check(world.state == World.State.RESULTS and Session.next_powers.has(1), "time up: results, the winner gets a star")
	Session.next_powers.clear()

	await boot(2, 6)
	mg = world.minigame
	var hill: Rect2 = of_type("hill")[0].zone()
	p(0).place(Vector2(hill.get_center().x, hill.end.y - Tuning.FEET_Y), false)
	await ticks(60)
	check(mg.scores[0] > 0.8 and mg.scores[1] == 0.0 and mg.king == 0, "standing on the lit hill scores")
	p(1).place(p(0).position + Vector2(0, -120), false)
	await ticks(60)
	var before: float = mg.scores[0]
	await ticks(60)
	check(p(1).carrier == p(0) and mg.king == 1 and mg.scores[0] == before, "only the highest one on the hill scores")

	await boot(2, 7)
	mg = world.minigame
	p(1).die(false)
	await ticks(240)
	check(p(1).dead and world.state == World.State.RESULTS and mg.winners() == ([0] as Array[int]),
		"survival: no respawns, last one standing wins")
	await boot(2, 7)                                                  # its disasters: warned of, then they hit
	mg = world.minigame
	mg._rain_t = 99.0
	var gx := 17.5 * Level.TILE
	p(0).place(Vector2(gx, mg.floor_y - Tuning.FEET_Y - 1.0), false)
	p(1).place(Vector2(gx + 6.0 * Level.TILE, mg.floor_y - Tuning.FEET_Y - 1.0), false)
	await ticks(3)
	for i in 2:
		p(i).star_t = 0.0  # (no star carried over from the last game)
	mg.hazards.append([Minigame.STRIKE, 0.5, 0.3, gx, 70.0, 0.0])
	await ticks(15)
	check(not p(0).dead, "survival: a meteor's warned of before it lands")
	await ticks(30)
	check(p(0).dead and not p(1).dead, "...then it hits whoever stayed in its column (and nobody else)")
	await boot(2, 7)
	mg = world.minigame
	mg._rain_t = 99.0
	p(0).place(Vector2(gx, mg.floor_y - Tuning.FEET_Y - 1.0), false)
	await ticks(3)
	mg.hazards.append([Minigame.LASER, 0.1, 0.45, mg.floor_y - 40.0, 0.0, 0.0])
	p(1).place(Vector2(gx + 3.0 * Level.TILE, mg.floor_y - 4.0 * Level.TILE), false)  # (up in the air)
	await ticks(14)
	check(p(0).dead and not p(1).dead, "survival: a laser at floor height hits who's on the floor, not who's above it")
	await boot(2, 7)
	mg = world.minigame
	await ticks(int(Minigame.DISASTER_FIRST * 60.0) + 5)
	check(not mg.hazards.is_empty(), "survival: disasters start coming on their own")
	Session.next_powers.clear()


## Ride level 2's sliding platform for 300 ticks, fed through a Lockstep that
## withholds the next tick's frames on every `stall_every`-th frame, as a slow
## network would. Returns World.state_values() at the end.
func _ride_mover(stall_every: int) -> PackedFloat64Array:
	if world != null:
		world.queue_free()
		await get_tree().process_frame
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	Session.level_index = 1
	var ls := Lockstep.new(1, 1, {})
	ls.send_frames = func(_t: int, _b: PackedByteArray) -> void: pass
	ls.send_hash = func(_t: int, _h: int) -> void: pass
	Net.lockstep = ls
	world = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	Net.lockstep = null
	var mover: Entity = world.entities.filter(func(e: Entity) -> bool: return e.type == "mover")[1]
	world.players[0].place(mover.position + Vector2(0, -mover.size.y * 0.5 - Tuning.FEET_Y - 2.0), false)
	world.camera.track(world.players, 0.0, true)
	var start := world.players[0].position.x
	var idle := PackedByteArray([0]) + InputFrame.new().encode()
	var frame := 0
	while world.tick_count < 300:
		await get_tree().physics_frame
		frame += 1
		if stall_every == 0 or frame % stall_every != 0:
			ls.receive(world.tick_count + 1, idle)
	if stall_every == 0:
		check(absf(world.players[0].position.x - start) > 100.0, "player rides the sliding platform")
	return world.state_values()


## Twelve players mashing scripted inputs for 600 ticks. Returns [state hash, ms/tick].
func _stress() -> Array:
	await boot(12)
	for i in 8:
		var x := 900.0 + i * 420.0
		world.spawn(["walker", "hopper", "turtle", "thrower"][i % 4], Vector2(x, world.level.ground_at(x)), {})
		world.spawn("flyer", Vector2(x + 200.0, world.level.ground_at(x) - 200.0), {})
	scripted = func(slot: int, t: int) -> Vector3:
		var h := hash(slot * 7919 + int(t / 9))
		var x := float(h % 3 - 1)
		var buttons := 0
		if h & 16: buttons |= J
		if h & 32: buttons |= RUN
		if h % 13 == 0: buttons |= GRAB
		if h % 17 == 0: buttons |= SPIN
		if h % 19 == 0: buttons |= CROUCH
		return Vector3(x, 0, buttons)
	var total := 0.0
	for i in 600:
		await ticks(1)
		total += world.tick_usec / 1000000.0
	var state := ""
	for pl in world.players:
		state += "%s|%s|%s;" % [pl.position.round(), pl.carrier != null, pl.mode]
	return [state.hash(), total / 600.0 * 1000.0]


func ground_y() -> float:
	return 10.0 * Level.TILE  # sandbox floor


func drop_on(slot: int, e: Entity, height := 140.0) -> void:
	p(slot).place(Vector2(e.position.x, e.hit_rect().position.y - height), false)


func _entity_tests() -> void:
	print("== enemies and damage")
	var sandbox := 3
	await boot(1, sandbox)
	var w := world.spawn("walker", p(0).position + Vector2(260, Tuning.FEET_Y), {"speed": 0})
	drop_on(0, w)
	var bounced := false
	for i in 40:
		await ticks(1)
		bounced = bounced or (p(0).velocity.y < -400.0 and w.dying)
	check(w.dying and bounced and not p(0).dead, "stomping a walker squashes it and bounces you")

	await boot(1, sandbox)
	w = world.spawn("walker", p(0).position + Vector2(200, Tuning.FEET_Y), {"speed": 0})
	p(0).power = "jump"
	press(0, 0, 1.0)
	for i in 60:
		await ticks(1)
		if p(0).power == "":
			break
	press(0, 0)
	check(p(0).power == "" and not p(0).dead and p(0).invuln > 0.0, "a hit with a power-up only costs the power-up")
	await ticks(100)
	press(0, 0, 1.0 if p(0).position.x < w.position.x else -1.0)
	for i in 60:
		await ticks(1)
		if p(0).dead:
			break
	press(0, 0)
	check(p(0).dead, "a hit with no power-up knocks you out")
	await ticks(90)
	check(not p(0).dead and p(0).invuln > 0.0, "knocked-out players respawn")

	await boot(1, sandbox)
	w = world.spawn("walker", p(0).position + Vector2(50, Tuning.FEET_Y), {"speed": 0})
	var wx := w.position.x
	press(0, SPIN); await ticks(1); press(0, 0); await ticks(5)
	check(not w.dying and w.chips == 1 and w.stun_t > 0.0, "a spin attack is a damage tick on a walker, not a knock-out")
	await ticks(14)
	check(w.position.x > wx + 40.0, "...and shoves it away (%.0f px)" % (w.position.x - wx))
	await ticks(40)
	w.position.x = p(0).position.x + 50.0
	press(0, SPIN); await ticks(1); press(0, 0); await ticks(5)
	check(w.dying, "the second spin knocks it out")

	Session.settings["spin_kills"] = true
	await boot(1, sandbox)
	w = world.spawn("walker", p(0).position + Vector2(50, Tuning.FEET_Y), {"speed": 0})
	press(0, SPIN); await ticks(1); press(0, 0); await ticks(5)
	check(w.dying, "the Spin kills rule: one spin knocks out a walker (the old way)")
	Session.settings["spin_kills"] = false

	await boot(1, sandbox)
	w = world.spawn("walker", p(0).position + Vector2(-50, Tuning.FEET_Y), {"speed": 0})
	var bolt := world.spawn("fire_shot", w.position + Vector2(0, -20), {"owner": 0})
	await ticks(3)
	check(w.dying, "a power-up shot still knocks a walker out in one")

	await boot(1, sandbox)
	var king: Entity = world.spawn("boss_blob", p(0).position + Vector2(300, Tuning.FEET_Y), {"hp": 3})
	await ticks(2)
	king.set("state", 1)  # (awake)
	var hp0 := int(king.get("hp"))
	for k in Tuning.BOSS_CHIPS - 1:
		king.power_hit(king.position.x - 50.0)
		await ticks(Tuning.BOSS_CHIP_GAP + 1)
		king.set("state", 1)
	check(int(king.get("hp")) == hp0 and king.chips == Tuning.BOSS_CHIPS - 1, "power-up shots only chip a boss (%d chips, hp %d)" % [king.chips, int(king.get("hp"))])
	king.power_hit(king.position.x - 50.0)
	await ticks(1)
	check(king.modulate.g < 0.5, "...it flashes red for a moment")
	check(int(king.get("hp")) == hp0 - 1, "...and %d of them make one real hit" % Tuning.BOSS_CHIPS)
	king.set("hurt_t", 0.0)
	king.set("state", 1)
	await ticks(Tuning.BOSS_CHIP_GAP + 1)
	king.power_hit(king.position.x - 50.0)
	king.power_hit(king.position.x - 50.0)
	check(king.chips == 1, "shots in its damage ticks count once")
	await ticks(Tuning.BOSS_CHIP_FLASH + 2)
	check(king.modulate == Color.WHITE, "...and the red wears off")

	# Hunting enemies: the Enemies follow rule, and the ghoul and the mummy always
	await boot(1, sandbox)
	var lazy := world.spawn("walker", p(0).position + Vector2(260, Tuning.FEET_Y), {"dir": 1})
	await ticks(60)
	check(lazy.position.x > p(0).position.x + 280.0, "an ordinary walker just walks its way (%.0f)" % (lazy.position.x - p(0).position.x))
	Session.settings["enemies_follow"] = true
	await boot(1, sandbox)
	var hound := world.spawn("walker", p(0).position + Vector2(260, Tuning.FEET_Y), {"dir": 1})
	await ticks(60)
	check(hound.dir < 0.0 and hound.position.x < p(0).position.x + 230.0, "Enemies follow: it turns and comes for you (%.0f)" % (hound.position.x - p(0).position.x))
	Session.settings["enemies_follow"] = false
	await boot(1, sandbox)
	var mum := world.spawn("mummy", p(0).position + Vector2(200, Tuning.FEET_Y), {})
	var gh := world.spawn("ghoul", p(0).position + Vector2(-300, Tuning.FEET_Y), {})
	check(mum.hunting() and gh.hunting() and not world.spawn("walker", p(0).position + Vector2(900, 0), {}).hunting(),
		"the mummy and the ghoul always hunt; a walker doesn't")
	var floor_y := mum.position.y
	p(0).position.y -= 120.0  # (up out of reach: it hops after you)
	p(0).velocity = Vector2.ZERO
	var hopped := false
	for k in 40:
		await ticks(1)
		p(0).position.y = floor_y - 120.0
		p(0).velocity = Vector2.ZERO
		hopped = hopped or mum.position.y < floor_y - 40.0
	check(hopped, "a hunter hops up after you")

	# Gladiator Waves: every kind it sends in spawns and hunts
	await boot(1, sandbox)
	var made := 0
	for k: Array in Minigame.WAVE_POOL:
		var e := world.spawn(str(k[0]), p(0).position + Vector2(600 + made * 10, Tuning.FEET_Y), {"range": 60})
		if e != null and e is Enemy:
			made += 1
	check(made == Minigame.WAVE_POOL.size(), "every Gladiator Waves enemy spawns (%d / %d)" % [made, Minigame.WAVE_POOL.size()])

	await boot(1, sandbox)
	var sp := world.spawn("spiky", p(0).position + Vector2(260, Tuning.FEET_Y), {"speed": 0})
	p(0).power = "speed"
	drop_on(0, sp)
	await ticks(40)
	check(not sp.dying and p(0).power == "", "stomping a spiky hurts you instead")
	p(0).thrown = true
	drop_on(0, sp, 30.0)
	p(0).thrown = true
	await ticks(10)
	check(sp.dying, "a thrown player knocks out a spiky")

	await boot(1, sandbox)
	var tu := world.spawn("turtle", p(0).position + Vector2(300, Tuning.FEET_Y), {"speed": 0, "edge_turn": false})
	var victim := world.spawn("walker", p(0).position + Vector2(800, Tuning.FEET_Y), {"speed": 0})
	drop_on(0, tu)
	await ticks(40)
	check(tu.state == 1, "stomping a turtle leaves a shell")
	p(0).place(tu.position + Vector2(-60, -Tuning.FEET_Y), false)
	press(0, 0, 1.0)
	for i in 40:
		await ticks(1)
		if tu.state == 2:
			break
	press(0, 0)
	check(tu.state == 2, "touching a shell kicks it")
	await ticks(90)
	check(victim.dying or not victim.alive, "a sliding shell knocks out enemies")

	await boot(1, sandbox)
	p(0).place(Vector2(30.5 * Level.TILE, 9.0 * Level.TILE - 120.0), false)
	p(0).power = "jump"
	await ticks(40)
	check(p(0).power == "", "spikes hurt")
	p(0).place(Vector2(41.5 * Level.TILE, 9.0 * Level.TILE), false)
	await ticks(30)
	check(p(0).dead or p(0).invuln > 0.0, "falling into liquid is deadly")

	await boot(1, sandbox)
	var c := world.spawn("coin", p(0).position + Vector2(0, -20))
	await ticks(2)
	check(world.coins == 1 and not is_instance_valid(c), "coins are collected")
	var talker := world.spawn("guide", p(0).position + Vector2(260, Tuning.FEET_Y))
	talker.say("Hello!")
	var words := talker.get_node_or_null("Bubble") as Node2D
	var zoom: Camera2D = world.get_viewport().get_camera_2d()
	check(words != null and zoom != null and words.position.y < -talker.size.y and absf(words.scale.x * zoom.zoom.x - 0.9) < 0.001
		and not words.is_physics_interpolated(), "an NPC's text box is over its head at its own size from its first frame")
	talker.alive = false
	var spring := world.spawn("spring", p(0).position + Vector2(200, Tuning.FEET_Y))
	drop_on(0, spring, 100.0)
	var launched := false
	for i in 40:
		await ticks(1)
		launched = launched or p(0).velocity.y < -1200.0
	check(launched, "springs launch you high")

	await boot(1, sandbox)
	var cr := world.spawn("crusher", Vector2(p(0).position.x, 5.0 * Level.TILE), {})
	p(0).power = "jump"
	await ticks(90)
	check(p(0).power == "" or p(0).dead, "a crusher slams down on players below")

	print("== NPCs and puzzles")
	await boot(3, sandbox)
	var plate := world.spawn("plate", Vector2(p(0).position.x, p(0).position.y + Tuning.FEET_Y), {"need": 3, "channel": 1})
	var gate := world.spawn("gate", Vector2(25.5 * Level.TILE, ground_y()), {"channel": 1, "h": 3})
	press(0, GRAB); await ticks(1); press(0, 0); await ticks(5)
	p(2).position.x = p(0).position.x + 40.0
	await ticks(1)
	press(1, GRAB); await ticks(1); press(1, 0); await ticks(40)
	check(plate.weight == 3 and plate.on, "a 3-player tower weighs 3 on a pressure plate")
	await ticks(60)
	check(gate.open > 0.9, "the plate opens its gate")

	await boot(1, sandbox)
	var solo_plate := world.spawn("plate", Vector2(p(0).position.x, p(0).position.y + Tuning.FEET_Y), {"need": 2, "channel": 4})
	var solo_gate := world.spawn("gate", Vector2(25.5 * Level.TILE, ground_y()), {"channel": 4, "h": 3})
	await ticks(10)
	p(0).place(Vector2(p(0).position.x + 300.0, p(0).position.y), false)
	await ticks(60)
	check(solo_plate.on and solo_gate.open > 0.9, "solo, a plate that wants 2 stays down after you step off it (nobody's left to hold it)")
	await boot(2, sandbox)
	var duo_plate := world.spawn("plate", Vector2(p(0).position.x, p(0).position.y + Tuning.FEET_Y), {"need": 1, "channel": 4})
	await ticks(10)
	var was_on: bool = duo_plate.on
	p(0).place(Vector2(p(0).position.x + 300.0, p(0).position.y), false)
	p(1).place(Vector2(p(0).position.x + 150.0, p(0).position.y), false)
	await ticks(10)
	check(was_on and not duo_plate.on, "...with enough players it's only down while it's held")

	await boot(4, sandbox)
	var helper := world.spawn("helper", p(0).position + Vector2(0, Tuning.FEET_Y), {"need": 4, "radius": 4, "channel": 2})
	var gate2 := world.spawn("gate", Vector2(25.5 * Level.TILE, ground_y()), {"channel": 2, "h": 2})
	await ticks(80)
	check(helper.done and gate2.open > 0.9, "a helper opens the way once 4 players gather")

	await boot(1, sandbox)
	world.spawn("captive", p(0).position + Vector2(55, Tuning.FEET_Y), {})
	press(0, SPIN); await ticks(1); press(0, 0); await ticks(5)
	check(world.rescued == 1, "spinning next to a cage frees the captive")
	check(world.followers.count(0) == 1, "the rescued sprout follows its rescuer")
	world.followers.add(p(0).position, world.followers.kinds(0)[0], p(0))
	check(world.followers.count(0) == 1 and Followers.once([4, 9, 4, 4, 9]) == [4, 9], "...and freeing its kind again brings no second one")
	press(0, 0, 1.0); await ticks(60); press(0, 0); await ticks(30)
	var pal: Node2D = world.followers.get_child(0)
	check(pal.position.x < p(0).position.x and pal.position.distance_to(p(0).position) < 200.0, "...trailing behind them")
	world._change_scene("res://scenes/world.tscn")
	check(Session.parade.get(0, []).size() == 1, "sprouts carry on to the next level")
	await boot(1, sandbox)
	check(world.followers.count(0) == 1, "...and show up there behind you")
	Session.parade.clear()

	print("== bosses")
	await boot(2, sandbox)
	var boss := world.spawn("boss_blob", Vector2(20.5 * Level.TILE, ground_y()), {"channel": 9, "hp": 2})
	await ticks(10)
	for n in 2:
		drop_on(0, boss, 60.0)
		await ticks(90)
	check(world.boss_is_down(9) and boss.dying, "two stomps beat a 2 HP Blob King")
	await boot(2, sandbox)
	var pair := [world.spawn("boss_blob", Vector2(14.5 * Level.TILE, ground_y()), {"channel": 9, "hp": 1}),
		world.spawn("boss_blob", Vector2(26.5 * Level.TILE, ground_y()), {"channel": 9, "hp": 1})]
	await ticks(10)
	drop_on(0, pair[0], 60.0)
	await ticks(90)
	var one_down: bool = pair[0].dying and not world.boss_is_down(9)
	drop_on(0, pair[1], 60.0)
	await ticks(90)
	check(one_down and pair[1].dying and world.boss_is_down(9), "two bosses in one arena: it's won when the second one's down")
	await boot(2, sandbox)
	var arena := world.spawn("arena", Vector2(8.5 * Level.TILE, ground_y()), {"x": 8, "y": 9, "w": 22, "h": 9, "channel": 9})
	var door := world.spawn("gate", Vector2(8.5 * Level.TILE, ground_y()), {"channel": 9, "h": 3, "invert": true})
	await ticks(5)
	p(0).place(Vector2(15.5 * Level.TILE, 9.0 * Level.TILE), false)
	await ticks(80)
	check(world.arena_rect.size.x > 0.0 and door.open < 0.1, "entering an arena locks the camera and shuts its doors")
	check(arena.state == ArenaEntity.S.FIGHT, "the arena fight is on")
	await _boss_intro_tests()


## A level's own 3D section (World.enter_section / end_section): the level waits, the section plays on the
## same ticks, its exit pipe brings everyone back out of the portal, and its goal flag clears the level.
func _section_tests() -> void:
	print("== 3D sections inside a level")
	await boot(2)
	world.level.sections["s1"] = Level.blank_section("meadow", "Test 3D")
	var was_style: String = Session.settings.get("players_style", "3d")
	Session.settings["players_style"] = "3d"
	check(Styles.level_style == "ink" and Styles.of("players") == "ink" and Styles.of("hud") == "ink",
		"a 2D level draws its players and HUD in its own style (Ink), not their 3D")
	Session.settings["players_style"] = "pixel"
	check(Styles.of("players") == "pixel", "...but a part set to Pixel keeps it")
	Session.settings["players_style"] = "3d"
	var portal: Entity = world.spawn("portal3d", p(0).position + Vector2(300, 0), {"id": "p1", "section": "s1", "look": "portal"})
	check(not world.section_source("s1").is_empty() and world.section_source("nope").is_empty(),
		"a section comes from the level's own file (by id)")
	# a ring portal on the ground: Down in it does nothing (that's pipes); Up draws you into its middle
	await until(func() -> bool: return p(0).grounded, 120)
	var ring: Entity = world.spawn("portal3d", p(0).position + Vector2(0, Tuning.FEET_Y - 2.0), {"id": "p2", "section": "s1", "look": "portal"})
	p(0).position.x = ring.position.x
	p(0).reset_physics_interpolation()
	await ticks(6)
	cur[0] = Vector3(0, 1, 0)
	await ticks(8)
	check(not p(0).is_warping(), "Down in a ring portal doesn't go in (that's for pipes)")
	cur[0] = Vector3(0, 0, J)  # a jump, Up pushed in the air and still held on landing
	await ticks(3)
	cur[0] = Vector3(0, -1, 0)
	await until(func() -> bool: return p(0).grounded, 90)
	await ticks(4)
	check(not p(0).is_warping(), "...nor does Up held from the air (a jump through it, a stick aiming high)")
	cur[0] = Vector3.ZERO
	await ticks(3)
	cur[0] = Vector3(0, -1, J)  # (a keyboard's W: Up and Jump at once, pushed standing in it)
	await until(func() -> bool: return p(0).is_warping(), 20)
	check(p(0).is_warping() and p(0).warp_portal, "...Up does: into its middle, the portal's own way in")
	await ticks(4)
	check(p(0).position.distance_to(ring.call("centre")) < p(0).position.distance_to(ring.mouth()) + 1.0,
		"...drawn up toward its middle, not down a pipe")
	cur[0] = Vector3.ZERO
	await until(func() -> bool: return world.section != null, 300)
	if world.section != null:
		world.section.leave_section("")
		await until(func() -> bool: return world.section == null, 90)
		await ticks(2)
		check(p(0).warp_portal or p(1).warp_portal, "...and back out of a 3D section, spun out of the portal's middle")
		await until(func() -> bool: return not p(0).is_warping() and not p(1).is_warping(), 120)
	# a stack: stacked in the 3D part, and stacked again back out here
	await ticks(30)
	p(1).place(p(0).position + Tuning.HEAD_OFFSET, false)
	if p(1).carrier == null:
		Stacking.attach(p(1), p(0), 0.0)
	await ticks(4)
	world._open_section_key("s1", "p2")
	await ticks(6)
	check(world.section != null and world.section.players[1].carrier == world.section.players[0], "a stack is still one in a level's 3D part")
	if world.section != null:
		world.section.leave_section("")
		await until(func() -> bool: return world.section == null, 90)
		await until(func() -> bool: return not p(0).is_warping() and not p(1).is_warping(), 180)
		check(p(1).carrier == p(0), "...and back out of it")
		Stacking.detach(p(1), Vector2(200, -200))
		await ticks(60)
	p(0).give("twin")
	p(0).give("twin")
	var t0: int = world.tick_count
	world._open_section_key("s1", "p1")
	await ticks(10)
	var sec: Node = world.section
	check(sec != null and sec.twins.count(0) == 2 and world.twins.is_empty(), "Twin Berry copies go into a 3D part with you (%d)" % (sec.twins.count(0) if sec != null else -1))
	check(sec != null and sec.players.size() == 2 and not world.level.visible,
		"going in: the level is held still and hidden, the section has everyone in it")
	check(Styles.level_style == "" and Styles.of("players") == str(Session.settings.get("players_style", "3d")),
		"...where everything's in its own style again (3D models and all)")
	check(sec != null and int(sec.tick) >= t0 + 9 and world.tick_count == t0, "...on the same ticks (the level's clock waits)")
	if sec == null:
		return
	var plates: Hud = sec.hud
	var name_end: Vector2 = plates._info_plate.position + plates._info_plate.size
	check(plates._info_plate.position == Hud.INFO_AT and (plates._under_title == null or plates._under_title.position.y >= name_end.y or plates._under_title.position.x >= name_end.x),
		"a 3D level's name sits over its sprouts and green coins, as on the islands: %s, %s" % [plates._info_plate.position, plates._under_title])
	sec.leave_section("")
	await until(func() -> bool: return world.section == null, 90)
	check(world.twins_of(p(0)).size() == 2, "...and come back out (%d)" % world.twins_of(p(0)).size())
	check(world.section == null and world.level.visible and world.tick_count > t0 + 10,
		"its exit brings everyone back to the level, which carries on from the section's tick")
	check(Styles.level_style == world.level.play_style(), "...drawn in the level's own style again")
	await until(func() -> bool: return not p(0).is_warping() and not p(1).is_warping(), 90)
	check(absf(p(0).position.x - portal.mouth().x) < 260.0 and not p(0).is_warping(), "...out of the portal they went in by")
	world._open_section_key("s1", "p1")
	await ticks(5)
	world.section.level_over(0)
	await ticks(3)
	check(p(0).finished and p(1).finished and world.section != null, "a section's goal flag clears the level for everyone, right there in 3D")
	await ticks(10)
	Session.settings["players_style"] = was_style


## Fully 3D levels (Level.blank_3d): straight into the 3D section, whose crowns, seeds and sprouts are the
## level's, whose clock is the level's, whose goal flag clears it, and where (lives on) knock-outs cost lives.
func _wheel_tests() -> void:
	print("== power-up wheel")
	var f := InputFrame.make(0, 0, 0, InputFrame.STORAGE | (3 << InputFrame.SWAP_SHIFT))
	var g := InputFrame.decode(0, f.encode())
	check(f.swap == 3 and f.held == InputFrame.STORAGE and g.swap == 3 and g.held == InputFrame.STORAGE and g.just(InputFrame.STORAGE),
		"a wheel pick travels with the input (on the wire too), apart from the buttons")
	# the rule
	Session.storage[5] = ["speed", "lasso", "wings"]
	var r := Session.swap_stored(5, 1, ["jump", "cutlass"])
	check(r == ["lasso", "cutlass"] and Session.stored(5) == ["speed", "cutlass", "wings"], "a weapon picked swaps for the weapon held")
	r = Session.swap_stored(5, 0, ["jump"])
	check(r == ["speed", ""] and Session.stored(5) == ["cutlass", "wings"], "...anything else stacks with what's held, leaving storage")
	r = Session.swap_stored(5, 1, ["jump", "hover", "speed", "moon_boots"])
	check(r == ["wings", "jump"] and Session.stored(5) == ["cutlass", "jump"], "...unless they hold the most already: then the oldest goes in its place")
	r = Session.swap_stored(5, 0, [])
	check(r == ["cutlass", ""] and Session.stored(5) == ["jump"], "...and with nothing held it just leaves storage")
	check(Session.swap_stored(5, 0, ["jump"]).is_empty() and Session.swap_stored(5, 7, []).is_empty() and Session.stored(5).size() == 1,
		"one already held, or no such slice: nothing changes")
	Session.storage.erase(5)
	check(WheelInput.slice_at(Vector2(0, -1), 8) == 0 and WheelInput.slice_at(Vector2(1, 0), 4) == 1
		and WheelInput.slice_at(Vector2(-1, 0), 8) == 6 and WheelInput.slice_at(Vector2(0, 1), 4) == 2,
		"slices go round clockwise from the top")
	# reading a device: a tap is Storage as it's let go, a hold opens the wheel and the stick picks
	await boot(1)
	WheelInput.reset()
	var dev := TouchPad.DEVICE  # (its Storage button is both: a pad has a wheel button of its own)
	var during := 0
	for i in 4:
		during |= int(WheelInput.filter(dev, Vector3(0, 0, InputFrame.STORAGE)).z)
		await ticks(1)
	var up := int(WheelInput.filter(dev, Vector3.ZERO).z)
	check(during & InputFrame.STORAGE == 0 and up & InputFrame.STORAGE != 0 and int(WheelInput.filter(dev, Vector3.ZERO).z) == 0,
		"a tap on Storage presses it as it's let go, for one tick (the inventory, as before)")
	for i in 3:
		WheelInput.filter(dev, Vector3(1, 0, InputFrame.STORAGE | J))
		await ticks(1)
		if i == 0:
			OS.delay_msec(WheelInput.HOLD_MS + 20)  # (a hold is real time: ticks run faster than that here)
	WheelInput.set_count(dev, 4)
	var v := WheelInput.filter(dev, Vector3(1, 0, InputFrame.STORAGE | J))
	check(WheelInput.is_open(dev) and WheelInput.selected(dev) == 1 and v.x == 0.0 and int(v.z) & (J | InputFrame.STORAGE) == 0,
		"held, the wheel opens: the stick points at a slice (right: the second of four) and the player stands still")
	WheelInput.filter(dev, Vector3(0, 0, InputFrame.STORAGE))
	var let_go := InputFrame.make(0, 0, 0, int(WheelInput.filter(dev, Vector3.ZERO).z))
	check(let_go.swap == 2 and not let_go.just(InputFrame.STORAGE) and not WheelInput.is_open(dev),
		"...the stick back in the middle keeps it, and letting go sends that pick once, not Storage")
	# in a level: the pick swaps what you hold
	p(0).power = "jump"
	Session.storage[0] = ["wings", "speed"]
	press(0, 2 << InputFrame.SWAP_SHIFT)
	await ticks(1)
	press(0, 0)
	await ticks(2)
	check(p(0).powers == ["jump", "speed"] and Session.stored(0) == ["wings"],
		"a pick stacks the stored power-up with the one held (%s, %s)" % [str(p(0).powers), str(Session.stored(0))])
	# the wheel itself, over this machine's player's card
	var pad := int(world._devices.get(0, -1))
	_pad_button(pad, JOY_BUTTON_RIGHT_STICK, true)
	await ticks(1)
	check(int(WheelInput.filter(pad, Vector3(0, 0, InputFrame.STORAGE)).z) & InputFrame.STORAGE != 0, "a pad's View is just the inventory, at once")
	for i in 4:
		WheelInput.filter(pad, Vector3(0, -1, 0))
		await ticks(1)
		if i == 0:
			OS.delay_msec(WheelInput.OTHER_MS + 20)
	var w: PowerWheel = world._wheels.get(0)
	check(w != null and w.is_inside_tree() and w.kinds == ["wings", "", "", "", "", "", "", ""] and w.held == ["jump", "speed"] and WheelInput.selected(pad) == 0,
		"holding the right stick's click opens the power-up wheel over your card: every storage slot in slices, all you hold in the middle")
	_pad_button(pad, JOY_BUTTON_RIGHT_STICK, false)
	await ticks(1)
	WheelInput.filter(pad, Vector3.ZERO)
	await ticks(1)
	check(world._wheels.is_empty(), "...and letting go closes it")
	await ticks(20)
	check(w == null or not is_instance_valid(w), "...which then goes")
	Session.storage.erase(0)
	WheelInput.reset()
	# the other two wheels: their own buttons, rebindable like the rest
	check(Bindings.get_binds(InputHub.KB_A, "bot_wheel") == [KEY_B] and Bindings.get_binds(InputHub.KB_A, "dance_wheel") == [KEY_N]
		and Bindings.get_binds(InputHub.KB_A, "power_wheel") == [KEY_V, Bindings.MOUSE + MOUSE_BUTTON_MIDDLE]
		and Bindings.counts(InputHub.KB_A, "spin", Bindings.MOUSE + MOUSE_BUTTON_LEFT, false)
		and not Bindings.counts(InputHub.KB_A, "spin", Bindings.MOUSE + MOUSE_BUTTON_LEFT, true)  # (a click in a menu isn't Back) and Bindings.get_binds(InputHub.KB_A, "sig_attack").is_empty()
		and Bindings.get_binds(0, "bot_wheel") == [JOY_BUTTON_DPAD_DOWN] and Bindings.get_binds(0, "dance_wheel") == [JOY_BUTTON_DPAD_UP]
		and Bindings.get_binds(0, "power_wheel") == [JOY_BUTTON_RIGHT_STICK]
		and ["sig_attack", "sig_stack", "sig_throw"].all(func(a: String) -> bool: return Bindings.get_binds(0, a).is_empty())
		and Bindings.get_binds(TouchPad.DEVICE, "dance_wheel") == [JOY_BUTTON_RIGHT_STICK] and Bindings.get_binds(TouchPad.DEVICE, "power_wheel").is_empty()
		and Bindings.KEY_ACTIONS.all(func(a: String) -> bool: return Bindings.LABELS.has(a))
		and Bindings.PAD_ACTIONS.has("bot_wheel") and Bindings.PAD_ACTIONS.has("dance_wheel"),
		"the bot command and dance wheels have their own hold buttons, keyboard and pad, in Controls")
	# the bot wheel: a pad's D-pad down held, the stick at Stack, let go
	var bp := 7
	var slice := func(kind: String) -> Vector2: return Vector2.UP.rotated(TAU * WheelInput.BOT_KINDS.find(kind) / WheelInput.BOT_KINDS.size())
	var got: Array = await _hold_wheel(bp, JOY_BUTTON_DPAD_DOWN, slice.call("stack"))
	var sig := InputFrame.make(0, 0, 0, int(got[1]))
	check(got[0] == "bots" and sig.just(InputFrame.SIG_STACK) and sig.swap == 0,
		"the bot wheel's pick presses that bot signal, once, like its own key (%s)" % got[0])
	check(WheelInput.BOT_KINDS.size() == WheelInput.BOT_NAMES.size() and WheelInput.BOT_KINDS.size() < 16
		and WheelInput.BOT_KINDS.all(func(k: String) -> bool: return PassHints.signal_texture(k) != null), "every bot command has a name and a picture")
	got = await _hold_wheel(bp, JOY_BUTTON_DPAD_DOWN, slice.call("dance"))
	var told := InputFrame.make(0, 0, 0, int(got[1]))
	var heard := InputFrame.decode(0, told.encode())
	check(BotBrain.asked(told) == "dance" and BotBrain.asked(heard) == "dance" and told.swap == 0 and heard.swap == 0 and told.pressed == 0,
		"the newer commands go out as one pick, the same over the wire")
	check(BotBrain.asked(InputFrame.make(told.held, 0, 0, int(got[1]))) == "", "...and only the once")
	# the dance wheel: the D-pad's up held, up (the first: Cheer), let go
	got = await _hold_wheel(bp, JOY_BUTTON_DPAD_UP, Vector2(0, -1))
	check(got[0] == "dance" and InputFrame.make(0, 0, 0, int(got[1])).swap == WheelInput.DANCE_BASE,
		"the dance wheel's pick goes out as the frame's wheel value (%s)" % got[0])
	# either stick picks: the right one alone, and while the left's held running (the one pushed last)
	_pad_stick(bp, Vector2(0, 1))
	await ticks(1)
	got = await _hold_wheel(bp, JOY_BUTTON_DPAD_DOWN, Vector2.ZERO)
	var by_right := InputFrame.make(0, 0, 0, int(got[1])).just(InputFrame.SIG_STACK) or InputFrame.make(0, 0, 0, int(got[1])).just(InputFrame.SIG_THROW)
	_pad_stick(bp, Vector2.ZERO)
	_pad_button(bp, JOY_BUTTON_DPAD_UP, true)
	await ticks(1)
	WheelInput.filter(bp, Vector3(1, 0, 0))
	OS.delay_msec(WheelInput.OTHER_MS + 20)
	WheelInput.filter(bp, Vector3(1, 0, 0))
	var by_left := WheelInput.selected(bp)
	_pad_stick(bp, Vector2(0, -1))
	await ticks(1)
	var held := WheelInput.filter(bp, Vector3(1, 0, 0))
	var then_right := WheelInput.selected(bp)
	_pad_stick(bp, Vector2.ZERO)
	await ticks(1)
	WheelInput.filter(bp, Vector3.ZERO)
	var kept := WheelInput.selected(bp)
	_pad_button(bp, JOY_BUTTON_DPAD_UP, false)
	await ticks(1)
	WheelInput.filter(bp, Vector3.ZERO)
	check(by_right and by_left == WheelInput.slice_at(Vector2(1, 0), WheelInput.DANCES.size()) and then_right == 0 and kept == 0 and held.x == 0.0,
		"either stick picks on a wheel, the one pushed last (right alone %s; left %d, then right %d, let go %d)" % [by_right, by_left, then_right, kept])
	# a dance by hand: on from the input, off again as soon as you move
	await ticks(30)
	press(0, (WheelInput.DANCE_BASE + 1) << InputFrame.SWAP_SHIFT)
	await ticks(1)
	press(0, 0)
	await ticks(30)
	check(p(0).dance == "dance_disco", "a dance pick starts that dance (%s)" % p(0).dance)
	press(0, 0, 1.0)
	await ticks(4)
	check(p(0).dance == "dance_disco" and absf(p(0).velocity.x) > 1.0, "...walking keeps it going (dancing along: %s)" % p(0).dance)
	press(0, InputFrame.JUMP)
	await ticks(2)
	press(0, 0)
	check(p(0).dance == "", "...and a jump stops it")
	# the wheel drawn: the bot wheel's three commands
	_pad_button(pad, JOY_BUTTON_DPAD_DOWN, true)
	await ticks(1)
	WheelInput.filter(pad, Vector3.ZERO)
	OS.delay_msec(WheelInput.OTHER_MS + 20)
	WheelInput.filter(pad, Vector3.ZERO)
	await ticks(1)
	var bw: PowerWheel = world._wheels.get(0)
	check(bw != null and bw.kind == "bots" and bw.labels.size() == WheelInput.BOT_KINDS.size() and bw.icons.all(func(t: Variant) -> bool: return t is Texture2D),
		"holding the bot wheel's button opens its wheel: every command, each with its picture")
	_pad_button(pad, JOY_BUTTON_DPAD_DOWN, false)
	await ticks(1)
	WheelInput.filter(pad, Vector3.ZERO)
	await ticks(1)
	check(world._wheels.is_empty(), "...and it closes when let go")
	WheelInput.reset()


## Holds pad `device`'s `button` till its wheel opens, aims `aim`, lets go: [the wheel that opened, the held
## bits of the let-go's frame].
func _hold_wheel(device: int, button: int, aim: Vector2) -> Array:
	_pad_button(device, button, true)
	await ticks(1)  # (a pad's press counts from the next frame)
	WheelInput.filter(device, Vector3(aim.x, aim.y, 0))
	OS.delay_msec(WheelInput.OTHER_MS + 20)
	WheelInput.filter(device, Vector3(aim.x, aim.y, 0))
	var opened := WheelInput.open_kind(device)
	_pad_button(device, button, false)
	await ticks(1)
	return [opened, int(WheelInput.filter(device, Vector3(aim.x, aim.y, 0)).z)]


func _pad_stick(device: int, v: Vector2) -> void:  # (the right one)
	for a: Array in [[JOY_AXIS_RIGHT_X, v.x], [JOY_AXIS_RIGHT_Y, v.y]]:
		var m := InputEventJoypadMotion.new()
		m.device = device
		m.axis = a[0]
		m.axis_value = a[1]
		Input.parse_input_event(m)


func _pad_button(device: int, b: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = b as JoyButton
	e.pressed = down
	Input.parse_input_event(e)


## The seeds as they're laid out (tools/spread_seeds.py) against Seeds' table: the shops' prices are worked out from it.
func _seed_table_tests() -> void:
	var wrong: Array[String] = []
	var sold: Array = []
	for w in Session.WORLDS.size():
		var path := str(Session.WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1)))
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var there := {"isle:" + path: _seed_ns(d)}
		for n: Dictionary in d.nodes:
			if str(n.get("level", "")).begins_with("res://levels/"):
				var ns := _seed_ns(JSON.parse_string(FileAccess.get_file_as_string(str(n.level))))
				if not ns.is_empty():
					there[str(n.level)] = ns
		for place: String in there:
			var ns: Array = there[place]
			var span := Vector2i(20, 30) if place.begins_with("isle:") else Vector2i(6, 12)
			ns.sort()
			if ns != range(1, ns.size() + 1) or ns.size() != int(Seeds.COUNTS[w].get(place, 0)) or ns.size() < span.x or ns.size() > span.y:
				wrong.append("%s %d (table %d)" % [place, ns.size(), int(Seeds.COUNTS[w].get(place, 0))])
		if there.size() != (Seeds.COUNTS[w] as Dictionary).size():
			wrong.append("%s: %d places" % [path, there.size()])
		var sum := 0
		for v: int in Seeds.PETS[w]:
			sum += Seeds.price(v)
			sold.append(v)
			if Seeds.price(v) <= 0:
				wrong.append("pet %d is free" % v)
		if sum != Seeds.total(w):
			wrong.append("world %d: pets %d, seeds %d" % [w + 1, sum, Seeds.total(w)])
	check(wrong.is_empty(), "seeds: 6-12 in every level, 20-30 on every island, each numbered, as Seeds counts them (else: tools/spread_seeds.py --count) %s" % str(wrong))
	sold.sort()
	check(sold == Array(Followers.shop_pets()), "...and every shop pet is sold on one island, its prices adding up to the island's seeds")


func _seed_ns(x: Variant) -> Array:
	var out: Array = []
	if x is Dictionary:
		if str((x as Dictionary).get("type", "")) == "seed":
			out.append(int((x as Dictionary).get("n", 0)))
		for v: Variant in (x as Dictionary).values():
			out.append_array(_seed_ns(v))
	elif x is Array:
		for v: Variant in x:
			out.append_array(_seed_ns(v))
	return out


func _level3d_tests() -> void:
	print("== fully 3D levels")
	var file := "user://levels/_3d_test.json"
	var d := Level.blank_3d("meadow", "Test 3D")
	var ents: Array = d.sections.main.entities
	ents.append({"type": "captive", "cell": [4, 30], "sprout": 5})
	ents.append({"type": "seed", "cell": [9, 30], "n": 1})
	ents.append({"type": "medal", "cell": [10, 30], "n": 2})
	DirAccess.make_dir_recursive_absolute("user://levels")
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	Session.play_path = file
	await boot(2)
	var sec: Node = world.section
	check(sec != null and sec.players.size() == 2, "a 3D level starts straight in its 3D section")
	check(world.rescue_total == 1 and world.seeds_total == 1, "...and its caged sprouts and seeds count toward the level")
	if sec == null:
		Session.play_path = ""
		return
	# the course camera: behind the group, facing the way on (Start -> goal: north here), turning back to it
	check(is_equal_approx(float(sec.course_yaw), 0.0) and absf(float(sec.cam_pitch) - sec.COURSE_PITCH) < 0.01,
		"a 3D level's camera is the course camera, facing from the Start toward the goal")
	var cam: Camera3D = sec.camera
	check(cam.global_position.z > sec.players[0].global_position.z + 4.0, "...sitting behind the group")
	sec.cam_yaw = 1.2
	await ticks(1)
	sec.cam_yaw = 2.8
	await ticks(240)
	check(absf(float(sec.cam_yaw) - 2.8) < 0.01, "...it turns all the way round and stays where it's left (%.2f)" % float(sec.cam_yaw))
	sec.cam_yaw = 0.0
	sec.map.set_camera_dir(90)
	check(is_equal_approx(float(sec._course_yaw()), -PI / 2.0), "...or faces the way the level says (east)")
	sec.map.set_camera_mode("free")
	check(is_nan(float(sec._course_yaw())), "...and a free camera can be picked instead")
	sec.map.set_camera_mode("")
	sec.map.set_camera_dir(-1)
	# the power-up wheel in 3D: its pick comes as input and swaps the map's own power-ups (Session.map_powers)
	Session.storage[0] = ["wings", "lasso"]
	Session.map_powers[0] = ["speed"]
	Session.next_powers.erase(0)
	sec.input_provider = _provider  # (offline the section reads the pads itself: these presses are scripted)
	cur[0] = Vector3(0, 0, 2 << InputFrame.SWAP_SHIFT)
	await ticks(1)
	cur[0] = Vector3.ZERO
	await ticks(2)
	sec.input_provider = Callable()
	check(Session.map_powers_for(0) == ["speed", "lasso"] and Session.stored(0) == ["wings"] and sec.players[0].powers == ["speed", "lasso"],
		"3D: a wheel pick stacks the stored power-up with the map's own (%s, %s)" % [str(Session.map_powers_for(0)), str(Session.stored(0))])
	cur[0] = Vector3(0, 0, (WheelInput.DANCE_BASE + 3) << InputFrame.SWAP_SHIFT)
	sec.input_provider = _provider
	await ticks(1)
	cur[0] = Vector3.ZERO
	await ticks(20)
	var danced: String = sec.players[0].dance
	cur[0] = Vector3(0, -1, 0)
	await ticks(2)
	var walking: String = sec.players[0].dance
	cur[0] = Vector3(0, 0, InputFrame.SPIN)
	await ticks(2)
	cur[0] = Vector3.ZERO
	sec.input_provider = Callable()
	check(danced == "dance_jacks" and walking == "dance_jacks" and sec.players[0].dance == "",
		"3D: a dance pick dances (%s), walking keeps it (%s), and a spin stops it" % [danced, walking])
	Session.storage.erase(0)
	Session.map_powers.erase(0)
	var e0: float = world.elapsed
	world.section_got("medal", 2, 0)
	world.section_got("seed", 1, 1)
	world.section_got("captive", 5, 0)
	check(world.medals[1] and world.seed_found() == 1 and world.rescued == 1,
		"a crown, a seed and a sprout found in 3D are the level's")
	await ticks(60)
	var flag: Dictionary = (sec.things.things as Array).filter(func(t: Dictionary) -> bool: return str(t.type).begins_with("goal"))[0]
	var was_at: Vector3 = sec.players[1].global_position
	sec._devices[1] = BotBrain.DEVICE
	sec.players[1].global_position = (flag.at as Vector3) + Vector3(0, MapPlayer.FEET + 0.05, 0)
	sec.players[1].velocity = Vector3.ZERO
	await ticks(3)
	check(not flag.on and not p(1).finished and world.state == World.State.PLAYING, "a bot that lands on the goal leaves it to the people")
	sec._devices[1] = 101
	sec.players[1].global_position = was_at
	await ticks(1)
	sec.reach_goal(sec.players[0])
	await ticks(3)
	check(world.section == sec and p(0).finished and p(1).finished and world.state == World.State.RESULTS, "its goal flag clears the level")
	var end_screen: ClearScreen = sec.hud.clear_screen
	check(end_screen != null and world.hud.clear_screen == null and not world.level.visible and end_screen.text().contains("Course Clear!")
		and end_screen.text().contains("Rescued"), "...its results over the 3D level itself, never back in an empty side-on one")
	await ticks(45)
	check((sec.players as Array).all(func(q: MapPlayer) -> bool: return q.cheer_t > 0.0), "...where everyone's cheering")
	check(world.elapsed >= e0 + 0.9, "...on the level's clock, which ran on in 3D (%.1f s)" % (world.elapsed - e0))
	# bubbles in a 3D level: a knock-out costs a life and floats you in a bubble; with none left you sit out
	await boot(2)
	world.lives_on = true
	for q in world.players:
		q.lives = 2
	var s2: Node = world.section
	var m0: MapPlayer = s2.players[0]
	m0.invuln = 0.0
	Session.map_powers[0] = []
	m0.set_powers([])
	s2.hurt_player(m0, m0.global_position + Vector3(-1, 0, 0))
	check(m0.bubble and p(0).lives == 1, "in a 3D level a knock-out costs a life and floats you in a bubble")
	(s2.players[1] as MapPlayer).global_position = m0.global_position
	await until(func() -> bool: return not m0.bubble, 90)
	check(not m0.bubble and not m0.out, "...a friend pops you back in")
	var m1 := s2.players[1] as MapPlayer  # (stepped off: dropped right on top, they'd have landed on m0's head and ridden it)
	if m1.carrier != null:
		MapStacking.detach(m1, Vector3.ZERO)
	m1.global_position = m0.global_position + Vector3(4, 0, 0)
	await ticks(90)
	m0.invuln = 0.0
	p(0).lives = 1
	s2.hurt_player(m0, m0.global_position + Vector3(-1, 0, 0))
	check(m0.out and not m0.bubble and p(0).lives == 0 and world.section != null, "...with no lives left you sit out")
	# lives: knocked out in 3D costs one, and when everyone's out it's game over
	await boot(2)
	world.lives_on = true
	for q in world.players:
		q.lives = 1
	world.section_ko(0)
	check(p(0).lives == 0 and world.section != null, "with lives on, a knock-out in 3D costs a life")
	world.section_ko(1)
	await ticks(3)
	check(world.section != null and world._game_over and world.section.hud.clear_screen.text().contains("GAME OVER"), "...and everyone out is game over, in 3D")
	world.lives_on = false
	Session.lives.clear()
	Session.play_path = ""
	DirAccess.remove_absolute(file)


## 2D hubs (hub_door.gd): a level's doors lead into other levels and back out of the same door, shut doors
## stay shut, and a house runs the islands' little games right there.
func _hub_tests() -> void:
	print("== 2D hubs: level doors and houses")
	var hub_file := "user://levels/_hub_test.json"
	var target := "res://tests/levels/classic_2.json"
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/levels/classic_1.json"))
	(d.entities as Array).append({"type": "level_door", "x": 6, "y": 8, "id": "d7", "level": target})
	(d.entities as Array).append({"type": "level_door", "x": 12, "y": 8, "id": "shut", "level": target, "needs": "res://nope.json"})
	(d.entities as Array).append({"type": "house_door", "x": 16, "y": 8, "id": "h1", "kind": "items"})
	(d.entities as Array).append({"type": "hub_place", "x": 0, "y": 14, "name": "Test Town", "w": 60, "h": 20})
	DirAccess.make_dir_recursive_absolute("user://levels")
	var f := FileAccess.open(hub_file, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	Session.hubs.clear()
	Session.play_path = hub_file
	Session.hub_arrive = "d7"
	await boot(2)
	var door: Entity = world.find_door("d7")
	check(door != null and absf(p(0).position.x - door.position.x) < 80.0 and absf(p(1).position.x - door.position.x) < 80.0,
		"coming back to a hub, everyone stands at the door they went in by")
	check(Session.hub_arrive == "", "...(and only once: a restart starts at the spawn)")
	await ticks(40)
	cur[0] = Vector3(0, -1, 0)
	await ticks(3)
	cur[0] = Vector3.ZERO
	check(left_to == "res://scenes/world.tscn" and Session.play_path == target and Session.hubs.size() == 1
		and str(Session.hubs[0].path) == hub_file and str(Session.hubs[0].door) == "d7",
		"Up at a level's entrance plays its level, remembering the hub and the door")
	# a shut door
	Session.hubs.clear()
	Session.play_path = hub_file
	await boot(2)
	var shut: Entity = world.find_door("shut")
	check(shut != null and not shut.is_open() and world.find_door("d7").is_open(), "a door whose `needs` isn't cleared is shut")
	p(0).position = shut.position + Vector2(0, -Tuning.FEET_Y - 2.0)
	await ticks(45)
	cur[0] = Vector3(0, -1, 0)
	await ticks(3)
	cur[0] = Vector3.ZERO
	check(left_to == "" and Session.hubs.is_empty(), "...and Up there goes nowhere")
	# the house: the Item House's chests, a turn each
	var house: Entity = world.find_door("h1")
	Session.house_used.erase(hub_file + "#h1@0")
	p(0).position = house.position + Vector2(0, -Tuning.FEET_Y - 2.0)
	await ticks(10)
	var before := Session.stored(0).size() + Session.queued(0).size()
	cur[0] = Vector3(0, -1, 0)
	await ticks(3)
	cur[0] = Vector3.ZERO
	check(world._own.is_open(0) and world._own.menus[0].menu is MapMenus.Chests, "Up at a house opens its game (the Item House's chests)")
	check(world._own.menus[0].view is HouseView and not world._own.is_open(1), "...on a screen of its own, for them alone")
	var x0 := p(1).position.x
	cur[1] = Vector3(1, 0, 0)
	await ticks(30)
	cur[1] = Vector3.ZERO
	check(absf(p(1).position.x - x0) > 20.0, "...while P2 plays on")
	for i in 700:  # (looked in, shuffled, one picked)
		cur[0] = Vector3(1 if i % 4 == 2 else 0, 0, J if i % 4 == 0 else 0)
		await ticks(1)
		if not world._own.is_open(0):
			break
	cur[0] = Vector3.ZERO
	check(not world._own.is_open(0) and Session.stored(0).size() + Session.queued(0).size() > before, "their prize goes to their storage")
	await ticks(10)
	cur[0] = Vector3(0, -1, 0)
	await ticks(3)
	cur[0] = Vector3.ZERO
	check(not world._own.is_open(0), "the house is used up until another level is cleared")
	# fast travel: P1 holds RB, the group hops to the next open door (the shut one skipped), LB back
	Session.hubs.clear()
	Session.play_path = hub_file
	await boot(2)
	await ticks(20)
	check(world._place == "Test Town", "walking in a named place puts its name in the title")
	var d7: Entity = world.find_door("d7")
	var h1: Entity = world.find_door("h1")
	p(0).position = d7.position + Vector2(-200, -Tuning.FEET_Y - 2.0)
	await ticks(2)
	cur[0] = Vector3(0, 0, InputFrame.NEXT)
	await ticks(30)
	check(absf(p(0).position.x - d7.position.x) > 100.0, "a short hold of RB doesn't travel")
	await ticks(40)
	cur[0] = Vector3.ZERO
	check(absf(p(0).position.x - d7.position.x) < 80.0 and absf(p(1).position.x - d7.position.x) < 80.0,
		"P1 holding RB in a hub: everyone hops to the next door")
	await ticks(3)
	cur[0] = Vector3(0, 0, InputFrame.NEXT)
	await ticks(70)
	cur[0] = Vector3.ZERO
	check(absf(p(0).position.x - h1.position.x) < 80.0, "...again: past the shut door to the house")
	await ticks(3)
	cur[0] = Vector3(0, 0, InputFrame.PREV)
	await ticks(70)
	cur[0] = Vector3.ZERO
	check(absf(p(0).position.x - d7.position.x) < 80.0, "...and holding LB goes back a door")
	# out of the level a door led into: back to the hub, out of that door
	Session.hubs = [{"path": hub_file, "door": "d7"}]
	Session.play_path = target
	await boot(2)
	check(world._pause_options().has("Back to hub"), "a level played from a hub's door goes back to the hub (pause: Back to hub)")
	world._back_to_hub()
	check(left_to == "res://scenes/world.tscn" and Session.play_path == hub_file and Session.hub_arrive == "d7"
		and Session.hubs.is_empty(), "...out of the door it was entered by")
	Session.hubs.clear()
	Session.hub_arrive = ""
	Session.play_path = ""
	Session.house_used.erase(hub_file + "#h1@0")
	DirAccess.remove_absolute(hub_file)


## King Clucksworth (boss_chicken.gd): wakes with his arena's channel, picks his moves in turn, is open while
## dazed or winded, and beaten he gives everyone his chick.
func _chicken_tests() -> void:
	print("== King Clucksworth")
	await boot(2)
	var home := p(0).position + Vector2(260, 0)
	var k: Entity = world.spawn("boss_chicken", home, {"channel": 9, "hp": 2})
	for i in 30:
		world.power_channel(9)
		await ticks(1)
	check(int(k.get("state")) != 0, "his arena's channel wakes him")
	var moves := {}
	for i in 600:
		world.power_channel(9)
		if not is_instance_valid(k) or k.dying:
			break
		moves[int(k.get("state"))] = true
		if absf(k.position.x - home.x) > 360.0 or k.position.y > home.y + 40.0:  # (an arena's walls, in the open level)
			k.position = Vector2(home.x + clampf(k.position.x - home.x, -360.0, 360.0), minf(k.position.y, home.y))
			k.velocity.x = 0.0
			if int(k.get("state")) == 2:
				k.set("state", 3)
				k.set("timer", 1.0)
		p(0).invuln = 1.0
		p(1).invuln = 1.0
		await ticks(1)
	check(is_instance_valid(k) and not k.dying, "...and keeps going (still there after 10 s: %s)" % (str(k.position) if is_instance_valid(k) else "gone"))
	if not is_instance_valid(k):
		return
	check(moves.size() >= 4, "he struts, peck-rushes, flaps and lays eggs in turn (%d of his states seen)" % moves.size())
	var had := Session.pets_of(0).has(87)
	k.set("state", 3)  # dazed
	k.set("timer", 2.0)
	k.set("hurt_t", 0.0)
	k.call("_take_hit")
	k.set("hurt_t", 0.0)
	k.call("_take_hit")
	check(k.dying, "two hits beat him (hp 2)")
	check(Session.pets_of(0).has(87) and Session.pets_of(1).has(87) and Followers.boss_pet(87) and not had,
		"beaten, his chick (a new pet) joins everyone playing")
	await ticks(30)


## The 3D boss levels (tools/make_3d_boss_levels.py): each starts in its 3D course with its boss in an arena;
## walking in shuts the walls, beaten they sink, and the goal past it clears the level.
const BOSS_3D := ["blob_3d", "chicken_3d", "golem_3d", "phantom_3d", "skeleton_3d", "dragon_3d", "bull_3d",
	"captain_3d", "pharaoh_3d", "ufo_3d"]


func _boss3d_tests() -> void:
	print("== 3D boss levels")
	var good := 0
	var clean := 0
	var lasso_miss: Array[String] = []
	for lv: String in BOSS_3D:
		Session.play_path = "res://levels/%s.json" % lv
		await boot(2)
		var sec: Node = world.section
		if sec == null or sec.arenas == null or sec.arenas.list.size() != 1:
			print("    %s: no 3D section with one arena" % lv)
			continue
		var a: Dictionary = sec.arenas.list[0]
		var boss: MapEnemies.Foe = a.boss
		if boss != null and boss.type == "boss_" + lv.trim_suffix("_3d") and boss.alive and int(a.state) == MapArenas.OPEN:
			good += 1
		else:
			print("    %s: its arena has no boss of its own" % lv)
		# the lasso lands on this boss too (in its fight, from beside it)
		if boss != null:
			var r: Rect2 = a.rect
			var mp: MapPlayer = sec.players[0]
			mp.global_position = sec.map.cell_top(sec.map.cell_of(Vector3(r.get_center().x, 0, r.end.y - 2.0))) + Vector3.UP
			await until(func() -> bool: return int(a.state) == MapArenas.SHUT, 30)
			await until(func() -> bool: return not sec.arenas.holding(), 600)
			await ticks(30)
			boss.hurt_t = 0.0
			var to_b := Vector3(boss.at.x - mp.global_position.x, 0, boss.at.z - mp.global_position.z)
			if to_b.length() < 0.1:
				to_b = Vector3.FORWARD
			mp.global_position = Vector3(boss.at.x, mp.global_position.y, boss.at.z) - to_b.normalized() * (boss.reach + 1.6)
			mp.face_dir = to_b.normalized()
			mp.powers.assign(["lasso"])
			sec.weapons.cooldown.clear()
			var c0 := boss.chips
			var h0 := boss.hp
			sec.weapons.fire(mp)
			var high := absf(boss.at.y + boss.tall * 0.5 - mp.global_position.y) >= Tuning.LASSO_REACH * MapPlayer.MAP_SCALE * 0.9
			if boss.chips == c0 and boss.hp == h0 and MapBosses.can_chip(boss) and not high:  # (one cruising up out of the rope's reach: fair)
				lasso_miss.append("%s (phase %d, reach %.1f, tall %.1f)" % [lv, boss.phase, boss.reach, boss.tall])
			mp.powers.clear()
		if MapCheck.run(sec.map).all(func(q: Dictionary) -> bool: return not q.error):
			clean += 1
		else:
			print("    %s: %s" % [lv, str(MapCheck.run(sec.map).filter(func(q: Dictionary) -> bool: return q.error))])
	check(good == BOSS_3D.size(), "every 3D boss level starts in 3D with its own boss in an arena (%d of %d)" % [good, BOSS_3D.size()])
	check(clean == BOSS_3D.size(), "...and the Island Editor's checker finds no problems in any of them")
	check(lasso_miss.is_empty(), "...and a lasso thrown at each boss from beside it lands %s" % str(lasso_miss))
	# one played through: in, the walls go up, beaten they come down, then the goal
	Session.play_path = "res://levels/blob_3d.json"
	await boot(2)
	var sec: Node = world.section
	if sec == null or sec.arenas.list.is_empty():
		Session.play_path = ""
		return
	var a: Dictionary = sec.arenas.list[0]
	var rect: Rect2 = a.rect
	var mid := rect.get_center()
	var m0: MapPlayer = sec.players[0]
	m0.global_position = sec.map.cell_top(sec.map.cell_of(Vector3(mid.x, 0, rect.end.y - 2.0))) + Vector3.UP
	await until(func() -> bool: return int(a.state) == MapArenas.SHUT, 30)
	var m1: MapPlayer = sec.players[1]
	check(int(a.state) == MapArenas.SHUT and rect.has_point(Vector2(m1.global_position.x, m1.global_position.z)),
		"walking into a 3D boss arena shuts it, and pulls everyone in")
	var boss: MapEnemies.Foe = a.boss
	# the lasso on a 3D boss: thrown at it from beside it, it lands a chip (as in a level)
	await until(func() -> bool: return not sec.arenas.holding(), 600)
	await ticks(20)
	boss.hurt_t = 0.0
	var to_boss := Vector3(boss.at.x - m0.global_position.x, 0, boss.at.z - m0.global_position.z)
	m0.global_position = boss.at - to_boss.normalized() * (boss.reach + 1.6) + Vector3.UP * 0.9
	m0.face_dir = to_boss.normalized()
	m0.powers.assign(["lasso"])
	var chips_before := boss.chips
	var hp_before := boss.hp
	sec.weapons.cooldown.clear()
	sec.weapons.fire(m0)
	check(boss.chips > chips_before or boss.hp < hp_before,
		"a lasso thrown at a 3D boss from beside it lands (chips %d -> %d, phase %d)" % [chips_before, boss.chips, boss.phase])
	m0.powers.clear()
	# everyone down and back at the checkpoint outside: the fight resets (walls gone, the boss healed and home)
	await until(func() -> bool: return not sec.arenas.holding(), 600)
	await ticks(30)
	boss.hurt_t = 0.0
	MapBosses.take_hit(sec.enemies, boss)
	var spawn: Vector3 = a.spawn
	for q: MapPlayer in sec.players:
		q.global_position = sec.map.cell_top(sec.map.cell_of(Vector3(mid.x, 0, rect.end.y + 6.0))) + Vector3(q.slot * 1.2, 1.0, 0)
		q.velocity = Vector3.ZERO
	await ticks(2)
	check(int(a.state) == MapArenas.OPEN and a.walls == null and boss.hp == boss.max_hp and boss.phase == 0
		and boss.at.distance_to(spawn) < 0.01 and sec.arenas.fighting() == null,
		"...everyone back outside (gone down, at a checkpoint), the fight resets: walls down, the boss healed and home")
	m0.global_position = sec.map.cell_top(sec.map.cell_of(Vector3(mid.x, 0, rect.end.y - 2.0))) + Vector3.UP
	await until(func() -> bool: return int(a.state) == MapArenas.SHUT, 30)
	check(int(a.state) == MapArenas.SHUT, "...and walking back in starts it again")
	while boss.alive:
		boss.hurt_t = 0.0
		MapBosses.take_hit(sec.enemies, boss)
	await until(func() -> bool: return int(a.state) == MapArenas.DONE, 60)
	check(int(a.state) == MapArenas.DONE and world.section != null, "...beaten, its walls come down and the level goes on")
	sec.reach_goal(m0)
	await ticks(3)
	check(p(0).finished and p(1).finished, "...and the goal past it clears the level")
	Session.play_path = ""

## What another machine, or a save someone sent, can't do.
func _security() -> void:
	print("== security: saves and other machines' messages")
	check(Session.safe_text('[a]\n\nx={"name": "Object( is just a word)", "n": [1, 2.5, Color(1, 0, 0, 1)]}\n'), "a plain save reads, whatever its words say")
	for bad: String in ['x=Object(Node,"script":null)', 'x=[Resource("res://a.gd")]', 'x={"a": "b\\"c", "d": ExtResource("1")}', 'x=Object\n(Node)']:
		check(not Session.safe_text("[a]\n\n" + bad), "...but one that makes objects is refused (%s)" % bad.left(24).c_escape())
	var path := "user://_security_test.cfg"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('[a]\n\nx=Object(Node,"name":"n")\n')
	f.close()
	var cfg := ConfigFile.new()
	check(Session.load_cfg(cfg, path) == ERR_FILE_CORRUPT and cfg.get_sections().is_empty(), "...before any of it is made")
	var good := ConfigFile.new()
	good.set_value("s", "v", {"wallets": {0: 5}, "looks": [Color.RED, "a\"b"], "t": &"n"})
	good.save(path)
	check(Session.load_cfg(cfg, path) == OK and cfg.get_value("s", "v") == good.get_value("s", "v"), "a real save comes back the same")
	DirAccess.remove_absolute(path)
	var pw := Session.clean_powers({0: ["speed", "nonsense", 7, "jump"], 99: ["speed"], "x": ["speed"], 1: 5, 2: ["speed"].duplicate()})
	check(pw == {0: ["speed", "jump"], 2: ["speed"]}, "a guest's power-ups: real ones, for real players (%s)" % str(pw))
	var ow := Session.clean_owned({"hats": 3, "pets": [1, "a"], "costume": [], "trail": "gold", "deep": [[[[[[1]]]]]], "n": self})
	check(not ow.has("hats") and ow.pets == [1] and not ow.has("costume") and ow.trail == "gold" and ow.n == null, "...and what they own, the right kinds of thing")
	check(Net.clean_event({"op": "sin", "slot": 0}).is_empty() and Net.clean_event({}).is_empty(), "a guest can't send the host's own events")
	check(Net.clean_event({"op": "travel", "map": "m", "wire": 3, "peer": 1, "x": {}}) == {"op": "travel", "map": "m"}, "...nor say whose slot something is")
	check(Net.clean_event({op = "join", device = 2, name = "Sam"}) == {"op": "join", "device": 2, "name": "Sam"}, "...while a real one goes through whole")
	var room := 0
	for i in 500:
		room += int(Net.room_for_ask(-77))
	Net._asks.erase(-77)
	check(room == Net.ASKS_MAX, "a flood of requests is cut off (%d of 500 heard)" % room)
	# a machine that sends one frame from far ahead, then leaves: nobody waits for the ones between
	var sent: Array[int] = []
	var ls := Lockstep.new(1, 2, {0: 0})
	ls.read_device = func(_d: int, _t: int) -> Vector3: return Vector3.ZERO
	ls.send_frames = func(t: int, _b: PackedByteArray) -> void: sent.append(t)
	ls.send_hash = func(_t: int, _h: int) -> void: pass
	ls.started = true
	var one := PackedByteArray([1])
	one.append_array(InputFrame.new().encode())
	ls.produce(0)
	ls.receive(ls.delay + 1, one)
	ls.receive(ls.delay + 40, one)
	ls.receive(1 << 30, one)
	check(not ls._frames.has(1 << 30), "a frame from an impossible tick isn't kept")
	ls.drop([1])
	var ran := 0
	for t in range(1, ls.delay + 80):
		ls.produce(t - 1)
		if not ls.has_tick(t):
			break
		ls.simulated(t, func() -> PackedFloat64Array: return PackedFloat64Array())
		ran = t
	check(ran == ls.delay + 79, "...and one sent early by someone who left stalls nobody (ran to %d)" % ran)
