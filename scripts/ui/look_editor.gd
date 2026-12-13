class_name LookEditor extends PanelContainer

## The lobby's look editor, for one player: their look on a live preview (big,
## and at the size it plays), the presets and the looks saved on this machine
## (user://looks.cfg) to pick from, or their own: a colour wheel plus how
## metallic, how rough (a sharp sheen or a soft one) and how much it glows,
## named and saved. Closing puts the look on the player (Net.lobby_look: the
## host gives custom looks their own colour index, so everyone online sees it).
##   Up / Down ........ a row         Left / Right ... change it (Looks: browse)
##   Jump ............. Save / Delete / Done / Random (on Looks: use it and close)
## Random rolls a whole new look: a colour nobody has, and a hat, costume, trail and a few pets (a player's own
## things; a bot gets anything - it's how you dress a lobby full of bots fast).
##   Back / Look / Pause  close, keeping the look
## The mouse works everything directly; the keyboard types the name.

signal closed
signal name_requested  # the Name button: close (keeping the look) and type a name instead

const SAVE_PATH := "user://looks.cfg"
const MAX_SAVED := 30
enum Row { LOOKS, HUE, SAT, VAL, METAL, ROUGH, GLOW, SAVE, DELETE, PNAME, DONE, RANDOM }
const SLIDER_ROWS: Array[Row] = [Row.HUE, Row.SAT, Row.VAL, Row.METAL, Row.ROUGH, Row.GLOW]
const LABELS := {Row.LOOKS: "Looks", Row.HUE: "Hue", Row.SAT: "Saturation", Row.VAL: "Brightness",
	Row.METAL: "Metallic", Row.ROUGH: "Roughness", Row.GLOW: "Glow", Row.SAVE: "Save", Row.DELETE: "Delete",
	Row.PNAME: "Name", Row.DONE: "Done", Row.RANDOM: "Random"}
const RANDOM_PETS := 3    # Random brings along 1 to this many pets (a lobby of 24 bots: not 12 each)
const STEP := 0.05        # a slider step from a pad / keys (hue: STEP / 2)
const REPEAT_WAIT := 0.3  # holding left / right: first repeat after this...
const REPEAT_EVERY := 0.05  # ...then one step this often
const FIGURE := Rect2(26, 28, 76, 90)  # the part of a 128 px frame the figure fills (game pixels)
const SWATCH_COLS := 11

var device := 0     # whose look this is
var driver := 0     # who's working the editor (a bot's look is edited by a player)
var lobby_index := 0
var look: Dictionary
var sel: Row = Row.HUE
var _in_grid := false             # the cursor's among the swatches (sel is Looks)
var _cursor := 0                  # ...and this is the swatch it's on
var _button_sel: Row = Row.SAVE   # the button the last visit to the row of buttons ended on
var _preset := -1   # the preset picked (and not changed since); -1: their own look
var _pick := -1     # the swatch picked on the Looks row: presets, then the saved looks
var _saved: Array[Dictionary] = []
var _axis_x := 0
var _axis_y := 0
var _hold := 0.0
var _anim_t := 0.0
var _wants_name := false  # closing for the Name button
var _syncing := false  # setting the controls from the look (no change events back)

var _title: Label
var _preview: TextureRect
var _small: TextureRect
var _mat: ShaderMaterial
var _wheel: ColorPicker
var _name: LineEdit
var _labels: Dictionary = {}   # Row -> Label
var _sliders: Dictionary = {}  # Row -> HSlider
var _buttons: Dictionary = {}  # Row -> Button
var _swatches: VBoxContainer
var _swatch_boxes: Array[PanelContainer] = []


func _init(p_lobby_index: int, p_device: int) -> void:
	lobby_index = p_lobby_index
	device = p_device
	driver = p_device
	name = "LookEditor"
	var e: Dictionary = Net.lobby[lobby_index]
	if e.has("look") and not (e.look as Dictionary).is_empty():
		look = Session.clean_look(e.look)
	else:
		_preset = int(e.color)
		_pick = _preset
		look = Session.look(_preset).duplicate()
	_saved = saved()
	_build()
	_show_look()


