class_name Goals extends RefCounted

## Things to aim for together, on the save being played:
##   today's challenges: three small ones a day (an easy one, a bigger one and one to do together), the same three for
##     everybody everywhere that day. Each pays every player coins. A day missed costs nothing, and nothing counts days in a row.
##   team goals: bigger ones the whole group fills together, three on the go at a time. They never run out of time. Each
##     pays everyone and gives a sticker, and the next one takes its place; after the last they come round again, bigger.
##   kindness: something done for a friend (Goals.kind) is thanked, and adds up to thank-you stickers.
## Everything counted comes through Achievements.add, on the same tick on every machine, so the coins land on the same tick
## too. The host's go out with each round (state / use_host) and a guest plays by those, never by its own clock: a new
## day only ever starts in the lobby or as a round begins.

const DAILY_PAY: Array[int] = [30, 50, 50]
const TEAM_PAY := 100
const TEAM_AT_ONCE := 3
const KIND_PAY := 2
const KIND_AGAIN := 20 * 60      # ticks before the same kindness to the same friend counts again
const CARRY_TICKS := 6 * 60      # carried this long on the move is a kindness

## [stat, how many, what to do, its picture (Art.icon)]
const EASY := [
	["coins", 60, "Collect 60 coins", "coin"],
	["stomps", 12, "Stomp on 12 enemies", "walker_slime"],
	["bounces", 10, "Bounce on 10 mushrooms or blocks", "spring"],
	["wall_jumps", 10, "Wall jump 10 times", "spring"],
	["pounds", 12, "Ground pound 12 times", "item_box"],
	["dances", 3, "Dance 3 times", "sprout_v1"],
]
const BIGGER := [
	["clears", 2, "Finish 2 levels", "goal"],
	["sprouts", 2, "Set 2 sprouts free", "cage"],
	["powerups", 4, "Pick up 4 power-ups", "item_box"],
	["party_games", 2, "Play 2 party games", "medal"],
	["remix_clears", 1, "Finish a level in Remix mode", "medal_2"],
	["coins", 200, "Collect 200 coins", "coin"],
	["stomps", 35, "Stomp on 35 enemies", "walker_goblin"],
]
const TOGETHER := [
	["stack_clears", 1, "Reach a goal flag as a stack", "goal"],
	["throws", 5, "Throw a friend 5 times", "sprout_v2"],
	["catches", 2, "Catch 2 thrown friends (Grab)", "sprout_v3"],
	["kindness", 3, "Do 3 kind things for a friend", "sprout_v0"],
	["party_games", 3, "Play 3 party games together", "medal"],
]
const TEAM := [
	["sprouts", 15, "Set %d sprouts free", "cage"],
	["stomps", 150, "Stomp on %d enemies", "walker_goblin"],
	["kindness", 15, "Do %d kind things for each other", "sprout_v0"],
	["coins", 1000, "Collect %d coins", "coin"],
	["stack_clears", 3, "Reach %d goal flags as a stack", "goal"],
	["party_games", 8, "Play %d party games", "medal"],
	["bounces", 80, "Bounce on %d mushrooms or blocks", "spring"],
	["clears", 12, "Finish %d levels", "goal"],
	["throws", 30, "Throw a friend %d times", "sprout_v2"],
	["remix_badges", 5, "Earn %d new Remix badges", "medal_2"],
	["powerups", 40, "Pick up %d power-ups", "item_box"],
	["daily", 9, "Finish %d of the day's challenges", "medal_3"],
]
## The kind things: what's said, and the count each keeps.
const KINDS := {
	"pop": ["kind_pops", "set %s free"],
	"carry": ["kind_carries", "carried %s"],
	"catch": ["kind_catches", "caught %s"],
	"gift": ["kind_gifts", "gave %s a power-up"],
}
## Thank-you stickers: [sticker, stat, how many, what for].
const THANKS := [
	["thanks_first", "kindness", 1, "Do something kind for a friend."],
	["thanks_pop", "kind_pops", 10, "Pop a friend's bubble 10 times."],
	["thanks_carry", "kind_carries", 10, "Carry a friend along 10 times."],
	["thanks_catch", "kind_catches", 10, "Catch a thrown friend 10 times."],
	["thanks_gift", "kind_gifts", 5, "Give a friend a power-up from your storage 5 times."],
	["thanks_25", "kindness", 25, "Do 25 kind things."],
	["thanks_75", "kindness", 75, "Do 75 kind things."],
	["thanks_200", "kindness", 200, "Do 200 kind things."],
]

