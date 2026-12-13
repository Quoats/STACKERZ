class_name MapMounts extends RefCounted

## The islands' mounts, ridden as in the levels (mount.gd, Player.mount): GRAB next to one (or land on it) to
## climb on, GRAB again to hop off. Each kind rides its own way (MapPlayer: speed, jumps, the lizard's flutter,
## the bat's flaps and glide, the saucer's hover, the camel's hops, the turtle swimming over water, the yak and
## the horse ramming enemies at a sprint, the lizard stomping anything), with its own sprint and pound sounds
## and effects (MountFx's). It takes one hit for its rider and runs off, then wanders home to be caught again.
## Simulation: where each mount is and who rides it is the same on every machine (state()).

const REACH := 1.4          # GRAB this close to a free mount climbs on
const COOLDOWN := 0.9       # after a hop-off or a hit, before anyone can climb back on
const FLEE_TIME := 1.6
const FLEE_SPEED := 230.0 * MapPlayer.MAP_SCALE
const HOME_SPEED := 90.0 * MapPlayer.MAP_SCALE
const BACK := 0.55          # its back, over its feet: where a rider sits (and lands to climb on)
const LAND_REACH := 0.95    # landing this close (flat) to its middle, on the way down, climbs on
const LAND_LOW := 0.05      # ...with your feet between these heights over its feet
const LAND_HIGH := 1.4

var world: Node             # the WorldMap
var map: MapData
var list: Array[Dictionary] = []   # {kind, home, at, dir, rider, flee_t, cool_t, pr}


func _init(p_world: Node, p_map: MapData, props: MapProps) -> void:
	world = p_world
	map = p_map
	for pr: Dictionary in props.props:
		if str(pr.type) != "mount":
			continue
		var kind := str(pr.key).trim_prefix("mount_")
		var top: Vector3 = pr.top
		list.append({"kind": kind, "home": top, "at": top, "dir": Vector3(0.4, 0, 1).normalized(), "rider": null,
			"flee_t": 0.0, "cool_t": 0.0, "pr": pr})


## GRAB: a rider hops off; someone next to a free mount climbs on. True if it did either.
func on_grab(p: MapPlayer) -> bool:
	if p.mount != "":
		dismount(p, false)
		return true
	if not p.can_mount():
		return false
	var best: Dictionary = {}
	var best_d := REACH
	for m in list:
		if m.rider != null or float(m.cool_t) > 0.0:
			continue
		var d := Vector2(p.global_position.x - m.at.x, p.global_position.z - m.at.z).length()
		if d < best_d and absf(p.global_position.y - MapPlayer.FEET - m.at.y) < 1.2:
			best_d = d
			best = m
	if best.is_empty():
		return false
	_ride(p, best)
	return true


func _ride(p: MapPlayer, m: Dictionary) -> void:
	m.rider = p
	p.mount_on(str(m.kind))
	p.global_position = Vector3(m.at.x, m.at.y + MapPlayer.FEET + 0.05, m.at.z)
	p.velocity.y = minf(p.velocity.y, 0.0)
	var node: Node3D = m.pr.node
	if is_instance_valid(node):
		node.visible = false  # (the rider shows it now: MapPlayer's own copy under them)
	Vfx.sound(&"mount", p.global_position, p.color)


## Off: a hop (GRAB) or knocked off (a hit: it runs away first).
func dismount(p: MapPlayer, hit: bool, from := Vector3.ZERO) -> void:
	for m in list:
		if m.rider != p:
			continue
		m.rider = null
		var feet := p.global_position - Vector3(0, MapPlayer.FEET, 0)
		m.at = feet
		m.cool_t = COOLDOWN
		if hit:
			var away := Vector3(feet.x - from.x, 0.0, feet.z - from.z)
			m.dir = away.normalized() if away.length() > 0.05 else -p.face_dir
			m.flee_t = FLEE_TIME
		m["off"] = p  # (whoever just hopped off doesn't fall straight back on: not till they've landed)
		var node: Node3D = m.pr.node
		if is_instance_valid(node):
			node.visible = true
	p.dismount_mount(true)


