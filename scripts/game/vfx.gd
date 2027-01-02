class_name Vfx

## The game's effects: sprite animations picked out of the free assets library
## (tools/import_vfx.py -> assets/vfx/). One table of events (EVENTS) says what
## each thing that happens looks like, and the same event looks the same in a
## level (2D, game pixels) and on the world map (a camera-facing billboard,
## scaled like the players there).
##   - Every positioned sound plays its event (Sfx.play calls on_sound), so
##     anything that makes a noise gets an effect.
##   - A player's own sounds go through sound(): their effects are recoloured in
##     the player's look (TINT: the effect's light and dark mapped onto the
##     look's palette), so every player keeps feeling like their colour.
##   - spawn() plays one effect; attach() keeps a looping one on a node.
## Presentation only: never reads or writes the simulation.

const DATA := "res://assets/vfx/vfx.json"
const MAX_LIVE := 160          # effects on screen at once (more are skipped)
const MAP_PX := 0.016          # world-map metres per game pixel of an effect (players are drawn at 0.025, but
                               # the map is seen from further away: effects a bit smaller keep it readable)

## event: [[effect, {options}], ...]. Options: at ("feet"/"head"), scale,
## offset (game px), flip (with the dir passed in), spin (random rotation),
## tint (false: never the player's look), z (-1 behind things).
const EVENTS := {
	# a player's moves (sound(): in their look)
	&"jump": [["dust_jump", {at = "feet"}]],
	&"double_jump": [["air_ring", {at = "feet"}], ["puff", {at = "feet", scale = 0.7}]],
	&"land": [["dust_land", {at = "feet", scale = 0.8}]],
	&"land_hard": [["dust_land", {at = "feet", scale = 1.2}], ["ground_ring", {at = "feet", scale = 0.8}]],
	&"skid": [["side_spray", {at = "feet", flip = true}]],
	&"wall_jump": [["hit_star", {scale = 0.55}], ["side_spray", {flip = true, scale = 0.8}]],
	&"spin": [["star_poof", {spin = true}]],
	&"pound": [["ground_burst", {at = "feet"}], ["ground_ring", {at = "feet"}]],
	&"pound_jump": [["ground_ring", {at = "feet", scale = 1.3}], ["air_ring", {at = "feet", scale = 1.3}], ["light_burst", {at = "feet", scale = 0.6}], ["sparkle", {scale = 0.8}]],
	&"bonk": [["hit_star", {at = "head", tint = false}], ["star_poof", {at = "head", scale = 0.8}], ["puff", {scale = 0.6}]],
	&"roll_boost": [["side_spray", {at = "feet", flip = true}], ["puff", {at = "feet", scale = 0.5}]],
	&"flutter": [["puff", {at = "feet", scale = 0.6}]],
	&"spring": [["ground_pop", {at = "feet"}], ["dust_land", {at = "feet", scale = 0.7}]],
	&"bounce": [["ground_pop", {at = "feet", scale = 0.8}]],
	&"hurt": [["hit_star", {tint = false}]],
	&"die": [["skull", {}], ["hit_burst", {tint = false, scale = 0.7}]],
	&"one_up": [["hearts", {at = "head"}]],
	&"mount": [["poof", {at = "feet"}]],
	&"dismount": [["poof", {at = "feet", scale = 0.8}]],
	&"throw": [["puff", {scale = 0.8}]],
	&"grab": [["sparkle_pop", {scale = 0.5}]],
	&"bubble": [["bubbles", {}]],
	&"respawn": [["warp", {}]],
	&"beam_in": [["warp", {}]],
	&"beam_out": [["warp", {}]],
	&"tp_join": [["warp", {}]],
	&"tp_leave": [["warp", {}]],
	&"powerup": [["sparkle", {}], ["light_burst", {scale = 0.5}]],
	&"star": [["sparkle_pop", {}], ["sparkle", {scale = 1.2}]],
	# the world
	&"stomp": [["hit_star", {}], ["puff", {scale = 0.7}]],
	&"kick": [["hit_star", {scale = 0.8}]],
	&"bump": [["sparks", {scale = 0.7}]],
	&"boss_hit": [["hit_burst", {}], ["sparks", {}]],
	&"boss_down": [["boom_epic", {}], ["firework_a", {offset = Vector2(-90, -120)}], ["firework_b", {offset = Vector2(90, -150)}]],
	&"boom": [["boom", {}], ["smoke", {scale = 1.2}]],
	&"cannon": [["muzzle", {}], ["smoke", {scale = 0.8}]],
	&"beep": [["muzzle", {offset = Vector2(0, -26)}]],
	&"crumble": [["smoke_ring", {scale = 0.8}]],
	&"pop": [["pop", {scale = 0.8}]],
	&"coin": [["sparkle_pop", {scale = 0.45}]],
	&"item_appear": [["light_burst", {scale = 0.5}], ["sparkle", {scale = 0.7}]],
	&"secret": [["light_burst", {}], ["sparkle", {}]],
	&"switch": [["sparks", {}]],
	&"checkpoint": [["firework_a", {offset = Vector2(0, -80)}], ["light_burst", {scale = 0.6}]],
	&"goal": [["firework_a", {offset = Vector2(-70, -110)}], ["firework_b", {offset = Vector2(70, -140)}], ["light_burst", {}]],
	&"clear": [["firework_b", {offset = Vector2(0, -120)}]],
	&"medal": [["light_burst", {scale = 0.7}], ["sparkle", {}]],
	&"rescue": [["hearts", {}], ["sparkle", {scale = 0.7}]],
	&"bumper": [["hit_ring", {}]],
	&"gate": [["sparkle", {}]],
	&"puff": [["poof", {}]],
	&"snort": [["puff", {}]],
	&"thud": [["dust_land", {scale = 0.7}]],
	&"roar": [["burst_ring", {scale = 1.6}]],
	&"pipe": [["smoke", {}]],
	&"chest": [["light_burst", {scale = 0.8}], ["coins", {}], ["sparkle", {}]],
}

