extends Entity

## A dodgeball (the Dodgeball minigame). It lies around (loose), rides in a
## player's hands (held), or flies (thrown): a flying ball hits the first
## player it reaches other than its thrower (Minigame.on_ball: a hit, or a catch
## if they hold GRAB). It stays live off walls and the ceiling (ricochets count)
## and goes dead once it touches the floor. Throws arc toward the nearest
## opponent you're facing; hold up for a high lob. Loose balls bounce, roll to
## a stop and knock into each other.

enum S { LOOSE, HELD, FLY }

const THROW_SPEED := 1050.0
const LOB := Vector2(560, -820)
const GRAVITY_BALL := 1500.0
const BOUNCE_FLOOR := 0.55
const BOUNCE_WALL := 0.8
const ROLL_FRICTION := 360.0
const AIM_RANGE := 950.0
const RADIUS := 13.0

var state := S.LOOSE
var holder := -1
var thrower := -1


func setup() -> void:
	super()
	always_active = true
	size = Vector2(30, 30)
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = RADIUS
	cs.shape = c
	add_child(cs)
	set_sprite("dodgeball", "spin")
	sprite.offset = Vector2.ZERO


func hit_rect() -> Rect2:
	return Rect2(position - size * 0.5, size)


func loose() -> bool:
	return state == S.LOOSE


func hold(p: Player) -> void:
	state = S.HELD
	holder = p.slot
	velocity = Vector2.ZERO


func throw_from(p: Player) -> void:
	state = S.FLY
	thrower = p.slot
	holder = -1
	position = p.position + Vector2(p.facing * 30.0, -30.0)
	velocity = throw_velocity(p, position)


## Who a throw by `p` would go to right now (a lob, or nobody in range: null).
func throw_target(p: Player) -> Player:
	if p.input != null and p.input.move_y < -0.5:
		return null
	return _aim_at(p, world.minigame != null and world.minigame.mode == "rugby")


## How fast a throw by `p` from `from` would leave their hands right now (PassHints traces it).
func throw_velocity(p: Player, from: Vector2) -> Vector2:
	var v: Vector2
	if p.input != null and p.input.move_y < -0.5:  # a lob
		v = Vector2(LOB.x * p.facing, LOB.y)
	else:
		var target := throw_target(p)
		if target != null:
			# an arc that meets them: straight-ish and fast, dropping onto their middle
			var dx := target.position.x - from.x
			var t := absf(dx) / THROW_SPEED
			var dy := target.position.y - 10.0 - from.y
			var vy := clampf((dy - 0.5 * GRAVITY_BALL * t * t) / maxf(t, 0.05), -760.0, 320.0)
			v = Vector2(signf(dx) * THROW_SPEED, vy)
		else:
			v = Vector2(THROW_SPEED * p.facing, -230.0)
	v.x += p.velocity.x * 0.3
	return v


## Where a throw by `p` would fly, until it reaches who it's aimed at, lands or hits a wall.
func throw_path(p: Player, max_time: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var pos := p.position + Vector2(p.facing * 30.0, -30.0)
	var vel := throw_velocity(p, pos)
	var target := throw_target(p)
	var dt := 1.0 / 60.0
	var t := 0.0
	while t < max_time:
		vel.y = minf(vel.y + GRAVITY_BALL * dt, 1200.0)
		pos += vel * dt
		t += dt
		pts.append(pos)
		if world.level.is_solid_cell(Level.cell_of(pos)):
			break
		if target != null and (target.position.x - pos.x) * signf(vel.x) <= 0.0:
			break
	return pts


func held_by(p: Player) -> bool:
	return state == S.HELD and holder == p.slot


## The nearest opponent in front of `p`, in range (rugby: the nearest teammate: a pass).
func _aim_at(p: Player, teammate := false) -> Player:
	var best: Player = null
	var best_d := AIM_RANGE
	for o in world.players:
		if o == p or o.dead or o.is_warping():
			continue
		if teammate != (Minigame.team_of(o.slot) == Minigame.team_of(p.slot)):
			continue
		var dx := o.position.x - p.position.x
		if dx * p.facing <= 0.0 or absf(o.position.y - p.position.y) > 5.0 * Level.TILE:
			continue
		var d := o.position.distance_to(p.position)
		if d < best_d:
			best = o
			best_d = d
	return best


## The thrower's teammate (the "teams" rule): it flies on past them.
func _ally(p: Player) -> bool:
	var by := world._player(thrower)
	return by != null and Pvp.allies(by, p)


func tick(dt: float) -> void:
	if state == S.HELD:
		var h: Player = world._player(holder)
		if h == null or h.dead:
			state = S.LOOSE
			return
		position = h.position + Vector2(h.facing * 16.0, -34.0)
		velocity = Vector2.ZERO
		return
	velocity.y = minf(velocity.y + GRAVITY_BALL * dt, 1200.0)
	var v0 := velocity
	move_and_slide()
	for i in get_slide_collision_count():
		var n := get_slide_collision(i).get_normal()
		if absf(n.x) > 0.5:  # a wall: it ricochets (and stays live)
			velocity.x = -v0.x * BOUNCE_WALL
		if n.y > 0.5:  # the ceiling
			velocity.y = absf(v0.y) * 0.5
		if n.y < -0.5:  # the floor: a thrown ball is dead once it lands
			if absf(v0.y) > 140.0:  # a bounce (rolling along doesn't count)
				velocity.y = -absf(v0.y) * BOUNCE_FLOOR
				velocity.x *= 0.9
			else:
				velocity.y = 0.0
			if state == S.FLY:
				state = S.LOOSE
	if state == S.FLY:
		var r := hit_rect()
		for p in world.players:
			if p.slot == thrower or _ally(p) or p.dead or p.is_warping() or p.invuln > 0.0 or not r.intersects(p.body_rect()):
				continue
			world.minigame.on_ball(self, thrower, p)
			if state == S.FLY:  # a hit: it bounces off them
				state = S.LOOSE
				velocity = Vector2(-v0.x * 0.25, -320.0)
			break
	elif is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, ROLL_FRICTION * dt)
	_bump_balls()
	if sprite != null:  # (it rolls: spin by the distance it covers)
		sprite.rotation += velocity.x * dt / RADIUS
		sprite.speed_scale = 0.0


## Two balls that touch push apart and trade their speed along the line
## between them (each pair once: the lower id does it).
func _bump_balls() -> void:
	if state == S.HELD:
		return
	for e in world.entities:
		if e == self or e.type != "dodgeball" or not e.alive or e.id < id or e.state == S.HELD:
			continue
		var d: Vector2 = e.position - position
		var dist := d.length()
		if dist >= RADIUS * 2.0 or dist < 0.01:
			continue
		var n := d / dist
		var push := (RADIUS * 2.0 - dist) * 0.5
		position -= n * push
		e.position += n * push
		var va := velocity.dot(n)
		var vb: float = (e.velocity as Vector2).dot(n)
		if va - vb > 0.0:  # closing in: swap the parts along the line (a little lossy)
			velocity += n * (vb - va) * 0.9
			e.velocity += n * (va - vb) * 0.9


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, holder, thrower]))
