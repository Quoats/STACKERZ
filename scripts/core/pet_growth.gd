class_name PetGrowth extends RefCounted

## Pets grow up with you. The pets following you earn XP from what everyone playing does together (coins, enemies,
## chests, levels, bosses, kindness: everything comes through Achievements.add, on the same tick on every machine).
## One of them is your buddy: it earns all of it, the rest of the line a quarter each. A treat (from chests, secrets,
## bosses, digging, the day's challenges and team goals - never sold) is a lump of XP for the pet you pick.
##   levels 1-100, in eight stages: Baby, Kid (10: a bit bigger, its first trick), Grown (20: its second), Golden (35),
##   Rainbow (50), Crystal (65: a third trick, shards of ice-blue light round it), Starry (80: the night sky, little stars
##   going round it), Heavenly (100: a halo and two white wings, and its fourth trick). A pet at level 1 is the size it
##   always was; growing only ever adds.
##   the buddy's power, a little stronger each stage (rank 1 to 8), by what sort of pet it is:
##     pull   flying pets    coins near you come to you
##     swim   sea pets       you swim faster
##     sniff  good noses     it leads you to secrets, and finds treasure to dig up (PetDigs)
##     lucky  flowers, stars, crowns...   every so many coins there's one more
##     wise   clever ones    the rest of the line learns more
##     brave  tough ones     you're safe for longer after a hit
##     ...and twenty more (SKILLS), each a number that grows with it: higher jumps, softer falls, jackpots, a bubble that
##     blocks a hit. Which pets have which: KINDS_OF.
##   Off wherever players are up against each other or the clock (fair()).
##   a golden buddy lends you a second power too: that of the next pet in your line with another one. A starry one lends a
##   third, a heavenly one a fourth.
##   good company: three different powers in your line, and your buddy learns a quarter more; five, and it's half more.
##   Gold and the rest only ever come from growing up: no pet starts out that way (Followers.HIDDEN: the eight that did).
##   crouch still by your pets and the nearest gets a cuddle (Followers._cuddling): only shown, worth nothing.
##   every pet you've ever met lives at the Pet Sanctuary, the island in the middle of the sea (PetSanctuary).
## Nothing goes hungry, nothing is lost by staying away, and nothing here can be bought.
## Kept in Session.owned[slot]: "pet_xp" {pet: XP in quarters}, "buddy" (a pet), "treats" (how many).

const MAX_LEVEL := 100
const STAGE_FROM: Array[int] = [1, 10, 20, 35, 50, 65, 80, 100]
const STAGE_NAMES: Array[String] = ["Baby", "Kid", "Grown", "Golden", "Rainbow", "Crystal", "Starry", "Heavenly"]
const STAGE_SIZE: Array[float] = [1.0, 1.08, 1.16, 1.2, 1.25, 1.28, 1.32, 1.38]
enum Stage { BABY, KID, GROWN, GOLDEN, RAINBOW, CRYSTAL, STARRY, HEAVENLY }
const LENDS: Array[int] = [0, 0, 0, 1, 1, 1, 2, 3]   # how many of the others' powers a buddy at each stage lends you
const TRICKS: Array[int] = [0, 1, 2, 2, 2, 3, 3, 4]  # how many tricks it knows
const QUARTERS := 4         # XP is kept in quarters, so a quarter share is a whole number
const NEED := 40            # a level takes this much XP...
const NEED_EACH := 12       # ...and this much more for every level it already is...
const NEED_LEVELS := 50     # ...up to this one: from there on they all take the same
const TREAT_XP := 120
const AGAIN_XP := 80        # freeing a pet you already have: a lump of XP for it
const TREATS_MAX := 999

## What a thing counted is worth in XP (each time)...
const WORTH := {"coins": 1, "stomps": 3, "powerups": 3, "seeds": 4, "chests": 20, "secrets": 25, "sprouts": 25,
	"golden_sprouts": 60, "clears": 60, "stack_clears": 20, "remix_clears": 20, "bosses": 150, "kindness": 10, "catches": 5,
	"fireball_kos": 2, "party_games": 40, "runaways": 40, "daily": 40, "team_goals": 80, "digs": 20, "pet_play": 5}
## ...and in treats.
const TREATS := {"chests": 1, "secrets": 1, "bosses": 3, "daily": 1, "team_goals": 3, "runaways": 2,
	"golden_sprouts": 5}  # (a world's hidden pet: found with a bag of them)

## The powers' sizes, by how far the buddy's grown (rank 1 to 8).
const PULL_REACH := 90.0        # px: coins this close come to you (the Coin Magnet: 260)...
const PULL_REACH_EACH := 20.0   # ...and this much further a rank
const PULL_SPEED := 520.0
const SWIM_EACH := 0.06         # this much faster in water a rank
const SNIFF := 460.0            # px: how far off a buddy smells a secret...
const SNIFF_EACH := 90.0
const LUCKY := 12               # one more coin for every (this less the rank) you pick up
const BRAVE_EACH := 0.15        # safe this much longer after a hit, a rank
const COMPANY: Array[int] = [3, 5]  # good company: this many different powers in the line, and the buddy learns a quarter more each

const FIRST_POWERS: Array[String] = ["pull", "swim", "sniff", "lucky", "wise", "brave"]  # (each its own pet_... on the player)
## The other twenty (Player.skills, MapPlayer.skills: {skill: its rank}).
const SKILLS: Array[String] = ["sky", "jackpot", "share", "chest", "spring", "zoom", "feather", "cloud", "roll", "sticky",
	"bounty", "boing", "quake", "whirl", "throw", "guard", "comeback", "glow", "study", "snack"]
