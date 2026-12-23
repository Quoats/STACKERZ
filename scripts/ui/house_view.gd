class_name HouseView extends Control

## The screens of Lucky Slots, the item stand and the 1-UP house (MapMenus.Slots, Chests, Lives): a slot machine with
## its reels, lever and chasing lights; nine chests that open, shut and shuffle; cards turned over till three match.
## The menu holds everything that matters (the same on every machine online); this only draws it, at its own pace.
## Tapping a chest, a card or the machine is the same as walking the cursor there and pressing Jump.

const SIZE := Vector2(1240, 880)
const INK := Color(0.12, 0.07, 0.13)
const GOLD := Color(1.0, 0.82, 0.3)
const CREAM := Color(1.0, 0.96, 0.84)

var menu: MapMenus.House
var _t := 0.0
var _tick := 0.0          # the menu's tick, run on smoothly between two
var _last := -1
var _turn := -1
var _open := {}           # chest / card -> how far open it's drawn (0..1)
var _slide: Array[float] = [0.0, 0.0, 0.0]  # each stopped reel, easing onto its line
var _was: Array[float] = [0.0, 0.0, 0.0]
var _bits: Array = []     # confetti: [place, speed, symbol, size, turn, spin, life]
var _cheered := false
var _phone := false
var _k := 1.0
var _at := Vector2.ZERO


func _init(p_menu: MapMenus.House) -> void:
	menu = p_menu
	name = "HouseView"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_phone = Session.phone_web()


## Its player's part of the screen (OwnMenus): all of it, unless told.
func fit(r: Rect2) -> void:
	if r == Rect2(position, size) and anchor_right == 0.0:
		return
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = r.position
	size = r.size


## Called each tick the menu's open.
func refresh() -> void:
	if menu.turn != _turn:
		_turn = menu.turn
		_open.clear()
		_bits.clear()
		_cheered = false
		_slide = [0.0, 0.0, 0.0]
	if menu.t != _last:
		_last = menu.t
		_tick = float(menu.t)
	if menu.message != "" and not _cheered:
		_cheered = true
		_cheer()


func _process(delta: float) -> void:
	_t += delta
	_tick = minf(_tick + delta * 60.0, _last + 1.0)
	var room := size
	_k = minf(room.x / (SIZE.x + 24.0), room.y / (SIZE.y + 24.0))
	_at = (room - SIZE * _k) * 0.5
	for i in range(_bits.size() - 1, -1, -1):
		var b: Array = _bits[i]
		b[1] += Vector2(0, 900.0) * delta
		b[0] += b[1] * delta
		b[4] += b[5] * delta
		b[6] -= delta
		if b[6] <= 0.0:
			_bits.remove_at(i)
	_ease_open(delta)
	queue_redraw()


## Which chests or cards should be open now, each easing there.
func _ease_open(delta: float) -> void:
	var n := 0
	if menu is MapMenus.Chests:
		n = 9
	elif menu is MapMenus.Lives:
		n = (menu as MapMenus.Lives).deck.size()
	for i in n:
		var want := 0.0
		if menu.message != "" or (menu.get("opened") as Array).has(i):
			want = 1.0
		elif menu is MapMenus.Chests and menu.t < int(menu.get("show_for")):
			want = 1.0
		_open[i] = move_toward(float(_open.get(i, 0.0)), want, delta * 4.5)
	if menu is MapMenus.Slots:
		for r in 3:
			var on: bool = r < (menu as MapMenus.Slots).stopped.size()
			_slide[r] = move_toward(_slide[r], 1.0, delta * 4.0) if on else 0.0


## A shower of what was won.
func _cheer() -> void:
	var big: bool = not menu is MapMenus.Slots or int(menu.get("same")) == 3
	var kinds := ["coin", "star", "sparkle"] if not menu is MapMenus.Lives else ["heart", "heart", "sparkle"]
	if menu is MapMenus.Slots and int(menu.get("same")) == 1:
		return
	for i in (46 if big else 18) / (2 if _phone else 1):
		var a := randf_range(-PI * 0.9, -PI * 0.1)
		_bits.append([Vector2(SIZE.x * 0.5 + randf_range(-160, 160), 470.0), Vector2(cos(a), sin(a)) * randf_range(380, 900),
			kinds[randi() % kinds.size()], randf_range(26, 58), randf() * TAU, randf_range(-6, 6), randf_range(1.2, 2.2)])


