class_name UiCache extends Control
## A whole overlay (the HUD: cards, plates, hints, notices) drawn into one picture that is only made again
## when something in it changes, and drawn each frame as that one picture.
##
## Drawn live, the HUD cost ~170 draw calls a frame even with one player (each plate, label, icon and card
## its own), which a browser feels. Most frames nothing in it moves, so this keeps the pieces in an
## offscreen SubViewport the size of the screen (at its real pixel size, so text stays sharp) and renders
## it again only on a change:
##   - a piece redraws (new text, a new icon, a card's ring: its `draw` signal),
##   - a piece moves, resizes, scales or turns (`item_rect_changed`), shows or hides,
##   - a piece fades (modulate / self_modulate: checked each frame, there's no signal for it),
##   - the window changes size.
## While something animates (a pop, a toast sliding in) that is every frame, as before; idle, it's never.
## A picture is made at least every FALLBACK frames anyway (anything a check misses can't stay stale).
##
## Put pieces under `holder` (a full-screen Control: anchors work as on the screen, and positions are
## screen positions). Things that take taps, or read the screen behind them (the blur), stay outside.
## Presentation only.

const FALLBACK := 30

var holder: Control
var _vp: SubViewport
var _items: Array[CanvasItem] = []
var _mods := PackedColorArray()   # each item's modulate and self_modulate, as last drawn
var _set_frame := -1
var _list_dirty := true
var _k := 0.0
var _logical := Vector2.ZERO
var _since := 0
var renders := 0                  # pictures made (tests / benches)


func _init() -> void:
	name = "UiCache"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.gui_disable_input = true
	_vp.size_2d_override_stretch = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	holder = Control.new()
	holder.name = "Cached"
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp.add_child(holder)


func _enter_tree() -> void:
	if not get_tree().node_added.is_connected(_on_added):
		get_tree().node_added.connect(_on_added)
		get_tree().node_removed.connect(_on_removed)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_added):
		get_tree().node_added.disconnect(_on_added)
		get_tree().node_removed.disconnect(_on_removed)


func _on_added(n: Node) -> void:
	if n is CanvasItem and holder.is_ancestor_of(n):
		_list_dirty = true
		mark()


func _on_removed(n: Node) -> void:
	if n is CanvasItem and holder.is_ancestor_of(n):
		_list_dirty = true
		mark()


## Something in it changed: make the picture again this frame.
func mark() -> void:
	var f := Engine.get_process_frames()
	if f != _set_frame:  # (once a frame however many things changed)
		_set_frame = f
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_since = 0
		renders += 1


## Is the picture being made again this frame?
func marked() -> bool:
	return _set_frame == Engine.get_process_frames()


func _relist() -> void:
	_list_dirty = false
	for it in _items:
		if is_instance_valid(it) and it.draw.is_connected(mark):
			it.draw.disconnect(mark)
			it.visibility_changed.disconnect(mark)
			if it is Control:
				(it as Control).item_rect_changed.disconnect(mark)
	_items.clear()
	for n in holder.find_children("*", "CanvasItem", true, false):
		_items.append(n as CanvasItem)
	_items.append(holder)
	_mods.resize(_items.size() * 2)
	for i in _items.size():
		var it := _items[i]
		it.draw.connect(mark)
		it.visibility_changed.connect(mark)
		if it is Control:
			(it as Control).item_rect_changed.connect(mark)
		_mods[i * 2] = it.modulate
		_mods[i * 2 + 1] = it.self_modulate


func _ready() -> void:
	_fit()  # (the screen's size at once: what's inside lays out against it from the start)


## The picture the screen's size (in its real pixels, laid out in the screen's own units).
func _fit() -> void:
	var vp := get_viewport()
	var logical := vp.get_visible_rect().size
	var k := maxf(vp.get_final_transform().get_scale().x, 0.25)
	if logical != _logical or not is_equal_approx(k, _k):
		_logical = logical
		_k = k
		_vp.size = Vector2i(maxi(ceili(logical.x * k), 1), maxi(ceili(logical.y * k), 1))
		_vp.size_2d_override = Vector2i(roundi(logical.x), roundi(logical.y))
		mark()
		queue_redraw()


var _turn := 0
var _fading := 0  # frames since one was fading: all of them looked at meanwhile


func _process(_delta: float) -> void:
	_fit()
	if _list_dirty:
		_relist()
		mark()
	_turn = 1 - _turn
	if _fading > 0:
		_fading -= 1
	for i in (range(_items.size()) if _fading > 0 else range(_turn, _items.size(), 2)):  # (fades: modulate has no signal. Half of them each frame till one starts)
		var it := _items[i]
		var m := it.modulate
		var s := it.self_modulate
		if m != _mods[i * 2] or s != _mods[i * 2 + 1]:
			_mods[i * 2] = m
			_mods[i * 2 + 1] = s
			_fading = 30
			mark()
	_since += 1
	if _since >= FALLBACK:
		mark()


func _draw() -> void:
	draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, _logical), false)
