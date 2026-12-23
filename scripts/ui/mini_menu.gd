class_name MiniMenu extends PanelContainer

## A little menu that pops up out of one player's HUD card, so the game doesn't stop
## for everyone: only that player does (MiniPause blanks their input). It grows up
## from the card in the player's colour, joined to it, and shows a few rows at a time.
## Holding the button that opened it fills a ring over a second or so, and when the
## ring's full the host opens the big menu instead (`full_menu`).

signal picked(row: int)               # Jump / Grab on a row
signal adjusted(row: int, dir: int)   # left / right on a row
signal closed                         # Back, or the opening button again
signal full_menu                      # the ring filled

const MAX_ROWS := 7
const MORE_UP := -3     # the rows' line for the tappable "more" marks (touch)
const MORE_DOWN := -4
const HOLD_SHOW := 0.25   # the ring shows after this long held...
const HOLD_FULL := 1.2    # ...and the big menu opens at this...
const HOLD_FULL_WEB := 0.8  # ...sooner in a browser (holding Esc ~2 s there leaves fullscreen)
const POP_TIME := 0.18
const MIN_WIDTH := 300.0
const MIN_SCALE := 0.7    # (never smaller than this, so it can still be read in a group of twelve)
const MAX_SCALE := 1.6    # (a lone player's card is big, and so is this)
const BORDER := 6
const ROW := 24
const NOTE_COLOR := Color(0.6, 0.78, 1.0)

var slot := 0
var sel := 0
var title := ""
var lines: Array = []
var icons: Dictionary = {}  # row -> its little picture (see set_page)
var hold_button := InputFrame.PAUSE
var device := -100000       # whose it is (taps on its rows press for this device: Hud.tap_steps)
var full_ok := true
var _hud  # the Hud
var _title: Label
var _rows: MiniRows
var _ring: Ring
var _note: Label
var _style: StyleBoxFlat
var _color := Color.WHITE  # the player's colour it's drawn in (followed live: see _process)
var _team_shown := 0       # teams on: the team ring drawn round it, as round the player's HUD card (0: none)
var _hold := 0.0
var _axis := 0
var _side := 0
var _pop := 0.0
var _closing := false
var crowd := 1.0            # how much smaller everyone's menus are when too many are open to fit (MiniPause)
var target_center := NAN    # where MiniPause wants its middle, so open menus don't cover each other
var _center := NAN
var _crowd_now := 1.0
var part := Rect2()         # splitscreen: its player's part of the screen, which it keeps to (none: the whole screen)
var _down := false          # P7 to P12 have their cards along the top, so theirs hangs down


class Ring extends Control:
	var value := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 4.0
		draw_arc(c, r, 0.0, TAU, 32, Color(1, 1, 1, 0.25), 5.0)
		if value > 0.0:
			draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * value, 32, Color(1.0, 0.85, 0.2), 5.0)


