class_name Collectables extends RefCounted

## Everything there is to earn and find in the game, for the Achievements menu (Awards): the achievements, then the crowns,
## seeds, green coins and green crowns of each world, the verse scrolls, the fruit of the Spirit and the Armor of God. Each:
##   {group, name, desc, have, need, found, icon}  (have / need: how many of it, 1 for a one-off; found: any yet)
## An achievement also has a gift (what it unlocks), and is found only once it's earned; a trail's picture has a material.
## Read from the save (Session): nothing here changes the game.

const GROUPS: Array[String] = ["Crowns", "Seeds", "Green coins", "Green crowns", "Verse scrolls", "Fruit of the Spirit",
	"The Armor of God", "Achievements", "Today's challenges", "Team goals", "Thank-you stickers", "Remix badges"]
const TODAY := 8
const TEAM := 9
const THANKS := 10
const REMIX := 11
const PX := 64
const SEEDS_PER_PLACE := 5          # in each level, and out on each island...
const ISLE_SEEDS := {"Wild West": 2}  # ...but these (map_test checks it against the maps)
const KEEP := 20                    # list() is worked out again this often (ticks): the menu asks all the time

static var _icons := {}   # icon key -> Texture2D
static var _cache: Array[Dictionary] = []
static var _cache_key := []


## Every collectable, in GROUPS order, for `slot` (the world crowns are per player; the rest are the game's).
static func list(slot: int) -> Array[Dictionary]:
	var key := [slot, Engine.get_physics_frames() / KEEP]
	if key != _cache_key:
		_cache = _list(slot)
		_cache_key = key
	return _cache


## "Wild West's", "Sunny Meadows'".
static func _of(name: String) -> String:
	return name + ("'" if name.ends_with("s") else "'s")


static func _one(group: int, name: String, desc: String, have: int, need: int, icon: Texture2D) -> Dictionary:
	return {group = GROUPS[group], name = name, desc = desc, have = mini(have, need), need = need, found = have > 0, icon = icon}


