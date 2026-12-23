extends Node2D

## In-game World Editor: build the 2.5D world maps (maps/*.json) the map scene
## plays, with mouse + keyboard or a gamepad. F1 shows every control.
##
## Same layout as the level editor: what to place and how (modes) on the left,
## the inspector on the right (the selected node or prop; with nothing selected,
## the Map panel with its properties and the problems MapCheck finds), undo /
## redo, autosave and A- / A+ text size. The map is drawn top-down, north up.
## V cycles a live 3D preview that MapBuilder builds with the same code as the
## map scene. Maps save in the tools/build_maps.py layout, so the map scene plays
## them unchanged and a game pack can bundle them (MapData.dependencies()).
## Props with a bigger brush scatter; Smooth evens out heights. The look (icons,
## high contrast, screen-reader names) comes from EditorStyle.

const LevelEditor := preload("res://scripts/ui/editor.gd")
const CELL_PX := 64
## The side panels' widths (unscaled px): as wide as they were dragged, the same in both editors (EditorPanels).
var PANEL_W := EditorPanels.LEFT_DEFAULT
var INSPECTOR_W := EditorPanels.RIGHT_DEFAULT
var _pal_cols := 2   # the palette's columns: as many as fit its width
const TOPBAR_H := 56
const MODES := ["brush", "line", "rect", "box", "fill", "replace", "pick", "area"]
const MODE_NAMES := {"brush": "Brush", "line": "Line", "rect": "Rect", "box": "Box", "fill": "Fill",
	"replace": "Replace", "pick": "Pick", "area": "Area"}
const MODE_KEYS := {KEY_B: "brush", KEY_L: "line", KEY_R: "rect", KEY_O: "box", KEY_F: "fill", KEY_T: "replace",
	KEY_I: "pick", KEY_M: "area"}
const MODE_ICONS := {"brush": "brush", "line": "line", "rect": "rect", "box": "box", "fill": "fill",
	"replace": "replace", "pick": "pick", "area": "area"}
const MODE_HELP := {
	"brush": "Paint with a square brush ([ and ] size it)",
	"line": "Drag a straight line",
	"rect": "Drag a filled rectangle",
	"box": "Drag a hollow rectangle",
	"fill": "Flood-fill everything connected that matches",
	"replace": "Every cell like the one you click becomes the tool (only inside the Area, if there is one)",
	"area": "Drag a box: Ctrl+C copy, Ctrl+X cut, Del clear, Ctrl+D duplicate, Ctrl+V paste",
	"pick": "Take the ground, height, node or prop you click (Alt + click works in any mode)",
}
const STAMPS_FILE := "user://world_stamps.json"
## Ready-made pieces, the same shape as the clipboard (cells relative to the corner).
const BUILTIN_STAMPS := [
	{"name": "Plate + gate", "w": 4, "h": 1, "ents": [{"type": "plate", "off": [0, 0], "need": 2, "channel": 1, "latch": true},
		{"type": "gate", "off": [3, 0], "channel": 1, "h": 3, "invert": false}]},
	{"name": "Lever + mover", "w": 6, "h": 1, "ents": [{"type": "lever", "off": [0, 0], "channel": 1, "start_on": false},
		{"type": "mover", "off": [2, 0], "w": 3, "path": "0,0 3,0", "speed": 100, "channel": 1}]},
	{"name": "Timer gate", "w": 5, "h": 1, "ents": [{"type": "pswitch", "off": [0, 0], "channel": 1, "time": 8},
		{"type": "gate", "off": [4, 0], "channel": 1, "h": 3, "invert": false}]},
	{"name": "Warp pair", "w": 6, "h": 1, "ents": [{"type": "warp", "off": [0, 0], "id": "a", "to": "b"},
		{"type": "warp", "off": [5, 0], "id": "b", "to": "a"}]},
	{"name": "Enemy patrol", "w": 5, "h": 3, "ents": [{"type": "walker", "off": [0, 0], "dir": 1, "edge_turn": true, "speed": 60},
		{"type": "walker", "off": [4, 2], "dir": -1, "edge_turn": true, "speed": 60},
		{"type": "hopper", "off": [2, 1]}]},
	{"name": "Saw lane", "w": 5, "h": 1, "ents": [{"type": "saw", "off": [0, 0], "path": "0,0 4,0", "speed": 100, "channel": 0}]},
	{"name": "Checkpoint + coins", "w": 4, "h": 1, "ents": [{"type": "checkpoint", "off": [0, 0]}, {"type": "coin", "off": [1, 0]},
		{"type": "coin", "off": [2, 0]}, {"type": "coin", "off": [3, 0]}]},
]
const JUMP_CELLS := 5        # the jump guide: about how far a running jump goes
const PV_HINT := "Enter: fly   F2: full screen   Drag: turn   Middle drag: pan   Wheel: zoom   Hold right: fly   V: size"
## Editing in the 3D view (the default): the tools work right on the diorama.
const EDIT_HINT := "Left: use the tool   Right: erase   Middle drag / Alt+left drag: turn   Shift+middle: pan   Wheel: zoom   Enter: fly   V: 2D map"
const FLY_HINT := "WASD move   Mouse look   Q / E down / up   Shift fast   Wheel speed   F full screen   Esc leave"
const FLY_SPEED := 10.0      # units a second when flying...
const FLY_FAST := 3.0        # ...times this with Shift
const FLY_LOOK := 0.003      # radians per pixel of mouse
const ORBIT_TURN := 0.008
const PITCH_MAX := 1.5
const SCATTER_DENSITY := 35   # % of the brush's free cells a prop scatter fills
const AUTOSAVE := "user://world_editor_autosave.json"
const AUTOSAVE_EVERY := 45.0
const MAX_FILL := 6000
const PREVIEW_PITCH := deg_to_rad(55.0)
const ROADS := "gsnhckafm"  # ground a carved road turns into path ("." becomes bridge)
const NODE_NAMES := {"start": "Start", "level": "Level", "house": "House", "minigame": "Minigame", "pipe": "Pipe"}
const NODE_ICONS := {"start": "checkpoint", "level": "goal", "house": "roof_green", "minigame": "roof_purple", "pipe": "pipe"}
const NODE_HELP := {
	"start": "Where everyone begins. A map has exactly one, always named \"start\".",
	"level": "A level to play. Clearing it opens every path drawn from it.",
	"house": "A house: Item House (mystery chests: pick three), Lucky Slots, 1-UP House (prizes go to storage, once per cleared level) or Shop.",
	"minigame": "A versus minigame (levels/minigames). The winner takes a star into the next level.",
	"pipe": "Warps the group to another map. They arrive at that map's pipe back to here.",
}
const PROP_NAMES := {"tree": "Tree", "pine": "Pine", "rock": "Rock", "hedge": "Hedge", "flower": "Flower",
	"snowman": "Snowman", "block": "? Block", "coin": "Coin", "decor": "Decor", "palm": "Palm", "bush": "Bush",
	"cactus": "Cactus", "mushroom": "Mushroom", "crystal": "Crystals", "fence": "Fence", "lamp": "Lamp post",
	"grave": "Grave", "sign": "Sign", "hay": "Hay bale", "coop": "Hen coop", "banner": "Banner",
	"world_tree": "World tree", "grove_tree": "Big tree"}
const PROP_HELP := {
	"tree": "A round tree. Players bump into it.",
	"pine": "A snowy pine tree.",
	"rock": "A boulder: in the way, but you can hop onto it.",
	"hedge": "A big hedge that fills the whole cell. Players walk through it: hide a secret in one.",
	"flower": "A wildflower: 12 kinds in 24 colours, picked by where it grows (a clump, sometimes).",
	"snowman": "A snowman (the theme's fifth scenery sprite).",
	"hay": "A round bale of hay, lying on its side: in the way, and you can hop up onto it.",
	"coop": "A little red hen house with a ramp up to its door (King Clucksworth's farmyard).",
	"banner": "A tall pole flying a red and gold pennant.",
	"block": "A floating ? block. Jump into it for a power-up (pick which in its panel; new ones get the last pick).",
	"coin": "A coin for the bank, once per session. Can share a cell with a ? block.",
	"decor": "Any of the theme's level scenery sprites (picture 0-5).",
	"palm": "A palm tree, for beaches and islands.",
	"bush": "A round bush. Players walk through it.",
	"cactus": "A desert cactus.",
	"mushroom": "A giant mushroom (red or purple, by where it stands).",
	"crystal": "Glowing crystals, for caves and magic places.",
	"fence": "A wooden fence across the cell (it can run north-south too).",
	"lamp": "A lamp post that lights up its corner at night.",
	"grave": "A gravestone, for haunted worlds.",
	"sign": "A signpost with a few words floating over it.",
	"world_tree": "The island's one giant tree, of its world's kind (oak, pine, gourd, ember, saguaro, palm, date, glow-spore: by the theme). Needs flat room round it.",
	"grove_tree": "A big tree of the world's kind (the kind its log pipes are cut from), taller than the ordinary trees.",
}
const HELP := """ISLAND EDITOR - every control (build in the 3D view: left = tool, right = erase, middle drag = turn)

MOUSE
  Left click / drag ....... paint, place, select, move
  Right click / drag ...... water / undo a height step /
                            delete a node or prop
  Shift + drag ............ rectangle (any mode)
  Alt + click ............. pick what's under the cursor
  Middle drag ............. pan          Wheel ... zoom

TOOLS
  Ground .................. grass, path, sand ... or water
  Raise / Lower ........... one height step per stroke (-10 to 10, 0 = ground level)
  Smooth .................. evens out bumpy heights
  Set height .............. paint an exact height (- and +)
  Hills ................... a soft round brush over the land (brush size = how far
                            it reaches, up to 12): Raise, Lower, Smooth, Flatten
                            (to where the stroke began), Roughen, Erase hills.
                            Strength: Gentle / Medium / Strong
  Woods ................... plants the theme's own wood under the brush (right-drag
                            clears plants)
  Places .................. name a spot (a town, a wood, a peak): the title shows
                            it as you walk in. Right click removes one
  Island panel ............ Make it 3x bigger, Make the terrain (hills, mountains,
                            beaches, ground, woods, places - all at once, keeping
                            everything placed), Plant woods, Name places,
                            Flatten all. A path drawn on an island with hills lays
                            a winding road, and its rail follows it
  Nodes ................... Start, level, item house, minigame, pipe
  Props ................... trees, rocks, fences, lamps, signs,
                            ? blocks, coins ... a bigger brush
                            scatters them, right-drag clears
  Entities ................ Catalog entities; click to place and use
                            Select to move or edit them in the inspector
  Paths ................... drag from a node to the one it unlocks
                            (again: flip / remove); right-click
                            a rail to remove it

AREA AND CLIPBOARD
  M then drag ............. select an area     Ctrl+A all of it
  Ctrl+C / X / V .......... copy, cut, paste (click to place, H mirrors)
  Ctrl+D .................. duplicate     Del clear the area
  Arrows .................. nudge the selected thing
  K link lines     J jump guide     F6 play from the cursor

MODES (how ground goes down)
  B Brush   L Line   R Rect   F Fill   I Pick
  [ and ] ................. brush size 1-5

KEYBOARD
  1-9 ..................... quick tools
  WASD / arrows ........... pan     G grid     H height numbers
  Home .................... show the whole map
  V ....................... 3D preview: off / side / big
  Enter ................... fly around in 3D (Esc or Enter leaves)
  F2 ...................... 3D view full screen

3D VIEW
  Left drag ............... turn around the map
  Middle drag ............. pan     Wheel zoom     WASD pan (big or full)
  Hold right .............. fly while it's held
  Flying .................. WASD move, mouse look, Q / E or Ctrl / Space
                            down / up, Shift fast, wheel speed, F full screen
  Ctrl+Z / Ctrl+Y ......... undo / redo
  Ctrl+S save    Del delete    F5 play this map
  Esc ..................... cancel / deselect     F1 this help

GAMEPAD
  Left stick / D-pad ...... move the cursor
  A paint / place     B erase     X pick     Y next mode
  LB / RB ................. previous / next tool
  LT / RT ................. zoom out / in   Right stick ... pan
  Start ................... play this map  Back ... this help

A path from A to B unlocks B once A is cleared. The Start opens both
ways; houses, minigames and pipes don't open anything past them."""

var map: MapData
var path := ""
var cam: Camera2D
var canvas: MapCanvas
var overlay: Overlay
var tool := "g:g"            # "g:<ground>", "h:+" / "h:-" / "h:=", "n:<node>", "o:<prop>", "e:<entity>", "path", "select"
var mode := "brush"
var brush := 1
var height_value := 1        # what "Set height" paints
var decor_pic := 0           # picture new decor props get
var selected: Dictionary = {}  # {"kind": "node" | "prop", "i": index}, empty = the Map panel
var hover := Vector2i(-99, -99)
var show_grid := true
var show_heights := true
var show_links := true
var show_jump := false
var _area := Rect2i()                  # the selected area (no size: none)
var _area_start := Vector2i(-1, -1)    # dragging one out
var _pasting := false                  # the clipboard follows the cursor
var _stamps: Array = []                # the player's own (STAMPS_FILE)
var _stamp_box: Container
var _minimap: Minimap
static var clipboard: Dictionary = {}  # {w, h, terrain, ground, height, props, ents} (survives a playtest)
var carve := true            # drawing a path also carves a road under its rail
## The hills (TerrainTools): how far a sculpt dab moves the land (steps), the height a Flatten stroke levels to,
## and the island generator's seed and hill strength.
var sculpt_strength := 1.2
var _flat_target := 0.0
var gen_seed := 1
var gen_hills := 1.0
var unlock_all := true       # "Play this map" opens every node
var dirty := false
var ui_scale := 1.0
var contrast := false        # high-contrast UI (easier to read; a setting)
var preview_mode := 0        # 0 off, 1 beside the map, 2 big
var problems: Array[Dictionary] = []
var problem_cells: Dictionary = {}   # cell -> true (error) / false (warning)
var open_ids: Dictionary = {}        # node ids that can be unlocked

var _undo: Array = []
var _redo: Array = []
## The Creator this editor is part of (null when world_editor.tscn runs on its own); the hand-off it left
## (Session.world_edit) when it switched to the level editor, still the same one when it's shown again if
## nothing changed; and the island it had open while it edits a level's 3D section, to go back to after.
var creator: Node = null
var _left_with = null
var _kept: Dictionary = {}
var _left := false
var _right := false
var _panning := false
var _rect_start := Vector2i(-1, -1)
var _line_start := Vector2i(-1, -1)
var _stroke: Dictionary = {}  # cells a height stroke already changed
var _drag: Dictionary = {}    # the node / prop being moved
var _drag_snapped := false
var _path_from := ""          # node id a path drag started on
var _canvas_dirty := true
var _check_t := -1.0
var _preview_t := -1.0
var _pv_whole_t := -1.0      # an edit patched only the terrain under something: the whole view rebuilt once you pause
var _pv_snap: Dictionary = {}  # what the 3D view was last built from (_snap): an edit to the ground patches its chunks
const PV_PAUSE := 1.2        # (seconds after the last edit)
var _autosave_t := 0.0
var _titles: Dictionary = {}  # file -> its "name" (level / map titles for the pickers)

var _ui: CanvasLayer
var _ui_root: Control
var _map_list: OptionButton
var _file_edit: LineEdit
var _status: Label
var _hover_label: Label
var _tool_label: Label
var _inspector: VBoxContainer
var _palette_buttons: Dictionary = {}  # tool -> Button
var _entity_search: LineEdit
var _entity_palette_groups: Dictionary = {}  # group -> catalog entity types
var _entity_group_headers: Dictionary = {}   # group -> section header
var _entity_group_bodies: Dictionary = {}    # group -> entity grid
var _mode_buttons: Dictionary = {}
var _height_buttons: Array[Button] = []
var _height_spin: SpinBox
var _toggles: Dictionary = {}         # "grid" / "heights" -> its top-bar switch
var _size_buttons: Dictionary = {}    # brush size -> Button
var _scatter_seed := 0                # a new pattern per scatter stroke
var _help: PanelContainer
var _restore_btn: Button
var _confirm: ConfirmationDialog
var _delete_confirm: ConfirmationDialog
var _pending_open := ""
var _preview: SubViewportContainer
var _pv_vp: SubViewport
var _pv_root: Node3D
var _pv_env: Array[Node] = []
var _pv_cam: Camera3D
var _pv_yaw := 0.0
var _pv_pitch := PREVIEW_PITCH
var _pv_dist := 30.0
var _pv_focus := Vector3.ZERO
var _pv_framed := false       # false: show the whole map next time
var _pv_drag := false
var _pv_pan := false
var _pv_fly := false          # in the 3D view, flying: the mouse is captured
var _pv_hold := false         # (only while the right button's held)
var _pv_full := false         # the 3D view over the whole window
var _pv_speed := FLY_SPEED
var _pv_hint: Label
var _pv_layer := 0            # its place among the UI's children
## The 3D view is where you build (the default): left uses the tool on the cell under the mouse, right
## erases, middle drag (or Alt + left) turns the view. Off, it's a preview that left drag turns.
var edit_3d := true
var _pv_orbit := false        # turning the view with the middle button (or Alt + left)
var _pv_cursor: Array[MeshInstance3D] = []  # the cells under the brush, lit on the diorama
var _pv_cursor_mat: StandardMaterial3D
var _pv_edit_btn: Button

# gamepad
var _pad_prev: Dictionary = {}
var _pad_repeat := 0.0
var _pad_dir := Vector2i.ZERO
var _pad_cursor := false

static var _collapsed: Dictionary = {}  # palette sections folded away (section title -> true)
static var _shape_icons: Dictionary = {}
static var _map_tiles: Dictionary = {}


func _ready() -> void:
	if creator == null:
		get_viewport().world_2d = World2D.new()
	cam = Camera2D.new()
	cam.position_smoothing_enabled = false
	cam.process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS
	add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.make_current()
	canvas = MapCanvas.new()
	canvas.editor = self
	add_child(canvas)
	overlay = Overlay.new()
	overlay.editor = self
	add_child(overlay)
	ui_scale = clampf(float(Session.settings.get("editor_scale", 1.0)), 0.8, 1.6)
	contrast = bool(Session.settings.get("editor_contrast", false))
	_build_ui()
	Music.play("map", 1.0)
	Music.ambience("")
	Session.map_test = false
	Session.map_unlock_all = false
	if not _pick_up():
		var files := map_files()
		if files.is_empty():
			_open_dict(MapData.blank(), "")
		else:
			_open_path(files[0])
		_restore_btn.visible = FileAccess.file_exists(AUTOSAVE)
	_take_3d_tab()
	_set_tool("g:" + _base_ground())
	_set_mode("brush")
	# The 3D view opens big, to build in (the way you last left it: V switches to the 2D map).
	edit_3d = bool(Session.settings.get("world_editor_edit3d", true))
	if _pv_edit_btn != null:
		_pv_edit_btn.button_pressed = edit_3d
	if _pv_hint != null:
		_pv_hint.text = EDIT_HINT if edit_3d else PV_HINT
	_set_preview(int(Session.settings.get("world_editor_view", 2)))


## Whatever was handed to this editor: one of a level's 3D sections, or an island back from a playtest or
## the level editor. False when there's nothing.
func _pick_up() -> bool:
	if not Session.section_edit.is_empty():  # one of a level's 3D sections (saved inside the level's file)
		section_edit = Session.section_edit
		Session.section_edit = {}
		Session.world_edit = {}  # (back from playing it: the section, not a loose copy of it)
		var lv: Dictionary = section_edit.level
		var secs: Dictionary = lv.get("sections", {})
		_open_dict(secs.get(section_edit.id, Level.blank_section(str(lv.get("theme", "meadow")))), "")
		section_edit.opened = true
		_refresh_fields()
		_say("3D section %s of %s: Save saves the level. \"2D level\" goes back to it." % [section_edit.id, str(lv.get("name", "the level"))])
	elif Session.world_open != "":  # a level's 3D section, from the level editor's portal
		var to := Session.world_open
		Session.world_open = ""
		Session.world_edit = {}
		_open_path(to)
		_say("A 3D section of %s: its pipes lead back into the level, its goal flag clears it. Level Editor goes back." % (
			str(Session.editor_stash.get("path", "the level")).get_file()))
	elif not Session.world_edit.is_empty():
		var we: Dictionary = Session.world_edit
		Session.world_edit = {}
		_open_dict(we.get("map", MapData.blank()), str(we.get("path", "")))
		dirty = bool(we.get("dirty", false))
	else:
		return false
	return true


## Creator: this editor's tab again. The island it was left with, as it was (view, selection, undo), unless
## something was handed over meanwhile (a level's 3D section: the island waits in _kept until you're done).
func on_shown() -> void:
	var untouched: bool = _left_with != null and is_same(Session.world_edit, _left_with)
	_left_with = null
	if untouched:
		Session.world_edit = {}
	if not Session.section_edit.is_empty():
		_keep_island()
	_pick_up()
	_take_3d_tab()


## The level editor's 3D tab for a level with no 3D part: this editor's 3D tab (the 3D levels' list).
func _take_3d_tab() -> void:
	if Session.editor_stash.get("to_3d", false):
		Session.editor_stash.erase("to_3d")
		_open_stashed_section()


## Creator: shown or put away (put away it draws nothing, takes no input and runs nothing).
func set_active(on: bool) -> void:
	visible = on
	_ui.visible = on
	overlay.visible = on
	canvas.visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if not on and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if on:
		cam.make_current()
		Music.play("map", 1.0)
		Music.ambience("")


## The island open now, kept while a level's 3D section is edited here (not a section itself).
func _keep_island() -> void:
	if section_edit.is_empty() and map != null:
		_kept = {"map": map.to_dict(), "path": path, "dirty": dirty, "undo": _undo.duplicate(), "redo": _redo.duplicate()}


## Out of a 3D section (Creator): the island kept from before it, else the first island.
func _back_to_island() -> void:
	if not _kept.is_empty():
		_open_dict(_kept.map, str(_kept.path))
		dirty = bool(_kept.dirty)
		_undo.assign(_kept.undo)
		_redo.assign(_kept.redo)
		_kept = {}
	else:
		var files := map_files()
		if files.is_empty():
			_open_dict(MapData.blank(), "")
		else:
			_open_path(files[0])
	_refresh_fields()
	_say("")


func _exit_tree() -> void:
	Session.mouse_look = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shape_icons.clear()  # static caches would otherwise outlive the engine
	_map_tiles.clear()


# ============================================================================
# Files
# ============================================================================

static func _json_files(dirs: Array) -> Array[String]:
	var out: Array[String] = []
	for dir: String in dirs:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".json"):
				out.append(dir + f)
	out.sort()
	return out


static func map_files() -> Array[String]:
	return _json_files(["res://maps/", "user://maps/"])


static func level_files() -> Array[String]:
	return _json_files(["res://levels/", "user://levels/"])


static func minigame_names() -> Array[String]:
	var out: Array[String] = []
	for f in _json_files(["res://levels/minigames/", "user://levels/minigames/"]):
		var n := f.get_file().get_basename()
		if not out.has(n):
			out.append(n)
	return out


## Where "Save as" writes: the project folder from source, the user data
## folder in an exported build (res:// is read-only there).
static func _save_dir() -> String:
	return "user://maps/" if OS.has_feature("template") else "res://maps/"


func _title_of(file: String) -> String:
	if not _titles.has(file):
		var d = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
		_titles[file] = str(d.get("name", "")) if d is Dictionary else ""
	return _titles[file]


func _open_path(p: String) -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not d is Dictionary:
		_say("Could not read %s" % p)
		return
	_open_dict(d, p)


func _open_dict(d: Dictionary, p: String) -> void:
	if section_edit.get("opened", false):
		section_edit = {}  # (another map opened: the level's section is left as it was)
		_set_level_button()
	map = MapData.from_dict(d, p)
	_pv_framed = false
	path = p
	selected = {}
	_drag = {}
	_path_from = ""
	_undo.clear()
	_redo.clear()
	dirty = false
	_changed(false)
	_check_now()
	_refresh_fields()
	_refresh_file_list()
	_refresh_palette_icons()
	_show_inspector()
	_frame_map()
	_say("Opened %s" % (p if p != "" else "a new map"))


func _save(p: String) -> void:
	if p == "":
		_say("Pick a file name first (Save as)")
		return
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		_say("Could not write %s" % p)
		return
	map.path = p
	f.store_string(MapData.format(map.to_dict()))
	f.close()
	path = p
	dirty = false
	_titles.erase(p)
	if FileAccess.file_exists(AUTOSAVE):
		DirAccess.remove_absolute(AUTOSAVE)
	_restore_btn.visible = false
	_refresh_fields()
	_refresh_file_list()
	_check_now()
	var errors := problems.filter(func(pr: Dictionary) -> bool: return pr.error).size()
	_say("Saved %s" % p + ("   (%d problem%s - see the Map panel)" % [errors, "" if errors == 1 else "s"] if errors > 0 else ""))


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
	if not section_edit.is_empty():
		_save_section()
		return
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


## The bin button: deletes the open map's file for good (after asking), unless the campaign plays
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
	_open_dict(MapData.blank(20, 14, map.theme if map != null else "meadow"), "")
	_refresh_file_list()
	_say("Deleted %s" % gone.get_file())


func _autosave() -> void:
	_autosave_t = 0.0
	var f := FileAccess.open(AUTOSAVE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"path": path, "map": map.to_dict()}))
	f.close()


func _restore_autosave() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(AUTOSAVE))
	if not d is Dictionary or not d.get("map") is Dictionary:
		_say("The autosave couldn't be read")
		return
	_open_dict(d.map, str(d.get("path", "")))
	dirty = true
	_restore_btn.visible = false
	_say("Restored the autosave - save it to keep it")


# ============================================================================
# Leaving: play the map, edit one of its levels, other editors
# ============================================================================

