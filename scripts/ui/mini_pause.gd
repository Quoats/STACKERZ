class_name MiniPause extends RefCounted

## The pause menu and the inventory as small pop-ups from a player's HUD card, in
## levels and on the world map (local play only). Pressing Pause (or Storage) opens one
## and stops that player; everyone else keeps playing. Holding the button fills a ring,
## and then the full menu opens instead. The pause page lists what the full menu does:
## Resume, Inventory and Settings work right there, and the others open the full menu
## at that row. The inventory page switches your colour, hat, costume and trail live, but only
## between what you have on and your favourites (Favourites.choices: starred in the full
## inventory; with none starred, everything you have), and under them one Pet row: left / right goes through your favourite pets (and any
## following), a press brings the one shown along or sends it home. Everything else is put on or starred in the full inventory.
##
## The host (a World or a WorldMap) provides: hud, players, _devices, lockstep and
##   mini_options() -> Array[String] ... the full pause menu's rows
##   mini_can_open(p, kind) -> bool .... "pause" / "inv": is this a good moment
##   mini_run(slot, option) ............ do that row of the full menu (it opens, for the pages that need it)
##   mini_needs_confirm(option) -> bool  one that asks "press again" first (Restart, Back to...)
##   mini_full(slot, kind) ............. the ring filled
##   mini_has_full_inventory() -> bool . is there a bigger inventory to hold for
##   mini_apply(slot) .................. put the new look on the player

var host: Node
var menus: Dictionary = {}   # slot -> {menu, kind: "pause" / "inv", page: "main" / "settings" / "inv"}

const NOTE := "Star or put on things in the full inventory to switch between them here"
const NOTE_ALL := "Everything you have. Star things in the\nfull inventory to see just those here"
const KINDS: Array[String] = ["hat", "look", "costume", "trail", "pet", "team"]  # its rows, top to bottom (no pets: no Pet row)
## A costume's little picture: shoulders to thighs, so the outfit fills it (a whole figure is too small to see in a
## row), drawn taller than a row's other pictures (`scale`).
const COSTUME_CROP := Rect2(53, 60, 24, 34)
const COSTUME_SCALE := 1.5


func _init(p_host: Node) -> void:
	host = p_host


## Is the small menu what Pause does now? Online always: the full menu would stop everyone's game, so
## there your Pause and Inventory are the small ones and everyone else plays on. Every machine runs every
## player's menu off the same inputs (so who's stopped matches everywhere), but each shows only its own
## players', and what's only this machine's - Settings, Controls - changes only here.
## (There was a switch for it in Settings, among the rows this very menu shows: one stray press there and Pause and
## Inventory opened only the full menus from then on, with nothing to say why. It's gone; a save's old one is ignored.)
static var big_only := false  # tests only: straight to the full menus


func enabled() -> bool:
	return host.lockstep != null or not big_only


## Offline, every person playing (bots aside) has one open: nobody's left playing, so the level waits (no
## enemy walking into you while you're in a menu on your own).
func everyone_in_one() -> bool:
	var own: OwnMenus = host.get("_own")  # (a house or the shop counts too)
	if host.lockstep != null or (menus.is_empty() and (own == null or own.menus.is_empty())):
		return false
	for p in host.players:
		if not BotBrain.is_bot(int(host._devices.get(p.slot, 0))) and not menus.has(p.slot) \
				and not (own != null and own.is_open(p.slot)):
			return false
	return true


## Is `slot` played on this machine? (Offline: everyone.)
func is_local(slot: int) -> bool:
	return host.lockstep == null or Net.slot_is_mine(slot)


func is_open(slot: int) -> bool:
	return menus.has(slot)


## The controllers steering a menu here: the D-pad and Back work for them as in any menu (InputHub).
func devices() -> Dictionary:
	var out := {}
	for slot: int in menus:
		out[int(host._devices.get(slot, 0))] = true
	return out


