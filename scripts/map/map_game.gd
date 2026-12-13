class_name MapGame extends RefCounted

## A party game's rules in its 3D version: the lobby's 2D / 3D switch (Session rule "mode_3d") plays a
## Battle arena or a minigame as a level that opens straight into a 3D section, and this runs its rules
## on the island engine's players there.
##
## The scores themselves live in the level's own Minigame (World.minigame: scores, hearts, stocks, who's
## out, the clock), so the cards, the ranking and the results screen are the 2D game's, word for word.
## What's here is what's different in 3D:
##   battle     stomp someone's head, spin into them, ground-pound next to them or throw someone at
##              them: a heart each (a held power-up goes first). Out of hearts, or off the edge, is a
##              knock-out and a stock lost; the ? blocks fill up again after a while.
##   coin_rush  the island's coins: each comes back where it was a few seconds after it's taken, bursts
##              of coins drop in, and bouncing on a head knocks two of theirs loose.
##   king       the glowing ring (the section's "game" hills): the highest one standing in it scores; it
##              moves every so often.
##   paint      as the 2D one, every surface takes your colour (your team's with teams on): the floor you
##              stand on, a wall you slide down or run into (each side its own), and a ceiling you jump
##              into - the undersides of the level's blocks (MapBlocks) and ? blocks. A
##              ground pound splats the floor round it. Most surfaces when time's up wins.
##   crumble    every floor crumbles when stood on, and gone is gone; more crack by themselves, faster and
##              faster. Off the edge is out: the last one standing wins.
##   potato     the ticking bomb over one player's head passes on a touch (not straight back); when it
##              blows, they're out. The last one standing wins.
##   lava       climb the mountain while the lava rises (the 3D version has a top: first up wins, or the
##              highest climb).
##   survival   disasters, each warned of first: meteor strikes and lightning (a red ring where it lands),
##              a boulder rolling across, a laser sweeping along at jumping height, and a flood that
##              covers the low ground. Hit is out: the last one standing wins.
##   dodgeball  Grab picks a ball up, Grab again throws it; a hit is a point and costs them a heart (three
##              and out), and holding Grab as one comes in catches it (the point's yours).
##   rugby      red (P1, P3...) and blue: Grab the ball, run it into their end zone (red scores at the far
##              east one), Grab again to pass to the nearest teammate ahead. A touch and you drop it.
##   waves      enemies come in at the gates (the section's "game" gates), more each wave, and hunt the
##              players: each beaten is a point for whoever's nearest. Knocked out, you're back next wave.
##   laser_tag  everyone has a Blaster for good (Spin fires): every tag is a point.
##   race       Race mode in a 3D level: the course's goal flag is the finish line. Places score as in
##              the 2D race, and once someone's across the rest have a few seconds left. A fall is the
##              level's (back at a checkpoint), and the camera stays the course's.
## Off the edge in the others: back at a start spot. Simulation: plain values, ticked by the WorldMap on
## the same tick on every machine (state_values is in its checksum).

const MODES := ["battle", "coin_rush", "king", "paint", "crumble", "potato", "lava", "survival", "dodgeball",
	"rugby", "waves", "laser_tag", "race"]   # (race: Race mode in a 3D level)
## Rules said for the 3D version where it plays differently (else Minigame.RULES, the 2D game's words).
const RULES_3D := {
	"lava": "The lava is rising! Climb, climb, CLIMB! First to the top wins.",
	"rugby": "Red vs blue! GRAB the ball, run it into their end zone, GRAB to pass. A touch and you drop it!",
}
const CRUMBLE_GRACE := 2.5   # crumble: the floors hold this long at the start, so everyone gets moving first
const LAVA_GRACE := 3.0
const LAVA_RISE := 0.12        # units a second
const BALL_R := 0.3            # dodgeball / rugby: the ball
const BALL_GRAVITY := 22.0
const THROW_SPEED := 15.0
const PICK_REACH := 1.25       # Grab this close to a loose ball picks it up
const BALL_HIT := 0.75         # a flying ball this close to someone reaches them
const TACKLE := 0.85           # rugby: an opponent this close to the carrier
const ZONE_R := 3.4            # rugby: an end zone's size (round its "hills" spot)
const POTATO_PASS := 0.9       # potato: this close passes the bomb
const WAVE_CHASE := 0.5        # waves: how often the enemies turn toward the nearest player
const SPIN_REACH := 1.2        # a spin hits anyone this close (world units, flat)...
const SPIN_HEIGHT := 0.9       # ...and this near your height
const POUND_REACH := 1.9       # a ground pound's landing hits anyone this close on the ground
const THROWN_REACH := 0.8      # a thrown player hits anyone they fly into
const HIT_INVULN := 1.2
const KO_CREDIT := 4.0         # off the edge this soon after a hit: a KO for whoever hit them
const BLOCK_REFILL := 9.0      # battle: a used ? block fills up again
const HILL_R := 3.2            # king: the ring's radius (world units)
const PAINT_LIFT := 0.04       # paint: the colour sits this far over the ground

var map: Node                  # the WorldMap
var mg: Minigame               # the level's scores (World.minigame)
var mode := ""
var over := false
var spawns: Array[Vector3] = []
var hills: Array[Vector3] = []
var hill := 0
var hill_t := Minigame.HILL_TIME
var paint: Dictionary = {}     # paint: a surface (Vector4i: _face) -> owner (a slot, or 100 + team)
var blocks: MapBlocks           # the 2D level's blocks stacked in 3D: solid, one-way ledges, crumble, bounce
var _last_hit: Dictionary = {} # slot -> [by slot, seconds since]
var _coin_back: Array = []     # coin_rush: [seconds left, where]
var _burst_t := Minigame.BURST_EVERY
var _refill: Dictionary = {}   # battle: block index -> seconds till it's full again
var _seq := 0
var _spawn_n := 0
var _ring: MeshInstance3D      # king: the hill's glow (presentation)
var _paint_mm: MultiMeshInstance3D  # paint: every painted cell (presentation)
var _paint_dirty := false
var lava_y := -INF             # lava: its surface (world y)
var lava_t := 0.0
var _top_y := INF              # lava: feet this high is the top
var _base_y := 0.0             # lava: where the climb starts (its score: steps climbed from here)
var _lava_node: MeshInstance3D
var hazards: Array[Dictionary] = []   # survival: {kind, warn, act, at, dir, r, node...}
var _rain_t := Minigame.DISASTER_FIRST
var _flood_y := -INF           # survival: the flood's surface (world y), -INF when dry
var _water: MeshInstance3D
var balls: Array[Dictionary] = []     # dodgeball / rugby: {at, vel, holder (slot / -1), thrower, live, node}
var gates: Array[Vector3] = []        # waves: where the enemies come in
var wave_left: Array = []             # waves: this wave's foes still up
var _chase_t := 0.0
var _bomb: Sprite3D                   # potato: the bomb over the holder (presentation)
var _zone_nodes: Array[MeshInstance3D] = []
var open := false                     # an open arena: its own little island on hills (tools/make_3d_arenas.py), not a 2D level stood up
var _land: Array[Vector2i] = []       # (open: its cells to stand on, for where disasters land)
var _high: Array[Vector3] = []        # (open: ground over the flood, for the bots)


## The section's "game" key with its party pieces added: the "party_*" entities placed on it (the Creator's
## Party group - spawns, hills, coin spots, enemy gates, blocks, the bots' race route), in the game key's own
## forms (world points; blocks as [x, z, w, d, y0, y1, kind]). A piece's height: its "top" if set (> -999),
## else the ground's (a block: the highest ground under it), plus its "over".
static func with_pieces(game: Dictionary, md: MapData) -> Dictionary:
	var out := game.duplicate(true)
	var route: Array = []
	for e: Dictionary in md.entities:
		var type := str(e.get("type", ""))
		if type == "hill":  # (a side-on level's Hill Zone: a hill ring here too)
			type = "party_hill"
		if not type.begins_with("party_"):
			continue
		var c := md.node_cell(e)
		if not md.in_bounds(c.x, c.y):
			continue
		var fixed := float(e.get("top", -1000.0))
		var over := float(e.get("over", 0.0))
		var ground := md.cell_top(c).y if md.has_land(c.x, c.y) else md.sea_y()
		var y := (fixed if fixed > -999.0 else ground) + over
		var at := [(c.x + 0.5) * MapData.CELL, y, (c.y + 0.5) * MapData.CELL]
		match type:
			"party_spawn":
				out["spawns"] = (out.get("spawns", []) as Array) + [at]
			"party_hill":
				out["hills"] = (out.get("hills", []) as Array) + [at]
			"party_coin":
				out["coins"] = (out.get("coins", []) as Array) + [at]
			"party_gate":
				out["gates"] = (out.get("gates", []) as Array) + [at]
			"party_route":
				route.append([int(e.get("n", 1)), route.size(), at])
			"party_block":
				var w := clampi(int(e.get("w", 2)), 1, 64)
				var d := clampi(int(e.get("d", 2)), 1, 64)
				var top := fixed
				if top <= -999.0:
					top = -INF
					for z in range(c.y, c.y + d):
						for x in range(c.x, c.x + w):
							if md.in_bounds(x, z) and md.has_land(x, z):
								top = maxf(top, md.cell_top(Vector2i(x, z)).y)
					if top == -INF:
						top = md.sea_y()
				top += over
				var thick := maxf(float(e.get("thick", 0.35)), 0.05)
				var kind := str(e.get("kind", "ledge"))
				if not kind in ["ledge", "solid", "crumble", "bounce"]:
					kind = "ledge"
				out["blocks"] = (out.get("blocks", []) as Array) + [[c.x, c.y, w, d, top - thick, top, kind]]
	if not route.is_empty():  # (in order of n, then as placed)
		route.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
		var pts: Array = out.get("route", []) as Array
		for r: Array in route:
			pts = pts + [r[2]]
		out["route"] = pts
	return out


## Is there a 3D version of this minigame mode yet?
static func has_mode(m: String) -> bool:
	return m in MODES


func _init(p_map: Node, p_mg: Minigame, game: Dictionary) -> void:
	map = p_map
	mg = p_mg
	mode = mg.mode
	var md: MapData = map.map
	game = with_pieces(game, md)
	for s: Variant in game.get("spawns", []):
		var at := _point(s)
		if at != Vector3.INF:
			spawns.append(at + Vector3.UP * 0.6)
	if spawns.is_empty():
		var st := md.node("start")
		var c := md.node_cell(st) if not st.is_empty() else Vector2i(md.width / 2, md.depth / 2)
		for i in 8:  # (a ring round the Start)
			var at := Vector3(c.x * MapData.CELL, 0.0, c.y * MapData.CELL) + DetMath.yaw(Vector3(3.0, 0, 0), TAU * i / 8.0)
			spawns.append(md.safe_spot(at, i, 0.6))
	for h: Variant in game.get("hills", []):
		var at := _point(h)
		if at != Vector3.INF:
			hills.append(at)
	_game = game
	open = md.has_relief()
	if open:
		for z in md.depth:
			for x in md.width:
				if md.has_land(x, z):
					_land.append(Vector2i(x, z))
	blocks = MapBlocks.new(map, game.get("blocks", []))
	if mode == "crumble":
		blocks.grace = CRUMBLE_GRACE
	for c: Variant in game.get("coins", []):
		var at := _point(c)
		if at != Vector3.INF:
			_coins_at.append(at + Vector3.UP * 0.6)
	for g: Variant in game.get("gates", []):
		var at := _point(g)
		if at != Vector3.INF:
			gates.append(at + Vector3.UP * 0.3)
	if mode == "lava":
		_shaft = game.get("shaft", {}) if game.get("shaft") is Dictionary else {}
	if mode == "king" and hills.is_empty():
		hills.append(spawns[0] - Vector3.UP * 0.6)


var _coins_at: Array[Vector3] = []
var _game: Dictionary = {}       # the section's "game" key as given


## What the camera has to take in: the arena's width and height (world units). A tall one (the endless
## tower) is followed instead: the height of the screen round the climbers.
func view_span() -> Vector2:
	var md: MapData = map.map
	var w := float(md.width) * MapData.CELL
	var top := 0.0
	for r: Dictionary in blocks.rects:
		if str(r.kind) != "glass" and str(r.kind) != "removed" and int(r.w) < md.width:
			top = maxf(top, float(r.y1))
	if mode == "lava" and mg.endless:
		return Vector2(w, 14.0)
	return Vector2(w, maxf(top, 6.0))


## Lava: is `y` up the endless tower (over its first row)? The camera goes side-on there.
func tower_view(y: float) -> bool:
	return mode == "lava" and mg.endless and not _shaft.is_empty() and y > float(_shaft.get("built", INF)) - 1.0


func tower_mid_x() -> float:
	return (float(_shaft.get("x0", 0)) + float(_shaft.get("x1", 0)) + 1.0) * 0.5 * MapData.CELL


