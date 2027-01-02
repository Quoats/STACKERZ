class_name BotLearn extends RefCounted

## Level 10, "Self-improving": a bot that plays like a 9 (its bot_skill stays 9) and may change its own traits when it's
## really stuck. What's kept about that is one line of text on the bot (bot_learn, beside bot_traits), so it goes wherever
## the traits go - the roster, the lobby, the saved bots, the wire:
##   "on / own / locks / got" ... on: 1 at level 10. own: the traits its people picked. locks: the ones it must keep.
##                                got: what it picked up itself, each with what that took the place of ("4:5+8,7:")
##   "" ......................... an ordinary bot
## Back at 9 or lower it has the traits its people picked again. The locks are remembered.
##
## How it changes: whoever thinks for the bots says what's going on, and tick() decides (the machine that thinks for them
## only: online, the host). A change is sent to everyone as a roster change (Net.bot_learns, RosterEvents "bot_learn") and
## made on the same tick on every machine; the traits are part of the game.
##   stuck(p, on, why) ... every tick (or every few) that it's getting nowhere. why: a key of WANTS
##   failed(p, on, why) .. once for each time something went wrong (it died there again)
##   helped(p, on) ....... it's getting somewhere again
##   tick(on) ............ once a tick (BotPal.watch and watch_map do it)
## `on` is the World or the WorldMap it's in.

const LEVEL := 10
const NAME := "Self-improving"
const SAYS := "Learns as it plays, so it may change the traits you picked. Lock the ones it must keep."
const PINK := Color("#ff9ec4")

## What helps with what, the best first.
const WANTS := {
	"collect": [BotBrain.COLLECTOR, BotBrain.SPOTTER, BotBrain.ROAMER],     # coins or keys are needed, and nobody gets them
	"find": [BotBrain.SPOTTER, BotBrain.ROAMER],                            # no idea where to go
	"goal": [BotBrain.GUIDE, BotBrain.SPEEDRUNNER],                         # nobody's heading for the goal
	"enemy": [BotBrain.HUNTER, BotBrain.PROTECTOR, BotBrain.FEARLESS],      # enemies in the way
	"boss": [BotBrain.FEARLESS, BotBrain.HUNTER],                           # a boss nobody's beating
	"danger": [BotBrain.CAUTIOUS, BotBrain.LIFESAVER],                      # it keeps getting hit there
	"climb": [BotBrain.HELPER, BotBrain.DAREDEVIL],                         # a wall or a gap
	"switch": [BotBrain.HELPER],                                            # a plate or a lever
	"bubble": [BotBrain.LIFESAVER, BotBrain.HELPER],                        # someone's in a bubble, and stays there
	"game": [BotBrain.COMPETITIVE],                                         # losing at a party game
}
## What it can do without, the easiest first. (Not in it: whose side it's on, and its warp. Those stay as they're set.)
const SPARE := [BotBrain.SLEEPY, BotBrain.SHY, BotBrain.IMPATIENT, BotBrain.SHOWOFF, BotBrain.COPYCAT, BotBrain.BOUNCY, BotBrain.QUIET,
	BotBrain.CHATTY, BotBrain.PLAYFUL, BotBrain.DANCER, BotBrain.CLOWN, BotBrain.FAN, BotBrain.GRUDGE, BotBrain.SPORT, BotBrain.TIMID,
	BotBrain.SERIOUS, BotBrain.ROOMY, BotBrain.CLOSE, BotBrain.ROAMER, BotBrain.GENEROUS, BotBrain.COMPETITIVE, BotBrain.DAREDEVIL,
	BotBrain.SPEEDRUNNER, BotBrain.SPOTTER, BotBrain.CAUTIOUS, BotBrain.FEARLESS, BotBrain.HUNTER, BotBrain.GUIDE, BotBrain.COLLECTOR,
	BotBrain.PROTECTOR, BotBrain.LIFESAVER, BotBrain.HELPER]

