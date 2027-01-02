class_name PowerWheel extends Control

## The radial wheels, drawn over a player's HUD card (each player on this machine their own). Hold a wheel's
## button and its ring opens, one slice a choice; aim with the stick, the mouse or a finger dragged off the
## touch button, let go, and the one you point at happens. The game never stops for it.
##   power (Storage held): your stored power-ups; the pick becomes the one you hold, and the one it takes over
##       from goes into storage in its place. What you hold now shows in the middle.
##   bots: the bot commands (WheelInput.BOT_KINDS), for the bots that take orders from you (BotBrain.obeys).
##   dance: a dance, done by hand.
## This only draws: WheelInput reads the hold and the aim and sends the pick as input, and the host acts on it
## on every machine alike.

const R_OUT := 150.0       # the ring's outside (at size 1)
const R_IN := 60.0         # ...and its hole, where what you hold now shows
const GROW := 20.0         # the slice pointed at reaches out this much further
const GAP := 0.035         # between slices (radians, each side)
const ICON := 46.0
const PILL := 64.0         # room under the ring for the name plate
const OPEN_TIME := 0.14
const CLOSE_TIME := 0.18
const BG := Color(0.04, 0.05, 0.1, 0.6)
const SLICE := Color(0.1, 0.11, 0.18, 0.88)   # UiKit.TILE, see-through
const EDGE := Color(1, 1, 1, 0.18)

var slot := 0
var device := 0
var kind := "power"        # which wheel (WheelInput.KINDS)
var kinds: Array = []      # the power-up wheel: their storage, slice by slice
var labels: Array = []     # each slice's name
var icons: Array = []      # ...and picture (null: its name's drawn in the slice instead)
var held: Array = []       # the power-ups they hold now (the newest last)
var color := Color.WHITE
var _hud: Hud
var _t := 0.0              # 0 to 1 as it opens
var _closing := -1.0       # time since it began to close (-1: open)
var _picked := -1          # closing: the slice they let go on (it flashes)
var _grow: Array[float] = []
var _mouse := Vector2.ZERO  # the mouse's moves since it opened (a keyboard player's aim)


func _init(p_hud: Hud, p_slot: int, p_device: int, p_kind := "power") -> void:
	_hud = p_hud
	slot = p_slot
	device = p_device
	kind = p_kind
	name = "Wheel%d_%s" % [p_slot, p_kind]
	match kind:
		"bots":
			labels = Array(WheelInput.BOT_NAMES)
			for k in WheelInput.BOT_KINDS:
				icons.append(PassHints.signal_texture(k))
		"dance":
			labels = Array(WheelInput.DANCE_NAMES)
			icons.resize(labels.size())
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Session.look_color(Session.color_index_of(p_slot))


## Each of this machine's players holding a wheel's button: their wheel, opened, kept up to date and closed again.
## `wheels` (slot -> PowerWheel) is the host's. The host: a World or a WorldMap (hud, players, lockstep).
static func sync(host: Node, wheels: Dictionary) -> void:
	for p in host.players:
		var s := int(p.slot)
		var dev := device_for(host, s)
		var w: PowerWheel = wheels.get(s)
		if w != null and (not is_instance_valid(w) or w.device != dev):
			wheels.erase(s)
			w = null
		var open := WheelInput.open_kind(dev) if dev != NONE else ""
		if w != null and w.kind != open:
			w.close()
			wheels.erase(s)
			w = null
		if open == "":
			continue
		if w == null:
			w = PowerWheel.new(host.hud, s, dev, open)
			host.hud.add_mini(w)
			wheels[s] = w
			Sfx.play(&"ui_move")
		if open == "power":
			w.set_powers(Session.stored(s), Array(p.powers))
			WheelInput.set_count(dev, w.kinds.size())
	for s: int in wheels.keys():
		if not host.players.any(func(p: Node) -> bool: return int(p.slot) == s):
			(wheels[s] as PowerWheel).close()
			wheels.erase(s)


const NONE := -100000


## The device `slot` is played with on this machine (NONE: a bot, or played on another machine).
static func device_for(host: Node, slot: int) -> int:
	var dev := NONE
	if host.lockstep != null:
		dev = int(host.lockstep.local_devices.get(slot, NONE))
	else:
		dev = int(host._devices.get(slot, NONE))
	return NONE if dev == NONE or BotBrain.is_bot(dev) else dev


