class_name ChatBubbles extends RefCounted

## Chat lines as speech bubbles over the player who sent them (Chat: "say" and "/me" lines), in levels and on the
## islands (and their 3D levels), every splitscreen view at once. A bubble pops in over the name tag, follows the
## player, stays SHOW_SEC and fades; a newer line from them replaces it. Graphics > Chat bubbles turns them off
## (Session.settings "chat_bubbles"). Drawing only: nothing here touches the game.

const SHOW_SEC := 6.0
const FADE_SEC := 0.8
const POP_SEC := 0.16
const WRAP := 260.0          # (the widest a line runs before it wraps, in screen pixels)
const SIZE := 22
const SHARP := 2.0           # (an island's bubble is drawn this many times bigger, then shown at its size: crisp text)
const PAD := Vector2(14, 9)
const TAIL := 12.0
const INK := Color(0.1, 0.08, 0.15)
const PAPER := Color(1, 1, 1, 0.96)


## A clean, smooth font for the words (the HUD's pixel font smears at this size on a bubble).
static func font() -> Font:
	return Hud.bold_font()


static func on() -> bool:
	return bool(Session.settings.get("chat_bubbles", true))


## A line from `slot` (a lobby / roster place): its bubble over each of their figures on the screen now.
static func show(tree: SceneTree, slot: int, text: String, kind: String) -> void:
	if slot < 0 or not on() or tree == null or tree.current_scene == null:
		return
	var said := ("* " + text) if kind == "me" else text
	var colour := Session.look_color(Session.color_index_of(slot))
	for p in _figures(tree.current_scene, slot):
		if p is Node2D:
			_show_2d(p as Node2D, said, colour, kind == "me")
		elif p is Node3D:
			_show_3d(p as Node3D, said, colour, kind == "me")


## `slot`'s figures in the scene: a level's Player, an island's (or a 3D section's) MapPlayer.
static func _figures(scene: Node, slot: int) -> Array:
	var out: Array = []
	var hosts: Array = [scene]
	hosts.append_array(scene.get_children())
	for h: Node in hosts:
		var list: Variant = h.get("players")
		if not list is Array:
			continue
		for p: Variant in list:
			if p is Node and is_instance_valid(p) and (p as Node).is_inside_tree() and int((p as Node).get("slot")) == slot \
					and (p as Node).get("twin_of") == null:
				out.append(p)
	return out


## Over a level player's name tag (Player.Tag: screen-sized, over the whole stack they're in).
static func _show_2d(p: Node2D, text: String, colour: Color, me: bool) -> void:
	var bottom: Node2D = Stacking.bottom_of(p) if p is Player else p
	var tag: Node2D = null
	for c in bottom.get_children():
		if c is Player.Tag:
			tag = c
	var at: Node2D = tag if tag != null else bottom
	var old := at.get_node_or_null("ChatBubble_%d" % int(p.get("slot")))
	if old != null:
		old.free()
	var b := Bubble.new(text, colour, me)
	b.name = "ChatBubble_%d" % int(p.get("slot"))
	b.position = Vector2(0, -44)  # (over the name and the host's crown)
	b.z_index = 1
	at.add_child(b)


## Over an island player's name tag: the bubble drawn once into a little picture, a billboard the same size on
## the screen however far (as the tag is: MapTags).
static func _show_3d(p: Node3D, text: String, colour: Color, me: bool) -> void:
	var old := p.get_node_or_null("ChatBubble")
	if old != null:
		old.free()
	var b := Bubble3D.new(text, colour, me)
	b.name = "ChatBubble"
	p.add_child(b)


