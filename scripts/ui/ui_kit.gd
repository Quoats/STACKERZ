class_name UiKit extends RefCounted

## The one place menus get their pieces: a framed panel with its column, a gold heading, plain or
## coloured text, the small hint line under a menu, and a button. Every screen used to make its own
## (a _button in the lobby, another in the Bots page...), each a little different; now a heading looks
## the same everywhere, and a phone gets thumb-sized buttons everywhere.
##
## Long lists that redraw as a cursor moves don't use these: they're MenuPanel (the big menu) and
## MiniRows (the little one), which draw every row in one control.

const HEAD_COLOR := Color.GOLD
const HINT_COLOR := Color(0.75, 0.8, 0.95)
const SECTION_COLOR := Color(0.75, 0.82, 1.0)
const THUMB_H := 60.0   # a phone's smallest button: big enough for a thumb
const SUB_COLOR := Color(0.8, 0.86, 1.0)    # a line under a heading, a label beside a control
const DIM_COLOR := Color(0.58, 0.61, 0.72)  # what's locked / not yet
const BG := Color(0.05, 0.06, 0.12)         # a panel's own colour (MenuPanel's, solid)
const TILE := Color(0.1, 0.11, 0.18)        # a tile / card inside a panel
const LINE := Color(1, 1, 1, 0.15)          # a tile's quiet edge

static var _skin: Theme


## Text in the game's pixel font (sizes snap to the font's 12 px grid). Coloured markup (player tags,
## coins, [color] parts) gets its colours too.
static func text(size: int, colour := Color.WHITE, words := "") -> Label:
	var l := Hud.pixel_label(size, colour)
	if words != "":
		l.text = words
		Hud.rich(l)  # (plain words stay a plain Label)
	return l


## A menu's heading: gold, centred.
static func heading(words: String, size := 48) -> Label:
	var l := Hud.pixel_label(size, HEAD_COLOR)
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A section's name inside a list ("Battle", "World 2").
static func section(words: String, size := 28) -> Label:
	var l := Hud.pixel_label(size, SECTION_COLOR)
	l.text = words
	return l


## The small line of help under a menu ("Stick: pick   Jump: choose").
static func hint(words: String, size := 20) -> Label:
	var l := Hud.pixel_label(size, HINT_COLOR)
	l.text = words
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## A button: the menus' pixel pill (wherever it's put), the pixel font. It never takes keyboard focus
## (Space / Enter belong to the players); on a phone it's thumb-sized with bigger words.
static func button(words: String, act := Callable(), size := 24) -> Button:
	var b := Button.new()
	b.text = words
	if words.validate_node_name().strip_edges() != "":
		b.name = words.validate_node_name()
	b.theme = skin()
	var phone := Session.phone_web()
	b.add_theme_font_size_override("font_size", size + 4 if phone else size)
	if phone:
		b.custom_minimum_size.y = THUMB_H
	b.focus_mode = Control.FOCUS_NONE
	if act.is_valid():
		b.pressed.connect(act)
	return b


## A framed panel (the theme's) named `node_name`, and the column inside it: [panel, column].
static func panel(node_name: String, gap := 10) -> Array:
	var p := PanelContainer.new()
	p.name = node_name
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	p.add_child(box)
	return [p, box]


## The menus' Theme (pill buttons, star sliders, framed panels), made once.
static func skin() -> Theme:
	if _skin == null:
		_skin = UiSkin.lobby_theme()
	return _skin


## A flat box: `bg`, an edge `width` px in `border`, rounded `radius`, `margin` inside.
static func box(bg: Color, border := Color.TRANSPARENT, width := 0, radius := 12, margin := 0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(width)
	st.set_corner_radius_all(radius)
	st.set_content_margin_all(margin)
	return st


## A panel in a flat box (a card, a tile, a slot): see box().
static func card(bg := TILE, border := LINE, width := 2, radius := 12, margin := 8) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, width, radius, margin))
	return p


## A progress bar: `value` of `most`, a `fill` colour on a dark track, `height` px.
static func bar(value: float, most: float, fill := HEAD_COLOR, height := 14.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = most
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_stylebox_override("fill", box(fill, Color.TRANSPARENT, 0, int(height * 0.4)))
	b.add_theme_stylebox_override("background", box(Color(0.18, 0.2, 0.3), Color.TRANSPARENT, 0, int(height * 0.4)))
	return b
