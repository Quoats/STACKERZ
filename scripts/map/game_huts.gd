class_name GameHuts

## The islands' minigame huts, a building for each party game: a treasure chest you walk into for Coin Rush, a crowned
## hill for King of the Hill, a storm shelter, a volcano, a ball court, a lit potato, a colosseum, a neon dome, a
## starting gate, a rugby clubhouse, a splattered paint shop, a crumbling tower and a castle ring. Built with
## PlaceModels' kit (its own foot, facing +z, about 1.6 across). Looks only - but SOLIDS, what you walk into and stand
## on: plain boxes, the same on every machine.

const RED := PlaceModels.RED
const GOLD := PlaceModels.GOLD
const CREAM := PlaceModels.CREAM
const DARK := PlaceModels.DARK
const WOOD := PlaceModels.WOOD
const WOOD_DARK := PlaceModels.WOOD_DARK
const FACE := Vector3(PI * 0.5, 0, 0)   # (a rod turned to face the front: a disc on a wall)
const ALONG := Vector3(0, 0, PI * 0.5)  # (a rod lying along x)

## Each look's game (Minigame's modes), and the two colours its 2D door wears.
const GAMES := ["coin_rush", "king", "survival", "lava", "dodgeball", "potato", "waves", "laser_tag", "race", "rugby", "paint",
	"crumble", "battle"]
const COLOURS := [[Color(0.62, 0.36, 0.18), Color(1.0, 0.8, 0.28)], [Color(0.36, 0.68, 0.3), Color(1.0, 0.8, 0.28)],
	[Color(0.42, 0.46, 0.54), Color(1.0, 0.78, 0.16)], [Color(0.36, 0.22, 0.24), Color(1.0, 0.48, 0.12)],
	[Color(0.24, 0.5, 0.86), Color(0.92, 0.24, 0.22)], [Color(0.7, 0.5, 0.28), Color(0.94, 0.3, 0.2)],
	[Color(0.86, 0.74, 0.54), Color(0.74, 0.16, 0.2)], [Color(0.16, 0.12, 0.34), Color(0.3, 0.95, 1.0)],
	[Color(0.88, 0.2, 0.2), Color(0.96, 0.95, 0.92)], [Color(0.2, 0.38, 0.82), Color(0.88, 0.22, 0.24)],
	[Color(0.95, 0.92, 0.86), Color(0.95, 0.35, 0.65)], [Color(0.62, 0.5, 0.4), Color(0.42, 0.72, 0.66)],
	[Color(0.5, 0.5, 0.6), Color(0.88, 0.2, 0.24)]]

## What's solid about each: boxes, low and high corners.
const SOLIDS := [
	[[Vector3(-0.76, -0.4, -0.56), Vector3(0.76, 1.04, 0.56)], [Vector3(-0.74, 0.9, -0.36), Vector3(0.74, 1.4, 0.36)]],
	[[Vector3(-0.72, -0.4, -0.6), Vector3(0.72, 0.62, 0.6)], [Vector3(-0.52, 0.5, -0.5), Vector3(0.52, 1.06, 0.5)],
		[Vector3(-0.34, 1.0, -0.32), Vector3(0.34, 1.46, 0.32)]],
	[[Vector3(-0.76, -0.4, -0.6), Vector3(0.76, 0.98, 0.6)], [Vector3(-0.46, 0.9, -0.42), Vector3(0.46, 1.36, 0.42)]],
	[[Vector3(-0.66, -0.4, -0.6), Vector3(0.66, 0.7, 0.6)], [Vector3(-0.48, 0.6, -0.46), Vector3(0.48, 1.18, 0.46)],
		[Vector3(-0.32, 1.1, -0.32), Vector3(0.32, 1.6, 0.32)]],
	[[Vector3(-0.78, -0.4, -0.58), Vector3(0.78, 1.08, 0.58)], [Vector3(-0.32, 1.0, -0.34), Vector3(0.32, 1.86, 0.3)]],
	[[Vector3(-0.68, -0.4, -0.54), Vector3(0.68, 1.12, 0.54)], [Vector3(-0.36, 1.0, -0.32), Vector3(0.36, 1.56, 0.32)]],
	[[Vector3(-0.8, -0.4, -0.6), Vector3(0.8, 1.38, 0.6)]],
	[[Vector3(-0.72, -0.4, -0.58), Vector3(0.72, 0.9, 0.58)], [Vector3(-0.46, 0.8, -0.44), Vector3(0.46, 1.36, 0.4)]],
	[[Vector3(-0.72, -0.4, -0.6), Vector3(0.72, 1.12, 0.46)], [Vector3(-0.86, 1.1, 0.3), Vector3(0.86, 1.62, 0.52)]],
	[[Vector3(-0.78, -0.4, -0.6), Vector3(0.78, 1.08, 0.56)], [Vector3(-0.44, 1.0, -0.24), Vector3(0.44, 1.54, 0.24)]],
	[[Vector3(-0.74, -0.4, -0.58), Vector3(0.74, 1.08, 0.58)], [Vector3(-0.38, 1.0, -0.4), Vector3(0.38, 1.7, 0.36)]],
	[[Vector3(-0.72, -0.4, -0.58), Vector3(0.72, 0.66, 0.58)], [Vector3(-0.5, 0.6, -0.46), Vector3(0.5, 1.2, 0.46)],
		[Vector3(-0.34, 1.1, -0.34), Vector3(0.34, 1.62, 0.3)]],
	[[Vector3(-0.8, -0.4, -0.6), Vector3(0.8, 1.14, 0.6)]]]
const HEIGHTS := [2.5, 2.6, 2.45, 2.55, 2.45, 2.55, 2.3, 2.5, 2.35, 2.6, 2.75, 2.4, 2.5]


## Which look the minigame file `game` ("king_of_the_hill", "battle_zorb", "race_3d"...) has.
static func look_of(game: String) -> int:
	for i in GAMES.size():
		if game.begins_with(GAMES[i]):
			return i
	return GAMES.find("battle")


## What its sign says.
static func title_of(game: String) -> String:
	return str(Minigame.TITLES.get(GAMES[look_of(game)], "Minigame"))


static func build(b: PlaceModels.Kit, look: int) -> void:
	[_treasure, _hill, _shelter, _volcano, _court, _potato, _colosseum, _neon, _gate, _clubhouse, _paint_shop, _crumble,
		_ring][clampi(look, 0, GAMES.size() - 1)].call(b)


# --- pieces ---------------------------------------------------------------------------

## An arched way in, lit from inside.
static func _door(b: PlaceModels.Kit, z: float, trim: Color, col: Color, s := 1.0) -> void:
	b.slab(Vector3(0.42, 0.42, 0.06) * s, Vector3(0, 0.31 * s, z), trim)
	b.rod(0.21 * s, 0.21 * s, 0.06, Vector3(0, 0.52 * s, z), trim, FACE, 18)
	b.slab(Vector3(0.31, 0.42, 0.07) * s, Vector3(0, 0.29 * s, z + 0.006), col)
	b.rod(0.155 * s, 0.155 * s, 0.07, Vector3(0, 0.5 * s, z + 0.006), col, FACE, 18)
	for x: float in [-0.075, 0.075]:
		b.slab(Vector3(0.085, 0.15, 0.03) * s, Vector3(x * s, 0.44 * s, z + 0.044), Color(1.0, 0.84, 0.5), Vector3.ZERO, true)
		b.slab(Vector3(0.1, 0.15, 0.03) * s, Vector3(x * s, 0.21 * s, z + 0.04), col.darkened(0.25))
	b.slab(Vector3(0.014, 0.5, 0.08) * s, Vector3(0, 0.33 * s, z + 0.01), col.darkened(0.45))
	b.ball(0.02 * s, Vector3(0.035 * s, 0.3 * s, z + 0.055), GOLD)
	b.slab(Vector3(0.5, 0.05, 0.16) * s, Vector3(0, 0.03, z + 0.09), trim.darkened(0.2))


## A board with the game's name, lights along it.
static func _name(b: PlaceModels.Kit, text: String, at: Vector3, w: float, board: Color, trim := GOLD, tall := 0.13, light := Color(1.0, 0.85, 0.4)) -> void:
	b.slab(Vector3(w + 0.05, tall + 0.13, 0.04), at - Vector3(0, 0, 0.012), trim)
	b.slab(Vector3(w, tall + 0.08, 0.05), at, board)
	b.words(text, at + Vector3(0, 0.004, 0.03), tall)
	var n := maxi(int(w / 0.11), 4)
	b.bulb_row(at + Vector3(-w * 0.5, tall * 0.5 + 0.055, 0.028), at + Vector3(w * 0.5, tall * 0.5 + 0.055, 0.028), n, 0.018, light)
	b.bulb_row(at + Vector3(w * 0.5, -tall * 0.5 - 0.055, 0.028), at + Vector3(-w * 0.5, -tall * 0.5 - 0.055, 0.028), n, 0.018, light)


