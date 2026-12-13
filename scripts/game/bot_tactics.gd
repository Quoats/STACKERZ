class_name BotTactics

## The bots' fighting brain (BotBrain asks it): every boss's moves, a dodge planner, and a memory
## all the bots share.
##
##   Boss book (boss_plan) ... each boss, state by state: when it can be hurt and how (a stomp on
##                              its head, a pound from above, a pile of bones to pound, a dome to
##                              land on), and what's coming that has to be got out of the way of
##                              (a charge's lane, a tractor beam, a swoop, a landing spot).
##   Dodge planner (dodge) ... a bot plays its next fraction of a second out a few ways - stay,
##                              run either way, jump, jump either way, the air jump - against
##                              where everything that hurts will be by then (projectiles fall,
##                              chargers charge), and takes the safest that still goes its way.
##                              How far ahead it looks and how many ways it tries is its skill:
##                              a 1 barely looks (it walks into things: it's silly), a 9 sees
##                              most of a second coming every tick; Cautious looks further still.
##                              A real player's chances, never a cheat: it can only move as you can.
##   Memory (record_hurt) ...... every hit any bot takes is remembered: where (that spot gets
##                              steered clear of) and what did it (that thing - that boss's attack
##                              - gets dodged sooner). Shared by every bot, kept on this machine
##                              (user://bot_memory.cfg), so they all get better the more they play.
## Bots are offline only, so none of this has to match another machine. It reads the simulation;
## the memory is the one thing it keeps between runs (none of it in the tests).

const MEMORY_PATH := "user://bot_memory.cfg"
const CELL := 128.0              # the memory's grid (2 tiles)
const STEP := 1.0 / 30.0         # the planner's time step
const SCAN := 760.0              # dangers this far off are left out

static var _hurt: Dictionary = {}    # level key -> {"x,y": hits there}
static var _wary: Dictionary = {}    # what hurt ("type" or "boss_x:state") -> hits
static var _loaded := false


# ============================================================================
# Skill
# ============================================================================

## How far ahead (s) a bot looks for trouble: its skill, more when it's Cautious.
static func horizon(p: Player) -> float:
	var h := 0.1 + 0.07 * float(p.bot_skill)
	if p.bot_traits & BotBrain.CAUTIOUS != 0:
		h += 0.2
	return h


## Whether it looks this tick at all: a good bot every tick, a poor one now and then.
static func looks_now(p: Player, w: World) -> bool:
	var every := 1 if p.bot_skill >= 7 or p.bot_traits & BotBrain.CAUTIOUS != 0 else 6 - p.bot_skill / 2
	return (w.tick_count + p.slot * 3) % maxi(every, 1) == 0


## A low-skill bot (not a Cautious one) just doesn't see it, a good part of the time: it's silly.
static func misses(p: Player, w: World) -> bool:
	if p.bot_skill > 3 or p.bot_traits & BotBrain.CAUTIOUS != 0:
		return false
	return posmod(int(w.tick_count / 20) * 7 + p.slot * 13, 10) < 6 - p.bot_skill


# ============================================================================
# The boss book
# ============================================================================