const TINT := """
uniform bool tinted = false;
uniform vec4 dark;
uniform vec4 mid;
uniform vec4 light;
uniform vec4 top;
uniform float boost = 1.0;
vec4 vfx_colour(vec4 c) {
	if (tinted) {
		float l = clamp(dot(c.rgb, vec3(0.3, 0.59, 0.11)) * 1.15, 0.0, 1.0);
		c.rgb = l < 0.45 ? mix(dark.rgb, mid.rgb, l / 0.45) : l < 0.85 ? mix(mid.rgb, light.rgb, (l - 0.45) / 0.4)
			: mix(light.rgb, top.rgb, (l - 0.85) / 0.15);
	}
	return vec4(c.rgb * boost, c.a);
}
"""
const SHADER_2D := "shader_type canvas_item;\n" + TINT + """
varying vec4 tint;
void vertex() {
	tint = COLOR;  // modulate
}
void fragment() {
	COLOR = vfx_colour(texture(TEXTURE, UV)) * tint;
}
"""
const SHADER_2D_GLOW := "shader_type canvas_item;\nrender_mode unshaded;\n" + TINT + """
varying vec4 tint;
void vertex() {
	tint = COLOR;  // modulate
}
void fragment() {
	COLOR = vfx_colour(texture(TEXTURE, UV)) * tint;
}
"""
## Billboards (SpriteBase3D doesn't hand its texture to a replaced material: `sheet`).
const SHADER_3D := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never;\n" + TINT + """
uniform sampler2D sheet : filter_nearest, source_color;
varying vec4 tint;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(MAIN_CAM_INV_VIEW_MATRIX[0], MAIN_CAM_INV_VIEW_MATRIX[1],
		MAIN_CAM_INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	tint = COLOR;
}
void fragment() {
	vec4 c = vfx_colour(texture(sheet, UV)) * tint;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
"""
## Lying where it's put (Sprite3D.axis), not facing the camera: a trail's paint on the map's ground.
const SHADER_3D_FLAT := "shader_type spatial;\nrender_mode unshaded, cull_disabled, depth_draw_never;\n" + TINT + """
uniform sampler2D sheet : filter_nearest, source_color;
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 c = vfx_colour(texture(sheet, UV)) * tint;
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
"""
## Sheets drawn smooth, not in pixels ("smooth" in vfx.json too): tools/make_warp_fx.py.
const SMOOTH := ["res://assets/vfx/warp.png"]
## How a sheet_material() is drawn: in a level (or the UI), as a billboard, or flat.
enum View { CANVAS, BILLBOARD, FLAT }

## Looping effects on things in a level (and the map's), by type: [effect, offset, scale].
const AMBIENT := {
	"medal": ["twinkle", Vector2(0, -26), 1.0], "powerup": ["twinkle", Vector2(0, -22), 0.8],
	"heart": ["twinkle", Vector2(0, -20), 0.6], "secret_hat": ["twinkle", Vector2(0, -22), 0.9],
	"goal": ["twinkle", Vector2(0, -150), 1.3], "goal_interact": ["twinkle", Vector2(0, -150), 1.3],
	"captive": ["twinkle", Vector2(0, -40), 0.7], "ember": ["fire", Vector2(0, 4), 0.7],
	"chest": ["twinkle", Vector2(0, -30), 0.8],
}

static var layer_2d: Node2D   # a level's effects layer (World sets it)
static var layer_3d: Node3D   # the world map (WorldMap sets it)
static var _data: Dictionary = {}
static var _frames: Dictionary = {}     # effect -> SpriteFrames
static var _mats: Dictionary = {}       # [sheet or "", glow, look, View] -> ShaderMaterial
static var _spawned: Dictionary = {}    # effects spawned once already (HitchLog: the first is noted)
static var _shaders: Dictionary = {}
static var _live := 0
static var _rng := RandomNumberGenerator.new()


## One of the chests (assets/vfx/chests.png): wood, iron, gold, crystal, or a world's own.
static func chest_texture(name: String) -> AtlasTexture:
	var d := data()
	var i := int(d.get("chests", {}).get(name, d.get("chests", {}).get("wood", 0)))
	var c := int(d.get("chest_cell", 22))
	if not d.has("chest_sheet"):
		return null
	var at := AtlasTexture.new()
	var ink: Dictionary = Art.atlas().get("chests_ink", {}) if Styles.ink("items") else {}  # (a chest is an item)
	var k := chest_k()
	at.atlas = load(str(ink.sheet if not ink.is_empty() else d.chest_sheet))
	at.region = Rect2(i * c * k, 0, c * k, c * k)
	return at


## Texels per chest-art pixel in the sheet chest_texture() uses: the ink chests are drawn
## at 2x (Chest and MapBuilder crop the lid/body rows and scale by this).
static func chest_k() -> int:
	return int(Art.atlas().get("chests_ink", {}).get("k", 1)) if Styles.ink("items") and Art.atlas().has("chests_ink") else 1


## A random point in `area` (effects' own randomness: never the simulation's).
static func jitter(area: Rect2) -> Vector2:
	return area.position + Vector2(_rng.randf() * area.size.x, _rng.randf() * area.size.y)


static func data() -> Dictionary:
	if _data.is_empty() and FileAccess.file_exists(DATA):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
		if parsed is Dictionary:
			_data = parsed
	return _data


static func info(id: String) -> Dictionary:
	return data().get("effects", {}).get(id, {})


## A sound with a position was played (Sfx.play): its event, if it has one.
static func on_sound(sound: StringName, at: Variant, look := -1, dir := 0.0) -> void:
	if EVENTS.has(sound):
		event(sound, at, look, dir)


## A player's own sound and its effect, in their look (`dir`: which way they face).
static func sound(sound: StringName, at: Variant, look: int, pitch := 1.0, dir := 0.0) -> void:
	Sfx.play(sound, at, pitch, false)
	on_sound(sound, at, look, dir)


## Plays every effect of `name` at `at` (Vector2: a level; Vector3: the world map).
static func event(name: StringName, at: Variant, look := -1, dir := 0.0) -> void:
	for e: Array in EVENTS.get(name, []):
		var o: Dictionary = e[1]
		spawn(e[0], at, look if bool(o.get("tint", true)) else -1, o, dir)


## One effect. `look`: a player's colour index to recolour it in (-1: as drawn).
static func spawn(id: String, at: Variant, look := -1, o := {}, dir := 0.0) -> Node:
	var e := info(id)
	if e.is_empty() or _live >= MAX_LIVE:
		return null
	if not _spawned.has(id):
		_spawned[id] = true
		HitchLog.note("vfx " + id)
	var node: Node
	if at is Vector3:
		if layer_3d == null or not is_instance_valid(layer_3d) or not layer_3d.is_inside_tree():
			return null
		node = _sprite_3d(id, e, look, o, at, dir)
		layer_3d.add_child(node)
	elif at is Vector2:
		if layer_2d == null or not is_instance_valid(layer_2d) or not layer_2d.is_inside_tree():
			return null
		node = _sprite_2d(id, e, look, o, at, dir)
		layer_2d.add_child(node)
	else:
		return null
	_live += 1
	node.tree_exited.connect(func() -> void: _live -= 1)
	return node


## The looping effect a thing of `type` wears (AMBIENT), if any.
static func ambient(node: Node, type: String) -> Node:
	var a: Array = AMBIENT.get(type, [])
	if a.is_empty():
		return null
	var off: Variant = a[1]
	if node is Node3D:
		off = Vector3(a[1].x, -a[1].y, 0.0) * MAP_PX
	return attach(a[0], node, off, -1, float(a[2]))


## A looping effect riding on `parent` (offset in its own units), e.g. a medal's twinkle.
static func attach(id: String, parent: Node, offset: Variant = null, look := -1, scale := 1.0) -> Node:
	var e := info(id)
	if e.is_empty() or parent == null:
		return null
	var node: Node
	if parent is Node3D:
		node = _sprite_3d(id, e, look, {scale = scale}, Vector3.ZERO, 0.0)
		parent.add_child(node)
		(node as Node3D).position = offset if offset is Vector3 else Vector3.ZERO
	else:
		node = _sprite_2d(id, e, look, {scale = scale}, Vector2.ZERO, 0.0)
		parent.add_child(node)
		(node as Node2D).position = offset if offset is Vector2 else Vector2.ZERO
	return node


static func _sprite_2d(id: String, e: Dictionary, look: int, o: Dictionary, at: Vector2, dir: float) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = _frames_of(id, e)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if bool(e.get("smooth", false)) else CanvasItem.TEXTURE_FILTER_NEAREST
	var k := float(e.scale) * float(o.get("scale", 1.0))
	s.scale = Vector2(k * (-1.0 if bool(o.get("flip", false)) and dir < 0.0 else 1.0), k)
	if bool(o.get("spin", false)):
		s.rotation = _rng.randf() * TAU
	if e.anchor == "bottom":
		s.offset.y = -float(e.h) * 0.5
	var off: Vector2 = o.get("offset", Vector2.ZERO)
	match str(o.get("at", "")):
		"feet":
			off.y += Tuning.FEET_Y
		"head":
			off.y += Tuning.SPRITE_OFFSET.y - 30.0
	s.position = at + off
	s.z_index = int(o.get("z", 0))
	s.material = _material("", bool(e.glow), look, false)
	_play(s, e)
	return s


static func _sprite_3d(id: String, e: Dictionary, look: int, o: Dictionary, at: Vector3, dir: float) -> AnimatedSprite3D:
	var s := AnimatedSprite3D.new()
	s.sprite_frames = _frames_of(id, e)
	var k := float(e.scale) * float(o.get("scale", 1.0))
	s.pixel_size = MAP_PX * k
	s.flip_h = bool(o.get("flip", false)) and dir < 0.0
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if e.anchor == "bottom":
		s.offset.y = float(e.h) * 0.5
	var off2: Vector2 = o.get("offset", Vector2.ZERO)
	var off := Vector3(off2.x, -off2.y, 0.0) * MAP_PX
	match str(o.get("at", "")):
		"feet":
			off.y -= MapPlayer.FEET
		"head":
			off.y += 1.1
	s.position = at + off
	s.material_override = _material(id, bool(e.glow), look, true)
	_play(s, e)
	return s


static func _play(s: Node, e: Dictionary) -> void:
	s.call(&"play", &"fx")
	if not bool(e.loop):
		s.connect(&"animation_finished", s.queue_free)


## An effect's sheet in the art style (tools/ink_vfx.py made the ink twins).
static func sheet_path(e: Dictionary) -> String:
	return str(e.path_ink) if Art.ink_on() and e.has("path_ink") else str(e.path)


static func _frames_of(id: String, e: Dictionary) -> SpriteFrames:
	var key := "%s|%s" % [id, Art.ink_on()]
	if _frames.has(key):
		return _frames[key]
	var sf := SpriteFrames.new()
	sf.rename_animation(&"default", &"fx")
	sf.set_animation_speed(&"fx", float(e.fps))
	sf.set_animation_loop(&"fx", bool(e.loop))
	var tex: Texture2D = load(sheet_path(e))
	var cols := int(e.get("cols", 1 << 20))  # a wide strip wraps onto rows (tools/tex_fit.py)
	for i in int(e.frames):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2((i % cols) * int(e.w), (i / cols) * int(e.h), int(e.w), int(e.h))
		sf.add_frame(&"fx", at)
	_frames[key] = sf
	return sf


## The material for an effect: lit or glowing, as drawn or in a player's look.
static func _material(id: String, glow: bool, look: int, three_d: bool) -> ShaderMaterial:
	return sheet_material(sheet_path(info(id)) if three_d else "", glow, look, View.BILLBOARD if three_d else View.CANVAS)


## The effects' material for any sheet of sprites (also the trails'): lit or
## glowing, as drawn or in a player's look (-1: as drawn). 2D materials don't
## depend on the sheet; 3D ones carry it (`sheet`).
static func sheet_material(sheet: String, glow: bool, look: int, view: View) -> ShaderMaterial:
	var key := [sheet if view != View.CANVAS else "", glow, look, view]
	if _mats.has(key):
		return _mats[key]
	var code: String = [SHADER_2D_GLOW if glow else SHADER_2D, SHADER_3D, SHADER_3D_FLAT][view]
	if view != View.CANVAS and sheet in SMOOTH:
		code = code.replace("filter_nearest", "filter_linear")
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
		if _shaders.size() == 1:
			Session.look_changed.connect(_on_look_changed)
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	m.set_shader_parameter(&"boost", 1.35 if glow else 1.0)
	if view != View.CANVAS:
		m.set_shader_parameter(&"sheet", load(sheet))
	_tint(m, look)
	_mats[key] = m
	return m


static func _tint(m: ShaderMaterial, look: int) -> void:
	m.set_shader_parameter(&"tinted", look >= 0)
	if look < 0:
		return
	var pal := SpriteLibrary.palette(Session.look(look))
	m.set_shader_parameter(&"dark", pal[2])
	m.set_shader_parameter(&"mid", pal[3])
	m.set_shader_parameter(&"light", pal[4])
	m.set_shader_parameter(&"top", pal[5].lerp(Color.WHITE, 0.4))


static func _on_look_changed(index: int) -> void:
	for key: Array in _mats:
		if int(key[2]) == index:
			_tint(_mats[key], index)
