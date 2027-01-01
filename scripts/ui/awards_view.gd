class_name AwardsView extends Control

## Draws Awards: the tabs, how much of the tab is done (a bar), the one under the cursor big with what it's for and what
## it unlocks, and all of them in a grid (greyed till they're earned or found). It keeps to its player's part of
## the screen (fit), smaller there, with fewer rows when there's little height; in a small part (three or more players)
## it's laid out again with small pictures and one tab's name, so the words stay big enough to read.

const CELL := 72
const GAP := 8
const SMALL := Vector2i(46, 6)  # (the pictures and gaps when it's compact)
const GREY := Color(0.3, 0.3, 0.36, 0.75)

var menu: Awards
var _color := Color.WHITE
var _card: PanelContainer
var _tabs: Array[PanelContainer] = []
var _bar: ProgressBar
var _count: Label
var _icon: TextureRect
var _group: Label
var _name: Label
var _desc: Label
var _gift: Label
var _cells: Array[Dictionary] = []  # {box, style, icon}: one for each in Collectables.list
var _more_up: Label
var _more_down: Label
var _hints: CenterContainer
var _hint_key := ""
var _grid: GridContainer
var _goals: VBoxContainer   # the goals' rows (today's, then the team's), in the grid's place
var _detail: PanelContainer
var _rows := 6
var _first := 0
var _sig := 0
var _compact := false
var _tab_name: Label  # (compact: the tab it's on, all it has room for)


func _init(p_menu: Awards) -> void:
	menu = p_menu
	_color = Session.color_of(menu.slot)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


func _build() -> void:
	var cell := SMALL.x if _compact else CELL
	var gap := SMALL.y if _compact else GAP
	var wide := (cell + gap) * Awards.COLS
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, _color, 5, 24, 22))
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_card.add_child(col)

	var head := HBoxContainer.new()
	col.add_child(head)
	var title := UiKit.text(30 if _compact else 44, _color.lightened(0.3), menu.title())
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	var close := _chip("Close")
	close.size_flags_vertical = SIZE_SHRINK_CENTER
	_on_tap(close, func() -> void: _tap([Vector3(0, 0, InputFrame.BACK)] as Array[Vector3]))
	head.add_child(close)

	var tabs := HFlowContainer.new()  # (two rows: eight names don't fit one)
	tabs.alignment = FlowContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 6)
	tabs.custom_minimum_size.x = wide
	col.add_child(tabs)
	if _compact:
		var prev := _chip("<")
		_on_tap(prev, func() -> void: _tap([Vector3(0, 0, InputFrame.PREV)] as Array[Vector3]))
		tabs.add_child(prev)
		var here := _chip("")
		here.custom_minimum_size.x = 240
		_tab_name = here.get_child(0)
		tabs.add_child(here)
		var next := _chip(">")
		_on_tap(next, func() -> void: _tap([Vector3(0, 0, InputFrame.NEXT)] as Array[Vector3]))
		tabs.add_child(next)
	for t in (0 if _compact else Awards.TABS.size()):
		var box := _chip(Awards.TABS[t][0])
		_on_tap(box, _tap_tab.bind(t))
		tabs.add_child(box)
		_tabs.append(box)

	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 14)
	col.add_child(bar_row)
	_bar = UiKit.bar(0, 1, UiKit.HEAD_COLOR, 24)
	_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar_row.add_child(_bar)
	_count = UiKit.text(26, Color.GOLD)
	_count.custom_minimum_size.x = 220 if _compact else 250
	bar_row.add_child(_count)

	var detail := PanelContainer.new()
	_detail = detail
	detail.add_theme_stylebox_override("panel", UiKit.box(Color(0.09, 0.1, 0.17), Color(1, 1, 1, 0.12), 2, 14, 10))
	col.add_child(detail)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	detail.add_child(row)
	_icon = _picture()
	_icon.custom_minimum_size = Vector2(72, 72) if _compact else Vector2(112, 112)
	row.add_child(_icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	_group = UiKit.text(20, UiKit.SUB_COLOR)
	words.add_child(_group)
	_name = UiKit.text(24 if _compact else 30, Color.GOLD)
	words.add_child(_name)
	_desc = UiKit.text(22)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.custom_minimum_size = Vector2(wide - (124 if _compact else 170), 84 if _compact else 92)
	words.add_child(_desc)
	_gift = UiKit.text(22, Color(0.75, 0.9, 1.0))
	words.add_child(_gift)

	_more_up = _more("^ more ^")
	col.add_child(_more_up)
	var grid := GridContainer.new()
	grid.columns = Awards.COLS
	grid.add_theme_constant_override("h_separation", gap)
	grid.add_theme_constant_override("v_separation", gap)
	col.add_child(grid)
	_grid = grid
	_goals = VBoxContainer.new()
	_goals.add_theme_constant_override("separation", gap)
	col.add_child(_goals)
	var list := Collectables.list(menu.slot)
	for k in list.size():
		if list[k].has("pay"):
			_cells.append(_goal_row(k, wide))
			continue
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(cell, cell)
		var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 10, 4)
		box.add_theme_stylebox_override("panel", st)
		var t := _picture()
		t.texture = list[k].icon
		t.material = list[k].get("material")
		box.add_child(t)
		_on_tap(box, _tap_cell.bind(k))
		grid.add_child(box)
		_cells.append({box = box, style = st, icon = t})
	_more_down = _more("v more v")
	col.add_child(_more_down)
	_hints = CenterContainer.new()
	col.add_child(_hints)


