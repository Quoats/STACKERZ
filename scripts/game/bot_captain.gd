class_name BotCaptain

## Nobody real playing (they've all dropped out): the bots play on by themselves. One of them is the captain - the others go
## with it just as they'd go with a person (BotBrain's _lv_there, _map_there) - and it picks what to do: on an island the next
## level, a look round first; in a level the finish; in a 2D hub a door. One that gets nowhere lets another have a go. The
## moment someone's back in, they're who everybody goes with again.
## As all of a bot's thinking: on the machine that thinks for them alone, from the game's own ticks.

const LOOK_ROUND := 540     # ticks they potter about an island before they're off to a level...
const GATHER := 420         # ...and the longest it waits there for the others
const GIVE_UP := 2400       # getting no nearer for this long: someone else leads
const REST := 3600          # ...and it doesn't for this long
const NEAR := 6.0           # close enough to go in together (metres)

static var _at_map := -1          # the island they're on...
static var _since := 0            # ...since this tick
static var _node := {}            # where they're off to...
static var _there := -1           # ...got there at this tick
static var _skip := {}            # "level file" -> the tick it may be tried again (no way there)
static var _played := {}          # "level file" -> times they've gone into it


## Who leads, out of `bots` (in slot order): the first that's up and about, and hasn't just been getting nowhere. null: none.
static func choose(bots: Array, tick: int) -> Object:
	var tired: Object = null
	for b: Object in bots:
		if b.get("out") == true or b.get("bubble") == true or b.get("dead") == true or b.get("finished") == true:
			continue
		var m := b.get("bot_mind") as BotMind
		if m == null or tick >= m.tired_until or tick < m.tired_until - REST:  # (the ticks start again in the next level)
			return b
		if tired == null:
			tired = b
	return tired if tired != null or bots.is_empty() else bots[0]


## Called every time the captain thinks, `left` off where it's going: true when it's got no nearer for a good while.
static func stuck(m: BotMind, left: float, step: float, tick: int) -> bool:
	if m.cap_at > tick or left < m.cap_best - step or m.cap_at < 0:
		m.cap_best = left
		m.cap_at = tick
		return false
	if tick - m.cap_at < GIVE_UP:
		return false
	m.cap_at = -1
	m.tired_until = tick + REST
	return true


## Getting nowhere, for the ones that change as they play (level 10, BotLearn): what's the matter, as far as it can tell.
## Every one of them hears it: whoever's best placed to help changes.
static func tell(p, on: Node, bots: Array, trouble: bool, tick: int) -> void:
	var m := p.bot_mind as BotMind
	if m == null or tick % 30 != 0:
		return
	var nowhere := m.cap_at >= 0 and tick - m.cap_at > 300
	var why := "enemy" if trouble else ("switch" if p.bot_plan in ["plate", "lever"] else ("find" if (p.get("bot_hop") as Dictionary).has("none") else "climb")) \
			if p is Player else ("enemy" if trouble else "find")
	for b in bots:
		if nowhere:
			BotLearn.stuck(b, on, why)
		elif m.cap_at >= 0 and tick - m.cap_at < 30:
			BotLearn.helped(b, on)


# --- In a level ---------------------------------------------------------------------------------------------------

## Right by the pipe out, and it's up there: straight up onto it (there may be no room for a run). null: not that close.
static func up_pipe(p: Player, pipe: Entity) -> Variant:
	var mouth: Vector2 = pipe.call("mouth")
	var dx := mouth.x - p.position.x
	if absf(dx) > 200.0 or mouth.y > p.position.y + Tuning.FEET_Y - 30.0:
		return null
	var jump := InputFrame.JUMP if (not p.input.is_held(InputFrame.JUMP) if p.grounded or p.velocity.y > 40.0 else true) else 0
	return Vector3(signf(dx) if absf(dx) > 10.0 else 0.0, 0.0, jump)


## No way there that it knows of, and it's been a while: off in that direction all the same for a bit, as it comes (a raft,
## a swim), then another look.
static func blind(p: Player, w: World) -> bool:
	var m := BotRun.mind(p)
	var since := w.tick_count - m.cap_at
	return m.cap_at >= 0 and since > 500 and (since - 500) % 900 < 600


