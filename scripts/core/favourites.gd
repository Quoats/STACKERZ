class_name Favourites

## A player's favourite things to wear: starred in the full inventory (Run: [X] / Shift, or its star
## button), listed in the little inventory (MiniPause) to put on in one press, and on the inventory's own
## Favourites tab. Kept in Session.owned[slot].favs, so they're saved with the rest of what the player
## owns and ride along with the host's economy online. Each one is a key, "kind:id":
##   look:3  a preset colour   look:saved:<name>  a look saved on this machine
##   hat:<hat id>   costume:<id>   trail:<kind>   pet:<sprout kind>

const KINDS: Array[String] = ["look", "hat", "costume", "trail", "pet"]  # (the order they're listed in)
const KIND_NAMES := {"look": "Colour", "hat": "Hat", "costume": "Costume", "trail": "Trail", "pet": "Pet"}
const STAR_PX := 32

static var _star: Array[ImageTexture] = []  # [filled, hollow]


static func of(slot: int) -> Array:
	return Session.owned_of(slot).get("favs", [])


static func has(slot: int, key: String) -> bool:
	return key != "" and of(slot).has(key)


## Stars or unstars `key` for `slot`. Returns whether it's a favourite now.
static func toggle(slot: int, key: String) -> bool:
	if key == "":
		return false
	var o: Dictionary = Session.owned_of(slot).duplicate(true)
	var favs: Array = o.get("favs", [])
	var on := not favs.has(key)
	if on:
		favs.append(key)
	else:
		favs.erase(key)
	o.favs = favs
	Session.set_owned(slot, o)
	return on


static func kind_of(key: String) -> String:
	return key.get_slice(":", 0)


static func id_of(key: String) -> String:
	return key.substr(key.find(":") + 1)


## The keys for a look entry of the inventory ({look, preset | own | saved}): "" for your own unsaved look.
static func look_key(it: Dictionary) -> String:
	if it.has("preset"):
		return "look:%d" % int(it.preset)
	if it.has("saved"):
		return "look:saved:" + str(it.look.get("name", ""))
	return ""


## Everything `slot` has starred that's still about, grouped by kind (KINDS), in the order they were starred.
static func list(slot: int) -> Array[String]:
	var out: Array[String] = []
	var all := of(slot)
	for k in KINDS:
		for f: Variant in all:
			var key := str(f)
			if kind_of(key) == k and _valid(key):
				out.append(key)
	return out


static func _valid(key: String) -> bool:
	var id := id_of(key)
	match kind_of(key):
		"look":
			return not _saved_look(id).is_empty() if id.begins_with("saved:") else (id.is_valid_int() and int(id) >= 0 and int(id) < Session.COLORS.size())
		"hat":
			return Hats.index_of(id) >= 0
		"costume":
			return Costumes.ids().has(id)
		"trail":
			return MapMenus.TRAILS.has(id)
		"pet":
			return id.is_valid_int() and int(id) >= 0 and int(id) < Followers.VARIANTS
	return false


static func _saved_look(id: String) -> Dictionary:
	if Net.is_online():
		return {}
	var n := id.trim_prefix("saved:")
	for l in LookEditor.saved():
		if str(l.get("name", "")) == n:
			return l
	return {}


static func name_of(key: String) -> String:
	var id := id_of(key)
	match kind_of(key):
		"look":
			return id.trim_prefix("saved:") if id.begins_with("saved:") else Session.look_name(int(id))
		"hat":
			return Hats.name_of(Hats.index_of(id))
		"costume":
			return Costumes.name_of(id)
		"trail":
			return str(MapMenus.TRAILS[id][0]) if MapMenus.TRAILS.has(id) else id
		"pet":
			return str(Followers.NAMES[clampi(int(id), 0, Followers.VARIANTS - 1)])
	return id


## Is it worn (or following, for a pet) now?
static func worn(slot: int, key: String) -> bool:
	var id := id_of(key)
	match kind_of(key):
		"look":
			var c := Session.color_index_of(slot)
			if id.begins_with("saved:"):
				return c >= Session.COLORS.size() and Session.look_name(c) == id.trim_prefix("saved:")
			return c == int(id)
		"hat":
			return Session.hat_of(slot) == Hats.index_of(id)
		"costume":
			return Session.costume_of(slot) == id
		"trail":
			return Session.trail_of(slot) == id
		"pet":
			return (Session.parade.get(slot, []) as Array).has(int(id))
	return false


