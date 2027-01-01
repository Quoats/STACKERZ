class_name InventoryView extends Control

## Draws MapMenus.Inventory: the opener's things in four tabs (LB / RB).
##   Power-ups  like NSMBW's power-up screen: their stored power-ups along the
##              top, and everyone on the map below as an idle figure with what
##              they'll start the next level with. The opener stands apart
##              ("You"); everyone else shares the "Friends" row.
##   Looks / Hats / Costumes / Trails  a grid to pick from, beside a big figure
##              of the opener trying on whatever the cursor is on (walking, with
##              the trail streaming out behind it).
##   Pets       every sprout kind (the ones not met yet as dark shapes), the one
##              under the cursor hopping big beside them; up to 12 follow you.
##   Favourites everything starred on the other tabs (Run, or the star button under
##              the try-on figure; a right click on a box), to put on from here and in
##              the little inventory (Favourites). A starred box has a gold star.
## Down among the players (Power-ups), a bot you manage has a pencil on its card: picked, and it's built again with that
## bot's things in it.
## Only a view: the menu (driven by lockstep input) holds all the state, and
## the map calls refresh() every tick it's open.

const SLOT_PX := 96
const ICON_PX := 64
const SWATCH_PX := 72
const GRID_ROWS := 6  # rows of a grid shown at once: it scrolls with the cursor (every hat would be ~12)
const CHEER_TIME := 0.8  # a recipient hops for joy this long
const CROP := Rect2(26, 28, 76, 90)  # the part of a 128 px character frame the figure (and a hop) fills
const COSTUME_CROP := Rect2(48, 54, 32, 32)  # (the figure stands x 57-72, y 55-114: its head and body, square)
const PREVIEW := 3.0  # the try-on figure, times CROP
const TRAIL_WIDTH := 1.8  # on the Trails tab the try-on box is this much wider, for the trail behind it
const UNMET := Color(0.1, 0.11, 0.18)  # a pet not met yet: its dark shape
const TRAIL_SPEED := 100.0  # how fast the try-on figure seems to walk (game px/s: its trail drifts back this fast)

var menu  # MapMenus.Inventory
var _color := Color.WHITE
var _wallet: Label
const FIND := Color("#8ab8ff")
var _find: Dictionary         # the search bar (PetCard.pill)
var _find_seen := 0           # the menu's find_asked, last seen
var search: InventorySearch   # open: over the card
var _team: Dictionary         # the Looks tab's team button (PetCard.pill; its glyph's the team's shield)
var _team_icon: TextureRect
var _frame_style: StyleBoxFlat  # the try-on box, edged in the team's colour
var _tabs: Array[Label] = []
var _tab_boxes: Array[PanelContainer] = []
var _pages: Array[Control] = []
var _card: Control
var _more_up: Label
var _more_down: Label
var _first_row := {}  # tab -> the grid's top row in view
var _info: Label
var _hints: Control
var _hint_key := ""
var _anim_t := 0.0
# the power-ups page
var _slots: Array[PanelContainer] = []
var _slot_styles: Array[StyleBoxFlat] = []
var _slot_icons: Array[TextureRect] = []
var _name: Label
var _empty: Label
var _figures: Array[Dictionary] = []  # recipients() order: {slot, card, style, tex, hat, held, queued, shown, cheer, aimed}
# the try-on figure and the grids
var _preview_box: Control
var _preview: TextureRect
var _preview_hat: TextureRect
var _preview_name: Label
var _preview_mats: Dictionary = {}  # looks() index -> its material (own and saved looks)
var _preview_trail: Trail  # the trail under the cursor, behind the try-on figure
var _pet_3d: PetFigure  # ...on an island or in a level's 3D part: its live 3D model instead
var _pet_view: TextureRect  # the Pets tab: the sprout under the cursor, instead of the figure
var _grow_box: Control        # ...and under it how far it's grown (PetGrowth): stage and level, XP, what it does...
var _grow: PetCard
var _treat: Dictionary        # ...a treat for it, and making it the buddy (PetCard.pill)
var _buddy: Dictionary
var _cells: Dictionary = {}  # tab -> [{box, style, star}] (trails: also {trail, icon})
var _fav_button: PanelContainer  # under the try-on figure: star / unstar what the cursor's on
var _fav_star: TextureRect
var _fav_label: Label
var _fav_grid: GridContainer  # the Favourites tab: rebuilt when what's starred changes
var _fav_empty: Label
var _fav_keys: Array[String] = []
var _fav_shown := -1  # (-1: the Favourites grid hasn't been built yet)
var _of := -1  # whose things it was built for


func _init(p_menu) -> void:
	menu = p_menu
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	refresh()


## Built (again) for whoever's things these are now.
func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for a: Array in [_tabs, _tab_boxes, _pages, _slots, _slot_styles, _slot_icons, _figures, _fav_keys]:
		a.clear()
	for d: Dictionary in [_first_row, _cells, _preview_mats]:
		d.clear()
	_fav_shown = -1
	_preview_trail = null
	_pet_3d = null
	_pet_view = null
	search = null
	_hint_key = ""
	_last_sig = 0
	_of = menu.slot
	_color = Session.color_of(menu.slot)
	_build()


func _build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, _color, 5, 24, 26))  # (opaque: HDR shows through even 4%)
	center.add_child(card)
	_card = card
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	card.add_child(col)

	# Header: the opener's name in their colour, their wallet on the right.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	if menu.visiting():
		var badge := Hud.bot_badge(40, _color)
		badge.size_flags_vertical = SIZE_SHRINK_CENTER
		head.add_child(badge)
	var title := UiKit.text(48, _color.lightened(0.3))
	title.text = menu.title()
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	# The search: every tab at once (InventorySearch). Up from the top row, F, or a tap.
	_find = PetCard.pill("find", FIND, "Search", 24, 30.0)
	(_find.box as Control).size_flags_vertical = SIZE_SHRINK_CENTER
	(_find.label as Label).custom_minimum_size.x = 190
	head.add_child(_find.box)
	var key := "" if TouchPad.active() else _cap("grab")
	if key != "" and key != _cap("next"):
		(_find.label as Label).text = "Search  " + key
	_on_tap(_find.box, open_search)
	var gap := Control.new()
	gap.custom_minimum_size.x = 18
	head.add_child(gap)
	# the purse: as on the player cards, its coin going round gold, silver and bronze in step with theirs
	var coin := Hud._icon(Hud.coin_icon(), 54)
	coin.size_flags_vertical = SIZE_SHRINK_CENTER
	HudArt.smooth(coin)
	head.add_child(coin)
	HudGlint.over(self, coin, 0.0, true)
	_wallet = UiKit.text(36, Color.GOLD)
	head.add_child(_wallet)

	# The tabs, with LB / RB on either side.
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	col.add_child(tabs)
	tabs.add_child(_cap_label("prev"))
	for t in MapMenus.Inventory.TAB_NAMES.size():
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.LINE, 2, 12, 8))
		var l := UiKit.text(24)
		l.text = MapMenus.Inventory.TAB_NAMES[t]
		l.custom_minimum_size = Vector2(150, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		tabs.add_child(box)
		_on_tap(box, _tap_tab.bind(t))
		_tabs.append(l)
		_tab_boxes.append(box)
	tabs.add_child(_cap_label("next"))

	var body := HBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 24)
	col.add_child(body)
	_preview_box = _build_preview()
	body.add_child(_preview_box)
	var stack := VBoxContainer.new()  # (one page shows at a time)
	body.add_child(stack)
	_more_up = _more_label("^ more ^")
	stack.add_child(_more_up)
	_pages = [_build_powers(), _build_grid(MapMenus.Inventory.Tab.LOOKS), _build_grid(MapMenus.Inventory.Tab.HATS),
		_build_grid(MapMenus.Inventory.Tab.COSTUMES), _build_grid(MapMenus.Inventory.Tab.TRAILS),
		_build_grid(MapMenus.Inventory.Tab.PETS), _build_favs()]
	for pg in _pages:
		stack.add_child(pg)
	_more_down = _more_label("v more v")
	stack.add_child(_more_down)

	_info = UiKit.text(24, Color.GOLD)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.custom_minimum_size = Vector2(1100, 0)
	col.add_child(_info)
	var hint_holder := CenterContainer.new()
	col.add_child(hint_holder)
	_hints = hint_holder


