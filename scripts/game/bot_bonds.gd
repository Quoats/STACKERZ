class_name BotBonds

## Who a bot gets on with, and what comes of it: bots stacking up on purpose (a boost to catch up, a scared one riding a
## stronger one, or just for fun), friends teaming up, and - PvP on - alliances that come and go.
##   PvP off: peaceful. Nobody's anybody's enemy, whatever their team: they help, rescue and ride with everyone.
##   PvP on: teammates never hurt each other (Pvp.allies), friends leave each other be. An alliance lasts while it suits
##   them; a bot that's done with it changes its OWN team, where everyone can see it, and holds its blows a moment first.
## Kept by name, so they remember each other from level to level. As all of a bot's thinking, on the machine that thinks for
## them alone; what comes of it goes out as its presses, or as a change of its settings (RosterEvents "bot_team").

const EVERY := 90            # ticks between a bot's ideas about who to ride with...
const REST := 1500           # ...and, having ridden, before its next
const TEAM_EVERY := 600      # a look at its team...
const TEAM_KEEP := 5400      # ...and it stays on one at least this long
const GRACE := 240           # ticks after changing teams before it goes for anyone it was with
const CLIMB_TIME := 300      # ticks to get up on them, or never mind
const FRIENDS := 0.35        # from here up they're friends...
const PALS := 0.6            # ...good ones
const BITTER := -0.35        # ...and from here down they've fallen out

static var bonds := {}       # "name|name" -> how much more (or less) they like each other than at first, -1 to 1
static var _seen := -1       # the tick watch() last ran
static var _hit := {}        # slot -> who'd last hit it, seen already


static func clear() -> void:
	bonds.clear()
	_hit.clear()


static func _key(a: int, b: int) -> String:
	var x := Session.tag_of(a)
	var y := Session.tag_of(b)
	return x + "|" + y if x < y else y + "|" + x


## How they get on, -1 to 1: some click from the start, and the rest is what they've been through together.
static func between(a: int, b: int) -> float:
	if a == b:
		return 1.0
	var k := _key(a, b)
	return clampf(float(absi(hash([k, "click"])) % 1000) / 1000.0 * 0.5 - 0.15 + float(bonds.get(k, 0.0)), -1.0, 1.0)


static func change(a: int, b: int, by: float) -> void:
	if a == b:
		return
	var k := _key(a, b)
	bonds[k] = clampf(float(bonds.get(k, 0.0)) + by, -1.0, 1.0)


static func friends(a: int, b: int) -> bool:
	return between(a, b) >= FRIENDS


static func peace(w: World) -> bool:
	return not Pvp.on(w)


# --- Tiles, in a level and on an island alike ------------------------------------------------------------------------

static func _apart(a, b) -> float:
	if a is Player:
		return (a as Player).position.distance_to((b as Player).position) / Level.TILE
	return (a as MapPlayer).global_position.distance_to((b as MapPlayer).global_position) / BotBrain.MAP_TILES


static func _down(p) -> bool:
	return p.bubble or p.out or p.get("dead") == true or p.get("finished") == true


static func _standing(p) -> bool:
	return p.grounded if p is Player else (p as MapPlayer).grounded()


static func _height(p) -> int:
	var n := 1
	while p.carrier != null:
		p = p.carrier
	while p.carried != null:
		p = p.carried
		n += 1
	return n


# --- What they go through together -------------------------------------------------------------------------------------

## Once a tick, before the bots think (`players`: everyone, `bots`: those that are).
static func watch(players: Array, bots: Array, tick: int) -> void:
	if tick == _seen:
		return
	_seen = tick
	for b in bots:
		if b.get("last_hit_by") != null:
			var by := int(b.last_hit_by)
			if by >= 0 and by != int(_hit.get(b.slot, -1)):
				change(b.slot, by, -0.15 if b.bot_traits & BotBrain.GRUDGE == 0 else -0.35)  # (that hurt)
			_hit[b.slot] = by
	if tick % 60 != 0:
		return
	for i in bots.size():  # (time spent together: a minute of it's a good deal, and it comes quicker on one stack)
		var b = bots[i]
		if _down(b):
			continue
		for q in players:
			if q == b or _down(q) or (bots.has(q) and q.slot < b.slot):
				continue
			if b.carried == q or b.carrier == q:
				change(b.slot, q.slot, 0.004)
			elif _apart(b, q) < 5.0:
				change(b.slot, q.slot, 0.0012)


