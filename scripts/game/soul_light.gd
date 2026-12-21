class_name SoulLight extends CanvasLayer

## Each player's own circle of Light or Dark on the screen, round them wherever they are (a level, an island, a
## level's 3D part; each their own in splitscreen). It moves with what they do: beating enemies and bosses, coins,
## finds, 1-UPs and going somewhere new make it brighter, and that light stays; a hit darkens it a moment, a life
## lost or a sin darkens it more - and the darkness always fades again by itself, for the light is always greater.
## Which side they're on is their soul's (MapFaith.soul: a burden keeps them in the Dark until they repent at a
## chapel); this is how deep in it they are. Out of lives, in a dark bubble: all the Dark. Presentation only: the
## sim never reads it.

const MAX := 24
const HURT := 0.65        # a hit: this much darker...
const HURT_FADE := 0.32   # ...fading back this much a second
const DAWN := 0.006       # the dark fades by itself this much a second (and the light grows, slowly)
const GLOW_MAX := 1.2     # light earned on top of where their soul rests (it stays)
const GLOW_MIN := -1.2
const ONE_UP := 0.35
const FIND := 0.15        # a medal, a golden sprout, a green coin, a seed
const KILL := 0.05        # an enemy beaten
const BOSS := 0.8         # a boss beaten: everyone
const EXPLORE := 0.02     # somewhere new
const LOST_LIFE := 0.35
const SIN := 0.5
const LIFT_MAX := GLOW_MAX
const SIDE := 0.15        # in the Light it never dims past this; in the Dark it never brightens past -this

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform int count = 0;
uniform vec2 pos[24];
uniform float tone[24];
uniform float side[24];
uniform float aspect = 1.7778;
uniform float base_r = 0.36;
uniform float realm = 0.0;       // the level's version: -1 Dark, 1 Light, 0 none (an island)
uniform float theme_dark = 0.0;  // 1: its art is dark already (a cave, a castle): Light changes it most
uniform float on = 1.0;          // the versions' look at all (setting: lighting)

