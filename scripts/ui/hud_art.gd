class_name HudArt

## The HUD's own pictures drawn smooth at a high resolution (a coin, a heart), for the HUD set to 3D: they stay
## sharp beside the 3D figures, where the little pixel icons blur when scaled up. Drawn once from shapes
## (supersampled, shaded like the toon models: a lit face, a darker rim, a highlight, the ink outline).

const PX := 96
const SS := 3  # samples per pixel, each way
const INK := Color(0.08, 0.06, 0.11)

static var _coin: Texture2D
static var _heart: Texture2D


static func coin() -> Texture2D:
	if _coin == null:
		_coin = ready_made("coin", paint_coin)
	return _coin


static func heart() -> Texture2D:
	if _heart == null:
		_heart = ready_made("heart", paint_heart)
	return _heart


## Every pixel the average of SS x SS samples of `shade` (u, v in -1..1, y down -> Color).
static func _paint(shade: Callable) -> Image:
	var img := Image.create(PX, PX, false, Image.FORMAT_RGBA8)
	for y in PX:
		for x in PX:
			var acc := Color(0, 0, 0, 0)
			for sy in SS:
				for sx in SS:
					var u := ((x + (sx + 0.5) / SS) / PX) * 2.0 - 1.0
					var v := ((y + (sy + 0.5) / SS) / PX) * 2.0 - 1.0
					var c: Color = shade.call(u, v)
					acc += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			acc /= float(SS * SS)
			if acc.a > 0.0:
				img.set_pixel(x, y, Color(acc.r / acc.a, acc.g / acc.a, acc.b / acc.a, acc.a))
	img.generate_mipmaps()  # (shown small: drawn with mipmaps, see smooth())
	return img


static func paint_coin() -> Image:
	return _paint(_coin_at)


static func paint_heart() -> Image:
	return _paint(_heart_at)


static func paint_tier(n: int) -> Image:
	return _paint(_coin_tinted.bind(Color(0.8, 0.84, 0.92) if n == 2 else Color(0.84, 0.5, 0.24)))


## Where these pictures are kept painted (tools/bake_hud_pics.tscn writes them, tests/sim_test checks they match).
const BAKED := "res://assets/hud_pics/%s.res"


## A picture painted in script, from its ready-painted file: painting them held a phone up for seconds as its first
## round began. (No file: painted now.)
static func ready_made(id: String, paint: Callable) -> Texture2D:
	var path := BAKED % id
	var img: Image = load(path) as Image if ResourceLoader.exists(path) else null
	return ImageTexture.create_from_image(img if img != null else paint.call() as Image)


## Every ready-painted picture: its name -> what paints it.
static func all_painted() -> Dictionary:
	return {"coin": paint_coin, "heart": paint_heart, "coin_2": paint_tier.bind(2), "coin_3": paint_tier.bind(3),
		"bag": HudGlint.paint_bag, "plus": HudGlint.paint_plus, "person": HudGlint.paint_person}


## A HUD picture of these: filtered smooth (the game's default is nearest, for its pixel art).
static func smooth(c: CanvasItem) -> void:
	if Styles.of("hud") == "3d":  # (else it shows the pixel sprites, which stay nearest)
		c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## A gold coin seen face-on, a little turned: the ink edge, a darker rim, a raised face with a star.
## The coin in silver (2) or bronze (3), as coin() is gold (1).
static func coin_tier(n: int) -> Texture2D:
	if n <= 1:
		return coin()
	if not _tiers.has(n):
		_tiers[n] = ready_made("coin_%d" % n, paint_tier.bind(n))
	return _tiers[n]


static var _tiers := {}


static func _coin_at(u: float, v: float) -> Color:
	return _coin_tinted(u, v, Color(1.0, 0.78, 0.18))


static func _coin_tinted(u: float, v: float, gold: Color) -> Color:
	var p := Vector2(u / 0.8, v / 0.92)  # (a touch narrower: turned to the light)
	var r := p.length()
	if r > 1.0:
		return Color(0, 0, 0, 0)
	if r > 0.9:
		return INK
	var lit := clampf(0.55 - p.x * 0.35 - p.y * 0.45, 0.0, 1.0)  # (lit from the top left)
	var c: Color
	if r > 0.72:  # the rim: rounded, its own light
		var k := (r - 0.72) / 0.18
		c = gold.darkened(0.35).lerp(gold.lightened(0.25), clampf(lit * (1.0 - absf(k - 0.4) * 1.4), 0.0, 1.0))
	else:
		c = gold.darkened(0.12).lerp(gold.lightened(0.18), lit)
		if absf(r - 0.7) < 0.035:  # the face's edge
			c = gold.darkened(0.45)
		if _star(p / 0.5):
			c = gold.lightened(0.35) if p.y < 0.05 else gold.lightened(0.15)
	var shine := Vector2(p.x + 0.38, p.y + 0.42).length()  # a highlight up on the left
	if shine < 0.14:
		c = c.lerp(Color.WHITE, 0.8 * (1.0 - shine / 0.14))
	return c


static func _star(p: Vector2) -> bool:
	var a := atan2(p.x, -p.y)
	var r := p.length()
	var spoke := cos(a * 5.0) * 0.5 + 0.5  # 1 at a point, 0 between
	return r < lerpf(0.42, 0.95, pow(spoke, 2.0))


## A heart in greys (tinted to its player's colour where it's shown: self_modulate), rounded lobes, a darker
## rim, a lit middle, a highlight, the ink outline.
static func _heart_at(u: float, v: float) -> Color:
	if _rings.is_empty():
		var body := PackedVector2Array()
		for k in 96:  # the classic heart curve, filling -1..1 (y down)
			var t := TAU * k / 96.0
			var x := 16.0 * pow(sin(t), 3.0)
			var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
			body.append(Vector2(x, -y - 2.5) / 19.0)
		_rings = [Geometry2D.offset_polygon(body, 0.085)[0], body, Geometry2D.offset_polygon(body, -0.13)[0]]
	var p := Vector2(u, v)
	if not Geometry2D.is_point_in_polygon(p, _rings[0]):
		return Color(0, 0, 0, 0)
	if not Geometry2D.is_point_in_polygon(p, _rings[1]):
		return INK
	var green := Color(0.86, 0.86, 0.86)
	var lit := clampf(0.55 - u * 0.4 - v * 0.55, 0.0, 1.0)
	var c := green.darkened(0.35)
	if Geometry2D.is_point_in_polygon(p, _rings[2]):
		c = green.darkened(0.08).lerp(green.lightened(0.3), lit)
	var shine := Vector2((u + 0.42) * 1.0, (v + 0.3) * 1.4).length()
	if shine < 0.15:
		c = c.lerp(Color.WHITE, 0.85 * (1.0 - shine / 0.15))
	return c


static var _rings: Array = []
