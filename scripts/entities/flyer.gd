extends Enemy

## Flies a figure-eight patrol (or bobs up and down). Stomping knocks it down.

var origin := Vector2.ZERO
var span := 192.0
var vertical := false
var rate := 1.0
const SKINS := {"meadow": "bird", "snow": "bird", "west": "vulture", "desert": "vulture", "pirate": "gull", "alien": "saucer"}


func setup() -> void:
	super()
	size = Vector2(40, 28)
	origin = position + Vector2(0, -16)
	span = float(prop("range", 3)) * TILE
	vertical = bool(prop("vertical", false))
	rate = float(prop("speed", 1.0))
	set_sprite("flyer_" + str(SKINS.get(theme(), "bat")), "fly")


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	var s := DetMath.sin(t * rate * 1.6)
	var prev := position
	if vertical:
		position = origin + Vector2(0, s * span * 0.5)
	else:
		position = origin + Vector2(s * span * 0.5, DetMath.sin(t * rate * 3.2) * 10.0)
	velocity = (position - prev) * 60.0
	if sprite != null and absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x > 0.0


func stomped(_p: Player) -> void:
	flip_die(0.0)
