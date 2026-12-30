extends Node

## Finds what makes the game stutter (off unless asked for: `?hitch` on the browser build's address, or
## `-- --hitch`). Every frame that takes much longer than it should is printed (the browser's console, or
## the terminal) with what it was made of - the game's own code, new pictures sent to the graphics card -
## and the first-time things that happened just before it (a sprite sheet read, an effect's first spawn,
## a scene change). A long frame with little code and no new pictures is the browser building a shader
## the first time something is drawn. window.__hitches holds them all, for a script to read.

const SLOW_MS := 45.0

var _slowed := false
var on := false
var _last := 0
var _vmem := 0.0
var _draw_from := 0  # (when the frame began drawing, and how long that took)
var _draw_us := 0
var _notes: Array = []   # [usec, what]: the last second's, told with a long frame
var _scene := ""
var _all: Array = []
var _play := ""
var _vram_at := -1.0  # (`&vram=N`: N seconds into the island, the texture list)
var _vram_t := 0.0
var _at := Vector2i(-1, -1)
var _at_t := 0.0
var _play_t := 0.0
var trail := ""  # (`&trail=kind`: P1 wears that trail on the island - a look at it)
var rig := false  # (`&rig=1`: the 3D figures, even where the speed check fell back to sprites)
var up := 0.0  # (`&up=M`: put down that many metres up - onto a tree's nest; F9 puts them back up there)
var _drop_at := Vector3.INF
var _f9 := false
var split := 0  # (`&split=N`: N players on this machine, spread over the island - a look at splitscreen)
var _split_t := 0.0
var stored: Array = []  # (`&stored=speed,wings,...`: P1's storage holds these on the island - a look at the power-up wheel)
var bots := 0  # (`&bots=N`: N bots drop in on the island - a measure of a full house)
var far := 1.0  # (`&far=K`: the island camera K times further out - a look at something tall)
var door := ""  # (`&door=2-1`: P1 goes in through that level's door, in slow motion - a look at the way in)
var _door_t := 0.0
var give := ""  # (`&give=a,b`: P1 gets these power-ups in the first 2D level - a look at them, e.g. twin,twin)
var _give_t := 0.0


func _ready() -> void:
	HitchLog.mark("hitch_log starts")
	process_mode = Node.PROCESS_MODE_ALWAYS
	on = OS.get_cmdline_user_args().has("--hitch")
	if OS.has_feature("web"):
		var v: Variant = JavaScriptBridge.eval("location.search.indexOf('hitch') >= 0 ? 1 : 0", true)
		on = on or (v != null and int(v) == 1)
	set_process(on)
	if on:
		RenderingServer.frame_pre_draw.connect(func() -> void: _draw_from = Time.get_ticks_usec())
		RenderingServer.frame_post_draw.connect(func() -> void: _draw_us = Time.get_ticks_usec() - _draw_from)
		print("HITCH logging on (frames over %d ms)" % SLOW_MS)
		if OS.has_feature("web"):  # (`&play=w1_1`: once on the island, into that level - a measuring run's way in)
			var v: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('play') || ''", true)
			_play = str(v) if v != null else ""
			var at: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('at') || ''", true)
			if at != null and str(at).contains(","):  # (`&at=x,z`: P1 put down on that island cell - a look at it)
				_at = Vector2i(int(str(at).get_slice(",", 0)), int(str(at).get_slice(",", 1)))
			var tr: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('trail') || ''", true)
			trail = str(tr) if tr != null else ""
			var rg: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('rig') || ''", true)
			rig = rg != null and str(rg) == "1"
			var upv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('up') || ''", true)
			up = float(str(upv)) if upv != null and str(upv).is_valid_float() else 0.0
			var fr: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('far') || ''", true)
			if fr != null and str(fr).is_valid_float():
				far = clampf(float(str(fr)), 0.5, 8.0)
			var spv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('split') || ''", true)
			split = clampi(int(str(spv)), 0, 8) if spv != null and str(spv).is_valid_int() else 0
			var stv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('stored') || ''", true)
			if stv != null and str(stv) != "":
				stored = Array(str(stv).split(",", false)).slice(0, Session.STORAGE_MAX)
			var bv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('bots') || ''", true)
			bots = clampi(int(str(bv)), 0, 23) if bv != null and str(bv).is_valid_int() else 0
			var isl: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('island') || ''", true)
			if isl != null and str(isl).is_valid_filename() and str(isl) != "":  # (`&island=world_2`: start on that island)
				Session.map_path = "res://maps/%s.json" % str(isl)
				Session.map_override = Session.map_path  # (the lobby asks map_for_level which island)
			var cl: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('cleared') || ''", true)
			if cl != null and str(cl) != "":  # (`&cleared=w2_1,w2_2`: those levels count as cleared - a look at the islands' doors)
				for lv in str(cl).split(","):
					Session.stats["res://levels/%s.json" % lv] = {"medals": 1, "rescued": 0, "best": 0.0}
			var dr: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('door') || ''", true)
			door = str(dr) if dr != null else ""
			var gv: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('give') || ''", true)
			give = str(gv) if gv != null else ""
			var vr: Variant = JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('vram') || ''", true)
			if vr != null and str(vr) != "":
				_vram_at = maxf(float(str(vr)), 1.0) if str(vr).is_valid_float() else 8.0


