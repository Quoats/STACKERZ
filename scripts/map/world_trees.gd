class_name WorldTrees extends RefCounted

## Each world's own tree, like a biome: the kind that grows its seed (Session.SEED_KINDS). The islands' pipes are
## cut-down logs of it (a hollow you drop into), each world has one giant of it and a few big ones round the island
## (MapBuilder "world_tree" / "grove_tree" props), and the 2D hubs draw their pipes as the same log.
## Three looks, by the "art_style" setting: "3d" (shaded bark), "ink" (flat bands, plum ink lines round the
## grooves and edges) and "pixel" (chunky texels, few colours). Presentation only.

const PLUM := Color(0.17, 0.08, 0.2)

## theme -> the world's tree. bark / dark / light: the bark's colours; ring_a / ring_b: the cut face's growth rings;
## pattern: the bark's carving (the shader's `pattern`); leaf: the canopy's colours; glow: what shines on it.
const KINDS := {
	"oak": {"name": "Oak", "bark": Color(0.45, 0.31, 0.2), "dark": Color(0.23, 0.15, 0.09), "light": Color(0.6, 0.45, 0.3),
		"ring_a": Color(0.88, 0.72, 0.46), "ring_b": Color(0.72, 0.53, 0.31), "pattern": 0,
		"leaf": [Color(0.3, 0.6, 0.22), Color(0.4, 0.7, 0.26), Color(0.24, 0.5, 0.2)], "glow": Color(0, 0, 0)},
	"pine": {"name": "Pine", "bark": Color(0.52, 0.28, 0.19), "dark": Color(0.25, 0.12, 0.09), "light": Color(0.7, 0.44, 0.3),
		"ring_a": Color(0.93, 0.8, 0.6), "ring_b": Color(0.8, 0.62, 0.42), "pattern": 1,
		"leaf": [Color(0.16, 0.42, 0.32), Color(0.2, 0.5, 0.36), Color(0.12, 0.34, 0.28)], "glow": Color(0, 0, 0)},
	"gourd": {"name": "Gourd tree", "bark": Color(0.33, 0.28, 0.37), "dark": Color(0.13, 0.09, 0.17), "light": Color(0.5, 0.43, 0.54),
		"ring_a": Color(0.62, 0.5, 0.6), "ring_b": Color(0.42, 0.33, 0.44), "pattern": 2,
		"leaf": [Color(0.36, 0.22, 0.42), Color(0.26, 0.3, 0.28), Color(0.46, 0.28, 0.5)], "glow": Color(1.0, 0.55, 0.12)},
	"ember": {"name": "Ember tree", "bark": Color(0.17, 0.12, 0.12), "dark": Color(0.05, 0.03, 0.04), "light": Color(0.32, 0.23, 0.2),
		"ring_a": Color(0.55, 0.22, 0.1), "ring_b": Color(0.32, 0.11, 0.06), "pattern": 3,
		"leaf": [Color(0.86, 0.3, 0.1), Color(1.0, 0.55, 0.15), Color(0.62, 0.16, 0.08)], "glow": Color(1.0, 0.45, 0.08)},
	"saguaro": {"name": "Saguaro", "bark": Color(0.36, 0.58, 0.3), "dark": Color(0.19, 0.35, 0.17), "light": Color(0.56, 0.75, 0.42),
		"ring_a": Color(0.8, 0.87, 0.57), "ring_b": Color(0.6, 0.74, 0.42), "pattern": 4,
		"leaf": [Color(0.95, 0.45, 0.6), Color(1.0, 0.9, 0.5), Color(0.95, 0.6, 0.3)], "glow": Color(0, 0, 0)},
	"palm": {"name": "Coconut palm", "bark": Color(0.6, 0.46, 0.3), "dark": Color(0.37, 0.26, 0.15), "light": Color(0.77, 0.63, 0.43),
		"ring_a": Color(0.95, 0.87, 0.67), "ring_b": Color(0.84, 0.72, 0.5), "pattern": 5,
		"leaf": [Color(0.3, 0.66, 0.26), Color(0.42, 0.76, 0.3), Color(0.22, 0.54, 0.22)], "glow": Color(0, 0, 0)},
	"date": {"name": "Date palm", "bark": Color(0.63, 0.41, 0.23), "dark": Color(0.39, 0.22, 0.12), "light": Color(0.81, 0.59, 0.35),
		"ring_a": Color(0.91, 0.75, 0.5), "ring_b": Color(0.77, 0.57, 0.34), "pattern": 6,
		"leaf": [Color(0.52, 0.62, 0.3), Color(0.62, 0.7, 0.36), Color(0.42, 0.52, 0.26)], "glow": Color(0, 0, 0)},
	"spore": {"name": "Glow-spore", "bark": Color(0.8, 0.76, 0.9), "dark": Color(0.48, 0.36, 0.6), "light": Color(0.96, 0.94, 1.0),
		"ring_a": Color(0.72, 0.42, 0.86), "ring_b": Color(0.5, 0.26, 0.7), "pattern": 7,
		"leaf": [Color(0.66, 0.3, 0.82), Color(0.3, 0.7, 0.78), Color(0.82, 0.42, 0.72)], "glow": Color(0.3, 1.0, 0.85)},
}
## Every theme's tree (the 2D levels' themes too): each world's seed's tree.
const THEME_KIND := {"meadow": "oak", "snow": "pine", "haunt": "gourd", "manor": "gourd", "castle": "ember",
	"west": "saguaro", "pirate": "palm", "desert": "date", "alien": "spore", "cave": "spore"}

const LOG_R := 0.62    # a log pipe's radius (the old pipe's rim: 0.68, its collider 0.66)
const LOG_H := 1.08    # its height (the collider's)
const HOLE := 0.42     # the hollow, as a share of the radius
const HOLLOW := 0.55   # how deep the hollow goes

static var _shaders := {}
static var _mats := {}
static var _meshes := {}


static func kind_of(theme: String) -> String:
	return str(THEME_KIND.get(theme, "oak"))


static func info(theme: String) -> Dictionary:
	return KINDS[kind_of(theme)]


## The "art_style" setting as a look: "3d", "ink" or "pixel".
static func style() -> String:
	var s := str(Session.settings.get("art_style", "ink"))
	return s if s in ["3d", "pixel"] else "ink"


static func clear_cache() -> void:
	_mats.clear()
	_meshes.clear()
	_glow_mats.clear()


# ============================================================================
# The bark (one shader, three looks)
# ============================================================================

