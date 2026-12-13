extends Enemy

## Lobs rocks / snowballs / fireballs at the nearest player.

var cooldown := 1.5
var throw_anim := 0.0


func setup() -> void:
	super()
	size = Vector2(40, 48)
	add_body(Vector2(32, 44))
	set_sprite("thrower_" + ("snowman" if theme() == "snow" else "goblin"), "idle")
	cooldown = 1.0 + float(id % 4) * 0.3


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	velocity.x = 0.0
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()
	throw_anim = maxf(throw_anim - dt, 0.0)
	play("throw" if throw_anim > 0.0 else "idle")
	var target := nearest_player(9.0 * TILE)
	if target == null:
		return
	if target.position.x != position.x:
		dir = signf(target.position.x - position.x)
	if sprite != null:
		sprite.flip_h = dir < 0.0
	cooldown -= dt
	if cooldown <= 0.0:
		cooldown = 2.4
		throw_anim = 0.3
		var kind := "snowball" if theme() == "snow" else ("fire" if theme() in ["castle", "haunt", "manor"] else "rock")
		if theme() == "pirate":
			kind = "cannonball"
		elif theme() == "alien":
			kind = "venom"
		var vx := clampf((target.position.x - position.x) * 0.9, -380.0, 380.0)
		world.spawn("ball", position + Vector2(dir * 16.0, -44.0), {"vx": vx, "vy": -560.0, "kind": kind})
		Sfx.play(&"throw", position, 1.3)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([cooldown]))