## Keep the open map in Session while another scene runs; _ready brings it back.
func _stash() -> void:
	Session.world_edit = {"map": map.to_dict(), "path": path, "dirty": dirty}
	if not section_edit.is_empty():  # (a level's 3D section: it goes back into its level, and the level comes along)
		_section_into_level()
		section_edit.dirty = bool(section_edit.get("dirty", false)) or dirty
		Session.section_edit = section_edit


## Walk the map as it is now (saved or not). Pausing there offers "Back to world editor".
func _play_map(from := Vector2i(-1, -1)) -> void:
	if map.node("start").is_empty():
		_say("Place a Start first (Nodes > Start)")
		return
	if from.x >= 0 and (not map.in_bounds(from.x, from.y) or not map.has_ground(from.x, from.y)):
		_say("Point at land to play from there")
		return
	Session.map_spawn_cell = from
	_stash()
	Session.map_test = true
	Session.map_unlock_all = unlock_all
	Session.map_path = path
	Session.map_return = {}
	Session.map_arrive = ""
	Session.from_map = false
	# a fresh run: coins, ? blocks and houses on this map are back
	for k: String in Session.map_taken.keys() + Session.house_used.keys():
		if k.begins_with(path + "#"):
			Session.map_taken.erase(k)
			Session.house_used.erase(k)
	# map tests are local: this machine's lobby players, else keyboard + pads
	Net.leave()
	Session.roster.clear()
	for e in Net.lobby:
		Session.roster.append({slot = Session.roster.size(), device = e.device, color = e.color})
	Loading.go("res://scenes/map.tscn")


func _edit_level(file: String) -> void:
	_stash()
	_left_with = Session.world_edit
	Session.editor_open = file
	Creator.go_to(self, "level")


func _ask_discard(target: String) -> void:
	_pending_open = target
	var level_unsaved: bool = target.begins_with("__sec__|") and bool(section_edit.get("dirty", false))
	# 2D Level from a 3D level opened via the list, with an unsaved 2D level waiting: this replaces the waiting one
	var waiting_unsaved: bool = target == "__level__" and str(section_edit.get("path", "")) != "" 		and bool(Session.editor_stash.get("dirty", false)) and not _only_looked_at()
	if waiting_unsaved:
		_confirm.dialog_text = "Discard the unsaved changes to %s? It would be replaced by %s." % [
			str((Session.editor_stash.get("level", {}) as Dictionary).get("name", "the waiting level")),
			str((section_edit.level as Dictionary).get("name", "this 3D level"))]
		_confirm.popup_centered()
		return
	if (dirty or level_unsaved) and not target in ["__level__", "__lobby__", "__island__"]:
		_confirm.dialog_text = "Discard unsaved changes?"
		_confirm.popup_centered()
	else:
		_do_open(target)


func _do_open(target: String) -> void:
	match target:
		"__new__":
			_open_dict(MapData.blank(20, 14, map.theme if map != null else "meadow"), "")
		"__level__":
			if _only_looked_at():  # (a 3D level from the list, unchanged: the level waiting there instead)
				section_edit = {}
				if creator != null:
					_back_to_island()
			elif not section_edit.is_empty():  # back to the level it's part of, with it updated
				_section_into_level()
				Session.editor_stash = {"level": section_edit.level, "path": section_edit.get("path", ""),
					"dirty": bool(section_edit.get("dirty", false)) or dirty, "undo": section_edit.get("undo", []),
					"redo": section_edit.get("redo", [])}
				section_edit = {}
				if creator != null:
					_back_to_island()  # (so it's the island again when this tab comes back)
			else:
				_stash()
				_left_with = Session.world_edit
			Creator.go_to(self, "level")
		"__lobby__":
			if dirty:
				_autosave()
			if not section_edit.is_empty():  # (a section: kept with its unsaved level for next time)
				_section_into_level()
				section_edit.dirty = bool(section_edit.get("dirty", false)) or dirty
				Session.section_edit = section_edit
			Loading.go("res://scenes/lobby.tscn")
		"__island__":  # out of a level's 3D section to the islands: the level goes back into the level editor's keeping
			if _only_looked_at():  # (unless it was only looked at: the level already there keeps waiting)
				section_edit = {}
				Session.section_edit = {}
			elif not section_edit.is_empty():
				_section_into_level()
				Session.editor_stash = {"level": section_edit.level, "path": section_edit.get("path", ""),
					"dirty": bool(section_edit.get("dirty", false)) or dirty, "undo": section_edit.get("undo", []),
					"redo": section_edit.get("redo", [])}
				section_edit = {}
				Session.section_edit = {}
			if creator != null:
				_back_to_island()
			else:
				Loading.go("res://scenes/world_editor.tscn")
		_ when target.begins_with("__sec__|"):  # the 3D tab's list: that level's 3D section, from its file
			var bits := target.split("|")
			open_level_section(bits[1], bits[2])
		_:
			_open_path(target)
	_refresh_file_list()


## A 3D level opened from the 3D tab's list and not changed, while the level editor still holds a level of its
## own (Session.editor_stash: the 3D tab for a level with no 3D part). Leaving it goes back to that level.
func _only_looked_at() -> bool:
	return not section_edit.is_empty() and not dirty and not section_edit.get("dirty", false) and not Session.editor_stash.is_empty()


## A level's 3D section from its file (the 3D tab's list): edited here, saved back into that level's file.
func open_level_section(level_path: String, id: String) -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(level_path))
	if not d is Dictionary or not ((d as Dictionary).get("sections", {}) as Dictionary).has(id):
		_say("Couldn't open that 3D level")
		return
	section_edit = {}
	dirty = false
	Session.section_edit = {"level": d, "path": level_path, "dirty": false, "id": id, "undo": [], "redo": []}
	_pick_up()


# ============================================================================
# Editing
# ============================================================================

func _snapshot() -> void:
	_undo.append(map.to_dict())
	if _undo.size() > 200:
		_undo.pop_front()
	_redo.clear()
	dirty = true


func _restore(d: Dictionary) -> void:
	map.load_dict(d)
	selected = {}
	_drag = {}
	_changed()
	_check_now()
	_refresh_palette_icons()
	_show_inspector()


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(map.to_dict())
	_restore(_undo.pop_back())
	_say("Undo")


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(map.to_dict())
	_restore(_redo.pop_back())
	_say("Redo")


## Something on the map changed: redraw now, re-check and rebuild the 3D preview soon.
func _changed(mark_dirty := true) -> void:
	if mark_dirty:
		dirty = true
	_canvas_dirty = true
	_check_t = 0.25
	_preview_t = 0.12 if preview_mode == 2 or _pv_full else 0.35  # (building in 3D: it follows quickly)
	if _pv_whole_t >= 0.0:
		_pv_whole_t = PV_PAUSE  # (still editing: not yet)


func _check_now() -> void:
	_check_t = -1.0
	problems = MapCheck.run(map)
	problem_cells.clear()
	for pr: Dictionary in problems:
		problem_cells[pr.cell] = bool(problem_cells.get(pr.cell, false)) or pr.error
	open_ids = MapCheck.unlockable(map)
	_canvas_dirty = true


func _base_ground() -> String:
	return MapData.THEME_GROUND.get(map.theme if map != null else "meadow", "g")


func _terrain_tool() -> bool:
	return tool.begins_with("g:") or tool.begins_with("h:")


static func cell_of(at: Vector2) -> Vector2i:
	return Vector2i(floori(at.x / CELL_PX), floori(at.y / CELL_PX))


static func cell_center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL_PX


func brush_cells(c: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var lo := -(brush - 1) / 2
	for y in range(lo, lo + brush):
		for x in range(lo, lo + brush):
			out.append(c + Vector2i(x, y))
	return out


func rect_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			out.append(Vector2i(x, y))
	return out


func line_brush_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c in LevelEditor.line_cells(a, b):
		out.append_array(brush_cells(c))
	return out


## The current ground / height tool on one cell. `erase` is the right button:
## water for ground, the opposite step for raise / lower, 0 for set height.
func _apply(c: Vector2i, erase := false) -> void:
	if not map.in_bounds(c.x, c.y):
		return
	var arg := tool.substr(2)
	if tool.begins_with("g:"):
		var g := "." if erase else arg
		if not erase and not _stroke.has(Vector2i(-7, -7)):  # (once a stroke: a new ground joins the blend)
			_stroke[Vector2i(-7, -7)] = true
			TerrainTools.blend_in(map, g)
		map.set_ground(c.x, c.y, g)
		if g == ".":
			map.set_height(c.x, c.y, 0)
	elif arg in ["r", "x", "a"]:  # a slope shape, the height left as it is
		map.set_shape(c.x, c.y, MapData.SHAPE_AUTO if erase or arg == "a" else (MapData.SHAPE_RAMP if arg == "r" else MapData.SHAPE_SHARP))
	else:
		if _stroke.has(c):
			return
		_stroke[c] = true
		var h := map.height_at(c.x, c.y)
		var target := h
		match arg:
			"+": target = h - 1 if erase else h + 1
			"-": target = h + 1 if erase else h - 1
			"=": target = 0 if erase else height_value
			"~": target = _smoothed(c)
		if not map.has_ground(c.x, c.y):
			if erase or arg == "-":
				return
			map.set_ground(c.x, c.y, _base_ground())  # land rises out of the water
			if arg == "+":
				target = 0
		map.set_height(c.x, c.y, target)
	_changed()


## One dab of the hill brush at cell `c` (right button: the opposite, where there is one). Its reach grows with the
## brush size: 1 is a little bump, 12 a mountain's flank.
func _sculpt(c: Vector2i, erase: bool) -> void:
	if not map.in_bounds(c.x, c.y):
		return
	var radius := 1.2 + brush * 1.4
	if TerrainTools.sculpt(map, tool.substr(2), Vector2(c) + Vector2(0.5, 0.5), radius, sculpt_strength, _flat_target, erase):
		_changed()


## Woods: the theme's own wood (TerrainTools.THEMES forest - oaks and bushes, pines, palms, cacti...) planted thick
## on the free ground under the brush, never on a road, a node's pad or anything placed. Right button: every plant
## under the brush goes.
func _woods(c: Vector2i, erase: bool) -> void:
	var kinds: Array = TerrainTools.theme_of(map).forest
	var n := 0
	for cell in brush_cells(c):
		if not map.in_bounds(cell.x, cell.y) or not map.has_land(cell.x, cell.y):
			continue
		var pi := prop_index_at(cell)
		if erase:
			if pi >= 0 and TerrainTools.GROW.has(str(map.props[pi].get("type", ""))):
				map.props.remove_at(pi)
				n += 1
			continue
		if pi >= 0 or node_index_at(cell) >= 0 or entity_index_at(cell) >= 0 or path_through(cell) >= 0 \
				or map.ground_at(cell.x, cell.y) in ["p", "b", str(TerrainTools.theme_of(map).road)] or TerrainTools._slope(map, cell.x, cell.y) >= 1.8:
			continue
		var roll := absi(hash(Vector3i(cell.x, cell.y, _scatter_seed)))
		if roll % 100 >= 55:
			continue
		map.props.append({"type": str(kinds[(roll / 100) % kinds.size()]), "cell": [cell.x, cell.y]})
		n += 1
	if n > 0:
		_changed()


## Places (the names the title shows as you walk about): left click adds one here, as wide as the brush.
func _add_place(c: Vector2i) -> void:
	_snapshot()
	var areas: Array = map.extra.get("areas", []) if map.extra.get("areas") is Array else []
	areas.append(["New place", c.x, c.y, maxi(4, brush * 3)])
	map.extra["areas"] = areas
	_changed()
	_show_inspector()
	_say("A new place here: name it in the Island panel (right click removes one)")


func _remove_place(c: Vector2i) -> void:
	var areas: Array = map.extra.get("areas", []) if map.extra.get("areas") is Array else []
	for i in range(areas.size() - 1, -1, -1):
		var a: Array = areas[i]
		if Vector2(c.x - float(a[1]), c.y - float(a[2])).length() <= float(a[3]):
			_snapshot()
			areas.remove_at(i)
			_changed()
			_show_inspector()
			_say("Removed the place \"%s\"" % str(a[0]))
			return


## Smooth: the rounded average height of the land around `c` (3 x 3).
func _smoothed(c: Vector2i) -> int:
	var total := 0
	var n := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if map.has_ground(c.x + dx, c.y + dz):
				total += map.height_at(c.x + dx, c.y + dz)
				n += 1
	return roundi(float(total) / maxi(n, 1))


## A prop tool with a brush bigger than 1 scatters: it drops the prop on some of
## the free land cells under the brush (never on nodes, roads or other props).
## erase (right button) clears that prop from under the brush instead.
func _scatter(c: Vector2i, erase := false) -> int:
	var type := tool.substr(2)
	var n := 0
	for cell in brush_cells(c):
		if not map.in_bounds(cell.x, cell.y) or not map.has_ground(cell.x, cell.y):
			continue
		var pi := prop_index_at(cell)
		if erase:
			if pi >= 0 and str(map.props[pi].get("type", "")) == type:
				map.props.remove_at(pi)
				n += 1
			continue
		if pi >= 0 or node_index_at(cell) >= 0 or entity_index_at(cell) >= 0 \
			or map.ground_at(cell.x, cell.y) in ["p", "b"] or path_through(cell) >= 0:
			continue
		if absi(hash(Vector3i(cell.x, cell.y, _scatter_seed))) % 100 >= SCATTER_DENSITY:
			continue
		var p := {"type": type, "cell": [cell.x, cell.y]}
		if type == "decor":
			p["pic"] = decor_pic
		elif type == "sign":
			p["text"] = "This way!"
		map.props.append(p)
		n += 1
	if n > 0:
		_changed()
	return n


func _scattering() -> bool:
	return tool.begins_with("o:") and brush > 1


## A hollow rectangle, brush-wide.
func box_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var r := _rect_of(a, b)
	return rect_cells(a, b).filter(func(c: Vector2i) -> bool:
		return c.x < r.position.x + brush or c.y < r.position.y + brush or c.x >= r.end.x - brush or c.y >= r.end.y - brush)


func _rect_of(a: Vector2i, b: Vector2i) -> Rect2i:
	return Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1)


## Every cell like `c` (inside the Area if there is one) becomes the tool.
func _replace_all(c: Vector2i) -> int:
	if not map.in_bounds(c.x, c.y):
		return 0
	var key := _fill_key(c)
	var whole := _area if _area.has_area() else Rect2i(0, 0, map.width, map.depth)
	var cells: Array[Vector2i] = []
	for z in range(whole.position.y, whole.end.y):
		for x in range(whole.position.x, whole.end.x):
			if _fill_key(Vector2i(x, z)) == key:
				cells.append(Vector2i(x, z))
	_stroke.clear()
	_paint_cells(cells)
	return cells.size()


# --- the area, the clipboard and stamps (as the level editor) ------------------------

## Copies the Area, or else the selected prop or entity. True if there was something.
func _copy() -> bool:
	var sel := selected_dict()
	var r := _area
	if not r.has_area():
		if sel.is_empty() or str(selected.get("kind", "")) == "node":
			_say("Nothing to copy: select a thing, or an Area (M)")
			return false
		r = Rect2i(map.node_cell(sel), Vector2i.ONE)
	var clip := {"w": r.size.x, "h": r.size.y, "terrain": _area.has_area(), "ground": [], "height": [], "props": [], "ents": []}
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			clip.ground.append(map.ground_at(x, z))
			clip.height.append(map.height_at(x, z))
	for list_key: String in ["props", "ents"]:
		for d: Dictionary in (map.props if list_key == "props" else map.entities):
			if r.has_point(map.node_cell(d)):
				var copy := d.duplicate(true)
				copy.erase("cell")
				var c := map.node_cell(d) - r.position
				copy.off = [c.x, c.y]
				(clip[list_key] as Array).append(copy)
	clipboard = clip
	_say("Copied %d x %d" % [r.size.x, r.size.y])
	return true


func _cut() -> void:
	if not _copy():
		return
	if _area.has_area():
		_clear_area()
	else:
		_delete_selected()


## Sea where the Area was, and nothing on it (nodes stay).
func _clear_area() -> void:
	if not _area.has_area():
		return
	_snapshot()
	var inside := func(d: Dictionary) -> bool: return not _area.has_point(map.node_cell(d))
	map.props.assign(map.props.filter(inside))
	map.entities.assign(map.entities.filter(inside))
	for z in range(_area.position.y, _area.end.y):
		for x in range(_area.position.x, _area.end.x):
			if map.node_at(Vector2i(x, z)).is_empty():
				map.set_ground(x, z, ".")
				map.set_height(x, z, 0)
	_select("", -1)
	_changed()


func _start_paste() -> void:
	if clipboard.is_empty():
		_say("The clipboard is empty")
		return
	_pasting = true
	_say("Click to paste, H mirrors, Esc stops")
	overlay.queue_redraw()


## A number nothing on the map uses yet, and warp names likewise: pasted links stay
## with each other instead of joining up with the originals.
func _fresh_links(ents: Array) -> void:
	var used := {}
	var names := {}
	for e: Dictionary in map.entities:
		used[int(e.get("channel", 0))] = true
		names[str(e.get("id", ""))] = true
	var moved := {}
	var renamed := {}
	for e: Dictionary in ents:
		var ch := int(e.get("channel", 0))
		if ch != 0:
			if not moved.has(ch):
				var free := 1
				while used.has(free):
					free += 1
				used[free] = true
				moved[ch] = free
			e.channel = moved[ch]
		if str(e.get("type", "")) == "warp":
			var id := str(e.get("id", ""))
			var fresh := id
			var k := 2
			while names.has(fresh):
				fresh = "%s%d" % [id, k]
				k += 1
			names[fresh] = true
			renamed[id] = fresh
			e.id = fresh
	for e: Dictionary in ents:
		if str(e.get("to", "")) != "":
			e.to = str(renamed.get(str(e.to), e.to))


func _paste_at(c: Vector2i) -> void:
	var clip := clipboard
	_snapshot()
	if bool(clip.get("terrain", false)):
		var i := 0
		for z in int(clip.h):
			for x in int(clip.w):
				var at := c + Vector2i(x, z)
				if map.in_bounds(at.x, at.y) and map.node_at(at).is_empty():
					map.set_ground(at.x, at.y, str(clip.ground[i]))
					map.set_height(at.x, at.y, int(clip.height[i]))
				i += 1
	for d: Dictionary in clip.get("props", []):
		var at := c + Vector2i(int(d.off[0]), int(d.off[1]))
		if map.in_bounds(at.x, at.y) and prop_index_at(at) < 0 and node_index_at(at) < 0:
			var copy := d.duplicate(true)
			copy.erase("off")
			copy.cell = [at.x, at.y]
			map.props.append(copy)
	var ents: Array = (clip.get("ents", []) as Array).duplicate(true)
	_fresh_links(ents)
	for d: Dictionary in ents:
		var at := c + Vector2i(int(d.off[0]), int(d.off[1]))
		if map.in_bounds(at.x, at.y) and map.has_ground(at.x, at.y) and entity_index_at(at) < 0 and node_index_at(at) < 0:
			var copy: Dictionary = Catalog.defaults(str(d.type))
			copy.merge(d, true)
			copy.erase("off")
			copy.cell = [at.x, at.y]
			copy.elevation = map.height_at(at.x, at.y)
			map.entities.append(copy)
	_changed()


func _mirror_clipboard() -> void:
	if clipboard.is_empty():
		return
	var w := int(clipboard.w)
	var ground: Array = []
	var height: Array = []
	if bool(clipboard.get("terrain", false)):
		for z in int(clipboard.h):
			for x in w:
				var g := str(clipboard.ground[z * w + w - 1 - x])
				ground.append({"e": "u", "u": "e"}.get(g, g))  # (an east conveyor pushes west once mirrored)
				height.append(clipboard.height[z * w + w - 1 - x])
		clipboard.ground = ground
		clipboard.height = height
	for list_key: String in ["props", "ents"]:
		for d: Dictionary in clipboard.get(list_key, []):
			d.off = [w - 1 - int(d.off[0]), int(d.off[1])]
			if d.has("dir"):
				var dv: Variant = d.dir
				if dv is String:  # (a ladder's side: east and west swap; north, south and "highest" stay)
					d.dir = {"e": "w", "w": "e"}.get(str(dv), str(dv))
				else:
					d.dir = -int(dv)
	_say("Mirrored")
	overlay.queue_redraw()


func _duplicate() -> void:
	var r := _area if _area.has_area() else Rect2i(map.node_cell(selected_dict()), Vector2i.ONE) if not selected_dict().is_empty() else Rect2i()
	if r.has_area() and _copy():
		_paste_at(r.position + Vector2i(r.size.x, 0))


func _select_all() -> void:
	_set_mode("area")
	_area = Rect2i(0, 0, map.width, map.depth)
	_say("Everything selected")
	overlay.queue_redraw()


func _nudge(dir: Vector2i) -> void:
	var sel := selected_dict()
	if sel.is_empty():
		return
	_start_drag(str(selected.kind), int(selected.i))
	_move_dragged(map.node_cell(sel) + dir)
	_drag = {}
	_drag_snapped = false


func _use_stamp(st: Dictionary) -> void:
	clipboard = {"w": st.w, "h": st.h, "terrain": st.get("terrain", false), "ground": st.get("ground", []),
		"height": st.get("height", []), "props": st.get("props", []), "ents": st.get("ents", [])}.duplicate(true)
	_start_paste()


func _load_stamps() -> void:
	var f := FileAccess.open(STAMPS_FILE, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	_stamps = d if d is Array else []


func _write_stamps() -> void:
	var f := FileAccess.open(STAMPS_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_stamps))


func _save_stamp() -> void:
	if not _area.has_area() or not _copy():
		_say("Select an Area first (M), then save it as a stamp")
		return
	var st := clipboard.duplicate(true)
	st.name = "Stamp %d" % (_stamps.size() + 1)
	_stamps.append(st)
	_write_stamps()
	_refresh_stamps()
	_say("Saved as %s. Right-click a stamp of yours to delete it" % st.name)


func _delete_stamp(i: int) -> void:
	_stamps.remove_at(i)
	_write_stamps()
	_refresh_stamps()


func _refresh_stamps() -> void:
	if _stamp_box == null:
		return
	for c in _stamp_box.get_children():
		_stamp_box.remove_child(c)
		c.queue_free()
	for st: Dictionary in BUILTIN_STAMPS:
		_stamp_box.add_child(_btn(str(st.name), _use_stamp.bind(st), "Click, then click where it goes"))
	for i in _stamps.size():
		var b := _btn(str(_stamps[i].name), _use_stamp.bind(_stamps[i]), "Yours: right-click deletes it")
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
				_delete_stamp(i))
		_stamp_box.add_child(b)
	_stamp_box.add_child(_btn("Save as stamp", _save_stamp, "Saves the selected Area"))


func _paint_cells(cells: Array[Vector2i], erase := false) -> void:
	for c in cells:
		_apply(c, erase)


## What flood fill compares: the ground letter, or (for height tools) the height of land.
func _fill_key(c: Vector2i) -> String:
	if tool.begins_with("g:"):
		return map.ground_at(c.x, c.y)
	return "." if not map.has_ground(c.x, c.y) else str(map.height_at(c.x, c.y))


func _flood(start: Vector2i, erase := false) -> int:
	if not map.in_bounds(start.x, start.y):
		return 0
	var key := _fill_key(start)
	if tool.begins_with("g:") and key == ("." if erase else tool.substr(2)):
		return 0
	var cells: Array[Vector2i] = [start]
	var seen := {start: true}
	var i := 0
	while i < cells.size() and cells.size() < MAX_FILL:
		var c: Vector2i = cells[i]
		i += 1
		for n: Vector2i in [c + Vector2i.LEFT, c + Vector2i.RIGHT, c + Vector2i.UP, c + Vector2i.DOWN]:
			if map.in_bounds(n.x, n.y) and not seen.has(n) and _fill_key(n) == key:
				seen[n] = true
				cells.append(n)
	_stroke.clear()
	_paint_cells(cells, erase)
	return cells.size()


## Eyedropper: the node, prop, entity, height or ground under `c` becomes the tool.
func _pick(c: Vector2i) -> void:
	var ni := node_index_at(c)
	var pi := prop_index_at(c)
	var ei := entity_index_at(c)
	if ni >= 0:
		_set_tool("n:" + str(map.nodes[ni].get("type", "level")))
	elif pi >= 0:
		_set_tool("o:" + str(map.props[pi].get("type", "tree")))
	elif ei >= 0:
		_set_tool("e:" + str(map.entities[ei].get("type", "")))
	elif tool.begins_with("h:"):
		_set_height_value(map.height_at(c.x, c.y))
	elif map.in_bounds(c.x, c.y):
		_set_tool("g:" + map.ground_at(c.x, c.y))
	if mode == "pick":
		_set_mode("brush")


func node_index_at(c: Vector2i) -> int:
	for i in range(map.nodes.size() - 1, -1, -1):
		if map.node_cell(map.nodes[i]) == c:
			return i
	return -1


func prop_index_at(c: Vector2i) -> int:
	for i in range(map.props.size() - 1, -1, -1):
		if map.node_cell(map.props[i]) == c:
			return i
	return -1


func entity_index_at(c: Vector2i) -> int:
	for i in range(map.entities.size() - 1, -1, -1):
		if map.node_cell(map.entities[i]) == c:
			return i
	return -1


func selected_dict() -> Dictionary:
	if selected.is_empty():
		return {}
	var list: Array = map.nodes if selected.kind == "node" else map.props if selected.kind == "prop" else map.entities
	return list[selected.i] if int(selected.i) < list.size() else {}


func _select(kind: String, i: int) -> void:
	selected = {} if i < 0 else {"kind": kind, "i": i}
	_show_inspector()
	overlay.queue_redraw()