## Stones round the foot of something round or square.
static func _stones(b: PlaceModels.Kit, half: Vector2, n: int, col: Color, r := 0.09) -> void:
	for i in n:
		var a := TAU * (i + 0.5) / n
		var d := Vector2(sin(a), cos(a))
		var k := 1.0 / maxf(absf(d.x) / half.x, absf(d.y) / half.y)
		k = lerpf(k, minf(half.x, half.y) * 1.1, 0.25)
		if d.y > 0.8 and absf(d.x * k) < 0.32:
			continue  # (the way in stays clear)
		b.ball(r * (0.8 + b.rng.randf() * 0.5), Vector3(d.x * k, 0.05, d.y * k), col.lerp(col.darkened(0.3), b.rng.randf()), 0.75)


static func _flag(b: PlaceModels.Kit, at: Vector3, tall: float, a: Color, c: Color, check := false) -> void:
	b.rod(0.014, 0.018, tall, at + Vector3(0, tall * 0.5, 0), Color(0.9, 0.88, 0.84), Vector3.ZERO, 6)
	b.ball(0.028, at + Vector3(0, tall, 0), GOLD)
	for i in 5:
		for j in 3:
			var on := (i + j) % 2 == 0 if check else j == 1
			b.slab(Vector3(0.062, 0.058, 0.014), at + Vector3(0.045 + i * 0.06, tall - 0.06 - j * 0.056, sin(i * 1.3) * 0.022), a if on else c)


static func _coin(b: PlaceModels.Kit, at: Vector3, r: float, rot: Vector3) -> void:
	b.rod(r, r, r * 0.26, at, GOLD, rot, 16)
	b.rod(r * 0.74, r * 0.74, r * 0.34, at, GOLD.darkened(0.18), rot, 16)


## A torch on a wall or a post.
static func _torch(b: PlaceModels.Kit, at: Vector3) -> void:
	b.rod(0.03, 0.018, 0.16, at, WOOD_DARK, Vector3.ZERO, 8)
	b.rod(0.04, 0.03, 0.03, at + Vector3(0, 0.08, 0), GOLD, Vector3.ZERO, 8)
	b.ball(0.042, at + Vector3(0, 0.13, 0), Color(1.0, 0.5, 0.12), 1.4, true)
	b.ball(0.024, at + Vector3(0, 0.15, 0.01), Color(1.0, 0.9, 0.4), 1.6, true)


# --- the huts -------------------------------------------------------------------------

## Coin Rush: a treasure chest as big as a house, its lid up on a heap of gold.
static func _treasure(b: PlaceModels.Kit) -> void:
	b.slab(Vector3(1.66, 0.08, 1.26), Vector3(0, 0.04, 0), Color(0.8, 0.66, 0.42))
	for i in 7:  # (planks)
		b.slab(Vector3(1.48, 0.125, 1.08 + 0.02 * (i % 2)), Vector3(0, 0.13 + i * 0.128, 0), WOOD.darkened(0.14 * (i % 2)))
	for x: float in [-0.7, -0.36, 0.36, 0.7]:  # (iron-bound in gold)
		b.slab(Vector3(0.11, 0.98, 1.16), Vector3(x, 0.55, 0), GOLD.darkened(0.12))
		for y: float in [0.2, 0.5, 0.8]:
			b.ball(0.026, Vector3(x, y, 0.585), GOLD.lightened(0.3))
	b.slab(Vector3(1.6, 0.08, 1.18), Vector3(0, 1.0, 0), GOLD)
	for i in 9:  # (the gold heaped inside, showing under the lid)
		for j in 3:
			_coin(b, Vector3(-0.6 + i * 0.15, 1.06 + b.rng.randf() * 0.07, 0.3 + j * 0.09), 0.075, Vector3(b.rng.randf() * 0.9 - 0.45, 0, b.rng.randf() * 0.9 - 0.45))
	# its lid, tipped back: a round-topped barrel of planks
	for i in 9:
		var a := lerpf(-1.35, 1.35, i / 8.0)
		b.slab(Vector3(1.48, 0.17, 0.07), Vector3(0, 1.08 + cos(a) * 0.36, -0.06 + sin(a) * 0.5), WOOD.lightened(0.06).darkened(0.14 * (i % 2)), Vector3(a + PI * 0.5, 0, 0))
	for x: float in [-0.7, -0.36, 0.36, 0.7]:
		for i in 9:
			var a := lerpf(-1.35, 1.35, i / 8.0)
			b.slab(Vector3(0.12, 0.18, 0.05), Vector3(x, 1.08 + cos(a) * 0.4, -0.06 + sin(a) * 0.54), GOLD.darkened(0.1), Vector3(a + PI * 0.5, 0, 0))
	_door(b, 0.56, GOLD, Color(0.48, 0.2, 0.16))
	b.rod(0.12, 0.12, 0.05, Vector3(0, 0.84, 0.59), GOLD.lightened(0.15), FACE, 18)  # (its lock over the door)
	b.rod(0.03, 0.03, 0.06, Vector3(0, 0.86, 0.6), DARK, FACE, 10)
	b.slab(Vector3(0.026, 0.07, 0.06), Vector3(0, 0.815, 0.6), DARK)
	_name(b, "COIN RUSH", Vector3(0, 1.2, 0.55), 0.94, Color(0.5, 0.12, 0.16))
	# a giant coin stood on top, and spills by the door
	b.rod(0.3, 0.3, 0.08, Vector3(0, 1.8, -0.04), GOLD, FACE, 26)
	b.rod(0.235, 0.235, 0.1, Vector3(0, 1.8, -0.04), GOLD.darkened(0.16), FACE, 26)
	b.sign_("star", Vector3(0, 1.8, 0.02), 0.36)
	for i in 22:
		var s := -1.0 if i % 2 == 0 else 1.0
		_coin(b, Vector3(s * (0.36 + b.rng.randf() * 0.4), 0.1 + b.rng.randf() * 0.1, 0.62 + b.rng.randf() * 0.12), 0.06, Vector3(b.rng.randf() - 0.5, 0, b.rng.randf() - 0.5))
	for s: float in [-1.0, 1.0]:
		b.sign_("diamond", Vector3(s * 0.53, 0.42, 0.61), 0.22)


## King of the Hill: a terraced green hill with a door in it, a path winding up to a throne and a crown.
static func _hill(b: PlaceModels.Kit) -> void:
	var grass := Color(0.38, 0.7, 0.3)
	var earth := Color(0.56, 0.38, 0.24)
	var tiers := [[0.8, 0.0, 0.58], [0.62, 0.58, 1.02], [0.42, 1.02, 1.42]]
	for t in tiers.size():
		var r: Array = tiers[t]
		var h: float = r[2] - r[1]
		b.rod(float(r[0]) - 0.03, float(r[0]), h, Vector3(0, (r[1] + r[2]) * 0.5, 0), earth.lightened(0.05 * t), Vector3.ZERO, 22)
		b.rod(float(r[0]) + 0.01, float(r[0]) + 0.02, 0.1, Vector3(0, r[2], 0), grass, Vector3.ZERO, 22)
		var n := int(26 - t * 6)
		for i in n:  # (turf hanging over the edge, stones and roots in the bank)
			var a := TAU * i / n
			var d := Vector3(sin(a), 0, cos(a))
			b.ball(0.07 + 0.025 * (i % 3), d * float(r[0]) + Vector3(0, float(r[2]) - 0.05, 0), grass.darkened(0.1 * (i % 3)), 1.2)
			if i % 3 == 1:
				b.ball(0.05, d * (float(r[0]) - 0.02) + Vector3(0, float(r[1]) + h * 0.4, 0), Color(0.68, 0.62, 0.58), 0.8)
			if i % 4 == 0:
				b.ball(0.028, d * (float(r[0]) - 0.05) + Vector3(0, float(r[2]) + 0.07, 0), [Color(1, 0.5, 0.6), Color(1.0, 0.85, 0.3), CREAM][(i / 4) % 3])
	for i in 14:  # (the way up: steps winding round it)
		var a := 0.75 + i * 0.36
		var up := i / 13.0
		var r := lerpf(0.84, 0.46, up)
		b.slab(Vector3(0.2, 0.06, 0.15), Vector3(sin(a) * r, lerpf(0.12, 1.4, up), cos(a) * r), Color(0.84, 0.78, 0.68), Vector3(0, a, 0))
	_door(b, 0.8, Color(0.76, 0.7, 0.66), Color(0.5, 0.3, 0.16))
	_name(b, "KING OF THE HILL", Vector3(0, 0.86, 0.68), 1.06, Color(0.4, 0.13, 0.42), GOLD, 0.115)
	# the throne, its cushion, the crown over it
	b.slab(Vector3(0.3, 0.14, 0.26), Vector3(0, 1.52, 0), GOLD)
	b.slab(Vector3(0.24, 0.05, 0.2), Vector3(0, 1.61, 0.01), RED)
	b.slab(Vector3(0.3, 0.42, 0.06), Vector3(0, 1.72, -0.12), GOLD)
	b.slab(Vector3(0.22, 0.32, 0.07), Vector3(0, 1.72, -0.115), RED)
	for x: float in [-0.15, 0.15]:
		b.slab(Vector3(0.05, 0.18, 0.24), Vector3(x, 1.64, 0), GOLD.darkened(0.1))
		b.ball(0.04, Vector3(x, 1.95, -0.12), GOLD)
	b.sign_("crown", Vector3(0, 2.12, -0.06), 0.34)
	for s: float in [-1.0, 1.0]:
		_flag(b, Vector3(s * 0.5, 1.02, 0.12), 0.62, GOLD, RED if s < 0.0 else Color(0.25, 0.42, 0.86))


