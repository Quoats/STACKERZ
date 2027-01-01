class_name ShaderWarm

## Draws everything a scene can show once, behind the loading screen, so it doesn't stutter later.
## (In place, from above: a copy elsewhere would be lit differently, and the browser builds a shader per
## lighting too - copies alone, tried first, left the stutters as they were.)
##
## A browser (WebGL) builds a shader the first time something that uses it is drawn, and the game freezes
## while it does: on a phone, a third of a second for each new kind of thing walking into view (an enemy's
## model, a chest, a mushroom, an effect). Measured with HitchLog: the island's stutters were those, not
## files being read (Preload reads those ahead already). So while the loading screen is still up, one copy
## of each different-looking thing in the new scene - hidden ones too (a far enemy's model, swapped for its
## billboard) - and of the effects that can spawn in it is put just in front of the camera for a few frames,
## each shader built then, and taken away before the screen lifts.

const MAX_COPIES := 900   # (one per different look: a big island has a few hundred)
## A few looks per frame, not all at once: every new shader in one frame froze a browser long enough (many seconds
## on a big island) for Chrome to ask "Page unresponsive - wait?". How many goes by how long the last frame took:
## a browser that has never built them takes over a second for some single shaders (measured: 170 of them, 36 s,
## on a fresh profile), and a look can need a few - so one look a frame then, each frame about a second, the page
## answering all along. Once they come from the browser's cache, frames are quick again and it doubles up to
## MOST a frame. Not many more: an island whose looks the title had mostly built ramped up to 32 and then met a
## batch of new ones - one 55-second frame. Four at most keeps the worst frame to a few looks' worth.
const LOOKS_PER_FRAME := 1
const MOST := 4
const SLOW_MS := 120   # a frame slower than this: back to one look


static var active := false   # warming now: every 3D model is shown, near or far (Styles.model_far)


## Starts warming `scene`: a camera over the whole of it for a few frames, every model shown (not swapped for
## its sprite far away), the sun's shadows reaching all of it, and copies of what's hidden and of the effects
## that can spawn. Returns the node holding it all (ShaderWarm.finish puts things back); null if there's
## nothing to warm (no 3D camera, or not a browser).
static func build(scene: Node) -> Node3D:
	if scene == null or not wanted():
		return null
	var cam := scene.get_viewport().get_camera_3d()
	if cam == null or not cam.is_inside_tree():
		if HitchLog.on:
			print("WARM %s: no 3D camera" % scene.name)
		return null
	var things := scene.find_children("*", "GeometryInstance3D", true, false)
	var box := AABB()
	var first := true
	for c in things:
		var g := c as GeometryInstance3D
		var r := g.global_transform * g.get_aabb()
		if r.size.length() > 500.0:
			continue  # (a sky, a sea plane: not what the camera has to take in)
		box = r if first else box.merge(r)
		first = false
	var holder := Node3D.new()
	holder.name = "ShaderWarm"
	scene.add_child(holder)
	holder.set_meta(&"cam", cam)
	var light := phone()
	holder.set_meta(&"started", Time.get_ticks_msec())
	var over := Camera3D.new()  # (over the middle, looking down, everything in view)
	holder.add_child(over)
	over.cull_mask = cam.cull_mask
	over.environment = cam.environment
	var lights := {}
	if light:  # (a phone: just what the player's camera sees, as it sees it - see phone())
		over.fov = cam.fov
		over.near = cam.near
		over.far = cam.far
		over.global_transform = cam.global_transform
	else:
		over.fov = 70.0
		var reach := maxf(box.size.x, box.size.z) * 0.5 + 4.0
		over.far = reach * 6.0 + box.size.y + 100.0
		over.global_position = box.get_center() + Vector3(0.0, reach / tan(deg_to_rad(over.fov * 0.5)) + box.size.y, reach * 0.3)
		over.look_at(box.get_center())
		for c in scene.find_children("*", "DirectionalLight3D", true, false):
			var d := c as DirectionalLight3D
			lights[d] = d.directional_shadow_max_distance
			d.directional_shadow_max_distance = over.far
		active = true
	over.current = true
	holder.set_meta(&"lights", lights)
	var layer := 1
	for bit in 20:  # (a layer the camera draws)
		if cam.cull_mask & (1 << bit):
			layer = 1 << bit
			break
	# the scene's own things, hidden and shown again a few looks a frame (step); copies the same, after them
	var batches := _hide_by_look(things, cam.cull_mask)
	var seen := {}
	var n := 0
	var copies: Array = []
	for c in things:  # what's hidden (a menu's 3D bits, a popup) - shown things draw where they are
		if n >= MAX_COPIES:
			break
		var g := c as GeometryInstance3D
		if g == null or g.is_visible_in_tree() and g.layers & cam.cull_mask:
			continue
		var key := _key(g)
		if key.is_empty() or seen.has(key.hash()):
			continue
		seen[key.hash()] = true
		var copy := bare_copy(g)
		if copy == null:
			continue
		_place(copy, n, over, layer)
		over.add_child(copy)
		copy.visible = false
		copies.append(copy)
		n += 1
	var fx_from := over.get_child_count()
	n = _effects(over, n, over, layer)
	for i in range(fx_from, over.get_child_count()):
		var fx := over.get_child(i) as Node3D
		fx.visible = false
		copies.append(fx)
	for i in range(0, copies.size(), LOOKS_PER_FRAME):
		batches.append(copies.slice(i, i + LOOKS_PER_FRAME))
	holder.set_meta(&"batches", batches)
	if HitchLog.on:
		print("WARM %s: %d things, %d copies, view %s" % [scene.name, things.size(), n, str(box.size)])
	return holder