func _more_label(text: String) -> Label:
	var l := UiKit.text(20, Color(1, 1, 1, 0.55))
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visible = false
	return l


## A grid tab shows GRID_ROWS rows at a time, moved along to keep the cursor in view.
func _window_grid(tab: int) -> void:
	var cells: Array = _cells.get(tab, [])
	var cols := MapMenus.Inventory.GRID_COLS
	var rows := ceili(float(cells.size()) / float(cols))
	var at := clampi(menu.sel, 0, maxi(cells.size() - 1, 0)) / cols
	var first := int(_first_row.get(tab, 0))
	if at < first:
		first = at
	elif at >= first + GRID_ROWS:
		first = at - GRID_ROWS + 1
	first = clampi(first, 0, maxi(rows - GRID_ROWS, 0))
	_first_row[tab] = first
	for k in cells.size():
		var row := k / cols
		(cells[k].box as Control).visible = row >= first and row < first + GRID_ROWS
	_more_up.visible = first > 0
	_more_down.visible = first + GRID_ROWS < rows


func _cap_label(action: String) -> Label:
	var l := UiKit.text(24, UiKit.SUB_COLOR)
	l.text = "" if TouchPad.active() else _cap(action)  # (touch: the tabs themselves are tapped)
	return l


func _build_preview() -> Control:
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 6)
	var frame := PanelContainer.new()
	_frame_style = UiKit.box(Color(0.09, 0.1, 0.17), Color(1, 1, 1, 0.12), 2, 18, 10)
	frame.add_theme_stylebox_override("panel", _frame_style)
	frame.clip_contents = true  # (the try-on trail drifts out of it)
	v.add_child(frame)
	_preview = TextureRect.new()
	_preview.custom_minimum_size = CROP.size * PREVIEW
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture = AtlasTexture.new()
	frame.add_child(_preview)
	_preview_hat = TextureRect.new()
	_preview_hat.mouse_filter = MOUSE_FILTER_IGNORE
	_preview.add_child(_preview_hat)
	_preview_name = UiKit.text(24, Color(0.9, 0.93, 1.0))
	_preview_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preview_name.custom_minimum_size = Vector2(CROP.size.x * PREVIEW, 0)
	_preview_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_preview_name)
	v.add_child(_build_growth())
	# The star button: what the cursor's on in (or out of) your favourites, for a mouse or a finger.
	var holder := CenterContainer.new()
	v.add_child(holder)
	_fav_button = PanelContainer.new()
	_fav_button.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, Color(1, 0.85, 0.3, 0.6), 2, 12, 8))
	holder.add_child(_fav_button)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	_fav_button.add_child(row)
	_fav_star = TextureRect.new()
	_fav_star.custom_minimum_size = Vector2(28, 28)
	_fav_star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fav_star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_fav_star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fav_star.mouse_filter = MOUSE_FILTER_IGNORE
	_fav_star.pivot_offset = Vector2(14, 14)
	row.add_child(_fav_star)
	_fav_label = UiKit.text(20, Color(1, 0.9, 0.55))
	_fav_label.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_fav_label)
	_on_tap(_fav_button, _tap_fav)
	# The Looks tab: which team they're on, one along at a press.
	var team_holder := CenterContainer.new()
	v.add_child(team_holder)
	_team = PetCard.pill("star", Color.WHITE, "", 20, 30.0)
	(_team.glyph as Control).visible = false
	_team_icon = Hud._icon(null, 32)
	_team_icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_team_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	var row2 := (_team.label as Label).get_parent()
	row2.add_child(_team_icon)
	row2.move_child(_team_icon, 0)
	team_holder.add_child(_team.box)
	_on_tap(_team.box, _tap_button.bind(InputFrame.SPIN))
	return v


## The try-on box's edge in their team's colour, and the Looks tab's button for the next one.
func _refresh_team() -> void:
	var team := Session.team_of(menu.slot)
	var c := Session.team_color(team)
	_frame_style.border_color = c if team > 0 else Color(1, 1, 1, 0.12)
	_frame_style.set_border_width_all(6 if team > 0 else 2)
	_frame_style.set_content_margin_all(6 if team > 0 else 10)
	_frame_style.shadow_size = 7 if team > 0 else 0
	_frame_style.shadow_color = Color(Session.team_edge(c) if c.get_luminance() < 0.2 else c, 0.55)
	(_team.box as Control).visible = menu.tab == MapMenus.Inventory.Tab.LOOKS
	_team_icon.texture = UiKit.team_icon(team)
	var cap := "" if TouchPad.active() else _team_cap()
	(_team.label as Label).text = ("Team: %s" % Session.team_name(team) if team > 0 else "No team") + ("   " + cap if cap != "" else "")
	PetCard.paint(_team, c.lightened(0.35) if c.get_luminance() < 0.2 else c)


## What swaps teams: Spin - a keyboard's is often its Next tab key too: then Crouch.
func _team_cap() -> String:
	return _cap("spin") if _cap("spin") != "" else _cap("crouch")


## Their own machine's: the search over the card, until they close it.
func open_search() -> void:
	if search != null or menu.stage == MapMenus.Inventory.Stage.GIVE:
		return
	var device := int(menu.map._devices.get(menu.driver, -1000))
	if device == -1000 or BotBrain.is_bot(device):
		return
	search = InventorySearch.new(self, device)
	add_child(search)
	_card.visible = false
	search.tree_exited.connect(func() -> void:
		search = null
		_card.visible = true
		_last_sig = 0)


## The Pets tab: how grown the pet under the cursor is (PetCard, as at the Pet Sanctuary), and what can be done about it.
func _build_growth() -> Control:
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 8)
	g.visible = false
	_grow_box = g
	_grow = PetCard.new()
	g.add_child(_grow)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	g.add_child(row)
	_treat = PetCard.pill("treat", PetCard.TREAT)
	_buddy = PetCard.pill("star", PetCard.BUDDY)
	row.add_child(_treat.box)
	row.add_child(_buddy.box)
	_on_tap(_treat.box, _tap_button.bind(InputFrame.POUND))
	_on_tap(_buddy.box, _tap_button.bind(InputFrame.CROUCH))
	return g


func _refresh_growth(v: int) -> void:
	var slot: int = menu.slot
	_grow.show_pet(slot, v)
	_treat.label.text = "Treat  x%d" % PetGrowth.treats_of(slot)
	_treat.box.modulate.a = 1.0 if PetGrowth.treats_of(slot) > 0 and PetGrowth.level_of(slot, v) < PetGrowth.MAX_LEVEL else 0.45
	_buddy.label.text = "Your buddy!" if PetGrowth.buddy_of(slot) == v else "Make buddy"


