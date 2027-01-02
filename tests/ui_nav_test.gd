extends Node

## Every controller through every menu, with made-up presses at the device level (keys, pad
## buttons, the Wii and keyboard helpers' packets), so the whole path is real: InputHub, the
## binds, the menus. Run with a window and `-- --shots=DIR` to also keep a picture of each panel.

const WII_PORT := 47320
const KB_PORT := 47321
const PRESS_TICKS := 4
const PAD := 7   # (a pad number nothing real has: a real controller here would fight the made-up one)
const LEVEL := "res://tests/levels/classic_1.json"

var passed := 0
var failed := 0
var shots := ""
var _wii := PacketPeerUDP.new()
var _kb := PacketPeerUDP.new()
var _shot_names := {}
var ctl: Dictionary      # the controller in use: name, device, kind, and a code for each action
var _wii_held := {}      # WiimoteBridge button -> true
var _nunchuk := Vector2i(128, 128)
var _board_keys := {}    # scancode -> true


func _ready() -> void:
	if name != "UiNavRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "UiNavRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	Session.settings[KeyboardBridge.SETTING] = true
	Session.levels_override.assign([LEVEL])
	Bindings.clear_all()  # (not this machine's own binds)
	Session.unlocked = 1
	WiimoteBridge.test_port = WII_PORT
	KeyboardBridge.test_port = KB_PORT
	_wii.set_dest_address("127.0.0.1", WII_PORT)
	_kb.set_dest_address("127.0.0.1", KB_PORT)
	InputHub.test_pads = [PAD]
	await _announce_boards()
	_nav_geometry()
	_shop_list_checks()
	_menu_click_checks()
	for c in _controllers():
		ctl = c
		print("== ", c.name)
		Session.settings[KeyboardBridge.SETTING] = c.kind == "board"
		await _main_menu()
		await _lobby()
		await _level()
		await _map()
	print("%d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)



## The click that closes a menu is the menu's: it doesn't spin the player behind it.
## The Shop's list keeps its rows at every item, in a wide room, a narrow one and a low one: a long line under it
## once left only the picked row showing.
func _shop_list_checks() -> void:
	var panel := MenuPanel.new()
	add_child(panel)
	var least := 99
	for room: Vector2 in [Vector2(1240, 560), Vector2(1000, 800), Vector2(900, 480), Vector2(1240, 420)]:
		panel.room = room
		for sel in range(1, 9):
			var lines := ["QUOATS has 105284 coins.", "< Power-ups >", "Left / right: category    Up / down: browse    Jump: buy / equip"]
			for i in 10:
				lines.append("Bubble Blaster %d:  60 coins  (you have 0)" % i)
			lines.append(Hud.tint("Bubble Blaster:  ", Color.RED) + "Spin blows bubbles that trap enemies. Land on an empty one to bounce high.")
			lines.append(Hud.hint(MapMenus.POWER_HOWTO))
			panel.show_menu("Shop", lines, 3 + sel, 0, {}, Vector2i(3, 2))
			var shown := 0
			for r in panel.shown_rows():
				shown += int(int(r.line) >= 3 and int(r.line) < 13)
			least = mini(least, shown)
			check(panel.size.x <= room.x + 1.0 and panel.size.y <= room.y + 1.0, "the shop fits its room (%s in %s)" % [panel.size, room])
	check(least >= 4, "...and always shows a list, not just the one picked (%d at the least)" % least)
	panel.queue_free()


func _menu_click_checks() -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	InputHub.note_event(press)
	check(not InputHub._menu_click, "a click in play is the player's")
	InputHub.touch_menu(-4242, [] as Array[Vector3])
	check(InputHub._menu_click and not InputHub.key_or_mouse(InputHub.KB_A, Bindings.MOUSE + MOUSE_BUTTON_LEFT), "a click a menu took: nobody spins with it")
	press.pressed = false
	InputHub.note_event(press)
	check(not InputHub._menu_click, "...let go: clicks are the player's again")
	check([59.94, 59.0, 60.0, 143.98, 75.0, -1.0].map(Session.pace_for) == [60, 60, 60, 144, 75, 0],
		"a PC keeps to its own screen's rate (%s)" % str([59.94, 59.0, 60.0, 143.98, 75.0, -1.0].map(Session.pace_for)))

func _controllers() -> Array[Dictionary]:
	var w := WiimoteBridge
	return [
		{name = "Keyboard", device = InputHub.KB_A, kind = "kb", up = KEY_W, down = KEY_S, left = KEY_A, right = KEY_D,
			ok = KEY_SPACE, back = KEY_BACKSPACE, pause = KEY_ESCAPE, inv = KEY_TAB, next = KEY_E, prev = KEY_Q, fav = KEY_SHIFT},
		{name = "Keyboard 2", device = InputHub.KB_B, kind = "kb", up = KEY_I, down = KEY_K, left = KEY_J, right = KEY_L,
			ok = KEY_SEMICOLON, back = KEY_O, pause = KEY_P, inv = KEY_BACKSLASH, next = KEY_Y, prev = KEY_U},
		{name = "Separate keyboard", device = KeyboardBridge.BASE - 1, kind = "board", up = 0x11, down = 0x1F, left = 0x1E, right = 0x20,
			ok = 0x39, back = 0x0E, pause = 0x01, inv = 0x0F, next = 0x12},
		{name = "Pad, stick", device = PAD, kind = "pad", up = "y-", down = "y+", left = "x-", right = "x+",
			ok = JOY_BUTTON_A, back = JOY_BUTTON_B, pause = JOY_BUTTON_START, inv = JOY_BUTTON_BACK, view = JOY_BUTTON_BACK,
			next = JOY_BUTTON_RIGHT_SHOULDER, prev = JOY_BUTTON_LEFT_SHOULDER, fav = JOY_BUTTON_X},
		{name = "Pad, D-pad", device = PAD, kind = "pad", up = JOY_BUTTON_DPAD_UP, down = JOY_BUTTON_DPAD_DOWN, left = JOY_BUTTON_DPAD_LEFT,
			right = JOY_BUTTON_DPAD_RIGHT, ok = JOY_BUTTON_A, back = JOY_BUTTON_B, pause = JOY_BUTTON_START, inv = JOY_BUTTON_BACK, view = JOY_BUTTON_BACK},
		{name = "Wii + Nunchuk, stick", device = w.BASE, kind = "wii", ext = 1, up = "y-", down = "y+", left = "x-", right = "x+",
			ok = w.A_BTN, back = w.B_BTN, pause = w.PLUS, inv = w.MINUS, view = w.MINUS},
		{name = "Wii + Nunchuk, D-pad", device = w.BASE, kind = "wii", ext = 1, up = w.UP, down = w.DOWN, left = w.LEFT, right = w.RIGHT,
			ok = w.A_BTN, back = w.B_BTN, pause = w.PLUS, inv = w.MINUS, view = w.MINUS, level_dpad = true},
		{name = "Wii sideways", device = w.BASE, kind = "wii", ext = 0, up = w.RIGHT, down = w.LEFT, left = w.UP, right = w.DOWN,
			ok = w.TWO, back = w.B_BTN, pause = w.PLUS, inv = w.MINUS, view = w.MINUS},
	]


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("  FAIL  [%s] %s" % [ctl.get("name", ""), what])


# ---- the made-up controller ------------------------------------------------------------

func _set_code(code: Variant, on: bool) -> void:
	match str(ctl.kind):
		"kb":
			var k := InputEventKey.new()
			k.physical_keycode = int(code) as Key
			k.keycode = int(code) as Key
			k.pressed = on
			Input.parse_input_event(k)
		"board":
			if on:
				_board_keys[int(code)] = true
			else:
				_board_keys.erase(int(code))
		"pad":
			if code is String:
				var m := InputEventJoypadMotion.new()
				m.device = PAD
				m.axis = JOY_AXIS_LEFT_X if code.begins_with("x") else JOY_AXIS_LEFT_Y
				m.axis_value = (1.0 if code.ends_with("+") else -1.0) if on else 0.0
				Input.parse_input_event(m)
			else:
				var b := InputEventJoypadButton.new()
				b.device = PAD
				b.button_index = int(code) as JoyButton
				b.pressed = on
				Input.parse_input_event(b)
		"wii":
			if code is String:
				var v := (225 if code.ends_with("+") else 31) if on else 128
				if code.begins_with("x"):
					_nunchuk.x = v
				else:
					_nunchuk.y = 256 - v
			elif on:
				_wii_held[int(code)] = true
			else:
				_wii_held.erase(int(code))


## What the helpers would be sending about now. Keeps them "here".
func _beat() -> void:
	var keys := _board_keys.keys()
	var state := PackedByteArray([0x4B, 0x42, 0x31, 1, 3, 0, 0, keys.size()])
	for k: int in keys:
		state.append(k & 0xFF)
		state.append(k >> 8)
	_kb.put_packet(state)
	_kb.put_packet(PackedByteArray([0x4B, 0x42, 0x31, 0, 3, 0, 0, 0]))
	var buttons := 0
	for b: int in _wii_held:
		buttons |= b
	var ext: int = ctl.get("ext", 0)
	_wii.put_packet(PackedByteArray([0x57, 0x4D, 0x31, 0, ext, buttons & 0xFF, buttons >> 8, _nunchuk.x, _nunchuk.y, 0,
		0, 0, 0, 0, 0, 0, 100, 0, 0, 0]))
	OS.delay_usec(300)  # (frames fly by in a test: give the packets a moment)
	WiimoteBridge.pump()
	KeyboardBridge.pump()


func ticks(n: int) -> void:
	for i in n:
		_beat()
		await get_tree().physics_frame


func press(action: String, hold := PRESS_TICKS) -> void:
	_set_code(ctl[action], true)
	await ticks(hold)
	_set_code(ctl[action], false)
	await ticks(PRESS_TICKS)


## The main keyboard types first, so the other one really is the separate one.
func _announce_boards() -> void:
	ctl = {}
	WiimoteBridge.listening()
	KeyboardBridge.listening()
	for pair: Array in [[0, "ui-main"], [1, "ui-second"]]:
		var id: String = pair[1]
		var p := PackedByteArray([0x4B, 0x42, 0x4E, pair[0], id.length()])
		p.append_array(id.to_ascii_buffer())
		p.append(0)
		_kb.put_packet(p)
	OS.delay_msec(5)
	KeyboardBridge.pump()
	Session.settings["main_keyboard"] = "ui-main"
	await ticks(2)


# ---- looking at what's on screen ---------------------------------------------------------

func on_screen(c: Control, what: String) -> void:
	if c == null:
		check(false, "%s isn't there" % what)
		return
	var r := c.get_global_rect()
	var view := c.get_viewport_rect().grow(1.0)
	check(view.encloses(r), "%s fits on the screen (%s)" % [what, str(r)])
	shot(what)


func shot(what: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless" or _shot_names.has(what):
		return
	_shot_names[what] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(what.replace(" ", "_") + ".png"))


func scene_is_up() -> Node:
	await ticks(3)
	return get_tree().current_scene


func _text(c: Control) -> String:
	return str(c.get("text")) if c != null and c.get("text") != null else ""


# ---- PadNav panels ---------------------------------------------------------------------

## The four directions reach everything in the panel, and real presses move the cursor. (The reach
## is worked out with the menu's own move: left and right on a slider or a list change it instead.)
func _walk(lb: Node, what: String) -> void:
	var nav: PadNav = lb._nav
	var list: Array[Control] = nav.items()
	var first: Control = nav.selected()
	await press("down")
	check(nav.selected() != first or list.size() == 1, "%s: down moves the cursor" % what)
	await press("up")
	var seen := {nav.selected(): true}
	var todo: Array[Control] = [nav.selected()]
	while not todo.is_empty():
		var c: Control = todo.pop_back()
		var dirs := [Vector2.UP, Vector2.DOWN]
		if not (c is Range or c is OptionButton):
			dirs.append_array([Vector2.LEFT, Vector2.RIGHT])
		for d: Vector2 in dirs:
			nav._pick(c)
			nav._move(list, d)
			if not seen.has(nav.selected()):
				seen[nav.selected()] = true
				todo.append(nav.selected())
	nav._pick(first)
	var missing := list.filter(func(c: Control) -> bool: return not seen.has(c))
	var names := ", ".join(missing.map(func(c: Control) -> String: return "%s \"%s\"" % [c.get_class(), _text(c)]))
	check(missing.is_empty(), "%s: the cursor reaches every control (%d of %d) missing: %s" % [what, list.size() - missing.size(), list.size(), names])


## The browser's Online page: a wide Host button over a short Code box (off to its left) and Join beside it,
## Back below. Down from Host must reach the Code row, not jump past it to Back.
func _nav_geometry() -> void:
	var root := Control.new()
	add_child(root)
	var make := func(r: Rect2, box: bool) -> Control:
		var c: Control = LineEdit.new() if box else Button.new()
		root.add_child(c)
		c.position = r.position
		c.size = r.size
		return c
	var host: Control = make.call(Rect2(512, 270, 456, 40), false)
	var code: Control = make.call(Rect2(570, 330, 168, 56), true)
	var join: Control = make.call(Rect2(752, 330, 224, 56), false)
	var back: Control = make.call(Rect2(698, 465, 84, 56), false)
	var nav := PadNav.new()
	nav.root = root
	var list: Array[Control] = [host, code, join, back]
	nav._pick(host)
	nav._move(list, Vector2.DOWN)
	check(nav.selected() == code, "down from a wide button reaches the short box under it")
	nav._move(list, Vector2.RIGHT)
	check(nav.selected() == join, "...right from it, the button beside it")
	nav._move(list, Vector2.DOWN)
	check(nav.selected() == back, "...and down again, Back")
	nav._move(list, Vector2.UP)
	nav._move(list, Vector2.UP)
	check(nav.selected() == host, "...and up goes back to the wide button")
	nav.finish()
	root.queue_free()


func _go_to(lb: Node, text: String) -> bool:
	for i in lb._nav.items().size() + 2:
		if _text(lb._nav.selected()) == text:
			return true
		await press("down")
	for i in lb._nav.items().size() + 2:
		if _text(lb._nav.selected()) == text:
			return true
		await press("up")
	check(false, "the cursor can't get to \"%s\"" % text)
	return false


func _open_panel(lb: Node, button: String, panel_name: String) -> void:
	if not await _go_to(lb, button):
		return
	await press("ok")
	await ticks(3)
	var panel: Control = lb.get_node_or_null(panel_name)
	check(panel != null, "%s opens with %s" % [button, ctl.name])
	if panel == null:
		return
	on_screen(panel, button + " panel")
	await _walk(lb, button)
	await press("back")
	await ticks(3)
	check(lb.get_node_or_null(panel_name) == null, "Back closes %s" % button)
	await ticks(1)
	if lb._page != "":
		check(_text(lb._nav.selected()) == button, "closing %s puts the cursor back on it (it's on \"%s\")" % [button, _text(lb._nav.selected())])
	# Esc / Start (pause) closes it too, and leaves the main menu as it was
	if lb._page != "" and await _go_to(lb, button):
		await press("ok")
		await ticks(3)
		if lb.get_node_or_null(panel_name) != null:
			await press("pause")
			await ticks(3)
			check(lb.get_node_or_null(panel_name) == null and lb._page != "", "Esc / Start closes %s too" % button)


func _fresh_lobby(front: bool) -> Node:
	Net.leave()
	Net.lobby.clear()
	Session.roster.clear()
	Session.lobby_front = front
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var lb: Node = await scene_is_up()
	await ticks(6)
	return lb


func _main_menu() -> void:
	var lb: Node = await _fresh_lobby(true)
	await press("down")
	check(lb._nav_device == ctl.device, "touching it takes the cursor (it's with %d; here: %s, main %s, boards %s)" % [lb._nav_device, str(KeyboardBridge.present()), Session.settings.main_keyboard, str(KeyboardBridge._boards)])
	on_screen(lb._front, "Main menu")
	var sel: Control = lb._nav.selected()
	var marks := sel.get_children(true).filter(func(k: Node) -> bool: return k.name == PadNav.MARK) if sel != null else []
	check(marks.size() == 1, "the picked button is outlined (Local Play's own yellow hid the tint)")
	await press("down")
	check(sel.get_children(true).filter(func(k: Node) -> bool: return k.name == PadNav.MARK).is_empty(), "the outline leaves when the cursor moves on")
	await press("up")
	await _walk(lb, "Main menu")
	await _open_panel(lb, "Settings", "SettingsPanel")
	await _open_panel(lb, "Save slots", "SlotsPanel")
	if await _go_to(lb, "Controls"):
		await press("ok")
		await ticks(3)
		var page: RebindPage = lb.get_node_or_null("RebindPage")
		check(page != null, "Controls opens")
		if page != null:
			on_screen(lb.get_node_or_null("RebindPanel"), "Controls panel")
			var was := page.sel
			await press("down")
			check(page.sel == was + 1, "Controls: down moves")
			await press("up")
			check(page.sel == was, "Controls: up moves")
			await press("back")
			await ticks(3)
			check(lb.get_node_or_null("RebindPage") == null, "Back closes Controls")
	if await _go_to(lb, "Online Play"):
		await press("ok")
		await ticks(3)
		check(lb._page == "online", "Online Play opens")
		on_screen(lb._online_page, "Online page")
		await press("back")
		await ticks(3)
		check(lb._page == "front", "Back leaves Online Play")
	if await _go_to(lb, "Local Play"):
		await press("ok")
		await ticks(3)
		check(lb._page == "", "Local Play opens the lobby")


func _lobby() -> void:
	var lb: Node = await _fresh_lobby(false)
	await ticks(4)
	await press("ok")
	await ticks(2)
	var i: int = Net.slot_of(Net.my_peer(), ctl.device)
	check(i >= 0 and Net.lobby.size() == 1, "Jump joins, once (%s)" % str(Net.lobby.map(func(e: Dictionary) -> int: return int(e.device))))
	if i < 0:
		return
	var level := Session.level_index
	var colour: int = Net.lobby[i].color
	if ctl.kind == "pad" and ctl.right is String:  # a pad's stick: a cursor over its card's buttons
		await press("right")
		check(int(Net.lobby[i].color) == colour and int(lb._card_sel.get(ctl.device, -1)) == 0,
			"a pad's stick moves a cursor onto its card's buttons (not the colour)")
		await press("back")
		check(not lb._card_sel.has(ctl.device) and Net.slot_of(Net.my_peer(), ctl.device) >= 0, "B puts the cursor away (still in)")
		await press("right")
		await press("ok")
		await ticks(3)
		check(lb._inv_menu != null and not Net.lobby[i].ready, "A on the card's Inventory opens it (no readying up)")
		if lb._inv_menu != null:
			await press("back")
			await ticks(3)
		var dpad := InputEventJoypadButton.new()
		dpad.device = PAD
		dpad.button_index = JOY_BUTTON_DPAD_RIGHT
		dpad.pressed = true
		Input.parse_input_event(dpad)
		await ticks(3)
		dpad = dpad.duplicate()
		dpad.pressed = false
		Input.parse_input_event(dpad)
		await ticks(3)
		check(int(Net.lobby[i].color) != colour or Net.lobby[i].has("look"), "...while its D-pad still swaps the colour")
		await press("right")
		check(int(lb._card_sel.get(ctl.device, -1)) == 0, "(the cursor's back)")
	else:
		await press("right")
	if ctl.kind == "pad" and ctl.right is String:
		pass
	elif ctl.get("level_dpad", false):
		check(int(Net.lobby[i].color) == colour, "D-pad right on P1 is the level, not the colour too")
	else:
		check(int(Net.lobby[i].color) != colour or Net.lobby[i].has("look"), "right scrolls the colour")
		check(Session.level_index == level, "...and doesn't touch the level")
	await press("pause")
	await ticks(2)
	var menu: Control = lb.get_node_or_null("LobbyMenu")
	check(menu != null, "Pause opens the lobby menu")
	check(not lb._card_sel.has(ctl.device), "...and puts the card cursor away (its D-pad's for the menu)")
	if menu != null and Net.mode == Net.Mode.OFFLINE:
		check(menu.find_children("*", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text == "Inventory"),
			"the lobby menu has Inventory")
	if menu != null:
		on_screen(menu, "Lobby menu")
		await _walk(lb, "Lobby menu")
		await _open_panel(lb, "Settings", "SettingsPanel")
		await press("back")
		await ticks(3)
		check(lb.get_node_or_null("LobbyMenu") == null, "Back closes the lobby menu")
	check(Net.slot_of(Net.my_peer(), ctl.device) >= 0, "...and the player is still in")
	await _lobby_inventory(lb, i)
	await press("inv")
	await ticks(3)
	check(lb.get_node_or_null("LobbyMenu") == null and lb._inv_menu != null and lb._inv_view != null, "%s: the inventory key opens the full inventory in the lobby" % ctl.name)
	await press("back")
	await ticks(3)
	check(lb._inv_menu == null and Net.slot_of(Net.my_peer(), ctl.device) >= 0, "...and Back closes it (and they're still in)")
	await press("back")
	await ticks(3)
	check(Net.slot_of(Net.my_peer(), ctl.device) < 0, "Back leaves the lobby")


## The card's Inventory button: the full inventory, run by that player's controller alone.
## The inventory's search (InventorySearch), on this control: up off the top row to its bar, a name typed, what's found put on.
func _inventory_search(lb: Node, menu: MapMenus.Inventory, i: int) -> void:
	menu.tab = MapMenus.Inventory.Tab.HATS
	menu.sel = 0
	var view: InventoryView = lb._inv_view
	await press("up")
	check(menu.bar, "up from the top row is the search bar")
	await press("down")
	check(not menu.bar and menu.sel == 0, "...and down goes back")
	await press("up")
	await press("ok")
	await ticks(3)
	var find := view.search
	check(find != null and not view._card.visible and InputHub.chat_devices.has(ctl.device), "the bar opens the search, and it has their controls to itself")
	if find == null:
		return
	var had := Session.color_index_of(i)
	var want := -1
	for k in Session.COLORS.size():
		if k > 12 and menu.taken_by(k) < 0:
			want = k
			break
	if not find._typing:  # (a pad: the on-screen keys)
		await press("ok")
		check(find._keys._box.text.length() == 1 and find._typed == find._keys._box.text, "the on-screen keys type into it (%s)" % find._keys._box.text)
	find._keys._box.text = Session.look_name(want)
	find._look(find._keys._box.text)
	check(not find.found.is_empty() and find.found[0].tab == MapMenus.Inventory.Tab.LOOKS and find.found[0].k == want,
		"a colour's name finds it first (%s)" % find._keys._box.text)
	if find._typing:
		find._keys._done()
	else:
		for k in 6:  # (up past the keys, to the first thing found)
			if not find.in_results or find.sel >= InventorySearch.COLS:
				await press("up")
		check(find.in_results, "up past the keys is what it found")
		await press("ok")
	await ticks(70)
	check(menu.tab == MapMenus.Inventory.Tab.LOOKS and Session.color_index_of(i) == want and view.search == find,
		"what's picked is put on, from another tab, and the search stays open (%d, wanted %d)" % [Session.color_index_of(i), want])
	find._look("zzzqq")
	check(find.found.is_empty() and find._none.visible, "nothing by that name says so")
	find._look("trail")
	check(find.found.size() == InventorySearch.MOST and find.found.all(func(f: Dictionary) -> bool: return f.tab == MapMenus.Inventory.Tab.TRAILS), "what a thing is finds them all")
	find.close()
	await ticks(30)
	check(view.search == null and view._card.visible and lb._inv_menu == menu and InputHub.searching != ctl.device, "closing it leaves the inventory open")
	menu.tab = MapMenus.Inventory.Tab.LOOKS
	menu.sel = had
	await press("ok")
	check(Session.color_index_of(i) == had, "...and their controls work again")
	var team := Session.team_of(i)
	menu.next_team(1)
	view.refresh()
	check(Session.team_of(i) == team + 1 and int(Net.lobby[i].get("team", 0)) == team + 1 and view._frame_style.border_color == Session.team_color(team + 1)
		and (view._team.label as Label).text.begins_with("Team: " + Session.team_name(team + 1)), "the Looks tab's team button: the next team, their lobby card's too, and its colour round the figure")
	menu.next_team(-1)
	menu.tab = MapMenus.Inventory.Tab.HATS


func _lobby_inventory(lb: Node, i: int) -> void:
	var button: Button = null
	for b in lb.find_children("*", "Button", true, false):
		if (b as Button).text == "Inventory" and (b as Button).is_visible_in_tree():
			button = b
	check(button != null, "the card has an Inventory button")
	if button == null:
		return
	button.pressed.emit()
	await ticks(3)
	var menu = lb._inv_menu
	var colour := int(Net.lobby[i].color)
	var level := Session.level_index
	check(menu != null, "Inventory opens the inventory")
	if menu == null:
		return
	if ctl.has("next"):
		var tab: int = menu.tab
		await press("next")
		check(menu.tab != tab, "next (RB / E) goes to the next tab (%d -> %d)" % [tab, menu.tab])
		check(lb._inv_menu != null, "...and doesn't close it (E is Spin in play, not Back here)")
	if ctl.has("prev"):
		menu.tab = MapMenus.Inventory.Tab.HATS
		await press("prev")
		check(menu.tab == MapMenus.Inventory.Tab.LOOKS, "prev (LB / Q) goes to the tab on the left (%d)" % menu.tab)
		await press("next")
		check(menu.tab == MapMenus.Inventory.Tab.HATS, "...and next (RB / E) back to the right (%d)" % menu.tab)
		# the prev key also added to next in Controls (it's still prev by default): it stays left, not both
		var prof := Bindings.profile(ctl.device)
		Bindings._load()
		var had: Dictionary = (Bindings._custom.get(prof, {}) as Dictionary).duplicate(true)
		var mine := had.duplicate(true)
		mine["next"] = Bindings.get_binds(ctl.device, "next").duplicate() + [ctl.prev]
		Bindings._custom[prof] = mine  # (in memory only: nothing saved)
		Bindings._pads.clear()
		await press("prev")
		check(menu.tab == MapMenus.Inventory.Tab.LOOKS, "...still left with that key added to next too (%d)" % menu.tab)
		await press("next")
		check(menu.tab == MapMenus.Inventory.Tab.HATS, "...and next still right (%d)" % menu.tab)
		if had.is_empty():
			Bindings._custom.erase(prof)
		else:
			Bindings._custom[prof] = had
		Bindings._pads.clear()
	await _inventory_search(lb, menu, i)
	if ctl.kind == "kb" and ctl.device == InputHub.KB_A:  # E: the next tab in a menu, Spin in play - never both
		_set_code(KEY_E, true)
		await ticks(1)
		var was := InputHub.in_play
		InputHub.in_play = false
		var in_menu := int(InputHub.read(InputHub.KB_A).z)
		InputHub.in_play = true
		var in_play := int(InputHub.read(InputHub.KB_A).z)
		InputHub.in_play = was
		_set_code(KEY_E, false)
		await ticks(1)
		check(in_menu & InputFrame.NEXT != 0 and in_menu & InputFrame.SPIN == 0, "E in a menu: next, not Spin")
		check(in_play & InputFrame.SPIN != 0 and in_play & InputFrame.NEXT == 0, "E in play: Spin, not next")
		var was_map := InputHub.in_map
		InputHub.in_map = true  # the 3D map: E spins, R (and Q) fast travel
		InputHub.in_play = true
		_set_code(KEY_E, true)
		await ticks(1)
		var e_map := int(InputHub.read(InputHub.KB_A).z)
		_set_code(KEY_E, false)
		_set_code(KEY_R, true)
		await ticks(1)
		var r_map := int(InputHub.read(InputHub.KB_A).z)
		_set_code(KEY_R, false)
		InputHub.in_map = false
		_set_code(KEY_R, true)
		await ticks(1)
		var r_level := int(InputHub.read(InputHub.KB_A).z)
		_set_code(KEY_R, false)
		InputHub.in_map = was_map
		InputHub.in_play = was
		await ticks(1)
		check(e_map & InputFrame.SPIN != 0 and e_map & InputFrame.NEXT == 0, "E on the 3D map: Spin, not fast travel")
		check(r_map & InputFrame.NEXT != 0 and r_map & InputFrame.SPIN == 0, "R on the 3D map: fast travel (next world), not Spin")
		check(r_level & InputFrame.SPIN == 0, "R in a level: no Spin (its Spin is E)")
		if lb._inv_menu == null:  # (E as Spin, read above with play faked on, closed the inventory: back into it)
			button.pressed.emit()
			await ticks(3)
			menu = lb._inv_menu
		# 0 : autorun (debugging) - right and Run in a level, forward and Run on the islands; 0 again stops it
		var was_map2 := InputHub.in_map
		var was_play2 := InputHub.in_play
		InputHub.in_play = true
		InputHub.in_map = false
		_set_code(KEY_0, true)
		await ticks(2)
		_set_code(KEY_0, false)
		await ticks(2)
		var run2d := InputHub.read(InputHub.KB_A)
		InputHub.in_map = true
		var run3d := InputHub.read(InputHub.KB_A)
		_set_code(KEY_A, true)
		await ticks(1)
		var steer := InputHub.read(InputHub.KB_A)
		_set_code(KEY_A, false)
		_set_code(KEY_0, true)
		await ticks(2)
		_set_code(KEY_0, false)
		await ticks(2)
		var off := InputHub.read(InputHub.KB_A)
		InputHub.in_map = was_map2
		InputHub.in_play = was_play2
		check(run2d.x == 1.0 and int(run2d.z) & InputFrame.RUN != 0, "0 turns autorun on: right and Run in a level (%s)" % str(run2d))
		check(run3d.y == -1.0 and run3d.x == 0.0 and int(run3d.z) & InputFrame.RUN != 0, "...forward and Run on the islands (%s)" % str(run3d))
		check(steer.x == -1.0, "...steering yourself still steers (%s)" % str(steer))
		check(off.x == 0.0 and off.y == 0.0 and int(off.z) & InputFrame.RUN == 0, "...and 0 again turns it off (%s)" % str(off))
		await ticks(6)  # (the menu sees those presses settle before the next one)
	menu.tab = MapMenus.Inventory.Tab.HATS
	menu.bar = false  # (autorun, tried out above, went up to the search bar)
	menu.sel = 0
	await press("right")
	check(menu.sel == 1, "right moves along the hats (%d)" % menu.sel)
	await press("down")
	check(menu.sel == 1 + MapMenus.Inventory.GRID_COLS, "down moves down a row (%d)" % menu.sel)
	check(int(Net.lobby[i].color) == colour and Session.level_index == level and not Net.lobby[i].ready,
		"the card and the level stay put meanwhile")
	if ctl.has("fav"):
		await _favourites(lb, menu)
	await press("back")
	await ticks(3)
	check(lb._inv_menu == null, "Back closes the inventory")
	check(Net.slot_of(Net.my_peer(), ctl.device) >= 0, "...and the player is still in")
	check(lb.get_node_or_null("LobbyMenu") == null, "...and Back didn't open the lobby menu")
	if ctl.kind == "kb" and ctl.device == InputHub.KB_A:  # a bot's card: its manager edits it from there
		check(Net.add_bot(), "a bot joins")
		await ticks(3)
		var b := Net.lobby.size() - 1
		var card: Dictionary = lb._cards[b]
		check(card.look.visible and card.rename.visible and card.inv.visible, "a bot's card has Look, Name and Inventory")
		card.look.pressed.emit()
		await ticks(2)
		check(lb._look_editor != null and lb._look_editor.driver == ctl.device, "its Look: the editor, worked by whoever manages it")
		lb._close_look_editor()
		await ticks(2)
		card.inv.pressed.emit()
		await ticks(3)
		check(lb._inv_menu != null and lb._inv_device == ctl.device, "its Inventory: the bot's things, worked by its manager")
		if lb._inv_menu != null:
			await press("back")
			await ticks(3)
		check(lb._inv_menu == null, "...and Back closes it")
		Net.lobby[b].bot_owners = 1 << 5  # (someone else's bot)
		lb._refresh()
		check(not lb._cards[b].look.visible, "someone else's bot: no buttons for you")
		Net.remove_bot()
		await ticks(3)
	await _bots_pages(lb)


## The Bots page and a bot's own, with this control: everything on them can be reached, and Back goes back a page at a time.
func _bots_pages(lb: Node) -> void:
	for k in 2:
		Net.add_bot()
	lb._open_pad_menu(ctl.device)
	await ticks(3)
	if not await _go_to(lb, "Bots"):
		return
	await press("ok")
	await ticks(3)
	var page := lb.get_node_or_null("BotsPanel") as BotsPanel
	check(page != null, "Bots opens its page")
	if page == null:
		return
	on_screen(page, "Bots page")
	await _walk(lb, "Bots page")
	check(str(lb._nav.selected().name).begins_with("edit"), "its cursor starts on the first bot's Edit (%s)" % lb._nav.selected().name)
	await press("ok")
	await ticks(3)
	check(page.page != -1, "Edit opens that bot's page")
	var at := Session.seats_of(Net.lobby).find(true)  # (at level 10 there's the most on it: a lock on each trait)
	var ten := BotLearn.at_level(BotBrain.DEFAULT_TRAITS, "", BotLearn.LEVEL)
	Net.set_bot(at, 0, 9, ten.traits, BotBrain.WARP_DEFAULT, BotLearn.locked(ten.traits, ten.learn, BotBrain.CLOWN, true).learn)
	page.rebuild()
	await ticks(2)
	for t in BotsPanel.TABS.size():
		if page.tab != t and ctl.has("next"):
			await press("next")
		elif page.tab != t:
			page._show_tab(t)
		await ticks(2)
		check(page.tab == t, "a bot's page: %s" % BotsPanel.TABS[t])
		on_screen(page, "A bot's page: " + BotsPanel.TABS[t])
		await _walk(lb, "a bot's page, " + BotsPanel.TABS[t])
	page._show_tab(0)
	await press("back")
	await ticks(3)
	check(lb.get_node_or_null("BotsPanel") == page and page.page == -1, "Back from there is the list")
	await press("back")
	await ticks(3)
	check(lb.get_node_or_null("BotsPanel") == null, "...and Back again closes it")
	await press("back")  # (the lobby's menu)
	for k in 2:
		Net.remove_bot()
	await ticks(3)


# ---- a level, and the map: the same two pause menus ------------------------------------

func _roster() -> void:
	Net.leave()
	Net.lobby.clear()
	Session.roster.clear()
	Session.roster.append({slot = 0, device = ctl.device, color = 0})


func _level() -> void:
	_roster()
	Session.level_index = 0
	MiniPause.big_only = false
	get_tree().change_scene_to_file("res://scenes/world.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var w: Node = await scene_is_up()
	await ticks(30)
	check(w is World, "the level starts")
	if not w is World:
		return
	await _mini_menu(w, "Level")
	await _chat(w)
	await press("pause", ceili(MiniMenu.HOLD_FULL * 60.0) + 6)
	await ticks(4)
	check(w.state == World.State.PAUSED, "holding Pause opens the full menu")
	if w.state != World.State.PAUSED:
		return
	shot("Level full pause")
	await _full_rows(w)
	await press("back")
	await ticks(3)
	check(w.state == World.State.PLAYING, "Back resumes")
	check(get_tree().current_scene == w, "...and it's the same level")


func _map() -> void:
	_roster()
	Session.map_path = "res://maps/world_1.json"
	Session.map_return = {}
	get_tree().change_scene_to_file("res://scenes/map.tscn")
	await get_tree().process_frame
	await get_tree().process_frame
	var m: Node = await scene_is_up()
	await ticks(40)
	check(m.has_method("_node_under"), "the map starts")
	if not m.has_method("_node_under"):
		return
	await _mini_menu(m, "Map")
	await press("pause", ceili(MiniMenu.HOLD_FULL * 60.0) + 6)
	await ticks(4)
	check(m._paused, "holding Pause opens the full map menu")
	if not m._paused:
		return
	shot("Map full pause")
	await _full_rows(m)
	await press("back")
	await ticks(3)
	check(not m._paused, "Back resumes the map")


## Favourites in the full inventory: Run stars the thing under the cursor (a gold star pops onto its box), again
## unstars it; they're kept with what the player owns; the Favourites tab lists them, and Jump there puts one on.
func _favourites(lb: Node, menu) -> void:
	var slot: int = menu.slot
	var keep: Dictionary = Session.owned_of(slot).duplicate(true)
	var o: Dictionary = keep.duplicate(true)
	o.trails = ["hearts"]
	o.trail = ""
	o.favs = []
	Session.set_owned(slot, o)
	menu.tab = MapMenus.Inventory.Tab.TRAILS
	menu.sel = menu.trails().find("hearts")
	await ticks(2)
	await press("fav")
	await ticks(2)
	var view = lb.get("_inv_view")
	check(Favourites.has(slot, "trail:hearts") and (Session.owned_of(slot).favs as Array) == ["trail:hearts"],
		"Run (%s) stars the trail, kept with what they own" % ctl.name)
	check(view != null and view._cells[MapMenus.Inventory.Tab.TRAILS][menu.sel].star.visible, "...and its box gets a gold star")
	check(view != null and view._hint_key.contains("Unfavourite"), "...the hints say Run unstars it now (%s)" % (view._hint_key if view else ""))
	await press("fav")
	check(not Favourites.has(slot, "trail:hearts"), "Run again unstars it")
	menu.sel = menu.trails().find("sparkle")  # (not theirs)
	await press("fav")
	check(Favourites.of(slot).is_empty(), "something they don't have can't be starred")
	menu.sel = 0  # (no trail)
	await press("fav")
	check(Favourites.of(slot).is_empty(), "...nor No trail")
	menu.tab = MapMenus.Inventory.Tab.LOOKS
	menu.sel = 2
	await press("fav")
	menu.tab = MapMenus.Inventory.Tab.TRAILS
	menu.sel = menu.trails().find("hearts")
	await press("fav")
	check(Favourites.list(slot) == (["look:2", "trail:hearts"] as Array[String]), "favourites list grouped by kind (%s)" % str(Favourites.list(slot)))
	menu.tab = MapMenus.Inventory.Tab.FAVS
	menu.sel = 1
	await ticks(3)
	check(menu.count() == 2 and str(menu.lines()).contains("Trail: Heart Trail"), "the Favourites tab lists them (%s)" % str(menu.lines()))
	check(view != null and view._cells[MapMenus.Inventory.Tab.FAVS].size() == 2 and not view._fav_empty.visible, "...as boxes")
	await press("ok")
	check(Session.trail_of(slot) == "hearts", "Jump on a favourite puts it on")
	await press("fav")
	await ticks(3)
	check(Favourites.list(slot) == (["look:2"] as Array[String]) and menu.sel == 0, "Run there unstars it (it leaves the list)")
	o = Session.owned_of(slot).duplicate(true)
	o.favs = []
	Session.set_owned(slot, o)
	await ticks(3)
	check(view != null and view._fav_empty.visible and view._fav_empty.text.contains("No favourites yet"), "with none: how to star things")
	shot("Inventory favourites")
	Session.set_owned(slot, keep)
	menu.tab = MapMenus.Inventory.Tab.HATS
	await ticks(2)


## The small pop-up, which is the same on both.
func _mini_menu(host: Node, where: String) -> void:
	var pos: Variant = host.players[0].global_position
	await press("pause")
	await ticks(3)
	check(host._mini.is_open(0), "%s: Pause opens the small menu" % where)
	if not host._mini.is_open(0):
		return
	var menu: MiniMenu = host._mini.menus[0].menu
	await ticks(20)
	on_screen(menu, "%s small menu" % where)
	var rows := menu.lines.size()
	await press("down")
	check(menu.sel == 1 and host._mini.is_open(0), "%s: down moves the cursor and picks nothing" % where)
	await press("down")
	check(menu.sel == 2 and host._mini.is_open(0), "%s: down again" % where)
	await press("up")
	check(menu.sel == 1 and host._mini.is_open(0), "%s: up moves back and picks nothing" % where)
	await press("up")
	await press("up")
	check(menu.sel == rows - 1, "%s: up from the top wraps to the bottom" % where)
	await press("down")
	check(menu.sel == 0, "%s: down from the bottom wraps to the top" % where)
	for i in 3:  # (quick flicks: the one that used to pick the row)
		await press("down", 2)
		await press("up", 2)
	check(menu.sel == 0 and host._mini.is_open(0), "%s: flicking the stick only scrolls" % where)
	await press("ok")
	await ticks(6)
	check(not host._mini.is_open(0), "%s: A on Resume closes it" % where)
	await press("pause")
	await ticks(3)
	await press("back")
	await ticks(6)
	check(not host._mini.is_open(0), "%s: Back closes it" % where)
	await press("pause")
	await ticks(3)
	menu = host._mini.menus[0].menu if host._mini.is_open(0) else null
	if menu != null:
		var at: int = host._mini._options(0).find("Settings")
		for i in at:
			await press("down")
		await press("ok")
		await ticks(3)
		check(host._mini.is_open(0) and str(host._mini.menus[0].page) == "settings", "%s: Settings opens in the small menu" % where)
		await ticks(16)
		if host._mini.is_open(0):
			on_screen(host._mini.menus[0].menu, "%s small settings" % where)
		for i in 3:
			if host._mini.is_open(0):
				await press("back")
				await ticks(6)
		check(not host._mini.is_open(0), "%s: Back gets out of it" % where)
	await press("inv")
	await ticks(3)
	if host._mini.is_open(0):
		await ticks(16)
		on_screen(host._mini.menus[0].menu, "%s small inventory" % where)
		await press("down")
		check(host._mini.is_open(0) and host._mini.menus[0].menu.sel == 1, "%s: the inventory scrolls" % where)
		if ctl.has("fav"):
			await _mini_favourites(host, where)
		await press("back")
		await ticks(6)
		check(not host._mini.is_open(0), "%s: Back closes the inventory" % where)
	else:
		check(false, "%s: the inventory opens" % where)
	await ticks(4)
	var moved: float = host.players[0].global_position.distance_to(pos)
	check(moved < 90.0 and get_tree().current_scene == host, "%s: all that menu use didn't move the player or leave (%.1f)" % [where, moved])


## Text chat (the Chat autoload): T opens it on a keyboard ("/" with the slash typed), a pad's small menu has a Chat
## row; while it's open that player stands still; Enter sends ("<Name> words"), Esc / B cancels, and neither then
## pauses or jumps. (Keyboard 1 and one pad: the rest open it the same way.)
func _chat(w: World) -> void:
	var kb: bool = ctl.device == InputHub.KB_A
	if not kb and ctl.name != "Pad, stick":
		return
	Net._chat_times.clear()
	var key := func(k: Key) -> void:
		for on in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			e.keycode = k
			e.pressed = on
			Input.parse_input_event(e)
			await ticks(3)
	var open_it := func() -> void:
		if kb:
			await key.call(KEY_T)
		else:
			await press("pause")
			await ticks(3)
			if w._mini.is_open(0):
				for i in w._mini._options(0).find("Chat"):
					await press("down")
				await press("ok")
				await ticks(3)
	await open_it.call()
	if not kb:
		await _pad_chat(w, open_it)
	else:
		check(Chat.is_open() and Chat._edit.has_focus(), "chat: T opens it")
		if not Chat.is_open():
			return
		check(Chat._edit.text == "" and not w._mini.is_open(0), "chat: ...with nothing typed yet (and no menu left open)")
		await ticks(20)
		shot("Chat open")
		var pos: Vector2 = w.players[0].global_position
		await press("right", 40)
		check(w.players[0].global_position.distance_to(pos) < 4.0, "chat: while typing, that player stands still")
		Chat._edit.text = "hello [b]world[/b]"
		await key.call(KEY_ENTER)
		await ticks(6)
		var last: String = Chat.lines_text()[-1] if not Chat.lines_text().is_empty() else ""
		check(not Chat.is_open() and last.begins_with("<") and last.ends_with("> hello [b]world[/b]"), "chat: Enter sends it (%s)" % last)
		check(w.state == World.State.PLAYING and not w._mini.is_open(0), "chat: ...and Enter didn't also pause")
		await open_it.call()
		Chat._edit.text = "never sent"
		await key.call(KEY_ESCAPE)
		await ticks(6)
		check(not Chat.is_open() and Chat.lines_text()[-1] == last, "chat: Esc cancels, nothing sent")
		check(w.state == World.State.PLAYING and not w._mini.is_open(0), "chat: ...and didn't pause")
	var pos: Vector2 = w.players[0].global_position
	await press("right", 30)
	check(w.players[0].global_position.distance_to(pos) > 4.0, "chat: closed, the player moves again")
	if kb:
		await key.call(KEY_SLASH)
		check(Chat.is_open() and Chat._edit.text == "/", "chat: / opens it with the slash typed")
		Chat.close()
	Chat.say("/me waves")
	check(Chat.lines_text()[-1].begins_with("* ") and Chat.lines_text()[-1].ends_with(" waves"), "chat: /me (%s)" % Chat.lines_text()[-1])
	var bubbled := func() -> Array:
		return w.players.filter(func(pl: Player) -> bool: return pl.find_children("ChatBubble_*", "", true, false).size() > 0)
	check(bubbled.call().size() == 1, "chat: a bubble over the player who said it (%d)" % bubbled.call().size())
	Session.settings["chat_bubbles"] = false
	await ticks(2)
	Chat.say("hello")
	await ticks(2)
	check(bubbled.call().is_empty(), "chat: Graphics > Chat bubbles off: none (and the one up goes)")
	Session.settings["chat_bubbles"] = true
	Chat.say("/help")
	check(Chat.lines_text()[-1].contains("/clear"), "chat: /help lists the commands")
	for i in 10:
		Chat.say("spam %d" % i)
	var spam := Chat.lines_text().filter(func(l: String) -> bool: return l.contains("> spam")).size()
	check(spam < 10 and Chat.lines_text()[-1].contains("too quickly"), "chat: a flood is cut (%d of 10)" % spam)
	Chat.say("/clear")
	check(Chat.lines_text().is_empty(), "chat: /clear")
	await ticks(10)


## A pad's chat: the lobby's on-screen keys, over its player's card, steered by that pad alone.
func _pad_chat(w: World, open_it: Callable) -> void:
	var d: int = ctl.device
	var keys: NameEditor = Chat._pads.get(d)
	check(keys != null and not Chat._open and not w._mini.is_open(0), "chat: the small menu's Chat row opens the on-screen keys")
	if keys == null:
		return
	await ticks(20)
	shot("Chat keys")
	var view := Rect2(Vector2.ZERO, keys.get_viewport_rect().size)
	check(view.encloses(keys.get_global_rect()) and keys._box.text == "" and keys._box.focus_mode == Control.FOCUS_NONE,
		"chat: ...all on the screen, nothing typed yet, and the keyboard isn't taken (%s)" % keys.get_global_rect())
	var pos: Vector2 = w.players[0].global_position
	await press("right", 4)
	check(keys._col == 1 and keys._row == 0 and w.players[0].global_position.distance_to(pos) < 4.0, "chat: the stick picks a key, and the player stands still")
	await press("ok")
	await press("down")
	await press("ok")
	check(keys._box.text == "bl", "chat: Jump types it (%s)" % keys._box.text)
	await press("back")
	check(keys._box.text == "b" and Chat.is_open(), "chat: Back takes a letter off")
	await press("pause")
	await ticks(6)
	var last: String = Chat.lines_text()[-1] if not Chat.lines_text().is_empty() else ""
	check(not Chat.is_open() and last.begins_with("<") and last.ends_with("> b"), "chat: Pause sends it (%s)" % last)
	check(w.state == World.State.PLAYING and not w._mini.is_open(0), "chat: ...and didn't also pause")
	await open_it.call()
	check(Chat.is_open(), "chat: opened again")
	await press("back")
	await ticks(6)
	check(not Chat.is_open() and Chat.lines_text()[-1] == last, "chat: Back with nothing typed closes it, nothing sent")
	check(w.state == World.State.PLAYING and not w._mini.is_open(0), "chat: ...and nothing else opens")
	# two pads at once: their own keys each, side by side
	var other := 41
	InputHub.test_pads.append(other)
	var was: Variant = w._devices.get(1)
	if w.players.size() > 1:
		w._devices[1] = other
		Chat.open(d)
		Chat.open(other)
		await ticks(4)
		check(Chat._pads.size() == 2 and not (Chat._pads[d] as Control).get_global_rect().intersects((Chat._pads[other] as Control).get_global_rect()),
			"chat: two pads type at once, side by side")
		Chat._close_keys(d)
		w._devices[1] = was
	InputHub.test_pads.erase(other)
	await ticks(3)
	check(not Chat.is_open(), "chat: a pad unplugged takes its keys away")
	Chat._close_keys(d)


## The little inventory goes through everything they have while nothing's starred; with favourites (starred in the full
## inventory), only between what's worn and those,
## and says so; a starred colour is then one press away on the Colour row, and nothing else is.
func _mini_favourites(host: Node, where: String) -> void:
	var keep: Dictionary = Session.owned_of(0).duplicate(true)
	var o: Dictionary = keep.duplicate(true)
	o.favs = []
	Session.set_owned(0, o)
	var mp: MiniPause = host._mini
	mp._show(0, 1)
	var menu: MiniMenu = mp.menus[0].menu
	var colour := Session.color_index_of(0)
	check(menu._note.visible and menu._note.text.contains("Everything you have") and Favourites.choices(0, "look").size() >= Session.COLORS.size(),
		"%s: no favourites: the Colour row has every colour, and says so" % where)
	mp._cycle(0, 1, 1)
	check(Session.color_index_of(0) != colour, "%s: ...and goes on to the next" % where)
	o = Session.owned_of(0).duplicate(true)
	o.trails = ["hearts", "stars"].filter(func(t: String) -> bool: return MapMenus.TRAILS.has(t))
	o.costumes = Costumes.ids().slice(0, 3)
	o.trail = ""
	o.costume = ""
	Session.set_owned(0, o)
	for row: Array in [[0, "hat", Session.hats_for(0).size()], [2, "costume", 3], [3, "trail", (o.trails as Array).size()]]:
		var seen := {}
		for i in int(row[2]) + 1:
			mp._cycle(0, row[0], 1)
			seen[Favourites.current_key(0, row[1])] = true
		check(seen.size() == int(row[2]) + 1, "%s: ...the %s row goes through none and all %d they have, nothing they don't (%d)" % [where, row[1], row[2], seen.size()])
	check(Favourites.pet_keys(0).size() == Session.pets_of(0).size(), "%s: ...and every pet they have (%d)" % [where, Favourites.pet_keys(0).size()])
	# a colour of their own, not saved: scrolled past, it's still on the row
	var own_i := Session.COLORS.size() + 40
	Session.set_custom_look(own_i, {color = Color(0.31, 0.62, 0.17), metallic = 0.5, name = "Mossy"})
	Session.roster[0].color = own_i
	mp._cycle(0, 1, 1)
	var moved := Session.color_index_of(0) != own_i
	Favourites.put(0, "look:own")
	var back: Dictionary = Session.look(Session.color_index_of(0))
	check(moved and Favourites.choices(0, "look").has("look:own") and (back.color as Color).is_equal_approx(Color(0.31, 0.62, 0.17)) and is_equal_approx(float(back.metallic), 0.5),
		"%s: ...an unsaved colour of their own isn't lost by scrolling past it" % where)
	Session.roster[0].erase("look")
	Session.roster[0].color = colour
	o = keep.duplicate(true)
	o.favs = []
	Session.set_owned(0, o)
	host.mini_apply(0)
	var look := 5 if colour != 5 else 6
	Favourites.toggle(0, "look:%d" % look)
	Favourites.toggle(0, "trail:nope")  # (not a real one: left out)
	mp._show(0, 1)
	check(Favourites.choices(0, "look") == (["look:%d" % colour, "look:%d" % look] as Array[String])
		and Favourites.choices(0, "trail").size() == (1 if Session.trail_of(0) == "" else 2)
		and menu.lines.size() == mp.inv_kinds(0).size() + 1 + int(host.mini_has_full_inventory()),
		"%s: a starred colour joins the Colour row's choices (%s)" % [where, str(menu.lines)])
	await ticks(16)
	shot("%s small inventory favourites" % where)
	while menu.sel != 1:
		await press("up")
	await press("ok")
	await ticks(3)
	var team0 := Session.team_of(0)
	var team_row: int = mp.inv_kinds(0).find("team")
	mp._cycle(0, team_row, 1)
	check(Session.team_of(0) == team0 + 1 and str(menu.lines[team_row]).contains(Session.team_name(team0 + 1)),
		"%s: the Team row goes on to the next team" % where)
	check(team_row == mp.inv_kinds(0).size() - 1 and (Favourites.pet_keys(0).is_empty() or str(menu.lines[team_row - 1]).begins_with("Pet")),
		"%s: ...under the Pet row, last before the full inventory (%s)" % [where, str(menu.lines)])
	mp._cycle(0, team_row, -1)
	mp._show(0, 1)
	check(Session.color_index_of(0) == look and host._mini.is_open(0) and str(menu.lines[1]).contains(Session.look_name(look)) and str(menu.lines[0]).begins_with("Hat"),
		"%s: one press on Colour puts it on (%d)" % [where, Session.color_index_of(0)])
	check(Favourites.choices(0, "look") == (["look:%d" % look] as Array[String]),
		"%s: ...and the one worn before, not starred, isn't on the row any more" % where)
	Session.roster[0].color = colour
	host.mini_apply(0)
	Session.set_owned(0, keep)
	mp._show(0, 1)


## The full menu's rows, its Settings and its Controls.
func _full_rows(host: Node) -> void:
	var count: int = host._pause_options().size()
	await press("down")
	check(host._pause_sel == 1, "full menu: down moves (%d)" % host._pause_sel)
	await press("up")
	check(host._pause_sel == 0, "full menu: up moves")
	await press("up")
	check(host._pause_sel == count - 1, "full menu: up from the top wraps")
	await press("down")
	check(host._pause_sel == 0, "full menu: down wraps")
	for row: String in ["Settings", "Controls"]:
		var at: int = host._pause_options().find(row)
		if at < 0:
			check(false, "full menu has %s" % row)
			continue
		for i in at:
			await press("down")
		await press("ok")
		await ticks(3)
		var open: bool = host._settings_open if row == "Settings" else host._controls_open
		check(open, "full menu: %s opens" % row)
		shot("Full " + row)
		await press("down")
		await press("up")
		await press("back")
		await ticks(3)
		open = host._settings_open if row == "Settings" else host._controls_open
		check(not open, "full menu: Back leaves %s" % row)
		for i in at:
			await press("up")
