class_name MapBossBot extends RefCounted

## A bot's boss fight in 3D (a shut MapArenas arena: the islands' and the 3D levels'), as BotTactics' boss
## book is in a level: each boss's rule (MapBosses.touch) says when to go for it and how, and the rest of the
## time it waits a way off, out of the boss's reach, hopping any shockwave that rolls by.
##   strike ... over to it, jump, the air jump at the top if it's still short, steer on, a pound if that's
##              what hurts it (the Captain's hat, the Skeleton King's pile, the Sky Dragon's back)
##   ride ..... the Sky Dragon: onto its back when it skims low, then a pound (together, with whoever's up there)
## A low-skill bot only has a go now and then. Two go for it at a time, and the rest keep clear of it, spread out round it.

const JUMP_HOLD := 14        # ticks a bot holds Jump (all the way up)
const LAUNCH := 2.4          # map units off: jump from here
const KEEP := 6.0            # waiting this far off
const WAVE_NEAR := 1.1       # a shockwave's ring this close: hop



## The bot's input for this tick (as BotBrain.think_map's), fighting `f`.
static func think(p: MapPlayer, map: Node, f: MapEnemies.Foe) -> Vector3:
	if p.bubble:
		return Vector3.ZERO  # (left alone, a bubble drifts to the nearest friend to be popped: MapBubbles)
	if p.grounded() and not MapBosses.on_back(f, p):
		p.bot_ride = false
	var plan := _plan(p, map, f)
	var me := p.global_position
	var mind := BotWalk.mind(p)
	var tick := int(map.tick)
	if mind.foe_phase != f.phase:  # (an opening's there to be seen: a good player's quicker to)
		mind.foe_phase = f.phase
		mind.foe_since = tick
	if str(plan.mode) == "strike" and p.grounded():
		var off := _flat(f.at - me)
		if tick - mind.foe_since < (9 - p.bot_skill) * 3 or BotPal.taken(p, BotBrain._map_bots, f, tick, off, 3 if bool(plan.pound) else 2):
			plan.mode = "wait"  # (two at a time: the rest keep clear, ready for the next)
		else:
			BotPal.takes(mind, f, tick, off)
	var buttons := InputFrame.RUN
	if p.grounded() and _wave_near(p, map):
		buttons |= InputFrame.JUMP
	var mv := Vector2.ZERO
	match str(plan.mode):
		"strike":
			return _strike(p, f, float(plan.top), bool(plan.pound), buttons)
		"ride":
			if p.bot_ride and not p.grounded():  # (hopped off its back to pound it: down onto it)
				return _pound_down(p, f)
			if MapBosses.on_back(f, p):
				# up there: a pound - together with whoever else is up (it takes two at once, or one alone)
				var free := 0
				for q: MapPlayer in map.players:
					if not q.bubble and not q.out:
						free += 1
				var others := MapBosses._riders(map.enemies, f).size()
				if others >= mini(2, free) or f.state_t <= 0.0 and tick % 150 == p.slot * 7:
					p.bot_ride = true
					p.bot_jump = 6
					return Vector3(0.0, 0.0, InputFrame.JUMP)
				return Vector3.ZERO  # (riding: waiting for a friend to join)
			return _hop_on(p, f, float(plan.top), buttons)
	# a friend knocked into a bubble: over to pop it (nobody's got to wait for a pop in a fight)
	var popped: Variant = _bubble_near(p, map)
	if popped != null:
		mv = _toward((popped as Vector3) - me)
		if (popped as Vector3).y - me.y > 0.8 and p.grounded() and _flat((popped as Vector3) - me) < 1.6:
			buttons |= InputFrame.JUMP
		return Vector3(mv.x, mv.y, buttons)
	# wait: a way off from it, inside the arena, out of its path
	var away := Vector2(me.x - f.at.x, me.z - f.at.z)
	if away.length() < 0.1:
		away = Vector2(1, 0) if p.slot % 2 == 0 else Vector2(-1, 0)
	var keep := float(plan.keep)
	var want := Vector2(f.at.x, f.at.z) + away.normalized() * keep
	if plan.get("lane", false):  # (the Sky Dragon: beside the line it flies along, not on it - ready to hop on)
		var axis := Vector2(f.axis.x, f.axis.z).normalized()
		var side := Vector2(-axis.y, axis.x)
		var rel := Vector2(me.x - f.home.x, me.z - f.home.z)
		var sd := 1.0 if p.slot % 2 == 0 else -1.0  # (friends on either side of it: not in each other's way up)
		var along := clampf(rel.dot(axis), -4.0, 4.0)
		want = Vector2(f.home.x, f.home.z) + axis * along + side * sd * (f.half_w + 1.0)
	var room: Rect2 = f.arena.grow(-1.2) if f.arena.size.x > 3.0 else Rect2(want - Vector2.ONE, Vector2.ONE * 2.0)
	if not room.has_point(want):  # (backed into a wall: round the other side)
		want = Vector2(f.at.x, f.at.z) - away.normalized() * keep
	for q: MapPlayer in map.players:  # (spread out round it, not all in one spot)
		if q != p and not q.bubble and not q.out:
			var apart := want - Vector2(q.global_position.x, q.global_position.z)
			if apart.length() < 1.9:
				want += (apart.normalized() if apart.length() > 0.05 else Vector2.RIGHT.rotated(p.slot * 2.4)) * (1.9 - apart.length())
	want = Vector2(clampf(want.x, room.position.x, room.end.x), clampf(want.y, room.position.y, room.end.y))
	var go := want - Vector2(me.x, me.z)
	if go.length() > 0.8:
		mv = go.normalized()
	return Vector3(mv.x, mv.y, buttons)


