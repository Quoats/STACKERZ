class_name BotsPanel extends PanelContainer

## How many are open: in a browser, the mouse lock lets go while one is (Session._web_lock_wanted),
## so its buttons can be clicked in a level or on the map without leaving fullscreen.
static var open_count := 0

## The Bots page, shared by the lobby's menu and the world map's pause menu: each
## bot's look, name, hat, owners, skill and traits (and team, if the Teams rule is
## on), and adding or removing bots. A public bot is anyone's to change; an owned one
## is its owners', any number of them, and everyone else sees it greyed out. Owners
## manage a bot; its team is who it fights. It works with the mouse or through PadNav.
## `host` does the
## changing and is whichever screen it's on:
##   bot_list() -> [{slot, entry}] ... everyone playing
##   bot_me() -> int ................. the slot of whoever opened it
##   bot_set(slot, owners, skill, traits, warp), bot_team(slot, team), bot_hat(slot),
##   bot_name(slot), bot_add(), bot_remove(), bot_close(), bot_duplicate(slot) (a copy of that bot)
##   bot_look(slot) .................. only if the host has it (the lobby)
##   bot_locked() -> bool ............ only if it has it: no adding or removing now

var host: Object
var _box: VBoxContainer
var _scroll: ScrollContainer   # the bots' rows scroll, so any number of bots fit on the screen
var _rows: VBoxContainer


func _init(p_host: Object) -> void:
	host = p_host
	name = "BotsPanel"
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 12)
	add_child(_box)
	rebuild()


func _ready() -> void:
	_fit_scroll()
	reset_size()


var _note: Label
var _note_default := ""
var _note_for := -1


## The note at the bottom tells you what the toggle you're on (with the stick, or the mouse) does.
func _process(_dt: float) -> void:
	if _note == null:
		return
	var on: Control = null
	for nav_name in ["nav", "_nav"]:
		if on == null and nav_name in host:
			var n = host.get(nav_name)
			if n is PadNav:
				on = (n as PadNav).selected()
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and str(hovered.name).begins_with("trait"):
		on = hovered
	var bit := -1
	if on != null and is_instance_valid(on) and str(on.name).begins_with("trait"):
		bit = int(str(on.name).get_slice("_", 1))
	if bit != _note_for:
		_note_for = bit
		_note.text = str(BotBrain.TRAIT_HELP.get(bit, "")) if bit >= 0 else _note_default
		_note.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55) if bit >= 0 else UiKit.HINT_COLOR)


## The rows get all the height there is, less what the title, buttons and note need; more than that scrolls.
func _fit_scroll() -> void:
	if _scroll == null:
		return
	var view := DisplayLayout.viewport_size(self) if is_inside_tree() else Vector2(1920.0, 1080.0)
	var content := _rows.get_combined_minimum_size()
	var others := 0.0  # (the title, buttons and note: the rows get the rest of the screen)
	for c in _box.get_children():
		if c != _scroll and c is Control:
			others += (c as Control).get_combined_minimum_size().y + 12.0
	var room := view.y / maxf(get_global_transform().get_scale().y, 0.01) - others - 90.0
	_scroll.custom_minimum_size = Vector2(content.x + 18.0, clampf(content.y, 0.0, maxf(room, 260.0)))


static func _button(text: String, act: Callable) -> Button:
	return UiKit.button(text, act)


## After a change that alters the page's size.
func _redraw() -> void:
	rebuild()
	if host.has_method(&"_center_bots"):
		host._center_bots.call_deferred()


