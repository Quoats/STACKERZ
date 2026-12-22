extends Node

## The PC download keeps itself up to date. At startup it reads the site's version.json (the one
## the browser build checks, tools/export_beta.py publishes it); when a newer version is out it
## downloads the release zip (GitHub's "latest" link) in the background while you play, unpacks it
## into _update/ beside the exe and checks it (update.json in the zip names its build and files).
## When the game closes it swaps the files: Windows won't overwrite a running exe but lets it be
## renamed, so each old file becomes <name>.old and the new one takes its place. The next start
## deletes the .old files, the zip and the folder, so only the current version stays on disk.
## Saves live in user:// (AppData), never touched. Anything that fails leaves the game as it is,
## and it tries again later. The swap never happens while the game runs: the game reads its data
## out of its own exe by path, so a new exe under that path would break the running one.
##
## Only the exported Windows game updates (not the editor, the browser, headless runs or the test
## builds), and only to a higher version number. Settings: "auto_update" (on by default).
## STACKERZ_UPDATE_URL (an environment variable) points it at another folder with version.json and
## STACKERZ-windows.zip in it, for testing.

signal changed

enum State {OFF, IDLE, CHECKING, DOWNLOADING, UNPACKING, READY}

const SITE := "https://quoats.github.io/STACKERZ/"
const ZIP_URL := "https://github.com/Quoats/STACKERZ/releases/latest/download/STACKERZ-windows.zip"
const STAGE := "_update"            # the unpacked new version, beside the exe
const ZIP := "_update.zip"          # the download
const CLEANUP := "_update_old.txt"  # the .old files the last swap left, for the next start to delete
const MANIFEST := "update.json"     # in the zip: {"version", "build", "files"}
const RETRY_S := 15.0 * 60.0        # a failed check / download tries again after this

var state := State.OFF
var new_version := ""   # "v46"
var progress := 0.0     # the download, 0..1
var _dir := ""
var _req: HTTPRequest
var _new_build := ""
var _new_sha := ""      # the release zip's checksum, from the site: a download that isn't it is thrown away
var _task := -1
var _unpack_error := ""
var _shown_pct := -1


func _ready() -> void:
	HitchLog.mark("updater starts")
	if not _wanted() or Session.relaunching:  # (that process quits at once: the relaunched one updates)
		return
	_dir = OS.get_executable_path().get_base_dir()
	_clean_up()
	if not _writable():
		print("updater: the game's folder can't be written to, no auto-update")
		return
	state = State.IDLE
	if bool(Session.settings.get("auto_update", true)):
		check.call_deferred()


static func _wanted() -> bool:
	return OS.has_feature("windows") and OS.has_feature("template") and not OS.has_feature("web") \
		and BuildInfo.ID != "dev" and DisplayServer.get_name() != "headless" \
		and not DirAccess.dir_exists_absolute("res://tests") and not OS.get_cmdline_user_args().has("--no-update")


static func _base() -> String:
	var b := OS.get_environment("STACKERZ_UPDATE_URL")
	return b if b == "" or b.ends_with("/") else b + "/"


## The number in "v46" (or "beta 24 players v12"), or -1.
static func version_number(v: String) -> int:
	var re := RegEx.create_from_string("v(\\d+)")
	var m := re.search(v)
	return int(m.get_string(1)) if m != null else -1


## Ask the site which version is out.
func check() -> void:
	if state != State.IDLE or not bool(Session.settings.get("auto_update", true)):
		return
	state = State.CHECKING
	_request((_base() if _base() != "" else SITE) + "version.json?t=%d" % Time.get_unix_time_from_system(), "", _on_version)


