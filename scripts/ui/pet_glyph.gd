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
		"sky":  # (a coin with wings)
			for side: float in [-1.0, 1.0]:
				_shape(PackedVector2Array([Vector2(0.5 + side * 0.16, 0.56), Vector2(0.5 + side * 0.48, 0.18), Vector2(0.5 + side * 0.46, 0.44),
					Vector2(0.5 + side * 0.38, 0.5), Vector2(0.5 + side * 0.4, 0.62), Vector2(0.5 + side * 0.2, 0.74)]), Color.WHITE)
			_dot(Vector2(0.5, 0.56), 0.25, Color("#ffd23a"))
			_line(PackedVector2Array([Vector2(0.5, 0.45), Vector2(0.5, 0.67)]), Color("#b06a10"), 0.08)
		"jackpot":  # (a heap of coins, one flying out)
			for at: Vector2 in [Vector2(0.2, 0.78), Vector2(0.5, 0.78), Vector2(0.8, 0.78), Vector2(0.35, 0.55), Vector2(0.65, 0.55), Vector2(0.5, 0.25)]:
				_dot(at, 0.17, tint)
				_dot(at + Vector2(-0.04, -0.05), 0.05, Color.WHITE, false)
		"share":  # (a coin with a heart on it)
			_dot(Vector2(0.5, 0.5), 0.44, Color("#ffd23a"))
			var small := PackedVector2Array()
			for h in heart():
				small.append(Vector2(0.5, 0.52) + (h - Vector2(0.5, 0.47)) * 0.62)
			_shape(small, tint)
		"chest":
			_shape(PackedVector2Array([Vector2(0.1, 0.48), Vector2(0.9, 0.48), Vector2(0.9, 0.86), Vector2(0.1, 0.86)]), tint)
			var lid := _arc(Vector2(0.5, 0.46), Vector2(0.4, 0.3), 180, 360)
			_shape(lid, tint.lightened(0.2))
			_shape(PackedVector2Array([Vector2(0.41, 0.4), Vector2(0.59, 0.4), Vector2(0.59, 0.62), Vector2(0.41, 0.62)]), Color("#ffd23a"))
		"spring":  # (a coil with a cap, pushing up)
			var coil := PackedVector2Array([Vector2(0.24, 0.9), Vector2(0.76, 0.8), Vector2(0.24, 0.68), Vector2(0.76, 0.56), Vector2(0.24, 0.44), Vector2(0.76, 0.34)])
			_line(coil, INK, 0.19)
			_line(coil, tint, 0.1)
			_shape(PackedVector2Array([Vector2(0.16, 0.12), Vector2(0.84, 0.12), Vector2(0.84, 0.3), Vector2(0.16, 0.3)]), light)
		"zoom":  # (a bolt)
			_shape(PackedVector2Array([Vector2(0.6, 0.05), Vector2(0.18, 0.56), Vector2(0.45, 0.56), Vector2(0.36, 0.95), Vector2(0.82, 0.4), Vector2(0.54, 0.4)]), tint)
		"feather":
			_shape(PackedVector2Array([Vector2(0.86, 0.08), Vector2(0.56, 0.14), Vector2(0.3, 0.36), Vector2(0.22, 0.62), Vector2(0.26, 0.76), Vector2(0.48, 0.74),
				Vector2(0.58, 0.62), Vector2(0.72, 0.56), Vector2(0.74, 0.44), Vector2(0.86, 0.34)]), tint)
			_line(PackedVector2Array([Vector2(0.1, 0.92), Vector2(0.4, 0.58), Vector2(0.74, 0.22)]), tint.darkened(0.45), 0.06)
		"cloud":
			for at: Vector3 in [Vector3(0.25, 0.6, 0.18), Vector3(0.75, 0.6, 0.18), Vector3(0.42, 0.42, 0.23), Vector3(0.64, 0.46, 0.18), Vector3(0.5, 0.64, 0.2)]:
				_dot(Vector2(at.x, at.y), at.z, tint)
			for at: Vector3 in [Vector3(0.25, 0.6, 0.145), Vector3(0.75, 0.6, 0.145), Vector3(0.42, 0.42, 0.195), Vector3(0.64, 0.46, 0.145), Vector3(0.5, 0.64, 0.165)]:
				_dot(Vector2(at.x, at.y), at.z, tint, false)
			_dot(Vector2(0.36, 0.36), 0.06, Color.WHITE, false)
		"roll":  # (a curled-up ball, rolling)
			_dot(Vector2(0.58, 0.48), 0.33, tint)
			_line(_arc(Vector2(0.58, 0.48), Vector2(0.18, 0.18), 20, 300), tint.darkened(0.45), 0.08)
			for y: float in [0.3, 0.5, 0.7]:
				_line(PackedVector2Array([Vector2(0.03, y), Vector2(0.18, y)]), light, 0.07)
			_line(PackedVector2Array([Vector2(0.12, 0.92), Vector2(0.94, 0.92)]), light, 0.07)
		"sticky":  # (a paw on a wall)
			_shape(PackedVector2Array([Vector2(0.72, 0.04), Vector2(0.94, 0.04), Vector2(0.94, 0.96), Vector2(0.72, 0.96)]), Color("#8a7a9a"))
			_dot(Vector2(0.44, 0.52), 0.2, tint)
			for at: Vector2 in [Vector2(0.62, 0.22), Vector2(0.72, 0.42), Vector2(0.72, 0.64), Vector2(0.62, 0.82)]:
				_dot(at, 0.1, tint)
		"bounty":  # (a target)
			_dot(Vector2(0.5, 0.5), 0.43, tint)
			_dot(Vector2(0.5, 0.5), 0.29, Color.WHITE, false)
			_dot(Vector2(0.5, 0.5), 0.17, tint, false)
			_dot(Vector2(0.5, 0.5), 0.06, Color.WHITE, false)
		"boing":  # (an arrow bouncing up off the ground)
			_shape(PackedVector2Array([Vector2(0.5, 0.05), Vector2(0.84, 0.42), Vector2(0.62, 0.42), Vector2(0.62, 0.66), Vector2(0.38, 0.66), Vector2(0.38, 0.42), Vector2(0.16, 0.42)]), tint)
			_line(_arc(Vector2(0.5, 0.74), Vector2(0.4, 0.16), 0, 180), INK, 0.17)
			_line(_arc(Vector2(0.5, 0.74), Vector2(0.4, 0.16), 4, 176), light, 0.08)
		"quake":  # (a burst on the ground)
			var burst := PackedVector2Array()
			for i in 15:
				var a := PI + PI * i / 14.0
				burst.append(Vector2(0.5, 0.78) + Vector2(cos(a), sin(a)) * (0.46 if i % 2 == 0 else 0.27))
			_shape(burst, tint)
			_dot(Vector2(0.5, 0.68), 0.1, light, false)
			_line(PackedVector2Array([Vector2(0.03, 0.88), Vector2(0.97, 0.88)]), light, 0.08)
		"whirl":  # (a whirlwind)
			for row: Vector3 in [Vector3(0.5, 0.16, 0.4), Vector3(0.54, 0.37, 0.3), Vector3(0.48, 0.57, 0.2), Vector3(0.52, 0.76, 0.12)]:
				_line(_arc(Vector2(row.x, row.y), Vector2(row.z, 0.1), -20, 200), INK, 0.17)
				_line(_arc(Vector2(row.x, row.y), Vector2(row.z, 0.1), -16, 196), tint, 0.09)
			_dot(Vector2(0.5, 0.92), 0.05, tint)
		"throw":  # (a ball on its way, in an arc)
			for i in 4:
				var a := deg_to_rad(200.0 + 22.0 * i)
				_dot(Vector2(0.56, 0.86) + Vector2(cos(a) * 0.48, sin(a) * 0.62), 0.045 + 0.012 * i, light)
			_dot(Vector2(0.7, 0.32), 0.24, tint)
			_dot(Vector2(0.63, 0.25), 0.06, Color.WHITE, false)
		"guard":  # (a heart in a bubble)
			_dot(Vector2(0.5, 0.5), 0.44, tint)
			_dot(Vector2(0.5, 0.5), 0.35, tint.darkened(0.55), false)
			var inside := PackedVector2Array()
			for h in heart():
				inside.append(Vector2(0.5, 0.52) + (h - Vector2(0.5, 0.47)) * 0.5)
			_shape(inside, Color("#ff7a9a"))
			_line(_arc(Vector2(0.5, 0.5), Vector2(0.36, 0.36), 195, 255), Color.WHITE, 0.07)
		"comeback":  # (an arrow coming back round)
			_line(_arc(Vector2(0.5, 0.52), Vector2(0.32, 0.32), -40, 225, 24), INK, 0.25)
			_line(_arc(Vector2(0.5, 0.52), Vector2(0.32, 0.32), -36, 221, 24), tint, 0.14)
			_shape(PackedVector2Array([Vector2(0.58, 0.32), Vector2(0.94, 0.42), Vector2(0.84, 0.05)]), tint)
		"glow":  # (a star, shining)
			for i in 8:
				var a := TAU * i / 8.0 + 0.2
				_line(PackedVector2Array([Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.36, Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.49]), tint, 0.06)
			_shape(star(0.33), tint)
			_dot(Vector2(0.44, 0.45), 0.045, Color.WHITE, false)
		"study":  # (a graduate's cap)
			_shape(PackedVector2Array([Vector2(0.24, 0.48), Vector2(0.76, 0.48), Vector2(0.76, 0.74), Vector2(0.5, 0.84), Vector2(0.24, 0.74)]), tint.darkened(0.3))
			_shape(PackedVector2Array([Vector2(0.5, 0.16), Vector2(0.97, 0.38), Vector2(0.5, 0.6), Vector2(0.03, 0.38)]), tint)
			_line(PackedVector2Array([Vector2(0.5, 0.38), Vector2(0.88, 0.44), Vector2(0.88, 0.76)]), Color("#ffd23a"), 0.06)
			_dot(Vector2(0.88, 0.79), 0.07, Color("#ffd23a"))
		"snack":  # (a cookie with a bite out)
			var cookie := _arc(Vector2(0.48, 0.52), Vector2(0.4, 0.4), 0, 360, 40)
			for bite: Vector2 in [Vector2(0.86, 0.3), Vector2(0.9, 0.5), Vector2(0.7, 0.14)]:
				var left := Geometry2D.clip_polygons(cookie, _arc(bite, Vector2(0.14, 0.14), 0, 360, 20))
				if not left.is_empty():
					cookie = left[0]
			_shape(cookie, tint)
			for at: Vector2 in [Vector2(0.34, 0.38), Vector2(0.52, 0.58), Vector2(0.3, 0.66), Vector2(0.6, 0.76), Vector2(0.5, 0.3)]:
				_dot(at, 0.055, Color("#6a3a1e"), false)