## A fresh node name: levels continue an "N-M" numbering if the map has one.
func _new_id(type: String) -> String:
	match type:
		"start":
			return "start"
		"level":
			var world := ""
			var top := 0
			for n: Dictionary in map.nodes:
				var parts := str(n.get("id", "")).split("-")
				if n.get("type") == "level" and parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
					if world == "" or parts[0] == world:
						world = parts[0]
						top = maxi(top, int(parts[1]))
			var k := top + 1
			while not map.node(("%s-%d" % [world, k]) if world != "" else str(k)).is_empty():
				k += 1
			return ("%s-%d" % [world, k]) if world != "" else str(k)
	var base: String = {"house": "items", "minigame": "games", "pipe": "pipe"}.get(type, type)
	var id := base
	var k := 2
	while not map.node(id).is_empty():
		id = "%s%d" % [base, k]
		k += 1
	return id


func _unused_level() -> String:
	var used := {}
	for n: Dictionary in map.nodes:
		used[str(n.get("level", ""))] = true
	for f in level_files():
		if not used.has(f):
			return f
	return ""


func _unused_minigame() -> String:
	var names := minigame_names()
	for g in names:
		if map.nodes.all(func(n: Dictionary) -> bool: return str(n.get("game", "")) != g):
			return g
	return names[0] if not names.is_empty() else "coin_rush"


func _place_node(type: String, c: Vector2i) -> void:
	if node_index_at(c) >= 0:
		_start_drag("node", node_index_at(c))
		return
	if entity_index_at(c) >= 0:
		_say("Nodes and entities can't share a cell")
		return
	if not map.in_bounds(c.x, c.y):
		return
	if not map.has_ground(c.x, c.y):
		_say("Nodes go on land - paint some ground first")
		return
	_snapshot()
	if type == "start":
		for i in map.nodes.size():
			if map.nodes[i].get("type") == "start":
				map.nodes[i].cell = [c.x, c.y]
				_changed()
				_start_drag("node", i)
				_drag_snapped = true
				_say("Moved the Start")
				return
	var n := {"id": _new_id(type), "type": type, "cell": [c.x, c.y]}
	match type:
		"level": n["level"] = _unused_level()
		"house": n["kind"] = "items"
		"minigame": n["game"] = _unused_minigame()
		"pipe": n["to"] = ""
	map.nodes.append(n)
	_changed()
	_start_drag("node", map.nodes.size() - 1)
	_drag_snapped = true
	_say(NODE_HELP.get(type, ""))


## What a ? block placed now holds ("" the usual cycle): the last one picked in a block's panel.
var block_power := ""


func _place_prop(type: String, c: Vector2i) -> void:
	if entity_index_at(c) >= 0:
		_say("Props and entities can't share a cell")
		return
	var pi := prop_index_at(c)
	if pi >= 0:
		var other := str(map.props[pi].get("type", ""))
		# a coin and a ? block can share a cell; anything else selects what's there
		if other == type or not (type in ["coin", "block"] and other in ["coin", "block"]):
			_start_drag("prop", pi)
			return
	if not map.in_bounds(c.x, c.y):
		return
	if not map.has_ground(c.x, c.y):
		_say("Props go on land")
		return
	_snapshot()
	var p := {"type": type, "cell": [c.x, c.y]}
	if type == "decor":
		p["pic"] = decor_pic
	elif type == "block" and block_power != "":
		p["power"] = block_power
	elif type == "sign":
		p["text"] = "This way!"
	map.props.append(p)
	_changed()
	_start_drag("prop", map.props.size() - 1)
	_drag_snapped = true


func _place_entity(type: String, c: Vector2i) -> void:
	var ei := entity_index_at(c)
	if ei >= 0:
		_start_drag("entity", ei)
		return
	if node_index_at(c) >= 0 or prop_index_at(c) >= 0:
		_say("Entities need a clear cell")
		return
	if not map.in_bounds(c.x, c.y):
		return
	if not map.has_ground(c.x, c.y):
		_say("Entities go on land")
		return
	var entry: Dictionary = Catalog.TYPES.get(type, {})
	if entry.is_empty():
		push_warning("World Editor: unknown entity type '%s'" % type)
		return
	_snapshot()
	var entity := Catalog.defaults(type)
	entity["type"] = type
	entity["cell"] = [c.x, c.y]
	if type == "arena":  # (a map's arena is in cells round its middle, not a level's tiles)
		entity["w"] = MapArenas.DEFAULT_W
		entity["h"] = MapArenas.DEFAULT_H
	entity["elevation"] = map.height_at(c.x, c.y)
	map.entities.append(entity)
	_changed()
	_start_drag("entity", map.entities.size() - 1)
	_drag_snapped = true


func _start_drag(kind: String, i: int) -> void:
	_select(kind, i)
	_drag = selected.duplicate()
	_drag_snapped = false


func _move_dragged(c: Vector2i) -> void:
	if _drag.is_empty() or not map.in_bounds(c.x, c.y) or not map.has_ground(c.x, c.y):
		return
	var list: Array = map.nodes if _drag.kind == "node" else map.props if _drag.kind == "prop" else map.entities
	if int(_drag.i) >= list.size():
		return
	var d: Dictionary = list[_drag.i]
	if map.node_cell(d) == c or (_drag.kind == "node" and node_index_at(c) >= 0):
		return
	if _drag.kind == "entity" and (entity_index_at(c) >= 0 or node_index_at(c) >= 0 or prop_index_at(c) >= 0):
		return
	if _drag.kind == "prop" and entity_index_at(c) >= 0:
		return
	if _drag.kind == "node" and entity_index_at(c) >= 0:
		return
	if not _drag_snapped:
		_snapshot()
		_drag_snapped = true
	d.cell = [c.x, c.y]
	if _drag.kind == "entity":
		d["elevation"] = map.height_at(c.x, c.y)
	_changed()
	_show_inspector()


func _delete_selected() -> void:
	if selected.is_empty():
		return
	if selected.kind == "node":
		_delete_node(selected.i)
	elif selected.kind == "prop":
		_delete_prop(selected.i)
	else:
		_delete_entity(selected.i)


func _delete_node(i: int) -> void:
	_snapshot()
	var id := str(map.nodes[i].get("id", ""))
	map.nodes.remove_at(i)
	map.paths = map.paths.filter(func(pr: Variant) -> bool:
		return pr is Array and (pr as Array).size() >= 2 and str(pr[0]) != id and str(pr[1]) != id)
	_say("Deleted \"%s\" and its paths" % id)
	selected = {}
	_changed()
	_show_inspector()


func _delete_prop(i: int) -> void:
	_snapshot()
	map.props.remove_at(i)
	selected = {}
	_changed()
	_show_inspector()


func _delete_entity(i: int) -> void:
	_snapshot()
	map.entities.remove_at(i)
	selected = {}
	_changed()
	_show_inspector()


# --- paths -------------------------------------------------------------------

func path_index(a: String, b: String) -> int:
	for i in map.paths.size():
		var pr: Variant = map.paths[i]
		if pr is Array and (pr as Array).size() >= 2 and str(pr[0]) == a and str(pr[1]) == b:
			return i
	return -1


## Drag from a to b: a new path (a unlocks b); the same drag again removes it,
## and dragging an existing path the other way flips it.
func _toggle_path(a: String, b: String) -> void:
	_snapshot()
	var same := path_index(a, b)
	var back := path_index(b, a)
	if same >= 0:
		map.paths.remove_at(same)
		_say("Removed the path from \"%s\" to \"%s\"" % [a, b])
	elif back >= 0:
		map.paths[back] = [a, b]
		_say("Flipped: clearing \"%s\" now unlocks \"%s\"" % [a, b])
	else:
		map.paths.append([a, b])
		if carve:
			var way := _carve(a, b)
			if not way.is_empty():  # (its rail follows the road: [a, b, corners])
				map.paths[map.paths.size() - 1] = [a, b, way[0]]
		_say("Clearing \"%s\" now unlocks \"%s\"" % [a, b])
	_changed()
	_check_now()
	_show_inspector()


## A road under a path's rail: path on land, a bridge over water. On an open island (one with hills) it winds
## round cliffs and water (TerrainTools.road) and returns the corners its rail follows.
func _carve(a: String, b: String) -> Array:
	var na := map.node(a)
	var nb := map.node(b)
	if na.is_empty() or nb.is_empty():
		return []
	if map.has_relief():
		var corners: Variant = TerrainTools.road(map, map.node_cell(na), map.node_cell(nb), gen_seed)
		if corners != null:
			return [corners]  # (wrapped: an empty list of corners is still a road, straight)
	for c in MapData.route(map.node_cell(na), map.node_cell(nb)):
		var g := map.ground_at(c.x, c.y)
		if g == ".":
			map.set_ground(c.x, c.y, "b")
		elif ROADS.contains(g):
			map.set_ground(c.x, c.y, "p")
	return []


## The path whose rail crosses `c` (between its ends first, then at an end).
func path_through(c: Vector2i) -> int:
	for ends in [false, true]:
		for i in range(map.paths.size() - 1, -1, -1):
			var pr: Variant = map.paths[i]
			if not pr is Array or (pr as Array).size() < 2:
				continue
			var a := map.node(str(pr[0]))
			var b := map.node(str(pr[1]))
			if a.is_empty() or b.is_empty():
				continue
			var cells := MapData.route(map.node_cell(a), map.node_cell(b))
			if not ends:
				cells = cells.slice(1, cells.size() - 1)
			if cells.has(c):
				return i
	return -1


func _remove_path(i: int) -> void:
	_snapshot()
	var pr: Array = map.paths[i]
	map.paths.remove_at(i)
	_say("Removed the path from \"%s\" to \"%s\"" % [pr[0], pr[1]])
	_changed()
	_check_now()
	_show_inspector()


func _flip_path(i: int) -> void:
	_snapshot()
	var pr: Array = map.paths[i]
	map.paths[i] = [pr[1], pr[0]]
	_changed()
	_check_now()
	_show_inspector()


func _rename(i: int, new_id: String) -> void:
	var n: Dictionary = map.nodes[i]
	var old := str(n.get("id", ""))
	new_id = new_id.strip_edges()
	if new_id == old:
		return
	if new_id == "" or not map.node(new_id).is_empty():
		_say("\"%s\" is %s" % [new_id, "empty" if new_id == "" else "taken - names must be unique"])
		_show_inspector()
		return
	_snapshot()
	map.rename_node(old, new_id)
	_changed()
	_check_now()
	_say("Renamed \"%s\" to \"%s\" (its paths follow)" % [old, new_id])
	_show_inspector()


# ============================================================================
# Input
# ============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if map == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_pad_cursor = false
		if mb.pressed:
			_unfocus()  # a click on the map hands the keys back from any text field
		var c := cell_of(get_global_mouse_position())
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
				else:
					_stroke.clear()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_pad_cursor = false
		if not _touch_press.is_empty() and mm.position.distance_to(_touch_press.pos) > 10.0:
			_commit_touch_press()
		if _panning:
			cam.position -= mm.relative / cam.zoom.x
			_canvas_dirty = true
		_hover_to(cell_of(get_global_mouse_position()))
	elif event is InputEventKey and event.pressed and not event.echo:
		_key(event as InputEventKey)


func _hover_to(c: Vector2i) -> void:
	if c == hover:
		return
	hover = c
	if _left:
		_drag_left(c)
	elif _right:
		_drag_right(c)
	_update_hover_label()
	overlay.queue_redraw()
	_update_pv_cursor()


func _key(k: InputEventKey) -> void:
	if k.ctrl_pressed:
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
		return
	if MODE_KEYS.has(k.keycode):
		_set_mode(MODE_KEYS[k.keycode])
		return
	match k.keycode:
		KEY_F1:
			_help.visible = not _help.visible
		KEY_F5:
			_play_map()
		KEY_F6:
			_play_map(hover)
		KEY_DELETE, KEY_BACKSPACE:
			if _area.has_area():
				_clear_area()
			else:
				_delete_selected()
		KEY_G:
			_toggle("grid")
		KEY_H:
			if _pasting:
				_mirror_clipboard()
			else:
				_toggle("heights")
		KEY_K:
			_toggle("links")
		KEY_J:
			_toggle("jump")
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			_nudge({KEY_LEFT: Vector2i.LEFT, KEY_RIGHT: Vector2i.RIGHT, KEY_UP: Vector2i.UP, KEY_DOWN: Vector2i.DOWN}[k.keycode])
		KEY_HOME:
			_frame_map()
			if _pv_keys():
				_frame_preview()
		KEY_V:
			_cycle_preview()
		KEY_ENTER, KEY_KP_ENTER:
			_enter_fly()
		KEY_F2:
			_toggle_full()
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			brush = clampi(brush + (1 if k.keycode == KEY_BRACKETRIGHT else -1), 1, 5)
			_update_tool_label()
			overlay.queue_redraw()
		KEY_MINUS, KEY_KP_SUBTRACT, KEY_EQUAL, KEY_KP_ADD:
			_set_height_value(height_value + (1 if k.keycode in [KEY_EQUAL, KEY_KP_ADD] else -1))
		KEY_ESCAPE:
			if _help.visible:
				_help.visible = false
			elif _pv_full:
				_toggle_full()
			elif _pasting:
				_pasting = false
			elif _area.has_area():
				_area = Rect2i()
			elif _path_from != "":
				_path_from = ""
			else:
				_set_tool("select")
				_select("", -1)
			overlay.queue_redraw()
		_:
			var n := k.keycode - KEY_1 if k.keycode >= KEY_1 and k.keycode <= KEY_9 else -1
			var quick := _quick_tools()
			if n >= 0 and n < quick.size():
				_set_tool(quick[n])


func _quick_tools() -> Array[String]:
	return ["g:" + _base_ground(), "g:p", "g:b", "g:.", "h:+", "h:-", "n:level", "path", "select"]


## Editing together online (EditorShare): this island's document for it, and theirs coming in.
var share: EditorShare
var _share_btn: Button


func get_doc() -> Dictionary:
	return map.to_dict()


func set_doc(d: Dictionary, note: String) -> void:
	if note != "":
		_open_dict(d, "")
		_say("Editing together: " + note + " (Save keeps your own copy)")
		if _share_btn != null:
			_share_btn.button_pressed = true
		return
	map.load_dict(d)
	_changed()
	_refresh_palette_icons()


func _toggle_share() -> void:
	if share.on:
		share.stop()
		_say("Not sharing any more")
	else:
		share.start()
		_say("Sharing this island: everyone in your online game who opens the Island Editor edits it with you")
	_share_btn.button_pressed = share.on


func _process(delta: float) -> void:
	if not _touch_press.is_empty() and Time.get_ticks_msec() - int(_touch_press.t) > TOUCH_WAIT and not _touch.multi:
		_commit_touch_press()  # (one finger, held still: the tool)
	if share == null:
		share = EditorShare.new(self, "island")
	if _share_btn != null:
		_share_btn.visible = Net.is_online()
	share.step(delta, hover, tool_name(tool))
	if share.on and not share.peers.is_empty():
		overlay.queue_redraw()
	_pad_input(delta)
	if _check_t >= 0.0:
		_check_t -= delta
		if _check_t < 0.0:
			_check_now()
	_pv_update_mode(delta)
	if _canvas_dirty:
		_canvas_dirty = false
		canvas.refresh()
		overlay.queue_redraw()
		if _minimap != null:
			_minimap.stale = true
	if preview_mode > 0 and _preview_t >= 0.0:
		_preview_t -= delta
		if _preview_t < 0.0:
			_rebuild_preview(true)
	if preview_mode > 0 and _pv_whole_t >= 0.0 and _preview_t < 0.0:
		_pv_whole_t -= delta
		if _pv_whole_t < 0.0:
			_rebuild_preview()
	if dirty:
		_autosave_t += delta
		if _autosave_t >= AUTOSAVE_EVERY:
			_autosave()
	if _typing():
		return
	if _pv_fly:
		_fly_step(delta, _fly_keys())
		return
	var v := LevelEditor._pan_keys(selected.is_empty())
	if _pv_keys():
		if v != Vector2.ZERO and not Input.is_key_pressed(KEY_CTRL):
			var along := Basis(Vector3.UP, _pv_yaw) * Vector3(v.x, 0.0, v.y)
			_pv_focus += along.limit_length(1.0) * _pv_dist * 0.8 * delta
			_update_preview_camera()
		return
	if v != Vector2.ZERO and not Input.is_key_pressed(KEY_CTRL):
		cam.position += v.limit_length(1.0) * 900.0 * delta / cam.zoom.x
		canvas.queue_redraw()
		overlay.queue_redraw()


func _zoom_at(f: float) -> void:
	var before := get_global_mouse_position()
	var z := clampf(cam.zoom.x * f, 0.15, 2.5)
	cam.zoom = Vector2(z, z)
	cam.position += before - get_global_mouse_position()
	canvas.queue_redraw()
	overlay.queue_redraw()


## Fit the whole map in the space between the side panels.
func _frame_map() -> void:
	var area := _center_rect()
	var z := clampf(minf(area.size.x / (map.width * CELL_PX + 128.0), area.size.y / (map.depth * CELL_PX + 128.0)), 0.15, 2.5)
	cam.zoom = Vector2(z, z)
	var screen_mid := DisplayLayout.viewport_size(self) * 0.5
	cam.position = Vector2(map.width, map.depth) * CELL_PX * 0.5 - (area.get_center() - screen_mid) / z
	_canvas_dirty = true


var _top_h := 0.0  # the top bar's height as laid out (it wraps onto a second row when the window's narrow)


func _center_rect() -> Rect2:
	var top := maxf(_px(TOPBAR_H), _top_h)
	var view := DisplayLayout.viewport_size(self)
	return Rect2(_px(PANEL_W), top, view.x - _px(PANEL_W) - _px(INSPECTOR_W), view.y - top)


func _press_left(c: Vector2i, shift: bool, alt := false) -> void:
	if _pasting:
		_paste_at(c)
		_pasting = shift  # (Shift keeps pasting)
		overlay.queue_redraw()
		return
	if alt or mode == "pick":
		_pick(c)
		return
	if mode == "area":
		_area_start = c
		_area = Rect2i(c, Vector2i.ONE)
		overlay.queue_redraw()
		return
	if tool.begins_with("s:"):  # (the hills: a soft round brush over the relief)
		_snapshot()
		_flat_target = TerrainTools.relief_near(map, Vector2(c) + Vector2(0.5, 0.5))
		_sculpt(c, false)
		return
	if tool == "a:place":
		_add_place(c)
		return
	if tool == "w:woods":
		_snapshot()
		_scatter_seed += 1
		_woods(c, false)
		return
	if _terrain_tool():
		_snapshot()
		_stroke.clear()
		if shift or mode == "rect" or mode == "box":
			_rect_start = c
		elif mode == "replace":
			_say("Replaced %d cells" % _replace_all(c))
		elif mode == "line":
			_line_start = c
		elif mode == "fill":
			var n := _flood(c)
			_say("Filled %d cells" % n if n < MAX_FILL else "Filled %d cells (that's the most at once)" % n)
		else:
			_paint_cells(brush_cells(c))
		overlay.queue_redraw()
		return
	if tool == "path":
		var n := map.node_at(c)
		if n.is_empty():
			_say("Paths go between nodes: press on one and drag to the node it unlocks")
		else:
			_path_from = str(n.get("id", ""))
			_say("Drag to the node clearing \"%s\" unlocks" % _path_from)
	elif tool == "select":
		var ni := node_index_at(c)
		var pi := prop_index_at(c)
		var ei := entity_index_at(c)
		if ei >= 0:
			_start_drag("entity", ei)
		elif ni >= 0:
			_start_drag("node", ni)
		elif pi >= 0:
			_start_drag("prop", pi)
		else:
			_select("", -1)
	elif tool.begins_with("n:"):
		_place_node(tool.substr(2), c)
	elif _scattering():
		_snapshot()
		_scatter_seed += 1
		_scatter(c)
	elif tool.begins_with("o:"):
		_place_prop(tool.substr(2), c)
	elif tool.begins_with("e:"):
		_place_entity(tool.substr(2), c)
	overlay.queue_redraw()


func _drag_left(c: Vector2i) -> void:
	if _area_start.x >= 0:
		_area = _rect_of(_area_start, c)
		overlay.queue_redraw()
		return
	if _scattering():
		_scatter(c)
		return
	if tool.begins_with("s:"):
		_sculpt(c, false)
		return
	if tool == "w:woods":
		_woods(c, false)
		return
	if _terrain_tool():
		if _rect_start.x < 0 and _line_start.x < 0 and mode == "brush":
			_paint_cells(brush_cells(c))
		return
	if not _drag.is_empty():
		_move_dragged(c)


func _release_left(c: Vector2i) -> void:
	_area_start = Vector2i(-1, -1)
	if _rect_start.x >= 0:
		_paint_cells(box_cells(_rect_start, c) if mode == "box" else rect_cells(_rect_start, c))
		_rect_start = Vector2i(-1, -1)
	if _line_start.x >= 0:
		_paint_cells(line_brush_cells(_line_start, c))
		_line_start = Vector2i(-1, -1)
	if _path_from != "":
		var n := map.node_at(c)
		if not n.is_empty() and str(n.get("id", "")) != _path_from:
			_toggle_path(_path_from, str(n.get("id", "")))
		_path_from = ""
	var was_terrain := not _stroke.is_empty() or _terrain_tool()
	_drag = {}
	_drag_snapped = false
	_stroke.clear()
	if selected.is_empty() and was_terrain:
		_check_now()
		_show_inspector()  # the problems list follows the edit
	overlay.queue_redraw()


func _press_right(c: Vector2i) -> void:
	if _path_from != "":
		_path_from = ""
		overlay.queue_redraw()
		return
	if tool.begins_with("s:"):
		_snapshot()
		_sculpt(c, true)
		return
	if tool == "a:place":
		_remove_place(c)
		return
	if tool == "w:woods":
		_snapshot()
		_woods(c, true)
		return
	if _terrain_tool():
		_snapshot()
		_stroke.clear()
		if mode == "fill":
			_flood(c, true)
		else:
			_paint_cells(brush_cells(c), true)
		return
	if tool == "path":
		var i := path_through(c)
		if i >= 0:
			_remove_path(i)
		return
	if _scattering():
		_snapshot()
		var gone := _scatter(c, true)
		_say("Cleared %d %s" % [gone, PROP_NAMES.get(tool.substr(2), "prop") + ("" if gone == 1 else "s")])
		return
	var ei := entity_index_at(c)
	if ei >= 0:
		_delete_entity(ei)
		return
	var ni := node_index_at(c)
	if ni >= 0:
		_delete_node(ni)
		return
	var pi := prop_index_at(c)
	if pi >= 0:
		_delete_prop(pi)
		return


func _drag_right(c: Vector2i) -> void:
	if tool.begins_with("s:"):
		_sculpt(c, true)
	elif tool == "w:woods":
		_woods(c, true)
	elif _terrain_tool() and mode != "fill":
		_paint_cells(brush_cells(c), true)
	elif _scattering():
		_scatter(c, true)


func _set_tool(t: String) -> void:
	tool = t
	_unfocus()
	for k in _palette_buttons:
		(_palette_buttons[k] as Button).button_pressed = k == t
	_path_from = ""
	_update_tool_label()
	if t.begins_with("n:"):
		_say(NODE_HELP.get(t.substr(2), ""))
	elif t.begins_with("o:"):
		_say(PROP_HELP.get(t.substr(2), ""))
	elif t.begins_with("e:"):
		_say(str(Catalog.TYPES.get(t.substr(2), {}).get("help", "")))
	elif t == "path":
		_say("Drag from a node to the node it unlocks. Right-click a rail to remove it.")
	if overlay != null:
		overlay.queue_redraw()


func _set_mode(m: String) -> void:
	mode = m
	for k in _mode_buttons:
		(_mode_buttons[k] as Button).button_pressed = k == m
	_update_tool_label()
	if overlay != null:
		overlay.queue_redraw()


func _set_height_value(h: int) -> void:
	height_value = clampi(h, MapData.MIN_HEIGHT, MapData.MAX_HEIGHT)
	if _height_spin != null and int(_height_spin.value) != height_value:
		_height_spin.set_value_no_signal(height_value)
	_set_tool("h:=")


func tool_name(t: String) -> String:
	if t.begins_with("g:"):
		for row in MapData.GROUNDS:
			if row[0] == t.substr(2):
				return row[1]
	elif t.begins_with("n:"):
		return NODE_NAMES.get(t.substr(2), t.substr(2))
	elif t.begins_with("o:"):
		return PROP_NAMES.get(t.substr(2), t.substr(2))
	elif t.begins_with("e:"):
		return _entity_name(t.substr(2))
	if t.begins_with("s:"):
		return str(TerrainTools.OP_NAMES.get(t.substr(2), t.substr(2)))
	if t == "a:place":
		return "Places"
	if t == "w:woods":
		return "Woods"
	match t:
		"h:+": return "Raise"
		"h:-": return "Lower"
		"h:~": return "Smooth"
		"h:r": return "Ramp"
		"h:x": return "Sharp"
		"h:a": return "Auto slope"
		"h:=": return "Set height %d" % height_value
		"path": return "Paths"
		"select": return "Select"
	return t


func _update_tool_label() -> void:
	if _tool_label == null:
		return
	var how := ""
	if _terrain_tool():
		how = "  -  %s%s" % [MODE_NAMES[mode], (" %d" % brush) if mode in ["brush", "line"] and brush > 1 else ""]
	elif _scattering():
		how = "  -  Scatter %d" % brush
	_tool_label.text = tool_name(tool) + how
	for n: int in _size_buttons:
		(_size_buttons[n] as Button).set_pressed_no_signal(n == brush)