func _on_version(ok: bool, body: PackedByteArray) -> void:
	var v = JSON.parse_string(body.get_string_from_utf8()) if ok else null
	if not v is Dictionary or str(v.get("build", "")) == "":
		_fail("couldn't read version.json")
		return
	var theirs := version_number(str(v.get("version", "")))
	var mine := version_number(BuildInfo.VERSION)
	var newer := theirs > mine if mine >= 0 and theirs >= 0 else not BuildInfo.ID.begins_with(str(v.build))
	if not newer:
		state = State.IDLE
		print("updater: up to date (%s)" % BuildInfo.VERSION)
		return
	new_version = str(v.get("version", "?"))
	_new_build = str(v.build)
	_new_sha = str(v.get("sha256", "")).to_lower()
	if _new_sha.length() != 64:
		_fail("the site gives no checksum for %s" % str(v.get("version", "?")))
		return
	if _staged_build() == _new_build:  # (unpacked last time, but the swap at close didn't happen)
		_ready_now()
		return
	_remove_stage()
	state = State.DOWNLOADING
	progress = 0.0
	print("updater: downloading %s" % new_version)
	_request(_base() + "STACKERZ-windows.zip" if _base() != "" else ZIP_URL, _dir.path_join(ZIP), _on_zip)
	_note()


func _on_zip(ok: bool, _body: PackedByteArray) -> void:
	if not ok:
		_fail("the download didn't finish")
		return
	state = State.UNPACKING
	_note()
	_unpack_error = ""
	_task = WorkerThreadPool.add_task(_unpack)


## (A worker thread: the exe is ~180 MB, unpacking it on the main thread would freeze the game.)
func _unpack() -> void:
	if FileAccess.get_sha256(_dir.path_join(ZIP)).to_lower() != _new_sha:
		_unpack_error = "the download isn't the release the site names"  # (cut short, tampered with, or not up yet)
		return
	var zip := ZIPReader.new()
	if zip.open(_dir.path_join(ZIP)) != OK:
		_unpack_error = "the download isn't a zip"
		return
	var m = JSON.parse_string(zip.read_file("STACKERZ/" + MANIFEST).get_string_from_utf8()) if zip.file_exists("STACKERZ/" + MANIFEST) else null
	if not m is Dictionary or str(m.get("build", "")) != _new_build or not (m.get("files", []) as Array).has("STACKERZ.exe"):
		zip.close()
		_unpack_error = "the release isn't %s yet" % new_version  # (the site goes up a little before the release)
		return
	var stage := _dir.path_join(STAGE)
	DirAccess.make_dir_recursive_absolute(stage)
	for name: String in m.files:
		if name.contains("/") or name.contains("\\") or name.contains(":") or name.begins_with(".") or not zip.file_exists("STACKERZ/" + name):
			_unpack_error = "the zip is missing %s" % name
			break
		var data := zip.read_file("STACKERZ/" + name)
		var f := FileAccess.open(stage.path_join(name), FileAccess.WRITE)
		if f == null or data.is_empty():
			_unpack_error = "couldn't write %s" % name
			break
		f.store_buffer(data)
		f.close()
	zip.close()
	if _unpack_error == "":
		var f := FileAccess.open(stage.path_join(MANIFEST), FileAccess.WRITE)  # last: it marks the stage complete
		if f == null:
			_unpack_error = "couldn't write the manifest"
		else:
			f.store_string(JSON.stringify(m))
			f.close()


func _process(_delta: float) -> void:
	if state == State.DOWNLOADING and _req != null:
		var total := _req.get_body_size()
		if total > 0:
			progress = clampf(float(_req.get_downloaded_bytes()) / float(total), 0.0, 1.0)
			var pct := int(progress * 100.0)
			if pct != _shown_pct:
				_shown_pct = pct
				_note()
	elif state == State.UNPACKING and _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		DirAccess.remove_absolute(_dir.path_join(ZIP))
		if _unpack_error != "":
			_remove_stage()
			_fail(_unpack_error)
		else:
			_ready_now()


func _ready_now() -> void:
	state = State.READY
	print("updater: %s is ready, it installs when the game closes" % new_version)
	_note()


func _fail(why: String) -> void:
	print("updater: %s, trying again later" % why)
	state = State.IDLE
	new_version = ""
	_note()
	get_tree().create_timer(RETRY_S).timeout.connect(check)


## A line for the title screen and the lobby ("" when there's nothing to say).
func note() -> String:
	match state:
		State.DOWNLOADING:
			return "Downloading the new version (%s): %d%%" % [new_version, int(progress * 100.0)]
		State.UNPACKING:
			return "Getting the new version (%s) ready..." % new_version
		State.READY:
			return "New version (%s) ready: it installs when you close the game" % new_version
	return ""