static var day := ""              # the day the three are from ("2026-12-23")
static var daily: Array = [0, 0, 0]   # how far each is (at its number: done)
static var team: Array = []       # [[which one ever (its place in the endless list), how far]]
static var team_next := 0         # the next one to come
static var met: Array = []        # the islands whose golden runaway was caught today (MapVisitors)
static var borrowed := false      # joined online: the host's, never written here
static var today_is := ""         # (tests: what day it is)
static var _dirty := false
static var _kind_at := {}         # [helper, friend, kind] -> the tick it last counted
static var _said: Array = []     # [thank-you, who for]: to show
static var _carry := {}           # slot -> ticks they've carried a friend along


static func date() -> String:
	return today_is if today_is != "" else Time.get_date_string_from_system()


## (Not called reload: a script has one of its own, and Goals.reload() would be that.)
static func load_save() -> void:
	borrowed = false
	_blank()
	var cfg := ConfigFile.new()
	if Session.load_cfg(cfg, Session.save_path) == OK:
		_take(cfg.get_value("goals", "state", {}))
	new_day()


static func _blank() -> void:
	day = ""
	daily = [0, 0, 0]
	met = []
	team = []
	team_next = 0
	_dirty = false
	_fill()


## A new day's three, if it is one (a clock turned back keeps what's there). Never while playing someone else's save.
static func new_day() -> void:
	if borrowed or (not Session.persist and today_is == "") or date() <= day:
		return  # (the tests don't have a day unless they say so: what's asked for would change with the calendar)
	day = date()
	daily = [0, 0, 0]
	met = []
	_dirty = true


static func state() -> Dictionary:
	return {day = day, daily = daily.duplicate(), met = met.duplicate(), team = team.duplicate(true), next = team_next}


static func use_host(s: Dictionary) -> void:
	flush()
	borrowed = true
	_take(s)


static func _take(s: Dictionary) -> void:
	day = str(s.get("day", "")).left(10)
	var d: Variant = s.get("daily", [])
	for i in 3:
		daily[i] = maxi(int(d[i]), 0) if d is Array and i < (d as Array).size() else 0
	met = []
	var m: Variant = s.get("met", [])
	if m is Array:
		for w: Variant in (m as Array).slice(0, 8):
			met.append(int(w))
	team = []
	var t: Variant = s.get("team", [])
	if t is Array:
		for g: Variant in (t as Array).slice(0, TEAM_AT_ONCE):
			if g is Array and (g as Array).size() == 2:
				team.append([maxi(int(g[0]), 0), maxi(int(g[1]), 0)])
	team_next = maxi(int(s.get("next", 0)), 0)
	_fill()


static func _fill() -> void:
	while team.size() < TEAM_AT_ONCE:
		team.append([team_next, 0])
		team_next += 1


## The day's three, the same everywhere for the same date: [stat, how many, words, picture].
static func today() -> Array:
	var h := absi(day.hash())
	var a: Array = EASY[h % EASY.size()]
	var b := h / 7 % BIGGER.size()
	while BIGGER[b][0] == a[0]:
		b = (b + 1) % BIGGER.size()
	var c := h / 61 % TOGETHER.size()
	while TOGETHER[c][0] == BIGGER[b][0]:
		c = (c + 1) % TOGETHER.size()
	return [a, BIGGER[b], TOGETHER[c]]


## Team goal `n` of the endless list: [stat, how many, words, picture]. Each time round they're bigger.
static func team_goal(n: int) -> Array:
	var g: Array = TEAM[n % TEAM.size()]
	var many := int(g[1]) * (n / TEAM.size() + 1)
	return [g[0], many, str(g[2]) % many, g[3]]


