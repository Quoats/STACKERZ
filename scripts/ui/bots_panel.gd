class_name BotsPanel extends PanelContainer

## The Bots page, shared by the lobby's menu and the pause menus. Two pages in one panel:
##   the list ....... a card for every bot: how it looks, what it's like, how good it is and who it goes with,
##                    and three buttons (Edit, Looks, and the dice)
##   a bot's own .... Edit opens it: the bot itself with what you can do with it on the left, and its settings on
##                    the right, a few at a time under tabs (TABS; LB / RB)
## A public bot is anyone's to change; an owned one is its owners', any number of them, and everyone else sees it
## locked. Owners manage a bot; its team is who it fights. It works with the mouse, a finger or a pad (PadNav).
## `host` does the changing and is whichever screen it's on:
##   bot_list() -> [{slot, entry}] ... everyone playing
##   bot_me() -> int ................. the slot of whoever opened it
##   bot_device() -> int ............. ...and what they steer it with (the hints at the bottom)
##   bot_set(slot, owners, skill, traits, warp), bot_team(slot, team), bot_name(slot),
##   bot_look(slot), bot_things(slot)  its looks, and its inventory
##   bot_add(), bot_remove(slot), bot_duplicate(slot) (a copy of that bot), bot_close()
##   bot_locked() -> bool ............ only if it has it: no adding or removing now

## How many are open: in a browser, the mouse lock lets go while one is (Session._web_lock_wanted),
## so its buttons can be clicked in a level or on the map without leaving fullscreen.
static var open_count := 0

const TABS: Array[String] = ["Basics", "Helping", "Fighting", "Fun", "Moving"]
const CARD_W := 384.0
const LEFT_W := 392.0
const PAGE := Vector2(1090, 600)  # a tab's page: always as big, so nothing jumps about as you look through them
const BLUE := Color("#8ab8ff")
const GREEN := Color("#8fe08a")
const PINK := Color("#ff9ac8")
const ORANGE := Color("#ffb45a")
const RED := Color("#ff8a80")
const VIOLET := Color("#c9a6ff")

var host: Object
var page := -1    # the device of the bot whose own page is up (slots move when someone leaves); -1: the list
var tab := 0
var _box: VBoxContainer
var _scroll: ScrollContainer   # the list's cards scroll, so any number of bots fit on the screen
var _cards: GridContainer
var _tab_page: VBoxContainer
var _leaving := -1             # the bot asked to go: pressed again, it does
var _was_on := -1              # the bot whose page was up last: back on the list, the cursor's on it

static var _before := {}       # a bot's device -> its toggles before the dice (Undo)
static var _rolled := -1       # the bot the dice just changed (it hops, once)...
static var _rolled_at := 0


func _init(p_host: Object) -> void:
	host = p_host
	name = "BotsPanel"
	add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, Color(0.36, 0.4, 0.58), 3, 22, 26))
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 16)
	add_child(_box)
	_before.clear()
	rebuild()


func _ready() -> void:
	_fit_scroll()
	reset_size()


func _enter_tree() -> void:
	open_count += 1


func _exit_tree() -> void:
	open_count = maxi(open_count - 1, 0)


## LB / RB (PadNav): the next tab of a bot's page.
func nav_tab(dir: int) -> void:
	if page >= 0:
		_show_tab(wrapi(tab + dir, 0, TABS.size()))


## Back (PadNav): from a bot's page to the list. False on the list: that closes it all.
func nav_back() -> bool:
	if page < 0:
		return false
	Sfx.play(&"ui_back")
	show_bot(-1)
	return true


## Where the cursor starts (PadNav): on a bot's page its tab; on the list the bot you were just on, or the first one's Edit.
func nav_start() -> Control:
	var at: Node = find_child("tab%d" % tab, true, false) if page >= 0 else null
	if page < 0:
		for e: Dictionary in host.bot_list():
			if BotBrain.is_bot(int(e.entry.device)) and (at == null or int(e.entry.device) == _was_on):
				at = find_child("edit%d" % int(e.slot), true, false)
	return at as Control