## A pet's level in its box's corner: pink for the buddy.
func _level_badge(cell: Dictionary, v: int) -> void:
	var owned: bool = menu.owns_pet(v)
	if not cell.has("level"):
		if not owned:
			return
		var l := UiKit.text(16)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		l.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
		l.grow_vertical = GROW_DIRECTION_BEGIN
		l.offset_left = -2
		l.offset_bottom = 5
		(cell.icon as Control).add_child(l)
		cell.level = l
	var label: Label = cell.level
	label.visible = owned
	if owned:
		label.text = str(PetGrowth.level_of(menu.slot, v))
		label.modulate = Color("#ff9ac8") if PetGrowth.buddy_of(menu.slot) == v else Color.WHITE
		var stage := PetGrowth.stage_of(menu.slot, v)
		(cell.icon as Control).material = PetGrowth.coat(stage, v)
		if stage > 0 and v != menu.sel:  # (its box in its stage's colour)
			var st: StyleBoxFlat = cell.style
			st.bg_color = PetGrowth.STAGE_COLOURS[stage].darkened(0.68)
			if not menu.following().has(v):
				st.border_color = Color(PetGrowth.STAGE_COLOURS[stage], 0.55)


func _build_powers() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	# Their stored power-ups, with the picked one's name under the row.
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	for i in Session.STORAGE_MAX:
		var slot_box := PanelContainer.new()
		slot_box.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
		var st := UiKit.box(Color(0.1, 0.11, 0.18, 0.9), Color(1, 1, 1, 0.15), 2, 14, 14)
		slot_box.add_theme_stylebox_override("panel", st)
		var icon := Hud._icon(null, ICON_PX)
		slot_box.add_child(icon)
		_on_tap(slot_box, _tap_item.bind(MapMenus.Inventory.Tab.POWERS, i))
		row.add_child(slot_box)
		_slots.append(slot_box)
		_slot_styles.append(st)
		_slot_icons.append(icon)
	_name = UiKit.text(36, Color.GOLD)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_name)
	_empty = UiKit.text(24, UiKit.SUB_COLOR)
	_empty.text = "Empty: win some at the Item Houses or buy some at the shop!"
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_empty)
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.14)
	line.custom_minimum_size = Vector2(0, 3)
	col.add_child(line)
	# Everyone on the map: you on your own, a divider, then your friends.
	var people := HBoxContainer.new()
	people.alignment = BoxContainer.ALIGNMENT_CENTER
	people.add_theme_constant_override("separation", 26)
	col.add_child(people)
	var who: Array[int] = menu.recipients()
	var px := 128 if who.size() <= 7 else 92
	people.add_child(_group("This bot" if menu.visiting() else "You", who.slice(0, 1), px, _color.lightened(0.3)))
	if who.size() > 1 or menu.can_drop_in():
		var bar := ColorRect.new()
		bar.color = Color(1, 1, 1, 0.18)
		bar.custom_minimum_size = Vector2(3, 0)
		people.add_child(bar)
		var friends := _group("You and the others" if menu.visiting() else "Friends", who.slice(1), px, Color(0.75, 0.85, 1.0))
		if menu.can_drop_in():  # drop in: an empty card for a new controller
			(friends.get_child(1) as HBoxContainer).add_child(_join_card(px))
		people.add_child(friends)
	return col


## Looks, hats or trails: a grid of little boxes.
func _build_grid(tab: int) -> Control:
	var grid := GridContainer.new()
	grid.columns = MapMenus.Inventory.GRID_COLS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var cells: Array = []
	var items: Array = menu.looks() if tab == MapMenus.Inventory.Tab.LOOKS \
		else (menu.hats() if tab == MapMenus.Inventory.Tab.HATS
		else (menu.costumes() if tab == MapMenus.Inventory.Tab.COSTUMES
		else (menu.trails() if tab == MapMenus.Inventory.Tab.TRAILS else menu.pets())))
	for k in items.size():
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(SWATCH_PX, SWATCH_PX)
		var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 10, 4)
		box.add_theme_stylebox_override("panel", st)
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = MOUSE_FILTER_IGNORE
		var cell := {box = box, style = st}
		if tab == MapMenus.Inventory.Tab.LOOKS:
			var it: Dictionary = items[k]
			t.texture = SpriteLibrary.crop("idle", 0, SpriteLibrary.PORTRAIT)
			t.material = SpriteLibrary.material_for(int(it.preset)) if it.has("preset") else _look_material(k)
		elif tab == MapMenus.Inventory.Tab.TRAILS and items[k] != "":
			cell.trail = items[k]
			cell.icon = t
			_trail_icon(t, str(items[k]))
		elif tab == MapMenus.Inventory.Tab.COSTUMES and items[k] != "":
			# the opener in the costume, close up: head and body filling the box (its patterns big enough to see)
			t.texture = SpriteLibrary.crop("idle", 0, COSTUME_CROP)
			t.material = SpriteLibrary.material_for(Session.color_index_of(menu.slot), str(items[k]))
		elif tab == MapMenus.Inventory.Tab.PETS:
			# (on an island or in a level's 3D part the pets' 3D pictures, in a 2D level their sprites: as they're seen there)
			t.texture = Hud.pet_icon(int(items[k])) if _three_d() else Hud.sprite_icon("sprout_v%d" % int(items[k]))
			cell.icon = t  # (dark until met: _refresh_pets)
		elif tab == MapMenus.Inventory.Tab.HATS and int(items[k]) >= 0:
			t.texture = Hats.texture(int(items[k]))
		else:  # no hat, no trail
			cell.trail = ""
			var none := UiKit.text(24, Color(1, 1, 1, 0.6))
			none.text = "none"
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			box.add_child(none)
		box.add_child(t)
		cell.star = _star_badge(t)
		_on_tap(box, _tap_item.bind(tab, k))
		_on_right_click(box, _tap_star_item.bind(tab, k))
		grid.add_child(box)
		cells.append(cell)
	_cells[tab] = cells
	return grid


## The gold star in a box's corner (shown on a favourite: _refresh_stars).
func _star_badge(on: Control) -> TextureRect:
	var star := TextureRect.new()
	star.texture = Favourites.star()
	star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	star.mouse_filter = MOUSE_FILTER_IGNORE
	star.anchor_left = 1.0
	star.anchor_right = 1.0
	star.offset_left = -22
	star.offset_right = 6
	star.offset_top = -8
	star.offset_bottom = 20
	star.pivot_offset = Vector2(14, 14)
	star.visible = false
	on.add_child(star)
	return star


## The Favourites tab: a grid of everything starred (filled in by _refresh_favs), or how to star things.
func _build_favs() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_fav_grid = GridContainer.new()
	_fav_grid.columns = MapMenus.Inventory.GRID_COLS
	_fav_grid.add_theme_constant_override("h_separation", 8)
	_fav_grid.add_theme_constant_override("v_separation", 8)
	v.add_child(_fav_grid)
	_fav_empty = UiKit.text(24, UiKit.SUB_COLOR)
	_fav_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fav_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fav_empty.custom_minimum_size = Vector2((SWATCH_PX + 8) * MapMenus.Inventory.GRID_COLS, 0)
	v.add_child(_fav_empty)
	_cells[MapMenus.Inventory.Tab.FAVS] = []
	return v


