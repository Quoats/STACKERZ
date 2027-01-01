class_name InventorySearch extends Control

## The inventory's search (InventoryView.open_search), for the one player whose inventory it is: type a bit of a name and
## everything of theirs that matches is there to put on, whichever tab it's on. A keyboard just types (arrows pick, Enter
## puts it on, Esc closes); a pad types on the on-screen keys and goes up to what it found; a finger taps.
##   Pad: stick .. keys, up past the top row: the results    Jump .. type, or put it on    Back .. delete, then close
## It's only on their own machine: what they pick is done as the presses that would have got there in the menu
## (InventoryView.go_to), so it's the same for everyone online. Meanwhile their controls do nothing else (InputHub.searching).

const MOST := 15
const COLS := 3
const HOLD_MSEC := 260       # once it's closed, this long before their controls work again (Enter and Esc don't do anything else)
const TAB_WORDS := ["Power-up", "Colour", "Hat", "Costume", "Trail", "Pet"]

var view: InventoryView
var device := 0
var found: Array[Dictionary] = []  # {tab, k, name, key, mine, score}
var sel := 0
var in_results := false
var _all: Array[Dictionary] = []
var _card: PanelContainer
var _grid: GridContainer
var _none: Label
var _say: Label
var _pills: Array[Dictionary] = []
var _keys: NameEditor
var _hub := InputHub.new()
var _axis := Vector2i.ZERO
var _hold := 0.0
var _typed := ""
var _blocked: Array[int] = []
var _worn_sig := 0
var _typing: bool            # a keyboard: the box has the focus


func _init(p_view: InventoryView, p_device: int) -> void:
	view = p_view
	device = p_device
	name = "InventorySearch"
	_typing = Bindings.is_keyboard(device)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_list_all()
	_build()
	_look("")


func _ready() -> void:
	_blocked.assign([InputHub.KB_A, InputHub.KB_B, device] if _typing else [device])
	if _typing:
		_blocked.append_array(KeyboardBridge.present())
	for d in _blocked:
		InputHub.chat_devices[d] = 0
	InputHub.searching = device
	InputHub.typing = device
	_hub.prime(device)  # (the press that opened it types nothing)
	InputHub.typing = -100000
	Sfx.play(&"ui_confirm")


func _exit_tree() -> void:
	for d in _blocked:
		InputHub.chat_devices[d] = Time.get_ticks_msec() + HOLD_MSEC
	if InputHub.searching == device:
		InputHub.searching = -100000


func close() -> void:
	Sfx.play(&"ui_back")
	queue_free()


# --- what there is to find -------------------------------------------------------------------------------------

func _list_all() -> void:
	var m: Variant = view.menu
	var T := MapMenus.Inventory.Tab
	var stored := Session.stored(m.slot)
	for k in stored.size():
		_add(T.POWERS, k, MapMenus.power_name(str(stored[k])), true)
	var looks: Array = m.looks()
	for k in looks.size():
		_add(T.LOOKS, k, str(looks[k].look.name), true)
	var hats: Array = m.hats()
	for k in range(1, hats.size()):
		_add(T.HATS, k, Hats.name_of(hats[k]), m.can_wear(hats[k]))
	var costumes: Array = m.costumes()
	for k in range(1, costumes.size()):
		_add(T.COSTUMES, k, m.costume_name(costumes[k]), m.owns_costume(costumes[k]))
	var trails: Array = m.trails()
	for k in range(1, trails.size()):
		_add(T.TRAILS, k, m.trail_name(trails[k]), m.owns_trail(trails[k]))
	for v: int in m.pets():
		_add(T.PETS, v, m.pet_name(v), m.owns_pet(v), str(PropModels.PETS[v][2]))


func _add(tab: int, k: int, called: String, mine: bool, also := "") -> void:
	_all.append({tab = tab, k = k, name = called, mine = mine, key = view.menu.fav_key(tab, k),
		words = (called + " " + TAB_WORDS[tab] + " " + also).to_lower()})