func view_mid_y() -> float:
	if mode == "lava" and mg.endless:
		var hi := -INF
		for p in _alive():
			hi = maxf(hi, p.global_position.y)
		return hi if hi > -INF else lava_y + 4.0
	return view_span().y * 0.5


## A spot from the section's "game" lists: [x, y, z] in world units (from a 2D level), or [cell x, cell z]
## on the island's ground. INF if it's neither.
func _point(v: Variant) -> Vector3:
	if not v is Array:
		return Vector3.INF
	var a: Array = v
	if a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if a.size() == 2:
		return (map.map as MapData).cell_top(Vector2i(int(a[0]), int(a[1])))
	return Vector3.INF


## The first spots: everyone round the arena, spread out.
func place_players() -> void:
	var order: Array = map.players.duplicate()
	for i in order.size():
		var p: MapPlayer = order[i]
		p.global_position = spawns[(i * maxi(spawns.size() / maxi(order.size(), 1), 1)) % spawns.size()]
		p.velocity = Vector3.ZERO
		p.last_safe = p.global_position
	if mode == "king":
		_show_ring()
	_start_mode()
	for at in _coins_at:
		map.spawn_coin(at)
	if mode == "paint":
		_paint_mm = MultiMeshInstance3D.new()
		_paint_mm.name = "Paint"
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var quad := PlaneMesh.new()
		quad.size = Vector2.ONE  # (each one scaled and turned to its surface: _face_xform)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = MapBuilder.VCOL_SRGB  # (the colours are sRGB, as drawn: see VCOL_SRGB)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		quad.material = mat
		mm.mesh = quad
		_paint_mm.multimesh = mm
		_paint_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map.add_child(_paint_mm)


func _pick(n: int) -> int:
	_seq += 1
	return absi(hash(Vector2i(_seq * 7919, int(map.tick)))) % maxi(n, 1)


func rules() -> String:
	return str(RULES_3D.get(mode, mg.rules()))


func _player(slot: int) -> MapPlayer:
	for p: MapPlayer in map.players:
		if p.slot == slot:
			return p
	return null


## One step; true once the game's over.
func tick(dt: float) -> bool:
	if over:
		return true
	if mode != "lava" or not mg.endless:
		mg.time_left = maxf(mg.time_left - dt, 0.0)
	blocks.tick(dt)
	for s: Variant in _last_hit.keys():
		(_last_hit[s] as Array)[1] = float(_last_hit[s][1]) + dt
	match mode:
		"battle":
			_battle_hits()
			_refill_blocks(dt)
			if _battle_over():
				over = true
		"coin_rush":
			_tick_coins(dt)
		"king":
			_tick_king(dt)
		"paint":
			_tick_paint()
		"crumble":
			_tick_crumble(dt)
		"potato":
			_tick_potato(dt)
		"lava":
			_tick_lava(dt)
		"survival":
			_tick_survival(dt)
		"dodgeball":
			_tick_balls(dt)
			_tick_dodgeball()
		"rugby":
			_tick_balls(dt)
			_tick_rugby()
		"waves":
			_tick_waves(dt)
		"laser_tag":
			_arm_blasters()
		"race":
			if _tick_race(dt):
				over = true
	if mode in ["crumble", "potato", "lava", "survival", "dodgeball"] and _last_standing():
		over = true
	if mg.time_left <= 0.0 and not (mode == "lava" and mg.endless):  # (an endless climb has no bell)
		over = true
	return over


# --- race --------------------------------------------------------------------------

## Race: `p` touched the goal flag. Their place scores (Minigame.race_finish's points), and they're done:
## out of the way, cheering, while the rest run on.
func race_goal(p: MapPlayer) -> void:
	if p.out or mg.finish.has(p.slot):
		return
	mg.finish.append(p.slot)
	var place := mg.finish.size()
	mg.scores[p.slot] = Minigame.RACE_POINTS[place - 1] if place <= Minigame.RACE_POINTS.size() else 3.0
	map.hud.flash("%s finishes %s!" % [Session.tag_of(p.slot), Minigame.ordinal(place)], 1.6, null, Session.look_color(Session.color_index_of(p.slot)))
	Sfx.play(&"goal" if place == 1 else &"checkpoint", p.global_position)
	if p.carrier != null or p.carried != null:
		MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
	p.out = true
	p.velocity = Vector3.ZERO


## Over when everyone's across, or a few seconds after the first is (or the clock).
func _tick_race(dt: float) -> bool:
	if mg.finish.size() >= map.players.size():
		return true
	if not mg.finish.is_empty():
		if mg.race_left < 0.0:
			mg.race_left = Minigame.RACE_LAST
			map.hud.flash("%d seconds left!" % roundi(Minigame.RACE_LAST), 1.4)
		mg.race_left -= dt
		return mg.race_left <= 0.0
	return false


var _flag := Vector3.INF


## Race: where a bot heads next. Along a winding course (the game's "route"), the point after the one
## it's nearest (worked out fresh each time from where it is, so every machine online agrees); at the end
## of it, or on a straight course, the flag.
func _race_next(p: MapPlayer) -> Vector3:
	if _route.is_empty():
		for v: Variant in _game.get("route", []):
			var at := _point(v)
			if at != Vector3.INF:
				_route.append(at)
	var me := p.global_position
	var near := -1
	var best := INF
	for i in _route.size():
		var d := Vector2(_route[i].x - me.x, _route[i].z - me.z).length()
		if d < best:
			best = d
			near = i
	if near < 0 or near + 1 >= _route.size():
		return _race_flag()
	return _route[near + 1]


var _route: Array[Vector3] = []


## Race: where the finish flag is (the section's goal).
func _race_flag() -> Vector3:
	if _flag == Vector3.INF:
		for th: Dictionary in map.things.things:
			if str(th.type) in ["goal", "goal_interact"]:
				_flag = th.at
				break
	return _flag


# --- falls and hurts ------------------------------------------------------------

## Off the edge (the sea, molten lava): true if this game deals with it (WorldMap: no bubble, no life lost).
func on_fall(p: MapPlayer) -> bool:
	if mode == "race":  # (back where you last stood, to try that jump again: no bubble floating after the leader)
		_respawn(p, [p.last_safe] as Array[Vector3])
		return true
	if mode == "battle":
		var by := -1
		if _last_hit.has(p.slot) and float(_last_hit[p.slot][1]) < KO_CREDIT:
			by = int(_last_hit[p.slot][0])
		_knock_out(p, by)
	elif mode in ["crumble", "potato", "lava", "survival", "dodgeball"]:
		_out(p)
	elif mode == "rugby":
		_drop_ball(p, Vector3.ZERO)
		_respawn(p, _side_spawns(Minigame.team_of(p.slot)))
	elif mode == "waves":
		_out(p, true)
	else:
		_respawn(p)
	return true


## Hurt by an enemy or a hazard: battle takes a heart; the others just knock you back (true: handled).
func on_hurt(p: MapPlayer, from: Vector3) -> bool:
	if mode == "survival" or mode == "waves" and Session.map_powers_for(p.slot).is_empty():
		_out(p, mode == "waves")  # (survival: hit is out; waves: down till the next wave)
		return true
	if mode == "waves":
		(Session.map_powers.get(p.slot, []) as Array).pop_back()
		p.invuln = HIT_INVULN
		return true
	if mode != "battle":
		var away := p.global_position - from
		away.y = 0.0
		p.invuln = HIT_INVULN
		p._bonk(away.normalized() if away.length_squared() > 0.001 else Vector3.BACK)
		return true
	_hit(p, null, from)
	return true


## a bounced on b's head.
func on_head_bounce(a: MapPlayer, b: MapPlayer) -> void:
	match mode:
		"battle":
			_hit(b, a, a.global_position + Vector3.UP)
		"coin_rush":
			var lose := mini(2, int(mg.scores.get(b.slot, 0.0)))
			if lose <= 0:
				return
			mg.scores[b.slot] = float(mg.scores.get(b.slot, 0.0)) - lose
			for i in lose:
				var side := DetMath.yaw(Vector3(1.4, 0, 0), PI * float(i) + float(_pick(8)) * 0.4)
				map.spawn_coin(map.map.safe_spot(b.global_position + side, i, 0.6))
			Sfx.play(&"hurt", b.global_position, 1.3)


## A coin picked up (coin_rush: a point, and it comes back there later). True: not into the wallet now.
func on_coin(p: MapPlayer, at: Vector3) -> bool:
	if mode != "coin_rush":
		return false
	mg.scores[p.slot] = float(mg.scores.get(p.slot, 0.0)) + 1.0
	_coin_back.append([Minigame.COIN_RETURN, at])  # (as the 2D one: every coin taken comes back)
	return true


func _respawn(p: MapPlayer, among: Array[Vector3] = []) -> void:
	_spawn_n += 1
	var from: Array[Vector3] = among if not among.is_empty() else spawns
	var at := from[(_spawn_n * 3 + p.slot) % from.size()]
	if p.carrier != null or p.carried != null:
		MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
	if p.mount != "" and map.mounts != null:
		map.mounts.dismount(p, false)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.last_safe = at
	p.invuln = maxf(p.invuln, 1.6)
	Vfx.spawn("sparkle", at)
	Sfx.play(&"pipe", at, 1.2)


# --- battle -----------------------------------------------------------------------

## Spins, pounds and thrown players hitting others (stomps come in by on_head_bounce).
func _battle_hits() -> void:
	for a: MapPlayer in map.players:
		if a.out or a.bubble:
			continue
		for b: MapPlayer in map.players:
			if a == b or b.out or b.bubble or b.invuln > 0.0 or MapStacking.same_stack(a, b):
				continue
			if _team_mates(a, b):
				continue
			var d := b.global_position - a.global_position
			var flat := Vector2(d.x, d.z).length()
			var hit := false
			if a.spin_t > 0.0 and flat < SPIN_REACH and absf(d.y) < SPIN_HEIGHT:
				hit = true
			elif a.pound_impact_t > 0.0 and flat < POUND_REACH and absf(d.y) < 0.7:
				hit = true
			elif a.thrown and flat < THROWN_REACH and absf(d.y) < 0.8:
				hit = true
			if hit:
				_hit(b, a, a.global_position)


func _team_mates(a: MapPlayer, b: MapPlayer) -> bool:
	if not Session.teams_on():
		return false
	var ta := Session.team_of(a.slot)
	return ta > 0 and ta == Session.team_of(b.slot)


## `v` takes a hit from `by` (null: an enemy, a hazard): knocked back, a power-up or a heart gone.
func _hit(v: MapPlayer, by: MapPlayer, from: Vector3) -> void:
	if v.invuln > 0.0 or v.out or v.bubble:
		return
	v.invuln = HIT_INVULN
	var away := v.global_position - from
	away.y = 0.0
	v._bonk(away.normalized() if away.length_squared() > 0.001 else Vector3.BACK)
	if by != null:
		_last_hit[v.slot] = [by.slot, 0.0]
	if v.mount != "" and map.mounts != null:  # (the mount takes it and runs off)
		map.mounts.dismount(v, true, from)
		return
	var held: Array = Session.map_powers.get(v.slot, [])
	if not held.is_empty():
		held.pop_back()
		Sfx.play(&"hurt", v.global_position, 1.2)
		return
	Sfx.play(&"hurt", v.global_position)
	mg.hearts[v.slot] = int(mg.hearts.get(v.slot, Minigame.BATTLE_HEARTS)) - 1
	if int(mg.hearts[v.slot]) <= 0:
		_knock_out(v, by.slot if by != null else -1)


func _knock_out(p: MapPlayer, by: int) -> void:
	if by >= 0 and by != p.slot:
		mg.scores[by] = float(mg.scores.get(by, 0.0)) + 1.0
	mg.stocks[p.slot] = maxi(int(mg.stocks.get(p.slot, 0)) - 1, 0)
	mg.hearts[p.slot] = Minigame.BATTLE_HEARTS
	_last_hit.erase(p.slot)
	Vfx.spawn("poof", p.global_position)
	Sfx.play(&"boom", p.global_position)
	map.shake(0.3)
	if int(mg.stocks[p.slot]) <= 0:
		if not mg.knocked_out.has(p.slot):
			mg.knocked_out.append(p.slot)
		if p.carrier != null or p.carried != null:
			MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
		p.out = true
		p.velocity = Vector3.ZERO
		map.hud.flash("%s is out!" % Session.tag_of(p.slot), 1.8, Hud.portrait(p.color, p.slot), Hud.BAD)
		return
	_respawn(p)


func _battle_over() -> bool:
	var n: int = map.players.size()
	var left := 0
	for p: MapPlayer in map.players:
		if int(mg.stocks.get(p.slot, 0)) > 0:
			left += 1
	return left == 0 or (n > 1 and left <= 1)


