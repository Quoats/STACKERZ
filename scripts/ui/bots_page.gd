class_name BotsPage extends Control

## The Bots page as a pause menu shows it, on the world map and in a level:
## BotsPanel, working through PadNav, with each change going straight to the roster
## and to the bots already out there. `screen` (a WorldMap or a World) has players,
## _devices, drop_in, drop_out and on_cosmetics_changed. Online the page is the opener's machine's alone
## (NetBots) and each change goes to every machine as a roster change (Net.roster_event), made on all of
## them on the same tick (RosterEvents). A big crew shrinks the page to fit the screen.

var nav := PadNav.new()
var panel: BotsPanel
var keys: NameEditor  # typing a bot's name
var things: MapMenu   # a bot's inventory, open over the page
var _things_view: Control
var screen: Node
var me: int           # the slot of whoever opened it
var _closing := false
var done := false      # Close was pressed: out of every menu, back to the game (Back only goes back one)


func _init(p_screen: Node, p_me: int) -> void:
	screen = p_screen
	me = p_me
	name = "BotsPage"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = UiSkin.lobby_theme()
	panel = BotsPanel.new(self)
	add_child(panel)
	nav.root = panel
	nav.on_text = func(_box: LineEdit) -> void:
		if not panel.type_here(bot_device()):
			_open_keys(panel.search_field())
	panel.resized.connect(_fit)
	resized.connect(_fit)


func refresh() -> void:
	pass  # (the page redraws itself when something changes)


func _fit() -> void:
	if keys != null:
		keys.centre()
	if size == Vector2.ZERO or panel.size == Vector2.ZERO:
		return
	var area := DisplayLayout.safe_area(self)  # (clear of a phone's notch and home bar)
	var s := minf(1.0, minf(area.size.x / panel.size.x, area.size.y / panel.size.y))
	panel.scale = Vector2(s, s)
	panel.position = area.get_center() - panel.size * s / 2.0


## A frame of the opener's input. True when the page closes.
func step(f: InputFrame, dt: float) -> bool:
	if things != null:
		if InputFrame.steps(f, things.step):
			_close_things()
		else:
			_things_view.call(&"refresh")
		return false
	if keys != null:
		if keys.nav(f, dt):
			_close_keys()
		return false
	if BotsPanel.typing():
		return false  # (into the traits' search)
	if nav.step(f, dt):
		Sfx.play(&"ui_back")
		return true
	return _closing


func _entry_of(s: int) -> Dictionary:
	return _entry_in(s)


static func _entry_in(s: int) -> Dictionary:
	for e in Session.roster:
		if int(e.slot) == s:
			return e
	return {}


func _player_of(s: int):
	return _player_in(screen, s)


static func _player_in(on: Node, s: int):
	for q in on.players:
		if q.slot == s:
			return q
	return null


## Online: changes go to everyone (and land a few ticks later, on every machine at once).
func _online() -> bool:
	return screen.get("lockstep") != null


func _device_of(s: int) -> int:
	return int(_entry_of(s).get("device", -1))


## Into the lobby's list too, so a change outlasts going back there.
static func _remember(e: Dictionary) -> void:
	var i := Net.slot_of(1, int(e.device))
	if i < 0:
		return
	for k in ["name", "hat", "team", "bot_owners", "bot_skill", "bot_traits", "bot_warp", "bot_learn"]:
		if e.has(k):
			Net.lobby[i][k] = e[k]


func bot_list() -> Array:
	var out: Array = []
	for e in Session.roster:
		out.append({slot = int(e.slot), entry = e})
	return out


func bot_me() -> int:
	return me


## A Battle's scores are per player: nobody comes or goes during one.
func bot_locked() -> bool:
	return screen.get("minigame") != null


func bot_team(s: int, team: int) -> void:
	if _online():
		Net.roster_event({op = "bot_team", device = _device_of(s), team = team})
		return
	set_team(screen, s, team)


## A bot's gone over to another side by itself (BotBonds): on every machine at once, for everyone to see. What you set for it
## stays as it is for next time.
static func changed_sides(on: Node, s: int, team: int) -> void:
	var e := _entry_in(s)
	if e.is_empty():
		return
	e.team = clampi(team, 0, Session.TEAMS.size() - 1)
	var q = _player_in(on, s)
	if q != null:
		q.set(&"team", e.team)
	on.on_cosmetics_changed(s)
	if on.get("hud") != null and q != null:
		on.hud.flash("%s joined the %s team!" % [Session.tag_of(s), Session.team_name(e.team)], 2.2, Hud.portrait(q.color, s), Session.team_color(e.team))