# (in ticks)
const STUCK_FOR := 20 * 60     # really stuck: getting nowhere for this long...
const LET_GO := 2 * 60         # ...with no longer than this between one stuck() and the next
const FAILS := 4               # ...or this many failed()...
const FAILS_IN := 90 * 60      # ...within this long
const WAIT := 180 * 60         # from one of a bot's changes to its next
const APART := 30 * 60         # from any bot's change to any other's
const TRY_FOR := 60 * 60       # how long a new trait gets to show what it's good for
const CHECK := 30


# ============================================================================
# What's kept on the bot
# ============================================================================

class Kept:
	var on := false
	var own := 0
	var locks := 0
	var got := {}   # a trait it picked up itself -> the traits of its people's that made way for it

	func text() -> String:
		if not on and locks == 0:
			return ""
		var out := PackedStringArray()
		if on:
			for bit: int in got:
				out.append("%d:%s" % [_place(bit), "+".join(BotLearn.bits(got[bit]).map(func(b: int) -> String: return str(_place(b))))])
		return "%d/%d/%d/%s" % [int(on), own if on else 0, locks, ",".join(out)]

	static func _place(bit: int) -> int:
		var n := 0
		while n < 62 and 1 << n != bit:
			n += 1
		return n


static var _all := 0

## Every trait there is.
static func all() -> int:
	if _all == 0:
		for t: Array in BotBrain.TRAITS:
			_all |= int(t[0])
	return _all


static func bits(mask: int) -> Array[int]:
	var out: Array[int] = []
	for t: Array in BotBrain.TRAITS:
		if mask & int(t[0]) != 0:
			out.append(int(t[0]))
	return out


## A bot's line of text read, and put right where it doesn't fit its traits (it may come from a file, or another machine).
static func read(learn: String, traits: int) -> Kept:
	var k := Kept.new()
	var parts := learn.split("/")
	if parts.size() < 4:
		return k
	k.on = parts[0] == "1"
	k.locks = int(parts[2]) & traits & all()
	if not k.on:
		k.locks = int(parts[2]) & all()
		return k
	k.own = int(parts[1]) & all()
	for one in parts[3].split(",", false):
		var p := one.split(":")
		var bit := 1 << clampi(int(p[0]), 0, 62)
		var olds := 0
		if p.size() > 1:
			for o in p[1].split("+", false):
				olds |= 1 << clampi(int(o), 0, 62)
		k.got[bit] = olds
	_tidy(k, traits)
	return k


static func _tidy(k: Kept, traits: int) -> void:
	k.locks &= traits
	var got := {}
	for bit in bits(traits & ~k.own):
		got[bit] = int(k.got.get(bit, 0)) & k.own & ~traits
	k.got = got


## The text to keep for a bot with this skill and these traits. (Anything but a 9 isn't self-improving.)
static func fit(learn: String, traits: int, skill: int) -> String:
	if learn == "":
		return ""
	var k := read(learn, traits)
	k.on = k.on and skill == 9
	return k.text()


## `learn`: a bot's text, or a Player's or MapPlayer's bot_learn.
static func is_on(learn: String) -> bool:
	return learn.begins_with("1")


static func level_of(skill: int, learn: String) -> int:
	return LEVEL if is_on(learn) else skill


static func level_name(level: int) -> String:
	return NAME if level >= LEVEL else BotBrain.skill_name(level)


# Each of these gives back {traits, learn}: what it's like after.

## The slider's moved to `level`: to 10 what it's like now is what its people picked; down from it, that's what it is again.
static func at_level(traits: int, learn: String, level: int) -> Dictionary:
	var k := read(learn, traits)
	if level >= LEVEL and not k.on:
		k.on = true
		k.own = traits & all()
		k.got = {}
		k.locks &= traits
	elif level < LEVEL and k.on:
		k.on = false
		traits = (traits & ~all()) | k.own
		k.locks &= traits
	return {traits = traits, learn = k.text()}


