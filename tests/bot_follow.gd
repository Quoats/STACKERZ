extends Node

## How well do the bots keep up with a person? (not one of run_tests' suites; run it on its own, headless):
##   godot --headless --fixed-fps 60 --path . res://tests/bot_follow.tscn -- --levels=w1_1,w3_4 --skill=5
## A stand-in person goes through real levels, 3D levels and islands the way a person would - running, jumping,
## stopping now and then, fidgeting about on the spot - along a route worked out from the level alone, the same every
## time whatever the bots do. Five bots follow. For each level:
##   near    how much of the time they were close by while the person stood about
##   lost    how much of the time they were a long way off
##   warps   times they gave up and warped (per bot, a minute)
##   deaths  times they died (per bot, a minute)
##   stuck   seconds a minute a far-off bot wasn't getting anywhere
##   bunched how much of the standing about was spent standing in someone else
##   fuss    tiles walked about a minute while the person just stood there
##   turns   times they swung right round and back again inside half a second (a minute)
##   presses button presses a second
##   home    how many of them got to the end on foot, without one warp on the way
##   down    how much of the time they were knocked out (in a bubble)
##   done    how many finished the level themselves, and how long they took (speedrunners: --traits=8)

const LEVELS_2D := ["w1_1", "w2_1", "w3_1", "w3_7", "roost_1", "w5_1", "w5_3", "w6_3", "w7_1", "w7_2", "w7_3", "w8_1", "w8_2"]
const LEVELS_3D := ["meadow_run_3d", "clover_climb_3d", "frost_run_3d", "castle_run_3d"]
const ISLANDS := ["world_1", "world_2", "dragon_roost", "pirate_cove"]
const BOTS := 5
const T := 64.0

var skill := 5
var secs := 75.0
var traits := BotBrain.DEFAULT_TRAITS
var alone := false              # --norescue: nobody goes back for anyone in a bubble (3D), to compare
var only := 0                   # only the first so many of the bots have --traits; the rest are as they come (0: all of them)
var trace := ""
var wait := 0                   # --seed=N: starts a little later each (the bots' own choices come out differently)
var step2 := 6
var rows: Array = []


func _ready() -> void:
	if name != "FollowRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "FollowRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	process_physics_priority = -50  # (the person's moved before the world's tick)
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	MiniPause.big_only = true
	var levels: Array = LEVELS_2D + LEVELS_3D + ISLANDS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--skill="):
			skill = int(a.get_slice("=", 1))
		elif a.begins_with("--secs="):
			secs = float(a.get_slice("=", 1))
		elif a.begins_with("--traits="):
			traits = int(a.get_slice("=", 1))
		elif a == "--norescue":
			alone = true
		elif a == "--nofun":  # (no dancing or tag: just how well they follow)
			BotPal.on = false
		elif a.begins_with("--only="):
			only = int(a.get_slice("=", 1))
		elif a.begins_with("--seed="):
			wait = int(a.get_slice("=", 1)) * 37
		elif a.begins_with("--trace="):
			trace = a.get_slice("=", 1)
	for lv: String in levels:
		if ResourceLoader.exists("res://maps/%s.json" % lv) or FileAccess.file_exists("res://maps/%s.json" % lv):
			await _island(lv)
		elif lv.ends_with("_3d"):
			await _level3d(lv)
		else:
			await _level2d(lv)
	for r: String in rows:
		print(r)
	get_tree().quit()


func _roster() -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in BOTS:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = i + 2, bot_skill = skill, bot_traits = traits if only == 0 or i < only else BotBrain.DEFAULT_TRAITS,
			bot_warp = BotBrain.WARP_DEFAULT})


# --- what's measured, in a level or on an island -----------------------------------------------------------------

var n_ticks := 0
var stand := 0
var m_near := 0
var m_lost := 0
var m_warps := 0
var m_deaths := 0
var m_stuck := 0
var m_bunch := 0
var m_turns := 0
var m_press := 0
var m_fuss := 0.0
var m_down := 0
var was: Array = []         # per bot: {at: where it was each tick of the last second, dir, turned, held, dead, warped}
var standing := false       # the person's stopped
var stood := 0              # ...for this many ticks


func _reset() -> void:
	n_ticks = 0; stand = 0; m_near = 0; m_lost = 0; m_warps = 0; m_deaths = 0; m_stuck = 0; m_bunch = 0; m_turns = 0; m_press = 0; m_fuss = 0.0; m_down = 0
	stood = 0
	was.clear()
	for i in BOTS:
		was.append({at = [], dir = Vector2.ZERO, turned = -1000, held = 0, dead = false, warped = 0})


