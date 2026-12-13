class_name EditorFiles

## The Level Editor's and World Editor's own files: renaming one (Save with a new name in the box),
## deleting one (the bin button), and what neither may do to the campaign's own files. A world map
## points at level files (its level nodes) and at other maps (its pipes), so a rename takes those
## along, and a delete is refused while something still points at the file.

const MAP_DIRS := ["res://maps/", "user://maps/"]


## A file the campaign itself plays (a world's map, a campaign or secret level): it keeps its name
## and can't be deleted from the editors (Save as makes a copy to play with instead).
static func is_campaign(p: String) -> bool:
	if Session.LEVELS.has(p) or p == Session.SECRET_LEVEL:
		return true
	for w in Session.WORLDS.size():
		if str(Session.WORLDS[w].get("map", "res://maps/world_%d.json" % (w + 1))) == p:
			return true
	return false


## Every map file but `except`.
static func _maps(except := "") -> Array[String]:
	var out: Array[String] = []
	for dir in MAP_DIRS:
		var d := DirAccess.open(dir)
		if d == null:
			continue
		for f in d.get_files():
			if f.ends_with(".json") and dir + f != except:
				out.append(dir + f)
	return out


## The maps that point at `p` (a level node playing it, or a pipe to it), by file name.
static func used_by(p: String) -> Array[String]:
	var out: Array[String] = []
	for m in _maps(p):
		if FileAccess.get_file_as_string(m).contains(JSON.stringify(p)):
			out.append(m.get_file().get_basename())
	return out


## Every map that pointed at `old` points at `new` instead. Returns how many maps changed.
static func retarget(old: String, new: String) -> int:
	var n := 0
	var a := JSON.stringify(old)
	for m in _maps():
		var text := FileAccess.get_file_as_string(m)
		if not text.contains(a):
			continue
		var f := FileAccess.open(m, FileAccess.WRITE)
		if f == null:
			continue
		f.store_string(text.replace(a, JSON.stringify(new)))
		f.close()
		n += 1
	return n


## What typing `typed` in the name box means for the file at `p`: "" (Save in place), "!" (don't
## save: the name's taken), or the path to rename it to. `say` gets the reason for "!" or a note.
static func rename_target(p: String, typed: String, say: Callable) -> String:
	var n := typed.strip_edges().to_snake_case().validate_filename()
	if p == "" or n == "" or n == p.get_file().get_basename():
		return ""
	if is_campaign(p):
		say.call("Saved in place: the campaign plays this file, so it keeps its name (Save as makes a copy with the new one)")
		return ""
	var to := p.get_base_dir() + "/" + n + ".json"  # (beside the old one)
	if FileAccess.file_exists(to):
		say.call("There's already a %s - pick another name, or open that one" % to.get_file())
		return "!"
	return to


## After saving under `to`, the old file goes and everything that pointed at it follows.
static func finish_rename(old: String, to: String) -> String:
	var moved := retarget(old, to)
	DirAccess.remove_absolute(old)
	return "Renamed %s to %s" % [old.get_file(), to.get_file()] + \
		("  (and updated %d map%s that used it)" % [moved, "" if moved == 1 else "s"] if moved > 0 else "")


## Why `p` can't be deleted ("" when it can).
static func cant_delete(p: String) -> String:
	if p == "" or not FileAccess.file_exists(p):
		return "Nothing saved to delete yet"
	if is_campaign(p):
		return "The campaign plays this one, so it can't be deleted"
	var users := used_by(p)
	if not users.is_empty():
		return "%s is still used by: %s - take it out of those first" % [p.get_file(), ", ".join(users)]
	return ""


## Save as onto `to`: refused ("!" and why) when that's a different file that's already there.
static func save_as_clash(current: String, to: String) -> String:
	if to != current and FileAccess.file_exists(to):
		return "There's already a %s - type a new name (Save writes over the file you have open)" % to.get_file()
	return ""


static func delete(p: String) -> bool:
	return DirAccess.remove_absolute(p) == OK