## Last One Standing: a storm shelter: riveted plates, hazard stripes, a siren, a meteor stuck in its roof.
static func _shelter(b: PlaceModels.Kit) -> void:
	var steel := Color(0.46, 0.52, 0.6)
	var hazard := Color(1.0, 0.78, 0.14)
	b.slab(Vector3(1.7, 0.1, 1.34), Vector3(0, 0.05, 0), Color(0.5, 0.48, 0.48))
	b.slab(Vector3(1.48, 0.86, 1.12), Vector3(0, 0.5, 0), steel)
	for x: float in [-0.5, 0.0, 0.5]:  # (plates and their rivets)
		for z: float in [0.57, -0.57]:
			if x == 0.0 and z > 0.0:
				continue
			b.slab(Vector3(0.44, 0.7, 0.03), Vector3(x, 0.5, z), steel.lightened(0.12))
			for o: Vector2 in [Vector2(-0.18, -0.3), Vector2(0.18, -0.3), Vector2(-0.18, 0.3), Vector2(0.18, 0.3)]:
				b.ball(0.02, Vector3(x + o.x, 0.5 + o.y, z * 1.03), steel.darkened(0.4))
	for i in 15:  # (hazard stripes round the top)
		for z: float in [0.585, -0.585]:
			b.slab(Vector3(0.1, 0.15, 0.03), Vector3(-0.7 + i * 0.1, 0.94, z), hazard if i % 2 == 0 else DARK, Vector3(0, 0, -0.5))
	for i in 11:
		for x: float in [0.755, -0.755]:
			b.slab(Vector3(0.03, 0.15, 0.1), Vector3(x, 0.94, -0.5 + i * 0.1), hazard if i % 2 == 0 else DARK, Vector3(0.5, 0, 0))
	b.slab(Vector3(1.56, 0.06, 1.2), Vector3(0, 1.03, 0), steel.darkened(0.3))
	b.ball(0.6, Vector3(0, 1.0, 0), Color(0.6, 0.64, 0.68), 0.68)
	for i in 8:
		var a := TAU * i / 8.0
		for k in 4:
			var u := 0.15 + k * 0.28
			b.ball(0.022, Vector3(sin(a) * cos(u) * 0.6, 1.0 + sin(u) * 0.41, cos(a) * cos(u) * 0.6), steel.darkened(0.4))
	_door(b, 0.6, hazard, Color(0.32, 0.36, 0.42))
	b.ring(0.07, 0.014, Vector3(0, 0.3, 0.67), RED, FACE)  # (the hatch's wheel)
	for k in 3:
		b.slab(Vector3(0.14, 0.014, 0.014), Vector3(0, 0.3, 0.67), RED, Vector3(0, 0, k * PI / 3.0))
	_name(b, "LAST ONE STANDING", Vector3(0, 0.8, 0.63), 1.1, Color(0.2, 0.2, 0.26), hazard, 0.11, Color(1.0, 0.45, 0.3))
	# windows with bars, the siren, an aerial
	for s: float in [-1.0, 1.0]:
		b.rod(0.12, 0.12, 0.05, Vector3(s * 0.5, 0.45, 0.59), steel.darkened(0.4), FACE, 16)
		b.rod(0.09, 0.09, 0.06, Vector3(s * 0.5, 0.45, 0.592), Color(1.0, 0.8, 0.4), FACE, 16, true)
		for k in 3:
			b.slab(Vector3(0.014, 0.18, 0.07), Vector3(s * 0.5 + (k - 1) * 0.055, 0.45, 0.595), DARK)
		b.rod(0.05, 0.06, 0.06, Vector3(s * 0.62, 1.08, 0.46), DARK, Vector3.ZERO, 12)
		b.ball(0.055, Vector3(s * 0.62, 1.14, 0.46), Color(1.0, 0.25, 0.16), 1.2, true)
	b.rod(0.012, 0.02, 0.6, Vector3(-0.5, 1.35, -0.3), steel.darkened(0.3), Vector3(0, 0, 0.1), 6)
	b.rod(0.17, 0.03, 0.08, Vector3(-0.54, 1.66, -0.28), CREAM, Vector3(0.7, 0, 0.3), 16)
	b.bulb(Vector3(-0.53, 1.72, -0.22), 0, 0.03, Color(1.0, 0.3, 0.25))
	# the meteor, still glowing, cracks running out from it
	var hit := Vector3(0.2, 1.46, 0.06)
	b.ball(0.26, hit, Color(0.36, 0.26, 0.28), 0.95)
	for i in 14:
		var d := Vector3(b.rng.randf() - 0.5, b.rng.randf() * 0.7, b.rng.randf() - 0.5).normalized()
		b.ball(0.06 + b.rng.randf() * 0.04, hit + d * 0.22, Color(0.44, 0.32, 0.32).darkened(b.rng.randf() * 0.3), 0.8)
		if i % 2 == 0:
			b.ball(0.035, hit + d * 0.255, Color(1.0, 0.5, 0.12), 0.8, true)
	for i in 5:
		var a := i * 1.26 + 0.4
		b.slab(Vector3(0.022, 0.02, 0.22), Vector3(hit.x + sin(a) * 0.3, 1.33, hit.z + cos(a) * 0.3), DARK, Vector3(0.4, a, 0))


## The Floor Is Lava: a volcano with a door in its foot, lava running down it, smoke at its mouth.
static func _volcano(b: PlaceModels.Kit) -> void:
	var rock := Color(0.42, 0.28, 0.3)
	var hot := Color(1.0, 0.46, 0.1)
	var bright := Color(1.0, 0.82, 0.3)
	var rings := 7
	for i in rings:
		var u := float(i) / rings
		var r0 := lerpf(0.84, 0.34, pow(u, 0.8))
		var r1 := lerpf(0.84, 0.34, pow(float(i + 1) / rings, 0.8))
		b.rod(r1 + 0.02, r0, 1.58 / rings * 1.04, Vector3(0, 1.58 * (u + 0.5 / rings), 0), rock.lightened(0.1 * (i % 2)), Vector3(0, i * 0.4, 0), 11)
		for k in 9 - i:  # (boulders set in it)
			var a := TAU * (k + 0.3 * i) / (9 - i)
			if i < 3 and absf(wrapf(a, -PI, PI)) < 0.45:
				continue
			b.ball(0.085 - i * 0.004, Vector3(sin(a) * r0, 1.58 * u + 0.07, cos(a) * r0) * Vector3(0.98, 1, 0.98), rock.darkened(0.25 * b.rng.randf()), 0.8)
	b.ring(0.34, 0.06, Vector3(0, 1.58, 0), rock.darkened(0.2))
	b.rod(0.31, 0.31, 0.06, Vector3(0, 1.57, 0), hot, Vector3.ZERO, 18, true)
	for i in 6:
		b.ball(0.05 + b.rng.randf() * 0.05, Vector3(b.rng.randf() * 0.36 - 0.18, 1.61, b.rng.randf() * 0.36 - 0.18), bright, 0.8, true)
	for run: Array in [[0.75, 1.0], [-0.95, 0.75], [2.3, 0.9], [-2.4, 1.0], [3.3, 0.6]]:  # (rivers of it)
		var a: float = run[0]
		for k in 12:
			var u := 1.0 - float(k) / 11.0 * float(run[1])
			var r := lerpf(0.84, 0.34, pow(maxf(u, 0.0), 0.8)) + 0.035
			var w := a + sin(k * 0.9) * 0.09
			b.ball(0.07 + 0.012 * (k % 2), Vector3(sin(w) * r, 1.58 * u + 0.03, cos(w) * r), hot if k % 3 != 0 else bright, 1.3, true)
	for s: float in [-1.0, 1.0]:  # (pools at its foot, crusted round)
		b.rod(0.17, 0.17, 0.03, Vector3(s * 0.6, 0.03, 0.62), hot, Vector3.ZERO, 14, true)
		for k in 8:
			b.ball(0.045, Vector3(s * 0.6 + sin(k * 0.785) * 0.18, 0.04, 0.62 + cos(k * 0.785) * 0.16), rock.darkened(0.3))
	_door(b, 0.82, Color(0.3, 0.2, 0.22), Color(0.66, 0.2, 0.1))
	_name(b, "THE FLOOR IS LAVA", Vector3(0, 0.88, 0.7), 1.08, Color(0.24, 0.1, 0.12), hot, 0.115, Color(1.0, 0.6, 0.2))
	for i in 5:  # (puffs)
		var a := i * 2.2
		b.ball(0.1 + i * 0.018, Vector3(sin(a) * 0.07 * i, 1.78 + i * 0.12, cos(a) * 0.05 * i), Color(0.62, 0.55, 0.58).lightened(i * 0.05), 0.85)
	for i in 4:
		var a := i * 1.6 + 0.6
		b.ball(0.04, Vector3(sin(a) * 0.36, 1.78 + (i % 2) * 0.14, cos(a) * 0.36), bright, 1.0, true)