static func set_team(on: Node, s: int, team: int) -> void:
	var e := _entry_in(s)
	team = clampi(team, 0, Session.TEAMS.size() - 1)
	e.team = team
	_remember(e)
	var q = _player_in(on, s)
	if q != null:
		q.set(&"team", team)  # (a level's players have one; the map's don't need it)


## `learn`: what level 10 keeps about it (BotLearn); null: as it was.
func bot_set(s: int, bot_owners: int, skill: int, traits: int, warp: int, learn: Variant = null) -> void:
	if _online():
		var ev := {op = "bot_set", device = _device_of(s), owners = bot_owners, skill = skill, traits = traits, warp = warp}
		if learn != null:
			ev.learn = str(learn)
		Net.roster_event(ev)
		return
	set_fields(screen, s, bot_owners, skill, traits, warp, learn)


static func set_fields(on: Node, s: int, bot_owners: int, skill: int, traits: int, warp: int, learn: Variant = null) -> void:
	var e := _entry_in(s)
	e.bot_owners = bot_owners
	e.bot_skill = clampi(skill, 1, 9)
	e.bot_traits = traits
	e.bot_warp = clampi(warp, BotBrain.WARP_MIN, BotBrain.WARP_MAX)
	e.bot_learn = BotLearn.fit(str(e.get("bot_learn", "") if learn == null else learn), traits, int(e.bot_skill))
	_remember(e)
	var q = _player_in(on, s)
	if q != null:
		dress(q)


## A bot out there (a Player or a MapPlayer) as the roster has it.
static func dress(q: Node) -> void:
	var e := _entry_in(q.slot)
	if not e.has("bot_traits") or not BotBrain.is_bot(int(e.device)):
		return
	q.bot_owners = int(e.get("bot_owners", 0))
	q.bot_skill = int(e.get("bot_skill", 5))
	q.bot_traits = int(e.bot_traits)
	q.bot_warp = int(e.get("bot_warp", BotBrain.WARP_DEFAULT))
	q.bot_learn = str(e.get("bot_learn", ""))


## What whoever opened it steers with.
func bot_device() -> int:
	return int(screen._devices.get(me, InputHub.KB_A))


func bot_look(s: int) -> void:
	_open_things(s, MapMenus.Inventory.Tab.LOOKS)


func bot_things(s: int) -> void:
	_open_things(s, MapMenus.Inventory.Tab.POWERS)


## Bot `s`'s inventory, over the page. Online it's a menu of its manager's own (OwnMenus: what they do in it happens on every
## machine), and this page is back when they're done.
func _open_things(s: int, tab: int) -> void:
	if _online():
		Net.roster_event({op = "bot_things", device = _device_of(s), by = bot_device(), tab = tab})
		_closing = true
		return
	things = MapMenus.Inventory.new(screen, s, me, tab)
	_things_view = things.make_view()
	var over := CanvasLayer.new()  # (between them: the page's theme isn't the inventory's)
	over.name = "Things"
	over.layer = int(screen.hud.layer) + 2
	over.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(over)
	over.add_child(_things_view)
	panel.visible = false
	Sfx.play(&"ui_confirm")


func _close_things() -> void:
	things = null
	_things_view = null
	var over := get_node_or_null("Things")
	if over != null:
		remove_child(over)
		over.queue_free()
	panel.visible = true
	panel.rebuild()


func bot_name(s: int) -> void:
	var e := _entry_of(s)
	var bot := _device_of(s)
	_open_keys({title = "Bot's name", text = str(e.get("name", "")), max = Session.NAME_MAX,
		done = func(t: String) -> void:
			Achievements.add("bot_names")
			if _online():
				Net.roster_event({op = "bot_name", device = bot, name = Session.clean_name(t)})
				return
			e.name = Session.clean_name(t)
			_remember(e)
			screen.on_cosmetics_changed(s)})


func _open_keys(field: Dictionary) -> void:
	keys = NameEditor.new(0, bot_device(), field)
	keys.theme = theme
	keys.closed.connect(_close_keys)
	panel.visible = false
	add_child(keys)
	keys.centre()
	keys.centre.call_deferred()  # (...and once its letters are measured)
	Sfx.play(&"ui_confirm")


func _close_keys() -> void:
	if keys != null:
		keys.queue_free()
		keys = null
	panel.visible = true
	panel.rebuild()


func bot_add() -> void:
	if Session.roster.size() >= Session.MAX_PLAYERS or bot_locked():
		Sfx.play(&"ui_back")
		return
	if _online():
		Sfx.play(&"ui_confirm")
		Net.roster_event({op = "bot_add"})
		return
	var device := BotBrain.DEVICE
	while screen._devices.values().has(device):
		device += 1
	make_bot(screen, screen.drop_in(device))
	panel.rebuild()