## One bot this tick, in tiles: where it is, the person, the others.
func _measure(i: int, at: Vector3, lead: Vector3, others: Array, inp: InputFrame, dead: bool, width: float) -> void:
	var w: Dictionary = was[i]
	var d := at.distance_to(lead)
	if dead and not w.dead:
		m_deaths += 1
	w.dead = dead
	if inp.held & InputFrame.BOT_SAYS == InputFrame.BOT_WARP:
		m_warps += 1
		w.warped += 1
		w.at.clear()
	elif standing and stood > 90 and not w.at.is_empty():
		m_fuss += at.distance_to(w.at[-1])
	w.at.append(at)
	if w.at.size() > 60:
		w.at.pop_front()
	if dead:
		m_down += 1
		return
	if d > 11.0:
		m_lost += 1
	if d > 5.0 and w.at.size() >= 60:
		var far := 0.0
		for q: Vector3 in w.at:
			far = maxf(far, q.distance_to(at))
		if far < 0.5:
			m_stuck += 1
	if standing and stood > 90:
		stand += 1
		if d < 5.0:
			m_near += 1
		for o: Vector3 in others:
			if absf(o.y - at.y) < 0.5 and Vector2(o.x - at.x, o.z - at.z).length() < width:
				m_bunch += 1
				break
	var dir := Vector2(inp.move_x, inp.move_y)
	if dir.length() > 0.25:
		if w.dir != Vector2.ZERO and dir.normalized().dot(w.dir) < -0.5:
			if n_ticks - int(w.turned) < 30:
				m_turns += 1
			w.turned = n_ticks
		w.dir = dir.normalized()
	var fresh := inp.held & ~int(w.held) & ~InputFrame.BOT_MOVES
	while fresh != 0:
		m_press += fresh & 1
		fresh >>= 1
	w.held = inp.held


func _row(lv: String, home: int, bots_ms: float) -> void:
	var per := maxf(float(n_ticks) * BOTS, 1.0)
	var mins := per / 3600.0
	var done := was.filter(func(b: Dictionary) -> bool: return b.has("done")).map(func(b: Dictionary) -> float: return b.done)
	if not done.is_empty():
		print("DONE %s: %d of %d in %.0f s" % [lv, done.size(), BOTS, done.reduce(func(a: float, b: float) -> float: return a + b) / done.size()])
	rows.append("FOLLOW %-16s %4.0fs  near %3.0f%%  lost %3.0f%%  warps %5.2f  deaths %5.2f  stuck %5.1f  bunched %3.0f%%  fuss %5.1f  turns %5.1f  presses %4.1f  home %d/%d  down %4.1f%%  %.2f ms" % [
		lv, n_ticks / 60.0, 100.0 * m_near / maxf(stand, 1.0), 100.0 * m_lost / per, m_warps / mins, m_deaths / mins,
		m_stuck / 60.0 / mins, 100.0 * m_bunch / maxf(stand, 1.0), m_fuss / maxf(stand / 3600.0, 0.001), m_turns / mins, m_press / (per / 60.0), home, BOTS, 100.0 * m_down / per, bots_ms])
	print(rows[-1])


# --- a level -----------------------------------------------------------------------------------------------------

var world: World
var line: Array = []   # the person's path, a tick at a time: [position, velocity, on the ground, facing, standing about]
var at_tick := 0       # where in it (a ride on a moving platform is one entry - ["ride", the platform, from, to] - that takes as long as it takes)
var now: Array = []    # the person this tick
var ride_phase := 0    # waiting for it, hopping on, riding, hopping off
var ride_k := 0.0
var ride_from: Variant = null