const POWERS: Array[String] = ["pull", "swim", "sniff", "lucky", "wise", "brave", "sky", "jackpot", "share", "chest", "spring", "zoom",
	"feather", "cloud", "roll", "sticky", "bounty", "boing", "quake", "whirl", "throw", "guard", "comeback", "glow", "study", "snack"]
const POWER_NAMES := {"pull": "Coin Pull", "swim": "Swift Swim", "sniff": "Super Sniffer", "lucky": "Lucky Charm",
	"wise": "Wise Friend", "brave": "Brave Heart", "sky": "Sky Coins", "jackpot": "Jackpot", "share": "Share the Love",
	"chest": "Treasure Hunter", "spring": "Spring Paws", "zoom": "Zoomies", "feather": "Feather Fall", "cloud": "Cloud Step",
	"roll": "Rolling Star", "sticky": "Sticky Paws", "bounty": "Bounty Hunter", "boing": "Boing Boots", "quake": "Big Boom",
	"whirl": "Whirlwind", "throw": "Mighty Throw", "guard": "Guardian Bubble", "comeback": "Comeback Kid", "glow": "Star Glow",
	"study": "Star Student", "snack": "Snack Finder"}
const POWER_COLOURS := {"pull": Color("#ffd23a"), "swim": Color("#5ac8ff"), "sniff": Color("#ffa05a"), "lucky": Color("#7ae07a"),
	"wise": Color("#c8a0ff"), "brave": Color("#ff7a8a"), "sky": Color("#8ad8ff"), "jackpot": Color("#ffb02a"), "share": Color("#ff8ac0"),
	"chest": Color("#e0a05a"), "spring": Color("#8af06a"), "zoom": Color("#ffe04a"), "feather": Color("#d8e8ff"), "cloud": Color("#b8dcff"),
	"roll": Color("#6ae0d0"), "sticky": Color("#a0e04a"), "bounty": Color("#ff6a4a"), "boing": Color("#ff9ad8"), "quake": Color("#d88a5a"),
	"whirl": Color("#7ae8e0"), "throw": Color("#ff9a4a"), "guard": Color("#7ab8ff"), "comeback": Color("#ff8a6a"), "glow": Color("#fff06a"),
	"study": Color("#9aa8ff"), "snack": Color("#f0c080")}
## What a buddy does, said after "it".
const POWER_WORDS := {"pull": "pulls in coins near you", "swim": "helps you swim faster", "sniff": "sniffs out secrets and buried treasure",
	"lucky": "finds you extra coins", "wise": "teaches the rest of your line", "brave": "keeps you safe longer after a hit",
	"sky": "makes coins caught in mid-air worth more", "jackpot": "hits a jackpot every so many coins", "share": "shares coins out to your friends",
	"chest": "finds more coins in every chest", "spring": "makes you jump higher", "zoom": "makes you run faster", "feather": "makes you fall softly",
	"cloud": "lets you jump even after you've run off a ledge", "roll": "keeps you rolling for longer", "sticky": "helps you cling to walls",
	"bounty": "pays you for beating enemies", "boing": "bounces you higher off enemies", "quake": "makes your ground pound reach further",
	"whirl": "makes your spin reach further", "throw": "makes you throw further", "guard": "blocks a hit every so often",
	"comeback": "gets you back in the game sooner", "glow": "makes star power last longer", "study": "learns faster itself",
	"snack": "finds extra pet treats"}
## The sorts of pet (PropModels.PETS) each power goes to. One in none of them sniffs.
const KINDS_OF := {
	"pull": ["bee", "owl", "parrot", "cockatiel", "toucan"],
	"swim": ["seal", "otter", "squid", "turtle", "whale", "seahorse"],
	"sniff": ["fox", "puppy", "husky", "arcticfox", "raccoon", "pig"],
	"lucky": ["leaves", "flower", "petal", "ladybug", "sprout"],
	"wise": ["robot", "elephant", "hat", "koala"],
	"brave": ["dino", "lion", "tiger", "cactus", "antlers"],
	"sky": ["bluebird", "eagle", "griffin", "pegasus", "bat"],
	"jackpot": ["crown", "goldragon", "horn", "annabanana"],
	"share": ["bow", "sheep", "dairycow", "penguin"],
	"chest": ["crab", "piratepup", "crystal", "mole"],
	"spring": ["bunny", "frog", "goat", "mushroom"],
	"zoom": ["zebra", "cat", "snowleopard", "chick", "mouse"],
	"feather": ["feather", "butterfly", "cloud", "ghost"],
	"cloud": ["llama", "reindeer", "duckling", "snowflake", "fawn"],
	"roll": ["snowman", "polarbear", "axolotl"],
	"sticky": ["octopus", "sloth", "bigleaf"],
	"bounty": ["shark", "dragon", "boneling"],
	"boing": ["slime", "slimeking", "pumpkin", "kingchick"],
	"quake": ["yeti", "bear", "walrus", "frostling"],
	"whirl": ["peacock", "flamingo", "drakeling"],
	"throw": ["calf", "donkey", "monkey"],
	"guard": ["pufferfish", "jelly", "narwhal", "hedgehog", "shell"],
	"comeback": ["phoenix", "phantling", "lazyllama"],
	"glow": ["star", "starry", "prism", "zorbling"],
	"study": ["beanie", "sphinx", "alien", "kitsune"],
	"snack": ["hamster", "acorn", "berries", "capybara", "panda", "redpanda"],
}
## How much more (or less) of a thing each rank is, for the skills that are simply that (more(), less()).
const STEP := {"spring": 0.015, "zoom": 0.015, "feather": 0.04, "cloud": 0.3, "roll": 0.1, "sticky": 0.08, "boing": 0.06,
	"quake": 0.1, "whirl": 0.05, "throw": 0.025, "comeback": 0.08, "glow": 0.1, "study": 0.08}