const BARK_SHADER := """
shader_type spatial;
render_mode cull_disabled%MODE%;
uniform vec3 bark : source_color;
uniform vec3 bark_dark : source_color;
uniform vec3 bark_light : source_color;
uniform vec3 ring_a : source_color;
uniform vec3 ring_b : source_color;
uniform vec3 glow : source_color;
uniform int pattern = 0;
uniform float locked = 0.0;
uniform float wrap = 1.0;      // how many times round the bark pattern repeats (bigger trunks: more)
varying vec3 part;             // COLOR: r the cut face, g the hollow's wall, b its floor

const vec3 PLUM = vec3(0.17, 0.08, 0.2);

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
// value noise that wraps round the trunk every `per` cells across
float wnoise(vec2 p, float per) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float i1 = mod(i.x + 1.0, per);
	float i0 = mod(i.x, per);
	return mix(mix(h21(vec2(i0, i.y)), h21(vec2(i1, i.y)), f.x),
		mix(h21(vec2(i0, i.y + 1.0)), h21(vec2(i1, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	part = COLOR.rgb;
}

// the bark's colour at (round 0..1, up in metres); g: how much it glows, l: how much ink line
vec3 bark_at(vec2 uv, out float g, out float l) {
	g = 0.0;
	l = 0.0;
	float n = wnoise(vec2(uv.x * 24.0 * wrap, uv.y * 6.0), 24.0 * wrap);
	if (pattern == 0) {  // oak: deep furrows that wander, ridges between, broken into plates
		float per = 9.0 * wrap;
		float x = uv.x * per + (wnoise(vec2(uv.x * per, uv.y * 1.6), per) - 0.5) * 1.3;
		float d = min(fract(x), 1.0 - fract(x));
		float brk = wnoise(vec2(floor(x), uv.y * 2.2), per);
		l = 1.0 - smoothstep(0.05, 0.13, d) + step(0.93, brk) * 0.8;
		return mix(mix(bark, bark_light, smoothstep(0.2, 0.5, d) * n), bark_dark, clamp(l, 0.0, 1.0));
	} else if (pattern == 1) {  // pine: stacked reddish plates, offset like bricks
		float per = 7.0 * wrap;
		float cx = uv.x * per;
		float cy = uv.y * 3.2 + h21(vec2(mod(floor(cx), per), 3.0)) * 0.9;
		vec2 f = fract(vec2(cx, cy));
		float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y) * 0.7);
		float tone = h21(vec2(mod(floor(cx), per), floor(cy)));
		l = 1.0 - smoothstep(0.03, 0.09, e);
		vec3 plate = mix(bark, bark_light, tone * 0.8) * (0.85 + 0.25 * f.y);
		return mix(plate, bark_dark, l);
	} else if (pattern == 2) {  // gourd tree: twisting grooves, the odd knot hole glowing like a lantern
		float per = 6.0 * wrap;
		float x = (uv.x + uv.y * 0.28 / wrap) * per + sin(uv.y * 3.0) * 0.25;
		float d = min(fract(x), 1.0 - fract(x));
		l = 1.0 - smoothstep(0.06, 0.16, d);
		vec3 c = mix(mix(bark, bark_light, smoothstep(0.15, 0.5, d) * (0.4 + n * 0.6)), bark_dark, l);
		vec2 cell = vec2(mod(floor(x), per), floor(uv.y * 2.4));
		if (h21(cell + 7.0) > 0.86) {
			vec2 q = vec2(fract(x) - 0.5, fract(uv.y * 2.4) - 0.5) * vec2(2.2, 3.4);
			float r = length(q);
			if (r < 0.55) { g = smoothstep(0.55, 0.2, r); c = mix(bark_dark, glow, g); l = 0.0; }
			else if (r < 0.7) { l = 1.0; c = bark_dark; }
		}
		return c;
	} else if (pattern == 3) {  // ember tree: charred plates, cracks glowing between them
		float per = 6.0 * wrap;
		vec2 p = vec2(uv.x * per, uv.y * 3.0);
		vec2 ip = floor(p);
		vec2 fp = fract(p);
		float f1 = 9.0;
		float f2 = 9.0;
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 o = vec2(float(i), float(j));
				vec2 cell = vec2(mod(ip.x + o.x, per), ip.y + o.y);
				vec2 pt = o + vec2(h21(cell), h21(cell + 11.0)) * 0.8 + 0.1;
				float d = length(pt - fp);
				if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
			}
		}
		float edge = f2 - f1;
		float crack = 1.0 - smoothstep(0.04, 0.12, edge);
		float flick = 0.75 + 0.25 * sin(TIME * 3.0 + uv.y * 9.0 + uv.x * 20.0);
		g = crack * flick;
		l = smoothstep(0.1, 0.16, edge) * (1.0 - smoothstep(0.16, 0.24, edge));
		vec3 c = mix(bark, bark_light, n * 0.6 * smoothstep(0.15, 0.5, edge));
		return mix(c, glow, crack);
	} else if (pattern == 4) {  // saguaro: rounded ribs, little spines along their crests
		float per = 12.0 * wrap;
		float x = uv.x * per;
		float rib = 0.5 + 0.5 * cos(x * 6.2832);
		l = 1.0 - smoothstep(0.0, 0.08, rib);
		vec3 c = mix(bark_dark, mix(bark, bark_light, rib * rib), smoothstep(0.0, 0.35, rib));
		vec2 q = vec2((fract(x + 0.5) - 0.5) * 1.4, (fract(uv.y * 4.0 + h21(vec2(mod(floor(x + 0.5), per), 1.0))) - 0.5) * 0.7);
		float sp = length(q);
		if (sp < 0.09) { c = vec3(0.97, 0.94, 0.8); l = 0.0; }
		else if (sp < 0.13) { c = mix(c, vec3(0.75, 0.68, 0.5), 0.6); }
		return c;
	} else if (pattern == 5) {  // coconut palm: rings stacked up the trunk, fine fibres between
		float y = uv.y * 4.5 + sin(uv.x * 6.2832 * 2.0) * 0.06;
		float f = fract(y);
		l = 1.0 - smoothstep(0.04, 0.12, f);
		float fib = wnoise(vec2(uv.x * 40.0 * wrap, uv.y * 2.0), 40.0 * wrap);
		vec3 c = mix(bark_light, bark, smoothstep(0.15, 0.95, f)) * (0.9 + fib * 0.18);
		return mix(c, bark_dark, l);
	} else if (pattern == 6) {  // date palm: diamonds of old leaf bases, each one's lip lit
		float a = uv.x * 8.0 * wrap;
		float b = uv.y * 3.2;
		float d1 = fract(a + b);
		float d2 = fract(a - b);
		float e = min(min(d1, 1.0 - d1), min(d2, 1.0 - d2));
		l = 1.0 - smoothstep(0.03, 0.09, e);
		float lip = smoothstep(0.35, 0.05, fract(b + 0.5 * (floor(a + b) + floor(a - b))) );
		vec3 c = mix(bark, bark_light, (d1 + d2) * 0.4 + lip * 0.3);
		return mix(c, bark_dark, l);
	}
	// glow-spore: a pale stalk with soft streaks, spots glowing in it
	float per = 7.0 * wrap;
	vec2 p = vec2(uv.x * per, uv.y * 3.5);
	vec2 cell = vec2(mod(floor(p.x), per), floor(p.y));
	vec2 q = fract(p) - 0.5 - (vec2(h21(cell), h21(cell + 5.0)) - 0.5) * 0.4;
	float r = length(q);
	float big = 0.12 + h21(cell + 9.0) * 0.18;
	vec3 c = mix(bark, bark_light, wnoise(vec2(uv.x * 30.0 * wrap, uv.y * 1.2), 30.0 * wrap) * 0.8);
	if (h21(cell + 2.0) > 0.45) {
		if (r < big) { g = smoothstep(big, big * 0.3, r) * (0.8 + 0.2 * sin(TIME * 2.0 + cell.x * 3.0 + cell.y)); c = mix(bark_dark, glow, g); }
		else if (r < big + 0.06) { l = 1.0; c = bark_dark; }
	}
	return c;
}

// the cut face: growth rings round the hollow, bark round the rim
vec3 cut_at(vec2 uv, out float g, out float l) {
	g = 0.0;
	l = 0.0;
	float r = length(uv);
	float ang = atan(uv.y, uv.x) / 6.2832 + 0.5;
	if (r > 0.88) { l = smoothstep(0.86, 0.9, r) * (1.0 - smoothstep(0.9, 0.95, r)); return mix(bark_dark, bark, smoothstep(0.92, 1.0, r)); }
	float wob = wnoise(vec2(ang * 16.0, 1.0), 16.0) * 0.5;
	float t = r * 8.0 + wob;
	float ring = fract(t);
	l = 1.0 - smoothstep(0.0, 0.1, min(ring, 1.0 - ring));
	vec3 c = mix(ring_a, ring_b, smoothstep(0.55, 0.95, ring));
	if (pattern == 4 || pattern == 7) {  // cactus flesh / mushroom gills: lines out from the middle, no rings
		float spokes = abs(fract(ang * (pattern == 4 ? 12.0 : 36.0)) - 0.5);
		l = (1.0 - smoothstep(0.02, 0.07, spokes)) * smoothstep(0.45, 0.6, r);
		c = mix(ring_a, ring_b, r);
	} else {
		float crackr = abs(fract(ang * 5.0 + wob * 0.2) - 0.5);
		if (crackr < 0.012 && r > 0.55) { l = 1.0; }
	}
	if (pattern == 3) { g = (1.0 - smoothstep(0.0, 0.1, min(ring, 1.0 - ring))) * 0.6; c = mix(c, glow, g); }
	return mix(c, bark_dark, l * 0.85);
}

void fragment() {
	vec2 uv = UV;
	%PIXEL_UV%
	float g;
	float l;
	vec3 c;
	if (part.r > 0.5) {
		c = cut_at(uv, g, l);
	} else if (part.g > 0.5) {  // the hollow's wall, darker going down
		c = mix(bark_dark * 0.7, vec3(0.02, 0.01, 0.02), uv.y);
		g = (pattern == 3 || pattern == 7) ? (1.0 - uv.y) * 0.25 : 0.0;
		c = mix(c, glow, g);
		l = 0.0;
	} else if (part.b > 0.5) {
		c = vec3(0.02, 0.01, 0.025);
		g = 0.0;
		l = 0.0;
	} else {
		c = bark_at(uv, g, l);
	}
	%STYLE%
	float grey = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(grey * 0.75 + 0.06), locked * 0.85);
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	EMISSION = glow * g * 1.6 * (1.0 - locked);
}
"""

