class_name MapFollowers extends Node3D

## The rescued sprouts (Session.parade) trailing their rescuers across the 2.5D
## world map: little billboards that retrace each leader's steps and hop along,
## like Followers does in the levels. Presentation only, so it never touches
## the map's online sync.

const PX := 0.012            # world units per sprout sprite pixel (at SIZE 1)
const SIZE := 2.0            # how big they're drawn: the same size next to a player as in the levels (about 40% of them)
const STRETCH := MapPlayer.STRETCH
const STEP := 0.22           # a trail point every this far the leader walks
const GAP := 5               # trail points between two sprouts in a line
const TRAIL := 200

var _lines: Dictionary = {}   # MapPlayer -> Array[Sprout]
var map: MapData              # the island under them (their spots go on its ground), or null

var models_on := false        # each sprout as its 3D model (PropModels), with the "models" setting
const MODEL_FAR := 34.0       # past this far from the camera, its billboard (MapEnemies.MODEL_FAR)
var _trails: Dictionary = {}  # MapPlayer -> PackedVector3Array (feet positions, newest last)
var _air: Dictionary = {}     # MapPlayer -> Array of Vector2(time, height of their feet over the ground), newest last
var _pace: Dictionary = {}    # MapPlayer -> [last feet, flat speed]: how fast they're going (the pets keep up)
var _clock := 0.0


func _init() -> void:
	name = "MapFollowers"


## Who's in `p`'s line: one of each kind.
static func _variants(p: MapPlayer) -> Array:
	var on: Array = Session.parade.get(p.slot, [])
	var out := Followers.once(on)
	if out.size() != on.size():
		Session.parade[p.slot] = out
	return out


func setup(players: Array) -> void:
	models_on = Styles.models("pets")
	for p: MapPlayer in players:
		var line: Array = []
		var variants := _variants(p)
		for i in variants.size():
			var s := Sprout.new(int(variants[i]))
			add_child(s)
			s.global_position = _feet(p) + _huddle(i)
			s.use_model(models_on)
			s.grow(PetGrowth.stage_of(p.slot, s.variant))
			line.append(s)
		if not line.is_empty():
			_lines[p] = line


## The sprouts as models, or back to their billboards (Settings, or this machine running slow).
func set_models(on: bool) -> void:
	models_on = on
	for p in _lines:
		for s in _lines[p]:
			s.use_model(on)


static func _feet(p: MapPlayer) -> Vector3:
	return p.feet_at()


## Where sprout i waits before its leader has walked anywhere: a little huddle
## either side of them, a touch toward the camera so the leader doesn't hide it.
static func _huddle(i: int) -> Vector3:
	var side := -1.0 if i % 2 == 0 else 1.0
	var row := floori(i / 2.0)
	return Vector3(side * (0.66 + 0.36 * row), 0, 0.22 + 0.16 * row) * SIZE


## Where sprout i waits while its leader stands still: in a little huddle behind them (the way they face),
## two by two, clear of them.
static func _behind(p: MapPlayer, i: int) -> Vector3:
	var f := _facing(p)
	var side := Vector3(-f.z, 0.0, f.x)
	var row := floori(i / 2.0)
	return (-f * (0.7 + 0.42 * row) + side * (0.34 if i % 2 == 0 else -0.34)) * SIZE


## A spot near their leader put on the island's ground (a slope: up or down it, never inside the hill or hanging
## off it). Where the ground there is far off the leader's (a cliff edge, the sea, under a bridge, a wall), the spot
## comes in toward the leader, as far as it must; with nowhere good, it's right by their feet.
const STEP_MAX := 1.1  # (world units: how far up or down from the leader's feet a pet's spot may be)


## The up a pet stands by at `at`: a steep face's own while AntiGrav holds the players to it, as theirs is
## (MapCollide._up_at); else straight up.
func _face_up(at: Vector3) -> Vector3:
	var col := _collider()
	if col == null or not col._clings or map == null:
		return Vector3.UP
	var c := map.cell_of(at)
	return col._up_at(at) if map.has_land(c.x, c.y) and not col._is_gentle(c) else Vector3.UP


## A way over the flat, `d`, along a face with up `u` (as steep as it is there), as if that up were straight up.
static func _along(d: Vector3, u: Vector3) -> Vector3:
	if u == Vector3.UP:
		return d
	return MapPlayer.frame_of(u).transposed() * Vector3(d.x, -(u.x * d.x + u.z * d.z) / maxf(u.y, 0.1), d.z)


## The way they face over the flat of the world (on a steep face: up or down it), a unit long.
static func _facing(p: MapPlayer) -> Vector3:
	var f := p.turned(Vector3(p.face_dir.x, 0.0, p.face_dir.z))
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.01 else Vector3(0, 0, 1)


func on_ground(goal: Vector3, feet: Vector3, on_face := false) -> Vector3:
	if map == null:
		return goal
	var cave := MapCave.current
	if cave != null and cave.contains(feet):  # (down in the island's cave: in the room with them, swum to)
		return cave.keep_in(Vector3(goal.x, maxf(feet.y, cave.box.position.y), goal.z), PET_R + 0.1)
	var gc := map.cell_of(goal)
	if not map.has_land(gc.x, gc.y) and MapPlayer.water_hook.is_valid() and float(MapPlayer.water_hook.call(goal)) > -INF:
		return Vector3(goal.x, feet.y, goal.z)  # (the water: its spot is right there on the trail, swum to, not pulled in)
	for k: float in [1.0, 0.6, 0.3]:
		var at := feet.lerp(goal, k)
		var c := map.cell_of(at)
		if not map.has_land(c.x, c.y):
			continue
		var y := map.surface_y(at)
		if absf(y - feet.y) <= STEP_MAX or on_face and k == 1.0:  # (up or down a steep face they walked: right there on it)
			at.y = y
			return at
	return Vector3(goal.x, feet.y, goal.z).lerp(feet, 0.7)


## The ground under the leader's feet (their feet while over no land): where their pets' spots are measured from.
func _ground_ref(feet: Vector3) -> Vector3:
	if map == null:
		return feet
	var c := map.cell_of(feet)
	if not map.has_land(c.x, c.y):
		return feet
	return Vector3(feet.x, minf(feet.y, map.surface_y(feet)), feet.z)


## The ground under a pet (-INF over no land: it keeps its height there).
func _ground_y(at: Vector3) -> float:
	if map == null:
		return -INF
	if MapCave.current != null and MapCave.current.contains(at):
		return MapCave.current.box.position.y  # (the cave's floor, far under the island)
	var c := map.cell_of(at)
	if not map.has_land(c.x, c.y):
		var bank_of := _collider()  # (a bank coming up out of the water; deeper than a pet floats, it's all water)
		var bank := bank_of.bank_y(at.x, at.z) if bank_of != null else -INF
		if bank > -INF and MapPlayer.water_hook.is_valid() and bank >= float(MapPlayer.water_hook.call(at)) - FLOAT_SINK:
			return bank
		return -INF
	var g := map.surface_y(at)
	var col = get_parent().get("collide") if get_parent() != null else null
	if col is MapCollide:  # (on top of a pad, a step or a prop it's over, never inside it: what its leader stands on)
		g = maxf(g, (col as MapCollide).floor_at(at.x, maxf(at.y, g) + PET_STEP_UP, at.z, PET_STEP_UP + 1.0))
	return g


## Gravity: a pet in the air sinks back to the ground (falling faster the longer it falls) and lands; it never
## goes under the ground, and steps up a small rise.
const PET_GRAVITY := 9.0    # world units/s^2: slower than a player's, a soft drop
const PET_STEP_UP := 0.6    # a rise a walking pet climbs; higher than this is a wall it stops at
const PET_R := 0.24 * SIZE  # a pet's body: round, this wide a radius (under half a trail gap: STEP * GAP)
const LEADER_R := 0.34      # a player's body, for the pets to bump
const AIR_DELAY := 0.08     # each pet copies its leader's height this much later than the one ahead (a ripple)
const AIR_KEEP := 3.0       # seconds of their heights kept
const LIFT_EASE := 16.0     # how closely a pet's height keeps to the one it copies


## Sea pets swim down after their leader under the water; winged pets fly up after them as high as they go (a
## power-up's big jump, dragon wings) and hover over the water. The rest hop up a jump's height and float.
const SEA_KINDS := ["squid", "jelly", "penguin", "turtle", "seal", "otter", "crab", "narwhal", "axolotl", "whale",
	"octopus", "shark", "duckling", "frog", "walrus", "pufferfish", "seahorse"]
const FLY_KINDS := ["dragon", "ghost", "bee", "owl", "bat", "phoenix", "parrot", "griffin", "goldragon", "drakeling",
	"cockatiel", "phantling", "flamingo", "cloud", "toucan", "bluebird", "butterfly", "pegasus", "eagle"]
enum Lane { GROUND, SKY, UNDER }  # a line's three lanes: on the ground (afloat on the water); winged pets above it
                                   # always; sea pets under the water, while their leader is in it
const SKY_H := 1.7           # the sky lane: this high over the ground, or the water
const UNDER_D := 1.0         # the underwater lane: this deep (or with its leader, deeper)
const HOP_CAP := 2.2         # a walking pet's highest hop after its leader

const FLOAT_SINK := 0.16     # a swimming pet's feet this far under the surface: it sits in the water, head and back out
const BOB := 0.045           # ...bobbing up and down this much


## The ground under a pet, kept while it stands where it is (looked at again now and then: a pad can move).
func _ground_under(s: Sprout) -> float:
	var at := s.global_position
	var frame := Engine.get_process_frames()
	if absf(at.x - s.ground_at.x) > 0.01 or absf(at.z - s.ground_at.z) > 0.01 or absf(at.y - s.ground_at.y) > 0.05 \
			or frame - s.ground_when >= NEAR_EVERY:
		s.ground_at = at
		s.ground_when = frame
		s.ground = _ground_y(at)
		s.ground_lean = Vector3.INF
	return s.ground


