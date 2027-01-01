extends Node

## Renders screenshots to PNG (needs a real window, not --headless).
## Run: godot --path . res://tests/capture.tscn -- <output dir> [what...]
## what: editor, world_editor, title, showcase, zoo[:theme], toasts, hud, passing, map:<maps/file>, stage:<level path>:<x cell>,
##       lineup:<theme>:<types>, ride:<theme>, looks, map_looks, look_editor, rig_perf,
##       vfx, map_vfx, chests, map_chest  (default: editor)

## Never the middle (main) monitor, where this machine's player is: the rightmost screen (the one the Claude window is
## on). Start it there from the command line too (--windowed --position 1940,-600 --resolution 1040x1800), or its
## window shows on the main screen for a moment before this runs.
func _off_main_screen() -> void:
	var main := DisplayServer.get_primary_screen()
	var pick := -1
	for i in DisplayServer.get_screen_count():
		if i != main and (pick < 0 or DisplayServer.screen_get_position(i).x > DisplayServer.screen_get_position(pick).x):
			pick = i
	if pick < 0:
		return
	var room := DisplayServer.screen_get_usable_rect(pick)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(pick)
	DisplayServer.window_set_size(room.size - Vector2i(40, 80))  # (inside that screen: none of it over the main one)
	DisplayServer.window_set_position(room.position + Vector2i(20, 40))


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://"
	var what: Array = args.slice(1) if args.size() > 1 else ["editor"]
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.skip_intros = true
	if not OS.get_cmdline_args().has("--windowed"): _off_main_screen()
	Session.settings["lighting"] = not args.has("nolights")
	Session.settings["art_style"] = "pixel" if args.has("pixelart") else ("3d" if args.has("art3d") else "ink")  # the light fallback sheets
	if args.has("zoom30"):  # (the camera zoom setting at 30%, as on a phone)
		Session.settings["cam_zoom"] = 0.3
	if args.has("powers"):  # (everyone carrying something: the power-ups' looks, held and worn)
		Session.map_powers = {0: ["wings", "blaster"], 1: ["ankh", "bubbles"], 2: ["jump", "hammer"], 3: ["parrot", "fire_flower"],
			4: ["jetpack", "bow"], 5: ["moon_boots", "cutlass"]}
	for q in ["medium", "low"]:  # (q_medium / q_low: Graphics' Quality - every part ink, or every part pixel)
		if args.has("q_" + q):
			Session.persist = false
			Session.set_setting("quality", q)
	what = what.filter(func(w: String) -> bool: return w != "nolights" and w != "pixelart" and w != "art3d" and w != "zoom30" and w != "powers" and not w.begins_with("q_"))
	await get_tree().process_frame
	for w: String in what:
		if w == "creator":  # the creation tool: its level tab, the Island tab, and back (nothing of the other showing)
			Creator.start = "level"
			var c = load(Creator.SCENE).instantiate()
			get_tree().root.add_child(c)
			for i in 20:
				await get_tree().process_frame
			c.shown()._open_path("res://levels/w1_2.json")
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/creator_level.png")
			c.shown()._pick_tab("island")
			for i in 40:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/creator_island.png")
			c.shown()._pick_tab("2d")
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/creator_back.png")
			c.queue_free()
			await get_tree().process_frame
		elif w == "editor":
			var ed = load("res://scenes/editor.tscn").instantiate()
			get_tree().root.add_child(ed)
			for i in 10:
				await get_tree().process_frame
			ed.selected = 0 if ed.level.entity_defs.size() > 0 else -1
			ed._refresh_previews()
			ed._show_inspector()
			ed._set_tool("e:walker")
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor.png")
			# the Level panel, link lines and an area selection, on a busy level
			ed._open_path("res://levels/w3_2.json")
			ed.selected = -1
			ed._show_inspector()
			ed.cam.position = Vector2(60 * 64, 8 * 64)
			ed.cam.zoom = Vector2(0.45, 0.45)
			ed._set_tool("#")
			ed._set_mode("area")
			ed._snapshot()  # some history, so Undo is lit
			ed.area = Rect2i(64, 6, 8, 6)
			ed._show_inspector()
			ed.hover = Vector2i(70, 9)
			ed.overlay.queue_redraw()
			for i in 15:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_level.png")
			ed.queue_free()
			await get_tree().process_frame
		elif w == "stack_tags":
			# a lone player's "P2" beside a three-high stack's "P1 + P3 + P4", in the metal colours
			Session.levels_override.assign(["res://levels/w8_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			for i in 4:
				Session.roster.append({slot = i, device = 100 + i, color = [13, 18, 19, 20][i]})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var at := world.players[0].position
			world.players[1].place(at + Vector2(-110, 0), false)
			Stacking.attach(world.players[2], world.players[0], 0.0)
			Stacking.attach(world.players[3], world.players[2], 0.0)
			world.camera.track(world.players, 0.0, true)
			for i in 40:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/stack_tags.png")
			Session.levels_override.clear()
			world.queue_free()
			await get_tree().process_frame
		elif w == "vfx" or w == "map_vfx":
			# every effect at once in a grid, part way through, then the player ones in four looks
			Session.roster.clear()
			for i in 4:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 2, 13, 9][i]})
			var ids: Array = Vfx.data().effects.keys()
			var node: Node
			if w == "vfx":
				Session.levels_override.assign(["res://levels/w1_1.json"])
				Session.level_index = 0
				node = load("res://scenes/world.tscn").instantiate()
				node.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			else:
				Session.map_path = "res://maps/world_1.json"
				node = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(node)
			for i in 40:
				await get_tree().physics_frame
			for round in 2:
				var origin: Variant
				if w == "vfx":
					node.camera.set_process(false)
					node.camera.set_physics_process(false)
					node.camera.zoom = Vector2.ONE * 0.9
					origin = node.camera.get_screen_center_position() + Vector2(-900, -420)
				else:
					origin = node.players[0].global_position + Vector3(-6, 0, -3)
				var k := 0
				var shown: Array = ids if round == 0 else ["dust_jump", "air_ring", "dust_land", "side_spray", "star_poof", "ground_burst", "warp", "puff", "burst_ring", "dust_run", "ground_ring", "sparkle"]
				for id: String in shown:
					var looks: Array = [-1] if round == 0 else [0, 2, 13, 9]
					for look: int in looks:
						var c := k % 12
						var r := k / 12
						if w == "vfx":
							Vfx.spawn(id, origin + Vector2(c * 150 + 75, r * 150 + 100), look, {})
						else:
							Vfx.spawn(id, origin + Vector3(c * 1.0, 0.8, r * 1.3), look, {})
						k += 1
				for i in 7:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/%s_%d.png" % [w, round])
				for i in 90:
					await get_tree().process_frame
			Session.levels_override.clear()
			node.queue_free()
			await get_tree().process_frame
		elif w == "chests":
			# the four tiers and a world's own chest, then two of them opening
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var at := world.players[0].position + Vector2(90, Tuning.FEET_Y)
			var made: Array[Entity] = []
			for i in 5:
				made.append(world.spawn("chest", at + Vector2(i * 90, 0), {"tier": ["wood", "iron", "gold", "crystal", "auto"][i]}))
			world.camera.set_process(false)
			world.camera.set_physics_process(false)
			world.camera.zoom = Vector2.ONE * 2.2
			world.camera.position = at + Vector2(180, -60)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chests.png")
			made[2].hit("spin", made[2].position.x)
			made[3].hit("spin", made[3].position.x)
			for i in 12:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chests_open.png")
			Session.levels_override.clear()
			world.queue_free()
			await get_tree().process_frame
		elif w == "level3d":
			# a level played wholly in 3D (levels/clover_climb_3d.json): straight into its course
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.roster.append({slot = 1, device = 101, color = 3})
			Session.play_path = "res://levels/clover_climb_3d.json"
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, t: int) -> Vector3: return Vector3(0, -1 if t > 200 and t < 330 else 0, 0)
			get_tree().root.add_child(world)
			for i in 200:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/level3d.png")
			for i in 130:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/level3d_up.png")
			print("level3d problems: ", MapCheck.run(MapData.from_dict(Level.load_file(Session.play_path).sections.main)).map(func(q: Dictionary) -> String: return str(q.get("text", q))))
			Session.play_path = ""
			world.queue_free()
			await get_tree().process_frame
		elif w == "memorial":
			# the memorial garden on World 1's south shore: a player standing by the stone
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 200:
				await get_tree().physics_frame
			m.players[0].global_position = m.map.cell_top(Vector2i(6, 15)) + Vector3(0.6, 1.0, 0)
			for i in 120:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/memorial.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "portrait3d":
			# the 3D HUD's player portraits (IconStudio): plain, in a costume, with a hat
			var keys := [IconStudio.player_key(0, "", -1), IconStudio.player_key(3, "ninja", 2), IconStudio.player_key(1, "", 5, false)]
			for k: String in keys:
				IconStudio.icon(k)
			for i in 120:
				await get_tree().process_frame
			var n := 0
			for k: String in keys:
				var t := IconStudio.icon(k)
				print("portrait3d %s: %s" % [k, str(t.get_size()) if t != null else "none"])
				if t != null:
					t.get_image().save_png(out + "/portrait3d_%d.png" % n)
				n += 1
		elif w == "chicken3d":
			# King Clucksworth's arena (levels/chicken_3d.json): from high above, then in it with him
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.roster.append({slot = 1, device = 101, color = 3})
			Session.play_path = "res://levels/chicken_3d.json"
			var cw: World = load("res://scenes/world.tscn").instantiate()
			cw.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(cw)
			await _until(func() -> bool: return cw.section != null, 300)
			for i in 60:
				await get_tree().physics_frame
			var cm = cw.section
			var over := Camera3D.new()
			cm.add_child(over)
			over.fov = 50.0
			var mid: Vector3 = cm.map.cell_top(Vector2i(17, 24))
			over.global_position = mid + Vector3(0, 26.0, 20.0)
			over.look_at(mid)
			over.make_current()
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chicken3d_over.png")
			over.global_position = mid + Vector3(-14.0, 9.0, 18.0)
			over.look_at(mid + Vector3(0, 0, -4))
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chicken3d_side.png")
			over.queue_free()
			cm.camera.make_current()
			for q in cm.players:
				q.global_position = cm.map.cell_top(Vector2i(16 + q.slot * 2, 30)) + Vector3(0, 1.0, 0)
			for i in 200:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/chicken3d_fight.png")
			print("chicken3d problems: ", MapCheck.run(MapData.from_dict(Level.load_file(Session.play_path).sections.main)).map(func(q: Dictionary) -> String: return str(q.get("text", q))))
			Session.play_path = ""
			cw.queue_free()
			await get_tree().process_frame
		elif w == "portals":
			# World 1-1's ring portal: walked into with Up (the spin in), its 3D section's way-in portal (the
			# spin out), and its exit portal drawing everyone back in
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.roster.append({slot = 1, device = 101, color = 3})
			Session.play_path = "res://levels/w1_1.json"
			var pw: World = load("res://scenes/world.tscn").instantiate()
			var up_at := [999999]
			pw.input_provider = func(_slot: int, t: int) -> Vector3: return Vector3(0, -1 if t >= up_at[0] else 0, 0)
			get_tree().root.add_child(pw)
			for i in 90:
				await get_tree().physics_frame
			var ring := pw.find_portal("coop")
			for q in pw.players:
				q.place(ring.mouth() + Vector2(q.slot * 20.0 - 10.0, -Tuning.FEET_Y - 4.0), false)
			for i in 40:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal2d.png")
			up_at[0] = pw.tick_count + 1
			for i in 16:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal2d_in.png")
			await _until(func() -> bool: return pw.section != null, 400)
			for i in 14:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal3d_arrive.png")
			for i in 120:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal3d_start.png")
			var sm = pw.section
			var exit_n: Dictionary = {}
			for n: Dictionary in sm.map.nodes:
				if str(n.get("type", "")) == "pipe":
					exit_n = n
			var top: Vector3 = sm.map.cell_top(sm.map.node_cell(exit_n))
			for q in sm.players:
				var yaw: float = 0.0 if is_nan(sm.course_yaw) else sm.course_yaw
				q.global_position = top + Vector3(sin(yaw), 0, cos(yaw)) * 1.4 + Vector3(q.slot * 1.0 - 0.5, 1.0, 0)
			for i in 60:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal3d_exit.png")
			sm.leave_by_portal(exit_n)
			for i in 36:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal3d_pull.png")
			await _until(func() -> bool: return pw.section == null, 200)
			for i in 20:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/portal2d_out.png")
			Session.play_path = ""
			pw.queue_free()
			await get_tree().process_frame
		elif w == "lasso3d":
			# a lasso thrown on an island: the rope out at full reach, from the side
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var lm = load("res://scenes/map.tscn").instantiate()
			lm.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(lm)
			for i in 120:
				await get_tree().physics_frame
			var lp: MapPlayer = lm.players[0]
			lp.face_dir = Vector3(1, 0, 0)
			lp.powers.assign(["lasso"])
			var lc := Camera3D.new()
			lm.add_child(lc)
			lc.make_current()
			lc.global_position = lp.global_position + Vector3(3.0, 2.2, 6.5)
			lc.look_at(lp.global_position + Vector3(3.0, 0.4, 0))
			lm.weapons.fire(lp)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lasso3d.png")
			lm.queue_free()
			await get_tree().process_frame
		elif w.begins_with("crown3d"):
			# an island's crown with 3D items on (crown3d:<map>), close up
			var cmap := w.get_slice(":", 1) if w.contains(":") else "world_1"
			Session.settings["models"] = "3d"
			Session.map_path = "res://maps/%s.json" % cmap
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var cm = load("res://scenes/map.tscn").instantiate()
			cm.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(cm)
			for i in 120:
				await get_tree().physics_frame
			for e: Dictionary in cm.map.entities:
				if e.get("type", "") == "secret_hat":
					var at: Vector3 = cm.map.cell_top(cm.map.node_cell(e))
					var cc := Camera3D.new()
					cm.add_child(cc)
					cc.make_current()
					cc.global_position = at + Vector3(0, 1.8, 3.2)
					cc.look_at(at + Vector3(0, 0.7, 0))
			for i in 40:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/crown3d_%s.png" % cmap)
			cm.queue_free()
			await get_tree().process_frame
		elif w.begins_with("play3d:"):
			# a level that opens in 3D (a party game's 3D version, a 3D level): play3d:<level path>[:race]
			var parts := w.split(":")
			Session.roster.clear()
			for i in 4:
				Session.roster.append({slot = i, device = BotBrain.DEVICE + i if i > 0 else 100, color = i * 3, bot_skill = 6})
			Session.race = parts.size() > 2 and parts[2] == "race"
			Session.play_path = "res://levels/%s.json" % parts[1]
			var lw: World = load("res://scenes/world.tscn").instantiate()
			get_tree().root.add_child(lw)
			for i in 150:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/play3d_%s.png" % parts[1].get_file())
			lw.queue_free()
			Session.race = false
			Session.play_path = ""
			await get_tree().process_frame
		elif w.begins_with("arrival:"):
			# an island's arrival cinematic (fast travel, the campaign's start): frames from its start, middle and end
			var am_path := w.substr(8)
			Session.map_path = "res://" + am_path
			Session.map_arrive = "#cine"
			Session.map_return = {}
			var keep_skip := Session.skip_intros
			Session.skip_intros = false
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.roster.append({slot = 1, device = 101, color = 2})
			var cm = load("res://scenes/map.tscn").instantiate()
			cm.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(cm)
			for shot in [["a", 20], ["b", 130], ["c", 130]]:
				for i in int(shot[1]):
					await get_tree().physics_frame
				await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/arrival_%s_%s.png" % [am_path.get_file().get_basename(), shot[0]])
			Session.skip_intros = keep_skip
			cm.queue_free()
			await get_tree().process_frame
		elif w == "mapscreen":
			# the full map (M) over World 1: every island on the sea and the bridges between them
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var sm = load("res://scenes/map.tscn").instantiate()
			sm.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(sm)
			for i in 90:
				await get_tree().physics_frame
			var ms := MapScreen.new(sm)
			sm.add_child(ms)
			await get_tree().process_frame
			ms.zoom = 0.62
			ms.centre = Vector2(240, 190)
			ms._focus = 1  # (World 2 picked: its frame and "travel here")
			ms._hover = 2
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/mapscreen.png")
			ms.close()
			sm.queue_free()
			await get_tree().process_frame
		elif w.begins_with("pool:") or w.begins_with("sea:"):
			# an island's first pool (pool:<maps/file>), or a player swimming in its sea (sea:<maps/file>), close up
			var sea_shot := w.begins_with("sea:")
			Session.map_path = "res://" + w.substr(w.find(":") + 1)
			Session.map_unlock_all = true
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var pm = load("res://scenes/map.tscn").instantiate()
			pm.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(pm)
			for i in 90:
				await get_tree().physics_frame
			var m: MapData = pm.map
			var at := Vector3.ZERO
			var best := -1
			for z in m.depth:
				for x in m.width:
					if sea_shot:
						if not m.has_ground(x, z) and not m.has_ground(x, z - 2) and not m.has_ground(x - 2, z) and not m.has_ground(x + 2, z) and m.has_ground(x, z - 5) and best < 0:
							best = 1
							at = Vector3((x + 0.5) * MapData.CELL, m.sea_y(), (z + 0.5) * MapData.CELL)
					elif m.is_pool(x, z):
						var n := 0
						for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(2, 0), Vector2i(0, 2)]:
							n += int(m.is_pool(x + d.x, z + d.y))
						if n > best:
							best = n
							at = Vector3((x + 0.5) * MapData.CELL, m.pool_surface(Vector2i(x, z)), (z + 0.5) * MapData.CELL)
			pm.players[0].global_position = at + Vector3(0, 0.5, 0)
			for i in 60:
				await get_tree().physics_frame
			var pc := Camera3D.new()
			pc.fov = 55.0
			pc.far = 1500.0
			pm.add_child(pc)
			pc.make_current()
			pc.global_position = at + Vector3(0, 9, 12)
			pc.look_at(at)
			for i in 20:
				await get_tree().process_frame
			print("CAPTURE %s at %s in_water %s y %.2f" % [w, at, pm.players[0].in_water, pm.players[0].global_position.y])
			get_viewport().get_texture().get_image().save_png(out + "/%s_%s.png" % [w.get_slice(":", 0), w.get_file().get_basename()])
			pm.queue_free()
			Session.map_unlock_all = false
		elif w.begins_with("aim:"):
			# a node of an island and what's past it, from above and behind: aim:<maps/file>@<node id>[@<distance>]
			var parts := w.substr(4).split("@")
			Session.map_path = "res://" + parts[0]
			Session.map_unlock_all = true
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var am = load("res://scenes/map.tscn").instantiate()
			am.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(am)
			for i in 120:
				await get_tree().physics_frame
			var node_at: Vector3 = am.map.cell_top(am.map.node_cell(am.map.node(parts[1])))
			am.players[0].global_position = node_at + Vector3(0, 1.0, 0)
			var dist := float(parts[2]) if parts.size() > 2 else 30.0
			var out_dir := (node_at - Vector3(am.map.width * MapData.CELL * 0.5, node_at.y, am.map.depth * MapData.CELL * 0.5)).normalized()
			var ac := Camera3D.new()
			ac.fov = 55.0
			ac.far = 1500.0
			am.add_child(ac)
			ac.make_current()
			ac.global_position = node_at - out_dir * dist * 0.6 + Vector3(0, dist * 0.55, 0) + out_dir.cross(Vector3.UP) * dist * 0.35
			ac.look_at(node_at + out_dir * dist * 0.8)
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/aim_%s_%s.png" % [parts[0].get_file().get_basename(), parts[1]])
			am.queue_free()
			Session.map_unlock_all = false
			await get_tree().process_frame
		elif w.begins_with("split:"):
			# splitscreen: split:<maps/file>@<players> - this machine's players walk off different ways (a bot too, for
			# a lens), shots as they part, fully apart, and back together
			var sparts := w.substr(6).split("@")
			var n := int(sparts[1]) if sparts.size() > 1 else 2
			Session.map_path = "res://" + sparts[0]
			Session.map_unlock_all = true
			Session.roster.clear()
			for i in n:
				Session.roster.append({slot = i, device = 100 if i == 0 else i - 1, color = i * 3})
			Session.roster.append({slot = n, device = BotBrain.DEVICE + n, color = 9, bot_skill = 3})
			var ways := [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 1, 0), Vector3(-0.7, -0.7, 0), Vector3(0.7, 0.7, 0), Vector3(0.7, -0.7, 0), Vector3(-0.7, 0.7, 0)]
			var sm = load("res://scenes/map.tscn").instantiate()
			sm.input_provider = func(slot: int, t: int) -> Vector3:
				if slot >= n:
					return Vector3.ZERO
				if t > 60 and t < 330:
					return ways[slot % ways.size()]
				if t > 420 and t < 690:
					return -ways[slot % ways.size()]
				return Vector3.ZERO
			get_tree().root.add_child(sm)
			var shots := {112: "lens", 150: "a", 330: "b", 720: "c"}
			for i in 730:
				await get_tree().physics_frame
				if i >= 96 and i <= 112:  # (the bot held off up the island, out of every view: a lens)
					sm.players[n].bot_traits &= ~BotBrain.WARPS  # (this one stays where it is put)
					var far_at: Vector3 = sm.players[0].global_position + Vector3(10, 0, -30)
					sm.players[n].global_position = sm.map.cell_top(sm.map.cell_of(far_at)) + Vector3(0, 1.0, 0)
					sm.players[n].velocity = Vector3.ZERO
				if i == 30:  # (off the spawn platform, its posts out of the way)
					for q in n:
						var off := Vector3(q * 1.2 - n * 0.6, 0, 6.0)
						sm.players[q].global_position = sm.map.safe_spot(sm.players[q].global_position + off, q) + Vector3(0, 0.5, 0)
				if shots.has(i):
					await get_tree().process_frame
					get_viewport().get_texture().get_image().save_png(out + "/split%d_%s.png" % [n, shots[i]])
					print("CAPTURE split %s active %s groups %d bot %s lenses %d" % [shots[i], sm.split.active, sm.split.groups.size(), sm.players[n].global_position, sm.lenses._lenses.size() if sm.lenses != null else -1])
			sm.queue_free()
			Session.map_unlock_all = false
			await get_tree().process_frame
		elif w.begins_with("fade:"):
			# a guide part way through its swap between model and billboard: fade:<maps/file>@<0..1 through the band>
			var fparts := w.substr(5).split("@")
			Session.map_path = "res://" + fparts[0]
			Session.map_unlock_all = true
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var fm = load("res://scenes/map.tscn").instantiate()
			fm.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(fm)
			for i in 120:
				await get_tree().physics_frame
			var guide: Vector3 = Vector3.ZERO
			for e in fm.map.entities:
				if str(e.get("type", "")) == "guide":
					guide = fm.map.cell_top(Vector2i(int(e.cell[0]), int(e.cell[1])))
					break
			var fk := float(fparts[1]) if fparts.size() > 1 else 0.5
			var dist := Styles.model_far() - Styles.FADE_BAND * (1.0 - fk)
			var fc := Camera3D.new()
			fc.fov = 8.0  # (a long lens: far off, but filling the picture)
			fc.far = 1500.0
			fc.near = maxf(dist - 6.0, 0.05)  # (nothing between it and the guide in the way: trees grew since)
			fm.add_child(fc)
			fc.make_current()
			fc.global_position = guide + Vector3(0, 0.8, 0) + Vector3(0, 0.35, 1).normalized() * dist
			fc.look_at(guide + Vector3(0, 0.8, 0))
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/fade_%s_%s.png" % [fparts[0].get_file().get_basename(), fparts[1] if fparts.size() > 1 else "0.5"])
			fm.queue_free()
			Session.map_unlock_all = false
			await get_tree().process_frame
		elif w.begins_with("walk:"):
			# an island as you play it, from its own camera, after walking a little: walk:<maps/file>[@<turn degrees>[@<W>x<H>]]
			var wparts := w.substr(5).split("@")
			if wparts.size() > 2:  # (a window this shape: a phone, a tall or narrow one)
				var wh := wparts[2].split("x")
				get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
				get_window().size = Vector2i(int(wh[0]), int(wh[1]))
			Session.map_path = "res://" + wparts[0]
			Session.map_unlock_all = true
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var wm = load("res://scenes/map.tscn").instantiate()
			wm.input_provider = func(_slot: int, t: int) -> Vector3: return Vector3(0, -1, 0) if t > 60 and t < 140 else Vector3.ZERO
			get_tree().root.add_child(wm)
			if wparts.size() > 1:
				wm.cam_yaw = deg_to_rad(float(wparts[1]))
			for i in 200:
				await get_tree().physics_frame
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/walk_%s.png" % wparts[0].get_file().get_basename())
			wm.queue_free()
			Session.map_unlock_all = false
			await get_tree().process_frame
		elif w.begins_with("island:"):
			# a whole island from above (its nodes, labels and paths): island:<map>
			var im := w.get_slice(":", 1)  # (a name in maps/, or a path from the project's root ending .json)
			Session.map_path = "res://" + im if im.ends_with(".json") else "res://maps/%s.json" % im
			im = im.get_file().get_basename()
			Session.map_unlock_all = true
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var om = load("res://scenes/map.tscn").instantiate()
			om.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(om)
			for i in 200:
				await get_tree().physics_frame
			var mid := Vector3(om.map.width * MapData.CELL * 0.5, 0.0, om.map.depth * MapData.CELL * 0.5)
			var oc := Camera3D.new()
			oc.fov = 50.0
			om.add_child(oc)
			oc.make_current()
			oc.global_position = mid + Vector3(0, om.map.depth * MapData.CELL * 1.05, om.map.depth * MapData.CELL * 0.55)
			oc.look_at(mid + Vector3(0, 0, -1.0))
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/island_%s.png" % im)
			om.queue_free()
			Session.map_unlock_all = false
			await get_tree().process_frame
		elif w.begins_with("node:"):
			# an island's node and what's round it: node:<map>:<id> (a player standing just south of it)
			Session.map_path = "res://maps/%s.json" % w.get_slice(":", 1)
			Session.map_unlock_all = true
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var nm = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(nm)
			for i in 200:
				await get_tree().physics_frame
			var nc: Vector2i = nm.map.node_cell(nm.map.node(w.get_slice(":", 2)))
			nm.players[0].global_position = nm.map.cell_top(nc + Vector2i(0, 2)) + Vector3(0.0, 1.0, 0)
			for i in 150:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/node_%s_%s.png" % [w.get_slice(":", 1), w.get_slice(":", 2)])
			nm.queue_free()
			Session.map_unlock_all = false
			await get_tree().process_frame
		elif w.begins_with("guide:"):
			# an island's guide talking (a player beside it): is its speech clear of the nodes' labels?
			var mp := w.get_slice(":", 1)
			Session.map_path = "res://maps/%s.json" % mp
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var gm = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(gm)
			for i in 200:
				await get_tree().physics_frame
			for e: Dictionary in gm.map.entities:
				if e.get("type", "") == "guide":
					var c: Array = e["cell"]
					gm.players[0].global_position = gm.map.cell_top(Vector2i(c[0], c[1] + 1)) + Vector3(0.0, 1.0, 0)
			for i in 150:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/guide_%s.png" % mp)
			gm.queue_free()
			await get_tree().process_frame
		elif w.begins_with("boss3d:"):
			# a 3D boss level (tools/make_3d_boss_levels.py): its course, then the fight in its arena
			var lv := w.get_slice(":", 1)
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.roster.append({slot = 1, device = 101, color = 3})
			Session.play_path = "res://levels/%s.json" % lv
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 120:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/%s_course.png" % lv)
			var sec: Node = world.section
			if sec != null and not sec.arenas.list.is_empty():
				var rect: Rect2 = sec.arenas.list[0].rect
				var at := Vector3(rect.get_center().x, 0, rect.end.y - 3.0)
				for q: MapPlayer in sec.players:
					q.global_position = sec.map.cell_top(sec.map.cell_of(at)) + Vector3(q.slot * 1.5, 1.0, 0)
				for i in 420:
					await get_tree().physics_frame
				get_viewport().get_texture().get_image().save_png(out + "/%s_arena.png" % lv)
			Session.play_path = ""
			world.queue_free()
			await get_tree().process_frame
		elif w == "hub":
			# a 2D hub's doors (a level's entrance, a shut one, a house, a minigame, a pipe) and island props
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.roster.append({slot = 1, device = 101, color = 3})
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var at := world.players[0].position + Vector2(140, Tuning.FEET_Y)
			world.spawn("level_door", at, {"id": "a", "level": "res://levels/w1_2.json"})
			world.spawn("level_door", at + Vector2(170, 0), {"id": "b", "level": "res://levels/w1_3.json", "needs": "res://levels/w1_2.json"})
			world.spawn("house_door", at + Vector2(340, 0), {"id": "h", "kind": "items"})
			world.spawn("minigame_door", at + Vector2(510, 0), {"id": "m", "game": "coin_rush"})
			world.spawn("hub_pipe", at + Vector2(680, 0), {"id": "p", "to": "res://maps/world_2.json"})
			for k in 4:
				world.spawn("island_prop", at + Vector2(-90 + k * 250, 0), {"kind": ["tree", "lamp", "fence", "crystal"][k]})
			world.players[0].position = at + Vector2(0, -Tuning.FEET_Y)
			world.players[1].position = at + Vector2(340, -Tuning.FEET_Y)
			world.camera.set_process(false)
			world.camera.set_physics_process(false)
			world.camera.zoom = Vector2.ONE * 1.6
			world.camera.position = at + Vector2(330, -110)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/hub.png")
			Session.house_used.clear()
			world._open_house(world.players[1], world.find_door("h"))
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/hub_house.png")
			world._own.close_all()
			Session.levels_override.clear()
			world.queue_free()
			await get_tree().process_frame
		elif w == "map_shop":
			# the shop menu: icons, colours, the sign
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 2})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 30:
				await get_tree().physics_frame
			m._open_menu(MapMenus.Shop.new(m, 0))
			for i in 6:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_shop.png")
			var shop = m._menu
			shop._category = shop._category_ids.find("costumes")
			shop.sel = 3
			m._draw_map_menu()
			for i in 6:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_shop_costumes.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "map_chest":
			# a treasure chest on the world map, then a spin opening it
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 13][i]})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 30:
				await get_tree().physics_frame
			var c: Dictionary = m._chests[0]
			m.players[0].global_position = c.at + Vector3(-1.3, MapPlayer.FEET + 0.2, 0.4)
			m.players[1].global_position = c.at + Vector3(1.4, MapPlayer.FEET + 0.2, 0.6)
			for i in 40:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_chest.png")
			m._open_chest(c, m.players[0])
			for i in 14:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_chest_open.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "rig_perf":
			# 12 players standing in a level: average frame time with sprites, then with 3D figures
			Session.roster.clear()
			for i in 12:
				Session.roster.append({slot = i, device = 100 + i, color = i})
			for mode in ["pixel", "3d"]:
				Session.settings["models"] = mode
				Session.levels_override.assign(["res://levels/w1_1.json"])
				Session.level_index = 0
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(world)
				for i in 60:
					await get_tree().process_frame
				var t0 := Time.get_ticks_usec()
				for i in 300:
					await get_tree().process_frame
				print("rig_perf %s: %.2f ms a frame" % [mode, (Time.get_ticks_usec() - t0) / 300000.0])
				world.queue_free()
				await get_tree().process_frame
			Session.levels_override.clear()
			Session.settings["models"] = "auto"
		elif w.begins_with("hats_map") or w.begins_with("hats_bubble"):
			# hats on players: hats_map:<first hat> (8 on the world map, close up) or hats_bubble:<first hat> (8 in bubbles)
			var first := int(w.get_slice(":", 1).trim_suffix("c")) if w.contains(":") else 0
			Session.roster.clear()
			for i in 8:
				Session.roster.append({slot = i, device = 100 + i, color = i, hat = (first + i) % Hats.count()})
			if w.begins_with("hats_map"):
				Session.map_path = "res://maps/world_1.json"
				var m = load("res://scenes/map.tscn").instantiate()
				get_tree().root.add_child(m)
				for i in 60:
					await get_tree().physics_frame
				var at: Vector3 = m.players[0].global_position
				for i in m.players.size():
					m.players[i].global_position = at + Vector3((i % 4) * 1.3 - 2.0, 0, (i / 4) * 1.4)
				m._cam_dist = 12.0
				for i in 40:
					await get_tree().physics_frame
				m._cam_dist = 9.0
				m._update_camera(0.0, true)
				m.camera.global_position = m._cam_target + (Vector3(0, 2.2, 3.4) if w.ends_with("c") else Vector3(0, 5.5, 7.5))
				m.camera.look_at(m._cam_target + Vector3(0, 0.8, 0))
				await get_tree().process_frame
				await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/%s.png" % w.replace(":", "_"))
				m.queue_free()
			else:
				Session.levels_override.assign(["res://levels/w1_1.json"])
				Session.level_index = 0
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(world)
				for i in 30:
					await get_tree().physics_frame
				var at := world.players[0].position
				for p in world.players:
					p.enter_bubble(at + Vector2(200 + (p.slot % 4) * 130, -120 - (p.slot / 4) * 130))
				for i in 20:
					await get_tree().physics_frame
				get_viewport().get_texture().get_image().save_png(out + "/%s.png" % w.replace(":", "_"))
				world.queue_free()
				Session.levels_override.clear()
			await get_tree().process_frame
		elif w == "looks" or w == "map_looks":
			# the presets side by side (two rows of them), some custom looks, then a close-up
			var customs: Array[Dictionary] = [
				{color = Color(1.0, 0.2, 0.6), metallic = 1.0, roughness = 0.15, name = "Pink Chrome"},
				{color = Color(0.4, 1.0, 0.3), metallic = 0.0, roughness = 0.7, emissive = 1.0, name = "Glow"},
				{color = Color(0.95, 0.68, 0.1), metallic = 1.0, roughness = 0.9, name = "Brushed Gold"},
				{color = Color(0.2, 0.3, 0.9), metallic = 0.5, roughness = 0.4, name = "Pearl Blue"},
				{color = Color(0.1, 0.1, 0.12), metallic = 1.0, roughness = 0.25, name = "Gunmetal"},
				{color = Color(1.0, 1.0, 1.0), metallic = 0.0, roughness = 0.05, name = "Gloss White"}]
			var shots: Array = [range(0, 11), range(11, 21), range(21, 27), [13, 3, 18, 6, 19, 10, 20, 9]]
			if w == "map_looks":
				shots = [[13, 18, 19, 20, 0, 21, 22, 23]]
			for shot in shots.size():
				var colors: Array = shots[shot]
				Session.roster.clear()
				for i in colors.size():
					var e := {slot = i, device = 100 + i, color = colors[i]}
					if int(colors[i]) >= Session.COLORS.size():
						e.look = customs[int(colors[i]) - Session.COLORS.size()]
					Session.roster.append(e)
				Session.sync_looks(Session.roster)
				if w == "map_looks":
					Session.map_path = "res://maps/world_1.json"
					var m = load("res://scenes/map.tscn").instantiate()
					get_tree().root.add_child(m)
					for i in 90:
						await get_tree().physics_frame
					get_viewport().get_texture().get_image().save_png(out + "/map_looks.png")
					m.queue_free()
					await get_tree().process_frame
					continue
				Session.levels_override.assign(["res://levels/w1_1.json"])
				Session.level_index = 0
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(world)
				for i in 30:
					await get_tree().physics_frame
				var at := world.players[0].position
				for i in world.players.size():
					world.players[i].place(at + Vector2(i * 70, 0), false)
				for i in 30:
					await get_tree().physics_frame
				world.camera.set_process(false)
				world.camera.set_physics_process(false)
				var close := shot == shots.size() - 1
				world.camera.zoom = Vector2.ONE * (3.6 if close else 1.0)
				world.camera.position = at + Vector2((1 if close else colors.size() - 1) * 35.0, -40)
				for i in 10:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/looks_%d.png" % shot)
				Session.levels_override.clear()
				world.queue_free()
				await get_tree().process_frame
		elif w == "gear":
			# the power-ups worn as gear: six players each with a different set, in a level as ink sprites, pixel
			# sprites and 3D figures, then close on the island
			var sets := [["jump", "hammer"], ["speed", "bow"], ["spurs", "cutlass"], ["moon_boots", "bubbles"],
				["wings", "fire_flower", "parrot"], ["jetpack", "claws"]]
			for style: String in ["ink", "pixel", "3d"]:
				Session.settings["models"] = "3d"
				Session.settings["players_style"] = style
				Session.settings["hud_style"] = style
				Art.forget_frames()
				Session.map_powers = {}
				Session.roster.clear()
				for i in sets.size():
					Session.roster.append({slot = i, device = 100 + i, color = [0, 5, 3, 7, 9, 2][i]})
					Session.map_powers[i] = sets[i]
				Session.levels_override.assign(["res://levels/w1_1.json"])
				Session.level_index = 0
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(world)
				for i in 30:
					await get_tree().physics_frame
				var at := world.players[0].position
				for i in world.players.size():
					world.players[i].place(at + Vector2(i * 64, 0), false)
				world.camera.set_process(false)
				world.camera.set_physics_process(false)
				world.camera.zoom = Vector2.ONE * 2.4
				world.camera.position = at + Vector2(2.5 * 64.0, -50)
				for i in 120:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/gear_%s.png" % style)
				Session.levels_override.clear()
				world.queue_free()
				await get_tree().process_frame
			Session.settings["players_style"] = "3d"
			Session.map_path = "res://maps/world_1.json"
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 40:
				await get_tree().physics_frame
			var p0: MapPlayer = m.players[0]
			for i in m.players.size():
				m.players[i].global_position = p0.global_position + Vector3(-3.0 + i * 1.2, 0.3, 0)
			for i in 30:
				await get_tree().physics_frame
			m.set_physics_process(false)
			m.camera.global_position = p0.global_position + Vector3(0, 2.2, 6.0)
			m.camera.look_at(p0.global_position + Vector3(0, 0.2, 0))
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/gear_island.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "coins3d":
			# the island's coins as shiny 3D coins (Items style 3D), close up, two moments apart (the glint moves)
			Session.settings["models"] = "3d"
			Session.set_setting("quality", "high")
			Session.map_path = "res://maps/world_1.json"
			Session.map_taken.clear()
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 40:
				await get_tree().physics_frame
			var coin: Dictionary = {}
			for c: Dictionary in m._coins:
				if str(c.get("kind", "coin")) == "coin":
					coin = c
					break
			if not coin.is_empty():
				var at: Vector3 = (coin.node as Node3D).global_position
				m.players[0].global_position = at + Vector3(3, 0.5, 3)
				m.set_physics_process(false)
				m.camera.global_position = at + Vector3(0.4, 2.4, 2.0)
				print("coins3d: ", m._coins.filter(func(c: Dictionary) -> bool: return (c.node as Node).get_node_or_null("Coin3D") != null).size(), " 3D coins at ", at)
				m.camera.look_at(at)
				for k in 2:
					for i in 25:
						await get_tree().process_frame
						m._t += 1.0 / 60.0
						var j := 0
						for c: Dictionary in m._coins:
							var sp: Sprite3D = c.node
							if sp.get_node_or_null("Coin3D") != null:
								(sp.get_node("Coin3D") as Node3D).rotation.y = m._t * 2.6 + j
							j += 1
					get_viewport().get_texture().get_image().save_png(out + "/coins3d_%d.png" % k)
			m.queue_free()
			await get_tree().process_frame
		elif w == "portrait2d":
			# the HUD's 2D portraits, rendered through the players' shader (look + costume), ink and pixel
			var keys := [IconStudio.portrait_2d_key(0, "ninja", true), IconStudio.portrait_2d_key(0, "ninja", false),
				IconStudio.portrait_2d_key(5, "astronaut", true), IconStudio.portrait_2d_key(3, "", false)]
			for k: String in keys:
				IconStudio.icon(k)
			for i in 40:
				await get_tree().process_frame
			for i in keys.size():
				var t := IconStudio.icon(keys[i])
				if t != null:
					t.get_image().save_png(out + "/portrait2d_%d.png" % i)
				else:
					print("portrait2d: none for ", keys[i])
		elif w == "costume_styles":
			# four players in costumes (a red ninja, a space suit, knight armour, none), in a level as ink sprites, pixel
			# sprites and 3D figures, with their cards' portraits
			var cos := ["ninja", "astronaut", "knight", ""]
			for style: String in ["ink", "pixel", "3d"]:
				Session.settings["models"] = "3d"
				Session.set_setting("quality", "high" if style == "3d" else ("medium" if style == "ink" else "low"))
				Art.forget_frames()
				Session.roster.clear()
				for i in 4:
					Session.roster.append({slot = i, device = 100 + i, color = [0, 5, 3, 7][i]})
					Session.owned[i] = {"hats": [], "trails": [], "trail": "", "costumes": [cos[i]] if cos[i] != "" else [], "costume": cos[i]}
				Session.levels_override.assign(["res://levels/w1_1.json"])
				Session.level_index = 0
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(world)
				for i in 30:
					await get_tree().physics_frame
				var at := world.players[0].position
				for i in 4:
					world.players[i].place(at + Vector2(i * 70, 0), false)
				for i in 150:
					await get_tree().process_frame
				var img := get_viewport().get_texture().get_image()
				img.save_png(out + "/costume_%s.png" % style)
				Session.levels_override.clear()
				world.queue_free()
				await get_tree().process_frame
		elif w.begins_with("mount_move"):
			# riders on the move (mount_move:<kind>): walking, a sprint, a turn, a jump - a strip of frames
			var kind := w.get_slice(":", 1) if w.contains(":") else "horse"
			Session.settings["models"] = "3d"
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 7})
			var mm = load("res://scenes/map.tscn").instantiate()
			# (forward, a sprint, a hard turn, a jump)
			mm.input_provider = func(_slot: int, t: int) -> Vector3:
				var k := t - 300
				if k < 0:
					return Vector3.ZERO
				if k < 60:
					return Vector3(1, 0, 0)
				if k < 120:
					return Vector3(1, 0, InputFrame.RUN)
				if k < 160:
					return Vector3(-1, -1, InputFrame.RUN)
				return Vector3(-1, 0, InputFrame.JUMP if k < 175 else 0)
			get_tree().root.add_child(mm)
			for i in 200:
				await get_tree().physics_frame
			var rp: MapPlayer = mm.players[0]
			rp.global_position = mm.map.cell_top(Vector2i(12, 15)) + Vector3(0, 1.0, 0)
			rp.mount_on(kind)
			var shots: Array[Image] = []
			var cam := Camera3D.new()  # (close by its side, following it: the poses readable)
			cam.fov = 40.0
			mm.add_child(cam)
			cam.make_current()
			for i in 230:
				await get_tree().physics_frame
				var side := Vector3(rp.face_dir.z, 0, -rp.face_dir.x).normalized() if rp.face_dir.length() > 0.1 else Vector3.BACK
				cam.global_position = rp.global_position + side * 4.2 + Vector3(0, 1.1, 0)
				cam.look_at(rp.global_position + Vector3(0, 0.3, 0))
				if i in [110, 135, 160, 185, 200, 215]:
					await get_tree().process_frame
					var img := get_viewport().get_texture().get_image()
					var c := cam.unproject_position(rp.global_position)
					var r := Rect2i(int(c.x) - 260, int(c.y) - 380, 520, 520)
					r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
					var reg := img.get_region(r)
					reg.convert(Image.FORMAT_RGBA8)
					shots.append(reg)
			var strip := Image.create(520 * shots.size(), 520, false, Image.FORMAT_RGBA8)
			for i in shots.size():
				strip.blit_rect(shots[i], Rect2i(Vector2i.ZERO, shots[i].get_size()), Vector2i(i * 520, 0))
			strip.save_png(out + "/mount_move_%s.png" % kind)
			mm.queue_free()
			await get_tree().process_frame
		elif w == "mount_ride":
			# all seven mounts ridden in 3D, side by side: the riders sat on their backs
			Session.settings["models"] = "3d"
			Session.set_setting("quality", "high")
			Session.map_path = "res://maps/world_1.json"
			var kinds := ["lizard", "yak", "bat", "horse", "turtle", "camel", "saucer"]
			Session.roster.clear()
			for i in kinds.size():
				Session.roster.append({slot = i, device = 100 + i, color = [0, 5, 3, 7, 9, 2, 13][i]})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 40:
				await get_tree().physics_frame
			var p0: MapPlayer = m.players[0]
			var base := p0.global_position
			for i in kinds.size():
				var q: MapPlayer = m.players[i]
				q.global_position = base + Vector3(-5.4 + i * 1.8, 0.2, 0)
				q.face_dir = Vector3(1, 0, 0)
				q.mount_on(kinds[i])
			for i in 40:
				await get_tree().physics_frame
			m.set_physics_process(false)
			m.camera.global_position = base + Vector3(0, 1.6, 7.5)
			m.camera.look_at(base + Vector3(0, 0.2, 0))
			for i in 20:
				await get_tree().process_frame
				for q: MapPlayer in m.players:
					q._show_mount(1.0 / 60.0, 0.0)
			get_viewport().get_texture().get_image().save_png(out + "/mount_ride.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "mount_styles":
			# P1 riding the island's lizard while Pets & mounts switches 3D -> ink -> pixel (live, no reload)
			Session.settings["models"] = "3d"
			Session.set_setting("quality", "high")
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 40:
				await get_tree().physics_frame
			var p: MapPlayer = m.players[0]
			p.mount_on("lizard")
			for i in 20:
				await get_tree().physics_frame
			m.set_physics_process(false)
			m.camera.global_position = p.global_position + Vector3(1.6, 1.4, 3.4)
			m.camera.look_at(p.global_position + Vector3(0, -0.2, 0))
			for style: String in ["3d", "ink", "pixel"]:
				Session.set_setting("pets_style", style)
				for i in 12:
					await get_tree().process_frame
					p._show_mount(1.0 / 60.0, 0.0)
				get_viewport().get_texture().get_image().save_png(out + "/mount_%s.png" % style)
			m.queue_free()
			await get_tree().process_frame
		elif w == "hud_styles":
			# the players' cards in each art style: 3D models on (the figures and pets rendered), ink, pixel
			for style: Array in [["3d", "ink"], ["pixel", "ink"], ["pixel", "pixel"]]:
				Session.settings["models"] = style[0]
				Session.settings["art_style"] = style[1]
				Art.forget_frames()
				Session.map_path = "res://maps/world_1.json"
				Session.parade = {0: [12, 40], 1: [87]}
				Session.roster.clear()
				for i in 2:
					Session.roster.append({slot = i, device = 100 + i, color = [0, 5][i]})
				var m = load("res://scenes/map.tscn").instantiate()
				m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(m)
				for i in 120:
					await get_tree().process_frame
				var img := get_viewport().get_texture().get_image()
				img.get_region(Rect2i(img.get_width() / 2 - 420, img.get_height() - 110, 840, 110)).save_png(out + "/hud_%s_%s.png" % style)
				m.queue_free()
				await get_tree().process_frame
		elif w == "chests3d":
			# the four 3D chests side by side (the gold one opening), and a ? block over them
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			Session.settings["models"] = "pixel" if args.has("nomodels") else "3d"
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 40:
				await get_tree().physics_frame
			var p: MapPlayer = m.players[0]
			var base: Vector3 = p.global_position + Vector3(0, -MapPlayer.FEET, 3.0)
			var made: Array = []
			for i in 4:
				var at: Vector3 = base + Vector3(-3.6 + i * 2.4, 0, 0)
				at.y = m.map.surface_y(at)
				var c: Dictionary = MapBuilder.chest(m, at, ["wood", "iron", "gold", "crystal"][i], "cap%d" % i, false, "meadow")
				MapBuilder.chest_model(c, RigModel.wanted())
				made.append(c)
			var blk := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.95, 0.95, 0.95)
			blk.mesh = bm
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = MapBuilder.block_textures("meadow")[0]
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			blk.material_override = mat
			blk.position = base + Vector3(-1.2, 1.9, 1.6)
			blk.rotation = Vector3(-0.6, 0.5, 0)
			m.add_child(blk)
			m.set_physics_process(false)
			m.camera.global_position = base + Vector3(0.4, 3.2, 6.4)
			m.camera.look_at(base + Vector3(0.4, 0.5, 0))
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chests3d%s.png" % ("_2d" if args.has("nomodels") else ""))
			made[2].lid_t = 0.0
			for i in 20:
				await get_tree().process_frame
				if made[2].model != null:
					made[2].model.play("open", 1.0 / 60.0)
			get_viewport().get_texture().get_image().save_png(out + "/chests3d_open.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "map_bubble":
			# NSMBW bubbles on an island: P1 knocked out, floating in a bubble beside P2
			Session.map_path = "res://maps/world_1.json"
			Session.map_powers.clear()
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = i * 3})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var p: MapPlayer = m.players[0]
			m.players[1].global_position = p.global_position + Vector3(2.5, 0, 0)
			p.set_powers([])
			p.invuln = 0.0
			m.hurt_player(p, p.global_position + Vector3(-1, 0, 0))
			for i in 30:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_bubble.png")
			m.queue_free()
		elif w == "map_jump":
			# a triple jump's height on the world map, at its peak
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = i * 3})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var p: MapPlayer = m.players[0]
			p.velocity = Vector3(0, MapPlayer.JUMP * float(MapPlayer.CHAIN_JUMPS[2]), 0)
			p.jump_chain = 3
			for i in int(60.0 * p.velocity.y / MapPlayer.GRAVITY):
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_jump.png")
			m.queue_free()
		elif w == "editor_flag":
			# the labelled palette, and a red flag placed in a level (then the palette searched for flags)
			var ed = load("res://scenes/editor.tscn").instantiate()
			get_tree().root.add_child(ed)
			for i in 10:
				await get_tree().process_frame
			ed._open_path("res://levels/w1_1.json")
			for i in ed.level.entity_defs.size():
				if str(ed.level.entity_defs[i].get("type", "")) == "goal_interact":
					ed.selected = i
			ed._refresh_previews()
			ed._show_inspector()
			ed._set_tool("e:walker")
			ed.cam.position = Vector2(184 * 64, 8 * 64)
			for i in 15:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_flag.png")
			ed._search.text = "flag"
			ed._filter_palette("flag")
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_flag_search.png")
			ed.queue_free()
			await get_tree().process_frame
		elif w.begins_with("icon_audit"):
			# every palette icon at the size the editors draw it (34 px), with its name: icon_audit[:theme]
			var theme := w.get_slice(":", 1) if w.contains(":") else "meadow"
			var layer := CanvasLayer.new()
			get_tree().root.add_child(layer)
			var bg := ColorRect.new()
			bg.color = Color(0.12, 0.13, 0.17)
			bg.size = Vector2(1920, 1080)
			layer.add_child(bg)
			var grid := GridContainer.new()
			grid.columns = 9
			grid.position = Vector2(8, 8)
			layer.add_child(grid)
			var items: Array = []
			for t: String in Catalog.TYPES:
				items.append([Catalog.display_name(t), Catalog.palette_icon(t, theme)])
			var WE: GDScript = load("res://scripts/ui/world_editor.gd")
			for t: String in MapData.PROP_TYPES:
				items.append(["prop " + t, WE.prop_icon(t, theme)])
			for it: Array in items:
				var row := HBoxContainer.new()
				row.custom_minimum_size = Vector2(208, 38)
				var pic := TextureRect.new()
				pic.texture = it[1]
				pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				pic.custom_minimum_size = Vector2(34, 34)
				var box := Panel.new()
				box.custom_minimum_size = Vector2(36, 36)
				box.add_child(pic)
				pic.position = Vector2(1, 1)
				pic.size = Vector2(34, 34)
				row.add_child(box)
				var l := Label.new()
				l.text = str(it[0]) + ("  [NONE]" if it[1] == null else "")
				l.add_theme_font_size_override("font_size", 13)
				l.add_theme_color_override("font_color", Color.RED if it[1] == null else Color.WHITE)
				row.add_child(l)
				grid.add_child(row)
			for i in 6:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/icon_audit_%s.png" % theme)
			layer.queue_free()
			await get_tree().process_frame
		elif w == "world_editor":
			var we = load("res://scenes/world_editor.tscn").instantiate()
			get_tree().root.add_child(we)
			for i in 10:
				await get_tree().process_frame
			we._open_path("res://maps/world_1.json")
			we._set_preview(0)  # (the 2D map first; it opens in 3D)
			we._set_tool("n:level")
			we._select("node", 1)
			we.hover = Vector2i(12, 12)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/world_editor.png")
			# the Map panel with the 3D preview beside the map
			we._select("", -1)
			we._set_tool("h:+")
			we.brush = 3
			we._set_preview(1)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/world_editor_preview.png")
			we._set_preview(2)
			we.hover = Vector2i(14, 9)
			we._update_pv_cursor()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/world_editor_3d.png")
			we.queue_free()
			await get_tree().process_frame
		elif w == "we_hills":
			# the Island Editor's open-island tools: a blank island given its terrain in one go, then the hill brush
			var we = load("res://scenes/world_editor.tscn").instantiate()
			get_tree().root.add_child(we)
			for i in 10:
				await get_tree().process_frame
			we._open_dict(MapData.blank(60, 44, "meadow"), "")
			we.map.nodes.append({"id": "1-1", "type": "level", "cell": [40, 30], "level": "res://levels/w1_1.json"})
			we.map.nodes.append({"id": "shop", "type": "house", "kind": "shop", "cell": [8, 34]})
			TerrainTools.generate(we.map, 3, 1.0, 1.0, true, true)
			we.carve = true
			we._toggle_path("start", "1-1")
			we._set_preview(0)
			we._set_tool("s:raise")
			we._select("", -1)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/we_hills_2d.png")
			we._set_preview(2)
			we.brush = 5
			we.hover = Vector2i(30, 20)
			we._update_pv_cursor()
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/we_hills_3d.png")
			we.queue_free()
			await get_tree().process_frame
		elif w == "we_grips":
			# the Island Editor's big 3D view under a two-row top bar, then both grips dragged with the mouse
			var we = load("res://scenes/world_editor.tscn").instantiate()
			get_tree().root.add_child(we)
			for i in 10:
				await get_tree().process_frame
			we._open_path("res://maps/world_1.json")
			we._set_preview(2)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/we_grips_0.png")
			var grips: Array = we._ui_root.get_children().filter(func(c: Node) -> bool: return c is EditorPanels.Grip)
			print("GRIPS ", grips.size())
			for side in [1, -1]:
				var g: EditorPanels.Grip = grips.filter(func(c: EditorPanels.Grip) -> bool: return c.side == side)[0]
				var at: Vector2 = Vector2(g.get_global_rect().get_center().x, g.panel.position.y + 60.0)
				var ft := get_viewport().get_final_transform()
				var from: Vector2 = ft * at
				var to: Vector2 = ft * (at + Vector2(140.0 * g.side, 0))
				print("GRIP side ", g.side, " at ", from, " rect ", g.get_rect(), " panel ", g.panel.get_rect(), " vp ", get_viewport().get_visible_rect().size, " top child ", we._ui_root.get_child(we._ui_root.get_child_count() - 1).name)
				var steps: Array = [[true, from], [true, from.lerp(to, 0.5)], [true, to], [false, to]]
				for st: Array in steps:
					var mm := InputEventMouseMotion.new()
					mm.position = st[1]
					mm.global_position = st[1]
					mm.button_mask = MOUSE_BUTTON_MASK_LEFT
					Input.parse_input_event(mm)
					await get_tree().process_frame
					if st == steps[0] or st == steps[3]:
						var mb := InputEventMouseButton.new()
						mb.button_index = MOUSE_BUTTON_LEFT
						mb.pressed = st[0]
						mb.position = st[1]
						mb.global_position = st[1]
						Input.parse_input_event(mb)
						await get_tree().process_frame
				for i in 20:
					await get_tree().process_frame
				print("WIDTHS ", Session.settings.get("editor_left_w"), " ", Session.settings.get("editor_right_w"))
				we = get_tree().root.get_children().filter(func(c: Node) -> bool: return c.has_method("_center_rect"))[0]
				grips = we._ui_root.get_children().filter(func(c: Node) -> bool: return c is EditorPanels.Grip)
			get_viewport().get_texture().get_image().save_png(out + "/we_grips_1.png")
			we.queue_free()
			await get_tree().process_frame
		elif w == "editor_panels":
			# both editors' palettes: at the usual width (long names on two lines, every icon there), then dragged wider
			Session.settings[EditorPanels.LEFT_KEY] = EditorPanels.LEFT_DEFAULT
			Session.settings[EditorPanels.RIGHT_KEY] = EditorPanels.RIGHT_DEFAULT
			var we = load("res://scenes/world_editor.tscn").instantiate()
			get_tree().root.add_child(we)
			for i in 10:
				await get_tree().process_frame
			we._open_path("res://maps/world_1.json")
			we._set_preview(0)
			for i in 10:
				await get_tree().process_frame
			var body: Control = we._entity_group_bodies.get("Bosses")
			if body != null:
				(body.get_parent().get_parent() as ScrollContainer).ensure_control_visible(body) if body.get_parent().get_parent() is ScrollContainer else null
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_panels_island.png")
			we._panel_width(EditorPanels.LEFT_KEY, 470.0)
			for i in 10:
				await get_tree().process_frame
			var body2: Control = we._entity_group_bodies.get("Bosses")
			if body2 != null and body2.get_parent().get_parent() is ScrollContainer:
				(body2.get_parent().get_parent() as ScrollContainer).ensure_control_visible(body2)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_panels_island_wide.png")
			we.queue_free()
			await get_tree().process_frame
			var ed = load("res://scenes/editor.tscn").instantiate()
			get_tree().root.add_child(ed)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_panels_level_wide.png")
			ed.queue_free()
			Session.settings[EditorPanels.LEFT_KEY] = EditorPanels.LEFT_DEFAULT
			await get_tree().process_frame
		elif w == "editor_slopes":
			# the Island Editor's 2D map with slopes: smooth hills shaded, ramps' arrows downhill, sharp blocks framed
			var we = load("res://scenes/world_editor.tscn").instantiate()
			get_tree().root.add_child(we)
			for i in 10:
				await get_tree().process_frame
			we._open_path("res://maps/world_1.json")
			we._set_preview(1)
			var m: MapData = we.map
			var c := Vector2i(10, 10)
			for dz in range(-3, 4):
				for dx in range(-3, 4):
					if m.has_land(c.x + dx, c.y + dz):
						m.set_height(c.x + dx, c.y + dz, 0)
			m.set_height(c.x, c.y, 2)
			m.set_height(c.x + 1, c.y, 2)
			m.set_height(c.x - 2, c.y + 2, 3)
			m.set_shape(c.x - 2, c.y + 2, MapData.SHAPE_RAMP)
			m.set_height(c.x + 2, c.y - 2, 1)
			m.set_shape(c.x + 2, c.y - 2, MapData.SHAPE_SHARP)
			m.refresh_shape()
			we._changed()
			we.cam.position = Vector2(c) * 64.0
			we.cam.zoom = Vector2.ONE * 1.4
			for i in 40:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_slopes.png")
			we.queue_free()
			await get_tree().process_frame
		elif w == "title":
			# the logo landed, the tower built up on it, the tower thrown
			var tt = load("res://scenes/title.tscn").instantiate()
			get_tree().root.add_child(tt)
			for shot in [["title", 2.0], ["title_tower", 4.6], ["title_throw", 1.3]]:
				var until: float = Time.get_ticks_msec() + shot[1] * 1000.0
				while Time.get_ticks_msec() < until:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/" + shot[0] + ".png")
			tt.queue_free()
			await get_tree().process_frame
		elif w.begins_with("lineup:"):
			# lineup:<theme>:<type,type,...> - those things lined up in a stage of that theme (bosses asleep)
			var parts := w.split(":")
			var types := parts[2].split(",")
			var wide := 8 + types.size() * 5
			var d := Level.blank(wide, 14, parts[1])
			var ents: Array = []
			for i in types.size():
				ents.append({"type": types[i], "x": 5 + i * 5, "y": 10})
			d.entities = ents
			d.spawn = [2, 10]
			Session.editor_level = d
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 20:
				await get_tree().physics_frame
			world.players[0].place(Vector2(wide * 0.5 * 64, 10 * 64), true)
			world.players[0].invuln = 999.0
			for i in 30:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lineup_" + parts[1] + ".png")
			Session.editor_level = {}
			world.queue_free()
			await get_tree().process_frame
		elif w == "lobby_card":
			# a lobby card in a costume, with six pets beside the figure (and a second card with two)
			Session.owned = {0: {costume = "clown", pets_on = [0, 5, 12, 21, 30, 44]}, 1: {pets_on = [3, 9]}}
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			Net.lobby_input(1000, Net.JOIN)
			Net.lobby[0].hat = 4
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_card.png")
			lb.queue_free()
			Session.owned = {}
			await get_tree().process_frame
		elif w == "lobby_dance" or w == "lobby_dance4":
			# the card figure: side-on idle, then readied up (turned to face you, dancing, spinning); 1 or 4 players
			Session.owned = {0: {costume = "clown", pets_on = [0, 5, 12]}}
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			if w == "lobby_dance4":
				for d in [1000, 1001, 1002]:
					Net.lobby_input(d, Net.JOIN)
			Net.lobby[0].hat = 4
			for i in 40:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/%s_0.png" % w)
			Net.lobby_input(InputHub.KB_A, Net.READY)
			for k in [0.15, 1.0, 2.2, 4.4, 6.0]:
				var until := Time.get_ticks_msec() + int(k * 1000.0)
				while Time.get_ticks_msec() < until:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/%s_%s.png" % [w, str(k)])
			lb.queue_free()
			Session.owned = {}
			await get_tree().process_frame
		elif w == "lobby":
			# the lobby while hosting, with a made-up router answer (no real UPnP from a capture)
			Net.upnp_enabled = false
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			Net.host(47125)
			Net.internet_note = "internet: friends join 203.0.113.7 port 47125"
			Net.changed.emit()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_host.png")
			Net.leave()
			lb.queue_free()
			await get_tree().process_frame
		elif w == "costumes":
			# every costume on a figure (looks cycling), then one walking in a few
			var bg := ColorRect.new()
			bg.color = Color(0.36, 0.55, 0.78)
			bg.size = Vector2(1920, 1080)
			get_tree().root.add_child(bg)
			var ids := Costumes.ids()
			for k in ids.size():
				var t := TextureRect.new()
				t.texture = SpriteLibrary.crop("idle", 0, Rect2(30, 26, 68, 90))
				t.material = SpriteLibrary.material_for(k % Session.COLORS.size(), ids[k])
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				t.size = Vector2(136, 180)
				t.position = Vector2(30 + (k % 13) * 145, 20 + (k / 13) * 205)
				bg.add_child(t)
				var l := Label.new()
				l.text = Costumes.name_of(ids[k])
				l.add_theme_font_size_override("font_size", 14)
				l.position = t.position + Vector2(0, 178)
				bg.add_child(l)
			for i in 8:
				var t := TextureRect.new()
				t.texture = SpriteLibrary.crop(["walk", "run", "jump", "roll", "crouch", "spin", "wall_slide", "stunned"][i], 2, Rect2(26, 20, 76, 100))
				t.material = SpriteLibrary.material_for(i, ["knight", "astronaut", "superhero", "galaxy", "tiger", "robot", "ninja", "rainbow"][i])
				t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				t.size = Vector2(152, 200)
				t.position = Vector2(1920 - 8 * 160 + i * 160 - 20, 840)
				bg.add_child(t)
			for i in 6:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/costumes.png")
			bg.queue_free()
			await get_tree().process_frame
		elif w == "bots_page":
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			Net.add_bot()
			Net.add_bot()
			Session.settings.teams = true
			Net.set_bot(2, 1, 8, BotBrain.HUNTER | BotBrain.SPEEDRUNNER | BotBrain.WARPS, 20)
			Net.set_bot_team(2, 1)
			Net.lobby[1].bot_owners = 1 << 5
			for i in 12:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_teams.png")
			lb._open_pad_menu(InputHub.KB_A)
			lb._nav_panel(lb._toggle_bots, "BotsPanel")
			for i in 12:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/bots_page.png")
			lb.get_node("BotsPanel").show_bot(2)
			for i in 12:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/bots_page_own.png")
			Session.settings.teams = false
			lb.queue_free()
			Net.lobby.clear()
			await get_tree().process_frame
		elif w == "lobby24":
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby.clear()
			for i in 24:
				Net._add_player(1, 100 + i)
			Net._sync_lobby()
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby24.png")
			lb.queue_free()
			Net.lobby.clear()
			await get_tree().process_frame
		elif w == "mini_12":
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			for i in 9:
				Session.roster.append({slot = i, device = 100 + i, color = i})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 40:
				await get_tree().physics_frame
			world._mini.open(6, "pause")
			world._mini.open(0, "pause")
			for i in 80:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/mini_12.png")
			world._mini.close_all()
			world.hud.flash("Notification under the top row", 30.0)
			for i in 90:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/mini_12_all.png")
			world.queue_free()
			await get_tree().process_frame
		elif w == "mini_menu":
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = InputHub.KB_A if i == 0 else 100 + i, color = i})
			Session.map_path = "res://maps/world_1.json"
			var node: Node = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(node)
			for i in 60:
				await get_tree().physics_frame
			node._mini.open(1, "pause")
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/mini_pause.png")
			node._mini.menus[1].page = "inv"
			node._mini._show(1, 1)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/mini_inv.png")
			node._mini.menus[1].page = "settings"
			node._mini._show(1, 9)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/mini_settings.png")
			node.queue_free()
			await get_tree().process_frame
		elif w == "map_controls":
			Session.roster.clear()
			Session.roster.append({slot = 0, device = InputHub.KB_A, color = 0})
			Session.map_path = "res://maps/world_1.json"
			var node: Node = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(node)
			for i in 60:
				await get_tree().physics_frame
			node._open_pause(0)
			node._open_controls()
			for i in 12:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_controls.png")
			node.queue_free()
			await get_tree().process_frame
		elif w == "rig_costumes":
			# costumes on the live 3D figures, in the same poses as the sprites
			var stage := Node3D.new()
			get_tree().root.add_child(stage)
			var cam := Camera3D.new()
			cam.position = Vector3(0, 38, 340)
			cam.fov = 20.0
			stage.add_child(cam)
			cam.make_current()
			var env := ColorRect.new()
			env.color = Color(0.36, 0.55, 0.78)
			env.size = Vector2(1920, 1080)
			env.show_behind_parent = true
			var ids := ["astronaut", "knight", "superhero", "tiger", "bee", "robot", "fox", "wizard",
				"vampire", "dino", "diver", "bunny", "frog", "royal", "clown", "firefighter"]
			for k in ids.size():
				var rig := RigModel.new(RigModel.Context.MAP, 1.0)
				rig.set_look(k)
				rig.position = Vector3(-49.0 + 14.0 * (k % 8), 34.0 - 44.0 * (k / 8), 0)
				rig.rotation.y = -0.7
				stage.add_child(rig)
				rig.set_costume(ids[k])
				rig.pose("walk", k * 2)
			for i in 8:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/rig_costumes.png")
			stage.queue_free()
			await get_tree().process_frame
		elif w == "menus":
			# the main menu, the Online page, the lobby and its menu
			Session.lobby_front = true
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			Net.lobby_input(1000, Net.JOIN)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/main_menu.png")
			lb._show_page("online")
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/online_page.png")
			lb._show_page("")
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_local.png")
			lb._open_pad_menu(InputHub.KB_A)
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_menu.png")
			lb.queue_free()
			Net.lobby.clear()
			await get_tree().process_frame
		elif w == "lobby_rebind":
			# the lobby's Controls page (MenuPanel, as in a level) and its menus
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			for i in 10:
				await get_tree().process_frame
			lb._open_rebind_for_device(InputHub.KB_A)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_rebind.png")
			lb.get_node("RebindPanel").queue_free()
			lb.get_node("RebindPage").queue_free()
			for i in 5:
				await get_tree().process_frame
			lb._open_pad_menu(InputHub.KB_A)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_menu.png")
			lb.queue_free()
			await get_tree().process_frame
		elif w == "lobby_pads":
			# a long "Controllers seen" list (eight pads) wraps instead of pushing the lobby sideways
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			Net.lobby_input(InputHub.KB_A, Net.JOIN)
			var names := ["Keyboard"]
			for d in 8:
				names.append("Pad %d: %s" % [d + 1, ["Xbox Series X Controller", "Xbox 360 Controller", "0x20d6/0xa711"][d % 3]])
			lb._devices_list.text = "Controllers seen: %s" % ",  ".join(names)
			lb._show_page("front")
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_pads.png")
			lb.queue_free()
			await get_tree().process_frame
		elif w == "rebind":
			# the pause menu's Controls page for keyboard 1, waiting for a new Jump key
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			Session.roster.append({slot = 0, device = InputHub.KB_A, color = 0})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			world._pause(0)
			world._open_controls()
			world._rebind.sel = 4
			world._rebind.waiting = "jump"
			world._rebind._t = 4.5
			world._draw_pause()
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/rebind.png")
			get_tree().paused = false
			world.queue_free()
			await get_tree().process_frame
		elif w == "shop":
			# the map's shop and an Item House, with some coins to spend
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2})
			Session.wallets = {0: 260, 1: 45}
			Session.storage = {0: ["star", "wings"]}
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			m._open_menu(MapMenus.Shop.new(m, 0))
			m._menu.sel = 3
			m._draw_map_menu()
			for i in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/shop.png")
			m._open_menu(MapMenus.Chests.new(m, [0, 1] as Array[int]))
			m._menu.sel = 1
			m._draw_map_menu()
			for i in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chests.png")
			m._menu.message = "P1 got Spring Shoes (in storage)!"
			m._draw_map_menu()
			for i in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/chests_open.png")
			m.queue_free()
		elif w == "walls":
			# two players sliding down the walls of a shaft, then one kicking off; then the same on the map
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 2][i]})
			Session.levels_override.assign(["res://tests/levels/moveset.json"])
			Session.level_index = 0
			var held := {}
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(slot: int, _t: int) -> Vector3: return held.get(slot, Vector3.ZERO)
			get_tree().root.add_child(world)
			for i in 20:
				await get_tree().physics_frame
			for cx in [30, 33]:
				for y in range(2, 12):
					world.level.set_ch(cx, y, "#")
				var wall := StaticBody2D.new()
				var cs := CollisionShape2D.new()
				var rs := RectangleShape2D.new()
				rs.size = Vector2(64, 640)
				cs.shape = rs
				wall.position = Vector2(cx * 64.0 + 32.0, 448.0)
				wall.add_child(cs)
				world.add_child(wall)
			world.players[0].place(Vector2(2090, 260), false)
			world.players[1].place(Vector2(2006, 330), false)
			held[0] = Vector3(1, 0, 0)
			held[1] = Vector3(-1, 0, 0)
			for i in 30:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/walls_slide.png")
			held[0] = Vector3(1, 0, InputFrame.JUMP)
			for i in 9:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/walls_kick.png")
			Session.levels_override.clear()
			world.queue_free()
			await get_tree().process_frame
			Session.map_path = "res://maps/world_1.json"
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(slot: int, _t: int) -> Vector3: return held.get(slot, Vector3.ZERO)
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var p0: MapPlayer = m.players[0]
			var stand: Vector3 = p0.global_position
			var block := StaticBody3D.new()
			var col := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.6, 6.0, 3.0)
			col.shape = box
			block.add_child(col)
			var mesh := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = box.size
			mesh.mesh = bm
			block.add_child(mesh)
			m.add_child(block)
			block.global_position = stand + Vector3(1.0, 2.5, 0.0)
			m.players[1].global_position = stand + Vector3(-3.0, 0.0, 2.0)
			p0.global_position = stand + Vector3(0.2, 4.5, 0.0)
			p0.velocity = Vector3.ZERO
			held[0] = Vector3(1, 0, 0)
			held[1] = Vector3.ZERO
			for i in 26:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/walls_map.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "coin_drop":
			# the Coin drop rule: P1 gets hit and their coins burst out in a fan
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 2][i]})
			Session.settings["coin_drop"] = true
			Session.add_coins(0, 80 - Session.coins_of(0))
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 200:
				await get_tree().physics_frame
			world.players[0].give("speed")
			world.players[0].hurt()
			for i in 14:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/coin_drop.png")
			for i in 50:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/coin_drop_settled.png")
			Session.settings["coin_drop"] = false
			Session.levels_override.clear()
			world.queue_free()
			await get_tree().process_frame
		elif w == "bosses":
			# each boss level: walk into the arena, the intro mid-way (banner up, the boss
			# showing off), then a moment into the fight
			for lv in ["w1_4", "w2_4", "w3_4", "w3_8", "roost_4", "w5_4", "w6_4", "w7_4", "w8_4"]:
				Session.roster.clear()
				for i in 2:
					Session.roster.append({slot = i, device = 100 + i, color = [0, 2][i]})
				Session.levels_override.assign(["res://levels/%s.json" % lv])
				Session.level_index = 0
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
				get_tree().root.add_child(world)
				for i in 20:
					await get_tree().physics_frame
				var arena: Entity = world.entities.filter(func(e: Entity) -> bool: return e.type == "arena")[0]
				world.players[0].place(arena.rect.get_center() + Vector2(-arena.rect.size.x * 0.3, arena.rect.size.y * 0.3), false)
				for i in 240:
					await get_tree().physics_frame
					if world.boss_intro > 0.0:
						break
				for i in 20:
					await get_tree().physics_frame
				get_viewport().get_texture().get_image().save_png(out + "/boss_%s_intro_start.png" % lv)
				for i in 60:
					await get_tree().physics_frame
				get_viewport().get_texture().get_image().save_png(out + "/boss_%s_intro.png" % lv)
				world.boss_intro = 0.02
				for i in 100:
					await get_tree().physics_frame
				get_viewport().get_texture().get_image().save_png(out + "/boss_%s_fight.png" % lv)
				world.queue_free()
				await get_tree().process_frame
			Session.levels_override.clear()
		elif w == "trails":
			# every trail at once, streaming back as if worn running right: in a level, then on the world map
			var kinds: Array = MapMenus.TRAILS.keys()
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 2})
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			world.camera.set_process(false)
			world.camera.set_physics_process(false)
			world.camera.zoom = Vector2.ONE * 0.9
			var origin := world.camera.get_screen_center_position() + Vector2(-1000, -520)
			for k in kinds.size():
				var t := Trail.new(kinds[k], 2)
				t.preview_speed = 260.0
				t.frame_source = func() -> Array:
					var fr := SpriteLibrary.crop("run", 2, Rect2(26, 28, 76, 90))
					return [fr.atlas, fr.region, Vector2(76, 90), false, Vector2(0, -39)]
				t.position = origin + Vector2((k % 3) * 690 + 600, (k / 3) * 170 + 150)
				world._fx.add_child(t)
				var l := Hud.pixel_label(24)
				l.text = str(MapMenus.TRAILS[kinds[k]][0])
				l.position = t.position + Vector2(20, -20)
				world._fx.add_child(l)
			for i in 100:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/trails_level.png")
			Session.levels_override.clear()
			world.queue_free()
			await get_tree().process_frame
			Session.map_path = "res://maps/world_1.json"
			for round in 2:
				var n := mini(9, kinds.size() - round * 9)
				Session.roster.clear()
				Session.owned = {}
				for i in n:
					var kind: String = kinds[round * 9 + i]
					Session.roster.append({slot = i, device = 100 + i, color = i * 2})
					Session.owned[i] = {"hats": [], "trails": [kind], "trail": kind}
				var m = load("res://scenes/map.tscn").instantiate()
				get_tree().root.add_child(m)
				for i in 60:
					await get_tree().physics_frame
				var base: Vector3 = m.players[0].global_position + Vector3(-4.0, 0.0, -2.0)
				for f in 55:
					for i in n:
						var p: MapPlayer = m.players[i]
						p.global_position = base + Vector3((i % 3) * 3.2 + f * 0.09, 0.0, (i / 3) * 1.8)
						p.velocity = Vector3.ZERO
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/trails_map_%d.png" % round)
				m.queue_free()
				await get_tree().process_frame
		elif w == "storage":
			# the inventory: the NSMBW-style power-ups (picking, then choosing a friend), then each other tab
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			for i in 4:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 3, 6, 9][i], hat = [-1, 2, 5, 9][i]})
			Session.wallets = {0: 260}
			Session.storage = {0: ["star", "wings", "speed", "blaster", "jump"]}
			Session.next_powers = {1: ["speed"]}
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			m._open_menu(MapMenus.Inventory.new(m, 0))
			m._menu.sel = 1
			m._draw_map_menu()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/storage.png")
			m._menu.stage = MapMenus.Inventory.Stage.GIVE
			m._menu.target = 2
			m._draw_map_menu()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/storage_give.png")
			# the other tabs, the cursor on something to try on
			m._menu.stage = MapMenus.Inventory.Stage.PICK
			for v in [0, 2, 5, 9, 12, 17, 21, 26, 30, 33, 36]:  # a collection of pets, some following
				Session.add_pet(0, v)
			Session.set_pets_on(0, [0, 9, 21, 30])
			for t in [[1, 18, "looks"], [2, 6, "hats"], [3, 2, "trails"], [3, 11, "trails_confetti"], [3, 18, "trails_afterimage"],
					[4, 4, "pets"]]:
				m._menu.tab = t[0]
				m._menu.sel = t[1]
				m._draw_map_menu()
				for i in 20:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/inventory_%s.png" % t[2])
			if what.has("hat_sheet"):  # every hat on the try-on figure, one shot each
				m._menu.tab = MapMenus.Inventory.Tab.HATS
				for h in Hats.count():
					m._menu.sel = h + 1
					m._draw_map_menu()
					for i in 4:
						await get_tree().process_frame
					get_viewport().get_texture().get_image().save_png(out + "/hat_%02d.png" % h)
			m.queue_free()
			await get_tree().process_frame
		elif w == "opening":
			# a fresh save's opening on World 1's map: the sweep down from high above, then the end of it
			Session.map_path = "res://maps/world_1.json"
			Session.seen_maps.erase("opening")
			Session.stats = {}
			Session.skip_intros = false
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			var at := 0
			for f in [30, 120, 120, 120]:  # (frames 30, 150, 270 - near its end - and 390, after it)
				for i in f:
					await get_tree().physics_frame
				at += f
				get_viewport().get_texture().get_image().save_png(out + "/opening_%03d.png" % at)
			Session.skip_intros = true
			m.queue_free()
			await get_tree().process_frame
		elif w.begins_with("intro:"):
			# a world map's arrival cutscene: the sweep, then the boss teaser
			Session.map_path = "res://" + w.substr(6)
			Session.seen_maps.erase(Session.map_path)
			Session.skip_intros = false
			Session.roster.clear()
			for i in 3:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			var base := w.substr(6).get_file().get_basename()
			for i in 80:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/" + base + "_intro_sweep.png")
			for i in 140:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/" + base + "_intro_boss.png")
			Session.skip_intros = true
			m.queue_free()
			await get_tree().process_frame
		elif w == "lobby_hats":
			# three local players in the lobby wearing hats (one of them ready, so walking)
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			var devs := [InputHub.KB_A, InputHub.KB_B, 0]
			for i in devs.size():
				Net.lobby_input(devs[i], Net.JOIN)
				Net.lobby_input(devs[i], Net.HAT, [4, 5, 13][i])
			Net.lobby_input(devs[2], Net.READY)
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lobby_hats.png")
			for d in devs:
				Net.lobby_input(d, Net.BACK)
				Net.lobby_input(d, Net.BACK)
			lb.queue_free()
			await get_tree().process_frame
		elif w == "look_editor":
			# P2's look editor over the lobby: Silver picked, then made a glowing pink metal
			var lb = load("res://scenes/lobby.tscn").instantiate()
			get_tree().root.add_child(lb)
			for i in 10:
				await get_tree().process_frame
			var devs := [InputHub.KB_A, InputHub.KB_B, 0]
			for d in devs:
				Net.lobby_input(d, Net.JOIN)
			lb._open_look_editor(1, devs[1])
			var ed: LookEditor = lb._look_editor
			ed._choose(18)
			ed.sel = LookEditor.Row.LOOKS
			ed._mark()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/look_editor_silver.png")
			ed._wheel.color = Color(1.0, 0.3, 0.7)
			ed._on_wheel(Color(1.0, 0.3, 0.7))
			ed._sliders[LookEditor.Row.ROUGH].value = 0.2
			ed._sliders[LookEditor.Row.GLOW].value = 0.4
			ed._name.text = "Hot Chrome"
			ed.look.name = "Hot Chrome"
			ed.sel = LookEditor.Row.SAVE
			ed._mark()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/look_editor_custom.png")
			ed._close()
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/look_editor_lobby.png")
			for d in devs:
				Net.lobby_input(d, Net.BACK)
			lb.queue_free()
			await get_tree().process_frame
		elif w.begins_with("ride:"):
			# ride:<theme> - close up of two riders on the theme's mount: one standing, one jumping and
			# holding jump (flutter, flaps, hover...); in pirate the second one swims in a pool instead
			var th := w.substr(5)
			var d := Level.blank(26, 14, th)
			var swim := th == "pirate"
			if swim:
				var rows: Array = d.tiles
				for y in range(11, 14):
					rows[y] = rows[y].substr(0, 14) + "~~~~~" + rows[y].substr(19)
			d.entities = [{"type": "mount", "x": 9, "y": 10}, {"type": "mount", "x": 16 if swim else 13, "y": 10}]
			d.spawn = [2, 10]
			Session.editor_level = d
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = i * 3})
			var hold := {"jump": false}
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(s: int, _t: int) -> Vector3:
				return Vector3(0, 0, InputFrame.JUMP if s == 1 and hold.jump else 0)
			get_tree().root.add_child(world)
			for i in 20:
				await get_tree().physics_frame
			var mounts := world.entities.filter(func(e: Entity) -> bool: return e.type == "mount")
			for i in 2:
				world.players[i].place(Vector2(mounts[i].position.x, 9 * 64 - 160), false)
				world.players[i].invuln = 999.0
			for i in 90:
				await get_tree().physics_frame
			hold.jump = not swim
			for i in 40:
				await get_tree().physics_frame
			await get_tree().process_frame
			var mid: Vector2 = get_viewport().get_canvas_transform() * ((world.players[0].global_position + world.players[1].global_position) * 0.5)
			var img := get_viewport().get_texture().get_image()
			var r := Rect2i(Vector2i(mid) - Vector2i(320, 200), Vector2i(640, 360)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
			img = img.get_region(r)
			img.resize(r.size.x * 2, r.size.y * 2, Image.INTERPOLATE_NEAREST)
			img.save_png(out + "/ride_" + th + ".png")
			Session.editor_level = {}
			world.queue_free()
			await get_tree().process_frame
		elif w.begins_with("zoo"):
			# the newer enemies lined up in a real stage (zoo or zoo:<theme>)
			var d := Level.blank(44, 14, w.substr(4) if w.length() > 4 else "meadow")
			var rows: Array = d.tiles
			rows[2] = "#".repeat(44)  # a ceiling for the spider
			var ents: Array = []
			for e in [["charger", 6, 10], ["bomber", 9, 10], ["splitter", 12, 10], ["mole", 15, 10], ["puffer", 18, 10],
					["mimic", 21, 7], ["jelly", 24, 9], ["spider", 27, 3], ["diver", 30, 5], ["dropper", 34, 4]]:
				ents.append({"type": e[0], "x": e[1], "y": e[2]})
			d.entities = ents
			d.spawn = [2, 10]
			Session.editor_level = d
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 20:
				await get_tree().physics_frame
			world.players[0].place(Vector2(20.5 * 64, 10 * 64), true)
			world.players[0].invuln = 999.0  # (the camera follows the player: stand in the middle, untouchable)
			for i in 40:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/zoo.png")
			Session.editor_level = {}
			world.queue_free()
			await get_tree().process_frame
		elif w == "showcase":
			# the editors' newer pieces: tiles, things and the jump guide; grounds and props in 3D
			var ed = load("res://scenes/editor.tscn").instantiate()
			get_tree().root.add_child(ed)
			for i in 10:
				await get_tree().process_frame
			ed._open_dict(Level.blank(40, 14), "")
			var lvl: Level = ed.level
			for x in range(4, 9):
				lvl.set_ch(x, 11, "I")
			for x in range(10, 14):
				lvl.set_ch(x, 11, ">")
			lvl.set_ch(15, 11, "N")
			lvl.set_ch(16, 11, "N")
			for x in range(18, 22):
				lvl.set_ch(x, 7, "X")
			for y in range(6, 11):
				lvl.set_ch(23, y, "|")
			for x in range(24, 28):
				lvl.set_ch(x, 6, "#")
			for t in [["fan", 30], ["bumper", 33], ["pswitch", 35], ["saw", 37], ["heart", 26], ["scenery", 2]]:
				ed._set_tool("e:" + t[0])
				ed._press_left(Vector2i(t[1], 10 if t[0] != "heart" else 5), false)
				ed._release_left(Vector2i(t[1], 10))
			ed.selected = -1
			ed._refresh_previews()
			ed._show_inspector()
			ed.show_jump = true
			ed.hover = Vector2i(9, 10)
			ed.cam.position = Vector2(20 * 64, 8 * 64)
			ed.cam.zoom = Vector2(0.62, 0.62)
			ed._search.text = "ice"
			ed._filter_palette("ice")
			ed.overlay.queue_redraw()
			for i in 15:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/showcase_level.png")
			ed.queue_free()
			await get_tree().process_frame
			var we = load("res://scenes/world_editor.tscn").instantiate()
			get_tree().root.add_child(we)
			for i in 10:
				await get_tree().process_frame
			we._open_dict(MapData.blank(14, 10, "meadow"), "")
			var m: MapData = we.map
			var gs := ["a", "f", "m", "t", "l", "y"]
			for z in range(1, 9):
				for x in range(1, 13):
					m.set_ground(x, z, gs[int(x / 2) % gs.size()])
			var props := ["palm", "bush", "cactus", "mushroom", "crystal", "fence", "lamp", "grave", "sign", "tree"]
			for i in props.size():
				m.props.append({"type": props[i], "cell": [2 + i, 4 + (i % 2) * 2], "text": "Hello!"})
			we._changed()
			we._set_preview(2)
			for i in 30:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/showcase_map.png")
			we.queue_free()
			await get_tree().process_frame
		elif w == "toasts":
			# the notification cards: a stack at the top, a long one wrapping, then
			# one too many (the oldest folds away) with the goal countdown showing
			Session.levels_override.assign(["res://levels/w2_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 200:  # past the title card
				await get_tree().physics_frame
			var hud: Hud = world.hud
			hud.flash("Rescued a friend! (1 / 3)", 9.0, Art.icon("sprout_v2"), Hud.GOOD)
			hud.flash("Medal 2!", 9.0, Art.icon("medal"), Hud.GOOD)
			hud.flash("P1 reached the goal!", 9.0, Hud.portrait(0), Session.look_color(0))
			hud.flash("Grab the most coins! Bounce on heads to knock coins loose.", 9.0)
			for i in 40:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/toasts.png")
			hud.flash("Checkpoint!", 9.0, Art.icon("checkpoint"))
			hud.flash("Medal 2!", 9.0, Art.icon("medal"), Hud.GOOD)  # again: no second card
			for i in 50:
				hud.set_countdown(5.0)
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/toasts_countdown.png")
			world.queue_free()
			await get_tree().process_frame
		elif w == "carry_arc":
			# a lifted pot's throw arc (any carried thing shows one), and the editor's caged-sprout picker
			Session.levels_override.assign(["res://levels/w3_2.json"])
			Session.level_index = 0
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var pot: Entity = world.spawn("prop", world.players[0].position + Vector2(0, Tuning.FEET_Y), {"pic": 3, "kind": "carry_break"})
			world.players[0].facing = 1
			pot.lift(world.players[0])
			for i in 40:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/carry_arc.png")
			world.queue_free()
			await get_tree().process_frame
			var ed = load("res://scenes/editor.tscn").instantiate()
			get_tree().root.add_child(ed)
			for i in 10:
				await get_tree().process_frame
			ed.level.entity_defs.append({"type": "captive", "x": 12, "y": 10, "sprout": 21})
			ed.selected = ed.level.entity_defs.size() - 1
			ed.cam.position = Vector2(12 * 64, 9 * 64)
			ed._refresh_previews()
			ed._show_inspector()
			for i in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/editor_cage.png")
			ed.queue_free()
			await get_tree().process_frame
		elif w == "passing":
			# the passing helpers (P1 carries P2, P3 has hands up ahead) and the Controls page
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			for i in 3:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(s: int, t: int) -> Vector3: return Vector3(0, 0, InputFrame.GRAB if s == 2 and t > 60 else 0)
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var base := world.players[0].position
			world.players[2].place(base + Vector2(420, 0), false)
			Stacking.attach(world.players[1], world.players[0], 0.0)
			for i in 150:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/passing.png")
			# alone: the plain throw's path, then holding up for the high one
			world.input_provider = func(s: int, _t: int) -> Vector3: return Vector3(0, -1 if s == 0 and _t % 400 > 200 else 0, 0)
			world.players[2].place(base + Vector2(-600, 0), false)
			for i in 30:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/throw_path.png")
			world._pause(0)
			world._controls_open = true
			world._draw_pause()
			for i in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/controls_page.png")
			world._controls_open = false
			world._settings_open = true
			world._settings_sel = 0
			world._draw_pause()
			for i in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/settings_colour.png")
			world.queue_free()
			await get_tree().process_frame
		elif w == "hud":
			# the stage HUD in the pixel font: title card, tally, player cards, a menu panel
			Session.levels_override.assign(["res://levels/w2_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			for i in 4:
				Session.roster.append({slot = i, device = 100 + i, color = i * 3})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 70:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/hud.png")
			world.hud.show_panel("Paused", ["Resume", "Restart level", "Back to the map"], 0)
			for i in 5:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/hud_panel.png")
			world.queue_free()
			await get_tree().process_frame
		elif w == "minigames":
			# The Floor Is Lava while it's molten, then Dodgeball mid-throw
			for path in ["res://levels/minigames/lava.json", "res://levels/minigames/dodgeball.json"]:
				Session.levels_override.assign([path])
				Session.level_index = 0
				Session.roster.clear()
				for i in 4:
					Session.roster.append({slot = i, device = 100 + i, color = i * 3})
				var world: World = load("res://scenes/world.tscn").instantiate()
				world.input_provider = func(s: int, t: int) -> Vector3: return Vector3(1.0 if s % 2 == 0 else -1.0, 0, (InputFrame.GRAB if (t / 20 + s) % 3 == 0 else 0) | (InputFrame.JUMP if (t / 25 + s) % 4 == 0 else 0))
				get_tree().root.add_child(world)
				for i in 160:
					await get_tree().physics_frame
				if world.minigame.mode == "lava":  # everyone partway up the tower, the lava coming
					var fl: float = world.minigame.floor_y
					for i in world.players.size():
						var spot: Vector2 = [Vector2(6, 9), Vector2(11, 12), Vector2(5, 15), Vector2(12, 18)][i % 4]
						world.players[i].place(Vector2((spot.x + 0.5) * Level.TILE, fl - spot.y * Level.TILE - Tuning.FEET_Y - 2.0), false)
					world.minigame.lava_t = 9.0
					world.minigame.lava_y = fl - 6.0 * Level.TILE
				for i in 6:
					await get_tree().physics_frame
				await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png(out + "/" + path.get_file().get_basename() + ".png")
				world.queue_free()
				await get_tree().process_frame
		elif w == "achievements":
			# the Achievements screen (half of them earned, in memory only), then hats on players in a level
			Session.persist = false
			var keep: Dictionary = Achievements.done.duplicate()
			for i in Achievements.LIST.size():
				if i % 2 == 0:
					Achievements.done[Achievements.LIST[i][0]] = true
			var scr = load("res://scenes/achievements.tscn").instantiate()
			get_tree().root.add_child(scr)
			for i in 20:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/achievements.png")
			scr.queue_free()
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			for i in 6:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2, hat = [0, 5, 2, 7, 16, 19][i]})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(s: int, t: int) -> Vector3: return Vector3(1.0 if t > 120 and s % 2 == 0 else 0.0, 0, InputFrame.JUMP if t > 150 and (t / 30 + s) % 4 == 0 else 0)
			get_tree().root.add_child(world)
			for i in 200:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/hats_level.png")
			world.queue_free()
			Achievements.done = keep
			await get_tree().process_frame
		elif w == "join":
			# someone drops in: beamed down onto the map, then into a level
			Session.map_path = "res://maps/world_1.json"
			Session.map_return = {}
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = i * 3})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			m.drop_in(150)
			for i in 12:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/join_map.png")
			m.queue_free()
			await get_tree().process_frame
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.roster.resize(2)
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 150:
				await get_tree().physics_frame
			world.drop_in(151)
			for i in 10:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/join_level.png")
			for i in 60:
				await get_tree().physics_frame
			world.drop_out(1)  # P2 beams out (and P3 becomes P2)
			for i in 9:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/leave_level.png")
			world.queue_free()
			await get_tree().process_frame
		elif w.begins_with("beam:"):
			# fast travel: P1 presses RB; shots while beaming out and while beaming down
			Session.map_path = "res://" + w.substr(5)
			Session.map_return = {}
			Session.roster.clear()
			for i in 4:  # red, blue, purple, cyan: every beam should be its player's colour
				Session.roster.append({slot = i, device = 100 + i, color = [0, 2, 7, 8][i]})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(s: int, t: int) -> Vector3: return Vector3(0, 0, InputFrame.NEXT if s == 0 and t == 60 else 0)
			get_tree().root.add_child(m)
			while m.tick < 60 + 20:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/beam_out.png")
			while m.tick < 60 + m.BEAM_OUT + m.BEAM_FLY + 10:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/beam_in.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "swim":
			# swimming in a level (a pool dug into 1-1): floating and paddling at the top, then diving under;
			# and in a 3D Pool on the map: floating, then diving
			var inp := {v = Vector3.ZERO}
			# the pool goes into the level's own data (a stage's collision is built when it loads), as a playtest
			var lvd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://levels/w1_1.json"))
			var sp: Array = lvd.get("spawn", [2, 10])
			var floor_row := int(sp[1]) + 1
			var trows: Array = lvd.tiles
			for y in range(floor_row, floor_row + 3):
				var r: String = trows[y]
				trows[y] = r.substr(0, int(sp[0]) + 2) + "w".repeat(14) + r.substr(int(sp[0]) + 16)
			Session.editor_level = lvd
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 2})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _t: int) -> Vector3: return inp.v
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var sc := Vector2i(int(sp[0]), floor_row)
			world.players[0].place(Vector2((sc.x + 8) * Level.TILE, (sc.y + 2) * Level.TILE), false)
			for i in 150:
				await get_tree().physics_frame
			inp.v = Vector3(1, 0, 0)
			for i in 24:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/swim_2d_surface.png")
			inp.v = Vector3(1, 1, 0)
			for i in 30:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/swim_2d_dive.png")
			world.queue_free()
			Session.editor_level = {}
			await get_tree().process_frame
			var md := MapData.blank(14, 10, "meadow")
			var g_rows: Array = md.ground
			var h_rows: Array = md.height
			for z in range(3, 7):
				g_rows[z] = str(g_rows[z]).substr(0, 5) + "wwww" + str(g_rows[z]).substr(9)
			for z in range(10):
				h_rows[z] = "2".repeat(14)
			md.ground = g_rows
			md.height = h_rows
			md.nodes = [{"id": "start", "type": "start", "cell": [3, 5]}]
			var f := FileAccess.open("user://pool_capture.json", FileAccess.WRITE)
			f.store_string(JSON.stringify(md))
			f.close()
			Session.map_path = "user://pool_capture.json"
			Session.map_return = {}
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return inp.v
			inp.v = Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 40:
				await get_tree().physics_frame
			m.players[0].global_position = Vector3(7.0 * MapData.CELL, 2 * MapData.STEP + 0.6, 4.5 * MapData.CELL)
			m.players[0].velocity = Vector3.ZERO
			for i in 120:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/swim_3d_surface.png")
			inp.v = Vector3(0, 0, InputFrame.CROUCH)
			for i in 30:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/swim_3d_dive.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "map_foes":
			# enemies on the 3D map facing the player as the camera sees it: one each side, and a thrower
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			var right: Vector3 = m.enemies._camera_right()
			var fwd := right.cross(Vector3.UP)
			for spot in [[ "mummy", right * 3.0], ["skeleton", -right * 3.0], ["thrower", fwd * 4.0 + right * 1.5]]:
				var at: Vector3 = me.global_position + spot[1]
				at.y = me.global_position.y - MapPlayer.FEET
				var node := MapEnemies.make_sprite(str(spot[0]), m.map.theme)
				m.add_child(node)
				var foe = m.enemies.spawn(str(spot[0]), at, node, {})
				foe.speed = 0.0
			for i in 50:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_foes.png")
			me.velocity.y = 14.0  # a big jump: looking down on them
			for i in 32:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_foes_above.png")
			m.queue_free()
			await get_tree().process_frame
		elif w.begins_with("model_motion:"):
			# one model's animation as a strip: copies in a row, each a moment later, its sprite's frames above
			# model_motion:<type[/skin]>:<anim>:<copies>:<seconds (a non-looping one)>:<name>
			var bits := w.split(":")
			var tk := bits[1].split("/")
			var skin := tk[1] if tk.size() > 1 else ""
			var an := bits[2]
			var copies := int(bits[3])
			var span_s := float(bits[4])
			var stage := Node3D.new()
			get_tree().root.add_child(stage)
			var env := WorldEnvironment.new()
			env.environment = Environment.new()
			env.environment.background_mode = Environment.BG_COLOR
			env.environment.background_color = Color("#5a5a6e")
			stage.add_child(env)
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = Vector3(-55, -30, 0)
			stage.add_child(sun)
			var probe := MapEnemies.make_sprite(tk[0], "meadow", skin)
			var sheet := str(probe.get_meta(&"sheet"))
			var key := tk[0] if BossModel.has_model(tk[0]) else sheet
			var sf := probe.sprite_frames
			var loop := sf.get_animation_loop(an)
			var count := sf.get_frame_count(an)
			var period := float(count) / maxf(sf.get_animation_speed(an), 0.01)
			var size := Art.sprite_size(sheet) * MapEnemies.PIXEL
			var gap := maxf(size.x, size.y * 0.8) * 1.15
			for i in copies:
				var x := (float(i) - float(copies - 1) * 0.5) * gap
				var model := BossModel.new(key)
				stage.add_child(model)
				model.position = Vector3(x, 0.0, 0.0)
				model.face_now(Vector3(1, 0, 0.45).normalized())
				var t := (float(i) / float(copies)) * period if loop else float(i) / float(maxi(copies - 1, 1)) * span_s
				model.play(an, 0.0)
				model.play(an, t, fmod(t / period, 1.0) if loop else -1.0, period)
			for j in count:
				var spr := MapEnemies.make_sprite(tk[0], "meadow", skin)
				stage.add_child(spr)
				spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				spr.position = Vector3((float(j) - float(count - 1) * 0.5) * gap, size.y * 1.25, 0.0)
				spr.animation = an
				spr.frame = j
				spr.pause()
			probe.free()
			var cam := Camera3D.new()
			stage.add_child(cam)
			var wide := float(copies) * gap
			cam.position = Vector3(0, size.y * 1.1 + wide * 0.1, wide * 0.46)
			cam.look_at(Vector3(0, size.y * 0.95, 0))
			cam.current = true
			for i in 4:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/motion_%s.png" % bits[5])
			stage.queue_free()
			await get_tree().process_frame
		elif w.begins_with("model_stage:"):
			# 3D models on a plain stage, each with its sprite beside it: model_stage:<type[/skin],...>:<anim,...>:<name>
			var bits := w.split(":")
			var list := bits[1].split(",")
			var anims := bits[2].split(",")
			var stage := Node3D.new()
			get_tree().root.add_child(stage)
			var env := WorldEnvironment.new()
			env.environment = Environment.new()
			env.environment.background_mode = Environment.BG_COLOR
			env.environment.background_color = Color("#5a5a6e")
			env.environment.ambient_light_color = Color(0.7, 0.7, 0.75)
			stage.add_child(env)
			var sun := DirectionalLight3D.new()
			sun.rotation_degrees = Vector3(-55, -30, 0)
			sun.shadow_enabled = true
			stage.add_child(sun)
			var floor_mesh := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(60, 30)
			floor_mesh.mesh = plane
			var fm := StandardMaterial3D.new()
			fm.albedo_color = Color("#6a8a5a")
			floor_mesh.material_override = fm
			stage.add_child(floor_mesh)
			var gap := 2.4
			var posed: Array = []
			var tallest := 0.0
			for i in list.size():
				var tk := list[i].split("/")
				var skin := tk[1] if tk.size() > 1 else ""
				var sprite := MapEnemies.make_sprite(tk[0], "meadow", skin)
				stage.add_child(sprite)
				var key := tk[0] if BossModel.has_model(tk[0]) else str(sprite.get_meta(&"sheet"))
				var x := (float(i) - float(list.size() - 1) * 0.5) * gap
				var lift := float(MapEnemies.FLOATS.get(tk[0], 0.0)) * 0.3
				sprite.position = Vector3(x + 0.55, lift, 0.0)
				sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				var an := anims[mini(i, anims.size() - 1)]
				sprite.play(an)
				var model := BossModel.new(key)
				stage.add_child(model)
				model.position = Vector3(x - 0.45, lift, 0.0)
				model.face_now(Vector3(0.55, 0, 1).normalized())
				posed.append([model, an])
				tallest = maxf(tallest, Art.sprite_size(str(sprite.get_meta(&"sheet"))).y * MapEnemies.PIXEL + lift)
			var cam := Camera3D.new()
			stage.add_child(cam)
			var span := maxf(float(list.size()) * gap, tallest * 2.4)
			cam.fov = 40.0
			cam.position = Vector3(0, tallest * 0.5 + span * 0.36, span * 0.48)
			cam.look_at(Vector3(0, tallest * 0.45, 0))
			cam.current = true
			for i in 30:
				for pz: Array in posed:
					(pz[0] as BossModel).play(str(pz[1]), 1.0 / 60.0)
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/stage_%s.png" % bits[3])
			stage.queue_free()
			await get_tree().process_frame
		elif w.begins_with("enemy_lineup:"):
			# enemies' 3D models in a row, each with its sprite beside it: enemy_lineup:<type[/skin],...>:<anim,...>:<name>
			var bits := w.split(":")
			var list := bits[1].split(",")
			var anims := bits[2].split(",")
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			me.visible = false
			if me.rig != null:
				me.rig.visible = false
			m.hud.visible = false
			var right: Vector3 = m.enemies._camera_right()
			var fwd := right.cross(Vector3.UP)
			var gap := 2.2
			var base: Vector3 = me.global_position + right * 3.0
			var posed: Array = []
			var tallest := 0.0
			for i in list.size():
				var tk := list[i].split("/")
				var skin := tk[1] if tk.size() > 1 else ""
				var at: Vector3 = base + right * (float(i) - float(list.size() - 1) * 0.5) * gap
				at.y = m.map.height_at(m.map.cell_of(at).x, m.map.cell_of(at).y) * MapData.STEP
				var node := MapEnemies.make_sprite(tk[0], m.map.theme, skin)
				m.add_child(node)
				var foe: MapEnemies.Foe = m.enemies.spawn(tk[0], at, node, {})
				foe.speed = 0.0
				m.enemies.foes.erase(foe)
				var an := anims[mini(i, anims.size() - 1)]
				node.play(an)
				var twin := MapEnemies.make_sprite(tk[0], m.map.theme, skin)
				m.add_child(twin)
				twin.position = foe.at + right * 1.15
				twin.play(an)
				posed.append([foe, an])
				tallest = maxf(tallest, Art.sprite_size(str(node.get_meta(&"sheet"))).y * MapEnemies.PIXEL + float(MapEnemies.FLOATS.get(tk[0], 0.0)))
			var cam := Camera3D.new()
			m.add_child(cam)
			var mid: Vector3 = base + right * 0.55 + Vector3.UP * tallest * 0.45
			mid.y = (posed[0][0] as MapEnemies.Foe).at.y + tallest * 0.5
			var span := float(list.size()) * gap
			cam.position = mid + fwd * span * 0.36 + Vector3.UP * span * 0.1
			cam.look_at(mid)
			cam.current = true
			for i in 40:
				for pz: Array in posed:
					var foe: MapEnemies.Foe = pz[0]
					if foe.model != null:
						foe.model.position = foe.at
						foe.model.face((fwd + right * 0.5).normalized(), 1.0 / 60.0)
						foe.model.play(str(pz[1]), 1.0 / 60.0)
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/lineup_%s.png" % bits[3])
			m.queue_free()
			await get_tree().process_frame
		elif w.begins_with("prop_lineup:"):
			# pets', mounts' and NPCs' 3D models (PropModels) in rows, each with its sprite beside it:
			# prop_lineup:<key,...>:<anim>:<name>[:<per row>]   (key: pet_<n>, mount_<kind>, guide_<skin>, helper, cage, sign)
			var bits := w.split(":")
			var list := bits[1].split(",")
			var per_row := int(bits[4]) if bits.size() > 4 else list.size()
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			me.visible = false
			if me.rig != null:
				me.rig.visible = false
			m.hud.visible = false
			var right: Vector3 = m.enemies._camera_right()
			var fwd := right.cross(Vector3.UP)
			var small := list[0].begins_with("pet_")
			var gap := 0.95 if small else 2.5
			var base: Vector3 = me.global_position + right * 3.0
			var models: Array = []
			var rows := ceili(float(list.size()) / float(per_row))
			for i in list.size():
				var key := list[i]
				var col := i % per_row
				var row := i / per_row
				var at: Vector3 = base + right * (float(col) - float(per_row - 1) * 0.5) * gap - fwd * float(row) * gap * 1.3
				at.y = m.map.height_at(m.map.cell_of(at).x, m.map.cell_of(at).y) * MapData.STEP
				var bm := BossModel.new(key)
				m.add_child(bm)
				bm.position = at
				bm.face_now((fwd + right * 0.6).normalized() if small or not key.begins_with("mount_") else (right + fwd * 0.3).normalized())
				models.append(bm)
				var sheet := "sprout_v" + key.substr(4) if key.begins_with("pet_") else key
				var twin := AnimatedSprite3D.new()
				twin.sprite_frames = Art.frames(sheet)
				twin.pixel_size = 0.012 if small else 0.02
				twin.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				twin.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				twin.offset = Vector2(0, Art.sprite_size(sheet).y * 0.5)
				m.add_child(twin)
				twin.position = at + right * gap * 0.42
			var cam := Camera3D.new()
			m.add_child(cam)
			var span := float(per_row) * gap
			var mid: Vector3 = base - fwd * float(rows - 1) * gap * 0.65 + Vector3.UP * (0.12 if small else 0.3)
			mid.y = (models[0] as Node3D).position.y + (0.12 if small else 0.3)
			cam.position = mid + fwd * maxf(span, float(rows) * gap * 1.3) * 0.42 + Vector3.UP * span * 0.2
			cam.look_at(mid)
			cam.current = true
			for i in 40:
				for bm: BossModel in models:
					bm.play(bits[2] if bits[2] in bm.anims() else "idle", 1.0 / 60.0)
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/props_%s.png" % bits[3])
			m.queue_free()
			await get_tree().process_frame
		elif w.begins_with("boss_closeup:"):
			# one boss's 3D model up close, its sprite beside it to compare: boss_closeup:<type>:<anim>
			var bits := w.split(":")
			var type := bits[1]
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			me.invuln = 999.0
			var right: Vector3 = m.enemies._camera_right()
			var fwd := right.cross(Vector3.UP)
			var size := Art.sprite_size(MapEnemies.sheet_of(type, m.map.theme)) * MapEnemies.PIXEL
			var at: Vector3 = me.global_position + right * 5.0
			at.y = m.map.height_at(m.map.cell_of(at).x, m.map.cell_of(at).y) * MapData.STEP
			me.visible = false
			if me.rig != null:
				me.rig.visible = false
			m.hud.visible = false
			var node := MapEnemies.make_sprite(type, m.map.theme)
			m.add_child(node)
			var foe: MapEnemies.Foe = m.enemies.spawn(type, at, node, {})
			foe.speed = 0.0
			foe.dir = (fwd + right * 0.45).normalized()
			node.play(bits[2])
			var twin := MapEnemies.make_sprite(type, m.map.theme)  # the sprite, to compare
			m.add_child(twin)
			twin.position = foe.at + right * (size.x * 0.75 + 0.6)
			twin.play(bits[2])
			var cam := Camera3D.new()
			m.add_child(cam)
			var mid: Vector3 = foe.at + Vector3.UP * size.y * 0.5 + right * (size.x * 0.38 + 0.3)
			var big := size.x > 6.0
			var span := maxf(size.x, size.y)
			cam.position = mid + fwd * span * (0.95 if big else 1.45) + Vector3.UP * span * (0.3 if big else 0.45)
			cam.look_at(mid)
			cam.current = true
			m.enemies.foes.erase(foe)  # (out of the fight: posed by hand, standing still for the shot)
			for i in 40:
				if foe.model != null:
					foe.model.position = foe.at
					foe.model.face(foe.dir, 1.0 / 60.0)
					foe.model.play(bits[2], 1.0 / 60.0)
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/closeup_%s_%s.png" % [type, bits[2]])
			m.queue_free()
			await get_tree().process_frame
		elif w.begins_with("boss_models:"):
			# bosses as 3D models, standing still beside P1 in the animations named:
			# boss_models:<type,type,...>:<anim,anim,...>[:<distance>]
			var bits := w.split(":")
			var types := bits[1].split(",")
			var anims := bits[2].split(",")
			var dist := float(bits[3]) if bits.size() > 3 else 4.0
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			me.invuln = 999.0
			var right: Vector3 = m.enemies._camera_right()
			var fwd := right.cross(Vector3.UP)
			var made: Array = []
			for i in types.size():
				var k := float(i) - float(types.size() - 1) * 0.5
				var at: Vector3 = me.global_position + right * k * dist - fwd * 1.5
				at.y = m.map.height_at(m.map.cell_of(at).x, m.map.cell_of(at).y) * MapData.STEP
				var node := MapEnemies.make_sprite(types[i], m.map.theme)
				m.add_child(node)
				var foe: MapEnemies.Foe = m.enemies.spawn(types[i], at, node, {})
				foe.ai = MapEnemies.AI.WALK  # (held still: the capture shows the model, not the fight)
				foe.speed = 0.0
				foe.dir = (right * -1.0 + fwd * 0.6).normalized() if i % 2 == 0 else (right + fwd * 0.6).normalized()
				node.play(anims[mini(i, anims.size() - 1)])
				made.append(foe)
			for i in 40:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/boss_models_%s.png" % types[0])
			m.queue_free()
			await get_tree().process_frame
		elif w == "foe_fx":
			# the 3D enemies' effects: a spin shoving a ring of them back (reeling, stars), a stomp flattening one
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			me.invuln = 999.0
			var ring: Array = []
			for k in 5:
				var a := TAU * k / 5.0
				var at: Vector3 = me.global_position + Vector3(cos(a), 0, sin(a)) * 1.6
				at.y = m.map.height_at(m.map.cell_of(at).x, m.map.cell_of(at).y) * MapData.STEP
				var type: String = ["spiky", "walker", "charger", "hopper", "skeleton"][k]
				var node := MapEnemies.make_sprite(type, m.map.theme)
				m.add_child(node)
				var foe: MapEnemies.Foe = m.enemies.spawn(type, at, node, {})
				foe.speed = 0.0
				ring.append(foe)
			for i in 20:
				await get_tree().physics_frame
			me.spin_t = Tuning.SPIN_TIME
			for i in 9:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/foe_fx_spin.png")
			var w2: MapEnemies.Foe = ring[1]
			m.enemies._stomp(w2, me)
			for i in 10:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/foe_fx_stomp.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "map_bosses":
			# bosses on the 3D map mid-pattern: the Blob King hopping, the Captain firing, the Mothership beaming
			Session.map_path = "res://maps/world_1.json"
			Session.roster.clear()
			Session.roster.append({slot = 0, device = 100, color = 0})
			var m = load("res://scenes/map.tscn").instantiate()
			m.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(m)
			for i in 60:
				await get_tree().physics_frame
			var me: MapPlayer = m.players[0]
			var right: Vector3 = m.enemies._camera_right()
			var fwd := right.cross(Vector3.UP)
			var made := {}
			for spot in [["boss_blob", right * 5.0 + fwd * 2.0], ["boss_captain", -right * 4.5 + fwd * 2.0],
					["boss_ufo", fwd * 6.0]]:
				var at: Vector3 = me.global_position + spot[1]
				at.y = me.global_position.y - MapPlayer.FEET
				var node := MapEnemies.make_sprite(str(spot[0]), m.map.theme)
				m.add_child(node)
				made[spot[0]] = m.enemies.spawn(str(spot[0]), at, node, {})
			var ufo: MapEnemies.Foe = made["boss_ufo"]
			ufo.phase = MapBosses.Ufo.BEAM
			ufo.timer = 30.0
			ufo.at = me.global_position + fwd * 6.0 + Vector3.UP * 3.0
			var cap: MapEnemies.Foe = made["boss_captain"]
			cap.phase = MapBosses.Captain.AIM
			cap.count2 = 9
			cap.timer = 0.3
			me.invuln = 99.0
			for i in 40:
				await get_tree().physics_frame
			made["boss_blob"].phase = MapBosses.Blob.IDLE
			made["boss_blob"].timer = 0.0
			for i in 16:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/map_bosses.png")
			m.queue_free()
			await get_tree().process_frame
		elif w.begins_with("map:"):
			var at_node := w.get_slice("@", 1) if w.contains("@") else ""  # (map:<file>@<node id>: that node's card)
			var map_file := w.get_slice("@", 0).substr(4)
			Session.map_path = "res://" + map_file
			Session.parade = {0: [0, 3, 5], 2: [1, 6]}  # show some sprouts following
			Session.roster.clear()
			for i in 6:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2})
			var m = load("res://scenes/map.tscn").instantiate()
			get_tree().root.add_child(m)
			for i in 90:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/" + map_file.get_file().get_basename() + "_map.png")
			# walk P1 onto the first level to show the info card
			if m.map.nodes.size() < 2:
				m.queue_free()
				await get_tree().process_frame
				continue
			var show: Dictionary = m.map.nodes[1]
			for n: Dictionary in m.map.nodes:
				if str(n.get("id", "")) == at_node:
					show = n
			m.players[0].global_position = m.map.cell_top(m.map.node_cell(show)) + Vector3(0, 1.0, 0)
			for i in 40:
				await get_tree().physics_frame
			await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(out + "/" + map_file.get_file().get_basename() + "_map_card.png")
			m.queue_free()
			await get_tree().process_frame
		elif w == "app_icon":
			# three players stacked in the first level, for the home screen icon (tools/make_app_icon.py)
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.skip_intros = true
			Session.roster.clear()
			for i in 3:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 2, 3][i], hat = [3, -1, 0][i]})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 30:
				await get_tree().physics_frame
			var base := world.players[0]
			base.place(world.level.spawn + Vector2(260, -20), false)
			for i in 20:
				await get_tree().physics_frame
			Stacking.attach(world.players[1], base, 0.01)
			for i in 10:
				await get_tree().physics_frame
			Stacking.attach(world.players[2], world.players[1], 0.01)
			for i in 40:
				await get_tree().physics_frame
			world.hud.visible = false
			world.camera.track([base] as Array[Player], 0.0, true)
			for i in 10:
				await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img.save_png(out + "/app_icon_scene.png")
			var at: Vector2 = get_viewport().get_canvas_transform() * (base.position + Vector2(0, -150))
			var f := FileAccess.open(out + "/app_icon_scene.txt", FileAccess.WRITE)
			f.store_string("%d %d" % [int(at.x), int(at.y)])
			f.close()
			world.queue_free()
			Session.levels_override.clear()
			await get_tree().process_frame
		elif w.begins_with("props"):
			# a level's playable decor: props:<level file> (P1 carrying a rock, a stump smashed)
			var lvl := "res://levels/%s.json" % (w.get_slice(":", 1) if w.contains(":") else "w1_1")
			Session.levels_override.assign([lvl])
			Session.level_index = 0
			Session.roster.clear()
			for i in 2:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 13][i]})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			for i in 20:
				await get_tree().physics_frame
			var carry: Entity = null
			for e in world.entities:
				if e.type == "prop" and e.kind.begins_with("carry"):
					carry = e
					break
			if carry != null:
				world.players[0].place(carry.position + Vector2(-20, 0), false)
				world.players[1].place(carry.position + Vector2(-160, 0), false)
				for i in 10:
					await get_tree().physics_frame
				carry.lift(world.players[0])
				world.camera.track(world.players, 0.0, true)
			for i in 30:
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/%s.png" % w.replace(":", "_"))
			world.queue_free()
			Session.levels_override.clear()
			await get_tree().process_frame
		elif w == "lens" or w == "lens_bubble":
			# three together and one far down the level: the lens on the edge, then (lens_bubble) their bubble
			Session.levels_override.assign(["res://levels/w1_1.json"])
			Session.level_index = 0
			Session.roster.clear()
			for i in 4:
				Session.roster.append({slot = i, device = 100 + i, color = [0, 2, 3, 13][i]})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_slot: int, _t: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			await get_tree().physics_frame
			Session.skip_intros = true
			for p in world.players:
				var x := world.level.spawn.x + 200.0 + p.slot * 60.0 + (3500.0 if p.slot == 3 else 0.0)
				p.place(Vector2(x, world.level.spawn.y - 20.0), false)
			world.camera.track(world.players, 0.0, true)
			for i in (100 if w == "lens" else 400):
				await get_tree().physics_frame
			get_viewport().get_texture().get_image().save_png(out + "/%s.png" % w)
			world.queue_free()
			Session.levels_override.clear()
			await get_tree().process_frame
		elif w.begins_with("stage:"):
			var parts := w.split(":")
			var lvl := "res://" + parts[2] if parts[1] == "res" else parts[1]
			Session.levels_override.assign([lvl])
			Session.level_index = 0
			Session.roster.clear()
			for i in 6:
				Session.roster.append({slot = i, device = 100 + i, color = i * 2})
			var world: World = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(slot: int, t: int) -> Vector3:
				var b := InputFrame.RUN if slot % 2 == 0 else 0
				if (t / 25 + slot) % 5 == 0: b |= InputFrame.JUMP
				return Vector3(1.0 if t > 20 else 0.0, 0, b)
			get_tree().root.add_child(world)
			await get_tree().physics_frame
			if parts.size() > 3 and parts[3] == "room":
				# send everyone down the bonus-room pipe
				var from := world.find_warp("bonus")
				var to := world.find_warp("bonus_room")
				for p in world.players:
					p.place(from.mouth() + Vector2(0, -Tuning.FEET_Y), false)
					world.enter_warp(p, from, to)
				for i in 60:
					await get_tree().physics_frame
			elif parts.size() > 3:
				var cx := int(parts[3])
				for p in world.players:
					var x := (cx + 0.5) * 64.0 + p.slot * 40.0
					p.place(Vector2(x, world.level.spawn.y - 20.0), false)  # same floor height as the start
				world.camera.track(world.players, 0.0, true)
			for i in 150:
				await get_tree().physics_frame
			await get_tree().process_frame
			var name := lvl.get_file().get_basename() + ("_" + parts[3] if parts.size() > 3 else "")
			get_viewport().get_texture().get_image().save_png(out + "/" + name + ".png")
			world.queue_free()
			await get_tree().process_frame
	get_tree().quit()


func _until(cond: Callable, frames: int) -> void:
	for i in frames:
		if cond.call():
			return
		await get_tree().physics_frame
