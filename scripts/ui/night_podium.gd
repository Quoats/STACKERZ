class_name NightPodium extends Control

## Party Night's last screen: the three best on a podium, the winner on top under the trophy, everyone up there dancing
## (CardFigure: the live 3D figures, as the lobby's cards), confetti coming down. World.open_podium puts it on the HUD.
## Presentation only: how long it stays is the simulation's (TIME).

const TIME := 16.0
const BITS := 90
const PAPER := [Color(1.0, 0.35, 0.54), Color(0.35, 0.85, 1.0), Color(1.0, 0.82, 0.23), Color(0.54, 1.0, 0.35), Color(0.75, 0.54, 1.0)]
const PLACES := [[0.5, 290.0, 400.0], [0.27, 230.0, 345.0], [0.73, 190.0, 315.0]]  # across, block height, figure height (of 1080)

var order: Array[int] = []
var points: Dictionary = {}
var _t := 0.0
var _figures: Array[Control] = []
var _title := ""
var _rest: Array[String] = []  # everyone past third
var _front: Front


func _init(p_order: Array[int], p_points: Dictionary) -> void:
	name = "NightPodium"
	order = p_order
	points = p_points.duplicate()
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	var top := int(points.get(order[0], 0))
	var champs := order.filter(func(s: int) -> bool: return int(points.get(s, 0)) == top)
	for i in mini(order.size(), 3):
		var slot := order[i]
		var c := Session.color_index_of(slot)
		var f: TextureRect
		if CardFigure.available():
			f = CardFigure.new()
			add_child(f)  # (first: it sizes its view by where it is)
			(f as CardFigure).show_player(c, Session.costume_of(slot), Session.hat_of(slot), true)
		else:
			f = TextureRect.new()
			f.texture = Hud.portrait(c, slot)
			f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			f.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(f)
		_figures.append(f)
	_front = Front.new(self)
	add_child(_front)
	_title = "%s %s Party Night!" % [" and ".join(champs.slice(0, 3).map(func(s: int) -> String: return Session.tag_of(s))),
		"wins" if champs.size() == 1 else "win"]
	for i in range(3, order.size()):
		_rest.append("%d. %s  %d" % [i + 1, Session.tag_of(order[i]), int(points.get(order[i], 0))])
	_lay()


## One of these units is a 1080th of the screen's height (less on a narrow one).
func _k() -> float:
	return minf(size.y / 1080.0, size.x / 1300.0)


func _floor() -> float:
	return size.y - (150.0 if order.size() > 3 else 60.0) * _k()


## [the block, the figure on it] of the podium's `i`th.
func _place(i: int) -> Array[Rect2]:
	var k := _k()
	var x := size.x * 0.5 + (float(PLACES[i][0]) - 0.5) * 1300.0 * k
	var rise := 1.0 - pow(1.0 - clampf((_t - 0.25 * (2 - i)) / 0.6, 0.0, 1.0), 3.0)
	var h := float(PLACES[i][1]) * k * rise
	var w := 280.0 * k
	var fh := float(PLACES[i][2]) * k
	return [Rect2(x - w * 0.5, _floor() - h, w, h), Rect2(x - fh * 0.5, _floor() - h - fh, fh, fh)]


func _lay() -> void:
	var k := _k()
	for i in _figures.size():
		var r := _place(i)
		_figures[i].position = r[1].position
		_figures[i].size = r[1].size
		_figures[i].modulate.a = clampf((_t - 0.25 * (2 - i)) / 0.3, 0.0, 1.0)


func _process(delta: float) -> void:
	_t += delta
	_lay()
	queue_redraw()
	_front.queue_redraw()


func _draw() -> void:
	var k := _k()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.04, 0.13, 0.94 * minf(_t / 0.4, 1.0)))
	var mid := Vector2(size.x * 0.5, _floor() - 480.0 * k)
	for i in 14:  # rays turning slowly behind the winner
		var a := i * TAU / 14.0 + _t * 0.12
		draw_colored_polygon([mid, mid + Vector2.from_angle(a) * size.x, mid + Vector2.from_angle(a + TAU / 28.0) * size.x],
			Color(1.0, 0.8, 0.35, 0.07))
	for i in range(_figures.size() - 1, -1, -1):
		var r := _place(i)[0]
		if r.size.y < 2.0:
			continue
		var col: Color = [Color(0.95, 0.74, 0.22), Color(0.74, 0.79, 0.88), Color(0.8, 0.52, 0.32)][i]
		draw_style_box(UiKit.box(col.darkened(0.45), col, maxi(roundi(5.0 * k), 2), roundi(16.0 * k), 0), r)
		if r.size.y > 180.0 * k:
			words(self, str(i + 1), r.position.x, r.position.y + 68.0 * k, r.size.x, 54.0 * k, col.lightened(0.35))
			var c := Session.color_of(order[i]).lightened(0.35)
			words(self, Session.tag_of(order[i]), r.position.x, _floor() - 66.0 * k, r.size.x, 34.0 * k, c)
			words(self, "%d points" % int(points.get(order[i], 0)), r.position.x, _floor() - 24.0 * k, r.size.x, 30.0 * k, c)