func _fall(s: Sprout, delta: float) -> void:
	var at := s.global_position
	var g := _ground_under(s)
	var wet := float(MapPlayer.water_hook.call(at)) if MapPlayer.water_hook.is_valid() else -INF
	var afloat := wet > -INF and (g == -INF or g < wet - FLOAT_SINK)
	s.diving = false
	var up := _face_up(at) if g > -INF and not afloat else Vector3.UP
	s.slope_up = up  # (upright unless it's sat on the ground: the end of this)
	if up != Vector3.UP:  # (on a steep face with its leader: its feet on it, and hopping or flying straight out from it)
		var sky := s.lane == Lane.SKY
		var out := maxf(SKY_H, s.lift + 0.8) + sin(s._t * 3.2 + float(s.variant)) * 0.08 if sky else s.lift
		var k := 1.0 - exp(-(6.0 if sky else LIFT_EASE) * delta)
		s.swimming = false
		s.rest_y = -INF
		s.vy = 0.0
		s.hover = lerpf(s.hover, out, k)
		s.global_position.y = g if at.y <= g or not sky and at.y - g < PET_STEP_UP else lerpf(at.y, g, k)
		return
	s.hover = lerpf(s.hover, 0.0, 1.0 - exp(-6.0 * delta)) if s.hover > 0.005 else 0.0
	if s.lane == Lane.SKY:  # (a winged pet: flying along over the others, the ground's or the water's height under
		s.swimming = false    # it, and up after its leader's big jumps and flights)
		var floor_y := maxf(g, wet) if maxf(g, wet) > -INF else s.lead_y
		s.rest_y = -INF
		var high := floor_y + maxf(SKY_H, s.lift + 0.8) + sin(s._t * 3.2 + float(s.variant)) * 0.08
		s.global_position.y = lerpf(at.y, high, 1.0 - exp(-6.0 * delta))
		s.vy = 0.0
		return
	if afloat and s.lane == Lane.UNDER:  # (a sea pet: swimming along under the others, down with its leader)
		var deep := minf(wet - UNDER_D, s.lead_y + 0.2)
		if g > -INF:
			deep = maxf(deep, g + 0.05)
		var bank_col := _collider()
		if bank_col != null:  # (over the bank it's drawn on, not through it)
			deep = maxf(deep, bank_col.bank_y(at.x, at.z) + 0.05)
		deep = minf(deep, wet - FLOAT_SINK)
		s.global_position.y = lerpf(at.y, deep + sin(s._t * 1.8 + float(s.variant)) * 0.06, 1.0 - exp(-4.0 * delta))
		s.swimming = false
		s.diving = true
		s.rest_y = wet - FLOAT_SINK  # (back up to float there when its leader comes out)
		s.vy = 0.0
		return
	s.swimming = afloat and s.lift <= 0.01
	if s.swimming:  # (the sea or a pool under it: it floats at the top, bobbing, and paddles after its leader)
		s.rest_y = wet - FLOAT_SINK
		var bob := sin(s._t * 2.6 + float(s.variant) * 1.3) * BOB
		s.global_position.y = lerpf(at.y, s.rest_y + bob, 1.0 - exp(-6.0 * delta))
		s.vy = 0.0
		return
	if g == -INF and s.rest_y == -INF:
		s.rest_y = at.y
	var under := g if g > -INF else s.rest_y  # (over water: from where it floats)
	if s.lift > 0.01:  # (its leader's jump, a moment after them: up and down with it, hovering as in the levels)
		s.global_position.y = lerpf(maxf(at.y, under), under + s.lift, 1.0 - exp(-LIFT_EASE * delta))
		s.vy = 0.0
		return
	if g == -INF:
		if absf(at.y - s.rest_y) < 0.01:
			s.rest_y = at.y
		else:  # (back down to where it floats)
			s.global_position.y = lerpf(at.y, s.rest_y, 1.0 - exp(-LIFT_EASE * delta))
		s.vy = 0.0
		return
	s.rest_y = -INF
	if at.y > g + 0.005:
		s.vy -= PET_GRAVITY * delta
		at.y = maxf(at.y + s.vy * delta, g)
		if at.y <= g:
			s.vy = 0.0
		s.global_position = at
	else:
		s.vy = 0.0
		if at.y != g:
			s.global_position.y = g
		if s.ground_lean == Vector3.INF:
			s.ground_lean = MapPlayer.lean_toward(_ground_normal(at)) if absf(g - map.surface_y(at)) < 0.05 else up
		s.slope_up = s.ground_lean  # (sat on the island's slope, not a pad or a prop: leaning with it)


## The island's ground's slope under a point (its normal); straight up in the cave or off the island.
func _ground_normal(at: Vector3) -> Vector3:
	if map == null or MapCave.current != null and MapCave.current.contains(at):
		return Vector3.UP
	const E := 0.25
	var dx := map.surface_y(at - Vector3(E, 0, 0)) - map.surface_y(at + Vector3(E, 0, 0))
	var dz := map.surface_y(at - Vector3(0, 0, E)) - map.surface_y(at + Vector3(0, 0, E))
	return Vector3(dx, 2.0 * E, dz).normalized()


## Bodies: pets push each other apart (and step round the players), each line and every line on the map; a pet
## won't be pushed up a wall. Two passes a frame over a grid of buckets (a pet only checks its neighbours).
func _collide(_delta: float) -> void:
	var all: Array[Sprout] = []
	for p: MapPlayer in _lines:
		if not is_instance_valid(p) or p.diving or p.popping:
			continue
		for s: Sprout in _lines[p]:
			if s.visible and not s.held and not s.flying:
				all.append(s)
	if all.is_empty():
		return
	var players: Array[Vector3] = []
	for p: MapPlayer in _lines:
		if is_instance_valid(p) and p.visible:
			players.append(_feet(p))
	var were := PackedVector3Array()
	var lanes := PackedInt32Array()
	for s in all:
		were.append(s.global_position)
		lanes.append(s.lane)
	var feet := PackedVector3Array(players)
	if _still_apart and were == _apart_were and feet == _apart_feet:
		return  # (nobody's moved since they were last found clear of each other)
	_apart_were = were
	_apart_feet = feet
	var now := _apart(were, lanes, feet, PET_R * 2.0, PET_R + LEADER_R, 2)
	_still_apart = now == were
	if _still_apart:
		return
	for i in all.size():
		if now[i].distance_squared_to(were[i]) < 1e-8:
			continue
		var s := all[i]
		var to := now[i]
		if _in_solid(s.near, to) and not _in_solid(s.near, were[i]):
			continue  # (a rock that way: not shoved into it)
		var g := _ground_y(to)
		if g > -INF and g > were[i].y + PET_STEP_UP:
			continue  # (a wall that way: it stays put)
		if g > -INF and to.y < g:
			to.y = g
		s.global_position = to


var _still_apart := false
var _apart_were := PackedVector3Array()
var _apart_feet := PackedVector3Array()
var _spread_in := PackedVector3Array()    # (the last spread's spots, before and after)
var _spread_out := PackedVector3Array()
var _spread_feet := PackedVector3Array()


## Round bodies at `at` (flat; `lanes`: only ones in the same lane meet) pushed `gap` apart, and the ground lane's
## `reach` clear of the players: where they end up. Swept along x, each against the few just beyond it.
static func _apart(at: PackedVector3Array, lanes: PackedInt32Array, feet: PackedVector3Array, gap: float, reach: float, passes: int) -> PackedVector3Array:
	var out := at.duplicate()
	var n := at.size()
	var most := maxf(gap, reach)
	var order := PackedInt64Array()
	order.resize(n + feet.size())
	var tall := PET_R * 1.6
	for pass_i in passes:
		for i in n:
			order[i] = (int((out[i].x + 4096.0) * 1024.0) << 12) | i
		for i in feet.size():
			order[n + i] = (int((feet[i].x + 4096.0) * 1024.0) << 12) | (n + i)
		order.sort()
		var moved := false
		for oi in order.size():
			var i := order[oi] & 4095
			var a := out[i] if i < n else feet[i - n]
			for oj in range(oi + 1, order.size()):
				var j := order[oj] & 4095
				var b := out[j] if j < n else feet[j - n]
				var dx := b.x - a.x
				if dx > most:
					break
				var dz := b.z - a.z
				if absf(dz) >= most:
					continue
				var far2 := dx * dx + dz * dz
				if i < n and j < n:
					if far2 >= gap * gap or lanes[i] != lanes[j] or absf(a.y - b.y) > tall:
						continue  # (one over the other: a ledge above, or another lane)
					var len := sqrt(far2)
					var w := Vector2(dx, dz) / len if len > 0.001 else Vector2(cos(float(i) * 2.4), sin(float(i) * 2.4))
					w *= (gap - len) * 0.5
					a.x -= w.x
					a.z -= w.y
					out[i] = a
					out[j] = Vector3(b.x + w.x, b.y, b.z + w.y)
					moved = true
				elif i < n or j < n:
					var pet := i if i < n else j
					if far2 >= reach * reach or lanes[pet] != Lane.GROUND or absf(a.y - b.y) > 1.2:
						continue
					var len2 := sqrt(far2)
					var w2 := (Vector2(dx, dz) / len2 if len2 > 0.001 else Vector2(1, 0)) * (reach - len2)
					if pet == i:
						a.x -= w2.x
						a.z -= w2.y
						out[i] = a
					else:
						out[j] = Vector3(b.x + w2.x, b.y, b.z + w2.y)
					moved = true
		if not moved:
			break
	return out


## Never under the ground while on its way (gliding between spots it could cut through a bump).
func _keep_above(s: Node3D) -> void:
	if map == null:
		return
	var at := s.global_position
	var c := map.cell_of(at)
	if map.has_land(c.x, c.y):
		var y := map.surface_y(at)
		if at.y < y and y - at.y < STEP_MAX * 2.0:
			s.global_position = Vector3(at.x, y, at.z)


