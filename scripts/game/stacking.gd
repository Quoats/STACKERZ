class_name Stacking

## Everything about players standing on, carrying and throwing each other.
## The relationship is two direct references kept in sync here and nowhere else:
##   rider.carrier == base  <=>  base.carried == rider
## Towers are just chains of those links.


static func bottom_of(p: Player) -> Player:
	while p.carrier != null:
		p = p.carrier
	return p


static func top_of(p: Player) -> Player:
	while p.carried != null:
		p = p.carried
	return p


static func tower_above(p: Player) -> Array[Player]:
	var out: Array[Player] = []
	var r := p.carried
	while r != null:
		out.append(r)
		r = r.carried
	return out


static func same_stack(a: Player, b: Player) -> bool:
	return bottom_of(a) == bottom_of(b)


## STACKERZ: every player on your head makes your jump stronger, and more so the more in sync they are
## (StackSync). 1 for anyone not at the bottom of a stack.
static func power_factor(p: Player) -> float:
	return StackSync.jump_power(p)


## Jump power carrying `n` players (not counting their sync): each one adds StackSync.RIDER_JUMP (2D and 3D alike).
static func carry_power(n: int) -> float:
	return 1.0 + minf(StackSync.RIDER_JUMP * float(n), StackSync.RIDER_JUMP_MAX)


# ============================================================================
# Linking
# ============================================================================

static func attach(rider: Player, base: Player, climb_time: float) -> void:
	base.carried = rider
	rider.carrier = base
	rider.shape.set_deferred(&"disabled", true)
	rider._set_mode(Player.Mode.NORMAL)
	rider.velocity = Vector2.ZERO
	rider.thrown = false
	rider.grounded = true
	rider.jumps_used = 0
	rider.jump_t = -1.0
	rider.spin_t = 0.0
	rider.air_roll = false
	rider.climb_t = climb_time
	rider.climb_dur = climb_time
	rider.climb_from = rider.position
	rider.break_chain()
	_count_bot_stack(base)


## How many bots are piled on a person? (An achievement, no more.)
static func _count_bot_stack(p: Player) -> void:
	while p.carrier != null:
		p = p.carrier
	if p.is_a_bot():
		return
	var bots := 0
	while p.carried != null:
		p = p.carried
		bots += int(p.is_a_bot())
	if bots > 0:
		Achievements.reach("bot_stack", bots)


static func detach(rider: Player, vel: Vector2) -> void:
	if rider.carrier != null:
		rider.carrier.carried = null
	rider.carrier = null
	rider.shape.set_deferred(&"disabled", false)
	rider.velocity = vel
	rider.grounded = false
	rider.coyote_t = 0.0
	rider.head_grace = 0.0
	rider.climb_t = 0.0
	rider.pickup_cd = Tuning.PICKUP_COOLDOWN
	rider.sync_wait.fill(0)
	rider.sync_roll = false
	StackSync.let_go(rider)


## The bottom of a tower was bonked: everyone on it is thrown clear, the way it was
## rolling (`dir`), the higher ones a little further, and lands on their own.
static func scatter(base: Player, dir: float) -> void:
	var k := 0
	for r in tower_above(base):
		detach(r, Vector2(dir * (160.0 + 70.0 * k), -420.0 - 60.0 * k))
		r.jumps_used = 1
		r.stun_on_land = true  # (dazed once they land, like the one who got bonked)
		k += 1


## Glue every tower together, bottom up. Runs after all free players moved.
static func sync(players: Array[Player]) -> void:
	for p in players:
		if p.carrier == null and p.carried != null:
			var base := p
			var r := p.carried
			while r != null:
				var target := base.position + Tuning.HEAD_OFFSET
				if r.climb_t > 0.0:
					var t := 1.0 - r.climb_t / r.climb_dur
					t = 1.0 - DetMath.pow(1.0 - t, 3.0)
					r.position = r.climb_from.lerp(target, t)
				else:
					r.position = target
				r.velocity = Vector2(p.velocity.x, 0.0)
				r.grounded = true
				r.z_index = base.z_index + 1
				base = r
				r = r.carried


