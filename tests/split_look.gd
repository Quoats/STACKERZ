extends Node

## A look at splitscreen in the browser (not one of run_tests' suites): 2, 3, 4 and 8 people on an island, together and
## apart, in a 3D level and a party arena; the lock-on of the Fire Flower in a 2D level. And how long frames take while
## people keep walking apart and back ("PROBE" lines).
##   python tools/web_bench.py --scene=res://tests/split_look.tscn   (`?p=4&only=island|level|arena|fire|time`)

var many := 2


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
	for n in range(1, 9):
		if q.contains("p=%d" % n):
			many = n
	if q.contains("phone"):
		for k in Session.PHONE_DEFAULTS:
			Session.settings[k] = Session.PHONE_DEFAULTS[k]
	if q.contains("island"):
		await _island(false)
	if q.contains("time"):
		await _island(true)
	if q.contains("level"):
		await _stage("res://levels/blob_3d.json", "level")
	if q.contains("arena"):
		await _stage("res://levels/minigames/coin_rush_3d.json", "arena")
	if q.contains("fire"):
		await _fire()
	print("PROBE done")
	JavaScriptBridge.eval("window.__shot = 'done'", true)


func _people() -> void:
	Session.roster.clear()
	for i in many:
		Session.roster.append({slot = i, device = 100 + i, color = i * 2, hat = i})


func shot(key: String, wait := 40) -> void:
	for i in wait:
		await get_tree().process_frame
	JavaScriptBridge.eval("window.__shot = '%s'" % key, true)
	while str(JavaScriptBridge.eval("String(window.__next)", true)) != key:
		await get_tree().process_frame


func _island(timed: bool) -> void:
	_people()
	Session.map_path = "res://maps/world_1.json"
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	var m: Node = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(m)
	for i in 90:
		await get_tree().process_frame
	var home: Vector3 = m.players[0].global_position
	if timed:
		for i in 200:
			await get_tree().process_frame
		var ms: Array[float] = []
		var last := Time.get_ticks_usec()
		for i in 900:
			var out := 13.0 - 13.0 * cos(i / 150.0 * TAU)
			for k in many:
				var at := home + Vector3(cos(k * TAU / many), 0, sin(k * TAU / many)) * (1.0 + out)
				at.y = maxf(m.map.surface_y(at), 0.0) + 0.6
				m.players[k].global_position = at
				m.players[k].velocity = Vector3.ZERO
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			ms.append((now - last) / 1000.0)
			last = now
		ms.sort()
		print("PROBE %d players: avg %.1f ms, p50 %.1f, p95 %.1f, p99 %.1f, worst %.1f, over 33 ms: %d of %d" % [many,
			ms.reduce(func(a: float, b: float) -> float: return a + b) / ms.size(), ms[450], ms[855], ms[891], ms[-1],
			ms.filter(func(v: float) -> bool: return v > 33.0).size(), ms.size()])
	else:
		await shot("island_together", 60)
		for k in many:
			var at := home + Vector3(cos(k * TAU / many), 0, sin(k * TAU / many)) * 18.0
			at.y = maxf(m.map.surface_y(at), 0.0) + 0.6
			m.players[k].global_position = at
		await shot("island_apart", 90)
	m.queue_free()
	await get_tree().process_frame


func _stage(path: String, tag: String) -> void:
	_people()
	Session.play_path = path
	var w: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	await shot(tag, 260)
	Session.play_path = ""
	w.queue_free()
	await get_tree().process_frame


func _fire() -> void:
	_people()
	Session.play_path = "res://levels/w1_1.json"
	var w: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(w)
	for i in 200:
		await get_tree().process_frame
	var p: Player = w.players[0]
	p.give("fire_flower")
	p.facing = 1
	var e: Entity = w.spawn("walker", p.position + Vector2(320, -170), {"speed": 0})
	e.process_mode = Node.PROCESS_MODE_DISABLED
	var at := e.position
	for i in 12:
		e.position = at
		await get_tree().physics_frame
	await shot("fire_lock", 1)
	w.queue_free()
	Session.play_path = ""
	await get_tree().process_frame
