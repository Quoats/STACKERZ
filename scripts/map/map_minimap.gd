class_name MapMinimap extends Control
## The live minimap on an island: a round window onto the island from above (MapScreen's picture of it), the path
## rails between places in their colours, a pin for each place (the compass's kinds: levels cleared / open / locked,
## pipes and bridges, the party games, the shop, the guides, the world tree...) and an arrow for each player in their
## own colour, pointing where they face. Places and players past the rim sit on it as locators.
##
## One player (or everyone on one screen): it turns with the camera (where you look is up) and sits in the top right
## corner under the tallies. Splitscreen: north stays up, it frames everyone, and it moves to where the views meet
## (the middle of the screen; three views: their meeting point). Presentation only: it reads the map, the players and
## this machine's camera, never the game.

const R := 118.0          # the window's radius (screen pixels)...
var rad := R              # ...and what it is now: smaller where many windows meet (_place)
const RIM := 9.0
const NEAR := 24.0        # cells from the middle to the rim with one view
const FAR := 70.0         # the most it zooms out to frame everyone in splitscreen
const SEA := Color(0.18, 0.45, 0.72)

var host: Node            # the WorldMap
var accent := Color(1, 0.86, 0.3)
var _map: MapData
var _tex: Texture2D
var _places: Array = []   # [cell (Vector2), kind, node or {}]
var _rails: Array = []    # [PackedVector2Array of cells, node b (its colour)]
var _centre := Vector2.ZERO   # the cell in the middle
var _range := NEAR
var _turn := 0.0          # radians: the map turned this much on the screen (where the camera looks is up)
var _show := 0.0
var _t := 0.0


func _init(world_map: Node) -> void:
	host = world_map
	name = "Minimap"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2.ONE * (rad + RIM) * 2.0


## The island to show (once it's built; again after an edit).
func gather(m: MapData) -> void:
	_map = m
	if not MapScreen._textures.has(m.path) or m.path == "":
		MapScreen._textures[m.path] = MapScreen._picture(m)
	_tex = MapScreen._textures[m.path]
	_places = places_of(m)
	_rails = rails_of(m)
	var look: Dictionary = MapBuilder.SPAWN_LOOK.get(m.theme, {})
	accent = look.get("tip", accent)


## Every place worth a pin on island `m`: [cell (Vector2), kind, node or {}] (MapScreen's full map uses these too).
static func places_of(m: MapData) -> Array:
	var out: Array = []
	for n: Dictionary in m.nodes:
		var kind := str(n.get("type", ""))
		if kind == "pipe" and str(n.get("kind", "")) == "bridge":
			kind = "bridge"
		if kind == "house":  # (the shop, the items house, the slots...: by what's inside)
			kind = str(n.get("kind", "")) if MapCompass.KINDS.has(str(n.get("kind", ""))) else "items"
		if MapCompass.KINDS.has(kind):
			out.append([Vector2(m.node_cell(n)) + Vector2(0.5, 0.5), kind, n])
	for e: Variant in m.entities:
		if e is Dictionary and str(e.get("type", "")) == "guide" and e.get("cell") is Array:
			out.append([Vector2(float(e.cell[0]), float(e.cell[1])) + Vector2(0.5, 0.5), "guide", {}])
	for pr: Variant in m.props:
		if pr is Dictionary and str(pr.get("type", "")) == "world_tree" and pr.get("cell") is Array:
			out.append([Vector2(float(pr.cell[0]), float(pr.cell[1])) + Vector2(0.5, 0.5), "tree", {}])
	return out


## Every path between places on island `m`: [PackedVector2Array of cells, the node whose colour it takes].
static func rails_of(m: MapData) -> Array:
	var out: Array = []
	for ln: Array in MapTrails.routes(m):  # (just where the trails run on the ground)
		out.append([ln[0], ln[1] if str((ln[2] as Dictionary).get("type", "")) == "start" else ln[2]])
	return out


