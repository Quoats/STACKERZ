class_name ClearScreen extends Control

## The screen at the end of a level (2D and 3D alike), a party game, a speedrun's level, or the last life: a card over the
## level you're standing in, which stays in view behind it. A ribbon with its name, the crowns, a tile with its own picture
## for everything counted, what's new (a pet, a sticker, a badge), everyone in finishing order, and a verse.
## World makes `data` (clear_data and the rest) and decides how long it stays; Hud.show_clear puts it up. Presentation only.
##   title, sub, tone ("clear" / "party" / "over"), crowns [bool x3] (none: no crowns), next, hold (seconds it stays)
##   tiles: [{icon: Callable or "clock", value, label, done, material: its picture's, if it has one}]      news: [{icon: Callable, or sticker: id, text, tint}]
##   rows: [{place, slot, color, name, note}]   rows_title         praise, verse

const TONES := {
	"clear": [Color("f2b632"), Color("a8641a"), Color("fff3c4")],   # [ribbon, its folds, its words]
	"party": [Color("a25cf0"), Color("5a2a9c"), Color("fdf0ff")],
	"over": [Color("c9404e"), Color("6d1a2a"), Color("ffe3e0")],
}
const PLACES := [Color("ffd23f"), Color("cfd8e6"), Color("d98e52")]
const CARD_W := 860.0      # the card's inside, with everyone under the rest
const SIDE_W := 560.0      # ...and the left half's, with everyone beside it
const SIDE_FROM := 4       # this many players or more go beside it
const STEP := 0.09         # one thing pops in after another

var data: Dictionary = {}
var _t := 0.0
var _card: PanelContainer
var _bar: ProgressBar
var _pops: Array = []      # [what, when]
var _live: Array = []      # [TextureRect, its picture (Callable)]: a 3D model's picture can come a moment later
var _ribbon: Ribbon
var _wide := true


func _init(p_data: Dictionary) -> void:
	name = "ClearScreen"
	data = p_data
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	_wide = size.x >= size.y * 1.15
	_build()
	resized.connect(_fit)
	_card.minimum_size_changed.connect(_fit)
	_fit()


func tone() -> Array:
	return TONES.get(str(data.get("tone", "clear")), TONES.clear)


func _build() -> void:
	_card = PanelContainer.new()
	_card.mouse_filter = MOUSE_FILTER_IGNORE
	var st := UiKit.box(UiKit.BG, (tone()[0] as Color).darkened(0.1), 4, 26, 26)
	st.content_margin_top = 64.0  # (the ribbon lies over its top edge)
	st.shadow_color = Color(0, 0, 0, 0.45)
	st.shadow_size = 18
	_card.add_theme_stylebox_override("panel", st)
	add_child(_card)
	var box := _column(16)
	_card.add_child(box)
	var rows: Array = data.get("rows", [])
	var beside := _wide and rows.size() >= SIDE_FROM and (not (data.get("tiles", []) as Array).is_empty() or data.has("crowns"))
	var wide := SIDE_W if beside else (CARD_W if _wide else 620.0)
	if str(data.get("sub", "")) != "":
		box.add_child(_words(str(data.sub), 28, UiKit.SUB_COLOR))
	var left := box
	var right := box
	if beside:
		var halves := HBoxContainer.new()
		halves.add_theme_constant_override("separation", 26)
		box.add_child(halves)
		left = _column(16)
		left.custom_minimum_size.x = SIDE_W
		left.alignment = BoxContainer.ALIGNMENT_CENTER
		halves.add_child(left)
		right = _column(10)
		right.alignment = BoxContainer.ALIGNMENT_CENTER
		halves.add_child(right)
	if data.has("crowns"):
		_crowns(left)
	_tiles(left, wide, 2 if beside or not _wide else 4)
	_news(left, wide)
	_players(right, rows, beside)
	for t: String in data.get("notes", []):
		box.add_child(_words(t, 26, Color.WHITE, wide))
	_verse(box)
	_footer(box)
	_ribbon = Ribbon.new(str(data.get("title", "")), tone())
	add_child(_ribbon)


