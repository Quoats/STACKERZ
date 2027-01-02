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
static var _shade: GradientTexture2D
static var _shields := {}  # team -> its picture


## Team `team`'s sign: a shield in its colour (pale and empty for no team), smooth, with the ink edge.
static func team_icon(team: int) -> Texture2D:
	if _shields.has(team):
		return _shields[team]
	const N := 56
	var c := Session.team_color(team)
	var rim := Session.team_edge(c) if c.get_luminance() < 0.2 else Color("#1f1420")
	var img := Image.create(N, N, true, Image.FORMAT_RGBA8)
	for y in N:
		for x in N:
			var sum := Color(0, 0, 0, 0)
			for k in 4:
				var p := Vector2(x + 0.25 + 0.5 * (k % 2), y + 0.25 + 0.5 * (k / 2)) / N * 2.0 - Vector2.ONE
				var half := 0.78 if p.y < 0.0 else 0.78 * sqrt(maxf(1.0 - pow(p.y / 0.94, 2.2), 0.0))  # (straight sides, then in to a point)
				var d := minf(half - absf(p.x), p.y + 0.86)
				if d <= 0.0:
					continue
				var q := rim
				if d > 0.13:
					q = c.lightened(0.22) if p.x < 0.0 else c.darkened(0.12)
					if team == 0 and d > 0.3:
						q = Color(0.12, 0.14, 0.22)  # (nobody's)
					elif d > 0.3 and absf(p.x) + absf(p.y + 0.12) < 0.34:
						q = c.lightened(0.7) if c.get_luminance() < 0.75 else c.darkened(0.45)
				sum += Color(q.r, q.g, q.b, 1.0) * 0.25
			if sum.a > 0.0:
				img.set_pixel(x, y, Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, sum.a))
	img.generate_mipmaps()
	_shields[team] = ImageTexture.create_from_image(img)
	return _shields[team]


## A soft dark glow to put behind a picture with no panel of its own: darkest in the middle and nothing at all by its
## edges, so there's never a line where it stops.
static func shade() -> GradientTexture2D:
	if _shade == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		g.colors = PackedColorArray([Color(0.03, 0.01, 0.06, 0.6), Color(0.03, 0.01, 0.06, 0.42), Color(0.03, 0.01, 0.06, 0.0)])
		_shade = GradientTexture2D.new()
		_shade.gradient = g
		_shade.width = 256
		_shade.height = 256
		_shade.fill = GradientTexture2D.FILL_RADIAL
		_shade.fill_from = Vector2(0.5, 0.5)
		_shade.fill_to = Vector2(0.5, 0.0)
	return _shade


## Text in the game's pixel font (sizes snap to the font's 12 px grid). Coloured markup (player tags,
## coins, [color] parts) gets its colours too.
## A player's colour as writing on a dark panel: the same colour, as light as it takes to read (a black one comes out grey).
static func readable(c: Color, least := 0.5) -> Color:
	var out := Color(c, 1.0)
	for i in 12:
		if out.get_luminance() >= least:
			break
		out = out.lightened(0.12)
	return out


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


## A flat rounded button: a sign (MenuGlyph, "" for none) in its `tint` and words, or just the sign. Greyed while it's
## disabled. Like button(): no keyboard focus, and thumb-sized on a phone.
static func pill(words: String, sign: String, tint: Color, act := Callable(), size := 24) -> Button:
	return Pill.new(words, sign, tint, act, size)


## Gives any button (a list to pick from, say) the pill() look: flat and rounded, in `tint`, `left` px before its words.
static func dress(b: Button, tint: Color, left := 16.0) -> void:
	for look: Array in [["normal", 0.8, 0.55, 2], ["hover", 0.66, 0.9, 2], ["pressed", 0.55, 1.0, 3], ["hover_pressed", 0.55, 1.0, 3], ["disabled", 0.88, 0.16, 2]]:
		var st := box(tint.darkened(look[1]), Color(tint, look[2]), look[3], 14, 7)
		st.content_margin_left = left
		st.content_margin_right = 16
		b.add_theme_stylebox_override(look[0], st)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, tint.lightened(0.55))
	b.add_theme_color_override("font_disabled_color", Color(tint.lightened(0.3), 0.35))


class Pill extends Button:
	const PAD := 16.0
	const SIGN := 30.0
	var tint := Color.WHITE
	var _sign: MenuGlyph

	func _init(words: String, sign: String, colour: Color, act: Callable, px: int) -> void:
		tint = colour
		text = words
		if words != "":
			name = words.validate_node_name()  # (PadNav finds its place on a redrawn page by this)
		focus_mode = FOCUS_NONE
		var phone := Session.phone_web()
		add_theme_font_override("font", Hud.toast_font())
		add_theme_font_size_override("font_size", px + 4 if phone else px)
		var only := words == "" and sign != ""
		if sign != "":
			_sign = MenuGlyph.new(sign, colour, SIGN)
			_sign.name = "Sign"
			_sign.set_anchors_preset(PRESET_CENTER if only else PRESET_CENTER_LEFT)
			_sign.offset_left = -SIGN * 0.5 if only else PAD - 4.0
			_sign.offset_right = _sign.offset_left + SIGN
			_sign.offset_top = -SIGN * 0.5
			_sign.offset_bottom = SIGN * 0.5
			add_child(_sign)
			alignment = HORIZONTAL_ALIGNMENT_CENTER
		custom_minimum_size = Vector2(58.0 if only else 0.0, THUMB_H if phone else 50.0)
		UiKit.dress(self, colour, PAD + (SIGN + 4.0 if sign != "" and not only else 0.0))
		if act.is_valid():
			pressed.connect(act)

	func _draw() -> void:
		if _sign != null:
			_sign.modulate.a = 0.35 if disabled else 1.0  # (drawn again whenever that changes)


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
