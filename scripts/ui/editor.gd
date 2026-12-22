extends Node2D

## In-game level editor, for mouse + keyboard or a gamepad. F1 shows every control.
##
## You pick WHAT to place (a tile, an entity, Select or Start) from the palette,
## and HOW tiles go down with a mode: Brush (sizes 1-5), Line, Rect, Box (hollow),
## Fill, Replace, Pick (eyedropper) or Area (select a region to copy / cut /
## paste / mirror / clear / save as a stamp). Stamps are ready-made pieces.
## With nothing selected, the right panel holds the level's properties and the
## problems the checker found (click one to jump to it). Unsaved work is
## autosaved every AUTOSAVE_EVERY seconds and offered back on the next visit.
## The look (icons, high contrast, screen-reader names) comes from EditorStyle.

const TILE := 64
## The side panels' widths (unscaled px): as wide as they were dragged, the same in both editors (EditorPanels).
var PANEL_W := EditorPanels.LEFT_DEFAULT
var INSPECTOR_W := EditorPanels.RIGHT_DEFAULT
var _pal_cols := 2   # the palette's columns: as many as fit its width
const TOPBAR_H := 56
const QUICK_TILES := ["#", "%", "=", "/", "\\", "^", "~", "p", "B", "?"]
const MODES := ["brush", "line", "rect", "box", "fill", "replace", "pick", "area"]
const MODE_NAMES := {"brush": "Brush", "line": "Line", "rect": "Rect", "box": "Box", "fill": "Fill", "replace": "Replace",
	"pick": "Pick", "area": "Area"}
const MODE_KEYS := {KEY_B: "brush", KEY_L: "line", KEY_R: "rect", KEY_O: "box", KEY_F: "fill", KEY_T: "replace",
	KEY_I: "pick", KEY_M: "area"}
const MODE_ICONS := {"brush": "brush", "line": "line", "rect": "rect", "box": "outline", "fill": "fill",
	"replace": "replace", "pick": "pick", "area": "area"}
const MODE_HELP := {
	"brush": "Paint with a square brush ([ and ] size it)",
	"line": "Drag a straight line",
	"rect": "Drag a filled rectangle",
	"box": "Drag a hollow box: walls, rooms, frames",
	"fill": "Flood-fill everything connected that matches",
	"replace": "Click a tile: every tile like it becomes the current one (inside the Area, if one is selected)",
	"pick": "Take the tile or thing you click (Alt + click works in any mode)",
	"area": "Drag a region to copy, cut, mirror, clear, fill or save as a stamp",
}
const TOGGLE_NAMES := {"grid": "Grid", "links": "Link lines", "things": "Things", "jump": "Jump reach guide"}
## Extra words the palette search knows each group by.
const GROUP_WORDS := {"Enemies": "enemies enemy monster", "Hazards": "hazards hazard danger trap",
	"Platforms": "platforms platform", "Items": "items item pickup", "Secrets": "secrets secret",
	"Hubs": "hubs hub door entrance level house shop minigame pipe island", "NPCs": "npcs npc character people", "Puzzles": "puzzles puzzle switch", "Bosses": "bosses boss",
	"Decor": "decor decoration scenery"}
const STAMPS_FILE := "user://editor_stamps.json"
## Ready-made pieces, the same shape as the clipboard: click one, then click where it goes.
const BUILTIN_STAMPS := [
	{"name": "Pipe + plant", "w": 2, "h": 3, "rows": ["pp", "pp", "pp"], "ents": [{"type": "plant", "x": 0, "y": 0, "fire": false}]},
	{"name": "Block row", "w": 5, "h": 1, "rows": ["B?B?B"], "ents": []},
	{"name": "Staircase", "w": 5, "h": 5, "rows": ["....#", "...##", "..###", ".####", "#####"], "ents": []},
	{"name": "Crawl mound", "w": 8, "h": 3, "rows": ["..####..", ".######.", "--------"], "ents": []},
	{"name": "Coin arc", "w": 6, "h": 3, "rows": ["..oo..", ".o..o.", "o....o"], "ents": []},
	{"name": "Ladder to a ledge", "w": 5, "h": 5, "rows": ["|####", "|....", "|....", "|....", "|...."], "ents": []},
	{"name": "Plate + gate", "w": 5, "h": 3, "rows": [".....", ".....", "....."],
		"ents": [{"type": "plate", "x": 0, "y": 2, "need": 2, "channel": 1, "latch": true},
			{"type": "gate", "x": 4, "y": 2, "channel": 1, "h": 3, "invert": false}]},
	{"name": "Timer gate", "w": 6, "h": 3, "rows": ["......", "......", "......"],
		"ents": [{"type": "pswitch", "x": 0, "y": 2, "channel": 2, "time": 8},
			{"type": "gate", "x": 5, "y": 2, "channel": 2, "h": 3, "invert": false}]},
	{"name": "Warp pair", "w": 8, "h": 2, "rows": ["pp....pp", "pp....pp"],
		"ents": [{"type": "warp", "x": 0, "y": 0, "id": "a", "to": "b"}, {"type": "warp", "x": 6, "y": 0, "id": "b", "to": "a"}]},
	{"name": "Fan lift", "w": 2, "h": 1, "rows": [".."], "ents": [{"type": "fan", "x": 0, "y": 0, "w": 2, "h": 6, "channel": 0}]},
]
const MINIGAME_MODES := ["", "coin_rush", "king", "survival", "paint", "crumble"]
const WORLD_EDITOR_GD := "res://scripts/ui/world_editor.gd"  # (loaded when needed: it preloads this script)
const AUTOSAVE := "user://editor_autosave.json"
const AUTOSAVE_EVERY := 45.0
const MAX_FILL := 20000
const CLIP_TAG := "platformer_clipboard"
const PREVIEW_SKIN := {
	"walker": {"meadow": "walker_slime", "cave": "walker_beetle", "snow": "walker_penguin", "castle": "walker_goblin",
		"haunt": "walker_pumpkin", "manor": "walker_pumpkin", "west": "walker_cactus", "pirate": "walker_crab",
		"desert": "walker_scarab", "alien": "walker_martian"},
	"spiky": {"meadow": "spiky_hedgehog", "cave": "spiky_hedgehog", "snow": "spiky_icespike", "castle": "spiky_icespike",
		"haunt": "spiky_hedgehog", "manor": "spiky_hedgehog"},
	"flyer": {"meadow": "flyer_bird", "cave": "flyer_bat", "snow": "flyer_bird", "castle": "flyer_bat",
		"west": "flyer_vulture", "desert": "flyer_vulture", "pirate": "flyer_gull", "alien": "flyer_saucer"},
	"hopper": {"meadow": "hopper_frog", "cave": "hopper_frog", "snow": "hopper_bunny", "castle": "hopper_bunny"},
	"thrower": {"meadow": "thrower_goblin", "cave": "thrower_goblin", "snow": "thrower_snowman", "castle": "thrower_goblin"},
}
const HELP := """LEVEL EDITOR - every control

MOUSE
  Left click / drag ....... paint, place, select, move
  Right click / drag ...... erase a tile / delete an entity
  Shift + drag ............ rectangle (any mode)
  Alt + click ............. pick what's under the cursor
  Middle drag ............. pan          Wheel ... zoom

MODES (how tiles go down)
  B Brush  L Line  R Rect  O Box (hollow)  F Fill
  T Replace (every tile like the one you click)
  I Pick   M Area
  [ and ] ................. brush size 1-5
  Area: drag a box, then Ctrl+C copy, Ctrl+X cut,
        Del clear, Ctrl+V paste (H mirrors the paste),
        or save it as a stamp (right panel)
  E ....................... eraser
  Stamps (bottom of the palette): click one, then
        click where it goes

KEYBOARD
  1-9, 0 .................. quick tiles   # % = / \\ ^ ~ p B ?
  WASD / arrows ........... pan          G ... grid
  K ....................... show / hide link lines
  V ....................... show / hide things
  J ....................... jump reach guide at the cursor
  Ctrl+Z / Ctrl+Y ......... undo / redo (hold to repeat)
  Ctrl+C / X / V .......... copy / cut / paste the selected thing or Area
  Ctrl+D duplicate          Ctrl+A select the whole level
  Arrows .................. move the selected thing a cell
  Home fit the level        + / - zoom
  Ctrl+S save   Ctrl+Shift+S save as   Ctrl+N new
  Ctrl+F search palette (Enter picks, Esc clears)
  F5 playtest
  Esc ..................... cancel / deselect
  F1 ...................... this help

GAMEPAD
  Left stick / D-pad ...... move the cursor
  A paint / place     B erase     X pick     Y next mode
  LB / RB ................. previous / next palette item
  LT / RT ................. zoom out / in   Right stick ... pan
  Stick clicks ............ undo (left) / redo (right)
  Start ................... playtest       Back ... this help

Channels: a plate, lever, helper or arena powers a channel number;
gates, movers, cages and bosses with that number react. Lines on the
level show who powers what. Warps link by name: set "to" to another
warp's id. Every level needs a Start and a goal."""

var level: Level
var path := ""
var cam: Camera2D
var overlay: Overlay
var previews: Node2D
var tool := "#"               # a tile char, "e:<type>", "select" or "spawn"
var mode := "brush"           # how tiles go down (MODES)
var brush := 1
var selected := -1            # index into level.entity_defs
var hover := Vector2i(-99, -99)
var show_grid := true
var show_links := true
var dirty := false
var area := Rect2i()          # the Area selection (size 0 = none)
var clipboard: Dictionary = {} # {w, h, rows: [strings], ents: [defs relative to the corner]} - see _set_clipboard
var pasting := false
var ui_scale := 1.0
var contrast := false         # high-contrast UI (easier to read; a setting)
var show_things := true       # V: things' pictures and outlines (off: the terrain alone)
var show_jump := false        # J: how far a running jump reaches from the cursor

static var _shared_clip: Dictionary = {}  # the clipboard outlives the scene (playtests)

var _undo: Array = []
var _redo: Array = []
## The Creator this editor is part of (null when editor.tscn runs on its own), and the hand-off it left
## behind when it switched to the Island Editor (Session.editor_stash): still that same one when it's shown
## again means nothing happened to the level over there, so it carries on just as it was.
var creator: Node = null
var _left_with = null
var _left := false
var _right := false
var _panning := false
var _rect_start := Vector2i(-1, -1)
var _line_start := Vector2i(-1, -1)
var _area_start := Vector2i(-1, -1)
var _dragging := -1
var _backdrop: Array[Node] = []
var _recent: Array[String] = []
var _problems: Array[Dictionary] = []
var _mm_dirty := true
var _mm_t := 0.0
var _autosave_t := 0.0

var _ui: CanvasLayer
var _ui_root: Control
var _level_list: OptionButton
var _file_edit: LineEdit
var _status: Label
var _tool_label: Label
var _inspector: VBoxContainer
var _search: LineEdit
var _recent_row: HFlowContainer
var _palette_buttons: Dictionary = {}  # tool -> Button
var _palette_text: Dictionary = {}     # tool -> lowercase search text
var _mode_buttons: Dictionary = {}     # mode -> Button
var _minimap: EditorMinimap
var _help: PanelContainer
var _restore_btn: Button
var _save_btn: Button
var _history_btns: Array[Button] = []  # [undo, redo] pairs: top bar and palette
var _shown_dirty := false
var _confirm: ConfirmationDialog
var _delete_confirm: ConfirmationDialog
var _pending_open := ""
var _sections: Array = []             # [header Button, body Control, palette keys] per palette section
var _no_match: Label
var _stamp_box: VBoxContainer
var _stamp_name: LineEdit
var _toggles: Dictionary = {}         # "grid" / "links" / "things" / "jump" -> its top-bar switch
var _size_buttons: Dictionary = {}    # brush size -> Button
var _search_text := ""                # kept across A- / A+ / contrast rebuilds
var _rect_hollow := false             # this Rect drag is a Box (outline only)
var _text_snap := false               # a text field's first change made its undo step

static var _collapsed: Dictionary = {} # palette sections folded away (section title -> true)

# gamepad
var _pad_prev: Dictionary = {}         # JoyButton -> bool
var _pad_repeat := 0.0
var _pad_dir := Vector2i.ZERO
var _pad_cursor := false


func _ready() -> void:
	if creator == null:
		get_viewport().world_2d = World2D.new()
	cam = Camera2D.new()
	cam.position_smoothing_enabled = false
	add_child(cam)
	# Only once in the tree: setting the interpolation mode looks the tree up.
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	cam.make_current()
	ui_scale = clampf(float(Session.settings.get("editor_scale", 1.0)), 0.8, 1.6)
	contrast = bool(Session.settings.get("editor_contrast", false))
	clipboard = _shared_clip
	_build_ui()
	Music.play("map", 1.0)
	Music.ambience("")
	if not _pick_up():
		var files := _level_files()
		if files.is_empty():
			_open_dict(Level.blank(120, 16), "")
		else:
			_open_path(files[0])
		_restore_btn.visible = FileAccess.file_exists(AUTOSAVE)
	_set_tool("#")
	_set_mode("brush")


## Whatever was handed to this editor: a level back from a playtest, back from one of its 3D sections in
## the Island Editor, or "Edit this level" from an island. False when there's nothing.
func _pick_up() -> bool:
	if not Session.editor_level.is_empty():
		_open_dict(Session.editor_level, Session.editor_path)
		Session.editor_level = {}
		dirty = true
	elif not Session.editor_stash.is_empty():  # back from one of its 3D sections in the Island Editor
		var st: Dictionary = Session.editor_stash
		Session.editor_stash = {}
		_open_dict(st.get("level", Level.blank(120, 16)), str(st.get("path", "")))
		dirty = bool(st.get("dirty", false))
		_undo.assign(st.get("undo", []))  # (its undo history came along to 3D and back)
		_redo.assign(st.get("redo", []))
	elif Session.editor_open != "":
		_open_path(Session.editor_open)  # "Edit this level" from the World Editor
		Session.editor_open = ""
		_restore_btn.visible = FileAccess.file_exists(AUTOSAVE)
	else:
		return false
	return true


## Creator: this editor's tab again. The level it was left with, as it was (view, selection, undo), unless
## something was handed over meanwhile: "Edit this level" asks first when this one has unsaved changes.
func on_shown() -> void:
	var untouched: bool = _left_with != null and is_same(Session.editor_stash, _left_with)
	_left_with = null
	if untouched:
		Session.editor_stash = {}
	if Session.editor_open != "" and Session.editor_level.is_empty() and (untouched or Session.editor_stash.is_empty()):
		var to := Session.editor_open
		Session.editor_open = ""
		if to != path:
			_ask_discard(to)
		return
	_pick_up()


## Creator: shown or put away (put away it draws nothing, takes no input and runs nothing).
func set_active(on: bool) -> void:
	visible = on
	_ui.visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_left = false
	_right = false
	_panning = false
	if on:
		cam.make_current()
		Music.play("map", 1.0)
		Music.ambience("")


# ============================================================================
# Files
# ============================================================================

static func _level_files() -> Array[String]:
	var out: Array[String] = []
	for dir in ["res://levels/", "user://levels/", "res://levels/minigames/", "user://levels/minigames/"]:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".json"):
				out.append(dir + f)
	out.sort()
	return out


## Where "Save as" writes: the project folder when running from source,
## the user data folder in an exported build (res:// is read-only there).
static func _save_dir() -> String:
	return "user://levels/" if OS.has_feature("template") else "res://levels/"


static func music_tracks() -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(Music.DIR)
	if d == null:
		return out
	for f in d.get_files():
		var n := f.trim_suffix(".import")
		if n.ends_with(".ogg") and not n.begins_with("amb_") and not out.has(n.get_basename()):
			out.append(n.get_basename())
	out.sort()
	return out