## The looks saved on this machine.
static func saved() -> Array[Dictionary]:
	var cfg := ConfigFile.new()
	var out: Array[Dictionary] = []
	if cfg.load(SAVE_PATH) == OK:
		for l: Variant in cfg.get_value("looks", "saved", []):
			if l is Dictionary:
				out.append(Session.clean_look(l))
	return out


static func _store(list: Array[Dictionary]) -> void:
	if not Session.persist:
		return  # (tests)
	var cfg := ConfigFile.new()
	cfg.set_value("looks", "saved", list)
	cfg.save(SAVE_PATH)


# --- building --------------------------------------------------------------------

func _build() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.05, 0.12)  # (opaque: with HDR 2D even 3% lets bright text through)
	style.set_corner_radius_all(18)
	style.set_border_width_all(4)
	style.border_color = Color(0.3, 0.35, 0.55)
	style.set_content_margin_all(24)
	var f := UiSkin.frame("purple", 26.0)
	add_theme_stylebox_override("panel", f if f != null else style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	add_child(col)
	_title = UiKit.text(44)
	col.add_child(_title)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	col.add_child(top)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	top.add_child(left)
	_mat = SpriteLibrary.look_material(look)
	_preview = _figure(FIGURE.size * 3.0)
	left.add_child(_preview)
	var small_row := HBoxContainer.new()
	small_row.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(small_row)
	var in_game := UiKit.text(20, UiKit.HINT_COLOR)
	in_game.text = "In play:"
	small_row.add_child(in_game)
	_small = _figure(FIGURE.size)  # (one game pixel per pixel, as in a level)
	small_row.add_child(_small)
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.max_length = 16
	_name.add_theme_font_size_override("font_size", 24)
	_name.text_changed.connect(func(t: String) -> void: look.name = t)
	left.add_child(_name)

	_wheel = ColorPicker.new()
	_wheel.picker_shape = ColorPicker.SHAPE_VHS_CIRCLE
	_wheel.edit_alpha = false
	_wheel.sampler_visible = false
	_wheel.color_modes_visible = false
	_wheel.sliders_visible = false
	_wheel.presets_visible = false
	_wheel.can_add_swatches = false
	_wheel.custom_minimum_size = Vector2(300, 0)
	_wheel.color_changed.connect(_on_wheel)
	top.add_child(_wheel)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	top.add_child(rows)
	for r: Row in SLIDER_ROWS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var l := _row_label(r)
		line.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 2.0 if r == Row.GLOW else 1.0
		sl.step = 0.01
		sl.custom_minimum_size = Vector2(300, 36)
		sl.focus_mode = Control.FOCUS_NONE
		sl.value_changed.connect(func(v: float) -> void: _on_slider(r, v))
		line.add_child(sl)
		_sliders[r] = sl
		rows.add_child(line)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	rows.add_child(buttons)
	for r: Row in [Row.SAVE, Row.DELETE, Row.PNAME, Row.DONE, Row.RANDOM]:
		var b := UiKit.button(LABELS[r], func() -> void: _press(r), 26)
		b.custom_minimum_size = Vector2(120, maxf(48.0, b.custom_minimum_size.y))
		buttons.add_child(b)
		_buttons[r] = b

	col.add_child(_row_label(Row.LOOKS))
	_swatches = VBoxContainer.new()
	_swatches.add_theme_constant_override("separation", 6)
	col.add_child(_swatches)
	_build_swatches()
	var help := UiKit.text(20, UiKit.HINT_COLOR)
	help.text = ("Up/Down: row   Left/Right: change   A: press   B: done        Touch: drag the wheel and sliders" if Session.phone_web()
		else "Up/Down: row   Left/Right: change   Jump: press   Back: done        Mouse: drag the wheel and sliders")
	col.add_child(help)


func _figure(size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.material = _mat
	t.texture = SpriteLibrary.crop("idle", 0, FIGURE)
	return t


func _row_label(r: Row) -> Label:
	var l := UiKit.text(26)
	l.custom_minimum_size = Vector2(190, 0)
	_labels[r] = l
	return l


func _looks_count() -> int:
	return Session.COLORS.size() + _saved.size()


## Presets (two rows) then the saved looks: head-and-shoulders crops in each look's material.
func _build_swatches() -> void:
	for c in _swatches.get_children():
		c.queue_free()
	_swatch_boxes.clear()
	var grid: GridContainer
	for k in _looks_count():
		if k == 0 or k == Session.COLORS.size():
			if k > 0:
				var l := UiKit.text(20, UiKit.HINT_COLOR)
				l.text = "Saved on this machine"
				_swatches.add_child(l)
			grid = GridContainer.new()
			grid.columns = SWATCH_COLS
			grid.add_theme_constant_override("h_separation", 6)
			grid.add_theme_constant_override("v_separation", 6)
			_swatches.add_child(grid)
		var box := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0.12, 0.13, 0.22)
		st.set_corner_radius_all(8)
		st.set_border_width_all(3)
		st.set_content_margin_all(2)
		box.add_theme_stylebox_override("panel", st)
		box.tooltip_text = _swatch_look(k).name
		var t := TextureRect.new()
		t.custom_minimum_size = Vector2(52, 52)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture = SpriteLibrary.crop("idle", 0, SpriteLibrary.PORTRAIT)
		if k < Session.COLORS.size():
			t.material = SpriteLibrary.material_for(k)
		else:
			t.material = SpriteLibrary.look_material(_swatch_look(k))
		box.add_child(t)
		box.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				sel = Row.LOOKS
				_in_grid = false
				_choose(k))
		grid.add_child(box)
		_swatch_boxes.append(box)
	_mark()


