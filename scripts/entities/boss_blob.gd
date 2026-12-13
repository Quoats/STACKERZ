extends Enemy

## World 1 boss: the Blob King. Hops at players in turn (faster as it gets hurt)
## and calls in slime minions every third landing. Stomp its head - or throw a
## friend into it - to land a hit. Wakes when its arena's channel turns on.

enum S { SLEEP, IDLE, AIR }

var state := S.SLEEP
var timer := 0.0
var hp := 5
var max_hp := 5
var jumps := 0
var hurt_t := 0.0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(112, 96)
	add_body(Vector2(100, 86))
	set_sprite("blob_king", "idle")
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
	velocity.y = minf(velocity.y + GRAVITY * dt, 1400.0)
	match state:
		S.SLEEP:
			move_and_slide()
			if world.channel(int(prop("channel", 9))):
				state = S.IDLE
				timer = 1.2
				Sfx.play(&"roar", position)
		S.IDLE:
			velocity.x = 0.0
			move_and_slide()
			play("hurt" if hurt_t > 0.8 else "idle")
			timer -= dt
			if timer <= 0.0:
				_jump()
		S.AIR:
			move_and_slide()
			if is_on_wall():
				velocity.x = -velocity.x * 0.5
			if is_on_floor() and velocity.y >= 0.0:
				_land()


func _jump() -> void:
	var targets := world.alive_players()
	var tx := position.x
	if not targets.is_empty():
		tx = targets[jumps % targets.size()].position.x
	velocity = Vector2(clampf((tx - position.x) / 0.95, -520.0, 520.0), -1050.0 - (max_hp - hp) * 40.0)
	state = S.AIR
	play("jump")
	Sfx.play(&"jump", position, 0.55)


func _land() -> void:
	velocity.x = 0.0
	jumps += 1
	state = S.IDLE
	timer = maxf(0.35, 1.0 - (max_hp - hp) * 0.15)
	Sfx.play(&"thud", position)
	world.shake(12.0)
	if jumps % 3 == 0:
		world.spawn("walker", position + Vector2(-90, -8), {"dir": -1, "skin": "slime"})
		world.spawn("walker", position + Vector2(90, -8), {"dir": 1, "skin": "slime"})


func touch(p: Player) -> void:
	if dying:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top)
	if hurt_t <= 0.0 and (stomp or p.thrown or p.has_star()):
		_take_hit()
		if stomp:
			p.stomp_bounce(-900.0)
		return
	if stomp:
		p.stomp_bounce()
		return
	if hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	Sfx.play(&"boss_hit", position)
	world.shake(6.0)
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -60), type)
		flip_die(0.0)
		death_t = 2.5


func hit(_how: String, _from_x: float) -> void:
	pass


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, jumps, hurt_t]))
