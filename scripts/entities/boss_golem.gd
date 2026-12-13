extends Enemy

## World 2 boss: the Frost Golem. Throws snowballs, then charges across the
## arena. Slamming into a wall shakes icicles loose and leaves it dazed - that's
## the moment to stomp its head or throw a friend at it.

enum S { SLEEP, IDLE, THROW, CHARGE, DAZED }

var state := S.SLEEP
var timer := 0.0
var hp := 5
var max_hp := 5
var throws_left := 0
var thrown_count := 0
var hurt_t := 0.0
var facing := -1.0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(104, 124)
	add_body(Vector2(96, 120))
	set_sprite("frost_golem", "idle")
	max_hp = maxi(1, int(prop("hp", 5)))
	hp = max_hp
	stompable = false
	spin_kills = false
	throw_kills = false


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	hurt_t = maxf(hurt_t - dt, 0.0)
	if sprite != null:
		sprite.modulate.a = 0.45 if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0 else 1.0
		sprite.flip_h = facing < 0.0
	velocity.y = minf(velocity.y + GRAVITY * dt, 1400.0)
	var target := nearest_player()
	match state:
		S.SLEEP:
			velocity.x = 0.0
			if world.channel(int(prop("channel", 9))):
				state = S.IDLE
				timer = 1.5
				Sfx.play(&"roar", position, 0.8)
		S.IDLE:
			velocity.x = 0.0
			play("idle")
			_face(target)
			timer -= dt
			if timer <= 0.0:
				state = S.THROW
				throws_left = 3
				timer = 0.3
		S.THROW:
			velocity.x = 0.0
			_face(target)
			timer -= dt
			play("throw" if timer > 0.25 else "idle")
			if timer <= 0.0:
				if throws_left > 0:
					_throw()
				else:
					state = S.CHARGE
					play("charge")
					Sfx.play(&"roar", position, 1.3)
		S.CHARGE:
			velocity.x = facing * (520.0 + (max_hp - hp) * 35.0)
		S.DAZED:
			velocity.x = 0.0
			play("dazed")
			timer -= dt
			if timer <= 0.0:
				state = S.IDLE
				timer = maxf(0.4, 1.0 - (max_hp - hp) * 0.12)
	move_and_slide()
	if state == S.CHARGE and is_on_wall():
		state = S.DAZED
		timer = 2.6
		Sfx.play(&"thud", position)
		world.shake(14.0)
		_icicles()


func _face(target: Player) -> void:
	if target != null and target.position.x != position.x:
		facing = signf(target.position.x - position.x)


func _throw() -> void:
	var targets := world.alive_players()
	if targets.is_empty():
		throws_left = 0
		return
	var tp: Player = targets[thrown_count % targets.size()]
	thrown_count += 1
	throws_left -= 1
	timer = 0.55
	var vx := clampf((tp.position.x - position.x) * 0.85, -460.0, 460.0)
	world.spawn("ball", position + Vector2(facing * 30.0, -120.0), {"vx": vx, "vy": -640.0, "kind": "snowball"})
	Sfx.play(&"throw", position, 0.8)


func _icicles() -> void:
	var r: Rect2 = world.arena_rect
	if r.size.x <= 0.0:
		return
	for i in 4:
		var x := r.position.x + (i + 0.5) * r.size.x / 4.0 + float((hp * 37 + i * 53) % 90) - 45.0
		world.spawn("ball", Vector2(x, r.position.y + 70.0), {"vx": 0.0, "vy": 0.0, "kind": "snowball", "gravity": 900.0})


func touch(p: Player) -> void:
	if dying:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top)
	if hurt_t <= 0.0 and (p.has_star() or (state == S.DAZED and (stomp or p.thrown))):
		_take_hit()
		if stomp:
			p.stomp_bounce(-950.0)
		return
	if stomp:
		p.stomp_bounce()
		return
	if state != S.DAZED and hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	Sfx.play(&"boss_hit", position)
	world.shake(6.0)
	state = S.IDLE
	timer = 1.2
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -70), type)
		flip_die(0.0)
		death_t = 2.5


func hit(_how: String, _from_x: float) -> void:
	pass


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, throws_left, thrown_count, hurt_t, facing]))
