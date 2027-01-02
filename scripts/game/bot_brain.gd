class_name BotBrain

## AI players, for playing alone or filling out a group. A bot is an ordinary
## roster entry whose device is DEVICE or above (Net.add_bot, offline only): the
## World and the map ask think() / think_map() for its input each tick, as packed
## (move x, move y, buttons), and it plays through the same InputFrames as any
## controller, by the same rules: it gets stacked on, carried and thrown.
## In a level a bot trails the first human (a bubble included: it comes and pops
## you), jumps walls, gaps and hazards, spins or stomps enemies, and warps to you if
## it's stuck or left behind. It's a teammate too:
##   a lift ......... push against something you can't clear, and it picks you up and throws you: high at a wall, long over a
##                    gap, whichever lands somewhere safe (_throw_high)
##   plates ......... it holds down a pressure plate near you, and flips levers
##   synced pounds .. you pound, it pounds with you (quake slabs, the Sky Dragon)
##   bosses ......... it jumps on them and pounds
## and it has some fun: stand around and it hops, spins or climbs on your head; it
## cheers at the goal. In PvP minigames it goes for the nearest player, and it knows every
## minigame's rules (_minigame): coins, the hill, dodging disasters, climbing from the lava,
## crumbling floors, painting, waves, laser tag, racing, rugby, dodgeball and hot potato.
## On the map it walks along.
## Players can redirect it on top of all that (signals()): a bot answers to its owner
## (or anyone, if it's public), and never to the other side (obeys). The commands are WheelInput.BOT_KINDS:
## attack, come, wait, stack (one more, or everyone), throw, fetch coins, lead on, copy, dance (take_command).
## Each bot has its own settings on the lobby's Bots page. Its skill (1-9) is how GOOD
## it is: 1 is clumsy (slow to notice things, walks into pits), 7 and up dodges what's
## coming. Its traits are what it CARES about, in any mix (TRAITS): Helper, Protector,
## Hunter, Speedrunner, Collector, Clown and Rival (it fights you: the humans first in
## Battle; in a level it needs the PvP rule on, since attacks can't land otherwise).
## It reads only the simulation (and never presses what enters a level on the map).

const Nav := preload("res://scripts/game/bot_nav.gd")
const DEVICE := 1000            # devices from here up are bots
const FOLLOW_GAP := 70.0        # px behind the leader...
const FOLLOW_STEP := 46.0       # ...and this much further per bot, so they spread into a line
const CLOSE_ENOUGH := 34.0
const ON_THE_SPOT := 12.0       # (standing on a plate means on it)
const SIGNAL_BUTTONS := InputFrame.SIG_ATTACK | InputFrame.SIG_STACK | InputFrame.SIG_THROW
const ROLL_FROM := 7            # at this skill and up, bots roll to get places
const CATCH_UP_FROM := 5        # ...and at this skill they do when they've been left behind (a rookie just runs)
const ROLL_TAP := 9             # ticks between taps to keep a roll going
const RUN_FROM := 180.0         # further behind than this, run
const JUMP_HOLD := 16           # ticks a bot holds Jump (a full jump)
const SPIN_REACH := 80.0
const STUCK_TIME := 3.0         # s without getting anywhere: warp too
const CHECK_TICKS := 30         # how often it checks it's getting anywhere
const LIFT_TIME := 0.7          # the leader pushing against something this long: time for a lift
const LIFT_REACH := 500.0       # how far a bot comes for a lift
const LIFT_GIVE_UP := 4.0
const PLATE_REACH := 800.0      # switches this close to the leader get seen to...
const PLATE_LEASH := 1000.0     # ...and held until the leader's this far away
const IDLE_TIME := 3.0          # the leader standing around this long: time for some fun
const NO_PLAN := Vector3(0.0, 0.0, -1.0)
const ORDER_TIME := 8.0         # how long an Attack (or Stack) signal lasts
const ORDER_TIMES := {"here": 4.0, "wait": 600.0, "coins": 25.0, "lead": 40.0, "copy": 15.0, "dance": 7.0}
## Orders that are just a way of being for a while: what it cares about meanwhile, on top of its usual self less WILFUL.
const SOFT := {"here": CLOSE | WARPS, "coins": COLLECTOR, "lead": GUIDE}
const WILFUL := SPEEDRUNNER | GUIDE | ROAMER | ROOMY | HUNTER | COLLECTOR | CLOWN | CLOSE | SLEEPY | PLAYFUL | DANCER
const HERE_FAR := 12.0          # tiles: told to come from further off than this, it warps
const WAIT_LEASH := 45.0        # tiles: in a level, left this far behind it comes along, and waits there
const SIGNAL_SHOW := 1.2        # the bubble over someone's head after a signal
const DODGE_FROM := 7           # at this skill and up, it dodges what's coming...
## What a bot cares about (a bitmask on the roster entry: bot_traits).
const HELPER := 1      # lifts, plates and levers, synced pounds
const PROTECTOR := 2   # goes for enemies near the players
const HUNTER := 4      # goes for enemies anywhere near it
const SPEEDRUNNER := 8 # heads for the goal, not you
const COLLECTOR := 16  # goes for coins near it
const CLOWN := 32      # hops, spins, climbs on your head
const RIVAL := 64      # fights you
const WARPS := 128     # warps to you when left behind (bot_warp tiles) or stuck
const DANCER := 256    # dances when it has nothing to do, and soon: it stands and grooves instead of fidgeting
const CAUTIOUS := 512  # always watching for trouble: dodges what's coming at any skill
const DAREDEVIL := 1024  # rolls and boosts its way about even when it's not very good
const AGGRESSIVE := 2048  # fights anyone not on its team (PvP on), even in a minigame (the game first)
const ROAMER := 4096     # free to wander about near you instead of standing by you
const GUIDE := 1 << 13   # goes on ahead towards the goal, and waits for you
const CLOSE := 1 << 14   # keeps right by you...
const ROOMY := 1 << 15   # ...or well out of your way
const SERIOUS := 1 << 22 # no messing about: no dancing, no tag, no goofing around
const LIFESAVER := 1 << 23    # comes for anyone in a bubble, from a long way off
const GENEROUS := 1 << 24     # leaves every power-up to the people
const FEARLESS := 1 << 25     # goes for whatever's near it, and never hangs back from a boss
const TIMID := 1 << 26        # leaves the fighting to others, and keeps behind you
const GRUDGE := 1 << 27       # party games: after whoever got it last
const SPORT := 1 << 28        # party games: never after whoever's losing
const COMPETITIVE := 1 << 29  # party games: plays better than it does the rest of the time
const PLAYFUL := 1 << 30      # tag, mostly
const SHOWOFF := 1 << 31      # look what it can do
const COPYCAT := 1 << 32      # does whatever you do
const BOUNCY := 1 << 33       # hops along
const SLEEPY := 1 << 34       # sits down as soon as it can
const CHATTY := 1 << 35       # bubbles over its head all the time...
const QUIET := 1 << 36        # ...or never
const SHY := 1 << 37          # joins in, but never starts anything
const FAN := 1 << 38          # cheers you on
const IMPATIENT := 1 << 39    # can't stand about
const SPOTTER := 1 << 40      # points out what you've walked past
const FOLLOW_AT := 16    # who it goes with is kept in the traits too, from this bit up (BotMind.AUTO, NEAREST, NOBODY, PICK + a slot)
const FOLLOW_BITS := 63
const DEFAULT_TRAITS := HELPER | PROTECTOR | CLOWN | WARPS | DANCER
const TRAITS := [[HELPER, "Helper"], [PROTECTOR, "Protector"], [GUIDE, "Leads the way"], [COLLECTOR, "Collector"],
	[HUNTER, "Hunter"], [CAUTIOUS, "Cautious"], [RIVAL, "Rival"], [AGGRESSIVE, "Aggressive"],
	[CLOWN, "Clown"], [DANCER, "Dancer"], [SERIOUS, "Serious"], [DAREDEVIL, "Daredevil"],
	[LIFESAVER, "Lifesaver"], [GENEROUS, "Generous"], [SPOTTER, "Treasure spotter"], [FEARLESS, "Fearless"], [TIMID, "Scaredy-cat"],
	[GRUDGE, "Holds a grudge"], [SPORT, "Good sport"], [COMPETITIVE, "Competitive"], [PLAYFUL, "Playful"], [SHOWOFF, "Show-off"],
	[COPYCAT, "Copycat"], [BOUNCY, "Bouncy"], [SLEEPY, "Sleepy"], [CHATTY, "Chatty"], [QUIET, "Quiet"], [SHY, "Shy"], [FAN, "Your biggest fan"],
	[IMPATIENT, "Impatient"],
	[WARPS, "Warps to you"], [SPEEDRUNNER, "Speedrunner"], [CLOSE, "Sticks close"], [ROOMY, "Gives you room"], [ROAMER, "Free roaming"]]
## The Bots page shows them a few at a time...
const GROUPS := {"Helping": [HELPER, PROTECTOR, LIFESAVER, GUIDE, COLLECTOR, GENEROUS, SPOTTER],
	"Fighting": [HUNTER, FEARLESS, CAUTIOUS, TIMID, RIVAL, AGGRESSIVE, COMPETITIVE, SPORT, GRUDGE],
	"Fun": [CLOWN, DANCER, PLAYFUL, COPYCAT, SHOWOFF, DAREDEVIL],
	"Moods": [SERIOUS, FAN, CHATTY, QUIET, SHY, SLEEPY, IMPATIENT],
	"Moving": [WARPS, SPEEDRUNNER, BOUNCY, CLOSE, ROOMY, ROAMER]}
## ...each with its sign and colour (MenuGlyph).
const SIGNS := {HELPER: ["helper", Color("#8fe08a")], PROTECTOR: ["brave", Color("#7fb4ff")], GUIDE: ["guide", Color("#ffd23a")],
	COLLECTOR: ["coin", Color("#ffc93a")], HUNTER: ["bounty", Color("#ff9a5a")], CAUTIOUS: ["eye", Color("#6fd6d0")],
	RIVAL: ["swords", Color("#ff7d8e")], AGGRESSIVE: ["angry", Color("#ff6a5a")], CLOWN: ["clown", Color("#ff8fc8")],
	DANCER: ["note", Color("#c9a0ff")], SERIOUS: ["calm", Color("#a9bcd6")], DAREDEVIL: ["flame", Color("#ff8a3a")], WARPS: ["warp", Color("#a08aff")],
	SPEEDRUNNER: ["zoom", Color("#ffe04a")], CLOSE: ["close", Color("#ff9ab0")], ROOMY: ["apart", Color("#9ad0ff")],
	ROAMER: ["compass", Color("#7fe0b0")],
	LIFESAVER: ["ring", Color("#ff8a80")], GENEROUS: ["gift", Color("#ff9ac8")], SPOTTER: ["spyglass", Color("#ffd27a")],
	FEARLESS: ["fist", Color("#ffa24a")], TIMID: ["worried", Color("#a8d8ff")], GRUDGE: ["storm", Color("#b6a4ff")],
	SPORT: ["thumb", Color("#8fe0a0")], COMPETITIVE: ["trophy", Color("#ffd23a")], PLAYFUL: ["ball", Color("#ff9a6a")],
	SHOWOFF: ["star", Color("#ffe04a")], COPYCAT: ["copy", Color("#9fd0ff")], BOUNCY: ["spring", Color("#8fe8d0")],
	SLEEPY: ["zzz", Color("#a9b4ff")], CHATTY: ["chat", Color("#7fd8ff")], QUIET: ["hush", Color("#b8c0d8")],
	SHY: ["blush", Color("#ffb0b8")], FAN: ["heart", Color("#ff7da8")], IMPATIENT: ["clock", Color("#ffb45a")]}
## Only one of each of these at a time: turning one on turns the others off.
const EITHER := [[CLOSE, ROOMY, ROAMER], [GUIDE, SPEEDRUNNER], [CLOWN, SERIOUS], [DANCER, SERIOUS], [PLAYFUL, SERIOUS], [SHOWOFF, SERIOUS],
	[COPYCAT, SERIOUS], [BOUNCY, SERIOUS], [SLEEPY, SERIOUS], [IMPATIENT, SERIOUS], [CHATTY, QUIET], [SHY, SHOWOFF], [SLEEPY, IMPATIENT],
	[FEARLESS, TIMID], [TIMID, HUNTER], [TIMID, PROTECTOR], [TIMID, RIVAL], [TIMID, AGGRESSIVE]]
## Its toggles alone, without who it follows.
const ONLY_TRAITS := ~(FOLLOW_BITS << FOLLOW_AT)
## Words the search finds them by, besides their own.
const ALSO := {HELPER: "lift throw carry", PROTECTOR: "guard bodyguard defend", GUIDE: "lead guide goal", COLLECTOR: "coins money", HUNTER: "enemies attack",
	CAUTIOUS: "careful dodge safe", RIVAL: "pvp enemy", AGGRESSIVE: "pvp fight brawler", CLOWN: "goofy funny silly", DANCER: "dance music",
	SERIOUS: "boring calm business", DAREDEVIL: "roll boost", WARPS: "teleport", SPEEDRUNNER: "fast race run", CLOSE: "near beside", ROOMY: "space far back",
	ROAMER: "wander explore free", LIFESAVER: "rescue bubble save", GENEROUS: "share kind nice", SPOTTER: "crown secret find hidden coins seeds",
	FEARLESS: "brave boss", TIMID: "scared coward afraid", GRUDGE: "revenge angry", SPORT: "fair kind nice", COMPETITIVE: "win tryhard", PLAYFUL: "tag games",
	SHOWOFF: "tricks flashy", COPYCAT: "mimic copy", BOUNCY: "jump hop", SLEEPY: "sit lazy tired", CHATTY: "talk bubbles", QUIET: "silent",
	SHY: "bashful", FAN: "cheer love supporter", IMPATIENT: "restless bored"}


## Who a bot with these traits goes with (BotMind.AUTO...), and the traits with that changed.
static func follow_of(traits: int) -> int:
	return (traits >> FOLLOW_AT) & FOLLOW_BITS


static func with_follow(traits: int, follow: int) -> int:
	return (traits & ~(FOLLOW_BITS << FOLLOW_AT)) | (clampi(follow, 0, FOLLOW_BITS) << FOLLOW_AT)


## ...when players have changed places (slot -> new slot; someone gone isn't in it: back to its managers).
static func moved_follow(traits: int, remap: Dictionary) -> int:
	var f := follow_of(traits)
	if f < BotMind.PICK:
		return traits
	var s: int = f - BotMind.PICK
	return with_follow(traits, BotMind.PICK + int(remap[s]) if remap.has(s) else BotMind.AUTO)


## What each toggle does (the Bots page says it under its name).
const TRAIT_HELP := {HELPER: "Lifts you over walls, holds plates and levers, pounds with you.",
	PROTECTOR: "Fights whatever's coming for you, Rival bots too.",
	GUIDE: "Goes on ahead towards the goal, and waits for you to catch up.",
	COLLECTOR: "Goes after the coins near it.",
	HUNTER: "Goes out hunting enemies on its own.",
	CAUTIOUS: "Always watching for danger: it dodges, even at a low skill.",
	RIVAL: "Fights whoever manages it, in minigames too.",
	AGGRESSIVE: "Fights anyone not on its team, minigames too.",
	CLOWN: "Goofs around: tag, hops, spins, and getting up on your head.",
	DANCER: "Dances whenever it can, and joins in when you do.",
	SERIOUS: "All business: no dancing, no tag, no messing about.",
	DAREDEVIL: "Rolls and boosts its way about, even at a low skill.",
	WARPS: "Warps over to you when it's stuck or left far behind.",
	SPEEDRUNNER: "Runs straight for the goal. It doesn't wait for anyone.",
	CLOSE: "Stays right beside you.",
	ROOMY: "Keeps a few steps back, out of your way.",
	ROAMER: "Wanders about near you and has a look around.",
	LIFESAVER: "Somebody's in a bubble? It's on its way, however far off.",
	GENEROUS: "Leaves every power-up for you, even when you've got one.",
	SPOTTER: "Spots the secrets you've walked past, and points them out.",
	FEARLESS: "Goes for anything that comes near, and never backs off a boss.",
	TIMID: "Leaves the fighting to you, and hides behind you.",
	GRUDGE: "Party games: goes after whoever got it last.",
	SPORT: "Party games: never picks on whoever's losing.",
	COMPETITIVE: "Party games: tries a lot harder than usual.",
	PLAYFUL: "Always up for a game of tag.",
	SHOWOFF: "Look what it can do! Tricks whenever you're watching.",
	COPYCAT: "Does whatever you do: hops, spins, bows, dances.",
	BOUNCY: "Why walk when you can hop?",
	SLEEPY: "Sits down for a nap whenever you stop.",
	CHATTY: "Always has something to say: lots of little bubbles.",
	QUIET: "Keeps its thoughts to itself: no bubbles.",
	SHY: "Joins in with you, but never starts anything itself.",
	FAN: "Cheers you on, and loves everything you do.",
	IMPATIENT: "Can't stand still: come on, let's go!"}


## Traits that match what's been typed in the search: every word of it in its name, what it does, or its group.
static func find_traits(typed: String) -> Array[int]:
	var out: Array[int] = []
	var later: Array[int] = []
	var words := typed.to_lower().split(" ", false)
	for g: String in GROUPS:
		for bit: int in GROUPS[g]:
			var called := trait_name(bit).to_lower()
			var all := "%s %s %s %s" % [called, str(TRAIT_HELP.get(bit, "")).to_lower(), str(ALSO.get(bit, "")), g.to_lower()]
			var fits := not words.is_empty()
			var by_name := fits
			for w in words:
				fits = fits and all.contains(w)
				by_name = by_name and called.contains(w)
			if fits:
				(out if by_name else later).append(bit)
	out.append_array(later)
	return out


## How good it is at a party game: a Competitive one tries harder.
static func game_skill(traits: int, skill: int) -> int:
	return mini(skill + 2, 9) if traits & COMPETITIVE != 0 else skill


static func trait_name(bit: int) -> String:
	for t: Array in TRAITS:
		if int(t[0]) == bit:
			return str(t[1])
	return ""


## Its toggles with `bit` on or off (and whatever can't be on with it off: EITHER).
static func switched(traits: int, bit: int, on: bool) -> int:
	if not on:
		return traits & ~bit
	for group: Array in EITHER:
		if group.has(bit):
			for other: int in group:
				traits &= ~other
	return traits | bit


## What a bot with these toggles is like, in a word or two: "Goofy Bodyguard", "Daring Guide".
static func title_of(traits: int) -> String:
	var what := "Buddy"
	for t: Array in [[RIVAL, "Rival"], [AGGRESSIVE, "Brawler"], [SPEEDRUNNER, "Speedrunner"], [GUIDE, "Guide"], [HUNTER, "Hunter"],
			[LIFESAVER, "Lifesaver"], [SPOTTER, "Explorer"], [PROTECTOR, "Bodyguard"], [COLLECTOR, "Collector"], [HELPER, "Helper"], [ROAMER, "Wanderer"],
			[FAN, "Fan"]]:
		if traits & int(t[0]) != 0:
			what = str(t[1])
			break
	for t: Array in [[FEARLESS, "Fearless"], [TIMID, "Timid"], [SLEEPY, "Sleepy"], [SHY, "Shy"], [SHOWOFF, "Flashy"], [BOUNCY, "Bouncy"], [COPYCAT, "Copycat"],
			[PLAYFUL, "Playful"], [IMPATIENT, "Restless"], [COMPETITIVE, "Competitive"], [GRUDGE, "Grumpy"], [CHATTY, "Chatty"], [QUIET, "Quiet"],
			[GENEROUS, "Generous"], [SPORT, "Sporting"], [FAN, "Devoted"], [DAREDEVIL, "Daring"], [CLOWN, "Goofy"], [DANCER, "Groovy"], [SERIOUS, "Serious"], [CAUTIOUS, "Careful"], [CLOSE, "Loyal"], [ROOMY, "Easygoing"],
			[ROAMER, "Curious"]]:
		if traits & int(t[0]) != 0 and not (int(t[0]) == ROAMER and what == "Wanderer"):
			return "%s %s" % [t[1], what]
	return what


## The Bots page's dice: another mix of toggles that makes sense together - something it's good for, something fun, now and
## then a fighter or a way of its own to get about. Who it goes with and whether it warps stay as they are.
static func roll(was: int) -> int:
	var keep := was & (WARPS | (FOLLOW_BITS << FOLLOW_AT))
	var out := was
	for k in 30:
		out = keep
		for n in 1 + int(randf() < 0.55):
			out = switched(out, [HELPER, PROTECTOR, GUIDE, COLLECTOR, LIFESAVER, GENEROUS, SPOTTER].pick_random(), true)
		if randf() < 0.45:
			out = switched(out, [HUNTER, CAUTIOUS, FEARLESS, TIMID, GRUDGE, SPORT, COMPETITIVE].pick_random(), true)
		if randf() < 0.15 and bool(Session.settings.get("pvp", false)):  # (no use without it)
			out = switched(out, [RIVAL, AGGRESSIVE].pick_random(), true)
		for n in 1 + int(randf() < 0.4):
			out = switched(out, [CLOWN, DANCER, DAREDEVIL, PLAYFUL, SHOWOFF, COPYCAT, BOUNCY].pick_random(), true)
		if randf() < 0.75:
			out = switched(out, [SERIOUS, FAN, CHATTY, QUIET, SHY, SLEEPY, IMPATIENT].pick_random(), true)
		if randf() < 0.55:
			out = switched(out, [CLOSE, ROOMY, ROAMER, ROAMER].pick_random(), true)
		if randf() < 0.1:
			out = switched(out, SPEEDRUNNER, true)
		if title_of(out) != title_of(was):
			break  # (you can see it's someone new)
	return out