## Dodgeball: a court house in red and blue, a net across its roof, a great red ball sat on it.
static func _court(b: PlaceModels.Kit) -> void:
	var blue := Color(0.24, 0.48, 0.86)
	var ball := Color(0.93, 0.24, 0.2)
	b.slab(Vector3(1.72, 0.08, 1.34), Vector3(0, 0.04, 0), Color(0.86, 0.6, 0.34))
	for i in 9:  # (the court's boards, its lines)
		b.slab(Vector3(1.7, 0.012, 0.01), Vector3(0, 0.085, -0.6 + i * 0.15), Color(0.66, 0.42, 0.22))
	for s: float in [-1.0, 1.0]:
		var side := blue if s < 0.0 else ball
		for i in 5:
			b.slab(Vector3(0.74, 0.19, 1.04 + 0.02 * (i % 2)), Vector3(s * 0.37, 0.18 + i * 0.19, 0), side.darkened(0.1 * (i % 2)))
		b.slab(Vector3(0.05, 0.98, 1.12), Vector3(s * 0.74, 0.57, 0), CREAM)
		b.slab(Vector3(0.62, 0.05, 1.1), Vector3(s * 0.4, 0.62, 0), CREAM)
		# a target painted on each side of the door
		for k in 4:
			b.rod(0.17 - k * 0.042, 0.17 - k * 0.042, 0.03 + k * 0.008, Vector3(s * 0.48, 0.4, 0.545), CREAM if k % 2 == 0 else side.lightened(0.15), FACE, 18)
	b.slab(Vector3(1.6, 0.07, 1.2), Vector3(0, 1.08, 0), CREAM)
	_door(b, 0.56, CREAM, Color(0.2, 0.24, 0.42))
	_name(b, "DODGEBALL", Vector3(0, 0.9, 0.62), 0.94, Color(0.16, 0.18, 0.34), CREAM)
	# the net along the ridge, either side of the ball
	for s: float in [-1.0, 1.0]:
		b.rod(0.025, 0.03, 0.62, Vector3(s * 0.74, 1.4, 0), GOLD, Vector3.ZERO, 10)
		b.ball(0.045, Vector3(s * 0.74, 1.72, 0), GOLD)
		for k in 6:
			b.slab(Vector3(0.012, 0.44, 0.012), Vector3(s * (0.4 + k * 0.066), 1.42, 0), CREAM)
		for k in 5:
			b.slab(Vector3(0.4, 0.012, 0.012), Vector3(s * 0.56, 1.22 + k * 0.1, 0), CREAM)
		b.slab(Vector3(0.42, 0.04, 0.025), Vector3(s * 0.56, 1.65, 0), RED)
	# the ball: seams round it, bumps all over
	var at := Vector3(0, 1.48, -0.02)
	b.ball(0.38, at, ball)
	b.ring(0.383, 0.012, at, ball.darkened(0.45), Vector3(PI * 0.5, 0, 0.3))
	b.ring(0.383, 0.012, at, ball.darkened(0.45), Vector3(0.3, 0, 0))
	b.ring(0.383, 0.012, at, ball.darkened(0.45), Vector3(PI * 0.5, PI * 0.5, 0))
	for i in 40:
		var y := 1.0 - 2.0 * (i + 0.5) / 40.0
		var a := i * 2.39996
		var r := sqrt(1.0 - y * y)
		b.ball(0.018, at + Vector3(cos(a) * r, y, sin(a) * r) * 0.38, ball.lightened(0.25))
	for i in 7:  # (more of them racked by the door)
		var s := -1.0 if i % 2 == 0 else 1.0
		var p := Vector3(s * (0.36 + (i / 2) * 0.16), 0.16, 0.7)
		b.ball(0.085, p, [ball, blue, GOLD][i % 3])
		b.ring(0.086, 0.008, p, CREAM, Vector3(PI * 0.5, 0, 0.5))


## Hot Potato: a baked potato of a house with a lit fuse, butter melting off its top, a stove door.
static func _potato(b: PlaceModels.Kit) -> void:
	var skin := Color(0.74, 0.53, 0.3)
	b.rod(0.84, 0.86, 0.07, Vector3(0, 0.035, 0), Color(0.86, 0.88, 0.92), Vector3.ZERO, 26)  # (its plate)
	b.ring(0.82, 0.03, Vector3(0, 0.08, 0), Color(0.36, 0.56, 0.86))
	var m := SphereMesh.new()
	m.radius = 0.7
	m.height = 1.5
	m.radial_segments = 26
	m.rings = 14
	b.part(m, Vector3(0, 0.76, 0), skin)
	for s: float in [-1.0, 1.0]:  # (lumps, so it's no egg)
		b.ball(0.42, Vector3(s * 0.34, 0.56 + s * 0.1, -0.1), skin.darkened(0.05), 1.1)
		b.ball(0.32, Vector3(s * 0.3, 1.02 - s * 0.08, 0.14), skin.lightened(0.05), 1.0)
	for i in 46:  # (eyes and freckles in its skin)
		var y := 0.9 - 1.75 * (i + 0.5) / 46.0
		var a := i * 2.39996
		var r := sqrt(1.0 - y * y)
		var p := Vector3(cos(a) * r * 0.7, 0.76 + y * 0.75, sin(a) * r * 0.7)
		if p.z > 0.35 and absf(p.x) < 0.34 or p.y < 0.12:
			continue
		b.ball(0.032 + 0.016 * (i % 3), p, skin.darkened(0.3 + 0.12 * (i % 2)), 0.7)
	# split open on top: the fluff, the butter running, chives
	b.ball(0.34, Vector3(0, 1.32, 0.02), Color(1.0, 0.93, 0.68), 0.62)
	for i in 10:
		var a := TAU * i / 10.0
		b.ball(0.095, Vector3(sin(a) * 0.32, 1.33, 0.02 + cos(a) * 0.3), skin.darkened(0.16), 1.0)
		b.slab(Vector3(0.018, 0.018, 0.08), Vector3(sin(a * 1.7) * 0.2, 1.53, 0.02 + cos(a * 2.3) * 0.18), Color(0.36, 0.7, 0.28), Vector3(0, a, 0))
	b.slab(Vector3(0.24, 0.1, 0.2), Vector3(0.03, 1.56, 0.03), Color(1.0, 0.84, 0.28), Vector3(0.06, 0.4, 0.05))
	for i in 5:
		var a := i * 1.1 - 1.6
		b.ball(0.05, Vector3(sin(a) * 0.35, 1.26 - 0.05 * (i % 2), 0.02 + cos(a) * 0.35), Color(1.0, 0.8, 0.26), 1.9)
	for i in 9:  # (the fuse, curling up, its spark)
		var u := i / 8.0
		b.rod(0.024, 0.026, 0.09, Vector3(-0.12 - sin(u * 2.4) * 0.12, 1.55 + u * 0.44, -0.06), Color(0.86, 0.8, 0.7) if i % 2 == 0 else Color(0.5, 0.42, 0.36), Vector3(0, 0, cos(u * 2.4) * 0.5), 8)
	var tip := Vector3(-0.2, 2.03, -0.06)
	b.ball(0.07, tip, Color(1.0, 0.6, 0.16), 1.0, true)
	for i in 8:
		var a := TAU * i / 8.0
		b.rod(0.0, 0.02, 0.14, tip + Vector3(sin(a), cos(a), 0) * 0.12, Color(1.0, 0.86, 0.34), Vector3(0, 0, -a), 6, true)
	_door(b, 0.7, Color(0.28, 0.26, 0.32), Color(0.74, 0.2, 0.14))
	_name(b, "HOT POTATO", Vector3(0, 0.86, 0.72), 0.86, Color(0.6, 0.12, 0.12))
	# steam, a pair of oven mitts hung either side
	for s: float in [-1.0, 1.0]:
		b.ball(0.085, Vector3(s * 0.45, 0.4, 0.62), Color(0.3, 0.6, 0.86), 1.35)
		b.ball(0.036, Vector3(s * 0.45 + s * 0.085, 0.42, 0.63), Color(0.3, 0.6, 0.86), 1.4)
		b.rod(0.065, 0.07, 0.06, Vector3(s * 0.45, 0.28, 0.62), CREAM, Vector3.ZERO, 12)
		for k in 3:
			b.ball(0.04 + k * 0.012, Vector3(s * (0.28 + k * 0.03), 1.62 + k * 0.13, -0.16), Color(0.96, 0.96, 1.0), 1.1)


