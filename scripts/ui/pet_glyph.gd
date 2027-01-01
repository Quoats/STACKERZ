class_name PetGlyph extends Control

## The pets' own little pictures - a heart, a ball, a paw, each power's sign - drawn smooth at any size, with the
## ink edge everything else has. The pet menus (PetMenuView), the pet card (PetCard) and its buttons use them.

const INK := Color("#1f1420")

var kind := "paw":
	set(k):
		if k != kind:
			kind = k
			queue_redraw()
var tint := Color.WHITE:
	set(c):
		if c != tint:
			tint = c
			queue_redraw()


func _init(p_kind := "paw", p_tint := Color.WHITE, px := 30.0) -> void:
	kind = p_kind
	tint = p_tint
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## A filled shape (0..1 across) with an ink edge round it.
func _shape(pts: PackedVector2Array, c: Color) -> void:
	var s := minf(size.x, size.y)
	var off := (size - Vector2(s, s)) * 0.5
	var out := PackedVector2Array()
	for p in pts:
		out.append(off + p * s)
	draw_colored_polygon(out, c)
	out.append(out[0])
	out.append(out[1])
	draw_polyline(out, INK, maxf(s * 0.07, 1.5), true)


func _dot(at: Vector2, r: float, c: Color, edge := true) -> void:
	var s := minf(size.x, size.y)
	var p := (size - Vector2(s, s)) * 0.5 + at * s
	if edge:
		draw_circle(p, r * s + maxf(s * 0.035, 0.8), INK, true, -1.0, true)
	draw_circle(p, r * s - (maxf(s * 0.035, 0.8) if edge else 0.0), c, true, -1.0, true)


func _line(pts: PackedVector2Array, c: Color, w: float) -> void:
	var s := minf(size.x, size.y)
	var off := (size - Vector2(s, s)) * 0.5
	var out := PackedVector2Array()
	for p in pts:
		out.append(off + p * s)
	draw_polyline(out, c, w * s, true)


