class_name AwardsView extends Control

## Draws Awards: its tabs across the top, each with how much of it's done; under them the goals as six cards, or a grid of
## pictures in sections (dark shapes till they're earned or found) beside the one under the cursor, big, with what it's for
## and what it unlocks. The Faith tab has a verse and your deeds over that. It keeps to its player's part of the screen (fit); in a
## small part (three or more players) it's laid out again, one thing under another, so the words stay big enough to read.

const CELL := 72
const GAP := 8
const SMALL := Vector2i(46, 6)  # (the pictures and gaps when it's compact)
const SIDE := 400.0             # the one under the cursor, beside the grid
const BODY := 620.0             # ...and how tall they are, whatever the tab
const DARK := Color(0.2, 0.2, 0.27, 0.85)
const VERSE := ["God is light, and there is no darkness in him at all.", "1 John 1:5"]
const CREDIT := "Scripture quotations: Holy Bible, New Living Translation, Catholic Edition (Tyndale)."

var menu: Awards
var _color := Color.WHITE
var _card: PanelContainer
var _tabs: Array[Dictionary] = []   # {box, style, name, count, bar}
var _tab_name: Label                # (compact: the tab it's on, all there's room for)
var _all: Label
var _body: VBoxContainer
var _pages := {}                    # tab -> {page, scroll, cells: {place in Collectables.list -> {box, style, icon, row}}, counts}
var _detail: Dictionary = {}
var _faith: Dictionary = {}         # the Faith tab's verse and deeds
var _hints: CenterContainer
var _hint_key := ""
var _sig := 0
var _compact := false
var _jump := true                   # (the scroll goes straight there, not gliding: just opened)
var _settle := 0                    # frames left to put the cursor in view (a page just made takes a moment to lay out)


func _init(p_menu: Awards) -> void:
	menu = p_menu
	_color = Session.color_of(menu.slot)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_build()


func _wide() -> float:
	return (SMALL.x + SMALL.y) * Awards.COLS + 4.0 if _compact else (CELL + GAP) * Awards.COLS + 16.0 + SIDE + 20.0


func _build() -> void:
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, _color, 5, 24, 18 if _compact else 24))
	add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10 if _compact else 14)
	_card.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	col.add_child(head)
	var title := UiKit.text(24 if _compact else 48, _color.lightened(0.3), menu.title())
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.clip_text = true
	head.add_child(title)
	_all = UiKit.text(24, UiKit.SUB_COLOR)
	_all.size_flags_vertical = SIZE_SHRINK_CENTER
	_all.visible = not _compact
	head.add_child(_all)
	var close := _chip("Close")
	close.size_flags_vertical = SIZE_SHRINK_CENTER
	_on_tap(close, func() -> void: _tap([Vector3(0, 0, InputFrame.BACK)] as Array[Vector3]))
	head.add_child(close)

	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	col.add_child(tabs)
	if _compact:
		var prev := _chip("<")
		_on_tap(prev, func() -> void: _tap([Vector3(0, 0, InputFrame.PREV)] as Array[Vector3]))
		tabs.add_child(prev)
		var here := _chip("")
		here.size_flags_horizontal = SIZE_EXPAND_FILL
		_tab_name = here.get_child(0)
		tabs.add_child(here)
		var next := _chip(">")
		_on_tap(next, func() -> void: _tap([Vector3(0, 0, InputFrame.NEXT)] as Array[Vector3]))
		tabs.add_child(next)
	else:
		tabs.add_child(_cap_label("prev"))
		for t in Awards.TABS.size():
			tabs.add_child(_tab_button(t))
		tabs.add_child(_cap_label("next"))

	_body = VBoxContainer.new()
	_body.custom_minimum_size = Vector2(_wide(), 0.0 if _compact else BODY)
	_body.add_theme_constant_override("separation", 10 if _compact else 14)
	col.add_child(_body)
	_hints = CenterContainer.new()
	col.add_child(_hints)