func _update_hover_label() -> void:
	if _hover_label == null or map == null:
		return
	if not map.in_bounds(hover.x, hover.y):
		_hover_label.text = ""
		return
	var g := map.ground_at(hover.x, hover.y)
	var text := "(%d, %d)  %s" % [hover.x, hover.y, tool_name("g:" + g)]
	if g != ".":
		text += ", height %d" % map.height_at(hover.x, hover.y)
	var n := map.node_at(hover)
	if not n.is_empty():
		text += "   %s \"%s\"" % [NODE_NAMES.get(str(n.get("type", "")), "?"), str(n.get("id", ""))]
	_hover_label.text = text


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
	if pads.is_empty() or map == null:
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
				_pad_repeat = 0.08
				_pad_move(dir)
	_pad_dir = dir
	var look := InputHub.shaped(InputHub.raw_stick(d, true), InputHub.deadzone(true, true))
	if look.length() > 0.0:
		cam.position += look * 1000.0 * delta / cam.zoom.x
		_canvas_dirty = true
	var lt := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
	var rt := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
	if lt > 0.5 or rt > 0.5:
		var z := clampf(cam.zoom.x * (1.0 + (rt - lt) * 1.2 * delta), 0.15, 2.5)
		cam.zoom = Vector2(z, z)
		_canvas_dirty = true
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
		_stroke.clear()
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
	if _pad_pressed(d, JOY_BUTTON_START):
		_play_map()
	if _pad_pressed(d, JOY_BUTTON_BACK):
		_help.visible = not _help.visible


func _pad_move(dir: Vector2i) -> void:
	if not _pad_cursor:
		_pad_cursor = true
		hover = cell_of(cam.position)
	var c := hover + dir
	c = Vector2i(clampi(c.x, 0, map.width - 1), clampi(c.y, 0, map.depth - 1))
	_hover_to(c)
	var half := get_viewport_rect().size * 0.5 / cam.zoom.x
	var at := cell_center(c)
	var inner := Rect2(cam.position - half * 0.6, half * 1.2)
	if not inner.has_point(at):
		cam.position += at - (at.clamp(inner.position, inner.end))
		_canvas_dirty = true


# ============================================================================
# 3D preview
# ============================================================================

func _cycle_preview() -> void:
	_set_preview((preview_mode + 1) % 3)


func _set_preview(m: int) -> void:
	preview_mode = m
	if m == 0:
		_exit_fly()
		_pv_full = false
	_layout_preview()
	if preview_mode > 0:
		_rebuild_preview()
	Session.set_setting("world_editor_view", m)  # (it opens the way you left it: 3D by default)
	_update_pv_cursor()
	var big := "Building in 3D: left uses the tool, right erases, middle drag turns (V: 2D map)" if edit_3d \
		else "Big 3D preview: drag to turn, wheel to zoom (V: 2D map)"
	if Session.phone_web():  # (a finger: no right or middle button, no keyboard)
		big = "Building in 3D: tap uses the tool (Erase is in the tools)" if edit_3d else "Big 3D preview: drag to turn"
	_say(["The 2D map (V: 3D beside it)", "3D beside the map (V: big 3D)", big][m])


## The 3D view: build in it, or just look (its "Edit in 3D" switch).
func _set_edit_3d(on: bool) -> void:
	edit_3d = on
	Session.set_setting("world_editor_edit3d", on)
	if _pv_edit_btn != null:
		_pv_edit_btn.button_pressed = on
	if _pv_hint != null and not _pv_fly:
		_pv_hint.text = EDIT_HINT if on else PV_HINT
	_update_pv_cursor()
	_say("Building in the 3D view" if on else "The 3D view only looks (left drag turns it)")


## The map cell under a point of the 3D view (its own pixels), or (-99, -99): the camera's ray walked
## over the diorama until it's under a cell's top; past the map's edge, where it meets the sea.
func _pick_cell(at: Vector2) -> Vector2i:
	if _pv_cam == null or map == null:
		return Vector2i(-99, -99)
	var k := Vector2(_pv_vp.size) / _preview.size if _preview.size.x > 0.0 else Vector2.ONE
	var from := _pv_cam.project_ray_origin(at * k)
	var dir := _pv_cam.project_ray_normal(at * k)
	var step := MapData.CELL * 0.12
	var top := float(MapData.MAX_HEIGHT) * MapData.STEP + 0.5
	if map.has_relief():  # (the hills reach higher than any cell)
		top += 120.0 * MapData.STEP
	var t := 0.0
	if from.y > top and dir.y < 0.0:
		t = (from.y - top) / -dir.y  # (straight down to the tallest ground first)
	for i in 4000:
		var p := from + dir * t
		var c := map.cell_of(p)
		if map.in_bounds(c.x, c.y) and p.y <= (map.surface_y(p) if map.has_relief() and map.has_land(c.x, c.y) else map.height_at(c.x, c.y) * MapData.STEP) + 0.02:
			return c
		if p.y < MapData.MIN_HEIGHT * MapData.STEP - 1.0:
			return c if map.in_bounds(c.x, c.y) else Vector2i(-99, -99)
		t += step
	return Vector2i(-99, -99)


## The lit cells on the diorama: the brush's (or the one cell) under the mouse, at their tops.
func _update_pv_cursor() -> void:
	if _pv_vp == null:
		return
	pv_wake()
	for i in range(_pv_cursor.size() - 1, -1, -1):  # (gone with a rebuilt preview)
		if not is_instance_valid(_pv_cursor[i]):
			_pv_cursor.remove_at(i)
	var cells: Array[Vector2i] = []
	if edit_3d and preview_mode > 0 and not _pv_fly and map != null and map.in_bounds(hover.x, hover.y):
		if tool.begins_with("s:"):  # (the hill brush: the round patch it reaches)
			var r := 1.2 + brush * 1.4
			for dz in range(-ceili(r), ceili(r) + 1):
				for dx in range(-ceili(r), ceili(r) + 1):
					if Vector2(dx, dz).length() < r and map.in_bounds(hover.x + dx, hover.y + dz):
						cells.append(hover + Vector2i(dx, dz))
		elif (_terrain_tool() and mode == "brush") or _scattering() or tool == "w:woods":
			cells = brush_cells(hover)
		else:
			cells = [hover]
	while _pv_cursor.size() < cells.size():
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(MapData.CELL * 0.96, 0.12, MapData.CELL * 0.96)
		mi.mesh = box
		if _pv_cursor_mat == null:
			_pv_cursor_mat = StandardMaterial3D.new()
			_pv_cursor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_pv_cursor_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_pv_cursor_mat.albedo_color = Color(1.0, 0.92, 0.35, 0.45)
			_pv_cursor_mat.no_depth_test = true
		mi.material_override = _pv_cursor_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pv_vp.add_child(mi)
		_pv_cursor.append(mi)
	for i in _pv_cursor.size():
		var mi := _pv_cursor[i]
		mi.visible = i < cells.size()
		if mi.visible:
			mi.position = map.cell_top(cells[i]) + Vector3(0, 0.08, 0)


func _layout_preview() -> void:
	if _preview == null:
		return
	pv_wake()  # (resized: drawn again at its new size)
	_preview.visible = preview_mode > 0
	canvas.visible = visible and preview_mode < 2 and not _pv_full  # (covered by the big 3D view: not drawn under it)
	var area := _center_rect()
	if _pv_full:
		_preview.position = Vector2.ZERO
		_preview.size = DisplayLayout.viewport_size(self)
		_preview.move_to_front()
		return
	_ui_root.move_child(_preview, _pv_layer)  # (under the minimap and the help sheet)
	if preview_mode == 1:
		var size := area.size * Vector2(0.44, 0.42)
		_preview.position = area.end - size - Vector2(_px(16), _px(64))
		_preview.size = size
	elif preview_mode == 2:
		_preview.position = area.position + Vector2(8, 8)
		_preview.size = area.size - Vector2(16, _px(64))


## Beside the 2D map, the 3D view is drawn only for a moment after something in it changes (built, patched, its
## camera or the cursor moved, the mouse over it): the rest of the time it holds its last picture, so a big island
## in 3D doesn't slow the 2D editing. Big, full screen or flying, it's drawn all the time.
var _pv_awake_t := 0.0
const PV_AWAKE := 0.6


func pv_wake() -> void:
	_pv_awake_t = PV_AWAKE


func _pv_update_mode(delta: float) -> void:
	if _pv_vp == null:
		return
	_pv_awake_t -= delta
	var live := preview_mode == 2 or _pv_full or _pv_fly or _pv_awake_t > 0.0
	var want := SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_DISABLED
	if _pv_vp.render_target_update_mode != want:
		_pv_vp.render_target_update_mode = want


## The 3D view built again from the map. `patch`: an edit to the ground only (heights, grounds, the hills) just
## rebuilds the terrain and grass chunks it touched (a whole island takes about a second to build; a chunk a
## few hundredths), and the whole view follows once you pause if the edit moved ground under something.
func _rebuild_preview(patch := false) -> void:
	_preview_t = -1.0
	if _pv_root == null:
		return
	if patch and _patch_preview():
		pv_wake()
		return
	_pv_whole_t = -1.0
	for c in _pv_root.get_children():
		c.queue_free()
	for n in _pv_env:
		n.queue_free()
	_pv_env = MapBuilder.environment(map.theme, map.skybox())
	for n in _pv_env:
		if n is DirectionalLight3D:
			(n as DirectionalLight3D).directional_shadow_max_distance = maxf(map.width, map.depth) * MapData.CELL * 1.5
		if n is WorldEnvironment and (n as WorldEnvironment).environment != null:
			# (no haze: the game's fog is for its camera close in; from up here over the whole island it'd whiten it)
			var env := (n as WorldEnvironment).environment
			env.fog_enabled = false
			env.volumetric_fog_enabled = false
		_pv_vp.add_child(n)
	MapBuilder.build(_pv_root, map, {"collide": false, "chunked": true})
	pv_wake()
	_pv_snap = _snap(map)
	if not _pv_framed:
		_frame_preview()
	if not _pv_fly:  # (flying, the camera's where you put it)
		_update_preview_camera()


## What the 3D view is built from: the ground's rows (heights, grounds, the hills' corners), and everything else
## as one fingerprint.
static func _snap(m: MapData) -> Dictionary:
	var d := m.to_dict()
	var out := {"height": d.get("height", []), "ground": d.get("ground", []), "relief": d.get("relief", []),
		"sea": m.sea_y()}
	for k in ["height", "ground", "relief"]:
		d.erase(k)
	out["rest"] = var_to_str(d).hash()
	return out


## Patches the 3D view for a ground-only edit: true if it did (false: build it whole).
func _patch_preview() -> bool:
	var root := _pv_root.get_node_or_null("TerrainChunks")
	if _pv_snap.is_empty() or root == null:
		return false
	var now := _snap(map)
	if now.rest != _pv_snap.rest or not is_equal_approx(float(now.sea), float(_pv_snap.sea)) 			or (now.height as Array).size() != (_pv_snap.height as Array).size() 			or (now.relief as Array).size() != (_pv_snap.relief as Array).size():
		return false
	var lo := Vector2i(1 << 20, 1 << 20)
	var hi := Vector2i(-1, -1)
	for key in ["height", "ground"]:
		var a: Array = _pv_snap[key]
		var b: Array = now[key]
		for z in b.size():
			var ra := str(a[z])
			var rb := str(b[z])
			if ra == rb:
				continue
			if ra.length() != rb.length():
				return false
			for x in rb.length():
				if ra[x] != rb[x]:
					if key == "ground" and (ra[x] in [MapData.POOL, MapData.CRUMBLE] or rb[x] in [MapData.POOL, MapData.CRUMBLE]):
						return false  # (a pool's water, a crumble slab: their own pieces)
					lo = Vector2i(mini(lo.x, x), mini(lo.y, z))
					hi = Vector2i(maxi(hi.x, x), maxi(hi.y, z))
	var ra_rows: Array = _pv_snap.relief
	var rb_rows: Array = now.relief
	for z in rb_rows.size():
		if str(ra_rows[z]) == str(rb_rows[z]):
			continue
		var va := str(ra_rows[z]).split(" ")
		var vb := str(rb_rows[z]).split(" ")
		for x in mini(va.size(), vb.size()):
			if va[x] != vb[x]:  # (a corner: the cells round it)
				lo = Vector2i(mini(lo.x, x - 1), mini(lo.y, z - 1))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, z))
	_pv_snap = now
	if hi.x < 0:
		return true  # (nothing the view shows)
	var dirty := Rect2i(lo, hi - lo + Vector2i.ONE).grow(3)  # (hills round off with their neighbours, two cells out)
	var n := MapBuilder.GRASS_CHUNK
	var grass := _pv_root.get_node_or_null("Grass")
	var first := true
	for cz in range(maxi(dirty.position.y, 0) / n, mini(dirty.end.y - 1, map.depth - 1) / n + 1):
		for cx in range(maxi(dirty.position.x, 0) / n, mini(dirty.end.x - 1, map.width - 1) / n + 1):
			var old := root.get_node_or_null("T_%d_%d" % [cx, cz])
			if old != null:
				old.free()
			root.add_child(MapBuilder.terrain_chunk(map, cx, cz, first))
			first = false
			if grass != null:
				for kind in 2:
					var g := grass.get_node_or_null("G_%d_%d_%d" % [cx, cz, kind])
					if g != null:
						g.free()
				var more := MapBuilder.grass(map, Rect2i(cx * n, cz * n, n, n))
				if more != null:
					for c in more.get_children():
						more.remove_child(c)
						grass.add_child(c)
					more.free()
	if _under_something(dirty):
		_pv_whole_t = PV_PAUSE  # (props, paths, houses stood on the old ground: rebuilt once you pause)
	return true


## Anything built on these cells besides the ground (a prop, a node, an entity, a path between two nodes).
func _under_something(r: Rect2i) -> bool:
	for list: Array in [map.props, map.nodes, map.entities]:
		for item: Dictionary in list:
			if r.has_point(map.node_cell(item)):
				return true
	for path: Array in map.paths:
		if path.size() < 2:
			continue
		var a := map.node(str(path[0]))
		var b := map.node(str(path[1]))
		if a.is_empty() or b.is_empty():
			continue
		var box := Rect2i(map.node_cell(a), Vector2i.ONE).expand(map.node_cell(b))
		if path.size() > 2 and path[2] is Array:  # (its bends)
			for w: Variant in path[2]:
				if w is Array and (w as Array).size() >= 2:
					box = box.expand(Vector2i(int(w[0]), int(w[1])))
		if box.grow(1).intersects(r):
			return true
	return false


## The whole map, from the usual angle.
func _frame_preview() -> void:
	_pv_framed = true
	_pv_focus = Vector3(map.width * MapData.CELL * 0.5, 0.0, map.depth * MapData.CELL * 0.5)
	_pv_dist = maxf(map.width * MapData.CELL * 0.95, map.depth * MapData.CELL * 1.5) + 6.0
	_pv_yaw = 0.0
	_pv_pitch = PREVIEW_PITCH
	_update_preview_camera()


func _update_preview_camera() -> void:
	pv_wake()
	if _pv_cam == null:
		return
	var dir := Vector3(sin(_pv_yaw) * cos(_pv_pitch), sin(_pv_pitch), cos(_pv_yaw) * cos(_pv_pitch))
	_pv_cam.position = _pv_focus + dir * _pv_dist
	_pv_cam.look_at(_pv_focus)


## Do WASD and Home belong to the 3D view just now?
func _pv_keys() -> bool:
	if preview_mode == 0 or _preview == null:
		return false
	return _pv_full or preview_mode == 2 or _preview.get_global_rect().has_point(_preview.get_global_mouse_position())


## In: the mouse looks and WASD flies, from wherever the camera is. A hidden view opens big.
func _enter_fly(hold := false) -> void:
	if _pv_fly:
		return
	if preview_mode == 0:
		_set_preview(2)
	_pv_fly = true
	_pv_hold = hold
	_pv_drag = false
	_pv_pan = false
	Session.mouse_look = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_look()
	if _pv_hint != null:
		_pv_hint.text = FLY_HINT
	_say(FLY_HINT)


## Out: the camera stays put, and turning goes on around what it's looking at.
func _exit_fly() -> void:
	if not _pv_fly:
		return
	_pv_fly = false
	_pv_hold = false
	Session.mouse_look = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var at := _pv_cam.position
	var ahead := -_pv_cam.global_transform.basis.z
	_pv_dist = clampf(at.y / -ahead.y, 2.0, 200.0) if ahead.y < -0.05 else 12.0
	_pv_focus = at + ahead * _pv_dist
	_update_preview_camera()
	if _pv_hint != null:
		_pv_hint.text = PV_HINT
	_say("Left the 3D view")


func _toggle_full() -> void:
	if not _pv_full and preview_mode == 0:
		_set_preview(2)
	_pv_full = not _pv_full
	_layout_preview()
	_say("3D view full screen" if _pv_full else "3D view back in its place")


func _look() -> void:
	_pv_cam.rotation = Vector3(-_pv_pitch, _pv_yaw, 0.0)


## The held keys as x right, y up, z forward.
func _fly_keys() -> Vector3:
	var pressed := func(key: Key) -> float: return float(Input.is_physical_key_pressed(key))
	return Vector3(pressed.call(KEY_D) - pressed.call(KEY_A),
		pressed.call(KEY_E) + pressed.call(KEY_SPACE) - pressed.call(KEY_Q) - pressed.call(KEY_CTRL),
		pressed.call(KEY_W) - pressed.call(KEY_S))


func _fly_step(delta: float, keys: Vector3, fast := Input.is_physical_key_pressed(KEY_SHIFT)) -> void:
	var b := _pv_cam.global_transform.basis
	var move := b.x * keys.x + Vector3.UP * keys.y - b.z * keys.z
	_pv_cam.position += move.limit_length(1.0) * _pv_speed * (FLY_FAST if fast else 1.0) * delta


var _touch := TouchPan.new()


## Two fingers on the 3D view (a phone, a touchscreen): moving together turns it round, spreading or pinching
## zooms - the middle button and the wheel, for a finger. One finger stays the tool (or, just looking, a turn).
func _touch_3d(moved: Vector2, pinch: float) -> void:
	_pv_yaw -= moved.x * ORBIT_TURN * 1.5
	_pv_pitch = clampf(_pv_pitch + moved.y * ORBIT_TURN * 1.5, 0.05, PITCH_MAX)
	if pinch > 0.01:
		_pv_dist = clampf(_pv_dist / pinch, 2.0, 200.0)
	_update_preview_camera()


## While flying the whole keyboard and mouse are the camera's. On a touchscreen two fingers move and
## zoom the map (TouchPan); one finger is the mouse as ever.
func _input(event: InputEvent) -> void:
	if map != null and not _pv_fly and (event is InputEventScreenTouch or event is InputEventScreenDrag or _touch.multi):
		if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed and _touch.touches.size() == 1:
			# (the second finger coming down: over the 3D view the pair turns and zooms it, over the map it pans)
			var mid: Vector2 = ((_touch.touches.values()[0] as Vector2) + (event as InputEventScreenTouch).position) * 0.5
			var over_3d := _preview != null and _preview.is_visible_in_tree() and _preview.get_global_rect().has_point(mid)
			_touch.on_3d = _touch_3d if over_3d else Callable()
		if _touch.handle(event, cam, 0.15, 2.5):
			if _touch.started and _left:  # (the first finger was painting: that stroke ends here)
				_left = false
				_release_left(hover)
			_touch_press = {}  # (...or was about to: two fingers are the view's, nothing gets painted)
			_right = false
			_stroke.clear()
			_canvas_dirty = true
			get_viewport().set_input_as_handled()
			return
	if not _pv_fly:
		return
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_pv_yaw -= mm.relative.x * FLY_LOOK
		_pv_pitch = clampf(_pv_pitch + mm.relative.y * FLY_LOOK, -PITCH_MAX, PITCH_MAX)
		_look()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_pv_speed = clampf(_pv_speed * (1.2 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 2.0, 60.0)
			_say("Fly speed %d" % roundi(_pv_speed))
		elif _pv_hold and mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			_exit_fly()
	elif event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).keycode:
			KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
				_exit_fly()
			KEY_F, KEY_F2:
				_toggle_full()
			KEY_F1:
				_exit_fly()
				if _pv_full:
					_toggle_full()
				_help.visible = true
	else:
		return
	get_viewport().set_input_as_handled()


