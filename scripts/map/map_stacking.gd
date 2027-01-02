class_name MapStacking extends RefCounted

## Player carrying and throwing for the world map. A stack is a chain of direct
## references: rider.carrier == base <=> base.carried == rider.

const GRAB_RANGE := 1.5
const AIR_GRAB_RANGE := 2.0
const HEAD_OFFSET := MapPlayer.PX * MapPlayer.STRETCH * MapPlayer.STACK_HEAD_ROW
const PICKUP_COOLDOWN := 0.4
const THROW_COOLDOWN := 0.5
const TOWER_THROW_COOLDOWN := 1.0
## Throws were tuned by feel under a gravity of 28; lifts scale with gravity so they
## keep those flight times and distances.
const LIFT_K := MapPlayer.GRAVITY / 28.0
const THROW_SPEED := MapPlayer.RUN * 1.6
const THROW_LIFT := MapPlayer.RUN * 1.45 * LIFT_K
const TOWER_THROW_SPEED := MapPlayer.RUN * 0.9
const TOWER_THROW_LIFT := MapPlayer.RUN * 1.7 * LIFT_K
const TOWER_THROW_STEP := 1.0 * LIFT_K
const THROW_UP_SPEED := MapPlayer.RUN * 0.3
const THROW_UP_LIFT := MapPlayer.RUN * 2.35 * LIFT_K
const PASS_RANGE := 22.5
const PASS_SPEED := MapPlayer.RUN * 2.3
const PASS_TIME_MIN := 0.3
const PASS_TIME_MAX := 0.8
const PASS_LEAD := 0.6
const PASS_MAX_SPEED := MapPlayer.RUN * 3.75
const PASS_DROP_MAX := 4.0
const CATCH_RANGE := 2.25
const CATCH_COOLDOWN := 0.15
## Momentum: a throw carries the thrower's own speed (a sprinting throw flies much further than a standing
## one), and a throw on the way up a jump keeps part of the rise.
const MOMENTUM_CARRY := 1.0
const RISE_CARRY := 0.6
const ARC_TIME := 6.0  # the preview follows a throw this long at most (to its landing)
const SNAP_TIME := 0.08
const CLIMB_TIME := 0.35


## Set by the WorldMap: thrower -> what the one on their head would be thrown at (MapWeapons.throw_target), {} for nobody.
static var lock_hook := Callable()


static func lock_of(p: MapPlayer) -> Dictionary:
	return lock_hook.call(p) if lock_hook.is_valid() and p.carried != null else {}


## The launch that brings `rider` down on `aim`'s middle (leading a moving one), as the sim steps a flight: MapCarry._aimed's
## sums with the rider's own gravity, in the thrower's frame - slower the further down it is, so the fall cap never cuts it short.
static func lob(p: MapPlayer, rider: MapPlayer, aim: Dictionary) -> Vector3:
	var g := MapPlayer.GRAVITY * rider.grav_mult()
	var cap := MapPlayer.MAX_FALL * (Tuning.MOON_FALL if rider.has_power("moon_boots") else 1.0)
	var tv := p.unturned(aim.vel as Vector3)
	var to := p.unturned((aim.mid as Vector3) - rider.global_position)
	var flight := MapCarry.AIM_FLIGHT.x
	for i in 2:  # (where it'll be by then, twice over)
		flight = clampf(Vector2(to.x + tv.x * flight, to.z + tv.z * flight).length() / THROW_SPEED, MapCarry.AIM_FLIGHT.x, MapCarry.AIM_FLIGHT.y)
	var drop := maxf(-to.y, 0.0)
	var least := (cap - sqrt(maxf(cap * cap - 2.0 * g * drop, 0.0))) / g
	flight = maxf(flight, least)
	return Vector3(to.x / flight + tv.x, to.y / flight + 0.5 * g * flight + 0.5 * g / float(Net.TICK_HZ), to.z / flight + tv.z)


static func bottom_of(p: MapPlayer) -> MapPlayer:
	while p.carrier != null:
		p = p.carrier
	return p


static func top_of(p: MapPlayer) -> MapPlayer:
	while p.carried != null:
		p = p.carried
	return p


static func tower_above(p: MapPlayer) -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	var rider := p.carried
	while rider != null:
		out.append(rider)
		rider = rider.carried
	return out


static func same_stack(a: MapPlayer, b: MapPlayer) -> bool:
	return bottom_of(a) == bottom_of(b)


## STACKERZ: the more on the stack (and the more in sync), the stronger its jump (StackSync, as in 2D).
static func power_factor(p: MapPlayer) -> float:
	return StackSync.jump_power(p)


