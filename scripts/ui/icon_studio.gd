class_name IconStudio extends Node

## Pictures of the 3D models for the HUD and the menus, for when the "models" setting is on (RigModel.wanted()):
## each player's figure (their look, costume and hat: the cards' portraits), each pet, mount and prop
## (BossModel keys). One small offscreen stage renders them one at a time, a frame or two each, and keeps the
## pictures; until one is ready the caller shows its ink or pixel picture (icon() returns null meanwhile), and
## asks again (Hud.portrait, Hud.pet_icon...). Presentation only. Headless (the tests): nothing is rendered.

const SIZE := 384           # rendered this big, then cut down to what it draws
const FRAMES := 3            # frames a picture takes to render before it's read back

static var _inst: IconStudio
static var _cache := {}      # key -> ImageTexture
static var _queue: Array[String] = []
static var _none := {}       # keys with nothing to draw (the caller keeps its 2D picture)

var _vp: SubViewport
var _vp2: SubViewport      # the 2D stage: a player's sprite through its look and costume (the HUD's ink / pixel portraits)
var _spr2: Sprite2D
var _cam: Camera3D
var _stage: Node3D
var _busy := ""
var _stale := false        # its look changed while it was being drawn
var _wait := 0
var _subject: Node3D


## The picture for `key` ("player|<look>|<costume>|<hat>|<head?>" or "model|<BossModel key>"), or null until
## it's rendered (it's queued; ask again later).
static func icon(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	if _none.has(key):
		return null
	if DisplayServer.get_name() == "headless":
		return null
	if not _queue.has(key):
		_queue.append(key)
	_ensure()
	return null


static func player_key(look: int, costume: String, hat: int, head := true) -> String:
	return "player|%d|%s|%d|%d" % [look, costume, hat, int(head)]


static func ready(key: String) -> bool:
	return _cache.has(key)


static func clear() -> void:
	_cache.clear()
	_queue.clear()


## Look `index` changed (a saved look put on: every look of your own shares one number): its pictures are drawn afresh.
static func forget_look(index: int) -> void:
	for key: String in _cache.keys():
		if _of_look(key, index):
			_cache.erase(key)
	if _inst != null and is_instance_valid(_inst) and _of_look(_inst._busy, index):
		_inst._stale = true  # (the one being drawn now is in the old look: not kept)


static func _of_look(key: String, index: int) -> bool:
	return key.begins_with("player|%d|" % index) or key.begins_with("player2d|%d|" % index)


static func _ensure() -> void:
	if _inst != null and is_instance_valid(_inst):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_inst = IconStudio.new()
	tree.root.add_child.call_deferred(_inst)


func _ready() -> void:
	name = "IconStudio"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.size = Vector2i(SIZE, SIZE)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_4X
	add_child(_vp)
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
	_cam.fov = 26.0
	_vp.add_child(_cam)
	_vp2 = SubViewport.new()
	_vp2.size = Vector2i(PORTRAIT_PX, PORTRAIT_PX)
	_vp2.transparent_bg = true
	_vp2.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp2)
	_spr2 = Sprite2D.new()
	_spr2.centered = false
	_vp2.add_child(_spr2)


func _process(_delta: float) -> void:
	if _busy != "":
		_wait -= 1
		if _wait > 0:
			return
		var two_d := _busy.begins_with("player2d|")
		var img := (_vp2 if two_d else _vp).get_texture().get_image()
		if _stale:
			_stale = false
			img = null  # (asked for again by whoever shows it)
		if two_d:
			if img != null and not img.is_empty():
				_cache[_busy] = ImageTexture.create_from_image(img)
			_busy = ""
			_vp2.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_spr2.texture = null  # (the whole 4096 px sheet let go: 36 MB of a phone's video memory)
			_spr2.material = null
			return
		if img != null and not img.is_empty():
			if _busy.begins_with("side|"):  # (kept square on its origin: the gear's fastening point is the middle)
				img = _side(img, _busy.ends_with("|pixel"))
			elif _busy.begins_with("player|") and _busy.ends_with("|1"):
				_cache[_busy] = _bust(img)
			else:
				img = _trim(img)
				if _busy.begins_with("model|seed_") or _busy.ends_with("|edge"):  # (the islands' seeds, the top bar's
					# sprouts: a thin white edge, to read on any ground)
					img = _outline(img, 3, Color.WHITE)
			if not _cache.has(_busy):
				_cache[_busy] = ImageTexture.create_from_image(img)
		if is_instance_valid(_subject):
			_subject.queue_free()
		_subject = null
		_busy = ""
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _queue.is_empty():
		return
	var key: String = _queue.pop_front()
	if _cache.has(key):
		return
	if key.begins_with("player2d|"):
		if _portrait_2d(key):
			_busy = key
			_wait = FRAMES
			_vp2.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		else:
			_none[key] = true
		return
	_subject = _make(key)
	if _subject == null:
		_none[key] = true  # (nothing to draw: the caller keeps its 2D picture)
		return
	_stage.add_child(_subject)
	if key.begins_with("side|"):
		_side_camera()
	else:
		_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		if key.begins_with("player|") and key.ends_with("|1"):
			_frame_head(_subject)
		else:
			_frame(_subject, key.begins_with("model|seed_"))
	_busy = key
	_wait = FRAMES
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS


## Side-on (the 2D sprites' gear: "side|<model>|ink" or "|pixel"): straight from +z, orthographic, SIDE units
## across, its origin in the middle of the picture - SIDE_PX across for ink, one pixel a unit for pixel.
const SIDE := 48.0
const SIDE_PX := 192


func _side_camera() -> void:
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = SIDE
	_cam.position = Vector3(0, 0, 80)
	_cam.look_at(Vector3.ZERO, Vector3.UP)
	_cam.near = 1.0
	_cam.far = 200.0


static func _side(img: Image, pixel: bool) -> Image:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	img.resize(SIDE_PX, SIDE_PX, Image.INTERPOLATE_LANCZOS)
	if pixel:  # one pixel a game pixel, hard-edged
		img.resize(int(SIDE), int(SIDE), Image.INTERPOLATE_BILINEAR)
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				img.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0 if c.a > 0.45 else 0.0))
	return img


## A portrait, drawn with its square the bottom middle half of the picture (_frame_head): everyone's head is the same size, at the
## same height in it. What you get is that square; the texture it's cut from also has whatever of their
## hat reaches out of it (Hud.Face draws a card's with its hat poking out of the card).
static func _bust(img: Image) -> AtlasTexture:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var half := img.get_width() / 2
	var square := Rect2i(half / 2, half, half, half)
	var all := square.merge(img.get_used_rect()) if img.get_used_rect().has_area() else square
	var k := 128.0 / half
	var out := img.get_region(all)
	out.resize(roundi(all.size.x * k), roundi(all.size.y * k), Image.INTERPOLATE_LANCZOS)
	var t := AtlasTexture.new()
	t.atlas = ImageTexture.create_from_image(out)
	t.region = Rect2(Vector2(square.position - all.position) * k, Vector2(128, 128))
	t.set_meta(&"bust", true)
	return t


