class_name BotBusy extends RefCounted

## A bot picked up in the middle of something (a boss, an enemy, a friend in a bubble) sees it through: it stays on your
## head and has the whole stack for a moment, as you have a stack of bots from its top, then it's yours again. This is the
## bot's side of it: what it was busy with, what it presses till that's done, and never off a ledge or into a hazard. It
## says it's busy in its own presses (InputFrame.BOT_DRIVE); StackSync.finish gives it the stack, on every machine alike.
## Only where the bots think (online, the host).

const NOTHING := Vector3.INF
const TIME := 100          # ticks it takes at most
const FRESH := 30          # what it was after this many ticks ago or less, it's still busy with
const REACH := 420.0       # px: further off than this it lets it be (as it's picked up)...
const REACH_MAP := 8.0     # ...in map units
const PRESSES := InputFrame.JUMP | InputFrame.RUN | InputFrame.SPIN | InputFrame.POUND
## What a bot's moves are worked out from: lent to whoever's feet are on the ground, so they're worked out from there.
const LENT: Array[StringName] = [&"bot_mind", &"bot_skill", &"bot_traits", &"bot_plan", &"bot_order", &"bot_stuck", &"bot_jump", &"bot_hop"]


## `p`'s press this tick in a level, or NOTHING: it isn't busy (any more).
static func level(p: Player, w: World) -> Vector3:
	if p.busy_t <= 0:
		return NOTHING
	var m := BotRun.mind(p)
	var b := p.carrier
	m.lifted = true  # (picked up: it stays)
	if w.tick_count - m.job_at > 4:
		m.job = _job(p, w)
		m.job_from = w.tick_count
		m.job_was = _marks(m.job)
	m.job_at = w.tick_count
	if b.carrier != null or b.finished or w.tick_count - m.job_from > TIME or not _live(m.job) or _marks(m.job) != m.job_was \
			or (m.job.position as Vector2).distance_to(b.position) > REACH * (3.0 if m.job.get("type") != null and str(m.job.type).begins_with("boss_") else 1.5):
		m.job = null
		return NOTHING
	var kept := _lend(p, b)
	var out := _careful(b, w, _press(b, w, m.job))
	_give_back(p, b, kept)
	return Vector3(out.x, 0.0, int(out.z) & PRESSES | InputFrame.BOT_DRIVE)


## What it was in the middle of, or null.
static func _job(p: Player, w: World) -> Variant:
	if w.minigame != null:
		return null
	var boss := BotBrain._arena_boss(p, w)
	if boss != null:
		return boss
	var m := BotRun.mind(p)
	if w.tick_count - m.after_at <= FRESH and _live(m.after) and m.after is Enemy and p.position.distance_to((m.after as Enemy).position) < REACH:
		return m.after
	if not m.plan.is_empty() and _live(m.prey) and p.position.distance_to((m.prey as Enemy).position) < REACH:
		return m.prey
	if p.spin_t > 0.0:
		var by := BotBrain._enemy_near(p.position, w, World.SPIN_REACH * 2.0, p)
		if by != null:
			return by
	if Pvp.on(w):
		var foe := BotBrain._foe_for(p, w)
		if foe != null and not Stacking.same_stack(p, foe) and p.position.distance_to(foe.position) < REACH:
			return foe
	var mate := BotBrain._mate_in_bubble(p, w)
	return mate if mate != null and p.position.distance_to(mate.position) < REACH else null


## Still there to see to.
static func _live(job: Variant) -> bool:
	if not is_instance_valid(job):
		return false
	if job is Player:
		return not (job as Player).out and ((job as Player).bubble or not (job as Player).dead)
	return job is Entity and (job as Entity).alive and job.get("dying") != true


## What changes when it's done: a hit on it, a friend out of their bubble.
static func _marks(job: Variant) -> Array:
	if not is_instance_valid(job):
		return []
	if job is Player:
		return [(job as Player).bubble, (job as Player).last_hit_t > 0.0]
	return [job.get("hp"), job.get("chips")]


static func _press(b: Player, w: World, job: Variant) -> Vector3:
	if job is Player:
		var q := job as Player
		if q.bubble:
			return BotBrain._pop_mate(b, w, q)
		return _close_in(b, q.position, true)
	if str((job as Entity).type).begins_with("boss_"):
		return BotBrain._fight_boss(b, w, job as Entity)
	var en := job as Enemy
	var box := en.hit_rect()
	if en.stompable:  # (down on its head, with the whole stack)
		var out := BotBrain._strike(b, w, {at = Vector2(box.get_center().x, box.position.y), pound = false})
		if not b.grounded and b.velocity.y > 150.0 and b.position.y < box.position.y and absf(box.get_center().x - b.position.x) < 60.0:
			b.bot_jump = 0  # (coming down on it: no air jump off it at the last moment)
			out.z = int(out.z) & ~InputFrame.JUMP
		return out
	return _close_in(b, en.position, en.spin_kills)