## A plate that takes more of them than there are others: the captain stands on it too, till it's down.
static func holds(p: Player, w: World, bots: Array) -> bool:
	var e := p.bot_target
	if e == null or not is_instance_valid(e) or not e.alive or bool(e.get("on")) or e.type != "plate":
		return false
	return int(e.call("need")) >= bots.size()


## A cracked slab in the way: up, and a pound right by it - the others pound with it (BotBrain's sync). null: there's none.
static func slab(p: Player, w: World) -> Variant:
	var m := BotRun.mind(p)
	if m.cap_at < 0 or w.tick_count - m.cap_at < 90 or p.carried != null or p.mount != "":
		return null
	for e: Entity in w.entities:
		if e.type != "quake_block" or bool(e.get("broken")) or absf(e.position.y - p.position.y - Tuning.FEET_Y) > 160.0:
			continue
		var off := e.position.x - p.position.x
		if absf(off) > 420.0:
			continue
		if not p.grounded:
			return Vector3(0.0, 0.0, InputFrame.POUND if p.velocity.y > -120.0 and p.pound == Player.Pound.NONE else InputFrame.JUMP)
		if absf(off) > Tuning.SLAB_REACH * 0.75:
			return Vector3(signf(off), 0.0, 0)
		return Vector3(0.0, 0.0, InputFrame.JUMP if (w.tick_count + p.slot) % 70 < 12 else 0)
	return null


## Getting nowhere for a few seconds, with someone about to help: hands up for a lift and a throw, now and then. null: no.
static func lift_up(p: Player, w: World, bots: Array) -> Variant:
	var m := BotRun.mind(p)
	var since := w.tick_count - m.cap_at
	if m.cap_at < 0 or since < 260 or not p.grounded or p.carried != null or p.mount != "":
		return null
	if (since - 260) % 420 > 200 or not bots.any(func(b: Player) -> bool: return b != p and not b.dead and not b.bubble and b.carrier == null \
			and b.carried == null and b.position.distance_to(p.position) < BotBrain.LIFT_REACH):
		return null
	var way := signf(w.goal_x - p.position.x) if is_finite(w.goal_x) and w.goal_x > 0.0 else 1.0
	if int(p.facing) != int(way):
		return Vector3(way * 0.35, 0.0, 0)
	return Vector3(0.0, -1.0 if (since / 420) % 2 == 0 else 0.0, InputFrame.GRAB)  # (up and over; and the next time, a long one)


## A 2D hub: to the door of the next level, and in. null: this isn't one (or nothing's open).
static func hub(p: Player, w: World) -> Variant:
	var best: Entity = null
	var least := INF
	for e: Entity in w.entities:
		if not e.type in ["level_door", "hub_pipe"] or not bool(e.call("is_open")):
			continue
		var to := str(e.call("target"))
		if to == "" or int(_skip.get(to, -1)) > w.tick_count:
			continue
		var d := absf(e.position.x - p.position.x) + (100000.0 if Session.progress().has(to) else 0.0) + 20000.0 * int(_played.get(to, 0))
		if d < least:
			least = d
			best = e
	if best == null:
		return null
	if p.grounded and (best.call("front_rect") as Rect2).has_point(p.position + Vector2(0, -8)) and absf(best.position.x - p.position.x) < 24.0:
		if (w.tick_count + p.slot) % 40 < 4:
			if (w.tick_count + p.slot) % 40 == 0:
				_go_in(str(best.call("target")), w.tick_count)
			return Vector3(0.0, -1.0, 0)  # (Up: in)
		return Vector3.ZERO
	return BotRun.go(p, w, best.position, 10.0, false)


static func _go_in(key: String, tick: int) -> void:
	_played[key] = int(_played.get(key, 0)) + 1
	if int(_played[key]) % 4 == 0:
		_skip[key] = tick + 7200  # (pressed and pressed and nothing's come of it: somewhere else)


# --- On an island, or in a level's 3D part --------------------------------------------------------------------------