# ---- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.01, 0.06, 0.62))
	draw_set_transform(_at, 0.0, Vector2.ONE * _k)
	if menu is MapMenus.Slots:
		_draw_slots(menu)
	elif menu is MapMenus.Chests:
		_draw_chests(menu)
	elif menu is MapMenus.Lives:
		_draw_lives(menu)
	for b: Array in _bits:
		draw_set_transform(_at + (b[0] as Vector2) * _k, b[4], Vector2.ONE * _k)
		LuckyArt.draw(self, b[2], Rect2(Vector2.ONE * -float(b[3]) * 0.5, Vector2.ONE * float(b[3])), Color(1, 1, 1, clampf(float(b[6]) * 2.0, 0.0, 1.0)))
	draw_set_transform(Vector2.ZERO)


func _panel(r: Rect2, fill: Color, edge := INK, width := 6, radius := 28) -> void:
	draw_style_box(UiKit.box(fill, edge, width, radius), r)


## Words centred on `at`, inked round.
func _words(text: String, at: Vector2, size: int, col := CREAM, room := 0.0) -> void:
	var font := LuckyArt.font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if room > 0.0 and w > room:  # (a long name: a little smaller, never over the edge)
		size = maxi(int(size * room / w), 12)
		w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := at + Vector2(-w * 0.5, size * 0.36)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(int(size * 0.3), 6), INK)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


## Rays of light turning slowly behind a sign or a win.
func _rays(at: Vector2, r: float, col: Color, n := 14) -> void:
	for i in n:
		var a := TAU * i / n + _t * 0.25
		var h := TAU / n * 0.26
		draw_primitive(PackedVector2Array([at, at + Vector2(cos(a - h), sin(a - h)) * r, at + Vector2(cos(a + h), sin(a + h)) * r]),
			PackedColorArray([col, Color(col, 0.0), Color(col, 0.0)]), PackedVector2Array())


## Bulbs round `r`, the light running along them.
func _bulbs(r: Rect2, gap: float, fast := 1.0) -> void:
	var loop := (r.size.x + r.size.y) * 2.0
	var n := int(loop / gap)
	for i in n:
		var d := loop * i / n
		var p := r.position
		if d < r.size.x:
			p += Vector2(d, 0)
		elif d < r.size.x + r.size.y:
			p += Vector2(r.size.x, d - r.size.x)
		elif d < r.size.x * 2.0 + r.size.y:
			p += Vector2(r.size.x * 2.0 + r.size.y - d, r.size.y)
		else:
			p += Vector2(0, loop - d)
		var lit := posmod(i - int(_t * 7.0 * fast), 3) == 0
		draw_circle(p, 10.0, INK)
		draw_circle(p, 7.5, Color(1.0, 0.95, 0.6) if lit else [Color(0.85, 0.3, 0.3), Color(0.9, 0.62, 0.2), Color(0.3, 0.55, 0.85)][i % 3])
		if lit:
			draw_circle(p, 16.0, Color(1.0, 0.9, 0.4, 0.22))


## The sign across the top, and whose go it is.
func _heading(title: String, fill: Color, symbol: String) -> void:
	var r := Rect2(250, 14, SIZE.x - 500, 96)
	_panel(r, fill, INK, 7, 34)
	draw_style_box(UiKit.box(Color.TRANSPARENT, GOLD, 5, 26), r.grow(-9))
	_words(title, r.get_center(), 56, Color(1.0, 0.93, 0.55), r.size.x - 220)
	var bob := sin(_t * 3.0) * 4.0
	LuckyArt.draw(self, symbol, Rect2(r.position + Vector2(12, 2 + bob), Vector2(92, 92)))
	LuckyArt.draw(self, symbol, Rect2(Vector2(r.end.x - 104, r.position.y + 2 - bob), Vector2(92, 92)))


