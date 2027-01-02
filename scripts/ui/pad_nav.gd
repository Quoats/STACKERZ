class_name PadNav extends RefCounted

## Drives any panel of ordinary controls with one player's input, so the lobby's
## mouse panels work from a pad (and the keyboard):
##   Stick / D-pad .... move to the nearest control that way (by where they are on
##                      screen, so any layout works); left / right change a slider
##                      or an option list instead
##   Jump ............. press it (a toggle flips, a list steps, a text box asks for
##                      text: on_text)
##   LB / RB .......... a page with tabs: the next one (root.nav_tab)
##   Back, Esc ........ close (step() returns true), or a page back if it has one (root.nav_back)
## The picked control is tinted and outlined (a tint alone vanished on a button already that colour). The list of controls is read afresh every step,
## so ones that appear, hide or get disabled just work.

const TINT := Color(1.5, 1.35, 0.55)
const REPEAT_WAIT := 0.3   # holding a direction: first repeat after this...
const REPEAT_EVERY := 0.09  # ...then one step this often
const SLIDER_STEPS := 20.0  # a slider's whole range, in steps
const MARK := &"PadNavMark"  # the outline round the picked control

var root: Control:
	set(value):
		if root != null and is_instance_valid(root) and _cur_name != &"":
			_names[root.get_instance_id()] = _cur_name  # (back to it later: the button that opened a panel)
		_unmark()
		root = value
		_cur = null
		_cur_name = _names.get(value.get_instance_id(), &"") if value != null else &""
var _names := {}            # root's instance id -> the name the cursor was on there
var on_text := Callable()   # (LineEdit) -> void: a text box was pressed
var _cur: Control
var _plain := Color.WHITE   # the picked control's own tint, to put back
var _cur_name := &""        # (its name, to find its place again on a redrawn page)
var _axis := Vector2i.ZERO
var _hold := 0.0


## Every control a player can work under `root`, in tree order.
func items() -> Array[Control]:
	var out: Array[Control] = []
	if root != null and is_instance_valid(root):
		_collect(root.call(&"nav_within") if root.has_method(&"nav_within") else root, out)  # (a question over the page: just that)
	return out


func _collect(c: Control, out: Array[Control]) -> void:
	if not c.is_visible_in_tree():
		return
	if c is BaseButton:
		if not (c as BaseButton).disabled:
			out.append(c)
		return
	if c is LineEdit or c is Range:
		if not (c is Slider and not (c as Slider).editable):
			out.append(c)
		return
	for k in c.get_children():
		if k is Control:
			_collect(k, out)


## A redrawn page: the control with the name the cursor was on, else where the page says to start, or the first.
func _same_as_before(list: Array[Control]) -> Control:
	for c in list:
		if c.name == _cur_name:
			return c
	if root.has_method(&"nav_start"):
		var at: Variant = root.call(&"nav_start")
		if at is Control and list.has(at):
			return at
	return list[0]


func selected() -> Control:
	return _cur


## One frame of the player's input. True when they backed out.
func step(f: InputFrame, delta: float) -> bool:
	var list := items()
	if list.is_empty():
		return f.just(InputFrame.BACK)
	if _cur == null or not is_instance_valid(_cur) or not list.has(_cur):
		_pick(_same_as_before(list))
	var d := Vector2i(signi(roundi(f.move_x)), signi(roundi(f.move_y)))
	var go := d != Vector2i.ZERO and d != _axis
	if d != Vector2i.ZERO and d == _axis:
		_hold += delta
		if _hold >= REPEAT_WAIT:
			_hold -= REPEAT_EVERY
			go = true
	else:
		_hold = 0.0
	_axis = d
	if go:
		if d.y != 0:
			_move(list, Vector2(0, d.y))
		elif not _change(d.x):
			_move(list, Vector2(d.x, 0))
	var paged := root.has_method(&"nav_back")  # (Esc / Start goes back a page too; Enter, the same button in play, presses)
	if paged and f.just(InputFrame.PAUSE) and not f.just(InputFrame.BACK) and (Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER)):
		_press()
		return false
	if f.just(InputFrame.BACK) or paged and f.just(InputFrame.PAUSE):
		return not (root.has_method(&"nav_back") and root.call(&"nav_back"))
	if f.just(InputFrame.JUMP):
		_press()
	elif (f.just(InputFrame.NEXT) or f.just(InputFrame.PREV)) and root.has_method(&"nav_tab"):
		root.call(&"nav_tab", 1 if f.just(InputFrame.NEXT) else -1)
	return false