const STYLE_3D := ""
const STYLE_INK := """
	c = floor(c * 7.0 + 0.5) / 7.0;
	c = mix(c, PLUM, clamp(l, 0.0, 1.0) * 0.85);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	c = mix(c, PLUM, smoothstep(0.7, 0.86, rim) * (1.0 - part.g));
"""
const STYLE_PIXEL := """
	c = floor(c * 5.0 + 0.5) / 5.0;
	c = mix(c, bark_dark * 0.6, step(0.5, l));
	g = step(0.4, g);
"""
const PIXEL_UV := """
	if (part.r > 0.5) { uv = (floor(uv * 9.0) + 0.5) / 9.0; }
	else { uv = vec2((floor(uv.x * 32.0 * wrap) + 0.5) / (32.0 * wrap), (floor(uv.y * 14.0) + 0.5) / 14.0); }
"""


static func _shader(look: String) -> Shader:
	if not _shaders.has(look):
		var code := BARK_SHADER.replace("%MODE%", "" if look == "3d" else ", diffuse_toon, specular_disabled")
		code = code.replace("%PIXEL_UV%", PIXEL_UV if look == "pixel" else "")
		code = code.replace("%STYLE%", STYLE_PIXEL if look == "pixel" else (STYLE_INK if look == "ink" else STYLE_3D))
		var sh := Shader.new()
		sh.code = code
		_shaders[look] = sh
	return _shaders[look]


## The bark of `theme`'s tree, in the current look (`wrap`: the pattern's repeats round a fatter trunk).
static func bark_material(theme: String, open := true, wrap := 1.0) -> ShaderMaterial:
	var look := style()
	var key := "%s|%s|%s|%.2f" % [kind_of(theme), look, open, wrap]
	if not _mats.has(key):
		var k := info(theme)
		var m := ShaderMaterial.new()
		m.shader = _shader(look)
		m.set_shader_parameter("bark", k.bark)
		m.set_shader_parameter("bark_dark", k.dark)
		m.set_shader_parameter("bark_light", k.light)
		m.set_shader_parameter("ring_a", k.ring_a)
		m.set_shader_parameter("ring_b", k.ring_b)
		m.set_shader_parameter("glow", k.glow)
		m.set_shader_parameter("pattern", int(k.pattern))
		m.set_shader_parameter("locked", 0.0 if open else 1.0)
		m.set_shader_parameter("wrap", wrap)
		m.next_pass = InkLines.hull()  # (an ink line round the trunk's silhouette: InkLines)
		_mats[key] = m
	return _mats[key]


# ============================================================================
# The log pipe
# ============================================================================

## A cut log of `theme`'s tree, hollow on top (where you drop in), roots flaring into the ground. Its feet at `at`.
static func log_pipe(parent: Node3D, at: Vector3, theme: String, open: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "LogPipe"
	mi.mesh = trunk_mesh(kind_of(theme), LOG_R, LOG_H, true)
	mi.material_override = bark_material(theme, open)
	mi.position = at
	parent.add_child(mi)
	return mi


## A trunk (radius `r`, height `h`) of tree `kind`: roots flaring at its foot (not the palms' and stalks'),
## its sides a little uneven. `cut`: a sawn top with a hollow; else open-topped (a canopy sits on it).
## UV: round the trunk 0..1 and metres up; the cut face's UV: its x / z over the radius.
static func trunk_mesh(kind: String, r: float, h: float, cut: bool, taper := 1.0) -> ArrayMesh:
	var key := "%s|%.2f|%.2f|%s|%.2f" % [kind, r, h, cut, taper]
	if _meshes.has(key):
		return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var pattern := int(KINDS[kind].pattern)
	var roots := pattern <= 3
	var sides := 16
	var lv: Array = [0.0, 0.06, 0.16, 0.32, 0.55, 1.0] if roots else [0.0, 0.05, 0.2, 0.55, 1.0]
	var flare: Array = [1.42, 1.24, 1.1, 1.03, 1.0, 1.0] if roots else [1.18, 1.1, 1.03, 1.0, 1.0]
	var bump: Array = [0.28, 0.2, 0.1, 0.03, 0.0, 0.0] if roots else [0.0, 0.0, 0.0, 0.0, 0.0]
	var jit := PackedFloat32Array()
	for i in sides:
		jit.append(rng.randf_range(-0.035, 0.035))
	var root_phase := rng.randf() * TAU
	var ring_pts: Array = []  # [level][side] -> Vector3
	for k in lv.size():
		var y: float = lv[k] * h if lv[k] < 1.0 else h
		if lv[k] < 1.0 and h > r * 3.0:  # (a tall trunk: the flare stays near the ground)
			y = lv[k] * r * 2.6
		var thin := lerpf(1.0, taper, y / h)
		var row: Array[Vector3] = []
		for i in sides + 1:
			var a := TAU * float(i % sides) / sides
			var rr: float = r * thin * (flare[k] + bump[k] * pow(maxf(0.0, sin(a * 5.0 + root_phase)), 2.0)) * (1.0 + jit[i % sides])
			if pattern == 4:
				rr *= 1.0 + 0.05 * cos(a * 12.0)
			row.append(Vector3(-cos(a) * rr, y, sin(a) * rr))
		ring_pts.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side_c := Color(0, 0, 0)
	for k in lv.size() - 1:
		var lo: Array[Vector3] = ring_pts[k]
		var hi: Array[Vector3] = ring_pts[k + 1]
		for i in sides:
			var q := [lo[i], lo[i + 1], hi[i + 1], hi[i]]
			var uvs := [Vector2(float(i) / sides, lo[i].y), Vector2(float(i + 1) / sides, lo[i + 1].y),
				Vector2(float(i + 1) / sides, hi[i + 1].y), Vector2(float(i) / sides, hi[i].y)]
			var ns := [_out(lo[i], hi[i]), _out(lo[i + 1], hi[i + 1]), _out(lo[i + 1], hi[i + 1]), _out(lo[i], hi[i])]
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(side_c)
				st.set_normal(ns[t])
				st.set_uv(uvs[t])
				st.add_vertex(q[t])
	var top: Array[Vector3] = ring_pts[lv.size() - 1]
	if cut:
		var hole := r * HOLE
		var deep := minf(HOLLOW, h * 0.8)
		for i in sides:
			var a0 := TAU * float(i) / sides
			var a1 := TAU * float(i + 1) / sides
			var in0 := Vector3(-cos(a0) * hole, h, sin(a0) * hole)
			var in1 := Vector3(-cos(a1) * hole, h, sin(a1) * hole)
			_tri_up(st, [top[i], top[i + 1], in1, top[i], in1, in0], r, Color(1, 0, 0))
			# the hollow's wall, down to its floor
			var d0 := in0 - Vector3(0, deep, 0)
			var d1 := in1 - Vector3(0, deep, 0)
			var q := [in0, in1, d1, d0]
			var uvs := [Vector2(float(i) / sides, 0), Vector2(float(i + 1) / sides, 0), Vector2(float(i + 1) / sides, 1), Vector2(float(i) / sides, 1)]
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0, 1, 0))
				st.set_normal(-Vector3(q[t].x, 0, q[t].z).normalized())
				st.set_uv(uvs[t])
				st.add_vertex(q[t])
			_tri_up(st, [d0, d1, Vector3(0, h - deep, 0)], r, Color(0, 0, 1))
	else:  # a rounded top (under a canopy, or a cactus's own)
		var rt := r * taper
		var prev: Array[Vector3] = top
		for step in [[0.8, 0.35], [0.45, 0.6], [0.0, 0.7]]:
			var row: Array[Vector3] = []
			for i in sides + 1:
				var p: Vector3 = top[i]
				row.append(Vector3(p.x * float(step[0]), h + rt * float(step[1]), p.z * float(step[0])))
			for i in sides:
				var q := [prev[i], prev[i + 1], row[i + 1], row[i]]
				for t in [0, 1, 2, 0, 2, 3]:
					var pt: Vector3 = q[t]
					st.set_color(side_c)
					st.set_normal((Vector3(pt.x, (pt.y - h) * 1.5 + 0.2 * rt, pt.z)).normalized())
					st.set_uv(Vector2(float(i + (1 if t in [1, 2] else 0)) / sides, pt.y))
					st.add_vertex(pt)
			prev = row
	var mesh := st.commit()
	_meshes[key] = mesh
	return mesh


