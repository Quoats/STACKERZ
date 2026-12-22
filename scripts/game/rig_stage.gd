class_name RigStage extends SubViewport

## The level's players as live 3D figures (RigModel). Every player's rig
## stands in its own cell of this one small off-screen 3D view (one render for
## everyone), and a Sprite2D on the player's sprite shows that cell, so the
## figure is moved, flipped, spun, squashed, tinted and lit in 2D exactly like
## the sprite was. The sprite keeps playing underneath, invisible: it still
## picks the animation and frame (the rig follows it, blending between frames)
## and the hat still reads it. If the game runs slow with the rigs
## (RigModel.watch), everyone goes back to the sprites.

const CELL := 256  # pixels: one level frame (SpriteLibrary.FRAME game pixels) at double resolution
const COLS := 4
const ROWS := 4

var world: World
var _rigs: Dictionary = {}  # Player -> {rig, view, cell}
var _free: Array[int] = []
var _cam: Camera3D
var _rows := ROWS  # the rows of cells drawn: only as many as the players use (a phone's GPU draws a quarter for 1-4)


func _init(p_world: World) -> void:
	world = p_world
	name = "RigStage"
	# (posed every frame: smoothed between physics ticks, what's worn - shoes, hat, costume - trailed the body's bones)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	size = Vector2i(COLS * CELL, ROWS * CELL)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = ROWS * SpriteLibrary.FRAME  # one rig unit = one game pixel = CELL / FRAME pixels here
	cam.position = Vector3(0, 0, 500)
	cam.far = 1000.0
	add_child(cam)
	_cam = cam
	for i in COLS * ROWS:
		_free.append(i)
	RigModel.watch_start()


func _process(delta: float) -> void:
	for p: Player in _rigs.keys():
		if not is_instance_valid(p) or not world.players.has(p):
			_detach(p)
	for p in world.players:
		if not _rigs.has(p) and not _free.is_empty():
			_attach(p)
		var r: Dictionary = _rigs.get(p, {})
		if r.is_empty():
			continue
		var rig: RigModel = r.rig
		var sp := p.sprite
		if rig.color != p.color:
			rig.set_look(p.color)
		if rig.costume != p.costume:
			rig.set_costume(p.costume)
		rig.set_gear(PowerLooks.gear_of(p.powers, p.weapon()) if not p.dead else [], 0.0, "fly" if p.jet_on or p.gliding() else "idle")
		rig.pose(String(sp.animation), sp.frame, sp.frame_progress)
		var yaw := -PI * 0.5 if String(sp.animation).begins_with("dance_") else 0.0  # (a dance faces you, as on the islands)
		if not is_equal_approx(rig.rotation.y, yaw) or yaw != 0.0:
			rig.rotation.y = yaw
			rig.face_camera(rig.basis.inverse() * Vector3.BACK)
		var view: Sprite2D = r.view
		view.flip_h = sp.flip_h
		view.flip_v = sp.flip_v
		sp.self_modulate.a = 0.0
	_fit_rows()
	if RigModel.watch(delta):
		fall_back()


## The view cut to the rows of cells in use (the top ones: cells are handed out lowest first), its camera moved so
## each cell stays where it was - the same figures, fewer pixels drawn (and multisampled) every frame.
func _fit_rows() -> void:
	var top := 0
	for r: Dictionary in _rigs.values():
		top = maxi(top, int(r.cell) / COLS)
	var rows := top + 1
	if rows == _rows:
		return
	_rows = rows
	size = Vector2i(COLS * CELL, rows * CELL)
	_cam.size = rows * SpriteLibrary.FRAME
	_cam.position.y = (ROWS - rows) * SpriteLibrary.FRAME * 0.5


func _attach(p: Player) -> void:
	_free.sort()  # (the lowest cell free: the fewest rows drawn)
	var cell: int = _free.pop_front()
	var c := cell % COLS
	var r := cell / COLS
	var rig := RigModel.new(RigModel.Context.LEVEL)
	rig.level_poses = true
	var half := Vector2(COLS, ROWS) * SpriteLibrary.FRAME * 0.5
	rig.position = Vector3(c * SpriteLibrary.FRAME + 64.0 - half.x, half.y - r * SpriteLibrary.FRAME - 112.0, 0.0)
	rig.face_camera(Vector3.BACK)
	add_child(rig)
	var at := AtlasTexture.new()
	at.atlas = get_texture()
	at.region = Rect2(c * CELL, r * CELL, CELL, CELL)
	var view := Sprite2D.new()
	view.name = "RigView"
	view.texture = at
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # (drawn at half size: smooth, not every other pixel)
	view.show_behind_parent = false
	p.sprite.add_child(view)
	p.sprite.move_child(view, 0)  # under the hat
	_rigs[p] = {rig = rig, view = view, cell = cell}


func _detach(p: Player) -> void:
	var r: Dictionary = _rigs[p]
	_rigs.erase(p)
	_free.append(int(r.cell))
	(r.rig as Node).queue_free()
	if is_instance_valid(r.view):
		(r.view as Node).queue_free()
	if is_instance_valid(p):
		p.sprite.self_modulate.a = 1.0


## Back to the sprites for everyone (too slow here; or the setting changed: `quiet`, no note).
func fall_back(quiet := false) -> void:
	for p: Player in _rigs.keys():
		_detach(p)
	if world.hud != null and not quiet:
		world.hud.flash("Pixel players on: the 3D ones were slow here (Settings: Player models)", 3.0)
	queue_free()


## The figure shown for player `p` (null when it has none).
func view_of(p: Player) -> Sprite2D:
	return _rigs.get(p, {}).get("view")
