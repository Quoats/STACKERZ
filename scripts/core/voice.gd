class_name Voice

## Reads the game's verses and words aloud with the computer's own voice (the browser's speech, or Windows'
## voices: the clearest English one there is). Every machine reads its own (Session.settings "read_aloud").
## Presentation only: the sim never waits on it.

const PREFER: Array[String] = ["Natural", "Neural", "Online", "Google", "Aria", "Jenny", "Guy", "Samantha", "Daniel", "Zira"]

static var _voice := ""


static func on() -> bool:
	return bool(Session.settings.get("read_aloud", true)) and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)


## Says `text` now (cutting off whatever it was saying).
static func say(text: String) -> void:
	if not on() or text.strip_edges() == "":
		return
	var v := _pick()
	if v == "":
		return  # (a browser's voices come a moment after it starts: the next line finds them)
	var vol := clampi(int(float(Session.settings.get("volume", 1.0)) * 100.0), 0, 100)
	DisplayServer.tts_speak(spoken(text), v, vol, 1.0, 0.95, 0, true)


static func stop() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		DisplayServer.tts_stop()


## The words as they're best read: "John 3:16" as "John chapter 3, verse 16", no quote marks or brackets.
static func spoken(text: String) -> String:
	var t := text.replace("\n", ". ").replace("\"", "").replace("  - ", ". ").replace(" - ", ", ")
	var re := RegEx.create_from_string("(\\d+):(\\d+)-(\\d+)")
	t = re.sub(t, "chapter $1, verses $2 to $3", true)
	re = RegEx.create_from_string("(\\d+):(\\d+)")
	t = re.sub(t, "chapter $1, verse $2", true)
	re = RegEx.create_from_string("\\([^)]*\\)")
	return re.sub(t, "", true).strip_edges()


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