static func _out(lo: Vector3, hi: Vector3) -> Vector3:
	var flat := Vector3(lo.x + hi.x, 0, lo.z + hi.z).normalized()
	var slope := (Vector2(lo.x, lo.z).length() - Vector2(hi.x, hi.z).length()) / maxf(0.01, hi.y - lo.y)
	return (flat + Vector3(0, slope, 0)).normalized()


static func _tri_up(st: SurfaceTool, pts: Array, r: float, part: Color) -> void:
	for p: Vector3 in pts:
		st.set_color(part)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p.x, p.z) / r)
		st.add_vertex(p)


# ============================================================================
# The 2D hubs' pipe: the same log, drawn (ink or pixel)
# ============================================================================

## Draws `theme`'s log pipe on `ci`, feet at (0, 0), `w` wide and `h` tall (hub_door's Look).
static func draw_log(ci: CanvasItem, theme: String, w: float, h: float, open: bool, t: float) -> void:
	var k := info(theme)
	var pixel := style() == "pixel"
	var bark: Color = k.bark
	var dark: Color = k.dark
	var light: Color = k.light
	var ra: Color = k.ring_a
	var rb: Color = k.ring_b
	if not open:
		bark = _grey(bark)
		dark = _grey(dark)
		light = _grey(light)
		ra = _grey(ra)
		rb = _grey(rb)
	var hw := w * 0.5
	var cap_h := w * 0.28  # the cut face, seen from a little above
	var top := -h + cap_h * 0.5
	var px := 4.0 if pixel else 1.0
	var snap := func(v: float) -> float: return roundf(v / px) * px
	# roots flaring at the foot, then the trunk
	var foot := PackedVector2Array([Vector2(-hw - 14, 0), Vector2(-hw, -18), Vector2(-hw, top), Vector2(hw, top), Vector2(hw, -18), Vector2(hw + 14, 0)])
	if pixel:
		for i in foot.size():
			foot[i] = Vector2(snap.call(foot[i].x), snap.call(foot[i].y))
	ci.draw_colored_polygon(foot, bark)
	# light down the left, shade down the right (round)
	ci.draw_rect(Rect2(snap.call(-hw + w * 0.1), top, snap.call(w * 0.14), -top - 6.0), light)
	ci.draw_rect(Rect2(snap.call(hw - w * 0.2), top, snap.call(w * 0.2), -top), dark.lerp(bark, 0.4))
	var line_w := 0.0 if pixel else 2.5
	var lines := dark if pixel else PLUM
	_carve(ci, int(k.pattern), hw, top, lines, light, k.glow, pixel, line_w, t, open)
	# the cut face: rings round a dark hollow
	var mid := Vector2(0, top)
	var steps := 5
	for i in steps:
		var f := 1.0 - float(i) / steps
		var col := ra if i % 2 == 0 else rb
		if i == 0:
			col = dark
		_ellipse(ci, mid, Vector2(hw * f, cap_h * 0.5 * f), col, pixel)
	_ellipse(ci, mid, Vector2(hw * HOLE, cap_h * 0.5 * HOLE), Color(0.03, 0.02, 0.04), pixel)
	if int(k.pattern) == 3 or int(k.pattern) == 7:  # (embers / spores glowing down the hollow)
		var gl: Color = k.glow
		gl.a = (0.35 + 0.2 * sin(t * 3.0)) if open else 0.0
		_ellipse(ci, mid + Vector2(0, 2), Vector2(hw * HOLE * 0.6, cap_h * 0.5 * HOLE * 0.5), gl, pixel)
	if not pixel:  # ink: the outline round it all
		var rim := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			rim.append(mid + Vector2(cos(a) * hw, sin(a) * cap_h * 0.5))
		ci.draw_polyline(rim, PLUM, 3.0, true)
		ci.draw_polyline(PackedVector2Array([Vector2(-hw, top), Vector2(-hw, -18), Vector2(-hw - 14, 0)]), PLUM, 3.0, true)
		ci.draw_polyline(PackedVector2Array([Vector2(hw, top), Vector2(hw, -18), Vector2(hw + 14, 0)]), PLUM, 3.0, true)
		ci.draw_line(Vector2(-hw - 16, 0), Vector2(hw + 16, 0), PLUM, 3.0)


