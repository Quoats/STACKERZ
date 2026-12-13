class_name TouchPan extends RefCounted

## Two fingers on an editor's view (a phone or a touchscreen): drag to move around, pinch to zoom.
## One finger stays what it was (the first finger is a mouse: paint, pick, drag). While two are
## down, the first finger's mouse is the camera's, not the brush's.

var touches: Dictionary = {}   # finger -> where it is on screen
var multi := false             # two (or more) fingers are moving the view
var started := false           # ...and that began with the last event (the editor lets go of the brush)
var _mid := Vector2.ZERO
var _dist := 0.0
## A 3D view instead of a 2D camera (the Island Editor's 3D view): func(moved: Vector2, pinch: float), called for
## each two-finger move with how far the fingers' middle moved and how much they spread (1.0: not at all).
var on_3d := Callable()


## Feed it every input event (from _input). True when the event was the camera's: the editor ignores it.
func handle(e: InputEvent, cam: Camera2D, zoom_min: float, zoom_max: float) -> bool:
	started = false
	if e is InputEventScreenTouch:
		var t := e as InputEventScreenTouch
		if t.pressed:
			touches[t.index] = t.position
		else:
			touches.erase(t.index)
		var was := multi
		if touches.size() >= 2:
			multi = true
			started = not was
			_measure()
		elif touches.is_empty():
			multi = false
		return was or multi
	if e is InputEventScreenDrag:
		var d := e as InputEventScreenDrag
		touches[d.index] = d.position
		if touches.size() < 2:
			return multi
		var pts := touches.values()
		var mid: Vector2 = (pts[0] + pts[1]) * 0.5
		var dist: float = (pts[0] as Vector2).distance_to(pts[1])
		if on_3d.is_valid():  # (the 3D view turns and zooms; the 2D camera stays put)
			on_3d.call(mid - _mid, dist / _dist if _dist > 1.0 else 1.0)
			_mid = mid
			_dist = dist
			return true
		var view := cam.get_viewport_rect().size
		var held := cam.position + (_mid - view * 0.5) / cam.zoom.x  # (the spot between the fingers stays under them)
		if _dist > 1.0:
			var z := clampf(cam.zoom.x * dist / _dist, zoom_min, zoom_max)
			cam.zoom = Vector2(z, z)
		cam.position = held - (mid - view * 0.5) / cam.zoom.x
		_mid = mid
		_dist = dist
		return true
	if multi and (e is InputEventMouseButton or e is InputEventMouseMotion):
		return true  # (the first finger's mouse, while two fingers hold the view)
	return false


func _measure() -> void:
	var pts := touches.values()
	_mid = (pts[0] + pts[1]) * 0.5
	_dist = (pts[0] as Vector2).distance_to(pts[1])
