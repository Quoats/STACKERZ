extends Enemy

## Stomp it into its shell, then touch the shell to kick it - or Grab it (World._lift_prop) and carry it over
## your head, and Grab again to throw it sliding the way you face. A sliding shell knocks out every enemy it hits
## (and hurts players it runs into).

enum S { WALK, SHELL, SPIN, HELD }
const HELD_UP := 70.0  # (carried this far over the holder's feet, as a pot)
var holder: Player = null

const SHELL_TIME := 7.0
const SPIN_SPEED := 520.0
const WALK_BODY := Vector2(32, 34)
const SHELL_BODY := Vector2(30, 24)  # under a crawl space's half block (32 px) a shell slides through

var state := S.WALK
var shell_t := 0.0
var kick_grace := 0.0
var _body_is_shell := false


func setup() -> void:
	super()
	size = Vector2(40, 40)
	speed = float(prop("speed", 55))
	edge_turn = bool(prop("edge_turn", true))
	add_body(WALK_BODY)
	set_sprite("turtle", "walk")


## Resizes the collision box (feet stay put): a shell is low enough for crawl tunnels.
func _set_body(body_size: Vector2) -> void:
	for c in get_children():
		if c is CollisionShape2D:
			((c as CollisionShape2D).shape as RectangleShape2D).size = body_size
			(c as CollisionShape2D).position = Vector2(0, -body_size.y * 0.5)
			return


func is_spinning_shell() -> bool:
	return state == S.SPIN and not dying


func tick(dt: float) -> void:
	if dying and holder != null:  # (knocked out in someone's hands: they're empty-handed again)
		if holder.held_prop == self:
			holder.held_prop = null
		holder = null
	if tick_death(dt):
		return
	var shell := state != S.WALK
	if shell != _body_is_shell:  # (also after a rollback restores `state`)
		_body_is_shell = shell
		_set_body(SHELL_BODY if shell else WALK_BODY)
	kick_grace = maxf(kick_grace - dt, 0.0)
	match state:
		S.HELD:
			if holder == null or holder.dead or holder.is_warping() or holder.held_prop != self:
				_let_go()
				return
			position = holder.position + Vector2(0, -HELD_UP)
			velocity = Vector2.ZERO
		S.WALK:
			walk(dt)
		S.SHELL:
			velocity.x = 0.0
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			shell_t -= dt
			if shell_t <= 0.0:
				# only stand back up where there's room (not under a crawl space's ceiling)
				if test_move(global_transform, Vector2(0, -(WALK_BODY.y - SHELL_BODY.y + 2.0))):
					shell_t = 0.5
				else:
					state = S.WALK
					size = Vector2(40, 40)
					_set_body(WALK_BODY)
					play("walk")
		S.SPIN:
			velocity.x = dir * SPIN_SPEED
			velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
			move_and_slide()
			if is_on_wall():
				world.level.side_bump(position + Vector2(dir * (size.x * 0.5 + 8.0), -size.y * 0.5), dir)  # (Mario's shells)
				dir = -dir
				Sfx.play(&"bump", position)


func touch(p: Player) -> void:
	if dying or state == S.HELD:
		return
	if p.has_star():
		hit("star", p.position.x)
		return
	if p.thrown:
		hit("throw", p.position.x)
		return
	if (p.rolling_attack() or p.ramming()) and state == S.WALK:
		hit("spin", p.position.x)
		return
	var top := hit_rect().position.y
	match state:
		S.WALK:
			if p.can_stomp(top):
				_to_shell()
				p.stomp_bounce()
			else:
				p.hurt()
		S.SHELL:
			var d := signf(position.x - p.position.x)
			dir = d if d != 0.0 else float(p.facing)
			state = S.SPIN
			kick_grace = 0.25
			play("spin")
			Sfx.play(&"kick", position)
			if p.can_stomp(top):
				p.stomp_bounce()
		S.SPIN:
			if p.can_stomp(top):
				_to_shell()
				p.stomp_bounce()
			elif kick_grace <= 0.0:
				p.hurt()


## Grab: lifted over `p`'s head (a resting shell only).
func lift(p: Player) -> void:
	state = S.HELD
	holder = p
	p.held_prop = self
	shell_t = SHELL_TIME  # (it stays tucked in while it's carried, and a while after)
	z_index = 3
	play("shell")
	Sfx.play(&"grab", position)


## Grab again: dropped in front of them, sliding off the way they face.
func throw_from(p: Player) -> void:
	p.held_prop = null
	holder = null
	z_index = 0
	position = p.position + Vector2(p.facing * 30.0, -12.0)
	dir = float(p.facing)
	velocity = Vector2(dir * SPIN_SPEED, 0.0)
	state = S.SPIN
	kick_grace = 0.35  # (doesn't hurt the thrower on its way out)
	play("spin")
	Sfx.play(&"kick", position)


func held_by(p: Player) -> bool:
	return state == S.HELD and holder == p


## No throw arc to draw: it slides along the ground (PassHints).
func throw_path(_max_time: float) -> PackedVector2Array:
	return PackedVector2Array()


func can_lift() -> bool:
	return alive and not dying and state == S.SHELL


func _let_go() -> void:
	if holder != null and holder.held_prop == self:
		holder.held_prop = null
	holder = null
	z_index = 0
	state = S.SHELL
	velocity = Vector2.ZERO


func _to_shell() -> void:
	state = S.SHELL
	shell_t = SHELL_TIME
	size = Vector2(40, 26)
	_set_body(SHELL_BODY)
	play("shell")
	Sfx.play(&"stomp", position)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, shell_t, kick_grace]))