# ============================================================================
# Actions
# ============================================================================

## Someone driving a stack of bots tapped Grab (1: a throw) or held it (2: all off): StackSync.drive.
static func drive_grab(p: Player, what: int, players: Array[Player], devices: Dictionary) -> void:
	if what == 1:
		if p.carried != null:
			throw(p, players)
		elif p.carrier.grab_cd <= 0.0:
			p.carrier.facing = p.facing
			throw(p.carrier, players)
		return
	StackSync.stand_down(p, devices)
	var base := bottom_of(p)
	var k := 0
	for r in tower_above(base):  # (hopping down to either side, in turn)
		var side := float(p.facing) * (1.0 if r == p or k % 2 == 0 else -1.0)
		detach(r, Vector2(base.velocity.x + side * (120.0 + 50.0 * k), Tuning.RIDE_JUMP * 0.6))
		r.jumps_used = 1
		k += 1
	Sfx.play(&"dismount", p.position)

## Grab button: throw if holding someone, otherwise pick up the nearest player.
static func on_grab(p: Player, players: Array[Player]) -> void:
	if p.grab_cd > 0.0:
		return
	if p.mount != "":  # riding: GRAB hops off
		p.dismount_mount(true, false, p.position.x - p.facing)
		p.grab_cd = 0.3
		return
	if p.carried != null:
		if p.carrier == null and p.grounded and p.carried.carried != null:
			tower_throw(p)
		else:
			throw(p, players)
		return
	var best: Player = null
	var best_d := (Tuning.GRAB_RANGE if p.grounded or p.carrier != null else Tuning.AIR_GRAB_RANGE) + 0.01
	var from := bottom_of(p).position  # on a stack you reach down from the base
	for t in players:
		if _can_pickup(p, t):
			var d := from.distance_to(t.position)
			if d < best_d:  # ties go to the lower slot
				best = t
				best_d = d
	if best != null:
		# Lifting someone onto a tall stack makes them climb instead of teleporting.
		attach(best, p, Tuning.CLIMB_TIME if p.carrier != null else Tuning.SNAP_TIME)
		best.pickup_cd = Tuning.PICKUP_COOLDOWN
		Sfx.play(&"grab", p.position)


static func _can_pickup(p: Player, t: Player) -> bool:
	return t != p and not t.dead and not t.is_warping() and t.carrier == null and t.carried == null and (t.pickup_cd <= 0.0 or t.thrown) \
		and not t.finished and not same_stack(p, t) and t.mount == "" and Session.may_stack(p.slot, t.slot)


static func throw(p: Player, players: Array[Player] = []) -> void:
	var r := p.carried
	detach(r, throw_velocity(p, r, players))
	r.thrown = true
	p.grab_cd = Tuning.THROW_COOLDOWN
	Sfx.play(&"throw", p.position)
	Achievements.add("throws")
	if p.is_a_bot() != r.is_a_bot():
		Achievements.add("bot_tosses" if p.is_a_bot() else "bot_bowled")


## Where a throw goes: at a friend holding GRAB ("hands up") ahead of you, in an
## arc that meets them (leading a moving catcher a little); straight up-ish
## when you hold up; otherwise the usual long forward throw.
static func throw_velocity(p: Player, r: Player, players: Array[Player]) -> Vector2:
	var catcher := pass_target(p, r, players)
	if catcher != null:
		var from := r.position
		var dist := from.distance_to(catcher.position)
		var t := clampf(dist / Tuning.PASS_SPEED, Tuning.PASS_TIME_MIN, Tuning.PASS_TIME_MAX)
		var to := catcher.position + Vector2(catcher.velocity.x * t * Tuning.PASS_LEAD, 0.0)
		if not catcher.grounded:  # where a jumping catcher will be: their arc, not a straight line
			to.y += minf(catcher.velocity.y * t + 0.5 * Tuning.GRAVITY * t * t, Tuning.PASS_DROP_MAX)
		var v := Vector2((to.x - from.x) / t, (to.y - from.y) / t - 0.5 * Tuning.GRAVITY * t)
		return v.limit_length(Tuning.PASS_MAX_SPEED)
	var aim := Aim2D.target(p, r.position, r)  # (locked on: at the nearest enemy ahead, or a player with PvP on)
	if not aim.is_empty():
		return Aim2D.lob(r.position, aim, Tuning.GRAVITY).limit_length(Tuning.PASS_MAX_SPEED)
	if p.input.move_y < -0.5:
		return Vector2(Tuning.THROW_UP.x * p.facing, Tuning.THROW_UP.y) * PetGrowth.more(p.skills, "throw")
	return Vector2(Tuning.THROW.x * p.facing, Tuning.THROW.y) * PetGrowth.more(p.skills, "throw")