func _level2d(lv: String) -> void:
	_roster()
	Session.levels_override.assign(["res://levels/%s.json" % lv])
	Session.level_index = 0
	world = load("res://scenes/world.tscn").instantiate()
	world.input_provider = func(_slot: int, _t: int) -> Vector3:
		var k: Array = now if not now.is_empty() else [Vector2.ZERO, Vector2.ZERO, true, 1, true]
		return Vector3(signf(k[1].x) if absf(k[1].x) > 20.0 else 0.0, 0.0, InputFrame.RUN if absf(k[1].x) > 250.0 else 0)
	get_tree().root.add_child(world)
	await get_tree().physics_frame
	for e in world.entities:  # (the doors along the way stand open: what's measured is following, not puzzles)
		if e.type == "quake_block":  # (and the blocks it takes everyone to pound)
			e.alive = false
			(e.body.get_child(0) as CollisionShape2D).set_deferred(&"disabled", true)
		if e.type == "gate":
			e.alive = false
			e.shape.set_deferred(&"disabled", true)
	now = []
	line = _timeline(_route2d())
	if line.is_empty():
		print("FOLLOW %s: no way through for the person" % lv)
		world.queue_free()
		await get_tree().process_frame
		return
	for i in wait:
		await get_tree().physics_frame
	_reset()
	for p in world.players:
		p.place(Vector2(maxf((line[0][0] as Vector2).x - 50.0 * p.slot, 48.0 + 8.0 * p.slot), (line[0][0] as Vector2).y) if p.slot > 0 else line[0][0], false)
	at_tick = 0
	World.laps.clear()
	World.laps_on = true
	var total := mini(line.size(), int(secs * 60.0)) + 480
	for i in total:
		_next(line)
		_be2d()
		await get_tree().physics_frame
		var lead := world.players[0]
		standing = now[4]
		stood = stood + 1 if standing else 0
		n_ticks += 1
		for b in BOTS:
			var p := world.players[b + 1]
			var others: Array = []
			for q in world.players:
				if q != p and not q.dead:
					others.append(Vector3(q.position.x / T, q.position.y / T, 0.0))
			_measure(b, Vector3(p.position.x / T, p.position.y / T, 0.0), Vector3(lead.position.x / T, lead.position.y / T, 0.0),
				others, p.input, p.dead, 0.75)
			if p.finished and not was[b].has("done"):
				was[b].done = i / 60.0
			if trace != "" and i % step2 == 0:
				var m := p.bot_mind as BotMind
				var by := ""
				for e in world.entities:
					if e.alive and e.type != "coin" and e.position.distance_to(p.position) < 150.0:
						by += " %s@%.1f,%.1f" % [e.type, e.position.x / T, e.position.y / T]
				print("M %d b%d %.1f,%.1f P %.1f,%.1f v %d,%d g%d j%d in %.1f,%d hop %s plan %s spot %s mv%s still %d shuts %d %s" % [i, b, p.position.x / T, p.position.y / T, lead.position.x / T, lead.position.y / T,
					int(p.velocity.x), int(p.velocity.y), int(p.grounded), p.jumps_used, p.input.move_x, p.input.held,
					"-" if p.bot_hop.is_empty() else ("none" if p.bot_hop.has("none") else "k%d L%.1f>%.1f,%.1f" % [p.bot_hop.kind, p.bot_hop.launch / T, p.bot_hop.land.x / T, p.bot_hop.land.y / T]),
					("-" if m.plan.is_empty() else "t%d h%d s%d x%.1f" % [world.tick_count - int(m.plan.t0), m.plan.hold, m.plan.second, m.plan.tx / T]) if m else "", str((m.spot as Vector2) / T) if m and m.spot is Vector2 else ("-" if m == null or not m.ahead is Vector2 else "ahead%.1f,%.1f" % [(m.ahead as Vector2).x / T, (m.ahead as Vector2).y / T]), m.moving if m else false, m.still if m else 0, m.shuts if m else 0, "DEAD" if p.dead else ("UP" if p.carrier else ("LOAD" if p.carried else ("" if m == null else m.doing))) + ("" if m == null or m.board == null or not is_instance_valid(m.board) else " BOARD@%.1f,%.1f %s" % [m.board.position.x / T, m.board.position.y / T, m.hop_how]) + by])
			if trace == "2" and i % 15 == 0:
				print("TRACE %s t %d bot %d at (%.1f, %.1f) person (%.1f, %.1f) plan '%s' hop %s stuck %.1f in (%.2f, %d)" % [lv, i, b, p.position.x / T, p.position.y / T,
					lead.position.x / T, lead.position.y / T, p.bot_plan, str(p.bot_hop), p.bot_stuck, p.input.move_x, p.input.held])
	World.laps_on = false
	var home := 0
	var end: Vector2 = now[0]
	for b in BOTS:
		var p := world.players[b + 1]
		home += int(not p.dead and p.position.distance_to(end) < 7.0 * T and int(was[b].warped) == 0)
	_row(lv, home, float(World.laps.get("input + bots", 0)) / 1000.0 / maxf(n_ticks, 1.0))
	world.queue_free()
	line = []
	await get_tree().process_frame


## The next tick of a path: its next entry, or a bit more of the ride it's on.
func _next(path: Array) -> void:
	var k: Array = path[mini(at_tick, path.size() - 1)]
	if k[0] is String:
		if not _ride(k):
			return
		at_tick += 1
		k = path[mini(at_tick, path.size() - 1)]
	now = k
	at_tick += 1