## As Stacking.drive_grab: someone driving a stack of bots tapped Grab (1) or held it (2).
static func drive_grab(p: MapPlayer, what: int, players: Array[MapPlayer], devices: Dictionary) -> void:
	if what == 1:
		if p.carried != null:
			throw(p, players)
		elif p.carrier.grab_cd <= 0.0:
			if p.wish.length() > 0.2:
				p.carrier.face_dir = p.wish.normalized()
			throw(p.carrier, players)
		return
	StackSync.stand_down(p, devices)
	var base := bottom_of(p)
	var n := 0
	var all := tower_above(base)
	for r in all:  # (hopping down all round)
		var out := base.face_dir.rotated(Vector3.UP, TAU * n / maxi(all.size(), 2)) * MapPlayer.WALK * 0.6
		detach(r, Vector3(base.velocity.x + out.x, MapPlayer.JUMP * 0.55, base.velocity.z + out.z))
		r.jumps_used = 1
		r.cutting = true
		n += 1
	Sfx.play(&"dismount", p.global_position)


static func on_grab(p: MapPlayer, players: Array[MapPlayer]) -> bool:
	if p.grab_cd > 0.0:
		return false
	if p.carried != null:
		throw(p, players)
		return true

	var origin := bottom_of(p).global_position
	var reach := GRAB_RANGE if p.grounded() or p.carrier != null else AIR_GRAB_RANGE
	var best: MapPlayer = null
	var best_distance := reach
	for other in players:
		if not _can_pickup(p, other):
			continue
		var distance := origin.distance_to(other.global_position)
		if distance < best_distance:
			best = other
			best_distance = distance
	if best == null:
		return false
	attach(best, p, CLIMB_TIME if p.carrier != null else SNAP_TIME)
	Sfx.play(&"grab", p.global_position)
	return true


static func attach(rider: MapPlayer, base: MapPlayer, climb_time := SNAP_TIME) -> void:
	if rider == base or rider.carrier != null or base.carried != null or same_stack(rider, base):
		return
	if rider.bubble or rider.out or bottom_of(base).bubble or base.bubble or base.out:
		return  # (nobody rides a bubble: it would float off with the lot of them)
	if not Session.may_stack(rider.slot, base.slot):
		return
	rider.climb_from = rider.global_position
	rider.climb_t = climb_time
	rider.climb_dur = climb_time
	rider.carrier = base
	rider.landed_head = -1
	base.carried = rider
	rider._set_collider_height(MapPlayer.BODY_HEIGHT)
	rider.shape.set_deferred(&"disabled", true)
	rider.mode = MapPlayer.Mode.NORMAL
	rider.mode_t = 0.0
	rider.velocity = Vector3.ZERO
	rider.was_on_floor = true
	rider.jumps_used = 0
	rider.jump_chain = 0
	rider.chain_t = 0.0
	rider.coyote_t = 0.0
	rider.buffer_t = 0.0
	rider.cutting = false
	rider.air_roll = false
	rider.pound = MapPlayer.Pound.NONE
	rider.spin_t = 0.0
	rider.land_t = 0.0
	rider.pickup_cd = PICKUP_COOLDOWN
	rider.grab_t = 0.2
	base.grab_t = 0.2
	rider.thrown = false
	rider.bounce_t = 0.0
	if climb_time <= 0.0:
		rider.set_up(base.ground_up, base.global_position)
		rider.global_position = base.global_position + base.ground_up * HEAD_OFFSET
	rider.stack_names = []  # (it was the bottom of its own stack: the whole one's names are on its new bottom)
	rider.stack_name_signature = ""
	_sync_stack_presentation(base)


static func detach(rider: MapPlayer, launch: Vector3) -> void:
	if rider.carrier == null:
		return
	var base := rider.carrier
	base.carried = null
	rider.carrier = null
	rider.shape.set_deferred(&"disabled", false)
	rider.velocity = launch
	rider.was_on_floor = false
	rider.coyote_t = 0.0
	rider.buffer_t = 0.0
	rider.climb_t = 0.0
	rider.climb_dur = 0.0
	rider.pickup_cd = PICKUP_COOLDOWN
	rider.sync_wait.fill(0)
	rider.sync_roll = false
	StackSync.let_go(rider)
	_sync_stack_presentation(base)
	_sync_stack_presentation(rider)


static func throw(p: MapPlayer, players: Array[MapPlayer]) -> void:
	if p.carried == null:
		return
	if p.carrier == null and p.grounded() and p.carried.carried != null:
		tower_throw(p)
		return
	var rider := p.carried
	detach(rider, throw_velocity(p, rider, players))
	if MapFaith.current != null:
		MapFaith.current.thrown(p, rider)  # (harm that comes to them now is on the thrower)
	rider.thrown = true
	rider.throw_t = 0.28
	p.throw_t = 0.28
	p.grab_cd = THROW_COOLDOWN
	Sfx.play(&"throw", p.global_position)
	Achievements.add("throws")