const JACKPOT := 10             # coins in one
const BOUNTY := 5               # coins for an enemy, every so many
const CHEST_EACH := 3           # coins more in every chest, a rank

static var _power_of := {}                  # kind of pet -> its power (KINDS_OF, turned round)
static var _news: Array = []                # [slot, words, colour]: a skill just did something worth saying (say)
static var _need_to: PackedInt32Array = []  # level - 1 -> the XP (in quarters) it takes to get there
static var _grew: Array = []                # [slot, pet, its new level]: to show (say)
static var _dirty := false                  # XP not written yet
static var _since := 0.0                    # ...for this long


# --- levels --------------------------------------------------------------------

static func _table() -> PackedInt32Array:
	if _need_to.is_empty():
		var t: PackedInt32Array = [0]
		for l in range(1, MAX_LEVEL):
			t.append(t[l - 1] + (NEED + NEED_EACH * mini(l, NEED_LEVELS)) * QUARTERS)
		_need_to = t
	return _need_to


static func level_at(quarters: int) -> int:
	var t := _table()
	var l := 1
	while l < MAX_LEVEL and quarters >= t[l]:
		l += 1
	return l


static func quarters_of(slot: int, v: int) -> int:
	return _quarters(Session.owned_of(slot), v)


static func _quarters(o: Dictionary, v: int) -> int:
	var x: Variant = o.get("pet_xp", {})
	return int((x as Dictionary).get(v, 0)) if x is Dictionary else 0


static func level_of(slot: int, v: int) -> int:
	return level_at(quarters_of(slot, v))


static func stage_at(level: int) -> int:
	var s := 0
	for i in STAGE_FROM.size():
		if level >= STAGE_FROM[i]:
			s = i
	return s


static func stage_of(slot: int, v: int) -> int:
	return stage_at(level_of(slot, v))


## [XP into its level, XP the level takes] (the last level: full).
static func progress(slot: int, v: int) -> Vector2i:
	var q := quarters_of(slot, v)
	var l := level_at(q)
	if l >= MAX_LEVEL:
		return Vector2i(1, 1)
	var t := _table()
	return Vector2i((q - t[l - 1]) / QUARTERS, (t[l] - t[l - 1]) / QUARTERS)


# --- the buddy -----------------------------------------------------------------

## The pet `slot` picked, while it's following them; else the first of their line (-1: nobody following).
static func buddy_of(slot: int) -> int:
	return _buddy(Session.owned_of(slot))


static func _buddy(o: Dictionary) -> int:
	var line: Array = o.get("pets_on", [])
	if line.is_empty():
		return -1
	var b := int(o.get("buddy", -1))
	return b if line.has(b) else int(line[0])


static func set_buddy(slot: int, v: int) -> void:
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	o.buddy = v
	Session.set_owned(slot, o)


# --- earning -------------------------------------------------------------------

## Something was counted (Achievements.add): everyone playing's pets learn from it.
static func count(stat: String, n: int) -> void:
	if n <= 0 or not (WORTH.has(stat) or TREATS.has(stat)):
		return
	var xp := int(WORTH.get(stat, 0)) * n
	var treats := int(TREATS.get(stat, 0)) * n
	for e in Session.roster:
		if not BotBrain.is_bot(int(e.get("device", 0))):
			_earn(int(e.slot), xp, treats)
	for o: Dictionary in _own_players():  # (an online guest's own pets, on its own save, learn as well)
		_earn_into(o, xp, treats, -1)
	_dirty = true


static func _earn(slot: int, xp: int, treats: int) -> void:
	if not Session.owned.has(slot):
		Session.owned[slot] = Session.owned_of(slot)
	_earn_into(Session.owned[slot], xp, treats, slot)


static func _earn_into(o: Dictionary, xp: int, treats: int, slot: int) -> void:
	if treats > 0:
		var snack := int(_ranks(o).snack)
		if snack > 0:  # (a Snack Finder: every so many found, one more)
			var c := int(o.get("snack_n", 0)) + treats
			treats += c / snack_every(snack)
			o.snack_n = c % snack_every(snack)
		o.treats = mini(int(o.get("treats", 0)) + treats, TREATS_MAX)
	if xp <= 0:
		return
	var buddy := _buddy(o)
	var ranks := _ranks(o)
	var mine := xp * (QUARTERS + company(o))
	mine += mine * int(ranks.study) * 8 / 100  # (a Star Student: STEP.study)
	var rest := xp * line_share(int(ranks.wise))
	for v: Variant in o.get("pets_on", []):
		_add(o, int(v), mine if int(v) == buddy else rest, slot)


## How many quarters more the buddy learns for the good company in the collection `o`'s line (COMPANY).
static func company(o: Dictionary) -> int:
	var kinds := {}
	for v: Variant in o.get("pets_on", []):
		kinds[perk_kind(int(v))] = true
	return COMPANY.filter(func(n: int) -> bool: return kinds.size() >= n).size()


## How many quarters of what the buddy learns the rest of the line does, with a Wise Friend of this rank (0: none).
static func line_share(wise: int) -> int:
	return 1 if wise <= 0 else (2 if wise <= 3 else (3 if wise <= 6 else QUARTERS))


## `quarters` more XP for pet `v` in the collection `o` (`slot`'s, whose growing is shown; -1: not shown).
static func _add(o: Dictionary, v: int, quarters: int, slot: int) -> void:
	if not o.get("pet_xp") is Dictionary:
		o.pet_xp = {}
	var had := int((o.pet_xp as Dictionary).get(v, 0))
	var now := mini(had + quarters, _table()[MAX_LEVEL - 1])
	if now == had:
		return
	o.pet_xp[v] = now
	var l := level_at(now)
	if slot >= 0 and l > level_at(had):
		_grew.append([slot, v, l])
		Achievements.reach("pet_level", l)


