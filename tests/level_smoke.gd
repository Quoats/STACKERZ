extends Node

## Loads every shipped level and lets 4 bots run right for a while.
## Catches script errors in entities and reports how far the bots got.
## Run: godot --headless --path . res://tests/level_smoke.tscn

var world: World


func _ready() -> void:
	Session.persist = false
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()  # (not whatever this machine's player last chose)
	Session.settings["lives"] = false  # bots die a lot: classic respawns, no retries
	await get_tree().process_frame
	var extra: Array[String] = [Session.SECRET_LEVEL, "res://levels/w1_5.json", "res://levels/w2_5.json", "res://levels/w5_5.json",
		"res://levels/w6_5.json", "res://levels/w7_5.json", "res://levels/w8_5.json"]  # (on an island, not in the campaign)
	for i in Session.LEVELS.size() + extra.size():
		Session.levels_override.clear()
		Session.level_index = i
		if i >= Session.LEVELS.size():
			Session.levels_override.assign([extra[i - Session.LEVELS.size()]])
			Session.level_index = 0
		Session.roster.clear()
		for s in 4:
			Session.roster.append({slot = s, device = 100 + s, color = s * 3})
		world = load("res://scenes/world.tscn").instantiate()
		world.input_provider = func(slot: int, t: int) -> Vector3:
			var b := InputFrame.RUN
			if (t / 18 + slot) % 3 == 0: b |= InputFrame.JUMP
			if t % 97 == slot: b |= InputFrame.SPIN
			return Vector3(1.0, 0, b)
		get_tree().root.add_child(world)
		var best := 0.0
		var deaths := 0
		for t in 1500:
			await get_tree().physics_frame
			for p in world.players:
				best = maxf(best, p.position.x)
				if p.dead and p.dead_t > Tuning.DEATH_TIME - 0.02:
					deaths += 1
		var kinds := {}
		for e in world.entities:
			kinds[e.type] = kinds.get(e.type, 0) + 1
		print("%s %-20s entities %3d  furthest x %5.0f / %5.0f  deaths %d  tick %.2f ms" % [
			Session.level_label(i), world.level.title, world.entities.size(), best, world.level.width * 64.0,
			deaths, world.tick_usec / 1000.0])
		world.queue_free()
		await get_tree().process_frame
	get_tree().quit()
