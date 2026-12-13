class_name UiSkin

## The pixel UI pieces from the free assets library (UIButtons, picked by
## tools/import_vfx.py into assets/vfx/ui.png): pill buttons, glowing frames
## and a star-handled slider. The lobby wears them all; the editors only the
## frames and sliders (their buttons stay flat, to read easily, and their
## high-contrast theme keeps its plain, bold look); the in-game HUD keeps its own.

static var _sheet: Texture2D


static func _piece(name: String) -> Array:
	return Vfx.data().get("ui", {}).get(name, [])


static func available() -> bool:
	return not _piece("button").is_empty()


static func _tex() -> Texture2D:
	if _sheet == null and Vfx.data().has("ui_sheet"):
		_sheet = load(str(Vfx.data().ui_sheet))
	return _sheet


## A 9-patch of piece `name` (button, button_hover, button_on, button_off,
## frame_cyan / _purple / _green / _orange, track, fill); null if it's missing.
static func box(name: String, content := Vector2(12, 6)) -> StyleBoxTexture:
	var d := _piece(name)
	if d.is_empty() or _tex() == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = _tex()
	sb.region_rect = Rect2(d[0], d[1], d[2], d[3])
	var m := float(d[4])
	sb.texture_margin_left = m
	sb.texture_margin_right = m
	sb.texture_margin_top = m
	sb.texture_margin_bottom = m
	sb.content_margin_left = content.x
	sb.content_margin_right = content.x
	sb.content_margin_top = content.y
	sb.content_margin_bottom = content.y
	return sb


## A whole piece as a texture (the slider's star).
static func icon(name: String) -> AtlasTexture:
	var d := _piece(name)
	if d.is_empty() or _tex() == null:
		return null
	var at := AtlasTexture.new()
	at.atlas = _tex()
	at.region = Rect2(d[0], d[1], d[2], d[3])
	return at


## A panel in one of the glowing frames.
static func frame(colour := "cyan", content := 18.0) -> StyleBoxTexture:
	return box("frame_" + colour, Vector2(content, content))


## Buttons (and drop-downs) in the pills: blue, lighter under the mouse, copper
## when pressed or toggled on, dark when off.
static func dress_buttons(th: Theme, content: Vector2) -> void:
	if not available():
		return
	for type in ["Button", "OptionButton", "MenuButton"]:
		th.set_stylebox("normal", type, box("button", content))
		th.set_stylebox("hover", type, box("button_hover", content))
		th.set_stylebox("pressed", type, box("button_on", content))
		th.set_stylebox("hover_pressed", type, box("button_on", content))
		th.set_stylebox("disabled", type, box("button_off", content))


## Sliders: a dark track, a gold fill and a star to drag.
static func dress_sliders(th: Theme) -> void:
	if not available():
		return
	var track := box("track", Vector2.ZERO)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	th.set_stylebox("slider", "HSlider", track)
	th.set_stylebox("grabber_area", "HSlider", box("fill", Vector2.ZERO))
	th.set_stylebox("grabber_area_highlight", "HSlider", box("fill", Vector2.ZERO))
	th.set_icon("grabber", "HSlider", icon("star"))
	th.set_icon("grabber_highlight", "HSlider", icon("star"))


## The lobby's Theme: pill buttons with the HUD's pixel font, star sliders, framed panels.
static func lobby_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 24
	dress_buttons(th, Vector2(10, 6))
	dress_sliders(th)
	for type in ["Button", "OptionButton"]:
		th.set_font("font", type, Hud.toast_font())
		th.set_font_size("font_size", type, 24)
		th.set_color("font_color", type, Color(0.92, 0.95, 1.0))
		th.set_color("font_hover_color", type, Color(1, 1, 1))
		th.set_color("font_pressed_color", type, Color(1.0, 0.92, 0.7))
		th.set_color("font_disabled_color", type, Color(1, 1, 1, 0.35))
	var f := frame("cyan")
	if f != null:
		th.set_stylebox("panel", "PanelContainer", f)
	return th