## The power-up wheel's slices: every storage slot (Session.STORAGE_MAX, as the inventory shows them; an empty
## one "") in order, with `p_held` (everything they hold now) in the middle.
func set_powers(stored: Array, p_held: Array) -> void:
	held = p_held
	var all := stored.slice(0, Session.STORAGE_MAX)
	while all.size() < Session.STORAGE_MAX:
		all.append("")
	if kinds == all:
		return
	kinds = all
	labels.clear()
	icons.clear()
	for k in kinds:
		labels.append("Empty" if str(k) == "" else str(World.POWER_NAMES.get(str(k), str(k).capitalize())))
		icons.append(null if str(k) == "" else PowerLooks.icon(str(k)))


## Can slice `i` be picked? (An empty slot, or a power-up held already: no.)
func _usable(i: int) -> bool:
	return kind != "power" or (str(kinds[i]) != "" and not held.has(kinds[i]))


func close() -> void:
	if _closing >= 0.0:
		return
	_closing = 0.0
	var last: Dictionary = WheelInput.last_pick.get(device, {})
	_picked = int(last.get("sel", -1)) if Engine.get_physics_frames() - int(last.get("frame", -100)) < 4 \
		and str(last.get("kind", "")) == kind else -1
	if _picked >= 0 and _picked < labels.size() and _usable(_picked):
		Sfx.play(&"powerup" if kind == "power" else &"ui_move")
	else:
		_picked = -1


func _input(event: InputEvent) -> void:
	if _closing >= 0.0 or not Bindings.is_keyboard(device) or not event is InputEventMouseMotion:
		return
	if device != InputHub.KB_A:
		return  # (the mouse is the first keyboard's)
	_mouse = (_mouse + (event as InputEventMouseMotion).relative).limit_length(R_OUT)
	if _mouse.length() > 24.0:
		WheelInput.set_aim(device, _mouse)


func _process(delta: float) -> void:
	if _closing >= 0.0:
		_closing += delta
		if _closing >= CLOSE_TIME:
			queue_free()
			return
	else:
		_t = minf(_t + delta / OPEN_TIME, 1.0)
	var sel := WheelInput.selected(device) if _closing < 0.0 else _picked
	_grow.resize(labels.size())
	for i in labels.size():
		var to := 1.0 if i == sel else 0.0
		_grow[i] = move_toward(_grow[i], to, delta * 9.0)
	_place()
	queue_redraw()


func _k() -> float:
	return clampf(_hud.mini_scale(slot), 0.7, 1.3)


## Over its player's HUD card (under one along the top), kept on the screen.
func _place() -> void:
	var k := _k()
	var card := _hud.mini_anchor(slot)
	var r := (R_OUT + GROW + 12.0) * k
	var c := card.position + Vector2(card.size.x * 0.5, 0.0)
	if _hud.mini_from_top(slot):
		c.y = card.end.y + r + 40.0 * k
	else:
		c.y = card.position.y - r - PILL * k  # (its name plate under the ring clears the card)
	var view := get_viewport_rect().size
	c.x = clampf(c.x, r + 8.0, maxf(view.x - r - 8.0, r + 8.0))
	c.y = clampf(c.y, r + 8.0, maxf(view.y - r - 48.0 * k, r + 8.0))
	global_position = c


func _font() -> Font:
	return Hud.bold_font() if Styles.of("hud") == "3d" else Hud.toast_font()


