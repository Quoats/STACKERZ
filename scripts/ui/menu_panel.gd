class_name MenuPanel extends Control

## The big menu over the game (pause, Settings, the Shop, the island's houses, Course Clear...): a heading,
## its rows, small print, a picture by a row, and "more" marks when a long list scrolls.
##
## One control draws all of it. The menus before this were a Label per row with a RichTextLabel over each
## coloured one, inside containers, all re-measured whenever anything changed; a menu redrawn as its
## cursor moved (or every frame) was slow in a browser. Here a change is worked out with plain arithmetic
## on the measured words, then drawn: a cursor move is one redraw. Hud.show_panel is how the game uses it.

signal tapped(row: int, at: float)   # a row tapped / clicked: which line, and where across it (0..1)
var tapped_value := false            # ...and whether that row has a value to change (< value >)

const HEAD := 54        # the heading's text size (at full size)
const ROW := 34         # a row's
const NOTE := 22        # small print's
const MORE := 26        # the "more" marks'
const MARGIN := 36.0
const GAP := 14.0
const LIST_LEAST := 4   # a scrolling list shows this many, if the text can be made small enough
const PICK := Color(1.0, 0.85, 0.2)
const HEAD_COLOR := Color.GOLD
const RED := Color(1.0, 0.45, 0.4)
const RED_WASH := Color(0.8, 0.05, 0.05, 0.38)
const ICON := 1.15      # a row's picture, in lines of its text
const MORE_UP := "^   more   ^"
const MORE_DOWN := "v   more   v"

var room := Vector2(1000, 800)        # the most it may fill (Hud: clear of the player cards)
var note_color := Color(0.6, 0.78, 1.0)
var note_width := 1000.0              # small print wraps at this width
var min_scale := 0.45
var readable := 0.72                  # a long menu that would be smaller than this scrolls instead
var font: Font
var style: StyleBoxFlat

var k := 1.0                          # its text scale now
var scrolled := false                 # showing a window of a long list
var selected := -1
var layouts := 0                      # times laid out (a test counts them)
var _sig := 0
var _rows: Array = []                 # what's shown, top to bottom (see _row)
var _known := {}                       # a row as given -> what it parses to (_row)
var _marks := {}
var _icons: Array[TextureRect] = []   # (kept and reused: a picture per row that has one)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	font = Hud.toast_font()
	Hud.sharp(self)
	style = StyleBoxFlat.new()
	style.bg_color = UiKit.BG  # (solid: the world behind showed through the words)
	style.border_color = Color(0.36, 0.4, 0.58)
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	style.anti_aliasing = true


## Shows a menu: `lines` under `heading`, `selected` picked (-1: none), the first `notes` lines small
## print (never picked; they wrap). `icons`: line -> {texture, material, modulate, scale}, a picture before
## that row's words. `keep`: (lines at the top, lines at the bottom) that stay when a long list scrolls
## (the Shop's coins and tabs). Returns false if it's already showing just that.
func show_menu(heading: String, lines: Array, p_selected := -1, notes := 0, icons: Dictionary = {}, keep := Vector2i.ZERO) -> bool:
	var sig := [heading, lines, p_selected, notes, Hud.icons_key(icons), keep, room].hash()
	if sig == _sig and not _rows.is_empty():
		return false
	_sig = sig
	selected = p_selected
	layouts += 1
	var all: Array = [_row(-1, heading, HEAD, HEAD_COLOR, false, {})]
	for i in lines.size():
		var note := i < notes
		var base := note_color if note else (PICK if i == selected else Color.WHITE)
		var r := _row(i, str(lines[i]), NOTE if note else ROW, base, note, icons.get(i, {}) if not note else {})
		r.folds = not note and (i < keep.x or i >= lines.size() - keep.y) and i != selected and (r.icon as Dictionary).is_empty()  # (the words over and under a list)
		all.append(r)
	_fit(all, notes, keep)
	_place()
	return true


## The shown rows, for tests and anything that needs to know where a row is: {line, text, size, rect,
## icon (its rect, or none)}. `line` -1 is the heading, -2 a "more" mark.
func shown_rows() -> Array:
	var out := []
	for r: Dictionary in _rows:
		var d := {line = r.line, text = r.text, size = r.px, rect = r.rect}
		if r.icon_node != null:
			d.icon = (r.icon_node as TextureRect).get_rect()
			d.text_x = float(r.text_x)
		out.append(d)
	return out


