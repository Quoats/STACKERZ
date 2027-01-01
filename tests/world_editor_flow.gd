extends Node

## World Editor round trip: build a new map (ground, heights, nodes, props and
## paths), check what the problems list says, save and reopen it, preview it in
## 3D, play it (into a level and back), return to the editor with the map intact,
## and hop to the level editor and back. Also checks the shipped maps: they
## re-save byte for byte and the checker finds no errors in them.
## Run: godot --headless --path . res://tests/world_editor_flow.tscn

const TEST_MAP := "user://maps/_world_editor_flow.json"
const J := InputFrame.JUMP
const WorldMapScript := preload("res://scripts/map/world_map.gd")
var failed := 0
var cur: Dictionary = {}


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failed += 1


func _provider(slot: int, _t: int) -> Vector3:
	return cur.get(slot, Vector3.ZERO)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _scene_with(method: String, frames := 240) -> Node:
	for i in frames:
		await get_tree().process_frame
		var s := get_tree().current_scene
		if s is Creator:  # (the creation tool: the editor it's showing)
			s = s.shown()
		if s != null and s.has_method(method):
			return s
	return null


static func _has(probs: Array[Dictionary], text: String) -> bool:
	return probs.any(func(p: Dictionary) -> bool: return str(p.text).contains(text))


static func _errors(probs: Array[Dictionary]) -> Array:
	return probs.filter(func(p: Dictionary) -> bool: return p.error).map(func(p: Dictionary) -> String: return p.text)


## A click-drag with the current tool, as the mouse would do it.
func _drag(ed, a: Vector2i, b: Vector2i) -> void:
	ed._press_left(a, false)
	ed.hover = b
	ed._drag_left(b)
	ed._release_left(b)


func _click(ed, c: Vector2i) -> void:
	ed._press_left(c, false)
	ed._release_left(c)


