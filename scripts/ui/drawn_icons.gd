class_name DrawnIcons

## Little pixel icons drawn in code for the things that have no sprite of their own (zones, the 3D portal),
## so every palette entry shows what it is. 32 x 32, outlined like the sprites. Catalog's "drawn_icon".

const SIZE := 32
const INK := Color(0.08, 0.06, 0.1)

static var _cache: Dictionary = {}


static func texture(name: String) -> Texture2D:
	if _cache.has(name):
		return _cache[name]
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match name:
		"portal3d": _portal(img)
		"hill": _hill(img)
		"room": _room(img)
		"arena": _arena(img)
		"hidden": _hidden(img)
		"house": _house(img)
		"minigame": _minigame(img)
		"pipe": _pipe(img)
		"start": _start(img)
		"level_door": _level_door(img)
	if name != "hidden":
		_outline(img)
	var tex := ImageTexture.create_from_image(img)
	_cache[name] = tex
	return tex


static func has(name: String) -> bool:
	return name in ["portal3d", "hill", "room", "arena", "hidden", "house", "minigame", "pipe", "start", "level_door"]


static func _disc(img: Image, c: Vector2, r: Vector2, col: Color) -> void:
	for y in SIZE:
		for x in SIZE:
			if Vector2((x + 0.5 - c.x) / r.x, (y + 0.5 - c.y) / r.y).length() <= 1.0:
				img.set_pixel(x, y, col)


static func _box(img: Image, r: Rect2i, col: Color) -> void:
	for y in range(maxi(r.position.y, 0), mini(r.end.y, SIZE)):
		for x in range(maxi(r.position.x, 0), mini(r.end.x, SIZE)):
			img.set_pixel(x, y, col)


## A swirling ring of colour round a deep middle, with a little cube of light: into 3D.
static func _portal(img: Image) -> void:
	var c := Vector2(16, 16)
	for y in SIZE:
		for x in SIZE:
			var d := Vector2((x + 0.5 - c.x) / 13.0, (y + 0.5 - c.y) / 15.0)
			var r := d.length()
			if r > 1.0:
				continue
			var a := atan2(d.y, d.x)
			var band := fmod(a / TAU * 3.0 + r * 2.2 + 3.0, 1.0)
			var col := Color(0.07, 0.03, 0.16)
			if r > 0.45:
				col = Color.from_hsv(fmod(0.72 + band * 0.25, 1.0), 0.75, 0.6 + 0.4 * band)
			if r > 0.88:
				col = Color(0.8, 0.62, 1.0)
			img.set_pixel(x, y, col)
	# the cube in the middle
	var cube := [[Vector2i(14, 12), Color(0.55, 0.95, 1.0)], [Vector2i(13, 14), Color(0.3, 0.7, 0.95)], [Vector2i(16, 14), Color(0.2, 0.5, 0.85)]]
	for part: Array in cube:
		_box(img, Rect2i(part[0], Vector2i(3, 3)), part[1])


## A little green hill with a flag on top: the King of the Hill zone.
static func _hill(img: Image) -> void:
	_disc(img, Vector2(16, 32), Vector2(16, 14), Color(0.36, 0.7, 0.3))
	_disc(img, Vector2(16, 31), Vector2(13, 10), Color(0.45, 0.8, 0.36))
	_box(img, Rect2i(15, 4, 2, 15), Color(0.85, 0.85, 0.9))
	for y in 6:
		_box(img, Rect2i(17, 4 + y, 9 - y, 1), Color(1.0, 0.82, 0.2))


## A cozy door in a wall with a star over it: a bonus room.
static func _room(img: Image) -> void:
	_box(img, Rect2i(3, 9, 26, 21), Color(0.55, 0.36, 0.24))
	for y in [13, 18, 23]:
		_box(img, Rect2i(3, y, 26, 1), Color(0.42, 0.27, 0.18))
	_box(img, Rect2i(11, 15, 10, 15), Color(0.2, 0.12, 0.08))
	_disc(img, Vector2(16, 16), Vector2(5, 3), Color(0.2, 0.12, 0.08))
	_box(img, Rect2i(18, 22, 2, 2), Color(1.0, 0.85, 0.3))
	_box(img, Rect2i(15, 2, 2, 6), Color(1.0, 0.85, 0.25))
	_box(img, Rect2i(13, 4, 6, 2), Color(1.0, 0.85, 0.25))


## A barred gate under a red skull: a boss arena.
static func _arena(img: Image) -> void:
	_box(img, Rect2i(2, 12, 28, 18), Color(0.4, 0.38, 0.45))
	for x in [5, 10, 15, 20, 25]:
		_box(img, Rect2i(x, 12, 2, 18), Color(0.2, 0.19, 0.24))
	_box(img, Rect2i(2, 12, 28, 2), Color(0.55, 0.52, 0.6))
	_disc(img, Vector2(16, 8), Vector2(7, 6.5), Color(0.9, 0.22, 0.2))
	_box(img, Rect2i(12, 6, 3, 3), INK)
	_box(img, Rect2i(17, 6, 3, 3), INK)
	_box(img, Rect2i(13, 11, 6, 2), Color(0.95, 0.9, 0.85))


