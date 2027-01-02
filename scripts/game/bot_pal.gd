class_name BotPal extends RefCounted

## Bots being good company: what they do for the fun of it while there's nothing that needs doing. They notice what the
## people round them get up to (Antics) - dancing, hopping on the spot, spinning, bowing, tearing to and fro, holding up
## something they've found - and join in, each in its own time and its own way. Stand about for a bit and they think of
## something themselves: a dance, a game of tag, a hop hello, a lap round you, a look at something you've walked past, a
## sit down. What each one's like (Nature) comes from its toggles and its name, so no two are quite the same.
## It all stops the moment there's something to do: you're off, you want a lift, an enemy comes near.
## Only what a bot presses ever reaches the game (BotBrain), as with everything else it thinks, and only the machine that
## thinks for the bots runs this. Distances are in tiles (64 px in a level, BotBrain.MAP_TILES map units on an island).

const NOTHING := Vector3.INF
const NOTICE := 8.0        # someone up to something this near: it sees them
const SPACE := 3.8         # near enough to dance with them
const SAFE := 6.5          # an enemy this near to it, or to whoever it's with: no time for fun
const AWAY := 5.5          # they've gone this far off: after them
const LEASH := 4.6         # tag keeps this near to whoever it's with

## The bubbles over a bot's head, drawn as a signal's are (PassHints). Sent as a move of its own (InputFrame.BOT_SAYS, the
## stick saying which), so they're there on everyone's screen.
const SAYS: Array[String] = ["note", "spot", "heart", "laugh", "sleepy", "wave", "brain"]
const SAY_TIME := 1.3
const SAY_EVERY := 420     # ticks from one of a bot's bubbles to its next...
const SAY_APART := 70      # ...and between any two of them

static var on := true            # (the benches turn it off, to measure the rest of what bots do)
static var _in := 0              # the level or island it's all about...
static var _people := {}         # ...a person's slot -> Antics
static var _told := {}           # ...the finds someone's pointed out
static var _said_at := -9999
static var _bosses := 0          # how many bosses there are still to beat...
static var _won := -9999         # ...and the tick one was last beaten


## What someone's up to, a tick at a time.
class Antics:
	var kind := ""        # dance, hop, spin, bow (ducking), dash (tearing to and fro), cheer (holding a find up); "": nothing much
	var since := 0        # ...since this tick
	var n := 0            # goes up with each new one: a bot makes up its mind about each of them once
	var dance := ""       # which dance
	var still := 0        # they've stood about doing nothing since this tick
	var going := 0        # on the move since this tick (0: they aren't)
	var beat := -99       # the tick of their last hop, spin or duck
	var _did := {"hop": [], "spin": [], "bow": []}
	var _spot := Vector2.INF   # where they've been doing it
	var _turns: Array[int] = []
	var _mid := Vector2.INF
	var _way := Vector2.ZERO

	## `at` and `vel` in tiles. `free`: on their own two feet, out and about.
	func see(tick: int, at: Vector2, vel: Vector2, grounded: bool, f: InputFrame, dancing: String, cheering: bool, free: bool) -> void:
		var speed := vel.length()
		if not free or not grounded or speed > 0.5 or dancing != "" or f.held & ~(InputFrame.OFFLINE | InputFrame.RUN) != 0 \
				or absf(f.move_x) > 0.2 or absf(f.move_y) > 0.2:
			still = tick
		if speed > 2.4:
			going = tick if going == 0 else going
		elif speed < 0.8 and grounded:
			going = 0
		if not free:
			_forget()
			_turns.clear()
			kind = ""
			return
		if _spot.is_finite() and _spot.distance_to(at) > 2.2:  # (moved on: that's getting somewhere, not messing about)
			_forget()
		var did := "hop" if f.just(InputFrame.JUMP) else "spin" if f.just(InputFrame.SPIN) \
			else "bow" if grounded and (f.just(InputFrame.CROUCH) or f.just(InputFrame.DOWN)) else ""
		if did != "":
			if not _spot.is_finite():
				_spot = at
			(_did[did] as Array).append(tick)
			if did == kind or kind == "":
				beat = tick
		if speed > 1.5:
			var way := vel / speed
			if _way == Vector2.ZERO:
				_way = way
			elif way.dot(_way) < -0.25:  # (back the other way)
				_way = way
				if not _mid.is_finite() or _mid.distance_to(at) > 6.0:
					_turns.clear()
					_mid = at
				_turns.append(tick)
		while not _turns.is_empty() and tick - _turns[0] > 260:
			_turns.pop_front()
		var now := ""
		if dancing != "":
			now = "dance"
		elif cheering:
			now = "cheer"
		else:
			for k: String in _did:
				var l: Array = _did[k]
				while not l.is_empty() and tick - int(l[0]) > 170:
					l.pop_front()
				if l.size() >= 3 and tick - int(l[-1]) < 75:
					now = k
			if now == "" and _turns.size() >= 4 and tick - _turns[-1] < 90:
				now = "dash"
		if now != "" and (now != kind or dancing != dance):
			if now != kind:
				n += 1
				since = tick
			if _did.has(now):
				beat = int((_did[now] as Array)[-1])
		kind = now
		dance = dancing

	func _forget() -> void:
		_spot = Vector2.INF
		for k: String in _did:
			(_did[k] as Array).clear()


## What a bot's like, from its toggles and its name: 0 to 1 each.
class Nature:
	var lively := 0.5     # can't keep still
	var silly := 0.3
	var dancy := 0.4
	var dance := 0        # its favourite (WheelInput.DANCES)
	var of := -1          # the toggles it was worked out from

	func _init(traits: int, called: String) -> void:
		of = traits
		var r := func(k: int) -> float: return float(absi(hash([called, k])) % 1000) / 1000.0
		lively = clampf(0.25 + 0.4 * r.call(1) + (0.2 if traits & BotBrain.CLOWN != 0 else 0.0) \
			+ (0.25 if traits & (BotBrain.DAREDEVIL | BotBrain.SPEEDRUNNER | BotBrain.PLAYFUL | BotBrain.BOUNCY | BotBrain.IMPATIENT) != 0 else 0.0) \
			- (0.2 if traits & (BotBrain.CAUTIOUS | BotBrain.SHY) != 0 else 0.0) - (0.4 if traits & BotBrain.SLEEPY != 0 else 0.0), 0.05, 1.0)
		silly = clampf(0.05 + 0.3 * r.call(2) + (0.5 if traits & BotBrain.CLOWN != 0 else 0.0) \
			+ (0.25 if traits & (BotBrain.PLAYFUL | BotBrain.SHOWOFF | BotBrain.COPYCAT) != 0 else 0.0), 0.0, 1.0)
		dancy = clampf(0.05 + 0.35 * r.call(3) + (0.5 if traits & BotBrain.DANCER != 0 else 0.0), 0.0, 1.0)
		dance = absi(hash([called, 4])) % WheelInput.DANCES.size()

	func is_a(toggle: int) -> bool:
		return of & toggle != 0

	## How likely it is to join in with someone who's at `kind`.
	func keen(kind: String) -> float:
		if is_a(BotBrain.COPYCAT) or (kind == "cheer" and is_a(BotBrain.FAN)) or (kind == "dash" and is_a(BotBrain.PLAYFUL)):
			return 2.0  # (always)
		match kind:
			"dance":
				return 0.25 + dancy * 0.85
			"cheer":
				return 0.85
			"dash":
				return 0.25 + lively * 0.5 + silly * 0.4
		return 0.2 + silly * 0.7 + lively * 0.15