func _rebuild_favs() -> void:
	_fav_keys = menu.favs()
	for c in _fav_grid.get_children():
		_fav_grid.remove_child(c)
		c.queue_free()
	var cells: Array = []
	for k in _fav_keys.size():
		var key: String = _fav_keys[k]
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(SWATCH_PX, SWATCH_PX)
		var st := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 10, 4)
		box.add_theme_stylebox_override("panel", st)
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		t.mouse_filter = MOUSE_FILTER_IGNORE
		var ic := Favourites.icon(menu.slot, key)
		t.texture = ic.get("texture")
		t.material = ic.get("material")
		t.modulate = ic.get("modulate", Color.WHITE)
		if Favourites.kind_of(key) == "pet" and _three_d():
			t.texture = Hud.pet_icon(int(Favourites.id_of(key)))
		box.add_child(t)
		var star := _star_badge(t)
		star.visible = true
		_on_tap(box, _tap_item.bind(MapMenus.Inventory.Tab.FAVS, k))
		_on_right_click(box, _tap_star_item.bind(MapMenus.Inventory.Tab.FAVS, k))
		_fav_grid.add_child(box)
		cells.append({box = box, style = st, star = star, key = key})
	_cells[MapMenus.Inventory.Tab.FAVS] = cells
	_fav_shown = _fav_keys.size()
	var how := "tap the star under the figure" if TouchPad.active() else ("press %s or right-click a box" % _cap("run"))
	_fav_empty.text = "No favourites yet!\nOn the Looks, Hats, Costumes, Trails or Pets tab, %s to star it. It shows up here and in the little inventory, to put on in one press." % how
	_fav_empty.visible = _fav_keys.is_empty()


## A trail's little picture: its bit (animated in _process), coloured as it's worn.
func _trail_icon(t: TextureRect, kind: String) -> void:
	var st := Trail.style(kind)
	var look := Session.color_index_of(menu.slot)
	if kind == "afterimage":  # you, as a shadow in your colour
		t.texture = SpriteLibrary.crop("run", 2, CROP)
		t.material = Trail.silhouette_material()
		t.modulate = Trail.afterimage_colour(look)
		return
	t.texture = Trail.icon(kind)
	t.modulate = Trail.colour(st, 0)
	t.material = Vfx.sheet_material("", bool(st.glow), look if str(st.tint) == "look" else -1, Vfx.View.CANVAS)


func _look_material(k: int) -> ShaderMaterial:
	if not _preview_mats.has(k):
		_preview_mats[k] = SpriteLibrary.look_material(menu.looks()[k].look)
	return _preview_mats[k]


func _group(heading: String, slots: Array, px: int, color: Color) -> VBoxContainer:
	var g := VBoxContainer.new()
	g.add_theme_constant_override("separation", 6)
	var l := UiKit.section(heading, 24)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	g.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	g.add_child(row)
	for s in slots:
		row.add_child(_figure(int(s), px))
	return g


## The Friends row's empty card: press A / Start on another controller to join.
func _join_card(px: int) -> PanelContainer:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(Color(0.08, 0.09, 0.14, 0.9), Color(1, 1, 1, 0.25), 2, 16, 10))
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(v)
	var plus := UiKit.text(48, Color(1, 1, 1, 0.55))
	plus.text = "+"
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.custom_minimum_size = Vector2(px, px * 0.6)
	v.add_child(plus)
	var l := UiKit.text(20, UiKit.SUB_COLOR)
	l.text = "Join: press\nA / Start"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return card


func _figure(slot: int, px: int) -> PanelContainer:
	var c: Color = Session.color_of(slot)
	var card := PanelContainer.new()
	var st := UiKit.box(Color(0.1, 0.11, 0.18, 0.9), c.darkened(0.15), 3, 16, 10)
	card.add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 2)
	card.add_child(v)
	var held := Hud._icon(null, 40)  # the power-up about to go to them
	v.add_child(held)
	var tex := TextureRect.new()
	tex.custom_minimum_size = Vector2(px, px)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.mouse_filter = MOUSE_FILTER_IGNORE
	tex.texture = AtlasTexture.new()  # pointed at the current frame, cropped to the figure
	v.add_child(tex)
	var hat := TextureRect.new()
	hat.mouse_filter = MOUSE_FILTER_IGNORE
	tex.add_child(hat)
	var tag := UiKit.text(24, c.lightened(0.3))
	tag.text = "You" if menu.visiting() and slot == menu.driver else Session.tag_of(slot)  # (their name, or P1)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tag)
	var queued := HBoxContainer.new()  # what they start the next level with
	queued.alignment = BoxContainer.ALIGNMENT_CENTER
	queued.add_theme_constant_override("separation", 2)
	queued.custom_minimum_size = Vector2(0, 26)
	v.add_child(queued)
	_on_tap(card, _tap_give.bind(slot))
	if slot != menu.slot and menu.may_change(slot):  # (a bot of yours: its things are yours to sort out)
		var over := Control.new()
		over.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(over)
		var pen := MenuGlyph.new("pencil" if slot != menu.driver else "bag", Color("#8ab8ff"), 32.0)
		pen.set_anchors_preset(PRESET_TOP_RIGHT)
		pen.offset_left = -30.0
		pen.offset_right = 2.0
		pen.offset_top = -2.0
		pen.offset_bottom = 30.0
		over.add_child(pen)
	_figures.append({slot = slot, card = card, style = st, tex = tex, hat = hat, held = held, queued = queued,
		shown = -1, cheer = 0.0, aimed = false, base = c.darkened(0.15)})
	return card


var _last_sig := 0  # what the page showed last time (the map calls refresh() every tick)


func refresh() -> void:
	var tab: int = menu.tab
	var slot: int = menu.slot
	if slot != _of:
		_rebuild()
	if int(menu.find_asked) != _find_seen:
		_find_seen = menu.find_asked
		open_search()
	var sig := [tab, menu.sel, Session.coins_of(slot), Session.hat_of(slot), Session.color_index_of(slot),
		menu.bar, Session.team_of(slot), Session.costume_of(slot), Session.trail_of(slot), Session.owned_of(slot).hash(), Session.stored(slot).size(),
		(Session.parade.get(slot, []) as Array).size(), _color, menu.get("stage"), menu.get("target"), Session.queued(slot).size(),
		menu.people, menu.person].hash()
	if sig == _last_sig:
		return  # (nothing it shows has changed: redrawing every cell every tick is what made it lag)
	_last_sig = sig
	_wallet.text = str(Session.coins_of(menu.slot))
	PetCard.paint(_find, FIND, menu.bar)
	_refresh_team()
	for t in _tabs.size():
		var on := t == tab
		_tabs[t].add_theme_color_override("font_color", Color.GOLD if on else Color(0.75, 0.8, 0.95))
		var st := _tab_boxes[t].get_theme_stylebox("panel") as StyleBoxFlat
		st.bg_color = Color(_color.darkened(0.55), 0.95) if on else Color(0.1, 0.11, 0.18)
		st.border_color = _color.lightened(0.2) if on else Color(1, 1, 1, 0.15)
		st.set_border_width_all(4 if on else 2)
	for i in _pages.size():
		_pages[i].visible = i == tab
	if tab == MapMenus.Inventory.Tab.POWERS:
		_more_up.visible = false
		_more_down.visible = false
	else:
		_window_grid(tab)
	_preview_box.visible = tab != MapMenus.Inventory.Tab.POWERS
	_preview.custom_minimum_size.x = CROP.size.x * PREVIEW * (TRAIL_WIDTH if tab == MapMenus.Inventory.Tab.TRAILS else 1.0)
	match tab:
		MapMenus.Inventory.Tab.POWERS:
			_refresh_powers()
		MapMenus.Inventory.Tab.LOOKS:
			_refresh_looks()
		MapMenus.Inventory.Tab.HATS:
			_refresh_hats()
		MapMenus.Inventory.Tab.COSTUMES:
			_refresh_costumes()
		MapMenus.Inventory.Tab.TRAILS:
			_refresh_trails()
		MapMenus.Inventory.Tab.PETS:
			_refresh_pets()
		MapMenus.Inventory.Tab.FAVS:
			_refresh_favs()
	if tab != MapMenus.Inventory.Tab.POWERS:
		_refresh_stars(tab)