func _open_path(p: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not d is Dictionary:
		_say("Could not read %s" % p)
		return
	_open_dict(d, p)


func _open_dict(d: Dictionary, p: String) -> void:
	if level != null:
		level.queue_free()
	level = Level.from_dict(d, true)
	add_child(level)
	move_child(level, 0)
	if previews == null:
		previews = Node2D.new()
		add_child(previews)
		overlay = Overlay.new()
		overlay.editor = self
		add_child(overlay)
	path = p
	selected = -1
	area = Rect2i()
	pasting = false
	_undo.clear()
	_redo.clear()
	dirty = false
	_apply_backdrop()
	_refresh_previews()
	_refresh_fields()
	_show_inspector()
	_mm_dirty = true
	if _level_list != null:
		_refresh_file_list()
	_update_history()
	cam.position = level.spawn + Vector2(500, -200)
	cam.zoom = Vector2(0.6, 0.6)
	_say("Opened %s" % (p if p != "" else "a new level"))
	if level.three_only():
		_say("%s is a 3D level: the 3D tab builds it. Painting here gives it a 2D part too." % level.title)


func _save(p: String) -> void:
	if p == "":
		_say("Pick a file name first (Save as)")
		return
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		_say("Could not write %s" % p)
		return
	f.store_string(format_level(level.to_dict()))
	f.close()
	path = p
	dirty = false
	if FileAccess.file_exists(AUTOSAVE):
		DirAccess.remove_absolute(AUTOSAVE)
	_restore_btn.visible = false
	_refresh_file_list()
	var errors := _problems.filter(func(pr: Dictionary) -> bool: return pr.error).size()
	_say("Saved %s" % p + ("   (%d problem%s - see the Level panel)" % [errors, "" if errors == 1 else "s"] if errors > 0 else ""))


func _autosave() -> void:
	_autosave_t = 0.0
	var f := FileAccess.open(AUTOSAVE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"path": path, "level": level.to_dict()}))
	f.close()


func _restore_autosave() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(AUTOSAVE))
	if not d is Dictionary or not d.get("level") is Dictionary:
		_say("The autosave couldn't be read")
		return
	_open_dict(d.level, str(d.get("path", "")))
	dirty = true
	_restore_btn.visible = false
	_say("Restored the autosave - save it to keep it")


## JSON with one tile row per line, so levels stay readable and diff nicely.
static func format_level(d: Dictionary) -> String:
	var out := "{\n"
	out += '  "format": 2, "name": %s, "theme": %s%s,\n' % [JSON.stringify(d.name), JSON.stringify(d.theme),
		(', "spawn": %s' % JSON.stringify(d.spawn)) if d.has("spawn") else ""]
	if d.has("music"):
		out += '  "music": %s,\n' % JSON.stringify(d.music)
	if d.has("minigame"):
		out += '  "minigame": %s,\n' % JSON.stringify(d.minigame, "", false)
	if d.has("blocks"):  # (what filled ? blocks hold)
		out += '  "blocks": %s,\n' % JSON.stringify(d.blocks, "", false)
	if d.has("start_section"):
		out += '  "start_section": %s,\n' % JSON.stringify(d.start_section)
	if d.has("sections") and not (d.sections as Dictionary).is_empty():  # its 3D sections, each laid out as a map
		var parts := PackedStringArray()
		for id: String in d.sections:
			var text := MapData.format(d.sections[id]).strip_edges()
			parts.append("    %s: %s" % [JSON.stringify(id), text.replace("\n", "\n    ")])
		out += '  "sections": {\n' + ",\n".join(parts) + "\n  },\n"
	if not d.has("tiles"):  # (a 3D-only level: no side-on part)
		return out.trim_suffix(",\n") + "\n}\n"
	out += '  "tiles": [\n'
	var rows: Array = d.tiles
	for i in rows.size():
		out += "    " + JSON.stringify(rows[i]) + ("," if i < rows.size() - 1 else "") + "\n"
	out += "  ],\n  \"entities\": [\n"
	var ents: Array = d.entities
	for i in ents.size():
		out += "    " + JSON.stringify(ents[i], "", false) + ("," if i < ents.size() - 1 else "") + "\n"
	out += "  ]\n}\n"
	return out


# ============================================================================
# Editing
# ============================================================================

func _snapshot() -> void:
	_undo.append(level.to_dict())
	if _undo.size() > 200:
		_undo.pop_front()
	_redo.clear()
	dirty = true
	_mm_dirty = true
	_update_history()


func _restore(d: Dictionary) -> void:
	var keep_cam := cam.position
	var keep_zoom := cam.zoom
	level.load_dict(d)
	selected = -1
	_apply_backdrop()
	_refresh_previews()
	_refresh_fields()
	_show_inspector()
	_mm_dirty = true
	cam.position = keep_cam
	cam.zoom = keep_zoom


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(level.to_dict())
	_restore(_undo.pop_back())
	dirty = true
	_update_history()
	_say("Undo  (%d more)" % _undo.size())


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(level.to_dict())
	_restore(_redo.pop_back())
	dirty = true
	_update_history()
	_say("Redo  (%d more)" % _redo.size())


func _paint(c: Vector2i, ch: String) -> void:
	if level.ch_str(c.x, c.y) != ch:
		level.set_ch(c.x, c.y, ch)
		_mm_dirty = true


## The square of cells a brush of the current size covers around `c`.
func brush_cells(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var lo := -(brush - 1) / 2
	for y in range(lo, lo + brush):
		for x in range(lo, lo + brush):
			out.append(c + Vector2i(x, y))
	return out


func _brush_paint(c: Vector2i, ch: String) -> void:
	if brush == 1:
		_paint(c, ch)
	else:
		level.set_cells(brush_cells(c), ch)
		_mm_dirty = true


func _fill(a: Vector2i, b: Vector2i, ch: String) -> void:
	var cells: Array[Vector2i] = []
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			cells.append(Vector2i(x, y))
	level.set_cells(cells, ch)
	_mm_dirty = true


## Box mode: just the outline of the rectangle (walls, rooms, frames).
static func box_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var hi := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	var out: Array[Vector2i] = []
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			if x == lo.x or x == hi.x or y == lo.y or y == hi.y:
				out.append(Vector2i(x, y))
	return out


## Replace mode: every cell holding what's under `c` becomes `ch` (only inside
## the Area when one is selected). Returns how many changed.
func _replace_all(c: Vector2i, ch: String) -> int:
	if c.x < 0 or c.y < 0 or c.x >= level.width or c.y >= level.height:
		return 0
	var from := level.ch_str(c.x, c.y)
	if from == ch:
		return 0
	var r := area if area.size != Vector2i.ZERO else Rect2i(0, 0, level.width, level.height)
	var cells: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if level.ch_str(x, y) == from:
				cells.append(Vector2i(x, y))
	level.set_cells(cells, ch)
	_mm_dirty = true
	return cells.size()


static func line_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := Vector2i(absi(b.x - a.x), -absi(b.y - a.y))
	var s := Vector2i(1 if a.x < b.x else -1, 1 if a.y < b.y else -1)
	var err := d.x + d.y
	var p := a
	while true:
		out.append(p)
		if p == b or out.size() > 4000:
			break
		var e2 := 2 * err
		if e2 >= d.y:
			err += d.y
			p.x += s.x
		if e2 <= d.x:
			err += d.x
			p.y += s.y
	return out


func _paint_line(a: Vector2i, b: Vector2i, ch: String) -> void:
	var cells: Array[Vector2i] = []
	for c in line_cells(a, b):
		cells.append_array(brush_cells(c))
	level.set_cells(cells, ch)
	_mm_dirty = true


## Flood fill: every cell connected to `start` holding the same thing.
func _flood(start: Vector2i, ch: String) -> int:
	if start.x < 0 or start.y < 0 or start.x >= level.width or start.y >= level.height:
		return 0
	var from := level.ch(start.x, start.y)
	if char(from) == ch:
		return 0
	var cells: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < cells.size() and cells.size() < MAX_FILL:
		var c: Vector2i = cells[i]
		i += 1
		for n in [c + Vector2i.LEFT, c + Vector2i.RIGHT, c + Vector2i.UP, c + Vector2i.DOWN]:
			if n.x >= 0 and n.y >= 0 and n.x < level.width and n.y < level.height and not seen.has(n) and level.ch(n.x, n.y) == from:
				seen[n] = true
				cells.append(n)
	level.set_cells(cells, ch)
	_mm_dirty = true
	return cells.size()


## Eyedropper: take the entity or tile under `c` as the current tool.
func _pick(c: Vector2i) -> void:
	var hit := entity_at(c)
	if hit >= 0:
		_set_tool("e:" + str(level.entity_defs[hit].get("type", "")))
	else:
		var ch := level.ch_str(c.x, c.y)
		if ch in ["?", "H"]:
			level.paint_item = str(level.block_items.get(c, ""))
		_set_tool(ch if (_palette_buttons.has(ch) or ch == ".") else "#")
	if mode == "pick":
		_set_mode("brush")


## Cells an entity covers (for picking and outlines).
func footprint(d: Dictionary) -> Rect2i:
	var x := int(d.get("x", 0))
	var y := int(d.get("y", 0))
	match str(d.get("type", "")):
		"mover", "falling":
			return Rect2i(x, y, maxi(1, int(d.get("w", 3))), 1)
		"gate":
			var h := maxi(1, int(d.get("h", 3)))
			return Rect2i(x, y - h + 1, 1, h)
		"crusher":
			return Rect2i(x, y - 1, 2, 2)
		"fan":
			return Rect2i(x, y, clampi(int(d.get("w", 2)), 1, 12), 1)
		"plant", "warp":
			return Rect2i(x, y, 2, 1)
	return Rect2i(x, y, 1, 1)


func entity_at(c: Vector2i) -> int:
	for i in range(level.entity_defs.size() - 1, -1, -1):
		if footprint(level.entity_defs[i]).has_point(c):
			return i
	return -1


func _add_entity(type: String, c: Vector2i) -> void:
	var d := Catalog.defaults(type)
	if type == "warp":
		d["id"] = _free_warp_id()
	# Keep "type, x, y" first in the saved JSON for readability.
	var ordered := {"type": type, "x": c.x, "y": c.y}
	for k in d:
		if not ordered.has(k):
			ordered[k] = d[k]
	level.entity_defs.append(ordered)
	selected = level.entity_defs.size() - 1
	_mm_dirty = true


func _free_warp_id() -> String:
	var used := {}
	for d: Dictionary in level.entity_defs:
		if d.get("type") == "warp":
			used[str(d.get("id", ""))] = true
	for i in 26:
		var id := char(97 + i)
		if not used.has(id):
			return id
	return "w%d" % level.entity_defs.size()


func _delete_selected() -> void:
	if selected < 0:
		return
	_snapshot()
	level.entity_defs.remove_at(selected)
	selected = -1
	_refresh_previews()
	_show_inspector()


# --- Area: copy / cut / paste / mirror / clear -----------------------------

func _ents_in(r: Rect2i) -> Array[int]:
	var out: Array[int] = []
	for i in level.entity_defs.size():
		var d: Dictionary = level.entity_defs[i]
		if r.has_point(Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))):
			out.append(i)
	return out


## The clipboard is plain JSON-able data: {"w", "h", "rows": [strings], "ents":
## [defs relative to the top-left]}. It survives playtests (_shared_clip) and is
## also put on the system clipboard, so a copy can be pasted into another game
## window or sent to a friend as text.
func _set_clipboard(c: Dictionary) -> void:
	clipboard = c
	_shared_clip = c
	DisplayServer.clipboard_set(JSON.stringify({CLIP_TAG: 1, "clip": c}))


## A copy made elsewhere (another window, a friend) sitting on the system clipboard.
static func _system_clip() -> Dictionary:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		return {}
	var d = JSON.parse_string(DisplayServer.clipboard_get())
	if d is Dictionary and d.has(CLIP_TAG) and d.get("clip") is Dictionary:
		var c: Dictionary = _whole(d.clip)
		if c.get("rows") is Array and c.get("ents") is Array:
			return c
	return {}


