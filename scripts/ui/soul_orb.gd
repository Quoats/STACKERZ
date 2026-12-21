class_name SoulOrb extends Control

## A player's Light and Dark on their HUD card: a pearl that turns, live, between a deep violet dark and an orange
## sun (SoulLight.level), its colours swirling round inside it, a soft shine on top - brighter and livelier in the
## Light, slow smoke in the Dark. Presentation only.

const SHADER := """
shader_type canvas_item;
uniform float v = 0.0;      // -1 the Dark .. 1 the Light
uniform float pulse = 0.0;  // a moment's flash when it changes a lot
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float t = clamp(v * 0.5 + 0.5, 0.0, 1.0);
	float z = sqrt(1.0 - r * r);
	vec3 n = vec3(p, z);
	float speed = mix(0.35, 1.2, t);
	float ang = atan(p.y, p.x);
	float sw = sin(ang * 3.0 + r * 6.0 - TIME * speed * 2.0) * 0.5 + 0.5;
	float sw2 = sin(ang * -2.0 + z * 7.0 + TIME * speed * 1.3) * 0.5 + 0.5;
	vec3 dark_a = vec3(0.16, 0.04, 0.28), dark_b = vec3(0.45, 0.16, 0.68);
	vec3 sun_a = vec3(1.0, 0.45, 0.08), sun_b = vec3(1.0, 0.86, 0.38);
	vec3 a = mix(dark_a, sun_a, t);
	vec3 b = mix(dark_b, sun_b, t);
	vec3 col = mix(a, b, sw * 0.7 + sw2 * 0.3);
	// pearl sheen: a thin rainbow at the rim, turning
	float rim = pow(1.0 - z, 2.0);
	vec3 irid = 0.5 + 0.5 * cos(6.2831 * (rim * 1.5 + TIME * 0.15 + vec3(0.0, 0.33, 0.67)));
	col = mix(col, irid, rim * 0.35);
	// lit from the top left, a soft shine
	float diff = clamp(dot(n, normalize(vec3(-0.5, -0.6, 0.8))), 0.0, 1.0);
	col *= 0.55 + 0.6 * diff;
	float spec = pow(clamp(dot(reflect(vec3(0.0, 0.0, -1.0), n), normalize(vec3(-0.5, -0.6, 0.8))), 0.0, 1.0), 24.0);
	col += vec3(1.0, 0.97, 0.9) * spec * 0.8;
	col += mix(vec3(0.5, 0.2, 0.9), vec3(1.0, 0.8, 0.3), t) * pulse * (1.0 - r) * 0.8;
	float edge = 1.0 - smoothstep(0.92, 1.0, r);
	COLOR = vec4(col, edge);
}
"""

static var _shader: Shader
var slot := 0
var _v := 0.0
var _pulse := 0.0
var _mat: ShaderMaterial


func _init(p_slot: int, px: float) -> void:
	slot = p_slot
	custom_minimum_size = Vector2(px, px)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	material = _mat
	_v = SoulLight.level(slot)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _process(delta: float) -> void:
	var want := SoulLight.level(slot)
	if absf(want - _v) > 0.25:
		_pulse = 1.0
	_v = move_toward(_v, want, delta * 1.5)
	_pulse = maxf(_pulse - delta * 2.0, 0.0)
	_mat.set_shader_parameter(&"v", _v)
	_mat.set_shader_parameter(&"pulse", _pulse)