## Opens, steers and silences, once a tick after the inputs are read.
func tick(dt: float) -> void:
	if not enabled():
		if not menus.is_empty():
			close_all()
		return
	for p in host.players:
		var slot := int(p.slot)
		if BotBrain.is_bot(int(host._devices.get(slot, 0))):
			continue
		var had := menus.has(slot)
		if had:
			InputFrame.steps(p.input, func(f: InputFrame) -> bool:
				if menus.has(slot):
					(menus[slot].menu as MiniMenu).nav(f, dt)
				return not menus.has(slot))
		elif p.input.just(InputFrame.PAUSE) and host.mini_can_open(p, "pause"):
			open(slot, "pause")
		elif p.input.just(InputFrame.STORAGE) and host.mini_can_open(p, "inv"):
			open(slot, "inv")
		if had or menus.has(slot):
			p.input = InputFrame.empty()  # (stopped while it's open, and the press that closes it is used up)
	arrange()


const GAP := 8.0
const SHRINK := 0.82     # each try at fitting a crowd of menus makes them this much smaller
const TRIES := 10


## Open menus slide sideways so none covers another, and when there still isn't room
## for all of them they all get smaller together until there is.
func arrange() -> void:
	var live: Array[MiniMenu] = []
	for d in menus.values():
		if (d.menu as MiniMenu).visible:  # (another machine's player's: not shown here)
			live.append(d.menu)
	if live.is_empty():
		return
	var split: Variant = host.get("split")
	for m in live:
		m.part = host.view_rect(m.slot) if split is MapSplit and split.active else Rect2()
	var screen: Vector2 = host.hud.mini_screen()
	var f := 1.0
	var lefts: Array[float] = []
	for attempt in TRIES:
		lefts = _pack(live, f, screen.x)
		if _fits(live, lefts, f, screen.x):
			break
		f *= SHRINK
	for i in live.size():
		live[i].crowd = f
		live[i].target_center = lefts[i] + live[i].footprint(f).x * 0.5


## Left edges for `live` at crowd scale `f`: in order across the screen, each pushed right
## of whatever it would cover, then pulled back left from the right edge of the screen.
func _pack(live: Array[MiniMenu], f: float, screen_w: float) -> Array[float]:
	var order: Array[int] = []
	for i in live.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return live[a].desired_center(f) < live[b].desired_center(f))
	var lefts: Array[float] = []
	lefts.resize(live.size())
	for n in order.size():
		var i := order[n]
		var w := live[i].footprint(f).x
		var left := live[i].desired_center(f) - w * 0.5
		for m in n:
			var j := order[m]
			if _stacked(live[i], live[j], f):
				left = maxf(left, lefts[j] + live[j].footprint(f).x + GAP)
		lefts[i] = left
	for n in range(order.size() - 1, -1, -1):
		var i := order[n]
		var limit := screen_w - 4.0 - live[i].footprint(f).x
		for m in range(n + 1, order.size()):
			var j := order[m]
			if _stacked(live[i], live[j], f):
				limit = minf(limit, lefts[j] - GAP - live[i].footprint(f).x)
		lefts[i] = minf(lefts[i], limit)
	# Pushing only goes one way, so a row of menus side by side drifts off to the right of their
	# cards: slide each run of touching menus back so the run is centred where they wanted to be.
	var n0 := 0
	while n0 < order.size():
		var n1 := n0
		while n1 + 1 < order.size() and _stacked(live[order[n1]], live[order[n1 + 1]], f) \
				and lefts[order[n1 + 1]] <= lefts[order[n1]] + live[order[n1]].footprint(f).x + GAP + 0.5:
			n1 += 1
		if n1 > n0:
			var want := 0.0
			var have := 0.0
			for n in range(n0, n1 + 1):
				var i := order[n]
				want += live[i].desired_center(f)
				have += lefts[i] + live[i].footprint(f).x * 0.5
			var shift := (want - have) / float(n1 - n0 + 1)
			var first := lefts[order[n0]]
			var last := lefts[order[n1]] + live[order[n1]].footprint(f).x
			shift = clampf(shift, 4.0 - first, screen_w - 4.0 - last)
			for n in range(n0, n1 + 1):
				lefts[order[n]] += shift
		n0 = n1 + 1
	return lefts


