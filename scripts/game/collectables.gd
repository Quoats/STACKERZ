class_name Collectables extends RefCounted

## Every one-of-a-kind thing to find in the game, for the inventory's Collectables tab: the verse scrolls, the
## fruit of the Spirit, the Armor of God, the crowns and each island's green crown. Each one:
##   {group, name, desc, found, icon}  (icon: a Texture2D)
## Read from the save (Session): nothing here changes the game.

const GROUPS: Array[String] = ["Verse scrolls", "Fruit of the Spirit", "The Armor of God", "Crowns", "Green crowns"]
const PX := 64

static var _names := {}   # map path -> its island's name
static var _icons := {}   # icon key -> Texture2D


## Every collectable, in GROUPS order, for `slot` (the crowns to wear are per player; the rest are the game's).
static func list(slot: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var paths: Array = MapScreen.LAYOUT.keys()
	for i in paths.size():
		for k in 3:
			var v: Array = MapFaith.scroll_verse(i * 3 + k)
			out.append({group = GROUPS[0], name = "Scroll: " + str(v[1]), found = Session.faith_scroll(str(paths[i]), k),
				desc = "\"%s\"\nHidden on %s." % [v[0], island_name(str(paths[i]))], icon = _icon("scroll")})
	for f in MapFaith.FRUITS.size():
		var fr: Array = MapFaith.FRUITS[f]
		var where := island_name(str(paths[f])) if f < paths.size() else island_name(str(paths[0]))
		out.append({group = GROUPS[1], name = "Fruit: " + str(fr[0]), found = Session.faith_bit("fruit", f),
			desc = "One of the fruit the Holy Spirit grows in us (Galatians 5:22-23). At a market on %s: pay at the honesty box." % where,
			icon = _icon("fruit%d" % f)})
	for a in MapFaith.ARMOR.size():
		var ar: Array = MapFaith.ARMOR[a]
		out.append({group = GROUPS[2], name = str(ar[0]), found = Session.faith_armor(a),
			desc = "A piece of the Armor of God (Ephesians 6:11). Wearing it: %s." % ar[1], icon = _icon("armor%d" % a)})
	var wearable := Session.hats_for(slot)
	for h in Hats.count():
		if Hats.found_only(h):
			out.append({group = GROUPS[3], name = Hats.name_of(h), found = wearable.has(h), desc = Hats.where_found(h) + " Found, it's yours to wear.",
				icon = Hats.texture(h)})
	for p: String in paths:
		out.append({group = GROUPS[4], name = "Green crown: " + island_name(p), found = Session.has_green_crown(CoinKinds.place_of_map(p)),
			desc = "Find all %d green coins hidden on %s and its green crown appears." % [CoinKinds.GREEN_PER_PLACE, island_name(p)],
			icon = _icon("green_crown")})
	return out


## How many of list() are found: [found, all].
static func progress(slot: int) -> Vector2i:
	var l := list(slot)
	var n := 0
	for e in l:
		n += int(bool(e.found))
	return Vector2i(n, l.size())


static func island_name(path: String) -> String:
	if not _names.has(path):
		var nm := path.get_file().get_basename().capitalize()
		var f := FileAccess.open(path, FileAccess.READ)
		if f != null:
			var head := f.get_buffer(mini(400, f.get_length())).get_string_from_utf8()
			var m := RegEx.create_from_string("\"name\"\\s*:\\s*\"([^\"]*)\"").search(head)
			if m != null:
				nm = m.get_string(1)
		_names[path] = nm
	return str(_names[path])


# --- Icons: drawn smooth (anti-aliased) once ------------------------------------------------------------

static func _icon(key: String) -> Texture2D:
	if _icons.has(key):
		return _icons[key]
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if key == "scroll":
		_scroll(img)
	elif key.begins_with("fruit"):
		_fruit(img, int(key.trim_prefix("fruit")))
	elif key.begins_with("armor"):
		_armor(img, int(key.trim_prefix("armor")))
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
