class_name NameEditor extends PanelContainer

## The lobby's name entry, for one player: the name shown on their nametag in
## levels and on the world map (Session.tag_of), instead of "P1". A keyboard (or
## the mouse) types into the box; a pad types on the on-screen keys below it.
##   Stick / D-pad .... move over the keys     Jump ...... type the key
##   Back ............. delete a letter        Pause ..... done
## Done (or Enter) puts the name on the player (Net.lobby_name) and remembers it
## for that controller (Session.saved_name). An empty name goes back to "P1".

signal closed

const KEYS := [
	["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"],
	["K", "L", "M", "N", "O", "P", "Q", "R", "S", "T"],
	["U", "V", "W", "X", "Y", "Z", "0", "1", "2", "3"],
	["4", "5", "6", "7", "8", "9", "-", "!", "?", "."],
	["abc", "Space", "Del", "Clear", "Done"],
]
## For the chat (Chat): the same keys, with what a sentence needs.
const CHAT_KEYS := [
	["A", "B", "C", "D", "E", "F", "G", "H", "I", "J"],
	["K", "L", "M", "N", "O", "P", "Q", "R", "S", "T"],
	["U", "V", "W", "X", "Y", "Z", ",", ".", "!", "?"],
	["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"],
	["'", "\"", "-", ":", ";", "(", ")", "/", "&", "+"],
	["abc", "Space", "Del", "Clear", "Send"],
]
const WIDE := {"abc": 2, "Space": 2, "Del": 2, "Clear": 2, "Done": 2, "Send": 2}
const REPEAT_WAIT := 0.3
const REPEAT_EVERY := 0.08

var device := 0
var lobby_index := 0
var field: Dictionary = {}   # typing into something else: {title, text, max, done: Callable(text)}, and for a search (InventorySearch)
                             # changed: Callable(text), up: Callable (past the top row of keys), no_keys, help
var chat := false            # ...the chat: its keys, Back with nothing typed closes it, and it never takes the keyboard
var _layout: Array = KEYS
var _box: LineEdit
var _keys: Array = []        # rows of Buttons, as KEYS
var _row := 0
var _col := 0
var _lower := false
var _axis := Vector2i.ZERO
var _hold := 0.0


func _init(p_lobby_index: int, p_device: int, p_field := {}) -> void:
	lobby_index = p_lobby_index
	device = p_device
	field = p_field
	chat = bool(field.get("chat", false))
	_layout = CHAT_KEYS if chat else KEYS
	_lower = chat
	name = "NameEditor"
	_build()
	if field.is_empty():
		_box.text = str(Net.lobby[lobby_index].get("name", "")) if lobby_index < Net.lobby.size() else ""
	else:
		_box.text = str(field.get("text", ""))
	_mark()


func _ready() -> void:
	if device < 0:
		_box.grab_focus.call_deferred()  # a keyboard just types
		_box.caret_column = _box.text.length()


## In the middle of the screen, as big as fits it (the chat's and a search's are put where they go by those).
func centre() -> void:
	if not is_inside_tree():
		return
	size = Vector2.ZERO
	var need := get_combined_minimum_size()
	size = need
	var area := DisplayLayout.safe_area(self)
	var k := minf(1.0, minf(area.size.x / maxf(need.x, 1.0), area.size.y / maxf(need.y, 1.0)))
	scale = Vector2(k, k)
	position = (area.get_center() - need * k * 0.5).round()


func _build() -> void:
	var f := UiSkin.frame("purple", 26.0)
	if f != null:
		add_theme_stylebox_override("panel", f)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	var title := UiKit.text(40, Session.look_color(int(Net.lobby[lobby_index].color)).lightened(0.25)
		if lobby_index < Net.lobby.size() else Color.WHITE)
	title.text = str(field.title) if field.has("title") else "P%d  -  your name" % (lobby_index + 1)
	col.add_child(title)
	_box = LineEdit.new()
	_box.max_length = int(field.get("max", Session.NAME_MAX))
	_box.placeholder_text = "" if field.has("title") else "P%d" % (lobby_index + 1)
	_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_theme_font_override("font", Hud.toast_font())  # (the game's own letters, as on everything round it)
	_box.add_theme_font_size_override("font_size", 36)
	_box.custom_minimum_size = Vector2(560, 64)
	if chat:
		_box.focus_mode = Control.FOCUS_NONE  # (a player on the keyboard plays on)
		_box.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_box.remove_theme_font_override("font")
		_box.add_theme_font_size_override("font_size", 28)
	_box.text_submitted.connect(func(_t: String) -> void: _done())
	_box.text_changed.connect(func(_t: String) -> void: _changed())
	col.add_child(_box)
	for r in (0 if field.has("no_keys") else _layout.size()):
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 6)
		col.add_child(line)
		var row: Array = []
		for c in _layout[r].size():
			var key: String = _layout[r][c]
			var b := UiKit.button(key, Callable(), 26)
			b.custom_minimum_size = Vector2(52 * int(WIDE.get(key, 1)) + 6 * (int(WIDE.get(key, 1)) - 1), 52)
			b.pressed.connect(func() -> void:
				_row = r
				_col = c
				_type(key))
			line.add_child(b)
			row.append(b)
		_keys.append(row)
	var help := UiKit.text(20, UiKit.HINT_COLOR)
	help.text = "Jump: type   Back: delete (nothing typed: close)   Spin: space   Pause: send" if chat else "On a keyboard just type, then Enter." if device < 0 \
			else "Tap the keys, then Done." if TouchPad.active() else "Stick: pick a key   Jump: type   Back: delete   Pause: done"
	if field.has("help"):
		help.text = str(field.help)
	if chat or not (field.has("no_keys") or field.has("help")):  # (two lines: no wider than the keys, so they're as big as they can be in a small part of the screen)
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help.custom_minimum_size = Vector2(560, 56)
	col.add_child(help)