static func island(p: MapPlayer, map: Node) -> Vector3:
	var m := BotWalk.mind(p)
	var tick := int(map.tick)
	var near: MapEnemies.Foe = map.enemies.nearest(p.global_position, 1.6) if map.enemies != null and p.grounded() else null
	if near != null and p.spin_cd <= 0.0 and not p.input.is_held(InputFrame.SPIN):
		return Vector3(0.0, 0.0, InputFrame.SPIN)
	m.doing = "captain"
	if bool(map.call("in_section")):
		return _section(p, map, m, tick)
	if _at_map != map.get_instance_id() or tick < _since:
		_at_map = map.get_instance_id()
		_since = tick
		_node = {}
		_skip.clear()
	if tick - _since < LOOK_ROUND:
		return BotWalk.roam(p, map, BotWalk.feet(p), 12.0, map.players)
	if _node.is_empty():
		_node = _next(p, map, tick)
		_there = -1
		m.cap_at = -1
		if _node.is_empty():
			return BotWalk.roam(p, map, BotWalk.feet(p), 18.0, map.players)
	var at: Vector3 = map.map.cell_top(map.map.node_cell(_node))
	var off := Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length()
	if is_same(map.call("_node_under", p), _node) and p.grounded():
		if _there < 0:
			_there = tick
		if tick - _there < GATHER and not _together(p, map):
			return Vector3.ZERO  # (the others are on their way)
		if tick - _there > GATHER + 240:
			_give_up(m, tick)  # (it won't go in)
			return Vector3.ZERO
		if (tick + p.slot) % 30 == 0:
			_played[_key(_node)] = int(_played.get(_key(_node), 0)) + 1
			return Vector3(0.0, 0.0, InputFrame.POUND)  # (as a pad goes in)
		return Vector3.ZERO
	if m.shuts > 4 or stuck(m, off, 1.5, tick):
		_give_up(m, tick)
		return Vector3.ZERO
	return BotWalk.go(p, map, at, 0.35, false, map.players)


static func _give_up(m: BotMind, tick: int) -> void:
	_skip[_key(_node)] = tick + 7200
	_node = {}
	BotWalk.forget(m)


static func _key(n: Dictionary) -> String:
	return str(n.get("level", "")) + "@" + str(n.get("cell", ""))


## The next place to play: a level that isn't cleared yet, the nearest; all done, one they haven't played for a while.
static func _next(p: MapPlayer, map: Node, tick: int) -> Dictionary:
	var best := {}
	var least := INF
	var md: MapData = map.map
	for n: Dictionary in md.nodes:
		if str(n.get("type", "")) != "level" or not md.is_unlocked(n) or int(_skip.get(_key(n), -1)) > tick:
			continue
		var d := md.cell_top(md.node_cell(n)).distance_to(p.global_position) + 400.0 * int(_played.get(_key(n), 0))
		if md.is_cleared(n):
			d += 2000.0 + 60.0 * BotMind.chance(p.slot, tick / 600, absi(hash(_key(n))) % 1000)
		if d < least:
			least = d
			best = n
	return best


static func _together(p: MapPlayer, map: Node) -> bool:
	for q: MapPlayer in map.players:
		if q != p and not q.out and not q.bubble and q.global_position.distance_to(p.global_position) > NEAR:
			return false
	return true


## A level's 3D part: to a boss that's still there, else the finish, else the way back out.
static func _section(p: MapPlayer, map: Node, m: BotMind, tick: int) -> Vector3:
	var to := Vector3.INF
	if map.get("arenas") != null:
		for a: Dictionary in map.arenas.list:
			if int(a.state) == MapArenas.OPEN and a.boss != null and (a.boss as MapEnemies.Foe).alive:
				to = a.spawn
				break
	var md: MapData = map.map
	if not to.is_finite():
		var nav := MapNav.of(map)
		if not nav._ends.is_empty():
			to = nav._ends[0]
	if not to.is_finite():
		for n: Dictionary in md.nodes:
			if str(n.get("type", "")) == "pipe":
				to = md.cell_top(md.node_cell(n))
				if is_same(map.call("_node_under", p), n) and p.grounded():
					return Vector3(0.0, 0.0, InputFrame.POUND if (tick + p.slot) % 30 == 0 else 0)
				break
	if not to.is_finite():
		return BotWalk.roam(p, map, BotWalk.feet(p), 14.0, map.players)
	if stuck(m, Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length(), 1.5, tick):
		BotWalk.forget(m)
	return BotWalk.go(p, map, to, 0.3, true, map.players)
