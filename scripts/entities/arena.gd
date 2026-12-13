extends Entity

## Boss arena: a w x h tile box whose bottom-left cell is where it's placed.
## When a player walks in, the camera locks to the box, stragglers are brought
## inside, the arena's channel turns on (shutting inverted gates and waking the
## boss with the same channel) - until the boss is beaten.

enum S { WAIT, TELEPORTING, FIGHT, DONE }

var state := S.WAIT
var rect := Rect2()
var teleport_delay := 0.0


func setup() -> void:
	super()
	always_active = true
	var c := cell()
	var w := clampi(int(prop("w", 20)), 8, 80)
	var h := clampi(int(prop("h", 10)), 6, 40)
	rect = Rect2(c.x * TILE, (c.y - h + 1) * TILE, w * TILE, h * TILE)


func hit_rect() -> Rect2:
	return Rect2()


func tick(dt: float) -> void:
	var ch := int(prop("channel", 9))
	match state:
		S.WAIT:
			for p in world.players:
				if not p.is_dead() and rect.grow_individual(-TILE, 0, -TILE, 0).has_point(p.position):
					state = S.TELEPORTING
					teleport_delay = 0.3
					world.arena_begin(self)
					break
		S.TELEPORTING:
			teleport_delay -= dt
			if teleport_delay <= 0.0:
				state = S.FIGHT
		S.FIGHT:
			if world.boss_is_down(ch):
				state = S.DONE
				world.arena_end(self)
	if state == S.TELEPORTING or state == S.FIGHT:
		world.power_channel(ch)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append(state)
	out.append(teleport_delay)
