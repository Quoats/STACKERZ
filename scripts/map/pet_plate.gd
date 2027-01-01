class_name PetPlate extends Sprite3D

## A pet's nameplate at the Pet Sanctuary: a slim dark plate over its head - its name, its stage and level, and its XP as a
## line in the stage's colour - that fades in as you come near and out as you go. In a clean plain font, nothing like the
## people's white speech bubbles (SpeechBubble). Drawn once into its own little picture, and again only when it changes.
## Presentation only.

const PIXEL := 0.0068
const FADE := 5.0           # (a fifth of a second in or out)
const NAME_PX := 34
const SUB_PX := 22
const RING := 34.0          # the ring Grab fills: its middle line's radius...
const RING_W := 10.0         # ...and how thick
const STEPS := 48.0         # (drawn again this many times as it fills)

var near := false
var ring := 0.0             # how full the ring is (say it before `say`)
var _vp: SubViewport
var _face: Face
var _a := 0.0
static var _bold: FontVariation


func _init() -> void:
	name = "PetPlate"
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pixel_size = PIXEL
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	no_depth_test = true
	render_priority = 5
	visible = false
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.size = Vector2i(8, 8)
	add_child(_vp)
	_face = Face.new()
	_vp.add_child(_face)


static func bold() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.55
	return _bold


## `title`: its name; `sub`: under it; `colour`: its stage's; `k`: how far to its next level; `hint`: the Grab button's name, in the middle of the ring that
## holding it fills (`ring`; "": none).
func say(title: String, sub: String, colour: Color, k: float, hint := "") -> void:
	var now := [title, sub, colour, snappedf(k, 0.01), hint, roundf(ring * STEPS) / STEPS]
	if now == _face.shown and texture != null:
		return
	_face.shown = now
	var w := maxf(bold().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_PX).x,
		ThemeDB.fallback_font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, SUB_PX).x)
	var box := Vector2i(int(ceilf(w)) + 52, 92 + (96 if hint != "" else 0))
	_face.size = box
	_vp.size = box
	_face.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	texture = _vp.get_texture()
	offset = Vector2(0, box.y * 0.5)


func fade(delta: float) -> void:
	_a = move_toward(_a, 1.0 if near else 0.0, delta * FADE)
	visible = _a > 0.01
	modulate.a = smoothstep(0.0, 1.0, _a)


class Face extends Control:
	var shown := []

	func _draw() -> void:
		if shown.is_empty():
			return
		var colour: Color = shown[2]
		var w := size.x
		var plate := Rect2(2, 2, w - 4, 88)
		draw_style_box(UiKit.box(Color(0.05, 0.06, 0.12, 0.86), Color(colour, 0.9), 2, 20), plate)
		var f := PetPlate.bold()
		draw_string(f, Vector2(0, 40), shown[0], HORIZONTAL_ALIGNMENT_CENTER, w, NAME_PX, Color.WHITE)
		draw_string(ThemeDB.fallback_font, Vector2(0, 66), shown[1], HORIZONTAL_ALIGNMENT_CENTER, w, SUB_PX, colour.lightened(0.3))
		var track := Rect2(22, 75, w - 44, 6)
		draw_style_box(UiKit.box(Color(1, 1, 1, 0.16), Color.TRANSPARENT, 0, 3), track)
		if float(shown[3]) > 0.0:
			track.size.x = maxf(track.size.x * float(shown[3]), 6.0)
			draw_style_box(UiKit.box(colour, Color.TRANSPARENT, 0, 3), track)
		if str(shown[4]) != "":
			_ring(Vector2(w * 0.5, 92 + 49), shown[4], float(shown[5]))

	## A dark disc with the button's name, and a ring round it that fills clockwise from the top.
	func _ring(c: Vector2, key: String, k: float) -> void:
		draw_circle(c, PetPlate.RING + PetPlate.RING_W * 0.5 + 3.0, Color(0.05, 0.06, 0.12, 0.9), true, -1.0, true)
		draw_arc(c, PetPlate.RING, 0.0, TAU, 64, Color(1, 1, 1, 0.22), PetPlate.RING_W, true)
		if k > 0.0:
			draw_arc(c, PetPlate.RING, -PI * 0.5, -PI * 0.5 + TAU * k, 64, Color(1.0, 0.83, 0.25), PetPlate.RING_W, true)
			for a: float in [-PI * 0.5, -PI * 0.5 + TAU * k]:  # (round ends)
				draw_circle(c + Vector2(cos(a), sin(a)) * PetPlate.RING, PetPlate.RING_W * 0.5, Color(1.0, 0.83, 0.25), true, -1.0, true)
		var f := PetPlate.bold()
		var px := 32
		var wide := f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if wide > 48.0:
			px = maxi(int(px * 48.0 / wide), 9)
		draw_string(f, c + Vector2(-PetPlate.RING, px * 0.36), key, HORIZONTAL_ALIGNMENT_CENTER, PetPlate.RING * 2.0, px, Color.WHITE)
