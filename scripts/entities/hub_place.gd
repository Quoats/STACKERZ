extends Entity

## A named stretch of a level (the islands' Places, in 2D): a w x h tile box placed at its bottom-left
## cell. Walk into it and the title along the top reads "World 1-1 Hub  -  Sprout Village", as walking into
## a town on an island does (World._place_title: presentation only). Nothing to see in play.


func setup() -> void:
	super()
	always_active = true
	visible = false


func zone() -> Rect2:
	var c := cell()
	var w := clampi(int(prop("w", 20)), 1, 400)
	var h := clampi(int(prop("h", 12)), 1, 200)
	return Rect2(c.x * TILE, (c.y - h + 1) * TILE, w * TILE, h * TILE)


func place_name() -> String:
	return str(prop("name", "")).strip_edges()


func hit_rect() -> Rect2:
	return Rect2()
