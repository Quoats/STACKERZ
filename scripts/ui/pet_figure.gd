class_name PetFigure extends TextureRect

## The inventory's Pets tab on an island or in a level's 3D part: the pet under the cursor as its live 3D model
## (BossModel "pet_N"), hopping happily on the spot (a met one) or sitting idle, turning slowly so all of it shows.
## Lit and framed as IconStudio's pictures are, drawn in its own little 3D view at the size it shows on screen.
## Presentation only.

const TURN := 7.0      # seconds for one slow turn all the way round
const HOP := 0.62      # seconds a hop takes
const HOP_UP := 0.22   # how high a hop goes, of the model's height
const FOV := 26.0

var _vp: SubViewport
var _cam: Camera3D
var _stage: Node3D
var _model: BossModel
var _shown := -1
var _owned := false
var _t := 0.0
var _height := 1.0


func _init() -> void:
	name = "PetFigure"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.size = Vector2i(64, 64)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.95)
	e.ambient_light_energy = 0.75
	env.environment = e
	_vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 1.1
	_vp.add_child(sun)
	_stage = Node3D.new()
	_vp.add_child(_stage)
	_cam = Camera3D.new()
	_cam.fov = FOV
	_vp.add_child(_cam)
	add_child(_vp)
	texture = _vp.get_texture()


## Whether pet `v` can be shown so: not headless, and it has a model.
static func available(v: int) -> bool:
	return DisplayServer.get_name() != "headless" and BossModel.has_model("pet_%d" % v)


## (`stage`: how far it's grown up, for its coat: PetGrowth)
func show_pet(v: int, owned: bool, stage := 0) -> void:
	_owned = owned
	if v == _shown and _model != null:
		_model.set_coat(stage)
		return
	_shown = v
	if _model != null:
		_model.queue_free()
		_model = null
	if not BossModel.has_model("pet_%d" % v):
		return
	_model = BossModel.new("pet_%d" % v)
	_model.set_coat(stage)
	_stage.add_child(_model)
	_model.play("idle", 0.0)
	_frame()


func _ready() -> void:
	if _model != null:
		_frame()


## The camera on it, from the front a little above, with room over it for the hop.
func _frame() -> void:
	if not is_inside_tree():
		return  # (not on screen yet: once it is)
	var box := AABB()
	var first := true
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var b := m.global_transform * m.mesh.get_aabb() if m.is_inside_tree() else m.transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first:
		box = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	_height = maxf(box.size.y, 0.01)
	var centre := box.get_center() + Vector3(0, _height * HOP_UP * 0.5, 0)
	var radius := maxf(box.size.length() * 0.5, 0.01) * (1.0 + HOP_UP * 0.5)
	var dist := radius / tan(deg_to_rad(FOV * 0.5)) * 1.05
	_cam.position = centre + Vector3(0.0, 0.3, 1.0).normalized() * dist
	_cam.look_at(centre, Vector3.UP)
	_cam.near = maxf(dist - radius * 2.0, 0.01)
	_cam.far = dist + radius * 2.0


func _process(delta: float) -> void:
	_t += delta
	var on_screen := get_global_rect().size * get_viewport().get_final_transform().get_scale()
	var want := Vector2i(clampi(roundi(on_screen.x), 16, 1024), clampi(roundi(on_screen.y), 16, 1024))
	if want != _vp.size:
		_vp.size = want
	if _model == null:
		return
	_model.rotation.y = -PI * 0.5 + sin(_t * TAU / TURN) * 0.9  # (faces you, swinging round to either side)
	if _owned:  # met: hopping happily on the spot
		var k := fmod(_t, HOP) / HOP
		_model.position.y = 4.0 * k * (1.0 - k) * _height * HOP_UP
		_model.play("hop", delta)
	else:
		_model.position.y = 0.0
		_model.play("idle", delta)
