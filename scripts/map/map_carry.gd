class_name MapCarry extends RefCounted

## Loose props on the islands and in the 3D levels and arenas (rocks, bushes, mushrooms, crystals, hay, fences,
## lamps, flowers...): Grab one to bend down and pick it up, then hold it over your head and Grab again to
## throw it. Lighter ones fly further, a throw carries your own speed (as a thrown player: MapStacking), and the
## arc preview (MapThrowHints) follows the same sums. It knocks enemies down and bonks other players.
##
## Plain simulation on the map's ticks (no physics bodies, no randomness): positions are sums snapped to the
## online grid, everything that matters is in state_values(), so lockstep safe. A prop at rest is a box players
## bump into (MapCollide asks boxes_in()). MapBuilder builds their models apart from the merged scenery.

enum State { REST, LIFT, HELD, FLY }

## type -> [weight, size (x, y, z) unscaled]. A prop grown on an open island weighs its weight * size^2; past
## MAX_HEFT it stays put (a boulder is scenery).
const KINDS := {
	"flower": [0.25, Vector3(0.4, 0.6, 0.4)], "decor": [0.35, Vector3(0.5, 0.7, 0.5)],
	"snowman": [0.9, Vector3(0.7, 1.1, 0.7)], "mushroom": [0.5, Vector3(0.9, 0.92, 0.9)],
	"bush": [0.6, Vector3(0.9, 0.7, 0.9)], "cactus": [0.7, Vector3(0.45, 1.2, 0.45)],
	"crystal": [0.8, Vector3(0.7, 1.0, 0.7)], "lamp": [0.9, Vector3(0.2, 1.4, 0.2)],
	"fence": [1.0, Vector3(2.0, 0.7, 0.15)], "hay": [1.2, Vector3(1.0, 0.72, 0.8)],
	"rock": [1.4, Vector3(0.95, 0.6, 0.8)]}
const MAX_HEFT := 4.0
const SOFT := ["flower", "decor", "bush"]  # walked through where they grow (leaves and petals), only picked up
const REACH := 1.0          # how near (from your middle to its edge, flat) you can pick one up
const LIFT_TIME := 0.42     # bending down, grabbing and lifting it overhead (you stand still)
const GRAB_AT := 0.45       # ...of which this part is the bend down to it
const HEAD_GAP := 0.04
const IGNORE_THROWER := 0.25
const HIT_SPEED := 3.0      # slower than this it doesn't hurt anyone
const HIT_REACH := 0.5
const BOUNCE := 0.3
const SPRING_SQUASH := 0.3   # a mushroom someone bounced off squashes down and back this long (presentation)
const AIM_RANGE := 12.0     # a held prop locks on (as a power-up's crosshair) to an enemy or player this close ahead
const AIM_FLIGHT := Vector2(0.3, 1.3)  # ...and flies an arc that lands on it in this long (seconds, by distance)
const CATCH_TIME := 0.3     # Grab pressed this long before a prop reaches you: you catch it instead
const CATCH_REACH := 0.6    # ...a little further out than it would hit you
const PUSH := 1.5           # a prop that hits you knocks you back this much harder than a bonk (heavier: more)
## One of your own pets (Session.parade), picked up from a crouch: a light prop that's only an item while it's in
## your arms or in the air (MapFollowers draws the sprout itself). Landed, it's "spent" - no box, no pickup - and the
## next pet anyone picks up reuses it, so no other prop's index (MapPlayer.held_item) ever moves.
const PET_WEIGHT := 0.5
const PET_SIZE := Vector3(0.6, 0.6, 0.6)

var world: Node
var items: Array[Dictionary] = []  # {type, weight, size, home, at (bottom middle), vel, state, holder, by, t, node, spin}


