class_name Content

## Where the game reads its levels and maps. Locally that's the files on disk.
## Online, a guest reads only what the host sent with each round (Net bundles
## every file a round needs), so all machines play the same data, even levels
## and maps the host made in the editors and the guests don't have.

static var remote: Dictionary = {}   # path -> file text, from the host
static var use_remote := false       # true while joined to someone else's game


static func exists(path: String) -> bool:
	if use_remote:
		return remote.has(path)
	return path != "" and FileAccess.file_exists(path)


static func text(path: String) -> String:
	if use_remote:
		return str(remote.get(path, ""))
	return FileAccess.get_file_as_string(path) if exists(path) else ""


## The parsed JSON of a file, or null if it's missing or broken.
static func json(path: String) -> Variant:
	var t := text(path)
	return JSON.parse_string(t) if t != "" else null


## The host: path -> text for every one of `paths` it has.
static func bundle(paths: Array) -> Dictionary:
	var out := {}
	for p: String in paths:
		if p != "" and FileAccess.file_exists(p):
			out[p] = FileAccess.get_file_as_string(p)
	return out


## Back to reading this machine's own files.
static func reset() -> void:
	use_remote = false
	remote.clear()