## Gladiator Waves: a colosseum: two storeys of arches, banners, torches, crossed swords on a shield.
static func _colosseum(b: PlaceModels.Kit) -> void:
	var stone := Color(0.9, 0.78, 0.58)
	b.slab(Vector3(1.8, 0.08, 1.36), Vector3(0, 0.04, 0), stone.darkened(0.25))
	for t in 2:
		var y0 := 0.08 + t * 0.6
		var hw := 0.78 - t * 0.05
		var hd := 0.58 - t * 0.05
		b.slab(Vector3(hw * 2.0, 0.6, hd * 2.0), Vector3(0, y0 + 0.3, 0), stone.lightened(0.04 * t))
		b.slab(Vector3(hw * 2.0 + 0.09, 0.055, hd * 2.0 + 0.09), Vector3(0, y0 + 0.6, 0), stone.darkened(0.12))
		for i in 7:
			var x := (i - 3) * 0.215 * (1.0 - t * 0.05)
			for z: float in [hd, -hd]:
				if t == 0 and z > 0.0 and absi(i - 3) < 2:
					continue
				b.slab(Vector3(0.13, 0.26, 0.03), Vector3(x, y0 + 0.24, z), Color(0.3, 0.17, 0.16))
				b.rod(0.065, 0.065, 0.03, Vector3(x, y0 + 0.37, z), Color(0.3, 0.17, 0.16), FACE, 14)
				b.rod(0.024, 0.028, 0.44, Vector3(x + 0.107, y0 + 0.28, z), stone.lightened(0.25), Vector3.ZERO, 10)
				b.slab(Vector3(0.075, 0.035, 0.06), Vector3(x + 0.107, y0 + 0.51, z), stone.lightened(0.2))
		for i in 5:
			var z := (i - 2) * 0.21
			for s: float in [1.0, -1.0]:
				b.slab(Vector3(0.03, 0.26, 0.13), Vector3(s * hw, y0 + 0.24, z), Color(0.3, 0.17, 0.16))
				b.rod(0.065, 0.065, 0.03, Vector3(s * hw, y0 + 0.37, z), Color(0.3, 0.17, 0.16), ALONG, 14)
	# the broken rim along the top, one side higher
	for i in 13:
		var x := -0.7 + i * 0.1167
		var tall := 0.1 + (0.2 if i < 5 else (0.1 if i < 7 else 0.0)) + 0.03 * (i % 2)
		b.slab(Vector3(0.105, tall, 0.09), Vector3(x, 1.3 + tall * 0.5, -0.47), stone.darkened(0.08 * (i % 2)))
		if i % 2 == 0:
			b.slab(Vector3(0.1, 0.1, 0.08), Vector3(x, 1.35, 0.48), stone.lightened(0.1))
	b.rod(0.4, 0.4, 0.02, Vector3(0, 1.31, 0), Color(0.94, 0.82, 0.54), Vector3.ZERO, 24)
	_door(b, 0.6, stone.lightened(0.25), Color(0.46, 0.16, 0.14))
	_name(b, "GLADIATOR WAVES", Vector3(0, 0.79, 0.62), 1.14, Color(0.52, 0.1, 0.14), GOLD, 0.12)
	# the shield over it, two swords behind
	var c := Vector3(0, 1.4, 0.5)
	for s: float in [-1.0, 1.0]:
		var bs := Basis(Vector3(0, 0, 1), s * 0.75)
		b.slab(Vector3(0.05, 0.62, 0.02), c + bs * Vector3(0, 0.12, 0), Color(0.82, 0.86, 0.92), Vector3(0, 0, s * 0.75))
		b.slab(Vector3(0.17, 0.035, 0.035), c + bs * Vector3(0, -0.2, 0), GOLD, Vector3(0, 0, s * 0.75))
		b.rod(0.02, 0.02, 0.12, c + bs * Vector3(0, -0.27, 0), WOOD_DARK, Vector3(0, 0, s * 0.75), 8)
		# a banner each side, and a torch
		b.slab(Vector3(0.2, 0.44, 0.02), Vector3(s * 0.53, 0.42, 0.62), RED)
		b.slab(Vector3(0.2, 0.03, 0.03), Vector3(s * 0.53, 0.65, 0.62), GOLD)
		for k in 2:
			b.slab(Vector3(0.09, 0.09, 0.02), Vector3(s * 0.53 + (k - 0.5) * 0.1, 0.2, 0.62), RED, Vector3(0, 0, PI * 0.25))
		b.sign_("star", Vector3(s * 0.53, 0.44, 0.64), 0.17)
		_torch(b, Vector3(s * 0.3, 0.36, 0.66))
		_flag(b, Vector3(s * 0.68, 1.28, -0.3), 0.7, GOLD, RED)
	b.rod(0.2, 0.2, 0.05, c + Vector3(0, 0.02, 0.02), GOLD, FACE, 22)
	b.rod(0.165, 0.165, 0.06, c + Vector3(0, 0.02, 0.022), RED, FACE, 22)
	b.ball(0.055, c + Vector3(0, 0.02, 0.06), GOLD)


## Laser Tag: a dark dome under neon hoops, targets lit up on it, a blaster on the roof.
static func _neon(b: PlaceModels.Kit) -> void:
	var wall := Color(0.2, 0.16, 0.38)
	var cyan := Color(0.3, 0.95, 1.0)
	var pink := Color(1.0, 0.3, 0.72)
	var lime := Color(0.62, 1.0, 0.3)
	b.rod(0.82, 0.86, 0.1, Vector3(0, 0.05, 0), DARK, Vector3.ZERO, 8)
	b.rod(0.72, 0.78, 0.72, Vector3(0, 0.44, 0), wall, Vector3(0, PI / 8.0, 0), 8)
	for i in 8:  # (eight sides, a strip of light up each corner, vents between)
		var a := TAU * (i + 0.5) / 8.0
		b.rod(0.02, 0.02, 0.7, Vector3(sin(a) * 0.77, 0.45, cos(a) * 0.77), cyan if i % 2 == 0 else pink, Vector3(0, a, 0), 8, true)
		var c := TAU * i / 8.0
		if i != 0:
			for k in 3:
				b.slab(Vector3(0.3, 0.035, 0.03), Vector3(sin(c) * 0.71, 0.24 + k * 0.08, cos(c) * 0.71), wall.lightened(0.25), Vector3(0, c, 0))
			b.rod(0.09, 0.09, 0.03, Vector3(sin(c) * 0.71, 0.58, cos(c) * 0.71), lime if i % 2 == 0 else pink, Vector3(PI * 0.5, c, 0), 16, true)
			b.rod(0.06, 0.06, 0.04, Vector3(sin(c) * 0.71, 0.58, cos(c) * 0.71), wall.darkened(0.3), Vector3(PI * 0.5, c, 0), 16)
			b.rod(0.03, 0.03, 0.05, Vector3(sin(c) * 0.71, 0.58, cos(c) * 0.71), lime if i % 2 == 0 else pink, Vector3(PI * 0.5, c, 0), 12, true)
	b.rod(0.78, 0.78, 0.06, Vector3(0, 0.83, 0), wall.lightened(0.2), Vector3(0, PI / 8.0, 0), 8)
	b.ball(0.66, Vector3(0, 0.84, 0), wall.darkened(0.15), 0.82)
	for i in 4:  # (hoops over the dome)
		b.ring(0.665 - i * 0.012, 0.014, Vector3(0, 0.84 + 0.02 * i, 0), [cyan, pink, lime, pink][i], Vector3(PI * 0.5, PI * i / 4.0, 0), true)
	for i in 3:
		var y := 0.2 + i * 0.14
		b.ring(sqrt(maxf(0.66 * 0.66 - y * y * 1.45, 0.01)) + 0.01, 0.01, Vector3(0, 0.84 + y, 0), cyan, Vector3.ZERO, true)
	_door(b, 0.74, Color(0.12, 0.1, 0.24), Color(0.14, 0.4, 0.56))
	_name(b, "LASER TAG", Vector3(0, 0.86, 0.74), 0.86, Color(0.08, 0.06, 0.18), pink, 0.14, cyan)
	# the blaster, on its stand, its beam
	b.rod(0.06, 0.12, 0.18, Vector3(0, 1.45, 0), DARK, Vector3.ZERO, 12)
	b.slab(Vector3(0.56, 0.17, 0.16), Vector3(0.02, 1.62, 0), Color(0.92, 0.92, 0.98), Vector3(0, 0, 0.18))
	b.slab(Vector3(0.12, 0.2, 0.12), Vector3(-0.17, 1.47, 0), Color(0.3, 0.3, 0.42), Vector3(0, 0, -0.15))
	b.rod(0.055, 0.075, 0.26, Vector3(0.4, 1.69, 0), pink, Vector3(0, 0, -PI * 0.5 + 0.18), 14)
	b.slab(Vector3(0.3, 0.05, 0.18), Vector3(0.0, 1.62, 0), cyan, Vector3(0, 0, 0.18), true)
	for k in 3:
		b.ring(0.075 + k * 0.006, 0.012, Vector3(0.32 + k * 0.07, 1.675 + k * 0.013, 0), lime, Vector3(0, 0, PI * 0.5 + 0.18), true)
	b.ball(0.055, Vector3(0.55, 1.715, 0), lime, 1.0, true)
	b.sign_("sparkle", Vector3(0.68, 1.76, 0.02), 0.26)
	for s: float in [-1.0, 1.0]:  # (vests' lamps on posts by the door)
		b.rod(0.025, 0.035, 0.42, Vector3(s * 0.46, 0.21, 0.76), DARK, Vector3.ZERO, 8)
		b.ball(0.06, Vector3(s * 0.46, 0.46, 0.76), cyan if s < 0.0 else pink, 1.0, true)