## The gold stars on a tab's boxes, and the star button. One that's just been starred pops in.
func _refresh_stars(tab: int) -> void:
	var cells: Array = _cells.get(tab, [])
	for k in cells.size():
		var c: Dictionary = cells[k]
		var on := Favourites.has(menu.driver, menu.fav_key(tab, k))
		var star: TextureRect = c.star
		if on and not star.visible:
			star.visible = true
			_pop(star)
		elif not on and star.visible:
			star.visible = false
	var key: String = menu.fav_key(tab, menu.sel)
	var fav := Favourites.has(menu.driver, key)
	_fav_button.visible = key != "" and menu.owns_fav(key)
	if _fav_star.texture != Favourites.star(fav):
		_fav_star.texture = Favourites.star(fav)
		if fav:
			_pop(_fav_star)
	_fav_label.text = "Favourite!" if fav else "Favourite"


## A little pop: in from nothing, past its size and back, with a twist.
func _pop(c: Control) -> void:
	c.scale = Vector2.ZERO
	c.rotation = -0.6
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "rotation", 0.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh_favs() -> void:
	if _fav_shown < 0 or menu.favs() != _fav_keys:
		_rebuild_favs()
		_window_grid(MapMenus.Inventory.Tab.FAVS)
	var cells: Array = _cells[MapMenus.Inventory.Tab.FAVS]
	for k in cells.size():
		_mark(cells[k], k == menu.sel, Favourites.worn(menu.slot, str(cells[k].key)), false)
	if _fav_keys.is_empty():
		_preview_name.text = ""
		_info.text = ""
		_refresh_hints("Wear")
		return
	var key: String = _fav_keys[clampi(menu.sel, 0, _fav_keys.size() - 1)]
	var kind := Favourites.kind_of(key)
	_preview_name.text = "%s: %s" % [Favourites.KIND_NAMES[kind], Favourites.name_of(key)]
	var on := Favourites.worn(menu.slot, key)
	_info.text = ("Following you" if on else "Resting at home") if kind == "pet" else ("Wearing it" if on else "")
	_refresh_hints(("Send home" if on else "Bring along") if kind == "pet" else "Wear")


func _mark(cell: Dictionary, picked: bool, worn: bool, dim: bool) -> void:
	var st: StyleBoxFlat = cell.style
	st.border_color = _color.lightened(0.3) if picked else (Color.GOLD if worn else Color(1, 1, 1, 0.15))
	st.set_border_width_all(5 if picked else (3 if worn else 2))
	st.bg_color = Color(_color.darkened(0.6), 0.95) if picked else Color(0.1, 0.11, 0.18)
	(cell.box as Control).modulate = Color(1, 1, 1, 0.35) if dim else Color.WHITE


func _refresh_looks() -> void:
	var looks: Array = menu.looks()
	var cells: Array = _cells[MapMenus.Inventory.Tab.LOOKS]
	for k in cells.size():
		var it: Dictionary = looks[k]
		_mark(cells[k], k == menu.sel, menu.wearing_look(k), it.has("preset") and menu.taken_by(int(it.preset)) >= 0)
	var cur: Dictionary = looks[clampi(menu.sel, 0, looks.size() - 1)]
	var who: int = menu.taken_by(int(cur.preset)) if cur.has("preset") else -1
	var kind := "" if cur.has("preset") else (" (your look)" if cur.has("own") else " (saved here)")
	_preview_name.text = str(cur.look.name) + kind
	_info.text = ("P%d is wearing it" % (who + 1)) if who >= 0 else ("Wearing it" if menu.wearing_look(menu.sel) else "")
	if Session.team_of(menu.slot) > 0 and not Session.teams_on():
		_info.text += ("\n" if _info.text != "" else "") + "Teams are off in the game rules just now"
	_refresh_hints("Wear")


func _refresh_hats() -> void:
	var hats: Array = menu.hats()
	var cells: Array = _cells[MapMenus.Inventory.Tab.HATS]
	var worn := Session.hat_of(menu.slot)
	var wearable: Array[int] = menu.hats_had()  # (once, not once per hat)
	for k in cells.size():
		var hk := int(hats[k])
		_mark(cells[k], k == menu.sel, hk == worn, not (hk < 0 or wearable.has(hk)))
	var h := int(hats[clampi(menu.sel, 0, hats.size() - 1)])
	var can: bool = h < 0 or wearable.has(h)
	_preview_name.text = "No hat" if h < 0 else Hats.name_of(h)
	_info.text = ("Wearing it" if h == worn else "") if can else menu.how_to_get(h)
	_refresh_hints("Wear" if can else "How to get it")


func _refresh_costumes() -> void:
	var list: Array = menu.costumes()
	var cells: Array = _cells[MapMenus.Inventory.Tab.COSTUMES]
	var worn := Session.costume_of(menu.slot)
	for k in cells.size():
		_mark(cells[k], k == menu.sel, str(list[k]) == worn, not menu.owns_costume(str(list[k])))
	var c: String = list[clampi(menu.sel, 0, list.size() - 1)]
	_preview_name.text = menu.costume_name(c)
	if not menu.owns_costume(c):
		_info.text = menu.how_to_get_costume(c)
	else:
		_info.text = ("Wearing it: " if c == worn and c != "" else "") + "costumes go over your look, in the levels and on the map"
	_refresh_hints("Wear" if menu.owns_costume(c) else "How to get it")


func _refresh_pets() -> void:
	var cells: Array = _cells[MapMenus.Inventory.Tab.PETS]
	var on: Array = menu.following()
	for k in cells.size():
		_mark(cells[k], k == menu.sel, on.has(k), not menu.owns_pet(k))
		(cells[k].icon as Control).modulate = Color.WHITE if menu.owns_pet(k) else UNMET  # not met yet: just its shape
		_level_badge(cells[k], k)
	var v: int = clampi(menu.sel, 0, cells.size() - 1)
	_preview_name.text = menu.pet_name(v)
	if menu.owns_pet(v):
		_refresh_growth(v)
	if not menu.owns_pet(v):
		_info.text = Followers.how_to_meet(v)
	else:
		_info.text = "%s  -  %d / %d following you%s" % ["Following you" if on.has(v) else "Resting at home",
			on.size(), Followers.MAX_PER_PLAYER, "  (from the shop)" if Followers.shop_only(v)
			else ("  (yours from the start)" if Followers.starter(v) else "")]
		if PetGrowth.buddy_of(menu.slot) == v:
			for two in PetGrowth.helpers_of(menu.slot):
				var k2 := PetGrowth.perk_kind(two)
				_info.text += "\n+ %s's %s: %s" % [menu.pet_name(two), PetGrowth.POWER_NAMES[k2], PetGrowth.power_size(k2, PetGrowth.stage_of(menu.slot, two) + 1)]
			var pals := PetGrowth.company(Session.owned_of(menu.slot))
			if pals > 0:
				_info.text += "\nGood company: it learns %d%% faster" % (25 * pals)
	var met := PetGrowth.tally(menu.slot)
	_info.text += "\nPets met: %d / %d" % [met.x, Followers.VARIANTS]
	var at_stage := PetGrowth.stage_counts(menu.slot)
	for st in range(at_stage.size() - 1, PetGrowth.Stage.GOLDEN - 1, -1):
		if at_stage[st] > 0:
			_info.text += "   %s: %d" % [PetGrowth.STAGE_NAMES[st], at_stage[st]]
	_refresh_hints(("Send home" if on.has(v) else "Bring along") if menu.owns_pet(v)
		else ("Buy it in the shop" if Followers.shop_only(v) else "How to meet it"))