## Along the bottom: whose turn and what to press - or what they won, with its pictures.
func _footer(ask: String) -> void:
	var r := Rect2(90, SIZE.y - 128, SIZE.x - 180, 116)
	_panel(r, Color(0.13, 0.08, 0.2), INK, 6, 30)
	draw_style_box(UiKit.box(Color.TRANSPARENT, Color(GOLD, 0.65), 3, 23), r.grow(-9))
	var who := Session.look_color(Session.color_index_of(menu.who())) if menu.who() >= 0 else Color.WHITE
	if who.get_luminance() < 0.3:
		who = who.lerp(Color.WHITE, 0.6)
	if menu.message == "":
		_words("%s's turn" % Session.tag_of(menu.who()) if menu.turns.size() > 1 else Session.tag_of(menu.who()), r.get_center() - Vector2(0, 24), 38, who, r.size.x - 60)
		_words(ask, r.get_center() + Vector2(0, 25), 27, CREAM, r.size.x - 60)
		return
	_words(menu.message, r.get_center() - Vector2(0, 24), 36, Color(1.0, 0.93, 0.55), r.size.x - 60)
	_words(_press("Next player" if menu.turn + 1 < menu.turns.size() else "Done"), r.get_center() + Vector2(0, 25), 27, CREAM, r.size.x - 60)


## "A: Pull the lever", by what this player holds (on a phone: "Tap: ...").
func _press(what: String) -> String:
	if TouchPad.active():
		return "Tap: %s" % what
	var device := int(menu.map._devices.get(menu.owner_slot(), -1000))
	var key := "A"
	if device != -1000:
		var b := Bindings.hint_bind(device, "jump", true)
		if b >= 0:
			key = Bindings.bind_name(device, b)
	return "%s: %s" % [key, what]


# ---- the slot machine

const REEL := Vector2(208, 372)
const REEL_X := [214.0, 440.0, 666.0]
const REEL_Y := 186.0
const FACE := 150.0


func _draw_slots(m: MapMenus.Slots) -> void:
	var won := m.same == 3
	if m.message != "" and m.same > 1:
		_rays(Vector2(540, REEL_Y + REEL.y * 0.5), 900.0, Color(1.0, 0.85, 0.3, 0.5 if won else 0.25))
	# the cabinet
	_panel(Rect2(150, 60, 790, 690), Color(0.72, 0.1, 0.2), INK, 9, 60)
	_panel(Rect2(168, 78, 754, 654), Color(0.88, 0.18, 0.24), Color(0.5, 0.05, 0.14), 6, 48)
	_panel(Rect2(186, 146, 718, 452), Color(0.98, 0.78, 0.28), INK, 7, 34)
	_panel(Rect2(200, 172, 690, 400), Color(0.16, 0.07, 0.16), Color(0.7, 0.45, 0.1), 5, 20)
	_bulbs(Rect2(193, 159, 704, 426), 44.0, 3.0 if m.spinning() or won else 1.0)
	for r in 3:
		_draw_reel(m, r)
	# the pay line, across the middle
	var y := REEL_Y + REEL.y * 0.5
	var glow := 0.55 + 0.45 * sin(_t * (12.0 if m.message != "" and m.same > 1 else 3.0))
	for x: float in [204.0, 886.0]:
		var in_ := 1.0 if x < 500.0 else -1.0
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6 * in_, y - 22), Vector2(x + 24 * in_, y), Vector2(x - 6 * in_, y + 22)]), INK)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 3 * in_, y - 14), Vector2(x + 17 * in_, y), Vector2(x - 3 * in_, y + 14)]), Color(1, 0.3, 0.3).lerp(Color(1, 1, 0.5), glow))
	# its three stop buttons, and the tray the winnings land in
	for r in 3:
		var c := Vector2(REEL_X[r] + REEL.x * 0.5, 626)
		var next := m.spinning() and m.stopped.size() == r
		draw_circle(c + Vector2(0, 5), 27, INK)
		draw_circle(c, 23, Color(1.0, 0.9, 0.35) if next and glow > 0.4 else (Color(0.35, 0.8, 0.4) if r < m.stopped.size() else Color(0.55, 0.35, 0.2)))
		draw_circle(c + Vector2(-6, -7), 6, Color(1, 1, 1, 0.5))
	_panel(Rect2(290, 664, 510, 66), Color(0.24, 0.1, 0.2), Color(0.98, 0.78, 0.28), 5, 22)
	if m.message != "":
		var n := m.won.size()
		for i in n:
			var hop := absf(sin(_t * 5.0 + i)) * 10.0
			LuckyArt.draw_prize(self, m.won[i], Rect2(545 - n * 41 + i * 82 + 3, 656 - hop, 76, 76))
	_lever(m)
	_pays(m)
	_heading("LUCKY SLOTS", Color(0.45, 0.08, 0.42), "seven")
	_footer(_press("Pull the lever") if m.pulled < 0 else (_press("Stop reel %d" % (m.stopped.size() + 1)) if m.stopped.size() < 3 else ""))