## The collections on a guest's own save of the players on this machine ([] unless playing someone else's game).
static func _own_players() -> Array:
	var out: Array = []
	if not Session._own_economy is Dictionary:
		return out
	var mine: Dictionary = Session._own_economy.owned
	var n := 0
	for e in Session.roster:
		if int(e.get("peer", 1)) != Net.my_peer() or BotBrain.is_bot(int(e.get("device", 0))):
			continue
		if not mine.has(n):
			mine[n] = {"hats": [], "trails": [], "trail": ""}
		out.append(mine[n])
		n += 1
	return out


## A pet they already had, freed again: it learns from it instead.
static func again(slot: int, v: int) -> void:
	if slot < 0 or not Session.pets_of(slot).has(v):
		return
	if not Session.owned.has(slot):
		Session.owned[slot] = Session.owned_of(slot)
	_add(Session.owned[slot], v, AGAIN_XP * QUARTERS, slot)
	_dirty = true


## `xp` more for `slot`'s pet `v`, for playing with it or for what it dug up (an online guest's own save learns as well).
static func teach(slot: int, v: int, xp: int) -> void:
	if xp <= 0 or not Session.pets_of(slot).has(v):
		return
	if not Session.owned.has(slot):
		Session.owned[slot] = Session.owned_of(slot)
	_add(Session.owned[slot], v, xp * QUARTERS, slot)
	var own := _own_of(slot)
	if (own.get("pets", []) as Array).has(v):
		_add(own, v, xp * QUARTERS, -1)
	_dirty = true


## `n` treats for everyone playing (each finds them in their own bag).
static func treat_all(n: int) -> void:
	for e in Session.roster:
		if not BotBrain.is_bot(int(e.get("device", 0))):
			_earn(int(e.slot), 0, n)
	for o: Dictionary in _own_players():
		_earn_into(o, 0, n, -1)
	_dirty = true


## `slot`'s collection on this machine's own save, when it's a guest's ({}: not ours, or not a guest).
static func _own_of(slot: int) -> Dictionary:
	var mine := _own_players()
	var n := 0
	for e in Session.roster:
		if int(e.get("peer", 1)) != Net.my_peer() or BotBrain.is_bot(int(e.get("device", 0))):
			continue
		if int(e.slot) == slot:
			return mine[n] if n < mine.size() else {}
		n += 1
	return {}


static func treats_of(slot: int) -> int:
	return int(Session.owned_of(slot).get("treats", 0))


## Takes one of `slot`'s treats (a wild pet's: PetSanctuary.befriend). False: there aren't any.
static func spend_treat(slot: int) -> bool:
	if treats_of(slot) <= 0:
		return false
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	o.treats = int(o.treats) - 1
	Session.set_owned(slot, o)
	return true


## Feeds pet `v` one treat. False: none left, or it's all grown up.
static func feed(slot: int, v: int) -> bool:
	if treats_of(slot) <= 0 or not Session.pets_of(slot).has(v) or level_of(slot, v) >= MAX_LEVEL:
		return false
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	o.treats = int(o.treats) - 1
	_add(o, v, TREAT_XP * QUARTERS, slot)
	Session.set_owned(slot, o)
	return true


# --- the buddy's power ---------------------------------------------------------

## What a pet of this sort does as a buddy (POWERS).
static func perk_kind(v: int) -> String:
	if _power_of.is_empty():
		for k: String in KINDS_OF:
			for sort: String in KINDS_OF[k]:
				_power_of[sort] = k
	return str(_power_of.get(PropModels.PETS[v][2], "sniff")) if v >= 0 and v < PropModels.PETS.size() else "sniff"


static func perk_words(v: int) -> String:
	return POWER_WORDS[perk_kind(v)]


## How much of it, at `rank`: "+12% swimming".
static func power_size(kind: String, rank: int) -> String:
	match kind:
		"pull":
			return "coins from %.1f blocks away" % (pull_reach(rank) / 64.0)
		"swim":
			return "+%d%% swimming speed" % roundi(SWIM_EACH * rank * 100.0)
		"sniff":
			return "smells %d blocks around" % roundi(sniff_reach(rank) / 64.0)
		"lucky":
			return "1 extra coin in every %d" % lucky_every(rank)
		"wise":
			return "the others learn %s as your buddy" % ["a quarter as much", "half as much", "three quarters as much", "as much"][line_share(rank) - 1]
		"brave":
			return "+%d%% safe time after a hit" % roundi(BRAVE_EACH * rank * 100.0)
		"sky":
			return "1 extra coin for every %d caught in mid-air" % sky_every(rank)
		"jackpot":
			return "%d extra coins every %d coins" % [JACKPOT, jackpot_every(rank)]
		"share":
			return "every %d coins you get, each friend gets 1" % share_every(rank)
		"chest":
			return "+%d coins in every chest" % (CHEST_EACH * rank)
		"spring":
			return "+%d%% jump height" % roundi((pow(1.0 + STEP.spring * rank, 2.0) - 1.0) * 100.0)
		"zoom":
			return "+%.1f%% running speed" % (STEP.zoom * rank * 100.0)
		"feather":
			return "you fall %d%% softer" % roundi(STEP.feather * rank * 100.0)
		"cloud":
			return "+%d%% time to jump off a ledge" % roundi(STEP.cloud * rank * 100.0)
		"roll":
			return "+%d%% longer rolls" % roundi(STEP.roll * rank * 100.0)
		"sticky":
			return "you slide down walls %d%% slower" % roundi(STEP.sticky * rank * 100.0)
		"bounty":
			return "%d coins for every %d enemies" % [BOUNTY, bounty_every(rank)]
		"boing":
			return "+%d%% bounce off enemies" % roundi(STEP.boing * rank * 100.0)
		"quake":
			return "+%d%% ground pound reach" % roundi(STEP.quake * rank * 100.0)
		"whirl":
			return "+%d%% spin reach" % roundi(STEP.whirl * rank * 100.0)
		"throw":
			return "+%d%% throwing distance" % roundi((pow(1.0 + STEP.throw * rank, 2.0) - 1.0) * 100.0)
		"guard":
			return "blocks a hit every %d seconds" % guard_secs(rank)
		"comeback":
			return "back %d%% sooner after a knock-out" % roundi(STEP.comeback * rank * 100.0)
		"glow":
			return "+%d%% star power time" % roundi(STEP.glow * rank * 100.0)
		"study":
			return "+%d%% XP for itself as your buddy" % roundi(STEP.study * rank * 100.0)
		"snack":
			return "1 extra treat in every %d" % snack_every(rank)
	return ""


