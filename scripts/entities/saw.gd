extends Entity

## A spinning saw blade that ping-pongs along a path ("dx,dy dx,dy ..." in tiles,
## like a moving platform) and hurts whoever touches it. Can't be beaten.
## With a channel set it only moves while that channel is on.

const Mover := preload("res://scripts/entities/mover.gd")

var origin := Vector2.ZERO
var path: Array[Vector2] = []
var speed := 120.0
var target := 1
var step_dir := 1


func setup() -> void:
	always_active = true
	speed = float(prop("speed", 120))
	origin = Vector2(float(def.px), float(def.py)) if def.has("px") else Level.cell_rect(cell()).get_center()
	path = Mover.parse_path(str(prop("path", "0,0 4,0")))
	position = origin + path[0]
	size = Vector2(46, 46)
	set_sprite("saw", "spin")
	sprite.offset = Vector2.ZERO  # spins around its middle


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	var ch := int(prop("channel", 0))
	if (ch > 0 and not world.channel(ch)) or path.size() < 2:
		return
	var goal := origin + path[target]
	var stride := speed * dt
	if position.distance_to(goal) <= stride:
		position = goal
		if target + step_dir < 0 or target + step_dir >= path.size():
			step_dir = -step_dir
		target += step_dir
	else:
		position = position.move_toward(goal, stride)


func bot_hazard() -> Rect2:
	return hit_rect().grow(10.0)


func bot_hurts() -> Array:
	var ch := int(prop("channel", 0))
	if (ch > 0 and not world.channel(ch)) or path.size() < 2:
		return super()
	var go := PackedVector2Array()
	var at := position
	var to := target
	var way := step_dir
	for k in 33:  # (as tick() goes, four at a time)
		go.append(at - position)
		var left := speed * 4.0 / 60.0
		for turns in 3:
			var goal := origin + path[to]
			var far := at.distance_to(goal)
			if far > left:
				at = at.move_toward(goal, left)
				break
			at = goal
			left -= far
			if to + way < 0 or to + way >= path.size():
				way = -way
			to += way
	return [[bot_hazard().grow(4.0), Vector2.ZERO, false, go]]


func touch(p: Player) -> void:
	p.hurt()


func _process(delta: float) -> void:
	sprite.rotation += delta * 9.0


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([target, step_dir]))