func _draw_reel(m: MapMenus.Slots, r: int) -> void:
	var box := Rect2(Vector2(REEL_X[r], REEL_Y), REEL)
	draw_rect(box, Color(1.0, 0.98, 0.92))
	var at := m.reel_at(r)
	if r < m.stopped.size():  # (a stopped one settles onto its line, a little past it and back)
		var u := _slide[r]
		at = m.stopped[r] + (1.0 - u) * (1.0 - u) * 0.9 * cos(u * 7.0)
	elif m.spinning():
		at += (_tick - _last) / m.PACE[r]
	var mid := box.get_center()
	var whole := floori(at)
	var fast := m.spinning() and r >= m.stopped.size()
	for i in range(-2, 3):
		var off := (i - (at - whole)) * -FACE
		var cy := mid.y + off
		var top := cy - FACE * 0.46
		if top > box.end.y or top + FACE * 0.92 < box.position.y:
			continue
		# (round the drum: squashed as it goes over the top or under the bottom, and cut at the window's edge)
		var bend := cos(clampf(off / (REEL.y * 0.62), -1.0, 1.0) * PI * 0.42)
		var size := Vector2(FACE * 0.96, FACE * 0.92 * bend)
		var symbol: String = m.STRIPS[r][posmod(whole + i, 8)]
		var pulse := 1.0
		if m.message != "" and i == 0 and m.same > 1 and m.shown(r) == m.line:
			pulse = 1.08 + 0.1 * sin(_t * 9.0)
			draw_circle(Vector2(mid.x, cy), FACE * 0.56, Color(1.0, 0.86, 0.3, 0.55))
		_cut(symbol, Rect2(Vector2(mid.x, cy) - size * pulse * 0.5, size * pulse), box)
		if fast:  # (a blur down the reel)
			_cut(symbol, Rect2(Vector2(mid.x, cy) - size * 0.5 + Vector2(0, -26), size), box, 0.3)
	# shade at the top and the bottom: a drum, not a card
	for k in 2:
		var y0 := box.position.y if k == 0 else box.end.y
		var y1 := y0 + (110.0 if k == 0 else -110.0)
		draw_polygon(PackedVector2Array([Vector2(box.position.x, y0), Vector2(box.end.x, y0), Vector2(box.end.x, y1), Vector2(box.position.x, y1)]),
			PackedColorArray([Color(0.2, 0.05, 0.2, 0.75), Color(0.2, 0.05, 0.2, 0.75), Color(0.2, 0.05, 0.2, 0.0), Color(0.2, 0.05, 0.2, 0.0)]))
	draw_rect(box, INK, false, 6.0)


## A symbol in `r`, only the part of it inside `box`.
func _cut(symbol: String, r: Rect2, box: Rect2, alpha := 1.0) -> void:
	var vis := r.intersection(box)
	if vis.size.x <= 0.0 or vis.size.y <= 0.0:
		return
	var src := LuckyArt.region(symbol)
	var k := src.size / r.size
	draw_texture_rect_region(LuckyArt.sheet(), vis, Rect2(src.position + (vis.position - r.position) * k, vis.size * k), Color(1, 1, 1, alpha))


