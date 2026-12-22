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
	"samurai": 250, "cake": 200}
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
	"fireworks": ["Firework Trail", 300], "bones": ["Bone Trail", 160], "nebula": ["Nebula Trail", 320]}
## Toad house prizes.
const CHEST_PRIZES: Array[String] = ["speed", "jump", "triple_jump", "wings", "parrot", "moon_boots", "jetpack",
	"magnet", "twin", "star"]
const SLOT_FACES: Array[String] = ["speed", "jump", "star", "wings", "coin", "1up"]


static func power_name(kind: String) -> String:
	return str(World.POWER_NAMES.get(kind, kind.capitalize()))


static func _toast(map, text: String, slot: int, good := true) -> void:
	map.hud.flash(text, 1.6, null, Session.look_color(Session.color_index_of(slot)) if good else Hud.BAD)


## A prize from a Toad house into `slot`'s storage (or straight away: coins, lives).
static func give_prize(map, slot: int, kind: String) -> String:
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
	enum Tab { POWERS, LOOKS, HATS, COSTUMES, TRAILS, PETS, FAVS, COLLECT }
	const TAB_NAMES: Array[String] = ["Power-ups", "Looks", "Hats", "Costumes", "Trails", "Pets", "Favourites", "Collectables"]
	const GRID_COLS := 10  # looks, hats, trails and pets
	enum Stage { PICK, GIVE }
	var tab := Tab.POWERS
	var stage := Stage.PICK
	var target := 0  # index into recipients(): 0 is always you
	var _sels := {}  # tab -> where its cursor was, while you look at another
	var _own := {}   # their own look when the menu opened (it stays on offer)
	var _saved: Array[Dictionary] = []  # offline: the looks saved on this machine
	var drop_ask := 0  # Power-ups tab: Spin once asks "drop out?", again within a few seconds leaves (map ticks)

	func _init(p_map, p_slot: int) -> void:
		super(p_map, p_slot)
		var mine := int(_entry().get("color", 0))
		if mine >= Session.COLORS.size():
			_own = Session.look(mine).duplicate()
		if not Net.is_online():
			_saved = LookEditor.saved()

	func title() -> String:
		return "%s's inventory" % Session.tag_of(slot)

	## Drop in / out, as in couch play (online too: the host says when), and never the last player.
	func can_drop_out() -> bool:
		return map.players.size() > 1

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
		return hat < 0 or Session.hats_for(slot).has(hat)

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
		return c == "" or Session.owns_costume(slot, c)

	func costume_name(c: String) -> String:
		return "No costume" if c == "" else Costumes.name_of(c)

	func how_to_get_costume(c: String) -> String:
		return "Get it from the shop (%d coins), or a crystal chest" % Costumes.price_of(c)

	## "" (no trail), then every trail.
	func trails() -> Array[String]:
		var out: Array[String] = [""]
		for t: String in MapMenus.TRAILS:
			out.append(t)
		return out

	func owns_trail(t: String) -> bool:
		return t == "" or (Session.owned_of(slot).trails as Array).has(t)

	func trail_name(t: String) -> String:
		return "No trail" if t == "" else str(MapMenus.TRAILS[t][0])

	## How to get a trail you don't have yet.
	func how_to_get_trail(t: String) -> String:
		return "Get it from the shop (%d coins), or a crystal chest" % int(MapMenus.TRAILS[t][1])

	## Every sprout kind (Followers.NAMES), found or not.
	func pets() -> Array[int]:
		var out: Array[int] = []
		for v in Followers.VARIANTS:
			out.append(v)
		return out

	func owns_pet(v: int) -> bool:
		return Session.pets_of(slot).has(v)

	func pet_name(v: int) -> String:
		return Followers.NAMES[v]  # (a pet you haven't met shows its name too: it just can't come along)

	## The sprouts following you now (in order).
	func following() -> Array:
		return Session.parade.get(slot, [])

	## The Favourites tab: everything starred (Favourites keys), grouped by kind.
	func favs() -> Array[String]:
		return Favourites.list(slot)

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
		var on := Favourites.toggle(slot, key)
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
			Tab.COLLECT:
				return Collectables.list(slot).size()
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
			Tab.FAVS:
				var f := favs()
				if f.is_empty():
					out.append("(No favourites yet)")
				for i in f.size():
					var row := "%s: %s" % [Favourites.KIND_NAMES[Favourites.kind_of(f[i])], Favourites.name_of(f[i])]
					out.append(("> %s <" if i == sel else "%s") % row)
			Tab.COLLECT:
				var l := Collectables.list(slot)
				var pr := Collectables.progress(slot)
				out.append("Found %d / %d" % [pr.x, pr.y])
				if sel >= 0 and sel < l.size():
					out.append("%s%s: %s" % [l[sel].name, "" if l[sel].found else " (not found yet)", l[sel].desc])
		if tab != Tab.POWERS and Favourites.has(slot, fav_key(tab, sel)):
			out.append("(a favourite)")
		return out

	func step(f: InputFrame) -> bool:
		if tab == Tab.POWERS and stage == Stage.GIVE:
			return _step_give(f)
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
		if tab != Tab.POWERS and f.just(InputFrame.RUN) and not _back(f):  # star / unstar it (a pad's B is Run and Back both: Back)
			toggle_fav()
			return false
		if f.just(InputFrame.PREV) or f.just(InputFrame.NEXT):
			_sels[tab] = sel
			tab = wrapi(tab + (1 if f.just(InputFrame.NEXT) else -1), 0, Tab.size()) as Tab
			sel = int(_sels.get(tab, _start(tab)))
			_axis = 0
			_side = 0
			MapMenus.sfx(&"ui_move")
			return false
		if _back(f):
			MapMenus.sfx(&"ui_back")
			return true
		var n := count()
		var dx := _horizontal(f)
		var dy := _vertical(f)
		if n > 0 and (dx != 0 or dy != 0):
			if tab == Tab.POWERS:
				sel = wrapi(sel + dx + dy, 0, n)
			else:
				sel = wrapi(sel + dx, 0, n) if dx != 0 else clampi(sel + dy * GRID_COLS, 0, n - 1)
			MapMenus.sfx(&"ui_move")
		elif _confirm(f) and n > 0:
			_use()
		return false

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
			Tab.COLLECT:
				MapMenus.sfx(&"ui_move")  # (only to look at)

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

	## A pet: bring it along, or send it home.
	func _toggle_pet(v: int) -> void:
		if not owns_pet(v):
			MapMenus._toast(map, ("Only sold in the shop (%d seeds of its island)" % Session.SHOP_PET_SEEDS) if Followers.shop_only(v)
				else ("A golden sprout: it's hidden somewhere in its world" if Followers.golden(v) else "Free this one from a cage to meet it"), slot, false)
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
			trails.append(["trail", t, MapMenus.TRAILS[t][0], MapMenus.TRAILS[t][1]])
		trails.sort_custom(func(a, b): return a[3] < b[3])
		_add_category("Trails", "trails", trails)

		var wearable := Session.hats_for(slot)
		var hats: Array = []
		for i in Hats.count():
			if not wearable.has(i) and not Hats.found_only(i):  # (the crowns are found, not sold)
				var id := Hats.id_of(i)
				hats.append(["hat", id, Hats.name_of(i), int(MapMenus.RARE_HATS.get(id, MapMenus.HAT_PRICE))])
		hats.sort_custom(func(a, b): return a[3] < b[3])
		_add_category("Hats", "hats", hats)

		var costumes: Array = []
		for c in Costumes.ids():
			costumes.append(["costume", c, Costumes.name_of(c), Costumes.price_of(c)])
		costumes.sort_custom(func(a, b): return a[3] < b[3])
		_add_category("Costumes", "costumes", costumes)

		var pets: Array = []  # the shop's own pets (only sold here), the ones not met yet
		for v in Followers.shop_pets():  # (bought with this island's seeds, not coins)
			if not Session.pets_of(slot).has(v):
				pets.append(["pet", v, Followers.NAMES[v], Session.SHOP_PET_SEEDS])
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
				return "%s:  %d %ss  (this island has %d)" % [it[2], it[3], MapMenus.seed_name(island()), Session.island_seeds(island())]
		return "%s:  %d coins" % [it[2], it[3]]

	## The island this shop is on (its seeds buy its sprouts).
	func island() -> int:
		if map.has_method(&"island_index"):  # (a 2D hub's shop: its level's island)
			return map.island_index()
		return maxi(Session.island_of_map(str(map.map.path) if map.get("map") != null else "", str(map.map.name) if map.get("map") != null else ""), 0)

	func lines() -> Array:
		var items := _current_items()
		var rows: Array = items.map(func(it: Array) -> String: return _row(it))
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
		var rows: Array = _current_items().map(func(it: Array) -> String: return _row(it))
		return 3 + int(_window(rows)[1]) if not rows.is_empty() else -1

	## The coins, tab and controls lines stay on top, and what a power-up does stays under the list.
	func kept_rows() -> Vector2i:
		var shown: int = _window(_current_items().map(func(it: Array) -> String: return _row(it)))[0].size()
		return Vector2i(3, maxi(lines().size() - 3 - maxi(shown, 1), 0))

	## The rows on screen, by line of lines(): each item's picture (not on the "more" rows).
	func icons() -> Dictionary:
		var items := _current_items()
		var shown: Array = _window(items.map(func(it: Array) -> String: return _row(it)))[0]
		var first := 0 if items.size() <= ROWS_SHOWN else clampi(sel - ROWS_SHOWN / 2, 0, items.size() - ROWS_SHOWN)
		var out := {}
		for k in shown.size():
			if str(shown[k]).ends_with("more ^") or str(shown[k]).ends_with("more v"):
				continue
			var icon := item_icon(items[first + k])
			if not icon.is_empty():
				out[3 + k] = icon
		return out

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
			if not Session.spend_seeds(w, int(it[3])):
				MapMenus._toast(map, "Not enough %ss (%d needed, %d here)" % [MapMenus.seed_name(w), it[3], Session.island_seeds(w)], slot, false)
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
				Session.add_pet(slot, int(it[1]))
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
		MapMenus._toast(map, "%s bought %s!" % [Session.tag_of(slot), it[2]], slot)
		return false


