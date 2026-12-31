extends Node

## The islands' arrivals, frame by frame, for a phone's films of them (ArrivalMovie; tools/record_arrivals.py runs this
## in a hidden browser). Not one of run_tests' suites. `?map=world_1`: that island, each frame sent to the page's server.

const FPS := 30
const SECONDS := 5.2   # (the camera has settled by then: _update_camera's glide)


func _ready() -> void:
	if name != "ArrivalRecord":
		var r := Node.new()
		r.set_script(get_script())
		r.name = "ArrivalRecord"
		get_tree().root.add_child.call_deferred(r)
		return
	get_viewport().transparent_bg = false
	get_window().transparent = false
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	var id := str(JavaScriptBridge.eval("(new URLSearchParams(location.search)).get('map')", true))
	Session.roster.assign([{slot = 0, device = -1, color = 0}])
	Session.map_path = "res://maps/%s.json" % id
	Session.map_return = {}
	Session.map_arrive = "#cine"
	Session.map_unlock_all = true
	var w: Node = load("res://scenes/map.tscn").instantiate()
	get_tree().root.add_child(w)
	await get_tree().process_frame
	w.set_physics_process(false)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.is_ancestor_of(w) or (w.is_ancestor_of(c) and not (c as CanvasLayer).layer < 0) or c is TouchPad:
			(c as CanvasLayer).visible = _keeps(c)
	w.followers.visible = false
	var n := roundi(SECONDS * FPS)
	print("REC start ", id)
	for i in range(0, n, 3):  # (once through first: every shader built, every sprite and model as it'll be)
		_pose(w, i)
		await get_tree().process_frame
		print("REC warm %d at %d s" % [i, Time.get_ticks_msec() / 1000])
	_pose(w, 0)
	for i in 45:
		await get_tree().process_frame
	for i in n:
		_pose(w, i)
		await RenderingServer.frame_post_draw
		if i % 30 == 0:
			print("REC frame %d at %d s" % [i, Time.get_ticks_msec() / 1000])
		var img := get_viewport().get_texture().get_image()
		JavaScriptBridge.eval("fetch('/frame?map=%s&n=%d',{method:'POST',body:Uint8Array.from(atob('%s'),function(c){return c.charCodeAt(0);})});" % [
			id, i, Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.96))])
	print("REC sent %d s" % (Time.get_ticks_msec() / 1000))
	JavaScriptBridge.eval("setTimeout(function(){fetch('/frame?map=%s&done=%d',{method:'POST'});},3000)" % [id, n])
	print("REC done ", id)


## The picture's own layers stay (the vignette, the colours); the HUD, hints, minimap, and so on go.
func _keeps(c: Node) -> bool:
	return c.get_script() != null and str((c.get_script() as Script).resource_path).get_file() in ["color_grade.gd"] or str(c.name).contains("Vignette")


func _pose(w: Node, i: int) -> void:
	w._opening_t = maxf(w.OPENING_TIME - float(i) / FPS, 0.01)
	w._arrival = true
	w._update_camera(0.0, true)
	for p in w.players:
		p.cam_hide = true  # (nobody on the platform: the film's anyone's)