## What to do about a boss right now: {mode: "strike" | "wait" | "clear", at: Vector2 (where to be /
## what to land on), pound: bool (drop onto it with a pound), keep: float (how far off to wait),
## zones: Array[Rect2] (places about to be deadly), harmless: bool (touching it doesn't hurt now)}.
static func boss_plan(p: Player, w: World, boss: Entity) -> Dictionary:
	var r := boss.hit_rect()
	var top := Vector2(r.get_center().x, r.position.y)
	var out := {mode = "wait", at = top, pound = false, keep = 260.0, zones = [], harmless = false, from_above = false}
	var st: int = int(boss.get("state")) if boss.get("state") != null else 0
	var ready: bool = float(boss.get("hurt_t") if boss.get("hurt_t") != null else 0.0) <= 0.0
	var floor_y := p.position.y + Tuning.FEET_Y
	match boss.type:
		"boss_blob":  # stomp its head; out from under its landing when it hops
			out.mode = "strike" if ready and (st == 1 or boss.velocity.y > 200.0) else "wait"
			if st == 2 and boss.velocity.y < 0.0:  # (rising: where it comes down)
				var land := r.get_center().x + boss.velocity.x * 0.6
				out.zones = [Rect2(land - r.size.x * 0.75, floor_y - r.size.y, r.size.x * 1.5, r.size.y)]
				out.mode = "clear"
		"boss_golem":  # snowballs, then a charge across the floor; dazed after the wall: stomp
			if st == 4:
				out.mode = "strike" if ready else "wait"
				out.harmless = true
			elif st == 3:
				out.mode = "clear"  # (the charge: jump it as it comes - the planner sees it coming)
				out.keep = 340.0
		"boss_bull":  # paws, charges; dazed after the wall: stomp or pound. A stomp any other time gets you bucked
			if st == 4:
				out.mode = "strike" if ready else "wait"
				out.harmless = true
			elif st == 2 or st == 3:
				out.mode = "clear"
				out.keep = 340.0
			elif st == 5:
				out.keep = 340.0
		"boss_chicken":  # dazed after his peck rush hits a wall, winded after a slam: stomp or pound
			if st == 3 or st == 6:
				out.mode = "strike" if ready else "wait"
				out.harmless = true
			elif st == 2:  # (the rush: out of his lane)
				out.mode = "clear"
				out.keep = 340.0
			elif st == 4 or st == 5:  # (flap and slam: not under where he lands)
				var land := r.get_center().x + boss.velocity.x * 0.6
				out.zones = [Rect2(land - r.size.x * 0.8, floor_y - r.size.y, r.size.x * 1.6, r.size.y)]
				out.mode = "clear"
				out.keep = 300.0
			for s: Array in boss.get("shocks"):  # (a shockwave along the floor: jump it as it comes)
				var sx := float(s[0])
				var ahead := float(s[1]) * 90.0
				out.zones.append(Rect2(minf(sx, sx + ahead) - 30.0, r.end.y - 50.0, absf(ahead) + 60.0, 50.0))
		"boss_captain":  # hat on: a pound knocks it off; hatless: stomp him while he runs for it
			if not bool(boss.get("hat_on")):
				out.mode = "strike" if ready else "wait"
			elif ready and st != 3:
				out.mode = "strike"
				out.pound = true
			if st == 3:  # (leaping at someone: not under where he lands)
				out.zones = [Rect2(r.get_center().x + boss.velocity.x * 0.5 - r.size.x, floor_y - r.size.y, r.size.x * 2.0, r.size.y)]
				out.mode = "clear"
		"boss_phantom":  # rains fire; swoops; lands dazed: stomp
			if st == 5:
				out.mode = "strike" if ready else "wait"
				out.harmless = true
			elif st == 3 or st == 4:
				var to: Vector2 = boss.get("swoop_to")
				out.zones = [Rect2(to.x - 110.0, to.y - 150.0, 220.0, 190.0)]
				out.mode = "clear"
				out.keep = 300.0
		"boss_pharaoh":  # high up: drop onto him (a double jump from the floor reaches, just)
			if st != 3:
				out.mode = "strike" if ready else "wait"
				out.from_above = true
				out.perch = true  # (on a ledge by his path: wait for him to glide under, and drop on him)
		"boss_skeleton":  # stomp him to bits; then pound the pile
			if st == 4 or st == 5:
				out.mode = "strike" if ready else "wait"
				out.pound = true
				out.harmless = true
				out.at = Vector2(r.get_center().x, r.position.y - 20.0)
			elif ready:
				out.mode = "strike"
		"boss_ufo":  # low over someone with its beam: stomp the dome; never stand in the beam
			if boss.has_method("beaming") and boss.call("beaming"):
				out.zones = [boss.call("beam_rect")]
			if st == 1:
				out.keep = 220.0
				var under := Rect2(r.position.x - 30.0, r.end.y, r.size.x + 60.0, 2000.0)
				out.zones.append(under)  # (goo and martians drop from it)
			elif ready:
				out.mode = "strike"
				out.pound = st == 4  # (rising again: a pound still lands)
				out.from_above = true
		"boss_dragon":  # its back is the way: on, then pound together with whoever's up there
			out.mode = "strike"
			out.harmless = true
			if st == 2:
				out.keep = 300.0
			if st == 3 or st == 4:  # (diving, or skimming the floor: its body runs over anything in the way - up onto its back)
				var by := float(boss.call("back_y"))
				out.zones = [Rect2(r.position.x - 30.0, by + 30.0, r.size.x + 60.0, maxf(r.end.y - by - 30.0, 20.0))]
	return out