## A ride on a moving platform: wait till it's near, hop on, go along with it, hop off once the far side's near. True: done.
func _ride(k: Array) -> bool:
	var flat := k[1] is Entity
	var from: Variant = k[2]
	var to: Variant = k[3]
	var deck: Variant  # (where someone in the middle of it stands)
	var half: float
	if flat:
		deck = (k[1] as Entity).position + Vector2(0.0, -12.0 - Tuning.FEET_Y)
		half = float(k[1].size.x) * 0.5 - 20.0
	else:
		var th: Dictionary = k[1]
		deck = (th.at as Vector3) + Vector3(0.0, 0.4 + MapPlayer.FEET, 0.0)
		half = ((th.shape as CollisionShape3D).shape as BoxShape3D).size.x * 0.5
	var unit := 64.0 if flat else 2.0
	var still: Variant = Vector2.ZERO if flat else Vector3.ZERO
	var apart := func(a: Variant, b: Variant) -> bool:
		if flat:
			return absf(a.x - b.x) < half + 2.6 * unit and absf(a.y - b.y) < 2.6 * unit
		return Vector2(a.x - b.x, a.z - b.z).length() < 1.9 * unit and absf(a.y - b.y) < 2.5
	match ride_phase:
		0:
			now = [from, still, true, now[3], false]
			if apart.call(from, deck):
				ride_phase = 1
				ride_k = 0.0
		1, 3:
			ride_k += 1.0 / 34.0
			var a: Variant = from if ride_phase == 1 else ride_from
			var b: Variant = deck if ride_phase == 1 else to
			var at: Variant = a.lerp(b, minf(ride_k, 1.0))
			at.y += (-1.0 if flat else 1.0) * 1.3 * unit * 4.0 * ride_k * (1.0 - ride_k)
			var face: Variant = (1 if b.x >= a.x else -1) if flat else Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
			now = [at, (b - a) * (60.0 / 34.0), false, face, false]
			if ride_k >= 1.0:
				ride_phase += 1
				now = [b, still, true, face, false]
				if ride_phase == 4:
					ride_phase = 0
					return true
		2:
			now = [deck, still, true, now[3], false]
			if apart.call(deck, to):
				ride_phase = 3
				ride_k = 0.0
				ride_from = deck
	return false


func _be2d() -> void:
	var p := world.players[0]
	var k := now
	if p.carrier != null:  # (come down on someone's head: straight off again, as anyone would)
		p.carrier.carried = null
		p.carrier = null
	p.position = k[0]
	p.velocity = k[1]
	p.grounded = k[2]
	p.facing = k[3]
	p.invuln = 1.0
	p.jumps_used = 0 if k[2] else 1
	if k[2]:
		p.last_ground = k[0]


func _stands(c: Vector2i) -> bool:
	return _floors.has(c + Vector2i(0, 1)) and not _wall(c)  # (a person fits a gap one tile high)


func _wall(c: Vector2i) -> bool:
	var ch := world.level.ch_str(c.x, c.y)
	return Level.SOLID_CELL.contains(ch) or ch == "/" or ch == "\\" or ch == "-"


var _floors := {}
var _movers: Array = []  # the moving platforms: [it, the cells someone stands on along its way]


## From the start to just before the goal, a cell at a time: [[cell, kind: "walk" or "hop"], ...].
func _route2d() -> Array:
	var lv := world.level
	_floors.clear()
	for y in lv.height:
		for x in range(1, lv.width - 1):
			var ch := lv.ch_str(x, y)
			if "#%p=B?C-IN<>X".contains(ch):
				_floors[Vector2i(x, y)] = true
	var goal := Vector2i(-1, -1)
	_movers.clear()
	for e in world.entities:
		if e.type == "mover":
			var along: Array = []
			for i in e.path.size():
				var a: Vector2 = e.origin + e.path[i]
				var b: Vector2 = e.origin + e.path[mini(i + 1, e.path.size() - 1)]
				for s in maxi(int(a.distance_to(b) / 32.0), 1):
					var at := a.lerp(b, s / maxf(a.distance_to(b) / 32.0, 1.0))
					along.append(Level.cell_of(at + Vector2(0.0, -40.0)))
			_movers.append([e, along])
		if e.type == "falling":
			for k in int(e.w):
				_floors[e.cell() + Vector2i(k, 0)] = true
		elif e.type == "goal" or e.type == "goal_interact":
			goal = e.cell()
	var start := Level.cell_of(world.players[0].position)
	while not _stands(start) and start.y < lv.height:
		start.y += 1
	var dist := {start: 0.0}
	var from := {}
	var heap: Array = [[0.0, 0, start]]
	var n := 0
	var end := Vector2i(-1, -1)
	while not heap.is_empty():
		var u: Array = heap.pop_front()
		var c: Vector2i = u[2]
		if float(u[0]) > float(dist[c]):
			continue
		if absi(c.x - goal.x) <= 2 and absi(c.y - goal.y) <= 2:
			end = c
			break
		var step := func(to: Vector2i, cost: float, kind: String) -> void:
			var d: float = float(dist[c]) + cost
			if d < float(dist.get(to, INF)):
				dist[to] = d
				from[to] = [c, kind]
				n += 1
				var row := [d, n, to]
				heap.insert(heap.bsearch_custom(row, func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1])), row)
		if c.x <= -1000:  # (on a moving platform: off it to anywhere near its way)
			var m: Array = _movers[-1000 - c.x]
			for q: Vector2i in m[1]:
				for dx in range(-int(m[0].w) / 2 - 2, int(m[0].w) / 2 + 3):
					for dy in range(-2, 3):
						if _stands(q + Vector2i(dx, dy)):
							step.call(q + Vector2i(dx, dy), 6.0, "ride")
			continue
		for k in _movers.size():
			for q: Vector2i in _movers[k][1]:
				if absi(q.x - c.x) <= int(_movers[k][0].w) / 2 + 2 and absi(q.y - c.y) <= 2:
					step.call(Vector2i(-1000 - k, 0), 8.0, "ride")
					break
		for dx in [-1, 1]:
			var to := c + Vector2i(dx, 0)
			if _stands(to):
				step.call(to, 1.0, "walk")
		for dx in range(-7, 8):
			if dx == 0:
				continue
			for dy in range(-5, 7):
				if absi(dx) > 4 and dy < -3:
					continue
				var to := c + Vector2i(dx, dy)
				if (absi(dx) == 1 and dy == 0) or not _stands(to):
					continue
				var clear := false
				for over in 3:  # (an arc just high enough to clear what's between)
					var top := mini(c.y, to.y) - over
					clear = true
					for x in range(mini(c.x, to.x), maxi(c.x, to.x) + 1):
						clear = clear and not _wall(Vector2i(x, top))
					for y in range(top, c.y):
						clear = clear and not _wall(Vector2i(c.x, y))
					for y in range(top, to.y):
						clear = clear and not _wall(Vector2i(to.x, y))
					if clear:
						break
				if clear:
					step.call(to, 2.5 + absi(dx) + absi(dy) * 1.2 + maxf(absi(dx) - 4.0, 0.0) * 4.0 + maxf(-dy - 3.0, 0.0) * 4.0, "hop")
	if end.x < 0:
		var far := start
		for c: Vector2i in dist:
			if c.x > far.x:
				far = c
		print("FOLLOW (the person gets as far as %s of %s, heading for %s)" % [far, lv.width, goal])
		if trace != "":
			for y in range(far.y - 8, far.y + 4):
				print("FOLLOW row %2d %s" % [y, "".join(range(far.x - 6, far.x + 14).map(func(x: int) -> String: return lv.ch_str(x, y)))])
		end = far
	var out: Array = []
	var at := end
	while at != start:
		out.push_front([at, from[at][1]])
		at = from[at][0]
	out.push_front([start, "walk"])
	return out


