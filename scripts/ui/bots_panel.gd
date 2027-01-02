class_name BotsPanel extends PanelContainer

## The Bots page, shared by the lobby's menu and the pause menus. Three pages in one panel:
##   the list ....... a card for every bot: how it looks, what it's like, how good it is and who it goes with,
##                    and its buttons (Edit, Looks, the dice, and the bin)
##   a bot's own .... Edit opens it: the bot itself with what you can do with it on the left, and its settings on
##                    the right, a few at a time under tabs (TABS; LB / RB). All traits has every one of them at a glance,
##                    with a search; the tabs after it have them by kind, each with what it does
##   saved bots ..... the ones kept with Save (BotPresets): to add, or to turn the bot you came from into
## A public bot is anyone's to change; an owned one is its owners', any number of them, and everyone else sees it
## locked. Owners manage a bot; its team is who it fights. It works with the mouse, a finger or a pad (PadNav).
## `host` does the changing and is whichever screen it's on:
##   bot_list() -> [{slot, entry}] ... everyone playing
##   bot_me() -> int ................. the slot of whoever opened it
##   bot_device() -> int ............. ...and what they steer it with (the hints at the bottom)
##   bot_set(slot, owners, skill, traits, warp, learn), bot_team(slot, team), bot_name(slot),
##   bot_look(slot), bot_things(slot)  its looks, and its inventory
##   bot_preset(slot, saved) ......... a saved bot joins (slot -1), or that bot becomes it
##   bot_add(), bot_remove(slot), bot_remove_all(slots), bot_duplicate(slot) (a copy of that bot), bot_close()
##   bot_locked() -> bool ............ only if it has it: no adding or removing now

## How many are open: in a browser, the mouse lock lets go while one is (Session._web_lock_wanted),
## so its buttons can be clicked in a level or on the map without leaving fullscreen.
static var open_count := 0

const TABS: Array[String] = ["Basics", "All traits", "Helping", "Fighting", "Fun", "Moods", "Moving"]
const TAB_SIGNS := [["sliders", Color("#8ab8ff")], ["everything", Color("#ffe08a")], ["care", Color("#8fe08a")], ["glove", Color("#ff8a80")],
	["party", Color("#ff9ac8")], ["masks", Color("#c9a6ff")], ["boot", Color("#6fd6d0")]]  # (each tab's own: MenuGlyph)
const ALL := 1  # (the tab with every trait on it)
const CARD_W := 420.0
const LEFT_W := 392.0
const PAGE := Vector2(1130, 640)  # a tab's page: always as big, so nothing jumps about as you look through them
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
var _popup: Control            # "Delete all 8 bots?", over the page
var saved := false             # the saved bots are up (over the list, or over a bot's page: for that one)
var _asking := -1              # a saved bot's bin pressed once; or -2: Save would go over another of that name
var _kept := false             # just saved: the button says so
var _find := ""                # what's typed in the traits' search
var _search: LineEdit
var _rows: VBoxContainer       # where a tab's rows go (it scrolls)
var _tab_scroll: ScrollContainer
var _about: Label              # what the trait that's pointed at does
var _foot: HFlowContainer      # ...and what it can't go with
var _told := 0                 # ...which one that is
var _its := {}                 # the bot whose page is up (its entry)
var _shown := {}               # a trait -> where it is on the page
var _flash := 0                # the traits that just changed along with the one that was pressed: they blink, once
var _armed := 0                # a finger pressed one that turns others off: once more does it (there's no pointing at it first)
var _fresh := true             # another page than before the redraw: it starts at its top
var _was_on := -1              # the bot whose page was up last: back on the list, the cursor's on it

static var _before := {}       # a bot's device -> its toggles before the dice, {traits, learn} (Undo)
static var _rolled := -1       # the bot the dice just changed (it hops, once)...
static var _rolled_at := 0
static var _typed_until := 0   # (msec: somebody's typing in the search, or was a moment ago - the Enter that ended it isn't for the menu)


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


func _process(_dt: float) -> void:
	if _search != null and is_instance_valid(_search) and _search.has_focus():
		_typed_until = Time.get_ticks_msec() + 250


static func typing() -> bool:
	return Time.get_ticks_msec() < _typed_until


## The search was pressed (PadNav): a keyboard types straight into it. False: it needs the on-screen keys (search_field).
func type_here(device: int) -> bool:
	if device >= 0 or _search == null:
		return false
	_search.grab_focus()
	_search.caret_column = _search.text.length()
	_typed_until = Time.get_ticks_msec() + 250
	return true


func search_field() -> Dictionary:
	return {title = "Find a trait", text = _find, max = 24, done = func(t: String) -> void: find_trait(t)}


func find_trait(t: String) -> void:
	_find = t.strip_edges()
	_fresh = true
	if tab != ALL:
		tab = ALL
	_redraw()


## What the cursor's on (PadNav): its words, at the bottom of All traits.
func nav_at(c: Control) -> void:
	if c.has_meta(&"lock"):
		_tell_lock(int(c.get_meta(&"trait")), bool(c.get_meta(&"lock")))
	elif c.has_meta(&"trait"):
		_tell(int(c.get_meta(&"trait")))


