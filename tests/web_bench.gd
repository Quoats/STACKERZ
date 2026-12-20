extends Node

## The browser build's cost (not one of run_tests' suites): a web export that includes tests/ starts here with
## `--scene=res://tests/web_bench.tscn` (tools/web_bench.py builds one and serves it). Per Quality and scene,
## with 8 players (bots moving them): the frame time a browser gives (requestAnimationFrame, so capped at the
## screen's rate), the share of frames over budget (> 20 ms), the time the game's scripts take per frame
## (process + physics) and the draw calls. Prints BENCH lines (the browser console) and leaves the table in
## window.__bench for a page script to read.

const WARM := 120
const FRAMES := 360
var rows: Array = []
var players := 8
var exps := PackedStringArray()


func _ready() -> void:
	if name != "WebBenchRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "WebBenchRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			players = int(a.get_slice("=", 1))
	get_viewport().transparent_bg = false  # (the browser build starts see-through for the title's video, which this skips)
	get_window().transparent = false
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings["mini_pause"] = false
	Session.settings["models"] = "3d"
	var cases := [["island", "map"], ["3d level", "res://levels/clover_climb_3d.json"], ["3d arena", "res://levels/chicken_3d.json"],
		["2d level", "res://levels/w1_1.json"]]
	var qualities := ["high", "medium", "low"]
	for a in OS.get_cmdline_user_args():  # (`--only=island`: just that scene)
		if a.begins_with("--only="):
			cases = cases.filter(func(c: Array) -> bool: return c[0] == a.get_slice("=", 1).replace("_", " "))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):  # (a phone: High, the 3D it keeps)
			qualities = [a.get_slice("=", 1)]
	if OS.has_feature("web"):  # (`?x=no-interp,no-hud,pixel,no-models`: experiments, one build)
		var xv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('x') || ''", true)
		exps = str(xv).split(",", false) if xv != null else PackedStringArray()
		var pv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('p') || ''", true)
		if pv != null and str(pv).is_valid_int():
			players = int(str(pv))
	print("BENCH experiments: %s" % str(exps))
	var phone := exps.has("shot-phone") or exps.has("phone")  # (`phone`: phone settings for another pass, e.g. shot-ui)
	# (each party world as a phone plays it: phone settings, a touch player + bots, frame times in window.__phone)
	if phone:
		for k in Session.PHONE_DEFAULTS:
			Session.settings[k] = Session.PHONE_DEFAULTS[k]
		_js("window.__phone = [];")
	if exps.has("shot-phone") or exps.has("shot-arenas") or exps.has("shot-split") or exps.has("shot-lava") or exps.has("shot-crumble"):  # (a look at each party world in turn, bots playing; shot-split: two people far apart in one)
		var keys := ["battle_meadow", "battle_castle", "battle_zorb", "coin_rush", "king_of_the_hill", "paint", "paint_blocks",
			"paint_bounce", "paint_walls", "crumble", "potato", "lava", "survival", "dodgeball", "rugby", "waves", "laser_tag", "race"]
		if exps.has("shot-split"):
			keys = ["battle_meadow"]
		elif exps.has("shot-lava"):
			keys = ["lava"]
		elif exps.has("shot-crumble"):
			keys = ["crumble"]
		for key in keys:
			Session.roster.clear()
			for i in players:
				var human := exps.has("shot-split") and i < 2
				var dev: int = (100 + i) if human else BotBrain.DEVICE + i
				if phone and i == 0:
					dev = TouchPad.DEVICE
				Session.roster.append({slot = i, device = dev, color = i * 3, bot_skill = 6})
			Session.play_path = "res://levels/minigames/%s_3d.json" % key
			var w: Node = load("res://scenes/world.tscn").instantiate()
			get_tree().root.add_child(w)
			var times: Array[float] = []
			var draws := 0.0
			var last := Time.get_ticks_usec()
			for k in (900 if exps.has("shot-lava") else 300):
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				if k >= 60:
					times.append((now - last) / 1000.0)
					draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				last = now
			if phone:
				var sum := 0.0
				for t in times:
					sum += t
				times.sort()
				var row := "%-17s avg %6.2fms p95 %6.2fms draws %5d" % [key, sum / times.size(), times[int(times.size() * 0.95)], draws / times.size()]
				print("BENCH phone " + row)
				_js("window.__phone.push(%s);" % JSON.stringify(row))
			if exps.has("shot-split"):
				var sec: Node = w.get("section")
				var md: MapData = sec.get("map")
				for k in 90:
					sec.players[0].global_position = md.cell_top(Vector2i(4, 13)) + Vector3(0, MapPlayer.FEET + 0.05, 0)
					sec.players[1].global_position = md.cell_top(Vector2i(22, 13)) + Vector3(0, MapPlayer.FEET + 0.05, 0)
					await get_tree().process_frame
			_js("window.__shot = '%s';" % key)
			while str(JavaScriptBridge.eval("String(window.__next)", true)) != key:
				await get_tree().process_frame
			Session.play_path = ""
			w.queue_free()
			for k in 5:
				await get_tree().process_frame
		_js("window.__shot = 'done';")
		return
	if exps.has("shot-ui"):  # (each menu in turn, its cursor moving: frame times in window.__phone, a shot of each)
		await _ui_pass(phone)
		return
	if exps.has("shot-lobby"):  # (a look: a full lobby of bots, every one's look rolled with Random, the last one's editor open)
		var lb: Node = load("res://scenes/lobby.tscn").instantiate()
		get_tree().root.add_child(lb)
		for k in 5:
			await get_tree().process_frame
		while Net.add_bot():
			pass
		for k in 5:
			await get_tree().process_frame
		for i in Net.lobby.size():
			lb._open_look_editor(i, int(Net.lobby[i].device))
			var le: LookEditor = lb._look_editor
			if le != null:
				le.roll_look()
				if i < Net.lobby.size() - 1:
					le._close()
			await get_tree().process_frame
		_js("window.__shot = 'lobby';")
		for k in 100000:
			await get_tree().process_frame
	_js("window.__bench = 'running';")
	for q in qualities:
		Session.set_setting("quality", q)
		Session.settings["performance"] = false
		Session.rig_fallback = false
		if exps.has("no-interp"):
			get_tree().physics_interpolation = false
		if exps.has("no-model-merge"):
			BossModel.MERGE = false
		if exps.has("no-merge"):  # (every prop drawn on its own, still and loose: a look at what merging changes)
			MapBuilder.MERGE_STATICS = false
		if exps.has("whole-land"):  # (the island's land and path rails as one mesh each, as before v103)
			MapBuilder.SPLIT_LAND = false
		if exps.has("pixel"):
			Session.settings["players_style"] = "pixel"
		if exps.has("no-models"):
			for part: String in Styles.PARTS:
				Session.settings[part + "_style"] = "ink"
		for c: Array in cases:
			await _case(q, c[0], c[1])
	var out: Array[String] = []
	out.append("%-7s %-9s %9s %9s %6s %9s %9s %6s" % ["quality", "scene", "frame avg", "frame p95", "slow%", "process", "physics", "draws"])
	for r in rows:
		out.append("%-7s %-9s %7.2fms %7.2fms %5.1f%% %7.2fms %7.2fms %6d" % r)
	for line in out:
		print("BENCH " + line)
	_js("window.__bench = %s;" % JSON.stringify("\n".join(out)))