## What to do about it right now: {mode: strike / ride / wait, top: where to land (y), pound, keep}.
static func _plan(p: MapPlayer, map: Node, f: MapEnemies.Foe) -> Dictionary:
	var out := {mode = "wait", top = f.at.y + f.tall, pound = false, keep = KEEP, at = f.at}
	var ready := f.hurt_t <= 0.0
	var go := "strike"
	match f.type:
		"boss_blob":
			out.keep = 4.5
			if f.phase == MapBosses.Blob.AIR and f.vy > 0.0:
				go = "wait"  # (on its way up: out from under where it lands)
		"boss_chicken":
			go = "strike" if f.phase == MapBosses.Chicken.DAZED or f.phase == MapBosses.Chicken.WINDED else "wait"
			out.keep = 7.0 if f.phase == MapBosses.Chicken.PECK else KEEP
		"boss_bull":
			go = "strike" if f.phase == MapBosses.Bull.DAZED else "wait"
			out.keep = 7.5
		"boss_golem":
			go = "strike" if f.phase == MapBosses.Golem.DAZED else "wait"
			out.keep = 7.0
		"boss_phantom":
			go = "strike" if f.phase == MapBosses.Phantom.DAZED else "wait"
			out.keep = 5.0
		"boss_captain":
			if f.phase == MapBosses.Captain.LEAP:
				go = "wait"
			out.pound = f.hat_on
		"boss_pharaoh":
			go = "wait" if f.phase == MapBosses.Pharaoh.VANISH else "strike"  # (a double jump just reaches him)
		"boss_skeleton":
			out.pound = f.phase == MapBosses.Skeleton.PILE or f.phase == MapBosses.Skeleton.RISE
		"boss_ufo":
			go = "strike" if f.phase == MapBosses.Ufo.DESCEND or f.phase == MapBosses.Ufo.BEAM else "wait"
			out.keep = 5.0
		"boss_dragon":  # beside its line; it skims low past: up onto its back (a little ahead of it), then pound
			out.top = MapBosses.back_top(f)
			out.lane = true
			var heading := signf(f.dir.dot(f.axis)) if absf(f.dir.dot(f.axis)) > 0.01 else 1.0
			var ahead := (p.global_position - f.at).dot(f.axis) * heading  # (+: it's coming this way)
			var passing := f.phase == MapBosses.Dragon.LOW_PASS and ahead > -1.0 and ahead < 4.5
			out.at = f.at + f.axis * heading * 1.2
			go = "ride" if MapBosses.on_back(f, p) or passing or (p.bot_ride and not p.grounded()) else "wait"
	if f.phase == 0 or not ready:
		go = "wait" if go != "ride" else go
	if go == "strike" and _sloppy(p, int(map.tick)):
		go = "wait"
	out.mode = go
	return out