const WARP_DEFAULT := 17        # tiles from the leader a bot warps at (the Bots page's slider)...
const WARP_MIN := 5
const WARP_MAX := 40
const MAP_TILES := 0.8          # ...and map units per one of those tiles
const HUNT_REACH := 600.0
const COIN_REACH := 320.0
const DODGE_REACH := 120.0
const GUARD_REACH := 320.0
const MAP_ATTACK_REACH := 12.0   # how far off a bot goes for an enemy on the map...
const MAP_GUARD_REACH := 6.0     # ...and a Protector, around you
const MAP_FOLLOW := 2.4         # map units behind the leader, and per bot after that
const MAP_THROW_WAIT := 0.2     # s between picking someone up and throwing them
const MAP_CHEST_REACH := 24.0   # how far from the signaller bots go for a chest


static func is_bot(device: int) -> bool:
	return device >= DEVICE


## The moves a bot makes itself - warping to someone, climbing on, turning to throw - come in its input
## (InputFrame.BOT_MOVES), so they land on the same tick on every machine: online only the host thinks
## for the bots (Net.bot_reader) and sends what they do like anyone's presses. Call right after the
## bot's input is in, before anyone moves.
static func act(p: Player, w: World) -> void:
	if not p.input.is_held(InputFrame.BOT_WARP):
		return
	var about := roundi(p.input.move_x * 127.0)
	p.input.move_x = 0.0
	if p.input.is_held(InputFrame.BOT_CLIMB):  # (both: InputFrame.BOT_SAYS, a bubble over its head)
		BotPal.show(p, about)
		return
	var lead := w._player(about)
	if lead == null or lead == p or lead.dead or p.dead or p.is_warping():
		return
	p.place(_by(w, lead), false)
	Vfx.sound(&"tp_join", p.position, p.color, 1.0, p.facing)
	Achievements.add("bot_warps")


## Where a bot that warps to someone comes out: behind them (else in front), on ground with room for it, never inside a
## wall or over a pit. They're in the air: by where they last stood, if that's near. (Only from what every machine has.)
static func _by(w: World, lead: Player) -> Vector2:
	var at := lead.position
	if not lead.grounded and lead.last_ground != Vector2.ZERO and lead.last_ground.distance_to(at) < 6.0 * Level.TILE:
		at = lead.last_ground
	for dx: float in [-40.0, 40.0, -76.0, 76.0]:
		var x := at.x + dx * lead.facing
		var y := w.level.surface_y(x, at.y + Tuning.FEET_Y)
		if not is_finite(y) or absf(y - at.y - Tuning.FEET_Y) > 50.0 or not w.level.can_stand_at(Vector2(x, y + 4.0)):
			continue
		var c := Level.cell_of(Vector2(x, y - 8.0))
		if "^~".contains(w.level.ch_str(c.x, c.y)):
			continue
		var spot := Vector2(x, y - Tuning.FEET_Y - 8.0)
		if w._free_spot(spot) == spot:
			return spot
	return w._free_spot(at)  # (on a moving platform, or just a post: right where they are)


## act() on the world map.
static func act_map(p: MapPlayer, map: Node) -> void:
	if p.input.held & InputFrame.BOT_MOVES == 0 or p.input.held & InputFrame.BOT_MOVES == InputFrame.BOT_DRIVE:
		return
	var about := roundi(p.input.move_x * 127.0)
	var aim := p.input.move_x * PI
	p.input.move_x = 0.0
	if p.input.is_held(InputFrame.BOT_AIM):
		p.face_dir = Vector3(DetMath.sin(aim), 0.0, DetMath.cos(aim))  # (MapStacking throws the way you face)
		return
	if p.input.held & InputFrame.BOT_SAYS == InputFrame.BOT_SAYS:
		BotPal.show(p, about)
		return
	var lead: MapPlayer = null
	for q: MapPlayer in map.players:
		if q.slot == about and q != p:
			lead = q
	if lead == null:
		return
	if p.input.is_held(InputFrame.BOT_WARP):
		p.global_position = _beside(p, map, lead)
		p.velocity = Vector3.ZERO
		Vfx.sound(&"tp_join", p.global_position, p.color, 1.0, p.facing)
		Achievements.add("bot_warps")
	elif p.input.is_held(InputFrame.BOT_CLIMB) and p.carrier == null and p.carried == null and not _down(lead) and not _down(p):
		MapStacking.attach(p, MapStacking.top_of(lead), MapStacking.CLIMB_TIME)


## Where a bot that warps to someone on an island comes out: by them, each bot in a place of its own, with nobody and
## nothing in it. (Plain sums: every machine makes the move.)
const WARP_ROUND := [Vector2(0.0, 1.2), Vector2(1.2, 0.0), Vector2(-1.2, 0.0), Vector2(0.9, 0.9), Vector2(-0.9, 0.9), Vector2(0.0, -1.2), Vector2(0.9, -0.9), Vector2(-0.9, -0.9)]


static func _beside(p: MapPlayer, map: Node, lead: MapPlayer) -> Vector3:
	var md: MapData = map.map
	var from := lead.global_position
	for ring in 2:
		for k in 8:
			var o: Vector2 = WARP_ROUND[(k + p.slot) % 8] * (1.0 + 0.7 * ring)
			var at := from + Vector3(o.x, 0.0, o.y)
			var c := md.cell_of(at)
			if not md.has_land(c.x, c.y):
				continue
			var y := md.surface_y(at)
			if absf(y + MapPlayer.FEET - from.y) > 1.5 or map.collide == null or not map.collide.clear_at(at.x, y + 0.1, at.z, 1.0):
				continue
			var free := true
			for q: MapPlayer in map.players:
				if q != p and absf(q.global_position.x - at.x) < 0.7 and absf(q.global_position.z - at.z) < 0.7:
					free = false
					break
			if free:
				return md.safe_spot(Vector3(at.x, y + MapPlayer.FEET, at.z), p.slot, 0.2)
	return md.safe_spot(from, p.slot, 0.1)  # (no room round them - a bridge, a moving platform: right where they are)


## A level in 3D ends for everyone at its goal: that's for the people to do, as long as there are any.
static func leaves_goal(p: MapPlayer, map: Node) -> bool:
	if not is_bot(int(map._devices.get(p.slot, 0))):
		return false
	for q: MapPlayer in map.players:
		if not q.out and not is_bot(int(map._devices.get(q.slot, 0))):
			return true
	return false


## Crowns, green coins, seeds, scrolls, hidden hats, golden sprouts and hearts are for the people to find: a bot goes right
## by one (it points it out: BotPal) as long as there's anyone there to take it. Thrown at one, though, it fetches it: that
## was their doing. (Like everything that changes the game, only from what every machine has.)
static func leaves(p: Player, w: World) -> bool:
	if p.thrown or w.minigame != null or not is_bot(int(w._devices.get(p.slot, 0))):
		return false
	for q in w.players:
		if not q.out and not is_bot(int(w._devices.get(q.slot, 0))):
			return true
	return false


## ...and a power-up, as long as someone by it hasn't got one.
static func leaves_power(p: Player, w: World) -> bool:
	if not leaves(p, w):
		return false
	for q in w.players:
		if not q.out and not q.dead and (q.powers.is_empty() or p.bot_traits & GENEROUS != 0) and q.position.distance_to(p.position) < 12.0 * Level.TILE \
				and not is_bot(int(w._devices.get(q.slot, 0))):
			return true
	return false


## Who gets what `p` has just touched (`left`: it's something bots leave for the people): `p`, or - a bot with a person
## on its stack - them: they ride too high to touch it. Null: it stays where it is. In levels and on islands alike.
static func finder(p, on: Node, left: bool):
	if is_bot(int(on._devices.get(p.slot, 0))) and (p.carrier != null or p.carried != null) and on.get("game" if p is MapPlayer else "minigame") == null:
		var r = StackSync.person(p, on._devices)
		if r != null:
			return r.twin_of if r.twin_of != null else r
	return null if left else p


## Coins `p` picks up: theirs who sent it for some, if it's out fetching.
static func fetched(p, on: Node):
	if p.bot_order != "coins" or p.bot_for < 0:
		return p
	for q in on.players:
		if q.slot == p.bot_for and not q.out:
			return q
	return p


## The same on an island, and in the 3D parts of levels.
static func leaves_on(p: MapPlayer, map: Node) -> bool:
	return not p.thrown and map.get("game") == null and leaves_goal(p, map)


static func leaves_power_on(p: MapPlayer, map: Node) -> bool:
	if not leaves_on(p, map):
		return false
	for q: MapPlayer in map.players:
		if not q.out and not q.bubble and (q.powers.is_empty() or p.bot_traits & GENEROUS != 0) and q.global_position.distance_to(p.global_position) < 12.0 * MAP_TILES \
				and not is_bot(int(map._devices.get(q.slot, 0))):
			return true
	return false


static func skill_name(skill: int) -> String:
	return ["Clumsy", "Clumsy", "Rookie", "Rookie", "Decent", "Good", "Good", "Expert", "Pro"][clampi(skill, 1, 9) - 1]


## Bot signals: a player's button presses become orders for the bots that answer to them.
static func signals(w: World, dt: float) -> void:
	for b in w.players:
		b.signal_t = maxf(b.signal_t - dt, 0.0)
		b.bot_order_t = maxf(b.bot_order_t - dt, 0.0)
		if b.bot_order == "stack" and b.carrier != null and b.stack_sync > StackSync.FULL / 4:
			b.bot_order_t = maxf(b.bot_order_t, 3.0)  # (moving as one: it stays on for as long as that lasts)
		if b.bot_order_t == 0.0 and b.bot_order != "":
			b.bot_order = ""
			if b.bot_plan == "perch":
				b.bot_plan = ""
	_keep_orders(w.players)
	for p in w.players:
		if p.dead or is_bot(int(w._devices.get(p.slot, 0))):
			continue
		var kind := asked(p.input)
		if kind != "":
			_signal(p, kind)
			take_command(p, kind, _bots_of(p, w), _nearest_free(p, w), w)


## The command `f` gives ("" none): off the wheel, or a signal's own key.
static func asked(f: InputFrame) -> String:
	if f.command > 0:
		return WheelInput.BOT_KINDS[mini(f.command, WheelInput.BOT_KINDS.size()) - 1]
	if f.pressed & SIGNAL_BUTTONS != 0:
		for kind: String in WheelInput.BOT_BITS:
			if f.just(int(WheelInput.BOT_BITS[kind])):
				return kind
	return ""


## Orders that can't be done any more are off (whoever gave it is out, or in a bubble: nobody climbs on that), and the
## dancers dance. In levels and on islands, on every machine.
static func _keep_orders(all: Array) -> void:
	if bool(Session.rule("team_stack")):  # (turned on, or a side changed, while they were stacked)
		for p in all:
			if p.carrier != null and not Session.may_stack(p.slot, p.carrier.slot):
				if p is Player:
					Stacking.detach(p, Vector2(0.0, -420.0))
				else:
					MapStacking.dismount(p, Vector3.ZERO)
	for b in all:
		if b.bot_order == "dance" and b.dance == "" and b.bot_order_t > 1.0:
			var with = _in(all, b.bot_for)
			b.start_dance(with.dance if with != null and with.dance != "" else WheelInput.DANCES[b.slot % WheelInput.DANCES.size()])
		if b.bot_order == "stack":
			var on = _in(all, b.bot_from)
			if on == null or _down(on):
				b.bot_order = ""
				b.bot_order_t = 0.0
				if b.bot_plan == "perch":
					b.bot_plan = ""


static func _in(all: Array, slot: int):
	for q in all:
		if q.slot == slot:
			return q
	return null


## Out of it for now: knocked out, or floating in a bubble.
static func _down(p) -> bool:
	return p.out or p.bubble or (p is Player and p.dead)


## `p` tells its `bots` what to do (`free`: the nearest with nobody on it or under it), in a level or on an island (`on`).
static func take_command(p, kind: String, bots: Array, free, on: Node) -> void:
	if bots.is_empty():
		if on.hud != null and on.get("game" if p is MapPlayer else "minigame") == null:
			on.hud.flash("No bots here take orders from %s" % Session.tag_of(p.slot), 1.6, Hud.portrait(p.color, p.slot), Hud.INFO)
		return
	Achievements.add("bot_signals")
	match kind:
		"stack", "stack_all":
			var up := bots.filter(func(b) -> bool: return b.bot_order == "stack" or b.carrier != null and _bottom(b) == _bottom(p))
			var more := bots.filter(func(b) -> bool: return b.carrier == null and b.carried == null and b.bot_order != "stack" and Session.may_stack(b.slot, p.slot)) if kind == "stack_all" \
				else ([free] if free != null and Session.may_stack(free.slot, p.slot) else [])
			for b in more:  # one more each time (the ones up already stay), or the lot...
				_give(b, p, "stack", ORDER_TIME * 2.0)
				if b is Player:
					b.bot_plan = "perch"
			for b in up:  # ...and once they're all on, everyone hops off
				if not more.is_empty():
					b.bot_order = "stack"
					b.bot_order_t = maxf(b.bot_order_t, ORDER_TIME * 2.0)
					b.bot_from = p.slot
				else:
					b.bot_order = ""
					b.bot_plan = "hop_off" if b.carrier != null else ""
		"throw":
			if free == null or not Session.may_stack(free.slot, p.slot):
				return
			_give(free, p, "throw", 0.1)
			if free is MapPlayer:
				_map_lift_plan(free, p, Vector2(p.input.move_x, p.input.move_y).length() < 0.3)
				return
			free.bot_plan = "lift"
			free.bot_wait = 0.0
			free.bot_dir = signf(p.input.move_x) if absf(p.input.move_x) > 0.3 else float(p.facing)
			free.bot_high = p.input.move_y < -0.5
		_:
			for b in bots:
				_give(b, p, kind, float(ORDER_TIMES.get(kind, ORDER_TIME)))
				b.bot_plan = ""
				# (up on someone, it gets down to do it - but on your own stack, what can be done up there is)
				if b.carrier != null and (_bottom(b) != _bottom(p) or kind in ["wait", "coins", "lead"]):
					b.bot_plan = "hop_off"


static func _bottom(p):
	while p.carrier != null:
		p = p.carrier
	return p


static func _signal(p: Player, kind: String) -> void:
	p.signal_kind = kind
	p.signal_t = SIGNAL_SHOW
	Sfx.play(&"ui_move", p.position, 1.3)


static func _give(b, from, order: String, seconds: float) -> void:
	b.bot_order = order
	b.bot_order_t = seconds
	b.bot_from = from.slot
	b.bot_for = from.slot
	b.signal_kind = order
	b.signal_t = SIGNAL_SHOW


## Is this player one of a bot's owners? They're a bit per slot; none at all is a
## public bot, anyone's. Owners manage a bot and signal it. Who it fights is its team.
static func answers_to(owners: int, slot: int) -> bool:
	return owners == 0 or owners & (1 << slot) != 0


## Does bot `b` do what the player in seat `slot` says? One of theirs, or anyone's (answers_to) - and not on the other
## side: another team's, one you're up against in a fighting game, or, with PvP on, a public bot that's out to get you.
static func obeys(b, slot: int, fighting: bool, mg: Minigame) -> bool:
	if not answers_to(b.bot_owners, slot):
		return false
	if mg != null and mg.team_game():
		return Minigame.team_of(b.slot) == Minigame.team_of(slot)
	var side := Session.team_of(b.slot) if Session.teams_on() else 0
	var ours := side != 0 and side == Session.team_of(slot)
	if side != 0 and not ours and fighting or mg != null and mg.pvp() and not ours:
		return false
	return ours or not fighting or b.bot_owners != 0 or b.bot_traits & (RIVAL | AGGRESSIVE) == 0


## The bots that take orders from `p`: its own and the public ones.
static func _bots_of(p: Player, w: World) -> Array:
	var out: Array = []
	for b in w.players:
		if b != p and is_bot(int(w._devices.get(b.slot, 0))) and not b.dead and obeys(b, p.slot, Pvp.on(w), w.minigame):
			out.append(b)
	return out


static func _nearest_free(p: Player, w: World) -> Player:
	var best: Player = null
	for b: Player in _bots_of(p, w):
		if b.carrier == null and b.carried == null and b.bot_order != "stack" \
				and (best == null or b.position.distance_to(p.position) < best.position.distance_to(p.position)):
			best = b
	return best


## What every bot looks up alike, worked out once a tick and shared (it only reads the level as it is this
## tick, so each bot decides exactly as if it had looked for itself): the people and the bots (in the
## players' order), each bot's place in line, and the coins sorted along x.
static var _lv_key := 0              # (goes up each time it's all worked out again)
static var _lv_of: Array[int] = [0, -1, -1, -1, -1]  # ...for this level, tick, frame, number of players and of things
static var _lv_watched := -1         # the tick BotRun.watch() was last done on
static var _lv_people: Array[Player] = []
static var _lv_bots: Array[Player] = []
static var _lv_there: Array[Player] = []     # the people who're still in it
static var _lv_foes: Array[Enemy] = []       # the enemies up and about (not the bosses' helpers off somewhere, asleep)
static var _lv_line := {}           # slot -> how many bots have a lower slot
static var _lv_coins: Array = []    # [x, its place in bot_list("coin"), the coin], sorted by x...
static var _lv_coins_due := true    # ...not gathered yet this tick
static var _lv_standing: Array[Player] = []  # players alive and on their own feet (nobody carrying them)
static var _lv_bubbled: Array[Player] = []   # players floating in a bubble
static var _lv_hurts: Array = []    # ...in pieces, and where they're off to (Entity.bot_hurts)
static var _lv_hazards: Array = []  # the hazards' danger rects this tick (alive ones that aren't enemies)
static var _arena_plan := {}        # the boss plan _arena_boss just made for the boss it picked (_fight_boss uses it)


static func _level_cache(w: World) -> void:
	if _lv_of[1] == w.tick_count and _lv_of[4] == w.entities.size() and _lv_of[3] == w.players.size() and _lv_of[2] == Engine.get_physics_frames() \
			and _lv_of[0] == w.get_instance_id():
		return
	_lv_of[0] = w.get_instance_id()
	_lv_of[1] = w.tick_count
	_lv_of[2] = Engine.get_physics_frames()
	_lv_of[3] = w.players.size()
	_lv_of[4] = w.entities.size()
	_lv_key += 1
	_lv_people.clear()
	_lv_bots.clear()
	_lv_there.clear()
	_lv_standing.clear()
	_lv_bubbled.clear()
	for q in w.players:
		if is_bot(int(w._devices.get(q.slot, 0))):
			_lv_bots.append(q)
		else:
			_lv_people.append(q)
			if not q.out and (not q.dead or q.bubble):
				_lv_there.append(q)
		if not q.dead and q.carrier == null:
			_lv_standing.append(q)
		if q.bubble:
			_lv_bubbled.append(q)
	if _lv_people.is_empty() and not _lv_bots.is_empty():  # (nobody real here: one of them leads - BotCaptain)
		_lv_there.append(BotCaptain.choose(_lv_bots, w.tick_count) as Player)
	_lv_hazards.clear()
	_lv_hurts.clear()
	for e: Entity in w.bot_list("hazard"):
		if e.alive and not e is Enemy:
			_lv_hazards.append(e.bot_hazard())
			if w.players.any(func(q: Player) -> bool: return absf(q.position.x - e.position.x) < 1400.0):
				_lv_hurts.append_array(e.bot_hurts())
	_lv_foes.clear()
	for e: Entity in w.bot_list("enemy"):
		if e.alive and e.active:
			_lv_foes.append(e)
	_lv_line.clear()
	for q in w.players:
		var n := 0
		for b in _lv_bots:
			if b.slot < q.slot:
				n += 1
		_lv_line[q.slot] = n
	_lv_coins_due = true


## A bot's input in a level.
static func think(p: Player, w: World) -> Vector3:
	var m := BotRun.mind(p)
	var tick := w.tick_count
	# (just walking along or standing about: what it pressed a moment ago does for another tick, the bots in turns)
	if tick - m.calm_at == 1 and (tick + p.slot) % 2 != 0 and p.grounded and not p.dead and not p.bubble and p.carrier == null and p.carried == null \
			and p.bot_plan == "" and p.bot_order == "" and w.minigame == null and not p.is_warping() and not p.finished:
		_watch(w)
		return m.last
	m.ticks = clampi(tick - m.thought_at, 1, 2)
	m.thought_at = tick
	_level_cache(w)
	if _lv_people.is_empty() and p.bot_order != "":  # (whoever told it to has gone)
		p.bot_order = ""
	BotBonds.teams(p, w.players, w, Pvp.on(w), tick)
	var care := BotLessons.wary(p) if w.minigame == null else 0.0
	var good := p.bot_skill
	var cares := p.bot_traits
	if care > 0.0:  # (it went down here before: with its wits about it)
		p.bot_skill = BotLessons.skill(p, care)
		p.bot_traits |= CAUTIOUS
	var out := _told(p, w)
	if care > 0.0:
		p.bot_skill = good
		p.bot_traits = cares
	if p.grounded:
		out = BotPal.says(m, tick, BotPal.breaks_off(m, tick, p.dance, out, InputFrame.POUND))  # (a pound does nothing on the ground)
	out = _fresh(out, m, int(out.z) & InputFrame.JUMP != 0 and p.grounded and p.carrier == null and not p._in_water())
	m.last = out
	return out


## _think, doing what it's been told to (SOFT): itself, but caring about that for now.
static func _told(p: Player, w: World) -> Vector3:
	var said := p.bot_order
	if not SOFT.has(said):
		return _think(p, w)
	var to := w._player(p.bot_from)
	if said == "here" and to != null and not to.dead and not to.finished and to.carrier == null and not to.is_warping() and p.carrier == null and p.carried == null \
			and not p.dead and not p.finished and not p.is_warping() and p.mount == "" and p.position.distance_to(to.position) > HERE_FAR * Level.TILE:
		BotRun.forget(BotRun.mind(p))
		return Vector3(to.slot / 127.0, 0.0, InputFrame.BOT_WARP)
	var was := p.bot_traits
	p.bot_traits = with_follow(was & ~WILFUL | int(SOFT[said]), BotMind.PICK + p.bot_from)
	p.bot_order = ""
	var out := _think(p, w)
	p.bot_traits = was
	p.bot_order = said
	return out


