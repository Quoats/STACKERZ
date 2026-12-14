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
	at.y = maxf(at.y, maxf(_ground_near(at), wet) + CLEAR)
	p.global_position = at
	p.velocity = Vector3.ZERO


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
