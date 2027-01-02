class_name PassHints extends Node2D

## Throwing helpers, drawn over the stage (presentation only: reads the sim,
## never writes it). Anyone holding GRAB with free hands gets a pair of raised
## hands over their head ("throw it to me!"). Whoever is carrying something sees
## a dotted path of where a throw would fly right now. A friend: the usual long
## throw, the high one while holding up, a tower throw, or, when a friend ahead
## has their hands up, the pass that arcs to them (in the catcher's colour). A
## rock, pot or barrel (prop.gd), and a minigame's ball (dodgeball.gd, aimed at
## whoever it would go to, in their colour), the same way.

const DOTS := 16
const SIM_STEP := 1.0 / 60.0
const MAX_TIME := 1.4      # how far ahead a plain throw's path is traced (s)
## The bot signals' symbols, centred on (0, 0).
const SIGNAL_RECTS := {
	"attack": [Rect2(-2, -16, 4, 22), Rect2(-9, 4, 18, 4), Rect2(-2, 8, 4, 8), Rect2(-1, -19, 2, 3)],
	"stack": [Rect2(-6, -16, 12, 12), Rect2(-9, -3, 18, 4), Rect2(-6, 2, 12, 12), Rect2(-9, 13, 18, 4)],
	"throw": [Rect2(-2, -8, 4, 22), Rect2(-10, -8, 20, 4), Rect2(-7, -12, 14, 4), Rect2(-4, -16, 8, 4), Rect2(-1, -19, 2, 3)],
}

const SAYS_SHEET := "res://assets/gen/bot_says.png"  # what bots say (BotPal.SAYS), in a row (tools/make_bot_says.py)
const SAYS_CELL := 128.0

var world: World
var _t := 0.0


func _init(p_world: World) -> void:
	world = p_world
	name = "PassHints"
	z_index = 40
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # (only the bots' bubbles are pictures, and they're smooth)


func _ready() -> void:
	material = Lighting.unlit()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for p in world.players:
		if p.dead or p.is_warping():
			continue
		if _hands_up(p):
			_draw_hands(p.position + Vector2(0, -124.0 + sin(_t * 9.0 + p.slot) * 4.0), Session.look_color(p.color))  # over the name tag
		if p.carried != null and p.carrier == null and not p.carried.dead:
			_draw_throw(p, p.carried)
			if not (p.grounded and p.carried.carried != null):
				_draw_lock(Aim2D.target(p, p.carried.position, p.carried))
		elif p.held_prop != null and p.held_prop.alive and p.held_prop.call("held_by", p):
			var aim := Aim2D.target(p, p.position + Vector2(0, -80.0))
			_draw_dots(p.held_prop.call("throw_path", MAX_TIME), Session.look_color(p.color), aim.is_empty())  # (the thrower's colour)
			_draw_lock(aim)
		elif p.weapon() == "fire_flower" and p.mount == "" and p.carried == null:
			_draw_lock(Aim2D.target(p, p.position + Player.FIRE_HAND * Vector2(p.facing, 1.0), null, true))
		elif world.minigame != null:
			var ball := _ball_of(p)
			if ball != null:
				var to: Player = ball.call("throw_target", p)
				_draw_dots(ball.call("throw_path", p, MAX_TIME),
					Session.look_color(p.color), to == null)
		if p.signal_t > 0.0 and BotPal.SAYS.has(p.signal_kind):
			_draw_says(p.position + Vector2(0, -98.0), BotPal.SAYS.find(p.signal_kind), p.signal_t)
		elif p.signal_t > 0.0:
			_draw_signal(p.position + Vector2(0, -124.0 + sin(_t * 9.0 + p.slot) * 4.0), p.signal_kind, Session.look_color(p.color))


## The minigame ball `p` is holding, or null.
func _ball_of(p: Player) -> Entity:
	var b: Variant = world.minigame.held.get(p.slot) if "held" in world.minigame else null
	if b is Entity and (b as Entity).alive and (b as Entity).has_method("held_by") and bool((b as Entity).call("held_by", p)):
		return b
	return null


static func _hands_up(p: Player) -> bool:
	return p.input != null and p.input.is_held(InputFrame.GRAB) and p.carried == null and p.carrier == null \
		and p.mount == "" and p.pound == Player.Pound.NONE


## A bot signal over someone's head, in the hands' style: a ring in their colour
## and a white pixel symbol with a black edge. Attack: a sword. Stack: two heads,
## one on the other. Throw: an arrow up and over.
func _draw_signal(at: Vector2, kind: String, color: Color) -> void:
	draw_circle(at, 22.0, Color(color, 0.25))
	var rects: Array = SIGNAL_RECTS.get(kind, [])
	for r: Rect2 in rects:
		draw_rect(Rect2(r.position + at, r.size).grow(2.0), Color.BLACK)
	for r: Rect2 in rects:
		draw_rect(Rect2(r.position + at, r.size), Color.WHITE)


## A bot's speech bubble (BotPal), the tip of its tail at `at`: it springs out over its head, and goes again.
func _draw_says(at: Vector2, i: int, left: float) -> void:
	var r := 66.0 * BotPal.says_size(left)
	draw_texture_rect_region(says_sheet(), Rect2(at.x - r * 0.5, at.y - r, r, r), Rect2(i * SAYS_CELL, 0.0, SAYS_CELL, SAYS_CELL))