## Waiting where it was told to, or dancing: it stands there, and only whacks what comes at it. Copying: whatever they do.
static func _stand(p: Player, w: World, lead: Player) -> Vector3:
	if p.bot_order == "copy":
		var x := lead.input.move_x
		if p.grounded and lead.grounded and x != 0.0 and _edge_ahead(p, w, signf(x)):
			x = 0.0  # (not off an edge they aren't at)
		return Vector3(x, lead.input.move_y, lead.input.held & COPIES)
	var foe := _enemy_near(p.position, w, SPIN_REACH) if p.grounded and p.spin_cd <= 0.0 and not p.input.is_held(InputFrame.SPIN) else null
	return Vector3(0.0, 0.0, InputFrame.SPIN if foe != null else 0)


const COPIES := InputFrame.JUMP | InputFrame.RUN | InputFrame.SPIN | InputFrame.CROUCH | InputFrame.DOWN | InputFrame.POUND


static func _watch(w: World) -> void:
	_level_cache(w)
	if _lv_watched != w.tick_count:
		_lv_watched = w.tick_count
		BotRun.watch(w)
		BotPal.watch(w)
		BotBonds.watch(w.players, _lv_bots, w.tick_count)
		BotLessons.watch(w.level_key, _lv_bots, w)


## A Jump that came to nothing is let go of: pressed while it couldn't jump (the end of a roll, a daze) and held on to,
## it would never be a new press again, and the bot would stand there holding it for ever. `held`: it is, on the ground.
static func _fresh(out: Vector3, m: BotMind, held: bool) -> Vector3:
	m.pressing = m.pressing + 1 if held else 0
	if m.pressing > 12 + 2 * int(BotRun._lag()):  # (online a press takes a while to land)
		m.pressing = 0
		out.z = int(out.z) & ~InputFrame.JUMP
	return out


static func _think(p: Player, w: World) -> Vector3:
	_watch(w)
	BotRun.body(p)
	if p.finished:  # cheering at the goal
		return Vector3(0.0, 0.0, InputFrame.JUMP if (w.tick_count + p.slot * 13) % 50 < 3 else 0)
	if p.dead or p.is_warping():
		return Vector3.ZERO
	if p.carrier != null:  # up on someone: a bot that climbed up for fun hops off once they get going
		var mind := BotRun.mind(p)
		var busy := BotBusy.level(p, w)
		if busy != BotBusy.NOTHING:  # (picked up in the middle of something: it sees that through first)
			return busy
		mind.plan = {}
		if w.tick_count - mind.up_at > 2000 or mind.up_at < 0 or p.bot_order != "":
			mind.up_at = w.tick_count
			mind.lifted = p.head_grace <= 0.0 or p.bot_order != ""  # (picked up, or climbed up: it didn't just land there)
		if BotBonds.riding(p):  # (up there because it wanted to be: in step with them, and off again when it's had enough)
			var under := Stacking.bottom_of(p)
			if not BotBonds.enough(p, under, _trouble(p, w), w.tick_count):
				return StackSync.bot_ride(p)
			if not p.input.is_held(InputFrame.JUMP):
				BotBonds.done(mind, w.tick_count)
				return BotRun.off_head(p, w, _leader(w, p))
		if StackSync.under_person(p, w._devices):  # (someone on its own head brought it up here: it stays under them)
			mind.lifted = true
			p.bot_plan = ""
			return StackSync.bot_ride(p)
		if not mind.lifted and p.bot_plan != "perch" and w.tick_count - mind.up_at > 12 + p.slot * 5 and not p.input.is_held(InputFrame.JUMP) \
				and StackSync.person(p, w._devices) != null:
			return BotRun.off_head(p, w, _leader(w, p))  # (just came down on their head: off again)
		if p.bot_traits & RIVAL != 0 and Pvp.on(w) and not Pvp.allies(p, p.carrier) and not p.carrier.input.is_held(InputFrame.GRAB) and w.tick_count % 8 == 0:
			return Vector3(0.0, 0.0, InputFrame.JUMP)  # (a rival doesn't ride you: off, and back down on your head)
		if StackSync.person(p, w._devices) == null and p.bot_order == "" and not p.input.is_held(InputFrame.JUMP) \
				and _catcher(p.carrier, w) == null and not BotRun.wading(Stacking.bottom_of(p)):
			return BotRun.off_head(p, w, _leader(w, p))  # (landed on another bot: hop off, or they'd both wait forever)
		var fun_over := p.bot_plan == "perch" and p.bot_order == "" and absf(Stacking.bottom_of(p).velocity.x) > 120.0
		if (fun_over or p.bot_plan == "hop_off") and w.tick_count % 8 == 0:
			p.bot_plan = ""
			return Vector3(0.0, 0.0, InputFrame.JUMP)
		return StackSync.bot_ride(p)  # (in step with the bottom)
	if p.bot_mind != null:
		(p.bot_mind as BotMind).up_at = -1
		if p.carried == null:
			(p.bot_mind as BotMind).bank = 0
	if p.thrown:
		return Vector3.ZERO  # in flight: hands off, or it would steer out of a catch
	if w._warp_from != null and is_instance_valid(w._warp_from):
		return _follow_pipe(p, w, w._warp_from)
	var popped := _mate_in_bubble(p, w)
	if popped != null:  # a teammate in a bubble comes first: over to it, and up into it
		return _pop_mate(p, w, popped)
	if w.minigame != null:
		var game := _minigame(p, w)
		if game != NO_PLAN:
			return _skirmish(p, w, _at_skill(p, w, game))
	if w.minigame == null and p.bot_plan in ["", "perch"] and p.bot_order == "" and p.carried == null:
		var big := _arena_boss(p, w)
		if big != null and not (p.bot_traits & RIVAL != 0 and Pvp.on(w)):
			return _fight_boss(p, w, big)
	var rival := p.bot_traits & RIVAL != 0
	var brawler := p.bot_traits & (RIVAL | AGGRESSIVE) != 0
	var pvp_game := w.minigame != null and w.minigame.pvp()
	var fight := pvp_game or (brawler and Pvp.on(w))
	var racing := w.minigame != null and w.minigame.mode == "race"  # (its own race: to the goal, nobody to follow)
	var brawl := _foe_for(p, w) if brawler and not pvp_game else null
	var lead := (brawl if brawl != null else _nearest_rival(p, w, rival)) if fight else (p if racing else _leader(w, p))
	if fight and lead == null:  # everyone's on its team: nobody to fight
		fight = false
		lead = _leader(w, p)
	if not fight and p.bot_from >= 0 and (p.bot_order != "" or p.bot_plan == "lift"):
		var boss_of := w._player(p.bot_from)  # following orders: the one who gave them is who counts
		if boss_of != null and not boss_of.dead:
			lead = boss_of
	if lead == null:
		return Vector3.ZERO
	var on_to := BotBonds.ride(p, lead, w.players, _lv_bots, _trouble(p, w), w.tick_count) as Player if w.minigame == null and not fight and not racing \
		and p.bot_order == "" and p.bot_plan in ["", "perch"] and (p.carried == null or BotBonds.carries(p)) and lead != p and not lead.finished else null
	if on_to != null:  # (up onto a friend: BotBonds)
		p.bot_plan = "perch"
		lead = on_to
	elif p.bot_plan == "" and BotBonds.waits(p, _lv_bots, w.tick_count):
		return Vector3.ZERO  # (someone's getting up on it)
	var captain := lead == p and not racing and not fight and w.minigame == null  # (leading the others: BotCaptain)
	if p.bot_traits & PROTECTOR != 0 and not rival and Pvp.on(w):
		var foe := _rival_near(p, w, lead)
		if foe != null:  # a Rival going after the players: fight it back
			fight = true
			lead = foe
	# (in the middle of a jump it's thought out: whatever drops onto its head, it sees that through first)
	var aloft := not p.grounded and p.bot_plan == "" and p.bot_order == "" and p.bot_mind != null \
		and ((p.bot_mind as BotMind).board != null or not (p.bot_mind as BotMind).plan.is_empty())
	if p.carried != null and p.carried.carried == null and p.bot_plan != "lift" and not aloft:  # (a whole tower isn't a pass)
		var catcher := _catcher(p, w)
		if catcher != null:  # someone's calling for them, hands up: turn and pass
			var dir := signf(catcher.position.x - p.position.x)
			var turned := int(p.facing) == int(dir) and p.grab_cd <= 0.0 and not p.input.is_held(InputFrame.GRAB)
			return Vector3(dir, 0.0, InputFrame.GRAB if turned else 0)
	if p.carried != null and p.bot_plan != "lift":
		var bank: Variant = BotRun.ashore(p, w, StackSync.person(p, w._devices), lead)
		if bank is Vector3:  # (in the water with someone on its head: out of it first)
			return bank
	if p.carried != null and p.bot_plan != "lift" and not aloft:
		var up_there = StackSync.person(p, w._devices)
		if up_there != null:
			if p.grounded and p.bot_mind != null:  # (whatever jump it was on is over: in the air it's theirs to steer)
				(p.bot_mind as BotMind).plan = {}
				(p.bot_mind as BotMind).board = null
			return StackSync.bot_carry(p, up_there)  # a friend up on it: where they point (a bot just gets off)
	if p.bot_order in ["wait", "copy", "dance"] and p.bot_plan == "" and not p._in_water() and not (lead.finished and p.bot_order == "wait") \
			and p.position.distance_to(lead.position) < WAIT_LEASH * Level.TILE:
		p.bot_stuck = 0.0
		BotRun.mind(p).plan = {}
		BotRun.mind(p).board = null
		return _stand(p, w, lead)
	if captain:
		if p.bot_plan == "lift" or (p.bot_plan == "plate" and not BotCaptain.holds(p, w, _lv_bots)):
			p.bot_plan = ""  # (the others see to that for it, if there's enough of them)
		if p.bot_plan == "" and w.tick_count % 20 == 0:
			p.bot_target = _switch_near(p, w, p)
			if BotCaptain.holds(p, w, _lv_bots):
				p.bot_plan = "plate"
		var slab: Variant = BotCaptain.slab(p, w)
		if slab is Vector3:
			return slab
		var hands: Variant = BotCaptain.lift_up(p, w, _lv_bots) if p.bot_plan == "" else null
		if hands is Vector3:
			return hands
	elif not fight and on_to == null:
		_read_the_room(p, w, lead)
	var buttons := 0
	var move_y := 0.0
	var line := _place_in_line(p, w)
	var aim_x := lead.position.x if fight else lead.position.x - lead.facing * (FOLLOW_GAP + FOLLOW_STEP * line)
	var boss := _boss_near(p, w) if not fight else null
	var react := 1 + (9 - p.bot_skill) * 2  # (how often a low-skill bot notices things)
	var target: Enemy = null
	if p.bot_order == "attack":
		target = _enemy_near(lead.position, w, 900.0, p, true)
		if target == null:  # (one each; and then lending a hand)
			target = _enemy_near(lead.position, w, 900.0, p)
		if target == null:
			p.bot_order = ""
	else:
		# (in a race none of what it cares about matters: it races)
		if p.bot_traits & PROTECTOR != 0 and not racing:
			target = _enemy_near(lead.position, w, GUARD_REACH, p, true)  # guarding you (each its own: the rest stay with you)
		if target == null and p.bot_traits & HUNTER != 0 and not racing:
			target = _enemy_near(p.position, w, HUNT_REACH, p, true)  # out hunting
		if target == null and p.bot_traits & FEARLESS != 0 and not racing:
			target = _enemy_near(p.position, w, GUARD_REACH, p, true)  # (whatever comes near it)
	var outside := w.room.size.x == 0.0  # (in a side room down a pipe the goal's the other side of a wall: a speedrunner stays with you till you're out)
	if captain and outside and p.grounded and p.carried == null and not is_finite(w.goal_x) and _red_flag(w) == null:
		var door: Variant = BotCaptain.hub(p, w)
		if door is Vector3:
			return door
	if (racing or captain) and not outside:
		for e in w.entities:
			if e.type == "warp" and w.room.has_point(e.position) and str(e.prop("to", "")) != "":  # (not one that's only a way in)
				var up: Variant = BotCaptain.up_pipe(p, e)
				if up is Vector3:
					return up
				return _follow_pipe(p, w, e)
	var coin := _coin_near(p, w) if p.bot_traits & COLLECTOR != 0 and target == null and not fight and not racing else null
	if target != null and p.bot_plan == "":
		aim_x = target.position.x
	elif coin != null and p.bot_plan == "":
		aim_x = coin.position.x
	elif (p.bot_traits & SPEEDRUNNER != 0 or racing or captain) and outside and is_finite(w.goal_x) and p.bot_plan == "" and p.bot_order == "" and not fight:
		aim_x = w.goal_x if w.goal_x > 0.0 else w.level.main_rect.end.x  # the speedrunner doesn't wait
	elif p.bot_traits & CLOWN != 0 and p.bot_skill <= 2 and p.bot_plan == "" and not racing:
		aim_x += DetMath.sin(float(w.tick_count) / 40.0 + p.slot * 2.0) * 220.0  # wandering about

	# A red flag has to be grabbed: go to it once the leader's done (a speedrunner, straight away).
	var flag: Entity = _red_flag(w) if not fight and outside and (lead.finished or captain or p.bot_traits & SPEEDRUNNER != 0) else null
	if flag != null and p.bot_plan == "" and p.bot_order == "" and target == null:
		aim_x = flag.position.x

	match p.bot_plan:
		"lift":
			var lift := _lift(p, w, lead)
			if p.carried == lead:
				return lift
			aim_x = lead.position.x
			buttons |= int(lift.z)
		"plate", "lever":
			var t: Entity = p.bot_target
			if t == null or not is_instance_valid(t) or not t.alive or absf(t.position.x - lead.position.x) > PLATE_LEASH:
				p.bot_plan = ""
			else:
				aim_x = t.position.x
				if t.type == "plate" and int(t.call("need")) > 1:  # (room for each of them on it)
					var nth := 0
					for q in w.players:
						nth += int(q.slot < p.slot and q.bot_target == t and q.bot_plan == "plate")
					aim_x += [0.0, -27.0, 27.0, -13.0, 13.0][nth % 5]
				if p.bot_plan == "lever" and absf(t.position.x - p.position.x) < World.SPIN_REACH and p.spin_cd <= 0.0 \
						and not p.input.is_held(InputFrame.SPIN):
					buttons |= InputFrame.SPIN
					p.bot_skip[t.id] = w.tick_count + 1200
					p.bot_plan = ""
				elif absf(aim_x - p.position.x) < 14.0:
					return Vector3.ZERO  # holding it down
		"perch":
			aim_x = lead.position.x
		_:
			if boss != null:
				aim_x = boss.position.x
	# After something: only if there's a way there, and the way there as anywhere (BotRun) till it's right by it
	BotRun.settle(p, w)
	if p.bot_order == "" and absf(lead.velocity.x) > 260.0 and (lead.position.x - p.position.x) * lead.velocity.x > 0.0 and absf(lead.position.x - p.position.x) > 230.0:
		target = null  # (they're off: no stopping for anything)
		coin = null
		if p.bot_plan == "":
			aim_x = lead.position.x
	var chase := Vector2.INF
	if p.grounded and p.bot_mind != null:
		(p.bot_mind as BotMind).board = null
	if (target != null or coin != null) and not fight and not racing and (p.carried == null or aloft) and p.mount != "turtle" and p.bot_plan == "":
		var at := target.position if target != null else coin.position
		var y := w.level.surface_y(at.x, at.y)
		var m := BotRun.mind(p)
		if not p.grounded:
			if m.chase and is_finite(y):
				chase = Vector2(at.x, y)
			elif aloft or not _floor_below(p, w):
				target = null  # (see this jump through first)
				coin = null
		elif not is_finite(y):
			if target != null and target.position.y > p.position.y - 200.0:
				target = null
			if coin != null:
				p.bot_skip[coin.id] = w.tick_count + 600
				coin = null
		else:
			var hop := Nav.next_hop(p, w, Vector2(at.x, y))
			if hop.has("none") or m.shuts > 1:
				if coin != null:
					p.bot_skip[coin.id] = w.tick_count + 600
				target = null
				coin = null
				m.shuts = 0
			elif not hop.is_empty() or absf(at.x - p.position.x) > (210.0 if target != null else 30.0):
				chase = Vector2(at.x, y)
		if p.grounded:
			m.chase = chase.is_finite()
			if target != null and (w.tick_count + p.slot) % 3 == 0 and BotRun.pounce(p, w, target):
				return Vector3(signf(target.position.x - p.position.x), 0.0, InputFrame.JUMP | InputFrame.RUN)
		if target == null and coin == null:
			aim_x = lead.position.x
	if target != null or coin != null:
		var it: Entity = target if target != null else coin
		BotPal.takes(BotRun.mind(p), it, w.tick_count, p.position.distance_to(it.position))
	# Nothing in particular to do: along with them (BotRun), or off on its own if it's free to roam
	var alone := p.bot_follow == BotMind.NOBODY and not racing and not captain
	var goal := BotRun.goal_at(w) if p.bot_traits & (SPEEDRUNNER | GUIDE) != 0 or racing or captain or lead.finished else Vector2.INF
	var rushes := goal.is_finite() and (p.bot_traits & SPEEDRUNNER != 0 or racing or captain or lead.finished)  # (off to the finish, by the way there is)
	var plain := not fight and (not (racing or captain) or rushes) and not (captain and BotCaptain.blind(p, w)) and target == null and coin == null and boss == null and (flag == null or rushes) and p.bot_plan == "" \
		and p.bot_order == "" and (p.bot_traits & SPEEDRUNNER == 0 or not outside or not is_finite(w.goal_x) or rushes) and (not lead.finished or rushes) and (p.carried == null or aloft or BotBonds.carries(p)) \
		and p.mount != "turtle" and not (p.bot_traits & CLOWN != 0 and p.bot_skill <= 2)
	if captain and goal.is_finite() and BotCaptain.stuck(BotRun.mind(p), goal.distance_to(p.position), 60.0, w.tick_count):
		BotRun.forget(BotRun.mind(p))
	if captain:
		BotCaptain.tell(p, w, _lv_bots, _trouble(p, w), w.tick_count)
	var travel := Vector3.ZERO
	var bound := BotRun.feet(lead)  # (where it's off to, all told)
	# ...or good company: dancing along, a game of tag (BotPal)
	var company := w.minigame == null and not alone and not fight and not rushes and target == null and coin == null and boss == null and flag == null \
		and p.bot_plan == "" and p.bot_order == "" and p.carried == null and lead != p and not lead.dead and not lead.finished \
		and not is_bot(int(w._devices.get(lead.slot, 0)))
	if company:
		var fun := BotPal.level(p, w, lead)
		if fun != BotPal.NOTHING:
			BotRun.mind(p).doing = "fun " + BotRun.mind(p).fun
			p.bot_stuck = 0.0
			p.bot_jump = 0
			return fun
		BotPal.spots(p, w, lead)
	if plain:
		var reach := p.bot_warp * Level.TILE * 0.6
		if rushes:
			bound = goal if flag != null or not is_finite(w.goal_x) else Vector2(maxf(w.goal_x + 14.0, goal.x), goal.y)  # (on past a green flag's post; a red one's to be grabbed)
			travel = BotRun.go(p, w, bound, 6.0, true)
		elif p.bot_traits & GUIDE != 0 and goal.is_finite() and not alone:
			travel = BotRun.lead_on(p, w, lead)
		elif alone or (p.bot_traits & ROAMER != 0 and p.position.distance_to(lead.position) < reach + 200.0):
			travel = BotRun.roam(p, w, BotRun.feet(p) if alone else BotRun.feet(lead), reach)
		elif company and BotPal.zooms(BotRun.mind(p), p.slot, p.bot_traits, _lv_bots, BotPal.antics(lead.slot), p.position.distance_to(lead.position) < 420.0, w.tick_count):
			travel = BotRun.lead_on(p, w, lead)  # ("race you!")
		else:
			travel = BotRun.follow(p, w, lead)
		aim_x = p.position.x + signf(travel.x) * 400.0 if travel.x != 0.0 else p.position.x
	elif chase.is_finite():
		plain = true
		travel = BotRun.go(p, w, chase, 150.0 if target != null else 12.0, true)
		aim_x = p.position.x + signf(travel.x) * 400.0 if travel.x != 0.0 else p.position.x
	if plain and p.grounded and travel.x != 0.0 and int(travel.z) & InputFrame.JUMP == 0 and BotRun.foe_ahead(p, w, signf(travel.x)):
		if BotRun.hop_over(p, w, signf(travel.x)):
			travel.z = InputFrame.JUMP | InputFrame.RUN
		elif not (p.spin_cd <= 0.0 and bool(Session.rule("spin_kills"))):
			travel = Vector3(-signf(travel.x) * 0.5, 0.0, 0)  # (no way over it: back a bit)
	if not plain and p.bot_mind != null:
		(p.bot_mind as BotMind).plan = {}
	if p.bot_mind != null:
		(p.bot_mind as BotMind).doing = ("chase" if chase.is_finite() else "along") if plain else "%s%s%s%s" % ["target " if target != null else "", "coin " if coin != null else "", "fight " if fight else "", p.bot_plan]
	var planned := plain and (not BotRun.mind(p).plan.is_empty() or (BotRun.mind(p).board != null and not p.grounded))  # (in the middle of a jump it's thought out)
	var dx := aim_x - p.position.x
	var dist := p.position.distance_to(lead.position)

	# Getting anywhere? Left behind or stuck: warp over (the leader safely on their feet).
	var want := 0.0 if absf(dx) < (ON_THE_SPOT if p.bot_plan == "plate" else CLOSE_ENOUGH) else signf(dx)
	if plain:
		want = travel.x
		move_y = travel.y
	if flag != null and flag.hit_rect().has_point(p.position) and not p.input.is_held(InputFrame.GRAB):
		return Vector3(0.0, 0.0, InputFrame.GRAB)
	if w.tick_count % CHECK_TICKS == 0:
		p.bot_stuck = p.bot_stuck + float(CHECK_TICKS) / 60.0 if want != 0.0 and absf(p.position.x - p.bot_x) < 10.0 and not plain else 0.0
		p.bot_x = p.position.x
	if p.bot_stuck >= STUCK_TIME and p.bot_target != null:  # can't reach it: forget it for a while
		p.bot_skip[p.bot_target.id] = w.tick_count + 1200
		p.bot_plan = ""
		p.bot_target = null
	if plain and BotRun.mind(p).shuts > 3:  # (every way it tried came to nothing)
		p.bot_stuck = STUCK_TIME
	var too_far := not alone and dist > p.bot_warp * Level.TILE and p.bot_traits & SPEEDRUNNER == 0  # (a speedrunner's ahead on purpose)
	if not fight and not racing and not captain and not alone and p.bot_traits & WARPS != 0 and not lead.dead and lead.carrier == null \
			and (too_far or p.bot_stuck >= STUCK_TIME or (lead.finished and p.bot_stuck >= 1.0)):
		p.bot_stuck = 0.0
		BotRun.forget(BotRun.mind(p))
		p.bot_hop = {}
		return Vector3(lead.slot / 127.0, 0.0, InputFrame.BOT_WARP)  # (act() makes the move, on every machine)
	if lead.finished and want == 0.0 and flag == null:
		want = float(lead.facing)  # (on into the goal after them)

	if plain:
		buttons |= int(travel.z) & InputFrame.RUN
	elif absf(dx) > RUN_FROM or p.bot_traits & SPEEDRUNNER != 0 or racing or target != null:
		buttons |= InputFrame.RUN

	# Up close with the enemy it's after: no rolling or leaping over it - in with a spin, a step back while
	# the spin cools (a spin only shoves and dents it now), a stomp when it's dazed.
	var engaged := target != null and target.spin_kills and absf(target.position.x - p.position.x) < 220.0 \
		and absf(target.position.y - p.position.y) < 100.0
	var alert := target != null or p.bot_skill >= DODGE_FROM or p.bot_traits & CAUTIOUS != 0 or (w.tick_count + p.slot) % react == 0
	var near := _nearest_enemy(p, w, want) if alert else null
	var can_spin := p.spin_cd <= 0.0 and not p.input.is_held(InputFrame.SPIN)  # (a fresh press each time)
	if near != null and near.spin_kills and absf(near.position.x - p.position.x) < World.SPIN_REACH + 4.0 and can_spin:
		buttons |= InputFrame.SPIN
	if fight and dist < World.SPIN_REACH + 4.0 and can_spin:
		buttons |= InputFrame.SPIN
	# A power-up weapon reaches much further than a spin, and knocks an enemy out in one: line up and fire.
	var shoot := _shot_at(p, w)
	if shoot != 0:
		if signf(p.facing) != float(shoot):
			want = float(shoot)  # (turn to it first)
		else:
			buttons |= InputFrame.SPIN
	# A spin only shoves and dents an enemy now (the Spin kills rule off): finish a dazed one with a stomp,
	# and with the spin still cooling, don't walk into one that's coming round.
	var stomp_it := false
	var foe: Enemy = target if engaged else near
	if engaged and can_spin and absf(target.position.x - p.position.x) < World.SPIN_REACH + 4.0:
		buttons |= InputFrame.SPIN
	if foe != null and not bool(Session.rule("spin_kills")) and p.bot_skill >= 2 and shoot == 0:
		var ndx := foe.position.x - p.position.x
		if foe.stun_t > 0.0 and foe.stompable and absf(ndx) < 150.0:
			want = signf(ndx)
			stomp_it = p.grounded
		elif not can_spin and foe.stun_t < 0.2 and absf(ndx) < World.SPIN_REACH + 40.0 and p.grounded:
			want = -signf(ndx) if absf(ndx) > 1.0 else -signf(p.facing)
		elif engaged and can_spin:
			want = signf(ndx)  # (in for the next spin)
	if target != null and not target.spin_kills and not plain and p.grounded and absf(target.position.y - p.position.y) < 70.0:
		var tdx := target.position.x - p.position.x  # (a spin's no good on it: not into it, but near enough to jump on it)
		want = -signf(tdx) if absf(tdx) < 110.0 else 0.0 if absf(tdx) < 190.0 else signf(tdx)

	# You pound, it pounds with you. So does a boss right underneath.
	var sync := p.bot_traits & HELPER != 0 and not fight and lead.pound != Player.Pound.NONE and dist < Tuning.SYNC_POUND_REACH * 1.5
	if fight and not p.grounded and p.pound == Player.Pound.NONE and p.position.y < lead.position.y - 60.0 \
			and absf(lead.position.x - p.position.x) < 44.0 and p.bot_skill >= 3:
		buttons |= InputFrame.POUND  # right over them: drop on their head
	var over_boss := false  # (bosses: _fight_boss, which pounds only when a pound lands)
	if (sync or over_boss) and not p.grounded and p.pound == Player.Pound.NONE and p.bot_jump < JUMP_HOLD - 8:
		buttons |= InputFrame.POUND

	var climb := not plain and p.bot_plan != "perch" and target == null and lead.position.y < p.position.y - 90.0 and absf(lead.position.x - p.position.x) < 240.0
	var hop := false
	if p.grounded:
		p.bot_jump = 0
		hop = sync or over_boss or climb or stomp_it or (p.bot_stuck > 0.0 and not plain) or (near != null and not near.spin_kills) \
			or (want != 0.0 and not plain and _blocked(p, w, want)) \
			or (p.bot_plan == "perch" and absf(dx) < 46.0)
		if (p.bot_skill >= DODGE_FROM or p.bot_traits & CAUTIOUS != 0) and _danger_coming(p, w) \
				and not (can_spin and ((near != null and near.spin_kills) or engaged)):
			hop = true  # (over it - unless its spin's ready for it: then it meets it with one)
		if p.bot_skill <= 2 and (w.tick_count + p.slot * 11) % 300 < 40:
			hop = false  # (too busy being silly to look where it's going)
		if fight and dist < 170.0 and (w.tick_count + p.slot * 7) % 45 == 0:
			hop = true  # (up and over, to come down on them)
		if coin != null and coin.position.y < p.position.y - 50.0 and absf(coin.position.x - p.position.x) < 60.0:
			hop = true  # (a coin overhead)
		if want != 0.0 and absf(dx) > 100.0 and not fight and not plain and _friend_ahead(p, w, want):
			hop = true  # (over a friend, not shoving them along)
		if not fight and p.bot_plan == "" and p.bot_traits & CLOWN != 0:
			var fun := _fun(p, w)
			buttons |= fun
			hop = hop or fun & InputFrame.JUMP != 0
		if plain and company and absf(want) > 0.5 and absf(p.velocity.x) > 200.0 \
				and BotPal.skips(BotRun.mind(p), p.slot, p.bot_traits, BotPal.antics(lead.slot), not lead.grounded and lead.velocity.y < -200.0 and dist < 260.0, w.tick_count):
			hop = true
		if plain and int(travel.z) & InputFrame.JUMP != 0:
			buttons |= InputFrame.JUMP
		elif hop and plain and not sync and not stomp_it:
			if BotRun.hop_over(p, w, signf(want)):
				buttons |= InputFrame.JUMP
				planned = true
		elif hop:
			p.bot_jump = JUMP_HOLD
			buttons |= InputFrame.JUMP
	elif p.bot_jump > 0 and not planned:
		p.bot_jump -= 1
		buttons |= InputFrame.JUMP
	elif plain:
		p.bot_jump = 0
		buttons |= int(travel.z) & InputFrame.JUMP
	elif p.velocity.y > 60.0 and p.jumps_used < Tuning.MAX_JUMPS and p.bot_plan != "perch" and not engaged \
			and (climb or not _floor_below(p, w)):
		p.bot_jump = JUMP_HOLD  # (the tick after a release: the air jump)
		buttons |= InputFrame.JUMP
	var rushing := absf(dx) > RUN_FROM or ((p.bot_traits & SPEEDRUNNER != 0 or racing) and absf(dx) > 120.0)
	if plain and (planned or dist < 420.0 or (not p.bot_hop.is_empty() and not p.bot_hop.has("none") and absf(float(p.bot_hop.launch) - p.position.x) < 380.0)):
		rushing = false  # (rolling only on a clear run: its jumps are worked out from a run)
	if plain and not planned and (bound.distance_to(BotRun.feet(p)) if rushes else dist) > 440.0 and (p.bot_skill >= CATCH_UP_FROM or p.bot_traits & DAREDEVIL != 0) and p.grounded and absf(want) > 0.9 and buttons & InputFrame.JUMP == 0 \
			and p.carried == null and p.mount == "" and p.mode != Player.Mode.RECOVER \
			and (p.bot_hop.is_empty() or p.bot_hop.has("none") or absf(float(p.bot_hop.launch) - p.position.x) > 560.0) and BotRun.clear_run(p, w, signf(want)):
		buttons = _roll_tech(p, w, want, buttons | InputFrame.RUN, null)  # (left behind: a roll's quicker)
		rushing = false
	elif plain and not planned and p.mode == Player.Mode.ROLL and BotRun.roll_out(p, w, bound):
		return Vector3(signf(p.velocity.x), 0.0, InputFrame.RUN | InputFrame.JUMP)
	if rushing and want != 0.0 and not fight and not engaged and p.carried == null and p.mount == "" and (p.bot_plan == "" or p.bot_plan == "lift") \
			and (p.bot_skill >= ROLL_FROM or (p.bot_skill >= 5 and p.bot_traits & SPEEDRUNNER != 0) or (p.bot_skill >= 3 and p.bot_traits & DAREDEVIL != 0)):
		buttons = _roll_tech(p, w, want, buttons, near)
	var out := Vector3(want, move_y, buttons)
	# (not while it's going for something on purpose - an enemy, a stack, a lift - or it would shy from it)
	var busy := target != null or fight or p.bot_order != "" or p.bot_plan != ""
	if plain and not planned and not busy and p.grounded and near == null and shoot == 0 and buttons & ~InputFrame.RUN == 0 and p.mode == Player.Mode.NORMAL \
			and (travel.x == 0.0 or p.bot_hop.is_empty() or absf(float(p.bot_hop.get("launch", p.position.x)) - p.position.x) > 260.0):
		BotRun.mind(p).calm_at = w.tick_count
	if not busy and not planned and BotTactics.looks_now(p, w) and (p.bot_skill >= 4 or p.bot_traits & CAUTIOUS != 0):
		var safer := BotTactics.dodge(p, w, out, [], null)
		if plain and int(safer.z) & InputFrame.JUMP != 0 and buttons & InputFrame.JUMP == 0:
			p.bot_jump = 0
			if not BotRun.hop_over(p, w, signf(safer.x)) and not BotRun.hop_over(p, w, 0.0):
				return out
		out = safer
	return out