func _init(p_world: Node, loose: Array) -> void:
	world = p_world
	for l: Dictionary in loose:
		items.append({type = l.type, weight = float(l.weight), size = l.size as Vector3, home = l.at as Vector3,
			at = l.at as Vector3, vel = Vector3.ZERO, state = State.REST, holder = null, by = null, t = 0.0,
			node = l.node, spin = 0.0, from = l.at as Vector3,
			yaw = (l.node as Node3D).rotation.y if l.node != null else 0.0})
		items[-1].yaw0 = items[-1].yaw
	for it in items:  # (on the online grid from the start: tick() then only snaps the ones moving)
		it.at = ((it.at as Vector3) * SNAP).round() / SNAP
		it.rest_at = it.at
		var holder_node: Node = (it.node as Node).get_parent() if it.node != null else null
		var lm: Variant = holder_node.get_node_or_null(^"LooseMerge") if holder_node != null else null
		it.merged = lm if lm is LooseMerge and (lm as LooseMerge).has(it.node) else null  # (drawn merged till it moves)
		if it.type == "mushroom":
			_mushrooms.append(it)


## A prop's heft (weight times its size squared), or -1 if it can't be picked up.
static func heft(type: String, gs: float) -> float:
	if not KINDS.has(type):
		return -1.0
	var h := float(KINDS[type][0]) * gs * gs
	return h if h <= MAX_HEFT else -1.0


static func size_of(type: String, gs: float, across := false) -> Vector3:
	var s: Vector3 = KINDS[type][1]
	if type == "fence" and across:
		s = Vector3(s.z, s.y, s.x)
	return s * gs


## How much further than a thrown player it flies: lighter is further.
static func throw_k(weight: float) -> float:
	return clampf(1.15 / sqrt(maxf(weight, 0.05)), 0.6, 1.9)


## A player holding one (or lifting it).
func held_by(p: MapPlayer) -> Dictionary:
	if p.held_item < 0 or p.held_item >= items.size() or items[p.held_item].holder != p:
		return {}
	return items[p.held_item]


## Grab pressed: throw what you hold, or pick up the nearest one in reach. True if it did.
func on_grab(p: MapPlayer) -> bool:
	var it := held_by(p)
	if not it.is_empty():
		if it.state == State.HELD and p.grab_cd <= 0.0:
			throw(p)
		return true
	if p.held_item >= 0:  # (it was let go of some other way)
		p.held_item = -1
		p.held_weight = 0.0
		p.lift_t = 0.0
	return false


## Crouched, stood still on the ground, hands free: Grab picks up one of your pets (MapFollowers hops the nearest
## sprout of your line into your arms). True if it did. Then it throws as any prop (on_grab, throw).
func pet_pickup(p: MapPlayer) -> bool:
	if p.mode != MapPlayer.Mode.CROUCH or not p.grounded() \
			or Vector2(p.velocity.x, p.velocity.z).length() >= MapFollowers.PET_STILL:
		return false
	if p.held_item >= 0 or p.lift_t > 0.0 or p.grab_cd > 0.0 or p.carried != null or p.carrier != null \
			or p.mount != "" or p.in_water or p.out or p.bubble or p.bonk_t > 0.0 or p.spin_t > 0.0 \
			or p.pound != MapPlayer.Pound.NONE or p.diving or p.popping:
		return false
	if (Session.parade.get(p.slot, []) as Array).is_empty():
		return false
	var idx := -1
	for i in items.size():  # (a spent one first: the list never grows past the pets in use at once)
		if bool(items[i].get("pet", false)) and items[i].state == State.REST:
			idx = i
			break
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.RIGHT
	var feet := p.global_position + Vector3(0.0, -MapPlayer.FEET, 0.0) + fwd * 0.5
	feet = (feet * SNAP).round() / SNAP
	if idx < 0:
		items.append({type = "pet", pet = true, weight = PET_WEIGHT, size = PET_SIZE, home = feet, at = feet,
			vel = Vector3.ZERO, state = State.REST, holder = null, by = null, t = 0.0, node = null, spin = 0.0,
			from = feet, yaw = 0.0, yaw0 = 0.0})
		idx = items.size() - 1
	var it := items[idx]
	it.home = feet
	it.at = feet
	it.from = feet
	it.state = State.LIFT
	_changes += 1
	it.holder = p
	it.by = null
	it.t = 0.0
	it.vel = Vector3.ZERO
	it.rebound = false
	p.held_item = idx
	p.held_weight = PET_WEIGHT
	p.lift_t = LIFT_TIME
	p.grab_cd = MapStacking.PICKUP_COOLDOWN
	return true