## JSON reads every number as a float; turn whole ones back into ints (60.0 -> 60).
static func _whole(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 1e9:
		return int(v)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _whole(v[k])
		return out
	if v is Array:
		return (v as Array).map(_whole)
	return v


func _copy() -> bool:
	if area.size != Vector2i.ZERO and selected < 0:
		return _copy_area()
	if selected >= 0:
		var d: Dictionary = level.entity_defs[selected].duplicate(true)
		var fp := footprint(d)
		d.x = int(d.x) - fp.position.x
		d.y = int(d.y) - fp.position.y
		_set_clipboard({"w": fp.size.x, "h": fp.size.y, "rows": _empty_rows(fp.size), "ents": [d]})
		_say("Copied the %s - Ctrl+V to paste" % d.type)
		return true
	_say("Select something first: click a thing, or press M and drag an area")
	return false


static func _empty_rows(size: Vector2i) -> Array:
	var rows: Array = []
	for y in size.y:
		rows.append(".".repeat(size.x))
	return rows


func _copy_area() -> bool:
	if area.size == Vector2i.ZERO:
		_say("Select an area first (M, then drag)")
		return false
	var rows: Array = []
	for y in area.size.y:
		var row := ""
		for x in area.size.x:
			row += level.ch_str(area.position.x + x, area.position.y + y)
		rows.append(row)
	var ents: Array = []
	for i in _ents_in(area):
		var d: Dictionary = level.entity_defs[i].duplicate(true)
		d.x = int(d.x) - area.position.x
		d.y = int(d.y) - area.position.y
		ents.append(d)
	_set_clipboard({"w": area.size.x, "h": area.size.y, "rows": rows, "ents": ents})
	_say("Copied %d x %d tiles and %d things - Ctrl+V to paste" % [area.size.x, area.size.y, ents.size()])
	return true


func _clear_area() -> void:
	if area.size == Vector2i.ZERO:
		return
	_snapshot()
	_fill(area.position, area.end - Vector2i.ONE, ".")
	var gone := _ents_in(area)
	gone.reverse()
	for i in gone:
		level.entity_defs.remove_at(i)
	selected = -1
	_refresh_previews()
	_show_inspector()


func _fill_area(ch: String) -> void:
	if area.size == Vector2i.ZERO or ch.length() != 1:
		return
	_snapshot()
	_fill(area.position, area.end - Vector2i.ONE, ch)
	_show_inspector()


func _cut() -> void:
	if selected >= 0:
		if _copy():
			_delete_selected()
			_say("Cut - Ctrl+V to paste")
	elif _copy_area():
		_clear_area()
		_say("Cut - Ctrl+V to paste")


func _start_paste() -> void:
	var sys := _system_clip()
	if not sys.is_empty() and JSON.stringify(sys) != JSON.stringify(_whole(clipboard)):
		clipboard = sys
		_shared_clip = sys
	if clipboard.is_empty():
		_say("Nothing copied yet: Ctrl+C a thing or an area first")
		return
	pasting = true
	_say("Click to paste (Shift: empty cells too, H: mirror, Esc: cancel)")
	overlay.queue_redraw()


func _paste_at(c: Vector2i, with_empty: bool) -> void:
	_snapshot()
	var by_char := {}
	var rows: Array = clipboard.rows
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == "." and not with_empty:
				continue
			if not by_char.has(ch):
				var list: Array[Vector2i] = []
				by_char[ch] = list
			by_char[ch].append(c + Vector2i(x, y))
	for ch: String in by_char:
		level.set_cells(by_char[ch], ch)
	var first := level.entity_defs.size()
	var renamed := {}  # pasted pipes need their own names; links between them follow
	for d: Dictionary in clipboard.ents:
		var e: Dictionary = d.duplicate(true)
		e.x = int(e.x) + c.x
		e.y = int(e.y) + c.y
		if e.get("type") == "warp":
			var fresh := _free_warp_id()
			renamed[str(e.get("id", ""))] = fresh
			e["id"] = fresh
		level.entity_defs.append(e)
	for i in range(first, level.entity_defs.size()):
		var e: Dictionary = level.entity_defs[i]
		if e.get("type") == "warp" and renamed.has(str(e.get("to", ""))):
			e["to"] = renamed[str(e.to)]
	if rows.is_empty() or (clipboard.ents.size() == 1 and "".join(rows).replace(".", "") == ""):
		selected = first  # pasted a single thing: select it
		area = Rect2i()
	else:
		area = Rect2i(c, Vector2i(int(clipboard.w), int(clipboard.h)))
		selected = -1
	_mm_dirty = true
	_refresh_previews()
	_show_inspector()


## Ctrl+D: a copy right next to the original (the area, or the selected thing).
func _duplicate() -> void:
	if selected >= 0:
		var fp := footprint(level.entity_defs[selected])
		if _copy():
			_paste_at(fp.position + Vector2i(fp.size.x, 0), false)
			_say("Duplicated")
	elif area.size != Vector2i.ZERO:
		var at := area.position + Vector2i(area.size.x, 0)
		if _copy_area():
			_paste_at(at, true)
			_say("Duplicated the area to the right")
	else:
		_say("Select something first: click a thing, or press M and drag an area")


func _select_all() -> void:
	_set_mode("area")
	area = Rect2i(0, 0, level.width, level.height)
	selected = -1
	_refresh_previews()
	_show_inspector()
	_say("Selected the whole level")


## Mirror the clipboard left-right: slopes flip, things face the other way.
func _mirror_clipboard() -> void:
	if clipboard.is_empty():
		return
	var w: int = clipboard.w
	var rows: Array = []
	for row: String in clipboard.rows:
		var out := ""
		for i in range(row.length() - 1, -1, -1):
			out += {"/": "\\", "\\": "/", "<": ">", ">": "<"}.get(row[i], row[i])
		rows.append(out)
	var ents: Array = []
	for d: Dictionary in clipboard.ents:
		var e: Dictionary = d.duplicate(true)
		var fw := footprint(e).size.x
		e.x = w - int(e.x) - fw
		if e.has("dir"):
			e.dir = -int(e.dir)
		if (e.get("type") == "mover" or e.get("type") == "saw") and e.has("path"):
			var pts := PackedStringArray()
			for p in str(e.path).split(" ", false):
				var xy := p.split(",")
				if xy.size() == 2:
					pts.append("%s,%s" % [str(-float(xy[0])).trim_suffix(".0"), xy[1]])
			e.path = " ".join(pts)
		ents.append(e)
	_set_clipboard({"w": w, "h": clipboard.h, "rows": rows, "ents": ents})
	_say("Mirrored the copy")
	overlay.queue_redraw()


## Arrow keys move the selected thing a cell at a time.
func _nudge(dir: Vector2i) -> void:
	if selected < 0:
		return
	_snapshot()
	var d: Dictionary = level.entity_defs[selected]
	d.x = int(d.x) + dir.x
	d.y = int(d.y) + dir.y
	_refresh_previews()
	_show_inspector()


# ============================================================================
# Input
# ============================================================================

var _touch := TouchPan.new()
## A finger's press on the level, held back a moment (TOUCH_WAIT, or till it moves or lifts): a second finger
## landing meanwhile makes it a pan or a zoom, and nothing is painted.
var _touch_press := {}
const TOUCH_WAIT := 150


func _commit_touch_press() -> void:
	var c: Vector2i = _touch_press.cell
	var shift: bool = _touch_press.shift
	var alt: bool = _touch_press.get("alt", false)
	_touch_press = {}
	hover = c
	_left = true
	_press_left(c, shift, alt)


## A touchscreen: two fingers move and zoom the view (TouchPan); one finger is the mouse as ever.
func _input(event: InputEvent) -> void:
	if level == null or not (event is InputEventScreenTouch or event is InputEventScreenDrag or _touch.multi):
		return
	if _touch.handle(event, cam, 0.2, 1.6):
		if _touch.started and _left:  # (the first finger was painting: that stroke ends here)
			_left = false
			_release_left(hover)
		_touch_press = {}  # (...or was about to: two fingers are the view's, nothing gets painted)
		_right = false
		overlay.queue_redraw()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if level == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_pad_cursor = false
		if mb.pressed:
			_unfocus()  # a click on the level hands the keys back from the search box
		var c := Level.cell_of(get_global_mouse_position())
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_zoom_at(1.12 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12)
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
			MOUSE_BUTTON_LEFT:
				if mb.pressed and mb.device == InputEvent.DEVICE_ID_EMULATION:  # (a finger: wait - it may be the first of two)
					_touch_press = {"cell": c, "pos": mb.position, "t": Time.get_ticks_msec(), "shift": mb.shift_pressed, "alt": mb.alt_pressed}
				elif mb.pressed:
					_left = true
					_press_left(c, mb.shift_pressed, mb.alt_pressed)
				else:
					if not _touch_press.is_empty():
						_commit_touch_press()  # (a quick tap: the tool, once)
					_left = false
					_release_left(c)
			MOUSE_BUTTON_RIGHT:
				_right = mb.pressed
				if mb.pressed:
					_press_right(c)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_pad_cursor = false
		if not _touch_press.is_empty() and mm.position.distance_to(_touch_press.pos) > 10.0:
			_commit_touch_press()
		if _panning:
			cam.position -= mm.relative / cam.zoom.x
		_hover_to(Level.cell_of(get_global_mouse_position()))
	elif event is InputEventKey and event.pressed:
		# repeats only nudge things around (holding an arrow); everything else fires once
		_key(event as InputEventKey)


func _hover_to(c: Vector2i) -> void:
	if c == hover:
		return
	hover = c
	if _left:
		_drag_left(c)
	elif _right:
		_drag_right(c)
	overlay.queue_redraw()


func _key(k: InputEventKey) -> void:
	if k.ctrl_pressed:
		if k.echo and k.keycode != KEY_Z and k.keycode != KEY_Y:
			return  # holding Ctrl+Z / Ctrl+Y keeps undoing / redoing; nothing else repeats
		match k.keycode:
			KEY_Z:
				if k.shift_pressed:
					redo()
				else:
					undo()
			KEY_Y:
				redo()
			KEY_S:
				if not k.shift_pressed:
					_save_pressed()
			KEY_C:
				_copy()
			KEY_X:
				_cut()
			KEY_V:
				_start_paste()
			KEY_D:
				_duplicate()
			KEY_A:
				_select_all()
			KEY_N:
				_ask_discard("__new__")
			KEY_F:
				_search.grab_focus()
		if k.keycode == KEY_S and k.shift_pressed:
			_file_edit.grab_focus()
			_say("Type a file name, then press Save as")
		return
	var arrows := {KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}
	if selected >= 0 and arrows.has(k.keycode):
		_nudge(arrows[k.keycode])
		return
	if k.echo:
		return
	if MODE_KEYS.has(k.keycode):
		_set_mode(MODE_KEYS[k.keycode])
		return
	match k.keycode:
		KEY_F1:
			_help.visible = not _help.visible
		KEY_F5:
			_playtest(false)
		KEY_DELETE, KEY_BACKSPACE:
			if area.size != Vector2i.ZERO and selected < 0:
				_clear_area()
			else:
				_delete_selected()
		KEY_G:
			_toggle("grid")
		KEY_V:
			_toggle("things")
		KEY_J:
			_toggle("jump")
		KEY_E:
			_set_tool(".")
			_say("Eraser - E again or pick a tile to switch back")
		KEY_HOME:
			_fit_view()
		KEY_EQUAL, KEY_KP_ADD:
			_zoom_center(1.2)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_zoom_center(1.0 / 1.2)
		KEY_K:
			_toggle("links")
		KEY_H:
			if pasting:
				_mirror_clipboard()
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			brush = clampi(brush + (1 if k.keycode == KEY_BRACKETRIGHT else -1), 1, 5)
			_update_tool_label()
			overlay.queue_redraw()
		KEY_ESCAPE:
			if _help.visible:
				_help.visible = false
			elif pasting:
				pasting = false
			elif area.size != Vector2i.ZERO:
				area = Rect2i()
			else:
				selected = -1
				_set_tool("select")
				_show_inspector()
			_refresh_previews()
		_:
			var n := k.keycode - KEY_1 if k.keycode >= KEY_1 and k.keycode <= KEY_9 else (9 if k.keycode == KEY_0 else -1)
			if n >= 0 and n < QUICK_TILES.size():
				_set_tool(QUICK_TILES[n])


## Editing together online (EditorShare): this level's document for it, and theirs coming in.
var share: EditorShare
var _share_btn: Button


func get_doc() -> Dictionary:
	return level.to_dict(true)  # (whole, landing and all: a 3D-only level's file leaves it out, not its shared copy)


## Someone else's version (a shared level: `note` names it) or a merged change: in, keeping the view and,
## when it's still there, what's selected.
func set_doc(d: Dictionary, note: String) -> void:
	if note != "":
		_open_dict(d, "")
		_say("Editing together: " + note + " (Save keeps your own copy)")
		if _share_btn != null:
			_share_btn.button_pressed = true
		return
	var keep := selected
	level.load_dict(d)
	selected = keep if keep < level.entity_defs.size() else -1
	_refresh_previews()
	_mm_dirty = true
	dirty = true


func _toggle_share() -> void:
	if share.on:
		share.stop()
		_say("Not sharing any more")
	else:
		share.start()
		_say("Sharing this level: everyone in your online game who opens the Level Editor edits it with you")
	_share_btn.button_pressed = share.on


func _process(delta: float) -> void:
	if not _touch_press.is_empty() and Time.get_ticks_msec() - int(_touch_press.t) > TOUCH_WAIT and not _touch.multi:
		_commit_touch_press()  # (one finger, held still: the tool)
	if share == null:
		share = EditorShare.new(self, "level")
	if _share_btn != null:
		_share_btn.visible = Net.is_online()
	share.step(delta, hover, _tool_name(tool))
	if share.on and not share.peers.is_empty():
		overlay.queue_redraw()
	_pad_input(delta)
	if _mm_dirty:
		_mm_t += delta
		if _mm_t > 0.3 and _minimap != null:
			_mm_t = 0.0
			_mm_dirty = false
			_minimap.rebuild()
	if dirty != _shown_dirty:
		_update_history()
	if dirty:
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_EVERY:
			_autosave()
	if _typing():
		return
	var v := _pan_keys(selected < 0)
	if v != Vector2.ZERO and not Input.is_key_pressed(KEY_CTRL):
		cam.position += v.limit_length(1.0) * 1100.0 * delta / cam.zoom.x
		overlay.queue_redraw()


func _zoom_at(f: float) -> void:
	var before := get_global_mouse_position()
	var z := clampf(cam.zoom.x * f, 0.2, 1.6)
	cam.zoom = Vector2(z, z)
	cam.position += before - get_global_mouse_position()
	overlay.queue_redraw()


func _zoom_center(f: float) -> void:
	var z := clampf(cam.zoom.x * f, 0.2, 1.6)
	cam.zoom = Vector2(z, z)
	overlay.queue_redraw()


## Home: zoom out to show the whole level (as much as fits).
func _fit_view() -> void:
	var view := get_viewport_rect().size - Vector2(_px(PANEL_W) + _px(INSPECTOR_W), _px(TOPBAR_H) + _px(160))
	var size := Vector2(level.width, level.height + Level.HEADROOM) * TILE
	var z := clampf(minf(view.x / size.x, view.y / size.y), 0.2, 1.6)
	cam.zoom = Vector2(z, z)
	cam.position = Vector2(level.width * TILE * 0.5 + (_px(INSPECTOR_W) - _px(PANEL_W)) * 0.5 / z,
		(level.height - Level.HEADROOM) * TILE * 0.5 + _px(60) / z)
	overlay.queue_redraw()


## Undo / Redo buttons show how many steps they can take; Save shows a * when unsaved.
func _update_history() -> void:
	_shown_dirty = dirty
	for i in _history_btns.size():
		var b := _history_btns[i]
		if not is_instance_valid(b):
			continue
		var is_undo := i % 2 == 0
		var n := _undo.size() if is_undo else _redo.size()
		var label := ("Undo" if is_undo else "Redo") + (" (%d)" % n if n > 0 else "")
		if b.has_meta("icon_only"):
			b.tooltip_text = label + ("  (Ctrl+Z, hold to keep undoing)" if is_undo else "  (Ctrl+Y)")
		else:
			b.text = label
		b.disabled = n == 0
	if _save_btn != null and is_instance_valid(_save_btn):
		_save_btn.text = "Save *" if dirty else "Save"
		_save_btn.tooltip_text = "Ctrl+S  -  unsaved changes" if dirty else "Ctrl+S"


func _is_tile_tool() -> bool:
	return tool.length() == 1


func _press_left(c: Vector2i, shift: bool, alt := false) -> void:
	if pasting:
		_paste_at(c, shift)
		pasting = false
		return
	if alt or mode == "pick":
		_pick(c)
		return
	if mode == "area":
		_area_start = c
		area = Rect2i(c, Vector2i.ONE)
		selected = -1
		overlay.queue_redraw()
		return
	if _is_tile_tool():
		_snapshot()
		if shift or mode == "rect" or mode == "box":
			_rect_start = c
			_rect_hollow = mode == "box" and not shift
		elif mode == "line":
			_line_start = c
		elif mode == "fill":
			var n := _flood(c, tool)
			_say("Filled %d cells" % n if n < MAX_FILL else "Filled %d cells (that's the most at once)" % n)
		elif mode == "replace":
			var n := _replace_all(c, tool)
			_say("Replaced %d tile%s%s" % [n, "" if n == 1 else "s", " in the Area" if area.size != Vector2i.ZERO else ""])
		else:
			_brush_paint(c, tool)
		return
	if tool == "spawn":
		_snapshot()
		level.set_spawn_cell(c)
		_mm_dirty = true
		overlay.queue_redraw()
		return
	var hit := entity_at(c)
	if hit >= 0:
		selected = hit
		_drag_snapped = false  # (just picking it: no undo step until it actually moves)
		_dragging = hit
	elif tool.begins_with("e:"):
		_snapshot()
		_add_entity(tool.substr(2), c)
		_dragging = selected
		_drag_snapped = true
	else:
		selected = -1
	_refresh_previews()
	_show_inspector()


var _drag_snapped := false  # (the drag's undo step is taken: on its first move)
var _drag_moved := false


## One thing's preview to where it is now (dragging); all of them again if they're not laid out one each.
func _move_preview(i: int) -> void:
	var kids := previews.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	if kids.size() != level.entity_defs.size() or i < 0 or i >= kids.size():
		_refresh_previews()
		return
	var d: Dictionary = level.entity_defs[i]
	(kids[i] as Node2D).position = Level.anchor(Vector2i(int(d.get("x", 0)), int(d.get("y", 0))))


func _drag_left(c: Vector2i) -> void:
	if mode == "area" and _area_start.x > -99:
		area = Rect2i(Vector2i(mini(_area_start.x, c.x), mini(_area_start.y, c.y)),
			Vector2i(absi(c.x - _area_start.x) + 1, absi(c.y - _area_start.y) + 1))
		return
	if _is_tile_tool():
		if _rect_start.x < 0 and _line_start.x < 0 and mode == "brush":
			_brush_paint(c, tool)
		return
	if _dragging >= 0:
		var d: Dictionary = level.entity_defs[_dragging]
		if int(d.get("x", 0)) == c.x and int(d.get("y", 0)) == c.y:
			return
		if not _drag_snapped:
			_snapshot()
			_drag_snapped = true
		d.x = c.x
		d.y = c.y
		_mm_dirty = true
		_move_preview(_dragging)  # (just this one, as it goes: the inspector catches up when you let go)
		_drag_moved = true
		overlay.queue_redraw()


func _release_left(c: Vector2i) -> void:
	if _rect_start.x >= 0:
		if _rect_hollow:
			level.set_cells(box_cells(_rect_start, c), tool)
			_mm_dirty = true
		else:
			_fill(_rect_start, c, tool)
		_rect_start = Vector2i(-1, -1)
		_rect_hollow = false
	if _line_start.x >= 0:
		_paint_line(_line_start, c, tool)
		_line_start = Vector2i(-1, -1)
	if _area_start.x > -99 and mode == "area":
		_area_start = Vector2i(-99, -99)
		_say("Area %d x %d: Ctrl+C copy, Ctrl+X cut, Del clear" % [area.size.x, area.size.y])
	if _dragging >= 0 and _drag_moved:
		_refresh_previews()  # (all of them, once: anything that draws by its neighbours)
		_show_inspector()
	_dragging = -1
	_drag_moved = false
	if selected < 0:
		_show_inspector()
	overlay.queue_redraw()


func _press_right(c: Vector2i) -> void:
	if pasting:
		pasting = false
		overlay.queue_redraw()
		return
	var hit := entity_at(c)
	if hit >= 0 and not _is_tile_tool():
		selected = hit
		_delete_selected()
		return
	if _is_tile_tool():
		_snapshot()
		_brush_paint(c, ".")


func _drag_right(c: Vector2i) -> void:
	if _is_tile_tool():
		_brush_paint(c, ".")


func _set_tool(t: String) -> void:
	tool = t
	_unfocus()
	for k in _palette_buttons:
		(_palette_buttons[k] as Button).button_pressed = k == t
	if t != "select" and t != "spawn" and t != ".":
		_recent.erase(t)
		_recent.push_front(t)
		if _recent.size() > 8:
			_recent.resize(8)
		_refresh_recent()
	_update_tool_label()
	if t.begins_with("e:"):
		_say(Catalog.TYPES[t.substr(2)].get("help", ""))
	if _inspector != null and selected < 0:
		_show_inspector()  # (the ? tile's "Holds" picker comes and goes with it)


func _set_mode(m: String) -> void:
	mode = m
	for k in _mode_buttons:
		(_mode_buttons[k] as Button).button_pressed = k == m
	if m != "area":
		_area_start = Vector2i(-99, -99)
	_update_tool_label()
	if overlay != null:
		overlay.queue_redraw()


func _update_tool_label() -> void:
	if _tool_label == null:
		return
	var label := tool
	if tool.begins_with("e:"):
		label = tool.substr(2)
	elif tool == "select":
		label = "Select"
	elif tool == "spawn":
		label = "Start"
	else:
		for row in Catalog.TILES:
			if row[0] == tool:
				label = row[1].get_slice(" (", 0)
	_tool_label.text = "%s  -  %s%s" % [label, MODE_NAMES[mode], (" %d" % brush) if mode in ["brush", "line"] and brush > 1 else ""]
	for n: int in _size_buttons:
		(_size_buttons[n] as Button).set_pressed_no_signal(n == brush)


func _playtest(from_here: bool) -> void:
	var d := level.to_dict()
	if from_here:
		var c := Level.cell_of(cam.position)
		for y in range(c.y, level.height):
			if Level.STANDABLE.contains(level.ch_str(c.x, y + 1)):
				d.spawn = [c.x, y]
				break
	Session.editor_level = d
	Session.editor_path = path
	# Playtests are always local: this machine's lobby players, else keyboard + pads.
	Net.leave()
	Session.roster.clear()
	for e in Net.lobby:
		Session.roster.append({slot = Session.roster.size(), device = e.device, color = e.color})
	Loading.go("res://scenes/world.tscn")


# --- gamepad ----------------------------------------------------------------

func _pad_pressed(d: int, b: JoyButton) -> bool:
	var now := Input.is_joy_button_pressed(d, InputHub.pad_button(d, b) as JoyButton)
	var was: bool = _pad_prev.get(b, now)  # (one already held when the editor opened - the menu's A - isn't a press)
	_pad_prev[b] = now
	return now and not was


func _pad_released(d: int, b: JoyButton) -> bool:
	var now := Input.is_joy_button_pressed(d, InputHub.pad_button(d, b) as JoyButton)
	var was: bool = _pad_prev.get(b, false)
	_pad_prev[b] = now
	return was and not now


func _pad_input(delta: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty() or level == null:
		return
	var d: int = pads[0]
	var dpad := Vector2i(int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT)) - int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT)),
		int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_UP)))
	# (the menu deadzones, Controls > Stick deadzones: a drifting stick leaves the cursor and camera alone)
	var stick := InputHub.shaped(InputHub.raw_stick(d, false), InputHub.deadzone(false, true))
	var dir := dpad
	if dir == Vector2i.ZERO and stick.length() > 0.5:
		dir = Vector2i(roundi(stick.x), roundi(stick.y))
	if dir != Vector2i.ZERO:
		if dir != _pad_dir:
			_pad_repeat = 0.28
			_pad_move(dir)
		else:
			_pad_repeat -= delta
			if _pad_repeat <= 0.0:
				_pad_repeat = 0.07
				_pad_move(dir)
	_pad_dir = dir
	var look := InputHub.shaped(InputHub.raw_stick(d, true), InputHub.deadzone(true, true))
	if look.length() > 0.0:
		cam.position += look * 1300.0 * delta / cam.zoom.x
	var lt := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
	var rt := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
	if lt > 0.5 or rt > 0.5:
		var z := clampf(cam.zoom.x * (1.0 + (rt - lt) * 1.2 * delta), 0.2, 1.6)
		cam.zoom = Vector2(z, z)
	if _pad_pressed(d, JOY_BUTTON_A):
		_pad_cursor = true
		_left = true
		_press_left(hover, false)
	elif _pad_released(d, JOY_BUTTON_A):
		_left = false
		_release_left(hover)
	if _pad_pressed(d, JOY_BUTTON_B):
		_right = true
		_press_right(hover)
	elif _pad_released(d, JOY_BUTTON_B):
		_right = false
	if _pad_pressed(d, JOY_BUTTON_X):
		_pick(hover)
	if _pad_pressed(d, JOY_BUTTON_Y):
		_set_mode(MODES[(MODES.find(mode) + 1) % MODES.size()])
		_say("Mode: " + MODE_NAMES[mode])
	for b in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		if _pad_pressed(d, b):
			var keys := _palette_buttons.keys()
			var i := keys.find(tool)
			_set_tool(keys[wrapi(i + (1 if b == JOY_BUTTON_RIGHT_SHOULDER else -1), 0, keys.size())])
	if _pad_pressed(d, JOY_BUTTON_LEFT_STICK):
		undo()
	if _pad_pressed(d, JOY_BUTTON_RIGHT_STICK):
		redo()
	if _pad_pressed(d, JOY_BUTTON_START):
		_playtest(false)
	if _pad_pressed(d, JOY_BUTTON_BACK):
		_help.visible = not _help.visible


