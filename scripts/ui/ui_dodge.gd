class_name UiDodge

## Keeps floating UI (an achievement popping up, the world map's level card...) off the HUD's fixed
## pieces, at any UI size. A fixed piece joins the group SOLID (Hud plates, the player cards, the hint
## bars); a floating one asks place() for a spot near where it wants to be that touches none of them.
## Nothing in the game should cover anything else unless it's meant to (a menu over the game).

const SOLID := &"ui_solid"
const GAP := 8.0


## Mark `c` as a fixed piece nothing else may cover.
static func solid(c: Control) -> void:
	c.add_to_group(SOLID)


## Where `me` (this `size`) can sit, as close to `want` as it gets: moved up past a fixed piece in the
## lower half of the screen, down past one in the upper half, until it touches none (or runs out of tries),
## then kept on screen. Positions are in the viewport's (UI-scaled) space, like Control.position on a layer.
static func place(me: Control, want: Vector2, size: Vector2, extra: Array[Rect2] = []) -> Vector2:
	var view := DisplayLayout.viewport_size(me)
	var rects := solids(me, extra)
	var at := want
	for i in 16:
		var hit := Rect2()
		var found := false
		for r in rects:
			if Rect2(at, size).intersects(r):
				hit = r
				found = true
				break
		if not found:
			break
		if hit.get_center().y > view.y * 0.5:
			at.y = hit.position.y - size.y
		else:
			at.y = hit.end.y
	return at.clamp(Vector2(4.0, 4.0), (view - size - Vector2(4.0, 4.0)).max(Vector2(4.0, 4.0)))


## The fixed pieces `me` keeps off (grown by GAP), plus `extra` ones of its own.
static func solids(me: Control, extra: Array[Rect2] = []) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for n in me.get_tree().get_nodes_in_group(SOLID):
		var c := n as Control
		if c == null or c == me or not c.is_visible_in_tree() or me.is_ancestor_of(c):
			continue
		var r := c.get_global_rect()
		if r.size.x > 1.0 and r.size.y > 1.0:
			rects.append(r.grow(GAP))
	for r in extra:
		rects.append(r.grow(GAP))
	return rects


## Whether `r` touches none of `rects`.
static func clear(r: Rect2, rects: Array[Rect2]) -> bool:
	for o in rects:
		if r.intersects(o):
			return false
	return true
