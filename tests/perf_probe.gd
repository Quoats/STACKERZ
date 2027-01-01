class_name PerfProbe extends Node

## How long the game's own code takes (not one of run_tests' suites; run it on its own, headless):
##   godot --headless --path . res://tests/perf_probe.tscn
## Each case: a level (or the 3D map) with N players, all but P1 bots so they move, for a few seconds;
## the time the game's tick takes (World.tick_usec: its scripts and the physics calls they make) and
## the whole physics frame (Godot's own count, which adds the physics engine's step), and the time a
## stage takes to load. No drawing here (headless): this is the part a port of the game code would change.

const LEVELS := ["w1_1", "w3_4", "w6_2"]
const COUNTS := [1, 4, 12, 24]
const TICKS := 600
var rows: Array = []
var lap_lines: Array[String] = []


func _ready() -> void:
	if name != "PerfRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "PerfRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	MiniPause.big_only = true
	if OS.get_cmdline_user_args().has("--dressed"):  # (everyone dressed and followed, as people really play)
		Session.settings["models"] = "3d"
		Session.settings["wear"] = {}
		Session.set_setting("quality", "high")
		for s in 24:
			Session.settings["wear"][str(s)] = {"costume": "penguin", "hat": 4, "pets": [67, 116, 51, 34], "trail": "paint", "team": 6}
	var counts: Array = COUNTS
	var levels: Array = LEVELS
	var isle := true
	for a in OS.get_cmdline_user_args():  # (`-- --map-only --counts=1,24`: just the island, those sizes)
		if a == "--map-only":
			levels = []
		elif a == "--levels-only":
			isle = false
		elif a.begins_with("--counts="):
			counts = Array(a.get_slice("=", 1).split(",")).map(func(c: String) -> int: return int(c))
	for lv in levels:
		for n in counts:
			await _level(lv, n)
	for n in (counts if isle else []):
		await _map(n)
	print("PERF ------------------------------------------------------------------")
	print("PERF %-10s %3s  %9s %9s %9s  %10s %10s" % ["case", "n", "tick avg", "tick p95", "tick max", "phys avg", "load ms"])
	for r in rows:
		print("PERF %-10s %3d  %7.2fms %7.2fms %7.2fms  %8.2fms %8.0fms" % r)
	print("PERF the tick's parts, ms a tick:")
	for line in lap_lines:
		print(line)
	get_tree().quit()


## The island's own _step alone, called straight 60 times (no physics server step in between).
func _step_ms(map_node: Node) -> float:
	var t0 := Time.get_ticks_usec()
	for i in 60:
		map_node.call(&"_step", 1.0 / 60.0)
	return (Time.get_ticks_usec() - t0) / 60.0 / 1000.0


## Engine process time each group of the island's children costs: each group's process switched off in turn
## (DISABLED: their own _process and the engine's - sprites, skeletons, particles), TIME_PROCESS compared.
func _bisect(map_node: Node) -> void:
	var groups := {}
	var under: Array = map_node.get_children()
	for c in map_node.get_children():
		if c is CanvasLayer:  # (the overlay: its children one by one)
			under.erase(c)
			for g in c.get_children():
				under.append(g)
				for g2 in g.get_children():
					under.append(g2)
	for c in under:
		var key: String = c.get_class() + " " + str(c.name).left(18)
		if c.get_script() != null:
			key = (c.get_script() as Script).resource_path.get_file()
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(c)
	var rows2: Array = []
	for key: String in groups:
		var on := 0.0
		var off := 0.0
		for rep in 3:
			on += await _proc_avg(30)
			for c: Node in groups[key]:
				c.process_mode = Node.PROCESS_MODE_DISABLED
			off += await _proc_avg(30)
			for c: Node in groups[key]:
				c.process_mode = Node.PROCESS_MODE_INHERIT
		rows2.append([(on - off) / 3.0, key, (groups[key] as Array).size()])
	rows2.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r in rows2.slice(0, 15):
		print("PERF   bisect %6.2f ms  %s x%d" % r)