## Over to it, up (holding Jump), the air jump at the top if still short, steering on - and a pound once over it.
static func _strike(p: MapPlayer, f: MapEnemies.Foe, top: float, pound: bool, buttons: int, at: Vector3 = Vector3.INF) -> Vector3:
	var me := p.global_position
	var to := (f.at if at == Vector3.INF else at) - me
	var flat := Vector2(to.x, to.z)
	var feet := me.y - MapPlayer.FEET
	var body := maxf(f.reach, f.half_w) + 0.5   # (its body, and a little room: never jumped up into)
	if f.type == "boss_dragon":
		body = f.half_w + 0.3  # (come at from the side: its width, not its length)
	var high := clampf(top - feet - 1.5, 0.0, 4.0)  # (a high one: from further off, up beside it, then over)
	if p.grounded():
		p.bot_jump = 0
		if flat.length() < maxf(LAUNCH, body + 0.6) + high * 0.5 and not p.input.is_held(InputFrame.JUMP):
			p.bot_jump = JUMP_HOLD
			buttons |= InputFrame.JUMP
		var mv := flat.normalized() if flat.length() > 0.2 else Vector2.ZERO
		return Vector3(mv.x, mv.y, buttons)
	if p.bot_jump > 0:
		p.bot_jump -= 1
		buttons |= InputFrame.JUMP
	elif p.velocity.y < 0.5 and feet < top + 0.3 and p.jumps_used < p.max_jumps() and flat.length() < 4.0 \
			and not p.input.is_held(InputFrame.JUMP):
		p.bot_jump = JUMP_HOLD  # (still short at the top: the air jump)
		buttons |= InputFrame.JUMP
	if pound and p.pound == MapPlayer.Pound.NONE and feet > top + 0.2 and flat.length() < 0.9 \
			and not p.input.is_held(InputFrame.POUND):
		buttons |= InputFrame.POUND
	var steer := flat.normalized() if flat.length() > 0.25 else Vector2.ZERO
	if feet < top - 0.2 and flat.length() < body:
		steer = -flat.normalized()  # (still below it: not into its side - out a touch till it's above)
	elif feet < top - 0.2 and flat.length() < body + 0.4:
		steer = Vector2.ZERO  # (beside it, still rising: up first)
	return Vector3(steer.x, steer.y, buttons)


## The nearest friend floating in a bubble (MapBubbles: a touch pops it) for this bot to see to, or null. The nearest bot
## goes - two of them for a person - and the rest mind the boss.
static func _bubble_near(p: MapPlayer, map: Node) -> Variant:
	var best: Variant = null
	var best_d := INF
	for q: MapPlayer in map.players:
		if q == p or not q.bubble or q.out or q.dark:
			continue
		var d := _flat(q.global_position - p.global_position)
		if d >= best_d:
			continue
		var nearer := 0
		for b: MapPlayer in BotBrain._map_bots:
			if b != p and not b.bubble and not b.out and b.carrier == null and _flat(q.global_position - b.global_position) < d:
				nearer += 1
		if nearer < (1 if BotBrain._map_line.has(q.slot) else 2):
			best_d = d
			best = q.global_position
	return best


