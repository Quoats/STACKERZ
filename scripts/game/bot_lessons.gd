class_name BotLessons

## Bots learn: where one went down it remembers, and next time it takes more care there - the more often, the more care -
## until it's got past a few times; whoever was close by, or is a friend, has it from them. A clumsy bot that keeps
## walking into the same pit stops doing it; a good one, beaten by the same thing twice, looks for another way.
## Only on the machine that thinks for them, for as long as the game's open.

const NEAR := 7.0          # tiles: this close to where it went wrong
const SAME := 3.0          # ...and this close is the same place again
const MOST := 60           # places remembered in any one level
const PAST := 3            # times past it safely, and it's learnt: no more fuss

static var _places := {}   # level -> [{at (tiles), who {name: times}, past {name: times}}]
static var _was := {}      # slot -> [where it last stood, down]
static var _key := ""


static func clear() -> void:
	_places.clear()
	_was.clear()


static func _at(p) -> Vector3:
	if p is Player:
		return Vector3((p as Player).position.x, (p as Player).position.y, 0.0) / Level.TILE
	return (p as MapPlayer).global_position / BotBrain.MAP_TILES


## Once a tick, before they think: who's just gone down, and where they were.
static func watch(key: String, bots: Array, on: Node = null) -> void:
	if key != _key:
		_key = key
		_was.clear()
	for b in bots:
		var down: bool = BotBonds._down(b) and b.get("finished") != true
		var was: Array = _was.get(b.slot, [Vector3.INF, false])
		if down and not bool(was[1]) and (was[0] as Vector3).is_finite():
			_learn(b, was[0], bots)
			if on != null:
				BotLearn.failed(b, on, "game" if on.get("minigame") != null or on.get("game") != null else ("boss" if _boss(b, on) else "danger"))
		if down:
			was[1] = true
		else:
			was[1] = false
			if BotBonds._standing(b):
				was[0] = _at(b)
		_was[b.slot] = was
	if on != null and Engine.get_physics_frames() % 30 == 0:
		for q in on.get("players"):
			if q.bot_mind == null and q.get("bubble") == true and q.get("out") != true:  # (and nobody comes: level 10s take note)
				for b in bots:
					BotLearn.stuck(b, on, "bubble")
				break


static func _boss(b, on: Node) -> bool:
	if on is World:
		return BotBrain._arena_boss(b, on) != null
	return on.get("arenas") != null and on.arenas.fighting() != null


static func _learn(b, at: Vector3, bots: Array) -> void:
	var here: Array = _places.get_or_add(_key, [])
	var place := {}
	for d: Dictionary in here:
		if (d.at as Vector3).distance_to(at) < SAME:
			place = d
			break
	if place.is_empty():
		place = {at = at, who = {}, past = {}}
		here.append(place)
		if here.size() > MOST:
			here.pop_front()
	var me := Session.tag_of(b.slot)
	place.who[me] = float(place.who.get(me, 0.0)) + 1.0
	place.past.erase(me)
	for q in bots:  # (the others saw that)
		if q != b and not BotBonds._down(q) and (_at(q).distance_to(at) < 12.0 or BotBonds.friends(q.slot, b.slot)):
			var you := Session.tag_of(q.slot)
			place.who[you] = maxf(float(place.who.get(you, 0.0)), 0.5)


## How wary `p` is where it is now: 0 not at all, 0.5 it's been told, 1 and up it's gone down here itself (that often).
static func wary(p) -> float:
	var here: Array = _places.get(_key, [])
	if here.is_empty():
		return 0.0
	var at := _at(p)
	var me := Session.tag_of(p.slot)
	var most := 0.0
	var m := p.bot_mind as BotMind
	for d: Dictionary in here:
		var n := float(d.who.get(me, 0.0))
		if n <= 0.0:
			continue
		if (d.at as Vector3).distance_to(at) < NEAR:
			if int(d.past.get(me, 0)) < PAST:
				most = maxf(most, n)
			if m != null:
				m.by_place = d
		elif m != null and is_same(m.by_place, d):  # (past it, and still on its feet)
			d.past[me] = int(d.past.get(me, 0)) + 1
			m.by_place = {}
	return most


## Thinking with care: what it's good at and what it watches for, for as long as it's near a place like that.
static func skill(p, care: float) -> int:
	return mini(int(p.bot_skill) + clampi(ceili(care), 1, 4), 9)
