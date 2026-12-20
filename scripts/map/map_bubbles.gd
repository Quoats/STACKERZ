class_name MapBubbles extends RefCounted

## NSMBW bubbles in 3D - on the islands and in a level's 3D parts alike (World's, in a level, ported):
## knocked out (hit with no power-up left, or into the sea), you float back in a bubble where you went down.
## Steer it with the stick; left alone it drifts to the nearest friend. A friend touching it pops you back in.
## A tap of LB / Q hides you in one on purpose, to be carried along (a tap: P1's hold is fast travel on an
## island). Everyone in bubbles at once: "Too bad!", and they pop back at the last checkpoint (out on an
## island, the nearest stop). In a level's 3D part with lives on, a knock-out costs a life first
## (World.section_ko), and with none left you sit out (`out`) until the level's over.
## Plain simulation on the map's ticks, so lockstep safe (state_values).

const FLY := 6.5          # map units a second, steered
const THRUST := 14.0
const GLIDE := 1.6        # how fast it slows, let go
const IDLE_DRIFT := 1.2   # left alone this long: off to a friend
const DRIFT := 5.0
const LEASH := 13.0       # never further than this from the friend it follows (on screen)
const FLOAT := 1.3        # it floats this high over the friend (or the ground)
const POP_REACH := 1.45  # (the bubble round you and a friend's head touching)
const MIN_TIME := 0.6     # can't be popped straight away
const POP_HOP := 7.0
const CLEAR := 1.05       # a bubble's middle stays this far over the ground round it (its ball: 0.8 round)
const BALL := 0.8         # the bubble's ball against solid things (rocks, stumps, boxes, walls): this round, as a box...
const MID := 0.15         # ...its middle this far over the player's origin
const LIFT := 2.0         # a solid whose top is no more than this over the ball's bottom: it floats up onto it
const CLIMB := 6.0        # ...this fast (units a second); a taller one (a wall, a house, a trunk): it slides along its side
const EPS := 0.002
const WIPE_TIME := 1.6    # everyone bubbled: "Too bad!", then back at the last checkpoint
const TAP := 0.3          # LB / Q held shorter than this: a tap (a bubble), not a hold

var map                   # WorldMap
var wipe_t := 0.0
var _held := {}           # slot -> how long LB / Q has been held


func _init(p_map) -> void:
	map = p_map


static func free_player(p: MapPlayer) -> bool:
	return not p.bubble and not p.out


## `p` went down: into a bubble (or, in a level's 3D part with no lives left, out). The level's life first.
func knocked_out(p: MapPlayer) -> void:
	if p.bubble or p.out:
		return
	if map.game != null and map.game.on_fall(p):
		return  # (a party game in 3D: its own knock-outs)
	if map.in_section():
		var lw: Node = map.section.get("world")
		if is_instance_valid(lw) and bool(lw.get("lives_on")):
			lw.section_ko(p.slot)
			var q: Variant = lw.call(&"_player", p.slot)
			if q != null and int(q.get("lives")) <= 0:
				_sit_out(p)
				return
	enter(p)
	Sfx.play(&"bubble", p.global_position)


func enter(p: MapPlayer) -> void:
	p.ladder = {}  # (knocked off a ladder too)
	if p.carrier != null or p.carried != null:
		MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
	if p.mount != "" and map.mounts != null:
		map.mounts.dismount(p, false)
	var at := p.global_position
	var under: Vector2i = map.map.cell_of(at)
	var floor_y: float = (float(map.map.floor_height(under.x, under.y)) + map.map.cell_relief(under.x, under.y)) * MapData.STEP
	if not map.map.has_land(map.map.cell_of(at).x, map.map.cell_of(at).y) or at.y < floor_y:
		at = p.last_safe  # (went down in the sea: it comes up over the last land they stood on)
	at.y = maxf(at.y, floor_y) + FLOAT
	p.bubble = true
	p.bubble_t = 0.0
	p.bubble_idle = 0.0
	p.bubble_vel = Vector3.ZERO
	p.velocity = Vector3.ZERO
	p.global_position = at


func _sit_out(p: MapPlayer) -> void:
	if p.carrier != null or p.carried != null:
		MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
	if p.mount != "" and map.mounts != null:
		map.mounts.dismount(p, false)
	p.out = true
	p.bubble = false
	p.velocity = Vector3.ZERO
	map.hud.flash("%s is out of lives!" % Session.tag_of(p.slot), 2.0, Hud.portrait(p.color, p.slot), Hud.BAD)