func _mark() -> void:
	for r in _keys.size():
		for c in (_keys[r] as Array).size():
			var b: Button = _keys[r][c]
			var key: String = _layout[r][c]
			if key.length() == 1 and key.to_upper() != key.to_lower():
				b.text = key.to_lower() if _lower else key
			elif key == "abc":
				b.text = "ABC" if _lower else "abc"
			b.modulate = Color(1.3, 1.2, 0.6) if r == _row and c == _col else Color.WHITE


func _type(key: String) -> bool:
	match key:
		"abc":
			_lower = not _lower
		"Space":
			_add(" ")
		"Del":
			_box.text = _box.text.left(-1)
		"Clear":
			_box.text = ""
		"Done", "Send":
			return _done()
		_:
			_add(key.to_lower() if _lower else key)
	_box.caret_column = _box.text.length()
	Sfx.play(&"ui_move")
	_mark()
	_changed()
	return false


func _changed() -> void:
	if field.has("changed"):
		(field.changed as Callable).call(_box.text)


## No key marked while the cursor's off them (up in a search's results).
func unmark() -> void:
	for row: Array in _keys:
		for b: Button in row:
			b.modulate = Color.WHITE


func _add(s: String) -> void:
	if _box.text.length() < _box.max_length:
		_box.text += s


## One frame of the player's input; true when the editor closes.
func nav(fr: InputFrame, delta: float) -> bool:
	if device < 0 and _box.has_focus():
		return false  # typing (Enter is Done)
	var d := Vector2i(signi(roundi(fr.move_x)), signi(roundi(fr.move_y)))
	var step := d != Vector2i.ZERO and d != _axis
	if d != Vector2i.ZERO and d == _axis:
		_hold += delta
		if _hold >= REPEAT_WAIT:
			_hold -= REPEAT_EVERY
			step = true
	else:
		_hold = 0.0
	_axis = d
	if step:
		_move(d)
	if fr.just(InputFrame.PAUSE):
		return _done()
	if fr.just(InputFrame.BACK):
		if (chat or field.has("changed")) and _box.text == "":
			Sfx.play(&"ui_back")
			closed.emit()
			return true
		_box.text = _box.text.left(-1)
		_box.caret_column = _box.text.length()
		Sfx.play(&"ui_back")
		_changed()
	if chat and fr.just(InputFrame.SPIN):
		return _type("Space")
	if fr.just(InputFrame.JUMP):
		return _type(_layout[_row][_col])
	return false


func _move(d: Vector2i) -> void:
	if d.y < 0 and _row == 0 and field.has("up") and (field.up as Callable).call():
		unmark()
		return
	if d.y != 0:
		# Keep roughly the same spot across rows of different widths.
		var frac := (float(_col) + 0.5) / float((_layout[_row] as Array).size())
		_row = wrapi(_row + d.y, 0, _layout.size())
		_col = clampi(int(frac * (_layout[_row] as Array).size()), 0, (_layout[_row] as Array).size() - 1)
	if d.x != 0:
		_col = wrapi(_col + d.x, 0, (_layout[_row] as Array).size())
	Sfx.play(&"ui_move")
	_mark()


func _done() -> bool:
	if field.has("done"):
		(field.done as Callable).call(_box.text.strip_edges())
	else:
		var n := Session.clean_name(_box.text)
		Net.lobby_name(device, n)
		Session.save_name(device, n)
	Sfx.play(&"ui_confirm")
	closed.emit()
	return true