static func nature(m: BotMind, traits: int, slot: int, tick: int) -> Nature:
	if m.nature == null or (m.nature as Nature).of != traits & BotBrain.ONLY_TRAITS or tick >= m.nature_at:
		m.nature_at = tick + 900  # (it may have got a new name)
		m.nature = Nature.new(traits & BotBrain.ONLY_TRAITS, Session.tag_of(slot))
	return m.nature


# ============================================================================
# Keeping an eye on people
# ============================================================================

static func antics(slot: int) -> Antics:
	if not _people.has(slot):
		_people[slot] = Antics.new()
	return _people[slot]


static func _here(place: Node) -> void:
	if _in != place.get_instance_id():
		_in = place.get_instance_id()
		_people.clear()
		_told.clear()
		_said_at = -9999
		_bosses = 0
		_won = -9999


static func _beaten(bosses: int, tick: int) -> void:
	if bosses < _bosses:
		_won = tick
	_bosses = bosses


## What a bot's playing at right now ("": nothing: it's busy, or was called away from it).
static func playing(m: BotMind, tick: int) -> String:
	return m.fun if tick - m.fun_tick < 12 else ""


## A level, once a tick (BotBrain._watch).
static func watch(w: World) -> void:
	_here(w)
	BotLearn.tick(w)
	for q: Player in BotBrain._lv_people:
		antics(q.slot).see(w.tick_count, Vector2(q.position.x / Level.TILE, 0.0), Vector2(q.velocity.x / Level.TILE, 0.0), q.grounded, q.input,
			q.dance, q.cheer_t > 0.0, not q.dead and not q.bubble and not q.finished and q.carrier == null and q.mount == "" and not q.is_warping())
	for q: Player in BotBrain._lv_bots:
		if q.bubble and q.bot_mind != null:
			(q.bot_mind as BotMind).freed = w.tick_count
	var bosses := 0
	for e: Entity in w.bot_list("boss"):
		bosses += int(e.alive and e.get("dying") != true)
	_beaten(bosses, w.tick_count)


## An island, or a 3D part of a level (BotBrain._map_cache).
static func watch_map(map: Node) -> void:
	_here(map)
	BotLearn.tick(map)
	var tick := int(map.tick)
	for q: MapPlayer in BotBrain._map_people:
		antics(q.slot).see(tick, Vector2(q.global_position.x, q.global_position.z) / BotBrain.MAP_TILES,
			Vector2(q.velocity.x, q.velocity.z) / BotBrain.MAP_TILES, q.grounded(), q.input, q.dance, q.cheer_t > 0.0,
			not q.bubble and not q.out and q.carrier == null and q.mount == "" and not q.in_water)
	for q: MapPlayer in BotBrain._map_bots:
		if q.bubble and q.bot_mind != null:
			(q.bot_mind as BotMind).freed = tick
	var bosses := 0
	if map.get("arenas") != null:
		for a: Dictionary in map.arenas.list:
			bosses += int(a.boss != null and (a.boss as MapEnemies.Foe).alive)
	_beaten(bosses, tick)


# ============================================================================
# Making up its mind
# ============================================================================

## How things stand for a bot, this tick.
class Scene:
	var tick := 0
	var slot := 0
	var lead: Antics          # whoever it's with...
	var lead_slot := -1
	var far := 0.0            # ...how far off they are...
	var off := false          # ...they're off somewhere...
	var asks := false         # ...they're after a lift
	var chase := false        # room for a chase here...
	var wide := false         # ...and plenty of it
	var people: Array = []    # the people about: [slot, Antics, how far off]
	var mates: Array = []     # the other bots: [slot, BotMind, how far off, free to play]
	var nat: Nature


