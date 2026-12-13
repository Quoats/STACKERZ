class_name EditorMinimap extends Control

## The whole level in a strip: one pixel per tile, entities as dots, the view as
## a box. Click or drag on it to jump there.

signal jump(world_pos: Vector2)

const COLORS := {
	"#": Color(0.55, 0.42, 0.3), "%": Color(0.5, 0.62, 0.78), "=": Color(0.8, 0.65, 0.4),
	"/": Color(0.55, 0.42, 0.3), "\\": Color(0.55, 0.42, 0.3), "^": Color(0.9, 0.3, 0.3),
	"~": Color(0.9, 0.35, 0.2), "w": Color(0.3, 0.55, 0.95), "p": Color(0.3, 0.8, 0.4), "B": Color(0.75, 0.4, 0.2),
	"C": Color(0.75, 0.4, 0.2), "?": Color(1.0, 0.8, 0.2), "H": Color(1.0, 0.8, 0.2, 0.45), "o": Color(1.0, 0.95, 0.4),
	"-": Color(0.55, 0.42, 0.3, 0.7), "I": Color(0.6, 0.88, 1.0), "N": Color(1.0, 0.45, 0.7), "<": Color(0.45, 0.47, 0.55),
	">": Color(0.45, 0.47, 0.55), "X": Color(0.8, 0.62, 0.38), "|": Color(0.75, 0.55, 0.3, 0.6),
}
const ENEMY := Color(1.0, 0.3, 0.3)
const ITEM := Color(1.0, 0.9, 0.3)
const OTHER := Color(0.5, 0.9, 1.0)

var editor
var _tex: ImageTexture
var _px := 1.0          # screen pixels per tile
var _held := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func rebuild() -> void:
	var lvl: Level = editor.level
	if lvl == null or lvl.width == 0:
		return
	var img := Image.create(lvl.width, lvl.height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.06, 0.1, 0.85))
	for y in lvl.height:
		for x in lvl.width:
			var c := lvl.ch_str(x, y)
			if COLORS.has(c):
				img.set_pixel(x, y, COLORS[c])
	for d: Dictionary in lvl.entity_defs:
		var x := int(d.get("x", 0))
		var y := int(d.get("y", 0))
		if x < 0 or y < 0 or x >= lvl.width or y >= lvl.height:
			continue
		var group: String = Catalog.TYPES.get(str(d.get("type", "")), {}).get("group", "")
		img.set_pixel(x, y, ENEMY if group in ["Enemies", "Hazards", "Bosses"] else (ITEM if group == "Items" else OTHER))
	var s := lvl.spawn_cell
	if s.x >= 0 and s.y >= 0 and s.x < lvl.width and s.y < lvl.height:
		img.set_pixel(s.x, s.y, Color(0.3, 1.0, 0.4))
	if _tex == null or _tex.get_width() != img.get_width() or _tex.get_height() != img.get_height():
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img)
	queue_redraw()


func _process(_d: float) -> void:
	queue_redraw()  # the view box follows the camera


func _draw() -> void:
	var lvl: Level = editor.level
	if _tex == null or lvl == null:
		return
	_px = minf(size.x / lvl.width, size.y / lvl.height)
	var area := Rect2(Vector2.ZERO, Vector2(lvl.width, lvl.height) * _px)
	draw_rect(area.grow(3), Color(0, 0, 0, 0.6))
	draw_texture_rect(_tex, area, false)
	var cam: Camera2D = editor.cam
	var half: Vector2 = editor.get_viewport_rect().size * 0.5 / cam.zoom.x
	var view := Rect2((cam.position - half) / Level.TILE * _px, half * 2.0 / Level.TILE * _px)
	draw_rect(view.intersection(area.grow(2)), Color(1, 1, 1, 0.9), false, 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_held = event.pressed
		if _held:
			_jump_to(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _held:
		_jump_to(event.position)
		accept_event()


func _jump_to(at: Vector2) -> void:
	if _px > 0.0:
		jump.emit(at / _px * Level.TILE)
