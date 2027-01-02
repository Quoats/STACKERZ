class_name Level extends Node2D

## A stage: a character grid of terrain plus a list of entities. Terrain renders
## through a TileMapLayer built from the theme's generated tileset (auto-tiled),
## and its collision comes from the same tiles.
##
## File format (format 2):
##   name, theme ("meadow" | "cave" | "snow" | "castle" | "haunt" | "manor" | "west" | "pirate" | "desert" | "alien"), spawn [x, y]
##   tiles: one string per row. Legend:
##     .  empty           #  ground          %  alt ground (ice in snow = slippery)
##     =  one-way ledge   /  slope up-right  \  slope up-left
##     ^  spikes          ~  liquid (deadly) p  pipe (2 wide)
##     w  water: swim in it (drawn see-through over everyone)
##     -  half block: solid in the top half of its cell, so only a crouching
##        (crawling, rolling, sliding) player fits under it
##     B  brick block     ?  power-up block  o  coin
##     H  hidden power-up block: invisible and not solid until someone jumps
##        into it from below      C  coin brick: looks like a brick, pays coins
##     I  ice block (slippery in every theme)
##     N  bounce block: landing on it throws you high (hold jump: higher)
##     <  >  conveyor belt carrying whoever stands on it left / right
##     X  crumble block: gives way soon after someone stands on it
##     |  ladder: up / down to climb, jump to let go
##   entities: [{type, x, y, ...props}]  (x, y = cell; the thing stands on the
##     bottom of that cell). Types and props: scripts/game/catalog.gd.
##   Bonus rooms ("room" entities) sit past the right end of the main level;
##   the camera never shows them from outside, warp pipes lead in and out.

signal block_hit(block: Block, by: Player)
signal block_broken(at: Vector2)

const TILE := 64
const HEADROOM := 6          # rows above the grid the camera may show
const TERRAIN := "#%/\\"     # auto-tile together
const STANDABLE := "#%/\\=p^B?C-IN<>X"
const SOLID_CELL := "#%p^B?CIN<>X"
const BLOCKS := "B?HCX"
const MERGED := "#%p^IN<>"   # full solid cells merged into collision boxes (blocks bring their own)
const CRUMBLE_TIME := 0.45   # standing on a crumble block -> it gives way this much later

var title := "Untitled"
var theme := "meadow"
var music := ""              # track name; "" = the theme's track
var style := ""              # its art style when played: "ink", "pixel" ("" or "3d": Ink, or Pixel with Pixel levels)
var minigame: Dictionary = {} # versus rules, see Minigame ({} = a normal level)
var width := 0
var height := 0
var rows: Array[PackedByteArray] = []
var rev := 0  # goes up whenever a cell changes (BotNav: its map of the level is still good while this holds)
var entity_defs: Array = []
var bounds := Rect2()
var spawn := Vector2.ZERO
var spawn_cell := Vector2i(2, 10)
var editor_mode := false     # editor: show coins as markers, no gameplay

var tiles: TileMapLayer
var decor: TileMapLayer
var water: TileMapLayer  # "w" cells, over the players and see-through
var blocks: Dictionary = {}  # Vector2i -> Block
var rooms: Array[Rect2] = [] # bonus rooms, from "room" entities
var main_rect := Rect2()     # the level without its bonus rooms
var _markers: Dictionary = {} # Vector2i -> Sprite2D (editor coin markers)
var _hidden := 0             # hidden blocks not found yet
var _needs_build := false


## The 3D sections a level's portals lead into (portal3d.gd: world map files), for bundling and reading ahead.
static func sections_of(path: String) -> Array[String]:
	var out: Array[String] = []
	var d: Variant = Content.json(path)
	if d is Dictionary:
		for e: Variant in d.get("entities", []):
			if e is Dictionary and str(e.get("type", "")) == "portal3d":
				var to := str(e.get("section", ""))
				if to != "" and not out.has(to):
					out.append(to)
	return out


## A level's own 3D sections (id -> a map in MapData's dictionary form), saved inside the level's file:
## its 3D portals lead into them by id (portal3d.gd), and `start_section` starts the level in one of them.
var sections: Dictionary = {}
var start_section := ""


## A new 3D section for a level: a little island in its theme with a Start and an exit back (both drawn as portals in there).
static func blank_section(p_theme: String, title := "3D section") -> Dictionary:
	var m := MapData.blank(16, 12, p_theme if MapData.THEME_GROUND.has(p_theme) else "meadow")
	m["name"] = title
	(m["nodes"] as Array).append({"id": "exit", "type": "pipe", "cell": [12, 3], "portal": ""})
	m["paths"] = [["start", "exit"]]
	return m