func _refresh_trails() -> void:
	var cells: Array = _cells[MapMenus.Inventory.Tab.TRAILS]
	var worn := Session.trail_of(menu.slot)
	for k in cells.size():
		var c: Dictionary = cells[k]
		_mark(c, k == menu.sel, str(c.trail) == worn, not menu.owns_trail(str(c.trail)))
	var t: String = menu.trails()[clampi(menu.sel, 0, cells.size() - 1)]
	_preview_name.text = menu.trail_name(t)
	if not menu.owns_trail(t):
		_info.text = menu.how_to_get_trail(t)
	else:
		_info.text = ("Wearing it: " if t == worn and t != "" else "") + "trails follow you in the levels and on the map"
	_refresh_hints("Wear" if menu.owns_trail(t) else "How to get it")


func _refresh_powers() -> void:
	var s := Session.stored(menu.slot)
	var giving: bool = menu.stage == MapMenus.Inventory.Stage.GIVE
	for i in _slots.size():
		var on: bool = i == menu.sel and i < s.size() and not menu.people
		_slot_icons[i].texture = PowerLooks.icon(str(s[i])) if i < s.size() else null
		var st := _slot_styles[i]
		st.bg_color = Color(_color.darkened(0.55), 0.95) if on else Color(0.1, 0.11, 0.18, 0.9)
		st.border_color = _color.lightened(0.2) if on else Color(1, 1, 1, 0.15)
		st.set_border_width_all(5 if on else 2)
		_slots[i].modulate.a = 1.0 if not giving or on else 0.4
	_empty.visible = s.is_empty()
	_name.visible = not s.is_empty()
	_name.text = MapMenus.power_name(menu.selected_kind())
	_info.text = ""
	for i in _figures.size():
		var f: Dictionary = _figures[i]
		f.aimed = giving and i == menu.target
		var on: bool = f.aimed or (menu.people and i == menu.person)
		var st: StyleBoxFlat = f.style
		st.border_color = Color.GOLD if on else f.base
		st.set_border_width_all(5 if on else 3)
		(f.card as Control).modulate.a = 1.0 if giving or menu.people else 0.8
		(f.held as TextureRect).texture = PowerLooks.icon(menu.selected_kind()) if f.aimed else null
		var q := Session.queued(int(f.slot))
		if q.size() != int(f.shown):
			if int(f.shown) >= 0 and q.size() > int(f.shown):
				f.cheer = CHEER_TIME
			f.shown = q.size()
			var box: HBoxContainer = f.queued
			for c in box.get_children():
				c.queue_free()
			for k in q.slice(-5):  # the newest few
				box.add_child(Hud._icon(PowerLooks.icon(str(k)), 24))
	if giving:
		if TouchPad.active():
			_set_hints(["Tap who gets it, tap again:", "Give", "     ", "BACK", "Back"])
		else:
			_set_hints(["< >", "Who gets it", "     ", _cap("jump"), "Give", "     ", _cap("back"), "Back"])
	elif menu.people and not TouchPad.active():
		var r: Array[int] = menu.recipients()
		var who: int = r[clampi(menu.person, 0, r.size() - 1)]
		var hints := ["< >", "Pick", "     "]
		if who != menu.slot and menu.may_change(who):
			hints.append_array([_cap("jump"), "Your things" if who == menu.driver else "%s's things" % Session.tag_of(who), "     "])
		hints.append_array([_cap("back"), _back_word()])
		_set_hints(hints)
	elif s.is_empty() and TouchPad.active():
		_set_hints([("Tap a bot to change its things" if _has_bots() else "Tap a tab to look at it"), "     ", "BACK", _back_word()])
	elif s.is_empty():
		var hints := [_cap("prev"), _cap("next"), "Tabs", "     ", _cap("back"), _back_word()]
		if _has_bots():
			hints = ["v", "Your bots", "     "] + hints
		if menu.can_drop_out() and _cap("spin") != "":
			hints.append_array(["     ", _cap("spin"), "Drop out"])
		_set_hints(hints)
	else:
		_refresh_hints("Use" if menu.recipients().size() == 1 else "Choose")


## What Back does: closes it, or goes back to whose it was opened on.
func _back_word() -> String:
	return "Close" if menu.slot == menu.home else ("Your things" if menu.home == menu.driver else "Back")


## Is there a bot here whose things they may change?
func _has_bots() -> bool:
	return (menu.recipients() as Array[int]).any(func(s: int) -> bool: return s != menu.driver and s != menu.slot and menu.may_change(s))


func _refresh_hints(use: String) -> void:
	if TouchPad.active():
		_set_hints(["Tap a box to pick it, tap again:", use, "     ", "BACK", _back_word()])
		return
	var hints := ["< >", "Pick", "     "] + ([_cap("jump"), use, "     "] if use != "" else [])
	var fav_key: String = menu.fav_key(menu.tab, menu.sel)
	if fav_key != "" and menu.owns_fav(fav_key) and _cap("run") != "":  # (only on something that can be starred)
		hints.append_array([_cap("run"), "Unfavourite" if Favourites.has(menu.driver, fav_key) else "Favourite", "     "])
	if menu.tab == MapMenus.Inventory.Tab.POWERS and _has_bots():
		hints.append_array(["v", "Your bots", "     "])
	hints.append_array([_cap("prev"), _cap("next"), "Tabs", "     ", _cap("back"), _back_word()])
	if menu.tab == MapMenus.Inventory.Tab.POWERS and menu.can_drop_out() and _cap("spin") != "":
		hints.append_array(["     ", _cap("spin"), "Drop out"])
	if menu.tab == MapMenus.Inventory.Tab.LOOKS and _team_cap() != "":
		hints.append_array(["     ", _team_cap(), "Team"])
	if menu.tab == MapMenus.Inventory.Tab.PETS and _cap("spin") != "":
		hints.append_array(["     ", _cap("spin"), "All home"])
	if menu.tab == MapMenus.Inventory.Tab.PETS and menu.owns_pet(menu.sel):
		if _cap("pound") != "":
			hints.append_array(["     ", _cap("pound"), "Treat"])
		if _cap("crouch") != "":
			hints.append_array(["     ", _cap("crouch"), "Buddy"])
	_set_hints(hints)


func _set_hints(parts: Array) -> void:
	var key := "|".join(parts)
	if key == _hint_key:
		return
	_hint_key = key
	for c in _hints.get_children():
		c.queue_free()
	_hints.add_child(Hud.hint_row(parts, 24))


