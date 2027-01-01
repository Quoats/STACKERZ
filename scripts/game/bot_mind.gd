class_name BotMind extends RefCounted

## What one bot has in mind: who it's with, the spot by them it picked, the way it's going, how quick it is to react.
## Kept on the player (Player.bot_mind, MapPlayer.bot_mind) by the machine that thinks for it, and only there: nothing
## in the game reads it, online it's never sent, so it can hold anything. What it decides from comes from the game's own
## ticks and its slot, so the same game plays out the same way twice.

const AUTO := 0        # bot_follow: whoever manages it (a public bot: the people share them out)
const NEAREST := 1     # ...whoever's nearest
const NOBODY := 2      # ...no one: it goes its own way
const PICK := 10       # ...PICK + a slot: that player

var calm_at := -99             # just walking or standing about, nothing to it, at this tick (BotBrain.think_map)...
var last := Vector3.ZERO       # ...and what it pressed
var thought_at := -99          # the last tick it thought...
var ticks := 1                 # ...and how many that's been since the one before
var lead := -1                 # the slot it's following
var lead_at := 0               # ...since this tick
var spot: Variant = null       # the place by them it picked (Vector2 in a level, Vector3 on an island), null: none yet
var anchor: Variant = null     # ...and where they were when it did
var moving := false            # on its way (not stood about)
var start_at := 0              # noticed them going: it sets off at this tick
var stick := Vector2.ZERO      # where its stick is (eased, as a thumb moves it)
var running := false
var look_at := 0               # the next tick it looks about, standing there
var look_dir := Vector2.ZERO
var look_n := 0
var roam: Variant = null       # free to roam: where it's off to...
var roam_until := 0            # ...or how long it stays there
var ahead: Variant = null      # leading the way: where it waits for them...
var ahead_at := 0              # ...looked at again at this tick
var leave_be := 0              # 3D: no going back for anyone in a bubble till this tick (it couldn't get to them)
var coin: Variant = null       # 3D: the coin it's after (Collector)...
var coin_at := 0               # ...another look for one at this tick...
var skip := {}                 # ...and the ones it couldn't get to (instance id -> the tick it may try again)
# the way it's going on an island (BotWalk, MapNav)
var path := PackedInt64Array()
var i := 0
var goal_id := -1
var replan_at := 0
var direct := false            # nothing between it and where it's going
var check_at := 0
var doing := ""                # (for the benches: what it's up to)
var board: Entity = null       # the moving platform it's jumping onto
var far_from := -1    # the tick it got too far off...
var far_best := 0.0   # ...and how far that was
var off_at := -99     # the tick it hopped off someone's head (3D)...
var off_way := Vector2.ZERO
var boat := {}                # 3D: the moving platform it's jumping onto
var hop_at := 0               # ...since when...
var hop_how := {}             # ...and how (BotRun.pick_deck)
var off_key := Vector2i(-1, -1)  # off the end of the ledge it's on at a run: worked out for this hop (BotRun._runs_off)...
var off_ok := false              # ...it comes down somewhere good
var off_land := Vector2.ZERO     # ...here
var back_until := 0              # backing off from an edge for a run at a wide gap, till this tick
var prey: Object = null         # the enemy it's jumping on (BotRun.pounce)
var pressing := 0              # ticks it's held Jump standing on the ground (BotBrain._fresh)
var up_at := -1000             # up on someone since this tick...
var lifted := false            # ...picked up by them, not just landed there
var chase := false              # the jump it's in the middle of is one after something
var off_id := -1               # on a moving platform: where to hop off
var was_at := Vector3.ZERO     # getting anywhere?
var was_tick := 0
var still := 0                 # ticks it's been trying and not getting anywhere...
var dodge_until := 0           # ...so sideways a moment...
var dodge_dir := Vector2.ZERO
var shuts := 0                 # ...and ways it's given up on since it last got anywhere
var near := PackedInt32Array()  # which of BotWalk.dangers are anywhere near it...
var near_n := -1                # ...out of this many...
var near_at := 0                # ...to look again at this tick
# the way it's going in a level (BotRun, BotNav)
var plan := {}                 # the jump it's making: how it was worked out
var safe_at := 0
var wait_since := -1000        # waiting for a trap to go down, since this tick
var wait_from := -1000         # waiting for someone to get out of the way, since this tick


## A number from 0 up to (not with) n, the same every time for this bot, tick and `salt`.
static func pick(slot: int, tick: int, n: int, salt := 0) -> int:
	return absi(hash([slot, tick, salt])) % maxi(n, 1)


static func chance(slot: int, tick: int, salt := 0) -> float:
	return float(pick(slot, tick, 1000, salt)) / 1000.0


## How many ticks it takes to notice they've moved off: a pro hardly any, a clumsy one most of a second.
static func reaction(slot: int, skill: int, tick: int) -> int:
	return 3 + (9 - skill) * 3 + pick(slot, tick, 6 + (9 - skill) * 2, 7)


## Who a bot goes with, out of `people` (those there are to follow, in slot order; each with .slot): null with nobody
## to follow. `at` tells where one is, `me` where the bot is. `order`: which of the bots it is, so they share out.
func choose(people: Array, follow: int, owners: int, order: int, me: Variant, at: Callable, tick: int) -> Object:
	if people.is_empty():
		return null
	if follow >= PICK:
		for q: Object in people:
			if int(q.get("slot")) == follow - PICK:
				return q
	var mine: Array = people
	if follow != NEAREST and owners != 0 and people.size() > 1:
		mine = people.filter(func(q: Object) -> bool: return owners & (1 << int(q.get("slot"))) != 0)
		if mine.is_empty():
			mine = people
	if follow != NEAREST and follow != NOBODY:
		return mine[order % mine.size()]
	# the nearest; but it stays with who it's with till someone's a good bit nearer
	var best: Object = null
	var best_d := INF
	for q: Object in mine:
		var d: float = at.call(q).distance_to(me) * (0.7 if int(q.get("slot")) == lead else 1.0)
		if d < best_d:
			best_d = d
			best = q
	if int(best.get("slot")) != lead:
		lead_at = tick
	return best
