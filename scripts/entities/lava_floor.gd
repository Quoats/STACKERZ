extends Entity

## The Floor Is Lava's lava (presentation only: Minigame decides who's out): a
## sea of molten rock with bubbles, its surface at Minigame.lava_y as it rises.

func setup() -> void:
	super()
	always_active = true
	z_index = 4


func _ready() -> void:
	material = Lighting.unlit()


func hit_rect() -> Rect2:
	return Rect2()


## Follows the lava on the game's tick, not each drawn frame: its position is part of the state
## every machine compares online, and two machines draw at different rates.
func tick(_dt: float) -> void:
	var mg: Minigame = world.minigame if world != null else null
	if mg != null:
		position.y = mg.lava_y


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var mg: Minigame = world.minigame if world != null else null
	if mg == null:
		return
	var area := world.level.main_rect
	var x0 := area.position.x - position.x
	var w := area.size.x
	var now := Time.get_ticks_msec() / 1000.0
	draw_rect(Rect2(x0, -8.0, w, maxf(area.end.y - position.y, 0.0) + 400.0), Color(1.0, 0.36, 0.05, 0.92))
	draw_rect(Rect2(x0, -8.0, w, 10.0), Color(1.0, 0.85, 0.3, 0.95))
	var seen := get_canvas_transform().affine_inverse() * get_viewport_rect()  # (only the bubbles on screen)
	if seen.position.y > position.y + 20.0 or seen.end.y < position.y - 40.0:
		return
	var from := clampi(floori((seen.position.x - area.position.x) / 64.0) - 1, 0, int(w / 64.0))
	var to := clampi(ceili((seen.end.x - area.position.x) / 64.0) + 1, 0, int(w / 64.0))
	for i in range(from, to):
		var x := x0 + i * 64.0 + 20.0 * DetMath.sin(now * 1.3 + i * 1.7)
		var k := fmod(now * 0.9 + i * 0.37, 1.0)
		draw_circle(Vector2(x, 6.0 - k * 26.0), 5.0 + 4.0 * (1.0 - k), Color(1.0, 0.8, 0.25, 1.0 - k))
