class_name MapMenus

## The world map's menus (all MapMenu): a player's inventory (power-ups, looks,
## hats, trails), the coin shop, and the Toad houses' little games. Everything bought or won belongs to
## that player alone: their wallet, their storage (Session).

## What the shop sells, and for how much.
const POWER_PRICES := {"speed": 30, "jump": 30, "triple_jump": 40, "wings": 60, "lasso": 50, "spurs": 50,
	"cutlass": 60, "parrot": 60, "ankh": 80, "sun_disc": 60, "blaster": 70, "moon_boots": 60, "bubbles": 60, "bow": 60,
	"fire_flower": 70, "hammer": 70, "claws": 60, "jetpack": 80, "magnet": 50, "twin": 90,
	"star": 100}
const LIFE_PRICE := 50
## What each power-up does once you have it in a level (the shop says it under the list).
const POWER_INFO := {"speed": "Run faster.", "jump": "Jump higher.",
	"triple_jump": "One more jump in the air.", "star": "A while of being unbeatable: touch enemies to knock them out.",
	"wings": "An extra air jump, and hold Jump while falling to glide.",
	"lasso": "Spin throws a rope: it knocks out an enemy, or pulls a friend over to you.",
	"spurs": "Run in mid-air dashes straight ahead, once per jump.",
	"cutlass": "Your spin becomes a long sword slash.", "parrot": "Three extra flaps after your jumps.",
	"ankh": "Saves you once from a knock-out or a pit.",
	"sun_disc": "Spin throws a disc that flies out and comes back, knocking out what it touches.",
	"blaster": "Spin fires a fast bolt: it knocks out the first enemy and hurts bosses.",
	"moon_boots": "Half gravity: higher, floatier jumps.",
	"bubbles": "Spin blows bubbles that trap enemies. Land on an empty one to bounce high.",
	"bow": "Spin shoots an arrow in an arc (hold Up to lob it). It rings targets too.",
	"fire_flower": "Spin throws bouncing fireballs.",
	"hammer": "Spin tosses a hammer that smashes through enemies and bricks.",
	"claws": "Grip and climb walls (hold Up), and wall jump off the same wall again and again.",
	"jetpack": "After your double jump, hold Jump to fly up (it refuels on the ground).",
	"magnet": "Nearby coins fly to you.",
	"twin": "A copy of you pops out and does everything you do. A hit pops it; get more for a bigger crew.",
	"1up": "One more life."}
## How a bought power-up gets used.
const POWER_HOWTO := "Bought ones wait in your inventory: open it, pick one and who gets it, and they start the next level with it."
const HAT_PRICE := 150
const RARE_HATS := {"crown": 400, "halo": 300, "dragon": 300, "wizard": 250, "knight": 250, "unicorn": 300,
	"samurai": 250, "cake": 200, "rainbow_cloud": 300, "sunflower": 200, "shark": 200}
## Trails (Trail.KINDS: how they look): name, price. Also found in crystal chests.
const TRAILS := {"sparkle": ["Sparkle Trail", 100], "hearts": ["Heart Trail", 120], "bubbles": ["Bubble Trail", 120],
	"fire": ["Fire Trail", 150], "stars": ["Star Trail", 200], "rainbow": ["Rainbow Trail", 250],
	"notes": ["Music Trail", 120], "leaves": ["Autumn Trail", 120], "snow": ["Snowflake Trail", 150],
	"flowers": ["Flower Trail", 150], "confetti": ["Confetti Trail", 150], "ghosts": ["Spooky Trail", 180],
	"bats": ["Bat Trail", 180], "zap": ["Thunder Trail", 200], "paint": ["Paint Trail", 200],
	"comet": ["Comet Trail", 250], "coins": ["Coin Trail", 300], "afterimage": ["Afterimage Trail", 350],
	"petals": ["Blossom Trail", 150], "smoke": ["Smoke Trail", 120], "candy": ["Candy Trail", 150],
	"skulls": ["Skull Trail", 180], "cash": ["Cash Trail", 300], "feathers": ["Feather Trail", 150],
	"butterflies": ["Butterfly Trail", 200], "embers": ["Ember Trail", 180], "glitter": ["Glitter Trail", 250],
	"slime": ["Slime Trail", 200],
	"moons": ["Moon Trail", 200], "diamonds": ["Diamond Trail", 300], "clovers": ["Lucky Clover Trail", 150],
	"raindrops": ["Rain Trail", 120], "pixels": ["Pixel Trail", 180], "bubblegum": ["Bubblegum Trail", 150],
	"paws": ["Paw Print Trail", 120], "footprints": ["Footprint Trail", 100], "orbs": ["Orb Trail", 220],
	"runes": ["Rune Trail", 250], "shards": ["Ice Shard Trail", 200], "sand": ["Sand Trail", 100],
	"dice": ["Dice Trail", 180], "cards": ["Card Trail", 200], "donuts": ["Donut Trail", 180],
	"fruit": ["Fruit Trail", 160], "gems": ["Gem Trail", 300], "rings": ["Ripple Trail", 200],
	"chevrons": ["Speed Trail", 220], "hexes": ["Hex Trail", 220], "binary": ["Binary Trail", 250],
	"planets": ["Planet Trail", 280], "fish": ["Fish Trail", 180], "balloons": ["Balloon Trail", 200],
	"popcorn": ["Popcorn Trail", 150], "crowns": ["Crown Trail", 350], "eyes": ["Eyeball Trail", 180],
	"fireworks": ["Firework Trail", 300], "bones": ["Bone Trail", 160], "nebula": ["Nebula Trail", 320],
	"doves": ["Dove Trail", 250], "crosses": ["Shining Cross Trail", 300], "suns": ["Sunshine Trail", 220], "aurora": ["Aurora Trail", 320],
	"magma": ["Magma Trail", 240], "mint": ["Mint Swirl Trail", 150], "berries": ["Blueberry Trail", 150], "lemons": ["Lemon Trail", 130],
	"melons": ["Watermelon Trail", 150], "jellyfish": ["Jellyfish Trail", 240], "stardust": ["Stardust Trail", 280], "shells": ["Seashell Trail", 150],
	"cupcakes": ["Cupcake Trail", 180], "ladybugs": ["Ladybug Trail", 180], "mushrooms": ["Mushroom Trail", 160], "puzzle": ["Puzzle Trail", 180],
	"planes": ["Paper Plane Trail", 200], "pizza": ["Pizza Trail", 180], "ribbons": ["Ribbon Trail", 220], "toxic": ["Goo Bubble Trail", 220]}
## Toad house prizes.
const CHEST_PRIZES: Array[String] = ["speed", "jump", "triple_jump", "wings", "parrot", "moon_boots", "jetpack",
	"magnet", "twin", "star"]


static func power_name(kind: String) -> String:
	return str(World.POWER_NAMES.get(kind, kind.capitalize()))


## A prize's short name ("30 coins", "a 1-UP", "Wings").
static func prize_name(kind: String) -> String:
	if kind.begins_with("coins:"):
		return kind.get_slice(":", 1) + " coins"
	return str({"coin": "10 coins", "1up": "a 1-UP", "2up": "a 2-UP", "3up": "a 3-UP"}.get(kind, power_name(kind)))


static func _toast(map, text: String, slot: int, good := true) -> void:
	map.hud.flash(text, 1.6, null, Session.look_color(Session.color_index_of(slot)) if good else Hud.BAD)