## `--marks`: how often the HUD's kept picture (UiCache) is made again, over 300 frames of play, and what asks for it.
func _marks(under: Node) -> void:
	for cache: UiCache in under.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is UiCache):
		var by := {}
		var frames := {}
		var note := func(it: CanvasItem, why: String) -> void:
			var k := "%s %s" % [why, str(cache.holder.get_path_to(it))]
			if frames.get(k, -1) != Engine.get_process_frames():
				frames[k] = Engine.get_process_frames()
				by[k] = int(by.get(k, 0)) + 1
		for it: CanvasItem in cache._items:
			it.draw.connect(note.bind(it, "draws"))
			it.visibility_changed.connect(note.bind(it, "shows"))
			if it is Control:
				(it as Control).item_rect_changed.connect(note.bind(it, "moves"))
		var before := cache.renders
		var mods := {}
		for i in 300:
			await get_tree().process_frame
			for it in cache._items:
				if is_instance_valid(it):
					if mods.has(it) and mods[it] != [it.modulate, it.self_modulate]:
						note.call(it, "fades")
					mods[it] = [it.modulate, it.self_modulate]
		var ks := by.keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return by[a] > by[b])
		print("PERF   HUD picture: made %d times in 300 frames" % (cache.renders - before))
		for k: String in ks.slice(0, 16):
			print("PERF     %3d frames  %s" % [by[k], k.right(150)])


## `--direct`: each script's own _process, called straight 30 times on every node that runs one, by script (quick, and
## exact for scripts; the engine's own per-frame work isn't in it).
func _direct(under: Node) -> void:
	var cost := {}
	var nodes := {}
	for nd: Node in [under] + under.find_children("*", "", true, false) + get_tree().root.get_children().filter(func(c: Node) -> bool: return c != under):
		if nd == self or not is_instance_valid(nd) or nd.get_script() == null or not nd.is_processing() or not nd.can_process():
			continue
		var key: String = (nd.get_script() as Script).resource_path.get_file()
		if key == "":
			key = "(in %s)" % (nd.get_parent().get_script() as Script).resource_path.get_file() if nd.get_parent().get_script() != null else str(nd.name)
		var t0 := Time.get_ticks_usec()
		for i in 30:
			if is_instance_valid(nd):
				nd._process(1.0 / 60.0)
		cost[key] = int(cost.get(key, 0)) + Time.get_ticks_usec() - t0
		nodes[key] = int(nodes.get(key, 0)) + 1
	var ks := cost.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return cost[a] > cost[b])
	var sum := 0
	for k: String in ks:
		sum += int(cost[k])
	print("PERF   direct: all scripts' _process %.2f ms a frame" % (sum / 30000.0))
	if under.get("map") != null:  # (the island's own, piece by piece)
		var m: Node = under
		print("PERF   isles warm: %s" % m._isles_warm)
		var parts := {"hints": func() -> void: m._place_hints(), "tally": func() -> void: m._tally_finds(), "coins": func() -> void:
				m._coin_spin_due = true
				m._spin_coins(),
			"visitors": func() -> void:
				if m.visitors != null:
					m.visitors.present(0.016),
			"sanctuary": func() -> void:
				if m.sanctuary != null:
					m.sanctuary.present(0.016),
			"minimap": func() -> void: m.minimap.follow(m.level_look(m.camera), m.players, m._minimap_spot(), true, 0.016),
			"compass": func() -> void: m.compass.follow(0.1 * randf(), m.camera.global_position, true, 0.016),
			"lenses": func() -> void: m.lenses.step(0.016), "underwater": func() -> void: m.underwater.step(0.016),
			"water fx": func() -> void: m.water_fx.step(0.016), "enemies": func() -> void: m.enemies.present(0.016),
			"props": func() -> void: m.props.present(0.016), "carry": func() -> void: m.carry.present(0.016), "area": func() -> void: m._area_title(1.0),
			"net": func() -> void: m._net_controls_step()}
		for k: String in parts:
			var t1 := Time.get_ticks_usec()
			for i in 60:
				(parts[k] as Callable).call()
			print("PERF   island %-10s %.3f ms" % [k, (Time.get_ticks_usec() - t1) / 60000.0])
	if under.get("things") != null:  # (the island's things, kind by kind: what one tick of each kind costs)
		var mt: MapThings = under.get("things")
		var by_kind := {}
		var many := {}
		for th: Dictionary in mt.things.duplicate():
			var t2 := Time.get_ticks_usec()
			for i in 30:
				mt._tick_thing(th, 0.0)
			by_kind[th.type] = int(by_kind.get(th.type, 0)) + Time.get_ticks_usec() - t2
			many[th.type] = int(many.get(th.type, 0)) + 1
		var tk := by_kind.keys()
		tk.sort_custom(func(a: String, b: String) -> bool: return by_kind[a] > by_kind[b])
		for k: String in tk.slice(0, 9):
			print("PERF   things %-14s %.4f ms x%d" % [k, by_kind[k] / 30000.0, many[k]])
		var t3 := Time.get_ticks_usec()
		for i in 30:
			mt.tick(0.0)
		print("PERF   things all            %.4f ms" % ((Time.get_ticks_usec() - t3) / 30000.0))
		if under.get("digs") != null:
			t3 = Time.get_ticks_usec()
			for i in 30:
				under.digs.tick(0.0)
			print("PERF   digs                  %.4f ms" % ((Time.get_ticks_usec() - t3) / 30000.0))
	var kinds := {}  # (what the engine itself runs each frame)
	for nd: Node in under.find_children("*", "", true, false):
		if nd.is_processing_internal() or nd.is_physics_processing_internal():
			kinds[nd.get_class()] = int(kinds.get(nd.get_class(), 0)) + 1
	print("PERF   engine-run: %s" % str(kinds))
	for k: String in ks.slice(0, 22):
		print("PERF   direct %6.3f ms  %s x%d" % [cost[k] / 30000.0, k, nodes[k]])