## Each tick: a free mount runs off from a hit, then wanders back home; someone landing on its back climbs
## on; a ridden one goes where its rider goes. Its picture and model stand where it is.
func tick(dt: float) -> void:
	for m in list:
		var rider: MapPlayer = m.rider
		if rider != null:
			if not is_instance_valid(rider) or rider.mount == "":
				m.rider = null
				var n: Node3D = m.pr.node
				if is_instance_valid(n):
					n.visible = true
				continue
			if rider.in_water and str(m.kind) != "turtle":  # (only the turtle swims: the rest let you off at the water)
				dismount(rider, false)
				m.at = m.home  # (it paddles back home: not left standing in the sea)
				Vfx.spawn("poof", (m.home as Vector3) + Vector3(0, 0.4, 0))
				_place(m)
				continue
			m.at = rider.global_position - Vector3(0, MapPlayer.FEET, 0)
			m.dir = rider.face_dir
			continue
		m.cool_t = maxf(float(m.cool_t) - dt, 0.0)
		var at: Vector3 = m.at
		if float(m.flee_t) > 0.0:
			m.flee_t = float(m.flee_t) - dt
			at += (m.dir as Vector3) * FLEE_SPEED * dt
		else:
			var to: Vector3 = (m.home as Vector3) - at
			to.y = 0.0
			if to.length() > 0.1:
				m.dir = to.normalized()
				at += (m.dir as Vector3) * minf(HOME_SPEED * dt, to.length())
		var c := map.cell_of(at)
		if map.has_land(c.x, c.y):
			at.y = map.cell_top(c).y
		else:
			at = m.at  # (not into the sea)
			m.flee_t = 0.0
		m.at = at
		# someone jumping onto its back climbs on (as in a level)
		var off: Variant = m.get("off")
		if off != null and (not is_instance_valid(off) or (off as MapPlayer).grounded()):
			m["off"] = null  # (they've landed from the hop: free to jump back on)
		if float(m.cool_t) <= 0.0:
			for p: MapPlayer in world.players:
				if p == m.get("off") or p.grounded() or p.bubble or p.out:
					continue
				var feet := p.global_position.y - MapPlayer.FEET
				if p.velocity.y < 0.0 and p.can_mount() and feet > at.y + LAND_LOW and feet < at.y + LAND_HIGH 						and Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < LAND_REACH:
					_ride(p, m)
					break
		_place(m)


## Presentation: its billboard and model where it is, walking when it moves.
func _place(m: Dictionary) -> void:
	var pr: Dictionary = m.pr
	var node: Node3D = pr.node
	if is_instance_valid(node):
		node.position = (m.at as Vector3) + Vector3(0, MapProps.SPRITE_UP, 0)
	var model: BossModel = pr.get("model")
	if model != null and is_instance_valid(model):
		model.position = m.at
		var moving: bool = float(m.flee_t) > 0.0 or ((m.home as Vector3) - (m.at as Vector3)).length() > 0.1
		pr["walking"] = moving
		if moving:
			model.face(m.dir, 0.2)


## A mount's own landing for a pound, and its sprint's call and dust (MountFx's numbers, in 3D).
static func pound_fx(world: Node, p: MapPlayer) -> void:
	var st: Array = MountFx.STYLE.get(p.mount, MountFx.STYLE["horse"])
	var feet := p.global_position - Vector3(0, MapPlayer.FEET, 0)
	Sfx.play(StringName("mount_%s_pound" % p.mount), feet)
	Vfx.spawn("ground_ring", feet)
	Vfx.spawn("dust_land", feet, -1, {"scale": 1.4})
	if world.has_method(&"shake"):
		world.shake(float(st[3]))


static func sprint_fx(p: MapPlayer, start: bool) -> void:
	var feet := p.global_position - Vector3(0, MapPlayer.FEET, 0) - p.face_dir * 0.4
	if start:
		Sfx.play(StringName("mount_%s_sprint" % p.mount), feet)
		Vfx.spawn("dust_run", feet, -1, {"scale": 1.3})
	else:
		Vfx.spawn("dust_run", feet + Vector3(0, 0.3 if p.mount in ["bat", "saucer"] else 0.0, 0), -1, {"scale": 0.8})


func state() -> PackedFloat64Array:
	var v := PackedFloat64Array([list.size()])
	for m in list:
		var rider: MapPlayer = m.rider
		v.append_array(PackedFloat64Array([m.at.x, m.at.y, m.at.z, m.flee_t, m.cool_t, rider.slot if rider != null else -1]))
	return v