func _pad_move(dir: Vector2i) -> void:
	if not _pad_cursor:
		_pad_cursor = true
		hover = Level.cell_of(cam.position)
	var c := hover + dir
	c = Vector2i(clampi(c.x, 0, level.width - 1), clampi(c.y, 0, level.height - 1))
	_hover_to(c)
	# keep the cursor in the middle part of the view
	var half := get_viewport_rect().size * 0.5 / cam.zoom.x
	var at := Level.cell_rect(c).get_center()
	var inner := Rect2(cam.position - half * 0.6, half * 1.2)
	if not inner.has_point(at):
		cam.position += at - (at.clamp(inner.position, inner.end))


# ============================================================================
# Previews
# ============================================================================

func _apply_backdrop() -> void:
	for n in _backdrop:
		n.queue_free()
	_backdrop = Art.build_backdrop(self, level.theme)


func _refresh_previews() -> void:
	for c in previews.get_children():
		c.queue_free()
	for i in level.entity_defs.size():
		var d: Dictionary = level.entity_defs[i]
		var type := str(d.get("type", ""))
		var at := Level.anchor(Vector2i(int(d.get("x", 0)), int(d.get("y", 0))))
		var node := Node2D.new()
		node.position = at
		previews.add_child(node)
		match type:
			"mover", "falling":
				var w := maxi(1, int(d.get("w", 3)))
				for k in w:
					var s := Sprite2D.new()
					var piece := "S" if w == 1 else ("L" if k == 0 else ("R" if k == w - 1 else "M"))
					s.texture = Art.tile_texture(level.theme, "%s_%s" % [type, piece])
					s.position = Vector2(k * TILE, -32)  # same spot the game draws it
					node.add_child(s)
			"gate":
				for k in maxi(1, int(d.get("h", 3))):
					var s := Sprite2D.new()
					s.texture = Art.tile_texture(level.theme, "gate")
					s.position = Vector2(0, -TILE * (k + 0.5))
					node.add_child(s)
			"fan":
				for k in clampi(int(d.get("w", 2)), 1, 12):
					var s := Sprite2D.new()
					s.texture = Art.icon("fan")
					s.position = Vector2(k * TILE, -s.texture.get_height() * 0.5)
					node.add_child(s)
			"saw":
				var s := Sprite2D.new()
				s.texture = Art.icon("saw")
				s.position = Vector2(0, -TILE * 0.5)
				node.add_child(s)
			"scenery":
				var s := Sprite2D.new()
				s.texture = Art.tile_texture(level.theme, "decor_%d" % clampi(int(d.get("pic", 0)), 0, 7))
				var k := clampf(float(d.get("scale", 1.0)), 0.25, 4.0)
				s.scale = Vector2(-k if bool(d.get("flip", false)) else k, k)
				s.offset = Vector2(0, -32)
				node.add_child(s)
			"captive":  # (the sprout it holds, picked or not, inside its cage)
				var pick := int(d.get("sprout", -1))
				var v := pick if pick >= 0 and pick < Followers.CAGE_VARIANTS 					else posmod(int(d.get("x", 0)) * 7 + int(d.get("y", 0)) * 3, Followers.CAGE_VARIANTS)
				for sheet in ["sprout_v%d" % v, "cage"]:
					var tex := Art.icon(sheet)
					if tex != null:
						var s := Sprite2D.new()
						s.texture = tex
						s.offset = Vector2(0, -tex.get_height() * 0.5 - (4.0 if sheet != "cage" else 0.0))
						node.add_child(s)
			"arena", "room", "warp", "hill", "hub_place":
				pass
			"level_door", "house_door", "minigame_door", "hub_pipe", "island_prop":  # (their own look, as in the game)
				var e := Catalog.make(type)
				if e != null:
					e.def = d.duplicate()
					e.def.erase("x")
					e.def.erase("y")
					e.def["px"] = 0.0
					e.def["py"] = 0.0
					if type == "island_prop":
						e.def["_theme"] = level.theme
					node.add_child(e)
					e.setup()
					e.process_mode = Node.PROCESS_MODE_DISABLED if type == "island_prop" else Node.PROCESS_MODE_INHERIT
			_:
				var sheet := _preview_sheet(d)
				var tex := Art.icon(sheet) if type != "firebar" else Art.tile_texture(level.theme, "used")
				if tex != null:
					var s := Sprite2D.new()
					s.texture = tex
					s.offset = Vector2(0, -tex.get_height() * 0.5) if type != "firebar" else Vector2(0, -32)
					if type == "plant":
						s.position.x = TILE * 0.5
					if type == "coin":
						s.position.y = -20
					node.add_child(s)
		if i == selected:
			node.modulate = Color(1.25, 1.25, 0.8)
	overlay.queue_redraw()


func _preview_sheet(d: Dictionary) -> String:
	var type := str(d.get("type", ""))
	if PREVIEW_SKIN.has(type):
		var skins: Dictionary = PREVIEW_SKIN[type]
		return skins.get(level.theme, skins.get("castle", Catalog.TYPES[type].icon))
	if type == "guide":
		var sheet := "guide_" + str(d.get("skin", "green"))
		return sheet if Art.has_sprite(sheet) else "guide_green"
	if type == "powerup":
		var sheet := "power_" + str(d.get("kind", "speed"))
		return sheet if Art.has_sprite(sheet) else "power_speed"
	return str(Catalog.TYPES.get(type, {}).get("icon", "coin"))


# ============================================================================
# UI
# ============================================================================

func _px(v: float) -> float:
	return roundf(v * ui_scale)


func _rebuild_ui() -> void:
	if _ui != null:
		_ui.queue_free()
	_palette_buttons.clear()
	_palette_text.clear()
	_mode_buttons.clear()
	_history_btns.clear()
	_sections.clear()
	_toggles.clear()
	_size_buttons.clear()
	_build_ui()
	_refresh_file_list()
	_set_tool(tool)
	_set_mode(mode)
	_refresh_fields()
	_show_inspector()
	_update_history()
	_mm_dirty = true


## The side panels' grips (EditorPanels): drag one, let go, and the editor lays itself out at that width.
func _panel_grips(top: Control, left: Control, right: Control) -> void:
	var lg := EditorPanels.grip(_ui_root, left, 1, ui_scale, func(w: float) -> void: _panel_width(EditorPanels.LEFT_KEY, w))
	var rg := EditorPanels.grip(_ui_root, right, -1, ui_scale, func(w: float) -> void: _panel_width(EditorPanels.RIGHT_KEY, w))
	top.resized.connect(func() -> void:
		lg.place()
		rg.place())


func _panel_width(key: String, w: float) -> void:
	Session.set_setting(key, roundf(w))
	_rebuild_ui()
	_say("Panel %d px wide (both editors)" % roundi(w))


func _set_ui_scale(s: float) -> void:
	ui_scale = clampf(snappedf(s, 0.1), 0.8, 1.6)
	Session.set_setting("editor_scale", ui_scale)
	_rebuild_ui()
	_say("Text size %d%%" % roundi(ui_scale * 100.0))


