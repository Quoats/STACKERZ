class_name SpriteLibrary

## The players' frames and looks. tools/make_figures.py renders the rig once and
## colour-free (light, sheen and outlines; the levels' side view at double
## resolution, 16 directions for the world map), so every player shares one
## SpriteFrames and only the material differs: the look shader below colours
## the sheet live from a look (Session.look: colour, metallic, roughness,
## emissive). Level sprites and map billboards use the same shading.

const FRAME := 128  # a level frame, in game pixels (the sheet has `scale` texels per pixel)

## The look: its palette (palette()'s sRGB colours: Godot takes them, and a
## canvas item's output with HDR 2D on, as sRGB and converts them) and how it's
## made. Shared by the sprite shaders and the live 3D rig (RigModel).
const LOOK_UNIFORMS := """
uniform vec4 ink;
uniform vec4 deep;
uniform vec4 shade;
uniform vec4 mid;
uniform vec4 lit;
uniform vec4 hi;
uniform float metallic = 0.0;
uniform float roughness = 0.7;
uniform float emissive = 0.0;
uniform bool ink_style = false;  // the "art_style" setting: plum ink + halftone in the shadow band
"""
## One surface point in the look: `light` 0..1 diffuse, `sheen` = half.n, `up` =
## normal.y (world), `far` a limb behind the body (a shade darker, no shine).
const LOOK_SHADE := """
vec3 look_shade(float light, float sheen, float up, bool far, bool glint) {
	// a metal mirrors a bright sky above its horizon and the dark ground below, with harder contrast
	float env = up > 0.05 ? 0.72 + 0.28 * up : 0.12 + 0.3 * (1.0 + up);
	light = mix(light, mix(light, env, 0.55) * 1.3 - 0.16, metallic);
	int band = int(light > 0.36) + int(light > 0.58) + int(light > 0.82);
	float ex = mix(80.0, 6.0, roughness);
	if (metallic > 0.5 && pow(sheen, ex * 0.3) > 0.55) band = max(band, 3);   // a metal's broad sheen
	if (pow(sheen, ex) > 0.55 || (glint && band > 0)) band = 4;
	if (far) band = clamp(band - 1, 0, 2);
	if (!ink_style) band = min(band, 3);  // pixel: a classic sprite's few tones, no shine on top
	vec3 c = band == 0 ? deep.rgb : band == 1 ? shade.rgb : band == 2 ? mid.rgb : band == 3 ? lit.rgb
		: mix(hi.rgb, lit.rgb, smoothstep(0.6, 1.0, roughness));
	return c + mid.rgb * emissive;
}

// a metal glints: a bright stripe sweeps over it every few seconds
bool look_glint(vec2 frag, float time) {
	return metallic > 0.5 && fract(time * 0.25 - (frag.x + frag.y) / 960.0) < 0.009;
}
"""
## A costume (Costumes): per body part a colour, a second colour, and (pattern,
## metal, glow, scale), read with the parts sheet (make_figures.py: R = part * 20,
## G = along the part, B = how much it faces the front). A colour with alpha 0 is
## the look itself. Each costume colour is shaded with the same ramp the look's
## palette uses (SpriteLibrary._paint).
const COSTUME_GLSL := """
uniform bool costume_on = false;
uniform sampler2D costume_sheet : filter_nearest, repeat_disable;
uniform vec4 cz_col[12];
uniform vec4 cz_alt[12];
uniform vec4 cz_pat[12];

vec3 cz_hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 cz_rgb(float h, float s, float v) {
	vec3 p = abs(fract(vec3(h) + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return clamp(v, 0.0, 1.0) * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), clamp(s, 0.0, 1.0));
}
float cz_toward(float h, float target, float amount) {
	return fract(h + (fract(target - h + 0.5) - 0.5) * amount);
}
// _paint()'s ramp: k 1 deep, 2 shade, 3 mid (the colour), 4 lit, 5 hi
vec3 cz_paint(vec3 c, int k) {
	vec3 hsv = cz_hsv(c);
	float h = hsv.x, s = hsv.y, v = hsv.z;
	bool grey = s < 0.15;
	if (grey && v > 0.9) v = 0.86;
	float hs = grey ? 0.68 : h;
	if (k <= 1) return cz_rgb(cz_toward(hs, 0.72, 0.13), grey ? 0.14 : s * 1.1, v * 0.46);
	if (k == 2) return cz_rgb(cz_toward(hs, 0.72, 0.07), grey ? 0.09 : s * 1.05, v * 0.70);
	if (k == 3) return cz_rgb(h, s, v);
	if (k == 4) return cz_rgb(cz_toward(h, 0.15, 0.08), s * 0.82, v * 1.15 + 0.06);
	return cz_rgb(cz_toward(h, 0.15, 0.14), s * 0.45, v * 1.25 + 0.2);
}
// true where a pattern puts the second colour (t: along the part, f: facing front)
bool cz_second(int id, float t, float f, float k) {
	if (id == 1) return fract(t * (k > 0.0 ? k : 4.0)) < 0.5;
	if (id == 2) return t > 1.0 - (k > 0.0 ? k : 0.35);
	if (id == 3) return t < (k > 0.0 ? k : 0.35);
	if (id == 4) return f > 1.0 - (k > 0.0 ? k : 0.3);
	if (id == 5) { float n = k > 0.0 ? k : 5.0; return length(fract(vec2(t * n, f * n * 0.6)) - 0.5) < 0.27; }
	if (id == 6) { float n = k > 0.0 ? k : 4.0; return mod(floor(t * n) + floor(f * n * 0.7), 2.0) > 0.5; }
	if (id == 7) return abs(t - 0.5) < (k > 0.0 ? k : 0.25) * 0.5;
	if (id == 8) { float n = k > 0.0 ? k : 3.0; return fract(t * n + abs(fract(f * 3.0) - 0.5)) < 0.5; }
	if (id == 10) return f < (k > 0.0 ? k : 0.3);
	return false;
}
// A point on a body part: the costume's colour there (alpha 0: the look shows),
// and that part's (pattern, metal, glow, scale) in `info`.
vec4 cz_colour(inout int part, float along, float facing, out vec4 info) {
	if (part == 3 && along > 0.8 && cz_col[2].a > 0.5) part = 2;  // the neck hides in the figure: the collar stands in
	info = cz_pat[part];
	int id = int(info.x + 0.5);
	vec4 c = cz_col[part];
	if (id == 9) {
		c = vec4(mix(c.rgb, cz_alt[part].rgb, along), c.a);   // a fade along the part
	} else if (cz_second(id, along, facing, info.w)) {
		c = cz_alt[part];
	}
	return c;
}
// That point shaded in the sprites' bands: rgb, a = 1; a = 0 where the look shows
// instead. `along` and `facing` as in the parts sheet; the rest as look_shade.
vec4 cz_shade(int part, float along, float facing, float light, float sheen, float up, bool far_limb, bool glint) {
	vec4 info;
	vec4 c = cz_colour(part, along, facing, info);
	int id = int(info.x + 0.5);
	if (c.a < 0.5) return vec4(0.0);
	if (info.y > 0.5) {
		float env = up > 0.05 ? 0.72 + 0.28 * up : 0.12 + 0.3 * (1.0 + up);
		light = mix(light, env, 0.55) * 1.3 - 0.16;
	}
	int band = int(light > 0.36) + int(light > 0.58) + int(light > 0.82);
	if (info.y > 0.5 && pow(sheen, 6.0) > 0.55) band = max(band, 3);
	if (pow(sheen, info.y > 0.5 ? 22.0 : 34.0) > 0.55 || (glint && info.y > 0.5 && band > 0)) band = 4;
	if (far_limb) band = clamp(band - 1, 0, 2);
	vec3 col = cz_paint(c.rgb, band + 1);
	if (info.z > 0.5 && c != cz_col[part]) col = c.rgb * 1.6 + 0.15;   // a glowing pattern
	else if (info.z > 0.5 && id == 0) col = c.rgb * 1.4 + 0.1;
	return vec4(col, 1.0);
}
// A body texel of a sprite sheet in the costume, from the parts sheet.
vec4 cz_texel(vec2 uv, vec4 m, bool glint) {
	vec4 p = texture(costume_sheet, uv);
	int part = int(p.r * 255.0 / 20.0 + 0.5);
	if (p.a < 0.5 || part < 1 || part > 11) return vec4(0.0);
	return cz_shade(part, p.g, p.b, m.r, 1.0 - (1.0 - m.g) / 8.0, m.b * 2.0 - 1.0, m.a < 0.9, glint);
}
"""
## The sprite sheets: R = diffuse light, G = sheen (1 - (1 - half.n) * 8),
## B = 0.5 + 0.5 * normal.y, A = class (rim, ink, far limb, body).
const LOOK_GLSL := LOOK_UNIFORMS + LOOK_SHADE + COSTUME_GLSL + """
uniform sampler2D look_sheet : filter_nearest, repeat_disable;

vec4 look_texel(vec2 uv, bool glint) {
	vec4 m = texture(look_sheet, uv);
	if (!ink_style && m.a >= 0.75) {  // pixel: the body chunkier, the sheet read at half its resolution - but the
		// outline and the silhouette at full, so its lines are as wide as the other styles' and never break up
		vec2 sz = vec2(textureSize(look_sheet, 0));
		vec2 q = (floor(uv * sz * 0.5) + 0.5) / (sz * 0.5);
		vec4 mq = texture(look_sheet, q);
		if (mq.a >= 0.75) { m = mq; uv = q; }
	}
	if (m.a < 0.17) return vec4(0.0);
	// every figure is outlined in the same rings in every style (both read the ink sheets: make_figures.py C_EDGE,
	// C_RIM, C_OUTER): ink / white / ink in the ink style; pixel, as the 3D figures in it, ink / white
	if (abs(m.a - 0.235) < 0.03) return ink_style ? vec4(ink.rgb, 1.0) : vec4(0.0);  // the outer ink ring
	if (m.a < 0.5) return ink_style ? vec4(0.98, 0.96, 0.92, 1.0) : vec4(1.0);  // the white rim
	if (m.a < 0.75) return vec4(ink.rgb, 1.0);    // outlines
	if (costume_on) {
		vec4 cz = cz_texel(uv, m, glint);
		if (cz.a > 0.5) return cz;
	}
	vec3 c = look_shade(m.r, 1.0 - (1.0 - m.g) / 8.0, m.b * 2.0 - 1.0, m.a < 0.9, glint);
	if (ink_style) {
		// hand-drawn: pen hatching in the shadows (crossed in the deepest), locked to the sheet, and a faint
		// paper grain so no colour is perfectly flat
		vec2 t = uv * vec2(textureSize(look_sheet, 0));
		bool in_shade = distance(c, shade.rgb + mid.rgb * emissive) < 0.002;
		bool in_deep = distance(c, deep.rgb + mid.rgb * emissive) < 0.002;
		if ((in_shade || in_deep) && fract((t.x + t.y) / 5.0) < 0.26) c = mix(c, deep.rgb, in_deep ? 0.0 : 1.0);
		if (in_deep && fract((t.x - t.y) / 5.0) < 0.22) c = mix(c, ink.rgb, 0.55);
		float grain = fract(sin(dot(floor(t), vec2(12.9898, 78.233))) * 43758.5453);
		c *= 0.965 + 0.06 * grain;
	}
	return vec4(c, 1.0);
}

// Drawn smaller than the sheet (levels at 1080p, zoomed out): average the
// texels under the pixel instead of dropping three of every four.
vec4 look_color(vec2 uv, vec2 duv, vec2 frag, float time) {
	bool glint = look_glint(frag, time);
	vec2 texels = duv * vec2(textureSize(look_sheet, 0));
	if (max(texels.x, texels.y) < 1.4) return look_texel(uv, glint);
	vec2 o = duv * 0.25;
	vec4 a = look_texel(uv + vec2(-o.x, -o.y), glint);
	vec4 b = look_texel(uv + vec2(o.x, -o.y), glint);
	vec4 c = look_texel(uv + vec2(-o.x, o.y), glint);
	vec4 d = look_texel(uv + vec2(o.x, o.y), glint);
	float alpha = a.a + b.a + c.a + d.a;
	if (alpha <= 0.0) return vec4(0.0);
	return vec4((a.rgb * a.a + b.rgb * b.a + c.rgb * c.a + d.rgb * d.a) / alpha, alpha * 0.25);
}
"""
const LOOK_2D := "shader_type canvas_item;\n" + LOOK_GLSL + """
varying vec4 tint;
void vertex() {
	tint = COLOR;  // modulate
}
void fragment() {
	COLOR = look_color(UV, fwidth(UV), FRAGCOORD.xy, TIME) * tint;
}
"""
## The map billboards: SpriteBase3D's own material is replaced, so this stands
## the sprite up toward the camera itself (BILLBOARD_FIXED_Y, keeping its scale).
const LOOK_3D := "shader_type spatial;\nrender_mode unshaded, cull_disabled;\n" + LOOK_GLSL + """
varying vec4 tint;
void vertex() {
	vec3 up = normalize(MODEL_MATRIX[1].xyz);  // (its own up: a player on a steep face stands out from it)
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(up, MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(up, 0.0), vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, up)), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	tint = COLOR;
}
void fragment() {
	vec4 c = look_color(UV, fwidth(UV), FRAGCOORD.xy, TIME);
	ALBEDO = c.rgb;
	ALPHA = c.a * tint.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
"""