## A new level played wholly in 3D: its 2D part is only a little landing, and it starts in its 3D section
## "main", a course from the Start up to a goal flag with a checkpoint half way (the level editor's New 3D level).
static func blank_3d(p_theme := "meadow", title := "New 3D Level") -> Dictionary:
	var th := p_theme if MapData.THEME_GROUND.has(p_theme) else "meadow"
	var d := {"format": 2, "name": title, "theme": th}  # (3D only: no side-on part, see three_only)
	var w := 14
	var depth := 40
	var m := MapData.blank(w, depth, th)
	m["name"] = title
	var rows: Array = m["height"]
	for z in depth:  # steps up toward the goal
		var h := clampi((depth - 4 - z) / 9, 0, 3)
		rows[z] = str(h).repeat(w)
	m["nodes"] = [{"id": "start", "type": "start", "cell": [7, depth - 3]}]
	m["entities"] = [{"type": "goal", "cell": [7, 2]}, {"type": "checkpoint", "cell": [7, depth / 2]},
		{"type": "coin", "cell": [6, depth - 8]}, {"type": "coin", "cell": [7, depth - 8]}, {"type": "coin", "cell": [8, depth - 8]}]
	d["sections"] = {"main": m}
	d["start_section"] = "main"
	return d


static func load_file(path: String) -> Level:
	var d = Content.json(path)
	if not d is Dictionary:
		push_error("Level: could not parse %s" % path)
		return null
	return from_dict(d)


## What some ? blocks hold (Vector2i cell -> a power-up kind, or "1up"): the rest give the theme's cycle
## (World._on_block_hit). Saved as "blocks": {"x,y": kind}.
var block_items := {}
## Editing: what a ? block painted now holds ("" the usual cycle). The editor sets it (its "Holds" picker).
var paint_item := ""


static func from_dict(d: Dictionary, for_editor := false) -> Level:
	var lvl := Level.new()
	lvl.editor_mode = for_editor
	lvl.load_dict(d)
	return lvl


static func blank(w: int, h: int, p_theme := "meadow") -> Dictionary:
	var t: Array = []
	for y in h:
		t.append(("#" if y >= h - 3 else ".").repeat(w))
	return {"format": 2, "name": "New Level", "theme": p_theme, "spawn": [2, h - 4], "tiles": t, "entities": []}


## A 3D-only level (it starts in one of its 3D sections and has no side-on part): its file has no "tiles".
## The level still needs a little side-on stage underneath to come back to between sections (a landing,
## never seen in play), so loading one makes that landing, and saving leaves it out again (three_only()).
const LANDING_W := 30
const LANDING_H := 14


static func landing_tiles() -> Array:
	return (blank(LANDING_W, LANDING_H)["tiles"] as Array).duplicate()


## True when this level is 3D only: it starts in a 3D section, and its side-on part is just the landing
## with nothing on it (paint or place anything there and it's a level with a 2D part again).
func three_only() -> bool:
	if start_section == "" or not sections.has(start_section) or not entity_defs.is_empty() or not block_items.is_empty():
		return false
	if width != LANDING_W or height != LANDING_H or spawn_cell != Vector2i(2, LANDING_H - 4):
		return false
	var want := landing_tiles()
	for y in height:
		if rows[y].get_string_from_ascii() != str(want[y]):
			return false
	return true


func load_dict(d: Dictionary) -> void:
	if not d.has("tiles") and str(d.get("start_section", "")) != "":  # (3D only: its landing, made here)
		d = d.duplicate()
		d["tiles"] = landing_tiles()
		d["spawn"] = [2, LANDING_H - 4]
	title = str(d.get("name", "Untitled"))
	theme = d.get("theme", "meadow")
	if not theme in Art.THEMES:
		theme = "meadow"
	music = str(d.get("music", ""))
	style = str(d.get("style", ""))
	minigame = (d.get("minigame", {}) as Dictionary).duplicate() if d.get("minigame") is Dictionary else {}
	var src: Array = d.get("tiles", [])
	height = src.size()
	width = 0
	for r in src:
		width = maxi(width, str(r).length())
	rows.clear()
	rev += 1
	for r in src:
		var line := str(r)
		line += ".".repeat(width - line.length())
		rows.append(line.to_ascii_buffer())
	entity_defs = (d.get("entities", []) as Array).duplicate(true)
	block_items.clear()
	var held: Dictionary = d.get("blocks", {}) if d.get("blocks") is Dictionary else {}
	for k: String in held:
		var xy := k.split(",")
		if xy.size() == 2:
			block_items[Vector2i(int(xy[0]), int(xy[1]))] = str(held[k])
	sections = (d.get("sections", {}) as Dictionary).duplicate(true) if d.get("sections") is Dictionary else {}
	start_section = str(d.get("start_section", ""))
	var s: Array = d.get("spawn", [2, height - 4])
	spawn_cell = Vector2i(int(s[0]), int(s[1]))
	_update_geometry()
	if is_inside_tree():
		_rebuild()
	else:
		_needs_build = true  # tile maps must be filled inside the tree; see _ready


## The style this level's side-on parts are drawn in while it's played (Styles.level_style).
func play_style() -> String:
	if style in ["ink", "pixel"]:
		return style
	return "ink" if Art.ink_on() else "pixel"


func _ready() -> void:
	if _needs_build:
		_needs_build = false
		_rebuild()


