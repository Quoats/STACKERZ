extends Enemy

## King Clucksworth, an overly big rooster king (the bonus boss of the first island): struts after the
## nearest player, then picks one of his moves -
##   peck rush ... head down, he charges across the arena pecking; a wall leaves him dazed
##   flap jump ... a huge flapping leap that slams down, sending a shockwave along the floor both ways
##                 (jump it), and leaves him winded a moment
##   eggs ........ he lays a clutch and lobs them at players (angrier: more of them)
##   feathers .... once he's angry, a flap rains feathers on the arena
## Dazed or winded, a stomp, a pound or a thrown friend hurts him; any other time a stomp just bounces off
## his crown. Beaten, he drops his crown, and his chick (a pet) follows whoever helped (World.boss_defeated).

enum S { SLEEP, STRUT, PECK, DAZED, FLAP, SLAM, WINDED, LAY }

const SHOCK_SPEED := 520.0   # the slam's shockwave, along the floor (px/s)...
const SHOCK_REACH := 900.0   # ...this far each way

var state := S.SLEEP
var timer := 0.0
var hp := 6
var max_hp := 6
var hurt_t := 0.0
var face := -1.0
var moves := 0
var shocks: Array = []       # [x, dir, travelled, hit bits] for each shockwave running along the floor


func setup() -> void:
	super()
	always_active = true
	size = Vector2(150, 176)
	add_body(Vector2(132, 170))
	set_sprite("king_chicken", "strut")
	max_hp = maxi(1, int(prop("hp", 6)))
	hp = max_hp
	stompable = false
	spin_kills = false
	throw_kills = false


func _rage() -> float:
	return float(max_hp - hp)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	hurt_t = maxf(hurt_t - dt, 0.0)
	timer -= dt
	velocity.y = minf(velocity.y + GRAVITY * dt, 1500.0)
	var target := nearest_player()
	_tick_shocks(dt)
	match state:
		S.SLEEP:
			velocity.x = 0.0
			if world.channel(int(prop("channel", 9))):
				_to(S.STRUT, 1.4)
				Sfx.play(&"roar", position, 1.5)
		S.STRUT:
			play("strut")
			_face(target)
			velocity.x = face * (80.0 + _rage() * 10.0)
			if timer <= 0.0:
				_pick(target)
		S.PECK:
			play("peck")
			velocity.x = face * (520.0 + _rage() * 40.0)
		S.DAZED, S.WINDED:
			velocity.x = move_toward(velocity.x, 0.0, 1600.0 * dt)
			play("dazed")
			if timer <= 0.0:
				_to(S.STRUT, maxf(0.8, 1.6 - _rage() * 0.12))
		S.FLAP:
			play("flap")
			if timer <= 0.0 and is_on_floor():  # up he goes
				velocity.y = -1250.0
				velocity.x = face * 260.0 if target == null else clampf((target.position.x - position.x) * 0.9, -420.0, 420.0)
				_to(S.SLAM, 0.0)
				Sfx.play(&"flutter", position, 0.6)
		S.SLAM:
			play("flap" if velocity.y < 0.0 else "slam")
		S.LAY:
			velocity.x = 0.0
			play("lay")
			if timer <= 0.0:
				_lob_eggs()
				_to(S.STRUT, 1.2)
	move_and_slide()
	if state == S.PECK and is_on_wall():
		_to(S.DAZED, maxf(1.6, 2.6 - _rage() * 0.15))
		face = -face
		velocity.x = 0.0
		Sfx.play(&"thud", position)
		world.shake(14.0)
		world.effect("poof", position + Vector2(-face * 70.0, -70.0))
	elif state == S.SLAM and is_on_floor() and velocity.y >= 0.0:
		_to(S.WINDED, maxf(1.1, 1.8 - _rage() * 0.1))
		velocity.x = 0.0
		Sfx.play(&"thud", position, 0.6)
		world.shake(16.0)
		world.effect("poof", position + Vector2(0, -10))
		for d in [-1.0, 1.0]:
			shocks.append([position.x, d, 0.0, 0])
	if sprite != null:
		sprite.flip_h = face > 0.0
		if hurt_t > 0.0:
			play("hurt" if int(hurt_t * 12.0) % 2 == 0 else "dazed")