## How far ahead its power-up weapon knocks an enemy out (0: none, just a spin).
static func weapon_reach(p: Player) -> float:
	match p.weapon():
		"blaster":
			return 640.0
		"lasso":
			return Tuning.LASSO_REACH - 30.0
		"fire_flower", "bubbles", "sun_disc", "bow":
			return 420.0
		"hammer":
			return 240.0
	return 0.0  # (the cutlass is a spin, only longer)


## Which way to fire its power-up weapon at an enemy about level with it and in reach (0: don't). Not
## at a boss: a shot only chips one (the boss fight's own business: _fight_boss).
static func _shot_at(p: Player, w: World) -> int:
	var reach := weapon_reach(p)
	if reach <= 0.0 or p.power_cd > 0.0 or p.input.is_held(InputFrame.SPIN) or p.bot_skill < 2 or p.carried != null:
		return 0
	var best := 0
	var best_d := reach
	for e: Entity in w.bot_list("enemy"):
		var en := e as Enemy
		if en == null or not en.alive or en.dying or not en.active or not en.harmful or en.type.begins_with("boss_"):
			continue
		var off := en.hit_rect().get_center() - (p.position + Vector2(0, -26))
		if absf(off.y) < 46.0 and absf(off.x) < best_d and absf(off.x) > 12.0:
			best_d = absf(off.x)
			best = int(signf(off.x))
	return best


## A teammate floating in a bubble for this bot to see to (a friendly bot's first job is popping them): the nearest free
## bot goes, two of them for a person, and the rest carry on. With Teams on, its own team; otherwise everyone, unless it's
## a Rival or Aggressive bot.
static func _mate_in_bubble(p: Player, w: World) -> Player:
	var peace := BotBonds.peace(w)  # (PvP off: everyone's helped, whatever their team)
	if p.bot_traits & RIVAL != 0 and not peace:
		return null
	if not Session.teams_on() and p.bot_traits & AGGRESSIVE != 0 and not peace:
		return null
	var best: Player = null
	var best_d := 1400.0 * 1400.0 if p.bot_traits & LIFESAVER == 0 else 3200.0 * 3200.0  # (not one way off across the level)
	_level_cache(w)
	for q in _lv_bubbled:
		if q == p or not q.bubble or q.out or q.bubble_t < Tuning.BUBBLE_MIN_TIME * 0.5:
			continue
		if Session.teams_on() and not peace and not Pvp.allies(p, q):
			continue
		var d := q.position.distance_squared_to(p.position)
		if d >= best_d:
			continue
		var nearer := 0
		for b in _lv_bots:
			if b != p and not b.dead and not b.bubble and b.carrier == null and b.carried == null and b.bot_plan == "" and b.bot_traits & RIVAL == 0 \
					and b.position.distance_squared_to(q.position) < d:
				nearer += 1
		if nearer < (1 if is_bot(int(w._devices.get(q.slot, 0))) else 2) or (p.bot_traits & LIFESAVER != 0 and nearer < 4):
			best = q
			best_d = d
	return best


## Under the bubble and jump up into it (it drifts toward whoever's nearest, so it comes to meet them).
static func _pop_mate(p: Player, w: World, q: Player) -> Vector3:
	var ball := q.position + Vector2(0, -18.0)
	var dx := ball.x - p.position.x
	if absf(dx) > 90.0:
		return _go_to(p, w, Vector2(ball.x, p.position.y), true)
	var above := p.position.y - ball.y > 30.0
	var up := p.grounded and p.mode != Player.Mode.RECOVER and not p.input.is_held(InputFrame.JUMP)  # (a new press)
	var jump := above and (up or (not p.grounded and p.velocity.y < 0.0))  # (held up the whole rise: as high as it goes)
	return Vector3(signf(dx) if absf(dx) > 12.0 else 0.0, 0.0, InputFrame.JUMP if jump else 0)


## Whether `me` can get at an enemy: about its own height, or one its route (BotNav) gets it to.
static func _can_reach(me: Player, w: World, en: Enemy) -> bool:
	if not me.grounded:
		return true  # (judged standing: mid-jump it's not "too high above" the enemy it's coming down on)
	var dy := en.position.y - me.position.y
	if absf(dy) < 90.0:
		return true
	if dy < -Tuning.FEET_Y - 380.0 or dy > 500.0:
		return false  # (well out of a double jump's reach, or a long way down)
	if dy > 0.0 and absf(en.position.x - me.position.x) < 420.0:
		return true  # (below and not far off: it drops down to it - a stomp, even)
	if not Nav.mapped(w.level):
		return false
	var hop := Nav.next_hop(me, w, en.position)
	return not hop.is_empty() and not hop.has("none")


## The boss of the arena it's in (or right by): it fights that one the boss book's way.
static func _arena_boss(p: Player, w: World) -> Entity:
	# (the arena and the air over it: its high ledges and a flying boss are often above its box)
	var room := w.arena_rect.grow_individual(160.0, 1100.0, 160.0, 200.0)
	if w.arena_rect.size.x <= 0.0 or not room.has_point(p.position) or w.boss_intro > 0.0:
		return null
	# (two at once: the one open to a hit right now, else the nearer one)
	var best: Entity = null
	var best_score := INF
	var best_plan := {}
	for e: Entity in w.bot_list("boss"):
		if e.type.begins_with("boss_") and e.alive and e.active and e.get("dying") != true and room.has_point(e.position):
			var score := p.position.distance_to(e.position)
			var plan := BotTactics.boss_plan(p, w, e)
			if plan.mode == "strike":
				score -= 3000.0 if plan.harmless else 1500.0
			if score < best_score:
				best = e
				best_score = score
				best_plan = plan
	_level_cache(w)
	_arena_plan = {"p": p, "boss": best, "key": _lv_key, "plan": best_plan} if best != null else {}
	return best


## A boss fight: the boss book says strike (how), wait (how far off) or get clear (of what), and
## the dodge planner keeps it out of whatever's flying about meanwhile.
static func _fight_boss(p: Player, w: World, boss: Entity) -> Vector3:
	# (the plan _arena_boss just made for this bot and boss this tick, rather than the same one again)
	_level_cache(w)
	var plan: Dictionary = _arena_plan.plan if not _arena_plan.is_empty() and _arena_plan.p == p \
		and _arena_plan.boss == boss and _arena_plan.key == _lv_key else BotTactics.boss_plan(p, w, boss)
	_arena_plan = {}
	var intent := Vector3.ZERO
	if boss.type == "boss_dragon":
		intent = _ride_dragon(p, w, boss)
		if intent == NO_PLAN:  # (no way up onto it right now: keep clear of its fire)
			plan.mode = "wait"
			intent = Vector3.ZERO
	elif plan.mode == "strike" and _sloppy(p, w):
		plan.mode = "wait"  # (a poor player hangs about, and has a go now and then)
		intent = Vector3(signf(boss.position.x - p.position.x) * 0.0, 0.0, 0)
	elif plan.mode == "strike":
		intent = _strike(p, w, plan)
		if intent == NO_PLAN:
			plan.mode = "wait"
	if plan.mode != "strike":
		var side := signf(p.position.x - boss.position.x) if absf(p.position.x - boss.position.x) > 4.0 else -1.0
		var keep: float = plan.keep + 46.0 * (_place_in_line(p, w) % 3)  # (not all in one spot)
		var spot := boss.position.x + side * keep
		var room := w.arena_rect.grow(-60.0)
		if spot < room.position.x or spot > room.end.x:
			spot = boss.position.x - side * keep  # (backed into a wall: the other side)
		spot = clampf(spot, room.position.x, room.end.x)
		intent = Vector3.ZERO if absf(spot - p.position.x) < 30.0 else _go_to(p, w, Vector2(spot, p.position.y), true)
		var reach := weapon_reach(p)  # (waiting for an opening: chip at it meanwhile, if it can)
		var to := boss.hit_rect().get_center() - (p.position + Vector2(0, -26))
		if reach > 0.0 and p.power_cd <= 0.0 and not p.input.is_held(InputFrame.SPIN) and absf(to.x) < reach \
				and absf(to.y) < 110.0 and signf(to.x) == signf(p.facing) and not plan.harmless:
			intent.z = int(intent.z) | InputFrame.SPIN
	if not p.grounded and p.bot_jump > 0 and int(intent.z) & InputFrame.JUMP == 0 and intent.z >= 0.0:
		p.bot_jump -= 1
		intent.z = int(intent.z) | InputFrame.JUMP  # (holding a jump it started: all the way up)
	# (the boss's body only stops mattering when it can't hurt, or it's coming down on top of it)
	var top := boss.hit_rect().position.y
	var above := p.position.y + Tuning.FEET_Y < top + 6.0 and p.velocity.y > -100.0
	var ignore: Entity = boss if plan.harmless or (plan.mode == "strike" and above) else null
	# (going for it: the places to keep out of are for waiting about, not for the strike itself, which
	# comes in from the side and over the top)
	var zones: Array = plan.zones
	if plan.mode == "strike":  # (only what's under the thing it's landing on: a beam, not the way in over the top)
		var top_y: float = (plan.at as Vector2).y
		zones = plan.zones.filter(func(z: Rect2) -> bool: return z.position.y > top_y + 20.0)
	if p.bot_skill >= 3 or p.bot_traits & CAUTIOUS != 0:
		intent = BotTactics.dodge(p, w, intent, zones, ignore)
	return intent


## Up and onto `plan.at` (the boss's head, a pile of bones, a dome): over to a launch spot, jump,
## the air jump at the top if it's still short, steer in, and pound when the plan says a pound lands.
static func _strike(p: Player, w: World, plan: Dictionary) -> Vector3:
	var at: Vector2 = plan.at
	var dx := at.x - p.position.x
	var buttons := InputFrame.RUN
	var floor_y := p.position.y + Tuning.FEET_Y
	var by_jumps := floor_y - at.y < 360.0  # (a jump and the air jump get it above that: no ledge needed)
	if plan.get("from_above", false) and p.grounded and floor_y > at.y - 10.0 and not by_jumps:
		# only from above: up to somewhere higher than it first (a ledge), then drop onto it. No way up: wait.
		var perch := Vector2(at.x, at.y - 170.0)
		var hop := Nav.next_hop(p, w, perch) if Nav.mapped(w.level) else {}
		if hop.is_empty() or hop.has("none"):
			return NO_PLAN
		return _go_to(p, w, perch, true)
	if plan.get("from_above", false) and p.grounded and (floor_y <= at.y - 10.0 or plan.get("perch", false)):
		# up there: wait till it's under, then off the edge onto it
		if absf(dx) > 70.0:
			return Vector3(0.0, 0.0, 0) if absf(dx) > 260.0 else Vector3(signf(dx), 0.0, 0)
		return Vector3(signf(dx) if absf(dx) > 8.0 else float(p.facing), 0.0, buttons)  # (off the edge, down onto it)
	if p.grounded:
		p.bot_jump = 0
		var reach := 150.0 if at.y < p.position.y - 120.0 else 110.0
		if absf(dx) > reach:
			# (over beside it, on the floor under it - jumping from there - not a ledge off to one side)
			var x := at.x - signf(dx) * (reach - 30.0)
			var go := _go_to(p, w, Vector2(x, _floor_below_y(w, x, at.y) - Tuning.FEET_Y), true)
			if go.x == 0.0 and int(go.z) & InputFrame.JUMP == 0:
				go = Vector3(signf(dx), 0.0, InputFrame.RUN)  # (no route found: just head that way)
			return go
		if p.input.is_held(InputFrame.JUMP):
			return Vector3(signf(dx), 0.0, buttons)  # (let go a tick: a fresh press)
		p.bot_jump = JUMP_HOLD
		return Vector3(signf(dx) if absf(dx) > 10.0 else 0.0, 0.0, buttons | InputFrame.JUMP)
	var want := signf(dx) if absf(dx) > 10.0 else 0.0
	if plan.get("from_above", false) and floor_y > at.y - 6.0 and absf(dx) < 140.0:
		want = -signf(dx) if absf(dx) < 100.0 else 0.0  # (still below it: keep out from under its body - and a beam - till it's above)
	if p.bot_jump > 0:
		p.bot_jump -= 1
		buttons |= InputFrame.JUMP
	elif p.velocity.y > -80.0 and p.position.y + Tuning.FEET_Y > at.y - 16.0 and p.jumps_used < Tuning.MAX_JUMPS \
			and not p.input.is_held(InputFrame.JUMP) and absf(dx) < 260.0:
		p.bot_jump = JUMP_HOLD  # (still short at the top: the air jump)
		buttons |= InputFrame.JUMP
	if plan.pound and p.pound == Player.Pound.NONE and p.position.y + Tuning.FEET_Y < at.y - 30.0 and absf(dx) < 34.0 \
			and p.velocity.y > -250.0:
		buttons |= InputFrame.POUND  # (right over it: down with a pound)
	return Vector3(want, 0.0, buttons)


