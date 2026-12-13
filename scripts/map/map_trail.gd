class_name MapTrail extends Node3D

## A cosmetic trail on the world map: the same bits as in a level (Trail: the
## same art, moving, fading and coloured the same way), as billboards that face
## the camera. Paint and slime lie flat on the ground, and the afterimage is the figure's
## own billboard in the wearer's colour. Sized like the map's effects (Vfx).
## Presentation only, like the level's.

const PX := 0.02        # map metres per game pixel of a bit (the players are drawn at 0.025)
const DROP_Y := 0.75    # metres above the feet a bit is dropped (Trail.DROP_Y: the middle of the body)
## The afterimage: the map figure's billboard (like SpriteLibrary.LOOK_3D) in one colour.
const SILHOUETTE := """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D sheet : filter_nearest;
varying vec4 tint;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0), vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	tint = COLOR;
}
void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = texture(sheet, UV).a * tint.a;
}
"""

var kind := ""
var look := -1
var _style: Dictionary
var _flat := false
var _mat: ShaderMaterial
var _dots: Array = []  # [position, age, n, Sprite3D]
var _pool: Array[Sprite3D] = []
var _last := Vector3.INF
var _n := 0

static var _silhouette: ShaderMaterial


func _init(p_kind: String, p_look := -1) -> void:
	kind = p_kind
	look = p_look
	_style = Trail.style(kind)
	_flat = (Trail.info().get("kinds", {}).get(kind, {}) as Dictionary).has("top")  # paint, slime
	top_level = true
	name = "Trail"
	# (placed every frame, and a used bit jumps from the trail's end back to the wearer: smoothed between physics ticks
	# it slid across in between - a ghost bit lagging behind the trail)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _ready() -> void:
	global_transform = Transform3D.IDENTITY
	_dress()


func _dress() -> void:
	if kind == "afterimage":
		_mat = _silhouette_material()
	else:
		_mat = Vfx.sheet_material(str(Trail.info().get("path", "")), bool(_style.glow),
			look if str(_style.tint) == "look" else -1, Vfx.View.FLAT if _flat else Vfx.View.BILLBOARD)
	for d in _dots:
		(d[3] as Sprite3D).material_override = _mat


func _process(delta: float) -> void:
	var p := get_parent() as MapPlayer
	if p == null:
		return
	if p.color != look:
		look = p.color
		_dress()
	var ground := bool(_style.ground)
	var at := p.global_position + Vector3(0.0, -MapPlayer.FEET + (0.03 if ground else DROP_Y), 0.0)
	if p.visible and (not ground or p.grounded()) \
			and (_last == Vector3.INF or at.distance_to(_last) > float(_style.every) * MapPlayer.MAP_SCALE):
		_last = at
		_drop(at, p)
	var life := float(_style.life)
	var i := 0
	while i < _dots.size():
		var d: Array = _dots[i]
		d[1] += delta
		if float(d[1]) > life:
			(d[3] as Sprite3D).visible = false
			_pool.append(d[3])
			_dots.remove_at(i)
			continue
		_place(d)
		i += 1


func _drop(at: Vector3, p: MapPlayer) -> void:
	_n += 1
	var k := float(_style.spread) / 6.0 * PX
	var jitter := Vector3(float((_n * 37) % 13) - 6.0, -(float((_n * 53) % 11) - 5.0), 0.0) * k
	var s: Sprite3D = _pool.pop_back() if not _pool.is_empty() else null
	if s == null:
		s = Sprite3D.new()
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
	s.material_override = _mat
	s.visible = true
	var pos := at + jitter
	if kind == "afterimage":  # the frame the wearer is showing right now
		# (the billboard's real frame, even under a 3D figure: its sprite has blank frames then)
		s.texture = SpriteLibrary.map_frames().get_frame_texture(p.sprite.animation, p.sprite.frame)
		s.pixel_size = MapPlayer.PX
		s.scale = p.sprite.scale
		s.flip_h = p.sprite.flip_h
		pos = p.sprite.global_position
	else:
		s.texture = Trail.sheet_texture()
		s.region_enabled = true
		if _flat:
			s.axis = Vector3.AXIS_Y
			s.rotation.y = _n * 1.3
		elif bool(_style.ground):
			s.offset = Vector2(0.0, float(Trail.info().get("cell", 16)) * 0.5)  # standing on the ground
	_dots.append([pos, 0.0, _n, s])
	_place(_dots.back())


func _place(d: Array) -> void:
	var s: Sprite3D = d[3]
	var age: float = d[1]
	var n: int = d[2]
	var c := Trail.colour(_style, n) if kind != "afterimage" else Trail.afterimage_colour(look)
	c.a *= Trail.alpha(_style, age)
	s.modulate = c
	if kind == "afterimage":
		s.position = d[0]
		return
	var o := Trail.drift(_style, age, n)
	s.position = d[0] + Vector3(o.x, -o.y, 0.0) * PX
	s.pixel_size = PX * Trail.scale_at(_style, age)
	s.region_rect = Trail.region(kind, n, age, _flat)


static func _silhouette_material() -> ShaderMaterial:
	if _silhouette == null:
		var sh := Shader.new()
		sh.code = SILHOUETTE
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = sh
		var info: Dictionary = Art.atlas().get("mapchars", {})
		_silhouette.set_shader_parameter(&"sheet", load(str(info.get("sheet", ""))))
	return _silhouette