## The words of line `i` as shown ("" if it isn't).
func row_text(i: int) -> String:
	for r: Dictionary in _rows:
		if int(r.line) == i:
			return str(r.text)
	return ""


# --- laying out ------------------------------------------------------------------------------

## A row as given: its words (picked: "> words <"), colour, red warning, picture; sized later.
func _row(line: int, markup: String, base_size: int, colour: Color, note: bool, icon: Dictionary) -> Dictionary:
	var red := line >= 0 and markup.begins_with(RebindPage.RED_MARK)
	if red:
		markup = markup.substr(RebindPage.RED_MARK.length())
		colour = RED
	var picked := line >= 0 and line == selected
	var key := "%d %s" % [base_size, markup]
	var known: Array = _known.get(key, [])
	if known.is_empty():  # (its words, colours and width, kept: the same rows come round again as the cursor moves)
		var p: Array = UiText.parse(Hud.colourize(markup))
		known = [p, UiText.plain_of(p), UiText.line_width(p[0], font, base_size) if p.size() == 1 else -1.0]
		if _known.size() > 400:
			_known.clear()
		_known[key] = known
	var parsed: Array = known[0]
	var words: String = known[1]
	return {line = line, markup = markup, parsed = parsed, words = words, base = base_size, colour = colour,
		note = note, folds = false, red = red, picked = picked, icon = icon, icon_node = null,
		text = ("> %s <" % words) if picked else words,
		ref_w = float(known[2]) if not note else -1.0,
		px = base_size, lines = parsed, widths = PackedFloat32Array(), w = 0.0, h = 0.0, rect = Rect2(), text_x = 0.0}


func _px(base: int, kk: float) -> int:
	return maxi(roundi(base * kk), 10)


## Sizes row `r` at scale `kk`: its text size, its lines (small print wrapped to `wrap`), width and height.
func _size_row(r: Dictionary, kk: float, wrap: float) -> void:
	var px := _px(int(r.base), kk)
	r.px = px
	if r.note:
		r.lines = _wrap(r.words, px, wrap)
	elif r.folds:
		r.lines = _fold(r.parsed, px, room.x - roundf(MARGIN * kk) * 2.0)
	else:
		r.lines = r.parsed
	r.widths = UiText.measure(r.lines, font, px)
	var w := 0.0
	for x in r.widths:
		w = maxf(w, x)
	if r.picked:
		w += _w("> ", px) + _w(" <", px)
	if not (r.icon as Dictionary).is_empty():
		w += _icon_room(px)
	r.w = w
	r.h = font.get_height(px) * (r.lines as Array).size() + (8.0 if r.red else 0.0)


## A quick guess at row `r`'s height and width at `kk` (no wrapping worked out: small print guessed).
func _guess(r: Dictionary, kk: float, wrap: float) -> Vector2:
	var px := _px(int(r.base), kk)
	if r.note:
		var full := _w(r.words, px)
		var n := maxi(ceili(full / maxf(wrap, 1.0) * 1.1), 1)
		return Vector2(minf(full, wrap), font.get_height(px) * n)
	if float(r.ref_w) < 0.0 or r.folds:
		_size_row(r, kk, wrap)
		return Vector2(r.w, r.h)
	var w := float(r.ref_w) * px / float(r.base)
	if r.picked:
		w += _w("> ", px) + _w(" <", px)
	if not (r.icon as Dictionary).is_empty():
		w += _icon_room(px)
	return Vector2(w, font.get_height(px) + (8.0 if r.red else 0.0))


func _need(rows: Array, kk: float, exact: bool) -> Vector2:
	var margin := roundf(MARGIN * kk)
	var wrap := minf(room.x - margin * 2.0, note_width)
	var h := margin * 2.0 + roundf(GAP * kk) * (rows.size() - 1)
	var w := 0.0
	for r: Dictionary in rows:
		var s: Vector2
		if exact:
			_size_row(r, kk, wrap)
			s = Vector2(r.w, r.h)
		else:
			if float(r.get("guess_k", 0.0)) != kk:  # (a long list asks for the same rows over and over as its window grows)
				r.guess_k = kk
				r.guess = _guess(r, kk, wrap)
			s = r.guess
		h += s.y
		w = maxf(w, s.x)
	return Vector2(w + margin * 2.0, h)


func _fits(n: Vector2) -> bool:
	return n.y <= room.y and n.x <= room.x