## The next few looks come into view (their shaders built this frame). True once everything has.
static func step(holder: Node3D) -> bool:
	if holder == null or not is_instance_valid(holder):
		return true
	var batches: Array = holder.get_meta(&"batches", [])
	if phone() and Time.get_ticks_msec() - int(holder.get_meta(&"started", 0)) > phone_ms() and not batches.is_empty():
		var tail := Tail.new()  # (the rest come into view while playing, a few a frame, not all at once)
		tail.name = "ShaderTail"
		for batch: Array in batches:
			if batch.size() == 1 and is_instance_valid(batch[0]) and (batch[0] as Node).get_parent() is Camera3D:
				var copy := batch[0] as Node  # (a copy of something hidden, in front of the loading screen's camera)
				copy.get_parent().remove_child(copy)
				tail.looks.append(copy)
			else:
				tail.batches.append(batch)
		holder.get_parent().add_child(tail)
		batches.clear()
	return reveal(batches)


## A phone's warming stops after this long, the rest of the scene coming into view a few looks a frame during play:
## a long loading screen of it (minutes, on an iPhone: Safari builds shaders slowly) was worse than a few stutters.
## (6 seconds till the never-drawn ones were left out - tools/web_lean.js: this gets as far as those did.)
const PHONE_MS := 4500


## ...and with an island's film about to cover the first seconds (ArrivalMovie), it's all left for behind that. Not
## online: there everyone's game waits on a phone that's busy.
static func phone_ms() -> int:
	return 0 if Net.lockstep == null and ArrivalMovie.ready_for(Session.map_path) else PHONE_MS


## A phone warms lighter: only what the player's camera sees, as it sees it (far things as their sprites), with
## the sun's shadows as they are. Drawing the whole island from above, every model shown and shadows over all of
## it, for hundreds of frames, was what an iPhone 13 lost its graphics over ("WebGL context lost", 2026-12-10).
static func phone() -> bool:
	return Session.phone_web() or Session.lite_web()