## Bot `slot`'s own page; -1: the list.
func show_bot(slot: int) -> void:
	page = -1
	_leaving = -1
	for e: Dictionary in host.bot_list():
		if int(e.slot) == slot and BotBrain.is_bot(int(e.entry.device)):
			page = int(e.entry.device)
			_was_on = page
	_redraw()


func _show_tab(t: int) -> void:
	if t != tab:
		tab = t
		Sfx.play(&"ui_move")
	_redraw()


## After a change that alters the page.
func _redraw() -> void:
	rebuild()
	if host.has_method(&"_center_bots"):
		host._center_bots.call_deferred()


## Draws the page afresh (PadNav finds its place again by the controls' names).
func rebuild() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_scroll = null
	_cards = null
	_tab_page = null
	var list: Array = host.bot_list()
	var people: Array[Dictionary] = []
	var bots: Array[Dictionary] = []
	for e: Dictionary in list:
		if BotBrain.is_bot(int(e.entry.device)):
			bots.append(e)
		else:
			var n := Session.clean_name(str(e.entry.get("name", "")))
			people.append({slot = int(e.slot), tag = n if n != "" else "P%d" % (int(e.slot) + 1)})
	var up := bots.filter(func(e: Dictionary) -> bool: return int(e.entry.device) == page)
	if page >= 0 and up.is_empty():
		page = -1  # (it's gone)
	if page >= 0:
		_bot_page(int(up[0].slot), up[0].entry, people)
	else:
		_list_page(bots, people)
	_fit_scroll()
	reset_size()


# ============================================================================
# The list
# ============================================================================

func _list_page(bots: Array[Dictionary], people: Array[Dictionary]) -> void:
	var me: int = host.bot_me()
	_box.add_child(UiKit.heading("Bots", 48))
	_scroll = ScrollContainer.new()
	_scroll.name = "BotRows"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_scroll)
	_cards = GridContainer.new()
	_cards.columns = clampi(bots.size(), 1, 4)
	_cards.add_theme_constant_override("h_separation", 16)
	_cards.add_theme_constant_override("v_separation", 16)
	_scroll.add_child(_cards)
	var mine := 0
	for e in bots:
		_cards.add_child(_card(int(e.slot), e.entry, people, me))
		mine += int(BotBrain.answers_to(int(e.entry.get("bot_owners", 0)), me))
	if bots.is_empty():
		var none := UiKit.text(24, UiKit.SUB_COLOR)
		none.text = "No bots yet. Add one and it comes along: it plays like another person would."
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.custom_minimum_size = Vector2(900, 120)
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_cards.add_child(none)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	var add := UiKit.pill("Add a bot", "plus", GREEN, func() -> void: host.bot_add())
	add.disabled = _locked()
	row.add_child(add)
	if mine > 1:
		row.add_child(UiKit.pill("Roll them all", "dice", VIOLET, _roll_all))
	row.add_child(UiKit.pill("Close", "", RED, func() -> void: host.bot_close()))
	var learned := BotTactics.learned()
	_box.add_child(UiKit.hint("They learn from every knock any of them takes: %d lessons so far." % learned.y))


func _locked() -> bool:
	return host.has_method(&"bot_locked") and host.bot_locked()