static var _frames: SpriteFrames
static var _map_frames: SpriteFrames
static var _shader_2d: Shader
static var _shader_3d: Shader
static var _materials: Dictionary = {}     # look index -> ShaderMaterial (canvas items)
static var _materials_3d: Dictionary = {}  # look index -> ShaderMaterial (map billboards)


static func clear_cache() -> void:
	_frames = null
	_map_frames = null
	_map_frames_light = null
	_materials.clear()
	_materials_3d.clear()
	_materials_3d_level.clear()
	_portraits.clear()
	_portrait_src = null


## Puts a player's frames and look on a level sprite (drawn at the game's scale).
static func dress(sprite: AnimatedSprite2D, color: int, costume := "") -> void:
	var anim := sprite.animation
	var fr := sprite.frame
	sprite.sprite_frames = frames()
	sprite.material = material_for(color, costume)
	sprite.scale = Vector2.ONE / sheet_scale()
	if sprite.sprite_frames.has_animation(anim):
		sprite.play(anim)
		sprite.frame = fr


## Texels per game pixel in the level sheet.
static func sheet_scale() -> float:
	return float(Art.atlas().get("chars2d", {}).get("scale", 1))


## The level frames (side view), shared by every player.
static func frames() -> SpriteFrames:
	if _frames == null:
		_frames = _build(Art.atlas().get("chars2d", {}), false)
	return _frames


