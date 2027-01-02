class_name OwnMenus extends RefCounted

## Each player's own menus - the houses' games and the shop, and online the full inventory - open side by side, and
## nobody else stops. On one screen each sits in its player's part of it (area_of). Every machine steps every
## player's menu off that player's synced input (in slot order), so what they buy, give or put on lands
## the same everywhere; only the machine they play on draws it, and only they stand still meanwhile.
## The host (a World or a WorldMap) provides: players, hud, _devices, _mini (MiniPause: is_local).

var host: Node
var menus: Dictionary = {}  # slot -> {menu: MapMenu, view: Control or null (another machine's player's)}
var after: Dictionary = {}  # slot -> what to do once they've closed theirs (this machine's own business: where it was opened from)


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
		if view == null:
			view = PanelView.new(menu, host)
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
		var done := InputFrame.steps(p.input, m.step)
		MapMenus.quiet = false
		if done:
			close(slot)
			var then: Variant = after.get(slot)
			after.erase(slot)
			if then is Callable:
				(then as Callable).call_deferred()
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
	var view: Control = menus[slot].view
	if view == null:
		return
	if view.has_method(&"fit"):
		view.call(&"fit", area_of(slot))
	view.call(&"refresh")


## Where `slot`'s menu goes: their part of the screen in splitscreen; on a screen they share with someone else here, half
## of it (P1's on the left), a tile each of a grid once more are open (tile); clear of the splitscreen's minimap.
## (`busy`: who has something open to place side by side, the menus unless told: Chat's on-screen keys.)
func area_of(slot: int, busy: Array = menus.keys()) -> Rect2:
	var rect := Rect2(Vector2.ZERO, host.hud.mini_screen())
	var mates: Array = host.players
	if host.has_method(&"view_rect"):
		rect = host.view_rect(slot)
		mates = host.view_mates(slot)
	var here: Array[int] = []
	for q in mates:
		if host._mini.is_local(int(q.slot)) and not BotBrain.is_bot(int(host._devices.get(q.slot, 0))):
			here.append(int(q.slot))
	here.sort()
	if here.size() > 1:
		var open_: Array[int] = here.filter(func(s: int) -> bool: return busy.has(s))
		var n := maxi(open_.size(), 2)
		var col := maxi(open_.find(slot), 0) if open_.size() > 1 else (0 if slot == here[0] else 1)
		rect = tile(rect, n, col)
	if host.has_method(&"minimap_rect"):
		var mm: Rect2 = host.minimap_rect()
		if mm.size.x <= 1.0 or not rect.intersects(mm):
			return rect
		if here.size() <= 1 and mm.position.x > rect.get_center().x:
			# (the minimap in the corner: as much room left free on the other side, so the menu's in the middle of the
			# screen - unless it'd be a lot smaller for it)
			var in_ := rect.end.x - mm.position.x
			var mid := Rect2(rect.position.x + in_, rect.position.y, rect.size.x - in_ * 2.0, rect.size.y)
			if minf(mid.size.x / 1240.0, rect.size.y / 880.0) > minf((rect.size.x - in_) / 1240.0, rect.size.y / 880.0) * 0.86:
				return mid
		var best := Rect2()
		for r: Rect2 in [Rect2(rect.position, Vector2(mm.position.x - rect.position.x, rect.size.y)),
				Rect2(Vector2(mm.end.x, rect.position.y), Vector2(rect.end.x - mm.end.x, rect.size.y)),
				Rect2(rect.position, Vector2(rect.size.x, mm.position.y - rect.position.y)),
				Rect2(Vector2(rect.position.x, mm.end.y), Vector2(rect.size.x, rect.end.y - mm.end.y))]:
			if minf(r.size.x, r.size.y) > 0.0 and minf(r.size.x / 1240.0, r.size.y / 880.0) > minf(best.size.x / 1240.0, best.size.y / 880.0):
				best = r
		if best.size.x > 1.0:
			rect = best
	return rect


## Tile `i` of `n` in `rect`: the grid whose tiles show a menu (about square, laid out small) biggest, a short last row's spread wide.
static func tile(rect: Rect2, n: int, i: int) -> Rect2:
	var cols := n
	var best := 0.0
	for c in range(n, 0, -1):
		var k := minf(rect.size.x / c / 900.0, rect.size.y / ceili(float(n) / c) / 880.0)
		if k > best * 1.01 and (n > 2 or c == 2):
			best = k
			cols = c
	var rows := ceili(float(n) / cols)
	var row := i / cols
	var in_row := cols if row < rows - 1 else n - cols * (rows - 1)
	var size := Vector2(rect.size.x / in_row, rect.size.y / rows)
	return Rect2(rect.position + Vector2(size.x * (i % cols), size.y * row), size)


func close(slot: int) -> void:
	if not menus.has(slot):
		return
	var d: Dictionary = menus[slot]
	if d.view != null and is_instance_valid(d.view):
		(d.view as Control).queue_free()
	if host._mini.is_local(slot):
		Sfx.play(&"ui_back")
	menus.erase(slot)


func close_all() -> void:
	after.clear()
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


## A menu with no screen of its own (the shop), as a panel in its player's part of the screen.
class PanelView extends Control:
	var menu: MapMenu
	var host: Node
	var panel := MenuPanel.new()

	func _init(p_menu: MapMenu, p_host: Node) -> void:
		menu = p_menu
		host = p_host
		name = "PanelView"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(panel)
		panel.tapped.connect(func(row: int, at: float) -> void:
			InputHub.touch_menu(Hud.tap_device(int(host._devices.get(menu.owner_slot(), -100000))),
				Hud.tap_steps(row, menu.selected(), at, not panel.tapped_value)))

	func fit(r: Rect2) -> void:
		if r != Rect2(position, size):
			position = r.position
			size = r.size
			queue_redraw()

	const EVERY := 10         # ticks between looks at a menu nobody's touching (its coins, a picture just drawn)
	var _since := EVERY
	var _picked := -1
	var _room := Vector2.ZERO

	## Its rows are only worked out again when its player does something, or now and then.
	func refresh() -> void:
		_since += 1
		if menu.has_method(&"warm"):
			menu.call(&"warm")
		var p := _player()
		if _since < EVERY and menu.sel == _picked and size == _room and (p == null or not _busy(p.input)):
			return
		_since = 0
		_picked = menu.sel
		_room = size
		panel.room = Vector2(size.x * 0.94, maxf(size.y - 2.0 * minf(size.y * 0.13, 130.0), 160.0))
		panel.show_menu(menu.title(), menu.lines(), menu.selected(), 0, menu.icons(), menu.kept_rows())
		panel.position = ((size - panel.size) * 0.5).max(Vector2.ZERO).round()

	func _player() -> Node:
		for q in host.players:
			if int(q.slot) == menu.owner_slot():
				return q
		return null

	static func _busy(f: InputFrame) -> bool:
		return f != null and (f.held != 0 or f.pressed != 0 or f.move_x != 0.0 or f.move_y != 0.0)
