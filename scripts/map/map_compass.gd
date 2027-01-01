class_name MapCompass extends Control
## The compass along the top of the screen on an island: a strip of the half of the world in front of your camera,
## its ticks and N / NE / E ... (north gold), the bearing under the middle, and a coloured pin for each place nearby
## where it lies (levels, pipes and bridges, the guides, the party games, the shop, the Start...) hanging under it,
## bigger the nearer it is. It fits itself into the gap between the plates along the top (the title, the tallies),
## narrower when that's tight, and drops in under them when there's no room. Presentation only: it reads the map and
## this machine's camera, never the game.

const WIDE := 607.0       # the strip's widest (it shows SPAN degrees then; fewer when it's narrower)
const SLIM := 150.0       # narrower than this between the plates (only a phone held upright): it goes under them
const PAD := 14.0         # clear of the plates either side
const HIGH := 67.0        # (taller than the plates either side: the bar's centrepiece)
const LANE := 30.0        # the pins' lane under the strip
const SMALL_LANE := 24.0  # a small one's, tall enough to read the players' markers
const BESIDE := 5.0       # a player this near doesn't need pointing at
const SPAN := 180.0
const REACH := 170.0      # places further than this (world units) don't show
const NAMES := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}

## Each kind of place: its pin's colour and what's drawn on its head.
const KINDS := {
	"level": [Color(1.0, 0.8, 0.2), "star"],
	"pipe": [Color(0.3, 0.85, 0.35), "pipe"],
	"bridge": [Color(0.72, 0.5, 0.3), "pipe"],
	"minigame": [Color(0.75, 0.45, 1.0), "diamond"],
	"guide": [Color(0.35, 0.8, 1.0), "dot"],
	"shop": [Color(1.0, 0.55, 0.2), "coin"],
	"lives": [Color(1.0, 0.35, 0.4), "dot"],
	"items": [Color(0.4, 0.6, 1.0), "diamond"],
	"petbox": [Color(1.0, 0.5, 0.7), "diamond"],
	"start": [Color(1, 1, 1), "star"],
}

var host: Node           # the WorldMap
var heading := 0.0       # where the camera looks (degrees, 0 = north, 90 = east)
var _places: Array = []  # [world position, kind, label]
var _friends: Array = []  # the other players, live (_find_friends)
var _from := Vector3.ZERO
var _show := 0.0         # fades in and out
var accent := Color(1, 0.86, 0.3)
var slot := -1  # a card's small one: its player (its rim their colour); -1: the top one, player 1's (Hud.plate_rim)
var wide := WIDE         # this frame's width
var span := SPAN         # and how many degrees that shows
var flip := false       # a small one sat on top of its card: the strip at the bottom, its ticks and pins up from it
var mini := false       # a small one over a player's card (splitscreen): its owner places it, no plates beside it
var high := HIGH         # the strip's height (a small one's less; everything on it scales with it)
var lane := LANE
var split_off := false   # hidden for the splitscreen's own small ones: the plate beside it stays
var coins: Control       # the team's coins plate (WorldMap): kept just left of the strip, the strip still centred
const COINS_GAP := 10.0


func _init(world_map: Node) -> void:
	host = world_map
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "Compass"
	size = Vector2(WIDE, HIGH + LANE)


## The places to point at (once the island's built; again after an edit).
func gather(m: MapData) -> void:
	_places.clear()
	for n in m.nodes:
		var kind := str(n.get("type", ""))
		if kind == "pipe" and str(n.get("kind", "")) == "bridge":
			kind = "bridge"
		if KINDS.has(kind):
			_places.append([m.cell_top(m.node_cell(n)), kind, str(n.get("label", n.get("name", "")))])
	for e in m.entities:
		if e is Dictionary and str(e.get("type", "")) == "guide" and e.get("cell") is Array:
			var c: Array = e.cell
			_places.append([m.cell_top(Vector2i(int(c[0]), int(c[1]))), "guide", ""])
	var look: Dictionary = MapBuilder.SPAWN_LOOK.get(m.theme, {})
	accent = look.get("tip", accent)


## Each frame: where the camera's looking, from where, and whether it shows at all.
func follow(yaw: float, from: Vector3, on: bool, dt: float) -> void:
	heading = fposmod(rad_to_deg(-yaw), 360.0)
	_from = from
	_show = move_toward(_show, 1.0 if on else 0.0, dt * 4.0)
	visible = _show > 0.0
	modulate.a = _show
	if not mini:
		_fit()
	_find_friends()
	var where := PackedInt32Array()
	for q: Array in _friends:
		where.append_array([roundi(_x_of(q[0], true)), roundi(float(q[1]) * 0.5), (q[2] as Color).to_rgba32() & 0x7fffffff, int(q[3])])
	if CachedCanvas.due(self, where + PackedInt32Array([roundi(heading * 4.0), roundi(from.x * 2.0), roundi(from.z * 2.0), roundi(size.x),
			roundi(size.y), roundi(position.y), _rim().to_rgba32() & 0x7fffffff, int(flip)])):  # (a new picture every few frames, when it turns or moves: CachedCanvas)
		queue_redraw()