## `&split=N`: N-1 more players drop in (standing still) and everyone's put far apart on land, so the screen splits.
func _spread(scene: Node, n: int) -> void:
	var m: MapData = scene.get("map")
	var p0: Node3D = scene.get("players")[0]
	var taken: Array[Vector2i] = [m.cell_of(p0.global_position)]
	var land: Array[Vector2i] = []
	for z in range(4, m.depth - 4, 3):
		for x in range(4, m.width - 4, 3):
			var solid := true  # (solid ground all round: not a rock out at sea they'd be fished back from)
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					solid = solid and m.has_land(x + dx, z + dz)
			if solid:
				land.append(Vector2i(x, z))
	for i in range(1, n):
		var q: Node3D = scene.call(&"drop_in", 100 + i)
		if q == null or land.is_empty():
			continue
		var best := land[0]
		var best_d := -1.0
		for c in land:  # (the land furthest from everyone put down so far)
			var d := INF
			for t in taken:
				d = minf(d, Vector2(c - t).length())
			if d > best_d:
				best_d = d
				best = c
		taken.append(best)
		q.global_position = m.cell_top(best) + Vector3(0, 1.0, 0)


## Something happening for the first time (a sprite sheet read, an effect's first spawn): told with the next long frame.
## A step of starting up, timed from the engine's start (with `?hitch` / --hitch; works before this autoload is ready).
static func mark(what: String) -> void:
	if _marks < 0:
		_marks = 1 if OS.get_cmdline_user_args().has("--hitch") else 0
		if OS.has_feature("web"):
			var v: Variant = JavaScriptBridge.eval("location.search.indexOf('hitch') >= 0 ? 1 : 0", true)
			_marks = maxi(_marks, int(v) if v != null else 0)
	if _marks == 1:
		print("BOOT %6d ms  %s" % [Time.get_ticks_msec(), what])


static var _marks := -1
var _frames := 0


