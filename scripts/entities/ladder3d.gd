extends Entity

## A ladder (MapThings "ladder" on the islands and in 3D levels: it leans on the cliff beside its cell). In a
## side-on level it's a ladder too: `h` tiles of rungs going up from its cell (the islands' height steps, 3 if
## unset), climbed as the "|" tiles are (Level.ladder_rects, which Level.touches counts as "|"). So one ladder
## piece works in both, as the Creator's pieces should.

const H_DEFAULT := 3


func setup() -> void:
	super()
	var c := cell()
	var h := clampi(int(prop("h", 0)), 0, 40)
	if h <= 0:
		h = H_DEFAULT
	position = Vector2(c.x * TILE, (c.y + 1) * TILE)
	for i in h:
		var s := Sprite2D.new()
		s.texture = Art.tile_texture(theme(), "ladder")
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.centered = false
		if s.texture != null:
			s.scale = Vector2.ONE * (float(TILE) / maxf(float(s.texture.get_width()), 1.0))
		s.position = Vector2(0, -(i + 1) * TILE)
		add_child(s)
	z_index = -1
	if world != null and world.level != null:
		world.level.ladder_rects.append(Rect2(c.x * TILE, (c.y + 1 - h) * TILE, TILE, h * TILE))


func hit_rect() -> Rect2:
	return Rect2()