## Always in the middle of the screen, whatever the plates either side say: as wide as the room either side of the
## middle lets it be (up to WIDE); under the plates (and any top row of player cards) when that's too narrow. The
## team's coins sit just left of it. The notices drop in under wherever it ends up.
func _fit() -> void:
	var hud: Hud = host.hud
	if hud == null:
		return
	var view := host.get_viewport().get_visible_rect().size  # (the screen: it may draw inside a CachedCanvas)
	var free := hud.top_free()
	var mid := view.x * 0.5
	var cw := 0.0  # (room for the coins plate on the strip's left)
	if coins != null and is_instance_valid(coins):
		cw = coins.get_combined_minimum_size().x + COINS_GAP
	var top := hud.top_edge() + 6.0
	var half := minf(mid - (free.x + PAD + cw), free.y - PAD - mid)  # (the same either side: it stays centred)
	if half * 2.0 < SLIM:  # (no room up there at all: a row of its own under the plates, still in the middle;
		# else it stays along the top, as narrow as the room between the plates)
		half = minf(WIDE * 0.5, mid - PAD - cw)
		top = free.z + 8.0
	if hud.top_inset() > 0.0:
		top = maxf(top, hud.top_inset() + 4.0)
	wide = minf(WIDE, half * 2.0)  # (as wide as the room between the plates lets it, up to its full size)
	span = SPAN * clampf(wide / WIDE, 0.6, 1.0)
	high = HIGH * clampf(wide / WIDE, 0.7, 1.0)  # (narrower: a little shorter too, so it keeps its look)
	lane = LANE * high / HIGH
	var x := mid - wide * 0.5
	position = Vector2(x, top).round()
	size = Vector2(wide, high + lane)
	if cw > 0.0:
		var cs := coins.get_combined_minimum_size()
		var at := Vector2(x - cw, top + (high - cs.y) * 0.5).round()
		if coins.position != at:  # (only on a change: a move makes the HUD's picture again)
			coins.position = at
		coins.visible = visible or split_off
		var ca := 1.0 if split_off else modulate.a
		if not is_equal_approx(coins.modulate.a, ca):
			coins.modulate.a = ca
	hud.toast_drop = (top + high + lane + 6.0 - Hud.TOAST_TOP) if visible else 0.0


## A small one (mini): `w` wide and `h` high (its pins' lane under it scaled to match).
func set_small(w: float, h: float) -> void:
	mini = true
	wide = w
	high = h
	lane = SMALL_LANE
	span = SPAN * clampf(w / WIDE, 0.6, 1.0)
	size = Vector2(wide, high + lane)


## The other players, live: [bearing, how far, colour, slot], the furthest first. Not whoever this compass is for, nor
## anyone on their stack or right beside them.
func _find_friends() -> void:
	_friends.clear()
	var me: MapPlayer = null
	for p: MapPlayer in host.players:
		if p.slot == slot or (slot < 0 and me == null and host._is_mine(p.slot)):
			me = p
	if me == null:
		return
	for p: MapPlayer in host.players:
		if p == me or p.out or MapStacking.bottom_of(p) == MapStacking.bottom_of(me):
			continue
		var far := p.global_position.distance_to(me.global_position)
		if far < BESIDE:
			continue
		var d := p.global_position - _from
		_friends.append([fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0), far, Session.look_color(p.color), p.slot])
	_friends.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])


func _x_of(bearing: float, keep := false) -> float:  # (where a bearing lies on the strip; NAN off it, or its end)
	var rel := wrapf(bearing - heading, -180.0, 180.0)
	if keep:
		var end := span * 0.5 * (1.0 - 2.0 * _badge_r() / wide)
		return wide * 0.5 + clampf(rel, -end, end) / span * wide
	if absf(rel) > span * 0.5:
		return NAN
	return wide * 0.5 + rel / span * wide


## Its rim: its player's colour (a card's), else player 1's, as every HUD plate's.
func _rim() -> Color:
	if slot >= 0:
		return Session.look_color(Session.color_index_of(slot))
	var cc: Variant = get_meta(&"cache", null)  # (where it is: its CachedCanvas)
	var at: Vector2 = ((cc as Control).position if cc != null else position) + Vector2(wide, high) * 0.5
	var hud: Hud = host.hud if host != null else null
	var v: Variant = hud.rim_at.call(at) if hud != null and hud.rim_at.is_valid() else null
	return v if v is Color else Hud.plate_rim()