func try_pickup(p: MapPlayer) -> bool:
	if p.grab_cd > 0.0 or p.carried != null or p.carrier != null or p.mount != "" or not p.grounded() \
			or p.mode != MapPlayer.Mode.NORMAL or p.bubble or p.out:
		return false
	var best := -1
	var best_d := REACH
	for i in items.size():
		var it := items[i]
		if it.state != State.REST or bool(it.get("pet", false)):
			continue
		var s: Vector3 = it.size
		var a: Vector3 = it.at
		var d := Vector2(maxf(absf(p.global_position.x - a.x) - s.x * 0.5, 0.0),
			maxf(absf(p.global_position.z - a.z) - s.z * 0.5, 0.0)).length()
		var feet := p.global_position.y - MapPlayer.FEET
		if d < best_d and feet > a.y - 0.6 and feet < a.y + s.y:
			best = i
			best_d = d
	if best < 0:
		return false
	var it := items[best]
	it.state = State.LIFT
	_grid_dirty = true
	_changes += 1  # (presentation: present() looks at every prop again)
	it.from = it.at
	it.holder = p
	it.t = 0.0
	it.vel = Vector3.ZERO
	p.held_item = best
	p.held_weight = float(it.weight)
	p.lift_t = LIFT_TIME
	var to := Vector3(it.at.x - p.global_position.x, 0.0, it.at.z - p.global_position.z)
	if to.length() > 0.05:
		p.face_dir = to.normalized()
	p.grab_cd = MapStacking.PICKUP_COOLDOWN
	Sfx.play(&"grab", p.global_position, 0.9)
	return true


## The throw `p` would make with what they hold (MapStacking's speeds, lighter further, plus momentum).
func throw_velocity(p: MapPlayer, it: Dictionary) -> Vector3:
	var locked := aim_target(p)
	if not locked.is_empty():
		return _aimed(p, it, locked)
	var k := throw_k(float(it.weight)) * PetGrowth.more(p.skills, "throw")
	var lift := sqrt(k)
	if p.input != null and p.input.move_y < -0.5:
		return p.turned(p.face_dir * MapStacking.THROW_UP_SPEED * k + Vector3.UP * MapStacking.THROW_UP_LIFT * lift + MapStacking.momentum(p))
	return p.turned(p.face_dir * MapStacking.THROW_SPEED * k + Vector3.UP * MapStacking.THROW_LIFT * lift + MapStacking.momentum(p))


## What `p`'s held prop locks on to (MapWeapons.aim_target, players always: a prop bonks anyone), or {}.
func aim_target(p: MapPlayer) -> Dictionary:
	var weapons: MapWeapons = world.get("weapons")
	if weapons == null:
		return {}
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.RIGHT
	var to := _caller(p, fwd)
	if to != null:
		return {mid = to.global_position, vel = to.velocity, player = to, call = true}
	return weapons.aim_target(p, fwd, p.global_position, true, AIM_RANGE, true)


## Is `q` calling for a throw: holding Grab, hands free? (People only: a bot's Grab is its own business.)
func calls(q: MapPlayer) -> bool:
	return q.input != null and q.input.is_held(InputFrame.GRAB) and not q.out and not q.bubble and q.held_item < 0 \
		and q.carried == null and q.carrier == null and q.mount == "" and q.bonk_t <= 0.0 \
		and q.mode == MapPlayer.Mode.NORMAL and q.pound == MapPlayer.Pound.NONE \
		and not BotBrain.is_bot(int((world.get("_devices") as Dictionary).get(q.slot, 0)))


## The nearest one calling for it in front of `p`: it goes to them before anyone else. (A pet's nobody's to catch.)
func _caller(p: MapPlayer, fwd: Vector3) -> MapPlayer:
	if bool(held_by(p).get("pet", false)):
		return null
	var best: MapPlayer = null
	var near := AIM_RANGE
	for q: MapPlayer in world.players:
		if q == p or not calls(q) or MapStacking.same_stack(p, q):
			continue
		var d := Vector3(q.global_position.x - p.global_position.x, 0.0, q.global_position.z - p.global_position.z)
		var dist := d.length()
		if dist > 0.05 and dist < near and absf(q.global_position.y - p.global_position.y) <= MapWeapons.AIM_UP \
				and d.normalized().dot(fwd) >= MapWeapons.AIM_CONE:
			near = dist
			best = q
	return best