func _preview_input(event: InputEvent) -> void:
	pv_wake()
	if edit_3d and not _pv_fly and map != null:
		_preview_edit(event)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_pv_drag = mb.pressed
			MOUSE_BUTTON_MIDDLE:
				_pv_pan = mb.pressed
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					_enter_fly(true)
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_pv_dist = clampf(_pv_dist * (0.9 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 2.0, 200.0)
					_update_preview_camera()
		_preview.accept_event()
	elif event is InputEventMouseMotion and (_pv_drag or _pv_pan):
		var rel := (event as InputEventMouseMotion).relative
		if _pv_pan:
			var b := _pv_cam.global_transform.basis
			_pv_focus += (b.y * rel.y - b.x * rel.x) * _pv_dist * 0.0015
		else:
			_pv_yaw -= rel.x * ORBIT_TURN
			_pv_pitch = clampf(_pv_pitch + rel.y * ORBIT_TURN, 0.05, PITCH_MAX)
		_update_preview_camera()
		_preview.accept_event()


## A finger's press on the 3D view, held back a moment (TOUCH_WAIT, or till it moves or lifts): a second finger
## landing meanwhile makes it a turn or a zoom, and nothing is painted.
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


## Building in the 3D view: the same tools as on the 2D map, on the cell under the mouse.
func _preview_edit(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_pad_cursor = false
		var c := _pick_cell(mb.position)
		if mb.pressed:
			_unfocus()
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if mb.pressed and mb.alt_pressed:
					_pv_orbit = true
				elif not mb.pressed and _pv_orbit and not _left:
					_pv_orbit = false
				elif mb.pressed:
					if map.in_bounds(c.x, c.y) or _pasting:
						if mb.device == InputEvent.DEVICE_ID_EMULATION:  # (a finger: wait - it may be the first of two)
							_touch_press = {"cell": c, "pos": mb.position, "t": Time.get_ticks_msec(), "shift": mb.shift_pressed}
						else:
							hover = c
							_left = true
							_press_left(c, mb.shift_pressed, false)
				elif not _touch_press.is_empty():  # (a quick tap: the tool, once)
					_commit_touch_press()
					_left = false
					_release_left(hover)
				elif _left:
					_left = false
					_release_left(hover)
			MOUSE_BUTTON_RIGHT:
				_right = mb.pressed and map.in_bounds(c.x, c.y)
				if _right:
					hover = c
					_press_right(c)
				else:
					_stroke.clear()
			MOUSE_BUTTON_MIDDLE:
				_pv_orbit = mb.pressed and not mb.shift_pressed
				_pv_pan = mb.pressed and mb.shift_pressed
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					_pv_dist = clampf(_pv_dist * (0.9 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 2.0, 200.0)
					_update_preview_camera()
		_preview.accept_event()
		_update_pv_cursor()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_pad_cursor = false
		if not _touch_press.is_empty() and mm.position.distance_to(_touch_press.pos) > 10.0:
			_commit_touch_press()  # (one finger drawing along: it's the tool after all)
		if _pv_orbit or _pv_pan:
			var rel := mm.relative
			if _pv_pan:
				var b := _pv_cam.global_transform.basis
				_pv_focus += (b.y * rel.y - b.x * rel.x) * _pv_dist * 0.0015
			else:
				_pv_yaw -= rel.x * ORBIT_TURN
				_pv_pitch = clampf(_pv_pitch + rel.y * ORBIT_TURN, 0.05, PITCH_MAX)
			_update_preview_camera()
		else:
			var c := _pick_cell(mm.position)
			if map.in_bounds(c.x, c.y):
				_hover_to(c)
			_update_pv_cursor()
		_preview.accept_event()


# ============================================================================
# UI
# ============================================================================

func _px(v: float) -> float:
	return roundf(v * ui_scale)


## The side panels' grips (EditorPanels): drag one, let go, and the editor lays itself out at that width.
func _panel_grips(top: Control, left: Control, right: Control) -> void:
	var lg := EditorPanels.grip(_ui_root, left, 1, ui_scale, func(w: float) -> void: _panel_width(EditorPanels.LEFT_KEY, w))
	var rg := EditorPanels.grip(_ui_root, right, -1, ui_scale, func(w: float) -> void: _panel_width(EditorPanels.RIGHT_KEY, w))
	top.resized.connect(func() -> void:
		lg.place()
		rg.place())


func _panel_width(key: String, w: float) -> void:
	Session.set_setting(key, roundf(w))
	_set_ui_scale(ui_scale)  # (lays the whole editor out again)
	_say("Panel %d px wide (both editors)" % roundi(w))


func _set_ui_scale(s: float) -> void:
	ui_scale = clampf(snappedf(s, 0.1), 0.8, 1.6)
	Session.set_setting("editor_scale", ui_scale)
	if _ui != null:
		_ui.queue_free()
	_palette_buttons.clear()
	_entity_palette_groups.clear()
	_entity_group_headers.clear()
	_entity_group_bodies.clear()
	_mode_buttons.clear()
	_height_buttons.clear()
	_toggles.clear()
	_size_buttons.clear()
	_build_ui()
	_refresh_file_list()
	_refresh_fields()
	_set_tool(tool)
	_set_mode(mode)
	_show_inspector()
	_layout_preview()
	if preview_mode > 0:
		_rebuild_preview()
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
	_map_list = OptionButton.new()
	_map_list.custom_minimum_size = Vector2(_px(230), _px(40))
	_map_list.item_selected.connect(_on_map_chosen)
	_map_list.tooltip_text = "Open an island"
	_map_list.accessibility_name = "Open an island"
	_tabs_row = _make_tabs()
	bar.add_child(_tabs_row)
	bar.add_child(VSeparator.new())
	bar.add_child(_map_list)
	bar.add_child(_ib("new", "New map", func() -> void: _ask_discard("__new__")))
	bar.add_child(_tb("Save", "save", _save_pressed, "Ctrl+S   (a new name in the box renames this map)"))
	_file_edit = _line("file name", _px(140))
	_file_edit.accessibility_name = "File name for Save as"
	bar.add_child(_file_edit)
	bar.add_child(_tb("Save as", "save_as", _save_as, "Save under the file name typed beside it"))
	bar.add_child(_ib("delete", "Delete this map's file", _delete_pressed))
	_restore_btn = _tb("Restore autosave", "open", _restore_autosave, "Bring back unsaved work from last time")
	_restore_btn.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_restore_btn.visible = false
	bar.add_child(_restore_btn)
	bar.add_child(VSeparator.new())
	bar.add_child(_ib("undo", "Undo  (Ctrl+Z)", undo))
	bar.add_child(_ib("redo", "Redo  (Ctrl+Y)", redo))
	bar.add_child(VSeparator.new())
	bar.add_child(_toggle_btn("grid", "grid", "Grid  (G)", show_grid))
	bar.add_child(_toggle_btn("heights", "heights", "Height numbers on raised ground  (H)", show_heights))
	bar.add_child(_toggle_btn("links", "links", "Lines between switches and what they power, and warps  (K)", show_links))
	bar.add_child(_toggle_btn("jump", "jump", "Jump guide: how far a running jump goes from the cursor  (J)", show_jump))
	bar.add_child(_ib("view3d", "3D preview: off / beside the map / big  (V)", _cycle_preview))
	bar.add_child(VSeparator.new())
	bar.add_child(_ib("zoom_out", "Zoom out", func() -> void: _zoom_center(1.0 / 1.2)))
	bar.add_child(_ib("zoom_in", "Zoom in", func() -> void: _zoom_center(1.2)))
	bar.add_child(_ib("fit", "Show the whole map  (Home)", _frame_map))
	bar.add_child(VSeparator.new())
	bar.add_child(_tb("Map", "map", func() -> void: _select("", -1), "Map properties and problems"))
	bar.add_child(_ib("text_smaller", "Smaller text", func() -> void: _set_ui_scale(ui_scale - 0.1)))
	bar.add_child(_ib("text_bigger", "Bigger text", func() -> void: _set_ui_scale(ui_scale + 0.1)))
	var hc := _ib("contrast", "High contrast: black and white, easier to read", _toggle_contrast)
	hc.toggle_mode = true
	hc.set_pressed_no_signal(contrast)
	bar.add_child(hc)
	bar.add_child(_ib("help", "Every control  (F1)", func() -> void: _help.visible = not _help.visible))
	bar.add_child(VSeparator.new())
	bar.add_child(_tb("Play from here", "play", func() -> void: _play_map(hover), "Start at the cursor  (F6)"))
	var play := _tb("Play this map", "play", _play_map, "Walk the map as it is now; pause there to come back  (F5)")
	if not contrast:
		play.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6))
		play.add_theme_color_override("icon_normal_color", Color(0.6, 1.0, 0.6))
	bar.add_child(play)
	_level_btn = null
	bar.add_child(_tb("Lobby", "lobby", func() -> void: _ask_discard("__lobby__"), "Back to the lobby"))
	_share_btn = _tb("Share", "world", _toggle_share, "Edit this island together with everyone in your online game (host one or join with a room code first)")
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
	for n in [1, 2, 3, 5, 8, 12]:
		var b := EditorStyle.button(str(n), "", func() -> void:
			brush = n
			_update_tool_label()
			overlay.queue_redraw(), "Brush size %d  ([ and ] change it). With a prop: scatter them" % n, ui_scale, true)
		b.custom_minimum_size = Vector2(_px(40), _px(36))
		_size_buttons[n] = b
		size_row.add_child(b)
	col.add_child(size_row)
	var tools_row := HBoxContainer.new()
	tools_row.add_child(_tool_button("select", "Select", EditorStyle.icon("select"), "Select and move nodes and props  (Esc)"))
	tools_row.add_child(_tool_button("path", "Paths", EditorStyle.icon("path"), "Drag from a node to the node it unlocks"))
	col.add_child(tools_row)

	var grounds := GridContainer.new()
	grounds.columns = 4
	grounds.add_theme_constant_override("h_separation", int(_px(4)))
	grounds.add_theme_constant_override("v_separation", int(_px(4)))
	for row in MapData.GROUNDS:
		var g: String = row[0]
		grounds.add_child(_tool_button("g:" + g, "", _map_tile("water" if g == "." or g == MapData.POOL else MapBuilder.TOP[g]),
			"%s  [%s]" % [row[1], g] + ("  - swim and dive in it: its height is the water's top, its floor is %d steps down (the sea sends you back to land)" % MapData.POOL_STEPS if g == MapData.POOL else "")))
	_add_section(col, "Ground", grounds)

	var heights := VBoxContainer.new()
	var hrow := HBoxContainer.new()
	hrow.add_child(_tool_button("h:+", "Raise", EditorStyle.icon("raise"), "One step up per stroke (right button: down)"))
	hrow.add_child(_tool_button("h:-", "Lower", EditorStyle.icon("lower"), "One step down per stroke (right button: up)"))
	hrow.add_child(_tool_button("h:~", "Smooth", EditorStyle.icon("smooth"), "Evens out bumpy ground: each cell moves toward its neighbours' height"))
	heights.add_child(hrow)
	# slopes (MapData.corners): a ramp down to the lowest neighbour, a sharp flat-topped block, or the map's rule
	var srow := HBoxContainer.new()
	srow.add_child(_tool_button("h:r", "Ramp", EditorStyle.icon("raise"), "A slope down to its lowest neighbour, however far (right button: back to the map's rule)"))
	srow.add_child(_tool_button("h:x", "Sharp", EditorStyle.icon("set_height"), "Always a flat-topped block: a ledge to jump up, even with smooth hills on (right button: back to the map's rule)"))
	srow.add_child(_tool_button("h:a", "Auto", EditorStyle.icon("smooth"), "The map's own rule: smooth hills or blocky (Map panel: Terrain)"))
	heights.add_child(srow)
	var vrow := HBoxContainer.new()
	var set_b := _tool_button("h:=", "Set", EditorStyle.icon("set_height"), "Paint the height picked here (- and + keys)")
	vrow.add_child(set_b)
	# -10..10 (0 is ground level): a picker, with a step down and up and a jump back to ground level
	for step: int in [-1, 1]:
		var sb := Button.new()
		sb.text = "-" if step < 0 else "+"
		sb.focus_mode = Control.FOCUS_NONE
		sb.tooltip_text = "Height one %s  (- and + keys)" % ("lower" if step < 0 else "higher")
		sb.custom_minimum_size = Vector2(_px(34), _px(36))
		sb.pressed.connect(func() -> void: _set_height_value(height_value + step))
		if step < 0:
			vrow.add_child(sb)
		else:
			_height_spin = SpinBox.new()
			_height_spin.min_value = MapData.MIN_HEIGHT
			_height_spin.max_value = MapData.MAX_HEIGHT
			_height_spin.value = height_value
			_height_spin.accessibility_name = "Height to paint"
			_height_spin.tooltip_text = "The height Set paints: %d (down in a pit) to %d, 0 is ground level" % [MapData.MIN_HEIGHT, MapData.MAX_HEIGHT]
			_height_spin.value_changed.connect(func(v: float) -> void:
				if int(v) != height_value:
					_set_height_value(int(v)))
			vrow.add_child(_height_spin)
			vrow.add_child(sb)
	var ground_b := Button.new()
	ground_b.text = "0"
	ground_b.focus_mode = Control.FOCUS_NONE
	ground_b.tooltip_text = "Ground level"
	ground_b.custom_minimum_size = Vector2(_px(34), _px(36))
	ground_b.pressed.connect(func() -> void: _set_height_value(0))
	vrow.add_child(ground_b)
	heights.add_child(vrow)
	_add_section(col, "Height", heights)

	# the hills over the cells (the open islands' relief: TerrainTools): a soft round brush, its reach the brush size
	var hills := VBoxContainer.new()
	var hgrid := GridContainer.new()
	hgrid.columns = 3
	var hill_icons := {"raise": "raise", "lower": "lower", "smooth": "smooth", "flatten": "set_height", "rough": "raise", "erase": "lower"}
	for op: String in TerrainTools.SCULPT_OPS:
		hgrid.add_child(_tool_button("s:" + op, str(TerrainTools.OP_NAMES[op]), EditorStyle.icon(hill_icons[op]), str(TerrainTools.OP_HELP[op])))
	hills.add_child(hgrid)
	var strow := HBoxContainer.new()
	strow.add_child(_lbl("Strength"))
	for e: Array in [["Gentle", 0.5], ["Medium", 1.2], ["Strong", 2.6]]:
		var sb := Button.new()
		sb.text = str(e[0])
		sb.toggle_mode = true
		sb.button_pressed = is_equal_approx(sculpt_strength, float(e[1]))
		sb.focus_mode = Control.FOCUS_NONE
		sb.tooltip_text = "How far each dab of the hill brush moves the land"
		sb.pressed.connect(func() -> void:
			sculpt_strength = float(e[1])
			for k in strow.get_children():
				if k is Button:
					(k as Button).set_pressed_no_signal(k == sb))
		strow.add_child(sb)
	hills.add_child(strow)
	var prow := HBoxContainer.new()
	prow.add_child(_tool_button("w:woods", "Woods", prop_icon("tree", map.theme if map != null else "meadow"), "Plants the theme's own wood under the brush (a bigger brush, a bigger wood). Right-drag clears plants"))
	prow.add_child(_tool_button("a:place", "Places", EditorStyle.icon("area"), "Name a place here (a town, a wood, a peak): the title shows it as you walk in. Right click removes one"))
	hills.add_child(prow)
	_add_section(col, "Hills", hills)

	var ngrid := GridContainer.new()
	ngrid.columns = _pal_cols
	for t in MapData.NODE_TYPES:
		ngrid.add_child(_tool_button("n:" + t, NODE_NAMES[t], _node_icon(t), NODE_HELP[t], true))
	_add_section(col, "Nodes", ngrid)

	var pgrid := GridContainer.new()
	pgrid.columns = _pal_cols
	for t in MapData.PROP_TYPES:
		pgrid.add_child(_tool_button("o:" + t, PROP_NAMES[t], prop_icon(t, map.theme if map != null else "meadow"), PROP_HELP[t], true))
	_add_section(col, "Props", pgrid)
	var tip := Label.new()
	tip.text = "Tip: a prop with a bigger brush scatters them around (right-drag clears them)."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(pw - 30, 0)
	tip.add_theme_font_size_override("font_size", int(_px(14)))
	col.add_child(tip)
	var search_label := _lbl("Find a Catalog entity")
	col.add_child(search_label)
	_stamp_box = VBoxContainer.new()
	_add_section(col, "Stamps", _stamp_box)
	_load_stamps()
	_refresh_stamps()
	_entity_search = _line("Name, category, or description", pw - 30)
	_entity_search.accessibility_name = "Search Catalog entities"
	_entity_search.text_changed.connect(_filter_entities)
	col.add_child(_entity_search)
	for group in Catalog.GROUPS:
		var entity_grid := GridContainer.new()
		entity_grid.columns = _pal_cols
		var types := Catalog.sorted_types_in(group).filter(func(t: String) -> bool:  # (a hub's doors are its Nodes here,
			# its props its Props; Light and Dark coins only with the Experimental rule)
			return not Catalog.TYPES[t].has("node") and not Catalog.TYPES[t].has("island_prop") and (Session.experimental() or not bool(Catalog.TYPES[t].get("experimental", false))))
		for t in types:
			entity_grid.add_child(_tool_button("e:" + t, _entity_name(t), Catalog.palette_icon(t, map.theme if map != null else "meadow"),
				str(Catalog.TYPES[t].get("help", t)), true))
		if not types.is_empty():
			_entity_palette_groups[group] = types
			_entity_group_headers[group] = _add_section(col, group, entity_grid)
			_entity_group_bodies[group] = entity_grid
	var other_types: Array[String] = []
	for t: String in Catalog.TYPES:
		if str(Catalog.TYPES[t].get("group", "")) == "" and MapEnemies.is_enemy(t):  # (the levels' projectiles do nothing out here)
			other_types.append(t)
	if not other_types.is_empty():
		var other_grid := GridContainer.new()
		other_grid.columns = _pal_cols
		for t in other_types:
			other_grid.add_child(_tool_button("e:" + t, _entity_name(t), Catalog.palette_icon(t, map.theme if map != null else "meadow"),
				str(Catalog.TYPES[t].get("help", t)), true))
		_entity_palette_groups["Other"] = other_types
		_entity_group_headers["Other"] = _add_section(col, "Other", other_grid)
		_entity_group_bodies["Other"] = other_grid

	# Inspector
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", EditorStyle.frame(contrast))
	_ui_root.add_child(right)
	var rs := ScrollContainer.new()
	# (never wider than the panel: something too wide is cut inside it, not pushing the panel off the screen)
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	rs.clip_contents = true
	right.add_child(rs)
	_inspector = VBoxContainer.new()
	_inspector.custom_minimum_size = Vector2(iw - 24, 0)
	_inspector.add_theme_constant_override("separation", 6)
	rs.add_child(_inspector)
	var place_panels := func() -> void:
		var th := top.size.y
		_top_h = th
		left.position = Vector2(0, th)
		left.size = Vector2(pw, view.y - th)
		right.position = Vector2(view.x - iw, th)
		right.size = Vector2(iw, view.y - th)
		if _hover_label != null:
			_hover_label.position = Vector2(pw + 16, th + 10)
		_layout_preview.call_deferred()  # (a second row of buttons: the 3D view moves down under it, not over it)
	top.resized.connect(place_panels)
	_panel_grips(top, left, right)

	# 3D preview
	_preview = SubViewportContainer.new()
	_preview.stretch = true
	_preview.visible = false
	_preview.gui_input.connect(_preview_input)
	_preview.tooltip_text = PV_HINT
	_pv_layer = _ui_root.get_child_count()
	_ui_root.add_child(_preview)
	_pv_vp = SubViewport.new()
	_pv_vp.own_world_3d = true
	_pv_vp.msaa_3d = Viewport.MSAA_2X
	_preview.add_child(_pv_vp)
	_pv_root = Node3D.new()
	_pv_vp.add_child(_pv_root)
	_pv_env.clear()
	_pv_cam = Camera3D.new()
	_pv_cam.fov = 40.0
	_pv_cam.far = 600.0
	_pv_vp.add_child(_pv_cam)
	_pv_cam.make_current()
	var pv_hint := Hud.make_label(int(_px(16)), Color(0.9, 0.95, 1.0))
	pv_hint.text = EDIT_HINT if edit_3d else PV_HINT
	pv_hint.visible = not Session.phone_web()  # (mouse buttons and keys a phone hasn't got; it ran under the status line too)
	_pv_hint = pv_hint
	# bottom-left corner, clear of the hover readout over the map's top-left
	pv_hint.anchor_top = 1.0
	pv_hint.anchor_bottom = 1.0
	pv_hint.offset_left = 10.0
	pv_hint.offset_top = -_px(30)
	pv_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.add_child(pv_hint)
	var pv_buttons := HBoxContainer.new()
	pv_buttons.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pv_buttons.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pv_buttons.offset_right = -8.0
	pv_buttons.offset_top = 8.0
	_pv_edit_btn = _btn("Edit in 3D", func() -> void: _set_edit_3d(not edit_3d),
		"Build right in the 3D view (left: the tool, right: erase, middle drag: turn). Off: it only looks.")
	_pv_edit_btn.toggle_mode = true
	_pv_edit_btn.button_pressed = edit_3d
	pv_buttons.add_child(_pv_edit_btn)
	pv_buttons.add_child(_btn("Enter 3D", _enter_fly.bind(false), "Fly around with WASD and the mouse  (Enter)"))
	pv_buttons.add_child(_btn("Full screen", _toggle_full, "The 3D view over the whole window  (F2)"))
	_preview.add_child(pv_buttons)

	# status lines
	_status = Hud.make_label(int(_px(21)), EditorStyle.text_color(contrast))
	_status.position = Vector2(pw + 16, view.y - _px(66))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(view.x - pw - iw - 32, 0)
	_status.max_lines_visible = 2
	EditorStyle.announce(_status)
	_ui_root.add_child(_status)
	_hover_label = Hud.make_label(int(_px(19)), EditorStyle.heading(contrast))
	_ui_root.add_child(_hover_label)
	place_panels.call()
	_minimap = Minimap.new()
	_minimap.editor = self
	_ui_root.add_child(_minimap)
	_minimap.size = Vector2(_px(240), _px(150))
	_minimap.position = Vector2(view.x - _px(INSPECTOR_W) - _minimap.size.x - 16.0, view.y - _minimap.size.y - 16.0)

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


## A palette section with a header that folds it away (remembered between visits).
func _add_section(col: Control, title: String, body: Control) -> Button:
	var head := EditorStyle.section(title, body, ui_scale, contrast, not _collapsed.get(title, false))
	head.toggled.connect(func(on: bool) -> void: _collapsed[title] = not on)
	col.add_child(head)
	col.add_child(body)
	return head


func _filter_entities(query: String) -> void:
	var q := query.strip_edges().to_lower()
	for group: String in _entity_palette_groups:
		var types: Array = _entity_palette_groups[group]
		var count := 0
		for type: String in types:
			var entry: Dictionary = Catalog.TYPES[type]
			var searchable := "%s %s %s %s" % [type, group, entry.get("group", ""), entry.get("help", "")]
			var visible := q == "" or searchable.to_lower().contains(q)
			var button: Button = _palette_buttons["e:" + type]
			button.visible = visible
			count += int(visible)
		var has_match := count > 0
		(_entity_group_headers[group] as Button).visible = has_match
		var body: Control = _entity_group_bodies[group]
		body.visible = has_match and (q != "" or not bool(_collapsed.get(group, false)))


## The 3D tab's list: every level played wholly in 3D (the 3D boss levels...), then every 2D level's 3D
## sections - [label, level file, section id], in island order (Session.island_label), then by name. The 3D
## Battle arenas and minigames come after the island levels ("3D  Battle: ..." / "3D  Party: ...").
static func section_entries() -> Array:
	var out: Array = []
	var games := _json_files(["res://levels/minigames/", "user://levels/minigames/"])
	for f in level_files() + games:
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		if not d is Dictionary or not (d as Dictionary).get("sections") is Dictionary:
			continue
		var secs: Dictionary = d.sections
		if secs.is_empty():
			continue
		var name := str(d.get("name", f.get_file().get_basename()))
		var num := Session.island_label(f) if f.begins_with("res://") else ""
		var start := str(d.get("start_section", ""))
		var head := ("%s  %s" % [num, name]) if num != "" else name
		if f in games:  # (a 3D arena or minigame: after every island level)
			num = "~game"
			head = ("Battle: " if f.get_file().begins_with("battle") else "Party: ") + name
		if f.begins_with("user://"):
			head += "  [user]"
		for id: String in secs:
			var sec: Variant = secs[id]
			var sec_name := str((sec as Dictionary).get("name", id)) if sec is Dictionary else id
			var whole := start != "" and id == start
			var label := ("3D  " + head) if whole else "%s  >  %s" % [head, sec_name]
			# (sorted: wholly-3D levels first, by island number then name; then the sections the same way)
			var key := "%d|%s|%s" % [0 if whole else 1, _number_key(num) if num != "~game" else "~~", label.to_lower()]
			out.append([label, f, id, key])
	out.sort_custom(func(a: Array, b: Array) -> bool: return str(a[3]) < str(b[3]))
	return out


## "3-10" sorts after "3-9": the island number and the level number, zero-padded ("~" for none: last).
static func _number_key(num: String) -> String:
	var bits := num.split("-")
	if bits.size() != 2 or not bits[0].is_valid_int() or not bits[1].is_valid_int():
		return "~"
	return "%03d-%03d" % [int(bits[0]), int(bits[1])]


func _refresh_file_list() -> void:
	if _map_list == null:
		return
	_map_list.clear()
	if not section_edit.is_empty():  # the 3D tab: the 3D levels and the levels' 3D sections, not the islands
		_map_list.add_item("(open a 3D level)")
		_map_list.tooltip_text = "Open a 3D level, or a 2D level's 3D section"
		for e: Array in section_entries():
			_map_list.add_item(str(e[0]))
			_map_list.set_item_metadata(_map_list.item_count - 1, "__sec__|%s|%s" % [e[1], e[2]])
			if str(e[1]) == str(section_edit.get("path", "")) and str(e[2]) == str(section_edit.get("id", "")):
				_map_list.select(_map_list.item_count - 1)
		return
	_map_list.tooltip_text = "Open an island"
	_map_list.add_item("(open a map)")
	var files := map_files()
	files.sort_custom(func(a: String, b: String) -> bool: return _map_order(a) < _map_order(b))
	for f in files:
		_map_list.add_item(friendly_name(f) + ("  [user]" if f.begins_with("user://") else ""))
		_map_list.set_item_metadata(_map_list.item_count - 1, f)
		if f == path:
			_map_list.select(_map_list.item_count - 1)


## A map file's name for people, like the Level Editor's list: "World 1  Sunny Meadows" for the
## campaign's worlds, else the map's own name (the file name if it has none).
static func friendly_name(f: String) -> String:
	var w := _world_of(f)
	if w >= 0:
		return "World %d  %s" % [w + 1, str(Session.WORLDS[w].name)]
	var data = JSON.parse_string(FileAccess.get_file_as_string(f))
	var title := str(data.get("name", "")) if data is Dictionary else ""
	return title if title != "" else f.get_file().get_basename().capitalize()


static func _world_of(f: String) -> int:
	for w in Session.WORLDS.size():
		if str(Session.WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1))).get_file() == f.get_file():
			return w
	return -1


static func _map_order(f: String) -> String:
	var w := _world_of(f)
	return "0%02d" % w if w >= 0 else "1" + friendly_name(f).to_lower()


func _on_map_chosen(i: int) -> void:
	var p: Variant = _map_list.get_item_metadata(i)
	if p is String:
		_ask_discard(p)


func _refresh_fields() -> void:
	if _file_edit != null:
		_file_edit.text = path.get_file().get_basename()
		if not section_edit.is_empty():
			_file_edit.text = "%s > 3D %s" % [str(section_edit.get("path", "")).get_file().get_basename(), section_edit.id]
	_set_level_button()


## Editing a level's 3D section (Session.section_edit): it goes back into the level, and the level's file
## is written (an unsaved new level keeps it until the level editor saves it).
var section_edit: Dictionary = {}
var _level_btn: Button


func _section_into_level() -> void:
	var lv: Dictionary = section_edit.level
	if not lv.get("sections") is Dictionary:
		lv["sections"] = {}
	(lv.sections as Dictionary)[section_edit.id] = map.to_dict()


func _save_section() -> void:
	_section_into_level()
	var p := str(section_edit.get("path", ""))
	if p == "":
		section_edit.dirty = true
		dirty = false
		_say("Kept in the level: save the level itself in the level editor (it's a new one)")
		return
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		_say("Could not write %s" % p)
		return
	f.store_string(LevelEditor.format_level(section_edit.level))
	f.close()
	dirty = false
	section_edit.dirty = false
	_say("Saved %s (with its 3D section %s)" % [p, section_edit.id])


func _set_level_button() -> void:
	if _tabs_row != null and is_instance_valid(_tabs_row):  # (the tabs say which view this is: 3D in a section, else Island)
		var at := _tabs_row.get_index()
		var parent := _tabs_row.get_parent()
		_tabs_row.queue_free()
		_tabs_row = _make_tabs()
		parent.add_child(_tabs_row)
		parent.move_child(_tabs_row, at)


var _tabs_row: Control


## The editors' shared tabs (EditorPanels.tabs): "2D Level" back to the level editor (a section goes back into
## its level), "3D" a level's 3D section (this one; from an island, the level the level editor holds), "Island"
## the islands (a section goes back into its level first, which waits for you in the level editor).
func _make_tabs() -> Control:
	var current := "3d" if not section_edit.is_empty() else "island"
	var off := {}  # (3D with no level open: the first 3D level of its list - _open_stashed_section)
	return EditorPanels.tabs(current, _pick_tab, ui_scale, off)


func _pick_tab(id: String) -> void:
	match id:
		"2d":
			_ask_discard("__level__")
		"3d":
			_open_stashed_section()
		"island":
			_ask_discard("__island__")


## From an island: the level the level editor is holding, into its first 3D section. With no level there, or
## one with no 3D part, the first of the 3D levels (the list has the rest; no section is added to the level).
func _open_stashed_section() -> void:
	var st: Dictionary = Session.editor_stash
	var held: Variant = (st.get("level", {}) as Dictionary).get("sections") if st.get("level") is Dictionary else null
	if not held is Dictionary or (held as Dictionary).is_empty():  # (the held level, if any, keeps waiting there)
		var all := section_entries()
		if all.is_empty():
			_say("No 3D levels yet: open a level in the level editor, and its 3D sections are built here")
			return
		if dirty:
			_stash()
		if creator != null:
			_keep_island()
			Session.world_edit = {}
		open_level_section(str(all[0][1]), str(all[0][2]))
		_refresh_file_list()
		if st.get("level") is Dictionary:
			_say("%s has no 3D part yet (New 3D section in its Level panel adds one). These are the 3D levels: 2D Level goes back to it." % (
				str((st.level as Dictionary).get("name", "The level"))))
		return
	if dirty:
		_stash()
	var lvl: Dictionary = (st.get("level", {}) as Dictionary).duplicate(true)
	var secs: Dictionary = lvl.get("sections", {})
	var id: String = secs.keys()[0]
	Session.section_edit = {"level": lvl, "path": st.get("path", ""), "dirty": bool(st.get("dirty", false)), "id": id,
		"undo": st.get("undo", []), "redo": st.get("redo", [])}
	Session.editor_stash = {}
	if creator != null:
		_keep_island()
		Session.world_edit = {}
		_pick_up()
	else:
		Loading.go("res://scenes/world_editor.tscn")


