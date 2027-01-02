class_name CachedCanvas extends Control
## A busy HUD piece drawn into a picture of its own, made again every EVERY frames instead of each frame: the live
## minimap and the compass redraw hundreds of shapes, which costs the browser build a lot (with 24 players the minimap
## alone was ~12 ms a frame there). The piece itself goes into an offscreen SubViewport (rendered at the screen's
## real pixel scale, so it stays sharp) and draws as before; this draws its picture, one draw call. The piece still
## places, fades and shows itself as it did (position, modulate, visible): this takes those over each frame.
## The piece asks due() before its queue_redraw(), so its _draw only runs on the frames the picture is made.
## Presentation only.

const EVERY := 3           # a new picture at most every this many frames (and at once when it shows or changes size)

var piece: Control
var _vp: SubViewport
var _scale := 1.0
var _was_visible := false
var _force := true
var _sig: Variant = null      # what the piece last said its picture shows (due(): unchanged, no new picture)
var _decided := -1            # the frame due() last answered...
var _decision := false        # ...and its answer (this frame's picture is made, or not)


func _init(p_piece: Control) -> void:
	piece = p_piece
	name = str(piece.name) + "Cache"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_vp)
	_vp.add_child(piece)
	piece.set_meta(&"cache", self)


## Whether the piece should redraw this frame (the frames its picture is made). `sig`: a summary of what it would
## show (rounded: who's where, which way it faces) - the same as the last picture's, and no new one is made.
static func due(p: Control, sig: Variant = null) -> bool:
	var c: Variant = p.get_meta(&"cache", null)
	if c == null or not is_instance_valid(c):
		return true
	var cc := c as CachedCanvas
	var f := Engine.get_process_frames()
	if cc._decided == f:
		return cc._decision
	var d := cc._due()
	if d and sig != null and not cc._force and sig == cc._sig:
		d = false  # (nothing it shows has moved)
	if d:
		cc._sig = sig
	cc._decided = f
	cc._decision = d
	return d


func _due() -> bool:
	if _decided == Engine.get_process_frames():
		return _decision
	return _force or Engine.get_process_frames() % EVERY == 0


func _process(_delta: float) -> void:
	if piece == null or not is_instance_valid(piece):
		return
	# take over where the piece put itself, its fade and whether it shows
	if piece.position != Vector2.ZERO:  # (not placing itself just now: where it was)
		position = piece.position
	piece.position = Vector2.ZERO
	modulate = piece.modulate
	piece.modulate = Color.WHITE
	visible = piece.visible
	if not visible:
		_was_visible = false
		return
	var k := get_viewport().get_final_transform().get_scale().x if get_viewport() != null else 1.0
	k = maxf(k, 0.25)
	var want := Vector2i(ceili(piece.size.x * k), ceili(piece.size.y * k))
	if want != _vp.size or not is_equal_approx(k, _scale) or not _was_visible:
		_vp.size = want
		_scale = k
		_vp.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(k, k))
		_force = true
		size = piece.size
		piece.queue_redraw()  # (its new size drawn now, not on its next turn)
	_was_visible = true
	if _due():
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_force = false
		queue_redraw()


func _draw() -> void:
	if piece != null and is_instance_valid(piece) and piece.visible:
		draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, piece.size), false)