## Draws the page afresh (PadNav finds its place again by the controls' names).
func rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	var head := UiKit.heading("Bots", 44)
	_box.add_child(head)
	_scroll = ScrollContainer.new()
	_scroll.name = "BotRows"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 12)
	_scroll.add_child(_rows)
	_box.add_child(_scroll)
	var list: Array = host.bot_list()
	var humans: Array[Dictionary] = []
	for e: Dictionary in list:
		if not BotBrain.is_bot(int(e.entry.device)):
			var n := Session.clean_name(str(e.entry.get("name", "")))
			humans.append({slot = int(e.slot), tag = n if n != "" else "P%d" % (int(e.slot) + 1)})
	var me: int = host.bot_me()
	for e: Dictionary in list:
		if BotBrain.is_bot(int(e.entry.device)):
			_bot_rows(int(e.slot), e.entry, humans, me)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.add_child(_button("Add a bot", func() -> void: host.bot_add()))
	buttons.add_child(_button("Remove a bot", func() -> void: host.bot_remove()))
	buttons.add_child(_button("Close", func() -> void: host.bot_close()))
	if host.has_method(&"bot_locked") and host.bot_locked():
		for k in 2:
			(buttons.get_child(k) as Button).disabled = true
	_box.add_child(buttons)
	var note := UiKit.text(20, UiKit.HINT_COLOR)
	var learned := BotTactics.learned()
	note.text = ("Skill 1 is clumsy, 9 with Cautious dodges nearly everything. Owners can signal their bot in play (buttons in Controls). The bots learn from every hit (%d lessons so far)." % learned.y
		if Session.phone_web() else  # (a phone's short screen: the rows get the room, the rest is on PC)
		"Skill is how well it plays (every bot knows every minigame and every boss): 1 is clumsy, 9 with Cautious dodges nearly everything. The toggles are what it cares about in a level.\nOwners manage a bot and can signal it in play: Attack, Stack on me, Throw me (set the buttons in Controls).\nThe bots learn: every hit any of them takes teaches them all (%d spots, %d lessons so far)." % [learned.x, learned.y])
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(maxf(_rows.get_combined_minimum_size().x, 860.0), 52)
	_note = note
	_note_default = note.text
	_note_for = -2
	_box.add_child(note)
	_fit_scroll()
	reset_size()


const BODY := Rect2(34, 30, 60, 98)  # the part of a sprite frame the figure fills (game pixels)


## The bot as it looks, live: its name in its colour with the BOT badge, and it in its colour,
## costume and hat (the way the lobby shows a player).
func _preview(slot: int, s: Dictionary) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.name = "look%d" % slot
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	col.custom_minimum_size = Vector2(170, 0)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 6)
	top.add_child(Hud.bot_badge(22, Session.look_color(int(s.color))))
	var n := UiKit.text(24, Session.look_color(int(s.color)))
	n.text = Session.clean_name(str(s.get("name", ""))) if str(s.get("name", "")) != "" else "Bot"
	top.add_child(n)
	col.add_child(top)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(130, 130)
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.texture = SpriteLibrary.crop("idle", 0, BODY)  # (just the figure, not the empty frame round it)
	pic.material = SpriteLibrary.material_for(int(s.color), Session.costume_of(slot))
	col.add_child(pic)
	var hi := int(s.get("hat", -1))
	if hi >= 0:
		var hat := TextureRect.new()
		hat.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hat.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hat.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hat.texture = Hats.texture(hi)
		pic.add_child(hat)
		var place := func() -> void:  # (on its head, once the picture has its size)
			var box: Vector2 = pic.size
			var k := minf(box.x / BODY.size.x, box.y / BODY.size.y)
			var at := (box - BODY.size * k) * 0.5
			var head := Hats.head_2d(&"idle", 0)
			var a := Hats.sprite_anchor(hi)
			hat.size = Hats.cell() * k
			hat.position = at + (Vector2(head.x, head.y) - BODY.position - a) * k
			hat.pivot_offset = a * k
			hat.rotation = deg_to_rad(head.z)
		pic.resized.connect(place)
	return col