## What it's doing for the fun of it, or "" (BotMind.fun).
static func up_to(m: BotMind, s: Scene) -> String:
	var tick := s.tick
	if m.fun != "" and playing(m, tick) == "":  # (called away from it a while ago)
		drop(m, tick, 60)
	m.fun_tick = tick
	if m.fun != "":
		var a: Antics = _people.get(m.fun_with) if m.fun_kind != "" else null
		var on := a != null and a.kind == m.fun_kind
		if on:
			m.fun_stop = 0
		elif a != null and m.fun_stop == 0:  # (they've stopped: so does it, in a moment)
			m.fun_stop = tick + (3 if m.fun_kind == "dash" else 10 + BotMind.pick(s.slot, tick, 55, 11))
		if s.asks or not m.safe or tick >= m.fun_until or (m.fun_stop > 0 and tick >= m.fun_stop) or (s.off and not (on and m.fun_with == s.lead_slot)) \
				or s.far > AWAY * (2.0 if on else 1.4) or (m.fun == "sit" and tick - s.lead.still < 4):
			_end(m, s)
		else:
			return m.fun
	if not m.safe or s.asks or s.off or s.far > AWAY * 1.4:
		m.fun_next = maxi(m.fun_next, tick + 40)
		return ""
	if tick - m.freed < 120 and tick - m.freed > 14 + s.slot * 3 % 20:  # (let out of a bubble: thanks!)
		m.freed = -9999
		_begin(m, "hop", tick, 80, s.lead_slot)
		m.say = "heart"
		return m.fun
	if tick - _won < 260 and m.won != _won and tick - _won > 20 + BotMind.pick(s.slot, _won, 50, 10):  # (that's the boss beaten)
		m.won = _won
		_begin(m, "dance", tick, 340, -1)
		m.fun_to = BotMind.pick(s.slot, _won, WheelInput.DANCES.size(), 9)
		m.say = "laugh"
		return m.fun
	var tagging := 0
	for b: Array in s.mates:
		tagging += int(playing(b[1], tick) == "tag")
	# someone's at something: in with them?
	for q: Array in s.people:
		var a: Antics = q[1]
		if a.kind == "" or float(q[2]) > NOTICE or int(m.seen.get(q[0], 0)) == a.n:
			continue
		var wait := 6 + BotMind.pick(s.slot, a.n, 18, 12) if a.kind == "cheer" \
			else 14 + BotMind.pick(s.slot, a.n, 34 + int(60.0 * (1.0 - s.nat.lively)), 12)  # (a moment to notice, and each its own)
		if s.nat.is_a(BotBrain.COPYCAT | BotBrain.FAN):
			wait /= 2
		elif s.nat.is_a(BotBrain.SHY):
			wait += 90
		if tick - a.since < wait:
			continue
		m.seen[q[0]] = a.n
		if BotMind.chance(s.slot, a.n * 53 + int(q[0]), 13) > s.nat.keen(a.kind) * (0.75 + 0.5 * m.mood) or (a.kind == "dash" and (not s.chase or tagging > 2)) \
				or (a.kind == "hop" and not m.firm):
			continue
		_begin(m, {"dash": "tag"}.get(a.kind, a.kind), tick, 2400, int(q[0]))
		m.fun_kind = a.kind
		m.fun_it = true
		m.mood = minf(m.mood + 0.2, 1.0)
		m.say = {"dance": "note", "dash": "laugh", "cheer": "heart" if s.nat.is_a(BotBrain.FAN) else ""}.get(a.kind, "")
		return m.fun
	# nothing going on: something of its own, once they've stood about for a bit
	var idle := tick - s.lead.still
	if s.nat.is_a(BotBrain.SHY) and not s.nat.is_a(BotBrain.SLEEPY):
		return ""  # (never starts anything itself)
	if tick < m.fun_next or idle < (50 if s.nat.is_a(BotBrain.IMPATIENT) else 100 + int(200.0 * (1.0 - s.nat.lively) * (1.4 - 0.8 * m.mood))):
		return ""
	var busy := 0
	var partner := -1
	var dancer: BotMind = null
	for b: Array in s.mates:
		var o: BotMind = b[1]
		var at := playing(o, tick)
		if float(b[2]) > NOTICE:
			continue
		if at == "dance":
			dancer = o
		elif at != "" and at != "sit":
			busy += 1
		elif b[3] and at == "" and tick > o.fun_next - 200 and partner < 0 and float(b[2]) < SPACE * 1.5:
			partner = int(b[0])
	if busy >= 2:  # (one or two at a time: not everybody at once)
		m.fun_next = tick + 50 + BotMind.pick(s.slot, tick, 90, 14)
		return ""
	var n := s.nat
	var odds := {
		"dance": n.dancy * (2.4 if dancer != null else 1.0) + 0.05,
		"hop": (0.25 + n.silly * 0.4) if m.firm else 0.0,
		"show": (n.lively * 0.5 + n.silly * 0.3) if m.firm else 0.0,
		"tag": (n.lively * 0.7 + n.silly * 0.5) if partner >= 0 and idle > 300 and s.wide else 0.0,
		"round": (n.lively * 0.4 + n.silly * 0.4) if s.wide else 0.0,
		"find": 1.2 if idle > 240 and m.firm else 0.0,
		"perch": n.silly * 0.5 if n.silly > 0.5 and idle > 240 else 0.0,
		"sit": (0.9 - n.lively * 0.6) * clampf(idle / 1500.0, 0.5, 4.0) if idle > 720 else 0.0,
	}
	if n.is_a(BotBrain.PLAYFUL) and partner >= 0 and idle > 130 and s.wide:
		odds.tag = 3.0
	if n.is_a(BotBrain.SHOWOFF) and m.firm:
		odds.show = 2.5
	if n.is_a(BotBrain.SPOTTER) and idle > 100 and m.firm:
		odds.find = 4.0
	if n.is_a(BotBrain.IMPATIENT):
		odds.sit = 0.0
		odds.round = 1.5 if s.wide else 0.0
		odds.hop = 1.5 if m.firm else 0.0
	if n.is_a(BotBrain.BOUNCY) and m.firm:
		odds.hop = 1.5
	if n.is_a(BotBrain.FAN):
		odds.cheer = 1.5
	if n.is_a(BotBrain.SLEEPY):
		for k: String in odds:
			odds[k] = float(odds[k]) * 0.3
		odds.sit = 4.0 if idle > 150 else 0.0
	if not (n.is_a(BotBrain.SLEEPY) and m.fun_last == "sit"):
		odds.erase(m.fun_last)  # (not the same thing again)
	var all := 0.0
	for k: String in odds:
		all += float(odds[k])
	var roll := BotMind.chance(s.slot, tick, 15) * all
	for k: String in odds:
		roll -= float(odds[k])
		if roll <= 0.0 and float(odds[k]) > 0.0:
			_begin(m, k, tick, {"dance": 360, "hop": 130, "show": 120, "tag": 480, "round": 300, "find": 420, "perch": 30, "sit": 1500, "cheer": 110}[k], -1)
			break
	match m.fun:
		"tag":
			m.fun_with = partner
			m.fun_it = true
			for b: Array in s.mates:
				if int(b[0]) == partner:
					_begin(b[1], "tag", tick, 480, s.slot)
					(b[1] as BotMind).fun_it = false
			m.say = "laugh"
		"dance":
			m.fun_to = n.dance if dancer == null else int(dancer.fun_to) if dancer.fun_to is int else maxi(dancer.fun_step - 1, 0)
			m.say = "note"
		"cheer":
			m.say = "heart"
		"sit":
			if n.is_a(BotBrain.SLEEPY):
				m.say = "sleepy"
		"hop":
			m.say = "wave" if BotMind.pick(s.slot, tick, 2, 16) == 0 else ""
	return m.fun


static func _begin(m: BotMind, fun: String, tick: int, ticks: int, with: int) -> void:
	m.fun = fun
	m.fun_kind = ""
	m.fun_tick = tick
	m.fun_at = tick
	m.fun_until = tick + ticks
	m.fun_stop = 0
	m.fun_with = with
	m.fun_beat = tick
	m.fun_step = 0
	m.fun_to = null


static func _end(m: BotMind, s: Scene) -> void:
	var idle := s.tick - s.lead.still
	drop(m, s.tick, 220 + int((1.0 - s.nat.lively) * 500.0) + BotMind.pick(s.slot, s.tick, 340, 17) + mini(idle / 8, 900))
	m.spot = null  # (somewhere to stand from here)


## That's enough of that: something's come up.
static func drop(m: BotMind, tick: int, rest := 150) -> void:
	if m.fun != "":
		m.fun_last = m.fun
		m.fun = ""
		m.fun_kind = ""
		m.fun_next = tick + rest
		m.hold_until = 0


## It can't, here: something else, then.
static func _cannot(m: BotMind, tick: int) -> Vector3:
	drop(m, tick, 30)
	return NOTHING