func _proc_avg(n: int) -> float:
	var t := 0.0
	for i in n:
		await get_tree().process_frame
		t += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	return t / n


func _roster(n: int) -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in n - 1:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = (i + 1) % Session.COLORS.size(), bot_skill = 6,
			bot_traits = BotBrain.HELPER})


func _stats(ticks: Array, phys: Array) -> Array:
	ticks.sort()
	var sum := 0.0
	for t: float in ticks:
		sum += t
	var psum := 0.0
	for t: float in phys:
		psum += t
	return [sum / ticks.size(), ticks[int(ticks.size() * 0.95)], ticks[-1], psum / maxi(phys.size(), 1)]


func _level(lv: String, n: int) -> void:
	_roster(n)
	Session.levels_override.assign(["res://levels/%s.json" % lv])
	Session.level_index = 0
	var t0 := Time.get_ticks_usec()
	var world: World = load("res://scenes/world.tscn").instantiate()
	world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
	get_tree().root.add_child(world)
	await get_tree().physics_frame
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	for i in 60:
		await get_tree().physics_frame
	var ticks: Array = []
	var phys: Array = []
	for i in TICKS:
		await get_tree().physics_frame
		ticks.append(world.tick_usec / 1000.0)
		if i == 0:
			World.laps.clear()
			World.laps_on = true
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	rows.append([lv] + [n] + _stats(ticks, phys) + [load_ms])
	World.laps_on = false
	if OS.get_cmdline_user_args().has("--direct"):
		print("PERF  %s x%d" % [lv, n])
		await _marks(world)
		_direct(world)
	var parts := World.laps.keys()
	parts.sort_custom(func(a: String, b: String) -> bool: return World.laps[a] > World.laps[b])
	var line := "PERF   %s x%d:" % [lv, n]
	for k: String in parts:
		line += "  %s %.2f" % [k, World.laps[k] / 1000.0 / TICKS]
	lap_lines.append(line)
	world.queue_free()
	await get_tree().process_frame


