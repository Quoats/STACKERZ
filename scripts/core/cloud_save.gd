class_name CloudSave extends Node

## The browser build's cloud save: the saves (save slots, settings, controls, looks) are backed up
## to quoats.xyz (QuoatsSite's /api/game-saves) under this browser's save code, a few KB each time
## something changes. Typing the code on another phone or PC (Save slots, Load a code) brings the
## saves there. Made by Session on the web build only; the Windows build keeps its saves on the PC.

const API := "https://quoats.xyz/api/game-saves/"
const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # (no 0/O or 1/I: easy to read out and type)
const CHECK := 5.0  # seconds between looks for a changed save
const FILE_RE := "^(save_\\d{1,2}|settings|bindings|looks)\\.cfg$"

static var instance: CloudSave
static var status := ""  # one line for the Save slots panel

var _t := 3.0
var _last := ""   # what was last backed up (a hash of the files)
var _sending := ""
var _busy := false
var _fetching := ""
var _put: HTTPRequest
var _get: HTTPRequest
var _re := RegEx.create_from_string(FILE_RE)


func _ready() -> void:
	instance = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	_put = HTTPRequest.new()
	_put.timeout = 20.0
	add_child(_put)
	_put.request_completed.connect(_put_done)
	_get = HTTPRequest.new()
	_get.timeout = 20.0
	add_child(_get)
	_get.request_completed.connect(_get_done)
	code()
	status = "Backs up by itself while you play"


## This browser's save code (12 letters / digits), made the first time.
static func code() -> String:
	var c := str(Session.settings.get("cloud_code", ""))
	if c.length() != 12:
		var bytes := Crypto.new().generate_random_bytes(12)
		c = ""
		for b in bytes:
			c += ALPHABET[b % ALPHABET.length()]
		Session.settings["cloud_code"] = c
		Session.save_settings()
	return c


## "K7QF-2MZD-X9PA"
static func pretty(c: String) -> String:
	return "%s-%s-%s" % [c.substr(0, 4), c.substr(4, 4), c.substr(8, 4)]


func _files() -> Dictionary:
	var files := {}
	for f in DirAccess.get_files_at("user://"):
		if _re.search(f) != null:
			files[f] = FileAccess.get_file_as_string("user://" + f)
	return files


func _process(dt: float) -> void:
	if _busy:
		return
	_t -= dt
	if _t > 0.0:
		return
	_t = CHECK
	var files := _files()
	if files.is_empty():
		return
	var h := JSON.stringify(files).sha256_text()
	if h == _last:
		return
	_busy = true
	_sending = h
	var body := JSON.stringify({files = files, version = str(ProjectSettings.get_setting("application/config/version", ""))})
	if _put.request(API + code(), ["Content-Type: application/json"], HTTPClient.METHOD_PUT, body) != OK:
		_busy = false


func _put_done(result: int, response: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_busy = false
	if result == HTTPRequest.RESULT_SUCCESS and response == 200:
		_last = _sending
		status = "Backed up %s" % Time.get_time_string_from_system().substr(0, 5)
	elif response == 429:
		_t = 8.0  # (saved a moment ago: the next look sends it)
	else:
		_t = 30.0
		status = "Couldn't reach quoats.xyz: trying again soon"


## Load a code: asks for it (the browser's own box), then brings that save here and restarts.
func ask_and_load() -> void:
	var typed = JavaScriptBridge.eval("prompt('Type a STACKERZ save code (from Save slots on your other device):', '')", true)
	if typed == null or str(typed).strip_edges() == "":
		return
	var c := str(typed).to_upper()
	var clean := ""
	for ch in c:
		if ALPHABET.contains(ch):
			clean += ch
	if clean.length() != 12:
		JavaScriptBridge.eval("alert('A save code is 12 letters and numbers, like K7QF-2MZD-X9PA.')", true)
		return
	if clean == code():
		JavaScriptBridge.eval("alert('That is this device\\'s own code: these saves are already backed up to it.')", true)
		return
	_fetching = clean
	status = "Looking for that save..."
	if _get.request(API + clean) != OK:
		status = "Couldn't reach quoats.xyz"


func _get_done(result: int, response: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response != 200:
		status = "No save with that code" if response == 404 else "Couldn't reach quoats.xyz"
		JavaScriptBridge.eval("alert(%s)" % JSON.stringify(status), true)
		return
	var data = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("files")) != TYPE_DICTIONARY:
		status = "That save couldn't be read"
		return
	for f in data.files:  # (whatever a code brings back is someone's file: plain values only)
		if typeof(data.files[f]) == TYPE_STRING and not Session.safe_text(data.files[f]):
			status = "That save isn't safe to load"
			JavaScriptBridge.eval("alert(%s)" % JSON.stringify(status), true)
			return
	var when := str(data.get("updated", "")).substr(0, 10)
	var ok = JavaScriptBridge.eval("confirm(%s)" % JSON.stringify(
		"Load the save %s (backed up %s)? It replaces the saves in this browser." % [pretty(_fetching), when]), true)
	if ok != true:
		status = "Kept this browser's saves"
		return
	_busy = true  # (no backing up the old saves over the new ones)
	var mine := code()
	for f in data.files:
		if _re.search(str(f)) != null and typeof(data.files[f]) == TYPE_STRING:
			var text: String = data.files[f]
			if str(f) == "settings.cfg":  # (this browser keeps its own save code: two devices never back up over one another)
				var cfg := ConfigFile.new()
				if cfg.parse(text) == OK:
					var values: Dictionary = cfg.get_value("settings", "values", {})
					values["cloud_code"] = mine
					cfg.set_value("settings", "values", values)
					text = cfg.encode_to_text()
			var fa := FileAccess.open("user://" + str(f), FileAccess.WRITE)
			if fa != null:
				fa.store_string(text)
				fa.close()
	status = "Loaded: restarting..."
	# (a moment for the browser to store the files, then a fresh start reads them)
	await get_tree().create_timer(1.5).timeout
	JavaScriptBridge.eval("location.reload()", true)