func _card(slot: int, s: Dictionary, people: Array[Dictionary], me: int) -> Control:
	var colour := Session.look_color(int(s.color))
	var owners := int(s.get("bot_owners", 0))
	var mine := BotBrain.answers_to(owners, me)
	var card := PanelContainer.new()
	card.name = "bot%d" % slot
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, colour.darkened(0.1), 3, 18, 14))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	var fig := Figure.new(slot, s, 132.0)  # (two rows of cards fit a screen)
	if int(s.device) == _rolled and Time.get_ticks_msec() - _rolled_at < 900:
		fig.hop()
	col.add_child(fig)
	col.add_child(_name_row(s))
	var what := UiKit.text(24, UiKit.SUB_COLOR)
	what.text = BotBrain.title_of(int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS)))
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(what)
	var skill := HBoxContainer.new()
	skill.alignment = BoxContainer.ALIGNMENT_CENTER
	skill.add_theme_constant_override("separation", 10)
	var pips := Pips.new()
	pips.value = int(s.get("bot_skill", 5))
	skill.add_child(pips)
	var word := UiKit.text(24, UiKit.HEAD_COLOR)
	word.text = BotBrain.skill_name(int(s.get("bot_skill", 5)))
	skill.add_child(word)
	col.add_child(skill)
	var with := UiKit.text(24, UiKit.HINT_COLOR if mine else UiKit.DIM_COLOR)
	with.text = _goes_with(s, people) if mine else "Only %s can change it" % _names(owners, people)
	with.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	with.clip_text = true
	with.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	with.custom_minimum_size.x = CARD_W - 34.0
	col.add_child(with)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var edit := UiKit.pill("Edit", "", BLUE, func() -> void:
		Sfx.play(&"ui_confirm")
		show_bot(slot))
	edit.name = "edit%d" % slot
	row.add_child(edit)
	var looks := UiKit.pill("Looks", "", PINK, func() -> void: host.bot_look(slot))
	looks.name = "looks%d" % slot
	looks.disabled = not mine
	row.add_child(looks)
	row.add_child(_dice(slot, s, mine, ""))
	row.add_child(_undo(slot, s, mine, ""))
	if not mine:
		card.modulate = Color(1, 1, 1, 0.72)
	return card


## Its BOT badge and its name, in its colour.
func _name_row(s: Dictionary, size := 24) -> HBoxContainer:
	var colour := Session.look_color(int(s.color))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var badge := Hud.bot_badge(size - 2, colour)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var n := UiKit.text(size, colour.lightened(0.2))
	n.text = Session.clean_name(str(s.get("name", ""))) if str(s.get("name", "")) != "" else "Bot"
	row.add_child(n)
	return row


static func _names(owners: int, people: Array[Dictionary]) -> String:
	var out := PackedStringArray()
	for h in people:
		if owners & (1 << int(h.slot)) != 0:
			out.append(str(h.tag))
	if out.is_empty():
		return "its owner"
	return out[0] if out.size() == 1 else ", ".join(out.slice(0, -1)) + " and " + out[-1]


## Who it goes along with, in words.
static func _goes_with(s: Dictionary, people: Array[Dictionary]) -> String:
	var f := BotBrain.follow_of(int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS)))
	if f >= BotMind.PICK:
		for h in people:
			if int(h.slot) == f - BotMind.PICK:
				return "Goes with %s" % h.tag
	match f:
		BotMind.NEAREST:
			return "Goes with whoever's nearest"
		BotMind.NOBODY:
			return "Goes its own way"
	var owners := int(s.get("bot_owners", 0))
	return "Goes with %s" % (_names(owners, people) if owners != 0 else "everyone")


# ============================================================================
# The dice
# ============================================================================

func _dice(slot: int, s: Dictionary, mine: bool, words: String) -> Button:
	var b := UiKit.pill(words, "dice", VIOLET, func() -> void:
		_roll(slot, s)
		_redraw())
	b.name = "roll%d" % slot
	b.disabled = not mine
	b.tooltip_text = "Roll: a new mix of toggles"
	if int(s.device) == _rolled and Time.get_ticks_msec() - _rolled_at < 900:
		_spin.call_deferred(b.get_node("Sign"))
	return b


func _undo(slot: int, s: Dictionary, mine: bool, words: String) -> Button:
	var b := UiKit.pill(words, "undo", ORANGE, func() -> void:
		var was := int(_before.get(int(s.device), s.get("bot_traits", 0)))
		_before.erase(int(s.device))
		Sfx.play(&"ui_back")
		_change(slot, s, {traits = was})
		_redraw())
	b.name = "undo%d" % slot
	b.disabled = not mine or not _before.has(int(s.device))  # (always there, so nothing moves about)
	b.tooltip_text = "Put its toggles back as they were"
	return b