static func _carve(ci: CanvasItem, pattern: int, hw: float, top: float, ink: Color, light: Color, glow: Color, pixel: bool,
		lw: float, t: float, open: bool) -> void:
	var hgt := -top
	match pattern:
		0, 2:  # furrows (twisting on the gourd tree)
			for i in 5:
				var x := -hw * 0.75 + i * hw * 0.38
				var pts := PackedVector2Array()
				for s in 7:
					var y := top + hgt * s / 6.0
					var dx := sin(s * 1.3 + i * 2.0) * 3.0 + (s * 2.5 if pattern == 2 else 0.0)
					pts.append(Vector2(clampf(x + dx, -hw + 3, hw - 3), y))
				_lines(ci, pts, ink, lw, pixel)
			if pattern == 2 and open:  # a knot hole glowing like a lantern
				var g := glow
				g.a = 0.75 + 0.25 * sin(t * 2.5)
				ci.draw_rect(Rect2(-hw * 0.3, top + hgt * 0.45, hw * 0.3, hgt * 0.18), g)
		1:  # plates
			for row in 4:
				var y := top + hgt * (row + 0.5) / 4.0
				_lines(ci, PackedVector2Array([Vector2(-hw + 3, y), Vector2(hw - 3, y)]), ink, lw, pixel)
				for c in 3:
					var x := -hw + (c + (0.5 if row % 2 == 0 else 1.0)) * hw * 0.62
					if absf(x) < hw - 4:
						_lines(ci, PackedVector2Array([Vector2(x, y), Vector2(x, y + hgt / 4.0)]), ink, lw, pixel)
		3:  # charred cracks, glowing
			var g := glow
			g.a = (0.7 + 0.3 * sin(t * 3.0)) if open else 0.3
			for i in 4:
				var x := -hw * 0.6 + i * hw * 0.4
				var pts := PackedVector2Array([Vector2(x, top + 6), Vector2(x + 6, top + hgt * 0.3), Vector2(x - 4, top + hgt * 0.6), Vector2(x + 3, -8)])
				_lines(ci, pts, g, maxf(lw, 3.0), pixel)
		4:  # saguaro ribs and spines
			for i in 6:
				var x := -hw * 0.8 + i * hw * 0.32
				_lines(ci, PackedVector2Array([Vector2(x, top + 4), Vector2(x, -6)]), ink, lw, pixel)
				for s in 4:
					ci.draw_rect(Rect2(x + 3, top + hgt * (s + 0.4) / 4.0, 4, 2), Color(0.97, 0.94, 0.8))
		5:  # palm rings
			for s in 6:
				var y := top + hgt * (s + 0.5) / 6.0
				_lines(ci, PackedVector2Array([Vector2(-hw + 2, y), Vector2(0, y + 3), Vector2(hw - 2, y)]), ink, lw, pixel)
		6:  # date diamonds
			for s in 5:
				for i in 4:
					var c := Vector2(-hw * 0.75 + i * hw * 0.5 + (hw * 0.25 if s % 2 == 1 else 0.0), top + hgt * (s + 0.5) / 5.0)
					if absf(c.x) < hw - 6:
						_lines(ci, PackedVector2Array([c + Vector2(-8, 0), c + Vector2(0, -7), c + Vector2(8, 0), c + Vector2(0, 7), c + Vector2(-8, 0)]), ink, lw, pixel)
		7:  # glowing spots
			var g := glow
			g.a = (0.8 + 0.2 * sin(t * 2.0)) if open else 0.25
			for i in 6:
				var c := Vector2(-hw * 0.6 + (i % 3) * hw * 0.6 + (i / 3) * 8.0, top + hgt * (0.25 + 0.4 * (i / 3)))
				_ellipse(ci, c, Vector2(6, 6), g, pixel)


static func _lines(ci: CanvasItem, pts: PackedVector2Array, col: Color, lw: float, pixel: bool) -> void:
	if pixel:  # chunky: 4 px blocks along the line
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var n := maxi(1, int(a.distance_to(b) / 4.0))
			for s in n + 1:
				var p := a.lerp(b, float(s) / n)
				ci.draw_rect(Rect2(roundf(p.x / 4.0) * 4.0 - 2.0, roundf(p.y / 4.0) * 4.0 - 2.0, 4, 4), col)
	else:
		ci.draw_polyline(pts, col, lw, true)


static func _ellipse(ci: CanvasItem, mid: Vector2, rad: Vector2, col: Color, pixel: bool) -> void:
	if pixel:
		var y := -rad.y
		while y <= rad.y:
			var f := sqrt(maxf(0.0, 1.0 - (y * y) / maxf(1.0, rad.y * rad.y)))
			var hx := roundf(rad.x * f / 4.0) * 4.0
			ci.draw_rect(Rect2(mid.x - hx, roundf((mid.y + y) / 4.0) * 4.0 - 2.0, hx * 2.0, 4), col)
			y += 4.0
		return
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		pts.append(mid + Vector2(cos(a) * rad.x, sin(a) * rad.y))
	ci.draw_colored_polygon(pts, col)


static func _grey(c: Color) -> Color:
	var g := c.get_luminance() * 0.8 + 0.08
	return Color(g, g, g * 1.05)


# ============================================================================
# The giant (one per world) and the grove's big ones
# ============================================================================

## kind -> [trunk radius, trunk height, taper] for a big one (the giant: GIANT times that).
const GROWN := {"oak": [0.75, 4.2, 0.7], "pine": [0.6, 6.0, 0.5], "gourd": [0.7, 4.0, 0.6], "ember": [0.7, 4.4, 0.55],
	"saguaro": [0.6, 6.0, 0.92], "palm": [0.42, 7.0, 0.75], "date": [0.5, 6.2, 0.85], "spore": [0.75, 4.6, 0.8]}
const GIANT := 2.2
static var _glow_mats := {}


## The trunk a grown tree stands on: [radius, height] (its collider).
static func grown_trunk(theme: String, giant: bool) -> Vector2:
	var d: Array = GROWN[kind_of(theme)]
	var s := GIANT if giant else 1.0
	return Vector2(float(d[0]) * s, float(d[1]) * s)


static func glow_material(theme: String) -> StandardMaterial3D:
	var kind := kind_of(theme)
	if not _glow_mats.has(kind):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		m.emission_enabled = true
		m.emission = info(theme).glow
		m.emission_energy_multiplier = 1.4
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_glow_mats[kind] = m
	return _glow_mats[kind]


## The big trees stand out from an island's everyday ones: what's dotted over their leaves (blossom, baubles,
## berries) and, round a giant, the glowing motes drifting in its branches. Kinds with neither have their own already
## (fruit, flowers, embers, spots).
const BLOOM := {"oak": [Color(1.0, 0.74, 0.84), Color(1.0, 0.95, 0.97)], "pine": [Color(0.95, 0.2, 0.2), Color(1.0, 0.82, 0.25)],
	"gourd": [Color(0.75, 1.0, 0.35), Color(1.0, 0.6, 0.2)]}
const MOTE := {"oak": Color(1.0, 0.95, 0.5), "pine": Color(0.8, 0.95, 1.0), "gourd": Color(1.0, 0.62, 0.2),
	"ember": Color(1.0, 0.5, 0.15), "saguaro": Color(1.0, 0.85, 0.9), "palm": Color(0.5, 1.0, 0.85),
	"date": Color(1.0, 0.85, 0.4), "spore": Color(0.4, 1.0, 0.9)}
## How far over a giant's trunk its crown of leaves tops out (times its size): its nest, where the world's crown sits.
const PERCH := {"oak": 3.4, "pine": 2.4, "gourd": 1.4, "ember": 1.3, "saguaro": 0.1, "palm": 0.5, "date": 1.1, "spore": 1.75}
## Each kind's shelves up a giant (its own steps): their top and underside colours.
const SHELF := {"oak": [Color(0.95, 0.72, 0.36), Color(0.6, 0.38, 0.2)], "pine": [Color(0.95, 0.97, 1.0), Color(0.45, 0.28, 0.2)],
	"gourd": [Color(0.66, 0.42, 0.8), Color(0.3, 0.18, 0.38)], "ember": [Color(0.25, 0.2, 0.22), Color(0.95, 0.35, 0.1)],
	"saguaro": [Color(0.8, 0.6, 0.38), Color(0.52, 0.36, 0.22)], "palm": [Color(0.62, 0.45, 0.26), Color(0.4, 0.27, 0.15)],
	"date": [Color(0.9, 0.78, 0.45), Color(0.6, 0.48, 0.25)], "spore": [Color(0.35, 0.9, 0.85), Color(0.5, 0.3, 0.7)]}
const SHELF_R := 0.95     # a shelf's reach (and its collider's radius)
const SHELF_RISE := 1.45  # from one shelf to the next (a jump's ~3.6 m: easy, but a climb)
const NEST_R := 1.6
static var _canopy: Array = []   # [centre, radii] of each leaf cluster grown() just made (where the blossom goes)
static var _mote_mat: StandardMaterial3D


## A tree's sizes as grown() draws it at `c` (the same random draw): trunk radius, height and taper, its size
## factor, and (a giant) the height of the nest on top of its leaves.
static func measure(theme: String, giant: bool, c: Vector2i) -> Dictionary:
	var kind := kind_of(theme)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 77)) ^ hash(kind)
	var s := GIANT if giant else 1.0
	var d: Array = GROWN[kind]
	var h := float(d[1]) * s * rng.randf_range(0.92, 1.08)
	return {"kind": kind, "s": s, "r": float(d[0]) * s, "h": h, "taper": float(d[2]), "perch": h + float(PERCH[kind]) * s}


