class_name SpeechBubble extends Sprite3D

## A chat bubble over an NPC's head on the islands and in 3D levels (a guide's words): a white rounded box with
## a dark outline and a tail pointing down at whoever's talking, the text wrapped to a narrow column so it stays
## small. Drawn once into its own little SubViewport (a Control: PanelContainer + Label + the tail) and shown on
## a billboard; it only redraws when its text changes. Presentation only.

const HEAD := 1.75          # its tail's tip sits this far over the NPC's feet (just over its head)
const WRAP := 420.0         # the text's column, in the bubble's pixels
const FONT_SIZE := 30
const PIXEL := 0.0105       # map units per bubble pixel
const TAIL_H := 22.0
const MARGIN := Vector2(22, 14)
const TAIL_W := 30.0
const INK := Color(0.09, 0.08, 0.14)
const PAPER := Color(1.0, 0.99, 0.95)

var _vp: SubViewport
var _panel: Panel
var _label: Label
var _tail: Polygon2D
var _tail_line: Line2D
var _text := ""


func _init(text := "") -> void:
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pixel_size = PIXEL
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	no_depth_test = false
	render_priority = 2
	centered = true
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.size = Vector2i(8, 8)
	add_child(_vp)
	_panel = Panel.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PAPER
	st.border_color = INK
	st.set_border_width_all(4)
	st.set_corner_radius_all(22)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 14
	st.content_margin_bottom = 14
	st.anti_aliasing = true
	_panel.add_theme_stylebox_override("panel", st)
	_vp.add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", INK)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP  # (its box fits its words: new ones never sit low in the old one's)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vp.add_child(_label)
	_tail = Polygon2D.new()
	_tail.color = PAPER
	_vp.add_child(_tail)
	_tail_line = Line2D.new()
	_tail_line.width = 4.0
	_tail_line.default_color = INK
	_tail_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_vp.add_child(_tail_line)
	set_text(text)


func set_text(text: String) -> void:
	if text == _text and texture != null:
		return
	_text = text
	_label.text = text
	# measured by hand (a container's layout isn't there yet on the first frame): each line as wide as it
	# needs, up to the column; past that it wraps
	var font := _label.get_theme_font("font")
	var widest := 0.0
	for line in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	var col := minf(ceilf(widest) + 4.0, WRAP)
	var text_size := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, col, FONT_SIZE, -1,
		TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	var box := Vector2(col + MARGIN.x * 2.0, ceilf(text_size.y) + MARGIN.y * 2.0)
	_panel.position = Vector2(4, 4)
	_panel.size = box
	_label.position = Vector2(4, 4) + MARGIN
	_label.size = Vector2(col, ceilf(text_size.y))
	var w := ceilf(box.x) + 8.0
	var h := ceilf(box.y) + TAIL_H + 8.0
	# the tail: down from the middle of the box's bottom edge (over the border, so the box has no line there)
	var mid := 4.0 + box.x * 0.5
	var base := 4.0 + box.y - 4.0
	_tail.polygon = PackedVector2Array([Vector2(mid - TAIL_W * 0.5, base - 1), Vector2(mid + TAIL_W * 0.5, base - 1),
		Vector2(mid + 2.0, base + TAIL_H), Vector2(mid - 2.0, base + TAIL_H)])
	_tail_line.points = PackedVector2Array([Vector2(mid - TAIL_W * 0.5, base + 1), Vector2(mid - 2.0, base + TAIL_H),
		Vector2(mid + 2.0, base + TAIL_H), Vector2(mid + TAIL_W * 0.5, base + 1)])
	_vp.size = Vector2i(int(w), int(h))
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	texture = _vp.get_texture()
	# stood on its tail's tip: the sprite's middle is half its height up
	offset = Vector2(0, h * 0.5)

