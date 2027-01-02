extends Control

## Join screen for up to 12 players, on one machine or several (Host / Join).
##   Jump (A / Space / Up) ......... join, then ready up
##   Left / Right ................... change color
##   Up / Down ...................... change hat (the ones achievements unlocked)
##   Crouch (LT / C) or Look ........ the look editor (LookEditor: colour wheel, metal, saved looks)
##   Spin (Y / E) ................... the Achievements screen
##   Back (B / Backspace) ........... un-ready, then leave
##   Prev / Next (LB RB / Q R) ...... P1 picks the level
##   Pause (Start / Enter) .......... start once everyone joined is ready; before
##                                    that, the lobby menu (View / Minus: any time)
## The lobby menu reaches everything else without a mouse: look, name, achievements,
## save slots, settings, controls, online and the editors. PadNav works it and every
## panel it opens (Back steps out one at a time); text boxes get the on-screen keys.
## The roster lives in Net (the host decides every change, and offline this
## machine is the host). This screen sends each local device's presses there
## and draws the roster it gets back.

const COLS := 6
const ACHIEVEMENTS_SCENE := "res://scenes/achievements.tscn"
const CARD := Vector2(350, 300)
## How far the cards grow past their own size when only a few are in (they fill the room, not the background).
const MAX_CARD_SCALE := 1.7
const NO_NAV := -1000
const NAV_PANELS: Array[String] = ["LobbyMenu", "ModePicker", "LevelPicker", "SettingsPanel", "SlotsPanel", "BotsPanel", "WiiPairPanel", "WiiWebPanel", "StickersPanel"]

var _hub := InputHub.new()
var _hub_wasd := _wasd_hub()         # keyboard 1 here: W is up (a hat), not jump (ready); Space readies
var _cards: Array[Dictionary] = []   # per roster slot: {card, preview, name_label, info, style}
var _fit_sig := ""
var _grid_holder: Control            # holds the grid of cards, sized for how much it's been shrunk
var _teams_shown := false            # the Teams rule, as the cards last showed it
var _axis: Dictionary = {}           # device -> last horizontal direction
var _vaxis: Dictionary = {}          # device -> last vertical direction (hats)
## A controller's cursor on its own card's buttons (Inventory, Look, Name, Team): the left stick moves it,
## A presses the one it's on, B puts it away. The D-pad keeps the colour and the hat.
var _card_sel: Dictionary = {}       # device -> index into _card_buttons(), or none
var _stick_dir: Dictionary = {}      # device -> the stick's last direction (Vector2i)
var _grid: GridContainer
var _banner: Label
var _level_label: Label
var _anim_t := 0.0

var _host_port: LineEdit
var _join_ip: LineEdit
var _join_port: LineEdit
var _host_button: Button
var _join_button: Button
var _leave_button: Button
var _net_status: Label
var _code_label: Label            # the lobby, over the relay: the room code, big
var _code_field: LineEdit
var _host_online_button: Button
var _join_code_button: Button
var _invite_button: Button
var _direct_box: Control          # the download only: a LAN, or an address and an open port
var _heard: Array = []   # last roster seen, as [color, ready] pairs (for sounds)
var _heard_level := -1
var _devices_label: Label
var _col: VBoxContainer  # the lobby's column, held to the screen's width so long lines wrap instead of widening it
var _devices_seen := ""
var _pad_any: Dictionary = {}  # device -> any button held last frame (unmapped pads join with any button)
var _look_editor: LookEditor   # open for one player at a time; everyone else keeps using the lobby
var _name_editor: NameEditor   # (the same for typing a player's name)
var _nav := PadNav.new()       # one player working the lobby menu and its panels (_nav_device)
var _nav_device := NO_NAV
var _nav_stack: Array[Control] = []  # the menu, then what it opened; the last one has the cursor
var _page := ""                # "" the lobby, "front" the main menu, "online" Host / Join
var _front: Control
var _front_list: VBoxContainer
var _online_page: Control
var _online_status: Label
var _devices_list: Label
var _help: Label
var _hint_device := NO_NAV
var _hint_kb2 := false
var _was_online := false



## Where the lobby's menus are, for the stickers to keep clear of: the middle column and anything
## open over it (pickers, panels), and the HUD's bars along the edges.
func _sticker_busy() -> Array:
	var out: Array = []
	var view := get_viewport_rect().size
	var walk := func(walk: Callable, n: Node) -> void:
		for c in n.get_children():
			if c is Control and not (c as Control).visible:
				continue
			if c.name == "StickerBoard" or c is ColorRect:
				continue
			if c is Control and (c is Button or c is Label or c is TextureRect or c is LineEdit or c is Slider or c is PanelContainer):
				var r := (c as Control).get_global_rect()
				if r.size.x > 2.0 and r.size.y > 2.0 and r.size.x < view.x * 0.95 and r.size.y < view.y * 0.95:
					out.append(r)
					if c is PanelContainer or c is Button:
						continue  # (its insides are in its box)
			walk.call(walk, c)
	walk.call(walk, self)
	out.append(Rect2(0, view.y - 110.0, view.x, 110.0))  # (the player cards and hints along the bottom)
	out.append(Rect2(0, 0, view.x, 70.0))  # (the title plates along the top)
	return out


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	Session.hubs.clear()  # (a fresh start: no 2D hub to come back to)
	Session.hub_arrive = ""
	theme = UiSkin.lobby_theme()  # pixel pill buttons, star sliders, framed panels
	for v in Followers.VARIANTS:  # (read now, behind the loading screen: opening the inventory read all of
		Hud.pet_icon(v)          # them at once, a third of a second's freeze in a browser)
	
	# Simple colored background
	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.18, 0.32)  # Nice dark blue
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# the stickers collected, stuck round the menus (behind everything but the background)
	add_child(Stickers.StickerBoard.new(_sticker_busy))
	
	# Add equal margins on both sides to keep content centered
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 24)
	add_child(margin)
	
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.add_child(col)
	_col = col

	var title := UiKit.heading("STACKERZ", 72)
	col.add_child(title)
	_level_label = UiKit.text(36)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_level_label)

	_grid = GridContainer.new()
	_grid.columns = _grid_columns()
	_grid.add_theme_constant_override("h_separation", 18)
	_grid.add_theme_constant_override("v_separation", 18)
	get_viewport().size_changed.connect(_update_grid_columns)
	# Center the grid horizontally
	var grid_center := CenterContainer.new()
	grid_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid_holder = Control.new()  # (reserves the room the scaled grid takes up)
	_grid_holder.add_child(_grid)
	grid_center.add_child(_grid_holder)
	col.add_child(grid_center)

	_banner = UiKit.text(36)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_banner)

	_help = UiKit.text(26, UiKit.HINT_COLOR)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_help)
	_devices_label = UiKit.text(24, UiKit.SUB_COLOR)
	_devices_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_devices_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_devices_label)
	_code_label = UiKit.text(40, Color.GOLD)
	_code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_code_label.visible = false
	col.add_child(_code_label)
	_net_status = UiKit.text(24, UiKit.SUB_COLOR)
	_net_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_net_status)
	var menu_button := _button("Menu", func() -> void: _open_pad_menu(_menu_device()))
	var bots_button := _button("Bots", _open_bots_shortcut)  # (the same Bots page as the menu's)
	bots_button.modulate = MENU_TINTS["Bots"]
	bots_button.name = "BotsShortcut"
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	buttons.add_child(menu_button)
	buttons.add_child(bots_button)
	col.add_child(buttons)
	_nav.on_text = _nav_text
	_build_pages()
	_update_grid_columns()

	Music.shuffle(Music.LOBBY, 1.0)
	Music.ambience("")
	Session.map_test = false  # a World Editor map test that ended up here is over
	Session.map_unlock_all = false
	Net.changed.connect(_refresh)
	Net.enter_lobby()  # coming back from a stage keeps the same group
	InputHub.in_play = false
	InputHub.in_map = false
	InputHub.menu_devices = {}
	for d in InputHub.all_devices():
		_hub.prime(d)
		_hub_wasd.prime(d)
	_refresh()
	if Session.lobby_front:  # from the title: the main menu first
		Session.lobby_front = false
		if Net.mode == Net.Mode.OFFLINE:
			_show_page("front")


func _grid_columns() -> int:
	return int(_grid_fit()[0])


## [columns, scale] for the cards: as big as they can be with all of them in view. A few
## fit at full size across the screen; two dozen go in several rows, smaller.
func _grid_fit() -> Array:
	var view := DisplayLayout.viewport_size(self)
	var cards := maxi(_cards.size(), 1)
	var room_w := maxf(view.x - 120.0, 1.0)
	var others := 0.0  # (everything else in the column: the title, the banner, the help lines...)
	if _col != null and _grid_holder != null:
		others = _col.get_combined_minimum_size().y - _grid_holder.custom_minimum_size.y
	var card := _card_size()
	var room_h := maxf(view.y - others - 30.0, card.y * 0.5)
	var best := [1, 0.0]
	for cols in range(1, mini(cards, 12) + 1):
		var rows := ceili(float(cards) / cols)
		var w := cols * card.x + (cols - 1) * 18.0
		var h := rows * card.y + (rows - 1) * 18.0
		var kw := room_w / w
		var kh := room_h / h
		var k := minf(kw, MAX_CARD_SCALE)
		if rows > 1:
			k = minf(k, kh)
		else:  # (a single row can grow as far as the room's height lets it; it never shrinks below full size for it)
			k = minf(k, maxf(kh, minf(kw, 1.0)))
		if k > float(best[1]) + 0.001 or (absf(k - float(best[1])) <= 0.001 and cols <= COLS):
			best = [cols, k]
	return best


## The size a card takes (the biggest of them: they're all laid out the same, with room kept for the buttons).
func _card_size() -> Vector2:
	var out := CARD
	for c: Dictionary in _cards:
		out = out.max((c.card as Control).get_combined_minimum_size())
	return out


func _update_grid_columns() -> void:
	if _col != null:  # (first: the lines in the column wrap at this width, so how tall they are depends on it)
		_col.custom_minimum_size.x = maxf(DisplayLayout.viewport_size(self).x - 120.0, 1.0)
	if _grid != null:
		var fit := _grid_fit()
		_grid.columns = int(fit[0])
		_grid.scale = Vector2.ONE * float(fit[1])
		_grid.position = Vector2.ZERO
		_grid.pivot_offset = Vector2.ZERO
		_grid_holder.custom_minimum_size = _grid.get_combined_minimum_size() * float(fit[1])


static func _wasd_hub() -> InputHub:
	var hub := InputHub.new()
	hub.up_jumps = false
	return hub


var _keys_typed := false  # a real key was pressed here (so the keyboard player is someone)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_keys_typed = true
		if (event as InputEventKey).keycode == KEY_META and not event.is_echo():
			_meta_msec = Time.get_ticks_msec()
	# Handle Ctrl+Backspace for KB_A drop out (when not typing in a field)
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_BACKSPACE and key_event.ctrl_pressed:
				var typing := get_viewport().gui_get_focus_owner() is LineEdit
				if not typing:
					var kb_slot := Net.slot_of(Net.my_peer(), InputHub.KB_A)
					if kb_slot >= 0:
						Net.lobby_input(InputHub.KB_A, Net.BACK)
						get_viewport().set_input_as_handled()


## The Online page's rows: host a game, or join one.
func _build_net_bar() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	# By room code, through the site's relay: the browser and the download play together.
	_host_online_button = _button("Host online game", _on_host_online)
	_host_online_button.add_theme_font_size_override("font_size", 34)
	_host_online_button.custom_minimum_size = Vector2(460, 0)
	_host_online_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_host_online_button)
	var code := HBoxContainer.new()
	code.alignment = BoxContainer.ALIGNMENT_CENTER
	code.add_theme_constant_override("separation", 12)
	code.add_child(_bar_label("Code"))
	_code_field = _field(str(Session.settings.get("join_code", "")), 170)
	_code_field.max_length = 8
	_code_field.placeholder_text = "ABCDE"
	_code_field.text_submitted.connect(func(_t: String) -> void: _on_join_code())
	code.add_child(_code_field)
	_join_code_button = _button("Join with code", _on_join_code)
	_join_code_button.add_theme_font_size_override("font_size", 30)
	code.add_child(_join_code_button)
	box.add_child(code)
	_invite_button = _button("Copy invite link", _copy_invite)
	_invite_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_invite_button)
	# Direct (the download only): lowest latency, no internet needed on a LAN.
	var direct := VBoxContainer.new()
	direct.add_theme_constant_override("separation", 14)
	_direct_box = direct
	direct.visible = not OS.has_feature("web")  # (a browser can't open network ports)
	var head := _bar_label("Direct connection - a LAN, or an open port")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	direct.add_child(head)
	box.add_child(direct)
	box = direct
	var host := HBoxContainer.new()
	host.alignment = BoxContainer.ALIGNMENT_CENTER
	host.add_theme_constant_override("separation", 12)
	host.add_child(_bar_label("Port"))
	_host_port = _field(str(Session.settings.get("host_port", Net.DEFAULT_PORT)), 110)
	host.add_child(_host_port)
	_host_button = _button("Host direct", _on_host)
	_host_button.add_theme_font_size_override("font_size", 30)
	host.add_child(_host_button)
	box.add_child(host)
	var join := HBoxContainer.new()
	join.alignment = BoxContainer.ALIGNMENT_CENTER
	join.add_theme_constant_override("separation", 12)
	join.add_child(_bar_label("Address"))
	_join_ip = _field(str(Session.settings.get("join_ip", "127.0.0.1")), 240)
	join.add_child(_join_ip)
	join.add_child(_bar_label("Port"))
	_join_port = _field(str(Session.settings.get("join_port", Net.DEFAULT_PORT)), 110)
	join.add_child(_join_port)
	_join_button = _button("Join by address", _on_join)
	_join_button.add_theme_font_size_override("font_size", 30)
	join.add_child(_join_button)
	box.add_child(join)
	box = direct.get_parent() as VBoxContainer
	_leave_button = _button("Cancel", func() -> void: Net.leave())
	_leave_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_leave_button)
	return box


