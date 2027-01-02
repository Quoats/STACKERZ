extends Node

## What bots get up to for the fun of it (BotPal; not one of run_tests' suites: run it on its own, headless):
##   godot --headless --fixed-fps 60 --path . res://tests/bot_fun.tscn -- --levels=w1_1,world_1 --skill=5
## A stand-in person stands about, dances, hops, spins, ducks, tears to and fro and runs off; one line a second says what
## each bot's at: d dance, h hop, s spin, b bow, c cheer, w show, t tag, r round, f find, z sit, . nothing much, and a
## capital where a bubble came up. At the end: how much of the standing about was spent doing something.

const MARK := {"dance": "d", "hop": "h", "spin": "s", "bow": "b", "cheer": "c", "show": "w", "tag": "t", "round": "r", "find": "f", "sit": "z", "": "."}
const BOTS := 5

var skill := 5
var traits := BotBrain.DEFAULT_TRAITS
var mixed := false
var what := Vector3.ZERO
var long := 1


func _ready() -> void:
	if name != "FunRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "FunRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	process_physics_priority = -50
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	Session.settings["lives"] = false
	var levels: Array = ["w1_1", "world_1"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			levels = Array(a.get_slice("=", 1).split(","))
		elif a.begins_with("--skill="):
			skill = int(a.get_slice("=", 1))
		elif a.begins_with("--traits="):
			traits = int(a.get_slice("=", 1))
		elif a == "--mixed":
			mixed = true
		elif a == "--nofun":
			BotPal.on = false
		elif a.begins_with("--long="):
			long = int(a.get_slice("=", 1))
	for lv: String in levels:
		await _one(lv)
	get_tree().quit()


## The person's turn: [what it's called, for how many ticks, what they press at tick t of it].
func _acts() -> Array:
	var dance := func(k: int) -> Callable:
		return func(t: int) -> Vector3: return Vector3(0, 0, (WheelInput.DANCE_BASE + k) << InputFrame.SWAP_SHIFT) if t % 350 == 0 else Vector3.ZERO
	var still := func(_t: int) -> Vector3: return Vector3.ZERO
	return [
		["stand", 1500 * long, still],
		["dance disco", 700, dance.call(1)],
		["stand", 240, still],
		["hop", 420, func(t: int) -> Vector3: return Vector3(0, 0, InputFrame.JUMP if t % 44 < 8 else 0)],
		["stand", 240, still],
		["spin", 360, func(t: int) -> Vector3: return Vector3(0, 0, InputFrame.SPIN if t % 60 < 3 else 0)],
		["stand", 240, still],
		["bow", 360, func(t: int) -> Vector3: return Vector3(0, 0, InputFrame.DOWN if t % 40 < 12 else 0)],
		["stand", 240, still],
		["dash", 600, func(t: int) -> Vector3: return Vector3(1.0 if t % 80 < 40 else -1.0, 0, InputFrame.RUN)],
		["stand", 240, still],
		["run", 240, func(_t: int) -> Vector3: return Vector3(1.0, 0, InputFrame.RUN)],
		["stand", 600, still],
	]


func _one(lv: String) -> void:
	Session.roster.clear()
	Session.roster.append({slot = 0, device = 100, color = 0})
	for i in BOTS:
		var t := traits
		if mixed:
			t = [traits, BotBrain.HELPER | BotBrain.DANCER | BotBrain.WARPS, BotBrain.HELPER | BotBrain.CLOWN | BotBrain.WARPS, BotBrain.PROTECTOR | BotBrain.SERIOUS | BotBrain.WARPS,
				BotBrain.COLLECTOR | BotBrain.CAUTIOUS | BotBrain.WARPS][i]
		Session.roster.append({slot = i + 1, device = BotBrain.DEVICE + i, color = i + 2, bot_skill = skill, bot_traits = t, bot_warp = BotBrain.WARP_DEFAULT})
	what = Vector3.ZERO
	var flat := not FileAccess.file_exists("res://maps/%s.json" % lv)
	var place: Node
	if flat:
		Session.levels_override.assign(["res://tests/levels/%s.json" % lv if FileAccess.file_exists("res://tests/levels/%s.json" % lv) else "res://levels/%s.json" % lv])
		Session.level_index = 0
		place = load("res://scenes/world.tscn").instantiate()
		place.input_provider = func(_slot: int, _t: int) -> Vector3: return what
		get_tree().root.add_child(place)
	else:
		Session.map_path = "res://maps/%s.json" % lv
		Session.play_path = ""
		Session.map_return = {}
		place = load("res://scenes/map.tscn").instantiate()
		place.input_provider = func(_slot: int, _t: int) -> Vector3: return what
		get_tree().root.add_child(place)
		for i in 400:
			await get_tree().physics_frame
			if place.get("_opening_t") <= 0.0 and not place.get("_opening_wait") and i > 30:
				break
	for i in 90:
		await get_tree().physics_frame
	if flat and place.section != null:
		place = place.section
		place.input_provider = func(_slot: int, _t: int) -> Vector3: return what
		flat = false
	print("== %s" % lv)
	var n := {}
	var of := 0
	var said := 0
	var apart := 0.0
	for act: Array in _acts():
		var line := []
		var you := ""
		for i in BOTS:
			line.append("")
		for t in int(act[1]):
			what = (act[2] as Callable).call(t)
			await get_tree().physics_frame
			if OS.get_cmdline_user_args().has("--dbg") and (str(act[0]) in ["hop", "spin"] and t < 130 or str(act[0]) == "stand" and t % 50 == 0):
				var q: Node = place.players[0]
				var by := ""
				for k in BOTS:
					var b: Node = place.players[k + 1]
					var m: BotMind = b.bot_mind
					var d: Variant = b.position - q.position
					by += "  b%d %s %s held %d plan '%s' doing '%s' fun '%s'%s" % [k + 1, str(d) if flat else "%.1f,%.1f,%.1f" % [d.x, d.y, d.z], "g" if (b.grounded if flat else b.grounded()) else "a", b.input.held, b.bot_plan, m.doing if m else "", m.fun if m else "", " UP" if b.carrier != null else ""]
					by += " spot %s mv%s st%d" % [m.spot, int(m.moving), m.still] if m else ""
				print("DBG %s %d you %s%s" % [act[0], t, "UP" if q.carrier != null else "", by])
			if OS.get_cmdline_user_args().has("--dbg") and str(act[0]) == "dash" and t % 20 == 0:
				var a := BotPal.antics(0)
				var by := "DASH %d kind %s n %d since %d turns %d" % [t, a.kind, a.n, int(place.tick_count if flat else place.tick) - a.since, a._turns.size()]
				for k in BOTS:
					var m: BotMind = place.players[k + 1].bot_mind
					var d: Variant = place.players[k + 1].position - place.players[0].position
					by += "  b%d room %.1f safe%d firm%d seen %s fun '%s' far %.1f" % [k + 1, m.room, int(m.safe), int(m.firm), m.seen.get(0, 0), BotPal.playing(m, int(place.tick_count if flat else place.tick)), d.length() / (64.0 if flat else 0.8)]
				print(by)
			if t % 60 == 30:
				you += str(MARK.get(BotPal.antics(0).kind, BotPal.antics(0).kind.left(1).to_upper()))
			for i in BOTS:
				var p: Node = place.players[i + 1]
				var m: BotMind = p.bot_mind
				var at := BotPal.playing(m, int(place.tick_count if flat else place.tick)) if m != null else ""
				if str(act[0]) == "stand":
					of += 1
					n[at] = int(n.get(at, 0)) + 1
				if p.signal_t > BotPal.SAY_TIME - 0.02:
					said += 1
					line[i] += "(" + str(p.signal_kind) + ")"
				if t % 60 == 30:
					var c: String = MARK.get(at, "?")
					line[i] += c if p.dance == "" else c + p.dance.trim_prefix("dance_").left(2).to_upper()
		print("%-12s  you        %s" % [act[0], you])
		for i in BOTS:
			print("    bot %d %-10s %s" % [i + 1, Session.tag_of(i + 1), line[i]])
	var out := ""
	for k: String in n:
		out += "  %s %.0f%%" % [k if k != "" else "nothing", 100.0 * n[k] / maxf(of, 1.0)]
	print("FUN %s: standing about:%s;  %d bubbles" % [lv, out, said])
	if place.get_parent() != get_tree().root:  # (a level's 3D part: the level)
		place = place.get_parent()
	place.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