## A prize from a Toad house into `slot`'s storage (or straight away: coins, lives).
static func give_prize(map, slot: int, kind: String) -> String:
	if kind.begins_with("coins:"):
		Session.add_coins(slot, int(kind.get_slice(":", 1)))
		return prize_name(kind)
	match kind:
		"coin":
			Session.add_coins(slot, 10)
			return "10 coins"
		"1up":
			Session.lives[slot] = Session.lives_of(slot) + 1
			return "a 1-UP"
		"2up":
			Session.lives[slot] = Session.lives_of(slot) + 2
			return "a 2-UP"
		"3up":
			Session.lives[slot] = Session.lives_of(slot) + 3
			return "a 3-UP"
	if Session.store_power(slot, kind):
		return power_name(kind) + " (in storage)"
	Session.queue_power(slot, kind)  # storage full: it's yours for the next level instead
	return power_name(kind) + " (for the next level)"


# ============================================================================
# Bots: the lobby's Bots page, from the map's pause menu
# ============================================================================


## The game house `kind` plays with player `slot` (null: it has none, just a gift).
static func house_game(kind: String, map, slot: int) -> House:
	var who: Array[int] = [slot]
	match kind:
		"items":
			return Chests.new(map, who)
		"slots":
			return Slots.new(map, who)
		"lives":
			return Lives.new(map, who)
	return null


## An island's seed, by name ("Acorn", "Coconut"...).
static func seed_name(w: int) -> String:
	return str(Session.SEED_NAMES[clampi(w, 0, Session.SEED_NAMES.size() - 1)])

## Online, OwnMenus runs everyone's menus on every machine (the same ticks everywhere): a menu that isn't this
## machine's player's is run quiet - you don't hear clicks from a menu you can't see.
static var quiet := false


static func sfx(sound: StringName, at: Variant = null, pitch := 1.0) -> void:
	if quiet:
		return
	if at == null:
		Sfx.play(sound)
	else:
		Sfx.play(sound, at, pitch)


class Bots extends MapMenu:
	var page: BotsPage

	func title() -> String:
		return "Bots"

	func make_view() -> Control:
		page = BotsPage.new(map, slot)
		return page

	func step(f: InputFrame) -> bool:
		return page.step(f, 1.0 / 60.0)


# ============================================================================
# Inventory: the dedicated Storage action on the map
# ============================================================================