## Solid things in a pet's way - boulders, rocks, stumps, a box at rest: anything too tall to step up onto (a pad or a
## low rock it hops up on is fine). Each pet keeps the boxes round it (MapCollide.solids_near), looked at again every
## few frames (each pet on a frame of its own) or once it's walked off from where it looked, so a frame's checks are
## a few sums against a short list, mostly empty, and not a look round the world.
const BODY_R := 0.3       # a pet's body against a solid box (flat, each way)
const BODY_H := 0.8       # ...and its height: a box over its head (a bridge, a branch) is no wall
const NEAR_R := 3.0       # how far round it a pet keeps the boxes
const NEAR_EVERY := 8     # frames between two looks
const NEAR_MOVE := 1.0    # ...or sooner, once it's this far from where it looked
const GOAL_MOVE := 0.2    # its goal moved this far: checked again (a goal off its own list is looked at alone)
const DETOUR_KEEP := 0.6  # seconds a pet keeps going round the same side of a thing it walked into
const GOAL_RINGS: Array[float] = [0.45, 0.8, 1.2, 1.7, 2.3]  # where it looks for a clear spot by a goal in a rock


const GIVE_UP := 1.5      # seconds without getting any nearer its spot: it stands where it is till the spot moves


func _collider() -> MapCollide:
	var c = get_parent().get("collide") if get_parent() != null else null
	return c as MapCollide if c is MapCollide else null


## A body at `at` (its feet) is inside one of `near`'s boxes: one taller than a step up from its feet, not over its head.
static func _in_solid(near: Array, at: Vector3) -> bool:
	for b: Array in near:
		if at.x + BODY_R > float(b[0]) and at.x - BODY_R < float(b[3]) and at.z + BODY_R > float(b[2]) \
				and at.z - BODY_R < float(b[5]) and float(b[4]) > at.y + PET_STEP_UP and float(b[1]) < at.y + BODY_H:
			return true
	return false


## Its boxes, looked at again when it's due (NEAR_EVERY, NEAR_MOVE).
func _look_round(s: Sprout, col: MapCollide, frame: int) -> void:
	var at := s.global_position
	if s.near_at != Vector3.INF and (frame + s.get_instance_id()) % NEAR_EVERY != 0 \
			and Vector2(at.x - s.near_at.x, at.z - s.near_at.z).length() < NEAR_MOVE and absf(at.y - s.near_at.y) < 1.0:
		return
	s.near = col.solids_near(at.x, at.z, NEAR_R, at.y - 2.0, at.y + 4.0, false)  # (a boss arena's walls: they walk through, after their leader)
	s.near_at = at


## Its goal, or (in something solid) the nearest clear spot round it - of the nearest ring, the one nearest the pet,
## so it waits on its own side; with none, where it is. Worked out again only when the goal moves (GOAL_MOVE) or
## its boxes are looked at again.
func _clear_goal(s: Sprout, col: MapCollide, frame: int) -> Vector3:
	var goal := s.goal
	if s.goal_raw != Vector3.INF and goal.distance_to(s.goal_raw) < GOAL_MOVE and (frame + s.get_instance_id()) % NEAR_EVERY != 0:
		return s.goal_ok if s.goal_ok != Vector3.INF else goal
	s.goal_raw = goal
	s.goal_ok = goal
	var near := s.near  # (its own list covers a goal near it; one further off is looked at alone)
	var off := Vector2(goal.x - s.near_at.x, goal.z - s.near_at.z).length() if s.near_at != Vector3.INF else INF
	if off > NEAR_R - BODY_R - 0.1 or absf(goal.y - s.near_at.y) > 1.5:
		near = col.solids_near(goal.x, goal.z, BODY_R + 0.1, goal.y - 1.0, goal.y + 3.0, false)
	if not _in_solid(near, goal):
		return goal
	near = col.solids_near(goal.x, goal.z, GOAL_RINGS[GOAL_RINGS.size() - 1] + BODY_R + 0.1, goal.y - 1.0, goal.y + 3.0, false)
	var me := s.global_position
	var land := map != null and map.has_land(map.cell_of(goal).x, map.cell_of(goal).y)
	for r: float in GOAL_RINGS:
		var best := Vector3.INF
		var best_d := INF
		for k in 12:
			var a := float(k) * TAU / 12.0
			var at := goal + Vector3(cos(a), 0.0, sin(a)) * r
			if _in_solid(near, at):
				continue
			if land:
				var c := map.cell_of(at)
				if not map.has_land(c.x, c.y) or absf(map.surface_y(at) - goal.y) > PET_STEP_UP:
					continue
			var d := Vector2(at.x - me.x, at.z - me.z).length_squared()
			if d < best_d:
				best = at
				best_d = d
		if best != Vector3.INF:
			var g := _ground_y(best)
			if g > -INF and absf(g - goal.y) <= PET_STEP_UP:
				best.y = g
			s.goal_ok = best
			return best
	s.goal_ok = Vector3(me.x, goal.y, me.z)
	return s.goal_ok


## This frame's step (from `was`) ran into something solid: it slides along its side the way it was going, or
## (walking straight at it) round it, keeping to one side a while; with no way, it waits. One already inside
## something (put down there) walks out as it likes.
func _steer(s: Sprout, was: Vector3, delta: float) -> void:
	s.detour_t = maxf(s.detour_t - delta, 0.0)
	var to := s.global_position
	if s.near.is_empty() or not _in_solid(s.near, to) or _in_solid(s.near, was):
		return
	var d := Vector2(to.x - was.x, to.z - was.z)
	var len := d.length()
	if len < 0.0001:
		s.global_position = was
		return
	var tries: Array[Vector3] = []  # (along its side, at the same pace: the way it was mostly going first)
	var slide_x := Vector3(was.x + signf(d.x) * len, to.y, was.z)
	var slide_z := Vector3(was.x, to.y, was.z + signf(d.y) * len)
	var n := Vector2(-d.y, d.x)  # (square to the way it was going, the same length; the side its spot's on first)
	var side := s.detour
	var going_round := s.detour_t > 0.0 and side != 0.0
	if not going_round:
		var lean := n.dot(Vector2(s.goal.x - was.x, s.goal.z - was.z))
		side = (1.0 if s.get_instance_id() % 2 == 0 else -1.0) if absf(lean) < 0.0001 else signf(lean)
	for t: Array in ([[d.x, slide_x], [d.y, slide_z]] if absf(d.x) >= absf(d.y) else [[d.y, slide_z], [d.x, slide_x]]):
		if absf(float(t[0])) < len * 0.3:
			continue
		var slide: Vector3 = t[1]
		if going_round and Vector2(slide.x - was.x, slide.z - was.z).dot(n * side) < -0.0001:
			continue  # (going round one side: never slid back the other way, to the middle - it'd sway there for ever)
		tries.append(slide)
	for sd: float in [side, -side]:  # (straight at it: round it, one side or the other)
		tries.append(Vector3(was.x + n.x * sd, to.y, was.z + n.y * sd))
	for i in tries.size():
		if not _in_solid(s.near, tries[i]):
			s.global_position = tries[i]
			if i >= tries.size() - 2:
				s.detour = side if i == tries.size() - 2 else -side
				s.detour_t = DETOUR_KEEP
			return
	s.global_position = was


## Never inside their leader: a goal closer than CLEAR (flat) is pushed out to it, on its own side.
const CLEAR := 0.62 * SIZE


static func _clear_of(goal: Vector3, feet: Vector3, i: int) -> Vector3:
	var off := Vector2(goal.x - feet.x, goal.z - feet.z)
	if off.length() >= CLEAR:
		return goal
	var dir := off.normalized() if off.length() > 0.01 else Vector2(_huddle(i).x, _huddle(i).z).normalized()
	off = dir * CLEAR
	return Vector3(feet.x + off.x, goal.y, feet.z + off.y)


## `p` dropped out: their line goes with them.
func remove(p: MapPlayer) -> void:
	_holding.erase(p)
	for idx: int in _bound.keys():
		if _bound[idx][0] == p:
			_bound.erase(idx)
	for s in _lines.get(p, []):
		s.queue_free()
	_lines.erase(p)
	_trails.erase(p)
	_air.erase(p)
	_pace.erase(p)
	_stood_at.erase(p)
	_trail_n.erase(p)


## `p`'s line changed (the inventory's Pets tab): build it again from Session.parade.
func rebuild(p: MapPlayer) -> void:
	# (the pets still in it stay just where they are, as they are - a hat or a costume changed rebuilds it too,
	# and nobody should jump about; only ones new to the line pop in by their leader, and ones sent home go)
	var keep := {}  # variant -> [Sprouts]
	for s: Sprout in _lines.get(p, []):
		if not is_instance_valid(s):
			continue
		if not keep.has(s.variant):
			keep[s.variant] = []
		(keep[s.variant] as Array).append(s)
	_lines.erase(p)
	var line: Array = []
	var variants := _variants(p)
	for i in variants.size():
		var v := posmod(int(variants[i]), Followers.VARIANTS)
		var old: Array = keep.get(v, [])
		if not old.is_empty():
			line.append(old.pop_front())
			continue
		var s := Sprout.new(int(variants[i]))
		add_child(s)
		s.global_position = _feet(p) + _huddle(i)
		s.use_model(models_on)
		s.grow(PetGrowth.stage_of(p.slot, s.variant))
		line.append(s)
	var held := holding(p)
	for left: Array in keep.values():
		for s: Sprout in left:
			if s == held:
				_holding.erase(p)
				p.pet_held = null
			if s.item >= 0:
				_bound.erase(s.item)  # (its prop flies on unseen, and is spent as ever)
			s.queue_free()
	if not line.is_empty():
		_lines[p] = line


## Pet `v` in `slot`'s line gained a level (PetGrowth.say), as the levels' line shows it (Followers.grew).
func grew(slot: int, v: int, new_stage: bool) -> void:
	for p: MapPlayer in _lines:
		if not is_instance_valid(p) or p.slot != slot:
			continue
		for s: Sprout in _lines[p]:
			if not is_instance_valid(s) or s.variant != v:
				continue
			s.grow(PetGrowth.stage_of(slot, v))
			var at := s.global_position + Vector3(0, 0.5, 0)
			Vfx.spawn("sparkle", at, -1, {scale = 1.3 if new_stage else 0.8})
			if new_stage:
				s.show_off()
				s.confetti(40)
				Sfx.play(&"star", at, 1.2)
				Vfx.spawn("firework_a", at + Vector3(0, 1.2, 0))
			else:
				s.confetti()
				Sfx.play(&"pop", at, 1.6)
			return