## A tab: its sign, its name, and how much of it's done.
func _tab_button(t: int) -> PanelContainer:
	var tint: Color = Awards.TABS[t][2]
	var box := PanelContainer.new()
	var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 14, 10)
	box.add_theme_stylebox_override("panel", st)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	row.add_child(MenuGlyph.new(str(Awards.TABS[t][1]), tint, 40.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 18)
	col.add_child(line)
	var name_ := UiKit.text(24)
	name_.text = str(Awards.TABS[t][0])
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(name_)
	var count := UiKit.text(24, UiKit.DIM_COLOR)
	line.add_child(count)
	var bar := UiKit.bar(0, 1, tint, 10)
	col.add_child(bar)
	_on_tap(box, _tap_tab.bind(t))
	_tabs.append({box = box, style = st, name = name_, count = count, bar = bar})
	return box


# --- The pages, each made the first time it's looked at ---------------------------------------------------------

func _page(t: int) -> Dictionary:
	if _pages.has(t):
		return _pages[t]
	var out := {cells = {}, counts = []}
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10 if _compact else 14)
	page.size_flags_vertical = SIZE_EXPAND_FILL
	out.page = page
	_body.add_child(page)
	if t == Awards.GOALS:
		_goals_page(page, out)
	else:
		if t == Awards.FAITH:
			_faith_head(page)
		var split: BoxContainer = VBoxContainer.new() if _compact else HBoxContainer.new()
		split.add_theme_constant_override("separation", 8 if _compact else 16)
		split.size_flags_vertical = SIZE_EXPAND_FILL
		page.add_child(split)
		out.detail = _detail_card()
		if _compact:
			split.add_child(out.detail.box)
		_grid(t, split, out)
		if not _compact:
			split.add_child(out.detail.box)
		if t == Awards.FAITH:
			var credit := UiKit.text(24 if not _compact else 12, UiKit.DIM_COLOR)
			credit.text = CREDIT
			credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			credit.custom_minimum_size.x = _wide()
			page.add_child(credit)
	_pages[t] = out
	return out


## The pictures, a heading over each section, scrolling as the cursor goes (or the wheel, or a finger).
func _grid(t: int, into: BoxContainer, out: Dictionary) -> void:
	var cell := SMALL.x if _compact else CELL
	var gap := SMALL.y if _compact else GAP
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2((cell + gap) * Awards.COLS + (4 if _compact else 16), (cell + gap) * 4.0 if _compact else 0.0)
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	into.add_child(scroll)
	out.scroll = scroll
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	scroll.add_child(col)
	var list := Collectables.list(menu.slot)
	for s: Dictionary in menu.sections(t):
		if str(s.name) != "":
			var head := HBoxContainer.new()
			col.add_child(head)
			var l := UiKit.section(str(s.name), 24)
			l.size_flags_horizontal = SIZE_EXPAND_FILL
			head.add_child(l)
			var n := UiKit.text(24, UiKit.DIM_COLOR)
			head.add_child(n)
			(out.counts as Array).append([n, s.groups])
		var grid := GridContainer.new()
		grid.columns = Awards.COLS
		grid.add_theme_constant_override("h_separation", gap)
		grid.add_theme_constant_override("v_separation", gap)
		col.add_child(grid)
		for k: int in s.items:
			var box := PanelContainer.new()
			box.custom_minimum_size = Vector2(cell, cell)
			var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 12, 5)
			box.add_theme_stylebox_override("panel", st)
			var pic := _picture()
			pic.texture = list[k].icon
			pic.material = list[k].get("material")
			box.add_child(pic)
			_on_tap(box, _tap_cell.bind(k))
			grid.add_child(box)
			out.cells[k] = {box = box, style = st, icon = pic}
		var under := Control.new()
		under.custom_minimum_size.y = 4
		col.add_child(under)


