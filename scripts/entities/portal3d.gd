extends Entity

## A way into a 3D section: a world map file (built in the World Editor) that the whole group plays
## inside this level, then comes back out of. `look` "pipe" sits on a pipe's LEFT top cell like a warp
## (crouch on it); "portal" is a swirling ring standing on the ground (stand in it and press Up: drawn into its middle).
## `section` is the map file; `id` names this portal, and the section's exits (portals in there too) come back out of the
## portal their `portal` names (this one when that's empty). The World does the rest (World.enter_section).

const PORTAL_W := 72.0
const PORTAL_H := 112.0

var _fx: Node2D
var _cell := Vector2i.ZERO


func setup() -> void:
	super()
	always_active = true
	_cell = cell()
	if def.has("px"):  # (spawned at a point, not a cell: the cell that point's in)
		_cell = Vector2i(floori(position.x / TILE), floori(position.y / TILE))
	if pipe_look():
		size = Vector2(TILE * 2 - 24, 24)
	else:
		size = Vector2(PORTAL_W - 16.0, PORTAL_H - 8.0)
	position = mouth()
	_fx = Swirl.new()
	(_fx as Swirl).pipe = pipe_look()
	if world != null and world.level != null:  # (each world's portals in its own colour)
		(_fx as Swirl).hue = MapBuilder.portal_hue(str(world.level.theme))
	add_child(_fx)


func pipe_look() -> bool:
	return str(prop("look", "portal")) == "pipe"


## Where players go in and come back out: a pipe's opening, or the ground under the ring.
func mouth() -> Vector2:
	var c := _cell
	if pipe_look():
		return Vector2((c.x + 1) * TILE, c.y * TILE)
	return Vector2((c.x + 0.5) * TILE, (c.y + 1) * TILE)


## A ring portal's middle: where players are drawn in, and spun back out.
func centre() -> Vector2:
	return mouth() - Vector2(0, PORTAL_H * 0.5) if not pipe_look() else mouth()


func hit_rect() -> Rect2:
	if pipe_look():
		return Rect2(position.x - size.x * 0.5, position.y - size.y, size.x, size.y + 2.0)
	return Rect2(position.x - size.x * 0.5, position.y - size.y, size.x, size.y)


func touch(p: Player) -> void:
	if str(prop("section", "")) == "":
		return
	if pipe_look():
		if not p.grounded or not world.holds_down(p) or absf(p.position.x - position.x) > 26.0:
			return
	elif not (world.holds_up(p) and absf(p.position.x - position.x) < PORTAL_W * 0.5):
		return  # (a portal: stand in it and push Up - not Down, which is for pipes; jumping through with W isn't in)
	world.enter_section(p, self)


## The look (presentation only): a pipe breathes little cubes of light out of its mouth; a portal is a
## turning ring of colour round a deep middle.
class Swirl extends Node2D:
	var pipe := true
	var hue := 0.72
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		if Entity.in_sight(self, 400.0):
			queue_redraw()

	func _draw() -> void:
		if pipe:
			for i in 6:
				var k := fmod(_t * 0.55 + i / 6.0, 1.0)
				var x := sin(i * 2.4 + _t * 1.3) * 26.0
				var s := 9.0 * (1.0 - k * 0.6)
				var col := Color.from_hsv(fmod(hue - 0.2 + i * 0.07 + 1.0, 1.0), 0.55, 1.0, (1.0 - k) * 0.85)
				var at := Vector2(x, -10.0 - k * 70.0)
				draw_set_transform(at, _t * 2.0 + i, Vector2.ONE)
				draw_rect(Rect2(-s * 0.5, -s * 0.5, s, s), col, false, 2.0)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			return
		var c := Vector2(0, -PORTAL_H * 0.5)
		var r := Vector2(PORTAL_W * 0.5, PORTAL_H * 0.5)
		draw_set_transform(c, 0.0, Vector2(1.0, r.y / r.x))
		draw_circle(Vector2.ZERO, r.x * 0.82, Color(0.06, 0.03, 0.14, 0.92))
		draw_circle(Vector2.ZERO, r.x * 0.5, Color.from_hsv(hue, 0.78, 0.45, 0.35))
		for ring in 5:
			var rr := r.x * (0.42 + ring * 0.13)
			var a0 := _t * (1.6 + ring * 0.35) * (1.0 if ring % 2 == 0 else -1.0)
			for seg in 3:
				var a := a0 + seg * TAU / 3.0
				var col := Color.from_hsv(fmod(hue + ring * 0.06 + seg * 0.05, 1.0), 0.7, 1.0, 0.9 - ring * 0.08)
				draw_arc(Vector2.ZERO, rr, a, a + 1.4, 12, col, 4.0 - ring * 0.4)
		draw_arc(Vector2.ZERO, r.x, 0.0, TAU, 40, Color(0.02, 0.01, 0.05), 6.0)
		draw_arc(Vector2.ZERO, r.x - 2.0, 0.0, TAU, 40, Color.from_hsv(fmod(hue + 0.02, 1.0), 0.45, 1.0), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
