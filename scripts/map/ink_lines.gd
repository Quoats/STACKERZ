class_name InkLines extends RefCounted

## The islands' (and 3D levels') ink, so the 3D scenery reads with the boldness of the 2D ink sheets
## (tools/inkstyle.py: a thick plum-black #1f1420 silhouette, heavier along the bottom, thinner lines inside).
## Two cheap pieces, presentation only:
##   hull() ....... an inverted-hull ink line for the plain props that never had one - trees, bushes, rocks, the
##                  little primitive props, coins, the world trees' bark. One shared material as their next_pass:
##                  the back faces again, grown a few screen pixels (wider near, never fatter than a few pixels far
##                  off, so a far wood never turns into black blobs), a third heavier on the bottom, pushed back so
##                  it only shows round the silhouette. Skipped by the sun's shadow pass (an orthographic view).
##                  see_hull() is the same for the browser's merged props, thinned with them where they'd hide a
##                  player (MapBuilder.see_through).
##   edge_pass() .. a full-screen ink pass on desktop (Forward+ only: it reads the depth and normal buffers, which
##                  the browser's Compatibility renderer hasn't got): a line inside every silhouette (a jump in depth)
##                  and a thinner, fainter one along hard creases (cliff edges, steps, house corners), widest near
##                  and fading out with distance. Drawn before every other see-through thing, so water, sprites and
##                  particles sit over it. Off with Lighting off or Performance mode.

const INK := Color("#1f1420")  # (tools/inkstyle.py INK: plum-black, never pure black)
## The hull: [world width, least px, most px, push]: a line about 4.5 cm thick in the world, never under 1.3 px or
## over 3.6 px on screen (a little more on the bottom), pushed 6 cm back.
const HULL_LINE := [0.045, 1.3, 3.6, 0.06]
const BOTTOM := 0.4  # (how much heavier the bottom of a silhouette's line is: the ink sheets' bottom_ink)

const HULL_SHADER := """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec4 color : source_color = vec4(0.122, 0.078, 0.125, 1.0);
uniform float world_width = 0.045;
uniform float min_px = 1.3;
uniform float max_px = 3.6;
uniform float push = 0.06;
uniform float bottom = 0.4;
// (the merged props' see-through: MapBuilder.see_through's tube round each line of sight, the same dither)
uniform vec3 eyes[8];  // (whose camera looks at each target)
uniform vec3 targets[8];
uniform int count = 0;
uniform float radius = 1.7;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (PROJECTION_MATRIX[3][3] != 0.0) {  // an orthographic view: the sun's shadow map - no ink there
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec4 vp = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
		vp.z -= push;
		vec4 clip = PROJECTION_MATRIX * vp;
		float px = world_width * PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y * 0.5 / max(clip.w, 0.001);
		px = clamp(px, min_px, max_px) * clamp(VIEWPORT_SIZE.y / 1080.0, 0.75, 2.0);
		vec2 dir = normalize((PROJECTION_MATRIX * vec4(n, 0.0)).xy + vec2(1e-5));
		vec2 down = normalize((PROJECTION_MATRIX * vec4(0.0, -1.0, 0.0, 0.0)).xy + vec2(1e-5));
		px *= 1.0 + bottom * max(dot(dir, down), 0.0);  // heavier along the bottom, as the sheets' ink
		clip.xy += dir * px / VIEWPORT_SIZE * 2.0 * clip.w;
		POSITION = clip;
	}
}
void fragment() {
	if (count > 0) {
		float keep = 1.0;
		for (int i = 0; i < 8; i++) {
			if (i >= count) break;
			vec3 eye = eyes[i];
			if (distance(CAMERA_POSITION_WORLD, eye) > 1.0) continue;
			vec3 seg = targets[i] - eye;
			float len2 = max(dot(seg, seg), 0.0001);
			float t = clamp(dot(world - eye, seg) / len2, 0.0, 1.0);
			if (t > 0.04 && t < 0.97) {
				float d = distance(world, eye + seg * t);
				float r = radius * mix(0.55, 1.0, t);
				keep = min(keep, smoothstep(r * 0.55, r, d));
			}
		}
		ivec2 px = ivec2(FRAGCOORD.xy) % 4;
		int bayer[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
		float limit = (float(bayer[px.y * 4 + px.x]) + 0.5) / 16.0;
		if (keep < 1.0 && keep * 0.8 + 0.1 < limit) {
			discard;
		}
	}
	ALBEDO = color.rgb;
}
"""

const EDGE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec4 ink : source_color = vec4(0.122, 0.078, 0.125, 1.0);
uniform float near_px = 2.0;      // the line's half-width up close (at 1080p)...
uniform float near_at = 14.0;     // ...this near the camera; thinner further off, never under 1 px
uniform float depth_k = 0.035;    // how far nearer than its neighbours (relative) a pixel is to be a silhouette
uniform float crease_from = 0.42; // a normal turning this much (1 - cos) starts a crease line...
uniform float crease_full = 0.75; // ...and this much is a full one
uniform float inner = 0.55;       // creases are the inner lines: thinner and fainter
uniform float fade_from = 55.0;   // lines fade out between these distances (far off the land stays clean)
uniform float fade_to = 150.0;
uniform float strength = 0.9;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);  // (a 1 x 1 quad over the whole view)
}

