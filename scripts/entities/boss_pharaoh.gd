extends Enemy

## The Sunscorch Desert boss: the Pharaoh. Floats high over his tomb, gliding
## from wall to wall, raining fire down and raising mummies. He's out of a
## jump's reach from the floor: drop onto him from the top ledge, jump off a
## friend's head, or get thrown at him. Each hit makes him vanish and reappear
## somewhere else.

enum S { SLEEP, FLOAT, CAST, VANISH }

const LIFT := 4.6  # tiles from the floor to his feet

var state := S.SLEEP
var timer := 0.0
var hp := 5
var max_hp := 5
var hurt_t := 0.0
var face := -1.0
var casts := 0
var floor_y := 0.0
var phase := 0.0
var left_x := 0.0
var right_x := 0.0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(76, 116)
	set_sprite("pharaoh", "float")
	max_hp = maxi(1, int(prop("hp", 5)))
	hp = max_hp
	stompable = false
	spin_kills = false
	throw_kills = false
	floor_y = position.y
	left_x = position.x - 6.0 * TILE
	right_x = position.x + 6.0 * TILE
	position.y = floor_y - 2.0 * TILE  # sleeping in his sarcophagus spot, low


func _rage() -> float:
	return float(max_hp - hp)


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	hurt_t = maxf(hurt_t - dt, 0.0)
	timer -= dt
	var target := nearest_player()
	match state:
		S.SLEEP:
			if world.channel(int(prop("channel", 9))):
				var r: Rect2 = world.arena_rect
				if r.size.x > 0.0:
					left_x = r.position.x + 2.5 * TILE
					right_x = r.end.x - 2.5 * TILE
				state = S.FLOAT
				timer = 2.0
				Sfx.play(&"roar", position, 0.5)
		S.FLOAT:
			play("float")
			phase += dt * (0.5 + _rage() * 0.08)
			var want := Vector2(lerpf(left_x, right_x, 0.5 + 0.5 * DetMath.sin(phase)),
				floor_y - LIFT * TILE + DetMath.sin(phase * 3.0) * 14.0)
			position = position.move_toward(want, 260.0 * dt)
			if target != null and absf(target.position.x - position.x) > 20.0:
				face = signf(target.position.x - position.x)
			if timer <= 0.0:
				state = S.CAST
				timer = 0.8
				Sfx.play(&"secret", position, 0.6)
		S.CAST:
			play("cast")
			if timer <= 0.0:
				casts += 1
				if casts % 2 == 1 or hp <= 2:
					_fire_rain()
				if casts % 2 == 0 or hp <= 2:
					_raise_mummies()
				state = S.FLOAT
				timer = maxf(1.6, 3.0 - _rage() * 0.25)
		S.VANISH:
			if timer <= 0.0:
				# reappear on the far side of the arena from the nearest player
				var mid := (left_x + right_x) * 0.5
				var side := -1.0 if target != null and target.position.x > mid else 1.0
				phase = DetMath.asin(side) if side != 0.0 else 0.0
				position = Vector2(lerpf(left_x, right_x, 0.5 + 0.5 * side), floor_y - LIFT * TILE)
				world.effect("sparkle", position + Vector2(0, -60))
				Sfx.play(&"beam_in", position, 0.6)
				state = S.FLOAT
				timer = 1.6
	if sprite != null:
		sprite.flip_h = face > 0.0
		sprite.visible = state != S.VANISH
		if hurt_t > 0.0 and state != S.VANISH:
			play("hurt" if int(hurt_t * 12.0) % 2 == 0 else "float")


func _fire_rain() -> void:
	var r: Rect2 = world.arena_rect
	var x0 := left_x - 2.0 * TILE
	var x1 := right_x + 2.0 * TILE
	var top := floor_y - 10.0 * TILE
	if r.size.x > 0.0:
		x0 = r.position.x + TILE
		x1 = r.end.x - TILE
		top = r.position.y + TILE
	var n := 5 + int(_rage())
	for i in n:
		var x := x0 + (i + 0.5) * (x1 - x0) / n + float((casts * 41 + i * 67) % 80) - 40.0
		world.spawn("ball", Vector2(x, top), {"vx": 0.0, "vy": 0.0, "kind": "fire", "gravity": 700.0 + i * 30.0})
	Sfx.play(&"boom", position, 1.4)


func _raise_mummies() -> void:
	var out := 0
	for e in world.entities:
		if e.alive and e.type == "mummy" and not e.dying:
			out += 1
	for i in mini(2, 3 - out):
		var x := lerpf(left_x, right_x, 0.2 if i == 0 else 0.8)
		world.spawn("mummy", Vector2(x, floor_y - 4.0), {"speed": 50})
		world.effect("poof", Vector2(x, floor_y - 30.0))
	Sfx.play(&"crumble", position, 0.6)


func touch(p: Player) -> void:
	if dying or state == S.SLEEP or state == S.VANISH:
		return
	var top := hit_rect().position.y
	var stomp := p.can_stomp(top)
	if hurt_t <= 0.0 and (stomp or p.thrown or p.has_star()):
		_take_hit()
		if stomp:
			p.stomp_bounce(-850.0)
		return
	if stomp:
		p.stomp_bounce()
		return
	if hurt_t <= 0.0:
		p.hurt()


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.4
	Sfx.play(&"boss_hit", position)
	world.shake(8.0)
	if hp <= 0:
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -60), type)
		for e in world.entities:
			if e.alive and e.type == "mummy":
				e.flip_die(0.0)
		flip_die(0.0)
		death_t = 2.5
		return
	state = S.VANISH
	timer = 0.7
	world.effect("poof", position + Vector2(0, -60))
	Sfx.play(&"beam_out", position, 0.6)


## Vanished: power-up attacks pass through (Enemy.chip).
func can_chip() -> bool:
	return state != S.VANISH


func hit(how: String, _from_x: float) -> void:
	if how == "star" and hurt_t <= 0.0 and state in [S.FLOAT, S.CAST] and not dying:
		_take_hit()


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, face, casts, phase, position.x, position.y,
		left_x, right_x]))
