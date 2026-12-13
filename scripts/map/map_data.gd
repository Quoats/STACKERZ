class_name MapData extends RefCounted

## A world map loaded from maps/*.json (format in tools/build_maps.py).
## Pure data + queries + the small edits the World Editor makes, so the map
## scene, the editor and a future game pack all share one definition.

const CELL := 2.0      # world units per map cell
const STEP := 0.6      # world units per height step
const MAX_HEIGHT := 10
const MIN_HEIGHT := -10   # 0 is ground level: build pits and caves below it, hills and towers above
## How a height is written in a map's height rows (one character a cell): 0-9 as digits, 10 "A", and -1..-10
## as "a".."j". The older maps' 0-4 rows read the same.
const NEG_CHARS := "abcdefghij"


static func height_char(v: int) -> String:
	if v >= 10:
		return "A"
	if v < 0:
		return NEG_CHARS[clampi(-v - 1, 0, 9)]
	return str(v)


static func char_height(c: String) -> int:
	if c.is_valid_int():
		return int(c)
	if c == "A":
		return 10
	var i := NEG_CHARS.find(c)
	return -(i + 1) if i >= 0 else 0
const MIN_SIZE := Vector2i(8, 6)
const MAX_SIZE := Vector2i(160, 120)
## Surface letters (and "." = water) with their names, in palette order.
const GROUNDS := [["g", "Grass"], ["p", "Path"], ["s", "Sand"], ["r", "Rock"], ["n", "Snow"], ["i", "Ice"],
	["h", "Haunted"], ["c", "Cave"], ["k", "Castle"], ["a", "Autumn"], ["f", "Flowers"], ["m", "Swamp"],
	["t", "Plaza"], ["l", "Lava rock"], ["y", "Crystal"], ["d", "Canyon"], ["z", "Alien"], ["b", "Bridge"], ["w", "Pool"],
	["q", "Crumble (gives way a moment after you stand on it, then comes back)"], ["o", "Bounce pad (throws you up; hold Jump for more)"],
	["e", "Conveyor east"], ["u", "Conveyor west"], ["j", "Conveyor north"], ["v", "Conveyor south"],
	["x", "Molten lava (deadly: knocks you out like the sea)"],
	[".", "Water"]]
## The course grounds (as the levels' tiles): crumble, bounce pads, conveyors (each way) and molten lava.
const CRUMBLE := "q"
const BOUNCE := "o"
const MOLTEN := "x"
const CONVEYORS := {"e": Vector3(1, 0, 0), "u": Vector3(-1, 0, 0), "j": Vector3(0, 0, -1), "v": Vector3(0, 0, 1)}
## A Pool ("w"): swimmable water you can dive into, unlike the sea ("."), which sends you back to land.
## Its height is the water's surface (level with its rim); its floor is POOL_STEPS lower.
const POOL := "w"
const POOL_STEPS := 9  # (deep enough to swim in: a jump off its floor never reaches the top)
const NODE_TYPES := ["start", "level", "house", "minigame", "pipe"]
const PROP_TYPES := ["tree", "pine", "palm", "bush", "rock", "hedge", "cactus", "mushroom", "crystal", "flower",
	"snowman", "fence", "lamp", "grave", "sign", "block", "coin", "decor", "hay", "coop", "banner", "world_tree", "grove_tree"]
## The ground a new map (or land raised out of the water) gets in each theme.
const THEME_GROUND := {"meadow": "g", "snow": "n", "haunt": "h", "cave": "c", "castle": "k", "manor": "h",
	"west": "d", "pirate": "s", "desert": "s", "alien": "z"}
## Keys every map has; anything else in a file is kept as-is (future fields).
const KNOWN_KEYS := ["format", "name", "theme", "size", "height", "ground", "relief", "nodes", "paths", "props", "entities"]

var path := ""
var name := ""
var theme := "meadow"
var width := 0
var depth := 0
var heights: Array[PackedInt32Array] = []
## Relief: the smooth hills, valleys and mountains over the cells' own heights, a height (in steps) at every
## corner of the grid ((width + 1) x (depth + 1), row by row), added to every cell's corners (MapData.corners) -
## so the terrain mesh, the exact collision online (MapCollide) and everything placed on the ground all see it.
## Empty: a flat-celled island, as before. Saved as "relief": rows of whole tenths of a step.
var relief := PackedFloat32Array()
var ground: Array[String] = []
var nodes: Array = []
var paths: Array = []
var props: Array = []
var entities: Array = []
var has_entities_field := false
var extra: Dictionary = {}
var open_all := false  # (a level's 3D section: every node open, nothing to unlock)
var arrive_portal := false  # (...come into from a 2D level's portal: its Start is a portal too)


