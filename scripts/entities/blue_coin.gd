extends Entity

## A blue coin (CoinKinds): a see-through dashed outline nobody can take until a blue switch of its `set` is
## pressed; then a real blue coin (worth 1) while the switch's time runs. Taken, it's gone; time up, the ones left
## go back to outlines. Take the whole set in time: a 1-UP (blue_switch.gd).

var on := false


func setup() -> void:
	super()
	if not def.has("px"):
		position = Level.cell_rect(cell()).get_center() + Vector2(0, 12)
	always_active = true  # (its switch finds it wherever it is)
	size = Vector2(30, 30)
	_look()


func set_on(v: bool) -> void:
	if on == v:
		return
	on = v
	_look()
	if v:
		Vfx.spawn("sparkle", position + Vector2(0, -16), -1, {scale = 0.6})


func _look() -> void:
	set_sprite(CoinKinds.BLUE if on else CoinKinds.GHOST, "spin" if on else "blink")


func touch(p: Player) -> void:
	if not on or p.dead or p.is_warping():
		return
	alive = false
	world.add_coins(1, position + Vector2(0, -16), p, CoinKinds.BLUE)
	for e in world.entities:  # (its switch: one more of the set taken)
		if e.alive and e.type == "blue_switch" and int(e.prop("set", 1)) == int(prop("set", 1)):
			e.taken(p)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(on))