# ============================================================================
# The dodge planner
# ============================================================================

## The safest way to go for the next moment, as Vector3(move x, 0, JUMP or 0) - or `intent` itself
## (what it meant to do) when that's safe already. `zones`: places about to be deadly (the boss book's).
## `ignore`: a boss not to fear right now (it's harmless, or about to be stomped).
static func dodge(p: Player, w: World, intent: Vector3, zones: Array = [], ignore: Entity = null) -> Vector3:
	if p.dead or p.is_warping() or p.carrier != null or p.thrown or misses(p, w):
		return intent
	var h := horizon(p)
	var threats := _threats(p, w, h, ignore)
	if threats.is_empty() and zones.is_empty():
		return intent
	var want_jump := int(intent.z) & InputFrame.JUMP != 0
	var memo := {}  # (blocked / edge each way: the same for every option it weighs)
	var mine := _risk(p, w, intent.x, want_jump, threats, zones, h, memo)
	if mine <= 0.0:
		return intent
	var options: Array = [[0.0, false], [-1.0, false], [1.0, false], [0.0, true], [-1.0, true], [1.0, true]]
	if p.bot_skill <= 3 and p.bot_traits & BotBrain.CAUTIOUS == 0:
		options = [[0.0, false], [0.0, true]]  # (a poor player's only ideas: freeze, or hop)
	elif p.bot_skill <= 6 and p.bot_traits & BotBrain.CAUTIOUS == 0:
		options = [[0.0, false], [-signf(intent.x if intent.x != 0.0 else 1.0), false], [0.0, true], [intent.x, true]]
	var best := intent
	var best_risk := mine
	for o: Array in options:
		var jump: bool = o[1]
		if jump and not p.grounded and (p.jumps_used >= Tuning.MAX_JUMPS or p.input.is_held(InputFrame.JUMP)):
			continue  # (no jump left, or still holding the last one: no fresh press)
		var dir: float = o[0]
		var risk := _risk(p, w, dir, jump, threats, zones, h, memo)
		if dir != 0.0 and dir == signf(intent.x):
			risk -= 0.02  # (of two as safe, the one that still goes its way)
		if risk < best_risk - 0.001:
			best_risk = risk
			best = Vector3(dir, 0.0, (int(intent.z) & ~InputFrame.JUMP) | (InputFrame.JUMP if jump else 0) | InputFrame.RUN)
	if int(best.z) & InputFrame.JUMP != 0:
		p.bot_jump = BotBrain.JUMP_HOLD  # (a full jump: BotBrain keeps it held)
	return best


## Everything near that hurts: [rect now, velocity, gravity, extra look-ahead (what the memory's
## learned to watch)]. The arena's boss counts, unless it's `ignore`.
static var _th_key := []
static var _th_all: Array = []  # [the entity, its threat row, is it an enemy] for everything that hurts this tick


static func _threats(p: Player, w: World, h: float, ignore: Entity) -> Array:
	var key := [w.get_instance_id(), w.tick_count, Engine.get_physics_frames(), w.entities.size()]
	if key != _th_key:  # (what hurts and how it moves is the same for every bot this tick: once, then shared)
		_th_key = key
		_th_all.clear()
		for e: Entity in w.bot_list("hazard"):  # (hazards, then enemies: only summed into a risk)
			if not e is Enemy and e.alive:  # (a hazard that isn't an enemy: it stays put)
				var r := e.bot_hazard()
				if r.size != Vector2.ZERO:
					_th_all.append([e, [r, Vector2.ZERO, 0.0, 1.0], false])
		for e: Entity in w.bot_list("enemy"):
			var en := e as Enemy
			if en == null or not en.alive or en.dying or not en.active or not en.harmful or en.stun_t > 0.0:
				continue
			var g := float(en.get("gravity")) if en.get("gravity") != null else 0.0
			_th_all.append([en, [en.hit_rect(), en.velocity, g, wariness(_what(en))], true])
	var out: Array = []
	for row: Array in _th_all:
		var e: Entity = row[0]
		if row[2]:
			if e == ignore or e.position.distance_to(p.position) > SCAN:
				continue
		elif e.position.distance_to(p.position) >= SCAN:
			continue
		out.append(row[1])
	return out


