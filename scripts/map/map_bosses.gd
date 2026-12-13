class_name MapBosses extends RefCounted

## The levels' bosses on the 3D world map: each one's own attack pattern, copied state for state from its
## level script (entities/boss_*.gd) with the same timings and the same numbers, in map units (px times
## MapPlayer.MAP_SCALE). A level's arena is the boss's home here: it wakes when someone comes near
## (WAKE), stays within ARENA of where it was placed, and its "walls" are the arena's edge and any cell it
## can't walk into. What hurts each one is its level's rule too (touch() below):
##   Blob King ......... a stomp, a thrown friend
##   El Toro ........... only while dazed (after slamming into a wall, or winded at the end of a charge)
##   Frost Golem ....... only while dazed (likewise; the slam shakes icicles loose)
##   Sky Dragon ........ ground pounds on its back, landed together (2, or 1 playing alone)
##   Phantom King ...... only while dazed, after a swoop
##   Captain ........... knock his hat off first (a thrown friend, a pound), then stomp him
##   Pharaoh ........... a stomp from above (a double jump just reaches), a thrown friend
##   Skeleton King ..... stomp him into a pile of bones, then pound the pile (a pound together: 2)
##   Mothership ........ stomp its dome while it's down low beaming (a pound any time)
## A star always lands a hit, and power-up attacks chip at all of them (MapEnemies._chip). Lockstep safe:
## no randomness, no clock, and every field it uses is in MapEnemies.state_values().

const S := MapPlayer.MAP_SCALE
const TILE := 64.0 * S       # a level's tile, in map units
const WAKE := 12.0           # someone this close wakes it (a level's arena switch)
const ARENA := 10.0          # it stays this close to home (flat)
const CHARGE_MAX := 2.4      # a charge with nothing to hit winds down after this long: winded, dazed
const SYNC_TICKS := int(Tuning.SYNC_POUND_WINDOW * 60.0)
## The Sky Dragon's back is a platform you ride, as in its level: one-way (only players above its top collide
## with it, on their own BACK_LAYER bit), carried along with it, and riders who stay too long get bucked off.
const BACK_K := 0.5          # its back's top: this much of its height over its belly
const BACK_LAYER := 8        # (physics layer 4: the back's body; a player's mask has it only while above)
const BUCK_AFTER := 7.0      # riders this long without a hit get bucked (sooner as it's hurt)
## Heavy landings and slams send a ring along the ground (MapEnemies.shockwave): jump it.
const WAVE_SPEED := 7.5
const FLYING := ["boss_dragon", "boss_phantom", "boss_pharaoh", "boss_ufo"]

## Each boss's own states (0 is always asleep).
enum Blob { SLEEP, IDLE, AIR }
enum Bull { SLEEP, TROT, PAW, CHARGE, DAZED, BUCK }
enum Golem { SLEEP, IDLE, THROW, CHARGE, DAZED }
enum Dragon { SLEEP, CRUISE, BREATHE, DIVE, LOW_PASS, CLIMB, HURT }
enum Phantom { SLEEP, FLOAT, SUMMON, AIM, SWOOP, DAZED, RISE }
enum Captain { SLEEP, WALK, AIM, LEAP, DAZED, HATLESS }
enum Pharaoh { SLEEP, FLOAT, CAST, VANISH }
enum Skeleton { SLEEP, WALK, THROW, SUMMON, PILE, RISE }
enum Ufo { SLEEP, CRUISE, DESCEND, BEAM, RISE }
enum Chicken { SLEEP, STRUT, PECK, DAZED, FLAP, AIR, WINDED, LAY }

## How long each one blinks after a hit (nothing hurts it, and it hurts nobody, meanwhile).
const HURT_TIME := {"boss_blob": 1.2, "boss_bull": 1.2, "boss_golem": 1.2, "boss_dragon": 1.6, "boss_phantom": 1.2,
	"boss_captain": 1.2, "boss_pharaoh": 1.4, "boss_skeleton": 1.0, "boss_ufo": 1.3, "boss_chicken": 1.2}


static func rage(f: MapEnemies.Foe) -> float:
	return float(f.max_hp - f.hp)


static func _floor(e: MapEnemies, f: MapEnemies.Foe) -> float:
	return e._ground(f.home)


static func _target(e: MapEnemies, f: MapEnemies.Foe) -> MapPlayer:
	return e._nearest_player(f, MapEnemies.WAKE)


## The players, taken in turn (the Blob King's jumps, the Golem's snowballs).
static func _in_turn(e: MapEnemies, n: int) -> MapPlayer:
	var ps: Array[MapPlayer] = e.world.players
	return ps[n % ps.size()] if not ps.is_empty() else null


static func _face(f: MapEnemies.Foe, p: MapPlayer, dead_zone := 0.5) -> void:
	if p != null and MapEnemies._flat(p.global_position - f.at) > dead_zone:
		f.dir = MapEnemies._dir_to(f.at, p.global_position)


## A step that keeps to the arena: false at its edge, or where the way's shut (a wall, for a charge). With a
## real arena round it (MapArenas), its walls are the edge.
static func _step(e: MapEnemies, f: MapEnemies.Foe, dir: Vector3, speed: float, dt: float) -> bool:
	var next := f.at + dir * speed * dt
	if f.arena_on:
		var inner := f.arena.grow(-f.reach * 0.6)
		if not inner.has_point(Vector2(next.x, next.z)) and inner.has_point(Vector2(f.at.x, f.at.z)):
			return false
	else:
		var off := Vector3(next.x - f.home.x, 0.0, next.z - f.home.z)
		if off.length() > ARENA and off.dot(dir) > 0.0:
			return false
	return e._walk(f, dir, speed, dt)


## How far its patterns reach from home: ARENA, or within its arena's walls.
static func _span(f: MapEnemies.Foe) -> float:
	if not f.arena_on:
		return ARENA
	return maxf(minf(f.arena.size.x, f.arena.size.y) * 0.5 - f.reach * 0.6, 1.5)


## From home to the arena's edge along its axis (the dragon's passes turn there).
static func _half_along(f: MapEnemies.Foe) -> float:
	if not f.arena_on:
		return ARENA * 0.8
	var half := f.arena.size.x * 0.5 if absf(f.axis.x) > 0.5 else f.arena.size.y * 0.5
	return maxf(half - f.reach * 0.6, 1.0)


## A ring along the ground from `at` (a heavy landing, a slam): hurts whoever's on the ground as it passes.
static func _wave(e: MapEnemies, f: MapEnemies.Foe, reach: float, shake := 8.0) -> void:
	e.shockwave(Vector3(f.at.x, e._ground(f.at), f.at.z), reach, WAVE_SPEED + rage(f) * 0.6)
	if e.world.has_method(&"shake"):
		e.world.shake(shake)


## Somewhere along its arena's long side (the axis it was placed facing), `k` of the way out (-1..1).
static func _along(f: MapEnemies.Foe, k: float, half: float) -> Vector3:
	return Vector3(f.home.x, 0.0, f.home.z) + f.axis * k * half


static func _to(e: MapEnemies, f: MapEnemies.Foe, phase: int, timer: float, anim := "") -> void:
	f.phase = phase
	f.timer = timer
	if anim != "":
		e._anim(f, anim)