## Off its back (a little hop) and down onto it again with a pound: held up a moment, then the pound.
static func _pound_down(p: MapPlayer, f: MapEnemies.Foe) -> Vector3:
	var to := f.at - p.global_position
	var mv := Vector2(to.x, to.z)
	mv = mv.normalized() * minf(mv.length(), 1.0) if mv.length() > 0.2 else Vector2.ZERO  # (keeping over its back)
	if p.bot_jump > 0:
		p.bot_jump -= 1
		return Vector3(mv.x, mv.y, InputFrame.JUMP)
	if p.pound == MapPlayer.Pound.NONE and p.velocity.y < 1.0 and not p.input.is_held(InputFrame.POUND):
		return Vector3(mv.x, mv.y, InputFrame.POUND)
	return Vector3(mv.x, mv.y, 0)


## Onto the Sky Dragon's back as it skims past: beside its line, straight up as it comes alongside (a double
## jump: its back is high), and in over its back only once above it - never into its side or its face.
static func _hop_on(p: MapPlayer, f: MapEnemies.Foe, top: float, buttons: int) -> Vector3:
	var me := p.global_position
	var axis := Vector3(f.axis.x, 0.0, f.axis.z).normalized()
	var side := Vector3(-axis.z, 0.0, axis.x)
	var heading := signf(f.dir.dot(f.axis)) if absf(f.dir.dot(f.axis)) > 0.01 else 1.0
	var rel := me - f.at
	var ahead := rel.dot(axis) * heading  # (+: it's still coming)
	var lat := rel.dot(side)
	var feet := me.y - MapPlayer.FEET
	if p.grounded():
		p.bot_jump = 0
		if ahead < 3.2 and ahead > 0.6 and absf(lat) < f.half_w + 2.0 and not p.input.is_held(InputFrame.JUMP):
			p.bot_jump = JUMP_HOLD
			return Vector3(0.0, 0.0, buttons | InputFrame.JUMP)
		return Vector3(0.0, 0.0, buttons)  # (beside its line: waiting for it)
	if p.bot_jump > 0:
		p.bot_jump -= 1
		buttons |= InputFrame.JUMP
	elif p.velocity.y < 0.5 and feet < top + 0.3 and p.jumps_used < p.max_jumps() and not p.input.is_held(InputFrame.JUMP):
		p.bot_jump = JUMP_HOLD  # (the air jump: up over its back)
		buttons |= InputFrame.JUMP
	var steer := Vector3.ZERO
	if feet > top - 0.2:  # above it: in over the middle of its back, where its back will be (it's flying on)
		var speed := (260.0 + MapBosses.rage(f) * 40.0) * MapBosses.S * 0.75
		var lead := f.at + axis * heading * speed * 0.3 - me
		var flat := Vector2(lead.x, lead.z)
		steer = Vector3(flat.x, 0.0, flat.y).normalized() if flat.length() > 0.15 else Vector3.ZERO
	elif absf(lat) < f.half_w + 0.4:
		steer = side * signf(lat)  # (still below its back and by its side: out a touch)
	var mv := Vector2(steer.x, steer.z)
	return Vector3(mv.x, mv.y, buttons)


## A shockwave ring (MapEnemies.shockwave) about to pass under it.
static func _wave_near(p: MapPlayer, map: Node) -> bool:
	for w: Dictionary in map.enemies.waves:
		var d := _flat(p.global_position - (w.at as Vector3))
		if absf(d - float(w.r)) < WAVE_NEAR and d < float(w.reach):
			return true
	return false


## A poor player only has a go now and then (as in a level: BotBrain._sloppy), the rest of the time hanging back.
static func _sloppy(p: MapPlayer, tick: int) -> bool:
	if p.bot_traits & BotBrain.TIMID != 0:  # (has a go now and then)
		return hash([p.slot, tick / 150]) % 3 != 0
	if p.bot_skill >= 4 or p.bot_traits & (BotBrain.CAUTIOUS | BotBrain.FEARLESS) != 0:
		return false
	return hash([p.slot, tick / 150]) % 3 != 0


static func _floor(f: MapEnemies.Foe) -> float:
	return f.home.y


static func _toward(v: Vector3) -> Vector2:
	var flat := Vector2(v.x, v.z)
	return flat.normalized() if flat.length() > 0.05 else Vector2.ZERO


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()
