extends CanvasLayer

## Autoload "Chat": text chat, the way block-building games do it. T opens a line at the bottom left of the
## whole screen (Enter too while online; "/" opens it with the slash typed, for a command); Enter sends,
## Esc cancels. Lines show as "<Name> words" in the sender's colour, stay SHOW_SEC and fade; while the line
## is open the last HISTORY lines show and scroll (wheel, PageUp / PageDown). Up / Down bring back what you sent.
## A phone opens it from the CHAT button. A pad opens it from the pause menus' Chat row, the lobby menu's or the "chat"
## binding, and types on the lobby's on-screen keys (NameEditor), in its player's part of the screen: each pad has its
## own, so several can type at once while everyone else plays on.
##
## Chat isn't part of the game: online it's its own reliable message through the host (Net.chat_send), never
## in the lockstep frames. While the line is open this machine's keyboards (and the device that opened it)
## read as nothing pressed (InputHub.chat_devices), so that player stops; everyone else plays on. Sits above
## the bottom row of HUD cards, so it never covers a splitscreen player's HUD.
##
## Commands: /help, /me <does something>, /list (who's here), /clear (this screen's history).

const MAX_LEN := 120
const HISTORY := 100
const SHOW_SEC := 10.0
const FADE_SEC := 1.5
const FONT := 24             # (the pixel font is 12 px a line: multiples of 12 stay crisp)
const MARGIN := 16.0
const NOBODY := -100000      # (no device given: whoever opened the line)
const HOLD_MSEC := 800       # after closing, the keys stay ignored this long or until let go (Enter isn't also Pause)
const SYSTEM := Color(1.0, 0.9, 0.45)
const NOTE := Color(0.7, 0.76, 0.9)
const COMMANDS := [["/help", "this list"], ["/me <action>", "* You wave"], ["/list", "who's playing"], ["/clear", "clear the chat here"]]

## Scenes chat opens in (not the title or the editors, which use T themselves).
const SCENES := ["res://scenes/world.tscn", "res://scenes/map.tscn", "res://scenes/lobby.tscn"]

var _lines: Array[Dictionary] = []   # {label: RichTextLabel, at: msec}
var _open := false
var _device := InputHub.KB_A         # who opened it
var _blocked: Array[int] = []
var _root: Control
var _box: VBoxContainer
var _scroll: ScrollContainer
var _log: VBoxContainer
var _edit: LineEdit
var _sent: Array[String] = []        # what this machine sent, for Up / Down
var _recall := -1
var _seen: Dictionary = {}           # "peer:device" -> name: the online roster, for joined / left lines
var _seen_mode := -1
var _dirty_scroll := false
var _opened_frame := 0
var _pads: Dictionary = {}           # a pad typing on its on-screen keys -> its NameEditor
var _pad_layer: CanvasLayer          # ...drawn over the HUD
var _hub := InputHub.new()


func _ready() -> void:
	layer = 9  # (just under the HUD: it keeps clear of the HUD's pieces, and anything it can't still draws over it)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_box = VBoxContainer.new()
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 4)
	_root.add_child(_box)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_scroll)
	_log = VBoxContainer.new()
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.alignment = BoxContainer.ALIGNMENT_END
	_log.add_theme_constant_override("separation", 0)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_log)
	_edit = LineEdit.new()
	_edit.max_length = MAX_LEN
	_edit.placeholder_text = "Say something  (Enter sends, Esc cancels, /help)"
	_edit.context_menu_enabled = false
	_edit.virtual_keyboard_enabled = true  # (a phone's browser shows its keyboard)
	_edit.add_theme_font_override("font", Hud.toast_font())
	_edit.add_theme_font_size_override("font_size", FONT)
	_edit.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.4))
	_edit.add_theme_stylebox_override("normal", UiKit.box(Color(0, 0, 0, 0.6), Color(1, 1, 1, 0.25), 2, 4, 8))
	_edit.add_theme_stylebox_override("focus", UiKit.box(Color(0, 0, 0, 0), Color.TRANSPARENT, 0, 4, 0))
	_edit.visible = false
	_edit.text_submitted.connect(_submit)
	_box.add_child(_edit)
	Net.chat_heard.connect(_heard)
	Net.chat_from.connect(func(slot: int, text: String, kind: String) -> void: ChatBubbles.show(get_tree(), slot, text, kind))
	Net.changed.connect(_roster_changed)
	Net.pet_met.connect(_pet_met)


