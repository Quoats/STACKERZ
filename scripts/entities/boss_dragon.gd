extends Enemy

## World 4 boss: the Sky Dragon. Cruises high over the arena breathing fire,
## now and then dives into a low pass across it. Its back is a platform (one-way:
## jump or get thrown up through it). It only gets hurt when friends standing on
## its back land a synced ground pound there together (need: 2, or fewer when
## fewer are playing). A lone pound just makes it flinch. Every hit bucks
## everyone off, and it gets faster and angrier. Ride too long and it bucks too.

enum S { SLEEP, CRUISE, BREATHE, DIVE, LOW_PASS, CLIMB, HURT }

const BACK_HALF := 192.0     # half the width of the back you can stand on (6 tiles across)
const BACK_UP := 192.0       # the back's surface, this far above `position` (the belly)
const HIGH := 9.0 * 64.0     # cruising: the back this high over the arena floor (throw a friend up, or jump from the high ledges)
const LOW := 3.6 * 64.0      # low pass: the belly skims the floor; jump onto its back as it comes
const BUCK_AFTER := 7.0      # riders this long without a hit get bucked off
const MARGIN := 7.0 * 64.0   # how close to the arena's walls it flies (its middle)

var state := S.SLEEP
var timer := 0.0
var hp := 4
var max_hp := 4
var hurt_t := 0.0
var breaths := 0
var ride_t := 0.0
var face := -1.0
var flinch_t := 0.0
var area := Rect2()
var body: AnimatableBody2D
var _told := false


func setup() -> void:
	super()
	always_active = true
	early = true  # the back moves before the players standing on it
	size = Vector2(680, 320)
	set_sprite("sky_dragon", "fly")
	max_hp = maxi(1, int(prop("hp", 4)))
	hp = max_hp
	stompable = false
	spin_kills = false
	throw_kills = false
	z_index = -1  # riders are drawn over it
	body = AnimatableBody2D.new()
	body.collision_layer = 1
	body.sync_to_physics = true
	body.top_level = true
	var cs := CollisionShape2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(BACK_HALF * 2.0, 24)
	cs.shape = r
	cs.one_way_collision = true
	body.add_child(cs)
	add_child(body)
	_place_back()


func _arena() -> Rect2:
	if world.arena_rect.size.x > 0.0:
		return world.arena_rect
	return Rect2(position.x - 32.0 * TILE, position.y - 20.0 * TILE, 64.0 * TILE, 22.0 * TILE)


func _rage() -> float:
	return float(max_hp - hp)


func back_y() -> float:
	return position.y - BACK_UP


func _place_back() -> void:
	body.position = Vector2(position.x, back_y() + 12.0)


## Standing (or just landed) on the dragon's back.
func on_back(p: Player) -> bool:
	return not p.dead and p.carrier == null and absf(p.position.x - position.x) <= BACK_HALF + 8.0 \
		and absf(p.position.y + Tuning.FEET_Y - back_y()) <= 14.0


func riders() -> Array[Player]:
	var out: Array[Player] = []
	for p in world.players:
		if on_back(p) and p.grounded:
			out.append(p)
	return out


func tick(dt: float) -> void:
	if tick_death(dt):
		body.position = Vector2(-100000, -100000)
		return
	area = _arena()
	hurt_t = maxf(hurt_t - dt, 0.0)
	flinch_t = maxf(flinch_t - dt, 0.0)
	var floor_y := area.end.y
	var high_y := floor_y - HIGH + BACK_UP
	var low_y := floor_y - LOW + BACK_UP
	var left := area.position.x + MARGIN
	var right := area.end.x - MARGIN
	var speed := 260.0 + _rage() * 40.0
	var target := nearest_player()
	match state:
		S.SLEEP:
			play("fly")
			if world.channel(int(prop("channel", 9))):
				state = S.CRUISE
				timer = 2.0
				Sfx.play(&"roar", position, 0.7)
				world.shake(8.0)
		S.CRUISE:
			play("fly")
			position.x += face * speed * dt
			if (face < 0.0 and position.x <= left) or (face > 0.0 and position.x >= right):
				face = -face
			position.y = move_toward(position.y, high_y + DetMath.sin(t * 2.2) * 10.0, 260.0 * dt)
			timer -= dt
			if timer <= 0.0:
				if breaths >= 3:
					breaths = 0
					state = S.DIVE
				else:
					state = S.BREATHE
					timer = 0.55
		S.BREATHE:
			play("breath")
			position.y = move_toward(position.y, high_y + DetMath.sin(t * 2.2) * 10.0, 260.0 * dt)
			if target != null:
				face = signf(target.position.x - position.x) if absf(target.position.x - position.x) > 8.0 else face
			timer -= dt
			if timer <= 0.0:
				_breathe(target)
				breaths += 1
				state = S.CRUISE
				timer = maxf(1.0, 2.4 - _rage() * 0.35)
		S.DIVE:
			play("fly")
			position.y = move_toward(position.y, low_y, (520.0 + _rage() * 60.0) * dt)
			if position.y >= low_y - 1.0:
				state = S.LOW_PASS
				face = -1.0 if position.x > area.get_center().x else 1.0
				Sfx.play(&"roar", position, 1.1)
		S.LOW_PASS:
			play("fly")
			position.x += face * (speed * 0.75) * dt
			position.y = low_y + DetMath.sin(t * 3.0) * 6.0
			if (face < 0.0 and position.x <= left) or (face > 0.0 and position.x >= right):
				state = S.CLIMB
		S.CLIMB:
			play("fly")
			position.y = move_toward(position.y, high_y, 300.0 * dt)
			position.x += face * speed * 0.3 * dt
			if position.y <= high_y + 1.0:
				face = -face
				state = S.CRUISE
				timer = 1.5
		S.HURT:
			play("hurt")
			position.y = move_toward(position.y, high_y, 220.0 * dt)
			position.x += DetMath.sin(t * 18.0) * 90.0 * dt
			timer -= dt
			if timer <= 0.0:
				state = S.CRUISE
				timer = 1.0
	position.x = clampf(position.x, left, right)
	if flinch_t > 0.0:
		position.y += 60.0 * dt  # a lone pound knocks it down a little
	if sprite != null:
		sprite.flip_h = face < 0.0
		var blink := hurt_t > 0.0 and int(hurt_t * 12.0) % 2 == 0
		sprite.modulate.a = 0.5 if blink else 1.0
	_place_back()
	# riders who overstay get bucked
	var on := riders()
	ride_t = ride_t + dt if not on.is_empty() else 0.0
	if ride_t > BUCK_AFTER - _rage() * 0.6:
		ride_t = 0.0
		_buck(on, 620.0)
		Sfx.play(&"roar", position, 1.3)