func _lever(m: MapMenus.Slots) -> void:
	var down := 0.0
	if m.pulled >= 0:
		var u := (_tick - m.pulled) / float(m.PULL)
		down = sin(clampf(u, 0.0, 1.0) * PI * 0.5) if u < 1.0 else maxf(1.0 - (u - 1.0) * 0.8, 0.0)
	else:
		down = 0.05 + 0.05 * sin(_t * 4.0)
	var base := Vector2(968, 440)
	_panel(Rect2(934, 380, 52, 120), Color(0.75, 0.75, 0.82), INK, 6, 14)
	var knob := base + Vector2(34 + 20 * sin(down * PI), lerpf(-210, 120, down))
	draw_line(base, knob, INK, 30.0)
	draw_line(base, knob, Color(0.8, 0.82, 0.9), 17.0)
	draw_line(base + Vector2(-4, 0), knob + Vector2(-4, 0), Color(1, 1, 1, 0.8), 4.0)
	draw_circle(base, 24, INK)
	draw_circle(base, 18, Color(0.98, 0.78, 0.28))
	draw_circle(knob, 41, INK)
	draw_circle(knob, 34, Color(0.92, 0.16, 0.2))
	draw_circle(knob + Vector2(-11, -12), 10, Color(1, 1, 1, 0.75))


## What pays what, on a card beside the machine.
func _pays(m: MapMenus.Slots) -> void:
	var x := 1052.0
	_panel(Rect2(x - 14, 128, 190, 600), Color(0.2, 0.08, 0.26), INK, 6, 24)
	draw_style_box(UiKit.box(Color.TRANSPARENT, GOLD, 3, 18), Rect2(x - 6, 136, 174, 584))
	_words("3 ALIKE", Vector2(x + 81, 162), 24, Color(1.0, 0.93, 0.55))
	var i := 0
	for k: String in m.PAYS:
		var y := 188.0 + i * 65.0
		if m.message != "" and m.same == 3 and m.line == k:
			draw_rect(Rect2(x - 2, y - 2, 166, 62), Color(1.0, 0.85, 0.3, 0.4 + 0.3 * sin(_t * 10.0)))
		LuckyArt.draw(self, k, Rect2(x, y, 56, 56))
		var pays: Array = m.PAYS[k][0]
		if pays.size() == 1:
			var kind := str(pays[0])
			LuckyArt.draw_prize(self, kind, Rect2(x + 64, y + 7, 44, 44))
			_words(kind.get_slice(":", 1) if kind.begins_with("coins:") else "+" + str(int(kind)), Vector2(x + 134, y + 29), 26)
		else:
			for j in pays.size():
				LuckyArt.draw_prize(self, str(pays[j]), Rect2(x + 60 + j * (102.0 / pays.size()), y + 10, 38, 38))
		i += 1


# ---- the mystery chests

const CHEST := 178.0
const CHEST_AT := Vector2(620, 232)   # the top row's middle one
const CHEST_GAP := Vector2(232, 172)


func _spot(i: int) -> Vector2:
	return CHEST_AT + Vector2(i % 3 - 1, i / 3) * CHEST_GAP