## Trait `bit` is pointed at: what it does, and what it can't go with (marked in the list too).
func _tell(bit: int) -> void:
	_told = bit
	if _about != null and is_instance_valid(_about):
		_about.text = "%s:  %s%s" % [BotBrain.trait_name(bit), _help_of(bit), "  Tap again to switch it on." if _armed == bit else ""]
		_about.add_theme_color_override("font_color", UiKit.readable((BotBrain.SIGNS[bit][1] as Color).lightened(0.3)))
	if _foot == null or not is_instance_valid(_foot):
		return
	_clear_foot()
	var traits := int(_its.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var rest := BotLearn.clashing(bit)
	var bars := BotLearn.barred(traits, str(_its.get("bot_learn", "")), bit)
	var offs := rest & traits if bars == 0 else 0
	for other: int in _shown:
		if rest & other != 0:
			_mark(_shown[other], (offs | bars) & other != 0)
	if bars != 0:
		_foot_chips("", bars, "is locked" if BotLearn.bits(bars).size() == 1 else "are locked", ORANGE)
	if offs != 0:
		_foot_chips("Turns off", offs, "", ORANGE)
	if rest & ~(offs | bars) != 0:
		_foot_chips("Can't go with" if offs | bars == 0 else "Also can't go with", rest & ~(offs | bars), "", UiKit.HINT_COLOR)


func _tell_lock(bit: int, shut: bool) -> void:
	_told = 0
	if _foot == null or not is_instance_valid(_foot):
		return
	_clear_foot()
	_foot_words(("%s is locked: it never changes that one itself." if shut else "Lock %s, and it never changes that one itself.") % BotBrain.trait_name(bit), UiKit.HINT_COLOR)


## Under a page of traits: what the one that's pointed at can't go with. Always as high, so nothing jumps about.
func _add_foot() -> void:
	_foot = HFlowContainer.new()
	_foot.name = "Clashes"
	_foot.custom_minimum_size = Vector2(PAGE.x, 68)
	_foot.add_theme_constant_override("h_separation", 14)
	_foot.add_theme_constant_override("v_separation", 2)
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_page.add_child(_foot)


func _clear_foot() -> void:
	for c in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	for c: Variant in _shown.values():
		var old: Node = (c as Node).get_node_or_null(^"Clash") if is_instance_valid(c) else null
		if old != null:
			old.get_parent().remove_child(old)
			old.queue_free()


func _foot_words(words: String, c: Color) -> void:
	var l := UiKit.text(24, c)
	l.text = words
	_foot.add_child(l)


func _foot_chips(before: String, which: int, after: String, c: Color) -> void:
	if before != "":
		_foot_words(before, c)
	for bit in BotLearn.bits(which):
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 5)
		one.add_child(MenuGlyph.new(str(BotBrain.SIGNS[bit][0]), BotBrain.SIGNS[bit][1], 26.0))
		var l := UiKit.text(24, UiKit.readable((BotBrain.SIGNS[bit][1] as Color).lightened(0.3)))
		l.text = BotBrain.trait_name(bit)
		one.add_child(l)
		_foot.add_child(one)
	if after != "":
		_foot_words(after, c)


## This one can't go with the one that's pointed at. `now`: it's on, so it'd go off (or it's locked, and in the way).
func _mark(c: Control, now: bool) -> void:
	var edge := Panel.new()
	edge.name = "Clash"
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := UiKit.box(Color(0, 0, 0, 0), ORANGE if now else Color(RED, 0.55), 3 if now else 2, 14, 0)
	st.draw_center = false
	edge.add_theme_stylebox_override("panel", st)
	edge.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(edge)
	edge.add_child(_corner("nope", ORANGE if now else RED, false))


## A little sign on a button's corner: the top right one, or the top left.
func _corner(sign: String, c: Color, right := true) -> MenuGlyph:
	var g := MenuGlyph.new(sign, c, 24.0)
	g.set_anchors_preset(Control.PRESET_TOP_RIGHT if right else Control.PRESET_TOP_LEFT)
	g.offset_left = -18.0 if right else -6.0
	g.offset_right = g.offset_left + 24.0
	g.offset_top = -6.0
	g.offset_bottom = 18.0
	return g


## Two soft blinks: look, this one's changed (or: this one's in the way).
func _blink(which: int) -> void:
	for bit in BotLearn.bits(which):
		var c: Control = _shown.get(bit)
		if c == null or not is_instance_valid(c) or not c.is_inside_tree():
			continue
		var over := Panel.new()
		over.name = "Blink"
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.add_theme_stylebox_override("panel", UiKit.box(Color(ORANGE, 0.55), ORANGE.lightened(0.4), 3, 14, 0))
		over.set_anchors_preset(Control.PRESET_FULL_RECT)
		over.modulate.a = 0.0
		c.add_child(over)
		var tw := over.create_tween()
		for k in 2:
			tw.tween_property(over, "modulate:a", 1.0, 0.09)
			tw.tween_property(over, "modulate:a", 0.0, 0.26)
		tw.tween_callback(over.queue_free)


## LB / RB (PadNav): the next tab of a bot's page.
func nav_tab(dir: int) -> void:
	if nav_within() == self and page >= 0 and not saved:
		_show_tab(wrapi(tab + dir, 0, TABS.size()))