## The top of the first floor under (x, from_y) - where a bot stands to jump at something above it.
static func _floor_below_y(w: World, x: float, from_y: float) -> float:
	var c := Vector2i(floori(x / Level.TILE), maxi(floori(from_y / Level.TILE), 0))
	for i in 40:
		if w.level.is_solid_cell(c + Vector2i(0, i)):
			return float(c.y + i) * Level.TILE
	return from_y + 300.0


## Where along the dragon's back a bot stands: spread out by slot, so they don't land on each other.
static func _back_spot(p: Player) -> float:
	return [-90.0, 90.0, 0.0, -150.0, 150.0][p.slot % 5]


## A low-skill bot (not Cautious) only has a go at a boss now and then: it hangs about the rest of the time.
static func _sloppy(p: Player, w: World) -> bool:
	if p.bot_traits & TIMID != 0:  # (has a go now and then)
		return posmod(int(w.tick_count / 90) + p.slot, 3) != 0
	if p.bot_skill >= 5 or p.bot_traits & (CAUTIOUS | FEARLESS) != 0:
		return false
	return posmod(int(w.tick_count / 90) + p.slot, 5 - p.bot_skill / 2) != 0


## The Sky Dragon: onto its back as it comes low (or drop onto it), then pound together. Every bot up
## there keeps the same beat, so their pounds land as one (a synced pound is the only thing that hurts it).
static func _ride_dragon(p: Player, w: World, dragon: Entity) -> Vector3:
	var back_y := float(dragon.call("back_y"))
	var riding := p.grounded and absf(p.position.x - dragon.position.x) <= 200.0 and absf(p.position.y + Tuning.FEET_Y - back_y) <= 40.0
	if riding or dragon.call("on_back", p):  # (landing on a moving back: a little looser than its own check)
		var riders: Array = []
		for q in w.players:
			if not q.dead and absf(q.position.x - dragon.position.x) <= 200.0 					and q.position.y + Tuning.FEET_Y - back_y <= 40.0 and q.position.y + Tuning.FEET_Y - back_y >= -220.0:
				riders.append(q)
		var need := mini(2, w.players.size())
		var beat := w.tick_count % 70
		for q: Player in riders:  # someone up here pounds: with them, at once (that's the synced pound)
			if q != p and (q.pound != Player.Pound.NONE or (not q.grounded and q.input.is_held(InputFrame.POUND))):
				if p.grounded:
					p.bot_jump = 4
					return Vector3(0.0, 0.0, InputFrame.JUMP)
				return Vector3(0.0, 0.0, InputFrame.POUND)
		if p.grounded and riders.size() >= need and beat == 0:
			p.bot_jump = 6
			return Vector3(0.0, 0.0, InputFrame.JUMP)
		if not p.grounded and beat >= 12 and beat <= 16 and p.pound == Player.Pound.NONE:
			return Vector3(0.0, 0.0, InputFrame.POUND)
		var mid := dragon.position.x + _back_spot(p) - p.position.x
		return Vector3(signf(mid) if absf(mid) > 30.0 else 0.0, 0.0, 0)  # (stay on, at its own spot)
	var back := Vector2(dragon.position.x + _back_spot(p), back_y)  # (each its own spot: not onto another's head)
	return _strike(p, w, {at = back, pound = false, from_above = true})  # (from the high ledges, or as it comes low)


## Someone went down a warp pipe: every bot follows them in (World.enter_warp gives the group a few
## seconds before it pulls everyone left along) - over to the pipe, onto its mouth, and duck.
static func _follow_pipe(p: Player, w: World, pipe: Entity) -> Vector3:
	var mouth: Vector2 = pipe.call("mouth")
	if p.grounded and absf(p.position.x - mouth.x) <= 18.0 and absf(p.position.y - mouth.y) <= 24.0:
		return Vector3(0.0, 1.0, InputFrame.CROUCH)  # (on top: crouching goes in)
	return _go_to(p, w, mouth + Vector2(0, -2), true)


## A good player's way of getting anywhere: roll, tap to keep the roll going and
## build speed, jump out of it over trouble (a roll jump keeps the speed), curl into
## an air roll when falling so the landing is a roll too, and turn a slow jump into
## a pound that shoots out into a fast roll. Not into anything that would bonk it.
static func _roll_tech(p: Player, w: World, want: float, buttons: int, near: Enemy) -> int:
	var risky := near != null and near.roll_tier() > 0
	if p.grounded:
		if risky:
			return buttons
		if p.mode == Player.Mode.ROLL:
			buttons &= ~InputFrame.RUN
			if w.tick_count % ROLL_TAP == 0:
				buttons |= InputFrame.RUN  # a fresh tap: faster, and the roll goes on
		elif p.mode == Player.Mode.NORMAL and absf(p.velocity.x) > Tuning.ROLL_ENTRY_SPEED and not _blocked(p, w, want):
			buttons |= InputFrame.RUN | InputFrame.CROUCH
		return buttons
	if p.pound != Player.Pound.NONE:
		return (buttons | InputFrame.CROUCH) & ~InputFrame.POUND  # held through the landing: out into a fast roll
	if not p.air_roll and p.velocity.y > 120.0 and _floor_below(p, w) and buttons & InputFrame.JUMP == 0 and not risky:
		if absf(p.velocity.x) > Tuning.ROLL_ENTRY_SPEED:
			buttons |= InputFrame.CROUCH  # an air roll: lands rolling, the speed kept
		else:
			buttons |= InputFrame.POUND  # too slow for that: pound, and roll out of the landing
	return buttons


## What the leader needs right now: updates p.bot_plan.
static func _read_the_room(p: Player, w: World, lead: Player) -> void:
	if lead.dead or lead.finished or lead.is_warping():
		if p.bot_plan != "perch":
			p.bot_plan = ""
		return
	var dt := BotRun.mind(p).ticks / 60.0
	var hands := lead.input.is_held(InputFrame.GRAB) and lead.carried == null and lead.carrier == null
	var pushing := lead.grounded and absf(lead.input.move_x) > 0.5 and absf(lead.velocity.x) < 40.0 and lead.carried == null
	# (hands up is calling for a throw, not for a lift: nobody picks you up for it)
	p.bot_help = p.bot_help + dt if pushing and not hands else maxf(p.bot_help - dt * 3.0, 0.0)
	var idle := absf(lead.velocity.x) < 10.0 and lead.grounded and not hands
	if p.bot_plan == "lift":
		return
	if p.bot_plan == "perch" and not idle:
		p.bot_plan = ""
	# A lift goes to the nearest bot (the others carry on).
	if p.bot_traits & HELPER == 0:
		return
	if p.bot_help >= LIFT_TIME and _is_nearest_bot(p, w, lead) \
			and p.position.distance_to(lead.position) < LIFT_REACH:
		p.bot_plan = "lift"
		p.bot_wait = 0.0
		p.bot_dir = signf(lead.input.move_x) if absf(lead.input.move_x) > 0.3 else float(lead.facing)
		p.bot_high = pushing  # (pushing against something: it's a throw up and over)
		return
	if p.bot_plan != "":
		return
	var t := _switch_near(p, w, lead)
	if t != null:
		p.bot_target = t
		p.bot_plan = str(t.type)


## Walking over, picking the leader up, and throwing them.
static func _lift(p: Player, w: World, lead: Player) -> Vector3:
	p.bot_wait += 1.0 / 60.0
	if p.bot_wait > LIFT_GIVE_UP or lead.dead or lead.finished or (lead.carrier != null and lead.carrier != p):
		p.bot_plan = ""
		p.bot_help = 0.0
		return Vector3.ZERO
	if p.carried == lead:
		if p.bot_dir == 0.0:
			p.bot_dir = float(p.facing)
		var high := _throw_high(p, w, lead, p.bot_dir)
		var move := Vector3(p.bot_dir, -1.0 if high else 0.0, 0.0)
		if int(p.facing) == int(p.bot_dir) and p.grab_cd <= 0.0 and not p.input.is_held(InputFrame.GRAB):
			move.z = InputFrame.GRAB
			p.bot_plan = ""
			p.bot_help = 0.0
		return move
	if p.position.distance_to(lead.position) < Tuning.GRAB_RANGE - 6.0 and p.grounded and p.carried == null \
			and p.grab_cd <= 0.0 and not p.input.is_held(InputFrame.GRAB):
		return Vector3(0.0, 0.0, InputFrame.GRAB)
	return Vector3.ZERO


## High (over a wall) or long (over a gap)? A long throw lands about LONG_THROW
## ahead; if that's a wall coming, or nowhere safe to land, go high.
static func _throw_high(p: Player, w: World, lead: Player, dir: float) -> bool:
	if p.bot_high or lead.input.move_y < -0.5:
		return true
	var l := w.level
	var feet := p.position.y + Tuning.FEET_Y
	for k in range(1, 5):  # a wall in the next few tiles
		if l.is_solid_cell(_cell(p.position.x + dir * k * Level.TILE, feet - 40.0)):
			return true
	var t := 2.0 * -Tuning.THROW.y / Tuning.GRAVITY
	var land := p.position.x + dir * Tuning.THROW.x * t
	for down in [8.0, 72.0, 136.0, 200.0]:
		if l.can_stand_at(Vector2(land, feet + down)):
			return false
	return true


## A plate near the leader that isn't down, or a lever that's off.
static func _switch_near(p: Player, w: World, lead: Player) -> Entity:
	var best: Entity = null
	for e: Entity in w.bot_list("switch"):
		if e.type != "plate" and e.type != "lever":
			continue
		if not e.alive or bool(e.get("on")) or int(p.bot_skip.get(e.id, 0)) > w.tick_count:
			continue
		if absf(e.position.x - lead.position.x) > PLATE_REACH or absf(e.position.y - lead.position.y) > 400.0:
			continue
		var at_it := 0
		for q in w.players:
			at_it += int(q != p and q.bot_target == e and q.bot_plan in ["plate", "lever"])
		if at_it >= (int(e.call("need")) if e.type == "plate" else 1):
			continue  # (as many as it takes: the next one, then)
		if best == null or absf(e.position.x - p.position.x) < absf(best.position.x - p.position.x):
			best = e
	return best


## A clumsy clown can't keep still: a hop or a spin every so often, whatever it's doing. (What the rest get up to: BotPal.)
static func _fun(p: Player, w: World) -> int:
	if p.bot_skill > 3 or (w.tick_count + p.slot * 37) % (40 + p.bot_skill * 25) != 0:
		return 0
	return InputFrame.JUMP if (w.tick_count / 40 + p.slot) % 2 == 0 else InputFrame.SPIN


## The nearest living enemy to a spot, within `reach`. `share`: not one that another bot's nearer to and seeing to already
## (two for the sort a spin's no good on).
static func _enemy_near(at: Vector2, w: World, reach: float, me: Player = null, share := false) -> Enemy:
	var best: Enemy = null
	var best_d := reach
	_level_cache(w)
	for en in _lv_foes:
		var d := at.distance_to(en.position)
		if d >= best_d:
			continue  # (no nearer: whether it could get there doesn't matter)
		if not en.alive or en.dying or not en.active or not en.harmful or en.type.begins_with("boss_"):
			continue
		if me != null and not (BotRun.beatable(me, en) and _can_reach(me, w, en)):
			continue  # (nothing it can do to it; or up on a platform it can't get to, or down below: not worth standing under it)
		if share and BotPal.taken(me, _lv_bots, en, w.tick_count, me.position.distance_to(en.position), 1 if en.spin_kills else 2):
			continue
		if d < best_d:
			best_d = d
			best = en
	return best


## Something harmful about to reach it (where it'll be in a quarter of a second).
static func _danger_coming(p: Player, w: World) -> bool:
	_level_cache(w)
	for en in _lv_foes:
		if absf(en.position.x - p.position.x) > 900.0 or not en.alive or en.dying or not en.active or not en.harmful or en.stun_t > 0.25:
			continue  # (dazed - but not one about to come round)
		if (en.position + en.velocity * 0.25).distance_to(p.position + p.velocity * 0.25) < DODGE_REACH \
				and (en.velocity.length() > 150.0 or en.type.begins_with("boss_")):
			return true
	return false


## A boss awake and close.
static func _boss_near(p: Player, w: World) -> Entity:
	for e: Entity in w.bot_list("boss"):
		if e.alive and e.active and e.type.begins_with("boss_") and p.position.distance_to(e.position) < 800.0:
			return e
	return null


static func _is_nearest_bot(p: Player, w: World, lead: Player) -> bool:
	_level_cache(w)
	for q in _lv_bots:
		if q != p and not q.dead and q.carrier == null \
				and q.position.distance_to(lead.position) < p.position.distance_to(lead.position):
			return false
	return true


## Minigames with a plan of their own. NO_PLAN: play as usual.
static func _minigame(p: Player, w: World) -> Vector3:
	var skill := p.bot_skill
	p.bot_skill = game_skill(p.bot_traits, skill)  # (a Competitive one tries harder)
	var out := _minigame_plan(p, w)
	p.bot_skill = skill
	return out


static func _minigame_plan(p: Player, w: World) -> Vector3:
	var m := w.minigame
	match str(m.mode):
		"dodgeball":
			var ball: Entity = m.held.get(p.slot)
			if ball != null and ball.alive:
				var foe := _nearest_rival(p, w)
				if foe == null:
					return Vector3.ZERO
				var dir := signf(foe.position.x - p.position.x)
				var fire := int(p.facing) == int(dir) and absf(foe.position.x - p.position.x) < 500.0 \
					and not p.input.is_held(InputFrame.GRAB)
				return Vector3(dir, 0.0, InputFrame.GRAB if fire else 0)
			var loose: Entity = null
			for e: Entity in w.bot_list("dodgeball"):
				if e.type == "dodgeball" and e.alive and e.loose() \
						and (loose == null or p.position.distance_to(e.position) < p.position.distance_to(loose.position)):
					loose = e
			if loose == null:
				return NO_PLAN
			if p.position.distance_to(loose.position) < 60.0:
				return Vector3(0.0, 0.0, 0 if p.input.is_held(InputFrame.GRAB) else InputFrame.GRAB)
			return Vector3(signf(loose.position.x - p.position.x), 0.0, InputFrame.RUN)
		"potato":
			var holder: Player = w._player(int(m.it))
			if holder == null:
				return NO_PLAN
			if holder == p:  # got the bomb: get rid of it
				var near := _nearest_rival(p, w)
				if near == null:
					return Vector3.ZERO
				var to := signf(near.position.x - p.position.x)  # (up onto their ledge, over what's in the way)
				var hop := p.grounded and (_blocked(p, w, to if to != 0.0 else 1.0) or near.position.y < p.position.y - 40.0)
				return Vector3(to, 0.0, InputFrame.RUN | (InputFrame.JUMP if hop else 0))
			var away := signf(p.position.x - holder.position.x)
			var jump := p.grounded and _blocked(p, w, away if away != 0.0 else 1.0)
			return Vector3(away, 0.0, InputFrame.RUN | (InputFrame.JUMP if jump else 0))
		"coin_rush":
			return _play_coins(p, w)
		"king":
			return _play_king(p, w)
		"survival":
			return _play_survival(p, w)
		"lava":
			return _play_lava(p, w)
		"crumble":
			return _play_crumble(p, w)
		"paint":
			return _play_paint(p, w)
		"waves":
			return _play_waves(p, w)
		"laser_tag":
			return _play_laser_tag(p, w)
		"race":
			return NO_PLAN  # (think() runs it like a Speedrunner, to the goal: see `racing`)
		"rugby":
			return _play_rugby(p, w)
	return NO_PLAN  # (Battle: the fighting in think())


# --- the minigames, one by one: each knows its rules ----------------------------------

## How well a bot plays a minigame is its skill, whatever its traits: every bot knows the rules,
## and a lower skill only makes it slower to react - a moment's hesitation now and then (longer
## and more often the lower it is), and the clumsiest walk more than run. 8 and 9 play flat out.
static func _at_skill(p: Player, w: World, out: Vector3) -> Vector3:
	var s := p.bot_skill
	if s >= 8:
		return out
	var period := 150 + s * 30
	var phase := (w.tick_count + p.slot * 53) % period
	if phase < (8 - s) * 4 and p.grounded:  # (it stops a beat; mid-jump it carries on)
		return Vector3(0.0, 0.0, InputFrame.JUMP if p.input.is_held(InputFrame.JUMP) and int(out.z) & InputFrame.JUMP != 0 else 0)
	if s <= 2 and (w.tick_count / 90 + p.slot) % 2 == 0:
		out.z = int(out.z) & ~InputFrame.RUN
	return out


## Getting to a spot: run there, jumping walls and gaps and up to anything above, and using the air
## jump to reach higher or to save a fall. The building block for the minigames.
static func _go_to(p: Player, w: World, at: Vector2, run := true, extra := 0, careful := true) -> Vector3:
	# a route across the level's map, hop by hop, planned whenever it's standing (BotNav)...
	if p.grounded or p.bot_hop.is_empty():
		p.bot_hop = Nav.next_hop(p, w, at)
	elif Nav.arrived(p, p.bot_hop):
		p.bot_hop = Nav.next_hop(p, w, at, int(p.bot_hop.to), int(p.bot_hop.get("sig", 0)))
	if not p.bot_hop.is_empty() and not p.bot_hop.has("none"):
		return _follow_hop(p, w, p.bot_hop, run, extra, careful)
	# ...or, on its own ledge already (or a level too tall to map), straight there
	if p.grounded or p.bot_ground_y == 0.0 or p.position.y + Tuning.FEET_Y > p.bot_ground_y:
		p.bot_ground_y = p.position.y + Tuning.FEET_Y
	var feet_y := p.bot_ground_y  # (planned from the floor it jumped from, not from halfway up)
	if Nav.mapped(w.level):
		feet_y = p.position.y + Tuning.FEET_Y  # (a mapped level: the route got it here; it's just the last bit)
	elif feet_y - at.y > PLAIN_REACH:  # too high for a jump and a double jump: a ledge on the way up first...
		var stone := _stepping_stone(p, w, at)
		if stone != Vector2.INF:
			at = stone
	var kick := feet_y - at.y > PLAIN_REACH and not Nav.mapped(w.level)  # ...or, none, a kick off the wall under it (_kick_climb)
	# higher than its feet (standing: by more than a step; in the air: at all, so it keeps going up
	# till it's over it, not stopping just short)
	var above := at.y < p.position.y + Tuning.FEET_Y - (24.0 if p.grounded else 0.0)
	var launch := Vector2.INF
	if above:
		launch = _launch_spot(p, w, at)
	var head := at if launch == Vector2.INF else launch
	var dx := head.x - p.position.x
	var want := 0.0 if absf(dx) < 18.0 else signf(dx)
	var buttons := extra | (InputFrame.RUN if run and absf(dx) > 60.0 else 0)
	if p.grounded:
		p.bot_jump = 0
		var ready := above and (launch == Vector2.INF or absf(launch.x - p.position.x) < 30.0)
		if above and want != 0.0 and _edge_ahead(p, w, want):
			ready = true  # (up from a ledge to a higher one: off the end of this one, jumping)
		if ((want != 0.0 and _blocked(p, w, want)) or ready or (careful and _danger_coming(p, w))) \
				and not p.input.is_held(InputFrame.JUMP):  # (landed still holding it: let go a tick, so it's a fresh press)
			p.bot_jump = JUMP_HOLD
			buttons |= InputFrame.JUMP
	elif kick and above:
		var k := _kick_climb(p, at)
		want = k.x
		buttons |= int(k.z)
	elif p.bot_jump > 0:
		p.bot_jump -= 1
		buttons |= InputFrame.JUMP
	elif p.velocity.y > (-60.0 if above else 60.0) and p.jumps_used < Tuning.MAX_JUMPS and (above or not _floor_below(p, w)) \
			and not p.input.is_held(InputFrame.JUMP):  # (going up: at the top of the jump, for the most height)
		if above and p.can_wall_jump() and p.wall_side == int(signf(at.x - p.position.x)):
			want = -p.wall_side  # (off the wall first: Jump against it would kick away from where it's going)
		else:
			p.bot_jump = JUMP_HOLD
			buttons |= InputFrame.JUMP
	if not p.grounded and above and p.position.y + Tuning.FEET_Y < at.y + 10.0:
		want = 0.0 if absf(at.x - p.position.x) < 12.0 else signf(at.x - p.position.x)  # (up level with it: in onto it)
	return Vector3(want, 0.0, buttons)