static func throw_velocity(p: MapPlayer, rider: MapPlayer, players: Array[MapPlayer]) -> Vector3:
	var catcher := pass_target(p, rider, players)
	if catcher != null:
		var from := rider.global_position
		var distance := from.distance_to(catcher.global_position)
		var flight := clampf(distance / PASS_SPEED, PASS_TIME_MIN, PASS_TIME_MAX)
		var to := catcher.global_position + catcher.turned(Vector3(catcher.velocity.x, 0.0, catcher.velocity.z)) \
			* flight * PASS_LEAD
		if not catcher.grounded():
			to += catcher.ground_up * maxf(catcher.velocity.y * flight - 0.5 * MapPlayer.GRAVITY * flight * flight,
				-PASS_DROP_MAX)
		if p.ground_up != Vector3.UP:  # (by the thrower's own up)
			to = from + p.unturned(to - from)
		return Vector3((to.x - from.x) / flight,
			(to.y - from.y) / flight + 0.5 * MapPlayer.GRAVITY * flight,
			(to.z - from.z) / flight).limit_length(PASS_MAX_SPEED)
	var aim := lock_of(p)
	if not aim.is_empty():  # (locked on, as a prop is)
		return lob(p, rider, aim)
	if p.input.move_y < -0.5:
		return (p.face_dir * THROW_UP_SPEED + Vector3.UP * THROW_UP_LIFT) * PetGrowth.more(p.skills, "throw") + momentum(p)
	return (p.face_dir * THROW_SPEED + Vector3.UP * THROW_LIFT) * PetGrowth.more(p.skills, "throw") + momentum(p)


## What the thrower's own motion adds to a throw: all their ground speed, part of a jump's rise.
static func momentum(p: MapPlayer) -> Vector3:
	return Vector3(p.velocity.x * MOMENTUM_CARRY, maxf(p.velocity.y, 0.0) * RISE_CARRY, p.velocity.z * MOMENTUM_CARRY)


static func pass_target(p: MapPlayer, rider: MapPlayer, players: Array[MapPlayer]) -> MapPlayer:
	var best: MapPlayer = null
	var best_distance := PASS_RANGE
	for catcher in players:
		if catcher == p or catcher == rider or catcher.carrier != null or catcher.carried != null \
				or not catcher.input.is_held(InputFrame.GRAB) or same_stack(p, catcher):
			continue
		var offset := p.unturned(catcher.global_position - p.global_position)
		var flat_offset := Vector3(offset.x, 0.0, offset.z)
		if flat_offset.dot(p.face_dir) <= 0.2 or absf(offset.y) > PASS_RANGE * 0.6:
			continue
		var distance := offset.length()
		if distance < best_distance:
			best = catcher
			best_distance = distance
	return best


static func preview(p: MapPlayer, players: Array[MapPlayer]) -> Dictionary:
	if p.carried == null:
		return {}
	var tower := p.carrier == null and p.grounded() and p.carried.carried != null
	if tower:
		return {velocity = tower_velocity(p), catcher = null, tower = true, duration = ARC_TIME}
	var catcher := pass_target(p, p.carried, players)
	var velocity := throw_velocity(p, p.carried, players)
	var duration := ARC_TIME
	if catcher != null:
		duration = clampf(p.carried.global_position.distance_to(catcher.global_position) / PASS_SPEED,
			PASS_TIME_MIN, PASS_TIME_MAX)
	return {velocity = velocity, catcher = catcher, tower = false, duration = duration}


## The whole tower's launch (the lowest of it): at whoever it's locked on to, else ahead.
static func tower_velocity(p: MapPlayer) -> Vector3:
	var aim := lock_of(p)
	if not aim.is_empty():
		return lob(p, p.carried, aim)
	return p.face_dir * TOWER_THROW_SPEED + Vector3.UP * TOWER_THROW_LIFT + momentum(p)


static func tower_throw(p: MapPlayer) -> void:
	var first := tower_velocity(p)
	var tower: Array[MapPlayer] = []
	var rider := p.carried
	while rider != null:
		tower.append(rider)
		rider = rider.carried
	for i in tower.size():
		rider = tower[i]
		var launch := first + Vector3.UP * i * TOWER_THROW_STEP
		rider.face_dir = p.face_dir
		detach(rider, launch)
		if MapFaith.current != null:
			MapFaith.current.thrown(p, rider)
		rider.thrown = true
		rider.throw_t = 0.28
	p.throw_t = 0.28
	p.grab_cd = TOWER_THROW_COOLDOWN
	Sfx.play(&"throw", p.global_position, 0.75)