## Theme changed: the decor-based prop icons follow it.
func _refresh_palette_icons() -> void:
	if map == null:
		return
	for t in MapData.PROP_TYPES:
		var b: Button = _palette_buttons.get("o:" + t)
		if b != null:
			b.icon = prop_icon(t, map.theme)
	for t: String in Catalog.TYPES:
		var b: Button = _palette_buttons.get("e:" + t)
		if b != null:
			b.icon = Catalog.palette_icon(t, map.theme)


func _show_inspector() -> void:
	if _inspector == null:
		return
	for c in _inspector.get_children():
		_inspector.remove_child(c)  # (out at once: a rebuilt panel's controls keep their names)
		c.queue_free()
	EditorPanels.fit_inspector.call_deferred(_inspector, _px(INSPECTOR_W) - 30)  # (once it's filled)
	var d := selected_dict()
	if d.is_empty():
		selected = {}
		_map_panel()
	elif selected.kind == "node":
		_node_panel(d, int(selected.i))
	elif selected.kind == "prop":
		_prop_panel(d)
	else:
		_entity_panel(d)


## The Island panel's open-island part: make the whole island's terrain at once (TerrainTools.generate - hills,
## mountains, beaches, ground, woods, places - keeping everything placed), or one step of it, and its places by name.
func _open_island_panel() -> void:
	_inspector.add_child(_lbl("Hills and wilds (the whole island at once)"))
	var row := HBoxContainer.new()
	row.add_child(_lbl("Seed"))
	var seed_spin := SpinBox.new()
	seed_spin.name = "GenSeed"
	seed_spin.min_value = 1
	seed_spin.max_value = 99999
	seed_spin.value = gen_seed
	seed_spin.tooltip_text = "Each seed is a different landscape"
	seed_spin.value_changed.connect(func(v: float) -> void: gen_seed = int(v))
	seed_spin.custom_minimum_size.x = _px(90)
	row.add_child(seed_spin)
	var hill_opt := OptionButton.new()
	hill_opt.name = "GenHills"
	hill_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hill_opt.clip_text = true
	hill_opt.custom_minimum_size.x = _px(60)
	for e: Array in [["Gentle", 0.55], ["Rolling", 1.0], ["Wild", 1.6]]:
		hill_opt.add_item(str(e[0]))
	hill_opt.select(0 if gen_hills < 0.8 else (1 if gen_hills < 1.3 else 2))
	hill_opt.item_selected.connect(func(i: int) -> void: gen_hills = [0.55, 1.0, 1.6][i])
	row.add_child(hill_opt)
	_inspector.add_child(row)
	var gen := EditorStyle.button("Make the terrain", "", func() -> void:
		_snapshot()
		TerrainTools.generate(map, gen_seed, gen_hills, gen_hills, true, true)
		_changed()
		_check_now()
		_rebuild_preview()
		_show_inspector()
		_say("Hills, mountains, beaches, woods and places made (seed %d). Ctrl+Z takes it back" % gen_seed),
		"Hills and mountains away from everything placed, beaches, ground patches, rock and snow up high, woods and named places - every node, road, prop and enemy stays where it is", ui_scale)
	gen.name = "GenerateTerrain"
	_inspector.add_child(gen)
	var row2 := VBoxContainer.new()  # (a row each: these buttons clip their words to the width they're given)
	var grow_b := EditorStyle.button("Make it 3x bigger", "", func() -> void:
		if map.width * 3 > MapData.MAX_SIZE.x or map.depth * 3 > MapData.MAX_SIZE.y:
			_say("Too big to grow 3x (the most is %d x %d)" % [MapData.MAX_SIZE.x, MapData.MAX_SIZE.y])
			return
		_snapshot()
		TerrainTools.grow(map, 3, gen_seed)
		_changed()
		_check_now()
		_frame_map()
		_rebuild_preview()
		_show_inspector()
		_say("3x as wide and deep: everything kept its place, the roads laid again. Make the terrain next"),
		"Each cell becomes 3 x 3 (as the shipped islands were made): nodes, props and enemies keep their places, the coast wanders, lakes become pools, roads wind", ui_scale)
	grow_b.name = "GrowIsland"
	grow_b.disabled = map.width * 3 > MapData.MAX_SIZE.x or map.depth * 3 > MapData.MAX_SIZE.y
	row2.add_child(grow_b)
	row2.add_child(EditorStyle.button("Plant woods", "", func() -> void:
		_snapshot()
		var n := TerrainTools.plant_wilds(map, gen_seed)
		_changed()
		_say("Planted %d" % n), "Woods, plants and flowers on the free ground (not on roads, slopes or anything placed)", ui_scale))
	row2.add_child(EditorStyle.button("Name places", "", func() -> void:
		_snapshot()
		TerrainTools.name_areas(map, gen_seed, [])
		_changed()
		_show_inspector(), "Names the town, woods, lakes and shores (the title shows them as you walk about)", ui_scale))
	row2.add_child(EditorStyle.button("Flatten all", "", func() -> void:
		_snapshot()
		map.relief = PackedFloat32Array()
		map.forget_corners()
		map.extra.erase("blend")
		_changed()
		_rebuild_preview()
		_say("The hills are gone: back to the cells' own heights"), "Takes every hill away (the cells' own heights stay)", ui_scale))
	_inspector.add_child(row2)
	if map.has_relief():
		var grass := CheckBox.new()
		grass.name = "GrassToggle"
		grass.text = "Grass tufts and wildflowers"
		grass.button_pressed = bool(map.extra.get("grass", true))
		grass.focus_mode = Control.FOCUS_NONE
		grass.tooltip_text = "Little swaying tufts and flowers over the grassy ground (off: bare ground, lighter on phones)"
		grass.toggled.connect(func(on: bool) -> void:
			_snapshot()
			if on:
				map.extra.erase("grass")
			else:
				map.extra["grass"] = false
			_changed()
			_rebuild_preview())
		_inspector.add_child(grass)
		_inspector.add_child(_lbl("Ground layers (they blend into each other)"))
		var lgrid := VBoxContainer.new()
		lgrid.name = "GroundLayers"
		var have := TerrainTools.layers(map)
		var choices: Array = [" "]
		for gr in MapData.GROUNDS:
			if str(gr[0]) not in [".", MapData.POOL, "b", MapData.CRUMBLE, MapData.BOUNCE, MapData.MOLTEN] and not MapData.CONVEYORS.has(str(gr[0])):
				choices.append(str(gr[0]))
		for i in 7:
			var lrow := HBoxContainer.new()
			var ll := _lbl(str(TerrainTools.LAYER_NAMES[i]))
			ll.custom_minimum_size.x = _px(118)
			lrow.add_child(ll)
			var opt := OptionButton.new()
			opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			opt.clip_text = true
			opt.custom_minimum_size.x = _px(60)
			for ch: String in choices:
				var nm := "(none)"
				for gr in MapData.GROUNDS:
					if str(gr[0]) == ch:
						nm = str(gr[1])
				opt.add_item(nm)
			opt.select(maxi(choices.find(have[i]), 0))
			opt.tooltip_text = "Which ground this layer is (a painted ground also takes a free patch layer by itself)"
			opt.item_selected.connect(func(k: int) -> void:
				_snapshot()
				TerrainTools.set_layer(map, i, str(choices[k]).strip_edges())
				_changed()
				_rebuild_preview())
			lrow.add_child(opt)
			lgrid.add_child(lrow)
		_inspector.add_child(lgrid)
	var areas: Array = map.extra.get("areas", []) if map.extra.get("areas") is Array else []
	if not areas.is_empty():
		_inspector.add_child(_lbl("Places (name, how far it reaches)"))
		for i in areas.size():
			var a: Array = areas[i]
			var pr := HBoxContainer.new()
			var ne := _line("", _px(INSPECTOR_W) - 150)
			ne.text = str(a[0])
			ne.text_changed.connect(func(t: String) -> void:
				a[0] = t
				dirty = true)
			pr.add_child(ne)
			var rs := SpinBox.new()
			rs.min_value = 2
			rs.max_value = 60
			rs.value = float(a[3])
			rs.value_changed.connect(func(v: float) -> void:
				a[3] = int(v)
				dirty = true
				overlay.queue_redraw())
			pr.add_child(rs)
			_inspector.add_child(pr)


func _map_panel() -> void:
	var title := Hud.make_label(int(_px(26)), EditorStyle.accent(contrast))
	title.text = "Island" if section_edit.is_empty() else "3D section"
	_inspector.add_child(title)
	_inspector.add_child(_lbl("Name"))
	var name_edit := _line("", _px(INSPECTOR_W) - 30)
	name_edit.text = map.name
	name_edit.text_changed.connect(func(t: String) -> void:
		map.name = t
		dirty = true)
	_inspector.add_child(name_edit)

	_inspector.add_child(_lbl("Theme (sky, water, music, scenery)"))
	var theme_opt := OptionButton.new()
	for t in Art.THEMES:  # (each world's look: its sky, trees and log pipes, portal colour - WorldTrees)
		theme_opt.add_icon_item(WorldTrees.theme_icon(t), WorldTrees.theme_label(t))
	theme_opt.fit_to_longest_item = false
	theme_opt.clip_text = true
	theme_opt.tooltip_text = "The world's look: its sky, scenery, trees and log pipes, portals' colour, music"
	theme_opt.select(maxi(0, Art.THEMES.find(map.theme)))
	theme_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		map.theme = Art.THEMES[i]
		_changed()
		_refresh_palette_icons()
		_set_tool(tool))
	_inspector.add_child(theme_opt)

	# The sky over this world: its theme's own, or any of the skyboxes (SkyBoxes).
	_inspector.add_child(_lbl("Skybox (the sky over this world)"))
	var sky_opt := OptionButton.new()
	sky_opt.name = "SkyboxPicker"
	sky_opt.add_item("Theme's own (%s)" % SkyBoxes.name_of(SkyBoxes.id_for(map.theme)))
	for e: Array in SkyBoxes.LIST:
		sky_opt.add_item(str(e[1]))
	var now := map.skybox()
	var at := 0
	for k in SkyBoxes.LIST.size():
		if SkyBoxes.LIST[k][0] == now:
			at = k + 1
	sky_opt.select(at)
	sky_opt.tooltip_text = "Fly the preview camera (or tilt it up) to see the sky"
	sky_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		map.set_skybox("" if i == 0 else str(SkyBoxes.LIST[i - 1][0]))
		_changed()
		_rebuild_preview())
	_inspector.add_child(sky_opt)

	# How the camera plays it: a 3D level's course camera (low behind the group, facing the way on), or the
	# islands' free one (MapData.camera_mode / camera_dir, WorldMap's course camera).
	_inspector.add_child(_lbl("Terrain"))
	var ter_opt := OptionButton.new()
	ter_opt.name = "TerrainPicker"
	ter_opt.add_item("Smooth hills: rises of 1-2 steps round into slopes")
	ter_opt.add_item("Blocky: every height a flat-topped block")
	ter_opt.select(0 if map.smooth() else 1)
	ter_opt.tooltip_text = "Ramp and Sharp (Height) shape single cells either way"
	ter_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		map.set_smooth(i == 0)
		_changed())
	_inspector.add_child(ter_opt)

	_open_island_panel()

	_inspector.add_child(_lbl("Camera"))
	var cam_opt := OptionButton.new()
	cam_opt.name = "CameraPicker"
	var cam_modes: Array[String] = ["", "course", "free"]
	cam_opt.add_item("Auto (course in a level's 3D part, free on an island)")
	cam_opt.add_item("Course: behind everyone, facing the way on")
	cam_opt.add_item("Free: turn it all the way round")
	cam_opt.select(maxi(cam_modes.find(map.camera_mode()), 0))
	cam_opt.item_selected.connect(func(i: int) -> void:
		_snapshot()
		map.set_camera_mode(cam_modes[i])
		_changed()
		_show_inspector())
	_inspector.add_child(cam_opt)
	if map.camera_mode() != "free":
		var dir_opt := OptionButton.new()
		dir_opt.name = "CameraDirPicker"
		var dirs: Array[int] = [-1, 0, 45, 90, 135, 180, 225, 270, 315]
		for dd in dirs:
			dir_opt.add_item("Faces: from the Start toward the goal flag" if dd < 0
				else "Faces: " + ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][dd / 45])
		dir_opt.select(maxi(dirs.find(map.camera_dir()), 0))
		dir_opt.tooltip_text = "The way the course camera looks (north is up on the 2D map)"
		dir_opt.item_selected.connect(func(i: int) -> void:
			_snapshot()
			map.set_camera_dir(dirs[i])
			_changed())
		_inspector.add_child(dir_opt)

	_inspector.add_child(_lbl("Size (width x depth)"))
	var size_row := HBoxContainer.new()
	var w_spin := _spin(MapData.MIN_SIZE.x, MapData.MAX_SIZE.x)
	var d_spin := _spin(MapData.MIN_SIZE.y, MapData.MAX_SIZE.y)
	w_spin.value = map.width
	d_spin.value = map.depth
	size_row.add_child(w_spin)
	size_row.add_child(d_spin)
	size_row.add_child(_btn("Resize", func() -> void:
		_snapshot()
		map.resize(int(w_spin.value), int(d_spin.value))
		_changed()
		_check_now()
		_frame_map()
		_show_inspector(), "Grows or crops at the right and bottom edges"))
	_inspector.add_child(size_row)

	var carve_cb := CheckBox.new()
	carve_cb.text = "New paths carve a road"
	carve_cb.button_pressed = carve
	carve_cb.focus_mode = Control.FOCUS_NONE
	carve_cb.tooltip_text = "Drawing a path paints path ground under its rail (a bridge over water)"
	carve_cb.toggled.connect(func(on: bool) -> void: carve = on)
	_inspector.add_child(carve_cb)
	var unlock_cb := CheckBox.new()
	unlock_cb.text = "Play this map with every node open"
	unlock_cb.button_pressed = unlock_all
	unlock_cb.focus_mode = Control.FOCUS_NONE
	unlock_cb.tooltip_text = "Off: nodes unlock like in the real game, from your saved progress"
	unlock_cb.toggled.connect(func(on: bool) -> void: unlock_all = on)
	_inspector.add_child(unlock_cb)

	var deps := map.dependencies()
	var counts := {}
	for n: Dictionary in map.nodes:
		counts[n.get("type", "")] = int(counts.get(n.get("type", ""), 0)) + 1
	var parts := PackedStringArray()
	for t in ["level", "house", "minigame", "pipe"]:
		parts.append(_count(int(counts.get(t, 0)), t))
	parts.append(_count(map.props.size(), "prop"))
	parts.append(_count(map.entities.size(), "entity"))
	_inspector.add_child(_wrap_label("%s. Uses %s and %s." % [", ".join(parts), _count(deps.levels.size(), "level file"),
		_count(deps.maps.size(), "other map")], 15))

	_check_now()
	var errors := problems.filter(func(p: Dictionary) -> bool: return p.error).size()
	var head := Hud.make_label(int(_px(22)), Color(1.0, 0.55, 0.5) if errors > 0 else Color(0.6, 1.0, 0.6))
	head.text = "Problems: %d" % problems.size() if not problems.is_empty() else "No problems found"
	_inspector.add_child(head)
	for p: Dictionary in problems:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = ("x " if p.error else "! ") + str(p.text)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(_px(INSPECTOR_W) - 30, 0)
		b.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55) if p.error else Color(1.0, 0.9, 0.55))
		var cell: Vector2i = p.cell
		b.pressed.connect(func() -> void:
			cam.position = cell_center(cell)
			hover = cell
			_canvas_dirty = true)
		_inspector.add_child(b)
	_inspector.add_child(_btn("Check again", _show_inspector))
	_inspector.add_child(_wrap_label("F1 shows every control. Click empty ground with Select (Esc) to come back here.", 15))


func _node_panel(n: Dictionary, i: int) -> void:
	var type := str(n.get("type", ""))
	var c := map.node_cell(n)
	var title := Hud.make_label(int(_px(26)), EditorStyle.accent(contrast))
	title.text = "%s  (%d, %d)" % [NODE_NAMES.get(type, type), c.x, c.y]
	_inspector.add_child(title)
	_inspector.add_child(_wrap_label(NODE_HELP.get(type, ""), 16))
	_inspector.add_child(_lbl("Name (shown over the node; paths use it)"))
	var id_edit := _line("", _px(INSPECTOR_W) - 30)
	id_edit.text = str(n.get("id", ""))
	id_edit.editable = type != "start"
	id_edit.text_submitted.connect(func(t: String) -> void: _rename(i, t))
	id_edit.focus_exited.connect(func() -> void:
		if is_instance_valid(id_edit) and not id_edit.is_queued_for_deletion() and id_edit.text != str(n.get("id", "")):
			_rename(i, id_edit.text))
	_inspector.add_child(id_edit)
	match type:
		"level":
			_inspector.add_child(_lbl("Level file"))
			var files := level_files()
			var opt := OptionButton.new()
			opt.add_item("(pick a level)")
			for f in files:
				opt.add_item(preload("res://scripts/ui/editor.gd").friendly_name(f) + ("  [user]" if f.begins_with("user://") else ""))
			opt.select(files.find(str(n.get("level", ""))) + 1)
			opt.item_selected.connect(func(k: int) -> void:
				_snapshot()
				n["level"] = "" if k == 0 else files[k - 1]
				_changed()
				_check_now()
				_show_inspector())
			_inspector.add_child(opt)
			var boss := CheckBox.new()
			boss.text = "Boss level (red flag)"
			boss.focus_mode = Control.FOCUS_NONE
			boss.button_pressed = bool(n.get("boss", false))
			boss.toggled.connect(func(on: bool) -> void:
				_snapshot()
				if on:
					n["boss"] = true
				else:
					n.erase("boss")
				_changed())
			_inspector.add_child(boss)
			if FileAccess.file_exists(str(n.get("level", ""))):
				_inspector.add_child(_btn("Edit this level", func() -> void: _edit_level(str(n.get("level", ""))),
					"Open it in the Level Editor; this map waits here"))
		"house":
			_inspector.add_child(_lbl("Kind of house"))
			var kinds := ["items", "slots", "lives", "shop"]
			var hopt := OptionButton.new()
			for k in kinds:
				hopt.add_item(str(MapBuilder.HOUSE_NAMES[k]))
			hopt.select(maxi(kinds.find(str(n.get("kind", "items"))), 0))
			hopt.item_selected.connect(func(k: int) -> void:
				_snapshot()
				n["kind"] = kinds[k]
				_changed())
			_inspector.add_child(hopt)
		"minigame":
			_inspector.add_child(_lbl("Minigame"))
			var names := minigame_names()
			var opt := OptionButton.new()
			for g in names:
				opt.add_item(g.replace("_", " ").capitalize())
			opt.select(names.find(str(n.get("game", ""))))
			opt.item_selected.connect(func(k: int) -> void:
				_snapshot()
				n["game"] = names[k]
				_changed()
				_check_now())
			_inspector.add_child(opt)
		"pipe":
			_inspector.add_child(_lbl("Leads to map"))
			var maps := map_files().filter(func(f: String) -> bool: return f != path)
			var opt := OptionButton.new()
			opt.add_item("(nowhere yet)")
			for f in maps:
				var t := _title_of(f)
				opt.add_item(f.get_file().get_basename() + (" - " + t if t != "" else ""))
			opt.select(maps.find(str(n.get("to", ""))) + 1)
			opt.item_selected.connect(func(k: int) -> void:
				_snapshot()
				n["to"] = "" if k == 0 else maps[k - 1]
				_changed()
				_check_now()
				_show_inspector())
			_inspector.add_child(opt)
			if FileAccess.file_exists(str(n.get("to", ""))):
				_inspector.add_child(_btn("Open that map", func() -> void: _ask_discard(str(n.get("to", "")))))

	# paths
	var id := str(n.get("id", ""))
	_inspector.add_child(_section("Paths"))
	var any := false
	for k in map.paths.size():
		var pr: Variant = map.paths[k]
		if not pr is Array or (pr as Array).size() < 2 or (str(pr[0]) != id and str(pr[1]) != id):
			continue
		any = true
		var row := HBoxContainer.new()
		var l := _lbl(("unlocks  " + str(pr[1])) if str(pr[0]) == id else ("opened by  " + str(pr[0])))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_btn("Flip", _flip_path.bind(k), "Turn it around"))
		row.add_child(_btn("X", _remove_path.bind(k), "Remove this path"))
		_inspector.add_child(row)
	if not any:
		_inspector.add_child(_wrap_label("None yet. Pick Paths and drag from this node to the one it unlocks.", 15))
	if not open_ids.has(id) and not map.node("start").is_empty():
		var warn := _wrap_label("Can't be unlocked yet - see the Map panel.", 15)
		warn.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55))
		_inspector.add_child(warn)
	_inspector.add_child(_btn("Delete (Del)", _delete_selected))


func _prop_panel(p: Dictionary) -> void:
	var type := str(p.get("type", ""))
	var c := map.node_cell(p)
	var title := Hud.make_label(int(_px(26)), EditorStyle.accent(contrast))
	title.text = "%s  (%d, %d)" % [PROP_NAMES.get(type, type), c.x, c.y]
	_inspector.add_child(title)
	_inspector.add_child(_wrap_label(PROP_HELP.get(type, ""), 16))
	match type:
		"sign":
			_inspector.add_child(_lbl("Words over it"))
			var le := _line("This way!", _px(INSPECTOR_W) - 30)
			le.text = str(p.get("text", ""))
			le.accessibility_name = "Sign text"
			le.text_changed.connect(func(t: String) -> void:
				if not le.has_meta("snapped"):
					le.set_meta("snapped", true)
					_snapshot()
				p["text"] = t
				_changed())
			_inspector.add_child(le)
		"fence":
			var cb := CheckBox.new()
			cb.text = "Runs north-south"
			cb.accessibility_name = "Fence runs north-south"
			cb.button_pressed = bool(p.get("across", false))
			cb.toggled.connect(func(on: bool) -> void:
				_snapshot()
				if on:
					p["across"] = true
				else:
					p.erase("across")
				_changed())
			_inspector.add_child(cb)
		"block":
			_inspector.add_child(_lbl("Holds"))
			_inspector.add_child(EditorStyle.block_item_picker(str(p.get("power", "")), func(kind: String) -> void:
				_snapshot()
				if kind != "":
					p["power"] = kind
				else:
					p.erase("power")
				block_power = kind  # (and the next ones placed)
				_changed(), false))
			_inspector.add_child(_lbl("Extra height (steps above the usual)"))
			var sp := _spin(MapData.MIN_HEIGHT, MapData.MAX_HEIGHT)
			sp.value = int(p.get("height", 0))
			sp.value_changed.connect(func(v: float) -> void:
				_snapshot()
				if int(v) > 0:
					p["height"] = int(v)
				else:
					p.erase("height")
				_changed())
			_inspector.add_child(sp)
		"decor":
			_inspector.add_child(_lbl("Picture (the theme's scenery 0-5)"))
			var row := HBoxContainer.new()
			var sp := _spin(0, 5)
			sp.value = MapBuilder.decor_pic(p)
			var pic := TextureRect.new()
			pic.custom_minimum_size = Vector2(_px(56), _px(56))
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.texture = Art.tile_texture(map.theme, "decor_%d" % MapBuilder.decor_pic(p))
			sp.value_changed.connect(func(v: float) -> void:
				_snapshot()
				p["pic"] = int(v)
				decor_pic = int(v)
				pic.texture = Art.tile_texture(map.theme, "decor_%d" % int(v))
				_changed())
			row.add_child(sp)
			row.add_child(pic)
			_inspector.add_child(row)
	_inspector.add_child(_btn("Delete (Del)", _delete_selected))


func _entity_panel(entity: Dictionary) -> void:
	var type := str(entity.get("type", ""))
	var cell := map.node_cell(entity)
	var title := Hud.make_label(int(_px(26)), EditorStyle.accent(contrast))
	title.text = "%s  (%d, %d)" % [_entity_name(type), cell.x, cell.y]
	_inspector.add_child(title)
	_inspector.add_child(_wrap_label(str(Catalog.TYPES.get(type, {}).get("help", "")), 16))
	_inspector.add_child(_lbl("Height layer"))
	var elevation := _spin(MapData.MIN_HEIGHT, MapData.MAX_HEIGHT)
	elevation.value = int(entity.get("elevation", map.height_at(cell.x, cell.y)))
	elevation.value_changed.connect(func(value: float) -> void:
		_set_entity_property(entity, "elevation", int(value)))
	_inspector.add_child(elevation)

	var defaults := Catalog.defaults(type)
	if defaults.is_empty():
		_inspector.add_child(_wrap_label("No configurable properties.", 15))
	else:
		_inspector.add_child(_section("Properties"))
		for key: String in defaults:
			var value: Variant = entity.get(key, defaults[key])
			_add_entity_property(entity, key, value)
	_inspector.add_child(_btn("Delete (Del)", _delete_selected))


