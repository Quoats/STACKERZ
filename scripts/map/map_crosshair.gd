class_name MapCrosshair extends Node3D

## A simple crosshair in 3D for each player holding a power-up that shoots (MapWeapons.aim_point): a ring
## ahead of them where the shot goes, snapping onto the enemy it would help itself toward (turning red). On a stack, it's on
## what the stack's throw is locked on to.
## Presentation only: it reads the sim, never changes it.

const SIZE := 0.84  # (its mark fills less of the square now: room round it for the outlines)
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
			var aim := {}
			if carry != null and p.held_item >= 0:
				aim = carry.aim_point(p)
			elif p.carrier != null or p.carried != null:  # (a stack: one mark, on what its throw is locked on to)
				var devices: Dictionary = world.get("_devices")
				if StackSync.person(p, devices) == p and world.get("game") == null:
					var by: MapPlayer = StackSync.thrower(p, devices)
					if by.carried != null and (MapStacking.preview(by, players).get("catcher") == null):
						var on := MapStacking.lock_of(by)
						if not on.is_empty():
							aim = {at = on.mid, locked = true}
			else:
				aim = weapons.aim_point(p)
			if aim.is_empty():
				continue
			var m := _marks[p.slot]
			var to: Vector3 = aim.at
			m.global_position = to if not m.visible else m.global_position.lerp(to, 1.0 - exp(-EASE * delta))
			var mat := _mats[p.slot]
			var tint := Session.look_color((aim.player as MapPlayer).color) if aim.get("player") != null else Color(1.0, 0.25, 0.2) if aim.locked else Session.look_color(p.color).lightened(0.35)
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
render_mode unshaded, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float locked = 0.0;
void vertex() {
	// a billboard: always faces the camera
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1));
	// in the world, hidden behind what stands in front of it: lifted a little toward the camera, so the ground
	// or the enemy it's on doesn't cut it in half
	VERTEX.z += 0.5;
}
// the mark drawn from its distance: the player's colour, then a black outline, then a thinner white one round that
float box(vec2 p, vec2 h) {
	vec2 d = abs(p) - h;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float ring = abs(r - 0.6) - 0.045;
	ring = max(ring, (0.2 - min(abs(q.x), abs(q.y))) * (1.0 - locked));  // the ring broken at the four ticks
	float tick = min(box(vec2(q.x, abs(q.y) - 0.55), vec2(0.045, 0.24)), box(vec2(abs(q.x) - 0.55, q.y), vec2(0.24, 0.045)));
	float d = min(min(ring, tick), r - 0.085);
	float aa = fwidth(d) * 0.75;
	const float BLACK = 0.055;
	const float WHITE = 0.077;  // (a thin white edge round the black)
	float fill = smoothstep(aa, -aa, d);
	float black = smoothstep(BLACK + aa, BLACK - aa, d);
	float white = smoothstep(WHITE + aa, WHITE - aa, d);
	vec3 col = mix(vec3(1.0), vec3(0.0), black);
	col = mix(col, tint.rgb, fill);
	if (white < 0.02) discard;
	ALBEDO = col;
	ALPHA = white * 0.72;  // (a little see-through: the ground shows under it)
}
"""