## Back (PadNav): from a bot's page to the list. False on the list: that closes it all.
func nav_back() -> bool:
	if nav_within() != self:
		Sfx.play(&"ui_back")
		_shut_popup()
		return true
	if saved:
		Sfx.play(&"ui_back")
		_show_saved(false)
		return true
	if page < 0:
		return false
	Sfx.play(&"ui_back")
	if tab == ALL and _find != "":  # (out of the search first)
		find_trait("")
		return true
	show_bot(-1)
	return true


## Where the cursor starts (PadNav): on a bot's page its tab; on the list the bot you were just on, or the first one's Edit.
func nav_start() -> Control:
	if nav_within() != self:
		return _popup.find_child("keepall", true, false) as Control
	if saved:
		return find_child("use0", true, false) as Control
	var at: Node = find_child("tab%d" % tab, true, false) if page >= 0 else null
	if page < 0:
		for e: Dictionary in host.bot_list():
			if BotBrain.is_bot(int(e.entry.device)) and (at == null or int(e.entry.device) == _was_on):
				at = find_child("edit%d" % int(e.slot), true, false)
	return at as Control


## Bot `slot`'s own page; -1: the list.
func show_bot(slot: int) -> void:
	page = -1
	_asking = -1
	saved = false
	_kept = false
	_find = ""
	_fresh = true
	for e: Dictionary in host.bot_list():
		if int(e.slot) == slot and BotBrain.is_bot(int(e.entry.device)):
			page = int(e.entry.device)
			_was_on = page
	_redraw()


func _show_tab(t: int) -> void:
	if t != tab:
		tab = t
		_find = ""
		_fresh = true
		Sfx.play(&"ui_move")
	_redraw()


func _show_saved(on: bool) -> void:
	saved = on
	_asking = -1
	_kept = false
	_fresh = true
	_redraw()


## After a change that alters the page.
func _redraw() -> void:
	rebuild()
	if host.has_method(&"_center_bots"):
		host._center_bots.call_deferred()


## Draws the page afresh (PadNav finds its place again by the controls' names).
func rebuild() -> void:
	if _fresh:
		_told = 0
	_armed = 0
	_shown = {}
	_foot = null
	_its = {}
	var was := 0 if _fresh or _tab_scroll == null or not is_instance_valid(_tab_scroll) else _tab_scroll.scroll_vertical
	_fresh = false
	_shut_popup()
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()
	_scroll = null
	_cards = null
	_tab_page = null
	_tab_scroll = null
	_rows = null
	_search = null
	_about = null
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
	if saved:
		_saved_page(up[0] if page >= 0 else {})
	elif page >= 0:
		_bot_page(int(up[0].slot), up[0].entry, people)
	else:
		_list_page(bots, people)
	_fit_scroll()
	reset_size()
	if was > 0 and _tab_scroll != null:  # (where it was scrolled to, once it's laid out)
		(func(at: ScrollContainer) -> void:
			if is_instance_valid(at):
				at.scroll_vertical = was).call_deferred(_tab_scroll)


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
		var all := UiKit.pill("Delete all", "bin", RED, _ask_all)
		all.name = "deleteall"
		all.disabled = _locked()
		row.add_child(all)
	var shelf := UiKit.pill("Saved bots" + ("  %d" % BotPresets.list().size() if not BotPresets.list().is_empty() else ""), "shelf", BLUE, _show_saved.bind(true))
	shelf.name = "shelf"
	row.add_child(shelf)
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
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.readable(colour).darkened(0.1), 3, 18, 14))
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
	col.add_child(_skill_row(_level_of(s)))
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
	var bin := UiKit.pill("", "bin", RED, func() -> void: host.bot_remove(slot))
	bin.name = "bin%d" % slot
	bin.disabled = not mine or _locked()
	bin.tooltip_text = "Remove this bot"
	row.add_child(bin)
	if not mine:
		card.modulate = Color(1, 1, 1, 0.72)
	return card


static func _level_of(s: Dictionary) -> int:
	return BotLearn.level_of(int(s.get("bot_skill", 5)), str(s.get("bot_learn", "")))


func _skill_row(how_good: int) -> Control:
	var skill := HBoxContainer.new()
	skill.alignment = BoxContainer.ALIGNMENT_CENTER
	skill.add_theme_constant_override("separation", 10)
	var pips := Pips.new()
	pips.value = how_good
	skill.add_child(pips)
	if how_good >= BotLearn.LEVEL:
		skill.add_child(MenuGlyph.new("brain", BotLearn.PINK, 30.0))
	var word := UiKit.text(24, UiKit.HEAD_COLOR)
	word.text = BotLearn.level_name(how_good)
	skill.add_child(word)
	return skill