static func _arc(at: Vector2, r: Vector2, from: float, to: float, n := 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n + 1:
		var a := deg_to_rad(lerpf(from, to, float(i) / n))
		out.append(at + Vector2(cos(a) * r.x, sin(a) * r.y))
	return out


static func star(r := 0.44, inner := 0.5, n := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n * 2:
		var a := -PI * 0.5 + PI * i / n
		out.append(Vector2(0.5, 0.52) + Vector2(cos(a), sin(a)) * r * (1.0 if i % 2 == 0 else inner))
	return out


static func heart() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		out.append(Vector2(0.5 + 0.0265 * 16.0 * pow(sin(t), 3), 0.47 - 0.0265 * (13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))))
	return out


func _draw() -> void:
	var light := tint.lightened(0.45)
	match kind:
		"heart":
			_shape(heart(), tint)
			_dot(Vector2(0.33, 0.33), 0.065, light, false)
		"ball":
			_dot(Vector2(0.5, 0.5), 0.42, tint)
			_line(_arc(Vector2(0.1, 0.5), Vector2(0.28, 0.4), -58, 58), Color.WHITE, 0.08)
			_line(_arc(Vector2(0.9, 0.5), Vector2(0.28, 0.4), 122, 238), Color.WHITE, 0.08)
		"treat":  # (a biscuit bone)
			for at: Vector2 in [Vector2(0.2, 0.38), Vector2(0.2, 0.62), Vector2(0.8, 0.38), Vector2(0.8, 0.62)]:
				_dot(at, 0.155, tint)
			_shape(PackedVector2Array([Vector2(0.22, 0.39), Vector2(0.78, 0.39), Vector2(0.78, 0.61), Vector2(0.22, 0.61)]), tint)
			for at: Vector2 in [Vector2(0.2, 0.4), Vector2(0.2, 0.6), Vector2(0.8, 0.4), Vector2(0.8, 0.6)]:
				_dot(at, 0.1, tint, false)
			_line(PackedVector2Array([Vector2(0.3, 0.46), Vector2(0.6, 0.46)]), light, 0.05)
		"paw":
			for at: Vector2 in [Vector2(0.17, 0.45), Vector2(0.37, 0.24), Vector2(0.63, 0.24), Vector2(0.83, 0.45)]:
				_dot(at, 0.125, tint)
			_shape(_arc(Vector2(0.5, 0.68), Vector2(0.27, 0.22), 0, 345, 22), tint)
			_dot(Vector2(0.42, 0.61), 0.05, light, false)
		"star":
			_shape(star(), tint)
			_dot(Vector2(0.42, 0.42), 0.055, light, false)
		"home":
			_shape(PackedVector2Array([Vector2(0.22, 0.45), Vector2(0.78, 0.45), Vector2(0.78, 0.88), Vector2(0.22, 0.88)]), tint.lightened(0.5))
			_shape(PackedVector2Array([Vector2(0.06, 0.5), Vector2(0.5, 0.1), Vector2(0.94, 0.5)]), tint)
			_shape(PackedVector2Array([Vector2(0.41, 0.6), Vector2(0.59, 0.6), Vector2(0.59, 0.88), Vector2(0.41, 0.88)]), tint.darkened(0.45))
		"bell":
			_dot(Vector2(0.5, 0.84), 0.1, tint.darkened(0.3))
			var b := _arc(Vector2(0.5, 0.42), Vector2(0.26, 0.3), 180, 360)
			b.append_array(PackedVector2Array([Vector2(0.78, 0.66), Vector2(0.9, 0.78), Vector2(0.1, 0.78), Vector2(0.22, 0.66)]))
			_shape(b, tint)
			_line(_arc(Vector2(0.5, 0.42), Vector2(0.15, 0.19), 185, 250), light, 0.06)
		"find":  # (a magnifying glass)
			_line(PackedVector2Array([Vector2(0.6, 0.6), Vector2(0.88, 0.88)]), INK, 0.26)
			_line(PackedVector2Array([Vector2(0.62, 0.62), Vector2(0.87, 0.87)]), tint, 0.15)
			_dot(Vector2(0.4, 0.4), 0.32, tint)
			_dot(Vector2(0.4, 0.4), 0.2, Color("#1a2036"), false)
			_line(_arc(Vector2(0.4, 0.4), Vector2(0.13, 0.13), 190, 260), light, 0.06)
		"wave":  # (bye: a door's arrow out)
			_shape(PackedVector2Array([Vector2(0.1, 0.38), Vector2(0.5, 0.38), Vector2(0.5, 0.16), Vector2(0.92, 0.5), Vector2(0.5, 0.84), Vector2(0.5, 0.62), Vector2(0.1, 0.62)]), tint)
		"pull":  # (a magnet)
			var m := _arc(Vector2(0.5, 0.42), Vector2(0.38, 0.34), 180, 360)
			m.append_array(PackedVector2Array([Vector2(0.88, 0.88), Vector2(0.64, 0.88)]))
			m.append_array(_arc(Vector2(0.5, 0.44), Vector2(0.14, 0.13), 360, 180))
			m.append_array(PackedVector2Array([Vector2(0.36, 0.88), Vector2(0.12, 0.88)]))
			_shape(m, tint)
			for x in [0.12, 0.64]:
				_shape(PackedVector2Array([Vector2(x, 0.7), Vector2(x + 0.24, 0.7), Vector2(x + 0.24, 0.88), Vector2(x, 0.88)]), Color.WHITE)
		"swim":  # (two waves)
			for y: float in [0.36, 0.66]:
				var w := PackedVector2Array()
				for i in 21:
					w.append(Vector2(0.08 + 0.042 * i, y - sin(i * 0.63) * 0.1))
				_line(w, INK, 0.24)
				_line(w, tint, 0.13)
		"sniff":  # (a nose)
			var n := _arc(Vector2(0.5, 0.42), Vector2(0.4, 0.3), 170, 370)
			n.append_array(PackedVector2Array([Vector2(0.62, 0.74), Vector2(0.5, 0.82), Vector2(0.38, 0.74)]))
			_shape(n, tint)
			_dot(Vector2(0.34, 0.47), 0.075, INK, false)
			_dot(Vector2(0.66, 0.47), 0.075, INK, false)
			_dot(Vector2(0.42, 0.24), 0.05, light, false)
		"lucky":  # (a clover)
			_line(PackedVector2Array([Vector2(0.5, 0.5), Vector2(0.6, 0.94)]), INK, 0.14)
			_line(PackedVector2Array([Vector2(0.5, 0.5), Vector2(0.59, 0.91)]), tint.darkened(0.25), 0.07)
			for at: Vector2 in [Vector2(0.5, 0.24), Vector2(0.25, 0.46), Vector2(0.75, 0.46), Vector2(0.5, 0.64)]:
				_dot(at, 0.18, tint)
			_dot(Vector2(0.5, 0.45), 0.12, tint, false)
		"wise":  # (an open book)
			_shape(PackedVector2Array([Vector2(0.5, 0.28), Vector2(0.28, 0.18), Vector2(0.06, 0.22), Vector2(0.06, 0.78), Vector2(0.28, 0.74), Vector2(0.5, 0.84)]), Color("#fff6e0"))
			_shape(PackedVector2Array([Vector2(0.5, 0.28), Vector2(0.72, 0.18), Vector2(0.94, 0.22), Vector2(0.94, 0.78), Vector2(0.72, 0.74), Vector2(0.5, 0.84)]), tint)
			for y: float in [0.38, 0.52]:
				_line(PackedVector2Array([Vector2(0.15, y - 0.02), Vector2(0.38, y + 0.04)]), tint.darkened(0.2), 0.05)
		"brave":  # (a shield)
			_shape(PackedVector2Array([Vector2(0.5, 0.06), Vector2(0.88, 0.2), Vector2(0.84, 0.56), Vector2(0.68, 0.8), Vector2(0.5, 0.94), Vector2(0.32, 0.8), Vector2(0.16, 0.56), Vector2(0.12, 0.2)]), tint)
			_line(PackedVector2Array([Vector2(0.5, 0.28), Vector2(0.5, 0.68)]), Color.WHITE, 0.1)
			_line(PackedVector2Array([Vector2(0.34, 0.42), Vector2(0.66, 0.42)]), Color.WHITE, 0.1)