## One player's things, in four tabs (LB / RB), drawn by InventoryView:
##   Power-ups  NSMBW-style: pick a stored one, then who starts the next level
##              with it. The cursor starts on you, set apart from everyone else,
##              so sharing is always a deliberate move (alone, it's yours at once).
##              Down from them is everyone playing: a bot you manage, picked, and
##              it's that bot's things you're going through (visit), on every tab.
##              It can wear whatever you could. Back: your own again.
##   Looks      the colours (one a friend wears is theirs), your own look from
##              the look editor, and offline the looks saved on this machine.
##   Hats       every hat: wear one you have; the rest say how to get them.
##   Costumes   every costume (Costumes): wear one you have, or none.
##   Trails     wear one you have (the shop, crystal chests), or none.
##   Pets       every sprout you've freed from a cage: pick up to 12 to follow you.
## Like every map menu it runs on the owner's lockstep input, so whatever
## changes lands the same on every machine (which is why saved looks, kept per
## machine, are only offered offline).
class Inventory extends MapMenu:
	enum Tab { POWERS, LOOKS, HATS, COSTUMES, TRAILS, PETS, FAVS }
	const TAB_NAMES: Array[String] = ["Power-ups", "Looks", "Hats", "Costumes", "Trails", "Pets", "Favourites"]
	const GRID_COLS := 10  # looks, hats, trails and pets
	enum Stage { PICK, GIVE }
	var tab := Tab.POWERS
	var stage := Stage.PICK
	var target := 0  # index into recipients(): 0 is always you
	var _sels := {}  # tab -> where its cursor was, while you look at another
	var _own := {}   # their own look when the menu opened (it stays on offer)
	var _saved: Array[Dictionary] = []  # offline: the looks saved on this machine
	var bar := false   # the cursor's up on the search bar
	var find_asked := 0  # goes up each time they ask for the search: their own machine's view opens it (InventorySearch)
	var drop_ask := 0  # Power-ups tab: Spin once asks "drop out?", again within a few seconds leaves (map ticks)
	var driver := 0    # whose controls work it: yours, also in a bot's things (`slot`: whose things they are)
	var home := 0      # whose it was opened on (Back goes there, then closes)
	var been: Array[int] = []  # everyone whose things were looked through
	var people := false  # Power-ups tab: the cursor's down among the players...
	var person := 0      # ...on this one (recipients())

	func _init(p_map, p_slot: int, p_driver := -1, p_tab := Tab.POWERS) -> void:
		super(p_map, p_slot)
		driver = p_driver if p_driver >= 0 else p_slot
		home = p_slot
		tab = p_tab
		if not Net.is_online():
			_saved = LookEditor.saved()
		_learn()
		sel = _start(tab)

	## What to remember about whoever's things these are.
	func _learn() -> void:
		if not been.has(slot):
			been.append(slot)
		var mine := int(_entry().get("color", 0))
		_own = Session.look(mine).duplicate() if mine >= Session.COLORS.size() else {}
		person = 0
		var r := recipients()
		for i in range(r.size() - 1, 0, -1):  # (the cursor starts on the first of your bots)
			if may_change(r[i]):
				person = i

	func owner_slot() -> int:
		return driver

	## Going through a bot's things, not your own.
	func visiting() -> bool:
		return slot != driver

	## Are player `s`'s things yours to go through? Your own, and the bots you manage.
	func may_change(s: int) -> bool:
		if s == driver:
			return true
		for e in Session.roster:
			if int(e.slot) == s:
				return BotBrain.is_bot(int(e.device)) and BotBrain.answers_to(int(e.get("bot_owners", 0)), driver)
		return false

	## Over to player `s`'s things.
	func visit(s: int, on := Tab.LOOKS) -> void:
		slot = s
		tab = on
		stage = Stage.PICK
		people = false
		bar = false
		_sels.clear()
		_learn()
		sel = _start(tab)

	func title() -> String:
		return "%s's inventory" % Session.tag_of(slot)

	## Drop in / out, as in couch play (online too: the host says when), and never the last player.
	func can_drop_out() -> bool:
		return map.players.size() > 1 and not visiting()

	func can_drop_in() -> bool:
		return map.can_drop_in()

	func make_view() -> Control:
		return InventoryView.new(self)

	## You first, then everyone else on the map in slot order.
	func recipients() -> Array[int]:
		var out: Array[int] = [slot]
		for p in map.players:
			if p.slot != slot:
				out.append(p.slot)
		return out

	func selected_kind() -> String:
		var s := Session.stored(slot)
		return str(s[sel]) if tab == Tab.POWERS and sel >= 0 and sel < s.size() else ""

	func _entry() -> Dictionary:
		for e in Session.roster:
			if int(e.slot) == slot:
				return e
		return {}

	## Every look on offer: {look, preset (index) | own | saved}.
	func looks() -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for i in Session.COLORS.size():
			out.append({look = Session.look(i), preset = i})
		if not _own.is_empty():
			out.append({look = _own, own = true})
		for l in _saved:
			out.append({look = l, saved = true})
		return out

	## The player in another slot wearing preset `i`, or -1.
	func taken_by(i: int) -> int:
		for e in Session.roster:
			if int(e.slot) != slot and int(e.color) == i:
				return int(e.slot)
		return -1

	## Whether look entry `k` (looks()) is the one worn now.
	func wearing_look(k: int) -> bool:
		var l: Dictionary = looks()[k]
		var mine := int(_entry().get("color", 0))
		if l.has("preset"):
			return int(l.preset) == mine
		return mine >= Session.COLORS.size() and Session.look(mine) == Session.clean_look(l.look)

	## "No hat" (-1), then every hat.
	func hats() -> Array[int]:
		var out: Array[int] = [-1]
		for i in Hats.count():
			out.append(i)
		return out

	func can_wear(hat: int) -> bool:
		return hat < 0 or hats_had().has(hat)

	## The hats there are to put on (a bot: whatever you have too).
	func hats_had() -> Array[int]:
		var out := Session.hats_for(slot)
		if visiting():
			for h in Session.hats_for(driver):
				if not out.has(h):
					out.append(h)
		return out

	## How to get a hat you don't have yet.
	func how_to_get(hat: int) -> String:
		if Hats.found_only(hat):
			return Hats.where_found(hat)
		var id := Hats.id_of(hat)
		var ways: Array[String] = []
		for a in Achievements.LIST:
			if str(a[5]) == id:
				ways.append("%s: %s" % [a[1], a[2]])
				break
		ways.append("the shop (%d coins)" % int(MapMenus.RARE_HATS.get(id, MapMenus.HAT_PRICE)))
		ways.append("a crystal chest")
		return "Get it from " + ", or ".join(ways)

	## "" (no costume), then every costume.
	func costumes() -> Array[String]:
		var out: Array[String] = [""]
		out.append_array(Costumes.ids())
		return out

	func owns_costume(c: String) -> bool:
		return c == "" or Session.owns_costume(slot, c) or (visiting() and Session.owns_costume(driver, c))

	func costume_name(c: String) -> String:
		return "No costume" if c == "" else Costumes.name_of(c)

	func how_to_get_costume(c: String) -> String:
		var a := Achievements.gives("costume", c)
		if not a.is_empty():
			return "Achievement - %s: %s" % [a[1], a[2]]
		return "Get it from the shop (%d coins), or a crystal chest" % Costumes.price_of(c)

	## "" (no trail), then every trail.
	func trails() -> Array[String]:
		var out: Array[String] = [""]
		for t: String in MapMenus.TRAILS:
			out.append(t)
		return out

	func owns_trail(t: String) -> bool:
		return t == "" or Session.owns_trail(slot, t) or (visiting() and Session.owns_trail(driver, t))

	func trail_name(t: String) -> String:
		return "No trail" if t == "" else str(MapMenus.TRAILS[t][0])

	## How to get a trail you don't have yet.
	func how_to_get_trail(t: String) -> String:
		var a := Achievements.gives("trail", t)
		if not a.is_empty():
			return "Achievement - %s: %s" % [a[1], a[2]]
		return "Get it from the shop (%d coins), or a crystal chest" % int(MapMenus.TRAILS[t][1])

	## Every sprout kind (Followers.NAMES), found or not.
	func pets() -> Array[int]:
		var out: Array[int] = []
		for v in Followers.VARIANTS:
			out.append(v)
		return out

	func owns_pet(v: int) -> bool:
		return Session.pets_of(slot).has(v) or (visiting() and Session.pets_of(driver).has(v))

	func pet_name(v: int) -> String:
		return Followers.NAMES[v]  # (a pet you haven't met shows its name too: it just can't come along)

	## The sprouts following you now (in order).
	func following() -> Array:
		return Session.parade.get(slot, [])

	## The Favourites tab: everything starred (Favourites keys), grouped by kind.
	func favs() -> Array[String]:
		return Favourites.list(driver)  # (yours, in a bot's things too: to put on it)

	## The favourite key of item `k` on tab `t` ("" for none: power-ups, "no hat", your own unsaved look).
	func fav_key(t: int, k: int) -> String:
		match t:
			Tab.LOOKS:
				var l := looks()
				return Favourites.look_key(l[k]) if k >= 0 and k < l.size() else ""
			Tab.HATS:
				return "hat:" + Hats.id_of(k - 1) if k >= 1 and k <= Hats.count() else ""
			Tab.COSTUMES:
				var c := costumes()
				return "costume:" + c[k] if k >= 1 and k < c.size() else ""
			Tab.TRAILS:
				var tr := trails()
				return "trail:" + tr[k] if k >= 1 and k < tr.size() else ""
			Tab.PETS:
				return "pet:%d" % k if k >= 0 and k < Followers.VARIANTS else ""
			Tab.FAVS:
				var f := favs()
				return f[k] if k >= 0 and k < f.size() else ""
		return ""

	## Can `key` be starred (yours to wear)?
	func owns_fav(key: String) -> bool:
		var id := Favourites.id_of(key)
		match Favourites.kind_of(key):
			"hat":
				return can_wear(Hats.index_of(id))
			"costume":
				return owns_costume(id)
			"trail":
				return owns_trail(id)
			"pet":
				return owns_pet(int(id))
		return key != ""

	## Run ([X] / Shift, or the star button): the thing under the cursor in or out of your favourites.
	func toggle_fav() -> void:
		var key := fav_key(tab, sel)
		if key == "" or not owns_fav(key):
			MapMenus._toast(map, ("Only colours and saved looks can be favourites" if tab == Tab.LOOKS
				else ("Get it first, then it can be a favourite" if key != "" else "Pick something to favourite")), slot, false)
			MapMenus.sfx(&"ui_back")
			return
		var on := Favourites.toggle(driver, key)
		MapMenus.sfx(&"pop" if on else &"ui_back")
		if tab == Tab.FAVS:
			sel = clampi(sel, 0, maxi(count() - 1, 0))

	func _wear_fav(key: String) -> void:
		var id := Favourites.id_of(key)
		match Favourites.kind_of(key):
			"look":
				if id.begins_with("saved:"):
					for l in looks():
						if Favourites.look_key(l) == key:
							_wear_look(l)
							return
				else:
					_wear_look({look = Session.look(int(id)), preset = int(id)})
			"hat":
				_wear_hat(Hats.index_of(id))
			"costume":
				_wear_costume(id)
			"trail":
				_wear_trail(id)
			"pet":
				_toggle_pet(int(id))

	func count() -> int:
		match tab:
			Tab.PETS:
				return pets().size()
			Tab.LOOKS:
				return looks().size()
			Tab.HATS:
				return hats().size()
			Tab.COSTUMES:
				return costumes().size()
			Tab.TRAILS:
				return trails().size()
			Tab.FAVS:
				return favs().size()
		return Session.stored(slot).size()

	## Where a tab's cursor starts: on what you have on.
	func _start(t: Tab) -> int:
		match t:
			Tab.LOOKS:
				var l := looks()
				for k in l.size():
					if wearing_look(k):
						return k
			Tab.HATS:
				return maxi(hats().find(Session.hat_of(slot)), 0)
			Tab.COSTUMES:
				return maxi(costumes().find(Session.costume_of(slot)), 0)
			Tab.TRAILS:
				return maxi(trails().find(Session.trail_of(slot)), 0)
		return 0

	## A text version of the menu (what InventoryView shows, for logs and tests).
	func lines() -> Array:
		var out: Array = ["< %s >" % TAB_NAMES[tab]]
		match tab:
			Tab.POWERS:
				var s := Session.stored(slot)
				if s.is_empty():
					out.append("(Empty: win some at the Item Houses or buy some at the shop!)")
				for i in s.size():
					out.append(("> %s <" if i == sel else "%s") % MapMenus.power_name(str(s[i])))
				if stage == Stage.GIVE:
					var r := recipients()
					out.append("Give %s to: %s" % [MapMenus.power_name(selected_kind()),
						"You" if target == 0 else Session.tag_of(r[target])])
			Tab.LOOKS:
				var l := looks()
				out.append(str(l[sel].look.name) if sel < l.size() else "")
			Tab.HATS:
				var h := hats()[sel]
				out.append("No hat" if h < 0 else Hats.name_of(h) + ("" if can_wear(h) else "  (" + how_to_get(h) + ")"))
			Tab.COSTUMES:
				var c := costumes()[sel]
				out.append(costume_name(c) + ("" if owns_costume(c) else "  (" + how_to_get_costume(c) + ")"))
			Tab.TRAILS:
				var t := trails()[sel]
				out.append(trail_name(t) + ("" if owns_trail(t) else "  (" + how_to_get_trail(t) + ")"))
			Tab.PETS:
				out.append(pet_name(sel) + ("  (following)" if following().has(sel) else ""))
				if owns_pet(sel):
					out.append("%s, level %d%s" % [PetGrowth.STAGE_NAMES[PetGrowth.stage_of(slot, sel)], PetGrowth.level_of(slot, sel),
						"  (your buddy)" if PetGrowth.buddy_of(slot) == sel else ""])
			Tab.FAVS:
				var f := favs()
				if f.is_empty():
					out.append("(No favourites yet)")
				for i in f.size():
					var row := "%s: %s" % [Favourites.KIND_NAMES[Favourites.kind_of(f[i])], Favourites.name_of(f[i])]
					out.append(("> %s <" if i == sel else "%s") % row)
		if tab != Tab.POWERS and Favourites.has(driver, fav_key(tab, sel)):
			out.append("(a favourite)")
		return out

	func step(f: InputFrame) -> bool:
		if tab == Tab.POWERS and stage == Stage.GIVE:
			return _step_give(f)
		var still := f.move_x == 0.0 and f.move_y == 0.0  # (a D-pad direction may be bound to an action too: then it just moves)
		if still and f.just(InputFrame.GRAB) and not f.just(InputFrame.NEXT) and not f.just(InputFrame.PREV):  # (F; a pad's RB is Grab and Next both: Next)
			bar = false
			find_asked += 1
			return false
		if bar:
			return _step_bar(f)
		if still and tab == Tab.LOOKS and (f.just(InputFrame.SPIN) or f.just(InputFrame.CROUCH)) and not f.just(InputFrame.NEXT):  # (Y, C, or the team button)
			next_team(1)
			return false
		drop_ask = maxi(drop_ask - 1, 0)
		if tab == Tab.POWERS and f.just(InputFrame.SPIN) and can_drop_out():  # Drop out (offline couch play)
			if drop_ask > 0:
				map.drop_out(slot)
				return true
			drop_ask = 180
			MapMenus._toast(map, "%s: press %s again to drop out" % [Session.tag_of(slot), "Spin"], slot, false)
			MapMenus.sfx(&"ui_move")
			return false
		if tab == Tab.PETS and f.just(InputFrame.SPIN):  # every pet home at once
			send_all_home()
			return false
		if tab == Tab.PETS and not _back(f) and not f.just(InputFrame.PREV) and not f.just(InputFrame.NEXT):
			if f.just(InputFrame.POUND):  # (RT / Ctrl, or the treat button)
				give_treat()
				return false
			if f.just(InputFrame.CROUCH):  # (LT / C, or the buddy button)
				make_buddy()
				return false
		if tab != Tab.POWERS and f.just(InputFrame.RUN) and not _back(f):  # star / unstar it (a pad's B is Run and Back both: Back)
			toggle_fav()
			return false
		if f.just(InputFrame.PREV) or f.just(InputFrame.NEXT):
			_sels[tab] = sel
			tab = wrapi(tab + (1 if f.just(InputFrame.NEXT) else -1), 0, Tab.size()) as Tab
			sel = int(_sels.get(tab, _start(tab)))
			people = false
			_axis = 0
			_side = 0
			MapMenus.sfx(&"ui_move")
			return false
		if _back(f):
			MapMenus.sfx(&"ui_back")
			if slot == home:
				return true
			var was := slot
			visit(home, Tab.POWERS)  # (back to where they came from)
			people = true
			person = maxi(recipients().find(was), 0)
			return false
		var n := count()
		var dx := _horizontal(f)
		var dy := _vertical(f)
		if people:
			_step_people(dx, dy, _confirm(f))
			return false
		if tab == Tab.POWERS and dy > 0 and dx == 0 and recipients().size() > 1:  # (down: everyone playing)
			people = true
			MapMenus.sfx(&"ui_move")
			return false
		if dy < 0 and dx == 0 and (n == 0 or sel < (1 if tab == Tab.POWERS else GRID_COLS)):  # (up off the top: the search bar)
			bar = true
			MapMenus.sfx(&"ui_move")
		elif n > 0 and (dx != 0 or dy != 0):
			if tab == Tab.POWERS:
				sel = wrapi(sel + dx + dy, 0, n)
			else:
				sel = wrapi(sel + dx, 0, n) if dx != 0 else clampi(sel + dy * GRID_COLS, 0, n - 1)
			MapMenus.sfx(&"ui_move")
		elif _confirm(f) and n > 0:
			_use()
		return false

	## Down among the players: along them, up again, and Jump goes through that one's things, if they're yours to change.
	func _step_people(dx: int, dy: int, picked: bool) -> void:
		var r := recipients()
		person = clampi(person, 0, r.size() - 1)
		if dx != 0:
			person = wrapi(person + dx, 0, r.size())
			MapMenus.sfx(&"ui_move")
		elif dy < 0:
			people = false
			MapMenus.sfx(&"ui_move")
		elif picked:
			var s := r[person]
			if s == slot:  # (these are theirs)
				people = false
				MapMenus.sfx(&"ui_move")
			elif may_change(s):
				visit(s, Tab.POWERS if s == driver else Tab.LOOKS)
				MapMenus.sfx(&"ui_confirm")
			else:
				MapMenus._toast(map, not_yours(s), slot, false)
				MapMenus.sfx(&"ui_back")

	## Why `s`'s things aren't yours to change.
	func not_yours(s: int) -> String:
		for e in Session.roster:
			if int(e.slot) == s and BotBrain.is_bot(int(e.device)):
				var who := PackedStringArray()
				for o in Session.roster:
					if int(e.get("bot_owners", 0)) & (1 << int(o.slot)) != 0:
						who.append(Session.tag_of(int(o.slot)))
				return "Only %s can change %s's things" % [" and ".join(who), Session.tag_of(s)]
		return "%s's things are their own to change" % Session.tag_of(s)

	## On the search bar: Jump opens it, down goes back to the things, LB / RB still change tab.
	func _step_bar(f: InputFrame) -> bool:
		if f.just(InputFrame.PREV) or f.just(InputFrame.NEXT):
			bar = false
			return step(f)
		if f.just(InputFrame.JUMP):
			find_asked += 1
			bar = false
		elif _back(f):
			MapMenus.sfx(&"ui_back")
			return true
		elif _vertical(f) > 0:
			bar = false
			MapMenus.sfx(&"ui_move")
		_horizontal(f)
		return false

	## The team they're on, one along (Session.TEAMS).
	func next_team(dir: int) -> void:
		Session.cycle_team(slot, dir)
		map.on_cosmetics_changed(slot)
		MapMenus.sfx(&"ui_confirm")

	func _use() -> void:
		match tab:
			Tab.POWERS:
				if recipients().size() == 1:
					_give(slot)
				else:
					stage = Stage.GIVE
					target = 0
					_axis = 0
					_side = 0
					MapMenus.sfx(&"ui_confirm")
			Tab.LOOKS:
				_wear_look(looks()[sel])
			Tab.HATS:
				_wear_hat(hats()[sel])
			Tab.COSTUMES:
				_wear_costume(costumes()[sel])
			Tab.TRAILS:
				_wear_trail(trails()[sel])
			Tab.PETS:
				_toggle_pet(sel)
			Tab.FAVS:
				_wear_fav(favs()[sel])

	func _wear_hat(h: int) -> void:
		if not can_wear(h):
			MapMenus._toast(map, how_to_get(h), slot, false)
			MapMenus.sfx(&"ui_back")
			return
		_entry().hat = h
		map.on_cosmetics_changed(slot)
		MapMenus.sfx(&"ui_confirm")

	func _wear_costume(c: String) -> void:
		if not owns_costume(c):
			MapMenus._toast(map, how_to_get_costume(c), slot, false)
			MapMenus.sfx(&"ui_back")
			return
		var oc: Dictionary = Session.owned_of(slot).duplicate(true)
		oc.costume = c
		Session.set_owned(slot, oc)
		map.on_cosmetics_changed(slot)
		MapMenus.sfx(&"ui_confirm")

	func _wear_trail(t: String) -> void:
		if not owns_trail(t):
			MapMenus._toast(map, how_to_get_trail(t), slot, false)
			MapMenus.sfx(&"ui_back")
			return
		var o: Dictionary = Session.owned_of(slot).duplicate(true)
		o.trail = t
		Session.set_owned(slot, o)
		map.on_cosmetics_changed(slot)
		MapMenus.sfx(&"ui_confirm")

	## Every pet following you sent home in one go.
	func send_all_home() -> void:
		if following().is_empty():
			MapMenus.sfx(&"ui_back")
			return
		Session.parade.erase(slot)
		Session.set_pets_on(slot, [])
		map.on_cosmetics_changed(slot)
		map.hud.refresh_roster_card(slot)
		MapMenus._toast(map, "%s: every pet sent home" % Session.tag_of(slot), slot, false)
		MapMenus.sfx(&"ui_confirm")

	## A treat for the pet under the cursor (PetGrowth.feed).
	func give_treat() -> void:
		var v := sel
		var why := ""
		if not owns_pet(v):
			why = "You haven't met this one yet"
		elif PetGrowth.level_of(slot, v) >= PetGrowth.MAX_LEVEL:
			why = "%s is all grown up!" % pet_name(v)
		elif PetGrowth.treats_of(slot) <= 0:
			why = "No treats left! Find them in chests and secrets, and by beating bosses and daily challenges"
		if why != "":
			MapMenus._toast(map, why, slot, false)
			MapMenus.sfx(&"ui_back")
			return
		var was := PetGrowth.stage_of(slot, v)
		PetGrowth.feed(slot, v)
		if PetGrowth.stage_of(slot, v) != was:
			map.on_cosmetics_changed(slot)  # (its perk's a bit stronger)
		MapMenus.sfx(&"pop")

	## The pet under the cursor as the buddy: it comes along too, if it wasn't.
	func make_buddy() -> void:
		var v := sel
		if not owns_pet(v):
			MapMenus._toast(map, "You haven't met this one yet", slot, false)
			MapMenus.sfx(&"ui_back")
			return
		if not following().has(v):
			_toggle_pet(v)
			if not following().has(v):
				return  # (the line's full: it said so)
		PetGrowth.set_buddy(slot, v)
		map.on_cosmetics_changed(slot)
		MapMenus._toast(map, "%s is your buddy: it %s (%s)" % [pet_name(v), PetGrowth.perk_words(v), PetGrowth.POWER_NAMES[PetGrowth.perk_kind(v)]], slot, false)
		MapMenus.sfx(&"ui_confirm")

	## A pet: bring it along, or send it home.
	func _toggle_pet(v: int) -> void:
		if not owns_pet(v):
			MapMenus._toast(map, Followers.how_to_meet(v), slot, false)
			MapMenus.sfx(&"ui_back")
			return
		var line: Array = following().duplicate()
		if line.has(v):
			line.erase(v)
		elif line.size() >= Followers.MAX_PER_PLAYER:
			MapMenus._toast(map, "%d follow you at most: send one home first" % Followers.MAX_PER_PLAYER, slot, false)
			MapMenus.sfx(&"ui_back")
			return
		else:
			line.append(v)
		if line.is_empty():
			Session.parade.erase(slot)
		else:
			Session.parade[slot] = line
		Session.set_pets_on(slot, line)
		map.on_cosmetics_changed(slot)
		map.hud.refresh_roster_card(slot)
		MapMenus.sfx(&"ui_confirm")

	func _wear_look(it: Dictionary) -> void:
		var e := _entry()
		if e.is_empty():
			return
		var n := Session.COLORS.size()
		if it.has("preset"):
			var who := taken_by(int(it.preset))
			if who >= 0:
				MapMenus._toast(map, "%s is wearing %s" % [Session.tag_of(who), Session.look_name(int(it.preset))], slot, false)
				MapMenus.sfx(&"ui_back")
				return
			e.color = int(it.preset)
			e.erase("look")
		else:  # your own look, or one saved here: it gets a colour index past the presets
			var idx := int(e.color)
			if idx < n:
				idx = n
				while Session.roster.any(func(o: Dictionary) -> bool: return int(o.color) == idx):
					idx += 1
			Session.set_custom_look(idx, it.look)
			e.color = idx
			e.look = Session.clean_look(it.look)
		map.on_cosmetics_changed(slot)
		MapMenus.sfx(&"ui_confirm")
		MapMenus._toast(map, "%s is now %s!" % [Session.tag_of(slot), Session.look_name(int(e.color))], slot)

	func _step_give(f: InputFrame) -> bool:
		var r := recipients()
		_vertical(f)
		var d := _horizontal(f)
		if _back(f):
			stage = Stage.PICK
			MapMenus.sfx(&"ui_back")
		elif d != 0:
			target = wrapi(target + d, 0, r.size())
			MapMenus.sfx(&"ui_move")
		elif _confirm(f):
			_give(r[clampi(target, 0, r.size() - 1)])
			stage = Stage.PICK
		return false

	func _give(to: int) -> void:
		var kind := Session.give_stored(slot, sel, to)
		if kind == "":
			return
		sel = clampi(sel, 0, maxi(Session.stored(slot).size() - 1, 0))
		MapMenus.sfx(&"powerup")
		var what := MapMenus.power_name(kind)
		if to == slot:
			MapMenus._toast(map, "%s will start the next level with %s!" % [Session.tag_of(slot), what], slot)
		else:
			MapMenus._toast(map, "%s gave %s to %s!" % [Session.tag_of(slot), what, Session.tag_of(to)], slot)
			if not visiting():  # (out of a bot's storage: no gift of yours)
				Goals.kind("gift", slot, to, int(map.get("tick")) if map.get("tick") != null else int(map.get("tick_count")))
		Session.save_economy()


