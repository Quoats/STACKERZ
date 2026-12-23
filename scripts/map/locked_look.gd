class_name LockedLook

## A place that isn't open yet, drawn in greys: every material on it swapped for one that keeps its shading and loses its
## colour (cover), and the colour coming back up it from the ground as it opens (rise, uncover: WorldMap's unlock scene).
## Presentation only.

const CODE := """
shader_type spatial;
render_mode diffuse_toon, specular_disabled%s;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D pic : source_color, hint_default_white, filter_linear_mipmap;
uniform bool painted = false;
uniform bool from_srgb = false;
uniform bool cut = false;
uniform float rise = -100000.0;
varying float high;
void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	vec4 t = texture(pic, UV);
	if (cut && t.a < 0.5) {
		discard;
	}
	vec3 c = tint.rgb * t.rgb;
	if (painted) {
		vec3 v = COLOR.rgb;
		if (from_srgb && !OUTPUT_IS_SRGB) {
			v = pow(v, vec3(2.2));
		}
		c *= v;
	}
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	vec3 grey = vec3(0.92, 0.95, 1.05) * (0.02 + l * 0.42);
	float up = smoothstep(rise + 0.12, rise - 0.12, high);
	ALBEDO = mix(grey, c, up);
	EMISSION = vec3(1.0, 0.86, 0.45) * exp(-abs(high - rise) * 9.0) * 0.9;
	ROUGHNESS = 0.6;
}
"""

static var _sh: Shader
static var _sh_both: Shader


static func clear_cache() -> void:
	_sh = null
	_sh_both = null


static func _shader(both: bool) -> Shader:
	if _sh == null:
		_sh = Shader.new()
		_sh.code = CODE % ""
		_sh_both = Shader.new()
		_sh_both.code = CODE % ", cull_disabled"
	return _sh_both if both else _sh


## Greys everything under `root` (and it); each material is made once however many parts share it.
static func cover(root: Node3D) -> void:
	var made := {}
	var todo: Array = [root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		if n is PlaceModels.Keeper:
			(n as Node3D).visible = false  # (nobody's in yet)
			continue
		todo.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.material_override == null or mi.has_meta(&"lit"):
			continue
		var was := mi.material_override
		if not made.has(was):
			made[was] = _greyed(was)
		if made[was] != null:
			mi.set_meta(&"lit", was)
			mi.material_override = made[was]


static func _greyed(was: Material) -> ShaderMaterial:
	var sm := was as StandardMaterial3D
	var had := was as ShaderMaterial
	if had != null and had.get_shader_parameter(&"locked") != null:  # (a world tree's bark greys itself)
		var bark := had.duplicate() as ShaderMaterial
		bark.set_shader_parameter(&"locked", 1.0)
		return bark
	if sm != null and sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and sm.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return null
	var m := ShaderMaterial.new()
	m.shader = _shader(sm != null and sm.cull_mode == BaseMaterial3D.CULL_DISABLED)
	if sm != null:
		m.set_shader_parameter(&"tint", sm.albedo_color)
		m.set_shader_parameter(&"painted", sm.vertex_color_use_as_albedo)
		m.set_shader_parameter(&"from_srgb", sm.vertex_color_is_srgb)
		m.set_shader_parameter(&"cut", sm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
		if sm.albedo_texture != null:
			m.set_shader_parameter(&"pic", sm.albedo_texture)
	else:  # (bulbs and glowing parts: painted, sRGB)
		m.set_shader_parameter(&"painted", true)
		m.set_shader_parameter(&"from_srgb", true)
	m.next_pass = was.next_pass
	return m


static func _each(root: Node3D, act: Callable) -> void:
	for n: Node in [root] + root.find_children("*", "MeshInstance3D", true, false):
		if n is MeshInstance3D and n.has_meta(&"lit"):
			act.call(n)


## Colour up to world height `y` (`k`, 0 to 1: how far along that is, for what can't tell its height).
static func rise(root: Node3D, y: float, k: float) -> void:
	_each(root, func(mi: MeshInstance3D) -> void:
		var m := mi.material_override as ShaderMaterial
		if m.get_shader_parameter(&"locked") != null:
			m.set_shader_parameter(&"locked", 1.0 - k)
		else:
			m.set_shader_parameter(&"rise", y))


static func uncover(root: Node3D) -> void:
	_each(root, func(mi: MeshInstance3D) -> void:
		mi.material_override = mi.get_meta(&"lit")
		mi.remove_meta(&"lit"))
	for k in root.find_children("Keeper*", "", true, false):
		if k is PlaceModels.Keeper:
			(k as Node3D).visible = true


## A padlock, an arm's length high: a brass body with a keyhole, a steel shackle.
static func padlock() -> Node3D:
	var root := Node3D.new()
	root.name = "Padlock"
	var brass := Color(0.72, 0.56, 0.26)
	var steel := Color(0.62, 0.64, 0.7)
	MapBuilder._part(root, MapBuilder._slab(Vector3(0.34, 0.28, 0.1)), Vector3.ZERO, brass)
	for s: float in [-1.0, 1.0]:
		MapBuilder._part(root, MapBuilder._cyl(0.05, 0.05, 0.28, 10), Vector3(0.17 * s, 0, 0), brass.darkened(0.12))
		MapBuilder._part(root, MapBuilder._cyl(0.026, 0.026, 0.14, 8), Vector3(0.105 * s, 0.2, 0), steel)
	for i in 7:  # (the shackle's bow, bead by bead)
		var a := PI * i / 6.0
		MapBuilder._part(root, MapBuilder._ball(0.03, 0.06), Vector3(cos(a) * 0.105, 0.27 + sin(a) * 0.09, 0), steel)
	MapBuilder._part(root, MapBuilder._slab(Vector3(0.36, 0.035, 0.11)), Vector3(0, 0.1, 0), brass.lightened(0.18))
	MapBuilder._part(root, MapBuilder._ball(0.04, 0.08), Vector3(0, 0.01, 0.045), Color(0.1, 0.08, 0.1))
	MapBuilder._part(root, MapBuilder._slab(Vector3(0.028, 0.09, 0.03)), Vector3(0, -0.05, 0.045), Color(0.1, 0.08, 0.1))
	MapFaith.merge_parts(root, [])
	return root