## A bubble it's got to show, as its input (BotBrain.act), if it isn't pressing anything else (`out`); else `out`.
static func says(m: BotMind, tick: int, out: Vector3) -> Vector3:
	var n: Nature = m.nature
	if n != null and n.of & (BotBrain.CHATTY | BotBrain.QUIET) != 0:
		if n.is_a(BotBrain.QUIET):
			m.say = ""
		elif m.say == "" and tick - m.say_at > 300 and tick % 30 == 0 and BotMind.chance(absi(n.dance * 7 + n.of % 97), tick, 27) < 0.25:  # (just chatting)
			m.say = ["wave", "laugh", "note", "heart"][BotMind.pick(n.dance, tick, 4, 28)]
	if m.say == "" or int(out.z) & ~InputFrame.RUN != 0:
		return out
	var i := SAYS.find(m.say)
	m.say = ""
	if i < 0 or tick - m.say_at < (SAY_EVERY if n == null or not n.is_a(BotBrain.CHATTY) else SAY_EVERY / 3) or tick - _said_at < SAY_APART:
		return out
	m.say_at = tick
	_said_at = tick
	m.calm_at = -99
	return Vector3(i / 127.0, 0.0, InputFrame.BOT_SAYS)


## ...and there it is, over the head of `p` (a Player or a MapPlayer), on every machine.
static func show(p: Node, i: int) -> void:
	if i >= 0 and i < SAYS.size():
		p.set("signal_kind", SAYS[i])
		p.set("signal_t", SAY_TIME)


## How big a bubble is, with `left` seconds to go: it springs out, and goes again.
static func says_size(left: float) -> float:
	var age := SAY_TIME - left
	var k := clampf(age / 0.16, 0.0, 1.0)
	return (k + 0.35 * sin(k * PI)) * clampf(left / 0.1, 0.0, 1.0)


## Called away in the middle of a dance: that's broken off (else it'd only walk, dancing, till it was over). `button`: one
## that does nothing else where it is.
static func breaks_off(m: BotMind, tick: int, dancing: String, out: Vector3, button: int) -> Vector3:
	if dancing != "" and playing(m, tick) == "" and Vector2(out.x, out.y).length() > 0.3 and int(out.z) & Player.DANCE_STOP == 0:
		out.z = int(out.z) | button
	return out


## On a long run together one of them races on ahead for a bit, now and then: the lively ones.
static func zooms(m: BotMind, slot: int, traits: int, bots: Array, a: Antics, near: bool, tick: int) -> bool:
	if tick < m.zoom_until:
		if a.going > 0 or tick - a.still < 40:
			return true
		m.zoom_until = 0
	if not on or not near or a.going == 0 or tick - a.going < 110 or (tick + slot * 17) % 60 > 1 or tick - m.zoom_look < 30 \
			or traits & (BotBrain.CLOSE | BotBrain.ROOMY | BotBrain.CAUTIOUS | BotBrain.SERIOUS) != 0:
		return false
	m.zoom_look = tick
	for b: Object in bots:
		if b.get("bot_mind") != null and (b.get("bot_mind") as BotMind).zoom_until > tick:
			return false  # (one at a time)
	if BotMind.chance(slot, tick, 23) < nature(m, traits, slot, tick).lively * 0.06:
		m.zoom_until = tick + 200 + BotMind.pick(slot, tick, 220, 24)
		return true
	return false


## Running along, a hop for the joy of it - or because they just did.
static func skips(m: BotMind, slot: int, traits: int, them: Antics, they_hop: bool, tick: int) -> bool:
	if not on or traits & BotBrain.SERIOUS != 0 or them.going == 0 or tick - m.skip_look < 20 or tick - m.calm_at > 3:
		return false  # (calm: only when nothing's going on)
	m.skip_look = tick
	var n := nature(m, traits, slot, tick)
	return BotMind.chance(slot, tick, 25) < (0.75 if n.is_a(BotBrain.BOUNCY) else n.silly * 0.3 if they_hop else n.lively * 0.035)


## The button for dance `i`, as the dance wheel sends it (NOTHING: it's pressed it, or it's dancing it already).
static func _dance(m: BotMind, i: int, dancing: String, tick: int) -> Vector3:
	if dancing == WheelInput.DANCES[i] or tick - m.fun_press < 12 + 2 * int(BotRun._lag()):
		return NOTHING
	m.fun_press = tick
	return Vector3(0.0, 0.0, (WheelInput.DANCE_BASE + i) << InputFrame.SWAP_SHIFT)


## Which dance to do with someone who's doing `theirs`: the same one, mostly.
static func _which(m: BotMind, n: Nature, slot: int, theirs: String) -> int:
	if m.fun_to is int:
		return m.fun_to
	if theirs != "" and str(m.fun_to) != theirs:  # (they've changed: so does it)
		m.fun_step = 1 + (n.dance if BotMind.chance(slot, m.fun_at + hash(theirs) % 1000, 18) < 0.12 else maxi(WheelInput.DANCES.find(theirs), 0))
		m.fun_to = theirs
	return maxi(m.fun_step - 1, 0)


# ============================================================================
# In a level
# ============================================================================

## What to press for the fun of it. NOTHING: for now, it's just along with them.
static func level(p: Player, w: World, lead: Player) -> Vector3:
	var m := BotRun.mind(p)
	var tick := w.tick_count
	if not on or p.mount != "" or p._in_water() or lead == null or lead == p or p.bot_traits & BotBrain.SERIOUS != 0 or not _people.has(lead.slot):
		drop(m, tick)
		return NOTHING
	if m.fun == "" and tick < m.fun_look or lead.pound != Player.Pound.NONE:
		return NOTHING
	m.fun_look = tick + 6
	var s := _level_scene(p, w, lead, m)
	var fun := up_to(m, s)
	if fun == "" or (not BotRun.steady(p) and not fun in ["tag", "round", "find"]):  # (up in the air: down first)
		return NOTHING
	var with := w._player(m.fun_with) if m.fun_with >= 0 else null
	var a: Antics = _people.get(m.fun_with)
	var who := with if with != null else lead
	var look := signf(who.position.x - p.position.x)
	var turn := Vector3(look * 0.35, 0.0, 0)
	var turned := look == 0.0 or int(look) == p.facing
	match fun:
		"dance":
			var out := BotRun.follow(p, w, who)  # (over by them, and along with them if they dance off somewhere)
			if int(out.z) & InputFrame.JUMP == 0 and p.grounded and (out.x == 0.0 or _gap(p, who) < SPACE):
				if out.x == 0.0 and not turned and p.dance == "":
					return turn
				var go := _dance(m, _which(m, s.nat, p.slot, a.dance if a != null else ""), p.dance, tick)
				return go if go != NOTHING else out
			return out
		"cheer":
			var go := _dance(m, 0, p.dance, tick) if m.fun_step == 0 and turned else NOTHING
			if go != NOTHING:
				m.fun_step = 1
			return go if go != NOTHING else Vector3.ZERO if turned else turn
		"hop", "spin", "bow":
			return _copy(p, w, m, a, fun, tick) if turned else turn
		"show":  # (watch this!)
			if m.fun_step == 0 and turned:
				if not BotRun.hop_over(p, w, 0.0):
					return _cannot(m, tick)
				m.fun_step = 1
				m.fun_until = tick + 100
				return Vector3(0.0, 0.0, InputFrame.JUMP)
			if m.fun_step == 1 and tick - m.fun_at > 20 and _spins(p):
				m.fun_step = 2
				m.fun_until = tick + 40
				return Vector3(0.0, 0.0, InputFrame.SPIN)
			return Vector3.ZERO if turned else turn
		"tag":
			return _level_tag(p, w, lead, with, m, tick)
		"round":
			return _level_round(p, w, lead, m, tick)
		"find":
			return _level_find(p, w, lead, m, tick)
		"perch":
			if lead.carrier == null and lead.mount == "":  # (on top of whoever's up there already)
				p.bot_plan = "perch"
			return _cannot(m, tick)
		"sit":
			if not _ducks(p, w):
				return _cannot(m, tick)
			if (tick - m.fun_at) % 700 == 300:
				m.say = "sleepy"
			return Vector3(0.0, 0.0, InputFrame.DOWN) if turned or p.input.is_held(InputFrame.DOWN) else turn
	return NOTHING