## Its BOT badge and its name, in its colour (and a brain at level 10).
func _name_row(s: Dictionary, size := 24) -> HBoxContainer:
	var colour := Session.look_color(int(s.color))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	var badge := Hud.bot_badge(size - 2, colour)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var n := UiKit.text(size, UiKit.readable(colour.lightened(0.2)))
	n.text = Session.clean_name(str(s.get("name", ""))) if str(s.get("name", "")) != "" else "Bot"
	row.add_child(n)
	if BotLearn.is_on(str(s.get("bot_learn", ""))):
		var brain := MenuGlyph.new("brain", BotLearn.PINK, size + 6.0)
		brain.name = "Brain"
		row.add_child(brain)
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
		var was: Dictionary = _before.get(int(s.device), {})
		_before.erase(int(s.device))
		Sfx.play(&"ui_back")
		_change(slot, s, was)
		_redraw())
	b.name = "undo%d" % slot
	b.disabled = not mine or not _before.has(int(s.device))  # (always there, so nothing moves about)
	b.tooltip_text = "Put its toggles back as they were"
	return b


func _roll(slot: int, s: Dictionary, quiet := false) -> void:
	var device := int(s.device)
	var was := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	if not _before.has(device):
		_before[device] = {traits = was, learn = str(s.get("bot_learn", ""))}  # (rolled again and again, Undo still goes back to what you had)
	_rolled = device
	_rolled_at = Time.get_ticks_msec()
	_change(slot, s, BotLearn.rolled(BotBrain.roll(was), was, str(s.get("bot_learn", ""))))
	if not quiet:
		Sfx.play(&"pop")


## The bots that are this player's to change.
func _mine() -> Array[int]:
	var out: Array[int] = []
	var me: int = host.bot_me()
	for e: Dictionary in host.bot_list():
		if BotBrain.is_bot(int(e.entry.device)) and BotBrain.answers_to(int(e.entry.get("bot_owners", 0)), me):
			out.append(int(e.slot))
	return out


## Delete all: the one thing here that asks first.
func _ask_all() -> void:
	_shut_popup()
	Sfx.play(&"ui_confirm")
	_popup = Control.new()
	_popup.name = "DeleteAll"
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.04, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.add_child(dim)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.add_child(middle)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.BG, RED, 3, 20, 28))
	middle.add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	card.add_child(col)
	col.add_child(UiKit.heading("Delete all %d bots?" % _mine().size(), 36))
	var what := UiKit.text(24, UiKit.SUB_COLOR)
	what.text = "They all leave the game. Your saved bots stay."
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(what)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	col.add_child(row)
	var no := UiKit.pill("Keep them", "", BLUE, func() -> void:
		Sfx.play(&"ui_back")
		_shut_popup())
	no.name = "keepall"
	row.add_child(no)
	var yes := UiKit.pill("Delete all", "bin", RED, func() -> void:
		var all := _mine()
		_shut_popup()
		host.bot_remove_all(all))
	yes.name = "yesall"
	row.add_child(yes)
	add_child(_popup)


func _shut_popup() -> void:
	if _popup != null and is_instance_valid(_popup):
		remove_child(_popup)
		_popup.queue_free()
	_popup = null


## What the cursor can reach (PadNav): only the question, while it's up.
func nav_within() -> Control:
	return _popup if _popup != null and is_instance_valid(_popup) else self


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


## Change something about a bot: {owners, skill, traits, warp, learn}, whichever of them.
func _change(slot: int, s: Dictionary, what: Dictionary) -> void:
	host.bot_set(slot, int(what.get("owners", s.get("bot_owners", 0))), int(what.get("skill", s.get("bot_skill", 5))),
		int(what.get("traits", s.get("bot_traits", BotBrain.DEFAULT_TRAITS))), int(what.get("warp", s.get("bot_warp", BotBrain.WARP_DEFAULT))),
		str(what.get("learn", s.get("bot_learn", ""))))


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
	tabs.add_theme_constant_override("separation", 6)
	right.add_child(tabs)
	tabs.add_child(_cap("prev"))
	for t in TABS.size():
		var b := UiKit.pill(TABS[t], TAB_SIGNS[t][0], UiKit.HEAD_COLOR if t == tab else BLUE, _show_tab.bind(t))
		b.name = "tab%d" % t
		(b.get_node(^"Sign") as MenuGlyph).tint = TAB_SIGNS[t][1]  # (in its own colour, picked or not)
		if t == tab:
			var st := UiKit.box(Color("#4a3c12"), UiKit.HEAD_COLOR, 3, 14, 7)
			for k in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(k, st)
		for k in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:  # (seven of them in a row: close about their words)
			var fit := b.get_theme_stylebox(k)
			fit.content_margin_left = 44
			fit.content_margin_right = 11
		var sign := b.get_node(^"Sign") as Control
		sign.offset_left = 9
		sign.offset_right = 9 + 30
		tabs.add_child(b)
	tabs.add_child(_cap("next"))
	_tab_page = VBoxContainer.new()
	_tab_page.name = "TabPage"
	_tab_page.custom_minimum_size = PAGE
	_tab_page.add_theme_constant_override("separation", 10)
	right.add_child(_tab_page)
	_rows = _tab_page
	_its = s
	if tab == 0:
		_basics(slot, s, people, mine)
	elif tab == ALL:
		_all_traits(slot, s, mine)
	else:
		_rows = _scrolling(_tab_page)
		for bit: int in BotBrain.GROUPS[TABS[tab]]:
			_switch(slot, s, bit, mine)
			if bit == BotBrain.WARPS and traits & BotBrain.WARPS != 0:
				_warp_row(slot, s, mine)
		_add_foot()
	if _told != 0:
		_tell(_told)
	if _flash != 0:
		_blink.call_deferred(_flash)
		_flash = 0


