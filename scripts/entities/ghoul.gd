extends Enemy

## A ghoul (the Spooky Hollow graveyard). Lies hidden under the soil (a little
## mound) until a player comes within `range` tiles, claws its way up, then
## shambles after the nearest player. Stomp it, spin it, throw a friend at it.

enum S { BURIED, RISE, SHAMBLE }

var state := S.BURIED
var timer := 0.0


func setup() -> void:
	super()
	size = Vector2(36, 46)
	speed = float(prop("speed", 40))
	edge_turn = true
	add_body(Vector2(30, 42))
	set_sprite("ghoul", "mound")
	hunter = true  # (once up, it hunts you down: Enemy.walk)
	harmful = false
	stompable = false


func hit_rect() -> Rect2:
	return Rect2() if state == S.BURIED else super()


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	match state:
		S.BURIED:
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if nearest_player(float(prop("range", 4)) * TILE) != null:
				state = S.RISE
				timer = 0.6
				play("rise")
				Sfx.play(&"crumble", position, 0.7)
		S.RISE:
			timer -= dt
			if timer <= 0.0:
				state = S.SHAMBLE
				harmful = true
				stompable = true
				play("walk")
		S.SHAMBLE:
			var target := nearest_player(10.0 * TILE)
			if target != null and absf(target.position.x - position.x) > 8.0:
				dir = signf(target.position.x - position.x)
			walk(dt)


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
