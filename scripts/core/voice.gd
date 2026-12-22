class_name Voice

## Reads the game's verses and words aloud: recorded lines (a warm, natural voice: assets/voice, made by
## tools/make_voice.py) sentence by sentence, and the computer's own voice (the browser's speech, or Windows')
## for anything not recorded. Player names aren't read (they're on screen). Every machine reads its own
## (Session.settings "read_aloud"). Presentation only: the sim never waits on it.

const PREFER: Array[String] = ["Natural", "Neural", "Online", "Google", "Aria", "Jenny", "Guy", "Samantha", "Daniel", "Zira"]
const INDEX := "res://assets/voice/index.json"
const DIR := "res://assets/voice/"
const NAME := "{n}"

static var _voice := ""
static var _index: Dictionary = {}
static var _loaded := false
static var _player: AudioStreamPlayer
static var _queue: Array[String] = []


static func on() -> bool:
	return bool(Session.settings.get("read_aloud", true))


## Says `text` now (cutting off whatever it was saying): the recorded lines if most of it is recorded, else the
## computer's voice.
static func say(text: String) -> void:
	if not on() or text.strip_edges() == "":
		return
	stop()
	var files := clips(text)
	if not files.is_empty():
		_queue = files
		_next()
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var v := _pick()
	if v == "":
		return  # (a browser's voices come a moment after it starts: the next line finds them)
	var vol := clampi(int(float(Session.settings.get("volume", 1.0)) * 100.0), 0, 100)
	DisplayServer.tts_speak(spoken(text), v, vol, 1.0, 0.95, 0, true)


static func stop() -> void:
	_queue.clear()
	if _player != null and is_instance_valid(_player):
		_player.stop()
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


## The recorded clips for `text`, in order: empty when under half its words are recorded (then the computer reads
## all of it, never half in one voice and half in another). Unrecorded bits that are only names or numbers are
## skipped.
static func clips(text: String, names: Array = []) -> Array[String]:
	_load()
	var out: Array[String] = []
	if _index.is_empty():
		return out
	var words := 0
	var have := 0
	for piece in pieces(text, names):
		var k := key(piece)
		var n := k.split(" ", false).size()
		words += n
		if _index.has(k):
			have += n
			out.append(str(_index[k]))
	if have * 2 < words:
		out.clear()
	return out


## `text` as spoken sentences (and phrases ending in a colon), each player's name as {n}.
static func pieces(text: String, names: Array = []) -> Array[String]:
	var t := spoken(text)
	var tags: Array = names.duplicate()
	if tags.is_empty():
		for slot in Session.MAX_PLAYERS:
			tags.append(Session.tag_of(slot))
	tags.sort_custom(func(a, b): return str(a).length() > str(b).length())
	for tag in tags:
		var s := str(tag).strip_edges()
		if s.length() >= 2:
			t = RegEx.create_from_string("(?<![\\w])" + _escape(s) + "(?![\\w])").sub(t, NAME, true)
	var out: Array[String] = []
	for m in RegEx.create_from_string("[^.!?:;]+[.!?:;]*").search_all(t):
		var p := m.get_string().strip_edges()
		if key(p) != "":
			out.append(p)
	return out


## A sentence's lookup key: lower case, letters, numbers and {n}, single spaces.
static func key(s: String) -> String:
	var t := RegEx.create_from_string("[^a-z0-9{}]+").sub(s.to_lower(), " ", true)
	return t.strip_edges()


## The words as they're best read: "John 3:16" as "John chapter 3, verse 16", no quote marks or brackets.
static func spoken(text: String) -> String:
	var t := text.replace("\n", ". ").replace("\"", "").replace("  - ", ". ").replace(" - ", ", ")
	var re := RegEx.create_from_string("(\\d+):(\\d+)-(\\d+)")
	t = re.sub(t, "chapter $1, verses $2 to $3", true)
	re = RegEx.create_from_string("(\\d+):(\\d+)")
	t = re.sub(t, "chapter $1, verse $2", true)
	re = RegEx.create_from_string("\\([^)]*\\)")
	return re.sub(t, "", true).strip_edges()


static func _escape(s: String) -> String:
	var out := ""
	for c in s:
		out += ("\\" + c) if "\\^$.|?*+()[]{}".contains(c) else c
	return out


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(INDEX):
		var d = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
		if d is Dictionary:
			_index = d


static func _next() -> void:
	if _queue.is_empty():
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		_queue.clear()
		return
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.name = "Voice"
		_player.bus = &"Master"
		tree.root.add_child.call_deferred(_player)
		_player.finished.connect(_next)
	var f: String = _queue.pop_front()
	var s = load(DIR + f) if ResourceLoader.exists(DIR + f) else null
	if s == null:
		_next()
		return
	_player.stream = s
	if _player.is_inside_tree():
		_player.play()
	else:
		_player.ready.connect(_player.play, CONNECT_ONE_SHOT)


static func _pick() -> String:
	if _voice != "":
		return _voice
	var best := ""
	var score := -1
	for d: Dictionary in DisplayServer.tts_get_voices():
		var lang := str(d.get("language", ""))
		if not lang.begins_with("en"):
			continue
		var nm := str(d.get("name", ""))
		var s := 1
		for k in PREFER:
			if nm.contains(k):
				s += 2
		if lang.replace("_", "-") == "en-US":
			s += 1
		if s > score:
			score = s
			best = str(d.get("id", ""))
	_voice = best
	return best