## Each frame: where this machine's camera looks (its forward, flat), who to frame, whether splitscreen's on and
## where its views meet, and whether it shows at all.
func follow(fwd: Vector3, who: Array, split_at: Variant, on: bool, dt: float) -> void:
	_t += dt
	_show = move_toward(_show, 1.0 if on and _map != null else 0.0, dt * 4.0)
	visible = _show > 0.0
	modulate.a = _show
	if not visible:
		return
	var mid := Vector2.ZERO
	for p: Node3D in who:
		mid += Vector2(p.global_position.x, p.global_position.z) / MapData.CELL
	mid = mid / maxf(who.size(), 1.0) if not who.is_empty() else Vector2(_map.width, _map.depth) * 0.5
	var want_range := NEAR
	var want_turn := 0.0
	if split_at != null:  # (splitscreen: north up, everyone framed)
		for p: Node3D in who:
			want_range = maxf(want_range, Vector2(p.global_position.x, p.global_position.z).distance_to(mid * MapData.CELL) / MapData.CELL + 5.0)
		want_range = minf(want_range, FAR)
	else:
		var f := Vector2(fwd.x, fwd.z)
		if f.length() > 0.01:
			want_turn = -PI * 0.5 - f.angle()
	var k := 1.0 - exp(-dt * 8.0)
	_centre = mid if _centre == Vector2.ZERO else _centre.lerp(mid, k)
	_range = lerpf(_range, want_range, k)
	_turn = lerp_angle(_turn, want_turn, 1.0 - exp(-dt * 10.0))
	_place(split_at)
	if CachedCanvas.due(self, _sig()):  # (drawn into a picture made every few frames, when it changes: CachedCanvas)
		queue_redraw()


## What the picture shows, rounded to what can be seen: where it's centred, its zoom and turn, everyone's spot and facing.
func _sig() -> PackedInt32Array:
	var sig := PackedInt32Array([roundi(_centre.x * 8.0), roundi(_centre.y * 8.0), roundi(_range * 8.0), roundi(_turn * 200.0),
		roundi(size.x), roundi(size.y)])
	for p: Node in host.players:
		var pos := (p as Node3D).global_position
		var face: Vector3 = p.get("face_dir")
		sig.append_array([roundi(pos.x * 4.0), roundi(pos.z * 4.0), roundi(atan2(face.x, face.z) * 20.0),
			Session.look_color(int(p.get("color"))).to_rgba32() & 0x7fffffff])
	return sig


## Top right under the tallies; in splitscreen, centred on where the views meet.
func _place(split_at: Variant) -> void:
	var view := host.get_viewport().get_visible_rect().size  # (the screen: it may draw inside a CachedCanvas)
	var s := size
	var want := R
	if split_at is Vector2 and host.split != null and not (host.split.cells as Array).is_empty():
		var cell: Vector2 = (host.split.cells as Array)[-1].size  # (it covers a corner of each window: never much of one)
		want = clampf(minf(cell.x, cell.y) * 0.2, 52.0, R)
	if not is_equal_approx(want, rad):
		rad = want
		size = Vector2.ONE * (rad + RIM) * 2.0
		s = size
	if split_at is Vector2:
		position = ((split_at as Vector2) - s * 0.5).clamp(Vector2(8, 8), view - s - Vector2(8, 8)).round()
		return
	var top := 64.0
	var hud: Hud = host.hud
	if hud != null:
		top = hud.top_free().z + 10.0
		if hud.top_inset() > 0.0:
			top = maxf(top, hud.top_inset() + 4.0)
	top = maxf(top, TouchPad.top_right_bottom(view) + 6.0)  # (a phone: under the touch buttons in that corner)
	position = Vector2(view.x - s.x - 14.0, top).round()


func _to_screen(cell: Vector2) -> Vector2:
	return size * 0.5 + (cell - _centre).rotated(_turn) * (rad / _range)


var _drawn := -1