## The way up a giant: shelves spiralling round its trunk (and on up its leader through the leaves), then the nest on
## top. Each [centre of its top (from the tree's foot), radius]; the last is the nest. Laid out with DetMath: they're
## stood on, so every machine has them in the same place.
static func climb(theme: String, c: Vector2i) -> Array:
	var t := measure(theme, true, c)
	var out: Array = []
	var y := 1.5
	var ang := float(posmod(c.x * 7 + c.y * 13, 8)) * 0.785
	while y < float(t.perch) - 1.3:
		var tr := lerpf(float(t.r), float(t.r) * float(t.taper), clampf(y / float(t.h), 0.0, 1.0)) if y < float(t.h) else 0.35 * float(t.s)
		var reach := tr + SHELF_R * 0.85
		out.append([Vector3(DetMath.cos(ang) * reach, y, DetMath.sin(ang) * reach), SHELF_R])
		y += SHELF_RISE
		ang += 1.05
	out.append([Vector3(0, float(t.perch), 0), NEST_R])
	return out


## The giant's steps and nest, drawn (a mesh, from the tree's foot): each kind's own shelf (bracket fungus, snowy
## boughs, glowing caps...), a leader branch on up through the leaves to the nest, the nest a ring of twigs.
static func climb_mesh(theme: String, c: Vector2i) -> MeshInstance3D:
	var t := measure(theme, true, c)
	var kind: String = t.kind
	var k: Dictionary = KINDS[kind]
	var cols: Array = SHELF[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 91))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := climb(theme, c)
	var s := float(t.s)
	if float(t.perch) > float(t.h) + 0.8:  # (the leader: a branch from the trunk's top up to the nest)
		TreeModels._log(st, Vector3(0, float(t.h) - 0.6, 0), Vector3(0, float(t.perch) - 0.1, 0), 0.38 * s, 0.22 * s, k.bark)
	for i in steps.size():
		var at: Vector3 = steps[i][0]
		var r: float = steps[i][1]
		if i == steps.size() - 1:  # the nest: a woven ring of twigs round a flat floor
			_ellipsoid(st, at - Vector3(0, 0.12, 0), Vector3(r, 0.22, r), (k.bark as Color).lightened(0.1), 6, 24)
			for j in 14:
				var a := TAU * j / 14.0
				TreeModels._blob(st, at + Vector3(cos(a) * r, 0.12, sin(a) * r), Vector3(0.42, 0.26, 0.42),
					(k.bark as Color).lightened(rng.randf_range(0.0, 0.25)), rng, 0.25)
			continue
		var top: Color = cols[0]
		_ellipsoid(st, at - Vector3(0, 0.08, 0), Vector3(r, 0.26, r * 0.9), top, 6, 18, 0.55)
		# (a few lumps on its top, so a shelf reads as a fungus / a bough, not a disc)
		for j in 3:
			var a := rng.randf() * TAU
			TreeModels._blob(st, at + Vector3(cos(a) * r * 0.5, 0.12, sin(a) * r * 0.5), Vector3(0.24, 0.12, 0.24),
				(cols[1] as Color) if kind == "ember" else top.lightened(0.12), rng, 0.2)
	var mi := MeshInstance3D.new()
	mi.name = "Climb"
	mi.mesh = MapBuilder.keep_arrays(st.commit_to_arrays())
	mi.material_override = MapBuilder.vcolor_material()
	return mi


## A tiny gem (eight faces): a blossom, a bauble, a mote of light - too small to need roundness.
static func _dot(st: SurfaceTool, at: Vector3, r: float, col: Color) -> void:
	var ax := [Vector3(r, 0, 0), Vector3(0, r, 0), Vector3(0, 0, r)]
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var a: Vector3 = ax[0] * sx
				var b: Vector3 = ax[1] * sy
				var c: Vector3 = ax[2] * sz
				var n := Vector3(sx, sy, sz).normalized()
				for v in [a, b, c]:
					st.set_color(col.lightened(0.15 * maxf(sy, 0.0)))
					st.set_normal(n)
					st.add_vertex(at + v)


## The motes and baubles: lit by nothing, so they glow.
static func mote_material() -> StandardMaterial3D:
	if _mote_mat == null:
		_mote_mat = StandardMaterial3D.new()
		_mote_mat.vertex_color_use_as_albedo = true
		_mote_mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		_mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mote_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mote_mat


