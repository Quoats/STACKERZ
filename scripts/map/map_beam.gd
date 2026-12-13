class_name MapBeam extends Node3D

## Fast travel's "beam me up" effect on the 2.5D map (presentation only): a
## column of light standing on a spot, sparkles streaming up it (leaving) or
## raining down it (arriving), and a ring of light flashing out at its foot.
## Frees itself when done. Every piece is built here from plain meshes and
## gradients: no texture files.

const LIFE := 1.0
const HEIGHT := 9.0
const COLOR := Color(0.55, 0.95, 1.0)

var up := true          # leaving (sparkles rise) or arriving (sparkles fall)
var tint := COLOR
var _t := 0.0
var _column: MeshInstance3D
var _core: MeshInstance3D
var _ring: MeshInstance3D
var _col_mat: StandardMaterial3D
var _core_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D

static var _gradient: GradientTexture2D


## A beam at `at` (a player's feet). `leaving`: sparkles stream up into the sky.
static func spawn(parent: Node, at: Vector3, leaving: bool, color := COLOR) -> MapBeam:
	var b := MapBeam.new()
	b.up = leaving
	b.tint = Juice.beam_color(color)
	parent.add_child(b)
	b.global_position = at
	return b


func _ready() -> void:
	_col_mat = _glow(tint, 0.0)
	_column = _cylinder(0.55, _col_mat)
	_core_mat = _glow(tint.lightened(0.55), 0.0)
	_core = _cylinder(0.18, _core_mat)
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.7
	_ring.mesh = torus
	_ring_mat = _glow(tint, 0.9)
	_ring.material_override = _ring_mat
	_ring.position = Vector3(0, 0.05, 0)
	add_child(_ring)
	add_child(_sparkles())


func _process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / LIFE, 0.0, 1.0)
	# the column flashes on, holds, then thins out and fades
	var on := smoothstep(0.0, 0.15, k) * (1.0 - smoothstep(0.55, 1.0, k))
	_col_mat.albedo_color.a = 0.55 * on
	_core_mat.albedo_color.a = 0.9 * on
	var w := 1.0 + 0.25 * DetMath.sin(_t * 40.0) * on
	_column.scale = Vector3(w * (0.4 + 0.6 * on), 1, w * (0.4 + 0.6 * on))
	_core.scale = Vector3(w, 1, w)
	var r := 0.6 + 2.6 * smoothstep(0.0, 0.5, k)
	_ring.scale = Vector3(r, 1, r)
	_ring_mat.albedo_color.a = 0.9 * (1.0 - smoothstep(0.1, 0.6, k))
	if _t > LIFE + 0.6:
		queue_free()


## Unshaded and see-through. Normal blending, not additive: added light takes on
## the ground's colour (red over grass came out yellow), and each beam has to be
## its player's colour. The gradient fades the column out toward the sky.
func _glow(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(c, alpha)
	m.albedo_texture = _fade_up()
	return m


func _cylinder(radius: float, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = HEIGHT
	cyl.cap_top = false
	cyl.cap_bottom = false
	cyl.radial_segments = 20
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = Vector3(0, HEIGHT * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Bright at the foot, gone at the top (a cylinder's UVs run v = 0 at the top).
static func _fade_up() -> GradientTexture2D:
	if _gradient == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0))
		g.set_color(1, Color(1, 1, 1, 1))
		g.add_point(0.75, Color(1, 1, 1, 0.75))
		_gradient = GradientTexture2D.new()
		_gradient.gradient = g
		_gradient.fill_from = Vector2(0, 0)
		_gradient.fill_to = Vector2(0, 1)
		_gradient.width = 4
		_gradient.height = 64
	return _gradient


## Little billboard specks streaming along the column.
func _sparkles() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
	q.material = m
	p.mesh = q
	p.amount = 46
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 0.35
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.55
	p.direction = Vector3(0, 1 if up else -1, 0)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 3.5
	p.initial_velocity_max = 8.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(tint.lightened(0.6), 1))
	ramp.set_color(1, Color(tint, 0))
	ramp.add_point(0.4, Color(tint, 0.9))
	p.color_ramp = ramp
	p.position = Vector3(0, 0.5 if up else 6.5, 0)
	p.emitting = true
	return p