# --- the pages -----------------------------------------------------------------

## The main menu and the Online page, over the lobby (which is the page "").
func _build_pages() -> void:
	_front = _page_box()
	var logo := UiKit.heading("STACKERZ", 96)
	_front_list.add_child(logo)
	var list: Control = _front_list
	if Session.phone_web():
		# (two columns: half as tall, so on a phone's short screen the fit-to-screen shrink leaves
		# buttons a thumb can hit; the cursor moves by position, so it works the grid the same)
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 12)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_front_list.add_child(grid)
		list = grid
	var entry := func(text: String, act: Callable, tint := Color.WHITE) -> void:
		var b := _button(text, act)
		b.add_theme_font_size_override("font_size", 36)
		b.add_theme_color_override("font_color", tint)
		b.modulate = MENU_TINTS.get(text, Color.WHITE)  # (the same colour it has in the lobby menu)
		b.custom_minimum_size = Vector2(560, 62)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		list.add_child(b)
	entry.call("Local Play", func() -> void:
		Sfx.play(&"ui_confirm")
		_show_page(""), Color(1.0, 0.9, 0.45))
	entry.call("Online Play", func() -> void:  # (the browser too: by room code, with the download)
		Sfx.play(&"ui_confirm")
		_show_page("online"), Color(0.6, 0.95, 1.0))
	entry.call("Save slots", func() -> void: _nav_panel(_toggle_slots, "SlotsPanel"))
	entry.call("Graphics", func() -> void: _open_settings_page("graphics"))
	entry.call("Settings", func() -> void: _open_settings_page("settings"))
	entry.call("Game rules", func() -> void: _open_settings_page("rules"))
	if WiimoteBridge.pair_tool_path() != "":
		entry.call("Pair Wii Remote", func() -> void: _nav_panel(_toggle_wii_pair, "WiiPairPanel"))
	if WiiWeb.active() and not Session.phone_web():  # (a phone's browser can't reach a Wii Remote)
		entry.call("Connect Wii Remote", func() -> void: _nav_panel(_toggle_wii_web, "WiiWebPanel"))
	entry.call("Controls", func() -> void: _open_rebind_for_device(_nav_device if _nav_device != NO_NAV else InputHub.KB_A))
	entry.call("Achievements", _open_achievements)
	entry.call("Stickers", func() -> void: _nav_panel(_toggle_stickers, "StickersPanel"))
	entry.call("Level Editor", func() -> void: _open_editor(Creator.scene_for("level")))
	entry.call("Island Editor", func() -> void: _open_editor(Creator.scene_for("island")))
	if not Session.phone_web():  # (a phone closes the tab itself: no Exit there, and one button fewer to fit)
		_add_exit(entry)
	if OS.has_feature("web"):
		var tip := UiKit.text(20, Color(1.0, 0.85, 0.45))
		tip.text = "Playing in the browser: the free PC download at quoats.xyz/game runs smoother and hosts online games better"
		tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size = Vector2(1000, 0)
		_front_list.add_child(tip)
	_devices_list = UiKit.text(20, Color(0.7, 0.8, 0.95))
	_devices_list.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_devices_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_devices_list.custom_minimum_size = Vector2(1400, 0)
	_front_list.add_child(_devices_list)
	var front_box := _front_list

	_online_page = _page_box()
	var head := UiKit.heading("Online Play", 64)
	_front_list.add_child(head)
	_front_list.add_child(_build_net_bar())
	_online_status = UiKit.text(24, UiKit.SUB_COLOR)
	_online_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_online_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_online_status.custom_minimum_size = Vector2(1200, 0)
	_front_list.add_child(_online_status)
	var back := _button("Back", func() -> void: _show_page("front"))
	back.add_theme_font_size_override("font_size", 30)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_front_list.add_child(back)
	_front_list = front_box


## The main menu's red Exit game button (entry: the menu's button maker).
func _add_exit(entry: Callable) -> void:
	entry.call("Exit game", Callable(), Color(1.0, 0.88, 0.85))
	var quit := _front_list.get_child(-1) as Button
	quit.name = "ExitGame"
	var red := StyleBoxFlat.new()  # (red, so it can't be mistaken for the rest)
	red.bg_color = Color(0.55, 0.1, 0.1)
	red.border_color = Color(1.0, 0.45, 0.4)
	red.set_border_width_all(3)
	red.set_corner_radius_all(6)
	for state in ["normal", "hover", "focus", "pressed"]:
		var st := red.duplicate() as StyleBoxFlat
		if state != "normal":
			st.bg_color = Color(0.75, 0.15, 0.14)
			st.border_color = Color(1.0, 0.85, 0.4) if state == "focus" else Color(1.0, 0.6, 0.5)
		quit.add_theme_stylebox_override(state, st)
	quit.pressed.connect(func() -> void:  # (twice: up from the top wraps here, one tap from Local Play)
		if quit.text == "Exit game":
			quit.text = "Really exit?"
			Sfx.play(&"ui_move")
		else:
			exit_game())


## A full-screen page: centred, with a list (_front_list) to fill.
func _page_box() -> Control:
	var page := CenterContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.visible = false
	add_child(page)
	_front_list = VBoxContainer.new()
	_front_list.add_theme_constant_override("separation", 12)
	page.add_child(_front_list)
	return page


## A page taller (or wider) than the screen - the main menu, or the lobby with its Menu button, on a
## phone's bigger UI - is shrunk round its middle until it fits, clear of a notch and the home bar.
func _fit_page(c: Control) -> void:
	DisplayLayout.fit_center(c)


## "front" (the main menu), "online" (Host / Join) or "" (the lobby).
func _show_page(page: String) -> void:
	_page = page
	_front.visible = page == "front"
	_online_page.visible = page == "online"
	_col.visible = page == ""
	_nav.finish()
	_nav_stack.clear()
	_nav_device = NO_NAV
	if page != "":
		_nav_device = InputHub.KB_A
		_nav_stack.append(_front if page == "front" else _online_page)
		_nav.root = _nav_stack[0]
	_refresh_net_bar()


func _open_editor(scene: String) -> void:
	Session.lobby_front = _page != ""  # (come back to the main menu)
	Net.leave()
	Loading.go(scene)


## The one line of hints: what this lobby's buttons are, by the names on the
## controller in use (the first player's here, else a connected pad).
func _update_hint() -> void:
	var device := InputHub.KB_A
	var pads := InputHub.pads()
	if not pads.is_empty():
		device = pads[0]
	for e in Net.lobby:
		if int(e.peer) == Net.my_peer():
			device = int(e.device)
			break
	var kb2 := Net.slot_of(Net.my_peer(), InputHub.KB_B) >= 0
	if device == _hint_device and kb2 == _hint_kb2:
		return
	_hint_device = device
	_hint_kb2 = kb2
	var phone := Session.phone_web()  # (a phone has no keyboard: its players are Bluetooth pads)
	if phone and Bindings.is_keyboard(device):
		_help.text = "Connect a Bluetooth controller, then press any button on it to join"
		return
	if device == TouchPad.DEVICE:  # (the on-screen buttons are named for what they do)
		_help.text = "READY: ready up   BACK: back   LEVEL arrows: the level   MODE: the mode   LOOKS: your look   AWARDS: achievements   START: begin
Arrows: colour and hat (or tap the card)"
		return
	var parts := PackedStringArray()
	var pre := ""  # (Prev joins Next: "[LB]/[RB] Level")
	for h: Array in [["jump", "Join / ready"], ["back", "Back"], ["prev", ""], ["next", "Level"], ["run", "Mode"],
			["crouch", "Look"], ["spin", "Achievements"], ["pause", "Begin / menu"]]:
		var b := Bindings.hint_bind(device, h[0], true)
		if h[0] == "spin" and b >= Bindings.MOUSE:  # (a click is never Achievements here: _clicking_button)
			b = -1
			for k in Bindings.get_binds(device, "spin"):
				if int(k) < Bindings.MOUSE and Bindings.counts(device, "spin", int(k), true):
					b = int(k)
					break
		if b < 0:
			continue  # (Spin on a keyboard: E is the next level here)
		var cap := "[%s]" % Bindings.bind_name(device, b)
		if h[1] == "":
			pre = cap + "/"
			continue
		parts.append("%s%s %s" % [pre, cap, h[1]])
		pre = ""
	_help.text = "   ".join(parts) + ("
Stick: the buttons below (A presses)   D-pad: colour, hat" if _stick_cursor(device)
		else "   Stick: colour, hat")
	if not phone and Net.slot_of(Net.my_peer(), InputHub.KB_B) < 0:  # a second player on this keyboard
		_help.text += "\nSharing the keyboard? Player 2 presses %s to join (moves with IJKL)." % Bindings.bind_name(InputHub.KB_B, int(Bindings.get_binds(InputHub.KB_B, "jump")[0]))


## Takes a panel down right now (true if it was open), so another can have its name.
func _close_panel(panel_name: String) -> bool:
	var existing := get_node_or_null(panel_name)
	if existing == null:
		return false
	remove_child(existing)
	existing.queue_free()
	return true


# --- the lobby menu (pads and keyboards) ------------------------------------------

## Opens the menu for `device`'s player (one player at a time).
func _open_pad_menu(device: int) -> void:
	var i := Net.slot_of(Net.my_peer(), device)
	if _nav_device != NO_NAV or _look_editor != null or _name_editor != null or _page != "":
		return
	Sfx.play(&"ui_confirm")
	_card_sel.erase(device)  # (a menu now: the D-pad's for it, and the card cursor's put away)
	var panel := PanelContainer.new()
	panel.name = "LobbyMenu"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := UiKit.heading("P%d  -  Menu" % (i + 1) if i >= 0 else "Menu")
	box.add_child(head)
	var entry := func(text: String, act: Callable) -> void:
		var b := _button(text, act)
		b.add_theme_font_size_override("font_size", 30)
		b.custom_minimum_size = Vector2(420, 50)
		b.modulate = MENU_TINTS.get(text.get_slice(":", 0), Color.WHITE)  # (colour-coded by what it's for)
		box.add_child(b)
	if i >= 0 and not Net.lobby[i].ready:
		entry.call("Look", func() -> void:
			_end_pad_menu()
			_open_look_editor(Net.slot_of(Net.my_peer(), device), device))
		entry.call("Name", func() -> void:
			_end_pad_menu()
			_open_name_editor(Net.slot_of(Net.my_peer(), device), device))
		entry.call("Inventory", func() -> void:  # (online: the host's save, everyone's; a guest's changes go back to it)
			_end_pad_menu()
			_open_lobby_inventory(Net.slot_of(Net.my_peer(), device)))
		if Session.teams_on():
			var label := func(t: int) -> String: return "Team: %s" % Session.team_name(wrapi(t, 0, Session.TEAMS.size()))
			entry.call(label.call(int(Net.lobby[i].get("team", 0))), func() -> void:
				var at := Net.slot_of(Net.my_peer(), device)
				Net.lobby_input(device, Net.TEAM, 1)
				(box.get_node("TeamEntry") as Button).text = label.call(int(Net.lobby[at].get("team", 0)) + 1 if Net.mode == Net.Mode.JOINED
					else int(Net.lobby[at].get("team", 0))))
			box.get_child(-1).name = "TeamEntry"
	if i == 0:
		entry.call("Game mode", func() -> void:
			_end_pad_menu()
			_open_mode_picker(device))
		if Session.race:
			entry.call("Race level", func() -> void:
				_end_pad_menu()
				_open_level_picker(device))
		if Session.remix:
			entry.call("Remix level", func() -> void:
				_end_pad_menu()
				_open_level_picker(device))
		if Session.party_night:
			entry.call("Party Night", func() -> void:
				_end_pad_menu()
				_open_night_menu(device))
	entry.call("Bots", func() -> void: _nav_panel(_toggle_bots, "BotsPanel"))  # (online: the host's players, anyone's to manage)
	entry.call("Graphics", func() -> void: _open_settings_page("graphics"))  # (under Bots, over Settings)
	entry.call("Settings", func() -> void: _open_settings_page("settings"))
	entry.call("Game rules", func() -> void: _open_settings_page("rules"))
	entry.call("Save slots", func() -> void: _nav_panel(_toggle_slots, "SlotsPanel"))
	if WiimoteBridge.pair_tool_path() != "":
		entry.call("Pair Wii Remote", func() -> void: _nav_panel(_toggle_wii_pair, "WiiPairPanel"))
	if WiiWeb.active() and not Session.phone_web():
		entry.call("Connect Wii Remote", func() -> void: _nav_panel(_toggle_wii_web, "WiiWebPanel"))
	entry.call("Controls", func() -> void: _open_rebind_for_device(device))
	entry.call("Chat", func() -> void:
		_end_pad_menu()
		Chat.open(device))
	entry.call("Achievements", _open_achievements)
	entry.call("Stickers", func() -> void: _nav_panel(_toggle_stickers, "StickersPanel"))
	if Net.mode != Net.Mode.OFFLINE:
		entry.call("Leave online game", func() -> void:
			_end_pad_menu()
			Net.leave())
	entry.call("Main menu", func() -> void:
		_end_pad_menu()
		if Net.mode != Net.Mode.OFFLINE:
			Net.leave()
		_show_page("front"))
	if i >= 0:
		entry.call("Drop out", func() -> void:  # (anyone can leave the lobby any time, and join again)
			_end_pad_menu()
			Sfx.play(&"ui_back")
			Net.lobby_input(device, Net.LEAVE))
	entry.call("Close", _end_pad_menu)
	var hint := UiKit.hint("Stick: pick   Jump: choose   Back: step out")
	box.add_child(hint)
	add_child(panel)
	panel.z_index = 5
	var size := panel.get_combined_minimum_size()
	panel.size = size
	_fit_in_view(panel)
	_nav_device = device
	_nav.on_text = _nav_text
	_nav_push(panel)