## How bad going `dir` (and jumping, or not) would be: 0 when nothing reaches it within `h`
## seconds; nearer 1 the sooner something does. A spot the bots keep getting hurt at, or a pit,
## costs a little too.
static func _risk(p: Player, w: World, dir: float, jump: bool, threats: Array, zones: Array, h: float, memo := {}) -> float:
	var pos := p.position
	var vel := p.velocity
	var grounded := p.grounded
	if jump:
		vel.y = Tuning.JUMP_VELOCITY
		grounded = false
	var floor_y := p.position.y  # (where it lands: the floor it's on, or the one it jumped from)
	if not p.grounded:
		floor_y = p.bot_ground_y - Tuning.FEET_Y if p.bot_ground_y > 0.0 else p.position.y + 400.0
	var blocked := false
	if dir != 0.0:
		var bk := "b%d" % int(dir)
		if not memo.has(bk):
			memo[bk] = BotBrain._blocked(p, w, dir)
		blocked = memo[bk]
	var hit_t := INF
	var t := 0.0
	var body := Vector2(Tuning.BODY_W, 40.0)
	# (each threat's numbers unpacked once, not every step: how long it's watched, where, how it moves, and its
	# size grown by 6 as Rect2.grow does it - the same sums, so the same answers)
	var n := threats.size()
	var until := PackedFloat64Array()
	var starts := PackedVector2Array()
	var vels := PackedVector2Array()
	var grav := PackedFloat64Array()
	var sizes := PackedVector2Array()
	until.resize(n)
	starts.resize(n)
	vels.resize(n)
	grav.resize(n)
	sizes.resize(n)
	for i in n:
		var th: Array = threats[i]
		var r: Rect2 = th[0]
		until[i] = h + float(th[3])
		starts[i] = r.position
		vels[i] = th[1]
		grav[i] = th[2]
		sizes[i] = r.size
	while t < h + 0.3:
		t += STEP
		var vx := dir * Tuning.RUN_SPEED
		vel.x = lerpf(vel.x, 0.0 if blocked else vx, 0.35)
		pos.x += vel.x * STEP
		if not grounded:
			vel.y = minf(vel.y + Tuning.GRAVITY * STEP, 1100.0)
			pos.y += vel.y * STEP
			if pos.y >= floor_y and vel.y > 0.0:
				pos.y = floor_y
				grounded = true
		var me := Rect2(pos.x - body.x * 0.5, pos.y - 28.0, body.x, body.y)
		for i in n:
			if t > until[i]:
				continue
			var g: float = grav[i]
			var at := starts[i] + vels[i] * t + Vector2(0.0, 0.5 * g * t * t)
			var sz := sizes[i]
			if me.intersects(Rect2(at.x - 6.0, at.y - 6.0, sz.x + 12.0, sz.y + 12.0)):
				hit_t = minf(hit_t, t)
				break
		if t <= h:
			for z: Rect2 in zones:
				if me.intersects(z):
					hit_t = minf(hit_t, t)
					break
		if hit_t < INF:
			break
	var risk := 0.0 if hit_t == INF else 1.0 - clampf(hit_t / (h + 0.3), 0.0, 0.95)
	if p.bot_skill >= 5:
		risk += danger_at(w, pos) * 0.25  # (where the bots keep getting hurt)
	var edge := false
	if dir != 0.0 and not jump:
		var ek := "e%d" % int(dir)
		if not memo.has(ek):
			memo[ek] = BotBrain._edge_ahead(p, w, dir)
		edge = memo[ek]
	if edge and not _floor_under(w, pos):
		risk += 0.5  # (off into a pit)
	return risk