func _refill_blocks(dt: float) -> void:
	var blocks: Array = map._blocks
	for i in blocks.size():
		var blk: Dictionary = blocks[i]
		if not blk.used:
			continue
		_refill[i] = float(_refill.get(i, BLOCK_REFILL)) - dt
		if float(_refill[i]) <= 0.0:
			_refill.erase(i)
			blk.used = false
			Session.map_taken.erase(blk.key)
			Rainbow.set_box(blk.mat, blk.tex, false)


# --- coin rush ----------------------------------------------------------------------

func _tick_coins(dt: float) -> void:
	for r: Array in _coin_back:
		r[0] = float(r[0]) - dt
	while not _coin_back.is_empty() and float(_coin_back[0][0]) <= 0.0:
		map.spawn_coin(_coin_back.pop_front()[1], true)
	_burst_t -= dt
	if _burst_t <= 0.0:
		_burst_t = Minigame.BURST_EVERY
		var centre := spawns[_pick(spawns.size())] - Vector3.UP * 0.6
		for i in 6:
			map.spawn_coin(map.map.safe_spot(centre + DetMath.yaw(Vector3(1.6, 0, 0), TAU * i / 6.0), i, 0.6))
		Vfx.spawn("sparkle", centre + Vector3.UP)
		Sfx.play(&"item_appear", centre)
		map.hud.flash("Coin burst!", 1.0, Art.icon("coin"), Hud.GOOD)


# --- king of the hill ------------------------------------------------------------------

func _tick_king(dt: float) -> void:
	hill_t -= dt
	if hill_t <= 0.0 and hills.size() > 1:
		hill_t = Minigame.HILL_TIME
		hill = (hill + 1 + _pick(hills.size() - 1)) % hills.size()
		_show_ring()
		map.hud.flash("The hill moved!", 1.2, null, Hud.INFO)
	var at := hills[hill]
	var best: MapPlayer = null
	for p: MapPlayer in map.players:
		if p.out or p.bubble:
			continue
		var flat := Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
		if flat > HILL_R or p.global_position.y < at.y - 0.3:
			continue
		if best == null or p.global_position.y > best.global_position.y + 0.05:
			best = p
	mg.king = best.slot if best != null else -1
	if best != null:
		mg.scores[best.slot] = float(mg.scores.get(best.slot, 0.0)) + dt


func _show_ring() -> void:
	if hills.is_empty():
		return
	if _ring == null:
		_ring = MeshInstance3D.new()
		_ring.name = "Hill"
		var tor := TorusMesh.new()
		tor.inner_radius = HILL_R - 0.25
		tor.outer_radius = HILL_R
		tor.rings = 48
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.85, 0.25)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.8, 0.2)
		tor.material = mat
		_ring.mesh = tor
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		map.add_child(_ring)
		var col := MeshInstance3D.new()  # (a soft column of light over it, seen from anywhere)
		var cyl := CylinderMesh.new()
		cyl.top_radius = HILL_R
		cyl.bottom_radius = HILL_R
		cyl.height = 6.0
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = Color(1.0, 0.85, 0.3, 0.12)
		glow.cull_mode = BaseMaterial3D.CULL_DISABLED
		cyl.material = glow
		col.mesh = cyl
		col.position = Vector3(0, 3.0, 0)
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.add_child(col)
	_ring.global_position = hills[hill] + Vector3.UP * 0.08


# --- paint party ------------------------------------------------------------------------
# A surface is a Vector4i: (kind, a, b, c)
#   GROUND_TOP   (x, z): a cell's top          GROUND_SIDE  (x, z, side): the side of cell (x, z) facing `side`
#   BLOCK_TOP / BLOCK_BOTTOM (block, x, z): one cell of a block's top / underside (MapBlocks)
#   BLOCK_SIDE   (block, along * 4 + side, band): a cell wide and a tile high of a block's edge     QBLOCK_BOTTOM (? block, 0, 0)
# side: 0 east (+x), 1 west, 2 south (+z), 3 north.
enum { GROUND_TOP, GROUND_SIDE, BLOCK_TOP, BLOCK_BOTTOM, BLOCK_SIDE, QBLOCK_BOTTOM }
const SIDES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]


func _painter(p: MapPlayer) -> int:
	if Session.teams_on() and Session.team_of(p.slot) > 0:
		return 100 + Session.team_of(p.slot)
	return p.slot


## Which block (not a one-way ledge: it has no sides or underside) is just past a wall `n` faces away from.
func _wall_block(at: Vector3, n: Vector3, feet: float) -> int:
	var past := at - Vector3(n.x, 0, n.z) * 0.6
	for i in blocks.rects.size():
		var r: Dictionary = blocks.rects[i]
		if str(r.kind) in ["ledge", "removed"]:
			continue
		if blocks.covers(i, past, 0.05) and at.y + 0.6 > float(r.y0) and feet < float(r.y1) - 0.05 and blocks.solid_at(i, past):
			return i
	return -1


func _ceiling_block(at: Vector3) -> int:
	for i in blocks.rects.size():
		var r: Dictionary = blocks.rects[i]
		if str(r.kind) in ["ledge", "removed"]:
			continue
		if blocks.covers(i, at) and at.y < float(r.y0) and float(r.y0) - at.y < 1.3 and blocks.solid_at(i, at):
			return i
	return -1


func _tick_paint() -> void:
	var md: MapData = map.map
	for p: MapPlayer in map.players:
		if p.out or p.bubble:
			continue
		var who := _painter(p)
		var at := p.global_position
		var feet := at.y - MapPlayer.FEET
		var c := md.cell_of(at)
		if p.grounded():
			var b := blocks.under(p)
			if b >= 0:
				_paint(Vector4i(BLOCK_TOP, b, c.x, c.y), who)
			else:
				_paint(Vector4i(GROUND_TOP, c.x, c.y, 0), who)
			if p.pound_impact_t >= MapPlayer.POUND_IMPACT_TIME - 0.0001:  # (the tick it lands: a splat round it)
				for dz in range(-1, 2):
					for dx in range(-1, 2):
						if b >= 0:
							if blocks.covers(b, at + Vector3(dx, 0, dz) * MapData.CELL) and blocks.solid_at(b, at + Vector3(dx, 0, dz) * MapData.CELL):
								_paint(Vector4i(BLOCK_TOP, b, c.x + dx, c.y + dz), who)
						else:
							_paint(Vector4i(GROUND_TOP, c.x + dx, c.y + dz, 0), who)
		if p.walled():
			var n := p.wall_n()
			var side := _side_of(n)  # (the wall faces back toward the player)
			var b := _wall_block(at, n, feet)
			if b >= 0:  # (a tile-high band of it, as the 2D walls paint a tile at a time)
				var along := c.x if side >= 2 else c.y
				var r: Dictionary = blocks.rects[b]
				var band := clampi(floori((at.y - float(r.y0)) / blocks.TILE), 0, maxi(ceili((float(r.y1) - float(r.y0)) / blocks.TILE) - 1, 0))
				_paint(Vector4i(BLOCK_SIDE, b, along * 4 + side, band), who)
			else:
				var wall := c - Vector2i(SIDES[side].x, SIDES[side].z)
				if md.in_bounds(wall.x, wall.y) and md.has_land(wall.x, wall.y) and md.cell_top(wall).y > feet + 0.2:
					_paint(Vector4i(GROUND_SIDE, wall.x, wall.y, side), who)
		if p.ceiled():
			var b := _ceiling_block(at)
			if b >= 0:
				_paint(Vector4i(BLOCK_BOTTOM, b, c.x, c.y), who)
			else:
				var qs: Array = map._blocks
				for i in qs.size():
					var bn: Node3D = qs[i].node
					if Vector2(bn.position.x - at.x, bn.position.z - at.z).length() < 0.8:
						_paint(Vector4i(QBLOCK_BOTTOM, i, 0, 0), who)
	if _paint_dirty:
		_paint_dirty = false
		var counts := {}
		for k: Vector4i in paint:
			counts[paint[k]] = int(counts.get(paint[k], 0)) + 1
		for p: MapPlayer in map.players:
			mg.scores[p.slot] = float(counts.get(_painter(p), 0))
		_draw_paint()


## Which side a wall's normal (pointing out of it, toward the player) is: 0 east, 1 west, 2 south, 3 north.
static func _side_of(n: Vector3) -> int:
	if absf(n.x) >= absf(n.z):
		return 0 if n.x > 0.0 else 1
	return 2 if n.z > 0.0 else 3


func _paint(k: Vector4i, who: int) -> void:
	var md: MapData = map.map
	match k.x:
		GROUND_TOP:
			if not md.in_bounds(k.y, k.z) or not md.has_land(k.y, k.z) or md.is_pool(k.y, k.z):
				return
	if int(paint.get(k, -1)) == who:
		return
	paint[k] = who
	_paint_dirty = true


func paint_color(who: int) -> Color:
	if who >= 100:
		return Session.team_color(who - 100)
	var p := _player(who)
	return Session.look_color(p.color if p != null else 0)


## Where a surface's colour is drawn: a unit square (PlaneMesh, facing up) moved, turned and sized onto it.
func _face_xform(k: Vector4i) -> Transform3D:
	var md: MapData = map.map
	var cell := MapData.CELL * 0.96
	match k.x:
		GROUND_TOP:
			var top := md.cell_top(Vector2i(k.y, k.z))
			if md.has_relief():  # (on the hills: tilted to its slope, its middle at the corners' mean)
				var q := md.corners(k.y, k.z)
				var ax := Vector3(cell, ((q[1] + q[2]) - (q[0] + q[3])) * 0.5 * MapData.STEP * 0.96, 0)
				var az := Vector3(0, ((q[3] + q[2]) - (q[0] + q[1])) * 0.5 * MapData.STEP * 0.96, cell)
				var up := az.cross(ax).normalized()
				top.y = (q[0] + q[1] + q[2] + q[3]) * 0.25 * MapData.STEP
				return Transform3D(Basis(ax, up, az), top + up * PAINT_LIFT)
			return Transform3D(Basis.IDENTITY.scaled(Vector3(cell, 1, cell)), top + Vector3.UP * PAINT_LIFT)
		GROUND_SIDE:
			var c := Vector2i(k.y, k.z)
			var dir: Vector3i = SIDES[k.w]
			var top := md.cell_top(c).y
			var low := md.cell_top(c + Vector2i(dir.x, dir.z)).y if md.has_land(c.x + dir.x, c.y + dir.z) else top - 3.0
			return _wall(Vector3((c.x + 0.5) * MapData.CELL, (top + low) * 0.5, (c.y + 0.5) * MapData.CELL) + Vector3(dir) * (MapData.CELL * 0.5 + PAINT_LIFT),
				Vector3(dir), cell, maxf(top - low, 0.2))
		BLOCK_TOP, BLOCK_BOTTOM:
			var r: Dictionary = blocks.rects[k.y]
			var y := float(r.y1) + PAINT_LIFT if k.x == BLOCK_TOP else float(r.y0) - PAINT_LIFT
			return Transform3D(Basis.IDENTITY.scaled(Vector3(cell, 1, cell)), Vector3((k.z + 0.5) * MapData.CELL, y, (k.w + 0.5) * MapData.CELL))
		BLOCK_SIDE:
			var r: Dictionary = blocks.rects[k.y]
			var side := k.z % 4
			var along := k.z / 4
			var dir := Vector3(SIDES[side])
			var full := float(r.y1) - float(r.y0)
			var h := minf(blocks.TILE, full)
			var low := float(r.y0) + minf(k.w * blocks.TILE, maxf(full - h, 0.0))
			var mid := Vector3((int(r.x) + int(r.w) * 0.5) * MapData.CELL, low + h * 0.5,
				(int(r.z) + int(r.d) * 0.5) * MapData.CELL)
			var at := Vector3((along + 0.5) * MapData.CELL, mid.y, mid.z) if side >= 2 else Vector3(mid.x, mid.y, (along + 0.5) * MapData.CELL)
			at += dir * ((int(r.w) if side < 2 else int(r.d)) * MapData.CELL * 0.5 + PAINT_LIFT)
			return _wall(at, dir, cell, h)
		QBLOCK_BOTTOM:
			var bn: Node3D = map._blocks[k.y].node
			return Transform3D(Basis.IDENTITY.scaled(Vector3(0.9, 1, 0.9)), bn.position + Vector3.DOWN * 0.49)
	return Transform3D()


## A square standing up at `at`, facing `dir`, `w` wide and `h` tall.
static func _wall(at: Vector3, dir: Vector3, w: float, h: float) -> Transform3D:
	var up := dir.normalized()
	var across := Vector3.UP.cross(up).normalized()
	return Transform3D(Basis(across * w, up, across.cross(up) * h), at)


