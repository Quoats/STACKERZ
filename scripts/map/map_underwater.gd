class_name MapUnderwater extends Node

## Under the water on an island (the open sea, a Pool): each view whose camera is below the surface gets a
## thick blue-green depth fog (its own camera's Environment: the islands' undersides and the far distance
## fade out), and over the picture a tint, a slight wavy wobble, a shimmer of caustic light, rising bubbles
## and darker water the deeper it goes (one full-screen canvas under the HUD; splitscreen: only the parts whose
## view is under). The game sounds muffled while the main view is under. Presentation only: nothing the
## simulation reads is touched. WorldMap._process calls step() each frame.

const LAYER := 3            # (over the splitscreen composite (1), under the vignette (8) and the HUD (10))
const MAX_VIEWS := 8        # (MapSplit.MAX_VIEWS)
const EDGE := 0.04          # the camera this far under the surface counts as under (the waves bob ±0.1)
const FADE := 7.0           # how fast the look comes in and goes (per second)
const DEEP := 7.0           # this far down is the darkest (WorldMap.SEA_DEPTH)

var world: Node             # the WorldMap
var _layer: CanvasLayer
var _rect: ColorRect
var _mat: ShaderMaterial
var _k := {}                # camera instance id -> how far under it looks (0..1, eased)
var _env := {}              # camera instance id -> [its underwater Environment, the environment it had]
var _muffle := -1           # the low-pass on the Master bus (its index there), -1 none yet
var _muffled := false
var _water := Color(0.1, 0.42, 0.5)


func _init(p_world: Node) -> void:
	world = p_world
	name = "MapUnderwater"
	var m: MapData = world.get("map")
	if m != null:
		_water = water_colour(m.theme)


func _exit_tree() -> void:
	for id: int in _env:
		var cam: Camera3D = instance_from_id(id) as Camera3D if is_instance_id_valid(id) else null
		if cam != null and cam.environment == (_env[id] as Array)[0]:
			cam.environment = (_env[id] as Array)[1]
	_set_muffle(false)
	var bus := AudioServer.get_bus_index(&"Master")
	if _muffle >= 0 and bus >= 0 and _muffle < AudioServer.get_bus_effect_count(bus) \
			and AudioServer.get_bus_effect(bus, _muffle) is AudioEffectLowPassFilter:
		AudioServer.remove_bus_effect(bus, _muffle)
	_muffle = -1


## The water's colour under the surface for a theme: the sea's own tint, deeper and greener.
static func water_colour(theme: String) -> Color:
	var t := MapBuilder.water_tint(theme)
	return t.lerp(Color(0.05, 0.4, 0.45), 0.45).darkened(0.35)


## The water's surface over a point (world y), or -INF: a Pool's, or the open sea's (anything under an open
## island's sea level is in the sea, or inside the ground under it).
func surface_at(p: Vector3) -> float:
	var s := -INF
	if MapPlayer.water_hook.is_valid():
		s = float(MapPlayer.water_hook.call(p))
	if bool(world.get("open_sea")):
		s = maxf(s, float(world.get("_sea_y")))
	return s


## Is a camera (one of the views) under the water this frame?
func is_under(cam: Camera3D) -> bool:
	return cam != null and float(_k.get(cam.get_instance_id(), 0.0)) > 0.5


func any_under() -> bool:
	for id: int in _k:
		if float(_k[id]) > 0.5:
			return true
	return false


func step(dt: float) -> void:
	var views: Array = world.call("view_cameras")
	var split: MapSplit = world.get("split")
	var n := split.cells.size() if split != null and split.active else 1
	var size := get_viewport().get_visible_rect().size if is_inside_tree() else Vector2(1920, 1080)
	var cells := PackedVector4Array()  # (each view's box of the screen: x, y, right, bottom)
	var amount := PackedFloat32Array()
	var deep := PackedFloat32Array()
	var seen := {}
	var main_k := 0.0
	var shown := false
	for i in MAX_VIEWS:
		var cam: Camera3D = null
		if i < n:
			cam = (split.camera_of(i) if split != null and split.active else (views[0][0] if not views.is_empty() else null)) as Camera3D
		if cam == null or not is_instance_valid(cam):
			cells.append(Vector4(-1.0, -1.0, -1.0, -1.0))
			amount.append(0.0)
			deep.append(0.0)
			continue
		var id := cam.get_instance_id()
		var k := float(_k.get(id, 0.0))
		var cp := cam.global_position
		var top := surface_at(cp)
		var depth := top - cp.y
		if not seen.has(id):
			seen[id] = true
			k = move_toward(k, 1.0 if depth > EDGE else 0.0, dt * FADE)
			_k[id] = k
			_fog(cam, k, depth)
		var box: Rect2 = split.cells[i] if split != null and split.active else Rect2(Vector2.ZERO, size)
		cells.append(Vector4(box.position.x, box.position.y, box.end.x, box.end.y))
		amount.append(k)
		deep.append(clampf(depth / DEEP, 0.0, 1.0) if k > 0.0 else 0.0)
		if i == 0:
			main_k = k
		shown = shown or k > 0.0
	for id: int in _k.keys():  # (a view gone: its camera back as it was)
		if not seen.has(id):
			var cam: Camera3D = instance_from_id(id) as Camera3D if is_instance_id_valid(id) else null
			if cam != null:
				_fog(cam, 0.0, 0.0)
			_k.erase(id)
			if cam == null:
				_env.erase(id)
	_overlay(shown, n, cells, amount, deep, size)
	_set_muffle(main_k > 0.5)