## The one under the cursor: big, with what it is, how far it's got, what it's for and what it unlocks.
func _detail_card() -> Dictionary:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.09, 0.16), UiKit.LINE, 2, 16, 12 if _compact else 18))
	box.custom_minimum_size = Vector2(_wide(), 0) if _compact else Vector2(SIDE, 0)
	box.size_flags_vertical = SIZE_FILL
	var split: BoxContainer = HBoxContainer.new() if _compact else VBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	box.add_child(split)
	var icon := _picture()
	icon.custom_minimum_size = Vector2(72, 72) if _compact else Vector2(150, 150)
	icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	icon.size_flags_vertical = SIZE_SHRINK_CENTER if _compact else SIZE_SHRINK_BEGIN
	split.add_child(icon)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 4 if _compact else 10)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(words)
	var wide := _wide() - 24.0 - 84.0 if _compact else SIDE - 36.0
	var made := {box = box, icon = icon}
	for part: Array in [["name", 24 if _compact else 36, UiKit.HEAD_COLOR], ["state", 24, UiKit.SUB_COLOR], ["desc", 24, Color.WHITE], ["gift", 24, Color(0.72, 0.9, 1.0)]]:
		if part[0] == "desc":
			made.bar = UiKit.bar(0, 1, Color(0.4, 0.85, 0.5), 12)
			words.add_child(made.bar)
		var l := UiKit.text(part[1], part[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wide
		if not _compact:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.add_child(l)
		made[part[0]] = l
	return made


# --- Goals --------------------------------------------------------------------------------------------------------

func _goals_page(page: VBoxContainer, out: Dictionary) -> void:
	var notes := ["New ones every day", "They wait for you: no hurry"]
	var i := 0
	var sides: BoxContainer = HBoxContainer.new() if _compact else VBoxContainer.new()
	sides.add_theme_constant_override("separation", 8 if _compact else 18)
	page.add_child(sides)
	for s: Dictionary in menu.sections(Awards.GOALS):
		var part := VBoxContainer.new()
		part.add_theme_constant_override("separation", 8 if _compact else 12)
		sides.add_child(part)
		var head := HBoxContainer.new()
		part.add_child(head)
		var l := UiKit.section(str(s.name), 24 if _compact else 36)
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		head.add_child(l)
		if not _compact:
			var note := UiKit.text(24, UiKit.DIM_COLOR)
			note.text = notes[i]
			note.size_flags_vertical = SIZE_SHRINK_END
			head.add_child(note)
		i += 1
		var row: BoxContainer = VBoxContainer.new() if _compact else HBoxContainer.new()
		row.add_theme_constant_override("separation", 8 if _compact else 16)
		part.add_child(row)
		for k: int in s.items:
			var c := _goal_card()
			row.add_child(c.box)
			out.cells[k] = c


## A goal: its picture, what to do, how far along it is, and what it pays everyone.
func _goal_card() -> Dictionary:
	var wide := (_wide() - 8.0) * 0.5 if _compact else (_wide() - 32.0) / 3.0
	var box := PanelContainer.new()
	var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 16, 10 if _compact else 18)
	box.add_theme_stylebox_override("panel", st)
	box.custom_minimum_size = Vector2(wide, 0 if _compact else 204)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6 if _compact else 12)
	box.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10 if _compact else 16)
	top.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(top)
	var pic := _picture()
	pic.custom_minimum_size = Vector2(36, 36) if _compact else Vector2(76, 76)
	pic.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(pic)
	var name_ := UiKit.text(24)
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_.size_flags_horizontal = SIZE_EXPAND_FILL
	name_.size_flags_vertical = SIZE_SHRINK_CENTER
	name_.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(name_)
	var bar := UiKit.bar(0, 1, Color(0.4, 0.85, 0.5), 10 if _compact else 18)
	col.add_child(bar)
	var low := HBoxContainer.new()
	low.add_theme_constant_override("separation", 6)
	col.add_child(low)
	var count := UiKit.text(24, UiKit.SUB_COLOR)
	count.size_flags_horizontal = SIZE_EXPAND_FILL
	low.add_child(count)
	var coin := MenuGlyph.new("coin", Color("#ffc53a"), 26.0)
	low.add_child(coin)
	var pay := UiKit.text(24, UiKit.HEAD_COLOR)
	low.add_child(pay)
	return {box = box, style = st, icon = pic, name = name_, bar = bar, count = count, coin = coin, pay = pay}