# --- opening and closing ------------------------------------------------------------------------------------

func is_open() -> bool:
	return _open or not _pads.is_empty()


## Opens the line for `device` (a keyboard, a pad, the touch pad), with `typed` already in it.
func open(device: int, typed := "") -> void:
	if not Bindings.is_keyboard(device) and not TouchPad.is_virtual(device):
		_open_keys(device, typed)
		return
	if _open:
		return
	_open = true
	_device = device
	_blocked.assign([InputHub.KB_A, InputHub.KB_B, device])  # (typing on a keyboard: none of its players moves)
	_blocked.append_array(KeyboardBridge.present())
	for d in _blocked:
		InputHub.chat_devices[d] = 0
	_recall = -1
	_opened_frame = Engine.get_process_frames()
	_edit.text = typed
	_edit.visible = true
	_edit.grab_focus()
	_edit.caret_column = typed.length()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_dirty_scroll = true


func close() -> void:
	if not _open:
		return
	_open = false
	_edit.release_focus()
	_edit.visible = false
	_edit.text = ""
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	var until := Time.get_ticks_msec() + HOLD_MSEC
	for d in _blocked:
		InputHub.chat_devices[d] = until
	_blocked.clear()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dirty_scroll = true


func _open_keys(device: int, typed: String) -> void:
	if _pads.has(device):
		return
	if _pad_layer == null:
		_pad_layer = CanvasLayer.new()
		_pad_layer.layer = 12
		add_child(_pad_layer)
	var i := Net.slot_of(Net.my_peer(), device)
	var keys := NameEditor.new(maxi(i, 0), device, {title = "%s  -  chat" % (_name_of(i) if i >= 0 else "Chat"), text = typed, max = MAX_LEN, chat = true,
		done = func(text: String) -> void: _submit(text, device)})
	keys.theme = UiSkin.lobby_theme()
	keys.closed.connect(_close_keys.bind(device))
	keys.modulate.a = 0.0  # (till it's in its place)
	_pad_layer.add_child(keys)
	_pads[device] = keys
	InputHub.chat_devices[device] = 0
	InputHub.typing = device
	_hub.prime(device)  # (the press that opened it types nothing)
	InputHub.typing = -100000
	Sfx.play(&"ui_confirm")
	_dirty_scroll = true


func _close_keys(device: int) -> void:
	if not _pads.has(device):
		return
	(_pads[device] as Node).queue_free()
	_pads.erase(device)
	InputHub.chat_devices[device] = Time.get_ticks_msec() + HOLD_MSEC
	_dirty_scroll = true


## Each pad's keys: read, and kept at the bottom of its player's part of the screen, side by side with others there.
func _step_keys(dt: float) -> void:
	var scene := get_tree().current_scene
	var there := scene != null and SCENES.has(scene.scene_file_path)
	for d: int in _pads.keys():
		if not there or not InputHub.pads().has(d):
			_close_keys(d)
			continue
		InputHub.typing = d
		var f := _hub.poll(d)
		InputHub.typing = -100000
		(_pads[d] as NameEditor).nav(f, dt)
	if _pads.is_empty():
		return
	var slots := {}  # pad -> its player
	var devices: Variant = scene.get(&"_devices")
	if devices is Dictionary:
		for s: int in devices:
			if _pads.has(int(devices[s])) and (Net.mode == Net.Mode.OFFLINE or Net.slot_is_mine(s)):
				slots[int(devices[s])] = s
	var own: Variant = scene.get(&"_own")
	var hud: Hud = scene.get(&"hud") if scene.get(&"hud") is Hud else null
	var order: Array = _pads.keys()
	order.sort()
	for d: int in order:
		var keys: NameEditor = _pads[d]
		var area := Rect2(Vector2.ZERO, _root.size)
		if own is OwnMenus and slots.has(d):
			area = (own as OwnMenus).area_of(slots[d], slots.values())
		elif order.size() > 1:
			area = Rect2(_root.size.x * order.find(d) / order.size(), 0, _root.size.x / order.size(), _root.size.y)
		if hud != null and area.end.y > _root.size.y - 2.0:  # (over the player cards)
			area.size.y -= hud.bottom_inset()
		var need := keys.get_combined_minimum_size()
		keys.size = need
		var k := minf(minf((area.size.x - 16.0) / need.x, maxf(area.size.y * 0.62, minf(area.size.y - 16.0, 300.0)) / need.y), 1.0)
		keys.scale = Vector2(k, k)
		keys.position = Vector2(area.get_center().x - need.x * k * 0.5, area.end.y - need.y * k - 10.0).round()
		keys.modulate.a = 1.0


