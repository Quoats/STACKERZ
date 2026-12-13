class_name Preload

## Reads a whole world ahead. The moment a world map has loaded (still behind the loading screen), every
## stage the map leads to is read in: each one's tiles, its backdrop pictures, its music and the sprites of
## everything in it. They're kept, so going into a stage builds it from memory instead of reading files
## (a stage used to load its backdrop and music afresh every time, and the first visit read everything).
## Online that matters twice: the round starts once everyone's loaded (Net.round_loaded), so the slowest
## machine's load is everyone's wait. In a browser only the files (stages, music) are read ahead, no pictures:
## a phone's video memory can't hold every stage's backdrops and sprites at once.

static var _keep: Dictionary = {}        # path -> Resource (kept loaded)
static var _done: Dictionary = {}        # stage path -> true: read already
static var _themes: Dictionary = {}      # theme -> true: its tiles and backdrop read


## `path` loaded once and kept (Art's backdrops, Music's tracks).
static func res(path: String) -> Resource:
	if not _keep.has(path):
		_keep[path] = load(path)
	return _keep[path]


## Every stage the map at `map_path` leads to, read ahead. Returns how many were new.
static func world(map_path: String) -> int:
	if Content.text(map_path) == "":
		return 0  # (a map that's only in memory: the editor's playtest, a test)
	var m := MapData.load_file(map_path)
	if m == null:
		return 0
	var deps := m.dependencies()
	var n := 0
	for path: String in deps.levels + deps.minigames:
		if stage(path):
			n += 1
	return n


## One stage read ahead (its file, tiles, backdrop, music, sprites). False if it was already.
static func stage(path: String) -> bool:
	if path == "" or _done.has(path):
		return false
	_done[path] = true
	var d: Variant = Content.json(path)
	if not d is Dictionary:
		return false
	var theme := str(d.get("theme", "meadow"))
	# (a browser reads ahead only what isn't pictures: every stage's backdrops and sprite sheets kept in video
	# memory came to 370 MB on World 1 - a phone's browser drops the whole page at that: "WebGL context lost")
	var pictures := not OS.has_feature("web")
	if not _themes.has(theme):
		_themes[theme] = true
		if pictures:
			Art.tileset(theme)
			var info := Art.theme_info(theme)
			var key := "bg_ink" if Art.ink_on() and info.has("bg_ink") else "bg"  # (only the style in use)
			for p: String in info.get(key, []):
				if ResourceLoader.exists(p):
					res(p)
	var track := str(d.get("music", ""))
	if track == "":
		track = Music.for_theme(theme)
	Music.preload_track(track)
	if not pictures:
		return true
	var seen := {}
	for e: Dictionary in d.get("entities", []):
		var t := str(e.get("type", ""))
		if t == "" or seen.has(t):
			continue
		seen[t] = true
		if Art.has_sprite(t):
			Art.frames(t)
	return true