## The nearest free friend holding GRAB in front of you, within passing range.
static func pass_target(p: Player, r: Player, players: Array[Player]) -> Player:
	var best: Player = null
	var best_d := Tuning.PASS_RANGE
	for c in players:
		if c == p or c == r or c.dead or c.finished or c.carrier != null or c.carried != null or c.mount != "" \
				or c.is_warping() or not c.input.is_held(InputFrame.GRAB) or same_stack(p, c):
			continue
		var d := c.position - p.position
		if d.x * p.facing <= 8.0 or absf(d.y) > Tuning.PASS_RANGE * 0.6:
			continue
		if d.length() < best_d:
			best = c
			best_d = d.length()
	return best


## Hands up: a free player holding GRAB catches a thrown friend flying close by,
## on the ground or in mid-air, ready to throw them on (the ball game).
static func catches(players: Array[Player]) -> void:
	for c in players:
		if c.dead or c.finished or c.carrier != null or c.carried != null or c.mount != "" or c.grab_cd > 0.0 \
				or c.is_warping() or c.pound != Player.Pound.NONE or not c.input.is_held(InputFrame.GRAB):
			continue
		for r in players:
			if r == c or not r.thrown or r.dead or r.carrier != null or r.carried != null or same_stack(c, r) or not Session.may_stack(c.slot, r.slot):
				continue
			if c.position.distance_to(r.position) <= Tuning.CATCH_RANGE:
				attach(r, c, Tuning.SNAP_TIME)
				r.pickup_cd = Tuning.PICKUP_COOLDOWN
				c.grab_cd = Tuning.CATCH_COOLDOWN
				Rumble.buzz(c.pad, Rumble.CATCH)
				Rumble.buzz(r.pad, Rumble.CATCH)
				Achievements.add("catches")
				if c.world != null and c.twin_of == null and r.twin_of == null:
					Goals.kind("catch", c.slot, r.slot, c.world.tick_count)
				if c.is_a_bot() and not r.is_a_bot():
					Achievements.add("bot_catches")
				Sfx.play(&"grab", c.position, 1.2)
				break


## The whole tower's launch (the lowest of it; each one higher gets TOWER_THROW_STEP more): at whoever it's locked on to, else ahead.
static func tower_velocity(p: Player) -> Vector2:
	var aim := Aim2D.target(p, p.carried.position, p.carried)
	if not aim.is_empty():
		return Aim2D.lob(p.carried.position, aim, Tuning.GRAVITY).limit_length(Tuning.PASS_MAX_SPEED)
	return Vector2(Tuning.TOWER_THROW.x * p.facing, Tuning.TOWER_THROW.y)


static func tower_throw(p: Player) -> void:
	var tower := tower_above(p)
	var first := tower_velocity(p)
	for i in tower.size():
		var v := first + Vector2(0.0, i * Tuning.TOWER_THROW_STEP)
		detach(tower[i], v)
		tower[i].thrown = true
	p.grab_cd = Tuning.TOWER_THROW_COOLDOWN
	Sfx.play(&"throw", p.position, 0.75)


static func dismount(r: Player) -> void:
	var dir := signf(r.input.move_x)
	if dir == 0.0:
		dir = -signf(r.carrier.velocity.x)
	if dir == 0.0:
		dir = -float(r.facing)
	detach(r, Vector2(Tuning.DISMOUNT.x * dir, Tuning.DISMOUNT.y))
	r.spin_t = 0.5
	Sfx.play(&"dismount", r.position)