## Can a key / button open it now: in a level, on the islands or in the lobby, nothing else typing, not in a menu.
func can_open(device: int) -> bool:
	var scene := get_tree().current_scene
	if (_open and (Bindings.is_keyboard(device) or TouchPad.is_virtual(device))) or _pads.has(device) or scene == null or not SCENES.has(scene.scene_file_path) or InputHub.map_open:
		return false
	var f := get_viewport().gui_get_focus_owner()
	if (f is LineEdit or f is TextEdit) and f != _edit:
		return false
	if scene.scene_file_path == SCENES[2]:
		return true
	return InputHub.in_play and not InputHub.menu_devices.has(device)


func _input(event: InputEvent) -> void:
	if _open:
		if event is InputEventKey and event.pressed:
			match (event as InputEventKey).keycode:
				KEY_ESCAPE:
					close()
					get_viewport().set_input_as_handled()
				KEY_UP, KEY_DOWN:
					_recall_sent(-1 if event.keycode == KEY_UP else 1)
					get_viewport().set_input_as_handled()
				KEY_PAGEUP, KEY_PAGEDOWN:
					_scroll.scroll_vertical += int(_scroll.size.y * 0.8) * (-1 if event.keycode == KEY_PAGEUP else 1)
					get_viewport().set_input_as_handled()
		if not event is InputEventJoypadButton:
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		var who := -100000
		var typed := ""
		if Bindings.get_binds(InputHub.KB_A, "chat").has(k):
			who = InputHub.KB_A
		elif Bindings.get_binds(InputHub.KB_B, "chat").has(k):
			who = InputHub.KB_B
		elif (k == KEY_ENTER or k == KEY_KP_ENTER) and Net.is_online() and InputHub.in_play:
			who = InputHub.KB_A  # (online, Enter chats; Esc still pauses)
		elif k == KEY_SLASH and not _keyboard_two_playing():
			who = InputHub.KB_A
			typed = "/"
		if who != -100000 and can_open(who):
			open(who, typed)
			get_viewport().set_input_as_handled()  # (the key that opened it isn't typed into it)
	elif event is InputEventJoypadButton and event.pressed:
		var d := int(event.device)
		var b := Bindings.from_event(d, event)
		if b >= 0 and Bindings.get_binds(d, "chat").has(b) and can_open(d):
			open(d)


func _keyboard_two_playing() -> bool:  # (its Grab is "/")
	for e in Net.lobby:
		if int(e.device) == InputHub.KB_B and int(e.peer) == Net.my_peer():
			return true
	return false


func _recall_sent(dir: int) -> void:
	if _sent.is_empty():
		return
	_recall = clampi((_sent.size() if _recall < 0 else _recall) + dir, 0, _sent.size())
	_edit.text = _sent[_recall] if _recall < _sent.size() else ""
	_edit.caret_column = _edit.text.length()


# --- sending ------------------------------------------------------------------------------------------------

func _submit(text: String, device := NOBODY) -> void:
	text = Net.chat_clean(text)
	if device == NOBODY:
		device = _device
		close()
	if text == "":
		return
	if _sent.is_empty() or _sent[-1] != text:
		_sent.append(text)
		if _sent.size() > 20:
			_sent.remove_at(0)
	say(text, device)


## Sends a line (or runs a command) as whoever opened the chat.
func say(text: String, device := NOBODY) -> void:
	text = Net.chat_clean(text)
	if text == "":
		return
	if text.begins_with("/"):
		_command(text, device)
		return
	_send(text, "say", device)