static func _level_scene(p: Player, w: World, lead: Player, m: BotMind) -> Scene:
	const T := float(Level.TILE)
	var s := Scene.new()
	s.tick = w.tick_count
	s.slot = p.slot
	s.nat = nature(m, p.bot_traits, p.slot, s.tick)
	s.lead = antics(lead.slot)
	s.lead_slot = lead.slot
	s.far = _gap(p, lead)
	s.off = s.lead.going > 0 and s.tick - s.lead.going > 8 + (9 - p.bot_skill) * 2 and s.far > 2.6 and s.lead.kind != "dash" or s.far > AWAY * 1.5
	s.asks = p.bot_help > 0.2 or lead.carrier != null or lead.is_warping()
	if s.tick >= m.safe_due:
		m.safe_due = s.tick + 9
		m.mood = move_toward(m.mood, 0.5, 0.0004 * 9.0)
		m.safe = true
		for en: Entity in BotBrain._lv_foes:
			if not en.alive or not bool(en.get("harmful")):
				continue
			for q: Player in [p, lead]:
				var d := (en.position - q.position) / T
				if (absf(d.x) < SAFE and absf(d.y) < 3.0) or d.length() < 4.0:
					m.safe = false
		for r: Rect2 in BotBrain._lv_hazards:
			if r.size != Vector2.ZERO and r.grow(1.6 * T).has_point(p.position):
				m.safe = false
		var at := BotRun.feet(p)
		m.firm = BotRun.steady(p) and BotRun.deck_under(at) == null and not BotRun.drops(w.level, at)
		if m.firm:
			var ends := _ends(p, w, lead)
			m.room = (ends.y - ends.x) / T
	s.chase = m.room > 5.0
	s.wide = s.chase and m.firm
	if m.fun == "":
		for q: Player in BotBrain._lv_people:
			if not q.dead and not q.finished:
				s.people.append([q.slot, antics(q.slot), _gap(p, q)])
		for q: Player in BotBrain._lv_bots:
			if q != p and q.bot_mind != null and not q.dead:
				s.mates.append([q.slot, q.bot_mind, _gap(p, q), q.bot_plan == "" and q.bot_order == "" and q.carrier == null and q.carried == null and q.mount == ""])
	return s


static func _gap(p: Player, q: Player) -> float:
	return maxf(absf(p.position.x - q.position.x), absf(p.position.y - q.position.y) * 1.3) / Level.TILE


## Copying someone hopping, spinning or ducking, a moment after each of theirs; on its own account, a few hops.
static func _copy(p: Player, w: World, m: BotMind, a: Antics, what: String, tick: int) -> Vector3:
	if tick < m.hold_until:
		return Vector3(0.0, 0.0, InputFrame.DOWN)
	if not _its_turn(m, a, p.slot, tick):
		return Vector3.ZERO
	match what:
		"hop":
			if BotRun.hop_over(p, w, 0.0):
				return Vector3(0.0, 0.0, InputFrame.JUMP)
		"spin":
			if _spins(p):
				return Vector3(0.0, 0.0, InputFrame.SPIN)
		"bow":
			if _ducks(p, w):
				m.hold_until = tick + 11
				return Vector3(0.0, 0.0, InputFrame.DOWN)
	return Vector3.ZERO


## Time for its next one: a moment after they did theirs, or (its own idea) every half a second or so, three times.
static func _its_turn(m: BotMind, a: Antics, slot: int, tick: int) -> bool:
	if a != null and m.fun_kind != "":
		if m.fun_step == 0:
			m.fun_step = 4 + BotMind.pick(slot, m.fun_at, 15, 19)  # (how far behind them it is)
		if a.beat <= m.fun_beat or tick - a.beat < m.fun_step:
			return false
		m.fun_beat = a.beat
		return true
	if tick - m.fun_beat < (4 if m.fun_step == 0 else 30 + BotMind.pick(slot, m.fun_beat, 18, 20)):
		return false
	m.fun_beat = tick
	m.fun_step += 1
	if m.fun_step > 3:
		m.fun_until = tick
	return m.fun_step <= 3


## A spin for show (one that fires a weapon isn't).
static func _spins(p: Player) -> bool:
	return p.grounded and p.spin_cd <= 0.0 and p.weapon() == "" and not p.input.is_held(InputFrame.SPIN)


## Ducking here does nothing but duck: no going down a pipe.
static func _ducks(p: Player, w: World) -> bool:
	if not p.grounded:
		return false
	for e: Entity in w.bot_list("way"):
		if absf(e.position.x - p.position.x) < 70.0 and absf(e.position.y - p.position.y) < 160.0:
			return false
	return true


## The ends of the level ground it's on, no further off from `lead` than a game of tag goes (x: from, y: to).
static func _ends(p: Player, w: World, lead: Player) -> Vector2:
	var at := BotRun.feet(p)
	var box := BotRun.Nav.span_box(w.level, BotRun.Nav.span_at(w.level, at), at)
	if box.is_empty() or absf(float(box[2]) - at.y) > 40.0:
		return Vector2(at.x, at.x)
	return Vector2(maxf(float(box[0]) + 40.0, lead.position.x - LEASH * Level.TILE), minf(float(box[1]) - 40.0, lead.position.x + LEASH * Level.TILE))