## Its people switch a trait on or off.
static func turned(traits: int, learn: String, bit: int, on: bool) -> Dictionary:
	var k := read(learn, traits)
	if not k.on:
		return {traits = BotBrain.switched(traits, bit, on), learn = learn}
	var back := 0  # (what made way for something of its own that goes now: that's back, if it can be)
	for b in bits(clashing(bit, traits) if on else bit):
		back |= int(k.got.get(b, 0))
	traits = BotBrain.switched(traits, bit, on)
	k.own = BotBrain.switched(k.own, bit, on)
	for b in bits(back & k.own):
		if clashing(b, traits) == 0:
			traits |= b
	_tidy(k, traits)
	return {traits = traits, learn = k.text()}


static func locked(traits: int, learn: String, bit: int, on: bool) -> Dictionary:
	var k := read(learn, traits)
	k.locks = k.locks | (bit & traits) if on else k.locks & ~bit
	return {traits = traits, learn = k.text()}


## The dice: a new mix, but for what's locked. It's all its people's again.
static func rolled(mix: int, traits: int, learn: String) -> Dictionary:
	var k := read(learn, traits)
	if not k.on:
		return {traits = mix, learn = learn}
	for b in bits(k.locks):
		mix = BotBrain.switched(mix, b, true)
	k.own = mix & all()
	_tidy(k, mix)
	return {traits = mix, learn = k.text()}


## It takes up `take` itself, and `drop` goes (0: only what can't go with the new one). Nothing changes if it may not.
static func taken(traits: int, learn: String, take: int, drop: int) -> Dictionary:
	var k := read(learn, traits)
	var going := (drop & traits) | clashing(take, traits)
	if not k.on or take & all() == 0 or bits(take).size() != 1 or traits & take != 0 or going & k.locks != 0:
		return {traits = traits, learn = learn}
	var olds := 0
	for b in bits(going):
		olds |= b & k.own | int(k.got.get(b, 0))
	traits = (traits & ~going) | take
	if k.own & take == 0:
		k.got[take] = olds
	_tidy(k, traits)
	return {traits = traits, learn = k.text()}


# ============================================================================
# What can't go together
# ============================================================================

## Everything that can't go with `bit`; of `among` only, if that's given.
static func clashing(bit: int, among := -1) -> int:
	var out := 0
	for group: Array in BotBrain.EITHER:
		if group.has(bit):
			for other: int in group:
				out |= other
	return out & ~bit & among


## The locked traits that keep `bit` from being switched on.
static func barred(traits: int, learn: String, bit: int) -> int:
	if not is_on(learn) or traits & bit != 0:
		return 0
	return clashing(bit, read(learn, traits).locks)


## "Clown", "Clown and Dancer", "Clown, Dancer and Playful".
static func names(mask: int) -> String:
	var out := PackedStringArray()
	for b in bits(mask):
		out.append(BotBrain.trait_name(b))
	return ", ".join(out.slice(0, -1)) + " and " + out[-1] if out.size() > 1 else "".join(out)


## What it's changed by itself, in words ("" if nothing).
static func story(traits: int, learn: String) -> String:
	var k := read(learn, traits)
	if not k.on:
		return ""
	var out := PackedStringArray()
	var told := 0
	for b: int in k.got:
		told |= int(k.got[b])
		out.append(BotBrain.trait_name(b) + (" in place of " + names(k.got[b]) if int(k.got[b]) != 0 else ""))
	var gone := k.own & ~traits & ~told
	var says := "Picked up itself: %s." % "; ".join(out) if not out.is_empty() else ""
	if gone != 0:
		says += "%sPut aside: %s." % [" " if says != "" else "", names(gone)]
	return says


# ============================================================================
# Changing
# ============================================================================

## What a bot remembers about it all. Only where it's thought for, and only as long as the game's open.
class Memory:
	var why := ""
	var since := 0
	var last := -99999
	var fails: Array = []     # [when, why]
	var next := 0             # no more changes till then
	var trying := {}          # {bit, why, till, good}: the trait it's trying out
	var worth := {}           # why -> {trait: how often it helped, less how often it didn't}

	func score(why_: String, bit: int) -> int:
		return int((worth.get(why_, {}) as Dictionary).get(bit, 0))

	## Has it ever helped with anything?
	func proved(bit: int) -> bool:
		return worth.values().any(func(w: Dictionary) -> bool: return int(w.get(bit, 0)) > 0)


