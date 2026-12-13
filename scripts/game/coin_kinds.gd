class_name CoinKinds

## The coins' kinds and looks, the same in the 2D levels and on the islands / 3D levels:
##   ordinary .. gold, silver or bronze (purely a look, each worth 1), picked from the coin's cell; about 1 in
##               RED_EVERY of the ones laid out in a level or map file comes as a red coin instead
##   red ....... worth RED_VALUE on the coin counter, a bigger sparkle and a higher ding ("red_coin" places one)
##   blue ...... a switch's coins ("blue_coin", "blue_switch"): see-through outlines until their switch is
##               pressed, then real for BLUE_TIME s; take the whole set in time for a 1-UP
##   green ..... GREEN_PER_PLACE hidden in each level and on each island ("green_coin"): all of them there
##               bring out a green crown (crown 4) where the last one was
## Sheet names stand for the kinds ("coin", "coin_silver", "coin_bronze", "coin_red", "coin_blue",
## "coin_green"). Everything here comes from cells and integers: the same on every machine (lockstep).

const LOOKS: Array[String] = ["coin", "coin_silver", "coin_bronze"]
const RED := "coin_red"
const BLUE := "coin_blue"
const GREEN := "coin_green"
const GHOST := "coin_ghost"     # a blue coin's outline, before its switch
const RED_EVERY := 15
const RED_VALUE := 5
const GREEN_PER_PLACE := 10
const GREEN_CROWN := 4          # the crown "n" ten green coins bring out (gold 1, silver 2, bronze 3)
const BLUE_TIME := 10.0         # a blue switch's seconds, unless it says
## The 3D coin's face colour for each look (MapBuilder.coin_model).
const FACE := {"coin": Color(0.95, 0.62, 0.12), "coin_silver": Color(0.72, 0.76, 0.84), "coin_bronze": Color(0.74, 0.42, 0.2),
	"coin_red": Color(0.9, 0.16, 0.14), "coin_blue": Color(0.2, 0.48, 0.95), "coin_green": Color(0.2, 0.72, 0.28)}


## A mixed-up whole number from a cell: integer maths only, the same everywhere.
static func cell_hash(x: int, y: int) -> int:
	var h := (x * 73856093) ^ (y * 19349663) ^ 0x5bd1e995
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7fffffff


## An ordinary coin's look at a cell: gold, silver or bronze; or (`red_ok`) now and then a red coin.
static func ordinary(x: int, y: int, red_ok := true) -> String:
	var h := cell_hash(x, y)
	if red_ok and h % RED_EVERY == 0:
		return RED
	return LOOKS[(h / RED_EVERY) % LOOKS.size()]


## What a coin of this kind adds to the coin counter.
static func value(kind: String) -> int:
	return RED_VALUE if kind == RED else 1


## Its ding's pitch (red a little higher, as it's worth more).
static func pitch(kind: String) -> float:
	match kind:
		RED:
			return 1.3
		BLUE:
			return 1.15
		GREEN:
			return 1.4
	return 1.0


## Its sparkle's size, for the effect when it's taken (red a bit bigger).
static func sparkle(kind: String) -> float:
	return 1.35 if kind == RED or kind == GREEN else 1.0


static func is_coin_sheet(kind: String) -> bool:
	return kind == RED or kind == BLUE or kind == GREEN or kind in LOOKS


## A place's key for its green coins in the save: a level's file, or "isle:" and a map's.
static func place_of_map(path: String) -> String:
	return "isle:" + path