## The game modes, as P1 picks them (Net's MODE order: campaign, speedrun, then each of
## Session.party_levels()): [index, title, icon, section].
func _mode_entries() -> Array:
	var out: Array = [[0, "Campaign", "campaign", "Modes"], [1, "Speedrun", "speedrun", "Modes"], [2, "Race", "race", "Modes"],
		[3, "Remix", "remix", "Modes"], [4, "Party Night", "party_night", "Modes"]]
	var party := Session.party_levels()
	for k in party.size():
		var path: String = party[k]
		var lv = JSON.parse_string(FileAccess.get_file_as_string(path))
		var title := str(lv.get("name", "?")) if lv is Dictionary else "?"
		# a game with several maps ("Battle: Meadow", "Paint Party: Wall Works") gets a section of its own
		var section := "Minigames"
		if title.contains(": "):
			section = title.get_slice(": ", 0)
			title = title.get_slice(": ", 1)
		out.append([Session.PARTY_BASE + k, title, path.get_file().get_basename(), section])
	return out


## Which of _mode_entries() is on now.
static func _mode_now() -> int:
	return Session.mode_index()


## X / Shift: a menu of every mode, Battle arena and minigame, each with its own icon. Stick / arrows
## move, Jump picks (or click, or tap; it scrolls on a small screen). Only P1 picks, like before.
func _open_mode_picker(device: int) -> void:
	if _nav_device != NO_NAV or _look_editor != null or _name_editor != null or _page != "":
		return
	Sfx.play(&"ui_confirm")
	var panel := PanelContainer.new()
	panel.name = "ModePicker"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := UiKit.heading("Pick a game mode")
	box.add_child(head)
	# 2D / 3D: the Battle arenas and minigames that have a 3D version play it (Session.party_path)
	var three := bool(Session.rule("mode_3d"))
	var view_btn := _button("Battle and minigames:  %s" % ("3D" if three else "2D"), func() -> void:
		Sfx.play(&"ui_confirm")
		Session.set_setting("mode_3d", not bool(Session.rule("mode_3d")))
		_end_pad_menu()
		_open_mode_picker.call_deferred(device))
	view_btn.name = "ModeView"
	view_btn.add_theme_font_size_override("font_size", 28)
	view_btn.add_theme_color_override("font_color", Color(0.45, 0.95, 1.0) if three else Color.WHITE)
	view_btn.disabled = Net.mode == Net.Mode.JOINED  # (the host's switch)
	box.add_child(view_btn)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var now := _mode_now()
	var grid: GridContainer = null
	var section := ""
	var current: Button = null
	for e: Array in _mode_entries():
		if e[3] != section:
			section = e[3]
			var l := UiKit.section(section)
			list.add_child(l)
			grid = GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			list.add_child(grid)
		var index: int = e[0]
		var label := str(e[1])
		if three and index >= Session.PARTY_BASE:  # (with 3D on: which ones have it)
			label += "  3D" if Session.three_d_version(Session.party_levels()[index - Session.PARTY_BASE]) != "" else "  (2D)"
		var b := _button(label, func() -> void:
			_end_pad_menu()
			Sfx.play(&"ui_confirm")
			Net.lobby_input(device, Net.MODE, index - _mode_now())  # (MODE steps by a difference: any jump works online too)
			if index == 2 or index == 3:
				_open_level_picker.call_deferred(device)  # (Race, Remix: then which level)
			elif index == 4:
				_open_night_menu.call_deferred(device))
		b.name = "Mode%d" % index
		var path := "res://assets/gen/mode_icons/%s.png" % e[2]
		if ResourceLoader.exists(path):
			b.icon = load(path)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 56)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(360, 76)
		b.add_theme_font_size_override("font_size", 28)
		if index == now:
			b.add_theme_color_override("font_color", Color.GOLD)
			b.text = "%s  (on)" % b.text
			current = b
		grid.add_child(b)
	var close := _button("Close", _end_pad_menu)
	close.add_theme_font_size_override("font_size", 26)
	box.add_child(close)
	var hint := UiKit.hint("Stick: pick   A / tap: choose   B: close" if Session.phone_web() else "Stick / arrows: pick   Jump / click: choose   Back: close")
	box.add_child(hint)
	add_child(panel)
	panel.z_index = 5
	var view := DisplayLayout.viewport_size(self)
	scroll.custom_minimum_size = Vector2(list.get_combined_minimum_size().x + 16.0,
		minf(list.get_combined_minimum_size().y, maxf(view.y * 0.62, 240.0)))
	_fit_in_view(panel)
	_nav_device = device
	_nav.on_text = _nav_text
	_nav_push(panel)
	if current != null:
		_nav._pick.call_deferred(current)  # (the cursor starts on the mode that's on)


## Party Night's choices: which games it picks from, and how many. (Anyone may look; the host's to change.)
func _open_night_menu(device: int) -> void:
	if _nav_device != NO_NAV or _look_editor != null or _name_editor != null or _page != "":
		return
	var panel := PanelContainer.new()
	panel.name = "NightMenu"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	box.add_child(UiKit.heading("Party Night"))
	var about := UiKit.text(22, UiKit.SUB_COLOR, "A run of party games picked at random. Every game gives points:\n%d for first, %d for second, %d for third and 1 for everyone else.\nThe most points at the end takes the trophy."
		% Session.NIGHT_POINTS)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(about)
	var first: Button = null
	for set_: Array in [["Games", "night_kind", Session.NIGHT_KINDS], ["How many", "night_rounds", Session.NIGHT_ROUNDS]]:
		box.add_child(UiKit.section(set_[0]))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		for v: Variant in set_[2]:
			var key: String = set_[1]
			var b := _button(str(Session.NIGHT_KIND_NAMES[v]) if key == "night_kind" else "%d games" % v, Callable())
			b.name = "%s_%s" % [key, v]
			b.toggle_mode = false
			b.custom_minimum_size = Vector2(230, 60)
			b.add_theme_font_size_override("font_size", 26)
			b.disabled = Net.mode == Net.Mode.JOINED
			b.pressed.connect(func() -> void:
				Sfx.play(&"ui_confirm")
				Net.lobby_pick(key, v)
				_tint_picks(row, b))
			row.add_child(b)
			if Session.get(key) == v:
				b.add_theme_color_override("font_color", Color.GOLD)
				first = b if first == null else first
	var done := _button("Done", _end_pad_menu)
	done.add_theme_font_size_override("font_size", 28)
	box.add_child(done)
	add_child(panel)
	panel.z_index = 5
	_fit_in_view(panel)
	_nav_device = device
	_nav.on_text = _nav_text
	_nav_push(panel)
	_nav._pick.call_deferred(done)


## The picked one of a row of choices in gold.
static func _tint_picks(row: Control, on: Button) -> void:
	for c in row.get_children():
		if c == on:
			(c as Button).add_theme_color_override("font_color", Color.GOLD)
		else:
			(c as Button).remove_theme_color_override("font_color")


## Remix mode's twists, a row over its level list: the picked one in gold, what it does under them.
func _twist_row(box: VBoxContainer, device: int) -> void:
	var grid := GridContainer.new()
	grid.name = "Twists"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for id: String in Remix.ids():
		var b := _button("%s  (%d)" % [Remix.name_of(id), Session.remix_count(id)], func() -> void:
			Sfx.play(&"ui_confirm")
			Net.lobby_pick("remix_pick", id)
			_end_pad_menu()
			_open_level_picker.call_deferred(device, "Twist_" + id))  # (the levels' badges are this twist's now)
		b.name = "Twist_" + id
		b.icon = Collectables._icon("remix_" + id)
		b.add_theme_constant_override("icon_max_width", 40)
		b.custom_minimum_size = Vector2(330, 56)
		b.add_theme_font_size_override("font_size", 24)
		b.disabled = Net.mode == Net.Mode.JOINED
		if id == Session.remix_pick:
			b.add_theme_color_override("font_color", Color.GOLD)
		grid.add_child(b)
	var about := UiKit.text(22, Remix.colour_of(Session.remix_pick).lightened(0.45), Remix.words_of(Session.remix_pick))
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(about)


## Race mode's level picker (and Remix's: the levels cleared, its twists over them): every campaign level, a section per
## world, locked or not. Like the
## mode picker: stick / arrows, Jump or click picks, Back closes. Only P1 picks.
func _open_level_picker(device: int, start_on := "") -> void:
	if _nav_device != NO_NAV or _look_editor != null or _name_editor != null or _page != "":
		return
	var panel := PanelContainer.new()
	panel.name = "LevelPicker"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := UiKit.heading("Remix: pick a twist and a level" if Session.remix else "Race: pick a level")
	box.add_child(head)
	var can: Array[int] = Session.remix_levels() if Session.remix else ([] as Array[int])
	if Session.remix:
		_twist_row(box, device)
		if can.is_empty():
			var none := UiKit.text(26, Color.WHITE, "Clear a level first, then remix it here!")
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			box.add_child(none)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var grid: GridContainer = null
	var world := -1
	var current: Button = null
	var order: Array[int] = []  # (each world's levels in island order: its 3D levels between the 2D ones)
	for w in Session.WORLDS.size():
		for path: String in Session.world_run(w):
			order.append(Session.index_of_path(path))
		for path: String in Session.WORLDS[w].levels:  # (a campaign level no island leads to: last in its world)
			if not order.has(Session.index_of_path(path)):
				order.append(Session.index_of_path(path))
	for i in order:
		if Session.remix and not can.has(i):
			continue
		if Session.world_of_level(i) != world:
			world = Session.world_of_level(i)
			var l := UiKit.section("World %d  %s" % [world + 1, Session.world_name(i)])
			list.add_child(l)
			grid = GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			list.add_child(grid)
		var index := i
		var b := _button("%s  %s%s" % [Session.level_label(i), _level_title(i), "  3D" if Session.is_three_d_level(Session.level_path(i)) else ""], func() -> void:
			_end_pad_menu()
			Sfx.play(&"ui_confirm")
			Net.lobby_input(device, Net.LEVEL, index - Session.level_index))
		b.name = "Level%d" % i
		if Session.remix and Session.has_remix(Session.level_path(i), Session.remix_pick):  # (this twist's badge: got it)
			b.icon = Collectables._icon("remix_" + Session.remix_pick)
			b.add_theme_constant_override("icon_max_width", 36)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(430, 60)  # (room for the longest names: "Clucksworth's Henhouse")
		b.add_theme_font_size_override("font_size", 24)
		b.clip_text = true
		if i == Session.level_index:
			b.add_theme_color_override("font_color", Color.GOLD)
			current = b
		grid.add_child(b)
	var close := _button("Close", _end_pad_menu)
	close.add_theme_font_size_override("font_size", 26)
	box.add_child(close)
	var hint := UiKit.hint("Stick: pick   A / tap: play it   B: close" if Session.phone_web() else "Stick / arrows: pick   Jump / click: play it   Back: close")
	box.add_child(hint)
	add_child(panel)
	panel.z_index = 5
	var view := DisplayLayout.viewport_size(self)
	scroll.custom_minimum_size = Vector2(list.get_combined_minimum_size().x + 16.0,
		minf(list.get_combined_minimum_size().y, maxf(view.y * (0.42 if Session.remix else 0.62), 200.0 if Session.remix else 240.0)))
	_fit_in_view(panel)
	_nav_device = device
	_nav.on_text = _nav_text
	_nav_push(panel)
	if start_on != "":
		current = panel.find_child(start_on, true, false)
	if current != null:
		_nav._pick.call_deferred(current)


## Exit game: the desktop build closes. In a browser there's no closing a tab from inside it, so the
## game leaves fullscreen, stops, and leaves a Play button that loads it fresh; on the website the
## page round it puts its own Play button back (it listens for {stackerz: "exit"}).
func exit_game() -> void:
	if not OS.has_feature("web"):
		get_tree().quit()
		return
	JavaScriptBridge.eval("""(function(){
		try { if (document.fullscreenElement) document.exitFullscreen(); } catch (e) {}
		try { if (window.parent !== window) window.parent.postMessage({stackerz: 'exit'}, '*'); } catch (e) {}
		var d = document.createElement('div');
		d.style.cssText = 'position:fixed;inset:0;z-index:99999;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:18px;background:#202a52;color:#fff;font:600 20px system-ui,sans-serif';
		d.innerHTML = '<div style="font-size:44px;color:#ffd25a;letter-spacing:2px">STACKERZ</div><div>The game is closed.</div>';
		var b = document.createElement('button');
		b.textContent = 'Play';
		b.style.cssText = 'font:700 24px system-ui,sans-serif;padding:14px 40px;border:0;border-radius:12px;background:#ffd25a;color:#1a1424;cursor:pointer';
		b.onclick = function () { location.reload(); };
		d.appendChild(b);
		document.body.appendChild(d);
		var c = document.getElementById('canvas'); if (c) c.style.display = 'none';
	})();""", true)
	get_tree().quit.call_deferred()


## Opens a panel and gives it the cursor.
func _nav_panel(toggle: Callable, panel_name: String) -> void:
	if get_node_or_null(panel_name) == null:
		toggle.call()
	_nav_push(get_node(panel_name))


func _nav_push(c: Control) -> void:
	_nav_stack.append(c)
	_nav.root = c


## Back: the top panel closes (the online bar just gives the cursor back).
func _nav_pop() -> void:
	if _nav_stack.size() == 1 and _page != "":  # the bottom of a page
		if _page == "online":
			_show_page("front")
		return
	var top: Control = _nav_stack.pop_back()
	_nav.finish()
	if is_instance_valid(top) and NAV_PANELS.has(str(top.name)):
		_close_panel(str(top.name))
	if _nav_stack.is_empty():
		_end_pad_menu()
	else:
		_nav.root = _nav_stack[-1]


func _end_pad_menu() -> void:
	_nav.finish()
	_nav_stack.clear()
	_nav_device = NO_NAV
	for panel_name in NAV_PANELS:
		_close_panel(panel_name)


