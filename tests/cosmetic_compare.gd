extends Control

## Every hat and costume worn by a 2D figure (left, as the levels draw it) and the live 3D one (right, side-on at
## the same scale), to check they look like the same cosmetic. Not one of run_tests' suites: it needs drawing -
## run it in the browser build (`python tools/web_bench.py --scene=res://tests/cosmetic_compare.tscn`), arrows page.

const LOOK := 3
const HAT_VIEW := Rect2(36, 22, 56, 56)   # (the part of the 128 px frame shown: hats, the head; costumes, all)
const BODY_VIEW := Rect2(14, 2, 100, 124)
var items: Array = []     # [label, hat, costume]
var page := 0
var pages: Array = []     # [first item, count, view, zoom, columns]


func _ready() -> void:
	Session.persist = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i in Hats.count():
		items.append([Hats.id_of(i), i, ""])
	for id in Costumes.ids():
		items.append([id, -1, id])
	var hats := Hats.count()
	for k in range(0, hats, 15):
		pages.append([k, mini(15, hats - k), HAT_VIEW, 3.2, 3])
	for k in range(hats, items.size(), 9):
		pages.append([k, mini(9, items.size() - k), BODY_VIEW, 2.0, 3])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--page="):
			page = a.get_slice("=", 1).to_int()
	_show()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_RIGHT:
			page = (page + 1) % pages.size()
			_show()
		elif e.keycode == KEY_LEFT:
			page = (page - 1 + pages.size()) % pages.size()
			_show()


func _show() -> void:
	for c in get_children():
		c.queue_free()
	var bg := ColorRect.new()
	bg.color = Color(0.62, 0.78, 0.9)
	bg.size = Vector2(4000, 3000)
	add_child(bg)
	var pg: Array = pages[page]
	var view: Rect2 = pg[2]
	var z: float = pg[3]
	var cols: int = pg[4]
	var cell := view.size * z
	var title := Label.new()
	title.text = "page %d / %d  (arrows)   2D pixel, 2D ink, 3D" % [page, pages.size()]
	title.position = Vector2(8, 2)
	title.add_theme_color_override(&"font_color", Color.BLACK)
	add_child(title)
	for style in ["pixel", "ink"]:  # (each 2D style's sheets in turn: they're cached one style at a time)
		_style(style)
		for n in int(pg[1]):
			var it: Array = items[int(pg[0]) + n]
			var at := Vector2(10 + (n % cols) * (cell.x * 3 + 40), 30 + (n / cols) * (cell.y + 26))
			_two_d(at + Vector2((cell.x + 4) * (0 if style == "pixel" else 1), 0), view, z, int(it[1]), str(it[2]))
	_style("")
	for n in int(pg[1]):
		var it: Array = items[int(pg[0]) + n]
		var at := Vector2(10 + (n % cols) * (cell.x * 3 + 40), 30 + (n / cols) * (cell.y + 26))
		_three_d(at + Vector2((cell.x + 4) * 2, 0), view, z, int(it[1]), str(it[2]))
		var l := Label.new()
		l.text = str(it[0])
		l.position = at + Vector2(cell.x * 1.5 - 30, cell.y)
		l.add_theme_color_override(&"font_color", Color.BLACK)
		add_child(l)



## The players' and hats' 2D style for the cells made next ("" back to the settings').
func _style(style: String) -> void:
	for part in ["players", "hats"]:
		if style == "":
			Session.settings.erase(part + "_style")
		else:
			Session.settings[part + "_style"] = style
	SpriteLibrary.clear_cache()
	Hats.clear_cache()


func _two_d(at: Vector2, view: Rect2, z: float, hat: int, costume: String) -> void:
	var clip := Control.new()
	clip.clip_contents = true
	clip.position = at
	clip.size = view.size * z
	add_child(clip)
	var holder := Node2D.new()
	holder.position = (Vector2(64, 64) - view.position) * z
	holder.scale = Vector2.ONE * z
	clip.add_child(holder)
	var spr := AnimatedSprite2D.new()
	holder.add_child(spr)
	SpriteLibrary.dress(spr, LOOK, costume)
	spr.play(&"idle")
	spr.stop()
	spr.frame = 0
	var k := SpriteLibrary.sheet_scale()
	var split: Array = CostumeExtras2D.pieces_of(costume)
	for j in 2:
		if (split[j] as Array).is_empty():
			continue
		var e := CostumeExtras2D.new()
		e.front = j == 1
		e.show_behind_parent = j == 0
		e.pieces.assign(split[j])
		spr.add_child(e)
		e.scale = Vector2.ONE * k
		e.position = Vector2(-SpriteLibrary.FRAME * 0.5, -SpriteLibrary.FRAME * 0.5) * k
		e.show_frame(&"idle", 0, Vector2.ZERO, 0.0)
	if hat >= 0:
		var hs := Sprite2D.new()
		hs.centered = false
		hs.scale = Vector2.ONE * k
		hs.texture = Hats.texture(hat)
		hs.offset = -Hats.sprite_anchor(hat) + Hats.tweak(hat, "level")
		var h := Hats.head_2d(&"idle", 0)
		hs.position = Vector2(h.x - SpriteLibrary.FRAME * 0.5, h.y - SpriteLibrary.FRAME * 0.5) * k
		hs.rotation = deg_to_rad(h.z)
		spr.add_child(hs)


func _three_d(at: Vector2, view: Rect2, z: float, hat: int, costume: String) -> void:
	var box := SubViewportContainer.new()
	box.position = at
	box.size = view.size * z
	box.stretch = true
	add_child(box)
	var vp := SubViewport.new()
	vp.size = Vector2i(view.size * z)
	vp.transparent_bg = true
	vp.own_world_3d = true
	box.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view.size.y
	cam.position = Vector3(view.get_center().x - 64.0, 112.0 - view.get_center().y, 200)
	cam.far = 500.0
	vp.add_child(cam)
	var rig := RigModel.new(RigModel.Context.LEVEL, 1.0)
	vp.add_child(rig)
	rig.set_look(LOOK)
	rig.set_costume(costume)
	rig.set_hat(hat)
	rig.pose("idle", 0)
