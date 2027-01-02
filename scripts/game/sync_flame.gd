class_name SyncFlame extends RefCounted

## The fire round a stack moving in step (StackSync): each player on it wears a flame in the stack's colours, small
## when the sync starts and tall and white-hot when it's full. One quad behind each figure, all of it made in the
## shader (rising noise in a flame's shape), in levels and on the islands. Presentation only.

const FIRE := """
// Smooth noise about 0. Its random numbers are whole-number sums: the same for a corner from every square that shares it, on
// every graphics card (fract(sin()) wasn't: the squares showed).
vec2 sf_grad(ivec2 i) {
	uint q = (uint(i.x) * 1597334677u) ^ (uint(i.y) * 3812015801u);
	q *= 1597334677u;
	q ^= q >> 15u;
	q *= 2246822519u;
	q ^= q >> 13u;
	return vec2(float(q & 65535u), float(q >> 16u)) / 32767.5 - 1.0;
}
float sf_noise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 w = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(dot(sf_grad(i), f), dot(sf_grad(i + ivec2(1, 0)), f - vec2(1.0, 0.0)), w.x),
		mix(dot(sf_grad(i + ivec2(0, 1)), f - vec2(0.0, 1.0)), dot(sf_grad(i + ivec2(1, 1)), f - vec2(1.0, 1.0)), w.x), w.y);
}
// u: x -1..1 across, y 0 at the feet to 1 at the top. Premultiplied, and a little of it added on top: it glows.
vec4 sf_fire(vec2 u, float t, float pw, float sd, vec3 tint) {
	float up = u.y / mix(0.6, 1.0, pw);
	float warp = sf_noise(vec2(u.x * 1.5 + sd, u.y * 1.7 - t * 1.3));  // (the whole flame swaying, and its tongues curling)
	float n = sf_noise(vec2(u.x * 2.4 + sd + warp * 0.8, u.y * 2.6 - t * 2.3)) * 0.75
		+ sf_noise(vec2(u.x * 5.0 - sd + warp, u.y * 4.6 - t * 3.9)) * 0.38
		+ sf_noise(vec2(u.x * 10.0 + sd, u.y * 8.5 - t * 6.3)) * 0.14;
	float wide = mix(0.74, 0.07, smoothstep(0.2, 1.02, up)) * mix(0.8, 1.0, pw) * smoothstep(-0.3, 0.2, u.y);
	float x = u.x + warp * 0.5 * up;
	float d = 1.0 - (sqrt(x * x + 0.012) - 0.06) / max(wide, 0.01) + n * (0.7 + 1.5 * up);
	float top = 1.0 - smoothstep(0.6, 1.0, up + n * 0.35);
	float body = smoothstep(0.0, 0.5, d) * top * smoothstep(0.0, 0.12, u.y - 0.14 * u.x * u.x / max(wide * wide, 0.0001));  // (a round foot)
	float core = smoothstep(0.45, 1.3, d) * top;
	float halo = smoothstep(-0.9, 0.4, d) * top * 0.22 * smoothstep(0.0, 0.12, u.y);  // (a soft glow round it)
	vec3 deep = mix(tint * tint, tint, 0.35);  // (its edges a deeper, stronger colour: it stands out over bright grass and sky)
	vec3 c = mix(mix(deep, tint, smoothstep(0.05, 0.5, d)), mix(tint, vec3(1.0), 0.8), core * (0.45 + 0.5 * pw));
	float a = max(body * mix(0.7, 0.96, pw), halo * pw) * smoothstep(1.0, 0.7, abs(u.x));
	return vec4(c * a * mix(1.0, 1.1, pw), a * 0.92);
}
"""
const CODE_2D := "shader_type canvas_item;\nrender_mode unshaded, blend_premul_alpha;\nuniform vec4 col = vec4(1.0);\nuniform float power = 0.0;\nuniform float seed = 0.0;\n" + FIRE + """
void fragment() {
	COLOR = sf_fire(vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y), TIME, power, seed, col.rgb) * col.a;
}
"""
const CODE_3D := "shader_type spatial;\nrender_mode unshaded, cull_disabled, blend_premul_alpha, skip_vertex_transform, shadows_disabled, fog_disabled, depth_draw_never;\nuniform vec4 col = vec4(1.0);\nuniform float power = 0.0;\nuniform float seed = 0.0;\nuniform vec3 lean = vec3(0.0, 1.0, 0.0);\nuniform vec2 span = vec2(1.0);\n" + FIRE + """
void vertex() {
	// stood up along the figure's own lean, turned to whichever camera draws it, and just behind the figure
	vec4 at = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(lean, 0.0)).xyz;
	vec2 across = length(up.xy) > 0.15 ? normalize(vec2(up.y, -up.x)) : vec2(1.0, 0.0);
	up.xy = length(up.xy) > 0.15 ? up.xy : vec2(0.0, 0.15);
	at.xy += across * (UV.x - 0.5) * span.x;
	at.xyz += up * (1.0 - UV.y) * span.y;
	at.xyz += normalize(at.xyz) * 0.3;
	VERTEX = at.xyz;
}
void fragment() {
	vec4 f = sf_fire(vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y), TIME, power, seed, col.rgb) * col.a;
	ALBEDO = f.rgb;
	ALPHA = f.a;
}
"""
const SIZE_2D := Vector2(92, 104)     # at full sync, game pixels
const SIZE_3D := Vector2(2.0, 2.3)    # world units
static var _s2: Shader
static var _s3: Shader
static var _white: Texture2D


## A level's: a sprite to hang behind the player's own (TeamGlow drives it).
static func make_2d(slot: int) -> Sprite2D:
	if _s2 == null:
		_s2 = Shader.new()
		_s2.code = CODE_2D
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		_white = ImageTexture.create_from_image(img)
	var s := Sprite2D.new()
	s.name = "SyncFlame"
	s.texture = _white
	s.z_index = -1  # (behind everyone: a rider's fire doesn't cover the friend under it)
	var m := ShaderMaterial.new()
	m.shader = _s2
	m.set_shader_parameter(&"seed", slot * 3.7)
	s.material = m
	return s


## An island's or arena's.
static func make_3d(slot: int) -> MeshInstance3D:
	if _s3 == null:
		_s3 = Shader.new()
		_s3.code = CODE_3D
	var mi := MeshInstance3D.new()
	mi.name = "SyncFlame"
	mi.mesh = QuadMesh.new()
	mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 5, 4))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	var m := ShaderMaterial.new()
	m.shader = _s3
	m.render_priority = 1  # (after the sea, which would be drawn over it)
	m.set_shader_parameter(&"seed", slot * 3.7)
	mi.material_override = m
	return mi


## How big a flame is at `power` (0..1), of its full size.
static func grown(power: float) -> float:
	return lerpf(0.72, 1.0, power)
