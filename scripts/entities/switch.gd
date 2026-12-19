extends Entity

## Pressure plate ("plate") and lever ("lever"). Both power a channel.
##   plate: on while its weight >= need. Weight counts stacks: a tower of 3
##          standing on it weighs 3. Mounts count too, ridden or parked on it
##          (a yak, horse or camel weighs 2), so solo players can leave one
##          holding a plate down.
##          With latch, it stays on once reached. It also latches when there
##          are fewer players than it asks for (solo, say): nobody is left to
##          hold it down while the last one goes through its gate.
##   lever: spin next to it to flip it, or press Grab at it (a power-up can take over the spin).

const MOUNT_WEIGHT := {"lizard": 1, "yak": 2, "bat": 1, "horse": 2, "turtle": 1, "camel": 2, "saucer": 1}

## How close (centres) a player's Grab works a lever or a timer switch.
const GRAB_REACH := Vector2(64, 72)

var on := false
var weight := 0
var cd := 0.0


func setup() -> void:
	super()
	always_active = true
	if type == "plate":
		size = Vector2(64, 24)
		set_sprite("plate", "up")
	else:
		size = Vector2(40, 40)
		set_sprite("lever", "on" if bool(prop("start_on", false)) else "off")
		on = bool(prop("start_on", false))


func tick(dt: float) -> void:
	cd = maxf(cd - dt, 0.0)
	if type == "lever" and grabbed_by(self) != null:
		hit("spin", position.x)
	if type == "plate":
		weight = 0
		for p in world.bodies():  # (a Twin Berry copy weighs in too)
			if p.is_dead() or p.carrier != null or not p.grounded:
				continue
			if absf(p.position.x - position.x) < 40.0 and absf(p.position.y + Tuning.FEET_Y - position.y) < 8.0:
				weight += 1 + Stacking.tower_above(p).size()
				if p.mount != "":
					weight += int(MOUNT_WEIGHT.get(p.mount, 1))
		for e in world.entities:  # a mount parked on the plate (nobody riding it)
			var parked: bool = e.type == "mount" and e.alive and e.get("rider") == null and e.is_on_floor()
			if parked and absf(e.position.x - position.x) < 40.0 and absf(e.position.y - position.y) < 8.0:
				weight += int(MOUNT_WEIGHT.get(str(e.get("kind")), 1))
		var met := weight >= need()
		var was := on
		on = (on or met) if latches() else met
		if on and not was:
			Sfx.play(&"switch", position)
		play("down" if weight > 0 or on else "up")
	if on:
		world.power_channel(int(prop("channel", 1)))


## Requirements shrink to the number of players, so solo runs can't get stuck.
func need() -> int:
	return maxi(1, mini(int(prop("need", 2)), world.playing_count()))  # (not those out of lives)


## Stays on once reached: set in the level, or short-handed (need() shrank).
func latches() -> bool:
	return bool(prop("latch", false)) or world.playing_count() < int(prop("need", 2))


## A player who just pressed Grab at `e` (empty-handed, and not being carried), or null.
static func grabbed_by(e: Entity) -> Player:
	for p in e.world.players:
		if p.input.just(InputFrame.GRAB) and not p.is_dead() and p.carrier == null and Stacking.tower_above(p).is_empty() \
				and absf(p.position.x - e.position.x) < GRAB_REACH.x and absf(p.position.y - e.position.y) < GRAB_REACH.y:
			return p
	return null


func hit(how: String, _from_x: float) -> void:
	if type == "lever" and how == "spin" and cd <= 0.0:
		on = not on
		cd = 0.5
		play("on" if on else "off")
		Sfx.play(&"switch", position)


func _process(_delta: float) -> void:
	if type == "plate":
		var n := need()
		say("%d / %d" % [weight, n] if weight > 0 and not on and n > 1 else "")


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([int(on), weight, cd]))