## The Bots button beside Menu: the menu's Bots page, straight away (online too: the host plays them,
## and a guest's changes go to it).
func _open_bots_shortcut() -> void:
	if _nav_device != NO_NAV or _look_editor != null or _name_editor != null or _page != "":
		return
	Sfx.play(&"ui_confirm")
	_nav_device = _menu_device()
	_nav.on_text = _nav_text
	_nav_panel(_toggle_bots, "BotsPanel")


## Who the on-screen Menu button opens it for: this machine's first player.
func _menu_device() -> int:
	for e in Net.lobby:
		if int(e.peer) == Net.my_peer():
			return int(e.device)
	return InputHub.KB_A


## One frame of the menu's owner.
func _nav_step(f: InputFrame, delta: float) -> void:
	while not _nav_stack.is_empty() and not (is_instance_valid(_nav_stack[-1]) and _nav_stack[-1].is_inside_tree()):
		_nav_stack.pop_back()  # (its own Close button took it down)
		_nav.finish()
		if not _nav_stack.is_empty():
			_nav.root = _nav_stack[-1]
	if _nav_stack.is_empty():
		_end_pad_menu()
		return
	# (Esc / Start closes a panel opened over the page - Graphics, Settings, Save slots... - as Back does)
	if BotsPanel.typing():
		return  # (into the traits' search)
	if _nav.step(f, delta) or (f.just(InputFrame.PAUSE) and _nav_stack.size() > 1 and not _nav_stack[-1].has_method(&"nav_back")):
		Sfx.play(&"ui_back")
		_nav_pop()


## A text box pressed from a pad: the on-screen keys, typing into it.
func _nav_text(box: LineEdit) -> void:
	var i := maxi(Net.slot_of(Net.my_peer(), _nav_device), 0)
	var bots := get_node_or_null("BotsPanel") as BotsPanel
	if bots != null and bots.is_ancestor_of(box):
		if not bots.type_here(_nav_device):
			_show_name_editor(NameEditor.new(i, _nav_device, bots.search_field()))
		return
	var title := "Host port"
	if box == _code_field:
		title = "Room code"
	elif box == _join_ip:
		title = "Address to join"
	elif box == _join_port:
		title = "Port to join"
	_show_name_editor(NameEditor.new(i, _nav_device, {title = title, text = box.text, max = 40,
		done = func(t: String) -> void: box.text = t}))


## Mouse-driven settings panel (the pause menu has the same options for pads).
## Centres a panel on the screen, shrunk to fit if it is bigger (long rows, many settings).
## On a phone every button in a panel big enough for a thumb (they're sized for a mouse elsewhere).
const THUMB_H := UiKit.THUMB_H

func _thumb_buttons(panel: Control) -> bool:
	var changed := false
	for c in panel.find_children("*", "Button", true, false):
		var b := c as Button
		if b.custom_minimum_size.y < THUMB_H:
			b.custom_minimum_size.y = THUMB_H
			changed = true
		if not b.has_theme_font_size_override("font_size") or b.get_theme_font_size("font_size") < 28:
			b.add_theme_font_size_override("font_size", 28)
			changed = true
	return changed


func _fit_in_view(panel: Control) -> void:
	if not is_instance_valid(panel):
		return
	if Session.phone_web() and _thumb_buttons(panel):
		_fit_in_view.call_deferred(panel)  # (bigger text measures wider next frame: fit it again then)
	panel.scale = Vector2.ONE
	panel.size = Vector2.ZERO
	var size := panel.get_combined_minimum_size()
	panel.size = size
	var area := DisplayLayout.safe_area(self)  # (clear of a phone's notch and home bar)
	var k := minf(1.0, minf(area.size.x / maxf(size.x, 1.0), area.size.y / maxf(size.y, 1.0)))
	panel.pivot_offset = Vector2.ZERO
	panel.scale = Vector2(k, k)
	panel.position = area.get_center() - size * k * 0.5


## The lobby menu's colours, by what each entry is for.
const MENU_TINTS := {"Look": Color(1.0, 0.85, 1.0), "Name": Color(1.0, 0.85, 1.0), "Team": Color(1.0, 0.85, 1.0),
	"Inventory": Color(1.0, 0.92, 0.6),
	"Game mode": Color(1.0, 0.93, 0.6), "Race level": Color(1.0, 0.93, 0.6), "Bots": Color(0.75, 1.0, 0.85),
	"Settings": Color(0.86, 0.8, 1.0), "Graphics": Color(0.86, 0.8, 1.0), "Game rules": Color(0.86, 0.8, 1.0), "Save slots": Color(0.85, 1.0, 0.75),
	"Achievements": Color(1.0, 0.88, 0.55), "Stickers": Color(1.0, 0.8, 0.9), "Main menu": Color(0.7, 0.88, 1.0),
	"Leave online game": Color(1.0, 0.75, 0.45), "Drop out": Color(1.0, 0.72, 0.42), "Close": Color(1.0, 0.58, 0.58),
	"Controls": Color(0.72, 0.9, 1.0), "Pair Wii Remote": Color(0.85, 0.92, 1.0), "Connect Wii Remote": Color(0.85, 0.92, 1.0),
	# (the main menu's own: the rest match the lobby menu's, so a button's the same colour in both)
	"Local Play": Color(1.0, 0.93, 0.45), "Online Play": Color(0.55, 0.95, 1.0),
	"Level Editor": Color(1.0, 0.75, 0.55), "Island Editor": Color(0.6, 1.0, 0.82)}


## Settings or Game rules (SettingsRows.group), in the settings panel.
func _open_settings_page(group: String) -> void:
	if SettingsRows.group != group:
		_close_panel("SettingsPanel")
	SettingsRows.group = group
	_nav_panel(_toggle_settings, "SettingsPanel")


func _toggle_settings() -> void:
	if _close_panel("SettingsPanel"):
		return
	var panel := PanelContainer.new()
	panel.name = "SettingsPanel"  # (the theme's framed panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var head := UiKit.heading(SettingsRows.title())
	box.add_child(head)
	# (a grid: every control lines up in one column, so up / down on a controller steps through
	# them in order; in rows of their own a long label pushed its control out of reach)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	var phone := Session.phone_web()
	var tall := 64.0 if phone else 0.0  # (a phone: every control big enough for a thumb)
	if phone:  # (a phone: full size and scrolled with a finger, not shrunk to fit the screen - too small to tap)
		var scroll := ScrollContainer.new()
		scroll.name = "SettingsScroll"
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var area := DisplayLayout.safe_area(self)
		scroll.custom_minimum_size = Vector2(0, maxf(area.size.y - 230.0, 200.0))
		scroll.add_child(grid)
		box.add_child(scroll)
	else:
		box.add_child(grid)
	for k in SettingsRows.keys():
		var row := grid
		var l := UiKit.text(30)
		l.text = SettingsRows.label(k)
		l.custom_minimum_size = Vector2(300, 0)
		if phone:  # (long names wrap, so the page stays the screen's width and nothing has to shrink)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(560, 0)
		row.add_child(l)
		var v: Variant = SettingsRows.value_of(k)  # (a game rule online: the room's, anyone's to change)
		if v is bool:
			var cb := CheckButton.new()
			cb.custom_minimum_size = Vector2(0, tall)
			cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			cb.button_pressed = v
			cb.focus_mode = Control.FOCUS_NONE
			cb.toggled.connect(func(on: bool) -> void: Net.set_rule(k, on))
			row.add_child(cb)
		elif SettingsRows.CHOICES.has(k):
			var ob := OptionButton.new()
			ob.focus_mode = Control.FOCUS_NONE
			ob.custom_minimum_size = Vector2(0, tall)
			ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER  # (its own height, not the wrapped name's beside it)
			ob.add_theme_font_size_override("font_size", 30 if phone else 24)
			var options: Array = SettingsRows.CHOICES[k]
			for o: String in options:
				ob.add_item(SettingsRows.CHOICE_NAMES.get(o, o))
			ob.selected = maxi(options.find(v), 0)
			ob.item_selected.connect(func(i: int) -> void: Net.set_rule(k, options[i]))
			row.add_child(ob)
		else:
			var sl := HSlider.new()
			sl.min_value = 0.0
			sl.max_value = 1.0
			sl.step = 0.05
			sl.value = float(v)
			sl.custom_minimum_size = Vector2(320, maxf(32.0, tall))
			sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sl.focus_mode = Control.FOCUS_NONE
			sl.value_changed.connect(func(x: float) -> void:
				Session.set_setting(k, x)
				if k == "sfx" or k == "volume":
					Sfx.play(&"coin"))
			row.add_child(sl)
	var close := _button("Close", _toggle_settings)
	if phone:
		close.custom_minimum_size = Vector2(0, 72)
		close.add_theme_font_size_override("font_size", 32)
	box.add_child(close)
	add_child(panel)
	panel.z_index = 5
	var size := panel.get_combined_minimum_size()
	panel.size = size
	_fit_in_view(panel)


## The Bots page (BotsPanel), with this screen as its host.
func _toggle_bots() -> void:
	if _close_panel("BotsPanel"):
		return
	var panel := BotsPanel.new(self)
	add_child(panel)
	panel.z_index = 5
	_center_bots()


func _center_bots() -> void:
	var panel := get_node_or_null("BotsPanel") as Control
	if panel != null:
		var size := panel.get_combined_minimum_size()
		panel.size = size
		_fit_in_view(panel)


func _reopen_bots() -> void:
	var panel := get_node_or_null("BotsPanel") as BotsPanel
	if panel != null:
		panel.rebuild()
		_center_bots.call_deferred()


func bot_list() -> Array:
	var out: Array = []
	for i in Net.lobby.size():
		out.append({slot = i, entry = Net.lobby[i]})
	return out


func bot_me() -> int:
	return Net.slot_of(Net.my_peer(), bot_device())


func bot_set(slot: int, bot_owners: int, skill: int, traits: int, warp: int, learn: Variant = null) -> void:
	Net.set_bot(slot, bot_owners, skill, traits, warp, learn)


func bot_team(slot: int, team: int) -> void:
	Net.set_bot_team(slot, team)


func bot_device() -> int:
	return _nav_device if _nav_device != NO_NAV else _menu_device()


func bot_look(slot: int) -> void:
	_open_look_editor(slot, int(Net.lobby[slot].device), bot_device())


func bot_things(slot: int) -> void:
	_open_lobby_inventory(slot, bot_device())


func bot_name(slot: int) -> void:
	_edit_bot_name(slot, bot_device())


func bot_add() -> void:
	Sfx.play(&"ui_confirm" if Net.add_bot() else &"ui_back")
	_reopen_bots()


func bot_remove(slot := -1) -> void:
	Sfx.play(&"ui_back" if Net.remove_bot(slot) else &"ui_move")
	_reopen_bots()


func bot_remove_all(slots: Array[int]) -> void:
	slots.sort()
	slots.reverse()  # (from the last: nobody yet to go moves up a slot meanwhile)
	for s in slots:
		Net.remove_bot(s)
	Sfx.play(&"ui_back")
	_reopen_bots()


func bot_duplicate(slot: int) -> void:
	Sfx.play(&"ui_confirm" if Net.duplicate_bot(slot) >= 0 else &"ui_back")
	_reopen_bots()


## A saved bot joins (slot -1), or bot `slot` becomes it.
func bot_preset(slot: int, one: Dictionary) -> void:
	Sfx.play(&"ui_confirm" if Net.bot_preset(slot, one) else &"ui_back")
	_reopen_bots()


func bot_close() -> void:
	_toggle_bots()


## Where a device's player is in the lobby: this machine's, or a bot (the host's, anyone's to manage).
func _slot_of_dev(device: int) -> int:
	return Net.slot_of(1 if BotBrain.is_bot(device) else Net.my_peer(), device)


## Who edits bot `i` from its card (Look, Name, Team, Inventory): this machine's first player who manages
## it - for a public bot, this machine's first player. NO_NAV: nobody here may.
func _bot_driver(i: int) -> int:
	var owners := int(Net.lobby[i].get("bot_owners", 0))
	for k in Net.lobby.size():
		var e: Dictionary = Net.lobby[k]
		if int(e.peer) == Net.my_peer() and not BotBrain.is_bot(int(e.device)) and BotBrain.answers_to(owners, k):
			return int(e.device)
	return NO_NAV


## A public bot is anyone's to change; an owned one is its owner's.
func _may_edit_bot(i: int, slot: int) -> bool:
	return BotBrain.answers_to(int(Net.lobby[i].get("bot_owners", 0)), slot)


## A bot's name, typed on the keys by `driver`.
func _edit_bot_name(i: int, driver: int) -> void:
	if i < 0 or i >= Net.lobby.size() or _name_editor != null:
		return
	var bot_device := int(Net.lobby[i].device)
	Sfx.play(&"ui_confirm")
	_show_name_editor(NameEditor.new(i, driver, {title = "Bot's name", text = str(Net.lobby[i].get("name", "")),
		max = Session.NAME_MAX, done = func(t: String) -> void:
			Achievements.add("bot_names")
			Net.lobby_name(bot_device, Session.clean_name(t))}))