func _ready() -> void:
	if name != "WorldEditorFlowRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "WorldEditorFlowRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.stats.clear()
	Session.roster.clear()
	for i in 2:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	_shipped_maps()

	get_tree().change_scene_to_file("res://scenes/world_editor.tscn")
	await _frames(10)
	var ed = get_tree().current_scene
	check(ed != null and ed.has_method("_play_map") and ed.map != null, "the world editor opens a map")
	ed._open_dict(MapData.blank(16, 12, "meadow"), "")
	var m: MapData = ed.map
	check(m.width == 16 and m.depth == 12 and not m.node("start").is_empty() and m.ground_at(5, 5) == "g",
		"a new map is an island with a Start")
	ed.selected = {}
	ed._show_inspector()
	await _frames(2)
	var insp_w: float = ed._inspector.get_combined_minimum_size().x
	check(insp_w <= ed._px(ed.INSPECTOR_W), "the island panel fits its column (long picker choices trim: %d of %d)" % [insp_w, ed._px(ed.INSPECTOR_W)])
	var picker: OptionButton = null
	for c in ed._inspector.get_children():
		if c is OptionButton and not c.is_queued_for_deletion() and (c as OptionButton).item_count > 0 				and (c as OptionButton).get_item_text(0).begins_with("Theme's own"):
			picker = c
	check(picker != null and picker.selected == 0 and picker.get_item_text(0).begins_with("Theme's own"),
		"the World map panel has a Skybox picker, on the theme's own")
	if picker != null:
		var k := 1 + SkyBoxes.LIST.map(func(e: Array) -> String: return e[0]).find("haunted_moon")
		picker.select(k)
		picker.item_selected.emit(k)
		await _frames(2)
		check(ed.map.skybox() == "haunted_moon" and ed.dirty, "picking a skybox sets the map's sky (and it needs saving)")
		ed.undo()
		check(ed.map.skybox() == "", "...and undo takes it back")
	var entity_map := MapData.from_dict(MapData.blank(12, 10, "meadow"))
	entity_map.entities.append({"type": "walker", "cell": [6, 6], "dir": -1, "speed": 60})
	var entity_text := MapData.format(entity_map.to_dict())
	var entity_reload := MapData.from_dict(JSON.parse_string(entity_text))
	check(entity_reload.entities.size() == 1 and entity_reload.entities[0].get("type") == "walker"
		and MapData.format(entity_reload.to_dict()) == entity_text,
		"optional map entities round-trip")
	# Skyboxes: every theme has its own; a map's own choice saves, reloads and goes back to the theme's
	check(Art.THEMES.all(func(t: String) -> bool: return SkyBoxes.PRESETS.has(SkyBoxes.id_for(t))), "every theme has a skybox of its own")
	check(SkyBoxes.LIST.all(func(e: Array) -> bool: return SkyBoxes.PRESETS.has(e[0]) or e[0] == "plain"), "every skybox in the list exists")
	var sky_map := MapData.from_dict(MapData.blank(12, 10, "meadow"))
	check(sky_map.skybox() == "" and not MapData.format(sky_map.to_dict()).contains("skybox"), "a map starts with its theme's sky (nothing saved)")
	sky_map.set_skybox("alien_nebula")
	var sky_reload := MapData.from_dict(JSON.parse_string(MapData.format(sky_map.to_dict())))
	check(sky_reload.skybox() == "alien_nebula" and SkyBoxes.id_for(sky_reload.theme, sky_reload.skybox()) == "alien_nebula",
		"a map's own skybox saves and reloads")
	sky_reload.set_skybox("")
	check(not sky_reload.to_dict().has("skybox"), "...and choosing the theme's own takes it back off")
	var envs := MapBuilder.environment("snow", "golden_dusk")
	var sky_env: Environment = (envs[0] as WorldEnvironment).environment
	check(sky_env.sky.sky_material is ShaderMaterial and is_equal_approx(sky_env.fog_sky_affect, 0.0),
		"the map's environment wears the chosen sky (unfogged)")
	for n in envs:
		n.free()
	var explicit_empty_map := MapData.from_dict(MapData.blank(12, 10, "meadow"))
	explicit_empty_map.load_dict(explicit_empty_map.to_dict().merged({"entities": []}))
	check(MapData.from_dict(explicit_empty_map.to_dict()).to_dict().has("entities"),
		"an explicitly present empty entities array survives a load/save")
	check(not MapData.format(MapData.blank(12, 10, "meadow")).contains('"entities"'),
		"empty entity data doesn't change legacy map serialization")
	var invalid_entity_map := MapData.from_dict(MapData.blank(12, 10, "meadow"))
	invalid_entity_map.entities.append({"type": "not_in_catalog", "cell": [4, 4], "elevation": 17})
	var invalid_entity_problems := MapCheck.run(invalid_entity_map)
	check(_has(invalid_entity_problems, "Unknown entity") and _has(invalid_entity_problems, "invalid height layer"),
		"the map checker flags unknown entity types and invalid elevations")
	var wtabs: Node = ed.find_child("EditorTabs", true, false)
	check(wtabs != null and (wtabs.get_node("Tab_island") as Button).button_pressed and wtabs.get_child_count() == 3,
		"the Island Editor has the same tabs, Island showing")
	check(Catalog.TYPES.keys().all(func(type: String) -> bool: return ed._palette_buttons.has("e:" + type) 			or Catalog.TYPES[type].has("node") or Catalog.TYPES[type].has("island_prop") or bool(Catalog.TYPES[type].get("experimental", false)) or (str(Catalog.TYPES[type].get("group", "")) == "" and not MapEnemies.is_enemy(type))),
		"the World Editor palette includes every Catalog entity (a 2D hub's doors and props are its own Nodes and Props; the levels' projectiles do nothing in 3D)")
	check(not ed._palette_buttons.has("e:level_door") and ed._palette_buttons.has("n:level") and ed._palette_buttons.has("o:lamp"),
		"...and not twice")
	ed._entity_search.text_changed.emit("walker")
	check(ed._palette_buttons["e:walker"].visible and not ed._palette_buttons["e:spiky"].visible
		and ed._entity_group_headers["Enemies"].visible and not ed._entity_group_headers["Hazards"].visible,
		"entity search filters names and hides empty categories")
	ed._entity_search.text_changed.emit("hazards")
	check(ed._palette_buttons["e:ember"].visible and not ed._palette_buttons["e:walker"].visible,
		"entity search also matches category names")
	ed._entity_search.text_changed.emit("")
	check(Catalog.TYPES.keys().all(func(type: String) -> bool: return Catalog.icon(type, "meadow") != null),
		"every Catalog entity has a palette and map-preview texture")
	var all_entities_map := MapData.from_dict(MapData.blank(16, 12, "meadow"))
	for i in Catalog.TYPES.size():
		var type: String = Catalog.TYPES.keys()[i]
		var entity := Catalog.defaults(type)
		entity.merge({"type": type, "cell": [1 + i % 14, 1 + floori(float(i) / 14.0)], "elevation": 0}, true)
		all_entities_map.entities.append(entity)
	var entity_preview_root := Node3D.new()
	var entity_build: Dictionary = MapBuilder.build(entity_preview_root, all_entities_map, {"collide": false})
	var editor_root := Node3D.new()  # (the Island Editor's own build: a party world's pieces show there, and only there)
	MapBuilder.build(editor_root, all_entities_map, {"collide": false, "chunked": true})
	check(Catalog.sorted_types_in("Party").all(func(type: String) -> bool:
		return editor_root.find_child("MapEntity_" + type, true, false) != null and entity_preview_root.find_child("MapEntity_" + type, true, false) == null),
		"a party world's pieces show in the Island Editor, not in play")
	editor_root.free()
	check(Catalog.TYPES.keys().all(func(type: String) -> bool:
		return (type in ["coin", "powerup", "red_coin", "green_coin", "blue_coin", "island_prop", "scenery", "hub_place"] or type.begins_with("party_")
			or entity_preview_root.find_child("MapEntity_" + type, true, false) != null))
		and entity_build.coins.size() == 5 and entity_preview_root.find_child("MapEntity_coin", true, false) != null
		and entity_preview_root.find_child("MapEntity_powerup", true, false) != null,
		"the 3D renderer builds every Catalog entity type")
	entity_preview_root.free()
	var taken_coin_root := Node3D.new()
	var taken_coin_build: Dictionary = MapBuilder.build(taken_coin_root, all_entities_map,
		{"collide": false, "taken": func(_key: String) -> bool: return true})
	check(taken_coin_build.coins.all(func(c: Dictionary) -> bool: return str(c.kind) in ["green", "blue"]) and taken_coin_root.find_child("MapEntity_coin", true, false) == null,
		"collected Catalog coins stay hidden when the map is rebuilt")
	taken_coin_root.free()
	ed._set_tool("e:walker")
	_click(ed, Vector2i(6, 6))
	check(m.entities.size() == 1 and m.entities[0].type == "walker" and m.entities[0].elevation == m.height_at(6, 6),
		"placing a Catalog entity stores its cell and terrain elevation")
	var walker: Dictionary = m.entities[0]
	ed._set_entity_property(walker, "speed", 90)
	check(int(walker.speed) == 90, "the entity inspector edits Catalog properties")
	m.set_height(7, 6, 2)
	ed._set_tool("select")
	_drag(ed, Vector2i(6, 6), Vector2i(7, 6))
	check(m.node_cell(walker) == Vector2i(7, 6) and int(walker.elevation) == 2,
		"Select moves a placed entity and adopts the destination height")
	ed._set_tool("g:g")
	ed._set_mode("pick")
	_click(ed, Vector2i(7, 6))
	check(ed.tool == "e:walker" and ed.mode == "brush", "Pick selects the entity under the cursor")
	ed._press_right(Vector2i(7, 6))
	check(m.entities.is_empty(), "right-click deletes a placed entity")
	ed.undo()
	check(m.entities.size() == 1 and int(m.entities[0].get("speed", 0)) == 90,
		"undo restores an entity and its configured properties")

	# ground
	ed._set_tool("g:s")
	ed._set_mode("rect")
	_drag(ed, Vector2i(3, 3), Vector2i(6, 5))
	check(m.ground_at(3, 3) == "s" and m.ground_at(6, 5) == "s" and m.ground_at(7, 5) == "g", "rect mode paints a box of sand")
	ed.undo()
	check(m.ground_at(3, 3) == "g", "undo reverts it")
	ed.redo()
	check(m.ground_at(6, 5) == "s", "redo puts it back")
	ed._set_tool("g:.")
	ed._set_mode("brush")
	_click(ed, Vector2i(10, 2))
	check(not m.has_ground(10, 2), "the water tool floods a cell")
	ed._set_tool("g:g")
	ed._press_right(Vector2i(14, 10))
	ed._stroke.clear()
	check(not m.has_ground(14, 10), "right-click with a ground tool erases to water")

	# heights
	ed._set_tool("h:+")
	ed.brush = 3
	_drag(ed, Vector2i(12, 7), Vector2i(12, 8))
	check(m.height_at(12, 7) == 1 and m.height_at(11, 6) == 1 and m.height_at(12, 9) == 1,
		"raise lifts the brush one step, once per stroke")
	ed.brush = 1
	ed._set_height_value(3)
	ed._set_mode("rect")
	_drag(ed, Vector2i(2, 7), Vector2i(4, 8))
	check(ed.tool == "h:=" and m.height_at(2, 7) == 3 and m.height_at(4, 8) == 3, "set height paints a plateau")
	ed._set_tool("h:-")
	ed._set_mode("fill")
	_click(ed, Vector2i(3, 7))
	check(m.height_at(2, 7) == 2 and m.height_at(4, 8) == 2 and m.height_at(5, 8) == 0, "fill lowers just the connected plateau")
	ed._set_mode("pick")
	_click(ed, Vector2i(3, 8))
	check(ed.tool == "h:=" and ed.height_value == 2, "pick with a height tool takes the height")
	# slopes: Ramp and Sharp shape single cells (the height left as it is), right button back to Auto
	ed._set_mode("brush")
	ed._set_tool("h:r")
	_click(ed, Vector2i(2, 7))
	check(m.shape_at(2, 7) == MapData.SHAPE_RAMP and m.height_at(2, 7) == 2, "Ramp makes a cell a ramp, its height kept")
	ed._set_tool("h:x")
	_click(ed, Vector2i(3, 7))
	check(m.shape_at(3, 7) == MapData.SHAPE_SHARP, "Sharp keeps a cell a block")
	ed._press_right(Vector2i(3, 7))
	ed._stroke.clear()
	check(m.shape_at(3, 7) == MapData.SHAPE_AUTO, "...right button: back to the map's rule")
	ed._set_tool("h:a")
	_click(ed, Vector2i(2, 7))
	check(m.shape_at(2, 7) == MapData.SHAPE_AUTO and not m.to_dict().has("shape"), "Auto too (and an all-auto map saves no shapes)")
	ed._set_tool("g:g")
	ed._set_mode("pick")
	_click(ed, Vector2i(3, 3))
	check(ed.tool == "g:s" and ed.mode == "brush", "pick takes the ground under the cursor")

	# nodes
	ed._set_tool("n:level")
	_click(ed, Vector2i(5, 9))
	var a_id := str(m.nodes[-1].id)
	check(m.nodes[-1].type == "level" and FileAccess.file_exists(str(m.nodes[-1].level)), "a new level node gets a level file")
	m.nodes[-1].level = "res://levels/w1_1.json"
	_click(ed, Vector2i(9, 9))
	var b_id := str(m.nodes[-1].id)
	m.nodes[-1].level = "res://levels/w1_2.json"
	check(a_id != b_id, "each level node gets its own name")
	_click(ed, Vector2i(10, 2))
	check(m.node_at(Vector2i(10, 2)).is_empty(), "nodes can't go in the water")
	ed._set_tool("n:house")
	_click(ed, Vector2i(9, 5))
	var house_id := str(m.nodes[-1].id)
	ed._set_tool("n:pipe")
	_click(ed, Vector2i(12, 4))
	var pipe_id := str(m.nodes[-1].id)
	ed._set_tool("select")
	_drag(ed, Vector2i(12, 4), Vector2i(13, 4))
	check(m.node_cell(m.node(pipe_id)) == Vector2i(13, 4), "Select drags a node")
	ed._set_tool("n:start")
	_click(ed, Vector2i(2, 10))
	check(m.nodes.filter(func(n: Dictionary) -> bool: return n.type == "start").size() == 1
		and m.node_cell(m.node("start")) == Vector2i(2, 10), "placing a Start moves the one Start")

	# props
	ed._set_tool("o:tree")
	_click(ed, Vector2i(7, 3))
	ed._set_tool("o:block")
	_click(ed, Vector2i(8, 3))
	ed._set_tool("o:coin")
	_click(ed, Vector2i(8, 3))
	check(m.props.size() == 3, "props go down, and a coin shares a ? block's cell")

	var probs := MapCheck.run(m)
	check(_has(probs, "\"%s\" can never be unlocked" % a_id), "the checker sees a level nothing unlocks")
	check(_has(probs, "leads nowhere"), "the checker sees a pipe that leads nowhere")

	# paths
	ed._set_tool("path")
	ed.carve = true
	_drag(ed, Vector2i(2, 10), Vector2i(5, 9))
	check(ed.path_index("start", a_id) >= 0, "dragging from node to node draws a path")
	check(m.ground_at(4, 10) == "p", "a new path carves a road under its rail")
	_drag(ed, Vector2i(9, 9), Vector2i(5, 9))
	check(_has(MapCheck.run(m), "points the wrong way"), "the checker spots a path drawn backwards")
	_drag(ed, Vector2i(5, 9), Vector2i(9, 9))
	check(ed.path_index(a_id, b_id) >= 0 and ed.path_index(b_id, a_id) < 0, "dragging it the other way flips it")
	_drag(ed, Vector2i(5, 9), Vector2i(9, 5))
	m.set_ground(11, 9, ".")
	_drag(ed, Vector2i(9, 9), Vector2i(13, 4))
	check(m.ground_at(11, 9) == "b", "a road over water becomes a bridge")
	m.node(pipe_id).to = "res://maps/world_2.json"
	probs = MapCheck.run(m)
	check(_errors(probs).is_empty(), "no errors once every level is connected %s" % str(_errors(probs)))
	var n_paths := m.paths.size()
	ed._press_right(Vector2i(12, 9))
	check(m.paths.size() == n_paths - 1, "right-clicking a rail removes its path")
	ed.undo()
	check(m.paths.size() == n_paths, "undo brings the path back")

	# names, files, deleting
	ed._rename(m.nodes.find(m.node(a_id)), "1-1")
	check(not m.node("1-1").is_empty() and ed.path_index("start", "1-1") >= 0 and ed.path_index("1-1", b_id) >= 0,
		"renaming a node keeps its paths")
	ed._rename(m.nodes.find(m.node(b_id)), "1-1")
	check(not m.node(b_id).is_empty(), "two nodes can't share a name")
	m.node(b_id).level = "res://levels/nope.json"
	check(_has(MapCheck.run(m), "doesn't exist"), "the checker catches a missing level file")
	m.node(b_id).level = "res://levels/w1_2.json"
	m.node(pipe_id).to = "res://maps/nope.json"
	check(_has(MapCheck.run(m), "doesn't exist"), "the checker catches a pipe to a missing map")
	m.node(pipe_id).to = "res://maps/world_2.json"
	ed._set_tool("n:house")
	ed._press_right(Vector2i(9, 5))
	check(m.node(house_id).is_empty() and m.paths.all(func(pr: Array) -> bool: return not house_id in pr),
		"deleting a node takes its paths with it")
	ed.undo()
	ed._delete_node(m.nodes.find(m.node("start")))
	check(_has(MapCheck.run(m), "No Start"), "the checker catches a map with no Start")
	ed.undo()
	check(_errors(MapCheck.run(m)).is_empty(), "undo makes the map whole again")
	var deps := m.dependencies()
	check(deps.levels == ["res://levels/w1_1.json", "res://levels/w1_2.json"] and deps.maps == ["res://maps/world_2.json"],
		"the map lists the files it uses (for game packs)")

	# saving and reopening
	m.name = "Flow Test World"
	var map_coin := Catalog.defaults("coin")
	map_coin.merge({"type": "coin", "cell": [6, 7], "elevation": m.height_at(6, 7)}, true)
	m.entities.append(map_coin)
	var map_powerup := Catalog.defaults("powerup")
	map_powerup.merge({"type": "powerup", "cell": [8, 7], "elevation": m.height_at(8, 7), "kind": "jump"}, true)
	m.entities.append(map_powerup)
	for type in ["spring", "bumper", "fan", "geyser"]:
		var interactive := Catalog.defaults(type)
		var cell_x: int = {"spring": 9, "bumper": 10, "fan": 11, "geyser": 14}[type]
		interactive.merge({"type": type, "cell": [cell_x, 7],
			"elevation": m.height_at(cell_x, 7)}, true)
		if type == "geyser":
			interactive["period"] = 0.1
		m.entities.append(interactive)
	var text := MapData.format(m.to_dict())
	check(JSON.parse_string(text) is Dictionary and text.contains('\n    "0000'), "saved format is JSON with one row per line")
	ed._save(TEST_MAP)
	check(FileAccess.file_exists(TEST_MAP) and not ed.dirty and ed.path == TEST_MAP, "Save as writes the map")
	ed._open_dict(MapData.blank(), "")
	ed._open_path(TEST_MAP)
	check(MapData.format(ed.map.to_dict()) == text.replace('"format": 1', '"format": 1'), "reopening gives the same map")
	m = ed.map

	# the level editor's tools
	var tools_map: MapData = ed.map
	ed._snapshot()
	ed._set_tool("g:s")
	ed._set_mode("box")
	ed._press_left(Vector2i(1, 1), false)
	ed._release_left(Vector2i(4, 3))
	check(tools_map.ground_at(1, 1) == "s" and tools_map.ground_at(4, 3) == "s" and tools_map.ground_at(2, 2) != "s",
		"Box paints a hollow rectangle")
	ed._set_tool("g:n")
	ed._set_mode("replace")
	ed._press_left(Vector2i(1, 1), false)
	ed._release_left(Vector2i(1, 1))
	check(tools_map.ground_at(4, 3) == "n", "Replace changes every cell like the one clicked")
	ed._set_mode("area")
	ed._press_left(Vector2i(1, 1), false)
	ed._drag_left(Vector2i(2, 2))
	ed._release_left(Vector2i(2, 2))
	check(ed._area == Rect2i(1, 1, 2, 2), "Area drags out a selection")
	check(ed._copy() and int(ed.clipboard.w) == 2, "...which copies")
	ed._area = Rect2i()
	ed._start_paste()
	var before: String = tools_map.ground_at(8, 8)
	ed._press_left(Vector2i(8, 8), false)
	check(tools_map.ground_at(8, 8) == "n" and not ed._pasting, "...and pastes (it was %s)" % before)
	for x in range(1, 7):
		for z in [10, 11]:
			tools_map.set_ground(x, z, "g")
	ed._use_stamp(ed.BUILTIN_STAMPS[0])
	var ents_before: int = tools_map.entities.size()
	ed._press_left(Vector2i(1, 10), false)
	check(tools_map.entities.size() == ents_before + 2, "a stamp places its pieces")
	ed._use_stamp(ed.BUILTIN_STAMPS[0])
	ed._press_left(Vector2i(1, 11), false)
	var a: Dictionary = tools_map.entities[-1]
	var b: Dictionary = tools_map.entities[ents_before + 1]
	check(int(a.channel) != int(b.channel), "...and a second one gets its own channel")
	ed.undo()
	ed.undo()
	ed._set_mode("brush")

	# 3D preview
	ed._set_preview(2)
	await _frames(3)
	var view_from: Vector3 = ed._pv_cam.position
	ed._enter_fly()
	check(ed._pv_fly, "Enter goes into the 3D view")  # (headless, nothing can take the mouse)
	var turned := InputEventMouseMotion.new()
	turned.relative = Vector2(100, 0)
	var ahead_before: Vector3 = -ed._pv_cam.global_transform.basis.z
	ed._input(turned)
	check((-ed._pv_cam.global_transform.basis.z).distance_to(ahead_before) > 0.1, "...the mouse looks around")
	ed._fly_step(0.5, Vector3(0, 0, 1), false)
	var flown: Vector3 = ed._pv_cam.position
	check(flown.distance_to(view_from) > 2.0, "...W flies forward")
	var height: float = flown.y
	ed._fly_step(0.5, Vector3(0, 1, 0), false)
	check(ed._pv_cam.position.y > height, "...E goes up")
	flown = ed._pv_cam.position
	ed._fly_step(0.5, Vector3(0, 1, 0), true)
	check(ed._pv_cam.position.y - flown.y > 6.0, "...and Shift goes faster")
	flown = ed._pv_cam.position
	ed._rebuild_preview()
	check(ed._pv_cam.position == flown, "a map rebuild doesn't move a flying camera")
	var leave := InputEventKey.new()
	leave.keycode = KEY_ESCAPE
	leave.pressed = true
	ed._input(leave)
	check(not ed._pv_fly and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Esc leaves and gives the mouse back")
	check(ed._pv_cam.position.distance_to(flown) < 0.01, "...with the camera where you left it")
	ed._toggle_full()
	await _frames(2)
	check(ed._preview.size == DisplayLayout.viewport_size(ed), "Full screen covers the window")
	ed._toggle_full()
	await _frames(2)
	check(ed._preview.size.x < DisplayLayout.viewport_size(ed).x, "...and goes back")
	ed._frame_preview()
	await _frames(2)
	ed._rebuild_preview()
	await _frames(2)
	var built: int = ed._pv_root.get_child_count()
	check(built > 5 and ed._preview.visible, "the 3D preview builds the map (%d nodes)" % built)
	check(ed._pv_root.find_child("MapEntity_walker", true, false) != null,
		"the 3D preview renders placed Catalog entities")
	ed._set_preview(0)

	# autosave
	ed.dirty = true
	ed._autosave()
	check(FileAccess.file_exists(ed.AUTOSAVE), "autosave writes a file")
	ed._open_dict(MapData.blank(), "")
	ed._restore_autosave()
	check(ed.map.name == "Flow Test World" and ed.path == TEST_MAP, "the autosave can be restored")
	DirAccess.remove_absolute(ed.AUTOSAVE)

	# play it: map -> level -> map -> back to the editor
	ed.map.props.append({"type": "rock", "cell": [6, 6]})  # an unsaved edit the test must keep
	ed._play_map()
	var mp = await _scene_with("_node_under")
	check(mp != null and mp.map.name == "Flow Test World" and mp.map.props.size() == 4 and mp.map.entities.size() == 7,
		"Play this map shows the edited map and its unsaved entities")
	check(mp != null and mp.find_child("MapEntity_walker", true, false) != null
		and mp.find_child("MapEntity_powerup", true, false) != null,
		"placed Catalog entities are rendered on the 3D map")
	var spring: Dictionary = {}
	var bumper: Dictionary = {}
	var fan: Dictionary = {}
	var geyser: Dictionary = {}
	if mp != null:
		for interactive in mp._interactives:
			if interactive.type == "spring":
				spring = interactive
			elif interactive.type == "bumper":
				bumper = interactive
			elif interactive.type == "fan":
				fan = interactive
			elif interactive.type == "geyser":
				geyser = interactive
	var contact_player: MapPlayer = mp.players[0] if mp != null else null
	if contact_player != null and not spring.is_empty():
		contact_player.global_position = spring.position + Vector3(0, MapPlayer.FEET, 0)
		contact_player.velocity = Vector3.ZERO
		mp._map_entity_contacts(1.0 / 60.0)
	check(not spring.is_empty() and contact_player != null
		and is_equal_approx(contact_player.velocity.y, WorldMapScript.MAP_SPRING_BOUNCE)
		and spring.cooldown > 0.0,
		"map springs launch a grounded player with a deterministic cooldown")
	if contact_player != null and not bumper.is_empty():
		contact_player.global_position = bumper.position + Vector3(0.3, 0.5, 0)
		contact_player.velocity = Vector3.ZERO
		mp._map_entity_contacts(1.0 / 60.0)
	var bumper_direction := Vector2.ZERO
	var bumper_offset := Vector2.ZERO
	if contact_player != null and not bumper.is_empty():
		bumper_direction = Vector2(contact_player.velocity.x, contact_player.velocity.z)
		bumper_offset = Vector2(contact_player.global_position.x - bumper.position.x,
			contact_player.global_position.z - bumper.position.z)
	check(not bumper.is_empty() and contact_player != null
		and is_equal_approx(contact_player.velocity.y, WorldMapScript.MAP_BUMPER_BOUNCE)
		and bumper_direction.length() > 0.0 and bumper_direction.normalized().dot(bumper_offset.normalized()) > 0.99,
		"map bumpers launch players away from their center")
	if contact_player != null and not fan.is_empty():
		contact_player.global_position = fan.position + Vector3(0, MapPlayer.FEET + 0.5, 0)
		contact_player.velocity = Vector3.ZERO
		mp._map_entity_contacts(0.1)
	check(not fan.is_empty() and contact_player != null and contact_player.velocity.y > 0.0,
		"map fans lift players inside their configured column")
	if contact_player != null and not geyser.is_empty():
		contact_player.global_position = geyser.position + Vector3(0, MapPlayer.FEET + 0.5, 0)
		contact_player.velocity = Vector3.ZERO
		mp._map_entity_contacts(0.1)
	check(not geyser.is_empty() and contact_player != null and geyser.active > 0.0
		and contact_player.velocity.y > 0.0,
		"map geysers activate on their configured period and lift players above them")
	var entity_coin_key := "%s#entity#1" % TEST_MAP
	var entity_coin: Dictionary = {}
	if mp != null:
		var matches: Array = mp._coins.filter(func(c: Dictionary) -> bool: return c.key == entity_coin_key)
		if not matches.is_empty():
			entity_coin = matches[0]
	var coins_before := Session.coins_of(0)
	if mp != null and not entity_coin.is_empty():
		mp.players[0].global_position = entity_coin.node.position
		mp._blocks_and_coins(1.0 / 60.0)
	check(mp != null and not entity_coin.is_empty() and Session.coins_of(0) == coins_before + 1
		and not mp._coins.any(func(c: Dictionary) -> bool: return c.key == entity_coin_key)
		and Session.map_taken.has(entity_coin_key),
		"Catalog coin entities collect, credit the player, and stay collected")
	var powerup_key := "%s#entity#2" % TEST_MAP
	var powerup_items: Array = mp._coins.filter(func(c: Dictionary) -> bool: return c.key == powerup_key)
	var queued_before := Session.queued(0).size()
	if not powerup_items.is_empty():
		mp.players[0].global_position = powerup_items[0].node.position
		mp._blocks_and_coins(1.0 / 60.0)
	check(not powerup_items.is_empty() and Session.queued(0).size() == queued_before + 1
		and Session.queued(0).back() == "jump" and Session.map_taken.has(powerup_key),
		"Catalog power-up entities queue their configured power for the next level")
	if mp == null:
		_done()
		return
	mp.input_provider = _provider
	await get_tree().physics_frame
	check(mp.map.is_unlocked(mp.map.node(b_id)) and mp._pause_options().has("Back to island editor"),
		"in a map test every node is open and the pause menu goes back to the editor")
	var p0 = mp.players[0]
	p0.global_position = mp.map.cell_top(mp.map.node_cell(mp.map.node(b_id))) + Vector3(0, 1.2, 0)
	p0.velocity = Vector3.ZERO
	for i in 30:
		await get_tree().physics_frame
	cur[0] = Vector3(0, 0, InputFrame.GRAB)
	for i in 3:
		await get_tree().physics_frame
	cur[0] = Vector3.ZERO
	var world := await _scene_with("_show_results") as World
	check(world != null and world.level_key == "res://levels/w1_2.json", "F on a level node starts its level")
	if world != null:
		await get_tree().physics_frame
		world._show_results()
		world._results_t = 0.01
		mp = await _scene_with("_node_under")
		check(mp != null and mp.map.name == "Flow Test World" and mp.map.props.size() == 4,
			"clearing it comes back to the edited map")
	if mp == null:
		_done()
		return
	mp.input_provider = _provider
	await get_tree().physics_frame
	mp._open_pause(0)
	mp._pause_sel = mp._pause_options().find("Back to island editor")
	for press in 2:  # it asks to confirm
		cur[0] = Vector3(0, 0, J)
		for i in 3:
			await get_tree().physics_frame
		cur[0] = Vector3.ZERO
		for i in 2:
			await get_tree().physics_frame
	ed = await _scene_with("_play_map")
	check(ed != null and ed.path == TEST_MAP and ed.map.props.size() == 4 and ed.dirty and not Session.map_test,
		"\"Back to world editor\" returns with the unsaved map")
	if ed == null:
		_done()
		return

	# hop to the level editor and back
	ed._edit_level("res://levels/w1_2.json")
	var le = await _scene_with("_playtest")
	check(le != null and le.path == "res://levels/w1_2.json", "\"Edit this level\" opens it in the level editor")
	if le != null:
		le._do_open("__world__")
		ed = await _scene_with("_play_map")
		check(ed != null and ed.path == TEST_MAP and ed.map.props.size() == 4, "the level editor's World Editor button comes back to the map")
	if ed != null:
		ed._set_ui_scale(1.3)
		check(absf(ed.ui_scale - 1.3) < 0.01 and ed._palette_buttons.has("n:level"), "text size can change (UI rebuilt)")
		ed._set_ui_scale(1.0)
		await _new_tools(ed)
		await _hill_tools(ed)
	_done()


## The newer grounds and props, Smooth, scatter brushes, the 3D build of every
## prop, the keyboard coming back from a text field, and high contrast.
func _new_tools(ed) -> void:
	ed._open_dict(MapData.blank(16, 12, "meadow"), "")
	var m: MapData = ed.map
	ed._set_mode("brush")
	ed.brush = 1
	var grounds := ["a", "f", "m", "t", "l", "y"]
	for i in grounds.size():
		ed._set_tool("g:" + grounds[i])
		_click(ed, Vector2i(2 + i, 3))
	check(range(grounds.size()).all(func(i: int) -> bool: return m.ground_at(2 + i, 3) == grounds[i]),
		"the newer grounds paint (autumn, flowers, swamp, plaza, lava rock, crystal)")
	m.set_height(8, 6, 4)
	ed._set_tool("h:~")
	_click(ed, Vector2i(8, 6))
	check(m.height_at(8, 6) < 4, "Smooth lowers a lone peak toward its neighbours (now %d)" % m.height_at(8, 6))
	ed._set_tool("o:bush")
	ed.brush = 5
	_drag(ed, Vector2i(5, 8), Vector2i(10, 8))
	var bushes := func() -> int: return m.props.filter(func(p: Dictionary) -> bool: return p.type == "bush").size()
	var n: int = bushes.call()
	check(n > 2 and n < 40, "a prop with a big brush scatters them (%d bushes)" % n)
	ed._press_right(Vector2i(7, 8))
	ed._drag_right(Vector2i(8, 8))
	check(bushes.call() < n, "right-dragging clears them again")
	ed.brush = 1
	var kinds := ["palm", "cactus", "mushroom", "crystal", "fence", "lamp", "grave", "sign"]
	for i in kinds.size():
		ed._set_tool("o:" + kinds[i])
		_click(ed, Vector2i(2 + i, 10))
	var signs := m.props.filter(func(p: Dictionary) -> bool: return p.type == "sign")
	check(signs.size() == 1 and str(signs[0].get("text", "")) != "", "a new sign comes with words on it")
	var errs := _errors(MapCheck.run(m))
	check(not errs.any(func(t: String) -> bool: return t.contains("nknown")), "the checker knows every new prop %s" % str(errs))
	ed._set_preview(2)
	await _frames(3)
	check(ed._pv_root.find_children("*", "Node3D", true, false).size() > 20, "the 3D preview builds them all")  # (the props under StaticProps)
	ed._set_preview(0)
	ed._file_edit.grab_focus()
	check(ed._typing(), "a text field takes the keys while you type")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	ed._unhandled_input(click)
	click.pressed = false
	ed._unhandled_input(click)
	check(not ed._typing(), "clicking the map gives the keys back (WASD pans again)")
	ed._toggle_contrast()
	check(ed.contrast and ed._palette_buttons.has("o:lamp"), "high contrast rebuilds the UI")
	ed._toggle_contrast()


## The open islands' tools: the hill brush (raise, lower, smooth, flatten, erase), places, the whole-island terrain
## (hills, beaches, ground, woods, places - everything placed kept), a winding road with its rail, and it all
## saving and loading back as it was.
func _hill_tools(ed) -> void:
	ed._open_dict(MapData.blank(40, 30, "meadow"), "")
	var m: MapData = ed.map
	check(not m.has_relief(), "a new island starts flat")
	ed.brush = 5
	ed.sculpt_strength = 2.6
	ed._set_tool("s:raise")
	_click(ed, Vector2i(20, 15))
	var up := m.relief_at(20, 15)
	check(up > 1.0 and m.relief_at(31, 15) == 0.0, "Raise hills lifts the land under the brush, most in the middle (%.1f), none past its edge" % up)
	check(m.cell_top(Vector2i(20, 15)).y > 0.5, "...and what stands there stands on it (%.2f)" % m.cell_top(Vector2i(20, 15)).y)
	ed.undo()
	check(m.relief_at(20, 15) == 0.0 or ed.map.relief_at(20, 15) == 0.0, "Ctrl+Z takes a dab back")
	m = ed.map
	_click(ed, Vector2i(20, 15))
	_click(ed, Vector2i(20, 15))
	var peak := m.relief_at(20, 15)
	ed._set_tool("s:smooth")
	for i in 6:
		_click(ed, Vector2i(21, 15))
	check(m.relief_at(20, 15) < peak, "Smooth rounds the top off (%.1f -> %.1f)" % [peak, m.relief_at(20, 15)])
	ed._set_tool("s:flatten")
	ed._press_left(Vector2i(10, 10), false)  # (levels to where the stroke began: flat ground)
	ed._drag_left(Vector2i(19, 15))
	ed._release_left(Vector2i(19, 15))
	check(m.relief_at(18, 15) < peak * 0.8, "Flatten pulls the land toward where the stroke began")
	ed._set_tool("s:erase")
	for i in 8:
		_click(ed, Vector2i(20, 15))
	check(m.relief_at(20, 15) < 0.5, "Erase hills takes them away (%.2f)" % m.relief_at(20, 15))
	ed._set_tool("a:place")
	ed.brush = 2
	_click(ed, Vector2i(6, 6))
	var places: Array = m.extra.get("areas", [])
	check(places.size() == 1 and str(places[0][0]) == "New place", "Places names a spot (%s)" % str(places))
	ed._press_right(Vector2i(6, 6))
	check((m.extra.get("areas", []) as Array).is_empty(), "...and right click removes it")
	# the whole island at once
	m.nodes.append({"id": "1-1", "type": "level", "cell": [30, 20], "level": "res://levels/w1_1.json"})
	m.props.append({"type": "sign", "cell": [10, 20], "text": "Hi"})
	var start := m.node_cell(m.node("start"))
	ed.gen_seed = 7
	TerrainTools.generate(m, 7, 1.0, 1.0, true, true)
	var hi := 0.0
	for vz in m.depth + 1:
		for vx in m.width + 1:
			hi = maxf(hi, m.relief_at(vx, vz))
	var k := m.corners(start.x, start.y)
	check(hi > 3.0, "Make the terrain raises hills (tallest %.1f steps)" % hi)
	check(is_equal_approx(k[0], k[1]) and is_equal_approx(k[1], k[2]) and is_equal_approx(k[2], k[3]), "...the Start's pad stands level %s" % str(k))
	check(m.node_cell(m.node("1-1")) == Vector2i(30, 20) and m.props.any(func(p: Dictionary) -> bool: return p.type == "sign"),
		"...everything placed stays where it was")
	check(m.extra.get("blend") is Dictionary and m.props.size() > 10 and (m.extra.get("areas", []) as Array).size() >= 1,
		"...with the ground's layers, woods (%d props) and places (%s)" % [m.props.size(), str(m.extra.get("areas", []))])
	var shore := false
	for z in m.depth:
		for x in m.width:
			if m.ground_at(x, z) == "s":
				shore = true
	check(shore, "...and a sandy shore round the coast")
	# a road from the Start to 1-1, round the hills, its rail along it
	ed.carve = true
	ed._toggle_path("start", "1-1")
	var pr: Array = m.paths[m.paths.size() - 1]
	var roads := 0
	for z in m.depth:
		for x in m.width:
			if m.ground_at(x, z) == "p":
				roads += 1
	check(roads >= 10 and pr.size() >= 2, "a new path lays a road to it (%d road cells, rail corners %s)" % [roads, str(pr.slice(2))])
	var back := MapData.from_dict(JSON.parse_string(MapData.format(m.to_dict())))
	check(back.has_relief() and absf(back.relief_at(15, 12) - m.relief_at(15, 12)) < 0.051 and str(back.extra.get("blend", {}).get("layers")) == str(m.extra.get("blend", {}).get("layers"))
		and absf(float(back.extra.get("blend", {}).get("cap", 0)) - float(m.extra.get("blend", {}).get("cap", 0))) < 0.01 and back.paths.size() == m.paths.size(), "the island saves and loads back with its hills, ground layers and roads (%s %.2f/%.2f %s/%s %d/%d)" % [
			str(back.has_relief()), back.relief_at(15, 12), m.relief_at(15, 12), str(back.extra.get("blend")), str(m.extra.get("blend")), back.paths.size(), m.paths.size()])
	ed._set_preview(2)
	await _frames(3)
	check(ed._pv_root.find_child("Grass", true, false) != null, "the 3D preview shows it, grass and all")
	ed._set_preview(0)
	check(ed._palette_buttons.has("s:raise") and ed._palette_buttons.has("s:flatten") and ed._palette_buttons.has("a:place")
		and ed._palette_buttons.has("w:woods"), "the palette has the hill brushes, Woods and Places")
	# the woods brush: the theme's own wood, thick; right-drag clears plants
	ed._open_dict(MapData.blank(30, 20, "meadow"), "")  # (flat ground: woods don't grow on slopes)
	m = ed.map
	TerrainTools.ensure_blend(m)
	var plants := func() -> int: return ed.map.props.filter(func(p: Dictionary) -> bool: return TerrainTools.GROW.has(str(p.type))).size()
	ed._set_tool("w:woods")
	ed.brush = 5
	_drag(ed, Vector2i(12, 8), Vector2i(16, 8))
	var trees: int = plants.call()
	var forest: Array = TerrainTools.theme_of(m).forest
	check(trees > 8 and m.props.all(func(p: Dictionary) -> bool: return not TerrainTools.GROW.has(str(p.type)) or forest.has(str(p.type))),
		"Woods plants the theme's own wood under the brush (%d)" % trees)
	ed._press_right(Vector2i(14, 8))
	check(plants.call() < trees, "...and right click clears plants")
	# a new ground painted on an island with hills blends in (takes a free patch layer)
	TerrainTools.set_layer(m, 2, "")
	ed._set_tool("g:m")
	ed.brush = 1
	_click(ed, Vector2i(14, 12))
	check(TerrainTools.layers(m).contains("m") and MapBuilder.blend_layers(m).has("m"), "a painted swamp joins the ground's layers (%s)" % TerrainTools.layers(m))
	TerrainTools.set_layer(m, 4, "d")
	check(TerrainTools.layers(m)[4] == "d", "the Island panel's layer pickers set a layer")
	ed._select("", -1)
	ed._show_inspector()
	await _frames(2)
	check(ed._inspector.find_child("GroundLayers", true, false) != null and ed._inspector.find_child("GrassToggle", true, false) != null,
		"the Island panel shows the ground layers and the grass switch")
	m.extra["grass"] = false
	check(MapBuilder.grass(m) == null, "grass switched off for an island: no tufts")
	m.extra.erase("grass")
	# growing a small island 3x, as the shipped ones were
	var small := MapData.load_file("res://tools/island_sources/world_1.json")
	var is_memorial := func(p: Dictionary) -> bool: return str(p.get("text", "")).contains("Quoats")
	var memorial: Vector2i = small.node_cell(small.props.filter(is_memorial)[0])
	TerrainTools.grow(small, 3, 1)
	var after: Array = small.props.filter(is_memorial)
	check(small.width == 132 and small.depth == 90 and small.node_cell(small.node("1-2")) == Vector2i(19 * 3 + 1, 10 * 3 + 1),
		"Make it 3x bigger: 132 x 90, every node in the middle of its old cell")
	check(after.size() == 1 and small.node_cell(after[0]) == memorial * 3 + Vector2i.ONE, "...the memorial kept, in its place")
	var pools := 0
	for z in small.depth:
		for x in small.width:
			if small.ground_at(x, z) == MapData.POOL:
				pools += 1
	check(pools > 100, "...its lakes swimmable pools (%d cells)" % pools)
	var winding := small.paths.filter(func(pr: Array) -> bool: return pr.size() >= 3)
	check(winding.size() >= small.paths.size() - 1, "...and its roads laid again, winding (%d of %d)" % [winding.size(), small.paths.size()])


## The shipped maps survive a load / save round trip and pass the checker.
func _shipped_maps() -> void:
	for p in ["res://maps/world_1.json", "res://maps/world_2.json", "res://maps/world_3.json", MapScreen.SANCTUARY]:
		var m := MapData.load_file(p)
		var same := MapData.format(m.to_dict()) == FileAccess.get_file_as_string(p).replace("\r\n", "\n")
		check(same, "%s re-saves byte for byte" % p.get_file())
		var errs := _errors(MapCheck.run(m))
		check(errs.is_empty(), "%s: the checker finds no errors %s" % [p.get_file(), str(errs)])
	var deps := MapData.load_file("res://maps/world_1.json").dependencies()
	check(deps.levels.size() == 9 and deps.levels.has(Session.SECRET_LEVEL) and deps.levels.has("res://levels/w1_5.json")
		and deps.levels.has("res://levels/blob_3d.json") and deps.levels.has("res://levels/meadow_run_3d.json") and deps.maps == ["res://maps/world_2.json", MapScreen.SANCTUARY] and deps.minigames.size() == 1,
		"world_1 lists its 5 levels, its two 3D boss levels, its 3D course and the secret vault, a minigame, world_2 and the Pet Sanctuary as what it uses")


func _done() -> void:
	if FileAccess.file_exists(TEST_MAP):
		DirAccess.remove_absolute(TEST_MAP)
	Session.world_edit = {}
	Session.map_test = false
	Session.map_unlock_all = false
	print("\n%d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)