func note(what: String) -> void:
	if on:
		_notes.append([Time.get_ticks_usec(), what])
		if _notes.size() > 60:
			_notes.remove_at(0)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _frames < 6:  # (the first frames' starts, with the BOOT steps)
		_frames += 1
		mark("frame %d" % _frames)
	var scene := get_tree().current_scene
	var sname := str(scene.scene_file_path.get_file()) if scene != null else ""
	if sname != _scene:
		_scene = sname
		note("scene " + sname)
		_play_t = 0.0
	if _play != "" and sname == "map.tscn" and not Loading.busy() and scene.has_method(&"_enter_level"):
		_play_t += _delta
		if _play_t > 3.0:
			scene.call(&"_enter_level", "res://levels/%s.json" % _play, "start")
			_play = ""
	if not stored.is_empty() and sname in ["map.tscn", "world.tscn"] and not Loading.busy() and not scene.get("players").is_empty():
		Session.storage[int(scene.get("players")[0].get("slot"))] = stored
		stored = []
	if bots > 0 and sname == "map.tscn" and not Loading.busy() and not scene.get("players").is_empty():
		_split_t += _delta
		if _split_t > 2.5:
			for i in bots:
				var q: Node = scene.call(&"drop_in", BotBrain.DEVICE + i)
				if q != null:
					var e: Dictionary = Session.roster[int(q.get("slot"))]
					e["bot_skill"] = 6
					e["bot_traits"] = BotBrain.DEFAULT_TRAITS
			bots = 0
	if split > 1 and sname == "map.tscn" and not Loading.busy() and not scene.get("players").is_empty():
		_split_t += _delta
		if _split_t > 2.5:
			_spread(scene, split)
			split = 0
	if _at.x >= 0 and sname == "map.tscn" and not Loading.busy() and not scene.get("players").is_empty():
		_at_t += _delta
		if _at_t > 2.0 and (up <= 0.0 or Input.is_key_pressed(KEY_F9)):  # (put down up high: on F9, to watch the fall)
			var p: Node3D = scene.get("players")[0]
			p.global_position = (scene.get("map") as MapData).cell_top(_at) + Vector3(0, 1.0 + up, 0)
			_drop_at = p.global_position
			if rig:
				Session.rig_fallback = false
				Session.set_setting("models", "3d")
			if trail != "":
				var slot := int(p.get("slot"))
				var o: Dictionary = Session.owned_of(slot).duplicate(true)
				o["trail"] = trail
				Session.set_owned(slot, o)
				p.call(&"set_trail", trail)
			_at = Vector2i(-1, -1)
	if door != "" and _at.x < 0 and sname == "map.tscn" and not Loading.busy() and not scene.get("players").is_empty():
		_door_t += _delta
		if _door_t > 4.0:  # (the way in, a fifth the speed: the screenshots catch it mid-swing)
			var n: Dictionary = (scene.get("map") as MapData).node(door)
			if not n.is_empty():
				Engine.time_scale = 0.2
				_slowed = true
				scene.call(&"_start_door", n, scene.get("players")[0])
			door = ""
	if _slowed and sname != "map.tscn":  # (only what it slowed itself: online the tempo sets this, and a step cut short puts the machines out of step)
		_slowed = false
		Engine.time_scale = 1.0
	if _drop_at != Vector3.INF and sname == "map.tscn" and Input.is_key_pressed(KEY_F9) and not _f9:  # (F9: back up there)
		(scene.get("players")[0] as Node3D).global_position = _drop_at
		scene.get("players")[0].set(&"velocity", Vector3.ZERO)
	if _drop_at == Vector3.INF and Input.is_key_pressed(KEY_F9) and not _f9 and scene != null:  # (in a level, F9: onto its first crown)
		var w: Node = scene if scene is World else null
		if w == null:
			for n in scene.find_children("*", "Node2D", true, false):
				if n is World:
					w = n
					break
		if w != null and not (w as World).players.is_empty():
			for e: Entity in (w as World).entities:
				if is_instance_valid(e) and str(e.get("type")) == "medal" and bool(e.get("alive")):
					(w as World).players[0].position = e.position + Vector2(0, -4)
					break
	_f9 = Input.is_key_pressed(KEY_F9)
	if give != "" and scene != null and not Loading.busy():
		var gw: Node = scene if scene is World else null
		if gw == null:
			for n in scene.find_children("*", "Node2D", true, false):
				if n is World:
					gw = n
					break
		if gw != null and not (gw as World).players.is_empty():
			_give_t += _delta
			if _give_t > 2.0:
				for k in give.split(",", false):
					(gw as World).players[0].give(k)
				give = ""
	if _vram_at > 0.0 and not Loading.busy() and sname == "map.tscn":
		_vram_t += _delta
		if _vram_t > _vram_at:  # (`?hitch&vram`: what's in video memory, biggest first)
			_vram_at = -1.0
			_dump_vram(sname)
	var vmem := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	if _last > 0:
		var ms := (now - _last) / 1000.0
		if ms > SLOW_MS:
			var code := (Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0
			var recent: Array[String] = []
			for nt: Array in _notes:
				if _last - int(nt[0]) < 1000000:  # (a second before the long frame, and all through it)
					recent.append("%s (%.0f ms ago)" % [nt[1], (now - int(nt[0])) / 1000.0])
			var where := _scene + (" [loading]" if Loading.busy() else "")
			var line := "HITCH %4.0f ms  code %3.0f ms  drawing %3.0f ms  new pictures %+.1f MB  in %s  after: %s" % [ms, code, _draw_us / 1000.0, vmem - _vmem, where,
				", ".join(recent) if not recent.is_empty() else "-"]
			print(line)
			_all.append({ms = ms, code = code, draw = _draw_us / 1000.0, vmem = vmem - _vmem, scene = where, notes = recent})
			if OS.has_feature("web"):
				JavaScriptBridge.eval("window.__hitches = %s;" % JSON.stringify(_all), true)
	_vmem = vmem
	_last = now


func _dump_vram(sname: String) -> void:
	# (the engine's own texture list isn't exposed: every texture the scene's nodes and materials point at)
	var seen := {}
	var stack: Array[Node] = [get_tree().root]  # (reused for the geometry below)
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children(true))
		_vram_who = str(n.get_path())
		for prop: Dictionary in n.get_property_list():
			_vram_take(n.get(prop.name), seen, 0)
	var in_scene := seen.size()
	# (and every script's static caches: sheets kept loaded for later)
	var cached := {}
	for cls: Dictionary in ProjectSettings.get_global_class_list():
		var sc := load(str(cls.path)) as Script
		if sc == null:
			continue
		for prop: Dictionary in sc.get_script_property_list():
			var before := seen.size()
			_vram_take(sc.get(prop.name), seen, 0)
			if seen.size() > before:
				cached["%s.%s" % [cls["class"], prop.name]] = seen.size() - before
	print("VRAM: %d textures in the scene, more held by: %s" % [in_scene, str(cached)])
	var list: Array = seen.values()
	list.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var total := 0
	for t: Array in list:
		total += int(t[0])
	print("VRAM in %s: %d textures, %.1f MB (all video memory %.1f MB)" % [sname, list.size(), total / 1048576.0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	for t: Array in list.slice(0, 45):
		print("VRAM %7.1f MB  %s" % [int(t[0]) / 1048576.0, str(t[1])])
	print("VRAM textures %.1f MB, buffers %.1f MB" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])
	# the geometry: vertices per kind of node (meshes counted once each), multimesh instances
	var meshes := {}
	var by := {}
	stack = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children(true))
		var mesh: Mesh = null
		var mult := 1
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			mult = mm.instance_count
			var mk := mm.get_rid().get_id()
			if not meshes.has(mk):
				meshes[mk] = true
				var key := "multimesh " + str(n.name).rstrip("0123456789")
				by[key] = int(by.get(key, 0)) + mm.instance_count * 64
		if mesh == null or meshes.has(mesh.get_rid().get_id()):
			continue
		meshes[mesh.get_rid().get_id()] = true
		var verts := 0
		for k in mesh.get_surface_count():
			verts += mesh.surface_get_array_len(k) if mesh is ArrayMesh else 0
		var key2 := "%s %s" % [n.get_class(), str(n.name).rstrip("0123456789")]
		by[key2] = int(by.get(key2, 0)) + verts * 40
	var rows: Array = []
	for k: String in by:
		rows.append([by[k], k])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	for r: Array in rows.slice(0, 25):
		print("VRAM ~%6.1f MB  %s" % [int(r[0]) / 1048576.0, str(r[1])])


