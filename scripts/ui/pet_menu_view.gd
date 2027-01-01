class_name PetMenuView extends Control

## The Pet Sanctuary's menus (PetSanctuary.PetMenu, BoxMenu) on screen: the same card as the inventory's Pets tab - the
## pet's live picture, its name, how far it's grown (PetCard) - with what you can do beside it, a picture each. The game
## shows clear behind it. The menu holds everything that matters; this only draws it. Tapping a row is the same as moving the
## cursor there and pressing Jump.
## The menu says what's in it: pet() (-1: none, its own heading then), facts() (words under the name) and
## actions() [{icon, words, colour, dim}].

const PICTURE := Vector2(330, 210)
const EVERY := 10         # ticks between looks at a menu nobody's touching

var menu: MapMenu
var host: Node
var card: PanelContainer
var rows: Array[Dictionary] = []   # (PetCard.pill)
var pet_card: PetCard
var _body: BoxContainer
var _name: Label
var _facts: Label
var _list: VBoxContainer
var _picture: PanelContainer
var _sprite: TextureRect
var _figure: PetFigure
var _line: HBoxContainer
var _line_sig := ""
var _since := EVERY
var _sel := -1
var _in := 0.0
var _t := 0.0


func _init(p_menu: MapMenu, p_host: Node) -> void:
	menu = p_menu
	host = p_host
	name = "PetMenuView"
	mouse_filter = MOUSE_FILTER_IGNORE
	var colour := Session.color_of(menu.slot)
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, colour, 5, 26, 24))
	add_child(card)
	_body = BoxContainer.new()
	_body.add_theme_constant_override("separation", 26)
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(_body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.custom_minimum_size.x = PICTURE.x + 20.0
	left.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(left)
	_picture = UiKit.card(Color(0.09, 0.1, 0.17), Color(1, 1, 1, 0.12), 2, 18, 10)
	left.add_child(_picture)
	_name = UiKit.text(36, Color.GOLD)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_name)
	_facts = UiKit.text(20, UiKit.SUB_COLOR)
	_facts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(_facts)
	pet_card = PetCard.new()
	left.add_child(pet_card)
	_list = VBoxContainer.new()
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.add_theme_constant_override("separation", 10)
	_list.custom_minimum_size.x = 380
	_list.mouse_filter = MOUSE_FILTER_IGNORE
	_body.add_child(_list)
	if pet() >= 0:
		_build_picture()
	else:
		_build_line()
	_show()


func pet() -> int:
	return int(menu.call(&"pet"))


func _build_picture() -> void:
	if PetFigure.available(pet()) and Styles.models("pets"):
		_figure = PetFigure.new()
		_figure.custom_minimum_size = PICTURE
		_picture.add_child(_figure)
		return
	_sprite = TextureRect.new()
	_sprite.custom_minimum_size = PICTURE
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.add_child(_sprite)


## The Pet Box: a big paw, and who's with you just now.
func _build_line() -> void:
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	col.custom_minimum_size = PICTURE
	col.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.add_child(col)
	var g := PetGlyph.new("paw", Color("#ff8ab8"), 104)
	g.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(g)
	_line = HBoxContainer.new()
	_line.alignment = BoxContainer.ALIGNMENT_CENTER
	_line.add_theme_constant_override("separation", 4)
	_line.mouse_filter = MOUSE_FILTER_IGNORE
	col.add_child(_line)


func fit(r: Rect2) -> void:
	if r == Rect2(position, size):
		return
	position = r.position
	size = r.size
	_body.vertical = size.y > size.x * 1.15  # (a phone held upright: one under the other)
	_place()


## As big as it fits, clear of the cards at the bottom, easing in as it opens.
func _place() -> void:
	var need := card.get_combined_minimum_size()
	card.size = need
	var room := Vector2(size.x * 0.94, maxf(size.y - 2.0 * minf(size.y * 0.13, 130.0), 160.0))
	var k := minf(minf(room.x / need.x, room.y / need.y), 1.15)
	card.pivot_offset = need * 0.5
	card.scale = Vector2.ONE * k * (0.92 + 0.08 * ease(_in, 0.35))
	card.modulate.a = _in
	card.position = ((size - need) * 0.5).round()


## Called each tick it's open: only looked at again when its player does something, or now and then.
func refresh() -> void:
	_since += 1
	if _since >= EVERY or menu.sel != _sel:
		_show()


func _show() -> void:
	_since = 0
	_sel = menu.sel
	_name.text = menu.title()
	var facts: String = menu.call(&"facts")
	_facts.text = facts
	_facts.visible = facts != ""
	var v := pet()
	var grown: bool = v >= 0 and menu.call(&"mine")
	pet_card.visible = grown
	if grown:
		pet_card.show_pet(menu.slot, v)
	var stage := PetGrowth.stage_of(menu.slot, v) if v >= 0 else 0
	if _figure != null:
		_figure.show_pet(v, true, stage)
	elif _sprite != null:
		_sprite.material = PetGrowth.coat(stage, v)
	if _line != null:
		_show_line()
	var acts: Array = menu.call(&"actions")
	while rows.size() < acts.size():
		var p := PetCard.pill("paw", Color.WHITE, "", 24, 38.0)
		_list.add_child(p.box)
		(p.box as Control).gui_input.connect(_tapped.bind(rows.size()))
		rows.append(p)
	for i in rows.size():
		var p: Dictionary = rows[i]
		(p.box as Control).visible = i < acts.size()
		if i >= acts.size():
			continue
		var a: Dictionary = acts[i]
		(p.glyph as PetGlyph).kind = a.icon
		(p.label as Label).text = a.words
		PetCard.paint(p, a.colour, i == menu.sel)
		(p.box as Control).modulate.a = 0.5 if a.get("dim", false) and i != menu.sel else 1.0
	_place()


func _show_line() -> void:
	var line: Array = Session.parade.get(menu.slot, [])
	if str(line) == _line_sig:
		return
	_line_sig = str(line)
	for c in _line.get_children():
		c.queue_free()
	for k: Variant in line:
		var t := Hud._icon(Hud.pet_icon(int(k)), 38)
		_line.add_child(t)
	if line.is_empty():
		_line.add_child(UiKit.text(20, UiKit.DIM_COLOR, "Nobody's with you yet"))


func _tapped(e: InputEvent, i: int) -> void:
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	InputHub.touch_menu(Hud.tap_device(int(host._devices.get(menu.owner_slot(), -100000))), Hud.tap_steps(i, menu.sel, 0.5, true))


func _process(delta: float) -> void:
	_t += delta
	if _in < 1.0:
		_in = minf(_in + delta * 6.0, 1.0)
		_place()
	if _sprite != null:
		var sf := Art.frames("sprout_v%d" % pet())
		if sf.has_animation(&"hop"):
			_sprite.texture = sf.get_frame_texture(&"hop", int(_t * 6.0) % sf.get_frame_count(&"hop"))
	for i in rows.size():  # (the picked one's picture bobs)
		var g: PetGlyph = rows[i].glyph
		g.pivot_offset = g.size * 0.5
		g.rotation = sin(_t * 7.0) * 0.16 if i == menu.sel else 0.0
