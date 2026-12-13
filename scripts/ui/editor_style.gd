class_name EditorStyle

## The look both editors share: one Theme (normal, or high contrast for low
## vision and bright rooms), buttons carrying the generated line icons
## (assets/gen/ui_icons.png, tools/make_ui_icons.py), and screen-reader names on
## everything that only shows an icon. Selected toggles get a thick border, not
## just a colour, so the state reads without colour vision too.

const ICON_PX := 22.0

static var _icons: Dictionary = {}


## One icon from the sheet, e.g. "save", "undo", "brush".
static func icon(icon_name: String) -> Texture2D:
	if _icons.has(icon_name):
		return _icons[icon_name]
	var ui: Dictionary = Art.atlas().get("ui", {})
	var at: AtlasTexture = null
	if ui.has("index") and (ui.index as Dictionary).has(icon_name):
		var c: Array = ui.index[icon_name]
		var px := float(ui.get("px", 40))
		at = AtlasTexture.new()
		at.atlas = load(ui.path)
		at.region = Rect2(c[0] * px, c[1] * px, px, px)
	_icons[icon_name] = at
	return at


## An icon scaled to `px` (for places that draw icons at their own size, like a
## text field's right_icon).
static func small_icon(icon_name: String, px: int) -> Texture2D:
	var key := "%s@%d" % [icon_name, px]
	if _icons.has(key):
		return _icons[key]
	var full := icon(icon_name)
	if full == null:
		return null
	var img := full.get_image()
	img.resize(px, px, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_icons[key] = tex
	return tex


static func clear_cache() -> void:
	_icons.clear()


# --- colours ------------------------------------------------------------------

static func panel_color(contrast: bool) -> Color:
	return Color(0, 0, 0, 1) if contrast else Color(0.075, 0.085, 0.14, 0.95)


static func accent(contrast: bool) -> Color:
	return Color(1.0, 0.92, 0.0) if contrast else Color(1.0, 0.82, 0.3)


static func heading(contrast: bool) -> Color:
	return Color(1, 1, 1) if contrast else Color(0.7, 0.85, 1.0)


static func text_color(contrast: bool) -> Color:
	return Color(1, 1, 1) if contrast else Color(0.88, 0.92, 1.0)


static func panel(contrast: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = panel_color(contrast)
	s.set_content_margin_all(8)
	if contrast:
		s.border_color = Color(1, 1, 1)
		s.set_border_width_all(2)
	return s


## An editor's main bars and side panels: a glowing pixel frame (UiSkin), or
## the plain panel in high contrast.
static func frame(contrast: bool) -> StyleBox:
	var f := UiSkin.frame("cyan", 12.0) if not contrast else null
	return f if f != null else panel(contrast)


static func _box(bg: Color, border: Color, width: int, radius: int, margin: Vector2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin.x
	s.content_margin_right = margin.x
	s.content_margin_top = margin.y
	s.content_margin_bottom = margin.y
	return s


## The editors' Theme at a text size `scale` (A- / A+), normal or high contrast.
static func make_theme(scale: float, contrast: bool) -> Theme:
	var th := Theme.new()
	th.default_font_size = int(round(17.0 * scale))
	var m := Vector2(round(8.0 * scale), round(5.0 * scale))
	var r := int(round(7.0 * scale))
	var fg := text_color(contrast)
	var gold := accent(contrast)
	if contrast:
		th.set_stylebox("normal", "Button", _box(Color(0, 0, 0), Color(1, 1, 1), 2, r, m))
		th.set_stylebox("hover", "Button", _box(Color(0.2, 0.2, 0.2), gold, 3, r, m))
		th.set_stylebox("pressed", "Button", _box(gold, Color(1, 1, 1), 3, r, m))
		th.set_stylebox("hover_pressed", "Button", _box(gold, Color(1, 1, 1), 4, r, m))
		th.set_stylebox("disabled", "Button", _box(Color(0, 0, 0), Color(0.45, 0.45, 0.45), 2, r, m))
		for c in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			th.set_color(c, "Button", Color(0, 0, 0))
		th.set_color("font_disabled_color", "Button", Color(0.6, 0.6, 0.6))
		th.set_color("icon_disabled_color", "Button", Color(0.6, 0.6, 0.6))
	else:
		# Flat and clean, so labels and icons read at a glance: a dark fill, a thin
		# cyan edge (the panels' frames), brighter under the mouse, gold when on.
		var edge := Color(0.45, 0.75, 1.0, 0.35)
		th.set_stylebox("normal", "Button", _box(Color(0.12, 0.15, 0.25), edge, 1, r, m))
		th.set_stylebox("hover", "Button", _box(Color(0.18, 0.24, 0.38), Color(0.55, 0.85, 1.0, 0.85), 2, r, m))
		th.set_stylebox("pressed", "Button", _box(Color(0.22, 0.34, 0.6), gold, 3, r, m))
		th.set_stylebox("hover_pressed", "Button", _box(Color(0.27, 0.4, 0.7), gold, 3, r, m))
		th.set_stylebox("disabled", "Button", _box(Color(0.09, 0.1, 0.15), Color(1, 1, 1, 0.06), 1, r, m))
		for c in ["font_pressed_color", "font_hover_pressed_color"]:
			th.set_color(c, "Button", Color(1, 0.95, 0.8))
		th.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.35))
		th.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.3))
		for st in ["normal", "hover", "pressed", "disabled"]:  # drop-downs match
			th.set_stylebox(st, "OptionButton", th.get_stylebox(st, "Button"))
		th.set_stylebox("hover_pressed", "OptionButton", th.get_stylebox("hover_pressed", "Button"))
		th.set_color("font_color", "OptionButton", fg)
		th.set_color("font_hover_color", "OptionButton", Color(1, 1, 1))
	if not contrast:  # the star sliders (UiSkin); high contrast stays plain and bold
		UiSkin.dress_sliders(th)
	th.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), gold, 2, r, m))
	(th.get_stylebox("focus", "Button") as StyleBoxFlat).draw_center = false
	for c in ["font_color", "font_hover_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		th.set_color(c, "Button", fg)
	th.set_constant("icon_max_width", "Button", int(round(ICON_PX * scale)))
	th.set_constant("h_separation", "Button", int(round(6.0 * scale)))
	# check boxes keep their own look, just readable
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		th.set_stylebox(st, "CheckBox", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		th.set_color(c, "CheckBox", fg)
	# text fields
	var field_bg := Color(0, 0, 0) if contrast else Color(0.04, 0.05, 0.09)
	var field_border := Color(1, 1, 1) if contrast else Color(1, 1, 1, 0.2)
	for t in ["LineEdit", "TextEdit"]:
		th.set_stylebox("normal", t, _box(field_bg, field_border, 2 if contrast else 1, r, m))
		th.set_stylebox("focus", t, _box(field_bg, gold, 3 if contrast else 2, r, m))
		th.set_stylebox("read_only", t, _box(field_bg, field_border, 1, r, m))
		th.set_color("font_color", t, fg)
		th.set_color("font_placeholder_color", t, Color(1, 1, 1, 0.6 if contrast else 0.4))
		th.set_color("caret_color", t, gold)
		th.set_color("selection_color", t, Color(gold, 0.35))
	th.set_color("font_color", "Label", fg)
	# tooltips and drop-down menus
	th.set_stylebox("panel", "TooltipPanel", _box(Color(0, 0, 0, 0.97) if contrast else Color(0.04, 0.05, 0.09, 0.97),
		Color(1, 1, 1) if contrast else Color(1, 1, 1, 0.3), 2 if contrast else 1, r, m))
	th.set_color("font_color", "TooltipLabel", Color(1, 1, 1))
	th.set_font_size("font_size", "TooltipLabel", int(round(16.0 * scale)))
	th.set_stylebox("panel", "PopupMenu", _box(panel_color(contrast), Color(1, 1, 1, 1.0 if contrast else 0.25), 2 if contrast else 1, r, m))
	th.set_stylebox("hover", "PopupMenu", _box(gold if contrast else Color(0.24, 0.38, 0.68), Color(0, 0, 0, 0), 0, r, Vector2.ZERO))
	th.set_color("font_color", "PopupMenu", fg)
	th.set_color("font_hover_color", "PopupMenu", Color(0, 0, 0) if contrast else Color(1, 1, 1))
	th.set_stylebox("panel", "PanelContainer", panel(contrast))
	return th


# --- widgets -----------------------------------------------------------------

## A button with an icon and/or text. Icon-only buttons are square and get the
## tooltip's first part as their screen-reader name.
static func button(text: String, icon_name: String, cb: Callable, tip: String, scale: float, toggle := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE  # keys stay with the editor (shortcuts, panning)
	b.toggle_mode = toggle
	if icon_name != "":
		b.icon = icon(icon_name)
	b.tooltip_text = tip if tip != "" else text
	b.accessibility_name = text if text != "" else tip.get_slice("  (", 0).get_slice(":", 0)
	if tip != "" and tip != text:
		b.accessibility_description = tip
	if text == "":
		b.custom_minimum_size = Vector2(round(40.0 * scale), round(40.0 * scale))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


## Status lines are read out by screen readers as they change.
static func announce(l: Label) -> void:
	l.accessibility_live = AccessibilityServer.LIVE_POLITE


## A collapsible palette section: a header button that shows / hides `body`.
static func section(title: String, body: Control, scale: float, contrast: bool, open := true) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = open
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", int(round(19.0 * scale)))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, heading(contrast))
	var set_open := func(on: bool) -> void:
		b.text = ("v  " if on else ">  ") + title
		body.visible = on
	b.toggled.connect(set_open)
	set_open.call(open)
	b.accessibility_name = title + " section"
	b.tooltip_text = "Show / hide " + title
	return b


## A picker of what a ? block holds, with each power-up's picture ("" the usual cycle).
static func block_item_picker(value: String, on_pick: Callable, with_lives := true) -> OptionButton:
	var opt := OptionButton.new()
	opt.accessibility_name = "What the ? block holds"
	opt.add_item("(the usual power-ups)")
	var kinds: Array = []
	for k: String in World.POWER_NAMES:
		if k == "1up" and not with_lives:
			continue
		kinds.append(k)
		opt.add_icon_item(PowerLooks.icon(k), str(World.POWER_NAMES[k]))
	opt.select(kinds.find(value) + 1)
	opt.item_selected.connect(func(i: int) -> void: on_pick.call("" if i == 0 else str(kinds[i - 1])))
	return opt