## How well `it` matches every word typed (0: not at all): the name's start, a word's start, somewhere in it, what it is.
static func score(it: Dictionary, typed: String) -> int:
	var total := 0
	var called := str(it.name).to_lower()
	for w in typed.to_lower().split(" ", false):
		if called.begins_with(w):
			total += 8
		elif (" " + called).contains(" " + w):
			total += 6
		elif called.contains(w):
			total += 4
		elif str(it.words).contains(w):
			total += 1
		else:
			return 0
	return total * 4 + (2 if it.mine else 0)


func _look(typed: String) -> void:
	_typed = typed.strip_edges()
	found.clear()
	if _typed == "":  # (nothing typed yet: their favourites)
		for it in _all:
			if str(it.key) != "" and Favourites.has(view.menu.driver, it.key):
				found.append(it)
	else:
		for it in _all:
			it.score = score(it, _typed)
			if int(it.score) > 0:
				found.append(it)
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.score > b.score or a.score == b.score and (a.tab < b.tab or a.tab == b.tab and a.k < b.k))
	var more := found.size() - MOST
	found.resize(mini(found.size(), MOST))
	sel = 0
	if found.is_empty():
		in_results = false
	_none.visible = found.is_empty()
	_none.text = "Nothing called \"%s\"" % _typed if _typed != "" else "Hats, costumes, trails, colours, pets and power-ups:\ntype a bit of the name"
	_say.text = "Your favourites" if _typed == "" and not found.is_empty() else ("%d more: type a little more of the name" % more if more > 0 else "")
	_show()


# --- on screen -----------------------------------------------------------------------------------------------

