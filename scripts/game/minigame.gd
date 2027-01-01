class_name Minigame extends RefCounted

## Versus rules on top of a stage, for levels with a "minigame" field:
##   {"mode": "coin_rush" | "king" | "survival", "time": seconds}
## Everyone plays for themselves; the HUD chips show scores. When time is up
## the winner carries a star into the next level and the haul goes to the bank.
##   coin_rush  grab the most coins. Coins come back a few seconds after they're
##              taken, bursts of coins drop in, and bouncing on someone's head
##              knocks two of their coins loose.
##   king       be the HIGHEST player standing on the glowing hill: standing on
##              a friend's head counts. The hill moves every HILL_TIME seconds.
##   survival   DISASTERS, one after another and faster and faster, each one
##              warned of before it hits (a flashing column, a line, an arrow):
##              meteor strikes and lightning come straight down through any roof,
##              a flood rises over the low ground, a boulder rolls along the
##              floor, a laser sweeps across at one height. Every one can be
##              dodged. No respawns: last one standing wins (everyone still up
##              at the bell shares the win).
##   lava       THE FLOOR IS LAVA: a climbing race up a tall tower. The lava
##              starts at the floor (cfg "floor_row") and keeps rising, faster and
##              faster; touch it and you're out. The first to the top (cfg
##              "top_row") wins outright; otherwise the last one standing, and
##              the score is how high you got. No respawns. With cfg "endless" the
##              tower builds itself ahead of the climbers (from cfg "gen_row" up),
##              there's no clock, and the lava never lets the group get far ahead:
##              the further it falls behind the lowest climber, the faster it comes.
##   dodgeball  GRAB picks up a ball, GRAB again throws it. A hit scores a point
##              and costs the target a heart (3 and you're out); holding GRAB as a
##              ball comes in catches it instead (the point is yours). Most points
##              wins, or whoever's left standing.
##   potato     HOT POTATO TAG: one player holds a ticking bomb; touch someone to
##              pass it (no passing straight back). When the fuse runs out the
##              holder's out and a new round starts. Last one standing wins.
##   waves      GLADIATOR WAVES: enemies pour in from both sides, more every wave.
##              Each one you beat is a point; knocked out, you're back for the
##              next wave. Most points when the waves (or the clock) run out wins.
##   laser_tag  everyone has a Blaster for good: every tag (Pvp hit) is a point.
##   race       first to the flag. Places score 10 / 7 / 5 / 3 points.
##   rugby      touch rugby, red (P1, P3...) vs blue (P2, P4...): carry the ball
##              (GRAB) into the other team's end zone (the two "hill" zones), or
##              pass it (GRAB again: it flies to the nearest teammate ahead; up
##              lobs it). An opponent's touch makes the carrier drop it.
##   battle     PvP for real (Pvp): stomp, pound, spin, throw and blast each other.
##              Every hit costs a heart (a power-up or a mount takes it first);
##              out of hearts is a knock-out and a stock lost (cfg "stocks"); item
##              boxes hand out power-ups from every world. Last one with stocks
##              left wins; at the bell, most stocks, then most KOs.
##   paint      PAINT PARTY: every surface you touch takes your colour: floors you
##              land on, and walls you slide down or run into (each side of a
##              wall is its own surface). A ground pound splats the tiles each
##              side too. With teams on you paint for your team. Most surfaces
##              painted when time's up wins.
##   crumble    CRUMBLE TUMBLE: floors of crumble blocks over a bottomless drop,
##              and after a grace period random blocks start cracking on their own,
##              faster and faster. No respawns: last one standing wins.
## All state is plain values ticked by the World, so it stays deterministic.

const TITLES := {"coin_rush": "Coin Rush", "king": "King of the Hill", "survival": "Last One Standing",
	"lava": "The Floor Is Lava", "dodgeball": "Dodgeball", "battle": "Battle", "potato": "Hot Potato",
	"waves": "Gladiator Waves", "laser_tag": "Laser Tag", "race": "Race", "rugby": "Rugby",
	"paint": "Paint Party", "crumble": "Crumble Tumble"}
const RULES := {
	"coin_rush": "Grab the most coins! Bounce on heads to knock coins loose.",
	"king": "Be the highest one on the glowing hill!",
	"survival": "Disasters strike! Watch the warnings and dodge. No roof is safe. Last one standing wins!",
	"lava": "The lava is rising! Climb, climb, CLIMB! First to the top wins.",
	"lava_endless": "The lava is rising, and it never stops! Climb as high as you can. Last one standing wins.",
	"dodgeball": "GRAB a ball, GRAB to throw! Hold GRAB to catch one coming at you.",
	"battle": "Stomp, spin, pound and throw your friends! Grab the item boxes. Last one standing wins!",
	"potato": "Don't be holding the bomb when it blows! Touch someone to pass it on.",
	"waves": "Here they come! Beat as many as you can. Every one is a point.",
	"laser_tag": "Everyone has a Blaster (Spin). Every tag is a point!",
	"race": "First to the flag wins!",
	"rugby": "Red vs blue! GRAB the ball, run it into their end zone, GRAB to pass. A touch and you drop it!",
	"paint": "Floors, walls AND ceilings take your colour! Wall slide, jump into ceilings, ground pound to splat. Most painted wins.",
	"crumble": "The floor crumbles under your feet! Keep moving. Last one standing wins.",
}
const LAVA_GRACE := 3.0         # seconds before the lava starts to rise
const LAVA_RISE := 45.0         # px/s at first...
const LAVA_RISE_ACCEL := 2.4    # ...plus this much more every second...
const LAVA_RISE_MAX := 175.0    # ...up to this
const LAVA_ENDLESS_ACCEL := 2.0 # endless: speeding up this much every second...
const LAVA_ENDLESS_MAX := 560.0 # ...up to this (faster than anyone climbs, in the end)
const LAVA_CATCH_GAP := 7.0     # endless: lava further than this many tiles below the lowest climber...
const LAVA_CATCH_RATE := 1.6    # ...rises this much faster per px of the extra gap, per second
const LAVA_LOOKAHEAD := 30      # endless: the tower is built this many rows above the highest climber
const LAVA_CLEAR := 24          # ...and cleared away this many rows under the lava
const DODGE_HEARTS := 3
const DODGE_BALLS := 4
const COIN_RETURN := 5.0
const BURST_EVERY := 10.0
const HILL_TIME := 12.0
const BATTLE_HEARTS := 3
const BATTLE_STOCKS := 3
const FUSE_MIN := 11.0          # potato: a fuse lasts this long...
const FUSE_SPREAD := 9.0        # ...plus up to this
const PASS_COOLDOWN := 0.5      # potato: the new holder can't pass it on this soon
const PASS_BACK := 1.2          # ...nor back to whoever just gave it to them for this long
const WAVE_BREAK := 3.0         # waves: the pause between waves
const WAVES := 8
## Gladiator Waves' enemies: [kind, the first wave it turns up in]. Each wave is a mix of everything it's
## got to by then (the newest more often), and they all hunt the players (Enemy.hunting).
const WAVE_POOL := [["walker", 1], ["hopper", 1], ["mummy", 1], ["charger", 2], ["spiky", 2], ["skeleton", 2],
	["ghoul", 3], ["bomber", 3], ["puffer", 3], ["thrower", 4], ["shellback", 4], ["pirate", 5], ["splitter", 5],
	["werewolf", 6], ["vampire", 6], ["blinker", 7]]