static func load_file(p: String) -> MapData:
	var d = Content.json(p)
	if not d is Dictionary:
		push_error("MapData: can't read %s" % p)
		return null
	return from_dict(d, p)


static func from_dict(d: Dictionary, p := "") -> MapData:
	var m := MapData.new()
	m.path = p
	m.load_dict(d)
	return m


## A new map: an island of the theme's ground in a ring of water, with a Start.
static func blank(w := 20, d := 14, p_theme := "meadow") -> Dictionary:
	var g: String = THEME_GROUND.get(p_theme, "g")
	var h_rows: Array = []
	var g_rows: Array = []
	for z in d:
		h_rows.append("0".repeat(w))
		var row := ""
		for x in w:
			row += g if x > 0 and z > 0 and x < w - 1 and z < d - 1 else "."
		g_rows.append(row)
	return {"format": 1, "name": "New World", "theme": p_theme, "size": [w, d], "height": h_rows, "ground": g_rows,
		"nodes": [{"id": "start", "type": "start", "cell": [2, d - 3]}], "paths": [], "props": []}


func load_dict(d: Dictionary) -> void:
	_kstore = []
	_pools = {}
	name = str(d.get("name", "World"))
	theme = str(d.get("theme", "meadow"))
	var size: Array = d.get("size", [20, 14])
	width = int(size[0])
	depth = int(size[1])
	heights.clear()
	ground.clear()
	var h_rows: Array = d.get("height", [])
	var g_rows: Array = d.get("ground", [])
	for z in depth:
		var b := PackedInt32Array()
		b.resize(width)
		b.fill(0)
		var row := str(h_rows[z]) if z < h_rows.size() else ""
		for x in mini(width, row.length()):
			b[x] = clampi(char_height(row[x]), MIN_HEIGHT, MAX_HEIGHT)
		heights.append(b)
		var grow := str(g_rows[z]) if z < g_rows.size() else ""
		ground.append(grow.substr(0, width).rpad(width, "."))
	relief = PackedFloat32Array()
	var r_rows: Array = d.get("relief", [])
	if not r_rows.is_empty():
		relief.resize((width + 1) * (depth + 1))
		relief.fill(0.0)
		for z in mini(depth + 1, r_rows.size()):
			var vals := str(r_rows[z]).split(" ", false)
			for x in mini(width + 1, vals.size()):
				relief[z * (width + 1) + x] = int(vals[x]) / RELIEF_UNITS
	nodes = (d.get("nodes", []) as Array).duplicate(true)
	paths = (d.get("paths", []) as Array).duplicate(true)
	props = (d.get("props", []) as Array).duplicate(true)
	entities = (d.get("entities", []) as Array).duplicate(true)
	has_entities_field = d.has("entities")
	extra = {}
	for k in d:
		if not k in KNOWN_KEYS:
			extra[k] = d[k]


## The decoration pieces among its entities, as props: an Island Prop (kind) and a Scenery picture (a "decor"
## of its pic) - the Creator's Decor group, so a level's dressing and an island's are one thing. MapBuilder
## builds them after the map's own props.
func entity_props() -> Array:
	var out: Array = []
	for e: Dictionary in entities:
		match str(e.get("type", "")):
			"island_prop":
				var kind := str(e.get("kind", "tree"))
				out.append({"type": kind if kind in PROP_TYPES else "tree", "cell": e.get("cell", [0, 0])})
			"scenery":
				out.append({"type": "decor", "cell": e.get("cell", [0, 0]), "pic": int(e.get("pic", 0))})
	return out


## Its named places: the "areas" ([name, x, z, radius], in cells) and any Place Name pieces (hub_place: a
## w x h box from its cell, east and south here), as [name, x, z, radius]. What the title along the top and
## the map screen go by.
func places() -> Array:
	var out: Array = []
	var areas: Variant = extra.get("areas")
	if areas is Array:
		for a: Variant in areas:
			if a is Array and (a as Array).size() >= 4:
				out.append(a)
	for e: Dictionary in entities:
		if str(e.get("type", "")) == "hub_place":
			var c := node_cell(e)
			var w := clampf(float(e.get("w", 20)), 1.0, 200.0)
			var h := clampf(float(e.get("h", 12)), 1.0, 200.0)
			out.append([str(e.get("name", "")), c.x + w * 0.5, c.y + h * 0.5, maxf(w, h) * 0.5])
	return out


