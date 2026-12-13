class_name EditorCheck

## Problems the level editor points out (the quick in-editor cousin of
## tools/check_levels.py, which also checks reachability). Each problem is
## {"text": String, "cell": Vector2i, "error": bool}: errors break the level,
## the rest are warnings. Clicking one in the editor jumps to its cell.

const SOURCES := ["plate", "lever", "helper", "arena", "pswitch", "target"]  # power a channel (a target: shot with the Bow)
const RECEIVERS := ["gate", "mover", "captive", "boss_blob", "boss_golem", "boss_phantom", "boss_dragon", "boss_skeleton", "boss_bull", "boss_captain", "boss_pharaoh", "boss_ufo", "fan", "saw"]


static func run(lvl: Level) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var defs: Array = lvl.entity_defs
	var minigame := not lvl.minigame.is_empty()

	# start
	var sc := lvl.spawn_cell
	if sc.x < 0 or sc.x >= lvl.width or sc.y < 0 or sc.y >= lvl.height:
		out.append(_p("The Start is outside the level", sc, true))
	elif Level.SOLID_CELL.contains(lvl.ch_str(sc.x, sc.y)):
		out.append(_p("The Start is inside a wall", sc, true))
	elif not _ground_below(lvl, sc):
		out.append(_p("Nothing under the Start: players fall straight out", sc, true))

	# goal and medals
	var goals := defs.filter(func(d: Dictionary) -> bool: return d.get("type") in ["goal", "goal_interact"])
	var section_goal := false  # (a goal flag in one of its 3D sections clears the level too)
	for sid: String in lvl.sections:
		var sec: Variant = lvl.sections[sid]
		if sec is Dictionary and ((sec as Dictionary).get("entities", []) as Array).any(func(e: Variant) -> bool:
				return e is Dictionary and str((e as Dictionary).get("type", "")) in ["goal", "goal_interact"]):
			section_goal = true
	if goals.is_empty() and not minigame and not section_goal:
		out.append(_p("No goal: the level can't be finished", sc, true))
	for d: Dictionary in defs:  # a 3D portal into a section that isn't there
		if d.get("type") == "portal3d":
			var to := str(d.get("section", ""))
			if to != "" and not lvl.sections.has(to):
				out.append(_p("This 3D portal leads to section \"%s\", which isn't there (pick one, or make it)" % to, _cell(d), false))
	for i in range(1, goals.size()):
		out.append(_p("More than one goal (only the first counts)", _cell(goals[i]), false))
	var medal_ns: Dictionary = {}
	for d: Dictionary in defs:
		if d.get("type") == "medal":
			var n := int(d.get("n", 1))
			if medal_ns.has(n):
				out.append(_p("Two crowns numbered %d" % n, _cell(d), true))
			medal_ns[n] = true
			if n < 1 or n > 3:
				out.append(_p("Crown numbers go 1, 2, 3 (this one is %d)" % n, _cell(d), true))
	if not minigame and not medal_ns.is_empty() and medal_ns.size() < 3:
		out.append(_p("Only %d of 3 crowns placed" % medal_ns.size(), sc, false))

	# things outside the grid
	for d: Dictionary in defs:
		var c := _cell(d)
		if c.x < 0 or c.x >= lvl.width or c.y < 0 or c.y >= lvl.height:
			out.append(_p("%s is outside the level" % d.get("type"), c, true))

	# channels: who powers what
	var powered: Dictionary = {}
	for d: Dictionary in defs:
		if d.get("type") in SOURCES:
			powered[int(d.get("channel", 1 if d.get("type") != "arena" else 9))] = true
	for d: Dictionary in defs:
		var t: String = d.get("type", "")
		var ch := int(d.get("channel", 0))
		if t == "gate" and ch <= 0 and not bool(d.get("invert", false)):
			out.append(_p("A gate on channel %d never opens (channels start at 1)" % ch, _cell(d), true))
			continue
		if t in RECEIVERS and ch > 0 and not powered.has(ch):
			if t.begins_with("boss_"):
				out.append(_p("%s waits for channel %d but there's no arena on it" % [t, ch], _cell(d), true))
			elif t == "gate" and bool(d.get("invert", false)):
				continue  # an inverted gate with nothing on its channel just stays open
			else:
				out.append(_p("%s on channel %d: nothing powers that channel" % [t, ch], _cell(d), t == "gate"))
	# a gate only a held-down plate opens: the last one through has nobody to hold it
	for d: Dictionary in defs:
		if d.get("type") != "gate" or bool(d.get("invert", false)):
			continue
		var ch := int(d.get("channel", 1))
		var feeds := defs.filter(func(s: Dictionary) -> bool: return s.get("type") in SOURCES and int(s.get("channel", 1)) == ch)
		var held := not feeds.is_empty() and feeds.all(func(s: Dictionary) -> bool: return s.get("type") == "plate" and not bool(s.get("latch", false)))
		var mount := defs.any(func(m: Dictionary) -> bool: return m.get("type") == "mount" and int(m.get("x", 0)) < int(d.get("x", 0)))
		if held and not mount:
			out.append(_p("This gate only opens while its plate is held: the last player gets shut out (turn on the plate's Latch, or put a mount before it)", _cell(d), false))

	# warps and bonus rooms
	var ids: Dictionary = {}
	for d: Dictionary in defs:
		if d.get("type") == "warp":
			var id := str(d.get("id", ""))
			if ids.has(id):
				out.append(_p("Two warps named \"%s\"" % id, _cell(d), true))
			ids[id] = true
			var c := _cell(d)
			if lvl.ch_str(c.x, c.y) != "p" or lvl.ch_str(c.x + 1, c.y) != "p":
				out.append(_p("Warp \"%s\" isn't on top of a pipe's left cell" % id, c, false))
	for d: Dictionary in defs:
		if d.get("type") == "warp":
			var to := str(d.get("to", ""))
			if to != "" and not ids.has(to):
				out.append(_p("Warp \"%s\" leads to \"%s\", which doesn't exist" % [str(d.get("id", "")), to], _cell(d), true))
	for d: Dictionary in defs:
		if d.get("type") == "room":
			var r := Level.room_rect(d)
			var goal_x := INF
			for g: Dictionary in goals:
				goal_x = minf(goal_x, Level.anchor(_cell(g)).x)
			if r.position.x < goal_x:
				out.append(_p("Bonus rooms belong past the goal, at the right end", _cell(d), false))
			if r.end.x > lvl.width * Level.TILE:
				out.append(_p("Bonus room sticks out of the level", _cell(d), true))
	if not lvl.rooms.is_empty() and defs.all(func(d: Dictionary) -> bool: return d.get("type") != "warp" or str(d.get("to", "")) == ""):
		out.append(_p("There's a bonus room but no warp pipe leads anywhere", sc, false))

	# minigames
	if minigame:
		var mode := str(lvl.minigame.get("mode", ""))
		if mode == "king" and not defs.any(func(d: Dictionary) -> bool: return d.get("type") == "hill"):
			out.append(_p("King of the Hill needs at least one hill", sc, true))
		if mode == "coin_rush" and lvl.cells_with("o").is_empty():
			out.append(_p("Coin Rush with no coins to grab", sc, false))
	return out


static func _p(text: String, cell: Vector2i, error: bool) -> Dictionary:
	return {"text": text, "cell": cell, "error": error}


static func _cell(d: Dictionary) -> Vector2i:
	return Vector2i(int(d.get("x", 0)), int(d.get("y", 0)))


static func _ground_below(lvl: Level, c: Vector2i) -> bool:
	for y in range(c.y + 1, lvl.height):
		if Level.STANDABLE.contains(lvl.ch_str(c.x, y)):
			return true
	return false
