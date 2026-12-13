class_name DisplayLayout extends RefCounted

const BASE_VIEWPORT := Vector2(1920, 1080)


static func viewport_size(node: Node) -> Vector2:
	return node.get_viewport().get_visible_rect().size


## The part of the screen that's sure to be seen: inside a phone's notch, rounded corners and home bar
## (Session.safe_insets), less `pad` all round.
static func safe_area(node: Node, pad := Vector2(12.0, 20.0)) -> Rect2:
	var view := viewport_size(node)
	var ins := Session.safe_insets()
	var v := maxf(ins.y, ins.w)  # (top and bottom alike, so a centred page stays centred)
	return Rect2(Vector2(ins.x, v) + pad, Vector2(view.x - ins.x - ins.z, view.y - 2.0 * v) - pad * 2.0)


## Shrink `c` (never grow it) until it fits safe_area(), and show it centred there - wherever its
## container put it. (A CenterContainer whose child is taller than the screen grows past the bottom
## and hangs the child off it: centring on the screen itself is what keeps it all in view.)
static func fit_center(c: Control, pad := Vector2(12.0, 20.0), min_k := 0.4) -> void:
	if c == null or not c.is_visible_in_tree():
		return
	var area := safe_area(c, pad)
	var need := c.size.max(c.get_combined_minimum_size())
	if need.x <= 0.0 or need.y <= 0.0:
		return
	var k := clampf(minf(area.size.x / need.x, area.size.y / need.y), min_k, 1.0)
	var parent := c.get_parent() as Control
	var base := c.position + (parent.global_position if parent != null else Vector2.ZERO)  # (its spot, unscaled)
	var want := area.get_center() - need * k * 0.5  # (where its top-left should show)
	if k >= 0.999:
		var spare := Rect2(base, need)
		if area.grow(1.0).encloses(spare):
			c.scale = Vector2.ONE
			c.pivot_offset = need * 0.5
			return
		k = 0.999  # (it fits but its container hung it off the screen: the same trick moves it)
	c.pivot_offset = (want - base) / (1.0 - k)
	c.scale = Vector2(k, k)


static func composition_offset(size: Vector2) -> Vector2:
	return (size - BASE_VIEWPORT) * 0.5