var _vram_who := ""


func _vram_take(v: Variant, seen: Dictionary, depth: int) -> void:
	if depth > 3 or not (v is Object) or v == null:
		if v is Array and depth <= 3:
			for e: Variant in v:
				_vram_take(e, seen, depth + 1)
		elif v is Dictionary and depth <= 3:
			for e: Variant in (v as Dictionary).values():
				_vram_take(e, seen, depth + 1)
		return
	if v is AtlasTexture:
		_vram_take((v as AtlasTexture).atlas, seen, depth + 1)
	elif v is Texture2D:
		var t := v as Texture2D
		var key := t.get_rid().get_id()
		if not seen.has(key) and t.get_width() > 0:
			seen[key] = [t.get_width() * t.get_height() * 4, "%dx%d %s  (%s)" % [t.get_width(), t.get_height(), t.resource_path,
				_vram_who.right(70)]]
	elif v is ShaderMaterial:
		var sm := v as ShaderMaterial
		if sm.shader != null:
			for u: Dictionary in sm.shader.get_shader_uniform_list():
				_vram_take(sm.get_shader_parameter(u.name), seen, depth + 1)
	elif v is BaseMaterial3D:
		_vram_take((v as BaseMaterial3D).albedo_texture, seen, depth + 1)
	elif v is SpriteFrames:
		var sf := v as SpriteFrames
		for a in sf.get_animation_names():
			if sf.get_frame_count(a) > 0:
				_vram_take(sf.get_frame_texture(a, 0), seen, depth + 1)
	elif v is Mesh:
		var m := v as Mesh
		for k in m.get_surface_count():
			_vram_take(m.surface_get_material(k), seen, depth + 1)
	elif v is Theme or v is StyleBoxTexture:
		if v is StyleBoxTexture:
			_vram_take((v as StyleBoxTexture).texture, seen, depth + 1)