func _draw_paint() -> void:
	if _paint_mm == null:
		return
	var mm := _paint_mm.multimesh
	mm.instance_count = paint.size()
	var i := 0
	for k: Vector4i in paint:
		mm.set_instance_transform(i, _face_xform(k))
		mm.set_instance_color(i, Color(paint_color(int(paint[k])), 0.8))
		i += 1


# --- out, last one standing ----------------------------------------------------------------

## `p` is out of this game (`back`: only till the next wave).
func _out(p: MapPlayer, back := false) -> void:
	if p.out:
		return
	if p.carrier != null or p.carried != null:
		MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
	_drop_ball(p, Vector3.ZERO)
	Vfx.spawn("poof", p.global_position)
	Sfx.play(&"boom" if mode != "waves" else &"hurt", p.global_position)
	p.out = true
	p.velocity = Vector3.ZERO
	if back:
		return
	if not mg.knocked_out.has(p.slot):
		mg.knocked_out.append(p.slot)
	map.hud.flash("%s is out!" % Session.tag_of(p.slot), 1.6, Hud.portrait(p.color, p.slot), Hud.BAD)


func _alive() -> Array[MapPlayer]:
	var out: Array[MapPlayer] = []
	for p: MapPlayer in map.players:
		if not p.out:
			out.append(p)
	return out


## Over when one's left (or none, playing alone): the survivors' time counts up meanwhile.
func _last_standing() -> bool:
	var left := _alive()
	if mode in ["crumble", "potato", "survival"]:
		for p in left:
			mg.scores[p.slot] = float(mg.scores.get(p.slot, 0.0)) + 1.0 / 60.0
	var n: int = map.players.size()
	if left.is_empty() or (n > 1 and left.size() <= 1):
		if mode == "dodgeball":
			for p in left:
				mg.scores[p.slot] = float(mg.scores.get(p.slot, 0.0)) + 3.0  # (the last one standing: a bonus)
		return true
	return false


func _start_mode() -> void:
	var md: MapData = map.map
	match mode:
		"crumble":
			pass  # (the blocks crumble: MapBlocks; a few more each second, _tick_crumble)
		"potato":
			_new_potato_round()
		"lava":
			_base_y = float(_shaft.get("floor", 0.0))
			lava_y = _base_y - blocks.TILE
			_gen_y = float(_shaft.get("built", _base_y))
			_lava_node = _plane(Color(1.0, 0.42, 0.08), Color(1.0, 0.35, 0.0), 0.95)
			_lava_node.position.y = lava_y
			if not mg.endless:
				_top_y = float(_shaft.get("top", INF))
		"survival":
			_water = _plane(Color(0.25, 0.55, 0.95), Color(0, 0, 0), 0.7)
			_water.visible = false
		"dodgeball":  # (as the 2D one: in a row across the middle of the court's floor, two tiles apart)
			var mid := Vector3((map.map as MapData).width * MapData.CELL * 0.5, _floor_y() + BALL_R, _middle().z)
			for i in Minigame.DODGE_BALLS:
				var at := mid + Vector3((i - (Minigame.DODGE_BALLS - 1) * 0.5) * 2.0, 0, 0)
				if open:  # (on the hills: on the ground where it is)
					at.y = md.surface_y(at) + BALL_R
				_add_ball(at)
		"rugby":
			_add_ball(_middle())
			for i in mini(hills.size(), 2):
				_zone_nodes.append(_zone(hills[i], Color(0.95, 0.3, 0.3) if i == _red_zone() else Color(0.35, 0.55, 1.0)))
			var k := [0, 0]
			for p: MapPlayer in map.players:  # each team on its own side to start
				var t := Minigame.team_of(p.slot)
				var side := _side_spawns(t)
				p.global_position = side[k[t] % side.size()]
				k[t] += 1
		"laser_tag":
			_arm_blasters()


func _middle() -> Vector3:
	var md: MapData = map.map
	var st := md.node("start")
	return md.cell_top(md.node_cell(st)) + Vector3.UP * 0.6 if not st.is_empty() else spawns[0]


## A big flat sheet over everything (the lava, the flood): presentation.
func _plane(col: Color, glow: Color, alpha: float) -> MeshInstance3D:
	var md: MapData = map.map
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(md.width, md.depth) * MapData.CELL + Vector2(60, 60)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(col, alpha)
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow != Color(0, 0, 0):
		mat.emission_enabled = true
		mat.emission = glow
	pm.material = mat
	mi.mesh = pm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(md.width * MapData.CELL * 0.5, 0.0, md.depth * MapData.CELL * 0.5)
	map.add_child(mi)
	return mi


# --- crumble tumble ------------------------------------------------------------------------

var _quake_t := Minigame.QUAKE_GRACE
var _quake_age := 0.0


func _tick_crumble(dt: float) -> void:
	_quake_age += dt
	_quake_t -= dt
	if _quake_t > 0.0:
		return
	_quake_t = maxf(Minigame.QUAKE_MIN, Minigame.QUAKE_EVERY - (_quake_age - Minigame.QUAKE_GRACE) * 0.02)
	var intact := blocks.intact()
	if not intact.is_empty():
		blocks.crack(intact[_pick(intact.size())])  # (one gives way on its own, faster and faster)


# --- hot potato ----------------------------------------------------------------------------

func _new_potato_round() -> void:
	var left := _alive()
	if left.is_empty():
		return
	mg.it = left[_pick(left.size())].slot
	mg.fuse = Minigame.FUSE_MIN + float(_pick(int(Minigame.FUSE_SPREAD * 10.0))) / 10.0
	mg.pass_cd = Minigame.PASS_COOLDOWN
	mg.passed_from = -1
	if map.hud != null:  # (the first round starts before the HUD's built: the rules say it then)
		map.hud.flash("%s has the bomb!" % Session.tag_of(mg.it), 1.4, Art.icon("bomber"), Hud.BAD)


func _tick_potato(dt: float) -> void:
	var h := _player(mg.it)
	if h == null or h.out:
		if _alive().size() > 1:
			_new_potato_round()
		_show_bomb(null)
		return
	mg.pass_cd = maxf(mg.pass_cd - dt, 0.0)
	mg.pass_back = maxf(mg.pass_back - dt, 0.0)
	var before := mg.fuse
	mg.fuse -= dt
	var every := clampf(mg.fuse / 8.0, 0.12, 0.8)
	if int(before / every) != int(mg.fuse / every):
		Sfx.play(&"beep", h.global_position, 1.0 + 0.6 * clampf(1.0 - mg.fuse / 6.0, 0.0, 1.0), false)
	if mg.fuse <= 0.0:
		map.shake(0.6)
		_out(h)
		if _alive().size() > 1:
			_new_potato_round()
		return
	if mg.pass_cd <= 0.0:
		for o in _alive():
			if o == h or (o.slot == mg.passed_from and mg.pass_back > 0.0):
				continue
			var d := o.global_position - h.global_position
			if Vector2(d.x, d.z).length() < POTATO_PASS and absf(d.y) < 1.0:
				mg.passed_from = mg.it
				mg.pass_back = Minigame.PASS_BACK
				mg.it = o.slot
				mg.pass_cd = Minigame.PASS_COOLDOWN
				Sfx.play(&"grab", o.global_position, 1.3)
				break
	_show_bomb(_player(mg.it))


func _show_bomb(h: MapPlayer) -> void:
	if _bomb == null:
		_bomb = Sprite3D.new()
		_bomb.texture = Art.icon("bomber")
		_bomb.pixel_size = 0.04
		_bomb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_bomb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_bomb.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		map.add_child(_bomb)
	_bomb.visible = h != null
	if h != null:
		var pulse := 1.0 + 0.15 * DetMath.sin(float(map.tick) * (0.2 + 0.6 * clampf(1.0 - mg.fuse / 8.0, 0.0, 1.0)))
		_bomb.scale = Vector3.ONE * pulse
		_bomb.global_position = h.global_position + Vector3.UP * 1.7
		_bomb.modulate = Color.RED if mg.fuse < 3.0 and map.tick % 10 < 5 else Color.WHITE


# --- the floor is lava ------------------------------------------------------------------------

var _shaft: Dictionary = {}      # lava: the tower's shaft {x0, x1 (cells), z0, z1, floor, built (y of its last row)}
var _gen_y := 0.0               # lava: the highest ledge row built so far (world y)
var _gen_n := 0                 # ...how many rows (harder as it goes)
var _rows: Array = []           # ...[y, block indices, item boxes] per built row (taken away far under the lava)
var _row_items: Array = []      # ...the item boxes of the row being built


func _tick_lava(dt: float) -> void:
	var before := lava_t
	lava_t += dt
	mg.lava_t = lava_t
	if before < Minigame.LAVA_GRACE and lava_t >= Minigame.LAVA_GRACE:
		map.hud.flash("THE LAVA IS RISING!", 1.6, null, Hud.BAD)
		Sfx.play(&"roar", null, 1.5)
		map.shake(0.5)
	if lava_t > Minigame.LAVA_GRACE:
		lava_y += _lava_speed() * dt
	mg.lava_y = lava_y
	if _lava_node != null:
		_lava_node.position.y = lava_y
	if mg.endless:
		_tick_tower()
	for p in _alive():
		var feet := p.global_position.y - MapPlayer.FEET
		mg.scores[p.slot] = maxf(float(mg.scores.get(p.slot, 0.0)), floorf((feet - _base_y) / blocks.TILE))  # how high (tiles)
		if feet < lava_y - 0.05:
			_out(p)
		elif not mg.endless and p.grounded() and feet >= _top_y - 0.1:
			mg.scores[p.slot] = 1000.0
			map.hud.flash("%s reached the top!" % Session.tag_of(p.slot), 2.0, Hud.portrait(p.color, p.slot), Hud.GOOD)
			over = true
			return


## As the 2D one (Minigame._lava_speed), in world units: faster and faster, and a rush when it's fallen
## far behind the lowest climber.
func _lava_speed() -> float:
	var s := MapPlayer.MAP_SCALE
	var t := lava_t - Minigame.LAVA_GRACE
	if not mg.endless:
		return minf(Minigame.LAVA_RISE + Minigame.LAVA_RISE_ACCEL * t, Minigame.LAVA_RISE_MAX) * s
	var v := minf(Minigame.LAVA_RISE + Minigame.LAVA_ENDLESS_ACCEL * t, Minigame.LAVA_ENDLESS_MAX) * s
	var lowest := INF
	for p in _alive():
		lowest = minf(lowest, p.global_position.y - MapPlayer.FEET)
	if lowest < INF:
		var gap := lowest - lava_y - Minigame.LAVA_CATCH_GAP * blocks.TILE
		if gap > 0.0:
			v += gap * Minigame.LAVA_CATCH_RATE
	return v


## The tower built well above the highest climber, a ledge row every three tiles (as Minigame._grow_tower),
## and what's long gone under the lava taken away.
func _tick_tower() -> void:
	var top := -INF
	for p in _alive():
		top = maxf(top, p.global_position.y)
	while _gen_y < top + Minigame.LAVA_LOOKAHEAD * blocks.TILE:
		_gen_y += 3.0 * blocks.TILE
		_rows.append([_gen_y, _ledge_row(_gen_y), _row_items])
		_row_items = []
	while not _rows.is_empty() and float(_rows[0][0]) < lava_y - Minigame.LAVA_CLEAR * blocks.TILE:
		for i: int in _rows[0][1]:
			blocks.remove(i)
		for th: Dictionary in _rows[0][2]:
			map.things.remove(th)
		_rows.pop_front()


## One ledge row at height `y` (its top): a ledge in each third of the shaft, narrower and more often
## crumbling the higher it goes, now and then a bounce block - the 2D tower's rule, two tiles a cell -
## and the shaft's walls beside it.
func _ledge_row(y: float) -> Array:
	var x0 := int(_shaft.get("x0", 1))
	var x1 := int(_shaft.get("x1", 14))     # (inclusive)
	var z0 := int(_shaft.get("z0", 1))
	var z1 := int(_shaft.get("z1", 5))
	var t := blocks.TILE
	var made := []
	var hard := clampf(_gen_n / 120.0, 0.0, 1.0)
	_gen_n += 1
	var inner := x1 - x0 + 1
	for k in 3:
		var s0 := x0 + k * inner / 3
		var s1 := x0 + (k + 1) * inner / 3
		var lw := clampi(3 - int(hard * 1.5) - _pick(2), 2, s1 - s0)
		var x := s0 + _pick(s1 - s0 - lw + 1)
		var crumble := _pick(100) < int(10.0 + 30.0 * hard)
		made.append(blocks.add(x, z0, lw, z1 - z0 + 1, y - (t if crumble else 0.35), y, "crumble" if crumble else "ledge"))
		if not crumble and _pick(100) < 7:
			made.append(blocks.add(x + lw / 2, z0 + (z1 - z0) / 2, 1, 1, y, y + t, "bounce"))
		elif not crumble and _pick(100) < 6:  # (an item box over the ledge, as the 2D tower's)
			_row_items.append(_item_box(Vector3((x + lw / 2 + 0.5) * MapData.CELL, y + t * 0.5 - 0.65, (z0 + z1 + 1) * 0.5 * MapData.CELL)))
	for wx in [x0 - 1, x1 + 1]:  # (the walls, a row's height at a time)
		made.append(blocks.add(wx, z0 - 1, 1, z1 - z0 + 3, y - 3.0 * t, y, "solid"))
	for wz in [z0 - 1, z1 + 1]:
		made.append(blocks.add(x0, wz, inner, 1, y - 3.0 * t, y + t, "glass"))
	return made