## `full`: always with the side-on part (an editing document, shared between editors); otherwise a 3D-only
## level leaves it out (its file: see three_only).
func to_dict(full := false) -> Dictionary:
	var out := {"format": 2, "name": title, "theme": theme}
	if full or not three_only():
		var t: Array = []
		for r in rows:
			t.append(r.get_string_from_ascii())
		out["spawn"] = [spawn_cell.x, spawn_cell.y]
		out["tiles"] = t
		out["entities"] = entity_defs.duplicate(true)
	if music != "":
		out["music"] = music
	if style != "":
		out["style"] = style
	if not minigame.is_empty():
		out["minigame"] = minigame.duplicate()
	var held := {}
	for c: Vector2i in block_items:
		if ch_str(c.x, c.y) in ["?", "H"]:  # (a block painted over since doesn't keep it)
			held["%d,%d" % [c.x, c.y]] = block_items[c]
	if not held.is_empty():
		out["blocks"] = held
	if not sections.is_empty():
		out["sections"] = sections.duplicate(true)
	if start_section != "":
		out["start_section"] = start_section
	return out


func _update_geometry() -> void:
	bounds = Rect2(0, -HEADROOM * TILE, width * TILE, (height + HEADROOM) * TILE)
	spawn = Vector2((spawn_cell.x + 0.5) * TILE, (spawn_cell.y + 1) * TILE)
	rooms.clear()
	main_rect = bounds
	for d: Dictionary in entity_defs:
		if d.get("type", "") == "room":
			var r := room_rect(d)
			rooms.append(r)
			main_rect.size.x = minf(main_rect.size.x, r.position.x)


## A "room" entity's box: placed at its bottom-left cell, w x h tiles.
static func room_rect(d: Dictionary) -> Rect2:
	var w := clampi(int(d.get("w", 24)), 6, 200)
	var h := clampi(int(d.get("h", 12)), 4, 100)
	return Rect2(int(d.get("x", 0)) * TILE, (int(d.get("y", 0)) - h + 1) * TILE, w * TILE, h * TILE)


## The bonus room containing `pos`, or an empty Rect2 in the main level.
func room_at(pos: Vector2) -> Rect2:
	for r in rooms:
		if r.has_point(pos):
			return r
	return Rect2()


# ============================================================================
# Grid queries (deterministic; used by gameplay)
# ============================================================================

func ch(cx: int, cy: int) -> int:
	if cy < 0 or cy >= height or cx < 0 or cx >= width:
		return 46  # "."
	return rows[cy][cx]


func ch_str(cx: int, cy: int) -> String:
	return _CHARS[46 if cy < 0 or cy >= height or cx < 0 or cx >= width else rows[cy][cx]]


## Every tile's letter, made once (asked for hundreds of times a tick).
static var _CHARS: Array = range(256).map(func(i: int) -> String: return char(i))
static var _sets := {}  # letters -> which of the 256 tiles they are (1 or 0)


## The tiles named in `which`, as a table to look a tile up in.
static func tile_set_of(which: String) -> PackedByteArray:
	var t := PackedByteArray()
	t.resize(256)
	for i in which.length():
		t[which.unicode_at(i) & 255] = 1
	_sets[which] = t
	return t


static var _solid := tile_set_of(SOLID_CELL)


static func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori(pos.x / TILE), floori(pos.y / TILE))


static func cell_rect(c: Vector2i) -> Rect2:
	return Rect2(c.x * TILE, c.y * TILE, TILE, TILE)


## Bottom-center of a cell: where something placed there stands.
static func anchor(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * TILE, (c.y + 1) * TILE)


func is_solid_cell(c: Vector2i) -> bool:
	return c.y >= 0 and c.y < height and c.x >= 0 and c.x < width and _solid[rows[c.y][c.x]] == 1


func can_stand_at(pos: Vector2) -> bool:
	return STANDABLE.contains(ch_str(floori(pos.x / TILE), floori(pos.y / TILE)))


## The ground's top surface at `x`, the one nearest `near_y` (a few cells up or down),
## following slopes ("/" "\\") and steps; INF when there's none close by.
func surface_y(x: float, near_y: float) -> float:
	var cx := floori(x / TILE)
	var lx := x - cx * TILE
	var best := INF
	for cy in range(floori(near_y / TILE) - 2, floori(near_y / TILE) + 3):
		var c := ch_str(cx, cy)
		if not STANDABLE.contains(c):
			continue
		var top := float(cy * TILE)
		if c == "/":
			top += TILE - lx
		elif c == "\\":
			top += lx
		elif SOLID_CELL.contains(ch_str(cx, cy - 1)) or ch_str(cx, cy - 1) == "/" or ch_str(cx, cy - 1) == "\\":
			continue  # buried: not a surface
		if absf(top - near_y) < absf(best - near_y):
			best = top
	return best


## Does `rect` overlap any cell holding `which` (e.g. "^" or "~")?
## Ladder pieces' rungs (the Creator's Ladder in a side-on level: entities/ladder3d.gd), climbed as "|" tiles.
var ladder_rects: Array[Rect2] = []


func touches(rect: Rect2, which: String) -> bool:
	if which.contains("|"):
		for r in ladder_rects:
			if r.intersects(rect):
				return true
	var end := rect.end - Vector2(0.01, 0.01)
	var x0 := floori(rect.position.x / TILE)
	var y0 := floori(rect.position.y / TILE)
	var x1 := floori(end.x / TILE)
	var y1 := floori(end.y / TILE)
	var got: Variant = _sets.get(which)
	var t: PackedByteArray = got if got != null else tile_set_of(which)
	if (x0 < 0 or y0 < 0 or x1 >= width or y1 >= height) and x1 >= x0 and y1 >= y0:
		if t[46] == 1:  # (past the edge it's all air)
			return true
		x0 = maxi(x0, 0)
		y0 = maxi(y0, 0)
		x1 = mini(x1, width - 1)
		y1 = mini(y1, height - 1)
	for cy in range(y0, y1 + 1):
		var row: PackedByteArray = rows[cy]
		for cx in range(x0, x1 + 1):
			if t[row[cx]] == 1:
				return true
	return false