## `who` popped `p`'s bubble, or gave it a hand.
static func helped(p: int, who: int) -> void:
	change(p, who, 0.12)


# --- Stacking on purpose ------------------------------------------------------------------------------------------------

## Is bot `p` up on someone because it wanted to be (so it doesn't hop straight off)?
static func riding(p) -> bool:
	var m := p.bot_mind as BotMind
	return m != null and m.ride_on >= 0


## The bot on `p`'s head came up there on purpose: `p` carries on with what it's doing.
static func carries(p) -> bool:
	return p.carried != null and riding(p.carried)


## Someone's on their way up onto `p`: it waits for them a moment.
static func waits(p, bots: Array, tick: int) -> bool:
	if p.carried != null or not _standing(p):
		return false
	for b in bots:
		var m := b.bot_mind as BotMind
		if m != null and m.ride_on == p.slot and b.carrier == null and not _down(b) and _apart(b, p) < 5.0 and tick - m.ride_at < 150:
			return true
	return false


## Each tick for a bot with nothing else on: who it's off to climb up on, or null. `lead`: who they're all with. `danger`:
## something nasty about.
static func ride(p, lead, players: Array, bots: Array, danger: bool, tick: int) -> Object:
	var m := p.bot_mind as BotMind
	if m == null:
		return null
	if m.ride_on >= 0:
		var on := _of(players, m.ride_on)
		if on == null or _down(on) or on.carrier == p or tick - m.ride_at > CLIMB_TIME or tick < m.ride_at or _apart(p, on) > 14.0:
			done(m, tick, 600)
			return null
		return on
	if tick < m.ride_next - REST * 3:
		m.ride_next = 0  # (another level: the ticks start again)
	if tick < m.ride_next or (tick + p.slot * 31) % EVERY != 0 or p.carrier != null or not _standing(p) or p.mount != "" \
			or p.bot_traits & (BotBrain.ROOMY | BotBrain.RIVAL) != 0:
		return null
	var up := 0
	for b in bots:
		up += int(b.carrier != null or riding(b))
	if (up + 1) * 5 > bots.size() * 3 + 2:
		return null  # (not all of them at once)
	var n := BotPal.nature(m, p.bot_traits, p.slot, tick)
	var behind: float = _apart(p, lead) if lead != null and lead != p else 0.0
	var best = null
	var most := 0.0
	var why := ""
	for q in players:
		if q == p or _down(q) or q.carrier != null or q.mount != "" or not _standing(q) or _apart(p, q) > 7.0 or not Session.may_stack(p.slot, q.slot) \
				or not (q in bots) or riding(q) or (q.carried != null and p is Player):
			continue
		var like := between(p.slot, q.slot)
		if like <= BITTER:
			continue
		var tall := _height(q) + _height(p)
		var keen := 0.0
		var what := ""
		if danger and (p.bot_traits & BotBrain.TIMID != 0 or p.bot_skill <= 3) and int(q.bot_skill) >= int(p.bot_skill) + 2:
			keen = 0.5
			what = "scared"
		elif behind > 12.0 and int(q.bot_skill) >= int(p.bot_skill) and (lead == null or _apart(q, lead) <= behind + 1.0):
			keen = 0.3
			what = "fast"
		elif p.bot_traits & BotBrain.SERIOUS == 0 and not danger:
			keen = 0.015 + 0.085 * (n.silly + n.lively) * 0.5
			what = "fun"
		keen *= (0.35 + 1.3 * maxf(like, 0.0)) * pow(0.78, maxi(tall - 2, 0))  # (ever less likely, the taller it'd be: 3 to 6 now and then)
		keen *= 0.6 + 0.8 * BotMind.chance(p.slot, tick, 410 + q.slot)  # (not the same one every time)
		if keen > most:
			most = keen
			best = q
			why = what
	if best == null or BotMind.chance(p.slot, tick, 401) > most:
		return null
	m.ride_on = best.slot
	m.ride_at = tick
	m.ride_why = why
	m.ride_until = tick + 480 + BotMind.pick(p.slot, tick, 1300, 402)
	return best