## The sky over this world (SkyBoxes; "" = its theme's own). Kept with the map's other extra keys.
	refresh_shape()

func skybox() -> String:
	return str(extra.get("skybox", ""))


func set_skybox(id: String) -> void:
	if id == "":
		extra.erase("skybox")
	else:
		extra["skybox"] = id


## How the camera plays here (kept with the extra keys): "course" sits low behind the group, facing the way
## on (a 3D level's: WorldMap's course camera), "free" turns all the way round (an island's). "" = course in
## a level's 3D part, free on an island.
func camera_mode() -> String:
	return str(extra.get("camera", ""))


func set_camera_mode(mode: String) -> void:
	if mode == "":
		extra.erase("camera")
	else:
		extra["camera"] = mode


## The way the course camera faces, in degrees (0 north, 90 east, 180 south, 270 west); -1: from the Start
## toward the goal flag.
func camera_dir() -> int:
	return int(extra.get("camera_dir", -1))


func set_camera_dir(deg: int) -> void:
	if deg < 0:
		extra.erase("camera_dir")
	else:
		extra["camera_dir"] = posmod(deg, 360)


func to_dict() -> Dictionary:
	var h_rows: Array = []
	for b in heights:
		var s := ""
		for v in b:
			s += height_char(v)
		h_rows.append(s)
	var out := {"format": 1, "name": name, "theme": theme, "size": [width, depth], "height": h_rows,
		"ground": ground.duplicate(), "nodes": nodes.duplicate(true), "paths": paths.duplicate(true),
		"props": props.duplicate(true)}
	if has_relief():
		var r_rows: Array = []
		for z in depth + 1:
			var vals := PackedStringArray()
			for x in width + 1:
				vals.append(str(roundi(relief[z * (width + 1) + x] * RELIEF_UNITS)))
			r_rows.append(" ".join(vals))
		out["relief"] = r_rows
	if has_entities_field or not entities.is_empty():
		out["entities"] = entities.duplicate(true)
	for k in extra:
		out[k] = extra[k]
	return out


## The map layout writes one terrain row per line and one item per line in its
## node, path, prop and optional entity arrays, so maps stay readable and diff nicely.
static func format(d: Dictionary) -> String:
	var out := "{\n"
	out += '  "format": 1, "name": %s, "theme": %s, "size": %s,\n' % [
		_json(str(d.get("name", "World"))), _json(str(d.get("theme", "meadow"))), _json(d.get("size", [20, 14]))]
	for k in d:
		if not k in KNOWN_KEYS:
			out += '  %s: %s,\n' % [_json(str(k)), _json(d[k])]
	for k in ["height", "ground", "relief"]:
		if k == "relief" and not d.has(k):
			continue
		var rows: Array = d.get(k, [])
		out += '  "%s": [\n' % k + ",\n".join(rows.map(func(r: Variant) -> String: return "    " + _json(str(r)))) + "\n  ],\n"
	var collections := ["nodes", "paths", "props"]
	if d.has("entities"):
		collections.append("entities")
	for i in collections.size():
		var k: String = collections[i]
		var items: Array = d.get(k, [])
		out += '  "%s": [\n' % k + ",\n".join(items.map(func(v: Variant) -> String: return "    " + _json(v))) \
			+ "\n  ]" + (",\n" if i < collections.size() - 1 else "\n")
	out += "}\n"
	return out


## Compact JSON like Python's json.dumps: ", " and ": " separators, whole
## numbers without ".0" (Godot parses every JSON number as a float).
static func _json(v: Variant) -> String:
	match typeof(v):
		TYPE_DICTIONARY:
			var parts := PackedStringArray()
			for k in v:
				parts.append(JSON.stringify(str(k)) + ": " + _json(v[k]))
			return "{" + ", ".join(parts) + "}"
		TYPE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_FLOAT32_ARRAY:
			var parts := PackedStringArray()
			for x in v:
				parts.append(_json(x))
			return "[" + ", ".join(parts) + "]"
		TYPE_FLOAT:
			return str(int(v)) if is_equal_approx(v, roundf(v)) and absf(v) < 1e15 else str(v)
		TYPE_VECTOR2I:
			return "[%d, %d]" % [v.x, v.y]
	return JSON.stringify(v)


# --- queries -------------------------------------------------------------------

func in_bounds(x: int, z: int) -> bool:
	return x >= 0 and z >= 0 and x < width and z < depth


