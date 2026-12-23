extends Node

## A stack of four in sync, out of step, and sprinting off, in a level and on an island, and the Collectables tab:
## to look at. Not one of run_tests' suites: it needs drawing - run it in the browser build
## (`python tools/web_bench.py --scene=res://tests/stack_look.tscn`). Keys: 1 a level, 2 an island, 3 Collectables,
## `--only=split`: two players apart on the island, teams on (names through the hills, the compasses).
## 8 the stack walks up the steepest mountainside, 9 the island again with just two, apart, teams on (then 7: they face
## each other).
## 0 the camera low, or back up. P everyone gets four pets (then 8: up the mountain with them), H onto a house's roof,
## B into a lake, swimming at its bank.
## 4 all in sync, 5 the riders leaning the other way, 6 everyone lets go.

var world
var mode := 4
var on_map := false
var t := 0
var view: Control


func _ready() -> void:
	Session.persist = false
	get_viewport().transparent_bg = false  # (the browser build starts see-through for the title's video: no sky is drawn then)
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.skip_intros = true
	Session.unlocked = 40
	var split := OS.get_cmdline_user_args().has("--only=split")
	if split:
		Session.settings["teams"] = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--players="):
			many = int(a.get_slice("=", 1))
	for i in (many if many > 0 else (2 if split else 4)):
		Session.roster.append({slot = i, device = 100 + i, color = i})
	Session.faith["fruit"] = 5
	Session.faith["scrolls"] = {"res://maps/world_1.json": 3}
	await get_tree().process_frame
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	await get_tree().create_timer(0.5).timeout
	_go(OS.get_cmdline_user_args().has("--only=map") or split)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--keys="):  # (headless: each key in turn, to see that they work)
			for ch in a.substr(7):
				await get_tree().create_timer(5.0).timeout
				var e := InputEventKey.new()
				e.keycode = OS.find_keycode_from_string(ch)
				e.pressed = true
				print("KEY ", ch)
				_unhandled_key_input(e)
			await get_tree().create_timer(5.0).timeout
			get_tree().quit()


var many := 0  # (`--players=N`: that many, each at a level of their own on the island)
var lake_i := -1


func _go(map: bool) -> void:
	on_map = map
	Session.play_path = "" if map else "res://levels/w1_1.json"
	if is_instance_valid(world):
		world.queue_free()
		await get_tree().process_frame
	t = 0
	world = load("res://scenes/map.tscn" if map else "res://scenes/world.tscn").instantiate()
	world.input_provider = _input_for
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(1.0).timeout
	if not map:
		for e in world.entities:  # (nothing to run into)
			if e.position.distance_to(world.players[0].position) < 4000.0:
				e.position.y -= 6000.0
	t = 0
	if many > 0:
		mode = 6
		if map:
			var spots: Array = world.map.nodes.filter(func(n: Dictionary) -> bool: return str(n.type) in ["level", "house", "minigame"])
			for i in many:
				world.players[i].global_position = world.map.cell_top(world.map.node_cell(spots[i])) + Vector3(0.0, 1.0, 1.2)
		return
	if world.players.size() == 2:
		mode = 6
		world.players[1].global_position += Vector3(22, 3, -14)
		return
	for i in range(1, 4):
		var base = world.players[i - 1]
		world.players[i].position = base.position + (Vector3(0, 1.2, 0) if map else Tuning.HEAD_OFFSET)
		if map:
			MapStacking.attach(world.players[i], base)
		else:
			Stacking.attach(world.players[i], base, 0.1)


func _restack(at: Vector3) -> void:
	for i in range(3, 0, -1):
		if world.players[i].carrier != null:
			MapStacking.detach(world.players[i], Vector3.ZERO)
	world.players[0].mode = MapPlayer.Mode.NORMAL
	world.players[0].bonk_t = 0.0
	world.players[0].velocity = Vector3.ZERO
	world.players[0].global_position = at
	for i in range(1, 4):
		MapStacking.attach(world.players[i], world.players[i - 1], 0.0)