## The world-map frames: "<anim>_<dir>" for each of the 16 directions.
static func map_frames() -> SpriteFrames:
	if _map_frames == null:
		_map_frames = _build(Art.atlas().get("mapchars", {}), true)
	return _map_frames


## The world-map frames' animations with nothing drawn in them: a map player shown as its 3D figure (RigModel)
## still times its animation on the sprite, and the real sheet (4032 px square, 62 MB of video memory) needn't load.
static func map_frames_light() -> SpriteFrames:
	if _map_frames_light == null:
		var info: Dictionary = Art.atlas().get("mapchars", {})
		var sf := SpriteFrames.new()
		sf.remove_animation(&"default")
		var blank := PlaceholderTexture2D.new()
		blank.size = Vector2(int(info.get("w", FRAME)), int(info.get("h", FRAME))) * float(info.get("scale", 1))
		for dir: String in info.get("dirs", [""]):
			for anim_name: String in info.get("anims", {}):
				var a: Array = info.anims[anim_name]
				var name := "%s_%s" % [anim_name, dir]
				sf.add_animation(name)
				sf.set_animation_speed(name, float(a[2]))
				sf.set_animation_loop(name, bool(a[3]))
				for i in int(a[1]):
					sf.add_frame(name, blank)
		_map_frames_light = sf
	return _map_frames_light