# ============================================================================
# Toad houses: everyone in the group gets a turn, P1 first
# ============================================================================

## The shared bones: whose turn it is, and the message after each go.
class House extends MapMenu:
	var turns: Array[int] = []
	var turn := 0
	var message := ""      # what the last go won ("" while choosing)

	func _init(p_map, slots: Array[int]) -> void:
		super(p_map, slots[0] if not slots.is_empty() else 0)
		turns = slots

	func who() -> int:
		return turns[turn] if turn < turns.size() else -1

	## After a go: confirm moves on to the next player (or closes after the last).
	func _next(f: InputFrame) -> bool:
		if not _confirm(f) and not _back(f):
			return false
		turn += 1
		message = ""
		sel = 0
		_reset()
		if turn >= turns.size():
			MapMenus.sfx(&"ui_back")
			return true
		slot = who()
		MapMenus.sfx(&"ui_move")
		return false

	func _reset() -> void:
		pass

	## The owner changes with the turn: the map feeds this player's input.
	func owner_slot() -> int:
		return who()


## Pick-a-chest: three chests, one prize each; you get what's in yours.
class Chests extends House:
	var prizes: Array[String] = []

	func _init(p_map, slots: Array[int]) -> void:
		super(p_map, slots)
		_reset()

	func _reset() -> void:
		prizes.clear()
		var pool := MapMenus.CHEST_PRIZES.duplicate()
		for i in 3:
			prizes.append(pool.pop_at(_roll(pool.size(), i * 31 + turn)))

	func title() -> String:
		return "Item House"

	func lines() -> Array:
		var chests := ""
		for i in 3:
			var shown := "[ %d ]" % (i + 1)
			if message != "":
				shown = "[%s]" % MapMenus.power_name(prizes[i])
			chests += ("  >%s<  " if i == sel and message == "" else "   %s   ") % shown
		var out: Array = ["%s, pick a chest!  (left / right, then Jump)" % Session.tag_of(who()), chests]
		if message != "":
			out.append(message)
			out.append("Jump: %s" % ("next player" if turn + 1 < turns.size() else "done"))
		return out

	func step(f: InputFrame) -> bool:
		if message != "":
			return _next(f)
		var d := _horizontal(f)
		if d != 0:
			sel = wrapi(sel + d, 0, 3)
			MapMenus.sfx(&"ui_move")
		elif _confirm(f):
			message = "%s got %s!" % [Session.tag_of(who()), MapMenus.give_prize(map, who(), prizes[sel])]
			MapMenus.sfx(&"powerup")
			map.hud.refresh_roster_card(who())
			Session.save_economy()
		return false