# ============================================================================
# The coin shop (the map pause menu's "Shop", and shop houses)
# ============================================================================

class Shop extends MapMenu:
	var _category_ids: Array[String] = []
	var _category_items: Dictionary = {}
	var _category := 0
	var _category_selections: Dictionary = {}

	func _init(p_map, p_slot: int) -> void:
		super(p_map, p_slot)
		_build()

	func _build() -> void:
		_category_ids.clear()
		_category_items.clear()

		var powers: Array = []
		for k in MapMenus.POWER_PRICES:
			powers.append(["power", k, MapMenus.power_name(k), MapMenus.POWER_PRICES[k]])
		powers.sort_custom(func(a, b): return a[2] < b[2])
		if Session.lives_enabled():
			powers.push_front(["life", "1up", "1-UP", MapMenus.LIFE_PRICE])  # (first: no tab of its own)
		_add_category("Power-ups", "power", powers)

		var trails: Array = []
		for t in MapMenus.TRAILS:
			if not Achievements.gives("trail", t).is_empty():
				continue  # (earned, not sold)
			trails.append(["trail", t, MapMenus.TRAILS[t][0], MapMenus.TRAILS[t][1]])
		trails.sort_custom(func(a, b): return a[3] < b[3])
		_add_category("Trails", "trails", trails)

		var wearable := Session.hats_for(slot, true)
		var hats: Array = []
		for i in Hats.count():
			if not wearable.has(i) and not Hats.found_only(i):  # (the crowns are found, not sold)
				var id := Hats.id_of(i)
				hats.append(["hat", id, Hats.name_of(i), int(MapMenus.RARE_HATS.get(id, MapMenus.HAT_PRICE))])
		hats.sort_custom(func(a, b): return a[3] < b[3])
		_add_category("Hats", "hats", hats)

		var costumes: Array = []
		for c in Costumes.ids():
			if not Achievements.gives("costume", c).is_empty():
				continue
			costumes.append(["costume", c, Costumes.name_of(c), Costumes.price_of(c)])
		costumes.sort_custom(func(a, b): return a[3] < b[3])
		_add_category("Costumes", "costumes", costumes)

		var pets: Array = []  # this island's own pets (only sold here), the ones not met yet
		for v: int in Seeds.PETS[clampi(island(), 0, Seeds.PETS.size() - 1)]:  # (bought with this island's seeds, not coins)
			if not Session.pets_of(slot).has(v):
				pets.append(["pet", v, Followers.NAMES[v], Session.seed_price(v)])
		_add_category("Pets", "pets", pets)

		_category = clampi(_category, 0, _category_ids.size() - 1)
		_clamp_selection()

	func _add_category(label: String, id: String, items: Array) -> void:
		_category_ids.append(id)
		_category_items[id] = {"label": label, "items": items}

	func _current_category() -> Dictionary:
		return _category_items[_category_ids[_category]]

	func _current_items() -> Array:
		return _current_category()["items"]

	func _clamp_selection() -> void:
		var count := _current_items().size()
		sel = clampi(sel, 0, count - 1) if count > 0 else 0

	func title() -> String:
		return "Shop"

	func _row(it: Array) -> String:
		match str(it[0]):
			"trail":
				var o := Session.owned_of(slot)
				if (o.trails as Array).has(it[1]):
					return "%s:  %s" % [it[2], "worn (take it off)" if Session.trail_of(slot) == it[1] else "owned (wear it)"]
			"costume":
				if Session.owns_costume(slot, str(it[1])):
					return "%s:  %s" % [it[2], "worn (take it off)" if Session.costume_of(slot) == it[1] else "owned (wear it)"]
			"power":
				return "%s:  %d coins  (you have %d)" % [it[2], it[3], Session.stored(slot).count(it[1])]
			"pet":
				return "%s:  %d %ss  (you have %d)" % [it[2], it[3], MapMenus.seed_name(island()), Session.island_seeds(island())] if int(it[3]) > 0 \
					else "%s:  yours (your team has paid)" % it[2]
		return "%s:  %d coins" % [it[2], it[3]]

	## The island this shop is on (its seeds buy its sprouts).
	func island() -> int:
		if map.has_method(&"island_index"):  # (a 2D hub's shop: its level's island)
			return map.island_index()
		return maxi(Session.island_of_map(str(map.map.path) if map.get("map") != null else "", str(map.map.name) if map.get("map") != null else ""), 0)

	## This category's rows. Only those by the picked one are ever on screen, so only those are worked out (a hundred hats
	## have a hundred prices); the panel asks for them several times over.
	func _rows() -> Array:
		var items := _current_items()
		var out: Array = []
		out.resize(items.size())
		for i in items.size():
			out[i] = _row(items[i]) if items.size() <= ROWS_SHOWN or absi(i - sel) <= ROWS_SHOWN or sel < ROWS_SHOWN and i <= ROWS_SHOWN \
				or sel >= items.size() - ROWS_SHOWN and i >= items.size() - ROWS_SHOWN else ""
		return out

	func lines() -> Array:
		var items := _current_items()
		var rows: Array = _rows()
		if rows.is_empty():
			rows.append("(Everything in this category is already yours.)")
		var out: Array = [
			"%s has %s.  %s" % [Session.tag_of(slot), Hud.coins_text(Session.coins_of(slot)), Hud.hint("Power-ups go to storage.")],
			"<  %s  >" % Hud.category(str(_current_category()["label"])),
			Hud.hint("Left / right: category     Up / down: browse     Jump: buy / equip"),
		]
		out.append_array(_window(rows)[0])
		if _category_ids[_category] == "power" and not items.is_empty():  # what the picked one does, and how to use it
			var it: Array = items[clampi(sel, 0, items.size() - 1)]
			out.append(Hud.tint(str(it[2]) + ":  ", Hud.CATEGORY_COLORS["Power-ups"]) + str(MapMenus.POWER_INFO.get(str(it[1]), "")))
			if str(it[0]) == "power":
				out.append(Hud.hint(MapMenus.POWER_HOWTO))
		return out

	func selected() -> int:
		var rows := _rows()
		return 3 + int(_window(rows)[1]) if not rows.is_empty() else -1

	## The coins, tab and controls lines stay on top, and what a power-up does stays under the list.
	func kept_rows() -> Vector2i:
		var shown: int = _window(_rows())[0].size()
		return Vector2i(3, maxi(lines().size() - 3 - maxi(shown, 1), 0))

	## The rows on screen, by line of lines(): each item's picture (not on the "more" rows).
	func icons() -> Dictionary:
		var items := _current_items()
		var shown: Array = _window(_rows())[0]
		var first := 0 if items.size() <= ROWS_SHOWN else clampi(sel - ROWS_SHOWN / 2, 0, items.size() - ROWS_SHOWN)
		var out := {}
		for k in shown.size():
			if str(shown[k]).ends_with("more ^") or str(shown[k]).ends_with("more v"):
				continue
			var icon := item_icon(items[first + k])
			if not icon.is_empty():
				out[3 + k] = icon
		return out

	var _warm := 0

	## The next thing on sale's picture read, one a tick while the shop's open: all of a tab's at once, as it's first turned
	## to, was a stutter. Presentation only.
	func warm() -> void:
		var at := _warm
		for k: String in _category_ids:
			var items: Array = _category_items[k].items
			if at < items.size():
				item_icon(items[at])
				_warm += 1
				return
			at -= items.size()

	## What the full inventory shows for a shop item: the power-up, the trail's bit, the hat,
	## you in the costume, the heart for a life.
	func item_icon(it: Array) -> Dictionary:
		var look := Session.color_index_of(slot)
		match str(it[0]):
			"power":
				return {texture = PowerLooks.icon(str(it[1]))}
			"trail":
				return MiniPause.trail_icon(str(it[1]), look)
			"hat":
				var h := Hats.index_of(str(it[1]))
				return {texture = Hats.texture(h)} if h >= 0 else {}
			"costume":
				return {texture = SpriteLibrary.crop("idle", 0, MiniPause.COSTUME_CROP), material = SpriteLibrary.material_for(look, str(it[1])),
					scale = MiniPause.COSTUME_SCALE}
			"life":
				return {texture = Hud.heart()}
			"pet":
				return {texture = Hud.pet_icon(int(it[1])), scale = 1.3}
		return {}

	func step(f: InputFrame) -> bool:
		var category_dir := _horizontal(f)
		if category_dir != 0:
			_category_selections[_category_ids[_category]] = sel
			_category = wrapi(_category + category_dir, 0, _category_ids.size())
			sel = int(_category_selections.get(_category_ids[_category], 0))
			_clamp_selection()
			MapMenus.sfx(&"ui_move")
			return false

		var d := _vertical(f)
		if d != 0:
			if not _current_items().is_empty():
				sel = wrapi(sel + d, 0, _current_items().size())
			MapMenus.sfx(&"ui_move")
			return false
		if _back(f):
			MapMenus.sfx(&"ui_back")
			return true
		if not _confirm(f):
			return false
		if _current_items().is_empty():
			return false

		var it: Array = _current_items()[sel]
		var o: Dictionary = Session.owned_of(slot).duplicate(true)
		if it[0] == "trail" and (o.trails as Array).has(it[1]):  # owned: wear it / take it off
			o.trail = "" if o.trail == it[1] else it[1]
			Session.set_owned(slot, o)
			map.on_cosmetics_changed(slot)
			MapMenus.sfx(&"ui_confirm")
			return false
		if it[0] == "costume" and Session.owns_costume(slot, str(it[1])):
			o.costume = "" if str(o.get("costume", "")) == it[1] else it[1]
			Session.set_owned(slot, o)
			map.on_cosmetics_changed(slot)
			MapMenus.sfx(&"ui_confirm")
			return false
		if it[0] == "power" and Session.stored(slot).size() >= Session.STORAGE_MAX:
			MapMenus._toast(map, "%s's storage is full!" % Session.tag_of(slot), slot, false)
			MapMenus.sfx(&"ui_back")
			return false
		if it[0] == "pet":  # a sprout: the island's seeds
			var w := island()
			if not Session.buy_seed_pet(int(it[1]), slot):
				MapMenus._toast(map, "Not enough %ss (%d needed, you have %d)" % [MapMenus.seed_name(w), it[3], Session.island_seeds(w)], slot, false)
				MapMenus.sfx(&"ui_back")
				return false
		elif not Session.spend(slot, int(it[3])):
			MapMenus._toast(map, "Not enough coins (%d needed)" % it[3], slot, false)
			MapMenus.sfx(&"ui_back")
			return false
		match str(it[0]):
			"power":
				Session.store_power(slot, str(it[1]))
			"life":
				Session.lives[slot] = Session.lives_of(slot) + 1
			"trail":
				(o.trails as Array).append(it[1])
				o.trail = it[1]
				Session.set_owned(slot, o)
				map.on_cosmetics_changed(slot)
			"hat":
				(o.hats as Array).append(it[1])
				Session.set_owned(slot, o)
				_build()
			"pet":
				_build()
			"costume":
				var owned_costumes: Array = o.get("costumes", [])
				owned_costumes.append(it[1])
				o.costumes = owned_costumes
				o.costume = it[1]
				Session.set_owned(slot, o)
				map.on_cosmetics_changed(slot)
		Session.save_economy()
		map.hud.refresh_roster_card(slot)
		MapMenus.sfx(&"coin")
		MapMenus._toast(map, ("%s joins everyone!" % it[2]) if it[0] == "pet" else "%s bought %s!" % [Session.tag_of(slot), it[2]], slot)
		return false


