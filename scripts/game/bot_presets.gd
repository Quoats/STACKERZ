class_name BotPresets extends RefCounted

## Bots saved to bring out again (the Bots page's Save, and Saved bots): each with its name, its looks, how good it is and
## everything it's like. Kept with this machine's settings, so they're there in every save slot.
## One is a flat dictionary of plain numbers and words (see of()), so it goes as it is to the others in an online game.

const MOST := 24
const KEY := "bot_presets"


static func list() -> Array:
	return Session.settings.get(KEY, [])


## Where the one called `named` is (-1: there isn't one).
static func find(named: String) -> int:
	var all := list()
	for i in all.size():
		if str(all[i].get("name", "")) == named:
			return i
	return -1


## Keeps this bot (roster or lobby entry `e`, in seat `slot`) as it is now, over one of the same name. False: no room.
static func save(slot: int, e: Dictionary) -> bool:
	var all := list().duplicate(true)
	var one := of(slot, e)
	var at := find(str(one.name))
	if at >= 0:
		all[at] = one
	elif all.size() >= MOST:
		return false
	else:
		all.append(one)
	Session.set_setting(KEY, all)
	return true


static func remove(i: int) -> void:
	var all := list().duplicate(true)
	if i >= 0 and i < all.size():
		all.remove_at(i)
		Session.set_setting(KEY, all)


## A bot as it's saved.
static func of(slot: int, e: Dictionary) -> Dictionary:
	var wear := Session.wear_of_entry(slot, e)
	var look := Session.look(int(e.color))
	var named := Session.clean_name(str(e.get("name", "")))
	return clean({name = named if named != "" else "Bot", hat = Hats.id_of(int(e.get("hat", -1))), costume = str(wear.costume), trail = str(wear.trail),
		pets = ",".join((wear.pets as Array).map(func(v: Variant) -> String: return str(int(v)))),
		color = int(e.color) if int(e.color) < Session.COLORS.size() else -1,
		tint = (look.color as Color).to_html(false), metal = float(look.metallic), rough = float(look.roughness), glow = float(look.emissive),
		called = str(look.name), skill = int(e.get("bot_skill", 5)), traits = int(e.get("bot_traits", BotBrain.DEFAULT_TRAITS)),
		warp = int(e.get("bot_warp", BotBrain.WARP_DEFAULT)), learn = str(e.get("bot_learn", "")), team = int(e.get("team", 0))})


## One as it may come from a file or another machine: every part there, and in range. (Who it follows is by seat, which means
## nobody in particular another day: back to whoever manages it.)
static func clean(p: Dictionary) -> Dictionary:
	var traits := int(p.get("traits", BotBrain.DEFAULT_TRAITS))
	if BotBrain.follow_of(traits) >= BotMind.PICK:
		traits = BotBrain.with_follow(traits, BotMind.AUTO)
	var costume := str(p.get("costume", ""))
	var trail := str(p.get("trail", ""))
	var hat := str(p.get("hat", ""))
	var pets := PackedStringArray()
	for v in str(p.get("pets", "")).split(",", false):
		if v.is_valid_int() and int(v) >= 0 and int(v) < Followers.NAMES.size() and not pets.has(v) and pets.size() < Followers.MAX_PER_PLAYER:
			pets.append(v)
	var tint := str(p.get("tint", "ffffff"))
	var skill := clampi(int(p.get("skill", 5)), 1, 9)
	return {name = Session.clean_name(str(p.get("name", "Bot"))), hat = hat if Hats.index_of(hat) >= 0 else "",
		costume = costume if Costumes.ids().has(costume) else "", trail = trail if MapMenus.TRAILS.has(trail) else "", pets = ",".join(pets),
		color = clampi(int(p.get("color", -1)), -1, Session.COLORS.size() - 1), tint = tint if tint.is_valid_html_color() else "ffffff",
		metal = clampf(float(p.get("metal", 0.0)), 0.0, 1.0), rough = clampf(float(p.get("rough", Session.PAINT_ROUGHNESS)), 0.0, 1.0),
		glow = clampf(float(p.get("glow", 0.0)), 0.0, 2.0), called = str(p.get("called", "Custom")).left(16),
		skill = skill, traits = traits, learn = BotLearn.fit(str(p.get("learn", "")), traits, skill), warp = clampi(int(p.get("warp", BotBrain.WARP_DEFAULT)), BotBrain.WARP_MIN, BotBrain.WARP_MAX),
		team = clampi(int(p.get("team", 0)), 0, Session.TEAMS.size() - 1)}


static func look_of(p: Dictionary) -> Dictionary:
	return Session.clean_look({color = Color.html(str(p.tint)), metallic = float(p.metal), roughness = float(p.rough), emissive = float(p.glow), name = str(p.called)})


## Makes the bot in seat `slot` (entry `e` of `all`, the roster or the lobby) this saved one: all but who manages it. A colour
## somebody else has on becomes a look of its own, the same to see; a name somebody has gets a number.
static func put_on(slot: int, e: Dictionary, p: Dictionary, all: Array) -> void:
	p = clean(p)
	var names := []
	var colours := []
	for o: Dictionary in all:
		if not is_same(o, e):
			names.append(str(o.get("name", "")))
			colours.append(int(o.color))
	e.name = str(p.name) if not names.has(str(p.name)) else Session.copy_name(str(p.name), names)
	e.hat = Hats.index_of(str(p.hat)) if str(p.hat) != "" else -1
	e.team = int(p.team)
	e.bot_skill = int(p.skill)
	e.bot_traits = int(p.traits)
	e.bot_warp = int(p.warp)
	e.bot_learn = str(p.learn)
	var color := int(p.color)
	if color >= 0 and not colours.has(color):
		e.color = color
		e.erase("look")
	else:
		var own := Session.COLORS.size()
		while colours.has(own):
			own += 1
		e.color = own
		e.look = look_of(p)
		Session.set_custom_look(own, e.look)
	var pets: Array = Array(str(p.pets).split(",", false)).map(func(v: String) -> int: return int(v))
	var wear := {hat = int(e.hat), costume = str(p.costume), trail = str(p.trail), pets = pets}
	Session.parade.erase(slot)
	Session.grant_worn(slot, wear)
	Session.put_on(slot, wear)