static func _column(gap: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	return v


static func _words(text: String, px: int, colour: Color, wrap := 0.0) -> Label:
	var l := UiKit.text(px, colour, text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if wrap > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = wrap
	return l


func _pop(c: Control) -> void:
	_pops.append([c, 0.35 + _pops.size() * STEP])


func _picture(get_it: Callable, px: float) -> TextureRect:
	var t := Hud._icon(get_it.call(), px)
	HudArt.smooth(t)
	_live.append([t, get_it])
	return t


## The three crowns, big: a dark shape where one's still to find.
func _crowns(to: Control) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 22)
	var got: Array = data.crowns
	for i in 3:
		var crown := Catalog.fit_icon(Art.crown_icon(i + 1))
		var c := _picture(func() -> Texture2D: return crown, 124.0 if i == 1 else 100.0)
		c.name = "Crown%d" % i
		c.custom_minimum_size.y *= 0.82  # (they're wider than tall)
		c.size_flags_vertical = SIZE_SHRINK_END
		if not bool(got[i]):
			c.self_modulate = Color(0.16, 0.17, 0.27)
		row.add_child(c)
		_pop(c)
	to.add_child(row)


func _tiles(to: Control, wide: float, most: int) -> void:
	var tiles: Array = data.get("tiles", [])
	if tiles.is_empty():
		return
	var grid := GridContainer.new()
	grid.name = "Tiles"
	grid.columns = 3 if most > 3 and tiles.size() in [3, 5, 6] else mini(tiles.size(), most)
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	for side: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(side, 12)
	for t: Dictionary in tiles:
		var done := bool(t.get("done", false))
		var card := UiKit.card(Color(0.19, 0.15, 0.07) if done else UiKit.TILE, Color(1.0, 0.82, 0.3, 0.85) if done else UiKit.LINE, 3, 16, 10)
		card.custom_minimum_size.x = (wide - 12.0 * (grid.columns - 1)) / grid.columns
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		card.add_child(row)
		if t.icon is Callable:
			var pic := _picture(t.icon, 54.0)
			if t.has("material"):
				pic.material = t.material
			row.add_child(pic)
		else:
			var clock := Clock.new()
			clock.custom_minimum_size = Vector2(54, 54)
			row.add_child(clock)
		var col := _column(0)
		col.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(col)
		var v := Hud.number_label(34, Color(1.0, 0.9, 0.5) if done else Color.WHITE)
		v.text = str(t.value)
		col.add_child(v)
		col.add_child(UiKit.text(22, UiKit.SUB_COLOR, str(t.label)))
		grid.add_child(card)
		_pop(card)
	to.add_child(grid)


## What's new this time: each with its own picture.
func _news(to: Control, wide: float) -> void:
	for n: Dictionary in data.get("news", []):
		var card := UiKit.card(Color(0.08, 0.17, 0.14), Color(0.45, 0.95, 0.6, 0.7), 3, 16, 8)
		card.custom_minimum_size.x = wide
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		if n.has("sticker"):
			var holder := Control.new()
			holder.custom_minimum_size = Vector2(60, 60)
			var s := Stickers.make(str(n.sticker))
			s.scale = Vector2.ONE * (60.0 / Stickers.CELL)
			s.position = (holder.custom_minimum_size - s.size) * 0.5
			holder.add_child(s)
			row.add_child(holder)
		elif n.has("icon"):
			var pic := _picture(n.icon, 56.0)
			pic.self_modulate = n.get("tint", Color.WHITE)
			row.add_child(pic)
		var l := UiKit.text(26, Color(0.85, 1.0, 0.88), str(n.text))
		if l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x > wide - 110.0:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(l)
		to.add_child(card)
		_pop(card)


## Everyone, in order: their place, their own face, their name in their colour, and what they got.
func _players(to: Control, rows: Array, beside: bool) -> void:
	if rows.is_empty():
		return
	if str(data.get("rows_title", "")) != "":
		to.add_child(_words(str(data.rows_title), 24, UiKit.SECTION_COLOR))
	var grid := GridContainer.new()
	grid.name = "Players"
	var notes := rows.any(func(r: Dictionary) -> bool: return str(r.get("note", "")) != "")
	grid.columns = 1 if rows.size() <= (8 if beside else 3) else (2 if rows.size() <= 16 or not _wide else 3)
	grid.size_flags_horizontal = SIZE_SHRINK_CENTER
	for side: String in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(side, 8)
	var small := rows.size() > 8
	for r: Dictionary in rows:
		var place := int(r.place)
		var col: Color = PLACES[place - 1] if place <= 3 else Color(0.5, 0.55, 0.68)
		var card := UiKit.card(UiKit.TILE, Color(col, 0.85 if place <= 3 else 0.3), 3, 14, 4 if small else 7)
		card.custom_minimum_size.x = (380.0 if notes else 270.0) if small else (460.0 if notes else 340.0)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var badge := UiKit.card(col, Color.TRANSPARENT, 0, 20, 0)
		badge.custom_minimum_size = Vector2(38, 38)
		badge.size_flags_vertical = SIZE_SHRINK_CENTER
		var n := _words(str(place), 24, Color.WHITE)
		n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(n)
		row.add_child(badge)
		var slot := int(r.slot)
		var colour := int(r.color)
		row.add_child(_picture(func() -> Texture2D: return Hud.portrait(colour, slot), 40.0 if small else 50.0))
		var who := UiKit.text(26, Session.look_color(colour).lightened(0.3), str(r.name))
		who.clip_text = true
		who.size_flags_horizontal = SIZE_EXPAND_FILL
		who.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(who)
		if str(r.get("note", "")) != "":
			var note := UiKit.text(24, Color(1.0, 0.92, 0.6), str(r.note))
			note.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(note)
		grid.add_child(card)
		if rows.size() <= 8:
			_pop(card)
	to.add_child(grid)


func _verse(to: Control) -> void:
	if str(data.get("praise", "")) != "":
		to.add_child(_words(str(data.praise), 28, Color(1.0, 0.86, 0.42)))
	if str(data.get("verse", "")) != "":
		to.add_child(_words(str(data.verse), 24, Color(0.86, 0.91, 1.0)))


## What comes next, and a bar that runs out till it does.
func _footer(to: Control) -> void:
	var foot := _column(6)
	foot.size_flags_horizontal = SIZE_SHRINK_CENTER
	foot.add_child(_words(str(data.get("next", "")), 26, Color.WHITE))
	_bar = UiKit.bar(0.0, 1.0, tone()[0], 8.0)
	_bar.custom_minimum_size.x = 320.0
	_bar.visible = float(data.get("hold", 0.0)) > 0.0
	foot.add_child(_bar)
	to.add_child(foot)


## As big as it goes, in the middle; the ribbon over its top edge.
func _fit() -> void:
	if _card == null or _ribbon == null:
		return
	_card.size = _card.get_combined_minimum_size()
	var need := _card.size + Vector2(0, Ribbon.H * 0.5)
	need.x = maxf(need.x, _ribbon.wide() + 20.0)
	var k := minf(minf(size.x * 0.97 / need.x, size.y * 0.97 / need.y), 1.0)
	_card.scale = Vector2(k, k)
	_ribbon.scale = Vector2(k, k)
	var top := (size.y - need.y * k) * 0.5
	_card.position = Vector2((size.x - _card.size.x * k) * 0.5, top + Ribbon.H * 0.5 * k).round()
	_ribbon.size = Vector2(_ribbon.wide(), Ribbon.H)
	_ribbon.position = Vector2((size.x - _ribbon.size.x * k) * 0.5, top).round()


## The card and its ribbon on the screen (tests: all of it's in view).
func shown_rect() -> Rect2:
	return Rect2(_card.position, _card.size * _card.scale).merge(Rect2(_ribbon.position, _ribbon.size * _ribbon.scale))


## Every word on it, top to bottom (logs and tests).
func text() -> String:
	var out: PackedStringArray = [str(data.get("title", ""))]
	for l: Label in _card.find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


func _process(delta: float) -> void:
	_t += delta
	var open := clampf(_t / 0.3, 0.0, 1.0)
	modulate.a = open
	for p: Array in _pops:
		var c: Control = p[0]
		var u := clampf((_t - float(p[1])) / 0.28, 0.0, 1.0)
		if c.has_meta(&"popped"):
			continue
		if u >= 1.0:
			c.set_meta(&"popped", true)
			c.scale = Vector2.ONE
			c.modulate.a = 1.0
			continue
		c.pivot_offset = c.size * 0.5
		var s := 1.0 + 2.7 * pow(u - 1.0, 3.0) + 1.7 * pow(u - 1.0, 2.0)  # (a little past full size, and back)
		c.scale = Vector2.ONE * maxf(s, 0.01)
		c.modulate.a = minf(u * 3.0, 1.0)
	if Engine.get_process_frames() % 15 == 0:
		for l: Array in _live:
			(l[0] as TextureRect).texture = (l[1] as Callable).call()
	if _bar.visible:
		_bar.value = clampf(1.0 - _t / float(data.hold), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.07, 0.42))
	if str(data.get("tone", "clear")) == "over" or _ribbon == null:
		return
	var mid := Vector2(size.x * 0.5, _ribbon.position.y + Ribbon.H * 0.5)
	var far := size.length()
	var c := Color(tone()[0], 0.07)
	for i in 12:  # (rays turning slowly behind the card)
		var a := i * TAU / 12.0 + _t * 0.1
		draw_colored_polygon([mid, mid + Vector2.from_angle(a) * far, mid + Vector2.from_angle(a + TAU / 26.0) * far], c)