## The save slots: what each one holds, play one, or wipe one (pressed twice).
## Offline only: online, guests play the host's save.
func _toggle_slots() -> void:
	if _close_panel("SlotsPanel"):
		return
	var panel := PanelContainer.new()
	panel.name = "SlotsPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var head := UiKit.heading("Save slots")
	box.add_child(head)
	var online := Net.mode == Net.Mode.JOINED  # (hosting, the host picks: it's the save everyone plays)
	for n in range(1, Session.SLOTS + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var cur := n == Session.save_slot
		var dev := n == Session.DEV_SLOT
		var l := UiKit.text(28, Color(1.0, 0.45, 0.9) if dev else Color.GOLD if cur else Color.WHITE)
		l.text = "%s %s:  %s" % [">" if cur else " ", "DEV" if dev else "Slot %d" % n, Session.slot_summary(n)]
		l.custom_minimum_size = Vector2(760, 0)
		row.add_child(l)
		var play := _button("Playing" if cur else "Play", func() -> void:
			Session.use_slot(n)
			Sfx.play(&"ui_confirm")
			_after_slot_change())
		play.disabled = cur or online
		var words := play.get_theme_font("font").get_string_size("Playing", HORIZONTAL_ALIGNMENT_LEFT, -1, play.get_theme_font_size("font_size")).x
		play.custom_minimum_size.x = words + 60.0  # (room to spare: the browser cut a snug "Playing" to "Playin")
		row.add_child(play)
		var clear := _button("Clear", Callable())
		clear.disabled = online or dev  # (DEV can't be cleared: it's always everything)
		clear.visible = not dev
		clear.pressed.connect(func() -> void:
			if clear.text != "Sure?":
				clear.text = "Sure?"
				Sfx.play(&"ui_move")
				return
			Session.clear_slot(n)
			Sfx.play(&"ui_back")
			_after_slot_change())
		row.add_child(clear)
		box.add_child(row)
	if online:
		var note := UiKit.text(22, UiKit.HINT_COLOR)
		note.text = "Everyone plays the host's save: the host picks the slot."
		box.add_child(note)
	if CloudSave.instance != null:  # (the browser build: the saves live on quoats.xyz too)
		var cloud := UiKit.text(30, Color(0.62, 0.86, 1.0))
		cloud.text = "Cloud save code:  %s" % CloudSave.pretty(CloudSave.code())
		box.add_child(cloud)
		var info := UiKit.text(22, UiKit.HINT_COLOR)
		info.text = "Write it down: type it on another phone or PC to carry on there.  (%s)" % CloudSave.status
		box.add_child(info)
		var crow := HBoxContainer.new()
		crow.add_theme_constant_override("separation", 16)
		crow.add_child(_button("Copy code", func() -> void:
			DisplayServer.clipboard_set(CloudSave.pretty(CloudSave.code()))
			Sfx.play(&"ui_confirm")
			info.text = "Copied!  Paste it somewhere safe."))
		crow.add_child(_button("Load a code", func() -> void:
			Sfx.play(&"ui_confirm")
			CloudSave.instance.ask_and_load()))
		box.add_child(crow)
	box.add_child(_button("Close", _toggle_slots))
	add_child(panel)
	panel.z_index = 5
	var size := panel.get_combined_minimum_size()
	panel.size = size
	_fit_in_view(panel)


## Your stickers: every one you've collected, each with whether it's on the lobby's wall (new ones go
## straight on), and Shuffle (all of them somewhere new). Drag one on the wall with the mouse to move it.
func _toggle_stickers() -> void:
	if _close_panel("StickersPanel"):
		return
	var panel := PanelContainer.new()
	panel.name = "StickersPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := UiKit.heading("Stickers  %d / %d" % [Session.stickers.size(), Stickers.ids().size()])
	box.add_child(head)
	var note := UiKit.hint("A new one for every level you clear. Tick the ones to stick on the lobby's wall; drag them about with the mouse, or Arrange them with a controller." if not Session.stickers.is_empty() 		else "No stickers yet: clear a level to get your first!")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(760, 0)
	box.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	box.add_child(scroll)
	for id: String in Session.stickers:
		var cell := VBoxContainer.new()
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		var pic := Control.new()
		pic.custom_minimum_size = Vector2(120, 104)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var st := Stickers.make(id)
		st.scale = Vector2(0.72, 0.72)
		st.position = Vector2(60, 52) - st.size * 0.5
		pic.add_child(st)
		cell.add_child(pic)
		var on := CheckButton.new()
		on.name = "stk_" + id
		on.text = Stickers.name_of(id)
		on.focus_mode = Control.FOCUS_NONE
		on.add_theme_font_size_override("font_size", 16)
		on.button_pressed = not Session.stickers_hidden.has(id)
		on.toggled.connect(func(shown: bool) -> void:
			if shown:
				Session.stickers_hidden.erase(id)
			elif not Session.stickers_hidden.has(id):
				Session.stickers_hidden.append(id)
			Session.save_stickers())
		cell.add_child(on)
		grid.add_child(cell)
	var view := get_viewport_rect().size
	scroll.custom_minimum_size = Vector2(grid.get_combined_minimum_size().x + 16.0,
		minf(grid.get_combined_minimum_size().y, maxf(view.y - 380.0, 240.0)))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	var shuffle := _button("Shuffle", func() -> void:
		Session.sticker_spots.clear()
		Session.save_stickers()
		var board := get_node_or_null("StickerBoard")
		if board != null:
			board.refresh()
		Sfx.play(&"ui_confirm"))
	shuffle.modulate = Color(1.0, 0.85, 1.0)
	buttons.add_child(shuffle)
	var arrange := _button("Arrange", _arrange_stickers)  # (a controller moves them about: LB / RB, the stick)
	arrange.modulate = Color(0.8, 1.0, 0.85)
	buttons.add_child(arrange)
	var close := _button("Close", _toggle_stickers)
	close.modulate = MENU_TINTS["Close"]
	buttons.add_child(close)
	box.add_child(buttons)
	add_child(panel)
	panel.z_index = 5
	var size := panel.get_combined_minimum_size()
	panel.size = size
	_fit_in_view(panel)


## The full inventory from a lobby card (MapMenus.Inventory, as on the map): it works on a roster
## made from the lobby, and whatever's changed there goes back to the lobby entry (InvHost).
var _inv_menu: MapMenus.Inventory = null
var _inv_view: Control = null
var _inv_device := 0
var _inv_host: InvHost = null


class InvHost extends RefCounted:
	var lockstep = null
	var players: Array = []
	var hud := InvHud.new()
	var _devices: Dictionary = {}
	var lobby: Node

	func can_drop_in() -> bool:
		return false

	func drop_out(_slot: int) -> void:
		pass

	func on_cosmetics_changed(slot: int) -> void:
		lobby._inv_changed(slot)


class InvHud extends RefCounted:
	func flash(text: String, _t := 1.6, _icon = null, _c := Color.WHITE) -> void:
		Session._screen_note(text)

	func refresh_roster_card(_slot: int) -> void:
		pass


## Session.roster made from the lobby: what the inventories read and change.
func _lobby_roster() -> Array:
	var roster: Array = []
	for k in Net.lobby.size():
		var e: Dictionary = (Net.lobby[k] as Dictionary).duplicate(true)
		e.slot = k
		roster.append(e)
	Session.roster.assign(roster)
	return roster


## The full inventory (the button on their card, and the inventory key: in the lobby it's always the full one). `by`: a bot's,
## from the Bots page, steered with this (the page waits behind it).
func _open_lobby_inventory(i: int, by := NO_NAV) -> void:
	if _inv_menu != null or _look_editor != null or _name_editor != null or Net.lobby[i].ready:
		return
	var page := get_node_or_null("BotsPanel") as Control if by != NO_NAV else null
	if page != null:
		page.visible = false
	else:
		_end_pad_menu()
	_inv_device = int(Net.lobby[i].device)
	if BotBrain.is_bot(_inv_device):  # (a bot's things: whoever manages it goes through them)
		_inv_device = by if by != NO_NAV else _bot_driver(i)
		if _inv_device == NO_NAV:
			return
	var roster := _lobby_roster()
	_inv_host = InvHost.new()
	_inv_host.lobby = self
	for e: Dictionary in roster:
		_inv_host.players.append({slot = int(e.slot)})
		_inv_host._devices[int(e.slot)] = int(e.device)
	var who := Net.slot_of(Net.my_peer(), _inv_device)
	if who < 0:  # (worked by someone who hasn't joined: the mouse)
		who = i
		_inv_host._devices[i] = _inv_device
	_inv_menu = MapMenus.Inventory.new(_inv_host, i, who)
	_inv_view = _inv_menu.make_view()
	Sfx.play(&"ui_confirm")
	if _inv_view != null:
		var layer := CanvasLayer.new()
		layer.name = "InventoryLayer"
		layer.layer = 6
		add_child(layer)
		layer.add_child(_inv_view)
		_inv_view.call("refresh")


func _close_lobby_inventory() -> void:
	if _inv_menu != null:
		for s: int in (_inv_menu as MapMenus.Inventory).been:
			Net.economy_edit(s)  # (a guest: what it changed goes to the host's save)
	var layer := get_node_or_null("InventoryLayer")
	if layer != null:
		layer.queue_free()
	_inv_view = null
	_inv_menu = null
	_inv_host = null
	_refresh()
	var page := get_node_or_null("BotsPanel") as Control
	if page != null:  # (back to the Bots page it was opened from)
		page.visible = true
		_reopen_bots()


## Something worn changed in the inventory: its look and hat go back to the lobby entry (the
## costume, trail and pets are the save's own, already done).
func _inv_changed(slot: int) -> void:
	if slot >= Net.lobby.size():
		return
	var e := Session.roster.filter(func(r: Dictionary) -> bool: return int(r.slot) == slot)
	if e.is_empty():
		return
	var r: Dictionary = e[0]
	var s: Dictionary = Net.lobby[slot]
	var device := int(s.device)
	if int(r.color) != int(s.color) or r.get("look", {}) != s.get("look", {}):
		Net.lobby_look(device, {preset = int(r.color)} if (r.get("look", {}) as Dictionary).is_empty() else r.look)
	if int(r.get("hat", -1)) != int(s.get("hat", -1)):
		Net.lobby_input(device, Net.HAT, int(r.get("hat", -1)))
	if int(r.get("team", 0)) != int(s.get("team", 0)):
		Net.lobby_input(device, Net.TEAM, int(r.get("team", 0)) - int(s.get("team", 0)))
	_refresh()


## Arrange: the panel steps aside and whoever pressed it moves the stickers with their controller.
func _arrange_stickers() -> void:
	var board := get_node_or_null("StickerBoard")
	if board == null or Session.stickers.is_empty():
		return
	var device := _nav_device if _nav_device != NO_NAV else _menu_device()
	var sp := get_node_or_null("StickersPanel")
	if sp != null:
		sp.visible = false
	Sfx.play(&"ui_confirm")
	board.arrange(device)
	if board.arranging >= 0:
		Session._screen_note("LB / RB: pick a sticker   Stick: move it   Jump or Back: done")


## Pair a Wii Remote without Windows' own dialog (which fails on Windows 11): runs
## wiimote_pair.exe hidden, and shows what it says as it goes.
## The browser build: a Wii Remote over WebHID. The browser's own box picks it, and it only opens
## straight after a click or a key, so the panel has a button for it.
func _toggle_wii_web() -> void:
	if _close_panel("WiiWebPanel"):
		return
	var panel := PanelContainer.new()
	panel.name = "WiiWebPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var head := UiKit.heading("Connect a Wii Remote")
	box.add_child(head)
	var how := UiKit.text(26, UiKit.SUB_COLOR)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = 1000
	var can := WiiWeb.supported()
	if can:
		how.text = ("Pair the remote with this computer first (its Bluetooth settings, or the PC download's Pair Wii Remote), " +
			"and press a button on it so it's awake. Then Connect, and pick it in the box the browser opens. " +
			"After that it connects by itself whenever this page is open." + "
" +
			"With a Nunchuk it plays like on the PC; held sideways without one, the D-pad steers.")
	else:
		how.text = "Wii Remotes in the browser need Chrome or Edge on a computer (not a phone). The free PC download plays them too."
	box.add_child(how)
	var out := UiKit.text(24, Color.WHITE)
	out.name = "WiiWebStatus"
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.custom_minimum_size = Vector2(1000, 80)
	box.add_child(out)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	if can:
		buttons.add_child(_button("Connect", func() -> void:
			out.text = "Pick your Wii Remote in the browser's box..."
			WiiWeb.connect_remote()))
	buttons.add_child(_button("Close", _toggle_wii_web))
	box.add_child(buttons)
	var timer := Timer.new()
	timer.wait_time = 0.3
	timer.autostart = true
	timer.timeout.connect(func() -> void:
		var said := WiiWeb.take_status()
		var n := WiimoteBridge.present().size()
		if said != "":
			out.text = said
		elif n > 0 and out.text == "":
			out.text = "%d Wii Remote%s here: press A (or 2, held sideways) to join" % [n, "" if n == 1 else "s"])
	panel.add_child(timer)
	add_child(panel)
	panel.z_index = 5
	panel.size = panel.get_combined_minimum_size()
	_fit_in_view(panel)


func _toggle_wii_pair() -> void:
	if _close_panel("WiiPairPanel"):
		return
	var panel := PanelContainer.new()
	panel.name = "WiiPairPanel"
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	var head := UiKit.heading("Pair a Wii Remote")
	box.add_child(head)
	var how := UiKit.text(26, UiKit.SUB_COLOR)
	how.text = "Press the red SYNC button under the battery cover, so its lights blink. You only do this once: after that any button connects it, even after closing the game." + "\n" + "(Holding 1 + 2 also pairs it, but only until it turns off.)"
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size.x = 1000
	box.add_child(how)
	var out := UiKit.text(22, Color.WHITE)
	out.name = "PairOutput"
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.custom_minimum_size = Vector2(1000, 230)
	out.text = "Starting..."
	box.add_child(out)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.add_child(_button("Try again", func() -> void:
		_wii_pair_start(out)))
	buttons.add_child(_button("Forget paired remotes", func() -> void:
		_wii_pair_start(out, ["--forget"])))
	buttons.add_child(_button("Close", _toggle_wii_pair))
	box.add_child(buttons)
	var timer := Timer.new()
	timer.wait_time = 0.3
	timer.autostart = true
	timer.timeout.connect(func() -> void: _wii_pair_update(out))
	panel.add_child(timer)
	panel.tree_exiting.connect(_wii_pair_stop)
	add_child(panel)
	panel.z_index = 5
	var size := panel.get_combined_minimum_size()
	panel.size = size
	_fit_in_view(panel)
	_wii_pair_start(out)


var _wii_pid := -1
var _wii_log := ""


func _wii_pair_start(out: Label, extra: Array[String] = []) -> void:
	_wii_pair_stop()
	if DisplayServer.get_name() == "headless":
		out.text = "(not started: there's no screen)"
		return
	_wii_log = OS.get_user_data_dir().path_join("wiimote_pair.log")
	var args: Array[String] = ["--quiet", "--log", _wii_log]
	args.append_array(extra)
	_wii_pid = OS.create_process(WiimoteBridge.pair_tool_path(), args)
	out.text = "Looking for a Wii Remote..."


func _wii_pair_stop() -> void:
	if _wii_pid > 0 and OS.is_process_running(_wii_pid):
		OS.kill(_wii_pid)
	_wii_pid = -1


func _wii_pair_update(out: Label) -> void:
	if _wii_pid <= 0 or not FileAccess.file_exists(_wii_log):
		return
	var lines := FileAccess.get_file_as_string(_wii_log).strip_edges().split("\n")
	var shown := PackedStringArray()
	for l in lines.slice(maxi(lines.size() - 9, 0)):
		shown.append(l.strip_edges())
	var text := "\n".join(shown)
	var running := OS.is_process_running(_wii_pid)
	if text.contains("Done."):
		text += "\n" + "\n" + "All set. Press a button on each remote: they show up as controllers here. (Run Pair again for more.)"
	elif not running and not text.contains("Forgot every"):
		text += "\n" + "\n" + "That did not work. Press Try again, then the remote's SYNC button."
	out.text = text


## Another slot (or a wiped one): its progress in the lobby, and the panel redrawn.
func _after_slot_change() -> void:
	if Net.mode == Net.Mode.HOSTING:
		Net.share_rules()  # (its save's rules, what's unlocked and its things: everyone's)
	var b := find_child("SlotsButton", true, false) as Button
	if b != null:
		b.text = "Save %d" % Session.save_slot
	Net.changed.emit()
	_refresh()
	_toggle_slots()  # (closes it...)
	_toggle_slots()  # (...and opens it fresh)
	if not _nav_stack.is_empty() and _nav_device != NO_NAV:  # (a pad's cursor moves to the new one)
		_nav_stack[-1] = get_node("SlotsPanel")
		_nav.root = _nav_stack[-1]


## Open the rebinding page for a specific device: the same big menu as in a level (MenuPanel), with the
## sticks drawn live over it for a pad's deadzones, and a Close button for a mouse.
func _open_rebind_for_device(device: int) -> void:
	var frame := PanelContainer.new()  # (solid: nothing of the lobby shows through)
	frame.name = "RebindPanel"
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.12, 1.0)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(12)
	frame.add_theme_stylebox_override("panel", style)
	var holder := VBoxContainer.new()
	holder.name = "Column"
	holder.add_theme_constant_override("separation", 10)
	frame.add_child(holder)
	var rebind := RebindPage.new(device)
	add_child(rebind)
	var menu := MenuPanel.new()
	menu.name = "RebindMenu"
	menu.style.bg_color = Color(0, 0, 0, 0)  # (the frame is its background)
	menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	menu.tapped.connect(func(row: int, at: float) -> void:
		InputHub.touch_menu(rebind.device, Hud.tap_steps(row, rebind.selected_line(), at, not menu.tapped_value)))
	var close_btn := _button("Close", func() -> void:
		frame.queue_free()
		rebind.queue_free())
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.add_child(menu)
	holder.add_child(close_btn)
	add_child(frame)
	frame.z_index = 6
	rebind.changed.connect(func() -> void: _refresh_rebind_panel(holder, rebind))
	_refresh_rebind_panel(holder, rebind)