## A bounce hop in the air: rising off the bounce block, up the clear column (holding Jump), a double
## jump at the top if that's still short; coming back down short, onto the block again holding Jump
## (a held bounce goes higher). Once over the ledge, _follow_hop steers it in.
static func _ride_bounce(p: Player, hop: Dictionary, buttons: int) -> Vector3:
	var held := p.input.is_held(InputFrame.JUMP)
	var spring: float = hop.launch
	var col: float = hop.col
	var aim := col if p.velocity.y < 0.0 else spring
	var dx := aim - p.position.x
	var want := 0.0 if absf(dx) < 8.0 else signf(dx)
	if p.velocity.y < -100.0:
		if held or p.velocity.y < -1000.0:
			buttons |= InputFrame.JUMP  # (all the way up)
	elif p.velocity.y < 200.0:
		if p.jumps_used < Tuning.MAX_JUMPS:
			if not held:
				buttons |= InputFrame.JUMP  # the double jump, at the top (let go a tick first: a fresh press)
		elif held:
			buttons |= InputFrame.JUMP
	elif held:
		buttons |= InputFrame.JUMP  # down onto the block again still holding it, for the big bounce
		# (never a fresh press coming down: it would buffer a plain jump off the block, no bounce)
	return Vector3(want, 0.0, buttons)


## One hop of a route (BotNav): to its take-off point and off (walking off an edge, jumping a gap,
## jumping up beside or through a ledge, or a kick climb), then in the air steering to land on it.
static func _follow_hop(p: Player, w: World, hop: Dictionary, run: bool, extra: int, careful: bool) -> Vector3:
	var kind: int = hop.kind
	var launch: float = hop.launch
	var land: Vector2 = hop.land
	var feet := p.position.y + Tuning.FEET_Y
	var held := p.input.is_held(InputFrame.JUMP)
	var buttons := extra
	var want := 0.0
	if p.grounded:
		p.bot_jump = 0
		var dx := launch - p.position.x
		want = 0.0 if absf(dx) < 10.0 else signf(dx)
		if (run or kind == Nav.ACROSS or kind == Nav.LEAP) and absf(dx) > 50.0:
			buttons |= InputFrame.RUN
		var go := false
		match kind:
			Nav.ACROSS, Nav.LEAP:
				go = want != 0.0 and _edge_ahead(p, w, want)
				buttons |= InputFrame.RUN
			Nav.UP, Nav.KICK:
				go = absf(dx) < 14.0 or (want != 0.0 and _edge_ahead(p, w, want))
			Nav.BOUNCE:
				go = false  # (it walks onto the bounce block: a jump would take it over it)
		if want != 0.0 and ((kind != Nav.WALK_OFF and _blocked(p, w, want)) or _spring_ahead(p, w, want)):
			go = true
		if careful and _danger_coming(p, w):
			go = true
		if go and not held:
			p.bot_jump = 1
			buttons |= InputFrame.JUMP
		return Vector3(want, 0.0, buttons)
	if kind == Nav.KICK and feet > land.y:
		var k := _kick_climb(p, land)
		return Vector3(k.x, 0.0, buttons | int(k.z))
	if kind == Nav.BOUNCE and feet > land.y - 6.0:
		return _ride_bounce(p, hop, buttons)
	var below := feet > land.y - 6.0  # (not up over where it lands yet)
	if kind == Nav.UP and below:
		var cx := launch - p.position.x  # rise in the clear column...
		want = 0.0 if absf(cx) < 8.0 else signf(cx)
	else:
		var lx := land.x - p.position.x  # ...then in onto it
		want = 0.0 if absf(lx) < 10.0 else signf(lx)
		if absf(lx) > 60.0:
			buttons |= InputFrame.RUN
	if held and p.velocity.y < -100.0:
		buttons |= InputFrame.JUMP  # (a full jump: held all the way up)
	elif not held and p.jumps_used < Tuning.MAX_JUMPS:
		var need := false
		match kind:
			Nav.UP:
				need = below and p.velocity.y > -60.0
			Nav.ACROSS, Nav.WALK_OFF, Nav.LEAP:
				need = p.velocity.y > 60.0 and not _floor_below(p, w) and (feet > land.y - 20.0 or absf(land.x - p.position.x) > 90.0)
		if need:
			if p.can_wall_jump() and p.wall_side == int(signf(land.x - p.position.x)) and kind == Nav.UP:
				want = -p.wall_side  # (off the wall first: Jump against it would kick away from it)
			else:
				buttons |= InputFrame.JUMP
	return Vector3(want, 0.0, buttons)


const PLAIN_REACH := 330.0  # px a jump and a double jump surely gets a bot up (~400 at best)
const KICK_REACH := 560.0   # px a jump, a kick off a wall and a double jump gets it up (~590 at best)


## Climbing to a ledge too high for a jump and a double jump, from beside the wall under it: jump
## into the wall, kick off it near the top of the jump (a fresh jump of its own), then turn back and
## double-jump at the top of the kick - over the ledge, and in onto it. Jump is held for each whole
## rise (a let-go cuts it short) and let go between, so each press is a new one. -> (move, 0, buttons)
static func _kick_climb(p: Player, at: Vector2) -> Vector3:
	var toward := signf(at.x - p.position.x)
	var held := p.input.is_held(InputFrame.JUMP)
	var buttons := 0
	if p.velocity.y < -150.0:
		if held:
			buttons = InputFrame.JUMP  # (still rising: keep holding)
	elif not held:
		if p.kicked_side == 0 and p.wall_t > 0.0 and p.wall_side == int(toward):
			buttons = InputFrame.JUMP  # the kick
		elif p.kicked_side != 0 and p.wall_lock <= 0.0 and p.jumps_used < Tuning.MAX_JUMPS:
			buttons = InputFrame.JUMP  # the double jump, back toward it
	p.bot_jump = 0
	if p.position.y + Tuning.FEET_Y < at.y + 10.0 and absf(at.x - p.position.x) < 12.0:
		toward = 0.0
	return Vector3(toward, 0.0, buttons)


## A ledge on the way up to `at` (too high to jump straight to): somewhere higher than here that
## a jump and a double jump reach, from where `at` is in reach too (or, failing that, a kick climb
## away). The one least out of the way. INF: none.
static func _stepping_stone(p: Player, w: World, at: Vector2) -> Vector2:
	var lv := w.level
	var feet_y := p.bot_ground_y
	var t := float(Level.TILE)
	var c_at := _cell(at.x, at.y + 4.0)
	var best := Vector2.INF
	var best_d := INF
	for cy in range(maxi(c_at.y + 1, 1), mini(int(feet_y / t) + 1, lv.height)):
		var sy := cy * t
		if feet_y - sy > PLAIN_REACH or feet_y - sy < t * 0.5:
			continue
		var reach := sy - at.y
		if reach < t * 0.5 or reach > KICK_REACH:
			continue
		for cx in range(maxi(c_at.x - 9, 1), mini(c_at.x + 10, lv.width - 1)):
			var ch := lv.ch_str(cx, cy)
			if not (Level.SOLID_CELL.contains(ch) or ch == "=") or Level.SOLID_CELL.contains(lv.ch_str(cx, cy - 1)) \
					or Level.SOLID_CELL.contains(lv.ch_str(cx, cy - 2)):
				continue
			var sx := (cx + 0.5) * t
			var d := absf(sx - p.position.x) + absf(sx - at.x) + (0.0 if reach <= PLAIN_REACH else 600.0)
			if d < best_d:
				best_d = d
				best = Vector2(sx, sy)
	return best


## Whether the floor ends just ahead, that way (the end of a ledge).
static func _edge_ahead(p: Player, w: World, dir: float) -> bool:
	var c := _cell(p.position.x + dir * (Tuning.BODY_W * 0.5 + 6.0), p.position.y + Tuning.FEET_Y + 4.0)
	var ch := w.level.ch_str(c.x, c.y)
	return not Level.SOLID_CELL.contains(ch) and ch != "="


## Where to jump from to get up onto the surface at `at`: a one-way ledge, from anywhere under
## it (you jump up through those); a solid platform, from just past its nearer end (its underside
## would stop you). INF: jump from right here.
static func _launch_spot(p: Player, w: World, at: Vector2) -> Vector2:
	var c := _cell(at.x, at.y + 4.0)
	var lv := w.level
	if not Level.SOLID_CELL.contains(lv.ch_str(c.x, c.y)):
		if lv.ch_str(c.x, c.y) != "=":
			return Vector2.INF
		var x0 := c.x
		var x1 := c.x
		while lv.ch_str(x0 - 1, c.y) == "=":
			x0 -= 1
		while lv.ch_str(x1 + 1, c.y) == "=":
			x1 += 1
		var lo := (x0 + 0.4) * Level.TILE
		var hi := (x1 + 0.6) * Level.TILE
		return Vector2(clampf(p.position.x, lo, hi), p.position.y)
	var a := c.x
	var b := c.x
	while Level.SOLID_CELL.contains(lv.ch_str(a - 1, c.y)) and a > c.x - 12:
		a -= 1
	while Level.SOLID_CELL.contains(lv.ch_str(b + 1, c.y)) and b < c.x + 12:
		b += 1
	var left := (a - 0.6) * Level.TILE
	var right := (b + 1.6) * Level.TILE
	if Level.SOLID_CELL.contains(lv.ch_str(a - 1, c.y + 1)) or a <= 2:
		left = -INF  # (a wall on that side)
	if Level.SOLID_CELL.contains(lv.ch_str(b + 1, c.y + 1)) or b >= lv.width - 3:
		right = INF
	if left == -INF and right == INF:
		return Vector2.INF
	var go_left := right == INF or (left != -INF and absf(p.position.x - left) < absf(p.position.x - right))
	return Vector2(left if go_left else right, p.position.y)


## A fresh press of `b` (a button held since last tick doesn't press again).
static func _tap(p: Player, b: int) -> int:
	return 0 if p.input.is_held(b) else b


## Slow wits: a low-skill bot only looks up now and then.
static func _notices(p: Player, w: World) -> bool:
	return p.bot_skill >= DODGE_FROM or p.bot_traits & CAUTIOUS != 0 or (w.tick_count + p.slot * 5) % (1 + (9 - p.bot_skill) * 2) == 0


## Coin Rush: the nearest coin anywhere (not just close by); none about, bounce on the
## richest rival's head (it knocks two of their coins loose).
static func _play_coins(p: Player, w: World) -> Vector3:
	var best: Entity = null
	var least := INF
	for e: Entity in w.bot_list("coin"):
		if not e.alive or (e.type != "coin" and e.type != "loose_coin"):
			continue
		var d := p.position.distance_to(e.position)
		if d >= least:
			continue
		for q in w.players:  # (one somebody else is about to get isn't worth the run)
			if q != p and not q.dead and q.position.distance_to(e.position) < d * 0.7:
				d += 200.0
				break
		if d < least:
			least = d
			best = e
	if best != null:
		return _go_to(p, w, best.position)
	var rich: Player = null
	for q in w.players:
		if q != p and not q.dead and (rich == null or float(w.minigame.scores.get(q.slot, 0.0)) > float(w.minigame.scores.get(rich.slot, 0.0))):
			rich = q
	return _go_to(p, w, rich.position + Vector2(0, -120)) if rich != null else Vector3.ZERO


## King of the Hill: onto the lit hill, and up on whoever's on it (the highest one scores).
static func _play_king(p: Player, w: World) -> Vector3:
	var m := w.minigame
	if m._hills.is_empty():
		return NO_PLAN
	var zone: Rect2 = m._hills[m._hill].zone()
	var on := zone.has_point(p.position + Vector2(0, Tuning.FEET_Y - 4.0))
	if on and m.king == p.slot:
		return Vector3.ZERO  # (on top: hold still)
	for q in w.players:  # someone else up there: climb on them
		if q != p and not q.dead and m.king == q.slot and zone.grow(40.0).has_point(q.position + Vector2(0, Tuning.FEET_Y)):
			return _go_to(p, w, q.position + Vector2(0, -110))
	return _go_to(p, w, Vector2(zone.get_center().x, zone.end.y))


## Last One Standing: out of every meteor and lightning column, over the boulder, over (or under)
## the laser, and up high before a flood. Otherwise it stays near the middle, ready to move.
static func _play_survival(p: Player, w: World) -> Vector3:
	var m := w.minigame
	var ar: Rect2 = m._arena()
	var feet := p.position.y + Tuning.FEET_Y
	var goal := Vector2(ar.get_center().x + (p.slot % 3 - 1) * 160.0, feet)
	var jump := false
	var sees := _notices(p, w)
	for h: Array in m.hazards:
		var kind := int(h[0])
		var warn: float = h[1]
		match kind:
			Minigame.FLOOD:  # get up on something above the water line
				var top := _surface_above(w, p.position.x, float(h[3]) - 8.0, ar)
				if top != Vector2.INF:
					goal = top
			Minigame.BOULDER:
				var bx: float = h[4]
				var coming := (p.position.x - bx) * float(h[3]) > 0.0
				if warn <= 0.0 and coming and absf(p.position.x - bx) < 190.0 and feet > m.floor_y - 20.0:
					jump = true
			Minigame.LASER:
				var y: float = h[3]
				if warn < 0.28 and absf(y - (feet - 40.0)) < 60.0:
					jump = true
	for h: Array in m.hazards:  # last, and most important: never stand in a column
		var kind := int(h[0])
		if (kind == Minigame.STRIKE or kind == Minigame.BOLT) and float(h[1]) < 2.0 and sees:
			var cx: float = h[3]
			var half: float = float(h[4]) + Tuning.BODY_W + 26.0
			if absf(goal.x - cx) < half:
				var left := cx - half
				var right := cx + half
				goal.x = left if absf(p.position.x - left) < absf(p.position.x - right) and left > ar.position.x + 20.0 else right
				if goal.x > ar.end.x - 20.0:
					goal.x = left
	var out := _go_to(p, w, goal)
	if jump and p.grounded and sees:
		p.bot_jump = JUMP_HOLD
		out.z = int(out.z) | InputFrame.JUMP
	return out


## The nearest standable top at or above `y` (px), near `x`, inside the arena.
static func _surface_above(w: World, x: float, y: float, ar: Rect2) -> Vector2:
	var best := Vector2.INF
	var row := floori(y / Level.TILE)
	for cy in range(row, maxi(row - 8, 0), -1):
		for cx in range(floori(ar.position.x / Level.TILE), floori(ar.end.x / Level.TILE)):
			if Level.STANDABLE.contains(w.level.ch_str(cx, cy)) and not Level.SOLID_CELL.contains(w.level.ch_str(cx, cy - 1)):
				var at := Vector2((cx + 0.5) * Level.TILE, cy * Level.TILE)
				if best == Vector2.INF or absf(at.x - x) + (y - at.y) * 0.3 < absf(best.x - x) + (y - best.y) * 0.3:
					best = at
		if best != Vector2.INF:
			return best
	return best


## The Floor Is Lava: always up. The nearest ledge a few rows higher, then the next.
static func _play_lava(p: Player, w: World) -> Vector3:
	var feet_row := floori((p.position.y + Tuning.FEET_Y + 4.0) / Level.TILE)
	var best := Vector2.INF
	for up in [9, 8, 7, 6, 5, 4, 3, 2]:  # (well up the tower: the route map chains the hops there)
		var cy: int = feet_row - int(up)
		for cx in range(2, w.level.width - 2):
			if Level.STANDABLE.contains(w.level.ch_str(cx, cy)) and not Level.SOLID_CELL.contains(w.level.ch_str(cx, cy - 1)) \
					and not (w.level.ch_str(cx, cy) == "X" and w.level.blocks.has(Vector2i(cx, cy)) and (w.level.blocks[Vector2i(cx, cy)] as Level.Block).crack_t >= 0.0):
				var at := Vector2((cx + 0.5) * Level.TILE, cy * Level.TILE)
				if best == Vector2.INF or absf(at.x - p.position.x) < absf(best.x - p.position.x):
					best = at
		if best != Vector2.INF and up > 3 and not Nav.reachable(p, w, best):
			best = Vector2.INF  # (no way up there from here: a lower one)
		if best != Vector2.INF:
			break
	if best == Vector2.INF:
		return _go_to(p, w, Vector2(w.level.main_rect.get_center().x, p.position.y - 300.0))
	return _go_to(p, w, best)  # (the route map finds the way up onto it)


## Crumble Tumble: keep moving across intact blocks, off any that are cracking, and pick a spot
## away from the others.
static func _play_crumble(p: Player, w: World) -> Vector3:
	var feet_cell := _cell(p.position.x, p.position.y + Tuning.FEET_Y + 4.0)
	var best := Vector2.INF
	var best_score := INF
	for at: Vector2i in w.level.blocks:
		var blk: Level.Block = w.level.blocks[at]
		if blk.kind != "X" or blk.crack_t >= 0.0 or absf(at.y - feet_cell.y) > 4:
			continue
		var spot := Vector2((at.x + 0.5) * Level.TILE, at.y * Level.TILE)
		var d := absf(spot.x - p.position.x) + absf(at.y - feet_cell.y) * 90.0
		if at.x == feet_cell.x:
			d += 120.0  # (not the one it's on: keep moving)
		for q in w.players:
			if q != p and not q.dead and q.position.distance_to(spot) < 100.0:
				d += 150.0
		if at.y < feet_cell.y:
			d += 400.0  # (up is hard)
		if d < best_score:
			best_score = d
			best = spot
	if best == Vector2.INF:
		return Vector3.ZERO
	return _go_to(p, w, best, false)


## Paint Party: the nearest surface that isn't its colour yet (floors, and the wall faces beside
## them: it slides down walls to paint them), and a ground pound onto a stretch of fresh floor.
const RIVAL_LEAN := 110.0         # px further off a rival it isn't after seems (none to three of these)
const PAINT_GIVE_UP := 3.0  # seconds without getting any closer to a spot before it gives up on it...
const PAINT_SKIP_TICKS := 900  # ...and leaves it alone this long (15 s)


static func _play_paint(p: Player, w: World) -> Vector3:
	var m := w.minigame
	var who: int = m._painter(p)
	# a spot it can't get to (a wall too tall to climb, say) - slid down and jumped at for a few
	# seconds without getting there: leave it alone for a while and pick another
	var spot := _cell(p.bot_dir, p.bot_x + 4.0)
	var there := absf(p.bot_dir - p.position.x) < 40.0 and absf(p.bot_x - (p.position.y + Tuning.FEET_Y)) < 24.0
	var gap := Vector2(p.bot_dir, p.bot_x).distance_to(p.position + Vector2(0, Tuning.FEET_Y))
	if there or p.bot_x == 0.0 or gap < p.bot_help - 48.0:  # (getting closer: a long run there is fine)
		p.bot_wait = 0.0
		p.bot_help = gap
	else:
		p.bot_wait += 1.0 / 60.0
	var give_up := p.bot_wait > PAINT_GIVE_UP
	if give_up:
		p.bot_skip[spot] = w.tick_count + PAINT_SKIP_TICKS
		p.bot_wait = 0.0
	if give_up or w.tick_count % 20 == p.slot % 20 or p.bot_x == 0.0:  # (a new target now and then, not every tick)
		var best := Vector2.INF
		var best_d := INF
		var c0 := _cell(p.position.x, p.position.y)
		for cy in range(1, mini(c0.y + 6, w.level.height)):  # (all the way up: it climbs; not the top of the ceiling)
			for cx in range(2, w.level.width - 2):
				var ch := w.level.ch_str(cx, cy)
				if not Minigame.PAINTABLE.contains(ch) or Level.SOLID_CELL.contains(w.level.ch_str(cx, cy - 1)):
					continue
				if int(m.paint.get(Vector3i(cx, cy, Minigame.PAINT_TOP), -1)) == who \
						or int(p.bot_skip.get(Vector2i(cx, cy), 0)) > w.tick_count:
					continue
				var at := Vector2((cx + 0.5) * Level.TILE, cy * Level.TILE)
				var d := absf(at.x - p.position.x) + maxf(p.position.y - at.y, 0.0) * 1.5 + absf(at.y - p.position.y) * 0.5
				for q in w.players:  # (somewhere nobody else is: it doesn't fight over a tile)
					if q != p and not q.dead and q.position.distance_to(at) < 160.0:
						d += 400.0
				if absf(at.x - p.position.x) < 40.0 and absf(at.y - (p.position.y + Tuning.FEET_Y)) < 20.0:
					d += 60.0  # (the one underfoot gets painted anyway)
				if d < best_d:
					best_d = d
					best = at
		var was := Vector2(p.bot_dir, p.bot_x)
		p.bot_dir = best.x if best != Vector2.INF else w.level.main_rect.get_center().x
		p.bot_x = best.y if best != Vector2.INF else p.position.y
		if Vector2(p.bot_dir, p.bot_x) != was:
			p.bot_wait = 0.0  # (a new spot: a fresh few seconds to get there)
			p.bot_help = INF
	var out := _go_to(p, w, Vector2(p.bot_dir, p.bot_x))
	if not p.grounded and p.velocity.y > 120.0 and p.pound == Player.Pound.NONE and absf(p.bot_dir - p.position.x) < 40.0 \
			and p.position.y + Tuning.FEET_Y < p.bot_x - 24.0 and p.bot_skill >= 4:  # (from over it, not from under it)
		out.z = int(out.z) | _tap(p, InputFrame.POUND)  # (splat!)
	return out


## Gladiator Waves: the nearest enemy, stomp it or spin it.
static func _play_waves(p: Player, w: World) -> Vector3:
	var near: Enemy = _enemy_near(p.position, w, 4000.0)
	if near == null:
		return _go_to(p, w, Vector2(w.level.main_rect.get_center().x, p.position.y), false)
	var close := absf(near.position.x - p.position.x) < World.SPIN_REACH + 4.0 and absf(near.position.y - p.position.y) < 60.0
	var extra := _tap(p, InputFrame.SPIN) if close and near.spin_kills and p.spin_cd <= 0.0 else 0
	var out := _go_to(p, w, near.position + Vector2(0, -20), true, extra)
	if p.grounded and absf(near.position.x - p.position.x) < 150.0 and not near.spin_kills:
		p.bot_jump = JUMP_HOLD  # (up and onto it)
		out.z = int(out.z) | InputFrame.JUMP
	return out


