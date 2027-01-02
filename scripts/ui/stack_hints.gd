class_name StackHints extends Control

## Over the card of anyone here driving a stack of bots (StackSync.drive): what Grab does up there - a tap throws, held it
## takes the stack apart, the ring filling as they hold it (as fast travel's does). Drawing only.

const GAP := 8.0

var hud: Hud
var _plates := {}  # slot -> {plate, ring, key}
var _for := {}     # slot -> who's driving now


func _init(p_hud: Hud) -> void:
	hud = p_hud
	name = "StackHints"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


## The players as they are this tick.
func look(players: Array) -> void:
	_for.clear()
	for p: Variant in players:
		if p.stack_drive and Net.slot_is_mine(p.slot):
			_for[int(p.slot)] = p


func _process(_delta: float) -> void:
	for slot: int in _plates:
		if not _for.has(slot):
			(_plates[slot].plate as Control).visible = false
	for slot: int in _for:
		var p: Variant = _for[slot]
		if not is_instance_valid(p):
			_for.erase(slot)
			return
		if not _plates.has(slot):
			_plates[slot] = _make(slot)
		var d: Dictionary = _plates[slot]
		var plate: Control = d.plate
		plate.visible = not hud._panel.visible and hud.clear_screen == null
		var k := StackSync.hold_k(p)
		var ring: MiniMenu.Ring = d.ring
		if not is_equal_approx(ring.value, maxf(k, 0.0)):
			ring.value = maxf(k, 0.0)
			ring.queue_redraw()
		var card := hud.mini_anchor(slot)
		var size_ := plate.get_combined_minimum_size()
		plate.size = size_
		var over := card.position.y - global_position.y - size_.y - GAP - (Hud.COMPASS_ROOM if not hud.windows.is_empty() else 0.0)
		if hud.mini_from_top(slot):
			over = card.end.y - global_position.y + GAP
		var at := Vector2(clampf(card.get_center().x - global_position.x - size_.x * 0.5, 8.0, maxf(size.x - size_.x - 8.0, 8.0)), over).round()
		for c: Control in get_tree().get_nodes_in_group(&"pad_hints"):  # (over the island's button hints, not across them)
			if c.is_visible_in_tree() and c.modulate.a > 0.1:
				var r := c.get_global_rect()
				r.position -= global_position
				if r.grow(4.0).intersects(Rect2(at, size_)):
					at.y = roundf(r.position.y - size_.y - GAP)
		if plate.position != at:
			plate.position = at


func _make(slot: int) -> Dictionary:
	var plate := Hud._plate()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(plate)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	plate.add_child(row)
	var device := InputHub.KB_A
	for e: Dictionary in Session.roster:
		if int(e.get("slot", -1)) == slot:
			device = int(e.get("device", 0))
	var b := Bindings.hint_bind(device, "grab", false)
	if b >= 0 and not TouchPad.active():
		row.add_child(Hud.key_cap(Bindings.bind_name(device, b), 18))
	else:
		row.add_child(_word("Grab:"))
	row.add_child(_word("Throw"))
	var ring := MiniMenu.Ring.new()
	ring.custom_minimum_size = Vector2(28, 28)
	row.add_child(ring)
	row.add_child(_word("Hold: unstack"))
	return {plate = plate, ring = ring}


func _word(text: String) -> Label:
	var l := UiKit.text(18, Color(0.88, 0.92, 1.0))
	l.text = text
	return l