## The scale it's drawn at (as big as fits, down to min_scale), and which rows: a long list that would
## be too small to read scrolls instead, a window round the picked row.
func _fit(all: Array, notes: int, keep: Vector2i) -> void:
	var kk := 1.0
	if not _fits(_need(all, kk, false)):  # (the biggest step down that fits, found by halving)
		var lo := 0                        # (doesn't fit)
		var hi := ceili((1.0 - min_scale) / 0.02)
		while hi - lo > 1:
			var mid := (lo + hi) / 2
			if _fits(_need(all, 1.0 - 0.02 * mid, false)):
				hi = mid
			else:
				lo = mid
		kk = 1.0 - 0.02 * hi
	scrolled = false
	var count := all.size() - 1
	var rows := all
	if kk < readable and selected >= notes and count - notes > 3:
		kk = readable
		while kk > min_scale and _need(all, kk, false).x > room.x:  # (a wide row: narrower for it first, so it can't keep the others out)
			kk -= 0.02
		rows = _window(all, notes, keep, kk)
		while kk > min_scale and rows.size() < all.size() and _listed(rows, notes, keep, all.size() - 1) < LIST_LEAST:
			kk -= 0.02  # (a low screen: smaller, rather than a list of one or two)
			rows = _window(all, notes, keep, kk)
		scrolled = rows.size() < all.size()
	var n := _need(rows, kk, true)
	while kk > min_scale and not _fits(n):  # (the guess ran a little short)
		kk -= 0.02
		n = _need(rows, kk, true)
	k = kk
	_rows = rows
	custom_minimum_size = n  # (first: a size can't be less than the minimum it had)
	size = n


## How many rows of the list itself (not its heading, kept lines or "more" marks) are in `rows`.
static func _listed(rows: Array, notes: int, keep: Vector2i, count: int) -> int:
	var n := 0
	for r: Dictionary in rows:
		n += int(int(r.line) >= maxi(notes, keep.x) and int(r.line) < count - keep.y)
	return n


## The heading, the kept rows, and as many of the list round the picked row as fit, with a "more"
## mark above / below where there are more.
func _window(all: Array, notes: int, keep: Vector2i, kk: float) -> Array:
	var count := all.size() - 1
	var head := clampi(maxi(notes, keep.x), 0, count)
	var tail := clampi(keep.y, 0, count - head)
	var first := head                  # the list that scrolls: lines first .. last
	var last := count - 1 - tail
	if selected < first or selected > last:
		return all
	var up := _row(-2, MORE_UP, MORE, note_color, false, {})
	var down := _row(-2, MORE_DOWN, MORE, note_color, false, {})
	var lo := selected
	var hi := selected
	var built := func(a: int, b: int) -> Array:
		var out: Array = all.slice(0, 1 + first)
		if a > first:
			out.append(up)
		out.append_array(all.slice(1 + a, 2 + b))
		if b < last:
			out.append(down)
		out.append_array(all.slice(2 + last, all.size()))
		return out
	var grew := true
	while grew:  # one more row at a time, below then above, while it still fits
		grew = false
		for side in [1, -1]:
			var a: int = lo + (side if side < 0 else 0)
			var b: int = hi + (side if side > 0 else 0)
			if a < first or b > last:
				continue
			if _need(built.call(a, b), kk, false).y <= room.y:  # (fewer rows make it no narrower)
				lo = a
				hi = b
				grew = true
	return built.call(lo, hi)


func _wrap(words: String, px: int, width: float) -> Array:
	var out: Array = []
	var line := ""
	for word in words.split(" "):
		var tried := word if line == "" else line + " " + word
		if line != "" and _w(tried, px) > width:
			out.append([[line, null]])
			line = word
		else:
			line = tried
	out.append([[line, null]])
	return out


const APART := "     "  # (between the controls on a line of them: where it's folded, if that's enough)


## Coloured lines, folded where they're wider than `width`.
func _fold(lines: Array, px: int, width: float) -> Array:
	var out: Array = []
	for line: Array in lines:
		if UiText.line_width(line, font, px) <= width:
			out.append(line)
			continue
		if line.size() == 1 and str(line[0][0]).contains(APART):
			var parts := str(line[0][0]).split(APART, false)
			if not Array(parts).any(func(s: String) -> bool: return _w(s, px) > width):
				var row := ""
				for s in parts:
					var tried := s if row == "" else row + APART + s
					if row != "" and _w(tried, px) > width:
						out.append([[row, line[0][1]]])
						row = s
					else:
						row = tried
				out.append([[row, line[0][1]]])
				continue
		var now: Array = []
		var used := 0.0
		for piece: Array in line:
			var words := str(piece[0]).split(" ")
			for i in words.size():
				var word := words[i] + (" " if i < words.size() - 1 else "")
				var w := _w(word, px)
				if used > 0.0 and used + _w(words[i], px) > width:
					out.append(now)
					now = []
					used = 0.0
				if word != "" and not (word == " " and now.is_empty()):
					if not now.is_empty() and now.back()[1] == piece[1]:
						now.back()[0] += word
					else:
						now.append([word, piece[1]])
					used += w
		out.append(now)
	return out