const RACE_POINTS: Array[float] = [10.0, 7.0, 5.0]
const PAINTABLE := "#%=p^B?C-IN<>X"  # paint: tops that take paint (what you can stand on, minus slopes)
const PAINT_SPLAT := 2            # paint: a ground pound paints this many tiles each side too
const PAINT_TOP := 0
const PAINT_LEFT := 1
const PAINT_RIGHT := 2
const PAINT_BOTTOM := 3            # (a ceiling: jump up into it)
const PAINT_REACH := 6.0          # paint: a wall this close to your side (px) takes paint
## Last One Standing's disasters: [kind, warning left (s), active left (s), a, b, c] each.
##   STRIKE   a meteor down one column: a = x, b = half width
##   BOLT     lightning down a narrow column: a = x, b = half width
##   FLOOD    the low ground floods: a = how high it gets (y), b = its surface now (y), c = phase time
##   BOULDER  rolls along the floor: a = direction, b = x
##   LASER    a beam right across at one height: a = y (its middle)
enum { STRIKE, BOLT, FLOOD, BOULDER, LASER }
const DISASTER_FIRST := 2.5       # seconds before the first one
const DISASTER_GAP := 5.0         # between them at first...
const DISASTER_GAP_MIN := 1.6     # ...down to this
const DOUBLE_AFTER := 35.0        # after this long, sometimes two at once
const FLOOD_RISE := 1.4
const FLOOD_HOLD := 3.0
const BOULDER_R := 52.0
const BOULDER_SPEED := 470.0
const LASER_H := 26.0
const QUAKE_GRACE := 8.0          # crumble: seconds before blocks start cracking on their own...
const QUAKE_EVERY := 1.6          # ...one every this often at first...
const QUAKE_MIN := 0.35           # ...speeding up to this

var world: World
var mode := "coin_rush"
var time_left := 60.0
var scores: Dictionary = {}          # slot -> float
var knocked_out: Array[int] = []     # survival: slots in the order they went down
var king := -1                       # king: who is scoring right now
var _returns: Array = []             # coin_rush: [seconds left, Vector2] per taken coin
var _burst_t := BURST_EVERY
var _hills: Array = []               # king: hill entities
var _hill := 0
var _hill_t := HILL_TIME
var _rain_t := 2.0
var _seq := 0
var lava_y := 0.0                   # lava: the lava's surface (px), rising
var lava_t := 0.0                   # lava: seconds since the start
var top_y := 0.0                    # lava: reach this height to win
var floor_y := 0.0                  # lava / dodgeball: the floor's surface (px)
var endless := false                # lava: the tower builds itself as you climb, no clock
var gen_row := 0                    # lava endless: the highest ledge row built so far
var _gen_n := 0                     # ...how many ledge rows have been built (harder as it goes)
var _chunks: Array = []             # ...[lowest row, highest row, collision node] per built band
var hearts: Dictionary = {}         # dodgeball: slot -> hearts left
var held: Dictionary = {}           # dodgeball: slot -> the ball they hold
var stocks: Dictionary = {}         # battle: slot -> lives left
var it := -1                        # potato: who holds the bomb
var fuse := 0.0                     # potato: seconds left on it
var pass_cd := 0.0
var passed_from := -1               # potato: who just passed it (can't get it straight back)
var pass_back := 0.0
var wave := 0                       # waves: the wave in progress (0: before the first)
var wave_t := 0.0                   # waves: break time left (> 0: between waves)
var wave_left: Array = []           # waves: this wave's enemies still standing
var finish: Array[int] = []         # race: slots in the order they crossed the line
var race_left := -1.0                # race: seconds left once the first is across (-1: nobody yet)
const RACE_LAST := 20.0
var team_score := [0, 0]            # rugby: red, blue
var _zones: Array = []              # rugby: [left end zone (red defends), right end zone] hill entities
var paint: Dictionary = {}          # paint: Vector3i(cell x, cell y, face) -> who owns it (a slot, or 100 + team
                                    # with teams on); face: PAINT_TOP, PAINT_LEFT (the cell's west side), PAINT_RIGHT, PAINT_BOTTOM
var _paint_layer: PaintLayer        # paint: draws it (presentation only)
var _quake_t := QUAKE_GRACE         # crumble: time to the next block cracking by itself
var hazards: Array = []             # survival: the disasters coming and going (see STRIKE...)
var _last_disaster := -1
var _disaster_layer: DisasterLayer  # survival: draws them (presentation only)


func _init(w: World, cfg: Dictionary) -> void:
	world = w
	mode = str(cfg.get("mode", "coin_rush"))
	if not TITLES.has(mode):
		mode = "coin_rush"
	time_left = clampf(float(cfg.get("time", 60)), 10.0, 600.0)
	for p in world.players:
		scores[p.slot] = 0.0
		hearts[p.slot] = DODGE_HEARTS
	floor_y = float(cfg.get("floor_row", 13)) * Level.TILE
	lava_y = floor_y + Level.TILE
	top_y = float(cfg.get("top_row", 2)) * Level.TILE
	endless = mode == "lava" and bool(cfg.get("endless", false))
	gen_row = int(cfg.get("gen_row", 0))
	if endless:
		time_left = 0.0  # (counts up instead: how long you've lasted)
	if mode == "battle":
		for p in world.players:
			hearts[p.slot] = BATTLE_HEARTS
			stocks[p.slot] = clampi(int(cfg.get("stocks", BATTLE_STOCKS)), 1, 9)


func title() -> String:
	return TITLES[mode]


func rules() -> String:
	return RULES["lava_endless"] if endless else RULES[mode]


## What the HUD clock shows: the time left, or in an endless climb how long it's gone on.
func clock() -> float:
	return lava_t if endless else time_left


func respawns() -> bool:
	return not mode in ["survival", "lava", "dodgeball", "potato", "crumble"]


## Does this knocked-out player come back? (Battle: while they have stocks;
## waves: at the next wave.)
func can_respawn(p: Player) -> bool:
	match mode:
		"battle":
			return int(stocks.get(p.slot, 0)) > 0
		"waves":
			return wave_t > 0.0
	return respawns()


## PvP is on in these (Pvp.on).
func pvp() -> bool:
	return mode in ["battle", "laser_tag"]


## Laser tag: a hit doesn't cost your Blaster.
func keeps_powers() -> bool:
	return mode == "laser_tag"


## A player respawned (World._respawn).
func on_respawn(p: Player) -> void:
	if mode == "laser_tag":
		p.give("blaster")


## Played in two sides (team_of): teammates never hit each other with PvP on.
func team_game() -> bool:
	return mode == "rugby"


## Rugby: 0 red (P1, P3...), 1 blue (P2, P4...).
static func team_of(slot: int) -> int:
	return slot % 2


## A deterministic pick in [0, n): same on every machine, different every call.
func _pick(n: int) -> int:
	_seq += 1
	return absi(hash(Vector2i(_seq * 7919, world.tick_count))) % maxi(n, 1)


func start() -> void:
	match mode:
		"potato":
			_new_potato_round()
			world.spawn("hot_bomb", Vector2.ZERO, {})
		"waves":
			wave_t = WAVE_BREAK
		"laser_tag":
			for p in world.players:
				p.give("blaster")
		"rugby":
			for e in world.entities:
				if e.type in ["hill", "party_hill"]:  # (the Party group's hill is the same zone)
					_zones.append(e)
			_zones.sort_custom(func(a: Entity, b: Entity) -> bool: return a.position.x < b.position.x)
			for z in _zones:
				z.lit = true
			_spawn_balls(1)
	if mode == "survival":
		_rain_t = DISASTER_FIRST
		_disaster_layer = DisasterLayer.new(self)
		world.level.add_child(_disaster_layer)
	if mode == "paint":
		_paint_layer = PaintLayer.new(self)
		world.level.add_child(_paint_layer)
	if mode == "lava":
		world.spawn("lava_floor", Vector2(world.level.main_rect.get_center().x, floor_y), {})
		if endless:
			_grow_tower(cell_row(floor_y) - LAVA_LOOKAHEAD)
	if mode == "dodgeball":
		_spawn_balls()
	if mode == "king":
		for e in world.entities:
			if e.type in ["hill", "party_hill"]:  # (the Party group's hill is the same zone)
				_hills.append(e)
		_light_hill()


## One step. Returns true when the game is over.
func tick(dt: float) -> bool:
	if not endless:
		time_left = maxf(time_left - dt, 0.0)
	match mode:
		"coin_rush":
			_tick_coins(dt)
		"king":
			_tick_king(dt)
		"survival":
			if _tick_survival(dt):
				return true
		"lava":
			if _tick_lava(dt):
				return true
			if endless:
				return false
		"dodgeball":
			if _tick_dodgeball(dt):
				return true
		"battle":
			if _tick_battle(dt):
				return true
		"potato":
			if _tick_potato(dt):
				return true
		"waves":
			if _tick_waves(dt):
				return true
		"race":
			if _tick_race(dt):
				return true
		"rugby":
			_tick_rugby(dt)
		"paint":
			_tick_paint()
		"crumble":
			if _tick_crumble(dt):
				return true
	return time_left <= 0.0