const CUDDLE_REACH := 2.6
var _cuddle := {}  # slot -> seconds they've crouched still


## Crouched still by their pets, as in the levels (Followers._cuddling). Only shows.
func _cuddling(p: MapPlayer, line: Array, delta: float) -> void:
	if p.mode != MapPlayer.Mode.CROUCH or not p.grounded() or holding(p) != null or float((_pace.get(p, [0, 0.0]) as Array)[1]) > 0.6:
		_cuddle.erase(p.slot)
		return
	var t := float(_cuddle.get(p.slot, 0.0)) + delta
	_cuddle[p.slot] = t
	if t < PetGrowth.CUDDLE_AFTER:
		return
	_cuddle[p.slot] = t - PetGrowth.CUDDLE_EACH
	var best: Sprout = null
	for s: Sprout in line:
		if is_instance_valid(s) and s.visible and not s.held and not s.flying and s.global_position.distance_to(p.global_position) < CUDDLE_REACH \
				and (best == null or s.global_position.distance_to(p.global_position) < best.global_position.distance_to(p.global_position)):
			best = s
	if best != null:
		best.cuddled()
		Vfx.spawn("hearts", best.global_position + Vector3(0, 0.8, 0), -1, {scale = 0.6})
		Sfx.play(&"pop", best.global_position, 1.7)


const SMELLS := ["secret_hat", "captive", "golden_sprout", "medal", "scroll"]
var _nose := {}   # slot -> seconds to its next sniff
var _smelt := {}  # [slot, what] -> said already


## A buddy with a nose for secrets, as in the levels (Followers._sniff). Only shows.
func _sniff(p: MapPlayer, line: Array, delta: float) -> void:
	_nose[p.slot] = float(_nose.get(p.slot, 1.0)) - delta
	if float(_nose[p.slot]) > 0.0:
		return
	_nose[p.slot] = Followers.SNIFF_SLOW
	var buddy: Sprout = null
	var who := PetGrowth.sniffer_of(p.slot)
	for s: Sprout in line:
		if is_instance_valid(s) and s.visible and s.variant == who:
			buddy = s
	var w := get_parent()
	if buddy == null or w == null:
		return
	var at := p.global_position
	var reach := PetGrowth.sniff_reach(p.pet_sniff) * MapPlayer.MAP_SCALE * ISLE_NOSE
	var best := Vector3.INF
	var best_d := reach
	var things: Variant = w.get(&"things")
	if things is MapThings:
		for th: Dictionary in (things as MapThings).things:
			if str(th.type) in SMELLS and not th.on and at.distance_to(th.at) < best_d:
				best = th.at
				best_d = at.distance_to(th.at)
	var chests: Variant = w.get(&"_chests")
	if chests is Array:
		for c: Dictionary in chests:
			if not c.opened and at.distance_to(c.at) < best_d:
				best = c.at
				best_d = at.distance_to(c.at)
	var buried := false
	var digs: Variant = w.get(&"digs")
	if digs is PetDigs:
		(digs as PetDigs).show_near(at, reach)
		var dig: Variant = (digs as PetDigs).nearest(at, best_d)
		if dig != null:
			best = dig
			best_d = at.distance_to(dig)
			buried = true
	if best == Vector3.INF:
		return
	var warm := 1.0 - clampf(best_d / reach, 0.0, 1.0)
	_nose[p.slot] = lerpf(Followers.SNIFF_SLOW, Followers.SNIFF_FAST, warm)
	var from := buddy.global_position + Vector3(0, 0.7, 0)
	var way := best + Vector3(0, 0.4, 0) - from
	for k in 3:
		if way.length() > 0.8 * k + 0.3:
			Vfx.spawn("sparkle", from + way.limit_length(0.9 + 1.0 * k), -1, {scale = 0.8 - 0.14 * k})
	buddy.hop_once()
	var hud: Variant = w.get(&"hud")
	Followers._say_smell(hud if hud is Hud else null, p.slot, buddy.variant, [p.slot, Vector3i((best * 4.0).round())], buried,
		best_d < PetDigs.REACH_3D * 1.3, _smelt)
	if warm > 0.5:
		Sfx.play(&"pop", buddy.global_position, 1.4 + warm * 0.8)


const ISLE_NOSE := 2.2  # (an island's a lot bigger than a level: it smells this much further out there)


## Fast travel moved everyone: the sprouts hop straight into a huddle around
## their leader at the new spot (no walking back across the map).
func teleport() -> void:
	_trails.clear()
	for p: MapPlayer in _lines:
		if not is_instance_valid(p):
			continue
		var line: Array = _lines[p]
		for i in line.size():
			line[i].global_position = _feet(p) + _huddle(i)
			line[i].aim = Vector3.INF


func _exit_tree() -> void:
	_views = []


static var _views: Array = []  # this frame's views (WorldMap.view_cameras): a pet in none of them isn't posed
const PET_ROOM := 2.5          # as far as any pet's model reaches, hopping or flying


func _process(delta: float) -> void:
	var vp := get_viewport()
	var cam: Camera3D = vp.get_camera_3d() if vp != null else null
	var world := get_parent()
	_views = world.call(&"view_cameras") if cam != null and world != null and world.has_method(&"view_cameras") else []
	var walking: Array[Sprout] = []  # (the pets following on foot this frame: their spots spread, then they go)
	_clock += delta
	for p: MapPlayer in _lines:
		if not is_instance_valid(p):
			continue
		if p.diving:
			_let_go(p)
			_dive(p, delta)
			continue
		if p.popping:
			_pop_out(p, delta)
			continue
		for s in _lines[p]:
			s.visible = p.beam_k < 0.5  # beamed along with their leader
		_pet_grab(p, delta)
		if p.pet_sniff > 0:
			_sniff(p, _lines[p], delta)
		_cuddling(p, _lines[p], delta)
		var feet := _feet(p)
		var line: Array = _lines[p]
		if MapCave.current != null and p.beam_k < 0.5:  # (beamed into the island's cave, or back out: they come too)
			var lead_in := MapCave.current.contains(feet)
			var moved := false
			for i in line.size():
				var s: Sprout = line[i]
				if not s.held and not s.flying and MapCave.current.contains(s.global_position) != lead_in:
					s.global_position = MapCave.current.keep_in(feet + _huddle(i), PET_R + 0.1) if lead_in else feet + _huddle(i)
					s.aim = Vector3.INF
					s.rest_y = -INF
					moved = true
			if moved:
				_trails.erase(p)
		var base := _ground_ref(feet)  # (the ground under the leader: the pets' spots are on the ground...)
		var air: Array = _air.get(p, [])  # (...and their height over it, a pet's a moment after the one ahead's)
		air.append(Vector2(_clock, 0.0 if p.grounded() else maxf(feet.y - base.y, 0.0) * p.ground_up.y))  # (stood on a pad, a step, a prop: no jump, they stay on the ground)
		while air.size() > 2 and (air[1] as Vector2).x < _clock - AIR_KEEP:
			air.pop_front()
		_air[p] = air
		var pace: Array = _pace.get(p, [feet, 0.0])
		var went := Vector2(feet.x - (pace[0] as Vector3).x, feet.z - (pace[0] as Vector3).z).length() / maxf(delta, 0.001)
		var speed := 0.0 if went > 60.0 else lerpf(float(pace[1]), went, 1.0 - exp(-8.0 * delta))  # (a teleport isn't a pace)
		_pace[p] = [feet, speed]
		var trail: PackedVector3Array = _trails.get(p, PackedVector3Array())
		if trail.is_empty():  # (a new line, or just teleported: a trail laid out behind them to start on)
			trail = _seed_trail(p, base, line.size())
		# Like the levels' trail: it only grows as the leader walks (flat distance), so jumping, turning round or
		# standing still leaves every pet where it is, and walking off they follow in your footsteps.
		var last := trail[trail.size() - 1]
		if Vector2(last.x - base.x, last.z - base.z).length() > JUMP_FAR:  # (beamed, respawned: they pop along)
			trail = _seed_trail(p, base, line.size())
			for i in line.size():
				line[i].global_position = _feet(p) + _huddle(i)
				line[i].aim = Vector3.INF
			last = trail[trail.size() - 1]
		var grew := false
		var face := p.ground_up != Vector3.UP  # (on a steep face: measured along it, so the line's no longer than on the flat)
		if (last.distance_to(base) if face else Vector2(last.x - base.x, last.z - base.z).length()) > STEP:
			trail.append(base)
			grew = true
			if trail.size() > maxi(TRAIL, _need(line.size())):
				trail = trail.slice(trail.size() - maxi(TRAIL, _need(line.size())))
		if trail.size() < _need(line.size()):  # (too short for the whole line: it runs on back the way it came)
			trail = _extend_back(p, trail, base, line.size())
		_trails[p] = trail
		var stood := feet == _feet_were(p) and trail.size() == int(_trail_n.get(p, -1)) and not face and p.grounded()  # (their leader hasn't stirred: nor have the spots)
		_stood_at[p] = feet
		_trail_n[p] = trail.size() if not grew else -1
		var in_lane := [0, 0, 0]  # (how many pets in each lane so far: each lane a single file of its own)
		for i in line.size():
			var s: Sprout = line[i]
			if s.held or s.flying:  # (in its leader's arms, or thrown: _pet_grab moves it, and the rest close up)
				continue
			s.lane = Lane.SKY if s.flier else (Lane.UNDER if s.sea and p.in_water else Lane.GROUND)
			var n: int = in_lane[s.lane]
			in_lane[s.lane] = n + 1
			var goal := s.trail_goal
			if not stood or s.trail_n != n or goal == Vector3.INF:
				var k := maxi(trail.size() - 1 - (n + 1) * GAP, 0)
				var spot := trail[k] if face and trail[k].distance_to(feet) >= CLEAR else _clear_of(trail[k], feet, n)
				goal = on_ground(spot, base, face or _face_up(spot) != Vector3.UP)
				s.trail_goal = goal
				s.trail_n = n
			s.blend = Styles.model_blend(Styles.swap_distance(cam, s.global_position)) if cam != null else 0.0
			s.far = s.blend >= 1.0
			s.goal = goal
			s.lift = _air_at(air, _clock - AIR_DELAY * (i + 1))
			if not s.flier:  # (a walker hops up after a jump; only a winged pet flies up after a high one, or flight)
				s.lift = minf(s.lift, HOP_CAP)
			s.lead_y = feet.y
			s.pace = speed
			walking.append(s)
	_spread(walking)
	var col := _collider()
	var frame := Engine.get_process_frames()
	var about := false  # (someone's on the move)
	for s in walking:
		if s.settled and s.goal == s.settled_goal and s.lift <= 0.01 and s.lane == Lane.GROUND and s.global_position == s.settled_at \
				and (frame + s.get_instance_id()) % NEAR_EVERY != 0:
			s.stand(delta)
			continue
		var spot_now := s.goal
		if spot_now != s.settled_goal:
			s.nearest = INF
			s.waited = 0.0
		elif s.waited > GIVE_UP and s.lift <= 0.01 and s.lane == Lane.GROUND and not s.swimming:  # (others stand in its way: it waits
			s.stand(delta)                                                                          # here, not jostling for its spot)
			if (frame + s.get_instance_id()) % NEAR_EVERY == 0:
				_fall(s, delta)
			s.settled_at = s.global_position
			continue
		if col != null:  # (a goal in a boulder, a rock, a stump: it waits at the nearest clear spot by it instead)
			_look_round(s, col, frame)
			s.goal = _clear_goal(s, col, frame)
		if s.aim == Vector3.INF:
			s.aim = s.global_position
		# (a spot that jumps eases over, not snaps; one going along the trail is kept up with at the leader's pace)
		var to_goal := s.goal - s.aim
		var along := (s.pace * 1.15 + 0.5) * delta
		if to_goal.length() <= along:
			s.aim = s.goal
		else:
			s.aim += to_goal.normalized() * along
			s.aim = s.aim.lerp(s.goal, 1.0 - exp(-AIM_EASE * delta))
		var was := s.global_position
		s.follow(s.aim, delta)
		if col != null:  # (never into something solid: along its side, or round it)
			_steer(s, was, delta)
		var g := _ground_under(s)
		if g > -INF and g > was.y + PET_STEP_UP and _face_up(s.global_position) == Vector3.UP:  # (a wall that way: it waits at its foot)
			s.global_position = was
		_fall(s, delta)
		s.settled = s.global_position == was and s.aim == s.goal and not s.swimming and not s.diving and s.lane == Lane.GROUND \
			and s.lift <= 0.01 and s.hover == 0.0 and s._up == s.slope_up
		s.settled_goal = spot_now
		s.settled_at = was
		var left := Vector2(s.goal.x - s.global_position.x, s.goal.z - s.global_position.z).length()
		if left < s.nearest - 0.02:
			s.nearest = left
			s.waited = 0.0
		else:
			s.waited += delta
		about = about or not s.settled
	if about:
		_collide(delta)


