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


## Points (0..1 across) where they're drawn.
func _at(pts: Array) -> PackedVector2Array:
	var s := minf(size.x, size.y)
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append((size - Vector2(s, s)) * 0.5 + p * s)
	return out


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
			var lid := _arc(Vector2(0.5, 0.78), Vector2(0.52, 0.52), 213.5, 326.5, 14)
			lid.append_array(_arc(Vector2(0.5, 0.22), Vector2(0.52, 0.52), 33.5, 146.5, 14))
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
		"calm":  # (a level look: no nonsense)
			_dot(Vector2(0.5, 0.52), 0.42, tint)
			for m: float in [-1.0, 1.0]:
				_line(PackedVector2Array([Vector2(0.5 + m * 0.27, 0.4), Vector2(0.5 + m * 0.07, 0.4)]), INK, 0.07)
				_dot(Vector2(0.5 + m * 0.17, 0.48), 0.05, INK, false)
			_line(PackedVector2Array([Vector2(0.34, 0.7), Vector2(0.66, 0.7)]), INK, 0.08)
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
		"ring":  # (a lifebelt)
			_dot(Vector2(0.5, 0.5), 0.43, Color.WHITE)
			for k in 4:
				_line(_arc(Vector2(0.5, 0.5), Vector2(0.3, 0.3), k * 90 + 22, k * 90 + 68, 8), tint.darkened(0.05), 0.2)
			_dot(Vector2(0.5, 0.5), 0.2, INK, false)
			_dot(Vector2(0.5, 0.5), 0.15, Color("#7fd8ff"), false)
		"gift":
			_shape(PackedVector2Array([Vector2(0.14, 0.44), Vector2(0.86, 0.44), Vector2(0.86, 0.94), Vector2(0.14, 0.94)]), tint)
			_shape(PackedVector2Array([Vector2(0.08, 0.3), Vector2(0.92, 0.3), Vector2(0.92, 0.48), Vector2(0.08, 0.48)]), light)
			_line(PackedVector2Array([Vector2(0.5, 0.32), Vector2(0.5, 0.9)]), Color("#ffe27a"), 0.12)
			for m: float in [-1.0, 1.0]:
				_inked(_arc(Vector2(0.5 + m * 0.15, 0.2), Vector2(0.13, 0.09), 0, 360, 14), Color("#ffe27a"), 0.06)
		"spyglass":
			_shape(PackedVector2Array([Vector2(0.08, 0.72), Vector2(0.2, 0.9), Vector2(0.48, 0.7), Vector2(0.36, 0.5)]), tint.darkened(0.25))
			_shape(PackedVector2Array([Vector2(0.34, 0.48), Vector2(0.5, 0.72), Vector2(0.78, 0.52), Vector2(0.6, 0.28)]), tint)
			_shape(PackedVector2Array([Vector2(0.58, 0.22), Vector2(0.8, 0.56), Vector2(0.94, 0.46), Vector2(0.72, 0.1)]), light)
			_dot(Vector2(0.86, 0.14), 0.05, Color.WHITE, false)
		"fist":
			_shape(PackedVector2Array([Vector2(0.3, 0.66), Vector2(0.72, 0.66), Vector2(0.68, 0.95), Vector2(0.34, 0.95)]), tint.darkened(0.2))
			_shape(PackedVector2Array([Vector2(0.16, 0.3), Vector2(0.84, 0.3), Vector2(0.86, 0.6), Vector2(0.74, 0.76), Vector2(0.26, 0.76), Vector2(0.14, 0.6)]), SKIN)
			for k in 4:
				_dot(Vector2(0.24 + k * 0.17, 0.26), 0.105, SKIN)
			_inked(PackedVector2Array([Vector2(0.2, 0.52), Vector2(0.52, 0.54)]), SKIN.darkened(0.08), 0.11)
		"worried":
			_dot(Vector2(0.5, 0.52), 0.42, tint)
			for m: float in [-1.0, 1.0]:
				_line(PackedVector2Array([Vector2(0.5 + m * 0.28, 0.36), Vector2(0.5 + m * 0.1, 0.27)]), INK, 0.06)
				_dot(Vector2(0.5 + m * 0.17, 0.48), 0.09, Color.WHITE)
				_dot(Vector2(0.5 + m * 0.17, 0.5), 0.045, INK, false)
			_line(PackedVector2Array([Vector2(0.32, 0.76), Vector2(0.41, 0.69), Vector2(0.5, 0.76), Vector2(0.59, 0.69), Vector2(0.68, 0.76)]), INK, 0.06)
			_shape(PackedVector2Array([Vector2(0.86, 0.1), Vector2(0.95, 0.27), Vector2(0.86, 0.35), Vector2(0.77, 0.27)]), Color("#5ab8ff"))
		"storm":  # (a dark cloud, and its bolt)
			for at: Array in [[Vector2(0.28, 0.42), 0.2], [Vector2(0.72, 0.42), 0.2], [Vector2(0.5, 0.3), 0.25]]:
				_dot(at[0], at[1], tint)
			_dot(Vector2(0.5, 0.4), 0.2, tint, false)
			_shape(PackedVector2Array([Vector2(0.54, 0.5), Vector2(0.34, 0.76), Vector2(0.48, 0.76), Vector2(0.42, 0.97), Vector2(0.68, 0.67), Vector2(0.53, 0.67), Vector2(0.64, 0.5)]), Color("#ffe04a"))
		"thumb":
			_shape(PackedVector2Array([Vector2(0.08, 0.48), Vector2(0.28, 0.48), Vector2(0.28, 0.92), Vector2(0.08, 0.92)]), tint)
			_shape(PackedVector2Array([Vector2(0.3, 0.5), Vector2(0.46, 0.34), Vector2(0.48, 0.1), Vector2(0.6, 0.08), Vector2(0.67, 0.22), Vector2(0.62, 0.42),
				Vector2(0.88, 0.42), Vector2(0.94, 0.54), Vector2(0.84, 0.88), Vector2(0.72, 0.93), Vector2(0.3, 0.9)]), SKIN)
			for y: float in [0.58, 0.73]:
				_line(PackedVector2Array([Vector2(0.68, y), Vector2(0.86, y)]), INK, 0.035)
		"zzz":
			for z: Array in [[Vector2(0.08, 0.52), 0.4], [Vector2(0.44, 0.26), 0.3], [Vector2(0.74, 0.06), 0.2]]:
				var o: Vector2 = z[0]
				var w: float = z[1]
				_inked(PackedVector2Array([o, o + Vector2(w, 0.0), o + Vector2(0.0, w), o + Vector2(w, w)]), tint, 0.075)
		"chat":
			_shape(PackedVector2Array([Vector2(0.16, 0.12), Vector2(0.84, 0.12), Vector2(0.94, 0.22), Vector2(0.94, 0.6), Vector2(0.84, 0.7), Vector2(0.48, 0.7),
				Vector2(0.24, 0.94), Vector2(0.27, 0.7), Vector2(0.16, 0.7), Vector2(0.06, 0.6), Vector2(0.06, 0.22)]), tint)
			for x: float in [0.28, 0.5, 0.72]:
				_dot(Vector2(x, 0.41), 0.065, INK, false)
		"hush":  # (a finger to its lips)
			_dot(Vector2(0.5, 0.46), 0.42, tint)
			for m: float in [-1.0, 1.0]:
				_dot(Vector2(0.5 + m * 0.17, 0.36), 0.05, INK, false)
			_line(PackedVector2Array([Vector2(0.36, 0.62), Vector2(0.64, 0.62)]), INK, 0.06)
			_inked(PackedVector2Array([Vector2(0.5, 0.52), Vector2(0.5, 0.92)]), SKIN, 0.11)
		"blush":
			_dot(Vector2(0.5, 0.52), 0.42, SKIN)
			for m: float in [-1.0, 1.0]:
				_line(_arc(Vector2(0.5 + m * 0.16, 0.42), Vector2(0.08, 0.07), 15, 165, 8), INK, 0.055)
				_dot(Vector2(0.5 + m * 0.25, 0.6), 0.09, tint.darkened(0.05), false)
			_line(_arc(Vector2(0.5, 0.66), Vector2(0.09, 0.07), 15, 165, 8), INK, 0.055)
		"clock":
			_dot(Vector2(0.5, 0.52), 0.42, tint)
			_dot(Vector2(0.5, 0.52), 0.31, Color.WHITE, false)
			_line(PackedVector2Array([Vector2(0.5, 0.3), Vector2(0.5, 0.52), Vector2(0.66, 0.6)]), INK, 0.07)
		"save":  # (a bookmark, with its heart)
			_shape(PackedVector2Array([Vector2(0.2, 0.06), Vector2(0.8, 0.06), Vector2(0.8, 0.94), Vector2(0.5, 0.7), Vector2(0.2, 0.94)]), tint)
			_line(PackedVector2Array([Vector2(0.36, 0.36), Vector2(0.47, 0.48), Vector2(0.66, 0.24)]), Color.WHITE, 0.09)
		"shelf":  # (three of them in a row, kept)
			for x: float in [0.2, 0.5, 0.8]:
				_person(Vector2(x, 0.28), 0.1, tint if x != 0.5 else light)
			_shape(PackedVector2Array([Vector2(0.04, 0.7), Vector2(0.96, 0.7), Vector2(0.96, 0.84), Vector2(0.04, 0.84)]), Color("#c98a4a"))
		"sliders":
			for k: Array in [[0.2, 0.66], [0.5, 0.3], [0.8, 0.58]]:
				_inked(PackedVector2Array([Vector2(0.08, k[0]), Vector2(0.92, k[0])]), tint.darkened(0.15), 0.07)
				_dot(Vector2(k[1], k[0]), 0.13, light)
		"everything":  # (one of each: a star, a heart, a dot, a diamond)
			var bits := [[PetGlyph.star(0.5), Vector2(0.03, 0.02), Color("#ffd23a")], [PetGlyph.heart(), Vector2(0.52, 0.03), Color("#ff8fc8")]]
			for k: Array in bits:
				var small := PackedVector2Array()
				for v: Vector2 in k[0]:
					small.append(v * 0.46 + (k[1] as Vector2))
				_shape(small, k[2])
			_dot(Vector2(0.26, 0.76), 0.18, Color("#7fb4ff"))
			_shape(PackedVector2Array([Vector2(0.75, 0.54), Vector2(0.96, 0.76), Vector2(0.75, 0.98), Vector2(0.54, 0.76)]), Color("#8fe08a"))
		"care":  # (a heart, held out on an open hand)
			var held := PackedVector2Array()
			for v in PetGlyph.heart():
				held.append(v * 0.56 + Vector2(0.24, 0.0))
			_shape(held, Color("#ff7d8e"))
			_shape(PackedVector2Array([Vector2(0.04, 0.58), Vector2(0.2, 0.58), Vector2(0.4, 0.7), Vector2(0.62, 0.7), Vector2(0.62, 0.78), Vector2(0.9, 0.62),
				Vector2(0.96, 0.7), Vector2(0.66, 0.94), Vector2(0.22, 0.94), Vector2(0.04, 0.86)]), SKIN)
			_shape(PackedVector2Array([Vector2(0.02, 0.54), Vector2(0.16, 0.54), Vector2(0.16, 0.92), Vector2(0.02, 0.92)]), tint)
		"glove":  # (a boxing glove)
			_shape(PackedVector2Array([Vector2(0.3, 0.68), Vector2(0.78, 0.68), Vector2(0.76, 0.95), Vector2(0.32, 0.95)]), Color.WHITE)
			var fist := _arc(Vector2(0.54, 0.36), Vector2(0.36, 0.3), 170, 360, 18)
			fist.append_array(PackedVector2Array([Vector2(0.88, 0.54), Vector2(0.78, 0.74), Vector2(0.3, 0.74), Vector2(0.2, 0.56)]))
			_shape(fist, tint)
			_shape(_arc(Vector2(0.25, 0.5), Vector2(0.17, 0.13), 0, 345, 18), tint.lightened(0.12))
			_line(_arc(Vector2(0.56, 0.36), Vector2(0.24, 0.19), 215, 290), light, 0.06)
		"party":  # (a popper going off)
			_shape(PackedVector2Array([Vector2(0.06, 0.94), Vector2(0.3, 0.34), Vector2(0.66, 0.7)]), tint)
			_line(PackedVector2Array([Vector2(0.22, 0.58), Vector2(0.42, 0.78)]), light, 0.07)
			_inked(_arc(Vector2(0.44, 0.3), Vector2(0.18, 0.2), 20, 130, 10), Color("#ffd23a"), 0.06)
			_inked(_arc(Vector2(0.86, 0.5), Vector2(0.2, 0.16), 170, 280, 10), Color("#8fe08a"), 0.06)
			_dot(Vector2(0.62, 0.16), 0.07, Color("#7fb4ff"))
			_dot(Vector2(0.88, 0.2), 0.08, Color("#ffd23a"))
			_dot(Vector2(0.88, 0.76), 0.07, Color("#ff8a80"))
		"masks":  # (a happy one, and a sad one behind)
			_dot(Vector2(0.67, 0.36), 0.29, tint.darkened(0.25))
			_dot(Vector2(0.66, 0.28), 0.04, INK, false)
			_dot(Vector2(0.84, 0.3), 0.04, INK, false)
			_dot(Vector2(0.37, 0.6), 0.34, Color("#ffd86a"))
			_dot(Vector2(0.26, 0.52), 0.05, INK, false)
			_dot(Vector2(0.48, 0.52), 0.05, INK, false)
			_line(_arc(Vector2(0.37, 0.6), Vector2(0.19, 0.19), 25, 155, 12), INK, 0.07)
		"boot":  # (a running shoe, with a wing)
			_shape(PackedVector2Array([Vector2(0.3, 0.34), Vector2(0.58, 0.34), Vector2(0.62, 0.54), Vector2(0.92, 0.66), Vector2(0.95, 0.82), Vector2(0.28, 0.82)]), tint)
			_shape(PackedVector2Array([Vector2(0.26, 0.8), Vector2(0.96, 0.8), Vector2(0.94, 0.94), Vector2(0.28, 0.94)]), Color.WHITE)
			_shape(PackedVector2Array([Vector2(0.44, 0.58), Vector2(0.3, 0.64), Vector2(0.12, 0.56), Vector2(0.03, 0.36), Vector2(0.14, 0.4), Vector2(0.1, 0.18), Vector2(0.28, 0.34)]), Color("#fff3c8"))
			_line(PackedVector2Array([Vector2(0.6, 0.6), Vector2(0.7, 0.52)]), Color.WHITE, 0.05)
		"cube":  # (a block in 3D: its top and two sides)
			_shape(PackedVector2Array([Vector2(0.5, 0.05), Vector2(0.9, 0.27), Vector2(0.9, 0.73), Vector2(0.5, 0.95), Vector2(0.1, 0.73), Vector2(0.1, 0.27)]), tint)
			draw_colored_polygon(_at([Vector2(0.5, 0.05), Vector2(0.9, 0.27), Vector2(0.5, 0.49), Vector2(0.1, 0.27)]), light)
			draw_colored_polygon(_at([Vector2(0.9, 0.27), Vector2(0.9, 0.73), Vector2(0.5, 0.95), Vector2(0.5, 0.49)]), tint.darkened(0.35))
			_line(PackedVector2Array([Vector2(0.1, 0.27), Vector2(0.5, 0.49), Vector2(0.9, 0.27)]), INK, 0.05)
			_line(PackedVector2Array([Vector2(0.5, 0.49), Vector2(0.5, 0.95)]), INK, 0.05)
		"flat":  # (a flat picture: hills under a sun)
			_shape(PackedVector2Array([Vector2(0.06, 0.16), Vector2(0.94, 0.16), Vector2(0.94, 0.84), Vector2(0.06, 0.84)]), tint.darkened(0.45))
			draw_colored_polygon(_at([Vector2(0.06, 0.84), Vector2(0.06, 0.64), Vector2(0.34, 0.42), Vector2(0.56, 0.64), Vector2(0.7, 0.52), Vector2(0.94, 0.7), Vector2(0.94, 0.84)]), tint)
			_dot(Vector2(0.72, 0.33), 0.08, Color("#ffd23a"), false)
		"boss":  # (a horned face with a crown on)
			for m: float in [-1.0, 1.0]:
				_shape(PackedVector2Array([Vector2(0.5 + m * 0.26, 0.5), Vector2(0.5 + m * 0.38, 0.4), Vector2(0.5 + m * 0.46, 0.18), Vector2(0.5 + m * 0.48, 0.42),
					Vector2(0.5 + m * 0.36, 0.62)]), Color("#fff0d0"))
			_shape(_arc(Vector2(0.5, 0.64), Vector2(0.34, 0.31), 0, 348, 28), tint)
			_line(_arc(Vector2(0.5, 0.64), Vector2(0.27, 0.24), 195, 250), light, 0.05)
			for m: float in [-1.0, 1.0]:
				_dot(Vector2(0.5 + m * 0.14, 0.62), 0.085, Color("#fff3b0"), false)
				_dot(Vector2(0.5 + m * 0.12, 0.63), 0.045, INK, false)
				_line(PackedVector2Array([Vector2(0.5 + m * 0.26, 0.49), Vector2(0.5 + m * 0.05, 0.59)]), INK, 0.07)
			_shape(PackedVector2Array([Vector2(0.32, 0.76), Vector2(0.68, 0.76), Vector2(0.62, 0.87), Vector2(0.38, 0.87)]), INK)
			for x: float in [0.39, 0.55]:
				draw_colored_polygon(_at([Vector2(x, 0.76), Vector2(x + 0.09, 0.76), Vector2(x + 0.045, 0.85)]), Color.WHITE)
			_shape(PackedVector2Array([Vector2(0.26, 0.38), Vector2(0.22, 0.08), Vector2(0.38, 0.22), Vector2(0.5, 0.03), Vector2(0.62, 0.22), Vector2(0.78, 0.08), Vector2(0.74, 0.38)]), Color("#ffd23a"))
			_dot(Vector2(0.5, 0.28), 0.045, Color("#7fb4ff"), false)
		"lock":
			_inked(_arc(Vector2(0.5, 0.4), Vector2(0.2, 0.24), 180, 360, 14), light, 0.09)
			_shape(PackedVector2Array([Vector2(0.18, 0.42), Vector2(0.82, 0.42), Vector2(0.82, 0.92), Vector2(0.18, 0.92)]), tint)
			_dot(Vector2(0.5, 0.63), 0.07, INK, false)
			_line(PackedVector2Array([Vector2(0.5, 0.63), Vector2(0.5, 0.78)]), INK, 0.07)
		"unlocked":  # (the lock, open: its bar swung up out of one side)
			_inked(PackedVector2Array([Vector2(0.3, 0.46), Vector2(0.3, 0.3)]) + _arc(Vector2(0.5, 0.28), Vector2(0.2, 0.2), 180, 350, 14), light, 0.09)
			_shape(PackedVector2Array([Vector2(0.18, 0.46), Vector2(0.82, 0.46), Vector2(0.82, 0.92), Vector2(0.18, 0.92)]), tint)
			_dot(Vector2(0.5, 0.69), 0.07, INK, false)
		"nope":  # (can't be with the one that's picked)
			_dot(Vector2(0.5, 0.5), 0.43, tint)
			_line(PackedVector2Array([Vector2(0.33, 0.33), Vector2(0.67, 0.67)]), Color.WHITE, 0.13)
			_line(PackedVector2Array([Vector2(0.67, 0.33), Vector2(0.33, 0.67)]), Color.WHITE, 0.13)
		"brain":  # (from the front: its two halves, all in folds)
			var lumps := [[0.37, 0.24, 0.15], [0.23, 0.38, 0.155], [0.19, 0.57, 0.145], [0.28, 0.73, 0.15], [0.42, 0.79, 0.12], [0.36, 0.5, 0.22]]
			for pass_ in 2:
				for l: Array in lumps:
					for m: float in [-1.0, 1.0]:
						_dot(Vector2(0.5 + m * (0.5 - float(l[0])), l[1]), float(l[2]) + (0.045 if pass_ == 0 else 0.0), INK if pass_ == 0 else tint, false)
			for m: float in [-1.0, 1.0]:
				_line(_arc(Vector2(0.5 + m * 0.17, 0.3), Vector2(0.11, 0.1), 20, 200), dark, 0.05)
				_line(_arc(Vector2(0.5 + m * 0.26, 0.52), Vector2(0.13, 0.1), 180, 340), dark, 0.05)
				_line(_arc(Vector2(0.5 + m * 0.19, 0.72), Vector2(0.11, 0.1), 170, 340), dark, 0.05)
			_line(_arc(Vector2(0.27, 0.4), Vector2(0.11, 0.12), 190, 265, 8), Color.WHITE, 0.05)
			_line(PackedVector2Array([Vector2(0.5, 0.14), Vector2(0.5, 0.88)]), INK, 0.055)
		_:
			super()
