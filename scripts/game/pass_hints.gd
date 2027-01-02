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
const FLOW := 0.8          # a stack's path: how many of its colours go by a second
const SIM_STEP := 1.0 / 60.0
const MAX_TIME := 1.4      # how far ahead a plain throw's path is traced (s)
const SAYS_SHEET := "res://assets/gen/bot_says.png"  # what bots say (BotPal.SAYS), in a row (tools/make_bot_says.py)
const SAYS_CELL := 128.0
const COMMANDS_SHEET := "res://assets/gen/bot_commands.png"  # the bot commands' pictures, in WheelInput.BOT_KINDS' order (the same tool)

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
		var shows: bool = StackSync.thrower(p, world._devices) == p  # (one path a stack)
		if p.carried != null and shows and not p.carried.dead:
			_draw_throw(p, p.carried)
			if (p.carrier == null and p.grounded and p.carried.carried != null) or Stacking.pass_target(p, p.carried, world.players) == null:
				_draw_lock(Aim2D.target(p, p.carried.position, p.carried))
		elif shows and p.held_prop != null and p.held_prop.alive and p.held_prop.call("held_by", p):
			var aim := Aim2D.target(p, p.position + Vector2(0, -80.0))
			_draw_dots(p.held_prop.call("throw_path", MAX_TIME), StackSync.colours(p), aim.is_empty())  # (the thrower's colour, or the whole stack's in turn)
			_draw_lock(aim)
		elif p.weapon() == "fire_flower" and p.mount == "" and p.carried == null and p.carrier == null:  # (nobody shoots from a stack)
			_draw_lock(Aim2D.target(p, p.position + Player.FIRE_HAND * Vector2(p.facing, 1.0), null, true))
		elif world.minigame != null:
			var ball := _ball_of(p)
			if ball != null:
				var to: Player = ball.call("throw_target", p)
				_draw_dots(ball.call("throw_path", p, MAX_TIME),
					StackSync.colours(p), to == null)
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
		and p.held_prop == null and p.mount == "" and p.pound == Player.Pound.NONE


## A bot command over someone's head: a ring in their colour and its picture.
func _draw_signal(at: Vector2, kind: String, color: Color) -> void:
	var tex := signal_texture(kind)
	if tex == null:
		return
	draw_circle(at, 25.0, Color(color, 0.4), true, -1.0, true)
	draw_texture_rect(tex, Rect2(at - Vector2(22.0, 22.0), Vector2(44.0, 44.0)), false)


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


## A bot command's picture (null: there's no such command), for the wheel and the bubbles.
static func signal_texture(kind: String) -> Texture2D:
	var i := WheelInput.BOT_KINDS.find(kind)
	if i >= 0 and not _signal_textures.has(kind):
		var t := AtlasTexture.new()
		t.atlas = load(COMMANDS_SHEET)
		t.region = Rect2(i * SAYS_CELL, 0.0, SAYS_CELL, SAYS_CELL)
		_signal_textures[kind] = t
	return _signal_textures.get(kind)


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
	var tower := p.carrier == null and p.grounded and rider.carried != null
	var catcher: Player = null if tower else Stacking.pass_target(p, rider, world.players)
	var v: Vector2
	if tower:
		v = Stacking.tower_velocity(p)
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
	_draw_dots(pts, StackSync.colours(p), catcher == null)


## The lock-on (Aim2D): turning brackets round what the throw will land on, red.
func _draw_lock(aim: Dictionary) -> void:
	if aim.is_empty():
		return
	var at: Vector2 = aim.mid
	var r := 30.0 + sin(_t * 8.0) * 3.0
	var red := Session.look_color((aim.player as Player).color) if aim.has("call") else Color(1.0, 0.3, 0.25)  # (a friend calling for it: their colour)
	for k in 4:
		var a0 := _t * 2.0 + k * TAU / 4.0
		draw_arc(at, r, a0, a0 + 0.9, 8, Color(0, 0, 0, 0.75), 7.0)
		draw_arc(at, r, a0, a0 + 0.9, 8, red, 4.0)
	draw_circle(at, 4.0, Color(0, 0, 0, 0.75))
	draw_circle(at, 2.5, red)


## A throw's path as crawling dots, in `cols` flowing along it, fading out, and (`landing`) a ring where it comes down.
func _draw_dots(pts: PackedVector2Array, cols: PackedColorArray, landing: bool) -> void:
	if pts.is_empty():
		return
	var alpha := 1.0
	var crawl := fmod(_t * 3.0, 1.0)
	for i in DOTS:
		var k := (i + crawl) / DOTS
		var at := pts[mini(int(k * (pts.size() - 1)), pts.size() - 1)]
		draw_circle(at, 7.0, Color(0, 0, 0, 0.85 - 0.3 * k))
		draw_circle(at, 5.0, Color(StackSync.blend(cols, _t * FLOW - k * 1.5), alpha - 0.4 * k))
	if landing:  # where it comes down
		var end := pts[pts.size() - 1]
		draw_arc(end, 12.0, 0.0, TAU, 20, Color(0, 0, 0, 0.6), 5.0)
		draw_arc(end, 12.0, 0.0, TAU, 20, Color(1, 1, 1, 0.8), 3.0)
