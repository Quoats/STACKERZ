class_name MapGrounds extends RefCounted

## The course grounds on the islands and in 3D levels (MapData: as the levels' tiles) - what they do to whoever
## stands on them, each tick:
##   Crumble: a moment after someone stands on it, it shakes (SHAKE), drops away (GONE: no floor, a pit) and
##     comes back (only once nobody is where it would be).
##   Bounce pad: landing on it throws you up high (hold Jump for more), as a level's bounce block.
##   Conveyors: carry whoever stands on them their way (CONVEYOR_SPEED), riders and all.
##   Molten lava: deadly - touching it knocks you out, as the sea does (WorldMap._splash).
## Plain simulation on the map's ticks, so lockstep safe (state_values). MapBuilder makes the crumble slabs.

const WAIT := 0.45            # standing on a crumble slab this long, it starts to shake...
const SHAKE := 0.35           # ...shakes this long, then drops...
const GONE := 3.2             # ...and is gone this long
const FALL := 6.0             # (how fast it drops away, units a second: presentation)
const CONVEYOR_SPEED := 3.2   # units a second
const BOUNCE := MapPlayer.JUMP * 1.55
const BOUNCE_HELD := MapPlayer.JUMP * 1.95

var map                       # WorldMap
var no_return := false        # (Crumble Tumble in 3D: a slab that drops stays gone)
var crumbles: Array[Dictionary] = []   # {cell, node, mesh, body, top, state 0 still / 1 shaking / 2 gone, t}
var _by_cell := {}


func _init(p_map, built: Array) -> void:
	map = p_map
	for c: Dictionary in built:
		c["state"] = 0
		c["t"] = 0.0
		crumbles.append(c)
		_by_cell[c.cell] = c


## The ground under `p`'s feet, if they're standing on it ("" in the air or on anything else - a platform).
func _under(p: MapPlayer) -> String:
	if not p.grounded() or p.bubble or p.out or p.carrier != null:
		return ""
	var c: Vector2i = map.map.cell_of(p.global_position)
	var g: String = map.map.ground_at(c.x, c.y)
	if g != MapData.MOLTEN and g != MapData.BOUNCE and g != MapData.CRUMBLE and not MapData.CONVEYORS.has(g):
		return ""  # (plain ground, nearly always: no need for the surface's exact height)
	var feet := p.global_position.y - MapPlayer.FEET
	var top: float = map.map.surface_y(p.global_position) if g != MapData.CRUMBLE else map.map.level_at(c.x, c.y) * MapData.STEP
	return g if absf(feet - top) < 0.3 else ""


func tick(dt: float) -> void:
	for p: MapPlayer in map.players:
		var g := _under(p)
		if g == "":
			continue
		if g == MapData.MOLTEN:
			map._splash(p)
		elif g == MapData.BOUNCE and p.velocity.y <= 0.05:
			Achievements.add("bounces")
			p.bounce(BOUNCE_HELD if p.input.is_held(InputFrame.JUMP) else BOUNCE)
			Sfx.play(&"spring", p.global_position)
		elif MapData.CONVEYORS.has(g):
			var belt := (MapData.CONVEYORS[g] as Vector3) * CONVEYOR_SPEED * dt
			if p.box_world != null:
				p.box_world.call(&"slide", p, belt)
			else:
				p.move_and_collide(belt)
		elif g == MapData.CRUMBLE:
			var cr: Dictionary = _by_cell.get(map.map.cell_of(p.global_position), {})
			if not cr.is_empty() and int(cr.state) == 0:
				cr.t = float(cr.t) + dt  # (it counts while someone's on it)
				if float(cr.t) >= WAIT:
					cr.state = 1
					cr.t = 0.0
	for cr in crumbles:
		match int(cr.state):
			1:
				cr.t = float(cr.t) + dt
				if float(cr.t) >= SHAKE:
					cr.state = 2
					cr.t = 0.0
					_solid(cr, false)
					Sfx.play(&"crumble", (cr.node as Node3D).position)
			2:
				cr.t = float(cr.t) + dt
				if float(cr.t) >= GONE and not no_return and not _someone_in(cr):
					cr.state = 0
					cr.t = 0.0
					_solid(cr, true)
		_show(cr)


func _solid(cr: Dictionary, on: bool) -> void:
	var body: StaticBody3D = cr.body
	if body != null:
		body.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		for c in body.get_children():
			if c is CollisionShape3D:
				(c as CollisionShape3D).disabled = not on


## Anyone standing where the slab would come back (it waits for them to move).
func _someone_in(cr: Dictionary) -> bool:
	for p: MapPlayer in map.players:
		if map.map.cell_of(p.global_position) == cr.cell and absf(p.global_position.y - float(cr.top)) < 1.4:
			return true
	return false


## Presentation: shaking, then dropping out of sight; back in place when it returns.
func _show(cr: Dictionary) -> void:
	var node: Node3D = cr.node
	var home := Vector3(cr.cell.x * MapData.CELL, float(cr.top), cr.cell.y * MapData.CELL)
	match int(cr.state):
		0:
			node.position = home
			node.visible = true
		1:
			var k := 0.05 if int(float(cr.t) * 30.0) % 2 == 0 else -0.05
			node.position = home + Vector3(k, 0, -k)
			node.visible = true
		2:
			node.position = home + Vector3(0, -FALL * minf(float(cr.t), 1.0) * minf(float(cr.t), 1.0), 0)
			node.visible = float(cr.t) < 1.0


func state_values() -> PackedFloat64Array:
	var v := PackedFloat64Array([crumbles.size()])
	for cr in crumbles:
		v.append_array(PackedFloat64Array([int(cr.state), cr.t]))
	return v