## A new bot's first settings (the defaults, and a numbered name).
static func make_bot(on: Node, q) -> void:
	var e := _entry_in(q.slot)
	var device := int(e.device)
	e.name = "Bot %d" % (device - BotBrain.DEVICE + 1)
	e.bot_owners = 0
	e.bot_skill = 5
	e.bot_traits = BotBrain.DEFAULT_TRAITS
	e.bot_warp = BotBrain.WARP_DEFAULT
	e.bot_learn = ""
	dress(q)
	on.on_cosmetics_changed(q.slot)
	Achievements.reach("bots_party", Session.roster.filter(func(r: Dictionary) -> bool: return BotBrain.is_bot(int(r.device))).size())


## A saved bot joins (slot -1), or bot `s` becomes it.
func bot_preset(s: int, one: Dictionary) -> void:
	if s < 0 and (Session.roster.size() >= Session.MAX_PLAYERS or bot_locked()):
		Sfx.play(&"ui_back")
		return
	Sfx.play(&"ui_confirm")
	if _online():
		var ev := BotPresets.clean(one)
		ev.op = "bot_add" if s < 0 else "bot_preset"
		if s >= 0:
			ev.device = _device_of(s)
		Net.roster_event(ev)
		return
	if s < 0:
		bot_add()
		s = int(Session.roster[-1].slot)
	set_preset(screen, s, one)
	panel.rebuild()


static func set_preset(on: Node, s: int, one: Dictionary) -> void:
	var e := _entry_in(s)
	if e.is_empty():
		return
	BotPresets.put_on(s, e, one, Session.roster)
	set_fields(on, s, int(e.get("bot_owners", 0)), int(e.bot_skill), int(e.bot_traits), int(e.bot_warp), str(e.bot_learn))
	set_team(on, s, int(e.team))
	var i := Net.slot_of(1, int(e.device))
	if i >= 0:
		Net.lobby[i].color = e.color
		if e.has("look"):
			Net.lobby[i].look = e.look
		else:
			Net.lobby[i].erase("look")
	on.on_cosmetics_changed(s)


## A copy of bot `s`: its owners, skill, traits, warp, team, hat and a numbered name, in a colour of its own.
func bot_duplicate(s: int) -> void:
	var src := _entry_of(s)
	var before := Session.roster.size()
	if src.is_empty():
		return
	if _online():
		if Session.roster.size() < Session.MAX_PLAYERS and not bot_locked():
			Sfx.play(&"ui_confirm")
			Net.roster_event({op = "bot_dup", src = int(src.device)})
		return
	bot_add()
	if Session.roster.size() == before:
		return
	copy_bot(screen, src, Session.roster[-1])
	panel.rebuild()


static func copy_bot(on: Node, src: Dictionary, e: Dictionary) -> void:
	for k in ["bot_owners", "bot_skill", "bot_traits", "bot_warp", "bot_learn", "team", "hat"]:
		if src.has(k):
			e[k] = src[k]
	e.name = Session.copy_name(str(src.get("name", "")), Session.roster.map(func(r: Dictionary) -> String: return str(r.get("name", ""))))
	var q = _player_in(on, int(e.slot))
	if q != null:
		dress(q)
		q.set(&"team", int(e.get("team", 0)))
	_remember(e)
	on.on_cosmetics_changed(int(e.slot))


## That bot goes (-1: the newest).
func bot_remove(s := -1) -> void:
	if s < 0:
		s = Session.seats_of(Session.roster).rfind(true)
	if bot_locked() or not BotBrain.is_bot(_device_of(s)):
		Sfx.play(&"ui_back")
		return
	Sfx.play(&"ui_back")
	if _online():
		Net.roster_event({op = "bot_remove", device = _device_of(s)})
		return
	var opener = _player_of(me)
	screen.drop_out(s)
	if opener != null:
		me = opener.slot  # (everyone after it moved up a slot)
	panel.rebuild()


func bot_remove_all(slots: Array[int]) -> void:
	Sfx.play(&"ui_back")
	if bot_locked():
		return
	slots.sort()
	slots.reverse()  # (from the last: nobody yet to go moves up a slot meanwhile)
	var opener = _player_of(me)
	for s in slots:
		if not BotBrain.is_bot(_device_of(s)):
			continue
		if _online():
			Net.roster_event({op = "bot_remove", device = _device_of(s)})
		else:
			screen.drop_out(s)
	if opener != null and not _online():
		me = opener.slot
	panel.rebuild()


func bot_close() -> void:
	done = true
	_closing = true
