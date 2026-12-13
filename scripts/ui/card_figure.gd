class_name CardFigure extends TextureRect

## A lobby card's player as their live 3D figure (RigModel), in the players' art style: 3D, ink (the
## figure's ink outlines) or pixel (drawn at one pixel a game pixel, hard-edged, like the sprites).
## Not ready: side-on, idling, as the sprites stand. Readied up: they turn to face you and dance (one of
## DANCES, picked at random each time), then spin round slowly so the whole costume and hat show, and
## dance again. The figure is drawn in its own little 3D view at the size it shows on screen, so a
## card scaled up for a few players stays sharp.

const DANCES: Array[String] = ["dance_cheer", "dance_disco", "dance_shuffle", "dance_jacks"]
const TURN := 0.35   # seconds to turn round to face you
const DANCE := 2.8   # seconds of a dance
const SPIN := 6.0    # seconds for the slow turn all the way round
const VIEW_H := 72.0  # rig units from the bottom of the view to its top (the figure, a hat and raised arms)
const FEET := 3.0     # rig units of room under the feet

var _vp: SubViewport
var _cam: Camera3D
var _rig: RigModel
var _holder: Node3D
var _look := -1
var _costume := "?"
var _hat := -2
var _style := ""
var _is_ready := false
var _ready_t := 0.0
var _seed := 0
var _t := 0.0


const IDLE_YAW := -1.22  # (radians: the rig faces +x, -PI/2 faces you)

func _init() -> void:
	name = "CardFigure"
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.size = Vector2i(64, 64)
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.size = VIEW_H
	_cam.position = Vector3(0, VIEW_H * 0.5 - FEET, 300)
	_cam.near = 200.0
	_cam.far = 400.0
	_vp.add_child(_cam)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	add_child(_vp)
	texture = _vp.get_texture()


## Whether cards use these (else the sprite): not headless, and the rig is there.
static func available() -> bool:
	return DisplayServer.get_name() != "headless" and not RigModel.data().is_empty()


## Dressed as lobby slot `i` is; `ready`: readied up (the turn, the dances and the spin).
func show_player(look: int, costume: String, hat: int, ready: bool) -> void:
	var style := Styles.of("players")
	if _rig == null or style != _style:
		_style = style
		if _rig != null:
			_rig.queue_free()
		# (pixel: drawn small, so the thinner outlines of the map's figures; ink and 3D: the levels')
		_rig = RigModel.new(RigModel.Context.MAP if style == "pixel" else RigModel.Context.LEVEL, 1.0)
		_holder.add_child(_rig)
		_look = -1
		_costume = "?"
		_hat = -2
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if style == "pixel" else CanvasItem.TEXTURE_FILTER_LINEAR
		_fit_view(true)
	if look != _look or costume != _costume:
		_rig.color = look
		_rig.set_costume(costume)  # (sets the look too)
		_look = look
		_costume = costume
	if hat != _hat:
		_rig.set_hat(hat)
		_hat = hat
	if ready and not _is_ready:
		_ready_t = _t
		_seed = randi()
	_is_ready = ready


func _process(delta: float) -> void:
	_t += delta
	_fit_view(false)
	if _rig == null:
		return
	var yaw := IDLE_YAW  # (not ready: three-quarters on, both legs showing - side-on they overlapped into one)
	var anim := "idle"
	var at := _t
	if _is_ready:
		var r := _t - _ready_t
		var front := -PI * 0.5  # (the rig faces +x: this turns that toward the camera)
		if r < TURN:
			var k := r / TURN
			yaw = lerpf(IDLE_YAW, front, k * k * (3.0 - 2.0 * k))
		else:
			var c := r - TURN
			var cycle := DANCE + SPIN
			var n := int(c / cycle)
			var in_cycle := fmod(c, cycle)
			yaw = front
			if in_cycle < DANCE:
				anim = DANCES[absi(hash([_seed, n])) % DANCES.size()]
				at = in_cycle
			else:
				var k := (in_cycle - DANCE) / SPIN
				yaw = front - TAU * (k * k * (3.0 - 2.0 * k))  # (eased in and out: slow round the back)
	_rig.rotation.y = yaw
	_pose(anim, at)
	_rig.face_camera(_rig.basis.inverse() * Vector3(0, 0, 1))


func _pose(anim: String, t: float) -> void:
	var a: Array = RigModel.data().anims.get(anim, RigModel.data().anims.idle)
	var n := maxi(int(a[1]), 1)
	var f := t * float(a[2])
	var i := int(f) % n if bool(a[3]) else mini(int(f), n - 1)
	_rig.pose(anim, i, f - floorf(f))


## The view drawn at the size the figure shows on screen (pixel: one pixel a rig unit), its camera as wide
## as the box.
func _fit_view(force: bool) -> void:
	var on_screen := get_global_rect().size * get_viewport().get_final_transform().get_scale()
	if on_screen.x < 2.0 or on_screen.y < 2.0:
		return
	var h := VIEW_H if _style == "pixel" else minf(on_screen.y, 1024.0)
	var px := Vector2i(maxi(roundi(h * on_screen.x / on_screen.y), 8), maxi(roundi(h), 8))
	if px != _vp.size or force:
		_vp.size = px
	# (cheap with a crowd: small cards - lots of players - skip the smoothing; a hidden card isn't drawn)
	var msaa := Viewport.MSAA_4X if _style != "pixel" and on_screen.y >= 220.0 else Viewport.MSAA_DISABLED
	if _vp.msaa_3d != msaa:
		_vp.msaa_3d = msaa
	var mode := SubViewport.UPDATE_ALWAYS if is_visible_in_tree() else SubViewport.UPDATE_DISABLED
	if _vp.render_target_update_mode != mode:
		_vp.render_target_update_mode = mode