func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	_card = PanelContainer.new()
	_card.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, Session.color_of(view.menu.slot), 5, 24, 24))
	_card.theme = UiSkin.lobby_theme()
	center.add_child(_card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_card.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(PetGlyph.new("find", InventoryView.FIND, 44))
	var title := UiKit.text(40, InventoryView.FIND.lightened(0.3), "Search your things")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	var shut := PetCard.pill("wave", PetCard.BYE, "Close", 22, 26)
	head.add_child(shut.box)
	view._on_tap(shut.box, close)
	var area := VBoxContainer.new()
	area.custom_minimum_size = Vector2(1020, 5 * 62)  # (the same size however many it finds)
	area.add_theme_constant_override("separation", 8)
	col.add_child(area)
	_say = UiKit.text(20, UiKit.SUB_COLOR)
	_say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_grid = GridContainer.new()
	_grid.columns = COLS
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 8)
	area.add_child(_grid)
	_none = UiKit.text(26, UiKit.SUB_COLOR)
	_none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_none.size_flags_vertical = SIZE_EXPAND_FILL
	area.add_child(_none)
	area.add_child(_say)
	for i in MOST:
		var p := PetCard.pill("paw", Color("#5a6a98"), "", 20, 4)
		(p.glyph as Control).visible = false
		var row := (p.label as Label).get_parent() as HBoxContainer
		var pic := Hud._icon(null, 42)
		pic.size_flags_vertical = SIZE_SHRINK_CENTER
		pic.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(pic)
		row.move_child(pic, 0)
		p.pic = pic
		(p.label as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		(p.label as Label).size_flags_horizontal = SIZE_EXPAND_FILL
		(p.box as Control).custom_minimum_size = Vector2(333, 54)
		_grid.add_child(p.box)
		view._on_tap(p.box, _tapped.bind(i))
		_pills.append(p)
	var field := {title = "", text = "", max = 24, changed = _look, done = _enter,
		help = "Type a name   Arrows: pick   Enter: put it on   Esc: close" if _typing
			else ("Tap the keys, then what you found" if TouchPad.active() else "Jump: type   Up past the keys: what it found   Back: delete, then close   Pause: put on the first")}
	if _typing:
		field.no_keys = true
	else:
		field.up = _go_up
	_keys = NameEditor.new(view.menu.slot, device, field)
	_keys.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_keys._box.placeholder_text = "Search"
	_keys.get_child(0).get_child(0).queue_free()  # (the card has the heading)
	_keys.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(_keys)
	_keys.closed.connect(func() -> void: if not _keys.has_meta(&"stay"): close())


func _show() -> void:
	for i in _pills.size():
		var p := _pills[i]
		(p.box as Control).visible = i < found.size()
		if i >= found.size():
			continue
		var it := found[i]
		var on: bool = str(it.key) != "" and Favourites.worn(view.menu.slot, it.key)
		if p.get("it") != it:
			p.it = it
			var pic: TextureRect = p.pic
			var ic := {texture = PowerLooks.icon(str(Session.stored(view.menu.slot)[it.k]))} if int(it.tab) == MapMenus.Inventory.Tab.POWERS \
				else Favourites.icon(view.menu.slot, str(it.key))
			pic.texture = ic.get("texture")
			pic.material = ic.get("material")
			pic.self_modulate = ic.get("modulate", Color.WHITE)
		(p.label as Label).text = "%s\n%s" % [it.name, TAB_WORDS[it.tab] + ("" if it.mine else ": not yours yet")
			+ ((", with you" if int(it.tab) == MapMenus.Inventory.Tab.PETS else ", on") if on else "")]
		PetCard.paint(p, Color.GOLD if on else Color("#7a8cc4"), i == sel and (in_results or _typing))
		(p.box as Control).modulate.a = 1.0 if it.mine else 0.7


# --- picking --------------------------------------------------------------------------------------------------

func _go_up() -> bool:
	if found.is_empty():
		return false
	in_results = true
	sel = (found.size() - 1) / COLS * COLS
	_show()
	Sfx.play(&"ui_move")
	return true


func _tapped(i: int) -> void:
	sel = i
	_put_on()


func _enter(_t: String) -> void:
	_keys.set_meta(&"stay", true)  # (Enter and Done put it on: the search stays open)
	_put_on()
	(func() -> void: _keys.remove_meta(&"stay")).call_deferred()


func _put_on() -> void:
	if sel < found.size():
		view.go_to(int(found[sel].tab), int(found[sel].k))
	_show()


func _step(d: Vector2i) -> void:
	if found.is_empty():
		return
	if d.y > 0 and sel + COLS >= found.size() and not _typing:  # (down off the last row: back to the keys)
		in_results = false
		_keys._mark()
	elif d.y != 0:
		sel = clampi(sel + d.y * COLS, 0, found.size() - 1)
	else:
		sel = wrapi(sel + d.x, 0, found.size())
	Sfx.play(&"ui_move")
	_show()


func _input(event: InputEvent) -> void:
	if not _typing or not (event is InputEventKey and event.pressed):
		return
	match (event as InputEventKey).keycode:
		KEY_ESCAPE:
			close()
		KEY_UP:
			_step(Vector2i.UP)
		KEY_DOWN:
			_step(Vector2i.DOWN)
		KEY_LEFT:
			_step(Vector2i.LEFT)
		KEY_RIGHT:
			_step(Vector2i.RIGHT)
		_:
			return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	DisplayLayout.fit_center(_card)
	var m: Variant = view.menu
	var sig := hash([Session.hat_of(m.slot), Session.costume_of(m.slot), Session.trail_of(m.slot), Session.color_index_of(m.slot), Session.parade.get(m.slot, [])])
	if sig != _worn_sig:
		_worn_sig = sig
		_show()
	if _typing:
		if not _keys._box.has_focus():
			_keys._box.grab_focus()
		return
	InputHub.typing = device
	var f := _hub.poll(device)
	InputHub.typing = -100000
	if not in_results:
		_keys.nav(f, delta)
		return
	var d := Vector2i(signi(roundi(f.move_x)), signi(roundi(f.move_y)))
	var go := d != Vector2i.ZERO and d != _axis
	_hold = _hold + delta if d != Vector2i.ZERO and d == _axis else 0.0
	if _hold >= NameEditor.REPEAT_WAIT:
		_hold -= NameEditor.REPEAT_EVERY
		go = true
	_axis = d
	if go:
		_step(d)
	elif f.just(InputFrame.JUMP):
		_put_on()
	elif f.just(InputFrame.BACK):
		in_results = false
		_keys._mark()
		_show()
		Sfx.play(&"ui_back")
