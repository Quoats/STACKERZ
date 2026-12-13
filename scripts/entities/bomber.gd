extends Enemy

## A walking bomb. Stomp it and its fuse lights: it stops, flashing, and blows
## up FUSE seconds later, hurting every player close by, knocking out enemies
## and smashing bricks. Kick a lit one (touch it from the side, or spin it) and
## it slides like a shell, still ticking. A thrown friend, a star or a shell sets
## a lit one off at once; while it's still walking they just knock it out.

enum S { WALK, LIT, SLIDE }

const FUSE := 2.5
const SLIDE_SPEED := 380.0
const BLAST := 120.0

var state := S.WALK
var fuse := 0.0
var kick_grace := 0.0


func setup() -> void:
	super()
	size = Vector2(36, 40)
	speed = float(prop("speed", 45))
	edge_turn = bool(prop("edge_turn", true))
	add_body(Vector2(30, 34))
	set_sprite("bomber", "walk")


func is_spinning_shell() -> bool:
	return state == S.SLIDE and not dying


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	kick_grace = maxf(kick_grace - dt, 0.0)
	if state == S.WALK:
		walk(dt)
		return
	if state == S.SLIDE:
		velocity.x = dir * SLIDE_SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * dt)
	velocity.y = minf(velocity.y + GRAVITY * dt, 1200.0)
	move_and_slide()
	if state == S.SLIDE and is_on_wall():
		dir = -dir
		Sfx.play(&"bump", position)
	fuse -= dt
	if fuse <= 0.0:
		explode()


func touch(p: Player) -> void:
	if dying:
		return
	var top := hit_rect().position.y
	if p.has_star() or p.thrown:
		hit("throw", p.position.x)
		return
	match state:
		S.WALK:
			if p.can_stomp(top) or p.pound == Player.Pound.DROP:
				_light()
				p.stomp_bounce()
			elif p.rolling_attack() or p.ramming():
				_light()
				_kick(signf(position.x - p.position.x), p)
			else:
				p.hurt()
		S.LIT:
			if p.can_stomp(top):
				p.stomp_bounce()
			elif kick_grace <= 0.0:
				_kick(signf(position.x - p.position.x), p)
		S.SLIDE:
			if p.can_stomp(top):
				state = S.LIT  # stomping a sliding bomb stops it (still lit!)
				p.stomp_bounce()
			# a sliding bomb doesn't hurt anyone by itself: the blast does


func hit(how: String, from_x: float) -> void:
	if dying:
		return
	match how:
		"spin", "bump":
			if state == S.WALK:
				_light()
			_kick(signf(position.x - from_x), null)
		_:  # throw, star, shell
			if state == S.WALK:
				flip_die(signf(position.x - from_x))
			else:
				explode()


func _light() -> void:
	state = S.LIT
	fuse = FUSE
	velocity.x = 0.0
	play("lit")
	Sfx.play(&"stomp", position)


func _kick(d: float, p: Player) -> void:
	dir = d if d != 0.0 else (float(p.facing) if p != null else 1.0)
	state = S.SLIDE
	kick_grace = 0.25
	Sfx.play(&"kick", position)


## Boom: every player close by is hurt, enemies are knocked out (other lit
## bombs go off too), bricks and crumble blocks shatter.
func explode() -> void:
	if dying:
		return
	dying = true
	harmful = false
	death_t = 0.0
	collision_layer = 0
	visible = false
	var c := position + Vector2(0, -size.y * 0.5)
	for p in world.players:
		if not p.is_dead() and p.position.distance_to(c) < BLAST:
			p.hurt()
	for e in world.entities:
		if e != self and e.alive and e is Enemy and not (e as Enemy).dying and e.hit_rect().get_center().distance_to(c) < BLAST:
			e.hit("throw", c.x)
	world.level.blast_blocks(c, BLAST)
	world.effect("poof", c)
	for k in 6:
		world.effect("poof", c + Vector2.from_angle(k * TAU / 6.0) * 46.0)
	world.shake(9.0)
	Sfx.play(&"boom", c)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, fuse, kick_grace]))
