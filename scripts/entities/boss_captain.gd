extends Enemy

## The Pirate Cove boss: Captain Cannonbeard. Stomps about firing his hand
## cannon and leaping at the crew. Stomps just bounce off his big hat: knock it
## off first (throw a friend at him, ground pound him, or blast him), and while
## he runs for a new one, stomp him.

enum S { SLEEP, WALK, AIM, LEAP, DAZED, HATLESS }

var state := S.SLEEP
var timer := 0.0
var hp := 6
var max_hp := 6
var hurt_t := 0.0
var face := -1.0
var hat_on := true
var shots := 0
var cycles := 0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(72, 112)
	add_body(Vector2(64, 108))
	set_sprite("captain", "walk")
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
	velocity.y = minf(velocity.y + GRAVITY * dt, 1400.0)
	var target := nearest_player()
	match state:
		S.SLEEP:
			velocity.x = 0.0
			if world.channel(int(prop("channel", 9))):
				state = S.WALK
				timer = 1.5
				Sfx.play(&"roar", position, 1.1)
		S.WALK:
			play("walk")
			_face(target)
			velocity.x = face * (80.0 + _rage() * 12.0)
			if timer <= 0.0:
				cycles += 1
				velocity.x = 0.0
				if cycles % 3 == 0:
					state = S.LEAP
					var dx := (target.position.x - position.x) if target != null else face * 200.0
					velocity = Vector2(clampf(dx * 1.1, -520.0, 520.0), -980.0)
					play("jump")
					Sfx.play(&"jump", position, 0.6)
				else:
					state = S.AIM
					shots = 2 + int(_rage() / 2.0)
					timer = 0.5
		S.AIM:
			velocity.x = 0.0
			_face(target)
			play("fire")
			if timer <= 0.0:
				_fire(target)
				shots -= 1
				timer = 0.45
				if shots <= 0:
					state = S.WALK
					timer = maxf(1.0, 2.0 - _rage() * 0.15)
					if cycles % 2 == 0:
						_call_crew()
		S.LEAP:
			if is_on_floor() and velocity.y >= 0.0:
				_land()
		S.DAZED:
			velocity.x = 0.0
			play("hatless")
			if timer <= 0.0:
				state = S.HATLESS
				timer = 4.5
		S.HATLESS:
			play("hatless")
			# runs from the nearest player, looking for his hat
			if target != null and target.position.x != position.x:
				face = -signf(target.position.x - position.x)
			velocity.x = face * 170.0
			if timer <= 0.0:
				_hat_back()
	move_and_slide()
	if state == S.LEAP and is_on_floor() and velocity.y >= 0.0:
		_land()
	if state == S.HATLESS and is_on_wall():
		face = -face
	if sprite != null:
		sprite.flip_h = face > 0.0
		sprite.modulate.a = 0.5 if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0 else 1.0


func _face(target: Player) -> void:
	if target != null and absf(target.position.x - position.x) > 30.0:
		face = signf(target.position.x - position.x)


func _fire(target: Player) -> void:
	var from := position + Vector2(face * 60.0, -62.0)
	var dx := (target.position.x - from.x) if target != null else face * 300.0
	var vx := clampf(dx * 1.0, -560.0, 560.0)
	world.spawn("ball", from, {"vx": vx, "vy": -480.0, "kind": "cannonball", "gravity": 1200.0})
	Sfx.play(&"cannon", from, 0.9)
	world.effect("poof", from)


func _land() -> void:
	if state != S.LEAP:
		return
	state = S.WALK
	timer = 1.2
	velocity.x = 0.0
	Sfx.play(&"thud", position, 0.8)
	world.shake(10.0)


func _call_crew() -> void:
	var out := 0
	for e in world.entities:
		if e.alive and e.type == "walker" and not e.dying:
			out += 1
	if out < 3:
		world.spawn("walker", position + Vector2(-face * 90.0, -10.0), {"dir": -face, "skin": "crab", "speed": 80})
		Sfx.play(&"pop", position, 0.8)


func _knock_hat() -> void:
	hat_on = false
	state = S.DAZED
	timer = 1.0
	harmful = false
	Sfx.play(&"bump", position, 0.7)
	world.effect("poof", position + Vector2(0, -110))
	world.shake(5.0)


func _hat_back() -> void:
	hat_on = true
	harmful = true
	state = S.WALK
	timer = 1.0
	world.effect("sparkle", position + Vector2(0, -110))
	Sfx.play(&"powerup", position, 0.6)


func touch(p: Player) -> void:
	if dying or state == S.SLEEP:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top)
	if hat_on:
		if hurt_t <= 0.0 and (p.thrown or p.has_star() or (stomp and p.pound == Player.Pound.DROP)):
			_knock_hat()
			if stomp:
				p.stomp_bounce(-820.0)
			return
		if stomp:  # clang: it bounces off the hat
			p.stomp_bounce(-700.0)
			Sfx.play(&"bump", position, 1.2)
			return
		if hurt_t <= 0.0:
			p.hurt()
		return
	if hurt_t <= 0.0 and (stomp or p.thrown or p.has_star()):
		_take_hit()
		if stomp:
			p.stomp_bounce(-900.0)


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	Sfx.play(&"boss_hit", position)
	world.shake(8.0)
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -80), type)
		for e in world.entities:
			if e.alive and e.type == "walker":
				e.flip_die(0.0)
		flip_die(0.0)
		death_t = 2.5
		return
	_hat_back()


## A full meter of chips from power-up attacks (Enemy.chip): what a hit does - the hat first.
func full_hit() -> void:
	if hat_on:
		_knock_hat()
	else:
		_take_hit()


func hit(how: String, _from_x: float) -> void:
	if how != "star" or dying or state == S.SLEEP or hurt_t > 0.0:
		return
	if hat_on:
		_knock_hat()
	else:
		_take_hit()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, face, int(hat_on), shots, cycles]))