## Race: a pit garage behind a starting gate: checks, five red lights, tyres, a cup on the roof.
static func _gate(b: PlaceModels.Kit) -> void:
	var red := Color(0.88, 0.2, 0.18)
	var white := Color(0.97, 0.96, 0.92)
	b.slab(Vector3(1.8, 0.07, 1.4), Vector3(0, 0.035, 0), Color(0.36, 0.36, 0.42))
	for i in 12:  # (the line across the road)
		for j in 2:
			b.slab(Vector3(0.14, 0.012, 0.07), Vector3(-0.77 + i * 0.14, 0.076, 0.58 + j * 0.07), white if (i + j) % 2 == 0 else DARK)
	b.slab(Vector3(1.4, 1.0, 1.0), Vector3(0, 0.57, -0.08), red)
	for x: float in [-0.71, 0.71]:
		for i in 6:
			b.slab(Vector3(0.03, 0.9, 0.05), Vector3(x, 0.56, -0.5 + i * 0.17), red.darkened(0.25))
		b.slab(Vector3(0.035, 0.2, 0.98), Vector3(x, 0.62, -0.08), white)
	for i in 10:
		b.slab(Vector3(0.1, 0.05, 0.03), Vector3(-0.63 + i * 0.14, 0.98, -0.59), white if i % 2 == 0 else DARK)
		b.slab(Vector3(0.1, 0.05, 0.03), Vector3(-0.63 + i * 0.14, 0.93, -0.59), DARK if i % 2 == 0 else white)
	b.slab(Vector3(1.5, 0.07, 1.1), Vector3(0, 1.09, -0.08), Color(0.3, 0.3, 0.36))
	for i in 7:
		b.slab(Vector3(1.46, 0.03, 0.04), Vector3(0, 1.135, -0.5 + i * 0.14), Color(0.42, 0.42, 0.5))
	for s: float in [-1.0, 1.0]:  # (the shutters, a number each, the gate's posts, tyres)
		b.slab(Vector3(0.36, 0.56, 0.03), Vector3(s * 0.45, 0.38, 0.435), Color(0.8, 0.82, 0.88))
		for i in 7:
			b.slab(Vector3(0.36, 0.014, 0.04), Vector3(s * 0.45, 0.14 + i * 0.08, 0.437), Color(0.55, 0.58, 0.66))
		b.rod(0.11, 0.11, 0.045, Vector3(s * 0.45, 0.42, 0.44), white, FACE, 18)
		b.words("1" if s < 0.0 else "2", Vector3(s * 0.45, 0.42, 0.466), 0.16, Color(1.0, 0.86, 0.3))
		for k in 10:
			b.slab(Vector3(0.11, 0.128, 0.11), Vector3(s * 0.8, 0.12 + k * 0.128, 0.42), red if k % 2 == 0 else white)
		for k in 4:
			b.ring(0.075, 0.035, Vector3(s * 0.8, 0.11 + k * 0.068, 0.64), DARK if k % 2 == 0 else white)
		_flag(b, Vector3(s * 0.8, 1.6, 0.42), 0.5, DARK, white, true)
	# the gantry over it
	b.slab(Vector3(1.7, 0.38, 0.13), Vector3(0, 1.4, 0.42), DARK)
	for i in 17:
		for j in 2:
			b.slab(Vector3(0.1, 0.05, 0.02), Vector3(-0.8 + i * 0.1, 1.56 - j * 0.05, 0.49), white if (i + j) % 2 == 0 else DARK.lightened(0.05))
	b.words("RACE", Vector3(0, 1.36, 0.495), 0.24)
	for i in 5:
		var x := (i - 2) * 0.12
		b.rod(0.048, 0.048, 0.05, Vector3(x, 1.12, 0.46), DARK, FACE, 14)
		b.rod(0.034, 0.034, 0.06, Vector3(x, 1.12, 0.462), Color(1.0, 0.24, 0.16) if i < 3 else Color(0.35, 1.0, 0.4), FACE, 14, true)
	b.bulb_row(Vector3(-0.8, 1.24, 0.49), Vector3(0.8, 1.24, 0.49), 15, 0.02)
	_door(b, 0.44, white, Color(0.22, 0.24, 0.34))
	# the winner's cup
	b.slab(Vector3(0.24, 0.1, 0.24), Vector3(0, 1.18, -0.2), DARK)
	b.rod(0.03, 0.09, 0.14, Vector3(0, 1.3, -0.2), GOLD, Vector3.ZERO, 14)
	b.rod(0.17, 0.05, 0.26, Vector3(0, 1.5, -0.2), GOLD, Vector3.ZERO, 18)
	b.rod(0.18, 0.18, 0.03, Vector3(0, 1.64, -0.2), GOLD.lightened(0.2), Vector3.ZERO, 18)
	for s: float in [-1.0, 1.0]:
		b.ring(0.075, 0.018, Vector3(s * 0.19, 1.52, -0.2), GOLD, FACE)
	b.sign_("star", Vector3(0, 1.8, -0.18), 0.26)


## Rugby: a clubhouse, half red and half blue, its posts standing over it, the ball between them.
static func _clubhouse(b: PlaceModels.Kit) -> void:
	var red := Color(0.88, 0.24, 0.24)
	var blue := Color(0.22, 0.4, 0.84)
	var turf := Color(0.36, 0.66, 0.3)
	b.slab(Vector3(1.76, 0.08, 1.38), Vector3(0, 0.04, 0), turf)
	for i in 6:
		b.slab(Vector3(0.14, 0.012, 1.38), Vector3(-0.75 + i * 0.3, 0.083, 0), turf.lightened(0.12))
	for s: float in [-1.0, 1.0]:
		var side := red if s < 0.0 else blue
		for i in 6:
			b.slab(Vector3(0.75, 0.155, 1.02 + 0.025 * (i % 2)), Vector3(s * 0.375, 0.16 + i * 0.155, -0.02), side.darkened(0.12 * (i % 2)))
		b.slab(Vector3(0.07, 0.94, 0.07), Vector3(s * 0.74, 0.55, 0.5), CREAM)
		b.slab(Vector3(0.07, 0.94, 0.07), Vector3(s * 0.74, 0.55, -0.52), CREAM)
		# a window, a shirt hung in it
		b.slab(Vector3(0.32, 0.36, 0.03), Vector3(s * 0.48, 0.5, 0.52), CREAM)
		b.slab(Vector3(0.26, 0.3, 0.035), Vector3(s * 0.48, 0.5, 0.524), Color(1.0, 0.86, 0.56), Vector3.ZERO, true)
		b.slab(Vector3(0.12, 0.17, 0.03), Vector3(s * 0.48, 0.47, 0.545), side)
		for k: float in [-1.0, 1.0]:
			b.slab(Vector3(0.08, 0.05, 0.03), Vector3(s * 0.48 + k * 0.075, 0.53, 0.545), side, Vector3(0, 0, k * -0.5))
		b.slab(Vector3(0.12, 0.03, 0.035), Vector3(s * 0.48, 0.46, 0.546), CREAM)
		# the benches along the roof, step by step
		for k in 3:
			b.slab(Vector3(0.52, 0.05, 0.1), Vector3(s * 0.46, 1.15 + k * 0.07, 0.1 - k * 0.17), side.lightened(0.2))
			b.slab(Vector3(0.5, 0.05 + k * 0.07, 0.05), Vector3(s * 0.46, 1.1 + k * 0.035, 0.1 - k * 0.17), WOOD_DARK)
		_flag(b, Vector3(s * 0.74, 1.08, 0.46), 0.5, CREAM, side)
	b.slab(Vector3(1.64, 0.07, 1.18), Vector3(0, 1.08, -0.02), CREAM)
	_door(b, 0.54, CREAM, Color(0.3, 0.2, 0.14))
	_name(b, "RUGBY", Vector3(0, 0.9, 0.57), 0.62, Color(0.14, 0.3, 0.18), CREAM, 0.16)
	# the posts
	for s: float in [-1.0, 1.0]:
		b.rod(0.025, 0.03, 1.3, Vector3(s * 0.34, 1.72, -0.42), CREAM, Vector3.ZERO, 10)
		b.rod(0.055, 0.06, 0.24, Vector3(s * 0.34, 1.22, -0.42), red if s < 0.0 else blue, Vector3.ZERO, 12)
	b.rod(0.022, 0.022, 0.68, Vector3(0, 1.66, -0.42), CREAM, ALONG, 10)
	# the ball on its tee: laced, banded
	var at := Vector3(0, 1.4, 0.04)
	b.rod(0.09, 0.14, 0.1, Vector3(0, 1.16, 0.04), Color(1.0, 0.6, 0.2), Vector3.ZERO, 14)
	var tilt := 0.22
	var bs := Basis(Vector3(0, 0, 1), tilt)
	for i in 13:  # (a long ball: a stack of discs along it)
		var u := (i - 6) / 6.5
		var r := 0.21 * pow(1.0 - u * u, 0.62)
		var r2 := 0.21 * pow(maxf(1.0 - pow((i - 5.2) / 6.5, 2.0), 0.0), 0.62)
		var col := Color(0.72, 0.38, 0.2) if absi(i - 6) < 4 else (CREAM if absi(i - 6) == 4 else Color(0.6, 0.3, 0.16))
		b.rod(r, maxf(r2, 0.02), 0.064, at + bs * Vector3(u * 0.4, 0, 0), col, Vector3(0, 0, tilt + PI * 0.5), 16)
	for i in 5:
		b.slab(Vector3(0.02, 0.02, 0.09), at + bs * Vector3((i - 2) * 0.05, 0.205, 0.03), CREAM, Vector3(0.2, 0, tilt))
	b.slab(Vector3(0.26, 0.02, 0.016), at + bs * Vector3(0, 0.21, 0.03), CREAM, Vector3(0, 0, tilt))