# ============================================================================
# Player vs player contact (players never physically collide with each other)
# ============================================================================

static func resolve_contacts(players: Array[Player]) -> void:
	_head_landings(players)
	_push_apart(players)


## Asked first when someone lands on a head: (a, b, pounding) -> true if it was a
## PvP attack instead (World sets it: Pvp.head_landing).
static var pvp_hook := Callable()


static func _head_landings(players: Array[Player]) -> void:
	var half_w := Tuning.BODY_W - 4.0
	for a in players:
		if a.carrier != null or a.fall_speed <= 0.0 or a.finished or a.dead:
			continue
		var prev_feet := a.prev_pos.y + Tuning.FEET_Y
		var feet := a.position.y + Tuning.FEET_Y
		for b in players:
			if b == a or b.dead or b.is_warping() or absf(a.position.x - b.position.x) >= half_w or same_stack(a, b):
				continue
			var head := b.top_y()
			if prev_feet <= head + 6.0 and feet >= head - 2.0:
				if pvp_hook.is_valid() and pvp_hook.call(a, b, a.pound == Player.Pound.DROP):
					break
				if a.pound == Player.Pound.DROP:
					_pound_head(a, b, head)
				else:
					_land_on_head(a, b, head)
				break


## Called as (bouncer, bounced_on) when someone trampolines off a head (minigames).
static var bounce_hook := Callable()


static func _land_on_head(a: Player, b: Player, head: float) -> void:
	if a.input.is_held(InputFrame.JUMP) or a.mount != "" or not Session.may_stack(a.slot, b.slot):  # (you can stand on a mount's rider, not ride onto a head)
		if bounce_hook.is_valid():
			bounce_hook.call(a, b)
		# Holding jump: bounce straight off like a trampoline.
		a.position.y = head - Tuning.FEET_Y
		a.velocity = Vector2(b.velocity.x + a.input.move_x * Tuning.WALK_SPEED * 0.5, Tuning.HEAD_BOUNCE)
		a.jumps_used = 1
		a.jump_t = 0.0
		a.thrown = false
		a.air_jumped = false
		a.break_chain()
		Sfx.play(&"bounce", a.position)
		return
	attach(a, top_of(b), Tuning.SNAP_TIME)
	a.head_grace = Tuning.HEAD_LAND_GRACE
	Sfx.play(&"ride", a.position)


## Ground pounding onto a friend: they get squashed flat for a moment, you bounce off.
static func _pound_head(a: Player, b: Player, head: float) -> void:
	a.pound = Player.Pound.NONE
	a.position.y = head - Tuning.FEET_Y
	a.velocity = Vector2(0.0, Tuning.POUND_HEAD_BOUNCE)
	a.jumps_used = 1
	a.jump_t = -1.0
	if b.carried == null and b.carrier == null:
		b.dizzy_t = Tuning.DIZZY_TIME
	Sfx.play(&"stomp", b.position)
	Sfx.play(&"bounce", a.position, 0.8)


static func _push_apart(players: Array[Player]) -> void:
	var n := players.size()
	for i in n:
		var a := players[i]
		if a.carrier != null or a.dead or a.is_warping():
			continue
		for j in range(i + 1, n):
			var b := players[j]
			if b.carrier != null or b.dead or b.is_warping():
				continue
			var dx := b.position.x - a.position.x
			var overlap := Tuning.BODY_W - absf(dx)
			if overlap <= 0.0 or absf(a.position.y - b.position.y) >= Tuning.BODY_H - 6.0:
				continue
			var dir := signf(dx) if dx != 0.0 else 1.0
			a.move_and_collide(Vector2(-dir * overlap * 0.5, 0.0))
			b.move_and_collide(Vector2(dir * overlap * 0.5, 0.0))
			if (b.velocity.x - a.velocity.x) * dir < 0.0:
				var avg := (a.velocity.x + b.velocity.x) * 0.5
				a.velocity.x = lerpf(a.velocity.x, avg, Tuning.PUSH_SHARE)
				b.velocity.x = lerpf(b.velocity.x, avg, Tuning.PUSH_SHARE)