static var _says: Texture2D


static func says_sheet() -> Texture2D:
	if _says == null:
		_says = load(SAYS_SHEET)
	return _says


static var _signal_textures: Dictionary = {}


## The same symbol as a picture, for the world map's billboards.
static func signal_texture(kind: String) -> Texture2D:
	if _signal_textures.has(kind):
		return _signal_textures[kind]
	const SIZE := 48
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var mid := Vector2(SIZE, SIZE) * 0.5
	for y in SIZE:
		for x in SIZE:
			if Vector2(x + 0.5, y + 0.5).distance_to(mid) <= 22.0:
				img.set_pixel(x, y, Color(1, 1, 1, 0.3))
	var rects: Array = SIGNAL_RECTS.get(kind, [])
	for r: Rect2 in rects:
		img.fill_rect(Rect2i(Rect2(r.position + mid, r.size).grow(2.0)), Color.BLACK)
	for r: Rect2 in rects:
		img.fill_rect(Rect2i(Rect2(r.position + mid, r.size)), Color.WHITE)
	_signal_textures[kind] = ImageTexture.create_from_image(img)
	return _signal_textures[kind]


## Two little open hands, palms out, with a ring behind them in the player's colour.
func _draw_hands(at: Vector2, color: Color) -> void:
	draw_circle(at, 22.0, Color(color, 0.25))
	for side in [-1.0, 1.0]:
		var c: Vector2 = at + Vector2(side * 11.0, 0)
		draw_rect(Rect2(c + Vector2(-6, -2), Vector2(12, 12)), Color.BLACK)
		for k in 4:
			draw_rect(Rect2(c + Vector2(-6 + k * 3, -11), Vector2(3, 10)), Color.BLACK)
		draw_rect(Rect2(c + Vector2(-5, -1), Vector2(10, 10)), Color.WHITE)
		for k in 4:
			draw_rect(Rect2(c + Vector2(-5 + k * 3, -10), Vector2(2, 9)), Color.WHITE)
		draw_rect(Rect2(c + Vector2(side * 6 - 1, 2), Vector2(3, 5)), Color.WHITE)  # thumb


## The throw that pressing GRAB now would make, as fading dots. A pass is drawn
## out to its catcher; any other throw is traced (with the thrown player's
## gravity) until it would hit something solid.
func _draw_throw(p: Player, rider: Player) -> void:
	var tower := p.grounded and rider.carried != null
	var catcher: Player = null if tower else Stacking.pass_target(p, rider, world.players)
	var v: Vector2
	if tower:
		v = Vector2(Tuning.TOWER_THROW.x * p.facing, Tuning.TOWER_THROW.y)
	else:
		v = Stacking.throw_velocity(p, rider, world.players)
	var span := MAX_TIME
	if catcher != null:
		span = clampf(rider.position.distance_to(catcher.position) / Tuning.PASS_SPEED, Tuning.PASS_TIME_MIN, Tuning.PASS_TIME_MAX)
	# step it like the sim does: gravity, the fall cap, stop at the first wall or floor
	var pts := PackedVector2Array()
	var pos := rider.position
	var vel := v
	var t := 0.0
	while t < span:
		vel.y = minf(vel.y + Tuning.GRAVITY * SIM_STEP, Tuning.MAX_FALL)
		pos += vel * SIM_STEP
		t += SIM_STEP
		if world.level.is_solid_cell(Level.cell_of(pos + Vector2(0, Tuning.FEET_Y))):
			break
		pts.append(pos)
	_draw_dots(pts, Session.look_color(p.color), catcher == null)  # (the thrower's colour)


## The lock-on (Aim2D): turning brackets round what the throw will land on, red.
func _draw_lock(aim: Dictionary) -> void:
	if aim.is_empty():
		return
	var at: Vector2 = aim.mid
	var r := 30.0 + sin(_t * 8.0) * 3.0
	var red := Color(1.0, 0.3, 0.25)
	for k in 4:
		var a0 := _t * 2.0 + k * TAU / 4.0
		draw_arc(at, r, a0, a0 + 0.9, 8, Color(0, 0, 0, 0.75), 7.0)
		draw_arc(at, r, a0, a0 + 0.9, 8, red, 4.0)
	draw_circle(at, 4.0, Color(0, 0, 0, 0.75))
	draw_circle(at, 2.5, red)


## A throw's path as crawling dots, fading out along it, and (`landing`) a ring where it comes down.
func _draw_dots(pts: PackedVector2Array, color: Color, landing: bool) -> void:
	if pts.is_empty():
		return
	var alpha := 1.0
	var crawl := fmod(_t * 3.0, 1.0)
	for i in DOTS:
		var k := (i + crawl) / DOTS
		var at := pts[mini(int(k * (pts.size() - 1)), pts.size() - 1)]
		draw_circle(at, 7.0, Color(0, 0, 0, 0.85 - 0.3 * k))
		draw_circle(at, 5.0, Color(color, alpha - 0.4 * k))
	if landing:  # where it comes down
		var end := pts[pts.size() - 1]
		draw_arc(end, 12.0, 0.0, TAU, 20, Color(0, 0, 0, 0.6), 5.0)
		draw_arc(end, 12.0, 0.0, TAU, 20, Color(1, 1, 1, 0.8), 3.0)