## Paint Party: a white workshop covered in splats, a tin of paint tipped over its roof, a brush as big as you.
static func _paint_shop(b: PlaceModels.Kit) -> void:
	var cols := [Color(0.95, 0.26, 0.4), Color(0.2, 0.62, 0.95), Color(1.0, 0.8, 0.2), Color(0.36, 0.8, 0.36), Color(0.7, 0.36, 0.92), Color(1.0, 0.52, 0.16)]
	b.slab(Vector3(1.7, 0.08, 1.32), Vector3(0, 0.04, 0), Color(0.72, 0.7, 0.74))
	b.slab(Vector3(1.42, 0.98, 1.08), Vector3(0, 0.57, 0), Color(0.97, 0.94, 0.88))
	for x: float in [-0.71, 0.71]:
		for z: float in [-0.54, 0.54]:
			b.slab(Vector3(0.09, 1.0, 0.09), Vector3(x, 0.57, z), WOOD)
	b.slab(Vector3(1.56, 0.08, 1.2), Vector3(0, 1.08, 0), WOOD_DARK)
	for i in 26:  # (splats: a blot, drops round it, a run down from it)
		var face := i % 4
		var u := b.rng.randf() * 1.7 - 0.85
		var y := 0.22 + b.rng.randf() * 0.7
		if face == 0 and absf(u) < 0.36:
			u = 0.5 * signf(u) + u * 0.3
		var at := Vector3(u * 0.66, y, 0.545)
		var rot := FACE
		var way := Vector3(1, 0, 0)
		if face == 1:
			at = Vector3(u * 0.66, y, -0.545)
		elif face >= 2:
			at = Vector3(0.715 if face == 2 else -0.715, y, u * 0.5)
			rot = ALONG
			way = Vector3(0, 0, 1)
		var col: Color = cols[i % 6]
		var r := 0.06 + b.rng.randf() * 0.06
		b.rod(r, r, 0.02 + 0.002 * (i % 5), at, col, rot, 12)
		for k in 6:
			var a := TAU * k / 6.0 + b.rng.randf()
			var d := r * (1.0 + b.rng.randf() * 0.7)
			b.rod(r * 0.3, r * 0.3, 0.02 + 0.002 * (i % 5), at + way * cos(a) * d + Vector3(0, sin(a) * d, 0), col, rot, 8)
		b.slab(Vector3(0.026, 0.12, 0.026), at - Vector3(0, r + 0.03, 0), col)
	_door(b, 0.57, cols[1], cols[4])
	_name(b, "PAINT PARTY", Vector3(0, 0.9, 0.62), 0.94, Color(0.24, 0.2, 0.36), cols[2])
	# drips off the eaves, every colour
	for i in 15:
		var x := -0.72 + i * 0.103
		var l := 0.05 + b.rng.randf() * 0.12
		if absf(x) > 0.5 or l < 0.08:
			b.rod(0.034, 0.03, l, Vector3(x, 1.05 - l * 0.5, 0.605), cols[i % 6], Vector3.ZERO, 8)
			b.ball(0.036, Vector3(x, 1.05 - l, 0.605), cols[i % 6], 1.2)
	# the tin: label, rim, handle; paint slopping over its lip
	b.rod(0.4, 0.38, 0.6, Vector3(0, 1.42, -0.02), Color(0.78, 0.8, 0.86), Vector3.ZERO, 24)
	b.rod(0.408, 0.4, 0.3, Vector3(0, 1.4, -0.02), cols[0], Vector3.ZERO, 24)
	b.sign_("star", Vector3(0, 1.4, 0.4), 0.26)
	b.ring(0.4, 0.028, Vector3(0, 1.72, -0.02), Color(0.88, 0.9, 0.95))
	b.ring(0.39, 0.022, Vector3(0, 1.13, -0.02), Color(0.66, 0.68, 0.76))
	b.rod(0.37, 0.37, 0.04, Vector3(0, 1.72, -0.02), cols[1], Vector3.ZERO, 24)
	for i in 9:
		var a := i * 0.7 - 0.4
		var l := 0.12 + 0.11 * (i % 3)
		b.rod(0.05, 0.042, l, Vector3(sin(a) * 0.42, 1.73 - l * 0.5, -0.02 + cos(a) * 0.42), cols[1], Vector3.ZERO, 8)
		b.ball(0.052, Vector3(sin(a) * 0.42, 1.73 - l, -0.02 + cos(a) * 0.42), cols[1], 1.2)
	# the brush stood in it
	b.rod(0.04, 0.05, 0.42, Vector3(0.12, 1.92, -0.06), WOOD, Vector3(0, 0, -0.3), 12)
	b.slab(Vector3(0.22, 0.09, 0.08), Vector3(0.19, 2.13, -0.06), Color(0.82, 0.84, 0.9), Vector3(0, 0, -0.3))
	b.slab(Vector3(0.2, 0.17, 0.07), Vector3(0.226, 2.245, -0.06), Color(0.95, 0.86, 0.62), Vector3(0, 0, -0.3))
	b.slab(Vector3(0.205, 0.08, 0.078), Vector3(0.246, 2.31, -0.06), cols[2], Vector3(0, 0, -0.3))
	for s: float in [-1.0, 1.0]:  # (little tins by the door)
		for k in 2:
			var p := Vector3(s * (0.42 + k * 0.2), 0.16, 0.7 - k * 0.03)
			b.rod(0.08, 0.075, 0.16, p, Color(0.8, 0.82, 0.88), Vector3.ZERO, 14)
			b.rod(0.082, 0.08, 0.08, p, cols[(k + int(s + 1.0)) % 6], Vector3.ZERO, 14)
			b.rod(0.07, 0.07, 0.02, p + Vector3(0, 0.08, 0), cols[(k + int(s + 1.0)) % 6].lightened(0.15), Vector3.ZERO, 14)


