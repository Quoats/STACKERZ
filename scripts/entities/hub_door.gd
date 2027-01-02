extends Entity

## A 2D hub's way on (the islands' nodes, as things in a level): stand in front of one and press Up.
##   level_door     a little display of a level: its number and name, the crowns found in it, a lock
##                  until it opens. In: play the level, then back out of this door (Session.hubs).
##   house_door     an island house: Item House, Lucky Slots, 1-UP House (once per cleared level, like
##                  the islands'), a Shop, or "powers" (everyone gets a power-up there and then).
##   minigame_door  a versus minigame (levels/minigames), then back here.
##   hub_pipe       on to an island (a maps/ file) or another hub level (it comes out of that one's pipe
##                  leading back here, if it has one).
## Each opens when `needs` (a level file, "" none) is cleared and at least `crowns` crowns are found.
## The World does the going (World.use_door); this only says who asked, on the tick they asked.

const W := 112.0
const H := 128.0
const ARRIVE_GRACE := 0.6   # coming out of it: a moment before Up goes back in
const KINDS := ["level_door", "house_door", "minigame_door", "hub_pipe"]

var _up: Dictionary = {}    # slot -> Up held last tick (a press, not a hold, goes in)
var _view: Node2D


func setup() -> void:
	super()
	always_active = true
	size = Vector2(W - 40.0, H - 16.0)
	_view = Look.new()
	(_view as Look).door = self
	_view.z_index = -1
	add_child(_view)


func hit_rect() -> Rect2:
	return Rect2()  # (nothing touches it: tick() looks for players in front of it)


func front_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y - size.y, size.x, size.y)


## Where it leads: a level or minigame file, an island, or "" (a house).
func target() -> String:
	match type:
		"level_door":
			return str(prop("level", ""))
		"minigame_door":
			return MapData.minigame_path(str(prop("game", "coin_rush")))
		"hub_pipe":
			return str(prop("to", ""))
	return ""


func is_open() -> bool:
	if Session.map_unlock_all:
		return true
	if type == "level_door" and Session.progress().has(target()):
		return true  # (cleared once: always open)
	var need := str(prop("needs", ""))
	if need != "" and not Session.progress().has(need):
		return false
	return crowns_found() >= int(prop("crowns", 0))


static func crowns_found() -> int:
	return Session.crowns_in(Session.progress())  # (online, the host's: a door opens the same on every machine)


func locked_text() -> String:
	var need := str(prop("needs", ""))
	if need != "" and not Session.progress().has(need):
		return "Locked - clear %s first!" % level_title(need)
	return "Locked - find %d crowns first! (%d so far)" % [int(prop("crowns", 0)), crowns_found()]


static func level_title(path: String) -> String:
	var data = Content.json(path) if Content.exists(path) else null
	return str(data.get("name", path.get_file().get_basename())) if data is Dictionary else path.get_file().get_basename()


## What the display above it reads.
func title() -> String:
	match type:
		"level_door":
			var label := str(prop("label", ""))
			var idx := Session.LEVELS.find(target())
			if label == "" and idx >= 0:
				label = Session.level_label(idx)
			var nm := level_title(target()) if target() != "" else "(no level yet)"
			return nm if label == "" else "%s  %s" % [label, nm]
		"house_door":
			return str(MapBuilder.HOUSE_NAMES.get(str(prop("kind", "items")), "Power-up House"))
		"minigame_door":
			return GameHuts.title_of(str(prop("game", "coin_rush")))
		"hub_pipe":
			var to := target()
			if to.contains("/maps/"):
				var m := MapData.load_file(to) if Content.exists(to) else null
				return "To " + (m.name if m != null else "an island")
			return "To " + level_title(to) if to != "" else "A pipe to nowhere (yet)"
	return ""


func tick(_dt: float) -> void:
	for p in world.players:
		var up := p.input.move_y < -0.6
		var pressed := up and not bool(_up.get(p.slot, false))
		_up[p.slot] = up
		if not pressed or t < ARRIVE_GRACE or p.dead or p.is_warping() or not p.grounded or (p.is_a_bot() and not Session.only_bots()) \
				or p.carrier != null:
			continue
		if front_rect().has_point(p.position + Vector2(0, -8)):
			world.use_door(p, self)
			return


