class_name EditorPanels

## What the level editor and the Island Editor share about their side panels, so they work as one: the palette
## on the left and the inspector on the right are as wide as you drag them - a grip on each one's inner edge
## (the cursor turns to a resize arrow; drag, let go) - and both editors keep the same widths (Session settings
## "editor_left_w" / "editor_right_w", in unscaled px). The palette's entries flow into as many columns as fit
## (columns()), each an icon and a name that wraps onto two lines, never cut off (palette_button()).

const LEFT_KEY := "editor_left_w"
const RIGHT_KEY := "editor_right_w"
const LEFT_DEFAULT := 300.0
const RIGHT_DEFAULT := 350.0
const MIN_W := 220.0
const MAX_W := 720.0
const GRIP := 8.0
const COLUMN_W := 150.0      # a palette column at least this wide (unscaled)


static func left_width() -> float:
	return clampf(float(Session.settings.get(LEFT_KEY, LEFT_DEFAULT)), MIN_W, MAX_W)


static func right_width() -> float:
	return clampf(float(Session.settings.get(RIGHT_KEY, RIGHT_DEFAULT)), MIN_W, MAX_W)


## How many palette columns fit a panel `pw` (scaled) px wide at `scale`.
static func columns(pw: float, scale: float) -> int:
	return clampi(int((pw - 24.0 * scale) / (COLUMN_W * scale)), 1, 4)


## A palette entry's look: its share of the panel's width, its icon kept, its name wrapped onto two lines (a
## smaller font for long ones), the rest of a too-long name trimmed with an ellipsis rather than spilling out.
static func palette_button(b: Button, pw: float, scale: float, cols: int) -> void:
	b.custom_minimum_size = Vector2(maxf((pw - 24.0 * scale - (cols - 1) * 6.0 * scale) / cols, 60.0), roundf(44.0 * scale))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.expand_icon = b.icon != null  # (tall sprites like the flags shrink to fit the row)
	b.add_theme_constant_override("icon_max_width", int(roundf(34.0 * scale)))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size", int(roundf((13.0 if b.text.length() > 16 else 14.0) * scale)))
	b.add_theme_constant_override("line_spacing", int(roundf(-3.0 * scale)))


## The inspector's pickers and buttons kept inside its width (`w` px): a long choice ends in "..." (the whole
## of it in its tooltip) instead of running out past the panel's edge. Called (deferred) as the inspector fills.
static func fit_inspector(box: Control, w: float) -> void:
	if not is_instance_valid(box):
		return
	for c in box.find_children("*", "Button", true, false):
		var b := c as Button
		if b is CheckBox or b is CheckButton:
			continue
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if b.custom_minimum_size.x > w:
			b.custom_minimum_size.x = w
		if b is OptionButton:
			var o := b as OptionButton
			o.fit_to_longest_item = false  # (else it keeps its longest choice's width, past the panel's edge on a phone)
			o.custom_minimum_size.x = minf(maxf(o.custom_minimum_size.x, w * 0.5), w)
			if o.selected >= 0 and o.tooltip_text == "":
				o.tooltip_text = o.get_item_text(o.selected)
	for c in box.find_children("*", "Label", true, false):
		var l := c as Label
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.custom_minimum_size.x == 0.0:
			if l.get_parent() is HBoxContainer:  # (in a row beside buttons: it shares the row, its buttons stay in reach)
				l.clip_text = true
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				if l.tooltip_text == "":
					l.tooltip_text = l.text
					l.mouse_filter = Control.MOUSE_FILTER_PASS  # (so the whole of it shows on hover)
				continue
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = w


## A grip on `panel`'s inner edge (side 1: its right edge, the palette; -1: its left edge, the inspector), in
## `root`. Dragging it moves a bright line with the mouse (the panel's new edge); letting go calls `done` with
## the new width (unscaled px) - the editor keeps it and lays itself out again at that width. The grip keeps
## itself on the panel's edge and over everything beside it (nothing laid over the panel's edge steals it).
static func grip(root: Control, panel: Control, side: int, scale: float, done: Callable) -> Grip:
	var g := Grip.new()
	g.panel = panel
	g.side = side
	g.scale_k = scale
	g.done = done
	root.add_child(g)
	g.place()
	return g


