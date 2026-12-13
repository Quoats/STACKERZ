extends Enemy

## The Wild West boss: El Toro, a rodeo bull. Paws the ground, then charges
## across the arena; slamming into a wall leaves it dazed, and that's the time
## to stomp it, pound it or throw a friend at it. Stomping it any other time
## only gets you bucked off. Once it's angry it also bucks, sending tumbleweeds
## bounding out both ways when it lands.

enum S { SLEEP, TROT, PAW, CHARGE, DAZED, BUCK }

var state := S.SLEEP
var timer := 0.0
var hp := 5
var max_hp := 5
var hurt_t := 0.0
var face := -1.0
var charges := 0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(116, 84)
	add_body(Vector2(108, 80))
	set_sprite("el_toro", "walk")
	max_hp = maxi(1, int(prop("hp", 5)))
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
	velocity.y = minf(velocity.y + GRAVITY * dt, 1400.0)
	var target := nearest_player()
	match state:
		S.SLEEP:
			velocity.x = 0.0
			if world.channel(int(prop("channel", 9))):
				state = S.TROT
				timer = 1.2
				Sfx.play(&"snort", position, 0.7)
		S.TROT:
			play("walk")
			_face(target)
			velocity.x = face * 90.0
			if timer <= 0.0:
				charges += 1
				if hp <= max_hp - 2 and charges % 3 == 0:
					state = S.BUCK
					velocity.y = -880.0
					velocity.x = face * 120.0
					play("paw")
					Sfx.play(&"roar", position, 0.9)
				else:
					state = S.PAW
					timer = maxf(0.4, 0.8 - _rage() * 0.08)
					Sfx.play(&"snort", position, 0.8)
		S.PAW:
			velocity.x = 0.0
			play("paw")
			_face(target)
			if timer <= 0.0:
				state = S.CHARGE
				Sfx.play(&"roar", position, 1.2)
		S.CHARGE:
			play("charge")
			velocity.x = face * (560.0 + _rage() * 45.0)
		S.DAZED:
			velocity.x = 0.0
			play("dazed")
			if timer <= 0.0:
				state = S.TROT
				timer = 0.8
		S.BUCK:
			if is_on_floor() and velocity.y >= 0.0 and timer <= 0.0:
				_land_buck()
	move_and_slide()
	if state == S.BUCK and is_on_floor():
		_land_buck()
	elif state == S.CHARGE and is_on_wall():
		state = S.DAZED
		timer = maxf(1.6, 2.6 - _rage() * 0.15)
		face = -face
		Sfx.play(&"thud", position)
		world.shake(14.0)
		world.effect("poof", position + Vector2(-face * 60.0, -50.0))
	if sprite != null:
		sprite.flip_h = face > 0.0
		if hurt_t > 0.0:
			play("hurt" if int(hurt_t * 12.0) % 2 == 0 else "dazed")


func _land_buck() -> void:
	if state != S.BUCK or velocity.y < 0.0:
		return
	state = S.TROT
	timer = 1.0
	velocity.x = 0.0
	Sfx.play(&"thud", position, 0.7)
	world.shake(10.0)
	for side in [-1.0, 1.0]:
		world.spawn("tumbleweed", position + Vector2(side * 80.0, -10.0), {"dir": side, "speed": 190})


func _face(target: Player) -> void:
	if target != null and absf(target.position.x - position.x) > 30.0:
		face = signf(target.position.x - position.x)


func touch(p: Player) -> void:
	if dying or state == S.SLEEP:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top)
	if hurt_t <= 0.0 and (p.has_star() or (state == S.DAZED and (stomp or p.thrown))):
		_take_hit()
		if stomp:
			p.stomp_bounce(-950.0)
		return
	if stomp:  # bucked off
		p.stomp_bounce(-780.0)
		Sfx.play(&"snort", position, 1.1)
		return
	if state != S.DAZED and hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	Sfx.play(&"boss_hit", position)
	world.shake(8.0)
	state = S.TROT
	timer = 1.0
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -60), type)
		for e in world.entities:
			if e.alive and e.type == "tumbleweed":
				e.flip_die(0.0)
		flip_die(0.0)
		death_t = 2.5


func hit(how: String, _from_x: float) -> void:
	if how == "star" and hurt_t <= 0.0 and state != S.SLEEP and not dying:
		_take_hit()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, face, charges]))
