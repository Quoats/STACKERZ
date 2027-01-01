extends Entity

## King of the Hill zone (minigames): a w x h tile box placed at its bottom-left
## cell. The Minigame lights one hill at a time and crowns whoever stands
## highest on it.

var lit := false
var king: Player = null
var _drawn := -1  # lit as last drawn


func setup() -> void:
	super()
	always_active = true
	z_index = -1


func zone() -> Rect2:
	var c := cell()
	var w := clampi(int(prop("w", 5)), 1, 60)
	var h := clampi(int(prop("h", 4)), 1, 30)
	return Rect2(c.x * TILE, (c.y - h + 1) * TILE, w * TILE, h * TILE)


func hit_rect() -> Rect2:
	return Rect2()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(lit))


func _process(_delta: float) -> void:
	if lit or _drawn != 0:  # (one that isn't lit never changes)
		_drawn = int(lit)
		queue_redraw()


func _draw() -> void:
	var r := zone()
	r.position -= position
	if not lit:
		draw_rect(r, Color(1, 1, 1, 0.05))
		draw_rect(r, Color(1, 1, 1, 0.25), false, 2.0)
		return
	var pulse := 0.5 + 0.5 * DetMath.sin(Time.get_ticks_msec() / 250.0)
	draw_rect(r, Color(1.0, 0.85, 0.2, 0.12 + 0.08 * pulse))
	draw_rect(r, Color(1.0, 0.85, 0.3, 0.9), false, 4.0)
	if king != null:
		# a little crown over the king's head
		var at := king.position - position + Vector2(0, -78)
		var pts := PackedVector2Array([at + Vector2(-16, 8), at + Vector2(-16, -6), at + Vector2(-8, 2), at + Vector2(0, -12),
			at + Vector2(8, 2), at + Vector2(16, -6), at + Vector2(16, 8)])
		draw_colored_polygon(pts, Color(1.0, 0.82, 0.15))
		draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.3, 0.2, 0.05), 2.0)