func _spot(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * T, (c.y + 1) * T - Tuning.FEET_Y)


## The route as a person would run it: a tick at a time, with stops, and a fidget on every other one.
func _timeline(route: Array) -> Array:
	var out: Array = []
	if route.is_empty():
		return out
	var dt := 1.0 / 60.0
	var pos := _spot(route[0][0])
	for i in 60:
		out.append([pos, Vector2.ZERO, true, 1, true])
	var since := 0.0
	var stops := 0
	var i := 1
	while i < route.size():
		var c: Vector2i = route[i][0]
		if c.x <= -1000 and i + 1 < route.size():  # (a ride: on here, off at the next)
			var off := _spot(route[i + 1][0])
			out.append(["ride", _movers[-1000 - c.x][0], pos, off])
			pos = off
			i += 2
			continue
		var to := _spot(c)
		var face := 1 if to.x >= pos.x else -1
		if route[i][1] == "walk":
			while absf(to.x - pos.x) > 0.01:
				var v := 400.0 * face
				pos.x = move_toward(pos.x, to.x, 400.0 * dt)
				out.append([pos, Vector2(v, 0.0), true, face, false])
				since += dt
			if since > 6.0 and _roomy(c):
				since = 0.0
				stops += 1
				_stop(out, pos, face, stops % 2 == 0)
		else:
			var g := Tuning.GRAVITY
			var rise := maxf(pos.y - to.y, 0.0) + 70.0
			var fall := rise - (pos.y - to.y)
			var v0 := sqrt(2.0 * g * rise)
			var t := v0 / g + sqrt(2.0 * fall / g)
			var vx := (to.x - pos.x) / t
			var p0 := pos
			var s := 0.0
			while s < t:
				s += dt
				pos = p0 + Vector2(vx * minf(s, t), -v0 * minf(s, t) + 0.5 * g * minf(s, t) * minf(s, t))
				out.append([pos, Vector2(vx, -v0 + g * s), false, face, false])
				since += dt
			pos = to
		i += 1
	var last: int = 1
	for k in 900:
		out.append([pos, Vector2.ZERO, true, last, true])
	return out


func _roomy(c: Vector2i) -> bool:
	for k in range(-3, 4):
		if not _stands(c + Vector2i(k, 0)):
			return false
	return true


func _stop(out: Array, pos: Vector2, face: int, fidget: bool) -> void:
	for k in 150:
		out.append([pos, Vector2.ZERO, true, face, true])
	if fidget:  # (a few steps one way, back the other, and turning round on the spot)
		for d in [-1, 1, 1, -1]:
			for k in 24:
				pos.x += d * 200.0 / 60.0
				out.append([pos, Vector2(d * 200.0, 0.0), true, d, true])
			for k in 20:
				out.append([pos, Vector2.ZERO, true, d, true])
		for k in 60:
			out.append([pos, Vector2.ZERO, true, 1 if (k / 20) % 2 == 0 else -1, true])