var _stood_at := {}  # MapPlayer -> where their feet were last frame
var _trail_n := {}   # ...and how long their trail was


func _feet_were(p: MapPlayer) -> Vector3:
	return _stood_at.get(p, Vector3.INF)


## Your own pets in your arms and thrown. The game (MapCarry.pet_pickup) makes a pet a light prop while it's held or
## in the air: crouched, stood still on the ground, hands free, GRAB, and it's yours to throw as any prop - the arc
## preview, the lock-on, knocking enemies down. This only draws it: the nearest sprout of your line is bound to that
## prop, hops up into your arms while you lift it, flies where it flies (spinning), and where it lands goes back
## into your line.
const PET_STILL := 1.2         # slower than this (world units/s) counts as still (MapCarry.pet_pickup)
const PET_HOP := 0.36          # its hop up into your arms (s)
const PET_FLY_GRAVITY := 15.0  # (hopping down out of your arms: _let_go)
const PET_FLY_MAX := 4.0       # a hop down that never comes down (off the island) - back by its leader after this
const PET_CATCH_UP := 0.12     # thrown from your arms: it eases up onto the prop's arc this long, no jump
var _holding := {}             # MapPlayer -> the Sprout in their arms
var _bound := {}               # MapCarry item index -> [MapPlayer, Sprout]: a pet prop and the sprout drawn for it


func holding(p: MapPlayer) -> Sprout:
	var s: Sprout = _holding.get(p)
	return s if s != null and is_instance_valid(s) and s.held else null


func _carry() -> MapCarry:
	var c = get_parent().get("carry") if get_parent() != null else null
	return c as MapCarry if c is MapCarry else null


## Each frame for `p`: their pet prop (MapCarry) gets a sprout if it hasn't one, and every sprout bound to one of
## theirs is drawn where its prop is - in their arms, in the air, or (landed) back into the line.
func _pet_grab(p: MapPlayer, delta: float) -> void:
	var carry := _carry()
	var line: Array = _lines.get(p, [])
	if carry != null:
		var it := carry.held_by(p)
		if not it.is_empty() and bool(it.get("pet", false)):
			var idx := p.held_item
			var b: Array = _bound.get(idx, [])
			if not b.is_empty() and (b[0] != p or not is_instance_valid(b[1])):
				_unbind(idx)
				b = []
			if b.is_empty():
				var s := _nearest_free(p, line)
				if s != null:
					s.held = true
					s.flying = false
					s.hop = 0.0
					s.hop_from = s.global_position
					s.item = idx
					_bound[idx] = [p, s]
					_holding[p] = s
					p.pet_held = s
					p.pet_hop = 0.0
					Sfx.play(&"jump", s.global_position, 1.6)
	for idx: int in _bound.keys():
		var b: Array = _bound[idx]
		if b[0] != p:
			continue
		var s: Sprout = b[1]
		if not is_instance_valid(s) or carry == null or idx >= carry.items.size():
			_bound.erase(idx)
			continue
		var it: Dictionary = carry.items[idx]
		match it.state:
			MapCarry.State.LIFT, MapCarry.State.HELD:
				if it.holder != p:  # (someone else's now: it was put down and picked up again in between)
					_unbind(idx)
					continue
				_in_arms(p, s, delta)
			MapCarry.State.FLY:
				if s.held:  # (thrown, or knocked out of your arms)
					s.held = false
					if s.has_meta(&"landed_in_arms"):
						s.remove_meta(&"landed_in_arms")
					s.flying = true
					s.fly_t = 0.0
					s.hop_from = s.global_position
					if _holding.get(p) == s:
						_holding.erase(p)
					if p.pet_held == s:
						p.pet_held = null
				s.fly_t += delta
				var at: Vector3 = it.at
				var k := clampf(s.fly_t / PET_CATCH_UP, 0.0, 1.0)
				s.global_position = s.hop_from.lerp(at, k) if k < 1.0 else at
				var spin := s.fly_t * TAU * 1.6
				s.sprite.rotation.z = spin
				if s.model != null:
					s.model.rotation.x = spin
			_:  # (landed: spent, back into the line from there)
				_unbind(idx, it.at)
	if holding(p) == null and p.pet_held != null:
		p.pet_held = null
	for s: Sprout in line:
		if s.flying and s.item < 0:
			_fly(p, s, delta)


## The sprout of `p`'s line nearest them that's free to hop up (not in arms, not in the air, not beamed off).
func _nearest_free(p: MapPlayer, line: Array) -> Sprout:
	var feet := _feet(p)
	var best: Sprout = null
	var best_d := INF
	for s: Sprout in line:
		if not is_instance_valid(s) or s.held or s.flying or s.item >= 0:
			continue
		var at := s.global_position
		var d := Vector2(at.x - feet.x, at.z - feet.z).length() + absf(at.y - feet.y) * 2.0
		if d < best_d:
			best = s
			best_d = d
	return best


## Lifting it, then holding it: it hops up from where it stood into your arms, and stays there.
func _in_arms(p: MapPlayer, s: Sprout, delta: float) -> void:
	s.held = true
	s.flying = false
	_holding[p] = s
	p.pet_held = s
	s.hop = minf(s.hop + delta / PET_HOP, 1.0)
	p.pet_hop = s.hop
	var arms := _arms(p)
	var u := s.hop
	var e := u * u * (3.0 - 2.0 * u)
	s.global_position = s.hop_from.lerp(arms, e) + p.ground_up * 0.9 * 4.0 * u * (1.0 - u)
	s.carried_pose(p, delta)
	if u >= 1.0 and not s.has_meta(&"landed_in_arms"):
		s.set_meta(&"landed_in_arms", true)
		Sfx.play(&"pop", arms, 1.5)


## The sprout drawn for prop `idx` goes free: where it landed (`at`), afloat on water there, or (lost in the sea or
## a pit) back by its leader. With no `at`, from wherever it is.
func _unbind(idx: int, at := Vector3.INF) -> void:
	var b: Array = _bound.get(idx, [])
	_bound.erase(idx)
	if b.is_empty():
		return
	var p: MapPlayer = b[0]
	var s: Sprout = b[1]
	if is_instance_valid(p):
		if _holding.get(p) == s:
			_holding.erase(p)
		if p.pet_held == s:
			p.pet_held = null
	if not is_instance_valid(s):
		return
	s.item = -1
	s.held = false
	if s.has_meta(&"landed_in_arms"):
		s.remove_meta(&"landed_in_arms")
	if at == Vector3.INF:
		at = s.global_position
	var wet := float(MapPlayer.water_hook.call(at)) if MapPlayer.water_hook.is_valid() else -INF
	var g := _ground_y(at)
	if wet > -INF and (g == -INF or wet > g) and at.y <= wet + 0.05:
		at.y = wet
		s.rest_y = wet
		var fx = get_parent().get("water_fx") if get_parent() != null else null
		if fx is MapWaterFx:
			(fx as MapWaterFx).splash(at, 0.6)
	elif g == -INF and is_instance_valid(p):  # (gone off the edge of everything: back by its leader)
		at = _feet(p) + _behind(p, 0)
	else:
		Sfx.play(&"land", at, 1.4)
	_landed(s, at)