func _refresh_goal(c: Dictionary, e: Dictionary) -> void:
	var got := int(e.have) >= int(e.need)
	(c.icon as TextureRect).texture = e.icon
	(c.name as Label).text = str(e.name)
	(c.name as Label).add_theme_color_override("font_color", UiKit.HEAD_COLOR if got else Color.WHITE)
	(c.bar as ProgressBar).max_value = int(e.need)
	(c.bar as ProgressBar).value = int(e.have)
	(c.count as Label).text = "Done!" if got else "%d / %d" % [e.have, e.need]
	(c.pay as Label).text = "+%d" % e.pay
	(c.pay as Label).modulate.a = 0.5 if got else 1.0
	(c.coin as CanvasItem).modulate.a = 0.5 if got else 1.0
	var st: StyleBoxFlat = c.style
	st.border_color = Color(1.0, 0.82, 0.3, 0.8) if got else UiKit.LINE
	st.bg_color = Color("#2a2414") if got else UiKit.TILE


# --- Faith --------------------------------------------------------------------------------------------------------

## The verse, and your good deeds and sins (the scale of light and dark too, where that's on).
func _faith_head(page: VBoxContainer) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.box(Color("#2b2412"), Color(1.0, 0.86, 0.5, 0.55), 2, 16, 10 if _compact else 16))
	page.add_child(box)
	var row: BoxContainer = VBoxContainer.new() if _compact else HBoxContainer.new()
	row.add_theme_constant_override("separation", 6 if _compact else 20)
	box.add_child(row)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 4)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(words)
	var verse := UiKit.text(24, Color("#fff4d6"))
	verse.text = "\"%s\"  %s" % VERSE
	verse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	verse.custom_minimum_size.x = _wide() - (20.0 if _compact else 480.0)
	words.add_child(verse)
	var state := UiKit.text(24, Color(0.85, 0.8, 0.66))
	state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(state)
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 10)
	tiles.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(tiles)
	var exp_on := Session.experimental()
	_faith = {state = state, deeds = []}
	for part: Array in [["heart", Color("#ffe08a"), "Light" if exp_on else "Good deeds"], ["cloud", Color("#a898c8"), "Dark" if exp_on else "Sins"]]:
		var tile := PanelContainer.new()
		tile.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.07, 0.1, 0.8), Color(part[1], 0.5), 2, 12, 10))
		tiles.add_child(tile)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 10)
		tile.add_child(r)
		r.add_child(MenuGlyph.new(part[0], part[1], 30.0))
		var l := UiKit.text(24, (part[1] as Color).lightened(0.3))
		r.add_child(l)
		(_faith.deeds as Array).append([l, part[2]])


func _refresh_faith() -> void:
	var slot := menu.slot
	var d: Array = Session.faith_deeds(slot)
	for i in 2:
		(_faith.deeds[i][0] as Label).text = "%s  %d" % [_faith.deeds[i][1], int(d[i])]
	var say := ""
	if Session.experimental():
		say = "Walking in the light. Fear not: the light is always greater than the dark."
		if Session.faith_burdened(slot):
			say = "A heavy heart: %s." % ("repented - now do something good" if Session.faith_repented(slot) else "repent at a chapel, and do something good")
		var light := 0
		var dark := 0
		for place: String in (Session.faith.get("realm_coins", {}) as Dictionary):
			light += Session.realm_coins_found(place, false)
			dark += Session.realm_coins_found(place, true)
		say += "\nLight coins %d, dark coins %d. It's %s: %s." % [light, dark, Session.clock_text(),
			"night, and the shadows are out" if Session.is_night() else "day"]
	(_faith.state as Label).text = say
	(_faith.state as Label).visible = say != ""


