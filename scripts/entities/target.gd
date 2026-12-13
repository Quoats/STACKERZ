extends Entity

## An archery target on a post. An arrow in it powers its channel (opening a
## gate: for good with `latch`, else for `time` seconds) and scores in the
## archery minigame: 3 for the bullseye, 2 for the red ring, 1 for the rest.
## `move` (tiles) slides it up and down that far, `speed` times a second.

const FACE := 0.62  # the round face is the top this much of the sprite

var on_t := 0.0
var flash := 0.0
var hits := 0
var base_y := 0.0
var _h := 0.0  # sprite height


func setup() -> void:
	super()
	always_active = true
	set_sprite("target", "idle")
	var s := Art.sprite_size("target")
	_h = s.y
	size = Vector2(s.x * 0.92, s.y * FACE)
	base_y = position.y


func hit_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y - _h, size.x, size.y)


## Points for an arrow arriving at `at`: closer to the middle scores more.
func points_at(at: Vector2) -> int:
	var d := at.distance_to(hit_rect().get_center()) / (size.x * 0.5)
	return 3 if d < 0.25 else (2 if d < 0.6 else 1)


func on_arrow(by: Player, at: Vector2) -> void:
	hits += 1
	flash = 0.4
	on_t = 1e9 if bool(prop("latch", true)) else float(prop("time", 5.0))
	Sfx.play(&"switch", position, 1.2)
	if world.minigame != null and by != null:
		world.minigame.on_target(by, self, points_at(at))


func tick(dt: float) -> void:
	var amp := float(prop("move", 0.0)) * TILE
	if amp != 0.0:
		position.y = base_y + DetMath.sin(t * float(prop("speed", 1.0)) * TAU) * amp
	flash = maxf(flash - dt, 0.0)
	if sprite != null:
		sprite.play(&"hit" if flash > 0.0 else &"idle")
	if on_t > 0.0:
		on_t -= dt
		world.power_channel(int(prop("channel", 0)))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([on_t, flash, hits]))