## One of `theme`'s trees, grown: the world's giant (about 15-20 m) or one of the grove's big ones (7-9 m).
## Feet at its own origin; `c` (its cell) picks its little differences.
static func grown(theme: String, giant: bool, c: Vector2i) -> Node3D:
	var kind := kind_of(theme)
	var k: Dictionary = KINDS[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 77)) ^ hash(kind)
	var s := GIANT if giant else 1.0
	var d: Array = GROWN[kind]
	var r := float(d[0]) * s
	var h := float(d[1]) * s * rng.randf_range(0.92, 1.08)
	var taper := float(d[2])
	var root := Node3D.new()
	root.name = "WorldTree" if giant else "GroveTree"
	root.rotation.y = rng.randf() * TAU
	var trunk := MeshInstance3D.new()
	trunk.mesh = trunk_mesh(kind, r, h, false, taper)
	trunk.material_override = bark_material(theme, true, maxf(1.0, roundf(r / LOG_R)))
	root.add_child(trunk)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gst := SurfaceTool.new()  # (what glows: lanterns, embers, spores)
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glows := false
	_canopy.clear()
	var leaf: Array = (k.leaf as Array).map(func(col: Color) -> Color: return col.lightened(0.1))  # (a big tree's leaves: in the sun)
	var bark: Color = k.bark
	var rt := r * taper
	var top := Vector3(0, h, 0)
	match kind:
		"oak":
			for i in 5:
				var a := TAU * i / 5.0 + rng.randf() * 0.5
				var tip := top + Vector3(cos(a) * 2.2 * s, rng.randf_range(0.8, 1.5) * s, sin(a) * 2.2 * s)
				TreeModels._log(st, top - Vector3(0, 0.8 * s, 0), tip, rt * 0.6, rt * 0.25, bark)
				_crown(st, tip + Vector3(0, 0.3 * s, 0), Vector3(1.0, 0.75, 1.0) * 1.6 * s * rng.randf_range(0.9, 1.1), [leaf[i % 3], leaf[(i + 1) % 3]], rng)
			_crown(st, top + Vector3(0, 1.9 * s, 0), Vector3(1.0, 0.8, 1.0) * 2.0 * s, [(leaf[1] as Color).lightened(0.05), leaf[0]], rng)
			for i in 8:
				var a := rng.randf() * TAU
				TreeModels._blob(st, top + Vector3(cos(a) * 2.6 * s, rng.randf_range(0.2, 2.0) * s, sin(a) * 2.6 * s),
					Vector3.ONE * 0.8 * s * rng.randf_range(0.8, 1.2), leaf[rng.randi() % 3], rng, 0.3)
		"pine":
			var tiers := 6
			for i in tiers:
				var f := float(i) / tiers
				var y := lerpf(h * 0.28, h + 0.6 * s, f)
				_cone(st, Vector3(0, y, 0), lerpf(2.7, 0.7, f) * s, 1.9 * s, leaf[i % 3], Color(0.95, 0.97, 1.0), rng)
				_canopy.append([Vector3(0, y + 0.1 * s, 0), Vector3(lerpf(2.7, 0.7, f) * s * 0.8, 0.0, lerpf(2.7, 0.7, f) * s * 0.8)])
		"gourd":
			for i in 4:
				var a := TAU * i / 4.0 + rng.randf() * 0.6
				var mid := top + Vector3(cos(a) * 1.4 * s, 0.4 * s, sin(a) * 1.4 * s)
				var tip := mid + Vector3(cos(a + 0.9) * 1.1 * s, 1.0 * s, sin(a + 0.9) * 1.1 * s)
				TreeModels._log(st, top - Vector3(0, 0.6 * s, 0), mid, rt * 0.55, rt * 0.3, bark)
				TreeModels._log(st, mid, tip, rt * 0.3, rt * 0.08, bark.darkened(0.2))
				_crown(st, tip, Vector3(1.0, 0.7, 1.0) * 0.9 * s, [leaf[i % 3], leaf[(i + 2) % 3]], rng, 0.35)
				# a lantern gourd hanging off the branch
				var hang := mid.lerp(tip, 0.3)
				var lamp := hang - Vector3(0, 0.9 * s, 0)
				TreeModels._log(st, hang, lamp + Vector3(0, 0.25 * s, 0), 0.025 * s, 0.025 * s, Color(0.1, 0.08, 0.1))
				TreeModels._blob(gst, lamp, Vector3(1.0, 0.8, 1.0) * 0.34 * s, Color(1.0, 0.5, 0.12), rng, 0.1)
				TreeModels._blob(st, lamp + Vector3(0, 0.28 * s, 0), Vector3(0.4, 0.3, 0.4) * 0.3 * s, Color(0.25, 0.4, 0.15), rng)
				glows = true
			_crown(st, top + Vector3(0, 0.6 * s, 0), Vector3(1.0, 0.6, 1.0) * 1.3 * s, [leaf[0], leaf[2]], rng, 0.35)
		"ember":
			for i in 6:
				var a := TAU * i / 6.0 + rng.randf() * 0.5
				var lift := rng.randf_range(0.6, 1.6) * s
				var mid := top + Vector3(cos(a) * 1.2 * s, lift - 0.8 * s, sin(a) * 1.2 * s)
				var tip := mid + Vector3(cos(a - 0.5) * 1.2 * s, 0.9 * s, sin(a - 0.5) * 1.2 * s)
				TreeModels._log(st, top - Vector3(0, 1.0 * s, 0), mid, rt * 0.5, rt * 0.25, bark)
				TreeModels._log(st, mid, tip, rt * 0.25, rt * 0.06, bark.darkened(0.3))
				TreeModels._blob(gst, tip, Vector3.ONE * 0.6 * s * rng.randf_range(0.8, 1.2), leaf[i % 3], rng, 0.35)
				TreeModels._blob(gst, mid.lerp(tip, 0.5) + Vector3(0, 0.3 * s, 0), Vector3.ONE * 0.35 * s, leaf[(i + 1) % 3], rng, 0.35)
			glows = true
		"saguaro":
			var arms := 3 if giant else 2
			for i in arms:
				var a := TAU * i / arms + rng.randf() * 0.8
				var y := h * rng.randf_range(0.32, 0.55)
				var out := Vector3(cos(a), 0, sin(a))
				var elbow := Vector3(0, y, 0) + out * r * 2.0
				TreeModels._log(st, Vector3(0, y - r * 0.3, 0), elbow, r * 0.5, r * 0.5, bark)
				TreeModels._blob(st, elbow, Vector3.ONE * r * 0.55, bark, rng, 0.05)
				var arm := MeshInstance3D.new()
				arm.mesh = trunk_mesh(kind, r * 0.55, h * rng.randf_range(0.3, 0.42), false, 0.9)
				arm.material_override = trunk.material_override
				arm.position = elbow - Vector3(0, r * 0.2, 0)
				root.add_child(arm)
				TreeModels._blob(st, elbow + Vector3(0, (arm.mesh as ArrayMesh).get_aabb().end.y - r * 0.2, 0), Vector3.ONE * 0.18 * s, leaf[i % 3], rng, 0.2)
			for i in 4:
				var a := TAU * i / 4.0
				TreeModels._blob(st, top + Vector3(cos(a) * rt * 0.45, rt * 0.55, sin(a) * rt * 0.45), Vector3.ONE * 0.16 * s, leaf[i % 3], rng, 0.2)
		"palm", "date":
			var fronds := 9 if kind == "palm" else 14
			for i in fronds:
				var a := TAU * i / fronds + rng.randf() * 0.2
				var up := rng.randf_range(0.3, 0.6) if kind == "palm" else rng.randf_range(0.6, 1.0)
				_frond(st, top, a, (3.2 if kind == "palm" else 2.6) * s, 0.55 * s, up, leaf[i % 3], rng)
			if kind == "date":
				for i in 7:
					var a := TAU * i / 7.0 + 0.2
					_frond(st, top + Vector3(0, 0.2 * s, 0), a, 1.8 * s, 0.4 * s, 1.6, leaf[(i + 1) % 3], rng)
			TreeModels._blob(st, top, Vector3(1.0, 0.6, 1.0) * rt * 1.4, bark.darkened(0.2), rng, 0.2)
			var fruit := Color(0.4, 0.26, 0.12) if kind == "palm" else Color(0.85, 0.45, 0.15)
			for i in 4 if kind == "palm" else 12:
				var a := TAU * i / (4.0 if kind == "palm" else 12.0) + rng.randf() * 0.3
				var rr := rt * (1.1 if kind == "palm" else rng.randf_range(1.0, 1.5))
				TreeModels._blob(st, top + Vector3(cos(a) * rr, -0.35 * s - rng.randf() * (0.0 if kind == "palm" else 0.5 * s), sin(a) * rr),
					Vector3.ONE * (0.26 if kind == "palm" else 0.12) * s, fruit, rng, 0.1)
		"spore":
			var cap := top + Vector3(0, 0.5 * s, 0)
			_ellipsoid(st, cap, Vector3(3.0, 1.2, 3.0) * s, leaf[0], 12, 28)
			for i in 10:
				var a := rng.randf() * TAU
				var rr := rng.randf_range(0.3, 2.3) * s
				var y := sqrt(maxf(0.0, 1.0 - pow(rr / (3.0 * s), 2.0))) * 1.2 * s
				TreeModels._blob(st, cap + Vector3(cos(a) * rr, y * 0.95, sin(a) * rr), Vector3(1.0, 0.45, 1.0) * rng.randf_range(0.25, 0.5) * s,
					Color(0.95, 0.9, 1.0), rng, 0.1)
			_ellipsoid(gst, cap - Vector3(0, 0.35 * s, 0), Vector3(2.7, 0.22, 2.7) * s, (k.glow as Color).darkened(0.2), 6, 28, 0.0)
			for i in 6:
				var a := rng.randf() * TAU
				var rr := rng.randf_range(1.0, 2.6) * s
				TreeModels._blob(gst, cap + Vector3(cos(a) * rr, -rng.randf_range(0.8, 2.0) * s, sin(a) * rr), Vector3.ONE * 0.12 * s, k.glow, rng, 0.1)
			glows = true
	# what makes a big tree stand out: blossom / baubles / berries over its leaves, and round a giant, glowing motes
	var mst := SurfaceTool.new()
	mst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var motes := false
	if BLOOM.has(kind):
		var bl: Array = BLOOM[kind]
		for sp: Array in _canopy:
			var rad: Vector3 = sp[1]
			for i in int(4 + maxf(rad.x, rad.z) / (0.45 * s)):
				var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.15, 1.0), rng.randf_range(-1, 1)).normalized()
				var at := (sp[0] as Vector3) + Vector3(dir.x * rad.x, dir.y * maxf(rad.y, 0.05), dir.z * rad.z) * 0.97
				_dot(mst, at, (0.11 if kind == "oak" else 0.14) * s, bl[i % bl.size()])
				motes = true
	if giant:
		var mc: Color = MOTE[kind]
		for i in 30:
			var a := rng.randf() * TAU
			var rr := rng.randf_range(1.2, 4.2) * s
			_dot(mst, Vector3(cos(a) * rr, rng.randf_range(h * 0.35, h + 2.5 * s), sin(a) * rr), rng.randf_range(0.05, 0.09) * s, mc)
		motes = true
	if motes:
		var lights := MeshInstance3D.new()
		lights.name = "Motes"
		lights.mesh = mst.commit()
		lights.material_override = mote_material()
		lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lights)
	var crown := MeshInstance3D.new()
	crown.name = "Crown"
	crown.mesh = MapBuilder.keep_arrays(st.commit_to_arrays())
	crown.material_override = MapBuilder.vcolor_material()  # (both sides drawn: fronds and cone tiers are thin)
	root.add_child(crown)
	if glows:
		var lit := MeshInstance3D.new()
		lit.name = "Glow"
		lit.mesh = gst.commit()
		lit.material_override = glow_material(theme)
		lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lit)
	return root