## The rows that go in `under`, scrolling when there are more than fit.
func _scrolling(under: Control) -> VBoxContainer:
	_tab_scroll = ScrollContainer.new()
	_tab_scroll.name = "Rows"
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	under.add_child(_tab_scroll)
	var edge := MarginContainer.new()  # (room for the cursor's outline, and the bar)
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k in ["left", "top", "bottom"]:
		edge.add_theme_constant_override("margin_" + k, 6)
	edge.add_theme_constant_override("margin_right", 16)
	_tab_scroll.add_child(edge)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	edge.add_child(v)
	return v


# ============================================================================
# All traits
# ============================================================================

## Every trait there is, by kind, each a press away: lit up when it's on. Type in the search and it's only what fits, with what
## it does.
func _all_traits(slot: int, s: Dictionary, mine: bool) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_tab_page.add_child(top)
	_search = LineEdit.new()
	_search.name = "TraitSearch"
	_search.text = _find
	_search.placeholder_text = "Search traits"
	_search.max_length = 24
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.custom_minimum_size = Vector2(0, UiKit.THUMB_H if Session.phone_web() else 54.0)
	_search.add_theme_font_override("font", Hud.toast_font())
	_search.add_theme_font_size_override("font_size", 24)
	for look: Array in [["normal", UiKit.LINE, 2], ["focus", UiKit.HEAD_COLOR, 3]]:
		var st := UiKit.box(UiKit.TILE, look[1], look[2], 14, 8)
		st.content_margin_left = 56
		_search.add_theme_stylebox_override(look[0], st)
	top.add_child(_search)
	var sign := MenuGlyph.new("find", UiKit.SUB_COLOR, 30.0)
	sign.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	sign.offset_left = 14
	sign.offset_right = 44
	sign.offset_top = -15
	sign.offset_bottom = 15
	_search.add_child(sign)
	var clear := UiKit.pill("Clear", "", ORANGE, func() -> void:
		Sfx.play(&"ui_back")
		find_trait(""))
	clear.disabled = _find == ""
	top.add_child(clear)
	var into := _scrolling(_tab_page)
	_about = UiKit.text(24, UiKit.HINT_COLOR)
	_about.text = "Press one to switch it on or off. Its name and what it does both count in the search."
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_about.custom_minimum_size = Vector2(PAGE.x, 40)
	_about.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tab_page.add_child(_about)
	_add_foot()
	_fill_traits(into, slot, s, mine)
	_search.text_changed.connect(func(t: String) -> void:
		_find = t
		clear.disabled = t == ""
		_tab_scroll.scroll_vertical = 0
		_fill_traits(into, slot, s, mine))
	_search.text_submitted.connect(func(_t: String) -> void: _search.release_focus())


func _fill_traits(into: VBoxContainer, slot: int, s: Dictionary, mine: bool) -> void:
	for c in into.get_children():
		into.remove_child(c)
		c.queue_free()
	_shown = {}
	_about.visible = _find.strip_edges() == ""
	if _find.strip_edges() != "":
		_rows = into
		var found := BotBrain.find_traits(_find)
		for bit in found:
			_switch(slot, s, bit, mine)
		if found.is_empty():
			var none := UiKit.text(24, UiKit.HINT_COLOR)
			none.text = "No trait like that. Try another word: brave, jump, coins..."
			none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			none.custom_minimum_size.y = 90
			none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			into.add_child(none)
		return
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var learn := str(s.get("bot_learn", ""))
	var kept := BotLearn.read(learn, traits)
	for g: String in BotBrain.GROUPS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		into.add_child(row)
		var head := UiKit.text(24, UiKit.HEAD_COLOR)
		head.text = g
		head.custom_minimum_size = Vector2(112, 50)
		head.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(head)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(flow)
		for bit: int in BotBrain.GROUPS[g]:
			var on := traits & bit != 0
			var info: Array = BotBrain.SIGNS[bit]
			var bars := BotLearn.barred(traits, learn, bit)
			var b := UiKit.pill(BotBrain.trait_name(bit), str(info[0]) if bars == 0 else "lock", info[1] if on else UiKit.DIM_COLOR, func() -> void: _press(slot, s, bit, not on))
			b.name = "all%d_%d" % [slot, bit]
			b.set_meta(&"trait", bit)
			b.set_meta(&"nav_plain", true)
			b.disabled = not mine
			b.mouse_filter = Control.MOUSE_FILTER_PASS  # (a finger dragging over them scrolls)
			if on:
				var st := UiKit.box((info[1] as Color).darkened(0.62), info[1], 3, 14, 7)
				st.content_margin_left = 46
				st.content_margin_right = 16
				for k in ["normal", "hover", "pressed"]:
					b.add_theme_stylebox_override(k, st)
			else:
				(b.get_node("Sign") as Control).modulate = Color(1, 1, 1, 0.45)
			if bars != 0:
				b.self_modulate = Color(1, 1, 1, 0.45)
			b.mouse_entered.connect(_tell.bind(bit))
			_shown[bit] = b
			if kept.got.has(bit):
				b.add_child(_corner("brain", BotLearn.PINK))
			if kept.on and on:
				var two := HBoxContainer.new()
				two.add_theme_constant_override("separation", 3)
				two.add_child(b)
				two.add_child(_lock(slot, s, bit, mine))
				flow.add_child(two)
			else:
				flow.add_child(b)