func ground_at(x: int, z: int) -> String:
	if z < 0 or z >= ground.size() or x < 0 or x >= ground[z].length():
		return "."
	return ground[z][x]


func height_at(x: int, z: int) -> int:
	if z < 0 or z >= heights.size() or x < 0 or x >= heights[z].size():
		return 0
	return heights[z][x]


## Relief units: a saved relief value is this many to a height step.
const RELIEF_UNITS := 10.0


func has_relief() -> bool:
	return not relief.is_empty()


## The relief (in steps) at grid corner (x, z) - the north-west corner of cell (x, z).
func relief_at(x: int, z: int) -> float:
	if relief.is_empty() or x < 0 or z < 0 or x > width or z > depth:
		return 0.0
	return relief[z * (width + 1) + x]


func set_relief(x: int, z: int, v: float) -> void:
	_kstore = []
	_pools = {}
	if x < 0 or z < 0 or x > width or z > depth:
		return
	if relief.is_empty():
		relief.resize((width + 1) * (depth + 1))
		relief.fill(0.0)
	relief[z * (width + 1) + x] = roundf(v * RELIEF_UNITS) / RELIEF_UNITS


## A cell's middle relief (the average of its four corners), in steps.
func cell_relief(x: int, z: int) -> float:
	if relief.is_empty():
		return 0.0
	return (relief_at(x, z) + relief_at(x + 1, z) + relief_at(x + 1, z + 1) + relief_at(x, z + 1)) * 0.25


## How high a cell is (in steps, relief included): what walkers and climbers compare from cell to cell.
func level_at(x: int, z: int) -> float:
	return float(height_at(x, z)) + cell_relief(x, z)


func has_ground(x: int, z: int) -> bool:
	return ground_at(x, z) != "."


## A Pool cell (swimmable water with a floor).
func is_pool(x: int, z: int) -> bool:
	return ground_at(x, z) == POOL


## Land to stand on: ground that isn't a pool (where a respawn puts you, where walkers walk) - nor molten lava
## or crumble, which can't be trusted to be there.
func has_land(x: int, z: int) -> bool:
	var g := ground_at(x, z)
	return g != "." and g != POOL and g != MOLTEN and g != CRUMBLE


## A crumble cell: its slab is its own body (MapBuilder.crumble_slab), not part of the terrain.
func is_crumble(x: int, z: int) -> bool:
	return ground_at(x, z) == CRUMBLE


## The height of what you'd stand on (in steps): a pool's floor, else the cell's own height.
func floor_height(x: int, z: int) -> int:
	return height_at(x, z) - POOL_STEPS if is_pool(x, z) else height_at(x, z)


## Where a pool's water is (world y), or -INF for anything else. A whole pool (its cells joined side by side) is
## one flat sheet of water, at its lowest rim, so it never steps from cell to cell on a slope.
func pool_surface(c: Vector2i) -> float:
	if not is_pool(c.x, c.y):
		return -INF
	if _pools.is_empty():
		_find_pools()
	return float(_pools.get(c, level_at(c.x, c.y))) * STEP - POOL_SINK


var _pools := {}  # pool cell -> its pool's water level (in steps), worked out once (cleared with the corners)


func _find_pools() -> void:
	_pools[Vector2i(-9999, -9999)] = 0.0  # (marks it done, even with no pools)
	for z in depth:
		for x in width:
			var c0 := Vector2i(x, z)
			if not is_pool(x, z) or _pools.has(c0):
				continue
			var body: Array[Vector2i] = [c0]
			_pools[c0] = 0.0
			var low := INF
			var i := 0
			while i < body.size():
				var c := body[i]
				i += 1
				low = minf(low, level_at(c.x, c.y))
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n: Vector2i = c + d
					if is_pool(n.x, n.y) and not _pools.has(n):
						_pools[n] = 0.0
						body.append(n)
			for c in body:
				_pools[c] = low


const POOL_SINK := 0.2  # (the water a little under the rim)


## Center of a cell's top surface in world space.
func cell_top(c: Vector2i) -> Vector3:
	if not has_land(c.x, c.y):
		return Vector3((c.x + 0.5) * CELL, level_at(c.x, c.y) * STEP, (c.y + 0.5) * CELL)
	var k := corners(c.x, c.y)  # (on a slope: the middle of it, on the terrain's diagonal from north-west to south-east)
	return Vector3((c.x + 0.5) * CELL, (k[0] + k[2]) * 0.5 * STEP, (c.y + 0.5) * CELL)