func _arms(p: MapPlayer) -> Vector3:
	var f := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	f = f.normalized() if f.length_squared() > 0.01 else Vector3(0, 0, 1)
	return _feet(p) + p.turned(f * 0.42 + Vector3.UP * 0.5)


## Out of your arms without the game's say (diving into a stump): it hops down beside you.
func _let_go(p: MapPlayer) -> void:
	var s := holding(p)
	_holding.erase(p)
	p.pet_held = null
	if s == null:
		return
	if s.item >= 0:
		_bound.erase(s.item)
		s.item = -1
	s.held = false
	if s.has_meta(&"landed_in_arms"):
		s.remove_meta(&"landed_in_arms")
	s.flying = true
	s.fly_t = 0.0
	s.fly_v = Vector3(0.0, 2.5, 0.0)


## Hopping down out of your arms (_let_go): an arc, spinning, until it lands on the ground or splashes into the water.
func _fly(p: MapPlayer, s: Sprout, delta: float) -> void:
	s.fly_t += delta
	s.fly_v.y -= PET_FLY_GRAVITY * delta
	var to := s.global_position + s.fly_v * delta
	var g := _ground_y(to)
	if g > -INF and g > s.global_position.y + PET_STEP_UP and s.fly_v.y <= 0.0:  # (into a cliff's side: drops down it)
		to.x = s.global_position.x
		to.z = s.global_position.z
		s.fly_v.x = 0.0
		s.fly_v.z = 0.0
		g = _ground_y(to)
	var spin := s.fly_t * TAU * 1.6
	s.upright()
	s.sprite.rotation.z = spin
	if s.model != null:
		s.model.rotation.x = spin
	var wet := float(MapPlayer.water_hook.call(to)) if MapPlayer.water_hook.is_valid() else -INF
	if wet > -INF and (g == -INF or wet > g) and to.y <= wet and s.fly_v.y < 0.0:
		to.y = wet
		s.rest_y = wet
		_landed(s, to)
		var fx = get_parent().get("water_fx") if get_parent() != null else null
		if fx is MapWaterFx:
			(fx as MapWaterFx).splash(to, 0.6)
		return
	if g > -INF and to.y <= g and s.fly_v.y < 0.0:
		to.y = g
		_landed(s, to)
		Sfx.play(&"land", to, 1.4)
		return
	s.global_position = to
	if s.fly_t > PET_FLY_MAX:  # (gone off the edge of everything: back by its leader)
		_landed(s, _feet(p) + _behind(p, 0))


func _landed(s: Sprout, at: Vector3) -> void:
	s.global_position = at
	s.flying = false
	s.vy = 0.0
	s.aim = at
	s.sprite.rotation.z = 0.0
	if s.model != null:
		s.model.rotation.x = 0.0


## The pets' spots kept a body apart (and clear of the players): where a trail loops back on itself, or bunches by a
## cliff, two pets would want one spot and jostle there for ever; spread first, each has a spot of its own to stand
## on. The same spots in give the same spots out, so pets that have arrived stay still.
func _spread(pets: Array[Sprout]) -> void:
	if pets.size() < 2 and _lines.size() < 2:
		return
	var feet := PackedVector3Array()
	for p: MapPlayer in _lines:
		if is_instance_valid(p) and p.visible:
			feet.append(_feet(p))
	var spots := PackedVector3Array()
	var lanes := PackedInt32Array()
	for s in pets:
		spots.append(s.goal)
		lanes.append(s.lane)
	if spots != _spread_in or feet != _spread_feet or Engine.get_process_frames() % 16 == 0:  # (the same spots as last frame: the same again)
		var out := _apart(spots, lanes, feet, PET_R * 2.05, (PET_R + LEADER_R) * 1.05, 4)
		for i in out.size():  # (on the ground where they've moved to)
			var g := _ground_y(out[i])
			if g > -INF:
				out[i].y = g
		_spread_in = spots
		_spread_feet = feet
		_spread_out = out
	for i in pets.size():
		pets[i].goal = _spread_out[i]