func _draw_chests(m: MapMenus.Chests) -> void:
	# the stand: striped awning, the boards behind, three shelves
	_panel(Rect2(150, 60, 940, 690), Color(0.3, 0.17, 0.12), INK, 9, 34)
	for i in 9:
		draw_rect(Rect2(170 + i * 100.5, 150, 96, 582), Color(0.48, 0.29, 0.18) if i % 2 == 0 else Color(0.44, 0.26, 0.17))
	_rays(Vector2(620, 420), 520.0, Color(1.0, 0.85, 0.4, 0.22), 18)
	for row in 3:
		var y := _spot(row * 3).y + CHEST * 0.44
		_panel(Rect2(176, y, 888, 26), Color(0.78, 0.55, 0.3), INK, 4, 8)
		draw_rect(Rect2(184, y + 5, 872, 5), Color(1, 0.86, 0.6, 0.6))
	var cols := [Color(0.95, 0.36, 0.4), CREAM, Color(0.3, 0.7, 0.85), CREAM]
	for i in 12:
		var x := 130.0 + i * 81.7
		var tip := 150.0 + sin(_t * 1.6 + i * 0.7) * 3.0
		var pts := PackedVector2Array([Vector2(x + 14, 58), Vector2(x + 95, 58)] if i < 6 else [Vector2(x - 14, 58), Vector2(x + 68, 58)])
		pts = PackedVector2Array([Vector2(x, 62), Vector2(x + 82, 62), Vector2(x + 82, tip)])
		for a in range(0, 9):
			pts.append(Vector2(x + 41 + 41 * cos(PI * a / 8.0), tip + 22 * sin(PI * a / 8.0)))
		draw_colored_polygon(pts, cols[i % 4])
		pts.append(pts[0])
		draw_polyline(pts, INK, 5.0)
	# lanterns
	for x: float in [196.0, 1044.0]:
		draw_line(Vector2(x, 160), Vector2(x, 200), INK, 5)
		draw_circle(Vector2(x, 220), 60 + sin(_t * 5.0 + x) * 5.0, Color(1.0, 0.8, 0.3, 0.18))
		draw_circle(Vector2(x, 220), 23, INK)
		draw_circle(Vector2(x, 220), 18, Color(1.0, 0.85, 0.42))
	# the chests, the two changing places on the way over and under each other
	var st := m.shuffle_t() + (_tick - _last)
	var moving := {}
	if st >= 0.0 and m.swapped < m.SWAPS:
		var u := smoothstep(0.0, 1.0, clampf(st / m.SWAP - m.swapped, 0.0, 1.0))
		var s: Vector2i = m.swaps[m.swapped]
		var a := _spot(s.x)
		var b := _spot(s.y)
		var over := (b - a).orthogonal().normalized() * sin(u * PI) * 70.0
		moving[s.x] = a.lerp(b, u) + over
		moving[s.y] = b.lerp(a, u) - over
	var order: Array = range(9)
	order.sort_custom(func(a: int, b: int) -> bool: return [int(moving.has(a)), a] < [int(moving.has(b)), b])
	for i: int in order:
		var on := m.picking() and m.message == "" and i == m.sel
		_draw_chest(m, i, moving.get(i, _spot(i)), on)
	# how many picks are left
	for i in m.PICKS:
		var c := Vector2(66, 300 + i * 110)
		_panel(Rect2(c - Vector2(48, 48), Vector2(96, 96)), Color(0.13, 0.08, 0.2), GOLD if i < m.opened.size() else Color(0.6, 0.5, 0.65), 5, 20)
		if i < m.won.size():
			LuckyArt.draw_prize(self, m.won[i], Rect2(c - Vector2(38, 38), Vector2(76, 76)))
		else:
			LuckyArt.draw(self, "question", Rect2(c - Vector2(34, 34), Vector2(68, 68)), Color(1, 1, 1, 0.35 + 0.15 * sin(_t * 3.0 + i)))
	_words("PICKS", Vector2(66, 226), 26, Color(1.0, 0.93, 0.55))
	_heading("MYSTERY CHESTS", Color(0.36, 0.14, 0.5), "chest")
	var left := m.PICKS - m.opened.size()
	_footer("Look inside... then keep your eye on them!" if m.t < m.show_for else ("Round and round they go!" if not m.picking() \
		else _press("Open  (%d %s left)" % [left, "pick" if left == 1 else "picks"])))