## Tag: after them till it's got them, then away from them till it's got.
static func _level_tag(p: Player, w: World, lead: Player, q: Player, m: BotMind, tick: int) -> Vector3:
	var other: BotMind = q.bot_mind if q != null and m.fun_kind == "" else null
	if q == null or q.dead or q.carrier != null or (m.fun_kind == "" and (other == null or playing(other, tick) != "tag")):
		return _cannot(m, tick)
	var at := BotRun.feet(p)
	if not BotRun.steady(p):
		return BotRun.go(p, w, Vector2(at.x + signf(p.velocity.x) * 200.0, at.y), 20.0, true)
	var ends := _ends(p, w, lead)
	if ends.y - ends.x < 200.0:
		return _cannot(m, tick)
	var gap := q.position.x - p.position.x
	if absf(gap) < 56.0 and absf(q.position.y - p.position.y) < 60.0 and tick - m.fun_beat > 50:
		_tagged(m, other, tick)
	if m.fun_it:
		if tick - m.fun_beat < 24:
			return Vector3.ZERO  # (a moment for them to get away)
		return BotRun.go(p, w, Vector2(clampf(q.position.x, ends.x, ends.y), at.y), 34.0, true)
	var dir := -signf(gap) if gap != 0.0 else float(p.facing)
	var left := (ends.y - at.x) if dir > 0.0 else (at.x - ends.x)
	if absf(gap) > 270.0 or left < 70.0 and absf(gap) > 150.0:  # (they're not coming: look back)
		if int(signf(gap)) != p.facing:
			return Vector3(signf(gap) * 0.35, 0.0, 0)
		if (tick + p.slot * 31) % 80 == 0 and BotRun.hop_over(p, w, 0.0):  # ("can't catch me!")
			return Vector3(0.0, 0.0, InputFrame.JUMP)
		return Vector3.ZERO
	if left < 90.0:  # (up against the end: over them)
		if absf(gap) > 60.0 and BotRun.hop_over(p, w, -dir):
			return Vector3(-dir, 0.0, InputFrame.JUMP | InputFrame.RUN)
		return Vector3.ZERO
	return BotRun.go(p, w, Vector2(clampf(at.x + dir * 300.0, ends.x, ends.y), at.y), 20.0, true)


static func _tagged(m: BotMind, other: BotMind, tick: int) -> void:
	if m.fun_it and m.fun_kind != "":
		m.say = "laugh"  # (got you!)
	m.fun_beat = tick
	m.fun_it = not m.fun_it
	m.fun_to = null
	if other != null:
		other.fun_it = not m.fun_it
		other.fun_beat = tick
		other.fun_to = null


## Over them to the other side, and back again: can't keep still.
static func _level_round(p: Player, w: World, lead: Player, m: BotMind, tick: int) -> Vector3:
	var at := BotRun.feet(p)
	if m.fun_to == null or (BotRun.steady(p) and absf((m.fun_to as Vector2).x - at.x) < 26.0):
		m.fun_step += 1
		var ends := _ends(p, w, lead)
		var side := -signf(at.x - lead.position.x)
		var x := lead.position.x + (side if side != 0.0 else 1.0) * (110.0 + 20.0 * (p.slot % 3))
		if m.fun_step > 2 or x < ends.x or x > ends.y:
			return _cannot(m, tick) if m.fun_step == 1 else Vector3.ZERO
		m.fun_to = Vector2(x, at.y)
	var to: Vector2 = m.fun_to
	var dx := lead.position.x - at.x
	if BotRun.steady(p) and dx * (to.x - at.x) > 0.0 and absf(dx) > 60.0 and absf(dx) < 120.0 and absf(p.velocity.x) > 90.0 and BotRun.hop_over(p, w, signf(dx)):
		return Vector3(signf(dx), 0.0, InputFrame.JUMP | InputFrame.RUN)
	return BotRun.go(p, w, to, 20.0, false)


const FINDS := ["medal", "green_coin", "seed", "scroll", "golden_sprout", "captive", "heart"]


## Something left lying that they haven't got.
static func _worth(w: World, e: Entity) -> bool:
	if not e.alive:
		return false
	match e.type:
		"medal":
			return not Session.has_medal(w.level_key, int(e.get("n")))
		"green_coin":
			return not w.has_green(int(e.get("n")))
		"seed":
			return not w.has_seed(int(e.get("n")))
		"scroll":
			return not w.has_scroll(int(e.get("n")))
		"captive":
			return not bool(e.get("freed"))
	return true


## Something worth having that's been left lying: over by it, and a hop or two. "Look!" (It's theirs to take: BotBrain.leaves.)
static func _level_find(p: Player, w: World, lead: Player, m: BotMind, tick: int) -> Vector3:
	const T := float(Level.TILE)
	var at := BotRun.feet(p)
	if m.fun_to == null:
		var best: Entity = null
		var best_d := 7.5 * T
		for e: Entity in w.bot_list("find"):
			var d := e.position.distance_to(lead.position)
			if d < best_d and d > 2.4 * T and absf(e.position.y - at.y) < 3.0 * T and int(m.skip.get(e.id, 0)) <= tick and _worth(w, e):
				best = e
				best_d = d
		if best == null:
			return _cannot(m, tick)
		m.skip[best.id] = tick + 3600
		var y := w.level.surface_y(best.position.x, best.position.y)
		var side := signf(at.x - best.position.x) if at.x != best.position.x else 1.0
		var spot: Variant = BotRun._waits_at(w, Vector2(best.position.x + side * 84.0, y), best.position + Vector2(side * 300.0, 0.0)) \
			if is_finite(y) and y - best.position.y < 150.0 else null
		if not spot is Vector2 or not BotRun.Nav.reachable(p, w, spot):
			return _cannot(m, tick)
		m.fun_to = spot
		m.fun_step = int(signf(best.position.x - (spot as Vector2).x))
	var to: Vector2 = m.fun_to
	if not BotRun.steady(p) or absf(to.x - at.x) > 30.0 or absf(to.y - at.y) > 50.0:
		return BotRun.go(p, w, to, 20.0, false)
	if m.fun_beat <= m.fun_at:  # (there)
		m.fun_beat = tick
		m.fun_until = tick + 190
		m.say = "spot"
	if m.fun_step != p.facing:
		return Vector3(m.fun_step * 0.35, 0.0, 0)
	if (tick - m.fun_beat) % 62 == 30 and BotRun.hop_over(p, w, 0.0):
		return Vector3(0.0, 0.0, InputFrame.JUMP)
	return Vector3.ZERO


## Passing something they haven't got: "!" (Once for each, whoever sees it first.)
static func spots(p: Player, w: World, lead: Player) -> void:
	if (w.tick_count + p.slot * 7) % 30 != 0 or lead == null or _gap(p, lead) > 9.0:
		return
	for e: Entity in w.bot_list("find"):
		if absf(e.position.x - p.position.x) < (5.0 if p.bot_traits & BotBrain.SPOTTER == 0 else 10.0) * Level.TILE and absf(e.position.y - p.position.y) < 3.5 * Level.TILE and not _told.has(e.id) and _worth(w, e):
			_told[e.id] = true
			BotRun.mind(p).say = "spot"
			return


# ============================================================================
# On an island, and in the 3D parts of levels
# ============================================================================