# ============================================================================
# The houses' games: for whoever went in (a list of several takes turns)
# ============================================================================

## The shared bones: whose turn it is, and the message after each go.
class House extends MapMenu:
	var turns: Array[int] = []
	var turn := 0
	var message := ""      # what the last go won ("" while choosing)
	var won: Array[String] = []  # ...and the prizes themselves, for the screen (HouseView)
	var t := 0             # ticks into this player's go

	func _init(p_map, slots: Array[int]) -> void:
		super(p_map, slots[0] if not slots.is_empty() else 0)
		turns = slots
		_reset()

	func who() -> int:
		return turns[turn] if turn < turns.size() else -1

	func make_view() -> Control:
		return HouseView.new(self)

	func step(f: InputFrame) -> bool:
		t += 1
		if message != "":
			return _next(f)
		_go(f)
		return false

	## One tick of this game while there's still something to choose.
	func _go(_f: InputFrame) -> void:
		pass

	## After a go: confirm moves on to the next player (or closes after the last).
	func _next(f: InputFrame) -> bool:
		if not _confirm(f) and not _back(f):
			return false
		turn += 1
		if turn >= turns.size():
			MapMenus.sfx(&"ui_back")
			return true
		slot = who()
		message = ""
		won.clear()
		sel = 0
		t = 0
		_reset()
		MapMenus.sfx(&"ui_move")
		return false

	func _reset() -> void:
		pass

	## Prize `kind` is theirs: its name, for the message.
	func _win(kind: String) -> String:
		won.append(kind)
		var got := MapMenus.give_prize(map, who(), kind)
		map.hud.refresh_roster_card(who())
		Session.save_economy()
		return got

	## The cursor round a grid of `n`, `cols` across (left / right run on along the rows).
	func _walk(f: InputFrame, n: int, cols: int) -> void:
		var d := _horizontal(f)
		var v := _vertical(f)
		if d != 0 or v != 0:
			sel = wrapi(sel + d + v * cols, 0, n)
			MapMenus.sfx(&"ui_move")

	## The words alone (HouseView draws the game; tests and anything without a screen read these).
	func lines() -> Array:
		var out: Array = ["%s's turn" % Session.tag_of(who())]
		if message != "":
			out.append(message)
			out.append("Jump: %s" % ("next player" if turn + 1 < turns.size() else "done"))
		return out

	## The owner changes with the turn: the map feeds this player's input.
	func owner_slot() -> int:
		return who()