## The scene's things still to show after a phone's warming stopped (ShaderWarm.step): a few looks a frame.
## Then the looks that aren't in view: on a phone those were built as you walked up to each - a freeze every few steps
## across an island (4 seconds of them in a walk round World 1 on a fast PC, far more on a phone). One of each is drawn
## for a frame or two where nobody sees it: tiny, in front of the camera but under the ground.
class Tail extends Node:
	var batches: Array = []
	var looks: Array = []      # what's still to be drawn out of sight: a thing of the scene's, or a copy (ours)
	var _up: Array = []        # [copy, frames left], drawn now
	var _wait := 0

	func _process(_delta: float) -> void:
		for i in range(_up.size() - 1, -1, -1):
			_up[i][1] -= 1
			if int(_up[i][1]) <= 0:
				(_up[i][0] as Node).queue_free()
				_up.remove_at(i)
		if not batches.is_empty():
			var cam := get_viewport().get_camera_3d()
			for batch: Array in batches.slice(0, MOST):  # (out of view: drawn below too)
				if not batch.is_empty() and cam != null and not batch.any(func(g: Variant) -> bool: return ShaderWarm.in_view(g, cam)):
					looks.append(batch[0])
			ShaderWarm.reveal(batches)
			return
		var now := Time.get_ticks_msec()
		var slow: bool = now - ShaderWarm._last_ms > SLOW_MS
		ShaderWarm._last_ms = now
		_wait -= 1
		if _wait > 0:
			return
		if slow and not ArrivalMovie.on() and not Loading.busy():
			_wait = REST  # (playing: a breath between two slow ones)
		ShaderWarm._pace = 1 if slow else mini(ShaderWarm._pace * 2, MOST)
		for i in mini(ShaderWarm._pace, looks.size()):
			_draw_hidden(looks.pop_front())
		if looks.is_empty() and _up.is_empty():
			queue_free()

	func _draw_hidden(g: Variant) -> void:
		var cam := get_viewport().get_camera_3d()
		if not is_instance_valid(g) or cam == null:
			return
		var copy := g as GeometryInstance3D
		if copy.is_inside_tree():
			copy = ShaderWarm.bare_copy(copy)
			if copy == null:
				return
		if ShaderWarm.over_all(copy):  # (drawn over everything: it would show)
			if not ArrivalMovie.on():
				copy.free()
				return
		add_child(copy)
		var box := copy.get_aabb()
		var k := 0.04 / maxf(box.size.length(), 0.04)
		copy.top_level = true
		copy.visible = true
		copy.layers = _layer(cam)
		copy.visibility_range_begin = 0.0
		copy.visibility_range_end = 0.0
		copy.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), _spot(cam) - box.get_center() * k)
		_up.append([copy, 2])

	## Under the ground the camera looks at: well inside its view, and behind the land.
	func _spot(cam: Camera3D) -> Vector3:
		var scene := get_tree().current_scene
		var who: Variant = scene.get("players") if scene != null else null
		var fwd := -cam.global_basis.z
		if who is Array and not (who as Array).is_empty() and (who as Array)[0] is Node3D:
			var at: Vector3 = ((who as Array)[0] as Node3D).global_position
			if cam.is_position_in_frustum(at):
				return at + fwd * 4.0  # (past them, on into the land)
		return cam.global_position + fwd * minf(cam.far * 0.5, 40.0)

	func _layer(cam: Camera3D) -> int:
		for bit in 20:
			if cam.cull_mask & (1 << bit):
				return 1 << bit
		return 1

	func _exit_tree() -> void:
		for g: Variant in looks:
			if is_instance_valid(g) and not (g as Node).is_inside_tree() and (g as Node).get_parent() == null:
				(g as Node).free()
		looks.clear()


const REST := 20  # frames


static func in_view(g: Variant, cam: Camera3D) -> bool:
	if not is_instance_valid(g) or not (g as Node3D).is_inside_tree():
		return false
	var n := g as GeometryInstance3D
	return cam.is_position_in_frustum(n.global_transform * n.get_aabb().get_center())


## Just how it looks: no scripts, signals, groups or children.
static func bare_copy(g: GeometryInstance3D) -> GeometryInstance3D:
	var copy := g.duplicate(0) as GeometryInstance3D
	if copy != null:
		for kid in copy.get_children():
			copy.remove_child(kid)
			kid.free()
	return copy


static func over_all(g: GeometryInstance3D) -> bool:
	if g is SpriteBase3D:
		return (g as SpriteBase3D).no_depth_test or (g as SpriteBase3D).fixed_size
	if g is Label3D:
		return (g as Label3D).no_depth_test or (g as Label3D).fixed_size
	return g.material_override is BaseMaterial3D and (g.material_override as BaseMaterial3D).no_depth_test


## Something already on screen that isn't behind a loading screen (the title's islands): hidden, to come back a few
## looks a frame (ShaderWarm.reveal, once a frame), so their first frame doesn't build every shader at once - the
## title's first frame took 46 seconds in a browser that had never drawn it, and Chrome asked "wait?". Returns the
## batches ([] off a browser: nothing hidden).
static func stage(root: Node, cull_mask := 0xFFFFF) -> Array:
	if root == null or not wanted():
		return []
	return _hide_by_look(root.find_children("*", "GeometryInstance3D", true, false), cull_mask)


