class_name Doves extends Control

## White doves flying up over the results: peace, and the Holy Spirit's sign. Drawn smooth in code, a few seconds,
## then gone. Presentation only.

const COUNT := 7
const TIME := 5.0

var _t := 0.0
var _birds: Array = []  # [start x (0-1), delay, drift (0-1), size, flap speed, sway]


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in COUNT:
		var left := i % 2 == 0  # (up the sides: never over the words)
		_birds.append([randf_range(0.02, 0.2) if left else randf_range(0.8, 0.98), i * 0.22 + randf() * 0.2,
			randf_range(-0.05, 0.05), randf_range(0.8, 1.35), randf_range(9.0, 12.0), randf() * TAU])


func _process(delta: float) -> void:
	_t += delta
	if _t > TIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	for b: Array in _birds:
		var k := (_t - float(b[1])) / 3.2
		if k <= 0.0 or k >= 1.0:
			continue
		var s := size.y / 1080.0 * 34.0 * float(b[3])
		var at := Vector2((float(b[0]) + float(b[2]) * k) * size.x + sin(k * 5.0 + float(b[5])) * s, lerpf(size.y + s * 2.0, -s * 3.0, k))
		_dove(at, s, sin(_t * float(b[4]) + float(b[5])), -1.0 if float(b[0]) > 0.5 else 1.0)


## One dove, facing `way`: tail, body, head and beak, a wing each side of the body beating with `flap` (-1 to 1).
func _dove(at: Vector2, s: float, flap: float, way: float) -> void:
	draw_set_transform(at, -0.55 * way, Vector2(way, 1.0) * s)
	var ink := Color(0.16, 0.2, 0.34)
	var white := Color(0.98, 0.98, 1.0)
	var shade := Color(0.8, 0.86, 0.97)
	var tip := -1.25 * flap
	var far := PackedVector2Array([Vector2(0.25, -0.1), Vector2(0.05, tip * 0.9), Vector2(-0.45, tip), Vector2(-0.4, -0.05)])
	var near := PackedVector2Array([Vector2(0.35, 0.0), Vector2(0.0, tip * 0.95), Vector2(-0.65, tip * 1.05), Vector2(-0.7, tip * 0.6), Vector2(-0.45, 0.08)])
	var body := PackedVector2Array([Vector2(-1.25, -0.22), Vector2(-0.6, -0.14), Vector2(0.2, -0.26), Vector2(0.62, -0.3), Vector2(0.86, -0.22),
		Vector2(1.08, -0.08), Vector2(0.84, -0.02), Vector2(0.6, 0.18), Vector2(0.1, 0.32), Vector2(-0.5, 0.16), Vector2(-1.3, 0.14)])
	for part: Array in [[far, shade], [body, white], [near, white]]:
		var p: PackedVector2Array = part[0]
		if absf(tip) > 0.12 or part[0] == body:
			draw_colored_polygon(p, part[1])
		var edge := p.duplicate()
		edge.append(p[0])
		draw_polyline(edge, ink, 0.07, true)
	draw_circle(Vector2(0.72, -0.16), 0.045, ink)
	draw_set_transform(Vector2.ZERO)