func _add_entity_property(entity: Dictionary, key: String, value: Variant) -> void:
	_inspector.add_child(_lbl(key.replace("_", " ").capitalize()))
	match typeof(value):
		TYPE_BOOL:
			var checkbox := CheckBox.new()
			checkbox.button_pressed = bool(value)
			checkbox.toggled.connect(func(on: bool) -> void: _set_entity_property(entity, key, on))
			_inspector.add_child(checkbox)
		TYPE_INT, TYPE_FLOAT:
			var spin := SpinBox.new()
			spin.min_value = -100000
			spin.max_value = 100000
			spin.step = 1.0 if typeof(value) == TYPE_INT else 0.1
			spin.value = float(value)
			spin.value_changed.connect(func(next: float) -> void:
				_set_entity_property(entity, key, int(next) if typeof(value) == TYPE_INT else next))
			_inspector.add_child(spin)
		TYPE_STRING:
			var edit := _line(str(value), _px(INSPECTOR_W) - 30)
			edit.text = str(value)
			edit.text_changed.connect(func(text: String) -> void:
				if not edit.has_meta("snapped"):
					edit.set_meta("snapped", true)
					_snapshot()
				entity[key] = text
				_changed())
			_inspector.add_child(edit)
		TYPE_ARRAY:
			var edit := _line("JSON array", _px(INSPECTOR_W) - 30)
			edit.text = JSON.stringify(value)
			edit.text_submitted.connect(func(text: String) -> void:
				var parsed = JSON.parse_string(text)
				if parsed is Array:
					_set_entity_property(entity, key, parsed)
				else:
					_say("%s must be a JSON array" % key)
				edit.release_focus())
			_inspector.add_child(edit)
		_:
			_inspector.add_child(_wrap_label("This property type isn't editable here.", 14))


func _set_entity_property(entity: Dictionary, key: String, value: Variant) -> void:
	if entity.get(key) == value:
		return
	_snapshot()
	entity[key] = value
	_changed()


static func _entity_name(type: String) -> String:
	return Catalog.display_name(type)


static func _count(n: int, what: String) -> String:
	return "%d %s%s" % [n, what, "" if n == 1 else "s"]


func _say(t: String) -> void:
	if _status != null:
		_status.text = t


## An icon-only button (the tooltip names it, for screen readers too).
func _ib(icon_name: String, tip: String, cb: Callable) -> Button:
	return EditorStyle.button("", icon_name, cb, tip, ui_scale)


## A button with an icon and text.
func _tb(text: String, icon_name: String, cb: Callable, tip := "") -> Button:
	return EditorStyle.button(text, icon_name, cb, tip, ui_scale)


func _btn(text: String, cb: Callable, tip := "", icon_name := "") -> Button:
	return EditorStyle.button(text, icon_name, cb, tip, ui_scale)


## A top-bar switch (grid, height numbers) that stays in step with its key.
func _toggle_btn(key: String, icon_name: String, tip: String, on: bool) -> Button:
	var b := EditorStyle.button("", icon_name, Callable(), tip, ui_scale, true)
	b.set_pressed_no_signal(on)
	b.toggled.connect(func(_on: bool) -> void: _toggle(key))
	_toggles[key] = b
	return b


func _toggle(what: String) -> void:
	match what:
		"grid": show_grid = not show_grid
		"heights": show_heights = not show_heights
		"links": show_links = not show_links
		"jump": show_jump = not show_jump
	var on: bool = {"grid": show_grid, "heights": show_heights, "links": show_links, "jump": show_jump}[what]
	var b: Button = _toggles.get(what)
	if b != null and is_instance_valid(b):
		b.set_pressed_no_signal(on)
	_say("%s %s" % [{"grid": "Grid", "heights": "Height numbers", "links": "Link lines", "jump": "Jump guide"}[what], "on" if on else "off"])
	_canvas_dirty = true


func _toggle_contrast() -> void:
	contrast = not contrast
	Session.set_setting("editor_contrast", contrast)
	_set_ui_scale(ui_scale)  # rebuilds the UI in the new look
	_say("High contrast " + ("on" if contrast else "off"))


## Clicking the map takes the keyboard back from any text field (WASD pans again).
func _unfocus() -> void:
	var f := get_viewport().gui_get_focus_owner()
	if f != null:
		f.release_focus()


func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _zoom_center(f: float) -> void:
	var z := clampf(cam.zoom.x * f, 0.15, 2.5)
	cam.zoom = Vector2(z, z)
	_canvas_dirty = true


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


func _section(text: String) -> Label:
	var l := Hud.make_label(int(_px(20)), EditorStyle.heading(contrast))
	l.text = text
	return l


func _tool_button(key: String, text: String, icon: Texture2D, tip := "", wide := false) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.text = text
	b.icon = icon
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT if wide else HORIZONTAL_ALIGNMENT_CENTER
	if wide:  # a palette entry: icon and name, its share of the panel (EditorPanels: the same in both editors)
		EditorPanels.palette_button(b, _px(PANEL_W), ui_scale, _pal_cols)
	elif icon != null and text == "":
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 0)
		b.custom_minimum_size = Vector2(_px(62), _px(62))
	else:
		b.custom_minimum_size = Vector2(0, _px(40))
	b.tooltip_text = tip if tip != "" else text
	b.accessibility_name = text if text != "" else tool_name(key)
	b.accessibility_description = tip
	b.pressed.connect(func() -> void: _set_tool(key))
	_palette_buttons[key] = b
	return b


# --- icons ------------------------------------------------------------------

## One tile of the world map atlas (assets/gen/map_tiles.png).
static func _map_tile(tile_name: String) -> AtlasTexture:
	if not _map_tiles.has(tile_name):
		var at := AtlasTexture.new()
		at.atlas = map_texture()
		at.region = tile_region(tile_name)
		_map_tiles[tile_name] = at
	return _map_tiles[tile_name]


static func map_texture() -> Texture2D:
	return load(Art.map_path())


static func tile_region(tile_name: String) -> Rect2:
	var m: Dictionary = Art.atlas().map
	var c: Array = m.index.get(tile_name, [0, 0])
	var px := float(m.get("px", 64))
	return Rect2(c[0] * px, c[1] * px, px, px)


static func _node_icon(type: String) -> Texture2D:
	var n: String = NODE_ICONS[type]
	var key := "node|%s|%s" % [type, Art.ink_on()]
	if not _shape_icons.has(key):  # (trimmed and kept: the canvas draws them every frame)
		if DrawnIcons.has(type):
			_shape_icons[key] = DrawnIcons.texture(type)
		else:
			_shape_icons[key] = Catalog.fit_icon(Art.icon(n)) if Art.has_sprite(n) else _map_tile(n)
	return _shape_icons[key]


## What a prop looks like from above: the theme's own sprite where the map
## scene uses one, else a little drawn shape.
static func prop_icon(type: String, theme: String) -> Texture2D:
	match type:
		"flower":  # (one of the ink wildflowers; a placed one shows its own: FlowerModels.icon(cell))
			return FlowerModels.frame(Vector2i(0, 16))
		"snowman", "decor", "coin":
			var key := "%s|%s|%s" % [type, theme, Art.ink_on()]  # (kept: the map canvas draws them every frame)
			if not _shape_icons.has(key):
				_shape_icons[key] = Catalog.fit_icon(Art.icon("coin") if type == "coin" 					else Art.tile_texture(theme, "decor_%d" % MapBuilder.decor_pic({"type": type})))
			return _shape_icons[key]
		"block":
			return Art.tile_texture(theme if theme in Art.THEMES else "meadow", "question_0")
	if _shape_icons.has(type):
		return _shape_icons[type]
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 32:
		for x in 32:
			var col := Color(0, 0, 0, 0)
			match type:
				"tree":
					if Vector2(x - 16, y - 13).length() < 11.5:
						col = Color(0.3, 0.62, 0.25).lightened(0.25 if y < 9 else 0.0)
					elif x >= 14 and x <= 17 and y >= 20 and y <= 30:
						col = Color(0.45, 0.3, 0.17)
				"world_tree", "grove_tree":  # (the world's own tree, in its colours: WorldTrees)
					var wk := WorldTrees.info(theme)
					var big := type == "world_tree"
					var trunk_w := 3.5 if big else 2.5
					if Vector2((x - 16) / (14.0 if big else 11.0), (y - 10) / (9.0 if big else 8.0)).length() < 1.0:
						col = (wk.leaf[0] as Color).lightened(0.2 if y < 6 else 0.0)
					elif absf(x - 15.5) <= trunk_w + (2.0 if y >= 28 else 0.0) and y >= 14 and y <= 30:
						col = (wk.light as Color) if x < 15 else (wk.bark as Color)
				"pine":
					var half := (y - 2) * 0.5
					if y >= 2 and y <= 26 and absf(x - 15.5) <= half:
						col = Color(0.95, 0.97, 1.0) if y < 8 else Color(0.2, 0.42, 0.33)
					elif x >= 14 and x <= 17 and y > 26 and y <= 30:
						col = Color(0.45, 0.3, 0.17)
				"rock":
					if Vector2((x - 16) / 13.0, (y - 19) / 10.0).length() < 1.0:
						col = Color(0.62, 0.62, 0.66) if y < 17 else Color(0.48, 0.48, 0.53)
				"hedge":
					if x >= 2 and x <= 29 and y >= 4 and y <= 29:
						col = Color(0.33, 0.6, 0.28) if y < 9 else Color(0.22, 0.45, 0.2)
				"bush":
					var lobes := [Vector2(11, 19), Vector2(21, 19), Vector2(16, 13)]
					if lobes.any(func(o: Vector2) -> bool: return Vector2(x, y).distance_to(o) < 8.0):
						col = Color(0.36, 0.66, 0.3) if y < 16 else Color(0.26, 0.5, 0.22)
				"palm":
					var tx := 14.0 + (30 - y) * 0.15
					if y >= 12 and y <= 30 and absf(x - tx) <= 1.5:
						col = Color(0.55, 0.4, 0.24)
					elif Vector2((x - 10) / 9.0, (y - 11) / 3.5).length() < 1.0 or Vector2((x - 23) / 9.0, (y - 11) / 3.5).length() < 1.0 \
							or Vector2((x - 17) / 4.0, (y - 6) / 6.0).length() < 1.0:
						col = Color(0.3, 0.62, 0.25)
				"cactus":
					if (absf(x - 16) <= 3 and y >= 6 and y <= 30) or (x >= 7 and x <= 10 and y >= 11 and y <= 21) \
							or (x >= 7 and x <= 13 and y >= 18 and y <= 21) or (x >= 22 and x <= 25 and y >= 8 and y <= 17) \
							or (x >= 19 and x <= 25 and y >= 14 and y <= 17):
						col = Color(0.33, 0.62, 0.34)
				"mushroom", "mushroom_purple":  # (the islands' two caps, red and purple: white spots, gills, a skirt - MapBuilder.mushroom)
					var cap := MapBuilder.mushroom_cap(type == "mushroom_purple")
					var q := Vector2((x - 15.5) / 14.5, (y - 15.5) / 12.5)
					if y <= 15 and q.length() < 1.0:
						var shine := maxf(0.0, 1.0 - Vector2(x - 11, y - 6).length() / 9.0)
						col = cap.lightened(0.32 * shine).darkened(0.32 * clampf((y - 9) / 6.0, 0.0, 1.0))
						for sp: Vector3 in [Vector3(10, 9, 2.7), Vector3(17, 5.5, 2.2), Vector3(22.5, 10, 2.3), Vector3(15.5, 11.5, 1.6),
								Vector3(5.5, 13, 1.4), Vector3(26, 13.5, 1.3), Vector3(21, 3.5, 1.1)]:
							var dd := Vector2(x - sp.x, y - sp.y).length()
							if dd < sp.z:  # (white, a little shade on its lower right)
								col = Color(1, 1, 1) if dd < sp.z - 0.9 or (x - sp.x) + (y - sp.y) < 0.0 else Color(0.84, 0.82, 0.8)
						if q.length() > 0.9:
							col = cap.darkened(0.55)  # (its outline)
					elif y >= 16 and y <= 17 and absf(x - 15.5) <= 12.0 - (y - 16) * 3.0:
						col = Color(0.7, 0.58, 0.46) if x % 2 == 0 else Color(0.9, 0.8, 0.66)  # (the gills underneath)
					elif y >= 18 and y <= 30:
						var half := 3.5 + (1.0 if y >= 27 else 0.0) + (1.0 if y >= 29 else 0.0)
						if y >= 20 and y <= 21 and absf(x - 15.5) <= 5.5:
							col = Color(0.98, 0.96, 0.9) if y == 20 else Color(0.8, 0.76, 0.68)  # (its skirt)
						elif absf(x - 15.5) <= half:
							col = Color(0.97, 0.93, 0.82) if x < 16 else Color(0.84, 0.78, 0.66)
							if absf(x - 15.5) > half - 1.0 or y == 30:
								col = col.darkened(0.3)
				"crystal":
					if absf(x - 16) / 5.0 + absf(y - 14) / 12.0 < 1.0:
						col = Color(0.62, 0.45, 1.0)
					elif absf(x - 9) / 3.0 + absf(y - 21) / 7.0 < 1.0 or absf(x - 23) / 3.0 + absf(y - 22) / 6.0 < 1.0:
						col = Color(0.35, 0.8, 1.0)
				"fence":
					if (x in [5, 6, 15, 16, 25, 26] and y >= 8 and y <= 28) or (y in [12, 13, 21, 22] and x >= 4 and x <= 27):
						col = Color(0.62, 0.44, 0.26)
				"lamp":
					if Vector2(x, y).distance_to(Vector2(16, 8)) < 4.5:
						col = Color(1.0, 0.85, 0.45)
					elif x >= 15 and x <= 16 and y >= 12 and y <= 30:
						col = Color(0.25, 0.25, 0.3)
				"grave":
					if (y <= 12 and Vector2((x - 16) / 9.0, (y - 12) / 9.0).length() < 1.0) or (x >= 7 and x <= 25 and y > 12 and y <= 27):
						col = Color(0.62, 0.63, 0.68)
					elif x >= 5 and x <= 27 and y > 27 and y <= 29:
						col = Color(0.45, 0.45, 0.5)
				"hay":
					if Vector2((x - 16) / 13.0, (y - 18) / 10.0).length() < 1.0:
						var ring := Vector2((x - 16) / 13.0, (y - 18) / 10.0).length()
						col = Color(0.93, 0.78, 0.36) if int(ring * 5.0) % 2 == 0 else Color(0.8, 0.62, 0.24)
				"coop":
					if y >= 4 and y <= 13 and absf(x - 16) <= (y - 3) * 1.4:
						col = Color(0.42, 0.26, 0.2)
					elif x >= 6 and x <= 26 and y > 13 and y <= 28:
						col = Color(0.12, 0.08, 0.08) if Vector2(x - 16, y - 22).length() < 3.5 else Color(0.78, 0.2, 0.18)
					elif y > 28 and y <= 30 and x >= 13 and x <= 29:
						col = Color(0.6, 0.44, 0.26)
				"banner":
					if x >= 8 and x <= 9 and y >= 2 and y <= 30:
						col = Color(0.55, 0.42, 0.25)
					elif x > 9 and y >= 4 and y <= 16 and x <= 27 - absf(y - 10) * 0.9:
						col = Color(1.0, 0.82, 0.25) if y == 10 else Color(0.82, 0.16, 0.2)
				"sign":
					if x >= 5 and x <= 27 and y >= 6 and y <= 17:
						col = Color(0.3, 0.22, 0.14) if (y == 9 or y == 13) and x >= 8 and x <= 24 else Color(0.72, 0.54, 0.34)
					elif x >= 15 and x <= 16 and y > 17 and y <= 30:
						col = Color(0.5, 0.36, 0.22)
			if col.a > 0.0:
				img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_shape_icons[type] = tex
	return tex


# ============================================================================

