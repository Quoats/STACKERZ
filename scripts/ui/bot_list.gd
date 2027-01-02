class_name BotList extends Node

## Everyone who isn't playing at this screen (the bots, and online the other players, first), down the left side of it: a slim row each (Hud.Chip, `slim`) with its face, name, hearts,
## coins, pets and power-ups, or its score in a party game - so the cards along the bottom are only for who's playing here. It grows with
## the crew (smaller rows, then more columns), sits clear of whatever else is over on that side (the corner plates,
## the hints, people's cards, a phone's stick), and slides away and back like a drawer: its key (Bindings "bot_list"), or a
## press on its tab. Whether it's open is remembered.
## Rows stacked together are one row, and those on your own stack are on your card (Hud.set_stacks). Drawing only: nothing here touches the game.

const GAP := 10.0
const BIGGEST := 0.9
const SMALLEST := 0.5     # (rows smaller than this go in another column instead)
const COLUMNS := 3

var hud: Hud
var panel: PanelContainer   # the rows, in the HUD's cached picture
var rows: GridContainer
var tab: Button             # ...and its tab over them, live: it takes presses
var _out := 1.0             # how far out it is: 0 away, 1 all of it
var _at := Vector2.INF      # where its tab is, gliding to where there's room
var _k := 1.0
var _words := ""
var _wide := Vector3.ZERO   # every row's name, hearts and coins: as wide as the longest of each


func _init(p_hud: Hud) -> void:
	hud = p_hud
	name = "BotList"
	process_mode = Node.PROCESS_MODE_ALWAYS
	_out = 1.0 if is_open() else 0.0
	panel = PanelContainer.new()
	panel.name = "BotRows"
	var st := UiKit.box(Color(0.03, 0.04, 0.09, 0.55), Color(1, 1, 1, 0.16), 2, 14, 6)
	panel.add_theme_stylebox_override("panel", st)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.z_index = -9  # (with the cards, under the HUD's other pieces)
	panel.visible = false
	rows = GridContainer.new()
	rows.columns = 1
	rows.add_theme_constant_override("h_separation", 6)
	rows.add_theme_constant_override("v_separation", 4)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(rows)
	UiDodge.solid(panel)
	tab = UiKit.pill("Players", "close", Color("#8ab8ff"), toggle)
	tab.name = "BotTab"
	tab.custom_minimum_size.y = 52.0 if Session.phone_web() else 42.0
	tab.visible = false
	UiDodge.solid(tab)


static func is_open() -> bool:
	return bool(Session.settings.get("bot_list", true))


func toggle() -> void:
	Session.set_setting("bot_list", not is_open())
	Sfx.play(&"ui_confirm" if is_open() else &"ui_back")


func _input(event: InputEvent) -> void:
	if rows.get_child_count() == 0 or not InputHub.in_play or not (event is InputEventKey or event is InputEventJoypadButton):
		return
	if not event.is_pressed() or event.is_echo() or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	for d: int in _devices():
		if not InputHub.menu_devices.has(d) and Bindings.get_binds(d, "bot_list").has(Bindings.from_event(d, event)) \
				and (d < 0 or event.device == d):
			toggle()
			return


## Who plays at this machine.
func _devices() -> Array:
	var out := []
	for e: Dictionary in Session.roster:
		var d := int(e.get("device", 0))
		if not BotBrain.is_bot(d) and int(e.get("peer", 1)) == (Net.my_peer() if Net.is_online() else int(e.get("peer", 1))):
			out.append(d)
	return out