## Puts `key` on `slot` (a pet: follows, or goes home). Only Session changes: the caller shows it
## (host.mini_apply / on_cosmetics_changed). Returns "" when done, or why it can't be.
static func wear(slot: int, key: String) -> String:
	var id := id_of(key)
	var e: Dictionary = {}
	for r in Session.roster:
		if int(r.slot) == slot:
			e = r
	match kind_of(key):
		"look":
			if e.is_empty():
				return "Not playing"
			var n := Session.COLORS.size()
			if not id.begins_with("saved:"):
				for r in Session.roster:
					if int(r.slot) != slot and int(r.color) == int(id):
						return "%s is wearing %s" % [Session.tag_of(int(r.slot)), Session.look_name(int(id))]
				e.color = int(id)
				e.erase("look")
				return ""
			var l := _saved_look(id)
			if l.is_empty():
				return "That look isn't saved here"
			var idx := int(e.color)
			if idx < n:
				idx = n
				while Session.roster.any(func(o: Dictionary) -> bool: return int(o.color) == idx):
					idx += 1
			Session.set_custom_look(idx, l)
			e.color = idx
			e.look = Session.clean_look(l)
		"hat":
			var h := Hats.index_of(id)
			if e.is_empty() or not Session.hats_for(slot).has(h):
				return "You don't have that hat"
			e.hat = -1 if worn(slot, key) else h  # (the one you have on: off again)
		"costume", "trail":
			var field := kind_of(key)
			var owned_list: Array = Session.owned_of(slot).get(field + "s", [])
			if not owned_list.has(id):
				return "You don't have that " + field
			var o: Dictionary = Session.owned_of(slot).duplicate(true)
			o[field] = "" if worn(slot, key) else id
			Session.set_owned(slot, o)
		"pet":
			var v := int(id)
			if not Session.pets_of(slot).has(v):
				return "You haven't met that pet"
			var line: Array = (Session.parade.get(slot, []) as Array).duplicate()
			if line.has(v):
				line.erase(v)
			elif line.size() >= Followers.MAX_PER_PLAYER:
				return "%d follow you at most: send one home first" % Followers.MAX_PER_PLAYER
			else:
				line.append(v)
			if line.is_empty():
				Session.parade.erase(slot)
			else:
				Session.parade[slot] = line
			Session.set_pets_on(slot, line)
	return ""


## The quick lists (the little inventory's rows, a lobby card's colour and hat) offer only what's worn now and the
## favourites: anything else is put on or starred in the full inventory first. `kind`: "look", "hat", "costume"
## or "trail"; each is a key (an id of "" is none: hat, costume and trail can be taken off), none first, then
## what's worn if it isn't starred, then the starred ones in the order they were starred.
static func choices(slot: int, kind: String) -> Array[String]:
	var out: Array[String] = []
	if kind != "look":
		out.append(kind + ":")
	for key in list(slot):
		if kind_of(key) == kind and not out.has(key):
			out.append(key)
	var cur := current_key(slot, kind)  # (one worn that isn't starred: just after none, so the order holds still)
	if cur != "" and not out.has(cur):
		out.insert(0 if kind == "look" else 1, cur)
	return out


## The key of what `slot` wears now of `kind` ("hat:" etc. for none; "" for a colour of their own not saved).
static func current_key(slot: int, kind: String) -> String:
	match kind:
		"look":
			var c := Session.color_index_of(slot)
			if c < Session.COLORS.size():
				return "look:%d" % c
			var key := "look:saved:" + Session.look_name(c)
			return key if _valid(key) else ""
		"hat":
			var h := Session.hat_of(slot)
			return "hat:" + (Hats.id_of(h) if h >= 0 else "")
		"costume":
			return "costume:" + Session.costume_of(slot)
		"trail":
			return "trail:" + Session.trail_of(slot)
	return ""


## The next of choices(slot, kind) along (dir +1 / -1) that can be put on (a colour someone else wears is
## skipped), put on. Only Session changes (the caller shows it). Returns "" when done, or why not.
static func cycle(slot: int, kind: String, dir: int) -> String:
	var opts := choices(slot, kind)
	var cur := current_key(slot, kind)
	var at := opts.find(cur)
	if at < 0:
		at = -1 if dir > 0 else 0  # (a look of their own, not saved: the list from its start)
	for step in range(1, opts.size() + 1):
		var key := opts[wrapi(at + dir * step, 0, opts.size())]
		if key == cur:
			continue
		if put(slot, key) == "":
			return ""
	return "Star or put on more in the full inventory"


