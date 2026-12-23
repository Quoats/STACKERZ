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
static var _lines: Array[Dictionary] = []   # being read (the first) and waiting: {id, text, topic, card, clips, until, tts}
static var _count := 0
const WAITING := 8        # this many at most: past it a new one is only shown


static func on() -> bool:
	return bool(Session.settings.get("read_aloud", true))


## Says `text`: after whatever is being said, so two finds in a row are read one after the other, never over each other.
## A line on a `topic` takes the place of an earlier one on it (a page turned: not the last page first). Returns the
## line's number for done() (0: it isn't read), so its words can stay up till it has been read.
static func say(text: String, topic := "") -> int:
	if not on() or text.strip_edges() == "":
		return 0
	if topic != "":
		stop(topic)
	for l: Dictionary in _lines:
		if l.text == text:
			return l.id  # (being read, or about to be: once is enough)
	if _lines.size() >= WAITING:
		return 0
	_count += 1
	_lines.append({"id": _count, "text": text, "topic": topic, "card": null, "clips": [], "until": 0, "started": false, "tts": false})
	if _lines.size() == 1:
		_begin()
	return _count if not _lines.is_empty() and _lines[-1].id == _count else 0


## Has line `id` been read (or dropped)?
static func done(id: int) -> bool:
	return id <= 0 or not _lines.any(func(l: Dictionary) -> bool: return int(l.id) == id)


## The words of line `id` are on this card: the line isn't started any more once the card is gone (the level left).
static func shown_on(id: int, card: Node) -> void:
	for l: Dictionary in _lines:
		if int(l.id) == id:
			l.card = weakref(card)


## About how long `text` takes to read, in seconds: from its words alone, so it's the same on every machine (the sim's
## own scenes wait on this, never on the voice itself).
static func seconds(text: String) -> float:
	return 1.2 + spoken(text).split(" ", false).size() * 0.42


## Quiet: everything, or only the lines on `topic`.
static func stop(topic := "") -> void:
	var cut := false
	for i in range(_lines.size() - 1, -1, -1):
		if topic == "" or _lines[i].topic == topic:
			cut = cut or i == 0
			_lines.remove_at(i)
	if cut or topic == "":
		_hush()
		if not _lines.is_empty():
			_begin()


static func _hush() -> void:
	if _player != null and is_instance_valid(_player):
		_player.stop()
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


## Starts the first line there is that can be read.
static func _begin() -> void:
	while not _lines.is_empty():
		var l: Dictionary = _lines[0]
		if l.card != null and (l.card as WeakRef).get_ref() == null:
			_lines.pop_front()
			continue
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null:
			_lines.clear()
			return
		_reader(tree)
		l.started = true
		l.clips = clips(l.text)
		if not (l.clips as Array).is_empty():
			_next_clip()
			return
		if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
			var v := _pick()  # (a browser's voices come a moment after it starts: the next line finds them)
			if v != "":
				var vol := clampi(int(float(Session.settings.get("volume", 1.0)) * 100.0), 0, 100)
				DisplayServer.tts_speak(spoken(l.text), v, vol, 1.0, 0.95, 0, true)
				l.tts = true
				l.from = Time.get_ticks_msec()
				l.until = Time.get_ticks_msec() + int(seconds(l.text) * 1800.0) + 4000
				return
		_lines.pop_front()


## The line being read is finished: a breath, then the next.
static func _finish() -> void:
	if not _lines.is_empty():
		_lines.pop_front()
	_begin()


## Each frame while there's something to read (Reader): the computer's voice says when it's done only when asked, and
## nothing stuck (a browser that won't start its sound) may hold the rest up.
static func _tick() -> void:
	if _lines.is_empty() or not _lines[0].started:
		return
	if not on():
		stop()
		return
	var l: Dictionary = _lines[0]
	var now := Time.get_ticks_msec()
	if l.tts and now - int(l.from) > 700 and not DisplayServer.tts_is_speaking():
		_finish()
	elif now > int(l.until):
		_hush()
		_finish()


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


class Reader extends AudioStreamPlayer:
	func _process(_delta: float) -> void:
		Voice._tick()


static func _reader(tree: SceneTree) -> void:
	if _player != null and is_instance_valid(_player):
		return
	_player = Reader.new()
	_player.name = "Voice"
	_player.bus = &"Master"
	_player.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(_player)
	_player.finished.connect(_next_clip)


## The next recorded clip of the line being read, or on to the next line after its last.
static func _next_clip() -> void:
	if _lines.is_empty() or _lines[0].tts:
		return
	var l: Dictionary = _lines[0]
	var s: AudioStream = null
	while s == null and not (l.clips as Array).is_empty():
		var f: String = (l.clips as Array).pop_front()
		s = load(DIR + f) if ResourceLoader.exists(DIR + f) else null
	if s == null:
		_finish()
		return
	l.until = Time.get_ticks_msec() + int(s.get_length() * 1000.0) + 3000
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
