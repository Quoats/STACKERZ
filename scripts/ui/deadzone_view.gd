class_name DeadzoneView extends Control

## Controls > Stick deadzones, on the main menu: each stick as a circle with where it is right now
## (the dot) and its deadzones (the blue disc: playing; the gold ring: menus and editors), and a bar
## for each value under it. A stick you've let go of whose dot sits outside the disc is drifting
## (it turns red): raise that deadzone until the dot's inside.

const R := 112.0
const BAR_W := 230.0
const PLAY := Color(0.35, 0.62, 1.0)
const MENU := Color(1.0, 0.82, 0.3)
var device := 0


func _init(p_device: int) -> void:
	device = p_device
	custom_minimum_size = Vector2(R * 4.0 + 520.0, R * 2.0 + 130.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	var font: Font = Hud.toast_font()
	for i in 2:
		var right := i == 1
		var c := Vector2(size.x * (0.25 if not right else 0.75), R + 8.0)
		var play := InputHub.deadzone(right, false)
		var menu := InputHub.deadzone(right, true)
		draw_circle(c, R, Color(0.16, 0.19, 0.3))
		draw_arc(c, R, 0.0, TAU, 72, Color(0.8, 0.85, 1.0), 3.0)
		draw_line(c - Vector2(R, 0), c + Vector2(R, 0), Color(1, 1, 1, 0.08), 2.0)
		draw_line(c - Vector2(0, R), c + Vector2(0, R), Color(1, 1, 1, 0.08), 2.0)
		draw_circle(c, maxf(R * play, 2.0), Color(PLAY, 0.55))
		draw_arc(c, maxf(R * menu, 2.0), 0.0, TAU, 56, MENU, 3.0)
		var raw := InputHub.raw_stick(device, right)
		var m := raw.length()
		var drifting := m > play and m < 0.5  # (out past the deadzone but not really pushed: drift)
		var at := c + raw.limit_length(1.0) * R
		draw_circle(at, 11.0, Color(1.0, 0.35, 0.35) if drifting else Color(0.55, 0.9, 1.0))
		draw_arc(at, 11.0, 0.0, TAU, 24, Color.WHITE, 2.5)
		var y := c.y + R + 30.0
		_text(font, "%s stick   now %.2f%s" % ["Right" if right else "Left", m, "  DRIFT" if drifting else ""],
			Vector2(c.x, y), Color(1.0, 0.5, 0.5) if drifting else Color(0.9, 0.93, 1.0))
		_bar(font, Vector2(c.x - BAR_W * 0.5, y + 16.0), play, PLAY, "playing")
		_bar(font, Vector2(c.x - BAR_W * 0.5, y + 46.0), menu, MENU, "menus")


func _text(font: Font, s: String, centre: Vector2, col: Color) -> void:
	if font == null:
		return
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	draw_string(font, Vector2(centre.x - w * 0.5, centre.y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, col)


## A value bar like the shooters' deadzone screens: filled to `v` of the most it can be.
func _bar(font: Font, at: Vector2, v: float, col: Color, label: String) -> void:
	draw_rect(Rect2(at, Vector2(BAR_W, 20.0)), Color(0.08, 0.09, 0.15))
	draw_rect(Rect2(at, Vector2(BAR_W * v / InputHub.DEADZONE_MAX, 20.0)), col)
	draw_rect(Rect2(at, Vector2(BAR_W, 20.0)), Color(1, 1, 1, 0.35), false, 2.0)
	if font != null:
		draw_string(font, at + Vector2(BAR_W + 10.0, 17.0), "%.2f %s" % [v, label], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