## Up to it, and a spin; a step back while that cools.
static func _close_in(b: Player, at: Vector2, spins: bool) -> Vector3:
	var dx := at.x - b.position.x
	if not spins:
		return Vector3.ZERO
	if absf(dx) < World.SPIN_REACH and absf(at.y - b.position.y) < 90.0:
		return Vector3(signf(dx), 0.0, InputFrame.SPIN if not b.input.is_held(InputFrame.SPIN) else 0) if b.spin_cd <= 0.0 \
			else Vector3(-signf(dx), 0.0, 0)
	return Vector3(signf(dx), 0.0, InputFrame.RUN)


## It isn't alone on this: only where there's floor as high as what they stood on, and nothing that hurts.
static func _careful(b: Player, w: World, out: Vector3) -> Vector3:
	if out == BotBrain.NO_PLAN:
		return Vector3.ZERO
	var way := signf(out.x)
	var feet := b.position.y + Tuning.FEET_Y
	var slide := b.velocity.x * 0.22  # (as far as it takes to stop)
	if b.grounded:
		if way == 0.0:
			return out
		var ahead: Array = [30.0, 64.0] if int(out.z) & InputFrame.JUMP == 0 else [30.0, 64.0, 120.0, 180.0, 240.0, 300.0]
		for d: float in ahead:
			if not _sound(w, b.position.x + way * d + (slide if slide * way > 0.0 else 0.0), feet):
				out.x = 0.0
				out.z = int(out.z) & ~InputFrame.RUN  # (a jump where it is, at most)
				break
		return out
	var from := b.last_ground.y + Tuning.FEET_Y if b.last_ground != Vector2.ZERO else feet
	var vx := signf(b.velocity.x)
	if vx != 0.0 and not _sound(w, b.position.x + b.velocity.x * 0.3 + vx * 24.0, maxf(from, feet)):
		out.x = -vx
		if not _sound(w, b.position.x, maxf(from, feet)):
			out.x = signf(b.last_ground.x - b.position.x)  # (over nothing: back where they came from)
		out.z = int(out.z) & ~InputFrame.POUND
	return out


## Somewhere to stand at `x`, no lower than a step down from `feet`, and nothing there that hurts.
static func _sound(w: World, x: float, feet: float) -> bool:
	var y := w.level.surface_y(x, feet)
	if not is_finite(y) or y > feet + 48.0:
		return false
	var body := Rect2(x - 14.0, y - 44.0, 28.0, 50.0)
	if w.level.touches(body, "^") or w.level.touches(body, "~"):
		return false
	for r: Rect2 in BotBrain._lv_hazards:
		if r.intersects(body):
			return false
	return true


# --- On an island, and in 3D levels ------------------------------------------------------------------------

static func island(p: MapPlayer, map: Node) -> Vector3:
	if p.busy_t <= 0:
		return NOTHING
	var m := BotWalk.mind(p)
	var b := p.carrier
	var tick := int(map.tick)
	if tick - m.job_at > 4:
		m.job = _job_map(p, map)
		m.job_from = tick
		m.job_was = _marks_map(m.job)
	m.job_at = tick
	if b.carrier != null or tick - m.job_from > TIME or not _live_map(m.job) or _marks_map(m.job) != m.job_was \
			or _spot(m.job).distance_to(b.global_position) > REACH_MAP * 2.0:
		m.job = null
		return NOTHING
	var kept := _lend(p, b)
	var out := _careful_map(b, map, _press_map(b, map, m.job))
	_give_back(p, b, kept)
	return Vector3(out.x, out.y, int(out.z) & PRESSES | InputFrame.BOT_DRIVE)


static func _job_map(p: MapPlayer, map: Node) -> Variant:
	if map.get("game") != null:
		return null
	var at := p.global_position
	var fight: MapEnemies.Foe = map.arenas.fighting() if map.get("arenas") != null else null
	if fight != null and fight.arena.has_point(Vector2(at.x, at.z)):
		return fight
	var m := BotWalk.mind(p)
	if int(map.tick) - m.after_at <= FRESH and m.after is MapEnemies.Foe and _live_map(m.after) and _spot(m.after).distance_to(at) < REACH_MAP:
		return m.after
	if p.spin_t > 0.0 and map.enemies != null:
		var by: MapEnemies.Foe = map.enemies.nearest(at, 2.5)
		if by != null and _live_map(by):
			return by
	for q: MapPlayer in map.players:
		if q.bubble and not q.out and not q.dark and q.global_position.distance_to(at) < REACH_MAP \
				and p.bot_traits & BotBrain.RIVAL == 0 and (not Session.teams_on() or bool(map._pound_allies(p, q))):
			return q
	return null


