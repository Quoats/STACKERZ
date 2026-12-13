extends Enemy

## Looks exactly like the theme's ? block (except it never blinks). A player
## coming close at its height or above wakes it: teeth out, and it hops after
## them. Stomp it once it's awake, or bonk it from below while it still sleeps,
## like a real block, to knock it out.

enum S { SLEEP, AWAKE }

const NEAR := 2.5 * 64.0
const HOP := Vector2(220.0, -620.0)

var state := S.SLEEP
var wait := 0.4
var disguise: Sprite2D


func setup() -> void:
	super()
	size = Vector2(56, 58)
	harmful = false
	add_body(Vector2(50, 52))
	set_sprite("mimic", "awake")
	sprite.visible = false
	disguise = Sprite2D.new()
	disguise.texture = Art.tile_texture(theme(), "question_0")
	disguise.material = Rainbow.mix_2d_material()  # (a ? box to the life: its rim in the colour of the moment)
	disguise.position = Vector2(0, -32)
	add_child(disguise)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	if state == S.SLEEP:
		for p in world.players:
			# (only someone at its height or above: from below you can still bonk it)
			if not p.is_dead() and absf(p.position.x - position.x) < NEAR and p.position.y + Tuning.FEET_Y < position.y + 8.0 \
					and absf(p.position.y - position.y) < NEAR:
				_wake()
				break
		return
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	if is_on_floor():
		velocity.x = 0.0
		wait -= dt
		play("awake")
		if wait <= 0.0:
			var p := nearest_player(10.0 * TILE)
			if p != null and p.position.x != position.x:
				dir = signf(p.position.x - position.x)
			velocity = Vector2(dir * HOP.x, HOP.y)
			wait = 0.7
			play("jump")
			Sfx.play(&"bump", position, 0.8)
	move_and_slide()
	if sprite != null:
		sprite.flip_h = dir > 0.0


func _wake() -> void:
	state = S.AWAKE
	harmful = true
	wait = 0.4
	disguise.visible = false
	sprite.visible = true
	Sfx.play(&"roar", position, 1.6)
	world.effect("poof", position + Vector2(0, -32))


func touch(p: Player) -> void:
	if dying:
		return
	if state == S.SLEEP:
		if p.velocity.y < 0.0 and p.position.y > position.y - 16.0:
			# a head bonk from below, like hitting a block: out before it wakes
			p.velocity.y = maxf(p.velocity.y, 120.0)
			Sfx.play(&"bump", position)
			disguise.visible = false
			sprite.visible = true
			flip_die(0.0)
		else:
			_wake()
		return
	super(p)


func hit(how: String, from_x: float) -> void:
	if state == S.SLEEP:
		disguise.visible = false
		sprite.visible = true
	super(how, from_x)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, wait]))