static func _floor_under(w: World, at: Vector2) -> bool:
	var c := Vector2i(floori(at.x / Level.TILE), floori((at.y + Tuning.FEET_Y + 4.0) / Level.TILE))
	for i in 8:
		if w.level.is_solid_cell(c + Vector2i(0, i)):
			return true
	return false


# ============================================================================
# The memory every bot shares
# ============================================================================

## A bot got hurt: what did it (the nearest thing that hurts, a boss with its state) and where.
static func record_hurt(p: Player, w: World) -> void:
	_load()
	var best: Entity = null
	var best_d := 160.0
	for e in w.entities:
		var en := e as Enemy
		if en == null or not en.alive or not en.harmful:
			continue
		var d := en.position.distance_to(p.position)
		if d < best_d:
			best_d = d
			best = en
	var what := _what(best) if best != null else "terrain"
	_wary[what] = int(_wary.get(what, 0)) + 1
	var key := _level_key(w)
	var cells: Dictionary = _hurt.get(key, {})
	var c := "%d,%d" % [floori(p.position.x / CELL), floori(p.position.y / CELL)]
	if cells.has(c) or cells.size() < MAX_SPOTS:  # (a level's memory stays small)
		cells[c] = int(cells.get(c, 0)) + 1
	_hurt[key] = cells
	_save()


## How much the bots have learned to fear a spot (0 none ... toward 1).
static func danger_at(w: World, at: Vector2) -> float:
	_load()
	var cells: Dictionary = _hurt.get(_level_key(w), {})
	if cells.is_empty():
		return 0.0
	var n := int(cells.get("%d,%d" % [floori(at.x / CELL), floori(at.y / CELL)], 0))
	return float(n) / float(n + 3)


## How much sooner (s) to start dodging a kind of thing, from how often it's hurt the bots.
static func wariness(what: String) -> float:
	_load()
	return minf(0.3, 0.025 * float(_wary.get(what, 0)))


## What a hurting thing is, for the memory: its type, and a boss's attack (its state) too.
static func _what(e: Entity) -> String:
	if e.type.begins_with("boss_") and e.get("state") != null:
		return "%s:%d" % [e.type, int(e.get("state"))]
	if e.type == "ball":
		return "ball:" + str(e.prop("kind", "rock"))
	return e.type


## Everything the bots have learned so far: [spots remembered, hits learned from].
static func learned() -> Vector2i:
	_load()
	var spots := 0
	for k in _hurt:
		spots += (_hurt[k] as Dictionary).size()
	var hits := 0
	for k in _wary:
		hits += int(_wary[k])
	return Vector2i(spots, hits)


static func forget() -> void:
	_hurt = {}
	_wary = {}
	_save()


static func _level_key(w: World) -> String:
	return w.level_key if w.level_key != "" else "playtest"


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if not Session.persist:
		return  # (the tests start knowing nothing, every time)
	var cfg := ConfigFile.new()
	if cfg.load(MEMORY_PATH) == OK:
		_hurt = cfg.get_value("memory", "spots", {})
		_wary = cfg.get_value("memory", "wary", {})


## (written at most every SAVE_EVERY ms while playing - a busy round with lots of bots used to write the file on
## every single hit, a stutter each time, worst in a browser - and whatever's left when the level ends: flush())
const SAVE_EVERY := 20000
const MAX_SPOTS := 400
static var _dirty := false
static var _saved_msec := -100000


static func _save() -> void:
	_dirty = true
	if Time.get_ticks_msec() - _saved_msec >= SAVE_EVERY:
		flush()


## What the bots learned, onto the disk (when a level ends; and now and then while it plays).
static func flush() -> void:
	if not _dirty or not Session.persist:
		return
	_dirty = false
	_saved_msec = Time.get_ticks_msec()
	var cfg := ConfigFile.new()
	cfg.set_value("memory", "spots", _hurt)
	cfg.set_value("memory", "wary", _wary)
	cfg.save(MEMORY_PATH)