## The item stand: nine mystery chests. You see what's in them, they shut and shuffle about, and you pick three.
class Chests extends House:
	const COLS := 3
	const PICKS := 3
	const SHOW := 100       # ticks they stand open first (Jump: shut them sooner)
	const SHUT := 24        # ...shutting
	const SWAP := 13        # each swap's ticks
	const SWAPS := 9
	var prizes: Array[String] = []        # by where each chest stands now
	var opened: Array[int] = []           # the ones picked, in order
	var swaps: Array[Vector2i] = []       # the two that change places, swap by swap
	var show_for := SHOW
	var swapped := 0

	func _reset() -> void:
		prizes.clear()
		opened.clear()
		swaps.clear()
		show_for = SHOW
		swapped = 0
		var pool := MapMenus.CHEST_PRIZES.duplicate()
		var inside: Array[String] = []
		for i in 4:
			inside.append(pool.pop_at(_roll(pool.size(), i * 31 + turn)))
		inside.append_array(["1up" if Session.lives_enabled() else "coins:15", "coins:5", "coins:10", "coins:10", "coins:25"] as Array[String])
		for i in 9:
			prizes.append(inside.pop_at(_roll(inside.size(), 200 + i * 17 + turn)))
		for i in SWAPS:
			var a := _roll(9, 400 + i * 23 + turn)
			swaps.append(Vector2i(a, (a + 1 + _roll(8, 600 + i * 29 + turn)) % 9))
		sel = 4

	func title() -> String:
		return "Mystery Chests"

	## Ticks into the shuffle (under 0: not yet).
	func shuffle_t() -> int:
		return t - show_for - SHUT

	func picking() -> bool:
		return swapped >= SWAPS

	func _go(f: InputFrame) -> void:
		if not picking():
			if t < show_for and t > 12 and _confirm(f):
				show_for = t
			if swapped < SWAPS and shuffle_t() >= (swapped + 1) * SWAP:
				var s := swaps[swapped]
				var was := prizes[s.x]
				prizes[s.x] = prizes[s.y]
				prizes[s.y] = was
				swapped += 1
				MapMenus.sfx(&"ui_move", null, 1.0 + swapped * 0.05)
			return
		_walk(f, 9, COLS)
		if _confirm(f) and not opened.has(sel):
			opened.append(sel)
			_win(prizes[sel])
			MapMenus.sfx(&"powerup" if not prizes[sel].begins_with("coins") else &"coin")
			if opened.size() == PICKS:
				message = "%s got %s!" % [Session.tag_of(who()), ", ".join(won.map(func(k: String) -> String: return MapMenus.prize_name(k)))]