func _init(p_hud, p_slot: int, p_color: Color, p_hold: int, p_full_ok: bool) -> void:
	_hud = p_hud
	slot = p_slot
	hold_button = p_hold
	full_ok = p_full_ok
	name = "MiniMenu%d" % p_slot
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.04, 0.05, 0.1, 0.72)  # (see-through: the world shows behind it; the text is outlined)
	_style.shadow_size = 12
	_style.set_content_margin_all(12)
	_set_direction(_from_top())
	add_theme_stylebox_override("panel", _style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	add_child(box)
	var head := HBoxContainer.new()
	_title = Hud.pixel_label(ROW, p_color.lightened(0.45))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	set_color(p_color)
	_ring = Ring.new()
	_ring.modulate.a = 0.0
	head.add_child(_ring)
	box.add_child(head)
	_rows = MiniRows.new(ROW)  # (every row drawn by one control: a cursor move is one redraw)
	_rows.tapped.connect(func(i: int, at: float) -> void:
		if i == MORE_UP or i == MORE_DOWN:  # (a "more" mark: a page further along, nothing chosen)
			var to := clampi(sel + (MAX_ROWS - 1) * (-1 if i == MORE_UP else 1), 0, lines.size() - 1)
			InputHub.touch_menu(Hud.tap_device(device), Hud.tap_steps(to, sel, 0.5, false))
			return
		InputHub.touch_menu(Hud.tap_device(device), Hud.tap_steps(i, sel, at, not str(lines[i]).contains("<"))))
	box.add_child(_rows)
	_note = Hud.pixel_label(ROW, NOTE_COLOR)
	_note.add_theme_font_size_override("font_size", 16)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.visible = p_full_ok
	_note.text = "Hold for the full menu"
	box.add_child(_note)
	modulate.a = 0.0
	scale = Vector2(1.0, 0.0)


## Shows a page: a title, its rows and which is picked (a few rows around it at a time).
## `icons` (optional): row -> {texture, material, modulate}, drawn small before the row's name ("[cap] : Hat < Ball Cap >")
## ("Hat   < Ball Cap >": the name is before the three spaces).
func set_page(p_title: String, p_lines: Array, p_sel: int, p_icons: Dictionary = {}) -> void:
	lines = p_lines
	icons = p_icons
	sel = clampi(p_sel, 0, maxi(lines.size() - 1, 0))
	title = p_title
	var first := clampi(sel - MAX_ROWS / 2, 0, maxi(lines.size() - MAX_ROWS, 0))
	var rows: Array = []
	var touch := TouchPad.active()  # (a finger can't scroll with a stick: tappable "more" marks at the ends)
	if touch and first > 0:
		rows.append({line = MORE_UP, text = "^  more  ^", colour = NOTE_COLOR})
	for i in range(first, mini(first + MAX_ROWS, lines.size())):
		rows.append({line = i, text = ("> %s <" % lines[i]) if i == sel else str(lines[i]),
			colour = Color(1.0, 0.85, 0.2) if i == sel else Color.WHITE, icon = icons.get(i, {})})
	if touch and first + MAX_ROWS < lines.size():
		rows.append({line = MORE_DOWN, text = "v  more  v", colour = NOTE_COLOR})
	_rows.set_rows(rows)
	_title.text = title if lines.size() <= MAX_ROWS else "%s  %d/%d" % [title, sel + 1, lines.size()]
	Hud.rich(_title)  # (P1 in their colour)
	reset_size()


## The small line under the rows ("" for the usual: "Hold for the full menu", where there's one).
func set_note(text: String) -> void:
	var hold := "Hold for the full menu" if full_ok else ""
	_note.text = text + ("\n" + hold if text != "" and hold != "" else hold if text == "" else "")
	_note.visible = _note.text != ""


## One tick of this player's input. (The host blanks it for the game afterwards.)
static func hold_full() -> float:
	return HOLD_FULL_WEB if OS.has_feature("web") else HOLD_FULL


func nav(f: InputFrame, dt: float) -> void:
	if _closing:
		return
	if f.just(hold_button) or f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE):
		closed.emit()
		return
	if full_ok and f.is_held(hold_button):
		_hold += dt
	else:
		_hold = 0.0
	_ring.value = clampf((_hold - HOLD_SHOW) / (hold_full() - HOLD_SHOW), 0.0, 1.0)
	_ring.modulate.a = 1.0 if _hold > HOLD_SHOW else 0.0
	_ring.queue_redraw()
	if _hold >= hold_full():
		_hold = 0.0
		full_menu.emit()
		return
	var dir := signi(roundi(f.move_y))
	var moved := dir != 0 and dir != _axis
	if moved and not lines.is_empty():
		sel = wrapi(sel + dir, 0, lines.size())
		set_page(title, lines, sel, icons)  # (the same pictures: moving the cursor doesn't change what's worn)
		if visible:
			Sfx.play(&"ui_move")
	_axis = dir
	var side := signi(roundi(f.move_x))
	if side != 0 and side != _side:
		adjusted.emit(sel, side)
	_side = side
	# (On a keyboard W is Up and Jump both: a press that moved the cursor doesn't also pick.)
	if not moved and (f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB)):
		picked.emit(sel)


## The player's colour: the border, its glow and the title. (Changing colour in the menu
## itself recolours it at once.)
func set_color(c: Color) -> void:
	_color = c
	_style.border_color = c
	_style.shadow_color = Color(c, 0.55)  # (a glow in their colour)
	if _title != null:
		_title.add_theme_color_override("font_color", c.lightened(0.45))
		var r := _title.get_node_or_null("Rich") as UiText  # (the coloured copy drawn over it: it had kept the old colour)
		if r != null:
			r.color = c.lightened(0.45)


## Hangs down from a card along the top, or grows up from one along the bottom.
func _set_direction(down: bool) -> void:
	_down = down
	_style.set_border_width_all(BORDER)
	_style.set_corner_radius_all(0)
	if down:
		_style.border_width_top = 0  # (it runs on into the card above it)
		_style.corner_radius_bottom_left = 14
		_style.corner_radius_bottom_right = 14
	else:
		_style.border_width_bottom = 0  # (it runs on into the card below it)
		_style.corner_radius_top_left = 14
		_style.corner_radius_top_right = 14


## Folds back into the card.
func dismiss() -> void:
	_closing = true


