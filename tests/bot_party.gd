extends Node

## Bots playing the 3D party games by themselves (a bench, not one of run_tests' suites; run it on its own):
##   godot --headless --fixed-fps 60 --path . res://tests/bot_party.tscn -- --games=battle_meadow,paint --skills=2,3,5,7,8,9
## Each game once per --seed (they take turns at the seats), and for every bot how it did: its score and place, how
## often it fell off or got hit, and who by. --person: a stand-in for a person has the first seat (it runs about, hops now
## and then, hits nobody), to see whether they all pick on it.

const LEVELS := ["battle_meadow", "battle_castle", "battle_zorb", "coin_rush", "king_of_the_hill",
	"paint", "paint_blocks", "paint_bounce", "paint_walls", "crumble", "potato", "lava", "survival", "dodgeball",
	"rugby", "waves", "laser_tag", "race"]
var games: Array = LEVELS
var skills: Array = [2, 3, 4, 5, 6, 7, 8, 9]
var seeds: Array = [1]
var person := false
var trace := -1
var secs := 150.0


func _ready() -> void:
	if name != "PartyRunner":
		var runner := Node.new()
		runner.set_script(get_script())
		runner.name = "PartyRunner"
		get_tree().root.add_child.call_deferred(runner)
		return
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--games="):
			games = Array(v.split(","))
		elif a.begins_with("--skills="):
			skills = Array(v.split(",")).map(func(s: String) -> int: return int(s))
		elif a.begins_with("--seed="):
			seeds = Array(v.split(",")).map(func(s: String) -> int: return int(s))
		elif a == "--person":
			person = true
		elif a.begins_with("--trace="):
			trace = int(v)
		elif a.begins_with("--secs="):
			secs = float(v)
	Session.persist = false
	Session.skip_intros = true
	Session.settings = Session.DEFAULT_SETTINGS.duplicate()
	for g: String in games:
		for s: int in seeds:
			await _play(g, s)
	get_tree().quit()