## Crumble Tumble: a stepped tower of tiles coming apart, bits of it hanging in the air.
static func _crumble(b: PlaceModels.Kit) -> void:
	var tile := Color(0.72, 0.58, 0.46)
	var teal := Color(0.42, 0.74, 0.68)
	b.slab(Vector3(1.7, 0.06, 1.34), Vector3(0, 0.03, 0), Color(0.5, 0.42, 0.38))
	var tiers := [[0.72, 0.58, 0.06, 0.62], [0.5, 0.46, 0.62, 1.16], [0.34, 0.33, 1.16, 1.58]]
	for t in tiers.size():
		var r: Array = tiers[t]
		var hx: float = r[0]
		var hz: float = r[1]
		b.slab(Vector3(hx * 2.0 - 0.12, r[3] - r[2], hz * 2.0 - 0.12), Vector3(0, (r[2] + r[3]) * 0.5, 0), tile.darkened(0.45))
		var nx := int(round(hx * 2.0 / 0.24))
		var nz := int(round(hz * 2.0 / 0.24))
		var rows := int(round((r[3] - r[2]) / 0.19))
		for j in rows:  # (blocks, each a little out of true; here and there one gone)
			var y: float = lerpf(r[2], r[3], (j + 0.5) / rows)
			for i in nx:
				for s: float in [1.0, -1.0]:
					if b.rng.randf() < 0.1 or (t == 0 and s > 0.0 and absf(i - (nx - 1) * 0.5) < 1.0):
						continue
					b.slab(Vector3(hx * 2.0 / nx - 0.02, 0.17, 0.12), Vector3(-hx + (i + 0.5) * hx * 2.0 / nx, y, s * (hz - 0.04 + b.rng.randf() * 0.03)),
						(teal if (i + j) % 4 == 0 else tile).darkened(b.rng.randf() * 0.22), Vector3(0, b.rng.randf() * 0.12 - 0.06, b.rng.randf() * 0.1 - 0.05))
			for i in nz:
				for s: float in [1.0, -1.0]:
					if b.rng.randf() < 0.1:
						continue
					b.slab(Vector3(0.12, 0.17, hz * 2.0 / nz - 0.02), Vector3(s * (hx - 0.04 + b.rng.randf() * 0.03), y, -hz + (i + 0.5) * hz * 2.0 / nz),
						(teal if (i + j) % 4 == 1 else tile).darkened(b.rng.randf() * 0.22), Vector3(b.rng.randf() * 0.1 - 0.05, b.rng.randf() * 0.12 - 0.06, 0))
		b.slab(Vector3(hx * 2.0 - 0.04, 0.04, hz * 2.0 - 0.04), Vector3(0, r[3], 0), tile.lightened(0.12))
		for i in 4:  # (cracks running over each step)
			var a := i * 1.7 + t
			b.slab(Vector3(0.018, 0.012, hz * 0.7), Vector3(sin(a) * hx * 0.7, float(r[3]) + 0.022, cos(a) * hz * 0.6), DARK, Vector3(0, a, 0))
	_door(b, 0.6, tile.lightened(0.25), Color(0.24, 0.42, 0.4))
	_name(b, "CRUMBLE TUMBLE", Vector3(0, 0.84, 0.56), 1.02, Color(0.3, 0.2, 0.18), teal, 0.115)
	# pieces falling off it, and the heap at its foot
	for i in 12:
		var a := i * 2.4 + 0.5
		var up := 0.75 + (i % 5) * 0.24
		var r := 0.86 - up * 0.24
		b.slab(Vector3(0.12, 0.1, 0.12) * (0.7 + b.rng.randf() * 0.5), Vector3(sin(a) * r, up, cos(a) * r * 0.86), (teal if i % 3 == 0 else tile).darkened(b.rng.randf() * 0.2),
			Vector3(b.rng.randf() * 2.0, b.rng.randf() * 2.0, b.rng.randf() * 2.0))
	for i in 18:
		var s := -1.0 if i % 2 == 0 else 1.0
		b.slab(Vector3(0.11, 0.09, 0.1) * (0.6 + b.rng.randf() * 0.7), Vector3(s * (0.34 + b.rng.randf() * 0.46), 0.1 + b.rng.randf() * 0.05, 0.64 + b.rng.randf() * 0.06), (teal if i % 4 == 0 else tile).darkened(b.rng.randf() * 0.25),
			Vector3(b.rng.randf(), b.rng.randf() * 3.0, b.rng.randf()))
	# one last whole tile on top, a boot print on it, a warning sign
	b.slab(Vector3(0.5, 0.07, 0.46), Vector3(0, 1.66, 0), teal, Vector3(0.08, 0.2, 0.1))
	b.rod(0.018, 0.02, 0.34, Vector3(0, 1.84, 0), WOOD_DARK, Vector3(0, 0, 0.08), 6)
	b.slab(Vector3(0.28, 0.28, 0.03), Vector3(-0.015, 2.02, 0.01), Color(1.0, 0.78, 0.14), Vector3(0, 0, PI * 0.25 + 0.08))
	b.slab(Vector3(0.04, 0.14, 0.04), Vector3(-0.015, 2.05, 0.012), DARK, Vector3(0, 0, 0.08))
	b.ball(0.026, Vector3(-0.012, 1.94, 0.03), DARK)


## Battle: a castle keep with a boxing ring on its roof, a glove and an item box over the ropes.
static func _ring(b: PlaceModels.Kit) -> void:
	var stone := Color(0.62, 0.6, 0.7)
	b.slab(Vector3(1.76, 0.08, 1.38), Vector3(0, 0.04, 0), stone.darkened(0.3))
	b.slab(Vector3(1.44, 1.0, 1.04), Vector3(0, 0.56, 0), stone)
	for j in 6:  # (its courses of stone)
		for i in 9:
			var x := -0.66 + i * 0.165 + (0.05 if j % 2 == 0 else -0.03)
			for z: float in [0.525, -0.525]:
				if z > 0.0 and absf(x) < 0.26 and j < 4:
					continue
				b.slab(Vector3(0.145, 0.135, 0.03), Vector3(clampf(x, -0.66, 0.66), 0.17 + j * 0.155, z), stone.lightened(0.14).lerp(stone.darkened(0.1), b.rng.randf()))
		for i in 6:
			for x: float in [0.725, -0.725]:
				b.slab(Vector3(0.03, 0.135, 0.15), Vector3(x, 0.17 + j * 0.155, -0.42 + i * 0.168), stone.lightened(0.14).lerp(stone.darkened(0.1), b.rng.randf()))
	for x: float in [-0.74, 0.74]:  # (a turret at each corner, holding up the ropes)
		for z: float in [-0.54, 0.54]:
			var red := (x < 0.0) == (z > 0.0)
			b.rod(0.1, 0.115, 1.12, Vector3(x, 0.6, z), stone.darkened(0.12), Vector3.ZERO, 12)
			b.rod(0.13, 0.1, 0.09, Vector3(x, 1.16, z), stone.lightened(0.1), Vector3.ZERO, 12)
			b.rod(0.045, 0.05, 0.5, Vector3(x, 1.44, z), RED if red else Color(0.24, 0.42, 0.86), Vector3.ZERO, 10)
			b.ball(0.06, Vector3(x, 1.72, z), GOLD)
	b.slab(Vector3(1.5, 0.06, 1.1), Vector3(0, 1.1, 0), Color(0.93, 0.92, 0.96))
	b.rod(0.3, 0.3, 0.012, Vector3(0, 1.137, 0), Color(0.24, 0.42, 0.86), Vector3.ZERO, 22)
	b.rod(0.24, 0.24, 0.016, Vector3(0, 1.138, 0), Color(0.93, 0.92, 0.96), Vector3.ZERO, 22)
	for k in 3:  # (the ropes)
		var col: Color = [RED, CREAM, Color(0.24, 0.42, 0.86)][k]
		var y := 1.3 + k * 0.13
		for z: float in [-0.54, 0.54]:
			b.rod(0.018, 0.018, 1.48, Vector3(0, y, z), col, ALONG, 8)
		for x: float in [-0.74, 0.74]:
			b.rod(0.018, 0.018, 1.08, Vector3(x, y, 0), col, FACE, 8)
	_door(b, 0.56, stone.lightened(0.3), Color(0.5, 0.16, 0.2))
	_name(b, "BATTLE", Vector3(0, 0.92, 0.6), 0.66, Color(0.5, 0.1, 0.16), GOLD, 0.16)
	for s: float in [-1.0, 1.0]:  # (shields either side of the door)
		var col := RED if s < 0.0 else Color(0.24, 0.42, 0.86)
		b.rod(0.15, 0.15, 0.04, Vector3(s * 0.48, 0.42, 0.56), GOLD, FACE, 20)
		b.rod(0.12, 0.12, 0.05, Vector3(s * 0.48, 0.42, 0.562), col, FACE, 20)
		b.sign_("star" if s < 0.0 else "crown", Vector3(s * 0.48, 0.42, 0.592), 0.17)
	# in the ring: a great glove on a spring, an item box
	for i in 5:
		b.ring(0.07, 0.014, Vector3(-0.28, 1.17 + i * 0.05, -0.06), Color(0.8, 0.84, 0.92))
	b.ball(0.19, Vector3(-0.28, 1.62, -0.04), RED, 1.1)
	b.ball(0.09, Vector3(-0.12, 1.6, 0.06), RED.lightened(0.08), 1.2)
	b.rod(0.13, 0.12, 0.12, Vector3(-0.28, 1.44, -0.05), CREAM, Vector3.ZERO, 16)
	b.slab(Vector3(0.3, 0.3, 0.3), Vector3(0.3, 1.34, -0.04), GOLD, Vector3(0, 0.35, 0))
	b.slab(Vector3(0.32, 0.05, 0.32), Vector3(0.3, 1.48, -0.04), GOLD.darkened(0.25), Vector3(0, 0.35, 0))
	b.slab(Vector3(0.32, 0.05, 0.32), Vector3(0.3, 1.2, -0.04), GOLD.darkened(0.25), Vector3(0, 0.35, 0))
	b.sign_("question", Vector3(0.3, 1.34, -0.04) + Basis(Vector3.UP, 0.35) * Vector3(0, 0, 0.165), 0.24, 0.35)
	b.sign_("sparkle", Vector3(-0.05, 1.9, 0.0), 0.26)