static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if q.x >= 0 and q.y >= 0 and q.x < SIZE and q.y < SIZE and src.get_pixel(q.x, q.y).a > 0.0:
					img.set_pixel(x, y, INK)
					break


## A hidden block: a dashed outline of a block with a faint "?" (it's invisible until bumped).
static func _hidden(img: Image) -> void:
	var edge := Color(0.85, 0.9, 1.0, 0.95)
	for i in range(2, 30):
		if (i / 3) % 2 == 0:
			for t in 2:
				img.set_pixel(i, 2 + t, edge)
				img.set_pixel(i, 28 + t, edge)
				img.set_pixel(2 + t, i, edge)
				img.set_pixel(28 + t, i, edge)
	var q := Color(0.85, 0.9, 1.0, 0.55)
	_box(img, Rect2i(12, 8, 8, 3), q)
	_box(img, Rect2i(18, 10, 3, 5), q)
	_box(img, Rect2i(15, 14, 4, 3), q)
	_box(img, Rect2i(15, 17, 3, 3), q)
	_box(img, Rect2i(15, 22, 3, 3), q)


## A little house with a red roof: an item house (the world editor's nodes).
static func _house(img: Image) -> void:
	for y in 12:
		_box(img, Rect2i(16 - y - 2, 3 + y, (y + 2) * 2, 1), Color(0.86, 0.26, 0.22) if y < 11 else Color(0.62, 0.16, 0.14))
	_box(img, Rect2i(6, 15, 20, 14), Color(0.96, 0.88, 0.7))
	_box(img, Rect2i(13, 20, 6, 9), Color(0.5, 0.3, 0.18))
	_box(img, Rect2i(8, 18, 4, 4), Color(0.45, 0.75, 1.0))
	_box(img, Rect2i(20, 18, 4, 4), Color(0.45, 0.75, 1.0))


## A purple die: a minigame.
static func _minigame(img: Image) -> void:
	_box(img, Rect2i(5, 5, 22, 22), Color(0.6, 0.36, 0.95))
	_box(img, Rect2i(5, 5, 22, 3), Color(0.75, 0.55, 1.0))
	for d: Vector2i in [Vector2i(9, 10), Vector2i(19, 10), Vector2i(14, 15), Vector2i(9, 20), Vector2i(19, 20)]:
		_box(img, Rect2i(d, Vector2i(4, 4)), Color(1, 1, 1))


## A green pipe: a pipe to another map.
static func _pipe(img: Image) -> void:
	_box(img, Rect2i(8, 12, 16, 18), Color(0.2, 0.62, 0.25))
	_box(img, Rect2i(11, 12, 3, 18), Color(0.45, 0.85, 0.45))
	_box(img, Rect2i(4, 5, 24, 8), Color(0.25, 0.72, 0.3))
	_box(img, Rect2i(7, 5, 4, 8), Color(0.55, 0.92, 0.55))
	_box(img, Rect2i(6, 6, 20, 2), Color(0.08, 0.25, 0.1))


## A green flag on a pole: the Start.
static func _start(img: Image) -> void:
	_box(img, Rect2i(8, 3, 3, 27), Color(0.85, 0.85, 0.92))
	_disc(img, Vector2(9.5, 3), Vector2(3, 3), Color(1.0, 0.85, 0.25))
	for y in 10:
		_box(img, Rect2i(11, 5 + y, 15 - absi(y - 5) * 2, 1), Color(0.3, 0.85, 0.35))
	_box(img, Rect2i(4, 28, 11, 3), Color(0.5, 0.42, 0.35))


## A stone arch round a dark doorway under a gold plate and a crown: a level's entrance in a 2D hub.
static func _level_door(img: Image) -> void:
	var stone := Color(0.62, 0.58, 0.66)
	_box(img, Rect2i(5, 16, 22, 15), stone)
	_disc(img, Vector2(16, 16), Vector2(11, 9), stone)
	_box(img, Rect2i(10, 17, 12, 14), Color(0.1, 0.07, 0.18))
	_disc(img, Vector2(16, 17), Vector2(6, 5), Color(0.1, 0.07, 0.18))
	_box(img, Rect2i(14, 22, 2, 2), Color(1.0, 0.9, 0.5))
	_box(img, Rect2i(17, 26, 2, 2), Color(1.0, 0.9, 0.5))
	_box(img, Rect2i(7, 2, 18, 5), Color(1.0, 0.82, 0.3))
	_box(img, Rect2i(9, 3, 14, 3), Color(0.2, 0.15, 0.3))
