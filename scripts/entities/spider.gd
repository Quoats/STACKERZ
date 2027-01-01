extends Enemy

## A spider waiting up high (put it just under a ceiling). When a player walks
## underneath, it drops on its thread to their height (or the floor), hangs
## there a moment, then climbs back up. Stomp it or spin it.

enum S { WAIT, DROP, HANG, CLIMB }

const DROP_SPEED := 560.0
const CLIMB_SPEED := 150.0
const MAX_DROP := 8.0 * 64.0
const WIDTH := 80.0     # how far to either side it notices someone below
const HANG := 1.0
const REST := 0.8       # back at the top: waits this long before dropping again

var state := S.WAIT
var state_t := 0.0
var anchor := Vector2.ZERO
var stop_y := 0.0


func setup() -> void:
	super()
	size = Vector2(40, 34)
	anchor = position
	set_sprite("spider", "idle")
	add_child(Silk.new(self))
	state_t = REST


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	state_t += dt
	match state:
		S.WAIT:
			if state_t < REST:
				return
			for p in world.players:
				var below := p.position.y + Tuning.FEET_Y - position.y
				if not p.is_dead() and absf(p.position.x - position.x) < WIDTH and below > 0.0 and below < MAX_DROP:
					stop_y = p.position.y + Tuning.FEET_Y
					_to(S.DROP, "drop")
					break
		S.DROP:
			position.y = move_toward(position.y, stop_y, DROP_SPEED * dt)
			if position.y >= stop_y or world.level.is_solid_cell(Level.cell_of(position + Vector2(0, 2))):
				_to(S.HANG, "drop")
		S.HANG:
			if state_t >= HANG:
				_to(S.CLIMB, "climb")
		S.CLIMB:
			position.y = move_toward(position.y, anchor.y, CLIMB_SPEED * dt)
			if position.y <= anchor.y:
				_to(S.WAIT, "idle")
	velocity = Vector2.ZERO


func stomped(_p: Player) -> void:
	flip_die(0.0)


func _to(s: S, anim: String) -> void:
	state = s
	state_t = 0.0
	play(anim)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, state_t, stop_y]))


## The silk line up to where it hangs from (presentation only).
class Silk extends Node2D:
	var spider
	var _top := INF

	func _init(s) -> void:
		spider = s
		z_index = -1

	func _process(_d: float) -> void:
		visible = not spider.dying
		var top: float = spider.anchor.y - spider.position.y
		if top != _top:  # (hanging still: the same line)
			_top = top
			queue_redraw()

	func _draw() -> void:
		var top: float = spider.anchor.y - spider.position.y - spider.size.y + 6.0
		if top < -2.0:
			draw_line(Vector2(0, top), Vector2(0, -spider.size.y + 6.0), Color(0.92, 0.92, 0.98, 0.85), 2.0)