## The camera's own Environment while it's under: the island's, with a depth fog in the water's colour that
## swallows everything a little past the players it follows (the sky too, seen up through the surface).
func _fog(cam: Camera3D, k: float, depth: float) -> void:
	var id := cam.get_instance_id()
	if k <= 0.0:
		if _env.has(id) and cam.environment == (_env[id] as Array)[0]:
			cam.environment = (_env[id] as Array)[1]
		return
	if not _env.has(id) or cam.environment != (_env[id] as Array)[0]:
		var had := cam.environment
		var base: Environment = had if had != null else (cam.get_world_3d().environment if cam.get_world_3d() != null else null)
		var env: Environment = base.duplicate() if base != null else Environment.new()
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_light_color = _water
		env.fog_light_energy = 1.0
		env.fog_sun_scatter = 0.0
		env.fog_sky_affect = 1.0
		env.fog_aerial_perspective = 0.0
		env.fog_height_density = 0.0
		env.fog_depth_curve = 0.8
		env.ssao_enabled = false  # (cheaper, and lost in the murk anyway)
		env.volumetric_fog_enabled = false
		_env[id] = [env, had]
		cam.environment = env
	var e: Environment = (_env[id] as Array)[0]
	# (it starts a little short of the players the camera follows and is solid a dozen-odd units past them)
	var near := _nearest_player(cam.global_position)
	e.fog_depth_begin = clampf(near * 0.55, 1.5, 12.0)
	e.fog_depth_end = clampf(near + 13.0 - clampf(depth, 0.0, DEEP) * 0.6, e.fog_depth_begin + 6.0, 40.0)
	e.fog_density = 0.97 * k


func _nearest_player(at: Vector3) -> float:
	var best := 14.0
	var found := false
	var ps = world.get("players")
	if ps is Array:
		for p in ps:
			if p is Node3D and is_instance_valid(p):
				var d := at.distance_to((p as Node3D).global_position)
				if not found or d < best:
					best = d
					found = true
	return minf(best, 30.0)


func _overlay(on: bool, n: int, cells: PackedVector4Array, amount: PackedFloat32Array, deep: PackedFloat32Array,
		size: Vector2) -> void:
	if not on:
		if _layer != null:
			_layer.visible = false
		return
	if _layer == null:
		_layer = CanvasLayer.new()
		_layer.layer = LAYER
		_layer.name = "Underwater"
		add_child(_layer)
		_rect = ColorRect.new()
		_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		# (a phone's browser: no screen copy for the wobble - just the tint, the light and the bubbles drawn over)
		sh.code = SHADER.replace("//DEFINES", "" if Session.phone_web() else "#define WARP")
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_rect.material = _mat
		_layer.add_child(_rect)
	_layer.visible = true
	_mat.set_shader_parameter(&"count", n)
	_mat.set_shader_parameter(&"cells", cells)
	_mat.set_shader_parameter(&"amount", amount)
	_mat.set_shader_parameter(&"deep", deep)
	_mat.set_shader_parameter(&"screen", size)
	_mat.set_shader_parameter(&"water", Vector3(_water.r, _water.g, _water.b))


