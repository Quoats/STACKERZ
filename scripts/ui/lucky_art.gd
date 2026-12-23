class_name LuckyArt

## The drawn symbols of Lucky Slots, the item stands and the 1-UP house (assets/gen/lucky.png: tools/make_lucky_art.py),
## and the smooth bold lettering their screens and every sign on the islands use. Presentation only.

const PATH := "res://assets/gen/lucky.png"
const CELL := 192
const COLS := 6
const ROWS := 4
const CELLS := {"cherry": 0, "lemon": 1, "grapes": 2, "bell": 3, "clover": 4, "horseshoe": 5, "star": 6, "diamond": 7, "seven": 8,
	"coin": 9, "coins": 10, "heart": 11, "heart2": 12, "heart3": 13, "question": 14, "card": 15, "chest": 16, "chest_open": 17,
	"crown": 18, "sparkle": 19}

static var _font: Font
static var _tex: Texture2D


static func clear_cache() -> void:
	_font = null
	_tex = null


static func sheet() -> Texture2D:
	if _tex == null:
		_tex = load(PATH) as Texture2D
	return _tex


## Where `symbol` is on the sheet, in pixels.
static func region(symbol: String) -> Rect2:
	var i := int(CELLS.get(symbol, CELLS.question))
	return Rect2(i % COLS * CELL, i / COLS * CELL, CELL, CELL)


## ...and in texture coordinates.
static func uv(symbol: String) -> Rect2:
	var r := region(symbol)
	return Rect2(r.position / Vector2(COLS * CELL, ROWS * CELL), r.size / Vector2(COLS * CELL, ROWS * CELL))


static func draw(ci: CanvasItem, symbol: String, box: Rect2, tint := Color.WHITE) -> void:
	ci.draw_texture_rect_region(sheet(), box, region(symbol), tint)


## A prize's picture: [texture, region] - a drawn symbol, or a power-up's own icon.
static func prize_picture(kind: String) -> Array:
	var symbol := ""
	if kind.begins_with("coins:"):
		symbol = "coin" if int(kind.get_slice(":", 1)) < 25 else "coins"
	else:
		symbol = str({"coin": "coin", "1up": "heart", "2up": "heart2", "3up": "heart3", "lucky": "question"}.get(kind, ""))
	if symbol != "":
		return [sheet(), region(symbol)]
	var t := Hud.sprite_icon("power_" + kind)
	return [t, Rect2(Vector2.ZERO, t.get_size())] if t != null else [sheet(), region("star")]


static func draw_prize(ci: CanvasItem, kind: String, box: Rect2, tint := Color.WHITE) -> void:
	var pic := prize_picture(kind)
	var src: Rect2 = pic[1]
	var k := minf(box.size.x / maxf(src.size.x, 1.0), box.size.y / maxf(src.size.y, 1.0))
	var size := src.size * k
	ci.draw_texture_rect_region(pic[0], Rect2(box.get_center() - size * 0.5, size), src, tint)


## The signs' lettering: the engine's own smooth face, heavier, with smaller copies of itself for far away (so a sign
## across the island doesn't shimmer).
static func font() -> Font:
	if _font == null:
		var base := ThemeDB.fallback_font
		if base is FontFile:
			var file := (base as FontFile).duplicate() as FontFile
			file.generate_mipmaps = true
			base = file
		var bold := FontVariation.new()
		bold.base_font = base
		bold.variation_embolden = 0.85
		bold.spacing_glyph = 1
		_font = bold
	return _font