float lin(vec2 uv, mat4 ip) {
	float d = texture(depth_tex, uv).r;
	vec4 v = ip * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 res = VIEWPORT_SIZE;
	float dc = lin(SCREEN_UV, INV_PROJECTION_MATRIX);
	float fade = 1.0 - smoothstep(fade_from, fade_to, dc);
	if (fade <= 0.0 || dc <= 0.0) discard;
	float s = clamp(res.y / 1080.0, 0.75, 2.0);
	float w = clamp(near_px * near_at / dc, 1.0, near_px) * s;
	vec2 ox = vec2(w / res.x, 0.0);
	vec2 oy = vec2(0.0, w / res.y);
	float l = min(lin(SCREEN_UV - ox, INV_PROJECTION_MATRIX), dc * 4.0);
	float r = min(lin(SCREEN_UV + ox, INV_PROJECTION_MATRIX), dc * 4.0);
	float u = min(lin(SCREEN_UV - oy, INV_PROJECTION_MATRIX), dc * 4.0);
	float d = min(lin(SCREEN_UV + oy, INV_PROJECTION_MATRIX), dc * 4.0);
	// a silhouette: this pixel nearer than the average of its neighbours either way (the second difference - zero on
	// any flat or evenly sloping surface, however steeply it's seen), so the line sits inside the nearer thing
	float lap = max(l + r - 2.0 * dc, u + d - 2.0 * dc) / dc;
	float sil = smoothstep(depth_k, depth_k * 2.0, lap);
	// a crease: the surface's normal turning sharply (only between neighbours on the same surface, near in depth)
	vec3 nc = texture(normal_tex, SCREEN_UV).xyz * 2.0 - 1.0;
	float crease = 0.0;
	vec2 offs[4] = vec2[](-ox, ox, -oy, oy);
	float ds[4] = float[](l, r, u, d);
	for (int i = 0; i < 4; i++) {
		if (abs(ds[i] - dc) < dc * 0.08) {
			vec3 nn = texture(normal_tex, SCREEN_UV + offs[i] * 0.5).xyz * 2.0 - 1.0;
			crease = max(crease, 1.0 - dot(nc, nn));
		}
	}
	float cr = smoothstep(crease_from, crease_full, crease) * inner;
	float a = max(sil, cr) * strength * fade;
	if (a < 0.02) discard;
	ALBEDO = ink.rgb;
	ALPHA = a;
}
"""

static var _hull_shader: Shader
static var _hull: ShaderMaterial
static var _see_hull: ShaderMaterial


static func clear_cache() -> void:
	_hull = null
	_see_hull = null
	_hull_shader = null


## Ink lines round the plain props: on, unless Performance mode (or a phone, whose frame time goes on the scene).
static func props_on() -> bool:
	return not Styles.performance() and not Session.phone_web()


static func _make(row: Array) -> ShaderMaterial:
	if _hull_shader == null:
		_hull_shader = Shader.new()
		_hull_shader.code = HULL_SHADER
	var h := ShaderMaterial.new()
	h.shader = _hull_shader
	h.set_shader_parameter(&"color", INK)
	h.set_shader_parameter(&"world_width", float(row[0]))
	h.set_shader_parameter(&"min_px", float(row[1]))
	h.set_shader_parameter(&"max_px", float(row[2]))
	h.set_shader_parameter(&"push", float(row[3]))
	h.set_shader_parameter(&"bottom", BOTTOM)
	return h


## The shared hull for the plain props (null with props_on() off: no next_pass at all).
static func hull() -> ShaderMaterial:
	if not props_on():
		return null
	if _hull == null:
		_hull = _make(HULL_LINE)
	return _hull


## The merged props' hull, thinned where they are (MapBuilder.see_from feeds it with see_through()).
static func see_hull() -> ShaderMaterial:
	if not props_on():
		return null
	if _see_hull == null:
		_see_hull = _make(HULL_LINE)
	return _see_hull


## Copies the see-through tube onto the merged props' hull (MapBuilder.see_from).
static func see_from(eyes: PackedVector3Array, arr: PackedVector3Array, count: int) -> void:
	if _see_hull == null:
		return
	_see_hull.set_shader_parameter(&"eyes", eyes)
	_see_hull.set_shader_parameter(&"targets", arr)
	_see_hull.set_shader_parameter(&"count", count)


## Whether the full-screen ink pass can run here: desktop's Forward+ renderer, Lighting on, not Performance mode.
static func edges_on() -> bool:
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return false
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return false
	return bool(Session.settings.get("lighting", true)) and not Styles.performance()


## The full-screen ink pass (null where it can't or shouldn't run): add it anywhere in the 3D scene - it covers
## whatever camera draws it (splitscreen views too).
static func edge_pass() -> MeshInstance3D:
	if not edges_on():
		return null
	var sh := Shader.new()
	sh.code = EDGE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = Material.RENDER_PRIORITY_MIN  # (under water, sprites and particles)
	m.set_shader_parameter(&"ink", INK)
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.name = "InkEdges"
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0  # (never culled: it's drawn over the whole view whatever the camera)
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi
