extends Enemy

## A mummy (Sunscorch Desert). Shambles after the nearest player. One stomp
## only knocks it into a heap of bandages that wraps itself back up after a
## moment: stomp the heap (or spin it, or throw a friend) to finish it.

enum S { WALK, DOWN }

var state := S.WALK
var timer := 0.0


func setup() -> void:
	super()
	size = Vector2(40, 52)
	speed = float(prop("speed", 38))
	edge_turn = true
	add_body(Vector2(32, 48))
	set_sprite("mummy", "walk")
	hunter = true  # (it hunts you down, up onto platforms too: Enemy.walk)


func hit_rect() -> Rect2:
	if state == S.DOWN:
		return Rect2(position + Vector2(-20, -24), Vector2(40, 24))
	return super()


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	match state:
		S.WALK:
			var target := nearest_player(9.0 * TILE)
			if target != null and absf(target.position.x - position.x) > 10.0:
				dir = signf(target.position.x - position.x)
			walk(dt)
			play("walk")
		S.DOWN:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			timer -= dt
			if timer <= 0.0:
				state = S.WALK
				harmful = true
				Sfx.play(&"crumble", position, 1.3)


func stomped(_p: Player) -> void:
	if state == S.DOWN:
		squash()
		return
	state = S.DOWN
	timer = 2.5
	harmful = false
	play("down")
	Sfx.play(&"stomp", position, 0.8)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