## Lucky slots: three reels spin; Jump stops them one at a time. Three alike is
## the jackpot, two alike a prize, none a few coins.
class Slots extends House:
	var stopped: Array[int] = []   # the face each stopped reel shows
	var t := 0

	func _init(p_map, slots: Array[int]) -> void:
		super(p_map, slots)

	func _reset() -> void:
		stopped.clear()

	func title() -> String:
		return "Lucky Slots"

	func _face(reel: int) -> int:
		if reel < stopped.size():
			return stopped[reel]
		return (t / (4 + reel) + reel * 2) % MapMenus.SLOT_FACES.size()

	func _face_name(i: int) -> String:
		var k := MapMenus.SLOT_FACES[i]
		return "Coin" if k == "coin" else ("1-UP" if k == "1up" else MapMenus.power_name(k))

	func lines() -> Array:
		var reels := "   ".join(range(3).map(func(r: int) -> String: return "[%s]" % _face_name(_face(r))))
		var out: Array = ["%s's turn: Jump stops the reels!" % Session.tag_of(who()), reels]
		if message != "":
			out.append(message)
			out.append("Jump: %s" % ("next player" if turn + 1 < turns.size() else "done"))
		return out

	func step(f: InputFrame) -> bool:
		t += 1
		if message != "":
			return _next(f)
		if _confirm(f) and stopped.size() < 3:
			stopped.append(_face(stopped.size()))
			MapMenus.sfx(&"switch")
			if stopped.size() == 3:
				_pay()
		return false

	func _pay() -> void:
		var a := stopped[0]
		var same := 1
		if stopped[1] == a and stopped[2] == a:
			same = 3
		elif stopped[0] == stopped[1] or stopped[1] == stopped[2] or stopped[0] == stopped[2]:
			same = 2
			a = stopped[1] if stopped[1] == stopped[0] or stopped[1] == stopped[2] else stopped[0]
		var k := MapMenus.SLOT_FACES[a]
		var won: Array[String] = []
		match same:
			3:
				for i in 3:
					won.append(MapMenus.give_prize(map, who(), k))
				Session.add_coins(who(), 20)
				won.append("20 coins")
				MapMenus.sfx(&"one_up")
				message = "JACKPOT! %s got %s" % [Session.tag_of(who()), ", ".join(won)]
			2:
				message = "Two alike! %s got %s" % [Session.tag_of(who()), MapMenus.give_prize(map, who(), k)]
				MapMenus.sfx(&"powerup")
			_:
				Session.add_coins(who(), 3)
				message = "No match... %s got 3 coins" % Session.tag_of(who())
				MapMenus.sfx(&"coin")
		map.hud.refresh_roster_card(who())
		Session.save_economy()