func _roll(slot: int, s: Dictionary, quiet := false) -> void:
	var device := int(s.device)
	var was := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	if not _before.has(device):
		_before[device] = was  # (rolled again and again, Undo still goes back to what you had)
	_rolled = device
	_rolled_at = Time.get_ticks_msec()
	_change(slot, s, {traits = BotBrain.roll(was)})
	if not quiet:
		Sfx.play(&"pop")


func _roll_all() -> void:
	var me: int = host.bot_me()
	for e: Dictionary in host.bot_list():
		if BotBrain.is_bot(int(e.entry.device)) and BotBrain.answers_to(int(e.entry.get("bot_owners", 0)), me):
			_roll(int(e.slot), e.entry, true)
	Sfx.play(&"pop")
	_redraw()


## The dice's sign tumbles, once.
func _spin(sign: Control) -> void:
	if not is_instance_valid(sign) or not sign.is_inside_tree():
		return
	sign.pivot_offset = sign.size * 0.5
	sign.rotation = -TAU * 1.25
	sign.scale = Vector2(1.5, 1.5)
	var tw := sign.create_tween().set_parallel()
	tw.tween_property(sign, "rotation", 0.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(sign, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Change something about a bot: {owners, skill, traits, warp}, whichever of them.
func _change(slot: int, s: Dictionary, what: Dictionary) -> void:
	host.bot_set(slot, int(what.get("owners", s.get("bot_owners", 0))), int(what.get("skill", s.get("bot_skill", 5))),
		int(what.get("traits", s.get("bot_traits", BotBrain.DEFAULT_TRAITS))), int(what.get("warp", s.get("bot_warp", BotBrain.WARP_DEFAULT))))


# ============================================================================
# A bot's own page
# ============================================================================

func _bot_page(slot: int, s: Dictionary, people: Array[Dictionary]) -> void:
	var me: int = host.bot_me()
	var owners := int(s.get("bot_owners", 0))
	var mine := BotBrain.answers_to(owners, me)
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 26)
	_box.add_child(body)
	body.add_child(_side(slot, s, mine, owners, people))

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	body.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 10)
	right.add_child(tabs)
	tabs.add_child(_cap("prev"))
	for t in TABS.size():
		var on := 0
		for bit: int in BotBrain.GROUPS.get(TABS[t], []):
			on += int(traits & bit != 0)
		var b := UiKit.pill(TABS[t] + ("  %d" % on if on > 0 else ""), "", UiKit.HEAD_COLOR if t == tab else BLUE, _show_tab.bind(t))
		b.name = "tab%d" % t
		if t == tab:
			var st := UiKit.box(Color("#4a3c12"), UiKit.HEAD_COLOR, 3, 14, 7)
			st.content_margin_left = 16
			st.content_margin_right = 16
			for k in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(k, st)
		tabs.add_child(b)
	tabs.add_child(_cap("next"))
	_tab_page = VBoxContainer.new()
	_tab_page.name = "TabPage"
	_tab_page.custom_minimum_size = PAGE
	_tab_page.add_theme_constant_override("separation", 10)
	right.add_child(_tab_page)
	if tab == 0:
		_basics(slot, s, people, mine)
	else:
		for bit: int in BotBrain.GROUPS[TABS[tab]]:
			_switch(slot, s, bit, mine)
			if bit == BotBrain.WARPS and traits & BotBrain.WARPS != 0:
				_warp_row(slot, s, mine)


## The keycap for LB / RB beside the tabs (none to a finger: it taps them).
func _cap(action: String) -> Control:
	var l := UiKit.text(24, UiKit.SUB_COLOR)
	if not TouchPad.active() and host.has_method(&"bot_device"):
		var device: int = host.bot_device()
		var b := Bindings.hint_bind(device, action, true)
		if b >= 0:
			l.text = "[%s]" % Bindings.bind_name(device, b)
	return l