## Level 10's little lock beside a trait that's on: shut, the bot never changes that one itself.
func _lock(slot: int, s: Dictionary, bit: int, mine: bool) -> Button:
	var learn := str(s.get("bot_learn", ""))
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var shut := BotLearn.read(learn, traits).locks & bit != 0
	var b := UiKit.pill("", "lock" if shut else "unlocked", UiKit.HEAD_COLOR if shut else UiKit.DIM_COLOR, func() -> void:
		_change(slot, s, BotLearn.locked(traits, learn, bit, not shut))
		Sfx.play(&"ui_back" if shut else &"ui_confirm")
		_redraw.call_deferred())
	b.name = "lock%d_%d" % [slot, bit]
	b.tooltip_text = "Unlock it" if shut else "Lock it: it never changes this one itself"
	b.set_meta(&"trait", bit)
	b.set_meta(&"lock", shut)
	b.set_meta(&"nav_plain", true)
	b.disabled = not mine
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.mouse_entered.connect(_tell_lock.bind(bit, shut))
	return b


## A trait pressed in All traits. A finger can't point at it first to see what it'd turn off: its first tap says that.
func _press(slot: int, s: Dictionary, bit: int, on: bool) -> void:
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var offs := BotLearn.clashing(bit, traits)
	if on and offs != 0 and _armed != bit and TouchPad.active() and BotLearn.barred(traits, str(s.get("bot_learn", "")), bit) == 0:
		_armed = bit
		Sfx.play(&"ui_move")
		_tell(bit)
		_blink(offs)
		return
	_turn(slot, s, bit, on)


func _turn(slot: int, s: Dictionary, bit: int, on: bool) -> void:
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var learn := str(s.get("bot_learn", ""))
	var bars := BotLearn.barred(traits, learn, bit) if on else 0
	if bars != 0:  # (a locked one's in the way: that one blinks)
		Sfx.play(&"ui_back")
		_armed = 0
		_tell(bit)
		_blink(bars)
		return
	_before.erase(int(s.device))
	var now := BotLearn.turned(traits, learn, bit, on)
	_flash = (traits ^ int(now.traits)) & ~bit & BotLearn.all()
	_change(slot, s, now)
	Sfx.play(&"ui_confirm" if on else &"ui_back")
	_redraw.call_deferred()


# ============================================================================
# Saved bots
# ============================================================================

func _saved_page(for_bot: Dictionary) -> void:
	var all := BotPresets.list()
	var s: Dictionary = for_bot.get("entry", {})
	_box.add_child(UiKit.heading("Saved bots", 48))
	_scroll = ScrollContainer.new()
	_scroll.name = "SavedRows"
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(_scroll)
	_cards = GridContainer.new()
	_cards.columns = clampi(all.size(), 1, 4)
	_cards.add_theme_constant_override("h_separation", 16)
	_cards.add_theme_constant_override("v_separation", 16)
	_scroll.add_child(_cards)
	for i in all.size():
		_cards.add_child(_saved_card(i, BotPresets.clean(all[i]), for_bot))
	if all.is_empty():
		var none := UiKit.text(24, UiKit.SUB_COLOR)
		none.text = "None yet. Open a bot and press Save: its looks, its skill and everything it's like are kept here, to bring out any time."
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		none.custom_minimum_size = Vector2(900, 120)
		_cards.add_child(none)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(row)
	var back := UiKit.pill("Back", "back", UiKit.SUB_COLOR, nav_back)
	back.name = "back"
	row.add_child(back)
	if not all.is_empty():
		_box.add_child(UiKit.hint("Add one and it joins you, just as it was." if s.is_empty()
			else "Use one and %s becomes it: its name, looks, skill and traits." % (str(s.get("name", "")) if str(s.get("name", "")) != "" else "this bot")))