# --- the floor is lava --------------------------------------------------------

func _tick_lava(dt: float) -> bool:
	for p in world.players:
		if p.dead and not knocked_out.has(p.slot):
			knocked_out.append(p.slot)
	var before := lava_t
	lava_t += dt
	if before < LAVA_GRACE and lava_t >= LAVA_GRACE:
		world.hud.flash("THE LAVA IS RISING!", 1.6, null, Hud.BAD)
		Sfx.play(&"roar", null, 1.5)
		world.shake(6.0)
	if lava_t > LAVA_GRACE:
		lava_y -= _lava_speed() * dt
	if endless:
		_tick_tower()
	for p in world.players:
		if p.dead:
			continue
		var feet := p.position.y + Tuning.FEET_Y
		scores[p.slot] = maxf(scores.get(p.slot, 0.0), floorf((floor_y - feet) / Level.TILE))  # how high (tiles)
		if feet > lava_y + 4.0 and not p.is_warping():
			p.die(false)
			Sfx.play(&"boom", p.position, 1.4)
		elif feet <= top_y + Level.TILE:
			scores[p.slot] = 1000.0  # made it to the top: the win
			world.hud.flash("%s reached the top!" % Session.tag_of(p.slot), 2.0, Hud.portrait(p.color, p.slot), Session.look_color(p.color))
			return true
	var standing := world.players.size() - knocked_out.size()
	return standing == 0 or (world.players.size() > 1 and standing <= 1)


## How fast the lava rises now (px/s). Endless: faster and faster up to a speed nobody can climb,
## plus a rush whenever it's fallen well behind the lowest climber (a fast group can't leave it behind).
func _lava_speed() -> float:
	var t := lava_t - LAVA_GRACE
	if not endless:
		return minf(LAVA_RISE + LAVA_RISE_ACCEL * t, LAVA_RISE_MAX)
	var v := minf(LAVA_RISE + LAVA_ENDLESS_ACCEL * t, LAVA_ENDLESS_MAX)
	var lowest := -INF
	for p in world.players:
		if not p.dead:
			lowest = maxf(lowest, p.position.y + Tuning.FEET_Y)
	if lowest > -INF:
		var gap := lava_y - lowest - LAVA_CATCH_GAP * Level.TILE
		if gap > 0.0:
			v += gap * LAVA_CATCH_RATE
	return v


static func cell_row(y: float) -> int:
	return floori(y / Level.TILE)


## Endless: keep the tower built well above the highest climber, and clear what's long gone
## under the lava (fewer blocks and shapes to carry). All from the shared tick: every machine
## builds the same rows on the same tick.
func _tick_tower() -> void:
	var top := INF
	for p in world.players:
		if not p.dead:
			top = minf(top, p.position.y)
	if top < INF and gen_row > cell_row(top) - LAVA_LOOKAHEAD + 6:  # (in bands, not a row a tick)
		_grow_tower(cell_row(top) - LAVA_LOOKAHEAD)
	var gone := cell_row(lava_y) + LAVA_CLEAR
	while not _chunks.is_empty() and int(_chunks[0][1]) > gone:
		var c: Array = _chunks.pop_front()
		var lv := world.level
		var lo := int(c[0])
		var hi := int(c[1])
		for y in range(hi, lo + 1):
			lv.put_row(y, "##" + ".".repeat(lv.width - 4) + "##")
		lv.build_rows(hi, lo).queue_free()  # (redraws them empty; that band's collision goes too)
		(c[2] as Node).queue_free()


## Build ledge rows (every 3 rows) from just above gen_row up to `to_row`, stopping short of the
## top of the grid (where a finish platform waits, if anyone ever gets there).
func _grow_tower(to_row: int) -> void:
	var lv := world.level
	var lowest := gen_row - 1
	var row := gen_row - 3
	var built := false
	while row >= maxi(to_row, cell_row(top_y) + 4):
		lv.put_row(row, _ledge_line(row, lv.width))
		gen_row = row
		_gen_n += 1
		built = true
		row -= 3
	if built:
		_chunks.append([lowest, gen_row - 2, lv.build_rows(gen_row - 2, lowest)])


## One ledge row: a ledge in each third of the shaft (so there's always one within reach of the
## row below), narrower and more often crumbling the higher it goes; now and then a bounce block
## or an item box.
func _ledge_line(row: int, w: int) -> String:
	var b := ("##" + ".".repeat(w - 4) + "##").to_ascii_buffer()
	var hard := clampf(_gen_n / 120.0, 0.0, 1.0)
	var inner := w - 4
	for k in 3:
		var s0 := 2 + k * inner / 3
		var s1 := 2 + (k + 1) * inner / 3      # (exclusive)
		var lw := clampi(6 - int(hard * 3.0) - _pick(2), 3, s1 - s0)
		var x := s0 + _pick(s1 - s0 - lw + 1)
		var crumble := _pick(100) < int(10.0 + 30.0 * hard)
		for i in lw:
			b[x + i] = 88 if crumble else 61     # "X" / "="
		if not crumble and _pick(100) < 7:
			b[x + lw / 2] = 78                   # "N"
		elif not crumble and _pick(100) < 6:
			world.spawn("item_box", Level.anchor(Vector2i(x + lw / 2, row - 1)), {})
	return b.get_string_from_ascii()


# --- dodgeball ----------------------------------------------------------------

func _spawn_balls(n := DODGE_BALLS) -> void:
	var area := world.level.main_rect
	for i in n:
		var x := area.get_center().x + (i - (n - 1) * 0.5) * 2.0 * Level.TILE
		world.spawn("dodgeball", Vector2(x, floor_y - 14.0), {})  # on the court floor (cfg "floor_row")


func _tick_dodgeball(_dt: float) -> bool:
	for p in world.players:
		if p.dead and not knocked_out.has(p.slot):
			knocked_out.append(p.slot)
			held.erase(p.slot)
	var standing := world.players.size() - knocked_out.size()
	if standing == 0 or (world.players.size() > 1 and standing <= 1):
		for p in world.players:
			if not p.dead:
				scores[p.slot] = scores.get(p.slot, 0.0) + 3.0  # the last one standing gets a bonus
		return true
	return false


## GRAB in dodgeball: throw the ball you hold, or pick up one close by.
## Returns true when it was about a ball (then it's not a grab of a friend).
func on_grab(p: Player) -> bool:
	if not mode in ["dodgeball", "rugby"] or p.dead:
		return false
	var b: Entity = held.get(p.slot)
	if b != null and b.alive:
		held.erase(p.slot)
		b.throw_from(p)
		Sfx.play(&"throw", p.position)
		return true
	if mode == "rugby" and p.invuln > 0.0:
		return false  # (just tackled: not straight back on the ball)
	for e in world.entities:
		if e.type == "dodgeball" and e.alive and e.loose() and e.position.distance_to(p.position + Vector2(0, -10)) < 70.0:
			held[p.slot] = e
			e.hold(p)
			Sfx.play(&"grab", p.position)
			return true
	return false


## A thrown ball reached a player: a catch (hands up) or a hit.
func on_ball(ball: Entity, thrower: int, victim: Player) -> void:
	if mode == "rugby":  # a pass: whoever it reaches has it (a teammate, or an interception)
		if not held.has(victim.slot):
			held[victim.slot] = ball
			ball.hold(victim)
			Sfx.play(&"grab", victim.position, 1.2)
			if thrower >= 0 and team_of(thrower) != team_of(victim.slot):
				world.float_text("INTERCEPTED!", victim.position + Vector2(0, -80), Session.look_color(victim.color))
		return
	if victim.input.is_held(InputFrame.GRAB) and not held.has(victim.slot):
		held[victim.slot] = ball
		ball.hold(victim)
		scores[victim.slot] = scores.get(victim.slot, 0.0) + 1.0
		world.float_text("CATCH!", victim.position + Vector2(0, -80), Session.look_color(victim.color))
		Sfx.play(&"grab", victim.position, 1.3)
		return
	if thrower >= 0:
		scores[thrower] = scores.get(thrower, 0.0) + 1.0
	hearts[victim.slot] = int(hearts.get(victim.slot, DODGE_HEARTS)) - 1
	victim.launch(-520.0)
	victim.velocity.x = signf(ball.velocity.x) * clampf(absf(ball.velocity.x) * 0.45, 260.0, 540.0)  # harder throws knock further
	victim.invuln = 1.0
	world.float_text("HIT!", victim.position + Vector2(0, -80), Color(1.0, 0.5, 0.4))
	Sfx.play(&"hurt", victim.position)
	if int(hearts[victim.slot]) <= 0:
		victim.die(true)