func _send(text: String, kind: String, device := NOBODY) -> void:
	if not Net.chat_room(-1):
		system("You're sending messages too quickly.", NOTE)
		return
	Net.chat_send(_sender(_device if device == NOBODY else device), text, kind)


func _command(text: String, device := NOBODY) -> void:
	var word := text.get_slice(" ", 0).to_lower()
	var rest := text.substr(word.length()).strip_edges()
	match word:
		"/help", "/?":
			system("Commands:", NOTE)
			for c in COMMANDS:
				system("  %s  -  %s" % c, NOTE)
		"/me":
			if rest != "":
				_send(rest, "me", device)
		"/list", "/who", "/players":
			var names: Array[String] = []
			for i in Net.lobby.size():
				if not BotBrain.is_bot(int(Net.lobby[i].device)):
					names.append(_name_of(i))
			system("Playing (%d): %s" % [names.size(), ", ".join(names)], NOTE)
		"/clear":
			for l in _lines:
				l.label.queue_free()
			_lines.clear()
		_:
			system("Unknown command %s. Type /help for the list." % word, NOTE)


## The player this machine's line is from: whoever opened it, or (a keyboard nobody plays with) the first
## keyboard player here, or anyone here.
func _sender(from: int) -> int:
	var mine: Array[int] = []
	for e in Net.lobby:
		if int(e.peer) == Net.my_peer() and not BotBrain.is_bot(int(e.device)):
			mine.append(int(e.device))
	if mine.has(from) or mine.is_empty():
		return from
	for d in mine:
		if Bindings.is_keyboard(d) == Bindings.is_keyboard(from):
			return d
	return mine[0]


func _name_of(i: int) -> String:
	var n := Session.clean_name(str(Net.lobby[i].get("name", "")))
	return n if n != "" else "P%d" % (i + 1)


# --- lines --------------------------------------------------------------------------------------------------

func _heard(who: String, colour: int, text: String, kind: String) -> void:
	var c := Session.look_color(colour) if colour >= 0 else Color.WHITE
	var name_bb := "[color=#%s]%s[/color]" % [c.lightened(0.15).to_html(false), _esc(who)]
	if kind == "me":
		add_line("[color=#%s]* [/color]%s [color=#%s]%s[/color]" % [c.to_html(false), name_bb, c.lightened(0.45).to_html(false), _esc(text)])
	else:
		add_line("<%s> %s" % [name_bb, _esc(text)])


## A secret pet's name was said (Net.pet_code): it's everyone's now.
func _pet_met(v: int, fresh: bool) -> void:
	if not fresh:
		system("%s is already yours: it's in the Inventory's Pets tab." % Followers.NAMES[v], NOTE)
		return
	system("%s joins everyone playing! Bring it along from the Inventory's Pets tab." % Followers.NAMES[v])
	MapMenus.sfx(&"secret")
	var scene := get_tree().current_scene
	var hud: Variant = scene.get(&"hud") if scene != null else null
	if hud is Hud:
		(hud as Hud).flash("Everyone met %s! (a secret pet)" % Followers.NAMES[v], 3.0, Hud.pet_icon(v), Hud.GOOD)


## A line from the game itself (joined, left, a command's answer).
func system(text: String, colour := SYSTEM) -> void:
	add_line("[color=#%s]%s[/color]" % [colour.to_html(false), _esc(text)])


