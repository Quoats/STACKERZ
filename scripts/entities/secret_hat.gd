extends Entity

## A hidden gift: opened by anyone, everyone playing gets the hat inside (`hat`, a
## Hats id) to keep and wear (Session's owned hats, saved). All have it? 50 coins
## for its finder instead. Tucked away in bonus rooms and out-of-the-way spots.

var opened := false


func setup() -> void:
	super()
	size = Vector2(44, 44)
	set_sprite("gift", "idle")


func hit_rect() -> Rect2:
	return Rect2() if opened else super()


func tick(_dt: float) -> void:
	if sprite != null and not opened:
		sprite.position.y = DetMath.sin(t * 2.5) * 3.0  # (a little bob, just for show)


func touch(p: Player) -> void:
	if opened or p.dead or BotBrain.leaves(p, world):
		return
	opened = true
	play("open")
	var hat := str(prop("hat", "duck"))
	if Hats.index_of(hat) >= 0 and Session.find_for_all("hats", hat, world.human_slots()):
		world.hud.flash("%s found a secret: the %s!" % [Session.tag_of(p.slot), Hats.name_of(Hats.index_of(hat))], 2.4,
			Hats.texture(Hats.index_of(hat)), Session.look_color(p.color))
		Achievements.add("secrets")
	else:
		Session.add_coins(p.slot, 50)
		world.hud.flash("%s found a secret: 50 coins!" % Session.tag_of(p.slot), 2.0, Art.icon("coin"), Session.look_color(p.color))
	Sfx.play(&"secret", position)
	Sfx.play(&"one_up", position, 1.2)
	world.effect("sparkle", position + Vector2(0, -22))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(int(opened))
