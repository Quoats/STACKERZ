extends Enemy

## Spooky Hollow's graveyard boss: the Skeleton King. Stalks the crypt throwing
## arcs of bones and now and then raises skeletons. Stomp his head and he falls
## apart into a pile of bones for a moment, and only then can he be hurt: ground
## pound the pile (1 damage), or land a synced pound right by it (2). Then he
## pulls himself back together, faster every time.

enum S { SLEEP, WALK, THROW, SUMMON, PILE, RISE }

const PILE_TIME := 3.2
const MAX_BONES_OUT := 3

var state := S.SLEEP
var timer := 0.0
var hp := 6
var max_hp := 6
var hurt_t := 0.0
var face := -1.0
var throws := 0


func setup() -> void:
	super()
	always_active = true
	size = Vector2(80, 112)
	add_body(Vector2(72, 108))
	set_sprite("skeleton_king", "walk")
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
				Sfx.play(&"roar", position, 0.6)
		S.WALK:
			play("walk")
			if target != null and absf(target.position.x - position.x) > 40.0:
				face = signf(target.position.x - position.x)
			velocity.x = face * (70.0 + _rage() * 18.0)
			if timer <= 0.0:
				throws += 1
				if throws % 4 == 0:
					state = S.SUMMON
					timer = 0.8
				else:
					state = S.THROW
					timer = 0.5
		S.THROW:
			velocity.x = 0.0
			play("throw")
			if timer <= 0.0:
				_bones(target)
				state = S.WALK
				timer = maxf(1.0, 2.2 - _rage() * 0.2)
		S.SUMMON:
			velocity.x = 0.0
			play("throw")
			if timer <= 0.0:
				_summon()
				state = S.WALK
				timer = 2.0
		S.PILE:
			velocity.x = 0.0
			play("pile")
			if timer <= 0.0:
				state = S.RISE
				timer = 0.5
				Sfx.play(&"thud", position, 0.8)
		S.RISE:
			velocity.x = 0.0
			play("rise")
			if timer <= 0.0:
				state = S.WALK
				timer = 1.0
				harmful = true
	move_and_slide()
	if is_on_wall():
		face = -face
	if sprite != null:
		sprite.flip_h = face > 0.0
		sprite.modulate.a = 0.5 if hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0 else 1.0


## An arc of bones at whoever's nearest.
func _bones(target: Player) -> void:
	var n := 3 + int(_rage() / 2.0)
	var from := position + Vector2(face * 30.0, -96.0)
	for i in n:
		var dx := (target.position.x - from.x) if target != null else face * 300.0
		var vx := clampf(dx * 1.2, -620.0, 620.0) + (i - (n - 1) * 0.5) * 90.0
		world.spawn("ball", from, {"vx": vx, "vy": -620.0 - i * 40.0, "kind": "bone", "gravity": 1300.0})
	Sfx.play(&"throw", from, 0.7)


func _summon() -> void:
	var out := 0
	for e in world.entities:
		if e.alive and e.type == "skeleton" and not e.dying:
			out += 1
	for i in mini(2, MAX_BONES_OUT - out):
		var side := -1.0 if i == 0 else 1.0
		world.spawn("skeleton", position + Vector2(side * 120.0, -10.0), {"speed": 80})
	world.effect("poof", position + Vector2(0, -40))
	Sfx.play(&"crumble", position, 0.6)


func _collapse() -> void:
	state = S.PILE
	timer = PILE_TIME - _rage() * 0.15
	harmful = false
	Sfx.play(&"crumble", position, 0.8)
	world.shake(4.0)


func _take_hit(n: int) -> void:
	if hurt_t > 0.0:
		return
	hp -= n
	hurt_t = 1.0
	Sfx.play(&"boss_hit", position)
	world.shake(8.0)
	if hp <= 0:
		Achievements.add("skeleton_king")
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -80), type)
		for e in world.entities:
			if e.alive and e.type == "skeleton":
				e.flip_die(0.0)
		flip_die(0.0)
		death_t = 2.5
		return
	state = S.RISE
	timer = 0.6


func touch(p: Player) -> void:
	if dying or state == S.SLEEP:
		return
	var top := hit_rect().position.y
	if state == S.PILE or state == S.RISE:
		if p.pound == Player.Pound.DROP and p.can_stomp(top + 60.0):
			_take_hit(1)  # pounded the pile
			p.stomp_bounce(-700.0)
		return  # a heap of bones doesn't hurt
	if p.has_star():
		_collapse()
		return
	if p.can_stomp(top):
		_collapse()
		p.stomp_bounce(-820.0)
		return
	p.hurt()


## A synced pound right by the pile breaks it up good (World._sync_pound).
func quake(group: Array[Player], center: Vector2) -> void:
	if group.size() >= 2 and state == S.PILE and absf(center.x - position.x) < 4.0 * TILE:
		_take_hit(2)


## A full meter of chips from power-up attacks (Enemy.chip): one bone off.
func full_hit() -> void:
	_take_hit(1)


func hit(_how: String, _from_x: float) -> void:
	pass


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, face, throws]))