## A Battle item box (MapThings "item_box") at `top` (its sprite floats 0.65 over that).
func _item_box(top: Vector3) -> Dictionary:
	var sp := Sprite3D.new()
	sp.name = "MapEntity_item_box"
	sp.texture = Art.icon("item_box")
	sp.pixel_size = MapEnemies.PIXEL
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.position = top + Vector3(0, 0.65, 0)
	map.add_child(sp)
	return map.things.add("item_box", top, sp, {})


# --- last one standing ---------------------------------------------------------------------------

enum { STRIKE, BOLT, BOULDER, LASER, FLOOD }
const PX := MapPlayer.MAP_SCALE   # a 2D pixel in world units (heights, sizes); across, a tile is a unit
var _surv_t := 0.0
var _last_disaster := -1


## The 2D game's disasters (Minigame._start_disaster), across the whole depth of the arena so they hit
## the same way: meteor showers and lightning straight down through everything (a column), a flood up
## over the low ground, a boulder rolling along the floor (jump it), and a laser right across at the
## height of someone standing on one of the surfaces.
func _tick_survival(dt: float) -> void:
	_surv_t += dt
	_rain_t -= dt
	if _rain_t <= 0.0:
		_rain_t = maxf(Minigame.DISASTER_GAP_MIN, Minigame.DISASTER_GAP - _surv_t * 0.05)
		_new_disaster()
		if _surv_t > Minigame.DOUBLE_AFTER and _pick(3) == 0:
			_new_disaster()
	for i in range(hazards.size() - 1, -1, -1):
		var h: Dictionary = hazards[i]
		if float(h.warn) > 0.0:
			h.warn = maxf(float(h.warn) - dt, 0.0)
			if float(h.warn) == 0.0:
				_disaster_fires(h)
			_show_hazard(h)
			continue
		h.act = float(h.act) - dt
		_hazard_step(h, dt)
		for p in _alive():
			if p.invuln <= 0.0 and _hazard_hits(h, p):
				_out(p)
		_show_hazard(h)
		if float(h.act) <= 0.0:
			_free_hazard(h)
			hazards.remove_at(i)


func _floor_y() -> float:
	return float(_game.get("floor", _middle().y - 0.6))


## The arena's x from wall to wall (inside them).
func _span_x() -> Vector2:
	var md: MapData = map.map
	return Vector2(MapData.CELL, (md.width - 1) * MapData.CELL)


func _new_disaster() -> void:
	var kinds: Array[int] = []
	for k in [STRIKE, BOLT, FLOOD, BOULDER, LASER]:
		if k == _last_disaster or (k == FLOOD and hazards.any(func(h: Dictionary) -> bool: return int(h.kind) == FLOOD)):
			continue
		kinds.append(k)
	var kind: int = kinds[_pick(kinds.size())]
	_last_disaster = kind
	if open:
		_new_open_disaster(kind)
		return
	var ar := _span_x()
	var hard := clampf(_surv_t / 90.0, 0.0, 1.0)
	var floor_y := _floor_y()
	match kind:
		STRIKE:
			for i in 3 + _pick(2) + int(hard * 2.0):
				var x := ar.x + 1.0 + float(_pick(int((ar.y - ar.x - 2.0) * 10.0))) / 10.0
				hazards.append({"kind": STRIKE, "warn": 1.3 + i * 0.45, "act": 0.3, "x": x, "half": 70.0 / 64.0})
			map.hud.flash("METEOR SHOWER!", 1.4, null, Hud.BAD)
		BOLT:
			var n := 3 + int(hard * 3.0)
			for i in n:
				var x := ar.x + (i + 0.2 + 0.6 * _pick(100) / 100.0) * (ar.y - ar.x) / n
				hazards.append({"kind": BOLT, "warn": 0.95, "act": 0.18, "x": x, "half": 36.0 / 64.0})
			map.hud.flash("LIGHTNING!", 1.2, null, Hud.BAD)
		FLOOD:
			hazards.append({"kind": FLOOD, "warn": 2.4, "act": Minigame.FLOOD_RISE * 2.0 + Minigame.FLOOD_HOLD,
				"top": floor_y + 3.5 * blocks.TILE, "t": 0.0, "y": floor_y - blocks.TILE})
			map.hud.flash("FLOOD! Get up high!", 2.0, null, Hud.BAD)
		BOULDER:
			var dir := 1.0 if _pick(2) == 0 else -1.0
			var r := Minigame.BOULDER_R * PX
			hazards.append({"kind": BOULDER, "warn": 1.5, "act": 99.0, "dir": dir, "r": r,
				"x": ar.x - r if dir > 0.0 else ar.y + r})
			map.hud.flash("BOULDER! Jump it!", 1.4, null, Hud.BAD)
		LASER:
			var rows: Array[float] = [floor_y]
			for r: Dictionary in blocks.rects:  # (the tops someone could be standing on)
				if str(r.kind) in ["solid", "ledge", "crumble", "bounce"] and int(r.w) < (map.map as MapData).width - 2 and int(r.x) > 0:
					if not rows.has(float(r.y1)):
						rows.append(float(r.y1))
			var top: float = rows[0] if _pick(2) == 0 else rows[_pick(rows.size())]
			hazards.append({"kind": LASER, "warn": 1.25, "act": 0.45, "y": top + 40.0 * PX})
			map.hud.flash("LASER! Jump or drop!", 1.3, null, Hud.BAD)
	Sfx.play(&"alarm", null, 1.0 + 0.05 * kind)


## An open arena's disasters, all over its island: meteors and lightning come down on spots (a warning ring
## on the ground first), the flood rises up over the low ground, a boulder rolls right across the hills (jump
## it), and the laser sweeps across at the height someone's standing at.
func _new_open_disaster(kind: int) -> void:
	var md: MapData = map.map
	var hard := clampf(_surv_t / 90.0, 0.0, 1.0)
	var floor_y := _floor_y()
	match kind:
		STRIKE:
			for i in 4 + _pick(3) + int(hard * 4.0):
				var at := _land_spot()
				hazards.append({"kind": STRIKE, "warn": 1.3 + i * 0.35, "act": 0.3, "x": at.x, "z": at.z, "half": 1.4})
			map.hud.flash("METEOR SHOWER!", 1.4, null, Hud.BAD)
		BOLT:
			var alive := _alive()
			for i in 3 + int(hard * 4.0):
				var at := _land_spot()
				if i < alive.size() and _pick(2) == 0:  # (some right where someone's standing: move!)
					at = alive[_pick(alive.size())].global_position
				hazards.append({"kind": BOLT, "warn": 0.95, "act": 0.18, "x": at.x, "z": at.z, "half": 0.85})
			map.hud.flash("LIGHTNING!", 1.2, null, Hud.BAD)
		FLOOD:
			hazards.append({"kind": FLOOD, "warn": 2.4, "act": Minigame.FLOOD_RISE * 2.0 + Minigame.FLOOD_HOLD,
				"top": floor_y + 2.6 * blocks.TILE, "t": 0.0, "y": floor_y - blocks.TILE})
			map.hud.flash("FLOOD! Get up high!", 2.0, null, Hud.BAD)
		BOULDER:
			var a := TAU * _pick(16) / 16.0
			var dir := DetMath.yaw(Vector3(0, 0, -1), a)
			var mid := Vector3(md.width * MapData.CELL * 0.5, 0, md.depth * MapData.CELL * 0.5)
			var reach := Vector2(md.width, md.depth).length() * MapData.CELL * 0.5
			var side := DetMath.yaw(dir, PI * 0.5) * (float(_pick(9)) - 4.0) * 1.2  # (not always through the middle)
			var from := mid - dir * reach + side
			hazards.append({"kind": BOULDER, "warn": 1.5, "act": 99.0, "r": Minigame.BOULDER_R * PX * 1.4,
				"x": from.x, "z": from.z, "dx": dir.x, "dz": dir.z, "left": reach * 2.0})
			map.hud.flash("BOULDER! Jump it!", 1.4, null, Hud.BAD)
		LASER:
			var alive := _alive()
			var feet := floor_y
			if not alive.is_empty():
				feet = alive[_pick(alive.size())].global_position.y - MapPlayer.FEET
			hazards.append({"kind": LASER, "warn": 1.25, "act": 0.45, "y": feet + 40.0 * PX})
			map.hud.flash("LASER! Jump or drop!", 1.3, null, Hud.BAD)
	Sfx.play(&"alarm", null, 1.0 + 0.05 * kind)


## (open: a random spot on the island's land, its ground's top)
func _land_spot() -> Vector3:
	var md: MapData = map.map
	if _land.is_empty():
		return _middle()
	var c := _land[_pick(_land.size())]
	return md.cell_top(c)


## Where a hazard is in the world, for its sounds and its pictures (open: its own spot; else the arena's depth).
func _hazard_at(h: Dictionary) -> Vector3:
	var z := float(h.z) if h.has("z") else _middle().z
	var at := Vector3(float(h.x), _floor_y(), z)
	if open:
		at.y = (map.map as MapData).surface_y(at)
	return at


func _disaster_fires(h: Dictionary) -> void:
	match int(h.kind):
		STRIKE:
			Sfx.play(&"boom", _hazard_at(h), 0.9)
			map.shake(0.4)
		BOLT:
			Sfx.play(&"zap", _hazard_at(h))
			map.shake(0.25)
		BOULDER:
			Sfx.play(&"roar", null, 0.7)
		LASER:
			Sfx.play(&"beam_out", null, 0.8)
		FLOOD:
			Sfx.play(&"bubble_swoosh", null, 0.6)


func _hazard_step(h: Dictionary, dt: float) -> void:
	match int(h.kind):
		FLOOD:
			h.t = float(h.t) + dt
			var k := float(h.t)
			var up := clampf(k / Minigame.FLOOD_RISE, 0.0, 1.0)
			var down := clampf((k - Minigame.FLOOD_RISE - Minigame.FLOOD_HOLD) / Minigame.FLOOD_RISE, 0.0, 1.0)
			h.y = lerpf(_floor_y() - blocks.TILE, float(h.top), up * (1.0 - down))
			_flood_y = float(h.y)
		BOULDER:
			if h.has("dx"):  # (open: on across the hills, till it's gone off the far side)
				var go := Minigame.BOULDER_SPEED * PX * dt
				h.x = float(h.x) + float(h.dx) * go
				h.z = float(h.z) + float(h.dz) * go
				h.left = float(h.left) - go
				if float(h.left) <= 0.0:
					h.act = 0.0
				return
			h.x = float(h.x) + float(h.dir) * Minigame.BOULDER_SPEED * PX * dt
			var ar := _span_x()
			if float(h.x) < ar.x - float(h.r) * 2.0 or float(h.x) > ar.y + float(h.r) * 2.0:
				h.act = 0.0


func _hazard_hits(h: Dictionary, p: MapPlayer) -> bool:
	var me := p.global_position
	var feet := me.y - MapPlayer.FEET
	match int(h.kind):
		STRIKE, BOLT:  # (straight down through everything: no roof saves you)
			if h.has("z"):  # (open: a round spot)
				return Vector2(me.x - float(h.x), me.z - float(h.z)).length() < float(h.half) + 0.3
			return absf(me.x - float(h.x)) < float(h.half) + 0.3
		FLOOD:
			return feet < float(h.y) - 0.07
		BOULDER:  # (a log of a boulder, the arena's depth: along the floor)
			if h.has("dx"):  # (open: a ball rolling over the hills: past it if you're over its top)
				var at := _hazard_at(h) + Vector3.UP * float(h.r)
				var flat := Vector2(me.x - at.x, me.z - at.z).length()
				return flat < float(h.r) + 0.25 and feet < at.y + float(h.r) - 0.15
			var c := Vector2(float(h.x), _floor_y() + float(h.r))
			var near := Vector2(clampf(c.x, me.x - 0.3, me.x + 0.3), clampf(c.y, feet, feet + 1.1))
			return near.distance_to(c) < float(h.r) - 0.1
		LASER:
			return feet < float(h.y) + Minigame.LASER_H * PX * 0.5 and feet + 1.1 > float(h.y) - Minigame.LASER_H * PX * 0.5
	return false


