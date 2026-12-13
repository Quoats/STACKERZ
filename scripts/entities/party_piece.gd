extends Entity

## A 3D party world's piece (the Creator's Party group: a spawn, hill, coin spot, enemy gate, block or race route
## point). MapGame.with_pieces reads them when the game starts; the Island Editor shows them. A side-on level has
## no use for them, so the level editor doesn't offer them, and in a level they're nothing.

func setup() -> void:
	super()


func hit_rect() -> Rect2:
	return Rect2()