func _note() -> void:
	if not OS.has_feature("web"):
		Net.update_note = note()
		Net.changed.emit()
	changed.emit()


# --- The swap: when the game closes ---

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if state == State.READY and bool(Session.settings.get("auto_update", true)):
			state = State.OFF  # (once: both notifications come on a normal close)
			print("updater: installing %s: %s" % [new_version, "done" if install() else "failed, keeping this version"])


## Swap the staged files in (the old ones become .old), and list the files the new version no longer
## has as .old too. False (and everything put back) if anything couldn't be moved.
func install() -> bool:
	var stage := _dir.path_join(STAGE)
	var m = JSON.parse_string(FileAccess.get_file_as_string(stage.path_join(MANIFEST)))
	if not m is Dictionary:
		return false
	var new_files: Array = m.get("files", [])
	var old_files: Array = []
	var mine = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join(MANIFEST)))
	if mine is Dictionary:
		for n: String in mine.get("files", []):
			if not new_files.has(n) and not n.contains("/") and not n.contains("\\"):
				old_files.append(n)  # a file this version had and the new one doesn't: goes too
	var moved: Array[String] = []   # files renamed to .old
	var placed: Array[String] = []  # new files moved in
	var ok := true
	for n: String in new_files + [MANIFEST] + old_files:
		var dest := _dir.path_join(n)
		if FileAccess.file_exists(dest):
			DirAccess.remove_absolute(dest + ".old")
			if DirAccess.rename_absolute(dest, dest + ".old") != OK:
				ok = false
				break
			moved.append(n)
		if not old_files.has(n):
			if DirAccess.rename_absolute(stage.path_join(n), dest) != OK:
				ok = false
				break
			placed.append(n)
	if not ok:
		for n in placed:
			DirAccess.rename_absolute(_dir.path_join(n), stage.path_join(n))
		for n in moved:
			DirAccess.rename_absolute(_dir.path_join(n) + ".old", _dir.path_join(n))
		return false
	var f := FileAccess.open(_dir.path_join(CLEANUP), FileAccess.WRITE)
	if f != null:
		for n in moved:
			f.store_line(n + ".old")
		f.close()
	_remove_stage()
	return true


# --- Housekeeping ---

## What the last swap left behind (the old files), and any half-done download.
func _clean_up() -> void:
	var list := _dir.path_join(CLEANUP)
	if FileAccess.file_exists(list):
		for line in FileAccess.get_file_as_string(list).split("\n", false):
			var n := line.strip_edges()
			if n.ends_with(".old") and not n.contains("/") and not n.contains("\\"):
				DirAccess.remove_absolute(_dir.path_join(n))
		DirAccess.remove_absolute(list)
		print("updater: cleaned up the old version's files")
	DirAccess.remove_absolute(_dir.path_join(ZIP))


## The build the _update folder holds (complete: its manifest is written last), or "".
func _staged_build() -> String:
	var m = JSON.parse_string(FileAccess.get_file_as_string(_dir.path_join(STAGE).path_join(MANIFEST)))
	return str(m.get("build", "")) if m is Dictionary else ""


func _remove_stage() -> void:
	var stage := _dir.path_join(STAGE)
	if not DirAccess.dir_exists_absolute(stage):
		return
	for n in DirAccess.get_files_at(stage):
		DirAccess.remove_absolute(stage.path_join(n))
	DirAccess.remove_absolute(stage)


func _writable() -> bool:
	var probe := _dir.path_join("_update_probe.tmp")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(probe)
	return true


func _request(url: String, to_file: String, done: Callable) -> void:
	if _req != null:
		_req.queue_free()
	_req = HTTPRequest.new()
	_req.download_file = to_file
	_req.max_redirects = 10
	_req.timeout = 0.0 if to_file != "" else 20.0
	add_child(_req)
	var req := _req
	req.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		req.queue_free()
		if _req == req:
			_req = null
		done.call(result == HTTPRequest.RESULT_SUCCESS and code == 200, body))
	if req.request(url) != OK:
		req.queue_free()
		_req = null
		done.call(false, PackedByteArray())