## The map from above: ground tiles shaded by height, cliff edges, height
## numbers, roads' gold rails with arrows (which way they unlock), props,
## nodes, and rings on whatever has a problem.
class MapCanvas extends Node2D:
	const NODE_COLORS := {"start": Color(0.35, 0.95, 0.45), "level": Color(0.92, 0.92, 0.96),
		"house": Color(0.45, 0.85, 0.45), "minigame": Color(0.8, 0.5, 1.0), "pipe": Color(0.3, 0.8, 0.4)}
	var editor

	## The ground and the props are drawn in chunks (CHUNK cells square), each drawn again only when its own cells
	## change (its signature: _signature). Zoomed in, the chunks in view are drawn as they are; zoomed out past
	## BAKE_SCREEN pixels a cell, each chunk is a small picture made on the CPU from its tiles (ChunkBaker: no reading
	## back from the GPU, which the web does badly), so a whole island on screen is a hundred
	## or so pictures, not tens of thousands of tiles and props a frame. A chunk just changed shows as it is until its
	## new picture's ready.
	const CHUNK := 16
	const BAKE_PX := 8           # a cell's pixels in a chunk's picture
	const BAKE_SCREEN := 22.0    # ...used once a cell is this small on screen
	var _chunks := {}            # Vector2i -> [ground CanvasChunk, details CanvasChunk]
	var _chunks_for := Vector2i(-1, -1)
	var _props_in := {}          # Vector2i chunk -> Array of the props on it
	var _problems_in := {}       # Vector2i chunk -> the problem cells on it
	var sig := {}                # Vector2i chunk -> its signature now
	var baked := {}              # Vector2i chunk -> [picture, the signature it was made for, its shading]
	var view_keys := Rect2i()    # the chunks in view
	var baked_view := false      # zoomed out: the pictures
	var _all_stale := true
	var _sea: CanvasChunk
	var _pics: BakedLayer
	var _baker: ChunkBaker

	## The map changed: the chunks whose cells changed are drawn (and baked) again.
	func refresh() -> void:
		_all_stale = true
		queue_redraw()

	func _new_chunk(key: Vector2i, detail: bool) -> CanvasChunk:
		var c := CanvasChunk.new()
		c.editor = editor
		c.owner_canvas = self
		c.key = key
		c.detail = detail
		return c

	func _sync_chunks(m: MapData) -> void:
		if _sea == null:
			_sea = _new_chunk(Vector2i(-1, -1), false)  # (the sea round the map, under everything)
			_sea.sea = true
			_sea.z_index = -3
			add_child(_sea)
			_pics = BakedLayer.new()
			_pics.owner_canvas = self
			_pics.z_index = -2
			_pics.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			add_child(_pics)
			_baker = ChunkBaker.new()
			_baker.owner_canvas = self
			add_child(_baker)
		var n := Vector2i(ceili(m.width / float(CHUNK)), ceili(m.depth / float(CHUNK)))
		if n == _chunks_for:
			return
		for pair: Array in _chunks.values():
			for c: Node in pair:
				c.queue_free()
		_chunks.clear()
		sig.clear()
		baked.clear()
		_chunks_for = n
		for cz in n.y:
			for cx in n.x:
				var pair := []
				for detail in 2:
					var c := _new_chunk(Vector2i(cx, cz), detail == 1)
					c.z_index = -2 + detail  # (under the paths and nodes; every chunk's ground under every chunk's cliffs)
					add_child(c)
					pair.append(c)
				_chunks[Vector2i(cx, cz)] = pair
		_all_stale = true

	func props_in(key: Vector2i) -> Array:
		return _props_in.get(key, [])

	## What chunk `key` shows, as one number: its cells' grounds, heights, hills and shapes (three cells round it
	## too: slopes and cliffs read their neighbours), its props and problems, and the look it's drawn in.
	func _signature(m: MapData, key: Vector2i) -> int:
		var x0 := maxi(key.x * CHUNK - 3, 0)
		var x1 := mini(key.x * CHUNK + CHUNK + 3, m.width)
		var z0 := maxi(key.y * CHUNK - 3, 0)
		var z1 := mini(key.y * CHUNK + CHUNK + 3, m.depth)
		var parts := [m.theme, Art.ink_on(), editor.show_heights, _props_in.get(key, []), _problems_in.get(key, [])]
		var shapes: Variant = m.extra.get("shape")
		for z in range(z0, z1):
			parts.append(m.ground[z].substr(x0, x1 - x0))
			parts.append(m.heights[z].slice(x0, x1))
			if shapes is Array and z < (shapes as Array).size():
				parts.append(str(shapes[z]).substr(x0, x1 - x0))
		if not m.relief.is_empty():
			for z in range(z0, z1 + 1):
				parts.append(m.relief.slice(z * (m.width + 1) + x0, z * (m.width + 1) + x1 + 1))
		return hash(parts)

	## A chunk to bake next (in view first), or Vector2i(-1, -1): one whose picture's missing or out of date.
	func next_bake() -> Vector2i:
		var later := Vector2i(-1, -1)
		for key: Vector2i in sig:
			if baked.has(key) and baked[key][1] == sig[key]:
				continue
			if view_keys.has_point(key):
				return key
			if later.x < 0:
				later = key
		return later

	func baked_now(key: Vector2i) -> bool:
		return baked.has(key) and baked[key][1] == sig.get(key) and baked[key][0] != null

	func _draw() -> void:
		var m: MapData = editor.map
		if m == null:
			return
		var T := 64.0
		var font := ThemeDB.fallback_font
		var cam: Camera2D = editor.cam
		var half := get_viewport_rect().size * 0.5 / cam.zoom.x
		var view := Rect2(cam.position - half, half * 2.0)
		var x0 := maxi(0, floori(view.position.x / T))
		var x1 := mini(m.width, ceili(view.end.x / T))
		var z0 := maxi(0, floori(view.position.y / T))
		var z1 := mini(m.depth, ceili(view.end.y / T))
		_sync_chunks(m)
		if _all_stale:
			_all_stale = false
			_props_in.clear()
			for pr: Dictionary in m.props:
				var pk := m.node_cell(pr) / CHUNK
				if not _props_in.has(pk):
					_props_in[pk] = []
				(_props_in[pk] as Array).append(pr)
			_problems_in.clear()
			for pc: Vector2i in editor.problem_cells:
				var qk := pc / CHUNK
				if not _problems_in.has(qk):
					_problems_in[qk] = []
				(_problems_in[qk] as Array).append([pc, editor.problem_cells[pc]])
			for key: Vector2i in _chunks:
				var now := _signature(m, key)
				if sig.get(key) != now:
					sig[key] = now
					for c: CanvasChunk in _chunks[key]:
						c.stale = true
			_sea.queue_redraw()
		view_keys = Rect2i(x0 / CHUNK, z0 / CHUNK, (maxi(x1 - 1, 0)) / CHUNK - x0 / CHUNK + 1, (maxi(z1 - 1, 0)) / CHUNK - z0 / CHUNK + 1)
		baked_view = cam.zoom.x * T <= BAKE_SCREEN
		for key: Vector2i in _chunks:
			var show := view_keys.has_point(key) and not (baked_view and baked_now(key))
			for c: CanvasChunk in _chunks[key]:
				c.visible = show
				if show and c.stale:
					c.stale = false
					c.queue_redraw()
		_pics.queue_redraw()
		if editor.show_grid:
			var gc := Color(1, 1, 1, 0.1)
			var thin := 1.0 / cam.zoom.x
			for x in range(x0, x1 + 1):
				draw_line(Vector2(x * T, z0 * T), Vector2(x * T, z1 * T), gc, thin)
			for z in range(z0, z1 + 1):
				draw_line(Vector2(x0 * T, z * T), Vector2(x1 * T, z * T), gc, thin)
		draw_rect(Rect2(0, 0, m.width * T, m.depth * T), Color(1, 1, 1, 0.55), false, 3.0)
		_draw_paths(m, T)
		_draw_entities(m, T)
		_draw_nodes(m, T, font)

	## Cells x0..x1, z0..z1's ground: each its tile, shaded by its height and its slope (lit from the north-west).
	func draw_ground(m: MapData, T: float, x0: int, x1: int, z0: int, z1: int) -> void:
		var tex: Texture2D = editor.map_texture()
		var water_col := Color(1, 1, 1).lerp(MapBuilder.water_tint(m.theme), 0.5)
		var water_src: Rect2 = editor.tile_region("water")
		for z in range(z0, z1):
			for x in range(x0, x1):
				var r := Rect2(x * T, z * T, T, T)
				var g := m.ground_at(x, z)
				if g == ".":
					draw_texture_rect_region(tex, r, water_src, water_col)
					continue
				var kk := m.corners(x, z)  # (a touch lighter the higher, lit from the north-west: the hills read from above)
				var lit := ((kk[0] + kk[3]) - (kk[1] + kk[2])) + ((kk[0] + kk[1]) - (kk[2] + kk[3]))
				var v := clampf(0.9 + 0.012 * m.level_at(x, z) + lit * 0.035, 0.62, 1.06)
				draw_texture_rect_region(tex, r, editor.tile_region(MapBuilder.TOP.get(g, "grass_top")), Color(v, v, v))
				if MapData.CONVEYORS.has(g):  # (the tile's arrows point east: this one's way, drawn over it)
					var d3: Vector3 = MapData.CONVEYORS[g]
					var d := Vector2(d3.x, d3.z)
					var mid := r.get_center()
					var side := Vector2(-d.y, d.x)
					draw_rect(r.grow(-T * 0.2), Color(0.16, 0.17, 0.22))
					draw_colored_polygon(PackedVector2Array([mid + d * T * 0.3, mid - d * T * 0.1 + side * T * 0.24,
						mid - d * T * 0.1 - side * T * 0.24]), Color(0.95, 0.78, 0.3))
				_draw_slope(m, x, z, T)

	## Cells x0..x1, z0..z1's cliffs (a dark edge where the ground drops, a face below a south drop), height numbers
	## and hand-shaped marks, and `props`.
	func draw_details(m: MapData, T: float, x0: int, x1: int, z0: int, z1: int, props: Array) -> void:
		var font := ThemeDB.fallback_font
		for z in range(z0, z1):
			for x in range(x0, x1):
				if not m.has_ground(x, z):
					continue
				var h := m.height_at(x, z)
				for dir: Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
					var nx := x + dir.x
					var nz := z + dir.y
					if not m.has_ground(nx, nz):
						continue
					var drop := _edge_drop(m, x, z, dir)
					if drop <= 0.01:
						continue  # (none, or a slope running on into the next cell)
					var w := 2.0 + 2.0 * drop
					var a := Vector2(x, z) * T
					match dir:
						Vector2i(0, 1):
							draw_rect(Rect2(nx * T, nz * T, T, minf(T * 0.5, 9.0 * drop)), Color(0.18, 0.12, 0.08, 0.55))
							draw_line(a + Vector2(0, T), a + Vector2(T, T), Color(0.1, 0.07, 0.05, 0.8), w)
						Vector2i(0, -1):
							draw_line(a, a + Vector2(T, 0), Color(1, 1, 1, 0.3), w * 0.6)
						Vector2i(1, 0):
							draw_line(a + Vector2(T, 0), a + Vector2(T, T), Color(0.1, 0.07, 0.05, 0.6), w)
						_:
							draw_line(a, a + Vector2(0, T), Color(0.1, 0.07, 0.05, 0.6), w)
				if editor.show_heights and h > 0:
					draw_string_outline(font, Vector2(x * T + 5, z * T + 21), str(h), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color(0, 0, 0, 0.6))
					draw_string(font, Vector2(x * T + 5, z * T + 21), str(h), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 0.85))
				var sh := m.shape_at(x, z)  # (a cell shaped by hand: a ramp's arrow downhill, a sharp block's frame)
				if sh != MapData.SHAPE_AUTO and m.has_land(x, z):
					_draw_shape_mark(m, x, z, sh, T)
		_draw_props(m, T, props)

	## A sloped cell (MapData.corners): lit on its high corners, shaded on its low ones, so the 2D map shows
	## the hills the 3D view will have.
	func _draw_slope(m: MapData, x: int, z: int, T: float) -> void:
		var k := m.corners(x, z)
		var h := (k[0] + k[1] + k[2] + k[3]) * 0.25
		if absf(k[0] - h) + absf(k[1] - h) + absf(k[2] - h) + absf(k[3] - h) < 0.02:
			return
		var pts := PackedVector2Array([Vector2(x, z) * T, Vector2(x + 1, z) * T, Vector2(x + 1, z + 1) * T, Vector2(x, z + 1) * T])
		var cols := PackedColorArray()
		for i in 4:
			var d := k[i] - h
			cols.append(Color(1, 1, 1, clampf(d * 0.22, 0.0, 0.18)) if d > 0.0 else Color(0.05, 0.03, 0.08, clampf(-d * 0.3, 0.0, 0.3)))
		draw_polygon(pts, cols)


	## How far the ground drops over the edge toward `dir` (the most along it; 0: none, or a slope going on).
	func _edge_drop(m: MapData, x: int, z: int, dir: Vector2i) -> float:
		var e: Array = {Vector2i(0, -1): [0, 1, 3, 2], Vector2i(1, 0): [1, 2, 0, 3], Vector2i(0, 1): [2, 3, 1, 0], Vector2i(-1, 0): [3, 0, 2, 1]}[dir]
		var k := m.corners(x, z)
		var nk := m.corners(x + dir.x, z + dir.y)
		return maxf(k[e[0]] - nk[e[2]], k[e[1]] - nk[e[3]])


	## A hand-shaped cell: a ramp's arrow pointing downhill, a sharp block's bold frame.
	func _draw_shape_mark(m: MapData, x: int, z: int, sh: String, T: float) -> void:
		var c := (Vector2(x, z) + Vector2(0.5, 0.5)) * T
		if sh == MapData.SHAPE_SHARP:
			draw_rect(Rect2(Vector2(x, z) * T + Vector2(7, 7), Vector2(T - 14, T - 14)), Color(0.1, 0.07, 0.05, 0.7), false, 5.0)
			draw_rect(Rect2(Vector2(x, z) * T + Vector2(9, 9), Vector2(T - 18, T - 18)), Color(1, 0.95, 0.8, 0.9), false, 2.0)
			return
		var k := m.corners(x, z)
		var down := Vector2((k[0] + k[3]) - (k[1] + k[2]), (k[0] + k[1]) - (k[2] + k[3]))  # (toward the low side)
		if down.length() < 0.01:
			draw_circle(c, 6.0, Color(1, 0.85, 0.3, 0.8))  # (a ramp with nowhere lower to run down to)
			return
		var d := down.normalized()
		var side := Vector2(-d.y, d.x)
		var tip := c + d * T * 0.32
		var tail := c - d * T * 0.3
		for pass_i in 2:
			var col := Color(0.1, 0.07, 0.05, 0.75) if pass_i == 0 else Color(1, 0.85, 0.3)
			var wdt := 9.0 if pass_i == 0 else 5.0
			draw_line(tail, tip, col, wdt)
			draw_line(tip, tip - d * 14.0 + side * 12.0, col, wdt)
			draw_line(tip, tip - d * 14.0 - side * 12.0, col, wdt)


	func _draw_paths(m: MapData, T: float) -> void:
		for pr: Variant in m.paths:
			if not pr is Array or (pr as Array).size() < 2:
				continue
			var a := m.node(str(pr[0]))
			var b := m.node(str(pr[1]))
			if a.is_empty() or b.is_empty():
				continue
			var ca := m.node_cell(a)
			var cb := m.node_cell(b)
			var pts := PackedVector2Array([editor.cell_center(ca), editor.cell_center(Vector2i(cb.x, ca.y)), editor.cell_center(cb)])
			var col := Color(1.0, 0.8, 0.2) if editor.open_ids.has(str(pr[1])) else Color(0.6, 0.6, 0.65)
			draw_polyline(pts, Color(0.15, 0.1, 0.02, 0.8), 13.0)
			draw_polyline(pts, col, 7.0)
			# arrow just short of the node it unlocks
			var from := pts[1] if pts[1] != pts[2] else pts[0]
			var dir := (pts[2] - from).normalized()
			if dir != Vector2.ZERO:
				var tip := pts[2] - dir * T * 0.42
				var side := Vector2(-dir.y, dir.x)
				draw_colored_polygon(PackedVector2Array([tip, tip - dir * 22 + side * 13, tip - dir * 22 - side * 13]), col)

	func _draw_props(m: MapData, T: float, props: Array) -> void:
		for p: Dictionary in props:
			var c := m.node_cell(p)
			var type := str(p.get("type", ""))
			var r := Rect2(Vector2(c) * T, Vector2(T, T))
			var icon: Texture2D = editor.prop_icon(type, m.theme)
			if type == "flower":  # (its own kind and colour, as it grows in 3D)
				icon = FlowerModels.icon(c)
			elif type == "mushroom" and (c.x + c.y) % 2 != 0:
				icon = editor.prop_icon("mushroom_purple", m.theme)
			match type:
				"hedge":
					draw_texture_rect(icon, r, false)
				"coin":
					draw_texture_rect(icon, Rect2(r.position + Vector2(T * 0.55, T * 0.5), Vector2(T * 0.4, T * 0.4)), false)
				"block":
					draw_texture_rect(icon, Rect2(r.position + Vector2(T * 0.08, T * 0.08), Vector2(T * 0.46, T * 0.46)), false)
					if str(p.get("power", "")) != "":  # (what it holds, in its corner)
						var pw := PowerLooks.icon(str(p.power))
						if pw != null:
							draw_texture_rect(pw, Rect2(r.position + Vector2(T * 0.4, T * 0.04), Vector2(T * 0.34, T * 0.34)), false)
					if int(p.get("height", 0)) > 0:
						draw_string(ThemeDB.fallback_font, r.position + Vector2(T * 0.56, T * 0.4), "+%d" % int(p.height),
							HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 0.9, 0.4))
				_:
					if icon != null:
						draw_texture_rect(icon, r.grow(-T * 0.12), false)
			if editor.problem_cells.has(c) and editor.map.node_at(c).is_empty():
				_ring(r, editor.problem_cells[c])

	func _draw_entities(m: MapData, T: float) -> void:
		for entity: Dictionary in m.entities:
			var c := m.node_cell(entity)
			if not m.in_bounds(c.x, c.y):
				continue
			var r := Rect2(Vector2(c) * T, Vector2(T, T))
			var type := str(entity.get("type", ""))
			var icon: Texture2D = PowerLooks.icon(str(entity.get("kind", "speed"))) \
				if type == "powerup" else Catalog.palette_icon(type, m.theme)
			if icon != null:  # (trimmed to the drawing, so a small sprite in a big frame still fills its cell)
				draw_circle(r.get_center() - Vector2(0, T * 0.06), T * 0.42, Color(0.05, 0.05, 0.1, 0.45))
				draw_texture_rect(icon, Rect2(r.position + Vector2(T * 0.1, T * 0.04), Vector2(T * 0.8, T * 0.8)), false)
			else:
				draw_circle(r.get_center(), T * 0.27, Color(0.9, 0.25, 0.25))
			if type == "arena":  # its box: the walls go up round this when the fight starts
				var box := MapArenas.cells_of(entity, c)
				var br := Rect2(Vector2(box.position) * T, Vector2(box.size) * T)
				draw_rect(br, Color(1.0, 0.35, 0.3, 0.08))
				draw_rect(br, Color(1.0, 0.45, 0.35, 0.9), false, 4.0)
			var elevation := int(entity.get("elevation", m.height_at(c.x, c.y)))
			draw_string(ThemeDB.fallback_font, r.position + Vector2(T * 0.7, T * 0.88), str(elevation),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.95, 0.65))
			if editor.problem_cells.has(c):
				_ring(r, editor.problem_cells[c])

	func _draw_nodes(m: MapData, T: float, font: Font) -> void:
		var areas: Variant = m.extra.get("areas")
		if areas is Array:  # (the island's places: a ring each, its name in the middle)
			for a: Variant in areas:
				if a is Array and (a as Array).size() >= 4:
					var at := Vector2(float(a[1]) + 0.5, float(a[2]) + 0.5) * T
					var hot: bool = editor.tool == "a:place"
					draw_arc(at, float(a[3]) * T, 0.0, TAU, 48, Color(1.0, 0.9, 0.4, 0.8 if hot else 0.35), 4.0 if hot else 2.0)
					var w := font.get_string_size(str(a[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
					draw_string_outline(font, at - Vector2(w * 0.5, 0), str(a[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 6, Color(0, 0, 0, 0.7))
					draw_string(font, at - Vector2(w * 0.5, 0), str(a[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1.0, 0.95, 0.7, 0.95 if hot else 0.6))
		for n: Dictionary in m.nodes:
			var c := m.node_cell(n)
			var type := str(n.get("type", ""))
			var r := Rect2(Vector2(c) * T, Vector2(T, T))
			var mid := r.get_center()
			var col: Color = NODE_COLORS.get(type, Color.WHITE)
			var label := str(n.get("id", ""))
			match type:
				"start":
					draw_circle(mid, T * 0.4, Color(0.05, 0.25, 0.08))
					draw_circle(mid, T * 0.34, col)
					label = "START"
				"level":
					var box := r.grow(-T * 0.08)
					draw_rect(box, Color(0.25, 0.25, 0.3))
					draw_rect(box.grow(-4), Color(0.72, 0.72, 0.78))
					if bool(n.get("boss", false)):
						draw_rect(box, Color(0.95, 0.25, 0.2), false, 5.0)
				"house", "minigame", "pipe":
					draw_circle(mid, T * 0.42, Color(0.08, 0.08, 0.12, 0.8))
					draw_texture_rect(editor._node_icon(type), r.grow(-T * 0.16), false)
					if type == "pipe":
						var title: String = editor._title_of(str(n.get("to", ""))) if str(n.get("to", "")) != "" else ""
						label = "> " + (title if title != "" else "?")
			var size := 26 if type == "level" else 18
			var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			if type == "level":
				draw_string(font, Vector2(mid.x - w * 0.5, mid.y + size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.1, 0.1, 0.15))
			else:
				var at := Vector2(mid.x - w * 0.5, r.position.y - 6)
				draw_string_outline(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.05, 0.05, 0.1))
				draw_string(font, at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 0.95, 0.75))
			if editor.problem_cells.has(c):
				_ring(r, editor.problem_cells[c])

	func _ring(r: Rect2, error: bool) -> void:
		draw_arc(r.get_center(), r.size.x * 0.62, 0, TAU, 32, Color(1.0, 0.3, 0.25, 0.95) if error else Color(1.0, 0.85, 0.3, 0.9), 4.0)


## Cursor, brush / line / rect previews, the selection and a path being drawn.
## A CHUNK-square piece of the 2D map: its ground, or its cliffs, marks and props (MapCanvas draws it when it's
## stale and in view).
class CanvasChunk extends MapCanvas:
	var owner_canvas: MapCanvas
	var key := Vector2i.ZERO
	var detail := false
	var sea := false
	var stale := true

	func _draw() -> void:
		var m: MapData = editor.map
		if m == null:
			return
		if sea:
			var T := 64.0
			draw_rect(Rect2(-T * 4, -T * 4, (m.width + 8) * T, (m.depth + 8) * T), MapBuilder.water_tint(m.theme).darkened(0.35))
			return
		var x0 := key.x * CHUNK
		var z0 := key.y * CHUNK
		var x1 := mini(x0 + CHUNK, m.width)
		var z1 := mini(z0 + CHUNK, m.depth)
		if detail:
			draw_details(m, 64.0, x0, x1, z0, z1, owner_canvas.props_in(key))
		else:
			draw_ground(m, 64.0, x0, x1, z0, z1)


## The baked chunks, zoomed out (MapCanvas): a picture a chunk, and over it its shading (a pixel a cell, smoothed,
## multiplied in: the hills lit from the north-west, as the chunks drawn as they are).
class BakedLayer extends Node2D:
	var owner_canvas: MapCanvas
	var shade: Node2D

	func _ready() -> void:
		shade = Node2D.new()
		var mul := CanvasItemMaterial.new()
		mul.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		shade.material = mul
		shade.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shade.draw.connect(_draw_shade)
		add_child(shade)

	func _draw() -> void:
		shade.queue_redraw()
		var cv := owner_canvas
		if not cv.baked_view:
			return
		var span := MapCanvas.CHUNK * 64.0
		for key: Vector2i in cv.baked:
			if cv.view_keys.has_point(key) and cv.baked_now(key):
				draw_texture_rect(cv.baked[key][0], Rect2(Vector2(key) * span, Vector2(span, span)), false)

	func _draw_shade() -> void:
		var cv := owner_canvas
		if not cv.baked_view:
			return
		var span := MapCanvas.CHUNK * 64.0
		for key: Vector2i in cv.baked:
			if cv.view_keys.has_point(key) and cv.baked_now(key):
				shade.draw_texture_rect(cv.baked[key][2], Rect2(Vector2(key) * span, Vector2(span, span)), false)


## Makes the 2D map's chunk pictures (MapCanvas), a few a frame (in view first), on the CPU: each cell its tile
## shrunk to BAKE_PX square (copied in, not drawn), props a dot, and a pixel a cell of shading beside it.
class ChunkBaker extends Node:
	const BUDGET_USEC := 5000
	var owner_canvas: MapCanvas
	var _tiles := {}         # tile name -> its picture, BAKE_PX square
	var _atlas: Image
	var _for_theme := ""

	func _tile(name: String, tint := Color.WHITE) -> Image:
		var k := name + str(tint)
		if _tiles.has(k):
			return _tiles[k]
		if _atlas == null:
			var tex: Texture2D = owner_canvas.editor.map_texture()
			_atlas = tex.get_image() if tex != null else null
			if _atlas != null:
				if _atlas.is_compressed():
					_atlas.decompress()
				_atlas.convert(Image.FORMAT_RGBA8)
		var px := MapCanvas.BAKE_PX
		var out: Image
		if _atlas != null:
			var r: Rect2 = owner_canvas.editor.tile_region(name)
			out = _atlas.get_region(Rect2i(r))
			out.resize(px, px, Image.INTERPOLATE_BILINEAR)
		else:
			out = Image.create(px, px, false, Image.FORMAT_RGBA8)
			out.fill(Color(0.4, 0.6, 0.35))
		if tint != Color.WHITE:
			for y in px:
				for x in px:
					out.set_pixel(x, y, out.get_pixel(x, y) * tint)
		_tiles[k] = out
		return out

	func _process(_d: float) -> void:
		var cv := owner_canvas
		var m: MapData = cv.editor.map
		if m == null or not cv.baked_view or DisplayServer.get_name() == "headless":
			return
		if m.theme != _for_theme:  # (the tiles change with the look)
			_for_theme = m.theme
			_tiles.clear()
			_atlas = null
		var t0 := Time.get_ticks_usec()
		var got := false
		while Time.get_ticks_usec() - t0 < BUDGET_USEC:
			var key := cv.next_bake()
			if key.x < 0:
				break
			var made := bake(m, key)
			cv.baked[key] = [made[0], cv.sig.get(key, 0), made[1]]  # (picture, the signature it shows, shading)
			got = true
		if got:
			cv.queue_redraw()

	## Chunk `key`'s picture and its shading.
	func bake(m: MapData, key: Vector2i) -> Array:
		var px := MapCanvas.BAKE_PX
		var n := MapCanvas.CHUNK
		var img := Image.create(n * px, n * px, false, Image.FORMAT_RGBA8)
		var shade := Image.create(n, n, false, Image.FORMAT_RGBA8)
		shade.fill(Color.WHITE)
		var water_col := Color(1, 1, 1).lerp(MapBuilder.water_tint(m.theme), 0.5)
		var whole := Rect2i(0, 0, px, px)
		for lz in n:
			var z := key.y * n + lz
			if z >= m.depth:
				break
			for lx in n:
				var x := key.x * n + lx
				if x >= m.width:
					break
				var g := m.ground_at(x, z)
				if g == ".":
					img.blit_rect(_tile("water", water_col), whole, Vector2i(lx * px, lz * px))
					continue
				img.blit_rect(_tile(MapBuilder.TOP.get(g, "grass_top")), whole, Vector2i(lx * px, lz * px))
				var kk := m.corners(x, z)
				var lit := ((kk[0] + kk[3]) - (kk[1] + kk[2])) + ((kk[0] + kk[1]) - (kk[2] + kk[3]))
				var v := clampf(0.9 + 0.012 * m.level_at(x, z) + lit * 0.035, 0.62, 1.0)
				shade.set_pixel(lx, lz, Color(v, v, v))
		for pr: Dictionary in owner_canvas.props_in(key):  # (props: a dark dot each)
			var c := m.node_cell(pr) - key * n
			if c.x >= 0 and c.y >= 0 and c.x < n and c.y < n:
				img.fill_rect(Rect2i(c.x * px + px / 2 - 2, c.y * px + px / 2 - 2, 4, 4), Color(0.12, 0.25, 0.1))
		return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(shade)]


class Overlay extends Node2D:
	var editor

	func _ready() -> void:
		z_index = 60

	func _draw() -> void:
		var m: MapData = editor.map
		if m == null:
			return
		var T := 64.0
		var h: Vector2i = editor.hover
		var sel: Dictionary = editor.selected_dict()
		if not sel.is_empty():
			var r := Rect2(Vector2(m.node_cell(sel)) * T, Vector2(T, T)).grow(4)
			draw_rect(r, Color(1, 0.9, 0.2), false, 4.0)
		if editor._path_from != "":
			var from := m.node(editor._path_from)
			if not from.is_empty():
				var a: Vector2 = editor.cell_center(m.node_cell(from))
				var b: Vector2 = editor.cell_center(h)
				var n := maxi(1, int(a.distance_to(b) / 20.0))
				for i in range(0, n, 2):
					draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(mini(i + 1, n)) / n), Color(1, 0.85, 0.3), 6.0)
				draw_circle(b, 10.0, Color(1, 0.85, 0.3))
		var cells: Array[Vector2i] = []
		var rs: Vector2i = editor._rect_start
		var ls: Vector2i = editor._line_start
		if rs.x >= 0:
			cells = editor.box_cells(rs, h) if editor.mode == "box" else editor.rect_cells(rs, h)
		elif ls.x >= 0:
			cells = editor.line_brush_cells(ls, h)
		elif (editor._terrain_tool() and editor.mode == "brush") or editor._scattering():
			cells = editor.brush_cells(h)
		for c in cells:
			draw_rect(Rect2(Vector2(c) * T, Vector2(T, T)), Color(1, 1, 0.4, 0.22))
		var w := 4.0 if editor._pad_cursor else 2.0
		draw_rect(Rect2(Vector2(h) * T, Vector2(T, T)), Color(1, 1, 0.5, 0.9), false, w)
		if editor.show_links:
			_draw_links(m, T)
		var area: Rect2i = editor._area
		if area.has_area():
			draw_rect(Rect2(Vector2(area.position) * T, Vector2(area.size) * T), Color(1.0, 0.8, 0.2, 0.14))
			draw_rect(Rect2(Vector2(area.position) * T, Vector2(area.size) * T), Color(1.0, 0.8, 0.2), false, 4.0)
		if editor._pasting:
			var clip: Dictionary = editor.clipboard
			draw_rect(Rect2(Vector2(h) * T, Vector2(int(clip.w), int(clip.h)) * T), Color(0.4, 0.9, 1.0, 0.2))
			for e: Dictionary in clip.get("ents", []):
				var at := Vector2(h) + Vector2(int(e.off[0]), int(e.off[1]))
				var icon: Texture2D = Catalog.palette_icon(str(e.type), m.theme)
				if icon != null:
					draw_texture_rect(icon, Rect2(at * T + Vector2(T * 0.1, T * 0.04), Vector2(T * 0.8, T * 0.8)), false, Color(1, 1, 1, 0.7))
		if editor.show_jump:
			draw_arc(editor.cell_center(h), T * editor.JUMP_CELLS, 0.0, TAU, 48, Color(0.5, 1.0, 0.6, 0.8), 3.0)
		if editor.share != null and editor.share.on:  # the others editing with you, where they are
			editor.share.draw_cursors(self, func(c: Vector2i) -> Rect2: return Rect2(Vector2(c) * T, Vector2(T, T)),
				ThemeDB.fallback_font, 20)

	## Switches to what they power, and each warp to where it leads.
	func _draw_links(m: MapData, T: float) -> void:
		for a: Dictionary in m.entities:
			var from: Vector2 = editor.cell_center(m.node_cell(a))
			var type := str(a.get("type", ""))
			if type == "warp" and str(a.get("to", "")) != "":
				for b: Dictionary in m.entities:
					if b.get("type", "") == "warp" and str(b.get("id", "")) == str(a.to):
						var to: Vector2 = editor.cell_center(m.node_cell(b))
						draw_line(from, to, Color(0.5, 0.9, 1.0, 0.8), 4.0)
						draw_circle(to, 9.0, Color(0.5, 0.9, 1.0))
			if type in ["plate", "lever", "pswitch", "target", "helper"]:
				for b: Dictionary in m.entities:
					if b != a and not str(b.get("type", "")) in ["plate", "lever", "pswitch", "target", "helper"] \
							and b.has("channel") and int(b.channel) == int(a.get("channel", 0)) and int(b.channel) != 0:
						var to: Vector2 = editor.cell_center(m.node_cell(b))
						draw_line(from, to, Color(1.0, 0.8, 0.3, 0.8), 4.0)
						draw_circle(to, 9.0, Color(1.0, 0.8, 0.3))


## The whole map in a corner: click or drag to jump there.
class Minimap extends Control:
	var editor

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		clip_contents = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # (its cells crisp)

	var stale := true
	var _pic: ImageTexture
	var _seen := Rect2()

	func _process(_d: float) -> void:
		var cam: Camera2D = editor.cam
		var box := Rect2(cam.position, Vector2(cam.zoom.x, size.x))
		if stale or box != _seen:  # (the view box follows the camera; the island only redrawn when it changed)
			_seen = box
			queue_redraw()

	## The island, a pixel a cell: its ground lighter the higher, its things on top.
	func _bake(m: MapData) -> void:
		stale = false
		var img := Image.create(maxi(m.width, 1), maxi(m.depth, 1), false, Image.FORMAT_RGBA8)
		img.fill(Color(0.05, 0.08, 0.15, 0.85))
		var top := 1
		for z in m.depth:
			for x in m.width:
				top = maxi(top, m.height_at(x, z))
		for z in m.depth:
			for x in m.width:
				if m.has_ground(x, z):
					var h := m.height_at(x, z)
					img.set_pixel(x, z, Color(0.3, 0.55, 0.3).lightened(0.35 * float(h) / float(top)) if h >= 0 \
						else Color(0.3, 0.55, 0.3).darkened(minf(-0.06 * h, 0.5)))
		for e: Dictionary in m.entities:
			var c := m.node_cell(e)
			if m.in_bounds(c.x, c.y):
				var group: String = Catalog.TYPES.get(str(e.get("type", "")), {}).get("group", "")
				img.set_pixel(c.x, c.y, Color(1.0, 0.3, 0.3) if group in ["Enemies", "Hazards", "Bosses"] else Color(1.0, 0.85, 0.3))
		for n: Dictionary in m.nodes:
			var c2 := m.node_cell(n)
			if m.in_bounds(c2.x, c2.y):
				img.set_pixel(c2.x, c2.y, Color.WHITE)
		if _pic != null and _pic.get_size() == Vector2(img.get_size()):
			_pic.update(img)
		else:
			_pic = ImageTexture.create_from_image(img)

	func _cell_size() -> float:
		var m: MapData = editor.map
		return minf(size.x / maxf(m.width, 1), size.y / maxf(m.depth, 1))

	func _draw() -> void:
		var m: MapData = editor.map
		if m == null:
			return
		var s := _cell_size()
		if stale or _pic == null:
			_bake(m)
		draw_texture_rect(_pic, Rect2(Vector2.ZERO, Vector2(m.width, m.depth) * s), false)
		var cam: Camera2D = editor.cam
		var half := get_viewport_rect().size * 0.5 / cam.zoom.x / 64.0
		draw_rect(Rect2((cam.position / 64.0 - half) * s, half * 2.0 * s), Color(1, 1, 1, 0.9), false, 2.0)

	func _gui_input(event: InputEvent) -> void:
		var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var dragged: bool = event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0
		if pressed or dragged:
			editor.cam.position = event.position / _cell_size() * 64.0
			editor.canvas.queue_redraw()
			editor.overlay.queue_redraw()
