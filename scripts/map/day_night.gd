class_name DayNight extends CanvasLayer

## The island's sky through the day: the sun and the ambient light and the sky dim and turn moonlit blue at night
## (Session.day_clock), a little clock at the top of the screen, and a word at dusk and dawn (levels go into their
## Dark versions at night). Presentation only: the clock itself is the sim's (Session.day_tick).

var env: Environment
var sun: DirectionalLight3D
var _base := {}
var _night := -1
var _label: Label
var say: Callable          # (text) -> shown to everyone (the island's card)


func _init(p_env: Environment, p_sun: DirectionalLight3D, p_say: Callable) -> void:
	env = p_env
	sun = p_sun
	say = p_say
	layer = 20
	name = "DayNight"
	if env != null:
		_base["amb"] = env.ambient_light_energy
		_base["bg"] = env.background_energy_multiplier
		_base["amb_c"] = env.ambient_light_color
	if sun != null:
		_base["sun"] = sun.light_energy
		_base["sun_c"] = sun.light_color
	_label = Label.new()
	_label.add_theme_font_size_override(&"font_size", 18)
	_label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	_label.add_theme_constant_override(&"outline_size", 6)
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector2(-80, 6)
	_label.size = Vector2(160, 26)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


## How dark it is now: 0 in the day, 1 deep in the night (dusk and dawn blend).
static func darkness(c: float) -> float:
	var h := c * 24.0
	if h >= 7.0 and h < 17.0:
		return 0.0
	if h >= 17.0 and h < 19.0:
		return smoothstep(17.0, 19.0, h)
	if h >= 5.0 and h < 7.0:
		return 1.0 - smoothstep(5.0, 7.0, h)
	return 1.0


func _process(_delta: float) -> void:
	var c := Session.day_clock()
	var k := darkness(c)
	if env != null:
		env.ambient_light_energy = float(_base.amb) * lerpf(1.0, 0.45, k)
		env.background_energy_multiplier = float(_base.bg) * lerpf(1.0, 0.35, k)
		env.ambient_light_color = (_base.amb_c as Color).lerp(Color(0.45, 0.55, 0.95), k * 0.6)
	if sun != null:
		sun.light_energy = float(_base.sun) * lerpf(1.0, 0.3, k)
		sun.light_color = (_base.sun_c as Color).lerp(Color(0.55, 0.65, 1.0), k)
	var night := int(Session.is_night())
	if _night >= 0 and night != _night and say.is_valid():
		say.call("Night falls: the levels are in the Dark until morning." if night == 1
			else "Morning! The levels are in the Light again (unless sin keeps you in the Dark).")
	_night = night
	_label.text = ("Night  " if night == 1 else "Day  ") + Session.clock_text()
	_label.modulate = Color(0.75, 0.8, 1.0) if night == 1 else Color(1.0, 0.95, 0.75)
