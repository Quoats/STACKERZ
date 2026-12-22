class_name LobbyMini extends CanvasLayer

## The little inventory (MiniPause) in the lobby, as in play: the inventory button (Tab, View, Minus) pops it out of
## that player's card, everyone else carries on, and holding the button opens the full one. This stands in for
## the World or WorldMap, and for its Hud (the cards here are the lobby's).

var lobby: Node
var hud = self           # (what MiniMenu asks of a Hud, below)
var players: Array = []
var lockstep = null      # (every player whose menu opens here is this machine's)
var _devices: Dictionary = {}
var mini: MiniPause
var _count := 0


func _init(p_lobby: Node) -> void:
	lobby = p_lobby
	name = "LobbyMini"
	layer = 5
	mini = MiniPause.new(self)


func is_open(slot: int) -> bool:
	return mini.is_open(slot)


## Opens `slot`'s (its things read from Session.roster, made from the lobby: Lobby._lobby_roster).
func open(slot: int, device: int) -> void:
	_devices[slot] = device
	_count = Net.lobby.size()
	mini.open(slot, "inv")
	mini.arrange()


## One tick of its player's input.
func step(slot: int, f: InputFrame, dt: float) -> void:
	(mini.menus[slot].menu as MiniMenu).nav(f, dt)
	if not mini.is_open(slot):
		Net.economy_edit(slot)  # (a guest: what it changed goes to the host's save, as from the full one)
	mini.arrange()


## Someone came or went (the cards moved along), or the round's starting: all away.
func check() -> void:
	if not mini.menus.is_empty() and (Net.in_round or Net.lobby.size() != _count):
		mini.close_all()


# --- as the host ---

func mini_options() -> Array[String]:
	return []


func mini_can_open(_p, _kind: String) -> bool:
	return true


func mini_run(_slot: int, _option: String) -> void:
	pass


func mini_needs_confirm(_option: String) -> bool:
	return false


func mini_full(slot: int, _kind: String) -> void:
	mini.close_all()
	Net.economy_edit(slot)
	lobby._open_lobby_inventory(slot)


func mini_has_full_inventory() -> bool:
	return true


func mini_apply(slot: int) -> void:
	lobby._inv_changed(slot)


# --- as the Hud ---

func flash(text: String, _t := 1.6, _icon = null, _c := Color.WHITE) -> void:
	Session._screen_note(text)


func refresh_roster_card(_slot: int) -> void:
	pass


func add_mini(m: Control) -> void:
	add_child(m)


func mini_screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func mini_scale(_slot: int) -> float:
	return 1.0


func _card(slot: int) -> Rect2:
	var c: Control = lobby._cards[slot].card if slot < lobby._cards.size() else null
	if c == null or not c.is_inside_tree():
		var s := mini_screen()
		return Rect2(s.x * 0.5 - 100.0, s.y * 0.5, 200.0, 0.0)
	return Rect2(c.get_global_transform_with_canvas().origin, c.size * c.get_global_transform_with_canvas().get_scale())


## Down from a card in the top half of the screen, up from one in the bottom half.
func mini_from_top(slot: int) -> bool:
	return _card(slot).get_center().y < mini_screen().y * 0.5


## Its card, moved over just enough that the menu out of it stays on the screen.
func mini_anchor(slot: int) -> Rect2:
	var r := _card(slot)
	if mini.is_open(slot):
		var h := (mini.menus[slot].menu as MiniMenu).footprint(1.0).y + 6.0
		if mini_from_top(slot):
			r.position.y = minf(r.position.y, mini_screen().y - h - r.size.y)
		else:
			r.position.y = maxf(r.position.y, h)
	return r
