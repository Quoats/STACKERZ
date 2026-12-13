extends Control

## The Achievements screen (from the lobby): every achievement as a card, Steam
## style, with its reward hat on a medallion, a progress bar and what it unlocks.
## Up / down (any pad or keyboard, or the mouse wheel) scrolls; B / Back / Esc /
## Start goes back to the lobby.

const LOBBY := "res://scenes/lobby.tscn"
const COLS := 2

var _hub := InputHub.new()
var _scroll: ScrollContainer
var _cards: Array[Control] = []
var _sel := 0
var _axis: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 80
	col.offset_right = -80
	col.offset_top = 30
	col.offset_bottom = -30
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	col.add_child(UiKit.heading("ACHIEVEMENTS", 72))
	var got := Achievements.done.size()
	var summary := UiKit.text(36, UiKit.SUB_COLOR, "%d / %d unlocked     Hats: %d / %d" % [got, Achievements.LIST.size(),
		Achievements.unlocked_hats().size(), Hats.count()])
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(summary)
	col.add_child(UiKit.bar(got, Achievements.LIST.size(), UiKit.HEAD_COLOR, 16))

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 14)
	_scroll.add_child(grid)
	# earned ones first, then the rest in list order
	var order: Array = Achievements.LIST.filter(func(a: Array) -> bool: return Achievements.is_done(a[0]))
	order.append_array(Achievements.LIST.filter(func(a: Array) -> bool: return not Achievements.is_done(a[0])))
	for a: Array in order:
		var card := _card(a)
		grid.add_child(card)
		_cards.append(card)

	var hint := UiKit.hint(("Up / Down scroll     B: back     Unlocked hats: pick one in the lobby or the pause menu" if Session.phone_web()
		else "Up / Down scroll     B / Backspace / Esc: back     Unlocked hats: pick one in the lobby (Up / Down on your card) or the pause menu"), 24)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # (one long line made the page wider than a phone)
	col.add_child(hint)
	var back := UiKit.button("Back", _back, 30 if Session.phone_web() else 26)
	if Session.phone_web():
		back.custom_minimum_size = Vector2(260, 72)  # (a thumb's worth)
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(back)

	for d in InputHub.all_devices():
		_hub.prime(d)
	_highlight()
	Music.play("title", 1.0)


func _card(a: Array) -> Control:
	var earned := Achievements.is_done(a[0])
	var hat := Hats.index_of(a[5])
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := UiKit.box(Color(0.1, 0.11, 0.2) if earned else Color(0.08, 0.085, 0.13),
		UiKit.HEAD_COLOR if earned else Color(0.25, 0.27, 0.36), 2, 12, 14)
	st.border_width_left = 8
	panel.add_theme_stylebox_override("panel", st)
	panel.set_meta("style", st)
	panel.set_meta("earned", earned)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)
	row.add_child(Achievements.badge(hat, 84, earned))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	row.add_child(col)
	col.add_child(UiKit.text(36, Color.WHITE if earned else Color(0.7, 0.72, 0.8), a[1]))
	col.add_child(UiKit.text(24, UiKit.HINT_COLOR if earned else UiKit.DIM_COLOR, a[2]))
	var p := Achievements.progress(a[0])
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	col.add_child(line)
	var bar := UiKit.bar(p.y if earned else p.x, p.y, UiKit.HEAD_COLOR if earned else Color(0.45, 0.65, 1.0), 14)
	bar.custom_minimum_size.x = 260
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bar)
	line.add_child(UiKit.text(24, UiKit.SUB_COLOR, "UNLOCKED" if earned else "%d / %d" % [int(p.x), int(p.y)]))
	col.add_child(UiKit.text(24, UiKit.HEAD_COLOR if earned else UiKit.DIM_COLOR,
		("Hat: %s" if earned else "Unlocks: %s") % Hats.name_of(hat)))
	return panel


func _physics_process(_delta: float) -> void:
	for d in InputHub.all_devices():
		var f := _hub.poll(d)
		if f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE) or f.just(InputFrame.SPIN):
			_back()
			return
		var dir := signi(roundi(f.move_y))
		if dir != 0 and dir != int(_axis.get(d, 0)):
			_sel = clampi(_sel + dir * COLS, 0, _cards.size() - 1)
			_highlight()
			Sfx.play(&"ui_move")
		var side := signi(roundi(f.move_x))
		if side != 0 and side != int(_axis.get(100 + d, 0)):
			_sel = clampi(_sel + side, 0, _cards.size() - 1)
			_highlight()
			Sfx.play(&"ui_move")
		_axis[d] = dir
		_axis[100 + d] = side


func _highlight() -> void:
	for i in _cards.size():
		var st: StyleBoxFlat = _cards[i].get_meta("style")
		var earned: bool = _cards[i].get_meta("earned")
		st.border_color = Color.WHITE if i == _sel else (Color(1.0, 0.82, 0.25) if earned else Color(0.25, 0.27, 0.36))
	if not _cards.is_empty():
		_scroll.ensure_control_visible.call_deferred(_cards[_sel])


func _back() -> void:
	Sfx.play(&"ui_back")
	Loading.go(LOBBY)
