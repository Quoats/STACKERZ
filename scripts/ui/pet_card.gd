class_name PetCard extends VBoxContainer

## How far a pet's grown, the same everywhere it's shown: the inventory's Pets tab and the Pet Sanctuary's menu both put
## this under its picture. Its stage and level in the stage's colour, its XP, the eight stages as beads, and its power
## with the power's own sign.

const TREAT := Color("#ffb070")   # (the buttons' colours, wherever they are)
const BUDDY := Color("#ffd23a")
const CUDDLE := Color("#ff7aa8")
const FETCH := Color("#ff6a4a")
const COME := Color("#7ae08a")
const BYE := Color("#a8b4d8")

var level: Label
var bar: ProgressBar
var xp: Label
var steps: GrowSteps
var power: Dictionary          # (pill())
var _shown := Vector2i(-1, 0)  # (pet, level) shown last: a level gained pops


func _init() -> void:
	name = "PetCard"
	add_theme_constant_override("separation", 6)
	mouse_filter = MOUSE_FILTER_IGNORE
	level = UiKit.text(24, Color.WHITE)
	level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(level)
	bar = UiKit.bar(0, 1, Color("#7ae08a"), 16.0)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	xp = UiKit.text(20, UiKit.SUB_COLOR)
	xp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(xp)
	steps = GrowSteps.new()
	add_child(steps)
	power = pill("sniff", Color.WHITE)
	(power.label as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(power.label as Label).size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(power.box)


func show_pet(slot: int, v: int) -> void:
	var l := PetGrowth.level_of(slot, v)
	var at := PetGrowth.progress(slot, v)
	level.text = "%s  -  level %d" % [PetGrowth.STAGE_NAMES[PetGrowth.stage_at(l)], l]
	bar.max_value = at.y
	bar.value = at.x
	xp.text = "All grown up!" if l >= PetGrowth.MAX_LEVEL else "%d / %d XP   %s" % [at.x, at.y, PetGrowth.next_words(l)]
	var tint := PetGrowth.STAGE_COLOURS[PetGrowth.stage_at(l)]
	level.modulate = tint
	bar.modulate = tint
	steps.show_level(l)
	var kind := PetGrowth.perk_kind(v)
	(power.glyph as PetGlyph).kind = kind
	paint(power, PetGrowth.POWER_COLOURS[kind])
	power.label.text = "%s\n%s" % [PetGrowth.POWER_NAMES[kind], PetGrowth.power_size(kind, PetGrowth.stage_of(slot, v) + 1)]
	if _shown.x == v and l > _shown.y:
		level.pivot_offset = level.size * 0.5
		level.scale = Vector2(1.3, 1.3)
		level.create_tween().tween_property(level, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_shown = Vector2i(v, l)


## A rounded tile with a sign and some words: {box, glyph, label, style}. Every pet button and fact is one of these.
static func pill(kind: String, colour: Color, words := "", size := 20, px := 30.0) -> Dictionary:
	var box := PanelContainer.new()
	var st := UiKit.box(UiKit.TILE, colour, 2, 14, 9)
	box.add_theme_stylebox_override("panel", st)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(row)
	var g := PetGlyph.new(kind, colour, px)
	row.add_child(g)
	var l := UiKit.text(size, colour.lightened(0.55))
	l.text = words
	l.size_flags_vertical = SIZE_SHRINK_CENTER
	l.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(l)
	var out := {box = box, glyph = g, label = l, style = st}
	paint(out, colour)
	return out


## A pill in `colour`; `picked`: the cursor's on it.
static func paint(p: Dictionary, colour: Color, picked := false) -> void:
	var st: StyleBoxFlat = p.style
	st.border_color = Color.GOLD if picked else Color(colour, 0.55)
	st.set_border_width_all(4 if picked else 2)
	st.set_content_margin_all(7 if picked else 9)
	st.bg_color = colour.darkened(0.55) if picked else colour.darkened(0.82)
	(p.glyph as PetGlyph).tint = colour
	(p.label as Label).add_theme_color_override("font_color", Color.WHITE if picked else colour.lightened(0.55))


## Growing up as a row of beads, one a stage, each in its colour once it's reached, the way to the next filling up.
class GrowSteps extends Control:
	var level := 0

	func _init() -> void:
		custom_minimum_size = Vector2(240, 30)
		mouse_filter = MOUSE_FILTER_IGNORE

	func show_level(l: int) -> void:
		if l != level:
			level = l
			queue_redraw()

	func _draw() -> void:
		var n := PetGrowth.STAGE_FROM.size()
		var y := size.y * 0.5
		var gap := (size.x - 40.0) / (n - 1)
		for i in n - 1:
			var a := Vector2(20.0 + gap * i, y)
			var from := PetGrowth.STAGE_FROM[i]
			var k := clampf(float(level - from) / (PetGrowth.STAGE_FROM[i + 1] - from), 0.0, 1.0)
			draw_line(a, a + Vector2(gap, 0), Color(1, 1, 1, 0.16), 6.0, true)
			if k > 0.0:
				draw_line(a, a + Vector2(gap * k, 0), PetGrowth.STAGE_COLOURS[i], 6.0, true)
		for i in n:
			var at := Vector2(20.0 + gap * i, y)
			var got := level >= PetGrowth.STAGE_FROM[i]
			draw_circle(at, 11.0, Color("#1f1420"), true, -1.0, true)
			draw_circle(at, 8.6, PetGrowth.STAGE_COLOURS[i] if got else Color(0.25, 0.27, 0.36), true, -1.0, true)
			if got:
				draw_circle(at + Vector2(-3, -3), 2.6, Color(1, 1, 1, 0.75), true, -1.0, true)