## The bottom of a tower was bonked: everyone on it is thrown clear along `dir`
## (the way it was rolling), the higher ones a little further (as Stacking.scatter).
static func scatter(base: MapPlayer, dir: Vector3) -> void:
	var k := 0
	for r in tower_above(base):
		var out := dir * (160.0 + 70.0 * k) * MapPlayer.MAP_SCALE
		detach(r, Vector3(out.x, (420.0 + 60.0 * k) * MapPlayer.MAP_SCALE, out.z))
		r.jumps_used = 1
		r.stun_on_land = true
		k += 1


## `p` is out of the stack altogether (knocked out, gone): whoever's on them is off, and so are they.
static func leave(p: MapPlayer) -> void:
	if p.carried != null:
		dismount(p.carried, Vector3.ZERO)
	if p.carrier != null:
		dismount(p, Vector3.ZERO)


static func dismount(rider: MapPlayer, dir: Vector3, spin := false) -> void:
	if rider.carrier == null:
		return
	var base := rider.carrier
	var launch := Vector3(base.velocity.x, MapPlayer.JUMP, base.velocity.z)
	if dir.length() > 0.1:
		launch.x += dir.x * MapPlayer.WALK * 0.5
		launch.z += dir.z * MapPlayer.WALK * 0.5
	detach(rider, launch)
	rider.jumps_used = 1
	rider.cutting = true
	if spin:
		rider.spin_t = MapPlayer.SPIN_TIME
		rider.spin_cd = MapPlayer.SPIN_COOLDOWN
	Sfx.play(&"jump" if not spin else &"dismount", rider.global_position)


static func sync(players: Array[MapPlayer], dt := 1.0 / 60.0) -> void:
	for base in players:
		if base.carrier != null:
			continue
		_sync_stack_presentation(base)
		var rider := base.carried
		while rider != null:
			rider.climb_t = maxf(rider.climb_t - dt, 0.0)
			var target := base.global_position + base.ground_up * HEAD_OFFSET
			rider.set_up(base.ground_up, base.global_position)  # (a stack stands the way its bottom does)
			if rider.climb_t > 0.0 and rider.climb_dur > 0.0:
				var k := 1.0 - rider.climb_t / rider.climb_dur
				rider.global_position = rider.climb_from.lerp(target, 1.0 - DetMath.pow(1.0 - k, 3.0))
			else:
				rider.global_position = target
			rider.velocity = Vector3(base.velocity.x, 0.0, base.velocity.z)
			rider.face_dir = bottom_of(base).face_dir
			rider.was_on_floor = true
			base = rider
			rider = rider.carried


static func _sync_stack_presentation(p: MapPlayer) -> void:
	var base := bottom_of(p)
	var count := 0
	var rider := base.carried
	var members: Array[MapPlayer] = [base]
	while rider != null:
		count += 1
		members.append(rider)
		rider = rider.carried
	base.set_stack_nameplate(members, 1.8 + count * HEAD_OFFSET)
	var level := 0
	var member: MapPlayer = base
	while member != null:
		# (and where its carrier's lean puts it: set without that, a stack leaning north or south came apart)
		member.sprite.position.z = (count - level) * MapPlayer.STACK_VISUAL_DEPTH + member._stack_shift.z
		level += 1
		member = member.carried


static func catches(players: Array[MapPlayer], tick := 0) -> void:
	for catcher in players:
		if catcher.carrier != null or catcher.carried != null or catcher.grab_cd > 0.0 \
				or catcher.pound != MapPlayer.Pound.NONE or not catcher.input.is_held(InputFrame.GRAB):
			continue
		for rider in players:
			if rider == catcher or not rider.thrown or rider.carrier != null or rider.carried != null \
					or same_stack(catcher, rider) or not Session.may_stack(catcher.slot, rider.slot):
				continue
			if catcher.global_position.distance_to(rider.global_position) <= CATCH_RANGE:
				attach(rider, catcher, SNAP_TIME)
				rider.pickup_cd = PICKUP_COOLDOWN
				catcher.grab_cd = CATCH_COOLDOWN
				Sfx.play(&"grab", catcher.global_position, 1.2)
				Achievements.add("catches")
				Goals.kind("catch", catcher.slot, rider.slot, tick)
				break


static func _can_pickup(p: MapPlayer, other: MapPlayer) -> bool:
	return other != p and not other.bubble and not other.out and not p.bubble and other.carrier == null and other.carried == null \
		and (other.pickup_cd <= 0.0 or other.thrown) and not same_stack(p, other) and Session.may_stack(p.slot, other.slot)
