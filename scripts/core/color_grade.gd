extends CanvasLayer

## Autoload: one colour filter over the whole finished frame (stages, the 3D
## map, menus, the HUD), drawn on the top layer. Presentation only.

const SATURATION := 1.2  # 20% more colour than the art itself

const SHADER := """
shader_type canvas_item;
render_mode blend_disabled;
uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float saturation = 1.2;
uniform float see_through = 0.0;
void fragment() {
	vec4 s = texture(screen, SCREEN_UV);
	vec3 c = s.rgb;
	float grey = dot(c, vec3(0.299, 0.587, 0.114));
	// (the frame's own alpha kept, not blended: the browser title's see-through canvas shows its video under it)
	COLOR = vec4(clamp(mix(vec3(grey), c, saturation), 0.0, 1.0), mix(1.0, s.a, see_through));
}
"""


func _ready() -> void:
	HitchLog.mark("color_grade starts")
	layer = 128  # above every scene's own layers, the HUD included
	process_mode = Node.PROCESS_MODE_ALWAYS
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("saturation", SATURATION)
	r.material = m
	_mat = m
	add_child(r)


var _mat: ShaderMaterial


## The browser title's video under the canvas: the frame's own alpha goes through (else always opaque).
func set_see_through(on: bool) -> void:
	if _mat != null:
		_mat.set_shader_parameter("see_through", 1.0 if on else 0.0)
