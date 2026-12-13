extends Enemy

## A mole. It tunnels under the floor toward the nearest player (just a moving
## mound of dirt that can't be touched), pops up next to them, looks around,
## then dives back down. It only bites once it's fully up: stomp or spin it
## while it's out.

enum S { UNDER, UP, DIVE }

const TUNNEL_SPEED := 170.0
const SIGHT := 6.0 * 64.0
const HOME_RANGE := 8.0 * 64.0
const RISE := 0.35   # popping up: harmless for this long
const UP_TIME := 1.5
const DIVE_TIME := 0.35

var state := S.UNDER
var state_t := 0.0
var home := Vector2.ZERO
var ground_tilt_always := true  # (GroundTilt: the mound hugs the ground, slopes too)


func setup() -> void:
	super()
	size = Vector2(40, 36)
	home = position
	set_sprite("mole", "mound")
	state_t = float(id % 3) * 0.4


func tick(dt: float) -> void:
	if tick_death(dt):
		return
	state_t += dt
	match state:
		S.UNDER:
			var p := nearest_player(SIGHT)
			var goal := home.x
			if p != null and absf(p.position.x - home.x) < HOME_RANGE:
				goal = p.position.x
			var nx := move_toward(position.x, goal, TUNNEL_SPEED * dt)
			# only under real floor, and the mound hugs it: up and down slopes and steps
			var gy := world.level.surface_y(nx, position.y)
			if gy != INF and absf(gy - position.y) < 40.0:
				position = Vector2(nx, gy)
			if p != null and absf(p.position.x - position.x) < 28.0 and state_t > 1.0:
				_to(S.UP, "up")
				Sfx.play(&"pop", position)
				world.effect("poof", position + Vector2(0, -8))
		S.UP:
			if state_t >= UP_TIME:
				_to(S.DIVE, "dive")
		S.DIVE:
			if state_t >= DIVE_TIME:
				_to(S.UNDER, "mound")


func hit_rect() -> Rect2:
	return Rect2() if state == S.UNDER else super()


func touch(p: Player) -> void:
	if state == S.UNDER:
		return
	var biting := state == S.UP and state_t >= RISE
	if not biting and not p.can_stomp(hit_rect().position.y) and not p.has_star() and not p.thrown \
			and not p.rolling_attack():
		return  # popping up or diving: it can be hit, but doesn't bite
	super(p)


func _to(s: S, anim: String) -> void:
	state = s
	state_t = 0.0
	play(anim)


func snapshot(out: PackedFloat64Array) -> void:
	super(out)
	out.append_array(PackedFloat64Array([state, state_t]))