## Do these two cover the same height of the screen (so they'd collide if side by side)?
func _stacked(a: MiniMenu, b: MiniMenu, f: float) -> bool:
	var x := a.band(f)
	var y := b.band(f)
	return x.x < y.y and y.x < x.y


func _fits(live: Array[MiniMenu], lefts: Array[float], f: float, screen_w: float) -> bool:
	for i in live.size():
		if lefts[i] < 3.5 or lefts[i] + live[i].footprint(f).x > screen_w - 3.5:
			return false
		for j in range(i + 1, live.size()):
			if _stacked(live[i], live[j], f) and lefts[i] < lefts[j] + live[j].footprint(f).x and lefts[j] < lefts[i] + live[i].footprint(f).x - 0.5:
				return false
	return true


func open(slot: int, kind: String) -> void:
	if menus.has(slot):
		return
	# (online the full pause menu would stop everyone, so the small one has all it does; the full inventory is
	# each player's own there: OwnMenus)
	var full: bool = (kind == "pause" and host.lockstep == null) or (kind == "inv" and host.mini_has_full_inventory())
	# (A keyboard in a browser holds Esc for the full menu too: the site locks Esc while fullscreen,
	# and the ring fills well before a browser's own hold-Esc-to-leave-fullscreen - MiniMenu.hold_full.)
	var m := MiniMenu.new(host.hud, slot, Session.look_color(Session.color_index_of(slot)),
		InputFrame.PAUSE if kind == "pause" else InputFrame.STORAGE, full)
	m.device = int(host._devices.get(slot, -100000))
	host.hud.add_mini(m)
	m.visible = is_local(slot)  # (another machine's player: it runs here, unseen, so we agree on who's stopped)
	menus[slot] = {menu = m, kind = kind, page = "main" if kind == "pause" else "inv"}
	m.picked.connect(_picked.bind(slot))
	m.adjusted.connect(_adjusted.bind(slot))
	m.closed.connect(close.bind(slot))
	m.full_menu.connect(func() -> void: host.mini_full(slot, kind))
	_show(slot, 0)
	if is_local(slot):
		Sfx.play(&"pause")


func close(slot: int) -> void:
	if menus.has(slot):
		(menus[slot].menu as MiniMenu).dismiss()
		menus.erase(slot)
		if is_local(slot):
			Sfx.play(&"ui_back")


func close_all() -> void:
	for slot in menus.keys():
		(menus[slot].menu as MiniMenu).dismiss()
	menus.clear()


## The rows of the pause page: the full menu's, with Inventory after Resume.
func _options(slot: int) -> Array[String]:
	var out: Array[String] = []
	out.append_array(host.mini_options())
	out.insert(1, "Inventory")
	return out


## The little pictures for look_rows, the same ones the full inventory shows: you in your
## colour, the hat, you in the costume, the trail's bit. (Nothing for no hat, costume or trail.)
static func look_icons(slot: int) -> Dictionary:
	var look := Session.color_index_of(slot)
	var out := {KINDS.find("look"): {texture = SpriteLibrary.crop("idle", 0, SpriteLibrary.PORTRAIT), material = SpriteLibrary.material_for(look)}}
	var h := Session.hat_of(slot)
	if h >= 0:
		out[KINDS.find("hat")] = {texture = Hats.texture(h)}
	var c := Session.costume_of(slot)
	if c != "":
		out[KINDS.find("costume")] = {texture = SpriteLibrary.crop("idle", 0, COSTUME_CROP), material = SpriteLibrary.material_for(look, c), scale = COSTUME_SCALE}
	var t := Session.trail_of(slot)
	if t != "":
		out[KINDS.find("trail")] = trail_icon(t, look)
	return out