func _process(dt: float) -> void:
	_pop = clampf(_pop + dt / POP_TIME * (-1.0 if _closing else 1.0), 0.0, 1.0)
	if _closing and _pop <= 0.0:
		queue_free()
		return
	# As big as the card is: the cards shrink to fit a big group, and so does this (to a point).
	var card: Rect2 = _hud.mini_anchor(slot)
	var now_color := Session.look_color(Session.color_index_of(slot))
	if not now_color.is_equal_approx(_color):
		set_color(now_color)
	var team := Session.team_of(slot) if Session.teams_on() else 0
	if team != _team_shown:
		_team_shown = team
		queue_redraw()
	if _from_top() != _down:  # (the rows were rebalanced under it)
		_set_direction(not _down)
	var k := card_scale()
	custom_minimum_size.x = maxf(card.size.x / k, MIN_WIDTH)
	_crowd_now = lerpf(_crowd_now, crowd, 1.0 - exp(-12.0 * dt))
	var ks := k * _crowd_now
	var want := desired_center() if is_nan(target_center) else target_center
	_center = want if is_nan(_center) else lerpf(_center, want, 1.0 - exp(-14.0 * dt))  # (it slides aside)
	if _down:  # (its top edge on the card's bottom, and it drops from there)
		position = Vector2(_center - size.x * 0.5, card.end.y - 3.0)
		pivot_offset = Vector2(size.x * 0.5, 0.0)
	else:  # (its bottom edge on the card's top, and it grows up from there)
		position = Vector2(_center - size.x * 0.5, card.position.y + 3.0 - size.y)
		pivot_offset = Vector2(size.x * 0.5, size.y)
	var pop := smoothstep(0.0, 1.0, _pop)
	scale = Vector2(ks, ks * pop)
	modulate.a = minf(pop * 2.0, 1.0)


## Teams on: the soft ring in the team's colour just outside it, the same as round the HUD card.
func _draw() -> void:
	if _team_shown <= 0:
		return
	var c := Session.team_color(_team_shown)
	var dark := Session.team_edge(c) == Color.WHITE  # (a black team: a pale line outside it)
	for ring: Array in [[9.0, 4, 0.3], [5.0, 3, 0.95]]:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.anti_aliasing = true
		sb.border_color = Color(1.0, 1.0, 1.0, 0.6) if dark and ring[1] == 4 else Color(c.r, c.g, c.b, ring[2])
		sb.set_border_width_all(ring[1])
		sb.set_corner_radius_all(12 + int(ring[0]))
		sb.set_expand_margin_all(ring[0])
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


## How big the card is drawn (never below MIN_SCALE).
func card_scale() -> float:
	var k := clampf(_hud.mini_scale(slot), MIN_SCALE, MAX_SCALE)
	if part.has_area() and size.x > 1.0 and size.y > 1.0:  # (no wider than its part, no taller than the room there)
		var card: Rect2 = _hud.mini_anchor(slot)
		var room := part.end.y - card.end.y if _down else card.position.y - part.position.y
		k = minf(k, minf((part.size.x - 12.0) / size.x, maxf(room - 4.0, 80.0) / size.y))
	return k


## Does it hang down from its card? In a part of its own: whichever way there's more room.
func _from_top() -> bool:
	if not part.has_area():
		return _hud.mini_from_top(slot)
	var card: Rect2 = _hud.mini_anchor(slot)
	return part.end.y - card.end.y > card.position.y - part.position.y


## Full size on screen at crowd scale `f` (what MiniPause lays out with).
func footprint(f: float) -> Vector2:
	return size * card_scale() * f


## Straight over its card, kept on screen.
func desired_center(f := -1.0) -> float:
	var half := footprint(crowd if f < 0.0 else f).x * 0.5
	var area := part if part.has_area() else Rect2(Vector2.ZERO, _hud.mini_screen())
	var least := area.position.x + half + 4.0
	return clampf(_hud.mini_anchor(slot).get_center().x, least, maxf(area.end.x - half - 4.0, least))


## Where the top of it is, and its bottom (on the card), at crowd scale `f`.
func band(f: float) -> Vector2:
	var card: Rect2 = _hud.mini_anchor(slot)
	if _down:
		var top := card.end.y - 3.0
		return Vector2(top, top + footprint(f).y)
	var bottom := card.position.y + 3.0
	return Vector2(bottom - footprint(f).y, bottom)


## Where it is on screen, as drawn.
func visual_rect() -> Rect2:
	var w := size.x * scale.x
	var h := size.y * scale.y
	return Rect2(position.x + size.x * 0.5 - w * 0.5, position.y if _down else position.y + size.y - h, w, h)