func _draw() -> void:
	var ease_in := 1.0 - pow(1.0 - _t, 3.0)
	var k := _k() * lerpf(0.55, 1.0, ease_in)
	var a := ease_in
	if _closing >= 0.0:
		var c := _closing / CLOSE_TIME
		k *= 1.0 + 0.12 * c
		a *= 1.0 - c
	if a <= 0.0:
		return
	var n := labels.size()
	var font := _font()
	var sel := WheelInput.selected(device) if _closing < 0.0 else _picked
	draw_circle(Vector2.ZERO, (R_OUT + 10.0) * k, Color(BG, BG.a * a))
	var step := TAU / maxf(n, 1)
	for i in n:
		var g := _grow[i] if i < _grow.size() else 0.0
		var mid := -PI * 0.5 + i * step
		var half := step * 0.5 - (GAP if n > 1 else 0.0)
		var outer := (R_OUT + GROW * g) * k
		var inner := R_IN * k
		var pts := PackedVector2Array()
		var segs := maxi(4, int(24.0 * half / PI) + 4)
		for j in segs + 1:
			pts.append(Vector2.from_angle(mid - half + 2.0 * half * j / segs) * outer)
		for j in segs + 1:
			pts.append(Vector2.from_angle(mid + half - 2.0 * half * j / segs) * inner)
		var mine := not _usable(i)
		var fill := SLICE.lerp(color.darkened(0.25), 0.75 * g)
		draw_colored_polygon(pts, Color(fill, fill.a * a))
		var rim := pts.duplicate()
		rim.append(pts[0])
		draw_polyline(rim, Color(color.lightened(0.3), a) if i == sel else Color(EDGE, EDGE.a * a), (4.0 if i == sel else 2.0) * k, true)
		var tex: Texture2D = icons[i] if i < icons.size() else null
		var at := Vector2.from_angle(mid) * (inner + outer) * 0.5
		if kind == "power" and i < kinds.size() and str(kinds[i]) == "":
			draw_circle(at, 6.0 * k, Color(EDGE, EDGE.a * a))  # (an empty storage slot)
		elif tex != null:
			var sz := ICON * k * (1.0 + 0.3 * g)
			draw_texture_rect(tex, Rect2(at - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(1, 1, 1, a * (0.4 if mine else 1.0)))
		else:  # (no picture: its name, in the slice)
			var fs := 24 if Styles.of("hud") != "3d" else roundi(18.0 + 4.0 * g)  # (the pixel font: 12 px steps)
			_text(font, str(labels[i]), at + Vector2(0, fs * 0.36), fs, Color(Color.WHITE.lerp(UiKit.HEAD_COLOR, g), a))
	# the middle: what you hold now (the power-up wheel), else which wheel it is
	draw_circle(Vector2.ZERO, (R_IN - 6.0) * k, Color(0.03, 0.04, 0.08, 0.92 * a))
	draw_arc(Vector2.ZERO, (R_IN - 6.0) * k, 0.0, TAU, 40, Color(color, a), 3.0 * k, true)
	var small := 24 if Styles.of("hud") != "3d" else 18
	if kind == "power":
		_text(font, "NOW", Vector2(0, -22.0 * k), small, Color(UiKit.HINT_COLOR, a))
		if not held.is_empty():  # (everything held: they stack)
			var m := mini(held.size(), 4)
			var sz := (40.0 if m == 1 else (30.0 if m == 2 else 22.0)) * k
			var cols := mini(m, 2)
			var rows := ceili(m / 2.0)
			for j in m:
				var t := PowerLooks.icon(str(held[held.size() - m + j]))
				if t == null:
					continue
				var cx := (float(j % cols) - (cols - 1) * 0.5) * (sz + 2.0 * k)
				var cy := -6.0 * k + float(j / cols) * (sz + 2.0 * k) - (rows - 1) * sz * 0.25
				draw_texture_rect(t, Rect2(Vector2(cx - sz * 0.5, cy), Vector2(sz, sz)), false, Color(1, 1, 1, a))
		else:
			_text(font, "-", Vector2(0, 16.0 * k), small, Color(UiKit.DIM_COLOR, a))
	else:
		_text(font, "BOTS" if kind == "bots" else "DANCE", Vector2(0, small * 0.36), small, Color(UiKit.HEAD_COLOR, a))
	# under the ring: the name of the one pointed at (or what to do)
	var empty := kind == "power" and not kinds.any(func(x: Variant) -> bool: return str(x) != "")
	var words := "Nothing stored" if n == 0 or empty else str({"power": "Aim, let go to use", "bots": "Aim, let go to tell them",
		"dance": "Aim, let go to dance"}.get(kind, ""))
	var ink := UiKit.HINT_COLOR
	if sel >= 0 and sel < n:
		words = str(labels[sel])
		ink = UiKit.HEAD_COLOR
		if not _usable(sel):
			if str(kinds[sel]) != "":
				words += " (held)"
			ink = UiKit.DIM_COLOR
	var size := 24 if Styles.of("hud") != "3d" else 22
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 28.0
	var box := Rect2(Vector2(-w * 0.5, (R_OUT + GROW + 6.0) * k), Vector2(w, size + 16.0))
	draw_style_box(UiKit.box(Color(0.04, 0.05, 0.1, 0.85 * a), Color(color, a), 3, 12), box)
	_text(font, words, box.get_center() + Vector2(0, size * 0.36), size, Color(ink, a))


func _text(font: Font, s: String, at: Vector2, size: int, ink: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var base := at - Vector2(w * 0.5, 0.0)
	draw_string_outline(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0, 0, 0, ink.a))
	draw_string(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