func _saved_card(i: int, one: Dictionary, for_bot: Dictionary) -> Control:
	# (drawn from what's kept: a colour of its own gets a spare place in the table of looks)
	var index := int(one.color)
	if index < 0:
		index = Session.COLORS.size() + 200 + i
		Session.set_custom_look(index, BotPresets.look_of(one))
	var s := {name = one.name, color = index, hat = Hats.index_of(str(one.hat)) if str(one.hat) != "" else -1, costume = str(one.costume), bot_learn = str(one.learn)}
	var card := PanelContainer.new()
	card.name = "saved%d" % i
	card.custom_minimum_size = Vector2(CARD_W, 0)
	card.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.readable(Session.look_color(index)).darkened(0.1), 3, 18, 14))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	card.add_child(col)
	col.add_child(Figure.new(100 + i, s, 132.0))
	col.add_child(_name_row(s))
	var what := UiKit.text(24, UiKit.SUB_COLOR)
	what.text = BotBrain.title_of(int(one.traits))
	what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(what)
	col.add_child(_skill_row(BotLearn.level_of(int(one.skill), str(one.learn))))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var sure := _asking == i
	if sure:
		var ask := UiKit.text(24, RED.lightened(0.3))
		ask.text = "Delete it?"
		ask.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(ask)
	else:
		var use := UiKit.pill("Add it" if for_bot.is_empty() else "Use it", "plus" if for_bot.is_empty() else "look", GREEN, func() -> void:
			if for_bot.is_empty():
				host.bot_preset(-1, one)
				_show_saved(false)
			else:
				_before.erase(int(for_bot.entry.device))
				saved = false
				_fresh = true
				host.bot_preset(int(for_bot.slot), one))
		use.name = "use%d" % i
		use.disabled = _locked() and for_bot.is_empty()
		row.add_child(use)
	var bin := UiKit.pill("Yes" if sure else "", "bin", RED, func() -> void:
		if not sure:
			_asking = i
			Sfx.play(&"ui_move")
		else:
			_asking = -1
			BotPresets.remove(i)
			Sfx.play(&"ui_back")
		_redraw())
	bin.name = "unsave%d" % i
	bin.tooltip_text = "Delete this saved bot"
	row.add_child(bin)
	if sure:
		row.add_child(UiKit.pill("No", "", BLUE, func() -> void:
			_asking = -1
			Sfx.play(&"ui_back")
			_redraw()))
	return card


## Keeps the bot as it is now. Over another of the same name only when it's pressed again.
func _save_button(slot: int, s: Dictionary) -> Button:
	var words := "Saved!" if _kept else "Replace?" if _asking == -2 else "Save"
	var b := UiKit.pill(words, "save", GREEN if not _asking == -2 else ORANGE, func() -> void:
		var one := BotPresets.of(slot, s)
		var at := BotPresets.find(str(one.name))
		if at >= 0 and BotPresets.list()[at] != one and _asking != -2:
			_asking = -2
			Sfx.play(&"ui_move")
			_redraw()
			return
		_asking = -1
		_kept = BotPresets.save(slot, s)
		Sfx.play(&"ui_confirm" if _kept else &"ui_back")
		_redraw()
		if _kept and is_inside_tree():
			get_tree().create_timer(1.6).timeout.connect(func() -> void:
				if is_instance_valid(self) and _kept:
					_kept = false
					if not saved and page >= 0:
						_redraw()))
	b.tooltip_text = "Keep this bot, to bring out again any time"
	return b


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
	frame.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.readable(colour).darkened(0.1), 3, 18, 14))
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
		_save_button(slot, s),
		UiKit.pill("Saved bots", "shelf", BLUE, _show_saved.bind(true)),
		_remove_button(slot)]
	var names := ["looks", "things", "name", "copy", "", "", "save", "shelf", "remove"]
	for k in parts.size():
		var b := parts[k]
		if names[k] != "":
			b.name = "%s%d" % [names[k], slot]
			b.disabled = (not mine and names[k] != "save") or (names[k] in ["copy", "remove"] and _locked())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	var back := UiKit.pill("All bots", "back", UiKit.SUB_COLOR, nav_back)
	back.name = "back"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(back)
	return col


## Take it away.
func _remove_button(slot: int) -> Button:
	return UiKit.pill("Remove", "bin", RED, func() -> void:
		page = -1
		host.bot_remove(slot))


## A row of the Basics page: its name on the left, and the control.
func _line(words: String, help: String) -> HBoxContainer:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", UiKit.box(UiKit.TILE, UiKit.LINE, 2, 14, 14))
	_rows.add_child(tile)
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
		h.custom_minimum_size = Vector2(PAGE.x - 70.0, 0)
		col.add_child(h)
		row.set_meta(&"help", h)
	return row


const SKILL_WORDS := ["", "Trips over its own feet", "Falls in most of the holes", "Still learning", "Getting the hang of it", "Keeps up, mostly",
	"Knows what it's doing", "Hard to catch out", "Knows every trick", "Plays better than most people", BotLearn.SAYS]