## The next batch from stage back in view. True once all are.
static func reveal(batches: Array) -> bool:
	if batches.is_empty():
		return true
	var now := Time.get_ticks_msec()
	_pace = 1 if now - _last_ms > SLOW_MS else mini(_pace * 2, MOST)
	_last_ms = now
	for i in mini(_pace, batches.size()):
		var batch: Array = batches.pop_front()
		if HitchLog.on:
			var names := {}
			for g: Variant in batch:
				if is_instance_valid(g):
					names["%s/%s" % [(g as Node).get_parent().name, (g as Node).name]] = true
			HitchLog.note("shown " + " ".join(names.keys().slice(0, 4)))
		for g: Variant in batch:
			if is_instance_valid(g):
				(g as Node3D).visible = true
	return batches.is_empty()


static var _pace := 1      # looks this frame (reveal)
static var _last_ms := 0


## The shown ones of `things` hidden, in batches of LOOKS_PER_FRAME different looks (everything with the same look
## in the same batch).
static func _hide_by_look(things: Array, cull_mask: int) -> Array:
	var looks := {}   # look -> [things]
	var order: Array = []
	for c in things:
		var g := c as GeometryInstance3D
		if g == null or not g.visible or not g.is_visible_in_tree() or not (g.layers & cull_mask):
			continue
		var key := _key(g)
		var kh: int = key.hash() if not key.is_empty() else 0
		if not looks.has(kh):
			looks[kh] = []
			order.append(kh)
		(looks[kh] as Array).append(g)
		g.visible = false
	var batches: Array = []
	for i in range(0, order.size(), LOOKS_PER_FRAME):
		var batch: Array = []
		for kh: int in order.slice(i, i + LOOKS_PER_FRAME):
			batch.append_array(looks[kh])
		batches.append(batch)
	return batches


## Back as it was: the game's own camera, the sun's shadows, models swapped for sprites far away again.
static func finish(holder: Node3D) -> void:
	active = false
	if holder == null or not is_instance_valid(holder):
		return
	var cam: Variant = holder.get_meta(&"cam", null)
	if cam is Camera3D and is_instance_valid(cam) and (cam as Camera3D).is_inside_tree():
		(cam as Camera3D).current = true
	while not step(holder):  # (anything not yet shown again: shown now)
		pass
	var lights: Dictionary = holder.get_meta(&"lights", {})
	for d: Variant in lights:
		if is_instance_valid(d):
			(d as DirectionalLight3D).directional_shadow_max_distance = float(lights[d])
	holder.queue_free()


## On a browser only (the PC's driver keeps built shaders between runs; tests draw nothing).
## A 2D level has no 3D camera to warm (build): its effects' two shaders are drawn once over it, behind the loading
## screen, in its own layer (so lit as they will be). Without this its first sparkle froze a browser for 300 ms.
static func flat(world: World) -> void:
	if not wanted() or world.section != null or not is_instance_valid(Vfx.layer_2d):
		return
	var ids: Array = (Vfx.data().get("effects", {}) as Dictionary).keys()
	if ids.is_empty():
		return
	for glow: bool in [false, true]:
		var s := Sprite2D.new()
		s.texture = load(Vfx.sheet_path(Vfx.info(str(ids[0]))))
		s.region_enabled = true
		s.region_rect = Rect2(0, 0, 16, 16)
		s.material = Vfx.sheet_material("", glow, -1, Vfx.View.CANVAS)
		Vfx.layer_2d.add_child(s)
		s.global_position = world.camera.global_position
		s.get_tree().create_timer(0.5, true, false, true).timeout.connect(s.queue_free)


static func wanted() -> bool:
	if not OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return false
	if _off < 0:  # (`?nowarm` on the address: without it, to measure the difference)
		var v: Variant = JavaScriptBridge.eval("location.search.indexOf('nowarm') >= 0 ? 1 : 0", true)
		_off = 1 if v != null and int(v) == 1 else 0
	return _off == 0


static var _off := -1