## The left side: the bot, and what you can do with it.
func _side(slot: int, s: Dictionary, mine: bool, owners: int, people: Array[Dictionary]) -> Control:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(LEFT_W, 0)
	col.add_theme_constant_override("separation", 10)
	var colour := Session.look_color(int(s.color))
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, colour.darkened(0.1), 3, 18, 14))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	frame.add_child(v)
	var fig := Figure.new(slot, s, 210.0)
	if int(s.device) == _rolled and Time.get_ticks_msec() - _rolled_at < 900:
		fig.hop()
	v.add_child(fig)
	v.add_child(_name_row(s, 36))
	var what := UiKit.text(24, UiKit.SUB_COLOR)
	what.text = BotBrain.title_of(int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS)))
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(what)
	col.add_child(frame)
	if not mine:
		var lock := UiKit.text(24, UiKit.HINT_COLOR)
		lock.text = "Only %s can change it" % _names(owners, people)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(lock)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	var parts: Array[Button] = [
		UiKit.pill("Looks", "look", PINK, func() -> void: host.bot_look(slot)),
		UiKit.pill("Inventory", "bag", ORANGE, func() -> void: host.bot_things(slot)),
		UiKit.pill("Name", "pencil", BLUE, func() -> void: host.bot_name(slot)),
		UiKit.pill("Copy", "copy", GREEN, func() -> void: host.bot_duplicate(slot)),
		_dice(slot, s, mine, "Roll"),
		_undo(slot, s, mine, "Undo"),
		_remove_button(slot, s)]
	var names := ["looks", "things", "name", "copy", "", "", "remove"]
	for k in parts.size():
		var b := parts[k]
		if names[k] != "":
			b.name = "%s%d" % [names[k], slot]
			b.disabled = not mine or (names[k] in ["copy", "remove"] and _locked())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	var back := UiKit.pill("All bots", "back", UiKit.SUB_COLOR, nav_back)
	back.name = "back"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(back)
	return col


## Take it away: pressed twice, so it isn't done by accident.
func _remove_button(slot: int, s: Dictionary) -> Button:
	var sure := _leaving == int(s.device)
	return UiKit.pill("Sure?" if sure else "Remove", "bin", RED, func() -> void:
		if not sure:
			_leaving = int(s.device)
			Sfx.play(&"ui_move")
			_redraw()
			return
		_leaving = -1
		page = -1
		host.bot_remove(slot))