func _build_ui() -> void:
	PANEL_W = EditorPanels.left_width()
	INSPECTOR_W = EditorPanels.right_width()
	_pal_cols = EditorPanels.columns(_px(PANEL_W), ui_scale)
	_ui = CanvasLayer.new()
	_ui.layer = 20
	add_child(_ui)
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = EditorStyle.make_theme(ui_scale, contrast)
	_ui.add_child(_ui_root)
	var view := DisplayLayout.viewport_size(self)
	var pw := _px(PANEL_W)
	var iw := _px(INSPECTOR_W)

	# Top bar (wraps onto a second row at big text sizes; the side panels sit under it)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", EditorStyle.frame(contrast))
	top.custom_minimum_size = Vector2(view.x, 0)
	_ui_root.add_child(top)
	var bar := HFlowContainer.new()
	bar.add_theme_constant_override("h_separation", int(_px(6)))
	bar.add_theme_constant_override("v_separation", int(_px(6)))
	top.add_child(bar)
	bar.add_child(EditorPanels.tabs("2d", _pick_tab, ui_scale))
	bar.add_child(VSeparator.new())
	_level_list = OptionButton.new()
	_level_list.custom_minimum_size = Vector2(_px(240), _px(40))
	_level_list.item_selected.connect(_on_level_chosen)
	_level_list.tooltip_text = "Open a level"
	_level_list.accessibility_name = "Open a level"
	bar.add_child(_level_list)
	bar.add_child(_ib("new", "New level  (Ctrl+N)", func() -> void: _ask_discard("__new__")))
	bar.add_child(_tb("New 3D level", "map", func() -> void: _ask_discard("__new3d__"),
		"A level played wholly in 3D: it opens in the Island Editor, a course from the Start to a goal flag"))
	_save_btn = _tb("Save", "save", _save_pressed, "Ctrl+S   (a new name in the box renames this level)")
	bar.add_child(_save_btn)
	_file_edit = _line("file name", _px(150))
	_file_edit.accessibility_name = "File name for Save as"
	bar.add_child(_file_edit)
	bar.add_child(_tb("Save as", "save_as", _save_as, "Save under the file name typed beside it  (Ctrl+Shift+S)"))
	bar.add_child(_ib("delete", "Delete this level's file", _delete_pressed))
	_restore_btn = _tb("Restore autosave", "open", _restore_autosave, "Bring back unsaved work from last time")
	_restore_btn.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_restore_btn.visible = false
	bar.add_child(_restore_btn)
	bar.add_child(_sep())
	for b in [_ib("undo", "Undo  (Ctrl+Z, hold to keep undoing)", undo), _ib("redo", "Redo  (Ctrl+Y)", redo)]:
		b.set_meta("icon_only", true)
		_history_btns.append(b)
		bar.add_child(b)
	bar.add_child(_sep())
	bar.add_child(_toggle_btn("grid", "grid", "Grid  (G)", show_grid))
	bar.add_child(_toggle_btn("links", "links", "Link lines: who powers what, where warps lead  (K)", show_links))
	bar.add_child(_toggle_btn("things", "things", "Show things: enemies, items, platforms  (V)", show_things))
	bar.add_child(_toggle_btn("jump", "jump", "Jump reach guide at the cursor  (J)", show_jump))
	bar.add_child(_sep())
	bar.add_child(_ib("zoom_out", "Zoom out  (-)", func() -> void: _zoom_center(1.0 / 1.2)))
	bar.add_child(_ib("zoom_in", "Zoom in  (+)", func() -> void: _zoom_center(1.2)))
	bar.add_child(_ib("fit", "Fit the whole level  (Home)", _fit_view))
	bar.add_child(_sep())
	bar.add_child(_tb("Level", "level", func() -> void:
		selected = -1
		_refresh_previews()
		_show_inspector(), "Level properties and problems"))
	bar.add_child(_ib("text_smaller", "Smaller text", func() -> void: _set_ui_scale(ui_scale - 0.1)))
	bar.add_child(_ib("text_bigger", "Bigger text", func() -> void: _set_ui_scale(ui_scale + 0.1)))
	var hc := _ib("contrast", "High contrast: black and white, easier to read", _toggle_contrast)
	hc.toggle_mode = true
	hc.set_pressed_no_signal(contrast)
	bar.add_child(hc)
	bar.add_child(_ib("help", "Every control  (F1)", func() -> void: _help.visible = not _help.visible))
	bar.add_child(_sep())
	var play := _tb("Playtest", "play", func() -> void: _playtest(false), "Play the level from the Start  (F5)")
	if not contrast:
		play.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
		play.add_theme_color_override("icon_normal_color", Color(0.6, 1.0, 0.6))
	bar.add_child(play)
	bar.add_child(_ib("play_here", "Play from here: start where the camera is", func() -> void: _playtest(true)))

	bar.add_child(_tb("Lobby", "lobby", func() -> void: _ask_discard("__lobby__"), "Back to the lobby"))
	_share_btn = _tb("Share", "world", _toggle_share, "Edit this level together with everyone in your online game (host one or join with a room code first)")
	_share_btn.toggle_mode = true
	_share_btn.visible = Net.is_online()
	bar.add_child(_share_btn)

	# Palette
	var left := PanelContainer.new()
	left.add_theme_stylebox_override("panel", EditorStyle.frame(contrast))
	_ui_root.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # (the panel stays as wide as it's set: its grip on its edge)
	scroll.clip_contents = true
	left.add_child(scroll)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(pw - 24, 0)
	col.add_theme_constant_override("separation", int(_px(6)))
	scroll.add_child(col)
	var history := HBoxContainer.new()
	history.add_theme_constant_override("separation", 6)
	for b in [_tb("Undo", "undo", undo, "Ctrl+Z  (hold to keep undoing)"), _tb("Redo", "redo", redo, "Ctrl+Y")]:
		b.custom_minimum_size = Vector2((pw - 36) * 0.5, _px(46))
		b.add_theme_font_size_override("font_size", int(_px(20)))
		_history_btns.append(b)
		history.add_child(b)
	col.add_child(history)
	var edit_row := HBoxContainer.new()
	edit_row.add_theme_constant_override("separation", int(_px(5)))
	edit_row.add_child(_ib("copy", "Copy  (Ctrl+C): the selected thing, or the Area", _copy))
	edit_row.add_child(_ib("cut", "Cut  (Ctrl+X)", _cut))
	edit_row.add_child(_ib("paste", "Paste  (Ctrl+V), then click where it goes", _start_paste))
	edit_row.add_child(_ib("duplicate", "Duplicate  (Ctrl+D): a copy right next to it", _duplicate))
	edit_row.add_child(_ib("delete", "Delete  (Del): the selected thing, or clear the Area", func() -> void:
		if area.size != Vector2i.ZERO and selected < 0:
			_clear_area()
		else:
			_delete_selected()))
	col.add_child(edit_row)
	_tool_label = Hud.make_label(int(_px(21)), EditorStyle.accent(contrast))
	_tool_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tool_label.custom_minimum_size = Vector2(pw - 30, 0)
	EditorStyle.announce(_tool_label)
	col.add_child(_tool_label)
	var modes := GridContainer.new()
	modes.columns = 4
	modes.add_theme_constant_override("h_separation", int(_px(4)))
	modes.add_theme_constant_override("v_separation", int(_px(4)))
	for m in MODES:
		var key := OS.get_keycode_string(MODE_KEYS.find_key(m))
		var b := EditorStyle.button(MODE_NAMES[m], MODE_ICONS[m], _set_mode.bind(m),
			"%s  (%s): %s" % [MODE_NAMES[m], key, MODE_HELP[m]], ui_scale, true)
		b.custom_minimum_size = Vector2((pw - 44) / 4.0, _px(56))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_font_size_override("font_size", int(_px(13)))
		_mode_buttons[m] = b
		modes.add_child(b)
	col.add_child(modes)
	var size_row := HBoxContainer.new()
	size_row.add_child(_lbl("Brush size"))
	for n in [1, 2, 3, 5]:
		var b := EditorStyle.button(str(n), "", func() -> void:
			brush = n
			_update_tool_label()
			overlay.queue_redraw(), "Brush size %d  ([ and ] change it)" % n, ui_scale, true)
		b.custom_minimum_size = Vector2(_px(40), _px(36))
		_size_buttons[n] = b
		size_row.add_child(b)
	col.add_child(size_row)
	var tools_row := HBoxContainer.new()
	tools_row.add_child(_tool_button("select", "Select", EditorStyle.icon("select"), "Select and move things  (Esc)"))
	tools_row.add_child(_tool_button("spawn", "Start", EditorStyle.icon("start"), "Where players begin"))
	tools_row.add_child(_tool_button(".", "Erase", EditorStyle.icon("eraser"), "Eraser  (E). Right-click erases with any tile, too"))
	col.add_child(tools_row)
	_search = _line("Search  (Ctrl+F)", pw - 30)
	_search.tooltip_text = "Find a tile or thing by name, kind (\"enemy\", \"item\") or key. Enter picks the first match, Esc clears"
	_search.right_icon = EditorStyle.small_icon("search", int(_px(22)))
	_search.clear_button_enabled = true
	_search.accessibility_name = "Search the palette"
	_search.accessibility_description = "Type to filter. Enter picks the first match and gives the keys back to the level; Esc clears."
	_search.text_changed.connect(_filter_palette)
	_search.text_submitted.connect(_search_pick)
	_search.gui_input.connect(_search_keys)
	col.add_child(_search)
	_no_match = Label.new()
	_no_match.text = "Nothing matches. Try \"spring\", \"ice\" or \"enemy\"."
	_no_match.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_no_match.custom_minimum_size = Vector2(pw - 30, 0)
	_no_match.visible = false
	col.add_child(_no_match)
	_recent_row = HFlowContainer.new()
	_add_section(col, "Recent", _recent_row, [])
	var tile_keys: Array = []
	for row in Catalog.TILES:
		if row[0] != ".":
			tile_keys.append(row[0])
	_add_section(col, "Terrain", _grid_of(tile_keys, true), tile_keys)
	for g in Catalog.GROUPS:
		var types := Catalog.sorted_types_in(g).filter(func(t: String) -> bool:
			# (the islands' own - a 3D ladder - aren't here, nor Light and Dark coins without the Experimental rule)
			return not bool(Catalog.TYPES[t].get("map_only", false)) and (Session.experimental() or not bool(Catalog.TYPES[t].get("experimental", false))))
		if types.is_empty():
			continue  # (a group of the islands' own only: the Party pieces)
		var keys: Array = []
		for t in types:
			keys.append("e:" + t)
		_add_section(col, g, _grid_of(types, false), keys)
	_stamp_box = VBoxContainer.new()
	_add_section(col, "Stamps", _stamp_box, [])
	_refresh_stamps()

	# Inspector
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", EditorStyle.frame(contrast))
	_ui_root.add_child(right)
	var rs := ScrollContainer.new()
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER  # (as the Island Editor's: never off the screen)
	rs.clip_contents = true
	right.add_child(rs)
	_inspector = VBoxContainer.new()
	_inspector.custom_minimum_size = Vector2(iw - 24, 0)
	_inspector.add_theme_constant_override("separation", 6)
	rs.add_child(_inspector)
	var place_panels := func() -> void:
		var th := top.size.y
		left.position = Vector2(0, th)
		left.size = Vector2(pw, view.y - th)
		right.position = Vector2(view.x - iw, th)
		right.size = Vector2(iw, view.y - th)
	top.resized.connect(place_panels)
	place_panels.call()
	_panel_grips(top, left, right)

	# Minimap (bottom middle) and status line
	_minimap = EditorMinimap.new()
	_minimap.editor = self
	_minimap.position = Vector2(pw + 16, view.y - _px(150))
	_minimap.size = Vector2(view.x - pw - iw - 32, _px(96))
	_minimap.tooltip_text = "Click or drag to jump there"
	_minimap.jump.connect(func(at: Vector2) -> void:
		cam.position = at
		overlay.queue_redraw())
	_ui_root.add_child(_minimap)
	_status = Hud.make_label(int(_px(21)), EditorStyle.text_color(contrast))
	_status.position = Vector2(pw + 16, view.y - _px(66))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(view.x - pw - iw - 32, 0)
	_status.max_lines_visible = 2
	EditorStyle.announce(_status)
	_ui_root.add_child(_status)

	# Help sheet
	_help = PanelContainer.new()
	var hs := EditorStyle.panel(contrast)
	hs.bg_color = Color(0, 0, 0, 1) if contrast else Color(0.04, 0.05, 0.1, 0.97)
	_help.add_theme_stylebox_override("panel", hs)
	var help_text := Label.new()
	help_text.text = HELP
	help_text.add_theme_font_size_override("font_size", int(_px(17)))
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "monospace"])
	help_text.add_theme_font_override("font", mono)
	_help.add_child(help_text)
	_help.visible = false
	_ui_root.add_child(_help)
	_help.resized.connect(func() -> void: _help.position = (view - _help.size) * 0.5)
	_help.position = (view - _help.get_combined_minimum_size()) * 0.5

	_delete_confirm = ConfirmationDialog.new()
	_delete_confirm.ok_button_text = "Delete"
	_delete_confirm.confirmed.connect(_delete_now)
	_ui.add_child(_delete_confirm)
	_confirm = ConfirmationDialog.new()
	_confirm.dialog_text = "Discard unsaved changes?"
	_confirm.confirmed.connect(func() -> void: _do_open(_pending_open))
	_ui.add_child(_confirm)
	_refresh_file_list()
	_refresh_recent()
	if _search_text != "":
		_search.text = _search_text
		_filter_palette(_search_text)


## A palette section with a header that folds it away (remembered between visits).
func _add_section(col: Control, title: String, body: Control, keys: Array) -> void:
	var head := EditorStyle.section(title, body, ui_scale, contrast, not _collapsed.get(title, false))
	head.toggled.connect(func(on: bool) -> void: _collapsed[title] = not on)
	col.add_child(head)
	col.add_child(body)
	_sections.append([head, body, keys])


## Search matches a thing's key, name, help text and kind ("enemy", "item"...).
## While searching, every section with a match opens; the rest hide.
func _filter_palette(q: String) -> void:
	_search_text = q
	q = q.strip_edges().to_lower()
	var any := false
	for k in _palette_buttons:
		if k == "select" or k == "spawn" or k == ".":
			continue
		(_palette_buttons[k] as Button).visible = q == "" or (_palette_text.get(k, "") as String).contains(q)
	for s: Array in _sections:
		var head: Button = s[0]
		var body: Control = s[1]
		var keys: Array = s[2]
		if keys.is_empty():  # Recent and Stamps step aside while searching
			head.visible = q == ""
			body.visible = q == "" and head.button_pressed
			continue
		var hits := 0
		for k: String in keys:
			if _palette_buttons.has(k) and (_palette_buttons[k] as Button).visible:
				hits += 1
		any = any or hits > 0
		head.visible = q == "" or hits > 0
		body.visible = (hits > 0) if q != "" else head.button_pressed
	if _no_match != null:
		_no_match.visible = q != "" and not any


## Enter in the search box: take the first match and give the keys back to the level.
func _search_pick(_t: String) -> void:
	for s: Array in _sections:
		for k: String in s[2]:
			if _palette_buttons.has(k) and (_palette_buttons[k] as Button).visible:
				_set_tool(k)
				_say("Picked %s - WASD pans again" % _tool_name(k))
				_unfocus()
				return
	_unfocus()


## Esc in the search box clears it and lets go of the keyboard.
func _search_keys(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and k.keycode == KEY_ESCAPE:
		_search.text = ""
		_filter_palette("")
		_unfocus()
		_search.accept_event()


func _refresh_recent() -> void:
	if _recent_row == null:
		return
	for c in _recent_row.get_children():
		c.queue_free()
	for t in _recent:
		var icon: Texture2D = _tile_icon(t) if t.length() == 1 else Catalog.palette_icon(t.substr(2), level.theme if level != null else "meadow")
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.icon = icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 0)
		b.text = "" if icon != null else t
		b.custom_minimum_size = Vector2(_px(42), _px(42))
		b.tooltip_text = _tool_name(t)
		b.accessibility_name = "Recent: " + _tool_name(t)
		b.pressed.connect(_set_tool.bind(t))
		_recent_row.add_child(b)


# --- stamps -------------------------------------------------------------------

## Built-in stamps, then your own (saved from an Area). Right-click one of yours to delete it.
func _refresh_stamps() -> void:
	if _stamp_box == null:
		return
	for c in _stamp_box.get_children():
		c.queue_free()
	var grid := GridContainer.new()
	grid.columns = _pal_cols
	grid.add_theme_constant_override("h_separation", int(_px(4)))
	grid.add_theme_constant_override("v_separation", int(_px(4)))
	for st: Dictionary in BUILTIN_STAMPS:
		grid.add_child(_stamp_button(st, -1))
	var mine := _user_stamps()
	for i in mine.size():
		grid.add_child(_stamp_button(mine[i], i))
	_stamp_box.add_child(grid)
	var hint := Label.new()
	hint.text = "Your own: select an Area (M), then \"Save as stamp\" in the panel on the right."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(_px(PANEL_W) - 30, 0)
	hint.add_theme_font_size_override("font_size", int(_px(14)))
	_stamp_box.add_child(hint)


func _stamp_button(st: Dictionary, user_i: int) -> Button:
	var stamp_name := str(st.get("name", "Stamp"))
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.text = stamp_name
	b.icon = _stamp_preview(st)
	b.add_theme_constant_override("icon_max_width", int(_px(56)))
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2((_px(PANEL_W) - 44) / _pal_cols, _px(92))
	b.add_theme_font_size_override("font_size", int(_px(13)))
	b.tooltip_text = "%s: click it, then click where it goes%s" % [stamp_name, "  (right-click: delete)" if user_i >= 0 else ""]
	b.accessibility_name = "Stamp: " + stamp_name
	b.pressed.connect(_use_stamp.bind(st))
	if user_i >= 0:
		b.gui_input.connect(func(ev: InputEvent) -> void:
			var mb := ev as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				_delete_stamp(user_i))
	return b


