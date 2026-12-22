extends Node

## A stack of four in sync, out of step, and sprinting off, in a level and on an island, and the Collectables tab:
## to look at. Not one of run_tests' suites: it needs drawing - run it in the browser build
## (`python tools/web_bench.py --scene=res://tests/stack_look.tscn`). Keys: 1 a level, 2 an island, 3 Collectables,
## 4 all in sync, 5 the riders leaning the other way, 6 everyone lets go.

var world
var mode := 4
var on_map := false
var t := 0
var view: Control


func _ready() -> void:
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.skip_intros = true
	Session.unlocked = 40
	for i in 4:
		Session.roster.append({slot = i, device = 100 + i, color = i})
	Session.faith["fruit"] = 5
	Session.faith["scrolls"] = {"res://maps/world_1.json": 3}
	await get_tree().process_frame
	get_parent().remove_child.call_deferred(self)
	get_tree().root.add_child.call_deferred(self)
	await get_tree().create_timer(0.5).timeout
	_go(OS.get_cmdline_user_args().has("--only=map"))


func _go(map: bool) -> void:
	on_map = map
	if is_instance_valid(world):
		world.queue_free()
		await get_tree().process_frame
	t = 0
	world = load("res://scenes/map.tscn" if map else "res://scenes/world.tscn").instantiate()
	world.input_provider = _input_for
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	await get_tree().create_timer(2.0).timeout
	if not map:
		for e in world.entities:  # (nothing to run into)
			if e.position.distance_to(world.players[0].position) < 4000.0:
				e.position.y -= 6000.0
	t = 0
	for i in range(1, 4):
		var base = world.players[i - 1]
		world.players[i].position = base.position + (Vector3(0, 1.2, 0) if map else Tuning.HEAD_OFFSET)
		if map:
			MapStacking.attach(world.players[i], base)
		else:
			Stacking.attach(world.players[i], base, 0.1)


func _input_for(slot: int, _t: int) -> Vector3:
	if slot == 0:
		t += 1
	if mode == 6:
		return Vector3.ZERO
	var x := 1.0 if (t / 50) % 2 == 0 else -1.0   # (back and forth, a jump now and then)
	var b := InputFrame.RUN | (InputFrame.JUMP if t % 100 > 60 and t % 100 < 78 else 0)
	if slot > 0 and mode == 5:
		return Vector3(-x, 0, 0)
	return Vector3(x, 0, b)


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed:
		return
	match (e as InputEventKey).keycode:
		KEY_1: _go(false)
		KEY_2: _go(true)
		KEY_3:
			if on_map:
				mode = 6
				var m := MapMenus.Inventory.new(world, 0)
				m.tab = MapMenus.Inventory.Tab.COLLECT
				m.sel = 35
				var l := CanvasLayer.new()
				l.layer = 50
				add_child(l)
				view = m.make_view()
				l.add_child(view)
		KEY_4: mode = 4
		KEY_5: mode = 5
		KEY_6: mode = 6