# --- hot potato ---------------------------------------------------------------

func _alive() -> Array[Player]:
	var out: Array[Player] = []
	for p in world.players:
		if not p.dead and not knocked_out.has(p.slot):
			out.append(p)
	return out


func _new_potato_round() -> void:
	var left := _alive()
	if left.is_empty():
		return
	it = left[_pick(left.size())].slot
	fuse = FUSE_MIN + float(_pick(int(FUSE_SPREAD * 10.0))) / 10.0
	pass_cd = PASS_COOLDOWN
	passed_from = -1
	world.hud.flash("%s has the bomb!" % Session.tag_of(it), 1.4, Art.icon("bomber"), Hud.BAD)


func _tick_potato(dt: float) -> bool:
	for p in world.players:
		if p.dead and not knocked_out.has(p.slot):
			knocked_out.append(p.slot)
	for p in _alive():
		scores[p.slot] = scores.get(p.slot, 0.0) + dt
	var left := _alive()
	if world.players.size() > 1 and left.size() <= 1:
		return true
	if world.players.size() == 1 and left.is_empty():
		return true
	var h := world._player(it)
	if h == null or h.dead:
		_new_potato_round()
		return false
	pass_cd = maxf(pass_cd - dt, 0.0)
	pass_back = maxf(pass_back - dt, 0.0)
	var before := fuse
	fuse -= dt
	# ticking, faster as the fuse runs down
	var every := clampf(fuse / 8.0, 0.12, 0.8)
	if int(before / every) != int(fuse / every):
		Sfx.play(&"beep", h.position, 1.0 + 0.6 * clampf(1.0 - fuse / 6.0, 0.0, 1.0), false)  # (a fuse: no shot)
	if fuse <= 0.0:
		world.effect("poof", h.position + Vector2(0, -30))
		Sfx.play(&"boom", h.position)
		world.shake(10.0)
		h.invuln = 0.0
		h.die(true)
		if not h.dead:  # (an Ankh saved them from the bomb: they're still in it)
			return false
		knocked_out.append(h.slot)
		world.hud.flash("BOOM! %s is out!" % Session.tag_of(it), 1.6, Hud.portrait(h.color, h.slot), Hud.BAD)
		if _alive().size() > 1:
			_new_potato_round()
		return false
	if pass_cd <= 0.0:
		var r := h.body_rect().grow(4.0)
		for o in _alive():
			if o == h or o.is_warping() or (o.slot == passed_from and pass_back > 0.0):
				continue
			if r.intersects(o.body_rect()):
				passed_from = it
				pass_back = PASS_BACK
				it = o.slot
				pass_cd = PASS_COOLDOWN
				Sfx.play(&"grab", o.position, 1.3)
				world.float_text("TAG!", o.position + Vector2(0, -80), Session.look_color(o.color))
				break
	return false


# --- gladiator waves ------------------------------------------------------------

func _tick_waves(dt: float) -> bool:
	if wave_t > 0.0:
		wave_t -= dt
		if wave_t <= 0.0:
			if wave >= WAVES:
				return true
			_start_wave()
		return false
	wave_left = wave_left.filter(func(e: Entity) -> bool: return e.alive and not e.dying)
	if wave_left.is_empty():
		for p in world.players:
			if not p.dead:
				scores[p.slot] = scores.get(p.slot, 0.0) + 2.0  # still standing at the end of a wave
		world.hud.flash("Wave %d cleared!" % wave, 1.4, null, Hud.GOOD)
		Sfx.play(&"cheer")
		wave_t = WAVE_BREAK
	elif world.players.all(func(p: Player) -> bool: return p.dead):
		return true  # everyone's down
	return false


func _start_wave() -> void:
	wave += 1
	var area := world.level.main_rect
	var n := 2 + wave + wave / 3
	var kinds: Array[String] = []
	for k: Array in WAVE_POOL:
		if int(k[1]) <= wave:
			kinds.append(str(k[0]))
	for i in n:
		# (the same mix on every machine: no random numbers, just the wave and the place in it)
		var pick := posmod(wave * 7919 + i * 104729 + i * i * 31, kinds.size() + 2)
		var kind: String = kinds[kinds.size() - 1] if pick >= kinds.size() else kinds[pick]  # (the newest, more often)
		var left := i % 2 == 0
		var x := area.position.x + 3.0 * Level.TILE if left else area.end.x - 3.0 * Level.TILE
		x += float(i / 2) * Level.TILE * (1.0 if left else -1.0)
		var e := world.spawn(kind, Vector2(x, floor_y), {"dir": 1 if left else -1, "edge_turn": true, "range": 60})
		if e != null:
			wave_left.append(e)
			world.effect("poof", e.position + Vector2(0, -24))
	world.hud.flash("Wave %d!" % wave, 1.4, null, Hud.BAD)
	Sfx.play(&"roar", null, 1.1)


## Someone beat an enemy (World.credit_kill).
## An arrow hit a target for `points` (the archery minigame scores it).
func on_target(_p: Player, _target: Entity, _points: int) -> void:
	pass


func on_enemy_kill(p: Player, _e: Entity) -> void:
	if mode == "waves" and p != null:
		scores[p.slot] = scores.get(p.slot, 0.0) + 1.0


# --- race -----------------------------------------------------------------------

func _tick_race(dt: float) -> bool:
	for p in world.players:
		if world.goal_x > 0.0 and p.position.x >= world.goal_x - 10.0 and world.room.size.x == 0.0:
			race_finish(p)
	if finish.size() >= world.players.size():
		return true
	if not finish.is_empty():  # (once someone's across: the rest have RACE_LAST seconds, not the whole clock)
		if race_left < 0.0:
			race_left = RACE_LAST
			world.hud.flash("%d seconds left!" % roundi(RACE_LAST), 1.4)
		race_left -= dt
		return race_left <= 0.0
	return false


## `p` crossed the finish line (the goal flag, or a goal touched with GRAB): their place.
func race_finish(p: Player) -> void:
	if p.finished or p.dead or finish.has(p.slot) or p.is_warping():
		return
	finish.append(p.slot)
	p.finished = true
	var place := finish.size()
	scores[p.slot] = RACE_POINTS[place - 1] if place <= RACE_POINTS.size() else 3.0
	world.hud.flash("%s finishes %s!" % [Session.tag_of(p.slot), ordinal(place)],
		1.6, Hud.portrait(p.color, p.slot), Session.look_color(p.color))
	Sfx.play(&"goal" if place == 1 else &"checkpoint", p.position)


# --- rugby ----------------------------------------------------------------------

func _tick_rugby(_dt: float) -> void:
	for slot in held.keys():
		var c := world._player(slot)
		var ball: Entity = held[slot]
		if c == null or c.dead or ball == null or not ball.alive or ball.state != 1:
			held.erase(slot)
			continue
		# a try: into the other team's end zone (red scores on the right, blue on the left)
		if _zones.size() == 2:
			var zone: Entity = _zones[1] if team_of(slot) == 0 else _zones[0]
			if zone.zone().has_point(c.position + Vector2(0, Tuning.FEET_Y - 4.0)):
				_try(slot)
				return
		# a touch from an opponent: the carrier drops it
		if c.invuln <= 0.0:
			for o in world.players:
				if o.dead or team_of(o.slot) == team_of(slot):
					continue
				if not o.body_rect().grow(4.0).intersects(c.body_rect()) and o.carrier != c:  # (standing on their head counts)
					continue
				_tackle(slot, o)
				break


## Rugby: `by` stops the carrier in `slot`: the ball pops loose.
func _tackle(slot: int, by: Player) -> void:
	var c := world._player(slot)
	var ball: Entity = held.get(slot)
	held.erase(slot)
	if c == null or ball == null:
		return
	if by.carrier == c:
		by.launch(-500.0)  # (off their head)
	ball.state = 0
	ball.velocity = Vector2(signf(c.position.x - by.position.x) * 200.0, -420.0)
	c.invuln = 1.0
	world.float_text("TACKLE!", c.position + Vector2(0, -80), Session.look_color(by.color))
	Sfx.play(&"kick", c.position)