## A little picture of a stamp: its tiles in the minimap's colours, things as red dots.
func _stamp_preview(st: Dictionary) -> Texture2D:
	var w := maxi(1, int(st.get("w", 1)))
	var h := maxi(1, int(st.get("h", 1)))
	var k := clampi(int(56.0 / maxi(w, h)), 2, 10)
	var img := Image.create(w * k, h * k, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array = st.get("rows", [])
	for y in mini(h, rows.size()):
		var row := str(rows[y])
		for x in mini(w, row.length()):
			var c: Color = EditorMinimap.COLORS.get(row[x], Color(0, 0, 0, 0))
			if c.a > 0.0:
				img.fill_rect(Rect2i(x * k, y * k, k, k), c)
	for d: Dictionary in st.get("ents", []):
		var at := Vector2i(int(d.get("x", 0)) * k, int(d.get("y", 0)) * k)
		img.fill_rect(Rect2i(at + Vector2i(k / 4, k / 4), Vector2i(maxi(2, k / 2), maxi(2, k / 2))), Color(1.0, 0.35, 0.35))
	return ImageTexture.create_from_image(img)


func _use_stamp(st: Dictionary) -> void:
	_unfocus()
	var c: Dictionary = _whole(st.duplicate(true))
	c.erase("name")
	_set_clipboard(c)
	_start_paste()
	_say("Stamp \"%s\": click where it goes  (H mirrors, Shift pastes empty cells too, Esc cancels)" % str(st.get("name", "")))


static func _user_stamps() -> Array:
	if not FileAccess.file_exists(STAMPS_FILE):
		return []
	var d = JSON.parse_string(FileAccess.get_file_as_string(STAMPS_FILE))
	if not d is Array:
		return []
	var out: Array = []
	for s in d:
		if s is Dictionary and s.get("rows") is Array and s.get("ents") is Array:
			out.append(_whole(s))
	return out


static func _write_stamps(list: Array) -> void:
	var f := FileAccess.open(STAMPS_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(list, " "))


## Area panel: keep the selected Area as a stamp of your own.
func _save_stamp() -> void:
	if area.size == Vector2i.ZERO:
		_say("Select an Area first (M, then drag)")
		return
	if not _copy_area():
		return
	var st: Dictionary = clipboard.duplicate(true)
	var typed := _stamp_name.text.strip_edges() if _stamp_name != null and is_instance_valid(_stamp_name) else ""
	var list := _user_stamps()
	st["name"] = typed if typed != "" else "My stamp %d" % (list.size() + 1)
	list.append(st)
	_write_stamps(list)
	_collapsed["Stamps"] = false
	_refresh_stamps()
	_say("Saved the stamp \"%s\": it's at the bottom of the palette" % st.name)


func _delete_stamp(i: int) -> void:
	var list := _user_stamps()
	if i < 0 or i >= list.size():
		return
	var gone: String = str(list[i].get("name", ""))
	list.remove_at(i)
	_write_stamps(list)
	_refresh_stamps()
	_say("Deleted the stamp \"%s\"" % gone)


func _refresh_file_list() -> void:
	_level_list.clear()
	_level_list.add_item("(open a level)")
	var files := _level_files()
	files.sort_custom(func(a: String, b: String) -> bool: return _list_order(a) < _list_order(b))
	for f in files:
		_level_list.add_item(friendly_name(f) + ("  [user]" if f.begins_with("user://") else ""))
		_level_list.set_item_metadata(_level_list.item_count - 1, f)
		if f == path:
			_level_list.select(_level_list.item_count - 1)


## A level file's name for people: "World 1-1  Meadow March", "Minigame: Paint Party: Wall Works",
## "Secret: The Vault", or the level's own title (the file name if it has none).
static func friendly_name(f: String) -> String:
	var data = JSON.parse_string(FileAccess.get_file_as_string(f))
	var title := str(data.get("name", "")) if data is Dictionary else ""
	if title == "":
		title = f.get_file().get_basename().capitalize()
	var i := Session.LEVELS.find("res://levels/" + f.get_file()) if f.get_base_dir().ends_with("levels") else -1
	if i >= 0:
		return "World %s  %s" % [Session.level_label(i), title]
	if f.get_file() == Session.SECRET_LEVEL.get_file():
		return "Secret: " + title
	if f.contains("/minigames/"):
		return title if title.begins_with("Battle: ") else "Minigame: " + title
	return title


## The list's order: the campaign in play order, the secret level, the Battle arenas and minigames,
## then anything else (your own levels) by name.
static func _list_order(f: String) -> String:
	var i := Session.LEVELS.find("res://levels/" + f.get_file()) if f.get_base_dir().ends_with("levels") else -1
	if i >= 0:
		return "0%04d" % i
	if f.get_file() == Session.SECRET_LEVEL.get_file():
		return "1"
	if f.contains("/minigames/"):
		return "2" + friendly_name(f)
	return "3" + friendly_name(f)


func _on_level_chosen(i: int) -> void:
	var p: Variant = _level_list.get_item_metadata(i)
	if p is String:
		_ask_discard(p)


func _ask_discard(target: String) -> void:
	_pending_open = target
	if dirty and target != "__world__":  # (to the Island tab the level just waits, unsaved changes and all)
		_confirm.popup_centered()
	else:
		_do_open(target)


func _do_open(target: String) -> void:
	match target:
		"__new__":
			_open_dict(Level.blank(120, 16, level.theme if level != null else "meadow"), "")
		"__new3d__":
			_open_dict(Level.blank_3d(level.theme if level != null else "meadow"), "")
			dirty = true
			_edit_section("main")
		"__lobby__", "__world__":
			if dirty:
				_autosave()
			if target == "__world__":  # (the level waits here for you, undo and all: the Island Editor's 3D tab opens it)
				Session.editor_stash = {"level": level.to_dict(), "path": path, "dirty": dirty, "undo": _undo.duplicate(),
					"redo": _redo.duplicate()}
				_left_with = Session.editor_stash
				Creator.go_to(self, "island")
			else:
				Loading.go("res://scenes/lobby.tscn")
		_:
			_open_path(target)
			if level != null and level.three_only():  # (a 3D-only level: straight into its 3D part)
				_edit_section(level.start_section)
				return
	_refresh_file_list()


func _save_as() -> void:
	var n := _file_edit.text.strip_edges().to_snake_case().validate_filename()
	if n == "":
		_say("Type a file name next to Save as")
		return
	var to := _save_dir() + n + ".json"
	var clash := EditorFiles.save_as_clash(path, to)
	if clash != "":
		_say(clash)
		return
	_save(to)


## Save: writes over the file that's open - or, with a new name typed in the box, renames it
## (and every map that pointed at the old name follows). Save as is for a separate copy.
func _save_pressed() -> void:
	if path == "":
		_save_as()
		return
	var note := [""]
	var to := EditorFiles.rename_target(path, _file_edit.text, func(m: String) -> void: note[0] = m)
	if to == "!":
		_say(note[0])
		return
	if to == "":
		_save(path)
		if note[0] != "":
			_say(note[0])
		return
	var old := path
	_save(to)
	if path == to:  # (written: the old one can go)
		_say(EditorFiles.finish_rename(old, to))
		_refresh_file_list()


## The bin button: deletes the open level's file for good (after asking), unless the campaign plays
## it or a map still uses it.
func _delete_pressed() -> void:
	var why := EditorFiles.cant_delete(path)
	if why != "":
		_say(why)
		return
	_delete_confirm.dialog_text = "Delete %s for good? This can't be undone." % path.get_file()
	_delete_confirm.popup_centered()


func _delete_now() -> void:
	var gone := path
	if not EditorFiles.delete(gone):
		_say("Could not delete %s" % gone)
		return
	dirty = false
	_open_dict(Level.blank(120, 16, level.theme if level != null else "meadow"), "")
	_refresh_file_list()
	_say("Deleted %s" % gone.get_file())


func _refresh_fields() -> void:
	if _file_edit != null and level != null:
		_file_edit.text = path.get_file().get_basename()


func _show_inspector() -> void:
	for c in _inspector.get_children():
		c.queue_free()
	EditorPanels.fit_inspector.call_deferred(_inspector, _px(INSPECTOR_W) - 30)  # (once it's filled)
	if selected < 0 or selected >= level.entity_defs.size():
		_level_panel()
		return
	var d: Dictionary = level.entity_defs[selected]
	var type := str(d.get("type", ""))
	var head := HBoxContainer.new()
	var pic := TextureRect.new()
	pic.texture = Catalog.palette_icon(type, level.theme)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(_px(44), _px(44))
	head.add_child(pic)
	var title := Hud.make_label(int(_px(26)), EditorStyle.accent(contrast))
	title.text = "%s  (%d, %d)" % [Catalog.display_name(type), int(d.get("x", 0)), int(d.get("y", 0))]
	head.add_child(title)
	_inspector.add_child(head)
	var help := _wrap_label(str(Catalog.TYPES.get(type, {}).get("help", "")), 16)
	_inspector.add_child(help)
	var defaults := Catalog.defaults(type)
	for key: String in defaults:
		_inspector.add_child(_lbl(key))
		_inspector.add_child(_prop_editor(d, key, d.get(key, defaults[key]), defaults[key]))
	if type == "warp" and str(d.get("to", "")) != "":
		_inspector.add_child(_btn("Go to where it leads", func() -> void:
			for e: Dictionary in level.entity_defs:
				if e.get("type") == "warp" and str(e.get("id", "")) == str(d.get("to", "")):
					cam.position = Level.anchor(Vector2i(int(e.x), int(e.y)))
					overlay.queue_redraw()))
	if type in ["level_door", "hub_pipe"] and str(d.get("level", d.get("to", ""))) != "" \
			and not str(d.get("to", "")).contains("/maps/"):
		var to := str(d.get("level", d.get("to", "")))
		_inspector.add_child(_btn("Open the level it leads to", func() -> void: _ask_discard(to),
			"Edit that level (save this one first)", "open"))
	if type == "portal3d":
		var sec := str(d.get("section", ""))
		if level.sections.has(sec):
			_inspector.add_child(_btn("Edit its 3D section", func() -> void: _edit_section(sec),
				"Open it in the Island Editor (its 2D level button comes back here)", "map"))
		_inspector.add_child(_btn("New 3D section", func() -> void: _edit_section("", d),
			"A small 3D area with a Start and an exit portal, saved in this level, and this portal leading into it", "new"))
	var row := HFlowContainer.new()
	row.add_child(_btn("Copy", _copy, "Ctrl+C", "copy"))
	row.add_child(_btn("Duplicate", _duplicate, "Ctrl+D", "duplicate"))
	row.add_child(_btn("Delete", _delete_selected, "Del", "delete"))
	_inspector.add_child(row)
	_inspector.add_child(_wrap_label("Arrow keys move it a cell at a time.", 15))


## A 3D section of this level in the Island Editor (it's saved inside this level's file): this level goes
## along with it (Session.section_edit, unsaved changes and all) and comes back with its "2D level" button.
## `id` "": a new one. `portal`: the portal to point at it (a new one).
func _edit_section(id: String, portal: Dictionary = {}) -> void:
	if id == "" or not level.sections.has(id):
		_snapshot()
		var n := 1
		while level.sections.has("s%d" % n):
			n += 1
		id = "s%d" % n
		level.sections[id] = Level.blank_section(level.theme, "%s 3D %d" % [level.title, n])
		if not portal.is_empty():
			portal["section"] = id
	Session.section_edit = {"level": level.to_dict(), "path": path, "dirty": dirty, "id": id, "undo": _undo.duplicate(),
		"redo": _redo.duplicate()}
	Creator.go_to(self, "island")


## The editors' shared tabs (EditorPanels.tabs): "3D" this level's 3D section (the selected portal's, else the
## first; with none, the 3D tab's list of 3D levels while this level waits here), "Island" the islands.
func _pick_tab(id: String) -> void:
	match id:
		"3d":
			_to_3d()
		"island":
			_ask_discard("__world__")


## The top bar's 3D button: straight into a 3D section of this level.
func _to_3d() -> void:
	if selected >= 0 and selected < level.entity_defs.size() and level.entity_defs[selected].get("type") == "portal3d" and level.sections.has(str(level.entity_defs[selected].get("section", ""))):
		_edit_section(str(level.entity_defs[selected].section))
		return
	if not level.sections.is_empty():
		_edit_section(level.sections.keys()[0])
		return
	# no 3D part: the 3D levels' list, with no section added (New 3D section in the Level panel, or a 3D Portal's,
	# adds one). The level waits here as it is, the way the Island tab leaves it.
	_do_open("__world__")
	Session.editor_stash["to_3d"] = true  # (the Island Editor opens its 3D tab: _take_3d_tab)


## The level panel's 3D sections: each to edit or delete, a new one, and where the level starts.
func _sections_panel() -> void:
	var head := Hud.make_label(int(_px(22)), EditorStyle.heading(contrast))
	head.text = "3D sections"
	_inspector.add_child(head)
	_inspector.add_child(_wrap_label("Parts of this level played in 3D, saved in its file. A 3D Portal (Secrets) leads into one; its exit portals lead back.", 15))
	for id: String in level.sections:
		var row := HFlowContainer.new()
		var name_l := Hud.make_label(int(_px(18)), EditorStyle.text_color(contrast))
		name_l.text = "%s  %s" % [id, str((level.sections[id] as Dictionary).get("name", ""))]
		row.add_child(name_l)
		row.add_child(_btn("Edit in 3D", func() -> void: _edit_section(id), "Open it in the Island Editor", "map"))
		row.add_child(_btn("Delete", func() -> void:
			_snapshot()
			level.sections.erase(id)
			if level.start_section == id:
				level.start_section = ""
			_show_inspector(), "Delete this 3D section (Undo brings it back)", "delete"))
		_inspector.add_child(row)
	_inspector.add_child(_btn("New 3D section", func() -> void: _edit_section(""), "A small 3D area with a Start and an exit portal", "new"))
	if not level.sections.is_empty():
		_inspector.add_child(_lbl("Level starts in"))
		var start := OptionButton.new()
		start.accessibility_name = "Level starts in"
		var keys: Array[String] = [""]
		start.add_item("2D (its spawn)")
		for id: String in level.sections:
			keys.append(id)
			start.add_item("3D section " + id)
		start.select(maxi(keys.find(level.start_section), 0))
		start.item_selected.connect(func(k: int) -> void:
			_snapshot()
			level.start_section = keys[k])
		_inspector.add_child(start)


## What you can do with the Area selection.
func _area_panel() -> void:
	var title := Hud.make_label(int(_px(24)), EditorStyle.heading(contrast))
	title.text = "Area  %d x %d" % [area.size.x, area.size.y]
	_inspector.add_child(title)
	var row := HFlowContainer.new()
	row.add_child(_btn("Copy", _copy, "Ctrl+C", "copy"))
	row.add_child(_btn("Cut", _cut, "Ctrl+X", "cut"))
	row.add_child(_btn("Duplicate", _duplicate, "Ctrl+D: copy it right next to itself", "duplicate"))
	row.add_child(_btn("Clear", _clear_area, "Del: empty the tiles and remove the things", "delete"))
	if _is_tile_tool() and tool != ".":
		row.add_child(_btn("Fill with %s" % _tool_name(tool), _fill_area.bind(tool), "Fill the whole area with the current tile", "fill"))
	row.add_child(_btn("Deselect", func() -> void:
		area = Rect2i()
		_show_inspector()
		overlay.queue_redraw(), "Esc", "close"))
	_inspector.add_child(row)
	var stamp_row := HBoxContainer.new()
	_stamp_name = _line("stamp name", _px(150))
	_stamp_name.accessibility_name = "Name for the new stamp"
	stamp_row.add_child(_stamp_name)
	stamp_row.add_child(_btn("Save as stamp", _save_stamp, "Keep this Area in the palette's Stamps, to drop in anywhere", "stamp"))
	_inspector.add_child(stamp_row)
	_inspector.add_child(HSeparator.new())


## Level properties, then the problems list (click one to jump to it).
func _level_panel() -> void:
	if area.size != Vector2i.ZERO:
		_area_panel()
	if tool in ["?", "H"]:
		_block_item_panel()
	var title := Hud.make_label(int(_px(26)), EditorStyle.accent(contrast))
	title.text = "Level"
	_inspector.add_child(title)
	_inspector.add_child(_lbl("Name"))
	var name_edit := _line("", _px(INSPECTOR_W) - 30)
	name_edit.text = level.title
	name_edit.accessibility_name = "Level name"
	name_edit.text_changed.connect(func(t: String) -> void:
		_text_undo_step()
		level.title = t
		dirty = true)
	name_edit.focus_exited.connect(func() -> void: _text_snap = false)
	_inspector.add_child(name_edit)

	_inspector.add_child(_lbl("Theme"))
	var theme_opt := OptionButton.new()
	theme_opt.accessibility_name = "Theme"
	for t in Art.THEMES:  # (each world's look: its sky, trees and log pipes, portal colour - WorldTrees)
		theme_opt.add_icon_item(WorldTrees.theme_icon(t), WorldTrees.theme_label(t))
	theme_opt.fit_to_longest_item = false
	theme_opt.clip_text = true
	theme_opt.tooltip_text = "The world's look: its sky, scenery, trees and log pipes, portals' colour, music"
	theme_opt.select(maxi(0, Art.THEMES.find(level.theme)))
	theme_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		level.set_theme(Art.THEMES[i])
		_apply_backdrop()
		_refresh_previews()
		_rebuild_palette_icons())
	_inspector.add_child(theme_opt)

	_inspector.add_child(_lbl("Music"))
	var music_opt := OptionButton.new()
	music_opt.accessibility_name = "Music"
	music_opt.add_item("(the theme's own)")
	var tracks := music_tracks()
	for t in tracks:
		music_opt.add_item(t)
	music_opt.select(tracks.find(level.music) + 1)
	music_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		level.music = "" if i == 0 else tracks[i - 1])
	_inspector.add_child(music_opt)

	_inspector.add_child(_lbl("Size (width x height)"))
	var size_row := HBoxContainer.new()
	var w_spin := _spin(20, 1000)
	var h_spin := _spin(12, 200)
	w_spin.value = level.width
	h_spin.value = level.height
	size_row.add_child(w_spin)
	size_row.add_child(h_spin)
	size_row.add_child(_btn("Resize", func() -> void:
		_snapshot()
		level.resize(int(w_spin.value), int(h_spin.value))
		_refresh_previews()
		_mm_dirty = true
		_show_inspector()))
	_inspector.add_child(size_row)

	_inspector.add_child(_lbl("Minigame (versus rules)"))
	var mg_row := HBoxContainer.new()
	var mg_opt := OptionButton.new()
	for m in MINIGAME_MODES:
		mg_opt.add_item("off - a normal level" if m == "" else str(Minigame.TITLES[m]))
	mg_opt.select(maxi(0, MINIGAME_MODES.find(str(level.minigame.get("mode", "")))))
	var time_spin := _spin(10, 600)
	time_spin.value = float(level.minigame.get("time", 60))
	time_spin.suffix = "s"
	mg_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		level.minigame = {} if i == 0 else {"mode": MINIGAME_MODES[i], "time": int(time_spin.value)}
		_show_inspector())
	time_spin.value_changed.connect(func(v: float) -> void:
		if not level.minigame.is_empty():
			level.minigame["time"] = int(v)
			dirty = true)
	mg_row.add_child(mg_opt)
	mg_row.add_child(time_spin)
	_inspector.add_child(mg_row)

	_problems = EditorCheck.run(level)
	var errors := _problems.filter(func(p: Dictionary) -> bool: return p.error).size()
	var head := Hud.make_label(int(_px(22)), Color(1.0, 0.55, 0.5) if errors > 0 else Color(0.6, 1.0, 0.6))
	head.text = "Problems: %d" % _problems.size() if not _problems.is_empty() else "No problems found"
	EditorStyle.announce(head)
	_inspector.add_child(head)
	for p: Dictionary in _problems:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = str(p.text)
		b.icon = EditorStyle.icon("error" if p.error else "warn")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(_px(INSPECTOR_W) - 30, 0)
		b.accessibility_name = ("Error: " if p.error else "Warning: ") + str(p.text)
		var pc := Color(1.0, 0.6, 0.55) if p.error else Color(1.0, 0.9, 0.55)
		if contrast:
			pc = Color(1, 1, 1)
		b.add_theme_color_override("font_color", pc)
		b.add_theme_color_override("icon_normal_color", pc)
		var cell: Vector2i = p.cell
		b.pressed.connect(func() -> void:
			cam.position = Level.cell_rect(cell).get_center()
			hover = cell
			overlay.queue_redraw())
		_inspector.add_child(b)
	_sections_panel()
	_inspector.add_child(_btn("Check again", _show_inspector, "Run the checker again", "check"))
	_inspector.add_child(_wrap_label("F1 shows every control. Click empty space with Select to come back here.", 15))