class Grip extends ColorRect:
	var panel: Control
	var side := 1
	var scale_k := 1.0
	var done: Callable
	var _drag := false
	var _hover := false

	func _ready() -> void:
		mouse_default_cursor_shape = Control.CURSOR_HSIZE
		tooltip_text = "Drag to make this panel wider or narrower"
		color = Color(1, 1, 1, 0.0)
		mouse_entered.connect(func() -> void:
			_hover = true
			_paint())
		mouse_exited.connect(func() -> void:
			_hover = false
			_paint())

	func _paint() -> void:
		color = Color(0.55, 0.85, 1.0, 0.55 if _drag else (0.3 if _hover else 0.0))

	## Where the panel's edge is now: the palette's right edge (it starts at the screen's left), the
	## inspector's left edge (it ends at the screen's right).
	func _edge() -> float:
		return panel.position.x + panel.size.x if side > 0 else panel.position.x

	func place() -> void:
		if panel == null or not is_instance_valid(panel) or _drag:
			return
		var w := EditorPanels.GRIP * 1.5 * scale_k
		size = Vector2(w, maxf(panel.size.y, 1.0))
		position = Vector2(_edge() - w * 0.5, panel.position.y)
		visible = panel.is_visible_in_tree()

	func _process(_delta: float) -> void:
		if panel == null or not is_instance_valid(panel):
			return
		place()
		var parent := get_parent()
		if parent != null and not _drag:  # (over the panels and whatever was added after them; under a full-screen view)
			var last := parent.get_child(parent.get_child_count() - 1)
			if last != self and not (last is EditorPanels.Grip) and not _covers_screen(last):
				move_to_front.call_deferred()

	static func _covers_screen(c: Node) -> bool:
		var ctl := c as Control
		return ctl != null and ctl.visible and ctl.position == Vector2.ZERO and ctl.size.x >= ctl.get_viewport_rect().size.x - 1.0

	## The width the panel would be with its edge at screen x `x` (clamped to what the editors allow).
	func _width_at(x: float) -> float:
		var view := get_viewport_rect().size.x
		var w := x - panel.position.x if side > 0 else view - x
		return clampf(w, EditorPanels.MIN_W * scale_k, minf(EditorPanels.MAX_W * scale_k, view * 0.45))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var was := _drag
			_drag = (event as InputEventMouseButton).pressed
			_paint()
			if was and not _drag and done.is_valid():
				var w := _width_at(position.x + size.x * 0.5)
				done.call(w / scale_k)
			accept_event()
		elif event is InputEventMouseMotion and _drag:
			var view := get_viewport_rect().size.x
			var w := _width_at((get_global_transform() * (event as InputEventMouseMotion).position).x)
			var x := panel.position.x + w if side > 0 else view - w
			position.x = x - size.x * 0.5
			tooltip_text = "%d px" % roundi(w / scale_k)
			accept_event()


## The tabs at the start of both editors' top bars, the same in each: one creation tool in three views -
## "2D Level" (the level editor), "3D" (the open level's 3D sections, in the Island Editor) and "Island" (the
## islands: the hubs between levels). `current` is the one showing; `pick` is called with the one clicked
## ("2d", "3d", "island"); `off` lists tabs that can't be opened from here, each with why (its tooltip).
const TABS := [["2d", "2D Level", "level", "The level: tiles, things, 2D hub doors"],
	["3d", "3D", "view3d", "This level's 3D sections (and whole 3D levels): built in 3D, saved in the level's file"],
	["island", "Island", "map", "The islands: the 3D hubs you walk between levels"]]


static func tabs(current: String, pick: Callable, scale: float, off := {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "EditorTabs"
	row.add_theme_constant_override("separation", 0)
	for t: Array in TABS:
		var b := EditorStyle.button(str(t[1]), str(t[2]), Callable(), str(t[3]), scale, true)
		b.name = "Tab_" + str(t[0])
		b.set_pressed_no_signal(t[0] == current)
		b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, roundf(96.0 * scale))
		if t[0] == current:
			b.add_theme_color_override("font_color", Color(1.0, 0.86, 0.35))
			b.add_theme_color_override("icon_normal_color", Color(1.0, 0.86, 0.35))
		if off.has(t[0]):
			b.disabled = true
			b.tooltip_text = str(off[t[0]])
		var id := str(t[0])
		b.pressed.connect(func() -> void:
			if id == current:
				b.set_pressed_no_signal(true)
				return
			pick.call(id))
		row.add_child(b)
	return row