## Muffled under the water: a low-pass on the Master bus, on while the main view is under. (A browser's sample
## playback skips bus effects: there it just stays clear.)
func _set_muffle(on: bool) -> void:
	if on == _muffled:
		return
	var bus := AudioServer.get_bus_index(&"Master")
	if bus < 0:
		return
	if on and (_muffle < 0 or _muffle >= AudioServer.get_bus_effect_count(bus) \
			or not AudioServer.get_bus_effect(bus, _muffle) is AudioEffectLowPassFilter):
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 900.0
		lp.resonance = 0.6
		AudioServer.add_bus_effect(bus, lp)
		_muffle = AudioServer.get_bus_effect_count(bus) - 1
	if _muffle >= 0 and _muffle < AudioServer.get_bus_effect_count(bus):
		AudioServer.set_bus_effect_enabled(bus, _muffle, on)
	_muffled = on


const SHADER := """
shader_type canvas_item;
render_mode unshaded;
//DEFINES
uniform int count = 1;
uniform vec4 cells[8];
uniform float amount[8];
uniform float deep[8];
uniform vec2 screen = vec2(1920.0, 1080.0);
uniform vec3 water = vec3(0.1, 0.42, 0.5);
#ifdef WARP
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
#endif
float caustic(vec2 q, float t) {
	float a = sin(q.x * 1.3 + sin(q.y * 1.7 + t) * 1.5 + t * 0.8);
	float b = sin(q.y * 1.1 + sin(q.x * 1.9 - t * 0.9) * 1.5 - t * 0.6);
	float v = clamp(1.0 - abs(a + b) * 0.5, 0.0, 1.0);
	return v * v * v * v * v * v;
}
float bubbles(vec2 q, float t) {
	float b = 0.0;
	float aspect = screen.x / max(screen.y, 1.0);
	for (int j = 0; j < 10; j++) {
		float fj = float(j);
		float sx = fract(sin(fj * 12.9898) * 43758.5453);
		float sp = 0.06 + 0.08 * fract(sin(fj * 78.233) * 9631.17);
		float r = 0.005 + 0.007 * fract(sin(fj * 3.71) * 1734.3);
		float y = 1.1 - fract(t * sp + sx * 3.0) * 1.3;
		vec2 c = vec2((sx + sin(t * 1.3 + fj) * 0.012) * aspect, y);
		float d = length(q - c);
		b += smoothstep(r, r * 0.6, d) * smoothstep(r * 0.2, r * 0.7, d) + smoothstep(r * 0.45, 0.0, length(q - c - vec2(-r, -r) * 0.35)) * 0.6;
	}
	return b;
}
void fragment() {
	vec2 p = SCREEN_UV * screen;
	int a = 0;
	for (int i = 0; i < 8; i++) {
		if (i >= count) break;
		if (p.x >= cells[i].x && p.y >= cells[i].y && p.x < cells[i].z && p.y < cells[i].w) { a = i; }
	}
	float k = amount[a];
	if (k <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float t = TIME;
		float dp = deep[a];
		vec2 q = vec2(SCREEN_UV.x * screen.x / max(screen.y, 1.0), SCREEN_UV.y);
		float light = caustic(q * 9.0, t * 1.1) * 0.6 + caustic(q * 5.0 + 3.1, t * 0.7) * 0.4;
		float top = 1.0 - SCREEN_UV.y * 0.7;
		vec2 v = SCREEN_UV - 0.5;
		float vig = 1.0 - dot(v, v) * 1.1;
#ifdef WARP
		vec2 wob = vec2(sin(SCREEN_UV.y * 24.0 + t * 1.7), cos(SCREEN_UV.x * 19.0 + t * 1.3)) * 0.0032;
		vec3 c = texture(screen_tex, SCREEN_UV + wob).rgb;
		float lum = dot(c, vec3(0.3, 0.55, 0.15));
		c = mix(c, water * (0.6 + lum * 1.4), 0.55);         // the water's colour over everything
		c *= mix(1.0, 0.5, dp) * vig;                          // darker deeper down, and round the edges
		c += vec3(0.55, 0.85, 0.8) * light * top * (0.22 - dp * 0.12);
		c += vec3(0.8, 0.95, 1.0) * bubbles(q, t) * 0.35;
		COLOR = vec4(c, k);
#else
		float shade = mix(1.0, 0.55, dp) * vig;
		vec3 c = water * shade + vec3(0.55, 0.85, 0.8) * light * top * 0.35;
		float bub = bubbles(q, t);
		c = mix(c, vec3(0.85, 0.97, 1.0), clamp(bub, 0.0, 1.0) * 0.6);
		COLOR = vec4(c, k * clamp(0.42 + dp * 0.2 + light * top * 0.15 + bub * 0.3, 0.0, 0.85));
#endif
	}
}
"""
