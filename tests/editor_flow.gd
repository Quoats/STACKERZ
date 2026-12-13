extends Node

## Editor round trip: open the editor, paint a tile and place an entity, playtest,
## pause -> "Back to editor", and check the unsaved edits survived.
## Run: godot --headless --path . res://tests/editor_flow.tscn

var failed := 0


func check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		failed += 1


func _ready() -> void:
	if name != "EditorFlowRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "EditorFlowRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	get_tree().change_scene_to_file("res://scenes/editor.tscn")
	for i in 10:
		await get_tree().process_frame
	var ed = get_tree().current_scene
	check(ed != null and ed.level != null, "editor opens a level")
	# editing together (EditorShare): changes go out as rows, and someone else's rows merge into yours
	var sh := EditorShare.new(ed, "level")
	var a: Dictionary = ed.get_doc()
	var b: Dictionary = a.duplicate(true)
	var rows: Array = b.tiles
	rows[2] = "#".repeat(str(rows[2]).length())
	b["name"] = "Shared"
	var patch := sh._diff(a, b)
	check(patch.rows.tiles.has("2") and patch.rows.tiles.size() == 1 and patch.set.has("name") and not patch.set.has("tiles"),
		"a shared change is just the rows that changed and what else did")
	var mine: Dictionary = a.duplicate(true)
	var my_rows: Array = mine.tiles
	my_rows[4] = "B".repeat(str(my_rows[4]).length())
	sh._apply(mine, patch)
	check(str((mine.tiles as Array)[2]).begins_with("####") and str((mine.tiles as Array)[4]).begins_with("BBBB") and mine.name == "Shared",
		"...and someone else's rows merge into yours without undoing your own")
	# the menu's A still held as the editor opens isn't a press (it painted a tile on the phone)
	var held := func(on: bool) -> void:
		var ev := InputEventJoypadButton.new()
		ev.device = 0
		ev.button_index = InputHub.pad_button(0, JOY_BUTTON_A) as JoyButton
		ev.pressed = on
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	ed._pad_prev.clear()
	held.call(true)
	var first: bool = ed._pad_pressed(0, JOY_BUTTON_A)
	held.call(false)
	ed._pad_pressed(0, JOY_BUTTON_A)
	held.call(true)
	var later: bool = ed._pad_pressed(0, JOY_BUTTON_A)
	held.call(false)
	ed._pad_pressed(0, JOY_BUTTON_A)
	check(not first and later, "A held as the editor opens isn't a press; the next one is (%s, %s)" % [first, later])
	var c := Vector2i(10, 5)
	ed._set_tool("#")
	ed._press_left(c, false)
	ed._release_left(c)
	check(ed.level.ch_str(10, 5) == "#", "painting a tile works")
	ed.undo()
	check(ed.level.ch_str(10, 5) != "#", "undo reverts it")
	ed.redo()
	ed._set_tool("e:walker")
	ed._press_left(Vector2i(12, 5), false)
	ed._release_left(Vector2i(12, 5))
	var n: int = ed.level.entity_defs.size()
	check(ed.level.entity_defs[-1].type == "walker", "placing an entity works")
	# 2D hubs: the islands' nodes and props as things in a level, each with its own picker and look
	var hub_kinds: Array[String] = ["level_door", "house_door", "minigame_door", "hub_pipe", "island_prop"]
	for i in hub_kinds.size():
		ed._set_tool("e:" + hub_kinds[i])
		ed._press_left(Vector2i(20 + i * 4, 4), false)
		ed._release_left(Vector2i(20 + i * 4, 4))
	var hub_types: Array = ed.level.entity_defs.map(func(e: Dictionary) -> String: return str(e.type))
	check(hub_types.has("level_door") and hub_types.has("hub_pipe") and hub_types.has("island_prop")
		and Catalog.types_in("Hubs").size() == 5 and Catalog.types_in("Hubs").has("hub_place") and Catalog.palette_icon("level_door", "meadow") != null,
		"the Hubs palette places level entrances, houses, minigame doors, hub pipes and place names (and Decor the islands' props)")
	var l3d := Level.from_dict(Level.blank_3d("snow", "Ice Run"))
	var course := MapData.from_dict(l3d.sections.get("main", {}))
	check(l3d.start_section == "main" and course.width > 0 and MapCheck.run(course).all(func(q: Dictionary) -> bool: return not q.error)
		and (l3d.sections.main.entities as Array).any(func(e: Dictionary) -> bool: return e.type == "goal"),
		"New 3D level: a level that starts in its 3D course, a Start up to a goal flag, with no problems")
	var picks: Array = ed._hub_choices("level_door", "level")
	check(picks.size() == 2 and (picks[0] as Array).has("res://levels/w1_1.json"), "a level entrance picks from the level files")
	var to_picks: Array = ed._hub_choices("hub_pipe", "to")
	check((to_picks[0] as Array).any(func(f: String) -> bool: return f.contains("/maps/")), "...a hub pipe from the islands and levels")
	check((ed._hub_choices("island_prop", "kind")[0] as Array).has("lamp") and ed._hub_choices("walker", "dir").is_empty(),
		"...an island prop from the islands' props; other things keep their plain fields")
	ed._refresh_previews()
	await get_tree().process_frame
	var door_look := false
	for pv in ed.previews.get_children():
		for k in pv.get_children():
			if k is Entity and k.type == "level_door":
				door_look = true
	check(door_look, "a level entrance shows its own look in the editor")
	print("    (placed: %s)" % str(hub_types.slice(n)))
	ed.level.entity_defs = ed.level.entity_defs.filter(func(e: Dictionary) -> bool: return not str(e.type) in hub_kinds)
	ed._refresh_previews()
	# the editors' shared tabs: 2D Level (here), 3D, Island
	var tabs: Node = ed.find_child("EditorTabs", true, false)
	check(tabs != null and tabs.get_child_count() == 3 and (tabs.get_node("Tab_2d") as Button).button_pressed
		and not (tabs.get_node("Tab_3d") as Button).button_pressed,
		"the level editor starts its bar with the editors' tabs: 2D Level (here), 3D, Island")
	# the side panels: dragged wider, the palette flows into more columns, and both editors keep the width
	ed._panel_width(EditorPanels.LEFT_KEY, 480.0)
	await get_tree().process_frame
	check(is_equal_approx(ed.PANEL_W, 480.0) and ed._pal_cols >= 2 and is_equal_approx(EditorPanels.left_width(), 480.0),
		"a side panel dragged wider stays that wide (the palette in %d columns), for both editors" % ed._pal_cols)
	ed._panel_width(EditorPanels.LEFT_KEY, EditorPanels.LEFT_DEFAULT)
	await get_tree().process_frame
	check(ed._pal_cols == EditorPanels.columns(ed._px(EditorPanels.LEFT_DEFAULT), ed.ui_scale), "...and back")
	var text: String = ed.format_level(ed.level.to_dict())
	check(JSON.parse_string(text) is Dictionary, "saved format is valid JSON")
	ed._playtest(false)
	for i in 30:
		await get_tree().physics_frame
	var world := get_tree().current_scene as World
	check(world != null and world.from_editor and world.players.size() >= 1, "playtest starts a stage from the editor")
	world._pause(0)
	world._pause_sel = 2
	world._pause_menu_input()  # no input: nothing happens
	world._change_scene("res://scenes/editor.tscn")
	for i in 20:
		await get_tree().process_frame
	ed = get_tree().current_scene
	check(ed != null and ed.has_method("undo") and ed.level.entity_defs.size() == n and ed.level.ch_str(10, 5) == "#",
		"back in the editor with the unsaved edits")
	await _tools(ed)
	await _creator()
	print("\n%d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)


## The painting modes, area copy / paste / mirror, the checker, links and saving.
func _tools(ed) -> void:
	ed._open_dict(Level.blank(60, 16), "")
	var lvl: Level = ed.level
	ed._set_tool("%")
	ed._set_mode("line")
	ed._press_left(Vector2i(5, 3), false)
	ed._release_left(Vector2i(12, 3))
	check(lvl.ch_str(5, 3) == "%" and lvl.ch_str(9, 3) == "%" and lvl.ch_str(12, 3) == "%", "line mode paints a line")
	ed._set_mode("rect")
	ed._press_left(Vector2i(20, 2), false)
	ed._release_left(Vector2i(23, 4))
	check(lvl.ch_str(20, 2) == "%" and lvl.ch_str(23, 4) == "%" and lvl.ch_str(24, 4) == ".", "rect mode fills a box")
	ed._set_tool("~")
	ed._set_mode("fill")
	ed._press_left(Vector2i(21, 3), false)
	ed._release_left(Vector2i(21, 3))
	check(lvl.ch_str(20, 2) == "~" and lvl.ch_str(23, 4) == "~" and lvl.ch_str(5, 3) == "%", "fill only floods the connected area")
	ed._set_mode("brush")
	ed._set_tool("#")
	ed.brush = 3
	ed._press_left(Vector2i(40, 6), false)
	ed._release_left(Vector2i(40, 6))
	check(lvl.ch_str(39, 5) == "#" and lvl.ch_str(41, 7) == "#", "a size-3 brush paints a 3x3 square")
	ed.brush = 1
	ed._set_mode("pick")
	ed._press_left(Vector2i(6, 3), false)
	check(ed.tool == "%" and ed.mode == "brush", "pick takes the tile under the cursor")
	# ? blocks: the "Holds" pick goes into the ones painted, is saved, and the eyedropper takes it back
	ed._set_tool("?")
	lvl.paint_item = "fire_flower"
	ed._press_left(Vector2i(44, 4), false)
	ed._release_left(Vector2i(44, 4))
	check(lvl.block_items.get(Vector2i(44, 4), "") == "fire_flower", "a ? block painted with Holds: Fire Flower holds one")
	check(str((lvl.to_dict().get("blocks", {}) as Dictionary).get("44,4", "")) == "fire_flower", "...and it's saved with the level")
	var written: Variant = JSON.parse_string(ed.format_level(lvl.to_dict()))
	check(written is Dictionary and str((written as Dictionary).get("blocks", {}).get("44,4", "")) == "fire_flower", "...into the level's file too")
	lvl.paint_item = ""
	ed._set_mode("pick")
	ed._press_left(Vector2i(44, 4), false)
	check(lvl.paint_item == "fire_flower" and ed.tool == "?", "...and the eyedropper takes what it holds")
	lvl.paint_item = ""
	ed._set_tool("#")
	ed._press_left(Vector2i(44, 4), false)
	ed._release_left(Vector2i(44, 4))
	check(not lvl.block_items.has(Vector2i(44, 4)), "...painting over it clears it")

	# area: copy, mirror, paste with entities
	lvl.set_ch(30, 10, "/")
	ed._set_tool("e:walker")
	ed._press_left(Vector2i(31, 10), false)
	ed._release_left(Vector2i(31, 10))
	lvl.entity_defs[-1]["dir"] = -1
	ed._set_mode("area")
	ed._press_left(Vector2i(30, 9), false)
	ed._drag_left(Vector2i(32, 10))
	ed._release_left(Vector2i(32, 10))
	check(ed.area == Rect2i(30, 9, 3, 2), "area mode selects a box")
	var before: int = lvl.entity_defs.size()
	check(ed._copy_area() and ed.clipboard.ents.size() == 1, "copy takes tiles and things")
	ed._mirror_clipboard()
	ed._start_paste()
	ed._press_left(Vector2i(45, 9), false)
	check(lvl.ch_str(47, 10) == "\\" and lvl.entity_defs.size() == before + 1 and int(lvl.entity_defs[-1].x) == 46
		and int(lvl.entity_defs[-1].dir) == 1, "a mirrored paste flips slopes and things")
	ed.area = Rect2i(45, 9, 3, 2)
	ed._clear_area()
	check(lvl.ch_str(47, 10) == "." and lvl.entity_defs.size() == before, "clearing an area removes its tiles and things")

	# warps, checker, saving
	ed._set_mode("brush")
	var pipe_cells: Array[Vector2i] = [Vector2i(10, 12), Vector2i(11, 12), Vector2i(50, 12), Vector2i(51, 12)]
	lvl.set_cells(pipe_cells, "p")
	ed._set_tool("e:warp")
	ed._press_left(Vector2i(10, 12), false)
	ed._release_left(Vector2i(10, 12))
	ed._press_left(Vector2i(50, 12), false)
	ed._release_left(Vector2i(50, 12))
	var w1: Dictionary = lvl.entity_defs[-2]
	var w2: Dictionary = lvl.entity_defs[-1]
	check(str(w1.id) != str(w2.id), "new warps get their own names")
	w1["to"] = "zz"
	var probs := EditorCheck.run(lvl)
	check(probs.any(func(p: Dictionary) -> bool: return str(p.text).contains("doesn't exist")), "the checker catches a warp to nowhere")
	check(probs.any(func(p: Dictionary) -> bool: return str(p.text).contains("No goal")), "the checker catches a missing goal")
	w1["to"] = w2.id
	probs = EditorCheck.run(lvl)
	check(not probs.any(func(p: Dictionary) -> bool: return str(p.text).contains("doesn't exist")), "linking the warp fixes it")
	var held_plate := {"type": "plate", "x": 20, "y": 12, "need": 2, "channel": 6, "latch": false}
	var held_gate := {"type": "gate", "x": 24, "y": 12, "channel": 6, "h": 3, "invert": false}
	lvl.entity_defs.append_array([held_plate, held_gate])
	probs = EditorCheck.run(lvl)
	check(probs.any(func(p: Dictionary) -> bool: return str(p.text).contains("while its plate is held")), "the checker warns about a gate only a held plate opens")
	held_plate["latch"] = true
	probs = EditorCheck.run(lvl)
	check(not probs.any(func(p: Dictionary) -> bool: return str(p.text).contains("while its plate is held")), "...and latching the plate settles it")
	lvl.entity_defs.erase(held_plate)
	lvl.entity_defs.erase(held_gate)
	lvl.music = "boss"
	lvl.minigame = {"mode": "coin_rush", "time": 45}
	var d = JSON.parse_string(ed.format_level(lvl.to_dict()))
	check(d is Dictionary and d.get("music") == "boss" and d.get("minigame", {}).get("mode") == "coin_rush",
		"saving keeps the music and minigame settings")
	ed._autosave()
	check(FileAccess.file_exists(ed.AUTOSAVE), "autosave writes a file")
	ed._open_dict(Level.blank(30, 14), "")
	ed._restore_autosave()
	check(ed.level.width == 60 and ed.level.music == "boss", "the autosave can be restored")
	DirAccess.remove_absolute(ed.AUTOSAVE)
	await _clipboard_and_history(ed)
	_new_tools(ed)
	var noisy: Array[String] = []
	for p in Session.LEVELS + ["res://levels/minigames/coin_rush.json", "res://levels/minigames/king_of_the_hill.json",
			"res://levels/minigames/survival.json"]:
		var shipped := Level.load_file(p)
		for pr: Dictionary in EditorCheck.run(shipped):
			if pr.error:
				noisy.append("%s: %s" % [p.get_file(), pr.text])
		shipped.free()
	check(noisy.is_empty(), "the checker finds no errors in the shipped levels %s" % str(noisy))
	ed._set_ui_scale(1.3)
	check(absf(ed.ui_scale - 1.3) < 0.01 and ed._palette_buttons.has("#"), "text size can change (UI rebuilt)")
	ed._set_ui_scale(1.0)


## Box / Replace modes, stamps (built-in, saved, linked warps), the view
## switches, mirrored conveyors, the newer things, high contrast, and the search
## box handing the keys back to the level.
func _new_tools(ed) -> void:
	ed._open_dict(Level.blank(60, 16), "")
	var lvl: Level = ed.level
	ed._set_tool("#")
	ed._set_mode("box")
	ed._press_left(Vector2i(5, 2), false)
	ed._release_left(Vector2i(9, 6))
	check(lvl.ch_str(5, 2) == "#" and lvl.ch_str(9, 6) == "#" and lvl.ch_str(7, 4) == ".", "box mode draws a hollow box")
	ed._set_tool("I")
	ed._set_mode("replace")
	ed._press_left(Vector2i(5, 2), false)
	ed._release_left(Vector2i(5, 2))
	check(lvl.ch_str(9, 6) == "I" and lvl.ch_str(0, 15) == "I", "replace swaps every tile like the one clicked")
	ed.area = Rect2i(0, 13, 10, 3)
	ed._set_tool("<")
	ed._press_left(Vector2i(2, 14), false)
	ed._release_left(Vector2i(2, 14))
	check(lvl.ch_str(2, 14) == "<" and lvl.ch_str(20, 14) == "I", "...only inside the Area when one is selected")
	ed.area = Rect2i(0, 14, 3, 1)
	ed._copy_area()
	ed._mirror_clipboard()
	check(str(ed.clipboard.rows[0]).contains(">") and not str(ed.clipboard.rows[0]).contains("<"), "mirroring flips conveyors")
	ed.area = Rect2i()

	# stamps
	var pair: Dictionary = ed.BUILTIN_STAMPS.filter(func(s: Dictionary) -> bool: return s.name == "Warp pair")[0]
	ed._set_mode("brush")
	ed._use_stamp(pair)
	check(ed.pasting, "a stamp starts a paste")
	ed._press_left(Vector2i(20, 8), false)
	ed._release_left(Vector2i(20, 8))
	var warps: Array = lvl.entity_defs.filter(func(e: Dictionary) -> bool: return e.type == "warp")
	check(warps.size() == 2 and str(warps[0].to) == str(warps[1].id) and str(warps[1].to) == str(warps[0].id)
		and lvl.ch_str(26, 9) == "p", "the warp pair stamp lands with its pipes linked to each other")
	ed._use_stamp(pair)
	ed._press_left(Vector2i(40, 8), false)
	ed._release_left(Vector2i(40, 8))
	warps = lvl.entity_defs.filter(func(e: Dictionary) -> bool: return e.type == "warp")
	var ids := {}
	for w: Dictionary in warps:
		ids[str(w.id)] = true
	check(warps.size() == 4 and ids.size() == 4 and str(warps[2].to) == str(warps[3].id),
		"a second pair gets new names and is still linked")
	var had: int = ed._user_stamps().size()
	ed.area = Rect2i(5, 2, 5, 5)
	ed._show_inspector()
	ed._stamp_name.text = "test box"
	ed._save_stamp()
	var mine: Array = ed._user_stamps()
	check(mine.size() == had + 1 and mine[-1].name == "test box" and int(mine[-1].w) == 5, "an Area can be saved as a stamp")
	ed._delete_stamp(mine.size() - 1)
	check(ed._user_stamps().size() == had, "...and deleted again")
	ed.area = Rect2i()

	# view switches
	_press(ed, KEY_V)
	check(not ed.show_things and not ed.previews.visible and not (ed._toggles["things"] as Button).button_pressed,
		"V hides things (and its button follows)")
	_press(ed, KEY_V)
	_press(ed, KEY_J)
	check(ed.show_jump and (ed._toggles["jump"] as Button).button_pressed, "J shows the jump reach guide")
	_press(ed, KEY_J)

	# the newer things
	var types := ["fan", "saw", "bumper", "pswitch", "heart", "scenery"]
	for i in types.size():
		ed._set_tool("e:" + types[i])
		ed._press_left(Vector2i(30 + i * 3, 12), false)
		ed._release_left(Vector2i(30 + i * 3, 12))
	var placed: Array = lvl.entity_defs.map(func(e: Dictionary) -> String: return str(e.type))
	check(types.all(func(t: String) -> bool: return placed.has(t)), "the newer things can all be placed")
	var fan: Dictionary = lvl.entity_defs.filter(func(e: Dictionary) -> bool: return e.type == "fan")[0]
	check(ed.footprint(fan).size.x == 2, "a fan covers its width")

	# the palette names every entry and sorts each group by name
	var flag_btn: Button = ed._palette_buttons["e:goal_interact"]
	check(flag_btn.text == "Red Flag (Grab)" and flag_btn.icon != null and _reddish(flag_btn.icon)
		and (ed._palette_buttons["e:walker"] as Button).text == "Walker" and (ed._palette_buttons["#"] as Button).text == "Ground",
		"palette entries show their name next to the icon (the red flag looks red)")
	var enemies_grid: Control = ed._palette_buttons["e:walker"].get_parent()
	var names: Array = enemies_grid.get_children().map(func(b: Button) -> String: return b.text)
	var sorted_names := names.duplicate()
	sorted_names.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	check(names.size() > 10 and names == sorted_names, "...in A-Z order within each group")
	check(ed._preview_sheet({"type": "goal_interact"}) == "goal_red", "a placed red flag is drawn red in the editor too")

	# the search box hands the keys back
	ed._search.grab_focus()
	ed._search.text = "spring"
	ed._filter_palette("spring")
	check((ed._palette_buttons["e:spring"] as Button).visible and not (ed._palette_buttons["e:walker"] as Button).visible,
		"search filters the palette")
	ed._filter_palette("enemy")
	check((ed._palette_buttons["e:walker"] as Button).visible and not (ed._palette_buttons["e:spring"] as Button).visible,
		"search knows kinds of things (\"enemy\")")
	check(ed._typing(), "clicking into the search box takes the keys, to type")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_MIDDLE
	click.pressed = true
	ed._unhandled_input(click)
	click.pressed = false
	ed._unhandled_input(click)
	check(not ed._typing(), "clicking the level gives the keys back (WASD pans again)")
	ed._search.grab_focus()
	ed._search.text = "spring"
	ed._filter_palette("spring")
	ed._search_pick("spring")
	check(ed.tool == "e:spring" and not ed._typing(), "Enter picks the first match and lets go of the keys")
	ed._search.grab_focus()
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	ed._search_keys(esc)
	check(ed._search.text == "" and not ed._typing() and (ed._palette_buttons["e:walker"] as Button).visible,
		"Esc clears the search")
	ed._toggle_contrast()
	check(ed.contrast and ed._palette_buttons.has("#") and ed._palette_buttons.has("e:fan"), "high contrast rebuilds the UI")
	ed._toggle_contrast()


func _press(ed, key: Key, ctrl := false, shift := false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	ev.ctrl_pressed = ctrl
	ev.shift_pressed = shift
	ed._key(ev)


## Undo / redo buttons, Ctrl+C / Ctrl+V on single things, duplicate, select all, nudging.
func _clipboard_and_history(ed) -> void:
	ed._open_dict(Level.blank(60, 16), "")
	var lvl: Level = ed.level
	var undo_btn: Button = ed._history_btns.filter(func(b: Button) -> bool: return not b.has_meta("icon_only"))[0]
	var undo_icon: Button = ed._history_btns[0]  # the top bar's icon-only one
	check(undo_icon.has_meta("icon_only") and undo_icon.disabled and undo_icon.accessibility_name != "",
		"the top bar's Undo is an icon with a screen-reader name")
	check(undo_btn.disabled and undo_btn.text == "Undo", "Undo starts greyed out")
	ed._set_mode("brush")
	ed._set_tool("e:walker")
	ed._press_left(Vector2i(8, 12), false)
	ed._release_left(Vector2i(8, 12))
	lvl.entity_defs[-1]["speed"] = 90
	check(not undo_btn.disabled and undo_btn.text == "Undo (1)" and ed._save_btn.text == "Save *",
		"Undo shows how many steps it has; Save shows unsaved changes")
	_press(ed, KEY_C, true)
	check(ed.clipboard.ents.size() == 1 and ed.clipboard.ents[0].type == "walker", "Ctrl+C copies the selected thing")
	_press(ed, KEY_V, true)
	check(ed.pasting, "Ctrl+V starts a paste")
	ed._press_left(Vector2i(20, 12), false)
	ed._release_left(Vector2i(20, 12))
	var pasted: Dictionary = lvl.entity_defs[-1]
	check(lvl.entity_defs.size() == 2 and int(pasted.x) == 20 and int(pasted.speed) == 90 and ed.selected == 1,
		"...and a click pastes it, settings and all, selected")
	_press(ed, KEY_D, true)
	check(lvl.entity_defs.size() == 3 and int(lvl.entity_defs[-1].x) == 21, "Ctrl+D duplicates it right next to itself")
	_press(ed, KEY_RIGHT)
	_press(ed, KEY_UP)
	check(int(lvl.entity_defs[ed.selected].x) == 22 and int(lvl.entity_defs[ed.selected].y) == 11, "arrow keys nudge the selection")
	_press(ed, KEY_X, true)
	check(lvl.entity_defs.size() == 2 and ed.clipboard.ents.size() == 1, "Ctrl+X cuts it")
	var steps: int = ed._undo.size()
	_press(ed, KEY_Z, true)
	_press(ed, KEY_Z, true)
	check(ed._undo.size() == steps - 2 and ed._redo.size() == 2 and not (ed._history_btns[1] as Button).disabled,
		"Ctrl+Z undoes, and Redo lights up")
	_press(ed, KEY_Y, true)
	check(ed._redo.size() == 1, "Ctrl+Y redoes")

	# areas
	ed.selected = -1
	lvl.set_ch(30, 5, "B")
	_press(ed, KEY_A, true)
	check(ed.area == Rect2i(0, 0, 60, 16) and ed.mode == "area", "Ctrl+A selects the whole level")
	ed.area = Rect2i(30, 5, 2, 1)
	_press(ed, KEY_D, true)
	check(lvl.ch_str(32, 5) == "B" and ed.area.position == Vector2i(32, 5), "Ctrl+D duplicates an area beside itself")
	ed._set_tool("%")
	ed._fill_area("%")
	check(lvl.ch_str(32, 5) == "%" and lvl.ch_str(33, 5) == "%", "an area can be filled with the current tile")
	_press(ed, KEY_E)
	check(ed.tool == ".", "E picks the eraser")

	# the clipboard outlives the editor scene (playtests) and reads clean numbers back
	var clip: Dictionary = ed.clipboard
	check(ed._shared_clip == clip, "the clipboard is kept for the next editor visit")
	var back: Dictionary = ed._whole(JSON.parse_string(JSON.stringify({"n": 60, "f": 1.5, "a": [2]})))
	check(back.n is int and back.f is float and back.a[0] is int, "clipboard text comes back with whole numbers intact")
	_press(ed, KEY_HOME)
	check(ed.cam.zoom.x < 0.6, "Home zooms out to fit the level")


## Some clearly red pixels in it (the red flag's palette icon, trimmed to its flag).
func _reddish(tex: Texture2D) -> bool:
	var img := tex.get_image()
	if img == null:
		return false
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and c.r > 0.6 and c.g < 0.35 and c.b < 0.35:
				return true
	return false


## The creation tool (Creator): both editors in one scene, switching tabs at once and keeping their state.
func _creator() -> void:
	get_tree().change_scene_to_file(Creator.scene_for("level"))
	for i in 10:
		await get_tree().process_frame
	var c = get_tree().current_scene
	check(c is Creator and c.shown() != null and c.shown().level != null, "the creation tool opens on the level editor")
	if not c is Creator:
		return
	var le = c.shown()
	le._open_dict(Level.blank(60, 16), "")
	le._set_tool("#")
	le._set_mode("brush")
	le._press_left(Vector2i(4, 4), false)
	le._release_left(Vector2i(4, 4))
	le.cam.position = Vector2(777, 333)
	var undo_n: int = le._undo.size()
	le._pick_tab("island")
	for i in 5:
		await get_tree().process_frame
	var ie = c.shown()
	check(ie != le and ie.has_method("_play_map") and not le.visible and le.process_mode == Node.PROCESS_MODE_DISABLED
		and get_tree().current_scene == c, "the Island tab switches at once (same scene), the level editor put away")
	var island: String = ie.path
	ie._pick_tab("2d")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == le and le.visible and le.cam.position == Vector2(777, 333) and le._undo.size() == undo_n
		and le.level.ch_str(4, 4) == "#" and le.dirty, "back on 2D Level: the same unsaved level, view and undo")
	le._pick_tab("3d")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == ie and not ie.section_edit.is_empty() and str(ie.section_edit.get("path", "")) != ""
		and le.level.sections.is_empty(), "3D with a level with no 3D part: the 3D levels' list, no section added to it")
	# the 3D tab's list: every 3D level and the 2D levels' 3D sections - not the islands
	var labels: Array[String] = []
	for k in ie._map_list.item_count:
		labels.append(ie._map_list.get_item_text(k))
	var whole := labels.filter(func(t: String) -> bool: return t.begins_with("3D  "))
	check(whole.size() >= 10 and labels.any(func(t: String) -> bool: return t.contains("The Coop Rumble"))
		and labels.any(func(t: String) -> bool: return t.contains("Slime Summit")),
		"the 3D tab lists the 3D levels (%d, The Coop Rumble and Slime Summit among them)" % whole.size())
	check(not labels.any(func(t: String) -> bool: return t.begins_with("World ")), "...and no islands")
	check(labels.any(func(t: String) -> bool: return t.contains("  >  ")), "...and the 2D levels' 3D sections")
	var pick := -1
	for k in ie._map_list.item_count:
		if ie._map_list.get_item_text(k).contains("The Coop Rumble"):
			pick = k
	check(pick >= 0 and str(ie._map_list.get_item_metadata(pick)) == "__sec__|res://levels/chicken_3d.json|main",
		"...The Coop Rumble opens its own file")
	if pick >= 0:  # (only a 3D level looked at: nothing to lose, it just opens)
		ie._ask_discard(str(ie._map_list.get_item_metadata(pick)))
		check(not ie._confirm.visible and str(ie.section_edit.get("path", "")) == "res://levels/chicken_3d.json",
			"...and picking one just opens it")
	# edit the picked 3D level: 2D Level now asks before replacing the unsaved waiting level
	ie.dirty = true
	ie._pick_tab("2d")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == ie and ie._confirm.visible and str(ie.section_edit.get("path", "")) == "res://levels/chicken_3d.json",
		"2D Level from an edited picked-from-list 3D level, with a dirty waiting level: asks first")
	ie._confirm.hide()
	ie.dirty = false
	ie._pick_tab("2d")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == le and le.level.sections.is_empty() and le.level.ch_str(4, 4) == "#" and le.dirty
		and le._undo.size() == undo_n, "2D Level: back to the same unsaved level, still with no 3D part")
	le._pick_tab("island")  # the Island Editor's own 3D tab, with that level waiting: the list too
	for i in 5:
		await get_tree().process_frame
	ie._pick_tab("3d")
	for i in 5:
		await get_tree().process_frame
	check(str(ie.section_edit.get("path", "")) != "" and not Session.editor_stash.is_empty() and (Session.editor_stash.level.get("sections", {}) as Dictionary).is_empty(),
		"Island > 3D: the 3D levels' list too, the level still waiting with no section")
	ie._pick_tab("island")
	for i in 5:
		await get_tree().process_frame
	ie._pick_tab("2d")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == le and le.level.sections.is_empty() and le.level.ch_str(4, 4) == "#" and le.dirty,
		"...and 3D > Island > 2D Level: still the same level")
	le._edit_section("")  # the Level panel's "New 3D section": that one does add one
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == ie and str(ie.section_edit.get("path", "x")) == "", "New 3D section opens the level's new section")
	if pick >= 0:  # (the level held here has unsaved changes: picking another asks first)
		ie._ask_discard(str(ie._map_list.get_item_metadata(pick)))
		check(ie._confirm.visible and str(ie.section_edit.get("path", "")) != "res://levels/chicken_3d.json",
			"...and with the level's changes unsaved, picking another from the list asks first")
		ie._confirm.hide()
	ie._pick_tab("2d")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == le and le.level.sections.size() == 1 and le.level.ch_str(4, 4) == "#",
		"2D Level brings the level back with its section")
	le._pick_tab("island")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == ie and ie.section_edit.is_empty() and ie.path == island, "Island: the island from before, not the section")
	ie._edit_level("res://levels/w1_2.json")
	for i in 5:
		await get_tree().process_frame
	check(c.shown() == le and le._confirm.visible, "\"Edit this level\" asks first when the open level has unsaved changes")
	le._confirm.hide()
