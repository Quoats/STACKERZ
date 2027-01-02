extends Node

## Phone layout check (not one of run_tests' suites unless listed there): the main menu, the lobby and
## the full inventory at a phone's size and UI scale, all on screen.
##   godot --headless --path . res://tests/phone_fit.tscn

var failed := 0
var passed := 0


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  ", what)


func _ready() -> void:
	if name != "PhoneFit":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "PhoneFit"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	for shape: Array in [[Vector2i(1704, 786), 1.36, "phone landscape"], [Vector2i(1480, 684), 1.5, "small phone landscape"],
			[Vector2i(2340, 1080), 1.0, "desktop wide"]]:
		await _try(shape[0], shape[1], shape[2])
	await _phone_menu()
	await _map_cards()
	await _toast_fit()
	await _split_hud()
	await _panel_rows()
	_touch_pad()
	_rich_twice()
	print("PHONEFIT %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## A heading coloured twice (a little menu redrawn as its cursor moves): the plain words stay visible,
## not only the coloured player tag.
## The on-screen controls are one more pad (TouchPad.DEVICE): its buttons and stick come out as a pad's.
func _touch_pad() -> void:
	TouchPad.test_on = true
	check(InputHub.pads().has(TouchPad.DEVICE), "PHONEFIT touch: the on-screen controls are one of the pads")
	check(InputHub.device_name(TouchPad.DEVICE) == "Touch" and InputHub.pad_name(TouchPad.DEVICE) == "Touch", "PHONEFIT touch: called Touch")
	var was := InputHub.in_play
	InputHub.in_play = true
	TouchPad._held[JOY_BUTTON_A] = true
	check(int(InputHub.read(TouchPad.DEVICE).z) & InputFrame.JUMP != 0, "PHONEFIT touch: Jump (A) jumps")
	TouchPad._held.clear()
	TouchPad._held[JOY_BUTTON_X] = true
	TouchPad._held[JOY_BUTTON_Y] = true
	TouchPad._held[JOY_BUTTON_RIGHT_SHOULDER] = true
	var b := int(InputHub.read(TouchPad.DEVICE).z)
	check(b & InputFrame.RUN != 0 and b & InputFrame.SPIN != 0 and b & InputFrame.GRAB != 0, "PHONEFIT touch: Run, Spin, Grab")
	TouchPad._held.clear()
	TouchPad._axes[JOY_AXIS_TRIGGER_RIGHT] = 1.0
	TouchPad._axes[JOY_AXIS_TRIGGER_LEFT] = 1.0
	b = int(InputHub.read(TouchPad.DEVICE).z)
	check(b & InputFrame.POUND != 0 and b & InputFrame.CROUCH != 0, "PHONEFIT touch: Pound (RT) and Roll (LT)")
	TouchPad._axes.clear()
	TouchPad._axes[JOY_AXIS_LEFT_X] = 1.0
	var v := InputHub.read(TouchPad.DEVICE)
	check(v.x > 0.9 and absf(v.y) < 0.1, "PHONEFIT touch: the stick steers (%s)" % v)
	TouchPad._axes.clear()
	InputHub.in_play = was
	# every button says what it does (no bare pad letters), in play and in the menus
	var pad := TouchPad.new()
	add_child(pad)
	for m: int in [TouchPad.Mode.PLAY, TouchPad.Mode.MENU]:
		pad.mode = m
		pad._lay_out(Vector2(1920, 1080))
		for btn: Dictionary in pad._buttons:
			var words := pad._live_label(str(btn.label))
			check(not words in ["A", "B", "X", "Y", "LB", "RB", "LT", "RT"] and words.length() >= 2,
				"PHONEFIT touch: a button names what it does (%s)" % words)
			check(not words.begins_with("$"), "PHONEFIT touch: a live label resolves (%s)" % words)
	check(pad._live_label("$GRAB") == "GRAB" and pad._live_label("$READY") in ["JOIN", "READY"], "PHONEFIT touch: live labels")
	_pinching(pad)
	pad.queue_free()
	# held upright with Allow portrait off: the touch controls hide under the turn-sideways cover
	Session.upright_covered = true
	check(not TouchPad.active(), "PHONEFIT portrait: covered")
	Session.upright_covered = false
	TouchPad.test_on = false
	check(SettingsRows.GRAPHICS_KEYS.has("allow_portrait") and Session.DEFAULT_SETTINGS.get("allow_portrait") == false,
		"PHONEFIT portrait: Graphics has Allow portrait, off by default")


func _rich_twice() -> void:
	var l := Hud.pixel_label(30, Color.WHITE)
	add_child(l)
	l.text = "P1 Paused  1/9"
	Hud.rich(l)
	l.text = "P1 Paused  2/9"
	Hud.rich(l)
	var r := l.get_node_or_null("Rich") as UiText
	check(r != null and r.color.a > 0.9 and r.text == "P1 Paused  2/9", "a heading coloured twice keeps its plain words visible")
	l.text = "Paused"
	Hud.rich(l)
	check(l.get_theme_color("font_color").a > 0.9, "...and once it has no colours left, it's plain and visible")
	l.queue_free()


func _on_screen(c: Control, what: String) -> void:
	if c == null or not c.is_visible_in_tree():
		check(false, what + ": not showing")
		return
	var view := get_tree().root.get_visible_rect()
	var r := c.get_global_rect()
	var s := c.get_global_transform().get_scale()
	r = Rect2(c.get_global_transform().origin, c.size * s)
	check(view.grow(2.0).encloses(r), "%s on screen (%s in %s)" % [what, str(r), str(view.size)])


## The main menu and lobby as a phone's browser builds them (Session.phone_web() forced on): two
## columns of buttons big enough to tap, nothing a phone can't use, and no keyboard talk.
func _phone_menu() -> void:
	var root := get_tree().root
	root.size = Vector2i(1480, 684)
	root.content_scale_factor = 1.5
	Session.set("_ui_scale", 1.5)
	Session._phone = 1
	Net.leave()
	Net.lobby.clear()
	Session.lobby_front = true
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	for i in 30:
		await get_tree().process_frame
	var lb := get_tree().current_scene
	var front: Control = lb.get("_front_list")
	_on_screen(front, "phone: main menu")
	var texts := PackedStringArray()
	var local: Button = null
	for b in front.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
		if (b as Button).text == "Local Play":
			local = b
	check(not texts.has("Exit game") and not texts.has("Connect Wii Remote"), "phone: no Exit game or Connect Wii Remote (%s)" % ", ".join(texts))
	var grid := front.find_children("*", "GridContainer", false, false)
	check(grid.size() == 1 and (grid[0] as GridContainer).columns == 2, "phone: the menu is two columns")
	if local != null:
		var tall := local.size.y * local.get_global_transform().get_scale().y / root.get_visible_rect().size.y
		check(tall >= 0.07, "phone: a menu button is at least 7%% of the screen tall (%.3f)" % tall)
	lb.call("_show_page", "")
	for i in 5:
		await get_tree().process_frame
	var help := str((lb.get("_help") as Label).text)
	check(help.begins_with("Connect a Bluetooth controller") and not help.contains("keyboard"), "phone: lobby hint asks for a controller (%s)" % help)
	var banner := str((lb.get("_banner") as Label).text)
	check(not banner.contains("Space") and not banner.contains("Enter"), "phone: the banner is pad-only (%s)" % banner)
	# Settings and Graphics: full size, scrolled with a finger - every control tall enough for a thumb
	for g in ["graphics", "settings"]:
		SettingsRows.group = g
		lb.call("_toggle_settings")
		for i in 8:
			await get_tree().process_frame
		var sp := lb.get_node_or_null("SettingsPanel") as Control
		var shortest := 1.0
		var n := 0
		if sp != null:
			for c in sp.find_children("*", "", true, false):
				if (c is CheckButton or c is OptionButton or c is HSlider or c is Button) and (c as Control).is_visible_in_tree():
					n += 1
					shortest = minf(shortest, (c as Control).size.y * (c as Control).get_global_transform().get_scale().y / root.get_visible_rect().size.y)
		check(sp != null and sp.get_node_or_null("VBoxContainer/SettingsScroll") != null or (sp != null and sp.find_children("SettingsScroll", "", true, false).size() == 1),
			"phone: %s scrolls instead of shrinking" % g)
		check(n > 0 and shortest >= 0.07, "phone: every %s control is at least 7%% of the screen tall (%d, shortest %.3f)" % [g, n, shortest])
		lb.call("_toggle_settings")
		for i in 3:
			await get_tree().process_frame
	# no button's words cut off (Save slots showed "Playin")
	Net.add_bot()
	for pair: Array in [["_toggle_slots", "SlotsPanel"], ["_toggle_stickers", "StickersPanel"], ["_toggle_bots", "BotsPanel"]]:
		lb.call(pair[0])
		for i in 8:
			await get_tree().process_frame
		var pn := lb.get_node_or_null(pair[1]) as Control
		var cut := PackedStringArray()
		if pn != null:
			for c in pn.find_children("*", "Button", true, false):
				var b := c as Button
				if not b.is_visible_in_tree() or b.text == "" or b.clip_text:
					continue
				var font := b.get_theme_font("font")
				var fs := b.get_theme_font_size("font_size")
				var need := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var box := b.get_theme_stylebox("normal")
				var room := b.size.x - (box.get_margin(SIDE_LEFT) + box.get_margin(SIDE_RIGHT) if box != null else 0.0)
				if need > room + 1.0:
					cut.append("%s (%d > %d)" % [b.text, need, room])
		check(pn != null and cut.is_empty(), "phone: %s buttons fit their words %s" % [pair[1], ", ".join(cut)])
		lb.call(pair[0])
		for i in 3:
			await get_tree().process_frame
	Session._phone = -1


## Ten players on the island on a phone: the top cards don't squeeze in between the corner plates (three rows
## of two down the middle of the screen) - they go under them, one row across, like the bottom ones.
func _map_cards() -> void:
	var root := get_tree().root
	root.size = Vector2i(1480, 684)
	root.content_scale_factor = 1.5
	var hud := Hud.new()
	add_child(hud)
	await get_tree().process_frame
	hud.set_title("WORLD 1   Sunny Meadows")
	var tally := Hud._plate()  # (the island's tally, as world_map builds it)
	tally.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tally.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tally.offset_left = -14
	tally.offset_right = -14
	tally.offset_top = 12
	hud.add_child(tally)
	hud.avoid_top.append(tally)
	var words := Hud.pixel_label(22, Color(0.75, 0.85, 1.0))
	words.text = "Team coins  O 0    Crowns  O 0    Acorns  O 0"
	tally.add_child(words)
	var roster: Array = []
	for i in 10:
		roster.append({slot = i, color = i})
	hud.roster_cards(roster)
	for i in 6:
		await get_tree().process_frame
	check(hud._chips.columns == 5 and hud._chips_top.columns == 5,
		"phone: ten players' island cards go five across, top and bottom (%d, %d)" % [hud._chips.columns, hud._chips_top.columns])
	var clear := true
	for c in hud._chips_top.get_children():
		var r := (c as Control).get_global_rect().grow(-1.0)
		for p: Control in [hud._info_plate, tally]:
			clear = clear and not r.intersects(Rect2(p.global_position, p.size))
	check(clear, "phone: ...and the top ones are clear of the corner plates")
	hud.queue_free()
	await get_tree().process_frame


## Splitscreen on an island, one to eight people, on a computer's screen and a phone's: no piece of the HUD covers
## another or runs off the screen, and everyone's card and compass are in their own window.
func _split_hud() -> void:
	var root := get_tree().root
	var was := Session.roster.duplicate()
	Session.skip_intros = true
	Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
	Session.map_path = "res://maps/world_1.json"
	for many in range(1, 9):
		Session.roster.clear()
		for i in many:
			Session.roster.append({slot = i, device = 100 + i, color = i, hat = i})
		var m: Node = load("res://scenes/map.tscn").instantiate()
		root.add_child(m)
		for shape: Array in [[Vector2i(1920, 1080), 1.0], [Vector2i(1600, 900), 1.0], [Vector2i(1480, 684), 1.5]]:
			root.size = shape[0]
			root.content_scale_factor = shape[1]
			var hud: Hud = m.hud
			hud.flash("Today: Stomp on 12 enemies,  Finish 2 levels,  Reach a goal flag as a stack", 60.0)
			for i in 150:
				await get_tree().process_frame
			var view: Vector2 = root.get_visible_rect().size
			var tag := "%d players, %s" % [many, shape[0]]
			var pieces := {}
			var plates := {"title" = hud._info_plate, "sprouts" = hud._under_title, "hints" = m._hint_plate, "travel" = m._travel_plate, "notice" = m._card}
			for i in hud.avoid_top.size():
				plates["tally%d" % i] = hud.avoid_top[i]
			for slot: int in hud._chips_by_slot:
				plates["card P%d" % (slot + 1)] = hud._chips_by_slot[slot]
			for k: String in plates:
				var c: Control = plates[k]
				if c != null and is_instance_valid(c) and c.is_visible_in_tree() and c.modulate.a > 0.05:
					pieces[k] = c.get_global_rect()
			var rects: Array[Rect2] = m._card_compass_rects()
			for i in rects.size():
				pieces["compass %d" % i] = rects[i]
			pieces["minimap"] = m.minimap_rect()
			pieces["toasts"] = hud.notices_rect()
			check(pieces["toasts"].has_area(), "split HUD, %s: the notice is up" % tag)
			var bad := PackedStringArray()
			var keys := pieces.keys()
			for i in keys.size():
				var r: Rect2 = pieces[keys[i]]
				if not r.has_area():
					continue
				r = r.grow(-1.0)
				if not Rect2(Vector2.ZERO, view).encloses(r):
					bad.append("%s off the screen %s" % [keys[i], r])
				for j in range(i + 1, keys.size()):
					if r.intersects((pieces[keys[j]] as Rect2).grow(-1.0)):
						bad.append("%s on %s %s %s" % [keys[i], keys[j], r, pieces[keys[j]]])
			check(bad.is_empty(), "split HUD, %s: nothing covers anything %s" % [tag, "; ".join(bad)])
			if many > 1:
				var out := PackedStringArray()
				for slot: int in hud._chips_by_slot:
					if not (m.view_rect(slot) as Rect2).encloses((hud._chips_by_slot[slot] as Control).get_global_rect().grow(-1.0)):
						out.append("P%d" % (slot + 1))
				check(m.split.cells.size() == many and out.is_empty(), "split HUD, %s: each card in its own window %s" % [tag, ", ".join(out)])
		m.queue_free()
		await get_tree().process_frame
	Session.roster.assign(was)
	Session.map_path = ""


## A long notice in a 2D level (its corner plates up: title, tally, clock) shrinks to fit between them, or drops in
## under them: it never covers them.
func _toast_fit() -> void:
	var root := get_tree().root
	for shape: Array in [[Vector2i(1920, 1080), 1.0], [Vector2i(1480, 684), 1.5]]:
		root.size = shape[0]
		root.content_scale_factor = shape[1]
		var hud := Hud.new()
		add_child(hud)
		await get_tree().process_frame
		hud.set_title("2-2  Crystal Depths")
		hud.set_time(5.2)
		hud.set_totals(45, [false, false, false], 0, 2)
		hud.set_seeds(5, 5, "seed_pinecone")
		hud.set_greens(8, 10)
		hud.flash("Quoats opened a crystal chest: 100 coins and a very long tail on it", 5.0)
		for i in 40:
			await get_tree().process_frame
		var t: Control = hud._toasts
		var k := t.get_global_transform().get_scale().x
		var r := Rect2(t.get_global_transform() * Vector2.ZERO, t.size * k).grow(-1.0)
		var clear := true
		for p: Control in [hud._info_plate, hud._tally_plate, hud._time_plate]:
			if p.visible:
				clear = clear and not r.intersects(Rect2(p.global_position, p.size))
		if shape[1] == 1.0:
			check(r.position.y < 2.0 and k > 0.95, "...in the gap at the very top, full size (%s, scale %.2f)" % [r, k])
		check(clear and k >= Hud.TOAST_MIN - 0.01, "%s: a long notice keeps clear of the corner plates (scale %.2f, %s)" % [str(shape[0]), k, str(r)])
		hud.queue_free()
		await get_tree().process_frame


## A menu panel redrawn each frame (the Shop): a fresh texture for the same picture isn't laid out again;
## every row's picture sits at the start of its words as the cursor moves, the list scrolled or not, on a
## phone's screen too; scrolled, the Shop's own lines on top stay and there's one "more" mark each way.
func _panel_rows() -> void:
	var root := get_tree().root
	root.size = Vector2i(1480, 684)
	root.content_scale_factor = 2.0
	var hud := Hud.new()
	add_child(hud)
	await get_tree().process_frame
	var lines := func(sel: int) -> Array:  # (like the Shop: its own window of 11, with its own "more" rows)
		var out: Array = ["P1 has 5 coins.", "<  Trails  >", "Up / down: browse"]
		var first := clampi(sel - 3 - 5, 0, 20 - 11)
		for i in range(first, first + 11):
			out.append("Trail number %d:  %d coins" % [i, 100 + i * 10])
		if first > 0:
			out[3] = "^ more ^"
		if first + 11 < 20:
			out[13] = "v more v"
		return out
	var icons := func() -> Dictionary:  # (new textures every call, like Trail.icon)
		var out := {}
		for i in 11:
			var at := AtlasTexture.new()
			at.atlas = Hud.heart()
			at.region = Rect2(0, 0, 8, 8)
			out[3 + i] = {texture = at}
		return out
	var panel: MenuPanel = hud._panel
	hud.show_panel("Shop", lines.call(3), 3, 0, icons.call(), Vector2i(3, 0))
	var laid := panel.layouts
	hud.show_panel("Shop", lines.call(3), 3, 0, icons.call(), Vector2i(3, 0))
	check(panel.layouts == laid, "panel: the same menu with fresh textures isn't laid out again")
	var bad := PackedStringArray()
	var lost := PackedStringArray()
	for sel in range(3, 14):
		hud.show_panel("Shop", lines.call(sel), sel, 0, icons.call(), Vector2i(3, 0))
		await get_tree().process_frame
		var mores := 0
		var tops := 0
		for r: Dictionary in panel.shown_rows():
			if str(r.text).contains("more"):
				mores += 1
			if int(r.line) >= 0 and int(r.line) < 3:
				tops += 1
			if not r.has("icon"):
				continue
			var lead := panel.font.get_string_size("> " if str(r.text).begins_with(">") else "", HORIZONTAL_ALIGNMENT_LEFT, -1, int(r.size)).x
			if absf((r.icon as Rect2).position.x - (float(r.text_x) + lead)) > 1.5 or (r.icon as Rect2).position.x < (r.rect as Rect2).position.x - 1.0:
				bad.append("%d:%s" % [sel, str(r.text).left(16)])
		if tops != 3 or mores > 2:
			lost.append("%d (%d top, %d more)" % [sel, tops, mores])
	check(bad.is_empty(), "panel: each row's picture at the start of its words as the cursor moves %s" % ", ".join(bad.slice(0, 4)))
	check(lost.is_empty(), "panel: scrolled, the Shop's coins / tab / controls lines stay, one \"more\" each way %s" % ", ".join(lost.slice(0, 4)))
	_on_screen(panel, "panel: the scrolled Shop")
	root.content_scale_factor = 1.0
	root.size = Vector2i(1920, 1080)
	await get_tree().process_frame
	hud.show_panel("Shop", lines.call(3), 3, 0, icons.call())
	var kept := panel.get_children()
	hud.show_panel("Shop", lines.call(4), 4, 0, icons.call())
	check(panel.get_children() == kept and not panel.scrolled, "panel: a cursor move makes no new nodes (its pictures are reused)")
	hud.queue_free()
	await get_tree().process_frame


func _try(win: Vector2i, ui: float, label: String) -> void:
	var root := get_tree().root
	root.size = win
	root.content_scale_factor = ui
	Session.set("_ui_scale", ui)
	Net.leave()
	Net.lobby.clear()
	Session.lobby_front = true
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	for i in 30:
		await get_tree().process_frame
	var lb := get_tree().current_scene
	_on_screen(lb.get("_front_list"), label + ": main menu")
	lb.call("_show_page", "")
	Net.lobby_input(InputHub.KB_A, Net.JOIN)
	for i in 20:
		await get_tree().process_frame
	_on_screen(lb.get("_col"), label + ": lobby")
	lb.call("_open_lobby_inventory", 0)
	for i in 20:
		await get_tree().process_frame
	var menu = lb.get("_inv_menu")
	for tab in [MapMenus.Inventory.Tab.POWERS, MapMenus.Inventory.Tab.HATS, MapMenus.Inventory.Tab.LOOKS]:
		menu.tab = tab
		menu.sel = 60 if tab == MapMenus.Inventory.Tab.HATS else 0
		lb.get("_inv_view").call("refresh")
		for i in 6:
			await get_tree().process_frame
		_on_screen(lb.get("_inv_view").get("_card"), "%s: full inventory, tab %d" % [label, tab])
	var sel_box: Control = lb.get("_inv_view").get("_cells")[MapMenus.Inventory.Tab.HATS][60].box
	menu.tab = MapMenus.Inventory.Tab.HATS
	menu.sel = 60
	lb.get("_inv_view").call("refresh")
	await get_tree().process_frame
	var first_box: Control = lb.get("_inv_view").get("_cells")[MapMenus.Inventory.Tab.HATS][0].box
	check(not first_box.visible and lb.get("_inv_view").get("_more_up").visible, label + ": the grid scrolled (the top rows out of view, ^ more ^)")
	check(sel_box.is_visible_in_tree(), label + ": the hat under the cursor is in view")
	lb.call("_close_lobby_inventory")
	for i in 5:
		await get_tree().process_frame
	for pair: Array in [["_toggle_bots", "BotsPanel"], ["_toggle_settings", "SettingsPanel"], ["_toggle_slots", "SlotsPanel"],
			["_toggle_stickers", "StickersPanel"]]:
		for g in (["settings", "rules"] if pair[1] == "SettingsPanel" else [""]):
			if g != "":
				SettingsRows.group = g
			lb.call(pair[0])
			for i in 8:
				await get_tree().process_frame
			_on_screen(lb.get_node_or_null(pair[1]), "%s: %s %s" % [label, pair[1], g])
			lb.call(pair[0])  # (closes it)
			for i in 3:
				await get_tree().process_frame
	lb.call("_open_rebind_for_device", InputHub.KB_A)
	for i in 8:
		await get_tree().process_frame
	_on_screen(lb.get_node_or_null("RebindPanel"), label + ": Controls")
	for n in ["RebindPanel", "RebindPage"]:
		var node := lb.get_node_or_null(n)
		if node != null:
			node.queue_free()
	for i in 3:
		await get_tree().process_frame
	lb.call("_open_look_editor", 0, InputHub.KB_A)
	for i in 10:
		await get_tree().process_frame
	_on_screen(lb.get("_look_editor"), label + ": look editor")
	lb.call("_close_look_editor")
	for i in 5:
		await get_tree().process_frame
	# the Course Clear panel after a full online game: 24 finishers, every line on screen and readable
	var hud := Hud.new()
	add_child(hud)
	await get_tree().process_frame
	var longest := ""
	var verse := ""
	for v: Array in Scripture.VERSES + Scripture.MORE:  # (a short verse under the praise: the longest there can be)
		if str(v[0]).length() <= Scripture.SHORT_MAX and Scripture.line(v).length() > longest.length():
			longest = Scripture.line(v)
			verse = Scripture.verse_rows(v)
	for crowd: int in [1, 4, 24]:
		var rows: Array = []
		for i in crowd:
			rows.append({"place": i + 1, "slot": i, "color": i % Session.COLORS.size(), "name": "QUOATS%d" % i, "note": ""})
		var tiles: Array = []
		for what: Array in [["1:23.4", "Time"], ["157", "Coins"], ["13", "Pinecones"], ["7/10", "Green coins"], ["1/2", "Rescued"], ["1/2", "Scrolls"]]:
			tiles.append({"icon": Hud.coin_icon, "value": what[0], "label": what[1]})
		hud.show_clear({"title": "Course Clear!", "sub": "World 3-2  -  Glacier Gardens", "crowns": [true, false, true], "tiles": tiles, "rows": rows,
			"news": [{"icon": Hud.coin_icon, "text": "Your seeds hatched: Regal!"}, {"sticker": "crown_collector", "text": "New sticker: Crown Collector! (in the lobby)"}],
			"praise": "Glory to God in the highest!", "verse": verse, "next": "Back to the map...", "hold": 7.0})
		for i in 6:
			await get_tree().process_frame
		var cs := hud.clear_screen
		check(cs.get_rect().grow(1.0).encloses(cs.shown_rect()), "%s: Course Clear with %d: all of it on screen (%s in %s)" % [label, crowd, cs.shown_rect(), cs.size])
		var small := 999.0
		for l: Label in cs._card.find_children("*", "Label", true, false):
			small = minf(small, float(l.get_theme_font_size("font_size")) * cs._card.scale.y)
		check(small * ui >= 11.0, "%s: Course Clear with %d readable (%.1f px)" % [label, crowd, small * ui])
	hud.queue_free()
	await get_tree().process_frame


## Two fingers off the buttons zoom that player's camera, and let go of the stick and the camera meanwhile; a thumb on
## each side of the screen is still walking and looking.
func _pinching(pad: TouchPad) -> void:
	var keep := [Session.roster.duplicate(true), Session.settings.duplicate(true), InputHub.in_map, Session.persist, TouchPad.instance]
	Session.persist = false
	Session.roster.assign([{slot = 0, device = 100, color = 0}, {slot = 1, device = TouchPad.DEVICE, color = 1}])
	Session.settings.erase("cam_zoom_by")
	Session.settings["cam_zoom"] = 0.3
	InputHub.in_map = true
	TouchPad.instance = pad
	pad.mode = TouchPad.Mode.PLAY
	pad._lay_out(Vector2(1920, 1080))
	pad.test_slot = 1
	var k := StageCamera.extra_zoom(1)
	pad._press(0, Vector2(900, 500))
	pad._drag(0, Vector2(960, 500))
	check(TouchPad.axis(JOY_AXIS_RIGHT_X) > 0.2 and not TouchPad.pinching(), "PHONEFIT pinch: one finger still turns the camera")
	pad._press(1, Vector2(1160, 500))
	check(TouchPad.pinching() and is_zero_approx(TouchPad.axis(JOY_AXIS_RIGHT_X)), "PHONEFIT pinch: a second makes it a pinch, the camera let go")
	pad._drag(1, Vector2(1260, 500))
	check(is_equal_approx(StageCamera.extra_zoom(1), minf(k * 1.5, 2.0)), "PHONEFIT pinch: apart zooms in as far as they go (%s)" % StageCamera.extra_zoom(1))
	pad._drag(1, Vector2(1060, 500))
	check(is_equal_approx(StageCamera.extra_zoom(1), k * 0.5), "PHONEFIT pinch: together zooms out (%s)" % StageCamera.extra_zoom(1))
	check(is_equal_approx(StageCamera.extra_zoom(0), k), "PHONEFIT pinch: the other player's zoom stays")
	pad._release(1)
	check(not TouchPad.pinching() and absf(StageCamera.extra_zoom(1) - k * 0.5) < 0.02, "PHONEFIT pinch: lifted, it stays so")
	pad._drag(0, Vector2(800, 500))
	check(is_zero_approx(TouchPad.axis(JOY_AXIS_RIGHT_X)), "PHONEFIT pinch: the finger left behind turns nothing")
	pad._release(0)
	pad._press(0, Vector2(250, 800))
	pad._drag(0, Vector2(350, 800))
	pad._press(1, Vector2(1000, 500))
	pad._drag(1, Vector2(1100, 500))
	check(not TouchPad.pinching() and TouchPad.axis(JOY_AXIS_LEFT_X) > 0.5 and TouchPad.axis(JOY_AXIS_RIGHT_X) > 0.2,
		"PHONEFIT pinch: a thumb on each side walks and looks")
	pad._let_go_all()
	pad._press(0, Vector2(700, 420))
	pad._press(1, Vector2(1450, 420))
	check(TouchPad.pinching(), "PHONEFIT pinch: two fingers landing wide apart, up from the stick, zoom out")
	pad._let_go_all()
	pad._press(0, pad._stick_home + Vector2(40, -30))
	pad._press(1, Vector2(1450, 420))
	check(not TouchPad.pinching(), "PHONEFIT pinch: both thumbs down at once still walk and look")
	pad._let_go_all()
	for v: float in [-1.0, -0.4, 0.0, 0.3, 1.0]:
		Session.settings["cam_zoom"] = v
		check(absf(StageCamera.setting_for(StageCamera.extra_zoom()) - v) < 0.001, "PHONEFIT pinch: the setting for a zoom, and back (%s)" % v)
	check(ArrivalMovie.picture("World 1", Color.WHITE).get_used_rect().size.x > 25, "PHONEFIT film: its banner's words are drawn")
	ArrivalMovie._on = true
	pad._press(0, Vector2(900, 300))
	check(TouchPad.button(JOY_BUTTON_A), "PHONEFIT film: a tap anywhere is Jump while it plays (skips it)")
	ArrivalMovie._on = false
	pad._let_go_all()
	pad.test_slot = -1
	Session.roster.assign(keep[0])
	Session.settings = keep[1]
	InputHub.in_map = keep[2]
	Session.persist = keep[3]
	TouchPad.instance = keep[4]