## As level(), in 3D.
static func island(p: MapPlayer, map: Node, lead: MapPlayer) -> Vector3:
	var m: BotMind = BotWalk.mind(p)
	var tick := int(map.tick)
	if not on or p.mount != "" or p.in_water or lead == null or p.bot_traits & BotBrain.SERIOUS != 0 or not _people.has(lead.slot):
		drop(m, tick)
		return NOTHING
	if tick < m.hold_until and m.fun in ["hop", "show", "find", "tag"]:
		m.fun_tick = tick
		return Vector3(0.0, 0.0, InputFrame.JUMP)  # (up as high as it meant to)
	if m.fun == "" and tick < m.fun_look or lead.pound != MapPlayer.Pound.NONE:
		return NOTHING
	m.fun_look = tick + 6
	var s := _island_scene(p, map, lead, m)
	var fun := up_to(m, s)
	if fun == "" or (not p.grounded() and not fun in ["tag", "round", "find"]):
		return NOTHING
	var with: MapPlayer = null
	for q: MapPlayer in map.players:
		if q.slot == m.fun_with:
			with = q
	var a: Antics = _people.get(m.fun_with)
	var who := with if with != null else lead
	var to := who.global_position - p.global_position
	var look := Vector2(to.x, to.z).normalized()
	var turned := look == Vector2.ZERO or look.dot(Vector2(p.face_dir.x, p.face_dir.z)) > 0.75
	var turn := Vector3(look.x * 0.24, look.y * 0.24, 0)
	match fun:
		"dance":
			var out := BotWalk.follow(p, map, who, map.players, BotBrain._map_bots)
			var stands := Vector2(out.x, out.y).length() < 0.3
			if int(out.z) & InputFrame.JUMP == 0 and (stands or _map_gap(p.global_position, who.global_position) < SPACE):
				if stands and not turned and p.dance == "":
					return turn
				var go := _dance(m, _which(m, s.nat, p.slot, a.dance if a != null else ""), p.dance, tick)
				return go if go != NOTHING else out
			return out
		"cheer":
			var go := _dance(m, 0, p.dance, tick) if m.fun_step == 0 and turned else NOTHING
			if go != NOTHING:
				m.fun_step = 1
			return go if go != NOTHING else Vector3.ZERO if turned else turn
		"hop", "spin", "bow":
			return _island_copy(p, m, a, fun, tick) if turned else turn
		"show":
			if m.fun_step == 0 and turned:
				m.fun_step = 1
				m.fun_until = tick + 100
				return _hop(m, tick, 12)
			if m.fun_step == 1 and tick - m.fun_at > 20 and _map_spins(p):
				m.fun_step = 2
				m.fun_until = tick + 40
				return Vector3(0.0, 0.0, InputFrame.SPIN)
			return Vector3.ZERO if turned else turn
		"tag":
			return _island_tag(p, map, lead, with, m, tick)
		"round":
			return _island_round(p, map, lead, m, tick)
		"find":
			return _island_find(p, map, lead, m, tick)
		"sit":
			if (tick - m.fun_at) % 700 == 300:
				m.say = "sleepy"
			return Vector3(0.0, 0.0, InputFrame.DOWN) if turned or p.input.is_held(InputFrame.DOWN) else turn
	return _cannot(m, tick)


static func _map_gap(a: Vector3, b: Vector3) -> float:
	return (Vector2(a.x - b.x, a.z - b.z).length() + absf(a.y - b.y)) / BotBrain.MAP_TILES


static func _island_scene(p: MapPlayer, map: Node, lead: MapPlayer, m: BotMind) -> Scene:
	var s := Scene.new()
	s.tick = int(map.tick)
	s.slot = p.slot
	s.nat = nature(m, p.bot_traits, p.slot, s.tick)
	s.lead = antics(lead.slot)
	s.lead_slot = lead.slot
	s.far = _map_gap(p.global_position, lead.global_position)
	s.off = s.lead.going > 0 and s.tick - s.lead.going > 8 + (9 - p.bot_skill) * 2 and s.far > 3.2 and s.lead.kind != "dash" or s.far > AWAY * 1.5
	s.asks = p.bot_help > 0.2 or lead.carrier != null or lead.in_water or lead.mount != ""
	if s.tick >= m.safe_due:
		m.safe_due = s.tick + 9
		m.mood = move_toward(m.mood, 0.5, 0.0004 * 9.0)
		var reach := SAFE * BotBrain.MAP_TILES
		m.safe = map.enemies == null or (map.enemies.nearest(p.global_position, reach) == null and map.enemies.nearest(lead.global_position, reach) == null)
		for g: Array in BotWalk.dangers(map):
			if Vector2(g[0].x - p.global_position.x, g[0].z - p.global_position.z).length() < float(g[2]) + 1.8:
				m.safe = false
		var at := BotWalk.feet(p)
		m.firm = p.grounded() and BotWalk._deck_under(map, at).is_empty() and BotWalk.crumbling(map, at).is_empty()
		if m.firm and m.safe and m.fun == "":
			m.room = 0.0
			var nav := MapNav.of(map)
			var from := nav.ground_by(BotWalk.feet(lead))
			for k in 6:  # (clear all round them: 6)
				m.room += float(nav.straight(from, from + Vector3(cos(k * TAU / 6.0), 0.0, sin(k * TAU / 6.0)) * 3.0))
	s.chase = m.room >= 2.0
	s.wide = m.room >= 5.0 and m.firm
	if m.fun == "":
		for q: MapPlayer in BotBrain._map_people:
			if not q.bubble and not q.out:
				s.people.append([q.slot, antics(q.slot), _map_gap(p.global_position, q.global_position)])
		for q: MapPlayer in BotBrain._map_bots:
			if q != p and q.bot_mind != null and not q.bubble and not q.out:
				s.mates.append([q.slot, q.bot_mind, _map_gap(p.global_position, q.global_position),
					q.bot_plan == "" and q.bot_order == "" and q.carrier == null and q.carried == null and q.mount == ""])
	return s


static func _hop(m: BotMind, tick: int, held: int) -> Vector3:
	m.hold_until = tick + held
	return Vector3(0.0, 0.0, InputFrame.JUMP)


static func _map_spins(p: MapPlayer) -> bool:
	return p.grounded() and p.spin_cd <= 0.0 and MapWeapons.weapon_of(p) == "" and not p.input.is_held(InputFrame.SPIN)


static func _island_copy(p: MapPlayer, m: BotMind, a: Antics, what: String, tick: int) -> Vector3:
	if tick < m.hold_until:
		return Vector3(0.0, 0.0, InputFrame.DOWN)
	if not _its_turn(m, a, p.slot, tick):
		return Vector3.ZERO
	match what:
		"hop":
			if not p.input.is_held(InputFrame.JUMP):
				return _hop(m, tick, 4 + BotMind.pick(p.slot, tick, 9, 21))
		"spin":
			if _map_spins(p):
				return Vector3(0.0, 0.0, InputFrame.SPIN)
		"bow":
			m.hold_until = tick + 11
			return Vector3(0.0, 0.0, InputFrame.DOWN)
	return Vector3.ZERO


