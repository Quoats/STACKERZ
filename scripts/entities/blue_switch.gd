extends Entity

## Blue switch (CoinKinds): stomp it, spin it or Grab it and every blue coin of its `set` turns real for `time`
## seconds, ticking down out loud and on the HUD. Take them all in time: a 1-UP for whoever took the last one.
## Time up: the ones left go back to outlines and the switch pops back up for another go (the ones already taken
## stay taken). Lockstep safe: plain timers and the entity list.

var on_t := 0.0
var done := false      # the whole set taken: it stays down
var _sec := 0          # the whole seconds left last tick (a tick each time it drops)


func setup() -> void:
	super()
	always_active = true
	size = Vector2(44, 30)
	set_sprite("pswitch", "up")
	sprite.modulate = Color(0.65, 0.85, 1.25)  # (a blue one)


func time() -> float:
	return maxf(1.0, float(prop("time", CoinKinds.BLUE_TIME)))


## The set's coins still out (on or not).
func coins_left() -> Array[Entity]:
	var out: Array[Entity] = []
	for e in world.entities:
		if e.alive and e.type == "blue_coin" and int(e.prop("set", 1)) == int(prop("set", 1)):
			out.append(e)
	return out


func tick(dt: float) -> void:
	if on_t <= 0.0 and not done and preload("res://scripts/entities/switch.gd").grabbed_by(self) != null:
		press()
	if on_t <= 0.0:
		return
	on_t = maxf(on_t - dt, 0.0)
	var sec := ceili(on_t)
	if sec != _sec and on_t > 0.0:
		_sec = sec
		Sfx.play(&"lens_tick", position, 1.0 if on_t > 3.0 else 1.4)  # (the clock ticking; quicker-sounding at the end)
	world.hud.set_blue_timer(on_t)
	if on_t == 0.0:  # time up: the rest go back to outlines
		for c in coins_left():
			c.set_on(false)
		play("up")
		Sfx.play(&"switch", position)
		world.hud.set_blue_timer(0.0)
		world.hud.flash("Time's up! The blue coins faded.", 1.6, Art.icon(CoinKinds.GHOST), Hud.INFO)


func touch(p: Player) -> void:
	if on_t <= 0.0 and not done and p.can_stomp(hit_rect().position.y):
		p.stomp_bounce()
		press()


func hit(how: String, _from_x: float) -> void:
	if how == "spin" or how == "throw" or how == "shell":
		press()


func press() -> void:
	if on_t > 0.0 or done:
		return
	var left := coins_left()
	if left.is_empty():
		return
	on_t = time()
	_sec = ceili(on_t)
	for c in left:
		c.set_on(true)
	play("down")
	Sfx.play(&"switch", position)
	world.hud.set_blue_timer(on_t)
	world.hud.flash("Blue coins! Grab them all!", 1.4, Art.icon(CoinKinds.BLUE), Color(0.45, 0.7, 1.0))


## One of its coins taken (blue_coin.gd; it's already gone from the list): the last one wins the 1-UP.
func taken(p: Player) -> void:
	if on_t <= 0.0 or not coins_left().is_empty():
		return
	on_t = 0.0
	done = true
	world.hud.set_blue_timer(0.0)
	world.one_up(p, p.position + Vector2(0, -80))
	world.hud.flash("All the blue coins! 1-UP for %s!" % Session.tag_of(p.slot), 2.0, Art.icon("power_1up"), Hud.GOOD)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([on_t, int(done), _sec]))