# --- an island, or a level in 3D ------------------------------------------------------------------------------------

var map: Node
var trail: Array = []  # the person's path, a tick at a time: [where, velocity, on the ground, facing, standing about]


func _island(lv: String) -> void:
	_roster()
	Session.play_path = ""
	Session.map_path = "res://maps/%s.json" % lv
	Session.map_return = {}
	map = load("res://scenes/map.tscn").instantiate()
	map.input_provider = func(_slot: int, _t: int) -> Vector3: return _stick()
	get_tree().root.add_child(map)
	for i in 400:
		await get_tree().physics_frame
		if map.get("_opening_t") <= 0.0 and not map.get("_opening_wait") and i > 30:
			break
	await _walk3d(lv)
	map.queue_free()
	map = null
	await get_tree().process_frame


func _level3d(lv: String) -> void:
	_roster()
	Session.play_path = "res://levels/%s.json" % lv
	var w: World = load("res://scenes/world.tscn").instantiate()
	w.input_provider = func(_slot: int, _t: int) -> Vector3: return _stick()
	get_tree().root.add_child(w)
	for i in 60:
		await get_tree().physics_frame
	map = w.section
	if map == null:
		print("FOLLOW %s: no 3D part" % lv)
	else:
		await _walk3d(lv)
	w.queue_free()
	map = null
	Session.play_path = ""
	await get_tree().process_frame


func _stick() -> Vector3:
	if now.is_empty() or not now[1] is Vector3:
		return Vector3.ZERO
	var v: Vector3 = now[1]
	var f := Vector2(v.x, v.z)
	return Vector3.ZERO if f.length() < 0.5 else Vector3(f.normalized().x, f.normalized().y, InputFrame.RUN if f.length() > 5.0 else 0)


func _walk3d(lv: String) -> void:
	now = []
	trail = _timeline3d()
	if trail.is_empty():
		print("FOLLOW %s: no way round for the person" % lv)
		return
	for i in wait:
		await get_tree().physics_frame
	_reset()
	at_tick = 0
	for p: MapPlayer in map.players:
		if p.slot > 0:
			p.global_position = trail[0][0] + Vector3((p.slot - 3) * 0.7, 0.3, 1.0)
	World.laps.clear()
	World.laps_on = true
	var total := mini(trail.size(), int(secs * 60.0)) + 300
	for i in total:
		_next(trail)
		_be3d()
		await get_tree().physics_frame
		standing = now[4]
		stood = stood + 1 if standing else 0
		n_ticks += 1
		var u := BotBrain.MAP_TILES
		for b in BOTS:
			var p: MapPlayer = map.players[b + 1]
			if alone and p.bot_mind != null:
				p.bot_mind.leave_be = 1 << 30
			var others: Array = []
			for q: MapPlayer in map.players:
				if q != p and not q.bubble and not q.out:
					others.append(q.global_position / u)
			_measure(b, p.global_position / u, (map.players[0] as MapPlayer).global_position / u, others, p.input, p.bubble or p.splashed, 1.1)
			if trace == "3" and b < maxi(only, 1) and p.bot_mind != null:  # (every tick of the ones with --traits)
				var m3: BotMind = p.bot_mind
				var nav3 := MapNav.of(map)
				var on3 := m3.i > 0 and m3.i < m3.path.size()
				print("W %d b%d %.2f,%.2f,%.2f v %.1f,%.1f,%.1f g%d in %.2f,%.2f,%d i%d/%d %s from %s to %s direct%d still%d shuts%d" % [i, b, p.global_position.x, p.global_position.y, p.global_position.z,
					p.velocity.x, p.velocity.y, p.velocity.z, int(p.grounded()), p.input.move_x, p.input.move_y, p.input.held, m3.i, m3.path.size(),
					["walk", "up", "down", "gap", "ride", "?", "?", "?"][clampi(nav3.how(m3.path[m3.i - 1], m3.path[m3.i]), 0, 7)] if on3 else "-", nav3.spot(m3.path[m3.i - 1]) if on3 else "-", nav3.spot(m3.path[m3.i]) if on3 else "-", int(m3.direct), m3.still, m3.shuts])
			if trace != "" and i % 15 == 0:
				var lead: Vector3 = (map.players[0] as MapPlayer).global_position
				print("TRACE %s t %d bot %d at (%.1f, %.1f, %.1f) person (%.1f, %.1f, %.1f) plan '%s' stuck %.1f walled %s in (%.2f, %.2f, %d)" % [lv, i, b, p.global_position.x, p.global_position.y,
					p.global_position.z, lead.x, lead.y, lead.z, p.bot_plan, p.bot_stuck, p.walled(), p.input.move_x, p.input.move_y, p.input.held] + (" mind i %d of %s goal %d direct %s still %d shuts %d spot %s carrier %s g %s" % [p.bot_mind.i, p.bot_mind.path, p.bot_mind.goal_id, p.bot_mind.direct, p.bot_mind.still, p.bot_mind.shuts, p.bot_mind.spot, p.carrier != null, p.grounded()] if p.bot_mind != null else ""))
	World.laps_on = false
	var home := 0
	var end: Vector3 = now[0]
	for b in BOTS:
		var p: MapPlayer = map.players[b + 1]
		home += int(p.global_position.distance_to(end) < 6.0 and int(was[b].warped) == 0)
	_row(lv, home, float(World.laps.get("input + bots", 0)) / 1000.0 / maxf(n_ticks, 1.0))
	trail = []