## Locked on behind or beside you: you turn to face them first, then throw.
static func face_target(p: MapPlayer, target: Dictionary) -> void:
	if target.is_empty():
		return
	var mid: Vector3 = target.mid
	var to := Vector3(mid.x - p.global_position.x, 0.0, mid.z - p.global_position.z)
	if to.length_squared() > 0.0025:
		p.face_dir = to.normalized()


## The crosshair (presentation): {at, locked}, or {} when `p` holds nothing ready to throw.
func aim_point(p: MapPlayer) -> Dictionary:
	var it := held_by(p)
	if it.is_empty() or it.state != State.HELD:  # (a pet in your arms is a held item too)
		return {}
	var locked := aim_target(p)
	if not locked.is_empty():
		return {at = locked.mid, locked = true, player = locked.player if locked.has("call") else null}
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.0001 else Vector3.RIGHT
	return {at = p.global_position + Vector3.UP * 0.25 + fwd * 5.5, locked = false}


## The arc from over your head that brings the prop's middle onto the target's (leading a moving one), in the
## same steps _fly takes (so it lands where it was sent).
func _aimed(p: MapPlayer, it: Dictionary, target: Dictionary) -> Vector3:
	var from := head_spot(p) + Vector3.UP * minf((it.size as Vector3).y, 1.0) * 0.5
	var to: Vector3 = target.mid
	var tv: Vector3 = target.vel
	var speed := MapStacking.THROW_SPEED * throw_k(float(it.weight))
	var flight := AIM_FLIGHT.x
	for i in 2:  # (where it'll be by then, twice over)
		var d := Vector2(to.x + tv.x * flight - from.x, to.z + tv.z * flight - from.z).length()
		flight = clampf(d / maxf(speed, 0.1), AIM_FLIGHT.x, AIM_FLIGHT.y)
	var at := to + Vector3(tv.x, 0.0, tv.z) * flight
	var g := MapPlayer.GRAVITY
	var dt := 1.0 / float(Net.TICK_HZ)
	return Vector3((at.x - from.x) / flight, (at.y - from.y) / flight + 0.5 * g * flight + 0.5 * g * dt,
		(at.z - from.z) / flight)


## Where a held prop is: on top of your head.
static func head_spot(p: MapPlayer) -> Vector3:
	return p.global_position + p.ground_up * (MapStacking.HEAD_OFFSET - MapPlayer.FEET + HEAD_GAP)


func throw(p: MapPlayer) -> void:
	var it := held_by(p)
	if it.is_empty():
		return
	var locked := aim_target(p)
	face_target(p, locked)
	it.vel = _aimed(p, it, locked) if not locked.is_empty() else throw_velocity(p, it)
	it.at = head_spot(p)
	it.rebound = false
	it.state = State.FLY
	_grid_dirty = true
	_changes += 1  # (presentation: present() looks at every prop again)
	it.by = p
	it.holder = null
	it.t = 0.0
	p.held_item = -1
	p.held_weight = 0.0
	p.lift_t = 0.0
	p.throw_t = 0.28
	p.grab_cd = MapStacking.THROW_COOLDOWN
	Sfx.play(&"throw", p.global_position, 1.1 / sqrt(maxf(float(it.weight), 0.3)))


## The arc preview's start: {from, velocity, height, mask}, or {} when `p` holds nothing ready to throw.
func preview(p: MapPlayer) -> Dictionary:
	var it := held_by(p)
	if it.is_empty() or it.state != State.HELD:
		return {}
	return {from = head_spot(p), velocity = throw_velocity(p, it), height = minf((it.size as Vector3).y, 1.0),
		mask = p.collision_mask}