## Presentation: a flashing column where it'll land, then the strike; the boulder; the laser's sight,
## then the beam; the water.
func _show_hazard(h: Dictionary) -> void:
	var warn := float(h.warn) > 0.0
	var md: MapData = map.map
	var depth := md.depth * MapData.CELL
	var mid_z := depth * 0.5
	var high := 40.0
	if open and int(h.kind) in [STRIKE, BOLT, BOULDER]:
		_show_open_hazard(h, warn)
		return
	match int(h.kind):
		STRIKE, BOLT:
			if not h.has("col"):
				h.col = _sheet(Vector3(float(h.half) * 2.0, high, depth), Color(1.0, 0.2, 0.15, 0.22))
				(h.col as Node3D).global_position = Vector3(float(h.x), _floor_y() + high * 0.5 - 2.0, mid_z)
			(h.col as Node3D).visible = warn and map.tick % 8 < 5
			if not warn and not h.has("fx"):
				var fx := _sheet(Vector3(float(h.half) * 2.0, high, depth * 0.9),
					Color(1.0, 0.95, 0.5, 0.95) if int(h.kind) == BOLT else Color(1.0, 0.5, 0.15, 0.95))
				fx.global_position = (h.col as Node3D).global_position
				h.fx = fx
				Vfx.spawn("poof", Vector3(float(h.x), _floor_y(), mid_z))
		BOULDER:
			if not h.has("ball"):
				var ball := MeshInstance3D.new()
				var cyl := CylinderMesh.new()
				cyl.top_radius = float(h.r)
				cyl.bottom_radius = float(h.r)
				cyl.height = depth - MapData.CELL * 2.0
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.45, 0.38, 0.32)
				m.roughness = 1.0
				cyl.material = m
				ball.mesh = cyl
				map.add_child(ball)
				ball.rotation = Vector3(PI * 0.5, 0, 0)
				h.ball = ball
			var ball: Node3D = h.ball
			ball.visible = not warn or map.tick % 8 < 4
			ball.global_position = Vector3(float(h.x), _floor_y() + float(h.r), mid_z)
			if not warn:
				ball.rotate_z(-float(h.dir) * Minigame.BOULDER_SPEED * PX / 60.0 / float(h.r))
		LASER:
			if not h.has("beam"):
				h.beam = _sheet(Vector3(md.width * MapData.CELL, Minigame.LASER_H * PX, depth), Color(1.0, 0.15, 0.25, 0.85))
				(h.beam as Node3D).global_position = Vector3(md.width * MapData.CELL * 0.5, float(h.y), mid_z)
			var beam: MeshInstance3D = h.beam
			beam.visible = not warn or map.tick % 6 < 2
			beam.scale = Vector3(1, 0.25 if warn else 1.0, 1)
		FLOOD:
			if _water != null:
				_water.visible = not warn
				_water.position.y = float(h.y)


## (open: a warning ring on the ground and a faint column over it, then the strike down it; the boulder, a ball)
func _show_open_hazard(h: Dictionary, warn: bool) -> void:
	var at := _hazard_at(h)
	match int(h.kind):
		STRIKE, BOLT:
			var r := float(h.half)
			if not h.has("col"):
				h.ring = _disc(r, Color(1.0, 0.2, 0.15, 0.5))
				map.add_child(h.ring)
				(h.ring as Node3D).global_position = at + Vector3.UP * 0.08
				h.col = _column(r, 30.0, Color(1.0, 0.2, 0.15, 0.16))
				(h.col as Node3D).global_position = at + Vector3.UP * 15.0
			var blink: bool = map.tick % 8 < 5
			(h.col as Node3D).visible = warn and blink
			(h.ring as Node3D).visible = warn
			if not warn and not h.has("fx"):
				var fx := _column(r, 30.0, Color(1.0, 0.95, 0.5, 0.95) if int(h.kind) == BOLT else Color(1.0, 0.5, 0.15, 0.95))
				fx.global_position = at + Vector3.UP * 15.0
				h.fx = fx
				Vfx.spawn("poof", at)
		BOULDER:
			var r := float(h.r)
			if not h.has("ball"):
				var ball := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = r
				sm.height = r * 2.0
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(0.45, 0.38, 0.32)
				m.roughness = 1.0
				sm.material = m
				ball.mesh = sm
				map.add_child(ball)
				h.ball = ball
			var ball: Node3D = h.ball
			ball.visible = not warn or map.tick % 8 < 4
			ball.global_position = at + Vector3.UP * r
			if not warn:
				ball.rotate(Vector3(float(h.dz), 0, -float(h.dx)).normalized(), Minigame.BOULDER_SPEED * PX / 60.0 / r)