## Lucky Slots: pull the lever, then Jump stops the reels one at a time. Three alike pays big (PAYS), two alike a
## little, none a few coins. Nothing's ever staked: a go is free.
class Slots extends House:
	## What a symbol pays: [three alike, two alike].
	const PAYS := {
		"seven": [["star", "1up", "coins:100"], ["lucky"]],
		"diamond": [["lucky", "coins:100"], ["coins:25"]],
		"star": [["star", "coins:25"], ["star"]],
		"heart": [["3up"], ["1up"]],
		"clover": [["lucky", "lucky", "coins:15"], ["lucky"]],
		"bell": [["coins:60"], ["coins:15"]],
		"lemon": [["coins:40"], ["coins:10"]],
		"cherry": [["coins:30"], ["coins:8"]],
	}
	## Each reel's own strip, going round.
	const STRIPS := [
		["seven", "cherry", "bell", "star", "lemon", "clover", "diamond", "heart"],
		["cherry", "diamond", "clover", "seven", "bell", "heart", "lemon", "star"],
		["bell", "star", "seven", "lemon", "heart", "cherry", "clover", "diamond"],
	]
	const PACE := [6, 5, 4]        # ticks a symbol takes to go by, on each reel
	const PULL := 14               # the lever coming down, before the reels run
	var stopped: Array[int] = []   # which symbol of its strip each stopped reel shows
	var pulled := -1               # when the lever was pulled (-1: not yet)
	var same := 0                  # how many came up alike, once they've all stopped
	var line := ""                 # ...and which
	var starts: Array[int] = [0, 0, 0]

	func _reset() -> void:
		stopped.clear()
		pulled = -1
		same = 0
		line = ""
		for r in 3:
			starts[r] = _roll(8, 70 + r * 11 + turn)

	func title() -> String:
		return "Lucky Slots"

	func spinning() -> bool:
		return pulled >= 0 and t - pulled >= PULL and stopped.size() < 3

	## Where reel `r` stands: a whole symbol, and how far on to the next (0..1).
	func reel_at(r: int) -> float:
		if r < stopped.size():
			return stopped[r]
		var ran := maxi(t - pulled - PULL, 0) if pulled >= 0 else 0
		return fposmod(float(ran) / PACE[r] + starts[r], 8.0)

	func _go(f: InputFrame) -> void:
		if not _confirm(f):
			return
		if pulled < 0:
			pulled = t
			MapMenus.sfx(&"switch")
		elif spinning() and stopped.size() < 3:
			stopped.append(int(reel_at(stopped.size())))
			MapMenus.sfx(&"switch", null, 1.0 + stopped.size() * 0.1)
			if stopped.size() == 3:
				_pay()

	func shown(r: int) -> String:
		return STRIPS[r][posmod(stopped[r], 8)] if r < stopped.size() else ""

	func _pay() -> void:
		var a := [shown(0), shown(1), shown(2)]
		line = a[0]
		same = 1
		if a[0] == a[1] and a[1] == a[2]:
			same = 3
		elif a[0] == a[1] or a[0] == a[2]:
			same = 2
		elif a[1] == a[2]:
			same = 2
			line = a[1]
		var pays: Array = ["coins:3"] if same == 1 else PAYS[line][0 if same == 3 else 1]
		var names: Array[String] = []
		for i in pays.size():
			var k := str(pays[i])
			if k == "lucky":  # (a power-up out of the hat)
				k = MapMenus.CHEST_PRIZES[_roll(MapMenus.CHEST_PRIZES.size(), 900 + i * 37)]
			elif k.ends_with("up") and not Session.lives_enabled():
				k = "coins:%d" % (15 * int(k))
			_win(k)
			names.append(MapMenus.prize_name(k))
		message = "%s %s got %s" % [{3: "JACKPOT!", 2: "Two alike!", 1: "No match this time."}[same], Session.tag_of(who()), ", ".join(names)]
		MapMenus.sfx({3: &"one_up", 2: &"powerup", 1: &"coin"}[same])