func _drop(it: Dictionary) -> void:
	var p: MapPlayer = it.holder
	if p != null and is_instance_valid(p):
		p.held_item = -1
		p.held_weight = 0.0
		p.lift_t = 0.0
	it.holder = null
	it.state = State.FLY
	_grid_dirty = true
	_changes += 1  # (presentation: present() looks at every prop again)
	it.by = null
	it.vel = Vector3.ZERO


func drop_by(p: MapPlayer) -> void:
	var it := held_by(p)
	if not it.is_empty():
		_drop(it)


## The props not at rest, by index (in order): made again whenever a prop's state changes (_changes), so a tick
## looks at the few moving, not every prop on the island. A prop only starts moving by someone's grab or a pet
## picked up, never in tick() itself, so the list made at its start holds every one tick() has to move.
var _moving: Array[int] = []
var _moving_at := -1


func tick(dt: float) -> void:
	var players: Array[MapPlayer] = world.get("players")
	var collide: MapCollide = world.get("collide")
	if _moving_at != _changes:
		_moving_at = _changes
		_moving.clear()
		for i in items.size():
			if items[i].state != State.REST:
				_moving.append(i)
	for i in _moving.duplicate():
		var it := items[i]
		if it.state == State.REST:
			continue  # (lying still, on the grid already: nothing to do - most of them, every tick)
		match it.state:
			State.LIFT, State.HELD:
				var p: MapPlayer = it.holder
				if p == null or not is_instance_valid(p) or not p in players or p.out or p.bubble or p.mount != "" \
						or p.carrier != null or p.held_item != i:
					_drop(it)
					continue
				it.t += dt
				if it.state == State.LIFT:
					var k := clampf((it.t - LIFT_TIME * GRAB_AT) / (LIFT_TIME * (1.0 - GRAB_AT)), 0.0, 1.0)
					if k > 0.0:  # (grabbed: up past your chest, over your head)
						var from: Vector3 = it.from
						it.at = from.lerp(head_spot(p), k * k * (3.0 - 2.0 * k))
					if it.t >= LIFT_TIME:
						it.state = State.HELD
						_grid_dirty = true
						_changes += 1  # (presentation: present() looks at every prop again)
				else:
					it.at = head_spot(p)
			State.FLY:
				_fly(it, dt, players, collide)
		it.at = ((it.at as Vector3) * SNAP).round() / SNAP  # (on the online grid, as the players)
		it.vel = ((it.vel as Vector3) * SNAP).round() / SNAP
	_mushroom_bounce(players)


const SNAP := 4096.0


func _fly(it: Dictionary, dt: float, players: Array[MapPlayer], collide: MapCollide) -> void:
	it.t += dt
	var v: Vector3 = it.vel
	v.y = maxf(v.y - MapPlayer.GRAVITY * dt, -MapPlayer.MAX_FALL)
	var at: Vector3 = it.at
	var next := at + v * dt
	var h := minf((it.size as Vector3).y, 1.0)
	var hit: Variant = collide.flight_hit(at, next, h, 1) if collide != null else null
	var fast := Vector2(v.x, v.z).length() + absf(v.y) > HIT_SPEED
	var landed := false
	if hit != null:
		next = hit.at
		if bool(hit.floor):  # (it lands dead where it comes down: right where its arc said)
			landed = true
		else:
			v = Vector3(-v.x * BOUNCE, v.y, -v.z * BOUNCE)
			it.rebound = true  # (off a wall: it won't come back and bonk its thrower)
	it.vel = v
	it.at = next
	if not (fast and _hits(it, players)) and landed:  # (coming down on someone hits them too)
		it.vel = Vector3.ZERO
		it.state = State.REST
		_grid_dirty = true
		_changes += 1  # (presentation: present() looks at every prop again)
		it.by = null
	var sea := float(world.get("_sea_y")) if world.get("_sea_y") != null else -30.0
	if next.y < sea - 2.0 or next.y < -40.0:  # (into the sea or a pit: back where it grew)
		Vfx.spawn("splash", Vector3(next.x, sea, next.z), -1, {"scale": 0.8})
		if not bool(it.get("pet", false)):  # (a pet's spent where it went in: MapFollowers brings it back)
			it.at = it.home
		elif it.by != null and MapFaith.current != null:
			MapFaith.current.pet_harmed(it.by)  # (thrown into the sea or a pit: cruelty)
		it.vel = Vector3.ZERO
		it.state = State.REST
		_grid_dirty = true
		_changes += 1  # (presentation: present() looks at every prop again)
		it.by = null