## The small inventory's rows, top to bottom, by kind.
func inv_kinds(slot: int) -> Array[String]:
	return KINDS.filter(func(k: String) -> bool: return k != "pet" or _pet_key(slot) != "")


## A trail's little picture, coloured as `look` would wear it (as the full inventory draws it).
static func trail_icon(t: String, look: int) -> Dictionary:
	if t == "afterimage":
		return {texture = SpriteLibrary.crop("run", 2, InventoryView.CROP), material = Trail.silhouette_material(),
			modulate = Trail.afterimage_colour(look)}
	var st := Trail.style(t)
	return {texture = Trail.icon(t), modulate = Trail.colour(st, 0),
		material = Vfx.sheet_material("", bool(st.glow), look if str(st.tint) == "look" else -1, Vfx.View.CANVAS)}


func _inv_lines(slot: int) -> Array:
	var out: Array = []
	out.append("Hat   < %s >" % Hats.name_of(Session.hat_of(slot)))
	out.append("Colour   < %s >" % Session.look_name(Session.color_index_of(slot)))
	var c := Session.costume_of(slot)
	out.append("Costume   < %s >" % ("None" if c == "" else Costumes.name_of(c)))
	var t := Session.trail_of(slot)
	out.append("Trail   < %s >" % ("None" if t == "" else str(MapMenus.TRAILS[t][0])))
	var pet := _pet_key(slot)
	if pet != "":  # ("Pet   [sprout]   < Sprig  (following) >")
		out.append("Pet   < %s%s >" % [Favourites.name_of(pet), "  (following)" if Favourites.worn(slot, pet) else ""])
	out.append("Team   < %s >" % Session.team_name(Session.team_of(slot)))
	if host.mini_has_full_inventory():
		out.append("Full inventory")
	out.append("Back" if menus[slot].page == "inv" and menus[slot].kind == "pause" else "Close")
	return out


func _show(slot: int, sel: int) -> void:
	var d: Dictionary = menus[slot]
	var m: MiniMenu = d.menu
	var who := Session.tag_of(slot)  # (their own name, or P1)
	match str(d.page):
		"main":
			var rows: Array = _options(slot).map(func(o: String) -> String:
				return o + "?  Press again" if o == str(d.get("confirm", "")) else o)
			m.set_page("%s Paused" % who, rows, sel)
		"settings":
			SettingsRows.group = str(d.get("group", "settings"))
			var title := SettingsRows.title()
			m.set_page("%s %s" % [who, title], SettingsRows.lines(slot, true), sel)
		_:
			var icons := look_icons(slot)
			var pet := _pet_key(slot)
			if pet != "":
				icons[KINDS.find("pet")] = Favourites.icon(slot, pet)
			icons[inv_kinds(slot).find("team")] = {texture = UiKit.team_icon(Session.team_of(slot))}
			m.set_page("%s Inventory" % who, _inv_lines(slot), sel, icons)
			m.set_note(NOTE_ALL if Favourites.list(slot).is_empty() else NOTE)
			return
	m.set_note("")


func _picked(row: int, slot: int) -> void:
	if not menus.has(slot):
		return
	var d: Dictionary = menus[slot]
	match str(d.page):
		"main":
			var option := _options(slot)[row]
			match option:
				"Resume":
					close(slot)
				"Inventory":
					d.page = "inv"
					_show(slot, 0)
				"Chat":  # (a pad's way in; the line itself is only this machine's)
					close(slot)
					if is_local(slot):
						Chat.open(int(host._devices.get(slot, InputHub.KB_A)))
				"Settings", "Game rules", "Graphics":
					d.page = "settings"
					d.group = SettingsRows.PAGES[option]
					_show(slot, 0)
				"Full menu":
					host.mini_full(slot, "pause")
				_:
					if host.mini_needs_confirm(option) and str(d.get("confirm", "")) != option:
						d.confirm = option  # first press: ask
						if is_local(slot):
							Sfx.play(&"ui_move")
						_show(slot, row)
					else:
						host.mini_run(slot, option)
		"settings":
			SettingsRows.group = str(d.get("group", "settings"))
			if row == SettingsRows.count(slot):
				d.page = "main"
				_show(slot, _options(slot).find(SettingsRows.title()))
			else:
				_change_setting(slot, row, 1)
		_:
			var lines := _inv_lines(slot)
			var kinds := inv_kinds(slot)
			if row < kinds.size() and kinds[row] == "pet":
				_wear_fav(slot, row, _pet_key(slot))
			elif row < kinds.size():
				_cycle(slot, row, 1)
			elif lines[row] == "Full inventory":
				host.mini_full(slot, "inv")
			elif d.kind == "pause":
				d.page = "main"
				_show(slot, _options(slot).find("Inventory"))
			else:
				close(slot)