## Laser Tag: line up level with the nearest rival, at a range, face them and fire; hop about so
## it's harder to tag.
static func _play_laser_tag(p: Player, w: World) -> Vector3:
	var foe := _nearest_rival(p, w)
	if foe == null:
		return Vector3.ZERO
	var dx := foe.position.x - p.position.x
	var level := absf(foe.position.y - p.position.y) < 36.0
	var keep := signf(-dx) * 260.0 if absf(dx) < 200.0 else 0.0  # (not too close)
	var out := _go_to(p, w, Vector2(foe.position.x + keep, foe.position.y), true)
	if level and p.power_cd <= 0.0:
		var face := signf(dx)
		if int(p.facing) != int(face):
			out.x = face  # (turn to them first)
		else:
			out.z = int(out.z) | _tap(p, InputFrame.SPIN)
	if p.grounded and (w.tick_count + p.slot * 17) % 70 == 0:
		p.bot_jump = JUMP_HOLD / 2
		out.z = int(out.z) | InputFrame.JUMP
	return out


## Rugby: a loose ball, go and GRAB it; carrying it, run for the other team's end zone; a
## teammate carrying it, run ahead with them; a rival carrying it, chase them down (a touch drops it).
static func _play_rugby(p: Player, w: World) -> Vector3:
	var m := w.minigame
	if m._zones.size() < 2:
		return NO_PLAN
	var team := Minigame.team_of(p.slot)
	var goal: Rect2 = (m._zones[1] as Entity).zone() if team == 0 else (m._zones[0] as Entity).zone()
	if m.held.has(p.slot):  # (a jog, not a sprint, with the ball: it can be caught)
		return _go_to(p, w, Vector2(goal.get_center().x, goal.end.y), p.bot_skill >= 9)
	for slot in m.held:
		var c: Player = w._player(int(slot))
		if c == null or c.dead:
			continue
		if Minigame.team_of(int(slot)) == team:  # escort: a little ahead of the carrier, toward the goal...
			var dir := signf(goal.get_center().x - c.position.x)
			if (p.position.x - c.position.x) * dir > 0.0:
				return _go_to(p, w, Vector2(c.position.x + dir * 140.0, c.position.y))
			return Vector3.ZERO  # (...but not trailing right behind them, walling off the chasers)
		# tackle: cut them off (aim ahead of them, toward where they're running) and roll to catch up
		var their_goal: Rect2 = (m._zones[1] as Entity).zone() if Minigame.team_of(int(slot)) == 0 else (m._zones[0] as Entity).zone()
		var run_dir := signf(their_goal.get_center().x - c.position.x)
		var behind := (c.position.x - p.position.x) * run_dir > 0.0
		var t := _go_to(p, w, c.position + Vector2(run_dir * (60.0 if behind else -10.0), 0.0), true, 0, false)  # (no hopping out of their way)
		if behind and absf(c.position.x - p.position.x) > 90.0 and p.grounded:
			t.z = _roll_tech(p, w, t.x, int(t.z), null)
		return t
	for e: Entity in w.bot_list("dodgeball"):
		if e.type == "dodgeball" and e.alive and e.loose():
			if p.position.distance_to(e.position) < 60.0:
				return Vector3(0.0, 0.0, _tap(p, InputFrame.GRAB))
			return _go_to(p, w, e.position)
	return NO_PLAN


## A wall, a gap or a hazard just ahead: worth a jump.
## A spring just ahead on the floor that way: jump over it, or it bounces you straight up and down
## on it for ever.
static func _spring_ahead(p: Player, w: World, dir: float) -> bool:
	var feet := p.position.y + Tuning.FEET_Y
	for e: Entity in w.bot_list("spring"):
		if e.type == "spring" and e.alive and absf(e.position.y - feet) < 40.0 and (e.position.x - p.position.x) * dir > 0.0 \
				and absf(e.position.x - p.position.x) < 70.0:
			return true
	return false


static func _blocked(p: Player, w: World, dir: float, drop := true) -> bool:
	var l := w.level
	var feet := p.position.y + Tuning.FEET_Y
	var ahead := p.position.x + dir * 44.0
	if l.is_solid_cell(_cell(ahead, feet - 10.0)) or l.is_solid_cell(_cell(ahead, feet - 46.0)):
		return true
	var danger := Rect2(ahead - 14.0, feet - 12.0, 28.0, 60.0)
	if l.touches(danger, "^") or l.touches(danger, "~"):
		return true
	_level_cache(w)
	for r: Rect2 in _lv_hazards:  # (spike traps that are up, saws, fire bars: over them too)
		if r.intersects(danger):
			return true
	if _spring_ahead(p, w, dir):
		return true
	for q in _lv_standing:  # (someone in the way, walking into it: over them, or they'd push against each other for ever)
		if q != p and q.velocity.x * dir < 120.0 and p.carried != q and absf(q.position.y - p.position.y) < 30.0 \
				and (q.position.x - p.position.x) * dir > 0.0 and absf(q.position.x - p.position.x) < Tuning.BODY_W + 18.0:
			return true
	if not drop:
		return false  # (a gap's not in its way: it's what it's here to jump)
	for down in [8.0, 72.0, 136.0]:  # (a drop of a couple of tiles is just a step down)
		if l.can_stand_at(Vector2(ahead, feet + down)):
			return false
	return true


## Ground within a couple of tiles under it (no ground: an air jump is worth it).
static func _floor_below(p: Player, w: World) -> bool:
	var feet := p.position.y + Tuning.FEET_Y
	for down in [8.0, 72.0, 136.0, 200.0]:
		if w.level.can_stand_at(Vector2(p.position.x + p.velocity.x * 0.2, feet + down)):
			return true
	return false


static func _cell(x: float, y: float) -> Vector2i:
	return Vector2i(floori(x / Level.TILE), floori(y / Level.TILE))


## The first human still in play, a bubble included (go and pop them).
static func _leader(w: World, p: Player) -> Player:
	_level_cache(w)
	if not _lv_there.is_empty():
		var there := _lv_there
		if there.size() > 1:
			var mates: Array[Player] = there.filter(func(q: Player) -> bool: return Pvp.allies(p, q))  # (a bot sticks with its own team)
			there = mates if not mates.is_empty() else there
		return BotRun.mind(p).choose(there, p.bot_follow, p.bot_owners, int(_lv_line.get(p.slot, 0)),
			p.position, func(q: Player) -> Vector2: return q.position, w.tick_count) as Player
	var best: Player = null
	var mate: Player = null  # (a bot sticks with its own team)
	for q in _lv_people:
		if not q.out and (not q.dead or q.bubble):
			if best == null or q.slot < best.slot:
				best = q
			if Pvp.allies(p, q) and (mate == null or q.slot < mate.slot):
				mate = q
	return mate if mate != null else best


## Something nasty close by.
static func _trouble(p: Player, w: World) -> bool:
	_level_cache(w)
	for e in _lv_foes:
		if e.harmful and absf(e.position.x - p.position.x) < 520.0 and absf(e.position.y - p.position.y) < 300.0:
			return true
	return false


static func _map_trouble(p: MapPlayer, map: Node) -> bool:
	return map.enemies != null and map.enemies.nearest(p.global_position, 6.0) != null


## Who a Rival or Aggressive bot goes after: Aggressive, the nearest player not on its team; Rival,
## the nearest of the players who manage it (nobody ticked: any person). null: nobody (or neither).
static func _foe_for(p: Player, w: World) -> Player:
	var aggressive := p.bot_traits & AGGRESSIVE != 0
	var rival := p.bot_traits & RIVAL != 0
	if not aggressive and not rival:
		return null
	var best: Player = null
	for q in w.players:
		if q == p or q.dead or q.finished or Pvp.allies(p, q) or BotBonds.spares(p, q, w.tick_count):
			continue
		var ok := aggressive
		if not ok and rival:
			ok = (q.slot >= 0 and p.bot_owners & (1 << q.slot) != 0) if p.bot_owners != 0 else not is_bot(int(w._devices.get(q.slot, 0)))
		if ok and (best == null or p.position.distance_squared_to(q.position) < p.position.distance_squared_to(best.position)):
			best = q
	return best


## A minigame with PvP on: a Rival or Aggressive bot plays the game, but lands a hit on its foe when
## they're right there (a spin up close, steering onto their head from above) - the game comes first.
static func _skirmish(p: Player, w: World, out: Vector3) -> Vector3:
	if w.minigame == null or w.minigame.pvp() or not Pvp.on(w) or p.carried != null:
		return out
	var foe := _foe_for(p, w)
	if foe == null:
		return out
	var d := foe.position - p.position
	if absf(d.x) < SPIN_REACH and absf(d.y) < 50.0 and p.spin_cd <= 0.0:
		out.x = signf(d.x) if absf(d.x) > 4.0 else out.x
		out.z = int(out.z) | _tap(p, InputFrame.SPIN)  # (whack)
	elif not p.grounded and d.y > 20.0 and absf(d.x) < 140.0 and p.velocity.y > 0.0:
		out.x = signf(d.x) if absf(d.x) > 6.0 else 0.0  # (coming down: onto their head...)
		if absf(d.x) < 30.0 and p.pound == Player.Pound.NONE:
			out.z = int(out.z) | InputFrame.POUND  # (...with a pound: a plain landing would only stack on them)
	return out


## Who to go for: the nearest, but each bot leans its own way (a new lean every few seconds), so they don't all pile onto
## the same one.
static func _nearest_rival(p: Player, w: World, humans_first := false) -> Player:
	var best: Player = null
	var least := INF
	for q in w.players:
		if q == p or q.dead or Pvp.allies(p, q) or (humans_first and is_bot(int(w._devices.get(q.slot, 0)))):
			continue
		var d := p.position.distance_to(q.position) + RIVAL_LEAN * BotMind.pick(p.slot, w.tick_count / 360, 4, 90 + q.slot)
		if d < least:
			least = d
			best = q
	return best if best != null or not humans_first else _nearest_rival(p, w)


## A human with their hands up (holding GRAB) close enough to throw `p`'s rider to.
static func _catcher(p: Player, w: World) -> Player:
	var best: Player = null
	var reach := Tuning.PASS_RANGE
	_level_cache(w)
	for c in _lv_people:
		if c == p or c == p.carried or c.dead or c.finished or c.carrier != null or c.carried != null or c.mount != "" \
				or c.is_warping() or not c.input.is_held(InputFrame.GRAB):
			continue
		var d := c.position - p.position
		if d.length() < reach and absf(d.y) <= Tuning.PASS_RANGE * 0.6:
			best = c
			reach = d.length()
	return best


## ...and on an island.
static func _map_catcher(p: MapPlayer, map: Node) -> MapPlayer:
	var best: MapPlayer = null
	var reach := MapStacking.PASS_RANGE
	for c: MapPlayer in map.players:
		if c == p or c.out or c.bubble or c.held_item >= 0 or c.carrier != null or c.carried != null or c.mount != "" \
				or not c.input.is_held(InputFrame.GRAB) or is_bot(int(map._devices.get(c.slot, 0))):
			continue
		var d := c.global_position - p.global_position
		if d.length() < reach and absf(d.y) <= MapStacking.PASS_RANGE * 0.6:
			best = c
			reach = d.length()
	return best


## The red flag (the finish you grab), if this level has one.
static func _red_flag(w: World) -> Entity:
	for e: Entity in w.bot_list("goal"):
		if e.type == "goal_interact" and e.alive:
			return e
	return null


## Someone standing right in the way.
static func _friend_ahead(p: Player, w: World, dir: float) -> bool:
	_level_cache(w)
	for q in _lv_standing:
		if q != p:
			var off := q.position - p.position
			if off.x * dir > 0.0 and absf(off.x) < 70.0 and absf(off.y) < 40.0:
				return true
	return false


## The nearest Rival bot threatening a human (near `lead`, or near this bot).
static func _rival_near(p: Player, w: World, lead: Player) -> Player:
	var best: Player = null
	var best_d := INF
	_level_cache(w)
	for q in _lv_bots:
		if q == p or q.dead or q.bot_traits & RIVAL == 0 \
				or Pvp.allies(p, q) or Pvp.allies(lead, q):
			continue
		var d := minf(q.position.distance_to(lead.position), q.position.distance_to(p.position))
		if d < GUARD_REACH * 1.5 and d < best_d:
			best_d = d
			best = q
	return best


## The nearest coin to go for.
static func _coin_near(p: Player, w: World) -> Entity:
	_level_cache(w)
	if _lv_coins_due:  # (only once a Collector asks)
		_lv_coins_due = false
		_lv_coins.clear()
		var i := 0
		for e: Entity in w.bot_list("coin"):
			if e.alive and (e.type == "coin" or e.type == "loose_coin"):
				_lv_coins.append([e.position.x, i, e])
			i += 1
		_lv_coins.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var best: Entity = null
	var best_d := COIN_REACH
	var best_i := -1
	# (the coins sorted along x: from the first within reach to the last; the nearest wins, a tie going to
	# the one first in the level's list, as a plain look through them all would have it)
	var lo := 0
	var hi := _lv_coins.size()
	var from := p.position.x - COIN_REACH
	while lo < hi:
		var mid := (lo + hi) >> 1
		if float(_lv_coins[mid][0]) < from:
			lo = mid + 1
		else:
			hi = mid
	for k in range(lo, _lv_coins.size()):
		var row: Array = _lv_coins[k]
		if float(row[0]) > p.position.x + COIN_REACH:
			break
		var e: Entity = row[2]
		if not e.alive or absf(e.position.y - p.position.y) >= 200.0 or int(p.bot_skip.get(e.id, 0)) > w.tick_count:
			continue
		var d := absf(e.position.x - p.position.x)
		if d < best_d or (d == best_d and best != null and int(row[1]) < best_i):
			if BotPal.taken(p, _lv_bots, e, w.tick_count, p.position.distance_to(e.position)):
				continue  # (another Collector's nearly there)
			best_d = d
			best = e
			best_i = int(row[1])
	return best


## Which bot this is among the bots (so they don't all stand in one spot).
static func _place_in_line(p: Player, w: World) -> int:
	_level_cache(w)
	return int(_lv_line.get(p.slot, 0))


static func _nearest_enemy(p: Player, w: World, dir: float) -> Enemy:
	var best: Enemy = null
	var best_d := INF
	_level_cache(w)
	for en in _lv_foes:
		var off := en.position - p.position
		if absf(off.x) > SPIN_REACH * 1.5 or absf(off.y) > 70.0 or (dir != 0.0 and signf(off.x) != dir):
			continue
		if not en.alive or en.dying or not en.harmful or not en.spin_kills or not en.active:
			continue
		if absf(off.x) < best_d:
			best_d = absf(off.x)
			best = en
	return best


## Bot signals on the world map, as signals() in a level. Attack: there are no enemies
## here, so bots go and smash the nearest closed chest (what's in it is yours). Stack
## and Throw work as in a level: Throw with the stick held goes long that way, with
## the stick centred it goes high.
static func map_signals(map: Node, dt: float) -> void:
	for b: MapPlayer in map.players:
		b.signal_t = maxf(b.signal_t - dt, 0.0)
		b.bot_order_t = maxf(b.bot_order_t - dt, 0.0)
		if b.bot_order == "stack" and b.carrier != null and b.stack_sync > StackSync.FULL / 4:
			b.bot_order_t = maxf(b.bot_order_t, 3.0)  # (moving as one: it stays on for as long as that lasts)
		if b.bot_order_t == 0.0 and b.bot_order != "":
			b.bot_order = ""
	_keep_orders(map.players)
	for p: MapPlayer in map.players:
		if p.bubble or p.out or is_bot(int(map._devices.get(p.slot, 0))):
			continue
		var kind := asked(p.input)
		if kind != "":
			_map_signal(p, kind)
			take_command(p, kind, _map_bots_of(p, map), _map_nearest_free(p, map), map)


static func _map_signal(p: MapPlayer, kind: String) -> void:
	p.signal_kind = kind
	p.signal_t = SIGNAL_SHOW
	Sfx.play(&"ui_move", p.global_position, 1.3)


static func _map_lift_plan(b: MapPlayer, lead: MapPlayer, high: bool) -> void:
	b.bot_plan = "lift"
	b.bot_wait = 0.0
	b.bot_from = lead.slot
	b.bot_high = high
	var stick := DetMath.yaw(Vector3(lead.input.move_x, 0.0, lead.input.move_y), lead.input.yaw)  # (the stick points where their camera does)
	b.bot_aim = stick.normalized() if stick.length() > 0.3 else lead.face_dir


static func _map_bots_of(p: MapPlayer, map: Node) -> Array:
	var out: Array = []
	if map.get("game") != null:
		return out  # (a party game in 3D: they're busy playing it)
	for b: MapPlayer in map.players:
		if b != p and is_bot(int(map._devices.get(b.slot, 0))) and not b.bubble and not b.out \
				and obeys(b, p.slot, bool(Session.rule("pvp")), null):
			out.append(b)
	return out