func _hits(it: Dictionary, players: Array[MapPlayer]) -> bool:
	var by: MapPlayer = it.by
	var mid: Vector3 = it.at + Vector3.UP * (it.size as Vector3).y * 0.5
	var reach := HIT_REACH + maxf((it.size as Vector3).x, (it.size as Vector3).z) * 0.3
	if _catch(it, players, mid, reach):
		return true
	var enemies: MapEnemies = world.get("enemies")
	if enemies != null:
		for f in enemies.foes:
			if not f.alive or f.state == MapEnemies.State.DYING or f.state == MapEnemies.State.HIDDEN or f.bubbled:
				continue
			if MapWeapons._touches(mid, reach, f):
				enemies.power_hit(f, by)
				_knock_back(it)
				return true
	var game: Variant = world.get("game")
	if game != null:
		if (game as MapGame).shot_hits(mid, by, reach):
			_knock_back(it)
			return true
		return false
	for q in players:
		if q.out or q.bubble or q.invuln > 0.0 or q.bonk_t > 0.0 or q.held_item >= 0 and items[q.held_item] == it:
			continue
		if q == by and (it.t < IGNORE_THROWER or bool(it.get("rebound", false))):
			continue  # (never your own throw coming back off what it hit)
		var d := q.global_position - mid
		if Vector2(d.x, d.z).length() < reach + 0.3 and absf(d.y) < 0.9:
			_push(q, it, d)
			_knock_back(it)
			return true
	return false


## Mushrooms are springy: come down on a resting one's cap and you bounce up off it (higher holding Jump, as the
## islands' bounce ground, MapGrounds), and it squashes. A stack bounces by its bottom player, riders and all. The 2D levels' mushrooms do the same (IslandProp, Prop).
var _mushrooms: Array[Dictionary] = []  # (the mushroom props: the only ones that bounce)


func _mushroom_bounce(players: Array[MapPlayer]) -> void:
	if _mushrooms.is_empty():
		return
	var at := PackedVector3Array()  # (everyone's place read once: each mushroom checks it first, the rest only when over it)
	at.resize(players.size())
	for i in players.size():
		at[i] = players[i].global_position
	for it in _mushrooms:
		if it.state != State.REST:
			continue
		var a: Vector3 = it.at
		var sz: Vector3 = it.size
		var top := a.y + sz.y
		for i in players.size():
			var q := at[i]
			if absf(q.x - a.x) > sz.x * 0.5 + 0.15 or absf(q.z - a.z) > sz.z * 0.5 + 0.15:
				continue
			var feet := q.y - MapPlayer.FEET
			# (its box is flat and lower than its round cap: met where the cap's drawn, or feet sank into it first)
			var gs := sz.y / (KINDS.mushroom[1] as Vector3).y
			var r2 := ((q.x - a.x) * (q.x - a.x) + (q.z - a.z) * (q.z - a.z)) / (MapBuilder.MUSH_R * MapBuilder.MUSH_R * gs * gs)
			var dome := a.y + (MapBuilder.MUSH_B + MapBuilder.MUSH_H * sqrt(maxf(1.0 - r2, 0.0))) * gs
			if feet < top - 0.15 or feet > maxf(top + 0.3, dome):
				continue
			var p := players[i]
			if p.out or p.bubble or p.carrier != null or p.velocity.y > 0.05:
				continue
			Achievements.add("bounces")
			p.bounce(MapGrounds.BOUNCE_HELD if p.input != null and p.input.is_held(InputFrame.JUMP) else MapGrounds.BOUNCE)
			it.squash = SPRING_SQUASH
			_changes += 1
			Sfx.play(&"spring", Vector3(a.x, top, a.z))