## A 2D hub's door's choices for `key` ([values, labels]; empty: a plain field): the levels, minigames,
## islands and house kinds there are.
func _hub_choices(type: String, key: String) -> Array:
	if type == "island_prop" and key == "kind":  # (the islands' props)
		var ks: Array[String] = []
		ks.assign(MapData.PROP_TYPES)
		var ls: Array[String] = []
		for k in ks:
			ls.append(k.capitalize())
		return [ks, ls]
	if not type in World.HUB_DOORS:
		return []
	var we = load(WORLD_EDITOR_GD)
	var vals: Array[String] = []
	var labels: Array[String] = []
	match key:
		"level", "needs":
			vals.append("")
			labels.append("(none)" if key == "level" else "(nothing: open from the start)")
			for f: String in we.level_files():
				if f != path:
					vals.append(f)
					labels.append("%s  (%s)" % [_title_of(f), f.get_file()])
		"game":
			for g: String in we.minigame_names():
				vals.append(g)
				labels.append(g.replace("_", " ").capitalize())
		"kind":
			for k: String in ["items", "slots", "lives", "shop", "powers"]:
				vals.append(k)
				labels.append(str(MapBuilder.HOUSE_NAMES.get(k, "Power-up House (a power-up each, there and then)")))
		"to":
			vals.append("")
			labels.append("(nowhere yet)")
			for f: String in we.map_files():
				var m := MapData.load_file(f)
				vals.append(f)
				labels.append("Island: %s  (%s)" % [m.name if m != null else "?", f.get_file()])
			for f: String in we.level_files():
				if f != path:
					vals.append(f)
					labels.append("Hub level: %s  (%s)" % [_title_of(f), f.get_file()])
		_:
			return []
	return [vals, labels]


static func _title_of(file: String) -> String:
	var data = Content.json(file)
	return str(data.get("name", file.get_file().get_basename())) if data is Dictionary else file.get_file().get_basename()


func _choice_picker(d: Dictionary, key: String, value: String, vals: Array[String], labels: Array[String]) -> Control:
	var opt := OptionButton.new()
	opt.accessibility_name = key
	for l in labels:
		opt.add_item(l)
	var at := vals.find(value)
	if at < 0 and value != "":
		vals.append(value)
		opt.add_item(value.get_file() + " (missing)")
		at = vals.size() - 1
	opt.select(maxi(at, 0))
	opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		d[key] = vals[i]
		_refresh_previews()
		_show_inspector())
	return opt


func _prop_editor(d: Dictionary, key: String, value: Variant, default: Variant) -> Control:
	var hub := _hub_choices(str(d.get("type", "")), key)
	if not hub.is_empty():
		return _choice_picker(d, key, str(value), hub[0], hub[1])
	if d.get("type") == "captive" and key == "sprout":
		return _sprout_picker(d, int(value))
	if d.get("type") == "portal3d" and key in ["section", "look"]:
		var opt := OptionButton.new()
		opt.accessibility_name = key
		var choices: Array[String] = ["portal", "pipe"] if key == "look" else [""]
		if key == "section":
			for id: String in level.sections:
				choices.append(id)
		for c in choices:
			opt.add_item("(none)" if c == "" else (("%s  %s" % [c, str((level.sections[c] as Dictionary).get("name", ""))]) if key == "section" else c))
		var at := choices.find(str(value))
		if at < 0 and str(value) != "":
			choices.append(str(value))
			opt.add_item(str(value).get_file() + " (missing)")
			at = choices.size() - 1
		opt.select(maxi(at, 0))
		opt.item_selected.connect(func(i: int) -> void:
			_snapshot()
			d[key] = choices[i]
			_refresh_previews()
			_show_inspector())
		return opt
	if d.get("type") == "warp" and key == "to":
		var opt := OptionButton.new()
		opt.accessibility_name = key
		opt.add_item("(exit only)")
		var ids: Array[String] = []
		for e: Dictionary in level.entity_defs:
			if e.get("type") == "warp" and e != d:
				ids.append(str(e.get("id", "")))
		for id in ids:
			opt.add_item("warp " + id)
		opt.select(ids.find(str(value)) + 1)
		opt.item_selected.connect(func(i: int) -> void:
			_snapshot()
			d[key] = "" if i == 0 else ids[i - 1]
			_show_inspector())
		return opt
	match typeof(default):
		TYPE_BOOL:
			var cb := CheckBox.new()
			cb.button_pressed = bool(value)
			cb.text = key
			cb.accessibility_name = key
			cb.toggled.connect(func(on: bool) -> void:
				_snapshot()
				d[key] = on
				_refresh_previews())
			return cb
		TYPE_INT, TYPE_FLOAT:
			var sp := SpinBox.new()
			sp.min_value = -100000
			sp.max_value = 100000
			sp.step = 1.0 if typeof(default) == TYPE_INT else 0.1
			sp.value = float(value)
			sp.accessibility_name = key
			sp.value_changed.connect(func(v: float) -> void:
				_snapshot()
				d[key] = int(v) if typeof(default) == TYPE_INT else v
				_refresh_previews())
			return sp
		TYPE_ARRAY:
			var te := TextEdit.new()
			te.custom_minimum_size = Vector2(_px(INSPECTOR_W) - 30, _px(140))
			te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			te.text = "\n".join(PackedStringArray((value as Array).map(func(x: Variant) -> String: return str(x))))
			te.accessibility_name = key + " (one per line)"
			te.text_changed.connect(func() -> void:
				_text_undo_step()
				d[key] = Array(te.text.split("\n", false))
				dirty = true)
			te.focus_exited.connect(func() -> void: _text_snap = false)
			return te
	var le := LineEdit.new()
	le.text = str(value)
	le.accessibility_name = key
	le.text_changed.connect(func(t: String) -> void:
		_text_undo_step()
		d[key] = t
		dirty = true
		_refresh_previews())
	le.focus_exited.connect(func() -> void: _text_snap = false)
	return le


## Painting ? blocks: what they hold. "(the usual)" gives the theme's cycle of power-ups; any other is that one,
## every time. Painting over a ? block gives it the new pick; the eyedropper takes a block's.
func _block_item_panel() -> void:
	var title := Hud.make_label(int(_px(24)), EditorStyle.accent(contrast))
	title.text = "? blocks you paint hold"
	_inspector.add_child(title)
	_inspector.add_child(EditorStyle.block_item_picker(level.paint_item, func(kind: String) -> void:
		level.paint_item = kind
		_say("? blocks you paint now hold: %s" % (World.POWER_NAMES.get(kind, kind) if kind != "" else "the usual power-ups"))))
	_inspector.add_child(_wrap_label("Paint over a ? block to change what it holds. Alt + click one to take its pick.", 15))


## A caged sprout's "sprout": which one is inside, by name and picture (the ones cages hold).
func _sprout_picker(d: Dictionary, value: int) -> Control:
	var opt := OptionButton.new()
	opt.accessibility_name = "sprout"
	opt.add_item("(picked by where it stands)")
	for v in Followers.CAGE_VARIANTS:
		opt.add_icon_item(Art.icon("sprout_v%d" % v), Followers.NAMES[v])
	opt.select(value + 1 if value >= 0 and value < Followers.CAGE_VARIANTS else 0)
	opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		if i == 0:
			d.erase("sprout")
		else:
			d["sprout"] = i - 1
		_refresh_previews()
		_show_inspector())
	return opt


## Typing into a field: the first change makes one undo step (before it lands),
## the rest of that edit joins it. Leaving the field starts a new one.
func _text_undo_step() -> void:
	if not _text_snap:
		_text_snap = true
		_snapshot()


func _say(t: String) -> void:
	if _status != null:
		_status.text = t


## An icon-only button (the tooltip names it, for screen readers too).
func _ib(icon_name: String, tip: String, cb: Callable) -> Button:
	return EditorStyle.button("", icon_name, cb, tip, ui_scale)


## A button with an icon and text.
func _tb(text: String, icon_name: String, cb: Callable, tip := "") -> Button:
	return EditorStyle.button(text, icon_name, cb, tip, ui_scale)


## A top-bar switch (grid, links, things, jump guide) that stays in step with its key.
func _toggle_btn(key: String, icon_name: String, tip: String, on: bool) -> Button:
	var b := EditorStyle.button("", icon_name, Callable(), tip, ui_scale, true)
	b.set_pressed_no_signal(on)
	b.toggled.connect(func(_on: bool) -> void: _toggle(key))
	_toggles[key] = b
	return b


func _btn(text: String, cb: Callable, tip := "", icon_name := "") -> Button:
	return EditorStyle.button(text, icon_name, cb, tip, ui_scale)


func _toggle(what: String) -> void:
	match what:
		"grid": show_grid = not show_grid
		"links": show_links = not show_links
		"things": show_things = not show_things
		"jump": show_jump = not show_jump
	var on: bool = {"grid": show_grid, "links": show_links, "things": show_things, "jump": show_jump}[what]
	var b: Button = _toggles.get(what)
	if b != null and is_instance_valid(b):
		b.set_pressed_no_signal(on)
	if previews != null:
		previews.visible = show_things
	_say("%s %s" % [TOGGLE_NAMES[what], "on" if on else "off"])
	overlay.queue_redraw()


func _toggle_contrast() -> void:
	contrast = not contrast
	Session.set_setting("editor_contrast", contrast)
	_rebuild_ui()
	_say("High contrast " + ("on" if contrast else "off"))


## Clicking the level (or picking from the palette) takes the keyboard back from
## any text field, so WASD pans again instead of typing into the search box.
func _unfocus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


## WASD always pans; the arrow keys too unless they're nudging a selected thing.
## (Read from the keys themselves: the ui_* actions also listen to pads, which
## drive the cursor here, and used to cancel the arrows out while one was plugged in.)
static func _pan_keys(arrows: bool) -> Vector2:
	var v := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if arrows:
		v += Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
			float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	return v


## A palette key as words: "#" -> "Ground", "e:walker" -> "walker".
func _tool_name(k: String) -> String:
	if k.begins_with("e:"):
		return Catalog.display_name(k.substr(2))
	match k:
		"select": return "Select"
		"spawn": return "Start"
		".": return "Eraser"
	for row in Catalog.TILES:
		if row[0] == k:
			return str(row[1]).get_slice(" (", 0)
	return k


static func _lbl(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _wrap_label(text: String, size: int) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(_px(INSPECTOR_W) - 30, 0)
	l.add_theme_font_size_override("font_size", int(_px(size)))
	l.text = text
	return l


static func _sep() -> VSeparator:
	return VSeparator.new()


static func _line(placeholder: String, w: float) -> LineEdit:
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.custom_minimum_size = Vector2(w, 0)
	e.focus_mode = Control.FOCUS_CLICK
	e.select_all_on_focus = true
	e.selecting_enabled = false
	e.context_menu_enabled = false
	e.text_submitted.connect(func(_t: String) -> void: e.release_focus())
	return e


static func _spin(lo: int, hi: int) -> SpinBox:
	var s := SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.custom_minimum_size = Vector2(90, 0)
	return s


## A palette section: two columns of icon + name buttons (like the World Editor's).
func _grid_of(items: Array, tiles: bool) -> GridContainer:
	var g := GridContainer.new()
	g.columns = _pal_cols
	g.add_theme_constant_override("h_separation", int(_px(4)))
	g.add_theme_constant_override("v_separation", int(_px(4)))
	for it in items:
		var key: String = it if tiles else "e:" + str(it)
		var icon: Texture2D = null
		var tip := ""
		var words := ""
		if tiles:
			icon = _tile_icon(it)
			for row in Catalog.TILES:
				if row[0] == it:
					tip = "%s  [%s]" % [row[1], it]
			words = "terrain tile block"
		else:
			icon = Catalog.palette_icon(it, level.theme if level != null else "meadow")
			tip = "%s: %s" % [Catalog.display_name(it), Catalog.TYPES[it].get("help", "")]
			words = GROUP_WORDS.get(Catalog.TYPES[it].group, str(Catalog.TYPES[it].group).to_lower())
		var b := _tool_button(key, _tool_name(key), icon, tip, true)
		_palette_text[key] += " " + words
		g.add_child(b)
	return g


## Theme changed: tile and entity icons follow it.
func _rebuild_palette_icons() -> void:
	for k: String in _palette_buttons:
		var b: Button = _palette_buttons[k]
		if k.length() == 1 and k != ".":
			b.icon = _tile_icon(k)
		elif k.begins_with("e:"):
			b.icon = Catalog.palette_icon(k.substr(2), level.theme)
	_refresh_recent()


func _tile_icon(c: String) -> Texture2D:
	var theme := level.theme if level != null else "meadow"
	match c:
		"#": return Art.tile_texture(theme, "ground_14")
		"%": return Art.tile_texture(theme, "alt_14")
		"=": return Art.tile_texture(theme, "ledge_S")
		"-": return Art.tile_texture(theme, "half_S")
		"/": return Art.tile_texture(theme, "slope_r")
		"\\": return Art.tile_texture(theme, "slope_l")
		"^": return Art.tile_texture(theme, "spikes")
		"~": return Art.tile_texture(theme, "liquid_top_0")
		"w": return Art.tile_texture(theme, "water_top_0")
		"p": return Art.tile_texture(theme, "pipe_TL")
		"B": return Art.tile_texture(theme, "brick")
		"?": return Art.tile_texture(theme, "question_0")
		"H": return DrawnIcons.texture("hidden")  # (the real one's invisible: its outline)
		"C": return Art.tile_texture(theme, "brick")
		"I": return Art.tile_texture(theme, "ice")
		"N": return Art.tile_texture(theme, "bounce")
		"<": return Art.tile_texture(theme, "conveyor_l_0")
		">": return Art.tile_texture(theme, "conveyor_r_0")
		"X": return Art.tile_texture(theme, "crumble_0")
		"|": return Art.tile_texture(theme, "ladder")
		"o": return Catalog.palette_icon("coin", theme)
		".": return EditorStyle.icon("eraser")
	return null


func _tool_button(key: String, text: String, icon: Texture2D, tip := "", wide := false) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.icon = icon
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
	if wide:  # a palette entry: icon and name, its share of the panel (EditorPanels: the same in both editors)
		EditorPanels.palette_button(b, _px(PANEL_W), ui_scale, _pal_cols)
	elif text == "":
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 0)
		b.custom_minimum_size = Vector2(_px(62), _px(62))
	else:
		b.custom_minimum_size = Vector2(0, _px(40))
	b.tooltip_text = tip if tip != "" else text
	b.accessibility_name = text if text != "" else _tool_name(key)
	b.accessibility_description = tip
	b.pressed.connect(func() -> void: _set_tool(key))
	_palette_buttons[key] = b
	_palette_text[key] = ("%s %s %s" % [key, text, tip]).to_lower()
	return b