## The lowest land's height (0 when nothing's below ground level): the sea lies under it.
func lowest_land() -> int:
	var low := 0
	for z in depth:
		for x in width:
			if has_ground(x, z):
				low = mini(low, heights[z][x])
	return low


## The sea's surface (world y): just under ground level, or under the lowest pit when land goes below it.
func sea_y() -> float:
	return lowest_land() * STEP - 0.35


func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


## The ground nearest cell `c` (`c` itself if it has ground); given `among`, only those
## cells count. Ties go to the first in reading order, so it's the same on every machine.
func nearest_ground(c: Vector2i, among := {}) -> Vector2i:
	# (rings out from `c` instead of every cell of the map: a big island is tens of thousands of cells, and bots
	# and splashes ask this often. The same answer as a scan of every cell: the nearest, ties to the first in
	# z-then-x order.)
	var best := c
	var best_d := -1
	var reach := maxi(maxi(c.x, width - 1 - c.x), maxi(c.y, depth - 1 - c.y))
	for r in reach + 1:
		if best_d >= 0 and r * r > best_d:
			break  # (every cell on this ring and beyond is further than the best already found)
		for z in range(maxi(c.y - r, 0), mini(c.y + r, depth - 1) + 1):
			var edge := absi(z - c.y) == r
			var x := maxi(c.x - r, 0)
			while x <= mini(c.x + r, width - 1):
				if edge or absi(x - c.x) == r:
					var at := Vector2i(x, z)
					var d := (at - c).length_squared()
					if (best_d < 0 or d < best_d or (d == best_d and (z < best.y or (z == best.y and x < best.x)))) 							and has_land(x, z) and (among.is_empty() or among.has(at)):
						best = at
						best_d = d
					x += 1
				else:
					x = c.x + r  # (inside the ring: on to its far side)
	return best


## Where someone headed for `at` comes down, `lift` above the ground: right there if
## it's over land (one of the `among` cells, if given) and never inside a hill, else on
## the nearest land, each `slot` at its own place on the cell. Every arrival and
## water respawn comes through here: the sea and the map's edges are never the answer.
func safe_spot(at: Vector3, slot: int, lift := 1.2, among := {}) -> Vector3:
	var c := cell_of(at)
	if has_land(c.x, c.y) and (among.is_empty() or among.has(c)):
		at.y = maxf(at.y, cell_top(c).y) + lift
		return at
	return cell_top(nearest_ground(c, among)) + Vector3((slot % 4 - 1.5) * 0.35, lift, (slot / 4 % 3 - 1) * 0.35)


func node(id: String) -> Dictionary:
	for n in nodes:
		if n.id == id:
			return n
	return {}


func node_cell(n: Dictionary) -> Vector2i:
	var c: Array = n.get("cell", [0, 0])
	return Vector2i(int(c[0]), int(c[1]))


func node_at(c: Vector2i) -> Dictionary:
	for n in nodes:
		if node_cell(n) == c:
			return n
	return {}


