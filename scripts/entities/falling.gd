extends Entity

## Shakes when someone stands on it, then drops. Comes back after a while.

enum S { IDLE, SHAKE, FALL, GONE }

const SHAKE_TIME := 0.45
const RETURN_TIME := 3.0

var state := S.IDLE
var timer := 0.0
var w := 3
var origin := Vector2.ZERO
var body: AnimatableBody2D


func setup() -> void:
	early = true
	always_active = true
	w = clampi(int(prop("w", 3)), 1, 12)
	var c := cell()
	origin = Vector2(c.x * TILE + w * TILE * 0.5, c.y * TILE + 12)
	position = origin
	size = Vector2(w * TILE, 24)
	body = preload("res://scripts/entities/mover.gd").make_platform(self, w, "falling")


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func tick(dt: float) -> void:
	match state:
		S.IDLE:
			if _stood_on():
				state = S.SHAKE
				timer = SHAKE_TIME
				Sfx.play(&"bump", position, 0.7)
		S.SHAKE:
			timer -= dt
			body.position = position + Vector2(3.0 if int(timer * 30.0) % 2 == 0 else -3.0, 0.0)
			if timer <= 0.0:
				body.position = position
				state = S.FALL
				velocity.y = 0.0
		S.FALL:
			velocity.y = minf(velocity.y + 1600.0 * dt, 900.0)
			position.y += velocity.y * dt
			body.position = position
			if position.y > world.level.bounds.end.y + 64.0:
				state = S.GONE
				timer = RETURN_TIME
				body.get_node("Shape").set_deferred(&"disabled", true)
				visible = false
				body.visible = false
		S.GONE:
			timer -= dt
			if timer <= 0.0:
				state = S.IDLE
				position = origin
				body.position = position
				velocity = Vector2.ZERO
				body.get_node("Shape").set_deferred(&"disabled", false)
				visible = true
				body.visible = true
				reset_physics_interpolation()
				body.reset_physics_interpolation()


func _stood_on() -> bool:
	var top := position.y - 12.0
	for p in world.bodies():
		if p.is_dead() or p.carrier != null or not p.grounded:
			continue
		if absf(p.position.x - position.x) < size.x * 0.5 + 10.0 and absf(p.position.y + Tuning.FEET_Y - top) < 6.0:
			return true
	return false


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