# ============================================================================

## Grid, spawn marker, entity outlines, link lines, mover paths, arena / room
## boxes, brush / line / rect / area previews, the paste ghost, the cursor.
class Overlay extends Node2D:
	const CHANNEL_COLORS := [Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 1.0), Color(1.0, 0.5, 0.8), Color(0.6, 1.0, 0.5),
		Color(1.0, 0.6, 0.3), Color(0.75, 0.6, 1.0), Color(0.95, 0.95, 0.95), Color(0.5, 0.7, 1.0)]
	var editor

	func _ready() -> void:
		z_index = 60

	func _draw() -> void:
		var lvl: Level = editor.level
		if lvl == null:
			return
		var cam: Camera2D = editor.cam
		var half := get_viewport_rect().size * 0.5 / cam.zoom.x
		var view := Rect2(cam.position - half, half * 2.0)
		var font := ThemeDB.fallback_font
		var T := 64.0
		var thin := 1.0 / cam.zoom.x
		if editor.show_grid:
			var x0 := maxi(0, floori(view.position.x / T))
			var x1 := mini(lvl.width, ceili(view.end.x / T))
			var y0 := maxi(0, floori(view.position.y / T))
			var y1 := mini(lvl.height, ceili(view.end.y / T))
			var gc := Color(1, 1, 1, 0.22 if editor.contrast else 0.12)
			for x in range(x0, x1 + 1):
				draw_line(Vector2(x * T, y0 * T), Vector2(x * T, y1 * T), gc, thin)
			for y in range(y0, y1 + 1):
				draw_line(Vector2(x0 * T, y * T), Vector2(x1 * T, y * T), gc, thin)
		draw_rect(Rect2(0, 0, lvl.width * T, lvl.height * T), Color(1, 1, 1, 0.5), false, 3.0)
		# what filled ? blocks hold: their power-up's picture in the corner
		for c: Vector2i in lvl.block_items:
			if lvl.ch_str(c.x, c.y) in ["?", "H"] and view.has_point(Vector2((c.x + 0.5) * T, (c.y + 0.5) * T)):
				var icon := PowerLooks.icon(str(lvl.block_items[c]))
				if icon != null:
					draw_texture_rect(icon, Rect2(c.x * T + T * 0.45, c.y * T - T * 0.1, T * 0.6, T * 0.6), false)
		# start marker
		var sp := lvl.spawn
		draw_rect(Rect2(sp.x - 30, sp.y - 64, 60, 64), Color(0.3, 1.0, 0.4, 0.35))
		draw_string(font, Vector2(sp.x - 26, sp.y - 70), "START", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.5, 1, 0.6))
		if editor.show_links and editor.show_things:
			_draw_links(lvl, font)
		# entities
		for i in (lvl.entity_defs.size() if editor.show_things else 0):
			var d: Dictionary = lvl.entity_defs[i]
			var fp: Rect2i = editor.footprint(d)
			var r := Rect2(fp.position.x * T, fp.position.y * T, fp.size.x * T, fp.size.y * T)
			var sel: bool = i == editor.selected
			draw_rect(r, Color(1, 0.9, 0.2) if sel else Color(1, 1, 1, 0.25), false, 3.0 if sel else 1.5)
			var type := str(d.get("type", ""))
			if d.has("channel") and int(d.channel) > 0:
				draw_string(font, r.position + Vector2(2, 18), "ch%d" % int(d.channel), HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
					CHANNEL_COLORS[int(d.channel) % CHANNEL_COLORS.size()])
			if type == "mover":
				var w := maxi(1, int(d.get("w", 3)))
				var origin := Vector2(int(d.x) * T + w * T * 0.5, int(d.y) * T + 12)
				var pts := preload("res://scripts/entities/mover.gd").parse_path(str(d.get("path", "")))
				var prev := origin + pts[0]
				for p in pts:
					var at := origin + p
					draw_line(prev, at, Color(0.7, 0.6, 1.0, 0.9), 3.0)
					draw_rect(Rect2(at - Vector2(w * T * 0.5, 12), Vector2(w * T, 24)), Color(0.7, 0.6, 1.0, 0.35), false, 2.0)
					prev = at
			elif type == "arena":
				var aw := int(d.get("w", 22))
				var ah := int(d.get("h", 11))
				var ar := Rect2(int(d.x) * T, (int(d.y) - ah + 1) * T, aw * T, ah * T)
				draw_rect(ar, Color(1.0, 0.3, 0.3, 0.12))
				draw_rect(ar, Color(1.0, 0.4, 0.4, 0.8), false, 3.0)
				draw_string(font, ar.position + Vector2(8, 26), "BOSS ARENA ch%d" % int(d.get("channel", 9)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.6, 0.6))
			elif type == "room":
				var rr := Level.room_rect(d)
				draw_rect(rr, Color(1.0, 0.85, 0.3, 0.10))
				draw_rect(rr, Color(1.0, 0.85, 0.3, 0.8), false, 3.0)
				draw_string(font, rr.position + Vector2(8, 26), "BONUS ROOM", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 0.9, 0.5))
			elif type == "hub_place":  # (a named place: its box and its name)
				var pw := clampi(int(d.get("w", 20)), 1, 400)
				var ph := clampi(int(d.get("h", 12)), 1, 200)
				var pr := Rect2(int(d.x) * T, (int(d.y) - ph + 1) * T, pw * T, ph * T)
				draw_rect(pr, Color(0.55, 0.8, 1.0, 0.08))
				draw_rect(pr, Color(0.55, 0.8, 1.0, 0.7), false, 2.0)
				draw_string(font, pr.position + Vector2(8, 26), "PLACE: %s" % str(d.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.7, 0.9, 1.0))
			elif type == "hill":
				var w := clampi(int(d.get("w", 5)), 1, 60)
				var h := clampi(int(d.get("h", 4)), 1, 30)
				var hr := Rect2(int(d.x) * T, (int(d.y) - h + 1) * T, w * T, h * T)
				draw_rect(hr, Color(1.0, 0.85, 0.2, 0.15))
				draw_rect(hr, Color(1.0, 0.85, 0.3, 0.8), false, 2.0)
				draw_string(font, hr.position + Vector2(6, 22), "HILL", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.9, 0.5))
			elif type == "warp":
				var label := "warp %s" % str(d.get("id", ""))
				if str(d.get("to", "")) != "":
					label += " > " + str(d.get("to", ""))
				draw_rect(r, Color(0.3, 1.0, 0.6, 0.18))
				draw_string(font, r.position + Vector2(4, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.5, 1, 0.7))
			elif type == "fan":
				var fw := clampi(int(d.get("w", 2)), 1, 12)
				var fh := clampi(int(d.get("h", 6)), 1, 30)
				var fr := Rect2(int(d.x) * T, (int(d.y) - fh + 1) * T, fw * T, fh * T)
				draw_rect(fr, Color(0.6, 0.9, 1.0, 0.1))
				draw_rect(fr, Color(0.6, 0.9, 1.0, 0.6), false, 2.0)
				draw_string(font, fr.position + Vector2(6, 22), "WIND", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.7, 0.95, 1.0))
			elif type == "saw":
				var origin := Level.cell_rect(Vector2i(int(d.x), int(d.y))).get_center()
				var pts := preload("res://scripts/entities/mover.gd").parse_path(str(d.get("path", "")))
				var prev := origin + pts[0]
				for p in pts:
					draw_line(prev, origin + p, Color(1.0, 0.45, 0.4, 0.9), 3.0)
					draw_circle(origin + p, 23.0, Color(1.0, 0.45, 0.4, 0.22))
					prev = origin + p
			elif type in ["helper"]:
				var rad := float(d.get("radius", 3)) * T
				draw_arc(Level.anchor(Vector2i(int(d.x), int(d.y))), rad, 0, TAU, 48, Color(1, 0.8, 0.3, 0.5), 2.0)
			elif type == "jelly":
				var span := float(d.get("range", 2)) * T
				var c := Level.anchor(Vector2i(int(d.x), int(d.y))) + Vector2(0, -27)
				draw_line(c, c - Vector2(0, span), Color(1, 0.6, 0.9, 0.5), 2.0)
			elif type == "spider":
				var c := Level.anchor(Vector2i(int(d.x), int(d.y)))
				for k in range(0, 8, 2):
					draw_line(c + Vector2(0, k * T * 0.5), c + Vector2(0, (k + 1) * T * 0.5), Color(1, 1, 1, 0.3), 2.0)
			elif type == "flyer":
				var span := float(d.get("range", 3)) * T
				var c := Level.anchor(Vector2i(int(d.x), int(d.y))) + Vector2(0, -16)
				if bool(d.get("vertical", false)):
					draw_line(c - Vector2(0, span * 0.5), c + Vector2(0, span * 0.5), Color(1, 1, 1, 0.4), 2.0)
				else:
					draw_line(c - Vector2(span * 0.5, 0), c + Vector2(span * 0.5, 0), Color(1, 1, 1, 0.4), 2.0)
		_draw_tool_preview(lvl, T)
		if editor.show_jump and not editor.pasting:
			_draw_jump(editor.hover, T)
		if editor.share != null and editor.share.on:  # the others editing with you, where they are
			editor.share.draw_cursors(self, func(c: Vector2i) -> Rect2: return Rect2(Vector2(c) * T, Vector2(T, T)), font,
				int(clampf(18.0 / cam.zoom.x, 14.0, 60.0)))

	## Where a running jump from the cursor's cell can reach, both ways: a single
	## jump (gold) and one with the double jump at the top (cyan). Ignores walls.
	func _draw_jump(h: Vector2i, T: float) -> void:
		var start := Level.anchor(h)
		for dir: float in [-1.0, 1.0]:
			for twice: bool in [false, true]:
				var pts := PackedVector2Array()
				var p := start
				var v := Vector2(dir * Tuning.RUN_SPEED, Tuning.JUMP_VELOCITY)
				var used := false
				for i in 240:
					pts.append(p)
					v.y = minf(v.y + Tuning.GRAVITY / 60.0, Tuning.MAX_FALL)
					if twice and not used and v.y >= 0.0:
						v.y = Tuning.JUMP_VELOCITY
						used = true
					p += v / 60.0
					if p.y > start.y + T * 3.0:
						break
				var col := Color(0.4, 1.0, 1.0, 0.9) if twice else Color(1.0, 0.88, 0.3, 0.95)
				for i in range(0, pts.size() - 1, 2):
					draw_line(pts[i], pts[i + 1], col, 4.0)
		draw_circle(start, 7.0, Color(1, 1, 1, 0.9))
		var rise := Tuning.JUMP_VELOCITY * Tuning.JUMP_VELOCITY / (2.0 * Tuning.GRAVITY)
		var label := "jump %.1f tiles up, double jump %.1f" % [rise / T, rise * 2.0 / T]
		var at := start + Vector2(-140, -rise * 2.0 - 30.0)
		draw_string_outline(ThemeDB.fallback_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, 6, Color(0, 0, 0, 0.8))
		draw_string(ThemeDB.fallback_font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 1, 1))

	## Who powers what (same channel), and where each warp leads.
	func _draw_links(lvl: Level, font: Font) -> void:
		var by_ch: Dictionary = {}
		for d: Dictionary in lvl.entity_defs:
			var t: String = d.get("type", "")
			if not d.has("channel") or int(d.channel) <= 0:
				continue
			var ch := int(d.channel)
			if not by_ch.has(ch):
				by_ch[ch] = {"src": [], "dst": []}
			var at := Level.anchor(Vector2i(int(d.x), int(d.y))) + Vector2(0, -32)
			by_ch[ch]["src" if t in EditorCheck.SOURCES else "dst"].append(at)
		for ch: int in by_ch:
			var col: Color = CHANNEL_COLORS[ch % CHANNEL_COLORS.size()]
			col.a = 0.75
			for a: Vector2 in by_ch[ch].src:
				for b: Vector2 in by_ch[ch].dst:
					_dashed(a, b, col)
		var warps: Dictionary = {}
		for d: Dictionary in lvl.entity_defs:
			if d.get("type") == "warp":
				warps[str(d.get("id", ""))] = Vector2((int(d.x) + 1) * 64.0, int(d.y) * 64.0)
		for d: Dictionary in lvl.entity_defs:
			if d.get("type") == "warp" and warps.has(str(d.get("to", ""))):
				var a: Vector2 = warps[str(d.get("id", ""))]
				var b: Vector2 = warps[str(d.to)]
				var mid := (a + b) * 0.5 + Vector2(0, -minf(a.distance_to(b) * 0.25, 600.0))
				var pts := PackedVector2Array()
				for i in 25:
					var t := i / 24.0
					pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
				draw_polyline(pts, Color(0.4, 1.0, 0.6, 0.8), 3.0)
				draw_circle(b, 8.0, Color(0.4, 1.0, 0.6, 0.9))

	func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
		var n := maxi(1, int(a.distance_to(b) / 24.0))
		for i in range(0, n, 2):
			draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(mini(i + 1, n)) / n), col, 3.0)

	func _draw_tool_preview(lvl: Level, T: float) -> void:
		var h: Vector2i = editor.hover
		# area selection
		var ar: Rect2i = editor.area
		if ar.size != Vector2i.ZERO:
			var r := Rect2(Vector2(ar.position) * T, Vector2(ar.size) * T)
			draw_rect(r, Color(0.4, 0.8, 1.0, 0.12))
			draw_rect(r, Color(0.5, 0.85, 1.0, 0.9), false, 3.0)
		# paste ghost
		if editor.pasting and not editor.clipboard.is_empty():
			var cb: Dictionary = editor.clipboard
			var rows: Array = cb.rows
			for y in rows.size():
				var row: String = rows[y]
				for x in row.length():
					if row[x] != ".":
						var col: Color = EditorMinimap.COLORS.get(row[x], Color(1, 1, 1))
						col.a = 0.5
						draw_rect(Rect2(Vector2(h + Vector2i(x, y)) * T, Vector2(T, T)), col)
			for d: Dictionary in cb.ents:
				var at := Level.cell_rect(h + Vector2i(int(d.x), int(d.y)))
				draw_rect(at.grow(-12), Color(1, 0.4, 0.4, 0.6), false, 3.0)
			draw_rect(Rect2(Vector2(h) * T, Vector2(int(cb.w), int(cb.h)) * T), Color(1, 1, 1, 0.8), false, 2.0)
			return
		var cells: Array[Vector2i] = []
		var rs: Vector2i = editor._rect_start
		var ls: Vector2i = editor._line_start
		if rs.x >= 0 and editor._rect_hollow:
			cells = editor.box_cells(rs, h)
		elif rs.x >= 0:
			var a := Vector2(mini(rs.x, h.x), mini(rs.y, h.y)) * T
			var b := Vector2(maxi(rs.x, h.x) + 1, maxi(rs.y, h.y) + 1) * T
			draw_rect(Rect2(a, b - a), Color(1, 1, 0.4, 0.25))
		elif ls.x >= 0:
			for c in editor.line_cells(ls, h):
				cells.append_array(editor.brush_cells(c))
		elif editor._is_tile_tool() and editor.mode == "brush":
			cells = editor.brush_cells(h)
		for c in cells:
			draw_rect(Rect2(Vector2(c) * T, Vector2(T, T)), Color(1, 1, 0.4, 0.22))
		var w := 4.0 if editor._pad_cursor else 2.0
		draw_rect(Rect2(h.x * T, h.y * T, T, T), Color(1, 1, 0.5, 0.9), false, w)