## Something was counted (Achievements.add).
static func count(stat: String, n: int) -> void:
	if n <= 0 or day == "":
		return
	var three := today()
	for i in 3:
		var need := int(three[i][1])
		if three[i][0] == stat and int(daily[i]) < need:
			daily[i] = mini(int(daily[i]) + n, need)
			_dirty = true
			if int(daily[i]) >= need:
				_pay(DAILY_PAY[i])
				Achievements.announce("CHALLENGE DONE", str(three[i][2]), "%d coins for everyone" % DAILY_PAY[i], str(three[i][3]))
				Achievements.add("daily")
	for g: Array in team.duplicate():
		var goal := team_goal(int(g[0]))
		if goal[0] != stat:
			continue
		g[1] = mini(int(g[1]) + n, int(goal[1]))
		_dirty = true
		if int(g[1]) >= int(goal[1]):
			team[team.find(g)] = [team_next, 0]
			team_next += 1
			_pay(TEAM_PAY)
			var st := Session.award_sticker()
			Achievements.announce("TEAM GOAL DONE", str(goal[2]), "%d coins for everyone%s" % [TEAM_PAY,
				" and a sticker" if st != "" else ""], str(goal[3]))
			Achievements.add("team_goals")
	for t: Array in THANKS:
		if t[1] == stat and float(Achievements.stats.get(stat, 0.0)) >= float(t[2]) and Session.award_sticker(str(t[0])) != "":
			Achievements.announce("THANK YOU!", Stickers.name_of(str(t[0])), "A thank-you sticker for the lobby", "sprout_v0")


static func meet(island: int) -> void:
	if not met.has(island):
		met.append(island)
		_dirty = true


## Everyone playing (not the bots) is paid.
static func _pay(n: int) -> void:
	for e in Session.roster:
		if not BotBrain.is_bot(int(e.get("device", 0))):
			Session.add_coins(int(e.slot), n)
	Session.save_economy()


## `helper` did something kind for `friend` (slots). True if it counts: a person did it, and not to the same friend
## again straight after. The coins and the count; what's said is thanks().
static func kind(what: String, helper: int, friend: int, tick: int) -> bool:
	if helper == friend or is_bot(helper):
		return false
	var key := [helper, friend, what]
	if _kind_at.has(key) and tick >= int(_kind_at[key]) and tick - int(_kind_at[key]) < KIND_AGAIN:
		return false
	_kind_at[key] = tick
	Session.add_coins(helper, KIND_PAY)
	Achievements.add(str(KINDS[what][0]))
	Achievements.add("kindness")
	_said.append([thanks(what, helper, friend), helper])
	return true


static func thanks(what: String, helper: int, friend: int) -> String:
	return "Thank you, %s! You %s." % [Session.tag_of(helper), str(KINDS[what][1]) % Session.tag_of(friend)]


## The thank-yous since last time, up on this HUD (World and WorldMap, each tick).
static func say(hud: Hud) -> void:
	for s: Array in _said:
		hud.flash(s[0], 2.5, Art.icon("sprout_v0"), Session.color_of(s[1]))
	_said.clear()


## Once a tick for each player with a friend on their head: carried along far enough, it's a kindness.
static func carrying(helper: int, friend: int, moving: bool, tick: int) -> bool:
	if not moving:
		return false
	_carry[helper] = int(_carry.get(helper, 0)) + 1
	if int(_carry[helper]) < CARRY_TICKS:
		return false
	_carry[helper] = 0
	return kind("carry", helper, friend, tick)


## A round starts: nothing half carried, nobody just thanked (the ticks start over too).
static func round_starts() -> void:
	_kind_at.clear()
	_said.clear()
	_carry.clear()


static func is_bot(slot: int) -> bool:
	for e in Session.roster:
		if int(e.get("slot", -1)) == slot:
			return BotBrain.is_bot(int(e.get("device", 0)))
	return false


## Into the open save file (Achievements writes them together).
static func write(cfg: ConfigFile) -> void:
	if not borrowed:
		cfg.set_value("goals", "state", state())
		_dirty = false


static func dirty() -> bool:
	return _dirty and not borrowed


static func flush() -> void:
	if dirty():
		Achievements.touch()
