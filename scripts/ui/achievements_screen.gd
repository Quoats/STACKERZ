extends Control

## The lobby's Achievements screen: the same Achievements menu as in the pause menus (Awards: every achievement, crown,
## seed, scroll...), run by any pad, keyboard, mouse or finger. B / Backspace / Esc / Start goes back to the lobby.

const LOBBY := "res://scenes/lobby.tscn"

var _hub := InputHub.new()
var _devices := {0: InputHub.KB_A}  # (what the menu asks its host: whoever pressed last)
var _menu: Awards
var _view: AwardsView
var _left := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.14)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_menu = Awards.new(self, 0)
	_view = _menu.make_view()
	add_child(_view)
	if TouchPad.active():
		_devices[0] = TouchPad.DEVICE
	for d in InputHub.all_devices():
		_hub.prime(d)
	Music.play("title", 1.0)


func _physics_process(_delta: float) -> void:
	if _left:
		return
	var f := InputFrame.empty()
	for d in InputHub.all_devices():  # (one at a time: whoever's pressing something)
		var g := _hub.poll(d)
		if f.held == 0 and f.move_x == 0.0 and f.move_y == 0.0 and (g.held != 0 or g.pressed != 0 or absf(g.move_x) > 0.3 or absf(g.move_y) > 0.3):
			f = g
			_devices[0] = d
	if InputFrame.steps(f, _menu.step):
		_left = true
		Loading.go(LOBBY)
	else:
		_view.refresh()