## A row of the Basics page: its name on the left, and the control.
func _line(words: String, help: String) -> HBoxContainer:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.LINE, 2, 14, 14))
	_tab_page.add_child(tile)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	tile.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var l := UiKit.text(24)
	l.text = words
	l.custom_minimum_size = Vector2(190, 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	if help != "":
		var h := UiKit.text(24, UiKit.HINT_COLOR)
		h.text = help
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.custom_minimum_size = Vector2(PAGE.x - 40.0, 0)
		col.add_child(h)
		row.set_meta(&"help", h)
	return row


const SKILL_WORDS := ["", "Trips over its own feet", "Falls in most of the holes", "Still learning", "Getting the hang of it", "Keeps up, mostly",
	"Knows what it's doing", "Hard to catch out", "Knows every trick", "Plays better than most people"]


func _basics(slot: int, s: Dictionary, people: Array[Dictionary], mine: bool) -> void:
	var skill := int(s.get("bot_skill", 5))
	var row := _line("How good it is", str(SKILL_WORDS[skill]))
	var says: Label = row.get_meta(&"help")
	var sl := HSlider.new()
	sl.name = "skill%d" % slot
	sl.theme = UiKit.skin()
	sl.min_value = 1
	sl.max_value = 9
	sl.step = 1
	sl.value = skill
	sl.custom_minimum_size = Vector2(430, 36)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	sl.editable = mine
	row.add_child(sl)
	var word := UiKit.text(24, UiKit.HEAD_COLOR)
	word.text = "%d  %s" % [skill, BotBrain.skill_name(skill)]
	row.add_child(word)
	sl.value_changed.connect(func(v: float) -> void:
		word.text = "%d  %s" % [int(v), BotBrain.skill_name(int(v))]
		says.text = str(SKILL_WORDS[int(v)])
		_change(slot, s, {skill = int(v)}))

	row = _line("Goes with", "")
	var who := _options("follow%d" % slot, mine)
	var kinds: Array[int] = [BotMind.AUTO, BotMind.NEAREST, BotMind.NOBODY]
	for t: String in ["Whoever manages it", "Whoever's nearest", "Nobody: its own way"]:
		who.add_item(t)
	for h in people:
		who.add_item(str(h.tag))
		kinds.append(BotMind.PICK + int(h.slot))
	who.selected = maxi(kinds.find(BotBrain.follow_of(int(s.get("bot_traits", 0)))), 0)
	who.item_selected.connect(func(k: int) -> void:
		_change(slot, s, {traits = BotBrain.with_follow(int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS)), kinds[k])}))
	row.add_child(who)

	var owners := int(s.get("bot_owners", 0))
	row = _line("Managed by", ("Anyone can change it, and give it orders. Pick people to make it theirs." if owners == 0
		else "They can change it, and give it orders in play (the buttons are in Controls)."))
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(chips)
	for h in people:
		var bit: int = 1 << int(h.slot)
		var on := owners & bit != 0
		var b := UiKit.pill(str(h.tag), "star" if on else "", UiKit.HEAD_COLOR if on else UiKit.DIM_COLOR)
		b.name = "own%d_%d" % [slot, int(h.slot)]
		b.toggle_mode = true
		b.button_pressed = on
		b.disabled = not mine
		b.toggled.connect(func(pressed: bool) -> void:
			_change(slot, s, {owners = owners | bit if pressed else owners & ~bit})
			Sfx.play(&"ui_confirm")
			_redraw.call_deferred())  # (it can stop being yours to change)
		chips.add_child(b)

	if Session.teams_on():
		row = _line("Team", "")
		var team := _options("team%d" % slot, mine)
		for t: Array in Session.TEAMS:
			team.add_item(str(t[0]))
		team.selected = int(s.get("team", 0))
		team.item_selected.connect(func(k: int) -> void: host.bot_team(slot, k))
		row.add_child(team)

	# everything that's switched on, at a glance: each goes to its tab
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	row = _line("Switched on", "")
	var on := HFlowContainer.new()
	on.add_theme_constant_override("h_separation", 8)
	on.add_theme_constant_override("v_separation", 8)
	on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(on)
	for g: String in BotBrain.GROUPS:
		for bit: int in BotBrain.GROUPS[g]:
			if traits & bit != 0:
				var b := UiKit.pill(BotBrain.trait_name(bit), str(BotBrain.SIGNS[bit][0]), BotBrain.SIGNS[bit][1], _show_tab.bind(TABS.find(g)))
				b.name = "on%d_%d" % [slot, bit]
				on.add_child(b)
	if on.get_child_count() == 0:
		var none := UiKit.text(24, UiKit.HINT_COLOR)
		none.text = "Nothing yet: it just comes along with you."
		on.add_child(none)


func _options(node_name: String, mine: bool) -> OptionButton:
	var o := OptionButton.new()
	o.name = node_name
	o.theme = UiKit.skin()
	o.focus_mode = Control.FOCUS_NONE
	o.add_theme_font_size_override("font_size", 24)
	UiKit.dress(o, BLUE)
	o.add_theme_constant_override("arrow_margin", 16)
	o.custom_minimum_size = Vector2(430, UiKit.THUMB_H if Session.phone_web() else 50.0)
	o.disabled = not mine
	return o


func _switch(slot: int, s: Dictionary, bit: int, mine: bool) -> void:
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var info: Array = BotBrain.SIGNS.get(bit, ["star", Color.WHITE])
	var help := str(BotBrain.TRAIT_HELP.get(bit, ""))
	if bit in [BotBrain.RIVAL, BotBrain.AGGRESSIVE] and not bool(Session.settings.get("pvp", false)):
		help += " (PvP's off in Game rules)"
	var b := Switch.new(BotBrain.trait_name(bit), help, str(info[0]), info[1], traits & bit != 0)
	b.name = "trait%d_%d" % [slot, bit]
	b.set_meta(&"nav_plain", true)  # (PadNav: an outline does it, no tint over its own colours)
	b.disabled = not mine
	b.toggled.connect(func(on: bool) -> void:
		_before.erase(int(s.device))
		_change(slot, s, {traits = BotBrain.switched(int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS)), bit, on)})
		Sfx.play(&"ui_confirm" if on else &"ui_back")
		_redraw.call_deferred())
	_tab_page.add_child(b)