## The Controls page again after a change: the menu redraws its rows (nothing is rebuilt).
func _refresh_rebind_panel(holder: VBoxContainer, rebind: RebindPage) -> void:
	if not is_instance_valid(holder):
		return
	var menu := holder.get_node("RebindMenu") as MenuPanel
	var view := holder.get_node_or_null("Sticks") as DeadzoneView
	if rebind.dz and view == null:  # (the sticks drawn live: the disc is the playing deadzone, the ring the menus')
		view = DeadzoneView.new(rebind.device)
		view.name = "Sticks"
		view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		holder.add_child(view)
		holder.move_child(view, 0)
	elif not rebind.dz and view != null:
		holder.remove_child(view)
		view.queue_free()
	var safe := DisplayLayout.safe_area(self)
	var area := safe.size
	var others := 84.0 + (view.get_combined_minimum_size().y + 10.0 if view != null else 0.0)
	menu.room = Vector2(area.x * 0.92, maxf(area.y * 0.94 - others, 240.0))
	menu.show_menu(rebind.title(), rebind.lines(), rebind.selected_line(), rebind.note_count())
	var frame := holder.get_parent() as Control
	frame.size = Vector2.ZERO
	frame.size = frame.get_combined_minimum_size()
	frame.position = (safe.get_center() - frame.size * 0.5).max(safe.position).round()


## A mouse click (with a mouse button on the keyboard's Spin in Controls): that's a click - on a button, its
## press; on empty space, nothing - never Spin's Achievements here. Only Spin's keys and pad buttons open them.
func _clicking_button() -> bool:
	for b in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		if Input.is_mouse_button_pressed(b):
			return true
	return false


func _open_achievements() -> void:
	Sfx.play(&"ui_confirm")
	Session.lobby_front = _page != ""  # (come back to the main menu)
	Loading.go(ACHIEVEMENTS_SCENE)


func _bar_label(text: String) -> Label:
	var l := UiKit.text(24, UiKit.HINT_COLOR)
	l.text = text
	return l


func _field(text: String, width: float) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.custom_minimum_size = Vector2(width, 0)
	e.add_theme_font_size_override("font_size", 24)
	e.focus_mode = Control.FOCUS_CLICK  # pads / Tab must not land in the box
	e.select_all_on_focus = true
	e.selecting_enabled = false  # drag-select confines the cursor in the field
	e.caret_blink = true
	e.context_menu_enabled = false
	e.mouse_default_cursor_shape = Control.CURSOR_IBEAM
	e.text_submitted.connect(func(_t: String) -> void: e.release_focus())
	e.focus_exited.connect(func() -> void:
		e.deselect()
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)
	return e


func _button(text: String, pressed: Callable) -> Button:
	return UiKit.button(text, pressed)  # (the shared one: thumb-sized on a phone)


func _on_host() -> void:
	Sfx.play(&"ui_confirm")  # (the bots come along: online they're the host's players)
	get_viewport().gui_release_focus()
	Session.set_setting("host_port", int(_host_port.text))  # (remembered for next time)
	Net.host(int(_host_port.text))


func _on_host_online() -> void:
	Sfx.play(&"ui_confirm")  # (the bots come along)
	get_viewport().gui_release_focus()
	Net.host_online()


func _on_join_code() -> void:
	var code := _code_field.text.strip_edges().to_upper()
	if code.length() < 4:
		Sfx.play(&"ui_back")
		_code_field.grab_focus()
		return
	Sfx.play(&"ui_confirm")
	Net.drop_bots()
	get_viewport().gui_release_focus()
	_code_field.text = code
	Session.set_setting("join_code", code)
	Net.join_code(code)


## The browser build's address with ?join=CODE: opening it joins this game.
static func invite_link() -> String:
	return "https://quoats.github.io/STACKERZ/?join=%s" % Net.room_code


func _copy_invite() -> void:
	DisplayServer.clipboard_set(invite_link())
	Sfx.play(&"ui_confirm")
	_invite_button.text = "Copied: " + invite_link().trim_prefix("https://")
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		if is_instance_valid(_invite_button):
			_invite_button.text = "Copy invite link")


func _on_join() -> void:
	Sfx.play(&"ui_confirm")
	Net.drop_bots()
	get_viewport().gui_release_focus()
	Session.settings["join_port"] = int(_join_port.text)
	Session.set_setting("join_ip", _join_ip.text.strip_edges())
	Net.join(_join_ip.text.strip_edges(), int(_join_port.text))


func _physics_process(delta: float) -> void:
	if Net.in_round:
		return
	_anim_t += delta
	_fit_page(_col)
	_fit_page(_front_list)
	if _online_page != null and _online_page.get_child_count() > 0:
		_fit_page(_online_page.get_child(0) as Control)

	# Handle rebind page navigation if open
	var rebind: RebindPage = get_node_or_null("RebindPage")
	if rebind != null:
		var f := (_hub_wasd if rebind.device < 0 else _hub).poll(rebind.device)
		if InputFrame.steps(f, rebind.nav):
			# Closed the rebind page
			var panel := get_node_or_null("RebindPanel")
			if panel:
				panel.queue_free()
			rebind.queue_free()
		return  # don't process lobby input while rebinding
	
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var board := get_node_or_null("StickerBoard")
	for d in InputHub.all_devices():
		var f := (_hub_wasd if d < 0 else _hub).poll(d)  # (a keyboard's up key is up here, not jump)
		if _inv_menu != null:  # the full inventory: only whoever opened it
			if d == _inv_device:
				if InputFrame.steps(f, _inv_menu.step):
					_close_lobby_inventory()
				elif _inv_view != null:
					_inv_view.call("refresh")
			continue
		if board != null and board.arranging >= 0:  # arranging the stickers: only the arranger, and only that
			if d == board.arranging and board.pad_step(f, delta):
				var sp := get_node_or_null("StickersPanel")
				if sp != null:
					sp.visible = true
			continue
		if typing and d < 0:
			continue  # the keyboard is typing an address
		var i := Net.slot_of(Net.my_peer(), d)
		if _look_editor != null and d == _look_editor.driver:
			if _look_editor.nav(f, delta):
				_close_look_editor()
			continue
		if _name_editor != null and d == _name_editor.device:
			if _name_editor.nav(f, delta):
				_close_name_editor()
			continue
		if _page != "":  # a page: whoever touches their controller has the cursor
			if d != _nav_device and (f.pressed != 0 or absf(f.move_x) > 0.5 or absf(f.move_y) > 0.5):
				_nav_device = d
			if d == _nav_device:
				_nav_step(f, delta)
			continue
		if d == _nav_device:
			if f.just(InputFrame.PAUSE) and get_node_or_null("LobbyMenu") != null:
				Sfx.play(&"ui_back")  # (Esc / Start again: the menu closes, like it opened - a toggle)
				_end_pad_menu()
				continue
			_nav_step(f, delta)
			continue
		if f.just(InputFrame.SPIN) and (i < 0 or not Net.lobby[i].ready) and not _clicking_button():
			_open_achievements()
			return
		var any := InputHub.any_pad_button(d)
		var any_pressed: bool = any and not _pad_any.get(d, false)
		_pad_any[d] = any
		if i < 0:
			# A pad Godot has no button map for may not report A as A: any button joins.
			var unmapped := d >= 0 and not Input.is_joy_known(d)
			if (f.just(InputFrame.JUMP) or (unmapped and any_pressed)) and Net.lobby.size() < Session.MAX_PLAYERS \
					and not InputHub.is_echo(d):  # (not a gaming keyboard's own "pad", pressed with a key)
				if d >= 0 and not _keys_typed and OS.has_feature("web") and DisplayServer.is_touchscreen_available():
					var ghost := Net.slot_of(Net.my_peer(), InputHub.KB_A)
					if ghost >= 0:  # (a tap made it: a phone has no keyboard player)
						Net.lobby_input(InputHub.KB_A, Net.LEAVE)
				Net.lobby_input(d, Net.JOIN)
			continue
		_handle(i, d, f)
	_animate_previews()
	_show_devices()
	_paint_card_cursors()
	if _look_editor != null:
		DisplayLayout.fit_center(_look_editor)
	if _name_editor != null:
		DisplayLayout.fit_center(_name_editor)


## Every controller this machine sees, so a missing one is obvious, and a note
## when Windows' 4 Xbox-pad (XInput) limit is reached.
func _show_devices() -> void:
	var pads := InputHub.pads()
	var names := PackedStringArray(["Keyboard"])
	var xinput := 0
	for d in KeyboardBridge.present():
		names.append(InputHub.device_name(d))
	for d in pads:
		if WiimoteBridge.is_virtual(d):
			names.append(WiimoteBridge.name_of(d))
			continue
		if TouchPad.is_virtual(d):
			names.append("Touch controls (tap JOIN)")
			continue
		var n := InputHub.pad_name(d)
		if InputHub.is_xinput(d):
			xinput += 1
		elif not Input.is_joy_known(d):
			n += " (any button joins)"
		names.append("Pad %d: %s" % [d + 1, n])
	if Session.phone_web():
		names.remove_at(0)  # (a phone has no keyboard player)
	var text := ("Controllers seen: %s" % ",  ".join(names)) if not names.is_empty() \
		else "No controller yet: connect a Bluetooth controller and press any button on it"
	var warn := ""
	if xinput >= InputHub.XINPUT_MAX:
		warn = "Windows' XInput only sees %d Xbox-style pads at once: start the game with play.bat (or an exported build) for up to 12." % InputHub.XINPUT_MAX
	if text + warn != _devices_seen:
		_devices_seen = text + warn
		_devices_list.text = text  # (the main menu lists them; the lobby only warns)
		_devices_label.text = warn
		_devices_label.visible = warn != ""
	_update_hint()


## The next look along: the preset colours, then the looks saved on this machine. Each
## comes with the name, cosmetics and favourites it last had (a colour is a player). Ones someone else has are skipped.
func scroll_look(i: int, device: int, dir: int) -> void:
	var saved := LookEditor.saved()
	var n := Session.COLORS.size()
	var total := n + saved.size()
	var s := Net.lobby[i]
	var at := int(s.color)
	if at >= n:
		at = n
		for k in saved.size():
			if str(saved[k].name) == str(s.get("look", {}).get("name", "")):
				at = n + k
	for step in range(1, total):
		var c := wrapi(at + dir * step, 0, total)
		var taken := false
		for k in Net.lobby.size():
			if k == i:
				continue
			var other := Net.lobby[k]
			taken = taken or (int(other.color) == c if c < n
				else str(other.get("look", {}).get("name", "")) == str(saved[c - n].name))
		if taken:
			continue
		var wear: Dictionary = Session.remembered_wear(c) if c < n else saved[c - n].get("wear", {})
		var look: Dictionary = {preset = c} if c < n else saved[c - n]
		Net.lobby_look(device, look)
		_put_on(i, device, wear, c >= n)
		return


