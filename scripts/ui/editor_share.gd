class_name EditorShare extends RefCounted

## Editing together online (both editors): with the game connected (a hosted game or a room code, the same
## connection online play uses), Share sends the open level or island to everyone else in the room, and from
## then on every change goes out as a small patch - only the rows that changed (a level's tiles, an island's
## heights and ground) and whatever else changed (the things, nodes, paths, props, its name and theme). Patches
## from others are merged into yours row by row, so two people painting different parts never undo each
## other; two changing the same row: the newer one wins. Everyone sees the others' cursors, in their colour,
## with their name. Each machine saves its own copy when it likes. (Net.editor_send carries the messages.)

const SEND_EVERY := 0.15     # changes go out at most this often
const CURSOR_EVERY := 0.1
const ROWS := {"level": ["tiles"], "island": ["height", "ground"]}

var editor                   # the level editor or the Island Editor (get_doc / set_doc / doc_kind)
var kind := "level"          # "level" or "island"
var on := false
var peers := {}              # peer -> {name, color, cell, tool, t}
var _base := {}              # the document as last sent or merged: what a change is measured against
var _send_t := 0.0
var _cur_t := 0.0
var _last_cell := Vector2i(-999, -999)


func _init(p_editor, p_kind: String) -> void:
	editor = p_editor
	kind = p_kind
	if not Net.editor_message.is_connected(_on_message):
		Net.editor_message.connect(_on_message)


func available() -> bool:
	return Net.is_online()


## Share on: everyone gets this document now (they open it), then its changes as they happen.
func start() -> void:
	if not available():
		return
	on = true
	_base = editor.get_doc().duplicate(true)
	Net.editor_send({"t": "doc", "kind": kind, "doc": _base, "name": _my_name(), "color": _my_color()})


func stop() -> void:
	on = false
	peers.clear()
	Net.editor_send({"t": "bye", "kind": kind})


## Each frame (the editor's _process): send what changed, and where my cursor is.
func step(delta: float, cell: Vector2i, tool_name: String) -> void:
	if not on:
		return
	if not available():
		on = false
		peers.clear()
		return
	_send_t += delta
	_cur_t += delta
	if _send_t >= SEND_EVERY:
		_send_t = 0.0
		var patch := _diff(_base, editor.get_doc())
		if not patch.is_empty():
			patch["t"] = "patch"
			patch["kind"] = kind
			Net.editor_send(patch)
			_base = editor.get_doc().duplicate(true)
	if _cur_t >= CURSOR_EVERY and cell != _last_cell:
		_cur_t = 0.0
		_last_cell = cell
		Net.editor_send({"t": "cur", "kind": kind, "cell": [cell.x, cell.y], "tool": tool_name, "name": _my_name(),
			"color": _my_color()})


## What changed from `a` to `b`: {"rows": {key: {index: row}}, "set": {key: value}} (empty: nothing).
func _diff(a: Dictionary, b: Dictionary) -> Dictionary:
	var rows := {}
	var sets := {}
	for key: String in b:
		if key in ROWS[kind]:
			var ra: Array = a.get(key, [])
			var rb: Array = b[key]
			if ra.size() != rb.size():
				sets[key] = rb
				continue
			var changed := {}
			for i in rb.size():
				if str(ra[i]) != str(rb[i]):
					changed[str(i)] = str(rb[i])
			if not changed.is_empty():
				rows[key] = changed
		elif not a.has(key) or JSON.stringify(a[key]) != JSON.stringify(b[key]):
			sets[key] = b[key]
	for key: String in a:
		if not b.has(key):
			sets[key] = null
	if rows.is_empty() and sets.is_empty():
		return {}
	return {"rows": rows, "set": sets}


func _on_message(from: int, msg: Dictionary) -> void:
	if str(msg.get("kind", "")) != kind:
		return
	match str(msg.get("t", "")):
		"doc":  # someone shared theirs: open it (and share back from now on)
			_base = (msg.get("doc", {}) as Dictionary).duplicate(true)
			editor.set_doc(_base.duplicate(true), "%s's %s" % [str(msg.get("name", "a friend")), kind])
			on = true
			_seen(from, msg)
		"patch":
			if not on:
				return
			var doc: Dictionary = editor.get_doc()
			var mine := _diff(_base, doc)  # (my own changes not sent yet: kept on top)
			_apply(doc, msg)
			_apply(_base, msg)
			if not mine.is_empty():
				_apply(doc, mine)
			editor.set_doc(doc, "")
		"cur":
			_seen(from, msg)
		"bye":
			peers.erase(from)


func _apply(doc: Dictionary, patch: Dictionary) -> void:
	var rows: Dictionary = patch.get("rows", {})
	for key: String in rows:
		var arr: Array = (doc.get(key, []) as Array).duplicate()
		for i: String in rows[key]:
			var at := int(i)
			if at >= 0 and at < arr.size():
				arr[at] = rows[key][i]
		doc[key] = arr
	var sets: Dictionary = patch.get("set", {})
	for key: String in sets:
		if sets[key] == null:
			doc.erase(key)
		else:
			doc[key] = sets[key]


func _seen(from: int, msg: Dictionary) -> void:
	var p: Dictionary = peers.get(from, {})
	p.name = str(msg.get("name", p.get("name", "Friend")))
	p.color = int(msg.get("color", p.get("color", 1)))
	if msg.has("cell"):
		p.cell = Vector2i(int(msg.cell[0]), int(msg.cell[1]))
		p.tool = str(msg.get("tool", ""))
	peers[from] = p


static func _my_name() -> String:
	var n := Session.tag_of(0)
	return n if n != "P1" else Net.machine_name(Net.my_peer())


static func _my_color() -> int:
	return int(Session.roster[0].get("color", 0)) if not Session.roster.is_empty() else 0


## The others' cursors on the editor's canvas (its overlay calls this): a ring in their colour and their name.
func draw_cursors(canvas: CanvasItem, cell_rect: Callable, font: Font, size: int) -> void:
	for peer: int in peers:
		var p: Dictionary = peers[peer]
		if not p.has("cell"):
			continue
		var r: Rect2 = cell_rect.call(p.cell)
		var col := Session.look_color(int(p.get("color", 1)))
		canvas.draw_rect(r, Color(col, 0.25))
		canvas.draw_rect(r, col, false, maxf(r.size.x / 16.0, 2.0))
		var label := "%s  %s" % [str(p.get("name", "")), str(p.get("tool", ""))]
		canvas.draw_string_outline(font, r.position + Vector2(0, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0, 0, 0, 0.8))
		canvas.draw_string(font, r.position + Vector2(0, -6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
