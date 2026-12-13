extends Entity

## A rideable mount, one kind per world theme (kind "" picks by theme):
##   lizard (meadow, cave) ... flutter jump, stomps anything (even spikes)
##   yak (snow, castle) ...... fast, grips ice, rams enemies and bricks at a run
##   bat (haunt, manor) ...... extra flaps in the air and a glide
##   horse (west) ............ the fastest: rams enemies at a gallop, leaps higher
##   turtle (pirate) ......... swims: floats in liquid, and you jump off the water
##   camel (desert) .......... two extra hops (one per hump), walks on spikes
##   saucer (alien) .......... hold jump in the air to hover
## Land on it (or GRAB next to it) to ride, GRAB again to hop off. It takes one
## hit for its rider and runs off, to be caught again. In the water a turtle only
## panics a moment, then paddles back to the rider it lost while they tread water
## (Player.paddle_t), and they climb on again by swimming into it. While ridden it
## hides and follows the rider; the rider (Player.mount) does the riding.

const KINDS := {"meadow": "lizard", "cave": "lizard", "snow": "yak", "castle": "yak", "haunt": "bat", "manor": "bat",
	"west": "horse", "pirate": "turtle", "desert": "camel", "alien": "saucer"}
const FLEE_TIME := 1.6
const FLEE_SPEED := 230.0
const COOLDOWN := 0.9        # after a hop-off or a hit, before anyone can climb back on
const WET_FLEE_TIME := 0.35  # turtle hit off in the water: a short panic...
const RETURN_SPEED := 360.0  # ...then back to its rider (faster than they can swim) while they tread water

var kind := "lizard"
var home := Vector2.ZERO
var rider: Player = null
var flee_t := 0.0
var flee_dir := 1.0
var cool_t := 0.0
var lost: Player = null      # turtle: the rider a hit knocked off it, until they're out of the water's grace


func setup() -> void:
	super()
	always_active = true
	kind = str(prop("kind", ""))
	if not KINDS.values().has(kind):
		kind = KINDS.get(theme(), "lizard")
	size = Vector2(52, 44)
	add_body(Vector2(40, 40))
	collision_layer = 0  # nothing stands on it; it only needs to collide with the world itself
	set_sprite("mount_" + kind, "idle")
	home = position


func tick(dt: float) -> void:
	if rider != null:
		position = rider.position + Vector2(0, Tuning.FEET_Y)
		velocity = Vector2.ZERO
		return
	cool_t = maxf(cool_t - dt, 0.0)
	if lost != null and not (_in_play(lost) and lost.paddle_t > 0.0 and lost.mount == "" and not lost.dead):
		lost = null  # out of the water, back on, or gone
	var depth := world.level.liquid_depth(position) if kind == "turtle" else -1.0
	if flee_t > 0.0:
		flee_t -= dt
		velocity.x = flee_dir * FLEE_SPEED
	elif depth >= 0.0 and lost != null:  # paddling back for its rider
		var dx := lost.position.x - position.x
		velocity.x = move_toward(velocity.x, clampf(dx * 5.0, -RETURN_SPEED, RETURN_SPEED), 1800.0 * dt)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * dt)
	velocity.y = minf(velocity.y + Enemy.GRAVITY * dt, 1200.0)
	if depth >= 0.0:  # a turtle floats
		velocity.y = lerpf(velocity.y, (Tuning.TURTLE_SINK - depth) * Tuning.TURTLE_SPRING, 0.25)
	move_and_slide()
	if is_on_wall():
		flee_dir = -flee_dir
	if position.y > world.level.bounds.end.y + 100.0 \
			or (kind != "turtle" and world.level.touches(Rect2(position + Vector2(-4, -12), Vector2(8, 8)), "~")):
		position = home  # lost in a pit or liquid: back where it started
		velocity = Vector2.ZERO
		flee_t = 0.0
		reset_physics_interpolation()


func touch(p: Player) -> void:
	if rider != null or cool_t > 0.0 or not p.can_mount():
		return
	if p.can_stomp(hit_rect().position.y + 10.0) or p.input.just(InputFrame.GRAB) or (kind == "turtle" and p.treading_water()):
		rider = p
		visible = false
		p.mount_on(self)
		Sfx.play(&"mount", position)


## The rider got off (hop) or was hit (flee): back on the ground at `at`.
func release(at: Vector2, flee: bool, from_x: float) -> void:
	var wet := flee and kind == "turtle" and world.level.liquid_depth(at) >= 0.0
	lost = rider if flee and kind == "turtle" else null
	rider = null
	visible = true
	position = at
	velocity = Vector2(0.0, -300.0 if flee else 0.0)
	flee_dir = signf(at.x - from_x) if at.x != from_x else -1.0
	flee_t = (WET_FLEE_TIME if wet else FLEE_TIME) if flee else 0.0
	cool_t = COOLDOWN
	reset_physics_interpolation()


## Still in the game (not dropped out): a lockstep-safe check, the same on every machine.
func _in_play(p: Player) -> bool:
	return is_instance_valid(p) and world.players.has(p)


func _process(_delta: float) -> void:
	if sprite == null or rider != null:
		return
	sprite.flip_h = (flee_dir < 0.0) if flee_t > 0.0 else ((velocity.x < 0.0) if absf(velocity.x) > 20.0 else sprite.flip_h)
	var airborne := not is_on_floor()
	var swimming := kind == "turtle" and world != null and world.level.liquid_depth(position) >= 0.0
	play("run" if flee_t > 0.0 and not swimming else ("flap" if swimming or ((kind == "bat" or kind == "saucer") and airborne) else "idle"))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([rider.slot if rider != null else -1, flee_t, flee_dir, cool_t,
		lost.slot if _in_play(lost) else -1]))