## Touch: a tab or a box tapped is the same steps a pad would press (so it plays the same online), by the
## opener's own device - nothing for someone else's menu.
func _on_tap(c: Control, act: Callable) -> void:
	c.mouse_filter = MOUSE_FILTER_STOP
	c.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) 				or (e is InputEventScreenTouch and e.pressed):
			c.accept_event()
			act.call())


## A right click on a box: the cursor goes there and stars it (or unstars it).
func _on_right_click(c: Control, act: Callable) -> void:
	c.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			c.accept_event()
			act.call())


func _tap(steps: Array[Vector3]) -> void:
	var device := int(menu.map._devices.get(menu.driver, -1000))
	if device != -1000 and not steps.is_empty():
		InputHub.touch_menu(device, steps)


## To item `k` of `tab` and use it, from wherever the cursor is (the search's pick): the same presses a pad would make.
func go_to(tab: int, k: int) -> void:
	var steps: Array[Vector3] = []
	var at := int(menu.sel)
	if menu.bar:
		steps.append(Vector3(0, 1, 0))
	elif menu.people:
		steps.append(Vector3(0, -1, 0))
	if tab != int(menu.tab):
		var n_tabs := MapMenus.Inventory.TAB_NAMES.size()
		var d := wrapi(tab - int(menu.tab), 0, n_tabs)
		for i in mini(d, n_tabs - d):
			steps.append(Vector3(0, 0, InputFrame.NEXT if d <= n_tabs - d else InputFrame.PREV))
		at = int(menu._sels.get(tab, menu._start(tab)))
	if tab != MapMenus.Inventory.Tab.POWERS:
		var cols := MapMenus.Inventory.GRID_COLS
		for r in absi(k / cols - at / cols):  # (along first when it's going down to a short last row)
			steps.append(Vector3(0, signi(k / cols - at / cols), 0))
		var n := int((_cells[tab] as Array).size())
		at = clampi(at + (k / cols - at / cols) * cols, 0, n - 1)
	for c in absi(k - at):
		steps.append(Vector3(signi(k - at), 0, 0))
	steps.append(Vector3(0, 0, InputFrame.JUMP))
	_tap(steps)


func _tap_tab(t: int) -> void:
	var steps: Array[Vector3] = []
	var d := t - int(menu.tab)
	for k in absi(d):
		steps.append(Vector3(0, 0, InputFrame.NEXT if d > 0 else InputFrame.PREV))
	_tap(steps)


## A box on `tab`'s page: the cursor walks there (rows, then along); on the picked one it's used.
func _tap_item(tab: int, k: int) -> void:
	if int(menu.tab) != tab or menu.stage == MapMenus.Inventory.Stage.GIVE:
		return
	var n: int = menu.count()
	if k >= n:
		return
	var steps: Array[Vector3] = []
	if menu.people:
		steps.append(Vector3(0, -1, 0))
	var at: int = menu.sel
	if k == at and not menu.people:
		steps.append(Vector3(0, 0, InputFrame.JUMP))
	else:
		if tab != MapMenus.Inventory.Tab.POWERS:
			var cols := MapMenus.Inventory.GRID_COLS
			var dy := k / cols - at / cols
			for r in absi(dy):
				steps.append(Vector3(0, signi(dy), 0))
				at = clampi(at + signi(dy) * cols, 0, n - 1)
		for c in absi(k - at):
			steps.append(Vector3(signi(k - at), 0, 0))
	_tap(steps)


## The star button: Run, as the pad would press it.
func _tap_fav() -> void:
	_tap([Vector3(0, 0, InputFrame.RUN)] as Array[Vector3])


func _tap_button(button: int) -> void:
	_tap([Vector3(0, 0, button)] as Array[Vector3])


func _tap_star_item(tab: int, k: int) -> void:
	if int(menu.tab) != tab or k >= int(menu.count()):
		return
	var steps: Array[Vector3] = []
	var at: int = menu.sel
	var cols := MapMenus.Inventory.GRID_COLS
	var dy := k / cols - at / cols
	for r in absi(dy):
		steps.append(Vector3(0, signi(dy), 0))
		at = clampi(at + signi(dy) * cols, 0, int(menu.count()) - 1)
	for c in absi(k - at):
		steps.append(Vector3(signi(k - at), 0, 0))
	steps.append(Vector3(0, 0, InputFrame.RUN))
	_tap(steps)


## Giving a power-up: a friend's card tapped picks them; tapped again, they get it. Otherwise a bot of theirs tapped: its things.
func _tap_give(to: int) -> void:
	var r: Array[int] = menu.recipients()
	var i := r.find(to)
	if i < 0:
		return
	var steps: Array[Vector3] = []
	if menu.stage != MapMenus.Inventory.Stage.GIVE:
		if to == menu.slot or r.size() < 2:
			return
		if menu.bar:
			steps.append(Vector3(0, 1, 0))
		if not menu.people:
			steps.append(Vector3(0, 1, 0))
		for k in absi(i - int(menu.person)):
			steps.append(Vector3(signi(i - int(menu.person)), 0, 0))
		steps.append(Vector3(0, 0, InputFrame.JUMP))
		_tap(steps)
		return
	var at := clampi(int(menu.target), 0, r.size() - 1)
	if i == at:
		steps.append(Vector3(0, 0, InputFrame.JUMP))
	for k in absi(i - at):
		steps.append(Vector3(signi(i - at), 0, 0))
	_tap(steps)


## The opener's own first bind for `action` as a keycap ("[Space]", "[A]").
func _cap(action: String) -> String:
	var device := int(menu.map._devices.get(menu.driver, -1000))
	if device == -1000:  # not on this machine (online): the default pad names
		return "[%s]" % {"jump": "A", "prev": "LB", "next": "RB", "run": "X", "spin": "Y", "pound": "RT", "crouch": "LT"}.get(action, "B")
	var b := Bindings.hint_bind(device, action, true)
	return "[%s]" % Bindings.bind_name(device, b) if b >= 0 else ""