func _to(s: S, t: float) -> void:
	state = s
	timer = t


## What next: a peck rush, a flap jump, eggs - in turn, the angrier the quicker - and feathers when angry.
func _pick(target: Player) -> void:
	moves += 1
	_face(target)
	match moves % 3:
		1:
			_to(S.PECK, 0.0)
			Sfx.play(&"roar", position, 1.7)
		2:
			_to(S.FLAP, 0.45)
			if hp <= max_hp - 3:
				_feathers()
		_:
			_to(S.LAY, 0.7)
			Sfx.play(&"pop", position, 0.7)


func _face(target: Player) -> void:
	if target != null and absf(target.position.x - position.x) > 40.0:
		face = signf(target.position.x - position.x)


## Eggs lobbed at players in turn, landing where they stand (a little ahead).
func _lob_eggs() -> void:
	var ps := world.alive_players()
	var n := 3 + int(_rage() / 2.0)
	for i in n:
		var tx := position.x + face * (180.0 + i * 120.0)
		if not ps.is_empty():
			var tp: Player = ps[(moves + i) % ps.size()]
			tx = tp.position.x + tp.velocity.x * 0.3
		var vx := clampf((tx - position.x) / 0.9, -700.0, 700.0)
		world.spawn("ball", position + Vector2(face * 40.0, -120.0), {"kind": "egg", "vx": vx, "vy": -620.0 - i * 40.0, "gravity": 1300.0})
	Sfx.play(&"throw", position, 0.8)


## Feathers drift down over the arena (an angry flap).
func _feathers() -> void:
	var r := world.arena_rect if world.arena_rect.size.x > 0.0 else Rect2(position.x - 600.0, position.y - 700.0, 1200.0, 700.0)
	for i in 6:
		var x := r.position.x + r.size.x * (float(i) + 0.5) / 6.0 + float((moves * 37 + i * 61) % 80 - 40)
		world.spawn("ball", Vector2(x, r.position.y + 20.0), {"kind": "egg", "vx": 0.0, "vy": 60.0, "gravity": 500.0})


## The slam's shockwaves run along the floor; a player on the ground there is hurt (once each).
func _tick_shocks(dt: float) -> void:
	for i in range(shocks.size() - 1, -1, -1):
		var w: Array = shocks[i]
		w[0] = float(w[0]) + float(w[1]) * SHOCK_SPEED * dt
		w[2] = float(w[2]) + SHOCK_SPEED * dt
		if int(world.tick_count) % 3 == 0:
			world.effect("poof", Vector2(float(w[0]), position.y - 6.0))
		for p in world.alive_players():
			var bit := 1 << p.slot
			if int(w[3]) & bit or not p.grounded or absf(p.position.y - position.y) > 60.0:
				continue
			if absf(p.position.x - float(w[0])) < 30.0:
				w[3] = int(w[3]) | bit
				p.hurt()
		if float(w[2]) >= SHOCK_REACH:
			shocks.remove_at(i)


func touch(p: Player) -> void:
	if dying or state == S.SLEEP:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top)
	var open := state == S.DAZED or state == S.WINDED
	if hurt_t <= 0.0 and (p.has_star() or (open and (stomp or p.thrown))):
		_take_hit()
		if stomp:
			p.stomp_bounce(-980.0)
		return
	if stomp:  # it bounces off his crown
		p.stomp_bounce(-760.0)
		Sfx.play(&"bump", position, 1.3)
		return
	if not open and hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	Sfx.play(&"boss_hit", position)
	world.shake(8.0)
	_to(S.STRUT, 0.9)
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -90), type)
		for e in world.entities:
			if e.alive and e.type == "ball" and str(e.prop("kind", "")) == "egg":
				e.alive = false
		flip_die(0.0)
		death_t = 2.5


func hit(how: String, _from_x: float) -> void:
	if how == "star" and hurt_t <= 0.0 and state != S.SLEEP and not dying:
		_take_hit()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, face, moves, shocks.size()]))
	for w: Array in shocks:
		out.append_array(PackedFloat64Array([w[0], w[2], w[3]]))