func _input_for(slot: int, _t: int) -> Vector3:
	if slot == 0:
		t += 1
		if jump_next:
			jump_next = false
			return Vector3(0, 0, InputFrame.JUMP)
	if mode == 6 or mode == 8 and t > 200:
		return Vector3(0, 0, InputFrame.JUMP) if mode == 8 and t % 200 < 4 else Vector3.ZERO
	if mode == 9:  # (rolling in step, there and back: the roll held, and pressed again now and then)
		var k := t % 260
		var go := 1.0 if (t / 260) % 2 == 0 else -1.0
		return Vector3(0.0 if on_map else go, go if on_map else 0.0, InputFrame.RUN | (InputFrame.CROUCH if k > 30 and k % 60 > 3 else 0))
	if mode == 8 or mode == 7:
		return Vector3(0, -1, 0) if mode == 8 or t < 28 else Vector3.ZERO
	var x := 1.0 if (t / 50) % 2 == 0 else -1.0   # (back and forth, a jump now and then)
	var b := InputFrame.RUN | (InputFrame.JUMP if t % 100 > 60 and t % 100 < 78 else 0)
	if slot > 0 and mode == 5:
		return Vector3(-x, 0, 0)
	return Vector3(x, 0, b)


var gallery_i := 0
var gallery: Node3D
var look_cam: Camera3D
var jump_next := false


func _own_camera() -> Camera3D:
	if look_cam == null or not is_instance_valid(look_cam):
		look_cam = Camera3D.new()
		look_cam.fov = 50.0
		world.add_child(look_cam)
	look_cam.make_current()
	return look_cam


## Every casino, stand and heart house in a row up in the sky, four on each press.
func _gallery() -> void:
	var all := []
	for spec: Array in [["slots", ["meadow", "haunt", "desert", "west"]], ["items", ["meadow", "snow", "haunt", "west", "pirate", "desert", "alien", "castle"]], ["lives", ["snow", "castle", "pirate", "haunt"]], ["games", range(13)]]:
		for th: Variant in spec[1]:
			all.append([spec[0], th])
	if gallery == null or not is_instance_valid(gallery):
		gallery = Node3D.new()
		world.add_child(gallery)
		gallery.position = Vector3(60, 90, 60)
		for i in all.size():
			var pl := (PlaceModels.build("games", "meadow", int(all[i][1]), i * 77 + 5) if all[i][0] == "games"
				else PlaceModels.build(all[i][0], all[i][1], PlaceModels.look_of(all[i][0], all[i][1], Vector2i.ZERO), i * 77 + 5))
			pl.scale = Vector3.ONE * 2.6
			pl.position.x = i * 6.0
			gallery.add_child(pl)
			var fl := MapBuilder._part(gallery, MapBuilder._slab(Vector3(6, 0.2, 9)), Vector3(i * 6.0, -0.1, 0), Color(0.5, 0.72, 0.4))
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var c := _own_camera()
	c.global_position = gallery.position + Vector3((gallery_i % 8) * 12.0 + 3.0, 5.4, 13.0)
	c.look_at(gallery.position + Vector3((gallery_i % 8) * 12.0 + 3.0, 2.6, 0))
	gallery_i += 1