func _swatch_look(k: int) -> Dictionary:
	return Session.look(k) if k < Session.COLORS.size() else _saved[k - Session.COLORS.size()]


## A preset someone else in the lobby has (Net won't hand it out twice).
func _taken(k: int) -> bool:
	if k >= Session.COLORS.size():
		return false
	for i in Net.lobby.size():
		if i != lobby_index and int(Net.lobby[i].color) == k:
			return true
	return false


# --- the look ---------------------------------------------------------------------

func _show_look() -> void:
	_syncing = true
	var c: Color = look.color
	_wheel.color = c
	_sliders[Row.HUE].value = c.h
	_sliders[Row.SAT].value = c.s
	_sliders[Row.VAL].value = c.v
	_sliders[Row.METAL].value = float(look.metallic)
	_sliders[Row.ROUGH].value = float(look.roughness)
	_sliders[Row.GLOW].value = float(look.emissive)
	_name.text = "" if _preset >= 0 else str(look.name)
	_syncing = false
	SpriteLibrary.apply_look(_mat, look)
	_title.text = "P%d  -  %s" % [lobby_index + 1, look.name if _preset >= 0 or str(look.name) != "" else "Your look"]
	_title.add_theme_color_override("font_color", c.lightened(0.25))
	_mark()


func _changed() -> void:
	if _preset >= 0:
		_preset = -1
		look.name = ""
	_pick = -1
	SpriteLibrary.apply_look(_mat, look)
	_title.text = "P%d  -  %s" % [lobby_index + 1, look.name if str(look.name) != "" else "Your look"]
	_title.add_theme_color_override("font_color", (look.color as Color).lightened(0.25))
	_mark()


func _on_wheel(c: Color) -> void:
	if _syncing:
		return
	look.color = Color(c, 1.0)
	_syncing = true
	_sliders[Row.HUE].value = c.h
	_sliders[Row.SAT].value = c.s
	_sliders[Row.VAL].value = c.v
	_syncing = false
	_changed()