func _try(slot: int) -> void:
	var team := team_of(slot)
	team_score[team] += 1
	for p in world.players:
		scores[p.slot] = float(team_score[team_of(p.slot)])
	world.hud.flash("TRY! %s team scores!  (Red %d - Blue %d)" % [["Red", "Blue"][team], team_score[0], team_score[1]],
		2.0, null, Color(1.0, 0.4, 0.4) if team == 0 else Color(0.4, 0.6, 1.0))
	Sfx.play(&"cheer")
	held.clear()
	# kick-off again, each team back on its own side: the ball a little way into the side of the team
	# that just let one in (their turn with it, as in real rugby)
	var area := world.level.main_rect
	var their_side := 1.0 if team == 0 else -1.0  # (red's side is the left)
	for e in world.entities:
		if e.type == "dodgeball" and e.alive:
			e.state = 0
			e.velocity = Vector2.ZERO
			e.position = Vector2(area.get_center().x + their_side * 2.5 * Level.TILE, floor_y - 40.0)
	var k := [0, 0]
	for p in world.players:
		var t := team_of(p.slot)
		var x: float = area.get_center().x + (-1.0 if t == 0 else 1.0) * (4.0 + 1.2 * float(k[t])) * Level.TILE
		k[t] += 1
		if p.carrier != null:  # (off whoever they were riding: everyone starts on their own side)
			Stacking.detach(p, Vector2.ZERO)
		if p.carried != null:
			Stacking.detach(p.carried, Vector2.ZERO)
		p.place(Vector2(x, floor_y - Tuning.FEET_Y - 2.0), true)


## 1st, 2nd, 3rd, 4th ... 11th, 12th, 13th ... 21st, 22nd, 23rd, 24th.
static func ordinal(n: int) -> String:
	var tail := "th"
	if n % 100 < 11 or n % 100 > 13:
		tail = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, tail]


# --- battle -------------------------------------------------------------------

func _tick_battle(_dt: float) -> bool:
	if world.players.size() < 2:  # (alone: play until the bell - or until your last stock's gone)
		return world.players.size() == 1 and int(stocks.get(world.players[0].slot, 0)) <= 0
	var left := 0
	for p in world.players:
		if int(stocks.get(p.slot, 0)) > 0:
			left += 1
	return left <= 1


## Someone hit someone (Pvp.hit). Battle: without a power-up or a mount in the
## way, a heart goes. Laser tag: a point for the tagger.
func on_pvp_hit(a: Player, v: Player, shielded: bool) -> void:
	if mode == "laser_tag":
		if a != null:
			scores[a.slot] = scores.get(a.slot, 0.0) + 1.0
		return
	if mode != "battle" or shielded:
		return
	_lose_heart(v)


## Hurt by anything else (an enemy, spikes, a bomb): Battle takes a heart instead.
func on_hurt(p: Player) -> bool:
	if mode != "battle" or p.mount != "":
		return false  # (a mount takes the hit, as always)
	p.invuln = Tuning.PVP_INVULN
	Sfx.play(&"hurt", p.position)
	if not p.powers.is_empty():
		p.powers.pop_back()
		return true
	p.launch(-420.0)
	_lose_heart(p)
	return true


func _lose_heart(p: Player) -> void:
	hearts[p.slot] = int(hearts.get(p.slot, BATTLE_HEARTS)) - 1
	if int(hearts[p.slot]) <= 0:
		p.invuln = 0.0
		p.die(true)


## A player went down (World.on_player_down): `by` scored it (-1: nobody did).
func on_down(p: Player, by: int) -> void:
	if mode != "battle":
		return
	if by >= 0:
		scores[by] = scores.get(by, 0.0) + 1.0  # KOs
	stocks[p.slot] = maxi(int(stocks.get(p.slot, 0)) - 1, 0)
	hearts[p.slot] = BATTLE_HEARTS
	if int(stocks[p.slot]) <= 0:
		if not knocked_out.has(p.slot):
			knocked_out.append(p.slot)
		world.hud.flash("%s is out!" % Session.tag_of(p.slot), 1.8, Hud.portrait(p.color, p.slot), Hud.BAD)


func on_coin(p: Player, n: int, at: Vector2) -> void:
	if p == null or mode != "coin_rush":
		return
	scores[p.slot] = scores.get(p.slot, 0.0) + n
	_returns.append([COIN_RETURN, at])


## a bounced off b's head.
func on_head_bounce(a: Player, b: Player) -> void:
	if mode == "rugby" and held.has(b.slot) and team_of(a.slot) != team_of(b.slot) and b.invuln <= 0.0:
		_tackle(b.slot, a)  # (bouncing on the carrier's head is a tackle too)
		return
	if mode != "coin_rush":
		return
	var lose := mini(2, int(scores.get(b.slot, 0.0)))
	if lose <= 0:
		return
	scores[b.slot] -= lose
	for i in lose:
		var side := -1.0 if i == 0 else 1.0
		var at := b.position + Vector2(side * 70.0, -110.0)
		world.spawn("coin", at, {"px": at.x, "py": at.y})
	Sfx.play(&"hurt", b.position, 1.3)


func _tick_coins(dt: float) -> void:
	for r in _returns:
		r[0] -= dt
	while not _returns.is_empty() and _returns[0][0] <= 0.0:
		var at: Vector2 = _returns.pop_front()[1]
		world.spawn("coin", at, {"px": at.x, "py": at.y})
	_burst_t -= dt
	if _burst_t <= 0.0:
		_burst_t = BURST_EVERY
		var area := world.level.main_rect
		var x := area.position.x + 4.0 * Level.TILE + float(_pick(int(area.size.x - 8.0 * Level.TILE)))
		var center := Vector2(x, world.level.ground_at(x) - 3.0 * Level.TILE)
		for i in 6:
			var at := center + DetMath.from_angle(TAU * i / 6.0) * 70.0
			world.spawn("coin", at, {"px": at.x, "py": at.y})
		world.effect("sparkle", center)
		Sfx.play(&"item_appear", center)
		world.hud.flash("Coin burst!", 1.0, Art.icon("coin"), Hud.GOOD)


func _light_hill() -> void:
	for i in _hills.size():
		_hills[i].lit = i == _hill


func _tick_king(dt: float) -> void:
	if _hills.is_empty():
		return
	_hill_t -= dt
	if _hill_t <= 0.0 and _hills.size() > 1:
		_hill_t = HILL_TIME
		_hill = (_hill + 1 + _pick(_hills.size() - 1)) % _hills.size()
		_light_hill()
		Sfx.play(&"switch")
		world.hud.flash("The hill moved!", 1.2)
	var r: Rect2 = _hills[_hill].zone()
	king = -1
	var best := INF
	for p in world.players:
		if p.dead or p.is_warping() or not r.has_point(p.position + Vector2(0, Tuning.FEET_Y - 4.0)):
			continue
		if p.position.y < best - 0.5:
			best = p.position.y
			king = p.slot
	if king >= 0:
		scores[king] = scores.get(king, 0.0) + dt
	_hills[_hill].king = world._player(king) if king >= 0 else null


func _tick_survival(dt: float) -> bool:
	for p in world.players:
		if p.dead and not knocked_out.has(p.slot):
			knocked_out.append(p.slot)
	for p in world.players:
		if not p.dead:
			scores[p.slot] = scores.get(p.slot, 0.0) + dt
	var standing := world.players.size() - knocked_out.size()
	if standing == 0 or (world.players.size() > 1 and standing <= 1):
		return true
	_rain_t -= dt
	if _rain_t <= 0.0:
		var t := world.elapsed
		_rain_t = maxf(DISASTER_GAP_MIN, DISASTER_GAP - t * 0.05)
		_start_disaster()
		if t > DOUBLE_AFTER and _pick(100) < mini(20 + int(t - DOUBLE_AFTER), 60):
			_start_disaster()
	_tick_hazards(dt)
	return false


