class_name MapCrosshair extends Node3D

## A simple crosshair in 3D for each player holding a power-up that shoots (MapWeapons.aim_point): a ring
## ahead of them where the shot goes, snapping onto the enemy it would help itself toward (turning red).
## Presentation only: it reads the sim, never changes it.

const SIZE := 0.7
const EASE := 18.0

var world: Node3D
var _marks: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []


func _init(p_world: Node3D) -> void:
	world = p_world
	name = "MapCrosshair"


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(SIZE, SIZE)
	var shader := Shader.new()
	shader.code = SHADER
	for slot in Session.MAX_PLAYERS:
		var m := MeshInstance3D.new()
		m.name = "P%dCrosshair" % (slot + 1)
		m.mesh = quad
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = shader
		m.material_override = mat
		m.visible = false
		add_child(m)
		_marks.append(m)
		_mats.append(mat)


func _process(delta: float) -> void:
	for m in _marks:
		m.set_meta(&"used", false)
	var weapons: MapWeapons = world.get("weapons")
	if weapons != null and not bool(world.get("_paused")) and not bool(world.get("_leaving")):
		var players: Array[MapPlayer] = world.get("players")
		for p in players:
			if p.slot < 0 or p.slot >= _marks.size() or p.is_queued_for_deletion() or not p.visible:
				continue
			if p._is_bot():
				continue
			var carry: MapCarry = world.get("carry")
			var aim := carry.aim_point(p) if carry != null and (p.held_item >= 0 or p.pet_held != null) else weapons.aim_point(p)
			if aim.is_empty():
				continue
			var m := _marks[p.slot]
			var to: Vector3 = aim.at
			m.global_position = to if not m.visible else m.global_position.lerp(to, 1.0 - exp(-EASE * delta))
			var mat := _mats[p.slot]
			var tint := Color(1.0, 0.25, 0.2) if aim.locked else Session.look_color(p.color).lightened(0.35)
			mat.set_shader_parameter(&"tint", tint)
			mat.set_shader_parameter(&"locked", 1.0 if aim.locked else 0.0)
			m.scale = Vector3.ONE * (0.85 if aim.locked else 1.0)
			m.visible = true
			m.set_meta(&"used", true)
	for m in _marks:
		if not bool(m.get_meta(&"used", false)):
			m.visible = false


const SHADER := """
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float locked = 0.0;
void vertex() {
	// a billboard: always faces the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float ring = smoothstep(0.08, 0.0, abs(r - 0.72));
	float gap = step(0.22, min(abs(q.x), abs(q.y)));  // the ring broken at the four ticks
	ring *= mix(gap, 1.0, locked);
	float tick = step(abs(q.x), 0.06) * step(0.35, abs(q.y)) * step(abs(q.y), 0.95)
		+ step(abs(q.y), 0.06) * step(0.35, abs(q.x)) * step(abs(q.x), 0.95);
	float dot_ = smoothstep(0.13, 0.08, r);
	float a = clamp(ring + tick + dot_, 0.0, 1.0);
	if (a < 0.05) discard;
	ALBEDO = tint.rgb;
	ALPHA = a * 0.95;
}
"""