## A line of words on `on`, in the middle of `wide` from `x`, its foot at `y`: smaller if it wouldn't fit.
static func words(on: Control, text: String, x: float, y: float, wide: float, px: float, colour: Color) -> void:
	var font := Hud.toast_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(roundi(px), 8)).x
	var s := maxi(roundi(px * minf(1.0, wide * 0.94 / maxf(w, 1.0))), 8)
	on.draw_string_outline(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, wide, s, maxi(s / 4, 3), Color(0.05, 0.04, 0.1))
	on.draw_string(font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, wide, s, colour)


## Over the figures: the trophy above the winner, and the confetti.
class Front extends Control:
	var show_: NightPodium
	var _bits: Array = []  # [across 0..1, speed, sway, size, colour, turn, start]

	func _init(p: NightPodium) -> void:
		show_ = p
		set_anchors_preset(PRESET_FULL_RECT)
		mouse_filter = MOUSE_FILTER_IGNORE
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		for i in BITS:
			_bits.append([rng.randf(), rng.randf_range(0.12, 0.26), rng.randf_range(0.6, 2.2), rng.randf_range(9.0, 17.0),
				PAPER[i % PAPER.size()], rng.randf_range(1.5, 5.0), rng.randf()])

	func _draw() -> void:
		var k := show_._k()
		var t := show_._t
		for b: Array in _bits:
			var y := fposmod(float(b[6]) + t * float(b[1]), 1.15) - 0.1
			var at := Vector2(size.x * float(b[0]) + sin(t * float(b[2]) + float(b[0]) * 20.0) * 26.0 * k, y * size.y)
			var s := float(b[3]) * k
			draw_set_transform(at, t * float(b[5]) * 0.6 + float(b[6]) * TAU, Vector2(1.0, 0.25 + 0.75 * absf(cos(t * float(b[5])))))
			draw_rect(Rect2(-s * 0.5, -s * 0.35, s, s * 0.7), b[4])
		draw_set_transform(Vector2.ZERO)
		NightPodium.words(self, show_._title, 0.0, 82.0 * k, size.x, 60.0 * k, Color.GOLD)
		var line := 0
		for i in range(0, show_._rest.size(), 7):  # (seven to a line: 24 players are three)
			NightPodium.words(self, "     ".join(show_._rest.slice(i, i + 7)), size.x * 0.05, show_._floor() + (40.0 + 36.0 * line) * k, size.x * 0.9, 24.0 * k, Color(0.85, 0.88, 1.0))
			line += 1
		if show_._figures.is_empty() or t < 0.9:
			return
		var up: Rect2 = show_._place(0)[1]
		var drop := 1.0 - pow(1.0 - clampf((t - 0.9) / 0.5, 0.0, 1.0), 3.0)
		_trophy(Vector2(up.get_center().x, up.position.y - 26.0 * k - (1.0 - drop) * 300.0 * k + sin(t * 2.0) * 6.0 * k), k * 0.95)

	func _trophy(at: Vector2, k: float) -> void:
		var gold := Color(1.0, 0.8, 0.25)
		var rim := Color(0.35, 0.2, 0.05)
		draw_set_transform(at, sin(show_._t * 1.3) * 0.05, Vector2(k, k))
		for side: float in [-1.0, 1.0]:  # the handles
			draw_arc(Vector2(side * 42.0, -58.0), 21.0, 0.0, TAU, 32, rim, 15.0, true)
			draw_arc(Vector2(side * 42.0, -58.0), 21.0, 0.0, TAU, 32, gold.darkened(0.12), 9.0, true)
		var cup := PackedVector2Array()
		for i in 21:  # the bowl: wide at the lip, round to the stem
			var a := i / 20.0 * PI
			cup.append(Vector2(cos(a) * 46.0, -80.0 + pow(sin(a), 0.7) * 58.0))
		_shape(cup, gold, rim)
		_shape([Vector2(-7, -24), Vector2(7, -24), Vector2(10, 0), Vector2(-10, 0)], gold.darkened(0.15), rim)
		_shape([Vector2(-30, -2), Vector2(30, -2), Vector2(36, 16), Vector2(-36, 16)], Color(0.45, 0.25, 0.14), rim)
		draw_colored_polygon([Vector2(-32, -76), Vector2(-20, -76), Vector2(-14, -40), Vector2(-20, -36)], Color(1, 1, 1, 0.45))
		var star := PackedVector2Array()
		for i in 10:
			star.append(Vector2(6, -56) + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (15.0 if i % 2 == 0 else 6.5))
		draw_colored_polygon(star, Color(1.0, 0.97, 0.75))
		draw_set_transform(Vector2.ZERO)

	func _shape(pts: PackedVector2Array, col: Color, rim: Color) -> void:
		draw_colored_polygon(pts, col)
		var loop := pts.duplicate()
		loop.append(pts[0])
		draw_polyline(loop, rim, 4.0, true)
