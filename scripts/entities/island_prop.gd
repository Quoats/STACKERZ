extends Entity

## Decoration only: one of the islands' props (a tree, a fence, a lamp, a crystal...: MapData.PROP_TYPES),
## in a side-on level - the same things the Island Editor places, so a level and an island can be dressed
## alike (and a level turned 3D one day keeps them). `scale`, `flip`, and `front` (drawn over the players).
## A mushroom is red or purple (by its cell, as on the islands) and bouncy: land on its cap and you spring up,
## higher holding Jump (as the islands' mushrooms: MapCarry._mushroom_bounce).

const BOUNCE := -820.0
const BOUNCE_HELD := -1050.0   # (the meadow decor mushroom's spring, Prop.BOUNCE)

var _tall := 64.0
var _mushroom := false

const WORLD_EDITOR_GD := "res://scripts/ui/world_editor.gd"


func setup() -> void:
	super()
	var s := Sprite2D.new()
	var kind := str(prop("kind", "tree"))
	if not kind in MapData.PROP_TYPES:
		kind = "tree"
	_mushroom = kind == "mushroom"
	var icon := kind
	if _mushroom and (cell().x + cell().y) % 2 != 0:
		icon = "mushroom_purple"
	s.texture = load(WORLD_EDITOR_GD).prop_icon(icon, str(prop("_theme", theme())))  # (_theme: the editor's preview)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if kind == "flower":  # (its own kind and colour by its cell, as the islands' 3D ones: FlowerModels; ink, smooth)
		s.texture = FlowerModels.icon(cell())
		s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tall := float(s.texture.get_height()) if s.texture != null else 32.0
	var k := clampf(float(prop("scale", 1.0)), 0.25, 4.0) * (TILE * 2.0 / maxf(tall, 8.0))  # (two tiles tall)
	s.scale = Vector2(-k if bool(prop("flip", false)) else k, k)
	s.centered = true
	if s.texture != null:
		s.offset = Vector2(0, -s.texture.get_height() * 0.5)
	add_child(s)
	z_index = 6 if bool(prop("front", false)) else -1
	_tall = absf(s.scale.y) * (float(s.texture.get_height()) if s.texture != null else 32.0)


## A mushroom's cap (its top half, most of its width); nothing else is touched.
func hit_rect() -> Rect2:
	if not _mushroom:
		return Rect2()
	var w := _tall * 0.8
	return Rect2(position.x - w * 0.5, position.y - _tall, w, _tall * 0.45)


func touch(p: Player) -> void:
	if not _mushroom or p.velocity.y <= 120.0 or p.position.y > position.y - _tall * 0.6:
		return  # (only coming down onto the cap from above)
	p.velocity.y = BOUNCE_HELD if p.input.is_held(InputFrame.JUMP) else BOUNCE
	p.grounded = false
	Sfx.play(&"spring", position)
	world.effect("poof", Vector2(position.x, position.y - _tall * 0.9))