vec3 hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
vec3 rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}
// The Light version: dark values lifted, purples and violets turned to sky and teal, a warm sun over it all.
vec3 to_light(vec3 c, float k) {
	vec3 h = hsv(c);
	float purple = smoothstep(0.64, 0.72, h.x) * (1.0 - smoothstep(0.93, 0.99, h.x));
	h.x = mix(h.x, 0.52, purple * 0.6 * k);
	float v = clamp(h.z, 0.0, 1.0);
	h.z = mix(v, 1.0 - (1.0 - v) * (1.0 - v), 0.3 * k);
	vec3 o = rgb(h);
	return mix(o, o * vec3(1.05, 1.02, 0.94), 0.4 * k);
}
// The Dark version: drained and dimmed, cold violet over it, its lights (torches, coins) still burning through.
vec3 to_dark(vec3 c, float k) {
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 o = mix(c, vec3(l) * vec3(0.78, 0.66, 1.15), 0.55 * k) * mix(1.0, 0.55, k);
	return o + max(c - 0.78, 0.0) * 0.9 * k;
}
vec3 grade(vec3 c, float s) {
	if (s > 0.0) { return to_light(c, s * mix(0.5, 1.0, theme_dark)); }
	if (s < 0.0) { return to_dark(c, -s * mix(1.0, 0.55, theme_dark)); }
	return c;
}
void fragment() {
	vec3 raw = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	if (any(isnan(raw)) || any(isinf(raw))) { raw = vec3(0.0); }
	vec3 scr = clamp(raw, 0.0, 1.0);       // (HDR: graded in 0-1, what's brighter kept on top)
	vec3 extra = max(raw - 1.0, 0.0);
	float best = 1e9;
	float t = 0.0;
	float sd = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= count) { break; }
		float ti = tone[i];
		float ri = base_r * (1.0 + 0.5 * max(ti, 0.0) - 0.45 * max(-ti, 0.0));
		float k = length((UV - pos[i]) * vec2(aspect, 1.0)) / ri;
		if (k < best) { best = k; t = ti; sd = side[i]; }
	}
	// the level's own version, and inside each player's circle their own side's
	float inside = 1.0 - smoothstep(0.8, 1.05, best);
	float own = (realm == 0.0 && sd > 0.0) ? 0.0 : sd;  // (on an island only the Dark shows round a player)
	vec3 col = mix(grade(scr, realm * on), grade(scr, own * on), inside * on * step(0.5, abs(own))) + extra;
	vec4 over = vec4(0.0);
	if (count > 0) {
		if (t < 0.0) {
			float d = -t;
			float a = smoothstep(0.5, 1.2, best) * (0.32 + 0.6 * d);
			float rim = exp(-pow((best - 1.0) * 5.0, 2.0)) * 0.3 * d;
			vec3 c = mix(vec3(0.04, 0.015, 0.07), vec3(0.32, 0.1, 0.48), rim / max(a + rim, 0.001));
			over = vec4(c, clamp(a + rim, 0.0, 0.94));
		} else {
			float dusk = smoothstep(0.75, 1.7, best) * 0.2 * (1.0 - t);
			float glow = (1.0 - smoothstep(0.0, 1.0, best)) * 0.1 * t + exp(-pow((best - 1.0) * 4.0, 2.0)) * 0.14 * t;
			over = glow > dusk ? vec4(1.0, 0.86, 0.5, glow) : vec4(0.05, 0.035, 0.07, dusk);
		}
	}
	COLOR = vec4(mix(col, over.rgb, over.a), 1.0);
}
"""

static var _glow := {}     # slot -> light earned (or dark taken) on top of their soul's rest: lasting, the dark fading
static var _hurt := {}     # slot -> a hit's moment of dark (fading fast)
static var _seen := {}     # slot -> {place: true}: where they've been in this level or island (EXPLORE)
static var dark_bubble := {}  # slot -> true: out of lives, in a dark bubble at a chapel (MapBubbles)
static var _shader: Shader

var points: Callable      # () -> Array of [slot, screen position (pixels; Vector2.INF: off the screen)]
var realm := 0.0          # the level's version here: -1 Dark, 1 Light, 0 none (an island)
var theme_dark := false   # its art's dark already (a cave, a castle...)
var _mat: ShaderMaterial
var _rect: ColorRect


static func hurt(slot: int) -> void:
	_hurt[slot] = maxf(minf(float(_hurt.get(slot, 0.0)), 0.0) - HURT, -1.5)


static func lift(slot: int, amount: float) -> void:
	_glow[slot] = clampf(float(_glow.get(slot, 0.0)) + amount, GLOW_MIN, GLOW_MAX)


## An enemy beaten by `slot` (-1: no one in particular).
static func kill(slot: int) -> void:
	if slot >= 0:
		lift(slot, KILL)


## A boss beaten: everyone's lit.
static func boss(slots: Array) -> void:
	for s: int in slots:
		lift(s, BOSS)


static func lost_life(slot: int) -> void:
	lift(slot, -LOST_LIFE)


static func sin(slot: int) -> void:
	_glow[slot] = clampf(minf(float(_glow.get(slot, 0.0)), 0.0) - SIN, GLOW_MIN, GLOW_MAX)


## `slot` is at `place` (a coarse square of the level or island): somewhere new, a little brighter.
static func explore(slot: int, place: Vector2i) -> void:
	var seen: Dictionary = _seen.get(slot, {})
	if not seen.has(place):
		seen[place] = true
		_seen[slot] = seen
		if seen.size() > 1:  # (not where they came in)
			lift(slot, EXPLORE)


## A coin's worth (a bigger handful, a little more; never a lot at once).
static func coins(slot: int, n: int) -> void:
	if n > 0:
		lift(slot, clampf(0.025 * sqrt(float(n)), 0.025, 0.2))


## Which side they're on (-1 the Dark: a burden, or out of lives in a dark bubble; 1 the Light): the look round them.
static func side(slot: int) -> float:
	if dark_bubble.has(slot) and Session.lives_of(slot) <= 0:
		return -1.0
	return -1.0 if MapFaith.soul(slot) < 0.0 else 1.0


## Where they stand now (-1 the Dark .. 1 the Light): their soul's side, how deep in it their deeds of late put them.
static func level(slot: int) -> float:
	if dark_bubble.has(slot) and Session.lives_of(slot) <= 0:
		return -1.0
	var rest := MapFaith.soul(slot)
	if MapFaith.current != null and MapFaith.current.judgment != null and MapFaith.current.judgment.chained.has(slot):
		return rest  # (chained before the throne)
	var v := rest + float(_glow.get(slot, 0.0)) + float(_hurt.get(slot, 0.0))
	if rest < 0.0:
		return clampf(v, -1.0, -SIDE)
	return clampf(v, -0.6 if _hurt.has(slot) else SIDE, 1.0)  # (a hit can dim even the Light a moment)


func _init(p_points: Callable) -> void:
	points = p_points
	_init_seen()
	layer = 9  # (over the stage and its vignette, under the HUD)
	name = "SoulLight"
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var r := ColorRect.new()
	_rect = r
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	r.material = _mat
	add_child(r)


func _init_seen() -> void:
	_seen.clear()  # (a new level or island: everywhere's new again)


func _process(delta: float) -> void:
	for slot in _hurt.keys():
		var h := minf(float(_hurt[slot]) + HURT_FADE * delta, 0.0)
		if h == 0.0:
			_hurt.erase(slot)
		else:
			_hurt[slot] = h
	for slot in _glow.keys():
		var g := float(_glow[slot])
		_glow[slot] = minf(g + DAWN * delta * (3.0 if g < 0.0 else 1.0), GLOW_MAX) if g < GLOW_MAX else g  # (the dark fades faster)
	var size := get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var pos := PackedVector2Array()
	var tone := PackedFloat32Array()
	var sides := PackedFloat32Array()
	for pt: Array in points.call():
		var at: Vector2 = pt[1]
		if pos.size() >= MAX or not at.is_finite():
			continue
		pos.append(at / size)
		tone.append(level(int(pt[0])))
		sides.append(side(int(pt[0])))
	var n := pos.size()
	_rect.visible = n > 0 or realm != 0.0
	pos.resize(MAX)
	tone.resize(MAX)
	sides.resize(MAX)
	_mat.set_shader_parameter(&"side", sides)
	_mat.set_shader_parameter(&"realm", realm)
	_mat.set_shader_parameter(&"theme_dark", 1.0 if theme_dark else 0.0)
	_mat.set_shader_parameter(&"on", 1.0 if Session.settings.get("lighting", true) else 0.6)
	_mat.set_shader_parameter(&"count", n)
	_mat.set_shader_parameter(&"pos", pos)
	_mat.set_shader_parameter(&"tone", tone)
	_mat.set_shader_parameter(&"aspect", size.x / size.y)