static func _map_nearest_free(p: MapPlayer, map: Node) -> MapPlayer:
	var best: MapPlayer = null
	for b: MapPlayer in _map_bots_of(p, map):
		if b.carrier == null and b.carried == null and b.bot_order != "stack" and (best == null
				or b.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = b
	return best


## Whoever a bot's chest belongs to: the player who sent it, else the first human.
static func loot_for(p: MapPlayer, map: Node) -> MapPlayer:
	if not is_bot(int(map._devices.get(p.slot, 0))):
		return p
	var first: MapPlayer = null
	for q: MapPlayer in map.players:
		if q.slot == p.bot_from:
			return q
		if first == null and not is_bot(int(map._devices.get(q.slot, 0))):
			first = q
	return first if first != null else p


## The nearest closed chest within reach of `at`.
static func _closed_chest(at: Vector3, map: Node) -> Dictionary:
	var best: Dictionary = {}
	var best_d := MAP_CHEST_REACH
	for c: Dictionary in map._chests:
		if c.opened:
			continue
		var d: float = at.distance_to(c.at)
		if d < best_d:
			best_d = d
			best = c
	return best


## What every bot on the map works out the same way, once a tick (not once a bot): the first human (who they
## follow), each bot's place in line behind them, and the enemy nearest each one a Protector guards.
static var _map_at := Vector2i(-1, -1)  # (the map's instance, its tick) the cache is for
static var _map_lead: MapPlayer = null
static var _map_line := {}              # slot -> bots with lower slots
static var _map_guard := {}             # leader's slot -> the enemy nearest them (or null)
static var _map_people: Array = []      # the people, in slot order...
static var _map_bots: Array = []        # ...and the bots
static var _map_there: Array = []       # the people who're still in it (everyone, if they're all out)
static var _map_where := PackedVector3Array()  # where everyone is (map.players, in that order)
static var _map_trail := {}             # a person's slot -> [the node they were last stood at, whether they've jumped since] (MapNav.learn)


static func _map_cache(map: Node) -> void:
	var at := Vector2i(map.get_instance_id() % 1000000007, int(map.tick))
	if at == _map_at:
		return
	_map_at = at
	_map_lead = null
	_map_line.clear()
	_map_guard.clear()
	_map_people.clear()
	_map_bots.clear()
	_map_where.clear()
	for q: MapPlayer in map.players:
		_map_where.append(q.global_position)
	var bots := 0
	var order: Array = map.players.duplicate()
	order.sort_custom(func(a: MapPlayer, b: MapPlayer) -> bool: return a.slot < b.slot)
	for q: MapPlayer in order:
		if is_bot(int(map._devices.get(q.slot, 0))):
			_map_line[q.slot] = bots
			_map_bots.append(q)
			bots += 1
		else:
			_map_people.append(q)
			if _map_lead == null:
				_map_lead = q
	_map_there = _map_people.filter(func(q: MapPlayer) -> bool: return not q.out)
	if _map_there.is_empty():
		_map_there = _map_people
	if _map_people.is_empty() and not _map_bots.is_empty():  # (nobody real here: one of them leads - BotCaptain)
		_map_there = [BotCaptain.choose(_map_bots, int(map.tick))]
	if map.get("game") != null or map.collide == null:
		return
	BotPal.watch_map(map)
	BotBonds.watch(map.players, _map_bots, int(map.tick))
	BotLessons.watch(Session.map_path if not bool(map.call("in_section")) else str((map.section as Dictionary).get("key", "3d")), _map_bots, map)
	var nav := MapNav.of(map)
	nav.work(int(map.tick))
	for q: MapPlayer in _map_people:  # (what people manage, bots can: it learns their ways)
		var was: Array = _map_trail.get(q.slot, [-1, false])
		if q.bubble or q.carrier != null or q.mount != "" or q.thrown:
			_map_trail[q.slot] = [-1, false]
		elif q.grounded():
			var id := nav.id_of(nav.md.cell_of(q.global_position))
			if id != int(was[0]):
				if nav.open(id) and absf(nav.spot(id).y + MapPlayer.FEET - q.global_position.y) < 0.9:
					nav.learn(int(was[0]), id, was[1])
					_map_trail[q.slot] = [id, false]
			elif was[1]:
				_map_trail[q.slot] = [id, false]
		elif int(was[0]) >= 0:
			was[1] = true
			_map_trail[q.slot] = was


## Who it goes with on an island: who it's told to (bot_follow), or its managers, or whoever it falls to.
static func _map_leader(p: MapPlayer, map: Node) -> MapPlayer:
	return BotWalk.mind(p).choose(_map_there, p.bot_follow, p.bot_owners, int(_map_line.get(p.slot, 0)),
		p.global_position, func(q: MapPlayer) -> Vector3: return q.global_position, int(map.tick)) as MapPlayer


## A bot's input on the world map: it walks along behind the first human, gives them
## a lift when they ask or get stuck, and takes signals.
static func think_map(p: MapPlayer, map: Node) -> Vector3:
	var m := BotWalk.mind(p)
	var tick := int(map.tick)
	# (just walking along or standing about: what it pressed a moment ago does for another tick or two, in turns)
	var every := 2 if _map_bots.size() < 9 else 3
	if tick > m.calm_at and tick - m.calm_at < every and (tick + p.slot) % every != 0 and p.grounded() and not p.bubble and p.carrier == null \
			and p.carried == null and p.bot_plan == "" and p.bot_order == "" and not p.input.is_held(InputFrame.JUMP):
		_map_cache(map)
		return m.last
	m.ticks = clampi(tick - m.thought_at, 1, 3)
	m.thought_at = tick
	if map.get("game") == null:
		BotBonds.teams(p, map.players, map, bool(Session.rule("pvp")), tick)
	var care := BotLessons.wary(p) if map.get("game") == null else 0.0
	var good := p.bot_skill
	var cares := p.bot_traits
	if care > 0.0:
		p.bot_skill = BotLessons.skill(p, care)
		p.bot_traits |= CAUTIOUS
	var out := _told_map(p, map)
	if care > 0.0:
		p.bot_skill = good
		p.bot_traits = cares
	if p.grounded() and map.get("game") == null:
		out = BotPal.says(m, tick, BotPal.breaks_off(m, tick, p.dance, out, InputFrame.JUMP))
	out = _fresh(out, m, int(out.z) & InputFrame.JUMP != 0 and map.get("game") == null and p.grounded() and not p.in_water)
	m.last = out
	if int(out.z) & ~InputFrame.RUN != 0:
		m.calm_at = -99
	return out


## _told, on an island.
static func _told_map(p: MapPlayer, map: Node) -> Vector3:
	_map_cache(map)
	if _map_people.is_empty() and p.bot_order != "":  # (whoever told it to has gone)
		p.bot_order = ""
	var said := p.bot_order
	if not SOFT.has(said):
		return _think_map(p, map)
	var to: MapPlayer = _in(map.players, p.bot_from)
	if said == "here" and to != null and not to.out and not to.bubble and to.carrier == null and p.carrier == null and p.carried == null and not p.bubble and not p.out \
			and p.mount == "" and map.get("game") == null and map.collide != null and p.global_position.distance_to(to.global_position) > HERE_FAR * MAP_TILES and _map_over_land(to, map):
		BotWalk.forget(BotWalk.mind(p))
		return Vector3(to.slot / 127.0, 0.0, InputFrame.BOT_WARP)
	var was := p.bot_traits
	p.bot_traits = with_follow(was & ~WILFUL | int(SOFT[said]), BotMind.PICK + p.bot_from)
	p.bot_order = ""
	var out := _think_map(p, map)
	p.bot_traits = was
	p.bot_order = said
	return out


## _stand, on an island.
static func _stand_map(p: MapPlayer, map: Node, lead: MapPlayer) -> Vector3:
	if p.bot_order == "copy":
		var way := DetMath.yaw(Vector3(lead.input.move_x, 0.0, lead.input.move_y), lead.input.yaw)  # (the way their camera has it)
		var mv := Vector2(way.x, way.z)
		if p.grounded() and mv.length() > 0.2 and _map_hazard_ahead(p, map, mv.normalized()):
			mv = Vector2.ZERO
		return Vector3(mv.x, mv.y, lead.input.held & COPIES)
	var foe: MapEnemies.Foe = map.enemies.nearest(p.global_position, 1.6) if map.enemies != null and p.grounded() and p.spin_cd <= 0.0 \
		and not p.input.is_held(InputFrame.SPIN) else null
	return Vector3(0.0, 0.0, InputFrame.SPIN if foe != null else 0)


static func _think_map(p: MapPlayer, map: Node) -> Vector3:
	if map.collide == null or float(map.get("_game_results_t")) >= 0.0:  # (still being set up; or it's over)
		return Vector3.ZERO
	if map.get("game") != null:  # (a party game in 3D: its own simple plan - chase, collect, hold, paint)
		return (map.get("game") as MapGame).bot_think(p)
	if p.carrier != null:
		if StackSync.under_person(p, map._devices):  # (someone on its own head brought it up here: it stays under them)
			p.landed_head = -1
			p.bot_plan = ""
			return StackSync.bot_ride(p)
		var busy := BotBusy.island(p, map)
		if busy != BotBusy.NOTHING:  # (picked up in the middle of something: it sees that through first)
			return busy
		if p.landed_head >= 0 and p.bot_plan == "" and map.get("arenas") != null and map.arenas.fighting() != null:
			# (landed on someone's head in a boss fight: off again, to fight)
			return Vector3.ZERO if p.input.is_held(InputFrame.JUMP) else Vector3(0.0, 0.0, InputFrame.JUMP)
		if p.bot_plan == "hop_off":
			p.bot_plan = ""
			return Vector3(0.0, 0.0, InputFrame.JUMP)
		if BotBonds.riding(p):
			_map_cache(map)
			if not BotBonds.enough(p, _bottom(p), _map_trouble(p, map), int(map.tick)):
				p.landed_head = -1
				return StackSync.bot_ride(p)
			if not p.input.is_held(InputFrame.JUMP):
				BotBonds.done(BotWalk.mind(p), int(map.tick))
				return BotWalk.off_head(p, map)
		if StackSync.person(p, map._devices) == null and p.bot_order == "" and not p.input.is_held(InputFrame.JUMP):
			return BotWalk.off_head(p, map)  # (landed on another bot: off again, or they'd both stand there for ever)
		if p.landed_head >= 0 and p.bot_plan == "" and p.bot_order == "" and int(map.tick) - p.landed_head > 12 + p.slot * 3 \
				and not p.input.is_held(InputFrame.JUMP):
			return BotWalk.off_head(p, map)  # (just came down on their head, not picked up: off again)
		return StackSync.bot_ride(p)  # (in step with the bottom)
	_map_cache(map)
	if p.bubble:
		return BotWalk.float_over(p, map)
	var lead: MapPlayer = _map_leader(p, map)
	if p.bot_from >= 0 and (p.bot_order != "" or p.bot_plan == "lift"):
		for q: MapPlayer in map.players:
			if q.slot == p.bot_from:
				lead = q
	if lead == null:
		return Vector3.ZERO
	var up_there = StackSync.person(p, map._devices) if p.carried != null else null
	if p.carried != null and p.carried.carried == null and up_there == null and p.bot_plan != "lift" and map.get("game") == null:
		var calls := _map_catcher(p, map)
		if calls != null:  # someone's calling for them, hands up: turn and pass
			if p.grab_cd > 0.0 or p.input.is_held(InputFrame.GRAB):
				return Vector3.ZERO
			var to := p.unturned(calls.global_position - p.global_position)
			return Vector3(DetMath.atan2(to.x, to.z) / PI, 0.0, InputFrame.GRAB | InputFrame.BOT_AIM)
	if p.carried != null and (p.bot_plan == "lift" or p.bot_order != "" or up_there != null):
		if p.bot_plan != "lift":
			var swim := BotWalk.ashore(p, map, up_there)
			if swim.is_finite():  # (in the water: everyone on its head's brought ashore)
				return swim
			return Vector3.ZERO if up_there == null else StackSync.bot_carry(p, up_there)
		if p.carried != lead:
			return Vector3.ZERO
		p.bot_wait += 1.0 / 60.0
		if p.bot_wait < MAP_THROW_WAIT or p.grab_cd > 0.0 or p.input.is_held(InputFrame.GRAB):
			return Vector3.ZERO
		p.bot_plan = ""
		p.bot_help = 0.0
		var aim := DetMath.atan2(p.bot_aim.x, p.bot_aim.z) / PI  # (act_map turns them that way: MapStacking throws the way you face)
		return Vector3(aim, -1.0 if p.bot_high else 0.0, InputFrame.GRAB | InputFrame.BOT_AIM)
	if p.bot_order in ["wait", "copy", "dance"] and p.bot_plan == "" and not p.in_water:
		p.bot_stuck = 0.0
		BotWalk.mind(p).far_from = -1
		return _stand_map(p, map, lead)
	if lead != p:
		_map_read_the_room(p, map, lead)
	# a boss fight it's shut in with: the 3D boss book (the leader's in there too: the arena pulls everyone in)
	var fight: MapEnemies.Foe = map.arenas.fighting() if map.get("arenas") != null else null
	if fight != null and p.bot_plan == "" and p.bot_order in ["", "attack"] 			and fight.arena.has_point(Vector2(p.global_position.x, p.global_position.z)):
		return MapBossBot.think(p, map, fight)
	var on_to := BotBonds.ride(p, lead, map.players, _map_bots, _map_trouble(p, map), int(map.tick)) as MapPlayer if lead != p and p.bot_plan == "" and p.bot_order == "" else null
	if on_to != null and not p.in_water:  # (up onto a friend: BotBonds)
		if on_to.global_position.distance_to(p.global_position) < MapStacking.GRAB_RANGE:
			return Vector3(on_to.slot / 127.0, 0.0, InputFrame.BOT_CLIMB)
		return BotWalk.go(p, map, BotWalk.feet(on_to), MapStacking.GRAB_RANGE * 0.8, true, map.players)
	if p.bot_plan == "" and p.bot_order == "" and BotBonds.waits(p, _map_bots, int(map.tick)):
		return Vector3.ZERO  # (someone's getting up on it)
	if lead == p and p.bot_plan == "":  # (nobody real here, and it's the one they all go with)
		var down := _map_mate_in_bubble(p, map, p)
		if down != null:
			return BotWalk.go(p, map, down.global_position - Vector3(0.0, MapBubbles.FLOAT + MapPlayer.FEET, 0.0), 0.45, true, map.players)
		BotCaptain.tell(p, map, _map_bots, _map_trouble(p, map), int(map.tick))
		return BotCaptain.island(p, map)

	var goal := lead.global_position
	var near := MAP_FOLLOW
	var spin := false
	if p.bot_plan == "lift":
		near = MapStacking.GRAB_RANGE * 0.7
	elif p.bot_order == "stack":
		near = MapStacking.GRAB_RANGE
	elif p.bot_order == "attack":
		var chest := _closed_chest(lead.global_position, map)
		if chest.is_empty():
			p.bot_order = ""
		else:
			goal = chest.at
			near = 1.0
			spin = true
	var mate := _map_mate_in_bubble(p, map, lead) if p.bot_plan == "" and p.bot_order == "" else null
	if mate != null:  # (someone's been knocked out: back for them, before anything else)
		goal = mate.global_position - Vector3(0.0, MapBubbles.FLOAT, 0.0)
		near = 0.5
	elif p.bot_plan == "" and p.bot_order in ["", "attack"]:
		var foe = _map_foe(p, map, lead)
		if foe != null:
			goal = foe.at
			near = 1.2
			spin = true
	var to := goal - p.global_position
	var flat := Vector2(to.x, to.z)
	var apart := lead.global_position.distance_to(p.global_position)
	var mine := BotWalk.mind(p)
	if apart <= p.bot_warp * MAP_TILES:
		mine.far_from = -1
	elif mine.far_from < 0 or apart < mine.far_best - 2.0:  # (catching up: no need)
		mine.far_from = int(map.tick)
		mine.far_best = apart
	var plain := p.bot_plan == "" and p.bot_order == "" and not spin and mate == null  # (nothing asked of it: just along with them)
	var ends := BotWalk.goal_at(map, MapNav.of(map), lead) if plain and p.bot_traits & SPEEDRUNNER != 0 else Vector3.INF
	if p.bot_traits & WARPS != 0 and not ends.is_finite() and mine.far_from >= 0 and (int(map.tick) - mine.far_from > MAP_FAR_WAIT or apart > p.bot_warp * MAP_TILES * 2.2) \
			and lead.carrier == null and _map_over_land(lead, map):  # (out at sea a warp lands on the shore, still too far: swim)
		BotWalk.forget(BotWalk.mind(p))
		return Vector3(lead.slot / 127.0, 0.0, InputFrame.BOT_WARP)  # (act_map makes the move, on every machine)
	if flat.length() < near and not plain:
		p.bot_stuck = 0.0  # (there: not stuck)
		if p.bot_plan == "lift" and p.grounded() and not p.input.is_held(InputFrame.GRAB):
			return Vector3(0.0, 0.0, InputFrame.GRAB)
		if p.bot_order == "stack":
			return Vector3(lead.slot / 127.0, 0.0, InputFrame.BOT_CLIMB)  # (act_map climbs them on, on every machine)
		if spin and p.spin_cd <= 0.0 and not p.input.is_held(InputFrame.SPIN):
			return Vector3(0.0, 0.0, InputFrame.SPIN)
		return Vector3.ZERO
	var out: Vector3
	var m := BotWalk.mind(p)
	var alone := p.bot_follow == BotMind.NOBODY
	var coin: Variant = BotWalk.coin_for(p, map, lead) if plain and p.bot_traits & COLLECTOR != 0 and not p.in_water \
		and not (lead.velocity.length() > 5.0 and flat.length() > 6.0) else null  # (they're off: no stopping for anything)
	var company := plain and not alone and coin == null and not ends.is_finite() and p.carried == null and not _map_line.has(lead.slot)
	if company:  # (good company: dancing along, a game of tag)
		var fun := BotPal.island(p, map, lead)
		if fun != BotPal.NOTHING:
			m.doing = "fun " + m.fun
			p.bot_stuck = 0.0
			return fun
		BotPal.spots_map(p, map, lead)
	if coin != null:
		out = BotWalk.take(p, map, coin, map.players)
	elif ends.is_finite():  # (the speedrunner: straight there, and by it till they come: the finish is the people's)
		out = BotWalk.go(p, map, ends, 3.2 + 0.4 * (p.slot % 4), true, map.players)
	elif plain and p.bot_traits & GUIDE != 0 and not alone:
		out = BotWalk.lead_on(p, map, lead, map.players, _map_bots)
	elif plain and (alone or p.bot_traits & ROAMER != 0) and not (p.bot_traits & WARPS != 0 and not alone and flat.length() > p.bot_warp * MAP_TILES * 0.75):
		out = BotWalk.roam(p, map, BotWalk.feet(p) if alone else BotWalk.feet(lead), 14.0 if alone else p.bot_warp * MAP_TILES * 0.6, map.players)
	elif company and BotPal.zooms(m, p.slot, p.bot_traits, _map_bots, BotPal.antics(lead.slot), apart < 6.5, int(map.tick)):
		out = BotWalk.lead_on(p, map, lead, map.players, _map_bots)  # ("race you!")
	elif plain:
		out = BotWalk.follow(p, map, lead, map.players, _map_bots)
		if company and p.grounded() and int(out.z) & InputFrame.JUMP == 0 and Vector2(p.velocity.x, p.velocity.z).length() > 3.0 \
				and BotPal.skips(m, p.slot, p.bot_traits, BotPal.antics(lead.slot), not lead.grounded() and lead.velocity.y > 2.0 and apart < 4.0, int(map.tick)):
			var at := BotWalk.feet(p)
			if MapNav.of(map).straight(at, at + Vector3(p.velocity.x, 0.0, p.velocity.z).normalized() * 3.4):
				out.z = int(out.z) | InputFrame.JUMP
	else:
		out = BotWalk.go(p, map, goal - Vector3(0.0, MapPlayer.FEET, 0.0), near * 0.9, true, map.players)
	# stuck (been trying other ways round and not getting anywhere): along to their leader, whatever its traits
	p.bot_stuck = float(m.shuts) * 0.9 if m.shuts > 1 else 0.0
	if p.bot_stuck > MAP_STUCK and not alone and lead.carrier == null and _map_over_land(lead, map):
		p.bot_stuck = 0.0
		BotWalk.forget(m)
		m.leave_be = int(map.tick) + 300  # (no getting to whoever it was after in their bubble: they'll drift over)
		return Vector3(lead.slot / 127.0, 0.0, InputFrame.BOT_WARP)
	if p.bot_traits & CLOWN != 0 and p.bot_skill <= 3 and p.grounded() and hash([p.slot, int(map.get("tick")) / 45]) % 7 == 0:  # (the map's own tick: the same every run)
		out.z = int(out.z) | InputFrame.JUMP  # (goofing around on the way)
	return out


const MAP_FAR_WAIT := 120  # ticks too far off without catching up: then it warps
const MAP_STUCK := 2.5  # seconds pushing on without moving: a bot warps along


## Is the leader over land (somewhere a warp would put a bot beside them)? Out over the sea or a pool, a warp
## would land on the nearest shore - and with them still too far off, warp again the next tick, every tick.
static func _map_over_land(lead: MapPlayer, map: Node) -> bool:
	var c: Vector2i = map.map.cell_of(lead.global_position)
	return map.map.has_land(c.x, c.y)


## Something just ahead to hop over: molten lava, or a spike trap that's up (MapGrounds, MapThings).
static func _map_hazard_ahead(p: MapPlayer, map: Node, mv: Vector2) -> bool:
	var ahead := p.global_position + Vector3(mv.x, 0.0, mv.y) * (0.9 + 0.17 * Vector2(p.velocity.x, p.velocity.z).length())  # (running: sooner)
	var c: Vector2i = map.map.cell_of(ahead)
	if map.map.ground_at(c.x, c.y) == MapData.MOLTEN:
		return true
	if map.things == null:
		return false
	for th: Dictionary in map.things.spike_traps:
		if bool(th.on):
			var half := clampi(int((th.entity as Dictionary).get("w", 1)), 1, 16) * MapData.CELL * 0.5
			if absf(ahead.x - (th.at as Vector3).x) < half and absf(ahead.z - (th.at as Vector3).z) < MapData.CELL * 0.5:
				return true
	return false


## Someone floating in a bubble for this bot to go back for, as in a level (_mate_in_bubble): the nearest free bot goes -
## two of them for a person - and the rest stay with whoever they're with. (A dark one's the chapel's: MapBubbles.)
static func _map_mate_in_bubble(p: MapPlayer, map: Node, lead: MapPlayer) -> MapPlayer:
	var peace := not bool(Session.rule("pvp"))  # (PvP off: everyone's helped, whatever their team)
	if not peace and (p.bot_traits & RIVAL != 0 or (not Session.teams_on() and p.bot_traits & AGGRESSIVE != 0)) or int(map.tick) < BotWalk.mind(p).leave_be:
		return null
	var best: MapPlayer = null
	var best_d := MAP_RESCUE_REACH if lead.bubble or Vector2(lead.velocity.x, lead.velocity.z).length() < 4.0 else MAP_RESCUE_RUNNING
	if p.bot_traits & LIFESAVER != 0:
		best_d = MAP_RESCUE_REACH * 1.8
	for q: MapPlayer in map.players:
		if q == p or not q.bubble or q.out or q.dark or q.bubble_t < MapBubbles.MIN_TIME * 0.5 or (Session.teams_on() and not peace and not bool(map._pound_allies(p, q))):
			continue
		var d := q.global_position.distance_to(p.global_position)
		if d >= best_d:
			continue
		var nearer := 0
		for b: MapPlayer in _map_bots:
			if b != p and not b.bubble and not b.out and b.carrier == null and b.carried == null and b.bot_plan == "" and b.bot_traits & RIVAL == 0 \
					and int(map.tick) >= BotWalk.mind(b).leave_be and b.global_position.distance_to(q.global_position) < d:
				nearer += 1  # (one that's tried and couldn't get there doesn't count: the next one has a go)
		if nearer < (1 if _map_line.has(q.slot) else 2) or (p.bot_traits & LIFESAVER != 0 and nearer < 4):
			best = q
			best_d = d
	return best


const MAP_RESCUE_REACH := 26.0
const MAP_RESCUE_RUNNING := 9.0  # (they're off at a run: only for someone close by, or it'd be left behind as well)


## An enemy on the map worth going for: on an Attack order, or by its traits. One each (two for a tough one): whoever's
## nearest sees to it, and the rest take the next or stay with you.
static func _map_foe(p: MapPlayer, map: Node, lead: MapPlayer) -> MapEnemies.Foe:
	var foe: MapEnemies.Foe = null
	if p.bot_order == "attack":
		foe = _foe_by(p, map, lead.global_position, MAP_ATTACK_REACH)
		if foe == null:
			foe = map.enemies.nearest(lead.global_position, MAP_ATTACK_REACH)  # (they're all seen to: lending a hand)
	if foe == null and p.bot_traits & PROTECTOR != 0:
		if not _map_guard.has(lead.slot):  # (anything there at all? looked up once a tick for everyone guarding that one)
			_map_guard[lead.slot] = map.enemies.nearest(lead.global_position, MAP_GUARD_REACH)
		if _map_guard[lead.slot] != null:
			foe = _foe_by(p, map, lead.global_position, MAP_GUARD_REACH)
	if foe == null and p.bot_traits & (HUNTER | FEARLESS) != 0:
		foe = _foe_by(p, map, p.global_position, MAP_ATTACK_REACH if p.bot_traits & HUNTER != 0 else MAP_GUARD_REACH)
	if foe != null:
		BotPal.takes(BotWalk.mind(p), foe, int(map.tick), p.global_position.distance_to(foe.at))
	return foe


static func _foe_by(p: MapPlayer, map: Node, at: Vector3, reach: float) -> MapEnemies.Foe:
	var best: MapEnemies.Foe = null
	var best_d := reach
	for f: MapEnemies.Foe in map.enemies.foes:
		var d := Vector2(f.at.x - at.x, f.at.z - at.z).length()
		if d < best_d and f.alive and f.state != MapEnemies.State.DYING and f.state != MapEnemies.State.HIDDEN and not f.bubbled \
				and not BotPal.taken(p, _map_bots, f, int(map.tick), p.global_position.distance_to(f.at), 2 if f.hp > 1 else 1):
			best_d = d
			best = f
	return best


## On the map, too: pushing against something asks for a lift.
static func _map_read_the_room(p: MapPlayer, map: Node, lead: MapPlayer) -> void:
	var dt := BotWalk.mind(p).ticks / 60.0
	var stick := Vector2(lead.input.move_x, lead.input.move_y).length()
	var hands := lead.input.is_held(InputFrame.GRAB) and lead.carried == null and lead.carrier == null
	var pushing := lead.grounded() and stick > 0.5 and lead.walled() and lead.carried == null
	# (hands up is calling for a throw, not for a lift: nobody picks you up for it)
	p.bot_help = p.bot_help + dt if pushing and not hands else maxf(p.bot_help - dt * 3.0, 0.0)
	if p.bot_plan != "" or p.bot_order != "" or p.bot_traits & HELPER == 0:
		return
	if p.bot_help >= LIFT_TIME and _map_nearest_free(lead, map) == p:
		_map_lift_plan(p, lead, pushing or stick < 0.3)