## The look (presentation only): an arched doorway (a house front, a tent, a pipe) under a little plate
## with what it is; a level's crowns under that, a padlock while it's shut, and "Up: in" while someone
## stands at it.
class Look extends Node2D:
	var door
	var _t := 0.0

	var _show := -1.0      # seconds into opening: grey and locked, the lock bursts, its colour rises (under 0: not)
	var _asked := false
	static var _grey: Shader

	func _process(delta: float) -> void:
		_t += delta
		if not _asked:
			_asked = true
			if Session.fresh_clear != "" and str(door.prop("needs", "")) == Session.fresh_clear and door.is_open():
				_show = 0.0
		if _show >= 0.0:
			var was := _show
			_show += delta
			if was < SHOW_WAIT and _show >= SHOW_WAIT:
				Vfx.spawn("poof", door.position + Vector2(0, -H * 0.45))
				Vfx.spawn("sparkle", door.position + Vector2(0, -H * 0.45))
				Sfx.play(&"secret", door.position)
			if _show >= SHOW_WAIT + SHOW_RISE:
				_show = -1.0
		_dress(door.is_open())
		if Entity.in_sight(self, 320.0):
			queue_redraw()

	const SHOW_WAIT := 1.1
	const SHOW_RISE := 1.3

	## In greys while it's locked; as it opens the colour comes up it from the ground.
	func _dress(open: bool) -> void:
		if open and _show < 0.0:
			material = null
			return
		if material == null:
			if _grey == null:
				_grey = Shader.new()
				_grey.code = """
shader_type canvas_item;
uniform float rise = 0.0;
varying float up;
void vertex() {
	up = -VERTEX.y;
}
void fragment() {
	float l = dot(COLOR.rgb, vec3(0.3, 0.55, 0.15));
	COLOR.rgb = mix(vec3(0.95, 0.97, 1.05) * (0.06 + l * 0.7), COLOR.rgb, smoothstep(up - 8.0, up + 8.0, rise));
	COLOR.rgb += vec3(0.7, 0.55, 0.2) * exp(-abs(up - rise) * 0.12) * step(1.0, rise);
}
"""
			var m := ShaderMaterial.new()
			m.shader = _grey
			material = m
		(material as ShaderMaterial).set_shader_parameter(&"rise", maxf(_show - SHOW_WAIT, 0.0) / SHOW_RISE * (H + 130.0) if _show >= 0.0 else -100.0)

	func _draw() -> void:
		var open: bool = door.is_open() and (_show < 0.0 or _show >= SHOW_WAIT)
		var font := ThemeDB.fallback_font
		match str(door.type):
			"level_door": _arch(Color(0.62, 0.58, 0.66), Color(0.08, 0.06, 0.14), open)
			"house_door": _house(open)
			"minigame_door": _tent(open)
			"hub_pipe": _pipe(open)
		# the plate on top (a level: its number over its name), shrunk to fit over the door
		var text: String = door.title()
		var top := ""
		if str(door.type) == "level_door" and text.contains("  "):
			top = text.get_slice("  ", 0)
			text = text.substr(top.length() + 2)
		var fs := 18
		while fs > 11 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > W + 36.0:
			fs -= 1
		var tw := minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, W + 36.0)
		var h := 30.0 if top == "" else 50.0
		var plate := Rect2(-maxf(tw, 40.0) * 0.5 - 10.0, -H - 10.0 - h, maxf(tw, 40.0) + 20.0, h)
		draw_rect(plate, Color(0.1, 0.08, 0.16, 0.9))
		draw_rect(plate, Color(1.0, 0.82, 0.3) if open else Color(0.5, 0.5, 0.58), false, 3.0)
		var ink := Color.WHITE if open else Color(0.7, 0.7, 0.78)
		if top != "":
			var nw := font.get_string_size(top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(font, Vector2(-nw * 0.5, plate.position.y + 22.0), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
				Color(1.0, 0.85, 0.35) if open else ink)
		draw_string(font, Vector2(-tw * 0.5, plate.end.y - 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, W + 36.0, fs, ink)
		if str(door.type) == "level_door" and str(door.target()) != "":
			for i in 3:  # the crowns found in it
				var tex := Art.crown_icon(i + 1)
				if tex == null:
					continue
				var got := Session.has_medal(str(door.target()), i + 1)
				var at := Vector2(-42.0 + i * 30.0, -H - 92.0)
				draw_texture_rect(tex, Rect2(at, Vector2(26, 26)), false, Color.WHITE if got else Color(0.2, 0.2, 0.26, 0.85))
			if Session.progress().has(str(door.target())):
				draw_string(font, Vector2(W * 0.5 - 16.0, -H + 18.0), "✓", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.45, 1.0, 0.5))
		if not open:
			_padlock(Vector2(0, -H * 0.45))
		elif _someone_at():
			var bob := sin(_t * 5.0) * 4.0
			var hint := "Up: in"
			var hw := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string_outline(font, Vector2(-hw * 0.5, -H + 34.0 + bob), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 6, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(-hw * 0.5, -H + 34.0 + bob), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1.0, 0.9, 0.4))

	func _someone_at() -> bool:
		if door.world == null:
			return false
		for p in door.world.players:
			if not p.dead and not p.is_a_bot() and door.front_rect().has_point(p.position + Vector2(0, -8)):
				return true
		return false

	## A stone arch round a dark doorway that glimmers when open.
	func _arch(stone: Color, inside: Color, open: bool) -> void:
		var r := W * 0.5
		draw_rect(Rect2(-r, -H + r, W, H - r), stone)
		draw_circle(Vector2(0, -H + r), r, stone)
		var ir := r - 14.0
		draw_rect(Rect2(-ir, -H + r, ir * 2.0, H - r), inside)
		draw_circle(Vector2(0, -H + r), ir, inside)
		for i in 5:  # the stones of the arch
			var a := PI + i * PI / 4.0
			draw_line(Vector2(0, -H + r) + Vector2(cos(a), sin(a)) * ir, Vector2(0, -H + r) + Vector2(cos(a), sin(a)) * r,
				stone.darkened(0.35), 3.0)
		draw_line(Vector2(-r, -8), Vector2(r, -8), stone.darkened(0.3), 4.0)
		if open:
			for i in 7:
				var k := fmod(_t * 0.4 + i / 7.0, 1.0)
				var at := Vector2(sin(i * 2.1 + _t) * ir * 0.6, -10.0 - k * (H - 30.0))
				draw_circle(at, 3.0 * (1.0 - k) + 1.0, Color(1.0, 0.9, 0.5, (1.0 - k) * 0.8))

	func _house(open: bool) -> void:
		var r := W * 0.5
		var ink := Color(0.12, 0.07, 0.13)
		var gold := Color(1.0, 0.8, 0.3)
		var cream := Color(1.0, 0.94, 0.82)
		match str(door.prop("kind", "items")):
			"slots":  # (a slot machine you walk into, its reels turning, lights running round it)
				_block(Rect2(-r + 4.0, -H + 26.0, W - 8.0, H - 26.0), Color(0.86, 0.16, 0.24), ink, 12)
				_block(Rect2(-r + 18.0, -H + 2.0, W - 36.0, 30.0), Color(0.46, 0.1, 0.5), ink, 10)
				_block(Rect2(-r + 14.0, -H + 38.0, W - 28.0, 40.0), gold, ink, 6)
				var w := (W - 40.0) / 3.0
				for i in 3:
					var box := Rect2(-r + 20.0 + i * w, -H + 42.0, w - 3.0, 32.0)
					draw_rect(box, cream)
					LuckyArt.draw(self, ["seven", "bell", "clover", "cherry", "star", "diamond"][(i * 2 + (int(_t * 2.0) if open else 0)) % 6], Rect2(box.get_center() - Vector2(15, 15), Vector2(30, 30)))
				for i in 7:
					draw_circle(Vector2(-r + 24.0 + i * (W - 48.0) / 6.0, -H + 17.0), 3.6, Color(1.0, 0.95, 0.6) if posmod(i - int(_t * 6.0), 3) == 0 else Color(0.8, 0.45, 0.25))
				draw_line(Vector2(r - 2.0, -H + 70.0), Vector2(r + 9.0, -H + 40.0), Color(0.8, 0.8, 0.88), 5.0)
				draw_circle(Vector2(r + 9.0, -H + 38.0), 8.0, ink)
				draw_circle(Vector2(r + 9.0, -H + 38.0), 6.0, Color(0.95, 0.2, 0.25))
				_way_in(open, Color(0.42, 0.12, 0.16), gold)
			"lives":  # (a round cottage, a heart over its door)
				_block(Rect2(-r + 12.0, -H + 44.0, W - 24.0, H - 44.0), Color(1.0, 0.93, 0.86), ink, 10)
				for i in 4:  # (its roof, shingle row by shingle row)
					var y0 := -H + 52.0 - i * 15.0
					var half := (r + 8.0) * (1.0 - i * 0.24)
					var top := (r + 8.0) * (1.0 - (i + 1) * 0.24)
					var pts := PackedVector2Array([Vector2(-half, y0), Vector2(half, y0), Vector2(top, y0 - 17.0), Vector2(-top, y0 - 17.0)])
					draw_colored_polygon(pts, [Color(0.92, 0.3, 0.42), Color(1.0, 0.58, 0.64)][i % 2])
					pts.append(pts[0])
					draw_polyline(pts, ink, 2.5)
				var beat := 1.0 + 0.07 * sin(_t * 4.0)
				LuckyArt.draw(self, "heart", Rect2(Vector2(0, -H + 24.0) - Vector2(17, 17) * beat, Vector2(34, 34) * beat))
				for x: float in [-r + 26.0, r - 26.0]:
					draw_circle(Vector2(x, -H + 72.0), 12.0, ink)
					draw_circle(Vector2(x, -H + 72.0), 9.5, Color(1.0, 0.8, 0.5))
					LuckyArt.draw(self, "heart", Rect2(x - 8.0, -H + 64.0, 16, 16))
				_way_in(open, Color(0.86, 0.28, 0.4), cream)
			"shop":
				_awning_front(Color(0.3, 0.5, 0.95), cream, Color(0.74, 0.56, 0.34))
				_way_in(open, Color(0.5, 0.3, 0.18), gold)
			_:  # (a stand of mystery chests)
				_awning_front(Color(0.95, 0.4, 0.46), cream, Color(0.52, 0.72, 0.34))
				_way_in(open, Color(0.36, 0.2, 0.5), gold)
				for x: float in [-r + 24.0, r - 24.0]:
					LuckyArt.draw(self, "chest", Rect2(x - 19.0, -38.0, 38, 38))
				LuckyArt.draw(self, "question", Rect2(-15.0, -H + 40.0 + sin(_t * 3.0) * 2.0, 30, 30))

	func _block(box: Rect2, fill: Color, edge: Color, round_: int) -> void:
		draw_style_box(UiKit.box(fill, edge, 3, round_), box)

	## A stand's front: boards, posts, a striped awning with a scalloped edge.
	func _awning_front(a: Color, b: Color, board: Color) -> void:
		var r := W * 0.5
		var ink := Color(0.12, 0.07, 0.13)
		_block(Rect2(-r + 8.0, -H + 40.0, W - 16.0, H - 40.0), board, ink, 6)
		for i in 4:
			draw_line(Vector2(-r + 14.0, -H + 54.0 + i * 20.0), Vector2(r - 14.0, -H + 54.0 + i * 20.0), board.darkened(0.2), 2.0)
		var n := 8
		var w := (W + 16.0) / n
		for i in n:
			var x := -r - 8.0 + i * w
			var pts := PackedVector2Array([Vector2(x * 0.9, -H + 2.0), Vector2((x + w) * 0.9, -H + 2.0), Vector2(x + w, -H + 34.0)])
			for k in 7:
				pts.append(Vector2(x + w * 0.5 + w * 0.5 * cos(PI * k / 6.0), -H + 34.0 + w * 0.45 * sin(PI * k / 6.0)))
			draw_colored_polygon(pts, a if i % 2 == 0 else b)
			pts.append(pts[0])
			draw_polyline(pts, ink, 2.0)

	## The door: arched, lit from inside while it's open.
	func _way_in(open: bool, col: Color, trim: Color) -> void:
		var ink := Color(0.12, 0.07, 0.13)
		_block(Rect2(-23.0, -66.0, 46.0, 66.0), trim if open else trim.darkened(0.5), ink, 14)
		_block(Rect2(-17.0, -59.0, 34.0, 59.0), col if open else col.darkened(0.45), ink, 10)
		draw_line(Vector2(0, -57), Vector2(0, -2), ink, 2.0)
		draw_circle(Vector2(5, -28), 3.0, trim)

	## A party game's hut: a round-topped front in that game's two colours, its sign over the door (GameHuts' looks).
	func _tent(open: bool) -> void:
		var r := W * 0.5
		var ink := Color(0.12, 0.07, 0.13)
		var look := GameHuts.look_of(str(door.prop("game", "coin_rush")))
		var main: Color = GameHuts.COLOURS[look][0]
		var trim: Color = GameHuts.COLOURS[look][1]
		_block(Rect2(-r + 4.0, -H + 34.0, W - 8.0, H - 34.0), main, ink, 10)
		for i in 5:
			draw_line(Vector2(-r + 10.0, -H + 52.0 + i * 17.0), Vector2(r - 10.0, -H + 52.0 + i * 17.0), main.darkened(0.2), 2.0)
		for x: float in [-r + 10.0, r - 10.0]:
			_block(Rect2(x - 7.0, -H + 28.0, 14.0, H - 28.0), trim, ink, 5)
			draw_circle(Vector2(x, -H + 22.0), 9.0, ink)
			draw_circle(Vector2(x, -H + 22.0), 6.5, trim.lightened(0.3))
		_block(Rect2(-r - 2.0, -H + 30.0, W + 4.0, 13.0), trim, ink, 6)
		var c := Vector2(0, -H + 26.0)
		draw_circle(c, 28.0, ink)
		draw_circle(c, 24.5, trim)
		draw_circle(c, 19.5, main.darkened(0.35))
		_emblem(look, c, trim.lightened(0.35))
		for i in 7:
			draw_circle(Vector2(-r + 14.0 + i * (W - 28.0) / 6.0, -H + 36.5), 3.0, Color(1.0, 0.95, 0.6) if open and posmod(i - int(_t * 6.0), 3) == 0 else trim.darkened(0.35))
		_way_in(open, main.darkened(0.4), trim)

	func _emblem(look: int, c: Vector2, col: Color) -> void:
		var hot := Color(1.0, 0.5, 0.15)
		match str(GameHuts.GAMES[look]):
			"coin_rush": LuckyArt.draw(self, "coin", Rect2(c - Vector2(15, 15), Vector2(30, 30)))
			"king": LuckyArt.draw(self, "crown", Rect2(c - Vector2(16, 16), Vector2(32, 32)))
			"survival":
				draw_colored_polygon(PackedVector2Array([c + Vector2(4, -15), c + Vector2(-9, 3), c + Vector2(-1, 3), c + Vector2(-4, 15), c + Vector2(9, -4), c + Vector2(1, -4)]), col)
			"lava":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-14, 11), c + Vector2(-5, -7), c + Vector2(5, -7), c + Vector2(14, 11)]), Color(0.32, 0.2, 0.22))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -7), c + Vector2(5, -7), c + Vector2(3, 2), c + Vector2(0, 8), c + Vector2(-3, 1)]), hot)
				draw_circle(c + Vector2(0, -11.0 - absf(sin(_t * 4.0)) * 3.0), 3.0, hot)
			"dodgeball":
				draw_circle(c, 12.0, Color(0.95, 0.26, 0.22))
				draw_arc(c + Vector2(-12, 0), 12.0, -0.9, 0.9, 10, Color(0.4, 0.06, 0.08), 2.0)
				draw_arc(c + Vector2(12, 0), 12.0, PI - 0.9, PI + 0.9, 10, Color(0.4, 0.06, 0.08), 2.0)
			"potato":
				draw_circle(c + Vector2(-3, 2), 10.0, Color(0.76, 0.54, 0.3))
				draw_circle(c + Vector2(5, 0), 8.5, Color(0.76, 0.54, 0.3))
				draw_line(c + Vector2(4, -7), c + Vector2(9, -13), Color(0.9, 0.85, 0.75), 2.5)
				draw_circle(c + Vector2(10, -14), 3.0 + absf(sin(_t * 9.0)) * 1.5, hot)
			"waves":
				for s: float in [-1.0, 1.0]:
					draw_line(c + Vector2(-11 * s, 12), c + Vector2(11 * s, -12), Color(0.86, 0.9, 0.96), 4.0)
					draw_line(c + Vector2(-11 * s, 4), c + Vector2(-3 * s, 11), Color(1.0, 0.8, 0.3), 3.0)
			"laser_tag":
				for q: float in [14.0, 9.0, 4.0]:
					draw_arc(c, q, 0.0, TAU, 20, col, 2.5)
			"race":
				for i in 12:
					draw_rect(Rect2(c + Vector2(-12 + (i % 4) * 6.0, -9 + (i / 4) * 6.0), Vector2(6, 6)), Color(0.95, 0.95, 0.95) if (i + i / 4) % 2 == 0 else Color(0.12, 0.1, 0.16))
			"rugby":
				draw_set_transform(c, -0.5, Vector2(1.0, 0.62))
				draw_circle(Vector2.ZERO, 15.0, Color(0.72, 0.38, 0.2))
				draw_set_transform(c, -0.5)
				draw_line(Vector2(-7, 0), Vector2(7, 0), col, 2.0)
				for i in 4:
					draw_line(Vector2(-5 + i * 3.4, -3), Vector2(-5 + i * 3.4, 3), col, 1.6)
				draw_set_transform(Vector2.ZERO)
			"paint":
				for i in 5:
					draw_circle(c + Vector2(cos(i * TAU / 5.0), sin(i * TAU / 5.0)) * 9.0, 5.5, Color.from_hsv(i / 5.0, 0.75, 1.0))
				draw_circle(c, 6.0, Color.WHITE)
			"crumble":
				for b: Array in [[Vector2(-9, 5), 0.1], [Vector2(2, 6), -0.15], [Vector2(-3, -5), 0.3], [Vector2(9, -8), 0.7]]:
					draw_set_transform(c + (b[0] as Vector2), b[1])
					draw_rect(Rect2(-5, -4.5, 10, 9), col)
				draw_set_transform(Vector2.ZERO)
			_: LuckyArt.draw(self, "star", Rect2(c - Vector2(15, 15), Vector2(30, 30)))

	## A cut log of the level's world's tree (WorldTrees), ink or pixel by the art setting.
	func _pipe(open: bool) -> void:
		var theme := "meadow"
		if door.world != null and door.world.level != null:
			theme = str(door.world.level.theme)
		WorldTrees.draw_log(self, theme, 84.0, H - 4.0, open, _t)
		if open:
			var bob := sin(_t * 3.0) * 5.0
			draw_colored_polygon(PackedVector2Array([Vector2(-14, -H - 2.0 + bob), Vector2(14, -H - 2.0 + bob), Vector2(0, -H - 20.0 + bob)]),
				Color(1.0, 0.9, 0.4))

	func _padlock(at: Vector2) -> void:
		draw_arc(at + Vector2(0, -10), 12.0, PI, TAU, 16, Color(0.75, 0.75, 0.8), 5.0)
		draw_rect(Rect2(at + Vector2(-17, -10), Vector2(34, 28)), Color(0.95, 0.75, 0.2))
		draw_rect(Rect2(at + Vector2(-17, -10), Vector2(34, 28)), Color(0.4, 0.28, 0.08), false, 2.0)
		draw_circle(at + Vector2(0, 2), 4.0, Color(0.3, 0.2, 0.05))
