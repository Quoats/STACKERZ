class_name UiText extends Control

## Text in the game's colours (player tags, coins, hints, categories: Hud.colourize), drawn by itself.
##
## The one coloured-text piece every menu shares. It replaces a Label with a RichTextLabel laid over it:
## that pair parsed BBCode and laid itself out twice for every change, which made long menus drag in a
## browser. This keeps the words as coloured pieces, measures them once, and draws them with one
## draw_string each (the font keeps the shaped words, so a redraw is cheap).
##
## The static parts (parse / measure / draw_line) are what MenuPanel draws its rows with, so a row in the
## big menu and a little label look the same.

var font: Font:
	set(v):
		font = v
		_relayout()
var font_size := 24:
	set(v):
		font_size = v
		_relayout()
var color := Color.WHITE:   # the colour of anything not tinted
	set(v):
		color = v
		queue_redraw()
var align := HORIZONTAL_ALIGNMENT_LEFT:
	set(v):
		align = v
		queue_redraw()
var line_gap := 3.0:
	set(v):
		line_gap = v
		_relayout()

var markup := ""            # as given ([color=#..]..[/color] parts allowed)
var text := ""              # the words alone
var _lines: Array = []      # parse(): each line's [text, colour or null] pieces
var _widths: PackedFloat32Array = []
var _need := Vector2.ZERO


func _init(p_size := 24, p_color := Color.WHITE, p_font: Font = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font = p_font if p_font != null else Hud.toast_font()
	if p_font == null:
		Hud.sharp(self)
	font_size = p_size
	color = p_color


## Shows `m` (player tags and coins get their colours too). The same text again does nothing.
func set_markup(m: String) -> void:
	if m == markup and not _lines.is_empty():
		return
	markup = m
	_lines = parse(Hud.colourize(m))
	text = plain_of(_lines)
	_relayout()


func _relayout() -> void:
	if font == null:
		return
	_widths = measure(_lines, font, font_size)
	var w := 0.0
	for x in _widths:
		w = maxf(w, x)
	var lh := font.get_height(font_size)
	_need = Vector2(ceilf(w), ceilf(lh * _lines.size() + line_gap * maxf(_lines.size() - 1, 0)))
	update_minimum_size()
	queue_redraw()


func _get_minimum_size() -> Vector2:
	return _need


func _draw() -> void:
	if font == null:
		return
	var lh := font.get_height(font_size)
	var y := (size.y - _need.y) * 0.5
	for i in _lines.size():
		draw_line_at(self, _lines[i], _widths[i], font, font_size, color, align, Rect2(0.0, y, size.x, lh))
		y += lh + line_gap


# ---------------------------------------------------------------------------------------------
# Shared by everything that draws coloured text (MenuPanel's rows).

## `m` ([color=#rrggbb]..[/color], nested or not, and newlines) as lines of [text, Color or null] pieces
## (null: the text's own colour).
static func parse(m: String) -> Array:
	var lines: Array = [[]]
	var stack: Array = []
	var at := 0
	while at < m.length():
		var open := m.find("[color", at)
		var close := m.find("[/color]", at)
		var next := open if open >= 0 and (close < 0 or open < close) else close
		var chunk := m.substr(at) if next < 0 else m.substr(at, next - at)
		_add(lines, chunk, stack.back() if not stack.is_empty() else null)
		if next < 0:
			break
		if next == open:
			var end := m.find("]", open)
			if end < 0:
				_add(lines, m.substr(open), stack.back() if not stack.is_empty() else null)
				break
			var arg := m.substr(open + 6, end - open - 6).trim_prefix("=").strip_edges()
			stack.append(Color.from_string(arg, stack.back() if not stack.is_empty() else Color.WHITE))
			at = end + 1
		else:
			if not stack.is_empty():
				stack.pop_back()
			at = close + 8
	return lines


static func _add(lines: Array, chunk: String, colour: Variant) -> void:
	if chunk == "":
		return
	var parts := chunk.split("\n")
	for i in parts.size():
		if i > 0:
			lines.append([])
		if parts[i] != "":
			(lines.back() as Array).append([parts[i], colour])


## The words alone, lines joined by newlines.
static func plain_of(lines: Array) -> String:
	var out := PackedStringArray()
	for line: Array in lines:
		var s := ""
		for piece: Array in line:
			s += str(piece[0])
		out.append(s)
	return "\n".join(out)


## How wide each line is at `size`.
static func measure(lines: Array, f: Font, size: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(lines.size())
	for i in lines.size():
		out[i] = line_width(lines[i], f, size)
	return out


static func line_width(line: Array, f: Font, size: int) -> float:
	var w := 0.0
	for piece: Array in line:
		w += f.get_string_size(str(piece[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return w


## One line's pieces into `box` (one line tall), placed by `how` across it; returns where it ended.
static func draw_line_at(ci: CanvasItem, line: Array, width: float, f: Font, size: int, base: Color, how: int, box: Rect2) -> float:
	var x := box.position.x
	match how:
		HORIZONTAL_ALIGNMENT_CENTER:
			x += (box.size.x - width) * 0.5
		HORIZONTAL_ALIGNMENT_RIGHT:
			x += box.size.x - width
	return draw_pieces(ci, line, f, size, base, Vector2(x, box.position.y))


## The pieces from `at` (the line's top-left); returns the x they end at.
static func draw_pieces(ci: CanvasItem, line: Array, f: Font, size: int, base: Color, at: Vector2) -> float:
	var x := at.x
	var y := at.y + f.get_ascent(size)
	for piece: Array in line:
		var s := str(piece[0])
		var c: Variant = piece[1]
		var col: Color = base if c == null else Color(c as Color, base.a)
		ci.draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
		x += f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return x
