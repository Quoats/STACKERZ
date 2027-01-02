class_name LevelCard extends VBoxContainer

## What the islands' card says about the place you're standing on (WorldMap._update_card): its number on a badge, its name, a
## boss's own sign, and under them your best time and the sprouts you've freed. `set_place` fills it.

const GOLD := Color("#ffd23a")
const BOSS := Color("#ff6a5a")
const TIME := Color("#8ad8ff")
const LEAF := Color("#8fe08a")
const SUB := Color("#aeb9d6")

static var _small: FontVariation

var _said := PackedStringArray()


func _init() -> void:
	name = "LevelCard"
	add_theme_constant_override("separation", 10)


## The small captions' font: the smooth one, a little bold and spaced out, so it sits apart from the pixel letters.
static func small_font() -> Font:
	if _small == null:
		_small = FontVariation.new()
		_small.base_font = ThemeDB.fallback_font
		_small.variation_embolden = 0.9
		_small.spacing_glyph = 2
	return _small


static func caption(words: String, colour := SUB, size := 17) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_override("font", small_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## `about`: number ("1-5"), boss, locked, solid (played in 3D; false: in 2D; left out: no icon), kind (a caption over the name), best (seconds), sprouts, more (small lines under it).
func set_place(title: String, about := {}) -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_said = PackedStringArray()
	var boss := bool(about.get("boss", false))
	var locked := bool(about.get("locked", false))
	if about.has("kind"):
		var k := caption(str(about.kind).to_upper())
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(k)
	var head := _row(14)
	if boss:
		var sign := MenuGlyph.new("boss", BOSS, 52.0)
		sign.name = "Boss"
		if locked:
			sign.modulate = Color(0.55, 0.55, 0.62)
		head.add_child(sign)
	if str(about.get("number", "")) != "":
		head.add_child(_badge(str(about.number), SUB if locked else (BOSS if boss else GOLD)))
	head.add_child(_words(title, 36, SUB if locked else (Color("#ffd9c8") if boss else Color.WHITE)))
	if about.has("solid"):
		head.add_child(_dims(bool(about.solid), locked))
	if locked:
		var shut := _row(8)
		shut.add_child(MenuGlyph.new("lock", GOLD, 30.0))
		shut.add_child(_words("Locked", 24, GOLD))
		return
	if about.has("best"):
		var line := Panel.new()
		line.custom_minimum_size = Vector2(0, 2)
		line.add_theme_stylebox_override("panel", UiKit.box(Color(1, 1, 1, 0.14), Color.TRANSPARENT, 0, 1))
		add_child(line)
		var stats := _row(34)
		_stat(stats, MenuGlyph.new("clock", TIME, 30.0), "BEST", Hud.format_time(float(about.best)), TIME)
		_stat(stats, Hud._icon(Hud.pet_icon_edged(0), 36), "SPROUTS", str(int(about.get("sprouts", 0))), LEAF)
	for more: String in about.get("more", []):
		_said.append(more)
		var l := caption(more)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)


## All its words (the tests read them).
func words() -> String:
	return " ".join(_said)


func _row(gap: int) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_theme_constant_override("separation", gap)
	add_child(r)
	return r


func _words(words: String, size: int, colour: Color) -> Label:
	_said.append(words)
	var l := UiKit.text(size, colour)
	l.text = words
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _badge(number: String, colour: Color) -> PanelContainer:
	var b := PanelContainer.new()
	var st := UiKit.box(colour.darkened(0.72), colour, 2, 10)
	st.content_margin_left = 12
	st.content_margin_right = 10
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	b.add_theme_stylebox_override("panel", st)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(_words(number, 24, colour.lightened(0.25)))
	return b


## A cube and "3D", or a flat picture and "2D": how most of it is played.
func _dims(solid: bool, locked: bool) -> HBoxContainer:
	var colour := Color("#c9a6ff") if solid else Color("#6fd6d0")
	var b := HBoxContainer.new()
	b.name = "Solid" if solid else "Flat"
	b.add_theme_constant_override("separation", 4)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(MenuGlyph.new("cube" if solid else "flat", colour, 32.0))
	b.add_child(_words("3D" if solid else "2D", 24, colour.lightened(0.15)))
	if locked:
		b.modulate = Color(0.6, 0.6, 0.66)
	return b


func _stat(row: HBoxContainer, sign: Control, what: String, value: String, colour: Color) -> void:
	var s := HBoxContainer.new()
	s.add_theme_constant_override("separation", 8)
	row.add_child(s)
	s.add_child(sign)
	_said.append(what)
	s.add_child(caption(what))
	s.add_child(_words(value, 24, colour))
