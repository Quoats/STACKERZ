class_name Rainbow

## Everything in the game that fades round the rainbow, on one clock (the shaders' TIME, the same in every 3D and
## 2D shader), so they all change colour together: the ? boxes' light-blue parts (their border, eye and rim), the
## shops' eye roofs, the 1-UP crystal hearts' rims and the HUD's lives heart outline. Presentation only.

const CYCLE := 14.0  # seconds once round the colours
const BASE_HUE := 0.55  # (the ? box's light blue: where the colours stand at the clock's start)

## The shader functions both share: `rainbow_mix(c)` gives `c` (sRGB) with its light blue turned to the colour of
## the moment, and how much it was light blue (0 - 1).
const FUNCS := """
uniform float rainbow_cycle = 14.0;

vec3 rb_hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 rb_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

// How light blue `hsv` is: a sky / cyan hue, coloured enough, bright enough (the navy outlines stay ink).
float rb_blue(vec3 hsv) {
	float hue = smoothstep(0.46, 0.5, hsv.x) * (1.0 - smoothstep(0.6, 0.64, hsv.x));
	return hue * smoothstep(0.2, 0.32, hsv.y) * smoothstep(0.48, 0.58, hsv.z);
}

// The colour of the moment, at full strength (the boxes' blue turned by the clock: every rainbow thing's).
vec3 rainbow_now(float v) {
	return rb_rgb(vec3(fract(0.55 + TIME / rainbow_cycle), 0.62, v));
}

vec4 rainbow_mix(vec3 c) {
	vec3 hsv = rb_hsv(c);
	float w = rb_blue(hsv);
	vec3 now = rb_rgb(vec3(fract(hsv.x + TIME / rainbow_cycle), max(hsv.y, 0.55), hsv.z));
	return vec4(mix(c, now, w), w);
}
"""

const BOX_SHADER := """
shader_type spatial;
render_mode cull_back;

uniform sampler2D tex : filter_linear_mipmap;
uniform float rainbow = 1.0;
""" + FUNCS + """

void fragment() {
	vec3 c = texture(tex, UV).rgb;  // (sRGB as drawn: the hues read as the art's)
	vec4 m = rainbow > 0.5 ? rainbow_mix(c) : vec4(c, 0.0);
	ALBEDO = pow(m.rgb, vec3(2.2));
	ROUGHNESS = 0.7;
	RIM = 0.4;
	RIM_TINT = 0.6;
	EMISSION = pow(m.rgb, vec3(2.2)) * 0.18 * m.a;  // (the colour glows a little)
}
"""

static var _box: Shader


## A ? box's material: `tex` its faces; `on` false for a used box (no colours).
static func box_material(tex: Texture2D, on := true) -> ShaderMaterial:
	if _box == null:
		_box = Shader.new()
		_box.code = BOX_SHADER
	var m := ShaderMaterial.new()
	m.shader = _box
	m.set_shader_parameter(&"tex", tex)
	m.set_shader_parameter(&"rainbow", 1.0 if on else 0.0)
	m.set_shader_parameter(&"rainbow_cycle", CYCLE)
	return m


## ---- 2D: the levels' ? boxes (opened too), item boxes and 1-UP hearts - their cyan turned round the colours on the
## same clock as everything else (the 3D boxes, the HUD heart)

const MIX_2D := """
shader_type canvas_item;
""" + FUNCS + """
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(rainbow_mix(c.rgb).rgb, c.a) * COLOR;
}
"""

static var _mix_2d: ShaderMaterial


## The material for a 2D sprite whose cyan fades round the rainbow (one for all: they change together).
static func mix_2d_material() -> ShaderMaterial:
	if _mix_2d == null:
		var sh := Shader.new()
		sh.code = MIX_2D
		_mix_2d = ShaderMaterial.new()
		_mix_2d.shader = sh
		_mix_2d.set_shader_parameter(&"rainbow_cycle", CYCLE)
	return _mix_2d