static var _map_frames_light: SpriteFrames


## One frame of a level animation, cropped to `rect` (game pixels in the 128 px
## frame); `into` reuses an AtlasTexture (animating a picture every frame).
static func crop(anim: String, frame: int, rect := Rect2(0, 0, FRAME, FRAME), into: AtlasTexture = null) -> AtlasTexture:
	var info: Dictionary = Art.atlas().get("chars2d", {})
	var at := into if into != null else AtlasTexture.new()
	if at.atlas == null:
		at.atlas = _sheet(info)
	var a: Array = info.get("anims", {}).get(anim, [0, 1])
	var k := int(a[0]) + clampi(frame, 0, int(a[1]) - 1)
	var s := float(info.get("scale", 1))
	var cols := int(info.get("cols", 1))
	var w := int(info.get("w", FRAME)) * s
	var h := int(info.get("h", FRAME)) * s
	at.region = Rect2(Vector2((k % cols) * w, (k / cols) * h) + rect.position * s, rect.size * s)
	return at


static func _sheet(info: Dictionary) -> Texture2D:
	# (both styles read the ink sheet: its outline rings, the same width in every style - look_texel colours them)
	var path := str(info.get("sheet_ink" if info.has("sheet_ink") else "sheet", ""))
	return load(path) if path != "" else null


static func _build(info: Dictionary, directional: bool) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	var tex := _sheet(info)
	if tex == null:
		push_warning("SpriteLibrary: no generated characters; run tools/make_art.py")
		return sf
	var s := float(info.get("scale", 1))
	var w := int(info.get("w", FRAME)) * s
	var h := int(info.get("h", FRAME)) * s
	var cols: int = info.get("cols", 1 << 20)
	var wrap := int(info.get("wrap", 1))  # the map: each direction's frames wrap onto this many rows (phones' 4096 texture limit)
	var rows: Array = info.get("dirs", [""]) if directional else [""]
	for r in rows.size():
		for anim_name: String in info.anims:
			var a: Array = info.anims[anim_name]
			var name := "%s_%s" % [anim_name, rows[r]] if directional else anim_name
			sf.add_animation(name)
			sf.set_animation_speed(name, float(a[2]))
			sf.set_animation_loop(name, bool(a[3]))
			for i in int(a[1]):
				var at := AtlasTexture.new()
				at.atlas = tex
				var k := int(a[0]) + i
				# the level sheet wraps its frames into rows; the map has one row per direction
				at.region = Rect2((k % cols) * w, (r * wrap + k / cols) * h, w, h) if directional else Rect2((k % cols) * w, (k / cols) * h, w, h)
				sf.add_frame(name, at)
	return sf


## The look shader for canvas items (level sprites, portraits, previews) in look `color`.
static func material_for(color: int, costume := "") -> ShaderMaterial:
	var key: Variant = _key(color, costume)
	if not _materials.has(key):
		if _shader_2d == null:
			_shader_2d = Shader.new()
			_shader_2d.code = LOOK_2D
		_materials[key] = _material(_shader_2d, Art.atlas().get("chars2d", {}), color, costume)
	return _materials[key]


## The same for a world-map billboard (AnimatedSprite3D.material_override).
static func material_3d(color: int, costume := "") -> ShaderMaterial:
	var key: Variant = _key(color, costume)
	if not _materials_3d.has(key):
		if _shader_3d == null:
			_shader_3d = Shader.new()
			_shader_3d.code = LOOK_3D
		_materials_3d[key] = _material(_shader_3d, Art.atlas().get("mapchars", {}), color, costume)
	return _materials_3d[key]


## The same for the level sheet's frames stood up on an island (a dance: MapPlayer._show_dance).
static func material_3d_level(color: int, costume := "") -> ShaderMaterial:
	material_3d(color, costume)  # (makes the shader)
	var key: Variant = _key(color, costume)
	if not _materials_3d_level.has(key):
		_materials_3d_level[key] = _material(_shader_3d, Art.atlas().get("chars2d", {}), color, costume)
	return _materials_3d_level[key]


static var _materials_3d_level: Dictionary = {}
const FEET_ROW := 112.0  # game pixels down a level frame to the feet (tools/make_figures.py FOY)


## A material cache key: the look index alone, or "look|costume".
static func _key(color: int, costume: String) -> Variant:
	return color if costume == "" else "%d|%s" % [color, costume]


static func _material(shader: Shader, info: Dictionary, color: int, costume := "") -> ShaderMaterial:
	if not Session.look_changed.is_connected(_on_look_changed):
		Session.look_changed.connect(_on_look_changed)
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter(&"look_sheet", _sheet(info))
	m.set_shader_parameter(&"ink_style", _ink())
	apply_look(m, Session.look(color))
	apply_costume(m, costume, info)
	return m