func _on_slider(r: Row, v: float) -> void:
	if _syncing:
		return
	var c: Color = look.color
	match r:
		Row.HUE, Row.SAT, Row.VAL:
			c = Color.from_hsv(_sliders[Row.HUE].value, _sliders[Row.SAT].value, _sliders[Row.VAL].value)
			look.color = c
			_syncing = true
			_wheel.color = c
			_syncing = false
		Row.METAL:
			look.metallic = v
		Row.ROUGH:
			look.roughness = v
		Row.GLOW:
			look.emissive = v
	_changed()


## Picks swatch `k` (a preset or a saved look) into the editor.
func _choose(k: int) -> void:
	_pick = clampi(k, 0, _looks_count() - 1)
	look = _swatch_look(_pick).duplicate()
	_preset = _pick if _pick < Session.COLORS.size() else -1
	Sfx.play(&"ui_move")
	_show_look()


## Highlights the selected row and the picked swatch; Delete only for a saved look.
func _mark() -> void:
	for r: Row in _labels:
		var on := r == sel
		_labels[r].text = ("> " if on else "  ") + LABELS[r]
		_labels[r].add_theme_color_override("font_color", Color.GOLD if on else Color.WHITE)
	for r: Row in _buttons:
		var b: Button = _buttons[r]
		b.modulate = Color(1.3, 1.2, 0.6) if r == sel else Color.WHITE
	_buttons[Row.DELETE].disabled = _pick < Session.COLORS.size()
	for k in _swatch_boxes.size():
		var st := _swatch_boxes[k].get_theme_stylebox("panel") as StyleBoxFlat
		st.border_color = Color(0.45, 0.95, 1.0) if _in_grid and k == _cursor else (Color.GOLD if k == _pick else Color(0.25, 0.27, 0.4))
		_swatch_boxes[k].modulate = Color(1, 1, 1, 0.35) if _taken(k) else Color.WHITE


# --- input ------------------------------------------------------------------------

## One frame of the editing player's input; true when the editor closes.
func nav(f: InputFrame, delta: float) -> bool:
	if get_viewport().gui_get_focus_owner() is LineEdit and driver < 0:
		return false  # typing the name (or a hex colour)
	var dy := signi(roundi(f.move_y))
	if dy != 0 and dy != _axis_y:
		if _in_grid:
			_grid_step(0, dy)
		elif sel == Row.LOOKS and dy > 0:
			_enter_grid()
		else:
			sel = _row_after(dy)
		Sfx.play(&"ui_move")
		_mark()
	_axis_y = dy
	var dx := signi(roundi(f.move_x))
	var step := dx != 0 and dx != _axis_x
	if dx != 0 and dx == _axis_x:
		_hold += delta
		if _hold >= REPEAT_WAIT:
			_hold -= REPEAT_EVERY
			step = sel != Row.LOOKS or _hold < REPEAT_WAIT  # (the Looks row steps once per press)
	else:
		_hold = 0.0
	_axis_x = dx
	if step:
		_nudge(dx)
	if f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE) or f.just(InputFrame.CROUCH):
		return _close()
	if f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB):
		if _in_grid:
			_choose(_cursor)  # (the one under the cursor goes on; Back is done)
			return false
		if sel == Row.LOOKS:
			return _close()
		return _press(sel)
	return false


## The stops Up / Down visit, top to bottom as they're drawn: the sliders, then the
## row of buttons (one stop; Left / Right pick which), then the looks.
const STOPS: Array[Row] = [Row.HUE, Row.SAT, Row.VAL, Row.METAL, Row.ROUGH, Row.GLOW, Row.SAVE, Row.LOOKS]
const BUTTON_ROWS: Array[Row] = [Row.SAVE, Row.DELETE, Row.PNAME, Row.DONE, Row.RANDOM]