func add_line(bb: String) -> void:
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("normal_font", Hud.toast_font())
	l.add_theme_font_size_override("normal_font_size", FONT)
	l.add_theme_color_override("default_color", Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_stylebox_override("normal", UiKit.box(Color(0, 0, 0, 0.45), Color.TRANSPARENT, 0, 0, 4))
	l.text = bb
	_log.add_child(l)
	_lines.append({label = l, at = Time.get_ticks_msec(), plain = l.get_parsed_text()})
	while _lines.size() > HISTORY:
		(_lines.pop_front().label as Node).queue_free()
	_dirty_scroll = true


## The lines as plain text, oldest first (tests).
func lines_text() -> Array[String]:
	var out: Array[String] = []
	for l in _lines:
		out.append(str(l.plain))
	return out


static func _esc(s: String) -> String:
	return s.replace("[", "[lb]")


## Online: who joined and who left, from the roster.
func _roster_changed() -> void:
	var now := {}
	for i in Net.lobby.size():
		var e: Dictionary = Net.lobby[i]
		if not BotBrain.is_bot(int(e.device)):
			now["%d:%d" % [int(e.peer), int(e.device)]] = _name_of(i)
	var mode := int(Net.mode)
	if mode != _seen_mode or not Net.is_online():
		_seen_mode = mode  # (the room just opened, or this machine just joined: who's there already isn't news)
		_seen = now
		return
	for k: String in now:
		if not _seen.has(k):
			system("%s joined the game" % now[k])
	for k: String in _seen:
		if not now.has(k):
			system("%s left the game" % _seen[k])
	_seen = now


## The rest of the UI in the lower half of the screen: the HUD's own pieces (and what it draws through its cache)
## and the key hints, each a rect on the screen.
func _ui_rects(hud: Hud, view: Vector2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var tops: Array[Node] = []
	if hud != null:
		tops.append_array(hud._root.get_children())
		tops.append_array(hud._cache.holder.get_children())
	for n in tops.duplicate():
		tops.append_array(n.get_children())
	tops.append_array(get_tree().get_nodes_in_group(&"pad_hints"))
	for n in tops:
		var c := n as Control
		if c == null or not c.is_visible_in_tree() or c.modulate.a < 0.1:
			continue
		var r := c.get_global_rect()
		if r.size.x > 4.0 and r.size.y > 4.0 and r.size.x < view.x * 0.6 and r.size.y < view.y * 0.5 and r.end.y > view.y * 0.5:
			out.append(r)
	return out


# --- every frame --------------------------------------------------------------------------------------------

func _process(dt: float) -> void:
	if not _pads.is_empty():
		_step_keys(dt)
	if _lines.is_empty() and not _open:
		return
	var view := _root.size
	var bottom := view.y - MARGIN
	var hud: Hud = null
	var scene := get_tree().current_scene
	if scene != null and scene.get("hud") is Hud:
		hud = scene.get("hud")
		bottom -= hud.bottom_inset()
	var left := MARGIN + Session.safe_insets().x
	var w := clampf(view.x * 0.45, minf(420.0, view.x - MARGIN * 2.0), 900.0)
	var now := Time.get_ticks_msec()
	for l in _lines:
		var label: RichTextLabel = l.label
		var age := (now - int(l.at)) / 1000.0
		var a := 1.0 if is_open() else clampf((SHOW_SEC + FADE_SEC - age) / FADE_SEC, 0.0, 1.0)
		label.visible = a > 0.0
		label.modulate.a = a
	var content := _log.get_combined_minimum_size().y
	var edit_h := _edit.get_combined_minimum_size().y + 4.0 if _open else 0.0
	# Out of the way of the rest of the UI down there (key hints, a place's name, tooltips): narrower to stay left of
	# what's further right, higher to sit over what's in the corner.
	var avoid := _ui_rects(hud, view)
	for k: Control in _pads.values():
		avoid.append(k.get_global_rect())
	var h := 0.0
	for pass_i in 3:
		h = minf(content, maxf(bottom * (0.45 if _open else 0.35), FONT * 3.0)) + edit_h
		var me := Rect2(left, bottom - h, w, h)
		for r: Rect2 in avoid:
			if not me.intersects(r):
				continue
			if r.position.x > left + 320.0:
				w = r.position.x - left - 12.0
			else:
				bottom = r.position.y - 6.0
			me = Rect2(left, bottom - h, w, h)
	_scroll.custom_minimum_size = Vector2(w, h - edit_h)
	_edit.custom_minimum_size.x = w
	_box.size = Vector2(w, 0)
	_box.reset_size()
	_box.position = Vector2(left, bottom - _box.size.y)
	if _dirty_scroll:
		_dirty_scroll = false
		_scroll.set_deferred("scroll_vertical", 1 << 30)
	if not _open and _edit.has_focus():
		_edit.release_focus()
	elif _open and not _edit.has_focus() and Engine.get_process_frames() > _opened_frame + 2:
		close()  # (a click or tap somewhere else)