## How far behind it warps from: under its switch, while that's on.
func _warp_row(slot: int, s: Dictionary, mine: bool) -> void:
	var far := int(s.get("bot_warp", BotBrain.WARP_DEFAULT))
	var row := _line("When you're", "")
	var sl := HSlider.new()
	sl.name = "warp%d" % slot
	sl.theme = UiKit.skin()
	sl.min_value = BotBrain.WARP_MIN
	sl.max_value = BotBrain.WARP_MAX
	sl.step = 1
	sl.value = far
	sl.custom_minimum_size = Vector2(430, 36)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	sl.editable = mine
	row.add_child(sl)
	var word := UiKit.text(24, UiKit.HEAD_COLOR)
	word.text = "%d tiles away" % far
	row.add_child(word)
	sl.value_changed.connect(func(v: float) -> void:
		word.text = "%d tiles away" % int(v)
		_change(slot, s, {warp = int(v)}))


## The cards get all the height there is, less what the title and buttons need; more than that scrolls.
func _fit_scroll() -> void:
	if _scroll == null:
		return
	var view := DisplayLayout.viewport_size(self) if is_inside_tree() else Vector2(1920.0, 1080.0)
	var content := _cards.get_combined_minimum_size()
	var others := 0.0
	for c in _box.get_children():
		if c != _scroll and c is Control:
			others += (c as Control).get_combined_minimum_size().y + 16.0
	var room := view.y / maxf(get_global_transform().get_scale().y, 0.01) - others - 76.0  # (the panel's own edges, and a sliver over and under it)
	_scroll.custom_minimum_size = Vector2(content.x + (18.0 if content.y > maxf(room, 260.0) else 0.0), clampf(content.y, 0.0, maxf(room, 260.0)))


# ============================================================================
# Its pieces
# ============================================================================

## A bot as it looks, live: in its colour, costume and hat, over a soft glow of its colour.
class Figure extends Control:
	const CROP := Rect2(26, 28, 76, 90)  # (the part of a sprite's frame it fills, with room for a hop)
	var _pic := TextureRect.new()
	var _hat := TextureRect.new()
	var _material: Material
	var _hat_i := -1
	var _t := 0.0
	var _hop := 0.0
	var _shown := ""

	func _init(slot: int, s: Dictionary, tall: float) -> void:
		name = "look%d" % slot
		custom_minimum_size = Vector2(tall, tall)
		mouse_filter = MOUSE_FILTER_IGNORE
		var glow := TextureRect.new()
		glow.texture = BotsPanel.glow()
		glow.modulate = Color(Session.look_color(int(s.color)), 0.55)
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glow.mouse_filter = MOUSE_FILTER_IGNORE
		glow.set_anchors_preset(PRESET_FULL_RECT)
		add_child(glow)
		_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_pic.mouse_filter = MOUSE_FILTER_IGNORE
		_pic.texture = AtlasTexture.new()
		_pic.set_anchors_preset(PRESET_FULL_RECT)
		add_child(_pic)
		_hat.mouse_filter = MOUSE_FILTER_IGNORE
		_pic.add_child(_hat)
		_material = SpriteLibrary.material_for(int(s.color), Session.costume_of(slot))
		_hat_i = int(s.get("hat", -1))
		_t = slot * 0.37  # (not all in step)

	func hop() -> void:
		_hop = 0.8

	func _process(dt: float) -> void:
		_t += dt
		_hop = maxf(_hop - dt, 0.0)
		var anim := &"double_jump" if _hop > 0.0 else &"idle"
		var frame := int((0.8 - _hop) * 12.0 if _hop > 0.0 else _t * 7.0) % 12
		var key := "%s%d %s" % [anim, frame, size]
		if key != _shown:
			_shown = key
			InventoryView.pose(_pic, _hat, anim, frame, _material, _hat_i)