## Do powers count here? Not where players are up against each other or the clock.
static func fair(in_game: bool) -> bool:
	return not in_game and not Session.race and not Session.speedrun and not bool(Session.rule("pvp"))


## A player's powers (Player or MapPlayer), as they are now: asked as they start and when they change pets, so a level
## gained half way through counts from the next place they go.
static func give_perk(p: Node, slot: int, in_game: bool) -> void:
	var b := buddy_of(slot) if fair(in_game) else -1
	var ranks := _ranks(Session.owned_of(slot)) if b >= 0 else _ranks({})
	p.set(&"pet_perk", perk_kind(b) if b >= 0 else "")
	for k in FIRST_POWERS:
		p.set("pet_" + k, int(ranks[k]))
	var skills := {}
	for k in SKILLS:
		if int(ranks[k]) > 0:
			skills[k] = int(ranks[k])
	p.set(&"skills", skills)


## {power: its rank} for the collection `o`: its buddy's, and the ones it lends (0: not on).
static func _ranks(o: Dictionary) -> Dictionary:
	var ranks := {}
	for k in POWERS:
		ranks[k] = 0
	var b := _buddy(o)
	if b >= 0:
		ranks[perk_kind(b)] = _stage(o, b) + 1
		for v in _helpers(o):
			ranks[perk_kind(v)] = _stage(o, v) + 1
	return ranks


static func ranks_of(slot: int) -> Dictionary:
	return _ranks(Session.owned_of(slot))


static func _stage(o: Dictionary, v: int) -> int:
	return stage_at(level_at(_quarters(o, v)))


## The pets whose powers the buddy lends as well (LENDS): the next in the line with each other one.
static func helpers_of(slot: int) -> Array[int]:
	return _helpers(Session.owned_of(slot))