static func _live_map(job: Variant) -> bool:
	if not is_instance_valid(job):
		return false
	if job is MapPlayer:
		return (job as MapPlayer).bubble and not (job as MapPlayer).out
	var f := job as MapEnemies.Foe
	return f.alive and f.state != MapEnemies.State.DYING and f.state != MapEnemies.State.HIDDEN and not f.bubbled


static func _marks_map(job: Variant) -> Array:
	return [(job as MapEnemies.Foe).hp, (job as MapEnemies.Foe).chips] if job is MapEnemies.Foe else []


static func _spot(job: Variant) -> Vector3:
	return (job as MapPlayer).global_position if job is MapPlayer else (job as MapEnemies.Foe).at


static func _press_map(b: MapPlayer, map: Node, job: Variant) -> Vector3:
	var to := _spot(job) - b.global_position
	var flat := Vector2(to.x, to.z)
	var way := flat.normalized() if flat.length() > 0.2 else Vector2.ZERO
	if job is MapPlayer:
		var up := to.y > 0.8 and flat.length() < 1.6 and not b.input.is_held(InputFrame.JUMP)
		return Vector3(way.x, way.y, InputFrame.JUMP if up and b.grounded() else InputFrame.RUN)
	var f := job as MapEnemies.Foe
	if f.type.begins_with("boss_"):
		return MapBossBot.think(b, map, f)
	if f.spin_kills and flat.length() < 1.5 + f.half_w * 0.5:
		if b.spin_cd <= 0.0:
			return Vector3(way.x, way.y, 0 if b.input.is_held(InputFrame.SPIN) else InputFrame.SPIN)
		return Vector3(-way.x, -way.y, 0)
	if f.stompable and not f.spin_kills:
		return MapBossBot._strike(b, f, f.at.y + f.tall, false, InputFrame.RUN)
	return Vector3(way.x, way.y, InputFrame.RUN)


static func _careful_map(b: MapPlayer, map: Node, out: Vector3) -> Vector3:
	var way := Vector2(out.x, out.y)
	var feet := BotWalk.feet(b)
	var go := Vector2(b.velocity.x, b.velocity.z)
	if b.grounded():
		if way.length() < 0.1:
			return out
		var dir := way.normalized()
		var ahead: Array = [0.7, 1.4] if int(out.z) & InputFrame.JUMP == 0 else [0.7, 1.4, 2.4, 3.4, 4.4]
		for d: float in ahead:
			var on := dir * (d + maxf(go.dot(dir), 0.0) * 0.12)
			if not _sound_map(map, feet + Vector3(on.x, 0.0, on.y), feet.y):
				return Vector3(0.0, 0.0, int(out.z) & ~InputFrame.RUN)
		return out
	if go.length() > 0.5:
		var soon := go * 0.3
		if not _sound_map(map, feet + Vector3(soon.x, 0.0, soon.y), minf(feet.y, b.last_safe.y)):
			var back := -go.normalized()
			return Vector3(back.x, back.y, int(out.z) & ~InputFrame.POUND)
	return out


## Dry, solid ground there, no lower than a step down from `y`, and no trap that's up.
static func _sound_map(map: Node, at: Vector3, y: float) -> bool:
	var md: MapData = map.map
	var c := md.cell_of(at)
	if not md.has_land(c.x, c.y) or md.ground_at(c.x, c.y) in [MapData.MOLTEN, MapData.POOL]:
		return false
	var top := md.surface_y(at)
	if top < y - 1.2:
		return false
	if MapPlayer.water_hook.is_valid() and float(MapPlayer.water_hook.call(at)) > top + 0.5:
		return false
	if map.things != null:
		for th: Dictionary in map.things.spike_traps:
			var half := clampi(int((th.entity as Dictionary).get("w", 1)), 1, 16) * MapData.CELL * 0.5 + 0.3
			if bool(th.on) and absf(at.x - (th.at as Vector3).x) < half and absf(at.z - (th.at as Vector3).z) < MapData.CELL * 0.5 + 0.3:
				return false
	return true


# --- Thinking from the ground up ----------------------------------------------------------------------------

static func _lend(p: Node, b: Node) -> Array:
	var kept: Array = []
	for k in LENT:
		kept.append(b.get(k))
		b.set(k, p.get(k))
	return kept


static func _give_back(p: Node, b: Node, kept: Array) -> void:
	for i in LENT.size():
		p.set(LENT[i], b.get(LENT[i]))
		b.set(LENT[i], kept[i])