func _process(delta: float) -> void:
	_anim_t += delta
	DisplayLayout.fit_center(_card)  # (all of it on screen, a phone's too)
	var frame := int(_anim_t * 12.0) % 12
	var pulse := 0.65 + 0.35 * sin(_anim_t * 6.0)
	if menu.tab == MapMenus.Inventory.Tab.POWERS and menu.sel >= 0 and menu.sel < _slot_styles.size() \
			and menu.sel < Session.stored(menu.slot).size():
		_slot_styles[menu.sel].border_color.a = pulse
	for f in _figures:
		f.cheer = maxf(float(f.cheer) - delta, 0.0)
		var anim := &"double_jump" if float(f.cheer) > 0.0 else (&"walk" if f.aimed else &"idle")
		pose(f.tex, f.hat, anim, frame, SpriteLibrary.material_for(Session.color_index_of(int(f.slot)),
			Session.costume_of(int(f.slot))), Session.hat_of(int(f.slot)))
	if _preview_box.visible:
		# the try-on figure: the look or hat under the cursor, else what's worn
		var mat := SpriteLibrary.material_for(Session.color_index_of(menu.slot), Session.costume_of(menu.slot))
		var hat := Session.hat_of(menu.slot)
		match menu.tab:
			MapMenus.Inventory.Tab.LOOKS:
				var looks: Array = menu.looks()
				var it: Dictionary = looks[clampi(menu.sel, 0, looks.size() - 1)]
				mat = SpriteLibrary.material_for(int(it.preset)) if it.has("preset") else _look_material(menu.sel)
			MapMenus.Inventory.Tab.COSTUMES:
				var list: Array = menu.costumes()
				mat = SpriteLibrary.material_for(Session.color_index_of(menu.slot), str(list[clampi(menu.sel, 0, list.size() - 1)]))
			MapMenus.Inventory.Tab.HATS:  # (the list is "No hat", then every hat in order)
				hat = clampi(menu.sel, 0, Hats.count()) - 1
			MapMenus.Inventory.Tab.FAVS:  # the favourite under the cursor, tried on
				var key := _fav_under()
				var id := Favourites.id_of(key)
				match Favourites.kind_of(key):
					"look":
						mat = Favourites.icon(menu.slot, key).get("material", mat)
					"hat":
						hat = Hats.index_of(id)
					"costume":
						mat = SpriteLibrary.material_for(Session.color_index_of(menu.slot), id)
		var walking := _trail_under() != ""
		pose(_preview, _preview_hat, &"walk" if walking else &"idle", int(_anim_t * (12.0 if walking else 7.0)) % 12, mat, hat)
	_try_on_trail()
	_show_pet()
	if menu.tab == MapMenus.Inventory.Tab.TRAILS:  # the icons play their bits' frames
		for c: Dictionary in _cells[MapMenus.Inventory.Tab.TRAILS]:
			if c.has("icon") and str(c.trail) != "afterimage":
				var st := Trail.style(str(c.trail))
				var age := _anim_t if float(st.fps) > 0.0 else fmod(_anim_t * 0.6, float(st.life))
				((c.icon as TextureRect).texture as AtlasTexture).region = Trail.region(str(c.trail), 0, age)


## The Favourites tab: the key under the cursor ("" for none).
func _fav_under() -> String:
	if menu.tab != MapMenus.Inventory.Tab.FAVS or _fav_keys.is_empty():
		return ""
	return _fav_keys[clampi(menu.sel, 0, _fav_keys.size() - 1)]


## The trail the try-on figure shows ("" none): the Trails tab's, or a favourite trail's.
func _trail_under() -> String:
	if not _preview_box.visible:
		return ""
	if menu.tab == MapMenus.Inventory.Tab.TRAILS:
		return menu.trails()[clampi(menu.sel, 0, menu.trails().size() - 1)]
	var key := _fav_under()
	return Favourites.id_of(key) if Favourites.kind_of(key) == "trail" else ""


## On an island or in a level's 3D part (the inventory's host is the 3D map): pets are shown as their 3D models there.
func _three_d() -> bool:
	return menu != null and menu.get("map") is Node3D


## The Pets tab: the sprout under the cursor hops where the figure stands.
func _show_pet() -> void:
	var fav := _fav_under()
	var on: bool = _preview_box.visible and (menu.tab == MapMenus.Inventory.Tab.PETS or Favourites.kind_of(fav) == "pet")
	_preview.visible = not on
	_grow_box.visible = on and menu.tab == MapMenus.Inventory.Tab.PETS and menu.owns_pet(clampi(menu.sel, 0, Followers.VARIANTS - 1))
	var v: int = clampi(int(Favourites.id_of(fav)) if menu.tab == MapMenus.Inventory.Tab.FAVS else menu.sel, 0, Followers.VARIANTS - 1)
	var model := on and _three_d() and PetFigure.available(v)
	if _pet_3d != null:
		_pet_3d.visible = model
	if not on or model:
		if _pet_view != null:
			_pet_view.visible = false
		if model:
			if _pet_3d == null:
				_pet_3d = PetFigure.new()
				_pet_3d.custom_minimum_size = _preview.custom_minimum_size * Vector2(1.0, 0.7)
				_preview.get_parent().add_child(_pet_3d)
			_pet_3d.visible = true
			_pet_3d.show_pet(v, menu.owns_pet(v), PetGrowth.stage_of(menu.slot, v))
			_pet_3d.modulate = Color.WHITE if menu.owns_pet(v) else UNMET
		return
	if _pet_view == null:
		_pet_view = TextureRect.new()
		_pet_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pet_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_pet_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_pet_view.mouse_filter = MOUSE_FILTER_IGNORE
		_pet_view.custom_minimum_size = _preview.custom_minimum_size * Vector2(1.0, 0.7)
		_preview.get_parent().add_child(_pet_view)
	_pet_view.visible = true
	var sf := Art.frames("sprout_v%d" % v)
	var anim := &"hop" if menu.owns_pet(v) else &"idle"
	if sf.has_animation(anim):
		_pet_view.texture = sf.get_frame_texture(anim, int(_anim_t * 6.0) % sf.get_frame_count(anim))
	_pet_view.modulate = Color.WHITE if menu.owns_pet(v) else UNMET
	_pet_view.material = PetGrowth.coat(PetGrowth.stage_of(menu.slot, v), v)


## The trail under the cursor, streaming out behind the try-on figure as it walks.
func _try_on_trail() -> void:
	var want := _trail_under()
	if _preview_trail != null and _preview_trail.kind != want:
		_preview_trail.queue_free()
		_preview_trail = null
	if want == "":
		return
	var box: Vector2 = _preview.size
	var k := minf(box.x / CROP.size.x, box.y / CROP.size.y)
	var feet := Vector2(SpriteLibrary.FRAME * 0.5, SpriteLibrary.FRAME * 0.5 + Tuning.FEET_Y - Tuning.SPRITE_OFFSET.y) \
		- CROP.position
	if _preview_trail == null:
		_preview_trail = Trail.new(want, Session.color_index_of(menu.slot))
		_preview_trail.preview_speed = TRAIL_SPEED
		_preview_trail.z_index = 0  # (not under the panel, as it is under the level's things)
		_preview_trail.frame_source = func() -> Array:
			var at := _preview.texture as AtlasTexture
			return [at.atlas, at.region, CROP.size, false, CROP.size * 0.5 - feet]
		var frame := _preview.get_parent()
		frame.add_child(_preview_trail)
		frame.move_child(_preview_trail, 0)  # (behind the figure)
	_preview_trail.position = _preview.position + (box - CROP.size * k) * 0.5 + feet * k
	_preview_trail.scale = Vector2(k, k)


## One figure (cropped to CROP) in `anim`, in a look, with a hat on its head.
static func pose(tex: TextureRect, hat: TextureRect, anim: StringName, frame: int, mat: Material, hi: int) -> void:
	var sf := SpriteLibrary.frames()
	if not sf.has_animation(anim):
		return
	var n := maxi(sf.get_frame_count(anim), 1)
	SpriteLibrary.crop(anim, frame % n, CROP, tex.texture as AtlasTexture)
	tex.material = mat
	hat.visible = hi >= 0
	if hi >= 0:
		# like the lobby preview, but the frame is cropped to CROP before it's centered and scaled
		var box: Vector2 = tex.size
		var k := minf(box.x / CROP.size.x, box.y / CROP.size.y)
		var at := (box - CROP.size * k) * 0.5
		var head := Hats.head_2d(anim, frame % n)
		var a := Hats.sprite_anchor(hi)
		hat.texture = Hats.texture(hi)
		hat.size = Hats.cell() * k
		hat.position = at + (Vector2(head.x, head.y) - CROP.position - a) * k
		hat.pivot_offset = a * k
		hat.rotation = deg_to_rad(head.z)