## The 1-UP house: six face-down cards; flip one.
class Lives extends House:
	const CARDS: Array[String] = ["1up", "1up", "1up", "2up", "3up", "coin"]
	var deck: Array[String] = []

	func _init(p_map, slots: Array[int]) -> void:
		super(p_map, slots)
		_reset()

	func _reset() -> void:
		deck.clear()
		var pool := CARDS.duplicate()
		for i in 6:
			deck.append(pool.pop_at(_roll(pool.size(), i * 13 + turn)))

	func title() -> String:
		return "1-UP House"

	func lines() -> Array:
		var row := ""
		for i in 6:
			var shown := "?"
			if message != "":
				shown = {"1up": "1-UP", "2up": "2-UP", "3up": "3-UP", "coin": "10c"}[deck[i]]
			row += ("  >%s<  " if i == sel and message == "" else "   %s   ") % shown
		var out: Array = ["%s, flip a card!  (left / right, then Jump)" % Session.tag_of(who()), row]
		if message != "":
			out.append(message)
			out.append("Jump: %s" % ("next player" if turn + 1 < turns.size() else "done"))
		return out

	func step(f: InputFrame) -> bool:
		if message != "":
			return _next(f)
		var d := _horizontal(f)
		if d != 0:
			sel = wrapi(sel + d, 0, 6)
			MapMenus.sfx(&"ui_move")
		elif _confirm(f):
			var card := deck[sel]
			if card != "coin" and not Session.lives_enabled():
				card = "coin"  # (lives are off: coins instead)
			message = "%s got %s!" % [Session.tag_of(who()), MapMenus.give_prize(map, who(), card)]
			MapMenus.sfx(&"one_up" if card != "coin" else &"coin")
			map.hud.refresh_roster_card(who())
			Session.save_economy()
		return false
