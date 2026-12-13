class_name Atmosphere

## Screen-space ambient particles per theme: leaves and petals, snowfall, rising
## embers, cave dust, wisps. Presentation only. One layer sits behind the
## terrain and a sparse one in front, which gives a little depth.

const SPECS := {
	"meadow": {"colors": [Color(0.55, 0.85, 0.35), Color(1.0, 0.7, 0.85), Color(1.0, 0.95, 0.6)],
		"amount": 26, "life": 12.0, "dir": Vector2(0.3, 1), "speed": 40.0, "gravity": Vector2(12, 8),
		"size": 5.0, "spin": true},
	"cave": {"colors": [Color(0.75, 0.7, 0.95, 0.5), Color(0.6, 0.9, 1.0, 0.6)],
		"amount": 40, "life": 10.0, "dir": Vector2(0.2, -0.4), "speed": 10.0, "gravity": Vector2(0, -2),
		"size": 3.0, "spin": false},
	"snow": {"colors": [Color(1, 1, 1, 0.9), Color(0.85, 0.93, 1.0, 0.8)],
		"amount": 90, "life": 9.0, "dir": Vector2(-0.25, 1), "speed": 70.0, "gravity": Vector2(-10, 20),
		"size": 4.0, "spin": false},
	"castle": {"colors": [Color(1.0, 0.55, 0.15), Color(1.0, 0.8, 0.3)],
		"amount": 34, "life": 7.0, "dir": Vector2(0.1, -1), "speed": 60.0, "gravity": Vector2(6, -18),
		"size": 3.5, "spin": false},
	"haunt": {"colors": [Color(0.6, 1.0, 0.75, 0.8), Color(0.75, 0.6, 1.0, 0.7)],
		"amount": 24, "life": 11.0, "dir": Vector2(1, -0.2), "speed": 18.0, "gravity": Vector2(0, -3),
		"size": 4.5, "spin": false},
	"manor": {"colors": [Color(0.9, 0.85, 0.7, 0.45)],
		"amount": 30, "life": 12.0, "dir": Vector2(0.4, 0.2), "speed": 8.0, "gravity": Vector2(0, 1),
		"size": 3.0, "spin": false},
	"west": {"colors": [Color(0.92, 0.72, 0.48, 0.6), Color(0.8, 0.6, 0.4, 0.5)],
		"amount": 36, "life": 7.0, "dir": Vector2(1, -0.05), "speed": 55.0, "gravity": Vector2(10, 2),
		"size": 3.0, "spin": false},
	"pirate": {"colors": [Color(1, 1, 1, 0.7), Color(0.75, 0.95, 1.0, 0.6)],
		"amount": 22, "life": 9.0, "dir": Vector2(0.6, -0.3), "speed": 22.0, "gravity": Vector2(4, -2),
		"size": 3.5, "spin": false},
	"desert": {"colors": [Color(1.0, 0.88, 0.6, 0.65), Color(0.95, 0.78, 0.5, 0.55)],
		"amount": 70, "life": 5.0, "dir": Vector2(1, 0.05), "speed": 110.0, "gravity": Vector2(20, 4),
		"size": 2.5, "spin": false},
	"alien": {"colors": [Color(0.55, 1.0, 0.45, 0.8), Color(0.8, 0.5, 1.0, 0.7), Color(0.45, 0.9, 1.0, 0.7)],
		"amount": 30, "life": 11.0, "dir": Vector2(0.1, -1), "speed": 14.0, "gravity": Vector2(0, -4),
		"size": 4.0, "spin": false},
}

static var _dot: Texture2D


static func build(parent: Node, theme: String) -> Array[Node]:
	var spec: Dictionary = SPECS.get(theme, {})
	if spec.is_empty():
		return []
	var made: Array[Node] = []
	var view := DisplayLayout.viewport_size(parent)
	for front in [false, true]:
		var layer := CanvasLayer.new()
		layer.layer = 5 if front else -5
		parent.add_child(layer)
		made.append(layer)
		for c: Color in spec.colors:
			var p := CPUParticles2D.new()
			p.texture = _dot_texture()
			p.amount = maxi(2, int(spec.amount / spec.colors.size() * (0.25 if front else 1.0)))
			p.lifetime = spec.life
			p.preprocess = spec.life
			p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
			p.emission_rect_extents = view * 0.5
			p.position = view * 0.5
			p.direction = spec.dir
			p.spread = 30.0
			p.initial_velocity_min = spec.speed * 0.5
			p.initial_velocity_max = spec.speed
			p.gravity = spec.gravity
			p.scale_amount_min = spec.size * (1.6 if front else 0.6)
			p.scale_amount_max = spec.size * (2.4 if front else 1.2)
			if spec.spin:
				p.angular_velocity_min = -90.0
				p.angular_velocity_max = 90.0
			p.color = c
			var fade := Gradient.new()
			fade.set_color(0, Color(1, 1, 1, 0))
			fade.add_point(0.15, Color(1, 1, 1, 1))
			fade.add_point(0.85, Color(1, 1, 1, 1))
			fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
			p.color_ramp = fade
			layer.add_child(p)
	return made


static func _dot_texture() -> Texture2D:
	if _dot == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		img.set_pixel(0, 0, Color(1, 1, 1, 0))
		img.set_pixel(3, 0, Color(1, 1, 1, 0))
		img.set_pixel(0, 3, Color(1, 1, 1, 0))
		img.set_pixel(3, 3, Color(1, 1, 1, 0))
		_dot = ImageTexture.create_from_image(img)
	return _dot