## A goal's row: its picture, what to do, a bar of how far it is, and what it pays everyone.
func _goal_row(k: int, wide: float) -> Dictionary:
	var box := PanelContainer.new()
	var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 10, 6)
	box.add_theme_stylebox_override("panel", st)
	box.custom_minimum_size.x = wide
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var t := _picture()
	t.custom_minimum_size = Vector2(38, 38) if _compact else Vector2(56, 56)
	row.add_child(t)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var name_ := UiKit.text(20 if _compact else 24)
	name_.clip_text = true
	name_.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(name_)
	var bar := UiKit.bar(0, 1, Color(0.4, 0.85, 0.5), 12 if _compact else 16)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	var under := HBoxContainer.new()  # (under the words, which have the whole width)
	under.add_theme_constant_override("separation", 12)
	col.add_child(under)
	under.add_child(bar)
	var pay := UiKit.text(18 if _compact else 22, Color(0.75, 0.9, 1.0))
	pay.custom_minimum_size.x = 150 if _compact else 260
	pay.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	under.add_child(pay)
	_on_tap(box, _tap_cell.bind(k))
	_goals.add_child(box)
	return {box = box, style = st, icon = t, name = name_, bar = bar, pay = pay}


func _refresh_goal(c: Dictionary, e: Dictionary) -> void:
	var got := int(e.have) >= int(e.need)
	(c.icon as TextureRect).texture = e.icon
	(c.name as Label).text = ("%s" if _compact else ("Today:  %s" if e.group == Collectables.GROUPS[Collectables.TODAY] else "Team:  %s")) % e.name
	(c.name as Label).add_theme_color_override("font_color", Color.GOLD if got else Color.WHITE)
	(c.bar as ProgressBar).max_value = int(e.need)
	(c.bar as ProgressBar).value = int(e.have)
	(c.pay as Label).text = "Done!" if got else (("%d / %d   +%d" if _compact else "%d / %d   %d coins") % [e.have, e.need, e.pay])


static func _picture() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t


static func _chip(words: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.LINE, 2, 12, 7))
	var l := UiKit.text(22, Color(0.75, 0.8, 0.95), words)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return box


## (It keeps its line when there's no more that way: nothing jumps as the grid scrolls.)
static func _more(words: String) -> Label:
	var l := UiKit.text(18, Color(1, 1, 1, 0.55), words)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Its player's part of the screen (OwnMenus): all of it, unless told.
func fit(r: Rect2) -> void:
	if r == Rect2(position, size) and anchor_right == 0.0:
		return
	set_anchors_preset(PRESET_TOP_LEFT)
	position = r.position
	size = r.size
	var small := minf(size.x / 860.0, size.y / 900.0) < 0.6
	if small != _compact:
		_compact = small
		for c in get_children():
			remove_child(c)
			c.queue_free()
		_tabs.clear()
		_cells.clear()
		_hint_key = ""
		_sig = 0
		_build()