func _adjusted(row: int, dir: int, slot: int) -> void:
	if not menus.has(slot):
		return
	var d: Dictionary = menus[slot]
	SettingsRows.group = str(d.get("group", "settings"))
	if d.page == "settings" and row < SettingsRows.count(slot):
		_change_setting(slot, row, dir)
	elif d.page == "inv" and row < inv_kinds(slot).size() and inv_kinds(slot)[row] != "pet":
		_cycle(slot, row, dir)
	elif d.page == "inv" and row < inv_kinds(slot).size():
		d.pet = wrapi(int(d.get("pet", 0)) + dir, 0, Favourites.pet_keys(slot).size())  # (the next pet along)
		if is_local(slot):
			Sfx.play(&"ui_move")
		_show(slot, row)


func _change_setting(slot: int, row: int, dir: int) -> void:
	SettingsRows.group = str(menus[slot].get("group", "settings"))
	# Online: their colour, hat, team and the game rules are the game's, so every machine makes that
	# change (on the same tick: the menu runs on their synced input); the rest are their own machine's.
	if not SettingsRows.game_row(row, slot) and not is_local(slot):
		return
	if SettingsRows.change(row, dir, slot):
		host.mini_apply(slot)
	if is_local(slot):
		Sfx.play(&"ui_confirm")
	_show(slot, row)


## The pet the Pet row shows (its place kept in the menu, "" when there are none to show).
func _pet_key(slot: int) -> String:
	var pets := Favourites.pet_keys(slot)
	if pets.is_empty() or not menus.has(slot):
		return ""
	if not menus[slot].has("pet"):  # (first shown: the one following them, if any)
		menus[slot].pet = 0
		for i in pets.size():
			if Favourites.worn(slot, pets[i]):
				menus[slot].pet = i
				break
	return pets[clampi(int(menus[slot].pet), 0, pets.size() - 1)]


## A favourite on (a worn one off again; a pet brought along or sent home).
func _wear_fav(slot: int, row: int, key: String) -> void:
	var why := Favourites.wear(slot, key)
	if why != "":
		if is_local(slot):
			MapMenus._toast(host, why, slot, false)
			Sfx.play(&"ui_back")
		return
	host.mini_apply(slot)
	if Favourites.kind_of(key) == "pet":
		host.hud.refresh_roster_card(slot)
	if is_local(slot):
		Sfx.play(&"ui_confirm")
	_show(slot, row)


## Colour, hat, costume or trail to the next of what they have on and their favourites (Favourites.choices).
func _cycle(slot: int, row: int, dir: int) -> void:
	var why := ""
	var kind := inv_kinds(slot)[row]
	if kind == "team":
		Session.cycle_team(slot, dir)
		if not Session.teams_on() and is_local(slot):
			MapMenus._toast(host, "Teams are off: turn them on in Game rules", slot, false)
	else:
		why = Favourites.cycle(slot, kind, dir)
	if why != "":
		if is_local(slot):  # (online: only the player's own machine hears their menu)
			MapMenus._toast(host, why, slot, false)
			Sfx.play(&"ui_back")
		return
	host.mini_apply(slot)
	if is_local(slot):
		Sfx.play(&"ui_confirm")
	_show(slot, row)
