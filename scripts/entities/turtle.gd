extends Enemy

## Stomp it into its shell, then touch the shell to kick it. A sliding shell
## knocks out every enemy it hits (and hurts players it runs into).

enum S { WALK, SHELL, SPIN }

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
	if tick_death(dt):
		return
	var shell := state != S.WALK
	if shell != _body_is_shell:  # (also after a rollback restores `state`)
		_body_is_shell = shell
		_set_body(SHELL_BODY if shell else WALK_BODY)
	kick_grace = maxf(kick_grace - dt, 0.0)
	match state:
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
	if dying:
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