## The arena: its floor row's surface, its inner walls (px).
func _arena() -> Rect2:
	var area := world.level.main_rect
	return Rect2(area.position.x + 2.0 * Level.TILE, area.position.y, area.size.x - 4.0 * Level.TILE, floor_y - area.position.y)


## A new disaster, never the same kind twice running (and one flood at a time).
func _start_disaster() -> void:
	var kinds: Array[int] = []
	for k in [STRIKE, BOLT, FLOOD, BOULDER, LASER]:
		if k == _last_disaster or (k == FLOOD and _has_hazard(FLOOD)):
			continue
		kinds.append(k)
	var kind: int = kinds[_pick(kinds.size())]
	_last_disaster = kind
	var ar := _arena()
	var hard := clampf(world.elapsed / 90.0, 0.0, 1.0)
	match kind:
		STRIKE:  # a shower: a few meteors, one after another, each warned of
			for i in 3 + _pick(2) + int(hard * 2.0):
				var x := ar.position.x + 60.0 + float(_pick(int(ar.size.x - 120.0)))
				hazards.append([STRIKE, 1.3 + i * 0.45, 0.3, x, 70.0, 0.0])
			world.hud.flash("METEOR SHOWER!", 1.4, null, Hud.BAD)
		BOLT:
			var n := 3 + int(hard * 3.0)
			for i in n:
				var x := ar.position.x + (i + 0.2 + 0.6 * _pick(100) / 100.0) * ar.size.x / n
				hazards.append([BOLT, 0.95, 0.18, x, 36.0, 0.0])
			world.hud.flash("LIGHTNING!", 1.2, null, Hud.BAD)
		FLOOD:  # up over the low ground: get up high
			hazards.append([FLOOD, 2.4, FLOOD_RISE * 2.0 + FLOOD_HOLD, floor_y - 3.5 * Level.TILE, floor_y + Level.TILE, 0.0])
			world.hud.flash("FLOOD! Get up high!", 2.0, null, Hud.BAD)
		BOULDER:
			var dir := 1.0 if _pick(2) == 0 else -1.0
			var x := ar.position.x - BOULDER_R if dir > 0.0 else ar.end.x + BOULDER_R
			hazards.append([BOULDER, 1.5, 99.0, dir, x, 0.0])
			world.hud.flash("BOULDER! Jump it!", 1.4, null, Hud.BAD)
		LASER:  # at the height of someone standing on one of the surfaces (the floor most often)
			var rows: Array[float] = [floor_y]
			for y in range(int(ar.position.y / Level.TILE) + 1, int(floor_y / Level.TILE)):
				var x := 0
				while x < world.level.width:
					if Level.SOLID_CELL.contains(world.level.ch_str(x, y)) and not Level.SOLID_CELL.contains(world.level.ch_str(x, y - 1)) \
							and x >= 2 and x < world.level.width - 2:
						rows.append(float(y * Level.TILE))
						break
					x += 1
			var top: float = rows[0] if _pick(2) == 0 else rows[_pick(rows.size())]
			hazards.append([LASER, 1.25, 0.45, top - 40.0, 0.0, 0.0])
			world.hud.flash("LASER! Jump or drop!", 1.3, null, Hud.BAD)
	Sfx.play(&"alarm", null, 1.0 + 0.05 * kind)


func _has_hazard(kind: int) -> bool:
	for h in hazards:
		if int(h[0]) == kind:
			return true
	return false


func _tick_hazards(dt: float) -> void:
	var keep: Array = []
	for h: Array in hazards:
		var kind := int(h[0])
		if h[1] > 0.0:
			h[1] = maxf(h[1] - dt, 0.0)
			if h[1] == 0.0:
				_disaster_fires(h)
			keep.append(h)
			continue
		h[2] -= dt
		match kind:
			FLOOD:
				h[5] += dt
				var k: float = h[5]
				var up := clampf(k / FLOOD_RISE, 0.0, 1.0)
				var down := clampf((k - FLOOD_RISE - FLOOD_HOLD) / FLOOD_RISE, 0.0, 1.0)
				h[4] = lerpf(floor_y + Level.TILE, float(h[3]), up * (1.0 - down))
			BOULDER:
				h[4] += float(h[3]) * BOULDER_SPEED * dt
				var ar := _arena()
				if h[4] < ar.position.x - BOULDER_R * 2.0 or h[4] > ar.end.x + BOULDER_R * 2.0:
					h[2] = 0.0
		for p in world.players:
			if not p.dead and not p.is_invincible() and _hazard_hits(h, p):
				p.hurt()
		if h[2] > 0.0:
			keep.append(h)
	hazards = keep


## The warning's up: it hits now.
func _disaster_fires(h: Array) -> void:
	match int(h[0]):
		STRIKE:
			Sfx.play(&"boom", Vector2(h[3], floor_y), 0.9)
			world.shake(5.0)
		BOLT:
			Sfx.play(&"zap", Vector2(h[3], floor_y))
			world.shake(3.0)
		BOULDER:
			Sfx.play(&"roar", null, 0.7)
		LASER:
			Sfx.play(&"beam_out", null, 0.8)
		FLOOD:
			Sfx.play(&"bubble_swoosh", null, 0.6)


func _hazard_hits(h: Array, p: Player) -> bool:
	var body := Rect2(p.position.x - Tuning.BODY_W * 0.5, p.position.y - 20.0, Tuning.BODY_W, Tuning.FEET_Y + 20.0)
	match int(h[0]):
		STRIKE, BOLT:  # (straight down through everything: no roof saves you)
			return absf(p.position.x - float(h[3])) < float(h[4]) + Tuning.BODY_W * 0.5
		FLOOD:
			return p.position.y + Tuning.FEET_Y > float(h[4]) + 4.0
		BOULDER:
			var c := Vector2(float(h[4]), floor_y - BOULDER_R)
			var near := Vector2(clampf(c.x, body.position.x, body.end.x), clampf(c.y, body.position.y, body.end.y))
			return near.distance_to(c) < BOULDER_R - 6.0
		LASER:
			return body.intersects(Rect2(-1e6, float(h[3]) - LASER_H * 0.5, 2e6, LASER_H))
	return false


