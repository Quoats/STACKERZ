class_name Entity extends CharacterBody2D

## Anything placed in a level besides terrain: enemies, platforms, pickups,
## NPCs, switches, bosses. The World ticks entities in a fixed order (by id) and
## calls touch() for every alive player overlapping hit_rect(). Gameplay state
## lives in plain vars and goes into snapshot() for the online desync hash, so:
## no randomness, no reading the clock - use `t` (this entity's sim time).

const TILE := 64
const ENEMY_LAYER := 16

var world: World
var def: Dictionary = {}
var type := ""
var id := 0
var alive := true            # false: removed at the end of the tick
var active := false
var always_active := false   # platforms, NPCs, switches never sleep
var early := false           # ticked before players move (moving platforms)
var spins := false           # can be a spinning shell (is_spinning_shell)
var trapped := false         # held in a Bubble Blaster bubble (bubble_shot.gd): not ticked, harmless
var size := Vector2(40, 40)  # hit box, bottom-centered on position
var t := 0.0
var sprite: AnimatedSprite2D


func _init() -> void:
	collision_layer = 0
	collision_mask = 0


func prop(n: String, d: Variant = null) -> Variant:
	return def.get(n, d)


func cell() -> Vector2i:
	return Vector2i(int(def.get("x", 0)), int(def.get("y", 0)))


## Called once after the World added it. Set position, sprite, flags here.
func setup() -> void:
	position = Vector2(float(def.px), float(def.py)) if def.has("px") else Level.anchor(cell())


## One simulation step (only while active).
func tick(_dt: float) -> void:
	pass


## An alive player overlaps this entity's hit box this tick.
func touch(_p: Player) -> void:
	pass


## Something hit it: "spin", "throw", "star", "shell", "bump".
func hit(_how: String, _from_x: float) -> void:
	pass


func hit_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y - size.y, size.x, size.y)


## What a bot should steer clear of here (BotBrain._blocked, BotTactics._threats): a hazard that isn't an Enemy
## - a spike trap that's up, a saw, a fire bar - returns where it hurts; everything else nothing.
func bot_hazard() -> Rect2:
	return Rect2()


## For the bots too: that in pieces, and where each is off to: [box, speed, can be stomped, [how far from there every 4 ticks]]
## (without the last it's where its speed takes it). For the ones that don't go in a straight line.
func bot_hurts() -> Array:
	var r := bot_hazard()
	return [[r.grow(4.0), Vector2.ZERO]] if r.size != Vector2.ZERO else []


func snapshot(out: PackedFloat64Array) -> void:
	out.append_array(PackedFloat64Array([id, position.x, position.y, velocity.x, velocity.y, t, int(alive), int(trapped)]))


func set_sprite(sheet: String, anim := "") -> void:
	if sprite != null:
		sprite.queue_free()
	sprite = Art.sprite(sheet, anim)
	tilt_holder().add_child(sprite)


## The node the art hangs from: it leans with slopes and sits the art on the ground
## (GroundTilt, presentation only). Created on first use; feet are this node's origin.
func tilt_holder() -> GroundTilt:
	var h := get_node_or_null("GroundTilt") as GroundTilt
	if h == null:
		h = GroundTilt.new()
		h.name = "GroundTilt"
		add_child(h)
	return h


func play(anim: String) -> void:
	if sprite != null and sprite.animation != anim and sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)


func theme() -> String:
	return world.level.theme if world != null and world.level != null else "meadow"


## Give it a physics body so move_and_slide works against terrain.
func add_body(body_size: Vector2) -> void:
	collision_layer = ENEMY_LAYER
	collision_mask = 1 | 8
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = body_size
	cs.shape = r
	cs.position = Vector2(0, -body_size.y * 0.5)
	add_child(cs)


## Speech bubble drawn above an NPC (presentation only).
func say(text: String, color := Color.WHITE) -> void:
	var b := get_node_or_null("Bubble") as Bubble
	if text == "":
		if b != null:
			b.queue_free()
		return
	if b == null:
		b = Bubble.new()
		b.name = "Bubble"
		# (in its place and size before it's first drawn: it flashed up big, down at their feet, for a frame)
		b.position = Vector2(0, -size.y - 24)
		b.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		b.fit(get_viewport().get_camera_2d() if is_inside_tree() else null)
		add_child(b)
	b.position = Vector2(0, -size.y - 24)
	b.set_text(text, color)


class Bubble extends Node2D:
	var _text := ""
	var _color := Color.WHITE

	func _ready() -> void:
		z_index = 110  # over the players' P1 tags (100), so what an NPC says stays readable
		material = Lighting.unlit()

	func set_text(s: String, c: Color) -> void:
		if s != _text or c != _color:
			_text = s
			_color = c
			queue_redraw()

	func _process(_d: float) -> void:
		fit(get_viewport().get_camera_2d())

	## The same size on screen whatever the camera's zoom.
	func fit(cam: Camera2D) -> void:
		scale = Vector2.ONE / maxf(cam.zoom.x if cam != null else 1.0, 0.01) * 0.9

	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var lines := _text.split("\n")
		var w := 0.0
		for l in lines:
			w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x)
		var h := lines.size() * 26.0
		var box := Rect2(-w * 0.5 - 14, -h - 18, w + 28, h + 14)
		draw_rect(box.grow(3), Color(0.1, 0.1, 0.15))
		draw_rect(box, Color(1, 1, 1, 0.96))
		draw_colored_polygon(PackedVector2Array([Vector2(-10, box.end.y), Vector2(10, box.end.y), Vector2(0, box.end.y + 14)]), Color(1, 1, 1, 0.96))
		for i in lines.size():
			var lw := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
			draw_string(font, Vector2(-lw * 0.5, box.position.y + 28 + i * 26), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
				Color(0.12, 0.12, 0.18) if _color == Color.WHITE else _color)


## Is `n` within `r` of the screen? A moving picture far off holds still instead of being made again every frame
## (presentation only; r is in the level's own pixels).
static func in_sight(n: CanvasItem, r: float) -> bool:
	var t := n.get_global_transform_with_canvas()
	return n.get_viewport_rect().grow(r * maxf(t.x.length(), t.y.length())).has_point(t.origin)