# --- Drawing it ---------------------------------------------------------------------------------------------------

static func _picture() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t


static func _chip(words: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.LINE, 2, 12, 9))
	var l := UiKit.text(24, UiKit.SUB_COLOR)
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return box


func _cap_label(action: String) -> Label:
	var l := UiKit.text(24, UiKit.SUB_COLOR)
	l.text = "" if TouchPad.active() else _cap(action)  # (touch: the tabs themselves are tapped)
	l.size_flags_vertical = SIZE_SHRINK_CENTER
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
		_pages.clear()
		_hint_key = ""
		_sig = 0
		_jump = true
		_build()


func refresh() -> void:
	var pr := menu.progress()
	var e := menu.entry()
	var sig := [menu.tab, menu.sel, pr, Achievements.done.size(), int(e.get("have", 0)), Goals.day, Goals.daily, Goals.team, Session.faith_deeds(menu.slot),
		Session.faith_burdened(menu.slot), Session.clock_text() if Session.experimental() else ""].hash()
	if sig == _sig:
		return
	_sig = sig
	var on_page := _page(menu.tab)
	for t: int in _pages:
		(_pages[t].page as Control).visible = t == menu.tab
	var of: Array = Awards.TABS[menu.tab]
	if _compact:
		_tab_name.text = "%s  %d / %d" % [of[0], pr.x, pr.y]
		_tab_name.add_theme_color_override("font_color", UiKit.HEAD_COLOR)
	var everything := Collectables.progress(menu.slot)
	_all.text = "%d%% of everything" % floori(100.0 * everything.x / maxf(everything.y, 1.0))
	for t in _tabs.size():
		var on := t == menu.tab
		var tint: Color = Awards.TABS[t][2]
		var of_it := menu.progress(t)
		var c: Dictionary = _tabs[t]
		var st: StyleBoxFlat = c.style
		st.bg_color = tint.darkened(0.78) if on else UiKit.TILE
		st.border_color = tint if on else UiKit.LINE
		st.set_border_width_all(4 if on else 2)
		(c.name as Label).add_theme_color_override("font_color", Color.WHITE if on else UiKit.SUB_COLOR)
		(c.count as Label).text = "%d/%d" % [of_it.x, of_it.y]
		(c.bar as ProgressBar).max_value = maxi(of_it.y, 1)
		(c.bar as ProgressBar).value = of_it.x
	var list := Collectables.list(menu.slot)
	if menu.tab == Awards.GOALS:
		for k: int in on_page.cells:
			_refresh_goal(on_page.cells[k], list[k])
		_refresh_hints()
		return
	if menu.tab == Awards.FAITH:
		_refresh_faith()
	for n: Array in on_page.counts:
		var got := Collectables.progress(menu.slot, n[1])
		(n[0] as Label).text = "%d / %d" % [got.x, got.y]
	var items := menu.items()
	var under: int = items[clampi(menu.sel, 0, items.size() - 1)]
	for k: int in on_page.cells:
		var c: Dictionary = on_page.cells[k]
		var it := list[k]
		var on := k == under
		(c.icon as CanvasItem).modulate = it.get("tint", Color.WHITE) if bool(it.found) else DARK
		var st: StyleBoxFlat = c.style
		st.border_color = Color.WHITE if on else (Color(1.0, 0.82, 0.3, 0.7) if int(it.have) >= int(it.need) else UiKit.LINE)
		st.set_border_width_all(4 if on else 2)
		st.bg_color = Color(_color.darkened(0.55), 0.95) if on else UiKit.TILE
	_refresh_detail(on_page.detail, e)
	_settle = 3 if _jump else 1
	_refresh_hints()