## How high over the ground a leader's feet were at `t` (their record: [Vector2(time, height)], oldest first).
static func _air_at(air: Array, t: float) -> float:
	if air.is_empty():
		return 0.0
	for i in range(air.size() - 1, -1, -1):
		var a: Vector2 = air[i]
		if a.x <= t:
			if i == air.size() - 1:
				return a.y
			var b: Vector2 = air[i + 1]
			return lerpf(a.y, b.y, clampf((t - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0))
	return (air[0] as Vector2).y


## A line's first trail: straight back from the leader the way they face (the levels' line behind them), on the ground.
func _seed_trail(p: MapPlayer, base: Vector3, count: int) -> PackedVector3Array:
	var collide = get_parent().get("collide") if get_parent() != null else null
	var f := _facing(p)
	var face := p.ground_up != Vector3.UP
	var out := PackedVector3Array()
	var n := (count + 1) * GAP + 1
	out.resize(n)
	var last := base
	var stopped := false
	for j in range(n - 1, -1, -1):  # (out from the leader: once it runs into something solid - a stump, a rock -
		var at := on_ground(base - f * STEP * float(n - 1 - j), base, face)  # the rest wait at the last clear spot)
		if stopped or (collide is MapCollide and not (collide as MapCollide).clear_at(at.x, at.y + 0.05, at.z, 0.6, false)):
			stopped = true
			at = last
		last = at
		out[j] = at
	return out


## How many trail points a line of `count` needs (every pet a spot of its own on it).
static func _need(count: int) -> int:
	return (count + 1) * GAP + 1


## A trail made long enough for a line of `count`: more points on its old end, on the way it was heading there
## (behind the leader the way they face, with only one point).
func _extend_back(p: MapPlayer, trail: PackedVector3Array, base: Vector3, count: int) -> PackedVector3Array:
	var tail := trail[0]
	var back := Vector3.ZERO
	if trail.size() > 1:
		back = Vector3(trail[0].x - trail[1].x, 0.0, trail[0].z - trail[1].z)
	if back.length_squared() < 0.0001:
		back = -Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	back = back.normalized() if back.length_squared() > 0.0001 else Vector3(0, 0, -1)
	var more := PackedVector3Array()
	var n := _need(count) - trail.size()
	for j in n:
		more.append(on_ground(tail + back * STEP * float(n - j), base, p.ground_up != Vector3.UP))
	more.append_array(trail)
	return more


const JUMP_FAR := 6.0                   # a leader this far from their trail's end in one go moved by magic, not feet
const AIM_EASE := 5.0                    # how fast a pet's aim eases after its spot (per second)
const MAX_SPEED := MapPlayer.RUN * 1.4   # a pet's top speed catching up


## Their leader's going into a stump (WorldMap._tick_dive): the pets gather at its foot, on the side they came
## from, then once the leader's gone down it each hops up and in after them, one by one, shrinking into the hole.
const STUMP_RIM := 1.08   # (world_map.gd STUMP_RIM: the cut log's top)
const DIVE_GAP := 0.1     # between two pets' hops (closer with a long line)
const DIVE_HOP := 0.34    # each one's hop, from the ground into the stump


func _dive(p: MapPlayer, delta: float) -> void:
	var line: Array = _lines[p]
	var c := p.dive_centre
	var f := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	f = f.normalized() if f.length_squared() > 0.01 else Vector3(0, 0, -1)
	var side := Vector3(-f.z, 0.0, f.x)
	var gap := minf(DIVE_GAP, 0.5 / maxf(line.size(), 1))
	var hole := c + Vector3.UP * (STUMP_RIM - 0.15)
	for i in line.size():
		var s: Sprout = line[i]
		var row := floori(i / 2.0)
		var wait := c - f * (p.dive_r + 0.55 + 0.45 * row) + side * (0.38 if i % 2 == 0 else -0.38) * (1.0 + row * 0.3)
		var u := (p.dive_pets_t - i * gap) / DIVE_HOP if p.dive_pets_t >= 0.0 else -1.0
		if u < 0.0:
			s.visible = true
			s.scale = Vector3.ONE * SIZE
			s.rotation.y = 0.0
			s.sprite.rotation.z = 0.0
			if s.has_meta(&"dive_from"):
				s.remove_meta(&"dive_from")
			s.follow(on_ground(wait, Vector3(c.x, map.surface_y(c) if map != null else c.y, c.z)), delta)
			continue
		if u >= 1.0:
			if s.visible:
				s.visible = false
				Sfx.play(&"pop", hole, 1.1 + 0.08 * i)
			continue
		if not s.has_meta(&"dive_from"):
			s.set_meta(&"dive_from", s.global_position)
			Sfx.play(&"jump", s.global_position, 1.5 + 0.05 * i)
		var from: Vector3 = s.get_meta(&"dive_from")
		var e := u * u * (3.0 - 2.0 * u)
		s.global_position = from.lerp(hole, e) + Vector3.UP * (1.1 + STUMP_RIM * 0.5) * 4.0 * u * (1.0 - u)
		s.scale = Vector3.ONE * SIZE * (1.0 if u < 0.6 else lerpf(1.0, 0.25, (u - 0.6) / 0.4))
		var spin := u * u * TAU * 2.0  # (a little spin on the way in: two turns, whipping faster as they drop in)
		s.rotation.y = spin
		s.sprite.rotation.z = spin  # (a billboard can't turn round: it twirls instead)


## Their leader came out of a stump on arrival (WorldMap._tick_pop): after them each pet is shot out of it in turn,
## spinning and growing back to size, and lands in the huddle behind where they came down.
const POP_PET_AT := 0.34  # the first pet out this long after its leader...
const POP_PET_GAP := 0.1  # ...the rest this far apart
const POP_PET_FLY := 0.45


## A spot for a pet to land on near its leader's feet: on land (not the sea, a pool or a cliff's foot), about level
## with them, clear of `avoid` (a stump's middle) by STUMP_CLEAR, and with nothing solid there (a prop, a rock, the
## stump itself, the hill). `want` first, else round the leader ring by ring; with nowhere, right by their feet.
const STUMP_CLEAR := 1.7


func _safe_spot(want: Vector3, feet: Vector3, avoid: Vector3, i: int) -> Vector3:
	var collide = get_parent().get("collide") if get_parent() != null else null
	var tries: Array[Vector3] = [want]
	var away := Vector3(feet.x - avoid.x, 0, feet.z - avoid.z)
	var turn := atan2(away.z, away.x) if away.length_squared() > 0.01 else 0.0
	for r: float in [1.0, 1.6, 2.2, 2.9]:
		for k in 12:  # (starting on the side away from the stump, fanning round: each pet its own place in the fan)
			var a := turn + (float(k) * 0.5 + float(i) * 0.37) * (1.0 if k % 2 == 0 else -1.0)
			tries.append(feet + Vector3(cos(a), 0, sin(a)) * r)
	for t in tries:
		var at := on_ground(t, feet)
		if Vector2(at.x - avoid.x, at.z - avoid.z).length() < STUMP_CLEAR:
			continue
		if map != null:
			var c := map.cell_of(at)
			if not map.has_land(c.x, c.y) or absf(at.y - feet.y) > STEP_MAX:
				continue
		if collide is MapCollide and not (collide as MapCollide).clear_at(at.x, at.y + 0.05, at.z, 0.6, false):
			continue
		return at
	return feet


func _pop_out(p: MapPlayer, delta: float) -> void:
	var line: Array = _lines[p]
	var c := p.dive_centre
	var hole := c + Vector3.UP * (STUMP_RIM - 0.4)
	var high := c + Vector3.UP * (STUMP_RIM + 4.0)
	var land := p.pop_land - Vector3(0, MapPlayer.FEET, 0)
	_trails.erase(p)  # (a new trail starts where they came out)
	for i in line.size():
		var s: Sprout = line[i]
		s.aim = Vector3.INF
		var v := (p.pop_pets_t - POP_PET_AT - i * POP_PET_GAP) / POP_PET_FLY if p.pop_pets_t >= 0.0 else -1.0
		if v < 0.0:  # (still inside: where it lands is worked out afresh as it comes out)
			s.remove_meta(&"pop_goal")
			s.visible = false
			s.global_position = hole
			continue
		s.visible = true
		if not s.has_meta(&"pop_goal"):  # (worked out once, on safe ground clear of the stump: _safe_spot)
			s.set_meta(&"pop_goal", _safe_spot(land + _behind(p, i), land, c, i))
		var goal: Vector3 = s.get_meta(&"pop_goal")
		if v >= 1.0:
			s.scale = Vector3.ONE * SIZE
			s.rotation.y = 0.0
			s.sprite.rotation.z = 0.0
			s.follow(goal, delta)
			continue
		if not s.has_meta(&"popped"):
			s.set_meta(&"popped", true)
			Sfx.play(&"pop", hole, 1.15 + 0.08 * i)
		var a := (1.0 - v) * (1.0 - v)
		var b := 2.0 * v * (1.0 - v)
		s.global_position = hole * a + high * b + goal * (v * v)
		s.scale = Vector3.ONE * SIZE * lerpf(0.35, 1.0, minf(v * 2.0, 1.0))
		var spin := (1.0 - v) * (1.0 - v) * TAU * 2.0
		s.rotation.y = spin
		s.sprite.rotation.z = spin


class Sprout extends Node3D:
	## A golden pet's trail of tiny gold sparkles, the later stages' in their own colours (left behind in the world as it walks).
	static func _glitter(stage := PetGrowth.Stage.GOLDEN) -> CPUParticles3D:
		var g := CPUParticles3D.new()
		g.amount = 10
		g.lifetime = 0.8
		g.local_coords = false
		g.position = Vector3(0, 0.35, 0)
		g.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		g.emission_sphere_radius = 0.18
		g.direction = Vector3(0, 1, 0)
		g.spread = 50.0
		g.initial_velocity_min = 0.1
		g.initial_velocity_max = 0.35
		g.gravity = Vector3(0, -0.3, 0)
		var q := QuadMesh.new()
		q.size = Vector2(0.05, 0.05)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		q.material = m
		g.mesh = q
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
		ramp.set_color(1, Color(1.0, 0.75, 0.2, 0.0))
		if stage > PetGrowth.Stage.GOLDEN:
			g.color_initial_ramp = PetGrowth.sparkle_ramp(stage)
			ramp.set_color(0, Color.WHITE)
			ramp.set_color(1, Color(1, 1, 1, 0.0))
			g.amount = 16
		g.color_ramp = ramp
		return g

	## A burst of paper bits in the pet's own colours (Followers.confetti's twin; the glitter's material, so no new shader).
	func confetti(n := 14) -> void:
		if get_parent() == null:
			return
		var g := _glitter()
		g.name = "Confetti"
		g.amount = n
		g.lifetime = 0.9
		g.one_shot = true
		g.explosiveness = 0.95
		g.spread = 65.0
		g.initial_velocity_min = 1.2
		g.initial_velocity_max = 2.6
		g.gravity = Vector3(0, -4.5, 0)
		g.scale_amount_min = 1.0
		g.scale_amount_max = 2.0
		g.color_initial_ramp = PetGrowth.steps_of(PetGrowth.colours(variant, stage))
		g.color_ramp = PetGrowth.fade_ramp()
		get_parent().add_child(g)
		g.global_position = global_position + Vector3(0, 0.4, 0)
		g.finished.connect(g.queue_free)
		g.emitting = true

	var sprite: AnimatedSprite3D
	var shadow: MeshInstance3D
	var _t := 0.0
	var variant := 0
	var model: BossModel  # its 3D model (PropModels), when the map shows them
	var far := false      # too far from the camera for its model: the billboard there
	var goal := Vector3.ZERO  # its spot this frame (on its leader's trail, spread from the others': MapFollowers._spread)
	var aim := Vector3.INF  # where it's heading: eases after its spot on the trail, so it never snaps (MapFollowers.AIM_EASE)
	var vy := 0.0         # falling speed (MapFollowers._fall)
	var rest_y := -INF    # over water, the height it floats at (MapFollowers._fall)
	var lift := 0.0       # how high over the ground it hovers: its leader's jump, a moment later (MapFollowers._air_at)
	var pace := 0.0       # its leader's speed: it keeps up, however fast they go
	var slope_up := Vector3.UP  # the up it leans to: the ground's under it, sat on a slope (MapFollowers._fall)
	var _up := Vector3.UP
	var hover := 0.0      # on a steep face: how far out from it it is, hopping or flying (world units: MapFollowers._fall)
	var blend := 0.0      # how far through the swap to its billboard (Styles.model_blend)
	var sea := false      # a sea pet: dives after its leader (MapFollowers.SEA_KINDS)
	var flier := false    # a winged pet: flies up after its leader (MapFollowers.FLY_KINDS)
	var diving := false   # under the water after its leader
	var lane := 0         # which of its line's lanes it's in (MapFollowers.Lane)
	var lead_y := 0.0     # its leader's feet (for a sea pet's dive)
	var swimming := false # afloat on the water (MapFollowers._fall): bobbing, rocking, leaving a wake (MapWaterFx)
	var held := false     # in its leader's arms (MapFollowers._pet_grab)
	var item := -1        # the MapCarry prop it's drawn for while held or thrown (MapFollowers._bound), else -1
	var hop := 0.0        # ...how far through its hop up into them
	var hop_from := Vector3.ZERO
	var flying := false   # thrown (its prop's arc), or hopping down out of arms (MapFollowers._fly)
	var fly_t := 0.0
	var fly_v := Vector3.ZERO
	var near: Array = []          # the solid boxes round it (MapFollowers._look_round)...
	var near_at := Vector3.INF    # ...looked at from here
	var ground_at := Vector3.INF      # the ground under it, as last looked up (MapFollowers._ground_under)
	var ground_when := 0
	var settled := false              # on its spot, with nothing to do but breathe (stand)...
	var settled_goal := Vector3.INF   # ...for this spot...
	var settled_at := Vector3.INF     # ...and here
	var trail_goal := Vector3.INF     # its spot on its leader's trail, and its place in the line it's for
	var trail_n := -1
	var nearest := INF                # the nearest it's got to this spot, and how long since it got any nearer
	var waited := 0.0
	var ground := -INF
	var ground_lean := Vector3.INF    # ...and its lean there (INF: not worked out yet)
	var goal_raw := Vector3.INF   # its goal when last checked for rocks (MapFollowers._clear_goal)...
	var goal_ok := Vector3.INF    # ...and where it waits for it (the goal, or the nearest clear spot by it)
	var detour := 0.0             # going round a thing it walked into: which side (MapFollowers._steer)...
	var detour_t := 0.0           # ...for this much longer
	var stage := 0       # how far it's grown up (PetGrowth.Stage)...
	var grown := 1.0     # ...and how much bigger for it
	var _size := Vector3.ONE  # its billboard's, at rest
	var _still := 0.0    # how long it's stood about (s): time for a trick
	var _trick := -1.0   # how far through one (0-1), -1 none
	var _which := 0
	var _tricks := 0
	var _wait := 4.0
	var _hop := 0.0
	var _shine: CPUParticles3D

	## Its size, its coat and its sparkles for how far it's grown.
	func grow(to: int) -> void:
		if to == stage:
			return
		stage = to
		grown = PetGrowth.STAGE_SIZE[to]
		_dress()
		if _shine != null:
			_shine.queue_free()
			_shine = null
		if to >= PetGrowth.Stage.GOLDEN:
			_shine = _glitter(to)
			add_child(_shine)

	func _dress() -> void:
		sprite.scale = _size * grown
		sprite.modulate = [Color.WHITE, Color.WHITE, Color.WHITE, Color(1.0, 0.82, 0.42), Color(0.95, 0.8, 1.0),
			Color(0.7, 0.95, 1.0), Color(0.66, 0.56, 1.0), Color(1.0, 0.97, 0.84)][stage]
		if model != null:
			model.scale = Vector3.ONE * model.base_scale * grown
			model.set_coat(stage)

	func show_off() -> void:
		_which = maxi(PetGrowth.TRICKS[stage] - 1, 0)  # (its newest)
		_trick = 0.0

	func hop_once() -> void:
		_hop = 1.0

	var _cuddles := 0

	## (as Followers.Sprout's)
	func cuddled() -> void:
		_cuddles += 1
		if stage >= PetGrowth.Stage.KID and _cuddles % 3 == 0:
			show_off()
		else:
			hop_once()

	## Its tricks, on top of however it's posed (PetGrowth.trick).
	func _perform(delta: float, moving: bool) -> void:
		if sprite.scale != _size * grown or _trick >= 0.0:
			sprite.scale = _size * grown
		var up := 0.0
		if _hop > 0.0:
			_hop = maxf(_hop - delta * 3.5, 0.0)
			up = sin(_hop * PI) * 0.16
		_still = 0.0 if moving else _still + delta
		if _trick < 0.0 and stage >= PetGrowth.Stage.KID and _still > 1.0:
			_wait -= delta
			if _wait <= 0.0:
				_which = _tricks % maxi(PetGrowth.TRICKS[stage], 1)
				_tricks += 1
				_wait = PetGrowth.trick_wait(variant, _tricks)
				_trick = 0.0
		var k := Vector3.ZERO
		if _trick >= 0.0:
			_trick += delta / PetGrowth.TRICK_TIMES[_which]
			if _trick >= 1.0:
				_trick = -1.0
			else:
				k = PetGrowth.trick(_which, _trick)
		up += k.x * 0.4
		if up != 0.0:
			sprite.position.y += up
		if k.y != 0.0:
			sprite.scale.x *= maxf(absf(cos(k.y)), 0.05)
		if model != null:
			if up != 0.0:
				model.position.y += up
			if k != Vector3.ZERO:
				model.turn_about(k.y, k.z)


	## In its leader's arms: facing the way they face, legs tucked (its idle), kept with them.
	## Leaning with the ground it sits on (MapPlayer.lean_toward), turned about where it touches it (its origin): a
	## round pet then rests against a slope instead of half in it. Presentation only.
	func lean(delta: float) -> void:
		if _up == slope_up and _leant == _up:
			return  # (as it was)
		_up = _up.slerp(slope_up, 1.0 - exp(-10.0 * delta)).normalized() if _up.dot(slope_up) < 0.99999 else slope_up
		var b := Basis(Quaternion(Vector3.UP, _up)) if _up.angle_to(Vector3.UP) > 0.001 else Basis.IDENTITY
		basis = b.scaled(Vector3.ONE * basis.get_scale().x)  # (keeping its size: a pipe's shrink, popping in)
		_leant = _up

	var _leant := Vector3.INF  # the way its basis leans now

	func upright() -> void:
		slope_up = Vector3.UP
		_up = Vector3.UP
		_leant = Vector3.INF
		basis = Basis.from_scale(Vector3.ONE * basis.get_scale().x)

	func carried_pose(p: MapPlayer, delta: float) -> void:
		_t += delta
		hover = 0.0
		if _up != p.ground_up:
			upright()
			if p.ground_up != Vector3.UP:  # (standing the way they do)
				slope_up = p.ground_up
				_up = p.ground_up
				_leant = Vector3.INF
				basis = MapPlayer.frame_of(_up).scaled(Vector3.ONE * basis.get_scale().x)
		sprite.position.y = 0.0
		if sprite.animation != &"idle":
			sprite.play(&"idle")
		if absf(p.face_dir.x) > 0.05:
			sprite.flip_h = p.face_dir.x < 0.0
		if model != null:
			Styles.fade_sprite(sprite, blend)
			model.set_swap(blend)
			model.visible = not far and sprite.visible
			model.position.y = 0.0
			model.face(Vector3(p.face_dir.x, 0.0, p.face_dir.z), delta)
			model.unseen = MapSplit.unseen(MapFollowers._views, global_position, PET_ROOM)
			model.play("idle", delta, -1.0, 0.0)

	## Its model in place of its billboard (which keeps playing, unseen, for the model to copy), or back.
	func use_model(on: bool) -> void:
		if on == (model != null):
			return
		if on:
			model = BossModel.new("pet_%d" % variant)
			model.fade_with_distance()
			model.one_mesh()
			add_child(model)
			model.face_now(Vector3(0.4, 0, 1))
			sprite.layers = 0
			_dress()
		else:
			model.queue_free()
			model = null
			Styles.fade_sprite(sprite, 1.0)

	func _init(v: int) -> void:
		variant = posmod(v, Followers.VARIANTS)
		var kind: String = str(PropModels.PETS[variant][2]) if variant < PropModels.PETS.size() else ""
		sea = kind in MapFollowers.SEA_KINDS
		flier = kind in MapFollowers.FLY_KINDS
		var sheet := "sprout_v%d" % variant
		sprite = AnimatedSprite3D.new()
		sprite.sprite_frames = Art.frames(sheet)
		sprite.set_meta(&"sheet", sheet)  # (Art.refresh_tree: the other art style)
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sprite.pixel_size = PX
		sprite.shaded = false
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_size = Vector3(1.0, STRETCH, 1.0)
		sprite.scale = _size
		sprite.offset = Vector2(0, Art.sprite_size(sheet).y * 0.5)  # feet on the node
		sprite.play(&"idle")
		add_child(sprite)
		shadow = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.4, 0.4)
		q.orientation = PlaneMesh.FACE_Y
		shadow.mesh = q
		shadow.material_override = MapPlayer._shadow_material()
		shadow.position = Vector3(0, 0.03, 0)
		add_child(shadow)
		_t = float(v) * 0.7  # so a line doesn't hop in lockstep
		scale = Vector3.ONE * SIZE  # (the billboard, the model, its shadow and its hop all together)

	var _rock := 0.0

	## A frame of standing on its spot: only its picture goes on (its breathing, a trick now and then).
	func stand(delta: float) -> void:
		_t += delta
		if model != null:
			Styles.fade_sprite(sprite, blend)
			model.set_swap(blend)
			model.visible = not far and sprite.visible
			if model.position.y != 0.0:
				model.position.y = 0.0
			model.face(Vector3(0.4, 0, 1), delta * 0.3)
			model.unseen = MapSplit.unseen(MapFollowers._views, global_position, PET_ROOM)
			var u := -1.0
			var period := 0.0
			var sf := sprite.sprite_frames
			if sf.get_animation_loop(&"idle"):
				var count := sf.get_frame_count(&"idle")
				period = float(count) / maxf(sf.get_animation_speed(&"idle"), 0.01)
				u = (float(sprite.frame) + sprite.frame_progress) / float(maxi(count, 1))
			model.play("idle", delta, u, period)
		if sprite.position.y != 0.0:
			sprite.position.y = 0.0
		_perform(delta, false)

	func follow(goal: Vector3, delta: float) -> void:
		_t += delta
		var before := global_position
		var to := before.lerp(goal, 1.0 - exp(-9.0 * delta))
		var flat := Vector2(to.x - before.x, to.z - before.z)
		# (a steady trot to catch up, never a zip - but always quicker than its leader, and quicker still the
		# further behind it's dropped)
		var behind := maxf(Vector2(goal.x - before.x, goal.z - before.z).length() - 0.6, 0.0)
		var most := maxf(MapFollowers.MAX_SPEED, pace * 1.25 + behind * 2.5) * delta
		if flat.length() > most:
			flat = flat.normalized() * most
			to.x = before.x + flat.x
			to.z = before.z + flat.y
		to.y = before.y  # (its height is the ground's and gravity's alone: MapFollowers._fall)
		if absf(goal.x - before.x) + absf(goal.z - before.z) < 0.003:
			to = before  # (there: stood still, not creeping up on it for ever)
		else:
			global_position = to
		var moved := MapFollowers._along(global_position - before, _up)  # (on a steep face: along it, by its own up)
		var moving := Vector2(moved.x, moved.z).length() > 0.004
		if absf(moved.x) > 0.002:
			sprite.flip_h = moved.x < 0.0
		var wet := swimming or diving
		var anim := &"hop" if (moving and not wet) or lift > 0.05 else &"idle"  # (in the water: it paddles, no hopping)
		if sprite.animation != anim:
			sprite.play(anim)
		var bounce := (absf(sin(_t * 11.0)) * 0.22 if moving and not wet else 0.0) + (hover / maxf(basis.get_scale().x, 0.01) if hover != 0.0 else 0.0)
		if sprite.position.y != bounce:
			sprite.position.y = bounce
		shadow.visible = not wet  # (no shadow on the water: its wake instead)
		lean(delta)
		var rock := sin(_t * (4.5 if moving else 2.2) + float(variant)) * (0.16 if moving else 0.08) if swimming else 0.0
		var rocked := rock != _rock
		_rock = rock
		if rocked:
			sprite.rotation.z = rock  # (rocking side to side as it paddles)
		if model != null:  # its model hops and turns with it, in step with the billboard's frames
			Styles.fade_sprite(sprite, blend)  # (fading in as the model dissolves away)
			model.set_swap(blend)
			model.visible = not far and sprite.visible
			if model.position.y != sprite.position.y:
				model.position.y = sprite.position.y
			if rocked:
				model.rotation.z = rock
			if moving:
				model.face(Vector3(moved.x, 0, moved.z), delta)
			else:
				model.face(Vector3(0.4, 0, 1), delta * 0.3)  # (settles to look out at the camera)
			var sf := sprite.sprite_frames
			var u := -1.0
			var period := 0.0
			if sf.has_animation(anim) and sf.get_animation_loop(anim):
				var count := sf.get_frame_count(anim)
				period = float(count) / maxf(sf.get_animation_speed(anim), 0.01)
				u = (float(sprite.frame) + sprite.frame_progress) / float(maxi(count, 1))
			model.unseen = MapSplit.unseen(MapFollowers._views, global_position, PET_ROOM)
			model.play(str(anim), delta, u, period)
		_perform(delta, moving)
