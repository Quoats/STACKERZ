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
			return "Minigame: " + str(prop("game", "coin_rush")).replace("_", " ").capitalize()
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
		if not pressed or t < ARRIVE_GRACE or p.dead or p.is_warping() or not p.grounded or p.is_a_bot() \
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

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var open: bool = door.is_open()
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
		var kind := str(door.prop("kind", "items"))
		var roof: Color = {"items": Color(0.86, 0.26, 0.22), "slots": Color(0.95, 0.7, 0.2), "lives": Color(0.3, 0.75, 0.35),
			"shop": Color(0.3, 0.5, 0.95)}.get(kind, Color(0.75, 0.4, 0.9))
		var r := W * 0.5
		draw_rect(Rect2(-r + 6.0, -H + 44.0, W - 12.0, H - 44.0), Color(0.96, 0.88, 0.7))
		draw_colored_polygon(PackedVector2Array([Vector2(-r - 8.0, -H + 48.0), Vector2(0, -H - 4.0), Vector2(r + 8.0, -H + 48.0)]), roof)
		draw_rect(Rect2(-18.0, -62.0, 36.0, 62.0), Color(0.5, 0.3, 0.18) if open else Color(0.32, 0.22, 0.16))
		draw_circle(Vector2(10, -30), 3.5, Color(1.0, 0.85, 0.3))
		for x in [-r + 16.0, r - 40.0]:
			draw_rect(Rect2(x, -H + 58.0, 24.0, 22.0), Color(0.45, 0.75, 1.0))

	func _tent(open: bool) -> void:
		var r := W * 0.5
		var pts := PackedVector2Array([Vector2(-r, 0), Vector2(0, -H + 6.0), Vector2(r, 0)])
		draw_colored_polygon(pts, Color(0.6, 0.36, 0.95))
		for i in 3:
			var x := -r + (i + 0.5) * W / 3.0
			draw_line(Vector2(0, -H + 6.0), Vector2(x, 0), Color(0.78, 0.6, 1.0), 4.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-20, 0), Vector2(0, -56), Vector2(20, 0)]),
			Color(0.12, 0.05, 0.2) if open else Color(0.3, 0.25, 0.35))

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