## One tick of a boss.
static func think(e: MapEnemies, f: MapEnemies.Foe, dt: float) -> void:
	f.hurt_t = maxf(f.hurt_t - dt, 0.0)
	var blink := f.hurt_t > 0.0 and int(f.hurt_t * 12.0) % 2 == 0
	var red: bool = e.world.tick - f.chip_tick < Tuning.BOSS_CHIP_FLASH
	f.node.modulate = Color(1.0, 0.5, 0.5, 0.45 if blink else 1.0) if red else Color(1, 1, 1, 0.45 if blink else 1.0)
	var p := _target(e, f)
	if f.phase == 0:  # asleep: someone near wakes it (with an arena round it, the arena's intro does)
		if not f.type in FLYING:
			e._fall(f, dt)
		if f.arena.has_area():
			return
		if p != null and MapEnemies._flat(p.global_position - f.at) < WAKE:
			_wake(e, f)
		return
	var riders: Array[MapPlayer] = []
	var before := f.at
	if f.type == "boss_dragon":
		riders = _riders(e, f)
	match f.type:
		"boss_blob": _blob(e, f, p, dt)
		"boss_bull": _bull(e, f, p, dt)
		"boss_golem": _golem(e, f, p, dt)
		"boss_dragon": _dragon(e, f, p, dt)
		"boss_phantom": _phantom(e, f, p, dt)
		"boss_captain": _captain(e, f, p, dt)
		"boss_pharaoh": _pharaoh(e, f, p, dt)
		"boss_skeleton": _skeleton(e, f, p, dt)
		"boss_ufo": _ufo(e, f, p, dt)
		"boss_chicken": _chicken(e, f, p, dt)
	if f.type in FLYING and f.alive:
		f.at.y = maxf(f.at.y, e._ground(f.at) + 0.3)  # (over the arena's hills, not through them)
	if f.arena_on and f.alive:  # (inside its walls)
		var inner := f.arena.grow(-minf(f.reach * 0.6, minf(f.arena.size.x, f.arena.size.y) * 0.45))
		f.at.x = clampf(f.at.x, inner.position.x, inner.end.x)
		f.at.z = clampf(f.at.z, inner.position.y, inner.end.y)
	if f.type == "boss_dragon" and f.alive:
		_carry(e, f, riders, f.at - before, dt)


static func _wake(e: MapEnemies, f: MapEnemies.Foe) -> void:
	match f.type:
		"boss_blob": _to(e, f, Blob.IDLE, 1.2)
		"boss_bull": _to(e, f, Bull.TROT, 1.2)
		"boss_golem": _to(e, f, Golem.IDLE, 1.5)
		"boss_dragon": _to(e, f, Dragon.CRUISE, 2.0)
		"boss_phantom": _to(e, f, Phantom.FLOAT, 1.5)
		"boss_captain": _to(e, f, Captain.WALK, 1.5)
		"boss_pharaoh": _to(e, f, Pharaoh.FLOAT, 2.0)
		"boss_skeleton": _to(e, f, Skeleton.WALK, 1.5)
		"boss_ufo":
			_to(e, f, Ufo.CRUISE, 3.0)
			f.shot_t = 1.5
		"boss_chicken": _to(e, f, Chicken.STRUT, 1.4)
	f.count = 0
	f.count2 = 0
	Sfx.play(&"snort" if f.type == "boss_bull" else &"roar", f.at, 0.8)


# --- King Clucksworth (boss_chicken.gd): struts after you, then in turn a peck rush (a wall dazes him), a flap
# jump that slams down a shockwave ring (it winds him), and a clutch of eggs lobbed at players.

