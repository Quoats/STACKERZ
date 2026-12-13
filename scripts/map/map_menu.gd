class_name MapMenu extends RefCounted

## A menu one player drives on the world map: their storage, the shop, a Toad
## house game (MapMenus). The map holds still while it's open and feeds it that
## player's InputFrame every tick, so (like everything on the map) it plays out
## the same on every machine online. Shown with Hud.show_panel.

const ROWS_SHOWN := 11  # long lists scroll

var map            # WorldMap
var slot := 0
var sel := 0
var _axis := 0
var _side := 0


func _init(p_map, p_slot: int) -> void:
	map = p_map
	slot = p_slot


func title() -> String:
	return ""


## The lines to show (header lines first, then the rows).
func lines() -> Array:
	return []


## Which line is highlighted (-1: none).
func selected() -> int:
	return -1


func owner_slot() -> int:
	return slot


## A screen of its own to draw this menu with (refresh() is called every tick
## it's open), or null for the HUD's text panel.
func make_view() -> Control:
	return null


## One tick of the owner's input. Returns true when the menu closes.
func step(_f: InputFrame) -> bool:
	return true


## Up/down: -1 / +1 on the first tick it's pushed, else 0.
func _vertical(f: InputFrame) -> int:
	var dir := signi(roundi(f.move_y))
	var edge := dir if dir != 0 and dir != _axis else 0
	_axis = dir
	return edge


func _horizontal(f: InputFrame) -> int:
	var dir := signi(roundi(f.move_x))
	var edge := dir if dir != 0 and dir != _side else 0
	_side = dir
	return edge


func _confirm(f: InputFrame) -> bool:
	return f.just(InputFrame.JUMP) or f.just(InputFrame.GRAB) or f.just(InputFrame.POUND)


func _back(f: InputFrame) -> bool:
	return f.just(InputFrame.BACK) or f.just(InputFrame.PAUSE) or f.just(InputFrame.SPIN)


## A scrolling window of `rows` around `sel`: [shown rows, index of sel among them].
## Little pictures for some of the lines (line -> {texture, material, modulate}): Hud.show_panel draws them.
func icons() -> Dictionary:
	return {}


## (lines at the top, lines at the bottom) that stay put when the panel has to scroll a long list on a
## small screen: a menu's own heading lines (MenuPanel keeps them; only the list between scrolls).
func kept_rows() -> Vector2i:
	return Vector2i.ZERO


func _window(rows: Array) -> Array:
	if rows.size() <= ROWS_SHOWN:
		return [rows, sel]
	var first := clampi(sel - ROWS_SHOWN / 2, 0, rows.size() - ROWS_SHOWN)
	var shown: Array = rows.slice(first, first + ROWS_SHOWN)
	if first > 0:
		shown[0] = "^ more ^"
	if first + ROWS_SHOWN < rows.size():
		shown[shown.size() - 1] = "v more v"
	return [shown, sel - first]


## A deterministic pick in [0, n) for this player and moment (same on every machine).
func _roll(n: int, salt := 0) -> int:
	return absi(hash(Vector3i(map.tick, slot * 7919 + salt, 104729))) % maxi(n, 1)