## Each piece of the overlay hidden in turn: the draws and frame time it costs (BENCH hud lines, window.__hud).
## A frame's own work (not the wait for the screen): from the process step's start to the end of drawing, averaged.
var _busy_t0 := 0
var _busy_sum := 0
var _busy_n := 0


func _busy(n: int) -> Vector2:
	_busy_sum = 0
	_busy_n = 0
	var on_start := func() -> void: _busy_t0 = Time.get_ticks_usec()
	var on_drawn := func() -> void:
		if _busy_t0 > 0:
			_busy_sum += Time.get_ticks_usec() - _busy_t0
			_busy_n += 1
	get_tree().process_frame.connect(on_start)
	RenderingServer.frame_post_draw.connect(on_drawn)
	var d := 0.0
	for i in n:
		await get_tree().process_frame
		d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	get_tree().process_frame.disconnect(on_start)
	RenderingServer.frame_post_draw.disconnect(on_drawn)
	_busy_t0 = 0
	return Vector2(d / n, _busy_sum / 1000.0 / maxi(_busy_n, 1))


func _bisect_2d(scene: Node) -> void:
	var groups := {}  # kind -> its CanvasItems (script file, else class)
	for n in scene.find_children("*", "CanvasItem", true, false):
		var key: String = (n.get_script() as Script).resource_path.get_file() if n.get_script() != null and (n.get_script() as Script).resource_path != "" else n.get_class()
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(n)
	var live := await _busy(90)
	var all_live := scene.find_children("*", "Node", true, false)
	var runs := {  # (while it runs: each turned off and on three times, the drift cancelling)
		"physics interpolation": [func(on: bool) -> void: get_tree().physics_interpolation = on],
		"animated sprites play": [func(on: bool) -> void:
			for n in all_live:
				if n is AnimatedSprite2D and is_instance_valid(n):
					n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED],
		"particles emit": [func(on: bool) -> void:
			for n in all_live:
				if (n is CPUParticles2D or n is GPUParticles2D) and is_instance_valid(n):
					n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED],
		"overlays process": [func(on: bool) -> void:
			for n in all_live:
				if n is CanvasLayer and not n is ParallaxBackground and is_instance_valid(n):
					n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED],
		"entities process": [func(on: bool) -> void:
			for e: Node in (scene.get("entities") as Array):
				if is_instance_valid(e):
					e.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED],
	}
	for rk: String in runs:
		var f: Callable = runs[rk][0]
		var gain := 0.0
		for round in 3:
			var on := await _busy(30)
			f.call(false)
			var off := await _busy(30)
			f.call(true)
			gain += (on.y - off.y) / 3.0
		print("BENCH 2d-running %6.2f ms  %s" % [gain, rk])
	scene.process_mode = Node.PROCESS_MODE_DISABLED  # (held still: what's left is drawing, steady enough to split)
	for k in 10:
		await get_tree().process_frame
	var base := await _busy(60)
	var base2 := await _busy(60)
	print("BENCH 2d-bisect running %.2f ms; held still %.2f ms / again %.2f ms, %d draws, %d kinds" % [live.y, base.y, base2.y, base.x, groups.size()])
	var layers_off: Array[CanvasLayer] = []
	for c in scene.find_children("*", "CanvasLayer", true, false):
		if (c as CanvasLayer).visible:
			(c as CanvasLayer).visible = false
			layers_off.append(c)
	var no_hud := await _busy(60)
	for c in layers_off:
		c.visible = true
	print("BENCH 2d-bisect overlays (canvas layers) hidden: %.2f ms, %d draws" % [no_hud.y, no_hud.x])
	var all := scene.find_children("*", "Node", true, false)
	var toggles := {
		"lights (Light2D + CanvasModulate)": all.filter(func(n: Node) -> bool: return n is Light2D or n is CanvasModulate),
		"particles": all.filter(func(n: Node) -> bool: return n is CPUParticles2D or n is GPUParticles2D),
		"parallax back": all.filter(func(n: Node) -> bool: return n is ParallaxBackground or n is Parallax2D),
		"tile layers": all.filter(func(n: Node) -> bool: return n is TileMapLayer),
		"world environment (glow)": all.filter(func(n: Node) -> bool: return n is WorldEnvironment),
		"overlays (canvas layers)": all.filter(func(n: Node) -> bool: return n is CanvasLayer and not n is ParallaxBackground),
		"sprites (Sprite2D/AnimatedSprite2D)": all.filter(func(n: Node) -> bool: return n is Sprite2D or n is AnimatedSprite2D),
		"Polygon2D + Line2D": all.filter(func(n: Node) -> bool: return n is Polygon2D or n is Line2D),
		"EVERYTHING (the floor)": scene.get_children().filter(func(n: Node) -> bool: return n is CanvasItem or n is CanvasLayer or n is WorldEnvironment),
	}
	for tk: String in toggles:
		var list: Array = toggles[tk]
		if list.is_empty():
			continue
		var gain := 0.0
		var dd := 0.0
		for round in 3:  # (off then on, three times: the drift between them cancels)
			var on := await _busy(30)
			for n: Node in list:
				_set_shown(n, false)
			var off := await _busy(30)
			for n: Node in list:
				_set_shown(n, true)
			gain += (on.y - off.y) / 3.0
			dd += (on.x - off.x) / 3.0
		print("BENCH 2d-toggle %6.2f ms %5d draws  %s (x%d)" % [gain, dd, tk, list.size()])
	var rows: Array = []
	for key: String in groups:
		var list: Array = (groups[key] as Array).filter(func(n: CanvasItem) -> bool: return is_instance_valid(n) and n.visible)
		if list.is_empty():
			continue
		for n: CanvasItem in list:
			n.visible = false
		var m := await _busy(40)
		for n: CanvasItem in list:
			if is_instance_valid(n):
				n.visible = true
		rows.append([(base.y + base2.y) * 0.5 - m.y, key, list.size(), base.x - m.x])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 25):
		print("BENCH 2d-bisect %6.2f ms %5d draws  %-28s x%d" % [r[0], r[3], r[1], r[2]])
	scene.process_mode = Node.PROCESS_MODE_INHERIT