static var _now := 0          # ticks the bots have played since the game opened (levels start their own count again)
static var _next := 0
static var _minds := {}       # a bot's device -> Memory


static func forget() -> void:
	_now = 0
	_next = 0
	_minds.clear()


static func memory(device: int) -> Memory:
	if not _minds.has(device):
		_minds[device] = Memory.new()
	return _minds[device]


static func _of(p: Node, on: Node) -> Memory:
	return memory(int(on._devices.get(p.slot, 0))) if is_on(p.bot_learn) else null


static func stuck(p: Node, on: Node, why: String) -> void:
	var m := _of(p, on)
	if m == null:
		return
	if m.why != why or _now - m.last > LET_GO:
		m.why = why
		m.since = _now
	m.last = _now


static func failed(p: Node, on: Node, why: String) -> void:
	var m := _of(p, on)
	if m != null:
		m.fails.append([_now, why])
		if m.fails.size() > 12:
			m.fails.pop_front()


static func helped(p: Node, on: Node) -> void:
	var m := _of(p, on)
	if m == null:
		return
	m.last = -99999
	m.fails.clear()
	if not m.trying.is_empty():
		m.trying.good = true


## What it's really stuck on, or "".
static func needs(m: Memory) -> String:
	if _now - m.last <= LET_GO and m.last - m.since >= STUCK_FOR:
		return m.why
	var n := {}
	for f: Array in m.fails:
		if _now - int(f[0]) <= FAILS_IN:
			n[f[1]] = int(n.get(f[1], 0)) + 1
			if int(n[f[1]]) >= FAILS:
				return str(f[1])
	return ""


static func tick(on: Node) -> void:
	_now += 1
	if _now % CHECK != 0:
		return
	var bots: Array = on.players.filter(func(q: Node) -> bool: return BotBrain.is_bot(int(on._devices.get(q.slot, 0))))
	for p: Node in bots:
		var m := _of(p, on)
		if m == null:
			continue
		var why := needs(m)
		_judge(m, why)
		if why == "" or _now < m.next or _now < _next:
			continue
		var ev := _plan(p, on, m, why, bots)
		if ev.is_empty():
			continue
		_next = _now + APART
		for d: int in [int(ev.device), int(ev.other)]:
			if d >= 0:
				memory(d).next = _now + WAIT
		m.trying = {bit = int(ev.take), why = why, till = _now + TRY_FOR, good = false}
		m.last = -99999  # (from the start again, with the new one)
		m.fails.clear()
		if on.get("lockstep") != null:
			Net.bot_learns(ev)
		else:
			apply(on, ev)


## Was the last one any good? Better off since: yes. Stuck on the same thing all the same: no.
static func _judge(m: Memory, why: String) -> void:
	if m.trying.is_empty():
		return
	var t := m.trying
	if not bool(t.good) and _now < int(t.till) and why != str(t.why):
		return
	if bool(t.good) or why == str(t.why):
		if not m.worth.has(t.why):
			m.worth[t.why] = {}
		m.worth[t.why][t.bit] = m.score(t.why, t.bit) + (1 if bool(t.good) else -1)
	m.trying = {}


