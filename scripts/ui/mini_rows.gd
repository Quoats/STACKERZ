class_name MiniRows extends Control

## The rows of a MiniMenu, drawn by one control: a cursor move is one redraw, not a row of UiTexts
## freed and made again. A row with a picture ("Hat   < Ball Cap >") shows the picture first, then
## its name and value: "[cap] : Hat < Ball Cap >" (the cursor's ">" stays outside it). (Like MenuPanel, for the little menus.)

signal tapped(line: int, at: float)   # a row tapped: which line of the page, and where across it (0..1)

const GAP := 2.0
const ICON_GAP := 6.0
const WORD_GAP := 0.5                 # a space between a row's name and value, of the text's size

var font: Font
var px := 24
var _rows: Array = []                 # {line, parsed, widths, colour, icon, name, value, w, h, y, x, icon_node}
var _icons: Array[TextureRect] = []
var _need := Vector2.ZERO
var layouts := 0


func _init(p_px := 24) -> void:
	px = p_px
	font = Hud.toast_font()
	Hud.sharp(self)
	mouse_filter = Control.MOUSE_FILTER_STOP


## `rows`: {line, text (markup), colour, icon ({} or {texture, material, modulate, scale})}.
func set_rows(rows: Array) -> void:
	layouts += 1
	_rows.clear()
	var lh := font.get_height(px)
	var y := 0.0
	var w := 0.0
	var used := 0
	for d: Dictionary in rows:
		var text := str(d.text)
		var icon: Dictionary = d.get("icon", {})
		var r := {line = int(d.line), colour = d.colour, icon_node = null, y = y, h = lh}
		if not icon.is_empty() and icon.get("texture") != null and text.contains("   "):
			var cut := text.find("   ")
			var named := text.substr(0, cut)
			var cursor := named.begins_with("> ")
			r.lead = UiText.parse(">")[0] if cursor else []
			r.lead_w = (UiText.line_width(r.lead, font, px) + px * WORD_GAP) if cursor else 0.0
			r.name = UiText.parse(Hud.colourize(": " + named.trim_prefix("> ")))[0]
			r.value = UiText.parse(Hud.colourize(text.substr(cut + 3)))[0]
			var side := px * 1.4
			var tall := side * float(icon.get("scale", 1.0))
			r.name_w = UiText.line_width(r.name, font, px)
			r.value_w = UiText.line_width(r.value, font, px)
			r.w = float(r.lead_w) + side + ICON_GAP + float(r.name_w) + px * WORD_GAP + float(r.value_w)
			r.h = maxf(lh, tall)
			var t := _icon_node(used)
			used += 1
			t.texture = icon.texture
			t.material = icon.get("material")
			t.modulate = icon.get("modulate", Color.WHITE)
			t.size = Vector2(side, tall)
			t.visible = true
			r.icon_node = t
		else:
			r.parsed = UiText.parse(Hud.colourize(text))
			r.widths = UiText.measure(r.parsed, font, px)
			var ww := 0.0
			for x in r.widths:
				ww = maxf(ww, x)
			r.w = ww
			r.h = lh * (r.parsed as Array).size()
		w = maxf(w, float(r.w))
		y += float(r.h) + GAP
		_rows.append(r)
	for i in range(used, _icons.size()):
		_icons[i].visible = false
		_icons[i].texture = null
		_icons[i].material = null
	_need = Vector2(ceilf(w), ceilf(maxf(y - GAP, 0.0)))
	update_minimum_size()
	_place()


func _get_minimum_size() -> Vector2:
	return _need


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place()


func _place() -> void:
	for r: Dictionary in _rows:
		r.x = (size.x - float(r.w)) * 0.5
		if r.icon_node != null:
			var t: TextureRect = r.icon_node
			t.position = Vector2(float(r.x) + float(r.lead_w), float(r.y) + (float(r.h) - t.size.y) * 0.5)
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


func _draw() -> void:
	var lh := font.get_height(px)
	for r: Dictionary in _rows:
		var colour: Color = r.colour
		if r.icon_node != null:
			var ty := float(r.y) + (float(r.h) - lh) * 0.5
			if float(r.lead_w) > 0.0:
				UiText.draw_pieces(self, r.lead, font, px, colour, Vector2(float(r.x), ty))
			var nx := float(r.x) + float(r.lead_w) + (r.icon_node as TextureRect).size.x + ICON_GAP
			UiText.draw_pieces(self, r.name, font, px, colour, Vector2(nx, ty))
			UiText.draw_pieces(self, r.value, font, px, colour, Vector2(nx + float(r.name_w) + px * WORD_GAP, ty))
			continue
		var y := float(r.y)
		var lines: Array = r.parsed
		for i in lines.size():
			UiText.draw_line_at(self, lines[i], (r.widths as PackedFloat32Array)[i], font, px, colour, HORIZONTAL_ALIGNMENT_CENTER, Rect2(0.0, y, size.x, lh))
			y += lh


## What's shown, top to bottom: {line, icon (true if it has a picture)}.
func shown_rows() -> Array:
	var out := []
	for r: Dictionary in _rows:
		out.append({line = int(r.line), icon = r.icon_node != null, rect = Rect2(0.0, float(r.y), size.x, float(r.h))})
	return out


func _gui_input(e: InputEvent) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	for r: Dictionary in _rows:
		if mb.position.y >= float(r.y) - GAP and mb.position.y < float(r.y) + float(r.h) + GAP:
			accept_event()
			tapped.emit(int(r.line), clampf(mb.position.x / maxf(size.x, 1.0), 0.0, 1.0))  # (across the whole row, as before)
			return
