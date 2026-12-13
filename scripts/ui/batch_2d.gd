class_name Batch2D extends RefCounted
## Little shapes (dots, rings, pins, arrows, ticks) drawn so they share one draw call.
##
## In the Compatibility renderer each draw_circle / draw_colored_polygon is a draw call of its own, and a
## change of texture between commands starts another; a busy map widget (the minimap: a pin per place,
## an arrow per player) came to a hundred draw calls. These draw every shape as quads and triangles on
## one shared white disc texture (rects and triangles sample its solid middle, circles the whole disc),
## so a run of them with no text in between is one batch. Draw shapes first, text last.

const SIZE := 64
const MID := Rect2(SIZE * 0.5 - 2.0, SIZE * 0.5 - 2.0, 4.0, 4.0)   # the solid middle (rects, lines, triangles)
const MID_UV := Vector2(0.5, 0.5)

static var _disc: ImageTexture


## The white disc (soft edge a pixel wide) every shape is cut from.
static func disc() -> Texture2D:
	if _disc == null:
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		var c := (SIZE - 1) * 0.5
		var r := SIZE * 0.5 - 1.0
		for y in SIZE:
			for x in SIZE:
				var d := Vector2(x - c, y - c).length()
				img.set_pixel(x, y, Color(1, 1, 1, clampf(r - d + 0.5, 0.0, 1.0)))
		_disc = ImageTexture.create_from_image(img)
	return _disc


static func circle(ci: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(disc(), Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


static func rect(ci: CanvasItem, r: Rect2, col: Color) -> void:
	ci.draw_texture_rect_region(disc(), r, MID, col)


## A line `w` wide.
static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 1.0) -> void:
	var d := b - a
	if d.length_squared() < 1e-6:
		return
	var n := Vector2(-d.y, d.x).normalized() * (w * 0.5)
	quad(ci, PackedVector2Array([a + n, b + n, b - n, a - n]), col)


static func tri(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	ci.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col, col, col]),
		PackedVector2Array([MID_UV, MID_UV, MID_UV]), disc())


## Four corners in order (drawn as the triangles 0-1-2 and 0-2-3: a notched arrowhead with its notch at 2 works).
static func quad(ci: CanvasItem, p: PackedVector2Array, col: Color) -> void:
	ci.draw_primitive(p, PackedColorArray([col, col, col, col]), PackedVector2Array([MID_UV, MID_UV, MID_UV, MID_UV]), disc())


## Any simple polygon (a star, a diamond), as triangles.
static func poly(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in range(0, idx.size(), 3):
		tri(ci, pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]], col)


## A ring `w` wide round `at`.
static func ring(ci: CanvasItem, at: Vector2, r: float, w: float, col: Color, segs := 64) -> void:
	var r0 := r - w * 0.5
	var r1 := r + w * 0.5
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		quad(ci, PackedVector2Array([at + d0 * r0, at + d0 * r1, at + d1 * r1, at + d1 * r0]), col)