func _map(n: int) -> void:
	_roster(n)
	Session.map_taken.clear()
	Session.map_powers = {}
	Session.map_path = "res://maps/world_1.json"
	Session.map_return = {}
	var t0 := Time.get_ticks_usec()
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var map_node: Node = get_tree().current_scene
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	for i in 60:
		await get_tree().physics_frame
	if OS.get_cmdline_user_args().has("--no-interp"):
		get_tree().physics_interpolation = false
	if OS.get_cmdline_user_args().has("--no-server"):  # (the physics engine's own step off: what it costs)
		PhysicsServer3D.set_active(false)
	for a in OS.get_cmdline_user_args():  # (experiments: `--no-ray`, `--no-mask`)
		for p: Node in map_node.get("players"):
			if a == "--no-ray":
				(p.get("ray") as RayCast3D).enabled = false
			elif a == "--no-mask":
				(p as CollisionObject3D).collision_mask = 0
			elif a == "--no-proc":
				p.set_process(false)
			elif a == "--hide":
				for c in p.get_children():
					if c is VisualInstance3D or c is Node3D and not c is CollisionShape3D and not c is RayCast3D:
						(c as Node3D).visible = false
			elif a == "--no-body":
				(p as CollisionObject3D).collision_mask = 0
				(p as CollisionObject3D).collision_layer = 0
				(p.get("ray") as RayCast3D).enabled = false
	var phys: Array = []
	var proc: Array = []
	map_node.set(&"step_usec", 0)
	World.laps.clear()
	World.laps_on = true
	var t_last := Time.get_ticks_usec()
	var swim_spots := water_cells(map_node) if OS.get_cmdline_user_args().has("--swim") else []
	if OS.get_cmdline_user_args().has("--swim"):
		print("PERF   swim: %d water cells" % swim_spots.size())
	var swimming := 0
	var far_sea := _far_sea(map_node) if OS.get_cmdline_user_args().has("--lead-sea") else Vector3.INF
	if far_sea != Vector3.INF:  # (`--lead-sea`: P1 kept far out at sea; the bots follow as they like)
		print("PERF   lead out at sea at ", far_sea)
	for i in TICKS:
		if far_sea != Vector3.INF and i % 15 == 0:
			var p1: Node3D = (map_node.get("players") as Array)[0]
			p1.global_position = far_sea
			p1.set("velocity", Vector3.ZERO)
		if not swim_spots.is_empty() and i % 15 == 0:  # (`--swim`: everyone kept in the water)
			keep_swimming(map_node, swim_spots)
		await get_tree().physics_frame
		if not swim_spots.is_empty():
			for p: Node3D in map_node.get("players"):
				swimming += int(bool(p.get("in_water")))
		phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	World.laps_on = false
	if not swim_spots.is_empty():
		print("PERF   swim: %.1f of %d in the water on average" % [float(swimming) / TICKS, n])
	print("PERF   map x%d process (idle frame) avg %.2f ms" % [n, proc.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / proc.size()])
	print("PERF   map x%d physics: active %d, pairs %d, islands %d; _step alone %.2f ms; in play: _step %.2f ms a tick" % [n,
		Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS),
		Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT), _step_ms(map_node), int(map_node.get(&"step_usec")) / 1000.0 / TICKS])
	if OS.get_cmdline_user_args().has("--direct"):
		await _marks(map_node)
		_direct(map_node)
	if OS.get_cmdline_user_args().has("--bisect"):
		await _bisect(map_node)
	var census := {}
	for nd in map_node.find_children("*", "", true, false):
		var c := nd.get_class()
		census[c] = int(census.get(c, 0)) + 1
	var ks := census.keys()
	ks.sort_custom(func(a: String, b: String) -> bool: return census[a] > census[b])
	var cl := ""
	for k: String in ks.slice(0, 14):
		cl += "%s %d, " % [k, census[k]]
	print("PERF   nodes x%d: %s" % [n, cl])
	var cr: Variant = map_node.get(&"carry")
	if cr != null:
		var tc := Time.get_ticks_usec()
		for k in 100:
			cr.tick(1.0 / 60.0)
		var st := {}
		for it: Dictionary in cr.items:
			st[int(it.state)] = int(st.get(int(it.state), 0)) + 1
		print("PERF   carry: %d props %s, tick %.3f ms" % [cr.items.size(), str(st), (Time.get_ticks_usec() - tc) / 100000.0])
	var col: Variant = map_node.get(&"collide")
	if col != null:
		var kinds := {}
		for cs: Variant in col._extras:
			if is_instance_valid(cs):
				var k := str((cs as Node).get_parent().name).left(14)
				kinds[k] = int(kinds.get(k, 0)) + 1
		print("PERF   collide: extras %d, fixed cells %d, map children %d; extras by body: %s" % [col._extras.size(),
			col._fixed.size(), map_node.get_child_count(), str(kinds).left(600)])
	var s := _stats(phys.duplicate(), phys)
	rows.append(["map w1"] + [n] + s + [load_ms])
	var parts := World.laps.keys()
	parts.sort_custom(func(a: String, b: String) -> bool: return World.laps[a] > World.laps[b])
	var line := "PERF   map w1 x%d (%.2f ms in all):" % [n, (Time.get_ticks_usec() - t_last) / 1000.0 / TICKS]
	var sum := 0
	for k: String in parts:
		line += "  %s %.2f" % [k, World.laps[k] / 1000.0 / TICKS]
		if not k.begins_with("  ."):
			sum += int(World.laps[k])
	line += "  = tick %.2f" % (sum / 1000.0 / TICKS)
	lap_lines.append(line)
	map_node.queue_free()
	await get_tree().process_frame