func _play(lv: String, sd: int) -> void:
	Session.roster.clear()
	Session.map_powers.clear()
	var n := skills.size()
	for i in n:
		var k := (i + sd) % n
		if person and i == 0:
			Session.roster.append({slot = 0, device = 100, color = 0})
			continue
		Session.roster.append({slot = i, device = BotBrain.DEVICE + i, color = i, bot_skill = int(skills[k]), bot_traits = BotBrain.DEFAULT_TRAITS})
	Session.play_path = "res://levels/minigames/%s_3d.json" % lv
	var world: World = load("res://scenes/world.tscn").instantiate()
	get_tree().root.add_child(world)
	for i in 10:
		await get_tree().physics_frame
	var sec: Node = world.section
	var g: MapGame = sec.get("game") if sec != null else null
	if g == null:
		print("PARTY %s: didn't start" % lv)
		world.queue_free()
		await get_tree().process_frame
		return
	var mg := world.minigame
	if person:
		sec.input_provider = func(slot: int, t: int) -> Vector3: return _person(sec, g, slot, t)
	var low := INF
	for s in g.spawns:
		low = minf(low, s.y)
	var falls := {}
	var hits := {}        # who -> how many they landed
	var taken := {}
	var by_who := {}      # slot -> {who: n}
	var hit_at := {}
	var hearts := {}
	var pos := {}
	var out_at := {}
	var idle := {}
	var kinds := {}       # what they spend their time at
	var state := {}       # what each was at a tick ago
	var t := 0
	var had := -2
	while not g.over and t < secs * 60.0:
		if g.mode == "rugby" and not g.balls.is_empty() and OS.get_cmdline_user_args().has("--ball") and int(g.balls[0].holder) != had:
			had = int(g.balls[0].holder)
			print("BALL %5.1f %s at %s  tries %s" % [t / 60.0, "-" if had < 0 else "b%d" % had, str((g.balls[0].at as Vector3).snappedf(0.1)), str(mg.team_score)])
		await get_tree().physics_frame
		t += 1
		for p: MapPlayer in sec.players:
			var was_at: Vector3 = pos.get(p.slot, p.global_position)
			if was_at.y < low - 2.2 and (was_at.distance_to(p.global_position) > 3.0 or (p.out and not out_at.has(p.slot))):
				falls[p.slot] = int(falls.get(p.slot, 0)) + 1
			pos[p.slot] = p.global_position
			if p.out and not out_at.has(p.slot):
				out_at[p.slot] = t / 60.0
			if not p.out and p.bot_mind != null:
				var key := [p.bot_skill, (p.bot_mind as BotMind).doing]
				kinds[key] = int(kinds.get(key, 0)) + 1
				if Vector2(p.velocity.x, p.velocity.z).length() < 0.6 and p.grounded():
					idle[p.slot] = int(idle.get(p.slot, 0)) + 1
			var h: Array = g._last_hit.get(p.slot, [-1, INF])
			if float(h[1]) < float(hit_at.get(p.slot, INF)) and int(h[0]) >= 0:
				hits[int(h[0])] = int(hits.get(int(h[0]), 0)) + 1
				taken[p.slot] = int(taken.get(p.slot, 0)) + 1
				if OS.get_cmdline_user_args().has("--hits"):
					var a: MapPlayer = null
					for q: MapPlayer in sec.players:
						if q.slot == int(h[0]):
							a = q
					if a != null:
						var dd := a.global_position - p.global_position
						var fl := Vector2(dd.x, dd.z).length()
						var by := "pound" if a.pound_impact_t > 0.0 and fl < 2.3 else "spin" if a.spin_t > 0.0 and fl < 1.5 and absf(dd.y) < 1.1 else "stomp" if fl < 0.9 and dd.y > 0.4 else "shot" if fl > 1.2 else "other"
						var am: BotMind = a.bot_mind
						var vm: BotMind = p.bot_mind
						var was_v: Array = state.get(p.slot, ["", false])
						print("HIT %s %d>%d by %s, victim %s %s%s" % [lv, a.slot, p.slot, by, str(was_v[0]), "ground" if was_v[1] else "air", " spinning" if p.spin_t > 0.0 else ""])
				var w: Dictionary = by_who.get_or_add(p.slot, {})
				w[int(h[0])] = int(w.get(int(h[0]), 0)) + 1
			hit_at[p.slot] = float(h[1])
			state[p.slot] = [(p.bot_mind as BotMind).doing if p.bot_mind != null else "", p.grounded()]
			if trace == p.slot and t % 6 == 0 and not p.out:
				var m: BotMind = p.bot_mind
				var pl: Variant = m.party if m != null else null
				if trace >= 0 and OS.get_cmdline_user_args().has("--foes"):
					for q: MapPlayer in sec.players:
						if q != p and not q.out:
							print("   F%d at %5.1f %5.1f %5.1f v %4.1f %4.1f %4.1f g%d spin %.2f pound %d inv %.1f %s h%d" % [q.slot, q.global_position.x, q.global_position.y - MapPlayer.FEET, q.global_position.z, q.velocity.x, q.velocity.y, q.velocity.z,
								int(q.grounded()), q.spin_t, q.pound, q.invuln, str(q.powers), int(mg.hearts.get(q.slot, 0))])
				print("T %5.1f at %5.1f %5.1f %5.1f v %4.1f %4.1f %4.1f g%d %-11s in %5.2f %5.2f %-4d inv %.1f to %s leap %s foe %s how %s %s h%d" % [t / 60.0, p.global_position.x, p.global_position.y - MapPlayer.FEET, p.global_position.z,
					p.velocity.x, p.velocity.y, p.velocity.z, int(p.grounded()), m.doing if m != null else "", p.input.move_x, p.input.move_y, p.input.held, p.invuln,
					str((pl.to as Vector3).snappedf(0.1)) if pl != null and pl.to is Vector3 else "-", str((pl.leap as Vector3).snappedf(0.1)) if pl != null and pl.leap is Vector3 else "-",
					str(pl.foe.slot) if pl != null and pl.foe != null and is_instance_valid(pl.foe) else "-", pl.how if pl != null else "", str(p.powers), int(mg.hearts.get(p.slot, 0))])
	var order := mg.ranking()
	var line := ""
	for s in order:
		var r: Dictionary = Session.roster[s]
		line += "  %s%d:%.0f" % ["P" if person and s == 0 else "b", int(r.get("bot_skill", 0)), float(mg.scores.get(s, 0.0))]
	print("PARTY %-17s seed %d  %5.1fs%s   %s" % [lv, sd, t / 60.0, "" if g.over else " (cut)", line])
	for s in order:
		var r: Dictionary = Session.roster[s]
		var better := 0.0   # (the share of the others it beat; a draw counts half)
		for o in order:
			if o != s:
				var d := mg._rank_value(s) - mg._rank_value(o)
				if mg.mode != "lava" and mg.mode != "battle" and absf(d) < 0.0001 and out_at.has(s) and out_at.has(o):
					d = float(out_at[s]) - float(out_at[o])
				better += 1.0 if d > 0.0001 else 0.5 if d > -0.0001 else 0.0
		print("ROW %s %d %d %d %s %.2f %.3f %d %d %d %.1f %.3f %s" % [lv, sd, s, int(r.get("bot_skill", 0)), "person" if person and s == 0 else "bot",
			float(mg.scores.get(s, 0.0)), better / maxi(order.size() - 1, 1), int(falls.get(s, 0)), int(hits.get(s, 0)), int(taken.get(s, 0)),
			float(out_at.get(s, t / 60.0)), float(idle.get(s, 0)) / maxf(float(out_at.get(s, t / 60.0)) * 60.0, 1.0), str(by_who.get(s, {})).replace(" ", "")])
	if OS.get_cmdline_user_args().has("--kinds"):
		var ks := kinds.keys()
		ks.sort()
		for k: Array in ks:
			print("KIND %s skill %d %-12s %5.1f s" % [lv, k[0], k[1], kinds[k] / 60.0])
	Session.play_path = ""
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


## The stand-in: off to one place after another at a run, with a hop now and then.
func _person(sec: Node, g: MapGame, slot: int, t: int) -> Vector3:
	var p: MapPlayer = sec.players[slot]
	if p.out or p.bubble or g.spawns.is_empty():
		return Vector3.ZERO
	var to: Vector3 = g.spawns[(t / 150 * 3 + 1) % g.spawns.size()].lerp(g._middle(), 0.35)
	var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
	if d.length() < 0.8:
		return Vector3.ZERO
	return Vector3(d.normalized().x, d.normalized().y, InputFrame.RUN | (InputFrame.JUMP if t % 97 < 14 else 0))
