extends Entity

## Marks a bonus room: a w x h tile box placed at its bottom-left cell, past the
## right end of the main level. The camera only frames it while the group is
## inside; warp pipes lead in and out. The Level reads the box (Level.rooms).


func hit_rect() -> Rect2:
	return Rect2()