## Last One Standing's disasters on screen: the warnings (flashing columns, a dashed flood line, an
## arrow at the boulder's side, a thin laser sight), then the real thing. Presentation only.
class DisasterLayer extends Node2D:
	var game: Minigame

	func _init(g: Minigame) -> void:
		game = g
		z_index = 30

	func _ready() -> void:
		material = Lighting.unlit()

	var _drawn := false

	func _process(_delta: float) -> void:
		if not game.hazards.is_empty() or _drawn:  # (a clear sky: nothing to draw, once it's wiped)
			_drawn = not game.hazards.is_empty()
			queue_redraw()

	func _draw() -> void:
		var ar := game._arena()
		var now := Time.get_ticks_msec() / 1000.0
		var blink := 0.5 + 0.5 * sin(now * 18.0)
		var top := ar.position.y - 6.0 * Level.TILE
		var bottom := game.floor_y
		for h: Array in game.hazards:
			var warn: float = h[1]
			match int(h[0]):
				Minigame.STRIKE, Minigame.BOLT:
					var bolt := int(h[0]) == Minigame.BOLT
					var x: float = h[3]
					var w: float = h[4]
					if warn > 0.0:
						if warn > 2.2:
							continue  # (a later meteor in the shower: not yet)
						var col := Color(1.0, 0.25, 0.1) if not bolt else Color(0.6, 0.85, 1.0)
						draw_rect(Rect2(x - w, top, w * 2.0, bottom - top), Color(col.r, col.g, col.b, 0.10 + 0.14 * blink))
						draw_rect(Rect2(x - w, top, 4.0, bottom - top), Color(col.r, col.g, col.b, 0.6))
						draw_rect(Rect2(x + w - 4.0, top, 4.0, bottom - top), Color(col.r, col.g, col.b, 0.6))
						draw_circle(Vector2(x, bottom - 4.0), w * (0.4 + 0.6 * (1.0 - minf(warn, 1.0))), Color(col.r, col.g, col.b, 0.45))
						_warn_sign(Vector2(x, bottom - 120.0), blink)
						if not bolt and warn < 0.6:  # the meteor itself, coming down
							var y := lerpf(top, bottom, 1.0 - warn / 0.6)
							draw_circle(Vector2(x, y), 34.0, Color(1.0, 0.45, 0.1))
							draw_circle(Vector2(x, y), 22.0, Color(1.0, 0.85, 0.35))
							draw_line(Vector2(x, y - 30.0), Vector2(x, y - 160.0), Color(1.0, 0.5, 0.1, 0.6), 24.0)
					else:
						if bolt:
							var pts := PackedVector2Array()
							var y := top
							var i := 0
							while y < bottom:
								pts.append(Vector2(x + (18.0 if i % 2 == 0 else -18.0), y))
								y += 70.0
								i += 1
							pts.append(Vector2(x, bottom))
							draw_polyline(pts, Color(0.75, 0.9, 1.0, 0.5), 22.0)
							draw_polyline(pts, Color(1, 1, 1), 7.0)
						else:
							draw_rect(Rect2(x - w, top, w * 2.0, bottom - top), Color(1.0, 0.55, 0.15, 0.5))
							draw_circle(Vector2(x, bottom - 20.0), w * 1.3, Color(1.0, 0.8, 0.3, 0.8))
				Minigame.FLOOD:
					var target: float = h[3]
					if warn > 0.0:
						var x := ar.position.x
						while x < ar.end.x:  # a dashed line where the water will reach
							draw_rect(Rect2(x, target - 3.0, 40.0, 6.0), Color(0.3, 0.7, 1.0, 0.5 + 0.5 * blink))
							x += 70.0
						_warn_sign(Vector2(ar.get_center().x, target - 70.0), blink)
					var y: float = h[4]
					if y < bottom + Level.TILE:
						draw_rect(Rect2(ar.position.x, y, ar.size.x, bottom + 4.0 * Level.TILE - y), Color(0.15, 0.45, 0.9, 0.62))
						draw_rect(Rect2(ar.position.x, y, ar.size.x, 6.0), Color(0.75, 0.9, 1.0, 0.9))
				Minigame.BOULDER:
					var dir: float = h[3]
					var cy := game.floor_y - Minigame.BOULDER_R
					if warn > 0.0:
						var ex := ar.position.x + 70.0 if dir > 0.0 else ar.end.x - 70.0
						for k in 3:  # chevrons pointing the way it'll roll
							var bx := ex + dir * (k * 34.0 + fmod(now * 120.0, 34.0))
							draw_polyline(PackedVector2Array([Vector2(bx - dir * 14.0, cy - 30.0), Vector2(bx + dir * 10.0, cy),
								Vector2(bx - dir * 14.0, cy + 30.0)]), Color(1.0, 0.3, 0.2, 0.4 + 0.6 * blink), 9.0)
						_warn_sign(Vector2(ex, cy - 110.0), blink)
					else:
						var c := Vector2(float(h[4]), cy)
						draw_circle(c, Minigame.BOULDER_R, Color(0.42, 0.35, 0.3))
						draw_arc(c, Minigame.BOULDER_R, 0.0, TAU, 32, Color(0.1, 0.07, 0.12), 5.0)
						var spin := float(h[4]) / Minigame.BOULDER_R
						for k in 3:
							var a := spin + k * TAU / 3.0
							draw_line(c + Vector2.from_angle(a) * 12.0, c + Vector2.from_angle(a) * 38.0, Color(0.25, 0.2, 0.18), 6.0)
				Minigame.LASER:
					var y: float = h[3]
					if warn > 0.0:
						draw_rect(Rect2(ar.position.x, y - 2.0, ar.size.x, 4.0), Color(1.0, 0.2, 0.4, 0.35 + 0.6 * blink))
						_warn_sign(Vector2(ar.position.x + 60.0, y - 60.0), blink)
						_warn_sign(Vector2(ar.end.x - 60.0, y - 60.0), blink)
					else:
						draw_rect(Rect2(ar.position.x, y - Minigame.LASER_H, ar.size.x, Minigame.LASER_H * 2.0), Color(1.0, 0.2, 0.45, 0.35))
						draw_rect(Rect2(ar.position.x, y - Minigame.LASER_H * 0.5, ar.size.x, Minigame.LASER_H), Color(1.0, 0.55, 0.7))
						draw_rect(Rect2(ar.position.x, y - 3.0, ar.size.x, 6.0), Color(1, 1, 1))

	## A blinking "!" sign.
	func _warn_sign(at: Vector2, blink: float) -> void:
		var pts := PackedVector2Array([at + Vector2(0, -36), at + Vector2(32, 22), at + Vector2(-32, 22)])
		draw_colored_polygon(pts, Color(0.1, 0.07, 0.12))
		var inner := PackedVector2Array([at + Vector2(0, -26), at + Vector2(24, 16), at + Vector2(-24, 16)])
		draw_colored_polygon(inner, Color(1.0, 0.8 + 0.2 * blink, 0.1))
		draw_rect(Rect2(at + Vector2(-3, -14), Vector2(6, 18)), Color(0.1, 0.07, 0.12))
		draw_rect(Rect2(at + Vector2(-3, 8), Vector2(6, 5)), Color(0.1, 0.07, 0.12))


# --- paint party -------------------------------------------------------------

## Who `p` paints for: their team (teams on) or themselves.
func _painter(p: Player) -> int:
	return 100 + p.team if Session.teams_on() and p.team > 0 else p.slot


func _tick_paint() -> void:
	var changed := false
	var lv := world.level
	for p in world.players:
		if p.dead or p.is_warping():
			continue
		var who := _painter(p)
		var feet := p.position + Vector2(0, Tuning.FEET_Y)
		var faces: Array[Vector3i] = []
		var bounced := false  # (just launched off a bounce block: you never stand on one, but you touched its top)
		if not p.grounded and p.velocity.y < -1000.0:
			var under := Level.cell_of(feet + Vector2(0, 12.0))
			bounced = lv.ch_str(under.x, under.y) == "N" and feet.y > under.y * Level.TILE - 24.0
		if p.grounded or bounced:
			var cells: Array[Vector2i] = []
			for x in [feet.x - Tuning.BODY_W * 0.5 + 2.0, feet.x + Tuning.BODY_W * 0.5 - 2.0]:
				cells.append(Level.cell_of(Vector2(x, feet.y + 4.0)))
			if p.pound_land_t >= Tuning.POUND_JUMP_WINDOW - 1.0 / 60.0:  # (the tick a pound lands: a splat)
				var mid := Level.cell_of(feet + Vector2(0, 4.0))
				for k in range(-PAINT_SPLAT, PAINT_SPLAT + 1):
					cells.append(mid + Vector2i(k, 0))
			for c in cells:
				if PAINTABLE.contains(lv.ch_str(c.x, c.y)) and not Level.SOLID_CELL.contains(lv.ch_str(c.x, c.y - 1)):
					faces.append(Vector3i(c.x, c.y, PAINT_TOP))  # (not air, a slope, or a buried top)
		# walls: a solid cell right at either side, at the hips and the shoulders (on the grid, so
		# every machine paints the same)
		for side in [-1, 1]:
			var edge: float = p.position.x + side * Tuning.BODY_W * 0.5
			for y in [feet.y - 16.0, feet.y - 56.0]:
				var c := Level.cell_of(Vector2(edge + side * PAINT_REACH, float(y)))
				if not Level.SOLID_CELL.contains(lv.ch_str(c.x, c.y)) or Level.SOLID_CELL.contains(lv.ch_str(c.x - side, c.y)):
					continue
				var face_x := float(c.x * Level.TILE) if side > 0 else float((c.x + 1) * Level.TILE)
				if absf(face_x - edge) <= PAINT_REACH + 1.0:
					faces.append(Vector3i(c.x, c.y, PAINT_LEFT if side > 0 else PAINT_RIGHT))
		# ceilings: a solid cell right over your head, at either shoulder (jump up into it)
		var head := feet.y - Tuning.BODY_H
		for x in [p.position.x - Tuning.BODY_W * 0.5 + 2.0, p.position.x + Tuning.BODY_W * 0.5 - 2.0]:
			var c := Level.cell_of(Vector2(x, head - PAINT_REACH))
			if not Level.SOLID_CELL.contains(lv.ch_str(c.x, c.y)) or Level.SOLID_CELL.contains(lv.ch_str(c.x, c.y + 1)):
				continue
			if absf(float((c.y + 1) * Level.TILE) - head) <= PAINT_REACH + 1.0:
				faces.append(Vector3i(c.x, c.y, PAINT_BOTTOM))
		for f in faces:
			if int(paint.get(f, -1)) != who:
				paint[f] = who
				changed = true
	if not changed:
		return
	var count := {}
	for f: Vector3i in paint:
		count[paint[f]] = int(count.get(paint[f], 0)) + 1
	for p in world.players:
		scores[p.slot] = float(count.get(_painter(p), 0))
	if _paint_layer != null:
		_paint_layer.queue_redraw()