func _row_after(dir: int) -> Row:
	var here: Row = Row.SAVE if sel in BUTTON_ROWS else sel
	var to: Row = STOPS[wrapi(STOPS.find(here) + dir, 0, STOPS.size())]
	if sel in BUTTON_ROWS:
		_button_sel = sel  # (coming back to the buttons lands where you left)
	return _button_sel if to == Row.SAVE else to


## Down from the Looks heading goes into the swatches themselves: a cursor on the one
## picked, moved with the stick (Left / Right along a row, Up / Down between rows),
## and Jump puts the one under it on. Off the top or bottom it leaves again.
func _enter_grid() -> void:
	_in_grid = true
	_cursor = clampi(_pick, 0, _looks_count() - 1)


func _grid_rows() -> Array[Vector2i]:  # (first, last) of each row of swatches
	var rows: Array[Vector2i] = []
	var presets := Session.COLORS.size()
	for start in range(0, presets, SWATCH_COLS):
		rows.append(Vector2i(start, mini(start + SWATCH_COLS, presets) - 1))
	for start in range(presets, _looks_count(), SWATCH_COLS):
		rows.append(Vector2i(start, mini(start + SWATCH_COLS, _looks_count()) - 1))
	return rows


func _grid_step(dx: int, dy: int) -> void:
	var rows := _grid_rows()
	var at := 0
	for r in rows.size():
		if _cursor >= rows[r].x and _cursor <= rows[r].y:
			at = r
	if dx != 0:
		var row := rows[at]
		_cursor = row.x + posmod(_cursor - row.x + dx, row.y - row.x + 1)
	elif at + dy < 0:  # off the top: back to the Looks heading
		_in_grid = false
		sel = Row.LOOKS
	elif at + dy >= rows.size():  # off the bottom: round to the top
		_in_grid = false
		sel = Row.HUE
	else:
		var to := rows[at + dy]
		_cursor = mini(to.x + (_cursor - rows[at].x), to.y)  # (the same column, or the end of a short row)
	_mark()


func _nudge(dir: int) -> void:
	if _in_grid:
		_grid_step(dir, 0)
	elif sel == Row.LOOKS:
		_choose(wrapi((_pick if _pick >= 0 else 0) + dir, 0, _looks_count()))
	elif _sliders.has(sel):
		var sl: HSlider = _sliders[sel]
		if sel == Row.HUE:
			sl.value = fposmod(sl.value + dir * STEP * 0.5, 1.0)
		else:
			sl.value = clampf(sl.value + dir * STEP, sl.min_value, sl.max_value)
	elif sel in BUTTON_ROWS:
		sel = clampi(sel + dir, Row.SAVE, Row.RANDOM) as Row
		_button_sel = sel
		Sfx.play(&"ui_move")
		_mark()


func _press(r: Row) -> bool:
	match r:
		Row.SAVE:
			_save()
		Row.DELETE:
			_delete()
		Row.PNAME:
			_wants_name = true
			return _close()
		Row.DONE:
			return _close()
		Row.RANDOM:
			roll_look()
	return false