func _house_menu(m: MapMenu) -> void:
	mode = 6
	world._open_menu(m)


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed:
		return
	match (e as InputEventKey).keycode:
		KEY_1: _go(false)
		KEY_2: _go(true)
		KEY_U:  # (the stack rolling in step; on the island up and down the beach)
			t = 0
			if on_map:
				_restack(world.map.cell_top(world.map.node_cell(world.map.node("start"))) + Vector3(-13.0, 3.0, -8.0))
			mode = 9
		KEY_K:  # (the stack stood on a chapel's or a house's slanted roof, the next on each press)
			mode = 6
			var tops := []
			for nd: Dictionary in world.map.nodes:
				if str(nd.type) in ["house", "minigame"]:
					tops.append(world.map.cell_top(world.map.node_cell(nd)))
			lake_i += 1
			_restack(tops[(lake_i / 2) % tops.size()] + Vector3(0.7 if lake_i % 2 == 0 else -0.7, 6.0, 0.6))
			world._turn(0, wrapf(PI / 2 - world.yaw_of(0), -PI, PI))  # (seen from the side)
			world.cam_pitch = 0.3
		KEY_3:
			if on_map:
				mode = 6
				var m := Awards.new(world, 0)
				m.sel = 35
				var l := CanvasLayer.new()
				l.layer = 50
				add_child(l)
				view = m.make_view()
				l.add_child(view)
		KEY_7:  # (P2 faces P1, and the other way about)
			var a = world.players[0].global_position
			var b = world.players[1].global_position
			for pair in [[0, b - a], [1, a - b]]:
				var want: float = atan2(-pair[1].x, -pair[1].z)
				world._turn(pair[0], wrapf(want - world.yaw_of(pair[0]), -PI, PI))
		KEY_8:
			var md: MapData = world.map
			var best := 0.0
			var at := Vector2i.ZERO
			var way := Vector2i.ZERO
			for z in range(4, md.depth - 4):
				for x in range(4, md.width - 4):
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var rise := md.cell_top(Vector2i(x, z) + d * 3).y - md.cell_top(Vector2i(x, z)).y
						if md.has_land(x, z) and md.has_land(x + d.x * 3, z + d.y * 3) and rise > best:
							best = rise
							at = Vector2i(x, z)
							way = d
			t = 0
			mode = 8
			world.players[0].global_position = md.cell_top(at - way) + Vector3(0, MapPlayer.FEET + 0.1, 0)
			world._turn(0, wrapf(atan2(-way.x, -way.y) - world.yaw_of(0), -PI, PI))
		KEY_9:
			Session.roster.resize(2)
			Session.settings["teams"] = true
			_go(true)
		KEY_0: world.cam_pitch = 0.12 if world.cam_pitch > 0.3 else 0.8  # (low: the sky)
		KEY_G:  # (the Good News, a page on each press)
			if world._menu is GoodNews:
				world._menu.sel = (world._menu.sel + 1) % GoodNews.PAGES.size()
				world._draw_map_menu()
			else:
				world._paused = true
				world._open_menu(GoodNews.new(world, 0), true)
		KEY_P:
			for p in world.players:
				Session.parade[p.slot] = [97, 98, 3, 18]
				world.followers.rebuild(p)
		KEY_M:  # (the two secret pets, big, facing the camera and side on)
			for i in 4:
				var big := BossModel.new("pet_%d" % (97 + i % 2))
				world.add_child(big)
				big.scale *= 5.0
				big.play("idle", 0.1)
				var yaw: float = world.yaw_of(0)
				var side := Vector3(cos(yaw), 0, -sin(yaw))
				big.global_position = world.players[0].global_position + side * (i * 2.6 - 3.9) + Vector3(-sin(yaw), 0, -cos(yaw)) * 1.5
				big.rotation.y = yaw - PI / 2 + (0.35 if i < 2 else 1.7)
		KEY_N:  # (a camera of its own high over the lakes, the next on each press)
			var m3: MapData = world.map
			var lakes := []
			for z in m3.depth:
				for x in m3.width:
					if m3.is_pool(x, z) and not m3.is_pool(x - 1, z) and not m3.is_pool(x, z - 1):
						var spot := Vector3((x + 2.5) * MapData.CELL, m3.pool_surface(Vector2i(x, z)), (z + 2.5) * MapData.CELL)
						if lakes.all(func(o: Vector3) -> bool: return o.distance_to(spot) > 14.0):
							lakes.append(spot)
			var over := Camera3D.new()
			world.add_child(over)
			lake_i += 1
			over.global_position = lakes[lake_i % lakes.size()] + Vector3(0, 15, 9)
			over.look_at(lakes[lake_i % lakes.size()])
			over.make_current()
		KEY_H, KEY_B:
			mode = 6
			var m2: MapData = world.map
			var to := Vector3.INF
			if (e as InputEventKey).keycode == KEY_H:
				for nd: Dictionary in m2.nodes:
					if to == Vector3.INF and (str(nd.type) == "minigame" or str(nd.type) == "house" and str(nd.get("kind", "items")) != "shop"):
						to = m2.cell_top(m2.node_cell(nd)) + Vector3(0.6, 5.0, 1.0)
			else:
				for z in m2.depth:
					for x in m2.width:
						if to == Vector3.INF and m2.is_pool(x, z) and m2.is_pool(x, z + 1) and m2.is_pool(x + 1, z) and m2.has_land(x, z - 1):
							to = Vector3((x + 0.5) * MapData.CELL, m2.pool_surface(Vector2i(x, z)) - 0.3, (z + 1.2) * MapData.CELL)
				mode = 7
			for i in world.players.size():
				var p2 = world.players[i]
				if p2.carrier != null:
					MapStacking.detach(p2, Vector3.ZERO)
				p2.stand_up()
				p2.velocity = Vector3.ZERO
				p2.global_position = to + Vector3(i * 0.9 - 0.9, 0, 0)
			t = 0
			if mode == 7:
				world._turn(0, wrapf(-world.yaw_of(0), -PI, PI))
		KEY_C: world._show_results()
		KEY_V: _gallery()
		KEY_R:  # (nine pets behind P1 in a 2D level: the three lanes)
			for v in [20, 21, 27, 0, 30, 26, 55, 33, 76]:
				world.followers.add(world.players[0].position, v, world.players[0])
			mode = 6
		KEY_D:  # (...and in a pool)
			var c := Level.cell_of(world.players[0].position)
			for cy in range(c.y - 5, c.y + 1):
				for cx in range(c.x - 12, c.x + 13):
					if not world.level.is_solid_cell(Vector2i(cx, cy)):
						world.level.set_ch(cx, cy, "w")
			world.players[0].position.y -= 130.0
			mode = 4
		KEY_T:  # (a level cleared for the first time: what it opens)
			Session.skip_intros = false
			Session.stats["res://levels/w1_1.json"] = {"clears": 1}
			for n: Dictionary in world.map.nodes:
				if str(n.get("id", "")) == "1-2":
					Session.stats[str(n.level)] = {"clears": 1}
					Session.seen_maps = {"opening": true, str(world.map.path): true}
					Session.map_return = {"map": str(world.map.path), "node": str(n.id), "first": true}
					break
			_go(true)
		KEY_W:  # (a house's game and the Achievements menu at once, each in their part)
			var again: bool = not world._own.menus.is_empty()
			world._own.close_all()
			if again:  # (pressed again: everyone's little pause menu or inventory, with their level cards up)
				for i in world.players.size():
					world._mini.open(i, "pause" if i % 2 == 0 else "inv")
				return
			for i in world.players.size():
				if i % 2 == 1:
					world._own.open(Awards.new(world, i))
				elif on_map:
					world._own.open(MapMenus.house_game(["slots", "items", "lives", "slots"][i / 2 % 4], world, i))
				else:
					world._own.open(Awards.new(world, i))
		KEY_A:  # (two pads typing in the chat)
			world._own.close_all()
			world._mini.close_all()
			InputHub.test_pads.assign(range(40, 40 + world.players.size()))
			for i in world.players.size():
				world._devices[i] = 40 + i
				Session.roster[i].device = 40 + i
				Chat.open(40 + i)
		KEY_E:  # (on the island: the maps screen; in a level: the lobby, then P1's inventory there)
			if on_map:
				world.add_child(MapScreen.new(world))
				return
			if get_tree().current_scene.has_method("_open_lobby_inventory"):
				get_tree().current_scene._open_lobby_inventory(0)
				return
			world.queue_free()
			get_tree().change_scene_to_file("res://scenes/lobby.tscn")
		KEY_Z:  # (the trails from high up, over the next place on each press)
			var tm: MapData = world.map
			var tn: Dictionary = tm.nodes[gallery_i % tm.nodes.size()]
			gallery_i += 1
			var tc := _own_camera()
			tc.global_position = tm.cell_top(tm.node_cell(tn)) + Vector3(0, 13, 15)
			tc.look_at(tm.cell_top(tm.node_cell(tn)))
		KEY_X:  # (up to the next house, from its front)
			var hs: Array = world.map.nodes.filter(func(n: Dictionary) -> bool: return str(n.type) == "house")
			var hn: Dictionary = hs[gallery_i % hs.size()]
			gallery_i += 1
			var spot := MapBuilder.stand_spot(world.map, hn)
			var mid: Vector3 = world.map.cell_top(world.map.node_cell(hn))
			mode = 6
			for i in world.players.size():
				if world.players[i].carrier != null:
					MapStacking.detach(world.players[i], Vector3.ZERO)
				world.players[i].global_position = spot + Vector3(i * 0.9 + 0.8, 1.0, 0.4)
			var hc := _own_camera()
			hc.global_position = mid + (spot - mid).normalized() * 11.0 + Vector3(0, 5.0, 0)
			hc.look_at(mid + Vector3(0, 2.4, 0))
		KEY_J: _house_menu(MapMenus.Slots.new(world, [0] as Array[int]))
		KEY_L: _house_menu(MapMenus.Lives.new(world, [0] as Array[int]))
		KEY_Y: _house_menu(MapMenus.Chests.new(world, [0] as Array[int]))
		KEY_I: jump_next = true
		KEY_O:  # (the 2D levels' house doors, open and shut)
			var cl := CanvasLayer.new()
			cl.layer = 60
			add_child(cl)
			var bg := ColorRect.new()
			bg.color = Color(0.45, 0.7, 0.9)
			bg.set_anchors_preset(Control.PRESET_FULL_RECT)
			cl.add_child(bg)
			for i in 8:
				var lk: Node2D = load("res://scripts/entities/hub_door.gd").Look.new()
				lk["door"] = FakeDoor.new(["items", "slots", "lives", "shop"][i % 4], i < 4)
				lk.position = Vector2(250 + (i % 4) * 300, 380 + (i / 4) * 400)
				lk.scale = Vector2(1.7, 1.7)
				cl.add_child(lk)
		KEY_Q:  # (every trail lit, seen from over the places where they meet)
			var old: Node = world.find_child("Trails", true, false)
			var up: Node = old.get_parent()
			old.name = "TrailsOld"
			old.queue_free()
			up.add_child(MapTrails.build(world.map, func(_n: Dictionary) -> bool: return true))
		KEY_F:  # (to the level's first checkpoint)
			for c in world.entities:
				if c.type == "checkpoint":
					if c.position.y < -4000.0:  # (_go lifted it out of the way)
						c.position.y += 6000.0
					for i in world.players.size():
						world.players[i].position = c.position + Vector2(-160 - i * 60, -40)
					mode = 6
					break
		KEY_S:  # (the next Graphics preset: 3D, ink, pixel)
			var all := ["high", "medium", "low"]
			Session.set_setting("quality", all[(all.find(str(Session.settings.get("quality", "high"))) + 1) % 3])
		KEY_L:  # (a 3D level, everyone by its first checkpoint)
			mode = 6
			Session.play_path = "res://levels/meadow_run_3d.json"
			world.queue_free()
			await get_tree().process_frame
			world = load("res://scenes/world.tscn").instantiate()
			world.input_provider = func(_s: int, _k: int) -> Vector3: return Vector3.ZERO
			get_tree().root.add_child(world)
			await get_tree().create_timer(3.0).timeout
			var wm = world.find_child("WorldMap", true, false)
			for th in wm.things.things:
				if str(th.type) == "checkpoint":
					for i in wm.players.size():
						wm.players[i].global_position = th.at + Vector3(1.0 + i * 1.2, 1.0, 0.8)
					break
		KEY_4: mode = 4
		KEY_5: mode = 5
		KEY_6: mode = 6


class FakeDoor:
	var type := "house_door"
	var world = null
	var kind := ""
	var on := true

	func _init(k: String, o: bool) -> void:
		kind = k
		on = o

	func prop(_n: String, _d: Variant = null) -> Variant:
		return kind

	func is_open() -> bool:
		return on

	func title() -> String:
		return str(MapBuilder.HOUSE_NAMES.get(kind))
