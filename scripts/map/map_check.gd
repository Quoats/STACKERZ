class_name MapCheck

## Problems the World Editor points out (the world-map cousin of EditorCheck).
## Each problem is {"text": String, "cell": Vector2i, "error": bool}: errors
## break the map in play, the rest are warnings. Clicking one jumps to its cell.

## Height steps a jump gets you up (MapPlayer.JUMP reaches ~3.6 units, a step is 0.6).
const CLIMB := int(MapPlayer.JUMP * MapPlayer.JUMP / (2.0 * MapPlayer.GRAVITY) / MapData.STEP)


static func run(m: MapData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids := {}
	var cells := {}
	var starts: Array = []
	var middle := Vector2i(m.width / 2, m.depth / 2)

	for n: Dictionary in m.nodes:
		var id := str(n.get("id", ""))
		var type := str(n.get("type", ""))
		var c := m.node_cell(n)
		if id == "":
			out.append(_p("A %s has no name" % type, c, true))
		elif ids.has(id):
			out.append(_p("Two nodes are called \"%s\"" % id, c, true))
		ids[id] = n
		if not type in MapData.NODE_TYPES:
			out.append(_p("\"%s\" has an unknown type \"%s\"" % [id, type], c, true))
		if not m.in_bounds(c.x, c.y):
			out.append(_p("\"%s\" is outside the map" % id, c, true))
			continue
		if not m.has_ground(c.x, c.y):
			out.append(_p("\"%s\" is in the water" % id, c, true))
		elif m.ground_at(c.x, c.y) == MapData.MOLTEN:
			out.append(_p("\"%s\" is on molten lava: everyone who walks onto it is knocked out" % id, c, true))
		elif m.is_crumble(c.x, c.y) or m.is_pool(c.x, c.y):
			out.append(_p("\"%s\" is on %s: it can't be stood on for long" % [id, "crumble" if m.is_crumble(c.x, c.y) else "a pool"], c, false))
		if cells.has(c):
			out.append(_p("\"%s\" and \"%s\" are on the same spot" % [cells[c], id], c, true))
		cells[c] = id
		match type:
			"start":
				starts.append(n)
			"level":
				var f := str(n.get("level", ""))
				if f == "":
					out.append(_p("Level \"%s\" has no level file: pick one" % id, c, true))
				elif not FileAccess.file_exists(f):
					out.append(_p("Level \"%s\": %s doesn't exist" % [id, f], c, true))
			"minigame":
				var g := str(n.get("game", ""))
				if g == "" or not FileAccess.file_exists(MapData.minigame_path(g)):
					out.append(_p("Minigame \"%s\": there's no minigame called \"%s\"" % [id, g], c, true))
			"pipe":
				var to := str(n.get("to", ""))
				if to == "":
					out.append(_p("Pipe \"%s\" leads nowhere yet" % id, c, false))
				elif not FileAccess.file_exists(to):
					out.append(_p("Pipe \"%s\": %s doesn't exist" % [id, to], c, true))
				elif to == m.path:
					out.append(_p("Pipe \"%s\" leads back to this same map" % id, c, false))

	if starts.is_empty():
		out.append(_p("No Start: players have nowhere to begin", middle, true))
	elif starts.size() > 1:
		out.append(_p("More than one Start", m.node_cell(starts[1]), true))
	elif str(starts[0].get("id", "")) != "start":
		out.append(_p("The Start must be called \"start\"", m.node_cell(starts[0]), true))

	# paths
	var joined := {}
	for pr: Variant in m.paths:
		if not pr is Array or (pr as Array).size() < 2:
			out.append(_p("A path is broken (it needs two node names)", middle, true))
			continue
		var a := str(pr[0])
		var b := str(pr[1])
		if not ids.has(a) or not ids.has(b):
			var known := a if ids.has(a) else b
			var at := m.node_cell(ids[known]) if ids.has(known) else middle
			out.append(_p("A path goes to \"%s\", which doesn't exist" % (b if ids.has(a) else a), at, true))
			continue
		if a == b:
			out.append(_p("A path goes from \"%s\" to itself" % a, m.node_cell(ids[a]), false))
			continue
		var key := "%s|%s" % ([a, b] if a < b else [b, a])
		if joined.has(key):
			out.append(_p("Two paths join \"%s\" and \"%s\"" % [a, b], m.node_cell(ids[b]), false))
		joined[key] = true

	# unlock order and walking
	if not starts.is_empty():
		var open := unlockable(m)
		var walk := walkable(m, m.node_cell(starts[0]))
		for n: Dictionary in m.nodes:
			var id := str(n.get("id", ""))
			var c := m.node_cell(n)
			if not open.has(id):
				out.append(_p("\"%s\" can never be unlocked: %s" % [id, _why_locked(m, id, open)], c,
					str(n.get("type", "")) == "level"))
			elif m.in_bounds(c.x, c.y) and m.has_ground(c.x, c.y) and not walk.has(c):
				out.append(_p("Water or cliffs cut \"%s\" off: players can't walk there from the Start" % id, c, false))

	# props
	for p: Dictionary in m.props:
		var type := str(p.get("type", ""))
		var c := m.node_cell(p)
		if not type in MapData.PROP_TYPES:
			out.append(_p("Unknown prop \"%s\"" % type, c, true))
		elif not m.in_bounds(c.x, c.y):
			out.append(_p("A %s is outside the map" % type, c, true))
		elif not m.has_ground(c.x, c.y):
			out.append(_p("A %s is floating in the water" % type, c, false))
		elif cells.has(c) and not type in ["coin", "block"]:
			out.append(_p("A %s is in the way of \"%s\"" % [type, cells[c]], c, false))

	var entity_cells := {}
	for entity: Dictionary in m.entities:
		var type := str(entity.get("type", ""))
		var c := m.node_cell(entity)
		if not Catalog.TYPES.has(type):
			out.append(_p("Unknown entity \"%s\"" % type, c, true))
		if not m.in_bounds(c.x, c.y):
			out.append(_p("A %s entity is outside the map" % type, c, true))
			continue
		if type in MapThings.LEVEL_ONLY:
			out.append(_p("A %s only works in a side-on level, not on a map" % type, c, false))
		if type == "arena":  # (its walls go up round a boss standing in its box: MapArenas)
			var box := MapArenas.rect_of(entity, c)
			var has_boss := m.entities.any(func(o: Dictionary) -> bool:
				var oc := m.node_cell(o)
				return str(o.get("type", "")).begins_with("boss_") and box.has_point(Vector2((oc.x + 0.5) * MapData.CELL, (oc.y + 0.5) * MapData.CELL)))
			if not has_boss:
				out.append(_p("A boss arena with no boss in its box (put one inside, or make it bigger: w / h)", c, false))
		if type == "ladder":
			var higher := false
			for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				var o := c + d
				higher = higher or (m.has_ground(o.x, o.y) and m.height_at(o.x, o.y) > m.height_at(c.x, c.y))
			if not higher and int(entity.get("h", 0)) <= 0:
				out.append(_p("A ladder with no higher ground beside it (raise a side, or give it a height: h)", c, false))
		if type == "shark":
			if m.has_ground(c.x, c.y):
				out.append(_p("A shark needs water to swim in", c, false))
		elif not m.has_ground(c.x, c.y):
			out.append(_p("A %s entity is floating in the water" % type, c, false))
		if cells.has(c):
			out.append(_p("A %s entity shares a cell with \"%s\"" % [type, cells[c]], c, false))
		elif m.props.any(func(p: Dictionary) -> bool: return m.node_cell(p) == c):
			out.append(_p("A %s entity shares a cell with a prop" % type, c, false))
		if entity_cells.has(c) and not "quake_block" in [entity_cells[c], type]:  # (a quake block sealing a find in: meant)
			out.append(_p("Two entities share a cell (%s and %s)" % [entity_cells[c], type], c, false))
		entity_cells[c] = type
		var elevation: Variant = entity.get("elevation", m.height_at(c.x, c.y))
		if typeof(elevation) not in [TYPE_INT, TYPE_FLOAT] or float(elevation) < MapData.MIN_HEIGHT or float(elevation) > MapData.MAX_HEIGHT:
			out.append(_p("A %s entity has an invalid height layer" % type, c, true))
	return out


## Ids of every node that can be unlocked, assuming each level gets cleared.
## Mirrors MapData.is_unlocked.
static func unlockable(m: MapData) -> Dictionary:
	var open := {}
	var cleared: Array = []
	for n: Dictionary in m.nodes:
		if n.get("type", "") == "start":
			open[str(n.get("id", ""))] = true
			cleared.append(n)
	while not cleared.is_empty():
		var c: Dictionary = cleared.pop_front()
		for pr: Variant in m.paths:
			if not pr is Array or (pr as Array).size() < 2:
				continue
			var other := ""
			if str(pr[0]) == str(c.id):
				other = str(pr[1])
			elif str(pr[1]) == str(c.id) and c.get("type", "") != "level":
				other = str(pr[0])
			if other == "" or open.has(other):
				continue
			var o := m.node(other)
			if o.is_empty():
				continue
			open[other] = true
			if o.get("type", "") == "level":
				cleared.append(o)
	return open


## Cells players can reach on foot from `from`: up to CLIMB steps up, any drop
## down, and a jump over a one-cell gap of water.
static func walkable(m: MapData, from: Vector2i) -> Dictionary:
	var ladders := {}
	for e: Dictionary in m.entities:
		if str(e.get("type", "")) == "ladder":
			ladders[m.node_cell(e)] = true
	var seen := {from: true}
	var todo: Array[Vector2i] = [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		var h := m.height_at(c.x, c.y)
		var up := CLIMB
		if m.ground_at(c.x, c.y) == MapData.BOUNCE or ladders.has(c):
			up = 99  # (a bounce pad or a ladder: up any cliff beside it)
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + dir
			if not m.has_ground(n.x, n.y) or m.ground_at(n.x, n.y) == MapData.MOLTEN:
				n = c + dir * 2  # jump the gap (molten lava's one too)
				if not m.has_ground(n.x, n.y) or m.ground_at(n.x, n.y) == MapData.MOLTEN or m.height_at(n.x, n.y) > h:
					continue
			elif m.height_at(n.x, n.y) - h > up:
				continue
			if not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen


## Why a node can't be unlocked, in words a player can act on.
static func _why_locked(m: MapData, id: String, open: Dictionary) -> String:
	var dead_ends := 0
	var links := 0
	for pr: Variant in m.paths:
		if not pr is Array or (pr as Array).size() < 2:
			continue
		var other := str(pr[0]) if str(pr[1]) == id else (str(pr[1]) if str(pr[0]) == id else "")
		if other == "":
			continue
		links += 1
		var t := str(m.node(other).get("type", ""))
		if t == "level" and open.has(other) and str(pr[0]) == id:
			return "its path points the wrong way (draw it from \"%s\" to \"%s\")" % [other, id]
		if t in ["house", "minigame", "pipe"]:
			dead_ends += 1
	if links > 0 and dead_ends == links:
		return "houses, minigames and pipes don't open what comes after them"
	return "no path leads to it from the Start"


static func _p(text: String, cell: Vector2i, error: bool) -> Dictionary:
	return {"text": text, "cell": cell, "error": error}