func _draw_chest(m: MapMenus.Chests, i: int, at: Vector2, on: bool) -> void:
	var open := float(_open.get(i, 0.0))
	var mine := m.opened.has(i)
	var dim := 1.0 if m.message == "" or mine else 0.5
	var size := CHEST * (1.0 + (0.09 + 0.03 * sin(_t * 7.0) if on else 0.0))
	var c := at + Vector2(sin(_t * 26.0) * 2.0 if on else 0.0, -6.0 if on else 0.0)
	draw_circle(at + Vector2(0, CHEST * 0.4), CHEST * 0.3, Color(0, 0, 0, 0.16))
	if on or mine:
		draw_circle(c, CHEST * 0.58, Color(1.0, 0.85, 0.35, 0.3 if on else 0.22))
	var squash := 1.0 - 0.16 * sin(clampf(open, 0.0, 1.0) * PI)
	var r := Rect2(c - Vector2(size * 0.5, size * (squash - 0.5)), Vector2(size, size * squash))
	LuckyArt.draw(self, "chest_open" if open > 0.5 else "chest", r, Color(dim, dim, dim))
	if open > 0.5:  # (what was in it, up out of the light)
		var u := (open - 0.5) * 2.0
		var p := c + Vector2(0, -8.0 - 26.0 * u - (4.0 * sin(_t * 4.0 + i) if mine else 0.0))
		var s := 92.0 * u
		LuckyArt.draw_prize(self, m.prizes[i], Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), Color(dim, dim, dim))
		if m.prizes[i].begins_with("coins:"):
			_words(m.prizes[i].get_slice(":", 1), p + Vector2(s * 0.42, s * 0.34), 26)
	elif m.picking() and m.message == "":
		LuckyArt.draw(self, "question", Rect2(c + Vector2(size * 0.18, -size * 0.52 + sin(_t * 3.0 + i) * 4.0), Vector2(56, 56)))
	if on:  # (a pointer over it)
		var y := c.y - size * 0.62 + sin(_t * 6.0) * 6.0
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 26, y - 30), Vector2(c.x + 26, y - 30), Vector2(c.x, y + 6)]), INK)
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 16, y - 25), Vector2(c.x + 16, y - 25), Vector2(c.x, y - 4)]), Color(1.0, 0.9, 0.35))


# ---- the 1-UP cards

const CARD := Vector2(142, 190)
const CARD_AT := Vector2(130, 340)
const CARD_GAP := Vector2(154, 212)
const HEART_OF := {"1up": "heart", "2up": "heart2", "3up": "heart3"}


func _card_at(i: int) -> Vector2:
	return CARD_AT + Vector2(CARD.x * 0.5 + (i % 6) * CARD_GAP.x + 26, 48 + (i / 6) * CARD_GAP.y)


func _draw_lives(m: MapMenus.Lives) -> void:
	# a green card table with a heart in the felt
	_panel(Rect2(96, 60, 1048, 690), Color(0.62, 0.34, 0.16), INK, 9, 60)
	_panel(Rect2(118, 82, 1004, 646), Color(0.1, 0.5, 0.36), Color(0.36, 0.17, 0.08), 7, 46)
	for i in 24:  # (little hearts drifting up through it)
		var y := 700.0 - fposmod(_t * (16.0 + i % 5 * 5.0) + i * 97.0, 560.0)
		var a := clampf((y - 140.0) / 160.0, 0.0, 1.0) * clampf((720.0 - y) / 120.0, 0.0, 1.0)
		LuckyArt.draw(self, "heart", Rect2(140 + fposmod(i * 211.0, 930.0) + sin(_t + i) * 12.0, y, 30, 30), Color(1, 1, 1, 0.24 * a))
	# the three things to match, and how many are found
	var k := 0
	for kind: String in HEART_OF:
		var x := 146.0 + k * 322.0
		var got := m.found(kind)
		var hot := got == m.NEED - 1 and m.message == ""
		_panel(Rect2(x, 124, 304, 92), Color(0.07, 0.3, 0.24), Color(1.0, 0.88, 0.4) if hot and sin(_t * 8.0) > 0.0 or got >= m.NEED else Color(0.04, 0.2, 0.16), 5, 26)
		_words("+" + str(int(kind)), Vector2(x + 46, 170), 38, Color(1.0, 0.93, 0.55))
		for j in m.NEED:
			var r := Rect2(x + 84 + j * 70, 134, 70, 70)
			if j < got:
				LuckyArt.draw(self, HEART_OF[kind], r.grow(4.0 * absf(sin(_t * 4.0 + j)) if got >= m.NEED else 0.0))
			else:
				LuckyArt.draw(self, HEART_OF[kind], r, Color(0, 0, 0, 0.35))
		k += 1
	for i in m.deck.size():
		_draw_card(m, i)
	_heading("1-UP HOUSE", Color(0.75, 0.13, 0.3), "heart")
	_footer(_press("Turn a card over.  Match 3 to win!"))