static func _helpers(o: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var b := _buddy(o)
	if b < 0:
		return out
	var n := LENDS[_stage(o, b)]
	var got := {perk_kind(b): true}
	for v: Variant in o.get("pets_on", []):
		if out.size() >= n:
			break
		if not got.has(perk_kind(int(v))):
			got[perk_kind(int(v))] = true
			out.append(int(v))
	return out


## The first of them (-1: none).
static func helper_of(slot: int) -> int:
	var h := helpers_of(slot)
	return h[0] if not h.is_empty() else -1


## The pet in `slot`'s line whose nose is on: its buddy or a helper (-1: none sniffs).
static func sniffer_of(slot: int) -> int:
	for v: int in [buddy_of(slot)] + helpers_of(slot):
		if v >= 0 and perk_kind(v) == "sniff":
			return v
	return -1


## How many of `slot`'s pets are at each stage (Stage's order).
static func stage_counts(slot: int) -> Array[int]:
	var out: Array[int] = []
	out.resize(STAGE_FROM.size())
	for v: Variant in Session.pets_of(slot):
		out[stage_of(slot, int(v))] += 1
	return out


## [pets met, golden ones, rainbow ones] in `slot`'s collection (the Pets tab).
static func tally(slot: int) -> Vector3i:
	var n := Vector3i.ZERO
	for v in Followers.VARIANTS:
		if Session.pets_of(slot).has(v):
			var s := stage_of(slot, v)
			n += Vector3i(1, int(s == Stage.GOLDEN), int(s == Stage.RAINBOW))
	return n


static func pull_reach(rank: int) -> float:
	return PULL_REACH + PULL_REACH_EACH * rank


static func swim_mult(rank: int) -> float:
	return 1.0 + SWIM_EACH * rank


static func sniff_reach(rank: int) -> float:
	return SNIFF + SNIFF_EACH * rank


static func lucky_every(rank: int) -> int:
	return maxi(LUCKY - rank, 2)


## `n` coins just picked up by `p` (Player or MapPlayer): how many more its Lucky Charm brings. Simulation: counted on
## the player, the same on every machine.
static func lucky(p: Node, n: int) -> int:
	var rank := int(p.get(&"pet_lucky"))
	if rank <= 0 or n <= 0:
		return 0
	var every := lucky_every(rank)
	var c := int(p.get(&"luck_n")) + n
	p.set(&"luck_n", c % every)
	return c / every


static func brave_mult(rank: int) -> float:
	return 1.0 + BRAVE_EACH * rank


# --- the twenty skills ---------------------------------------------------------
# Simulation, all of it: plain sums on the player's own counts (skill_n, guard_t), the same on every machine.

## How many times as much of a thing these `skills` make it (STEP; 1: that one's not on)...
static func more(skills: Dictionary, k: String) -> float:
	return 1.0 + float(STEP[k]) * int(skills.get(k, 0)) if not skills.is_empty() else 1.0


## ...or how much of it is left.
static func less(skills: Dictionary, k: String) -> float:
	return 1.0 - float(STEP[k]) * int(skills.get(k, 0)) if not skills.is_empty() else 1.0


static func sky_every(rank: int) -> int:
	return maxi(10 - rank, 2)


static func jackpot_every(rank: int) -> int:
	return 120 - 10 * rank


static func share_every(rank: int) -> int:
	return maxi(12 - rank, 2)


static func bounty_every(rank: int) -> int:
	return maxi(10 - rank, 2)


static func snack_every(rank: int) -> int:
	return maxi(6 - rank / 2, 2)


static func guard_secs(rank: int) -> int:
	return 66 - 6 * rank


enum Count { SKY, JACKPOT, SHARE, BOUNTY }

## `n` more on one of a player's counts: how many times it's come round.
static func _round(p: Node, which: Count, n: int, every: int) -> int:
	var c := int(p.skill_n[which]) + n
	p.skill_n[which] = c % every
	return c / every


## `n` coins just picked up by `p`: how many more all its pets' powers bring (Lucky Charm, Sky Coins, Jackpot).
static func extra_coins(p: Node, n: int) -> int:
	var extra := lucky(p, n)
	var skills: Dictionary = p.skills
	if skills.is_empty() or n <= 0:
		return extra
	if skills.has("sky") and not p.sync_landed() and not p.in_water and p.carrier == null:
		extra += _round(p, Count.SKY, n, sky_every(skills.sky))
	if skills.has("jackpot"):
		var hits := _round(p, Count.JACKPOT, n, jackpot_every(skills.jackpot))
		if hits > 0:
			extra += hits * JACKPOT
			_news.append([p.slot, "JACKPOT! +%d coins" % (hits * JACKPOT), "jackpot"])
	return extra


## ...and how many each friend gets of them (Share the Love).
static func shared(p: Node, n: int) -> int:
	return _round(p, Count.SHARE, n, share_every(p.skills.share)) if n > 0 and p.skills.has("share") else 0


## `p` just beat an enemy: the coins it's owed (Bounty Hunter).
static func bounty(p: Node) -> int:
	return _round(p, Count.BOUNTY, 1, bounty_every(p.skills.bounty)) * BOUNTY if p.skills.has("bounty") else 0


static func chest_more(p: Node) -> int:
	return CHEST_EACH * int(p.skills.get("chest", 0))


## A hit's about to land on `p`: does its Guardian Bubble take it? (Then it needs a while to blow another.)
static func guarded(p: Node) -> bool:
	if not p.skills.has("guard") or p.guard_t > 0.0:
		return false
	p.guard_t = float(guard_secs(p.skills.guard))
	_news.append([p.slot, "Guardian Bubble! Hit blocked", "guard"])
	return true


# --- showing it ----------------------------------------------------------------

## The growing since last time, up on this HUD and on the pet itself (World and WorldMap, each tick). A new stage is
## a card of its own; a plain level is only words for the buddy, or one at the front of a crowd is all you'd read.
static func say(hud: Hud, line: Node) -> void:
	for n: Array in _news:
		if hud != null:
			hud.flash("%s: %s" % [Session.tag_of(n[0]), n[1]], 1.5, null, POWER_COLOURS[n[2]])
	_news.clear()
	if _grew.is_empty():
		return
	for g: Array in _grew:
		var slot: int = g[0]
		var v: int = g[1]
		var l: int = g[2]
		var new_stage := STAGE_FROM.has(l) and l > 1
		if line != null and is_instance_valid(line):
			line.call(&"grew", slot, v, new_stage)
		if new_stage:
			Achievements.announce("%s GREW UP!" % Followers.NAMES[v].to_upper(), "%s  -  level %d" % [STAGE_NAMES[stage_at(l)], l],
				_stage_words(stage_at(l)), "sprout_v%d" % v)
		elif hud != null and v == buddy_of(slot):
			hud.flash("%s's %s is level %d!" % [Session.tag_of(slot), Followers.NAMES[v], l], 1.8, Hud.pet_icon(v), Session.color_of(slot))
	_grew.clear()


static func _stage_words(stage: int) -> String:
	return ["", "Bigger, and it learned a trick", "All grown, with a second trick", "Its coat turned to gold: it lends you a second power",
		"All the colours of the rainbow", "Clear as crystal, with a brand new trick", "The night sky in its coat: a third power to lend",
		"A halo and wings of its own: everything it can be"][stage]


## Nothing left to show from before (a round starts).
static func round_starts() -> void:
	_grew.clear()
	_news.clear()


# --- saving --------------------------------------------------------------------

## Written every so often while playing (Achievements._process), and wherever the economy is.
static func tick_save(delta: float) -> void:
	if Session.economy_due or Session.seeds_due:
		_coins_since += delta
		if _coins_since >= 2.0:
			_coins_since = 0.0
			Session.save_seeds()
			if Session.economy_due:
				Session.save_economy()
	if not _dirty:
		return
	_since += delta
	if _since >= 10.0:
		flush()


static var _coins_since := 0.0


static func flush() -> void:
	_since = 0.0
	Session.save_seeds()
	if Session.economy_due:
		Session.save_economy()
	if not _dirty:
		return
	_dirty = false
	if Session._own_economy is Dictionary:
		Session._save_own("economy", "owned", Session._own_economy.owned)
	else:
		Session.save_economy()


## A collection from another machine (Session.clean_owned): plain numbers, in range.
static func clean(o: Dictionary) -> void:
	var out := {}
	if o.get("pet_xp") is Dictionary:
		for k: Variant in o.pet_xp:
			var x: Variant = o.pet_xp[k]
			if (k is int or k is float) and (x is int or x is float) and int(k) >= 0 and int(k) < Followers.VARIANTS:
				out[int(k)] = clampi(int(x), 0, _table()[MAX_LEVEL - 1])
	if out.is_empty():
		o.erase("pet_xp")
	else:
		o.pet_xp = out
	if o.has("snack_n"):
		o.snack_n = clampi(int(o.snack_n), 0, 9) if o.snack_n is int or o.snack_n is float else 0
	for k: String in ["buddy", "treats"]:
		if o.has(k):
			if o[k] is int or o[k] is float:
				o[k] = clampi(int(o[k]), -1 if k == "buddy" else 0, Followers.VARIANTS - 1 if k == "buddy" else TREATS_MAX)
			else:
				o.erase(k)


## A guest's lobby changes to a collection (Net._economy_request): the growing stays as this save has it, but for the
## treats they fed there, one treat's worth of XP each.
static func keep_grown(was: Dictionary, now: Dictionary) -> void:
	var fed := maxi(int(was.get("treats", 0)) - int(now.get("treats", 0)), 0)
	var got: Dictionary = now.get("pet_xp", {})
	now.pet_xp = (was.get("pet_xp", {}) as Dictionary).duplicate() if was.get("pet_xp") is Dictionary else {}
	for v: int in got:
		while fed > 0 and int(got[v]) > int(now.pet_xp.get(v, 0)):
			now.pet_xp[v] = mini(int(now.pet_xp.get(v, 0)) + TREAT_XP * QUARTERS, _table()[MAX_LEVEL - 1])
			fed -= 1
	now.treats = mini(int(was.get("treats", 0)), int(now.get("treats", 0)))


# --- how it looks --------------------------------------------------------------

## A 2D pet's coat, from golden on (null: its own). Only its body turns: its flowers, scarf, horns and cheeks keep
## their own colours (brighter for it), so a golden Daisy is still Daisy. Smooth: its own light and dark kept, so its face
## and lines read. (`body`: its body's colour; the parts of the picture near that colour, in light or in shade, are body.)
const COAT := """
shader_type canvas_item;
uniform float kind = 0.0;  // 0 gold, 1 rainbow, 2 crystal, 3 starry, 4 heavenly
uniform vec3 body = vec3(-1.0);
varying vec2 at;
void vertex() { at = VERTEX; }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
float rnd(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec4 c = COLOR;
	float l = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	float is_body = body.r < 0.0 ? 1.0 : 1.0 - smoothstep(0.17, 0.27, distance(normalize(c.rgb + 0.02), normalize(body + 0.02)));
	float shine = smoothstep(0.9, 1.0, sin((at.x + at.y) * 0.05 - TIME * 2.4)) * 0.34;
	float much = 0.9;
	vec3 coat;
	if (kind < 0.5) {
		coat = mix(mix(vec3(0.42, 0.2, 0.03), vec3(1.0, 0.72, 0.12), smoothstep(0.08, 0.6, l)), vec3(1.0, 0.95, 0.62), smoothstep(0.62, 1.0, l));
		much = 0.92;
	} else if (kind < 1.5) {
		coat = mix(vec3(0.98), hue(at.x * 0.012 + at.y * 0.018 - TIME * 0.2), 0.62) * (0.3 + 0.82 * l);
		much = 0.86;
	} else if (kind < 2.5) {  // (cut like a gem: slanting facets, each its own light, a glint running over them)
		vec2 f = vec2(at.x + at.y * 0.6, at.y - at.x * 0.5) / 11.0;
		float facet = rnd(floor(f) + step(1.0, fract(f.x) + fract(f.y)) * 17.0);
		coat = mix(mix(vec3(0.12, 0.34, 0.66), vec3(0.42, 0.82, 1.0), smoothstep(0.05, 0.6, l)), vec3(0.95, 1.0, 1.0), smoothstep(0.55, 1.0, l)) * (0.82 + 0.34 * facet);
		shine += smoothstep(0.86, 1.0, sin(TIME * 1.7 + facet * 30.0)) * 0.3;
	} else if (kind < 3.5) {  // (a night sky: violet clouds of light, little stars that twinkle)
		float cloud = 0.5 + 0.5 * sin(at.x * 0.06 + sin(at.y * 0.05 + TIME * 0.4) * 2.0);
		coat = mix(vec3(0.2, 0.16, 0.52), vec3(0.62, 0.3, 0.78), cloud) * (0.4 + 0.95 * l);
		vec2 g = at / 7.0;
		float r = rnd(floor(g));
		float star = step(0.8, r) * smoothstep(0.42, 0.08, length(fract(g) - 0.5)) * (0.55 + 0.45 * sin(TIME * 3.0 + r * 60.0));
		coat += star * vec3(1.0, 0.95, 0.72) * is_body;
		shine = 0.0;
	} else {  // (pearl white, warm gold light moving through it)
		float warm = 0.5 + 0.5 * sin(at.y * 0.05 - at.x * 0.03 - TIME * 1.1);
		coat = mix(vec3(0.72, 0.58, 0.5), mix(vec3(1.0, 0.99, 0.96), vec3(1.0, 0.9, 0.62), warm * 0.7), smoothstep(0.05, 0.7, l));
	}
	vec3 own = clamp(mix(vec3(l), c.rgb, 1.25) * 1.06, 0.0, 1.0);
	c.rgb = mix(c.rgb, mix(own, coat, is_body * much) + shine, smoothstep(0.05, 0.2, l));
	COLOR = c;
}
"""
static var _coats := {}  # Vector2i(which coat: COAT's kind, pet) -> its material
static var _coat_shader: Shader


## Which coat a pet has at `stage` (COAT's kind; BossModel's as well): -1 its own.
static func coat_kind(stage: int) -> int:
	return stage - Stage.GOLDEN if stage >= Stage.GOLDEN else -1


## Pet `v`'s coat at `stage` (-1: any picture, all of it).
static func coat(stage: int, v := -1) -> ShaderMaterial:
	if stage < Stage.GOLDEN:
		return null
	var key := Vector2i(coat_kind(stage), v)
	if not _coats.has(key):
		if _coat_shader == null:
			_coat_shader = Shader.new()
			_coat_shader.code = COAT
		var m := ShaderMaterial.new()
		m.shader = _coat_shader
		m.set_shader_parameter(&"kind", float(key.x))
		if v >= 0 and v < PropModels.PETS.size():
			var b := Color(str(PropModels.PETS[v][0]))
			m.set_shader_parameter(&"body", Vector3(b.r, b.g, b.b))
		_coats[key] = m
	return _coats[key]


## Is a part this colour a 3D pet's body (BossModel.set_coat: what its coat covers)? As the 2D coat tells: near its
## body's colour, in light or in shade. Not its face, its cheeks or the things it wears.
static func coated(c: Color, type: String) -> bool:
	var v := type.trim_prefix("pet_").to_int()
	if v < 0 or v >= PropModels.PETS.size() or c.get_luminance() <= 0.12:
		return false
	var b := Color(str(PropModels.PETS[v][0]))
	var cheek := Color(str(PropModels.PETS[v][1]))
	var p := Vector3(c.r + 0.02, c.g + 0.02, c.b + 0.02).normalized()
	return not c.is_equal_approx(cheek) and p.distance_to(Vector3(b.r + 0.02, b.g + 0.02, b.b + 0.02).normalized()) < 0.2


## A thing a grown-up pet wears: its own colour, a little livelier beside all that gold.
static func livelier(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s * 1.2, 1.0), minf(c.v * 1.08, 1.0), c.a)