## Puts `key` on (an id of "": that kind taken off). Unlike wear(), one already on stays on.
static func put(slot: int, key: String) -> String:
	var kind := kind_of(key)
	if id_of(key) == "":
		match kind:
			"hat":
				for r in Session.roster:
					if int(r.slot) == slot:
						r.hat = -1
				return ""
			"costume", "trail":
				var o: Dictionary = Session.owned_of(slot).duplicate(true)
				o[kind] = ""
				Session.set_owned(slot, o)
				return ""
		return "Nothing to put on"
	if worn(slot, key):
		return ""
	return wear(slot, key)


## The pets for the little inventory's rows: the favourite ones, then any following that aren't.
static func pet_keys(slot: int) -> Array[String]:
	var out: Array[String] = []
	for key in list(slot):
		if kind_of(key) == "pet":
			out.append(key)
	for v in Session.parade.get(slot, []):
		var key := "pet:%d" % int(v)
		if not out.has(key):
			out.append(key)
	return out


## The hat after `current` (dir +1 / -1) among none, `current` and `slot`'s favourite hats they have (a lobby
## card's up / down; Session.next_hat is every hat).
static func next_hat(slot: int, current: int, dir: int) -> int:
	var opts: Array[int] = [-1]
	for key in list(slot):
		var h := Hats.index_of(id_of(key))
		if kind_of(key) == "hat" and not opts.has(h) and Session.hats_for(slot).has(h):
			opts.append(h)
	if current >= 0 and not opts.has(current):
		opts.insert(1, current)
	var at := opts.find(current)
	return opts[wrapi((at if at >= 0 else 0) + dir, 0, opts.size())]


## Its little picture ({texture, material, modulate, scale}), as the inventory draws it.
static func icon(slot: int, key: String) -> Dictionary:
	var id := id_of(key)
	var look := Session.color_index_of(slot)
	match kind_of(key):
		"look":
			if id.begins_with("saved:"):
				var l := _saved_look(id)
				return {texture = SpriteLibrary.crop("idle", 0, SpriteLibrary.PORTRAIT),
					material = SpriteLibrary.look_material(l) if not l.is_empty() else null}
			return {texture = SpriteLibrary.crop("idle", 0, SpriteLibrary.PORTRAIT), material = SpriteLibrary.material_for(int(id))}
		"hat":
			return {texture = Hats.texture(Hats.index_of(id))}
		"costume":
			return {texture = SpriteLibrary.crop("idle", 0, MiniPause.COSTUME_CROP), material = SpriteLibrary.material_for(look, id),
				scale = MiniPause.COSTUME_SCALE}
		"trail":
			return MiniPause.trail_icon(id, look)
		"pet":
			return {texture = Hud.sprite_icon("sprout_v%d" % int(id))}
	return {}


## A little five-pointed star: gold with a dark edge (`filled`), or just its pale outline.
static func star(filled := true) -> ImageTexture:
	if _star.is_empty():
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var c := Vector2(STAR_PX, STAR_PX) * 0.5 + Vector2(0, 1)
		for i in 10:
			var a := -PI * 0.5 + i * PI / 5.0
			var r := (STAR_PX * 0.5 - 0.5) * (1.0 if i % 2 == 0 else 0.45)
			outer.append(c + Vector2(cos(a), sin(a)) * r)
			inner.append(c + Vector2(cos(a), sin(a)) * maxf(r - 3.2, 0.0) * (1.0 if i % 2 == 0 else 0.86))
		for f in [true, false]:
			var img := Image.create(STAR_PX, STAR_PX, false, Image.FORMAT_RGBA8)
			for y in STAR_PX:
				for x in STAR_PX:
					var p := Vector2(x + 0.5, y + 0.5)
					if Geometry2D.is_point_in_polygon(p, inner):
						var shine := clampf(1.0 - (y / float(STAR_PX)) * 0.5, 0.0, 1.0)
						img.set_pixel(x, y, Color(1.0, 0.82 + 0.12 * shine, 0.2 + 0.25 * shine) if f else Color(0, 0, 0, 0.35))
					elif Geometry2D.is_point_in_polygon(p, outer):
						img.set_pixel(x, y, Color(0.35, 0.2, 0.02) if f else Color(1, 1, 1, 0.85))
			_star.append(ImageTexture.create_from_image(img))
	return _star[0 if filled else 1]
