extends Node

## Art styles are a resource pack: switch Quality (every part's style at once) and everything on screen must
## follow there and then. On the World 1 island and in World 1-1 (with power-ups, pets, a mount, chests): to Low
## (pixel) nothing ink may be left, back to Medium (ink) nothing pixel that has an ink twin. Headless (no 3D
## models there: the ink and pixel packs), run by tools/run_tests.py.

var failed := 0


func check(ok: bool, what: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + what)
	if not ok:
		failed += 1


func _ready() -> void:
	if name != "StyleSwitchRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "StyleSwitchRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["mini_pause"] = false
	Session.roster.clear()
	for i in 3:
		Session.roster.append({slot = i, device = 100 + i, color = i * 3})
	Session.parade = {0: [3, 12], 1: [87]}
	Session.map_powers = {0: ["jump", "hammer"], 1: ["wings", "bow"], 2: ["claws", "parrot"]}
	Session.map_path = "res://maps/world_1.json"
	var m: Node = load("res://scenes/map.tscn").instantiate()
	m.set("input_provider", func(_s: int, _t: int) -> Vector3: return Vector3.ZERO)
	get_tree().root.add_child(m)
	await _frames(40)
	await _switch(m, "island")
	m.queue_free()
	await _frames(5)
	Session.levels_override.assign(["res://levels/w1_1.json"])
	Session.level_index = 0
	var w: World = load("res://scenes/world.tscn").instantiate()
	w.input_provider = func(_s: int, _t: int) -> Vector3: return Vector3.ZERO
	get_tree().root.add_child(w)
	await _frames(40)
	w.spawn("chest", w.players[0].position + Vector2(120, Tuning.FEET_Y), {"tier": "gold"})
	w.spawn("mount", w.players[0].position + Vector2(220, Tuning.FEET_Y), {"kind": "horse"})
	await _frames(10)
	await _switch(w, "level")
	print("\n%d failed" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _switch(scene: Node, label: String) -> void:
	Session.set_setting("quality", "low")
	await _frames(6)
	var left := StyleAudit.stale(scene, false)
	check(left.is_empty(), "%s: to Low (pixel), nothing ink is left on screen%s" % [label, "" if left.is_empty() else ": " + StyleAudit.summary(left)])
	Session.set_setting("quality", "medium")
	await _frames(6)
	var back := StyleAudit.stale(scene, true)
	check(back.is_empty(), "%s: back to Medium (ink), nothing pixel is left that has an ink twin%s" % [label, "" if back.is_empty() else ": " + StyleAudit.summary(back)])
	Session.set_setting("pets_style", "pixel")  # a mix: pets and mounts in pixel, the rest ink
	Session.set_setting("enemies_style", "ink")
	await _frames(6)
	var mixed := StyleAudit.stale_mixed(scene)
	check(mixed.is_empty() and Session.settings.quality == "custom",
		"%s: a mix (pets and mounts pixel, the rest ink): each part in its own style%s" % [label, "" if mixed.is_empty() else ": " + StyleAudit.summary(mixed)])
	Session.set_setting("quality", "medium")