func refresh() -> void:
	var rows := (3 if size.y < size.x * 1.3 else 5) if _compact else 6 if size.y >= 800.0 else (4 if size.y >= 560.0 else 3)  # (part of a screen: bigger, not longer)
	var pr := menu.progress()
	var sig := [menu.tab, menu.sel, pr, rows, Achievements.done.size(), int(menu.entry().get("have", 0)), Goals.day, Goals.daily, Goals.team].hash()
	if sig == _sig:
		return
	_sig = sig
	_rows = rows
	if _compact:
		_tab_name.text = str(Awards.TABS[menu.tab][0])
		_tab_name.add_theme_color_override("font_color", Color.GOLD)
	for t in _tabs.size():
		var on := t == menu.tab
		var st := _tabs[t].get_theme_stylebox("panel") as StyleBoxFlat
		st.bg_color = Color(_color.darkened(0.55), 0.95) if on else UiKit.TILE
		st.border_color = _color.lightened(0.2) if on else UiKit.LINE
		(_tabs[t].get_child(0) as Label).add_theme_color_override("font_color", Color.GOLD if on else Color(0.75, 0.8, 0.95))
	_bar.max_value = maxi(pr.y, 1)
	_bar.value = pr.x
	_count.text = "%d / %d  (%d%%)" % [pr.x, pr.y, floori(100.0 * pr.x / maxf(pr.y, 1.0))]
	_bar.visible = pr.y > 0
	if pr.y <= 0:  # (the seeds: money, never done)
		_count.text = "%d picked up in all" % Session.seeds_total()
	var cols := menu.cols()
	_goals.visible = cols == 1
	_grid.visible = cols > 1
	_detail.visible = cols > 1
	if cols == 1:
		rows = 3 if _compact and size.y < size.x * 1.3 else 6
		_rows = rows
		var three := Vector2i.ZERO
		for e in Collectables.list(menu.slot):
			if e.group == Collectables.GROUPS[Collectables.TODAY]:
				three += Vector2i(int(e.have >= e.need), 1)
		_bar.max_value = three.y
		_bar.value = three.x
		_count.text = "Today: %d / %d" % [three.x, three.y]
	var list := Collectables.list(menu.slot)
	var items := menu.items()
	var at := clampi(menu.sel, 0, maxi(items.size() - 1, 0)) / cols
	_first = clampi(clampi(_first, at - _rows + 1, at), 0, maxi(ceili(float(items.size()) / cols) - _rows, 0))
	for c in _cells:
		(c.box as Control).visible = false
	for n in items.size():
		var k: int = items[n]
		var row := n / cols
		if row < _first or row >= _first + _rows:
			continue
		var c := _cells[k]
		var on := n == menu.sel
		(c.box as Control).visible = true
		if c.has("pay"):
			_refresh_goal(c, list[k])
		(c.icon as CanvasItem).modulate = list[k].get("tint", Color.WHITE) if bool(list[k].found) else GREY
		var st: StyleBoxFlat = c.style
		st.border_color = _color.lightened(0.3) if on else (Color(1.0, 0.82, 0.3, 0.6) if int(list[k].have) >= int(list[k].need) else UiKit.LINE)
		st.set_border_width_all(5 if on else 2)
		st.bg_color = Color(_color.darkened(0.6), 0.95) if on else UiKit.TILE
	_more_up.modulate.a = float(_first > 0)
	_more_down.modulate.a = float((_first + _rows) * cols < items.size())
	var e := menu.entry()
	if not e.is_empty():
		var got := bool(e.found)
		_icon.texture = e.icon
		_icon.material = e.get("material")
		_icon.modulate = e.get("tint", Color.WHITE) if got else GREY
		var words := "earned" if e.has("gift") else "found"
		_group.text = "%s  -  %s" % [e.group, ("%d to spend" % e.count) if e.has("count") else words if int(e.have) >= int(e.need) else
			("%d / %d" % [e.have, e.need] if int(e.need) > 1 else "not %s yet" % words)]
		_name.text = str(e.name)
		_name.add_theme_color_override("font_color", Color.GOLD if got else Color(0.6, 0.62, 0.7))
		_desc.text = str(e.desc)
		_desc.modulate.a = 1.0 if got else 0.75
		_gift.text = ("" if not e.has("gift") else ("Yours to wear: %s" if got else "Unlocks: %s") % e.gift)
	_refresh_hints()


func _refresh_hints() -> void:
	var parts := ["Tap one to see it"] if TouchPad.active() else ["< >", "Pick", "     ", _cap("prev"), _cap("next"), "Tabs", "     ", _cap("back"), "Close"]
	var key := "|".join(parts)
	if key == _hint_key:
		return
	_hint_key = key
	for c in _hints.get_children():
		c.queue_free()
	_hints.add_child(Hud.hint_row(parts, 22))


func _cap(action: String) -> String:
	var device := int(menu.map._devices.get(menu.slot, -1000))
	var b := Bindings.hint_bind(device, action, true) if device != -1000 else -1
	return "[%s]" % Bindings.bind_name(device, b) if b >= 0 else ""


## A tap is the presses a pad would make, by the player whose menu it is (so it's the same online).
func _tap(steps: Array[Vector3]) -> void:
	var device := int(menu.map._devices.get(menu.slot, -1000))
	if device != -1000 and not steps.is_empty():
		InputHub.touch_menu(device, steps)


func _on_tap(c: Control, act: Callable) -> void:
	c.mouse_filter = MOUSE_FILTER_STOP
	c.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			c.accept_event()
			act.call())


func _tap_tab(t: int) -> void:
	var steps: Array[Vector3] = []
	for k in absi(t - menu.tab):
		steps.append(Vector3(0, 0, InputFrame.NEXT if t > menu.tab else InputFrame.PREV))
	_tap(steps)


func _tap_cell(k: int) -> void:
	var to := menu.items().find(k)
	if to < 0:
		return
	var steps: Array[Vector3] = []
	var at := menu.sel
	var cols := menu.cols()
	var dy := to / cols - at / cols
	for r in absi(dy):
		steps.append(Vector3(0, signi(dy), 0))
		at = clampi(at + signi(dy) * cols, 0, menu.count() - 1)
	for c in absi(to - at):
		steps.append(Vector3(signi(to - at), 0, 0))
	_tap(steps)


## In the middle of its part of the screen, as big as fits there.
func _process(_dt: float) -> void:
	var need := _card.get_combined_minimum_size()
	_card.size = need
	var safe := Session.safe_insets()
	var room := size - Vector2(20.0 + safe.x + safe.z, 24.0)
	var k := minf(minf(room.x / need.x, room.y / need.y), 1.0)
	_card.scale = Vector2(k, k)
	_card.position = ((size - need * k) * 0.5).round()