## ---- the shop stall's roof: its top the eye crate drawn large (smooth, its cyan turning), its rims solid glow

const ROOF_TOP_SHADER := """
shader_type spatial;
render_mode cull_back;
uniform sampler2D tex : filter_linear_mipmap;
""" + FUNCS + """
void fragment() {
	vec3 c = texture(tex, UV).rgb;  // (sRGB as drawn, as the ? box's)
	vec4 m = rainbow_mix(c);
	ALBEDO = pow(m.rgb, vec3(2.2));
	ROUGHNESS = 0.7;
	EMISSION = pow(m.rgb, vec3(2.2)) * 0.3 * m.a;
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode cull_back;
""" + FUNCS + """
void fragment() {
	vec3 c = pow(rainbow_now(1.0), vec3(2.2));
	ALBEDO = c;
	ROUGHNESS = 0.4;
	EMISSION = c * 0.9;  // (lit from within: the colour of the moment, all over)
}
"""

static var _roof_mats: Array = []


## [top, rims]: the stall roof's two materials (shared by every stall).
static func roof_materials() -> Array:
	if _roof_mats.is_empty():
		var top_sh := Shader.new()
		top_sh.code = ROOF_TOP_SHADER
		var top := ShaderMaterial.new()
		top.shader = top_sh
		top.set_shader_parameter(&"tex", load("res://assets/gen/shop_roof_eye.png"))
		top.set_shader_parameter(&"rainbow_cycle", CYCLE)
		var glow_sh := Shader.new()
		glow_sh.code = GLOW_SHADER
		var glow := ShaderMaterial.new()
		glow.shader = glow_sh
		glow.set_shader_parameter(&"rainbow_cycle", CYCLE)
		_roof_mats = [top, glow]
	return _roof_mats


## A ? box material shown fresh (`used` false) or used.
static func set_box(m: Material, tex: Array, used: bool) -> void:
	var sm := m as ShaderMaterial
	if sm == null:
		return
	sm.set_shader_parameter(&"tex", tex[1] if used else tex[0])
	sm.set_shader_parameter(&"rainbow", 1.0)  # (an opened box keeps its rainbow rim)


## ---- the 1-UP heart: a faceted crystal (a deep translucent ruby, see-through) in a solid rainbow rim, turning
## and bobbing on its own (its shaders: no script to run it)

const SPIN := """
uniform float spin_speed = 1.1;
vec3 rb_spin(vec3 v) {
	float a = TIME * spin_speed;
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x * c + v.z * s, v.y + sin(TIME * 2.2) * 0.06, -v.x * s + v.z * c);
}
vec3 rb_spin_n(vec3 n) {
	float a = TIME * spin_speed;
	return vec3(n.x * cos(a) + n.z * sin(a), n.y, -n.x * sin(a) + n.z * cos(a));
}
"""