static func _list(slot: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = _goals()
	out.append_array(_awards())
	var st: Dictionary = Session.progress()
	var paths: Array = MapScreen.LAYOUT.keys().slice(0, Session.WORLDS.size())  # (the islands, in Session.WORLDS' order)
	# The levels' and islands' gold, silver and bronze crowns, then each world's own.
	var tiers := [0, 0, 0]
	var isle_seeds := {}
	for k: Variant in st:
		if not st[k] is Dictionary:
			continue
		var e: Dictionary = st[k]
		var isle := str(k).begins_with(Session.ISLE)
		if isle or Session.LEVELS.has(str(k)):
			for t in 3:
				tiers[t] += int(int(e.get("medals", 0)) & (1 << t) != 0)
		if isle and e.has("island"):
			isle_seeds[int(e.island)] = int(isle_seeds.get(int(e.island), 0)) + mini(int(e.get("seeds", 0)), 1)
	for t in 3:
		var tier: String = Session.CROWN_TIERS[t]
		out.append(_one(0, "%s crowns" % tier.capitalize(), "One %s crown is hidden in every level and on every island. The first one you find is yours to wear." % tier,
			tiers[t], Session.LEVELS.size() + paths.size(), Hats.texture(Hats.index_of("crown_" + tier))))
	var wearable := Session.hats_for(slot)
	for id: String in Hats.WORLD_CROWNS:
		var h := Hats.index_of(id)
		out.append(_one(0, Hats.name_of(h), Hats.where_found(h) + " Once found, it's yours to wear.", int(wearable.has(h)), 1, Hats.texture(h)))
	var seeds: Array[Dictionary] = []
	var coins: Array[Dictionary] = []
	var crowns: Array[Dictionary] = []
	for w in Session.WORLDS.size():
		var where := str(Session.WORLDS[w].name)
		var levels: Array = Session.WORLDS[w].levels
		var isle_place := CoinKinds.place_of_map(str(paths[w]))
		var got := int(isle_seeds.get(w, 0))
		var green := Session.green_count(isle_place)
		var done := int(Session.has_green_crown(isle_place))
		for l: String in levels:
			var bits := int((st.get(l, {}) as Dictionary).get("seeds", 0))
			for i in SEEDS_PER_PLACE:
				got += int(bits & (1 << i) != 0)
			green += Session.green_count(l)
			done += int(Session.has_green_crown(l))
		seeds.append(_one(1, str(Session.SEED_NAMES[w]), "%s seeds, in its levels and out on its island. Its shop takes them for pets, and every %d seeds you find hatch a rare sprout."
			% [_of(where), Session.SEEDS_PER_HATCH], got, SEEDS_PER_PLACE * levels.size() + int(ISLE_SEEDS.get(where, SEEDS_PER_PLACE)),
			Art.icon("seed_" + str(Session.SEED_KINDS[w]))))
		coins.append(_one(2, "Green coins: " + where, "%d are hidden in each of %s levels, and %d more on its island." % [CoinKinds.GREEN_PER_PLACE, _of(where),
			CoinKinds.GREEN_PER_PLACE], green, CoinKinds.GREEN_PER_PLACE * (levels.size() + 1), Art.icon(CoinKinds.GREEN)))
		crowns.append(_one(3, "Green crowns: " + where, "Find all %d green coins in one of %s levels, or on its island, and its green crown appears where the last one was."
			% [CoinKinds.GREEN_PER_PLACE, _of(where)], done, levels.size() + 1, _icon("green_crown")))
	out.append_array(seeds)
	for w in coins.size():  # (each world's green coins, then the crowns they bring out)
		out.append_array([coins[w], crowns[w]])
	for i in paths.size():
		for k in Session.ISLE_SCROLLS:
			var v: Array = MapFaith.scroll_verse(MapFaith.isle_scroll(i, k))
			out.append(_one(4, "Scroll: " + str(v[1]), "\"%s\"\nHidden on %s island." % [v[0], _of(Session.WORLDS[i].name)],
				int(Session.faith_scroll(str(paths[i]), k)), 1, Art.icon("scroll")))
	for i in Session.LEVELS.size():
		for k in Session.LEVEL_SCROLLS:
			var v: Array = MapFaith.level_verse(Session.LEVELS[i], k + 1)
			out.append(_one(4, "Scroll: " + str(v[1]), "\"%s\"\nHidden in level %s." % [v[0], Session.level_label(i)],
				int(Session.faith_scroll(Session.LEVELS[i], k)), 1, Art.icon("scroll")))
	for f in MapFaith.FRUITS.size():  # (one an island, and the last on the first one too: MapFaith)
		out.append(_one(5, "Fruit: " + str(MapFaith.FRUITS[f][0]), "One of the fruit the Holy Spirit grows in us (Galatians 5:22-23). Hidden on %s island."
			% _of(Session.WORLDS[f % paths.size()].name), int(Session.faith_bit("fruit", f)), 1, _icon("fruit%d" % f)))
	for a in MapFaith.ARMOR.size():
		out.append(_one(6, str(MapFaith.ARMOR[a][0]), "A piece of the Armor of God (Ephesians 6:11): %s. Hidden on %s island."
			% [MapFaith.ARMOR[a][1], _of(Session.WORLDS[a + 1].name)], int(Session.faith_armor(a)), 1, _icon("armor%d" % a)))
	for t: Array in Goals.THANKS:
		var e := _one(THANKS, Stickers.name_of(str(t[0])), str(t[3]) + " A sticker for the lobby's wall.",
			int(Achievements.stats.get(str(t[1]), 0)), int(t[2]), _icon("thanks"))
		e.found = int(e.have) >= int(e.need)
		out.append(e)
	var levels := Session.LEVELS.size()
	for k: String in Remix.ids():
		out.append(_one(REMIX, Remix.name_of(k), "%s Finish a level this way in Remix mode (the lobby's Game mode) for its badge, one for each level."
			% Remix.words_of(k), Session.remix_count(k), levels, _icon("remix_" + k)))
	return out


## Today's three and the team's three, always the first six in the list: {..., pay, tint}.
static func _goals() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var three := Goals.today()
	for i in 3:
		var e := _one(TODAY, str(three[i][2]), "", int(Goals.daily[i]), int(three[i][1]), Art.icon(str(three[i][3])))
		e.pay = Goals.DAILY_PAY[i]
		e.found = true
		out.append(e)
	for g: Array in Goals.team:
		var goal := Goals.team_goal(int(g[0]))
		var e := _one(TEAM, str(goal[2]), "", int(g[1]), int(goal[1]), Art.icon(str(goal[3])))
		e.pay = Goals.TEAM_PAY
		e.found = true
		out.append(e)
	return out


static var _gifts := []  # an achievement's gift, by its place in the list: [name, picture] (they never change)

static func _awards() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in Achievements.LIST.size():
		var a: Array = Achievements.LIST[i]
		if _gifts.size() <= i:
			var r := Achievements.reward(a)
			_gifts.append(["%s (%s)" % [Achievements.reward_name(a), r[0]], Achievements.reward_icon(a)])
		var done := Achievements.is_done(a[0])
		var p := Achievements.progress(a[0])
		var e := _one(7, str(a[1]), str(a[2]), int(p.y) if done else mini(int(p.x), int(p.y) - 1), int(p.y), _gifts[i][1].get("texture"))
		e.found = done
		e.gift = _gifts[i][0]
		e.material = _gifts[i][1].get("material")
		e.tint = _gifts[i][1].get("modulate", Color.WHITE)
		out.append(e)
	return out


## How much of everything is done, or of just these `kinds` (GROUPS): [have, all]. An achievement counts as one, and so does
## a goal (the day's and the team's come and go, so they're no part of everything).
static func progress(slot: int, kinds: Array = []) -> Vector2i:
	var n := Vector2i.ZERO
	for e in list(slot):
		if e.has("pay"):
			n += Vector2i(int(e.have >= e.need), 1) if kinds.has(e.group) else Vector2i.ZERO
		elif kinds.is_empty() or kinds.has(e.group):
			n += Vector2i(int(e.found), 1) if e.has("gift") or e.group == GROUPS[THANKS] else Vector2i(int(e.have), int(e.need))
	return n


# --- Icons: drawn smooth (anti-aliased) once ------------------------------------------------------------

static func _icon(key: String) -> Texture2D:
	if _icons.has(key):
		return _icons[key]
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if key.begins_with("fruit"):
		_fruit(img, int(key.trim_prefix("fruit")))
	elif key.begins_with("armor"):
		_armor(img, int(key.trim_prefix("armor")))
	elif key == "thanks":
		_heart(img, Color(1.0, 0.42, 0.55))
	elif key.begins_with("remix_"):
		_remix(img, key.trim_prefix("remix_"))
	else:
		_crown(img, Color(0.3, 0.85, 0.35))
	var t := ImageTexture.create_from_image(img)
	_icons[key] = t
	return t


## Paints `col` wherever `sdf` (signed distance in px, inside < 0) is, with a soft dark outline.
static func _paint(img: Image, sdf: Callable, col: Color, edge := true) -> void:
	for y in PX:
		for x in PX:
			var d: float = sdf.call(Vector2(x + 0.5, y + 0.5))
			var a := clampf(0.5 - d, 0.0, 1.0) * col.a
			if a <= 0.0:
				continue
			var c := Color(col, 1.0)
			if edge:  # (a dark rim 2 px in from the edge)
				c = c.lerp(Color(0.12, 0.08, 0.1), clampf(d + 2.5, 0.0, 1.0) * 0.9)
			var under := img.get_pixel(x, y)
			var out_a := a + under.a * (1.0 - a)
			var rgb := (Color(c.r, c.g, c.b) * a + Color(under.r, under.g, under.b) * under.a * (1.0 - a)) / maxf(out_a, 0.001)
			img.set_pixel(x, y, Color(rgb.r, rgb.g, rgb.b, out_a))


static func _box(p: Vector2, c: Vector2, half: Vector2, r := 0.0) -> float:
	var q := (p - c).abs() - half + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r


static func _circle(p: Vector2, c: Vector2, r: float) -> float:
	return p.distance_to(c) - r


static func _heart(img: Image, col: Color, c := Vector2(32, 34), k := 1.0) -> void:
	var shape := func(p: Vector2) -> float:
		var q := (p - c) / k
		q.x = absf(q.x)
		var lobe := _circle(q, Vector2(11, -9), 12.5)
		var w := 22.5 - maxf(q.y + 5.0, 0.0) * 0.86
		var low := maxf(q.x - w, maxf(-q.y - 6.0, q.y - 21.0)) * 0.8
		return minf(lobe, low) * k
	_paint(img, shape, col)
	_paint(img, func(p): return _circle(p, c + Vector2(-12, -12) * k, 4.0 * k), Color(1, 1, 1, 0.75), false)


## A round badge in the twist's colour with its sign on it.
static func _remix(img: Image, twist: String) -> void:
	_paint(img, func(p): return _circle(p, Vector2(32, 32), 29.0), Color(1.0, 0.82, 0.3))
	_paint(img, func(p): return _circle(p, Vector2(32, 32), 23.0), Remix.colour_of(twist))
	var ink := Color(1, 1, 1)
	match twist:
		"moon":
			_paint(img, func(p): return maxf(_circle(p, Vector2(32, 32), 14.0), -_circle(p, Vector2(39, 27), 12.0)), ink, false)
		"giant":
			_paint(img, func(p): return minf(_circle(p, Vector2(32, 21), 7.0), _box(p, Vector2(32, 38), Vector2(8, 10), 4.0)), ink, false)
			_paint(img, func(p): return minf(_circle(p, Vector2(48, 38), 2.6), _box(p, Vector2(48, 45), Vector2(2.6, 4), 1.5)), ink, false)
		"stack":
			for y in [20.0, 32.0, 44.0]:
				_paint(img, func(p): return _box(p, Vector2(32, y), Vector2(9, 4.6), 3.0), ink, false)
		"speedy":
			for x in [22.0, 32.0, 42.0]:
				_paint(img, func(p): return maxf(absf(p.x - x + absf(p.y - 32.0) * 0.7) - 3.0, absf(p.y - 32.0) - 11.0), ink, false)
		"hunted":
			for x in [23.0, 41.0]:
				_paint(img, func(p): return _circle(p, Vector2(x, 32), 7.0), ink, false)
				_paint(img, func(p): return _circle(p, Vector2(x + 2.0, 33), 3.0), Color(0.15, 0.05, 0.1), false)
		_:  # icy: a snowflake
			for a in 3:
				var d := Vector2.from_angle(a * PI / 3.0 + PI / 6.0)
				_paint(img, func(p): return maxf(absf((p - Vector2(32, 32)).cross(d)) - 2.0, absf((p - Vector2(32, 32)).dot(d)) - 15.0), ink, false)


static func _scroll(img: Image) -> void:
	_paint(img, func(p): return _box(p, Vector2(32, 32), Vector2(18, 20), 2.0), Color(0.96, 0.9, 0.72))
	for y in [12.0, 52.0]:
		_paint(img, func(p): return _box(p, Vector2(32, y), Vector2(23, 4.5), 4.0), Color(0.82, 0.66, 0.42))
	for y in [22.0, 29.0, 36.0, 43.0]:
		_paint(img, func(p): return _box(p, Vector2(32, y), Vector2(11, 1.0), 1.0), Color(0.55, 0.45, 0.35), false)


static func _fruit(img: Image, f: int) -> void:
	var fr: Array = MapFaith.FRUITS[f]
	var col: Color = fr[1]
	match int(fr[2]):
		1:
			_paint(img, func(p): return (Vector2((p.x - 32.0) / 11.0, (p.y - 36.0) / 21.0).length() - 1.0) * 11.0, col)
		2:
			for c in [Vector2(24, 30), Vector2(40, 30), Vector2(32, 42), Vector2(24, 50), Vector2(40, 50), Vector2(32, 22)]:
				_paint(img, func(p): return _circle(p, c, 9.0), col)
		_:
			_paint(img, func(p): return _circle(p, Vector2(32, 38), 20.0), col)
	_paint(img, func(p): return (Vector2((p.x - 40.0) / 9.0, (p.y - 12.0) / 4.5).length() - 1.0) * 4.5, Color(0.3, 0.7, 0.25))
	_paint(img, func(p): return _circle(p, Vector2(25, 30), 4.0), Color(1, 1, 1, 0.8), false)


static func _armor(img: Image, a: int) -> void:
	var steel := Color(0.78, 0.82, 0.9)
	var gold := Color(1.0, 0.8, 0.3)
	match a:
		0:  # belt
			_paint(img, func(p): return _box(p, Vector2(32, 32), Vector2(27, 8), 3.0), Color(0.6, 0.4, 0.25))
			_paint(img, func(p): return _box(p, Vector2(32, 32), Vector2(9, 11), 2.0), gold)
		1:  # breastplate
			_paint(img, func(p): return maxf(_box(p, Vector2(32, 32), Vector2(20, 22), 8.0), -_circle(p, Vector2(32, 6), 9.0)), steel)
			_paint(img, func(p): return _box(p, Vector2(32, 34), Vector2(2.0, 14), 1.0), gold, false)
		2:  # shoes
			_paint(img, func(p): return minf(_box(p, Vector2(26, 26), Vector2(9, 16), 4.0), _box(p, Vector2(34, 46), Vector2(18, 8), 6.0)), Color(0.65, 0.45, 0.3))
			_paint(img, func(p): return _box(p, Vector2(34, 54), Vector2(18, 2.0), 1.0), gold, false)
		3:  # shield
			_paint(img, func(p): return _circle(p, Vector2(32, 32), 25.0), steel)
			_paint(img, func(p): return minf(_box(p, Vector2(32, 32), Vector2(3.5, 17), 1.0), _box(p, Vector2(32, 26), Vector2(13, 3.5), 1.0)), gold, false)
		4:  # helmet
			_paint(img, func(p): return maxf(_circle(p, Vector2(32, 38), 22.0), p.y - 44.0), steel)
			_paint(img, func(p): return _box(p, Vector2(32, 28), Vector2(2.5, 14), 1.0), gold, false)
		_:  # sword
			_paint(img, func(p): return _box(p, Vector2(32, 24), Vector2(4.5, 20), 2.0), steel)
			_paint(img, func(p): return _box(p, Vector2(32, 46), Vector2(14, 3.5), 2.0), gold)
			_paint(img, func(p): return _box(p, Vector2(32, 54), Vector2(3.5, 6), 2.0), Color(0.55, 0.35, 0.2))


static func _crown(img: Image, col: Color) -> void:
	var shape := func(p: Vector2) -> float:
		var base := _box(p, Vector2(32, 44), Vector2(22, 8), 2.0)
		var spikes := 1e9
		for x in [12.0, 32.0, 52.0]:
			var tip := Vector2(x, 14)
			var t := clampf((p.y - 14.0) / 24.0, 0.0, 1.0)
			spikes = minf(spikes, absf(p.x - x) - t * 10.0 + maxf(14.0 - p.y, 0.0) + maxf(p.y - 40.0, 0.0))
			spikes = minf(spikes, _circle(p, tip, 3.5))
		return minf(base, spikes)
	_paint(img, shape, col)
	for x in [20.0, 32.0, 44.0]:
		_paint(img, func(p): return _circle(p, Vector2(x, 44), 3.0), Color(1, 1, 0.8), false)