## How far `pos` is under the surface of the liquid it's in (-1: not in liquid):
## deadly "~" or swimmable "w" water (a turtle floats on either).
func liquid_depth(pos: Vector2) -> float:
	var c := cell_of(pos)
	var ch := ch_str(c.x, c.y)
	if ch != "~" and ch != "w":
		return -1.0
	while c.y > 0 and ch_str(c.x, c.y - 1) == ch:
		c.y -= 1
	return pos.y - c.y * TILE


## Is `pos` in swimmable water?
func in_water(pos: Vector2) -> bool:
	var c := cell_of(pos)
	return ch_str(c.x, c.y) == "w"


## How grippy the floor under a position is (ice blocks, and ice in the snow theme, slide).
func friction_at(pos: Vector2) -> float:
	var c := cell_of(pos + Vector2(0, 4))
	var f := ch_str(c.x, c.y)
	if f == "I" or (f == "%" and theme == "snow") or Session.twist == "icy":
		return 0.12
	return 1.0


## The floor cell under a position (feet), e.g. "N" for a bounce block.
func floor_char(pos: Vector2) -> String:
	var c := cell_of(pos + Vector2(0, 4))
	return ch_str(c.x, c.y)


## A bounce block someone just bounced off squashes down and springs back (presentation only:
## the tile hides while a copy of it does the squash, then comes back; collision never changes).
const SQUASH_TIME := 0.32


func squash_bounce(pos: Vector2) -> void:
	var at := cell_of(pos + Vector2(0, 4))
	if ch_str(at.x, at.y) != "N" or tiles == null:
		return
	var s: Sprite2D = _squashing.get(at)
	if s == null:
		s = Sprite2D.new()
		s.texture = Art.tile_texture(theme, "bounce")
		s.centered = false
		s.offset = Vector2(0, -s.texture.get_height())  # (scaled from the block's bottom edge)
		s.position = Vector2(at.x * TILE, (at.y + 1) * TILE)
		s.scale = Vector2(float(TILE) / s.texture.get_width(), float(TILE) / s.texture.get_height())
		s.z_index = tiles.z_index
		s.set_meta(&"base", s.scale)
		tiles.add_sibling(s)
		_squashing[at] = s
		tiles.erase_cell(at)
	s.set_meta(&"t", SQUASH_TIME)
	set_process(true)


var _squashing: Dictionary = {}  # cell -> its squashing copy


func _process(delta: float) -> void:
	for at in _squashing.keys():
		var s: Sprite2D = _squashing[at]
		var t := maxf(float(s.get_meta(&"t")) - delta, 0.0)
		s.set_meta(&"t", t)
		var k := 1.0 - t / SQUASH_TIME          # 0 -> 1
		# down to 55% fast, then up past full (a little overshoot) and settle
		var y := 1.0 - 0.45 * sin(minf(k / 0.35, 1.0) * PI * 0.5) if k < 0.35 else \
			1.0 + 0.12 * sin((k - 0.35) / 0.65 * PI) * (1.0 - k)
		var base: Vector2 = s.get_meta(&"base")
		s.scale = Vector2(base.x * (1.0 + (1.0 - y) * 0.35), base.y * y)
		s.position.x = at.x * TILE - TILE * (1.0 - y) * 0.175   # (wider while squashed: stays centred)
		if t <= 0.0:
			s.queue_free()
			_squashing.erase(at)
			_refresh_cell(at.x, at.y)
	if _squashing.is_empty():
		set_process(false)


## Which way a conveyor under the feet carries: -1, 0 or 1.
func conveyor_at(pos: Vector2) -> float:
	match floor_char(pos):
		"<": return -1.0
		">": return 1.0
	return 0.0


## Crumble blocks someone stands on start to give way; once started they always do.
func tick_crumble(dt: float, players: Array[Player]) -> void:
	for p in players:
		if p.grounded and not p.dead:
			for x in [p.position.x - Tuning.BODY_W * 0.5 + 2.0, p.position.x + Tuning.BODY_W * 0.5 - 2.0]:
				var blk: Block = blocks.get(cell_of(Vector2(x, p.position.y + Tuning.FEET_Y + 4.0)))
				if blk != null and blk.kind == "X" and blk.crack_t < 0.0:
					blk.crack()
	var gone: Array[Block] = []
	for at: Vector2i in blocks:
		var blk: Block = blocks[at]
		if blk.kind == "X" and blk.crack_t >= 0.0:
			blk.crack_t += dt
			if blk.crack_t >= CRUMBLE_TIME:
				gone.append(blk)
	for blk in gone:
		_break_block(blk)


## Cracking crumble blocks, for the online desync hash.
func state_values(out: PackedFloat64Array) -> void:
	for at: Vector2i in blocks:
		var blk: Block = blocks[at]
		if blk.crack_t >= 0.0:
			out.append_array(PackedFloat64Array([at.x, at.y, blk.crack_t]))