## Knocked back the way the prop was going (off its middle if it came straight down) and dazed: a stumble.
func _push(q: MapPlayer, it: Dictionary, d: Vector3) -> void:
	var v: Vector3 = it.vel
	var dir := Vector3(v.x, 0.0, v.z)
	if dir.length_squared() < 0.01:
		dir = Vector3(d.x, 0.0, d.z)
	dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3.BACK
	q._bonk(dir)
	var k := PUSH * clampf(sqrt(float(it.weight)), 0.7, 1.4)
	q.velocity.x *= k
	q.velocity.z *= k
	q.velocity = (q.velocity * SNAP).round() / SNAP
	Vfx.sound(&"hurt", q.global_position, q.color, 1.1, q.facing)


## Grab pressed just before it reaches you (MapPlayer.catch_t), or held as it comes (calls): it's yours, over your head, ready to throw back.
func _catch(it: Dictionary, players: Array[MapPlayer], mid: Vector3, reach: float) -> bool:
	if bool(it.get("pet", false)):
		return false  # (a pet comes down and trots back to its own leader: nobody else catches it)
	for q in players:
		if (q.catch_t <= 0.0 and (q == it.by or not calls(q))) or q.out or q.bubble or q.held_item >= 0 or q.carried != null or q.carrier != null \
				or q.mount != "" or q.bonk_t > 0.0 or q.mode != MapPlayer.Mode.NORMAL:
			continue
		if q == it.by and it.t < IGNORE_THROWER:
			continue
		var d := q.global_position - mid
		if Vector2(d.x, d.z).length() < reach + 0.3 + CATCH_REACH and absf(d.y) < 1.2:
			it.state = State.HELD
			_grid_dirty = true
			_changes += 1  # (presentation: present() looks at every prop again)
			it.holder = q
			it.by = null
			it.vel = Vector3.ZERO
			it.t = 0.0
			it.at = head_spot(q)
			q.held_item = items.find(it)
			q.held_weight = float(it.weight)
			q.lift_t = 0.0
			q.catch_t = 0.0
			q.grab_cd = MapStacking.PICKUP_COOLDOWN
			var to := Vector3(-d.x, 0.0, -d.z)
			if to.length() > 0.05:
				q.face_dir = to.normalized()
			Sfx.play(&"grab", q.global_position, 1.2)
			return true
	return false


## Grab pressed with empty hands: ready to catch a prop for a moment.
func ready_catch(p: MapPlayer) -> void:
	if p.held_item < 0:
		p.catch_t = CATCH_TIME


func _knock_back(it: Dictionary) -> void:
	it.rebound = true
	var v: Vector3 = it.vel
	it.vel = Vector3(-v.x * 0.25, maxf(v.y, 2.0), -v.z * 0.25)
	Sfx.play(&"bonk", it.at, 1.1)


## The props at rest by GRID-unit square (index lists, a little past each one's box), so a player's move looks at the
## few near it, not every prop on the island. Made again whenever a prop's state changes (only at rest are they here).
const GRID := 4.0
var _grid: Dictionary = {}     # Vector2i -> PackedInt32Array of item indices
var _grid_dirty := true
var _changes := 0  # one more whenever a prop's state changes (or a mushroom's squashed): tick() and present() look again


func _regrid() -> void:
	_grid_dirty = false
	_grid.clear()
	for i in items.size():
		var it := items[i]
		if it.state != State.REST or it.type in SOFT or bool(it.get("pet", false)):
			continue
		var a: Vector3 = it.at
		var s: Vector3 = it.size
		for gz in range(floori((a.z - s.z * 0.5 - 1.0) / GRID), floori((a.z + s.z * 0.5 + 1.0) / GRID) + 1):
			for gx in range(floori((a.x - s.x * 0.5 - 1.0) / GRID), floori((a.x + s.x * 0.5 + 1.0) / GRID) + 1):
				var k := Vector2i(gx, gz)
				if not _grid.has(k):
					_grid[k] = PackedInt32Array()
				var list: PackedInt32Array = _grid[k]
				list.append(i)
				_grid[k] = list