## A colour in gold, as light or as dark as it was.
static func gold(c: Color) -> Color:
	return Color("#8a5414").lerp(Color("#ffd75a"), clampf(c.get_luminance() * 1.25, 0.0, 1.0))


## The colours its sparkles come in (Followers.glitter): null for a pet that hasn't any.
static func rainbow_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
	g.colors = PackedColorArray([Color("#ff6a7a"), Color("#ffb04a"), Color("#fff06a"), Color("#6ae88a"), Color("#6ab8ff"), Color("#c88aff")])
	return g


## Each later stage's sparkles (null: plain gold's).
static func sparkle_ramp(stage: int) -> Gradient:
	match stage:
		Stage.RAINBOW:
			return rainbow_ramp()
		Stage.CRYSTAL:
			return steps_of([Color("#ffffff"), Color("#a8f0ff"), Color("#6ad0ff"), Color("#c8e0ff")])
		Stage.STARRY:
			return steps_of([Color("#fff0a0"), Color("#c8a0ff"), Color("#8ab0ff"), Color("#ffb0e8")])
		Stage.HEAVENLY:
			return steps_of([Color("#ffffff"), Color("#ffe9a0"), Color("#fff6dc"), Color("#ffd870")])
	return null


## Each stage's own colour: the Pets tab's words, bar and boxes.
const STAGE_COLOURS: Array[Color] = [Color("#9ad8ff"), Color("#8ae88a"), Color("#c8a0ff"), Color("#ffd23a"), Color("#ff8ad0"),
	Color("#7ae8ff"), Color("#a094ff"), Color("#fff2b8")]