func _basics(slot: int, s: Dictionary, people: Array[Dictionary], mine: bool) -> void:
	var level := _level_of(s)
	var row := _line("How good it is", str(SKILL_WORDS[level]))
	var says: Label = row.get_meta(&"help")
	var sl := HSlider.new()
	sl.name = "skill%d" % slot
	sl.theme = UiKit.skin()
	sl.min_value = 1
	sl.max_value = BotLearn.LEVEL
	sl.step = 1
	sl.value = level
	sl.custom_minimum_size = Vector2(430, 36)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.focus_mode = Control.FOCUS_NONE
	sl.editable = mine
	row.add_child(sl)
	var word := UiKit.text(24, UiKit.HEAD_COLOR)
	word.text = "%d  %s" % [level, BotLearn.level_name(level)]
	var brain := MenuGlyph.new("brain", BotLearn.PINK, 36.0)
	brain.name = "Brain"
	brain.visible = level >= BotLearn.LEVEL
	row.add_child(brain)
	row.add_child(word)
	var drag := {on = false, late = false}  # (held by the mouse: no redrawing it under there)
	sl.drag_started.connect(func() -> void: drag.on = true)
	sl.drag_ended.connect(func(_changed: bool) -> void:
		drag.on = false
		if drag.late:
			_redraw.call_deferred())
	sl.value_changed.connect(func(v: float) -> void:
		var to := int(v)
		word.text = "%d  %s" % [to, BotLearn.level_name(to)]
		says.text = str(SKILL_WORDS[to])
		brain.visible = to >= BotLearn.LEVEL
		var was := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
		var learns := BotLearn.is_on(str(s.get("bot_learn", "")))
		var now := BotLearn.at_level(was, str(s.get("bot_learn", "")), to)
		now.skill = mini(to, 9)
		if learns != (to >= BotLearn.LEVEL):  # (its traits are its people's again, or its own to change)
			_before.erase(int(s.device))
			if drag.on:
				drag.late = true
			else:
				_redraw.call_deferred()
		_change(slot, s, now))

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

	# what it's like, at a glance, and the way to choose
	var traits := int(s.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var kept := BotLearn.read(str(s.get("bot_learn", "")), traits)
	row = _line("Personality", BotLearn.story(traits, str(s.get("bot_learn", ""))))
	var on := HFlowContainer.new()
	on.add_theme_constant_override("h_separation", 8)
	on.add_theme_constant_override("v_separation", 8)
	on.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(on)
	for g: String in BotBrain.GROUPS:
		for bit: int in BotBrain.GROUPS[g]:
			if traits & bit != 0:
				var b := UiKit.pill(BotBrain.trait_name(bit), str(BotBrain.SIGNS[bit][0]), BotBrain.SIGNS[bit][1], _show_tab.bind(ALL))
				b.name = "on%d_%d" % [slot, bit]
				if kept.got.has(bit):
					b.add_child(_corner("brain", BotLearn.PINK))
				elif kept.on and kept.locks & bit != 0:
					b.add_child(_corner("lock", UiKit.HEAD_COLOR))
				on.add_child(b)
	var choose := UiKit.pill("Pick traits", "plus", GREEN, _show_tab.bind(ALL))
	choose.name = "choose%d" % slot
	choose.disabled = not mine
	on.add_child(choose)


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
	var learn := str(s.get("bot_learn", ""))
	var kept := BotLearn.read(learn, traits)
	var bars := BotLearn.barred(traits, learn, bit)
	var offs := BotLearn.clashing(bit, traits) if traits & bit == 0 else 0
	var b := Switch.new(BotBrain.trait_name(bit), _help_of(bit), str(info[0]), info[1], traits & bit != 0)
	if bars != 0:
		b.note("%s %s locked" % [BotLearn.names(bars), "is" if BotLearn.bits(bars).size() == 1 else "are"], "lock", ORANGE)
		b.fade()
	elif offs != 0:
		b.note("Turns off " + BotLearn.names(offs), "nope", ORANGE)
	elif kept.got.has(bit):
		b.note("Picked up itself", "brain", BotLearn.PINK)
	b.name = "trait%d_%d" % [slot, bit]
	b.set_meta(&"nav_plain", true)  # (PadNav: an outline does it, no tint over its own colours)
	b.disabled = not mine
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.set_meta(&"trait", bit)
	b.mouse_entered.connect(_tell.bind(bit))
	b.toggled.connect(func(on: bool) -> void:
		if bars != 0:
			b.set_pressed_no_signal(false)
		_turn(slot, s, bit, on))
	_shown[bit] = b
	if not kept.on:
		_rows.add_child(b)
		return
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 8)
	_rows.add_child(two)
	two.add_child(b)
	if traits & bit != 0:
		two.add_child(_lock(slot, s, bit, mine))
	else:
		var gap := Control.new()  # (so the switches stay in line)
		gap.custom_minimum_size.x = 58.0
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		two.add_child(gap)


static func _help_of(bit: int) -> String:
	var help := str(BotBrain.TRAIT_HELP.get(bit, ""))
	if bit in [BotBrain.RIVAL, BotBrain.AGGRESSIVE] and not bool(Session.settings.get("pvp", false)):
		help += " (PvP's off in Game rules)"
	return help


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
		_material = SpriteLibrary.material_for(int(s.color), str(s.costume) if s.has("costume") else Session.costume_of(slot))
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
	var _top: HBoxContainer  # its name, and a word about it (note)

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
		_top = HBoxContainer.new()
		_top.add_theme_constant_override("separation", 8)
		_top.mouse_filter = MOUSE_FILTER_IGNORE
		_top.add_child(l)
		col.add_child(_top)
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

	## A word beside its name: "Turns off Clown", "Serious is locked".
	func note(words: String, sign: String, c: Color) -> void:
		var gap := Control.new()
		gap.custom_minimum_size.x = 6.0
		gap.mouse_filter = MOUSE_FILTER_IGNORE
		_top.add_child(gap)
		_top.add_child(MenuGlyph.new(sign, c, 24.0))
		var l := UiKit.text(24, c.lightened(0.2))
		l.name = "Note"
		l.text = words
		l.size_flags_horizontal = SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_top.add_child(l)

	## It can't be switched on just now.
	func fade() -> void:
		self_modulate = Color(1, 1, 1, 0.5)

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