func pop(p: MapPlayer, by: MapPlayer = null) -> void:
	if not p.bubble:
		return
	p.bubble = false
	var near := by.global_position if by != null else p.global_position
	p.global_position = map.map.safe_spot(p.global_position if map.map.has_land(map.map.cell_of(p.global_position).x,
		map.map.cell_of(p.global_position).y) else near, p.slot, 0.6)
	p.last_safe = p.global_position
	p.velocity = Vector3(0, POP_HOP, 0)
	p.pop_spring = 0.5
	p.invuln = maxf(p.invuln, 1.2)
	p.splashed = false
	Sfx.play(&"pop", p.global_position)
	var faith: MapFaith = map.get("faith")
	if by != null and by != p and faith != null:
		faith._light(by.slot)  # (a friend rescued: a good deed)
	if by != null and BotBrain.is_bot(int(map._devices.get(by.slot, 0))) != BotBrain.is_bot(int(map._devices.get(p.slot, 0))):
		Achievements.add("bot_rescues" if BotBrain.is_bot(int(map._devices.get(by.slot, 0))) else "bots_rescued")


## Each tick, before the players move: taps of LB / Q, the bubbles flying, popping, and a wipe.
func tick(dt: float) -> void:
	for p: MapPlayer in map.players:
		var held := p.input.is_held(InputFrame.PREV)
		var t := float(_held.get(p.slot, 0.0))
		if held:
			_held[p.slot] = t + dt
		else:
			if t > 0.0 and t < TAP and free_player(p) and map.players.any(func(o: MapPlayer) -> bool: return o != p and free_player(o)):
				enter(p)  # (a tap: in on purpose)
				Sfx.play(&"bubble", p.global_position)
			_held[p.slot] = 0.0
	var anyone_free := false
	var any_bubble := false
	for p: MapPlayer in map.players:
		anyone_free = anyone_free or free_player(p)
		any_bubble = any_bubble or p.bubble
	for p: MapPlayer in map.players:
		if p.bubble:
			_fly(p, dt)
	if any_bubble and not anyone_free:
		if wipe_t <= 0.0:
			wipe_t = WIPE_TIME
			map.hud.flash("Too bad!", WIPE_TIME, null, Hud.BAD)
		wipe_t -= dt
		if wipe_t <= 0.0:
			_wipe()
		return
	wipe_t = 0.0
	for p: MapPlayer in map.players:
		if not p.bubble or p.bubble_t < MIN_TIME:
			continue
		for o: MapPlayer in map.players:
			if o != p and free_player(o) and o.global_position.distance_to(p.global_position) < POP_REACH:
				pop(p, o)
				break


func _fly(p: MapPlayer, dt: float) -> void:
	p.bubble_t += dt
	var stick := Vector2(p.input.move_x, p.input.move_y)
	var friend := _nearest_free(p)
	var want := Vector3.ZERO
	if stick.length() > 0.25:  # steered (as the player walks: by their camera)
		p.bubble_idle = 0.0
		var dir := Vector3(stick.x, 0.0, stick.y)
		if not BotBrain.is_bot(int(map._devices.get(p.slot, 0))):
			dir = DetMath.yaw(dir, p.input.yaw)
		want = dir.limit_length(1.0) * FLY
	else:
		p.bubble_idle += dt
		if friend != null and p.bubble_idle > IDLE_DRIFT:
			var to := friend.global_position - p.global_position
			to.y = 0.0
			want = to.normalized() * minf(to.length() * 1.5, DRIFT) if to.length() > 0.3 else Vector3.ZERO
	p.bubble_vel = p.bubble_vel.move_toward(want, (THRUST if want != Vector3.ZERO else GLIDE * 4.0) * dt)
	var at := p.global_position + p.bubble_vel * dt
	if friend != null:  # kept near the friend it follows (on screen), floating a little over them
		var off := at - friend.global_position
		var flat := Vector2(off.x, off.z)
		if flat.length() > LEASH:
			flat = flat.normalized() * LEASH
			at = Vector3(friend.global_position.x + flat.x, at.y, friend.global_position.z + flat.y)
		at.y = lerpf(at.y, friend.global_position.y + FLOAT, 1.0 - DetMath.exp(-2.0 * dt))
	var w := float(map.map.width * MapData.CELL)
	var d := float(map.map.depth * MapData.CELL)
	at.x = clampf(at.x, 0.5, w - 0.5)
	at.z = clampf(at.z, 0.5, d - 0.5)
	# never into a hillside or the water: over the highest ground round it (and the water's top), by its size
	var wet := float(MapPlayer.water_hook.call(at)) if MapPlayer.water_hook.is_valid() else -INF
	var low := maxf(_ground_near(at), wet) + CLEAR
	at.y = maxf(at.y, low)
	p.global_position = _keep_out(p.global_position, at, low, dt)  # (and never into a rock, a box, a wall)
	p.velocity = Vector3.ZERO