## The title on a ribbon with folded ends.
class Ribbon extends Control:
	const H := 104.0
	const PX := 54
	var _text := ""
	var _tone: Array

	func _init(text: String, tone: Array) -> void:
		_text = text
		_tone = tone
		mouse_filter = MOUSE_FILTER_IGNORE

	func wide() -> float:
		return maxf(Hud.toast_font().get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + 230.0, 560.0)

	func _draw() -> void:
		var w := size.x
		var main: Color = _tone[0]
		var fold: Color = _tone[1]
		var ink := Color(0.1, 0.06, 0.1)
		for side: float in [0.0, 1.0]:
			var d := 1.0 if side == 0.0 else -1.0
			var x := side * w
			_shape([Vector2(x, 30), Vector2(x + d * 92, 30), Vector2(x + d * 92, H), Vector2(x, H), Vector2(x + d * 30, (H + 30) * 0.5)], main.darkened(0.25), ink)
			_shape([Vector2(x + d * 58, 84), Vector2(x + d * 92, 84), Vector2(x + d * 92, H)], fold, ink)
		var band := UiKit.box(main, ink, 4, 10)
		draw_style_box(band, Rect2(56, 2, w - 112, 82))
		draw_rect(Rect2(66, 11, w - 132, 5), Color(1, 1, 1, 0.4))
		draw_rect(Rect2(66, 70, w - 132, 5), Color(fold, 0.55))
		NightPodium.words(self, _text, 64.0, 62.0, w - 128.0, float(PX), _tone[2])

	func _shape(pts: PackedVector2Array, col: Color, rim: Color) -> void:
		draw_colored_polygon(pts, col)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, rim, 4.0, true)


## A stopwatch.
class Clock extends Control:
	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.4
		var o := size * 0.5 + Vector2(0, r * 0.16)
		var ink := Color(0.1, 0.08, 0.16)
		draw_rect(Rect2(o.x - r * 0.18, o.y - r * 1.36, r * 0.36, r * 0.5), ink)
		draw_circle(o, r * 1.06, ink, true, -1.0, true)
		draw_circle(o, r * 0.9, Color("5fb7f5"), true, -1.0, true)
		draw_circle(o, r * 0.7, Color(0.97, 0.98, 1.0), true, -1.0, true)
		for i in 4:
			var d := Vector2.from_angle(i * PI * 0.5)
			draw_line(o + d * r * 0.52, o + d * r * 0.64, ink, r * 0.08, true)
		draw_line(o, o + Vector2(0, -r * 0.5), ink, r * 0.13, true)
		draw_line(o, o + Vector2(r * 0.34, r * 0.12), Color("e0455a"), r * 0.13, true)
		draw_circle(o, r * 0.1, ink, true, -1.0, true)