## A leafy mass of radius `r` made of many smaller lumpy clusters (one huge ball shows big flat facets).
static func _crown(st: SurfaceTool, at: Vector3, r: Vector3, cols: Array, rng: RandomNumberGenerator, lumps := 0.24) -> void:
	_canopy.append([at, r])
	var biggest := maxf(r.x, maxf(r.y, r.z))
	var n := clampi(int(biggest / 0.55), 1, 14)
	if n <= 1:
		TreeModels._blob(st, at, r, cols[0], rng, lumps)
		return
	TreeModels._blob(st, at, r * 0.62, cols[0], rng, lumps)  # (the core)
	for i in n:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		var at2 := at + d * r * rng.randf_range(0.45, 0.62)
		var shade: Color = cols[rng.randi() % cols.size()]
		TreeModels._blob(st, at2, Vector3.ONE * biggest * rng.randf_range(0.36, 0.48) * Vector3(1.0, r.y / biggest * 0.9 + 0.1, 1.0),
			shade.lightened(0.08 * maxf(d.y, 0.0)), rng, lumps)


## A smooth dome / ellipsoid (a mushroom's cap): many rings, so no flat facets, shaded darker underneath.
static func _ellipsoid(st: SurfaceTool, at: Vector3, r: Vector3, col: Color, rings := 10, segs := 20, under := 0.35) -> void:
	for j in rings:
		var t0 := PI * j / rings
		var t1 := PI * (j + 1) / rings
		for i in segs:
			var p0 := TAU * i / segs
			var p1 := TAU * (i + 1) / segs
			var q := [Vector2(t0, p0), Vector2(t0, p1), Vector2(t1, p1), Vector2(t1, p0)]
			for k in [0, 1, 2, 0, 2, 3]:
				var tp: Vector2 = q[k]
				var n := Vector3(sin(tp.x) * cos(tp.y), cos(tp.x), sin(tp.x) * sin(tp.y))
				st.set_color(col.darkened(under * (1.0 - (n.y + 1.0) * 0.5)).lightened(0.12 * maxf(n.y, 0.0) * maxf(n.y, 0.0)))
				st.set_normal(n)
				st.add_vertex(at + n * r)


## A jagged cone of needles (a pine's tier): snow on its upper half.
static func _cone(st: SurfaceTool, base: Vector3, rad: float, tall: float, col: Color, snow: Color, rng: RandomNumberGenerator) -> void:
	var n := 14
	var apex := base + Vector3(0, tall, 0)
	var rim: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var rr := rad * (rng.randf_range(0.85, 1.1) if i % 2 == 0 else rng.randf_range(0.65, 0.8))
		rim.append(base + Vector3(cos(a) * rr, -rng.randf_range(0.0, 0.25) * tall, sin(a) * rr))
	for i in n:
		var p0 := rim[i]
		var p1 := rim[(i + 1) % n]
		var mid := apex.lerp((p0 + p1) * 0.5, 0.45)
		var nn := (p1 - p0).cross(apex - p0).normalized()
		if nn.y < 0.0:
			nn = -nn
		for pt: Vector3 in [p0, p1, mid]:  # the lower half: needles
			st.set_color(col if pt == mid else col.darkened(0.12))
			st.set_normal(nn)
			st.add_vertex(pt)
		for pt: Vector3 in [mid, p1, apex]:  # the upper half: snow on it
			st.set_color(snow if pt == apex else snow.lerp(col, 0.5))
			st.set_normal(nn)
			st.add_vertex(pt)
		for pt: Vector3 in [p0, mid, apex]:
			st.set_color(snow if pt == apex else snow.lerp(col, 0.5))
			st.set_normal(nn)
			st.add_vertex(pt)
		# underneath, dark
		for pt: Vector3 in [p1, p0, base]:
			st.set_color(col.darkened(0.35))
			st.set_normal(Vector3.DOWN)
			st.add_vertex(pt)


## A palm frond: a leafy strip arching out from `at` (towards angle `a`), lifting by `up` then drooping.
static func _frond(st: SurfaceTool, at: Vector3, a: float, length: float, width: float, up: float, col: Color, rng: RandomNumberGenerator) -> void:
	var dir := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-dir.z, 0, dir.x)
	var segs := 6
	var prev_l := at
	var prev_r := at
	var prev_m := at
	for i in range(1, segs + 1):
		var f := float(i) / segs
		var m := at + dir * length * f + Vector3(0, (up * f - f * f * 1.1) * length * 0.6, 0)
		var w := width * sin(f * PI) * 0.9 + width * 0.1 * (1.0 - f)
		var droop := Vector3(0, -w * 0.35, 0)
		var l := m - side * w + droop
		var r := m + side * w + droop
		var shade := col.darkened(0.1 * f)
		for q: Array in [[prev_m, prev_l, l, m], [prev_m, m, r, prev_r]]:
			var nn := ((q[1] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3)).normalized()
			if nn.y < 0.0:
				nn = -nn
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_color(shade.darkened(0.15) if q[t] == m or q[t] == prev_m else shade)
				st.set_normal(nn)
				st.add_vertex(q[t])
		prev_l = l
		prev_r = r
		prev_m = m


# ============================================================================
# The worlds as themes, for the editors' pickers
# ============================================================================

const THEME_WORLDS := {"meadow": "Sunny Meadows (World 1)", "snow": "Frost Peaks (World 2)", "haunt": "Spooky Hollow (World 3)",
	"castle": "Dragon's Roost (World 4)", "west": "Wild West (World 5)", "pirate": "Pirate Cove (World 6)",
	"desert": "Sunscorch Desert (World 7)", "alien": "Planet Zorb (World 8)", "cave": "Crystal Caves", "manor": "Haunted Manor"}


## A theme as the editors list it: the world it's the look of, its trees (and log pipes) and its sky.
static func theme_label(theme: String) -> String:
	return "%s - %s, %s sky" % [str(THEME_WORLDS.get(theme, theme.capitalize())), str(info(theme).name),
		SkyBoxes.name_of(SkyBoxes.id_for(theme))]


## A little swatch of a theme: its sky over its leaves, its bark, and its portals' colour.
static func theme_icon(theme: String) -> Texture2D:
	var k := info(theme)
	var sky := SkyBoxes.horizon(SkyBoxes.id_for(theme))
	var ring := MapBuilder.portal_colour(theme)
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 20:
			var col := sky.lightened(0.15 * (1.0 - y / 20.0))
			if Vector2(x - 7, y - 8).length() < 6.0:
				col = (k.leaf[0] as Color).lightened(0.15 if y < 6 else 0.0)
			elif x >= 6 and x <= 8 and y >= 12:
				col = k.bark
			if Vector2((x - 15) / 3.5, (y - 12) / 5.5).length() < 1.0 and Vector2((x - 15) / 2.2, (y - 12) / 4.0).length() >= 1.0:
				col = ring
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