## A whole new look at random: a preset colour nobody else in the lobby has, and a costume, a trail and 1 to
## RANDOM_PETS pets (a player picks from their own things; a bot from everything, given to it). The outfit goes on
## at once (the card shows it); the colour, as any pick here, when the editor closes.
func roll_look() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var free: Array[int] = []
	for k in Session.COLORS.size():
		if not _taken(k) and k != _preset:
			free.append(k)
	if not free.is_empty():
		_pick = free[rng.randi_range(0, free.size() - 1)]
		look = Session.look(_pick).duplicate()
		_preset = _pick
	var bot := BotBrain.is_bot(device)
	var costumes: Array = [""]
	var trails: Array = [""]
	var pets: Array = []
	if bot:
		costumes.append_array(Costumes.ids())
		trails.append_array(Trail.KINDS.keys())  # (the same kinds as the shop's MapMenus.TRAILS)
		for v in Followers.VARIANTS:  # (every sprout kind)
			pets.append(v)
	else:
		costumes.append_array(Session.owned_of(lobby_index).get("costumes", []))
		trails.append_array(Session.owned_of(lobby_index).get("trails", []))
		pets.append_array(Session.pets_of(lobby_index))
	var on: Array = []
	if not pets.is_empty():
		var want := rng.randi_range(1, mini(RANDOM_PETS, pets.size()))
		while on.size() < want:
			on.append(pets.pop_at(rng.randi_range(0, pets.size() - 1)))
	var hats: Array = [-1]  # (no hat is a roll too)
	if bot:
		for h in Hats.count():
			hats.append(h)
	else:
		hats.append_array(Session.hats_for(lobby_index))
	var outfit := {costume = str(costumes[rng.randi_range(0, costumes.size() - 1)]),
		trail = str(trails[rng.randi_range(0, trails.size() - 1)]), pets = on, hat = int(hats[rng.randi_range(0, hats.size() - 1)])}
	Session.grant_worn(lobby_index, outfit)  # (a player's own things already: nothing new; a bot's: now its own)
	Session.put_on(lobby_index, outfit)
	Net.lobby_input(device, Net.HAT, int(outfit.hat))
	if on.is_empty():
		Session.parade.erase(lobby_index)
	Sfx.play(&"ui_confirm")
	_show_look()


func _save() -> void:
	var n := _name.text.strip_edges()
	if n == "":
		n = str(look.name) if _preset < 0 and str(look.name) != "" else "Look %d" % (_saved.size() + 1)
	look.name = n
	var keep := Session.clean_look(look)
	keep.wear = Session.wear_of_entry(lobby_index, Net.lobby[lobby_index])  # (their name and cosmetics go with it)
	var at := -1
	for k in _saved.size():
		if _saved[k].name == n:
			at = k
	if at >= 0:
		_saved[at] = keep
	elif _saved.size() < MAX_SAVED:
		_saved.append(keep)
		at = _saved.size() - 1
	else:
		Sfx.play(&"ui_back")
		return
	_store(_saved)
	_preset = -1
	_build_swatches()
	_pick = Session.COLORS.size() + at
	Sfx.play(&"ui_confirm")
	_show_look()


func _delete() -> void:
	var k := _pick - Session.COLORS.size()
	if k < 0 or k >= _saved.size():
		return
	_saved.remove_at(k)
	_store(_saved)
	_pick = -1
	_build_swatches()
	Sfx.play(&"ui_back")
	_mark()


## Puts the look on the player and closes.
func _close() -> bool:
	if _preset >= 0:
		Net.lobby_look(device, {preset = _preset})
	else:
		if str(look.name).strip_edges() == "":
			look.name = "Custom"
		Net.lobby_look(device, look)
		var wear: Dictionary = look.get("wear", {}) if look.get("wear") is Dictionary else {}
		if _pick >= Session.COLORS.size() and not wear.is_empty():  # a saved player: their name and everything they had on
			Session.grant_worn(lobby_index, wear)
			var hat := int(wear.get("hat", -1))
			if hat < 0 or Session.hats_for(lobby_index).has(hat):
				Net.lobby_input(device, Net.HAT, hat)
			if str(wear.get("name", "")) != "":
				Net.lobby_name(device, str(wear.name))
			Session.put_on(lobby_index, wear)
	Sfx.play(&"ui_confirm")
	if _wants_name:
		name_requested.emit()
	else:
		closed.emit()
	return true


func _process(delta: float) -> void:
	_anim_t += delta
	SpriteLibrary.crop("walk", int(_anim_t * 12.0) % 12, FIGURE, _preview.texture as AtlasTexture)
	SpriteLibrary.crop("idle", int(_anim_t * 7.0) % 8, FIGURE, _small.texture as AtlasTexture)
