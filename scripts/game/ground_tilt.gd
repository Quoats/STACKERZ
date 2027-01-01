class_name GroundTilt extends Node2D

## Presentation only: what's drawn under this node leans with the ground and sits on its
## real surface. A body's collision box rests on a slope by its downhill corner, so its
## feet would hover; this lowers the art onto the slope (Level.surface_y) and tilts it to
## the slope's angle, eased. The body, its box and the simulation are never touched (so
## lockstep online play is unaffected). Off the ground it swings back upright on a soft spring.
##
## The parent is the body (Player or Entity). `pivot`: its feet, in the parent's space.

const MAX_TILT := 0.9   # radians: steeper ground than this (walls) is never leaned against
const SAMPLE := 10.0    # px either side of the feet where the slope is measured
const MAX_GAP := 34.0   # px: a feet-to-ground gap above this is a jump, not a slope

var pivot := Vector2.ZERO
var _angle := 0.0
var _gap := 0.0
var _spin := 0.0   # rad/s: off the ground the lean swings back upright on a spring, not snapped

const AIR_STIFF := 70.0   # (off the ground: a soft spring, with a little overshoot...)
const AIR_DAMP := 10.0    # (...that settles in about half a second)

var _level: Level = null
var _still_at := Vector2.INF  # where the body stood when its lean last settled (it rests until it moves)
var _placing := false  # (our own lean being set: not the body moving)


func _ready() -> void:
	set_notify_transform(true)  # (settled, it sleeps - no call a frame - till the body moves it: _notification)


func _notification(what: int) -> void:
	if (what == NOTIFICATION_TRANSFORM_CHANGED and not _placing or what == NOTIFICATION_VISIBILITY_CHANGED) and not is_processing():
		set_process(true)


func _process(delta: float) -> void:
	var body := get_parent() as Node2D
	if body == null:
		return
	if body.global_position == _still_at:
		set_process(false)  # (settled and hasn't moved: back to sleep. The engine tells of our own lean a moment late,
		return              # as if the body had moved, so settling always wakes it this once)
	if not body.visible:
		set_process(false)  # (hidden: asleep till it's shown or moves)
		return
	var target_a := 0.0
	var target_gap := 0.0
	var level := _level
	if level == null or not is_instance_valid(level):
		var w: Variant = body.get("world")
		if w != null and is_instance_valid(w):
			level = (w as Node).get("level") as Level
			_level = level
	var on_ground := level != null and _grounded(body)
	if on_ground:
		var feet := body.global_position + pivot
		var s := level.surface_y(feet.x, feet.y + 2.0)
		if s != INF and s - feet.y > -8.0 and s - feet.y < MAX_GAP:
			var l := level.surface_y(feet.x - SAMPLE, s)
			var r := level.surface_y(feet.x + SAMPLE, s)
			if l != INF and r != INF:
				target_a = clampf(atan2(r - l, SAMPLE * 2.0), -MAX_TILT, MAX_TILT)
			target_gap = maxf(s - feet.y, 0.0)
	if on_ground:
		var k := 1.0 - exp(-14.0 * delta)
		var was := _angle
		_angle = lerp_angle(_angle, target_a, k)
		_spin = (_angle - was) / maxf(delta, 0.0001)  # (carried into the air on a jump)
		_gap = lerpf(_gap, target_gap, 1.0 - exp(-30.0 * delta))
	else:  # in the air: sway back upright, and the slope's drop eases away
		_spin += (-AIR_STIFF * _angle - AIR_DAMP * _spin) * delta
		_angle += _spin * delta
		_gap = lerpf(_gap, 0.0, 1.0 - exp(-8.0 * delta))
	_placing = true
	rotation = _angle
	position = pivot + Vector2(0.0, _gap) - pivot.rotated(_angle)  # turn about the feet
	_placing = false
	var settled := on_ground and absf(_angle - target_a) < 0.0005 and absf(_gap - target_gap) < 0.05 \
		or not on_ground and absf(_angle) < 0.0005 and absf(_spin) < 0.01 and _gap < 0.05  # (upright in the air: a coin, a flyer)
	_still_at = body.global_position if settled else Vector2.INF
	if settled:
		set_process(false)  # (asleep till the body moves)


## Standing on something: a moving body on the floor, or one placed on the ground for good
## (a chest, a burrowing mole: `ground_tilt_always`).
static func _grounded(body: Node2D) -> bool:
	if body.get("ground_tilt_always") == true:  # (most bodies don't have it: null)
		return true
	if body is Player and (body as Player).carrier != null:
		return false  # (on someone's head: it leans with them, not with whatever ground is near)
	return body is CharacterBody2D and (body as CharacterBody2D).is_on_floor()