func _refresh_detail(d: Dictionary, e: Dictionary) -> void:
	if e.is_empty():
		return
	var got := bool(e.found)
	var whole := int(e.have) >= int(e.need)
	(d.icon as TextureRect).texture = e.icon
	(d.icon as TextureRect).material = e.get("material")
	(d.icon as TextureRect).modulate = e.get("tint", Color.WHITE) if got else DARK
	(d.name as Label).text = str(e.name)
	(d.name as Label).add_theme_color_override("font_color", UiKit.HEAD_COLOR if got else UiKit.SUB_COLOR)
	var did := "Earned" if e.has("gift") else "Found"
	(d.state as Label).text = (did if int(e.need) == 1 or e.has("gift") else "All %d found" % int(e.need)) if whole \
		else ("%d / %d" % [e.have, e.need] if int(e.need) > 1 else "Not %s yet" % did.to_lower())
	(d.state as Label).add_theme_color_override("font_color", Color("#8fe08a") if whole else UiKit.DIM_COLOR)
	(d.bar as ProgressBar).visible = int(e.need) > 1 and not whole
	(d.bar as ProgressBar).max_value = int(e.need)
	(d.bar as ProgressBar).value = int(e.have)
	(d.desc as Label).text = str(e.desc)
	(d.gift as Label).text = "" if not e.has("gift") else ("Yours to wear: %s" if got else "Unlocks: %s") % e.gift
	(d.gift as Label).visible = e.has("gift")


## The line the cursor's on, in view (and the heading over it, at the top of a section).
func _scroll_on() -> void:
	_settle -= 1
	var page: Dictionary = _pages.get(menu.tab, {})
	var items := menu.items()
	var k: int = items[clampi(menu.sel, 0, items.size() - 1)] if not items.is_empty() else -1
	if page.is_empty() or not page.has("scroll") or not is_instance_valid(page.scroll) or not page.cells.has(k):
		return
	var scroll: ScrollContainer = page.scroll
	var box: Control = page.cells[k].box
	var top := box.position.y + (box.get_parent() as Control).position.y
	var first: bool = box.position.y < 1.0
	var from := maxf(top - (44.0 if first else 6.0), 0.0)
	var to := top + box.size.y + 6.0
	var at := float(scroll.scroll_vertical)
	if from < at:
		at = from
	elif to > at + scroll.size.y:
		at = to - scroll.size.y
	if int(at) != scroll.scroll_vertical:
		if _jump or not is_inside_tree():
			scroll.scroll_vertical = int(at)
		else:
			create_tween().tween_property(scroll, "scroll_vertical", int(at), 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_jump = _jump and _settle > 0


func _refresh_hints() -> void:
	var parts := ["Tap one to see it"] if TouchPad.active() else ["< >", "Pick", "     ", _cap("prev"), _cap("next"), "Tabs", "     ", _cap("back"), "Close"]
	if menu.tab == Awards.GOALS:
		parts = [] if TouchPad.active() else [_cap("prev"), _cap("next"), "Tabs", "     ", _cap("back"), "Close"]
	var key := "|".join(parts)
	if key == _hint_key:
		return
	_hint_key = key
	for c in _hints.get_children():
		c.queue_free()
	_hints.add_child(Hud.hint_row(parts, 24))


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
	c.mouse_filter = MOUSE_FILTER_PASS  # (the wheel, and a finger dragging, go on to the scroll)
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
	if to >= 0:
		_tap(menu.way_to(to))


## In the middle of its part of the screen, as big as fits there.
func _process(_dt: float) -> void:
	if _settle > 0 and menu.tab != Awards.GOALS:
		_scroll_on()
	var need := _card.get_combined_minimum_size()
	_card.size = need
	var safe := Session.safe_insets()
	var room := size - Vector2(20.0 + safe.x + safe.z, 24.0)
	var k := minf(minf(room.x / need.x, room.y / need.y), 1.0)
	_card.scale = Vector2(k, k)
	_card.position = ((size - need * k) * 0.5).round()
