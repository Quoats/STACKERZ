class_name Creator
extends Node

## The one creation tool: the level editor and the Island Editor in one scene. Their shared tabs (2D Level,
## 3D, Island) switch between them at once, with no loading screen, and the editor you leave stays as it is
## (its file, camera, selection, undo) until you come back. An editor is only built the first time its tab
## is used. What passes between them is unchanged: Session.editor_stash, section_edit, world_edit and
## editor_open, which an editor picks up when it's shown again (on_shown) and otherwise keeps its own state.
##
## editor.tscn and world_editor.tscn still run on their own (the tests and captures use them): with no
## Creator above them, an editor's switches load the other's scene as before.

const SCENE := "res://scenes/creator.tscn"
const SCRIPTS := {"level": "res://scripts/ui/editor.gd", "island": "res://scripts/ui/world_editor.gd"}
const STANDALONE := {"level": "res://scenes/editor.tscn", "island": "res://scenes/world_editor.tscn"}

## Which editor the next Creator opens on ("level" or "island").
static var start := "level"

var editors := {}   # "level" / "island" -> the editor (built on first use)
var current := ""


## The scene to go to for the creation tool, opening on `tab`.
static func scene_for(tab: String) -> String:
	start = tab
	return SCENE


func _ready() -> void:
	get_viewport().world_2d = World2D.new()  # (once, for both: an editor inside a Creator leaves it alone)
	show_editor(start)


## The editor showing now.
func shown() -> Node:
	return editors.get(current)


## Switch to the level editor ("level") or the Island Editor ("island"). Called by the editors in place of
## loading the other's scene (go_to).
func show_editor(tab: String) -> void:
	if tab == current:
		editors[tab].on_shown()
		return
	if current != "":
		editors[current].set_active(false)
	current = tab
	if not editors.has(tab):
		var ed := Node2D.new()
		ed.name = "LevelEditor" if tab == "level" else "IslandEditor"
		ed.set_script(load(SCRIPTS[tab]))
		ed.set("creator", self)
		editors[tab] = ed
		add_child(ed)  # (its _ready opens whatever was handed to it)
	else:
		editors[tab].set_active(true)
		editors[tab].on_shown()


## An editor's way to the other one: through its Creator when it has one, else by loading that editor's scene.
static func go_to(from: Node, tab: String) -> void:
	var c = from.get("creator")
	if c != null and is_instance_valid(c):
		c.show_editor.call_deferred(tab)  # (not in the middle of the leaving editor's own input handling)
	else:
		Loading.go(STANDALONE[tab])