func _w(s: String, px: int) -> float:
	if s.length() > 2:
		return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var key := "%d %s" % [px, s]  # (the picked row's marks, asked for at every size tried)
	if not _marks.has(key):
		_marks[key] = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return _marks[key]


## The room a row's picture takes before its words, and the gap after it.
func _icon_room(px: int) -> float:
	return px * ICON + px * 0.35


## Where each row sits now its size is known, and its picture.
func _place() -> void:
	var margin := roundf(MARGIN * k)
	var gap := roundf(GAP * k)
	var y := margin
	var used := 0
	for r: Dictionary in _rows:
		r.rect = Rect2(margin, y, size.x - margin * 2.0, r.h)
		r.text_x = margin + (size.x - margin * 2.0 - float(r.w)) * 0.5
		r.icon_node = null
		if not (r.icon as Dictionary).is_empty():
			var t := _icon_node(used)
			used += 1
			var px := int(r.px)
			var side := px * ICON
			var tall := side * float((r.icon as Dictionary).get("scale", 1.0))
			var lead := _w("> ", px) if r.picked else 0.0
			t.texture = (r.icon as Dictionary).get("texture")
			t.material = (r.icon as Dictionary).get("material")
			t.modulate = (r.icon as Dictionary).get("modulate", Color.WHITE)
			t.size = Vector2(side, tall)
			t.position = Vector2(float(r.text_x) + lead, y + (float(r.h) - tall) * 0.5)
			t.visible = true
			r.icon_node = t
		y += float(r.h) + gap
	for i in range(used, _icons.size()):
		_icons[i].visible = false
		_icons[i].texture = null
		_icons[i].material = null
	queue_redraw()


func _icon_node(i: int) -> TextureRect:
	while _icons.size() <= i:
		var t := TextureRect.new()
		t.name = "RowIcon%d" % _icons.size()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(t)
		_icons.append(t)
	return _icons[i]


# --- drawing and taps --------------------------------------------------------------------------

func _draw() -> void:
	draw_style_box(style, Rect2(Vector2.ZERO, size))
	for r: Dictionary in _rows:
		var px := int(r.px)
		var box: Rect2 = r.rect
		var colour: Color = r.colour
		var lh := font.get_height(px)
		var y := box.position.y
		if r.red:
			draw_rect(Rect2(box.position.x - 4.0, y, box.size.x + 8.0, box.size.y), RED_WASH)
			y += 4.0
		var lines: Array = r.lines
		if r.note or lines.size() > 1:  # (small print: each line centred on its own)
			for i in lines.size():
				UiText.draw_line_at(self, lines[i], (r.widths as PackedFloat32Array)[i], font, px, colour, HORIZONTAL_ALIGNMENT_CENTER, Rect2(box.position.x, y, box.size.x, lh))
				y += lh
			continue
		var x := float(r.text_x)
		if r.picked:
			x = UiText.draw_pieces(self, [["> ", null]], font, px, colour, Vector2(x, y))
		if r.icon_node != null:
			x += _icon_room(px)
		x = UiText.draw_pieces(self, lines[0] if not lines.is_empty() else [], font, px, colour, Vector2(x, y))
		if r.picked:
			UiText.draw_pieces(self, [[" <", null]], font, px, colour, Vector2(x, y))


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var gap := roundf(GAP * k)
	for r: Dictionary in _rows:
		if int(r.line) < 0 or r.note:
			continue
		var box: Rect2 = r.rect
		var band := Rect2(0.0, box.position.y - gap * 0.5, size.x, box.size.y + gap)
		if band.has_point(mb.position):
			accept_event()
			tapped_value = str(r.get("markup", "")).contains("<")
			tapped.emit(int(r.line), clampf((mb.position.x - box.position.x) / maxf(box.size.x, 1.0), 0.0, 1.0))
			return