## What the render drew, squared up with a little room round it.
static func _trim(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return img
	var side := int(maxi(used.size.x, used.size.y) * 1.08) + 2
	var out := Image.create(side, side, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(img, used, Vector2i((side - used.size.x) / 2, side - used.size.y - (side - used.size.y) / 2))
	if side > 128:
		out.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	return out


## `img` with an edge `px` wide round what's drawn, in `col`, smooth (its alpha spread out, under the picture).
static func _outline(img: Image, px: int, col: Color) -> Image:
	var w := img.get_width()
	var h := img.get_height()
	var shape := Image.create(w, h, false, Image.FORMAT_RGBA8)  # (its silhouette in `col`)
	for y in h:
		for x in w:
			var v := img.get_pixel(x, y).a
			if v > 0.0:
				shape.set_pixel(x, y, Color(col, v))
	var out := Image.create(w + px * 2, h + px * 2, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	for dy in range(-px, px + 1):  # (stamped round a disc: native blits, quick)
		for dx in range(-px, px + 1):
			if dx * dx + dy * dy <= px * px + 1:
				out.blend_rect(shape, Rect2i(0, 0, w, h), Vector2i(px + dx, px + dy))
	out.blend_rect(img, Rect2i(0, 0, w, h), Vector2i(px, px))
	return out


## The HUD's 2D portraits ("player2d|<look>|<costume>|<ink 0/1>"): the idle frame's head and shoulders drawn
## through the players' own shader, look and costume and all, in that style - so a costume shows on the card in
## every style as it does on the player (the black ninja garb over a red player, not a red player).
const PORTRAIT_PX := 136


static func portrait_2d_key(look: int, costume: String, ink: bool) -> String:
	return "player2d|%d|%s|%d" % [look, costume, int(ink)]


func _portrait_2d(key: String) -> bool:
	var bits := key.split("|")
	if bits.size() < 4:
		return false
	var ink := bits[3] == "1"
	SpriteLibrary._force_ink = int(ink)
	var tex := SpriteLibrary.crop("idle", 0, SpriteLibrary.PORTRAIT)
	var mat := Art.copy_material(SpriteLibrary.material_for(int(bits[1]), bits[2]))
	mat.set_shader_parameter(&"ink_style", ink)
	mat.set_shader_parameter(&"look_sheet", tex.atlas)
	SpriteLibrary._force_ink = -1
	if tex == null or tex.atlas == null:
		return false
	_spr2.texture = tex
	_spr2.material = mat
	_spr2.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if ink else CanvasItem.TEXTURE_FILTER_NEAREST
	var k := float(PORTRAIT_PX) / maxf(tex.region.size.x, tex.region.size.y)
	_spr2.scale = Vector2(k, k)
	return true


func _make(key: String) -> Node3D:
	var bits := key.split("|")
	if bits[0] == "player" and bits.size() >= 5:
		if RigModel.data().is_empty():
			return null
		var rig := RigModel.new(RigModel.Context.MAP, 1.0)
		rig.set_look(int(bits[1]))
		rig.set_costume(bits[2])
		rig.set_hat(int(bits[3]))
		rig.pose("idle", 0)
		var holder := Node3D.new()
		holder.add_child(rig)
		rig.face_camera(Vector3(1, 0, 0.6))
		return holder
	if bits[0] in ["model", "side"] and bits.size() >= 2 and BossModel.has_model(bits[1]):
		var m := BossModel.new(bits[1])
		m.play("idle", 0.0)
		var holder := Node3D.new()
		holder.add_child(m)
		return holder
	return null


const BUST := 24.0      # a portrait's square is this many of the rig's units across (a head's ~12)
const BUST_HEAD := 0.5  # ...with the middle of the head this far up it


## The camera on a figure's head, from as far and at the same height whatever they wear.
func _frame_head(subject: Node3D) -> void:
	var sk := subject.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ends: PackedVector3Array = RigModel.data().frames[0]
	var h := RigModel.PART_OF.find(Costumes.HEAD) * 2
	var unit := sk.global_basis.y.length()
	var head := sk.global_transform * ((ends[h] + ends[h + 1]) * 0.5)
	var side := BUST * unit
	var dist := side / tan(deg_to_rad(_cam.fov * 0.5))  # (the picture's two squares high)
	var at := head + Vector3.UP * side * (1.0 - BUST_HEAD)
	_cam.position = at + Vector3(0.85, 0.28, 0.45).normalized() * dist
	_cam.look_at(at, Vector3.UP)
	_cam.near = maxf(dist - side * 4.0, 0.01)
	_cam.far = dist + side * 4.0


## The camera on the subject: from its front and a little to the side and above.
func _frame(subject: Node3D, left := false) -> void:
	var box := AABB()
	var first := true
	for mi in subject.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or m.skin != null:  # (a skinned mesh's own box is its rest shape, not the pose: bones below)
			continue
		var b := m.global_transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	# a skinned figure (the one-mesh rig): where its bones are posed, padded by the capsules round them
	for sk in subject.find_children("*", "Skeleton3D", true, false):
		var s := sk as Skeleton3D
		var bones := AABB()
		for i in s.get_bone_count():
			var at := s.global_transform * s.get_bone_global_pose(i).origin
			bones = AABB(at, Vector3.ZERO) if i == 0 else bones.expand(at)
		if s.get_bone_count() > 0:
			bones = bones.grow(maxf(bones.size.y, 0.01) * 0.08)
			box = bones if first else box.merge(bones)
			first = false
	if first:
		box = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	var centre := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.01)
	var dist := radius / tan(deg_to_rad(_cam.fov * 0.5)) * 1.05
	var dir := Vector3(0.85, 0.28, 0.45).normalized()  # (a three-quarter view: the models face +x)
	if left:  # (from its other side: it faces the left of the picture, front still showing)
		dir.z = -dir.z
	_cam.position = centre + dir * dist
	_cam.look_at(centre, Vector3.UP)
	_cam.near = maxf(dist - radius * 2.0, 0.01)
	_cam.far = dist + radius * 2.0