## The water cells nearest the Start (pools, or an open island's sea), each a spot a little under the surface.
static func water_cells(map_node: Node) -> Array:
	var md: Variant = map_node.get("map")
	var hook: Callable = MapPlayer.water_hook
	if md == null or not hook.is_valid():
		return []
	var start: Vector2i = md.node_cell(md.node("start"))
	var found: Array = []
	for r in 60:
		for z in range(start.y - r, start.y + r + 1):
			for x in range(start.x - r, start.x + r + 1):
				if maxi(absi(x - start.x), absi(z - start.y)) != r:
					continue
				var at := Vector3((x + 0.5) * MapData.CELL, 0.0, (z + 0.5) * MapData.CELL)
				var y := float(hook.call(at))
				if y > -1e9:
					found.append(Vector3(at.x, y - 0.5, at.z))
		if found.size() >= 40:
			break
	return found


## Everyone not in the water back into it (each their own spot of `spots`).
static func keep_swimming(map_node: Node, spots: Array) -> void:
	if spots.is_empty():
		return
	for p: Node3D in map_node.get("players"):
		if not bool(p.get("in_water")):
			p.global_position = spots[int(p.get("slot")) * 7 % spots.size()]
			p.set("velocity", Vector3.ZERO)


## Open sea a long way from any land (an open island's), a little under the surface; INF when there's none.
static func _far_sea(map_node: Node) -> Vector3:
	var md: Variant = map_node.get("map")
	var hook: Callable = MapPlayer.water_hook
	if md == null or not hook.is_valid():
		return Vector3.INF
	for x in range(-1, -40, -1):  # (west of the island, out from its middle row)
		var c := Vector2i(x, int(md.depth) / 2)
		var at := Vector3((c.x + 0.5) * MapData.CELL, 0.0, (c.y + 0.5) * MapData.CELL)
		var y := float(hook.call(at))
		if y > -1e9 and (md.nearest_ground(c) - c).length() > 12.0:
			return Vector3(at.x, y - 0.4, at.z)
	return Vector3.INF