## A height on the strip (as drawn the usual way up: 0 its top) to where it's drawn: flipped, upside down under the pins.
func _y(v: float) -> float:
	return lane + high - v if flip else v


func _draw() -> void:
	var font := get_theme_font("font", "Label")
	var k := high / 62.0  # (what its sizes below were drawn for)
	# the strip: dark glass with the island's colour along its edges, faded out at both ends
	var bar := Rect2(0, lane if flip else 0.0, wide, high)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.03, 0.04, 0.09, 0.74)
	st.border_color = _rim()  # (as the HUD's plates: the player's colour)
	st.set_border_width_all(3)
	st.set_corner_radius_all(int(12 * k))
	draw_style_box(st, bar)
	# ticks: every 5 degrees a short one, every 15 a longer one with its bearing, the eight names
	var texts: Array = []  # [at, words, size, outline, colour]: drawn after all the shapes (Batch2D: they share a draw call)
	var first := ceilf((heading - span * 0.5) / 5.0) * 5.0
	var deg := first
	while deg <= heading + span * 0.5:
		var b := int(fposmod(deg, 360.0))
		var x := _x_of(float(b))
		if not is_nan(x):
			var edge := 1.0 - pow(absf(x - wide * 0.5) / (wide * 0.5), 3.0)  # (fading at the ends)
			if NAMES.has(b):
				var nm: String = NAMES[b]
				var big := nm.length() == 1
				var col := Color(1.0, 0.86, 0.3) if b == 0 else Color(1, 1, 1)
				var fs := maxi(roundi((30 if big else 19) * k * (1.4 if mini else 1.0)), 11 if mini else 9)  # (a small one's: bigger, to read)
				var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				var ty := lane + (high + fs * 0.68) * 0.5 + 2 * k if flip else high - 11 * k  # (flipped: mid-strip, under the ticks)
				texts.append([Vector2(x - w * 0.5, ty), nm, fs, maxi(roundi(6 * k), 3), Color(0, 0, 0, 0.8 * edge)])
				texts.append([Vector2(x - w * 0.5, ty), nm, fs, 0, Color(col, edge)])
			elif b % 15 == 0:
				Batch2D.line(self, Vector2(x, _y(high - 18 * k)), Vector2(x, _y(high - 5 * k)), Color(1, 1, 1, 0.75 * edge), 2.5 * k)
				if absf(x - wide * 0.5) < 34.0 * k or mini:  # (the bearing's there; a small one has no numbers)
					deg += 5.0
					continue
				var t := str(b)
				var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				texts.append([Vector2(x - tw * 0.5, 18), t, 14, 0, Color(1, 1, 1, 0.5 * edge)])
			else:
				Batch2D.line(self, Vector2(x, _y(high - 11 * k)), Vector2(x, _y(high - 5 * k)), Color(1, 1, 1, 0.4 * edge), 2.0 * k)
		deg += 5.0
	# the places: a pin each, further ones first (the nearest on top)
	var shown: Array = []
	for p: Array in _places:
		var d := Vector2((p[0] as Vector3).x - _from.x, (p[0] as Vector3).z - _from.z)
		var dist := d.length()
		if dist > REACH or dist < 1.5:
			continue
		var x2 := _x_of(fposmod(rad_to_deg(atan2(d.x, -d.y)), 360.0))
		if is_nan(x2):
			continue
		shown.append([dist, x2, p[1]])
	shown.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for s: Array in shown:
		var near := clampf(1.0 - float(s[0]) / REACH, 0.0, 1.0)
		var edge2 := 1.0 - pow(absf(float(s[1]) - wide * 0.5) / (wide * 0.5), 3.0)
		_pin(Vector2(float(s[1]), _y(high + 1.0)), str(s[2]), lerpf(0.62, 1.0, near) * k, edge2 * lerpf(0.55, 1.0, near))
	for q: Array in _friends:
		_badge(q, font, texts)
	# the middle: the bearing along the top, a caret up from the bottom edge
	var mid := wide * 0.5
	Batch2D.tri(self, Vector2(mid - 9 * k, _y(high + 1)), Vector2(mid + 9 * k, _y(high + 1)), Vector2(mid, _y(high - 9 * k)), accent)
	var hb := str(int(round(heading)) % 360)
	var hs := maxi(roundi(18 * k), 10)
	var hw := font.get_string_size(hb, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	if not mini:  # (a small one: just the strip and its names)
		texts.append([Vector2(mid - hw * 0.5, 20 * k), hb, hs, 5, Color(0, 0, 0, 0.8)])
		texts.append([Vector2(mid - hw * 0.5, 20 * k), hb, hs, 0, accent])
	# the words, outlines first, each size together (each size and outline is its own glyph texture)
	texts.sort_custom(func(a: Array, b: Array) -> bool:
		return int(a[3]) > int(b[3]) or (int(a[3]) == int(b[3]) and int(a[2]) < int(b[2])))
	for t: Array in texts:
		if int(t[3]) > 0:
			draw_string_outline(font, t[0], t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[2], t[3], t[4])
		else:
			draw_string(font, t[0], t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[2], t[4])


func _badge_r() -> float:
	return lane * 0.42


## Another player: a big round marker in their colour with their number, under the strip where they are. Off the
## strip's ends it waits at that end, an arrow on it showing which way to turn.
func _badge(q: Array, font: Font, texts: Array) -> void:
	var x := _x_of(q[0], true)
	var off := is_nan(_x_of(q[0]))
	var side := signf(wrapf(float(q[0]) - heading, -180.0, 180.0))
	var r := _badge_r() * lerpf(1.0, 0.8, clampf(float(q[1]) / REACH, 0.0, 1.0))
	var dn := -1.0 if flip else 1.0
	var at := Vector2(x, _y(high + lane - _badge_r() - 1.0))
	var col: Color = q[2]
	var rim := Color.WHITE if col.get_luminance() < 0.75 else Color(0.05, 0.05, 0.1)
	if off:
		Batch2D.tri(self, at + Vector2(side * (r + 4.5), 0), at + Vector2(side * r * 0.4, -r), at + Vector2(side * r * 0.4, r), rim)
	else:  # (its point up at the strip)
		Batch2D.tri(self, at + Vector2(-r * 0.6, -dn * r * 0.6), at + Vector2(r * 0.6, -dn * r * 0.6), Vector2(x, _y(high - 2.0)), rim)
	Batch2D.circle(self, at, r + 1.8, rim)
	Batch2D.circle(self, at, r, col)
	var n := str(int(q[3]) + 1)
	var fs := maxi(roundi(r * 1.45), 9)
	var w := font.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := at + Vector2(-w * 0.5, fs * 0.36)
	texts.append([base, n, fs, 3, Color(0, 0, 0, 0.85)])
	texts.append([base, n, fs, 0, Color.WHITE])


## A map pin hanging under the strip: its point up at `at` (the bearing), a coloured head below with the kind's mark
## on it, an ink outline.
func _pin(at: Vector2, kind: String, s: float, a: float) -> void:
	var look: Array = KINDS[kind]
	var col: Color = look[0]
	var r := 8.0 * s
	var tip := at
	var dn := -1.0 if flip else 1.0  # (flipped: hanging up from the strip, its point down)
	var head := at + Vector2(0, dn * (7.0 + 9.0 * s) * minf(high / HIGH * 1.4, 1.0))
	var ink := Color(0.05, 0.05, 0.1, a)
	Batch2D.poly(self, PackedVector2Array([head + Vector2(-r * 0.75 - 1.5, -2 * dn), head + Vector2(r * 0.75 + 1.5, -2 * dn), tip + Vector2(0, -2 * dn)]), ink)
	Batch2D.circle(self, head, r + 2.0, ink)
	Batch2D.poly(self, PackedVector2Array([head + Vector2(-r * 0.75, -2 * dn), head + Vector2(r * 0.75, -2 * dn), tip]), Color(col.darkened(0.15), a))
	Batch2D.circle(self, head, r, Color(col, a))
	var w := Color(1, 1, 1, a)
	match look[1]:
		"star":
			var pts := PackedVector2Array()
			for i in 10:
				var ang := -PI * 0.5 + TAU * i / 10.0
				pts.append(head + Vector2(cos(ang), sin(ang)) * (r * (0.62 if i % 2 == 0 else 0.27)))
			Batch2D.poly(self, pts, w if kind != "start" else Color(1.0, 0.75, 0.2, a))
		"pipe":
			Batch2D.rect(self, Rect2(head + Vector2(-r * 0.45, -r * 0.2), Vector2(r * 0.9, r * 0.65)), w)
			Batch2D.rect(self, Rect2(head + Vector2(-r * 0.58, -r * 0.48), Vector2(r * 1.16, r * 0.32)), w)
		"diamond":
			Batch2D.poly(self, PackedVector2Array([head + Vector2(0, -r * 0.6), head + Vector2(r * 0.5, 0), head + Vector2(0, r * 0.6), head + Vector2(-r * 0.5, 0)]), w)
		"coin":
			Batch2D.circle(self, head, r * 0.48, w)
			Batch2D.circle(self, head, r * 0.28, Color(col, a))
		_:
			Batch2D.circle(self, head, r * 0.36, w)