## The bubble going from `from` to `at` (its origin) among the solid things round it (MapCollide.solids_near: rocks,
## boulders, stumps, trunks, boxes, bridges, walls, houses), its ball as a box: out of one it's already in the shortest
## way (off a side, up on top, or under one overhead while that keeps it over `low`, the ground's and water's clearance),
## then along x and z in turn, stopped at a side it runs into - one low enough (LIFT) it floats up over, a taller one it
## slides along. Plain sums on the same boxes the players move by, so the same on every machine.
func _keep_out(from: Vector3, at: Vector3, low: float, dt: float) -> Vector3:
	var col = map.get("collide")
	if not (col is MapCollide):
		return at
	var r := maxf(absf(at.x - from.x), absf(at.z - from.z)) * 0.5 + BALL + 0.2
	var near: Array = (col as MapCollide).solids_near((from.x + at.x) * 0.5, (from.z + at.z) * 0.5, r,
		minf(from.y, at.y) + MID - BALL - 0.1, maxf(from.y, at.y) + MID + BALL + 0.1)
	if near.is_empty():
		return at
	var x := from.x
	var y := at.y
	var z := from.z
	for k in 4:  # (a few goes, for corners)
		var hit: Array = []
		for b: Array in near:
			if _in_ball(b, x, y, z):
				hit = b
				break
		if hit.is_empty():
			break
		var ways := [float(hit[0]) - BALL - EPS - x, float(hit[3]) + BALL + EPS - x, float(hit[2]) - BALL - EPS - z,
			float(hit[5]) + BALL + EPS - z, float(hit[4]) + BALL - MID + EPS - y]  # -x, +x, -z, +z, up
		var under := float(hit[1]) - BALL - MID - EPS
		ways.append(under - y if under >= low else INF)  # (down: under a bridge, never into the ground)
		var best := 0
		for i in range(1, 6):
			if absf(float(ways[i])) < absf(float(ways[best])):
				best = i
		if best < 2:
			x += float(ways[best])
		elif best < 4:
			z += float(ways[best])
		else:
			y += float(ways[best])
	var climb := 0.0
	for axis in 2:  # x, then z
		var m := (at.x - x) if axis == 0 else (at.z - z)
		if m == 0.0:
			continue
		var nx := x + m if axis == 0 else x
		var nz := z + m if axis == 1 else z
		var stop := INF if m > 0.0 else -INF  # the nearest side it runs into
		for b: Array in near:
			if not _in_ball(b, nx, y, nz):
				continue
			var face: float = (float(b[0]) - BALL - EPS if m > 0.0 else float(b[3]) + BALL + EPS) if axis == 0 \
				else (float(b[2]) - BALL - EPS if m > 0.0 else float(b[5]) + BALL + EPS)
			stop = minf(stop, face) if m > 0.0 else maxf(stop, face)
			var over := float(b[4]) - (y + MID - BALL)  # (how far up its top is over the ball's bottom)
			if over <= LIFT:
				climb = maxf(climb, over + EPS)
		if stop == INF or stop == -INF:
			x = nx
			z = nz
		elif axis == 0:
			x = maxf(stop, x) if m > 0.0 else minf(stop, x)  # (never back past where it was)
		else:
			z = maxf(stop, z) if m > 0.0 else minf(stop, z)
	if climb > 0.0:
		y += minf(climb, CLIMB * dt)  # (up over a low one, then on across)
	return Vector3(x, y, z)


## A solid box overlaps the bubble's ball (as a box) with its origin at x, y, z.
static func _in_ball(b: Array, x: float, y: float, z: float) -> bool:
	return x + BALL > float(b[0]) + EPS and x - BALL < float(b[3]) - EPS and z + BALL > float(b[2]) + EPS \
		and z - BALL < float(b[5]) - EPS and y + MID + BALL > float(b[1]) + EPS and y + MID - BALL < float(b[4]) - EPS


## The highest ground in the cells round a point (world y; -INF over none): the bubble keeps clear of all of it.
func _ground_near(at: Vector3) -> float:
	var c: Vector2i = map.map.cell_of(at)
	var top := -INF
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var x := c.x + dx
			var z := c.y + dz
			if x < 0 or z < 0 or x >= map.map.width or z >= map.map.depth or not map.map.has_ground(x, z):
				continue
			top = maxf(top, (float(map.map.floor_height(x, z)) + map.map.cell_relief(x, z)) * MapData.STEP)
	return top


func _nearest_free(p: MapPlayer) -> MapPlayer:
	var best: MapPlayer = null
	var best_d := INF
	for o: MapPlayer in map.players:
		if o == p or not free_player(o):
			continue
		var dd := o.global_position.distance_squared_to(p.global_position)
		if dd < best_d:
			best_d = dd
			best = o
	return best


## Everyone was in a bubble: all of them pop back at the last checkpoint (or the start; on an island, the
## nearest stop).
func _wipe() -> void:
	wipe_t = 0.0
	for p: MapPlayer in map.players:
		if not p.bubble:
			continue
		var at: Vector3 = map.respawn_point(p.global_position)
		p.bubble = false
		p.global_position = map.map.safe_spot(at, p.slot, 0.8)
		p.last_safe = p.global_position
		p.velocity = Vector3.ZERO
		p.invuln = maxf(p.invuln, 1.5)
		p.splashed = false
	Sfx.play(&"pop")


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([wipe_t])
	for p: MapPlayer in map.players:
		v.append_array([int(p.bubble), int(p.out), p.bubble_t])
	return v
