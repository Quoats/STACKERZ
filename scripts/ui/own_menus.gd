class_name OwnMenus extends RefCounted

## Online, each player's own full menus - the full inventory, the shop - open side by side, and nobody
## else stops: it plays like couch play, only everyone has their own screen. Every machine steps every
## player's menu off that player's synced input (in slot order), so what they buy, give or put on lands
## the same everywhere; only the machine they play on draws it, and only they stand still meanwhile.
## The host (a World or a WorldMap) provides: players, hud, _devices, _mini (MiniPause: is_local).

var host: Node
var menus: Dictionary = {}  # slot -> {menu: MapMenu, view: Control or null}; a Toad house's is its first player's,
                            # and steps on whoever's turn it is (MapMenus.House: everyone in it waits their turn)
var _panel_slot := -1       # the local player whose menu has the HUD panel (menus without a screen of their own: the shop)


func _init(p_host: Node) -> void:
	host = p_host


func is_open(slot: int) -> bool:
	return menus.has(slot) or _in_house(slot)


func open(menu: MapMenu) -> void:
	var slot := menu.owner_slot()
	if menus.has(slot) or _in_house(slot):
		return
	var view: Control = null
	if host._mini.is_local(slot):
		view = menu.make_view()
		if view != null:
			host.hud.add_child(view)
		Sfx.play(&"pause")
	menus[slot] = {menu = menu, view = view}
	_draw(slot)


## Once a tick, after the inputs are read and before anyone moves: each open menu takes its player's
## input, and they stand still.
func step() -> void:
	var slots: Array = menus.keys()
	slots.sort()
	for slot: int in slots:
		var m: MapMenu = menus[slot].menu
		var p := _player(m.owner_slot())
		if p == null:
			close(slot)
			continue
		MapMenus.quiet = not host._mini.is_local(m.owner_slot())  # (not ours: no sounds)
		var done := m.step(p.input)
		MapMenus.quiet = false
		if done:
			close(slot)
		else:
			_draw(slot)
		for s in _held(slot):
			var q := _player(s)
			if q != null:
				q.input = InputFrame.empty()


func _player(slot: int) -> Node:
	for q in host.players:
		if int(q.slot) == slot:
			return q
	return null


## Who stands still for this menu: its player - or everyone in a Toad house, waiting their turn.
func _held(slot: int) -> Array[int]:
	var out: Array[int] = [slot]
	if menus.has(slot) and menus[slot].menu is MapMenus.House:
		out.assign((menus[slot].menu as MapMenus.House).turns)
	return out


## In a Toad house of this machine's already (waiting for a turn there).
func _in_house(slot: int) -> bool:
	for k: int in menus:
		if _held(k).has(slot):
			return true
	return false


func _draw(slot: int) -> void:
	var d: Dictionary = menus[slot]
	if d.view != null:
		(d.view as Control).call("refresh")
		return
	if not host._mini.is_local(slot) or (_panel_slot >= 0 and _panel_slot != slot and menus.has(_panel_slot)):
		return  # (another machine's player, or another of ours already has the panel)
	_panel_slot = slot
	var m: MapMenu = d.menu
	host.hud.panel_device = int(host._devices.get(m.owner_slot(), -100000))
	host.hud.show_panel(m.title(), m.lines(), m.selected(), 0, m.icons())


func close(slot: int) -> void:
	if not menus.has(slot):
		return
	var d: Dictionary = menus[slot]
	if d.view != null and is_instance_valid(d.view):
		(d.view as Control).queue_free()
	if _panel_slot == slot:
		host.hud.hide_panel()
		_panel_slot = -1
	if host._mini.is_local(slot):
		Sfx.play(&"ui_back")
	menus.erase(slot)


func close_all() -> void:
	for slot: int in menus.keys():
		close(slot)


## The controllers steering one of these here: the D-pad works for them as in any menu (InputHub).
func devices() -> Dictionary:
	var out := {}
	for slot: int in menus:
		if host._mini.is_local(slot):
			out[int(host._devices.get((menus[slot].menu as MapMenu).owner_slot(), 0))] = true
	return out


## For the state hash: who has which menu open.
func state() -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var slots: Array = menus.keys()
	slots.sort()
	for slot: int in slots:
		out.append(slot)
		out.append((menus[slot].menu as MapMenu).sel)
	return out