## The colour a painted tile shows.
func paint_color(who: int) -> Color:
	if who >= 100:
		return Session.team_color(who - 100)
	var p := world._player(who)
	return Session.look_color(p.color) if p != null else Color.WHITE


## Paint Party's painted tiles: a bright band on each tile's top and a light wash over it.
class PaintLayer extends Node2D:
	var game: Minigame

	func _init(g: Minigame) -> void:
		game = g
		z_index = 2

	func _draw() -> void:
		var t := float(Level.TILE)
		for f: Vector3i in game.paint:
			var col := game.paint_color(int(game.paint[f]))
			var at := Vector2(f.x, f.y) * t
			var wash := Color(col.r, col.g, col.b, 0.28)
			match f.z:
				PAINT_TOP:
					if game.world.level.ch_str(f.x, f.y) != "=":  # (a thin ledge: just the stripe)
						draw_rect(Rect2(at, Vector2(t, t)), wash)
					draw_rect(Rect2(at + Vector2(0, -3), Vector2(t, 12)), col)
					draw_rect(Rect2(at + Vector2(0, -3), Vector2(t, 3)), col.lightened(0.45))
				PAINT_LEFT:   # (its west side: a drippy band down the face)
					draw_rect(Rect2(at, Vector2(t * 0.5, t)), wash)
					draw_rect(Rect2(at + Vector2(-3, 0), Vector2(12, t)), col)
					draw_rect(Rect2(at + Vector2(-3, 0), Vector2(3, t)), col.lightened(0.45))
					draw_circle(at + Vector2(5, t - 2), 6.0, col)
				PAINT_RIGHT:
					draw_rect(Rect2(at + Vector2(t * 0.5, 0), Vector2(t * 0.5, t)), wash)
					draw_rect(Rect2(at + Vector2(t - 9, 0), Vector2(12, t)), col)
					draw_rect(Rect2(at + Vector2(t, 0), Vector2(3, t)), col.lightened(0.45))
					draw_circle(at + Vector2(t - 5, t - 2), 6.0, col)
				PAINT_BOTTOM:  # (a ceiling: a band under it, and drips hanging off it)
					draw_rect(Rect2(at + Vector2(0, t * 0.5), Vector2(t, t * 0.5)), wash)
					draw_rect(Rect2(at + Vector2(0, t - 9), Vector2(t, 12)), col)
					draw_rect(Rect2(at + Vector2(0, t), Vector2(t, 3)), col.lightened(0.45))
					var k := absi(f.x * 7 + f.y * 13) % 3  # (where they hang: the same on every machine)
					draw_circle(at + Vector2(t * (0.25 + 0.25 * k), t + 4.0), 5.0, col)
					draw_rect(Rect2(at + Vector2(t * (0.25 + 0.25 * k) - 2.0, t), Vector2(4, 4)), col)


# --- crumble tumble -----------------------------------------------------------

func _tick_crumble(dt: float) -> bool:
	for p in world.players:
		if p.dead and not knocked_out.has(p.slot):
			knocked_out.append(p.slot)
	for p in world.players:
		if not p.dead:
			scores[p.slot] = scores.get(p.slot, 0.0) + dt
	var standing := world.players.size() - knocked_out.size()
	if standing == 0 or (world.players.size() > 1 and standing <= 1):
		return true
	_quake_t -= dt
	if _quake_t <= 0.0:
		_quake_t = maxf(QUAKE_MIN, QUAKE_EVERY - (world.elapsed - QUAKE_GRACE) * 0.02)
		var intact: Array[Level.Block] = []
		for at: Vector2i in world.level.blocks:  # (insertion order: the same on every machine)
			var blk: Level.Block = world.level.blocks[at]
			if blk.kind == "X" and blk.crack_t < 0.0:
				intact.append(blk)
		if not intact.is_empty():
			intact[_pick(intact.size())].crack()
	return false


## What ranks a player: their score (Battle: stocks left first, then KOs).
func _rank_value(slot: int) -> float:
	if mode == "lava" and endless:  # (the last one standing beats anyone who went higher and fell)
		return float(scores.get(slot, 0.0)) + (0.0 if knocked_out.has(slot) else 100000.0)
	if mode == "battle":
		return float(stocks.get(slot, 0)) * 1000.0 + float(scores.get(slot, 0.0)) + 1.0
	return scores.get(slot, 0.0)


## Slots, best first (ties: lower slot first).
func ranking() -> Array[int]:
	var order: Array[int] = []
	for p in world.players:
		order.append(p.slot)
	order.sort_custom(func(a: int, b: int) -> bool:
		var sa := _rank_value(a)
		var sb := _rank_value(b)
		return sa > sb + 0.0001 or (absf(sa - sb) <= 0.0001 and a < b))
	return order


func winners() -> Array[int]:
	var order := ranking()
	var out: Array[int] = []
	if order.is_empty():
		return out
	var top := _rank_value(order[0])
	for s in order:
		if absf(_rank_value(s) - top) <= 0.0001 and top > 0.0:
			out.append(s)
	return out


func score_text(slot: int) -> String:
	var v: float = scores.get(slot, 0.0)
	match mode:
		"coin_rush":
			return "%d" % int(v)
		"dodgeball":
			return "%d pts  %s" % [int(v), "*".repeat(maxi(int(hearts.get(slot, 0)), 0))]
		"lava":
			return "TOP!" if v >= 1000.0 else "%dm" % int(v)
		"battle":
			return "x%d  %s  %d KO" % [int(stocks.get(slot, 0)), "*".repeat(maxi(int(hearts.get(slot, 0)), 0)), int(v)]
		"potato":
			return ("BOMB  " if slot == it else "") + "%ds" % int(v)
		"waves", "laser_tag", "race":
			return "%d pts" % int(v)
		"paint":
			return "%d painted" % int(v)
		"rugby":
			return "%s %d" % [["Red", "Blue"][team_of(slot)], team_score[team_of(slot)]]
		_:
			return "%ds" % int(v)


## A player's score as the results screen says it ("13m climbed", "36 tiles painted", "42 seconds").
func result_text(slot: int) -> String:
	var v: float = scores.get(slot, 0.0)
	match mode:
		"lava":
			return "made it to the TOP!" if v >= 1000.0 else "%dm climbed" % int(v)
		"paint":
			return "%d tiles painted" % int(v)
		"coin_rush":
			return "%d coin%s" % [int(v), "" if int(v) == 1 else "s"]
		"battle", "dodgeball", "waves", "laser_tag", "race", "rugby":
			return score_text(slot)
	var t := score_text(slot)
	if t.ends_with("s") and t.trim_suffix("s").is_valid_int():
		return "%d seconds" % int(t.trim_suffix("s"))
	return t


func unit() -> String:
	return {"coin_rush": "coins", "dodgeball": "points", "battle": "KOs", "waves": "points", "laser_tag": "tags",
		"race": "points", "rugby": "tries", "paint": "tiles"}.get(mode, "seconds")


func state_values(out: PackedFloat64Array) -> void:
	out.append_array(PackedFloat64Array([time_left, king, _hill, _hill_t, _burst_t, _rain_t, _seq, _returns.size(),
		lava_y, lava_t, top_y, held.size(), it, fuse, pass_cd, passed_from, pass_back, wave, wave_t, wave_left.size(),
		finish.size(), team_score[0], team_score[1], paint.size(), _quake_t, gen_row, _gen_n, _chunks.size(),
		hazards.size(), _last_disaster, race_left]))
	for h: Array in hazards:
		out.append_array(PackedFloat64Array(h))
	for p in world.players:
		out.append(scores.get(p.slot, 0.0))
		out.append(hearts.get(p.slot, 0))
		out.append(stocks.get(p.slot, 0))