func _draw() -> void:
	if _map == null:
		return
	_drawn += 1
	var mid := size * 0.5
	var ink := Color(0.04, 0.04, 0.09)
	# the window: the sea, then the island's picture cut to the circle
	draw_circle(mid, rad + RIM, ink)
	draw_circle(mid, rad, SEA)
	var ring := PackedVector2Array()
	var uvs := PackedVector2Array()
	var dims := Vector2(_map.width, _map.depth)
	for i in 48:
		var a := TAU * i / 48.0
		var p := mid + Vector2(cos(a), sin(a)) * rad
		ring.append(p)
		uvs.append((_centre + ((p - mid) / (rad / _range)).rotated(-_turn)) / dims)
	if _tex != null:
		draw_colored_polygon(ring, Color.WHITE, uvs, _tex)
	# the rails
	var lw := clampf(rad / _range * 0.7, 1.5, 4.0)
	var k := rad / _range
	var xf := Transform2D(_turn, Vector2(k, k), 0.0, mid - _centre.rotated(_turn) * k)  # (_to_screen, for a whole path at once)
	var inside := (rad - 1.0) * (rad - 1.0)
	for rl: Array in _rails:
		var cells: PackedVector2Array = rl[0]
		if rl.size() < 3:
			var box := Rect2(cells[0], Vector2.ZERO) if not cells.is_empty() else Rect2()
			for c in cells:
				box = box.expand(c)
			rl.append_array([null, box.get_center(), box.size.length() * 0.5])
		if (rl[3] as Vector2).distance_to(_centre) - float(rl[4]) > _range:
			continue  # (all of it past the rim)
		if rl[2] == null or _drawn % 20 == 0:  # (a path opens: seen within a second)
			rl[2] = MapBuilder.path_colour(rl[1], _map.is_unlocked(rl[1]))
		var col: Color = rl[2]
		var pts := xf * cells
		for i in range(1, pts.size()):
			var b := pts[i]
			if b.distance_squared_to(mid) < inside:
				var a := pts[i - 1]
				if a.distance_squared_to(mid) < inside:
					Batch2D.line(self, a, b, col, lw)  # (shapes share one draw call: Batch2D)
	# the places: inside, a pin; open levels not cleared yet sit on the rim as locators when they're past it
	for pl: Array in _places:
		var at := _to_screen(pl[0])
		var kind: String = pl[1]
		var n: Dictionary = pl[2]
		var off := at.distance_to(mid) > rad - 6.0
		if off:
			var wanted := kind == "level" and not _map.is_cleared(n) and _map.is_unlocked(n)
			if not wanted:
				continue
			at = mid + (at - mid).normalized() * (rad - 2.0)
		_pin(at, kind, n, 0.75 if off else 1.0)
	# north and the other points round the rim
	var points := [[Vector2(0, -1), "N"], [Vector2(1, 0), "E"], [Vector2(0, 1), "S"], [Vector2(-1, 0), "W"]]
	for d: Array in points:
		var at := mid + (d[0] as Vector2).rotated(_turn) * (rad + RIM * 0.5)
		var nm: String = d[1]
		Batch2D.circle(self, at, 11.0 if nm == "N" else 9.0, ink)
		Batch2D.circle(self, at, 9.0 if nm == "N" else 7.0, Color(0.85, 0.2, 0.15) if nm == "N" else Color(0.2, 0.22, 0.3))
	Batch2D.ring(self, mid, rad + 1.0, 2.5, Color(accent, 0.9))
	Batch2D.ring(self, mid, rad + RIM - 1.0, 1.5, Color(1, 1, 1, 0.25))
	# everyone: an arrow each in their colour (yours on top), on the rim when they're past it
	var mine: Array = []
	var others: Array = []
	for p: Node in host.players:
		(mine if host._is_mine(int(p.get("slot"))) else others).append(p)
	for p: Node in others + mine:
		var pos := (p as Node3D).global_position
		var at := _to_screen(Vector2(pos.x, pos.z) / MapData.CELL)
		var s := 1.0
		if at.distance_to(mid) > rad - 6.0:
			at = mid + (at - mid).normalized() * (rad - 4.0)
			s = 0.75
		var face: Vector3 = p.get("face_dir")
		var dir := Vector2(face.x, face.z)
		dir = (dir.normalized() if dir.length() > 0.01 else Vector2(0, -1)).rotated(_turn)
		_arrow(at, dir, Session.look_color(int(p.get("color"))), s)
	# the points' letters last (text is a draw call of its own: after all the shapes)
	var font := get_theme_font("font", "Label")
	for d: Array in points:
		var at := mid + (d[0] as Vector2).rotated(_turn) * (rad + RIM * 0.5)
		var nm: String = d[1]
		var fs := 18 if nm == "N" else 13
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(font, at + Vector2(-w * 0.5, fs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, ink)
	for d: Array in points:
		var at := mid + (d[0] as Vector2).rotated(_turn) * (rad + RIM * 0.5)
		var nm: String = d[1]
		var fs := 18 if nm == "N" else 13
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, at + Vector2(-w * 0.5, fs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _arrow(at: Vector2, dir: Vector2, col: Color, s: float) -> void:
	arrow(self, at, dir, col, s)


## A player's mark: an arrow in their colour, pointing the way they face (drawn on `ci`).
static func arrow(ci: CanvasItem, at: Vector2, dir: Vector2, col: Color, s: float) -> void:
	var side := Vector2(-dir.y, dir.x)
	var r := 9.0 * s
	var pts := PackedVector2Array([at + dir * r * 1.15, at - dir * r * 0.75 + side * r * 0.85, at - dir * r * 0.35,
		at - dir * r * 0.75 - side * r * 0.85])
	var fat := PackedVector2Array()
	for q in pts:
		fat.append(at + (q - at) * 1.0 + (q - at).normalized() * 2.5)
	Batch2D.quad(ci, fat, Color(0.04, 0.04, 0.09))
	Batch2D.quad(ci, pts, col)
	Batch2D.tri(ci, pts[0], pts[1], pts[2], col.lightened(0.3))


## A place's mark: a round head in its kind's colour with the compass's sign on it (levels: gold when cleared, white
## when open, grey when locked; a boss's with a red ring).
func _pin(at: Vector2, kind: String, n: Dictionary, s: float) -> void:
	pin(self, _map, at, kind, n, s)


## The same on any canvas `ci`, for a place on island `m`.
static func pin(ci: CanvasItem, m: MapData, at: Vector2, kind: String, n: Dictionary, s: float) -> void:
	var ink := Color(0.04, 0.04, 0.09)
	var r := 5.5 * s
	if kind == "tree":
		Batch2D.circle(ci, at, r + 3.5, ink)
		Batch2D.circle(ci, at, r + 2.0, Color(0.2, 0.55, 0.22))
		Batch2D.rect(ci, Rect2(at + Vector2(-1.5, 0), Vector2(3, r + 1.0)), Color(0.45, 0.3, 0.18))
		Batch2D.circle(ci, at + Vector2(0, -1), r * 0.8, Color(0.42, 0.78, 0.32))
		return
	if kind == "level":
		var col := Color(1, 0.82, 0.2) if m.is_cleared(n) else (Color(1, 1, 1) if m.is_unlocked(n) else Color(0.5, 0.5, 0.56))
		if bool(n.get("boss", false)):
			Batch2D.circle(ci, at, r + 4.0, Color(0.85, 0.15, 0.15))
		Batch2D.circle(ci, at, r + 2.0, ink)
		Batch2D.circle(ci, at, r, col)
		if m.is_cleared(n):
			star(ci, at, r * 0.7, Color(1, 1, 1))
		return
	var look: Array = MapCompass.KINDS.get(kind, MapCompass.KINDS.guide)
	var col2: Color = look[0]
	Batch2D.circle(ci, at, r + 2.0, ink)
	Batch2D.circle(ci, at, r, col2)
	match look[1]:
		"star":
			star(ci, at, r * 0.7, Color.WHITE)
		"pipe":
			Batch2D.rect(ci, Rect2(at + Vector2(-r * 0.45, -r * 0.2), Vector2(r * 0.9, r * 0.65)), Color.WHITE)
			Batch2D.rect(ci, Rect2(at + Vector2(-r * 0.58, -r * 0.48), Vector2(r * 1.16, r * 0.32)), Color.WHITE)
		"diamond":
			Batch2D.poly(ci, PackedVector2Array([at + Vector2(0, -r * 0.6), at + Vector2(r * 0.5, 0), at + Vector2(0, r * 0.6),
				at + Vector2(-r * 0.5, 0)]), Color.WHITE)
		"coin":
			Batch2D.circle(ci, at, r * 0.48, Color.WHITE)
			Batch2D.circle(ci, at, r * 0.28, col2)
		_:
			Batch2D.circle(ci, at, r * 0.36, Color.WHITE)


static func star(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * i / 10.0
		pts.append(at + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	Batch2D.poly(ci, pts, col)
