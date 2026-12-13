extends Entity

## Pure decoration: one of the theme's scenery pictures (pic 0-7), anywhere,
## any size, behind or (front) in front of the players. No gameplay at all.

func setup() -> void:
	super()
	var s := Sprite2D.new()
	s.texture = Art.tile_texture(theme(), "decor_%d" % clampi(int(prop("pic", 0)), 0, 7))
	var k := clampf(float(prop("scale", 1.0)), 0.25, 4.0)
	s.scale = Vector2(-k if bool(prop("flip", false)) else k, k)
	s.offset = Vector2(0, -32)
	add_child(s)
	z_index = 6 if bool(prop("front", false)) else -1


func hit_rect() -> Rect2:
	return Rect2()