func _put_on(i: int, device: int, wear: Dictionary, profile := false) -> void:
	if wear.is_empty():
		return  # (a colour nobody's dressed yet: you keep what you've got on)
	if profile:  # (a saved player brings what it has on into this save; the rest is this save's to find)
		Session.grant_worn(i, wear)
	var hat := int(wear.get("hat", -1))
	if hat < 0 or Session.hats_for(i).has(hat):
		Net.lobby_input(device, Net.HAT, hat)
	Net.lobby_name(device, str(wear.get("name", "")))
	Session.put_on(i, wear)


## Does this controller's stick work its card's buttons? A pad (its D-pad has the colour and hat); a
## keyboard or a Wii Remote moves the colour and hat as before.
static func _stick_cursor(device: int) -> bool:
	return device >= 0 and not WiimoteBridge.is_virtual(device) and not BotBrain.is_bot(device)


## The buttons on card `i` the cursor can land on, in order.
func _card_buttons(i: int) -> Array[Button]:
	var out: Array[Button] = []
	if i < 0 or i >= _cards.size():
		return out
	for k in ["inv", "look", "rename", "team"]:
		var b: Button = _cards[i][k]
		if b.visible:
			out.append(b)
	return out


## The card cursor, drawn: the button it's on lit up gold.
func _paint_card_cursors() -> void:
	for i in _cards.size():
		var device := int(Net.lobby[i].device) if i < Net.lobby.size() else NO_NAV
		var list := _card_buttons(i)
		var at := int(_card_sel.get(device, -1))
		for k in ["inv", "look", "rename", "team"]:
			var b: Button = _cards[i][k]
			var on := at >= 0 and at < list.size() and list[at] == b
			if on != b.has_meta("lit"):
				if on:
					b.set_meta("lit", b.modulate)
					b.modulate = Color(1.35, 1.25, 0.55)
					b.add_theme_stylebox_override("normal", b.get_theme_stylebox("hover"))
				else:
					b.modulate = b.get_meta("lit")
					b.remove_meta("lit")
					b.remove_theme_stylebox_override("normal")


## A pad on its card: the stick moves the cursor over its buttons, A presses, B puts it away. True when
## that used the press (so it doesn't also ready up or leave).
func _card_cursor_step(i: int, device: int, f: InputFrame) -> bool:
	var list := _card_buttons(i)
	if list.is_empty() or Net.lobby[i].ready:
		_card_sel.erase(device)
		return false
	var raw := InputHub.raw_stick(device, false)
	var dz := InputHub.deadzone(false, true)
	var now := Vector2i(int(signf(raw.x)) if absf(raw.x) > maxf(dz, 0.5) else 0, int(signf(raw.y)) if absf(raw.y) > maxf(dz, 0.5) else 0)
	var was: Vector2i = _stick_dir.get(device, Vector2i.ZERO)
	_stick_dir[device] = now
	var step := 0
	if now.x != 0 and now.x != was.x:
		step = now.x
	elif now.y != 0 and now.y != was.y:
		step = now.y
	if step != 0:
		var at := int(_card_sel.get(device, -1))
		_card_sel[device] = clampi(at + step, 0, list.size() - 1) if at >= 0 else (0 if step > 0 else list.size() - 1)
		Sfx.play(&"ui_move")
	var sel := int(_card_sel.get(device, -1))
	if sel < 0:
		return false
	sel = mini(sel, list.size() - 1)
	if f.just(InputFrame.JUMP):
		_card_sel.erase(device)
		list[sel].pressed.emit()  # (as if clicked: it opens for this player)
		return true
	if f.just(InputFrame.BACK):
		_card_sel.erase(device)  # (put away: B again leaves, as ever)
		Sfx.play(&"ui_back")
		return true
	return false


## Is this Shift part of Win+Shift+S (the screenshot shortcut)? Only if the Windows key went down just
## now: after a screenshot Windows can keep its release to itself, and Godot then thought it was held
## for good, so Shift never opened the modes again until the Windows key was tapped.
var _meta_msec := -1000000


func _screenshot_keys() -> bool:
	return Input.is_key_pressed(KEY_META) and Time.get_ticks_msec() - _meta_msec < 1500


func _handle(i: int, device: int, f: InputFrame) -> void:
	var s := Net.lobby[i]
	var cursor := _stick_cursor(device)
	if cursor and _card_cursor_step(i, device, f):
		return
	var dir := signi(roundi(f.move_x))
	var vdir := signi(roundi(f.move_y))
	if cursor:  # (the D-pad has the colour and hat; the stick has the buttons)
		dir = int(InputHub.joy_button(device, JOY_BUTTON_DPAD_RIGHT)) - int(InputHub.joy_button(device, JOY_BUTTON_DPAD_LEFT))
		vdir = int(InputHub.joy_button(device, JOY_BUTTON_DPAD_DOWN)) - int(InputHub.joy_button(device, JOY_BUTTON_DPAD_UP))
	if i == 0 and (f.is_held(InputFrame.PREV) or f.is_held(InputFrame.NEXT)):
		dir = 0  # (a Wii Remote's D-pad left / right are the level, here: the stick has the colour)
	if dir != _axis.get(device, 0) and dir != 0 and not s.ready:
		scroll_look(i, device, dir)
	_axis[device] = dir
	if vdir != _vaxis.get(device, 0) and vdir != 0 and not s.ready:
		Net.lobby_input(device, Net.HAT, Favourites.next_hat(i, int(s.get("hat", -1)), vdir))  # (what's on and the favourites)
	_vaxis[device] = vdir

	if f.just(InputFrame.CROUCH) and not s.ready:
		_open_look_editor(i, device)
		return
	if f.just(InputFrame.STORAGE) and not s.ready:  # the inventory key (Tab / View / Minus): the full inventory
		_open_lobby_inventory(i)
		return
	if f.just(InputFrame.JUMP) and not s.ready:
		Net.lobby_input(device, Net.READY)
	elif f.just(InputFrame.BACK):
		var leaving: bool = not s.ready
		Net.lobby_input(device, Net.BACK)
		if leaving:
			return
	if i == 0 and (f.just(InputFrame.PREV) or f.just(InputFrame.NEXT)):
		Net.lobby_input(device, Net.LEVEL, 1 if f.just(InputFrame.NEXT) else -1)
	# (the Windows key held: that's Win+Shift+S, the screenshot shortcut, not Shift for the modes)
	if i == 0 and f.just(InputFrame.RUN) and not f.is_held(InputFrame.BACK) and not (device < 0 and _screenshot_keys()):  # X / Shift (a pad's B also runs: that's Back)
		_open_mode_picker(device)
		return
	if f.just(InputFrame.PAUSE):
		if Net.all_ready():
			Net.lobby_input(device, Net.START)
		else:
			_open_pad_menu(device)
			return


func _add_card() -> void:
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(16)
	style.set_border_width_all(6)
	style.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)
	var name_label := UiKit.text(36)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(name_label)
	var k_inv := _cards.size()
	var inv := _button("Inventory", func() -> void:  # (the full inventory, as on the map and in a level)
		if k_inv < Net.lobby.size():
			_open_lobby_inventory(k_inv))
	inv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	inv.modulate = Color(1.0, 0.92, 0.6)
	var inv_slot := CenterContainer.new()  # (keeps its room when the button hides: a card readying up doesn't shrink)
	inv_slot.add_child(inv)
	box.add_child(inv_slot)
	var badge := HBoxContainer.new()  # online: the host's crown, and PC / Browser / Phone
	badge.alignment = BoxContainer.ALIGNMENT_CENTER
	badge.add_theme_constant_override("separation", 6)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var crown := TextureRect.new()
	crown.texture = _crown_texture()
	crown.custom_minimum_size = Vector2(33, 24)
	crown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crown.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	badge.add_child(crown)
	var bot_tag := Hud.bot_badge(26)  # (a bot: BOT, where the host's crown goes)
	badge.add_child(bot_tag)
	var brain := MenuGlyph.new("brain", BotLearn.PINK, 30.0)  # (level 10: self-improving)
	badge.add_child(brain)
	var plat := UiKit.text(20, UiKit.SUB_COLOR)
	badge.add_child(plat)
	badge.visible = false
	box.add_child(badge)
	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(196, 256)  # (the frame's cropped to the figure: it fills this)
	preview.texture = AtlasTexture.new()
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	# their figure (in their costume) with up to PETS_SHOWN of the pets following them, half each side
	var fig_row := HBoxContainer.new()
	fig_row.alignment = BoxContainer.ALIGNMENT_CENTER
	fig_row.add_theme_constant_override("separation", 2)
	var pets: Array[TextureRect] = []
	var sides: Array[VBoxContainer] = [VBoxContainer.new(), VBoxContainer.new()]
	for side in sides:
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.add_theme_constant_override("separation", 2)
		for j in PETS_SHOWN / 2:
			var pet := TextureRect.new()
			pet.custom_minimum_size = Vector2(46, 46)
			pet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pet.mouse_filter = Control.MOUSE_FILTER_IGNORE
			side.add_child(pet)
			pets.append(pet)
	fig_row.add_child(sides[0])
	fig_row.add_child(preview)
	fig_row.add_child(sides[1])
	box.add_child(fig_row)
	var hat := TextureRect.new()  # worn on the preview's head
	hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_child(hat)
	var figure: CardFigure = null  # (the live 3D figure, in the players' style: it turns, dances and spins)
	if CardFigure.available():
		figure = CardFigure.new()
		figure.set_anchors_preset(Control.PRESET_FULL_RECT)
		preview.add_child(figure)
		preview.self_modulate.a = 0.0
	var info := UiKit.text(24)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	var k := _cards.size()
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 8)
	box.add_child(buttons)
	var look := _button("Look", func() -> void:
		if k < Net.lobby.size():
			var dev := int(Net.lobby[k].device)
			if BotBrain.is_bot(dev):
				_open_look_editor(k, dev, _bot_driver(k))  # (a bot's: whoever manages it works the editor)
			else:
				_open_look_editor(k, dev))
	buttons.add_child(look)
	var rename := _button("Name", func() -> void:
		if k < Net.lobby.size():
			var dev := int(Net.lobby[k].device)
			if BotBrain.is_bot(dev):
				_edit_bot_name(k, _bot_driver(k))
			else:
				_open_name_editor(k, dev))
	buttons.add_child(rename)
	var team := _button("Team", func() -> void:
		if k < Net.lobby.size():
			Net.lobby_input(int(Net.lobby[k].device), Net.TEAM, 1))
	buttons.add_child(team)
	_grid.add_child(card)
	# (in the tree, so the theme's fonts count: the buttons' rooms stay when they hide, so readying up
	# doesn't shrink the card or move it)
	inv_slot.custom_minimum_size = inv.get_combined_minimum_size()
	buttons.custom_minimum_size.y = look.get_combined_minimum_size().y
	_cards.append({card = card, preview = preview, pets = pets, name_label = name_label, info = info, style = style, hat = hat,
		look = look, rename = rename, team = team, badge = badge, crown = crown, plat = plat, bot_tag = bot_tag, brain = brain, inv = inv,
		figure = figure})


## The part of a character frame a lobby card shows: the figure, room for a hat over it and a walk's swing.
const LOBBY_CROP := Rect2(24, 14, 80, 106)
## Pets shown beside a player's figure on their lobby card (half each side).
const PETS_SHOWN := 6


## The host's crown on a lobby card (pixel art, made here).
static func _crown_texture() -> Texture2D:
	return Hud.host_crown()


var _bots_seen := ""  # the lobby's bots as last shown (a guest's Bots page follows the host's changes)