## Puts costume `id` ("" none) on a look material; `info`: the sheet it draws
## (chars2d or mapchars), whose parts sheet the costume reads.
static func apply_costume(m: ShaderMaterial, id: String, info: Dictionary = {}, shaped := false) -> void:
	var on := id != "" and Costumes.index_of(id) >= 0
	m.set_shader_parameter(&"costume_on", on)
	if not on:
		return
	if info.is_empty():
		info = Art.atlas().get("chars2d", {})
	var path := str(info.get("parts", ""))
	m.set_shader_parameter(&"costume_sheet", load(path) if path != "" else null)
	var u := Costumes.uniforms(id, shaped)
	m.set_shader_parameter(&"cz_col", u[0])
	m.set_shader_parameter(&"cz_alt", u[1])
	m.set_shader_parameter(&"cz_pat", u[2])


## A canvas-item material of its own for `look` (the look editor's previews).
## (Not material_for(...).duplicate(): duplicating one of these wipes the
## original's parameters.)
static func look_material(look: Dictionary) -> ShaderMaterial:
	material_for(0)  # (makes the shader)
	var m := ShaderMaterial.new()
	m.shader = _shader_2d
	m.set_shader_parameter(&"look_sheet", _sheet(Art.atlas().get("chars2d", {})))
	m.set_shader_parameter(&"ink_style", _ink())
	apply_look(m, look)
	return m


## Sets a look shader material's colours (also used by the look editor's preview).
static func apply_look(m: ShaderMaterial, look: Dictionary) -> void:
	var pal := palette(look)
	for i in pal.size():
		m.set_shader_parameter(SHADES[i], pal[i])
	m.set_shader_parameter(&"metallic", float(look.get("metallic", 0.0)))
	m.set_shader_parameter(&"roughness", float(look.get("roughness", Session.PAINT_ROUGHNESS)))
	m.set_shader_parameter(&"emissive", float(look.get("emissive", 0.0)))


const SHADES: Array[StringName] = [&"ink", &"deep", &"shade", &"mid", &"lit", &"hi"]
const WHITE_LINE := Color(0.98, 0.96, 0.92)


## The outline colours from the body out (the 3D rig's hulls use them too): ink then white;
## the ink style adds a third, ink again, outside the white, the same for every look.
static func outline_colors(look: Dictionary) -> Array[Color]:
	var ink := palette(look)[0]
	if _ink():
		return [ink, WHITE_LINE, ink]
	return [ink, Color.WHITE]


static func _on_look_changed(index: int) -> void:
	for cache: Dictionary in [_materials, _materials_3d, _materials_3d_level]:
		for key: Variant in cache:
			if (key is int and key == index) or (key is String and str(key).begins_with("%d|" % index)):
				apply_look(cache[key], Session.look(index))
	for k in [true, false]:
		_portraits.erase("%d|%s" % [index, k])
	IconStudio.forget_look(index)


## The head and shoulders of a player in their look, as an ordinary texture
## (HUD cards and flashes show it like any other icon, with no material).
## The players' sprites in the players' style (Styles), or (a portrait for the HUD) the one asked for.
static var _force_ink := -1


static func _ink() -> bool:
	return Styles.ink("players") if _force_ink < 0 else _force_ink == 1


static func portrait(color: int, ink_style := true) -> Texture2D:
	var key := "%d|%s" % [color, ink_style]  # (each art style its own)
	if _portraits.has(key):
		return _portraits[key]
	_force_ink = int(ink_style)
	var t := _portrait(color, ink_style, key)
	_force_ink = -1
	return t