## The 1-UP house: twelve cards face down. Turn them over till three match, and that's what you've won.
class Lives extends House:
	const CARDS: Array[String] = ["1up", "1up", "1up", "1up", "1up", "2up", "2up", "2up", "2up", "3up", "3up", "3up"]
	const COLS := 6
	const NEED := 3
	var deck: Array[String] = []
	var opened: Array[int] = []

	func _reset() -> void:
		deck.clear()
		opened.clear()
		var pool := CARDS.duplicate()
		for i in CARDS.size():
			deck.append(pool.pop_at(_roll(pool.size(), i * 13 + turn)))

	func title() -> String:
		return "1-UP House"

	## How many of `kind` are face up.
	func found(kind: String) -> int:
		return opened.reduce(func(n: int, i: int) -> int: return n + int(deck[i] == kind), 0)

	func _go(f: InputFrame) -> void:
		_walk(f, deck.size(), COLS)
		if _confirm(f) and not opened.has(sel):
			opened.append(sel)
			var card := deck[sel]
			if found(card) < NEED:
				MapMenus.sfx(&"switch", null, 1.0 + 0.12 * found(card))
				return
			var prize := card if Session.lives_enabled() else "coins:%d" % (15 * int(card))  # (lives are off: coins instead)
			message = "Three alike! %s got %s!" % [Session.tag_of(who()), _win(prize)]
			MapMenus.sfx(&"one_up")