func _set_shown(n: Node, on: bool) -> void:
	if n is WorldEnvironment:
		var env := (n as WorldEnvironment).environment
		if env != null:
			if not on:
				n.set_meta(&"glow_was", env.glow_enabled)
			env.glow_enabled = bool(n.get_meta(&"glow_was", true)) if on else false
	elif n is CanvasLayer:
		(n as CanvasLayer).visible = on
	elif n is CanvasItem:
		(n as CanvasItem).visible = on
	elif n is Light2D:
		(n as Light2D).enabled = on


func _hud_bisect(scene: Node) -> void:
	var groups := {}  # kind -> [CanvasItem]: every overlay item of that kind (script, else class + its parent's kind)
	for layer in scene.find_children("*", "CanvasLayer", true, false):
		for n in layer.find_children("*", "CanvasItem", true, false):
			var key: String = (n.get_script() as Script).resource_path.get_file() if n.get_script() != null else n.get_class()
			var par := n.get_parent()
			key += " in " + ((par.get_script() as Script).resource_path.get_file() if par.get_script() != null else par.get_class())
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append(n)
	var out: Array[String] = []
	var base := await _measure(40)
	out.append("base draws %d frame %.2f, %d kinds" % [base.x, base.y, groups.size()])
	var rows3: Array = []
	for key: String in groups:
		var shown: Array = (groups[key] as Array).filter(func(n: CanvasItem) -> bool: return is_instance_valid(n) and n.visible)
		if shown.is_empty():
			continue
		for n: CanvasItem in shown:
			n.visible = false
		var m := await _measure(20)
		for n: CanvasItem in shown:
			if is_instance_valid(n):
				n.visible = true
		rows3.append([int(base.x - m.x), key, shown.size()])
	rows3.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r in rows3.slice(0, 25):
		out.append("%4d draws  %s x%d" % r)
	for l in out:
		print("BENCH hud " + l)
	_js("window.__hud = %s;" % JSON.stringify("
".join(out)))


## Each kind of thing a player carries (their sprite, figure, tag, shadow, trail, pets...) hidden on every player at once:
## the draws it costs (window.__hud). Then the figures' cast shadows off.
func _player_bisect(scene: Node) -> void:
	var pl: Array = scene.get("players")
	var groups := {}
	for p: Node in pl:
		for c in p.find_children("*", "Node3D", true, false):
			if not (c is VisualInstance3D) and c.get_child_count() == 0:
				continue
			var key: String = c.get_class() + ":" + str(c.name).left(14).rstrip("0123456789@")
			if c.get_script() != null:
				key = (c.get_script() as Script).resource_path.get_file() + ":" + key
			if not groups.has(key):
				groups[key] = []
			(groups[key] as Array).append(c)
	var out: Array[String] = []
	var pm := scene.process_mode
	scene.process_mode = Node.PROCESS_MODE_DISABLED  # (everyone frozen where they stand: the same view each time, so the draws compare)
	await _measure(5)
	var base := await _measure(30)
	out.append("players base draws %d frame %.2f" % [base.x, base.y])
	var rows4: Array = []
	for key: String in groups:
		var shown: Array = (groups[key] as Array).filter(func(n: Node3D) -> bool: return is_instance_valid(n) and n.visible)
		if shown.is_empty():
			continue
		for n: Node3D in shown:
			n.visible = false
		var m := await _measure(15)
		for n: Node3D in shown:
			if is_instance_valid(n):
				n.visible = true
		rows4.append([int(base.x - m.x), key, shown.size()])
	var bodies: Array = []
	for p: Node in pl:
		for g in p.find_children("Body", "MeshInstance3D", true, false):
			if (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				bodies.append(g)
	for g: GeometryInstance3D in bodies:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m2 := await _measure(15)
	for g: GeometryInstance3D in bodies:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	rows4.append([int(base.x - m2.x), "figure bodies' cast shadows", bodies.size()])
	scene.process_mode = pm
	rows4.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r in rows4.slice(0, 22):
		out.append("%4d draws  %s x%d" % r)
	_js("window.__hud = %s;" % JSON.stringify("
".join(out)))


## Looks at the islands, one after another (window.__shot names each while it holds): the camera tilting up
## to the sky (shot-lookup), a pool's rounded corner (shot-pool), the things the content pass laid (shot-finds).
func _shots_island(scene: Node) -> void:
	var pl: Array = scene.get("players")
	for q: Node in pl.slice(1):
		q.process_mode = Node.PROCESS_MODE_DISABLED
		(q as Node3D).visible = false
		(q as Node3D).global_position += Vector3(0, -200, 0)
	var me: Node3D = pl[0]
	var md: MapData = scene.get("map")
	var put := func(c: Vector2i) -> void:
		me.global_position = md.cell_top(c) + Vector3(0, MapPlayer.FEET + 0.05, 0)
		me.set("velocity", Vector3.ZERO)
	var hold := func(label: String, pitch_deg: float, frames: int, yaw := NAN) -> void:
		_js("window.__shot = '%s';" % label)
		for k in frames:
			scene.set("cam_pitch", deg_to_rad(pitch_deg))
			if not is_nan(yaw):
				scene.set("cam_yaw", yaw)
			await get_tree().process_frame
	if exps.has("shot-lookup"):
		for pd: float in [30.0, 6.0, -15.0, -35.0, -55.0, -80.0]:
			await hold.call("lookup%d" % int(pd), pd, 150)
	if exps.has("shot-pool"):
		var best := Vector2i(-1, -1)
		for z in range(1, md.depth - 1):
			for x in range(1, md.width - 1):
				if best.x < 0 and md.is_pool(x, z) and md.has_land(x + 1, z) and md.has_land(x, z + 1) and md.has_land(x + 1, z + 1) 						and md.is_pool(x - 1, z) and md.is_pool(x, z - 1):
					best = Vector2i(x, z)
		if best.x >= 0:
			put.call(best + Vector2i(1, 1))
			await hold.call("pool", 32.0, 200, PI * 0.25)
	if exps.has("shot-rocks"):  # (a rock and a bush up close, low: every face there)
		for kind: String in ["rock", "bush", "tree", "palm"]:
			var n := 0
			for pr: Dictionary in md.props:
				if str(pr.get("type", "")) == kind:
					n += 1
					if n == 6:
						put.call(md.node_cell(pr) + Vector2i(0, 2))
						await hold.call("prop-" + kind, 14.0, 150, 0.0)
						await hold.call("prop-" + kind + "-up", -40.0, 150, 0.0)
						break
	if exps.has("shot-finds"):
		for kind: String in ["heart", "captive", "quake_block", "warp", "item_box", "seed", "guide", "lever"]:
			for e: Dictionary in md.entities:
				if str(e.get("type", "")) == kind and str(e.get("src", "")) == "fill":
					put.call(md.node_cell(e) + Vector2i(0, 3))
					await hold.call("find-" + kind, 24.0, 150, 0.0)
					break
	_js("window.__shot = 'done';")


func _measure(n: int) -> Vector2:
	var d := 0.0
	var t := 0.0
	var last := Time.get_ticks_usec()
	for i in n:
		await get_tree().process_frame
		d += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var now := Time.get_ticks_usec()
		t += (now - last) / 1000.0
		last = now
	return Vector2(d / n, t / n)


func _js(code: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval(code, true)


func _roster() -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in players - 1:
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = (i + 1) % Session.COLORS.size(), bot_skill = 6,
			bot_traits = BotBrain.HELPER})


func _case(quality: String, label: String, what: String) -> void:
	_roster()
	if exps.has("disk"):  # (the props' meshes kept between visits, as an exported build does: FlowerModels.disk_read)
		FlowerModels.disk_test = true
	var load_t0 := Time.get_ticks_usec()
	var scene: Node
	if what == "map":
		Session.map_path = "res://maps/world_1.json"
		Session.play_path = ""
		Session.map_taken.clear()
		Session.map_powers = {}
		Session.map_return = {}
		scene = load("res://scenes/map.tscn").instantiate()
	else:
		Session.play_path = what
		scene = load("res://scenes/world.tscn").instantiate()
	var run := exps.has("walk")  # (`walk`: everyone runs right, a look at the figures moving)
	var turn := exps.has("turn")  # (`turn`: everyone turning back and forth on the spot, a look at what flips with them)
	scene.set("input_provider", func(_slot: int, t: int) -> Vector3:
		if turn:
			return Vector3(1 if (t / 40) % 2 == 0 else -1, 0, 0) if t % 40 < 6 else Vector3.ZERO
		return Vector3(1, 0, 2) if run else Vector3.ZERO)
	get_tree().root.add_child(scene)
	var load_t1 := Time.get_ticks_usec()
	var firsts: Array = []
	for k in 8:
		var f0 := Time.get_ticks_usec()
		await get_tree().process_frame
		var f1 := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		firsts.append("%d+%d" % [(f1 - f0) / 1000, (Time.get_ticks_usec() - f1) / 1000])
	print("BENCH load %s: %.0f ms to build, %.0f ms to 8 frames drawn; frames (to process + to drawn) %s" % [what, (load_t1 - load_t0) / 1000.0, (Time.get_ticks_usec() - load_t0) / 1000.0, " ".join(firsts)])
	for x in exps:  # (`costume-vampire`: everyone in that costume, a look at it)
		if x.begins_with("costume-"):
			await get_tree().process_frame
			for p: Node in scene.get("players"):
				if p.has_method("set_costume"):
					p.call("set_costume", x.substr(8))
	for i in WARM:
		await get_tree().process_frame
	if exps.has("shot-models"):  # (a look: a row of models close up by the start, for the merge's A/B)
		var wmn: Node = scene.find_child("WorldMap", true, false)
		if wmn == null:
			wmn = scene
		var pl3: Variant = wmn.get("players")
		var p0: Node3D = (pl3 as Array)[0] if pl3 is Array and not (pl3 as Array).is_empty() and (pl3 as Array)[0] is Node3D else null
		print("BENCH shot-models: player %s in %s" % [str(p0), wmn.name])
		if p0 != null:
			var cam := get_viewport().get_camera_3d()
			var right := cam.global_basis.x.normalized() if cam != null else Vector3.RIGHT
			var toward := (cam.global_position - p0.global_position) if cam != null else Vector3.BACK
			toward.y = 0.0
			toward = toward.normalized()
			var types := ["boss_chicken", "chick", "walker_slime", "seed_acorn", "boss_bull", "hopper_frog"]
			for i in types.size():
				if not BossModel.has_model(types[i]):
					continue
				var bm := BossModel.new(types[i])
				wmn.add_child(bm)
				bm.global_position = p0.global_position + toward * 2.5 + right * (float(i) - 2.5) * 1.6 + Vector3(0, -0.6, 0)
				bm.scale *= 0.55 if types[i].begins_with("boss_") else 1.0
				bm.face_now(toward)
				bm.play("idle", 0.0)
	if exps.has("shot-island"):  # (a look: the island held still, one shot; with no-merge, the A/B)
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		for k in 5:
			await get_tree().process_frame
		_js("window.__shot = 'island';")
		while str(JavaScriptBridge.eval("String(window.__next)", true)) != "island":
			await get_tree().process_frame
		scene.process_mode = Node.PROCESS_MODE_INHERIT
	if exps.has("glow-ab"):  # (a look: the scene held still, a shot with the glow on, then one with it off)
		scene.process_mode = Node.PROCESS_MODE_DISABLED
		for k in 5:
			await get_tree().process_frame
		for ab in ["glowA", "glowB"]:
			if ab == "glowB":
				for we in get_tree().root.find_children("*", "WorldEnvironment", true, false):
					if (we as WorldEnvironment).environment != null:
						(we as WorldEnvironment).environment.glow_enabled = false
				for k in 5:
					await get_tree().process_frame
			_js("window.__shot = '%s';" % ab)
			while str(JavaScriptBridge.eval("String(window.__next)", true)) != ab:
				await get_tree().process_frame
		scene.process_mode = Node.PROCESS_MODE_INHERIT
	if exps.has("swim") and what == "map":
		var spots := PerfProbe.water_cells(scene)
		for k in 6:
			PerfProbe.keep_swimming(scene, spots)
			for j in 15:
				await get_tree().process_frame
	if exps.has("layers"):
		var info: Array[String] = []
		for c in scene.get_children():
			if c is CanvasLayer:
				var kinds := {}
				for g in c.get_children():
					kinds[g.get_class()] = int(kinds.get(g.get_class(), 0)) + 1
				info.append("%s layer %d: %s" % [c.name, (c as CanvasLayer).layer, str(kinds)])
		for c in scene.get_children():
			if c is CanvasLayer:
				var b := await _measure(30)
				(c as CanvasLayer).visible = false
				var m := await _measure(30)
				(c as CanvasLayer).visible = true
				c.process_mode = Node.PROCESS_MODE_DISABLED
				var m2 := await _measure(30)
				c.process_mode = Node.PROCESS_MODE_INHERIT
				info.append("%s: hidden saves %d draws %.1f ms; process off saves %d draws %.1f ms" % [c.name, b.x - m.x, b.y - m.y,
					b.x - m2.x, b.y - m2.y])
		_js("window.__hud = %s;" % JSON.stringify("
".join(info)))
	if exps.has("2d-bisect") and what != "map":  # (each kind of 2D node turned off in turn: the frame's work it costs)
		await _bisect_2d(scene)
	if exps.has("draws-bisect"):  # (each 3D group hidden in turn: the draws it costs)
		var groups: Array[Node3D] = []
		for c in scene.get_children():
			if c is Node3D and c.get_child_count() > 0:
				groups.append(c)
				for g in c.get_children():
					if g is Node3D and g.get_child_count() > 3:
						groups.append(g)
		scene.process_mode = Node.PROCESS_MODE_DISABLED  # (held still: the draws steady)
		for k in 10:
			await get_tree().process_frame
		var base := await _measure(40)
		print("BENCH draws-bisect base %d draws (held still)" % base.x)
		var hid: Array = scene.find_children("*", "SpriteBase3D", true, false).filter(func(s: Node) -> bool:
			return (s as VisualInstance3D).layers == 0 and (s as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and (s as Node3D).is_visible_in_tree())
		for s: GeometryInstance3D in hid:
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nohid := await _measure(40)
		for s: GeometryInstance3D in hid:
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		print("BENCH draws-bisect hidden sprites' shadows off (x%d): %d draws" % [hid.size(), nohid.x])
		var casters := {}
		for gi in scene.find_children("*", "GeometryInstance3D", true, false):
			if (gi as GeometryInstance3D).is_visible_in_tree() and (gi as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				var up: Node = gi.get_parent()
				var owner_key := ""
				while up != null and up != scene:
					if up.get_script() != null and (up.get_script() as Script).resource_path != "":
						owner_key = (up.get_script() as Script).resource_path.get_file()
						break
					up = up.get_parent()
				var ck: String = gi.get_class() + " under " + owner_key
				casters[ck] = int(casters.get(ck, 0)) + 1
				if owner_key == "world_map.gd":
					var named: Node = gi
					while named.get_parent() != null and named.get_parent().get_script() == null:
						named = named.get_parent()
					var mesh_kind: String = (gi as MeshInstance3D).mesh.get_class() if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null else "-"
					var fk: String = "  ...%s %s top %s (%s)" % [gi.get_class(), mesh_kind, String(named.name).rstrip("0123456789@"), String(gi.name).rstrip("0123456789@")]
					casters[fk] = int(casters.get(fk, 0)) + 1
		for bm in scene.find_children("*", "Node3D", true, false).filter(func(x: Node) -> bool: return x.get_script() == BossModel):
			var sizes: Array[float] = []
			var whole := AABB()
			for mi: MeshInstance3D in bm.find_children("*", "MeshInstance3D", true, false):
				if mi.is_visible_in_tree() and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					var ab := mi.global_transform * mi.get_aabb()
					sizes.append(ab.get_longest_axis_size())
					whole = ab if sizes.size() == 1 else whole.merge(ab)
			sizes.sort()
			var shown: Array = bm.find_children("*", "GeometryInstance3D", true, false).filter(func(g: Node) -> bool: return (g as GeometryInstance3D).is_visible_in_tree())
			print("BENCH bossparts %s type %s (in %s) in tree %s at %s: %d shown, %d casters, model %.2f" % [bm.name, str(bm.get("type")), bm.get_parent().name,
				str((bm as Node3D).is_visible_in_tree()), str((bm as Node3D).global_position.snapped(Vector3.ONE)), shown.size(), sizes.size(), whole.get_longest_axis_size()])
		var ckeys := casters.keys()
		ckeys.sort_custom(func(a: String, b: String) -> bool: return casters[a] > casters[b])
		for ck: String in ckeys.slice(0, 15):
			print("BENCH casters %4d  %s" % [casters[ck], ck])
		var kinds := {}  # (the world's own children, by kind: many small ones hidden together)
		var wm: Node = scene.find_child("WorldMap", true, false)
		if wm == null:
			wm = scene
		for c in wm.get_children():
			if c is Node3D:
				var key := c.get_class() + ":" + str(c.name).rstrip("0123456789@_").lstrip("@")
				if c.get_script() != null and (c.get_script() as Script).resource_path != "":
					key = (c.get_script() as Script).resource_path.get_file() + ":" + key
				if not kinds.has(key):
					kinds[key] = []
				(kinds[key] as Array).append(c)
		for key: String in kinds:
			var list: Array = (kinds[key] as Array).filter(func(n: Node3D) -> bool: return n.visible)
			if list.is_empty():
				continue
			for n: Node3D in list:
				n.visible = false
			var m := await _measure(20)
			for n: Node3D in list:
				n.visible = true
			if base.x - m.x >= 3:
				print("BENCH draws-kind %4d draws  %-44s x%d" % [base.x - m.x, key, list.size()])
		scene.process_mode = Node.PROCESS_MODE_INHERIT
		for g in groups:
			var was := g.visible
			g.visible = false
			var m := await _measure(20)
			g.visible = was
			if base.x - m.x >= 3:
				print("BENCH draws-bisect %-32s %4d nodes  saves %4d draws" % [str(g.get_parent().name).left(12) + "/" + str(g.name).left(18),
					g.get_child_count(), base.x - m.x])
	if exps.has("shot-stack") and what == "map":  # (a look, not a measure: P2 stood on P1's head, everyone else still)
		var pl: Array = scene.get("players")
		for q: Node in pl.slice(2):
			q.process_mode = Node.PROCESS_MODE_DISABLED
			(q as Node3D).visible = false
		MapStacking.attach(pl[1], pl[0], 0.0)
		_js("window.__shot = 'stack';")
		for k in 600:
			await get_tree().process_frame
	if exps.has("shot-side") and what == "map":  # (a look: the held-up friend from the side, low)
		var pl: Array = scene.get("players")
		for q: Node in pl.slice(2):
			q.process_mode = Node.PROCESS_MODE_DISABLED
			(q as Node3D).visible = false
		MapStacking.attach(pl[1], pl[0], 0.0)
		var md: MapData = scene.get("map")
		var open_cell := Vector2i(-1, -1)  # (somewhere open: land with no prop near, so nothing's in the way)
		for r in range(2, 30):
			for k in r * 8:
				var c := md.cell_of(pl[0].global_position) + Vector2i(roundi(cos(TAU * k / (r * 8)) * r), roundi(sin(TAU * k / (r * 8)) * r))
				if open_cell.x < 0 and md.has_land(c.x, c.y) and not md.props.any(func(pr: Dictionary) -> bool:
						return absi(int(pr.cell[0]) - c.x) <= 4 and absi(int(pr.cell[1]) - c.y) <= 4):
					open_cell = c
		if open_cell.x >= 0:
			pl[0].global_position = md.cell_top(open_cell) + Vector3(0, MapPlayer.FEET + 0.05, 0)
			pl[0].velocity = Vector3.ZERO
		_js("window.__shot = 'side';")
		for k in 600:
			scene.set("cam_yaw", float(scene.get("cam_yaw")) + (PI * 0.5 if k == 0 else 0.0))
			scene.set("cam_pitch", deg_to_rad(18.0))
			scene.set("_zoom_k", 2.6)
			await get_tree().process_frame
	if exps.has("shaders"):  # (how many different shaders the scene's 3D things use, and from what)
		var by_shader := {}  # shader rid -> [count, a description]
		var walk := func(m: Material, who: String, self_ref: Callable) -> void:
			if m == null:
				return
			var rid: RID = m.get_shader_rid()
			var desc: String = ""
			if m is ShaderMaterial:
				desc = "Shader " + ((m as ShaderMaterial).shader.resource_path if (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path != "" else "inline:" + str(hash((m as ShaderMaterial).shader.code if (m as ShaderMaterial).shader != null else "")))
			elif m is BaseMaterial3D:
				var b := m as BaseMaterial3D
				desc = "%s transp%d shade%d vcol%d emis%d tex%d cull%d billb%d depth%d spec%d rim%d nofog%d alphasc%d prox%d grow%d" % [m.get_class(), b.transparency, b.shading_mode, int(b.vertex_color_use_as_albedo), int(b.emission_enabled),
					int(b.albedo_texture != null), b.cull_mode, b.billboard_mode, b.depth_draw_mode, b.specular_mode, int(b.rim_enabled), int(b.disable_fog), b.alpha_scissor_threshold * 100, int(b.proximity_fade_enabled), int(b.grow)]
			else:
				desc = m.get_class()
			var key := desc
			if not by_shader.has(key):
				by_shader[key] = [0, desc, who]
			by_shader[key][0] += 1
			if m.next_pass != null:
				self_ref.call(m.next_pass, who + ">next", self_ref)
		for gi: GeometryInstance3D in scene.find_children("*", "GeometryInstance3D", true, false):
			var who := gi.get_class() + ":" + String(gi.name).rstrip("0123456789@") + "<" + String(gi.get_parent().name).rstrip("0123456789@")
			walk.call(gi.material_override, who, walk)
			walk.call(gi.material_overlay, who + "(overlay)", walk)
			if gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null:
				var mi := gi as MeshInstance3D
				for s in mi.mesh.get_surface_count():
					walk.call(mi.get_surface_override_material(s), who, walk)
					walk.call(mi.mesh.surface_get_material(s), who, walk)
			if gi is SpriteBase3D:
				walk.call((gi as SpriteBase3D).get("material_override"), who, walk)
		var keys := by_shader.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return str(by_shader[a][1]) < str(by_shader[b][1]))
		print("BENCH shaders %s: %d different" % [what, keys.size()])
		for k: String in keys:
			print("BENCH shader x%-4d %s   e.g. %s" % [by_shader[k][0], by_shader[k][1], by_shader[k][2]])
	if exps.has("warm"):  # (the loading screen's shader warming, timed: a phone's light one or the full one)
		var t0 := Time.get_ticks_msec()
		var holder := ShaderWarm.build(scene)
		var frames := 0
		var peak := 0.0
		while holder != null and not ShaderWarm.step(holder) and frames < 5000:
			var f0 := Time.get_ticks_msec()
			await get_tree().process_frame
			frames += 1
			peak = maxf(peak, Time.get_ticks_msec() - f0)
			if frames == 30:
				_mem_report(what + "-warming")
		var tails := scene.find_children("*", "Node", false, false).filter(func(n: Node) -> bool: return n is ShaderWarm.Tail).size()
		ShaderWarm.finish(holder)
		var line := "WARM %s phone=%s frames %d, %d ms, slowest frame %d ms, tail %d" % [what, ShaderWarm.phone(), frames, Time.get_ticks_msec() - t0, peak, tails]
		print(line)
		_js("window.__mem = (window.__mem || '') + %s;" % JSON.stringify(line + "
"))
	if exps.has("mem"):  # (what's in video memory: the biggest textures and buffers, totals; window.__mem)
		for k in 180:
			await get_tree().process_frame
		_mem_report(what)
	if what == "map" and (exps.has("shot-lookup") or exps.has("shot-pool") or exps.has("shot-finds") or exps.has("shot-rocks")):
		await _shots_island(scene)
	if exps.has("shot-turn") and what != "map":  # (a look: the 2D figures turning, window.__shot counting the frames)
		for k in 900:
			_js("window.__shot = 'turn-%d';" % k)
			await get_tree().process_frame
	if exps.has("shot-map") and what == "map":  # (a look: the full map, M)
		var ms := MapScreen.new(scene)
		ms.name = "MapScreen"
		scene.add_child(ms)
		_js("window.__shot = 'map';")
		for k in 600:
			await get_tree().process_frame
		ms.close()
	if exps.has("player-bisect"):
		await _player_bisect(scene)
	if exps.has("hud-bisect"):
		await _hud_bisect(scene)
	for nm in ["minimap", "compass"]:
		if exps.has("no-" + nm):
			var o: Variant = scene.get(nm)
			if o is CanvasItem:
				(o as CanvasItem).visible = false
				(o as Node).process_mode = Node.PROCESS_MODE_DISABLED
				scene.set(nm, null)  # (its follow() would show it again)
	if exps.has("no-cards"):
		var h: Node = scene.get("hud")
		for k in ["_chips", "_chips_top", "_float"]:
			var n: Variant = h.get(k) if h != null else null
			if n is CanvasItem:
				(n as CanvasItem).visible = false
	if exps.has("freeze-rigs") and what == "map":  # (every figure's skeleton held still: what posing them costs)
		for q: Node in scene.get("players"):
			var rg: Variant = q.get("rig")
			if rg is Node:
				(rg as Node).process_mode = Node.PROCESS_MODE_DISABLED
				for sk in (rg as Node).find_children("*", "Skeleton3D", true, false):
					sk.process_mode = Node.PROCESS_MODE_DISABLED
	for e in exps:
		if e.begins_with("pose-"):  # (`pose-0`: the figures never posed; `pose-3`: every third frame)
			MapPlayer.bench_pose = int(e.get_slice("-", 1))
	if exps.has("no-players-proc") and what == "map":
		for q: Node in scene.get("players"):
			q.process_mode = Node.PROCESS_MODE_DISABLED
	if exps.has("no-render"):  # (`no-render`: nothing drawn - the scripts' and the sim's share of a frame)
		RenderingServer.render_loop_enabled = false
	if exps.has("no-hud"):
		for c in scene.get_children():
			if c is CanvasLayer:
				(c as CanvasLayer).visible = false
				c.process_mode = Node.PROCESS_MODE_DISABLED
	var frames: Array = []
	var proc := 0.0
	var phys := 0.0
	var draws := 0
	var slow := 0
	var swim_spots: Array = []
	if exps.has("swim") and what == "map":  # (`?x=swim`: everyone kept in the water)
		swim_spots = PerfProbe.water_cells(scene)
		print("BENCH swim: %d water cells" % swim_spots.size())
	if exps.has("laps"):  # (`laps`: each part of the game's tick, ms a tick, in window.__parts)
		World.laps.clear()
		World.laps_on = true
	var ticks0 := Engine.get_physics_frames()
	var last := Time.get_ticks_usec()
	for i in FRAMES:
		if not swim_spots.is_empty() and i % 15 == 0:
			PerfProbe.keep_swimming(scene, swim_spots)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		frames.append(ms)
		slow += int(ms > 20.0)
		last = now
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var ticks := Engine.get_physics_frames() - ticks0
	if World.laps_on:
		World.laps_on = false
		var ks := World.laps.keys()
		ks.sort_custom(func(a: String, b: String) -> bool: return World.laps[a] > World.laps[b])
		var line := "%s %s ticks/frame %.2f laps:" % [quality, label, float(ticks) / FRAMES]
		for k: String in ks:
			line += "  %s %.2f" % [k, World.laps[k] / 1000.0 / maxi(ticks, 1)]
		print("BENCH " + line)
		_js("window.__parts = (window.__parts || '') + %s;" % JSON.stringify(line + "\n"))
	if what == "map":  # (where the island's script time goes: each part run 10 more times on its own)
		var parts := {}
		var t0 := Time.get_ticks_usec()
		for k in 10:
			for q: Node in scene.get("players"):
				q.call(&"_process", 0.016)
		parts["players _process"] = (Time.get_ticks_usec() - t0) / 10000.0
		t0 = Time.get_ticks_usec()
		for k in 10:
			scene.call(&"_process", 0.016)
		parts["island _process"] = (Time.get_ticks_usec() - t0) / 10000.0
		t0 = Time.get_ticks_usec()
		for k in 10:
			scene.call(&"_step", 1.0 / 60.0)
		parts["island _step"] = (Time.get_ticks_usec() - t0) / 10000.0
		print("BENCH parts %s %s: %s" % [quality, label, str(parts)])
		_js("window.__parts = (window.__parts || '') + %s;" % JSON.stringify("%s %s: %s
" % [quality, label, str(parts)]))
	frames.sort()
	var sum := 0.0
	for t: float in frames:
		sum += t
	RenderingServer.render_loop_enabled = true
	rows.append([quality, label, sum / FRAMES, frames[int(FRAMES * 0.95)], 100.0 * slow / FRAMES, proc / FRAMES, phys / FRAMES, draws / FRAMES])
	print("BENCH done %s %s" % [quality, label])
	scene.queue_free()
	Session.play_path = ""
	for i in 5:
		await get_tree().process_frame


## `?x=shot-ui`: every menu in turn on the island (the Shop, each inventory tab, pause, Settings), then the
## lobby's look editor and the Achievements screen, its cursor moving every few frames: a row per menu
## (frame avg / p95, the scripts' time, draws) in window.__phone, and a shot of each (window.__shot).
func _ui_pass(phone: bool) -> void:
	_js("window.__phone = window.__phone || [];")
	_roster()
	if phone:
		Session.roster[0].device = TouchPad.DEVICE
	Session.map_path = "res://maps/world_1.json"
	Session.play_path = ""
	Session.map_taken.clear()
	Session.map_powers = {}
	Session.map_return = {}
	var map: Node = load("res://scenes/map.tscn").instantiate()
	map.set("input_provider", func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO)
	get_tree().root.add_child(map)
	for i in WARM:
		await get_tree().process_frame
	var down := InputFrame.new()
	down.move_y = 1.0
	var none := InputFrame.new()
	await _ui_row("island", map, func(_k: int) -> void: pass)
	var shop = MapMenus.Shop.new(map, 0)
	map.call("_open_menu", shop)
	await _ui_row("shop", map, func(k: int) -> void:
		shop.step(down if k % 6 == 0 else none)
		map.call("_draw_map_menu"))
	map.set("_menu", null)
	map.call("_close_menu_view")
	var inv = MapMenus.Inventory.new(map, 0)
	map.call("_open_menu", inv)
	for t in MapMenus.Inventory.Tab.size():
		inv.tab = t
		inv.sel = 0
		await _ui_row("inv " + MapMenus.Inventory.TAB_NAMES[t].to_lower(), map, func(k: int) -> void:
			inv.step(down if k % 6 == 0 else none)
			map.call("_draw_map_menu"))
	map.set("_menu", null)
	map.call("_close_menu_view")
	map.call("_open_pause", 0)
	await _ui_row("pause", map, func(k: int) -> void:
		if k % 6 == 0:
			map.set("_pause_sel", (k / 6) % 6)
			map.call("_draw_pause"))
	for page in ["Graphics", "Settings"]:
		SettingsRows.group = SettingsRows.PAGES[page]
		map.set("_settings_open", true)
		await _ui_row(page.to_lower(), map, func(k: int) -> void:
			if k % 6 == 0:
				map.set("_settings_sel", (k / 6) % SettingsRows.count())
				map.call("_draw_pause"))
	map.call("_close_pause")
	map.queue_free()
	for k in 5:
		await get_tree().process_frame
	var lb: Node = load("res://scenes/lobby.tscn").instantiate()
	get_tree().root.add_child(lb)
	for k in 10:
		await get_tree().process_frame
	while Net.add_bot():
		pass
	for k in 30:
		await get_tree().process_frame
	await _ui_row("lobby", lb, func(_k: int) -> void: pass)
	lb._open_look_editor(0, int(Net.lobby[0].device))
	var le: LookEditor = lb._look_editor
	await _ui_row("look editor", lb, func(k: int) -> void:
		if le != null and k % 20 == 0:
			le.roll_look())
	if le != null:
		le._close()
	lb.queue_free()
	for k in 5:
		await get_tree().process_frame
	var ach: Node = load("res://scenes/achievements.tscn").instantiate()
	get_tree().root.add_child(ach)
	for k in 10:
		await get_tree().process_frame
	await _ui_row("achievements", ach, func(k: int) -> void:
		if k % 6 == 0:
			ach.set("_sel", (k / 6) % 20)
			ach.call("_highlight"))
	_js("window.__shot = 'done';")


## One menu's row: `each` runs every frame for 240 frames (after 30 to settle), then a shot of it.
func _ui_row(key: String, _scene: Node, each: Callable) -> void:
	for k in 30:
		each.call(k)
		await get_tree().process_frame
	var times: Array[float] = []
	var proc := 0.0
	var draws := 0.0
	_js("window.__busy = [];")
	var last := Time.get_ticks_usec()
	for k in 240:
		each.call(k)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		last = now
	var sum := 0.0
	for t in times:
		sum += t
	times.sort()
	var n := times.size()
	var busy := "-"
	if OS.has_feature("web"):  # (the main thread's time per browser frame: phone_bench wraps requestAnimationFrame)
		busy = str(JavaScriptBridge.eval("(() => { const b = (window.__busy || []).slice().sort((x, y) => x - y); if (!b.length) return '-'; return (b.reduce((a, c) => a + c, 0) / b.length).toFixed(2) + ' p95 ' + b[Math.floor(b.length * 0.95)].toFixed(2); })()", true))
	var row := "%-15s frame %5.2f p95 %5.2f | busy %s | draws %4d" % [key, sum / n, times[int(n * 0.95)], busy, draws / n]
	print("BENCH ui " + row)
	_js("window.__phone.push(%s);" % JSON.stringify(row))
	_js("window.__shot = '%s';" % key.replace(" ", "_"))
	if OS.has_feature("web"):
		while str(JavaScriptBridge.eval("String(window.__next)", true)) != key.replace(" ", "_"):
			await get_tree().process_frame


## Prints (and puts in window.__mem) the video memory in use: the totals, and the loaded pictures by size.
func _mem_report(what: String) -> void:
	var cached: Array = []
	_cached_pngs("res://assets", cached)
	cached.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var total := 0
	for c: Array in cached:
		total += int(c[0])
	var lines := PackedStringArray()
	lines.append("MEM %s pictures loaded %d = %.1f MB, video %.1f MB, tex %.1f MB, buffers %.1f MB, static %.1f MB, objects %d, nodes %d" % [what, cached.size(),
		total / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	for c: Array in cached.slice(0, 30):
		lines.append("MEM   %6.2f MB %s %s" % [int(c[0]) / 1048576.0, c[2], c[1]])
	for l in lines:
		print(l)
	_js("window.__mem = (window.__mem || '') + %s;" % JSON.stringify("
".join(lines) + "
"))


func _cached_pngs(dir: String, out: Array) -> void:
	for f in ResourceLoader.list_directory(dir):
		var p := dir.path_join(f)
		if f.ends_with("/"):
			_cached_pngs(p.trim_suffix("/"), out)
		elif f.get_extension() in ["png", "jpg", "webp"] and ResourceLoader.has_cached(p):
			var t := load(p) as Texture2D
			if t != null:
				out.append([t.get_width() * t.get_height() * 4, p, "%dx%d" % [t.get_width(), t.get_height()]])
