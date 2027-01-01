class_name MenuGlyph extends PetGlyph

## The menus' own signs: one for each of a bot's toggles, the Bots page's buttons, the achievements' tabs. Drawn like the
## pets' (PetGlyph, and any of its signs works here too): smooth at any size, inked round the edge.

const SKIN := Color("#ffe2c0")


## A little person: its head at `at`, `r` across the head.
func _person(at: Vector2, r: float, c: Color) -> void:
	var body := _arc(at + Vector2(0.0, r * 2.5), Vector2(r * 1.15, r * 1.25), 180, 360, 12)
	body.append(at + Vector2(r * 1.15, r * 3.2))
	body.append(at + Vector2(-r * 1.15, r * 3.2))
	_shape(body, c)
	_dot(at, r, SKIN)


func _inked(pts: PackedVector2Array, c: Color, w: float) -> void:
	_line(pts, INK, w + 0.08)
	_line(pts, c, w)


func _draw() -> void:
	var light := tint.lightened(0.45)
	var dark := tint.darkened(0.45)
	match kind:
		"helper":  # (someone up on someone's hands)
			_person(Vector2(0.5, 0.16), 0.11, tint.lightened(0.25))
			_inked(PackedVector2Array([Vector2(0.28, 0.86), Vector2(0.2, 0.56), Vector2(0.34, 0.54)]), SKIN, 0.07)
			_inked(PackedVector2Array([Vector2(0.72, 0.86), Vector2(0.8, 0.56), Vector2(0.66, 0.54)]), SKIN, 0.07)
			_person(Vector2(0.5, 0.63), 0.115, tint)
		"guide":  # (a flag to follow)
			_inked(PackedVector2Array([Vector2(0.24, 0.1), Vector2(0.24, 0.92)]), Color("#e8d8c0"), 0.08)
			_shape(PackedVector2Array([Vector2(0.28, 0.1), Vector2(0.92, 0.32), Vector2(0.28, 0.56)]), tint)
			_line(PackedVector2Array([Vector2(0.36, 0.24), Vector2(0.56, 0.31)]), light, 0.06)
		"coin":
			_dot(Vector2(0.5, 0.5), 0.43, tint)
			_dot(Vector2(0.5, 0.5), 0.3, tint.darkened(0.2), false)
			_dot(Vector2(0.5, 0.5), 0.27, tint.lightened(0.2), false)
			_line(PackedVector2Array([Vector2(0.5, 0.36), Vector2(0.5, 0.64)]), dark, 0.09)
			_line(_arc(Vector2(0.5, 0.5), Vector2(0.37, 0.37), 195, 255), Color.WHITE, 0.05)
		"eye":
			var lid := _arc(Vector2(0.5, 0.78), Vector2(0.52, 0.52), 212, 328, 14)
			lid.append_array(_arc(Vector2(0.5, 0.22), Vector2(0.52, 0.52), 32, 148, 14))
			_shape(lid, Color.WHITE)
			_dot(Vector2(0.5, 0.5), 0.17, tint)
			_dot(Vector2(0.5, 0.5), 0.07, INK, false)
			_dot(Vector2(0.44, 0.44), 0.04, Color.WHITE, false)
		"swords":
			for m: float in [-1.0, 1.0]:
				_inked(PackedVector2Array([Vector2(0.5 - m * 0.3, 0.14), Vector2(0.5 + m * 0.2, 0.66)]), Color("#dfe6f2"), 0.09)
				_inked(PackedVector2Array([Vector2(0.5 + m * 0.07, 0.74), Vector2(0.5 + m * 0.3, 0.54)]), tint, 0.07)
				_inked(PackedVector2Array([Vector2(0.5 + m * 0.24, 0.7), Vector2(0.5 + m * 0.36, 0.84)]), tint.darkened(0.25), 0.09)
		"angry":
			_dot(Vector2(0.5, 0.52), 0.42, tint)
			for m: float in [-1.0, 1.0]:
				_line(PackedVector2Array([Vector2(0.5 + m * 0.28, 0.3), Vector2(0.5 + m * 0.08, 0.42)]), INK, 0.08)
				_dot(Vector2(0.5 + m * 0.17, 0.5), 0.055, INK, false)
			_line(_arc(Vector2(0.5, 0.82), Vector2(0.18, 0.14), 200, 340), INK, 0.08)
		"clown":
			for at: Vector2 in [Vector2(0.14, 0.4), Vector2(0.86, 0.4), Vector2(0.2, 0.22), Vector2(0.8, 0.22)]:
				_dot(at, 0.15, tint)
			_dot(Vector2(0.5, 0.54), 0.36, SKIN)
			for m: float in [-1.0, 1.0]:
				_dot(Vector2(0.5 + m * 0.15, 0.42), 0.05, INK, false)
			_line(_arc(Vector2(0.5, 0.6), Vector2(0.2, 0.17), 15, 165), INK, 0.07)
			_dot(Vector2(0.5, 0.54), 0.1, Color("#ff4a4a"))
		"note":
			_inked(PackedVector2Array([Vector2(0.36, 0.76), Vector2(0.36, 0.2), Vector2(0.8, 0.1), Vector2(0.8, 0.66)]), tint, 0.1)
			_dot(Vector2(0.25, 0.77), 0.16, tint)
			_dot(Vector2(0.69, 0.68), 0.16, tint)
			_dot(Vector2(0.21, 0.72), 0.04, light, false)
		"flame":
			_shape(PackedVector2Array([Vector2(0.52, 0.04), Vector2(0.66, 0.24), Vector2(0.8, 0.4), Vector2(0.86, 0.62), Vector2(0.76, 0.84),
				Vector2(0.5, 0.95), Vector2(0.24, 0.84), Vector2(0.14, 0.62), Vector2(0.22, 0.42), Vector2(0.34, 0.5), Vector2(0.4, 0.26)]), tint)
			var inner := PackedVector2Array([Vector2(0.52, 0.42), Vector2(0.66, 0.62), Vector2(0.62, 0.82), Vector2(0.5, 0.88), Vector2(0.36, 0.8), Vector2(0.36, 0.64)])
			var s := minf(size.x, size.y)
			for i in inner.size():
				inner[i] = (size - Vector2(s, s)) * 0.5 + inner[i] * s
			draw_colored_polygon(inner, Color("#ffe27a"))
		"warp":  # (a swirl with sparks)
			_dot(Vector2(0.5, 0.5), 0.43, tint.darkened(0.35))
			var spiral := PackedVector2Array()
			for i in 30:
				var a := i * 0.42
				spiral.append(Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * (0.03 + i * 0.0112))
			_line(spiral, light, 0.075)
			_dot(Vector2(0.5, 0.5), 0.06, Color.WHITE, false)
		"compass":
			_dot(Vector2(0.5, 0.5), 0.43, Color("#f4ead2"))
			_line(_arc(Vector2(0.5, 0.5), Vector2(0.36, 0.36), 0, 360, 28), tint, 0.06)
			_shape(PackedVector2Array([Vector2(0.72, 0.26), Vector2(0.58, 0.58), Vector2(0.42, 0.42)]), Color("#ff5a4a"))
			_shape(PackedVector2Array([Vector2(0.28, 0.74), Vector2(0.58, 0.58), Vector2(0.42, 0.42)]), Color("#e8ecf4"))
		"close":  # (two of them, side by side)
			_person(Vector2(0.33, 0.32), 0.14, tint)
			_person(Vector2(0.67, 0.32), 0.14, light)
		"apart":  # (...and with room between)
			_person(Vector2(0.16, 0.34), 0.125, tint)
			_person(Vector2(0.84, 0.34), 0.125, light)
			_line(PackedVector2Array([Vector2(0.36, 0.5), Vector2(0.64, 0.5)]), Color.WHITE, 0.06)
			for m: float in [-1.0, 1.0]:
				_line(PackedVector2Array([Vector2(0.5 + m * 0.07, 0.41), Vector2(0.5 + m * 0.15, 0.5), Vector2(0.5 + m * 0.07, 0.59)]), Color.WHITE, 0.06)
		"dice":
			_shape(PackedVector2Array([Vector2(0.2, 0.1), Vector2(0.8, 0.1), Vector2(0.9, 0.2), Vector2(0.9, 0.8), Vector2(0.8, 0.9), Vector2(0.2, 0.9), Vector2(0.1, 0.8), Vector2(0.1, 0.2)]), tint)
			for at: Vector2 in [Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.5, 0.5), Vector2(0.3, 0.7), Vector2(0.7, 0.7)]:
				_dot(at, 0.085, INK, false)
		"undo":
			_inked(_arc(Vector2(0.52, 0.56), Vector2(0.28, 0.28), 210, 440, 20), tint, 0.1)
			_shape(PackedVector2Array([Vector2(0.06, 0.42), Vector2(0.44, 0.5), Vector2(0.2, 0.14)]), tint)
		"back":
			_shape(PackedVector2Array([Vector2(0.9, 0.38), Vector2(0.5, 0.38), Vector2(0.5, 0.16), Vector2(0.08, 0.5), Vector2(0.5, 0.84), Vector2(0.5, 0.62), Vector2(0.9, 0.62)]), tint)
		"look":  # (a hat on a head)
			_dot(Vector2(0.5, 0.64), 0.28, SKIN)
			_shape(PackedVector2Array([Vector2(0.28, 0.44), Vector2(0.32, 0.12), Vector2(0.68, 0.12), Vector2(0.72, 0.44)]), tint)
			_shape(PackedVector2Array([Vector2(0.1, 0.42), Vector2(0.9, 0.42), Vector2(0.9, 0.53), Vector2(0.1, 0.53)]), tint.darkened(0.15))
			for m: float in [-1.0, 1.0]:
				_dot(Vector2(0.5 + m * 0.11, 0.69), 0.04, INK, false)
		"bag":
			_inked(_arc(Vector2(0.5, 0.3), Vector2(0.17, 0.17), 180, 360, 12), tint.darkened(0.2), 0.08)
			var sack := _arc(Vector2(0.5, 0.5), Vector2(0.34, 0.24), 180, 360, 14)
			sack.append_array(PackedVector2Array([Vector2(0.86, 0.86), Vector2(0.78, 0.94), Vector2(0.22, 0.94), Vector2(0.14, 0.86)]))
			_shape(sack, tint)
			_shape(PackedVector2Array([Vector2(0.3, 0.58), Vector2(0.7, 0.58), Vector2(0.7, 0.82), Vector2(0.3, 0.82)]), light)
			_line(PackedVector2Array([Vector2(0.3, 0.67), Vector2(0.7, 0.67)]), INK, 0.04)
		"pencil":
			_shape(PackedVector2Array([Vector2(0.72, 0.08), Vector2(0.92, 0.28), Vector2(0.34, 0.86), Vector2(0.14, 0.66)]), tint)
			_shape(PackedVector2Array([Vector2(0.14, 0.66), Vector2(0.34, 0.86), Vector2(0.06, 0.94)]), SKIN)
		"copy":
			_shape(PackedVector2Array([Vector2(0.34, 0.08), Vector2(0.92, 0.08), Vector2(0.92, 0.66), Vector2(0.34, 0.66)]), tint.darkened(0.35))
			_shape(PackedVector2Array([Vector2(0.08, 0.34), Vector2(0.66, 0.34), Vector2(0.66, 0.92), Vector2(0.08, 0.92)]), tint)
		"bin":
			_shape(PackedVector2Array([Vector2(0.2, 0.32), Vector2(0.8, 0.32), Vector2(0.74, 0.94), Vector2(0.26, 0.94)]), tint)
			_shape(PackedVector2Array([Vector2(0.1, 0.2), Vector2(0.9, 0.2), Vector2(0.9, 0.33), Vector2(0.1, 0.33)]), light)
			for x: float in [0.4, 0.6]:
				_line(PackedVector2Array([Vector2(x, 0.45), Vector2(x, 0.82)]), dark, 0.07)
		"plus":
			_shape(PackedVector2Array([Vector2(0.38, 0.1), Vector2(0.62, 0.1), Vector2(0.62, 0.38), Vector2(0.9, 0.38), Vector2(0.9, 0.62), Vector2(0.62, 0.62),
				Vector2(0.62, 0.9), Vector2(0.38, 0.9), Vector2(0.38, 0.62), Vector2(0.1, 0.62), Vector2(0.1, 0.38), Vector2(0.38, 0.38)]), tint)
		"cross":  # (the cross, with the light behind it)
			for i in 12:
				var a := TAU * i / 12.0
				_line(PackedVector2Array([Vector2(0.5, 0.36) + Vector2(cos(a), sin(a)) * 0.2, Vector2(0.5, 0.36) + Vector2(cos(a), sin(a)) * (0.44 if i % 2 == 0 else 0.36)]),
					Color(tint, 0.55), 0.05)
			_shape(PackedVector2Array([Vector2(0.41, 0.06), Vector2(0.59, 0.06), Vector2(0.59, 0.27), Vector2(0.8, 0.27), Vector2(0.8, 0.45), Vector2(0.59, 0.45),
				Vector2(0.59, 0.94), Vector2(0.41, 0.94), Vector2(0.41, 0.45), Vector2(0.2, 0.45), Vector2(0.2, 0.27), Vector2(0.41, 0.27)]), tint)
			_line(PackedVector2Array([Vector2(0.47, 0.13), Vector2(0.47, 0.84)]), light, 0.05)
		"trophy":
			for m: float in [-1.0, 1.0]:
				_inked(_arc(Vector2(0.5 + m * 0.27, 0.28), Vector2(0.15, 0.15), -90 if m > 0.0 else 90, 90 if m > 0.0 else 270, 10), tint.darkened(0.15), 0.06)
			var cup := PackedVector2Array([Vector2(0.24, 0.1), Vector2(0.76, 0.1)])
			cup.append_array(_arc(Vector2(0.5, 0.26), Vector2(0.26, 0.36), 0, 180, 14))
			_shape(cup, tint)
			_shape(PackedVector2Array([Vector2(0.44, 0.6), Vector2(0.56, 0.6), Vector2(0.56, 0.78), Vector2(0.44, 0.78)]), tint.darkened(0.15))
			_shape(PackedVector2Array([Vector2(0.28, 0.76), Vector2(0.72, 0.76), Vector2(0.76, 0.93), Vector2(0.24, 0.93)]), tint.darkened(0.3))
			_line(PackedVector2Array([Vector2(0.35, 0.18), Vector2(0.37, 0.38)]), light, 0.06)
		"lock":
			_inked(_arc(Vector2(0.5, 0.4), Vector2(0.2, 0.24), 180, 360, 14), light, 0.09)
			_shape(PackedVector2Array([Vector2(0.18, 0.42), Vector2(0.82, 0.42), Vector2(0.82, 0.92), Vector2(0.18, 0.92)]), tint)
			_dot(Vector2(0.5, 0.63), 0.07, INK, false)
			_line(PackedVector2Array([Vector2(0.5, 0.63), Vector2(0.5, 0.78)]), INK, 0.07)
		_:
			super()