func _process(delta: float) -> void:
	var n := rows.get_child_count()
	var up := 0  # (the rows there are to see: a stack shares one, or is on your own card)
	for c in rows.get_children():
		up += int((c as Control).visible)
	var busy := hud._panel.visible or hud.clear_screen != null  # (a menu over the game, the results)
	if tab.visible != (n > 0 and not busy):
		tab.visible = n > 0 and not busy
	if n == 0:
		panel.visible = false
		_at = Vector2.INF
		return
	_out = move_toward(_out, 1.0 if is_open() else 0.0, delta * 4.5)
	panel.visible = _out > 0.0 and up > 0
	_say(n)
	line_up()
	var tab_size := tab.get_combined_minimum_size()
	var screen := hud._root.size
	var off := hud._root.global_position
	var free := _room(screen, off, maxf(tab_size.x, 300.0 * BIGGEST))
	# as few columns as keep the rows a good size
	var one := Vector2(60.0, 30.0)
	for c in rows.get_children():
		one = one.max((c as Control).get_combined_minimum_size())
	var tall := maxf(free.y - free.x - tab_size.y - 6.0, 60.0)
	var best := 1
	var k := 0.0
	for cols in range(1, COLUMNS + 1):
		var down := ceili(maxf(up, 1.0) / cols)
		var fits := minf(BIGGEST, minf(tall / (down * (one.y + 4.0) + 16.0), screen.x * (0.45 if hud.windows.size() < 2 else 0.41) / (cols * (one.x + 6.0) + 16.0)))
		if fits > k + 0.02:
			k = fits
			best = cols
		if k >= SMALLEST + 0.15:
			break
	if rows.columns != best:
		rows.columns = best
	_k = maxf(k, 0.3)
	if panel.size != panel.get_combined_minimum_size():
		panel.size = panel.get_combined_minimum_size()
	if not is_equal_approx(panel.scale.x, _k):
		panel.scale = Vector2(_k, _k)
	tab.size = tab_size
	var want := Vector2(GAP, free.x)
	if _at == Vector2.INF:
		_at = want
	_at = _at.lerp(want, 1.0 - exp(-10.0 * delta))
	if _at.distance_to(want) < 0.6:
		_at = want
	if tab.position != _at.round():
		tab.position = _at.round()
	var slide := 1.0 - pow(1.0 - _out, 3.0)
	var at := Vector2(GAP - (GAP * 2.0 + panel.size.x * _k) * (1.0 - slide), _at.y + tab_size.y + 6.0).round()
	if panel.position != at:  # (only on a move: it makes the HUD's picture again)
		panel.position = at


## Every row the same: its name's space just fits the longest name, and the dividers stand in line.
func line_up() -> void:
	var w := Vector3.ZERO
	var fresh := false
	for c in rows.get_children():
		if c is Hud.Chip:
			w = w.max((c as Hud.Chip).wants())
			fresh = fresh or not (c as Hud.Chip).aligned
	if fresh or _wide != w or _lined != rows.get_child_count():
		_wide = w
		_lined = rows.get_child_count()
		for c in rows.get_children():
			if c is Hud.Chip:
				(c as Hud.Chip).line_up(w)


var _lined := 0


## "Players 8", and the key that opens it.
func _say(n: int) -> void:
	var key := ""
	if not TouchPad.active():
		for d: int in _devices():
			var b := Bindings.hint_bind(d, "bot_list", false)
			if b >= 0:
				key = "  [%s]" % Bindings.bind_name(d, b)
				break
	var words := "Players %d%s" % [n, key]
	if words != _words:
		_words = words
		tab.text = words


## The free stretch down the left side (top, bottom), `wide` across: between what's up there and what's down there.
func _room(screen: Vector2, off: Vector2, wide: float) -> Vector2:
	var right := GAP + wide
	var out := Vector2(14.0, screen.y - 14.0)
	var rects: Array[Rect2] = []
	for c: Control in get_tree().get_nodes_in_group(UiDodge.SOLID):
		if c != panel and c != tab and c.is_visible_in_tree() and not panel.is_ancestor_of(c):
			rects.append(c.get_global_rect())
	rects.append_array(UiDodge.more)
	rects.append_array(TouchPad.keep_out(hud.get_viewport().get_visible_rect().size))
	for r in rects:
		r.position -= off
		if r.size.x < 2.0 or r.size.y < 2.0 or r.position.x > right or r.end.x < 0.0:
			continue
		if r.get_center().y < screen.y * 0.5:
			out.x = maxf(out.x, r.end.y + GAP)
		else:
			out.y = minf(out.y, r.position.y - GAP)
	return out