## The cells a path's gold rail crosses: along x first, then along z (the map
## scene draws rails that way, and the editor carves roads the same way).
static func route(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = [a]
	var p := a
	while p.x != b.x:
		p.x += signi(b.x - p.x)
		out.append(p)
	while p.y != b.y:
		p.y += signi(b.y - p.y)
		out.append(p)
	return out


## Where a minigame node's "game" lives (shipped first, then the player's own).
static func minigame_path(game: String) -> String:
	for dir in ["res://levels/minigames/", "user://levels/minigames/"]:
		if Content.exists(dir + game + ".json"):
			return dir + game + ".json"
	return "res://levels/minigames/%s.json" % game


## Every file this map points at, for bundling maps and levels into a game pack.
func dependencies() -> Dictionary:
	var out := {"levels": [], "minigames": [], "maps": []}
	for n in nodes:
		var file := ""
		var list := ""
		match str(n.get("type", "")):
			"level":
				file = str(n.get("level", ""))
				list = "levels"
			"minigame":
				file = minigame_path(str(n.get("game", "")))
				list = "minigames"
			"pipe":
				file = str(n.get("to", ""))
				list = "maps"
		if file != "" and not (out[list] as Array).has(file):
			out[list].append(file)
	return out


# --- edits (the World Editor) --------------------------------------------------

func set_ground(x: int, z: int, g: String) -> void:
	_kstore = []
	_pools = {}
	if in_bounds(x, z) and ground[z][x] != g:
		var row := ground[z]
		ground[z] = row.substr(0, x) + g + row.substr(x + 1)


func set_height(x: int, z: int, h: int) -> void:
	_kstore = []
	_pools = {}
	if in_bounds(x, z):
		var row := heights[z]
		row[x] = clampi(h, MIN_HEIGHT, MAX_HEIGHT)
		heights[z] = row


## A map of nothing but water still needs somewhere to stand (the World Editor
## plays one if asked): the Start's cell comes up out of the sea.
func ensure_ground() -> void:
	var c := nearest_ground(node_cell(node("start")))
	if not has_ground(c.x, c.y):
		set_ground(clampi(c.x, 0, width - 1), clampi(c.y, 0, depth - 1), THEME_GROUND.get(theme, "g"))


## Grow or crop at the right and bottom edges; new cells are water.
func resize(w: int, d: int) -> void:
	_kstore = []
	_pools = {}
	w = clampi(w, MIN_SIZE.x, MAX_SIZE.x)
	d = clampi(d, MIN_SIZE.y, MAX_SIZE.y)
	for z in d:
		if z < depth:
			ground[z] = ground[z].substr(0, w).rpad(w, ".")
			var row := heights[z]
			var old := row.size()
			row.resize(w)
			for x in range(old, w):
				row[x] = 0
			heights[z] = row
		else:
			ground.append(".".repeat(w))
			var b := PackedInt32Array()
			b.resize(w)
			b.fill(0)
			heights.append(b)
	ground.resize(d)
	heights.resize(d)
	if not relief.is_empty():  # (the corners kept where they were, new ones flat)
		var old := relief
		var ow := width
		relief = PackedFloat32Array()
		relief.resize((w + 1) * (d + 1))
		relief.fill(0.0)
		for z in mini(d, depth) + 1:
			for x in mini(w, ow) + 1:
				relief[z * (w + 1) + x] = old[z * (ow + 1) + x]
	width = w
	depth = d


## Point every path at a node's new id.
func rename_node(old_id: String, new_id: String) -> void:
	for n in nodes:
		if str(n.id) == old_id:
			n.id = new_id
	for pr in paths:
		for i in 2:
			if str(pr[i]) == old_id:
				pr[i] = new_id


# --- progress -----------------------------------------------------------------

func is_cleared(n: Dictionary) -> bool:
	match str(n.get("type", "")):
		"start":
			return true
		"level":
			return Session.progress().has(str(n.get("level", "")))
	return false


## Unlocked: the start, or connected by a path to a cleared node. A path [a, b]
## opens b once a is cleared; it opens a from b only when b isn't a level (the
## Start opens both ways). Houses, minigames and pipes never open anything.
func is_unlocked(n: Dictionary) -> bool:
	if bool(n.get("secret", false)):  # the vault: every campaign medal opens it
		return Session.map_unlock_all or Session.all_medals()
	if open_all or Session.map_unlock_all or n.get("type", "") == "start" or is_cleared(n):
		return true
	for pr in paths:
		var other := ""
		if pr[1] == n.id:
			other = pr[0]
		elif pr[0] == n.id:
			other = pr[1]
		if other != "":
			var o := node(other)
			if not o.is_empty() and is_cleared(o) and (pr[1] == n.id or o.get("type", "") != "level"):
				return true
	return false


# ============================================================================
# Slopes: smooth hills, ramps, sharp ledges (the terrain's tops are four corner heights each)
# ============================================================================

const SMOOTH_SPAN := 2       # with smooth hills on, rises of up to this many steps round into slopes
const SHAPE_AUTO := "."      # the map's rule (smooth hills, or blocky)
const SHAPE_SHARP := "x"     # always a flat-topped block: a ledge to jump up
const SHAPE_RAMP := "r"      # a ramp down to its lowest neighbour, however far down that is

var _sharp := {}             # cells that never slope (nodes stand on them, pools): refresh_shape()


## Smooth hills: on unless the map says blocky ("smooth": false, kept with the extra keys).
func smooth() -> bool:
	return bool(extra.get("smooth", true))


func set_smooth(on: bool) -> void:
	_kstore = []
	_pools = {}
	if on:
		extra.erase("smooth")
	else:
		extra["smooth"] = false


## A cell's own shape (SHAPE_*), painted in the Island Editor ("shape": rows of chars, kept with the extras).
func shape_at(x: int, z: int) -> String:
	var rows: Variant = extra.get("shape")
	if not rows is Array or z < 0 or z >= (rows as Array).size():
		return SHAPE_AUTO
	var row := str((rows as Array)[z])
	return row[x] if x >= 0 and x < row.length() else SHAPE_AUTO


func set_shape(x: int, z: int, ch: String) -> void:
	_kstore = []
	_pools = {}
	if not in_bounds(x, z):
		return
	var rows: Array = extra.get("shape", []) if extra.get("shape") is Array else []
	while rows.size() < depth:
		rows.append(SHAPE_AUTO.repeat(width))
	var row := str(rows[z])
	if row.length() < width:
		row += SHAPE_AUTO.repeat(width - row.length())
	rows[z] = row.substr(0, x) + ch + row.substr(x + 1)
	if rows.all(func(r: Variant) -> bool: return str(r).replace(SHAPE_AUTO, "") == ""):
		extra.erase("shape")
	else:
		extra["shape"] = rows


## What never slopes: the cells the nodes stand on (a level's display, a house). Call after the nodes change.
func refresh_shape() -> void:
	_kstore = []
	_pools = {}
	_sharp.clear()
	for n in nodes:
		_sharp[node_cell(n)] = true


## Can this cell's corners round off with its neighbours'?
func _rounds(x: int, z: int) -> bool:
	return has_land(x, z) and shape_at(x, z) == SHAPE_AUTO and not _sharp.has(Vector2i(x, z))


## A cell's four top corners, in height steps (fractions on a slope): north-west, north-east, south-east,
## south-west - (x, z), (x + 1, z), (x + 1, z + 1), (x, z + 1).
## (Worked out once per cell and kept: the terrain, the grass and everything standing on the ground ask for the
## same corners over and over. Any change to the ground - set_height, set_ground, set_shape, set_relief, the nodes
## (refresh_shape) - clears the store.)
var _kstore: Array = []


func forget_corners() -> void:
	_kstore = []
	_pools = {}


func corners(x: int, z: int) -> PackedFloat32Array:
	if x >= 0 and z >= 0 and x < width and z < depth:
		if _kstore.is_empty():
			_kstore.resize(width * depth)
		var i := z * width + x
		if _kstore[i] == null:
			_kstore[i] = _corners_now(x, z)
		return _kstore[i]
	return _corners_now(x, z)


func _corners_now(x: int, z: int) -> PackedFloat32Array:
	var out := _relief_corners(x, z)
	if not relief.is_empty() and has_land(x, z):  # (the coast: never a notch down into the sea - _coast_floor)
		var vx := [x, x + 1, x + 1, x]
		var vz := [z, z, z + 1, z + 1]
		for i in 4:
			if _coast_corner(vx[i], vz[i]):
				out[i] = maxf(out[i], _coast_floor(vx[i], vz[i]))
	return out


func _relief_corners(x: int, z: int) -> PackedFloat32Array:
	var out := _cell_corners(x, z)
	if not relief.is_empty():
		out[0] += relief_at(x, z)
		out[1] += relief_at(x + 1, z)
		out[2] += relief_at(x + 1, z + 1)
		out[3] += relief_at(x, z + 1)
	return out


## The open islands' coast: the relief dips each grid corner on the sea a step under, so a beach runs down into
## the water - but on land higher than the beach that made a sharp V notch (one corner far under the other three).
## A corner where land meets the sea goes no lower than COAST_DROP steps under the lowest inland corner of the
## land beside it (the same for every cell sharing it: no seams). A low beach still slopes under the water.
const COAST_DROP := 1.0


## A grid corner with land on one side of it and the sea (no ground) on another.
func _coast_corner(vx: int, vz: int) -> bool:
	var land := false
	var sea := false
	for c: Vector2i in [Vector2i(vx - 1, vz - 1), Vector2i(vx, vz - 1), Vector2i(vx - 1, vz), Vector2i(vx, vz)]:
		if not has_ground(c.x, c.y):
			sea = true
		elif has_land(c.x, c.y):
			land = true
	return land and sea


func _coast_floor(vx: int, vz: int) -> float:
	var f := -INF
	for c: Vector2i in [Vector2i(vx - 1, vz - 1), Vector2i(vx, vz - 1), Vector2i(vx - 1, vz), Vector2i(vx, vz)]:
		if not has_land(c.x, c.y):
			continue
		var k := _relief_corners(c.x, c.y)
		var cx := [c.x, c.x + 1, c.x + 1, c.x]
		var cz := [c.y, c.y, c.y + 1, c.y + 1]
		var lo := INF
		for j in 4:
			if not _coast_corner(cx[j], cz[j]):
				lo = minf(lo, k[j])
		if lo < INF:
			f = maxf(f, lo - COAST_DROP)
	return f


func _cell_corners(x: int, z: int) -> PackedFloat32Array:
	var h := float(floor_height(x, z))
	var out := PackedFloat32Array([h, h, h, h])
	if not has_land(x, z) or _sharp.has(Vector2i(x, z)):
		return out
	var s := shape_at(x, z)
	if s == SHAPE_SHARP:
		return out
	if s == SHAPE_RAMP:  # down to its lowest neighbour (north, east, south, west: the first of the lowest)
		var best := -1
		var low := h
		var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
		for i in 4:
			var n: Vector2i = Vector2i(x, z) + sides[i]
			if has_land(n.x, n.y) and float(height_at(n.x, n.y)) < low:
				low = float(height_at(n.x, n.y))
				best = i
		if best >= 0:  # the two corners on that side
			out[best] = low
			out[(best + 1) % 4] = low
		return out
	if not smooth():
		return out
	var vx := [x, x + 1, x + 1, x]
	var vz := [z, z, z + 1, z + 1]
	for i in 4:
		# The cells round this corner that round off (the sea, a pool, a node's cell, a ramp or a ledge keep their
		# own corners and don't count), in groups split at a cliff (a rise of more than a step): this cell takes its
		# group's average, so every cell that rounds here agrees on the corner - no wedge-shaped step between two
		# slopes where one end of their edge rounds and the other doesn't. A group spanning more than SMOOTH_SPAN
		# is a cliff: each keeps its own height.
		var hs: Array[float] = []
		for c: Vector2i in [Vector2i(vx[i] - 1, vz[i] - 1), Vector2i(vx[i], vz[i] - 1), Vector2i(vx[i] - 1, vz[i]), Vector2i(vx[i], vz[i])]:
			if _rounds(c.x, c.y):
				hs.append(float(height_at(c.x, c.y)))
		hs.sort()
		var lo := 0
		var hi := 0
		for j in range(1, hs.size()):  # (the group with this cell's own height in it)
			if hs[j] - hs[j - 1] > 1.0:
				if hs[j - 1] >= h:
					break
				lo = j
			hi = j
		var sum := 0.0
		for j in range(lo, hi + 1):
			sum += hs[j]
		if hs.size() > 0 and hs[hi] - hs[lo] <= SMOOTH_SPAN:
			out[i] = sum / float(hi - lo + 1)
			# A node's pad or a ramp here keeps its own corner (pads flat, ramps their slope): the group meets it
			# there instead, so no V-shaped step opens along the edge it shares with them. Every cell of the group
			# sees the same cells and picks the same corner (the nearest to its average; a tie: the higher).
			var pick := INF
			for c: Vector2i in [Vector2i(vx[i] - 1, vz[i] - 1), Vector2i(vx[i], vz[i] - 1), Vector2i(vx[i] - 1, vz[i]), Vector2i(vx[i], vz[i])]:
				if not _fixed_corner(c.x, c.y):
					continue
				var v: float = _cell_corners(c.x, c.y)[(vx[i] - c.x) + 3 * (vz[i] - c.y) - 2 * (vx[i] - c.x) * (vz[i] - c.y)]
				if maxf(v, hs[hi]) - minf(v, hs[lo]) > SMOOTH_SPAN:
					continue  # (a cliff between them: each keeps its own)
				var dv := absf(v - out[i])
				var dp := absf(pick - out[i])
				if dv < dp - 0.0001 or (absf(dv - dp) <= 0.0001 and v > pick):
					pick = v
			if pick < INF:
				out[i] = pick
	return out


## A cell whose corners are its own (a node's pad, a ramp) that the smooth ground round it meets: _cell_corners.
func _fixed_corner(x: int, z: int) -> bool:
	return has_land(x, z) and (_sharp.has(Vector2i(x, z)) or shape_at(x, z) == SHAPE_RAMP)


## The ground's height (world y) at a point, on the slope it's on (MapEnemies, things placed on a cell).
func surface_y(at: Vector3) -> float:
	var c := cell_of(at)
	if not in_bounds(c.x, c.y):
		return 0.0
	var k := corners(c.x, c.y)
	var u := clampf(at.x / CELL - c.x, 0.0, 1.0)
	var v := clampf(at.z / CELL - c.y, 0.0, 1.0)
	if u >= v:  # (the terrain's two triangles: north-east of the diagonal, then south-west)
		return (k[0] + u * (k[1] - k[0]) + v * (k[2] - k[1])) * STEP
	return (k[0] + v * (k[3] - k[0]) + u * (k[2] - k[3])) * STEP
