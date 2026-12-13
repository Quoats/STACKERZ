extends Enemy

## A goggled rider on a cloud, high up. It drifts over the group and drops
## spiky enemies on them every few seconds (at most MAX_KIDS of its own at a
## time). Stomp it (jump off a friend's head!), spin it or throw a friend at it.

const DRIFT := 150.0
const EVERY := 3.2
const MAX_KIDS := 3
const LEASH := 14.0 * 64.0  # never strays further than this from where it was placed

var home := Vector2.ZERO
var cooldown := 2.0
var throw_anim := 0.0
var kids: Array[Entity] = []


func setup() -> void:
	super()
	size = Vector2(56, 46)
	home = position
	set_sprite("dropper", "fly")
	z_index = 4


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	throw_anim = maxf(throw_anim - dt, 0.0)
	var p := nearest_player(LEASH * 1.5)
	var goal_x := home.x
	if p != null:
		goal_x = clampf(p.position.x + 48.0 * DetMath.sin(t * 0.8), home.x - LEASH, home.x + LEASH)
	var prev := position
	position.x = move_toward(position.x, goal_x, DRIFT * dt)
	position.y = home.y + DetMath.sin(t * 1.7) * 8.0
	velocity = (position - prev) / dt
	if sprite != null and absf(velocity.x) > 1.0:
		sprite.flip_h = velocity.x > 0.0
	# (Untyped: a kid freed since can't be passed as an Entity. Freed or not yet, a
	# removed kid is never alive, so the result doesn't depend on frame timing.)
	kids = kids.filter(func(k: Variant) -> bool: return is_instance_valid(k) and (k as Entity).alive)
	cooldown -= dt
	if p != null and cooldown <= 0.0 and kids.size() < MAX_KIDS and absf(p.position.x - position.x) < 3.0 * TILE:
		cooldown = EVERY
		throw_anim = 0.35
		var d := signf(p.position.x - position.x)
		var kid := world.spawn("spiky", position + Vector2(0, -16.0), {"dir": d if d != 0.0 else -1.0})
		if kid != null:
			kid.velocity = Vector2(0.0, -320.0)
			kids.append(kid)
		Sfx.play(&"throw", position, 1.2)
	play("throw" if throw_anim > 0.0 else "fly")


func stomped(_p: Player) -> void:
	flip_die(0.0)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([cooldown, throw_anim, kids.size()]))