## Highest surface in the column at x (flags, respawns).
func ground_at(x: float) -> float:
	var cx := floori(x / TILE)
	for cy in height:
		if STANDABLE.contains(ch_str(cx, cy)):
			return cy * TILE
	return spawn.y


## Cells holding `which`, in reading order (deterministic).
func cells_with(which: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cy in height:
		for cx in width:
			if which.contains(char(rows[cy][cx])):
				out.append(Vector2i(cx, cy))
	return out


# ============================================================================
# Editing
# ============================================================================

func set_ch(cx: int, cy: int, c: String) -> void:
	if cy < 0 or cy >= height or cx < 0 or cx >= width:
		return
	rows[cy][cx] = c.unicode_at(0)
	rev += 1
	_paint_item(Vector2i(cx, cy), c)
	for y in range(cy - 1, cy + 2):
		for x in range(cx - 2, cx + 3):
			_refresh_cell(x, y)


## Editing: a ? block painted takes the picked item; anything else painted there loses it.
func _paint_item(at: Vector2i, c: String) -> void:
	if not editor_mode:
		return
	if c in ["?", "H"] and paint_item != "":
		block_items[at] = paint_item
	else:
		block_items.erase(at)


## Many cells at once (editor fills and pastes): write them all, then refresh
## the tiles around them once instead of per cell.
func set_cells(cells: Array[Vector2i], c: String) -> void:
	var code := c.unicode_at(0)
	var lo := Vector2i(width, height)
	var hi := Vector2i(-1, -1)
	for at in cells:
		if at.x < 0 or at.y < 0 or at.x >= width or at.y >= height or rows[at.y][at.x] == code:
			continue
		rows[at.y][at.x] = code
		rev += 1
		_paint_item(at, c)
		lo = Vector2i(mini(lo.x, at.x), mini(lo.y, at.y))
		hi = Vector2i(maxi(hi.x, at.x), maxi(hi.y, at.y))
	for y in range(lo.y - 1, hi.y + 2):
		for x in range(lo.x - 2, hi.x + 3):
			_refresh_cell(x, y)


func resize(w: int, h: int) -> void:
	w = clampi(w, 20, 1000)
	h = clampi(h, 12, 200)
	var shift := h - height  # grow/shrink at the top so the floor stays put
	var out: Array[PackedByteArray] = []
	for y in h:
		var sy := y - shift
		var line := ".".repeat(w).to_ascii_buffer()
		if sy >= 0 and sy < height:
			for x in mini(w, width):
				line[x] = rows[sy][x]
		out.append(line)
	rows = out
	rev += 1
	width = w
	height = h
	spawn_cell.y += shift
	for e in entity_defs:
		e.y = int(e.get("y", 0)) + shift
	_update_geometry()
	if is_inside_tree():
		_rebuild()


func set_theme(t: String) -> void:
	if t in Art.THEMES and t != theme:
		theme = t
		_rebuild()


func set_spawn_cell(c: Vector2i) -> void:
	spawn_cell = c
	_update_geometry()


# ============================================================================
# Building the scene
# ============================================================================

func _rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	blocks.clear()
	_markers.clear()
	_hidden = 0
	# ink tiles are anti-aliased: the tile layers and block sprites under here inherit this
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if Art.theme_smooth(theme) \
		else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	decor = TileMapLayer.new()
	decor.tile_set = Art.tileset(theme)
	decor.collision_enabled = false
	decor.z_index = -1
	add_child(decor)
	tiles = TileMapLayer.new()
	tiles.tile_set = Art.tileset(theme)
	tiles.collision_enabled = false  # collision comes from _build_collision's merged boxes
	add_child(tiles)
	water = TileMapLayer.new()
	water.tile_set = Art.tileset(theme)
	water.collision_enabled = false
	water.z_index = 20  # over players (0-5) and entities, under effects and name tags
	add_child(water)
	for cy in height:
		for cx in width:
			_refresh_cell(cx, cy)
	if not editor_mode:
		_build_collision()


## Merge solid cells into as few rectangles as possible (rows first, then equal
## spans stacked vertically). A level of thousands of tiles ends up with a few
## dozen shapes: cheaper for every move_and_slide, and no seams to snag on.
func _build_collision(y0 := 0, y1 := -1, into: Node = null) -> void:
	if y1 < 0:
		y1 = height - 1
	if into == null:
		into = self
	var solid := StaticBody2D.new()
	solid.collision_layer = 1
	into.add_child(solid)
	var oneway := StaticBody2D.new()
	oneway.collision_layer = 8
	into.add_child(oneway)
	var open_spans: Dictionary = {}  # Vector2i(x0, x1) -> Rect2i being grown downward
	for cy in range(y0, y1 + 2):
		var spans: Dictionary = {}
		if cy <= y1:
			var cx := 0
			while cx < width:
				if MERGED.contains(ch_str(cx, cy)):
					var x0 := cx
					while cx < width and MERGED.contains(ch_str(cx, cy)):
						cx += 1
					spans[Vector2i(x0, cx)] = true
				else:
					cx += 1
		for key: Vector2i in open_spans.keys():
			if spans.has(key):
				var r: Rect2i = open_spans[key]
				r.size.y += 1
				open_spans[key] = r
				spans.erase(key)
			else:
				_add_box(solid, _cells_rect(open_spans[key]), false)
				open_spans.erase(key)
		for key: Vector2i in spans:
			open_spans[key] = Rect2i(key.x, cy, key.y - key.x, 1)
	for cy in range(y0, y1 + 1):
		var cx := 0
		while cx < width:
			var c := ch_str(cx, cy)
			if c == "=":
				var x0 := cx
				while cx < width and ch_str(cx, cy) == "=":
					cx += 1
				_add_box(oneway, Rect2(x0 * TILE, cy * TILE, (cx - x0) * TILE, 16.0), true)
				continue
			if c == "-":
				var h0 := cx
				while cx < width and ch_str(cx, cy) == "-":
					cx += 1
				_add_box(solid, Rect2(h0 * TILE, cy * TILE, (cx - h0) * TILE, TILE * 0.5), false)
				continue
			if c == "/" or c == "\\":
				var cs := CollisionShape2D.new()
				var poly := ConvexPolygonShape2D.new()
				var o := Vector2(cx * TILE, cy * TILE)
				if c == "/":
					poly.points = PackedVector2Array([o + Vector2(0, TILE), o + Vector2(TILE, 0), o + Vector2(TILE, TILE)])
				else:
					poly.points = PackedVector2Array([o, o + Vector2(TILE, TILE), o + Vector2(0, TILE)])
				cs.shape = poly
				solid.add_child(cs)
			cx += 1


## Rows y0..y1 were rewritten mid-game (The Floor Is Lava's endless tower): redraw them and give
## them collision of their own, in a node the caller frees when it's done with those rows. (Cells
## outside the band keep their old collision: a wall running through it is just covered twice.)
func build_rows(y0: int, y1: int) -> Node2D:
	for y in range(y0 - 1, y1 + 2):
		for x in width:
			_refresh_cell(x, y)
	var chunk := Node2D.new()
	chunk.name = "Rows%d" % y0
	add_child(chunk)
	_build_collision(y0, y1, chunk)
	return chunk


## Write one row's cells without redrawing (build_rows does that for a band at once).
func put_row(cy: int, line: String) -> void:
	if cy < 0 or cy >= height:
		return
	var b := line.to_ascii_buffer()
	rev += 1
	for x in mini(width, b.size()):
		rows[cy][x] = b[x]


static func _cells_rect(r: Rect2i) -> Rect2:
	return Rect2(r.position.x * TILE, r.position.y * TILE, r.size.x * TILE, r.size.y * TILE)


func _add_box(body: StaticBody2D, rect: Rect2, one_way: bool) -> void:
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	cs.shape = shape
	cs.position = rect.get_center()
	cs.one_way_collision = one_way
	body.add_child(cs)


func _refresh_cell(cx: int, cy: int) -> void:
	if cy < 0 or cy >= height or cx < 0 or cx >= width:
		return
	var at := Vector2i(cx, cy)
	var c := ch_str(cx, cy)
	_set_block(at, c)
	_set_marker(at, c)
	var tile_name := _tile_for(cx, cy, c)
	if tile_name == "":
		tiles.erase_cell(at)
	else:
		tiles.set_cell(at, 0, Art.tile_coords(theme, tile_name))
	var d := _decor_for(cx, cy, c)
	if d == "":
		decor.erase_cell(at)
	else:
		decor.set_cell(at, 0, Art.tile_coords(theme, d))
	if c == "w":
		water.set_cell(at, 0, Art.tile_coords(theme, "water" if ch_str(cx, cy - 1) == "w" else "water_top_0"))
	else:
		water.erase_cell(at)


func _tile_for(cx: int, cy: int, c: String) -> String:
	match c:
		"#":
			return "ground_%d" % _mask(cx, cy)
		"%":
			return "alt_%d" % _mask(cx, cy)
		"=":
			var l := ch_str(cx - 1, cy) == "="
			var r := ch_str(cx + 1, cy) == "="
			return "ledge_" + ("M" if l and r else ("R" if l else ("L" if r else "S")))
		"-":
			var l := "-#%".contains(ch_str(cx - 1, cy))
			var r := "-#%".contains(ch_str(cx + 1, cy))
			var above := ch_str(cx, cy - 1)
			var covered := TERRAIN.contains(above) or above == "-"
			return ("halfc_" if covered else "half_") + ("M" if l and r else ("R" if l else ("L" if r else "S")))
		"/":
			return "slope_r"
		"\\":
			return "slope_l"
		"^":
			return "spikes"
		"I":
			return "ice"
		"N":
			return "bounce"
		"<":
			return "conveyor_l_0"
		">":
			return "conveyor_r_0"
		"|":
			return "ladder"
		"~":
			return "liquid" if ch_str(cx, cy - 1) == "~" else "liquid_top_0"
		"p":
			var run := 0
			var x := cx - 1
			while ch_str(x, cy) == "p":
				run += 1
				x -= 1
			var top := ch_str(cx, cy - 1) != "p"
			return "pipe_" + ("T" if top else "B") + ("L" if run % 2 == 0 else "R")
	return ""


## Neighbour mask for auto-tiling: 1 above, 2 right, 4 below, 8 left.
## Off the left, right and bottom edges counts as solid so levels don't get rims there.
## Ice, bounce and conveyor blocks set into the ground join it too (no grass
## under them, no cliff edge beside them).
func _mask(cx: int, cy: int) -> int:
	var m := 0
	if cy > 0 and _joins(ch_str(cx, cy - 1)):
		m |= 1
	if cx >= width - 1 or _joins(ch_str(cx + 1, cy)):
		m |= 2
	if cy >= height - 1 or _joins(ch_str(cx, cy + 1)) or ch_str(cx, cy + 1) == "-":
		m |= 4  # (a half block below joins on: the crawl space reads as one mound)
	if cx <= 0 or _joins(ch_str(cx - 1, cy)):
		m |= 8
	return m


const JOIN := "#%/\\IN<>"


static func _joins(c: String) -> bool:
	return JOIN.contains(c)


func _decor_for(cx: int, cy: int, c: String) -> String:
	if c != ".":
		return ""
	var h := hash(Vector2i(cx, cy)) % 100
	var below := ch_str(cx, cy + 1)
	if (below == "#" or below == "%") and h < 30 and cy + 1 < height:
		return "decor_%d" % (h % 6)
	var above := ch_str(cx, cy - 1)
	if (above == "#" or above == "%") and cy > 0 and h < 22:
		return "decor_%d" % (6 + h % 2)
	return ""


func _set_block(at: Vector2i, c: String) -> void:
	var want := c != "." and BLOCKS.contains(c)
	var have: Block = blocks.get(at)
	if have != null and (not want or have.kind != c):
		if have.secret:
			_hidden -= 1
		blocks.erase(at)
		have.queue_free()
		have = null
	if want and have == null:
		var blk := Block.new(at, c, theme, editor_mode)
		blk.bumped.connect(func(by: Player) -> void: block_hit.emit(blk, by))
		blocks[at] = blk
		add_child(blk)
		if blk.secret:
			_hidden += 1


## A ground pound landing on blocks: bricks under the feet shatter (the pound
## carries on down), other blocks get bumped from above. True if one broke.
func pound_blocks(p: Player) -> bool:
	var cy := floori((p.position.y + Tuning.FEET_Y + 4.0) / TILE)
	var broke := false
	var seen := {}
	for x in [p.position.x - Tuning.BODY_W * 0.5 + 2.0, p.position.x + Tuning.BODY_W * 0.5 - 2.0]:
		var c := Vector2i(floori(x / TILE), cy)
		if seen.has(c):
			continue
		seen[c] = true
		broke = _smash(blocks.get(c), p, Vector2.DOWN) or broke
	return broke


## A yak ramming at full tilt: bricks in front of it shatter, other blocks get bumped.
func ram_blocks(p: Player, dir: float) -> bool:
	var x := p.position.x + dir * (Tuning.BODY_W * 0.5 + 6.0)
	var feet := p.position.y + Tuning.FEET_Y
	var broke := false
	var seen := {}
	for y in [p.top_y() + 6.0, (p.top_y() + feet) * 0.5, feet - 6.0]:
		var c := cell_of(Vector2(x, y))
		if seen.has(c):
			continue
		seen[c] = true
		broke = _smash(blocks.get(c), p, Vector2(dir, 0.0)) or broke
	return broke


## Shatter a brick or crumble block (true) or bump any other block.
func _smash(blk: Block, p: Player, out := Vector2.UP) -> bool:
	if blk == null or blk.secret:
		return false
	if blk.kind == "B" or blk.kind == "X":
		_break_block(blk)
		return true
	blk.bump(p, out)
	return false


## A spinning shell slamming into a block's side (moving `dir`): a brick
## shatters, any other block is bumped and its item pops out the far side.
func side_bump(at: Vector2, dir: float) -> bool:
	return _smash(blocks.get(cell_of(at)), null, Vector2(dir, 0.0))


## A thrown hammer: a brick or crumble block where it is shatters (true).
func smash_at(at: Vector2) -> bool:
	var blk: Block = blocks.get(cell_of(at))
	if blk == null or blk.secret or not (blk.kind == "B" or blk.kind == "X"):
		return false
	_break_block(blk)
	return true


## A bomb going off: bricks and crumble blocks within `r` of `at` shatter.
func blast_blocks(at: Vector2, r: float) -> int:
	var gone: Array[Block] = []
	for c: Vector2i in blocks:
		var blk: Block = blocks[c]
		if (blk.kind == "B" or blk.kind == "X") and not blk.secret and blk.position.distance_to(at) < r + TILE * 0.5:
			gone.append(blk)
	for blk in gone:
		_break_block(blk)
	return gone.size()


func _break_block(blk: Block) -> void:
	blk.collision_layer = 0
	set_ch(blk.cell.x, blk.cell.y, ".")
	block_broken.emit(blk.position)


## A player moving up this tick: did their head rise into a hidden block from
## below? Then it appears (solid from now on), they bonk it and it pays out.
func find_hidden(p: Player) -> void:
	if _hidden == 0:
		return
	var top := p.top_y()
	var prev_top := top - (p.position.y - p.prev_pos.y)
	var cy := floori(top / TILE)
	var edge := (cy + 1) * TILE
	if prev_top < edge or top >= edge:
		return  # the head didn't cross a cell's bottom edge going up
	for x in [p.position.x - 10.0, p.position.x + 10.0]:
		var blk: Block = blocks.get(Vector2i(floori(x / TILE), cy))
		if blk != null and blk.secret:
			_hidden -= 1
			blk.reveal()
			rows[cy][blk.cell.x] = "?".unicode_at(0)
			rev += 1
			p.position.y += edge - top
			p.velocity.y = maxf(p.velocity.y, 0.0)
			Sfx.play(&"secret", blk.global_position)
			blk.bump(p)
			return


func _set_marker(at: Vector2i, c: String) -> void:
	if not editor_mode:
		return
	var have: Sprite2D = _markers.get(at)
	if c == "o" and have == null:
		var s := Sprite2D.new()
		s.texture = Art.icon("coin")
		s.position = Vector2(at) * TILE + Vector2(TILE, TILE) * 0.5
		_markers[at] = s
		add_child(s)
	elif c != "o" and have != null:
		_markers.erase(at)
		have.queue_free()


# ============================================================================

## A block you hit from below. kind "B": a brick, bounces (and knocks over
## enemies standing on it). "?": pops a power-up once. "H": a "?" that is
## invisible and not solid until found (Level.find_hidden). "C": looks like a
## brick, pays a coin per hit until it runs dry. "X": a crumble block that
## gives way CRUMBLE_TIME after someone stands on it (Level.tick_crumble).
class Block extends StaticBody2D:
	signal bumped(by: Player)
	const COINS := 8
	var cell: Vector2i
	var kind := "B"
	var question := false
	var used := false
	var secret := false            # still invisible ("H" not found yet)
	var found := false             # was a hidden block (holds an extra life)
	var coins_left := 0
	var paid := false            # this bump paid out a coin (coin bricks)
	var out := Vector2.UP        # which way this bump's item leaves (hit from below: up; a pound: down; a side: across)
	var crack_t := -1.0          # crumble blocks: time since it started to give way (-1: solid)
	var _bounce := 0.0
	var _frame := -1
	var _sprite: Sprite2D
	var _shape: CollisionShape2D
	var _theme := ""

	func _init(c: Vector2i, p_kind: String, p_theme: String, editor := false) -> void:
		cell = c
		kind = p_kind
		question = kind == "?" or kind == "H"
		secret = kind == "H" and not editor
		coins_left = COINS if kind == "C" else 0
		_theme = p_theme
		position = Vector2(c) * TILE + Vector2(TILE, TILE) * 0.5
		collision_layer = 0 if secret else 1
		_shape = CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(TILE, TILE)
		_shape.shape = shape
		_shape.disabled = secret
		add_child(_shape)
		_sprite = Sprite2D.new()
		if question:  # (a ? box, opened or not: its rim round the rainbow with the islands' boxes)
			_sprite.material = Rainbow.mix_2d_material()
		add_child(_sprite)
		visible = not secret
		if editor and kind == "H":
			_sprite.modulate = Color(1, 1, 1, 0.4)  # the editor shows hidden blocks faintly
		if editor and kind == "C":
			var badge := Sprite2D.new()
			badge.texture = Art.icon("coin")
			badge.scale = Vector2(0.6, 0.6)
			badge.position = Vector2(16, 16)
			add_child(badge)
		_update_texture(0)

	func reveal() -> void:
		secret = false
		found = true
		kind = "?"
		visible = true
		collision_layer = 1
		_shape.set_deferred(&"disabled", false)

	func crack() -> void:
		crack_t = 0.0
		Sfx.play(&"crumble", global_position)
		set_process(true)

	func bump(by: Player, p_out := Vector2.UP) -> void:
		out = p_out
		if kind == "X" and crack_t < 0.0:
			crack()
		if question and not used:
			used = true
		paid = kind == "C" and coins_left > 0
		if paid:
			coins_left -= 1
			used = coins_left == 0
		bumped.emit(by)
		_frame = -1
		set_process(true)
		if _bounce > 0.0:
			return
		_bounce = 0.15
		Sfx.play(&"bump", global_position)

	func _update_texture(frame: int) -> void:
		var n := "brick"
		if kind == "X":
			n = "crumble_1" if crack_t >= 0.0 else "crumble_0"
		elif question or kind == "C":
			n = "used" if used else ("brick" if kind == "C" else "question_%d" % frame)
		_sprite.texture = Art.tile_texture(_theme, n)

	## Presentation only. Idle blocks stop processing; only an unused "?" blinks
	## and a crumbling block shakes.
	func _process(delta: float) -> void:
		var frame := int(Time.get_ticks_msec() / 500) % 2
		if frame != _frame:
			_frame = frame
			_update_texture(frame)
		if _bounce > 0.0:
			_bounce = maxf(_bounce - delta, 0.0)
		_sprite.position.y = -DetMath.sin(_bounce / 0.15 * PI) * 10.0
		if crack_t >= 0.0:
			_update_texture(frame)
			_sprite.position.x = DetMath.sin(Time.get_ticks_msec() * 0.09) * 2.5
			return
		if _bounce <= 0.0 and not (question and not used):
			set_process(false)