## The bubble's look: a white rounded box with the player's colour round it and a tail down to them; the words
## wrap at WRAP. Its own clock: pops in, stays, fades, goes (`timed`: off when a Bubble3D runs the clock).
class Bubble extends Node2D:
	var text := ""
	var colour := Color.WHITE
	var me := false
	var timed := true
	var t := 0.0
	var box := Vector2.ZERO    # the box's size (the tail hangs under it)

	func _init(p_text: String, p_colour: Color, p_me: bool) -> void:
		text = p_text
		colour = p_colour
		me = p_me
		var font := ChatBubbles.font()
		var w := minf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE).x, WRAP)
		var sz := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, ceilf(w) + 1.0, SIZE)
		box = Vector2(ceilf(maxf(sz.x, w)) + 1.0, sz.y) + PAD * 2.0

	func _ready() -> void:
		material = Lighting.unlit()

	func _process(delta: float) -> void:
		if not timed:
			return
		t += delta
		if t >= SHOW_SEC + FADE_SEC or not ChatBubbles.on():
			queue_free()
			return
		var pop := clampf(t / POP_SEC, 0.0, 1.0)
		var k := 0.6 + 0.4 * (1.0 - pow(1.0 - pop, 3.0)) + 0.06 * sin(pop * PI)
		scale = Vector2(k, k)
		modulate.a = clampf((SHOW_SEC + FADE_SEC - t) / FADE_SEC, 0.0, 1.0)

	## The size it takes, its tail's tip at (0, 0): a Bubble3D's picture.
	func extent() -> Vector2:
		return box + Vector2(8, TAIL + 8)

	func _draw() -> void:
		var r := Rect2(Vector2(-box.x * 0.5, -box.y - TAIL), box)
		var edge := colour.darkened(0.15)
		var tail := PackedVector2Array([Vector2(-9, r.end.y - 2), Vector2(9, r.end.y - 2), Vector2(0, 0)])
		draw_colored_polygon(PackedVector2Array([tail[0] + Vector2(-3, 0), tail[1] + Vector2(3, 0), Vector2(0, 4)]), edge)
		draw_style_box(UiKit.box(PAPER if not me else PAPER.lerp(colour, 0.18), edge, 3, 14), r)
		draw_colored_polygon(tail, PAPER if not me else PAPER.lerp(colour, 0.18))
		var font := ChatBubbles.font()
		var at := r.position + Vector2(PAD.x, PAD.y + font.get_ascent(SIZE))
		draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - PAD.x * 2.0, SIZE, -1,
			INK if not me else INK.lerp(colour.darkened(0.5), 0.6))


## The same bubble on an island: drawn once into a SubViewport, shown on a camera-facing Sprite3D over the tag.
class Bubble3D extends Sprite3D:
	var _b: Bubble
	var _vp: SubViewport
	var _t := 0.0

	func _init(text: String, colour: Color, me: bool) -> void:
		_b = Bubble.new(text, colour, me)
		_b.timed = false
		var ext := _b.extent()
		_vp = SubViewport.new()
		_vp.transparent_bg = true
		_vp.disable_3d = true
		_vp.gui_disable_input = true
		_vp.size = Vector2i(ceili(ext.x * SHARP), ceili(ext.y * SHARP))
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_b.scale = Vector2(SHARP, SHARP)
		_b.position = Vector2(ext.x * 0.5, ext.y - 4.0) * SHARP
		_vp.add_child(_b)
		add_child(_vp)
		texture = _vp.get_texture()
		billboard = BaseMaterial3D.BILLBOARD_ENABLED
		fixed_size = false         # (in the world: smaller far away, hidden behind walls and hills, like the name tags)
		pixel_size = 0.0008 * 14.0 / SHARP  # (the name tag's size at the usual camera distance: MapTags)
		no_depth_test = false
		shaded = false
		double_sided = true
		render_priority = 11      # (over the name tags: MapTags)
		alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		centered = true
		offset = Vector2(0, ext.y * 0.5 + 30.0) * SHARP   # (its tail's tip just over the name)

	func _process(delta: float) -> void:
		_t += delta
		if _t >= SHOW_SEC + FADE_SEC or not ChatBubbles.on():
			queue_free()
			return
		var p := get_parent()
		var tag: Variant = p.get("tag")
		position = (tag as Label3D).position if tag is Label3D else Vector3(0, 1.8, 0)
		visible = p is Node3D and (p as Node3D).is_visible_in_tree()
		var pop := clampf(_t / POP_SEC, 0.0, 1.0)
		var k := 0.6 + 0.4 * (1.0 - pow(1.0 - pop, 3.0)) + 0.06 * sin(pop * PI)
		scale = Vector3(k, k, k)
		modulate.a = clampf((SHOW_SEC + FADE_SEC - _t) / FADE_SEC, 0.0, 1.0)