static var _glow: GradientTexture2D


## A soft round light to stand in.
static func glow() -> GradientTexture2D:
	if _glow == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = g
		_glow.width = 128
		_glow.height = 128
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(0.5, 0.0)
	return _glow


## How good it is: nine little lights.
class Pips extends Control:
	var value := 5

	func _init() -> void:
		custom_minimum_size = Vector2(9 * 19, 22)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in 9:
			var at := Vector2(i * 19 + 9.0, size.y * 0.5)
			draw_circle(at, 7.5, Color("#1f1420"), true, -1.0, true)
			draw_circle(at, 5.5, Color("#ffd23a") if i < value else Color(0.24, 0.26, 0.38), true, -1.0, true)


## A toggle as a row of its own: its sign, its name, what it does, and a switch clear of the words.
class Switch extends Button:
	const TRACK := Vector2(76, 38)
	var tint := Color.WHITE
	var _at := 0.0  # where the knob is: 0 off, 1 on

	func _init(words: String, help: String, sign: String, colour: Color, on: bool) -> void:
		tint = colour
		toggle_mode = true
		button_pressed = on
		_at = float(on)
		focus_mode = FOCUS_NONE
		size_flags_horizontal = SIZE_EXPAND_FILL
		var off_box := UiKit.box(UiKit.TILE, UiKit.LINE, 2, 14, 12)
		var on_box := UiKit.box(colour.darkened(0.78), Color(colour, 0.6), 2, 14, 12)
		for k in ["normal", "disabled"]:
			add_theme_stylebox_override(k, off_box if not on else on_box)
		add_theme_stylebox_override("hover", UiKit.box(UiKit.TILE.lightened(0.08), Color(1, 1, 1, 0.4), 2, 14, 12))
		for k in ["pressed", "hover_pressed"]:
			add_theme_stylebox_override(k, on_box)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.set_anchors_preset(PRESET_FULL_RECT)
		row.offset_left = 16
		row.offset_right = -(TRACK.x + 92.0)
		add_child(row)
		var g := MenuGlyph.new(sign, colour, 48.0)
		row.add_child(g)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.size_flags_horizontal = SIZE_EXPAND_FILL
		col.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(col)
		var l := UiKit.text(24, Color.WHITE if on else Color(0.9, 0.92, 1.0))
		l.text = words
		col.add_child(l)
		var h := UiKit.text(24, UiKit.HINT_COLOR if on else UiKit.DIM_COLOR.lightened(0.15))
		h.text = help
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(h)
		custom_minimum_size = Vector2(0, 88)
		if on:
			row.modulate.a = 1.0
		else:
			g.modulate.a = 0.55
		var word := UiKit.text(24, colour.lightened(0.4) if on else UiKit.DIM_COLOR)
		word.text = "On" if on else "Off"
		word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word.set_anchors_preset(PRESET_RIGHT_WIDE)
		word.offset_left = -(TRACK.x + 88.0)
		word.offset_right = -(TRACK.x + 32.0)
		add_child(word)

	func _process(dt: float) -> void:
		var to := float(button_pressed)
		if _at != to:
			_at = move_toward(_at, to, dt * 9.0)
			queue_redraw()

	func _draw() -> void:
		var at := Vector2(size.x - TRACK.x - 18.0, (size.y - TRACK.y) * 0.5)
		var c := Color(0.2, 0.22, 0.34).lerp(tint.darkened(0.25), _at)
		if disabled:
			c = c.lerp(UiKit.TILE, 0.4)
		draw_style_box(UiKit.box(c, Color("#1f1420"), 3, int(TRACK.y * 0.5)), Rect2(at, TRACK))
		var knob := at + Vector2(TRACK.y * 0.5 + (TRACK.x - TRACK.y) * _at, TRACK.y * 0.5)
		draw_circle(knob, TRACK.y * 0.5 - 4.0, Color("#1f1420"), true, -1.0, true)
		draw_circle(knob, TRACK.y * 0.5 - 7.0, Color.WHITE if not disabled else Color(0.7, 0.72, 0.8), true, -1.0, true)
