extends Node

## Goes to every island and level once, so tools/record_shaders.js can write down every shader the browser build uses
## (the page then builds them ahead of time, in the background). Not one of run_tests' suites.
##   python tools/web_bench.py --scene=res://tests/shader_tour.tscn   (`?set=0` to `?set=3`: a quarter each)

const SETS := 4


func _ready() -> void:
	if name != "Tour":
		if get_tree().root.has_node(^"Tour"):
			return
		var r := Node.new()
		r.set_script(get_script())
		r.name = "Tour"
		get_tree().root.add_child.call_deferred(r)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	if Session.phone_web():  # (record_shaders.js --phone)
		Session.settings.merge(Session.PHONE_DEFAULTS, true)
	var which := int(str(JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('set') || '0'", true)))
	var stops: Array[String] = []
	for m in ["world_1", "world_2", "world_3", "dragon_roost", "wild_west", "pirate_cove", "sunscorch_desert", "planet_zorb", "pet_sanctuary"]:
		stops.append("res://maps/%s.json" % m)
	for dir in ["res://levels", "res://levels/minigames"]:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".json") and f != "dev_level.json":
				stops.append(dir + "/" + f)
	for early in ["title", "lobby"]:  # (what's built before the game starts: every run's first, see record_shaders.js)
		Session.roster = [{slot = 0, device = -1, color = 0, hat = 0}]
		Loading.go("res://scenes/%s.tscn" % early)
		for f in 400:
			await get_tree().process_frame
	JavaScriptBridge.eval("window.__early = window.__rec ? window.__rec.length : 0", true)
	for i in stops.size():
		if i % SETS == which:
			await _stop(stops[i], i)
	print("TOUR done")
	JavaScriptBridge.eval("window.__tour = 'done'", true)


func _stop(path: String, i: int) -> void:
	JavaScriptBridge.eval("window.__stop = '%s'" % path.get_file().get_basename(), true)
	Session.roster.clear()
	for k in 2 if i % 8 < 4 and not path.contains("/maps/") else 1:  # (half of them in splitscreen: its windows are drawn a little differently)
		Session.roster.append({slot = k, device = 100 + k, color = k * 2, hat = k + 1})
	# (a pet in each of the coats along: PetGrowth.coat, PetAura)
	Session.owned[0] = {"hats": [], "trails": [], "trail": "", "pets": [22, 24, 25, 26, 27], "pets_on": [22, 24, 25, 26, 27],
		"pet_xp": {22: 999999, 24: PetGrowth._table()[34], 25: PetGrowth._table()[49], 26: PetGrowth._table()[64], 27: PetGrowth._table()[79]}}
	Session.parade[0] = [22, 24, 25, 26, 27]
	var map := path.contains("/maps/")
	Session.play_path = "" if map else path
	if map:
		Session.map_path = path
		Session.seen_maps = {"opening": true, path: true}
	Loading.go("res://scenes/map.tscn" if map else "res://scenes/world.tscn")
	for f in 1200:
		await get_tree().process_frame
		if f > 5 and not Loading.busy():
			break
	for f in 10:
		await get_tree().process_frame
	JavaScriptBridge.eval("window.__stop += '+'", true)  # (from here on: not what its loading screen waits for)
	for f in 40:
		await get_tree().process_frame
	if map:  # (an island: one player, then two)
		get_tree().current_scene.call(&"drop_in", 101)
		for f in 40:
			await get_tree().process_frame
	print("TOUR %s" % path.get_file())