static func _chicken(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	e._fall(f, dt)
	f.timer -= dt
	match f.phase:
		Chicken.STRUT:
			e._anim(f, "strut")
			_face(f, p, 40.0 * S)
			_step(e, f, f.dir, (80.0 + rage(f) * 10.0) * S, dt)
			if f.timer <= 0.0:
				f.count += 1
				match f.count % 3:
					1:
						_to(e, f, Chicken.PECK, CHARGE_MAX, "peck")
						Sfx.play(&"roar", f.at, 1.7)
					2:
						_to(e, f, Chicken.FLAP, 0.45, "flap")
					_:
						_to(e, f, Chicken.LAY, 0.7, "lay")
						Sfx.play(&"pop", f.at, 0.7)
		Chicken.PECK:
			e._anim(f, "peck")
			if not _step(e, f, f.dir, (520.0 + rage(f) * 40.0) * S, dt):
				_to(e, f, Chicken.DAZED, maxf(1.6, 2.6 - rage(f) * 0.15), "dazed")
				f.dir = -f.dir
				Sfx.play(&"thud", f.at)
				Vfx.spawn("poof", f.at + Vector3.UP * f.tall * 0.5)
				_wave(e, f, 4.0, 12.0)
			elif f.timer <= 0.0:
				_to(e, f, Chicken.DAZED, 1.2, "dazed")  # winded
		Chicken.DAZED, Chicken.WINDED:
			e._anim(f, "dazed")
			if f.timer <= 0.0:
				_to(e, f, Chicken.STRUT, maxf(0.8, 1.6 - rage(f) * 0.12), "strut")
		Chicken.FLAP:
			e._anim(f, "flap")
			if f.timer <= 0.0 and f.on_floor:
				var to := (p.global_position - f.at) if p != null else f.dir * 200.0 * S
				to.y = 0.0
				f.vel = to.normalized() * minf(to.length() * 0.9, 420.0 * S) if to.length() > 0.05 else Vector3.ZERO
				f.vy = 1250.0 * S
				f.on_floor = false
				_to(e, f, Chicken.AIR, 0.1, "flap")
				Sfx.play(&"flutter", f.at, 0.6)
		Chicken.AIR:
			e._anim(f, "flap" if f.vy > 0.0 else "slam")
			if f.vel != Vector3.ZERO:
				_step(e, f, f.vel.normalized(), f.vel.length(), dt)
			if f.on_floor and f.vy <= 0.0 and f.timer <= 0.0:
				f.vel = Vector3.ZERO
				_to(e, f, Chicken.WINDED, maxf(1.1, 1.8 - rage(f) * 0.1), "dazed")
				Sfx.play(&"thud", f.at, 0.6)
				_wave(e, f, 7.0 + rage(f) * 0.6, 16.0)
		Chicken.LAY:
			e._anim(f, "lay")
			if f.timer <= 0.0:
				var ps: Array[MapPlayer] = e.world.players
				for i in 3 + int(rage(f) / 2.0):
					var at: Vector3 = ps[(f.count + i) % ps.size()].global_position if not ps.is_empty() else f.at + f.dir * 3.0
					_lob(e, f, at, "egg", 0.9, 640.0, 620.0, 1300.0, 0.7, float(i) * 40.0)
				Sfx.play(&"throw", f.at, 0.8)
				if e.minions(f, "chick") < 4:  # ...and two of the clutch hatch at his feet: clucklings
					var side := DetMath.yaw(f.dir, PI * 0.5)
					for sd: float in [-1.0, 1.0]:
						var o := e.summon("chick", f.at + side * sd * 1.4, f)
						if o != null:
							o.dir = side * sd
				_to(e, f, Chicken.STRUT, 1.2, "strut")


# --- the Blob King: hops at players in turn, faster as it's hurt, and calls in slimes every third landing.

static func _blob(e: MapEnemies, f: MapEnemies.Foe, _p: MapPlayer, dt: float) -> void:
	e._fall(f, dt)
	match f.phase:
		Blob.IDLE:
			e._anim(f, "hurt" if f.hurt_t > 0.8 else "idle")
			f.timer -= dt
			if f.timer <= 0.0 and f.on_floor:
				var tp := _in_turn(e, f.count)
				var to := (tp.global_position - f.at) if tp != null else Vector3.ZERO
				to.y = 0.0
				f.dir = to.normalized() if to.length() > 0.05 else f.dir
				f.vel = f.dir * minf(to.length() / 0.95, 520.0 * S)
				f.vy = (1050.0 + rage(f) * 40.0) * S
				f.on_floor = false
				_to(e, f, Blob.AIR, 0.0, "jump")
				Sfx.play(&"jump", f.at, 0.55)
		Blob.AIR:
			if f.vel != Vector3.ZERO and not _step(e, f, f.vel.normalized(), f.vel.length(), dt):
				f.vel = -f.vel * 0.5  # off a wall
			if f.on_floor and f.vy <= 0.0:
				f.vel = Vector3.ZERO
				f.count += 1
				_to(e, f, Blob.IDLE, maxf(0.35, 1.0 - rage(f) * 0.15), "idle")
				Sfx.play(&"thud", f.at)
				_wave(e, f, 4.0 + rage(f) * 0.8, 6.0)
				if f.count % 3 == 0:
					var side := DetMath.yaw(f.dir, PI * 0.5)
					for sd: float in [-1.0, 1.0]:
						var o := e.summon("walker", f.at + side * sd * 1.6, f, "slime")
						if o != null:
							o.dir = side * sd


# --- El Toro: trots after you, paws the ground, charges. A wall (or the end of a long charge) leaves it dazed.

static func _bull(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	e._fall(f, dt)
	f.timer -= dt
	match f.phase:
		Bull.TROT:
			e._anim(f, "walk")
			_face(f, p, 30.0 * S)
			_step(e, f, f.dir, 90.0 * S, dt)
			if f.timer <= 0.0:
				f.count += 1
				if f.hp <= f.max_hp - 2 and f.count % 3 == 0:  # angry: a buck, and tumbleweeds both ways
					f.vy = 880.0 * S
					f.vel = f.dir * 120.0 * S
					f.on_floor = false
					_to(e, f, Bull.BUCK, 0.1, "paw")
					Sfx.play(&"roar", f.at, 0.9)
				else:
					_to(e, f, Bull.PAW, maxf(0.4, 0.8 - rage(f) * 0.08), "paw")
					Sfx.play(&"snort", f.at, 0.8)
		Bull.PAW:
			e._anim(f, "paw")
			_face(f, p, 30.0 * S)
			if f.timer <= 0.0:
				_to(e, f, Bull.CHARGE, CHARGE_MAX, "charge")
				Sfx.play(&"roar", f.at, 1.2)
		Bull.CHARGE:
			e._anim(f, "charge")
			if not _step(e, f, f.dir, (560.0 + rage(f) * 45.0) * S, dt):
				_to(e, f, Bull.DAZED, maxf(1.6, 2.6 - rage(f) * 0.15), "dazed")
				f.dir = -f.dir
				Sfx.play(&"thud", f.at)
				_wave(e, f, 5.0, 12.0)
				Vfx.spawn("poof", f.at + Vector3.UP * f.tall * 0.5)
			elif f.timer <= 0.0:
				_to(e, f, Bull.DAZED, 1.2, "dazed")  # winded
		Bull.DAZED:
			e._anim(f, "dazed")
			if f.timer <= 0.0:
				_to(e, f, Bull.TROT, 0.8, "walk")
		Bull.BUCK:
			if f.vel != Vector3.ZERO:
				_step(e, f, f.vel.normalized(), f.vel.length(), dt)
			if f.on_floor and f.vy <= 0.0 and f.timer <= 0.0:
				f.vel = Vector3.ZERO
				_to(e, f, Bull.TROT, 1.0, "walk")
				Sfx.play(&"thud", f.at, 0.7)
				_wave(e, f, 6.0, 10.0)
				for sd: float in [-1.0, 1.0]:
					var o := e.summon("tumbleweed", f.at + f.dir * sd * 1.5, f)
					if o != null:
						o.dir = f.dir * sd
						o.speed = 190.0 * S


# --- the Frost Golem: three snowballs at players in turn, then a charge; a wall dazes it and drops icicles.

static func _golem(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	e._fall(f, dt)
	f.timer -= dt
	match f.phase:
		Golem.IDLE:
			e._anim(f, "idle")
			_face(f, p)
			if f.timer <= 0.0:
				f.count = 3  # (throws left)
				_to(e, f, Golem.THROW, 0.3)
		Golem.THROW:
			_face(f, p)
			e._anim(f, "throw" if f.timer > 0.25 else "idle")
			if f.timer <= 0.0:
				if f.count > 0:
					var tp := _in_turn(e, f.count2)
					f.count2 += 1
					f.count -= 1
					f.timer = 0.55
					if tp != null:
						_lob(e, f, tp.global_position, "snow", 0.85, 460.0, 640.0, 1200.0, 0.95)
				else:
					_to(e, f, Golem.CHARGE, CHARGE_MAX, "charge")
					Sfx.play(&"roar", f.at, 1.3)
		Golem.CHARGE:
			e._anim(f, "charge")
			if not _step(e, f, f.dir, (520.0 + rage(f) * 35.0) * S, dt):
				_to(e, f, Golem.DAZED, 2.6, "dazed")
				Sfx.play(&"thud", f.at)
				_icicles(e, f)
				_wave(e, f, 6.5, 14.0)
			elif f.timer <= 0.0:
				_to(e, f, Golem.DAZED, 1.4, "dazed")  # winded
		Golem.DAZED:
			e._anim(f, "dazed")
			if f.timer <= 0.0:
				_to(e, f, Golem.IDLE, maxf(0.4, 1.0 - rage(f) * 0.12), "idle")


## Icicles shaken loose: four snowballs dropping round the arena.
static func _icicles(e: MapEnemies, f: MapEnemies.Foe) -> void:
	var y := _floor(e, f) + 8.0
	for i in 4:
		var k := (float(i) + 0.5) / 2.0 - 1.0 + float((f.hp * 37 + i * 53) % 90 - 45) / 400.0
		var at := _along(f, k, _span(f) * 0.6) + DetMath.yaw(f.axis, PI * 0.5) * (1.5 if i % 2 == 0 else -1.5)
		e.fire(Vector3(at.x, y, at.z), at, "snow", Vector3(0, -0.01, 0), 900.0 * S)


# --- the Sky Dragon: cruises high breathing fire, now and then dives into a low pass. Pounds on its back
# landed together hurt it; a lone one just makes it flinch. Every hit bucks everyone off.

static func _dragon(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	var floor_y := _floor(e, f)
	var high := floor_y + 5.0
	var low := floor_y + 0.3
	var margin := _half_along(f)
	var speed := (260.0 + rage(f) * 40.0) * S
	var side := (f.at - f.home).dot(f.axis)
	var heading := signf(f.dir.dot(f.axis)) if absf(f.dir.dot(f.axis)) > 0.01 else 1.0
	f.timer -= dt
	match f.phase:
		Dragon.CRUISE:
			e._anim(f, "fly")
			f.at += f.axis * heading * speed * dt
			if (heading < 0.0 and side <= -margin) or (heading > 0.0 and side >= margin):
				f.dir = -f.axis * heading
			f.at.y = move_toward(f.at.y, high + DetMath.sin(f.t * 2.2) * 0.2, 260.0 * S * dt)
			if f.timer <= 0.0:
				if f.count >= 3:
					f.count = 0
					f.phase = Dragon.DIVE
				else:
					_to(e, f, Dragon.BREATHE, 0.55)
		Dragon.BREATHE:
			e._anim(f, "breath")
			f.at.y = move_toward(f.at.y, high + DetMath.sin(f.t * 2.2) * 0.2, 260.0 * S * dt)
			if f.timer <= 0.0:
				_breathe(e, f, p)
				f.count += 1
				_to(e, f, Dragon.CRUISE, maxf(1.0, 2.4 - rage(f) * 0.35), "fly")
		Dragon.DIVE:
			e._anim(f, "fly")
			f.at.y = move_toward(f.at.y, low, (520.0 + rage(f) * 60.0) * S * dt)
			if f.at.y <= low + 0.01:
				f.phase = Dragon.LOW_PASS
				f.dir = -f.axis if side > 0.0 else f.axis
				Sfx.play(&"roar", f.at, 1.1)
				_wave(e, f, 5.0, 8.0)
		Dragon.LOW_PASS:
			f.at += f.axis * heading * speed * 0.75 * dt
			f.at.y = low + DetMath.sin(f.t * 3.0) * 0.1
			if (heading < 0.0 and side <= -margin) or (heading > 0.0 and side >= margin):
				f.phase = Dragon.CLIMB
		Dragon.CLIMB:
			f.at.y = move_toward(f.at.y, high, 300.0 * S * dt)
			f.at += f.axis * heading * speed * 0.3 * dt
			if f.at.y >= high - 0.01:
				f.dir = -f.dir
				_to(e, f, Dragon.CRUISE, 1.5)
		Dragon.HURT:
			e._anim(f, "hurt")
			f.at.y = move_toward(f.at.y, high, 220.0 * S * dt)
			f.at += f.axis * DetMath.sin(f.t * 18.0) * 90.0 * S * dt
			if f.timer <= 0.0:
				_to(e, f, Dragon.CRUISE, 1.0, "fly")
	var off := f.at - f.home
	var along := clampf(off.dot(f.axis), -margin, margin)
	f.at = Vector3(f.home.x, f.at.y, f.home.z) + f.axis * along
	if f.state_t > 0.0:  # (a lone pound: it flinches down a little)
		f.at.y -= 60.0 * S * dt


## Fire breath: a fan of fireballs from its mouth at the nearest player.
static func _breathe(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer) -> void:
	var mouth := f.at + f.dir * f.reach * 0.9 + Vector3.UP * f.tall * 0.3
	var aim := ((p.global_position - mouth) if p != null else f.dir + Vector3.DOWN).normalized()
	var n := 3 + int(rage(f))
	for i in n:
		var v := DetMath.yaw(aim, (float(i) - float(n - 1) * 0.5) * 0.22) * (520.0 + rage(f) * 40.0) * S
		e.fire(mouth, mouth + v, "fire", v, 260.0 * S)
	Sfx.play(&"throw", mouth, 0.6)


## The top of its back (world y).
static func back_top(f: MapEnemies.Foe) -> float:
	return f.at.y + f.tall * BACK_K


## Standing on (or just landed on) its back: over its middle, feet at its top.
static func on_back(f: MapEnemies.Foe, p: MapPlayer) -> bool:
	if not f.alive or p.carrier != null:
		return false
	var feet := p.global_position.y - MapPlayer.FEET
	return MapEnemies._flat(p.global_position - f.at) < f.reach * 0.75 and absf(feet - back_top(f)) < 0.3


## Who's riding it: on its back and standing.
static func _riders(e: MapEnemies, f: MapEnemies.Foe) -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	for p: MapPlayer in e.world.players:
		if on_back(f, p) and p.grounded():
			out.append(p)
	return out


## Its riders go where it went (as a level's moving platform carries whoever's on it), the back's body
## follows it, each player's mask takes the back only while they're above it (one-way), and riders who
## overstay get bucked off.
static func _carry(e: MapEnemies, f: MapEnemies.Foe, riders: Array[MapPlayer], moved: Vector3, dt: float) -> void:
	for p in riders:
		p.global_position += moved
	_place_back(e, f)
	f.cycle = f.cycle + dt if not riders.is_empty() else 0.0
	if f.cycle > BUCK_AFTER - rage(f) * 0.6:
		f.cycle = 0.0
		Sfx.play(&"roar", f.at, 1.2)
		_buck(e, f, 760.0 * S)


static func _place_back(e: MapEnemies, f: MapEnemies.Foe) -> void:
	if f.back == null:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = BACK_LAYER
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(f.reach * 1.5, 0.24, maxf(f.half_w * 1.1, 1.2))
		shape.shape = box
		body.add_child(shape)
		e.world.add_child(body)
		f.back = body
	f.back.position = Vector3(f.at.x, back_top(f) - 0.12, f.at.z)
	f.back.rotation.y = -atan2(f.axis.z, f.axis.x)
	var top := back_top(f)
	for p: MapPlayer in e.world.players:
		if p.global_position.y - MapPlayer.FEET >= top - 0.1 and MapEnemies._flat(p.global_position - f.at) < f.reach * 1.2:
			p.collision_mask |= BACK_LAYER
		else:
			p.collision_mask &= ~BACK_LAYER


## Throw everyone on (or by) its back off, fanning out.
static func _buck(e: MapEnemies, f: MapEnemies.Foe, power: float) -> void:
	for p: MapPlayer in e.world.players:
		if MapEnemies._flat(p.global_position - f.at) < f.reach + 0.5 and p.global_position.y > f.at.y + f.tall * 0.3:
			p.pound = MapPlayer.Pound.NONE
			p.bounce(power)
			p.velocity += MapEnemies._dir_to(f.at, p.global_position) * 300.0 * S


# --- the Phantom King: floats high raining ghost fire, calls ghosts, swoops at a player and lies dazed.

static func _phantom(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	var floor_y := _floor(e, f)
	var hover := f.home.y + 1.6
	f.node.modulate.a = minf(f.node.modulate.a, 0.8) if f.phase in [Phantom.FLOAT, Phantom.SUMMON] else f.node.modulate.a
	match f.phase:
		Phantom.FLOAT:
			e._anim(f, "idle")
			_face(f, p)
			var goal := Vector3(f.home.x, 0.0, f.home.z)
			if p != null:
				goal = Vector3(p.global_position.x, 0.0, p.global_position.z) \
					+ DetMath.yaw(f.dir, PI * 0.5) * DetMath.sin(f.t * 1.3) * 3.0 * TILE
			var off := goal - Vector3(f.home.x, 0.0, f.home.z)
			if off.length() > _span(f) * 0.8:
				goal = Vector3(f.home.x, 0.0, f.home.z) + off.normalized() * _span(f) * 0.8
			var flat := Vector3(f.at.x, 0.0, f.at.z).move_toward(goal, (140.0 + rage(f) * 25.0) * S * dt)
			f.at = Vector3(flat.x, move_toward(f.at.y, hover + DetMath.sin(f.t * 2.0) * 0.35, 200.0 * S * dt), flat.z)
			f.timer -= dt
			if f.timer <= 0.0:
				f.count += 1
				if f.count % 3 == 0:
					_to(e, f, Phantom.SUMMON, 0.8, "cast")
				else:
					_volley(e, f)
					f.timer = maxf(0.7, 1.5 - rage(f) * 0.15)
					if f.count % 3 == 2:
						_to(e, f, Phantom.AIM, 0.6, "cast")
		Phantom.SUMMON:
			e._anim(f, "cast")
			f.timer -= dt
			if f.timer <= 0.0:
				var side := DetMath.yaw(f.dir, PI * 0.5)
				for i in mini(2, 4 - e.minions(f, "ghost")):
					var o := e.summon("ghost", f.at + side * (-1.6 if i == 0 else 1.6) + Vector3.DOWN * 0.5, f)
					if o != null:
						o.at.y = f.at.y - 0.5
				Sfx.play(&"spin", f.at, 0.6)
				_to(e, f, Phantom.AIM, 0.7, "cast")
		Phantom.AIM:
			e._anim(f, "cast")
			_face(f, p)
			f.timer -= dt
			if f.timer <= 0.0 and p != null:
				f.from = f.at
				var to := Vector3(p.global_position.x, 0.0, p.global_position.z)
				var off := to - Vector3(f.home.x, 0.0, f.home.z)
				if off.length() > _span(f):
					to = Vector3(f.home.x, 0.0, f.home.z) + off.normalized() * _span(f)
				f.aim = Vector3(to.x, e._ground(to), to.z)
				_to(e, f, Phantom.SWOOP, 0.0, "swoop")
				Sfx.play(&"roar", f.at, 1.6)
			elif f.timer <= 0.0:
				_to(e, f, Phantom.FLOAT, 1.0)
		Phantom.SWOOP:
			e._anim(f, "swoop")
			f.dir = MapEnemies._dir_to(f.from, f.aim)
			f.timer += dt
			var k := minf(f.timer / maxf(0.45, 0.8 - rage(f) * 0.06), 1.0)
			f.at = f.from.lerp(f.aim, k * k)
			if k >= 1.0:
				_to(e, f, Phantom.DAZED, maxf(1.4, 2.4 - rage(f) * 0.15), "dazed")
				Sfx.play(&"thud", f.at)
				_wave(e, f, 4.5, 8.0)
		Phantom.DAZED:
			e._anim(f, "dazed")
			f.timer -= dt
			if f.timer <= 0.0:
				f.phase = Phantom.RISE
		Phantom.RISE:
			e._anim(f, "idle")
			f.at.y = move_toward(f.at.y, hover, 420.0 * S * dt)
			if f.at.y >= hover - 0.01:
				_to(e, f, Phantom.FLOAT, 1.0)
	f.at.y = maxf(f.at.y, floor_y)


## Ghost fire: a ball over each of a few players, falling straight down.
static func _volley(e: MapEnemies, f: MapEnemies.Foe) -> void:
	var ps: Array[MapPlayer] = e.world.players
	if ps.is_empty():
		return
	var top := _floor(e, f) + 7.0
	for i in mini(ps.size(), 2 + int(rage(f))):
		var tp: MapPlayer = ps[(f.count + i) % ps.size()]
		var at := tp.global_position
		e.fire(Vector3(at.x, maxf(top, at.y + 5.0), at.z), at, "fire", Vector3(0, -0.01, 0), (650.0 + rage(f) * 60.0) * S)
	Sfx.play(&"throw", f.at, 0.7)


# --- Captain Cannonbeard: walks at the crew firing his hand cannon, leaps at them, calls crabs. Stomps clang
# off his hat: knock it off (a thrown friend, a pound), and stomp him while he runs for it.

static func _captain(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	e._fall(f, dt)
	f.timer -= dt
	match f.phase:
		Captain.WALK:
			e._anim(f, "walk")
			_face(f, p, 30.0 * S)
			_step(e, f, f.dir, (80.0 + rage(f) * 12.0) * S, dt)
			if f.timer <= 0.0:
				f.count += 1
				if f.count % 3 == 0:
					var to := (p.global_position - f.at) if p != null else f.dir * 200.0 * S
					to.y = 0.0
					f.vel = to.normalized() * minf(to.length() * 1.1, 520.0 * S) if to.length() > 0.05 else Vector3.ZERO
					f.vy = 980.0 * S
					f.on_floor = false
					_to(e, f, Captain.LEAP, 0.1, "jump")
					Sfx.play(&"jump", f.at, 0.6)
				else:
					f.count2 = 2 + int(rage(f) / 2.0)  # (shots)
					_to(e, f, Captain.AIM, 0.5, "fire")
		Captain.AIM:
			_face(f, p, 30.0 * S)
			e._anim(f, "fire")
			if f.timer <= 0.0:
				var at := p.global_position if p != null else f.at + f.dir * 300.0 * S
				_lob(e, f, at, "cannonball", 1.0, 560.0, 480.0, 1200.0, 0.55)
				Sfx.play(&"cannon", f.at, 0.9)
				f.count2 -= 1
				f.timer = 0.45
				if f.count2 <= 0:
					_to(e, f, Captain.WALK, maxf(1.0, 2.0 - rage(f) * 0.15), "walk")
					if f.count % 2 == 0 and e.minions(f, "walker") < 3:
						var o := e.summon("walker", f.at - f.dir * 1.6, f, "crab")
						if o != null:
							o.dir = -f.dir
							o.speed = 80.0 * S
						Sfx.play(&"pop", f.at, 0.8)
		Captain.LEAP:
			if f.vel != Vector3.ZERO:
				_step(e, f, f.vel.normalized(), f.vel.length(), dt)
			if f.on_floor and f.vy <= 0.0 and f.timer <= 0.0:
				f.vel = Vector3.ZERO
				_to(e, f, Captain.WALK, 1.2, "walk")
				Sfx.play(&"thud", f.at, 0.8)
				_wave(e, f, 4.5, 8.0)
		Captain.DAZED:
			e._anim(f, "hatless")
			if f.timer <= 0.0:
				_to(e, f, Captain.HATLESS, 4.5)
		Captain.HATLESS:
			e._anim(f, "hatless")
			if p != null:  # runs from the nearest player, looking for his hat
				f.dir = MapEnemies._dir_to(p.global_position, f.at)
			if not _step(e, f, f.dir, 170.0 * S, dt):
				var turn := DetMath.yaw(f.dir, PI * 0.5)
				_step(e, f, turn, 170.0 * S, dt)
			if f.timer <= 0.0:
				_hat_back(e, f)


static func _knock_hat(e: MapEnemies, f: MapEnemies.Foe) -> void:
	f.hat_on = false
	_to(e, f, Captain.DAZED, 1.0, "hatless")
	Sfx.play(&"bump", f.at, 0.7)
	Vfx.spawn("poof", f.at + Vector3.UP * f.tall)


static func _hat_back(e: MapEnemies, f: MapEnemies.Foe) -> void:
	f.hat_on = true
	_to(e, f, Captain.WALK, 1.0, "walk")
	Sfx.play(&"powerup", f.at, 0.6)


# --- the Pharaoh: floats high, gliding side to side, raining fire and raising mummies. Each hit makes him
# vanish and come back on the far side.

const LIFT := 3.4 * TILE   # floor to his feet: out of a jump's reach, a double jump just gets there (as his level)


static func _pharaoh(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	var floor_y := _floor(e, f)
	var half := 6.0 * TILE
	f.timer -= dt
	f.node.visible = f.phase != Pharaoh.VANISH
	match f.phase:
		Pharaoh.FLOAT:
			if f.hurt_t > 0.0:
				e._anim(f, "hurt" if int(f.hurt_t * 12.0) % 2 == 0 else "float")
			else:
				e._anim(f, "float")
			f.cycle += dt * (0.5 + rage(f) * 0.08)
			var want := _along(f, DetMath.sin(f.cycle), half) + Vector3.UP * (floor_y + LIFT + DetMath.sin(f.cycle * 3.0) * 14.0 * S)
			f.at = f.at.move_toward(want, 260.0 * S * dt)
			_face(f, p, 20.0 * S)
			if f.timer <= 0.0:
				_to(e, f, Pharaoh.CAST, 0.8, "cast")
				Sfx.play(&"secret", f.at, 0.6)
		Pharaoh.CAST:
			e._anim(f, "cast")
			_face(f, p, 20.0 * S)
			if f.timer <= 0.0:
				f.count += 1
				if f.count % 2 == 1 or f.hp <= 2:
					_fire_rain(e, f)
				if f.count % 2 == 0 or f.hp <= 2:
					for i in mini(2, 3 - e.minions(f, "mummy")):
						var o := e.summon("mummy", _along(f, -0.6 if i == 0 else 0.6, half) + Vector3.UP * floor_y, f)
						if o != null:
							o.speed = 50.0 * S
					Sfx.play(&"crumble", f.at, 0.6)
				_to(e, f, Pharaoh.FLOAT, maxf(1.6, 3.0 - rage(f) * 0.25), "float")
		Pharaoh.VANISH:
			if f.timer <= 0.0:  # back on the far side of the arena from the nearest player
				var sd := -1.0 if p != null and (p.global_position - f.home).dot(f.axis) > 0.0 else 1.0
				f.cycle = DetMath.asin(sd)
				f.at = _along(f, sd, half) + Vector3.UP * (floor_y + LIFT)
				f.node.visible = true
				Sfx.play(&"beam_in", f.at, 0.6)
				_to(e, f, Pharaoh.FLOAT, 1.6, "float")


## Fire rain: a row of fireballs falling across the arena, in two staggered lines.
static func _fire_rain(e: MapEnemies, f: MapEnemies.Foe) -> void:
	var top := _floor(e, f) + 10.0 * TILE
	var n := 5 + int(rage(f))
	var across := DetMath.yaw(f.axis, PI * 0.5)
	for i in n:
		var k := -1.0 + (float(i) + 0.5) * 2.0 / float(n) + float((f.count * 41 + i * 67) % 80 - 40) * S / _span(f)
		var at := _along(f, k, _span(f) * 0.8) + across * (1.2 if i % 2 == 0 else -1.2)
		e.fire(Vector3(at.x, top, at.z), at, "fire", Vector3(0, -0.01, 0), (700.0 + float(i) * 30.0) * S)
	Sfx.play(&"boom", f.at, 1.4)


# --- the Skeleton King: stalks you throwing arcs of bones, raises skeletons. A stomp drops him into a pile
# of bones, and only then can he be hurt: pound the pile (1), or land a pound together right by it (2).

static func _skeleton(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	e._fall(f, dt)
	f.timer -= dt
	match f.phase:
		Skeleton.WALK:
			e._anim(f, "walk")
			_face(f, p, 40.0 * S)
			_step(e, f, f.dir, (70.0 + rage(f) * 18.0) * S, dt)
			if f.timer <= 0.0:
				f.count += 1
				if f.count % 4 == 0:
					_to(e, f, Skeleton.SUMMON, 0.8, "throw")
				else:
					_to(e, f, Skeleton.THROW, 0.5, "throw")
		Skeleton.THROW:
			e._anim(f, "throw")
			_face(f, p, 40.0 * S)
			if f.timer <= 0.0:
				var n := 3 + int(rage(f) / 2.0)
				var at := p.global_position if p != null else f.at + f.dir * 300.0 * S
				for i in n:  # an arc of bones, each landing a little further on
					_lob(e, f, at, "bone", 1.2, 620.0, 620.0 + float(i) * 40.0, 1300.0, 0.85, (float(i) - float(n - 1) * 0.5) * 90.0)
				Sfx.play(&"throw", f.at, 0.7)
				_to(e, f, Skeleton.WALK, maxf(1.0, 2.2 - rage(f) * 0.2), "walk")
		Skeleton.SUMMON:
			e._anim(f, "throw")
			if f.timer <= 0.0:
				var side := DetMath.yaw(f.dir, PI * 0.5)
				for i in mini(2, 3 - e.minions(f, "skeleton")):
					var o := e.summon("skeleton", f.at + side * (-2.1 if i == 0 else 2.1), f)
					if o != null:
						o.speed = 80.0 * S
				Vfx.spawn("poof", f.at + Vector3.UP * 0.8)
				Sfx.play(&"crumble", f.at, 0.6)
				_to(e, f, Skeleton.WALK, 2.0, "walk")
		Skeleton.PILE:
			e._anim(f, "pile")
			if f.timer <= 0.0:
				_to(e, f, Skeleton.RISE, 0.5, "rise")
				Sfx.play(&"thud", f.at, 0.8)
		Skeleton.RISE:
			e._anim(f, "rise")
			if f.timer <= 0.0:
				_to(e, f, Skeleton.WALK, 1.0, "walk")


static func _collapse(e: MapEnemies, f: MapEnemies.Foe) -> void:
	_to(e, f, Skeleton.PILE, 3.2 - rage(f) * 0.15, "pile")
	f.pounders = 0
	Sfx.play(&"crumble", f.at, 0.8)


## A pound on (or right by) the pile: 1, and a second friend's pound landing with it makes it 2.
static func _pound_pile(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer) -> void:
	if f.phase != Skeleton.PILE and f.phase != Skeleton.RISE:
		return
	var bit := 1 << p.slot
	if e.world.tick - f.pound_tick > SYNC_TICKS:
		f.pound_tick = e.world.tick
		f.pounders = 0
	if f.pounders & bit:
		return
	var first := f.pounders == 0
	f.pounders |= bit
	if first:
		take_hit(e, f, 1)
	elif f.hp > 0 and f.alive:  # in sync: one more
		f.hp -= 1
		Sfx.play(&"boss_hit", f.at, 1.2)
		if f.hp <= 0:
			_beaten(e, f)


# --- the Mothership: cruises high dropping goo and martians, swoops low over a player and beams them up into
# its hull. Stomp its dome while it's down low; a pound lands any time.

static func _ufo(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, dt: float) -> void:
	var floor_y := _floor(e, f)
	var high := floor_y + 8.0 * TILE
	var low := floor_y + 3.2 * TILE
	var half := 6.0 * TILE
	f.timer -= dt
	match f.phase:
		Ufo.CRUISE:
			e._anim(f, "fly")
			f.cycle += dt * (0.6 + rage(f) * 0.08)
			var want := _along(f, DetMath.sin(f.cycle), half) + Vector3.UP * (high + DetMath.sin(f.cycle * 4.0) * 10.0 * S)
			f.at = f.at.move_toward(want, 320.0 * S * dt)
			if f.shot_t <= 0.0:  # goo
				f.shot_t = maxf(0.7, 1.4 - rage(f) * 0.12)
				var to := (p.global_position - f.at) if p != null else Vector3.ZERO
				to.y = 0.0
				var v := to.normalized() * minf(to.length() * 0.6, 300.0 * S) if to.length() > 0.05 else Vector3.ZERO
				e.fire(f.at, f.at + v, "venom", v + Vector3(0, -0.01, 0), 900.0 * S)
				Sfx.play(&"bubble", f.at, 0.5)
			if f.timer <= 0.0:
				f.count += 1
				if f.count % 2 == 0:
					for i in mini(2, 3 - e.minions(f, "walker")):
						var o := e.summon("walker", f.at + f.axis * (-0.9 + 1.8 * i), f, "martian")
						if o != null:
							o.at = f.at + f.axis * (-0.9 + 1.8 * i)
							o.speed = 75.0 * S
							o.dir = f.axis * (-1.0 if i == 0 else 1.0)
					Sfx.play(&"pop", f.at, 0.7)
				var to := Vector3(p.global_position.x, 0.0, p.global_position.z) if p != null else Vector3(f.at.x, 0.0, f.at.z)
				var off := to - Vector3(f.home.x, 0.0, f.home.z)
				if off.length() > half:
					to = Vector3(f.home.x, 0.0, f.home.z) + off.normalized() * half
				f.aim = Vector3(to.x, low, to.z)
				f.phase = Ufo.DESCEND
				Sfx.play(&"beep", f.at, 0.5)
		Ufo.DESCEND:
			f.at = f.at.move_toward(f.aim, (380.0 + rage(f) * 30.0) * S * dt)
			if f.at.distance_to(f.aim) < 0.04:
				_to(e, f, Ufo.BEAM, 3.0, "beam")
				Sfx.play(&"beam_out", f.at, 0.5)
		Ufo.BEAM:
			e._anim(f, "beam")
			if p != null:
				var to := Vector3(p.global_position.x, f.at.y, p.global_position.z)
				var off := Vector3(to.x - f.home.x, 0.0, to.z - f.home.z)
				if off.length() <= half:
					f.at = f.at.move_toward(to, (40.0 + rage(f) * 12.0) * S * dt)
			for q: MapPlayer in e.world.players:  # the tractor beam lifts whoever's under it
				if q.carrier == null and MapEnemies._flat(q.global_position - f.at) < 70.0 * S + 0.3 and q.global_position.y < f.at.y:
					q.velocity.y = minf(q.velocity.y + Tuning.FAN_LIFT * 1.2 * S * dt, 500.0 * S)
			if f.timer <= 0.0:
				f.phase = Ufo.RISE
		Ufo.RISE:
			e._anim(f, "fly")
			f.at = f.at.move_toward(Vector3(f.at.x, high, f.at.z), 300.0 * S * dt)
			if f.at.y >= high - 0.01:
				f.cycle = DetMath.asin(clampf((f.at - f.home).dot(f.axis) / half, -1.0, 1.0))
				_to(e, f, Ufo.CRUISE, maxf(2.5, 4.5 - rage(f) * 0.3), "fly")
	if f.hurt_t > 0.0 and int(f.hurt_t * 12.0) % 2 == 0:
		e._anim(f, "hurt")
	_beam_glow(e, f, floor_y)


## The tractor beam's glow under it (presentation only).
static func _beam_glow(e: MapEnemies, f: MapEnemies.Foe, floor_y: float) -> void:
	var on := f.alive and f.phase == Ufo.BEAM
	if f.extra == null:
		if not on:
			return
		var m := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.45
		cone.bottom_radius = 70.0 * S + 0.3
		cone.height = 1.0
		m.mesh = cone
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.75, 1.0, 0.6, 0.25)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		e._parent.add_child(m)
		f.extra = m
	f.extra.visible = on
	if on:
		var h := maxf(f.at.y - floor_y, 0.1)
		f.extra.scale = Vector3(1.0, h, 1.0)
		f.extra.position = Vector3(f.at.x, floor_y + h * 0.5, f.at.z)


## A lob at `at` from about its hands (`hands` of the way up it): across = the distance times `k`, at most
## `most` px/s, `up` px/s up, falling by `grav` px/s^2 (as the levels' "ball" shots). `spread` px/s more
## (or less) across, for a fan of them.
static func _lob(e: MapEnemies, f: MapEnemies.Foe, at: Vector3, kind: String, k: float, most: float, up: float,
		grav: float, hands: float, spread := 0.0) -> void:
	var from := f.at + f.dir * f.reach * 0.6 + Vector3.UP * f.tall * hands
	var to := Vector3(at.x - from.x, 0.0, at.z - from.z)
	var dir := to.normalized() if to.length() > 0.05 else f.dir
	var across := clampf(to.length() / S * k, 0.0, most) + spread
	e.fire(from, at, kind, dir * across * S + Vector3.UP * up * S, grav * S)


# --- what hurts them, and what they do when hurt

## A player touching it (MapEnemies._contact has checked they're in its box): the boss's own rule.
static func touch(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer, stomp: bool, pounding: bool) -> void:
	var star := p.has_star()
	var ready := f.hurt_t <= 0.0
	var big := 900.0 * S
	match f.type:
		"boss_blob":
			if ready and (stomp or p.thrown or star):
				take_hit(e, f)
				if stomp:
					p.bounce(big)
			elif stomp:
				p.bounce(MapEnemies.STOMP_BOUNCE)
			elif ready:
				e.world.hurt_player(p, f.at)
		"boss_chicken":
			var open := f.phase == Chicken.DAZED or f.phase == Chicken.WINDED
			if f.phase == 0 and not star:
				if stomp:
					p.bounce(MapEnemies.STOMP_BOUNCE)
				return
			if ready and (star or (open and (stomp or p.thrown))):
				take_hit(e, f)
				if stomp:
					p.bounce(980.0 * S)
			elif stomp:  # off his crown
				p.bounce(760.0 * S)
				Sfx.play(&"bump", f.at, 1.3)
			elif not open and ready:
				e.world.hurt_player(p, f.at)
		"boss_bull", "boss_golem", "boss_phantom":
			var dazed: bool = f.phase == (Bull.DAZED if f.type == "boss_bull" else (Golem.DAZED if f.type == "boss_golem" else Phantom.DAZED))
			if f.phase == 0 and not star:
				if stomp:
					p.bounce(MapEnemies.STOMP_BOUNCE)
				return
			if ready and (star or (dazed and (stomp or p.thrown))):
				take_hit(e, f)
				if stomp:
					p.bounce(950.0 * S)
			elif stomp and (dazed or f.type != "boss_phantom"):
				p.bounce(780.0 * S if f.type == "boss_bull" else MapEnemies.STOMP_BOUNCE)  # (El Toro: bucked off)
				if f.type == "boss_bull":
					Sfx.play(&"snort", f.at, 1.1)
			elif not dazed and ready:
				e.world.hurt_player(p, f.at)
		"boss_dragon":
			var feet := p.global_position.y - MapPlayer.FEET
			if stomp or on_back(f, p) or feet >= back_top(f) - 0.3:  # its back is a platform: safe to stand on
				return  # (a pound counts when it lands there: pound_landed)
			if star and ready:
				take_hit(e, f)
			elif ready:
				e.world.hurt_player(p, f.at)
		"boss_captain":
			if f.hat_on:
				if ready and (p.thrown or star or (stomp and pounding)):
					_knock_hat(e, f)
					if stomp:
						p.bounce(820.0 * S)
				elif stomp:  # clang: it bounces off the hat
					p.bounce(700.0 * S)
					Sfx.play(&"bump", f.at, 1.2)
				elif ready and f.phase != Captain.DAZED:
					e.world.hurt_player(p, f.at)
			elif ready and (stomp or p.thrown or star):
				take_hit(e, f)
				if stomp:
					p.bounce(big)
		"boss_pharaoh":
			if f.phase == Pharaoh.VANISH:
				return
			if ready and (stomp or p.thrown or star):
				take_hit(e, f)
				if stomp:
					p.bounce(850.0 * S)
			elif stomp:
				p.bounce(MapEnemies.STOMP_BOUNCE)
			elif ready:
				e.world.hurt_player(p, f.at)
		"boss_skeleton":
			if f.phase == Skeleton.PILE or f.phase == Skeleton.RISE:
				if pounding and stomp:
					_pound_pile(e, f, p)
					p.pound = MapPlayer.Pound.NONE
					p.bounce(700.0 * S)
				return  # a heap of bones doesn't hurt
			if star or stomp:
				_collapse(e, f)
				if stomp:
					p.bounce(820.0 * S)
			elif ready:
				e.world.hurt_player(p, f.at)
		"boss_ufo":
			if f.phase == 0 and not star:
				if stomp:
					p.bounce(MapEnemies.STOMP_BOUNCE)
				return
			if ready and (star or p.thrown or (stomp and (f.phase != Ufo.CRUISE or pounding))):
				take_hit(e, f)
				if stomp:
					p.bounce(big)
			elif stomp:
				p.bounce(MapEnemies.STOMP_BOUNCE)
			elif ready:
				e.world.hurt_player(p, f.at)


## Someone landed a ground pound (MapEnemies.tick): the Skeleton King's pile feels one landing right by it.
static func pound_landed(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer) -> void:
	if f.type == "boss_skeleton" and MapEnemies._flat(p.global_position - f.at) < 4.0 * TILE:
		_pound_pile(e, f, p)
	elif f.type == "boss_dragon" and on_back(f, p):  # a pound landed on its back (World._sync_pound's)
		_pound_back(e, f, p)


## A pound on the Sky Dragon's back: it takes friends' pounds landing together (SYNC_POUND_WINDOW) - two, or
## one playing alone; a lone one makes it flinch.
static func _pound_back(e: MapEnemies, f: MapEnemies.Foe, p: MapPlayer) -> void:
	if f.phase == 0 or f.hurt_t > 0.0:
		return
	var bit := 1 << p.slot
	if e.world.tick - f.pound_tick > SYNC_TICKS:
		f.pound_tick = e.world.tick
		f.pounders = 0
	f.pounders |= bit
	var n := 0
	for i in 32:
		if f.pounders & (1 << i):
			n += 1
	if n >= mini(2, e.world.players.size()):
		f.pounders = 0
		take_hit(e, f)
	else:
		f.state_t = 0.25  # (a flinch)
		Sfx.play(&"thud", f.at)
		if not f.told and e.world.has_method(&"_show_card_text"):
			f.told = true
			e.world._show_card_text("Pound on its back TOGETHER!")


## Power-up attacks pass through some of them (Enemy.chip: asleep, blinking, vanished).
static func can_chip(f: MapEnemies.Foe) -> bool:
	return f.alive and f.hurt_t <= 0.0 and f.phase != 0 and not (f.type == "boss_pharaoh" and f.phase == Pharaoh.VANISH)


## What a hit does (a full meter of chips, a lit bomber's blast, a kicked shell): the Captain's hat first.
static func full_hit(e: MapEnemies, f: MapEnemies.Foe) -> void:
	if f.type == "boss_captain" and f.hat_on:
		_knock_hat(e, f)
	else:
		take_hit(e, f, 1)


static func take_hit(e: MapEnemies, f: MapEnemies.Foe, n := 1) -> void:
	if not f.alive or f.hurt_t > 0.0:
		return
	f.hp -= n
	f.hurt_t = float(HURT_TIME.get(f.type, 1.2))
	Sfx.play(&"boss_hit", f.at)
	if f.hp <= 0:
		_beaten(e, f)
		return
	if f.phase == 0:
		_wake(e, f)
	match f.type:
		"boss_bull": _to(e, f, Bull.TROT, 1.0, "walk")
		"boss_golem": _to(e, f, Golem.IDLE, 1.2, "idle")
		"boss_dragon":
			Sfx.play(&"roar", f.at, 0.9)
			_buck(e, f, 820.0 * S)
			_to(e, f, Dragon.HURT, 1.2, "hurt")
		"boss_phantom":
			e._anim(f, "hurt")
			f.phase = Phantom.RISE
		"boss_captain": _hat_back(e, f)
		"boss_pharaoh":
			_to(e, f, Pharaoh.VANISH, 0.7)
			f.node.visible = false
			Vfx.spawn("poof", f.at + Vector3.UP * f.tall * 0.5)
			Sfx.play(&"beam_out", f.at, 0.6)
		"boss_skeleton": _to(e, f, Skeleton.RISE, 0.6, "rise")
		"boss_ufo": f.phase = Ufo.RISE
		"boss_chicken": _to(e, f, Chicken.STRUT, 0.9, "strut")


## Beaten for good: it falls away, its minions with it, and the map remembers.
static func _beaten(e: MapEnemies, f: MapEnemies.Foe) -> void:
	f.state = MapEnemies.State.DYING
	f.state_t = MapEnemies.DIE_TIME * 2.0
	f.vy = 6.0
	f.alive = false
	if e.world.has_method(&"pop_coins"):  # (a shower of coins for beating it)
		e.world.call(&"pop_coins", f.at, 12)
	if f.back != null:  # (nothing to stand on any more)
		f.back.queue_free()
		f.back = null
		for p: MapPlayer in e.world.players:
			p.collision_mask &= ~BACK_LAYER
	f.node.visible = true
	if f.extra != null:
		f.extra.visible = false
	for o in e.foes:
		if o.owner_foe == f and o.alive and o.state != MapEnemies.State.DYING:
			e._down(o, Vector3.ZERO)
	if f.type == "boss_dragon":
		Achievements.add("dragon")
	elif f.type == "boss_skeleton":
		Achievements.add("skeleton_king")
	e.world.boss_beaten(f.key, f.type)