static func _portrait(color: int, ink_style: bool, key: String) -> Texture2D:
	if _portrait_style != ink_style:
		_portrait_src = null  # (the other style's sheet)
		_portrait_style = ink_style
	if _portrait_src == null:
		var at := crop("idle", 0, PORTRAIT)
		var img: Image = at.atlas.get_image() if at.atlas != null else null
		if img == null or img.is_empty():  # (no renderer to read it back from: headless)
			var info2d: Dictionary = Art.atlas().get("chars2d", {})
			img = Image.load_from_file(str(info2d.get("sheet_ink", info2d.get("sheet", ""))))
		if img == null or img.is_empty():
			return null
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		_portrait_src = img.get_region(Rect2i(at.region))
	var look := Session.look(color)
	var pal := palette(look)
	var img := Image.create(_portrait_src.get_width(), _portrait_src.get_height(), false, Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			img.set_pixel(x, y, _texel(_portrait_src.get_pixel(x, y), pal, look))
	_portraits[key] = ImageTexture.create_from_image(img)
	return _portraits[key]


const PORTRAIT := Rect2(48, 50, 34, 34)  # game pixels of the idle frame
static var _portrait_src: Image
static var _portraits: Dictionary = {}  # "look|ink" -> Texture2D
static var _portrait_style := false


## LOOK_GLSL's look_texel() on the CPU (no glint), for portrait().
static func _texel(m: Color, pal: Array[Color], look: Dictionary) -> Color:
	if m.a < 0.17:
		return Color(0, 0, 0, 0)
	if absf(m.a - 0.235) < 0.03:
		return pal[0] if _ink() else Color(0, 0, 0, 0)
	if m.a < 0.5:
		return WHITE_LINE if _ink() else Color.WHITE
	if m.a < 0.75:
		return pal[0]
	var metallic := float(look.metallic)
	var roughness := float(look.roughness)
	var light := m.r
	var sheen := 1.0 - (1.0 - m.g) / 8.0
	var up := m.b * 2.0 - 1.0
	var env := 0.72 + 0.28 * up if up > 0.05 else 0.12 + 0.3 * (1.0 + up)
	light = lerpf(light, lerpf(light, env, 0.55) * 1.3 - 0.16, metallic)
	var band := int(light > 0.36) + int(light > 0.58) + int(light > 0.82)
	var ex := lerpf(80.0, 6.0, roughness)
	if metallic > 0.5 and pow(sheen, ex * 0.3) > 0.55:
		band = maxi(band, 3)
	if pow(sheen, ex) > 0.55:
		band = 4
	if m.a < 0.9:
		band = clampi(band - 1, 0, 2)
	var c := pal[band + 1] if band < 4 else pal[5].lerp(pal[4], smoothstep(0.6, 1.0, roughness))
	return (c + pal[3] * float(look.emissive) * 0.5).clamp()


## A look's six shades (sRGB): ink, deep shadow, shadow, base, light, highlight.
## Paint leans its shadows toward violet and its lights
## toward warm yellow; a metal keeps its hue, with very dark shadows and
## near-white highlights.
static func palette(look: Dictionary) -> Array[Color]:
	var c: Color = look.get("color", Color.WHITE)
	var paint := _paint(c)
	var metal := _metal(c)
	var k := clampf(float(look.get("metallic", 0.0)), 0.0, 1.0)
	var out: Array[Color] = []
	for i in paint.size():
		var shade := paint[i].lerp(metal[i], k)
		shade.a = 1.0
		out.append(shade)
	if _ink():
		out[0] = Color("#1f1420")  # the ink style's plum ink, the same for every look
	return out


static func _paint(c: Color) -> Array[Color]:
	var h := c.h
	var s := c.s
	var v := c.v
	var grey := s < 0.15
	if grey and v > 0.9:
		v = 0.86  # leave the white character room for highlights
	var hs := 0.68 if grey else h
	return [
		_hsv(_toward(hs, 0.72, 0.2), 0.25 if grey else s * 0.9 + 0.2, maxf(0.06, v * 0.14)),
		_hsv(_toward(hs, 0.72, 0.13), 0.14 if grey else s * 1.1, v * 0.46),
		_hsv(_toward(hs, 0.72, 0.07), 0.09 if grey else s * 1.05, v * 0.70),
		_hsv(h, s, v),
		_hsv(_toward(h, 0.15, 0.08), s * 0.82, v * 1.15 + 0.06),
		_hsv(_toward(h, 0.15, 0.14), s * 0.45, v * 1.25 + 0.2),
	]


static func _metal(c: Color) -> Array[Color]:
	return [c * 0.2, c * 0.45, c * 0.74, c, (c * 1.2).clamp().lerp(Color.WHITE, 0.28),
		(c * 1.3).clamp().lerp(Color.WHITE, 0.65)]


static func _hsv(h: float, s: float, v: float) -> Color:
	return Color.from_hsv(h, clampf(s, 0.0, 1.0), clampf(v, 0.0, 1.0))


static func _toward(h: float, target: float, amount: float) -> float:
	return fposmod(h + (fposmod(target - h + 0.5, 1.0) - 0.5) * amount, 1.0)