func _bot_rows(slot: int, s: Dictionary, humans: Array[Dictionary], me: int) -> void:
	var traits := func() -> int: return int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var owners := func() -> int: return int(s.get("bot_owners", 0))
	var warp := func() -> int: return int(s.get("bot_warp", BotBrain.WARP_DEFAULT))
	var mine := BotBrain.answers_to(owners.call(), me)

	var card := PanelContainer.new()  # (one card per bot, framed in its colour)
	card.name = "bot%d" % slot
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.06, 0.07, 0.13, 0.9)
	frame.border_color = Session.look_color(int(s.color)).darkened(0.1)
	frame.set_border_width_all(3)
	frame.set_corner_radius_all(12)
	frame.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", frame)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 18)
	card.add_child(split)
	split.add_child(_preview(slot, s))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	_rows.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var skill_head := UiKit.text(24, UiKit.SUB_COLOR)
	skill_head.text = "Skill"
	row.add_child(skill_head)
	if Session.teams_on():
		var team := OptionButton.new()
		team.name = "team%d" % slot
		team.focus_mode = Control.FOCUS_NONE
		team.add_theme_font_size_override("font_size", 22)
		for t: Array in Session.TEAMS:
			team.add_item(str(t[0]))
		team.selected = int(s.get("team", 0))
		team.disabled = not mine
		team.item_selected.connect(func(k: int) -> void: host.bot_team(slot, k))
		var team_row := HBoxContainer.new()
		team_row.add_theme_constant_override("separation", 14)
		var team_head := UiKit.text(24, UiKit.SUB_COLOR)
		team_head.text = "Team"
		team_row.add_child(team_head)
		team_row.add_child(team)
		right.add_child(team_row)
	var level := UiKit.text(24, UiKit.SUB_COLOR)
	level.text = "%d  %s" % [int(s.get("bot_skill", 5)), BotBrain.skill_name(int(s.get("bot_skill", 5)))]
	level.custom_minimum_size = Vector2(170, 0)
	var sl := HSlider.new()
	sl.name = "skill%d" % slot
	sl.min_value = 1
	sl.max_value = 9
	sl.step = 1
	sl.value = int(s.get("bot_skill", 5))
	sl.custom_minimum_size = Vector2(240, 32)
	sl.focus_mode = Control.FOCUS_NONE
	sl.editable = mine
	sl.value_changed.connect(func(v: float) -> void:
		host.bot_set(slot, owners.call(), int(v), traits.call(), warp.call())
		level.text = "%d  %s" % [int(v), BotBrain.skill_name(int(v))])
	row.add_child(sl)
	row.add_child(level)
	right.add_child(row)

	var managed := HBoxContainer.new()
	managed.add_theme_constant_override("separation", 6)
	var by := UiKit.text(22, UiKit.SUB_COLOR)
	by.text = "Managed by:" if owners.call() != 0 else "Managed by anyone, or:"
	managed.add_child(by)
	for h: Dictionary in humans:
		var bit: int = 1 << int(h.slot)
		var own := CheckButton.new()
		own.name = "own%d_%d" % [slot, int(h.slot)]
		own.text = str(h.tag)
		own.focus_mode = Control.FOCUS_NONE
		own.add_theme_font_size_override("font_size", 20)
		own.button_pressed = int(owners.call()) & bit != 0
		own.disabled = not mine
		own.toggled.connect(func(on: bool) -> void:
			var m: int = owners.call()
			m = m | bit if on else m & ~bit
			host.bot_set(slot, m, int(s.get("bot_skill", 5)), traits.call(), warp.call())
			_redraw.call_deferred())  # (it can stop being yours to change)
		managed.add_child(own)
	right.add_child(managed)

	var with := HBoxContainer.new()  # (who it goes along with)
	with.add_theme_constant_override("separation", 14)
	var with_head := UiKit.text(24, UiKit.SUB_COLOR)
	with_head.text = "Follows"
	with.add_child(with_head)
	var who := OptionButton.new()
	who.name = "follow%d" % slot
	who.focus_mode = Control.FOCUS_NONE
	who.add_theme_font_size_override("font_size", 22)
	var kinds: Array[int] = [BotMind.AUTO, BotMind.NEAREST, BotMind.NOBODY]
	for t: String in ["Its managers", "Whoever's nearest", "Nobody: on its own"]:
		who.add_item(t)
	for h: Dictionary in humans:
		who.add_item(str(h.tag))
		kinds.append(BotMind.PICK + int(h.slot))
	who.selected = maxi(kinds.find(BotBrain.follow_of(int(traits.call()))), 0)
	who.disabled = not mine
	who.item_selected.connect(func(k: int) -> void:
		host.bot_set(slot, owners.call(), int(s.get("bot_skill", 5)), BotBrain.with_follow(int(traits.call()), kinds[k]), warp.call()))
	with.add_child(who)
	right.add_child(with)

	var dress := HBoxContainer.new()
	dress.add_theme_constant_override("separation", 10)
	var parts: Array[Button] = []
	if host.has_method(&"bot_look"):
		parts.append(_button("Look", func() -> void: host.bot_look(slot)))
	parts.append(_button("Name", func() -> void: host.bot_name(slot)))
	parts.append(_button("Hat: %s" % Hats.name_of(int(s.get("hat", -1))), func() -> void: host.bot_hat(slot)))
	if host.has_method(&"bot_duplicate"):
		parts.append(_button("Duplicate", func() -> void: host.bot_duplicate(slot)))
	for k in parts.size():
		parts[k].name = "dress%d_%d" % [slot, k]
		parts[k].disabled = not mine
		dress.add_child(parts[k])
	if not mine:
		var theirs := UiKit.text(20, UiKit.HINT_COLOR)
		theirs.text = "(only its owners can change this bot)"
		dress.add_child(theirs)
	right.add_child(dress)

	var toggles := GridContainer.new()  # (all of them at once, in tidy columns)
	toggles.columns = 4
	toggles.add_theme_constant_override("h_separation", 8)
	toggles.add_theme_constant_override("v_separation", 6)
	for tr: Array in BotBrain.TRAITS:
		var check := CheckButton.new()
		check.name = "trait%d_%d" % [slot, int(tr[0])]
		check.text = str(tr[1])
		check.focus_mode = Control.FOCUS_NONE
		check.add_theme_font_size_override("font_size", 20)
		check.button_pressed = int(traits.call()) & int(tr[0]) != 0
		check.disabled = not mine
		check.toggled.connect(func(on: bool) -> void:
			var t: int = traits.call()
			t = t | int(tr[0]) if on else t & ~int(tr[0])
			host.bot_set(slot, owners.call(), int(s.get("bot_skill", 5)), t, warp.call())
			if int(tr[0]) == BotBrain.WARPS:
				_redraw.call_deferred())  # (its slider comes and goes with it)
		toggles.add_child(check)
	right.add_child(toggles)
	if int(traits.call()) & BotBrain.WARPS == 0:
		return

	var far := HBoxContainer.new()
	far.add_theme_constant_override("separation", 14)
	var far_label := UiKit.text(22, UiKit.SUB_COLOR)
	far_label.text = "Warps from %d tiles away" % int(warp.call())
	far_label.custom_minimum_size = Vector2(330, 0)
	var far_sl := HSlider.new()
	far_sl.name = "warp%d" % slot
	far_sl.min_value = BotBrain.WARP_MIN
	far_sl.max_value = BotBrain.WARP_MAX
	far_sl.step = 1
	far_sl.value = int(warp.call())
	far_sl.custom_minimum_size = Vector2(360, 32)
	far_sl.focus_mode = Control.FOCUS_NONE
	far_sl.editable = mine
	far_sl.value_changed.connect(func(v: float) -> void:
		host.bot_set(slot, owners.call(), int(s.get("bot_skill", 5)), traits.call(), int(v))
		far_label.text = "Warps from %d tiles away" % int(v))
	far.add_child(far_label)
	far.add_child(far_sl)
	right.add_child(far)


func _enter_tree() -> void:
	open_count += 1


func _exit_tree() -> void:
	open_count = maxi(open_count - 1, 0)
