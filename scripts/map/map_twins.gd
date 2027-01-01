class_name MapTwins extends RefCounted

## The Twin Berry in 3D (an island, a level's 3D part), as World's twins are in a level: copies of a player that take
## their input and power-ups every tick and move on their own. They fight, set things off and pick things up for their
## player, one hit pops them, and when you'd be knocked out the nearest to safety takes your place. They come along into
## the next level or island (keep). Not in party games. Simulation: made and moved on the same tick on every machine.
## They aren't in WorldMap.players (no card, camera, menus, stacking or pets of their own): WorldMap.bodies() is
## everyone, copies and all.

const GAP := Tuning.TWIN_GAP * MapPlayer.MAP_SCALE * 1.25  # how far apart they stand
const TELEPORT := 6.0   # their player moved further than this in one tick: taken somewhere, not run - they come too
const FAR := 22.0       # further than this from their player for TWIN_OFFSCREEN: they pop (out of sight)
## Round their player, by their facing: (to the side, ahead).
const SPOTS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0.6, -1.0), Vector2(-0.6, -1.0)]

var map                    # WorldMap
var all: Array[MapPlayer] = []
var _made := 0


func _init(p_map) -> void:
	map = p_map


func of(p: MapPlayer) -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	for t in all:
		if t.twin_of == p:
			out.append(t)
	return out


func count(slot: int) -> int:
	var n := 0
	for t in all:
		n += int(t.slot == slot)
	return n


## Any berries `p` has just got (picked up, from storage, brought along) turn into copies; one too many waits its turn.
func take(p: MapPlayer) -> void:
	if map.game != null or p.bubble or p.out or p.popping or p.dive_gone:
		return
	while of(p).size() < Tuning.MAX_TWINS and _spend(p.slot):
		add(p)


static func _spend(slot: int) -> bool:
	var held: Array = Session.map_powers.get(slot, [])
	if held.has("twin"):
		held.erase("twin")
		return true
	var q: Array = Session.queued(slot).duplicate()
	if q.has("twin"):
		q.erase("twin")
		Session.next_powers[slot] = q
		return true
	return false


func add(p: MapPlayer) -> MapPlayer:
	var t := MapPlayer.new()
	t.setup(p.slot, p.color)
	_made += 1
	t.twin_of = p
	t.twin_id = _made
	t.name = "P%d_twin%d" % [p.slot + 1, _made]
	t.tag.text = ""  # (the real you has the name tag)
	map.add_child(t)
	t.global_position = _spot(p, of(p).size())
	t.last_safe = t.global_position
	t.velocity = p.velocity
	t.face_dir = p.face_dir
	t.invuln = 0.6  # (a moment to get clear)
	t.twin_seen = p.global_position
	all.append(t)
	_mirror(t, p)
	Vfx.attach("twinkle", t, Vector3(0, 0.5, 0), -1, 0.7)
	Vfx.spawn("sparkle", t.global_position + Vector3.UP * 0.4)
	Sfx.play(&"twin_split", t.global_position)
	return t


## Where copy number `n` of `p` stands: beside them, never through a wall; with them if there's no room.
func _spot(p: MapPlayer, n: int) -> Vector3:
	var ahead := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	ahead = ahead.normalized() if ahead.length_squared() > 0.0001 else Vector3.BACK
	var side := Vector3(-ahead.z, 0.0, ahead.x)
	var feet := p.global_position - Vector3(0, MapPlayer.FEET - 0.05, 0)
	for k in SPOTS.size():
		var o: Vector2 = SPOTS[(n + k) % SPOTS.size()]
		var to := feet + (side * o.x + ahead * o.y) * GAP
		if map.collide == null or map.collide.flight_hit(feet, to, MapPlayer.FEET + 0.8, 1) == null:
			return to + Vector3(0, MapPlayer.FEET, 0)
	return p.global_position


static func _mirror(t: MapPlayer, o: MapPlayer) -> void:
	if t.powers != o.powers:
		t.powers.assign(o.powers)
	t.star_t = o.star_t
	t.star_seen = o.star_seen
	t.skills = o.skills
	t.pet_swim = o.pet_swim
	t.pet_pull = o.pet_pull


## Everyone's copies go the way they do, then the lost ones pop (WorldMap._tick, once the players have moved).
func step(dt: float) -> void:
	for t: MapPlayer in all.duplicate():
		var o := t.twin_of
		if not is_instance_valid(o) or not map.players.has(o) or o.bubble or o.out:
			pop(t)
			continue
		var at := o.global_position
		if at.distance_to(t.twin_seen) > TELEPORT:  # (a warp, fast travel, back at a checkpoint)
			t.global_position = _spot(o, of(o).find(t))
			t.velocity = Vector3.ZERO
			t.last_safe = t.global_position
		t.twin_seen = at
		_mirror(t, o)
		t.input = o.input if t.bonk_t <= 0.0 else InputFrame.empty()
		if o.warp_t > 0.0:  # (on its way through a warp: they wait for it)
			t.input = InputFrame.empty()
		t.step(dt, map.walk_dir(t, t.input))
		if map.out_of_bounds(t):
			pop(t)
			continue
		t.offscreen_t = t.offscreen_t + dt if t.global_position.distance_to(at) > FAR else 0.0
		if t.offscreen_t >= Tuning.TWIN_OFFSCREEN:
			pop(t)


func pop(t: MapPlayer) -> void:
	if not all.has(t):
		return
	all.erase(t)
	t.out = true  # (whoever's still going through everyone this tick passes it by)
	t.visible = false
	Vfx.spawn("poof", t.global_position)
	Sfx.play(&"pop", t.global_position, 1.2)
	t.queue_free()


## `p` is going down: a copy takes their place (one with its feet on the ground first) and is used up.
func takes_over(p: MapPlayer) -> bool:
	var mine := of(p)
	if mine.is_empty():
		return false
	var heir := mine[0]
	for t in mine:
		if t.grounded():
			heir = t
			break
	if p.carried != null:
		MapStacking.detach(p.carried, Vector3.ZERO)
	if p.carrier != null:
		MapStacking.detach(p, Vector3.ZERO)
	p.ladder = {}
	p.global_position = heir.global_position
	p.velocity = heir.velocity
	p.face_dir = heir.face_dir
	p.last_safe = heir.last_safe
	p.bonk_t = 0.0
	p.invuln = maxf(p.invuln, Tuning.HURT_INVULN)
	for t in mine:
		t.twin_seen = p.global_position  # (not a teleport: the others stay where they are)
	pop(heir)
	Vfx.spawn("sparkle", p.global_position + Vector3.UP * 0.4)
	return true


## Off to the next place: the copies go back to being berries, which turn into copies again there.
func keep() -> void:
	for p: MapPlayer in map.players:
		var n := count(p.slot)
		if n > 0:
			var held: Array = Array(Session.map_powers.get(p.slot, [])).duplicate()
			for i in n:
				held.append("twin")
			Session.map_powers[p.slot] = held


## A party game starts even: no berries in it.
func none() -> void:
	for p: MapPlayer in map.players:
		while _spend(p.slot):
			pass


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([all.size(), _made])
	for t in all:
		var at := t.global_position
		v.append_array(PackedFloat64Array([t.slot, t.twin_id, at.x, at.y, at.z, t.velocity.x, t.velocity.y, t.velocity.z,
			t.invuln, t.spin_t, t.pound, t.mode, t.offscreen_t]))
		v.append_array(PackedFloat64Array(t.skill_n))
	return v
