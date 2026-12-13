extends Entity

## Timer switch: stomp it (or spin it) and it powers its channel for `time`
## seconds, counting down out loud, then pops back up to be used again.
## Race your friends through the gate it opens. Grab works it too (a power-up can take over the spin).

var on_t := 0.0
var shown := -1


func setup() -> void:
	super()
	always_active = true
	size = Vector2(44, 30)
	set_sprite("pswitch", "up")


func tick(dt: float) -> void:
	if on_t <= 0.0 and preload("res://scripts/entities/switch.gd").grabbed_by(self) != null:
		_press()
	if on_t > 0.0:
		on_t = maxf(on_t - dt, 0.0)
		world.power_channel(int(prop("channel", 1)))
		if on_t == 0.0:
			play("up")
			Sfx.play(&"switch", position)


func touch(p: Player) -> void:
	if on_t <= 0.0 and p.can_stomp(hit_rect().position.y):
		p.stomp_bounce()
		_press()


func hit(how: String, _from_x: float) -> void:
	if how == "spin" or how == "throw" or how == "shell":
		_press()


func _press() -> void:
	if on_t > 0.0:
		return
	on_t = maxf(1.0, float(prop("time", 10)))
	play("down")
	Sfx.play(&"switch", position)


func _process(_delta: float) -> void:
	var left := ceili(on_t)
	if left != shown:
		shown = left
		say(str(left) if left > 0 else "", Color(0.25, 0.5, 0.95))


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(on_t)
