extends Enemy

## A shark (Pirate Cove). Put it in the top row of a pool: it cruises back and
## forth `range` tiles with only its fin showing, and when a player passes
## above it, it leaps out of the water at them. Stomp or spin it mid-leap.

enum S { SWIM, LEAP }

var state := S.SWIM
var timer := 0.0
var home := Vector2.ZERO
var span := 128.0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(56, 36)
	home = position + Vector2(0, -60)
	position = home
	span = float(prop("range", 2)) * TILE
	speed = float(prop("speed", 70))
	set_sprite("shark", "swim")


func hit_rect() -> Rect2:
	if state == S.SWIM:  # just the fin
		return Rect2(position + Vector2(-14, -36), Vector2(28, 30))
	return super()


func tick(dt: float) -> void:
	if dying:
		tick_death(dt)
		return
	timer -= dt
	match state:
		S.SWIM:
			play("swim")
			position.x += dir * speed * dt
			if absf(position.x - home.x) > span * 0.5:
				position.x = home.x + signf(position.x - home.x) * span * 0.5
				dir = -dir
			var target := nearest_player(5.0 * TILE)
			if target != null and timer <= 0.0 and target.position.y + Tuning.FEET_Y < home.y + 8.0 \
					and absf(target.position.x - position.x) < 2.5 * TILE:
				state = S.LEAP
				dir = signf(target.position.x - position.x) if target.position.x != position.x else dir
				velocity = Vector2(dir * 140.0, -980.0)
				play("leap")
				Sfx.play(&"bubble", position, 0.7)
				world.effect("poof", position)
		S.LEAP:
			velocity.y += 1700.0 * dt
			position += velocity * dt
			if velocity.y > 0.0 and position.y >= home.y:
				position.y = home.y
				velocity = Vector2.ZERO
				state = S.SWIM
				timer = 1.4
				Sfx.play(&"bubble", position, 0.9)
				world.effect("poof", position)
	if sprite != null:
		sprite.flip_h = dir > 0.0
		sprite.rotation = clampf(velocity.y / 1600.0, -0.5, 0.5) * -dir if state == S.LEAP else 0.0


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, position.x, position.y, velocity.x, velocity.y]))