const GEM_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(0.92, 0.16, 0.32, 1.0);
""" + SPIN + """
void vertex() {
	VERTEX = rb_spin(VERTEX);
	NORMAL = rb_spin_n(NORMAL);
}
void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = tint.rgb * 0.55;
	ALPHA = mix(0.42, 0.95, edge);  // (clear through its middle, glassy toward its edges: hollow-looking)
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	RIM = 0.6;
	RIM_TINT = 0.2;
	EMISSION = tint.rgb * (0.18 + edge * 0.5);
}
"""

const RIM_SHADER := """
shader_type spatial;
render_mode cull_disabled;
""" + FUNCS + SPIN + """
void vertex() {
	VERTEX = rb_spin(VERTEX);
	NORMAL = rb_spin_n(NORMAL);
}
void fragment() {
	vec3 c = rainbow_now(1.0);
	ALBEDO = pow(c, vec3(2.2));
	ROUGHNESS = 0.35;
	EMISSION = pow(c, vec3(2.2)) * 0.45;
}
"""

const HEART_SIZE := 0.62  # (world units across)
static var _heart_meshes: Array = []   # [gem, rim]
static var _heart_mats: Array = []


## The heart's outline, round from its top dip clockwise (x across, y up; about a unit across).
static func _heart_outline(n := 28) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var t := TAU * float(i) / float(n)
		# (the classic heart curve, scaled to a unit or so)
		var x := 16.0 * pow(sin(t), 3.0)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(Vector2(x, y) / 34.0)
	return out


## The crystal: a faceted gem, its front and back each a fan of flat facets to a raised point (the drawing's lines).
static func _gem_mesh() -> ArrayMesh:
	var pts := _heart_outline()
	var inner := PackedVector2Array()
	for q in pts:
		inner.append(q * 0.55 + Vector2(0, 0.02))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var depth := 0.16
	var mid := 0.24
	for face: float in [1.0, -1.0]:
		var tip := Vector3(0.0, 0.04, mid * face)
		for i in pts.size():
			var j := (i + 1) % pts.size()
			var o0 := Vector3(pts[i].x, pts[i].y, depth * 0.35 * face)
			var o1 := Vector3(pts[j].x, pts[j].y, depth * 0.35 * face)
			var i0 := Vector3(inner[i].x, inner[i].y, depth * face)
			var i1 := Vector3(inner[j].x, inner[j].y, depth * face)
			for tri: Array in [[o0, o1, i1], [o0, i1, i0], [i0, i1, tip]]:
				var a: Vector3 = tri[0]
				var b: Vector3 = tri[1]
				var c: Vector3 = tri[2]
				var nrm := (b - a).cross(c - a).normalized()
				if nrm.dot((a + b + c) / 3.0 - Vector3(0, 0.04, 0)) < 0.0:  # (each facet's face out)
					nrm = -nrm
				st.set_normal(nrm)
				st.add_vertex(a)
				st.set_normal(nrm)
				st.add_vertex(b)
				st.set_normal(nrm)
				st.add_vertex(c)
	return st.commit()


## The rim: a solid band round the heart's edge, square in section.
static func _rim_mesh() -> ArrayMesh:
	var pts := _heart_outline()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var w := 0.07   # (how wide it is, inward and outward)
	var d := 0.09   # (how thick, front to back)
	var ring := []  # per point: [outer, inner]
	for i in n:
		var prev := pts[(i - 1 + n) % n]
		var next := pts[(i + 1) % n]
		var tan := (next - prev).normalized()
		var out_dir := Vector2(tan.y, -tan.x)
		if out_dir.dot(pts[i]) < 0.0:
			out_dir = -out_dir
		ring.append([pts[i] + out_dir * w, pts[i] - out_dir * w * 0.4])
	for i in n:
		var j := (i + 1) % n
		var a_o: Vector2 = ring[i][0]
		var a_i: Vector2 = ring[i][1]
		var b_o: Vector2 = ring[j][0]
		var b_i: Vector2 = ring[j][1]
		var quads := [
			[Vector3(a_o.x, a_o.y, d), Vector3(b_o.x, b_o.y, d), Vector3(b_i.x, b_i.y, d), Vector3(a_i.x, a_i.y, d)],      # front
			[Vector3(a_i.x, a_i.y, -d), Vector3(b_i.x, b_i.y, -d), Vector3(b_o.x, b_o.y, -d), Vector3(a_o.x, a_o.y, -d)],  # back
			[Vector3(a_o.x, a_o.y, -d), Vector3(b_o.x, b_o.y, -d), Vector3(b_o.x, b_o.y, d), Vector3(a_o.x, a_o.y, d)],    # outside
			[Vector3(a_i.x, a_i.y, d), Vector3(b_i.x, b_i.y, d), Vector3(b_i.x, b_i.y, -d), Vector3(a_i.x, a_i.y, -d)],    # inside
		]
		for q: Array in quads:
			var nrm := ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
			var mid := ((q[0] as Vector3) + (q[2] as Vector3)) * 0.5
			if nrm.dot(mid) < 0.0 and absf(nrm.z) < 0.5:  # (the outside face out, the front and back by their sides)
				nrm = -nrm
			elif absf(nrm.z) >= 0.5 and signf(nrm.z) != signf(mid.z):
				nrm = -nrm
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nrm)
				st.add_vertex(q[k])
	return st.commit()


## A 1-UP crystal heart, its middle at the node's origin, HEART_SIZE across.
static func heart() -> Node3D:
	if _heart_meshes.is_empty():
		_heart_meshes = [_gem_mesh(), _rim_mesh()]
		var gem_sh := Shader.new()
		gem_sh.code = GEM_SHADER
		var rim_sh := Shader.new()
		rim_sh.code = RIM_SHADER
		var gm := ShaderMaterial.new()
		gm.shader = gem_sh
		var rm := ShaderMaterial.new()
		rm.shader = rim_sh
		rm.set_shader_parameter(&"rainbow_cycle", CYCLE)
		_heart_mats = [gm, rm]
	var root := Node3D.new()
	root.name = "CrystalHeart"
	root.scale = Vector3.ONE * HEART_SIZE
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = _heart_meshes[i]
		mi.material_override = _heart_mats[i]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.extra_cull_margin = 1.0  # (it turns in its shader)
		root.add_child(mi)
	return root


## ---- the HUD's lives heart: an outline round the outside of its edge in the colour of the moment. The icon is drawn
## OUTLINE_GROW times its size and the heart shrunk back inside it, leaving the room round it for the outline.

const OUTLINE_PAD := 0.1     # (the room each side, a share of the heart's own size)
const OUTLINE_GROW := 1.0 + 2.0 * OUTLINE_PAD

const OUTLINE_2D := """
shader_type canvas_item;
uniform float pad = 0.1;    // (Rainbow.OUTLINE_PAD)
uniform float band = 0.075; // (how wide, a share of the heart's size: bold at any texture size)
""" + FUNCS + """
float alpha_at(sampler2D t, vec2 p) {
	vec2 inside = step(vec2(0.0), p) * step(p, vec2(1.0));
	return texture(t, clamp(p, vec2(0.0), vec2(1.0))).a * inside.x * inside.y;
}
void fragment() {
	float rim = 0.0;
	vec4 c = vec4(0.0);
	{
		vec2 uv = (UV - 0.5) * (1.0 + 2.0 * pad) + 0.5;  // (the heart, shrunk back into the middle)
		vec2 inside = step(vec2(0.0), uv) * step(uv, vec2(1.0));
		c = texture(TEXTURE, clamp(uv, vec2(0.0), vec2(1.0))) * inside.x * inside.y;
		float near = 0.0;  // (how much heart there is within the band: the outline's coverage, soft at its edge)
		for (int i = 0; i < 24; i++) {
			float a = float(i) * 0.261799;
			vec2 d = vec2(cos(a), sin(a)) * band;
			near = max(near, alpha_at(TEXTURE, uv + d));
			near = max(near, alpha_at(TEXTURE, uv + d * 0.6));
		}
		rim = smoothstep(0.1, 0.55, near);
	}
	vec3 heart = c.rgb * COLOR.rgb;
	COLOR = vec4(mix(rainbow_now(1.0), heart, c.a), max(rim, c.a) * COLOR.a);  // (the heart over it, untouched)
}
"""

static var _outline_2d: ShaderMaterial


## The material that rims a 2D icon (the HUD's heart) in the colour of the moment: a smooth band round a heart drawn
## OUTLINE_GROW times its size.
static func outline_material() -> ShaderMaterial:
	if _outline_2d == null:
		var sh := Shader.new()
		sh.code = OUTLINE_2D
		_outline_2d = ShaderMaterial.new()
		_outline_2d.shader = sh
		_outline_2d.set_shader_parameter(&"rainbow_cycle", CYCLE)
		_outline_2d.set_shader_parameter(&"pad", OUTLINE_PAD)
	return _outline_2d