## The change that would help, as it's sent: {op, device, take, drop, other} (other: the bot it swaps with, or -1).
static func _plan(p: Node, on: Node, m: Memory, why: String, bots: Array) -> Dictionary:
	var theirs := 0
	for q: Node in bots:
		if q != p:
			theirs |= int(q.bot_traits)
	var k := read(p.bot_learn, p.bot_traits)
	var device := int(on._devices.get(p.slot, 0))
	# one nobody has: what's helped before first, and never what didn't
	var take := 0
	for bit: int in WANTS.get(why, []):
		if (int(p.bot_traits) | theirs) & bit == 0 and clashing(bit, k.locks) == 0 and m.score(why, bit) >= 0 \
				and (take == 0 or m.score(why, bit) > m.score(why, take)):
			take = bit
	if take != 0:
		var drop := 0
		if clashing(take, p.bot_traits) == 0:
			drop = spare(m, p.bot_traits, k, why)
		if drop != 0 or clashing(take, p.bot_traits) != 0 or int(p.bot_traits) & all() & ~BotBrain.WARPS == 0:
			return {op = "bot_learn", device = device, take = take, drop = drop, other = -1}
	# ...or one that another of them can spare, for one of its own
	for q: Node in bots:
		var qm := _of(q, on)
		if q == p or qm == null or _now < qm.next:
			continue
		var qk := read(q.bot_learn, q.bot_traits)
		var q_wants: Array = WANTS.get(needs(qm), [])
		for bit: int in WANTS.get(why, []):
			if int(p.bot_traits) & bit != 0 or int(q.bot_traits) & bit == 0 or qk.locks & bit != 0 or q_wants.has(bit) or m.score(why, bit) < 0:
				continue
			for give: int in q_wants + SPARE:
				if int(p.bot_traits) & give != 0 and int(q.bot_traits) & give == 0 and k.locks & give == 0 and not (WANTS.get(why, []) as Array).has(give) \
						and not m.proved(give) and clashing(bit, int(p.bot_traits) & ~give) == 0 and clashing(give, int(q.bot_traits) & ~bit) == 0:
					return {op = "bot_learn", device = device, take = bit, drop = give, other = int(on._devices.get(q.slot, 0))}
	return {}


## The trait it can best do without (0: none).
static func spare(m: Memory, traits: int, k: Kept, why: String) -> int:
	var can: Array = SPARE.filter(func(b: int) -> bool: return traits & b != 0 and k.locks & b == 0 and not m.proved(b) \
		and (m.score(why, b) < 0 or not (WANTS.get(why, []) as Array).has(b)))
	for b: int in can:
		if k.got.has(b) and m.worth.values().any(func(w: Dictionary) -> bool: return int(w.get(b, 0)) < 0):
			return b  # (one it picked up that was no use)
	return int(can[0]) if not can.is_empty() else 0


## The change itself, on every machine on the same tick (RosterEvents): only if it still may. (Its people may have
## changed it meanwhile.)
static func apply(on: Node, ev: Dictionary) -> void:
	var s := RosterEvents.slot_of(1, int(ev.get("device", -1)))
	var take := int(ev.get("take", 0))
	var drop := int(ev.get("drop", 0))
	if s < 0:
		return
	var e := BotsPage._entry_in(s)
	var mine := _after(e, take, drop)
	if mine.is_empty():
		return
	if int(ev.get("other", -1)) >= 0:
		var t := RosterEvents.slot_of(1, int(ev.other))
		if t < 0 or int(e.bot_traits) & drop == 0:
			return
		var o := BotsPage._entry_in(t)
		var its := _after(o, drop, take)
		if its.is_empty() or int(o.bot_traits) & take == 0:
			return
		_put(on, t, o, its)
	_put(on, s, e, mine)


static func _after(e: Dictionary, take: int, drop: int) -> Dictionary:
	var was := int(e.get("bot_traits", BotBrain.DEFAULT_TRAITS))
	var now := taken(was, str(e.get("bot_learn", "")), take, drop)
	return now if int(now.traits) != was else {}


static func _put(on: Node, s: int, e: Dictionary, now: Dictionary) -> void:
	BotsPage.set_fields(on, s, int(e.get("bot_owners", 0)), int(e.get("bot_skill", 9)), int(now.traits),
		int(e.get("bot_warp", BotBrain.WARP_DEFAULT)), now.learn)
	var q: Node = BotsPage._player_in(on, s)
	if q != null:
		BotPal.show(q, BotPal.SAYS.find("brain"))
