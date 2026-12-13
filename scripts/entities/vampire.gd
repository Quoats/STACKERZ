extends Enemy

## A vampire (the Spooky Hollow graveyard). Stalks slowly on foot; every so
## often it turns into a bat and swoops at the nearest player for a few
## seconds, then lands and is a vampire again. Stomp it, spin it, throw a friend.

enum S { WALK, BAT, LAND }

const BAT_TIME := 2.6
const WALK_TIME := 3.2

var state := S.WALK
var timer := 0.0
var _from := Vector2.ZERO


func setup() -> void:
	super()
	size = Vector2(36, 50)
	speed = float(prop("speed", 45))
	edge_turn = true
	add_body(Vector2(30, 46))
	set_sprite("vampire", "walk")
	timer = WALK_TIME * (0.5 + float(id % 4) * 0.2)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	timer -= dt
	match state:
		S.WALK:
			walk(dt)
			if timer <= 0.0:
				var target := nearest_player(8.0 * TILE)
				if target != null:
					state = S.BAT
					timer = BAT_TIME
					_from = position
					collision_mask = 0
					size = Vector2(40, 28)
					play("bat")
					Sfx.play(&"flutter", position, 0.8)
				else:
					timer = 1.0
		S.BAT:
			var target := nearest_player(12.0 * TILE)
			var aim := (target.position + Vector2(0, -30)) if target != null else _from
			velocity = (aim - position).limit_length(1.0) * 260.0 + Vector2(0, DetMath.sin(t * 6.0) * 120.0)
			position += velocity * dt
			if sprite != null and absf(velocity.x) > 1.0:
				sprite.flip_h = velocity.x > 0.0
			if timer <= 0.0:
				state = S.LAND
				timer = 0.4
		S.LAND:
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			velocity.x = 0.0
			collision_mask = 1 | 8
			move_and_slide()
			if timer <= 0.0 and is_on_floor():
				state = S.WALK
				timer = WALK_TIME
				size = Vector2(36, 50)
				play("walk")


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer]))