func _refresh() -> void:
	var roster := Net.lobby
	Session.remember_players(roster, Net.my_peer())
	if Net.mode == Net.Mode.JOINED:
		var bots := str(roster.filter(func(e: Dictionary) -> bool: return BotBrain.is_bot(int(e.device))))
		if bots != _bots_seen:
			_bots_seen = bots
			_reopen_bots.call_deferred()
	var before := _cards.size()
	while _cards.size() < roster.size():
		_add_card()
	while _cards.size() > roster.size():
		_cards.pop_back().card.queue_free()
	if _cards.size() != before:
		_update_grid_columns.call_deferred()  # (a different number of cards: a different size for them)
	for i in roster.size():
		var s := roster[i]
		var ui := _cards[i]
		var c: Color = Session.look_color(s.color)
		ui.style.bg_color = c.darkened(0.7)
		var team := int(s.get("team", 0)) if Session.teams_on() else 0
		ui.style.border_color = Color.GOLD if s.ready else (Session.team_color(team) if team != 0 else c)
		var tag := Session.clean_name(str(s.get("name", "")))
		ui.name_label.text = "P%d" % (i + 1) if tag == "" else tag
		ui.name_label.add_theme_font_size_override("font_size", 36 if tag.length() <= 8 else 26)
		ui.name_label.add_theme_color_override("font_color", c)
		var bot := BotBrain.is_bot(int(s.device))
		ui.badge.visible = Net.is_online() or bot
		ui.crown.visible = int(s.peer) == 1 and Net.is_online()
		ui.bot_tag.visible = bot
		ui.brain.visible = bot and BotLearn.is_on(str(s.get("bot_learn", "")))
		if bot:
			Hud.tint_bot_badge(ui.bot_tag, c)
		ui.plat.visible = Net.is_online()
		ui.plat.text = "%s%s%s" % ["HOST  " if int(s.peer) == 1 else "", Net.PLATFORM_NAMES.get(Net.platform_of(s), "PC"),
			"  (tab hidden)" if Net.away.has(int(s.peer)) else ""]
		ui.plat.add_theme_color_override("font_color", Color.GOLD if int(s.peer) == 1 else UiKit.SUB_COLOR)
		var device := InputHub.device_name(s.device)
		var machine := Net.machine_name(s.peer)
		if machine != "":
			device += " (%s)" % machine
		ui.info.text = "%s  -  %s\n%s\n%s" % [Session.look_name(s.color), Hats.name_of(int(s.get("hat", -1))), device,
			"Bot" if BotBrain.is_bot(int(s.device)) else ("READY!" if s.ready else "< color >   ^ hat v")]
		if Session.teams_on():
			ui.info.text += "  (%s)" % Session.team_name(int(s.get("team", 0)))
		ui.look.visible = (s.peer == Net.my_peer() or bot) and not s.ready and (not bot or _bot_driver(i) != NO_NAV)
		ui.rename.visible = ui.look.visible
		ui.inv.visible = ui.look.visible
		ui.team.visible = ui.look.visible and Session.teams_on()
		ui.team.text = Session.team_name(int(s.get("team", 0)))
	if _name_editor != null:
		var at := _slot_of_dev(_name_editor.device)
		if at < 0 or Net.lobby[at].ready:
			_close_name_editor()
		else:
			_name_editor.lobby_index = at
	if _look_editor != null:  # the roster moved under the editor: follow its player (or close)
		var at := _slot_of_dev(_look_editor.device)
		if at < 0 or Net.lobby[at].ready:
			_close_look_editor()
		else:
			_look_editor.lobby_index = at
	if Session.speedrun:
		var w := Session.world_of_level(Session.level_index)
		var best: float = float(Session.speedrun_best.get(w, 0.0))
		_level_label.text = "SPEEDRUN  -  from %s %s to the end of %s     World best %s\n(LB/RB start level, X / Shift: pick a mode)" % [
			Session.level_label(Session.level_index), _level_title(Session.level_index), Session.world_name(Session.level_index),
			Hud.format_split(best) if best > 0.0 else "--"]
	elif Session.race:
		_level_label.text = "RACE  -  World %s  %s  -  %s     First to the goal wins!\n(P1: LB/RB or the menu's Race level: pick the level;  X / Shift: pick a mode)" % [
			Session.level_label(Session.level_index), Session.world_name(Session.level_index), _level_title(Session.level_index)]
	elif Session.remix:
		_level_label.text = ("REMIX  -  %s  -  World %s  %s     %s\n(P1: LB/RB: level;  the menu's Remix level: twist and level;  X / Shift: pick a mode)" % [
			Remix.name_of(Session.remix_pick), Session.level_label(Session.level_index), _level_title(Session.level_index),
			"Badge earned" if Session.has_remix(Session.level_path(Session.level_index), Session.remix_pick) else Remix.words_of(Session.remix_pick)]) \
			if Net.mode == Net.Mode.JOINED or not Session.remix_levels().is_empty() else "REMIX  -  Clear a level first, then play it again here with a twist!\n(P1: X / Shift: pick a mode)"
	elif Session.party_night:
		_level_label.text = "PARTY NIGHT  -  %d games picked at random  (%s)\n(P1: the menu's Party Night: games and rounds;  X / Shift: pick a mode)" % [
			Session.night_rounds, {"2d": "2D", "3d": "3D"}.get(Session.night_kind, "2D and 3D")]
	elif Session.party >= 0:
		var path: String = Session.party_levels()[Session.party]
		var lv = JSON.parse_string(FileAccess.get_file_as_string(path))
		var title := str(lv.get("name", "?")) if lv is Dictionary else "?"
		var in_3d := " in 3D" if Session.party_path() != path else ""
		if Session.BATTLE_ARENAS.has(path):
			_level_label.text = "BATTLE MODE%s  -  %s     3 hearts, 3 stocks: last one standing\n(P1: X / Shift: pick a mode)" % [in_3d, title.trim_prefix("Battle: ")]
		else:
			var rules := str(Minigame.RULES.get(str((lv.get("minigame", {}) as Dictionary).get("mode", "")), "")) if lv is Dictionary else ""
			_level_label.text = "MINIGAME%s  -  %s     %s\n(P1: X / Shift: pick a mode)" % [in_3d, title, rules]
	else:
		var level_name := _level_title(Session.level_index)
		var key := Session.level_path(Session.level_index)
		_level_label.text = "World %s  %s  -  %s     Crowns %d/3\n(P1: LB/RB to pick, %d unlocked;  X / Shift: pick a mode)" % [
			Session.level_label(Session.level_index), Session.world_name(Session.level_index), level_name,
			Session.medal_count(key), Net.unlocked()]
	var phone := Session.phone_web()  # (no keyboard on a phone: only the pad's names)
	if phone:
		_level_label.text = _level_label.text.replace("X / Shift", "X")
	if TouchPad.active() and not InputHub.pads().any(func(d: int) -> bool: return d != TouchPad.DEVICE and not Bindings.is_keyboard(d)):
		# (the on-screen buttons say what they do: the same words here, not a pad's letters)
		_level_label.text = _level_label.text.replace("LB/RB to pick", "LEVEL arrows to pick").replace("X: pick", "MODE: pick").replace("X / Shift: pick", "MODE: pick")
	if roster.is_empty():
		_banner.text = ("Tap JOIN to join" if TouchPad.active() else "Press A to join") if phone else "Press A / Space / Up to join"
	elif Net.all_ready():
		_banner.text = "Everyone ready! Press START to begin" if phone else "Everyone ready! Press START / Enter to begin"
	else:
		_banner.text = "%d joined - waiting for everyone to ready up" % roster.size()
	_refresh_net_bar()
	_play_changes(roster)


## `driver`: who works it, when that isn't the player whose look it is (a bot's).
func _open_look_editor(i: int, device: int, driver := NO_NAV) -> void:
	if driver == NO_NAV:
		driver = device
	if _look_editor != null or i < 0 or i >= Net.lobby.size() or Net.lobby[i].ready:
		return
	Sfx.play(&"ui_confirm")
	_look_editor = LookEditor.new(i, device)
	_look_editor.theme = theme  # (a CanvasLayer between them: the theme doesn't reach it on its own)
	_look_editor.closed.connect(_close_look_editor)
	_look_editor.driver = driver
	_look_editor.name_requested.connect(func() -> void:
		var dev := _look_editor.device
		_close_look_editor()
		if BotBrain.is_bot(dev):
			_edit_bot_name(_slot_of_dev(dev), driver)
		else:
			_open_name_editor(Net.slot_of(Net.my_peer(), dev), dev))
	var layer := CanvasLayer.new()  # over everything in the lobby
	layer.layer = 5
	add_child(layer)
	layer.add_child(_look_editor)
	var size := _look_editor.get_combined_minimum_size()
	_look_editor.size = size
	_look_editor.position = (DisplayLayout.viewport_size(self) - size) * 0.5


func _open_name_editor(i: int, device: int) -> void:
	if _name_editor != null or _look_editor != null or i < 0 or i >= Net.lobby.size() or Net.lobby[i].ready:
		return
	Sfx.play(&"ui_confirm")
	_show_name_editor(NameEditor.new(i, device))


func _show_name_editor(editor: NameEditor) -> void:
	_name_editor = editor
	_name_editor.theme = theme
	_name_editor.closed.connect(_close_name_editor)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(_name_editor)
	_name_editor.centre()
	_name_editor.centre.call_deferred()  # (...and once its letters are measured)


func _close_name_editor() -> void:
	if _name_editor != null:
		_name_editor.get_parent().queue_free()
		_name_editor = null
		get_viewport().gui_release_focus()
		if get_node_or_null("BotsPanel") != null:
			_reopen_bots.call_deferred()


func _close_look_editor() -> void:
	if _look_editor != null:
		_look_editor.get_parent().queue_free()
		_look_editor = null
		get_viewport().gui_release_focus()
		if get_node_or_null("BotsPanel") != null:
			_reopen_bots.call_deferred()


## Sound for whatever changed in the roster, from this machine or any other.
func _play_changes(roster: Array) -> void:
	var now: Array = []
	for s in roster:
		now.append([s.color, s.ready, s.get("hat", -1)])
	if _heard_level >= 0:
		if now.size() > _heard.size():
			Sfx.play(&"join")
		elif now.size() < _heard.size():
			Sfx.play(&"ui_back")
		else:
			for i in now.size():
				if now[i][1] and not _heard[i][1]:
					Sfx.play(&"ready")
				elif _heard[i][1] and not now[i][1]:
					Sfx.play(&"ui_back")
				elif now[i][0] != _heard[i][0]:
					Sfx.play(&"ui_move")
				elif now[i][2] != _heard[i][2]:
					Sfx.play(&"ui_move")
			if Session.level_index != _heard_level:
				Sfx.play(&"ui_move")
	_heard = now
	_heard_level = Session.level_index


func _refresh_net_bar() -> void:
	var online := Net.is_online()
	for c: Control in [_host_port, _join_ip, _join_port, _code_field]:
		c.editable = not online
	_host_button.disabled = online
	_join_button.disabled = online
	_host_online_button.disabled = online
	_join_code_button.disabled = online
	_leave_button.visible = online
	var relay := Net.transport == Net.Transport.RELAY and online
	_invite_button.visible = relay and Net.mode == Net.Mode.HOSTING and Net.room_code != ""
	_code_label.visible = relay and Net.room_code != "" and Net.mode != Net.Mode.CONNECTING
	_code_label.text = "ROOM CODE  %s" % Net.room_code
	# In a game: the Online page has done its job. Dropped out of one: back to it, with the reason.
	var playing := Net.mode == Net.Mode.HOSTING or Net.mode == Net.Mode.JOINED
	if playing and _page == "online":
		_show_page("")
	elif _was_online and not playing and _page == "":
		_was_online = false
		_show_page("online")
	_was_online = playing
	var text := Net.status_text()
	if Net.mode == Net.Mode.HOSTING and not relay:
		var lan := _lan_address()
		if lan != "":
			text += " - LAN IP %s" % lan
		if Net.internet_note != "":
			text += " - " + Net.internet_note
	if Net.mode == Net.Mode.HOSTING and relay and OS.has_feature("web"):
		text += " - hosting from a browser: keep this tab open and in front (the PC download hosts better)"
	if Net.update_note != "":
		text = Net.update_note + ("\n" + text if text != "" else "")
	_net_status.text = text
	_net_status.visible = text != ""
	var idle := ("Host and share the room code, or type a friend's. Browser and PC download play together "
		+ "(same version). The free PC download at quoats.xyz/game runs smoother and hosts better.") if OS.has_feature("web") else \
		("Host online and share the room code: friends join from the download or the browser (same version). "
		+ "Direct: friends on your network join your address; over the internet, forward the port.")
	_online_status.text = text if text != "" else idle


## This machine's LAN IPv4 address, for telling friends where to join.
static func _lan_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			return a
	return ""


func _animate_previews() -> void:
	# (the first frames lay things out in steps: fit the cards again until the sizes settle)
	var fit_sig := "%s %d %d" % [str(DisplayLayout.viewport_size(self)), _cards.size(), roundi(_col.get_combined_minimum_size().y)]
	if fit_sig != _fit_sig:
		_fit_sig = fit_sig
		_update_grid_columns()
	if Session.teams_on() != _teams_shown:  # (the rule's in Settings)
		_teams_shown = Session.teams_on()
		Net.share_rules()
	var frame := int(_anim_t * 12.0) % 12
	for i in mini(_cards.size(), Net.lobby.size()):
		var s := Net.lobby[i]
		var sf := SpriteLibrary.frames()
		var anim := &"walk" if s.ready else &"idle"
		var n := maxi(sf.get_frame_count(anim), 1)
		var crop := LOBBY_CROP
		var figure: CardFigure = _cards[i].figure
		if figure != null:
			figure.show_player(int(s.color), Session.costume_of(i), int(s.get("hat", -1)), bool(s.ready))
		SpriteLibrary.crop(anim, frame % n, crop, _cards[i].preview.texture as AtlasTexture)  # (just the figure, filling its box)
		_cards[i].preview.material = SpriteLibrary.material_for(int(s.color), Session.costume_of(i))  # (in their costume)
		var on: Array = Session.owned_of(i).get("pets_on", [])
		var pets: Array = _cards[i].pets
		var per_side := pets.size() / 2
		for k in pets.size():  # (left, right, left...: two pets flank the figure, not both on one side)
			var pet: TextureRect = pets[(k % 2) * per_side + k / 2]
			var v := int(on[k]) if k < on.size() else -1
			pet.material = PetGrowth.coat(PetGrowth.stage_of(i, v), v) if v >= 0 else null
			pet.texture = Hud.pet_icon(v, "pets") if v >= 0 else null  # (in the pets' style: Medium ink, Low pixel)
			pet.modulate.a = 1.0 if v >= 0 else 0.0  # (an empty spot keeps its room: the figure stays centred)
			pet.flip_h = k % 2 == 1  # (both sides face the figure)
			pet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if Styles.of("pets") == "pixel" else CanvasItem.TEXTURE_FILTER_LINEAR
		var hat: TextureRect = _cards[i].hat
		var hi := int(s.get("hat", -1))
		hat.visible = hi >= 0 and figure == null  # (the 3D figure wears its own)
		if hi >= 0:
			# the frame is drawn centered and scaled to fit the preview box (keep aspect)
			var box: Vector2 = _cards[i].preview.size
			var k := minf(box.x / crop.size.x, box.y / crop.size.y)
			var at := (box - crop.size * k) * 0.5
			var head := Hats.head_2d(anim, frame % n)
			var a := Hats.sprite_anchor(hi)
			hat.texture = Hats.texture(hi)
			hat.size = Hats.cell() * k
			hat.position = at + (Vector2(head.x, head.y) - crop.position - a) * k
			hat.pivot_offset = a * k
			hat.rotation = deg_to_rad(head.z)


func _level_title(index: int) -> String:
	var data = JSON.parse_string(FileAccess.get_file_as_string(Session.level_path(index)))
	return data.get("name", "?") if data is Dictionary else "?"