static func _island_tag(p: MapPlayer, map: Node, lead: MapPlayer, q: MapPlayer, m: BotMind, tick: int) -> Vector3:
	var other: BotMind = q.bot_mind if q != null and m.fun_kind == "" else null
	if q == null or q.bubble or q.out or q.carrier != null or q.in_water or (m.fun_kind == "" and (other == null or playing(other, tick) != "tag")):
		return _cannot(m, tick)
	var nav := MapNav.of(map)
	var at := BotWalk.feet(p)
	var home := BotWalk.feet(lead)
	var off := Vector2(q.global_position.x - at.x, q.global_position.z - at.z)
	if off.length() < 1.0 and absf(q.global_position.y - p.global_position.y) < 1.2 and tick - m.fun_beat > 50:
		_tagged(m, other, tick)
	if m.fun_it:
		if tick - m.fun_beat < 24:
			return Vector3.ZERO
		return BotWalk.go(p, map, BotWalk.feet(q), 0.5, true, [])
	if off.length() > 5.0:  # (they're not coming: look back, a hop)
		m.fun_to = null
		var d := off.normalized()
		if d.dot(Vector2(p.face_dir.x, p.face_dir.z)) < 0.75:
			return Vector3(d.x * 0.24, d.y * 0.24, 0)
		return _hop(m, tick, 5) if (tick + p.slot * 31) % 80 == 0 and p.grounded() else Vector3.ZERO
	if m.fun_to == null or _flat(m.fun_to as Vector3 - at) < 0.7 or tick % 24 == p.slot % 24:  # (which way's best)
		var best: Variant = null
		var best_v := -INF
		for k in 8:
			var way := (-off).normalized().rotated((k + 1) / 2 * 0.7 * (1.0 if k % 2 == 0 else -1.0))
			var t := at + Vector3(way.x, 0.0, way.y) * 2.6
			var v := _flat(t - q.global_position) - maxf(_flat(t - home) / BotBrain.MAP_TILES - LEASH, 0.0) * 1.5 - k * 0.05
			if v > best_v and nav.straight(at, t) and not nav.by_goal(t):
				best_v = v
				best = t
		m.fun_to = best
	return BotWalk.go(p, map, m.fun_to, 0.4, true, map.players) if m.fun_to != null else Vector3.ZERO


static func _flat(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


## A lap round them, and a bit.
static func _island_round(p: MapPlayer, map: Node, lead: MapPlayer, m: BotMind, tick: int) -> Vector3:
	var nav := MapNav.of(map)
	var at := BotWalk.feet(p)
	var home := BotWalk.feet(lead)
	if m.fun_to == null or _flat(m.fun_to as Vector3 - at) < 0.8:
		if m.fun_step == 0:
			m.fun_it = BotMind.pick(p.slot, tick, 2, 22) == 0  # (which way round)
		m.fun_step += 1
		var from := Vector2(at.x - home.x, at.z - home.z)
		var d := clampf(from.length(), 1.9, 2.8)
		from = (from.normalized() if from.length() > 0.1 else Vector2(1.0, 0.0)).rotated(TAU / 7.0 * (1.0 if m.fun_it else -1.0)) * d
		var t := home + Vector3(from.x, 0.0, from.y)
		if m.fun_step > 9 or not nav.straight(at, t):
			return _cannot(m, tick) if m.fun_step == 1 else _rest(m, tick)
		m.fun_to = t
	return BotWalk.go(p, map, m.fun_to, 0.4, true, map.players)


static func _rest(m: BotMind, tick: int) -> Vector3:
	m.fun_until = tick
	return Vector3.ZERO


static func _island_find(p: MapPlayer, map: Node, lead: MapPlayer, m: BotMind, tick: int) -> Vector3:
	var nav := MapNav.of(map)
	var at := BotWalk.feet(p)
	if m.fun_to == null:
		var best := Vector3.INF
		var best_d := 7.0
		if map.get("things") != null:
			for th: Dictionary in map.things.things:
				if not FINDS.has(str(th.type)) or bool(th.get("on", false)):
					continue
				var d := (th.at as Vector3).distance_to(lead.global_position)
				if d < best_d and d > 2.5 and absf((th.at as Vector3).y - at.y) < 2.5 and int(m.skip.get(hash(th.at), 0)) <= tick:
					best = th.at
					best_d = d
		if not best.is_finite():
			return _cannot(m, tick)
		m.skip[hash(best)] = tick + 3600
		var back := Vector2(at.x - best.x, at.z - best.z).normalized() * 1.3
		var spot := Vector3(best.x + back.x, 0.0, best.z + back.y)
		spot.y = nav.md.surface_y(spot)
		if not nav.open(nav.id_of(nav.md.cell_of(spot))) or absf(spot.y - at.y) > 3.0 or nav.by_goal(spot):
			return _cannot(m, tick)
		m.fun_to = spot
		m.look_dir = -back.normalized() * 0.24
	var to: Vector3 = m.fun_to
	if not p.grounded() or _flat(to - at) > 0.7:
		return BotWalk.go(p, map, to, 0.5, false, map.players) if m.shuts < 2 else _cannot(m, tick)
	if m.fun_beat <= m.fun_at:
		m.fun_beat = tick
		m.fun_until = tick + 190
		m.say = "spot"
	if m.look_dir.normalized().dot(Vector2(p.face_dir.x, p.face_dir.z)) < 0.75:
		return Vector3(m.look_dir.x, m.look_dir.y, 0)
	return _hop(m, tick, 8) if (tick - m.fun_beat) % 62 == 30 and not p.input.is_held(InputFrame.JUMP) else Vector3.ZERO


static func spots_map(p: MapPlayer, map: Node, lead: MapPlayer) -> void:
	if (int(map.tick) + p.slot * 7) % 30 != 0 or lead == null or map.get("things") == null or _map_gap(p.global_position, lead.global_position) > 9.0:
		return
	for th: Dictionary in map.things.things:
		if FINDS.has(str(th.type)) and not bool(th.get("on", false)) and not _told.has(hash(th.at)) and _map_gap(p.global_position, th.at) < (6.0 if p.bot_traits & BotBrain.SPOTTER == 0 else 12.0):
			_told[hash(th.at)] = true
			BotWalk.mind(p).say = "spot"
			return


# ============================================================================
# One each
# ============================================================================

## Others are seeing to `what` already (an enemy, a coin, a friend in a bubble), as near to it as this one is or nearer, and
## it takes no more than `most` of them. `d`: how far off it is from it.
static func taken(me: Object, bots: Array, what: Variant, tick: int, d: float, most := 1) -> bool:
	var n := 0
	for b: Object in bots:
		if b != me and b.get("bot_mind") != null:
			var o: BotMind = b.get("bot_mind")
			if tick - o.after_at < 4 and is_same(o.after, what) and o.after_d < d * 1.4:
				n += 1
	return n >= most


## ...and now this one is.
static func takes(m: BotMind, what: Variant, tick: int, d: float) -> void:
	m.after = what
	m.after_at = tick
	m.after_d = d