## The props at rest in the given bounds, as MapCollide boxes [x0, y0, z0, x1, y1, z1, 0] (in the props' order).
func boxes_in(out: Array, lx: float, ly: float, lz: float, hx: float, hy: float, hz: float) -> void:
	if _grid_dirty:
		_regrid()
	var found := PackedInt32Array()
	for gz in range(floori(lz / GRID), floori(hz / GRID) + 1):
		for gx in range(floori(lx / GRID), floori(hx / GRID) + 1):
			var list: Variant = _grid.get(Vector2i(gx, gz))
			if list != null:
				found.append_array(list)
	if found.is_empty():
		return
	found.sort()
	var last := -1
	for i in found:
		if i == last:
			continue
		last = i
		var it := items[i]
		if it.state != State.REST or it.type in SOFT or bool(it.get("pet", false)):
			continue
		var a: Vector3 = it.at
		var s: Vector3 = it.size
		if a.x + s.x * 0.5 < lx or a.x - s.x * 0.5 > hx or a.z + s.z * 0.5 < lz or a.z - s.z * 0.5 > hz \
				or a.y + s.y < ly or a.y > hy:
			continue
		out.append([a.x - s.x * 0.5, a.y, a.z - s.z * 0.5, a.x + s.x * 0.5, a.y + s.y, a.z + s.z * 0.5, 0])


## Presentation: each model where its prop is, tumbling as it flies, turned with whoever holds it. Only the props
## that may have moved are looked at: all of them again after any prop's state changes (_changes), then just
## those still flying, held or springing back - hundreds lie still on an island, and looking at each one every
## frame cost more than anything else drawn there.
var _seen_changes := -1
var _live: Array[int] = []


func present(delta: float) -> void:
	if _seen_changes != _changes:
		_seen_changes = _changes
		_live.clear()
		for i in items.size():
			_live.append(i)
	var keep: Array[int] = []
	for i in _live:
		if i < items.size() and _present_one(items[i], delta):
			keep.append(i)
	_live = keep


## One prop's model placed; true while it still needs placing every frame (not lying still).
func _present_one(it: Dictionary, delta: float) -> bool:
	var n: Node3D = it.node
	if n == null or not is_instance_valid(n):
		return it.state != State.REST
	if it.get("merged") != null and (it.state != State.REST or float(it.get("squash", 0.0)) > 0.0 or it.at != it.rest_at):
		(it.merged as LooseMerge).release(n)  # (moving: its own model, out of the merged one)
		it.merged = null
	var at: Vector3 = it.at
	match it.state:
		State.FLY:
			it.spin = float(it.spin) + delta * 9.0 / sqrt(maxf(float(it.weight), 0.3))
			n.position = at
			n.rotation = Vector3(float(it.spin), float(it.yaw), float(it.spin) * 0.4)
		State.LIFT, State.HELD:
			var p: MapPlayer = it.holder
			n.position = at
			if p != null and is_instance_valid(p):
				it.yaw = DetMath.atan2(-p.face_dir.z, p.face_dir.x) + PI * 0.5
			n.rotation = Vector3(0.0, float(it.yaw), 0.0)
		_:
			it.spin = 0.0
			it.yaw = it.yaw0  # (at rest the way it grew: its box is that way round)
			n.position = at
			n.rotation = Vector3(0.0, float(it.yaw), 0.0)
	var sq := float(it.get("squash", 0.0))  # (a mushroom just bounced off: squashed flat and springing back)
	if sq > 0.0:
		it.squash = maxf(sq - delta, 0.0)
		var k := DetMath.sin(sq / SPRING_SQUASH * PI) * 0.35
		n.scale = Vector3(1.0 + k * 0.6, 1.0 - k, 1.0 + k * 0.6)
	elif n.scale != Vector3.ONE:
		n.scale = Vector3.ONE
	return it.state != State.REST or sq > 0.0


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array()
	for it in items:
		var a: Vector3 = it.at
		var vel: Vector3 = it.vel
		var holder: MapPlayer = it.holder
		v.append_array(PackedFloat64Array([it.state, a.x, a.y, a.z, vel.x, vel.y, vel.z, it.t,
			holder.slot if holder != null and is_instance_valid(holder) else -1]))
	return v