func _be3d() -> void:
	var p: MapPlayer = map.players[0]
	var k := now
	if p.carrier != null:  # (came down on someone's head: off again)
		(p.carrier as MapPlayer).carried = null
		p.carrier = null
	p.global_position = k[0]
	p.velocity = k[1]
	p.box_hits = 1 if k[2] else 0
	p.face_dir = k[3]
	p.invuln = 1.0
	if p.bubble:
		p.bubble = false
	if k[2]:
		p.last_safe = k[0]


var _ok := {}


func _open(c: Vector2i) -> bool:
	var known: Variant = _ok.get(c)
	if known != null:
		return known
	var md: MapData = map.map
	var good := md.in_bounds(c.x, c.y) and (md.has_land(c.x, c.y) or md.is_crumble(c.x, c.y))
	if good:
		var k := md.corners(c.x, c.y)
		good = maxf(maxf(k[0], k[1]), maxf(k[2], k[3])) - minf(minf(k[0], k[1]), minf(k[2], k[3])) < 3.0
	if good:
		var at := _ground(c)
		good = map.collide.clear_at(at.x, at.y + 0.05, at.z, 1.0)
	_ok[c] = good
	return good


func _ground(c: Vector2i) -> Vector3:
	var at := Vector3((c.x + 0.5) * MapData.CELL, 0.0, (c.y + 0.5) * MapData.CELL)
	at.y = (map.map as MapData).surface_y(at)
	return at


## From cell to cell: the eight round it, never through a corner, up to about three steps up (a jump) and seven down.
func _path3d(a: Vector2i, b: Vector2i) -> Array:
	var dist := {a: 0.0}
	var from := {}
	var heap: Array = [[a.distance_to(b), 0, a]]
	var n := 0
	var tries := 0
	while not heap.is_empty() and tries < 9000:
		tries += 1
		var c: Vector2i = heap.pop_front()[2]
		if c == b:
			break
		if c.x <= -1000:
			var deck: Dictionary = _decks()[-1000 - c.x]
			for q: Vector3 in _deck_way(deck):
				var qc := (map.map as MapData).cell_of(q)
				for dz in range(-2, 3):
					for dx in range(-2, 3):
						var to := qc + Vector2i(dx, dz)
						if _open(to) and Vector2(dx, dz).length() < 1.9 and absf(_ground(to).y - q.y - 0.4) < 2.4 and float(dist[c]) + 5.0 < float(dist.get(to, INF)):
							dist[to] = float(dist[c]) + 5.0
							from[to] = c
							heap.append([float(dist[to]) + to.distance_to(b), 0, to])
			heap.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
			continue
		var y := _ground(c).y
		for k in _decks().size():
			for q: Vector3 in _deck_way(_decks()[k]):
				var id := Vector2i(-1000 - k, 0)
				if Vector2(q.x / 2.0 - c.x - 0.5, q.z / 2.0 - c.y - 0.5).length() < 1.9 and absf(y - q.y - 0.4) < 2.4 and float(dist[c]) + 5.0 < float(dist.get(id, INF)):
					dist[id] = float(dist[c]) + 5.0
					from[id] = c
					heap.push_front([float(dist[id]), 0, id])
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				if dx == 0 and dz == 0:
					continue
				var to := c + Vector2i(dx, dz)
				var hop := maxi(absi(dx), absi(dz)) > 1
				if not _open(to) or (not hop and dx != 0 and dz != 0 and (not _open(c + Vector2i(dx, 0)) or not _open(c + Vector2i(0, dz)))):
					continue
				if hop:  # (over a gap a cell or two wide: nothing to stand on between)
					var between := false
					for k in range(1, 4):
						var q := c + Vector2i((Vector2(dx, dz) * k / 4.0).round())
						between = between or (q != c and q != to and _open(q))
					if between or map.map.has_ground(c.x + signi(dx), c.y + signi(dz)):
						continue
				var dy := _ground(to).y - y
				if dy > 2.2 or dy < -4.5:
					continue
				var d: float = float(dist[c]) + Vector2(dx, dz).length() * (2.0 if hop else 1.0) + (absf(dy) * 1.5 if absf(dy) > 0.65 else absf(dy) * 0.3)
				if d < float(dist.get(to, INF)) - 0.0001:
					dist[to] = d
					from[to] = c
					n += 1
					var row := [d + to.distance_to(b), n, to]
					heap.insert(heap.bsearch_custom(row, func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1])), row)
	if not dist.has(b):
		return []
	var out: Array = []
	var at := b
	while at != a:
		out.push_front(at)
		at = from[at]
	return out