## Fire breath: a fan of fireballs from the mouth toward the nearest player.
func _breathe(target: Player) -> void:
	var mouth := position + Vector2(face * 320.0, -240.0)
	var aim := (target.position - mouth).normalized() if target != null else Vector2(face, 1.0).normalized()
	var n := 3 + int(_rage())
	for i in n:
		var spread := (i - (n - 1) * 0.5) * 0.22
		var v := DetMath.rotated(aim, spread) * (520.0 + _rage() * 40.0)
		world.spawn("ball", mouth, {"vx": v.x, "vy": v.y, "kind": "fire", "gravity": 260.0})
	Sfx.play(&"throw", mouth, 0.6)


## A pound landed somewhere (World._sync_pound): `group` landed together.
func quake(group: Array[Player], _center: Vector2) -> void:
	if dying or state == S.SLEEP:
		return
	var on_me := group.filter(func(p: Player) -> bool: return on_back(p))
	if on_me.is_empty():
		return
	var need := mini(2, world.playing_count())
	if on_me.size() >= need and hurt_t <= 0.0:
		_take_hit()
	elif hurt_t <= 0.0:
		flinch_t = 0.25
		Sfx.play(&"thud", position)
		world.shake(3.0)
		if not _told:
			_told = true
			world.hud.flash("Pound on its back TOGETHER!", 2.5, null, Hud.BAD)
		world.float_text("Together!", position + Vector2(0, -BACK_UP - 80.0), Color(1.0, 0.8, 0.4))


func _take_hit() -> void:
	hp -= 1
	hurt_t = 1.6
	ride_t = 0.0
	Sfx.play(&"boss_hit", position)
	Sfx.play(&"roar", position, 0.9)
	world.shake(10.0)
	_buck(riders(), 820.0)
	if hp <= 0:
		Achievements.add("dragon")
		world.boss_defeated(int(prop("channel", 9)), position + Vector2(0, -BACK_UP - 40.0), type)
		flip_die(0.0)
		death_t = 3.0
		return
	state = S.HURT
	timer = 1.2


## Throw everyone on the back off, fanning out to both sides.
func _buck(on: Array[Player], power: float) -> void:
	for i in on.size():
		var p: Player = on[i]
		var side := -1.0 if p.position.x < position.x or (p.position.x == position.x and i % 2 == 0) else 1.0
		p.launch(-power)
		p.velocity.x = side * 300.0


func touch(p: Player) -> void:
	if dying or state == S.SLEEP:
		return
	if on_back(p) or p.position.y + Tuning.FEET_Y <= back_y() + 4.0 and absf(p.position.x - position.x) <= BACK_HALF + 8.0:
		return  # riding: the back is safe
	if p.has_star() and hurt_t <= 0.0:
		_take_hit()
		return
	p.hurt()


func hit_rect() -> Rect2:
	# the belly, neck and head (the back and wings above it are safe to stand by)
	return Rect2(position.x - 340.0, back_y() - 40.0, 680.0, BACK_UP + 40.0)


## What the camera keeps in frame: its back (where the riders are) and body.
func camera_rect() -> Rect2:
	return Rect2(position.x - BACK_HALF - 40.0, back_y() - 60.0, (BACK_HALF + 40.0) * 2.0, BACK_UP + 60.0)


func hit(_how: String, _from_x: float) -> void:
	pass


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, timer, hp, hurt_t, breaths, ride_t, face, flinch_t, int(_told)]))