## Left / right on a slider or a list changes it. False if it's neither.
func _change(dir: int) -> bool:
	if _cur is Range:
		var r := _cur as Range
		r.value = clampf(r.value + dir * maxf(r.step, (r.max_value - r.min_value) / SLIDER_STEPS), r.min_value, r.max_value)
		Sfx.play(&"ui_move")
		return true
	if _cur is OptionButton:
		_cycle(_cur as OptionButton, dir)
		return true
	return false


func _cycle(o: OptionButton, dir: int) -> void:
	if o.item_count == 0:
		return
	o.select(wrapi(o.selected + dir, 0, o.item_count))
	o.item_selected.emit(o.selected)
	Sfx.play(&"ui_move")


func _press() -> void:
	if _cur is OptionButton:
		_cycle(_cur as OptionButton, 1)
	elif _cur is BaseButton:
		var b := _cur as BaseButton
		if b.toggle_mode:
			b.button_pressed = not b.button_pressed
		else:
			b.pressed.emit()
	elif _cur is LineEdit and on_text.is_valid():
		on_text.call(_cur)


## To the nearest control in direction `dir`; off the edge, around to the far side.
func _move(list: Array[Control], dir: Vector2) -> void:
	var here := _cur.get_global_rect()
	var at := here.get_center()
	var best: Control = null
	var best_score := INF
	var far: Control = null
	var far_along := -INF
	for c in list:
		if c == _cur:
			continue
		var r := c.get_global_rect()
		var off := r.get_center() - at
		var along := off.dot(dir)
		var side := absf(off.dot(Vector2(dir.y, dir.x)))
		if along > 8.0:
			# one overlapping it across the way counts as straight on (a short box under a wide button was
			# passed over for one further on: the Online page's Code box under Host online game)
			var lined := (r.position.x < here.end.x and r.end.x > here.position.x) if dir.y != 0.0 				else (r.position.y < here.end.y and r.end.y > here.position.y)
			var score := along + (side * 0.1 if lined else side * 3.0)
			if score < best_score:
				best_score = score
				best = c
		elif dir.y != 0.0 and -along - side * 0.25 > far_along:  # (up and down wrap; left and right stop)
			far_along = -along - side * 0.25
			far = c
	var to := best if best != null else far
	if to != null:
		_pick(to)
		Sfx.play(&"ui_move")


func _pick(c: Control) -> void:
	_unmark()
	_cur = c
	if root != null and root.has_method(&"nav_at"):  # (a page that says what the picked one's for)
		root.call(&"nav_at", c)
	_cur_name = c.name
	_plain = c.modulate
	if not c.has_meta(&"nav_plain"):  # (one with colours of its own: the outline says it)
		c.modulate = TINT
	var mark := Panel.new()  # (an outline round it: plain to see whatever colour the control is)
	mark.name = MARK
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Color.WHITE
	box.set_border_width_all(4)
	box.set_corner_radius_all(6)
	mark.add_theme_stylebox_override("panel", box)
	mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	mark.offset_left = -5
	mark.offset_top = -5
	mark.offset_right = 5
	mark.offset_bottom = 5
	c.add_child(mark, false, Node.INTERNAL_MODE_BACK)
	var p := c.get_parent()  # (one inside a scrolling list: scroll to it)
	while p != null and p != root:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c)
			break
		p = p.get_parent()


func _unmark() -> void:
	if _cur != null and is_instance_valid(_cur):
		_cur.modulate = _plain
		var mark := _cur.get_node_or_null(NodePath(MARK))
		if mark != null:
			_cur.remove_child(mark)
			mark.queue_free()
	_cur = null


## Done with it: the picked control goes back to its own colour.
func finish() -> void:
	_unmark()
	root = null
