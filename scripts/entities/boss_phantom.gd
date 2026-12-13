extends Enemy

## World 3 boss: the Phantom King. Floats high over the arena raining ghost
## fire and calling ghosts to its side, then swoops at a player. If the swoop
## ends on the floor it lies dazed for a moment - the only time it can be hurt
## (stomp its head or throw a friend at it). Gets faster with every hit.

enum S { SLEEP, FLOAT, SUMMON, AIM, SWOOP, DAZED, RISE }

const MAX_GHOSTS := 4

var state := S.SLEEP
var timer := 0.0
var hp := 5
var max_hp := 5
var hurt_t := 0.0
var volleys := 0
var swoop_from := Vector2.ZERO
var swoop_to := Vector2.ZERO
var home := Vector2.ZERO
var area := Rect2()


func setup() -> void:
	super()
	always_active = true
	size = Vector2(96, 104)
	set_sprite("phantom_king", "idle")
	max_hp = maxi(1, int(prop("hp", 5)))
	hp = max_hp
	stompable = false
	spin_kills = false
	throw_kills = false
	home = position
	z_index = 5


func _arena() -> Rect2:
	if world.arena_rect.size.x > 0.0:
		return world.arena_rect
	return Rect2(home.x - 10.0 * TILE, home.y - 9.0 * TILE, 20.0 * TILE, 9.0 * TILE)


func _rage() -> float:
	return float(max_hp - hp)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	hurt_t = maxf(hurt_t - dt, 0.0)
	area = _arena()
	var hover_y := area.position.y + 3.0 * TILE
	var floor_y := area.end.y
	var target := nearest_player()
	if sprite != null:
		var blink := hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0
		sprite.modulate.a = 0.45 if blink else (0.8 if state in [S.FLOAT, S.SUMMON] else 1.0)
		if target != null and state != S.SWOOP:
			sprite.flip_h = target.position.x > position.x
	match state:
		S.SLEEP:
			if world.channel(int(prop("channel", 9))):
				state = S.FLOAT
				timer = 1.5
				volleys = 0
				Sfx.play(&"roar", position, 1.2)
		S.FLOAT:
			play("idle")
			var tx := target.position.x if target != null else area.get_center().x
			tx = clampf(tx + DetMath.sin(t * 1.3) * 3.0 * TILE, area.position.x + 2.0 * TILE, area.end.x - 2.0 * TILE)
			position.x = move_toward(position.x, tx, (140.0 + _rage() * 25.0) * dt)
			position.y = move_toward(position.y, hover_y + DetMath.sin(t * 2.0) * 20.0, 200.0 * dt)
			timer -= dt
			if timer <= 0.0:
				volleys += 1
				if volleys % 3 == 0:
					state = S.SUMMON
					timer = 0.8
				else:
					_volley()
					timer = maxf(0.7, 1.5 - _rage() * 0.15)
					if volleys % 3 == 2:
						state = S.AIM
						timer = 0.6
		S.SUMMON:
			play("cast")
			timer -= dt
			if timer <= 0.0:
				_summon()
				state = S.AIM
				timer = 0.7
		S.AIM:
			play("cast")
			timer -= dt
			if timer <= 0.0 and target != null:
				state = S.SWOOP
				swoop_from = position
				swoop_to = Vector2(clampf(target.position.x, area.position.x + TILE, area.end.x - TILE), floor_y)
				timer = 0.0
				Sfx.play(&"roar", position, 1.6)
			elif timer <= 0.0:
				state = S.FLOAT
				timer = 1.0
		S.SWOOP:
			play("swoop")
			timer += dt
			var dur := maxf(0.45, 0.8 - _rage() * 0.06)
			var k := minf(timer / dur, 1.0)
			position = swoop_from.lerp(swoop_to, k * k)
			sprite.flip_h = swoop_to.x > swoop_from.x
			if k >= 1.0:
				state = S.DAZED
				timer = maxf(1.4, 2.4 - _rage() * 0.15)
				Sfx.play(&"thud", position)
				world.shake(10.0)
		S.DAZED:
			play("dazed")
			timer -= dt
			if timer <= 0.0:
				state = S.RISE
		S.RISE:
			play("idle")
			position.y = move_toward(position.y, hover_y, 420.0 * dt)
			if position.y <= hover_y + 1.0:
				state = S.FLOAT
				timer = 1.0


## Ghost fire: one ball over each of a few players, falling straight down.
func _volley() -> void:
	var targets := world.alive_players()
	if targets.is_empty():
		return
	var n := mini(targets.size(), 2 + int(_rage()))
	for i in n:
		var tp: Player = targets[(volleys + i) % targets.size()]
		world.spawn("ball", Vector2(tp.position.x, area.position.y + TILE), {"vx": 0.0, "vy": 0.0, "kind": "fire", "gravity": 650.0 + _rage() * 60.0})
	Sfx.play(&"throw", position, 0.7)


func _summon() -> void:
	var count := 0
	for e in world.entities:
		if e.alive and e.type == "ghost":
			count += 1
	for i in mini(2, MAX_GHOSTS - count):
		var side := -1.0 if i == 0 else 1.0
		world.spawn("ghost", position + Vector2(side * 90.0, 30.0), {"summoned": true})
	Sfx.play(&"spin", position, 0.6)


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
	if state == S.DAZED and stomp:
		p.stomp_bounce()
		return
	if state != S.DAZED and hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.2
	play("hurt")
	Sfx.play(&"boss_hit", position)
	world.shake(6.0)
	state = S.RISE
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -70), type)
		for e in world.entities:
			if e.alive and e.type == "ghost":
				e.flip_die(0.0)
		flip_die(0.0)
		death_t = 2.5


func hit(_how: String, _from_x: float) -> void:
	pass


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, volleys, swoop_to.x, swoop_to.y]))
