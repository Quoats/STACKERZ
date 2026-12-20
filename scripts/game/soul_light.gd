class_name SoulLight extends CanvasLayer

## Each player's own circle of Light or Dark on the screen, round them wherever they are (a level, an island, a
## level's 3D part; each their own in splitscreen): where they stand by their deeds (MapFaith.soul: resting),
## darker for a moment when they're hurt, brighter bit by bit with each coin, find and 1-UP (fading back to rest).
## In the Dark, a shadow closes in round their circle; in the Light it's wide and golden-rimmed - and the light is
## always the greater. Presentation only: the sim never reads it.

const MAX := 24
const HURT := 0.65        # a hit: this much darker...
const HURT_FADE := 0.32   # ...fading back this much a second
const LIFT_FADE := 0.05   # brightness gained fades back this slowly
const LIFT_MAX := 0.8
const ONE_UP := 0.35
const FIND := 0.15        # a medal, a golden sprout, a green coin, a seed

const SHADER := """
shader_type canvas_item;
uniform int count = 0;
uniform vec2 pos[24];
uniform float tone[24];
uniform float aspect = 1.7778;
uniform float base_r = 0.36;
void fragment() {
	float best = 1e9;
	float t = 0.0;
	for (int i = 0; i < 24; i++) {
		if (i >= count) { break; }
		float ti = tone[i];
		float ri = base_r * (1.0 + 0.5 * max(ti, 0.0) - 0.45 * max(-ti, 0.0));
		float k = length((UV - pos[i]) * vec2(aspect, 1.0)) / ri;
		if (k < best) { best = k; t = ti; }
	}
	if (count == 0) {
		COLOR = vec4(0.0);
	} else if (t < 0.0) {
		float d = -t;
		float a = smoothstep(0.5, 1.2, best) * (0.32 + 0.6 * d);
		float rim = exp(-pow((best - 1.0) * 5.0, 2.0)) * 0.3 * d;
		vec3 c = mix(vec3(0.04, 0.015, 0.07), vec3(0.32, 0.1, 0.48), rim / max(a + rim, 0.001));
		COLOR = vec4(c, clamp(a + rim, 0.0, 0.94));
	} else {
		float dusk = smoothstep(0.75, 1.7, best) * 0.2 * (1.0 - t);
		float glow = (1.0 - smoothstep(0.0, 1.0, best)) * 0.1 * t + exp(-pow((best - 1.0) * 4.0, 2.0)) * 0.14 * t;
		COLOR = glow > dusk ? vec4(1.0, 0.86, 0.5, glow) : vec4(0.05, 0.035, 0.07, dusk);
	}
}
"""

static var _boost := {}   # slot -> what's on top of their resting light now (-1..1): a hit's dark, finds' light
static var _shader: Shader

var points: Callable      # () -> Array of [slot, screen position (pixels; Vector2.INF: off the screen)]
var _mat: ShaderMaterial


static func hurt(slot: int) -> void:
	_boost[slot] = maxf(minf(float(_boost.get(slot, 0.0)), 0.0) - HURT, -1.5)


static func lift(slot: int, amount: float) -> void:
	_boost[slot] = minf(float(_boost.get(slot, 0.0)) + amount, LIFT_MAX)


## A coin's worth (a bigger handful, a little more; never a lot at once).
static func coins(slot: int, n: int) -> void:
	if n > 0:
		lift(slot, clampf(0.025 * sqrt(float(n)), 0.025, 0.2))


## Where they stand now: their deeds' rest, and what's on top of it (-1 the Dark .. 1 the Light).
static func level(slot: int) -> float:
	return clampf(MapFaith.soul(slot) + float(_boost.get(slot, 0.0)), -1.0, 1.0)


func _init(p_points: Callable) -> void:
	points = p_points
	layer = 9  # (over the stage and its vignette, under the HUD)
	name = "SoulLight"
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	r.material = _mat
	add_child(r)


func _process(delta: float) -> void:
	for slot in _boost.keys():
		var b := float(_boost[slot])
		b = minf(b + HURT_FADE * delta, 0.0) if b < 0.0 else maxf(b - LIFT_FADE * delta, 0.0)
		if b == 0.0:
			_boost.erase(slot)
		else:
			_boost[slot] = b
	var size := get_viewport().get_visible_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var pos := PackedVector2Array()
	var tone := PackedFloat32Array()
	for pt: Array in points.call():
		var at: Vector2 = pt[1]
		if pos.size() >= MAX or not at.is_finite():
			continue
		pos.append(at / size)
		tone.append(level(int(pt[0])))
	var n := pos.size()
	pos.resize(MAX)
	tone.resize(MAX)
	_mat.set_shader_parameter(&"count", n)
	_mat.set_shader_parameter(&"pos", pos)
	_mat.set_shader_parameter(&"tone", tone)
	_mat.set_shader_parameter(&"aspect", size.x / size.y)
