extends Node

## Pets at every stage of growing up, to look at (in a browser: tools/web_bench.py --scene=res://tests/pets_look.tscn). The
## page picks what's shown with window.__phase: 0 an island, 1 its Pets tab, 2 a level, 3 its Pets tab.

var shown := -1
var at: Node
var view: InventoryView
var menu: MapMenus.Inventory


func _ready() -> void:
	if name != "PetsLook":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "PetsLook"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.roster.assign([{slot = 0, device = -1, color = 0}])
	for i in 3:  # (beside them, the outfits growing pets up gives)
		Session.roster.append({slot = i + 1, device = 20 + i, color = i + 3})
		Session.owned[i + 1] = {"hats": [], "trails": [], "trail": "", "pets": [], "pets_on": [], "costumes": [], "costume": ["keeper", "goldheart", "rainbowpal"][i]}
	var line: Array = [22, 24, 27, 30, 36, 20]
	var xp := {}
	for i in 5:
		xp[line[i]] = PetGrowth._table()[PetGrowth.STAGE_FROM[4 - i] - 1] + (90 if i > 0 else 0)
	Session.owned[0] = {"hats": [], "trails": [], "trail": "", "pets": line.duplicate(), "pets_on": line.duplicate(), "pet_xp": xp, "treats": 4}
	Session.parade[0] = line.duplicate()


func _process(_delta: float) -> void:
	if name != "PetsLook":
		return
	var want := 0
	if OS.has_feature("web"):
		want = int(JavaScriptBridge.eval("window.__phase || 0", true))
	if want / 2 != shown / 2 or shown < 0:
		if at != null:
			at.queue_free()
		if want < 2:
			Session.play_path = ""
			Session.map_path = "res://maps/world_1.json"
			Session.seen_maps = {"opening": true, "res://maps/world_1.json": true}
			at = load("res://scenes/map.tscn").instantiate()
		else:
			Session.play_path = "res://levels/w1_1.json"
			Session.from_map = false
			at = load("res://scenes/world.tscn").instantiate()
		get_tree().root.add_child(at)
	if want != shown:
		if view != null:
			view.queue_free()
			view = null
		if want % 2 == 1:
			menu = MapMenus.Inventory.new(at, 0)
			menu.tab = MapMenus.Inventory.Tab.PETS
			menu.sel = 24
			view = InventoryView.new(menu)
			at.get("hud").add_child(view)
		shown = want
	if view != null:
		if OS.has_feature("web"):
			menu.sel = int(JavaScriptBridge.eval("window.__sel || 24", true))
		view.refresh()
