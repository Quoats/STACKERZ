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


## `own`: this machine's copy, even in someone else's game (only for something to look at: an island far off).
static func load_file(p: String, own := false) -> MapData:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p)) if own else Content.json(p)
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
	_vval = PackedFloat32Array()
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
			var vals := str(r_rows[z]).split_floats(" ", false)  # (whole numbers: read by the engine, many times quicker)
			for x in mini(width + 1, vals.size()):
				relief[z * (width + 1) + x] = vals[x] / RELIEF_UNITS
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
	_vval = PackedFloat32Array()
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
	_vval = PackedFloat32Array()
	_pools = {}
	if in_bounds(x, z) and ground[z][x] != g:
		var row := ground[z]
		ground[z] = row.substr(0, x) + g + row.substr(x + 1)


func set_height(x: int, z: int, h: int) -> void:
	_kstore = []
	_vval = PackedFloat32Array()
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
	_vval = PackedFloat32Array()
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


## The places clearing `id` opened: open now, not cleared, with no other way they could have been.
func opened_by(id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if open_all or Session.map_unlock_all:
		return out
	for n: Dictionary in nodes:
		if str(n.get("type", "")) == "start" or bool(n.get("secret", false)) or is_cleared(n) or not is_unlocked(n):
			continue
		var by_it := false
		var other := false
		for pr in paths:
			var from: String = str(pr[0]) if pr[1] == n.id else (str(pr[1]) if pr[0] == n.id else "")
			if from == "":
				continue
			var o := node(from)
			if o.is_empty() or not is_cleared(o) or not (pr[1] == n.id or o.get("type", "") != "level"):
				continue
			if from == id:
				by_it = true
			else:
				other = true
		if by_it and not other:
			out.append(n)
	return out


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
	_vval = PackedFloat32Array()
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
	_vval = PackedFloat32Array()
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
	_vval = PackedFloat32Array()
	_pools = {}
	_sharp.clear()
	for n in nodes:
		_sharp[node_cell(n)] = true


## The same, but the corners already worked out stay if nothing they come from has changed since: whatever changes the
## ground clears them itself (set_ground, set_height...), so only the nodes' cells are left to compare. (An island's
## collision threw away what building its ground had just worked out: over a second on a phone, as play began.)
func keep_shape() -> void:
	var sharp := {}
	for n in nodes:
		sharp[node_cell(n)] = true
	if _kstore.is_empty() or sharp != _sharp:
		refresh_shape()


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
	_vval = PackedFloat32Array()
	_pools = {}


func corners(x: int, z: int) -> PackedFloat32Array:
	if x >= 0 and z >= 0 and x < width and z < depth:
		if _kstore.is_empty():
			_kstore.resize(width * depth)
			_coast_reset()
		var i := z * width + x
		if _kstore[i] == null:
			_kstore[i] = _corners_now(x, z)
		return _kstore[i]
	return _corners_now(x, z)


func _corners_now(x: int, z: int) -> PackedFloat32Array:
	if _kstore.is_empty():
		_coast_reset()  # (whatever changed since: its grid corners worked out again)
	var out := _relief_corners_k(x, z).duplicate()
	if not relief.is_empty() and has_land(x, z):  # (the coast: never a notch down into the sea - _coast_floor)
		var vx := [x, x + 1, x + 1, x]
		var vz := [z, z, z + 1, z + 1]
		for i in 4:
			if _coast_corner_k(vx[i], vz[i]):
				out[i] = maxf(out[i], _coast_floor_k(vx[i], vz[i]))
	return out


## _coast_corner and _coast_floor for each grid corner, worked out once: four cells share a grid corner, and each
## asked the same (with the four cells round it, and their corners in turn) - most of an island's build time.
## Kept as long as the cells' corners are (_kstore: whatever changes those clears it, and this with it).
var _coast_k := PackedByteArray()      # per grid corner: 0 not worked out yet, 1 not the coast, 2 the coast
var _coast_f := PackedFloat64Array()   # per grid corner: its floor (NAN: not worked out yet)
var _rel_k: Array = []                 # per cell: _relief_corners (null: not worked out yet)


func _coast_reset() -> void:
	var n := (width + 1) * (depth + 1)
	_coast_k.resize(n)
	_coast_k.fill(0)
	_coast_f.resize(n)
	_coast_f.fill(NAN)
	_rel_k.resize(width * depth)
	_rel_k.fill(null)


## _relief_corners, kept (don't change what it gives back: a copy, if it's to be changed).
func _relief_corners_k(x: int, z: int) -> PackedFloat32Array:
	if x < 0 or z < 0 or x >= width or z >= depth or _rel_k.is_empty():
		return _relief_corners(x, z)
	var i := z * width + x
	if _rel_k[i] == null:
		_rel_k[i] = _relief_corners(x, z)
	return _rel_k[i]


func _coast_corner_k(vx: int, vz: int) -> bool:
	if vx < 0 or vz < 0 or vx > width or vz > depth or _coast_k.is_empty():
		return _coast_corner(vx, vz)
	var i := vz * (width + 1) + vx
	if _coast_k[i] == 0:
		_coast_k[i] = 2 if _coast_corner(vx, vz) else 1
	return _coast_k[i] == 2


func _coast_floor_k(vx: int, vz: int) -> float:
	if vx < 0 or vz < 0 or vx > width or vz > depth or _coast_f.is_empty():
		return _coast_floor(vx, vz)
	var i := vz * (width + 1) + vx
	if is_nan(_coast_f[i]):
		_coast_f[i] = _coast_floor(vx, vz)
	return _coast_f[i]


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
		var k := _relief_corners_k(c.x, c.y)
		var cx := [c.x, c.x + 1, c.x + 1, c.x]
		var cz := [c.y, c.y, c.y + 1, c.y + 1]
		var lo := INF
		for j in 4:
			if not _coast_corner_k(cx[j], cz[j]):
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
	if s == SHAPE_RAMP:
		return _ramp_corners(x, z)
	if not smooth():
		return out
	if _vval.is_empty():
		_solve_corners()
	for i in 4:
		out[i] = _vval[((z + K_VZ[i]) * (width + 1) + x + K_VX[i]) * 4 + K_POS[i]]
	return out


# A cell's corner i (NW, NE, SE, SW) is grid corner (x + K_VX[i], z + K_VZ[i]), where the cell sits at K_POS[i] of
# the four cells round it (0 north-west, 1 north-east, 2 south-west, 3 south-east of the grid corner); the cell at
# position p has that grid corner as its corner K_CORNER[p].
const K_VX := [0, 1, 1, 0]
const K_VZ := [0, 0, 1, 1]
const K_POS := [3, 2, 0, 1]
const K_CORNER := [2, 3, 1, 0]
# The cell pairs round a grid corner: the four sharing an edge, then the two diagonals.
const K_PAIRS := [[0, 1], [2, 3], [0, 2], [1, 3], [0, 3], [1, 2]]

var ready_made := {}  # (what IslandBake made ahead for this very island: its picture, its grounds' blend)
var _vval := PackedFloat32Array()  # the rounded corners: 4 per grid corner, by position (_solve_corners)


## A ramp's corners: down to its lowest neighbour, and level with the other ramps it meets on a grid corner.
func _ramp_corners(x: int, z: int) -> PackedFloat32Array:
	var out := _ramp_shape(x, z)
	# Ramps that meet on a grid corner agree on it: an L of two ramps (one down to the south, its neighbour down to
	# the east) or a diagonal stair of them each wanted their own height there - a V-shaped step between them. Each
	# takes the ramps' average there; the ramp still runs from its top down to its foot. (A node's pad on that
	# corner: left as they are - the pad stays flat and the ramps meet it.)
	for i in 4:
		var vx: int = x + K_VX[i]
		var vz: int = z + K_VZ[i]
		var lo := INF
		var hi := -INF
		var sum := 0.0
		var n := 0
		var pad := false
		for p in 4:
			var cx := vx - 1 + (p & 1)
			var cz := vz - 1 + (p >> 1)
			if not has_land(cx, cz):
				continue
			if _sharp.has(Vector2i(cx, cz)):
				pad = true
				break
			if shape_at(cx, cz) == SHAPE_RAMP:
				var v: float = out[i] if (cx == x and cz == z) else _ramp_shape(cx, cz)[K_CORNER[p]]
				lo = minf(lo, v)
				hi = maxf(hi, v)
				sum += v
				n += 1
		if not pad and n > 1 and hi - lo > 0.0001:
			out[i] = sum / float(n)
	return out


## A ramp on its own: the two corners on the side of its lowest neighbour (north, east, south, west: the first of
## the lowest) go down to that neighbour's height.
func _ramp_shape(x: int, z: int) -> PackedFloat32Array:
	var h := float(floor_height(x, z))
	var out := PackedFloat32Array([h, h, h, h])
	var best := -1
	var low := h
	var sides: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	for i in 4:
		var n: Vector2i = Vector2i(x, z) + sides[i]
		if has_land(n.x, n.y) and float(height_at(n.x, n.y)) < low:
			low = float(height_at(n.x, n.y))
			best = i
	if best >= 0:
		out[best] = low
		out[(best + 1) % 4] = low
	return out


## Smooth hills, the whole map at once. On each grid corner the cells that round off (the sea, a pool, a node's
## cell, a ramp or a ledge keep their own corners) join in groups - cells a step or less apart - and each group's
## cells share one corner height: the group's average. A group may span at most SMOOTH_SPAN steps; past that the
## rise is a cliff. Two cells sharing an edge either meet at both ends of it or at neither: a 2-step rise that a
## 1-step cell links up at one end rounds along that whole edge (and on along the rise while it keeps linking),
## never a slope at one end and a cliff at the other - the V-shaped wedge step. A node's pad or a ramp on the corner
## keeps its own corner: a group meets it there (the nearest of them to its average; a tie: the higher).
func _solve_corners() -> void:
	var vw := width + 1
	var nv := vw * (depth + 1)
	# Each cell once (a ring of sea round the map): does it round off, its height, a pad's or ramp's own corners.
	var cw := width + 2
	var rnd := PackedByteArray()
	rnd.resize(cw * (depth + 2))
	var hc := PackedFloat32Array()
	hc.resize(cw * (depth + 2))
	var fk := {}  # cell index -> the pad's or ramp's corners
	var rows: Variant = extra.get("shape")
	for z in depth:
		var srow := str((rows as Array)[z]) if rows is Array and z < (rows as Array).size() else ""
		for x in width:
			var g := ground_at(x, z)
			if g == "." or g == POOL or g == MOLTEN or g == CRUMBLE:
				continue
			var ci := (z + 1) * cw + x + 1
			var s := srow[x] if x < srow.length() else SHAPE_AUTO
			if s == SHAPE_AUTO and not _sharp.has(Vector2i(x, z)):
				rnd[ci] = 1
				hc[ci] = float(height_at(x, z))
			elif s == SHAPE_RAMP or _sharp.has(Vector2i(x, z)):
				fk[ci] = _cell_corners(x, z)
	var hs := PackedFloat32Array()
	hs.resize(nv * 4)
	var lab := PackedInt32Array()  # each cell's group on the grid corner: the lowest position in it (-1: doesn't round)
	lab.resize(nv * 4)
	var fixed := PackedInt32Array()  # the grid corners with a pad or a ramp on them
	for vz in depth + 1:
		for vx in vw:
			var b := (vz * vw + vx) * 4
			var any := 0
			var has_fixed := false
			for p in 4:
				var ci := (vz + (p >> 1)) * cw + vx + (p & 1)
				if rnd[ci] == 1:
					lab[b + p] = p
					hs[b + p] = hc[ci]
					any += 1
				else:
					lab[b + p] = -1
					has_fixed = has_fixed or fk.has(ci)
			if has_fixed:
				fixed.append(vz * vw + vx)
			if any < 2:
				continue
			var lo := INF
			var hi := -INF
			for p in 4:
				if lab[b + p] >= 0:
					lo = minf(lo, hs[b + p])
					hi = maxf(hi, hs[b + p])
			if hi - lo <= 1.0:  # (level ground, or a gentle step: all one group)
				var first := -1
				for p in 4:
					if lab[b + p] >= 0:
						if first < 0:
							first = p
						lab[b + p] = first
				continue
			for want in [0.0, 1.0]:  # (level neighbours first)
				for pr: Array in K_PAIRS:
					var p: int = pr[0]
					var q: int = pr[1]
					if lab[b + p] >= 0 and lab[b + q] >= 0 and absf(hs[b + p] - hs[b + q]) == want:
						_join_slots(lab, hs, b, p, q, false)
	var work := PackedInt32Array()
	work.resize(nv)
	for v in nv:
		work[v] = nv - 1 - v
	var queued := PackedByteArray()
	queued.resize(nv)
	queued.fill(1)
	var vals := PackedFloat32Array()
	vals.resize(nv * 4)
	while true:
		_spread_joins(lab, hs, work, queued, vw)
		# Groups that meet a pad or a ramp on the same corner share its height: they've joined there.
		var joined := false
		for v in fixed:
			_corner_values(lab, hs, vals, v, vw, fk, cw)
			var b := v * 4
			for pr: Array in K_PAIRS:
				var p: int = pr[0]
				var q: int = pr[1]
				if lab[b + p] >= 0 and lab[b + q] >= 0 and lab[b + p] != lab[b + q] and absf(vals[b + p] - vals[b + q]) < 0.0001:
					_join_slots(lab, hs, b, p, q, true)
					joined = true
					if queued[v] == 0:
						queued[v] = 1
						work.append(v)
		if not joined:
			break
	# Every group's height: its average (a lone cell: its own height), or the pad's or ramp's corner it meets.
	for v in nv:
		var b := v * 4
		var plain := true
		for p in 4:
			if lab[b + p] >= 0 and lab[b + p] != p:
				plain = false
				break
		if plain:
			for p in 4:
				vals[b + p] = hs[b + p]
		else:
			_corner_values(lab, hs, vals, v, vw, {}, cw)
	for v in fixed:
		_corner_values(lab, hs, vals, v, vw, fk, cw)
	_vval = vals


## Join the groups of positions p and q on the grid corner at slot b (unless that spans more than SMOOTH_SPAN steps).
func _join_slots(lab: PackedInt32Array, hs: PackedFloat32Array, b: int, p: int, q: int, force: bool) -> bool:
	var a := lab[b + p]
	var c := lab[b + q]
	if a == c:
		return false
	if not force:
		var lo := INF
		var hi := -INF
		for r in 4:
			if lab[b + r] == a or lab[b + r] == c:
				lo = minf(lo, hs[b + r])
				hi = maxf(hi, hs[b + r])
		if hi - lo > SMOOTH_SPAN:
			return false
	var keep := mini(a, c)
	var drop := maxi(a, c)
	for r in 4:
		if lab[b + r] == drop:
			lab[b + r] = keep
	return true


## Two cells joined at one end of the edge they share join at the other end too (and so on, along the rise).
func _spread_joins(lab: PackedInt32Array, hs: PackedFloat32Array, work: PackedInt32Array, queued: PackedByteArray, vw: int) -> void:
	# The edges round a grid corner: positions (p, q) here are (op, oq) on the grid corner at (dx, dz) from it.
	const EDGES := [[0, 1, 0, -1, 2, 3], [2, 3, 0, 1, 0, 1], [0, 2, -1, 0, 1, 3], [1, 3, 1, 0, 0, 2]]
	var nv := queued.size()
	while not work.is_empty():
		var v := work[work.size() - 1]
		work.resize(work.size() - 1)
		queued[v] = 0
		var b := v * 4
		var vx := v % vw
		var vz := v / vw
		for e: Array in EDGES:
			var p: int = e[0]
			var q: int = e[1]
			if lab[b + p] < 0 or lab[b + p] != lab[b + q]:
				continue
			var ox: int = vx + e[2]
			var oz: int = vz + e[3]
			if ox < 0 or ox >= vw or oz < 0 or oz * vw >= nv:
				continue
			var ov := oz * vw + ox
			var ob := ov * 4
			if lab[ob + e[4]] != lab[ob + e[5]] and _join_slots(lab, hs, ob, e[4], e[5], false) and queued[ov] == 0:
				queued[ov] = 1
				work.append(ov)


## Each rounding cell's height on the grid corner v: its group's average, or the pad's or ramp's corner it meets
## (fk: their corners, by cell index on a grid cw wide with a ring round the map).
func _corner_values(lab: PackedInt32Array, hs: PackedFloat32Array, vals: PackedFloat32Array, v: int, vw: int, fk: Dictionary, cw: int) -> void:
	var b := v * 4
	var vx := v % vw
	var vz := v / vw
	for g in 4:
		if lab[b + g] != g:
			continue
		var lo := INF
		var hi := -INF
		var sum := 0.0
		var n := 0
		for r in 4:
			if lab[b + r] == g:
				lo = minf(lo, hs[b + r])
				hi = maxf(hi, hs[b + r])
				sum += hs[b + r]
				n += 1
		var avg := sum / float(n)
		var pick := INF
		if not fk.is_empty():
			for p in 4:
				var ci := (vz + (p >> 1)) * cw + vx + (p & 1)
				if not fk.has(ci):
					continue
				var fv: float = fk[ci][K_CORNER[p]]
				if maxf(fv, hi) - minf(fv, lo) > SMOOTH_SPAN:
					continue  # (a cliff between them: each keeps its own)
				var dv := absf(fv - avg)
				var dp := absf(pick - avg)
				if dv < dp - 0.0001 or (absf(dv - dp) <= 0.0001 and fv > pick):
					pick = fv
		var out := avg if pick == INF else pick
		for r in 4:
			if lab[b + r] == g:
				vals[b + r] = out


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
