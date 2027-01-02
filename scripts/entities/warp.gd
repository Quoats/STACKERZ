extends Entity

## Warp pipe: crouch on top of it to go down, and come out of the warp whose
## `id` matches this one's `to` (usually a bonus room past the end of the level,
## with a pipe back out). Place it on the pipe's LEFT top cell. A warp with no
## `to` is an exit only. The World moves the whole group (World.enter_warp). A stack goes down it together: whoever drives
## it (its bottom, or the person up on a stack of bots) holds down.


func setup() -> void:
	super()
	always_active = true
	size = Vector2(TILE * 2 - 24, 24)
	position = mouth()


## Center of the pipe's opening.
func mouth() -> Vector2:
	var c := cell()
	return Vector2((c.x + 1) * TILE, c.y * TILE)


func hit_rect() -> Rect2:
	return Rect2(position.x - size.x * 0.5, position.y - size.y, size.x, size.y + 2.0)


func touch(p: Player) -> void:
	var to := str(prop("to", ""))
	if to == "" or not p.grounded or not world.holds_down(p):
		return
	if absf(p.position.x - position.x) > 26.0:
		return
	var dest := world.find_warp(to)
	if dest != null and dest != self:
		world.enter_warp(p, self, dest)
