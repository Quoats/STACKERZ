extends Entity

## Co-op crowd switch: a builder who needs `need` players gathered around them.
## Once enough of you show up, they power their channel for good (open a gate,
## start a lift, free a captive...).

var need := 4
var radius := 192.0
var count := 0
var done := false


func setup() -> void:
	super()
	always_active = true
	size = Vector2(40, 52)
	need = maxi(1, int(prop("need", 4)))
	radius = float(prop("radius", 3)) * TILE
	set_sprite("helper", "idle")


func tick(_dt: float) -> void:
	need = maxi(1, mini(int(prop("need", 4)), world.players.size()))  # solo-safe
	count = 0
	for p in world.players:
		if not p.is_dead() and p.position.distance_to(position) <= radius:
			count += 1
	if not done and count >= need:
		done = true
		play("cheer")
		Sfx.play(&"switch", position)
	if done:
		world.power_channel(int(prop("channel", 1)))


func _process(_delta: float) -> void:
	if done:
		say(str(prop("thanks", "Thanks, everyone!")) if count > 0 else "")
	elif count > 0:
		say("%s\n%d / %d" % [str(prop("ask", "I need %d of you here!" % need)), count, need])
	else:
		say("")


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([count, int(done)]))
