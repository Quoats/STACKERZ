extends Entity

## Pinball bumper: whoever touches it gets thrown straight away from its middle
## (mostly upward when landing on top). Enemies and shells bounce off too.

const R := 26.0
var flash := 0.0
var cd: Dictionary = {}  # player slot -> ticks until it can throw them again


func setup() -> void:
	super()
	size = Vector2(R * 2.0, R * 2.0)
	set_sprite("bumper", "idle")


func center() -> Vector2:
	return position + Vector2(0, -R - 2.0)


func tick(dt: float) -> void:
	flash = maxf(flash - dt, 0.0)
	for k in cd.keys():
		cd[k] = int(cd[k]) - 1
		if int(cd[k]) <= 0:
			cd.erase(k)
	play("hit" if flash > 0.0 else "idle")


func touch(p: Player) -> void:
	if cd.has(p.slot) or p.carrier != null:
		return
	var away := (p.position - center())
	if away.length() < 1.0:
		away = Vector2.UP
	var dir := away.normalized()
	if dir.y > -0.25 and dir.y < 0.6:
		dir.y = -0.35  # sideways hits still pop you up a little
		dir = dir.normalized()
	p.launch(dir.y * Tuning.BUMPER_SPEED)
	p.velocity.x = dir.x * Tuning.BUMPER_SPEED
	p.ladder = false
	cd[p.slot] = 8
	flash = 0.18
	Sfx.play(&"bumper", center())


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(flash)
	for k in cd:
		out.append_array(PackedFloat64Array([k, cd[k]]))