func _decks() -> Array:
	return map.things.things.filter(func(th: Dictionary) -> bool: return th.type == "mover")


## Where a moving platform goes, every unit or so along its way.
func _deck_way(th: Dictionary) -> Array:
	var out: Array = []
	var path: Array = th.path
	for i in range(1, path.size()):
		var leg: float = (path[i] as Vector3).distance_to(path[i - 1])
		for s in maxi(int(leg), 1) + 1:
			out.append((th.home as Vector3) + (path[i - 1] as Vector3).lerp(path[i], s / maxf(leg, 1.0)))
	return out


## Round the island: from where they start, always on to the nearest place they haven't been to (a level: on to its goal).
func _timeline3d() -> Array:
	var md: MapData = map.map
	_ok.clear()
	var here := md.nearest_ground(md.cell_of((map.players[0] as MapPlayer).global_position))
	if not _open(here):  # (the start's own post or arch is in that cell: from right beside it)
		var best := here
		for z in range(-5, 6):
			for x in range(-5, 6):
				var c := here + Vector2i(x, z)
				if _open(c) and (best == here or (c - here).length_squared() < (best - here).length_squared()):
					best = c
		here = best
	var left: Array = []
	for nd: Dictionary in md.nodes:
		var c := md.node_cell(nd)
		if c != here:
			left.append(c)
	for e: Dictionary in md.entities:
		if str(e.get("type", "")) in ["goal", "goal_interact", "checkpoint", "medal"]:
			left.append(Vector2i(int(e.cell[0]), int(e.cell[1])) + Vector2i(0, 4 if str(e.type).begins_with("goal") else 0))  # (up to the goal, not in it)
	var out: Array = []
	var dt := 1.0 / 60.0
	var feet := Vector3(0.0, MapPlayer.FEET, 0.0)
	var pos := _ground(here)
	var face := Vector3(0, 0, 1)
	for i in 60:
		out.append([pos + feet, Vector3.ZERO, true, face, true])
	var stops := 0
	while not left.is_empty() and out.size() < int(secs * 60.0):
		left.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return (p - here).length_squared() < (q - here).length_squared())
		var next: Vector2i = left.pop_front()
		var goal := next
		for r in [Vector2i.ZERO, Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			if _open(next + r):
				goal = next + r
				break
		var way := _path3d(here, goal)
		if way.is_empty():
			if trace != "":
				print("FOLLOW (no way from %s to %s) %s" % [here, goal, _ok.size()])
				for z in range(here.y - 5, here.y + 4):
					print("FOLLOW row %2d %s" % [z, " ".join(range(here.x - 8, here.x + 9).map(func(x: int) -> String: return "%5.1f%s" % [_ground(Vector2i(x, z)).y, "." if _open(Vector2i(x, z)) else "#"]))])
			continue
		var on_deck := -1
		for c: Vector2i in way:
			if c.x <= -1000:
				on_deck = -1000 - c.x
				continue
			var to := _ground(c)
			if on_deck >= 0:
				out.append(["ride", _decks()[on_deck], pos + feet, to + feet])
				on_deck = -1
				pos = to
				continue
			var flat := Vector3(to.x - pos.x, 0.0, to.z - pos.z)
			var steps := maxi(ceili(flat.length() / (7.2 * dt)), 1)
			face = flat.normalized() if flat.length() > 0.01 else face
			var hop := (absf(to.y - pos.y) > 0.65 or flat.length() > 3.0) and steps > 1
			var p0 := pos
			if hop:
				steps = maxi(steps, 26)
			for s in steps:
				var k := float(s + 1) / steps
				pos = p0.lerp(to, k)
				if hop:
					pos.y = lerpf(p0.y, to.y, k) + 4.0 * (0.5 + maxf(to.y - p0.y, 0.0) * 0.5) * k * (1.0 - k)
				else:
					pos.y = md.surface_y(pos)
				out.append([pos + feet, flat / (steps * dt), not hop or s == steps - 1, face, false])
			pos = to
		here = goal
		stops += 1
		for i in 130:
			out.append([pos + feet, Vector3.ZERO, true, face, true])
		if stops % 2 == 0:  # (a few steps about, and back)
			for d: Vector3 in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var ok: bool = _open(md.cell_of(pos + d * 1.4))
				for s in 20:
					if ok:
						pos += d * 3.6 * dt
						pos.y = md.surface_y(pos)
					out.append([pos + feet, d * 3.6 if ok else Vector3.ZERO, true, d, true])
				for s in 16:
					out.append([pos + feet, Vector3.ZERO, true, d, true])
	for i in 900:
		out.append([pos + feet, Vector3.ZERO, true, face, true])
	return out if out.size() > 1100 else []