## The colours of a pet's paper bits: its body's and its cheeks', with gold in once it's golden and every colour as a rainbow.
static func colours(v: int, stage: int) -> PackedColorArray:
	if stage >= Stage.RAINBOW:
		return sparkle_ramp(stage).colors
	var row: Array = PropModels.PETS[clampi(v, 0, PropModels.PETS.size() - 1)]
	var out: PackedColorArray = [Color(str(row[0])), Color(str(row[1])), Color.WHITE]
	if stage >= Stage.GOLDEN:
		out.append_array([Color("#ffd23a"), Color("#ffb02a")])
	return out


## One of `list` each, no blends between (a particle's first colour).
static func steps_of(list: PackedColorArray) -> Gradient:
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	var at: PackedFloat32Array = []
	for i in list.size():
		at.append(float(i) / list.size())
	g.offsets = at
	g.colors = list
	return g


static func fade_ramp() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.65, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	return g


## The next stage and how many levels off it is: "Golden in 6 levels" ("" for one all grown up).
static func next_words(level: int) -> String:
	var s := stage_at(level)
	if s >= STAGE_FROM.size() - 1:
		return ""
	var left := STAGE_FROM[s + 1] - level
	return "%s in %d level%s" % [STAGE_NAMES[s + 1], left, "" if left == 1 else "s"]


## A trick, `u` (0-1) of the way through: [how high (0-1), how far round it's spun, how far it's tumbled] in radians.
## Kids twirl; grown pets somersault as well; crystal ones bounce three times, higher each time, with a twist; heavenly
## ones rise up, turning slowly, and drift back down.
static func trick(which: int, u: float) -> Vector3:
	var ease_u := u * u * (3.0 - 2.0 * u)
	var up := 4.0 * u * (1.0 - u)
	match which:
		2:
			return Vector3(absf(sin(u * PI * 3.0)) * (0.6 + u * 1.2), TAU * floorf(u * 3.0) / 3.0 + TAU / 3.0 * ease_u, 0.0)
		3:
			return Vector3(2.6 * sin(ease_u * PI), TAU * 3.0 * ease_u, 0.0)
	return Vector3(up, TAU * 2.0 * ease_u, 0.0) if which == 0 else Vector3(up * 1.5, 0.0, TAU * ease_u)


const TRICK_TIMES: Array[float] = [0.8, 0.8, 1.3, 2.2]
const CUDDLE_AFTER := 0.7   # seconds crouched still by a pet before it's cuddled...
const CUDDLE_EACH := 0.9    # ...and between one heart and the next


## Tricks while its leader stands about: the next one's this long off (s), different for each pet.
static func trick_wait(v: int, n: int) -> float:
	return 5.0 + float(absi(hash(Vector2i(v, n))) % 60) * 0.1