## What decides the shader a thing is drawn with (its kind, materials, how it's lit and blended); [] to skip it.
static func _key(g: GeometryInstance3D) -> Array:
	var key: Array = [g.get_class(), g.cast_shadow, g.transparency > 0.0, _mat(g.material_override), _mat(g.material_overlay)]
	if g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh == null:
			return []
		for s in mi.mesh.get_surface_count():
			if mi.mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_BONES:
				return []  # (skinned: the players' rigs, warmed on the title screen with their skeleton)
			key.append(_mat(mi.get_active_material(s)))
			key.append(mi.mesh.surface_get_format(s) & (Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_TEX_UV2))
	elif g is MultiMeshInstance3D:
		var mm := (g as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null:
			return []
		key.append(mm.use_colors)
		key.append(mm.use_custom_data)
		for s in mm.mesh.get_surface_count():
			key.append(_mat(mm.mesh.surface_get_material(s)))
	elif g is SpriteBase3D:
		var sp := g as SpriteBase3D
		key.append_array([sp.billboard, sp.transparent, sp.shaded, sp.double_sided, sp.alpha_cut, sp.texture_filter, sp.no_depth_test, sp.fixed_size])
	elif g is Label3D:
		var l := g as Label3D
		key.append_array([l.billboard, l.shaded, l.double_sided, l.alpha_cut, l.no_depth_test, l.fixed_size, l.outline_size > 0])
	else:
		return []  # (particles, decals...: drawn as they come)
	return key


## A material by its shader: two of the same shader with other colours draw with the one shader.
static func _mat(m: Material) -> Variant:
	if m == null:
		return 0
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		return ["s", sm.shader.get_instance_id() if sm.shader != null else 0, _mat(sm.next_pass)]
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return ["b", b.transparency, b.shading_mode, b.vertex_color_use_as_albedo, b.albedo_texture != null, b.emission_enabled,
			b.billboard_mode, b.cull_mode, b.depth_draw_mode, b.no_depth_test, b.normal_enabled, b.texture_filter,
			b.metallic_texture != null, b.roughness_texture != null, b.rim_enabled, b.use_point_size, _mat(b.next_pass)]
	return m.get_instance_id()


## Copy `i` in a little grid a few steps in front of the camera, small, shown, on a layer the camera draws.
static func _place(copy: GeometryInstance3D, i: int, cam: Camera3D, layer: int) -> void:
	copy.visible = true
	copy.layers = layer
	copy.visibility_range_begin = 0.0
	copy.visibility_range_end = 0.0
	var size := 1.0
	var box := copy.get_aabb()
	if box.size.length() > 0.001:
		size = box.size.length()
	var d := maxf(cam.near * 4.0, 2.0)
	var col := i % 30
	var row := i / 30
	copy.transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.08 / size)), Vector3((col - 15) * 0.09, (row - 15) * 0.09, -d) - box.get_center() * (0.08 / size))


## The effects that can turn up in a 3D scene (a puff, a sparkle, a trail's bit): their two shaders.
static func _effects(holder: Node3D, n: int, cam: Camera3D, layer: int) -> int:
	var ids: Array = (Vfx.data().get("effects", {}) as Dictionary).keys()
	if ids.is_empty():
		return n
	for view in [Vfx.View.BILLBOARD, Vfx.View.FLAT]:
		for glow in [false, true]:
			var s := Sprite3D.new()
			var e := Vfx.info(str(ids[0]))
			s.texture = load(Vfx.sheet_path(e))
			s.region_enabled = true
			s.region_rect = Rect2(0, 0, 16, 16)
			s.material_override = Vfx.sheet_material(Vfx.sheet_path(e), glow, -1, view)
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_place(s, n, cam, layer)
			holder.add_child(s)
			n += 1
	var ball := MeshInstance3D.new()  # (the bubble a player floats in when knocked out: its own shader)
	ball.mesh = SphereMesh.new()
	ball.material_override = MapWeapons._bubble_material()
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place(ball, n, cam, layer)
	holder.add_child(ball)
	n += 1
	# a sprite that turns up later (a thrown rock, a pickup popping out) is drawn with one of these settings
	var tex := Hud.heart()
	for bb in [BaseMaterial3D.BILLBOARD_DISABLED, BaseMaterial3D.BILLBOARD_ENABLED, BaseMaterial3D.BILLBOARD_FIXED_Y]:
		for shaded in [false, true]:
			for cut in [SpriteBase3D.ALPHA_CUT_DISABLED, SpriteBase3D.ALPHA_CUT_DISCARD, SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS]:
				var sp := Sprite3D.new()
				sp.texture = tex
				sp.billboard = bb
				sp.shaded = shaded
				sp.alpha_cut = cut
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				_place(sp, n, cam, layer)
				holder.add_child(sp)
				n += 1
	return n
