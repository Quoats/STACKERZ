extends SceneTree
## Pad probe: lists every connected pad (name, SDL GUID, mapping) and then walks
## through each button of the pad given after -- (default 0), asking for it on
## screen and printing what Godot reports. Run windowed:
##   godot --path . -s res://tests/pad_probe.gd -- <device>
const STEPS := ["A (right face button)", "B (bottom face button)", "X (top face button)", "Y (left face button)",
	"L bumper", "R bumper", "ZL trigger", "ZR trigger", "MINUS", "PLUS", "HOME", "CAPTURE",
	"left stick CLICK", "right stick CLICK", "D-pad UP", "D-pad DOWN", "D-pad LEFT", "D-pad RIGHT",
	"left stick RIGHT", "left stick DOWN", "right stick RIGHT", "right stick DOWN"]
const WAIT := 10.0
var _dev := 0
var _step := -1
var _left := 0.0
var _seen: Array = []
var _held := false
var _label: Label


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_dev = int(args[0]) if args.size() > 0 else 0
	for d in Input.get_connected_joypads():
		print("PAD %d name=%s guid=%s known=%s info=%s" % [d, Input.get_joy_name(d), Input.get_joy_guid(d), Input.is_joy_known(d), Input.get_joy_info(d)])
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 40)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(_label)
	_next()


func _next() -> void:
	if _step >= 0:
		print("STEP %s -> %s" % [STEPS[_step], ", ".join(_seen) if not _seen.is_empty() else "nothing"])
	_step += 1
	_seen = []
	_held = false
	_left = WAIT
	if _step < STEPS.size():
		_label.text = "Pad %d (%d/%d)\nPress and release:\n%s\n\n(skips in %ds)" % [_dev + 1, _step + 1, STEPS.size(), STEPS[_step], int(WAIT)]


func _active() -> Array:
	var now: Array = []
	for b in 40:
		if Input.is_joy_button_pressed(_dev, b):
			now.append("button %d" % b)
	for a in 10:
		var v := Input.get_joy_axis(_dev, a)
		if absf(v) > 0.6:
			now.append("axis %d %s" % [a, "+" if v > 0 else "-"])
	return now


func _process(dt: float) -> bool:
	if _step >= STEPS.size():
		return true
	_left -= dt
	var now := _active()
	for s in now:
		if not _seen.has(s):
			_seen.append(s)
	if not now.is_empty():
		_held = true
	elif _held:
		_next()
		return false
	if _left <= 0.0:
		_next()
	return false