static func _of(players: Array, slot: int) -> Object:
	for q in players:
		if q.slot == slot:
			return q
	return null


static func done(m: BotMind, tick: int, rest := REST) -> void:
	m.ride_on = -1
	m.ride_next = tick + rest + BotMind.pick(m.ride_at, tick, rest, 403)


## Up there: has it had enough? (Its time's up and it's safe to get down; or whoever's under it can't get on with it there.)
static func enough(p, bottom, danger: bool, tick: int) -> bool:
	var m := p.bot_mind as BotMind
	var bm := bottom.bot_mind as BotMind
	if bm != null and bm.shuts > 1:
		change(p.slot, bottom.slot, -0.02)
		return true
	if tick < m.ride_until:
		return false
	if danger and m.ride_why == "scared" and tick < m.ride_until + 1800:
		return false
	return _standing(bottom)


# --- Teams ----------------------------------------------------------------------------------------------------------------

## Is `q` someone `p` won't lift a hand against, teams apart? A friend; or someone it was on a team with a moment ago.
static func spares(p, q, tick: int) -> bool:
	var m := p.bot_mind as BotMind
	if m != null and tick < m.truce_until and m.truce_until - tick <= GRACE and m.truce_team == Session.team_of(q.slot):
		return true
	return p.bot_traits & BotBrain.RIVAL == 0 and between(p.slot, q.slot) >= PALS


## Now and then, Teams on: does it want to be on someone else's side? `on`: the World or WorldMap.
static func teams(p, players: Array, on: Node, fighting: bool, tick: int) -> void:
	var m := p.bot_mind as BotMind
	if not Session.teams_on() or m == null or (tick + p.slot * 53) % TEAM_EVERY != 0 or p.bot_plan != "" or p.bot_order != "" or _down(p):
		return
	if tick < m.team_until - TEAM_KEEP * 2:
		m.team_until = 0
	if m.team_until == 0:
		m.team_until = tick + TEAM_KEEP / 2 + BotMind.pick(p.slot, tick, TEAM_KEEP / 2, 420)  # (settling in)
	if tick < m.team_until:
		return
	var mine := Session.team_of(p.slot)
	var with := 0.0       # how it gets on with the ones it's with...
	var count := 0
	var pal := -1         # ...and the one it likes best on another side
	var best := 0.0
	for q in players:
		if q == p:
			continue
		var like := between(p.slot, q.slot)
		var t := Session.team_of(q.slot)
		if t != 0 and t == mine:
			with += like
			count += 1
		elif t != 0 and like > best:
			best = like
			pal = t
	with = with / count if count > 0 else -0.1
	var restless: bool = p.bot_traits & (BotBrain.AGGRESSIVE | BotBrain.RIVAL) != 0
	var roll := BotMind.chance(p.slot, tick, 421)
	if pal > 0 and best >= FRIENDS and best > with + 0.15 and roll < (0.5 if fighting else 0.25) * best:
		_join(p, on, pal, tick)
	elif fighting and mine != 0 and count > 0 and restless and roll < 0.12 - 0.1 * with:  # (an alliance that's run its course)
		var t := 1 + BotMind.pick(p.slot, tick, Session.TEAMS.size() - 1, 422)
		if t != mine:
			_join(p, on, t, tick)


static func _join(p, on: Node, team: int, tick: int) -> void:
	var m := p.bot_mind as BotMind
	m.truce_team = Session.team_of(p.slot)
	m.truce_until = tick + GRACE
	m.team_until = tick + TEAM_KEEP
	m.say = "wave"
	if on.get("lockstep") != null:
		for e in Session.roster:
			if int(e.slot) == p.slot:
				Net.roster_event({op = "bot_team", device = int(e.device), team = team, own = true})
		return
	BotsPage.changed_sides(on, p.slot, team)