func _draw_card(m: MapMenus.Lives, i: int) -> void:
	var on := m.message == "" and i == m.sel
	var open := float(_open.get(i, 0.0))
	var up := open > 0.5
	var wide := absf(cos(open * PI))   # (turning over)
	var mine := m.opened.has(i)
	var kind := m.deck[i]
	var match_ := m.message != "" and mine and m.found(kind) >= m.NEED
	var dim := 0.55 if m.message != "" and not match_ else 1.0
	var c := _card_at(i) + Vector2(0, -10.0 if on else 0.0) - Vector2(0, 8.0 * absf(sin(_t * 5.0 + i)) if match_ else 0.0)
	var size := CARD * (1.07 if on or match_ else 1.0) * Vector2(maxf(wide, 0.04), 1.0)
	var r := Rect2(c - size * 0.5, size)
	draw_style_box(UiKit.box(Color(0, 0, 0, 0.22), Color.TRANSPARENT, 0, 16), Rect2(r.position + Vector2(5, 9), r.size))
	if on or match_:
		draw_style_box(UiKit.box(Color(1.0, 0.9, 0.35), INK, 3, 20), r.grow(9.0 + 2.0 * sin(_t * 6.0)))
	if up:
		draw_style_box(UiKit.box(Color(1.0, 0.98, 0.93) * Color(dim, dim, dim), INK, 5, 16), r)
		draw_style_box(UiKit.box(Color.TRANSPARENT, Color(0.92, 0.4, 0.5, dim), 3, 11), r.grow(-9))
		var s := Vector2(108 * wide, 108)
		LuckyArt.draw(self, HEART_OF[kind], Rect2(c - s * 0.5 - Vector2(0, 14), s), Color(dim, dim, dim))
		if wide > 0.6:
			_words("+" + str(int(kind)), c + Vector2(0, 60), 34, Color(1.0, 0.5, 0.58) * Color(dim, dim, dim))
	else:
		draw_style_box(UiKit.box(Color(1.0, 0.98, 0.93), INK, 5, 16), r)
		draw_style_box(UiKit.box(Color(0.85, 0.2, 0.36), Color(0.55, 0.06, 0.2), 3, 11), r.grow(-10))
		for q in 4:
			var o := Vector2((q % 2) * 2 - 1, (q / 2) * 2 - 1) * Vector2(38 * wide, 62)
			LuckyArt.draw(self, "heart", Rect2(c + o - Vector2(14 * wide, 14), Vector2(28 * wide, 28)), Color(1, 1, 1, 0.45))
		var s2 := Vector2(78 * wide, 78)
		LuckyArt.draw(self, "question", Rect2(c - s2 * 0.5, s2))


# ---- touch and mouse

func _gui_input(e: InputEvent) -> void:
	if not ((e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)):
		return
	accept_event()
	tap((e.position - _at) / _k)


## A tap at `p` (on the 1240 x 880 picture).
func tap(p: Vector2) -> void:
	var steps := steps_at(p)
	var device := int(menu.map._devices.get(menu.owner_slot(), -1000))
	if device != -1000 and not steps.is_empty():
		InputHub.touch_menu(device, steps)


## What a pad would press to do what a tap at `p` asks: the cursor walked there, then Jump.
func steps_at(p: Vector2) -> Array[Vector3]:
	var steps: Array[Vector3] = []
	var to := -1
	var cols := 1
	if menu.message == "":
		if menu is MapMenus.Chests and (menu as MapMenus.Chests).picking():
			cols = 3
			for i in 9:
				if Rect2(_spot(i) - CHEST_GAP * 0.5, CHEST_GAP).has_point(p):
					to = i
		elif menu is MapMenus.Lives:
			cols = 6
			for i in (menu as MapMenus.Lives).deck.size():
				if Rect2(_card_at(i) - CARD_GAP * 0.5, CARD_GAP).has_point(p):
					to = i
		if cols > 1:
			if to < 0:
				return steps
			var from := menu.sel
			for r in absi(to / cols - from / cols):
				steps.append(Vector3(0, signi(to / cols - from / cols), 0))
			for k in absi(to % cols - from % cols):
				steps.append(Vector3(signi(to % cols - from % cols), 0, 0))
	steps.append(Vector3(0, 0, InputFrame.JUMP))
	return steps