func _column(r: float, high: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = high
	cyl.radial_segments = 20
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	cyl.material = m
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map.add_child(mi)
	return mi


func _sheet(size: Vector3, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	bm.material = m
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	map.add_child(mi)
	return mi


func _free_hazard(h: Dictionary) -> void:
	for key in ["col", "fx", "ball", "beam", "ring"]:
		if h.has(key) and is_instance_valid(h[key]):
			(h[key] as Node).queue_free()
	if int(h.kind) == FLOOD:
		_flood_y = -INF
		if _water != null:
			_water.visible = false


func _disc(r: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r
	cyl.bottom_radius = r
	cyl.height = 0.05
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	cyl.material = m
	mi.mesh = cyl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- balls: dodgeball and rugby -----------------------------------------------------------------

func _add_ball(at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = BALL_R
	sm.height = BALL_R * 2.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.3, 0.25) if mode == "dodgeball" else Color(0.75, 0.5, 0.25)
	sm.material = m
	mi.mesh = sm
	map.add_child(mi)
	balls.append({"at": at, "vel": Vector3.ZERO, "holder": -1, "thrower": -1, "live": false, "node": mi, "home": at})


func _held_by(slot: int) -> Dictionary:
	for b in balls:
		if int(b.holder) == slot:
			return b
	return {}


## Grab in a ball game: throw (or pass) the ball you hold, or pick up a loose one close by. True: it was
## about a ball (WorldMap: not a grab of a friend).
func on_grab(p: MapPlayer) -> bool:
	if not mode in ["dodgeball", "rugby"] or p.out:
		return false
	var b := _held_by(p.slot)
	if not b.is_empty():
		_throw(p, b)
		return true
	if mode == "rugby" and p.invuln > 0.0:
		return false  # (just tackled: not straight back on the ball)
	for ball in balls:
		if int(ball.holder) < 0 and not bool(ball.live) and (ball.at as Vector3).distance_to(p.global_position) < PICK_REACH:
			ball.holder = p.slot
			ball.vel = Vector3.ZERO
			Sfx.play(&"grab", p.global_position)
			return true
	return false


func _throw(p: MapPlayer, b: Dictionary) -> void:
	var fwd := Vector3(p.face_dir.x, 0.0, p.face_dir.z)
	fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.RIGHT
	var vel := fwd * THROW_SPEED + Vector3.UP * 1.0  # (straight at them, as the 2D throw: chest high)
	var from := p.global_position + Vector3.UP * 0.2 + fwd * 0.5
	if mode == "rugby":  # a pass: to the nearest teammate ahead, lobbed
		var mate: MapPlayer = null
		var ahead := 1.0 if Minigame.team_of(p.slot) == 0 else -1.0
		for q in _alive():
			if q == p or Minigame.team_of(q.slot) != Minigame.team_of(p.slot):
				continue
			var d := q.global_position - p.global_position
			if d.x * ahead > -1.0 and d.length() < 14.0 and (mate == null or d.length() < (mate.global_position - p.global_position).length()):
				mate = q
		if mate != null:
			var to := mate.global_position + Vector3.UP * 0.5 - p.global_position
			var flight := clampf(to.length() / 11.0, 0.35, 1.0)
			vel = Vector3(to.x / flight, to.y / flight + 0.5 * BALL_GRAVITY * flight, to.z / flight)
		else:
			vel = Vector3(ahead * 9.0, 6.0, fwd.z * 4.0)
		from = p.global_position + Vector3.UP * 0.9 + fwd * 0.5  # (a pass: up over everyone's heads)
	b.holder = -1
	b.thrower = p.slot
	b.live = true
	b.at = from
	b.vel = vel
	Sfx.play(&"throw", p.global_position)


func _drop_ball(p: MapPlayer, push: Vector3) -> void:
	var b := _held_by(p.slot)
	if b.is_empty():
		return
	b.holder = -1
	b.live = false
	b.thrower = -1
	b.at = p.global_position + Vector3.UP * 0.6
	b.vel = push + Vector3.UP * 5.0


func _tick_balls(dt: float) -> void:
	var md: MapData = map.map
	for b in balls:
		var node: Node3D = b.node
		if int(b.holder) >= 0:
			var h := _player(int(b.holder))
			if h == null or h.out:
				b.holder = -1
			else:
				b.at = h.global_position + Vector3.UP * 1.25
				node.global_position = b.at
				continue
		var v: Vector3 = b.vel
		v.y -= BALL_GRAVITY * dt
		var at: Vector3 = (b.at as Vector3) + v * dt
		var c := md.cell_of(at)
		var ground := md.cell_top(c).y if md.has_land(c.x, c.y) else -50.0
		if open and md.has_land(c.x, c.y):  # (on the hills: the slope's height right where it is)
			ground = md.surface_y(at)
		var was := md.cell_of(b.at)
		var lip := 0.35 if open else 0.0  # (open: rolling up a slope isn't a wall; a cliff is)
		if md.has_land(c.x, c.y) and c != was and ground > (b.at as Vector3).y - BALL_R + lip:  # (a wall: back off it)
			if c.x != was.x:
				v.x = -v.x * 0.6
			if c.y != was.y:
				v.z = -v.z * 0.6
			at = b.at
			b.live = false
		elif at.y - BALL_R < ground:
			at.y = ground + BALL_R
			if v.y < -2.0:
				v.y = -v.y * 0.45
				b.live = false  # (it's hit the ground: no longer a throw)
			else:
				v.y = 0.0
			v.x *= 0.92
			v.z *= 0.92
		if at.y < -6.0:  # (into the sea: back in the middle)
			at = b.home
			v = Vector3.ZERO
			b.live = false
		b.at = at
		b.vel = v
		node.global_position = at
		if bool(b.live):
			for q in _alive():
				if q.slot == int(b.thrower) or q.invuln > 0.0:
					continue
				if q.global_position.distance_to(at) < BALL_HIT + 0.3:
					_ball_reaches(b, q)
					break


## A thrown ball reached `q`: dodgeball, a catch (holding Grab) or a hit; rugby, whoever it reaches has it.
func _ball_reaches(b: Dictionary, q: MapPlayer) -> void:
	var thrower := int(b.thrower)
	b.live = false
	if mode == "rugby" or (q.input.is_held(InputFrame.GRAB) and _held_by(q.slot).is_empty()):
		b.holder = q.slot
		b.vel = Vector3.ZERO
		Sfx.play(&"grab", q.global_position, 1.3)
		if mode == "dodgeball":
			mg.scores[q.slot] = float(mg.scores.get(q.slot, 0.0)) + 1.0  # (a catch: the point's theirs)
		return
	if thrower >= 0:
		mg.scores[thrower] = float(mg.scores.get(thrower, 0.0)) + 1.0
	mg.hearts[q.slot] = int(mg.hearts.get(q.slot, Minigame.DODGE_HEARTS)) - 1
	var away := Vector3((b.vel as Vector3).x, 0, (b.vel as Vector3).z)
	q._bonk(away.normalized() if away.length_squared() > 0.01 else Vector3.BACK)
	q.invuln = 1.0
	b.vel = -(b.vel as Vector3) * 0.25 + Vector3.UP * 3.0
	Sfx.play(&"hurt", q.global_position)
	if int(mg.hearts[q.slot]) <= 0:
		_out(q)


func _tick_dodgeball() -> void:
	pass  # (the balls do it all: _tick_balls; the last one standing ends it)


## Rugby: red defends the west end zone and scores in the east one.
func _red_zone() -> int:
	if hills.size() < 2:
		return 0
	return 0 if hills[0].x < hills[1].x else 1


func _side_spawns(team: int) -> Array[Vector3]:
	var mid := _middle()
	var out: Array[Vector3] = []
	for s in spawns:
		if (s.x < mid.x) == (team == 0):
			out.append(s)
	return out if not out.is_empty() else spawns


func _zone(at: Vector3, col: Color) -> MeshInstance3D:
	var d := _disc(ZONE_R, Color(col, 0.35))
	map.add_child(d)
	d.global_position = at + Vector3.UP * 0.07
	return d


func _tick_rugby() -> void:
	if hills.size() < 2:
		return
	for b in balls:
		var c := _player(int(b.holder))
		if c == null:
			continue
		var team := Minigame.team_of(c.slot)
		var goal := hills[1 - _red_zone()] if team == 0 else hills[_red_zone()]
		if Vector2(c.global_position.x - goal.x, c.global_position.z - goal.z).length() < ZONE_R:
			_try(c.slot)
			return
		if c.invuln <= 0.0:
			for o in _alive():
				if Minigame.team_of(o.slot) == team:
					continue
				if o.global_position.distance_to(c.global_position) < TACKLE:
					var away := c.global_position - o.global_position
					away.y = 0.0
					_drop_ball(c, away.normalized() * 3.0 if away.length_squared() > 0.01 else Vector3.ZERO)
					c.invuln = 1.0
					Sfx.play(&"kick", c.global_position)
					break


func _try(slot: int) -> void:
	var team := Minigame.team_of(slot)
	mg.team_score[team] += 1
	for p: MapPlayer in map.players:
		mg.scores[p.slot] = float(mg.team_score[Minigame.team_of(p.slot)])
	map.hud.flash("TRY! %s team scores!  (Red %d - Blue %d)" % [["Red", "Blue"][team], mg.team_score[0], mg.team_score[1]],
		2.0, null, Color(1.0, 0.4, 0.4) if team == 0 else Color(0.4, 0.6, 1.0))
	Sfx.play(&"cheer")
	var their_side := 1.0 if team == 0 else -1.0
	for b in balls:
		b.holder = -1
		b.live = false
		b.vel = Vector3.ZERO
		b.at = _middle() + Vector3(their_side * 2.5, 0.4, 0)
	var k := [0, 0]
	for p: MapPlayer in map.players:
		var t := Minigame.team_of(p.slot)
		var side := _side_spawns(t)
		if p.carrier != null or p.carried != null:
			MapStacking.dismount(p.carried if p.carried != null else p, Vector3.ZERO)
		p.global_position = side[k[t] % side.size()]
		p.velocity = Vector3.ZERO
		k[t] += 1


# --- gladiator waves ---------------------------------------------------------------------------

func _tick_waves(dt: float) -> void:
	if mg.wave_t > 0.0 or mg.wave == 0:
		if mg.wave == 0 and mg.wave_t <= 0.0:
			mg.wave_t = Minigame.WAVE_BREAK
		mg.wave_t -= dt
		if mg.wave_t <= 0.0:
			if mg.wave >= Minigame.WAVES:
				over = true
				return
			_start_wave()
		return
	var still: Array = []
	for f: MapEnemies.Foe in wave_left:
		if f.alive:
			still.append(f)
			continue
		var by: MapPlayer = null  # (beaten: a point for whoever's nearest)
		for q in _alive():
			if by == null or q.global_position.distance_to(f.at) < by.global_position.distance_to(f.at):
				by = q
		if by != null:
			mg.scores[by.slot] = float(mg.scores.get(by.slot, 0.0)) + 1.0
	wave_left = still
	_chase_t -= dt
	if _chase_t <= 0.0:
		_chase_t = WAVE_CHASE
		for f: MapEnemies.Foe in wave_left:
			var near: MapPlayer = null
			for q in _alive():
				if near == null or q.global_position.distance_to(f.at) < near.global_position.distance_to(f.at):
					near = q
			if near != null:
				var to := Vector3(near.global_position.x - f.at.x, 0, near.global_position.z - f.at.z)
				if to.length() > 0.2:
					f.dir = to.normalized()
					f.axis = f.dir
	if wave_left.is_empty():
		for p in _alive():
			mg.scores[p.slot] = float(mg.scores.get(p.slot, 0.0)) + 2.0  # (still standing at the end of a wave)
		map.hud.flash("Wave %d cleared!" % mg.wave, 1.4, null, Hud.GOOD)
		Sfx.play(&"cheer")
		mg.wave_t = Minigame.WAVE_BREAK
		for p: MapPlayer in map.players:  # (the ones knocked out: back for the next wave)
			if p.out:
				p.out = false
				_respawn(p)
	elif _alive().is_empty():
		over = true


func _start_wave() -> void:
	mg.wave += 1
	var n := 2 + mg.wave + mg.wave / 3
	var kinds: Array[String] = []
	for k: Array in Minigame.WAVE_POOL:
		if int(k[1]) <= mg.wave and MapEnemies.is_enemy(str(k[0])):
			kinds.append(str(k[0]))
	if kinds.is_empty():
		kinds.append("walker")
	var from: Array[Vector3] = gates if not gates.is_empty() else spawns
	for i in n:
		var pick := posmod(mg.wave * 7919 + i * 104729 + i * i * 31, kinds.size() + 2)
		var kind: String = kinds[kinds.size() - 1] if pick >= kinds.size() else kinds[pick]
		var at := from[i % from.size()] + DetMath.yaw(Vector3(0.8 * float(i / from.size()), 0, 0), float(i))
		var f: MapEnemies.Foe = map.enemies.summon(kind, at, null)
		if f != null:
			wave_left.append(f)
	map.hud.flash("Wave %d!" % mg.wave, 1.4, null, Hud.BAD)
	Sfx.play(&"roar", null, 1.1)


# --- laser tag -----------------------------------------------------------------------------------

## Everyone has a Blaster, always (it's never lost: hits only knock you back).
func _arm_blasters() -> void:
	for p: MapPlayer in map.players:
		var held: Array = Session.map_powers.get(p.slot, [])
		if not held.has("blaster"):
			held.append("blaster")
			Session.map_powers[p.slot] = held


## A shot (MapWeapons) at `at`, fired by `by`: true if it tagged someone (laser tag: a point) or hit them
## (battle: as a hit). Other games: shots don't hit players.
func shot_hits(at: Vector3, by: MapPlayer, reach: float) -> bool:
	if not mode in ["laser_tag", "battle"]:
		return false
	for q in _alive():
		if q == by or q.invuln > 0.0 or (by != null and _team_mates(by, q)):
			continue
		var d := q.global_position + Vector3.UP * 0.2 - at
		if Vector2(d.x, d.z).length() < reach + 0.35 and absf(d.y) < 0.9:
			if mode == "laser_tag":
				if by != null:
					mg.scores[by.slot] = float(mg.scores.get(by.slot, 0.0)) + 1.0
				q.invuln = HIT_INVULN
				var away := Vector3(d.x, 0, d.z)
				q._bonk(-away.normalized() if away.length_squared() > 0.001 else Vector3.BACK)
				Sfx.play(&"hurt", q.global_position, 1.2)
			else:
				_hit(q, by, at)
			return true
	return false


# --- bots ------------------------------------------------------------------------------

var _bot_goal: Dictionary = {}  # slot -> [where, seconds left to keep going there]


## What a bot does this tick in a 3D party game (BotBrain.think_map): (stick x, stick z, buttons), in the
## world's own directions. Battle: after the nearest one still in, spinning when close, hopping for their
## head, an empty ? block on the way when it has nothing. Coin Rush: the nearest coin. King: into the ring.
## Paint: the nearest cell that isn't its colour yet. A wall or a step ahead: a jump.
func bot_think(p: MapPlayer) -> Vector3:
	if p.out or p.bubble or over:
		return Vector3.ZERO
	var md: MapData = map.map
	var me := p.global_position
	var goal := Vector3.INF
	var buttons := 0
	var t: int = map.tick + p.slot * 7
	match mode:
		"battle":
			var foe: MapPlayer = null
			for q: MapPlayer in map.players:
				if q != p and not q.out and not q.bubble and not _team_mates(p, q) \
						and (foe == null or q.global_position.distance_to(me) < foe.global_position.distance_to(me)):
					foe = q
			if foe != null:
				goal = foe.global_position
				var d := Vector2(goal.x - me.x, goal.z - me.z).length()
				if d < SPIN_REACH * 0.9 and p.spin_cd <= 0.0 and t % 9 == 0:
					buttons |= InputFrame.SPIN
				elif d < 2.4 and p.grounded() and t % 23 == 0:
					buttons |= InputFrame.JUMP  # (up and onto their head)
			if p.powers.is_empty() and Session.map_powers_for(p.slot).is_empty():
				for blk: Dictionary in map._blocks:
					var at: Vector3 = (blk.node as Node3D).position
					if not blk.used and at.distance_to(me) < 7.0:
						goal = Vector3(at.x, me.y, at.z)
						if Vector2(at.x - me.x, at.z - me.z).length() < 0.5 and p.grounded():
							buttons |= InputFrame.JUMP
						break
		"coin_rush":
			var best := INF
			for c: Dictionary in map._coins:
				if str(c.get("kind", "coin")) != "coin":
					continue
				var at: Vector3 = (c.node as Node3D).position
				var d := at.distance_squared_to(me) + float((hash(Vector2i(p.slot, int(at.x * 7.0))) % 9))  # (not all after the same one)
				if d < best:
					best = d
					goal = at
		"king":
			if not hills.is_empty():
				goal = hills[hill] + DetMath.yaw(Vector3(0.9, 0, 0), float(p.slot))
		"paint":
			var g: Array = _bot_goal.get(p.slot, [])
			var mine := _painter(p)
			if g.is_empty() or float(g[1]) <= 0.0 or int(paint.get(Vector4i(GROUND_TOP, md.cell_of(g[0]).x, md.cell_of(g[0]).y, 0), -1)) == mine:
				var c0 := md.cell_of(me)
				var found := Vector3.INF
				for r in range(1, 9):  # (rings out from where it stands: the nearest not its colour)
					for k in r * 8:
						var a := TAU * float(k + p.slot) / float(r * 8)
						var c := c0 + Vector2i(roundi(DetMath.cos(a) * r), roundi(DetMath.sin(a) * r))
						if md.in_bounds(c.x, c.y) and md.has_land(c.x, c.y) and int(paint.get(Vector4i(GROUND_TOP, c.x, c.y, 0), -1)) != mine \
								and md.level_at(c.x, c.y) <= md.level_at(c0.x, c0.y) + 1.0:
							found = md.cell_top(c)
							break
					if found != Vector3.INF:
						break
				g = [found if found != Vector3.INF else spawns[_pick(spawns.size())], 3.0]
				_bot_goal[p.slot] = g
			g[1] = float(g[1]) - 1.0 / 60.0
			goal = g[0]
			if p.grounded() and t % 97 == 0:
				buttons |= InputFrame.JUMP  # (now and then up, and a pound to splat on the way down)
			elif not p.grounded() and p.velocity.y < 0.0 and t % 97 == 30:
				buttons |= InputFrame.POUND
		"crumble", "lava":  # keep moving to solid ground (crumble), or ever upward (lava)
			var g: Array = _bot_goal.get(p.slot, [])
			if g.is_empty() or float(g[1]) <= 0.0 or (g[0] as Vector3).distance_to(me) < 0.8:
				g = [_bot_spot(p), 2.0]
				_bot_goal[p.slot] = g
			g[1] = float(g[1]) - 1.0 / 60.0
			goal = g[0]
		"potato":
			var h := _player(mg.it)
			if h == p:  # (got it: after the nearest)
				var best := INF
				for q in _alive():
					if q != p and q.global_position.distance_to(me) < best and not (q.slot == mg.passed_from and mg.pass_back > 0.0):
						best = q.global_position.distance_to(me)
						goal = q.global_position
			elif h != null:  # (away from whoever has it, but not off the edge)
				var away := me - h.global_position
				away.y = 0.0
				goal = me + (away.normalized() * 4.0 if away.length() < 7.0 else Vector3.ZERO) + (_middle() - me) * 0.15
		"survival":
			goal = spawns[p.slot % spawns.size()]  # (each to its own spot: not all in one place)
			for hz in hazards:
				match int(hz.kind):
					STRIKE, BOLT:  # (out of the column, along the way it's shorter)
						if hz.has("z"):  # (open: out of the ring, straight away from its middle)
							var away := Vector3(me.x - float(hz.x), 0, me.z - float(hz.z))
							if away.length() < float(hz.half) + 1.0:
								away = away.normalized() if away.length() > 0.05 else Vector3(1, 0, 0)
								goal = Vector3(float(hz.x), me.y, float(hz.z)) + away * (float(hz.half) + 1.8)
							continue
						var off := me.x - float(hz.x)
						if absf(off) < float(hz.half) + 1.0:
							goal = Vector3(float(hz.x) + (1.0 if off >= 0.0 else -1.0) * (float(hz.half) + 1.8), me.y, me.z)
					BOULDER:
						if hz.has("dx"):  # (open: coming at me, close, on its line: jump it)
							var to := Vector2(me.x - float(hz.x), me.z - float(hz.z))
							var along := to.dot(Vector2(float(hz.dx), float(hz.dz)))
							var side := absf(to.cross(Vector2(float(hz.dx), float(hz.dz))))
							if along > 0.0 and along < float(hz.r) + 2.2 and side < float(hz.r) + 0.4 and float(hz.warn) <= 0.0 and p.grounded():
								buttons |= InputFrame.JUMP
							continue
						var ahead := (float(hz.x) - me.x) * float(hz.dir)
						if ahead < 0.0 and ahead > -2.6 and float(hz.warn) <= 0.0 and p.grounded() and me.y - MapPlayer.FEET < _floor_y() + 0.4:
							buttons |= InputFrame.JUMP
					LASER:
						var y := float(hz.y)
						var feet := me.y - MapPlayer.FEET
						if float(hz.warn) < 0.35 and feet < y + 0.3 and feet > y - 1.1 and p.grounded():
							buttons |= InputFrame.JUMP
					FLOOD:
						goal = _bot_spot_high(p)
		"dodgeball":
			var mine := _held_by(p.slot)
			if not mine.is_empty():
				var foe: MapPlayer = null
				for q in _alive():
					if q != p and (foe == null or q.global_position.distance_to(me) < foe.global_position.distance_to(me)):
						foe = q
				if foe != null:
					goal = foe.global_position
					if foe.global_position.distance_to(me) < 9.0 and t % 40 == 0:
						buttons |= InputFrame.GRAB  # (facing them, as it walks at them: throw)
			else:
				for b in balls:
					if bool(b.live) and int(b.thrower) != p.slot and (b.at as Vector3).distance_to(me) < 3.0 and p.bot_skill >= 5 + _pick(5):
						buttons |= InputFrame.GRAB  # (hands up: a catch, sometimes)
				var best := INF
				for b in balls:
					if int(b.holder) < 0 and not bool(b.live) and (b.at as Vector3).distance_to(me) < best:
						best = (b.at as Vector3).distance_to(me)
						goal = b.at
				if best < PICK_REACH and t % 6 == 0:
					buttons |= InputFrame.GRAB
		"rugby":
			if not balls.is_empty() and hills.size() >= 2:
				var b: Dictionary = balls[0]
				var team := Minigame.team_of(p.slot)
				var their := hills[1 - _red_zone()] if team == 0 else hills[_red_zone()]
				var carrier := _player(int(b.holder))
				if carrier == p:
					goal = their
					for o in _alive():  # (an opponent right in the way: pass)
						if Minigame.team_of(o.slot) != team and o.global_position.distance_to(me) < 1.8 and t % 20 == 0:
							buttons |= InputFrame.GRAB
				elif carrier != null and Minigame.team_of(carrier.slot) == team:
					goal = carrier.global_position.lerp(their, 0.4) + DetMath.yaw(Vector3(2.0, 0, 0), float(p.slot))
				elif carrier != null:
					goal = carrier.global_position
				else:
					goal = b.at
					if (b.at as Vector3).distance_to(me) < PICK_REACH and t % 6 == 0:
						buttons |= InputFrame.GRAB
		"waves":
			var near: MapEnemies.Foe = null
			for f: MapEnemies.Foe in wave_left:
				if f.alive and (near == null or f.at.distance_to(me) < near.at.distance_to(me)):
					near = f
			if near != null:
				goal = near.at
				var d := Vector2(near.at.x - me.x, near.at.z - me.z).length()
				if d < SPIN_REACH and p.spin_cd <= 0.0 and t % 8 == 0:
					buttons |= InputFrame.SPIN
				elif d < 2.0 and p.grounded() and t % 25 == 0:
					buttons |= InputFrame.JUMP
			else:
				goal = _middle()
		"laser_tag":
			var foe: MapPlayer = null
			for q in _alive():
				if q != p and (foe == null or q.global_position.distance_to(me) < foe.global_position.distance_to(me)):
					foe = q
			if foe != null:
				var d := foe.global_position.distance_to(me)
				goal = foe.global_position if d > 5.0 else me + (foe.global_position - me).normalized() * 0.6
				if d < 10.0 and t % 14 == 0:
					buttons |= InputFrame.SPIN  # (fires the Blaster the way it faces: at them)
		"race":  # (on to the flag a few steps at a time: close enough to jump each gap and wall on the way)
			var flag := _race_next(p)
			for th: Dictionary in map.things.things:  # (a falling platform that's dropped: wait for it back)
				if str(th.type) == "falling" and float(th.hold) > 0.0 and Vector2(th.home.x - flag.x, th.home.z - flag.z).length() < 1.5 						and p.grounded() and Vector2(flag.x - me.x, flag.z - me.z).length() < 5.0 						and Vector2(th.home.x - me.x, th.home.z - me.z).length() > 2.0:
					flag = Vector3.INF
			if flag != Vector3.INF:
				var way := Vector3(flag.x - me.x, 0.0, flag.z - me.z)
				goal = flag if way.length() < 3.0 else me + way.normalized() * 2.8 + Vector3(0, flag.y - me.y, 0) * 0.1
	if goal == Vector3.INF:
		return Vector3(0.0, 0.0, buttons)
	var to := Vector3(goal.x - me.x, 0.0, goal.z - me.z)
	if mode == "lava" and not p.grounded() and p.velocity.y > 0.0 and goal.y > me.y - MapPlayer.FEET + 0.5:
		buttons |= InputFrame.JUMP  # (held all the way up: a full jump, to reach the next row)
	if to.length() < 0.3:
		if p.grounded() and goal.y - (me.y - MapPlayer.FEET) > 0.5 and t % 12 < 6:
			buttons |= InputFrame.JUMP  # (right under it: up through a one-way ledge)
		return Vector3(0.0, 0.0, buttons)
	var dir := to.normalized()
	var feet := me.y - MapPlayer.FEET
	if p.grounded():  # (by the blocks and the ground: what's underfoot a step ahead)
		var below := blocks.floor_y(me + dir * 1.2)
		var drop := feet - below
		var rise := goal.y - feet
		if drop > 4.0 or below == -INF:  # (an edge over the sea, or a long way down)
			if rise > -0.5 and to.length() < 3.5:
				buttons |= InputFrame.JUMP  # (across a gap to it)
			elif goal.y < feet - 0.5 and blocks.floor_y(Vector3(goal.x, goal.y + 0.3, goal.z)) > -INF and below > -INF:
				pass  # (down to it is fine)
			else:
				dir = DetMath.yaw(dir, PI * 0.5)
		elif p.walled() or rise > 0.5 and to.length() < 3.0:
			if t % 12 < 6:
				buttons |= InputFrame.JUMP  # (up onto it: a one-way ledge lets you through from under)
			if mode == "lava" and p.walled() and (t + p.slot * 40) % 120 >= 60:
				dir = DetMath.yaw(dir, PI * 0.5)  # (a pillar too tall in the way: round it, now and then)
	return Vector3(dir.x, dir.z, buttons | InputFrame.RUN * int(mode != "king" or to.length() > 2.0))


## Somewhere good to head for: crumble, a block still there on this floor; lava (or a flood), higher
## ground close by.
func _bot_spot(p: MapPlayer, high := false) -> Vector3:
	if mode == "crumble":
		return _bot_spot_blocks(p)
	if mode == "lava":  # (a ledge or pillar up within a jump; on an open volcano, else higher ground)
		var up := _bot_spot_blocks(p)
		if up != p.global_position or not open:
			return up
		if p.global_position.y - MapPlayer.FEET > (map.map as MapData).surface_y(p.global_position) + 1.0:
			var a := TAU * float((int(map.tick) / 60 + p.slot * 3) % 8) / 8.0  # (up on the rock or the tower with
			return p.global_position + Vector3(DetMath.cos(a), 0.0, DetMath.sin(a)) * 2.5  # nothing in reach: a few steps along)
	var md: MapData = map.map
	var c0 := md.cell_of(p.global_position)
	var here := md.level_at(c0.x, c0.y)
	var best := Vector3.INF
	var best_v := -INF
	for r in range(1, 6):
		for k in r * 8:
			var a := TAU * float(k + p.slot * 3) / float(r * 8)
			var c := c0 + Vector2i(roundi(DetMath.cos(a) * r), roundi(DetMath.sin(a) * r))
			if not md.in_bounds(c.x, c.y) or not md.has_land(c.x, c.y):
				continue
			var v := 0.0
			if mode == "crumble":
				continue  # (crumble: _bot_spot_blocks)
			else:
				var h := md.level_at(c.x, c.y)
				if h > here + (5.0 if mode == "lava" else 2.0):
					continue  # (a step it can jump: up a volcano's cliffs, a jump high)
				v = h * 3.0 - float(r)
			if v > best_v:
				best_v = v
				best = md.cell_top(c)
	return best if best != Vector3.INF else _middle()


## A block top to head for: crumble, a cell still there (on this floor, or the one below); lava, the
## next ledge up within a jump.
func _bot_spot_blocks(p: MapPlayer) -> Vector3:
	var me := p.global_position
	var feet := me.y - MapPlayer.FEET
	if mode == "lava" and not p.grounded():  # (mid-jump: what's within a jump of the floor it'll land on)
		var under := blocks.floor_y(me)
		if under > -INF:
			feet = minf(feet, under)
	var best := Vector3.INF
	var best_v := -INF
	for i in blocks.rects.size():
		var r: Dictionary = blocks.rects[i]
		if str(r.kind) in ["solid", "glass", "removed"] and not (mode == "lava" and open and str(r.kind) == "solid" and mini(int(r.w), int(r.d)) >= 2):
			continue  # (an open volcano's rock steps are a way up; the tower's walls aren't)
		var top := float(r.y1)
		var rise := top - feet
		if mode == "lava" and (rise < 0.5 or rise > 3.6):
			continue
		if mode == "lava" and str(r.kind) != "ledge" and me.x > float(r.x) * MapData.CELL - 0.5 and me.x < float(int(r.x) + int(r.w)) * MapData.CELL + 0.5 				and me.z > float(r.z) * MapData.CELL - 0.5 and me.z < float(int(r.z) + int(r.d)) * MapData.CELL + 0.5:
			continue  # (right under a block you can't jump up through: one from beside, or another)
		if mode == "crumble" and (rise > 0.4 or rise < -5.0):
			continue
		for z in range(int(r.z), int(r.z) + int(r.d)):
			for x in range(int(r.x), int(r.x) + int(r.w)):
				var at := Vector3((x + 0.5) * MapData.CELL, top, (z + 0.5) * MapData.CELL)
				if not blocks.solid_at(i, at):
					continue
				if mode == "crumble":
					var c: Dictionary = (r.cells as Dictionary).get(Vector2i(x, z), {})
					if c.is_empty() or float(c.t) >= 0.0:
						continue
				var flat := Vector2(at.x - me.x, at.z - me.z).length()
				if mode == "crumble" and flat < 1.2:
					continue  # (not the one underfoot: it's about to go)
				var v := (-absf(flat - 3.5) - absf(rise) * 1.5 if mode == "crumble" else -flat) + (rise * 2.0 if mode == "lava" else 0.0) 					+ float(hash(Vector2i(x * 31 + p.slot, z)) % 5) * 0.4
				if v > best_v:
					best_v = v
					best = at
	return best if best != Vector3.INF else me


## The highest block top close by (out of a flood).
func _bot_spot_high(p: MapPlayer) -> Vector3:
	var me := p.global_position
	var best := spawns[p.slot % spawns.size()]
	var best_v := -INF
	if open:  # (open: the nearest ground well over the flood's top - a bluff)
		var md: MapData = map.map
		if _high.is_empty():
			for c in _land:
				if md.cell_top(c).y > _floor_y() + 3.2 * blocks.TILE:
					_high.append(md.cell_top(c))
		for at in _high:
			var v := -Vector2(at.x - me.x, at.z - me.z).length()
			if v > best_v:
				best_v = v
				best = at
		if not _high.is_empty():
			return best
	for r: Dictionary in blocks.rects:
		if not str(r.kind) in ["solid", "ledge", "crumble", "bounce"] or int(r.x) == 0 or int(r.x) + int(r.w) >= (map.map as MapData).width:
			continue
		var at := Vector3((int(r.x) + int(r.w) * 0.5) * MapData.CELL, float(r.y1), clampf(me.z, (int(r.z) + 0.5) * MapData.CELL, (int(r.z) + int(r.d) - 0.5) * MapData.CELL))
		var v := float(r.y1) * 2.0 - Vector2(at.x - me.x, at.z - me.z).length()
		if v > best_v:
			best_v = v
			best = at
	return best


## For the online checksum.
func state_values() -> PackedFloat64Array:
	var out := PackedFloat64Array([int(over), hill, hill_t, _burst_t, _seq, _spawn_n, _coin_back.size(), paint.size(), _refill.size(),
		lava_y if lava_y != -INF else -999.0, lava_t, hazards.size(), _rain_t, _flood_y if _flood_y != -INF else -999.0,
		wave_left.size(), _chase_t, _quake_t, _gen_y, _gen_n, _rows.size()])
	out.append_array(blocks.state_values())
	for b in balls:
		out.append_array(PackedFloat64Array([(b.at as Vector3).x, (b.at as Vector3).y, (b.at as Vector3).z, int(b.holder), int(b.live)]))
	return out
